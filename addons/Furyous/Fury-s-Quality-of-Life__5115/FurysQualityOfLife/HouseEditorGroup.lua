-- Fury's Quality of Life - House editor, Group tab: pick many items, see them in a list, move and line
-- them up together.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local G = GetString
local S = QOL.SV
local Btn, Label, Num, Row = U.Btn, U.Label, U.Num, U.Row
local Changed, Start, Status, WithTarget = U.Changed, U.Start, U.Status, U.WithTarget

local NAME, MOST_ROWS = U.NAME, U.MOST_ROWS
local ROW_H = 20
local FIRST_NEAR = 500      -- cm around you

local function GroupRow(tab, i)
    local T = QOL.Theme
    local row = tab.rows[i]
    if row then return row end
    row = Label(NAME .. "GrpRow" .. i, tab.child, T.FONT_SMALL, T.SUB)
    row:SetAnchor(TOPLEFT, tab.child, TOPLEFT, 4, (i - 1) * ROW_H)
    row:SetDimensions(U.LIST_WIDTH, ROW_H)
    row:SetMouseEnabled(true)
    row:SetHandler("OnMouseUp", function(self, button, inside)
        if not inside or not self.id then return end
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            HE.Remove(self.id)
            Changed()
        else
            U.PickItem(self.id)
            U.ShowTab("item")
        end
    end)
    T.Tip(row, G(SI_FURYSQUALITYOFLIFE_HE_ROW_TIP))
    tab.rows[i] = row
    return row
end

local function FillGroup()
    local tab = U.win.tabs.group
    HE.Clean()
    local n = #HE.group
    tab.count:SetText(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_GROUP_COUNT), n))
    local shown = math.min(n, MOST_ROWS)
    for i = 1, shown do
        local row = GroupRow(tab, i)
        row.id = HE.group[i]
        row:SetText(i .. ". " .. HE.Name(row.id))
        row:SetHidden(false)
    end
    if n > MOST_ROWS then
        shown = shown + 1
        local row = GroupRow(tab, shown)
        row.id = nil
        row:SetText(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_AND_MORE), n - MOST_ROWS))
        row:SetHidden(false)
    end
    for i = shown + 1, #tab.rows do tab.rows[i]:SetHidden(true) end
    tab.child:SetHeight(shown * ROW_H)
end

local function Added(count)
    Status(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_ADDED), count))
    Changed()
end

local function List()
    HE.Clean()
    return HE.group
end

-- What the page looks like
local function MakePicking(p)
    local add = Btn(NAME .. "GrpAdd", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_LOOK), G(SI_FURYSQUALITYOFLIFE_HE_ADD_LOOK_TIP),
        function() WithTarget(function(id) Added(HE.Add(id) and 1 or 0) end) end)
    local remove = Btn(NAME .. "GrpRemove", p, G(SI_FURYSQUALITYOFLIFE_HE_REMOVE_LOOK), G(SI_FURYSQUALITYOFLIFE_HE_REMOVE_LOOK_TIP),
        function() WithTarget(function(id) HE.Remove(id); Changed() end) end)
    local clear = Btn(NAME .. "GrpClear", p, G(SI_FURYSQUALITYOFLIFE_HE_CLEAR), G(SI_FURYSQUALITYOFLIFE_HE_CLEAR_TIP),
        function() HE.group = {}; Changed() end)
    Row(p, 0, 0, add, remove, clear)
    local kind = Btn(NAME .. "GrpKind", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_KIND), G(SI_FURYSQUALITYOFLIFE_HE_ADD_KIND_TIP),
        function() WithTarget(function(id) Added(HE.AddKind(id)) end) end)
    local category = Btn(NAME .. "GrpCat", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_CATEGORY), G(SI_FURYSQUALITYOFLIFE_HE_ADD_CATEGORY_TIP),
        function() WithTarget(function(id) Added(HE.AddCategory(id)) end) end)
    Row(p, 0, 36, kind, category)
end

-- Adding everything near you, or everything with a word in its name
local function MakeSearching(tab, p)
    local T = QOL.Theme
    tab.near = Num(NAME .. "GrpNear", p, 80, G(SI_FURYSQUALITYOFLIFE_HE_NEAR_BOX_TIP), function(v) if v then S().heNear = v end end)
    tab.near:SetText(tostring(S().heNear or FIRST_NEAR))
    local near = Btn(NAME .. "GrpNearBtn", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_NEAR), G(SI_FURYSQUALITYOFLIFE_HE_ADD_NEAR_TIP),
        function() Added(HE.AddNear(S().heNear or FIRST_NEAR)) end)
    local cm = Label(NAME .. "GrpNearCm", p, T.FONT_BODY, T.SUB, G(SI_FURYSQUALITYOFLIFE_HE_CM_OF_YOU))
    Row(p, 0, 72, near, tab.near, cm)
    tab.name = Num(NAME .. "GrpName", p, 200, G(SI_FURYSQUALITYOFLIFE_HE_NAME_BOX_TIP))
    tab.name:SetMaxInputChars(40)
    local named = Btn(NAME .. "GrpNamed", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_NAMED), G(SI_FURYSQUALITYOFLIFE_HE_ADD_NAMED_TIP),
        function() Added(HE.AddNamed(tab.name:GetText())) end)
    Row(p, 0, 108, named, tab.name)
end

local function MakeList(tab, p)
    local T = QOL.Theme
    tab.count = Label(NAME .. "GrpCount", p, T.FONT_BOLD, T.TEXT)
    tab.count:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 148)
    local scroll
    scroll, tab.child = U.Scroll(NAME .. "GrpScroll", p, 174)
    scroll:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 174)
    scroll:SetHeight(110)
    tab.rows = {}
end

local function MakeTools(p)
    local function Tool(key, text, tip, moves)
        return Btn(NAME .. "Grp" .. key, p, G(text), G(tip), function() Start(moves(List()), true) end)
    end
    local level = Tool("Level", SI_FURYSQUALITYOFLIFE_HE_LEVEL, SI_FURYSQUALITYOFLIFE_HE_LEVEL_TIP, HE.LevelMoves)
    local face = Tool("Face", SI_FURYSQUALITYOFLIFE_HE_FACE, SI_FURYSQUALITYOFLIFE_HE_FACE_TIP, HE.FaceMoves)
    local line = Tool("Line", SI_FURYSQUALITYOFLIFE_HE_LINE_UP, SI_FURYSQUALITYOFLIFE_HE_LINE_UP_TIP,
        function(list) return HE.LineMoves(list, false) end)
    local spread = Tool("Spread", SI_FURYSQUALITYOFLIFE_HE_SPACE, SI_FURYSQUALITYOFLIFE_HE_SPACE_TIP,
        function(list) return HE.LineMoves(list, true) end)
    Row(p, 0, 412, level, face, line)
    local flip = Tool("Flip", SI_FURYSQUALITYOFLIFE_HE_FLIP, SI_FURYSQUALITYOFLIFE_HE_FLIP_TIP, HE.FlipMoves)
    local bring = Tool("Bring", SI_FURYSQUALITYOFLIFE_HE_BRING, SI_FURYSQUALITYOFLIFE_HE_BRING_TIP, HE.BringMoves)
    local onItem = Btn(NAME .. "GrpOnItem", p, G(SI_FURYSQUALITYOFLIFE_HE_CENTER_ON), G(SI_FURYSQUALITYOFLIFE_HE_CENTER_ON_TIP),
        function() WithTarget(function(id) Start(HE.CenterOnMoves(List(), id), true) end) end)
    Row(p, 0, 446, spread, flip, bring)
    Row(p, 0, 480, onItem)
end

function U.makers.group(tab)
    local p = tab.control
    MakePicking(p)
    MakeSearching(tab, p)
    MakeList(tab, p)
    tab.pad = U.NudgePad(NAME .. "GrpPad", p, 296, List, function() return true end)
    MakeTools(p)
    tab.Fill = FillGroup
end
