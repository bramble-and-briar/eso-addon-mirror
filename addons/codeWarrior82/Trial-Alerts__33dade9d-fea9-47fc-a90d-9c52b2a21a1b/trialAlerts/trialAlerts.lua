local appVersion = 0 -- bump this on each update TODO: change this at release to give hints and tips
local nameOfAddon = "Trial Alerts"
local info = "What's New:\nAdded some feature."
local isLoaded = false
local colourStartup
local colourSet
local notifyingNorm = false
local notifyingLoud = false
local isBoxActive = false
local flagForMenu = false
local activeNotifyToken = nil
local notifyBoxTokens = {}--[boxNumber] = token
local groupNameTable = {}--[characterName] = psnName
local zone

--to use
--trialAlerts.savedVariables.notificationType
--trialAlerts.savedVariables.RoleType

-- obnoxious and normal notifications for main health based mechanics, health based mechanics in a health countdown for trial lead
--role dd, healer, tank, trial lead for specific box notifications

--zo_strformat("<<1>>", str)
--TODO: isBoxActive needs to be set

trialAlerts = trialAlerts or {}

trialAlerts.appName = "trialAlerts"

kynesAegis = kynesAegis or {}
lucentCitadel = lucentCitadel or {}
mawOfLorkhaj = mawOfLorkhaj or {}
sunspire = sunspire or {}
hallsOfFabrication = hallsOfFabrication or {}
sanitysEdge = sanitysEdge or {}
sanctumOphidia = sanctumOphidia or {}
rockgrove = rockgrove or {}
osseinCage = osseinCage or {}
helRaCitadel = helRaCitadel or {}
dreadsailReef = dreadsailReef or {}
cloudrest = cloudrest or {}
asylumSanctorium = asylumSanctorium or {}
aetherianArchive = aetherianArchive or {}

trialAlerts.zoneDifficulty = "Unknown"

trialAlerts.activeZoneId = nil --current active zone id
trialAlerts.isTrackingZone = false --is zone being tracked
trialAlerts.isTracking = false --tracking for each trials health tracking
trialAlerts.resetToken = nil --for each trials reset of tracking

trialAlerts.alertTimestamps = {}--keeps track of ability events that have already notified 

trialAlerts.defaults = {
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
    "None"
}

trialAlerts.roleType = {
    "dd",
    "healer",
    "tank",
    "trial lead"
}

trialAlerts.zones = {
    [1478] = {
        enabled = true,
        name = lucentCitadel,
    },
    [1196] = {
        enabled = true,
        name = kynesAegis,
    },
    [725] = {
        enabled = true,
        name = mawOfLorkhaj,
    },
    [1121] = {
        enabled = true,
        name = sunspire,
    },
    [975] = {
        enabled = true,
        name = hallsOfFabrication,
    },
    [1427] = {
        enabled = true,
        name = sanitysEdge,
    },
    [1344] = {
        enabled = true,
        name = dreadsailReef,
    },
    [1263] = {
        enabled = true,
        name = rockgrove,
    },
    [1051] = {
        enabled = true,
        name = cloudrest,
    },
    [1000] = {
        enabled = true,
        name = asylumSanctorium,
    },
    [638] = {
        enabled = true,
        name = aetherianArchive,
    },
    [636] = {
        enabled = true,
        name = helRaCitadel,
    },
    [639] = {
        enabled = true,
        name = sanctumOphidia,
    },
    [1548] = {
        enabled = true,
        name = osseinCage,
    },
}

--remove trailing gender tags
local function CleanName(name)
    if not name or name == "" then return "" end
    return zo_strformat("<<1>>", name)
end

--remove @ from psn names
local function FormatPsn(displayName)
    if not displayName or displayName == "" then return "" end
    return ZO_FormatUserFacingDisplayName(displayName)
end

--track group members actual psn ids for use with notifications later
local function UpdateGroupNameTable()
    ZO_ClearTable(groupNameTable)

    local groupSize = GetGroupSize()

    if groupSize == 0 then
        local charName = CleanName(GetUnitName("player"))
        local psnName = FormatPsn(GetUnitDisplayName("player"))
        if charName ~= "" and psnName ~= "" then
            groupNameTable[charName] = psnName
        end
        return groupNameTable
    end

    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(i)
        if unitTag and DoesUnitExist(unitTag) then
            local charName = CleanName(GetUnitName(unitTag))
            local psnName = FormatPsn(GetUnitDisplayName(unitTag))
            if charName ~= "" and psnName ~= "" then
                groupNameTable[charName] = psnName
            end
        end
    end

    return groupNameTable
end

--OnCombatEvent: local psnName = GetPsnName(targetName)
--OnEffectChanged: local psnName = GetPsnName(unitName, unitTag)
--return players character name as their psn id
function trialAlerts.GetPsnName(rawName, unitTag)
    --try direct unitTag lookup first if provided (used by EVENT_EFFECT_CHANGED)
    if unitTag and unitTag ~= "" then
        local psnName = FormatPsn(GetUnitDisplayName(unitTag))
        if psnName ~= "" then
            return psnName
        end
    end

    --otherwise fall back to the character name lookup table (used by EVENT_COMBAT_EVENT)
    local cleaned = CleanName(rawName)
    return groupNameTable[cleaned] or cleaned
end

--print message to games chat box
function trialAlerts.printMessage(msg)
    local chat = LibChatMessage(trialAlerts.appName, "MA")
    chat:Print(msg)
end

--compiles and sorts boss health thresholds highest to lowest once at load time
function trialAlerts.buildAllHealthNotifications(rawTable)
    local compiled = {}
    for bossName, modes in pairs(rawTable) do
        compiled[bossName] = {}
        for mode, thresholdMap in pairs(modes) do
            local sorted = {}
            for hp, fn in pairs(thresholdMap) do
                table.insert(sorted, { hp = hp, fn = fn })
            end
            table.sort(sorted, function(a, b)
                return a.hp > b.hp
            end)
            compiled[bossName][mode] = sorted
        end
    end
    return compiled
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

--example uses of canAlert incase i forget

--Use when multiple enemies cast the exact same raid-wide mechanic simultaneously, or when a single ability fires multiple combat ticks on the same cast
-- Fires once even if 3 Tidebreakers cast Crashing Wave at the same time
--if not trialAlerts.canAlert(abilityId, 1000) then return end
--trialAlerts.notify("CRASHING WAVE - BLOCK!", "Crashing Wave")

--Use when multiple enemies can target different players at the exact same time, so each affected player gets their own alert while duplicates on the same player are blocked
--local psnName = trialAlerts.GetPsnName(targetName)
-- Blocks duplicate hits on PlayerA within 1s, but still alerts if PlayerB is also targeted
--if not trialAlerts.canAlert(abilityId .. "_" .. psnName, 1000) then return end
--trialAlerts.notify("SPEAR ON " .. psnName .. " - MOVE!", "Exploding Spear: " .. psnName)

--Use when an ability ticks every 0.5 or 1 second (like standing in fire or poison) and you only want to warn the player once every few seconds
-- Warns at most once every 3000ms (3 seconds) while standing in a ground hazard
--if not trialAlerts.canAlert("hazard_" .. abilityId, 3000) then return end
--trialAlerts.notify("STEP OUT OF AOE!", nil)

--Use when a debuff refreshes its duration repeatedly in combat logs, so you only alert when it is freshly applied
-- Prevents re-alerting if the debuff refreshes within 5 seconds
--if not trialAlerts.canAlert("effect_" .. abilityId .. "_" .. unitTag, 5000) then return end
--trialAlerts.notify("PURGE DEBUFF!", "Debuff Applied")

--prevents duplicate alerts for the same key within cooldownMs
function trialAlerts.canAlert(key, cooldownMs)
    if not key then return true end
    local now = GetGameTimeMilliseconds()
    local cooldown = cooldownMs or 1000
    local lastTime = trialAlerts.alertTimestamps[key]

    if lastTime and (now - lastTime) < cooldown then
        return false
    end

    trialAlerts.alertTimestamps[key] = now
    return true
end

--clear stored timestamps on wipe or zone exit TODO: this needs to be reset, on wipe, zone exit or out of combat
function trialAlerts.resetAlertTimestamps()
    trialAlerts.alertTimestamps = {}
end

--post to normal notification
local function notifyNorm(text, time)
    if IsUnitDead("player") then return end
    local myToken = {}
    activeNotifyToken = myToken
    notifyingNorm = true

    if trialAlerts.savedVariables.shouldPlaySound then
        doSound(trialAlerts.savedVariables.sound)
    end

    trialTrackNormNotify:SetHidden(false)
    trialTrackNormNotify:SetText(text)

    zo_callLater(function()
        if activeNotifyToken == myToken then
            trialTrackNormNotify:SetHidden(true)
            trialTrackNormNotify:SetText("")
            notifyingNorm = false
        end
    end, time)
end

--post to obnoxious notification
local function notifyLoud(text, time)
    if IsUnitDead("player") then return end
    local myToken = {}
    activeNotifyToken = myToken
    notifyingLoud = true

    if trialAlerts.savedVariables.shouldPlaySound then
        doSound(trialAlerts.savedVariables.sound)
    end

    trialTrackLoudNotify:SetHidden(false)
    trialTrackLoudNotify:SetText(text)

    zo_callLater(function()
        if activeNotifyToken == myToken then
            trialTrackLoudNotify:SetHidden(true)
            trialTrackLoudNotify:SetText("")
            notifyingLoud = false
        end
    end, time)
end

--trialAlerts.notify("loud text here", "norm text here") or either can be nil to force decide to not use one
--core notification dispatcher ("Obnoxious", "Normal", or "None")
function trialAlerts.notify(loudText, normText, loudDuration, normDuration)
    local notifType = trialAlerts.savedVariables.notificationType
    local rolType = trialAlerts.savedVariables.roleType

    if notifType == "None" then return end
    if rolType == "trial lead" then return end

    if notifType == "Obnoxious" and loudText then
        notifyLoud(loudText, loudDuration or 4000)
    elseif notifType == "Normal" and normText then
        notifyNorm(normText, normDuration or 2000)
    end
end

--post to the box notify lines
function trialAlerts.updateBox(boxNumber, text, hasTimer, time)
    if IsUnitDead("player") then return end
    isBoxActive = true --TODO: need to check this across the addon
    local box = _G["trialTrackBoxNotify" .. boxNumber]

    if not box then return end

    local token = {}
    notifyBoxTokens[boxNumber] = token

    box:SetText(text)
    trialTrackBox:SetHidden(false)

    if hasTimer then
        zo_callLater(function()
            if notifyBoxTokens[boxNumber] == token then
                trialAlerts.clearBoxEntry(boxNumber)
            end
        end, time)
    end
end

--delete a box notify line
function trialAlerts.clearBoxEntry(boxNumber)
    local box = _G["trialTrackBoxNotify" .. boxNumber]
    if not box then return end

    notifyBoxTokens[boxNumber] = nil
    box:SetText("")

    for i = 1, 10 do
        if _G["trialTrackBoxNotify" .. i]:GetText() ~= "" then return end
    end
    trialAlerts.clearAllBox()
end

--helper function to clear all text fields in box
function trialAlerts.clearAllBox()
    for i = 1, 10 do
        local label = _G["trialTrackBoxNotify" .. i]
        if label then
            label:SetText("")
        end
        notifyBoxTokens[i] = nil
    end
    isBoxActive = false
    trialTrackBox:SetHidden(true)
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

--when UI opens
local function onMenuOpened()
    trialTrackLoudNotify:SetHidden(true)
    trialTrackNormNotify:SetHidden(true)
    trialTrackBox:SetHidden(true)
end

--when UI closes
local function onMenuClosed()
    if IsUnitDead("player") then return end

    local notifType = trialAlerts.savedVariables.notificationType
    --enable text field that is being used or clear text of any not in use
    if notifyingNorm and notifType == "Normal" then trialTrackNormNotify:SetHidden(false) else trialTrackNormNotify:SetText("") end
    if notifyingLoud and notifType == "Obnoxious" then trialTrackLoudNotify:SetHidden(false) else trialTrackLoudNotify:SetText("") end
    if isBoxActive then trialTrackBox:SetHidden(false) else trialAlerts.clearAllBox() end
end

--scene state change, handle UI opening and closing
local function onSceneStateChange(scene, oldState, newState)
    if isLoaded then
        local sceneName = scene:GetName()

        if sceneName == "hud" then
            if  newState == SCENE_HIDING then onMenuOpened()
            elseif  newState == SCENE_HIDDEN then onMenuClosed()
            end
        elseif sceneName == "playerSubmenu" and newState == SCENE_SHOWN then
            if flagForMenu then
                --here is where this addons options menu is closed and returns to the main addon screen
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

--checks health threshold crossings independently for each boss
local function onBossHealthUpdate(unitTag, bossName, mode, healthPercent)
    local tracking = zone.name.bossTracking[unitTag]

    --first health reading establishes the baseline; already-passed thresholds are skipped
    if not tracking or tracking.bossName ~= bossName then
        tracking = {
            bossName = bossName,
            lastPercent = healthPercent,
        }
        zone.name.bossTracking[unitTag] = tracking

        return
    end

    local bossNotifications = zone.name.healthNotifications[bossName]
    local sortedThresholds = bossNotifications and bossNotifications[mode]
    if not sortedThresholds then
        tracking.lastPercent = healthPercent
        return
    end

    --fire only when health crosses a threshold downward after its baseline
    for _, entry in ipairs(sortedThresholds) do
        if tracking.lastPercent > entry.hp and healthPercent <= entry.hp then
            entry.fn()
        end
    end

    tracking.lastPercent = healthPercent
end

--detects boss1 difficulty from max health; other bosses use boss1's current mode
function trialAlerts.onPowerUpdate(eventCode, unitTag, powerIndex, powerType, powerValue, powerMax)
    if powerType ~= COMBAT_MECHANIC_FLAGS_HEALTH then return end
    if not unitTag or not string.match(unitTag, "^boss%d+$") then return end
    if not zone or not zone.name then return end

    local bossNumber = tonumber(string.match(unitTag, "^boss(%d+)$"))
    if not bossNumber or bossNumber > 10 then return end
    if powerValue == nil or powerMax == nil or powerMax <= 0 then return end

    local bossName = zo_strformat("<<1>>", GetUnitName(unitTag))
    if not bossName or bossName == "" then return end

    local healthPercent = (powerValue / powerMax) * 100
    local mode = zone.name.currentMode

    if unitTag == "boss1" then
        local bossData = zone.name.bossHealth[bossName]
        local tracking = zone.name.bossTracking[unitTag]
        local isNewBoss1 = not tracking or tracking.bossName ~= bossName
        local detectedMode

        --only look up max health if this boss1 name exists in bossHealth
        if bossData and (isNewBoss1 or healthPercent > 99) then
            for difficulty, referenceHealth in pairs(bossData) do
                if powerMax == referenceHealth then
                    detectedMode = difficulty
                    break
                end
            end
        end

        --fall back to already-established fight mode if boss1 swapped mid-fight
        detectedMode = detectedMode or (tracking and tracking.mode) or zone.name.currentMode

        --initially identify boss1 (or handle a mid-fight boss1 swap)
        if isNewBoss1 then
            tracking = {
                bossName = bossName,
                maxHealth = powerMax,
                mode = detectedMode,
                lastPercent = healthPercent,
            }
            zone.name.bossTracking[unitTag] = tracking
            zone.name.currentMode = detectedMode
            return
        end

        --difficulty/max-health changes are only checked while boss1 remains above 99%
        if healthPercent > 99 and detectedMode and
            (tracking.mode ~= detectedMode or tracking.maxHealth ~= powerMax) then

            tracking.mode = detectedMode
            tracking.maxHealth = powerMax
            tracking.lastPercent = healthPercent
            zone.name.currentMode = detectedMode
            return
        end

        --once boss1 reaches 99%, retain its established mode for the rest of the fight
        mode = tracking.mode or zone.name.currentMode
        zone.name.currentMode = mode
    end

    --boss2-boss10 only track name and health percentage; difficulty comes from boss1
    onBossHealthUpdate(unitTag, bossName, mode, healthPercent)
end

--detect bosses on arena entry and when the boss list changes
function trialAlerts.onBossesChanged()
    for i = 1, 10 do
        local unitTag = "boss" .. i
        if DoesUnitExist(unitTag) then
            local powerValue, powerMax = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
            trialAlerts.onPowerUpdate(nil, unitTag, nil, COMBAT_MECHANIC_FLAGS_HEALTH, powerValue, powerMax)
        end
    end
end

--check whether the player, any group member, or any active boss is still in combat
local function isGroupOrBossInCombat()
    if IsUnitInCombat("player") then
        return true
    end

    for i = 1, GetGroupSize() do
        local unitTag = GetGroupUnitTagByIndex(i)
        if unitTag and DoesUnitExist(unitTag) and IsUnitInCombat(unitTag) then
            return true
        end
    end

    for i = 1, 10 do
        local bossTag = "boss" .. i
        if DoesUnitExist(bossTag) and IsUnitInCombat(bossTag) then
            return true
        end
    end

    return false
end

--schedule a raid-wide wipe/encounter-end reset check after a 5-second delay
local function scheduleCombatResetCheck()
    local myToken = {}
    trialAlerts.resetToken = myToken

    zo_callLater(function()
        if trialAlerts.resetToken == myToken and not isGroupOrBossInCombat() then
            trialAlerts.clearAllBox()
            trialAlerts.clearAllNotifications()
            trialAlerts.resetToken = nil
            trialAlerts.resetAlertTimestamps()
            if not zone or not zone.name then return end
            if zone.name.resetLocal then
                zone.name.resetLocal()
            end -- TODO: this may need to be used elsewhere also
        end
    end, 5000)
end

--reset boss tracking 5 seconds after the entire raid/boss drops combat
function trialAlerts.onCombatStateChanged(eventCode, inCombat)
    if inCombat then
        --cancel a pending reset if combat resumes during the delay
        trialAlerts.resetToken = nil
        return
    end

    scheduleCombatResetCheck()
end

--re-trigger the wipe reset check whenever a group member dies (catches last-man-standing wipes while you are already dead)
function trialAlerts.onGroupDeathStateChanged(eventCode, unitTag, isDead)
    if isDead and not IsUnitInCombat("player") then
        scheduleCombatResetCheck()
    end
end

--helper function to immediately clear active normal and loud banners
function trialAlerts.clearAllNotifications()
    activeNotifyToken = nil
    notifyingNorm = false
    notifyingLoud = false
    trialTrackNormNotify:SetHidden(true)
    trialTrackNormNotify:SetText("")
    trialTrackLoudNotify:SetHidden(true)
    trialTrackLoudNotify:SetText("")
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
            name = "Health Based Notification Type",
            tooltip = "Choose between different types of notifications. The health based notifications appear in the middle of the screen near the top.\n\nOBNOXIOUS notifications are loud and proud, you cannot miss it, it will tell you exactly when to do a health based mechanic and how to do it. As well as provide tips throughout a fight.\n\nNORMAL notifications just tell you that a health based mechanic is happening without guiding you to take a specific action.\n\nNONE will stop health based notifications appearing at the top of the screen.",
            choices = trialAlerts.notificationType,
            getFunc = function() flagForMenu = true return trialAlerts.savedVariables.notificationType end,
            setFunc = function(var) trialAlerts.savedVariables.notificationType = var end,
        },
        {
            type = "dropdown",
            name = "Role Type",
            tooltip = "Choose between DD, HEALER, TANK and TRIAL LEAD.\n\nYou will be given notifications that are best suited to your role, sometimes only certain roles need to complete certain mechanics.\n\nIf you choose TRIAL LEAD then you will be given all useful info regardless of which role you are playing.",
            choices = trialAlerts.roleType,
            getFunc = function() return trialAlerts.savedVariables.roleType end,
            setFunc = function(var) trialAlerts.savedVariables.roleType = var end,
        },
        {
            type = "slider",
            name = "Text Size Normal",
            tooltip = "Adjust the size of the NORMAL health based notification text that appears in the top centre of the screen.\nNOTE: The Obnoxious notification text size cannot be adjusted.",
            min = 1, max = 5, step = 1,
            getFunc = function()
                return trialAlerts.savedVariables.uiSizeNorm
            end,
            setFunc = function(value)
                trialTrackNormNotify:SetText("Hello from NORMAL notify")
                trialTrackNormNotify:SetHidden(false)
                trialAlerts.savedVariables.uiSizeNorm = value
                setFontSize(trialTrackNormNotify, value)
            end,
            default = trialAlerts.defaults.uiSizeNorm,
        },
        {
            type = "slider",
            name = "Text Size Box",
            tooltip = "Adjust the text size of the notification box.",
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
            name = "Text Position Box",
            tooltip = "Use the Right-Stick to adjust the screen position of the notification box.\nToggle ON to use the stick to move the box and toggle OFF when you are finished.",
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
        --TODO: maybe add x and y small adjustment option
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
            tooltip = "Press X to show a short example notification with the new colour you have set.\nWill not work while in a trial.",
            func = function()

                --if box if active do not show example box
                if isBoxActive then return end

                if trialAlerts.savedVariables.notificationType == "Normal" then
                    trialTrackNormNotify:SetText("Hello from NORMAL notify")
                    trialTrackNormNotify:SetHidden(false)
                elseif trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialTrackLoudNotify:SetText("Hello from Loud Obnoxious")
                    trialTrackLoudNotify:SetHidden(false)
                end
                populateAllBox()
                trialTrackBox:SetHidden(false)

                zo_callLater(function ()
                    trialTrackNormNotify:SetText("")
                    trialTrackNormNotify:SetHidden(true)
                    trialTrackLoudNotify:SetText("")
                    trialTrackLoudNotify:SetHidden(true)
                    trialAlerts.clearAllBox()
                    trialTrackBox:SetHidden(true)
                end, 2000)
             end,
        },
        {
            type = "checkbox",
            name = "Play Sound",
            tooltip = "Plays audio when a notification starts. NOTE: No sound will be played while using TRIAL LEAD role type.",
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
            tooltip = "|cFF0000Use with Caution.\nAll your options will return to default.|r\n\nPress X to restore all default settings, delete the addons saved variables for this character and Reload the UI.",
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

--callback when any trial completes
local function onTrialComplete(eventCode, trialName, score, totalTime)
    --delay 3 seconds so it appears after the game's completion banner
    zo_callLater(function()
        trialAlerts.notify("Trial Complete - Don't forget to hand in your quest!", "Don't forget to hand in your quest!", 5000, 5000)
    end, 3000)
end

--start tracking a trial
local function startZoneTracking()
    local difficulty = GetCurrentZoneDungeonDifficulty()
    if difficulty == DUNGEON_DIFFICULTY_VETERAN then
        trialAlerts.zoneDifficulty = "Veteran"
    elseif difficulty == DUNGEON_DIFFICULTY_NORMAL then
        trialAlerts.zoneDifficulty = "Normal"
    else trialAlerts.zoneDifficulty = "Unknown"
    end

    trialAlerts.isTrackingZone = true
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName .. "_trialComplete", EVENT_RAID_TRIAL_COMPLETE, onTrialComplete)
    if zone and zone.name and zone.name.startTracking then zone.name.startTracking() end
end

--stop tracking a trial
local function stopZoneTracking()
    trialAlerts.isTrackingZone = false
    trialAlerts.clearAllNotifications()
    trialAlerts.resetAlertTimestamps()
    if zone and zone.name and zone.name.stopTracking then
        EVENT_MANAGER:UnregisterForEvent(trialAlerts.appName .. "_trialComplete", EVENT_RAID_TRIAL_COMPLETE)
        zone.name.stopTracking()
    end
end

--check current zone, start or stop zone tracking based on zone id
local function checkCurrentZone()
    local zoneIndex = GetUnitZoneIndex("player")
    local zoneId = GetZoneId(zoneIndex)

    --already tracking this zone
    if trialAlerts.activeZoneId == zoneId then
        return
    end

    --stop tracking the previous zone while `zone` still points to it
    if trialAlerts.isTrackingZone then
        stopZoneTracking()
    end

    trialAlerts.activeZoneId = zoneId
    zone = trialAlerts.zones[zoneId]

    --only start tracking if this zone is enabled
    if zone and zone.enabled then
        startZoneTracking()
    end
end

--helper to track difficulty of boss fight when a trial has its own trackers
function trialAlerts.getMode(zoneTable)
    return zoneTable.currentMode or string.lower(trialAlerts.zoneDifficulty or "veteran")
end

--notify about update when player activates
local function activated()
    --notify that there has been an update the first time addon is loaded and there is a mismatch in versions
    if trialAlerts.savedVariables.lastSeenVersion ~= appVersion then
        zo_callLater(function() LibNotify.postUpdateNotification(trialAlerts.appName, info, nameOfAddon) end, 500)
        trialAlerts.savedVariables.lastSeenVersion = appVersion
    end

    --run zone check function
    checkCurrentZone()

    --run group check
    UpdateGroupNameTable()
end

--an addon has loaded
local function onAddOnLoaded(event, name)

    --if add-on loaded was not this add-on quit
    if name ~= trialAlerts.appName then
        return
    end

    --unregister for notifications of add-on loaded
    EVENT_MANAGER:UnregisterForEvent(trialAlerts.appName  .. "_loaded", EVENT_ADD_ON_LOADED)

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
    trialAlerts.clearAllBox()
    setBoxColour(colourStartup)
    trialTrackBox:SetHidden(true)

    --setup box panel notification area position on screen from saved variables
    trialTrackBox:ClearAnchors()
    trialTrackBox:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, trialAlerts.savedVariables.xAxisTextBox, trialAlerts.savedVariables.yAxisTextBox)

    --register for notifications of menu or map opening
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", onSceneStateChange)

    --register for activation notifications, leaving this always active
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName .. "_activated", EVENT_PLAYER_ACTIVATED, activated)

    --register for player dead and alive notifications
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName .. "_playerDead", EVENT_PLAYER_DEAD, onMenuOpened)
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName .. "_playerAlive", EVENT_PLAYER_ALIVE, onMenuClosed)

    --register for group activity notifications
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName  .. "_group", EVENT_GROUP_UPDATE, UpdateGroupNameTable)
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName  .. "_groupJoin", EVENT_GROUP_MEMBER_JOINED, UpdateGroupNameTable)
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName  .. "_groupLeft", EVENT_GROUP_MEMBER_LEFT, UpdateGroupNameTable)
    EVENT_MANAGER:RegisterForEvent(trialAlerts.appName  .. "_groupStatus", EVENT_GROUP_MEMBER_CONNECTED_STATUS, UpdateGroupNameTable)

    --set is loaded boolean for use later, to stop scene change hiding anything at first load in
    zo_callLater(function () isLoaded = true end, 2000)
end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(trialAlerts.appName  .. "_loaded", EVENT_ADD_ON_LOADED, onAddOnLoaded)
