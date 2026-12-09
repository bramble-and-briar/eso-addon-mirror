-- GuildSalesLedgerBackfillActions.lua: the journal's one-time backfill from the trader history the game still holds
-- (gsl-trades, card 4; the plan's section 7 as amended, A7 and A14).
--
-- The owner, 2026-12-07: "It would be nice if we could also determine my own past sales, maybe correlate it to the
-- purchases"; "It would just be good to start tracking our data". The journal (TradesActions) keeps what happens from
-- its first load on; what came before is in the guilds' trader history, as far back as the game holds it. So once a
-- megaserver, every guild's history the game holds is walked, newest first, whatever the ledger's read ranges say, and
-- each event whose seller is the player's account is taken in as an own sale, each whose buyer is his account as a
-- purchase (Trades.HistorySale, Trades.HistoryPurchase: a record the journal holds is taken once, a purchase caught
-- live and the same purchase in the history are one). Others' events are read and left: no lookup by link for them.
-- The ledger itself is not touched: its sales, read ranges and averages are the capture's alone.
--
-- Spread over frames on the add-on's queue (Query.Enqueue), 100 events or 3 ms a slice, a slice every 100 ms, as the
-- capture reads (CaptureActions' ReadSlice). It walks only while the capture has nothing to read and no fetch under way
-- (Capture.Idle; the capture kicks it when it falls idle), and is held back while add-on memory is at 80 MB, said once a
-- wait. It is marked done in the journal (`trades.backfilled`) only after a walk that read every guild's history to its
-- end with no event unreadable, logged with its counts, a line a guild and one for the whole. A walk short of that (a
-- guild that held no event, an event the game could not give) is said with what it could not read and taken up at the
-- next load: at most one walk a load, and at most five loads in all (`trades.backfillWalks` counts the walks begun),
-- then marked done with what the last could not read on its done line (PLAN-2.md, card C; a guild with no trader and no
-- sales in 30 days holds no event for ever, and the five loads bound it). A UI reload mid-way loses the walk in hand and
-- it begins again at the next idle capture: every record it writes carries its event id, so nothing is written twice.
local GSL = GuildSalesLedger
local CaptureUtils = GSL.CaptureUtils

local Backfill = {}

local SLICE_INTERVAL_MS = 100
local SLICE_BUDGET_MS = 3
local SLICE_MAX_EVENTS = 100
local POOL_WAIT_MB = 80       -- add-on memory, all add-ons together, from which the walk waits: the game switches them off at 90
local RETRY_MS = 5000         -- a walk held back by memory looks again this often
local DAY = 86400
local MAX_WALKS = 5           -- walks begun, one a load at most, before the backfill is marked done whatever they read
Backfill.MAX_WALKS = MAX_WALKS

---@type table|nil the walk in hand: { guilds, at, lastId, me, slices, workMs, startedMs, events, sold, bought, guild,
---number (its place among the walks begun), short (what it could not read, a text a guild) }
local walk = nil
local job = nil               -- the queued slice
local due = false             -- a look again is asked for
local generation = 0          -- bumped by Forget: a look again asked before it does nothing
local waitSaid = false

local function NewCounts()
    return { found = 0, new = 0, held = 0, matched = 0 }
end

---@return integer[] the player's guilds
local function Guilds()
    local ids = {}
    for index = 1, GetNumGuilds() do
        local guildId = GetGuildId(index)
        if guildId and guildId ~= 0 then
            ids[#ids + 1] = guildId
        end
    end
    return ids
end

local function GuildName(guildId)
    local record = GSL.Store.Record(guildId)
    if record and record.name and record.name ~= "" then
        return record.name
    end
    return tostring(guildId)
end

local function Begin()
    walk = { guilds = Guilds(), at = 1, lastId = nil, me = CaptureUtils.Account(GetDisplayName()), slices = 0, workMs = 0, startedMs = GetGameTimeMilliseconds(),
        events = 0, skipped = 0, sold = NewCounts(), bought = NewCounts(), guild = nil, short = {},
        number = GSL.Trades.CountBackfillWalk() }
    if #walk.guilds == 0 then
        walk.short[1] = "no guild joined"
    end
    GSL.Log("trades: backfill begun: walk %d of %d, %d guild(s), %s", walk.number, MAX_WALKS, #walk.guilds, GSL.MemText())
end

---@param counts table
---@param what string Trades.HistorySale's or HistoryPurchase's answer
local function Tally(counts, what)
    counts.found = counts.found + 1
    if what == "written" then
        counts.new = counts.new + 1
    elseif what == "again" then
        counts.held = counts.held + 1
    elseif what == "matched" then
        counts.matched = counts.matched + 1
    end
end

---One event of a guild's history: the player's own taken in, anything else left as read.
local function Take(guildId, time, eventId, seller, buyer, link, quantity, price)
    local g = walk.guild
    g.events = g.events + 1
    if time and time > 0 and (not g.oldest or time < g.oldest) then
        g.oldest = time
    end
    if (quantity or 0) <= 0 or (price or 0) <= 0 or (time or 0) < walk.cutoff then
        return
    end
    local Trades = GSL.Trades
    if CaptureUtils.Account(seller) == walk.me then
        local what = Trades.HistorySale(guildId, eventId, link, quantity, price, time)
        Tally(walk.sold, what)
        g.sold = g.sold + 1
    elseif CaptureUtils.Account(buyer) == walk.me then
        local what = Trades.HistoryPurchase(guildId, eventId, link, quantity, price, time)
        Tally(walk.bought, what)
        g.bought = g.bought + 1
    end
end

---@param guildId integer
---@param numEvents integer the events the game held of it
---@param unreadableAt integer|nil the place of an event the game could not give, which ended its reading
local function FinishGuild(guildId, numEvents, unreadableAt)
    local g = walk.guild
    if unreadableAt then
        walk.short[#walk.short + 1] = GSL.Fmt("%s: event %d of %d could not be read", GuildName(guildId), unreadableAt, numEvents)
    elseif numEvents == 0 then
        walk.short[#walk.short + 1] = GSL.Fmt("%s: no event held", GuildName(guildId))
    end
    GSL.Log("trades: backfill %s: %d event(s) held, walked back %s; %d own sale(s) and %d purchase(s) of his", GuildName(guildId), numEvents,
        GSL.QueryUtils.Span(g.oldest and (GetTimeStamp() - g.oldest) or 0), g.sold, g.bought)
    walk.guild, walk.lastId, walk.at = nil, nil, walk.at + 1
end

local function Finish()
    local now = GetTimeStamp()
    walk.finished = true
    local short = #walk.short > 0 and table.concat(walk.short, "; ") or nil
    if short and walk.number < MAX_WALKS then
        -- A guild that held no event (the game had none of its history yet) or an event it could not give: what lies
        -- there is not taken, so not done; the next load walks again rather than leave the journal without his past.
        GSL.Log("trades: backfill walk %d of %d short of the whole, not marked done; it walks again at the next load: %s", walk.number, MAX_WALKS, short)
        return
    end
    GSL.Trades.MarkBackfilled(now)
    local s, b = walk.sold, walk.bought
    GSL.Log("trades: backfill done: %d guild(s), %d event(s) walked in %d slice(s), %d event(s) skipped for an error, %d ms of work, %d s in all; own sales: %d of his, %d new, %d held already, %d matched to one salvaged; purchases: %d of his, %d new, %d held already, %d matched to one caught live or salvaged; journal %s; %s%s",
        #walk.guilds, walk.events, walk.slices, walk.skipped, walk.workMs, math.floor((GetGameTimeMilliseconds() - walk.startedMs) / 1000),
        s.found, s.new, s.held, s.matched, b.found, b.new, b.held, b.matched, GSL.Trades.StateText(), GSL.MemText(),
        short and GSL.Fmt("; not read after %d walk(s): %s", walk.number, short) or "")
end

---One slice of the walk: up to 100 events of the guild in hand, newest first, from below the last one walked (found
---again by its id: the game numbers its events from the newest, so a new event moves every position on).
---@param deadlineMs integer
local function Slice(deadlineMs)
    local guildId = walk.guilds[walk.at]
    if not guildId then
        Finish()
        return
    end
    local category = rawget(_G, "GUILD_HISTORY_EVENT_CATEGORY_TRADER")
    local numEvents = GetNumGuildHistoryEvents(guildId, category) or 0
    if not walk.guild then
        walk.guild = { events = 0, sold = 0, bought = 0, oldest = nil }
    end
    local position = 1
    if walk.lastId then
        local function IdAt(at)
            return GetGuildHistoryEventId(guildId, category, at)
        end
        position = CaptureUtils.FirstAtOrBelow(numEvents, IdAt, walk.lastId)
        if position <= numEvents and IdAt(position) == walk.lastId then
            position = position + 1
        end
    end
    local seen = 0
    while true do
        if position > numEvents then
            FinishGuild(guildId, numEvents)
            break
        end
        local eventId, time, _redacted, _eventType, seller, buyer, link, quantity, price = GetGuildHistoryTraderEventInfo(guildId, position)
        if not eventId or eventId <= 0 then
            -- (As the capture: an event the game cannot give ends the guild's reading.)
            GSL.Count("unreadableEvents")
            FinishGuild(guildId, numEvents, position)
            break
        end
        walk.taking = eventId      -- (an event whose taking throws is skipped by it: Step)
        Take(guildId, time, eventId, seller, buyer, link, quantity, price)
        walk.taking = nil
        walk.lastId, walk.events = eventId, walk.events + 1
        position, seen = position + 1, seen + 1
        if seen >= SLICE_MAX_EVENTS or GetGameTimeMilliseconds() >= deadlineMs then
            break
        end
    end
end

---@return boolean open the walk may go on now
---@return string|nil why it may not
local function Gate()
    local Capture = GSL.Capture
    if not (Capture and Capture.Idle and Capture.Idle()) then
        return false, "capture"
    end
    local used = GSL.PoolMb()
    if used and used >= POOL_WAIT_MB then
        if not waitSaid then
            waitSaid = true
            GSL.Log("trades: backfill waits: add-on memory is at %d MB", math.floor(used))
        end
        return false, "memory"
    end
    waitSaid = false
    return true, nil
end

local Kick      -- below

local function Later(ms)
    if due then
        return
    end
    due = true
    local asked = generation
    zo_callLater(GSL.Guard("BackfillLater", function()
        if asked == generation then
            due = false
            Kick()
        end
    end), ms)
end

---Look at the walk: begun where it is due, its next slice queued where the gate is open. The capture calls it when it
---falls idle; a wait for memory looks again itself.
Kick = function()
    local Trades = GSL.Trades
    if job or due or not (Trades and Trades.Ready()) or Trades.Backfilled() or (walk and (walk.stopped or walk.finished)) then
        return      -- (a walk stopped by a fault, or one short of the whole, waits for the next load: Forget)
    end
    if not walk and Trades.BackfillWalks() >= MAX_WALKS then
        -- Five walks begun, the last of them never finished (a reload mid-way, a fault): no sixth.
        Trades.MarkBackfilled(GetTimeStamp())
        GSL.Log("trades: backfill done: %d walk(s) begun, the last not finished, none read every guild's history to its end; each finished walk's line says what it could not read; journal %s",
            Trades.BackfillWalks(), Trades.StateText())
        return
    end
    local open, why = Gate()
    if not open then
        if why == "memory" then
            Later(RETRY_MS)
        end
        return      -- (the capture busy: it kicks again when it falls idle)
    end
    if not walk then
        Begin()
    end
    walk.cutoff = GetTimeStamp() - GSL.TradesUtils.KEEP_DAYS * DAY
    job = GSL.Query.Enqueue({
        label = "trades backfill",
        -- (Each slice goes on from the one before it, so the queue's pacing counts the walk's garbage together: the
        -- events' strings, an estimated 3-4 MB over a walk at the owner's scale, A7.)
        continues = walk.slices > 0,
        Step = function(self, deadlineMs)
            if self.cancelled or not walk or walk.finished or walk.stopped then
                return true
            end
            -- The gate again, as the queue reaches the slice: a job ahead of it can take long enough for the capture to
            -- be given something to read or memory to rise. Closed: nothing done; Done asks again.
            if not Gate() then
                return true
            end
            local startedMs = GetGameTimeMilliseconds()
            local ok, err = GSL.SafeCall("BackfillSlice", Slice, math.min(deadlineMs, startedMs + SLICE_BUDGET_MS))
            walk.slices, walk.workMs = walk.slices + 1, walk.workMs + (GetGameTimeMilliseconds() - startedMs)
            if not ok and walk.taking then
                -- One event's taking threw: that event is skipped and counted, and the walk goes on below it (else the
                -- same event would throw at every slice and the walk never end).
                walk.lastId, walk.events, walk.skipped, walk.taking = walk.taking, walk.events + 1, walk.skipped + 1, nil
                walk.guild.events = walk.guild.events + 1
                GSL.Log("trades: backfill skipped event %.0f of %s: its taking threw (%s)", walk.lastId, GuildName(walk.guilds[walk.at]), tostring(err))
            elseif not ok then
                walk.stopped = true
                GSL.Log("trades: backfill stopped: slice %d threw (%s); it is not marked done, so it begins again at the next load", walk.slices, tostring(err))
            end
            if walk.finished or walk.stopped then
                self.tidy = true    -- (two collections as it ends: what the walk made is not left standing)
            end
            return true
        end,
        Done = function(self)
            if job == self then
                job = nil
            end
            if self.cancelled or not walk or walk.finished or walk.stopped then
                return
            end
            Later(SLICE_INTERVAL_MS)
        end,
    })
end
Backfill.Kick = Kick

---@return integer events walked by the walk in hand (0: none in hand)
---@return boolean finished the walk in hand has walked every guild
function Backfill.Progress()
    return walk and walk.events or 0, walk ~= nil and walk.finished == true
end

---What a UI reload does to the walk: the walk in hand and its queued slice are let go, and nothing asked before runs.
---The done mark, where set, stands (tests).
function Backfill.Forget()
    generation = generation + 1
    GSL.Query.Cancel(job)
    walk, job, due, waitSaid = nil, nil, false, false
end

---@return string
function Backfill.StateText()
    if GSL.Trades and GSL.Trades.Backfilled() then
        return "done"
    end
    if walk then
        return GSL.Fmt("walking guild %d of %d, %d event(s) walked", math.min(walk.at, #walk.guilds), #walk.guilds, walk.events)
    end
    return "not begun"
end

GSL.Backfill = Backfill

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("BackfillActions")
end
