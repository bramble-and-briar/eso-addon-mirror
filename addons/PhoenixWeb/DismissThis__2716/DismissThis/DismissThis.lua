DismissThis = DismissThis or {}

DismissThis.name = "DismissThis"
DismissThis.initialized = false
DismissThis.version = "1.8"

-- All the abilityIDs for Familiars and Clannfears
DismissThis.Familiars = { 23304, 30631, 30636, 30641, 23319, 30647, 30652, 30657, 23316, 30664, 30669, 30674 }

-- All the abilityIDs for Twilights
DismissThis.Twilights = { 24613, 30581, 30584, 30587, 24636, 30592, 30595, 30598, 24639, 30618, 30622, 30626 }

-- All the abilityIDs for Grizzly Bears
DismissThis.Grizzlys = { 85982, 85983, 85984, 85985, 85986, 85987, 85988, 85989, 85990, 85991, 85992, 85993 }

local function loadBanker()
	if GetCollectibleUnlockStateById(6376) == COLLECTIBLE_UNLOCK_STATE_UNLOCKED_OWNED then
		UseCollectible(6376) --alfiq banker
	else
		UseCollectible(267) --banker
	end
end

local function loadFence()
	UseCollectible(300) -- fence
end

local function loadMerch()
	if GetCollectibleUnlockStateById(6378) == COLLECTIBLE_UNLOCK_STATE_UNLOCKED_OWNED then
		UseCollectible(6378) -- alfiq merchant
	else
		UseCollectible(301) -- merchant
	end
end

function DismissThis:DismissAllPets()
	DismissThis:DismissPet(DismissThis.Familiars)
	DismissThis:DismissPet(DismissThis.Twilights)
	DismissThis:DismissPet(DismissThis.Grizzlys)
end

function DismissThis:DismissAllPetsAssistants()
	DismissThis:DismissAll()
end

function DismissThis:DismissAssistants()
	local activeId = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT)
	if activeId ~= 0 then
		UseCollectible(activeId)
	end
end

function DismissThis:DismissVanityPets()
	local activeId = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_VANITY_PET)
	if activeId ~= 0 then
		UseCollectible(activeId)
	end
end

function DismissThis:DismissCompanions()
	local activeId = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_COMPANION)
	if activeId ~= 0 then
		UseCollectible(activeId)
	end
end

function DismissThis:DismissAll()
	DismissThis:DismissAllPets()
	DismissThis:DismissVanityPets()
	DismissThis:DismissCompanions()
	DismissThis:DismissAssistants()
end

function DismissThis:DismissPet(petList)
	local petAbilityIds = {}
	for _, abilityId in ipairs(petList) do
		petAbilityIds[abilityId] = true
	end

	-- Walk through the player's active buffs
	for i = GetNumBuffs("player"), 1, -1 do
		local _, _, _, buffSlot, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
		-- Compare the buff ability ID to the list of IDs we were given
		if petAbilityIds[abilityId] then
			CancelBuff(buffSlot)
		end
	end
end

function DismissThis:SummonBanker()

	loadBanker()
	
end

function DismissThis:SummonMerchant()

	loadMerch()
	
end

function DismissThis:SummonFence()

	loadFence()
	
end

function DismissThis.OnAddOnLoaded(event, addonName)

	-- Initialization stuff
	if addonName == DismissThis.name and not DismissThis.initialized then
		DismissThis.initialized = true

		if not SLASH_COMMANDS["/b"] then SLASH_COMMANDS["/b"] = loadBanker end
		if not SLASH_COMMANDS["/f"] then SLASH_COMMANDS["/f"] = loadFence end
		if not SLASH_COMMANDS["/m"] then SLASH_COMMANDS["/m"] = loadMerch end
		SLASH_COMMANDS["/dismissbanker"] = loadBanker
		SLASH_COMMANDS["/dismissfence"] = loadFence
		SLASH_COMMANDS["/dismissmerchant"] = loadMerch
		SLASH_COMMANDS["/dismisspets"] = function() DismissThis:DismissAllPets() end
		SLASH_COMMANDS["/dismissvanitypets"] = function() DismissThis:DismissVanityPets() end
		SLASH_COMMANDS["/dismisscompanions"] = function() DismissThis:DismissCompanions() end
		SLASH_COMMANDS["/dismissassistants"] = function() DismissThis:DismissAssistants() end
		SLASH_COMMANDS["/dismissall"] = function() DismissThis:DismissAll() end
		SLASH_COMMANDS["/dismissdebug"] = DismissThis.Debug

		EVENT_MANAGER:RegisterForEvent(DismissThis.name, EVENT_CHATTER_BEGIN, DismissThis.HandleChatterBegin)
		EVENT_MANAGER:UnregisterForEvent(DismissThis.name, EVENT_ADD_ON_LOADED)
	end
end

-- Handles dialogue start and dismisses only recognized assistants.
function DismissThis.HandleChatterBegin(eventCode, optionCount)
	if optionCount == 0 then return end

	local _, interactableName = GetGameCameraInteractableActionInfo()
	local activeAssistantId = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT)
	local activeAssistantName = activeAssistantId ~= 0 and GetCollectibleName(activeAssistantId) or nil

	if interactableName and interactableName == activeAssistantName then
		ZO_SharedInteraction:CloseChatterAndDismissAssistant()
	end
end

function DismissThis.Debug()
	local _, interactableName = GetGameCameraInteractableActionInfo()
	local assistantId = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT)
	local vanityPetId = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_VANITY_PET)
	local companionId = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_COMPANION)

	d(zo_strformat(GetString(DT_DEBUG_INTERACTABLE), interactableName or GetString(DT_DEBUG_NONE)))
	d(zo_strformat(GetString(DT_DEBUG_ASSISTANT), assistantId, assistantId ~= 0 and GetCollectibleName(assistantId) or GetString(DT_DEBUG_NONE)))
	d(zo_strformat(GetString(DT_DEBUG_VANITY_PET), vanityPetId, vanityPetId ~= 0 and GetCollectibleName(vanityPetId) or GetString(DT_DEBUG_NONE)))
	d(zo_strformat(GetString(DT_DEBUG_COMPANION), companionId, companionId ~= 0 and GetCollectibleName(companionId) or GetString(DT_DEBUG_NONE)))

	for i = 1, GetNumBuffs("player") do
		local _, _, _, buffSlot, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
		d(zo_strformat(GetString(DT_DEBUG_BUFF), i, buffSlot, abilityId))
	end
end

-- Do initialization when we receive EVENT_ADD_ON_LOADED
EVENT_MANAGER:RegisterForEvent(DismissThis.name, EVENT_ADD_ON_LOADED, DismissThis.OnAddOnLoaded)