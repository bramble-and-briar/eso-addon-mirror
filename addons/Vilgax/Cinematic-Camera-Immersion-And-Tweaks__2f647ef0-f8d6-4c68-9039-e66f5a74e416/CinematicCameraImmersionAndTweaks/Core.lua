CCIT = CCIT or {}
CCIT.name = "CinematicCameraImmersionAndTweaks"
CCIT.version = "1.2.0"

CCIT.defaults = {
    -- Letterbox Bars
    letterboxEnabled = true,
    letterboxHeight = 105,
    letterboxFadeMs = 600,

    -- Micro-Dot Reticle & Stealth Eye
    microReticleEnabled = true,
    reticleSize = 4,
    reticleAlpha = 0.25,
    silentInteractPrompts = true,
    hideStealthText = true,
    stealthEyeAlpha = 0.45,

    -- 3 Independent Fonts & RGB Colors
    menuFont = 2,
    menuColor = { r = 0.91, g = 0.87, b = 0.78, a = 1 },
    clockFont = 2,
    clockColor = { r = 0.91, g = 0.87, b = 0.78, a = 1 },
    nameplateFont = 3,
    nameplateColor = { r = 0.95, g = 0.92, b = 0.85, a = 1 },

    -- Lore Clock
    loreClockEnabled = true,
    clockFadeDuration = 5000,
}

function CCIT:FadeControl(control, targetAlpha, durationMs)
    if not control then return end
    durationMs = durationMs or 500
    local currentAlpha = control:GetAlpha()
    if math.abs(currentAlpha - targetAlpha) < 0.01 then
        control:SetAlpha(targetAlpha)
        control:SetHidden(targetAlpha <= 0.01)
        return
    end

    control:SetHidden(false)
    if not control.ccitAnim then
        local timeline = ANIMATION_MANAGER:CreateTimeline()
        local anim = timeline:InsertAnimation(ANIMATION_ALPHA, control)
        timeline:SetHandler("OnStop", function()
            if control:GetAlpha() <= 0.01 then
                control:SetHidden(true)
            end
        end)
        control.ccitTimeline = timeline
        control.ccitAnim = anim
    end

    control.ccitTimeline:Stop()
    control.ccitAnim:SetAlphaValues(currentAlpha, targetAlpha)
    control.ccitAnim:SetDuration(durationMs)
    control.ccitTimeline:PlayFromStart()
end

function CCIT:Initialize()
    if self.initialized then return end
    self.initialized = true

    self.sv = ZO_SavedVars:NewAccountWide("CCIT_SavedVars", 4, nil, self.defaults)

    self:InitVisuals()
    self:InitClockAndFonts()
    self:InitSettingsAndRadial()
    self:RefreshAll()

    d("[CCIT] Cinematic Camera Immersion and Tweaks v1.2.0 loaded!")
end

function CCIT:RefreshAll()
    self:UpdateLetterbox(true)
    self:UpdateMicroReticle()
    self:ApplyAllFontsAndColors()
end

EVENT_MANAGER:RegisterForEvent(CCIT.name .. "_Load", EVENT_ADD_ON_LOADED, function()
    if LibAddonMenu2 and LibRadialMenu then
        EVENT_MANAGER:UnregisterForEvent(CCIT.name .. "_Load", EVENT_ADD_ON_LOADED)
        CCIT:Initialize()
    end
end)

EVENT_MANAGER:RegisterForEvent(CCIT.name .. "_PlayerInit", EVENT_PLAYER_ACTIVATED, function()
    CCIT:Initialize()
end)
