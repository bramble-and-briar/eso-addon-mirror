-- Event Log: keeps a searchable record of past guild events (bank items, bank gold and
-- roster changes) for every guild, shows them in a "History" tab with filters, and exports
-- them as tab-separated text for Excel, Google Sheets or Discord.
--
-- It sees everything LibHistoire has for each guild from the first-run look-back onward,
-- and keeps it for "keepDays" even after the game's own history window has moved on.

local GT = FurysGuildToolset
local U = GT.Util

local EventLog = GT:RegisterModule("log", {})
GT.EventLog = EventLog   -- 2026.12.07.01: the Bank report uses EventLog.ToEntry

EventLog.defaults = {
    enabled = false,   -- every feature starts turned off on a new install (Albert, 1.3.0)
    keepDays = 90,
    maxEntries = 20000,
    returnHours = 72,   -- a deposit of the same item by the same member within this time counts as a return
    -- History tab filters, saved so they stay as you left them after a reload or relog.
    -- 1.34.21: cat (All, Roster, Bank items, ...), type, when, guild, view; see Modules/HistoryTab.lua.
    filter = { cat = "all", type = "all", when = "7", guildId = 0, view = "events", search = "" },
    -- 1.28.0: the log, one line of text per event: "g;id;ts;t;who;target;qty;link;amount;rank".
    -- Before 1.28.0 it was sv.entries, one table per event, which took three times the room in
    -- the saved file. While the addon runs, self.entries holds the same events as tables.
    packed = {},
}

local BACKUP_DAYS = 7      -- how long the pre-1.28.0 log stays in the saved file as a backup
local MAX_LINE = 1900      -- the game cuts saved strings off near 2000 bytes

-- Event type codes -> label, group
local TYPES = {
    item_out   = { label = GetString(SI_FURYSGUILDTOOLSET_WITHDREW_ITEM),    group = "items" },
    item_in    = { label = GetString(SI_FURYSGUILDTOOLSET_DEPOSITED_ITEM),   group = "items" },
    gold_out   = { label = GetString(SI_FURYSGUILDTOOLSET_WITHDREW_GOLD),    group = "gold" },
    gold_in    = { label = GetString(SI_FURYSGUILDTOOLSET_DEPOSITED_GOLD),   group = "gold" },
    join       = { label = GetString(SI_FURYSGUILDTOOLSET_JOINED),           group = "roster" },
    leave      = { label = GetString(SI_FURYSGUILDTOOLSET_LEFT_2),             group = "roster" },
    kick       = { label = GetString(SI_FURYSGUILDTOOLSET_KICKED),           group = "roster" },
    invite     = { label = GetString(SI_FURYSGUILDTOOLSET_INVITED),          group = "roster" },
    promote    = { label = GetString(SI_FURYSGUILDTOOLSET_PROMOTED),         group = "roster" },
    demote     = { label = GetString(SI_FURYSGUILDTOOLSET_DEMOTED),          group = "roster" },
    app_ok     = { label = GetString(SI_FURYSGUILDTOOLSET_ACCEPTED_APPLICATION), group = "roster" },
    app_no     = { label = GetString(SI_FURYSGUILDTOOLSET_DECLINED_APPLICATION), group = "roster" },
    bl_add     = { label = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED),      group = "roster" },
    bl_remove  = { label = GetString(SI_FURYSGUILDTOOLSET_REMOVED_FROM_BLACKLIST), group = "roster" },
    -- 1.34.21: read from LibHistoire by the History tab when shown, never saved in the log.
    kiosk_bid    = { label = GetString(SI_FURYSGUILDTOOLSET_BID_ON_A_TRADER),   group = "gold" },
    kiosk_buy    = { label = GetString(SI_FURYSGUILDTOOLSET_HIRED_A_TRADER),    group = "gold" },
    kiosk_refund = { label = GetString(SI_FURYSGUILDTOOLSET_BID_REFUNDED),      group = "gold" },
    heraldry     = { label = GetString(SI_FURYSGUILDTOOLSET_PAID_FOR_HERALDRY), group = "gold" },
    sale         = { label = GetString(SI_FURYSGUILDTOOLSET_SOLD),              group = "trader" },
    milestone    = { label = GetString(SI_FURYSGUILDTOOLSET_UNLOCK),            group = "milestone" },
    activity     = { label = GetString(SI_GUILDHISTORYEVENTCATEGORY5),     group = "activity" },
    ava          = { label = GetString(SI_GUILDHISTORYEVENTCATEGORY6),      group = "ava" },
}
EventLog.TYPES = TYPES

-- Event ids are only unique within one guild and history category, so the de-duplication key has both.
local function GroupOfType(t)
    if t == "item_in" or t == "item_out" then return "items" end
    if t == "gold_in" or t == "gold_out" then return "gold" end
    return "roster"
end

local function GroupOfCategory(category)
    if category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM then return "items" end
    if category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then return "gold" end
    return "roster"
end

local function SeenKey(guildId, group, eventId)
    return tostring(guildId) .. ":" .. group .. ":" .. tostring(eventId)
end

-- Settings each guild has its own copy of (see GT:GuildSettings).
EventLog.guildKeys = { "returnHours" }

-- Packed lines ---------------------------------------------------------------

-- One event as one line of text. Text that could hold the separator is escaped (%3B), so any
-- name, rank or item link comes back exactly as it went in.
local ESCAPES = { [";"] = "%3B", ["%"] = "%25", ["\n"] = "%0A", ["\r"] = "%0D" }

local function PackText(value)
    if value == nil then return "" end
    local text = tostring(value)
    if text:find("[;%%\n\r]") then text = text:gsub("[;%%\n\r]", ESCAPES) end
    return text
end

local function UnpackChar(hex)
    return string.char(tonumber(hex, 16))
end

local function UnpackText(text)
    if text == "" then return nil end
    if text:find("%", 1, true) then text = text:gsub("%%(%x%x)", UnpackChar) end
    return text
end

-- Whole numbers (guild ids, event ids, times, amounts) come back exactly from tostring. Anything
-- else gets enough digits to come back exactly too.
local function PackNumber(value)
    if value == nil then return "" end
    local number = tonumber(value)
    if not number then return "" end
    local text = tostring(number)
    if tonumber(text) ~= number then text = string.format("%.17g", number) end
    return text
end

local function Pack(e)
    return table.concat({ PackNumber(e.g), PackNumber(e.id), PackNumber(e.ts), PackText(e.t), PackText(e.who),
        PackText(e.target), PackNumber(e.qty), PackText(e.link), PackNumber(e.amount), PackText(e.rank) }, ";")
end

local LINE_PATTERN = "^([^;]*);([^;]*);([^;]*);([^;]*);([^;]*);([^;]*);([^;]*);([^;]*);([^;]*);([^;]*)"

-- nil for a line that isn't an event (it is then left out of the log).
local function Unpack(line)
    local g, id, ts, t, who, target, qty, link, amount, rank = line:match(LINE_PATTERN)
    g, id, ts = tonumber(g), tonumber(id), tonumber(ts)
    if not g or not id or not ts or t == "" then return nil end
    return { g = g, id = id, ts = ts, t = UnpackText(t), who = UnpackText(who) or "", target = UnpackText(target),
        qty = tonumber(qty), link = UnpackText(link), amount = tonumber(amount), rank = UnpackText(rank) }
end

-- True when a line read back gives the event it was made from (empty text and no text count
-- as the same).
local function SameText(a, b)
    return (a or "") == (b or "")
end

local function SameEvent(a, b)
    return a.g == b.g and a.id == b.id and a.ts == b.ts and a.t == b.t and a.qty == b.qty and a.amount == b.amount
        and SameText(a.who, b.who) and SameText(a.target, b.target) and SameText(a.link, b.link) and SameText(a.rank, b.rank)
end

-- v0.3.2: entries logged before names were normalized lack the "@".
local function WithAt(name)
    if name and name ~= "" and name:sub(1, 1) ~= "@" then return "@" .. name end
    return name
end

function EventLog:Initialize(sv)
    self.sv = sv
    self.filter = sv.filter
    self.filter.guildIndex = nil  -- pre-0.2.7 field; guilds are now remembered by id
    if self.filter.group == "returns" then self.filter.group = "items" end  -- 1.2.1: merged into Bank items
    -- v0.4.2: smaller cap so the saved variables file stays a reasonable size.
    if (sv.settingsVersion or 1) < 2 then
        if sv.maxEntries == 50000 then sv.maxEntries = EventLog.defaults.maxEntries end
        sv.settingsVersion = 2
    end
    -- 2026.12.22.13 (Albert Q243 A1, the freeze at login): the saved log (up to 20,000 lines) is
    -- read in small pieces after the load instead of all at once during it. Until it is read the
    -- log is empty; everything that needs it waits with EventLog:WhenReady (guild history reading,
    -- Members' rank dates, Blacklisted by, Rescan).
    self.entries, self.seen, self.ready = {}, {}, false
    self.waiting = self.waiting or {}
    self:RegisterTab()
    self:ReadInPieces()
end

-- fn runs once the saved log has been read (at once when it already has).
function EventLog:WhenReady(fn)
    if self.ready then fn() return end
    self.waiting = self.waiting or {}
    self.waiting[#self.waiting + 1] = fn
end

local READ_STEP = 250   -- saved lines read per step (LibAsync decides how many steps fit in a frame)
local readTask = LibAsync:Create(GT.name .. "_LogRead")

-- Same work as the old load (LoadPacked, ImportOldLog, Prune, the seen keys), in steps.
function EventLog:ReadInPieces()
    local packed = self.sv.packed
    local entries, lines, i, stage = {}, {}, 1, 1
    local function Step()
        if stage == 1 then
            local last = zo_min(i + READ_STEP - 1, #packed)
            for n = i, last do
                local line = packed[n]
                local e = Unpack(line)
                if e then
                    entries[#entries + 1] = e
                    lines[e] = line
                end
            end
            i = last + 1
            if i <= #packed then return true end
            self.entries, self.loadedLines = entries, lines
            self:ImportOldLog()
            self:Prune()
            stage, i = 2, 1
            return true
        end
        local list, seen = self.entries, self.seen
        local last = zo_min(i + READ_STEP * 4 - 1, #list)
        for n = i, last do
            local e = list[n]
            seen[SeenKey(e.g, GroupOfType(e.t), e.id)] = true
        end
        i = last + 1
        if i <= #list then return true end
        self:Ready()
        return false
    end
    readTask:Call(Step)
end

function EventLog:Ready()
    self.ready = true
    local waiting = self.waiting or {}
    self.waiting = {}
    for _, fn in ipairs(waiting) do fn() end
    if self.importNote and self.activated then
        U.Print("%s", self.importNote)
        self.importNote = nil
    end
    GT.Report:RefreshIfShown()
end

-- Reads the saved lines into self.entries, the list every tab and module works from.
function EventLog:LoadPacked()
    -- 2026.12.22.11 (Q221): each event's saved line is remembered until the log has been pruned, so
    -- Prune can write the kept lines back as they are instead of packing 20,000 events again.
    local entries, lines = {}, {}
    for _, line in ipairs(self.sv.packed) do
        local e = Unpack(line)
        if e then
            entries[#entries + 1] = e
            lines[e] = line
        end
    end
    self.entries = entries
    self.loadedLines = lines
end

-- 1.28.0: moves a log saved by an older version (sv.entries) into the packed log. Every event
-- is packed, read back and compared before it counts; one that doesn't come back the same stays
-- in the old log, and the old log is then never removed. The old log is left exactly as it was
-- for BACKUP_DAYS as a backup, then dropped so the saved file shrinks. Events already in the
-- packed log are skipped, so going back to an older version and forward again loses nothing.
function EventLog:ImportOldLog()
    local sv = self.sv
    local old = sv.entries
    if not old then return end
    if #old == 0 then
        sv.entries, sv.oldLogSince = nil, nil
        return
    end
    local known = {}
    for _, e in ipairs(self.entries) do known[SeenKey(e.g, GroupOfType(e.t), e.id)] = true end
    local added, failed = 0, 0
    for _, o in ipairs(old) do
        if o.g and o.id and o.ts and o.t then
            local key = SeenKey(o.g, GroupOfType(o.t), o.id)
            if not known[key] then
                local e = { g = o.g, id = o.id, ts = o.ts, t = o.t, who = WithAt(o.who) or "", target = WithAt(o.target),
                    qty = o.qty, link = o.link, amount = o.amount, rank = o.rank }
                if e.target == "" then e.target = nil end
                local line = Pack(e)
                local back = (#line <= MAX_LINE) and Unpack(line) or nil
                if back and SameEvent(e, back) then
                    known[key] = true
                    self.entries[#self.entries + 1] = back
                    if self.loadedLines then self.loadedLines[back] = line end
                    sv.packed[#sv.packed + 1] = line
                    added = added + 1
                else
                    failed = failed + 1
                end
            end
        else
            failed = failed + 1
        end
    end
    local now = GetTimeStamp()
    if added > 0 or not sv.oldLogSince then sv.oldLogSince = now end
    if failed > 0 then
        self.importNote = string.format(GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG_OF_OLD_EVENTS_COULD), failed, #old)
    elseif added > 0 then
        self.importNote = string.format(GetString(added == 1 and SI_FURYSGUILDTOOLSET_HISTORY_LOG_1_EVENT_NOW_SAVED or SI_FURYSGUILDTOOLSET_HISTORY_LOG_N_EVENTS_NOW_SAVED), LibFury.Num(added), BACKUP_DAYS)
    elseif now - sv.oldLogSince >= BACKUP_DAYS * 86400 then
        sv.entries, sv.oldLogSince = nil, nil
    end
end

-- How many events the pre-1.28.0 backup still holds (0 once it is gone).
function EventLog:OldLogCount()
    return self.sv.entries and #self.sv.entries or 0
end

function EventLog:RemoveOldLog()
    self.sv.entries, self.sv.oldLogSince = nil, nil
end

function EventLog:OnPlayerActivated()
    self.activated = true
    if self.importNote then
        U.Print("%s", self.importNote)
        self.importNote = nil
    end
end

function EventLog:Prune()
    local cutoff = GetTimeStamp() - self.sv.keepDays * 86400
    local kept = {}
    for _, e in ipairs(self.entries) do
        if e.ts >= cutoff then kept[#kept + 1] = e end
    end
    local overflow = #kept - self.sv.maxEntries
    if overflow > 0 then
        -- 2026.12.22.11 (Q221): a log already in time order (the usual case) isn't sorted again
        local inOrder = true
        for i = 2, #kept do
            if kept[i].ts < kept[i - 1].ts then inOrder = false break end
        end
        if not inOrder then table.sort(kept, function(a, b) return a.ts < b.ts end) end
        local newest = {}
        for i = overflow + 1, #kept do newest[#newest + 1] = kept[i] end
        kept = newest
    end
    self.entries = kept
    -- The saved lines follow the list: written again only when something dropped out.
    if #kept ~= #self.sv.packed then
        local packed, lines = {}, self.loadedLines
        for i, e in ipairs(kept) do packed[i] = (lines and lines[e]) or Pack(e) end
        self.sv.packed = packed
    end
    self.loadedLines = nil
    self.returns = nil
end

function EventLog:GetHistoryCategories()
    if not self.sv.enabled then return {} end
    return { GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM, GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY,
             GUILD_HISTORY_EVENT_CATEGORY_ROSTER }
end

local ROSTER_TYPES
local function RosterTypes()
    if not ROSTER_TYPES then
        ROSTER_TYPES = {
            [GUILD_HISTORY_ROSTER_EVENT_JOIN] = "join",
            [GUILD_HISTORY_ROSTER_EVENT_LEAVE] = "leave",
            [GUILD_HISTORY_ROSTER_EVENT_KICKED] = "kick",
            [GUILD_HISTORY_ROSTER_EVENT_INVITE] = "invite",
            [GUILD_HISTORY_ROSTER_EVENT_PROMOTE] = "promote",
            [GUILD_HISTORY_ROSTER_EVENT_DEMOTE] = "demote",
            [GUILD_HISTORY_ROSTER_EVENT_APPLICATION_ACCEPTED] = "app_ok",
            [GUILD_HISTORY_ROSTER_EVENT_APPLICATION_DECLINED] = "app_no",
            [GUILD_HISTORY_ROSTER_EVENT_ADDED_TO_BLACKLIST] = "bl_add",
            [GUILD_HISTORY_ROSTER_EVENT_REMOVED_FROM_BLACKLIST] = "bl_remove",
        }
    end
    return ROSTER_TYPES
end

-- One history event as a log entry ({ g, id, ts, t, who, ... }), or nil for events the log
-- doesn't keep. Also used by the Bank report (Modules/BankReport.lua) when the log is off.
function EventLog.ToEntry(guildId, category, info)
    local e = { g = guildId, id = info.eventId, ts = info.timestampS }
    if category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM then
        e.t = (info.eventType == GUILD_HISTORY_BANKED_ITEM_EVENT_REMOVED) and "item_out" or "item_in"
        e.who, e.link, e.qty = info.displayName, info.itemLink, info.quantity
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY then
        if info.currencyType ~= CURT_MONEY then return nil end
        if info.eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_WITHDRAWN then
            e.t = "gold_out"
        elseif info.eventType == GUILD_HISTORY_BANKED_CURRENCY_EVENT_DEPOSITED then
            e.t = "gold_in"
        else
            return nil -- kiosk bids, heraldry: not member activity
        end
        e.who, e.amount = info.displayName, info.amount
    elseif category == GUILD_HISTORY_EVENT_CATEGORY_ROSTER then
        e.t = RosterTypes()[info.eventType]
        if not e.t then return nil end
        e.who, e.target, e.rank = info.actingDisplayName, info.targetDisplayName, info.rankName
        if e.target == "" then e.target = nil end
    else
        return nil
    end
    if e.who == nil then e.who = "" end
    return e
end

function EventLog:OnHistoryEvent(guildId, category, info)
    local key = SeenKey(guildId, GroupOfCategory(category), info.eventId)
    if self.seen[key] then return end

    local e = EventLog.ToEntry(guildId, category, info)
    if not e then return end
    self.seen[key] = true
    table.insert(self.entries, e)
    table.insert(self.sv.packed, Pack(e))
    self.dirty = true
    self.returns = nil
end

-- 2026.12.22.01 (ESO Profiler): newest first (time, then id), the order every list shows.
function EventLog.Newer(a, b)
    if a.ts ~= b.ts then return a.ts > b.ts end
    return a.id > b.id
end

-- The log newest first, sorted once and kept until the log changes (entries added, or the
-- list replaced when it is trimmed or read again).
function EventLog:NewestFirst()
    local sorted = self.newestFirst
    if sorted and sorted.from == self.entries and sorted.count == #self.entries then return sorted.list end
    local list = {}
    for i, e in ipairs(self.entries) do list[i] = e end
    table.sort(list, EventLog.Newer)
    self.newestFirst = { from = self.entries, count = #self.entries, list = list }
    return list
end

-- Returns ---------------------------------------------------------------------

-- Matches each item withdrawal with later deposits of the same item (U.ItemKey: same item id
-- for stackable items, whatever the stack size or link numbers; same link for gear) by the
-- same member within returnHours, oldest withdrawal first. A deposit can cover several
-- withdrawals, and several deposits can cover one withdrawal.
-- Result: byEntry[withdrawal] = { taken, returned, lastTs }, byEntry[deposit] = { returnQty },
-- byId["guildId:eventId"] = the withdrawal's record (for Bank alerts).
function EventLog:GetReturns()
    if self.returns then return self.returns end
    local groups = {}
    for _, e in ipairs(self.entries) do
        if (e.t == "item_out" or e.t == "item_in") and e.who and e.link then
            local key = tostring(e.g) .. "\t" .. e.who .. "\t" .. U.ItemKey(e.link)
            local list = groups[key]
            if not list then list = {}; groups[key] = list end
            list[#list + 1] = e
        end
    end
    local byEntry, byId = {}, {}
    -- 2026.12.22.01 (ESO Profiler): one comparison function and one settings look-up per guild
    -- (was a new function per group and a look-up per deposit); a group of one needs no sort.
    local function Older(a, b)
        if a.ts ~= b.ts then return a.ts < b.ts end
        if a.t ~= b.t then return a.t == "item_out" end
        return a.id < b.id
    end
    local windowOf = {}
    for _, list in pairs(groups) do
        -- Oldest first; at the same second the withdrawal comes before the deposit.
        if #list > 1 then table.sort(list, Older) end
        local open = {}
        for _, e in ipairs(list) do
            if e.t == "item_out" then
                local r = { taken = e.qty or 1, returned = 0 }
                byEntry[e] = r
                byId[tostring(e.g) .. ":" .. tostring(e.id)] = r
                open[#open + 1] = { ts = e.ts, r = r }
            else
                local left = e.qty or 1
                local window = windowOf[e.g]
                if not window then
                    window = GT:GuildSettings(self, e.g).returnHours * 3600
                    windowOf[e.g] = window
                end
                for _, o in ipairs(open) do
                    if left == 0 then break end
                    local need = o.r.taken - o.r.returned
                    if need > 0 and e.ts - o.ts <= window then
                        local give = math.min(need, left)
                        o.r.returned = o.r.returned + give
                        o.r.lastTs = e.ts
                        left = left - give
                    end
                end
                local used = (e.qty or 1) - left
                if used > 0 then byEntry[e] = { returnQty = used } end
            end
        end
    end
    self.returns = { byEntry = byEntry, byId = byId }
    return self.returns
end

-- The return record for one item withdrawal (nil if it isn't in the log).
function EventLog:GetReturnById(guildId, eventId)
    return self:GetReturns().byId[tostring(guildId) .. ":" .. tostring(eventId)]
end

-- "whole", "partial" or "none" for a withdrawal's return record.
function EventLog.ReturnState(r)
    if not r or r.returned == 0 then return "none" end
    if r.returned >= r.taken then return "whole" end
    return "partial"
end

-- Short colored note for a withdrawal: "returned after 4m" or "returned 199 of 200".
-- With showNone, a withdrawal nothing came back for gets "not returned".
function EventLog.ReturnNote(r, takenTs, showNone)
    local state = EventLog.ReturnState(r)
    if state == "whole" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_RETURNED_AFTER), U.FormatDuration(r.lastTs - takenTs))
    elseif state == "partial" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_RETURNED_OF), r.returned, r.taken)
    elseif showNone then
        return GetString(SI_FURYSGUILDTOOLSET_NOT_RETURNED)
    end
    return nil
end

function EventLog:OnHistoryCaughtUp()
    if self.dirty then
        self.dirty = false
        GT.Report:RefreshIfShown()
    end
    self:StartGapCheck()
end

-- True when the log already holds this event (Core/History.lua: an event the gap check added
-- earlier isn't counted a second time by Bank alerts or hoppers when LibHistoire sends it later).
function EventLog:Has(guildId, category, eventId)
    if category ~= GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM and category ~= GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY
        and category ~= GUILD_HISTORY_EVENT_CATEGORY_ROSTER then return false end
    return self.seen ~= nil and self.seen[SeenKey(guildId, GroupOfCategory(category), eventId)] == true
end

-- Gap check (2026.12.09.01, Albert) --------------------------------------------

-- When LibHistoire resets a category ("Could not find managed range"), it starts again from the
-- newest piece of history and never hands over the piece before it, so those events never reach
-- the log (Dec 8: 52 minutes of bank withdrawals). The game itself still has them. The shared gap
-- check in Core/History.lua (2026.12.10.02) reads the game's own saved guild history (no server
-- requests) for the guilds that get alerts, in small steps, and hands this log what it lacks.
EventLog.gapId = "log"

function EventLog:StartGapCheck()
    if self.gapCheckStarted then return end
    for _, category in ipairs(self:GetHistoryCategories()) do
        if not GT.History:IsCaughtUp(category) then return end
    end
    self.gapCheckStarted = true
    self.gapSkip = {}   -- this session: events the log doesn't keep (kiosk bids...), so they aren't looked at again
    self.gapCategories = self:GetHistoryCategories()
    GT.History:GapStart(self)
end

function EventLog:GapWants(guildId, category)
    if not GT:IsAlertGuild(guildId) then return nil end
    local from = GetTimeStamp() - self.sv.keepDays * 86400
    -- 2026.12.09.06: a full log (maxEntries) drops its oldest events; reading those back from the
    -- game would add them again and again.
    if #self.entries >= self.sv.maxEntries then
        -- 2026.12.23.05 (full review C8: all 20,000 entries were walked up to 15 times per
        -- check). The oldest time is kept for as long as the list is the same one, same length.
        if self.oldestOf ~= self.entries or self.oldestN ~= #self.entries then
            local oldest
            for _, e in ipairs(self.entries) do
                if not oldest or e.ts < oldest then oldest = e.ts end
            end
            self.oldestOf, self.oldestN, self.oldestTs = self.entries, #self.entries, oldest
        end
        local oldest = self.oldestTs
        if oldest then from = math.max(from, oldest) end
    end
    return from
end

function EventLog:GapSkip(guildId, category, eventId)
    local key = SeenKey(guildId, GroupOfCategory(category), eventId)
    return self.seen[key] or self.gapSkip[key]
end

function EventLog:GapHandle(guildId, category, info)
    local before = #self.entries
    self:OnHistoryEvent(guildId, category, info)
    if #self.entries > before then return true end
    self.gapSkip[SeenKey(guildId, GroupOfCategory(category), info.eventId)] = true
    return false
end

function EventLog:GapDone(added)
    self.dirty = false
    -- Bank alerts and hoppers are worked out again from the log, as Rescan does: actions you
    -- already took are kept, and nothing automatic happens for these older events. An alert they
    -- make for the current period pops up as usual (2026.12.09.03).
    local bank, hoppers = GT:GetModule("bank"), GT:GetModule("hoppers")
    if bank and bank.sv then
        local oldCases = bank.sv.cases
        bank:RebuildFromLog(self.entries)
        if bank.sv.enabled then bank:AlertUncovered(oldCases) end   -- 2026.12.09.03: today's new alerts pop up
    end
    if hoppers and hoppers.sv then hoppers:RebuildFromLog(self.entries) end
    U.Tell("history", "minor", GetString(added == 1 and SI_FURYSGUILDTOOLSET_HISTORY_GAP_CHECK_1_EVENT_ADDED or SI_FURYSGUILDTOOLSET_HISTORY_GAP_CHECK_N_EVENTS_ADDED), added)
    GT.Report:RefreshIfShown()
end

-- Report tab -----------------------------------------------------------------

-- 1.34.21: the History tab (categories, filters, views) lives in Modules/HistoryTab.lua.
function EventLog:RegisterTab()
    GT.HistoryTab:Register(self)
end

-- Settings -------------------------------------------------------------------

function EventLog:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG_AND_EXPORT), state = function() return sv.enabled end, controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_A_HISTORY_LOG), getFunc = LibFury.SvGet(sv, "enabled"),
          setFunc = LibFury.SvSet(sv, "enabled"), default = defaults.enabled, requiresReload = true },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_EVENTS_FOR_DAYS), min = 7, max = 365, step = 1,
          getFunc = LibFury.SvGet(sv, "keepDays"), setFunc = LibFury.SvSet(sv, "keepDays"), default = defaults.keepDays },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_THE_LOG_IS_ALSO_SAVED_IN) },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_REMOVE_OLD_LOG_BACKUP),
          tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_VERSION_1_28_0_SAVES_THE_HISTORY_LOG), BACKUP_DAYS),
          func = function()
              GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_REMOVE_THE_OLD_LOG_BACKUP), GetString(SI_FURYSGUILDTOOLSET_REMOVE_THE_OLD_COPY_OF_THE),
                  function() self:RemoveOldLog() end)
          end,
          disabled = function() return self:OldLogCount() == 0 end,
          isDangerous = true, warning = GetString(SI_FURYSGUILDTOOLSET_REMOVES_THE_OLD_COPY_OF_THE) },
    } }
end

-- One guild's return time, inside that guild's Rules submenu (next to its bank limits).
function EventLog:BuildGuildSettings(controls, guildId)
    local g = GT:GuildSettings(self, guildId)
    controls[#controls + 1] = { type = "header", name = "Bank: put back" }
    controls[#controls + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_COUNT_A_DEPOSIT_AS_PUT_BACK), min = 1, max = 336, step = 1,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_MEMBER_DEPOSITS_THE_SAME),
        getFunc = function() return g.returnHours end,
        setFunc = function(v) g.returnHours = v; self.returns = nil; GT.Report:RefreshIfShown() end,
        default = self.defaults.returnHours }
end
