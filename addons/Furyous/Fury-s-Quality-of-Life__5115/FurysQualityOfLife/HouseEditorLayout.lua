-- Fury's Quality of Life - House editor, Layout tab: lay the group, or items straight from your bags,
-- out in a pattern, with a preview. The math of the patterns is in HouseEditor.lua.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local S = QOL.SV
local Btn, Choice, Label, Num, Row, YesNo = U.Btn, U.Choice, U.Label, U.Num, U.Row, U.YesNo
local Done, Start, Status = U.Done, U.Start, U.Status

local NAME = U.NAME
local PER_LINE, PATTERN_W, PATTERN_H = 5, 136, 34      -- the pattern buttons
local OPTIONS_TOP, LINE_H = 112, 36
local COL, BOX = 350, 150       -- an option column's width, and where its box starts
local MOST_KINDS = 40           -- furnishings in the drop-down
local FIRST_COUNT = 10
local IN_FRONT = 200            -- cm

-- Layout tab
local PATTERN_NAMES = {
    floor = SI_FURYSQUALITYOFLIFE_HE_P_FLOOR, wall = SI_FURYSQUALITYOFLIFE_HE_P_WALL, room = SI_FURYSQUALITYOFLIFE_HE_P_ROOM,
    row = SI_FURYSQUALITYOFLIFE_HE_P_ROW, stairs = SI_FURYSQUALITYOFLIFE_HE_P_STAIRS, circle = SI_FURYSQUALITYOFLIFE_HE_P_CIRCLE,
    spiral = SI_FURYSQUALITYOFLIFE_HE_P_SPIRAL, stack = SI_FURYSQUALITYOFLIFE_HE_P_STACK, scatter = SI_FURYSQUALITYOFLIFE_HE_P_SCATTER,
    arc = SI_FURYSQUALITYOFLIFE_HE_P_ARC, bridge = SI_FURYSQUALITYOFLIFE_HE_P_BRIDGE, cube = SI_FURYSQUALITYOFLIFE_HE_P_CUBE,
    pyramid = SI_FURYSQUALITYOFLIFE_HE_P_PYRAMID, cone = SI_FURYSQUALITYOFLIFE_HE_P_CONE, dome = SI_FURYSQUALITYOFLIFE_HE_P_DOME,
    sphere = SI_FURYSQUALITYOFLIFE_HE_P_SPHERE,
}

local PATTERN_SAYS = {
    floor = SI_FURYSQUALITYOFLIFE_HE_S_FLOOR, wall = SI_FURYSQUALITYOFLIFE_HE_S_WALL, room = SI_FURYSQUALITYOFLIFE_HE_S_ROOM,
    row = SI_FURYSQUALITYOFLIFE_HE_S_ROW, stairs = SI_FURYSQUALITYOFLIFE_HE_S_STAIRS, circle = SI_FURYSQUALITYOFLIFE_HE_S_CIRCLE,
    spiral = SI_FURYSQUALITYOFLIFE_HE_S_SPIRAL, stack = SI_FURYSQUALITYOFLIFE_HE_S_STACK, scatter = SI_FURYSQUALITYOFLIFE_HE_S_SCATTER,
    arc = SI_FURYSQUALITYOFLIFE_HE_S_ARC, bridge = SI_FURYSQUALITYOFLIFE_HE_S_BRIDGE, cube = SI_FURYSQUALITYOFLIFE_HE_S_CUBE,
    pyramid = SI_FURYSQUALITYOFLIFE_HE_S_PYRAMID, cone = SI_FURYSQUALITYOFLIFE_HE_S_CONE, dome = SI_FURYSQUALITYOFLIFE_HE_S_DOME,
    sphere = SI_FURYSQUALITYOFLIFE_HE_S_SPHERE,
}
-- The option boxes, in the order they show
local OPTIONS = { "use", "find", "kind", "count", "perRow", "gap", "checker", "shape", "layers", "door", "radius", "rise", "height",
    "order", "place", "turn" }
local OPTION_NAMES = {
    perRow = SI_FURYSQUALITYOFLIFE_HE_PER_ROW, gap = SI_FURYSQUALITYOFLIFE_HE_GAP, checker = SI_FURYSQUALITYOFLIFE_HE_CHECKER,
    shape = SI_FURYSQUALITYOFLIFE_HE_SHAPE, layers = SI_FURYSQUALITYOFLIFE_HE_LAYERS, door = SI_FURYSQUALITYOFLIFE_HE_DOOR,
    radius = SI_FURYSQUALITYOFLIFE_HE_RADIUS, rise = SI_FURYSQUALITYOFLIFE_HE_RISE, height = SI_FURYSQUALITYOFLIFE_HE_HEIGHT,
    order = SI_FURYSQUALITYOFLIFE_HE_ORDER, place = SI_FURYSQUALITYOFLIFE_HE_PLACE, turn = SI_FURYSQUALITYOFLIFE_HE_TURN_AROUND,
    use = SI_FURYSQUALITYOFLIFE_HE_USE, find = SI_FURYSQUALITYOFLIFE_HE_FIND, kind = SI_FURYSQUALITYOFLIFE_HE_KIND,
    count = SI_FURYSQUALITYOFLIFE_HE_COUNT,
}
-- The options that are a number; the others are drop-downs
local NUMBER_TIPS = {
    perRow = SI_FURYSQUALITYOFLIFE_HE_PER_ROW_TIP, gap = SI_FURYSQUALITYOFLIFE_HE_GAP_TIP, layers = SI_FURYSQUALITYOFLIFE_HE_LAYERS_TIP,
    radius = SI_FURYSQUALITYOFLIFE_HE_RADIUS_TIP, rise = SI_FURYSQUALITYOFLIFE_HE_RISE_TIP, height = SI_FURYSQUALITYOFLIFE_HE_HEIGHT_TIP,
}
local WHOLE_LINE = { kind = true, use = true, place = true, order = true }
local ALWAYS = { use = true, turn = true }
local ONLY_BAGS = { find = true, kind = true, count = true }
local ONLY_GROUP = { order = true, place = true }

local previewed   -- the moves the preview shows
local FillLayout  -- below

local function Opt()
    local sv = S()
    if not sv.heLayout then
        sv.heLayout = { pattern = "floor", perRow = 0, gap = 0, checker = false, shape = "square", layers = 1,
            door = true, radius = 0, rise = 30, height = 0, order = "picked", place = "front", turn = false }
    end
    return sv.heLayout
end

local function ShapeChoices()
    return { { id = "square", label = Text(SI_FURYSQUALITYOFLIFE_HE_SQUARE) },
        { id = "rectangle", label = Text(SI_FURYSQUALITYOFLIFE_HE_RECTANGLE) },
        { id = "round", label = Text(SI_FURYSQUALITYOFLIFE_HE_ROUND) }, { id = "octagon", label = Text(SI_FURYSQUALITYOFLIFE_HE_OCTAGON) } }
end

local function OrderChoices()
    return { { id = "picked", label = Text(SI_FURYSQUALITYOFLIFE_HE_ORDER_PICKED) },
        { id = "az", label = Text(SI_FURYSQUALITYOFLIFE_HE_ORDER_AZ) },
        { id = "shuffle", label = Text(SI_FURYSQUALITYOFLIFE_HE_ORDER_SHUFFLE) } }
end

local function PlaceChoices()
    return { { id = "front", label = Text(SI_FURYSQUALITYOFLIFE_HE_PLACE_FRONT) },
        { id = "here", label = Text(SI_FURYSQUALITYOFLIFE_HE_PLACE_HERE) } }
end

local function UseChoices()
    return { { id = "group", label = Text(SI_FURYSQUALITYOFLIFE_HE_USE_GROUP) },
        { id = "bags", label = Text(SI_FURYSQUALITYOFLIFE_HE_USE_BAGS) } }
end

-- What will happen, in words
-- The kind of furnishing picked for "from my bags" (nil when none), and how many to place.
local function BagPick()
    local tab = U.win.tabs.layout
    local kind = tab.kindById and tab.kindById[tab.bagItem]
    if not kind then return nil, 0 end
    return kind, zo_clamp(zo_floor(tab.bagCount or 1), 1, kind.count)
end

local function GroupSays(o)
    local text = " " .. Text(o.place == "here" and SI_FURYSQUALITYOFLIFE_HE_S_HERE or SI_FURYSQUALITYOFLIFE_HE_S_FRONT)
    if o.order == "az" then return text .. " " .. Text(SI_FURYSQUALITYOFLIFE_HE_S_AZ) end
    if o.order == "shuffle" then return text .. " " .. Text(SI_FURYSQUALITYOFLIFE_HE_S_SHUFFLE) end
    return text
end

local function Sentence()
    local o = Opt()
    local bags = o.use == "bags"
    local n = #HE.group
    if bags then
        local kind
        kind, n = BagPick()
        if not kind then return QOL.Theme.WARN:Colorize(Text(SI_FURYSQUALITYOFLIFE_HE_NO_KIND)) end
    end
    if n == 0 then return QOL.Theme.WARN:Colorize(Text(SI_FURYSQUALITYOFLIFE_HE_NO_GROUP)) end
    local text = zo_strformat(Text(PATTERN_SAYS[o.pattern]), n) .. (bags and " " .. Text(SI_FURYSQUALITYOFLIFE_HE_S_BAGS) or GroupSays(o))
    text = text .. " " .. Text(SI_FURYSQUALITYOFLIFE_HE_S_BACKUP)
    local fewest = HE.FEWEST[o.pattern]
    if fewest and n < fewest then
        text = text .. "\n" .. QOL.Theme.WARN:Colorize(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_FEW), fewest))
    end
    return text
end

-- Planning, previewing and laying out
-- The moves the layout would make now, or nil and why not. For items from your bags whose size
-- is not known yet (none of that kind stands in this house), needsFirst is true.
local function LayoutPlan()
    local o = Opt()
    if o.use ~= "bags" then
        if #HE.group == 0 then return nil, Text(SI_FURYSQUALITYOFLIFE_HE_NO_GROUP) end
        return HE.LayoutMoves(o.pattern, o)
    end
    local kind, count = BagPick()
    if not kind then return nil, Text(SI_FURYSQUALITYOFLIFE_HE_NO_KIND) end
    local bag, slot = HE.FindInBags(kind.itemId)   -- where one is now (the list may be older)
    if not bag then return nil, Text(SI_FURYSQUALITYOFLIFE_HE_NO_KIND) end
    local size = HE.SizeInBag(bag, slot)
    if not size then return nil, Text(SI_FURYSQUALITYOFLIFE_HE_SIZE_UNKNOWN), true end
    return HE.LayoutBagMoves(o.pattern, o, kind.itemId, count, size)
end

local function ShowPreview()
    local moves, why = LayoutPlan()
    previewed = moves
    HE.Marks.Preview(moves)
    if moves then
        Status(Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW_ON))
    else
        Status(why)
    end
end

-- The items that came out of your bags are the group now, so you can go on moving them.
local function BagsDone(moves)
    return function(moved, failed, missing)
        HE.group = {}
        for _, m in ipairs(moves) do
            local id = m.newId or m.id
            if id then HE.Add(id) end
        end
        Done(moved, failed, missing)
    end
end

-- The size of this kind is not known: place one in front of you, measure it, then lay out the rest
-- around it.
local function LayOutFromFirst()
    local o = Opt()
    local kind, count = BagPick()
    local px, py, pz = GetPlayerWorldPositionInHouse()
    local fx, _, fz = HE.ViewStep(0, IN_FRONT, 0)
    local first = { kind = "place", itemId = kind.itemId, x = px + fx, y = py, z = pz + fz, p = 0, yw = HE.Heading(), r = 0 }
    Start({ first }, true, function(moved, failed, missing)
        local rest = first.newId and HE.LayoutBagMoves(o.pattern, o, kind.itemId, count, HE.Size(first.newId)) or {}
        if #rest == 0 then
            Done(moved, failed, missing)
            return
        end
        rest[1].kind, rest[1].itemId, rest[1].id = nil, nil, first.newId
        HE.Run(rest, "more", BagsDone(rest))
    end)
end

local function LayOut()
    local moves, why, needsFirst
    if HE.Marks.HasPreview() then
        moves = previewed   -- a new plan would scatter or shuffle differently from what you see
    else
        moves, why, needsFirst = LayoutPlan()
    end
    if moves then
        Start(moves, true, Opt().use == "bags" and BagsDone(moves) or nil)
    elseif needsFirst then
        LayOutFromFirst()
    else
        Status(why)
    end
end

local function TogglePreview()
    if HE.Marks.HasPreview() then
        HE.Marks.Preview(nil)
        Status("")
    else
        ShowPreview()
    end
end

-- Filling the page
local function KindChoices(tab)
    local find = zo_strlower(zo_strtrim(tab.find:GetText()))
    local choices = {}
    for _, kind in ipairs(tab.kinds) do
        if #choices < MOST_KINDS and (find == "" or zo_plainstrfind(zo_strlower(kind.name), find)) then
            choices[#choices + 1] = { id = kind.itemId,
                label = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_KIND_LINE), kind.name, kind.count) }
        end
    end
    return choices
end

local function FillKinds(rescan)
    local tab = U.win.tabs.layout
    if rescan or not tab.kinds then
        tab.kinds, tab.kindById = HE.BagKinds()
        U.bagsStale = false
    end
    local choices = KindChoices(tab)
    if #choices == 0 then
        choices[1] = { id = 0, label = Text(SI_FURYSQUALITYOFLIFE_HE_NO_KINDS) }
        tab.bagItem = nil
    elseif Choice(choices, tab.bagItem).id ~= tab.bagItem then
        tab.bagItem = choices[1].id
    end
    QOL.Theme.SetDrop(tab.drops.kind, { choices = choices, value = tab.bagItem or 0, tip = Text(SI_FURYSQUALITYOFLIFE_HE_KIND_TIP),
        onPick = function(v) tab.bagItem = v; FillLayout() end })
end

local function FillPatterns(tab, o)
    tab.chosen:SetText(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_CHOSEN), Text(PATTERN_NAMES[o.pattern])))
    local more = { { id = "", label = Text(SI_FURYSQUALITYOFLIFE_HE_MORE) } }
    for _, kind in ipairs(HE.MORE) do more[#more + 1] = { id = kind, label = Text(PATTERN_NAMES[kind]) } end
    QOL.Theme.SetDrop(tab.more, { choices = more, value = Choice(more, o.pattern).id, tip = Text(SI_FURYSQUALITYOFLIFE_HE_MORE_TIP),
        onPick = function(v) if v ~= "" then o.pattern = v; FillLayout() end end })
end

local function FillOption(tab, o, key, choices, tip)
    QOL.Theme.SetDrop(tab.drops[key], { choices = choices, value = o[key], tip = Text(tip),
        onPick = function(v) o[key] = v; FillLayout() end })
end

local function FillOptions(tab, o, rescan)
    QOL.Theme.SetDrop(tab.drops.use, { choices = UseChoices(), value = o.use or "group", tip = Text(SI_FURYSQUALITYOFLIFE_HE_USE_TIP),
        onPick = function(v) o.use = v; FillLayout(true) end })
    if o.use == "bags" then FillKinds(rescan) end
    FillOption(tab, o, "checker", YesNo(), SI_FURYSQUALITYOFLIFE_HE_CHECKER_TIP)
    FillOption(tab, o, "shape", ShapeChoices(), SI_FURYSQUALITYOFLIFE_HE_SHAPE_TIP)
    FillOption(tab, o, "door", YesNo(), SI_FURYSQUALITYOFLIFE_HE_DOOR_TIP)
    FillOption(tab, o, "order", OrderChoices(), SI_FURYSQUALITYOFLIFE_HE_ORDER_TIP)
    FillOption(tab, o, "place", PlaceChoices(), SI_FURYSQUALITYOFLIFE_HE_PLACE_TIP)
    FillOption(tab, o, "turn", YesNo(), SI_FURYSQUALITYOFLIFE_HE_TURN_AROUND_TIP)
end

local function OptionShows(key, o)
    local bags = o.use == "bags"
    if ONLY_BAGS[key] then return bags end
    if ONLY_GROUP[key] then return not bags end
    local needs = HE.NEEDS[o.pattern] or {}
    return needs[key] or ALWAYS[key] or false
end

-- Shows only the boxes this pattern needs, two to a line (a wide one takes a whole line). Returns
-- where the last line ends.
local function PlaceOptions(tab, o)
    local page = tab.control
    local col, line = 0, 0
    for _, key in ipairs(OPTIONS) do
        local pair = tab.pairs[key]
        local show = OptionShows(key, o)
        pair.label:SetHidden(not show)
        local control = pair.control.back or pair.control
        control:SetHidden(not show)
        if show then
            if pair.wide and col == 1 then col, line = 0, line + 1 end
            pair.label:ClearAnchors()
            pair.label:SetAnchor(TOPLEFT, page, TOPLEFT, col * COL, OPTIONS_TOP + line * LINE_H + 4)
            control:ClearAnchors()
            control:SetAnchor(TOPLEFT, page, TOPLEFT, col * COL + BOX, OPTIONS_TOP + line * LINE_H)
            if pair.wide or col == 1 then col, line = 0, line + 1 else col = 1 end
        end
    end
    if col == 1 then line = line + 1 end
    return OPTIONS_TOP + line * LINE_H
end

FillLayout = function(rescan)
    local tab = U.win.tabs.layout
    local o = Opt()
    FillPatterns(tab, o)
    FillOptions(tab, o, rescan)
    local top = PlaceOptions(tab, o) + 8
    tab.says:ClearAnchors()
    tab.says:SetAnchor(TOPLEFT, tab.control, TOPLEFT, 0, top)
    tab.says:SetAnchor(TOPRIGHT, tab.control, TOPRIGHT, 0, top)
    tab.says:SetText(Sentence())
    if HE.Marks.HasPreview() then ShowPreview() end
end

-- A number was typed: only the sentence and the preview follow, the boxes stay as they are.
local function NumberChanged(tab)
    if not tab.says then return end   -- the page is still being made
    tab.says:SetText(Sentence())
    if HE.Marks.HasPreview() then ShowPreview() end
end

-- What the page looks like
local function MakePatterns(tab, p)
    local T = QOL.Theme
    tab.patterns = {}
    local row, controls = 0, {}
    for i, kind in ipairs(HE.PATTERNS) do
        local button = Btn(NAME .. "Pat" .. kind, p, Text(PATTERN_NAMES[kind]), Text(SI_FURYSQUALITYOFLIFE_HE_PATTERN_TIP),
            function() Opt().pattern = kind; FillLayout() end)
        button:SetWidth(PATTERN_W)
        tab.patterns[kind] = button
        controls[#controls + 1] = button
        if #controls == PER_LINE or i == #HE.PATTERNS then
            Row(p, 0, row * PATTERN_H, unpack(controls))
            row, controls = row + 1, {}
        end
    end
    tab.more = T.DropDown(NAME .. "PatMore", p)
    tab.more:SetAnchor(TOPLEFT, p, TOPLEFT, 0, row * PATTERN_H)
    tab.chosen = Label(NAME .. "PatChosen", p, T.FONT_BOLD, T.VIOLET)
    tab.chosen:SetAnchor(LEFT, tab.more, RIGHT, 16, 0)
end

local function MakeFind(tab, p)
    tab.find = Num(NAME .. "OptFind", p, 160, Text(SI_FURYSQUALITYOFLIFE_HE_FIND_TIP), function()
        if tab.says then FillLayout() end
    end)
    tab.find:SetMaxInputChars(40)
    return tab.find
end

local function MakeCount(tab, p)
    local box = Num(NAME .. "OptCount", p, 80, Text(SI_FURYSQUALITYOFLIFE_HE_COUNT_TIP), function(v)
        if not v then return end
        tab.bagCount = v
        NumberChanged(tab)
    end)
    tab.bagCount = FIRST_COUNT
    box:SetText(tostring(FIRST_COUNT))
    return box
end

local function MakeNumber(tab, p, key)
    local box = Num(NAME .. "OptN" .. key, p, 80, Text(NUMBER_TIPS[key]), function(v)
        if not v then return end
        Opt()[key] = v
        NumberChanged(tab)
    end)
    box:SetText(tostring(Opt()[key] or 0))
    return box
end

local function MakeOptionBox(tab, p, key)
    if key == "find" then return MakeFind(tab, p) end
    if key == "count" then return MakeCount(tab, p) end
    if NUMBER_TIPS[key] then return MakeNumber(tab, p, key) end
    tab.drops[key] = QOL.Theme.DropDown(NAME .. "OptD" .. key, p)
    return tab.drops[key]
end

local function MakeOptions(tab, p)
    local T = QOL.Theme
    tab.pairs, tab.drops = {}, {}
    for _, key in ipairs(OPTIONS) do
        local label = Label(NAME .. "OptL" .. key, p, T.FONT_BODY, T.SUB, Text(OPTION_NAMES[key]))
        tab.pairs[key] = { label = label, control = MakeOptionBox(tab, p, key), wide = WHOLE_LINE[key] }
    end
end

function U.makers.layout(tab)
    local T = QOL.Theme
    local p = tab.control
    MakePatterns(tab, p)
    MakeOptions(tab, p)
    tab.says = Label(NAME .. "Says", p, T.FONT_BODY, T.TEXT)
    local go = Btn(NAME .. "LayOut", p, Text(SI_FURYSQUALITYOFLIFE_HE_LAY_OUT), Text(SI_FURYSQUALITYOFLIFE_HE_LAY_OUT_TIP), LayOut)
    go:SetAnchor(BOTTOMLEFT, p, BOTTOMLEFT, 0, 0)
    local preview = Btn(NAME .. "Preview", p, Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW),
        Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW_TIP), TogglePreview)
    preview:SetAnchor(LEFT, go, RIGHT, 8, 0)
    tab.Fill = function() FillLayout(U.bagsStale) end
end
