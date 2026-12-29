BackBarUltimateReadyTracker = BackBarUltimateReadyTracker or {}
BackBarUltimateReadyTracker.name = "BackBarUltimateReadyTracker"
BackBarUltimateReadyTracker.isReady = false
BackBarUltimateReadyTracker.isBackBar = false
BackBarUltimateReadyTracker.currentUltimate = 0
BackBarUltimateReadyTracker.initialized = false

local FALLBACK_SLOT_SIZE = 64
local ULTIMATE_SLOT_INDEX = 8
local BORDER_INSET = 1

local defaults = {
    x = 1470,
    y = 1370,
    isLocked = false,
    enteredNumber = nil,
}

-- Colors in RGBA (0 to 1)
local COLOR_TRANSPARENT = { 0, 0, 0, 0 }
local COLOR_BLACK = { 0, 0, 0, 1 }
local COLOR_GREEN_FILL = { 0, 1, 0, 0.85 }
local COLOR_BORDER_BLACK = { 0, 0, 0, 1 }
local COLOR_BORDER_UNLOCKED = { 1, 1, 1, 1 }
local COLOR_TEXT_WHITE = { 1, 1, 1, 1 }

local function SafeSetCenterColor(bg, rgba)
    if bg and bg.SetCenterColor then
        pcall(bg.SetCenterColor, bg, rgba[1], rgba[2], rgba[3], rgba[4])
    end
end

local function SafeSetEdgeColor(bg, rgba)
    if bg and bg.SetEdgeColor then
        pcall(bg.SetEdgeColor, bg, rgba[1], rgba[2], rgba[3], rgba[4])
    end
end

local function SafeSetColor(label, rgba)
    if label and label.SetColor then
        pcall(label.SetColor, label, rgba[1], rgba[2], rgba[3], rgba[4])
    end
end

local function SafeGetSlotAbilityCost(slotIndex)
    if type(GetSlotAbilityCost) ~= "function" then
        return nil
    end

    local ok, cost = pcall(GetSlotAbilityCost, slotIndex)
    if ok and type(cost) == "number" and cost > 0 then
        return cost
    end

    return nil
end

local function SafeGetUltimatePower()
    if type(GetUnitPower) ~= "function" or POWERTYPE_ULTIMATE == nil then
        return 0
    end

    local ok, current = pcall(GetUnitPower, "player", POWERTYPE_ULTIMATE)
    if ok and type(current) == "number" then
        return current
    end

    return 0
end

local function IsCurrentlyBackBar()
    if type(GetActiveHotbarCategory) == "function" and HOTBAR_CATEGORY_BACKUP ~= nil then
        local ok, category = pcall(GetActiveHotbarCategory)
        if ok and category ~= nil then
            return category == HOTBAR_CATEGORY_BACKUP
        end
    end

    return false
end

local function Clamp01(value)
    if type(value) ~= "number" or value ~= value then
        return 0
    end
    if value < 0 then
        return 0
    end
    if value > 1 then
        return 1
    end
    return value
end

function BackBarUltimateReadyTracker.ApplyOverlayLayer()
    local control = BBURT_Indicator
    if not control then
        return
    end

    if control.SetDrawTier and DT_HIGH ~= nil then
        pcall(control.SetDrawTier, control, DT_HIGH)
    end
    if control.SetDrawLayer and DL_OVERLAY ~= nil then
        pcall(control.SetDrawLayer, control, DL_OVERLAY)
    end
    if control.SetDrawLevel then
        pcall(control.SetDrawLevel, control, 10)
    end
    if control.SetAlpha then
        pcall(control.SetAlpha, control, 1)
    end

    local bg = BBURT_IndicatorBG
    local fill = BBURT_IndicatorFill
    local label = BBURT_IndicatorValue

    if bg then
        if bg.SetDrawLayer and DL_CONTROLS ~= nil then
            pcall(bg.SetDrawLayer, bg, DL_CONTROLS)
        end
        if bg.SetDrawLevel then
            pcall(bg.SetDrawLevel, bg, 1)
        end
    end

    if fill then
        if fill.SetDrawLayer and DL_CONTROLS ~= nil then
            pcall(fill.SetDrawLayer, fill, DL_CONTROLS)
        end
        if fill.SetDrawLevel then
            pcall(fill.SetDrawLevel, fill, 2)
        end
    end

    if label then
        if label.SetDrawLayer and DL_OVERLAY ~= nil then
            pcall(label.SetDrawLayer, label, DL_OVERLAY)
        elseif label.SetDrawLayer and DL_CONTROLS ~= nil then
            pcall(label.SetDrawLayer, label, DL_CONTROLS)
        end
        if label.SetDrawLevel then
            pcall(label.SetDrawLevel, label, 20)
        end
        if label.SetAlpha then
            pcall(label.SetAlpha, label, 1)
        end
    end
end

function BackBarUltimateReadyTracker.GetTargetThreshold()
    local saved = BackBarUltimateReadyTracker.savedVars
    local custom = saved and saved.enteredNumber
    if type(custom) == "number" and custom > 0 then
        return custom
    end

    return SafeGetSlotAbilityCost(ULTIMATE_SLOT_INDEX)
end

function BackBarUltimateReadyTracker.UpdateFillBar(ratio)
    local control = BBURT_Indicator
    local fill = BBURT_IndicatorFill
    if not control or not fill then
        return
    end

    if BackBarUltimateReadyTracker.isBackBar then
        if fill.SetHidden then
            pcall(fill.SetHidden, fill, true)
        end
        return
    end

    local clamped = Clamp01(ratio)
    if clamped <= 0 then
        if fill.SetHidden then
            pcall(fill.SetHidden, fill, true)
        end
        return
    end

    local okW, totalW = pcall(control.GetWidth, control)
    local okH, totalH = pcall(control.GetHeight, control)
    local innerW = (okW and type(totalW) == "number" and totalW > BORDER_INSET * 2)
        and (totalW - BORDER_INSET * 2)
        or (FALLBACK_SLOT_SIZE - BORDER_INSET * 2)
    local innerH = (okH and type(totalH) == "number" and totalH > BORDER_INSET * 2)
        and (totalH - BORDER_INSET * 2)
        or (FALLBACK_SLOT_SIZE - BORDER_INSET * 2)

    local fillH = innerH * clamped
    if clamped >= 1 then
        fillH = innerH
    end

    if fill.ClearAnchors and fill.SetAnchor then
        pcall(fill.ClearAnchors, fill)
        pcall(fill.SetAnchor, fill, BOTTOMLEFT, control, BOTTOMLEFT, BORDER_INSET, -BORDER_INSET)
        pcall(fill.SetAnchor, fill, BOTTOMRIGHT, control, BOTTOMRIGHT, -BORDER_INSET, -BORDER_INSET)
    end

    if fill.SetDimensions then
        pcall(fill.SetDimensions, fill, innerW, fillH)
    end

    SafeSetCenterColor(fill, COLOR_GREEN_FILL)

    if fill.SetHidden then
        pcall(fill.SetHidden, fill, false)
    end
end

function BackBarUltimateReadyTracker.SyncSizeToUltimateSlot()
    local control = BBURT_Indicator
    if not control or not control.SetDimensions then
        return
    end

    local width, height = FALLBACK_SLOT_SIZE, FALLBACK_SLOT_SIZE
    local slotControl = _G["ActionButton" .. tostring(ULTIMATE_SLOT_INDEX)]

    if slotControl and slotControl.GetDimensions then
        local ok, w, h = pcall(slotControl.GetDimensions, slotControl)
        if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
            width, height = w, h
        end
    end

    pcall(control.SetDimensions, control, width, height)
    BackBarUltimateReadyTracker.ApplyOverlayLayer()
end

function BackBarUltimateReadyTracker.UpdateValueLabel()
    local label = BBURT_IndicatorValue
    if not label then
        return
    end

    local showOnGreen = (not BackBarUltimateReadyTracker.isBackBar) and BackBarUltimateReadyTracker.isReady
    if showOnGreen then
        SafeSetColor(label, COLOR_TEXT_WHITE)
        if label.SetAlpha then
            pcall(label.SetAlpha, label, 1)
        end
        if label.SetText then
            pcall(label.SetText, label, "FULL")
        end
        if label.SetHidden then
            pcall(label.SetHidden, label, false)
        end
    else
        if label.SetText then
            pcall(label.SetText, label, "")
        end
        if label.SetHidden then
            pcall(label.SetHidden, label, true)
        end
    end
end

function BackBarUltimateReadyTracker.UpdateState()
    local bg = BBURT_IndicatorBG
    if not bg then
        return
    end

    local isBackBar = IsCurrentlyBackBar()
    BackBarUltimateReadyTracker.isBackBar = isBackBar

    local current = SafeGetUltimatePower()
    BackBarUltimateReadyTracker.currentUltimate = current

    local target = BackBarUltimateReadyTracker.GetTargetThreshold()
    local ratio = 0
    if target and target > 0 then
        ratio = Clamp01(current / target)
    end

    local ready = (target ~= nil and current >= target) or false
    BackBarUltimateReadyTracker.isReady = ready

    if isBackBar then
        -- Back-bar: only the thin edge (transparent center, no fill)
        SafeSetCenterColor(bg, COLOR_TRANSPARENT)
        BackBarUltimateReadyTracker.UpdateFillBar(0)
    else
        -- Front-bar: black base with bottom-up green fill up to 100% at target
        SafeSetCenterColor(bg, COLOR_BLACK)
        BackBarUltimateReadyTracker.UpdateFillBar(ratio)
    end

    BackBarUltimateReadyTracker.ApplyOverlayLayer()
    BackBarUltimateReadyTracker.UpdateValueLabel()
end

function BackBarUltimateReadyTracker.UpdateLockState()
    local control = BBURT_Indicator
    local bg = BBURT_IndicatorBG
    local saved = BackBarUltimateReadyTracker.savedVars
    if not control or not saved then
        return
    end

    local isLocked = saved.isLocked and true or false
    saved.isLocked = isLocked

    if control.SetMovable then
        pcall(control.SetMovable, control, not isLocked)
    end

    if isLocked then
        SafeSetEdgeColor(bg, COLOR_BORDER_BLACK)
    else
        SafeSetEdgeColor(bg, COLOR_BORDER_UNLOCKED)
    end
end

function BackBarUltimateReadyTracker.RestorePosition()
    local control = BBURT_Indicator
    local saved = BackBarUltimateReadyTracker.savedVars
    if not control or not saved or not control.ClearAnchors or not control.SetAnchor then
        return
    end

    pcall(control.ClearAnchors, control)
    local x = tonumber(saved.x) or 0
    local y = tonumber(saved.y) or 0

    if x ~= 0 or y ~= 0 then
        pcall(control.SetAnchor, control, TOPLEFT, GuiRoot, TOPLEFT, x, y)
    else
        pcall(control.SetAnchor, control, CENTER, GuiRoot, CENTER, 0, 0)
    end
end

function BackBarUltimateReadyTracker.ResetPosition()
    local saved = BackBarUltimateReadyTracker.savedVars
    if not saved then
        return
    end

    saved.x = 1470
    saved.y = 1370

    BackBarUltimateReadyTracker.RestorePosition()
    BackBarUltimateReadyTracker.SyncSizeToUltimateSlot()
    BackBarUltimateReadyTracker.UpdateState()
end

function BackBarUltimateReadyTracker.OnMoveStop()
    local control = BBURT_Indicator
    local saved = BackBarUltimateReadyTracker.savedVars
    if not control or not saved then
        return
    end

    if control.GetLeft and control.GetTop then
        local okLeft, left = pcall(control.GetLeft, control)
        local okTop, top = pcall(control.GetTop, control)
        if okLeft and okTop and type(left) == "number" and type(top) == "number" then
            saved.x = left
            saved.y = top
        end
    end
end

function BackBarUltimateReadyTracker.ShowInputDialog()
    local dialog = BBURT_InputDialog
    local editBox = BBURT_InputDialogInputBGBox
    local saved = BackBarUltimateReadyTracker.savedVars
    if not dialog or not editBox or not saved then
        return
    end

    local existing = saved.enteredNumber
    if editBox.SetText then
        pcall(editBox.SetText, editBox, type(existing) == "number" and tostring(existing) or "")
    end

    if dialog.SetHidden then
        pcall(dialog.SetHidden, dialog, false)
    end
    if editBox.TakeFocus then
        pcall(editBox.TakeFocus, editBox)
    end
end

function BackBarUltimateReadyTracker.HideInputDialog()
    local dialog = BBURT_InputDialog
    local editBox = BBURT_InputDialogInputBGBox

    if editBox and editBox.LoseFocus then
        pcall(editBox.LoseFocus, editBox)
    end
    if dialog and dialog.SetHidden then
        pcall(dialog.SetHidden, dialog, true)
    end
end

function BackBarUltimateReadyTracker.ConfirmNumberInput()
    local editBox = BBURT_InputDialogInputBGBox
    local saved = BackBarUltimateReadyTracker.savedVars
    if not editBox or not saved or not editBox.GetText then
        return
    end

    local ok, raw = pcall(editBox.GetText, editBox)
    local cleaned = (ok and type(raw) == "string") and raw:gsub("%s+", "") or ""

    if cleaned == "" then
        saved.enteredNumber = nil
    else
        local num = tonumber(cleaned)
        if num then
            saved.enteredNumber = num
        end
    end

    BackBarUltimateReadyTracker.UpdateState()
    BackBarUltimateReadyTracker.HideInputDialog()
end

function BackBarUltimateReadyTracker.ShowContextMenu()
    local saved = BackBarUltimateReadyTracker.savedVars
    local control = BBURT_Indicator
    if not saved or not control
        or type(ClearMenu) ~= "function"
        or type(AddMenuItem) ~= "function"
        or type(ShowMenu) ~= "function"
    then
        return
    end

    pcall(ClearMenu)

    pcall(AddMenuItem, "Enter Number...", function()
        BackBarUltimateReadyTracker.ShowInputDialog()
    end)

    if type(saved.enteredNumber) == "number" then
        pcall(AddMenuItem, "Clear Number", function()
            saved.enteredNumber = nil
            BackBarUltimateReadyTracker.UpdateState()
        end)
    end

    pcall(AddMenuItem, "Reset Position", function()
        BackBarUltimateReadyTracker.ResetPosition()
    end)

    local isLocked = saved.isLocked and true or false
    local lockLabel = isLocked and "Unlock Position" or "Lock Position"
    pcall(AddMenuItem, lockLabel, function()
        saved.isLocked = not isLocked
        BackBarUltimateReadyTracker.UpdateLockState()
    end)

    pcall(ShowMenu, control)
end

function BackBarUltimateReadyTracker.Initialize()
    if BackBarUltimateReadyTracker.initialized then
        return
    end
    BackBarUltimateReadyTracker.initialized = true

    if ZO_SavedVars and ZO_SavedVars.NewAccountWide then
        local ok, sv = pcall(ZO_SavedVars.NewAccountWide, ZO_SavedVars, "BackBarUltimateReadyTrackerSavedVars", 1, nil, defaults)
        if ok and type(sv) == "table" then
            BackBarUltimateReadyTracker.savedVars = sv
        end
    end

    if not BackBarUltimateReadyTracker.savedVars then
        BackBarUltimateReadyTracker.savedVars = {
            x = defaults.x,
            y = defaults.y,
            isLocked = defaults.isLocked,
            enteredNumber = defaults.enteredNumber,
        }
    end

    BackBarUltimateReadyTracker.RestorePosition()
    BackBarUltimateReadyTracker.SyncSizeToUltimateSlot()
    BackBarUltimateReadyTracker.UpdateLockState()

    if EVENT_MANAGER and EVENT_MANAGER.RegisterForEvent then
        if EVENT_POWER_UPDATE ~= nil then
            EVENT_MANAGER:RegisterForEvent(BackBarUltimateReadyTracker.name, EVENT_POWER_UPDATE, function(_, unitTag, _, powerType)
                if unitTag == "player" and powerType == POWERTYPE_ULTIMATE then
                    BackBarUltimateReadyTracker.UpdateState()
                end
            end)
        end

        if EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED ~= nil then
            EVENT_MANAGER:RegisterForEvent(BackBarUltimateReadyTracker.name, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, function()
                BackBarUltimateReadyTracker.SyncSizeToUltimateSlot()
                BackBarUltimateReadyTracker.UpdateState()
            end)
        end

        if EVENT_SCREEN_RESIZED ~= nil then
            EVENT_MANAGER:RegisterForEvent(BackBarUltimateReadyTracker.name, EVENT_SCREEN_RESIZED, function()
                BackBarUltimateReadyTracker.SyncSizeToUltimateSlot()
                BackBarUltimateReadyTracker.UpdateState()
            end)
        end

        if EVENT_PLAYER_ACTIVATED ~= nil then
            EVENT_MANAGER:RegisterForEvent(BackBarUltimateReadyTracker.name, EVENT_PLAYER_ACTIVATED, function()
                BackBarUltimateReadyTracker.SyncSizeToUltimateSlot()
                BackBarUltimateReadyTracker.UpdateState()
            end)
        end
    end

    BackBarUltimateReadyTracker.UpdateState()
end

function BackBarUltimateReadyTracker.OnAddOnLoaded(event, addonName)
    if addonName == BackBarUltimateReadyTracker.name then
        if EVENT_MANAGER and EVENT_MANAGER.UnregisterForEvent and EVENT_ADD_ON_LOADED ~= nil then
            EVENT_MANAGER:UnregisterForEvent(BackBarUltimateReadyTracker.name, EVENT_ADD_ON_LOADED)
        end
        BackBarUltimateReadyTracker.Initialize()
    end
end

if EVENT_MANAGER and EVENT_MANAGER.RegisterForEvent and EVENT_ADD_ON_LOADED ~= nil then
    EVENT_MANAGER:RegisterForEvent(BackBarUltimateReadyTracker.name, EVENT_ADD_ON_LOADED, BackBarUltimateReadyTracker.OnAddOnLoaded)
end