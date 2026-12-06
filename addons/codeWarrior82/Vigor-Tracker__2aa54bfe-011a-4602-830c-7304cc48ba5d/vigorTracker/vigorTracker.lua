local appName = "vigorTracker"
local appVersion = 0 -- bump this on each update
local name = "Vigor Tracker"
local info = "What's New:\nAdded option."

local isLoaded = false
local isMenuOpen = false
local isRunning = false
local vigorAbilityID = 61509
local isInCombat = false

vigorTracker = {}

vigorTracker.defaults = {
    trackVig = true,
    yAxisText = 400,
    xAxisText = 1100,
    lastSeenVersion = 0
}

--print message to chat box
local function printMessage(msg)
    local chat = LibChatMessage(appName, "MA")
    chat:Print(msg)
end

--clean player names
local function cleanName(str)
    return str:sub(1, -4)
end

--check if LibNotify is available
local function isLibAvailable()
    if LibNotify and type(LibNotify.notifyForAddonPlease) == "function" then
        return true
    else 
        return false
    end
end

--when UI opens
local function onMenuOpened()
    isMenuOpen = true
    vigTrackText:SetHidden(true)
end

--when UI closes
local function onMenuClosed()
    isMenuOpen = false
    if vigorTracker.savedVariables.trackvig and isRunning then
        vigTrackText:SetHidden(false)
    end
end

--scene state change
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

--change anchor to move around the screen at app start
local function setAnchorStartupIcon(x, y)  
    vigTrack:ClearAnchors()
    vigTrack:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

--change icon anchor to move text around the screen
local function setAnchorIcon(x, y)  
    vigTrackText:SetHidden(false)
    zo_callLater(function () if isMenuOpen == true then vigTrackText:SetHidden(true) end end, 2000)
    vigTrack:ClearAnchors()
    vigTrack:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

--report when new effect is gained
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, 
    effectType, abilityType, statusEffectType, unitName, unitID, abilityID)

    local nameTmp = GetUnitName("player")

    if nameTmp ~= cleanName(unitName) or abilityID ~= vigorAbilityID then return end

    if not vigorTracker.savedVariables.trackVig then return end

    --vigor started
    if changeType == 1 and isInCombat then
        --vigor started
        --display text
        isRunning = true
        vigTrackText:SetHidden(true)

    --vigor ended
    elseif changeType == 2 and isInCombat then
        --vigor ended
        --hide text
        isRunning = false
        if vigorTracker.savedVariables.trackVig then
            vigTrackText:SetHidden(false)
        end
    end

end

--when player is in and out of combat
local function onPlayerCombatState(event, inCombat)

    isInCombat = inCombat

    --if player is not in combat hide text area
    if not inCombat then
        wardTrackShieldTextWarding:SetHidden(true)
        vigTrackText:SetHidden(true)
    end
end

--register for notifications
local function registerAlerts()
    EVENT_MANAGER:RegisterForEvent("comEvent", EVENT_PLAYER_COMBAT_STATE, onPlayerCombatState)
    EVENT_MANAGER:RegisterForEvent("vigorHeal", EVENT_EFFECT_CHANGED, effectReport)
    EVENT_MANAGER:AddFilterForEvent("vigorHeal", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, vigorAbilityID)
end

--unregister for notifications
local function unRegisterAlerts()
    EVENT_MANAGER:UnregisterForEvent("comEvent", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("vigorHeal", EVENT_EFFECT_CHANGED)
end

--setup options menu
local function createOptions()

    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Vigor Tracker",
        displayName = "Vigor Tracker",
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
        {
            type = "checkbox",
            name = "Track Heal",
            tooltip = "Displays a notification when Vigor's heal ends.",
            getFunc = function()
                return vigorTracker.savedVariables.trackVig
            end,
            setFunc = function(value)
                vigorTracker.savedVariables.trackVig = value
                if not value then
                    unRegisterAlerts()
                else
                    registerAlerts()
                end
            end,
            default = vigorTracker.defaults.trackVig,
        },

        {
            type = "slider",
            name = "Icon and Text x Position",
            tooltip = "Adjust the left and right position of the on screen text.",
            min = 0, max = 2200, step = 10,
            getFunc = function()
                return vigorTracker.savedVariables.xAxisText
            end,
            setFunc = function(value)
                vigorTracker.savedVariables.xAxisText = value
                setAnchorIcon(vigorTracker.savedVariables.xAxisText, vigorTracker.savedVariables.yAxisText)
            end,
            default = vigorTracker.defaults.xAxisText,
        },
        {
            type = "slider",
            name = "Icon and Text y Position",
            tooltip = "Adjust the up and down position of the on screen text.",
            min = 0, max = 1200, step = 10,
            getFunc = function()
                return vigorTracker.savedVariables.yAxisText
            end,
            setFunc = function(value)
                vigorTracker.savedVariables.yAxisText = value
                setAnchorIcon(vigorTracker.savedVariables.xAxisText, vigorTracker.savedVariables.yAxisText)
            end,
            default = vigorTracker.defaults.yAxisText,
        },
        {
            type = "divider",
            height = 0,
            width = "full",
        }
    }

    LAM:RegisterAddonPanel("Vigor Tracker", panelData)
    LAM:RegisterOptionControls("Vigor Tracker", optionsData)
end

--notify about update when player activates
local function activated()
    if vigorTracker.savedVariables.lastSeenVersion ~= appVersion then
        zo_callLater(function() LibNotify.postUpdateNotification(appName, info, name) end, 500)
        vigorTracker.savedVariables.lastSeenVersion = appVersion
    end
end

--an addon has loaded
local function onAddOnLoaded(event, name)

    --if add-on loaded was not this add-on quit
    if name ~= appName then
        return
    end

    --unregister for notifications of add-on loaded
    EVENT_MANAGER:UnregisterForEvent(appName, EVENT_ADD_ON_LOADED)

    --load saved variables
    vigorTracker.savedVariables = ZO_SavedVars:NewCharacterIdSettings("vigorAddonVars", 1, "Settings", vigorTracker.defaults, GetUnitName("player"))

    --setup add on menu options
    createOptions()

    --notify about new library
    if not isLibAvailable() then
        zo_callLater(function() printMessage("add-on Disabled") printMessage("Please install LibNotify from the browse add-ons menu") end, 500)
        return
    elseif isLibAvailable() and vigorTracker.savedVariables.trackVig then
        --notify that add-on has been loaded
        zo_callLater(function() printMessage("add-on loaded") end, 500)
    end

    --setup text field areas
    vigTrack:SetMovable(true)
    vigTrackText:SetHidden(true)
    vigTrackText:SetFont("$(GAMEPAD_MEDIUM_FONT)|$(GP_54)|soft-shadow-thick")
	--wardTrackShvigTrackTextieldTextWarding:SetColor(255, 0, 0, 255)
    vigTrackText:SetText("Vigor Ended")

    --setup icons place on screen
    setAnchorStartupIcon(vigorTracker.savedVariables.xAxisText, vigorTracker.savedVariables.yAxisText)

    --register for combat alerts if tracking is enabled
    if vigorTracker.savedVariables.trackVig then
        registerAlerts()
    end

    --register for notifications of menu or map opening
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", onSceneStateChange)

    --register for activation notifications, leaving this always active
    EVENT_MANAGER:RegisterForEvent(appName, EVENT_PLAYER_ACTIVATED, activated)

    --set is loaded boolean for use later, to stop scene change hiding tracker icon at first load in
    zo_callLater(function () isLoaded = true end, 2000)
end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(appName, EVENT_ADD_ON_LOADED, onAddOnLoaded)
