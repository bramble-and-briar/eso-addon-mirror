--- @diagnostic disable: param-type-mismatch
local BlacklistedCollections =
{
	name = "BlacklistedCollections",
	savedVariableVersion = 1,
	defaultSavedVariables =
	{
		blacklistedCollectibleIds = {},
	},
}

local blacklistedCollectibleIds

local function PrintChatMessage(messageText)
	CHAT_ROUTER:AddSystemMessage("[Blacklisted Collections] " .. messageText)
end

local function FormatCollectibleEntry(collectibleId)
	return zo_strformat("<<1>> - <<2>>", collectibleId, zo_iconTextFormat(GetCollectibleIcon(collectibleId), 18, 18, GetCollectibleName(collectibleId)))
end

local function RefreshCollectionsBook()
	-- refreshGroups is created in ZO_CollectionsBook:OnDeferredInitialize, which performs its own full build.
	if COLLECTIONS_BOOK.refreshGroups then
		COLLECTIONS_BOOK:UpdateCollectionLater()
	end
end

function BlacklistedCollections.IsBlacklisted(collectibleId)
	return blacklistedCollectibleIds[collectibleId] ~= nil
end

function BlacklistedCollections.AddToBlacklist(collectibleId)
	blacklistedCollectibleIds[collectibleId] = true
	RefreshCollectionsBook()
end

function BlacklistedCollections.RemoveFromBlacklist(collectibleId)
	if not blacklistedCollectibleIds[collectibleId] then
		return false
	end
	blacklistedCollectibleIds[collectibleId] = nil
	RefreshCollectionsBook()
	return true
end

function BlacklistedCollections.ClearBlacklist()
	ZO_ClearTable(blacklistedCollectibleIds)
	RefreshCollectionsBook()
end

function BlacklistedCollections.ClearBlacklistCategory(categoryId)
	local categoryData = ZO_COLLECTIBLE_DATA_MANAGER:GetCategoryDataById(categoryId)
	if not categoryData then
		return false
	end
	for _, collectibleData in ipairs(categoryData:GetAllCollectibleDataObjects()) do
		blacklistedCollectibleIds[collectibleData:GetId()] = nil
	end
	RefreshCollectionsBook()
	return true
end

local function PrintBlacklist()
	local sortedCollectibleIds = {}
	for collectibleId in pairs(blacklistedCollectibleIds) do
		table.insert(sortedCollectibleIds, collectibleId)
	end
	if #sortedCollectibleIds == 0 then
		PrintChatMessage("No hidden collectibles.")
		return
	end
	table.sort(sortedCollectibleIds)
	for _, collectibleId in ipairs(sortedCollectibleIds) do
		local collectibleData = ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(collectibleId)
		if collectibleData then
			PrintChatMessage(zo_strformat("<<1>> (<<2>> - <<3>>)", FormatCollectibleEntry(collectibleId), collectibleData:GetCategoryId(), collectibleData:GetCategoryFormattedName()))
		else
			PrintChatMessage(FormatCollectibleEntry(collectibleId))
		end
	end
end

local function OnSlashCommand(argumentText)
	local commandName, commandArgument = zo_strmatch(argumentText, "^%s*(%S*)%s*(.-)%s*$")
	commandName = zo_strlower(commandName)

	if commandName == "list" then
		PrintBlacklist()
	elseif commandName == "remove" then
		local collectibleId = tonumber(commandArgument)
		if BlacklistedCollections.RemoveFromBlacklist(collectibleId) then
			PrintChatMessage("Restored " .. FormatCollectibleEntry(collectibleId))
		else
			PrintChatMessage("Not hidden: " .. commandArgument)
		end
	elseif commandName == "clear" and zo_strlower(commandArgument) == "all" then
		BlacklistedCollections.ClearBlacklist()
		PrintChatMessage("Restored all hidden collectibles.")
	elseif commandName == "clear" and BlacklistedCollections.ClearBlacklistCategory(tonumber(commandArgument)) then
		PrintChatMessage("Restored hidden collectibles in " .. commandArgument)
	else
		PrintChatMessage("/bc list | /bc remove <collectibleId> | /bc clear <categoryId> | /bc clear all")
	end
end

local function OnAddOnLoaded(_, addOnName)
	if addOnName ~= BlacklistedCollections.name then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(BlacklistedCollections.name, EVENT_ADD_ON_LOADED)

	local savedVariables = ZO_SavedVars:NewAccountWide("BlacklistedCollections_SavedVariables", BlacklistedCollections.savedVariableVersion, nil, BlacklistedCollections.defaultSavedVariables)
	blacklistedCollectibleIds = savedVariables.blacklistedCollectibleIds

	-- Category trees call IsHiddenFromCollection directly; IsShownInCollection is its negation.
	local originalIsHiddenFromCollection = ZO_CollectibleData_Base.IsHiddenFromCollection
	--- @diagnostic disable-next-line: duplicate-set-field
	function ZO_CollectibleData_Base:IsHiddenFromCollection()
		return blacklistedCollectibleIds[self.collectibleId] ~= nil or originalIsHiddenFromCollection(self)
	end

	ZO_PostHook(ZO_CollectibleTile_Keyboard, "AddMenuOptions", function (collectibleTile)
		local collectibleId = collectibleTile.collectibleData:GetId()
		AddMenuItem("Hide from Collections", function ()
			BlacklistedCollections.AddToBlacklist(collectibleId)
			PrintChatMessage("Hidden " .. FormatCollectibleEntry(collectibleId))
		end)
	end)

	SLASH_COMMANDS["/bc"] = OnSlashCommand
end

EVENT_MANAGER:RegisterForEvent(BlacklistedCollections.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)