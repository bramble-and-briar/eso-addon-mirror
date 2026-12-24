-- Streams guild history to modules through LibHistoire 2.x.
--
-- Why LibHistoire: since Update 41 the game only keeps guild history the server has sent
-- on request, in chunks, with gaps. LibHistoire keeps a gap-free "managed range" per
-- guild and category, saves it between sessions and requests missing data in the
-- background. We only remember the last eventId we processed per guild/category, so each
-- login resumes exactly where the previous session stopped.

local GT = FurysGuildToolset
local History = {}
GT.History = History

local RETRY_MS = 60 * 1000           -- LibHistoire has no cache yet for some guild: try again later
local MAX_RETRIES = 10               -- after this many tries, keep trying but only every SLOW_RETRY_MS
local SLOW_RETRY_MS = 5 * 60 * 1000
local RESTART_MS = 5 * 1000          -- 1.34.47: wait before restarting a reader LibHistoire stopped

History.pending = {}      -- [stream] = number of guild processors still replaying backlog
History.caughtUp = {}     -- [stream] = true once every started reader for it is live
History.live = {}         -- ["guildId:stream"] = true once that reader has replayed its backlog
History.readers = {}      -- 1.34.47: ["guildId:stream"] = { counted =, gone =, restarts =, stats = } per reader, kept across restarts

-- A "stream" is one category read by one reader. Most modules share the main reader, whose
-- stream is just the category number. A module with its own historyReader (the Trader week
-- totals) gets its own processors and its own saved position, so it can read the whole
-- look-back period on first use without replaying old events to the other modules.
local MAIN_READER = "main"
local function StreamKey(reader, category)
    if reader == MAIN_READER then return category end
    return reader .. ":" .. category
end

-- Copies only plain fields: LibHistoire event objects must not be stored.
local NAME_FIELDS = { "displayName", "actingDisplayName", "targetDisplayName", "sellerDisplayName", "buyerDisplayName" }

local function CopyEventInfo(event)
    local info = event:GetEventInfo()
    local copy = {}
    for k, v in pairs(info) do
        if type(v) ~= "table" then copy[k] = v end   -- plain values only; the event object must not be kept
    end
    -- Guild history gives account names without the leading "@", but every roster
    -- function (rank lookup, demote, kick, blacklist) needs it. Add it once here.
    for _, field in ipairs(NAME_FIELDS) do
        local name = copy[field]
        if name and name ~= "" and name:sub(1, 1) ~= "@" then copy[field] = "@" .. name end
    end
    return copy
end

History.CopyEventInfo = CopyEventInfo   -- also used by Modules/HistoryTab.lua

-- Gap check (2026.12.09.01; rebuilt 2026.12.10.02, Albert C1-C4) ------------------------------
-- A LibHistoire reset can leave a stretch of history its readers never get. The game itself
-- still has it in its own saved guild history (no server requests), so the History log
-- (Modules/EventLog.lua) and the raffle (Modules/Raffle.lua) read that and add what they lack.
-- C1: each module remembers, per guild and category, how far it has checked (GT.sv.gapChecked).
--     After the first full read, a check only reads what is new since then (plus an hour).
-- C2: the reading is done in small steps, never all at once. 2026.12.13.20: the steps are run
--     by a LibAsync task, which does as many in a frame as this computer has time for (before:
--     200 events every 50 ms on every computer).
-- C3: it waits while you are in combat or on a loading screen.
-- C4: one shared pass: each event is read once and handed to every module that wants it.
--
-- A module that takes part calls GT.History:GapStart(module) once its readers have caught up,
-- and has these methods:
--   module.gapId                       short name for its saved place ("log", "raffle")
--   module:GapWants(guildId, category) oldest timestamp it wants from that guild and category, or nil
--   module:GapSkip(guildId, category, eventId)  true: already has it, don't read it
--   module:GapHandle(guildId, category, info)   returns true when it added the event
--   module:GapDone(added)              once per pass, after every guild and category, when it added any

local GAP_CHECK_MS = 10 * 60 * 1000   -- a new pass every ten minutes
local GAP_FIRST_MS = 3000             -- the first pass, a few seconds after the first module is ready
local GAP_OVERLAP_S = 3600            -- each pass reads back an hour before where the last one stopped
local GAP_BUDGET = 20                 -- events looked at per step (LibAsync decides how many steps fit in a frame)
local GAP_WAIT_MS = 1000              -- in combat or on a loading screen: look again this much later
local GAP_NAME = GT.name .. "_GapCheck"
local gapTask = LibAsync:Create(GAP_NAME .. "Step")

local gap = { users = {}, jobs = nil, paused = false }

local function GapKey(user, guildId, category)
    return user.gapId .. ":" .. guildId .. ":" .. category
end

local function GapSaved()
    GT.sv.gapChecked = GT.sv.gapChecked or {}
    return GT.sv.gapChecked
end

-- Builds the jobs of one pass: one per guild and category that any module wants.
local function GapQueue()
    local now, saved, byKey, jobs = GetTimeStamp(), GapSaved(), {}, {}
    for _, user in ipairs(gap.users) do
        for _, guildId in ipairs(GT.Util.GetGuildIds()) do
            for _, category in ipairs(user.gapCategories) do
                local wants = user:GapWants(guildId, category)
                if wants then
                    local checked = saved[GapKey(user, guildId, category)]
                    local from = checked and math.max(wants, checked - GAP_OVERLAP_S) or wants
                    if from < now then
                        local jk = guildId .. ":" .. category
                        local job = byKey[jk]
                        if not job then
                            job = { guildId = guildId, category = category, started = now, newest = now, from = from, users = {} }
                            byKey[jk] = job
                            jobs[#jobs + 1] = job
                        end
                        job.from = math.min(job.from, from)
                        job.users[#job.users + 1] = { user = user, from = from }
                    end
                end
            end
        end
    end
    return jobs
end

-- Hands one event to every module that wants it and doesn't have it yet.
local function GapEvent(job, categoryData, index, ts)
    local g, c = job.guildId, job.category
    local eventId, event
    for _, u in ipairs(job.users) do
        if ts >= u.from then
            eventId = eventId or GetGuildHistoryEventId(g, c, index)
            if not u.user:GapSkip(g, c, eventId) then
                event = event or categoryData:GetEvent(index)
                local info = CopyEventInfo(event)
                if not info.isRedacted and u.user:GapHandle(g, c, info) then
                    gap.added[u.user] = (gap.added[u.user] or 0) + 1
                end
            end
        end
    end
end

local function GapFinishJob(job)
    local saved = GapSaved()
    for _, u in ipairs(job.users) do saved[GapKey(u.user, job.guildId, job.category)] = job.started end
    table.remove(gap.jobs, 1)
end

local function GapFinishPass()
    gap.jobs = nil
    for _, user in ipairs(gap.users) do
        local added = gap.added[user] or 0
        if added > 0 then user:GapDone(added) end
    end
    gap.added = nil
end

-- One step: up to GAP_BUDGET events of the first job, newest first. A step always ends between
-- two timestamps, and the next one starts just below, so new events coming in (which change the
-- index numbers) never make it skip or repeat any.
-- Returns true while there is more to read (LibAsync then calls it again).
local function GapRead()
    local job = gap.jobs and gap.jobs[1]
    if not job then GapFinishPass() return false end
    local g, c = job.guildId, job.category
    local guildData = GUILD_HISTORY_MANAGER:GetGuildData(g)
    local categoryData = guildData and guildData:GetEventCategoryData(c)
    local newestIndex, oldestIndex
    if categoryData and job.newest >= job.from then
        newestIndex, oldestIndex = GetGuildHistoryEventIndicesForTimeRange(g, c, job.newest, job.from)
    end
    if not newestIndex then GapFinishJob(job) return true end
    local count, lastTs = 0, nil
    for index = newestIndex, oldestIndex do
        local ts = GetGuildHistoryEventTimestamp(g, c, index)
        if count >= GAP_BUDGET and ts ~= lastTs then
            job.newest = lastTs - 1
            return true
        end
        GapEvent(job, categoryData, index, ts)
        count, lastTs = count + 1, ts
    end
    GapFinishJob(job)
    return true
end

local function GapStep(task)
    if gap.paused or IsUnitInCombat("player") then
        task:Delay(GAP_WAIT_MS, GapStep)
        return false
    end
    gap.busy = true
    local more = GapRead()
    gap.busy = false
    return more
end

local function GapPass()
    -- The last pass is still going. (gap.busy still set here means a step stopped on an error,
    -- which LibAsync has shown: that pass is dropped and a new one starts.)
    if gap.jobs and not gap.busy then return end
    -- 2026.12.23.05 (full review C8): not in a fight; the next check (10 minutes) looks again.
    if IsUnitInCombat("player") then return end
    gap.busy = false
    local jobs = GapQueue()
    if #jobs == 0 then gap.jobs = nil return end
    gap.jobs, gap.added = jobs, {}
    gapTask:Cancel()
    gapTask:Call(GapStep)
end

function History:GapStart(user)
    for _, u in ipairs(gap.users) do
        if u == user then return end
    end
    gap.users[#gap.users + 1] = user
    if #gap.users > 1 then return end   -- already running; the next pass includes this module too
    EVENT_MANAGER:RegisterForEvent(GAP_NAME, EVENT_PLAYER_DEACTIVATED, function() gap.paused = true end)
    EVENT_MANAGER:RegisterForEvent(GAP_NAME, EVENT_PLAYER_ACTIVATED, function() gap.paused = false end)
    zo_callLater(GapPass, GAP_FIRST_MS)
    EVENT_MANAGER:RegisterForUpdate(GAP_NAME, GAP_CHECK_MS, GapPass)
end

-- Returns a list of { reader =, category =, stream = } and the modules per stream.
local function CollectStreams()
    local wanted, subscribers = {}, {}
    for _, id in ipairs(GT.moduleOrder) do
        local module = GT.modules[id]
        if module.GetHistoryCategories then
            local reader = module.historyReader or MAIN_READER
            for _, category in ipairs(module:GetHistoryCategories() or {}) do
                local stream = StreamKey(reader, category)
                if not subscribers[stream] then
                    subscribers[stream] = {}
                    -- readAll: on first use, read everything LibHistoire has saved, not just the look-back period.
                    wanted[#wanted + 1] = { reader = reader, category = category, stream = stream, readAll = module.historyReadAll }
                end
                table.insert(subscribers[stream], module)
            end
        end
    end
    return wanted, subscribers
end

function History:FinishStream(stream, category)
    if self.caughtUp[stream] then return end
    self.caughtUp[stream] = true
    for _, module in ipairs(self.subscribers[stream] or {}) do
        if module.OnHistoryCaughtUp then module:OnHistoryCaughtUp(category) end
    end
    if self.backfill then self:MaybeFinishBackfill() end
end

-- One-time backfill (0.4.21). LibHistoire can add older history to its saved range after
-- our reader has already moved past that point (for example a guild whose history it was
-- still collecting on first run). Those events never reached the History log, so they
-- could never alert. The fix reads the look-back period again from LibHistoire's saved
-- history (no server requests), lets the History log add what it was missing, and then
-- rebuilds bank alerts and hoppers from the log, keeping what you already did with them.
-- If the game closes before it finishes, it simply runs again at the next login.
local BACKFILL_VERSION = 1

function History:PrepareBackfill()
    local sv = GT.sv
    if (sv.historyBackfill or 0) >= BACKFILL_VERSION then return end
    -- 1.34.47: a check that didn't finish last session (a guild never caught up) carries on
    -- from where it got, instead of starting the look-back period over at every login.
    if sv.historyBackfillOld then
        self.backfill = true
        self.oldCursors = sv.historyBackfillOld
    else
        local old = {}
        -- Main-reader keys are LibHistoire's own; other readers' keys start with "<reader>:".
        for key, eventId in pairs(sv.historyCursor) do
            if not self:IsOtherReaderKey(key) then old[key] = eventId end
        end
        -- 1.34.47: nothing read before (a new install) means nothing can have been missed:
        -- no check, no "History check done" line, no Rescan.
        if next(old) == nil then
            sv.historyBackfill = BACKFILL_VERSION
            return
        end
        for key in pairs(old) do sv.historyCursor[key] = nil end
        self.backfill = true
        self.oldCursors = old
        sv.historyBackfillOld = old
    end
    local log = GT:GetModule("log")
    self.logCountBefore = #log.entries
end

function History:IsOtherReaderKey(key)
    for _, id in ipairs(GT.moduleOrder) do
        local reader = GT.modules[id].historyReader
        if reader and key:sub(1, #reader + 1) == reader .. ":" then return true end
    end
    return false
end

function History:MaybeFinishBackfill()
    for _, def in ipairs(self.streams) do
        if def.reader == MAIN_READER and not self.caughtUp[def.stream] then return end
    end
    self.backfill = false
    GT.sv.historyBackfill = BACKFILL_VERSION
    GT.sv.historyBackfillOld = nil
    local log = GT:GetModule("log")
    local added = #log.entries - (self.logCountBefore or #log.entries)
    GT.Util.Print(GetString(added == 1 and SI_FURYSGUILDTOOLSET_HISTORY_CHECK_DONE_1_EVENT or SI_FURYSGUILDTOOLSET_HISTORY_CHECK_DONE_N_EVENTS), added)
    GT:Rescan()
end

-- With a guildId: true once that guild's reader has replayed its backlog, so new matches
-- deserve a live alert. Without: true once every reader for the category is live.
-- A module with its own reader passes its reader name.
function History:IsCaughtUp(category, guildId, reader)
    local stream = StreamKey(reader or MAIN_READER, category)
    if guildId then return self.live[guildId .. ":" .. stream] == true end
    return self.caughtUp[stream] == true
end

-- 1.34.47 (Albert, S4b): history is read only in the guilds ticked under "Guilds to get
-- alerts from", so LibHistoire has less to download. A module can ask for one more guild with
-- module:WantsHistoryGuild(guildId) (a raffle that takes deposits in an unticked guild's bank).
function History:WantsGuild(guildId, def)
    if GT:IsAlertGuild(guildId) then return true end
    for _, module in ipairs(self.subscribers[def.stream] or {}) do
        if module.WantsHistoryGuild and module:WantsHistoryGuild(guildId) then return true end
    end
    return false
end

-- Starts the readers of every guild that is wanted now and has none running: a guild just
-- ticked, joined, or picked for a raffle. Readers of a guild unticked later stop at the
-- next reload.
function History:CheckGuilds()
    local lib = self.lib
    if not lib then return end   -- LibHistoire isn't ready yet; Start() covers every guild then
    for _, guildId in ipairs(GT.Util.GetGuildIds()) do
        for _, def in ipairs(self.streams) do
            local reader = self:Reader(guildId, def.stream)
            if not reader.running and not reader.waiting and self:WantsGuild(guildId, def) then
                reader.gone = false
                self:StartProcessor(lib, guildId, def)
            end
        end
    end
end

-- One reader = one guild and one stream. Its state lives in History.readers so a reader that
-- LibHistoire stops (1.34.47) can be started again without counting it twice.
function History:Reader(guildId, stream)
    local readerKey = guildId .. ":" .. stream
    local reader = self.readers[readerKey]
    if not reader then
        reader = { restarts = 0 }
        self.readers[readerKey] = reader
    end
    return reader, readerKey
end

-- A reader that could not start: try again every minute at first, then every five minutes for
-- as long as you are in the guild (a guild LibHistoire has no cache for yet can take a while).
function History:RetryLater(lib, guildId, def, delayMs)
    local reader = self:Reader(guildId, def.stream)
    reader.tries = (reader.tries or 0) + 1
    reader.waiting = true
    zo_callLater(function()
        reader.waiting = false
        if reader.gone or not GT.Util.IsPlayerInGuild(guildId) then return end
        self:StartProcessor(lib, guildId, def)
    end, delayMs or (reader.tries <= MAX_RETRIES and RETRY_MS or SLOW_RETRY_MS))
end

function History:StartProcessor(lib, guildId, def)
    local category, stream = def.category, def.stream
    local reader, readerKey = self:Reader(guildId, stream)
    if reader.gone or reader.running then return false end
    -- nil while LibHistoire has no cache for this guild and category yet (e.g. a guild
    -- you just joined). Try again later instead of leaving the guild without a reader.
    local processor = lib:CreateGuildHistoryProcessor(guildId, category, GT.name)
    if not processor then
        self:RetryLater(lib, guildId, def)
        return false
    end

    -- 2026.12.13.10: a reader can keep its places somewhere else (the Trader week's are shared
    -- by all your accounts, with the totals they belong to).
    local cursors = GT.readerCursors and GT.readerCursors[def.reader] or GT.sv.historyCursor
    -- The main reader keeps LibHistoire's key; other readers prefix it with their name.
    local key = processor:GetKey()
    if def.reader ~= MAIN_READER then key = def.reader .. ":" .. key end
    if cursors[key] then
        processor:SetAfterEventId(cursors[key])
    elseif not def.readAll then
        -- A reader with readAll sets no start, so LibHistoire starts at the oldest event it has.
        local lookback = (GT.sv.firstRunLookbackDays or 30) * 86400
        processor:SetAfterEventTime(GetTimeStamp() - lookback)
    end

    local isLive = false
    local subs = self.subscribers[stream]
    -- During the one-time backfill, events up to where this reader had already got are
    -- replayed. Modules that rebuild from the History log skip them; Rescan covers them.
    local oldCursor = self.backfill and def.reader == MAIN_READER and self.oldCursors[key] or nil

    local stats = reader.stats
    if not stats then
        stats = { guildId = guildId, category = category, reader = def.reader, received = 0, oldest = nil, newest = nil, live = false, started = false, restarts = 0 }
        reader.stats = stats
        self.stats = self.stats or {}
        table.insert(self.stats, stats)
    end

    local function HandleEvent(event)
        local info = CopyEventInfo(event)
        if info.isRedacted then return end   -- redacted events can lack a timestamp
        stats.received = stats.received + 1
        stats.oldest = math.min(stats.oldest or info.timestampS, info.timestampS)
        stats.newest = math.max(stats.newest or info.timestampS, info.timestampS)
        -- 2026.12.09.01: an event already in the History log (the gap check found it in the game's
        -- own history first) is not counted again by Bank alerts or hoppers; their rebuild has it.
        local replayed = (oldCursor and info.eventId <= oldCursor) or GT.EventLog:Has(guildId, category, info.eventId)
        for _, module in ipairs(subs) do
            if not (replayed and module.rebuildsFromLog) then
                module:OnHistoryEvent(guildId, category, info, isLive)
            end
        end
        if not cursors[key] or info.eventId > cursors[key] then
            cursors[key] = info.eventId
        end
    end

    -- Next events arrive in order; missed events are gaps LibHistoire filled in later.
    processor:SetNextEventCallback(HandleEvent)
    processor:SetMissedEventCallback(HandleEvent)
    processor:SetRegisteredForFutureEventsCallback(function()
        if isLive then return end
        isLive = true
        stats.live = true
        self.live[readerKey] = true
        self:ReaderDone(reader, def)
    end)
    -- 1.34.47: LibHistoire stops every reader of a category when it resets that category
    -- (its saved range was lost). Without this the reader stayed dead until the next reload.
    -- The new reader starts after the last event this one handled, so nothing is skipped
    -- and nothing is handled twice.
    processor:SetOnStopCallback(function(reason)
        reader.running = false
        reader.processor = nil
        if reason ~= lib.StopReason.MANAGED_RANGE_LOST or reader.gone then return end
        isLive = false
        stats.live = false
        self.live[readerKey] = nil
        reader.restarts = reader.restarts + 1
        stats.restarts = reader.restarts
        self:NoteRestart(guildId, category, def.reader)
        self:RetryLater(lib, guildId, def, RESTART_MS)
    end)

    stats.started = true
    if processor:Start() then
        reader.running = true
        reader.processor = processor
        -- Counted once per stream, and only while the stream is still catching up: a restart or
        -- a guild joined later must not hold back or repeat "caught up".
        if not reader.counted and not reader.done and not self.caughtUp[stream] then
            reader.counted = true
            self.pending[stream] = (self.pending[stream] or 0) + 1
        end
        return true
    end
    self:RetryLater(lib, guildId, def)
    return false
end

-- A reader went live (or its guild was left): it no longer holds back "caught up".
function History:ReaderDone(reader, def)
    reader.done = true
    if not reader.counted then return end
    reader.counted = false
    self.pending[def.stream] = (self.pending[def.stream] or 1) - 1
    if self.pending[def.stream] <= 0 then self:FinishStream(def.stream, def.category) end
end

-- 1.34.47: a guild joined while playing gets its readers without a reload.
function History:OnGuildJoined(lib, guildId)
    for _, def in ipairs(self.streams) do
        local reader = self:Reader(guildId, def.stream)
        reader.gone = false
        if not reader.running and not reader.waiting and self:WantsGuild(guildId, def) then
            self:StartProcessor(lib, guildId, def)
        end
    end
end

-- A guild left while playing: stop its readers, and don't let one that was still loading
-- hold back "caught up" for the other guilds.
function History:OnGuildLeft(guildId)
    for _, def in ipairs(self.streams) do
        local reader, readerKey = self:Reader(guildId, def.stream)
        reader.gone = true
        self.live[readerKey] = nil
        if reader.stats then reader.stats.live = false end
        if reader.processor then reader.processor:Stop() end
        self:ReaderDone(reader, def)
    end
end

function History:Start()
    local lib = LibHistoire   -- required by the manifest (DependsOn LibHistoire>=1112)

    local streams, subscribers = CollectStreams()
    self.subscribers = subscribers
    self.streams = streams
    if #streams == 0 then return end
    self:PrepareBackfill()

    lib:OnReady(function()
        if lib:IsGuildHistorySystemDisabled() then
            GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_GUILD_HISTORY_IS_DISABLED_BY_THE))
            return
        end
        self.lib = lib
        for _, guildId in ipairs(GT.Util.GetGuildIds()) do
            for _, def in ipairs(streams) do
                if self:WantsGuild(guildId, def) then self:StartProcessor(lib, guildId, def) end
            end
        end
        for _, def in ipairs(streams) do
            if (self.pending[def.stream] or 0) == 0 then self:FinishStream(def.stream, def.category) end
        end
        -- All server requests are LibHistoire's job: it requests missing history itself and
        -- delivers new events to our processors as they arrive. A category counts as caught
        -- up only when its readers really are live; there is no timeout.
        EVENT_MANAGER:RegisterForEvent(GT.name .. "_HistoryJoined", EVENT_GUILD_SELF_JOINED_GUILD, function(_, _, _, guildId)
            -- LibHistoire needs a moment to set up its cache for the new guild.
            zo_callLater(function()
                if GT.Util.IsPlayerInGuild(guildId) then self:OnGuildJoined(lib, guildId) end
            end, RESTART_MS)
        end)
        EVENT_MANAGER:RegisterForEvent(GT.name .. "_HistoryLeft", EVENT_GUILD_SELF_LEFT_GUILD, function(_, _, _, guildId)
            self:OnGuildLeft(guildId)
        end)
    end)
end

-- /gt status ----------------------------------------------------------------

local CATEGORY_NAME = {}
local function CategoryName(category)
    if not next(CATEGORY_NAME) then
        CATEGORY_NAME[GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM] = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS)
        CATEGORY_NAME[GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY] = GetString(SI_FURYSGUILDTOOLSET_BANK_GOLD)
        CATEGORY_NAME[GUILD_HISTORY_EVENT_CATEGORY_ROSTER] = GetString(SI_FURYSGUILDTOOLSET_ROSTER)
        CATEGORY_NAME[GUILD_HISTORY_EVENT_CATEGORY_TRADER] = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES)
    end
    return CATEGORY_NAME[category] or tostring(category)
end

-- One chat line per reader and session is enough; /gt status shows the count.
function History:NoteRestart(guildId, category, readerName)
    if readerName ~= MAIN_READER then return end
    local reader = self:Reader(guildId, StreamKey(readerName, category))
    if reader.restarts > 1 then return end
    GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_LIBHISTOIRE_RESET_ITS_SAVED_HISTORY_FOR),
        CategoryName(category), GT.Util.GuildName(guildId))
end

function History:PrintStatus()
    local U = GT.Util
    if not self.stats or #self.stats == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_HISTORY_READERS_ARE_RUNNING_YET))
        return
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_HISTORY_THIS_SESSION_SERVER_REQUESTS_ARE))
    for _, guildId in ipairs(U.GetGuildIds()) do
        local parts = {}
        for _, stats in ipairs(self.stats) do
            if stats.guildId == guildId then
                local range = stats.oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_TO_2), os.date("%m-%d", stats.oldest), os.date("%m-%d %H:%M", stats.newest)) or ""
                local label = CategoryName(stats.category)
                if stats.reader ~= MAIN_READER then label = stats.reader .. " " .. label end
                parts[#parts + 1] = string.format("%s %d%s%s%s", label, stats.received, range,
                    stats.live and "" or GetString(SI_FURYSGUILDTOOLSET_STILL_LOADING),
                    (stats.restarts or 0) > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_RESTARTED_TIMES_AFTER_A_LIBHISTOIRE_RESET), stats.restarts) or "")
            end
        end
        U.Print("%s%s: %s", U.GuildName(guildId), GT:IsAlertGuild(guildId) and "" or GetString(SI_FURYSGUILDTOOLSET_NOT_TICKED),
            #parts > 0 and table.concat(parts, ", ")
            or (GT:IsAlertGuild(guildId) and (GetString(SI_FURYSGUILDTOOLSET_NO_READER_LIBHISTOIRE_HAS_NO_CACHE))
                or GetString(SI_FURYSGUILDTOOLSET_NO_HISTORY_READ_TICK_IT_IN)))
    end
end
