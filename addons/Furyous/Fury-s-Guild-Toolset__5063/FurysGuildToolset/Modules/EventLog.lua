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
    item_out   = { label = "Withdrew item",    group = "items" },
    item_in    = { label = "Deposited item",   group = "items" },
    gold_out   = { label = "Withdrew gold",    group = "gold" },
    gold_in    = { label = "Deposited gold",   group = "gold" },
    join       = { label = "Joined",           group = "roster" },
    leave      = { label = "Left",             group = "roster" },
    kick       = { label = "Kicked",           group = "roster" },
    invite     = { label = "Invited",          group = "roster" },
    promote    = { label = "Promoted",         group = "roster" },
    demote     = { label = "Demoted",          group = "roster" },
    app_ok     = { label = "Accepted application", group = "roster" },
    app_no     = { label = "Declined application", group = "roster" },
    bl_add     = { label = "Blacklisted",      group = "roster" },
    bl_remove  = { label = "Removed from blacklist", group = "roster" },
    -- 1.34.21: read from LibHistoire by the History tab when shown, never saved in the log.
    kiosk_bid    = { label = "Bid on a trader",   group = "gold" },
    kiosk_buy    = { label = "Hired a trader",    group = "gold" },
    kiosk_refund = { label = "Bid refunded",      group = "gold" },
    heraldry     = { label = "Paid for heraldry", group = "gold" },
    sale         = { label = "Sold",              group = "trader" },
    milestone    = { label = "Unlock",            group = "milestone" },
    activity     = { label = "Customization",     group = "activity" },
    ava          = { label = "Alliance War",      group = "ava" },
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
    self:LoadPacked()
    self:ImportOldLog()
    self:Prune()
    self.seen = {}
    for _, e in ipairs(self.entries) do
        self.seen[SeenKey(e.g, GroupOfType(e.t), e.id)] = true
    end
    self:RegisterTab()
end

-- Reads the saved lines into self.entries, the list every tab and module works from.
function EventLog:LoadPacked()
    local entries = {}
    for _, line in ipairs(self.sv.packed) do
        local e = Unpack(line)
        if e then entries[#entries + 1] = e end
    end
    self.entries = entries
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
        self.importNote = string.format("History log: %d of %d old events could not be moved to the smaller format. They are still safe in the old log, which stays in your saved file. Please report this in the addon's comments.", failed, #old)
    elseif added > 0 then
        self.importNote = string.format("History log: %s %s now saved in the new smaller format, each one checked. The old copy stays in your saved file as a backup for %d days.", ZO_CommaDelimitNumber(added), added == 1 and "event is" or "events are", BACKUP_DAYS)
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
        table.sort(kept, function(a, b) return a.ts < b.ts end)
        local newest = {}
        for i = overflow + 1, #kept do newest[#newest + 1] = kept[i] end
        kept = newest
    end
    self.entries = kept
    -- The saved lines follow the list: written again only when something dropped out.
    if #kept ~= #self.sv.packed then
        local packed = {}
        for i, e in ipairs(kept) do packed[i] = Pack(e) end
        self.sv.packed = packed
    end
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
    for _, list in pairs(groups) do
        -- Oldest first; at the same second the withdrawal comes before the deposit.
        table.sort(list, function(a, b)
            if a.ts ~= b.ts then return a.ts < b.ts end
            if a.t ~= b.t then return a.t == "item_out" end
            return a.id < b.id
        end)
        local open = {}
        for _, e in ipairs(list) do
            if e.t == "item_out" then
                local r = { taken = e.qty or 1, returned = 0 }
                byEntry[e] = r
                byId[tostring(e.g) .. ":" .. tostring(e.id)] = r
                open[#open + 1] = { ts = e.ts, r = r }
            else
                local left = e.qty or 1
                for _, o in ipairs(open) do
                    if left == 0 then break end
                    local need = o.r.taken - o.r.returned
                    if need > 0 and e.ts - o.ts <= GT:GuildSettings(self, e.g).returnHours * 3600 then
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
        return string.format("|c5EE6A0returned after %s|r", U.FormatDuration(r.lastTs - takenTs))
    elseif state == "partial" then
        return string.format("|cFFC857returned %d of %d|r", r.returned, r.taken)
    elseif showNone then
        return "|cFF6B86not returned|r"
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
-- the log (Dec 8: 52 minutes of bank withdrawals). The game itself still has them. This reads
-- the game's own saved guild history (no server requests) for the guilds that get alerts and
-- adds what the log is missing: the whole keep period once every category is caught up after
-- login, then the last two days every ten minutes.
local GAP_CHECK_MS = 10 * 60 * 1000
local GAP_RECENT_S = 2 * 86400

function EventLog:StartGapCheck()
    if self.gapCheckStarted then return end
    for _, category in ipairs(self:GetHistoryCategories()) do
        if not GT.History:IsCaughtUp(category) then return end
    end
    self.gapCheckStarted = true
    self.gapSkip = {}   -- this session: events the log doesn't keep (kiosk bids...), so they aren't looked at again
    zo_callLater(function() self:GapCheck(self.sv.keepDays * 86400) end, 2000)
    -- (GapCheck never reads further back than the oldest event the log still keeps once it is
    -- full, so events the size limit dropped don't come back at every login.)
    EVENT_MANAGER:RegisterForUpdate(GT.name .. "_GapCheck", GAP_CHECK_MS, function() self:GapCheck(GAP_RECENT_S) end)
end

-- Adds the events of one guild and category from `seconds` ago up to now that the log lacks.
function EventLog:FillFromGame(guildId, category, seconds)
    local group, added = GroupOfCategory(category), 0
    local function Skip(eventId)
        local key = SeenKey(guildId, group, eventId)
        return self.seen[key] or self.gapSkip[key]
    end
    GT.History.ForEachGameEvent(guildId, category, seconds, Skip, function(info)
        local before = #self.entries
        self:OnHistoryEvent(guildId, category, info)
        if #self.entries > before then
            added = added + 1
        else
            self.gapSkip[SeenKey(guildId, group, info.eventId)] = true
        end
    end)
    return added
end

function EventLog:GapCheck(seconds)
    -- 2026.12.09.06: a full log (maxEntries) drops its oldest events; reading those back from the
    -- game would add them again at every login.
    if #self.entries >= self.sv.maxEntries then
        local oldest
        for _, e in ipairs(self.entries) do
            if not oldest or e.ts < oldest then oldest = e.ts end
        end
        if oldest then seconds = math.min(seconds, GetTimeStamp() - oldest) end
    end
    local added = 0
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            for _, category in ipairs(self:GetHistoryCategories()) do
                added = added + self:FillFromGame(guildId, category, seconds)
            end
        end
    end
    if added == 0 then return end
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
    U.Print("History gap check: %d %s LibHistoire skipped %s added from the game's own guild history.", added,
        added == 1 and "event" or "events", added == 1 and "was" or "were")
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
    options[#options + 1] = { type = "submenu", name = "History log and export", state = function() return sv.enabled end, controls = {
        { type = "checkbox", name = "Keep a history log", getFunc = function() return sv.enabled end,
          setFunc = function(v) sv.enabled = v end, default = defaults.enabled, requiresReload = true },
        { type = "slider", name = "Keep events for (days)", min = 7, max = 365, step = 1,
          getFunc = function() return sv.keepDays end, setFunc = function(v) sv.keepDays = v end, default = defaults.keepDays },
        { type = "description", text = "The log is also saved in SavedVariables/FurysGuildToolset.lua after you log out or /reloadui, if you want the raw data. Each event is one line: guild id; event id; time; type; member; target; quantity; item link; gold; rank." },
        { type = "button", name = "Remove old log backup",
          tooltip = "Version 1.28.0 saves the History log in a smaller format and keeps the old copy in your saved file as a backup for " .. BACKUP_DAYS .. " days. Click to remove that backup now, so your saved file shrinks at your next logout or /reloadui. The History log itself is not touched. Asks first. Greyed out when there is no backup.",
          func = function()
              GT.Actions.Confirm("Remove the old log backup", "Remove the old copy of the History log for good?\n\nThe log in the new format stays. This can't be undone.",
                  function() self:RemoveOldLog() end)
          end,
          disabled = function() return self:OldLogCount() == 0 end,
          isDangerous = true, warning = "Removes the old copy of the History log for good. The log in the new format stays." },
    } }
end

-- One guild's return time, inside that guild's Rules submenu (next to its bank limits).
function EventLog:BuildGuildSettings(controls, guildId)
    local g = GT:GuildSettings(self, guildId)
    controls[#controls + 1] = { type = "header", name = "Bank: put back" }
    controls[#controls + 1] = { type = "slider", name = "Count a deposit as put back within (hours)", min = 1, max = 336, step = 1,
        tooltip = "When a member deposits the same item they withdrew within this time, the withdrawal is marked as put back, whole or partly used. Stacks put back whole don't count toward bank alert limits. After changing this, click Rescan alerts.",
        getFunc = function() return g.returnHours end,
        setFunc = function(v) g.returnHours = v; self.returns = nil; GT.Report:RefreshIfShown() end,
        default = self.defaults.returnHours }
end
