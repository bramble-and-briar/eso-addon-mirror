-- Auto Decorator: the things that lie and stand on furniture. Plates at the chairs of a dining
-- table, pots on the stove, a chopping board on the kitchen table, pillows on beds and sofas.
-- Pure math, no game calls.

local AD = AutoDecorator
local Layout, Styles, Split, Catalog = AD.Layout, AD.Styles, AD.Split, AD.Catalog
local Planner = AD.Planner

local EDGE = 2                    -- between a thing on a table and the table's edge
local LONG = 95                   -- half the width of a table that counts as a long one
local HIGHEST = 265               -- nothing on a table reaches higher
local SINK = 2                    -- how deep a pillow lies in a mattress
local FLAT_CLOTH = 6              -- higher table cloths hang over the edge
local BESIDE_CUP = 18             -- from the middle of the plate to its right

local abs, sqrt, floor, min, max, huge = math.abs, math.sqrt, math.floor, math.min, math.max, math.huge
local GetOverlap = Layout.GetOverlap
local Pick, NewPiece, Add, GetLeft = Planner.Pick, Planner.NewPiece, Planner.Add, Planner.GetLeft

------------------------------------------------------------------------
-- The arrangements
------------------------------------------------------------------------

local LIGHT = "candle lamp lantern magiclight"

-- Each entry: what (the best first), how far to the side (-1 left end to 1 right end) and to
-- the front (-1 back edge to 1 front edge). Left and right are swapped by chance.
--   chance   how often it's there, always when left out
--   pair     one at each side
--   long     only on long tables, short: only on the others
--   seats    what lies in front of each chair: main, cup next to it, side at its left
--   shelf    takes the style's own things for shelves
local SPECS = {
    meal = {
        seats = { main = "setting meal plate bowl", cup = "goblet cup mug", side = "cutlery", chance = 1 },
        { LIGHT, 0.55, 0, pair = true, long = true }, { LIGHT, 0, 0, short = true },
        { "feast vase fruitbowl platter bread", 0, 0, long = true }, { "bread cheese platter fruitbowl", 0.27, 0.05, long = true, chance = 0.7 },
        { "pitcher bottle teapot", -0.27, 0.05, long = true }, { "bread fruitbowl pitcher bottle vase", 0.4, 0.15, short = true },
        { "vase fruitbowl dessert", 0.85, 0, long = true, chance = 0.4 },
    },
    feast = {
        seats = { main = "meal setting plate bowl", cup = "goblet mug cup", side = "cutlery", chance = 0.9 },
        { LIGHT, 0.6, 0, pair = true, long = true }, { LIGHT, 0, 0, short = true },
        { "feast platter meat", 0, 0, long = true }, { "fruitbowl bread cheese", 0.3, 0 }, { "pitcher bottle", -0.3, 0 },
        { "dessert bread fruitbowl", 0.85, 0, long = true, chance = 0.6 }, { "bottle pitcher", -0.85, 0.1, long = true, chance = 0.5 },
    },
    tavern = {
        seats = { main = "mug goblet cup", side = "meal plate bowl", chance = 0.85, sideChance = 0.4 },
        { "candle lantern lamp", 0, 0 }, { "bottle pitcher", 0.35, 0.1 }, { "game bread cheese meat platter", -0.4, 0.1, chance = 0.6 },
        { "bottle pitcher cheese", 0.7, -0.1, long = true, chance = 0.5 },
    },
    meeting = {
        seats = { main = "paper scroll openbook book", cup = "goblet cup", chance = 0.6 },
        { LIGHT, 0.6, 0, pair = true, long = true }, { "candle lamp", 0.5, 0, short = true },
        { "map paper openbook scroll", 0, 0 }, { "ink", 0.25, 0.2 }, { "pitcher bottle", -0.35, -0.1, chance = 0.7 },
        { "science figurine bookpile", 0.85, 0, long = true, chance = 0.6 },
    },
    study = {
        seats = { main = "openbook book paper", chance = 0.55 },
        { LIGHT, 0.45, 0, pair = true, long = true }, { LIGHT, 0.2, -0.5, short = true },
        { "bookpile bookrow book", -0.7, -0.3 }, { "openbook paper book", -0.05, 0.3 }, { "ink", 0.25, 0.15 },
        { "science figurine", 0.8, -0.25, chance = 0.8 }, { "scroll paper", 0.55, 0.45, chance = 0.6 },
    },
    tea = {
        { "candle lamp vase", -0.25, -0.35 }, { "teapot fruitbowl vase dessert", 0.25, -0.1 }, { "cup goblet", 0.65, 0.55 },
        { "cup goblet", -0.65, -0.6, chance = 0.8 }, { "book openbook game", -0.55, 0.5, chance = 0.6 },
        { "dessert bread bowl", 0.05, 0.6, chance = 0.3 },
    },
    game = {
        { "game toy", 0, 0 }, { "candle lamp lantern", -0.8, -0.7 }, { "mug goblet cup", 0.8, 0.6 }, { "mug goblet cup", -0.8, 0.7, chance = 0.7 },
        { "bottle pitcher bowl", 0.75, -0.7, chance = 0.6 },
    },
    play = {
        { LIGHT, 0.85, -0.7 }, { "toy game", -0.1, 0.1 }, { "toy game figurine", -0.75, -0.3 }, { "book openbook", 0.4, 0.5, chance = 0.7 },
        { "toy musicbox jar", 0.45, -0.4, chance = 0.6 },
    },
    drinks = {
        { "candle lamp lantern", -0.85, -0.5 }, { "bottle pitcher teapot", 0.2, -0.5 }, { "goblet mug cup", 0.55, 0.25 },
        { "goblet mug cup", 0.85, -0.1, chance = 0.7 }, { "bowl bread cheese fruitbowl", -0.25, 0.3, chance = 0.6 },
    },
    nightstand = {
        { "lamp candle lantern", 0.15, -0.7 }, { "book openbook", -0.9, 0.8 },
        { "cup goblet vase jewelry trinket", 0.9, 0.75, chance = 0.7 },
    },
    nook = {
        { "lamp candle lantern", 0.15, -0.7 }, { "book openbook", -0.9, 0.8 }, { "cup goblet teapot pipe", 0.9, 0.7, chance = 0.85 },
    },
    reading = {
        { "lamp candle lantern", 0.15, -0.7 }, { "bookpile book openbook", -0.85, 0.7 }, { "cup scroll paper", 0.9, 0.7, chance = 0.5 },
    },
    side = {
        { "lamp candle lantern", 0.15, -0.6 }, { "book jar trinket figurine", -0.85, 0.7 }, { "vase cup jar", 0.85, 0.6, chance = 0.6 },
    },
    parlor = {
        { "lamp candle lantern", -0.7, -0.4 }, { "vase figurine bust", 0.65, -0.3 }, { "book bowl paper trinket", 0, 0.5, chance = 0.7 },
    },
    desk = {
        { "lamp candle lantern", 0.9, -0.7 }, { "openbook paper book", -0.05, 0.45 }, { "ink", 0.42, 0.05 },
        { "bookpile bookrow book", -0.85, -0.6 }, { "science figurine scroll trinket", 0.2, -0.85, chance = 0.7 },
        { "cup goblet scroll", -0.75, 0.6, chance = 0.35 },
    },
    dresser = {
        { "lamp candle lantern", -0.75, -0.1 }, { "vase figurine clock bust", 0.75, -0.15 }, { "jewelry strongbox trinket book", 0.2, 0.25 },
        { "bookrow book jar", -0.33, 0.1, chance = 0.6 },
    },
    vanity = {
        { "candle lamp", 0.88, -0.5 }, { "toiletry jewelry", -0.45, 0.1 }, { "jewelry toiletry trinket", 0.35, 0.3 },
        { "vase jar", -0.88, -0.5, chance = 0.6 }, { "toiletry bottle", 0, -0.4, chance = 0.4 },
    },
    sideboard = {
        { LIGHT, 0.85, -0.3, pair = true, long = true }, { LIGHT, 0.85, -0.3, short = true }, { "vase fruitbowl figurine", 0, -0.2 },
        { "pitcher bottle teapot", -0.45, -0.1 }, { "plate bowl platter goblet", 0.42, 0.2, chance = 0.7 }, { "goblet cup", -0.65, 0.4, chance = 0.6 },
    },
    buffet = {
        { "candle lamp lantern", 0.93, -0.6, pair = true, long = true }, { LIGHT, 0.93, -0.6, short = true },
        { "feast platter meat", 0, 0 }, { "fruitbowl dessert bread", 0.4, -0.1 }, { "bread cheese dessert", -0.4, 0.05 },
        { "pitcher bottle", 0.66, -0.2 }, { "goblet mug cup", 0.7, 0.75 }, { "goblet mug cup", 0.88, 0.5, long = true },
        { "plate bowl", -0.72, 0.4, chance = 0.7 }, { "vase dessert", -0.72, -0.5, chance = 0.4 },
    },
    kitchen = {
        { "lantern candle lamp", 0.92, -0.8, chance = 0.4 }, { "pot kitchentool bowl", -0.45, -0.35, chance = 0.85 },
        { "produce bread meat cheese producebox fruitbowl", 0.25, 0.2, chance = 0.9 }, { "spice jar bottle", 0.6, -0.75, chance = 0.8 },
        { "jar spice bottle", 0.3, -0.85, chance = 0.6 }, { "bowl mug plate teapot kitchentool", -0.85, 0.45, chance = 0.6 },
    },
    chopping = {
        { "kitchentool", -0.15, 0.35 }, { "produce meat cheese bread", 0.38, 0.35 }, { "pot bowl", -0.75, -0.3 },
        { "producebox fruitbowl produce bread", 0.75, -0.35 }, { "spice jar bottle", 0, -0.7, chance = 0.8 },
        { "candle lantern lamp", -0.35, -0.75, chance = 0.4 }, { "bottle pitcher", 0.35, -0.75, chance = 0.5 },
    },
    stove = {
        { "pot teapot", 0.45, 0 }, { "pot teapot kitchentool", -0.45, 0, chance = 0.6 },
    },
    bar = {
        { "candle lantern lamp", 0.92, -0.2, chance = 0.7 }, { "mug goblet cup", -0.1, 0.55 }, { "mug goblet cup", 0.35, 0.65, chance = 0.7 },
        { "bottle pitcher", -0.55, -0.4 }, { "bread cheese meat platter fruitbowl", 0.5, -0.2, chance = 0.7 },
        { "keg bottle", -0.85, -0.3, chance = 0.4 }, { "bottle pitcher", -0.3, -0.5, chance = 0.5 },
    },
    goods = {
        { "jar vase bottle pot", -0.7, -0.35 }, { "trinket jewelry material figurine", 0, 0.25 }, { "bottle spice pot jar", 0.6, -0.4 },
        { "openbook paper scroll book", 0.45, 0.55, chance = 0.6 }, { "candle lantern lamp", -0.95, 0.3, chance = 0.6 },
        { "strongbox material basket", -0.35, -0.45, chance = 0.5 },
    },
    work = {
        { "lantern candle lamp", 0.9, -0.75 }, { "tool", -0.25, 0.3 }, { "material tool", 0.4, 0.2 }, { "material jar producebox", -0.8, -0.5, chance = 0.8 },
        { "tool material", 0.1, -0.6, chance = 0.6 }, { "paper openbook", -0.75, 0.55, chance = 0.4 },
    },
    store = {
        { "lantern candle lamp", 0.85, -0.5, chance = 0.7 }, { "jar pot bottle", -0.5, -0.25 }, { "sack basket producebox crate", 0.2, 0 },
        { "cheese tool material bottle", -0.85, 0.4, chance = 0.6 },
    },
    invent = {
        { "lamp lantern candle magiclight", 0.9, -0.75 }, { "machine science", -0.35, -0.35 }, { "tool", 0.05, 0.5 }, { "map paper openbook", 0.45, 0.35 },
        { "material tool", -0.8, 0.4 }, { "science jar", 0.55, -0.6, chance = 0.6 },
    },
    alchemy = {
        { "candle lamp lantern magiclight", 0.92, -0.7 }, { "alchemy", 0, -0.35 }, { "openbook book paper scroll", -0.3, 0.5 },
        { "alchemy jar", 0.5, 0.15 }, { "jar bottle spice", -0.8, -0.5 }, { "alchemy terrarium science", 0.3, 0.7, chance = 0.5 },
        { "material incense ink", -0.75, 0.3, chance = 0.5 },
    },
    altar = {
        { "candle", 0.85, -0.2, pair = true }, { "sacred statue incense figurine", 0, -0.25 }, { "bowl goblet incense", 0.4, 0.4, chance = 0.7 },
        { "openbook scroll book", -0.35, 0.45, chance = 0.6 }, { "vase", -0.5, -0.4, chance = 0.4 },
    },
    ritual = {
        { "candle", 0.85, -0.2, pair = true }, { "magiclight candle", 0.2, -0.6, chance = 0.5 }, { "remains sacred urn", 0, -0.2 }, { "bowl goblet alchemy", 0.42, 0.35, chance = 0.7 },
        { "openbook scroll book", -0.4, 0.45, chance = 0.7 }, { "incense urn", -0.5, -0.4, chance = 0.4 },
    },
    music = {
        { LIGHT, 0.85, -0.5 }, { "instrument", -0.3, 0 }, { "paper openbook book", 0.35, 0.35 }, { "vase figurine", -0.88, -0.5, chance = 0.6 },
    },
    display = {
        { "art vase figurine bust", 0, -0.1 }, { "figurine jewelry trinket", 0.65, 0.1 }, { "vase trinket figurine", -0.65, 0.1 },
        { "candle lamp", 0.95, -0.8, chance = 0.6 },
    },
    bath = {
        { "candle lamp", 0.85, -0.6 }, { "towel", -0.45, 0.1 }, { "toiletry", 0.35, 0.3 }, { "vase bottle jar", -0.92, -0.6, chance = 0.5 },
        { "toiletry", 0.1, -0.5, chance = 0.5 },
    },
    garden = {
        { "vase plant", 0, -0.25 }, { "teapot pitcher fruitbowl", 0.38, 0.1 }, { "cup goblet", 0.75, 0.5 }, { "cup goblet", -0.7, 0.4, chance = 0.7 },
        { "candle lantern", -0.4, -0.45, chance = 0.7 },
    },
    trunk = {
        { "candle lantern", -0.55, 0, chance = 0.4 }, { "book bookpile basket trinket towel", 0.35, 0, chance = 0.45 },
    },
    crate = {
        { "producebox sack basket bottle jar lantern", 0, 0, chance = 0.6 },
    },
    barrel = {
        { "lantern candle mug bottle", 0, 0, chance = 0.55 }, { "mug bottle", 0.7, 0.5, chance = 0.3 },
    },
    pedestal = { { "bust vase art urn figurine sacred trinket", 0, 0 } },
    mantel = {
        { "candle", 0.85, 0, pair = true }, { "clock vase figurine art", 0, 0 }, { "vase trinket figurine", 0.42, 0, chance = 0.6 },
    },
    shelf = {
        { nil, -0.75, 0, shelf = true }, { nil, -0.2, 0, shelf = true, chance = 0.8 }, { nil, 0.3, 0, shelf = true, chance = 0.7 },
        { nil, 0.8, 0, shelf = true },
    },
}

-- kind of surface -> its usual arrangement
local USUAL = {
    table = "meal", low = "tea", gametable = "game", kitchentable = "kitchen", workbench = "work", desk = "desk", nightstand = "nightstand",
    nook = "nook", sidetable = "side", dresser = "dresser", sideboard = "sideboard", cupboard = "dresser", vanity = "vanity",
    counter = "kitchen", island = "chopping", stove = "stove", bar = "bar", buffet = "buffet", altar = "altar", trunk = "trunk",
    crate = "crate", barrel = "barrel", pedestal = "pedestal", mantel = "mantel", shelf = "shelf", towels = "bath", coffin = "ritual",
}
-- kind of surface -> the uses or groups a style has it from, when that isn't its own name
local COMES_FROM = {
    low = "sitting", nightstand = "bed", nook = "nook", sidetable = "endtable", island = "island", bar = "bar", buffet = "isBuffet",
    mantel = "fireplace", towels = "bath",
}

-- Tells the styles which small things they can use.
do
    local topUses = {}
    for name, spec in pairs(SPECS) do
        local list, known = {}, {}
        local function Take(uses)
            for _, use in ipairs(uses or {}) do
                if not known[use] then
                    known[use] = true
                    list[#list + 1] = use
                end
            end
        end
        local seats = spec.seats
        if seats then
            for _, key in ipairs({ "main", "cup", "side" }) do
                seats[key] = seats[key] and Split(seats[key]) or nil
                Take(seats[key])
            end
        end
        for _, entry in ipairs(spec) do
            if entry[1] then
                entry.uses = Split(entry[1])
                Take(entry.uses)
            end
        end
        topUses[name] = list
    end
    Styles.Prepare(topUses, USUAL, COMES_FROM)
end

------------------------------------------------------------------------
-- Putting one thing on a surface
------------------------------------------------------------------------

-- Would a piece touch one of the others? except: the table or shelf it stands on. Chairs don't
-- count: pushed under a table, only their seats are in there.
local function HitsOther(list, piece, bottom, top, except)
    local x, z, ax, az, hd, hw = piece.x, piece.z, piece.ax, piece.az, piece.hd, piece.hw
    for i = 1, #list do
        local other = list[i]
        if other ~= except and other.role ~= "chair" and bottom < other.top and top > other.base
            and GetOverlap(x, z, ax, az, hd, hw,
                other.x, other.z, other.ax, other.az, other.hd, other.hw) > 0 then
            return true
        end
    end
    return false
end
Planner.HitsOther = HitsOther

-- How high above the floor things stand on it.
local function GetSurfaceHeight(surface)
    return surface.base + surface.model.surface + (surface.model.lift or 0)
end

-- Puts a piece at a place on a surface: side is from its middle to the right, out to the front.
local function PutAt(layout, surface, piece, side, out, angle, height)
    local cos, sin = math.cos(angle), math.sin(angle)
    piece.ax, piece.az = surface.ax * cos + surface.az * sin, surface.az * cos - surface.ax * sin
    piece.x = surface.x + surface.ax * out + surface.az * side
    piece.z = surface.z + surface.az * out - surface.ax * side
    piece.px, piece.pz, piece.on = surface.px, surface.pz, surface
    piece.base = GetSurfaceHeight(surface) - (piece.sink or 0)
    piece.top = piece.base + (height or piece.model.height)
    local tops = layout.tops
    for i = 1, #tops do
        local other = tops[i]
        -- Others may stand on a table cloth.
        if other.on == surface and not other.isCloth and GetOverlap(piece.x, piece.z, piece.ax, piece.az, piece.hd + 1, piece.hw + 1,
            other.x, other.z, other.ax, other.az, other.hd, other.hw) > 0 then
            return false
        end
    end
    if HitsOther(layout.wallPieces, piece, piece.base, piece.top, surface)
        or HitsOther(layout.solids, piece, piece.base, piece.top, surface)
        or HitsOther(layout.hanging, piece, piece.base, piece.top) then return false end
    Add(layout, piece, "tops")
    return true
end

-- Is there more furniture above the place where things stand, like in a hutch?
local function IsBacked(surface)
    return surface.model.surface < 0.88 * surface.model.height
end

-- u from -1 (left edge) to 1 (right edge), v from -1 (back) to 1 (front).
local function PutOnTop(layout, surface, piece, u, v, angle)
    local cos, sin = abs(math.cos(angle)), abs(math.sin(angle))
    local reachOut, reachSide = piece.hd * cos + piece.hw * sin, piece.hw * cos + piece.hd * sin
    local roomOut, roomSide = surface.hd - reachOut - EDGE, surface.hw - reachSide - EDGE
    if roomOut < 0 or roomSide < 0 then return false end
    local out, side = v * roomOut, u * roomSide
    if IsBacked(surface) and surface.role ~= "shelf" then
        -- Only the front half is free.
        if reachOut * 2 > surface.hd * 0.95 then return false end
        out = max(reachOut + (0.4 + 0.4 * v) * max(0, surface.hd - 2 * reachOut - EDGE), 0)
    elseif surface.model.isRound or abs(surface.hw - surface.hd) < 0.12 * surface.hw then
        -- It may be round, so keep out of the corners.
        for _ = 1, 10 do
            local farOut, farSide = (abs(out) + reachOut * 0.7) / surface.hd, (abs(side) + reachSide * 0.7) / surface.hw
            if farOut * farOut + farSide * farSide <= 1 then break end
            out, side = out * 0.85, side * 0.85
        end
    end
    return PutAt(layout, surface, piece, side, out, angle)
end

local TOP_ROLES = { toplight = true, small = true, book = true, dish = true }

local function RateTop(model, surface)
    if not TOP_ROLES[model.role] then return nil end
    -- One thing shouldn't fill the whole table.
    if model.width > surface.hw * 1.8 or model.depth > surface.hd * 1.8 then return nil end
    local share = model.width * model.depth / (surface.hw * surface.hd * 4)
    if share > (surface.model.kind == "pedestal" and 0.8 or 0.6) or GetSurfaceHeight(surface) + model.height > HIGHEST then return nil end
    -- Small and low things look best, the others are for when there's nothing else.
    return -2 * max(0, share - 0.1) - max(0, model.height - 60) / 40
end

local ASKEW = { book = 0.7, openbook = 0.4, paper = 0.8, scroll = 0.9, bookpile = 0.6, toy = 0.8, cutlery = 0.1, setting = 0, meal = 0, runner = 0 }

-- Tries the wished uses in order. Books and papers lie a little askew, like someone just used
-- them.
local function PutOne(ctx, layout, surface, uses, u, v)
    for i = ctx.random() < 0.2 and #uses > 1 and 2 or 1, #uses do
        local model = Pick(ctx, layout, ctx.uses[uses[i]], RateTop, surface)
        if model then
            local angle = (ctx.random() - 0.5) * (ASKEW[model.kind] or 0.15)
            local piece = NewPiece(model, model.role)
            -- On small tables, things have to move further apart.
            if PutOnTop(layout, surface, piece, u, v, angle) or PutOnTop(layout, surface, piece, max(-1, min(1, u * 1.7)), max(-1, min(1, v * 1.7)), angle)
                or PutOnTop(layout, surface, piece, 0, v < 0 and -1 or 1, angle) then return true end
        end
    end
    return false
end

------------------------------------------------------------------------
-- Place settings
------------------------------------------------------------------------

-- What's the same at every place of a table, as long as there's enough of it.
local function PickForSeats(ctx, layout, surface, uses, places, widest)
    if not uses then return nil end
    return Planner.PickUse(ctx, layout, uses, function(model)
        if not TOP_ROLES[model.role] or max(model.width, model.depth) > widest then return nil end
        return RateTop(model, surface) and min(model.left, places) * 0.8 or nil
    end, nil, true)
end

local places = {}                 -- reused, flat: side, out, and the direction from there to the seat

local function AddPlace(surface, count, side, out)
    local reachSide, reachOut = side / surface.hw, out / surface.hd
    if abs(reachOut) >= abs(reachSide) then
        places[count + 1], places[count + 2], places[count + 3], places[count + 4] = side, 0, 0, out > 0 and 1 or -1
    else
        places[count + 1], places[count + 2], places[count + 3], places[count + 4] = 0, out, side > 0 and 1 or -1, 0
    end
    return count + 4
end

local BENCH_PLACE = 85

-- One place per chair, several for a bench. Returns the length of the list.
local function CollectPlaces(layout, surface)
    local count = 0
    for _, chair in ipairs(layout.solids) do
        if (chair.role == "chair" or chair.role == "sofa") and chair.group == surface.group and not chair.isNook then
            local dx, dz = chair.x - surface.x, chair.z - surface.z
            local out, side = dx * surface.ax + dz * surface.az, dx * surface.az - dz * surface.ax
            -- Tables in one line share a group: only the chairs at this one.
            if chair.isAround then
                -- Its place starts at the rim, wherever it looks at the table.
                local toSide = chair.az * surface.ax - chair.ax * surface.az
                local toOut = -chair.ax * surface.ax - chair.az * surface.az
                local reach = chair.hd + 5 + (toOut ~= 0 and surface.hd or surface.hw)
                places[count + 1], places[count + 2], places[count + 3], places[count + 4] = side - toSide * reach, out - toOut * reach, toSide, toOut
                count = count + 4
            elseif abs(side) < surface.hw + chair.hd + 30 and abs(out) < surface.hd + chair.hd + 30 then
                local seats = chair.hw * 2 >= 130 and floor(chair.hw * 2 / BENCH_PLACE) or 1
                for i = 1, seats do
                    count = AddPlace(surface, count, side + (i - (seats + 1) / 2) * chair.hw * 2 / seats, out)
                end
            end
        end
    end
    return count
end

-- Does the whole piece lie on an oval table?
local function IsOnRound(surface, side, out, piece, angle)
    local cos, sin = math.cos(angle), math.sin(angle)
    for i = -1, 1, 2 do
        for k = -1, 1, 2 do
            local x = (side + sin * piece.hd * i + cos * piece.hw * k) / surface.hw
            local z = (out + cos * piece.hd * i - sin * piece.hw * k) / surface.hd
            if x * x + z * z > 0.98 then return false end
        end
    end
    return true
end

-- Lays the table: the plate in front of the chair, the cup behind it to the right, the cutlery
-- at its side.
local function LaySeats(ctx, layout, surface, spec, parts)
    local count = CollectPlaces(layout, surface)
    if count == 0 then return end
    local seats = spec.seats
    local amount = count / 4
    local widest = min(60, surface.hd * 0.95)
    local main = PickForSeats(ctx, layout, surface, seats.main, amount, widest)
    local cup = parts > 1 and PickForSeats(ctx, layout, surface, seats.cup, amount, 26) or nil
    local extra = parts > 2 and PickForSeats(ctx, layout, surface, seats.side, amount, 40) or nil
    for i = 1, count, 4 do
        if ctx.random() < seats.chance then
            local side, out, toSide, toOut = places[i], places[i + 1], places[i + 2], places[i + 3]
            local reach = toOut ~= 0 and surface.hd or surface.hw
            -- Things at a place look at whoever sits there.
            local angle = math.atan2(toSide, toOut)
            local rightSide, rightOut = toOut, -toSide
            local function Lay(model, in_, across)
                if not model or GetLeft(ctx, layout, model) < 1 then return end
                local piece = NewPiece(model, model.role)
                local depth = in_ + max(piece.hd, (piece.hd + piece.hw * (ASKEW[model.kind] or 0) / 2))
                if reach < depth + 1 then return end
                local x, z = side + toSide * (reach - depth) + rightSide * across, out + toOut * (reach - depth) + rightOut * across
                if surface.isAround then
                    return IsOnRound(surface, x, z, piece, angle) and PutAt(layout, surface, piece, x, z, angle)
                end
                -- Askew, it takes a little more space.
                local askew = (ctx.random() - 0.5) * (ASKEW[model.kind] or 0.15)
                local halfWidth = piece.hw * math.cos(askew) + piece.hd * abs(math.sin(askew)) + 1
                if abs(x) + halfWidth > surface.hw and toOut ~= 0 or abs(z) + halfWidth > surface.hd and toSide ~= 0 then return end
                if surface.model.isRound and sqrt(x * x + z * z) + piece.hd > surface.hw - 2 then
                    -- The rim is further in.
                    local pull = (surface.hw - 3 - piece.hd) / max(1, sqrt(x * x + z * z))
                    x, z = x * pull, z * pull
                end
                return PutAt(layout, surface, piece, x, z, angle + askew)
            end
            if main and GetLeft(ctx, layout, main) < 1 then main = PickForSeats(ctx, layout, surface, seats.main, amount, widest) end
            Lay(main, 5, 0)
            local plate = main and max(main.width / 2, 8) or 8
            if cup and GetLeft(ctx, layout, cup) < 1 then cup = PickForSeats(ctx, layout, surface, seats.cup, amount, 26) end
            if cup then Lay(cup, main and min(main.depth * 0.8, 24) + 5 or 8, max(BESIDE_CUP, plate * 0.7)) end
            if extra and (not seats.sideChance or ctx.random() < seats.sideChance) then
                Lay(extra, 6, -(plate + extra.width / 2 + 2))
            end
        end
    end
end

------------------------------------------------------------------------
-- All surfaces of a room
------------------------------------------------------------------------

local LIGHT_FIRST = { nightstand = 5, nook = 4.2, desk = 4, table = 3.5, altar = 3.5, low = 3, bar = 3, buffet = 3, island = 2, dresser = 2.5,
    vanity = 2.5, sideboard = 2.5, sidetable = 2.2, counter = 1.5, shelf = 0, crate = 0.2, barrel = 0.3, trunk = 0.3 }

local function IsNearNook(layout, surface)
    for _, piece in ipairs(layout.solids) do
        if piece.isNook and piece.group == surface.group then return true end
    end
    return false
end

-- What a piece is for the things on it. nil: nothing goes there.
local function GetSurfaceKind(layout, piece)
    local model, role = piece.model, piece.role
    if not role or not model.surface or role == "bed" or role == "sofa" or role == "chair" or role == "footstool" or TOP_ROLES[role] then return nil end
    local height = GetSurfaceHeight(piece)
    if height < 20 or height > 190 and role ~= "shelf" and role ~= "hearth" then return nil end
    if piece.isNightstand then return "nightstand" end
    if piece.isForTowels then return "towels" end
    if piece.isIsland then return "island" end
    if piece.isBar then return "bar" end
    if piece.isBuffet then return "buffet" end
    if piece.isLow then return model.kind == "gametable" and "gametable" or "low" end
    if role == "hearth" then return "mantel" end
    if role == "shelf" then return "shelf" end
    if model.kind == "endtable" or model.kind == "nightstand" or model.kind == "stool" or role == "sidetable" and model.kind == "table" then
        return IsNearNook(layout, piece) and "nook" or "sidetable"
    end
    if model.kind == "teatable" then return "low" end
    if model.kind == "wardrobe" or model.kind == "rack" or model.kind == "winerack" or model.kind == "bookcase" then return "dresser" end
    return USUAL[model.kind] and model.kind or nil
end

local function GetSpec(ctx, kind, piece)
    local style = ctx.style
    local name = style.tops[kind]
    -- The table in the middle of a workshop is for work.
    if kind == "island" then name = style.given[piece.model.kind] or name end
    if kind == "bar" then name = style.given.counter or name end
    if kind == "nook" or kind == "low" then name = style.given[kind] or (style.isMixed and USUAL[kind]) or style.given.sidetable or USUAL[kind] end
    return SPECS[name or USUAL[kind]]
end

local function CanPut(entry, surface)
    if entry.long and surface.hw < LONG or entry.short and surface.hw >= LONG then return false end
    return true
end

-- Small tables don't take more than a few things.
local function GetMost(surface)
    local area = surface.hw * surface.hd * 4
    return area < 3000 and 2 or area < 7000 and 4 or 12
end

local function PutEntry(ctx, layout, surface, entry, uses)
    local u, v = (entry[2] or 0) * surface.mirror, entry[3] or 0
    if not entry.pair then return PutOne(ctx, layout, surface, uses, u, v) and 1 or 0 end
    -- Two of the same.
    local model = Planner.PickUse(ctx, layout, uses, function(model)
        local rate = GetLeft(ctx, layout, model) >= 2 and RateTop(model, surface)
        return rate or nil
    end)
    if not model then return PutOne(ctx, layout, surface, uses, u, v) and 1 or 0 end
    local count = 0
    for side = -1, 1, 2 do
        if PutOnTop(layout, surface, NewPiece(model, model.role), side * u, v, 0) then count = count + 1 end
    end
    return count
end

local surfaces = {}               -- reused

local function IsMoreUrgent(a, b)
    return a.priority > b.priority
end

local function CollectSurfaces(ctx, layout)
    for i = #surfaces, 1, -1 do surfaces[i] = nil end
    for _, list in ipairs({ layout.solids, layout.wallPieces }) do
        for _, piece in ipairs(list) do
            local kind = GetSurfaceKind(layout, piece)
            local spec = kind and not piece.model.isFull and GetSpec(ctx, kind, piece)
            if spec then
                piece.spec, piece.surfaceKind = spec, kind
                piece.priority = (LIGHT_FIRST[kind] or 1) + ctx.random()
                piece.mirror = ctx.random() < 0.5 and 1 or -1
                piece.carries, piece.things = 0, nil
                surfaces[#surfaces + 1] = piece
            end
        end
    end
    table.sort(surfaces, IsMoreUrgent)
end

local function IsLight(entry)
    return entry.uses ~= nil and Catalog.FAMILY[entry.uses[1]] == "light" and not entry.shelf
end

-- A narrow cloth along the middle of the table, under everything else.
local function LayCloth(ctx, layout, surface)
    for _, piece in ipairs(layout.tops) do
        if piece.on == surface and piece.isCloth then return end
    end
    local model = Pick(ctx, layout, ctx.uses.runner, function(model)
        local long, short = max(model.width, model.depth), min(model.width, model.depth)
        if model.height > FLAT_CLOTH or long > surface.hw * 2 - 4 or short > surface.hd * 2 - 4 or long < surface.hw * 0.7 then return nil end
        return long / surface.hw
    end)
    if not model then return end
    local cloth = NewPiece(model, "small")
    cloth.isCloth = true
    local isTurned = model.width < model.depth
    if isTurned then cloth.hw, cloth.hd = cloth.hd, cloth.hw end
    if PutAt(layout, surface, cloth, 0, 0, 0) and isTurned then
        cloth.hw, cloth.hd = cloth.hd, cloth.hw
        cloth.ax, cloth.az = surface.az, -surface.ax
    end
end

local MAGIC_LIGHTS = { "magiclight" }
local CLOTHED = { table = true, sideboard = true, altar = true, buffet = true }

-- First a light for every surface, the most important ones first.
local function PutLights(ctx, layout)
    CollectSurfaces(ctx, layout)
    for _, surface in ipairs(surfaces) do
        if CLOTHED[surface.surfaceKind] and ctx.uses.runner and not surface.model.isRound then LayCloth(ctx, layout, surface) end
        for _, entry in ipairs(surface.spec) do
            if IsLight(entry) and CanPut(entry, surface) and ctx.random() < (entry.chance or 1) then
                -- Now and then a magical one, when you turned them on.
                if ctx.uses.magiclight and not entry.pair and ctx.random() < 0.3 then
                    surface.carries = surface.carries + (PutOne(ctx, layout, surface, MAGIC_LIGHTS, entry[2] * surface.mirror, entry[3]) and 1 or 0)
                end
                surface.carries = surface.carries + PutEntry(ctx, layout, surface, entry, entry.uses)
            end
        end
    end
end

-- For a table that got nothing but a light, because you own nothing of what belongs there.
local LEFTOVERS = Split("vase book bookpile figurine trinket jar bowl goblet cup mug bottle fruitbowl game toy art clock")
local NO_LEFTOVERS = { stove = true, crate = true, barrel = true, pedestal = true, altar = true, trunk = true, counter = true, shelf = true }

-- How much every place at the tables gets: 1 a plate, 2 a cup too, 3 all. In a room that starts
-- simple, tables stay free until there's enough for all places.
local function CountSeatParts(ctx, layout)
    if not ctx.most then return 3 end
    local seats, dishes = 0, 0
    for _, surface in ipairs(surfaces) do
        if surface.spec.seats then seats = seats + CollectPlaces(layout, surface) / 4 end
    end
    for _, piece in ipairs(layout.tops) do
        if piece.isFixed and piece.role == "dish" and piece.on and piece.on.spec and piece.on.spec.seats then dishes = dishes + 1 end
    end
    return seats > 0 and min(3, floor(((layout.allowed - layout.total) * 0.8 + dishes) / seats + 0.1)) or 0
end

-- Then the plates and cups, then all the rest, never in a straight line.
local function PutThings(ctx, layout)
    local parts = CountSeatParts(ctx, layout)
    for _, surface in ipairs(surfaces) do
        if surface.spec.seats and parts > 0 then LaySeats(ctx, layout, surface, surface.spec, parts) end
    end
    for _, surface in ipairs(surfaces) do
        local most = GetMost(surface)
        for _, entry in ipairs(surface.spec) do
            if surface.carries < most and not IsLight(entry) and CanPut(entry, surface) and ctx.random() < (entry.chance or 1) then
                local isDone
                if entry.shelf then
                    -- Something else for every place.
                    local uses = ctx.style.shelfUses
                    local first = floor(ctx.random() * #uses)
                    for i = 0, #uses - 1 do
                        ctx.oneUse[1] = uses[(first + i) % #uses + 1]
                        isDone = PutOne(ctx, layout, surface, ctx.oneUse, entry[2] * surface.mirror, 0)
                        if isDone then break end
                    end
                else
                    isDone = PutEntry(ctx, layout, surface, entry, entry.uses) > 0
                end
                if isDone then
                    surface.carries = surface.carries + 1
                    surface.things = (surface.things or 0) + 1
                end
            end
        end
        if not surface.things and not NO_LEFTOVERS[surface.surfaceKind] and not surface.spec.seats then
            PutOne(ctx, layout, surface, LEFTOVERS, -0.75 * surface.mirror, 0.5)
        end
    end
end

------------------------------------------------------------------------
-- Pillows
------------------------------------------------------------------------

local LEANING = 1.0               -- how far a pillow leans back, about 57 degrees
local SEAT_BACK = -0.45           -- where the backrest ends, in half depths from the middle

-- Puts a pillow on a bed or a seat, leaning against what's behind it. Rolls and thick pillows
-- just lie there. back: where it touches, from the middle of the bed or seat.
local function PutPillow(ctx, layout, surface, model, side, back, isFlat)
    local pillow = NewPiece(model, "pillow")
    local height = model.height
    pillow.sink = SINK
    if not isFlat and model.height < 0.6 * model.depth then
        local sin, cos = math.sin(LEANING), math.cos(LEANING)
        pillow.tilt = LEANING
        pillow.hd, height = (model.depth * cos + model.height * sin) / 2, model.depth * sin + model.height * cos
    end
    if abs(side) + pillow.hw > surface.hw + 2 or back + pillow.hd * 2 > surface.hd then return false end
    return PutAt(layout, surface, pillow, side, back + pillow.hd, (ctx.random() - 0.5) * 0.25, height)
end

local function RatePillow(model, widest)
    return model.width <= widest and model.depth <= 90 and min(model.left, 2) * 0.6 or nil
end

local function PutPillows(ctx, layout)
    local pillows = ctx.uses.pillow
    if not pillows then return end
    for _, piece in ipairs(layout.solids) do
        local role, model = piece.role, piece.model
        if model.surface and not piece.isFixed then
            if role == "bed" then
                local first = Pick(ctx, layout, pillows, RatePillow, piece.hw * 1.2, true)
                if first then
                    local side = piece.hw * 2 >= first.width * 2 + 20 and piece.hw * 0.42 or 0
                    -- Most beds have pillows of their own: more go in front of those.
                    local back = -piece.hd + (model.hasPillows and 62 or 18)
                    if not model.hasPillows or ctx.random() < 0.65 then
                        PutPillow(ctx, layout, piece, first, side, back)
                        if side > 0 then
                            local second = GetLeft(ctx, layout, first) > 0 and first or Pick(ctx, layout, pillows, RatePillow, piece.hw * 1.2)
                            if second then PutPillow(ctx, layout, piece, second, -side, back) end
                        end
                    end
                end
            elseif role == "sofa" and model.kind ~= "bench" or role == "chair" and model.kind == "armchair" and ctx.random() < 0.4 then
                local hasBack = model.surface < 0.85 * model.height
                local first = Pick(ctx, layout, pillows, RatePillow, piece.hw * (role == "sofa" and 0.8 or 1.7), true)
                if first then
                    local side = role == "sofa" and piece.hw - first.width / 2 - max(12, piece.hw * 0.12) or 0
                    local back = hasBack and SEAT_BACK * piece.hd or -first.depth / 2
                    local direction = ctx.random() < 0.5 and 1 or -1
                    PutPillow(ctx, layout, piece, first, side * direction, back, not hasBack)
                    if side > 30 and ctx.random() < 0.7 then
                        local second = GetLeft(ctx, layout, first) > 0 and first or Pick(ctx, layout, pillows, RatePillow, piece.hw * 0.8)
                        if second then PutPillow(ctx, layout, piece, second, -side * direction, back, not hasBack) end
                    end
                end
            end
        end
    end
end

Planner.TOP_DRESSING = { PutLights, PutThings, PutPillows }
Planner.TOP_ROLES = TOP_ROLES
