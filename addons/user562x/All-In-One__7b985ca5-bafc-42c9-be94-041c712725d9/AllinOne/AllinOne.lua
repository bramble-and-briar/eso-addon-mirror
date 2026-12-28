AllinOne = {}
AllinOne.name = "AllinOne"
AllinOne.version = "26"
AllinOne.savedVariables = nil
AllinOne.charVariables = nil
AllinOne.defaults = {
    settingsFontSize       = 30,
    settingsFont           = "EsoUI/Common/Fonts/FTN57.otf",
    settingsOpacity        = 100,
    settingsHighlight      = "Alliance",
    settingsHighlightColor = { r = 1, g = 1, b = 1, a = 1 },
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
local MENU_ORDER   = { "ActionBar", HUD_MENU, "Gear", "Builds", "Items", "DungeonsTrials", "QualityOfLife", SOCIAL_MENU, "Antiquity", "Wheel", "Games", "Commands" }
local HUD_ORDER    = { "Trackers", "BuffsDebuffs", "Streamer" }
local SOCIAL_ORDER = { "FriendsStatus", "ChatTravel", "TitleLoop", "GuildLoop" }
local NESTED       = { "Performance", "Meter", "GroupFrames", "GroupShare", "AutoConsume", "FlappyAlliance" }

local ICON_SETTINGS = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds"
local ICON_MENU     = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_misc.dds"
local ICON_INFO     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_help.dds"

local FRAME_GREY = { r = 0.55, g = 0.55, b = 0.55 }

--------------------------------------------------
-- Features
--------------------------------------------------
local function CallFeatures(method, ...)
    AllinOne:CallFeatures(method, ...)
end

--------------------------------------------------
-- Windows
--------------------------------------------------
local GLASS_SIDE   = 16
local GLASS_TOP    = 10
local GLASS_BOTTOM = 14
local PANE_CORNER  = 18

function AllinOne:CreatePane(name, parent, level)
    if LibUser562.CreateCard then return { control = LibUser562:CreateCard(name, parent, level) } end
    local box = self:CreateRoundBox(name, parent, level)
    box:SetFillColor(0, 0, 0, 0.85 * (self.savedVariables.settingsOpacity or 100) / 100)
    box:SetCorner(PANE_CORNER)
    return box
end

function AllinOne:CreateGlass(name, root, frame, scene)
    if not LibUser562.CreateGlass then return nil end
    local glass = LibUser562:CreateGlass(name, frame, GLASS_SIDE, GLASS_TOP, GLASS_BOTTOM)
    glass.window:SetDrawTier(DT_HIGH)
    root:SetDrawLevel(1)
    scene:AddFragment(UNIFORM_BLUR_FRAGMENT)
    scene:AddFragment(ZO_SimpleSceneFragment:New(glass.window))
    return glass
end

function AllinOne:RefreshGlass(glass, height)
    if not glass then return end
    glass:SetGlowLimit(height)
    glass:SetAccent(self:AccentRGB())
    glass:SetOpacity((self.savedVariables.settingsOpacity or 100) / 100)
end

--------------------------------------------------
-- Screen Boxes
--------------------------------------------------
local SCREEN_CORNER = 1.4

function AllinOne:CreateScreenBox(name, parent, level)
    if self.CreateGlassBox then return self:CreateGlassBox(name, parent, level) end
    return self:CreateRoundBox(name, parent, level)
end

function AllinOne:StyleScreenBox(box, opacity, corner)
    if box.SetGlow then
        box:SetOpacity(opacity)
        if corner then box:SetCorner(corner * SCREEN_CORNER) end
    else
        box:SetFillColor(0, 0, 0, opacity)
        if corner then box:SetCorner(corner) end
    end
end

function AllinOne:LayerScreenBox(box, layer, level)
    if box.SetLayer then
        box:SetLayer(layer, level)
        return
    end
    for i = 1, #box.fill do
        box.fill[i]:SetDrawLayer(layer)
        box.fill[i]:SetDrawLevel(level)
    end
    for i = 1, #box.edge do
        box.edge[i]:SetDrawLayer(layer)
        box.edge[i]:SetDrawLevel(level + 1)
    end
end

function AllinOne:ClearScreenEdge(box, r, g, b, a)
    if box.HideEdge then
        box:HideEdge()
    else
        box:SetEdgeColor(r, g, b, a)
    end
end

--------------------------------------------------
-- Placing
--------------------------------------------------
function AllinOne:SetPlacing(value)
    self.placing = value == true
    CallFeatures("OnPlacing", self.placing)
end

--------------------------------------------------
-- New Previews
--------------------------------------------------
local raised = {}
local raiseWatched = false

local function LowerPreviews(_, newState)
    if newState ~= SCENE_HIDDEN then return end
    for control, tier in pairs(raised) do
        control:SetDrawTier(tier)
        raised[control] = nil
    end
end

function AllinOne:RaiseNewPreview(feature)
    local scene = self.settingsPanel and self.settingsPanel.scene
    if not (scene and scene:IsShowing()) then return end
    if not raiseWatched then
        raiseWatched = true
        scene:RegisterCallback("StateChange", LowerPreviews)
    end
    local controls = feature:GetPreviewControls()
    for i = 1, #controls do
        local control = controls[i]
        raised[control] = control:GetDrawTier()
        control:SetDrawTier(DT_MEDIUM)
    end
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
            local social = self.SocialMenu and self:SocialMenu()
            if social then options[#options + 1] = social end
        elseif name == HUD_MENU then
            local hud = self.HudMenu and self:HudMenu()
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

    AllinOne.charVariables = ZO_SavedVars:NewCharacterIdSettings(
        "AllinOne_CharVars",
        1,
        nil,
        AllinOne.charDefaults
    )

    AllinOne:CheckSavedVersions()
    if AllinOne.savedVariables.settingsHighlight == "Default" then AllinOne.savedVariables.settingsHighlight = "Alliance" end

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
