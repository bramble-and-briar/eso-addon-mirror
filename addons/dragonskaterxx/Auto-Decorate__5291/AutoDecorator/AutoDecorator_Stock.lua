-- Auto Decorator: the furniture you own and the furniture that already stands in the room.
-- Everything is read fresh for each decoration, so new furniture is used right away.

local AD = AutoDecorator
local Layout, Catalog, Styles, Split = AD.Layout, AD.Catalog, AD.Styles, AD.Split
local Planner = AD.Planner

local ENOUGH_KNOWN = 4            -- measured models per use that are enough to choose from
local NEW_PER_USE = 1             -- still measure this many new ones each time
local MAX_PROBES = 60             -- models measured in one go
local STRUCTURE_SIZE = 500        -- larger things are part of the building, not furniture
local WALL_REACH = 45             -- furniture this close to a wall belongs to it

-- Only used when you turn magical and creepy things on.
local ODD_THEMES = {
    [FURNITURE_THEME_TYPE_AYLEID] = "ayleid",
    [FURNITURE_THEME_TYPE_CLOCKWORK] = "clockwork",
    [FURNITURE_THEME_TYPE_DAEDRIC] = "daedric",
    [FURNITURE_THEME_TYPE_DWARVEN] = "dwarven",
    [FURNITURE_THEME_TYPE_VAMPIRIC] = "vampiric",
}

-- The groups shown in the window.
AD.GROUPS = {
    { id = "beds", label = "Beds, storage", uses = "bed bedroll cradle wardrobe dresser vanity cupboard sideboard rack winerack trunk "
        .. "strongbox displaycase divider robe" },
    { id = "tables", label = "Tables, desks", uses = "table nightstand endtable teatable gametable kitchentable workbench desk pedestal "
        .. "lectern easel" },
    { id = "seats", label = "Chairs, sofas", uses = "chair armchair stool barstool throne sofa pew bench footstool pillow" },
    { id = "books", label = "Books, shelves", uses = "bookcase shelf book openbook bookpile bookrow paper scroll ink" },
    { id = "kitchen", label = "Kitchen, food", uses = "counter stove fireplace firepit foodrack buffet keg cauldron hearthtool firewood "
        .. "pot kitchentool producebox wallfood setting plate bowl platter cup goblet mug bottle pitcher teapot cutlery meal feast bread "
        .. "dessert meat cheese produce fruitbowl spice" },
    { id = "work", label = "Crafts, shrines", uses = "station workstation dummy altar tub basin press machine coffin torture cage sacred "
        .. "urn remains magic tool material alchemy incense" },
    { id = "lights", label = "Lights", uses = "candle lamp lantern magiclight floorlight brazier sconce chandelier hanglight" },
    { id = "rugs", label = "Rugs", uses = "rug pelt runner" },
    { id = "walls", label = "Pictures", uses = "painting map trophy plaque relief wreath garland notice tapestry banner curtain mirror" },
    { id = "decor", label = "Plants, decor", uses = "plant amphora barrel crate sack basket gift statue bust clock terrarium instrument "
        .. "musicbox standmirror vase jar figurine trinket jewelry toiletry toy game pipe art towel science drop" },
}
local GROUP_OF = {}               -- use -> group id
for _, group in ipairs(AD.GROUPS) do
    for _, use in ipairs(Split(group.uses)) do GROUP_OF[use] = group.id end
end

local unmeasurable = {}           -- furnitureDataId -> true, for this session

-- What was looked up before, by furnitureDataId: the use (false for what can't be used), where
-- things can stand on it as a share of its height, and the flags from the catalog.
local uses, topShares, flags = {}, {}, {}

-- getItemId: returns the item id, only called for what isn't known yet.
local function LookUp(dataId, icon, getItemId, first, second)
    if uses[dataId] == nil then
        local _, subcategoryId = GetFurnitureDataInfo(dataId)
        local use, topShare, itemFlags = Catalog.Find(getItemId(first, second), subcategoryId, icon)
        uses[dataId], topShares[dataId], flags[dataId] = use or false, topShare, itemFlags
    end
    return uses[dataId] or nil
end

local function GetPlacedItemId(furnitureId)
    local itemLink = GetPlacedFurnitureLink(furnitureId, LINK_STYLE_DEFAULT)
    return itemLink and itemLink ~= "" and GetItemLinkItemId(itemLink) or 0
end

local function GetNoItemId()
    return 0
end

-- Completes a model with its size: how it's used and where things can stand on it. Returns its
-- role, nil when it can't be used.
local function DescribeModel(model, size, height, turns)
    local dataId, settings = model.dataId, AD.GetSettings()
    local itemFlags = flags[dataId] or 0
    local width, depth
    turns, width, depth = Planner.GetStance(model.kind, size, turns)
    model.width, model.depth, model.height = width, depth, height
    model.surface = topShares[dataId] and topShares[dataId] * height or nil
    model.isRound = Catalog.IsRound(itemFlags) or nil
    model.isFull = Catalog.IsFull(itemFlags) or nil
    model.hasPillows = Catalog.HasPillows(itemFlags) or nil
    model.lift = settings.lifts[dataId]
    local role = Planner.GetRole(model.kind, width, depth, height, size)
    if role == "bookcase" or role == "tall" or role == "dresser" then
        model.boards, model.innerWidth = AD.Shelves.GetBoards(model.icon, height, settings.boards[dataId])
    end
    return role, turns
end

------------------------------------------------------------------------
-- What you own
------------------------------------------------------------------------

local function GetCachedItems()
    return SHARED_FURNITURE:GetPlaceableFurnitureCache(ZO_PLACEABLE_TYPE_ITEM)
end

-- Slots change while things get placed, so look the item up right before it's used.
function AD.FindItem(dataId)
    for bagId, slots in pairs(GetCachedItems()) do
        for slotIndex, furniture in pairs(slots) do
            if furniture.furnitureDataId == dataId and not furniture:IsStolen()
                and GetItemFurnitureDataId(bagId, slotIndex) == dataId then
                return bagId, slotIndex
            end
        end
    end
end

-- Returns a list of { dataId, collectibleId, kind, theme, limitType, left } for everything the
-- settings allow, the number of pieces per group, which also counts groups that are off, and
-- a table with all uses you own something for.
-- kind is the use from the catalog. Creepy and magical things are in the list even when they
-- are turned off: some room styles are about them.
function AD.GetOwned()
    local settings = AD.GetSettings()
    local models, byId, counts, owned = {}, {}, {}, {}
    for _, group in ipairs(AD.GROUPS) do counts[group.id] = 0 end

    local function AddFurniture(furniture, amount, getItemId, bagId, slotIndex)
        local dataId = furniture.furnitureDataId
        if not dataId or dataId == 0 then return end
        local model = byId[dataId]
        if model == nil then
            local icon = furniture:GetIcon()
            local kind = LookUp(dataId, icon, getItemId, bagId, slotIndex)
            local _, _, theme, limitType = GetFurnitureDataInfo(dataId)
            -- Few people own more than one chandelier, so they are used in any style.
            local oddTheme = kind ~= "chandelier" and ODD_THEMES[theme] or nil
            if not kind or settings.skipped[dataId] then
                byId[dataId] = false
                return
            end
            model = { dataId = dataId, collectibleId = furniture.collectibleId, kind = kind, theme = theme, oddTheme = oddTheme,
                limitType = limitType, icon = icon, left = 0 }
            byId[dataId], owned[kind] = model, true
            if settings.use[GROUP_OF[kind]] ~= false then models[#models + 1] = model end
        end
        if model then
            model.left = model.left + amount
            if (model.oddTheme or Catalog.ODD[model.kind]) and not settings.useOdd then return end
            counts[GROUP_OF[model.kind]] = counts[GROUP_OF[model.kind]] + amount
        end
    end

    for bagId, slots in pairs(GetCachedItems()) do
        for slotIndex, furniture in pairs(slots) do
            if not furniture:IsStolen() then AddFurniture(furniture, furniture:GetStackCount(), GetItemId, bagId, slotIndex) end
        end
    end
    for _, furniture in pairs(SHARED_FURNITURE:GetPlaceableFurnitureCache(ZO_PLACEABLE_TYPE_COLLECTIBLE)) do
        AddFurniture(furniture, 1, GetNoItemId)
    end
    -- The bags come in no fixed order.
    table.sort(models, function(a, b) return a.dataId < b.dataId end)
    return models, counts, owned
end

-- How many pieces of furniture a style could use, by style id. Lamps, dishes and other small
-- things don't count.
function AD.CountForStyles(models)
    local counts, useOdd = {}, AD.GetSettings().useOdd
    for _, style in ipairs(Styles.LIST) do
        local count = 0
        for _, model in ipairs(models) do
            if style.main[model.kind] and Styles.TakesModel(style, model, useOdd) then count = count + model.left end
        end
        counts[style.id] = count
    end
    return counts
end

-- What a style needs and you don't own, most important first. Texts for the player.
-- owned: the uses you own something for, from GetOwned. What stands in your other rooms counts, too.
function AD.GetMissing(style, owned)
    local house, missing = AD.GetHouse(), {}
    for _, batch in ipairs(house and house.batches or {}) do
        for _, piece in ipairs(batch.pieces) do owned[piece.kind or 0] = true end
    end
    for _, need in ipairs(style.needs) do
        local isThere = false
        for _, use in ipairs(need.uses) do isThere = isThere or owned[use] or false end
        if not isThere then missing[#missing + 1] = need.text end
    end
    return missing
end

------------------------------------------------------------------------
-- Sizes. The game only tells them for furniture that stands in a house.
------------------------------------------------------------------------

function AD.GetSize(dataId)
    return AD.GetSettings().sizes[dataId]
end

function AD.SaveSize(dataId, size)
    AD.GetSettings().sizes[dataId] = { unpack(size, 1, 6) }
end

function AD.GiveUpMeasuring(dataId)
    unmeasurable[dataId] = true
end

-- Models to measure before planning: some for every use the room's style has, the important
-- ones first, so that nothing is missing.
function AD.GetUnmeasured(style)
    local known, unknown, order, isListed = {}, {}, {}, {}
    local useOdd = AD.GetSettings().useOdd
    for _, use in ipairs(style.order) do
        order[#order + 1], isListed[use] = use, true
    end
    for _, model in ipairs(AD.GetOwned()) do
        local kind = model.kind
        if Styles.TakesModel(style, model, useOdd) then
            if AD.GetSize(model.dataId) then
                known[kind] = (known[kind] or 0) + 1
            elseif not unmeasurable[model.dataId] then
                unknown[kind] = unknown[kind] or {}
                unknown[kind][#unknown[kind] + 1] = model
                if not isListed[kind] then order[#order + 1], isListed[kind] = kind, true end
            end
        end
    end
    local probes = {}
    for round = 1, ENOUGH_KNOWN do
        for _, use in ipairs(order) do
            local wanted = zo_max(NEW_PER_USE, ENOUGH_KNOWN - (known[use] or 0))
            local list = unknown[use]
            if list and #list > 0 and round <= wanted and #probes < MAX_PROBES then
                -- Any of them, so that over time all get their turn.
                probes[#probes + 1] = table.remove(list, zo_random(1, #list))
            end
        end
    end
    return probes
end

function AD.GetTurns(kind, dataId)
    local settings = AD.GetSettings()
    return (settings.groupTurns[GROUP_OF[kind]] or 0) + (settings.modelTurns[dataId] or 0)
end

-- Lanterns can also hang on a wall, up to this size.
local WALL_LANTERN_WIDTH, WALL_LANTERN_HEIGHT = 70, 120

-- Everything that can be planned with: role -> list of models.
function AD.GetStock()
    local stock = {}
    local function Offer(role, model)
        stock[role] = stock[role] or {}
        stock[role][#stock[role] + 1] = model
    end
    for _, model in ipairs(AD.GetOwned()) do
        local size = AD.GetSize(model.dataId)
        if size then
            local role = DescribeModel(model, size, size[5] - size[2], AD.GetTurns(model.kind, model.dataId))
            if role then Offer(role, model) end
            if model.kind == "lantern" and role and zo_max(model.width, model.depth) <= WALL_LANTERN_WIDTH
                and model.height <= WALL_LANTERN_HEIGHT then
                model.canHang = true
                Offer("sconce", model)
            end
        end
    end
    return stock
end

-- limitType -> how many more pieces the house takes.
function AD.GetLimits(stock)
    local limits = {}
    local houseId = GetCurrentZoneHouseId()
    for _, models in pairs(stock) do
        for _, model in ipairs(models) do
            local limitType = model.limitType
            if limitType and not limits[limitType] then
                limits[limitType] = zo_max(0, GetHouseFurnishingPlacementLimit(houseId, limitType)
                    - GetNumHouseFurnishingsPlaced(limitType))
            end
        end
    end
    return limits
end

------------------------------------------------------------------------
-- What already stands in the room
------------------------------------------------------------------------

local WALL_ROLES = { painting = true, hanging = true, mirror = true, sconce = true, shelf = true }
local TOP_ROLES = { toplight = true, small = true, book = true, dish = true, pillow = true }

local function FindWall(room, piece, reach)
    for index, wall in ipairs(room.walls) do
        local out = (piece.x - wall.x) * wall.nx + (piece.z - wall.z) * wall.nz
        local along = (piece.x - wall.x) * wall.dx + (piece.z - wall.z) * wall.dz
        if piece.ax * wall.nx + piece.az * wall.nz > 0.97 and along > 0 and along < wall.length
            and out - piece.hd < reach and out > -reach then
            piece.wall, piece.s = index, along
            return true
        end
    end
    return false
end

-- Turns a placed furnishing into a piece for the planner, or nil when it isn't in the way.
local function ReadPlaced(room, furnitureId)
    local minX, minY, minZ, maxX, maxY, maxZ = HousingEditorGetFurnitureWorldBounds(furnitureId)
    if not maxX or maxX <= minX then return nil end
    local x, z = (minX + maxX) / 2, (minZ + maxZ) / 2
    local width, depth = maxX - minX, maxZ - minZ
    if width > STRUCTURE_SIZE or depth > STRUCTURE_SIZE then return nil end
    if not Layout.IsInside(room, x, z) and Layout.GetWallGap(room, x, z) > zo_max(width, depth) / 2 + 20 then return nil end
    local floorY = Layout.GetFloor(room, x, z)
    local base, top = minY - floorY, maxY - floorY
    if top < -20 or base > 600 then return nil end

    local _, icon, dataId = GetPlacedHousingFurnitureInfo(furnitureId)
    local piece = {
        isFixed = true, x = x, z = z, ax = 0, az = 1, px = 0, pz = 0, hw = width / 2, hd = depth / 2,
        base = base, top = top, model = { dataId = dataId, width = width, depth = depth, height = top - base, left = 0 },
    }
    local kind = LookUp(dataId, icon, GetPlacedItemId, furnitureId)
    if not kind then return piece end
    local _, _, theme = GetFurnitureDataInfo(dataId)
    -- Tilted pieces, like leaning books, are only things in the way.
    local ax, ay, az, bx, by, bz = Layout.GetSides(HousingEditorGetFurnitureOrientation(furnitureId))
    if zo_abs(ay) > 0.05 or zo_abs(by) > 0.05 or bz * ax - bx * az < 0 then return piece end
    local yaw = math.atan2(bx, bz)

    -- Its own size is known from an earlier decoration, or from its box when it stands square.
    local size = AD.GetSize(dataId)
    if not size then
        if zo_abs(math.sin(2 * yaw)) > 0.05 then return piece end
        if zo_abs(math.sin(yaw)) > 0.7 then width, depth = depth, width end
        size = { -width / 2, 0, -depth / 2, width / 2, top - base, depth / 2 }
    end
    piece.model.kind, piece.model.theme, piece.model.icon = kind, theme, icon
    local role, turns = DescribeModel(piece.model, size, top - base, AD.GetTurns(kind, dataId))
    local facing = yaw - turns * math.pi / 2
    piece.ax, piece.az = math.sin(facing), math.cos(facing)
    piece.hw, piece.hd, piece.role = piece.model.width / 2, piece.model.depth / 2, role
    return piece
end

-- Returns the pieces, each with the list of the layout it belongs to.
function AD.GetFixed(room)
    local fixed, onTop = {}, {}
    -- Pieces that were only put down to be measured are about to go away.
    local probes, parts = {}, {}
    for _, piece in ipairs(AD.GetRoomPieces()) do
        if piece.isProbe then probes[piece.id] = true elseif piece.id then parts[piece.id] = piece.part end
    end
    local furnitureId = GetNextPlacedHousingFurnitureId()
    while furnitureId do
        local id = Id64ToString(furnitureId)
        local piece = not probes[id] and ReadPlaced(room, furnitureId)
        if piece then
            piece.part = parts[id]
            local role = piece.role
            if piece.top <= 6 or role == "rug" and piece.base < 30 then
                piece.list = "flats"
            elseif WALL_ROLES[role] and piece.base > 60 and FindWall(room, piece, WALL_REACH) then
                piece.list = "wallPieces"
            elseif role == "chandelier" or role == "drop" or piece.base > 220 then
                piece.list = "hanging"
            else
                piece.list = "solids"
                if TOP_ROLES[role] and piece.base > 20 then onTop[#onTop + 1] = piece end
                FindWall(room, piece, WALL_REACH)
            end
            fixed[#fixed + 1] = piece
        end
        furnitureId = GetNextPlacedHousingFurnitureId(furnitureId)
    end
    -- Things on tables: find the table under them.
    for _, piece in ipairs(onTop) do
        for _, under in ipairs(fixed) do
            local surface = under.model.surface or under.model.height
            if under.list == "solids" and not TOP_ROLES[under.role] and zo_abs(under.base + surface - piece.base) < 14
                and Layout.GetDistance(piece.x, piece.z, under.x, under.z, under.ax, under.az, under.hd, under.hw) <= 0 then
                piece.list, piece.on, piece.isCloth = "tops", under, piece.model.kind == "runner" or nil
                break
            end
        end
    end
    return fixed
end

------------------------------------------------------------------------
-- Learning where the boards of a bookcase are
------------------------------------------------------------------------

local LARGEST_LEARNED = 80        -- of the things that show a board
local ON_TOP_CM = 6               -- a thing this close above another one stands on it
local SAME_HEIGHT = 14            -- heights closer than this are the same board

-- Does it stand on another thing, instead of on a board?
local function IsOnOther(thing, things)
    for _, other in ipairs(things) do
        if other ~= thing and other.base < thing.base - 2 and zo_abs(other.top - thing.base) < ON_TOP_CM
            and Layout.GetOverlap(thing.x, thing.z, 0, 1, thing.halfZ, thing.halfX, other.x, other.z, 0, 1, other.halfZ, other.halfX) > 1 then
            return true
        end
    end
    return false
end

-- Things you put into a bookcase yourself, or moved there, show how high its boards are.
function AD.LearnBoards()
    if not AD.GetRoomState() then return end
    local ours = {}
    for _, piece in ipairs(AD.GetRoomPieces()) do
        if piece.id and AD.IsInPlace(piece) then ours[piece.id] = true end
    end
    local room = AD.Layout.GetRoom(AD.GetRoom().corners, AD.GetRoom().wallDistance)
    local cases, things = {}, {}
    local furnitureId = GetNextPlacedHousingFurnitureId()
    while furnitureId do
        local minX, minY, minZ, maxX, maxY, maxZ = HousingEditorGetFurnitureWorldBounds(furnitureId)
        local x, z = 0, 0
        if maxX then x, z = (minX + maxX) / 2, (minZ + maxZ) / 2 end
        if maxX and maxX > minX and Layout.IsInside(room, x, z) then
            if zo_max(maxX - minX, maxZ - minZ) <= LARGEST_LEARNED then
                things[#things + 1] = { x = x, z = z, halfX = (maxX - minX) / 2, halfZ = (maxZ - minZ) / 2,
                    base = minY, top = maxY, isOurs = ours[Id64ToString(furnitureId)] }
            else
                local case = ReadPlaced(room, furnitureId)
                if case and (case.role == "bookcase" or case.role == "tall") then
                    case.base, case.top = minY, maxY
                    cases[#cases + 1] = case
                end
            end
        end
        furnitureId = GetNextPlacedHousingFurnitureId(furnitureId)
    end
    local learned = AD.GetSettings().boards
    for _, case in ipairs(cases) do
        for _, thing in ipairs(things) do
            if not thing.isOurs and thing.base > case.base + 10 and thing.base < case.top - 15
                and Layout.GetDistance(thing.x, thing.z, case.x, case.z, case.ax, case.az, case.hd, case.hw) <= 0
                and not IsOnOther(thing, things) then
                -- The lift is added again when the bookcase is filled.
                local height = thing.base - case.base - (case.model.lift or 0)
                local heights = learned[case.model.dataId] or {}
                learned[case.model.dataId] = heights
                for index = #heights, 1, -1 do
                    if zo_abs(heights[index] - height) < SAME_HEIGHT then table.remove(heights, index) end
                end
                heights[#heights + 1] = height
            end
        end
    end
end
