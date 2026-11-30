-- Fury's Quality of Life - both bars
-- Idea from Fancy Action Bar+ by Incanus, dack_janiels, nogetrandom and andy.s (credited in the
-- settings, README and ESOUI page). Our own code.
--
-- A movable two-row action bar: the front bar on top, the back bar under it, and an arrow
-- pointing at the bar you are on. The quickslot sits on the left. On the right are both
-- ultimates, the front one on top and the back one under it, each with your ultimate points
-- (green when you have enough for it). Every slot shows how long its effect has left.
-- It only shows: your keys still fire the game's own buttons, so a back-bar skill or the
-- back-bar ultimate needs a bar swap first (the game decides that, not addons). With "Hide the
-- game's action bar" on, ours is the only one you see.

local QOL = FurysQualityOfLife

local UPDATE_NAME = QOL.name .. "ActionBars"
local PREFIX = "FurysQualityOfLife_Bar"
local FIRST = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1   -- the first skill slot (3)
local ULT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1         -- the ultimate slot (8)
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local SIZE = 50
local GAP = 6
local ARROW_W = 34
local NUMBER_SIZE = 18                             -- quickslot count
local ULT_NUMBER_SIZE = zo_round(NUMBER_SIZE * 0.75) -- ultimate points (14)
local ARROW = "EsoUI/Art/Buttons/large_rightArrow_up.dds"

local win, body, arrow
local rows = {}          -- rows[1..2][1..5] skill slots, rows[r].ult the ultimate of that bar
local quick              -- the quickslot

local function Paint(control, color)
    control:SetColor(color:UnpackRGBA())
end

local function Seconds(ms)
    if ms >= 10000 then return string.format("%d", zo_floor(ms / 1000)) end
    return string.format("%.1f", ms / 1000)
end

------------------------------------------------------------------------------
-- Hover tips: our own slots show the tip of the skill under the mouse, the same tip the
-- game's own buttons show.
------------------------------------------------------------------------------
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

------------------------------------------------------------------------------
-- Building the bar
------------------------------------------------------------------------------
local function MakeSlot(name, x, y)
    local T = QOL.Theme
    local slot = {}
    slot.control = WINDOW_MANAGER:CreateControl(name, body, CT_CONTROL)
    slot.control:SetDimensions(SIZE, SIZE)
    slot.control:SetAnchor(TOPLEFT, body, TOPLEFT, x, y)
    slot.frame = T.Rect(name .. "Frame", slot.control, T.EDGE, DL_BACKGROUND, 1)
    slot.frame:SetAnchorFill(slot.control)
    local back = T.Rect(name .. "Back", slot.control, T.VOID, DL_BACKGROUND, 2)
    back:SetAnchor(TOPLEFT, slot.control, TOPLEFT, 2, 2)
    back:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -2, -2)
    slot.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", slot.control, CT_TEXTURE)
    slot.icon:SetAnchor(TOPLEFT, slot.control, TOPLEFT, 3, 3)
    slot.icon:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -3, -3)
    slot.icon:SetDrawLevel(3)
    slot.timer = WINDOW_MANAGER:CreateControl(name .. "Timer", slot.control, CT_LABEL)
    slot.timer:SetFont("$(BOLD_FONT)|22|thick-outline")
    slot.timer:SetAnchor(CENTER, slot.control, CENTER, 0, 0)
    slot.timer:SetDrawLevel(5)
    Paint(slot.timer, T.TEXT)
    -- bottom right number: points on an ultimate, the count on the quickslot
    slot.number = WINDOW_MANAGER:CreateControl(name .. "Number", slot.control, CT_LABEL)
    slot.number:SetFont("$(BOLD_FONT)|" .. NUMBER_SIZE .. "|thick-outline")
    slot.number:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -3, 0)
    slot.number:SetDrawLevel(5)
    slot.control:SetHandler("OnMouseEnter", function() ShowTip(slot) end)
    slot.control:SetHandler("OnMouseExit", HideTip)
    -- the slots take the mouse for their tips, so while "Move the action bar" is on a drag
    -- that starts on a slot moves the whole bar
    slot.control:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and QOL.SV().barMove then
            HideTip()
            win:StartMoving()
        end
    end)
    slot.control:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and QOL.SV().barMove then
            win:StopMovingOrResizing()
            OnMoveStop()
        end
    end)
    return slot
end

-- A key label under a slot, kept up to date by the game when you rebind.
local function KeyLabel(name, slot, action)
    local label = WINDOW_MANAGER:CreateControl(name .. "Key", slot.control, CT_LABEL)
    label:SetFont("$(MEDIUM_FONT)|16|soft-shadow-thick")
    label:SetAnchor(TOP, slot.control, BOTTOM, 0, 2)
    Paint(label, QOL.Theme.SUB)
    ZO_Keybindings_RegisterLabelForBindingUpdate(label, action, false, "GAMEPAD_" .. action)
    return label
end

OnMoveStop = function()
    local sv = QOL.SV()
    local x, y = win:GetCenter()
    local cx = GuiRoot:GetCenter()
    sv.barX, sv.barY = zo_round(x - cx), zo_round(y - GuiRoot:GetBottom())
end

local function Make()
    local skillsX = SIZE + GAP + ARROW_W
    local ultX = skillsX + 5 * (SIZE + GAP) + GAP
    win = WINDOW_MANAGER:CreateTopLevelWindow(PREFIX)
    win:SetDimensions(ultX + SIZE, 2 * SIZE + GAP + 22)
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", OnMoveStop)
    body = WINDOW_MANAGER:CreateControl(PREFIX .. "Body", win, CT_CONTROL)
    body:SetAnchorFill(win)

    quick = MakeSlot(PREFIX .. "Quick", 0, zo_floor((SIZE + GAP) / 2))
    quick.isQuick = true
    quick.key = KeyLabel(PREFIX .. "Quick", quick, "ACTION_BUTTON_9")

    arrow = WINDOW_MANAGER:CreateControl(PREFIX .. "Arrow", body, CT_TEXTURE)
    arrow:SetDimensions(ARROW_W, ARROW_W)
    arrow:SetTexture(ARROW)
    Paint(arrow, QOL.Theme.GOOD)

    for r = 1, 2 do
        local y = (r - 1) * (SIZE + GAP)
        rows[r] = { y = y }
        for i = 1, 5 do
            local slot = MakeSlot(PREFIX .. r .. "_" .. i, skillsX + (i - 1) * (SIZE + GAP), y)
            if r == 2 then slot.key = KeyLabel(PREFIX .. r .. "_" .. i, slot, "ACTION_BUTTON_" .. (FIRST + i - 1)) end
            slot.index, slot.bar = FIRST + i - 1, BARS[r]
            rows[r][i] = slot
        end
        rows[r].ult = MakeSlot(PREFIX .. r .. "_Ult", ultX, y)
        rows[r].ult.index, rows[r].ult.bar = ULT, BARS[r]
    end
    -- the points on the two ultimates are 75% of the normal number size
    for r = 1, 2 do rows[r].ult.number:SetFont("$(BOLD_FONT)|" .. ULT_NUMBER_SIZE .. "|thick-outline") end
    rows[2].ult.key = KeyLabel(PREFIX .. "2_Ult", rows[2].ult, "ACTION_BUTTON_" .. ULT)

    QOL.Theme.Tip(win, "Fury's Quality of Life: both bars. Turn \"Move the action bar\" off in the settings when it is where you want it.")
    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    body:SetHidden(true)
end

------------------------------------------------------------------------------
-- Keeping it up to date
------------------------------------------------------------------------------
local function ShowTimer(slot, ms)
    if ms and ms > 0 then
        slot.timer:SetText(Seconds(ms))
        slot.timer:SetHidden(false)
    else
        slot.timer:SetHidden(true)
    end
end

-- Can this slot be used right now? The same test the game's own buttons use: not enough
-- magicka/stamina, no target, out of range and the like. On the bar you are not on only the
-- cost counts (the rest would say "no" for every skill there). An ultimate short only on
-- points stays bright, like the game's own; its frame shows when it is ready.
local function Unusable(index, bar, active, isUltimate)
    local cost = ActionSlotHasCostFailure(index, bar)
    if not active then return cost and not isUltimate end
    if ActionSlotHasNonCostStateFailure(index, bar) then return true end
    return cost and not isUltimate
end

local function ShowIcon(slot, texture, active, unusable)
    if texture and texture ~= "" then
        slot.icon:SetTexture(texture)
        slot.icon:SetHidden(false)
    else
        slot.icon:SetHidden(true)
    end
    -- Brightness is set with the icon's color only: SetColor also sets the alpha, so dimming
    -- with SetAlpha was undone by it. The bar you are not on is always dimmed and greyed;
    -- unusable is darkened the way the game's own bar shows it; both together darker still.
    -- Timers and points stay bright: they are separate labels.
    local dim = not active
    local shade = 1
    if unusable then shade = 0.5 end
    if dim then shade = shade * 0.45 end
    slot.icon:SetColor(shade, shade, shade, 1)
    slot.icon:SetDesaturation(dim and 0.7 or 0)
end

local function RefreshSkills(r, bar, active)
    for i = 1, 5 do
        local slot = rows[r][i]
        local index = FIRST + i - 1
        local used = IsSlotUsed(index, bar)
        ShowIcon(slot, used and GetSlotTexture(index, bar) or nil, active, used and Unusable(index, bar, active, false))
        ShowTimer(slot, used and GetActionSlotEffectTimeRemaining(index, bar) or 0)
        -- the crux count on skills that use crux (Crux.lua), else nothing
        local abilityId = 0
        if used and GetSlotType(index, bar) == ACTION_TYPE_ABILITY then abilityId = GetSlotBoundId(index, bar) end
        QOL.ShowCrux(slot.number, abilityId)
    end
end

local function RefreshUltimate(r, bar, active, power)
    local T = QOL.Theme
    local sv = QOL.SV()
    local slot = rows[r].ult
    local used = IsSlotUsed(ULT, bar)
    local cost = used and GetSlotAbilityCost(ULT, COMBAT_MECHANIC_FLAGS_ULTIMATE, bar) or 0
    ShowIcon(slot, used and GetSlotTexture(ULT, bar) or nil, active, used and Unusable(ULT, bar, active, true))
    ShowTimer(slot, used and GetActionSlotEffectTimeRemaining(ULT, bar) or 0)
    local ready = used and cost > 0 and power >= cost
    Paint(slot.frame, ready and T.GOOD or T.EDGE)
    if used and sv.barUltPoints then
        slot.number:SetText(sv.barUltCost and (power .. "/" .. cost) or tostring(power))
        if ready then
            Paint(slot.number, T.GOOD)
        elseif cost > 0 and power >= cost * 0.9 then
            Paint(slot.number, T.WARN)
        else
            Paint(slot.number, T.BAD)
        end
        slot.number:SetHidden(false)
    else
        slot.number:SetHidden(true)
    end
end

local function RefreshQuickslot()
    local T = QOL.Theme
    local index = GetCurrentQuickslot()
    local wheel = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local used = index and IsSlotUsed(index, wheel)
    local empty = used and (GetSlotItemCount(index, wheel) or 0) == 0
    ShowIcon(quick, used and GetSlotTexture(index, wheel) or nil, true, empty)
    if used then
        local remain = GetSlotCooldownInfo(index, wheel)
        ShowTimer(quick, remain)
        local count = GetSlotItemCount(index, wheel)
        quick.number:SetText(count or "")
        quick.number:SetHidden(not count or count == 0)
        Paint(quick.number, T.TEXT)
    else
        ShowTimer(quick, 0)
        quick.number:SetHidden(true)
    end
end

-- The game's own buttons, so a hidden game bar can't show its hover tips through ours.
local function GameButtons()
    local list = {}
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for index = FIRST, ULT do
            local button = ZO_ActionBar_GetButton(index, bar)
            if button then list[#list + 1] = button end
        end
    end
    local quickButton = ZO_ActionBar_GetButton(nil, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    if quickButton then list[#list + 1] = quickButton end
    return list
end

-- Every part of the game's bar that answers the mouse (skill buttons, the weapon swap button
-- and the rest), remembered the first time so they can be given back as they were.
local gameMouse = {}

local function SetGameMouse(control, hide)
    -- some of the game's bar parts have empty child slots, so skip those
    if not control then return end
    if gameMouse[control] == nil then gameMouse[control] = control:IsMouseEnabled() end
    if gameMouse[control] then control:SetMouseEnabled(not hide) end
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child then SetGameMouse(child, hide) end
    end
end

local function HideGameBar(hide)
    -- the game fades its own bar in and out, so this is set again on every refresh
    ZO_ActionBar1:SetAlpha(hide and 0 or 1)
    -- invisible parts still answer the mouse (and show their tips through ours)
    SetGameMouse(ZO_ActionBar1, hide)
    for _, button in ipairs(GameButtons()) do
        if button.button then SetGameMouse(button.button, hide) end
    end
end

local function Refresh()
    if not body or body:IsHidden() then return end
    local sv = QOL.SV()
    local power = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE) or 0
    local current = GetActiveHotbarCategory()
    local activeRow = nil
    for r, bar in ipairs(BARS) do
        local active = bar == current
        if active then activeRow = r end
        RefreshSkills(r, bar, active)
        RefreshUltimate(r, bar, active, power)
    end
    -- the arrow points at the bar you are on (none on a special bar, such as werewolf)
    if activeRow then
        arrow:ClearAnchors()
        arrow:SetAnchor(LEFT, body, TOPLEFT, SIZE + GAP - 2, rows[activeRow].y + SIZE / 2)
        arrow:SetHidden(false)
    else
        arrow:SetHidden(true)
    end
    RefreshQuickslot()
    if sv.barHideGame then HideGameBar(true) end
end

local gameBarHidden = false

function QOL.RefreshActionBars()
    local sv = QOL.SV()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    -- give the game's bar back once we no longer hide it
    if gameBarHidden and not (sv.barWidget and sv.barHideGame) then
        HideGameBar(false)
        gameBarHidden = false
    end
    if not sv.barWidget then
        if body then
            body:SetHidden(true)
            win:SetMouseEnabled(false)
        end
        return
    end
    if not win then Make() end
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, BOTTOM, sv.barX, sv.barY)
    win:SetScale((sv.barScale or 100) / 100)
    win:SetMovable(sv.barMove)
    win:SetMouseEnabled(sv.barMove)
    -- hover tips on our slots, always (while moving, a drag on a slot moves the bar)
    quick.control:SetMouseEnabled(true)
    for r = 1, 2 do
        for i = 1, 5 do rows[r][i].control:SetMouseEnabled(true) end
        rows[r].ult.control:SetMouseEnabled(true)
    end
    body:SetHidden(false)
    quick.control:SetHidden(not sv.barQuickslot)
    -- the game shows and hides key labels itself when you rebind, so ours fade instead
    local keyAlpha = sv.barKeys and 1 or 0
    quick.key:SetAlpha(keyAlpha)
    for i = 1, 5 do rows[2][i].key:SetAlpha(keyAlpha) end
    rows[2].ult.key:SetAlpha(keyAlpha)
    gameBarHidden = sv.barHideGame
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 100, Refresh)
    Refresh()
end

function QOL.InitActionBars()
    QOL.RefreshActionBars()
end
