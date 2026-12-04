local appName = "wardTracker"

local debug = false
local isInCombat = false
local wardWarningPercentage = 0.50
local wardThreshold = 0
local shieldStr = 0
local totalOriginalShield = 0
local shieldActive = false
local changeGained = 1
local changeGone = 2
local changeUpdated = 3
local abilityTypeDamageShield = 15
local boundArmamentsID = 203447
local hasStacks = false
local crystalWeaponID = 46331
local hasCrystalStacks = false
local crystalFragID = 46327
local isMenuOpen = false
local ward1 = false
local ward2 = false

wardTracker = {}

wardTracker.defaults = {
	trackShields = true,
    yAxisText = 500,
    xAxisText = 500,
	yAxisTextShield = 400,
    xAxisTextShield = 1100,
    lastSeenVersion = 0
}

--print message to chat box
local function printMessage(msg)
	local chat = LibChatMessage(appName, "MA")
	chat:Print(msg)
end

--check if LibNotify is available
local function isLibAvailable()
    if LibNotify and type(LibNotify.notifyForAddonPlease) == "function" then
        return true
    else 
		return false
    end
end

--whenever shield is added, updated, removed, this is for notification that a specific shield has ended
local function WardCheck(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitID, abilityID)

	if unitTag ~= "player" then return end
    if abilityType ~= abilityTypeDamageShield then return end

	local name = tostring(effectName)

	--if shield was added
	if changeType == changeGained then
		if name == "Hardened Ward" then
			ward1 = true
			--hardened ward gained
			wardTrackShieldTextHardened:SetHidden(true)
		elseif name == "Warding Contingency" then
			ward2 = true
			--warding contingency gained
			wardTrackShieldTextWarding:SetHidden(true)
		end
		if debug then printMessage("WardCheck, changeGained: " .. name) end

	--if shield was removed
	elseif changeType == changeGone then
		if name == "Hardened Ward" then
			ward1 = false
			--Hardened Ward ended
			if wardTracker.savedVariables.trackShields and isInCombat then wardTrackShieldTextHardened:SetHidden(false) end
		elseif name == "Warding Contingency" then
			ward2 = false
			--Warding Contingency ended
			if wardTracker.savedVariables.trackShields and isInCombat then wardTrackShieldTextWarding:SetHidden(false) end
		end
		if debug then printMessage("WardCheck, changeGone: " .. name) end

	--shield was updated
	elseif changeType == changeUpdated then
		if debug then printMessage("WardCheck, changeUpdated: " .. name) end
	end
end

--triggers whenever shield is added, updated, removed. Saves player's shield value whenever a shield is added or updated
local function OnAnyWardChange(eventCode, unitTag, unitAttributeVisual, statType, attributeType, powerType, oldValue, newValue, oldMaxValue, newMaxValue, sequenceId)

	if unitTag ~= "player" then return end
	if unitAttributeVisual ~= 5 then return end

	--player receives first shield
	if eventCode == EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED then
		shieldStr = newValue or oldValue or 0
		totalOriginalShield = newMaxValue or shieldStr
		wardThreshold = totalOriginalShield * wardWarningPercentage
		wardTrackAddonTextIcon:SetText("")
		wardTrackAddonText:SetHidden(true)
	--player shield has been updated (damaged, refreshed, or 2nd shield added/removed)
	elseif eventCode == EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED then
		shieldActive = true
		shieldStr = newValue
		--a second shield was added (max increased)
		if newMaxValue > oldMaxValue then
			totalOriginalShield = totalOriginalShield + (newMaxValue - oldMaxValue)
			wardThreshold = totalOriginalShield * wardWarningPercentage
			wardTrackAddonTextIcon:SetText("")
			wardTrackAddonText:SetHidden(true)
		--one of multiple shields expired (max decreased, but shield still active)
		elseif newMaxValue < oldMaxValue then
			totalOriginalShield = math.max(newMaxValue, totalOriginalShield - (oldMaxValue - newMaxValue))
			wardThreshold = totalOriginalShield * wardWarningPercentage
		end
		--check if combined shield dropped below 50% of combined original values
		if shieldStr > 0 and wardThreshold >= shieldStr and isInCombat and wardTracker.savedVariables.trackShields then
			--PlaySound(SOUNDS.DUEL_START)
			wardTrackAddonTextIcon:SetText("Shield LOW Re-Cast!")
			wardTrackAddonText:SetHidden(false)
		end
	--player has lost all shields completely
	elseif eventCode == EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED then
		shieldActive = false
		shieldStr = 0
		totalOriginalShield = 0
		wardThreshold = 0
		if wardTracker.savedVariables.trackShields and isInCombat then
			--PlaySound(SOUNDS.DUEL_START)
			wardTrackAddonTextIcon:SetText("Shield DOWN Re-Cast!")
			wardTrackAddonText:SetHidden(false)
		end
	else
		return
	end
end

--whenever crystal weapon buff is gained
local function crystalNotify(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, 
    effectType, abilityType, statusEffectType, unitName, unitID, abilityID)

	if unitTag ~= "player" then return end
    if abilityID ~= crystalWeaponID then return end

    if changeType == 2 then
		--display message
		if isInCombat then
			wardTrackAddonTextCrystal:SetHidden(false)
		end
		hasStacks = false
    elseif changeType == 1 then
		--clear message
		wardTrackAddonTextCrystal:SetHidden(true)
		hasStacks = true
    end
end

--whenever a stack of bound armaments is gained
local function boundNotify(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, 
    effectType, abilityType, statusEffectType, unitName, unitID, abilityID)

	if unitTag ~= "player" then return end
    if abilityID ~= boundArmamentsID then return end

    if changeType == 2 then
		--clear message
		wardTrackAddonTextBound:SetHidden(true)
		hasStacks = false
    elseif changeType == 3 then
		--if stack is above 4 display message else clear
		if stackCount >= 4 then
			wardTrackAddonTextBound:SetHidden(false)
			hasStacks = true
		else
			wardTrackAddonTextBound:SetHidden(true)
			hasStacks = false
		end
    end
end

--whenever crystal frag proc is ready
local function fragNotify(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, 
    effectType, abilityType, statusEffectType, unitName, unitID, abilityID)

	if unitTag ~= "player" then return end
    if abilityID ~= crystalFragID then return end

    if changeType == 2 then
		--clear message
		wardTrackAddonTextFrag:SetHidden(true)
		hasStacks = false
    elseif changeType == 1 then
		--display message
		wardTrackAddonTextFrag:SetHidden(false)
    end
end

--when player is in and out of combat
local function OnPlayerCombatState(event, inCombat)
	if inCombat ~= isInCombat then
		isInCombat = inCombat
		--if player is not in combat hide text area
        if not inCombat then
            wardTrackAddonTextIcon:SetText("")
            wardTrackAddonText:SetHidden(true)
			wardTrackAddonTextBound:SetHidden(true)
			wardTrackAddonTextCrystal:SetHidden(true)
			wardTrackAddonTextFrag:SetHidden(true)
			wardTrackShieldTextHardened:SetHidden(true)
			wardTrackShieldTextWarding:SetHidden(true)
        end
	end
end

--register for notifications about shields
local function registerAlerts()
    EVENT_MANAGER:RegisterForEvent("hwtEvent", EVENT_PLAYER_COMBAT_STATE, OnPlayerCombatState)
	EVENT_MANAGER:RegisterForEvent("hwtEvent", EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, OnAnyWardChange)
	EVENT_MANAGER:RegisterForEvent("hwtEvent", EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, OnAnyWardChange)
	EVENT_MANAGER:RegisterForEvent("hwtEvent", EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, OnAnyWardChange)
	EVENT_MANAGER:RegisterForEvent("hwtEvent", EVENT_EFFECT_CHANGED, WardCheck)
	EVENT_MANAGER:RegisterForEvent("baEvent", EVENT_EFFECT_CHANGED, boundNotify)
    EVENT_MANAGER:AddFilterForEvent("baEvent", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, boundArmamentsID)
	EVENT_MANAGER:RegisterForEvent("cwEvent", EVENT_EFFECT_CHANGED, crystalNotify)
    EVENT_MANAGER:AddFilterForEvent("cwEvent", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, crystalWeaponID)
	EVENT_MANAGER:RegisterForEvent("cfEvent", EVENT_EFFECT_CHANGED, fragNotify)
    EVENT_MANAGER:AddFilterForEvent("cfEvent", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, crystalFragID)
end

--unregister for notifications about shields
local function unRegisterAlerts()
    EVENT_MANAGER:UnregisterForEvent("hwtEvent", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("hwtEvent", EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED)
	EVENT_MANAGER:UnregisterForEvent("hwtEvent", EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED)
	EVENT_MANAGER:UnregisterForEvent("baEvent", EVENT_EFFECT_CHANGED)

end

--when UI opens
local function onMenuOpened()
	isMenuOpen = true

	--hide text area
    wardTrackAddonText:SetHidden(true)
	wardTrackAddonTextBound:SetHidden(true)
	wardTrackAddonTextCrystal:SetHidden(true)
	wardTrackAddonTextFrag:SetHidden(true)
	wardTrackShieldTextHardened:SetHidden(true)
	wardTrackShieldTextWarding:SetHidden(true)
end

--when UI closes
local function onMenuClosed()
	isMenuOpen = false

	--if player has active shield and is in combat show text area when exiting menu otherwise leave hidden
	if shieldActive and isInCombat then
    	wardTrackAddonText:SetHidden(false)
	end
	if hasStacks and isInCombat then
		wardTrackAddonTextBound:SetHidden(false)
	end
	if hasCrystalStacks and isInCombat then
		wardTrackAddonTextCrystal:SetHidden(false)
	end
	if not ward1 and isInCombat then
		wardTrackShieldTextHardened:SetHidden(false)
	end
	if not ward2 and isInCombat then
		wardTrackShieldTextWarding:SetHidden(false)
	end
end

--UI has been opened or closed
local function onSceneStateChange(scene, oldState, newState)
	local sceneName = SCENE_MANAGER:GetCurrentScene():GetName()
	if sceneName == "hud" then
		if  newState == SCENE_HIDING then onMenuOpened()
		elseif  newState == SCENE_HIDDEN then onMenuClosed()
		end
	end
end

--change skill notify text anchor to move around the screen at app start
local function setAnchorStartup(x, y)  
    wardTrackText:ClearAnchors()
    wardTrackText:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

--change shield text anchor to move around the screen at app start
local function setAnchorStartupShield(x, y)  
    wardTrackShieldText:ClearAnchors()
    wardTrackShieldText:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

--change skill notify text anchor to move text around the screen
local function setAnchor(x, y)  
    wardTrackAddonTextBound:SetHidden(false)
	wardTrackAddonTextCrystal:SetHidden(false)
    zo_callLater(function () if isMenuOpen == true then wardTrackAddonTextBound:SetHidden(true) wardTrackAddonTextCrystal:SetHidden(true) end end, 2000)
    wardTrackText:ClearAnchors()
    wardTrackText:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

--change shield text anchor to move text around the screen
local function setAnchorShield(x, y)  
    wardTrackShieldTextHardened:SetHidden(false)
	wardTrackShieldTextWarding:SetHidden(false)
    zo_callLater(function () if isMenuOpen == true then wardTrackShieldTextHardened:SetHidden(true) wardTrackShieldTextWarding:SetHidden(true) end end, 2000)
    wardTrackShieldText:ClearAnchors()
    wardTrackShieldText:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

--setup options menu
local function createOptions()

    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "Hardened Ward Tracker",
        displayName = "Hardened Ward Tracker",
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
            name = "Track Shields",
            tooltip = "Show notifications when shields get low or expire.",
            getFunc = function()
                return wardTracker.savedVariables.trackShields
            end,
            setFunc = function(value)
                wardTracker.savedVariables.trackShields = value
            end,
            default = wardTracker.defaults.trackShields,
        },
        {
            type = "slider",
            name = "Skill Notify Text x Position",
            tooltip = "Adjust the left and right position of the Skill Notify text.",
            min = 0, max = 2200, step = 10,
            getFunc = function()
                return wardTracker.savedVariables.xAxisText
            end,
            setFunc = function(value)
                wardTracker.savedVariables.xAxisText = value
                setAnchor(wardTracker.savedVariables.xAxisText, wardTracker.savedVariables.yAxisText)
            end,
            default = wardTracker.defaults.xAxisText,
        },
        {
            type = "slider",
            name = "Skill Notify Text y Position",
            tooltip = "Adjust the up and down position of the Skill Notify text.",
            min = 0, max = 1200, step = 10,
            getFunc = function()
                return wardTracker.savedVariables.yAxisText
            end,
            setFunc = function(value)
                wardTracker.savedVariables.yAxisText = value
                setAnchor(wardTracker.savedVariables.xAxisText, wardTracker.savedVariables.yAxisText)
            end,
            default = wardTracker.defaults.yAxisText,
        },
		{
            type = "slider",
            name = "Shield Text x Position",
            tooltip = "Adjust the left and right position of the Shield text.",
            min = 0, max = 2200, step = 10,
            getFunc = function()
                return wardTracker.savedVariables.xAxisTextShield
            end,
            setFunc = function(value)
                wardTracker.savedVariables.xAxisTextShield = value
                setAnchorShield(wardTracker.savedVariables.xAxisTextShield, wardTracker.savedVariables.yAxisTextShield)
            end,
            default = wardTracker.defaults.xAxisTextShield,
        },
        {
            type = "slider",
            name = "Shield Text y Position",
            tooltip = "Adjust the up and down position of the Shield text.",
            min = 0, max = 1200, step = 10,
            getFunc = function()
                return wardTracker.savedVariables.yAxisTextShield
            end,
            setFunc = function(value)
                wardTracker.savedVariables.yAxisTextShield = value
                setAnchorShield(wardTracker.savedVariables.xAxisTextShield, wardTracker.savedVariables.yAxisTextShield)
            end,
            default = wardTracker.defaults.yAxisTextShield,
        },
        {
            type = "divider",
            height = 0,
            width = "full",
        }
    }

    LAM:RegisterAddonPanel("Hardened Ward Tracker", panelData)
    LAM:RegisterOptionControls("Hardened Ward Tracker", optionsData)
end

--handle addon loaded callback
local function onAddOnLoadedWard(event, name)
    --if add-on loaded was not this add-on quit
    if name ~= appName then
        return
    end

    --unregister for notifications of add-on loaded
    EVENT_MANAGER:UnregisterForEvent(appName, EVENT_ADD_ON_LOADED)

	--load saved variables
    wardTracker.savedVariables = ZO_SavedVars:NewCharacterIdSettings("wardTrackAddonVars", 1, "Settings", wardTracker.defaults, GetUnitName("player"))

	--notify about new library
	if not isLibAvailable() then
		zo_callLater(function() printMessage("add-on Disabled") printMessage("Please install LibNotify from the browse add-ons menu") end, 500)
		return
    elseif isLibAvailable() --[[ todo: and wardTracker.savedVariables.trackWard]] then
		--notify that add-on has been loaded
		zo_callLater(function() printMessage("add-on loaded") end, 500)
	end

	--setup add on menu options
    createOptions()

    --setup text for shield notifications
    wardTrackAddonText:SetMovable(true)
    wardTrackAddonTextIcon:SetFont("$(GAMEPAD_MEDIUM_FONT)|$(GP_61)|soft-shadow-thick")
    wardTrackAddonTextIcon:SetText("")
    wardTrackAddonTextIcon:SetColor(255, 0, 0, 255)
    wardTrackAddonText:SetHidden(true)

	--setup text for bound armaments, crystal weapon and crystal frag
	wardTrackText:SetMovable(true)

	--setup text for bound armaments
    wardTrackAddonTextBound:SetFont("$(GAMEPAD_MEDIUM_FONT)|$(GP_54)|soft-shadow-thick")
    wardTrackAddonTextBound:SetText("Bound Armaments")
    --wardTrackAddonTextBoundIcon:SetColor(255, 0, 0, 255)
    wardTrackAddonTextBound:SetHidden(true)

	--setup text for crystal weapon
    wardTrackAddonTextCrystal:SetFont("$(GAMEPAD_MEDIUM_FONT)|$(GP_54)|soft-shadow-thick")
    wardTrackAddonTextCrystal:SetText("Crystal Weapon")
    --wardTrackAddonTextCrystalIcon:SetColor(255, 0, 0, 255)
    wardTrackAddonTextCrystal:SetHidden(true)

	--setup text for crystal frag
    wardTrackAddonTextFrag:SetFont("$(GAMEPAD_MEDIUM_FONT)|$(GP_54)|soft-shadow-thick")
    wardTrackAddonTextFrag:SetText("Crystal Frag")
    --wardTrackAddonTextCrystalIcon:SetColor(255, 0, 0, 255)
    wardTrackAddonTextFrag:SetHidden(true)

	--setup text for shields being down
	wardTrackShieldText:SetMovable(true)

	--setup text for hardened ward down
	wardTrackShieldTextHardened:SetFont("$(GAMEPAD_MEDIUM_FONT)|$(GP_54)|soft-shadow-thick")
	wardTrackShieldTextHardened:SetText("Hardened Ward Down")
	--wardTrackShieldTextHardened:SetColor(255, 0, 0, 255)
    wardTrackShieldTextHardened:SetHidden(true)
	
	--setup text for warding contingency down
	wardTrackShieldTextWarding:SetFont("$(GAMEPAD_MEDIUM_FONT)|$(GP_54)|soft-shadow-thick")
	wardTrackShieldTextWarding:SetText("Warding Contingency Down")
	--wardTrackShieldTextWarding:SetColor(255, 0, 0, 255)
    wardTrackShieldTextWarding:SetHidden(true)

	--setup 2 text places on screen
    setAnchorStartup(wardTracker.savedVariables.xAxisText, wardTracker.savedVariables.yAxisText)
	setAnchorStartupShield(wardTracker.savedVariables.xAxisTextShield, wardTracker.savedVariables.yAxisTextShield)

    --register for combat alerts
    registerAlerts()

    --register for notifications of menu or map opening
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", onSceneStateChange)

end

--register for notification that an addon has been loaded
EVENT_MANAGER:RegisterForEvent(appName, EVENT_ADD_ON_LOADED, onAddOnLoadedWard)
