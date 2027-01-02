-- Crafting order: the way through an order, station by station, and what to do now. CraftOrderPanel.lua
-- shows it.

local QOL = FurysQualityOfLife
local I = QOL.orderInner

-- The stations in the order they are visited, one set after the other
local WAY = { CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_WOODWORKING, CRAFTING_TYPE_JEWELRYCRAFTING }
local ENCHANTING = "enchanting"

local function GearKey(gear) return gear.set .. ":" .. gear.station end

-- The stop a row belongs to; I.stuck uses the same keys.
function I.StopKey(row)
    return row.station == CRAFTING_TYPE_ENCHANTING and ENCHANTING or GearKey(row.gear)
end

function I.StationName(station) return GetString("SI_TRADESKILLTYPE", station) end

local function SetName(set) return zo_strformat("<<1>>", GetItemSetName(set)) end

-- The sets as the order names them, pieces without a set last.
local function SetsOf(order)
    local sets, seen, plain = {}, {}, false
    for piece = 1, #order.links do
        local gear = order.gear and order.gear[piece]
        if gear and gear.set == 0 then
            plain = true
        elseif gear and not seen[gear.set] then
            seen[gear.set] = true
            sets[#sets + 1] = gear.set
        end
    end
    if plain then sets[#sets + 1] = 0 end
    return sets
end

local function CountPieces(order)
    local counts = { [ENCHANTING] = 0 }
    for piece = 1, #order.links do
        local gear, runes = order.gear and order.gear[piece], order.glyphs and order.glyphs[piece]
        if gear then counts[GearKey(gear)] = (counts[GearKey(gear)] or 0) + 1 end
        if runes or gear and gear.enchant then counts[ENCHANTING] = counts[ENCHANTING] + 1 end
    end
    return counts
end

-- How many pieces each stop still has, and how many glyphs can go on right now.
local function CountLeft(rows)
    local left, now = { [ENCHANTING] = 0 }, 0
    for _, row in ipairs(rows) do
        if row.station == CRAFTING_TYPE_ENCHANTING then
            now = now + 1
        else
            left[GearKey(row.gear)] = (left[GearKey(row.gear)] or 0) + 1
        end
        if row.runes or row.gear.enchant then left[ENCHANTING] = left[ENCHANTING] + 1 end
    end
    return left, now
end

-- The stops of an order: { key, station, set, total, left, now }; now = pieces that can be made there at once.
function I.Stops(order, rows)
    local stops, total = {}, CountPieces(order)
    local left, glyphsNow = CountLeft(rows)
    for _, set in ipairs(SetsOf(order)) do
        for _, station in ipairs(WAY) do
            local key = GearKey({ set = set, station = station })
            if total[key] then
                stops[#stops + 1] = { key = key, station = station, set = set, total = total[key], left = left[key] or 0,
                    now = left[key] or 0 }
            end
        end
    end
    if total[ENCHANTING] > 0 then
        stops[#stops + 1] = { key = ENCHANTING, station = CRAFTING_TYPE_ENCHANTING, total = total[ENCHANTING],
            left = left[ENCHANTING], now = glyphsNow }
    end
    return stops
end

function I.StopName(stop)
    local name = I.StationName(stop.station)
    if stop.set and stop.set ~= 0 then return name .. ", " .. SetName(stop.set) end
    return name
end

-- The next stop: the first with something to make that is not waiting for materials.
function I.NextStop(stops)
    local waiting
    for _, stop in ipairs(stops) do
        if stop.now > 0 then
            if not I.stuck[stop.key] then return stop end
            waiting = waiting or stop
        end
    end
    return waiting
end

-- The order the panel shows: one with work at the open station, else the oldest with work, else the
-- oldest that waits to be mailed.
function I.FrontOrder(list)
    local working
    for _, left in ipairs(list) do
        for _, row in ipairs(left.rows) do
            if I.Visit() and I.IsHere(row) then return left end
        end
        if #left.rows > 0 then working = working or left end
    end
    return working or list[1]
end

-- What to do now

local function HereText(rows, visit)
    if visit.state == "ask" or visit.state == "declined" then
        return GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HERE_WAIT)
    end
    local here = 0
    for _, row in ipairs(rows) do if I.IsHere(row) then here = here + 1 end end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HERE_MAKING), here)
end

local function NextText(stop)
    if stop.station == CRAFTING_TYPE_ENCHANTING then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEXT_ENCHANT), stop.now)
    end
    if stop.set == 0 then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEXT_ANY), stop.now)
    end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEXT_SET), SetName(stop.set), stop.now)
end

-- Title, text and "good" or "bad" for the panel's top box. stop = the one to go to, nil when all is made.
function I.WhatNow(left, stop, mine)
    local visit = I.Visit()
    if not stop then
        local ready = I.IsReady(left.order, mine)
        return GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ALL_MADE),
            GetString(ready and SI_FURYSQUALITYOFLIFE_CRAFT_ALL_MADE_TEXT or SI_FURYSQUALITYOFLIFE_CRAFT_NOT_IN_BAG), "good"
    end
    if visit and visit.state ~= "stuck" and visit.state ~= "done" then
        for _, row in ipairs(left.rows) do
            if I.IsHere(row) then
                return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_HERE), I.StationName(visit.station)),
                    HereText(left.rows, visit)
            end
        end
    end
    local stuck = I.stuck[stop.key]
    if stuck then return stuck.title, stuck.text, "bad" end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_NEXT), I.StationName(stop.station)), NextText(stop)
end

-- The short word at the end of a stop's line, and its color.
function I.StopState(stop, nextStop)
    local T = QOL.Theme
    if stop.left == 0 then return GetString(SI_FURYSQUALITYOFLIFE_CRAFT_DONE), T.GOOD end
    if I.stuck[stop.key] then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_N_LEFT), stop.left), T.BAD
    end
    if stop ~= nextStop then return GetString(SI_FURYSQUALITYOFLIFE_CRAFT_AFTER_THAT), T.SUB end
    local visit = I.Visit()
    if visit and visit.station == stop.station and visit.state == "working" then
        return GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MAKING_NOW), T.VIOLET
    end
    return GetString(SI_FURYSQUALITYOFLIFE_CRAFT_GO_HERE), T.WARN
end
