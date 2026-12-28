function CCIT:InitSettingsAndRadial()
    self:RegisterRadialEntries()
    self:BuildAddonMenu()
end

function CCIT:RegisterRadialEntries()
    local LRM = LibRadialMenu
    if not LRM then return end

    LRM:RegisterAddon("CCIT", "Cinematic Immersion")

    LRM:RegisterEntry("CCIT", "Toggle Letterbox Bars", "ccit_letterbox", "/esoui/art/icons/ability_nightblade_015.dds", function()
        self.sv.letterboxEnabled = not self.sv.letterboxEnabled
        self:UpdateLetterbox()
        d("[CCIT] Letterbox Bars: " .. (self.sv.letterboxEnabled and "ON" or "OFF"))
    end, "Toggle the 2.39:1 widescreen letterbox bars on or off.")

    LRM:RegisterEntry("CCIT", "Cycle Depth of Field / Eye RP", "ccit_dof", "/esoui/art/icons/ability_mage_065.dds", function()
        local order = { "VERTICAL", "RADIAL", "BLIND_LEFT", "BLIND_RIGHT", "OFF" }
        local nextMode = "VERTICAL"
        for i, v in ipairs(order) do
            if v == self.sv.dofMode then
                nextMode = order[(i % #order) + 1]
                break
            end
        end
        self.sv.dofMode = nextMode
        self:UpdateDoFAndVignette()
        d("[CCIT] Depth of Field Mode: " .. nextMode)
    end, "Cycle between Vertical Bar, Radial, Missing Left/Right Eye, and Off.")

    LRM:RegisterEntry("CCIT", "Toggle Dynamic Camera", "ccit_cam", "/esoui/art/icons/ability_rogue_030.dds", function()
        self.sv.dynamicCameraEnabled = not self.sv.dynamicCameraEnabled
        self:UpdateCameraState()
        d("[CCIT] Dynamic Camera: " .. (self.sv.dynamicCameraEnabled and "ON" or "OFF"))
    end, "Toggle automatic camera framing offsets on or off.")

    LRM:RegisterEntry("CCIT", "Switch Camera Preset / Custom", "ccit_campreset", "/esoui/art/icons/ability_rogue_018.dds", function()
        self.sv.camPresetMode = (self.sv.camPresetMode == "CINEMATIC") and "CUSTOM" or "CINEMATIC"
        self:UpdateCameraState()
        d("[CCIT] Camera Mode: " .. self.sv.camPresetMode)
    end, "Toggle between Cinematic Director Preset and Custom Camera Sliders.")

    LRM:RegisterEntry("CCIT", "Toggle Day/Night Lighting Sync", "ccit_lighting", "/esoui/art/icons/ability_mage_043.dds", function()
        self.sv.dayNightSync = not self.sv.dayNightSync
        self:UpdateDayNightLighting()
        d("[CCIT] Day/Night Lighting Sync: " .. (self.sv.dayNightSync and "ON" or "OFF"))
    end, "Toggle automatic Day/Night HDR brightness and color tint.")

    LRM:RegisterEntry("CCIT", "Toggle Micro-Dot Reticle", "ccit_reticle", "/esoui/art/icons/ability_rogue_008.dds", function()
        self.sv.microReticleEnabled = not self.sv.microReticleEnabled
        self:UpdateMicroReticle()
        d("[CCIT] Micro-Dot Reticle: " .. (self.sv.microReticleEnabled and "ON" or "OFF"))
    end, "Toggle the minimalist micro-dot reticle on or off.")

    LRM:RegisterEntry("CCIT", "Toggle Dynamic HUD", "ccit_hud", "/esoui/art/icons/ability_nightblade_008.dds", function()
        self.sv.dynamicHudEnabled = not self.sv.dynamicHudEnabled
        self:UpdateDynamicHUD()
        d("[CCIT] Dynamic HUD: " .. (self.sv.dynamicHudEnabled and "ON" or "OFF"))
    end, "Toggle automatic compass hiding outside combat.")

    LRM:RegisterEntry("CCIT", "Show Tamrielic Clock", "ccit_clock", "/esoui/art/icons/ability_mage_051.dds", function()
        self:TriggerLoreClock(true)
    end, "Display the current Tamrielic date and time.")
end

function CCIT:BuildAddonMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Cinematic Camera Immersion and Tweaks",
        displayName = "Cinematic Camera Immersion and Tweaks",
        author = "THUNDARRMONKEY",
        version = self.version,
        registerForRefresh = true,
        registerForDefaults = true,
    }

    LAM:RegisterAddonPanel("CCIT_OptionsPanel", panelData)

    local optionsData = {
        { type = "header", name = "Letterbox & Depth of Field" },
        {
            type = "checkbox",
            name = "Enable 2.39:1 Letterbox Bars",
            getFunc = function() return self.sv.letterboxEnabled end,
            setFunc = function(val) self.sv.letterboxEnabled = val self:UpdateLetterbox() end,
            default = self.defaults.letterboxEnabled,
        },
        {
            type = "slider",
            name = "Letterbox Bar Height",
            min = 40, max = 180, step = 5,
            getFunc = function() return self.sv.letterboxHeight end,
            setFunc = function(val) self.sv.letterboxHeight = val self:UpdateLetterbox() end,
            default = self.defaults.letterboxHeight,
        },
        {
            type = "dropdown",
            name = "Depth of Field & 1st-Person Eye RP Mode",
            choices = { "Vertical Focus Bar", "Radial Vignette Blur", "1st-Person: Missing Left Eye", "1st-Person: Missing Right Eye", "Off" },
            choicesValues = { "VERTICAL", "RADIAL", "BLIND_LEFT", "BLIND_RIGHT", "OFF" },
            getFunc = function() return self.sv.dofMode end,
            setFunc = function(val) self.sv.dofMode = val self:UpdateDoFAndVignette() end,
            default = self.defaults.dofMode,
        },
        {
            type = "slider",
            name = "Vertical Focus Bar Width",
            min = 200, max = 1200, step = 20,
            getFunc = function() return self.sv.dofFocusWidth end,
            setFunc = function(val) self.sv.dofFocusWidth = val self:UpdateDoFAndVignette() end,
            default = self.defaults.dofFocusWidth,
        },
        {
            type = "slider",
            name = "Vertical Focus Horizontal Offset (X)",
            min = -500, max = 500, step = 10,
            getFunc = function() return self.sv.dofOffsetX end,
            setFunc = function(val) self.sv.dofOffsetX = val self:UpdateDoFAndVignette() end,
            default = self.defaults.dofOffsetX,
        },
        {
            type = "slider",
            name = "Depth of Field Blur Intensity (%)",
            min = 10, max = 100, step = 2,
            getFunc = function() return math.floor(self.sv.dofIntensity * 100) end,
            setFunc = function(val) self.sv.dofIntensity = val / 100 self:UpdateDoFAndVignette() end,
            default = 72,
        },
        {
            type = "slider",
            name = "Edge Vignette Opacity (%)",
            min = 0, max = 90, step = 5,
            getFunc = function() return math.floor(self.sv.vignetteAlpha * 100) end,
            setFunc = function(val) self.sv.vignetteAlpha = val / 100 self:UpdateDoFAndVignette() end,
            default = 25,
        },

        { type = "header", name = "Day/Night HDR & Color Grading" },
        {
            type = "checkbox",
            name = "Auto-Sync HDR Brightness & 2D Color Grade",
            getFunc = function() return self.sv.dayNightSync end,
            setFunc = function(val) self.sv.dayNightSync = val self:UpdateDayNightLighting() end,
            default = self.defaults.dayNightSync,
        },
        {
            type = "slider",
            name = "Daytime HDR Scene Brightness",
            min = 20, max = 100, step = 2,
            getFunc = function() return self.sv.dayHdrBrightness end,
            setFunc = function(val) self.sv.dayHdrBrightness = val self:UpdateDayNightLighting() end,
            default = self.defaults.dayHdrBrightness,
        },
        {
            type = "slider",
            name = "Nighttime HDR Scene Brightness",
            min = 20, max = 100, step = 2,
            getFunc = function() return self.sv.nightHdrBrightness end,
            setFunc = function(val) self.sv.nightHdrBrightness = val self:UpdateDayNightLighting() end,
            default = self.defaults.nightHdrBrightness,
        },
        {
            type = "slider",
            name = "Night Warm Amber Tint (%)",
            min = 0, max = 30, step = 1,
            getFunc = function() return math.floor(self.sv.nightWarmTintAlpha * 100) end,
            setFunc = function(val) self.sv.nightWarmTintAlpha = val / 100 self:UpdateDayNightLighting() end,
            default = 8,
        },

        { type = "header", name = "Micro-Dot Reticle & Silent Prompts" },
        {
            type = "checkbox",
            name = "Enable Micro-Dot Reticle",
            getFunc = function() return self.sv.microReticleEnabled end,
            setFunc = function(val) self.sv.microReticleEnabled = val self:UpdateMicroReticle() end,
            default = self.defaults.microReticleEnabled,
        },
        {
            type = "slider",
            name = "Micro-Dot Size (px)",
            min = 2, max = 16, step = 1,
            getFunc = function() return self.sv.reticleSize end,
            setFunc = function(val) self.sv.reticleSize = val self:UpdateMicroReticle() end,
            default = self.defaults.reticleSize,
        },
        {
            type = "slider",
            name = "Micro-Dot Opacity (%)",
            min = 5, max = 100, step = 5,
            getFunc = function() return math.floor(self.sv.reticleAlpha * 100) end,
            setFunc = function(val) self.sv.reticleAlpha = val / 100 self:UpdateMicroReticle() end,
            default = 25,
        },
        {
            type = "checkbox",
            name = "Hide Floating Reticle Interaction Text",
            getFunc = function() return self.sv.silentInteractPrompts end,
            setFunc = function(val) self.sv.silentInteractPrompts = val end,
            default = self.defaults.silentInteractPrompts,
        },

        { type = "header", name = "Dynamic Camera Framing" },
        {
            type = "checkbox",
            name = "Enable Dynamic Camera Offsets",
            getFunc = function() return self.sv.dynamicCameraEnabled end,
            setFunc = function(val) self.sv.dynamicCameraEnabled = val self:UpdateCameraState() end,
            default = self.defaults.dynamicCameraEnabled,
        },
        {
            type = "dropdown",
            name = "Camera Framing Mode",
            choices = { "Cinematic Director Preset", "Custom Landing Sliders" },
            choicesValues = { "CINEMATIC", "CUSTOM" },
            getFunc = function() return self.sv.camPresetMode end,
            setFunc = function(val) self.sv.camPresetMode = val self:UpdateCameraState() end,
            default = self.defaults.camPresetMode,
        },
        {
            type = "slider",
            name = "Custom Exploration Horizontal Offset",
            min = -100, max = 100, step = 5,
            getFunc = function() return math.floor(self.sv.exploreHoriz * 100) end,
            setFunc = function(val) self.sv.exploreHoriz = val / 100 self:UpdateCameraState() end,
            default = 65,
        },
        {
            type = "slider",
            name = "Custom Exploration Vertical Offset",
            min = -100, max = 100, step = 5,
            getFunc = function() return math.floor(self.sv.exploreVert * 100) end,
            setFunc = function(val) self.sv.exploreVert = val / 100 self:UpdateCameraState() end,
            default = -10,
        },
        {
            type = "slider",
            name = "Custom Stealth Horizontal Offset",
            min = -100, max = 100, step = 5,
            getFunc = function() return math.floor(self.sv.stealthHoriz * 100) end,
            setFunc = function(val) self.sv.stealthHoriz = val / 100 self:UpdateCameraState() end,
            default = 75,
        },
        {
            type = "slider",
            name = "Custom Combat Horizontal Offset",
            min = -100, max = 100, step = 5,
            getFunc = function() return math.floor(self.sv.combatHoriz * 100) end,
            setFunc = function(val) self.sv.combatHoriz = val / 100 self:UpdateCameraState() end,
            default = 35,
        },
        {
            type = "slider",
            name = "Custom Mounted Horizontal Offset",
            min = -100, max = 100, step = 5,
            getFunc = function() return math.floor(self.sv.mountHoriz * 100) end,
            setFunc = function(val) self.sv.mountHoriz = val / 100 self:UpdateCameraState() end,
            default = 0,
        },

        { type = "header", name = "Dynamic HUD, Fonts & Lore Clock" },
        {
            type = "checkbox",
            name = "Auto-Hide Compass Outside Combat",
            getFunc = function() return self.sv.dynamicHudEnabled end,
            setFunc = function(val) self.sv.dynamicHudEnabled = val self:UpdateDynamicHUD() end,
            default = self.defaults.dynamicHudEnabled,
        },
        {
            type = "dropdown",
            name = "Menu & Clock Font Style",
            choices = { "1. ESO Default", "2. Cinematic Handwritten", "3. Tamrielic Parchment", "4. Skyrim Condensed", "5. Clean Modern Sans" },
            choicesValues = { 1, 2, 3, 4, 5 },
            getFunc = function() return self.sv.selectedFont end,
            setFunc = function(val) self.sv.selectedFont = val self:ApplySelectedFont() end,
            default = self.defaults.selectedFont,
        },
        {
            type = "checkbox",
            name = "Enable 6-Hour & Zone-Load Lore Clock",
            getFunc = function() return self.sv.loreClockEnabled end,
            setFunc = function(val) self.sv.loreClockEnabled = val end,
            default = self.defaults.loreClockEnabled,
        },
        {
            type = "slider",
            name = "Clock Display Duration (Seconds)",
            min = 2, max = 15, step = 1,
            getFunc = function() return math.floor(self.sv.clockFadeDuration / 1000) end,
            setFunc = function(val) self.sv.clockFadeDuration = val * 1000 end,
            default = 5,
        },
    }

    LAM:RegisterOptionControls("CCIT_OptionsPanel", optionsData)
end

