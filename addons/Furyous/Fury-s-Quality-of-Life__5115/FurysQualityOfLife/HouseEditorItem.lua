-- Fury's Quality of Life - House editor, Item tab: one item with its exact numbers, nudges, copy and
-- paste of its spot, and Snap.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local Btn, Label, Num, Row = U.Btn, U.Label, U.Num, U.Row
local Say, Start, Status = U.Say, U.Start, U.Status

local NAME = U.NAME
local FIELDS = { "x", "y", "z", "p", "yw", "r" }
local PLACES, ANGLES = { "x", "y", "z" }, { "p", "yw", "r" }
local FIELD_NAMES = {
    x = SI_FURYSQUALITYOFLIFE_HE_X, y = SI_FURYSQUALITYOFLIFE_HE_Y, z = SI_FURYSQUALITYOFLIFE_HE_Z,
    p = SI_FURYSQUALITYOFLIFE_HE_PITCH, yw = SI_FURYSQUALITYOFLIFE_HE_YAW, r = SI_FURYSQUALITYOFLIFE_HE_ROLL,
}

local copied   -- the spot Copy kept

local function FillItem()
    local tab = U.win.tabs.item
    if U.item and not HE.Placed(U.item) then
        U.item = nil
        HE.Marks.Focus(nil)
    end
    local T = QOL.Theme
    if not U.item then
        tab.name:SetFont(T.Font(T.FONT_BODY))
        tab.name:SetColor(T.SUB:UnpackRGBA())
        tab.name:SetText(Text(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
        for _, f in ipairs(FIELDS) do tab.boxes[f]:SetText("") end
        return
    end
    tab.name:SetFont(T.Font(T.FONT_TITLE))
    tab.name:SetColor(T.TEXT:UnpackRGBA())
    tab.name:SetText(HE.Name(U.item))
    local spot = HE.Spot(U.item)
    for _, f in ipairs(PLACES) do tab.boxes[f]:SetText(tostring(zo_round(spot[f]))) end
    for _, f in ipairs(ANGLES) do
        -- check-ok decimal-marks: the box is read back with tonumber
        tab.boxes[f]:SetText(string.format("%.1f", math.deg(spot[f]) % 360))
    end
end

-- True when an item is picked; says so when none is.
local function HasItem()
    if U.item then return true end
    Status(Text(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
    return false
end

local function ApplyItem()
    if not HasItem() then return end
    local boxes = U.win.tabs.item.boxes
    local spot = HE.Spot(U.item)
    for _, f in ipairs(PLACES) do spot[f] = tonumber(boxes[f]:GetText()) or spot[f] end
    for _, f in ipairs(ANGLES) do
        local degrees = tonumber(boxes[f]:GetText())
        if degrees then spot[f] = math.rad(degrees) end
    end
    Start({ spot })
end

local function Straighten()
    if not HasItem() then return end
    local spot = HE.Spot(U.item)
    spot.p, spot.r = 0, 0
    Start({ spot })
end

local function CopySpot()
    if not HasItem() then return end
    copied = HE.Spot(U.item)
    Status(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPIED), HE.Name(U.item)))
end

local function PasteSpot()
    if not HasItem() then return end
    if not copied then
        Status(Text(SI_FURYSQUALITYOFLIFE_HE_NOTHING_COPIED))
        return
    end
    Start({ { id = U.item, x = copied.x, y = copied.y, z = copied.z, p = copied.p, yw = copied.yw, r = copied.r } })
end

function U.PickItem(id)
    if not id then
        Say(Text(SI_FURYSQUALITYOFLIFE_HE_LOOK_FIRST))
        return
    end
    U.item = id
    Status("")
    HE.Marks.Focus(id)
    if U.win then FillItem() end
end
local PickItem = U.PickItem

local function ClearItem()
    U.item = nil
    Status("")
    HE.Marks.Focus(nil)
    FillItem()
end

-- Each press closes one gap, so the line says whether another press would move the item again.
local function Snapped(id)
    return function(moved, failed, missing)
        if moved == 0 or failed > 0 or missing > 0 then
            U.Done(moved, failed, missing)
            return
        end
        U.Changed()
        Say(Text(HE.SnapMove(id) and SI_FURYSQUALITYOFLIFE_HE_SNAP_NEXT or SI_FURYSQUALITYOFLIFE_HE_SNAP_LAST))
    end
end

function U.Snap(id)
    if not id then
        Say(Text(SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
        return
    end
    local move = HE.SnapMove(id)
    if not move then
        Say(Text(SI_FURYSQUALITYOFLIFE_HE_SNAP_NONE))
        return
    end
    Start({ move }, false, Snapped(id))
end

-- What the page looks like
local function MakePicking(tab, p)
    local T = QOL.Theme
    local look = Btn(NAME .. "ItemLook", p, Text(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK), Text(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK_TIP),
        function() PickItem(HE.Target()) end)
    local last = Btn(NAME .. "ItemLast", p, Text(SI_FURYSQUALITYOFLIFE_HE_PICK_LAST), Text(SI_FURYSQUALITYOFLIFE_HE_PICK_LAST_TIP),
        function() PickItem(HE.Placed(U.lastPlaced) and U.lastPlaced or nil) end)
    local clear = Btn(NAME .. "ItemClear", p, Text(SI_FURYSQUALITYOFLIFE_HE_CLEAR_ITEM), Text(SI_FURYSQUALITYOFLIFE_HE_CLEAR_ITEM_TIP),
        ClearItem)
    Row(p, 0, 0, look, last, clear)
    tab.name = U.WideLabel(NAME .. "ItemName", p, 42, T.FONT_TITLE, T.TEXT)
    -- This line is one line, always. A name that is too long ends in "..."; the sentence is written in
    -- the small text font.
    tab.name:SetMaxLineCount(1)
    tab.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
end

local function MakeNumberLine(tab, p, fields, y, tip)
    local T = QOL.Theme
    local controls = {}
    for _, f in ipairs(fields) do
        controls[#controls + 1] = Label(NAME .. "ItemL" .. f, p, T.FONT_BODY, T.SUB, Text(FIELD_NAMES[f]))
        tab.boxes[f] = Num(NAME .. "ItemN" .. f, p, 96, tip)
        controls[#controls + 1] = tab.boxes[f]
    end
    Row(p, 0, y, unpack(controls))
end

local function MakeNumbers(tab, p)
    tab.boxes = {}
    MakeNumberLine(tab, p, PLACES, 86, Text(SI_FURYSQUALITYOFLIFE_HE_XYZ_TIP))
    MakeNumberLine(tab, p, ANGLES, 124, Text(SI_FURYSQUALITYOFLIFE_HE_TURNS_TIP))
    local apply = Btn(NAME .. "ItemApply", p, Text(SI_FURYSQUALITYOFLIFE_HE_APPLY), Text(SI_FURYSQUALITYOFLIFE_HE_APPLY_TIP), ApplyItem)
    local read = Btn(NAME .. "ItemRead", p, Text(SI_FURYSQUALITYOFLIFE_HE_READ), Text(SI_FURYSQUALITYOFLIFE_HE_READ_TIP), FillItem)
    local level = Btn(NAME .. "ItemLevel", p, Text(SI_FURYSQUALITYOFLIFE_HE_STRAIGHT), Text(SI_FURYSQUALITYOFLIFE_HE_STRAIGHT_TIP),
        Straighten)
    Row(p, 0, 166, apply, read, level)
end

local function MakeSpotButtons(p)
    local copy = Btn(NAME .. "ItemCopy", p, Text(SI_FURYSQUALITYOFLIFE_HE_COPY), Text(SI_FURYSQUALITYOFLIFE_HE_COPY_TIP), CopySpot)
    local paste = Btn(NAME .. "ItemPaste", p, Text(SI_FURYSQUALITYOFLIFE_HE_PASTE), Text(SI_FURYSQUALITYOFLIFE_HE_PASTE_TIP), PasteSpot)
    local snap = Btn(NAME .. "ItemSnap", p, Text(SI_FURYSQUALITYOFLIFE_HE_SNAP), Text(SI_FURYSQUALITYOFLIFE_HE_SNAP_TIP),
        function() U.Snap(U.item) end)
    Row(p, 0, 352, copy, paste, snap)
end

function U.makers.item(tab)
    local T = QOL.Theme
    local p = tab.control
    MakePicking(tab, p)
    MakeNumbers(tab, p)
    tab.pad = U.NudgePad(NAME .. "ItemPad", p, 222, function() return U.item and { U.item } or {} end, function() return false end)
    MakeSpotButtons(p)
    U.WideLabel(NAME .. "ItemHint", p, 400, T.FONT_SMALL, T.MUTED, Text(SI_FURYSQUALITYOFLIFE_HE_ITEM_HINT))
    tab.Fill = FillItem
end
