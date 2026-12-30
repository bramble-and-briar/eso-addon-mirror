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
    end, "Cycle between Vertical Bar, Radial Vignette, Missing Left/Right Eye, and Off.")

    LRM:RegisterEntry("CCIT", "Toggle 1st-Person Eye RP Mask", "ccit_eyerp", "/esoui/art/icons/ability_nightblade_010.dds", function()
        self.sv.forceFirstPersonEye = not self.sv.forceFirstPersonEye
        self:UpdateDoFAndVignette()
        d("[CCIT] 1st-Person Eye RP Mask: " .. (self.sv.forceFirstPersonEye and "ON" or "OFF"))
    end, "Toggle the half-screen missing eye mask on or off.")

    LRM:RegisterEntry("CCIT", "Toggle Day/Night Lighting Sync", "ccit_lighting", "/esoui/art/icons/ability_mage_043.dds", function()
        self.sv.dayNightSync = not self.sv.dayNightSync
        self:UpdateDayNightLighting()
        d("[CCIT] Day/Night Lighting Sync: " .. (self.sv.dayNightSync and "ON" or "OFF"))
    end, "Toggle automatic Day/Night 2D color grading.")

    LRM:RegisterEntry("CCIT", "Toggle Micro-Dot Reticle", "ccit_reticle", "/esoui/art/icons/ability_rogue_008.dds", function()
        self.sv.microReticleEnabled = not self.sv.microReticleEnabled
        self:UpdateMicroReticle()
        d("[CCIT] Micro-Dot Reticle: " .. (self.sv.microReticleEnabled and "ON" or "OFF"))
    end, "Toggle the minimalist micro-dot reticle on or off.")

    LRM:RegisterEntry("CCIT", "Cycle Compass Visibility", "ccit_compass", "/esoui/art/icons/ability_rogue_030.dds", function()
        local order = { "HIDE", "SHOW", "COMBAT", "NON_COMBAT" }
        local nextMode = "COMBAT"
        for i, v in ipairs(order) do
            if v == self.sv.compassMode then
                nextMode = order[(i % #order) + 1]
                break
            end
        end
        self.sv.compassMode = nextMode
        self:UpdateDynamicHUD()
        d("[CCIT] Compass Mode: " .. nextMode)
    end, "Cycle Compass between Hide, Show, Combat Only, and Outside Combat.")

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

    local function makeFontAndColorControls(title, fontKey, colorKey)
        return {
            {
                type = "dropdown",
                name = title .. " Font",
                choices = fontChoices,
                choicesValues = fontValues,
                getFunc = function() return self.sv[fontKey] end,
                setFunc = function(val) self.sv[fontKey] = val self:ApplyAllFontsAndColors() end,
                default = self.defaults[fontKey],
            },
            {
                type = "colorpicker",
                name = title .. " Color Wheel",
                getFunc = function()
                    local c = self.sv[colorKey]
                    return c.r, c.g, c.b, c.a or 1
                end,
                setFunc = function(r, g, b, a)
                    self.sv[colorKey] = { r = r, g = g, b = b, a = a or 1 }
                    self:ApplyAllFontsAndColors()
                end,
                default = self.defaults[colorKey],
            },
        }
    end

    local function makeMoverControls(label, key)
        return {
            {
                type = "slider",
                name = label .. " Horizontal Offset (X)",
                min = -800, max = 800, step = 10,
                getFunc = function() return self.sv.uiLayout[key].x end,
                setFunc = function(val) self.sv.uiLayout[key].x = val self:ApplyUILayout() end,
                default = 0,
            },
            {
                type = "slider",
                name = label .. " Vertical Offset (Y)",
                min = -500, max = 500, step = 10,
                getFunc = function() return self.sv.uiLayout[key].y end,
                setFunc = function(val) self.sv.uiLayout[key].y = val self:ApplyUILayout() end,
                default = 0,
            },
            {
                type = "slider",
                name = label .. " Scale (%)",
                min = 50, max = 160, step = 5,
                getFunc = function() return math.floor((self.sv.uiLayout[key].scale or 1.0) * 100) end,
                setFunc = function(val) self.sv.uiLayout[key].scale = val / 100 self:ApplyUILayout() end,
                default = 100,
            },
        }
    end

    local optionsData = {
        -- TAB 1: Letterbox & Depth of Field
        {
            type = "submenu",
            name = "1. Letterbox, Depth of Field & Vignette",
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
                {
                    type = "dropdown",
                    name = "Depth of Field & Eye RP Mode",
                    choices = { "Vertical Focus Bar", "Radial Vignette Blur", "1st-Person: Missing Left Eye", "1st-Person: Missing Right Eye", "Off" },
                    choicesValues = { "VERTICAL", "RADIAL", "BLIND_LEFT", "BLIND_RIGHT", "OFF" },
                    getFunc = function() return self.sv.dofMode end,
                    setFunc = function(val) self.sv.dofMode = val self:UpdateDoFAndVignette() end,
                    default = self.defaults.dofMode,
                },
                {
                    type = "checkbox",
                    name = "Activate Missing Eye Mask Immediately (1st-Person Toggle)",
                    getFunc = function() return self.sv.forceFirstPersonEye end,
                    setFunc = function(val) self.sv.forceFirstPersonEye = val self:UpdateDoFAndVignette() end,
                    default = self.defaults.forceFirstPersonEye,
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
                    default = 78,
                },
                {
                    type = "slider",
                    name = "Edge Vignette Opacity (%)",
                    min = 0, max = 90, step = 5,
                    getFunc = function() return math.floor(self.sv.vignetteAlpha * 100) end,
                    setFunc = function(val) self.sv.vignetteAlpha = val / 100 self:UpdateDoFAndVignette() end,
                    default = 30,
                },
            },
        },

        -- TAB 2: Day/Night 2D Color Grading
        {
            type = "submenu",
            name = "2. Day/Night 2D Color Grading",
            controls = {
                {
                    type = "checkbox",
                    name = "Auto-Sync Day/Night 2D Color Grade",
                    getFunc = function() return self.sv.dayNightSync end,
                    setFunc = function(val) self.sv.dayNightSync = val self:UpdateDayNightLighting() end,
                    default = self.defaults.dayNightSync,
                },
                {
                    type = "slider",
                    name = "Night Warm Amber Tint (%)",
                    min = 0, max = 35, step = 1,
                    getFunc = function() return math.floor(self.sv.nightWarmTintAlpha * 100) end,
                    setFunc = function(val) self.sv.nightWarmTintAlpha = val / 100 self:UpdateDayNightLighting() end,
                    default = 10,
                },
                {
                    type = "slider",
                    name = "Daytime Neutral-Density Glare Filter (%)",
                    min = 0, max = 30, step = 1,
                    getFunc = function() return math.floor(self.sv.dayNdTintAlpha * 100) end,
                    setFunc = function(val) self.sv.dayNdTintAlpha = val / 100 self:UpdateDayNightLighting() end,
                    default = 6,
                },
            },
        },

        -- TAB 3: Micro-Dot Reticle & Stealth Eye
        {
            type = "submenu",
            name = "3. Reticle, Stealth Eye & Interaction Prompts",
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
                    name = "Keep Default Crosshair Hidden (Even After Radial)",
                    getFunc = function() return self.sv.hideDefaultReticle end,
                    setFunc = function(val) self.sv.hideDefaultReticle = val self:UpdateMicroReticle() end,
                    default = self.defaults.hideDefaultReticle,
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

        -- TAB 4: Dynamic HUD & Cinematic Dialogue
        {
            type = "submenu",
            name = "4. Dynamic HUD & Cinematic Dialogue",
            controls = {
                {
                    type = "dropdown",
                    name = "Compass Visibility",
                    choices = { "Hide", "Show", "Show During Combat", "Show Outside Combat" },
                    choicesValues = { "HIDE", "SHOW", "COMBAT", "NON_COMBAT" },
                    getFunc = function() return self.sv.compassMode end,
                    setFunc = function(val) self.sv.compassMode = val self:UpdateDynamicHUD() end,
                    default = self.defaults.compassMode,
                },
                {
                    type = "dropdown",
                    name = "Player Health & Attribute Bars",
                    choices = { "Hide", "Show", "Show During Combat" },
                    choicesValues = { "HIDE", "SHOW", "COMBAT" },
                    getFunc = function() return self.sv.healthBarMode end,
                    setFunc = function(val) self.sv.healthBarMode = val self:UpdateDynamicHUD() end,
                    default = self.defaults.healthBarMode,
                },
                {
                    type = "dropdown",
                    name = "Group Tracker Visibility",
                    choices = { "Hide", "Show", "Show During Combat" },
                    choicesValues = { "HIDE", "SHOW", "COMBAT" },
                    getFunc = function() return self.sv.groupTrackerMode end,
                    setFunc = function(val) self.sv.groupTrackerMode = val self:UpdateDynamicHUD() end,
                    default = self.defaults.groupTrackerMode,
                },
                {
                    type = "checkbox",
                    name = "Hide Dialogue Window Border Boxes",
                    getFunc = function() return self.sv.hideDialogueBorders end,
                    setFunc = function(val) self.sv.hideDialogueBorders = val self:StyleDialogueWindow(false) end,
                    default = self.defaults.hideDialogueBorders,
                },
                {
                    type = "checkbox",
                    name = "Fade In Dialogue Choices After NPC Speaks",
                    getFunc = function() return self.sv.fadeDialogueChoices end,
                    setFunc = function(val) self.sv.fadeDialogueChoices = val end,
                    default = self.defaults.fadeDialogueChoices,
                },
            },
        },

        -- TAB 5: 4 Independent Fonts & Color Wheels
        {
            type = "submenu",
            name = "5. Fonts & Color Wheels (Menus, Clock, Nameplates, Dialogue)",
            controls = {
                makeFontAndColorControls("1. Menu", "menuFont", "menuColor")[1],
                makeFontAndColorControls("1. Menu", "menuFont", "menuColor")[2],
                makeFontAndColorControls("2. Lore Clock", "clockFont", "clockColor")[1],
                makeFontAndColorControls("2. Lore Clock", "clockFont", "clockColor")[2],
                makeFontAndColorControls("3. Nameplate", "nameplateFont", "nameplateColor")[1],
                makeFontAndColorControls("3. Nameplate", "nameplateFont", "nameplateColor")[2],
                makeFontAndColorControls("4. Dialogue & Subtitle", "dialogueFont", "dialogueColor")[1],
                makeFontAndColorControls("4. Dialogue & Subtitle", "dialogueFont", "dialogueColor")[2],
            },
        },

        -- TAB 6: Tamrielic Lore Clock
        {
            type = "submenu",
            name = "6. Tamrielic Lore Calendar & Clock",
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

        -- TAB 7: Built-In UI Mover & Resizer
        {
            type = "submenu",
            name = "7. Built-In UI Mover & Resizer",
            controls = {
                makeMoverControls("Reticle Interaction Text", "interact")[1],
                makeMoverControls("Reticle Interaction Text", "interact")[2],
                makeMoverControls("Reticle Interaction Text", "interact")[3],
                makeMoverControls("Quest Tracker", "quest")[1],
                makeMoverControls("Quest Tracker", "quest")[2],
                makeMoverControls("Quest Tracker", "quest")[3],
                makeMoverControls("Group Tracker", "group")[1],
                makeMoverControls("Group Tracker", "group")[2],
                makeMoverControls("Group Tracker", "group")[3],
                makeMoverControls("Health & Attribute Bars", "health")[1],
                makeMoverControls("Health & Attribute Bars", "health")[2],
                makeMoverControls("Health & Attribute Bars", "health")[3],
                makeMoverControls("Compass", "compass")[1],
                makeMoverControls("Compass", "compass")[2],
                makeMoverControls("Compass", "compass")[3],
            },
        },
    }

    LAM:RegisterOptionControls("CCIT_OptionsPanel", optionsData)
end
