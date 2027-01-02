-- Fury's Quality of Life - both bars. Idea from Fancy Action Bar+ by Incanus, dack_janiels,
-- nogetrandom and andy.s (credited in the settings, README and ESOUI page). Our own code. A movable
-- two-row action bar: the front bar on top, the back bar under it, and an arrow pointing at the bar
-- you are on. The quickslot sits on the left.

local QOL = FurysQualityOfLife
QOL.barsInner = {}   -- what the Both bars files share
local I = QOL.barsInner
local PREFIX = "FurysQualityOfLife_Bar"
local FIRST = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1   -- the first skill slot (3)
local ULT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1         -- the ultimate slot (8)
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local SIZE = 50
local GAP = 6
local ARROW_W = 34
local NUMBER_SIZE = 18                             -- quickslot count
local COST_SIZE = 16                               -- the cost on each ultimate
local FILL_EDGE_H = 2                              -- the bright line at the top of the fill
local FILL_EDGE_COLOR = ZO_ColorDef:New(1, 0.93, 0.8, 0.9)
local PILL_COLOR = ZO_ColorDef:New(0.03, 0.02, 0.05, 0.72)   -- behind the timer in the Bright look
local FLASH_ALPHA = 0.6
local PTS_W = 50                                   -- the points column right of the ultimates
local PTS_SIZE = 22                                -- your ultimate points
local PTS_CAPTION_SIZE = 14
local FRAME = 2                                    -- frame width; a ready ultimate gets READY_FRAME
local ARROW = "EsoUI/Art/Buttons/large_rightArrow_up.dds"
local TOGGLE_GOLD = ZO_ColorDef:New(1, 0.83, 0.42, 1)   -- gold, never the green of a ready ultimate
local GLOW = 4                                     -- how far the toggle glow reaches past the slot
-- I.points: your ultimate points, shown once (points.value, points.caption)
local rows = {}          -- rows[1..2][1..5] skill slots, rows[r].ult the ultimate of that bar
-- I.quick: the quickslot

local function Paint(control, color)
    control:SetColor(color:UnpackRGBA())
end

-- Hover tips: our own slots show the tip of the skill under the mouse, the same tip the
-- game's own buttons show.
local shownTip
local OnMoveStop

local function HideTip()
    if shownTip then ClearTooltip(shownTip) end
    shownTip = nil
end

local function ShowTip(slot)
    HideTip()
    if IsInGamepadPreferredMode() then return end
    if slot.isQuick then
        local index = GetCurrentQuickslot()
        local wheel = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
        if not index or GetSlotType(index, wheel) == ACTION_TYPE_NOTHING then return end
        InitializeTooltip(ItemTooltip, slot.control, BOTTOM, 0, -5, TOP)
        ItemTooltip:SetAction(index, wheel)
        shownTip = ItemTooltip
        return
    end
    if not IsSlotUsed(slot.index, slot.bar) then return end
    -- the game's own way (it knows scribed skills too); if it has nothing, the plain skill tip
    local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(slot.bar)
    local slotData = hotbar and hotbar:GetSlotData(slot.index)
    local tooltip = slotData and slotData:GetKeyboardTooltipControl()
    if tooltip then
        InitializeTooltip(tooltip, slot.control, BOTTOM, 0, -5, TOP)
        slotData:SetKeyboardTooltip(tooltip)
        shownTip = tooltip
        return
    end
    local abilityId = GetSlotBoundId(slot.index, slot.bar)
    if not abilityId or abilityId == 0 then return end
    InitializeTooltip(AbilityTooltip, slot.control, BOTTOM, 0, -5, TOP)
    AbilityTooltip:SetAbilityId(abilityId)
    shownTip = AbilityTooltip
end

-- The mouse on a slot, the way the game's own bar does it: drag a skill off or onto a slot, right-click
-- to remove it. The game lets no addon use a skill from a click.
local function CanChangeSlots()
    local reason = GetActionBarLockedReason()
    if reason == ACTION_BAR_LOCKED_REASON_NONE then return true end
    local result = RESPEC_RESULT_ACTIVE_HOTBAR_NOT_RESPECCABLE
    if reason == ACTION_BAR_LOCKED_REASON_COMBAT then result = RESPEC_RESULT_IS_IN_COMBAT end
    ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, GetString("SI_RESPECRESULT", result))
    return false
end

local function HoldsSomething()
    return GetCursorContentType() ~= MOUSE_CONTENT_EMPTY
end

-- No skill moves while you place the bar itself or have locked your skills.
local function SkillsStay()
    local sv = QOL.SV()
    return sv.barMove or sv.barLock
end

local function PickUpSkill(slot)
    if SkillsStay() or HoldsSomething() or not IsSlotUsed(slot.index, slot.bar) then return end
    if ZO_ActionBar_AreActionBarsLocked() or not CanChangeSlots() then return end
    HideTip()
    CallSecureProtected("PickupAction", slot.index, slot.bar)
end

local function DropSkill(slot)
    slot.placeOnUp = false
    if SkillsStay() or not HoldsSomething() or not CanChangeSlots() then return end
    CallSecureProtected("PlaceInActionBar", slot.index, slot.bar)
end

local function ShowSkillMenu(slot)
    local index, bar = slot.index, slot.bar
    if SkillsStay() or not IsSlotUsed(index, bar) or IsActionSlotRestricted(index, bar) then return end
    HideTip()
    ClearMenu()
    AddMenuItem(GetString(SI_ABILITY_ACTION_CLEAR_SLOT), function()
        if CanChangeSlots() then CallSecureProtected("ClearSlot", index, bar) end
    end)
    ShowMenu(slot.control)
end

local function SlotMouseUp(slot, button, upInside)
    if button == MOUSE_BUTTON_INDEX_LEFT and QOL.SV().barMove then
        I.win:StopMovingOrResizing()
        OnMoveStop()
        return
    end
    if slot.isQuick or not upInside then return end
    if button == MOUSE_BUTTON_INDEX_RIGHT then
        ShowSkillMenu(slot)
    elseif button == MOUSE_BUTTON_INDEX_LEFT and slot.placeOnUp then
        DropSkill(slot)
    end
end

-- Building the bar
local function MakeSlot(name, x, y)
    local T = QOL.Theme
    local slot = {}
    slot.control = LibFury.Make(name, I.body, "Control", {
        OnMouseEnter = function() ShowTip(slot) end,
        OnMouseExit = HideTip,
        OnMouseUp = function(_, button, upInside) SlotMouseUp(slot, button, upInside) end,
    })
    slot.control:SetDimensions(SIZE, SIZE)
    slot.control:SetAnchor(TOPLEFT, I.body, TOPLEFT, x, y)
    slot.frame = T.Rect(name .. "Frame", slot.control, T.EDGE, DL_BACKGROUND, 1)
    slot.frame:SetAnchorFill(slot.control)
    local back = T.Rect(name .. "Back", slot.control, T.VOID, DL_BACKGROUND, 2)
    back:SetAnchor(TOPLEFT, slot.control, TOPLEFT, FRAME, FRAME)
    back:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -FRAME, -FRAME)
    slot.back = back
    slot.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", slot.control, CT_TEXTURE)
    slot.icon:SetAnchor(TOPLEFT, slot.control, TOPLEFT, 3, 3)
    slot.icon:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -3, -3)
    slot.icon:SetDrawLevel(3)
    slot.timer = WINDOW_MANAGER:CreateControl(name .. "Timer", slot.control, CT_LABEL)
    slot.timer:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|22|thick-outline"))
    slot.timer:SetAnchor(CENTER, slot.control, CENTER, 0, 0)
    slot.timer:SetDrawLevel(5)
    Paint(slot.timer, T.TEXT)
    -- The dark pill behind the timer for the Bright look; a child of the timer, so it hides with it
    slot.pill = WINDOW_MANAGER:CreateControl(name .. "TimerPill", slot.timer, CT_TEXTURE)
    slot.pill:SetDrawLevel(4)
    slot.pill:SetColor(PILL_COLOR:UnpackRGBA())
    slot.pill:SetAnchor(TOPLEFT, slot.timer, TOPLEFT, -5, 0)
    slot.pill:SetAnchor(BOTTOMRIGHT, slot.timer, BOTTOMRIGHT, 5, 0)
    slot.pill:SetHidden(true)
    -- bottom right number: points on an ultimate, the count on the quickslot
    slot.number = WINDOW_MANAGER:CreateControl(name .. "Number", slot.control, CT_LABEL)
    slot.number:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. NUMBER_SIZE .. "|thick-outline"))
    slot.number:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -3, 0)
    slot.number:SetDrawLevel(5)
    -- the slots take the mouse for their tips, so while you move your windows a drag
    -- that starts on a slot moves the whole bar
    slot.control:SetHandler("OnMouseDown", function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        -- A drop swaps the slot's old skill onto the cursor. Only a press that began with something
        -- on the cursor may place on release, or that release would put the old skill back.
        slot.placeOnUp = HoldsSomething()
        if QOL.SV().barMove then
            HideTip()
            I.win:StartMoving()
        end
    end)
    return slot
end

local function TakeSkills(slot)
    slot.control:SetHandler("OnDragStart", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then PickUpSkill(slot) end
    end)
    slot.control:SetHandler("OnReceiveDrag", function() DropSkill(slot) end)
end

-- A key label under a slot, kept up to date by the game when you rebind.
local function KeyLabel(name, slot, action)
    local label = WINDOW_MANAGER:CreateControl(name .. "Key", slot.control, CT_LABEL)
    label:SetFont(QOL.Theme.Font(LibFury.FONT_16_THICK))
    label:SetAnchor(TOP, slot.control, BOTTOM, 0, 2)
    Paint(label, QOL.Theme.SUB)
    ZO_Keybindings_RegisterLabelForBindingUpdate(label, action, false, "GAMEPAD_" .. action)
    return label
end

OnMoveStop = function()
    local sv = QOL.SV()
    local x, y = I.win:GetCenter()
    local cx = GuiRoot:GetCenter()
    sv.barX, sv.barY = zo_round(x - cx - PTS_W / 2), zo_round(y - GuiRoot:GetBottom())
end

-- The quickslot, the arrow, and five skills and an ultimate for each bar.
local function MakeSlots(skillsX, ultX)
    I.quick = MakeSlot(PREFIX .. "Quick", 0, zo_floor((SIZE + GAP) / 2))
    I.quick.isQuick = true
    I.quick.key = KeyLabel(PREFIX .. "Quick", I.quick, "ACTION_BUTTON_9")

    I.arrow = WINDOW_MANAGER:CreateControl(PREFIX .. "Arrow", I.body, CT_TEXTURE)
    I.arrow:SetDimensions(ARROW_W, ARROW_W)
    I.arrow:SetTexture(ARROW)
    Paint(I.arrow, QOL.Theme.GOOD)

    for r = 1, 2 do
        local y = (r - 1) * (SIZE + GAP)
        rows[r] = { y = y }
        for i = 1, 5 do
            local slot = MakeSlot(PREFIX .. r .. "_" .. i, skillsX + (i - 1) * (SIZE + GAP), y)
            if r == 2 then
                slot.key = KeyLabel(PREFIX .. r .. "_" .. i, slot, "ACTION_BUTTON_" .. (FIRST + i - 1))
            end
            slot.index, slot.bar = FIRST + i - 1, BARS[r]
            rows[r][i] = slot
            TakeSkills(slot)
        end
        rows[r].ult = MakeSlot(PREFIX .. r .. "_Ult", ultX, y)
        rows[r].ult.index, rows[r].ult.bar = ULT, BARS[r]
        TakeSkills(rows[r].ult)
    end
end

-- What sits over the slots: the fill and flash of an ultimate and the quickslot, the glow of a toggle that is
-- on, and your ultimate points.
local function MakeFillsAndPoints(ultX)
    -- No dark strip under the cost any more; the number's thick outline keeps it readable over bright
    -- art.
    local T = QOL.Theme
    local function MakeFill(slot, name)
        -- made like the icon (same draw layer), one level above it and under the number
        slot.shade = WINDOW_MANAGER:CreateControl(name .. "Shade", slot.control, CT_TEXTURE)
        slot.shade:SetDrawLevel(4)
        local pr, pg, pb = T.VOID:UnpackRGBA()
        slot.shade:SetColor(pr, pg, pb, 0.7)
        slot.shade:SetAnchor(TOPLEFT, slot.icon, TOPLEFT, 0, 0)
        slot.shade:SetAnchor(TOPRIGHT, slot.icon, TOPRIGHT, 0, 0)
        slot.shade:SetHidden(true)
        slot.fillEdge = WINDOW_MANAGER:CreateControl(name .. "FillEdge", slot.control, CT_TEXTURE)
        slot.fillEdge:SetDrawLevel(4)
        slot.fillEdge:SetColor(FILL_EDGE_COLOR:UnpackRGBA())
        slot.fillEdge:SetHeight(FILL_EDGE_H)
        slot.fillEdge:SetHidden(true)
        -- A white flash over the icon for a second when it fills up (ready)
        slot.flash = WINDOW_MANAGER:CreateControl(name .. "Flash", slot.control, CT_TEXTURE)
        slot.flash:SetDrawLevel(4)
        slot.flash:SetAnchorFill(slot.icon)
        slot.flash:SetColor(1, 1, 1, FLASH_ALPHA)
        slot.flash:SetHidden(true)
        slot.inset = 3   -- the icon's inset in MakeSlot; SetFrameWidth changes it on ultimates
        slot.number:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. COST_SIZE .. "|thick-outline"))
        slot.number:ClearAnchors()
        slot.number:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -FRAME - 2, 0)
    end
    for r = 1, 2 do
        MakeFill(rows[r].ult, PREFIX .. r .. "_Ult")
        rows[r].ult.loopName = PREFIX .. r .. "_UltReadyLoop"
    end
    -- A toggle that is on: gold glow around the slot (behind its frame) and the game's own gold swirl
    -- over the icon (made when first needed). Only the five skills of each bar.
    for r = 1, 2 do
        for i = 1, 5 do
            local slot, name = rows[r][i], PREFIX .. r .. "_" .. i
            slot.glow = T.Rect(name .. "Glow", slot.control, TOGGLE_GOLD, DL_BACKGROUND, 0)
            slot.glow:SetAlpha(0.4)
            slot.glow:SetAnchor(TOPLEFT, slot.control, TOPLEFT, -GLOW, -GLOW)
            slot.glow:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, GLOW, GLOW)
            slot.glow:SetHidden(true)
            slot.loopName = name .. "Toggled"
        end
    end
    MakeFill(I.quick, PREFIX .. "Quick")
    -- your points once, centered between the two ultimates, with "points" under it
    I.points = {}
    I.points.value = WINDOW_MANAGER:CreateControl(PREFIX .. "Points", I.body, CT_LABEL)
    I.points.value:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. PTS_SIZE .. "|thick-outline"))
    I.points.value:SetAnchor(BOTTOM, I.body, TOPLEFT, ultX + SIZE + PTS_W / 2, SIZE + GAP / 2)
    Paint(I.points.value, T.TEXT)
    I.points.caption = WINDOW_MANAGER:CreateControl(PREFIX .. "PointsCaption", I.body, CT_LABEL)
    I.points.caption:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. PTS_CAPTION_SIZE .. "|soft-shadow-thick"))
    I.points.caption:SetAnchor(TOP, I.points.value, BOTTOM, 0, 0)
    I.points.caption:SetText(GetString(SI_FURYSQUALITYOFLIFE_POINTS_CAPTION))
    Paint(I.points.caption, T.SUB)
    rows[2].ult.key = KeyLabel(PREFIX .. "2_Ult", rows[2].ult, "ACTION_BUTTON_" .. ULT)
end

local function Make()
    local skillsX = SIZE + GAP + ARROW_W
    local ultX = skillsX + 5 * (SIZE + GAP) + GAP
    I.win = WINDOW_MANAGER:CreateTopLevelWindow(PREFIX)
    I.win:SetDimensions(ultX + SIZE + PTS_W, 2 * SIZE + GAP + 22)
    I.win:SetClampedToScreen(true)
    I.win:SetHandler("OnMoveStop", OnMoveStop)
    I.body = WINDOW_MANAGER:CreateControl(PREFIX .. "Body", I.win, CT_CONTROL)
    I.body:SetAnchorFill(I.win)
    MakeSlots(skillsX, ultX)
    MakeFillsAndPoints(ultX)

    -- While it is unlocked, the shared "Unlocked: drag to move" frame (LibFury, T.Hud)
    local moveBox = WINDOW_MANAGER:CreateControl(PREFIX .. "MoveBox", I.body, CT_CONTROL)
    moveBox:SetAnchor(TOPLEFT, I.body, TOPLEFT, -4, -4)
    moveBox:SetAnchor(BOTTOMRIGHT, I.body, BOTTOMRIGHT, 4, 4)
    I.hud = QOL.Theme.Hud(PREFIX, moveBox)
    QOL.Theme.Tip(I.win, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_BOTH))
    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(I.win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    I.body:SetHidden(true)
end

I.FIRST, I.ULT, I.BARS, I.SIZE, I.GAP, I.FILL_EDGE_H, I.FLASH_ALPHA = FIRST, ULT, BARS, SIZE, GAP, FILL_EDGE_H, FLASH_ALPHA
I.PTS_W, I.FRAME, I.TOGGLE_GOLD, I.rows, I.Paint, I.Make = PTS_W, FRAME, TOGGLE_GOLD, rows, Paint, Make
