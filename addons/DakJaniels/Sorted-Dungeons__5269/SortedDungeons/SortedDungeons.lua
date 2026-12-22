local ADDON_NAME = "SortedDungeons"

local DUNGEON_ACTIVITY_TYPES = {
	LFG_ACTIVITY_DUNGEON,
	LFG_ACTIVITY_MASTER_DUNGEON,
}

-- Longer prefixes first so "les " / "los " are not cut down to "le " / "la ".
-- ru, zh, and jp dungeon names have no leading article, so they are absent here.
local LEADING_ARTICLES_BY_LANGUAGE = {
	en = { "the " },
	de = { "der ", "die ", "das " },
	fr = { "les ", "le ", "la ", "l'" },
	es = { "los ", "las ", "el ", "la " },
}

local leadingArticles = LEADING_ARTICLES_BY_LANGUAGE[GetCVar("Language.2")]

local function GetFormattedActivityName(location)
	return zo_strformat(SI_LFG_ACTIVITY_NAME, location:GetRawName())
end

local function GetDungeonFinderSortName(location)
	local formattedName = GetFormattedActivityName(location)
	if leadingArticles then
		local loweredName = zo_strlower(formattedName)
		for _, articlePrefix in ipairs(leadingArticles) do
			if zo_strsub(loweredName, 1, #articlePrefix) == articlePrefix then
				return zo_strsub(formattedName, #articlePrefix + 1)
			end
		end
	end
	return formattedName
end

local function CompareDungeonFinderLocations(leftLocation, rightLocation)
	local leftSortName = zo_strlower(GetDungeonFinderSortName(leftLocation))
	local rightSortName = zo_strlower(GetDungeonFinderSortName(rightLocation))
	if leftSortName == rightSortName then
		return leftLocation:GetId() < rightLocation:GetId()
	end
	return leftSortName < rightSortName
end

local function SortDungeonFinderLocations()
	for _, activityType in ipairs(DUNGEON_ACTIVITY_TYPES) do
		table.sort(ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activityType), CompareDungeonFinderLocations)
	end
end

local function GetDungeonFinderNameWithPledgeMarker(location, displayedName)
	local undauntedPledgesLibrary = LibUndauntedPledges
	if
		not undauntedPledgesLibrary
		or not ZO_IsActivityTypeDungeon(location:GetActivityType())
		or not location:IsSpecificEntryType()
	then
		return displayedName
	end

	local zoneId, questId = undauntedPledgesLibrary.LookupIds(location:GetId(), undauntedPledgesLibrary.TYPE_ACTIVITY)
	if zoneId == 0 then
		return displayedName
	end

	local isCurrentPledge = undauntedPledgesLibrary.IsPledge(zoneId)
	if not isCurrentPledge and not (questId ~= 0 and HasQuest(questId)) then
		return displayedName
	end

	local undauntedKeyIconMarkup =
		ZO_Currency_GetPlatformFormattedCurrencyIcon(CURT_UNDAUNTED_KEYS, nil, not isCurrentPledge)
	if not isCurrentPledge then
		undauntedKeyIconMarkup = ZO_DISABLED_TEXT:Colorize(undauntedKeyIconMarkup)
	end
	return displayedName .. " " .. undauntedKeyIconMarkup
end

local function RefreshDungeonFinderPledgeMarkers()
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()
end

local function ScheduleDailyPledgeMarkerRefresh()
	local millisecondsUntilDailyReset = (GetTimeUntilNextDailyLoginRewardClaimS() * 1000) + 1000
	zo_callLater(function()
		RefreshDungeonFinderPledgeMarkers()
		ScheduleDailyPledgeMarkerRefresh()
	end, millisecondsUntilDailyReset)
end

local function OnAddOnLoaded(_, addonName)
	if addonName ~= ADDON_NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

	local originalGetNameKeyboard = ZO_ActivityFinderLocation_Base.GetNameKeyboard
	local originalGetNameGamepad = ZO_ActivityFinderLocation_Base.GetNameGamepad

	-- Gamepad submenu labels are ZoFontGamepad34 in a fixed width
	-- (ZO_GamepadSubMenuEntryLabelTemplate) and the row grows with the text
	-- (ZO_SharedGamepadEntry_SetHeightFromLabels). The "Veteran <<1>>" prefix
	-- pushes longer names onto a second line. The list header is already the
	-- veteran tab, so the row name is just the dungeon.
	function ZO_ActivityFinderLocation_Base:GetNameKeyboard()
		return GetDungeonFinderNameWithPledgeMarker(self, originalGetNameKeyboard(self))
	end

	function ZO_ActivityFinderLocation_Base:GetNameGamepad()
		local displayedName = originalGetNameGamepad(self)
		if self:GetActivityType() == LFG_ACTIVITY_MASTER_DUNGEON and self:IsSpecificEntryType() then
			displayedName = GetFormattedActivityName(self)
		end
		return GetDungeonFinderNameWithPledgeMarker(self, displayedName)
	end

	SortDungeonFinderLocations()

	if LibUndauntedPledges then
		EVENT_MANAGER:RegisterForEvent(
			ADDON_NAME,
			EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,
			RefreshDungeonFinderPledgeMarkers
		)
		if LibServerResetTime then
			LibServerResetTime.RegisterForDailyResetCallback(ADDON_NAME, RefreshDungeonFinderPledgeMarkers)
		else
			ScheduleDailyPledgeMarkerRefresh()
		end
	end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
