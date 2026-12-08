local appVersion = 0 -- bump this on each update
local name = "Trial Alerts"
local info = "What's New:\nAdded some feature."
local isLoaded = false
local isMenuOpen = false


--[[
<Font name="ZoFontGamepad61" font="$(GAMEPAD_MEDIUM_FONT)|$(GP_61)|soft-shadow-thick"/>--starting font size for notification
<Font name="ZoFontGamepad54" font="$(GAMEPAD_MEDIUM_FONT)|$(GP_54)|soft-shadow-thick"/>
<Font name="ZoFontGamepad42" font="$(GAMEPAD_MEDIUM_FONT)|$(GP_42)|soft-shadow-thick"/>
<Font name="ZoFontGamepad36" font="$(GAMEPAD_MEDIUM_FONT)|$(GP_36)|soft-shadow-thick"/>--starting font size for box
<Font name="ZoFontGamepad34" font="$(GAMEPAD_MEDIUM_FONT)|$(GP_34)|soft-shadow-thick"/>
<Font name="ZoFontGamepad27" font="$(GAMEPAD_MEDIUM_FONT)|$(GP_27)|soft-shadow-thick"/>

<!--this is for the loud obnoxious notifications-->
trialTrackLoud
trialTrackLoudNotify

<!--this is for the normal notifications-->
trialTrackNorm
trialTrackNormNotify

<!--this is the trial lead box-->
trialTrackBox
trialTrackBoxNotify1
trialTrackBoxNotify2
trialTrackBoxNotify3
trialTrackBoxNotify4
trialTrackBoxNotify5
]]
trialAlerts = {}

trialAlerts.appName = "trialAlerts"

trialAlerts.defaults = {
    xAxisTextLoud = 0,
    yAxisTextLoud = 175,
    xAxisTextNorm = 0,
    yAxisTextNorm = 110,
    xAxisTextBox = 600,
    yAxisTextBox = 400,
    uiSizeLoud = 6,
    uiSizeNorm = 4,
    uiSizeBox = 2,
    lastSeenVersion = 0,
    notificationType = "Obnoxious"
}

local sizeStages = {
    { font = "$(GP_27)" },
    { font = "$(GP_34)" },
    { font = "$(GP_36)" },
    { font = "$(GP_42)" },
    { font = "$(GP_54)" },
    { font = "$(GP_61)" }
}

local notificationType = {
    "Obnoxious",
    "Normal",
    "Trial Lead"
}

--print message to games chat box
function trialAlerts.printMessage(msg)
    local chat = LibChatMessage(trialAlerts.appName, "MA")
    chat:Print(msg)
end

--clean player names, remove last 2 characters, ^N ^M ^F
function trialAlerts.cleanName(str)
    return str:sub(1, -4)
end

--check if LibNotify is available
local function isLibAvailable()
    if LibNotify and (type(LibNotify.notifyForAddonPlease) == "function" and type(LibNotify.postUpdateNotification) == "function") then
        return true
    else
        return false
    end
end

--when UI opens
local function onMenuOpened()
    isMenuOpen = true
    trialTrackLoud:SetHidden(true)
    trialTrackNorm:SetHidden(true)
    trialTrackBox:SetHidden(true)
end

--when UI closes
local function onMenuClosed()
    isMenuOpen = false
    --todo: decide how and what to show
    trialTrackLoud:SetHidden(false)
    trialTrackNorm:SetHidden(false)
    trialTrackBox:SetHidden(false)
end

--scene state change, handle UI opening and closing
local function onSceneStateChange(scene, oldState, newState)
    if isLoaded then
        local sceneName = SCENE_MANAGER:GetCurrentScene():GetName()

        if sceneName == "hud" then
            if  newState == SCENE_HIDING then onMenuOpened()
            elseif  newState == SCENE_HIDDEN then onMenuClosed()
            end
        end
    end
end

--set text area screen position at start up
local function setAnchorStartup(anchorChoice, x, y)
    anchorChoice:ClearAnchors()
    anchorChoice:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

--set text area screen position in options
local function setAnchor(anchorChoice, x, y)
    --todo: may need to set text here for example while moving
    anchorChoice:SetHidden(false)
    zo_callLater(function () if isMenuOpen == true then anchorChoice:SetHidden(true) end end, 2000)
    anchorChoice:ClearAnchors()
    anchorChoice:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

local function updateTrackerSize(textArea, stage)

    local s = sizeStages[stage] or sizeStages[6]
    textArea:SetFont("$(GAMEPAD_BOLD_FONT)|" .. s.font .. "|soft-shadow-thick")
end

--todo: register and unregister notifications based on which trial player is in

--register for notifications
local function registerAlerts()
    EVENT_MANAGER:RegisterForEvent("ripProc", EVENT_EFFECT_CHANGED, effectReport)
    EVENT_MANAGER:AddFilterForEvent("ripProc", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, riposteAbilityID)
end

--unregister for notifications
local function unRegisterAlerts()
    EVENT_MANAGER:UnregisterForEvent("ripProc", EVENT_EFFECT_CHANGED)
end

--setup options menu
local function createOptions()

    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Trial Alerts",
        displayName = "Trial Alerts",
        author = "codewarrior82",
        registerForRefresh = true,
        registerForDefaults = true,
    }

    local optionsData = {
        {
            type = "description",
            title = "Add-On Settings",
            width = "full",
        },
        {
            type = "divider",
            height = 0,
            width = "full",
        },
        --add options here
        {
            type = "dropdown",
            name = "Notification Type",
            tooltip = "Choose between different types of notifications.\n\nOBNOXIOUS notifications are loud and proud, you cannot miss it, it will tell you exactly when to do a mechanic and how to do it.\n\nNORMAL notifications just tell you that a mechanic is happening without guiding you to take a specific action.\n\nTRIAL LEAD is a smaller box type panel, you still get the same notifications as normal but in a much more discreet way that takes up less screen space.",
            choices = notificationType,
            getFunc = function() return trialAlerts.savedVariables.type end,
            setFunc = function(var) trialAlerts.savedVariables.type = var end,
            --default = trialAlerts.defaults.notificationType
        },
        {
            type = "slider",
            name = "Text Size Normal",
            tooltip = "Adjust the text size of the NORMAL style notifications.",
            min = 1, max = 6, step = 1,
            getFunc = function()
                return trialAlerts.savedVariables.uiSizeNorm
            end,
            setFunc = function(value)
                trialAlerts.savedVariables.uiSizeNorm = value
                updateTrackerSize(trialTrackNormNotify, value)
                setAnchor(trialTrackNorm, trialAlerts.savedVariables.xAxisTextNorm, trialAlerts.savedVariables.yAxisTextNorm)
            end,
            default = trialAlerts.defaults.uiSizeNorm,
        },
        {
            type = "divider",
            height = 0,
            width = "full",
        }
    }

    LAM:RegisterAddonPanel("Trial Alerts", panelData)
    LAM:RegisterOptionControls("Trial Alerts", optionsData)
end

--notify about update when player activates
local function activated()

    --notify that there has been an update the first time addon is loaded and there is a mismatch in versions
    if trialAlerts.savedVariables.lastSeenVersion ~= appVersion then
        zo_callLater(function() LibNotify.postUpdateNotification(trialAlerts.appName, info, name) end, 500)
        trialAlerts.savedVariables.lastSeenVersion = appVersion
    end
end

--an addon has loaded
local function onAddOnLoaded(event, name)

    --if add-on loaded was not this add-on quit
    if name ~= trialAlerts.appName then
        return
    end

    --unregister for notifications of add-on loaded
    EVENT_MANAGER:UnregisterForEvent(trialAlerts.appName, EVENT_ADD_ON_LOADED)

    --load saved variables
    trialAlerts.savedVariables = ZO_SavedVars:NewCharacterIdSettings("trialAlertsAddonVars", 1, "Settings", trialAlerts.defaults, GetUnitName("player"))

    --setup add on menu options
    createOptions()

    --notify about new library
    if not isLibAvailable() then
        zo_callLater(function() trialAlerts.printMessage("add-on Disabled") trialAlerts.printMessage("Please install LibNotify from the browse add-ons menu") end, 500)
        return
    elseif isLibAvailable() then
        --notify that add-on has been loaded
        zo_callLater(function() trialAlerts.printMessage("add-on loaded") end, 500)
    end

    --setup text field areas
    trialTrackLoud:SetMovable(true)
    trialTrackLoudNotify:SetText("Hello from Loud Obnoxious")
    trialTrackLoud:SetHidden(false)
    updateTrackerSize(trialTrackLoudNotify, trialAlerts.savedVariables.uiSizeLoud)

    trialTrackNorm:SetMovable(true)
    trialTrackNormNotify:SetText("Hello from normal notify")
    trialTrackNorm:SetHidden(false)
    updateTrackerSize(trialTrackNormNotify, trialAlerts.savedVariables.uiSizeNorm)

    trialTrackBox:SetMovable(true)
    trialTrackBoxNotify1:SetText("hi box 1")
    trialTrackBoxNotify2:SetText("hi box 2")
    trialTrackBoxNotify3:SetText("hi box 3")
    trialTrackBoxNotify4:SetText("hi box 4")
    trialTrackBoxNotify5:SetText("hi box 5")
    trialTrackBox:SetHidden(false)
    updateTrackerSize(trialTrackBoxNotify1, trialAlerts.savedVariables.uiSizeBox)
    updateTrackerSize(trialTrackBoxNotify2, trialAlerts.savedVariables.uiSizeBox)
    updateTrackerSize(trialTrackBoxNotify3, trialAlerts.savedVariables.uiSizeBox)
    updateTrackerSize(trialTrackBoxNotify4, trialAlerts.savedVariables.uiSizeBox)
    updateTrackerSize(trialTrackBoxNotify5, trialAlerts.savedVariables.uiSizeBox)

    --setup text areas place on screen
    setAnchorStartup(trialTrackLoud, trialAlerts.savedVariables.xAxisTextLoud, trialAlerts.savedVariables.yAxisTextLoud)
    setAnchorStartup(trialTrackNorm, trialAlerts.savedVariables.xAxisTextNorm, trialAlerts.savedVariables.yAxisTextNorm)
    setAnchorStartup(trialTrackBox, trialAlerts.savedVariables.xAxisTextBox, trialAlerts.savedVariables.yAxisTextBox)

    --todo: register combat alerts ? probably best to monitor zone change and register/ unregister notifications based on the zone
    --registerAlerts()

    --register for notifications of menu or map opening
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", onSceneStateChange)

    --register for activation notifications, leaving this always active
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName, EVENT_PLAYER_ACTIVATED, activated)

    --set is loaded boolean for use later, to stop scene change hiding tracker icon at first load in
    zo_callLater(function () isLoaded = true end, 2000)
end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(trialAlerts.appName, EVENT_ADD_ON_LOADED, onAddOnLoaded)
