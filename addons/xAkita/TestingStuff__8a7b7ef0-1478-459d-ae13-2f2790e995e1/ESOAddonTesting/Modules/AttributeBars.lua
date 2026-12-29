--[[
    ESO Addon Testing Attribute Bars
    Configures individual resource-bar frames and backgrounds.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.AttributeBars = ESOAddonTesting.AttributeBars or {}

local MODULE_NAME = "ESOAddonTesting_AttributeBars"
local hookedBarGroup
local hookedArmorDamage
local hookedUnwaveringModule
local hookedPowerShield
local activeArmorModules = setmetatable({}, { __mode = "k" })
local activeShieldInfos = setmetatable({}, { __mode = "k" })

local function GetSettings()
    return ESOAddonTesting.Settings.saved
end

local function GetChild(control, name)
    if control and control.GetNamedChild then
        return control:GetNamedChild(name)
    end
end

local function SetColor(control, color)
    if control and control.SetColor and color then
        control:SetColor(unpack(color))
    end
end

local function GetBarColors(attributeBar, settings)
    if attributeBar.powerType == COMBAT_MECHANIC_FLAGS_HEALTH then
        return settings.healthFrameColor, settings.healthBackgroundColor, settings.healthFillColor
    elseif attributeBar.powerType == COMBAT_MECHANIC_FLAGS_MAGICKA then
        return settings.magickaFrameColor, settings.magickaBackgroundColor, settings.magickaFillColor
    elseif attributeBar.powerType == COMBAT_MECHANIC_FLAGS_STAMINA then
        return settings.staminaFrameColor, settings.staminaBackgroundColor, settings.staminaFillColor
    end
end

local function ColorsMatch(first, second)
    if not first or not second then return false end
    for index = 1, 4 do
        if math.abs((first[index] or 1) - (second[index] or 1)) > 0.001 then
            return false
        end
    end
    return true
end

local function GetFillGradient(color, powerType, hideGradient)
    if not color then
        return
    end

    local nativeGradient = ZO_POWER_BAR_GRADIENT_COLORS
        and ZO_POWER_BAR_GRADIENT_COLORS[powerType]
    local nativeEnd = {
        GetInterfaceColor(INTERFACE_COLOR_TYPE_POWER_END, powerType)
    }
    nativeEnd[4] = nativeEnd[4] or 1

    local gradient = nativeGradient
    if not ColorsMatch(color, nativeEnd) then
        local alpha = color[4] or 1
        local lowColor = ZO_ColorDef:New(
            color[1] * 0.55,
            color[2] * 0.55,
            color[3] * 0.55,
            alpha
        )
        local highColor = ZO_ColorDef:New(
            math.min(color[1] * 1.15, 1),
            math.min(color[2] * 1.15, 1),
            math.min(color[3] * 1.15, 1),
            alpha
        )
        gradient = { lowColor, highColor }
    end

    if hideGradient and gradient then
        local solidColor = gradient[2] or gradient[1]
        gradient = { solidColor, solidColor }
    end

    return gradient
end

-- Match ESO's native shield gradient when custom coloring is disabled.
local NATIVE_SHIELD_GRADIENT =
{
    ZO_ColorDef:New(0.5, 0.5, 1, 0.3),
    ZO_ColorDef:New(0.25, 0.25, 0.5, 0.5),
}

-- Custom colors are fully opaque to prevent the native blue texture from
-- mixing into the selected color.
local function GetShieldGradient(color, customEnabled)
    if not customEnabled then
        return NATIVE_SHIELD_GRADIENT
    end

    if not color then
        return NATIVE_SHIELD_GRADIENT
    end

    return {
        ZO_ColorDef:New(color[1], color[2], color[3], 1),
        ZO_ColorDef:New(color[1] * 0.5, color[2] * 0.5, color[3] * 0.5, 1),
    }
end

local function ApplyFillColor(attributeBar, color, hideGradient)
    if not color or not attributeBar.barControls then
        return
    end

    local gradient = GetFillGradient(color, attributeBar.powerType, hideGradient)
    for _, statusBar in ipairs(attributeBar.barControls) do
        if statusBar and gradient then
            ZO_StatusBar_SetGradientColor(statusBar, gradient)
        end
    end
end

local function ApplyGloss(attributeBar, enabled)
    if not attributeBar.barControls then return end

    for _, statusBar in ipairs(attributeBar.barControls) do
        local gloss = GetChild(statusBar, "Gloss")
        if gloss then
            gloss:SetHidden(not enabled)
        end
    end
end

local function ApplyBackgroundColor(attributeBar, color)
    local background = GetChild(attributeBar.control, "BgContainer")
    if not background then
        return
    end

    local parts = {
        GetChild(background, "BgLeft"),
        GetChild(background, "BgCenter"),
        GetChild(background, "BgRight"),
    }

    local hasSeparateParts = false
    for _, part in pairs(parts) do
        if part then
            hasSeparateParts = true
            SetColor(part, color)
        end
    end

    -- Compact resource bars use BgContainer as the texture itself.
    if not hasSeparateParts then
        SetColor(background, color)
    end
end

local function ApplyFrameColor(attributeBar, color)
    local control = attributeBar.control
    local hasSeparateParts = false

    for _, name in ipairs({ "FrameLeft", "FrameCenter", "FrameRight" }) do
        local frame = GetChild(control, name)
        if frame then
            hasSeparateParts = true
            SetColor(frame, color)
        end
    end

    if not hasSeparateParts then
        SetColor(GetChild(control, "Frame"), color)
    end
end

local function ApplyBarStyle(attributeBar, settings)
    local frameColor, backgroundColor, fillColor = GetBarColors(attributeBar, settings)
    if frameColor then ApplyFrameColor(attributeBar, frameColor) end
    if backgroundColor then ApplyBackgroundColor(attributeBar, backgroundColor) end
    ApplyFillColor(attributeBar, fillColor, settings.hideGradient)
    ApplyGloss(attributeBar, not settings.hideGloss)
end

local function ApplyStyles(barGroup)
    if not barGroup or not barGroup.bars then
        return
    end

    local settings = GetSettings().attributeBars
    for _, attributeBar in pairs(barGroup.bars) do
        ApplyBarStyle(attributeBar, settings)
    end
end

local function ApplyHealthFillColor()
    local barGroup = PLAYER_ATTRIBUTE_BARS
    if not barGroup or not barGroup.bars then
        return
    end

    local settings = GetSettings().attributeBars
    for _, attributeBar in pairs(barGroup.bars) do
        if attributeBar.powerType == COMBAT_MECHANIC_FLAGS_HEALTH then
            local _, _, fillColor = GetBarColors(attributeBar, settings)
            ApplyFillColor(attributeBar, fillColor, settings.hideGradient)
            return
        end
    end
end

local function ApplyPowerIncreaseStyle(module)
    if not module or not module.GetOrCreateIncreasePowerPool then
        return
    end

    activeArmorModules[module] = true

    local pool = module:GetOrCreateIncreasePowerPool()
    if not pool or not pool.GetActiveObjects then
        return
    end

    local hideEffect = GetSettings().attributeBars.hidePowerEffect
    for _, object in pairs(pool:GetActiveObjects()) do
        if object.increasedPowerTexture then
            object.increasedPowerTexture:SetHidden(hideEffect)
        end

        if object.increasedPowerGlow then
            object.increasedPowerGlow:SetHidden(hideEffect)
        end
    end
end

local function ApplyShieldStyle(info)
    if not info or not info.overlayControls then
        return
    end

    activeShieldInfos[info] = true
    local settings = GetSettings()
    local hideGloss = settings.shieldEffects.hideGloss
    local healthGradient = GetFillGradient(
        settings.attributeBars.healthFillColor,
        COMBAT_MECHANIC_FLAGS_HEALTH,
        settings.attributeBars.hideGradient
    )
    local shieldGradient = GetShieldGradient(
        settings.attributeBars.healthShieldColor,
        settings.attributeBars.healthShieldColorEnabled
    )

    for _, overlay in pairs(info.overlayControls) do
        -- The overlay itself is ESO's shield StatusBar. Trauma and fake health
        -- are separate child bars and retain their independent styling.
        if overlay and shieldGradient then
            ZO_StatusBar_SetGradientColor(overlay, shieldGradient)
        end

        if overlay and overlay.fakeHealthBar and healthGradient then
            ZO_StatusBar_SetGradientColor(overlay.fakeHealthBar, healthGradient)
        end

        local glossControls = {
            overlay.gloss,
            overlay.traumaBar and overlay.traumaBar.gloss,
            overlay.fakeHealthBar and overlay.fakeHealthBar.gloss,
        }

        for _, gloss in pairs(glossControls) do
            if gloss and gloss.SetHidden then
                gloss:SetHidden(hideGloss)
            end
        end

        -- ESO places the shield overlay above its gloss by default. Raise only
        -- the shield gloss when enabled so it remains visible at full opacity.
        local shieldGloss = overlay.gloss
        if shieldGloss and not hideGloss
            and shieldGloss.SetDrawLevel and overlay.GetDrawLevel then
            shieldGloss:SetDrawLevel(overlay:GetDrawLevel() + 1)
        end
    end
end

local function HookUnwaveringModule()
    local module = ZO_UnitVisualizer_UnwaveringModule
    if not module or hookedUnwaveringModule == module then
        return
    end

    -- Suppresses the HUD Unwavering overlay; world-space effects are unaffected.
    module.InitializeBarValues = function()
        return
    end

    hookedUnwaveringModule = module
end

local function HookVisualizers()
    HookUnwaveringModule()

    if SecurePostHook and ZO_PlayerAttributeBar
        and not ESOAddonTesting.AttributeBars.hookedRefreshColor then

        SecurePostHook(ZO_PlayerAttributeBar, "RefreshColor", function(attributeBar)
            local settings = GetSettings().attributeBars
            local _, _, fillColor = GetBarColors(attributeBar, settings)
            ApplyFillColor(attributeBar, fillColor, settings.hideGradient)
        end)

        ESOAddonTesting.AttributeBars.hookedRefreshColor = true
    end

    if ZO_UnitVisualizer_ArmorDamage
        and hookedArmorDamage ~= ZO_UnitVisualizer_ArmorDamage then

        local originalPlayPowerIncreaseAnimation =
            ZO_UnitVisualizer_ArmorDamage.PlayPowerIncreaseAnimation

        if type(originalPlayPowerIncreaseAnimation) == "function" then
            ZO_UnitVisualizer_ArmorDamage.PlayPowerIncreaseAnimation =
                function(module, bar, info, instant)
                    local animation = originalPlayPowerIncreaseAnimation(
                        module,
                        bar,
                        info,
                        instant
                    )

                    ApplyPowerIncreaseStyle(module)
                    return animation
                end
        end

        hookedArmorDamage = ZO_UnitVisualizer_ArmorDamage
    end

    if SecurePostHook
        and ZO_UnitVisualizer_PowerShieldModule
        and hookedPowerShield ~= ZO_UnitVisualizer_PowerShieldModule then

        SecurePostHook(
            ZO_UnitVisualizer_PowerShieldModule,
            "ShowOverlay",
            function(_, _, info)
                ApplyShieldStyle(info)
                ApplyHealthFillColor()
            end
        )

        SecurePostHook(
            ZO_UnitVisualizer_PowerShieldModule,
            "OnStatusBarValueChanged",
            function(_, _, info)
                ApplyShieldStyle(info)
            end
        )

        SecurePostHook(
            ZO_UnitVisualizer_PowerShieldModule,
            "ApplyPlatformStyle",
            function(module)
                local info = module.attributeInfo
                    and module.attributeInfo[ATTRIBUTE_HEALTH]
                ApplyShieldStyle(info)
                ApplyHealthFillColor()
            end
        )

        hookedPowerShield = ZO_UnitVisualizer_PowerShieldModule
    end
end

local function OnPlayerActivated()
    local barGroup = PLAYER_ATTRIBUTE_BARS
    if not barGroup then
        return
    end

    if not hookedBarGroup and SecurePostHook then
        SecurePostHook(barGroup, "ApplyStyle", function()
            ApplyStyles(barGroup)
        end)
        hookedBarGroup = barGroup
    end

    HookVisualizers()
    ApplyStyles(barGroup)
end

function ESOAddonTesting.AttributeBars.Apply()
    local barGroup = PLAYER_ATTRIBUTE_BARS
    if barGroup then
        if barGroup.ApplyStyle then
            barGroup:ApplyStyle()
        else
            ApplyStyles(barGroup)
        end
    end

    for module in pairs(activeArmorModules) do
        ApplyPowerIncreaseStyle(module)
    end

    for info in pairs(activeShieldInfos) do
        ApplyShieldStyle(info)
    end

    HookVisualizers()
end

function ESOAddonTesting.AttributeBars.Initialize()
    HookVisualizers()

    EVENT_MANAGER:RegisterForEvent(
        MODULE_NAME,
        EVENT_PLAYER_ACTIVATED,
        OnPlayerActivated
    )
end
