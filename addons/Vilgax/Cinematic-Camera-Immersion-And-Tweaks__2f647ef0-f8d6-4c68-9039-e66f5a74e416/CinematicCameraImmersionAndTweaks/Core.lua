CCIT = CCIT or {}
CCIT.name = "CinematicCameraImmersionAndTweaks"
CCIT.version = "1.0.2"

CCIT.defaults = {
    -- Visual Overlays
    letterboxEnabled = true,
    letterboxHeight = 105,
    dofMode = "VERTICAL", -- "OFF", "VERTICAL", "RADIAL", "BLIND_LEFT", "BLIND_RIGHT"
    dofFocusWidth = 520,
    dofOffsetX = 0,
    dofIntensity = 0.72,
    vignetteAlpha = 0.25,

    -- Day/Night HDR & Color Grade Sync
    dayNightSync = true,
    dayHdrBrightness = 50,
    nightHdrBrightness = 68,
    nightWarmTintAlpha = 0.08,
    dayNdTintAlpha = 0.04,

    -- Micro-Dot Reticle & Silent Interaction Prompts
    microReticleEnabled = true,
    reticleSize = 4,
    reticleAlpha = 0.25,
    hideDefaultReticle = true,
    silentInteractPrompts = true,

    -- Dynamic Camera Offsets
    dynamicCameraEnabled = true,
    camPresetMode = "CINEMATIC", -- "CINEMATIC" or "CUSTOM"
    exploreHoriz = 0.65,
    exploreVert = -0.10,
    combatHoriz = 0.35,
    combatVert = 0.05,
    stealthHoriz = 0.75,
    stealthVert = -0.20,
    mountHoriz = 0.0,
    mountVert = 0.15,

    -- Dynamic HUD, Fonts & Tamrielic Clock
    dynamicHudEnabled = true,
    selectedFont = 2, -- 1: Default, 2: Handwritten, 3: ProseAntique, 4: Skyrim Condensed, 5: Modern Sans
    loreClockEnabled = true,
    clockFadeDuration = 5000,
}

function CCIT:OnAddOnLoaded(event, addonName)
    local normalized = string.gsub(string.lower(addonName or ""), "%s+", "")
    if normalized ~= "cinematiccameraimmersionandtweaks" then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(self.name .. "_Load", EVENT_ADD_ON_LOADED)

    self.sv = ZO_SavedVars:NewAccountWide("CCIT_SavedVars", 1, nil, self.defaults)

    self:InitVisuals()
    self:InitCameraAndHUD()
    self:InitSettingsAndRadial()

    self:RefreshAll()
    d("[CCIT] Cinematic Camera Immersion and Tweaks v1.0.2 loaded!")
end

EVENT_MANAGER:RegisterForEvent(CCIT.name .. "_Load", EVENT_ADD_ON_LOADED, function(...) CCIT:OnAddOnLoaded(...) end)
