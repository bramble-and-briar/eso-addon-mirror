-- Event Log: keeps a searchable record of past guild events (bank items, bank gold and roster changes)
-- for every guild, shows them in a "History" tab with filters, and exports them as tab-separated text
-- for Excel, Google Sheets or Discord. It sees everything LibHistoire has for each guild from the
-- first-run look-back onward, and keeps it for "keepDays" even after the game's own history window has
-- moved on.

local GT = FurysGuildToolset
local U = GT.Util

local EventLog = GT:RegisterModule("log", {})
GT.EventLog = EventLog   -- the Bank report uses EventLog.ToEntry

EventLog.defaults = {
    enabled = false,   -- every feature starts turned off on a new install
    keepDays = 90,
    maxEntries = 40000,
    returnHours = 72,   -- a deposit of the same item by the same member within this time counts as a return
    -- History tab filters, saved so they stay as you left them after a reload or relog. Cat (All,
    -- Roster, Bank items, ...), type, when, guild, view; see Modules/HistoryTab.lua.
    filter = { cat = "all", type = "all", when = "7", guildId = 0, view = "events", search = "" },
    -- The newest events, one line of text each: "g;id;ts;t;who;target;qty;link;amount;rank". Older ones
    -- are in packed.tight (see "Tight form"). While the addon runs, self.entries holds all of them as
    -- tables.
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
    -- Read from LibHistoire by the History tab when shown, never saved in the log.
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

-- The ids known for one guild and group, made when missing: seen[guildId][group][eventId] = true.
local function IdsOf(seen, guildId, group)
    local guild = seen[guildId]
    if not guild then guild = {}; seen[guildId] = guild end
    local ids = guild[group]
    if not ids then ids = {}; guild[group] = ids end
    return ids
end

-- Settings each guild has its own copy of (see GT:GuildSettings).
EventLog.guildKeys = { "returnHours" }

-- Packed lines

-- One event as one line of text. Text that could hold a separator is escaped (%3B), so any
-- name, rank or item link comes back exactly as it went in.
local ESCAPES = { [";"] = "%3B", ["~"] = "%7E", ["%"] = "%25", ["\n"] = "%0A", ["\r"] = "%0D" }

local function PackText(value)
    if value == nil then return "" end
    local text = tostring(value)
    if text:find("[;~%%\n\r]") then text = text:gsub("[;~%%\n\r]", ESCAPES) end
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

-- One event as a table. The fields an event may lack are set one by one: with all ten named in the
-- constructor each table takes twice the memory.
local function Row(g, id, ts, t, who, target, qty, link, amount, rank)
    local e = { g = g, id = id, ts = ts, t = t, who = who or "" }
    if target then e.target = target end
    if qty then e.qty = qty end
    if link then e.link = link end
    if amount then e.amount = amount end
    if rank then e.rank = rank end
    return e
end

-- nil for a line that isn't an event (it is then left out of the log).
local function Unpack(line)
    local g, id, ts, t, who, target, qty, link, amount, rank = line:match(LINE_PATTERN)
    g, id, ts = tonumber(g), tonumber(id), tonumber(ts)
    if not g or not id or not ts or t == "" then return nil end
    return Row(g, id, ts, UnpackText(t), UnpackText(who), UnpackText(target), tonumber(qty), UnpackText(link),
        tonumber(amount), UnpackText(rank))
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

-- Tight form

-- sv.packed.tight holds the older events: many to a string, each name, link and rank once in a word
-- list, id and time as the step from the guild's event before it. docs/CODE-NOTES.md has the format. It
-- sits inside sv.packed because Account Sync and the full reset already treat that as the log.
local JOIN = "~"
local TIGHT_FULL = 1800      -- a string this long is closed; one more event never passes MAX_LINE
local TIGHTEN_AT = 250       -- plain lines waiting before they are written in the tight form
local NO_FIELDS = (";"):rep(9)

local function OpenList()
    return { list = {}, parts = {}, size = 0 }
end

local function CloseString(out)
    if #out.parts > 0 then out.list[#out.list + 1] = table.concat(out.parts, JOIN) end
    out.parts, out.size = {}, 0
end

local function AddPart(out, part)
    out.parts[#out.parts + 1] = part
    out.size = out.size + #part + 1
end

local function NewWriter(words)
    local known = {}
    for n, word in ipairs(words) do known[PackText(word)] = n end
    return { known = known, count = #words, words = OpenList(), lines = OpenList(), last = {} }
end

-- The number of a text in the word list ("" for no text).
local function WordNumber(writer, text)
    if text == "" then return "" end
    local n = writer.known[text]
    if n then return n end
    n = writer.count + 1
    writer.count, writer.known[text] = n, n
    if writer.words.size + #text >= TIGHT_FULL then CloseString(writer.words) end
    AddPart(writer.words, text)
    return n
end

local function WriteTight(writer, e)
    if writer.lines.size >= TIGHT_FULL then
        CloseString(writer.lines)
        writer.last = {}
    end
    local last = writer.last[e.g] or { id = 0, ts = 0 }
    writer.last[e.g] = last
    local line = table.concat({ WordNumber(writer, PackNumber(e.g)), PackNumber(e.id - last.id), PackNumber(e.ts - last.ts),
        WordNumber(writer, PackText(e.t)), WordNumber(writer, PackText(e.who)), WordNumber(writer, PackText(e.target)),
        PackNumber(e.qty), WordNumber(writer, PackText(e.link)), PackNumber(e.amount), WordNumber(writer, PackText(e.rank)) }, ";")
    last.id, last.ts = e.id, e.ts
    AddPart(writer.lines, (line:gsub(";+$", "")))
end

local function ReadWords(strings)
    local words = {}
    for _, text in ipairs(strings) do
        for word in text:gmatch("[^~]+") do words[#words + 1] = UnpackText(word) end
    end
    return words
end

-- Adds one string's events to the list. Returns the time of its newest one.
local function ReadTight(text, words, entries)
    local ids, times, newest = {}, {}, 0
    for line in text:gmatch("[^~]+") do
        local g, id, ts, t, who, target, qty, link, amount, rank = (line .. NO_FIELDS):match(LINE_PATTERN)
        id, ts = (ids[g] or 0) + tonumber(id), (times[g] or 0) + tonumber(ts)
        ids[g], times[g] = id, ts
        if ts > newest then newest = ts end
        entries[#entries + 1] = Row(tonumber(words[tonumber(g)]), id, ts, words[tonumber(t)], words[tonumber(who)],
            words[tonumber(target)], tonumber(qty), words[tonumber(link)], tonumber(amount), words[tonumber(rank)])
    end
    return newest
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
    if self.filter.group == "returns" then self.filter.group = "items" end  -- merged into Bank items
    -- The cap has no setting, but older versions saved theirs (50000, later 20000).
    if (sv.settingsVersion or 1) < 3 then
        sv.maxEntries = EventLog.defaults.maxEntries
        sv.settingsVersion = 3
    end
    -- The saved log (up to 40,000 events) is read in small pieces after the load instead of all at once
    -- during it.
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
local TIGHT_STEP = 4    -- strings of the tight form read per step (about as many events)
local readTask = LibAsync:Create(GT.name .. "_LogRead")
local tightTask = LibAsync:Create(GT.name .. "_LogTighten")

-- Reads the saved log in steps, then drops what is too old, then fills the seen ids.
function EventLog:ReadInPieces()
    local steps = { self.ReadTightStep, self.ReadPlainStep, self.ReadSeenStep }
    local load = { packed = self.sv.packed, tight = self.sv.packed.tight, entries = {}, lines = {},
        newest = {}, ends = {}, at = 1 }
    if load.tight then load.words = ReadWords(load.tight.words) end
    local stage = 1
    readTask:Call(function()
        if steps[stage](self, load) then return true end
        stage, load.at = stage + 1, 1
        if steps[stage] then return true end
        self:Ready()
        self:Tighten()
        return false
    end)
end

-- Each step returns true while it has more to read.
function EventLog:ReadTightStep(load)
    local strings = load.tight and load.tight.lines or {}
    local last = zo_min(load.at + TIGHT_STEP - 1, #strings)
    for n = load.at, last do
        load.newest[n] = ReadTight(strings[n], load.words, load.entries)
        load.ends[n] = #load.entries
    end
    load.at = last + 1
    return load.at <= #strings
end

function EventLog:ReadPlainStep(load)
    local packed, entries = load.packed, load.entries
    -- The first lines may be in the tight form too: those are only compared.
    local held = load.tight and load.tight.from or 0
    load.plain = load.plain or #entries
    local last = zo_min(load.at + READ_STEP - 1, #packed)
    for n = load.at, last do
        local e = Unpack(packed[n])
        if n > held then
            if e then
                entries[#entries + 1] = e
                load.lines[#entries] = packed[n]
            end
        else
            local back = entries[load.plain - held + n]
            load.differs = load.differs or not (e and back and SameEvent(e, back))
        end
    end
    load.at = last + 1
    if load.at <= #packed then return true end
    if held > 0 and load.differs then return self:UndoTighten(load) end
    self:FinishReading(load)
    return false
end

-- What came back from the saved file isn't what was written: the plain lines count, and the strings
-- made from them go. This version doesn't try again.
function EventLog:UndoTighten(load)
    local tight = load.tight
    for n = #tight.lines, tight.linesBefore + 1, -1 do tight.lines[n], load.ends[n], load.newest[n] = nil, nil, nil end
    for n = #tight.words, tight.wordsBefore + 1, -1 do tight.words[n] = nil end
    for n = #load.entries, (load.ends[tight.linesBefore] or 0) + 1, -1 do load.entries[n] = nil end
    tight.from, tight.linesBefore, tight.wordsBefore = nil, nil, nil
    tight.failed = GT.version
    load.differs, load.plain, load.at = nil, nil, 1
    return true
end

function EventLog:FinishReading(load)
    self.entries = load.entries
    self:ImportOldLog()
    self:Prune(load)
end

function EventLog:ReadSeenStep(load)
    local list, seen = self.entries, self.seen
    local last = zo_min(load.at + READ_STEP * 4 - 1, #list)
    for n = load.at, last do
        local e = list[n]
        IdsOf(seen, e.g, GroupOfType(e.t))[e.id] = true
    end
    load.at = last + 1
    return load.at <= #list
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

-- Moves a log saved by an older version (sv.entries) into the packed log. Every event is packed, read
-- back and compared before it counts; one that doesn't come back the same stays in the old log, and
-- the old log is then never removed.
function EventLog:ImportOldLog()
    local sv = self.sv
    local old = sv.entries
    if not old then return end
    if #old == 0 then
        sv.entries, sv.oldLogSince = nil, nil
        return
    end
    local known = {}
    for _, e in ipairs(self.entries) do IdsOf(known, e.g, GroupOfType(e.t))[e.id] = true end
    local added, failed = 0, 0
    -- One old entry: 1 when added, 0 when the log has it already, nil when it can't be kept whole.
    local function Take(o)
        if not (o.g and o.id and o.ts and o.t) then return nil end
        local ids = IdsOf(known, o.g, GroupOfType(o.t))
        if ids[o.id] then return 0 end
        local e = { g = o.g, id = o.id, ts = o.ts, t = o.t, who = WithAt(o.who) or "", target = WithAt(o.target),
            qty = o.qty, link = o.link, amount = o.amount, rank = o.rank }
        if e.target == "" then e.target = nil end
        local line = Pack(e)
        local back = (#line <= MAX_LINE) and Unpack(line) or nil
        if not (back and SameEvent(e, back)) then return nil end
        ids[o.id] = true
        self.entries[#self.entries + 1] = back
        sv.packed[#sv.packed + 1] = line
        return 1
    end
    for _, o in ipairs(old) do
        local took = Take(o)
        added, failed = added + (took or 0), failed + (took and 0 or 1)
    end
    local now = GetTimeStamp()
    if added > 0 or not sv.oldLogSince then sv.oldLogSince = now end
    if failed > 0 then
        self.importNote = string.format(GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG_OF_OLD_EVENTS_COULD), failed, #old)
    elseif added > 0 then
        self.importNote = string.format(GetString(added == 1 and SI_FURYSGUILDTOOLSET_HISTORY_LOG_1_EVENT_NOW_SAVED
                or SI_FURYSGUILDTOOLSET_HISTORY_LOG_N_EVENTS_NOW_SAVED),
            LibFury.Num(added), BACKUP_DAYS)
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

-- The oldest time that stays: keepDays back, or later when more than maxEntries events are newer.
function EventLog:OldestKept()
    local cutoff = GetTimeStamp() - self.sv.keepDays * 86400
    local times = {}
    for _, e in ipairs(self.entries) do
        if e.ts >= cutoff then times[#times + 1] = e.ts end
    end
    local overflow = #times - self.sv.maxEntries
    if overflow <= 0 then return cutoff end
    table.sort(times)
    return times[overflow + 1]
end

-- Drops the events that are too old, from the list and from the saved log. A string of the tight form
-- goes once all its events are too old; until then the old ones in it are left out here at each load.
function EventLog:Prune(load)
    local oldest = self:OldestKept()
    local kept, plainEvents, packed, tight = {}, {}, {}, load.tight
    for i, e in ipairs(self.entries) do
        if e.ts >= oldest then kept[#kept + 1] = e end
        if i > load.plain and e.ts >= oldest then
            plainEvents[#plainEvents + 1] = e
            packed[#packed + 1] = load.lines[i] or Pack(e)
        end
    end
    self.entries, self.plainEvents, self.returns = kept, plainEvents, nil
    packed.tight = tight
    self.sv.packed = packed
    if not tight then return end
    local lines = {}
    for n, text in ipairs(tight.lines) do
        if load.newest[n] >= oldest then lines[#lines + 1] = text end
    end
    tight.lines, tight.from, tight.linesBefore, tight.wordsBefore = lines, nil, nil, nil
end

-- Moves the plain lines read at this load into the tight form, in steps. The plain lines stay in the
-- saved file until the next load has read the new strings back (see ReadPlainStep).
function EventLog:Tighten()
    local events, tight = self.plainEvents, self.sv.packed.tight
    self.plainEvents = nil
    if tight and tight.failed == GT.version then return end
    local words = tight and ReadWords(tight.words) or {}
    -- Words are never dropped, so after a long time most belong to events long gone: start over
    local plain
    if tight and #words > (tight.wordsAtStart or 0) * 2 + 1000 then
        events, tight, words, plain = self.entries, nil, {}, {}
    end
    if #events < TIGHTEN_AT then return end
    local writer, at, count = NewWriter(words), 1, #events
    tightTask:Call(function()
        local last = zo_min(at + READ_STEP - 1, count)
        for n = at, last do
            WriteTight(writer, events[n])
            if plain then plain[n] = Pack(events[n]) end
        end
        at = last + 1
        if at <= count then return true end
        self:SaveTight(writer, tight, count, plain)
        return false
    end)
end

function EventLog:SaveTight(writer, tight, count, plain)
    CloseString(writer.words)
    CloseString(writer.lines)
    if plain then
        for n = count + 1, #self.entries do plain[n] = Pack(self.entries[n]) end
        self.sv.packed = plain
    end
    tight = tight or { words = {}, lines = {}, wordsAtStart = writer.count }
    tight.from, tight.linesBefore, tight.wordsBefore, tight.failed = count, #tight.lines, #tight.words, nil
    for _, text in ipairs(writer.words.list) do tight.words[#tight.words + 1] = text end
    for _, text in ipairs(writer.lines.list) do tight.lines[#tight.lines + 1] = text end
    self.sv.packed.tight = tight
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
    local ids = IdsOf(self.seen, guildId, GroupOfCategory(category))
    if ids[info.eventId] then return end

    local e = EventLog.ToEntry(guildId, category, info)
    if not e then return end
    ids[info.eventId] = true
    table.insert(self.entries, e)
    table.insert(self.sv.packed, Pack(e))
    self.dirty = true
    self.returns = nil
end

-- Newest first (time, then id), the order every list shows.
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

-- Returns

-- A deposit counts against the oldest open withdrawals inside the window. Returns how many it covered.
local function PutBack(open, e, window)
    local left = e.qty or 1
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
    return (e.qty or 1) - left
end

-- Matches each item withdrawal with later deposits of the same item (U.ItemKey: same item id for
-- stackable items, whatever the stack size or link numbers; same link for gear) by the same member
-- within returnHours, oldest withdrawal first.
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
    local byEntry = {}
    -- One comparison function and one settings look-up per guild (was a new function per group and a
    -- look-up per deposit); a group of one needs no sort.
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
                open[#open + 1] = { ts = e.ts, r = r }
            else
                windowOf[e.g] = windowOf[e.g] or GT:GuildSettings(self, e.g).returnHours * 3600
                local used = PutBack(open, e, windowOf[e.g])
                byEntry[e] = used > 0 and { returnQty = used } or byEntry[e]
            end
        end
    end
    self.returns = { byEntry = byEntry }
    return self.returns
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
    return self.seen ~= nil and IdsOf(self.seen, guildId, GroupOfCategory(category))[eventId] == true
end

-- Gap check

-- When LibHistoire resets a category ("Could not find managed range"), it starts again from the newest
-- piece of history and never hands over the piece before it, so those events never reach the log (Dec
-- 8: 52 minutes of bank withdrawals). The game itself still has them.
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

local function OldestTs(entries)
    local oldest
    for _, e in ipairs(entries) do
        if not oldest or e.ts < oldest then oldest = e.ts end
    end
    return oldest
end

function EventLog:GapWants(guildId, category)
    if not GT:IsAlertGuild(guildId) then return nil end
    local from = GetTimeStamp() - self.sv.keepDays * 86400
    -- A full log (maxEntries) drops its oldest events; reading those back from the game would add them
    -- again and again.
    if #self.entries >= self.sv.maxEntries then
        -- The oldest time is kept for as long as the list is the same one, same length.
        if self.oldestOf ~= self.entries or self.oldestN ~= #self.entries then
            self.oldestOf, self.oldestN, self.oldestTs = self.entries, #self.entries, OldestTs(self.entries)
        end
        local oldest = self.oldestTs
        if oldest then from = math.max(from, oldest) end
    end
    return from
end

function EventLog:GapSkip(guildId, category, eventId)
    local group = GroupOfCategory(category)
    return IdsOf(self.seen, guildId, group)[eventId] or IdsOf(self.gapSkip, guildId, group)[eventId]
end

function EventLog:GapHandle(guildId, category, info)
    local before = #self.entries
    self:OnHistoryEvent(guildId, category, info)
    if #self.entries > before then return true end
    IdsOf(self.gapSkip, guildId, GroupOfCategory(category))[info.eventId] = true
    return false
end

function EventLog:GapDone(added)
    self.dirty = false
    -- Bank alerts and hoppers are worked out again from the log, as Rescan does: actions you already
    -- took are kept. An alert they make for the current period pops up as usual, and auto-demote acts on
    -- it; nothing automatic happens for older days.
    local bank, hoppers = GT:GetModule("bank"), GT:GetModule("hoppers")
    if bank and bank.sv then
        local oldCases = bank.sv.cases
        bank:RebuildFromLog(self.entries)
        if bank.sv.enabled then bank:AlertUncovered(oldCases) end   -- today's new alerts pop up
    end
    if hoppers and hoppers.sv then hoppers:RebuildFromLog(self.entries) end
    U.Tell("history", "minor",
        GetString(added == 1 and SI_FURYSGUILDTOOLSET_HISTORY_GAP_CHECK_1_EVENT_ADDED
            or SI_FURYSGUILDTOOLSET_HISTORY_GAP_CHECK_N_EVENTS_ADDED),
        added)
    GT.Report:RefreshIfShown()
end

-- Report tab

-- The History tab (categories, filters, views) lives in Modules/HistoryTab.lua.
function EventLog:RegisterTab()
    GT.HistoryTab:Register(self)
end

-- Settings

function EventLog:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_HISTORY_LOG_AND_EXPORT),
        state = function() return sv.enabled end, controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_A_HISTORY_LOG), getFunc = LibFury.SvGet(sv, "enabled"),
          setFunc = LibFury.SvSet(sv, "enabled"), default = defaults.enabled, requiresReload = true },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_EVENTS_FOR_DAYS), min = 7, max = 365, step = 1,
          getFunc = LibFury.SvGet(sv, "keepDays"), setFunc = LibFury.SvSet(sv, "keepDays"), default = defaults.keepDays },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_THE_LOG_IS_ALSO_SAVED_IN) },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_REMOVE_OLD_LOG_BACKUP),
          tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_VERSION_1_28_0_SAVES_THE_HISTORY_LOG), BACKUP_DAYS),
          func = function()
              GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_REMOVE_THE_OLD_LOG_BACKUP),
                  GetString(SI_FURYSGUILDTOOLSET_REMOVE_THE_OLD_COPY_OF_THE),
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
    controls[#controls + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_COUNT_A_DEPOSIT_AS_PUT_BACK), min = 1, max = 336,
        step = 1,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_MEMBER_DEPOSITS_THE_SAME),
        getFunc = function() return g.returnHours end,
        setFunc = function(v) g.returnHours = v; self.returns = nil; GT.Report:RefreshIfShown() end,
        default = self.defaults.returnHours }
end
