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
        self:UpdateLetterbox(true)
        d("[CCIT] Letterbox Bars: " .. (self.sv.letterboxEnabled and "ON" or "OFF"))
    end, "Smoothly fade the 2.39:1 widescreen letterbox bars in or out.")

    LRM:RegisterEntry("CCIT", "Toggle Micro-Dot Reticle", "ccit_reticle", "/esoui/art/icons/ability_rogue_008.dds", function()
        self.sv.microReticleEnabled = not self.sv.microReticleEnabled
        self:UpdateMicroReticle()
        d("[CCIT] Micro-Dot Reticle: " .. (self.sv.microReticleEnabled and "ON" or "OFF"))
    end, "Toggle the minimalist micro-dot reticle on or off.")

    LRM:RegisterEntry("CCIT", "Show Tamrielic Clock", "ccit_clock", "/esoui/art/icons/ability_mage_051.dds", function()
        self:TriggerLoreClock(true)
    end, "Fade in the current Tamrielic date and time.")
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

    local fontChoices = { "1. ESO Default", "2. Cinematic Handwritten", "3. Tamrielic Parchment", "4. Skyrim Condensed", "5. Clean Modern Sans" }
    local fontValues = { 1, 2, 3, 4, 5 }

    local optionsData = {
        -- TAB 1: Letterbox Bars
        {
            type = "submenu",
            name = "1. Letterbox Bars",
            controls = {
                {
                    type = "checkbox",
                    name = "Enable 2.39:1 Letterbox Bars",
                    getFunc = function() return self.sv.letterboxEnabled end,
                    setFunc = function(val) self.sv.letterboxEnabled = val self:UpdateLetterbox(true) end,
                    default = self.defaults.letterboxEnabled,
                },
                {
                    type = "slider",
                    name = "Letterbox Bar Height",
                    min = 40, max = 180, step = 5,
                    getFunc = function() return self.sv.letterboxHeight end,
                    setFunc = function(val) self.sv.letterboxHeight = val self:UpdateLetterbox(false) end,
                    default = self.defaults.letterboxHeight,
                },
                {
                    type = "slider",
                    name = "Letterbox Fade Speed (ms)",
                    min = 150, max = 2000, step = 50,
                    getFunc = function() return self.sv.letterboxFadeMs end,
                    setFunc = function(val) self.sv.letterboxFadeMs = val end,
                    default = self.defaults.letterboxFadeMs,
                },
            },
        },

        -- TAB 2: Micro-Dot Reticle & Stealth Eye
        {
            type = "submenu",
            name = "2. Reticle, Stealth Eye & Interaction Prompts",
            controls = {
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
                {
                    type = "checkbox",
                    name = "Hide Sneak Text (HIDDEN / DETECTED)",
                    getFunc = function() return self.sv.hideStealthText end,
                    setFunc = function(val) self.sv.hideStealthText = val self:EnforceReticleAndStealth() end,
                    default = self.defaults.hideStealthText,
                },
                {
                    type = "slider",
                    name = "Stealth Eye Icon Opacity (%)",
                    min = 0, max = 100, step = 5,
                    getFunc = function() return math.floor(self.sv.stealthEyeAlpha * 100) end,
                    setFunc = function(val) self.sv.stealthEyeAlpha = val / 100 self:EnforceReticleAndStealth() end,
                    default = 45,
                },
            },
        },

        -- TAB 3: Fonts & Color Wheels
        {
            type = "submenu",
            name = "3. Fonts & Color Wheels (Menus, Clock, Nameplates)",
            controls = {
                {
                    type = "dropdown",
                    name = "1. Menu Font",
                    choices = fontChoices,
                    choicesValues = fontValues,
                    getFunc = function() return self.sv.menuFont end,
                    setFunc = function(val) self.sv.menuFont = val self:ApplyAllFontsAndColors() end,
                    default = self.defaults.menuFont,
                },
                {
                    type = "colorpicker",
                    name = "1. Menu Color Wheel",
                    getFunc = function() local c = self.sv.menuColor return c.r, c.g, c.b, c.a or 1 end,
                    setFunc = function(r, g, b, a) self.sv.menuColor = { r = r, g = g, b = b, a = a or 1 } self:ApplyAllFontsAndColors() end,
                    default = self.defaults.menuColor,
                },
                {
                    type = "dropdown",
                    name = "2. Lore Clock Font",
                    choices = fontChoices,
                    choicesValues = fontValues,
                    getFunc = function() return self.sv.clockFont end,
                    setFunc = function(val) self.sv.clockFont = val self:ApplyAllFontsAndColors() end,
                    default = self.defaults.clockFont,
                },
                {
                    type = "colorpicker",
                    name = "2. Lore Clock Color Wheel",
                    getFunc = function() local c = self.sv.clockColor return c.r, c.g, c.b, c.a or 1 end,
                    setFunc = function(r, g, b, a) self.sv.clockColor = { r = r, g = g, b = b, a = a or 1 } self:ApplyAllFontsAndColors() end,
                    default = self.defaults.clockColor,
                },
                {
                    type = "dropdown",
                    name = "3. Nameplate Font",
                    choices = fontChoices,
                    choicesValues = fontValues,
                    getFunc = function() return self.sv.nameplateFont end,
                    setFunc = function(val) self.sv.nameplateFont = val self:ApplyAllFontsAndColors() end,
                    default = self.defaults.nameplateFont,
                },
                {
                    type = "colorpicker",
                    name = "3. Nameplate Color Wheel",
                    getFunc = function() local c = self.sv.nameplateColor return c.r, c.g, c.b, c.a or 1 end,
                    setFunc = function(r, g, b, a) self.sv.nameplateColor = { r = r, g = g, b = b, a = a or 1 } self:ApplyAllFontsAndColors() end,
                    default = self.defaults.nameplateColor,
                },
            },
        },

        -- TAB 4: Tamrielic Lore Clock
        {
            type = "submenu",
            name = "4. Tamrielic Lore Calendar & Clock",
            controls = {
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
            },
        },
    }

    LAM:RegisterOptionControls("CCIT_OptionsPanel", optionsData)
end
