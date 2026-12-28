--[[
    ESO Addon Testing Attribute Bars
    Styles resource bars and shield overlay gloss independently.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.AttributeBars = ESOAddonTesting.AttributeBars or {}

local MODULE_NAME = "ESOAddonTesting_AttributeBars"
local hookedBarGroup
local hookedArmorDamage
local hookedPowerShield
local activeArmorModules = setmetatable({}, { __mode = "k" })
local activeShieldInfos = setmetatable({}, { __mode = "k" })
local WHITE = { 1, 1, 1, 1 }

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

local function ApplyOverlay(statusBar, color, enabled)
    if not statusBar then
        return
    end

    local overlay = statusBar.esoAddonTestingOverlay

    if not overlay then
        overlay = WINDOW_MANAGER:CreateControl(nil, statusBar, CT_TEXTURE)
        overlay:SetTexture("EsoUI/Art/Miscellaneous/white.dds")
        overlay:SetAnchorFill()
        overlay:SetDrawLayer(DL_OVERLAY)
        statusBar.esoAddonTestingOverlay = overlay
    end

    SetColor(overlay, enabled and color or WHITE)
    overlay:SetHidden(not enabled)
end

local function ApplyBarStyle(attributeBar, settings)
    local overlayColor

    if attributeBar.powerType == COMBAT_MECHANIC_FLAGS_STAMINA then
        overlayColor = settings.staminaOverlay
    elseif attributeBar.powerType == COMBAT_MECHANIC_FLAGS_MAGICKA then
        overlayColor = settings.magickaOverlay
    else
        overlayColor = settings.healthOverlay
    end

    for _, statusBar in ipairs(attributeBar.barControls) do
        ApplyOverlay(statusBar, overlayColor, settings.enabled)

        local gloss = GetChild(statusBar, "Gloss")
        if gloss then
            gloss:SetHidden(settings.enabled)
        end
    end

    local control = attributeBar.control
    local backgroundColor = settings.enabled and settings.backgroundColor or WHITE
    local frameColor = settings.enabled and settings.frameColor or WHITE

    local background = GetChild(control, "BgContainer")
    SetColor(background, backgroundColor)

    for _, name in ipairs({ "BgLeft", "BgRight", "BgCenter" }) do
        SetColor(GetChild(background, name), backgroundColor)
    end

    for _, name in ipairs({ "FrameLeft", "FrameRight", "FrameCenter" }) do
        SetColor(GetChild(control, name), frameColor)
    end

    SetColor(GetChild(control, "Frame"), frameColor)
end

local function ApplyStyles(barGroup)
    local settings = GetSettings().attributeBars
    if not barGroup or not barGroup.bars then
        return
    end

    for _, attributeBar in ipairs(barGroup.bars) do
        ApplyBarStyle(attributeBar, settings)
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

    for _, object in pairs(pool:GetActiveObjects()) do
        if object.increasedPowerTexture then
            object.increasedPowerTexture:SetHidden(true)
        end

        if object.increasedPowerGlow then
            object.increasedPowerGlow:SetHidden(true)
        end
    end
end

local function ApplyShieldStyle(info)
    if not info or not info.overlayControls then
        return
    end

    activeShieldInfos[info] = true
    local hideGloss = GetSettings().shieldEffects.hideGloss

    for _, overlay in pairs(info.overlayControls) do
        local glossControls =
        {
            overlay.gloss,
            overlay.traumaBar and overlay.traumaBar.gloss,
            overlay.fakeHealthBar and overlay.fakeHealthBar.gloss,
        }

        for _, gloss in pairs(glossControls) do
            if gloss and gloss.SetHidden then
                gloss:SetHidden(hideGloss)
            end
        end
    end
end

local function HookVisualizers()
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

                    -- ESO unhides both controls inside the original method.
                    -- Hide them after the pooled controls and native animation
                    -- lifecycle have been initialized.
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
            end
        )

        SecurePostHook(
            ZO_UnitVisualizer_PowerShieldModule,
            "ApplyPlatformStyle",
            function(module)
                local info = module.attributeInfo
                    and module.attributeInfo[ATTRIBUTE_HEALTH]
                ApplyShieldStyle(info)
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
    EVENT_MANAGER:RegisterForEvent(
        MODULE_NAME,
        EVENT_PLAYER_ACTIVATED,
        OnPlayerActivated
    )
end
