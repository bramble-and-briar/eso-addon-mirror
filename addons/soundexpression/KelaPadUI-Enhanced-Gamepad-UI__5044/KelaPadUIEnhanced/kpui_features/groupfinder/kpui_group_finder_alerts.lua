-- Searches the Group Finder in the background for the watched categories, and tells the player about
-- each new group in system chat and with the game's center-screen announcement.
--
-- This runs on a timer because the game has no event for a new group: its list only changes when a
-- search is made. No timer runs while nothing is watched or both kinds of notification are off.

local KelaPadUI = KelaPadUI

local Search = KelaPadUI.GroupFinderSearch
local Watches = KelaPadUI.GroupFinderWatches
local Join = KelaPadUI.GroupFinderJoin

KelaPadUI.GroupFinderAlerts = {}
local Alerts = KelaPadUI.GroupFinderAlerts

local EVENT_NAMESPACE = "KelaPadUI_GroupFinderAlerts"
-- Lets the character and its menus finish loading before the first search.
local LOGIN_DELAY_MS = 5000
-- How soon to try again when the game is still busy with a search, and when the player is.
local BUSY_RETRY_MS = 1000
local PAUSED_RETRY_MS = 3000
-- The game shows an error of its own for each failed search, so the wait doubles after each one.
local FIRST_FAILURE_WAIT_MS = 60000
local MAX_FAILURE_WAIT_MS = 600000
-- A group is announced again only after it was gone this long.
local FORGET_MS = 600000
-- Chat lines for one batch of new groups; the rest are counted in one more line.
local MAX_CHAT_LINES = 5
local ANNOUNCE_ICON = "EsoUI/Art/LFG/Gamepad/gp_LFG_groupFinder_findGroup.dds"

local ANY_ROLE_ICON = "EsoUI/Art/LFG/LFG_any_down_no_glow_64.dds"
local ROLE_ICON_SIZE = 28
local ROLES = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS }

-- The difficulty choices of the game's list, for a watch on both.
local NUM_DIFFICULTIES = 2

-- [category] = { lastMs, difficulty, changed }: when it was last searched, and what comes next.
local states = {}
-- [key] = when the group was last in a search, for the groups already announced or waiting.
local seen = {}
-- Groups found and not announced yet: { key, category, title, activity, leader }.
local waiting = {}

local timerId = nil
local isLoaded = false
local failures = 0
local notBeforeMs = 0
-- The search last started: { category, filters }.
local last = {}

local function GetState(category)
	local state = states[category]
	if not state then
		state = { difficulty = 1 }
		states[category] = state
	end
	return state
end

-- With both difficulties watched, each is one search, so the category is searched twice as often
-- (within the limit) to keep each difficulty at the chosen time.
local function GetIntervalMs(category)
	local state = GetState(category)
	local seconds = Watches.GetSeconds()
	if state.changed then
		seconds = Watches.MIN_SECONDS
	elseif Watches.WatchesBothDifficulties(category) then
		seconds = zo_max(Watches.MIN_SECONDS, seconds / 2)
	end
	return seconds * 1000
end

-- The watched category that has waited longest past its time, and when it is due.
local function GetNextCategory()
	local nextCategory, nextDueMs
	if not Watches.IsChatOn() and not Watches.IsScreenOn() then
		return nil
	end
	for _, category in ipairs(Search.CATEGORIES) do
		if Watches.IsWatched(category) and IsGroupFinderCategoryAvailable(category) then
			local lastMs = GetState(category).lastMs
			local dueMs = lastMs and lastMs + GetIntervalMs(category) or 0
			if not nextDueMs or dueMs < nextDueMs then
				nextCategory, nextDueMs = category, dueMs
			end
		end
	end
	return nextCategory, nextDueMs
end

-- True while the player would not want new groups.
local function IsPaused()
	if IsUnitGrouped("player") then
		if not Watches.IsGroupedOn() then
			return true
		elseif not IsUnitGroupLeader("player") then
			-- The leader's listing, or the application that led here, is not this player's to wait for.
			return false
		end
	end
	return HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING)
		or HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_APPLIED_TO_GROUP_LISTING)
end

-- ---------------------------------------------------------------------------
-- Telling the player
-- ---------------------------------------------------------------------------

local function PrintLine(text, link)
	local line = KelaPadUI.Const.ChatLine(text)
	if link then
		line = line .. " " .. link
	end
	-- A local system message in your own chat window; never sent to anyone.
	CHAT_ROUTER:AddSystemMessage(line)
end

-- string.format, not zo_strformat: titles are typed by players and can hold any character.
local function DescribeGroup(group)
	local text = string.format("%s (%s)", group.title, group.activity)
	if group.needs ~= "" then
		text = text .. " - " .. string.format(GetString(KELA_GROUP_FINDER_NEEDS), group.needs)
	end
	return text
end

local function Announce(groups)
	if Watches.IsChatOn() then
		for index = 1, zo_min(#groups, MAX_CHAT_LINES) do
			local group = groups[index]
			PrintLine(string.format(GetString(KELA_GROUP_FINDER_FOUND_CHAT), group.leader, DescribeGroup(group)), Join.CreateLink(group))
		end
		if #groups > MAX_CHAT_LINES then
			PrintLine(string.format(GetString(KELA_GROUP_FINDER_FOUND_MORE), #groups - MAX_CHAT_LINES))
		end
	end
	if Watches.IsScreenOn() then
		local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, SOUNDS.GROUP_FINDER_APPLICATION_NOTIFICATION)
		params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_SYSTEM_BROADCAST)
		local title = #groups == 1 and GetString(KELA_GROUP_FINDER_FOUND_ONE)
			or string.format(GetString(KELA_GROUP_FINDER_FOUND_MANY), #groups)
		params:SetText(title, DescribeGroup(groups[1]))
		params:SetIconData(ANNOUNCE_ICON)
		params:MarkSuppressIconFrame()
		CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
	end
end

-- Groups found in combat wait for its end.
local function AnnounceWaiting()
	if #waiting == 0 or IsUnitInCombat("player") then
		return
	end
	local groups = waiting
	waiting = {}
	Announce(groups)
end

-- ---------------------------------------------------------------------------
-- Searching
-- ---------------------------------------------------------------------------

local function CleanText(text)
	return EscapeMarkup(text, ALLOW_MARKUP_TYPE_NONE)
end

-- The open places by role, as "1 <tank icon> 2 <damage icon>"; empty when the group is full. Places
-- the leader kept for no role in particular come last, with the game's icon for any role.
local function DescribeNeeds(index)
	local parts = {}
	local anyRole = GetGroupFinderSearchListingNumRolesByIndex(index)
	for _, role in ipairs(ROLES) do
		local desired, attained = GetGroupFinderSearchListingRoleStatusCount(index, role)
		if desired > attained then
			parts[#parts + 1] = string.format("%d %s", desired - attained, zo_iconFormat(ZO_GetGamepadRoleIcon(role), ROLE_ICON_SIZE, ROLE_ICON_SIZE))
		end
		-- A member beyond the places kept for a role fills one of the others.
		anyRole = anyRole - zo_max(desired, attained)
	end
	if anyRole > 0 then
		parts[#parts + 1] = string.format("%d %s", anyRole, zo_iconFormat(ANY_ROLE_ICON, ROLE_ICON_SIZE, ROLE_ICON_SIZE))
	end
	return table.concat(parts, "  ")
end

local function ReadGroup(index)
	local category = GetGroupFinderSearchListingCategoryByIndex(index)
	local leader = GetGroupFinderSearchListingLeaderDisplayNameByIndex(index)
	local title = GetGroupFinderSearchListingTitleByIndex(index)
	local primary, secondary = GetGroupFinderSearchListingOptionsSelectionTextByIndex(index)
	local parts = { GetString("SI_GROUPFINDERCATEGORY", category) }
	if primary and primary ~= "" then
		parts[#parts + 1] = primary
	end
	if secondary and secondary ~= "" then
		parts[#parts + 1] = secondary
	end
	return
	{
		-- A group has no id; one leader has one listing at a time.
		key = string.format("%s|%s|%s", category, leader, title),
		category = category,
		title = CleanText(title),
		activity = table.concat(parts, ", "),
		leader = leader,
		needs = DescribeNeeds(index),
		autoAccept = DoesGroupFinderSearchListingAutoAcceptRequests(index),
		filters = last.filters,
	}
end

local function CollectNewGroups()
	local now = GetGameTimeMilliseconds()
	for key, lastSeenMs in pairs(seen) do
		if now - lastSeenMs > FORGET_MS then
			seen[key] = nil
		end
	end
	for index = 1, GetGroupFinderSearchNumListings() do
		local group = ReadGroup(index)
		if not seen[group.key] then
			waiting[#waiting + 1] = group
		end
		seen[group.key] = now
	end
end

local Schedule

local function OnSearchDone(result)
	if result == GROUP_FINDER_ACTION_RESULT_SUCCESS then
		failures = 0
		-- The watch can have been switched off while the search was under way.
		if Watches.IsWatched(last.category) then
			CollectNewGroups()
			AnnounceWaiting()
		end
	else
		failures = failures + 1
		notBeforeMs = GetGameTimeMilliseconds() + zo_min(MAX_FAILURE_WAIT_MS, FIRST_FAILURE_WAIT_MS * 2 ^ (failures - 1))
	end
	Schedule(BUSY_RETRY_MS)
end

local function StartSearch(category)
	local state = GetState(category)
	local filters = Watches.GetFilters(category)
	if Watches.WatchesBothDifficulties(category) then
		local difficulty = state.difficulty
		filters.primary = function(index)
			return index == difficulty
		end
	end
	local started, reason = Search.Start(filters, OnSearchDone)
	if not started then
		return reason
	end
	last = { category = category, filters = filters }
	state.lastMs = GetGameTimeMilliseconds()
	state.difficulty = state.difficulty % NUM_DIFFICULTIES + 1
	state.changed = nil
	return nil
end

local function OnTimer()
	timerId = nil
	local category, dueMs = GetNextCategory()
	if not category then
		return
	end
	local waitMs = zo_max(dueMs, notBeforeMs) - GetGameTimeMilliseconds()
	if waitMs > 0 then
		Schedule(waitMs)
		return
	end
	if IsPaused() then
		Schedule(PAUSED_RETRY_MS)
		return
	end
	local reason = StartSearch(category)
	-- A started search sets the timer again when it is done.
	if reason == "cooldown" or reason == "searching" then
		Schedule(BUSY_RETRY_MS)
	elseif reason then
		Schedule(PAUSED_RETRY_MS)
	end
end

-- One timer at a time, and none when nothing is watched.
function Schedule(delayMs)
	if timerId then
		zo_removeCallLater(timerId)
		timerId = nil
	end
	if isLoaded and GetNextCategory() then
		timerId = zo_callLater(OnTimer, delayMs)
	end
end

-- Called when a choice on the Notifications screen changes. With a category, its groups count as
-- new again, so saving a watch announces what is listed now.
local function OnWatchesChanged(category)
	if category then
		local state = GetState(category)
		state.changed = true
		state.difficulty = 1
		local prefix = category .. "|"
		for key in pairs(seen) do
			if zo_strsub(key, 1, #prefix) == prefix then
				seen[key] = nil
			end
		end
		local kept = {}
		for _, group in ipairs(waiting) do
			if group.category ~= category then
				kept[#kept + 1] = group
			end
		end
		waiting = kept
	end
	Schedule(BUSY_RETRY_MS)
end

function Alerts.Setup()
	Watches.SetChangedCallback(OnWatchesChanged)
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, function()
		isLoaded = true
		Schedule(LOGIN_DELAY_MS)
	end)
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_DEACTIVATED, function()
		isLoaded = false
		Schedule(LOGIN_DELAY_MS)
	end)
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		if not inCombat then
			AnnounceWaiting()
		end
	end)
end
