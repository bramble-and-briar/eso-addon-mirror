local appVersion = 0 -- bump this on each update
local nameOfAddon = "Trial Alerts"
local info = "What's New:\nAdded some feature."
local isLoaded = false
local isMenuOpen = false
local colourStartup
local colourSet
local notifyingNorm = false
local notifyingLoud = false
local isBoxActive = false



--to use
--trialAlerts.savedVariables.notificationType
--trialAlerts.savedVariables.RoleType

trialAlerts = {}

trialAlerts.appName = "trialAlerts"

trialAlerts.boxNotifySlotsInUse = 0--how many box slots will be used for constant messages, leave 1 line free and then the rest can be used for temporary messages

trialAlerts.defaults = {
    xAxisTextNorm = 0,
    yAxisTextNorm = 180,
    xAxisTextBox = 400,
    yAxisTextBox = 400,
    uiSizeNorm = 4,
    uiSizeBox = 2,
    lastSeenVersion = 0,
    notificationType = "Obnoxious",
    textColor = { 1, 1, 1, 1 },
    roleType = "dd",
    shouldPlaySound = true,
    sound = "DUEL_START",
}

trialAlerts.sizeStages = {
    { font = "$(GP_27)" },
    { font = "$(GP_34)" },
    { font = "$(GP_36)" },
    { font = "$(GP_42)" },
    { font = "$(GP_54)" }
}

trialAlerts.notificationType = {
    "Obnoxious",
    "Normal",
    "Trial Lead"
}

trialAlerts.roleType = {
    "dd",
    "healer",
    "tank"
}

--print message to games chat box
function trialAlerts.printMessage(msg)
    local chat = LibChatMessage(trialAlerts.appName, "MA")
    chat:Print(msg)
end

--clean names, remove last 3 characters, ^Nx ^Mx ^Fx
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

--play sound effect
local function doSound(audio)
    PlaySound(SOUNDS[audio])
end

--post to normal notification
function trialAlerts.notifyNorm(text, time)

    notifyingNorm = true

    if trialAlerts.savedVariables.shouldPlaySound then
        doSound(trialAlerts.savedVariables.sound)
    end

    trialTrackNormNotify:SetHidden(false)
    trialTrackNormNotify:SetText(text)

    zo_callLater(function ()
        trialTrackNormNotify:SetHidden(true)
        trialTrackNormNotify:SetText("")
        notifyingNorm = false
    end, time)
end

--post to obnoxious notification
function trialAlerts.notifyLoud(text, time)

    notifyingLoud = true

    if trialAlerts.savedVariables.shouldPlaySound then
        doSound(trialAlerts.savedVariables.sound)
    end

    trialTrackLoudNotify:SetHidden(false)
    trialTrackLoudNotify:SetText(text)

        zo_callLater(function ()
        trialTrackLoudNotify:SetHidden(true)
        trialTrackLoudNotify:SetText("")
        notifyingLoud = false
    end, time)
end

--post to obnoxious notification
function trialAlerts.updateBox(todo)
    --todo: finish
    trialTrackBox:SetHidden(false)
end

--gamepad positioning mode for the normal notification.
local normalNotifyMover = {
    control = trialTrackNorm,
    active = false,
}
function normalNotifyMover:UpdateDirectionalInput(deltaS)
    if not self.active or not DIRECTIONAL_INPUT then return end

    --read the left analog stick and D-pad through ESO's directional input system.
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
    if x == 0 and y == 0 then return end

    --movement is in UI anchor offset units per second.
    local moveSpeed = 300
    trialAlerts.savedVariables.xAxisTextNorm =
        trialAlerts.savedVariables.xAxisTextNorm + x * deltaS * moveSpeed
    trialAlerts.savedVariables.yAxisTextNorm =
        trialAlerts.savedVariables.yAxisTextNorm - y * deltaS * moveSpeed

    trialTrackNormNotify:ClearAnchors()
    trialTrackNormNotify:SetAnchor(TOP, trialTrackNorm, TOP, trialAlerts.savedVariables.xAxisTextNorm, trialAlerts.savedVariables.yAxisTextNorm)
end
local function toggleNormalNotifyMover()
    if not DIRECTIONAL_INPUT or not DIRECTIONAL_INPUT.GetXY
        or not DIRECTIONAL_INPUT.Activate or not DIRECTIONAL_INPUT.Deactivate
        or not ZO_DI_RIGHT_STICK then
        --trialAlerts.printMessage("Gamepad directional input API is unavailable.")
        return
    end

    if normalNotifyMover.active then
        DIRECTIONAL_INPUT:Deactivate(normalNotifyMover)
        normalNotifyMover.active = false
        --trialAlerts.printMessage("Normal notification positioning saved.")
    else
        normalNotifyMover.active = true
        trialTrackNormNotify:SetHidden(false)
        DIRECTIONAL_INPUT:Activate(normalNotifyMover, normalNotifyMover.control)
        --trialAlerts.printMessage("Move normal notification with left stick or D-pad. Type /ta move to finish.")
    end
end

--gamepad positioning mode for the Trial Lead notification box.
local boxNotifyMover = {
    control = trialTrackBox,
    active = false,
}
function boxNotifyMover:UpdateDirectionalInput(deltaS)
    if not self.active or not DIRECTIONAL_INPUT then return end

    --read the right analog stick and D-pad through ESO's directional input system.
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
    if x == 0 and y == 0 then return end

    --movement is in UI anchor offset units per second.
    local moveSpeed = 300
    trialAlerts.savedVariables.xAxisTextBox =
        trialAlerts.savedVariables.xAxisTextBox + x * deltaS * moveSpeed
    trialAlerts.savedVariables.yAxisTextBox =
        trialAlerts.savedVariables.yAxisTextBox - y * deltaS * moveSpeed

    trialTrackBox:ClearAnchors()
    trialTrackBox:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, trialAlerts.savedVariables.xAxisTextBox, trialAlerts.savedVariables.yAxisTextBox)
end
local function toggleBoxNotifyMover()
    if not DIRECTIONAL_INPUT or not DIRECTIONAL_INPUT.GetXY
        or not DIRECTIONAL_INPUT.Activate or not DIRECTIONAL_INPUT.Deactivate
        or not ZO_DI_RIGHT_STICK then
        --trialAlerts.printMessage("Gamepad directional input API is unavailable.")
        return
    end

    if boxNotifyMover.active then
        DIRECTIONAL_INPUT:Deactivate(boxNotifyMover)
        boxNotifyMover.active = false
        --trialAlerts.printMessage("Trial Lead notification positioning saved.")
    else
        boxNotifyMover.active = true
        trialTrackBox:SetHidden(false)
        DIRECTIONAL_INPUT:Activate(boxNotifyMover, boxNotifyMover.control)
        --trialAlerts.printMessage("Move Trial Lead notification with right stick or D-pad.")
    end
end

--helper function to clear all text fields in box
local function clearAllBox()
    for i = 1, 10 do
        local label = _G["trialTrackBoxNotify" .. i]
        if label then
            label:SetText("")
        end
    end
end

--helper function to populate the box with example text
local function populateAllBox()
    for i = 1, 10 do
        local label = _G["trialTrackBoxNotify" .. i]
        if label then
            label:SetText("Hello from box " .. i)
        end
    end
end

--helper function to set colour of box text fields
local function setBoxColour(colour)
    local r, g, b, a = colour:UnpackRGBA()
    for i = 1, 10 do
        local label = _G["trialTrackBoxNotify" .. i]
        if label then
            label:SetColor(r, g, b, a)
        end
    end
end

--when UI opens
local function onMenuOpened()
    isMenuOpen = true
    trialTrackLoudNotify:SetHidden(true)
    trialTrackNormNotify:SetHidden(true)
    trialTrackBox:SetHidden(true)
end

--when UI closes
local function onMenuClosed()
    isMenuOpen = false
    --enable text field that is being used or clear text of any not in use
    if notifyingNorm then trialTrackNormNotify:SetHidden(false) else trialTrackNormNotify:SetText("") end
    if notifyingLoud then trialTrackLoudNotify:SetHidden(false) else trialTrackLoudNotify:SetText("") end
    if isBoxActive then trialTrackBox:SetHidden(false) else clearAllBox() end
end

local flagForMenu = false

--scene state change, handle UI opening and closing
local function onSceneStateChange(scene, oldState, newState)
    if isLoaded then
        local sceneName = SCENE_MANAGER:GetCurrentScene():GetName()

        if sceneName == "hud" then
            if  newState == SCENE_HIDING then onMenuOpened()
            elseif  newState == SCENE_HIDDEN then onMenuClosed()
            end
        elseif sceneName == "playerSubmenu" and newState == SCENE_SHOWN then
            if flagForMenu then
                trialAlerts.notifyLoud("working", 1000)
                --here is where player closes an addons options menu and returns to the main addon screen
                --deactivate the right stick movement from normal adjustment
                if normalNotifyMover.active then
                    DIRECTIONAL_INPUT:Deactivate(normalNotifyMover)
                    normalNotifyMover.active = false
                end
                --deactivate the right stick movement from box adjustment
                if boxNotifyMover.active then
                    DIRECTIONAL_INPUT:Deactivate(boxNotifyMover)
                    boxNotifyMover.active = false
                end
                --hide boxes from any movement changes, when the menu/UI closes the addon will enable whichever text area is being used
                trialTrackNormNotify:SetHidden(true)
                trialTrackLoudNotify:SetHidden(true)
                trialTrackBox:SetHidden(true)
                --reset flag, it's 1 time use, it is set in the first option of the addons options setup
                flagForMenu = false
            end
        end
    end
end

--set normal notification area screen position in options
local function setAnchorNorm()
    trialTrackNormNotify:SetHidden(false)
    trialTrackNormNotify:ClearAnchors()
    trialTrackNormNotify:SetAnchor(TOP, trialTrackNorm, TOP, trialAlerts.savedVariables.xAxisTextNorm, trialAlerts.savedVariables.yAxisTextNorm)
end

--set text area screen position in options
local function setAnchorBox()
    trialTrackBox:SetHidden(false)
    trialTrackBox:ClearAnchors()
    trialTrackBox:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, trialAlerts.savedVariables.xAxisTextBox, trialAlerts.savedVariables.yAxisTextBox)
end

--set font size
local function setFontSize(textArea, stage)
    local s = trialAlerts.sizeStages[stage] or trialAlerts.sizeStages[5]
    textArea:SetFont("$(GAMEPAD_BOLD_FONT)|" .. s.font .. "|soft-shadow-thick")
end

--helper function to set box font size
local function setFontSizeBox(stage)
    for i = 1, 10 do
        local label = GetControl(trialTrackBox, "Notify" .. i)
        setFontSize(label, stage)
    end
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
        {
            type = "dropdown",
            name = "Notification Type",
            tooltip = "Choose between different types of notifications.\n\nOBNOXIOUS notifications are loud and proud, you cannot miss it, it will tell you exactly when to do a mechanic and how to do it.\n\nNORMAL notifications just tell you that a mechanic is happening without guiding you to take a specific action.\n\nTRIAL LEAD is a smaller box type panel, you get the same notifications as normal but in a much more discreet way that takes up less screen space plus you get extra information.",
            choices = trialAlerts.notificationType,
            getFunc = function() flagForMenu = true return trialAlerts.savedVariables.notificationType end,
            setFunc = function(var) trialAlerts.savedVariables.notificationType = var end,
        },
        {
            type = "dropdown",
            name = "Role Type",
            tooltip = "Choose between DD, HEALER and TANK.\n\nYou will be given notifications that are best suited to your role, sometimes only certain roles need to complete certain mechanics.\n\nNOTE: If you choose TRIAL LEAD notification type then this role selection doesn't matter, you will be given all useful info regardless.",
            choices = trialAlerts.roleType,
            getFunc = function() return trialAlerts.savedVariables.roleType end,
            setFunc = function(var) trialAlerts.savedVariables.roleType = var end,
        },
        {
            type = "slider",
            name = "Text Size Normal",
            tooltip = "Adjust the size of the NORMAL notification text.",
            min = 1, max = 5, step = 1,
            getFunc = function()
                return trialAlerts.savedVariables.uiSizeNorm
            end,
            setFunc = function(value)
                trialTrackNormNotify:SetText("Hello from NORMAL notify")
                trialTrackNormNotify:SetHidden(false)
                trialAlerts.savedVariables.uiSizeNorm = value
                setFontSize(trialTrackNormNotify, value)
                setAnchorNorm()
            end,
            default = trialAlerts.defaults.uiSizeNorm,
        },
        {
            type = "checkbox",
            name = "Text Position Normal",
            tooltip = "Use the Right-Stick movement to adjust the screen position of the NORMAL notification text.\nToggle ON to use the stick to move the text and toggle OFF when you are finished.",
            getFunc = function()
                return normalNotifyMover.active
            end,
            setFunc = function(value)
            trialTrackNormNotify:SetText("Hello from NORMAL notify")
            trialTrackNormNotify:SetHidden(false)
                if value then
                    toggleNormalNotifyMover()
                elseif normalNotifyMover.active then
                    toggleNormalNotifyMover()
                end
            end,
            default = false,
            width = "full",
        },
        {
            type = "slider",
            name = "Text Size Trial Lead",
            tooltip = "Adjust the text size of the TRIAL LEAD notification box.",
            min = 1, max = 5, step = 1,
            getFunc = function()
                return trialAlerts.savedVariables.uiSizeBox
            end,
            setFunc = function(value)
                populateAllBox()
                trialTrackBox:SetHidden(false)
                trialAlerts.savedVariables.uiSizeBox = value
                setFontSizeBox(value)
                setAnchorBox()
            end,
            default = trialAlerts.defaults.uiSizeBox,
        },
        {
            type = "checkbox",
            name = "Text Position Trial Lead",
            tooltip = "Use the Right-Stick movement to adjust the screen position of the TRIAL LEAD notification box.\nToggle ON to use the stick to move the box and toggle OFF when you are finished.",
            getFunc = function()
                return boxNotifyMover.active
            end,
            setFunc = function(value)
                populateAllBox()
                trialTrackBox:SetHidden(false)
                if value then
                    toggleBoxNotifyMover()
                elseif boxNotifyMover.active then
                    toggleBoxNotifyMover()
                end
            end,
            default = false,
            width = "full",
        },
        {
            type = "colorpicker",
            name = "Text Colour",
            tooltip = "Change the text colour of all 3 styles of notification.",
            default = ZO_ColorDef:New(unpack(trialAlerts.defaults.textColor)),
            getFunc = function ()
                return unpack(trialAlerts.savedVariables.textColor)
            end,
            setFunc = function (r, g, b, a)
                trialAlerts.savedVariables.textColor = { r, g, b, a }
                colourSet = ZO_ColorDef:New(unpack(trialAlerts.savedVariables.textColor))
                --set colour normal
                trialTrackNormNotify:SetColor(colourSet:UnpackRGBA())
                --set colour obnoxious
                trialTrackLoudNotify:SetColor(colourSet:UnpackRGBA())
                --set colour box
                setBoxColour(colourSet)
            end,
        },
        {
            type = "button",
            name = "Show Colour",
            tooltip = "Press X to show a short notification with the new colour you have set.",
            func = function()
                trialTrackNormNotify:SetText("Hello from NORMAL notify")
                trialTrackNormNotify:SetHidden(false)
                trialTrackLoudNotify:SetText("Hello from Loud Obnoxious")
                trialTrackLoudNotify:SetHidden(false)
                populateAllBox()
                trialTrackBox:SetHidden(false)

                zo_callLater(function ()
                    libNotifyNotifyStatic:SetText("")
                    trialTrackNormNotify:SetHidden(true)
                    trialTrackLoudNotify:SetText("")
                    trialTrackLoudNotify:SetHidden(true)
                    clearAllBox()
                    trialTrackBox:SetHidden(true)
                end, 2000)
             end,
        },
        {
            type = "checkbox",
            name = "Play Sound",
            tooltip = "Plays audio when the notification starts. NOTE: No sound will be played while using TRIAL LEAD notification type.",
            getFunc = function()
                return trialAlerts.savedVariables.shouldPlaySound
            end,
            setFunc = function(value)
                trialAlerts.savedVariables.shouldPlaySound = value
            end,
            default = trialAlerts.defaults.shouldPlaySound,
        },
        {
            type = "button",
            name = "Reset Settings",
            tooltip = "Press X to restore all default settings, delete the addons saved variables for this character and Reload the UI.\n\n|cFF0000Use with Caution|r",
            func = function()
                trialAlerts.savedVariables:ResetToDefaults()
                ReloadUI("ingame")
             end,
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
        zo_callLater(function() LibNotify.postUpdateNotification(trialAlerts.appName, info, nameOfAddon) end, 500)
        trialAlerts.savedVariables.lastSeenVersion = appVersion
    end

    --todo: register and unregister notifications based on which trial player is in, if any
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

    --load saved var colour for text
    colourStartup = ZO_ColorDef:New(unpack(trialAlerts.savedVariables.textColor))

    --setup normal notification area
    trialTrackNormNotify:SetMovable(true)
    setFontSize(trialTrackNormNotify, trialAlerts.savedVariables.uiSizeNorm)
    trialTrackNormNotify:SetText("")
    trialTrackNormNotify:SetColor(colourStartup:UnpackRGBA())
    trialTrackNormNotify:SetHidden(true)

    --setup loud obnoxious notification area
    trialTrackLoudNotify:SetFont("$(GAMEPAD_BOLD_FONT)|$(GP_61)|soft-shadow-thick")
    trialTrackLoudNotify:SetText("")
    trialTrackLoudNotify:SetColor(colourStartup:UnpackRGBA())
    trialTrackLoudNotify:SetHidden(true)

    --setup box panel notification area
    trialTrackBox:SetMovable(true)
    setFontSizeBox(trialAlerts.savedVariables.uiSizeBox)
    clearAllBox()
    setBoxColour(colourStartup)
    trialTrackBox:SetHidden(true)

    --setup normal notification area position on screen from saved variables
    trialTrackNormNotify:ClearAnchors()
    trialTrackNormNotify:SetAnchor(TOP, trialTrackNorm, TOP, trialAlerts.savedVariables.xAxisTextNorm, trialAlerts.savedVariables.yAxisTextNorm)

    --setup box panel notification area position on screen from saved variables
    trialTrackBox:ClearAnchors()
    trialTrackBox:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, trialAlerts.savedVariables.xAxisTextBox, trialAlerts.savedVariables.yAxisTextBox)

    --register for notifications of menu or map opening
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", onSceneStateChange)

    --register for activation notifications, leaving this always active
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName, EVENT_PLAYER_ACTIVATED, activated)

    --set is loaded boolean for use later, to stop scene change hiding anything at first load in
    zo_callLater(function () isLoaded = true end, 2000)
end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(trialAlerts.appName, EVENT_ADD_ON_LOADED, onAddOnLoaded)
