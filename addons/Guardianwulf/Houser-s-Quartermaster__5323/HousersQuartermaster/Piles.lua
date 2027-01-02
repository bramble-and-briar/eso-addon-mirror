-- Houser's Quartermaster: unload my pack. In a home you have ticked as a storehouse he sets the furnishings you carry
-- out on the floor by type (the game's own furnishing categories), the same pieces piled up on one spot, in rows with
-- an aisle between them. First one of every kind is set down in front of you and measured; then he knows how much
-- room it all takes, and puts the small things nearest and the big ones behind them. He works round whatever stands
-- there already. For a small home there are heaps instead: one spot for every type, close together.
-- Never in any other home.

local HQ = HousersQuartermaster
local P = {}
HQ.Piles = P

local EV = "HousersQuartermasterPiles"
local TICK_MS, GAP_MS, TIMEOUT_MS = 100, 350, 4000
local WIDE = 1600              -- a row is at most this long (cm)
local AHEAD = 200              -- the first row starts this far in front of you
local AISLE, SPACE = 100, 20   -- between two rows, and between two piles
local TYPES = 80               -- between two types in the same row
local LONG = 3000              -- rows go no farther ahead than this; then a new block of rows starts beside the first
local BESIDE = WIDE + 200      -- from the middle of one block to the middle of the next
local SIDES = { 0, 1, -1, 2, -2, 3, -3 }   -- in front of you, to the right, to the left, and so on
local TALL = 300               -- trees and the like: their crowns may touch, so they need less floor
local TRIES = 60
local PLOT, COLUMNS = 200, 4   -- heaps: every type has this much floor, four beside each other
local HEAP = 250               -- a heap grows no higher than this, then it starts from the floor again
local job, button

local function Say(line) d("|cC5A45A[Quartermaster]|r " .. line) end
local function Pieces(n) return HQ.Plural(n, "furnishing", "furnishings") end

local function Here()
    local house = HQ.Yard.Here()
    return house and not IsHouseListed(house) and house or nil
end

-- ---------------------------------------------------------------- what is to be set out

-- Bound and unbound copies of a piece are one kind here: asked for the one, the game may well set out the other.
local function Base(key) return key and (key:gsub("[bu]$", "")) end

-- one entry per kind in your pack: never locked or stolen pieces, nor what he fetched for a build
local function Carried()
    local kinds, list, pieces = {}, {}, 0
    for _, item in ipairs(HQ.ListPack(false)) do
        local key = Base(HQ.Yard.SlotKey(BAG_BACKPACK, item.slot))
        local kind = kinds[key]
        if not kind then
            local category, sub, _, limit = GetFurnitureDataInfo(GetItemFurnitureDataId(BAG_BACKPACK, item.slot))
            kind = { key = key, name = item.name, count = 0, out = 0, level = 1, limit = limit,
                type = category and GetFurnitureCategoryName(category) or "", sub = sub and GetFurnitureCategoryName(sub) or "" }
            kinds[key] = kind
            list[#list + 1] = kind
        end
        kind.count = kind.count + item.count
        pieces = pieces + item.count
    end
    table.sort(list, function(a, b)
        if a.type ~= b.type then return a.type < b.type end
        if a.sub ~= b.sub then return a.sub < b.sub end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return list, pieces
end

local function Slot(key)
    for _, item in ipairs(HQ.ListPack(false)) do
        if Base(HQ.Yard.SlotKey(BAG_BACKPACK, item.slot)) == key then return item.slot end
    end
end

-- how many of one kind go on top of each other before the pile starts again from the floor
local function High(height)
    if height <= 60 then return 6 elseif height <= 150 then return 3 end
    return 1
end

-- ---------------------------------------------------------------- where it goes
-- The yard: { x, y, z = where you stood, fx, fz = the way ahead (one of four), lanes = { { types, start, depth, used, side } } }

local function Ahead()
    local a = GetPlayerCameraHeading()          -- 0 looks along -z, a quarter turn along -x
    local x, z = -math.sin(a), -math.cos(a)
    if math.abs(x) > math.abs(z) then return x > 0 and 1 or -1, 0 end
    return 0, z > 0 and 1 or -1
end

-- a box in the yard's own measure: along the row, and ahead
local function ToYard(yard, x1, z1, x2, z2)
    local function One(x, z)
        x, z = x - yard.x, z - yard.z
        return -x * yard.fz + z * yard.fx, x * yard.fx + z * yard.fz
    end
    local a, b = One(x1, z1)
    local c, e = One(x2, z2)
    return math.min(a, c), math.min(b, e), math.max(a, c), math.max(b, e)
end
local function ToWorld(yard, along, ahead)
    return yard.x - along * yard.fz + ahead * yard.fx, yard.z + along * yard.fx + ahead * yard.fz
end

-- everything that stands here and reaches into the height he works at
local function Obstacles(yard)
    local list, id = {}, GetNextPlacedHousingFurnitureId(nil)
    while id do
        local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureWorldBounds(id)
        if x1 and y2 > yard.y + 5 and y1 < yard.y + 300 then
            local a, b, c, e = ToYard(yard, x1, z1, x2, z2)
            list[#list + 1] = { a, b, c, e }
        end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return list
end

-- the first free place in a row for something this long and deep; nil if there is none
local function InLane(lane, long, deep)
    local off = (lane.side or 0) * BESIDE - WIDE / 2
    local at = lane.used
    while at == 0 or at + long <= WIDE do
        local a, b = at + off, lane.start
        local hit
        for _, o in ipairs(job.obstacles) do
            if a < o[3] + 10 and a + long > o[1] - 10 and b < o[4] + 10 and b + deep > o[2] - 10 then
                hit = math.max(hit or 0, o[3] + 10 - off + 1)
            end
        end
        if not hit then return at end
        if hit >= WIDE then return nil end
        at = math.max(hit, at + 1)
    end
end

-- a block the gods refuse is left alone, and so is everything beyond it
local function Shut(side)
    for s in pairs(job.shut) do
        if s * side > 0 and math.abs(side) >= math.abs(s) then return true end
    end
end

local function Spot(type, long, deep)
    local lanes = job.yard.lanes
    -- beside its own type, if it fits there
    for _, lane in ipairs(lanes) do
        if lane.types[type] and deep <= lane.depth and not Shut(lane.side or 0) then
            local at = InLane(lane, long, deep)
            if at then return lane, at end
        end
    end
    -- else further along in the last row, as long as it isn't much deeper than what is there
    local last = lanes[#lanes]
    if last and Shut(last.side or 0) then last = nil end
    if last and deep <= last.depth * 1.5 + 40 and (last.start == AHEAD or last.start + deep <= AHEAD + LONG) then
        local used = last.used
        if used > 0 and not last.types[type] then last.used = used + TYPES end
        local at = InLane(last, long, deep)
        if at then return last, at end
        last.used = used
    end
    local function New(side, start)
        local lane = { types = {}, start = start, depth = 0, used = 0, side = side }
        local at = InLane(lane, long, deep)
        if at then
            lanes[#lanes + 1] = lane
            return lane, at
        end
    end
    -- else a new row: behind the last one of a block, or in the next block when this one is long enough
    local ends = {}
    for _, lane in ipairs(lanes) do
        local side = lane.side or 0
        ends[side] = math.max(ends[side] or 0, lane.start + lane.depth + AISLE)
    end
    local from = 1
    if last then for i, side in ipairs(SIDES) do if side == (last.side or 0) then from = i end end end
    for i = from, #SIDES do
        local side = SIDES[i]
        local start = ends[side] or AHEAD
        while not Shut(side) and (start == AHEAD or start + deep <= AHEAD + LONG) do
            local lane, at = New(side, start)
            if lane then return lane, at end
            start = start + 100
        end
    end
    -- no room beside each other: then farther ahead after all
    local start = ends[0] or AHEAD
    for _ = 1, TRIES do
        local lane, at = New(0, start)
        if lane then return lane, at end
        start = start + 100
    end
end

-- Heaps: the plot of a type, and in it four little stacks for low things; tall ones all stand in the middle.
local function Free(along, ahead)
    for _, o in ipairs(job.obstacles) do
        if along < o[3] and along + PLOT > o[1] and ahead < o[4] and ahead + PLOT > o[2] then return false end
    end
    return true
end
local function Plot(type)
    local plots = job.yard.plots
    if plots[type] then return plots[type] end
    local taken = {}
    for _, p in pairs(plots) do taken[p.at] = true end
    for round = 1, 2 do                               -- no free floor anywhere? then never mind what stands there
        for at = 0, COLUMNS * 12 - 1 do
            local along, ahead = (at % COLUMNS - COLUMNS / 2) * PLOT, AHEAD + math.floor(at / COLUMNS) * PLOT
            if not taken[at] and (round == 2 or Free(along, ahead)) then
                plots[type] = { at = at, along = along + PLOT / 2, ahead = ahead + PLOT / 2, stacks = { 0, 0, 0, 0 } }
                return plots[type]
            end
        end
    end
end
-- where in its heap: along, ahead, height above the floor
local function InHeap(kind)
    local plot = Plot(kind.type)
    if not plot then return end
    local tall = kind.first.tall
    if tall > 100 then return plot.along, plot.ahead, 0 end
    kind.first.high = math.max(1, math.min(6, math.floor(150 / math.max(1, tall))))
    local low = 1
    for i = 2, 4 do if plot.stacks[i] < plot.stacks[low] then low = i end end
    local need = tall * math.min(kind.count, kind.first.high)
    if plot.stacks[low] + need > HEAP then plot.stacks[low] = 0 end
    local up = plot.stacks[low]
    plot.stacks[low] = up + need
    return plot.along + (low % 2 == 1 and -35 or 35), plot.ahead + (low <= 2 and -35 or 35), up
end

-- ---------------------------------------------------------------- the work, one piece at a time

local function Finish(why)
    EVENT_MANAGER:UnregisterForUpdate(EV)
    local done = job
    job = nil
    if not done then return end
    if Here() == done.house then HQ.Yard.Count() end          -- fresh notes of what stands here
    HQ.Toons.Note()
    local heaps = 0
    for _ in pairs(done.yard.plots or {}) do heaps = heaps + 1 end
    local far, blocks, seen = 0, 0, {}
    for _, lane in ipairs(done.yard.lanes) do
        local shut = done.shut[lane.side or 0]          -- nothing stands there after all
        if not shut then far = math.max(far, zo_round((lane.start + lane.depth) / 100)) end
        if not shut and not seen[lane.side or 0] then seen[lane.side or 0] = true; blocks = blocks + 1 end
    end
    local line = HQ.Say(why or done.placed == 0 and "pilenone" or done.adding and "pileadded" or heaps > 0 and "pileheaps" or blocks > 1 and "pileblocks" or "piledone", { n = Pieces(done.placed), far = far, blocks = blocks, heaps = HQ.Plural(heaps, "heap", "heaps") })
    local left = done.pieces - done.placed
    if not why and done.placed == 0 and done.full then line = HQ.Say("pilefull", { n = Pieces(left) })
    elseif left > 0 and (done.full or why == "pilestopped") then line = line .. " " .. HQ.Say(done.full and "pilefull" or "pileleft", { n = Pieces(left) })
    elseif left > 0 then
        -- which ones, and what the game had to say about it
        local names, more, reason = {}, 0, nil
        for _, k in ipairs(done.list) do
            if k.count > k.out then
                if #names < 4 then names[#names + 1] = (k.count - k.out) .. " " .. k.name else more = more + 1 end
                reason = reason or k.why
            end
        end
        if #names > 0 then
            line = line .. "\n\n" .. HQ.Say("pilekept", { list = table.concat(names, "; ") .. (more > 0 and " and " .. HQ.Plural(more, "more kind", "more kinds") or "") })
            line = line .. " " .. (reason and HQ.Say("pilewhy", { why = reason }) or HQ.Say("pilenowhy"))
        end
    end
    Say(line)
    HQ.Yard.Show(line, "Very good", HQ.Yard.Hide)
    HQ.Circle.Refresh()
end

local function Progress()
    HQ.Yard.Show(HQ.Say(job.phase == 1 and "pilemeasure" or "pilebusy", { n = job.placed, all = Pieces(job.pieces) }), "Stop", function() Finish("pilestopped") end)
end

local function HasRoom(kind)
    return kind.limit == nil or GetNumHouseFurnishingsPlaced(kind.limit) < GetHouseFurnishingPlacementLimit(job.house, kind.limit)
end

-- The three rounds: 1. one of every kind is set down and measured. 2. each goes to its place. 3. the rest is piled on top.
local function Next() job.index = job.index + 1 end

local function Failed(result)
    local w = job and job.waiting
    if not w or w.measure then return end
    job.waiting = nil
    if result == HOUSING_REQUEST_RESULT_IN_SAFE_ZONE then return Finish("piledoor") end
    -- a first no is often only "not yet": wait a moment and ask again. When the game says it is still busy, be patient.
    local full = result == HOUSING_REQUEST_RESULT_LOW_IMPACT_ITEM_PLACE_LIMIT or result == HOUSING_REQUEST_RESULT_HIGH_IMPACT_ITEM_PLACE_LIMIT
    local busy = result ~= nil and result == HOUSING_REQUEST_RESULT_REQUEST_IN_PROGRESS
    local kind = w.kind
    kind.tries = (kind.tries or 0) + 1
    if not full and w.kind.tries <= (busy and 8 or 2) then
        job.nextAt = GetFrameTimeMilliseconds() + 1200
        return
    end
    -- a block beside the first may reach into a wall or over the edge: then this one goes elsewhere
    if result and not full and not busy and job.phase == 2 and (kind.side or 0) ~= 0 then
        job.shut[kind.side] = true
        kind.spot, kind.side, kind.tries = nil, nil, 0
        return
    end
    if w.key then                                  -- the rest of this kind stays with you
        w.kind.done = true
        local why = result and GetString("SI_HOUSINGREQUESTRESULT", result) or ""
        w.kind.why = why ~= "" and why or nil
    end
    if result == HOUSING_REQUEST_RESULT_LOW_IMPACT_ITEM_PLACE_LIMIT or result == HOUSING_REQUEST_RESULT_HIGH_IMPACT_ITEM_PLACE_LIMIT then
        job.full = true
    else
        job.failed = job.failed + 1
    end
    Next()                     -- a piece that could not be moved stays where it was set down
    if job.failed >= 5 then return Finish("pilestuck") end
end

local function Placed()
    local w = job.waiting
    job.waiting = nil
    job.placed = job.placed + 1
    local kind = w.kind
    kind.out, kind.tries = kind.out + 1, 0
    if job.phase == 1 then
        kind.level = 1
        job.waiting = { measure = true, id = w.id, kind = kind, since = GetFrameTimeMilliseconds() }
    else
        kind.level = kind.level + 1
        if job.phase == 2 then kind.first.id = w.id; Next() end
    end
    Progress()
end

-- Sizes he has seen, so that nothing has to be measured twice: sv.sizes[item id] = { width, height, depth, and where
-- its middle and its foot are, seen from the point it is placed by }. Only from pieces that stand straight.
local function ItemId(key) return tonumber(key) or key end
local function Learn(id, key)
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureWorldBounds(id)
    if not (x1 and x2 > x1) then return end
    local pitch, yaw, roll = HousingEditorGetFurnitureOrientation(id)
    if math.abs(pitch or 0) + math.abs(yaw or 0) + math.abs(roll or 0) > 0.01 then return end
    local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
    HQ.sv.sizes = HQ.sv.sizes or {}
    HQ.sv.sizes[ItemId(key)] = { zo_round(x2 - x1), zo_round(y2 - y1), zo_round(z2 - z1),
        zo_round((x1 + x2) / 2 - x), zo_round(y1 - y), zo_round((z1 + z2) / 2 - z) }
end

-- every loose piece that stands here now; also called before pieces are picked up
function P.Learn()
    for _, p in ipairs(HQ.Yard.Loose()) do
        local key = Base(p.key)
        if not (HQ.sv.sizes and HQ.sv.sizes[ItemId(key)]) then Learn(p.id, key) end
    end
end

-- a kind he has measured before needs no heap: true if he knows it
local function Known(kind)
    local s = HQ.sv.sizes and HQ.sv.sizes[ItemId(kind.key)]
    if not s then return false end
    local along = job.yard.fz ~= 0
    kind.long, kind.deep = along and s[1] or s[3], along and s[3] or s[1]
    if s[2] > TALL then kind.long, kind.deep = kind.long * 0.6, kind.deep * 0.6 end
    kind.midX, kind.foot, kind.midZ = s[4], s[5], s[6]
    kind.first = { tall = s[2], high = High(s[2]) }
    kind.known, kind.level = true, 0
    return true
end

-- its size, once the game knows it; first = the foot of the pile the others go on
local function Measure(kind, id)
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureWorldBounds(id)
    if not (x1 and x2 > x1) then return false end
    local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
    local a, b, c, e = ToYard(job.yard, x1, z1, x2, z2)
    local tall = y2 - y1
    kind.first = { id = id, x = x, y = y, z = z, tall = tall, high = High(tall) }
    kind.long, kind.deep = c - a, e - b
    if tall > TALL then kind.long, kind.deep = kind.long * 0.6, kind.deep * 0.6 end
    kind.midX, kind.midZ, kind.foot = (x1 + x2) / 2 - x, (z1 + z2) / 2 - z, y1 - y
    Learn(id, kind.key)
    return true
end

-- small things nearest, so the types with the least depth come first; within a type the deepest piece leads its row
local function Order()
    local depth = {}
    for _, k in ipairs(job.list) do if k.deep then depth[k.type] = math.max(depth[k.type] or 0, k.deep) end end
    table.sort(job.list, function(a, b)
        local x, y = depth[a.type] or 0, depth[b.type] or 0
        if x ~= y then return x < y end
        if a.type ~= b.type then return a.type < b.type end
        if (a.deep or 0) ~= (b.deep or 0) then return (a.deep or 0) > (b.deep or 0) end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
end

local Place
local function Move(kind)
    local along, ahead, up = nil, nil, 0
    if kind.spot then                                 -- a second try goes to the same spot
        along, ahead, up = kind.spot[1], kind.spot[2], kind.spot[3]
    elseif job.yard.plots then
        along, ahead, up = InHeap(kind)
    else
        local lane, at = Spot(kind.type, kind.long, kind.deep)
        if lane then
            lane.types[kind.type] = true
            lane.used, lane.depth = math.max(lane.used, at + kind.long + SPACE), math.max(lane.depth, kind.deep)
            local left = at + (lane.side or 0) * BESIDE - WIDE / 2
            along, ahead = left + kind.long / 2, lane.start + kind.deep / 2
            kind.side = lane.side
            job.obstacles[#job.obstacles + 1] = { left, lane.start, left + kind.long, lane.start + kind.deep }
        end
    end
    if not along then return Next() end               -- no place found: it stays where it was set down
    kind.spot = { along, ahead, up }
    local cx, cz = ToWorld(job.yard, along, ahead)
    local f = kind.first
    local to = { id = f.id, tall = f.tall, high = f.high, x = zo_round(cx - kind.midX), y = zo_round(job.yard.y + up - kind.foot), z = zo_round(cz - kind.midZ) }
    if kind.known then                                -- straight from your pack to its place
        kind.first = to
        return Place(kind, to.x, to.y, to.z)
    end
    job.waiting = { move = true, id = f.id, kind = kind, to = to, since = GetFrameTimeMilliseconds() }
    job.nextAt = GetFrameTimeMilliseconds() + GAP_MS
    local result = HousingEditorRequestChangePosition(f.id, to.x, to.y, to.z)
    if result ~= nil and result ~= HOUSING_REQUEST_RESULT_SUCCESS then Failed(result) end
end

Place = function(kind, x, y, z)
    local slot = Slot(kind.key)
    if not slot then return Next() end
    if not HasRoom(kind) then job.full = true return Next() end
    local now = GetFrameTimeMilliseconds()
    job.waiting, job.nextAt = { key = kind.key, kind = kind, since = now }, now + GAP_MS
    local result = HousingEditorRequestItemPlacement(BAG_BACKPACK, slot, zo_round(x), zo_round(y), zo_round(z), 0, 0, 0)
    if result ~= nil and result ~= HOUSING_REQUEST_RESULT_SUCCESS then Failed(result) end
end

local function Tick()
    if not job then return EVENT_MANAGER:UnregisterForUpdate(EV) end
    if Here() ~= job.house then return Finish("pilestopped") end
    local now, w = GetFrameTimeMilliseconds(), job.waiting
    if w then
        if w.measure then      -- its size may take a moment to arrive
            if Measure(w.kind, w.id) or now - w.since > TIMEOUT_MS then
                job.waiting = nil
                Next()         -- without a size it stays where it was set down
            end
        elseif w.move then
            local x, _, z = HousingEditorGetFurnitureWorldPosition(w.id)
            if x == w.to.x and z == w.to.z then
                w.kind.first, w.kind.tries = w.to, 0
                job.waiting = nil
                Next()
            elseif now - w.since > TIMEOUT_MS then
                Failed()
            end
        elseif now - w.since > TIMEOUT_MS then
            Failed()
        end
        return
    end
    if now < job.nextAt or GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return end
    local kind = job.list[job.index]
    -- what he knows already is done in one go
    while job.phase == 1 and kind and not job.standing[kind.key] and Known(kind) do
        Next()
        kind = job.list[job.index]
    end
    if not kind then
        if job.phase == 3 then return Finish() end
        if job.phase == 1 then Order() end
        job.phase, job.index = job.phase + 1, 1
        return Progress()
    end
    if job.phase == 1 then
        local there = job.standing[kind.key]           -- some of the same in our rows already: they go together
        if there and Measure(kind, there.id) then
            kind.long, kind.deep, kind.level, kind.joins = nil, nil, there.count, true
            return Next()
        end
        if Known(kind) then return Next() end
        local x, z = ToWorld(job.yard, 0, AHEAD)
        return Place(kind, x, job.yard.y, z)
    elseif job.phase == 2 then
        if kind.first and not kind.joins and kind.deep then return Move(kind) end
        return Next()
    end
    if kind.done or kind.out >= kind.count or not kind.first then return Next() end
    local f = kind.first
    return Place(kind, f.x, f.y + (kind.level % f.high) * f.tall, f.z)
end

local function Begin(fresh, heaps)
    HQ.Yard.Hide()
    local house = Here()
    if not house or job then return end
    if HQ.job or HQ.sort or HQ.Yard.IsBusy() or HQ.Circle.IsBusy() then return HQ.Yard.Show(HQ.Say("yardlater"), "Very good", HQ.Yard.Hide) end
    local list, pieces = Carried()
    if #list == 0 then return end
    HQ.sv.piles = HQ.sv.piles or {}
    local yard = HQ.sv.piles[house]
    if yard and yard.lanes[1] and not yard.lanes[1].types then fresh = true end      -- rows from before 0.26
    fresh = fresh or not yard
    if fresh then
        local _, x, y, z = GetUnitRawWorldPosition("player")
        local fx, fz = Ahead()
        HQ.sv.piles[house] = { x = zo_round(x), y = zo_round(y), z = zo_round(z), fx = fx, fz = fz, lanes = {}, plots = heaps and {} or nil }
    end
    -- rows shrink when pieces are picked up: he looks for gaps from the start of each row again
    for _, lane in ipairs(HQ.sv.piles[house].lanes) do lane.used = 0 end
    local standing = {}
    for _, p in ipairs(fresh and {} or HQ.Yard.Loose()) do        -- new rows start clean, whatever stands elsewhere
        local _, y = HousingEditorGetFurnitureWorldPosition(p.id)
        local key = Base(p.key)
        local s = standing[key]
        if not s then s = { id = p.id, y = y, count = 0 }; standing[key] = s end
        if y and s.y and y < s.y then s.id, s.y = p.id, y end          -- the lowest one is the foot of the pile
        s.count = s.count + 1
    end
    job = { house = house, yard = HQ.sv.piles[house], list = list, pieces = pieces, standing = standing,
        phase = 1, index = 1, placed = 0, failed = 0, nextAt = 0, adding = not fresh, shut = {} }
    job.obstacles = Obstacles(job.yard)
    P.Learn()
    HQ.Circle.Refresh()
    Progress()
    EVENT_MANAGER:RegisterForUpdate(EV, TICK_MS, Tick)
end

function P.Ask(first)           -- first: true when you have heard about the chests already
    local house = Here()
    if not house or HQ.Yard.IsBusy() then return end
    HQ.PickUp.Hide()
    if not HQ.Setup.IsDone() then return HQ.Setup.Ask(function() P.Ask() end) end
    first = first == true          -- a button passes itself along
    local _, pieces = Carried()
    if pieces == 0 then return end
    local function Layout()
        HQ.Yard.Show(HQ.Say("pileask", { n = Pieces(pieces) }), "Rows", function() Begin(true) end, "Heaps", function() Begin(true, true) end, "Not now", HQ.Yard.Hide)
    end
    -- several of a kind belong in a chest, where they share one space: he says so before he covers the floor with them
    local stores = HQ.sv.stores
    if not first and stores and (stores.open or 0) + (stores.swaps or 0) > 0 then
        -- real stacks only: a bound and an unbound copy look alike, but they can't share a space
        local many, names = 0, {}
        for _, item in ipairs(HQ.ListPack(false)) do
            if item.count > 1 then many = many + item.count; names[#names + 1] = item.name .. " (" .. item.count .. ")" end
        end
        if many > 0 then
            local shown = table.concat(names, ", ", 1, math.min(4, #names)) .. (#names > 4 and " and " .. HQ.Plural(#names - 4, "more kind", "more kinds") or "")
            return HQ.Yard.Show(HQ.Say("pilemany", { n = Pieces(many), list = shown }), "Very good", HQ.Yard.Hide, "Set it all out", function() P.Ask(true) end)
        end
    end
    local yard = (HQ.sv.piles or {})[house]
    -- anything of the last time still standing?
    if yard and (#yard.lanes > 0 or yard.plots and next(yard.plots)) and #HQ.Yard.Loose() > 0 then
        HQ.Yard.Show(HQ.Say("pileagain", { n = Pieces(pieces) }), "Add to those", function() Begin(false) end, "Start afresh here", Layout, "Not now", HQ.Yard.Hide)
    else
        Layout()
    end
end

function P.IsBusy() return job ~= nil end
function P.Forget(house) if HQ.sv.piles then HQ.sv.piles[house] = nil end end

-- ---------------------------------------------------------------- a button above his icon

function P.Refresh(visible)
    if not button then return end
    button:SetHidden(not (visible and not HQ.Yard.IsBusy() and Here() and #HQ.ListPack(false) > 0))
end

function P.Start()
    button = CreateControlFromVirtual(EV .. "Button", HQ.Homes.icon, "ZO_DefaultButton")
    P.button = button
    button:SetDimensions(210, 28)
    button:ClearAnchors()
    button:SetAnchor(BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -70)
    button:SetText("Unload my pack")
    button:SetHidden(true)
    button:SetHandler("OnClicked", P.Ask)
    button:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -8)
        SetTooltipText(InformationTooltip, "Sets every furnishing you carry out on the floor here, sorted by type. Stand at the edge of open, level floor and look across it. Locked and stolen pieces, and what he fetched for you, stay in your pack.")
    end)
    button:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_HOUSING_FURNITURE_PLACED, function(_, id, collectible)
        local w = job and job.waiting
        if w and w.key and (collectible == nil or collectible == 0) and Base(HQ.Yard.PieceKey(id)) == w.key then w.id = id; Placed() end
    end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_HOUSING_EDITOR_REQUEST_RESULT, function(_, result)
        if job and result ~= HOUSING_REQUEST_RESULT_SUCCESS then Failed(result) end
    end)
    -- the pack fills and empties while the button is in sight
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function()
        if job or not Here() then return end
        EVENT_MANAGER:RegisterForUpdate(EV .. "Look", 500, function()
            EVENT_MANAGER:UnregisterForUpdate(EV .. "Look")
            HQ.Circle.Refresh()
        end)
    end)
    EVENT_MANAGER:AddFilterForEvent(EV, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
end
