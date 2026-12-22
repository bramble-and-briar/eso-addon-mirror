local addon = {}
addon.name = "SortedDungeons"
addon.version = 101
addon.versionString = "1.0.1"

local eventManager = GetEventManager()

local DUNGEON_ACTIVITY_TYPES = {
	LFG_ACTIVITY_DUNGEON,
	LFG_ACTIVITY_MASTER_DUNGEON,
}

local DUNGEON_SORT_KEYS = {
	GetDungeonFinderSortName = {
		caseInsensitive = true,
		tiebreaker = "GetId",
	},
	GetId = {},
}

-- Longer prefixes first so "les " / "los " are not cut down to "le " / "la ".
-- ru, zh, and jp dungeon names have no leading article, so they are absent here.
local LEADING_ARTICLES_BY_LANGUAGE = {
	en = {
		"the ",
	},
	de = {
		"der ",
		"die ",
		"das ",
	},
	fr = {
		"les ",
		"le ",
		"la ",
		"l'",
	},
	es = {
		"los ",
		"las ",
		"el ",
		"la ",
	},
}

local function OnAddOnLoaded(eventId, addonName)
	if addonName ~= addon.name then
		return
	end
	eventManager:UnregisterForEvent(addon.name, EVENT_ADD_ON_LOADED)

	local clientLanguage = GetCVar("Language.2")
	local leadingArticles = LEADING_ARTICLES_BY_LANGUAGE[clientLanguage]

	-- Gamepad submenu labels are ZoFontGamepad34 in a fixed width
	-- (ZO_GamepadSubMenuEntryLabelTemplate) and the row grows with the text
	-- (ZO_SharedGamepadEntry_SetHeightFromLabels). An inline veteran icon, or the
	-- "Veteran <<1>>" prefix, pushes longer names onto a second line. The list
	-- header is already the veteran tab, so the row name is just the dungeon.
	local function ClearGamepadVeteranDungeonPrefix()
		local masterDungeonLocations = ZO_ACTIVITY_FINDER_ROOT_MANAGER.sortedLocationsData[LFG_ACTIVITY_MASTER_DUNGEON]
		if not masterDungeonLocations then
			return
		end

		for _, location in ipairs(masterDungeonLocations) do
			if location:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SPECIFIC then
				location:SetNameGamepad(zo_strformat(SI_LFG_ACTIVITY_NAME, location:GetRawName()))
			end
		end
	end

	function ZO_ActivityFinderLocation_Base:GetDungeonFinderSortName()
		local formattedName = zo_strformat(SI_LFG_ACTIVITY_NAME, self:GetRawName())
		if not leadingArticles then
			return formattedName
		end

		local loweredName = zo_strlower(formattedName)
		for _, articlePrefix in ipairs(leadingArticles) do
			local _, articleEndIndex = zo_strfind(loweredName, "^" .. articlePrefix)
			if articleEndIndex then
				return zo_strsub(formattedName, articleEndIndex + 1)
			end
		end
		return formattedName
	end

	local function CompareDungeonFinderLocations(leftLocation, rightLocation)
		return ZO_TableOrderingFunction(
			leftLocation,
			rightLocation,
			"GetDungeonFinderSortName",
			DUNGEON_SORT_KEYS,
			ZO_SORT_ORDER_UP
		)
	end

	local function SortDungeonFinderLocations()
		local sortedLocationsData = ZO_ACTIVITY_FINDER_ROOT_MANAGER.sortedLocationsData
		for _, activityType in ipairs(DUNGEON_ACTIVITY_TYPES) do
			local locations = sortedLocationsData[activityType]
			if locations then
				table.sort(locations, CompareDungeonFinderLocations)
			end
		end
	end

	ClearGamepadVeteranDungeonPrefix()
	SortDungeonFinderLocations()
end

eventManager:RegisterForEvent(addon.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
