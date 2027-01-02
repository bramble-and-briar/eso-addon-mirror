-- Fury's Quality of Life - House editor, Helpers tab: your assistants and storage chests, set up with one
-- button. A drop-down and tick boxes pick which ones, another drop-down how they are arranged.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local S = QOL.SV
local Btn, Label, Row, Start, Status = U.Btn, U.Label, U.Row, U.Start, U.Status

local NAME = U.NAME
local ROW_H = 26
local LIST_TOP = 218
local TICKED = "|t18:18:EsoUI/Art/Buttons/checkbox_checked.dds|t  "
local UNTICKED = "|t18:18:EsoUI/Art/Buttons/checkbox_unchecked.dds|t  "

-- What each choice of the drop-down ticks
local SETS = {
    all = { assistant = true, chest = true, coffer = true, other = true },
    assistants = { assistant = true },
    storage = { chest = true, coffer = true, other = true },
    chests = { chest = true },
    coffers = { coffer = true },
    none = {},
}
local CHOICES = {
    { "all", SI_FURYSQUALITYOFLIFE_HE_PICK_ALL },
    { "assistants", SI_FURYSQUALITYOFLIFE_HE_PICK_ASSISTANTS },
    { "storage", SI_FURYSQUALITYOFLIFE_HE_PICK_STORAGE },
    { "chests", SI_FURYSQUALITYOFLIFE_HE_PICK_CHESTS },
    { "coffers", SI_FURYSQUALITYOFLIFE_HE_PICK_COFFERS },
    { "none", SI_FURYSQUALITYOFLIFE_HE_PICK_NONE },
}

local SHAPES = {
    { "horseshoe", SI_FURYSQUALITYOFLIFE_HE_ARRANGE_HORSESHOE },
    { "wall", SI_FURYSQUALITYOFLIFE_HE_ARRANGE_WALL },
    { "row", SI_FURYSQUALITYOFLIFE_HE_ARRANGE_ROW },
}

-- Which helpers are picked: the drop-down's choice, and the ticks that differ from it
local function Picked() return SETS[S().heHelperSet] and S().heHelperSet or "all" end

local function DataId(id)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(id)
    return dataId
end

local function InSet(sort) return SETS[Picked()][sort] == true end

local function IsTicked(kind, sort)
    local tick = (S().heHelperTicks or {})[kind]
    if tick ~= nil then return tick end
    return InSet(sort)
end

local function PickSet(set)
    S().heHelperSet, S().heHelperTicks = set, nil
end

local function ToggleTick(kind, sort)
    local sv = S()
    local on = not IsTicked(kind, sort)
    sv.heHelperTicks = sv.heHelperTicks or {}
    if on == InSet(sort) then on = nil end
    sv.heHelperTicks[kind] = on
end

-- One line per kind of helper: { kind, sort, name, count, on }.
local function Lines(assistants, storage)
    local lines, byKind = {}, {}
    local function Add(id, sort)
        local kind = DataId(id)
        local line = byKind[kind]
        if not line then
            line = { kind = kind, sort = sort, name = HE.Name(id), count = 0, on = IsTicked(kind, sort) }
            byKind[kind] = line
            lines[#lines + 1] = line
        end
        line.count = line.count + 1
    end
    for _, id in ipairs(assistants) do Add(id, "assistant") end
    for _, id in ipairs(storage) do Add(id, HE.HelperSort(id)) end
    return lines
end

local function TickedHelpers()
    local assistants, storage = HE.FindHelpers()
    local people, places = {}, {}
    for _, id in ipairs(assistants) do
        if IsTicked(DataId(id), "assistant") then people[#people + 1] = id end
    end
    for _, id in ipairs(storage) do
        if IsTicked(DataId(id), HE.HelperSort(id)) then places[#places + 1] = id end
    end
    return people, places, #assistants + #storage
end

-- What the tab shows
local FillHelpers, PickChanged   -- below

local function HelperRow(tab, i)
    local T = QOL.Theme
    local row = tab.rows[i]
    if row then return row end
    row = Label(NAME .. "HelpRow" .. i, tab.child, T.FONT_BODY, T.TEXT)
    row:SetAnchor(TOPLEFT, tab.child, TOPLEFT, 4, (i - 1) * ROW_H)
    row:SetDimensions(U.LIST_WIDTH, ROW_H)
    row:SetMouseEnabled(true)
    row:SetHandler("OnMouseUp", function(self, button, inside)
        if not inside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        ToggleTick(self.line.kind, self.line.sort)
        PickChanged()
    end)
    T.Tip(row, Text(SI_FURYSQUALITYOFLIFE_HE_TICK_TIP))
    tab.rows[i] = row
    return row
end

local function FillRows(tab, lines)
    local T = QOL.Theme
    for i, line in ipairs(lines) do
        local row = HelperRow(tab, i)
        local name = line.count > 1 and zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_TIMES), line.name, line.count) or line.name
        row.line = line
        row:SetText((line.on and TICKED or UNTICKED) .. name)
        row:SetColor((line.on and T.TEXT or T.MUTED):UnpackRGBA())
        row:SetHidden(false)
    end
    for i = #lines + 1, #tab.rows do tab.rows[i]:SetHidden(true) end
end

-- The kinds you added yourself, under the list
local function FillKinds(tab, top)
    local kinds = {}
    for _, name in pairs(S().heHelperKinds or {}) do kinds[#kinds + 1] = name end
    table.sort(kinds)
    tab.kinds:SetText(#kinds > 0 and zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_KINDS), table.concat(kinds, ", ")) or "")
    tab.kinds:ClearAnchors()
    tab.kinds:SetAnchor(TOPLEFT, tab.child, TOPLEFT, 4, top)
    tab.child:SetHeight(top + tab.kinds:GetTextHeight())
end

local function Choices(list)
    local choices = {}
    for i, choice in ipairs(list) do choices[i] = { id = choice[1], label = Text(choice[2]) } end
    return choices
end

local function FillShape(tab)
    QOL.Theme.SetDrop(tab.shape, { prefix = Text(SI_FURYSQUALITYOFLIFE_HE_ARRANGE) .. " ", choices = Choices(SHAPES),
        value = S().heHelperShape, tip = Text(SI_FURYSQUALITYOFLIFE_HE_ARRANGE_TIP),
        onPick = function(shape)
            S().heHelperShape = shape
            PickChanged()
        end })
end

local function FillChoice(tab, lines)
    local choices, value = Choices(CHOICES), Picked()
    for _, line in ipairs(lines) do
        if line.on ~= InSet(line.sort) then value = "own" end
    end
    if value == "own" then
        choices[#choices + 1] = { id = "own", label = Text(SI_FURYSQUALITYOFLIFE_HE_PICK_OWN) }
    end
    QOL.Theme.SetDrop(tab.drop, { prefix = Text(SI_FURYSQUALITYOFLIFE_HE_PICK) .. " ", choices = choices, value = value,
        tip = Text(SI_FURYSQUALITYOFLIFE_HE_PICK_TIP),
        onPick = function(set)
            if set == "own" then return end
            PickSet(set)
            PickChanged()
        end })
end

FillHelpers = function()
    local tab = U.win.tabs.helpers
    local assistants, storage = HE.FindHelpers()
    local lines = Lines(assistants, storage)
    tab.count:SetText(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_FOUND), #assistants, #storage))
    FillChoice(tab, lines)
    FillShape(tab)
    FillRows(tab, lines)
    FillKinds(tab, #lines * ROW_H + 8)
end

-- Where the ticked helpers go, or nil after saying why there is nothing to do.
local function Spots()
    local assistants, storage, found = TickedHelpers()
    if #assistants + #storage == 0 then
        Status(Text(found == 0 and SI_FURYSQUALITYOFLIFE_HE_NO_HELPERS or SI_FURYSQUALITYOFLIFE_HE_NONE_TICKED))
        return nil
    end
    return HE.HelperMoves(assistants, storage, S().heHelperShape)
end

local function ShowPreview()
    local tab = U.win.tabs.helpers
    tab.spots = Spots()
    HE.Marks.Preview(tab.spots)
    if tab.spots then Status(Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW_ON)) end
end

local function TogglePreview()
    if HE.Marks.HasPreview() then
        HE.Marks.Preview(nil)
        Status("")
    else
        ShowPreview()
    end
end

PickChanged = function()
    if HE.Marks.HasPreview() then ShowPreview() end
    FillHelpers()
end

-- While the rings show, the helpers go exactly there.
local function SetUp()
    local moves = HE.Marks.HasPreview() and U.win.tabs.helpers.spots or Spots()
    if moves then Start(HE.HoldLinked(moves), true) end
end

local function AddHelper(id)
    local name = HE.AddHelperKind(id)
    if name then Status(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_HELPER_ADDED), name)) end
    PickChanged()
end

function U.makers.helpers(tab)
    local T = QOL.Theme
    local p = tab.control
    U.WideLabel(NAME .. "HelpIntro", p, 0, T.FONT_BODY, T.SUB, Text(SI_FURYSQUALITYOFLIFE_HE_HELPERS_INTRO))
    local setUp = Btn(NAME .. "HelpGo", p, Text(SI_FURYSQUALITYOFLIFE_HE_SET_UP), Text(SI_FURYSQUALITYOFLIFE_HE_SET_UP_TIP), SetUp)
    local add = Btn(NAME .. "HelpAdd", p, Text(SI_FURYSQUALITYOFLIFE_HE_ADD_HELPER), Text(SI_FURYSQUALITYOFLIFE_HE_ADD_HELPER_TIP),
        function() U.WithTarget(AddHelper) end)
    local forget = Btn(NAME .. "HelpForget", p, Text(SI_FURYSQUALITYOFLIFE_HE_FORGET), Text(SI_FURYSQUALITYOFLIFE_HE_FORGET_TIP), function()
        HE.ForgetHelperKinds()
        PickChanged()
    end)
    Row(p, 0, 148, setUp, add, forget)
    tab.drop = T.DropDown(NAME .. "HelpPick", p)
    tab.shape = T.DropDown(NAME .. "HelpShape", p)
    local preview = Btn(NAME .. "HelpPreview", p, Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW), Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW_TIP),
        TogglePreview)
    Row(p, 0, 110, tab.drop, tab.shape, preview)
    tab.count = Label(NAME .. "HelpCount", p, T.FONT_BOLD, T.TEXT)
    tab.count:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 190)
    local scroll
    scroll, tab.child = U.Scroll(NAME .. "HelpScroll", p, LIST_TOP)
    scroll:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, 0, 0)
    tab.rows = {}
    tab.kinds = Label(NAME .. "HelpKinds", tab.child, T.FONT_BODY, T.SUB)
    tab.kinds:SetWidth(U.LIST_WIDTH)
    tab.Fill = FillHelpers
end
