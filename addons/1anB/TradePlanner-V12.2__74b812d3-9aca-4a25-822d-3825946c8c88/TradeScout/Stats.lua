-- What the item screen says about an item, from this console alone: every listing the scans saw in the last three days, each
-- counted once, what the player's guilds sold, and the two lines another add-on showed. The console can't hear from the server.
TradeScout = TradeScout or {}
local TS = TradeScout
local Stats = {}
TS.Stats = Stats

local KEEP, ROUND = 3 * 86400, 46656 -- 36^3 minutes, more than a listing's 30 days
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local cache = {}

local function Mark(minute)
    minute = minute % ROUND
    local a, b, c = math.floor(minute / 1296), math.floor(minute / 36) % 36, minute % 36
    return string.sub(DIGITS, a + 1, a + 1) .. string.sub(DIGITS, b + 1, b + 1) .. string.sub(DIGITS, c + 1, c + 1)
end

-- the entries of held text, each "price for one in hundredths" and "@" and the minute it runs out
local function Without(text, now)
    local kept = {}
    for entry, price, mark in string.gmatch(text, "((%d+)@(%w+));") do
        local minute, found = tonumber(mark, 36), nil
        -- the minute can round the other way at the next look
        for step = -1, 1 do
            local key = price .. "@" .. Mark(minute + step)
            if not found and (now[key] or 0) > 0 then found = key end
        end
        if found then now[found] = now[found] - 1 else kept[#kept + 1] = entry .. ";" end
    end
    return table.concat(kept)
end

---Hold what a search just saw at a trader. rows: { unit =, left = seconds until it runs out }, cheapest first.
---What stood here before and is gone now is kept apart, so a listing seen by five scans still counts once.
function Stats.Note(name, trader, rows, more, now)
    local key = TS.Lower(name)
    local item = TS.sv.book[key] or {}
    TS.sv.book[key] = item
    cache[key] = nil
    local parts, count, size = {}, {}, 0
    for _, r in ipairs(rows) do
        local entry = string.format("%.0f@%s", r.unit * 100, Mark(math.floor((now + (r.left or 0)) / 60 + 0.5)))
        size = size + #entry + 1
        if size > TS.MAX_LINE then more = true break end
        parts[#parts + 1] = entry .. ";"
        count[entry] = (count[entry] or 0) + 1
    end
    local was, old = item[trader], {}
    if was then
        table.insert(was.old, 1, { t = was.t, s = was.s })
        for _, o in ipairs(was.old) do
            if now - o.t <= KEEP then
                local s = Without(o.s, count)
                if s ~= "" then old[#old + 1] = { t = o.t, s = s } end
            end
        end
    end
    item[trader] = { t = now, s = table.concat(parts), more = more or nil, old = old }
end

---Drop what is older than three days.
function Stats.Prune(now)
    cache = {}
    for key, item in pairs(TS.sv.book) do
        for trader, r in pairs(item) do
            for i = #r.old, 1, -1 do if now - r.old[i].t > KEEP then table.remove(r.old, i) end end
            if now - r.t > KEEP then item[trader] = nil end
        end
        if next(item) == nil then TS.sv.book[key] = nil end
    end
end

---Average, median and where the middle eight in ten lie, of prices for one. The list is put in order. Far-off prices
---(over five times the middle, or under a fifth) stay out of the average: one joke listing would decide it.
function Stats.Spread(units)
    local n = #units
    if n == 0 then return nil end
    table.sort(units)
    local median = n % 2 == 1 and units[(n + 1) / 2] or (units[n / 2] + units[n / 2 + 1]) / 2
    local sum, k = 0, 0
    for _, u in ipairs(units) do if u <= median * 5 and u >= median / 5 then sum, k = sum + u, k + 1 end end
    local function At(share)
        local x = 1 + (n - 1) * share
        local i = math.floor(x)
        return units[i] + (units[math.min(n, i + 1)] - units[i]) * (x - i)
    end
    return { n = n, average = k > 0 and sum / k or median, median = median, low = At(0.1), high = At(0.9), least = units[1], most = units[n] }
end

---The listings seen in the last three days: a Spread, with where the lowest and highest stood; nil when none.
function Stats.Listed(name)
    local key, now = TS.Lower(name), GetTimeStamp()
    if cache[key] ~= nil then return cache[key] or nil end
    local units, traders, more, least, most, at, over, last = {}, 0, false, nil, nil, nil, nil, 0
    for trader, r in pairs(TS.sv.book[key] or {}) do
        local before = #units
        local function Take(t, s)
            if now - t > KEEP then return end
            last = math.max(last, t)
            for price in string.gmatch(s, "(%d+)@") do
                local u = tonumber(price) / 100
                units[#units + 1] = u
                if not least or u < least then least, at = u, trader end
                if not most or u > most then most, over = u, trader end
            end
        end
        Take(r.t, r.s)
        for _, o in ipairs(r.old) do Take(o.t, o.s) end
        if now - r.t <= KEEP then more = more or r.more == true end
        if #units > before then traders = traders + 1 end
    end
    local out = Stats.Spread(units)
    if out then out.traders, out.more, out.at, out.over, out.last = traders, more, at, over, last end
    cache[key] = out or false
    return out
end

---The names whose guild sales are worth summing up: what is watched and what the item screen lists.
function Stats.Wanted()
    local want = {}
    local function Add(list) for _, name in ipairs(list) do want[TS.Lower(name)] = true end end
    Add(TS.sv.items)
    for _, list in pairs(TS.Catalog) do Add(list) end
    Add(TS.sv.best)
    return want
end

---Keep what the guilds' sales of the last 30 days come to. by: small name -> prices for one.
function Stats.Sold(by)
    local now, out = GetTimeStamp(), {}
    for key, units in pairs(by) do
        local s = Stats.Spread(units)
        out[key] = { t = now, n = s.n, a = math.floor(s.average * 100 + 0.5), m = math.floor(s.median * 100 + 0.5), l = math.floor(s.low * 100 + 0.5), h = math.floor(s.high * 100 + 0.5) }
    end
    TS.sv.sold = out
end

---Keep the two lines read from another add-on, in hundredths: whole numbers are what saved data holds safely.
function Stats.Reported(name, average, low, high)
    local function Whole(v) return v and math.floor(v * 100 + 0.5) end
    TS.sv.said[TS.Lower(name)] = { t = GetTimeStamp(), a = Whole(average), l = Whole(low), h = Whole(high) }
end
