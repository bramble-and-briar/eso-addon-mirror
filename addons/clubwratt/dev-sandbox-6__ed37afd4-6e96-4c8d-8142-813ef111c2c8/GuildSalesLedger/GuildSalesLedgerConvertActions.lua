-- GuildSalesLedgerConvertActions.lua: what was saved in today's form, written again in the packed
-- form, a store a step; and the packed-text check that lets it begin.
--
-- The storage rework (the user, 2026-12-06 15:20: "I think our main priority is going to be the
-- memory usage, which means some sort of optimizations with the database and compressing old
-- data"). New scans are written in the packed form from the first load of this version on
-- (ScanActions); what was saved before is converted here. The user, 2026-12-06 15:00: "it
-- doesn't have to be a migration ... Even if ultimately I have to go delete all the data I've
-- collected so far and start from scratch, I think that is still a viable solution": the add-on
-- converts all the same (the design study's call), and starting from empty is the fallback, a
-- store at a time, where a store fails to convert.
--
-- Never in one go (in one go it made 16 MB of garbage in the study): an ordered list of stages
-- (Convert.AddStage: the scans here; gone listings and sales are later stages), each saying what
-- it still has to convert and converting one bounded unit a step. Each step is a job of its own
-- on the add-on's queue (Query.Enqueue), enqueued only while the gate is open, so a closed gate
-- never holds the queue for the jobs behind it. The gate: the packed-text check has passed, 30
-- seconds or more have passed since the world was entered, no trader's screen is up, no scan or
-- search reading runs, and the Market's index is not being built or put right (they read the
-- scans' blocks by position across frames). A step replaces one store whole and marks it (v = 2),
-- so a save or a crash part-way leaves every store sound in one form or the other, and the next
-- load carries on. A store that fails (its step throws, or what it wrote does not check against
-- what it was read from) is dropped alone and logged.
--
-- The packed-text check: what cannot be shown offline is that the console saves and reloads the
-- 90 characters of the packed form unchanged. So at the first load it writes a text holding every
-- ordered pair of them (9 strings of 1,800 bytes); at a later load, come back from the console's
-- save, it is compared byte by byte. Whole: logged, removed, and a saved mark lets the conversion
-- begin. Not whole: a log line naming what differs, an alert, no conversion on that load, the
-- text written afresh to be read at the next; what is saved in today's form stays as it is.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local Query = GSL.Query
local ScanUtils = GSL.ScanUtils
local Scan = GSL.Scan

local Convert = {}

local WAIT_AFTER_ARRIVAL_MS = 30000     -- the arrival is the pool's peak: every add-on works then
local RETRY_MS = 5000                   -- the gate closed: looked at again this much later
local STEP_GAP_MS = 250                 -- between two steps: the collector and the frame have room
local CHECK_STRING_BYTES = 1800

local stages = {}           -- { name, Left = fun(): integer, Step = fun(): string|nil, units: integer }
local arrivedMs = nil       -- GetGameTimeMilliseconds() when the world was entered (Main's arrival)
local queued = nil          -- the step job on the queue, until its Done
local due = false           -- a look at the gate is scheduled
local run = nil             -- this load's conversion: { begunMs, steps, workMs, heldBefore, converted = { [stage name] = units }, dropped }
local finished = false
local listeners = {}
local alerts = {}           -- an alert held until the world is entered (none shows on the load screen)

local function S()
    return GSL.state.savedVars
end

local function Alert(text)
    if not arrivedMs then
        alerts[#alerts + 1] = text
        return
    end
    if rawget(_G, "ZO_Alert") and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
    end
end

-- ---------------------------------------------------------------- the packed-text check

---@return string[] every ordered pair of the 90 digits, in strings of 1,800 bytes
function Convert.CheckText()
    local strings, parts = {}, {}
    for a = 0, StoreUtils.DIGITS - 1 do
        for b = 0, StoreUtils.DIGITS - 1 do
            parts[#parts + 1] = StoreUtils.Digits(a * StoreUtils.DIGITS + b, 2)
            if #parts * 2 == CHECK_STRING_BYTES then
                strings[#strings + 1] = table.concat(parts)
                parts = {}
            end
        end
    end
    if #parts > 0 then
        strings[#strings + 1] = table.concat(parts)
    end
    return strings
end

---@param got any the check text as it came back
---@return boolean whole
---@return integer strings
---@return integer chars read back
---@return string what differs ("" where nothing does)
local function Compare(got)
    local want = Convert.CheckText()
    local chars, differ, count = 0, {}, 0
    if type(got) ~= "table" then
        return false, 0, 0, "no check text came back"
    end
    for index, text in ipairs(want) do
        local back = got[index]
        if type(back) ~= "string" then
            count = count + #text
            if #differ < 8 then
                differ[#differ + 1] = GSL.Fmt("string %d is missing", index)
            end
        else
            chars = chars + #back
            if back ~= text then
                for at = 1, math.max(#text, #back) do
                    local a, b = string.byte(text, at), string.byte(back, at)
                    if a ~= b then
                        count = count + 1
                        if #differ < 8 then
                            differ[#differ + 1] = GSL.Fmt("string %d byte %d: %s came back as %s", index, at, a and GSL.Fmt("%q (%d)", string.char(a), a) or "nothing",
                                b and GSL.Fmt("%q (%d)", string.char(b), b) or "nothing")
                        end
                    end
                end
            end
        end
    end
    if #got ~= #want then
        count = count + 1
        differ[#differ + 1] = GSL.Fmt("%d string(s) came back where %d were written", #got, #want)
    end
    return count == 0, #want, chars, count == 0 and "" or GSL.Fmt("%d byte(s) differ: %s", count, table.concat(differ, "; "))
end

---At a load: write the check text, or read back the one an earlier load wrote.
function Convert.Check()
    local saved = S()
    local mark = saved.packChecked
    if type(mark) == "table" and mark.ok == true then
        saved.packCheck = nil
        return
    end
    local check = saved.packCheck
    if type(check) == "table" and type(check.texts) == "table" then
        local whole, strings, chars, differ = Compare(check.texts)
        local now = GetTimeStamp()
        if whole then
            saved.packCheck = nil
            saved.packChecked = { ok = true, at = now, strings = strings, chars = chars }
            GSL.Log("packed-text check: read back whole: %d string(s), %d character(s), every pair of the 90 characters as written; the conversion of what was saved before may begin", strings, chars)
            return
        end
        saved.packCheck = { written = now, texts = Convert.CheckText() }
        saved.packChecked = { ok = false, at = now, strings = strings, chars = chars, differ = string.sub(differ, 1, 600) }
        GSL.Log("packed-text check: NOT read back whole: %d string(s), %d character(s) read back; %s. Nothing is converted; what was saved stays as it is. Written again, to be read at the next load", strings, chars, differ)
        Alert("Guild Sales Ledger: the console changed the packed text it saved, so the saved scans are not converted (they stay as they are and are read as before). /gsl export sends the log.")
        return
    end
    saved.packCheck = { written = GetTimeStamp(), texts = Convert.CheckText() }
    GSL.Log("packed-text check: written (%d string(s) of 1,800 bytes, every pair of the 90 characters): read back at the next load, and then the conversion may begin", #saved.packCheck.texts)
end

---@return boolean the check text came back whole at a load (the conversion may begin)
function Convert.Checked()
    local mark = S().packChecked
    return type(mark) == "table" and mark.ok == true
end

-- ---------------------------------------------------------------- the stages

---Add a stage to the conversion, after those already there. A stage converts one bounded unit
---a step (a store, a batch of gone listings or sales) and replaces what it converts whole.
---@param stage table { name: string, unit: string ("scan(s)"), Left: fun(): integer (units still in today's form), Step: fun(): string, boolean|nil (converts one unit; returns its log line, and true where the unit was dropped, not converted) }
function Convert.AddStage(stage)
    stages[#stages + 1] = stage
end

---@return table[] the stages, in order (tests)
function Convert.Stages()
    return stages
end

---@return integer units left in today's form, every stage together
---@return table|nil stage the first stage with something left
function Convert.Left()
    local left, first = 0, nil
    for _, stage in ipairs(stages) do
        local n = stage.Left()
        if n > 0 and not first then
            first = stage
        end
        left = left + n
    end
    return left, first
end

---What the add-on holds by its own count (Lua 5.1's sizes): the sales, the scans, the one item list, the listings that went.
---@return number MB
local function HeldMb()
    local _, _, sales = Store.Totals()
    local _, _, scans = Scan.Totals()
    local dict = Store.DictBytes()
    local gone = GSL.Gone and select(2, GSL.Gone.Totals()) or 0
    return (sales + scans + dict + (tonumber(gone) or 0)) / (1024 * 1024)
end
Convert.HeldMb = HeldMb     -- the daily pass's figure too

---@return boolean open
---@return string why it is closed
function Convert.Gate()
    if not Convert.Checked() then
        return false, "the packed-text check has not been read back whole"
    end
    return Convert.Quiet()
end

---The gate's quiet moment, without the packed-text check: what the fold of sales read late waits
---for too (QueryActions' Query.FoldSoon), since it writes what is new in the packed form.
---@return boolean open
---@return string why it is closed
function Convert.Quiet()
    if not arrivedMs then
        return false, "the world was not entered yet"
    end
    if GetGameTimeMilliseconds() - arrivedMs < WAIT_AFTER_ARRIVAL_MS then
        return false, "less than 30 s since the world was entered"
    end
    -- The game's own test of a trader's screen (ZO_TradingHouseSearch:IsAtTradingHouse, tradinghouse_shared.lua).
    local interaction = rawget(_G, "GetInteractionType")
    if type(interaction) == "function" and interaction() == rawget(_G, "INTERACTION_TRADINGHOUSE") then
        return false, "a trader's screen is up"
    end
    if Scan.IsScanning() or (GSL.Deals and GSL.Deals.IsTurning()) then
        return false, "a scan runs"
    end
    if GSL.Finder and GSL.Finder.Busy and GSL.Finder.Busy() then
        return false, "the Market's index is being built or put right"
    end
    return true, ""
end

local Kick      -- below

---Say that the conversion has finished, once.
local function Finish()
    finished = true
    if run then
        -- The lookup the conversion wrote through is let go (Store.ReleaseLookup): the daily pass,
        -- which follows, makes its own where it tidies the list and lets that go as it ends.
        Store.ReleaseLookup()
        local parts = {}
        for _, stage in ipairs(stages) do
            parts[#parts + 1] = GSL.Fmt("%d %s", run.converted[stage.name] or 0, stage.unit)
        end
        GSL.Log("conversion: finished: %s converted, %d dropped, in %d step(s), %d ms of work; the add-on holds %.2f MB by its own count, %.2f before; %s",
            table.concat(parts, ", "), run.dropped, run.steps, run.workMs, HeldMb(), run.heldBefore, GSL.MemText())
        Alert(GSL.Fmt("Guild Sales Ledger: what was saved is converted (%s), %.1f MB held where %.1f were.", table.concat(parts, ", "), HeldMb(), run.heldBefore))
    end
    for index, listener in ipairs(listeners) do
        GSL.SafeCall("ConvertFinished" .. index, listener)
    end
end

---One step: one unit of the first stage with something left, where the gate is open.
local function Step()
    local open, why = Convert.Gate()
    if not open then
        return
    end
    local left, stage = Convert.Left()
    if not stage then
        return
    end
    if not run then
        local parts = {}
        for _, each in ipairs(stages) do
            parts[#parts + 1] = GSL.Fmt("%d %s", each.Left(), each.unit)
        end
        run = { begunMs = GetGameTimeMilliseconds(), steps = 0, workMs = 0, heldBefore = HeldMb(), converted = {}, dropped = 0 }
        GSL.Log("conversion: begun: %s in today's form to convert, a store or a batch a step; the add-on holds %.2f MB by its own count; %s", table.concat(parts, ", "), run.heldBefore, GSL.MemText())
        Alert("Guild Sales Ledger: converting what was saved to the smaller form, a store at a time. The Market reads both forms meanwhile.")
    end
    local startedMs = GetGameTimeMilliseconds()
    local ok, line, dropped = GSL.SafeCall("ConvertStep " .. stage.name, stage.Step)
    local ms = GetGameTimeMilliseconds() - startedMs
    run.steps, run.workMs = run.steps + 1, run.workMs + ms
    if ok and not dropped then
        run.converted[stage.name] = (run.converted[stage.name] or 0) + 1
    else
        run.dropped = run.dropped + 1
    end
    if ok and line then
        GSL.Log("conversion: %s, %d ms; %d left", line, ms, left - 1)
    elseif not ok then
        GSL.Log("conversion: a step of %s threw (%s): see the errors; %d left", stage.name, tostring(line), left - 1)
    end
    GSL.Count("conversionSteps")
end

---Look at the gate: enqueue the next step where it is open, look again later where it is not.
Kick = function()
    due = false
    if finished or queued then
        return
    end
    local left = Convert.Left()
    if left == 0 then
        Finish()
        return
    end
    local open = Convert.Gate()
    if not open then
        due = true
        zo_callLater(GSL.Guard("ConvertRetry", Kick), RETRY_MS)
        return
    end
    GSL.Count("conversionJobs")
    queued = Query.Enqueue({
        label = "convert",
        -- (A step after the first goes on from the step before it: the queue's pacing counts the
        -- heap's rise over the conversion's steps together, Query.Enqueue.)
        continues = run ~= nil,
        Step = function(job)
            Step()
            if Convert.Left() == 0 then
                -- The conversion's last step: the queue collects twice when it ends (Query's Tidy),
                -- so what the conversion made is not left standing once it has finished.
                job.tidy = true
            end
            return true
        end,
        Done = function()
            queued = nil
            due = true
            zo_callLater(GSL.Guard("ConvertNext", Kick), STEP_GAP_MS)
        end,
    })
end

---Main's arrival (the first entry into the world of a UI load): the conversion waits 30 s from here.
function Convert.Arrived()
    if arrivedMs then
        return
    end
    arrivedMs = GetGameTimeMilliseconds()
    for _, text in ipairs(alerts) do
        Alert(text)
    end
    alerts = {}
    if not due then
        due = true
        zo_callLater(GSL.Guard("ConvertAfterArrival", Kick), WAIT_AFTER_ARRIVAL_MS)
    end
end

---Be told when the conversion has finished (none left in any stage): the daily pass begins then.
---@param listener fun()
function Convert.OnFinished(listener)
    listeners[#listeners + 1] = listener
    if finished then
        GSL.SafeCall("ConvertFinishedLate", listener)
    end
end

---@return boolean nothing is left in today's form, said this load
function Convert.Finished()
    return finished
end

-- ---------------------------------------------------------------- the stage of the scans

---@param record any
---@return boolean the record, or the scan it carries, is in today's form
local function TodaysForm(record)
    return ScanUtils.Valid(record) and (not ScanUtils.IsPacked(record) or (ScanUtils.Valid(record.base) and not ScanUtils.IsPacked(record.base)))
end

---@return integer[] the traders whose scan (or the scan it carries) is in today's form, lowest id first
local function TodaysScans()
    local ids = {}
    for guildId, record in pairs(Store.Traders()) do
        if TodaysForm(record) then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids)
    return ids
end

local added = nil       -- the places the store being converted added to the one item list: freed again where it is dropped

---@param text string
---@return integer|nil
local function PlaceOf(text)
    local itemId = StoreUtils.ItemNumbers(text)
    if not itemId then
        return nil
    end
    local place = Store.PlaceOf(text, itemId)
    if not place then
        place = Store.Place(text, itemId)
        added[#added + 1] = place
    end
    return place
end

---What a converted scan holds, read back: listings, and their stacks, prices, sellers and ends added up.
local function ReadBack(record)
    local sums = { n = 0, stack = 0, price = 0, seller = 0, ends = 0 }
    ScanUtils.EachListing(record, function(_item, stack, price, ending, seller)
        sums.n, sums.stack, sums.price, sums.seller, sums.ends = sums.n + 1, sums.stack + stack, sums.price + price, sums.seller + seller, sums.ends + ending
    end)
    return sums
end

---@param old GuildSalesLedgerTrader in today's form
---@return GuildSalesLedgerTrader|nil new
---@return table|nil remap
---@return string|nil why it did not convert
local function ConvertOne(old)
    added = {}
    local new, remap, read = ScanUtils.Convert(old, PlaceOf)
    if not new then
        return nil, nil, "a listing names no item of its list"
    end
    if read.n ~= old.n then
        return nil, nil, GSL.Fmt("%d listing(s) read of the %d it says it holds", read.n, old.n)
    end
    local back = ReadBack(new)
    if back.n ~= read.n or back.stack ~= read.stack or back.price ~= read.price or back.seller ~= read.seller or back.ends ~= read.ends then
        return nil, nil, GSL.Fmt("what was written (%d listing(s)) does not read back as what was read (%d)", back.n, read.n)
    end
    return new, remap, nil
end

Convert.AddStage({
    name = "scans",
    unit = "scan(s)",
    Left = function()
        return #TodaysScans()
    end,
    Step = function()
        local guildId = TodaysScans()[1]
        if not guildId then
            return nil
        end
        local traders = Store.Traders()
        local old = traders[guildId]
        local name = ScanUtils.Name(old, guildId)
        local blocksBefore = #old.blocks
        local ok, new, remap, why
        -- A store dropped leaves nothing in the one item list: what it added there is freed.
        local function Undo()
            for index = #(added or {}), 1, -1 do
                Store.FreePlace(added[index])
            end
            added = nil
        end
        if ScanUtils.IsPacked(old) then
            -- Written in the packed form after the update, it carries a scan of today's form (it stopped early): that one is converted.
            ok, new, remap, why = pcall(ConvertOne, old.base)
            if ok and new then
                old.base = new
                ScanUtils.Seal(old)
                return GSL.Fmt("the scan %s (%d) carries in the packed form: %d listing(s)", name, guildId, new.n)
            end
            Undo()
            old.base = nil
            ScanUtils.Seal(old)
            return GSL.Fmt("the scan the scan of %s (%d) carries could not be converted (%s): dropped, the scan itself kept", name, guildId, tostring(ok and why or new)), true
        end
        ok, new, remap, why = pcall(ConvertOne, old)
        if not (ok and new) then
            Undo()
            Scan.Replace(guildId, old, nil, nil)
            return GSL.Fmt("the scan of %s (%d) could not be converted (%s): dropped alone, the others go on; the next scan of that store starts it afresh", name, guildId, tostring(ok and why or new)), true
        end
        Scan.Replace(guildId, old, new, remap)
        return GSL.Fmt("the scan of %s (%d) in the packed form: %d listing(s), %d block(s) where there were %d, %.0f KB where there were %.0f", name, guildId, new.n, #new.blocks,
            blocksBefore, ScanUtils.Bytes(new) / 1024, ScanUtils.Bytes(old) / 1024)
    end,
})

-- ---------------------------------------------------------------- the stage of the gone listings
-- After the scans: the listings that went between scans, a batch of some 1,000 a step (GoneActions).
Convert.AddStage({
    name = "gone",
    unit = "batch(es) of gone listings",
    Left = function()
        return GSL.Gone.ConvertLeft()
    end,
    Step = function()
        return GSL.Gone.ConvertStep()
    end,
})

-- ---------------------------------------------------------------- the stage of the sales
-- After the gone listings: the guilds' sales, 60 of today's blocks a step (StoreActions).
Convert.AddStage({
    name = "sales",
    unit = "batch(es) of sales",
    Left = function()
        return Store.SalesConvertLeft()
    end,
    Step = function()
        return Store.SalesConvertStep()
    end,
})

---Set up at the add-on's load: the packed-text check.
function Convert.Initialize()
    Convert.Check()
end

GSL.Convert = Convert
