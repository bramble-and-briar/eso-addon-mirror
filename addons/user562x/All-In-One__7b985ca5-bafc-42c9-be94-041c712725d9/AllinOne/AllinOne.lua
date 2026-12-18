AllinOne = {}
AllinOne.name = "AllinOne"
AllinOne.version = "23.9"
AllinOne.savedVariables = nil
AllinOne.charVariables = nil
AllinOne.defaults = {
    settingsFontSize       = 30,
    settingsFont           = "EsoUI/Common/Fonts/FTN57.otf",
    settingsOpacity        = 100,
    settingsHighlight      = "Default",
    settingsHighlightColor = { r = 214 / 255, g = 90 / 255, b = 214 / 255, a = 1 },
    settingsRemember       = true,
}
AllinOne.charDefaults = {}
AllinOne.features = {}
AllinOne.settingsVersion = 1
AllinOne.pendingKeys = {}
AllinOne.displayName = "All In One"
AllinOne.brandColor = "D65AD6"
AllinOne.brandLightColor = "EBA0EB"
AllinOne.brandColorName = "pink"

local CORE_KEYS = {}
for key in pairs(AllinOne.defaults) do CORE_KEYS[#CORE_KEYS + 1] = key end
AllinOne.coreKeys = CORE_KEYS

LibUser562:MakeAddon(AllinOne)

--------------------------------------------------
-- Icon Colors
--------------------------------------------------
local CLASS_COLORS = {
    [1]   = "E8742E",
    [2]   = "9B6BFF",
    [3]   = "D9383A",
    [4]   = "4CAF50",
    [5]   = "3FC1C9",
    [6]   = "F2C94C",
    [117] = "A4D65E",
}
local classColorDefs = {}

function AllinOne:ClassColor(classId)
    local hex = CLASS_COLORS[classId]
    if not hex then return 1, 1, 1 end
    local color = classColorDefs[classId]
    if not color then
        color = ZO_ColorDef:New(hex)
        classColorDefs[classId] = color
    end
    return color:UnpackRGB()
end

function AllinOne:ClassHex(classId)
    return CLASS_COLORS[classId] or "FFFFFF"
end

function AllinOne:AllianceColor(alliance)
    local color = GetAllianceColor and GetAllianceColor(alliance)
    if color then return color:UnpackRGB() end
    return 1, 1, 1
end

local SOCIAL_MENU  = "Social"
local HUD_MENU     = "HUD"
local MENU_ORDER   = { "ActionBar", HUD_MENU, "Gear", "Builds", "Items", "DungeonsTrials", "QualityOfLife", SOCIAL_MENU, "Antiquity", "Games", "Wheel", "Commands" }
local HUD_ORDER    = { "Trackers", "BuffsDebuffs", "Streamer" }
local SOCIAL_ORDER = { "FriendsStatus", "ChatTravel", "TitleLoop", "GuildLoop" }
local NESTED       = { "Performance", "Meter", "GroupFrames", "GroupShare", "AutoConsume", "FlappyAlliance" }

local ICON_SETTINGS = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds"
local ICON_MENU     = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_misc.dds"
local ICON_SOCIAL   = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_contacts.dds"
local ICON_HUD      = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_uiGraphics.dds"
local ICON_INFO     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_help.dds"

local FRAME_GREY = { r = 0.55, g = 0.55, b = 0.55 }

--------------------------------------------------
-- Features
--------------------------------------------------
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
    return "user" .. AllinOne:Brand("562")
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
        tooltip = "Things you can add to your HUD, the info on your screen while you play:\n" .. AllinOne:Bullets({
            "Trackers for Crux and Warmask",
            "Buffs and debuffs with timers",
            "Your quest tracker, moved where you want",
            "FPS, ping and add-on memory",
            "A message for your stream viewers",
        }) .. "\n\nEach one has its own page to turn it on.",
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
        tooltip = "Friends, guilds and titles:\n" .. AllinOne:Bullets({
            "Tells you when friends log on or off",
            "Travel to people straight from chat",
            "Swaps your title and guild on a timer",
        }) .. "\n\nEach one has its own page to turn it on.",
        options = options,
    }
end

--------------------------------------------------
-- Row Keybinds
--------------------------------------------------
local function SelectedSecondary()
    local panel = AllinOne.settingsPanel
    local opt = panel and panel.GetSelectedOption and panel:GetSelectedOption()
    local secondary = type(opt) == "table" and opt.secondary
    if type(secondary) == "table" then return secondary end
    return nil
end

local ROW_KEYBINDS = {
    {
        keybind  = "UI_SHORTCUT_SECONDARY",
        name     = function()
            local secondary = SelectedSecondary()
            if not secondary then return "" end
            if type(secondary.name) == "function" then return secondary.name() end
            return tostring(secondary.name or "")
        end,
        visible  = function() return SelectedSecondary() ~= nil end,
        callback = function()
            local secondary = SelectedSecondary()
            if secondary and type(secondary.callback) == "function" then
                PlaySound(SOUNDS.DEFAULT_CLICK)
                secondary.callback()
            end
        end,
    },
}

--------------------------------------------------
-- Settings
--------------------------------------------------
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
    local settingsPage = self:SettingsMenu(ICON_SETTINGS, { "Your saved builds", "Your wheel slots", "Your Flappy Alliance best score", "Your game records", "Your saved game Options and backup from Account Settings", "Your blocked antiquities" })
    options[#options + 1] = settingsPage
    options[#options + 1] = self:InfoMenu(nil, true)
    self:ApplyPageIcons(options)

    self:RegisterAddonSettings({
        name          = "AllinOne",
        chooseToggles = { ["Enabled"] = true, ["Character Settings"] = true },
        placement     = "main",
        menuAfter     = "SOCIAL",
        menuTitle     = AccentTitle,
        menuIcon      = ICON_MENU,
        title         = AccentTitle,
        author        = AccentAuthor,
        frameColor    = FRAME_GREY,
        options       = options,
        keybinds      = ROW_KEYBINDS,
    })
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
    AllinOne:MigrateAccentDefault()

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
