-- Fury's Quality of Life - House editor window (2026.12.22.11; round 2 in 2026.12.23.01)
-- Six tabs: How do I (what to press for the common jobs), Item (one item, exact numbers and
-- nudges), Group (pick many, move them together), Layout (lay the group, or items straight from
-- your bags, out in a pattern), Helpers (assistants and storage in front of you) and Backups.
-- A small window with only the nudges takes its place when you want to see the house.
-- Works in any house where you may edit furniture. It opens beside the game's housing editor
-- (when that choice is on), from its key, /fhouseeditor, and the side panel button in houses you
-- own. It shows only on the game screen and the housing editor, never over menus.
-- Nothing is built or registered while the feature is off; while on, only a zone check runs
-- until you enter a house where you may edit. The work itself is in HouseEditor.lua, the marks
-- in the world in HouseEditorMarks.lua.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local G = GetString

-- A game that was only reloaded after the update has not read HouseEditorMarks.lua yet (new
-- files are read at a full start): the window then works without marks in the world.
if not HE.Marks then
    local function None() end
    HE.Marks = { Refresh = None, Focus = None, Preview = None, Reset = None, HasPreview = function() return false end }
end

local NAME = QOL.name .. "HouseEditor"
local W, H = 740, 770
local COL, BOX = 350, 150      -- Layout tab: a column's width, and where its box starts
local PAGE_TOP = 150
local TABS = { "how", "item", "group", "layout", "helpers", "backups" }
local ROWS = 60             -- group rows shown in the list
local SCENES = { hud = true, hudui = true, housingEditorHud = true, housingEditorHudUI = true }
local STEPS = { 1, 5, 10, 25, 50, 100 }       -- cm
local TURNS = { 1, 5, 15, 45, 90 }            -- degrees

local win, strip
local zoneOn, houseOn = false, false
local wanted, autoOpened = false, false
local item, lastPlaced, copied
local bagsStale = true      -- the list of furnishings in your bags must be read again
local Fill, Paint, ShowTab, UpdateShown, SetStrip   -- defined below

local function S() return QOL.SV() end

local function Opt()
    local sv = S()
    if not sv.heLayout then
        sv.heLayout = { pattern = "floor", perRow = 0, gap = 0, checker = false, shape = "square", layers = 1,
            door = true, radius = 0, rise = 30, height = 0, order = "picked", place = "front", turn = false }
    end
    return sv.heLayout
end

local function Status(text)
    if win then win.status:SetText(text or "") end
    if strip then strip.status:SetText(text or "") end
end

local function Showing()
    return (win ~= nil and not win.top:IsHidden()) or (strip ~= nil and not strip.top:IsHidden())
end

-- Like Status, and on screen as an alert when no House editor window shows (a key was pressed).
local function Say(text)
    Status(text)
    if not Showing() then QOL.Theme.Alert(text, "info", 2500) end
end

-- The group, the picked item or where things stand changed.
local function Changed()
    HE.Marks.Refresh()
    if Fill then Fill() end
end

local function Done(moved, failed, missing)
    local text = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_DONE), moved)
    if failed > 0 then text = text .. "  " .. zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_FAILED), failed) end
    if missing > 0 then text = text .. "  " .. zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_GONE), missing) end
    Say(text)
    Changed()
end

local function Start(moves, backup, finished)
    if HE.Busy() then
        Say(G(SI_FURYSQUALITYOFLIFE_HE_BUSY))
        return false
    end
    if #moves == 0 then
        Say(G(SI_FURYSQUALITYOFLIFE_HE_NOTHING))
        return false
    end
    if backup then HE.SaveBackup() end
    HE.Marks.Preview(nil)
    return HE.Run(moves, nil, finished or Done)
end

function HE.OnProgress(at, total)
    if not win then return end
    if at then Status(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_MOVING), at, total)) end
    win.stop:SetHidden(not HE.Busy())
end

-- An item was moved by hand, placed or put away.
function HE.OnChange()
    bagsStale = true
    if not HE.Busy() then Changed() end
end

------------------------------------------------------------------------------
-- Building blocks
------------------------------------------------------------------------------
local function Label(name, parent, font, color, text)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    if text then label:SetText(text) end
    return label
end

local function Btn(name, parent, text, tip, onClick)
    local button = QOL.Theme.Button(name, parent, text, onClick, tip)
    QOL.Theme.FitButton(button, 60)
    return button
end

-- A small number box. onChange gets the number (nil when the box holds no number).
local function Num(name, parent, width, tip, onChange)
    local T = QOL.Theme
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_EditBackdrop")
    back:SetDimensions(width, 30)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", back, "ZO_DefaultEditForBackdrop")
    T.SkinEdit(back, edit)
    edit:SetMaxInputChars(9)
    if onChange then
        edit:SetHandler("OnTextChanged", function(self) onChange(tonumber(self:GetText())) end)
    end
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    T.Tip(back, tip)
    T.Tip(edit, tip)
    edit.back = back
    return edit
end

-- Places controls in a row, left to right, from (x, y) of parent.
local function Row(parent, x, y, ...)
    local last
    for _, control in ipairs({ ... }) do
        local c = control.back or control
        c:ClearAnchors()
        if last then
            c:SetAnchor(LEFT, last, RIGHT, 8, 0)
        else
            c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
        end
        last = c
    end
end

local function Choice(list, value)
    for _, c in ipairs(list) do
        if c.id == value then return c end
    end
    return list[1]
end

local function YesNo()
    return { { id = true, label = G(SI_YES) }, { id = false, label = G(SI_NO) } }
end

------------------------------------------------------------------------------
-- Nudges (Item and Group tabs): steps relative to your view
------------------------------------------------------------------------------
local function StepChoices()
    local list = {}
    for _, cm in ipairs(STEPS) do list[#list + 1] = { id = cm, label = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_CM), cm) } end
    return list
end

local function TurnChoices()
    local list = {}
    for _, deg in ipairs(TURNS) do list[#list + 1] = { id = deg, label = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_DEG), deg) } end
    return list
end

local function PaintSteps(pad)
    local T = QOL.Theme
    T.SetDrop(pad.step, { prefix = G(SI_FURYSQUALITYOFLIFE_HE_STEP) .. " ", choices = StepChoices(),
        value = S().heStep or 10, tip = G(SI_FURYSQUALITYOFLIFE_HE_STEP_TIP),
        onPick = function(v) S().heStep = v; Paint() end })
    T.SetDrop(pad.turn, { prefix = G(SI_FURYSQUALITYOFLIFE_HE_TURN) .. " ", choices = TurnChoices(),
        value = S().heTurn or 15, tip = G(SI_FURYSQUALITYOFLIFE_HE_TURN_TIP),
        onPick = function(v) S().heTurn = v; Paint() end })
end

-- getList() gives the items to move; group = true makes a backup first.
local function Nudge(getList, group, right, forward, up, turn)
    local list = getList()
    if #list == 0 then
        Say(G(group and SI_FURYSQUALITYOFLIFE_HE_NO_GROUP or SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
        return
    end
    local step = S().heStep or 10
    local dx, dy, dz = HE.ViewStep(right * step, forward * step, up * step)
    Start(HE.ShiftMoves(list, dx, dy, dz, math.rad(turn * (S().heTurn or 15))), group)
end

local function NudgePad(prefix, parent, y, getList, group)
    local T = QOL.Theme
    local pad = {}
    local function Go(right, forward, up, turn)
        local isGroup = group
        if type(group) == "function" then isGroup = group() end
        Nudge(getList, isGroup, right, forward, up, turn)
    end
    local head = Label(prefix .. "Head", parent, T.FONT_BOLD, T.SUB, G(SI_FURYSQUALITYOFLIFE_HE_NUDGE))
    pad.step = T.DropDown(prefix .. "Step", parent)
    pad.turn = T.DropDown(prefix .. "Turn", parent)
    PaintSteps(pad)
    Row(parent, 0, y, head, pad.step, pad.turn)
    local left = Btn(prefix .. "Left", parent, G(SI_FURYSQUALITYOFLIFE_HE_LEFT), G(SI_FURYSQUALITYOFLIFE_HE_LEFT_TIP), function() Go(-1, 0, 0, 0) end)
    local right = Btn(prefix .. "Right", parent, G(SI_FURYSQUALITYOFLIFE_HE_RIGHT), G(SI_FURYSQUALITYOFLIFE_HE_RIGHT_TIP), function() Go(1, 0, 0, 0) end)
    local away = Btn(prefix .. "Away", parent, G(SI_FURYSQUALITYOFLIFE_HE_AWAY), G(SI_FURYSQUALITYOFLIFE_HE_AWAY_TIP), function() Go(0, 1, 0, 0) end)
    local near = Btn(prefix .. "Near", parent, G(SI_FURYSQUALITYOFLIFE_HE_NEAR), G(SI_FURYSQUALITYOFLIFE_HE_NEAR_TIP), function() Go(0, -1, 0, 0) end)
    local up = Btn(prefix .. "Up", parent, G(SI_FURYSQUALITYOFLIFE_HE_UP), G(SI_FURYSQUALITYOFLIFE_HE_UP_TIP), function() Go(0, 0, 1, 0) end)
    local down = Btn(prefix .. "Down", parent, G(SI_FURYSQUALITYOFLIFE_HE_DOWN), G(SI_FURYSQUALITYOFLIFE_HE_DOWN_TIP), function() Go(0, 0, -1, 0) end)
    Row(parent, 0, y + 38, left, right, away, near, up, down)
    local turnLeft = Btn(prefix .. "TurnL", parent, G(SI_FURYSQUALITYOFLIFE_HE_TURN_LEFT), G(SI_FURYSQUALITYOFLIFE_HE_TURN_LEFT_TIP), function() Go(0, 0, 0, 1) end)
    local turnRight = Btn(prefix .. "TurnR", parent, G(SI_FURYSQUALITYOFLIFE_HE_TURN_RIGHT), G(SI_FURYSQUALITYOFLIFE_HE_TURN_RIGHT_TIP), function() Go(0, 0, 0, -1) end)
    Row(parent, 0, y + 74, turnLeft, turnRight)
    return pad
end

------------------------------------------------------------------------------
-- Item tab
------------------------------------------------------------------------------
local FIELDS = { "x", "y", "z", "p", "yw", "r" }

local function FillItem()
    local tab = win.tabs.item
    if item and not HE.Placed(item) then
        item = nil
        HE.Marks.Focus(nil)
    end
    local T = QOL.Theme
    if not item then
        tab.name:SetFont(T.Font(T.FONT_BODY))
        tab.name:SetColor(T.SUB:UnpackRGBA())
        tab.name:SetText(G(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
        for _, f in ipairs(FIELDS) do tab.boxes[f]:SetText("") end
        return
    end
    tab.name:SetFont(T.Font(T.FONT_TITLE))
    tab.name:SetColor(T.TEXT:UnpackRGBA())
    tab.name:SetText(HE.Name(item))
    local spot = HE.Spot(item)
    for _, f in ipairs({ "x", "y", "z" }) do tab.boxes[f]:SetText(tostring(zo_round(spot[f]))) end
    for _, f in ipairs({ "p", "yw", "r" }) do
        tab.boxes[f]:SetText(string.format("%.1f", math.deg(spot[f]) % 360))
    end
end

local function ApplyItem()
    if not item then
        Status(G(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
        return
    end
    local tab = win.tabs.item
    local spot = HE.Spot(item)
    for _, f in ipairs(FIELDS) do
        local value = tonumber(tab.boxes[f]:GetText())
        if value then
            if f == "p" or f == "yw" or f == "r" then value = math.rad(value) end
            spot[f] = value
        end
    end
    Start({ spot })
end

local function PickItem(id)
    if not id then
        Say(G(SI_FURYSQUALITYOFLIFE_HE_LOOK_FIRST))
        return
    end
    item = id
    Status("")
    HE.Marks.Focus(id)
    if win then FillItem() end
end

local function Snap(id)
    if not id then
        Say(G(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
        return
    end
    local move = HE.SnapMove(id)
    if not move then
        Say(G(SI_FURYSQUALITYOFLIFE_HE_SNAP_NONE))
        return
    end
    Start({ move })
end

local function MakeItemTab(tab)
    local T = QOL.Theme
    local p = tab.control
    local look = Btn(NAME .. "ItemLook", p, G(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK), G(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK_TIP),
        function() PickItem(HE.Target()) end)
    local last = Btn(NAME .. "ItemLast", p, G(SI_FURYSQUALITYOFLIFE_HE_PICK_LAST), G(SI_FURYSQUALITYOFLIFE_HE_PICK_LAST_TIP),
        function() PickItem(HE.Placed(lastPlaced) and lastPlaced or nil) end)
    Row(p, 0, 0, look, last)
    tab.name = Label(NAME .. "ItemName", p, T.FONT_TITLE, T.TEXT)
    tab.name:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 42)
    tab.name:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 42)
    -- 2026.12.23.11 (Albert's screenshot: the "No item picked..." sentence stood here in the title
    -- font, ran to a second line and sat on the X / Y / Z row): this line is one line, always.
    -- A name that is too long ends in "..."; the sentence is written in the small text font.
    tab.name:SetMaxLineCount(1)
    tab.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    tab.boxes = {}
    local names = {
        x = G(SI_FURYSQUALITYOFLIFE_HE_X), y = G(SI_FURYSQUALITYOFLIFE_HE_Y), z = G(SI_FURYSQUALITYOFLIFE_HE_Z),
        p = G(SI_FURYSQUALITYOFLIFE_HE_PITCH), yw = G(SI_FURYSQUALITYOFLIFE_HE_YAW), r = G(SI_FURYSQUALITYOFLIFE_HE_ROLL),
    }
    local function Line(fields, y, tip)
        local controls = {}
        for _, f in ipairs(fields) do
            controls[#controls + 1] = Label(NAME .. "ItemL" .. f, p, T.FONT_BODY, T.SUB, names[f])
            tab.boxes[f] = Num(NAME .. "ItemN" .. f, p, 96, tip)
            controls[#controls + 1] = tab.boxes[f]
        end
        Row(p, 0, y, unpack(controls))
    end
    Line({ "x", "y", "z" }, 86, G(SI_FURYSQUALITYOFLIFE_HE_XYZ_TIP))
    Line({ "p", "yw", "r" }, 124, G(SI_FURYSQUALITYOFLIFE_HE_TURNS_TIP))
    local apply = Btn(NAME .. "ItemApply", p, G(SI_FURYSQUALITYOFLIFE_HE_APPLY), G(SI_FURYSQUALITYOFLIFE_HE_APPLY_TIP), ApplyItem)
    local read = Btn(NAME .. "ItemRead", p, G(SI_FURYSQUALITYOFLIFE_HE_READ), G(SI_FURYSQUALITYOFLIFE_HE_READ_TIP), FillItem)
    local level = Btn(NAME .. "ItemLevel", p, G(SI_FURYSQUALITYOFLIFE_HE_STRAIGHT), G(SI_FURYSQUALITYOFLIFE_HE_STRAIGHT_TIP), function()
        if not item then Status(G(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM)) return end
        local spot = HE.Spot(item)
        spot.p, spot.r = 0, 0
        Start({ spot })
    end)
    Row(p, 0, 166, apply, read, level)
    tab.pad = NudgePad(NAME .. "ItemPad", p, 222, function() return item and { item } or {} end, false)
    local copy = Btn(NAME .. "ItemCopy", p, G(SI_FURYSQUALITYOFLIFE_HE_COPY), G(SI_FURYSQUALITYOFLIFE_HE_COPY_TIP), function()
        if not item then Status(G(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM)) return end
        copied = HE.Spot(item)
        Status(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_COPIED), HE.Name(item)))
    end)
    local paste = Btn(NAME .. "ItemPaste", p, G(SI_FURYSQUALITYOFLIFE_HE_PASTE), G(SI_FURYSQUALITYOFLIFE_HE_PASTE_TIP), function()
        if not item then Status(G(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM)) return end
        if not copied then Status(G(SI_FURYSQUALITYOFLIFE_HE_NOTHING_COPIED)) return end
        Start({ { id = item, x = copied.x, y = copied.y, z = copied.z, p = copied.p, yw = copied.yw, r = copied.r } })
    end)
    local snap = Btn(NAME .. "ItemSnap", p, G(SI_FURYSQUALITYOFLIFE_HE_SNAP), G(SI_FURYSQUALITYOFLIFE_HE_SNAP_TIP),
        function() Snap(item) end)
    Row(p, 0, 352, copy, paste, snap)
    local hint = Label(NAME .. "ItemHint", p, T.FONT_SMALL, T.MUTED, G(SI_FURYSQUALITYOFLIFE_HE_ITEM_HINT))
    hint:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 400)
    hint:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 400)
    tab.Fill = FillItem
end

------------------------------------------------------------------------------
-- Group tab
------------------------------------------------------------------------------
local function GroupRow(tab, i)
    local T = QOL.Theme
    local row = tab.rows[i]
    if row then return row end
    row = Label(NAME .. "GrpRow" .. i, tab.child, T.FONT_SMALL, T.SUB)
    row:SetAnchor(TOPLEFT, tab.child, TOPLEFT, 4, (i - 1) * 20)
    row:SetDimensions(W - 80, 20)
    row:SetMouseEnabled(true)
    row:SetHandler("OnMouseUp", function(self, button, inside)
        if not inside or not self.id then return end
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            HE.Remove(self.id)
            Changed()
        else
            PickItem(self.id)
            ShowTab("item")
        end
    end)
    T.Tip(row, G(SI_FURYSQUALITYOFLIFE_HE_ROW_TIP))
    tab.rows[i] = row
    return row
end

local function FillGroup()
    local tab = win.tabs.group
    HE.Clean()
    local n = #HE.group
    tab.count:SetText(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_GROUP_COUNT), n))
    local shown = math.min(n, ROWS)
    for i = 1, shown do
        local row = GroupRow(tab, i)
        row.id = HE.group[i]
        row:SetText(i .. ". " .. HE.Name(row.id))
        row:SetHidden(false)
    end
    if n > ROWS then
        shown = shown + 1
        local row = GroupRow(tab, shown)
        row.id = nil
        row:SetText(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_AND_MORE), n - ROWS))
        row:SetHidden(false)
    end
    for i = shown + 1, #tab.rows do tab.rows[i]:SetHidden(true) end
    tab.child:SetHeight(shown * 20)
end

local function Added(count)
    Status(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_ADDED), count))
    Changed()
end

local function WithTarget(fn)
    local id = HE.Target()
    if not id then
        Status(G(SI_FURYSQUALITYOFLIFE_HE_LOOK_FIRST))
        return
    end
    fn(id)
end

local function MakeGroupTab(tab)
    local T = QOL.Theme
    local p = tab.control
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
    tab.near = Num(NAME .. "GrpNear", p, 80, G(SI_FURYSQUALITYOFLIFE_HE_NEAR_BOX_TIP), function(v) if v then S().heNear = v end end)
    tab.near:SetText(tostring(S().heNear or 500))
    local near = Btn(NAME .. "GrpNearBtn", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_NEAR), G(SI_FURYSQUALITYOFLIFE_HE_ADD_NEAR_TIP),
        function() Added(HE.AddNear(S().heNear or 500)) end)
    local cm = Label(NAME .. "GrpNearCm", p, T.FONT_BODY, T.SUB, G(SI_FURYSQUALITYOFLIFE_HE_CM_OF_YOU))
    Row(p, 0, 72, near, tab.near, cm)
    tab.name = Num(NAME .. "GrpName", p, 200, G(SI_FURYSQUALITYOFLIFE_HE_NAME_BOX_TIP))
    tab.name:SetMaxInputChars(40)
    local named = Btn(NAME .. "GrpNamed", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_NAMED), G(SI_FURYSQUALITYOFLIFE_HE_ADD_NAMED_TIP),
        function() Added(HE.AddNamed(tab.name:GetText())) end)
    Row(p, 0, 108, named, tab.name)
    tab.count = Label(NAME .. "GrpCount", p, T.FONT_BOLD, T.TEXT)
    tab.count:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 148)
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "GrpScroll", p, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 174)
    scroll:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 174)
    scroll:SetHeight(110)
    tab.child = scroll:GetNamedChild("ScrollChild")
    tab.rows = {}
    local function List() HE.Clean(); return HE.group end
    tab.pad = NudgePad(NAME .. "GrpPad", p, 296, List, true)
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
    tab.Fill = FillGroup
end

------------------------------------------------------------------------------
-- Layout tab
------------------------------------------------------------------------------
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

local function ShapeChoices()
    return { { id = "square", label = G(SI_FURYSQUALITYOFLIFE_HE_SQUARE) }, { id = "rectangle", label = G(SI_FURYSQUALITYOFLIFE_HE_RECTANGLE) },
        { id = "round", label = G(SI_FURYSQUALITYOFLIFE_HE_ROUND) }, { id = "octagon", label = G(SI_FURYSQUALITYOFLIFE_HE_OCTAGON) } }
end

local function OrderChoices()
    return { { id = "picked", label = G(SI_FURYSQUALITYOFLIFE_HE_ORDER_PICKED) }, { id = "az", label = G(SI_FURYSQUALITYOFLIFE_HE_ORDER_AZ) },
        { id = "shuffle", label = G(SI_FURYSQUALITYOFLIFE_HE_ORDER_SHUFFLE) } }
end

local function PlaceChoices()
    return { { id = "front", label = G(SI_FURYSQUALITYOFLIFE_HE_PLACE_FRONT) }, { id = "here", label = G(SI_FURYSQUALITYOFLIFE_HE_PLACE_HERE) } }
end

-- The kind of furnishing picked for "from my bags" (nil when none), and how many to place.
local function BagPick()
    local tab = win.tabs.layout
    local kind = tab.kindById and tab.kindById[tab.bagItem]
    if not kind then return nil, 0 end
    return kind, zo_clamp(zo_floor(tab.bagCount or 1), 1, kind.count)
end

local function Sentence()
    local o = Opt()
    local bags = o.use == "bags"
    local n = #HE.group
    if bags then
        local kind
        kind, n = BagPick()
        if not kind then return QOL.Theme.WARN:Colorize(G(SI_FURYSQUALITYOFLIFE_HE_NO_KIND)) end
    end
    local text = zo_strformat(G(PATTERN_SAYS[o.pattern]), n)
    if bags then
        text = text .. " " .. G(SI_FURYSQUALITYOFLIFE_HE_S_BAGS)
    else
        text = text .. " " .. G(o.place == "here" and SI_FURYSQUALITYOFLIFE_HE_S_HERE or SI_FURYSQUALITYOFLIFE_HE_S_FRONT)
        if o.order == "az" then
            text = text .. " " .. G(SI_FURYSQUALITYOFLIFE_HE_S_AZ)
        elseif o.order == "shuffle" then
            text = text .. " " .. G(SI_FURYSQUALITYOFLIFE_HE_S_SHUFFLE)
        end
    end
    text = text .. " " .. G(SI_FURYSQUALITYOFLIFE_HE_S_BACKUP)
    local fewest = HE.FEWEST[o.pattern]
    if n == 0 then
        text = QOL.Theme.WARN:Colorize(G(SI_FURYSQUALITYOFLIFE_HE_NO_GROUP))
    elseif fewest and n < fewest then
        text = text .. "\n" .. QOL.Theme.WARN:Colorize(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_FEW), fewest))
    end
    return text
end

local function UseChoices()
    return { { id = "group", label = G(SI_FURYSQUALITYOFLIFE_HE_USE_GROUP) }, { id = "bags", label = G(SI_FURYSQUALITYOFLIFE_HE_USE_BAGS) } }
end

-- The moves the layout would make now, or nil and why not. For items from your bags whose size
-- is not known yet (none of that kind stands in this house), needsFirst is true.
local function LayoutPlan()
    local o = Opt()
    if o.use ~= "bags" then
        if #HE.group == 0 then return nil, G(SI_FURYSQUALITYOFLIFE_HE_NO_GROUP) end
        return HE.LayoutMoves(o.pattern, o)
    end
    local kind, count = BagPick()
    if not kind then return nil, G(SI_FURYSQUALITYOFLIFE_HE_NO_KIND) end
    local bag, slot = HE.FindInBags(kind.itemId)   -- where one is now (the list may be older)
    if not bag then return nil, G(SI_FURYSQUALITYOFLIFE_HE_NO_KIND) end
    local size = HE.SizeInBag(bag, slot)
    if not size then return nil, G(SI_FURYSQUALITYOFLIFE_HE_SIZE_UNKNOWN), true end
    return HE.LayoutBagMoves(o.pattern, o, kind.itemId, count, size)
end

local function ShowPreview()
    local moves, why = LayoutPlan()
    HE.Marks.Preview(moves)
    if moves then
        Status(G(SI_FURYSQUALITYOFLIFE_HE_PREVIEW_ON))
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

local function LayOut()
    local o = Opt()
    local moves, why, needsFirst = LayoutPlan()
    if moves then
        Start(moves, true, o.use == "bags" and BagsDone(moves) or nil)
        return
    end
    if not needsFirst then
        Status(why)
        return
    end
    -- place one in front of you, measure it, then lay out the rest around it
    local kind, count = BagPick()
    local px, py, pz = GetPlayerWorldPositionInHouse()
    local fx, _, fz = HE.ViewStep(0, 200, 0)
    local first = { kind = "place", itemId = kind.itemId, x = px + fx, y = py, z = pz + fz, p = 0, yw = HE.Heading(), r = 0 }
    Start({ first }, true, function(moved, failed, missing)
        if not first.newId then
            Done(moved, failed, missing)
            return
        end
        local rest = HE.LayoutBagMoves(o.pattern, o, kind.itemId, count, HE.Size(first.newId))
        if #rest == 0 then
            Done(moved, failed, missing)
            return
        end
        rest[1].kind, rest[1].itemId, rest[1].id = nil, nil, first.newId
        HE.Run(rest, "more", BagsDone(rest))
    end)
end

local FillLayout

local function FillKinds(rescan)
    local T = QOL.Theme
    local tab = win.tabs.layout
    if rescan or not tab.kinds then
        tab.kinds, tab.kindById = HE.BagKinds()
        bagsStale = false
    end
    local find = zo_strlower(zo_strtrim(tab.find:GetText()))
    local choices = {}
    for _, kind in ipairs(tab.kinds) do
        if #choices < 40 and (find == "" or zo_plainstrfind(zo_strlower(kind.name), find)) then
            choices[#choices + 1] = { id = kind.itemId, label = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_KIND_LINE), kind.name, kind.count) }
        end
    end
    if #choices == 0 then
        choices[1] = { id = 0, label = G(SI_FURYSQUALITYOFLIFE_HE_NO_KINDS) }
        tab.bagItem = nil
    elseif not Choice(choices, tab.bagItem) or Choice(choices, tab.bagItem).id ~= tab.bagItem then
        tab.bagItem = choices[1].id
    end
    T.SetDrop(tab.drops.kind, { choices = choices, value = tab.bagItem or 0, tip = G(SI_FURYSQUALITYOFLIFE_HE_KIND_TIP),
        onPick = function(v) tab.bagItem = v; FillLayout() end })
end

FillLayout = function(rescan)
    local T = QOL.Theme
    local tab = win.tabs.layout
    local o = Opt()
    local bags = o.use == "bags"
    tab.chosen:SetText(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_CHOSEN), G(PATTERN_NAMES[o.pattern])))
    local more = Choice((function()
        local list = { { id = "", label = G(SI_FURYSQUALITYOFLIFE_HE_MORE) } }
        for _, kind in ipairs(HE.MORE) do list[#list + 1] = { id = kind, label = G(PATTERN_NAMES[kind]) } end
        tab.moreChoices = list
        return list
    end)(), o.pattern)
    T.SetDrop(tab.more, { choices = tab.moreChoices, value = more.id, tip = G(SI_FURYSQUALITYOFLIFE_HE_MORE_TIP),
        onPick = function(v) if v ~= "" then o.pattern = v; FillLayout() end end })
    T.SetDrop(tab.drops.use, { choices = UseChoices(), value = o.use or "group", tip = G(SI_FURYSQUALITYOFLIFE_HE_USE_TIP),
        onPick = function(v) o.use = v; FillLayout(true) end })
    if bags then FillKinds(rescan) end
    T.SetDrop(tab.drops.checker, { choices = YesNo(), value = o.checker, tip = G(SI_FURYSQUALITYOFLIFE_HE_CHECKER_TIP),
        onPick = function(v) o.checker = v; FillLayout() end })
    T.SetDrop(tab.drops.shape, { choices = ShapeChoices(), value = o.shape, tip = G(SI_FURYSQUALITYOFLIFE_HE_SHAPE_TIP),
        onPick = function(v) o.shape = v; FillLayout() end })
    T.SetDrop(tab.drops.door, { choices = YesNo(), value = o.door, tip = G(SI_FURYSQUALITYOFLIFE_HE_DOOR_TIP),
        onPick = function(v) o.door = v; FillLayout() end })
    T.SetDrop(tab.drops.order, { choices = OrderChoices(), value = o.order, tip = G(SI_FURYSQUALITYOFLIFE_HE_ORDER_TIP),
        onPick = function(v) o.order = v; FillLayout() end })
    T.SetDrop(tab.drops.place, { choices = PlaceChoices(), value = o.place, tip = G(SI_FURYSQUALITYOFLIFE_HE_PLACE_TIP),
        onPick = function(v) o.place = v; FillLayout() end })
    T.SetDrop(tab.drops.turn, { choices = YesNo(), value = o.turn, tip = G(SI_FURYSQUALITYOFLIFE_HE_TURN_AROUND_TIP),
        onPick = function(v) o.turn = v; FillLayout() end })
    -- only the boxes this pattern needs, two to a line (a wide one takes a whole line)
    local needs = HE.NEEDS[o.pattern] or {}
    local col, line = 0, 0
    for _, key in ipairs(tab.order) do
        local pair = tab.pairs[key]
        local show = needs[key] or key == "use" or key == "turn"
        if key == "find" or key == "kind" or key == "count" then show = bags end
        if key == "order" or key == "place" then show = not bags end
        pair.label:SetHidden(not show)
        local control = pair.control.back or pair.control
        control:SetHidden(not show)
        if show then
            if pair.wide and col == 1 then col, line = 0, line + 1 end
            pair.label:ClearAnchors()
            pair.label:SetAnchor(TOPLEFT, tab.control, TOPLEFT, col * COL, 112 + line * 36 + 4)
            control:ClearAnchors()
            control:SetAnchor(TOPLEFT, tab.control, TOPLEFT, col * COL + BOX, 112 + line * 36)
            if pair.wide or col == 1 then col, line = 0, line + 1 else col = 1 end
        end
    end
    if col == 1 then line = line + 1 end
    tab.says:ClearAnchors()
    local top = 112 + line * 36 + 8
    tab.says:SetAnchor(TOPLEFT, tab.control, TOPLEFT, 0, top)
    tab.says:SetAnchor(TOPRIGHT, tab.control, TOPRIGHT, 0, top)
    tab.says:SetText(Sentence())
    if HE.Marks.HasPreview() then ShowPreview() end
end

local function MakeLayoutTab(tab)
    local T = QOL.Theme
    local p = tab.control
    local o = Opt()
    tab.patterns = {}
    local row, controls = 0, {}
    for i, kind in ipairs(HE.PATTERNS) do
        local button = Btn(NAME .. "Pat" .. kind, p, G(PATTERN_NAMES[kind]), G(SI_FURYSQUALITYOFLIFE_HE_PATTERN_TIP),
            function() o.pattern = kind; FillLayout() end)
        button:SetWidth(136)
        tab.patterns[kind] = button
        controls[#controls + 1] = button
        if #controls == 5 or i == #HE.PATTERNS then
            Row(p, 0, row * 34, unpack(controls))
            row, controls = row + 1, {}
        end
    end
    tab.more = T.DropDown(NAME .. "PatMore", p)
    tab.more:SetAnchor(TOPLEFT, p, TOPLEFT, 0, row * 34)
    tab.chosen = Label(NAME .. "PatChosen", p, T.FONT_BOLD, T.VIOLET)
    tab.chosen:SetAnchor(LEFT, tab.more, RIGHT, 16, 0)
    -- the option boxes (FillLayout shows the ones the pattern needs)
    tab.pairs, tab.drops = {}, {}
    tab.order = { "use", "find", "kind", "count", "perRow", "gap", "checker", "shape", "layers", "door", "radius", "rise", "height",
        "order", "place", "turn" }
    local labels = {
        perRow = SI_FURYSQUALITYOFLIFE_HE_PER_ROW, gap = SI_FURYSQUALITYOFLIFE_HE_GAP, checker = SI_FURYSQUALITYOFLIFE_HE_CHECKER,
        shape = SI_FURYSQUALITYOFLIFE_HE_SHAPE, layers = SI_FURYSQUALITYOFLIFE_HE_LAYERS, door = SI_FURYSQUALITYOFLIFE_HE_DOOR,
        radius = SI_FURYSQUALITYOFLIFE_HE_RADIUS, rise = SI_FURYSQUALITYOFLIFE_HE_RISE, height = SI_FURYSQUALITYOFLIFE_HE_HEIGHT,
        order = SI_FURYSQUALITYOFLIFE_HE_ORDER, place = SI_FURYSQUALITYOFLIFE_HE_PLACE, turn = SI_FURYSQUALITYOFLIFE_HE_TURN_AROUND,
        use = SI_FURYSQUALITYOFLIFE_HE_USE, find = SI_FURYSQUALITYOFLIFE_HE_FIND, kind = SI_FURYSQUALITYOFLIFE_HE_KIND,
        count = SI_FURYSQUALITYOFLIFE_HE_COUNT,
    }
    local tips = {
        perRow = SI_FURYSQUALITYOFLIFE_HE_PER_ROW_TIP, gap = SI_FURYSQUALITYOFLIFE_HE_GAP_TIP, layers = SI_FURYSQUALITYOFLIFE_HE_LAYERS_TIP,
        radius = SI_FURYSQUALITYOFLIFE_HE_RADIUS_TIP, rise = SI_FURYSQUALITYOFLIFE_HE_RISE_TIP, height = SI_FURYSQUALITYOFLIFE_HE_HEIGHT_TIP,
    }
    for _, key in ipairs(tab.order) do
        local pair = { label = Label(NAME .. "OptL" .. key, p, T.FONT_BODY, T.SUB, G(labels[key])) }
        if key == "find" then
            pair.control = Num(NAME .. "OptFind", p, 160, G(SI_FURYSQUALITYOFLIFE_HE_FIND_TIP), function()
                if tab.says then FillLayout() end
            end)
            pair.control:SetMaxInputChars(40)
            tab.find = pair.control
        elseif key == "count" then
            pair.control = Num(NAME .. "OptCount", p, 80, G(SI_FURYSQUALITYOFLIFE_HE_COUNT_TIP), function(v)
                if v then tab.bagCount = v end
                if v and tab.says then
                    tab.says:SetText(Sentence())
                    if HE.Marks.HasPreview() then ShowPreview() end
                end
            end)
            tab.bagCount = 10
            pair.control:SetText("10")
        elseif tips[key] then
            pair.control = Num(NAME .. "OptN" .. key, p, 80, G(tips[key]), function(v)
                if v then o[key] = v end
                if v and tab.says then
                    tab.says:SetText(Sentence())
                    if HE.Marks.HasPreview() then ShowPreview() end
                end
            end)
            pair.control:SetText(tostring(o[key] or 0))
        else
            pair.control = T.DropDown(NAME .. "OptD" .. key, p)
            tab.drops[key] = pair.control
        end
        pair.wide = key == "kind" or key == "use" or key == "place" or key == "order"
        tab.pairs[key] = pair
    end
    tab.says = Label(NAME .. "Says", p, T.FONT_BODY, T.TEXT)
    local go = Btn(NAME .. "LayOut", p, G(SI_FURYSQUALITYOFLIFE_HE_LAY_OUT), G(SI_FURYSQUALITYOFLIFE_HE_LAY_OUT_TIP), LayOut)
    go:SetAnchor(BOTTOMLEFT, p, BOTTOMLEFT, 0, 0)
    local preview = Btn(NAME .. "Preview", p, G(SI_FURYSQUALITYOFLIFE_HE_PREVIEW), G(SI_FURYSQUALITYOFLIFE_HE_PREVIEW_TIP), function()
        if HE.Marks.HasPreview() then
            HE.Marks.Preview(nil)
            Status("")
        else
            ShowPreview()
        end
    end)
    preview:SetAnchor(LEFT, go, RIGHT, 8, 0)
    tab.Fill = function() FillLayout(bagsStale) end
end

------------------------------------------------------------------------------
-- Helpers tab
------------------------------------------------------------------------------
local function FillHelpers()
    local tab = win.tabs.helpers
    local assistants, storage = HE.FindHelpers()
    local lines = { zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_FOUND), #assistants, #storage) }
    for _, id in ipairs(assistants) do lines[#lines + 1] = "  " .. HE.Name(id) end
    for _, id in ipairs(storage) do lines[#lines + 1] = "  " .. HE.Name(id) end
    local kinds = {}
    for _, name in pairs(S().heHelperKinds or {}) do kinds[#kinds + 1] = name end
    table.sort(kinds)
    if #kinds > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_KINDS), table.concat(kinds, ", "))
    end
    tab.list:SetText(table.concat(lines, "\n"))
end

local function MakeHelpersTab(tab)
    local T = QOL.Theme
    local p = tab.control
    local intro = Label(NAME .. "HelpIntro", p, T.FONT_BODY, T.SUB, G(SI_FURYSQUALITYOFLIFE_HE_HELPERS_INTRO))
    intro:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 0)
    intro:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 0)
    local setUp = Btn(NAME .. "HelpGo", p, G(SI_FURYSQUALITYOFLIFE_HE_SET_UP), G(SI_FURYSQUALITYOFLIFE_HE_SET_UP_TIP), function()
        local moves = HE.HelperMoves()
        if #moves == 0 then Status(G(SI_FURYSQUALITYOFLIFE_HE_NO_HELPERS)) return end
        Start(moves, true)
    end)
    local add = Btn(NAME .. "HelpAdd", p, G(SI_FURYSQUALITYOFLIFE_HE_ADD_HELPER), G(SI_FURYSQUALITYOFLIFE_HE_ADD_HELPER_TIP), function()
        WithTarget(function(id)
            local name = HE.AddHelperKind(id)
            if name then Status(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_HELPER_ADDED), name)) end
            FillHelpers()
        end)
    end)
    local forget = Btn(NAME .. "HelpForget", p, G(SI_FURYSQUALITYOFLIFE_HE_FORGET), G(SI_FURYSQUALITYOFLIFE_HE_FORGET_TIP), function()
        HE.ForgetHelperKinds()
        FillHelpers()
    end)
    Row(p, 0, 110, setUp, add, forget)
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "HelpScroll", p, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 152)
    scroll:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, 0, 0)
    local child = scroll:GetNamedChild("ScrollChild")
    tab.list = Label(NAME .. "HelpList", child, T.FONT_BODY, T.TEXT)
    tab.list:SetAnchor(TOPLEFT, child, TOPLEFT, 4, 0)
    tab.list:SetWidth(W - 80)
    tab.Fill = FillHelpers
end

------------------------------------------------------------------------------
-- Backups tab
------------------------------------------------------------------------------
local function BackupText(b)
    local e = b.entry
    local name = b.auto and G(SI_FURYSQUALITYOFLIFE_HE_AUTO) or e.name
    return zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_BACKUP_LINE), name, QOL.Theme.DateTime(e.t), e.n)
end

local function FillBackups()
    local T = QOL.Theme
    local tab = win.tabs.backups
    local list = HE.Backups()
    local choices = {}
    for i, b in ipairs(list) do choices[i] = { id = i, label = BackupText(b) } end
    if #choices == 0 then choices[1] = { id = 0, label = G(SI_FURYSQUALITYOFLIFE_HE_NO_BACKUPS) } end
    if not tab.pick or tab.pick > #list then tab.pick = #list > 0 and 1 or 0 end
    tab.list = list
    T.SetDrop(tab.drop, { choices = choices, value = tab.pick, tip = G(SI_FURYSQUALITYOFLIFE_HE_PICK_BACKUP_TIP),
        onPick = function(v) tab.pick = v; FillBackups() end })
    T.SetDrop(tab.bags, { choices = YesNo(), value = S().heRestoreBags ~= false, tip = G(SI_FURYSQUALITYOFLIFE_HE_R_USE_BAGS_TIP),
        onPick = function(v) S().heRestoreBags = v; FillBackups() end })
end

local function MakeBackupsTab(tab)
    local T = QOL.Theme
    local p = tab.control
    local intro = Label(NAME .. "BakIntro", p, T.FONT_BODY, T.SUB, G(SI_FURYSQUALITYOFLIFE_HE_BACKUPS_INTRO))
    intro:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 0)
    intro:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 0)
    tab.name = Num(NAME .. "BakName", p, 220, G(SI_FURYSQUALITYOFLIFE_HE_BACKUP_NAME_TIP))
    tab.name:SetMaxInputChars(40)
    local save = Btn(NAME .. "BakSave", p, G(SI_FURYSQUALITYOFLIFE_HE_SAVE), G(SI_FURYSQUALITYOFLIFE_HE_SAVE_TIP), function()
        local name = zo_strtrim(tab.name:GetText())
        if name == "" then name = QOL.Theme.DateTime(GetTimeStamp()) end
        local entry = HE.SaveBackup(name)
        if entry then Status(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_SAVED), entry.n)) end
        tab.name:SetText("")
        tab.pick = 1
        FillBackups()
    end)
    Row(p, 0, 120, save, tab.name)
    tab.drop = T.DropDown(NAME .. "BakDrop", p)
    tab.drop:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 170)
    local function Picked() return tab.list and tab.list[tab.pick] end
    local restore = Btn(NAME .. "BakRestore", p, G(SI_FURYSQUALITYOFLIFE_HE_RESTORE), G(SI_FURYSQUALITYOFLIFE_HE_RESTORE_TIP), function()
        local b = Picked()
        if not b then return end
        local plan = HE.RestorePlan(b.entry, S().heRestoreBags ~= false)
        local lines = { zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_RESTORE_ASK), BackupText(b)), "",
            zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_R_BACK), plan.back) }
        if plan.again > 0 then lines[#lines + 1] = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_R_AGAIN), plan.again) end
        if plan.fromBags > 0 then lines[#lines + 1] = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_R_BAGS), plan.fromBags) end
        if plan.lost > 0 then lines[#lines + 1] = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_R_SKIPPED), plan.lost) end
        if plan.lostNames ~= "" then lines[#lines + 1] = zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_R_NOWHERE), plan.lostNames) end
        T.Confirm(G(SI_FURYSQUALITYOFLIFE_HE_RESTORE), table.concat(lines, "\n"),
            G(SI_FURYSQUALITYOFLIFE_HE_RESTORE), function() Start(plan.moves, true) end)
    end)
    local delete = Btn(NAME .. "BakDelete", p, G(SI_FURYSQUALITYOFLIFE_HE_DELETE), G(SI_FURYSQUALITYOFLIFE_HE_DELETE_TIP), function()
        local b = Picked()
        if not b then return end
        T.Confirm(G(SI_FURYSQUALITYOFLIFE_HE_DELETE), zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_DELETE_ASK), BackupText(b)),
            G(SI_FURYSQUALITYOFLIFE_HE_DELETE), function() HE.DeleteBackup(b.entry); FillBackups() end)
    end)
    Row(p, 0, 210, restore, delete)
    local bagsLabel = Label(NAME .. "BakBagsL", p, T.FONT_BODY, T.SUB, G(SI_FURYSQUALITYOFLIFE_HE_R_USE_BAGS))
    tab.bags = T.DropDown(NAME .. "BakBags", p)
    Row(p, 0, 254, bagsLabel, tab.bags)
    tab.Fill = FillBackups
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
------------------------------------------------------------------------------
-- How do I tab: the common jobs, each with the few steps it takes and a button that goes there
------------------------------------------------------------------------------
local HOW = {
    { "item", SI_FURYSQUALITYOFLIFE_HE_HOW_ITEM, SI_FURYSQUALITYOFLIFE_HE_HOW_ITEM_TEXT },
    { "group", SI_FURYSQUALITYOFLIFE_HE_HOW_GROUP, SI_FURYSQUALITYOFLIFE_HE_HOW_GROUP_TEXT },
    { "layout", SI_FURYSQUALITYOFLIFE_HE_HOW_LAYOUT, SI_FURYSQUALITYOFLIFE_HE_HOW_LAYOUT_TEXT },
    { "helpers", SI_FURYSQUALITYOFLIFE_HE_HOW_HELPERS, SI_FURYSQUALITYOFLIFE_HE_HOW_HELPERS_TEXT },
    { "backups", SI_FURYSQUALITYOFLIFE_HE_HOW_BACKUPS, SI_FURYSQUALITYOFLIFE_HE_HOW_BACKUPS_TEXT },
    { "strip", SI_FURYSQUALITYOFLIFE_HE_HOW_SMALL, SI_FURYSQUALITYOFLIFE_HE_HOW_SMALL_TEXT },
}

local function MakeHowTab(tab)
    local T = QOL.Theme
    local p = tab.control
    for i, how in ipairs(HOW) do
        local y = (i - 1) * 78
        local button = Btn(NAME .. "How" .. i, p, G(how[2]), G(SI_FURYSQUALITYOFLIFE_HE_HOW_TIP), function()
            if how[1] == "strip" then SetStrip(true) else ShowTab(how[1]) end
        end)
        button:SetAnchor(TOPLEFT, p, TOPLEFT, 0, y)
        local text = Label(NAME .. "HowText" .. i, p, T.FONT_SMALL, T.SUB, G(how[3]))
        text:SetAnchor(TOPLEFT, p, TOPLEFT, 0, y + 32)
        text:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, y + 32)
    end
    local keys = Label(NAME .. "HowKeys", p, T.FONT_SMALL, T.MUTED, G(SI_FURYSQUALITYOFLIFE_HE_HOW_KEYS))
    keys:SetAnchor(BOTTOMLEFT, p, BOTTOMLEFT, 0, 0)
    keys:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, 0, 0)
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local TAB_NAMES = {
    how = SI_FURYSQUALITYOFLIFE_HE_TAB_HOW,
    item = SI_FURYSQUALITYOFLIFE_HE_TAB_ITEM, group = SI_FURYSQUALITYOFLIFE_HE_TAB_GROUP, layout = SI_FURYSQUALITYOFLIFE_HE_TAB_LAYOUT,
    helpers = SI_FURYSQUALITYOFLIFE_HE_TAB_HELPERS, backups = SI_FURYSQUALITYOFLIFE_HE_TAB_BACKUPS,
}
local ABOUT = {
    how = SI_FURYSQUALITYOFLIFE_HE_ABOUT_HOW,
    item = SI_FURYSQUALITYOFLIFE_HE_ABOUT_ITEM, group = SI_FURYSQUALITYOFLIFE_HE_ABOUT_GROUP, layout = SI_FURYSQUALITYOFLIFE_HE_ABOUT_LAYOUT,
    helpers = SI_FURYSQUALITYOFLIFE_HE_ABOUT_HELPERS, backups = SI_FURYSQUALITYOFLIFE_HE_ABOUT_BACKUPS,
}
local MAKERS = { how = MakeHowTab, item = MakeItemTab, group = MakeGroupTab, layout = MakeLayoutTab, helpers = MakeHelpersTab,
    backups = MakeBackupsTab }

Fill = function()
    if not win or win.top:IsHidden() then return end
    local tab = win.tabs[win.current]
    if tab and tab.Fill then tab.Fill() end
    win.undo:SetEnabled(#HE.undo > 0)
    win.redo:SetEnabled(#HE.redo > 0)
    win.stop:SetHidden(not HE.Busy())
end

Paint = function()
    if strip and not win then PaintSteps(strip.pad) end
    if not win then return end
    PaintSteps(win.tabs.item.pad)
    PaintSteps(win.tabs.group.pad)
    if strip then PaintSteps(strip.pad) end
end

ShowTab = function(key)
    if win.current == "layout" and key ~= "layout" then HE.Marks.Preview(nil) end
    if key == "layout" then bagsStale = true end
    win.current = key
    S().heTab = key
    win.about:SetText(G(ABOUT[key]))
    for _, k in ipairs(TABS) do
        win.tabs[k].control:SetHidden(k ~= key)
        QOL.Theme.TabActive(win.tabs[k].button, k == key)
    end
    Fill()
end

local function SceneOK()
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene ~= nil and SCENES[scene:GetName()] == true
end

local MakeStrip

UpdateShown = function()
    local show = wanted and houseOn and SceneOK()
    local small = S().heStrip == true
    if show and small and not strip then MakeStrip() end
    if strip then
        strip.top:SetHidden(not (show and small))
        if show and small then strip.Fill() end
    end
    if win then
        local was = not win.top:IsHidden()
        local full = show and not small
        win.top:SetHidden(not full)
        if full and not was then
            bagsStale = true
            Fill()
        end
        if not full and was then HE.Marks.Preview(nil) end
    end
    if not show then QOL.Theme.HideTip() end
end

local function Close()
    wanted, autoOpened = false, false
    UpdateShown()
end

local function Make()
    if win then return end
    local T = QOL.Theme
    win = { tabs = {} }
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win.top = top
    top:SetDimensions(W, H)
    top:SetDrawTier(DT_LOW)
    local sv = S()
    if sv.heX then
        top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.heX, sv.heY)
    else
        top:SetAnchor(LEFT, GuiRoot, LEFT, 60, 0)
    end
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetHidden(true)
    top:SetHandler("OnMoveStop", function(self)
        S().heX, S().heY = self:GetLeft(), self:GetTop()
    end)
    WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label(NAME .. "Title", top, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", Close)
    T.CloseTip(close)
    T.Window(top)
    T.SetTitle(top, G(SI_FURYSQUALITYOFLIFE_HE_TITLE), QOL.version)
    if T.NotMain then T.NotMain(top) end
    T.TitleIcons(top, close)

    -- tabs
    local bar = WINDOW_MANAGER:CreateControl(NAME .. "Tabs", top, CT_CONTROL)
    bar:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 58)
    bar:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 58)
    bar:SetHeight(32)
    local last
    for _, key in ipairs(TABS) do
        local button = T.Tab(NAME .. "Tab" .. key, bar)
        button:SetText(G(TAB_NAMES[key]))
        button:SetDimensions(button:GetLabelControl():GetTextWidth() + 28, 32)
        if last then button:SetAnchor(LEFT, last, RIGHT, 4, 0) else button:SetAnchor(LEFT, bar, LEFT, 0, 0) end
        button:SetHandler("OnClicked", function() ShowTab(key) end)
        last = button
        local control = WINDOW_MANAGER:CreateControl(NAME .. "Page" .. key, top, CT_CONTROL)
        control:SetAnchor(TOPLEFT, top, TOPLEFT, 20, PAGE_TOP)
        control:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -20, -92)
        win.tabs[key] = { button = button, control = control }
    end
    T.TabLine(NAME .. "TabLine", bar)
    -- one plain sentence about the tab you are on
    win.about = Label(NAME .. "About", top, T.FONT_SMALL, T.MUTED)
    win.about:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 100)
    win.about:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 100)

    -- the bottom: what is happening, Undo, Redo, Stop
    win.status = Label(NAME .. "Status", top, T.FONT_BODY, T.WARN)
    win.status:SetAnchor(BOTTOMLEFT, top, BOTTOMLEFT, 20, -56)
    win.status:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -20, -56)
    win.undo = Btn(NAME .. "Undo", top, G(SI_FURYSQUALITYOFLIFE_HE_UNDO), G(SI_FURYSQUALITYOFLIFE_HE_UNDO_TIP), function()
        if not HE.Undo(Done) then Status(G(SI_FURYSQUALITYOFLIFE_HE_NOTHING)) end
    end)
    win.redo = Btn(NAME .. "Redo", top, G(SI_FURYSQUALITYOFLIFE_HE_REDO), G(SI_FURYSQUALITYOFLIFE_HE_REDO_TIP), function()
        if not HE.Redo(Done) then Status(G(SI_FURYSQUALITYOFLIFE_HE_NOTHING)) end
    end)
    win.stop = Btn(NAME .. "Stop", top, G(SI_FURYSQUALITYOFLIFE_HE_STOP), G(SI_FURYSQUALITYOFLIFE_HE_STOP_TIP), function()
        HE.Stop()
        Status(G(SI_FURYSQUALITYOFLIFE_HE_STOPPED))
    end)
    win.undo:SetAnchor(BOTTOMLEFT, top, BOTTOMLEFT, 20, -16)
    win.redo:SetAnchor(LEFT, win.undo, RIGHT, 8, 0)
    win.stop:SetAnchor(LEFT, win.redo, RIGHT, 8, 0)
    win.stop:SetHidden(true)
    win.small = Btn(NAME .. "Small", top, G(SI_FURYSQUALITYOFLIFE_HE_SMALL), G(SI_FURYSQUALITYOFLIFE_HE_SMALL_TIP),
        function() SetStrip(true) end)
    win.small:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -20, -16)

    for _, key in ipairs(TABS) do MAKERS[key](win.tabs[key]) end
    local first = S().heTab or "how"
    if not win.tabs[first] then first = "how" end
    ShowTab(first)
end

------------------------------------------------------------------------------
-- The small window: only the nudges, Snap and Undo, so the house stays in view
------------------------------------------------------------------------------
-- What the small window and the nudge keys move: the group, or the picked item (when none is
-- picked, the item you look at).
local function NudgeGroup() return S().heStripGroup == true end

local function NudgeList()
    if NudgeGroup() then
        HE.Clean()
        return HE.group
    end
    if item and not HE.Placed(item) then item = nil end
    local id = item or HE.Target()
    return id and { id } or {}
end

MakeStrip = function()
    if strip then return end
    local T = QOL.Theme
    strip = {}
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Strip")
    strip.top = top
    top:SetDimensions(470, 270)
    top:SetDrawTier(DT_LOW)
    local sv = S()
    if sv.heStripX then
        top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.heStripX, sv.heStripY)
    else
        top:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, 60, -160)
    end
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetHidden(true)
    top:SetHandler("OnMoveStop", function(self)
        S().heStripX, S().heStripY = self:GetLeft(), self:GetTop()
    end)
    WINDOW_MANAGER:CreateControl(NAME .. "StripBg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label(NAME .. "StripTitle", top, T.FONT_SECTION, T.TEXT, G(SI_FURYSQUALITYOFLIFE_HE_TITLE))
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 8)
    T.Window(top, { small = true })
    if T.NotMain then T.NotMain(top) end
    local p = WINDOW_MANAGER:CreateControl(NAME .. "StripPage", top, CT_CONTROL)
    p:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 50)
    p:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -12)
    strip.what = T.DropDown(NAME .. "StripWhat", p)
    local full = Btn(NAME .. "StripFull", p, G(SI_FURYSQUALITYOFLIFE_HE_FULL), G(SI_FURYSQUALITYOFLIFE_HE_FULL_TIP),
        function() SetStrip(false) end)
    Row(p, 0, 0, strip.what, full)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "StripClose", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -10, 10)
    close:SetHandler("OnClicked", Close)
    T.CloseTip(close)
    strip.pad = NudgePad(NAME .. "StripPad", p, 38, NudgeList, NudgeGroup)
    local undo = Btn(NAME .. "StripUndo", p, G(SI_FURYSQUALITYOFLIFE_HE_UNDO), G(SI_FURYSQUALITYOFLIFE_HE_UNDO_TIP), function()
        if not HE.Undo(Done) then Status(G(SI_FURYSQUALITYOFLIFE_HE_NOTHING)) end
    end)
    local snap = Btn(NAME .. "StripSnap", p, G(SI_FURYSQUALITYOFLIFE_HE_SNAP), G(SI_FURYSQUALITYOFLIFE_HE_SNAP_TIP),
        function() Snap(item or HE.Target()) end)
    local pick = Btn(NAME .. "StripPick", p, G(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK), G(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK_TIP),
        function() PickItem(HE.Target()) end)
    Row(p, 0, 150, undo, snap, pick)
    strip.status = Label(NAME .. "StripStatus", p, T.FONT_SMALL, T.WARN)
    strip.status:SetAnchor(BOTTOMLEFT, p, BOTTOMLEFT, 0, 0)
    strip.status:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, 0, 0)
    strip.status:SetMaxLineCount(1)
    strip.Fill = function()
        T.SetDrop(strip.what, { prefix = G(SI_FURYSQUALITYOFLIFE_HE_MOVES) .. " ",
            choices = { { id = false, label = G(SI_FURYSQUALITYOFLIFE_HE_MOVES_ITEM) }, { id = true, label = G(SI_FURYSQUALITYOFLIFE_HE_MOVES_GROUP) } },
            value = NudgeGroup(), tip = G(SI_FURYSQUALITYOFLIFE_HE_MOVES_TIP),
            onPick = function(v) S().heStripGroup = v; strip.Fill() end })
    end
end

SetStrip = function(on)
    S().heStrip = on
    if not on then Make() end
    UpdateShown()
end

------------------------------------------------------------------------------
-- Opening, the housing editor, and the house you are in
------------------------------------------------------------------------------
local function OnScene(_, _, newState)
    if newState == SCENE_SHOWN then UpdateShown() end
end

local function OnEditorMode(_, oldMode, newMode)
    if newMode ~= HOUSING_EDITOR_MODE_DISABLED then HE.Watch(true) end
    if S().heWithEditor == false then return end
    if oldMode == HOUSING_EDITOR_MODE_DISABLED and newMode ~= HOUSING_EDITOR_MODE_DISABLED and not wanted then
        if not S().heStrip then Make() end
        wanted, autoOpened = true, true
    elseif newMode == HOUSING_EDITOR_MODE_DISABLED and autoOpened then
        wanted, autoOpened = false, false
    end
    UpdateShown()
end

local function OnPlaced(_, id)
    lastPlaced = id
end

local function House(on)
    if on == houseOn then return end
    houseOn = on
    local E = EVENT_MANAGER
    if on then
        E:RegisterForEvent(NAME, EVENT_HOUSING_EDITOR_MODE_CHANGED, OnEditorMode)
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED, OnPlaced)
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnScene)
    else
        E:UnregisterForEvent(NAME, EVENT_HOUSING_EDITOR_MODE_CHANGED)
        E:UnregisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED)
        SCENE_MANAGER:UnregisterCallback("SceneStateChanged", OnScene)
        HE.Forget()
        HE.Marks.Reset()
        item, lastPlaced = nil, nil
        wanted, autoOpened = false, false
    end
    UpdateShown()
end

-- 2026.12.23.06 (full review A7): going straight from one house to another kept the first
-- house's group, undo history, watch list and marks, because the editor was "on" both times.
-- A change of house turns it off and on again.
local houseKey
local function CheckHouse()
    local key = S().houseEditor and HE.CanEdit() and HE.HouseKey() or nil
    if key ~= houseKey then
        House(false)
        houseKey = key
    end
    House(key ~= nil)
end

function QOL.RefreshHouseEditor()
    local on = S().houseEditor == true
    if on ~= zoneOn then
        zoneOn = on
        if on then
            EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED, CheckHouse)
        else
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED)
        end
    end
    CheckHouse()
end

-- The side panel button shows in houses you own.
function QOL.HouseEditorButtonShown()
    return S().houseEditor == true and GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse()
end

function QOL.ToggleHouseEditor()
    local sv = S()
    if not sv.houseEditor then
        sv.houseEditor = true
        QOL.Msg(G(SI_FURYSQUALITYOFLIFE_HE_TURNED_ON_BY_KEY))
        QOL.RefreshHouseEditor()
    end
    if not HE.CanEdit() then
        QOL.Msg(G(SI_FURYSQUALITYOFLIFE_HE_NOT_HERE))
        return
    end
    HE.Watch(true)
    if not S().heStrip then Make() end
    wanted = not wanted
    autoOpened = false
    UpdateShown()
    if wanted and Showing() then SetGameCameraUIMode(true) end
end

------------------------------------------------------------------------------
-- Keys (Controls > Housing Editor > Fury's Quality of Life): they work in the housing editor,
-- with or without a House editor window on screen.
------------------------------------------------------------------------------
local function Ready()
    if not S().houseEditor then
        QOL.Msg(G(SI_FURYSQUALITYOFLIFE_HE_KEY_OFF))
        return false
    end
    if not houseOn then
        QOL.Msg(G(SI_FURYSQUALITYOFLIFE_HE_NOT_HERE))
        return false
    end
    HE.Watch(true)
    return true
end

-- The item you look at joins the group, or leaves it when it is in. It is also the Item tab's item.
function QOL.HouseEditorPick()
    if not Ready() then return end
    local id = HE.Target()
    if not id then
        Say(G(SI_FURYSQUALITYOFLIFE_HE_LOOK_FIRST))
        return
    end
    local name = HE.Name(id)
    if HE.InGroup(id) then
        HE.Remove(id)
        if item and AreId64sEqual(item, id) then item = nil end
        HE.Marks.Focus(item)
        Say(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_KEY_UNPICKED), name, #HE.group))
    else
        HE.Add(id)
        item = id
        HE.Marks.Focus(id)
        Say(zo_strformat(G(SI_FURYSQUALITYOFLIFE_HE_KEY_PICKED), name, #HE.group))
    end
    if Fill then Fill() end
end

function QOL.HouseEditorSnap()
    if not Ready() then return end
    Snap(HE.Target() or item)
end

function QOL.HouseEditorUndo()
    if not Ready() then return end
    if not HE.Undo(Done) then Say(G(SI_FURYSQUALITYOFLIFE_HE_NOTHING)) end
end

function QOL.HouseEditorNudge(right, forward, up, turn)
    if not Ready() then return end
    Nudge(NudgeList, NudgeGroup(), right, forward, up, turn)
end

function QOL.InitHouseEditor()
    QOL.Theme.Slash(function() QOL.ToggleHouseEditor() end, "/fhouseeditor")
    QOL.RefreshHouseEditor()
end
