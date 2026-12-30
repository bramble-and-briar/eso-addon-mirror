CCIT = CCIT or {}
CCIT.name = "CinematicCameraImmersionAndTweaks"
CCIT.version = "1.1.0"

CCIT.defaults = {
    -- Letterbox & Depth of Field
    letterboxEnabled = true,
    letterboxHeight = 105,
    letterboxFadeMs = 600,
    dofMode = "VERTICAL", -- "OFF", "VERTICAL", "RADIAL", "BLIND_LEFT", "BLIND_RIGHT"
    forceFirstPersonEye = false,
    dofFocusWidth = 520,
    dofOffsetX = 0,
    dofIntensity = 0.78,
    vignetteAlpha = 0.30,

    -- Day/Night 2D Color Grade Sync
    dayNightSync = true,
    nightWarmTintAlpha = 0.10,
    dayNdTintAlpha = 0.06,

    -- Micro-Dot Reticle & Stealth Eye
    microReticleEnabled = true,
    reticleSize = 4,
    reticleAlpha = 0.25,
    hideDefaultReticle = true,
    silentInteractPrompts = true,
    hideStealthText = true,
    stealthEyeAlpha = 0.45,

    -- Dynamic HUD Visibility
    compassMode = "COMBAT", -- "HIDE", "SHOW", "COMBAT", "NON_COMBAT"
    healthBarMode = "COMBAT", -- "HIDE", "SHOW", "COMBAT"
    groupTrackerMode = "COMBAT", -- "HIDE", "SHOW", "COMBAT"

    -- Cinematic Dialogue Overhaul
    hideDialogueBorders = true,
    fadeDialogueChoices = true,

    -- 4 Independent Fonts & RGB Colors
    menuFont = 2,
    menuColor = { r = 0.91, g = 0.87, b = 0.78, a = 1 },
    clockFont = 2,
    clockColor = { r = 0.91, g = 0.87, b = 0.78, a = 1 },
    nameplateFont = 3,
    nameplateColor = { r = 0.95, g = 0.92, b = 0.85, a = 1 },
    dialogueFont = 2,
    dialogueColor = { r = 0.96, g = 0.94, b = 0.90, a = 1 },

    -- Lore Clock
    loreClockEnabled = true,
    clockFadeDuration = 5000,

    -- Built-In UI Mover & Resizer
    uiLayout = {
        interact = { x = 0, y = 0, scale = 1.0 },
        quest = { x = 0, y = 0, scale = 1.0 },
        group = { x = 0, y = 0, scale = 1.0 },
        health = { x = 0, y = 0, scale = 1.0 },
        compass = { x = 0, y = 0, scale = 1.0 },
    },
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

    self.sv = ZO_SavedVars:NewAccountWide("CCIT_SavedVars", 2, nil, self.defaults)

    if self.InitVisuals then self:InitVisuals() end
    if self.InitCameraAndHUD then self:InitCameraAndHUD() end
    if self.InitSettingsAndRadial then self:InitSettingsAndRadial() end
    if self.RefreshAll then self:RefreshAll() end

    d("[CCIT] Cinematic Camera Immersion and Tweaks v1.1.0 loaded!")
end

function CCIT:RefreshAll()
    if self.UpdateLetterbox then self:UpdateLetterbox(true) end
    if self.UpdateDoFAndVignette then self:UpdateDoFAndVignette() end
    if self.UpdateMicroReticle then self:UpdateMicroReticle() end
    if self.UpdateDayNightLighting then self:UpdateDayNightLighting() end
    if self.ApplyAllFontsAndColors then self:ApplyAllFontsAndColors() end
    if self.UpdateDynamicHUD then self:UpdateDynamicHUD() end
    if self.ApplyUILayout then self:ApplyUILayout() end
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
