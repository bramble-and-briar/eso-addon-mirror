-- Group Finder searches made by the add-on, for the Group Finder notifications.
--
-- The game keeps one set of Group Finder filters and one list of results for everything. A search
-- here saves the player's filters, sets its own, asks for the search, and puts the player's back.
-- The game's own search manager ignores a completed search it did not start, and opening Find Group
-- always starts a new search, so the results left behind here are never shown there.

local KelaPadUI = KelaPadUI

local EVENT_NAMESPACE = "KelaPadUI_GroupFinderSearch"
-- A search that never answers is given up, so the next one can start.
local SEARCH_TIMEOUT_MS = 20000

KelaPadUI.GroupFinderSearch = {}
local Search = KelaPadUI.GroupFinderSearch

-- The game's screen with the results of Find Group.
Search.RESULTS_SCENE = "group_finder_gamepad_list"

-- In the order of the game's Find Group list.
Search.CATEGORIES =
{
	GROUP_FINDER_CATEGORY_DUNGEON,
	GROUP_FINDER_CATEGORY_ARENA,
	GROUP_FINDER_CATEGORY_TRIAL,
	GROUP_FINDER_CATEGORY_ENDLESS_DUNGEON,
	GROUP_FINDER_CATEGORY_PVP,
	GROUP_FINDER_CATEGORY_ZONE,
	GROUP_FINDER_CATEGORY_ADVENTURE_ZONE,
	GROUP_FINDER_CATEGORY_CUSTOM,
}

-- The game's filter lists take one choice for these categories and several for the others.
local SINGLE_CHOICE_PRIMARY =
{
	[GROUP_FINDER_CATEGORY_DUNGEON] = true,
	[GROUP_FINDER_CATEGORY_ARENA] = true,
	[GROUP_FINDER_CATEGORY_TRIAL] = true,
	[GROUP_FINDER_CATEGORY_PVP] = true,
}

-- The search under way: { id, onDone, startedMs, timeoutId }.
local pending = nil

local function ReadChoices(count, getOption)
	local chosen = {}
	for index = 1, count do
		local _, isSet = getOption(index)
		chosen[index] = isSet == true
	end
	return chosen
end

-- Changes only what differs. Unwanted choices go first, so the game's limit on the number of
-- choices is never passed on the way. The first secondary choice is "any": the game clears it
-- when another one is set. `chosen` is a list of true and false, or a function(index, name).
local function WriteChoices(chosen, count, getOption, setOption, singleChoice)
	local function IsWanted(index, name)
		if type(chosen) == "function" then
			return chosen(index, name)
		end
		return chosen[index] == true
	end
	if not singleChoice then
		for index = 2, count do
			local name, isSet = getOption(index)
			if isSet and not IsWanted(index, name) then
				setOption(index, false)
			end
		end
	end
	for index = 1, count do
		local name, isSet = getOption(index)
		if not isSet and IsWanted(index, name) then
			setOption(index, true)
		end
	end
end

-- Every Group Finder filter as it is now.
function Search.ReadFilters()
	return
	{
		category = GetGroupFinderFilterCategory(),
		primary = ReadChoices(GetGroupFinderFilterNumPrimaryOptions(), GetGroupFinderFilterPrimaryOptionByIndex),
		secondary = ReadChoices(GetGroupFinderFilterNumSecondaryOptions(), GetGroupFinderFilterSecondaryOptionByIndex),
		title = GetGroupFinderGroupFilterSearchString(),
		sizes = GetGroupFinderFilterGroupSizes(),
		playstyles = GetGroupFinderFilterPlaystyles(),
		champion = DoesGroupFinderFilterRequireChampion(),
		championPoints = GetGroupFinderFilterChampionPoints(),
		voip = DoesGroupFinderFilterRequireVOIP(),
		inviteCode = DoesGroupFinderFilterRequireInviteCode(),
		autoAccept = DoesGroupFinderFilterAutoAcceptRequests(),
		ownRole = DoesGroupFinderFilterRequireEnforceRoles(),
	}
end

-- Sets every filter. A field that is missing takes the game's default.
function Search.WriteFilters(filters)
	ResetGroupFinderFilterOptionsToDefault()
	SetGroupFinderFilterCategory(filters.category, false)
	-- Fills the choices of the new category.
	UpdateGroupFinderFilterOptions(false)
	if filters.primary then
		WriteChoices(filters.primary, GetGroupFinderFilterNumPrimaryOptions(), GetGroupFinderFilterPrimaryOptionByIndex,
			SetGroupFinderFilterPrimaryOptionByIndex, SINGLE_CHOICE_PRIMARY[filters.category])
	end
	-- After the primary choice: PvP lists campaigns or battlegrounds depending on it.
	if filters.secondary then
		WriteChoices(filters.secondary, GetGroupFinderFilterNumSecondaryOptions(), GetGroupFinderFilterSecondaryOptionByIndex,
			SetGroupFinderFilterSecondaryOptionByIndex, false)
	end
	if filters.title then
		SetGroupFinderGroupFilterSearchString(filters.title)
	end
	if filters.sizes then
		SetGroupFinderFilterGroupSizeFlags(filters.sizes)
	end
	if filters.playstyles then
		SetGroupFinderFilterPlaystyleFlags(filters.playstyles)
	end
	if filters.champion ~= nil then
		SetGroupFinderFilterRequiresChampion(filters.champion)
	end
	if filters.championPoints then
		SetGroupFinderFilterChampionPoints(filters.championPoints)
	end
	if filters.voip ~= nil then
		SetGroupFinderFilterRequiresVOIP(filters.voip)
	end
	if filters.inviteCode ~= nil then
		SetGroupFinderFilterRequiresInviteCode(filters.inviteCode)
	end
	if filters.autoAccept ~= nil then
		SetGroupFinderFilterAutoAcceptRequests(filters.autoAccept)
	end
	if filters.ownRole ~= nil then
		SetGroupFinderFilterEnforceRoles(filters.ownRole)
	end
end

-- True while the game's results are on screen, about to be, or behind a screen opened from them. The
-- game's rows only hold a place in the latest results, so another search would change what they mean.
local function IsResultsScreenInUse()
	return GROUP_FINDER_GAMEPAD_LIST_SCENE:IsShowing()
		or SCENE_MANAGER:IsShowingNext(Search.RESULTS_SCENE)
		or SCENE_MANAGER:IsSceneOnStack(Search.RESULTS_SCENE)
end

-- Why no search can start now, as a short code for the log, or nil when one can.
function Search.GetBlockReason()
	if pending then
		return "searching"
	elseif ZO_GroupFinder_Shared.IsGroupFinderLocked() then
		return "locked"
	elseif GROUP_FINDER_SCENE_GAMEPAD:IsShowing() or IsResultsScreenInUse() then
		return "groupFinderOpen"
	elseif GROUP_FINDER_SEARCH_MANAGER:GetSearchState() == ZO_GROUP_FINDER_SEARCH_STATES.QUEUED then
		return "playerSearch"
	elseif IsGroupFinderSearchOnCooldown() then
		return "cooldown"
	end
	return nil
end

local function Finish(result)
	local search = pending
	if not search then
		return
	end
	pending = nil
	zo_removeCallLater(search.timeoutId)
	EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_GROUP_FINDER_SEARCH_COMPLETE)
	search.onDone(result, GetGameTimeMilliseconds() - search.startedMs)
end

local function OnSearchComplete(_, result, searchId)
	if pending and searchId == pending.id then
		Finish(result)
	end
end

-- Searches with `filters`, then calls onDone(result, elapsedMs); result is nil when no answer came.
-- The results are the game's current search listings and are only valid inside onDone.
-- `playerFilters` is what the filters are put back to (the current ones by default).
-- Returns true when the search started, or false and the reason.
function Search.Start(filters, onDone, playerFilters)
	local reason = Search.GetBlockReason()
	if reason then
		return false, reason
	end
	playerFilters = playerFilters or Search.ReadFilters()
	Search.WriteFilters(filters)
	local searchId = RequestGroupFinderSearch()
	Search.WriteFilters(playerFilters)
	if not searchId then
		return false, "refused"
	end
	pending = { id = searchId, onDone = onDone, startedMs = GetGameTimeMilliseconds() }
	pending.timeoutId = zo_callLater(function() Finish(nil) end, SEARCH_TIMEOUT_MS)
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GROUP_FINDER_SEARCH_COMPLETE, OnSearchComplete)
	return true
end
