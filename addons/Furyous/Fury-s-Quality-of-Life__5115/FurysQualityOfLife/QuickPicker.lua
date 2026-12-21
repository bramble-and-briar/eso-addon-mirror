-- Fury's Quality of Life - Quickslot picker (2026.12.14.10)
-- Idea from Kyzderp's Derps by Kyzeragon (quickslot keys) in the look Albert liked from Bandits
-- User Interface by secretrob and Hoft ("little stacked boxes of everything you had on your wheel
-- and you could click on the box you wanted"); both credited on the ESOUI page only. Our own code.
--
-- Small boxes on the game screen, one for each slot of your quickslot wheel, with the item's icon
-- and count. The current quickslot has a violet frame. Click a box to make it your quickslot. It
-- only PICKS the slot (the game's own SetCurrentQuickslot); you still use it with your own key, so
-- it never uses an item for you. Clicking needs the mouse cursor, like the side panel.
-- Off means off: nothing is made or registered until the switch is on.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "QuickPicker"
local PREFIX = "FurysQualityOfLife_QuickPicker"
local WHEEL = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local GAP = 3
local PAD = 4

local piece
local boxes = {}
local listening = false

local function Size()
    return QOL.SV().quickSize or 40
end

local function Across()
    return QOL.SV().quickDirection == "across"
end

-- Only in group dungeons, trials and arenas (its own tick)
local function WantedHere()
    local sv = QOL.SV()
    if not sv.quickInstances then return true end
    local place = QOL.PlaceSwitch()
    return place == "logDungeons" or place == "logTrials" or place == "logArenas"
end

------------------------------------------------------------------------------
-- The boxes
------------------------------------------------------------------------------
local function MakeBox(slot)
    local T = QOL.Theme
    local name = PREFIX .. "Box" .. slot
    local button = WINDOW_MANAGER:CreateControl(name, piece.body, CT_BUTTON)
    local frame = T.Rect(name .. "Frame", button, T.EDGE, DL_BACKGROUND, 1)
    frame:SetAnchorFill(button)
    local back = T.Rect(name .. "Back", button, T.PANEL, DL_BACKGROUND, 2)
    back:SetAnchor(TOPLEFT, button, TOPLEFT, 1, 1)
    back:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -1, -1)
    local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", button, CT_TEXTURE)
    icon:SetAnchor(TOPLEFT, button, TOPLEFT, 3, 3)
    icon:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -3, -3)
    icon:SetDrawLevel(3)
    local count = WINDOW_MANAGER:CreateControl(name .. "Count", button, CT_LABEL)
    count:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|16|thick-outline"))
    count:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -2, 1)
    count:SetDrawLevel(5)
    T.Paint(count, T.TEXT)
    local box = { slot = slot, control = button, frame = frame, icon = icon, count = count }
    button:SetHandler("OnMouseEnter", function(self)
        T.Paint(frame, T.VIOLET)
        local tip = "|c" .. QOL.Theme.HEX.BLUE .. zo_strformat("<<1>>", GetSlotName(slot, WHEEL)) .. "|r"
        local n = nil
        if GetSlotType(slot, WHEEL) == ACTION_TYPE_ITEM then n = GetSlotItemCount(slot, WHEEL) end
        if n then tip = tip .. "\n" .. zo_strformat(GetString(FURYSQUALITYOFLIFE_N_IN_YOUR_BAG), ZO_CommaDelimitNumber(n)) end
        tip = tip .. GetString(FURYSQUALITYOFLIFE_CLICK_TO_MAKE_IT_YOUR_QUICKSLOT)
        T.ShowTip(self, tip)
    end)
    button:SetHandler("OnMouseExit", function()
        QOL.RefreshQuickPicker()
        T.HideTip()
    end)
    button:SetHandler("OnClicked", function()
        if piece.Moving() then return end
        SetCurrentQuickslot(slot)
        QOL.Theme.BackToGame()
    end)
    piece.DragFrom(button)
    boxes[slot] = box
    return box
end

local function Make()
    piece = QOL.HudPiece(PREFIX, { x = "quickX", y = "quickY", move = "quickMove" }, { BOTTOM, BOTTOM, -330, -120 })
    piece.DragFrom(piece.body)
    for slot = 1, ACTION_BAR_UTILITY_BAR_SIZE do MakeBox(slot) end
    local back = QOL.Theme.Rect(PREFIX .. "Back", piece.body, QOL.Theme.PANEL, DL_BACKGROUND, 0)
    back:SetAnchorFill(piece.body)
    back:SetAlpha(0.55)
end

-- Paints every box and lays out the ones that show, two per line.
local function Paint()
    local T = QOL.Theme
    local sv = QOL.SV()
    local size, across = Size(), Across()
    local current = GetCurrentQuickslot()
    local moving = piece.Moving()
    local shown = 0
    for slot = 1, ACTION_BAR_UTILITY_BAR_SIZE do
        local box = boxes[slot]
        local used = IsSlotUsed(slot, WHEEL)
        local show = used or (not sv.quickHideEmpty) or moving
        box.control:SetHidden(not show)
        if show then
            -- Two boxes per line: down = 2 wide, across = 2 tall.
            local along = zo_floor(shown / 2) * (size + GAP) + PAD
            local side = (shown % 2) * (size + GAP) + PAD
            box.control:SetDimensions(size, size)
            box.control:ClearAnchors()
            if across then
                box.control:SetAnchor(TOPLEFT, piece.body, TOPLEFT, along, side)
            else
                box.control:SetAnchor(TOPLEFT, piece.body, TOPLEFT, side, along)
            end
            shown = shown + 1
            box.icon:SetHidden(not used)
            if used then box.icon:SetTexture(GetSlotTexture(slot, WHEEL)) end
            local isItem = used and GetSlotType(slot, WHEEL) == ACTION_TYPE_ITEM
            local n = nil
            if isItem then n = GetSlotItemCount(slot, WHEEL) end
            box.count:SetText(n and n > 0 and tostring(n) or "")
            box.icon:SetDesaturation((isItem and n == 0) and 1 or 0)
            box.control:SetAlpha(used and 1 or 0.4)
            local isCurrent = used and slot == current
            T.Paint(box.frame, isCurrent and T.VIOLET or T.EDGE)
            box.frame:ClearAnchors()
            local grow = isCurrent and 2 or 0
            box.frame:SetAnchor(TOPLEFT, box.control, TOPLEFT, -grow, -grow)
            box.frame:SetAnchor(BOTTOMRIGHT, box.control, BOTTOMRIGHT, grow, grow)
        end
    end
    shown = zo_max(shown, 1)
    local lines = zo_ceil(shown / 2)
    local wide = zo_min(shown, 2)
    local long = PAD * 2 + lines * size + (lines - 1) * GAP
    local short = PAD * 2 + wide * size + (wide - 1) * GAP
    if across then piece.win:SetDimensions(long, short) else piece.win:SetDimensions(short, long) end
end

------------------------------------------------------------------------------
-- Events (only while it is on)
------------------------------------------------------------------------------
local function Later()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Later")
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Later", 200, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Later")
        QOL.RefreshQuickPicker()
    end)
end

local function OnSlot(_, _, category)
    if category == nil or category == WHEEL then Later() end
end

local function Listen(on)
    if on == listening then return end
    listening = on
    local E = EVENT_MANAGER
    if on then
        E:RegisterForEvent(NAME, EVENT_ACTIVE_QUICKSLOT_CHANGED, Later)
        E:RegisterForEvent(NAME, EVENT_HOTBAR_SLOT_UPDATED, OnSlot)
        E:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, Later)
        E:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Later)
        E:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    else
        E:UnregisterForEvent(NAME, EVENT_ACTIVE_QUICKSLOT_CHANGED)
        E:UnregisterForEvent(NAME, EVENT_HOTBAR_SLOT_UPDATED)
        E:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        E:UnregisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        E:UnregisterForUpdate(NAME .. "Later")
    end
end

function QOL.RefreshQuickPicker()
    local sv = QOL.SV()
    Listen(sv.quickPicker)
    if not sv.quickPicker then
        if piece then piece.Show(false) end
        return
    end
    if not piece then Make() end
    piece.Place()
    piece.body:SetMouseEnabled(piece.Moving())
    Paint()
    piece.Show(piece.Moving() or WantedHere())
end

function QOL.InitQuickPicker()
    if QOL.SV().quickPicker then QOL.RefreshQuickPicker() end
end
