-- Fury's Quality of Life - House editor, how the Helpers tab arranges your assistants and storage: a
-- horseshoe around you, a storage wall or a straight row in front of you.

local QOL = FurysQualityOfLife
local HE = QOL.HE

local HALF_PI = math.pi / 2
local HORSESHOE = math.rad(200)
local NEAREST = 250         -- cm from you to the horseshoe, at least
local LEAST_WIDE = 60       -- cm, for a thin helper in the horseshoe
local ROOM = 60             -- cm between two helpers in the horseshoe
local CLOSE_GAP = 2         -- cm between two chests or coffers
local GAP = 25              -- cm beside anything else

-- The four Storage Chests (60 slots each); the other house banks are coffers. By collectible id.
local CHESTS = { [4674] = true, [4678] = true, [4679] = true, [4680] = true }

-- "assistant", "chest", "coffer", or "other" (the Furniture Vault and the kinds you added)
function HE.HelperSort(id)
    local _, collectible = HE.Ident(id)
    if collectible == 0 then return "other" end
    -- the game files the Furniture Vault under house banks too
    if collectible == GetFurnitureVaultCollectibleId() then return "other" end
    if CHESTS[collectible] then return "chest" end
    local category = GetCollectibleCategoryType(collectible)
    if category == COLLECTIBLE_CATEGORY_TYPE_ASSISTANT then return "assistant" end
    return category == COLLECTIBLE_CATEGORY_TYPE_HOUSE_BANK and "coffer" or "other"
end

-- An assistant's face is on the other side of its spot than a chest's.
local function Facing(item) return item.sort == "assistant" and math.pi or 0 end

local function Items(ids)
    local items = {}
    for i, id in ipairs(ids) do items[i] = { id = id, sort = HE.HelperSort(id), size = HE.Size(id) } end
    return items
end

-- Puts the first half of `outer` (one more when odd) left of `inner` and the rest right of it.
local function Around(inner, outer)
    local half = zo_ceil(#outer / 2)
    local all = {}
    for i = 1, half do all[#all + 1] = outer[i] end
    for _, one in ipairs(inner) do all[#all + 1] = one end
    for i = half + 1, #outer do all[#all + 1] = outer[i] end
    return all
end

local function Joined(...)
    local all = {}
    for _, list in ipairs({ ... }) do
        for _, one in ipairs(list) do all[#all + 1] = one end
    end
    return all
end

local function BySort(places)
    local by = { chest = {}, coffer = {}, other = {} }
    for _, item in ipairs(places) do table.insert(by[item.sort], item) end
    return by
end

local function Horseshoe(people, places)
    local by = BySort(places)
    local list = Around(Joined(people, by.other), Joined(by.chest, by.coffer))
    local total = 0
    for _, item in ipairs(list) do total = total + math.max(item.size.w, LEAST_WIDE) + ROOM end
    local radius = math.max(NEAREST, total / HORSESHOE)
    local alpha = HALF_PI + total / radius / 2
    for _, item in ipairs(list) do
        local step = (math.max(item.size.w, LEAST_WIDE) + ROOM) / radius
        local mid = alpha - step / 2
        alpha = alpha - step
        item.x, item.y, item.z = radius * math.cos(mid), 0, radius * math.sin(mid)
        item.a = mid - HALF_PI + Facing(item)
    end
    return list
end

-- Columns side by side, each a pile of one or two items. Backs in one line, but the assistants stand in
-- line with the front of the deepest item, so none is hidden beside it.
local function SideBySide(columns)
    local list, x, last, deepest = {}, 0, nil, 0
    for _, column in ipairs(columns) do
        for _, item in ipairs(column) do deepest = math.max(deepest, item.size.d) end
    end
    for _, column in ipairs(columns) do
        local wide, y = 0, 0
        for _, item in ipairs(column) do wide = math.max(wide, item.size.w) end
        if last then x = x + (last.close and column.close and CLOSE_GAP or GAP) end
        for _, item in ipairs(column) do
            local half = item.size.d / 2
            item.x, item.y, item.a = x + wide / 2, y, Facing(item)
            item.z = item.sort == "assistant" and half - deepest or -half
            y = y + item.size.h
            list[#list + 1] = item
        end
        x, last = x + wide, column
    end
    return list
end

local function Columns(items, high)
    local columns = {}
    for i, item in ipairs(items) do
        local close = item.sort == "chest" or item.sort == "coffer"
        if (i - 1) % high == 0 then columns[#columns + 1] = { close = close } end
        local column = columns[#columns]
        column[#column + 1] = item
    end
    return columns
end

-- The Furniture Vault and other kinds at the outer end, the assistants next to them, then the chests.
local function Straight(people, places)
    local by = BySort(places)
    return SideBySide(Columns(Joined(by.other, people, by.chest, by.coffer), 1))
end

-- The same, with the chests two high in one block and the coffers two high on both sides of them.
local function Wall(people, places)
    local by = BySort(places)
    local block = Around(Columns(by.chest, 2), Columns(by.coffer, 2))
    return SideBySide(Joined(Columns(Joined(by.other, people), 1), block))
end

-- shape: "wall", "row", or the horseshoe. Every move carries its footprint for the preview.
function HE.HelperMoves(assistants, storage, shape)
    local people, places = Items(assistants), Items(storage)
    local list
    if shape == "wall" then
        list = Wall(people, places)
    elseif shape == "row" then
        list = Straight(people, places)
    else
        list = Horseshoe(people, places)
    end
    local sizes, spots = {}, {}
    for i, item in ipairs(list) do
        sizes[i], spots[i] = item.size, { x = item.x, y = item.y, z = item.z, a = item.a, p = 0 }
    end
    local moves = HE.FrameSpots(sizes, spots, (shape == "wall" or shape == "row") and "front" or "me")
    for i, m in ipairs(moves) do m.id = list[i].id end
    return moves
end
