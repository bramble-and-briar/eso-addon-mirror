-- Goes through the watch list at the trader the player is standing at, one search at a time.
-- The game sets the pace: each search waits for the game's own cooldown and for its answer to the last one.
TradeScout = TradeScout or {}
local TS = TradeScout
local Scan = {}
TS.Scan = Scan

local TICK = "TradeScoutTick"
local MATCH_TIMEOUT, ANSWER_TIMEOUT, RETRY_WAIT, MAX_TRIES = 6000, 20000, 3000, 3
local KEEP = 20 -- cheapest listings kept for each item

-- an empty answer is asked once more, for so many items of a scan: each look costs the game's three seconds
local LOOK_AGAIN, LOOKS_AGAIN = 2500, 6
Scan.hashes = {} -- item name -> name hashes the game gave for it this session
Scan.names = {} -- item name -> the names those hashes stand for, in small letters
Scan.book = {} -- trader -> what the newest scan there saw of each item, to hold against the player's own search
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
    run.state, run.tries, run.waitUntil, run.empty = "ready", 0, 0, false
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

local function Plain(name) return TS.Lower(TS.Clean(zo_strformat("<<1>>", name))) end

---Remember on this console how far the guild's newest scan got. A search that failed does not count; a name the game does not have can be no fault.
local function Reached()
    local n = 0
    for _, e in ipairs(run.log) do if e.how == "ok" or e.how == "none" or e.how == "name" then n = n + 1 end end
    if n == 0 then return end
    local now, had = GetTimeStamp(), TS.sv.scanned[run.trader]
    TS.sv.scanned[run.trader] = { t = now, n = n, f = n == #run.items and now or had and had.f or nil }
end

---Note how the search for an item ended. how: ok, none (nothing listed), silent (no answer), fast (turned away as too fast),
---refused, other (listings of something else came back), filter (the game did not take the name), name (no such item).
local function Mark(how, count, rows)
    local name = run.items[run.at]
    local row, now = rows and rows[1], GetTimeStamp()
    local e = { name = name, how = how, count = count or 0, tries = run.tries + (run.empty and 2 or 1) }
    run.log[#run.log + 1] = e
    if row then
        e.unit, e.stack, e.price = row.unit, row.stack, row.price
        local rest = {}
        for i = 2, math.min(5, #rows) do rest[i - 1] = rows[i].unit end
        e.near = #rest >= 2 and TS.Median(rest) or nil
        e.usual = Scan.Usual(name, math.floor(run.stamp / 86400))
        e.was, e.low, e.where, e.others = TS.Results.Remember(name, run.trader, row.unit, now)
    end
    local book = Scan.book[run.trader]
    if not book or book.stamp ~= run.stamp then
        book = { stamp = run.stamp, items = {} }
        Scan.book[run.trader] = book
    end
    Reached()
    book.items[TS.Lower(name)] = { name = name, how = how, count = count or 0, unit = row and row.unit, at = now }
end

local function Ago(t)
    local s = math.max(0, GetTimeStamp() - t)
    if s < 90 then return "just now" end
    if s < 5400 then return math.floor(s / 60 + 0.5) .. " min ago" end
    if s < 172800 then return math.floor(s / 3600 + 0.5) .. " h ago" end
    return math.floor(s / 86400 + 0.5) .. " days ago"
end

---When a guild's trader was last scanned, from what this console keeps. It goes by guild, so a new holder starts at none.
function Scan.LastText(guild)
    local e, all = TS.sv.scanned[guild], #TS.sv.items
    if not e then return "Not scanned yet." end
    if not e.n then return "Scanned " .. Ago(e.t) .. "." end
    if e.n >= all then return string.format("Scanned %s, all %d items.", Ago(e.t), all) end
    local before = e.f and e.f < e.t and " Last full scan " .. Ago(e.f) .. "." or ""
    return string.format("Scanned %s, only %d of %d items.%s", Ago(e.t), e.n, all, before)
end

---At loading: take the times of scans made before these were kept from the prices that are, and drop what is a month old.
function Scan.Remind(now)
    local kept = TS.sv.scanned
    if next(kept) == nil then
        for _, seen in pairs(TS.sv.seen) do
            for who, p in pairs(seen) do if not kept[who] or kept[who].t < p.t then kept[who] = { t = p.t } end end
        end
    end
    for who, e in pairs(kept) do if now - e.t > 30 * 86400 then kept[who] = nil end end
end

---Whether every listing in the answer is the item that was asked for. The answer carries no other sign of its question.
local function IsOurs(name, count)
    local wanted = Scan.names[name] or {}
    for i = 1, count do
        local _, got, _, stack = GetTradingHouseSearchResultItemInfo(i)
        local plain = Plain(got)
        if stack and stack > 0 and not wanted[plain] and plain ~= TS.Lower(name) then
            -- the name the game itself would search this listing by, in case the shown one is worded differently
            local link = GetTradingHouseSearchResultItemLink(i)
            if not wanted[Plain(GetItemLinkTradingHouseItemSearchName(link))] then return false, plain end
        end
    end
    return true
end

local function ReadResults()
    local count, _, more = GetTradingHouseSearchResultsInfo()
    local name = run.items[run.at]
    local rows, units = {}, {}
    local since = GetTimeStamp() - run.stamp -- a paused scan can be long past its stamp
    for i = 1, count do
        local _, _, _, stack, _, left, price = GetTradingHouseSearchResultItemInfo(i)
        if stack and stack > 0 and price and price > 0 then
            -- the minute it runs out, counted from the stamp: the same listing has the same one at the next scan
            local ends = left and left > 0 and math.floor((since + left) / 60 + 0.5) or 0
            rows[#rows + 1] = { price = price, stack = stack, unit = price / stack, ends = ends, left = left }
        end
    end
    table.sort(rows, function(a, b) return a.unit < b.unit end)
    local parts = {}
    for i = 1, #rows do
        units[i] = rows[i].unit
        if i <= KEEP then parts[i] = string.format("%d:%d:%d", rows[i].price, rows[i].stack, rows[i].ends) end
    end
    TS.Queue(table.concat({ "L", run.stamp, run.trader, run.zone, name, #rows, more and 1 or 0, table.concat(parts, ";") }, "|"))
    TS.Stats.Note(name, run.trader, rows, more, GetTimeStamp())
    run.found = run.found + #rows
    Mark(#rows > 0 and "ok" or "none", #rows, rows)
    local today = math.floor(run.stamp / 86400)
    local usual = Scan.Usual(name, today)
    if usual then
        local low = run.log[#run.log].low
        for i = 1, math.min(3, #rows) do
            -- nobody pays the usual price while the next listings here, or another trader, ask less
            local after = {}
            for j = i + 1, math.min(i + 3, #rows) do after[#after + 1] = rows[j].unit end
            local fair = math.min(usual, low or usual, #after > 0 and TS.Median(after) or usual)
            -- 8% goes in fees, so only a clear gap is worth naming. A lot left lying here undercuts every dearer one.
            if rows[i].unit > fair * 0.8 then break end
            run.deals[#run.deals + 1] = { name = name, stack = rows[i].stack, price = rows[i].price, off = 1 - rows[i].unit / fair, fair = fair, capped = fair < usual }
        end
    end
    KeepDay(name, units, today)
end

---Queue how a run went, whether it reached the end or was left.
local function Record(r)
    local took = r.active
    if r.done > 0 then
        TS.Queue(table.concat({ "S", r.stamp, r.trader, r.zone, took, r.done, r.failed, r.maxCooldown, r.maxAnswer, r.terms, TS.version }, "|"))
        local line = ""
        for _, e in ipairs(r.log) do
            local part = string.format("%s:%s:%d:%d", (string.gsub(e.name, ":", " ")), e.how, e.count, e.tries)
            if #line + #part > TS.MAX_LINE - 200 then
                TS.Queue(table.concat({ "A", r.stamp, r.trader, r.zone, line }, "|"))
                line = ""
            end
            line = line .. (line ~= "" and ";" or "") .. part
        end
        if line ~= "" then TS.Queue(table.concat({ "A", r.stamp, r.trader, r.zone, line }, "|")) end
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

local SAID = { none = "None listed", silent = "No answer", fast = "Turned away as too fast", refused = "Refused", other = "Wrong items came back", filter = "Name not taken", name = "No such item" }
local ORDER = { "none", "silent", "fast", "refused", "other", "filter", "name" }

---Every item a scan came back without, by reason.
function Scan.Missing(log)
    local by, lines = {}, {}
    for _, e in ipairs(log) do
        if e.how ~= "ok" then
            by[e.how] = by[e.how] or {}
            table.insert(by[e.how], e.name)
        end
    end
    for _, how in ipairs(ORDER) do
        local l = by[how]
        if l then lines[#lines + 1] = string.format("%s: %s%s", SAID[how], table.concat(l, ", ", 1, math.min(6, #l)), #l > 6 and string.format(" and %d more", #l - 6) or "") end
    end
    return lines
end

---The end of a run. why is nil when every item was tried.
function Scan.Stop(why)
    if not run then return end
    local r = Halt()
    Record(r)
    if not why then r.ended = Now() end
    if ClearAllTradingHouseSearchTerms and AtTrader() then ClearAllTradingHouseSearchTerms() end
    if #r.log == 0 then return TS.Show(why and why .. "." or "Nothing was scanned.", 8) end
    local send = not why and r.done > 0 and TS.sv.autoSend and TS.sv.url ~= ""
    if not send then return TS.Results.Show(r, why) end
    -- the browser page comes at once; the pages of the scan are there when it is closed
    TS.Send.Start(false, function() if AtTrader() and not run then TS.Results.Show(r) end end)
end

local function Fail(how)
    run.tries = run.tries + 1
    -- ask the game for the name afresh, in case the one held is the trouble
    Scan.hashes[run.items[run.at]] = nil
    if run.tries >= MAX_TRIES then
        run.tries = run.tries - 1
        Mark(how)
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
        if now > run.deadline then Fail("filter") end
        return
    elseif run.state == "waiting" then
        if now > run.deadline then Fail("silent") end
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
        if not run.task then Fail("filter") end
        return
    end
    if cooldown > 0 or not TS.MayAsk() then return end
    ClearAllTradingHouseSearchTerms()
    -- without its filter a search would bring back the cheapest of everything
    if SetTradingHouseFilter(TRADING_HOUSE_FILTER_TYPE_NAME_HASH, unpack(hashes)) == false then return Fail("filter") end
    run.state, run.sentAt, run.deadline, run.expecting = "waiting", now, now + ANSWER_TIMEOUT, true
    Progress()
    TS.Asked("a trader search")
    ExecuteTradingHouseSearch(0, TRADING_HOUSE_SORT_SALE_PRICE_PER_UNIT, true, false)
end

Scan.Tick = TS.Guard(Tick)

function Scan.OnMatch(id, count)
    if not run or run.state ~= "matching" or id ~= run.task then return end
    local name = run.items[run.at]
    if count == 0 then
        run.failed = run.failed + 1
        run.unknown[#run.unknown + 1] = name
        Mark("name")
        return Next()
    end
    local hashes, called = {}, {}
    for i = 1, math.min(count, run.terms) do
        local full, hash = GetMatchTradingHouseItemNamesResult(id, i)
        hashes[i] = hash
        called[Plain(full)] = true
    end
    Scan.hashes[name], Scan.names[name] = hashes, called
    run.state = "ready"
end

function Scan.OnAwaiting(kind)
    if kind ~= TRADING_HOUSE_RESULT_SEARCH_PENDING then return end
    if not run then return TS.Results.Aside() end
    if run.expecting then run.expecting = false else Scan.Pause("Your own search comes first") end
end

function Scan.OnAnswer(kind, result)
    if kind ~= TRADING_HOUSE_RESULT_SEARCH_PENDING then return end
    if not run then
        if result == TRADING_HOUSE_RESULT_SUCCESS and AtTrader() then Scan.Compare() end
        return
    end
    if run.state ~= "waiting" then return end
    if result ~= TRADING_HOUSE_RESULT_SUCCESS then return Fail(result == TRADING_HOUSE_RESULT_SEARCH_RATE_EXCEEDED and "fast" or "refused") end
    run.maxAnswer = math.max(run.maxAnswer, Now() - run.sentAt)
    local name = run.items[run.at]
    local count = GetTradingHouseSearchResultsInfo()
    local ours, got = IsOurs(name, count)
    if not ours then
        run.stray = name .. " brought back " .. got
        return Fail("other")
    end
    if count == 0 and not run.empty and run.looks < LOOKS_AGAIN then
        run.looks = run.looks + 1
        run.empty, run.state, run.waitUntil = true, "ready", Now() + LOOK_AGAIN
        Scan.hashes[name] = nil
        return
    end
    ReadResults()
    run.done = run.done + 1
    Next()
end

---The player searched by hand at a trader scanned before: hold what the game shows them against what the scan saw.
---Only a cheaper listing, or any listing where the scan saw none, speaks against the scan: the player's search may be narrowed.
function Scan.Compare()
    local trader = TraderName()
    local book = Scan.book[trader]
    if not book then return end
    local hand, now = {}, GetTimeStamp()
    for i = 1, (GetTradingHouseSearchResultsInfo()) do
        local _, got, _, stack, _, _, price = GetTradingHouseSearchResultItemInfo(i)
        if stack and stack > 0 and price and price > 0 then
            local key = Plain(got)
            local seen = book.items[key]
            if seen and seen.how ~= "name" and now - seen.at < 3600 then
                local h = hand[key] or { count = 0, unit = math.huge }
                h.count, h.unit = h.count + 1, math.min(h.unit, price / stack)
                hand[key] = h
            end
        end
    end
    local lines = {}
    for key, h in pairs(hand) do
        local seen = book.items[key]
        local good = seen.how == "ok" and h.unit >= seen.unit - 0.01
        TS.Queue(table.concat({ "V", now, trader, seen.name, h.count, math.floor(h.unit * 100 + 0.5), seen.count, math.floor((seen.unit or 0) * 100 + 0.5), seen.how, seen.at }, "|"))
        if #lines < 5 then
            lines[#lines + 1] = string.format("%s: %s. You see %s each, the scan had %s.", seen.name, good and "matches" or seen.how == "ok" and "CHEAPER ONE NOW" or "THE SCAN MISSED IT",
                TS.Gold(h.unit), seen.how == "ok" and TS.Gold(seen.unit) .. " each" or string.lower(SAID[seen.how] or seen.how))
        end
    end
    if #lines > 0 then
        table.sort(lines)
        TS.Show("Your search against the scan\n" .. table.concat(lines, "\n"), 10)
    end
end

---What the newest scan saw, item by item, in chat.
function Scan.Audit()
    if not Scan.last then return TS.Say("No scan since loading. Scan a trader first.") end
    TS.Say("Last scan, at " .. Scan.last.trader .. ". Search any of these there by hand, and Trade Scout says whether it matches.")
    local book = Scan.book[Scan.last.trader]
    for _, e in ipairs(Scan.last.log) do
        local b = book and book.items[TS.Lower(e.name)]
        TS.Say(e.how == "ok" and string.format("%s: %d listed, cheapest %s each", e.name, e.count, b and b.unit and TS.Gold(b.unit) or "?") or string.format("%s: %s", e.name, SAID[e.how] or e.how))
    end
    if Scan.last.stray then TS.Say("Turned away: " .. Scan.last.stray) end
end

function Scan.Start()
    if run then return end
    if not AtTrader() then return TS.Say("Open a guild trader first.") end
    if TS.Hushed() then return TS.Show(TS.sv.quiet and "Trade Scout is quiet. Type /scout quiet off to scan." or "Not scanning: the game warned about too many messages. Wait ten minutes.", 8) end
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
    TS.Results.Aside()
    run = {
        items = items, at = 1, state = "ready", tries = 0, waitUntil = 0, done = 0, failed = 0, found = 0, deals = {}, unknown = {}, log = {}, empty = false, looks = 0,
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
    On(EVENT_CLOSE_TRADING_HOUSE, "Close", function() Scan.Pause("You left the trader") TS.Results.Left() end)
    On(EVENT_TRADING_HOUSE_SELECTED_GUILD_CHANGED, "Guild", function() Scan.Pause("You switched guilds") end)
    On(EVENT_MATCH_TRADING_HOUSE_ITEM_NAMES_COMPLETE, "Match", Scan.OnMatch)
    On(EVENT_TRADING_HOUSE_AWAITING_RESPONSE, "Awaiting", Scan.OnAwaiting)
    On(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, "Answer", Scan.OnAnswer)
end
