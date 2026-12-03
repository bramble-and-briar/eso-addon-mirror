AllinOne = {}
AllinOne.name = "AllinOne"
AllinOne.version = "17.6"
AllinOne.savedVariables = nil
AllinOne.charVariables = nil
AllinOne.defaults = {
    settingsFontSize       = 30,
    settingsFont           = "EsoUI/Common/Fonts/FTN57.otf",
    settingsOpacity        = 100,
    settingsHighlight      = "Custom",
    settingsHighlightColor = { r = 214 / 255, g = 90 / 255, b = 214 / 255, a = 1 },
    settingsRemember       = true,
}
AllinOne.charDefaults = {}
AllinOne.features = {}
AllinOne.settingsVersion = 1
AllinOne.pendingKeys = {}
AllinOne.displayName = "All In One"

local CORE_KEYS = {}
for key in pairs(AllinOne.defaults) do CORE_KEYS[#CORE_KEYS + 1] = key end
AllinOne.coreKeys = CORE_KEYS

LibUser562:MakeAddon(AllinOne)

local SOCIAL_MENU  = "Social"
local HUD_MENU     = "HUD"
local MENU_ORDER   = { "ActionBar", HUD_MENU, "Gear", "Builds", "Items", "DungeonsTrials", "QualityOfLife", SOCIAL_MENU, "Antiquity", "Games" }
local HUD_ORDER    = { "Trackers", "BuffsDebuffs", "Streamer" }
local SOCIAL_ORDER = { "FriendsStatus", "ChatTravel", "TitleLoop", "GuildLoop" }
local NESTED       = { "Performance", "Meter", "GroupFrames", "GroupShare", "AutoConsume", "FlappyAlliance" }

local ICON_SETTINGS = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds"
local ICON_MENU     = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_misc.dds"
local ICON_SOCIAL   = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_contacts.dds"
local ICON_HUD      = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_uiGraphics.dds"
local ICON_INFO     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_help.dds"

local FRAME_GREY = { r = 0.55, g = 0.55, b = 0.55 }

local DEFAULT_FONT = "EsoUI/Common/Fonts/FTN57.otf"

local FONT_CHOICES = LibUser562.FONT_CHOICES
AllinOne.FONT_CHOICES = FONT_CHOICES

local RainbowText = LibUser562.RainbowText
AllinOne.RainbowText = RainbowText

local function PanelCall(method)
    AllinOne:PanelCall(method)
end

--------------------------------------------------
-- Features
--------------------------------------------------
local function AnyMoving()
    for _, feature in ipairs(AllinOne.features) do
        if feature.moving then return true end
    end
    return false
end

local function CallFeatures(method, ...)
    AllinOne:CallFeatures(method, ...)
end

--------------------------------------------------
-- Placing
--------------------------------------------------
function AllinOne:SetPlacing(value)
    self.placing = value == true
    CallFeatures("OnPlacing", self.placing)
end

--------------------------------------------------
-- Stretch
--------------------------------------------------
AllinOne.STRETCH_MIN = LibUser562.STRETCH_MIN
AllinOne.STRETCH_MAX = LibUser562.STRETCH_MAX

--------------------------------------------------
-- Info
--------------------------------------------------
local function AccentTitle()
    return AllinOne:Title()
end

local function AccentAuthor()
    return "user|c" .. AllinOne:AccentHex() .. "562|r"
end

AllinOne.infoIcon = ICON_INFO

--------------------------------------------------
-- HUD
--------------------------------------------------
local function AddPages(options, list)
    for j = 1, #list do
        local option = list[j]
        if type(option) == "table" and option.type == "submenu" then option.icon = nil end
        options[#options + 1] = option
    end
end

function AllinOne:HudMenu()
    local options = {}
    if self.Trackers and type(self.Trackers.GetOptions) == "function" then AddPages(options, self.Trackers:GetOptions()) end
    if self.BuffsDebuffs and type(self.BuffsDebuffs.GetOptions) == "function" then AddPages(options, self.BuffsDebuffs:GetOptions()) end
    if self.QuestTracker and self.QualityOfLife then
        local page = self.QuestTracker:SubmenuOption()
        if page then AddPages(options, { self.QualityOfLife:AddCharacterOption(page, "questTracker") }) end
    end
    if self.Performance and type(self.Performance.GetOptions) == "function" then AddPages(options, self.Performance:GetOptions()) end
    if self.Streamer and type(self.Streamer.GetOptions) == "function" then AddPages(options, self.Streamer:GetOptions()) end
    if #options == 0 then return nil end
    return {
        type    = "submenu",
        name    = "HUD",
        icon    = ICON_HUD,
        tooltip = "Puts your trackers, buffs and debuffs, quest tracker, FPS, ping, Lua memory and a message for your viewers on screen.",
        options = options,
    }
end

--------------------------------------------------
-- Social
--------------------------------------------------
function AllinOne:SocialMenu()
    local options = {}
    for i = 1, #SOCIAL_ORDER do
        local feature = self[SOCIAL_ORDER[i]]
        if feature and type(feature.GetOptions) == "function" then
            local featureOptions = feature:GetOptions()
            for j = 1, #featureOptions do
                local option = featureOptions[j]
                if type(option) == "table" and option.type == "submenu" then option.icon = nil end
                options[#options + 1] = option
            end
        end
    end
    if #options == 0 then return nil end
    return {
        type    = "submenu",
        name    = "Social",
        icon    = ICON_SOCIAL,
        tooltip = "Tells you when friends come online, lets you travel to people from chat, and cycles your titles and guilds.",
        options = options,
    }
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function AllinOne:SettingsMenu()
    local defaults = self.defaults
    return {
        type    = "submenu",
        name    = "Settings",
        icon    = ICON_SETTINGS,
        tooltip = "Changes how this menu looks: font size, font, opacity and accent color. Also has Remember Last Page and Reset All.\n\n" .. self.SAVED_ACCOUNT_TIP,
        options = {
            {
                type    = "slider",
                name    = "Font Size",
                min     = 18, max = 44, step = 1,
                default = defaults.settingsFontSize,
                tooltip = "Default is 30.",
                getFunc = function() return self.savedVariables.settingsFontSize end,
                setFunc = function(val)
                    self.savedVariables.settingsFontSize = val
                    PanelCall("ApplyTextSize")
                end,
            },
            {
                type    = "dropdown",
                name    = "Font",
                choices = FONT_CHOICES,
                default = defaults.settingsFont,
                tooltip = "Some fonts look bigger or smaller than others, so you may need to adjust Font Size.\n\nDefault is Gamepad Medium.",
                getFunc = function() return self.savedVariables.settingsFont end,
                setFunc = function(val)
                    self.savedVariables.settingsFont = val
                    PanelCall("ApplyFont")
                end,
            },
            {
                type    = "slider",
                name    = "Opacity",
                min     = 0, max = 100, step = 5,
                default = defaults.settingsOpacity,
                tooltip = "Default is 100.",
                getFunc = function() return self.savedVariables.settingsOpacity end,
                setFunc = function(val)
                    self.savedVariables.settingsOpacity = val
                    PanelCall("ApplyOpacity")
                end,
            },
            {
                type         = "stylecolor",
                name         = RainbowText("Accent Color"),
                choices      = { "Alliance", "Custom" },
                customValue  = "Custom",
                default      = defaults.settingsHighlight,
                colorDefault = { r = 214 / 255, g = 90 / 255, b = 214 / 255 },
                details      = function()
                    local what = "Colors the settings window highlights and the All In One name in chat with "
                    if self.savedVariables.settingsHighlight == "Custom" then
                        return what .. "your color."
                    end
                    return what .. "your alliance color."
                end,
                getFunc  = function() return self.savedVariables.settingsHighlight end,
                setFunc  = function(val)
                    self.savedVariables.settingsHighlight = val
                    PanelCall("ApplyAccent")
                end,
                getColor = function()
                    local c = self.savedVariables.settingsHighlightColor
                    if type(c) == "table" then return c.r or 1, c.g or 1, c.b or 1 end
                    return 1, 1, 1
                end,
                setColor = function(r, g, b)
                    self.savedVariables.settingsHighlightColor = { r = r, g = g, b = b, a = 1 }
                    PanelCall("ApplyAccent")
                end,
            },
            {
                type    = "toggle",
                name    = "Remember Last Page",
                preset  = "YES_NO",
                default = defaults.settingsRemember,
                tooltip = "Reopens the page where you left off.",
                getFunc = function() return self.savedVariables.settingsRemember end,
                setFunc = function(val) self.savedVariables.settingsRemember = val end,
            },
            {
                type       = "button",
                name       = "|cFF3333Reset All|r",
                buttonText = "Reset All",
                details    = "Resets every All In One setting to its default.",
                confirm    = "Reset every All In One setting to its default? This can't be undone.",
                func       = function() self:ResetSettings() end,
            },
        },
    }
end

function AllinOne:SettingsPreviewControls()
    local controls = {}
    for _, feature in ipairs(self.features) do
        if type(feature.GetPreviewControls) == "function" then
            local list = feature:GetPreviewControls()
            for i = 1, #list do
                controls[#controls + 1] = list[i]
            end
        end
    end
    return controls
end

function AllinOne:CreateSettings()
    local lib = rawget(_G, "LibUser562")
    if not (lib and lib.RegisterSettings) then
        self.settingsUnavailable = true
        return
    end

    local listed = {}
    local function List(names)
        for i = 1, #names do
            local feature = self[names[i]]
            if feature then listed[feature] = true end
        end
    end
    List(MENU_ORDER)
    List(HUD_ORDER)
    List(SOCIAL_ORDER)
    List(NESTED)
    local extra = {}
    for _, feature in ipairs(self.features) do
        if not listed[feature] then extra[#extra + 1] = feature end
    end

    local options = {}
    local function AddFeatures(list)
        for _, feature in ipairs(list) do
            if type(feature.GetOptions) == "function" then
                local featureOptions = feature:GetOptions()
                for i = 1, #featureOptions do
                    options[#options + 1] = featureOptions[i]
                end
            end
        end
    end
    for i = 1, #MENU_ORDER do
        local name = MENU_ORDER[i]
        if name == SOCIAL_MENU then
            local social = self:SocialMenu()
            if social then options[#options + 1] = social end
        elseif name == HUD_MENU then
            local hud = self:HudMenu()
            if hud then options[#options + 1] = hud end
        elseif self[name] then
            AddFeatures({ self[name] })
        end
    end
    AddFeatures(extra)
    options[#options + 1] = self:SettingsMenu()
    options[#options + 1] = self:WhatsNewMenu()
    options[#options + 1] = self:InfoMenu()

    local sv = self.savedVariables
    self.settingsPanel = lib:RegisterSettings({
        name            = "AllinOne",
        chooseToggles   = { ["Enabled"] = true, ["Character Settings"] = true },
        placement       = "main",
        menuAfter       = "SOCIAL",
        menuTitle       = AccentTitle,
        menuIcon        = ICON_MENU,
        title           = AccentTitle,
        author          = AccentAuthor,
        version         = self.version,
        frameColor      = FRAME_GREY,
        previewControls = function() return AllinOne:SettingsPreviewControls() end,
        textSize        = function() return sv.settingsFontSize end,
        textFont        = function()
            local font = sv.settingsFont
            if type(font) ~= "string" or font == "" or font == DEFAULT_FONT then return nil end
            return font
        end,
        windowOpacity   = function() return sv.settingsOpacity end,
        rememberPage    = function()
            return AllinOne.forcedPage ~= nil or sv.settingsRemember == true
                or AllinOne.keepPage == true or AnyMoving()
        end,
        lastPage        = function()
            if AllinOne.forcedPage then return AllinOne.forcedPage end
            if type(sv.settingsLastPage) ~= "table" then sv.settingsLastPage = {} end
            return sv.settingsLastPage
        end,
        accentColor     = function()
            if sv.settingsHighlight ~= "Custom" then return nil end
            local c = sv.settingsHighlightColor
            if type(c) ~= "table" then return nil end
            return c.r or 1, c.g or 1, c.b or 1
        end,
        options         = options,
    })
    if not self.settingsPanel then
        self.settingsUnavailable = true
        return
    end

    local scene = self.settingsPanel.scene
    if scene then
        scene:RegisterCallback("StateChange", function(oldState, newState)
            if newState == SCENE_HIDDEN and AnyMoving() then
                AllinOne.keepPage = true
                return
            end
            if newState == SCENE_SHOWN then
                AllinOne.keepPage = nil
            end
            if newState == SCENE_SHOWN or newState == SCENE_HIDDEN then
                AllinOne.forcedPage = nil
            end
            CallFeatures("OnSettingsState", newState)
        end)
    end
end

function AllinOne:OpenPage(option, row)
    local panel = self.settingsPanel
    if not (panel and panel.Open) then return false end
    local categories = panel.categories
    if type(categories) ~= "table" then return false end
    local index
    for i = 1, #categories do
        if categories[i] == option then
            index = i
            break
        end
    end
    if not index then return false end
    self.forcedPage = { cat = index, pane = 2, rows = { row or 1 } }
    panel:Open()
    return true
end

--------------------------------------------------
-- Main Menu
--------------------------------------------------
local MENU_ENTRY_ID   = "LibUser562_AllinOne"

local function KeepBeforeAddonsSoon()
    LibUser562:KeepBeforeAddonsSoon(MENU_ENTRY_ID)
end

local function WatchMainMenu()
    LibUser562:WatchMainMenu(MENU_ENTRY_ID)
end

--------------------------------------------------
-- Access
--------------------------------------------------
local ALLOWED_ACCOUNTS = { "user562", "SGT BEAR78FH", "Zavaki Akena" }

local function IsAllowedAccount()
    return LibUser562:IsAllowedAccount(ALLOWED_ACCOUNTS)
end

--------------------------------------------------
-- Load
--------------------------------------------------
local function OnAddonLoaded(event, addonName)
    if addonName ~= AllinOne.name then return end
    if not IsAllowedAccount() then
        EVENT_MANAGER:UnregisterForEvent(AllinOne.name, EVENT_ADD_ON_LOADED)
        return
    end

    AllinOne.freshInstall = AllinOne_SavedVars == nil

    AllinOne.savedVariables = ZO_SavedVars:NewAccountWide(
        "AllinOne_SavedVars",
        1,
        nil,
        AllinOne.defaults
    )

    local sv = AllinOne.savedVariables
    if not sv.settingsAccentSwitched then
        local c = AllinOne.defaults.settingsHighlightColor
        sv.settingsHighlight = "Custom"
        sv.settingsHighlightColor = { r = c.r, g = c.g, b = c.b, a = 1 }
        sv.settingsAccentSwitched = true
    end

    AllinOne.charVariables = ZO_SavedVars:NewCharacterIdSettings(
        "AllinOne_CharVars",
        1,
        nil,
        AllinOne.charDefaults
    )

    AllinOne:CheckSavedVersions()

    CallFeatures("Init")

    local settingsOk, settingsErr = pcall(function() AllinOne:CreateSettings() end)
    if not settingsOk then
        AllinOne.settingsUnavailable = true
        AllinOne.settingsError = tostring(settingsErr)
    end

    if settingsOk then WatchMainMenu() end

    EVENT_MANAGER:RegisterForEvent(AllinOne.name, EVENT_PLAYER_ACTIVATED,
        function(_, initial)
            CallFeatures("OnPlayerActivated", initial)
            KeepBeforeAddonsSoon()
        end)

    EVENT_MANAGER:UnregisterForEvent(AllinOne.name, EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent(AllinOne.name, EVENT_ADD_ON_LOADED, OnAddonLoaded)
