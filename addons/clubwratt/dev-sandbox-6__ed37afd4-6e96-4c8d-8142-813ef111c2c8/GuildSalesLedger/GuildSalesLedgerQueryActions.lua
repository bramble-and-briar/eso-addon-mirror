-- GuildSalesLedgerQueryActions.lua: readings of the ledger, spread over frames.
--
-- One queue of jobs, one job stepped at a time, a few milliseconds a frame: the totals behind
-- the tooltip lines, the ledger screen's lists, and the upkeep (dropping old sales, renumbering
-- the item list once many of its items have no sale left). Running them one after another means
-- no job ever reads blocks another is replacing.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Item = GSL.Item
local Store = GSL.Store
local QueryUtils = GSL.QueryUtils

local Query = {}

local UPDATE_NAME = GSL.name .. "_Jobs"
local FRAME_BUDGET_MS = 4
-- While the screen waits on a job (`urgent`: a table saying "Reading"), every job ahead of it and
-- the job itself get this much of a frame. A reading of every scan was 12 to 15 s at 4 ms a
-- frame, of which the work was a second and a half (the user's logs, 2026-12-05: "that initial
-- scan takes a while"); a menu is up, and a frame a third longer is not seen in it.
local URGENT_BUDGET_MS = 12
local BLOCKS_PER_FRAME = 25          -- about 2,000 sales, whatever the clock says
local STATS_MAX_AGE_S = 3600         -- the tooltip's stretch moves with the clock: read again after this
local RENUMBER_MIN_UNUSED = 500      -- items without a sale left before a renumbering is worth it
local RENUMBER_MIN_SHARE = 0.3

---@type GuildSalesLedgerJob[]
local queue = {}
local ticking = false

local BY_ID_LOG_LIMIT = 10           -- matches by item id written to the log per UI load

---@type GuildSalesLedgerTotals|nil
local stats = nil       -- totals over the tooltip's first stretch (the Days counted)
---@type GuildSalesLedgerWide[]
local wide = {}         -- units and gold over the wider stretches (30 days; everything kept where Keep is longer)
local wideReady = false -- false while they are being read again: their lists are emptied and filled in place
local byIdLogged = 0
local statsSince = 0
local statsBuiltAt = 0
local statsJob = nil
local statsStale = false -- a sale arrived, or the setting changed, while the totals were being read
local HOUR_OLD = "an hour old"  -- the reason of a reading that changes nothing but the hour
local CHANGED_WHILE_READING = "changed while reading"    -- nor does this one, but for the sale that came in
local revision = 0      -- Query.Revision
local salesAdded = 0    -- Query.SalesAdded

local function Now()
    return GetTimeStamp()
end

-- A reading of the scans leaves megabytes of strings and tables the game's collector does not
-- come for until much later (the user's logs, 2026-12-05: a reading of the deals took the add-on
-- pool from 66 to 79 MB, two of the market from 77 to 86, with the game's own warning at 70 and
-- the add-ons switched off at 100). Until the collector's pacing (below, Query.PaceCollector)
-- a job collected once where it had made the pool grow: when it ended from 2 MB, while it ran
-- from 6 MB looked at every 30 frames. The pacing goes by the Lua heap after every slice and
-- takes the place of both; the pair after a scan's putting right stays (Tidy).

--
-- A job marked `tidy` (the index put right after a scan: FinderActions' QueueUpdate) collects
-- twice when it ends, whatever the pool did over it (0.31.2; the user, 2026-12-06: "after a
-- scan, as I mentioned before, the memory usage is definitely going way, way up. Something is
-- definitely not being released. It goes up by about, I don't know, maybe 10 or 15 MB. Even when
-- I exit the trader, it's not going back down again"). His logs: a putting right left +1.5 to
-- +3.7 MB, one collection gave back 0.00 to 1.17 of it, and where the pool had grown under
-- 2 MB over the job none ran at all. Twice, as Finder.NoRoom does: the console's
-- collector leaves much standing after one (the game's own debugutils.lua collects twice in a
-- row). Kept with the pacing: the scan's settled line is measured after these two, once a scan.
---(gsl-hitch, 2026-12-07: the pair runs one collection a frame, each in a frame of its own after the job's last step
---and its Done: TidyOne, then TidyEnd for the line. Through 0.46.0 the pair ran in the frame of the job's last step,
---Done and paced collection with it: 164 to 177 ms of collections in one frame on his console, L19910, L20027.)
---@param job GuildSalesLedgerJob
---@return boolean due the job is tidy: its pair is to run (TidyOne twice)
local TidyDue
-- A tidy job's pair of collections as it ends runs where the pool rose this much over the job, or stands where memory
-- is short (GSL.Fixed.poolShortMb): through 0.48.0 it ran whatever the pool did, 150 to 176 ms of collections after every scan for
-- 0 to 1.7 MB given back (console.log L22116, L22176, L22231, L22282).
local TIDY_MIN_MB = 2
function TidyDue(job)
    return job.tidy == true and job.poolMb and Query.TidyWorth(job.poolMb, GSL.PoolMb()) or false
end

---Whether a pair of collections is worth its two long frames after a piece of work: the pool rose TIDY_MIN_MB over it,
---or stands where memory is short. The one rule of every pair after work (a tidy job's, a scan's settling).
---@param poolBefore number|nil the add-on pool as the work began
---@param poolNow number|nil
---@return boolean
function Query.TidyWorth(poolBefore, poolNow)
    if not (poolBefore and poolNow) then
        return false
    end
    return poolNow - poolBefore >= TIDY_MIN_MB or poolNow >= GSL.Fixed.poolShortMb
end

---One collection of a tidy job's pair, in a frame of its own; the figures before the first are kept for its line.
---@param job GuildSalesLedgerJob
local function TidyOne(job)
    local from = job.tidyFrom
    if not from then
        from = { used = GSL.PoolMb(), heap = GSL.HeapMb(), ms = 0 }
        job.tidyFrom = from
    end
    local startedMs = GetGameTimeMilliseconds()
    Query.Collect(1)
    from.ms = from.ms + (GetGameTimeMilliseconds() - startedMs)
    from.first = from.first or GSL.PoolMb()     -- (the pool after the first of the pair: what the second gives back is on the line)
    GSL.Count("collections", 1)
end

---The pair has run: its line, and the figures to whoever settles by them (Tidied).
---@param job GuildSalesLedgerJob
local function TidyEnd(job)
    local from = job.tidyFrom
    if not from then
        return
    end
    job.tidyFrom = nil
    local used = from.used or job.poolMb
    local after = GSL.PoolMb() or used
    GSL.Log("memory: after \"%s\" the add-on pool was at %.2f MB (%.2f before it); %.2f after two collections of %d ms together (%.2f after the first); the Lua heap %.1f MB before, %.1f after", tostring(job.label), used, job.poolMb, after,
        from.ms, from.first or after, from.heap, GSL.HeapMb())
    job.poolMb = after
    if job.Tidied then
        -- (Whoever would collect after this job otherwise has the figures instead: Scan.Settle, at most one pair of collections after one scan.
        -- Of the pair at the job's end only: a paced collection while it ran is not the scan's settling. The review of the memory changes, F4.)
        GSL.SafeCall("JobTidied " .. tostring(job.label), job.Tidied, job, { pool = used, heap = from.heap, poolAfter = after, heapAfter = GSL.HeapMb(), ms = from.ms, collections = 2 })
    end
end

-- The collector paced through the add-on's heavy work (the user, 2026-12-06: "I think our main
-- priority is going to be the memory usage", and of a scan: "after a scan, as I mentioned
-- before, the memory usage is definitely going way, way up. Something is definitely not being
-- released. It goes up by about, I don't know, maybe 10 or 15 MB. Even when I exit the trader,
-- it's not going back down again"; and of the price: "It would hinder the user's performance a
-- little bit, but if it saves on overall memory, that's more important ultimately"). His logs
-- (0.31.2): space the collector frees is used again by the add-on's later work, so the pool
-- grows by how far the Lua heap stands over what is live between two collections; after one
-- scan the pool stood 22 MB over the scan's start, about 13.6 of it that overshoot. So after
-- every slice of a job (Tick) and after every page of a scan (ScanActions' TakePage, whose pages
-- are no job on the queue) the heap is
-- read, and where it stands more than PACE_MARGIN_MB over its reading after the last collection,
-- one full collection runs, at most one every PACE_GAP_MS. One state for everything that paces.
-- * A full collection ("collect"): the only option the game's own Lua uses and the add-on's logs
--   prove on the console; "step", "setpause" and "setstepmul" were never seen called there, and
--   one the console refused, under pcall, would leave the pacing silently doing nothing.
-- * PACE_GAP_MS: a collection took 18 to 55 ms in his log; the building of the index raised the
--   heap 9 to 11.5 MB in 4.5 s, about one margin a second, the scan 20 MB in 105 s. 500 ms lets
--   the margin govern at those rates and keeps a collection to one frame in thirty at the most.
-- * The baseline: the heap is the whole UI's, base game included. It goes by continuity, not by
--   the clock (the review of the collector's pacing, F2): work keeps the baseline it finds only
--   where other paced work is under way as it begins (a job behind a job on the queue, a job
--   begun while a scan's pages are read, a scan begun while a job is in hand); work begun with
--   nothing under way takes the heap as it begins, so a small job during play that does not
--   raise the heap by the margin costs no collection, however close behind another it comes.
--   "Under way" cannot stick on: for jobs it is derived from the queue itself (pace.idle: the
--   queue stood empty since the last reading, set by Query.Enqueue on a queue that had stopped),
--   and a scan's tally is under way until the scan ends (`ended`, set on every path a scan ends
--   by: ScanActions' Finish and a scan that never began) and never longer than PACE_FRESH_MS
--   after its last reading. The baseline also follows the heap down (F1).
-- The collector's own settings are left as the game has them: no pause or step multiplier is
-- changed for the whole UI.
-- * The margin (0.49.0): a full collection is a frame of 50 to 90 ms on the console with the heap at 110 to 145 MB,
--   whatever frame it is given, and the player feels each one (James, 2026-12-07, of 0.48.0: "There is definitely still
--   stutter."; its log: 18 in the first Market's building, 5 in the index put right after one scan, a pair after
--   every scan). At 2 MB a trader visit's small jobs each crossed the margin once or twice. The pool's highest stand
--   is what is live plus the margin, so the margin is PACE_MARGIN_MB while the pool stands under GSL.Fixed.poolShortMb
--   (14 MB or more of room to the 90 the game switches the add-ons off at), and PACE_MARGIN_NEAR_MB, as through
--   0.48.0, from there on: memory first where it is short.
local PACE_MARGIN_MB = 6
local PACE_MARGIN_NEAR_MB = 2
local PACE_GAP_MS = 500
local PACE_FRESH_MS = 10000      -- a scan whose last page was read longer ago than this is no longer under way
local WORK_FRESH_MS = 10000      -- work in several jobs (the daily pass) whose last slice was enqueued or ended longer ago than this is no longer under way
local FREED_NOTHING_MB = 0.1     -- a collection that took less than this off the heap freed nothing (the log's own figure is to 0.1 MB)
local pace = { baseMb = 0, lastMs = nil, idle = true, scan = nil, scanMs = nil, collections = 0, errorSaid = false }
-- The jobs whose closing line is written whatever they did: the Market's two, whose every
-- building and putting right the owner's log is read by. Any other writes it only where the
-- pacing collected or the heap rose by the margin over it (the tooltip totals and an item's
-- gone listings have their own line with the memory figures), so a small job during play does
-- not fill the log's buffer, which every add-on shares.
local SAID_ALWAYS = { ["the market's index"] = true, ["the market's table"] = true, ["the market store's fill"] = true, ["the market store's round"] = true }

-- What a job costs the frames it runs in (gsl-busy-bar; James, 2026-12-07: "while I'm walking around,
-- the game is kind of chopping up a little bit. I assume it's because of our [background] building").
-- A job that ran BUSY_LINE_MS or longer, from its first step to its end, writes one line as it ends:
-- how long it ran, over how many frames, the add-on's own milliseconds in those frames (its steps,
-- the pacing's collections after them, its Done and its Tidy) in all and in the longest of them, and
-- each collection Query.Collect made while it was in hand (the pacing's, a tidy job's pair, the ones
-- FinderActions makes inside its steps), each with its milliseconds. Numbers on the job itself and at
-- most BUSY_COLLECTIONS_SAID collections' ms in a list of its own: nothing kept grows with the jobs or
-- the frames. The same frame also has the bar along the top edge follow the queue (ProgressActions,
-- Progress.FollowJobs): the job in hand, how long it has run, how far it says it is (Query.Progress).
local BUSY_LINE_MS = 1000
local BUSY_COLLECTIONS_SAID = 8
local stepping = nil        -- the job whose frame runs now (Tick): Query.Collect and Query.Progress write to it

-- Whose pool it is (gsl-memfirst, 2026-12-07). A job's closing line gave the pool's change over the
-- job's whole stretch, which holds whatever ran between its steps: the game's screens, other
-- add-ons, the rest of this add-on. His log of 0.41.x: the first Market's building said +22 MB of
-- pool over its stretch where 0.40.3's said +11.5, while the harness builds the same index from the
-- same scans to the kilobyte on both. Nothing else runs inside one step of a job, so the pool read
-- right before and right after each step is the job's own: summed over its steps (`own` on its
-- tally) and, by label, over the UI load (ownByLabel), and both written beside the stretch's figure.
-- Two readings of the pool a frame, numbers only: nothing is made per step.
local ownByLabel = {}       -- label -> { pool = MB its steps changed the pool by, steps = count }; the labels are the add-on's own, a dozen or so

-- DIAGNOSTIC (crash-0227), to remove once the cause is settled. The forced UI reload of
-- 2026-12-07 02:27 came in the second the Market's own scene was pushed over the inventory, and
-- the last pool on record is older than that moment (the user, 2026-12-07: "it looks like it
-- crashed when I tried to open the market from the tooltip of the item. Hopefully that's in the
-- logs too, but I don't know."). Main.lua writes one line as the UI goes; these two fields are
-- what it says of a Market opening outside a trader. Set by TableActions (Table.Open marks it,
-- the Market's own scene leaving for good clears it), the highest by Query.PaceCollector, where
-- every job's slice already reads the pool. Numbers, so the line costs nothing while the game runs.
Query.marketOpenedMs = nil          -- game clock at which the Market's own scene was opened; nil: no opening under way
Query.marketPoolHighestMb = nil     -- the highest pool a job read since; nil: none read

---The labels of the jobs on the queue not dropped, quoted and joined, for the line as the UI goes.
---Made once, at that moment (DIAGNOSTIC, crash-0227: remove with the line).
---@return string
function Query.LabelsText()
    local labels = {}
    for _, job in ipairs(queue) do
        if not job.cancelled then
            labels[#labels + 1] = "\"" .. tostring(job.label) .. "\""
        end
    end
    return #labels > 0 and table.concat(labels, ", ") or "none"
end

---Collect, `times` full collections in a row: every collection the add-on makes goes through
---here, the pacing's own and the others beside it (a scan's putting right's pair, a scan's
---settling, a scan at the pool's mark, and FinderActions' at the limit, at the valve and before
---an index is built on one let go: the review of the collector's pacing, F1). Each sets the
---pacing's baseline and gap and is counted, so a fall of the heap across one is not taken for
---the game's collector.
---@param times integer
---@return boolean ok every call ran (pcall's result)
---@return string|nil why the first error's text
function Query.Collect(times)
    local startedMs, ok, why = GetGameTimeMilliseconds(), true, nil
    local poolBefore, heapBefore = GSL.PoolMb(), GSL.HeapMb()
    for _ = 1, times do
        local oneMs = GetGameTimeMilliseconds()
        local done, err = pcall(collectgarbage, "collect")
        if not done and ok then
            ok, why = false, tostring(err)
        end
        if stepping then
            -- (Each collection's own ms, for the busy line of the job in hand: SayBusy.)
            local ms, forced = GetGameTimeMilliseconds() - oneMs, stepping.forced
            if not forced then
                forced = { n = 0, ms = 0, longest = 0 }
                stepping.forced = forced
            end
            forced.n, forced.ms, forced.longest = forced.n + 1, forced.ms + ms, math.max(forced.longest, ms)
            if forced.n <= BUSY_COLLECTIONS_SAID then
                forced[forced.n] = ms
            end
        end
    end
    pace.baseMb, pace.lastMs, pace.collections = GSL.HeapMb(), startedMs, pace.collections + times
    -- (Whose memory it is: a collection's own figures, off the entry it ran in. GSL.MeterAside.)
    local poolAfter = GSL.PoolMb()
    if poolBefore and poolAfter then
        GSL.MeterAside("forced collections", poolAfter - poolBefore, pace.baseMb - heapBefore, GetGameTimeMilliseconds() - startedMs)
    end
    return ok, why
end

-- The collector stepped (gsl-mem, 2026-12-08; an experiment his next log settles). James, 2026-12-08: "have you
-- determined if any mechanics work for freeing the memory for garbage collection?" What his console has shown: a full
-- collection works and is a frame of 40 to 95 ms, so the pacing below waits for 6 MB of rise before it runs one, and
-- the pool keeps part of every such peak (0.55.0's login round: 33.44 -> 41.84 at most -> 36.73, L31113); and 300
-- calls of collectgarbage("step", 1000) took 2 ms together and gave 2.5 MB of the heap back (L23177-23179), which no
-- build has used since. So, where the heap stands STEP_FROM_MB over the pacing's baseline as a paced reading is taken
-- (after every slice of a job, after every page of a scan), the collector is stepped for one to two milliseconds:
-- calls of "step" until the game's clock has moved STEP_CLOCK_TICKS (it reads whole ms), a cycle has ended, the heap
-- is back within STEP_DOWN_TO_MB of the baseline, or STEP_MAX_CALLS. If steps free what the work makes as it makes it, the heap never reaches the margin, no full
-- collection runs, and the pool has no peak to keep; the margin and its full collection stay as they are behind it.
-- The figures are on every job's closing line and on the line as the UI goes (Query.SteppedText), and by them this
-- stays, is tuned or goes:
-- * calls and ms: what a call costs under load (the probe's were made with the collector owing nothing);
-- * the heap down over them: what they freed; cycles ended: whether "step" ever answers true here;
-- * forced collections on the same line: whether the margin was still reached.
-- A tally whose steps have freed next to nothing after STEP_GIVE_UP_CALLS is stepped no more (said on its line; a
-- cycle that "ended" on the way changes nothing of that), and
-- a "step" the client refuses under pcall ends stepping for the UI load (said once).
local STEP_FROM_MB = 1
local STEP_ARG = 1000
local STEP_MAX_CALLS = 400
local STEP_CLOCK_TICKS = 2
local STEP_CHECK_EVERY = 16
local STEP_DOWN_TO_MB = 0.25    -- steps stop for a reading with the heap this near the baseline
local STEP_GIVE_UP_CALLS = 4000
local STEP_GIVE_UP_MB = 0.5
local stepped = { calls = 0, ms = 0, cycles = 0, readings = 0, freedMb = 0, gaveUp = 0, refused = nil }

---Step the collector for one paced reading (above).
---@param tally table Query.PaceCollector's
---@param heap number the heap as read, MB
---@return number heap the heap after the steps
function Query.StepCollector(tally, heap)
    if stepped.refused or tally.stepOff then
        return heap
    end
    local startedMs, poolBefore = GetGameTimeMilliseconds(), GSL.PoolMb()
    local calls, ended = 0, 0
    while calls < STEP_MAX_CALLS do
        local ok, done = pcall(collectgarbage, "step", STEP_ARG)
        if not ok then
            stepped.refused = tostring(done)
            GSL.Log("memory: the collector's steps are refused on this client (%s): none is made again this UI load", stepped.refused)
            break
        end
        calls = calls + 1
        if done == true then
            ended = 1       -- (a cycle ended: what was garbage as it began is freed; the next reading begins the next)
            break
        end
        -- (The clock after every call: what a call costs with the collector in debt is not known yet, and one call is
        -- then the most a reading overruns by. The heap every STEP_CHECK_EVERY calls: back near the baseline, the
        -- steps have nothing left to free that the pacing counts.)
        if GetGameTimeMilliseconds() - startedMs >= STEP_CLOCK_TICKS then
            break
        end
        if calls % STEP_CHECK_EVERY == 0 then
            local at = GSL.HeapMb()
            if at > 0 and at <= pace.baseMb + STEP_DOWN_TO_MB then
                break
            end
        end
    end
    local after, ms, poolAfter = GSL.HeapMb(), GetGameTimeMilliseconds() - startedMs, GSL.PoolMb()
    if after <= 0 then
        after = heap    -- (a reading that failed is no reading: PaceCollector's rule)
    end
    local freed = heap - after
    tally.stepCalls, tally.stepMs, tally.stepCycles = (tally.stepCalls or 0) + calls, (tally.stepMs or 0) + ms, (tally.stepCycles or 0) + ended
    tally.stepReadings, tally.stepFreed = (tally.stepReadings or 0) + 1, (tally.stepFreed or 0) + freed
    stepped.calls, stepped.ms, stepped.cycles = stepped.calls + calls, stepped.ms + ms, stepped.cycles + ended
    stepped.readings, stepped.freedMb = stepped.readings + 1, stepped.freedMb + freed
    if tally.stepCalls >= STEP_GIVE_UP_CALLS and tally.stepFreed < STEP_GIVE_UP_MB then
        tally.stepOff, stepped.gaveUp = true, stepped.gaveUp + 1
    end
    if ended > 0 and freed >= STEP_DOWN_TO_MB then
        -- (As after a full collection: what stands is what is live, and what the cycle's own time made. Only where
        -- the steps freed something: a client whose step answers true and frees next to nothing would otherwise have
        -- the baseline follow the heap up at every reading, and the margin's full collection would never run: the
        -- review of gsl-mem, S1, whose probe had 30 MB of garbage stand with no collection.)
        pace.baseMb = after
    elseif after < pace.baseMb then
        pace.baseMb = after
    end
    if poolBefore and poolAfter then
        GSL.MeterAside("the collector stepped", poolAfter - poolBefore, -freed, ms)
    end
    return after
end

---The collector's steps over this UI load, for the line as the UI goes (MemoryActions); nil where none was made.
---@return string|nil
function Query.SteppedText()
    if stepped.readings == 0 then
        return stepped.refused and ("the collector's steps were refused: " .. stepped.refused) or nil
    end
    return string.format("the collector stepped at %d paced reading(s): %d call(s) in %d ms, %d cycle(s) ended, the Lua heap %.1f MB down over them; %d piece(s) of work gave stepping up; %d full collection(s) by the add-on",
        stepped.readings, stepped.calls, stepped.ms, stepped.cycles, stepped.freedMb, stepped.gaveUp, pace.collections)
end

-- Every collection the add-on makes is a full one, "collect", a frame of 40 to 95 ms on the console. What the console's
-- collector says of the other way, asked by 0.49.0's probe (console.log L23177-23179, 2026-12-07; the probe is gone, its
-- answer kept here for whoever paces by steps): collectgarbage("step", n) is taken, and answers false, for n of 0, 1,
-- 10, 100 and 1000 alike in under 1 ms a call; 300 calls of step 1000, one a frame, took 2 ms together, gave 2.5 MB
-- of a 114 MB heap back and did not end a cycle. So a call does one small piece of work whatever its n, as Lua 5.1's
-- does once the collector owes nothing, and a cycle by steps is thousands of calls: many a frame within a budget of
-- time, not one a frame.

---Read the heap for one piece of paced work, and collect where it stands past the margin.
---The first call on a tally begins it (the heap and the pool as the work begins; nothing collected).
---@param tally table the work's own figures (a job's `paced`, a scan's), filled in here
---@param defer boolean|nil a job's (Tick): where a collection is due it is not run here; true is returned, and the queue
---  runs it in the next frame with nothing else of its jobs (Query.PacedCollect). A scan's pages collect here.
---@return boolean|nil due
function Query.PaceCollector(tally, defer)
    local now, heap, pool = GetGameTimeMilliseconds(), GSL.HeapMb(), GSL.PoolMb()
    -- (The session's highest pool, for the maintained Market store's rise line: every job's step and every scan's page
    -- read the pool here. Numbers and the label in hand: nothing made.)
    if pool and GSL.MarketStore then
        GSL.MarketStore.Call("SeePool", GSL.MarketStore.SeePool, pool, tally.scan and "a scan" or (stepping and stepping.label) or nil)
    end
    if heap <= 0 then
        -- A reading that failed (GSL.HeapMb's 0: the client did not say) is no reading: the
        -- tally and the baseline stay as they were, nothing is collected, and the closing line
        -- counts it (the review of the collector's pacing, F5).
        tally.unread = (tally.unread or 0) + 1
        return
    end
    if not tally.heapStart then
        -- Other paced work under way as this begins: a job on the queue with no stop of the
        -- queue since the last reading (for a scan: any job in hand), or a scan's pages being read.
        local scanOn = pace.scan ~= nil and not pace.scan.ended and now - pace.scanMs <= PACE_FRESH_MS
        local jobOn = (tally.scan and #queue > 0) or (not tally.scan and not pace.idle)
        pace.baseMb = (scanOn or jobOn) and math.min(pace.baseMb, heap) or heap
    elseif heap < pace.baseMb then
        -- The baseline follows the heap down: a collection outside Query.Collect (the game's own
        -- collector) lowers it as well, and the margin counts from the lowest reading since the
        -- last collection (the review of the collector's pacing, F1).
        pace.baseMb = heap
    end
    -- DIAGNOSTIC (crash-0227), to remove once the cause is settled: the highest pool read here
    -- while a Market opening outside a trader is under way, for the line written as the UI goes
    -- (Main.lua; Query.marketOpenedMs). A number in a module field: nothing made per frame.
    if Query.marketOpenedMs and pool and pool > (Query.marketPoolHighestMb or 0) then
        Query.marketPoolHighestMb = pool
    end
    pace.idle = false
    if tally.scan then
        pace.scan, pace.scanMs = tally, now
    end
    if not tally.heapStart then
        tally.heapStart, tally.highest, tally.last, tally.seen, tally.poolStart, tally.poolHighest = heap, heap, heap, pace.collections, pool, pool
        tally.readings, tally.collections, tally.ms, tally.failed, tally.freedNothing, tally.falls, tally.fellMb = 1, 0, 0, 0, 0, 0, 0
        return
    end
    tally.readings = tally.readings + 1
    tally.highest = math.max(tally.highest, heap)
    tally.poolHighest = pool and math.max(tally.poolHighest or pool, pool) or tally.poolHighest
    if heap < tally.last and tally.seen == pace.collections then
        -- Fallen since this work's last reading with no collection of the add-on's between: the game's own collector.
        tally.falls, tally.fellMb = tally.falls + 1, tally.fellMb + (tally.last - heap)
    end
    if heap > pace.baseMb + STEP_FROM_MB then
        -- (The collector stepped for a millisecond or two before the margin is looked at: Query.StepCollector.)
        heap = Query.StepCollector(tally, heap)
    end
    local margin = (pool and pool >= GSL.Fixed.poolShortMb) and PACE_MARGIN_NEAR_MB or PACE_MARGIN_MB
    if heap > pace.baseMb + margin and (not pace.lastMs or now - pace.lastMs >= PACE_GAP_MS) then
        if defer then
            -- (A job's: the queue runs it in the next frame, alone: Query.PacedCollect. The gap counts from now.)
            pace.lastMs, tally.last, tally.seen, tally.dueMs = now, heap, pace.collections, now
            return true
        end
        heap = Query.PacedCollect(tally, heap)
    end
    tally.last, tally.seen = heap, pace.collections
end

---The pacing's collection for a tally: one full collection, counted on it.
---@param tally table Query.PaceCollector's
---@param heap number|nil the heap before it (read here where nil)
---@return number after the heap after it
function Query.PacedCollect(tally, heap)
    local now = GetGameTimeMilliseconds()
    heap = heap or GSL.HeapMb()
    local ok, why = Query.Collect(1)
    local after = GSL.HeapMb()
    tally.collections, tally.ms = tally.collections + 1, tally.ms + (GetGameTimeMilliseconds() - now)
    if not ok then
        tally.failed, tally.error = tally.failed + 1, tally.error or tostring(why)
    elseif heap - after < FREED_NOTHING_MB then
        tally.freedNothing = tally.freedNothing + 1
    end
    tally.afterMb, tally.last, tally.seen = after, after, pace.collections
    if tally.dueMs then
        -- (Deferred a frame: the gap to the next counts from when it fell due, as it did when it ran there.)
        pace.lastMs, tally.dueMs = tally.dueMs, nil
    end
    return after
end

local function Mb(value, format)
    return value and string.format(format, value) or "?"
end

---A paced work's figures, for its log line (a job's closing line; a scan's memory by part and settled lines).
---@param tally table Query.PaceCollector's
---@return string
function Query.PacedText(tally)
    if not tally.heapStart then
        return "nothing paced"
    end
    local failedText = ""
    if tally.error and not pace.errorSaid then
        pace.errorSaid, failedText = true, " (the first: " .. tally.error .. ")"
    end
    return GSL.Fmt("the Lua heap %.1f MB as it began, %.1f at most over %d reading(s), %s; the add-on pool %s MB as it began, %s at most, %s at its end; paced: %d collection(s) of %d ms together, %d failed%s, %d freed nothing; the heap fell %d time(s) by %.1f MB together with no collection of the add-on's between%s",
        tally.heapStart, tally.highest, tally.readings, tally.afterMb and string.format("%.1f after its last collection", tally.afterMb) or "no collection",
        Mb(tally.poolStart, "%.2f"), Mb(tally.poolHighest, "%.2f"), Mb(GSL.PoolMb(), "%.2f"), tally.collections, tally.ms, tally.failed, failedText, tally.freedNothing, tally.falls, tally.fellMb,
        tally.unread and string.format("; %d reading(s) of the heap failed", tally.unread) or "")
        .. (tally.stepReadings and string.format("; the collector stepped at %d reading(s): %d call(s) in %d ms, %d cycle(s) ended, the heap %.1f MB down over them%s",
            tally.stepReadings, tally.stepCalls, tally.stepMs, tally.stepCycles, tally.stepFreed, tally.stepOff and ", then given up (they freed next to nothing)" or "") or "")
end

---A job's own share of the pool's change over its stretch (ownByLabel), or nil where its steps read no pool.
---@param tally table a job's `paced`
---@return string|nil
local function OwnShareText(tally)
    local poolEnd = GSL.PoolMb()
    if not (tally.own and tally.poolStart and poolEnd) then
        return nil
    end
    if math.abs(poolEnd - tally.poolStart) < 0.5 and math.abs(tally.own) < 0.5 then
        return nil      -- (a reading that moved the pool by less than half a megabyte either way: no line of its own)
    end
    return string.format("of the pool's %+.2f MB over it, %+.2f inside its own %d step(s) and %+.2f between them (the game's screens, other add-ons, the rest of this one, the collections)",
        poolEnd - tally.poolStart, tally.own, tally.steps or 0, poolEnd - tally.poolStart - tally.own)
end

---What this add-on's jobs changed the pool by inside their own steps since the UI loaded, by label,
---the largest first; nil where no step has read the pool. For the line beside a heavy job's
---closing line and the line as the UI goes.
---@return string|nil
function Query.OwnPoolText()
    local labels = {}
    for label in pairs(ownByLabel) do
        labels[#labels + 1] = label
    end
    if #labels == 0 then
        return nil
    end
    table.sort(labels, function(a, b)
        return ownByLabel[a].pool > ownByLabel[b].pool
    end)
    local parts, total, still = {}, 0, 0
    for _, label in ipairs(labels) do
        local own = ownByLabel[label]
        total = total + own.pool
        if math.abs(own.pool) >= 0.01 then
            parts[#parts + 1] = string.format("%s %+.2f (%d step(s))", label, own.pool, own.steps)
        else
            still = still + 1
        end
    end
    if still > 0 then
        parts[#parts + 1] = string.format("%d more that moved it under 0.01", still)
    end
    return string.format("%+.2f MB in all: %s", total, table.concat(parts, ", "))
end

---A job has ended: its closing line, where it is one of the heavy ones or the pacing had something to do in it.
---@param job GuildSalesLedgerJob
local function SayPaced(job)
    local tally = job.paced
    if tally and tally.heapStart and (SAID_ALWAYS[job.label] or tally.collections > 0 or tally.highest - tally.heapStart >= PACE_MARGIN_NEAR_MB) then
        GSL.Log("memory: after \"%s\": %s", tostring(job.label), Query.PacedText(tally))
        -- (Whose pool it is, for the Market's two jobs: ownByLabel. One more line, of their own.)
        local share = SAID_ALWAYS[job.label] and OwnShareText(tally)
        if share then
            local byLabel = job.label == "the market's index" and Query.OwnPoolText()
            GSL.Log("memory: \"%s\" %s%s", tostring(job.label), share,
                byLabel and ("; the add-on's jobs inside their own steps since the UI loaded: " .. byLabel) or "")
        end
    end
end

---A job of BUSY_LINE_MS or longer has ended: its busy line (above, BUSY_LINE_MS).
---@param job GuildSalesLedgerJob
local function SayBusy(job)
    local ranMs = GetGameTimeMilliseconds() - job.startedMs
    if ranMs < BUSY_LINE_MS then
        return
    end
    local forced, forcedText = job.forced, "no forced collection"
    if forced then
        local each = {}
        for index = 1, math.min(forced.n, BUSY_COLLECTIONS_SAID) do
            each[index] = tostring(forced[index])
        end
        forcedText = string.format("forced collection(s) %s ms%s, %d ms together%s", table.concat(each, ", "),
            forced.n > BUSY_COLLECTIONS_SAID and string.format(" and %d more", forced.n - BUSY_COLLECTIONS_SAID) or "", forced.ms,
            forced.n > BUSY_COLLECTIONS_SAID and string.format(", the longest %d ms", forced.longest) or "")
    end
    GSL.Log("busy: \"%s\" ran %.1f s over %d frame(s): the add-on's own %d ms in all, %d ms in its longest frame; %s",
        tostring(job.label), ranMs / 1000, job.frames, job.ownMs, job.longestMs, forcedText)
end

---The bar along the top edge follows the queue, once a frame (ProgressActions). Under pcall
---without a table made each frame; an error is kept as any other (GSL.SafeCall).
local function FollowJobs()
    local follow = GSL.Progress and GSL.Progress.FollowJobs
    if follow then
        local ok, err = pcall(follow)
        if not ok then
            GSL.SafeCall("ProgressJobs", error, err, 0)
        end
    end
end

-- A collection is a frame of its own (gsl-hitch, 2026-12-07). A full collection took 46 to 87 ms on the owner's console
-- (his log of 0.46.0, L20429), many times a frame's budget; through 0.46.0 the pacing's ran in the frame of the step
-- before it, and a tidy job's pair in the frame of its last step and its Done, so a frame ran a step, a collection and
-- the pair together: "241 ms in its longest frame" (L20429), against a budget of 4 ms. James, 2026-12-07: "while I'm
-- walking around, the game is kind of chopping up a little bit." Now each collection a job calls for waits for the
-- next frame and runs there alone: `job.due` lists them ("paced", "tidy"), one a frame, before its next step; a job
-- whose steps are over waits in `ending` (out of the queue, as before, when its Done runs) until its own have run, and
-- then writes its closing lines. The job's total time grows by those frames; no frame holds more than one.
local ending = nil

---A frame's own ms counted to the job: its frames, all its ms, its longest.
---@param job GuildSalesLedgerJob
---@param frameMs integer
local function CountFrame(job, frameMs)
    if job.startedMs then
        local spent = GetGameTimeMilliseconds() - frameMs
        job.frames, job.ownMs, job.longestMs = job.frames + 1, job.ownMs + spent, math.max(job.longestMs, spent)
    end
end

---One collection the job called for, in this frame, alone.
---@param job GuildSalesLedgerJob
local function CollectDue(job)
    local kind = table.remove(job.due, 1)
    if #job.due == 0 then
        job.due = nil
    end
    if kind == "tidy" then
        TidyOne(job)
    elseif job.paced and job.paced.heapStart then
        Query.PacedCollect(job.paced)
    else
        Query.Collect(1)
    end
end

local tickLabel = nil      -- the meter's label for the frame under way: the job in hand (TickBody sets it)

local function TickBody()
    stepping = nil      -- (a frame before that threw after its step left it set: no collection is charged to that job)
    local job = ending or queue[1]
    if job then
        if job.meterFor ~= job.label then
            job.meterFor, job.meterLabel = job.label, "job: " .. tostring(job.label)
        end
        tickLabel = job.meterLabel
    end
    if not job then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        ticking = false
        FollowJobs()
        return
    end
    local frameMs = GetGameTimeMilliseconds()
    stepping = job
    if job.due then
        CollectDue(job)
        stepping = nil
        CountFrame(job, frameMs)
        if job == ending and not job.due then
            ending = nil
            TidyEnd(job)
            SayPaced(job)
            if job.startedMs then
                SayBusy(job)
            end
        end
        FollowJobs()
        return
    end
    local finished, failed = true, false
    if not job.cancelled then
        if job.poolMb == nil then
            job.poolMb = GSL.PoolMb() or false
            job.paced = {}
            job.startedMs, job.frames, job.ownMs, job.longestMs = frameMs, 0, 0, 0
            Query.PaceCollector(job.paced)
        end
        local budget = FRAME_BUDGET_MS
        for _, waiting in ipairs(queue) do
            if waiting.urgent and not waiting.cancelled then
                budget = URGENT_BUDGET_MS
                break
            end
        end
        local poolBefore = GSL.PoolMb()
        local ok, result = GSL.SafeCall("Job " .. tostring(job.label), job.Step, job, GetGameTimeMilliseconds() + budget)
        local poolAfter = GSL.PoolMb()
        if poolBefore and poolAfter then
            -- (The step's own share of the pool, before the pacing's collection below: see ownByLabel.)
            local tally, own, label = job.paced, poolAfter - poolBefore, tostring(job.label)
            tally.own, tally.steps = (tally.own or 0) + own, (tally.steps or 0) + 1
            local byLabel = ownByLabel[label]
            if not byLabel then
                byLabel = { pool = 0, steps = 0 }
                ownByLabel[label] = byLabel
            end
            byLabel.pool, byLabel.steps = byLabel.pool + own, byLabel.steps + 1
        end
        finished, failed = (not ok) or result == true, not ok
        if not ok then
            job.error = tostring(result)    -- (what threw, for its Done: the Market's reading lets go of what it built, FinderActions)
        end
        -- After the slice: the heap read; a collection where it stands past the margin waits for the next frame (above).
        if Query.PaceCollector(job.paced, true) then
            job.due = { "paced" }
        end
    end
    if finished then
        for at = 1, #queue do
            if queue[at] == job then
                table.remove(queue, at)
                break
            end
        end
        if job.continues ~= nil then
            pace.workMs = GetGameTimeMilliseconds()     -- (a slice of work in several jobs ended: Query.Enqueue)
        end
        if job.Done then
            GSL.SafeCall("JobDone " .. tostring(job.label), job.Done, job, failed or job.cancelled == true)
        end
        if TidyDue(job) then
            job.due = job.due or {}
            job.due[#job.due + 1] = "tidy"
            job.due[#job.due + 1] = "tidy"
        elseif job.tidy == true and job.Tidied then
            -- (No pair: the pool rose too little over the job to be worth its two long frames, TidyWorth. Whoever settles by
            -- the pair's figures has the figures as they stand, and runs none of its own.)
            local pool, heap = GSL.PoolMb(), GSL.HeapMb()
            GSL.SafeCall("JobTidied " .. tostring(job.label), job.Tidied, job, { pool = pool, heap = heap, poolAfter = pool, heapAfter = heap, ms = 0, collections = 0 })
        end
        if job.due then
            ending = job        -- (its collections, a frame each, then its closing lines)
        else
            SayPaced(job)
        end
    end
    stepping = nil
    CountFrame(job, frameMs)
    if finished and not job.due and job.startedMs then
        SayBusy(job)
    end
    FollowJobs()
end

---A frame of the queue: the meter's door around it (GSL.MeterEnter: whose memory it is), counted to the job in hand.
---An error of the frame's own is passed on to the game as it was before the door.
local function Tick()
    GSL.MeterEnter()
    tickLabel = nil
    local ok, err = pcall(TickBody)
    GSL.MeterLeave(tickLabel or "the jobs' queue")
    if not ok then
        error(err, 0)
    end
end

---The job in its step says how far it is, 0 to 1, for the bar along the top edge (ProgressActions):
---for a callback that does not hold the job (the index's building, carried from one job to the next).
---Outside a job's step it does nothing.
---@param fraction number
function Query.Progress(fraction)
    if stepping and type(fraction) == "number" then
        stepping.fraction = fraction
    end
end

---@return GuildSalesLedgerJob|nil the job at the head of the queue (in hand, or next to be), nil where the queue stands empty
function Query.Running()
    return queue[1]
end

---Put a job at the end of the queue.
---A job marked `continues` is one slice of work whose slices are jobs of their own with a pause
---between them (the conversion of what was saved, the daily pass: each a slice a job, so a
---closed gate never holds the queue): the pacing's baseline stays what the slice before left,
---so the heap's rise is counted over the whole work and a collection comes once its slices
---together have raised it by the margin. Without it each slice began a baseline of its own and
---no slice alone reached the margin: the conversion at the owner's scale stood 23.7 MB over
---where it began with no collection until its end (the storage rework's proof, fault F1).
---@param job GuildSalesLedgerJob
---@return GuildSalesLedgerJob
---A job of some other kind that starts the stopped queue between two such slices leaves the
---baseline alone as well, for as long as a slice was enqueued or ended within WORK_FRESH_MS (the
---review of the storage release, S1: the fold of sales read late, the tooltip's totals or a
---screen's reading between two steps began a baseline anew, and what the steps before had made
---was forgiven: with one after every step, no collection at all). The work's first slice
---(`continues` false, not nil) begins a baseline of its own.
---A job marked `next` goes to the head of the queue instead: the second half of the job whose Done enqueues it (the
---Market's rows after its reading: a store round queued behind the reading ran its first steps between the walk and
---the rows, review-9 W5). For a Done alone: the job in hand has left the queue by then, so none is overtaken mid-way.
function Query.Enqueue(job)
    if job.next then
        table.insert(queue, 1, job)
    else
        queue[#queue + 1] = job
    end
    local now = GetGameTimeMilliseconds()
    local workOn = pace.workMs ~= nil and now - pace.workMs <= WORK_FRESH_MS
    if job.continues ~= nil then
        pace.workMs = now
    end
    if not ticking then
        if not (job.continues or (job.continues == nil and workOn)) then
            pace.idle = true     -- the queue had stopped: none of its work under way since the last reading (the pacing's baseline)
        end
        ticking = true
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, Tick)
    end
    return job
end

---Stop a job: it is not stepped again, and its Done hears that it was dropped.
---@param job GuildSalesLedgerJob|nil
function Query.Cancel(job)
    if job then
        job.cancelled = true
    end
end

---@return integer jobs waiting or running, and one whose steps are over and whose collections are still to run
function Query.Pending()
    return #queue + (ending and 1 or 0)
end

---Walk blocks until the frame's share is used up.
---@param cursor table QueryUtils.NewCursor's
---@param deadlineMs integer
---@param eachBlock fun(guildId: integer, block: string, blockIndex: integer, cursor: table) (the cursor says where a block holds lines)
---@return boolean finished every block has been read
local function WalkBlocks(cursor, deadlineMs, eachBlock)
    for _ = 1, BLOCKS_PER_FRAME do
        local guildId, block, blockIndex = QueryUtils.NextBlock(cursor, Store.Record)
        if not guildId then
            return true
        end
        eachBlock(guildId, block, blockIndex, cursor)
        if GetGameTimeMilliseconds() >= deadlineMs then
            return false
        end
    end
    return false
end

local function TotalBlocks(guildIds)
    local blocks = 0
    for _, guildId in ipairs(guildIds) do
        local record = Store.Record(guildId)
        blocks = blocks + (record and #record.blocks or 0)
    end
    return blocks
end

local function Fraction(cursor, totalBlocks)
    if totalBlocks <= 0 then
        return 1
    end
    return math.min(1, cursor.read / totalBlocks)
end

-- ---------------------------------------------------------------- the tooltip's totals

---@return GuildSalesLedgerTotals|nil totals over the tooltip's stretch; nil until first read
---@return integer since where that stretch begins (seconds since 1970)
function Query.Stats()
    return stats, statsSince
end

---@return GuildSalesLedgerWide[] units and gold over the tooltip's wider stretches, shortest first
function Query.Wide()
    return wide
end

---Where the ledger holds an item. One place for most: the one its key names. Where the item's
---id alone says what it is (Item.IdSaysItem) and the ledger holds that id under another key than
---the link's, or under several, every place of the id counts: the game writes the subtype and
---level of such a link differently from one source to the next, so a vendor's link of a
---furnishing need not be the link it was sold under.
---@param itemLink string
---@return integer[]|nil positions nil where the ledger does not hold the item
function Query.Positions(itemLink)
    local key, itemId, piece = Item.KeyOfLink(itemLink)
    if not key then
        return nil
    end
    local exact = Store.FindItem(key, itemId)
    local held = Store.HeldUnderId(itemId)
    if held == nil then
        return nil
    end
    if piece or held == exact or not Item.IdSaysItem(itemLink) then
        return exact and { exact } or nil
    end
    GSL.Count(exact and "itemsInSeveralForms" or "itemsMatchedById")
    if byIdLogged < BY_ID_LOG_LIMIT then
        byIdLogged = byIdLogged + 1
        local first = type(held) == "number" and held or held[1]
        GSL.Log("item %s is held as %s%s: matched by its id", key, tostring(Store.Item(first)), type(held) == "table" and GSL.Fmt(" and %d more", #held - 1) or "")
    end
    if type(held) == "number" then
        return { held }
    end
    return held
end

---An item's figures over the tooltip's stretches.
---@param itemLink string
---@return GuildSalesLedgerFigures|nil nil until the totals are read, and for an item the ledger never saw sold
function Query.FiguresOf(itemLink)
    if not stats then
        return nil
    end
    local positions = Query.Positions(itemLink)
    if not positions then
        return nil
    end
    return QueryUtils.Figures(stats, wideReady and wide or nil, positions)
end

---How fast the guilds sell an item: its counts over the pace's windows (QueryUtils.PaceAddSale;
---DealsUtils.Tier says the pace). Through 0.32.0 the second-newest sale's time.
---@param itemLink string
---@return number|nil packed counts; nil where none of its sales is kept
function Query.Pace(itemLink)
    local figures = Query.FiguresOf(itemLink)
    return figures and figures.second or nil
end

---The guilds' average for one over the tooltip's first stretch, and the sales behind it.
---@param itemLink string
---@return number|nil average nil where the guilds sold none in the stretch
---@return integer sales
---@return number|nil pace how fast they sell it (packed counts: DealsUtils.Tier)
function Query.GuildAverage(itemLink)
    local figures = Query.FiguresOf(itemLink)
    if not figures or figures.count <= 0 or figures.units <= 0 then
        return nil, 0, figures and figures.second or nil
    end
    return figures.gold / figures.units, figures.count, figures.second
end

---@return integer a number that moves when the averages deals are judged by have: the totals were
---read afresh for another reason than their age (the Days counted changed, sales were dropped)
function Query.Revision()
    return revision
end

---@return integer the sales added to the ledger since the UI loaded: each moves an average a little
function Query.SalesAdded()
    return salesAdded
end

---Read the tooltip's totals afresh (the stretch moved, sales were dropped, the setting changed).
---@param reason string
function Query.RebuildStats(reason)
    -- The sales renumbered or forgotten: the averages of every item are others now, and the maintained Market store's
    -- signature says so (its averages' stamp moves) until its records are filled again from an index built anew.
    if (reason == "renumbered" or reason == "forgotten") and GSL.MarketStore then
        GSL.MarketStore.Call("AveragesMoved", GSL.MarketStore.AveragesMoved, reason)
    end
    if statsJob then
        statsStale = true
        return
    end
    local startedMs = GetGameTimeMilliseconds()
    local now = Now()
    -- (The Keep setting is no longer read: the sales' lines are kept 90 days, StoreUtils.KEEP_DAYS.)
    -- (The Days counted are fixed at 7, GSL.Fixed.tooltipDays: the lean pass, 2026-12-07, its hand-off 5, taken by gsl-same.
    -- Through 0.39.0 the saved key was read here alone, so with another figure saved the card's line headed "Sales 7d" and
    -- every other reader of the first stretch counted that many days under the name of 7.)
    local windows = QueryUtils.Windows(GSL.Fixed.tooltipDays)
    local since = now - windows[1] * 86400
    local totals = QueryUtils.NewTotals()
    -- The wider stretches are read into the lists they have (QueryUtils.NewWide); until the
    -- reading ends the tooltip shows its first row alone.
    local reading, wideDays = wide, {}
    wideReady = false
    for index = 2, #windows do
        reading[index - 1] = QueryUtils.NewWide(reading[index - 1], windows[index], now - windows[index] * 86400, #Store.Items())
        wideDays[#wideDays + 1] = QueryUtils.Span(windows[index] * 86400)
    end
    for index = #reading, #windows, -1 do
        reading[index] = nil
    end
    local cursor = QueryUtils.NewCursor(Store.GuildIds(), 0, now)
    local counted, frames = 0, 0
    statsStale = false
    statsJob = Query.Enqueue({
        label = "tooltip totals",
        Step = function(_job, deadlineMs)
            frames = frames + 1
            return WalkBlocks(cursor, deadlineMs, function(_guildId, block, _k, at)
                counted = counted + QueryUtils.AddStatsBlock(totals, reading, block, since, at)
            end)
        end,
        Done = function(_job, dropped)
            statsJob = nil
            if not dropped then
                stats, statsSince, statsBuiltAt = totals, since, now
                wideReady = reading == wide
                -- Read again only because an hour passed, or because a sale came in while the
                -- reading before ran, the averages are the same but for that: what was worked
                -- out from them stands (a new revision has the Market's index built anew, 6 MB).
                if reason ~= HOUR_OLD and reason ~= CHANGED_WHILE_READING then
                    revision = revision + 1
                end
                GSL.Log("tooltip totals read (%s): %.0f sale(s) in %s%s, %d block(s), %d frame(s), %d ms; %d item id(s) held in several forms; %s", reason, counted, QueryUtils.Span(windows[1] * 86400),
                    #wideDays > 0 and (", wider stretches of " .. table.concat(wideDays, " and ")) or "", cursor.read, frames,
                    GetGameTimeMilliseconds() - startedMs, Store.IdsInSeveralForms(), GSL.MemText())
            else
                -- The reading failed: the totals count as old, so the next look for old ones reads again
                -- (not at once, which would fail the same way frame after frame).
                statsBuiltAt = 0
            end
            if statsStale then
                Query.RebuildStats(CHANGED_WHILE_READING)
            end
        end,
    })
end

---A sale was just added to the ledger: count it in the tooltip's totals.
---@param item integer
---@param quantity integer
---@param price integer
---@param time integer
function Query.OnSaleAdded(item, quantity, price, time)
    -- The averages move by one sale in thousands: what was worked out from them stands (a sale
    -- comes in every few minutes, and the deals were read anew, ten seconds and more, at every
    -- opening: the user's logs, 2026-12-05). Query.SalesAdded says that some have come.
    salesAdded = salesAdded + 1
    -- (And the Market's index puts the item right in place at its next reading, rather than being built
    -- anew from nothing an hour on: Finder.OnSaleAdded.)
    if GSL.Finder and GSL.Finder.OnSaleAdded then
        GSL.Finder.OnSaleAdded(item)
    end
    if statsJob then
        statsStale = true
    elseif stats then
        QueryUtils.AddSale(stats, item, quantity, price, time, statsSince)
        if quantity > 0 then
            stats.pace[item] = QueryUtils.PaceAddSale(stats.pace[item], time, statsBuiltAt)
            if wideReady then
                QueryUtils.AddWide(wide, item, quantity, price, time)
            end
        end
    end
end

---Read the tooltip's totals again where they are missing or old.
---@param reason string|nil what the log names a first reading by
function Query.RefreshStatsIfOld(reason)
    if not statsJob and (not stats or Now() - statsBuiltAt > STATS_MAX_AGE_S) then
        Query.RebuildStats(stats and HOUR_OLD or reason or "first reading")
    end
end

-- ---------------------------------------------------------------- the screen's lists

---Totals per item over a stretch.
---@param spec table { since: integer, guildId: integer|nil, allowed: table<integer, boolean>|nil }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(totals: GuildSalesLedgerTotals)
---@return GuildSalesLedgerJob
function Query.Items(spec, onProgress, onDone)
    local guildIds = spec.guildId and { spec.guildId } or Store.GuildIds()
    local totalBlocks = TotalBlocks(guildIds)
    local totals = QueryUtils.NewTotals()
    local cursor = QueryUtils.NewCursor(guildIds, spec.since, Now())
    return Query.Enqueue({
        label = "items",
        Step = function(_job, deadlineMs)
            local finished = WalkBlocks(cursor, deadlineMs, function(_guildId, block, _k, at)
                QueryUtils.AddBlock(totals, block, spec.since, spec.allowed, at)
            end)
            if onProgress and not finished then
                onProgress(Fraction(cursor, totalBlocks))
            end
            return finished
        end,
        Done = function(_job, dropped)
            if not dropped then
                onDone(totals)
            end
        end,
    })
end

---The best single sales by an order.
---@param spec table { since: integer, guildId: integer|nil, item: integer|nil, allowed: table|nil, sort: string, limit: integer }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(rows: GuildSalesLedgerSale[], top: table)
---@return GuildSalesLedgerJob
function Query.Sales(spec, onProgress, onDone)
    local guildIds = spec.guildId and { spec.guildId } or Store.GuildIds()
    local totalBlocks = TotalBlocks(guildIds)
    local top = QueryUtils.NewTop(spec.limit)
    local rankOf = QueryUtils.SaleRank(spec.sort)
    local cursor = QueryUtils.NewCursor(guildIds, spec.since, Now())
    return Query.Enqueue({
        label = "sales",
        Step = function(_job, deadlineMs)
            local finished = WalkBlocks(cursor, deadlineMs, function(guildId, block, _k, at)
                QueryUtils.AddSalesBlock(top, block, guildId, spec.since, rankOf, spec.item, spec.allowed, nil, at)
            end)
            if onProgress and not finished then
                onProgress(Fraction(cursor, totalBlocks))
            end
            return finished
        end,
        Done = function(_job, dropped)
            if not dropped then
                onDone(QueryUtils.SettleTop(top), top)
            end
        end,
    })
end

-- ---------------------------------------------------------------- upkeep

---Drop what is older than the sales' lines are kept (90 days). Through 0.32.0 the Keep setting
---said how long; it no longer does (the storage rework: what is older than 3 days is folded into
---lines, and lines past 90 days are dropped by the fold), and its saved value stays, ignored.
local function EnqueuePrune()
    Query.Enqueue({
        label = "drop old sales",
        Step = function()
            local keepDays = StoreUtils.KEEP_DAYS
            local dropped = Store.Prune(Now() - keepDays * 86400)
            -- And the lines past 90 days (the fold's own reach: what the daily pass drops too).
            local now, lines = Now(), 0
            for _, entry in ipairs(Store.SalesFoldDue(now, {}).weeks) do
                lines = lines + Store.DropSalesWeek(entry[1], entry[2], now)
            end
            if dropped > 0 or lines > 0 then
                GSL.Log("dropped %d sale(s) and %d line(s) older than %s", dropped, lines, QueryUtils.Span(keepDays * 86400))
            end
            -- The listings that went are kept as long as sales are (their own lines go by their fold).
            local gone = GSL.Gone.Prune(Now() - keepDays * 86400)
            if gone > 0 then
                GSL.Log("dropped %d gone listing(s) older than %s", gone, QueryUtils.Span(keepDays * 86400))
            end
            return true
        end,
    })
end

---Renumber the item list once many of its items have no sale left: mark the items in use,
---write every block again with the new positions, then swap list and blocks in one step.
local function EnqueueRenumber()
    local generation, cursor, used, remap, newItems, newBlocks, newLines
    local phase = "mark"
    Query.Enqueue({
        label = "renumber items",
        Step = function(_job, deadlineMs)
            if phase == "mark" then
                if not cursor then
                    generation, cursor, used = Store.Generation(), QueryUtils.NewCursor(Store.GuildIds(), 0, Now()), {}
                end
                -- Every sale names its item, in either form, and every line (QueryUtils.NextBlock hands them out too).
                local function Mark(item)
                    used[item] = true
                end
                local finished = WalkBlocks(cursor, deadlineMs, function(_guildId, block, _k, at)
                    if at.span then
                        StoreUtils.EachLine(block, Mark)
                    else
                        StoreUtils.EachSale(block, Mark)
                    end
                end)
                if not finished then
                    return false
                end
                local items = Store.Items()
                local kept = 0
                for position = 1, #items do
                    if used[position] then
                        kept = kept + 1
                    end
                end
                local unused = #items - kept
                if unused < RENUMBER_MIN_UNUSED or unused < RENUMBER_MIN_SHARE * #items then
                    return true
                end
                remap, newItems, newBlocks = {}, {}, {}
                for position = 1, #items do
                    if used[position] then
                        newItems[#newItems + 1] = items[position]
                        remap[position] = #newItems
                    end
                end
                newLines = {}
                for _, guildId in ipairs(Store.GuildIds()) do
                    newBlocks[guildId], newLines[guildId] = {}, { days = {}, weeks = {} }
                end
                cursor = QueryUtils.NewCursor(Store.GuildIds(), 0, Now())
                phase = "write"
                GSL.Log("renumbering: %d of %d item(s) have no sale left", unused, #items)
                return false
            end
            local finished = WalkBlocks(cursor, deadlineMs, function(guildId, block, blockIndex, at)
                if at.span then
                    local set = newLines[guildId][at.span]
                    set[at.number] = set[at.number] or {}
                    set[at.number][blockIndex] = StoreUtils.RemapBlock(block, remap, true)
                else
                    newBlocks[guildId][blockIndex] = StoreUtils.RemapBlock(block, remap)
                end
            end)
            if not finished then
                return false
            end
            local screenOpen = GSL.Browse and GSL.Browse.IsShowing()
            if not screenOpen and Store.Replace(newItems, newBlocks, generation, newLines) then
                stats, wideReady = nil, false
                GSL.Log("renumbered: %d item(s) kept; %s", #newItems, GSL.MemText())
                Query.RebuildStats("renumbered")
            else
                GSL.Log("renumbering put off: %s", screenOpen and "the ledger screen is open" or "sales arrived meanwhile")
            end
            return true
        end,
    })
end

-- ---------------------------------------------------------------- sales read late, into their lines
-- A sale older than 3 days when it is read (history read after a gap; 30 days of it on a first
-- run) is folded into its line soon after, not left single until the next daily pass (tens of
-- thousands of single sales would stand there a day): a slice a job, one guild's 20 blocks at
-- most (Store.FoldSalesSingles), at the daily pass's quiet moment (Daily.Quiet: 30 s after the
-- world was entered, no trader's screen, no scan), each job enqueued only then, so it never holds
-- the queue. It lands in the very line the daily pass would have put it in: a line is sums.
local FOLD_GAP_MS = 2000
local foldScheduled, foldQueued = false, nil

local FoldKick      -- below

local function FoldLater(ms)
    if not foldScheduled then
        foldScheduled = true
        zo_callLater(GSL.Guard("SalesFoldKick", FoldKick), ms)
    end
end

FoldKick = function()
    foldScheduled = false
    if foldQueued then
        return
    end
    local quiet = not (GSL.Daily and GSL.Daily.Quiet) or GSL.Daily.Quiet()
    if not quiet then
        FoldLater(5000)
        return
    end
    local now = Now()
    local caps = Store.SalesCapTimes(now)
    local guildId = Store.SalesFoldDue(now, caps).singles[1]
    if not guildId then
        return
    end
    foldQueued = Query.Enqueue({
        label = "fold sales",
        Step = function()
            -- (The gate again, as the queue reaches the job: the review of the storage release, S2. Closed: Done asks again.)
            if GSL.Daily and GSL.Daily.Quiet and not GSL.Daily.Quiet() then
                return true
            end
            local folded = Store.FoldSalesSingles(guildId, now, caps)     -- (its Detail log line went: the lean pass's hand-off 5, taken by gsl-same, 2026-12-07)
            GSL.Count("salesFolded", folded)
            return true
        end,
        Done = function()
            foldQueued = nil
            FoldLater(FOLD_GAP_MS)
        end,
    })
end

---Sales older than 3 days were read: fold them into their lines at the next quiet moment.
function Query.FoldSoon()
    FoldLater(FOLD_GAP_MS)
end

---Once per UI load, and whenever the Keep setting shrinks: drop old sales, renumber if worth it.
function Query.Upkeep()
    EnqueuePrune()
    EnqueueRenumber()
end

GSL.Query = Query

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("QueryActions")
end
