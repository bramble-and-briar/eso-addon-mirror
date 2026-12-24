-- Goes through the watch list at the trader the player is standing at, one search at a time.
-- The game sets the pace: each search waits for the game's own cooldown and for its answer to the last one.
TradeScout = TradeScout or {}
local TS = TradeScout
local Scan = {}
TS.Scan = Scan

local TICK = "TradeScoutTick"
local MATCH_TIMEOUT, ANSWER_TIMEOUT, RETRY_WAIT, MAX_TRIES = 6000, 20000, 3000, 3
local KEEP = 12 -- cheapest listings kept for each item

Scan.hashes = {} -- item name -> name hashes the game gave for it this session
local PAUSE_HOLDS = 1800000 -- a paused scan can be picked up for half an hour
local run, paused = nil, nil

local function Now() return GetGameTimeMilliseconds() end
local function AtTrader() return GetInteractionType() == INTERACTION_TRADINGHOUSE end
local function PlayerBusy()
    local s = TRADING_HOUSE_SEARCH
    return s ~= nil and (s.waitingToSearch or false)
end
local function GameBusy()
    local s = TRADING_HOUSE_SEARCH
    return s ~= nil and s.IsAwaitingResponse ~= nil and s:IsAwaitingResponse() and not s.awaitingResponseTimedOut
end

function Scan.Running() return run ~= nil end

local function TraderName()
    local _, guild = GetCurrentTradingHouseGuildDetails()
    return TS.Clean(guild)
end

Scan.Trader = TraderName

---The scan waiting to be picked up at the trader now open, if there is one.
function Scan.Paused()
    if paused and Now() - paused.pausedAt < PAUSE_HOLDS and AtTrader() and TraderName() == paused.trader then return paused end
end

local function Progress()
    TS.Show(string.format("Scanning %d of %d: %s", math.min(run.at, #run.items), #run.items, run.items[run.at] or ""))
end

local function Next()
    run.at = run.at + 1
    run.state, run.tries, run.waitUntil = "ready", 0, 0
end

---The usual price from earlier days' scans on this console; nil until three days are held.
function Scan.Usual(name, today)
    local held = {}
    for day, value in pairs(TS.sv.days[TS.Lower(name)] or {}) do
        if day < today then held[#held + 1] = value end
    end
    if #held < 3 then return nil end
    return TS.Median(held), #held
end

local function KeepDay(name, units, today)
    -- the middle of the cheapest five is steadier than the single lowest price
    local first = {}
    for i = 1, math.min(5, #units) do first[i] = units[i] end
    local value = TS.Median(first)
    if not value then return end
    local key = TS.Lower(name)
    local days = TS.sv.days[key] or {}
    TS.sv.days[key] = days
    value = math.floor(value + 0.5)
    days[today] = days[today] and math.min(days[today], value) or value
    for day in pairs(days) do
        if day < today - TS.HISTORY_DAYS then days[day] = nil end
    end
end

local function ReadResults()
    local count, _, more = GetTradingHouseSearchResultsInfo()
    local name = run.items[run.at]
    local rows, units = {}, {}
    for i = 1, count do
        local _, _, _, stack, _, _, price = GetTradingHouseSearchResultItemInfo(i)
        if stack and stack > 0 and price and price > 0 then
            rows[#rows + 1] = { price = price, stack = stack, unit = price / stack }
        end
    end
    table.sort(rows, function(a, b) return a.unit < b.unit end)
    local parts = {}
    for i = 1, #rows do
        units[i] = rows[i].unit
        if i <= KEEP then parts[i] = string.format("%d:%d", rows[i].price, rows[i].stack) end
    end
    TS.Queue(table.concat({ "L", run.stamp, run.trader, run.zone, name, #rows, more and 1 or 0, table.concat(parts, ";") }, "|"))
    run.found = run.found + #rows
    local today = math.floor(run.stamp / 86400)
    local usual = Scan.Usual(name, today)
    if usual then
        for i = 1, math.min(3, #rows) do
            -- 8% goes in fees, so only a clear gap is worth naming
            if rows[i].unit <= usual * 0.8 then
                run.deals[#run.deals + 1] = { name = name, stack = rows[i].stack, price = rows[i].price, off = 1 - rows[i].unit / usual }
            end
        end
    end
    KeepDay(name, units, today)
end

---Queue how a run went, whether it reached the end or was left.
local function Record(r)
    local took = r.active
    if r.done > 0 then
        TS.Queue(table.concat({ "S", r.stamp, r.trader, r.zone, took, r.done, r.failed, r.maxCooldown, r.maxAnswer, r.terms, TS.version }, "|"))
        TS.sv.lastScan = { trader = r.trader, ms = took, searches = r.done, failed = r.failed, cooldown = r.maxCooldown, answer = r.maxAnswer, terms = r.terms, unknown = table.concat(r.unknown, ", ") }
    end
end

local function Halt()
    local r = run
    run = nil
    EVENT_MANAGER:UnregisterForUpdate(TICK)
    r.active = r.active + Now() - r.began
    return r
end

---Set the scan aside; the button picks it up where it stopped.
function Scan.Pause(why)
    if not run then return end
    local r = Halt()
    r.pausedAt, paused = Now(), r
    TS.Show(string.format("%s. Paused at %d of %d.\n%s", why, r.at - 1, #r.items, AtTrader() and "Press the scan button to go on." or "Open this trader again and press the scan button to go on."), 10)
end

---The end of a run. why is nil when every item was tried.
function Scan.Stop(why)
    if not run then return end
    local r = Halt()
    Record(r)
    if ClearAllTradingHouseSearchTerms and AtTrader() then ClearAllTradingHouseSearchTerms() end
    local lines = { string.format("%s: %d of %d items in %.0f seconds%s", r.trader, r.done, #r.items, r.active / 1000, why and (". " .. why) or "") }
    table.sort(r.deals, function(a, b) return a.off > b.off end)
    for i = 1, math.min(6, #r.deals) do
        local d = r.deals[i]
        lines[#lines + 1] = string.format("%d %s for %s, %d%% under usual", d.stack, d.name, TS.Gold(d.price), math.floor(d.off * 100))
    end
    TS.Show(table.concat(lines, "\n"), 25)
    if not why and r.done > 0 and TS.sv.autoSend and TS.sv.url ~= "" then
        TS.Send.Start()
    end
end

local function Fail()
    run.tries = run.tries + 1
    if run.tries >= MAX_TRIES then
        run.failed = run.failed + 1
        Next()
    else
        run.state, run.waitUntil = "ready", Now() + RETRY_WAIT * run.tries
    end
end

local function Tick()
    if not run then return end
    if not AtTrader() then return Scan.Pause("You left the trader") end
    if PlayerBusy() then return Scan.Pause("Your own search comes first") end
    local now = Now()
    if run.at > #run.items then return Scan.Stop() end
    if run.state == "matching" then
        if now > run.deadline then Fail() end
        return
    elseif run.state == "waiting" then
        if now > run.deadline then Fail() end
        return
    end
    if now < run.waitUntil then return end
    if GameBusy() then
        run.busySince = run.busySince or now
        if now - run.busySince > ANSWER_TIMEOUT then return Scan.Stop("The trader stopped answering") end
        return
    end
    run.busySince = nil
    local cooldown = GetTradingHouseCooldownRemaining()
    if cooldown > run.maxCooldown then run.maxCooldown = cooldown end
    local name = run.items[run.at]
    local hashes = Scan.hashes[name]
    if not hashes then
        -- the match is narrowed by whatever filters are set, so clear them first
        ClearAllTradingHouseSearchTerms()
        run.state, run.deadline = "matching", now + MATCH_TIMEOUT
        run.task = MatchTradingHouseItemNames(GetString(SI_TRADING_HOUSE_EXACT_NAME_SEARCH_START_DELIMITER) .. name .. GetString(SI_TRADING_HOUSE_EXACT_NAME_SEARCH_END_DELIMITER))
        if not run.task then Fail() end
        return
    end
    if cooldown > 0 then return end
    ClearAllTradingHouseSearchTerms()
    SetTradingHouseFilter(TRADING_HOUSE_FILTER_TYPE_NAME_HASH, unpack(hashes))
    run.state, run.sentAt, run.deadline, run.expecting = "waiting", now, now + ANSWER_TIMEOUT, true
    Progress()
    ExecuteTradingHouseSearch(0, TRADING_HOUSE_SORT_SALE_PRICE_PER_UNIT, true, false)
end

Scan.Tick = TS.Guard(Tick)

function Scan.OnMatch(id, count)
    if not run or run.state ~= "matching" or id ~= run.task then return end
    local name = run.items[run.at]
    if count == 0 then
        run.failed = run.failed + 1
        run.unknown[#run.unknown + 1] = name
        return Next()
    end
    local hashes = {}
    for i = 1, math.min(count, run.terms) do
        local _, hash = GetMatchTradingHouseItemNamesResult(id, i)
        hashes[i] = hash
    end
    Scan.hashes[name] = hashes
    run.state = "ready"
end

function Scan.OnAwaiting(kind)
    if not run or kind ~= TRADING_HOUSE_RESULT_SEARCH_PENDING then return end
    if run.expecting then run.expecting = false else Scan.Pause("Your own search comes first") end
end

function Scan.OnAnswer(kind, result)
    if not run or run.state ~= "waiting" or kind ~= TRADING_HOUSE_RESULT_SEARCH_PENDING then return end
    if result ~= TRADING_HOUSE_RESULT_SUCCESS then return Fail() end
    run.maxAnswer = math.max(run.maxAnswer, Now() - run.sentAt)
    ReadResults()
    run.done = run.done + 1
    Next()
end

function Scan.Start()
    if run then return end
    if not AtTrader() then return TS.Say("Open a guild trader first.") end
    local held = Scan.Paused()
    if held then
        run, paused = held, nil
        run.state, run.waitUntil, run.busySince, run.expecting, run.began = "ready", 0, nil, false, Now()
        Scan.last = run
        Progress()
        return EVENT_MANAGER:RegisterForUpdate(TICK, 50, Scan.Tick)
    end
    if paused then
        Record(paused)
        paused = nil
    end
    local items = {}
    for i, name in ipairs(TS.sv.items) do items[i] = name end
    if #items == 0 then return TS.Say("Your watch list is empty. Use /scout add and an item's name.") end
    run = {
        items = items, at = 1, state = "ready", tries = 0, waitUntil = 0, done = 0, failed = 0, found = 0, deals = {}, unknown = {},
        trader = TraderName(), zone = TS.Clean(zo_strformat("<<t:1>>", GetUnitZone("player"))),
        stamp = GetTimeStamp(), began = Now(), active = 0, maxCooldown = 0, maxAnswer = 0,
        terms = math.max(1, GetMaxTradingHouseFilterExactTerms(TRADING_HOUSE_FILTER_TYPE_NAME_HASH) or 1),
    }
    Scan.last = run
    Progress()
    EVENT_MANAGER:RegisterForUpdate(TICK, 50, Scan.Tick)
end

function Scan.Register()
    local function On(event, suffix, fn)
        EVENT_MANAGER:RegisterForEvent(TS.name .. suffix, event, TS.Guard(function(_, ...) fn(...) end))
    end
    On(EVENT_OPEN_TRADING_HOUSE, "Open", function()
        -- the trader's guild and listings arrive a moment after the window opens
        if TS.sv.scanOnOpen then zo_callLater(TS.Guard(function() if AtTrader() then Scan.Start() end end), 1500) end
    end)
    On(EVENT_CLOSE_TRADING_HOUSE, "Close", function() Scan.Pause("You left the trader") end)
    On(EVENT_TRADING_HOUSE_SELECTED_GUILD_CHANGED, "Guild", function() Scan.Pause("You switched guilds") end)
    On(EVENT_MATCH_TRADING_HOUSE_ITEM_NAMES_COMPLETE, "Match", Scan.OnMatch)
    On(EVENT_TRADING_HOUSE_AWAITING_RESPONSE, "Awaiting", Scan.OnAwaiting)
    On(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, "Answer", Scan.OnAnswer)
end
