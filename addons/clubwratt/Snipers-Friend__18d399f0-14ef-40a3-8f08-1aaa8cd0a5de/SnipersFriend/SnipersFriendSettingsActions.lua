-- SnipersFriendSettingsActions.lua: LibHarvensAddonSettings menu (optional dependency)
--
-- Console: direct camera writes are impossible (SetCVar/SetSetting private), so the
-- camera section is about LIMITS - how far the game's own Settings > Camera sliders
-- may go. Direct-value sliders only appear where the engine lets us call them (PC).

local SnipersFriend = SnipersFriend
local SU = SnipersFriend.SettingsUtils
local ReticleUtils = SnipersFriend.ReticleUtils
local CameraUtils = SnipersFriend.CameraUtils
local RANGES = CameraUtils.RANGES
local LIMITS = CameraUtils.LIMIT_RANGES

local SettingsActions = {}

---@return SnipersFriendReticleSettings
local function Reticle() return SnipersFriend.state.savedVars.reticle end
---@return SnipersFriendCameraSettings
local function Camera() return SnipersFriend.state.savedVars.camera end
---@return SnipersFriendCameraLimits
local function Limits() return SnipersFriend.state.savedVars.camera.limits end
local function ReticleActions() return SnipersFriend.ReticleActions end
local function CameraActions() return SnipersFriend.CameraActions end

local function AddReticleSection(panel, LAS)
    panel:AddSetting({ type = LAS.ST_SECTION, label = "Reticle dot" })
    panel:AddSetting(SU.CheckboxParams("Replace crosshair with dot",
        "Hides the game's animated crosshair and shows a fixed dot in its place.",
        function() return Reticle().enabled end,
        function(v) ReticleActions().SetEnabled(v) end))
    panel:AddSetting({
        type = LAS.ST_DROPDOWN, label = "Style",
        items = ReticleUtils.StyleItems(),
        getFunction = function() return ReticleUtils.GetStyle(Reticle().style).label end,
        setFunction = function(_, _, item)
            local key = item and item.data or nil
            if key then
                Reticle().style = key
                ReticleActions().RefreshStyle()
            end
        end,
    })
    panel:AddSetting(SU.SliderParams("Size", "Dot size in UI pixels.",
        { min = 8, max = 128, step = 2 }, "%d",
        function() return Reticle().size end,
        function(v) Reticle().size = v; ReticleActions().RefreshStyle() end))
    panel:AddSetting(SU.SliderParams("Vertical nudge", "Move the dot up (negative) or down (positive).",
        { min = -200, max = 200, step = 2 }, "%d",
        function() return Reticle().offsetY end,
        function(v) Reticle().offsetY = v; ReticleActions().RefreshStyle() end))
    panel:AddSetting(SU.ColorParams("Color", nil,
        function() return ReticleUtils.UnpackColor(Reticle().color) end,
        function(r, g, b, a)
            Reticle().color = { r = r, g = g, b = b, a = a }
            ReticleActions().RefreshColor()
        end))
    panel:AddSetting(SU.CheckboxParams("Tint on attackable target",
        "Recolor the dot while aiming at something you can attack.",
        function() return Reticle().hostileTint end,
        function(v) Reticle().hostileTint = v; ReticleActions().RefreshColor() end))
    panel:AddSetting(SU.ColorParams("Attackable color", nil,
        function() return ReticleUtils.UnpackColor(Reticle().hostileColor) end,
        function(r, g, b, a)
            Reticle().hostileColor = { r = r, g = g, b = b, a = a }
            ReticleActions().RefreshColor()
        end))
    panel:AddSetting(SU.CheckboxParams("Flash on hit",
        "Briefly flash red when you land a heavy hit (mirrors the native crosshair).",
        function() return Reticle().hitFlash end,
        function(v) Reticle().hitFlash = v end))
end

local function AddLimitSlider(panel, label, tooltip, key, range, fmt)
    panel:AddSetting(SU.SliderParams(label, tooltip, range, fmt,
        function() return Limits()[key] end,
        function(v) Limits()[key] = v; CameraActions().ApplySliderLimits() end))
end

local function AddLimitsSection(panel, LAS)
    panel:AddSetting({ type = LAS.ST_SECTION, label = "Camera slider limits" })
    panel:AddSetting({
        type = LAS.ST_LABEL,
        label = "The game only lets addons change camera values through its own Settings > Camera menu. These controls widen the ranges of those sliders (and add Camera Distance sliders there). Set the limit here, then adjust the actual value in Settings > Camera.",
    })
    panel:AddSetting(SU.CheckboxParams("Widen game's Camera sliders",
        "Off = stock ranges (sensitivity 0.65-1.05, height -0.30-0.50, FOV 35-65).",
        function() return Camera().unlockNativeSliders end,
        function(v)
            Camera().unlockNativeSliders = v
            if v then CameraActions().ApplySliderLimits() else CameraActions().RestoreNativeSliders() end
        end))
    AddLimitSlider(panel, "Look sensitivity max", "Stock max is 1.05. MOR Camera Sensitivity uses 2.", "sensitivityMax", LIMITS.sensitivityMax, "%.2f")
    AddLimitSlider(panel, "Camera distance max", "Stock stick zoom tops out around 2.5. Adds 'Camera Distance' sliders to Settings > Camera.", "distanceMax", LIMITS.distanceMax, "%.2f")
    AddLimitSlider(panel, "Camera height min", "Stock min is -0.30 (lower camera).", "heightMin", LIMITS.heightMin, "%.2f")
    AddLimitSlider(panel, "Camera height max", "Stock max is 0.50 (higher camera).", "heightMax", LIMITS.heightMax, "%.2f")
    AddLimitSlider(panel, "Horizontal offset max (+/-)", "Stock is +/-1.00 (over-the-shoulder).", "offsetMax", LIMITS.offsetMax, "%.2f")
    AddLimitSlider(panel, "Field of view min", "Stock min is 35.", "fovMin", LIMITS.fovMin, "%d")
    AddLimitSlider(panel, "Field of view max", "Stock max is 65.", "fovMax", LIMITS.fovMax, "%d")
    panel:AddSetting({
        type = LAS.ST_BUTTON, label = "Reset limits to Snipers Friend defaults", buttonText = "Reset",
        clickHandler = function()
            local d = SnipersFriend.State.Defaults().camera.limits
            local L = Limits()
            for k, v in pairs(d) do L[k] = v end
            CameraActions().ApplySliderLimits()
        end,
    })
end

-- Direct-value controls: only meaningful where the engine lets addons write (PC).
local function AddDirectSection(panel, LAS)
    local canCVar = CameraUtils.CanSetCVar()
    local canSetting = CameraUtils.CanSetSetting()
    if not (canCVar or canSetting) then return end

    panel:AddSetting({ type = LAS.ST_SECTION, label = "Direct camera values (this platform allows them)" })
    if canCVar then
        panel:AddSetting(SU.SliderParams("Horizontal look sensitivity", nil, RANGES.sensitivity, "%.2f",
            function() return Camera().sensitivityX end,
            function(v) Camera().sensitivityX = v; CameraActions().ApplySensitivity() end))
        panel:AddSetting(SU.SliderParams("Vertical look sensitivity", nil, RANGES.sensitivity, "%.2f",
            function() return Camera().sensitivityY end,
            function(v) Camera().sensitivityY = v; CameraActions().ApplySensitivity() end))
        panel:AddSetting(SU.CheckboxParams("Use same values in first person", nil,
            function() return Camera().syncFirstPerson end,
            function(v) Camera().syncFirstPerson = v; CameraActions().ApplySensitivity() end))
        panel:AddSetting(SU.SliderParams("Distance (weapons out)", nil, RANGES.distance, "%.2f",
            function() return Camera().distance end,
            function(v) Camera().distance = v; CameraActions().ApplyDistance() end))
        panel:AddSetting(SU.CheckboxParams("Same distance when sheathed", nil,
            function() return Camera().syncDistances end,
            function(v) Camera().syncDistances = v; CameraActions().ApplyDistance() end))
        panel:AddSetting(SU.SliderParams("Distance (weapons sheathed)", nil, RANGES.distance, "%.2f",
            function() return Camera().distanceSheathed end,
            function(v) Camera().distanceSheathed = v; CameraActions().ApplyDistance() end))
        panel:AddSetting(SU.SliderParams("Distance (siege)", nil, RANGES.distanceSiege, "%.2f",
            function() return Camera().distanceSiege end,
            function(v) Camera().distanceSiege = v; CameraActions().ApplyDistance() end))
        panel:AddSetting(SU.CheckboxParams("Lock distance", "Re-apply the distance every second so stick zoom can't change it.",
            function() return Camera().lockDistance end,
            function(v) Camera().lockDistance = v; CameraActions().UpdateDistanceLock() end))
    end
    if canSetting then
        panel:AddSetting(SU.SliderParams("Height (vertical offset)", nil, RANGES.height, "%.2f",
            function() return Camera().height end,
            function(v) Camera().height = v; CameraActions().ApplyHeight() end))
        panel:AddSetting(SU.SliderParams("Horizontal offset", nil, RANGES.horizontalOffset, "%.2f",
            function() return Camera().horizontalOffset end,
            function(v) Camera().horizontalOffset = v; CameraActions().ApplyHorizontalOffset() end))
        panel:AddSetting(SU.SliderParams("Field of view", nil, RANGES.fov, "%d",
            function() return Camera().fov end,
            function(v) Camera().fov = v; CameraActions().ApplyFov() end))
    end
    panel:AddSetting(SU.CheckboxParams("Apply these values on login", nil,
        function() return Camera().applyOnLoad end,
        function(v) Camera().applyOnLoad = v end))
    panel:AddSetting({
        type = LAS.ST_BUTTON, label = "Apply all now", buttonText = "Apply",
        clickHandler = function() CameraActions().ApplyAll() end,
    })
end

local function AddGeneralSection(panel, LAS)
    panel:AddSetting({ type = LAS.ST_SECTION, label = "General" })
    panel:AddSetting(SU.CheckboxParams("Debug logging", nil,
        function() return SnipersFriend.state.savedVars.debug end,
        function(v) SnipersFriend.state.savedVars.debug = v end))
end

---@return boolean
function SettingsActions.Initialize()
    local LAS = _G["LibHarvensAddonSettings"]
    if not (LAS and LAS.AddAddon) then
        SnipersFriend.SlashUtils.Debug("LibHarvensAddonSettings not present - use /sf commands")
        return false
    end
    local panel = LAS:AddAddon(SnipersFriend.displayName, { allowRefresh = true })
    if not panel then return false end
    panel.author = "clubwratt"
    panel.version = SnipersFriend.version
    SnipersFriend.state.settingsPanel = panel

    AddReticleSection(panel, LAS)
    AddLimitsSection(panel, LAS)
    AddDirectSection(panel, LAS)
    AddGeneralSection(panel, LAS)
    return true
end

SnipersFriend.SettingsActions = SettingsActions
