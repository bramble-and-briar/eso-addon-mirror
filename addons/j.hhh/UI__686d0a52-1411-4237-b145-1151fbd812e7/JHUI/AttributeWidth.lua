MyUIMover.Register(function()
local BUI=MyUIMover
-- My UI: fixed 270-UI-unit native ESO player attribute bars.
-- Food and max-stat buffs cause ESO to rebuild the background, fill and frame.
-- Keep the native child anchors and constrain only the outer width.
BUI.AttributeWidth = BUI.AttributeWidth or {}
local M = BUI.AttributeWidth
local names = {"ZO_PlayerAttributeHealth", "ZO_PlayerAttributeMagicka", "ZO_PlayerAttributeStamina"}
local busy = false
local FIXED_GAMEPAD_WIDTH = 270
local SCALE = 1.05

local function SetWidth(control, width)
    if control and control.GetWidth and control.SetWidth and math.abs(control:GetWidth()-width)>0.01 then
        control:SetWidth(width)
    end
end

local function Reflow(control, width)
    -- Keep native cap/center and status-bar anchors intact. The gamepad
    -- templates use different insets for magicka/stamina and two half-bars
    -- for health; forcing an independent fill width breaks those anchors.
    if control.SetDimensionConstraints and not control._jhWidthLocked then
        control:SetDimensionConstraints(width, 0, width, 10000)
        control._jhWidthLocked = true
    end
    SetWidth(control, width)
    local bg = control:GetNamedChild("BgContainer")
    SetWidth(bg, width)
end

function M.Apply()
    if busy or not (BUI and BUI.Vars) or BUI.Vars.MyUI_AlternativeActive then return end
    busy = true
    local width = FIXED_GAMEPAD_WIDTH
    for _, name in ipairs(names) do
        local control = _G[name]
        if control then
            if control:GetScale() ~= SCALE then control:SetScale(SCALE) end
            Reflow(control, width)
        end
    end
    busy = false
end

-- Register the native-only fallback after AlternativeAttributes has initialized.
-- The alternative module is reload-only; no native-width guard is needed while active.
function M.StartGuard()
    if BUI.Vars.MyUI_AlternativeActive then return end
    EVENT_MANAGER:RegisterForEvent("MyUIMover_NativeWidthReady", EVENT_PLAYER_ACTIVATED, function()
        M.Apply()
        if zo_callLater then zo_callLater(M.Apply, 0); zo_callLater(M.Apply, 100) end
    end)

    EVENT_MANAGER:RegisterForEvent("MyUIMover_NativeWidthStats", EVENT_STATS_UPDATED, function()
        M.Apply()
        if zo_callLater then zo_callLater(M.Apply, 0) end
    end)

    EVENT_MANAGER:RegisterForEvent("MyUIMover_NativeWidthPower", EVENT_POWER_UPDATE, function(_, unitTag)
        if unitTag == "player" then M.Apply() end
    end)
    EVENT_MANAGER:AddFilterForEvent("MyUIMover_NativeWidthPower", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")

    -- Safety net for deferred native HUD geometry passes. Does not change height,
    -- position, scale, colors, or native outline visibility.
    EVENT_MANAGER:RegisterForUpdate("MyUIMover_NativeWidthGuard", 100, M.Apply)
    M.Apply()
end
end)
