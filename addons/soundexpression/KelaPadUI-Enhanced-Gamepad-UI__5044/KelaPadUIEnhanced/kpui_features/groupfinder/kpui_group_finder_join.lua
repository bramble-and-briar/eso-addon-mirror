-- The Join link at the end of a Group Finder chat notification. The link works with the mouse in the
-- chat window, and from the gamepad chat screen, where a button for it shows on the selected line.
--
-- The link opens the game's own Find Group results with the watch's filters and selects the group
-- there. The player joins, or not, with the game's own button; nothing is sent from here.

local KelaPadUI = KelaPadUI

local Search = KelaPadUI.GroupFinderSearch

KelaPadUI.GroupFinderJoin = {}
local Join = KelaPadUI.GroupFinderJoin

local LINK_TYPE = "kpuigroup"
local LINK_PATTERN = "|H%d:" .. LINK_TYPE .. ":(.-)|h%[?(.-)%]?|h"

-- [link id] = { leader, filters }. The id holds the time, so a link from before a reload
-- (some chat add-ons bring old lines back) never opens another group.
local offers = {}
local numOffers = 0
-- The leader of the group to select once the results are in.
local targetLeader = nil
-- The player's own filters, put back when the results a link opened are closed.
local playerFilters = nil

local function ShowError(result)
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.GENERAL_ALERT_ERROR, GetString("SI_GROUPFINDERACTIONRESULT", result))
end

-- The link for one group, "[Join]" or "[Apply]" as the game's own button says.
function Join.CreateLink(group)
	numOffers = numOffers + 1
	local id = string.format("%d_%d", GetTimeStamp(), numOffers)
	offers[id] = { leader = group.leader, filters = group.filters }
	local text = GetString(group.autoAccept and SI_GROUP_FINDER_JOIN_KEYBIND or SI_GROUP_FINDER_APPLY_KEYBIND)
	return ZO_LinkHandler_CreateLink(text, nil, LINK_TYPE, id)
end

-- ---------------------------------------------------------------------------
-- The group in the game's results list
-- ---------------------------------------------------------------------------

-- Selects the group. The results can arrive before the list is on screen or after, so this is
-- called for both and does nothing until both are true.
local function SelectTarget()
	local resultsList = GROUP_FINDER_SEARCH_RESULTS_LIST_SCREEN_GAMEPAD.resultsList
	if not targetLeader or not resultsList:IsActivated()
		or GROUP_FINDER_SEARCH_MANAGER:GetSearchState() ~= ZO_GROUP_FINDER_SEARCH_STATES.COMPLETE then
		return
	end
	local leader = targetLeader
	targetLeader = nil
	-- The player is already doing something else on the screen.
	if ZO_Dialogs_IsShowingDialog() or resultsList.filterLeft:IsActive() or resultsList.filterRight:IsActive() then
		return
	end
	for _, entry in ipairs(ZO_ScrollList_GetDataList(resultsList.list)) do
		if entry.data:GetOwnerDisplayName() == leader then
			local NO_CALLBACK = nil
			local ANIMATE_INSTANTLY = true
			resultsList:ActivateFocusArea(resultsList.panelFocalArea)
			ZO_ScrollList_SelectDataAndScrollIntoView(resultsList.list, entry.data, NO_CALLBACK, ANIMATE_INSTANTLY)
			return
		end
	end
	-- A group the player applied to is shown above the list instead.
	local applied = resultsList.appliedToListingData
	if not (applied:IsUserTypeActive() and applied:GetOwnerDisplayName() == leader) then
		ShowError(GROUP_FINDER_ACTION_RESULT_FAILED_LISTING_NOT_AVAILABLE)
	end
end

local function OpenOffer(id)
	-- The results list is a gamepad screen.
	if not IsInGamepadPreferredMode() then
		return
	end
	local offer = offers[id]
	if not offer then
		ShowError(GROUP_FINDER_ACTION_RESULT_FAILED_LISTING_NOT_AVAILABLE)
		return
	end
	if ZO_GroupFinder_Shared.IsGroupFinderLocked() then
		ShowError(GROUP_FINDER_ACTION_RESULT_FAILED)
		return
	end
	playerFilters = playerFilters or Search.ReadFilters()
	targetLeader = offer.leader
	-- The same steps as choosing a category under Find Group. The game waits for its search
	-- cooldown by itself and shows that it is searching.
	Search.WriteFilters(offer.filters)
	GROUP_FINDER_SEARCH_MANAGER:ExecuteSearch()
	if GROUP_FINDER_GAMEPAD_LIST_SCENE:IsShowing() then
		GROUP_FINDER_SEARCH_RESULTS_LIST_SCREEN_GAMEPAD:RefreshCategory()
		GROUP_FINDER_SEARCH_RESULTS_LIST_SCREEN_GAMEPAD:RefreshFooter()
	else
		SCENE_MANAGER:Push(Search.RESULTS_SCENE)
	end
end

local function OnResultsSceneStateChanged(_, newState)
	if newState == SCENE_SHOWN then
		SelectTarget()
	elseif newState == SCENE_HIDDEN then
		targetLeader = nil
		-- Still on the stack while a screen opened from the list, such as a report, is up.
		if playerFilters and not SCENE_MANAGER:IsSceneOnStack(Search.RESULTS_SCENE) then
			Search.WriteFilters(playerFilters)
			playerFilters = nil
			-- Back leaves Find Group as the Group Finder's next page. That is right only when the
			-- Group Finder is behind the list.
			if not SCENE_MANAGER:IsSceneOnStack(GROUP_FINDER_SCENE_GAMEPAD:GetName()) then
				GROUP_FINDER_GAMEPAD:SetMode(ZO_GROUP_FINDER_MODES.OVERVIEW)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Using the link
-- ---------------------------------------------------------------------------

local function OnLinkClicked(_, button, _, _, linkType, id)
	if linkType ~= LINK_TYPE then
		return
	end
	if button == MOUSE_BUTTON_INDEX_LEFT then
		OpenOffer(id)
	end
	-- Handled, so the game does not look for a tooltip for it.
	return true
end

-- The gamepad chat screen offers no button for an add-on's link, so the selected line gets one.
local function SetupChatScreen()
	local selectedId, selectedText = nil, nil
	local isAdded = false
	local keybinds =
	{
		alignment = KEYBIND_STRIP_ALIGN_LEFT,
		{
			name = function()
				return selectedText or ""
			end,
			keybind = "UI_SHORTCUT_TERTIARY",
			callback = function()
				OpenOffer(selectedId)
			end,
		},
	}

	local function SetSelected(id, text)
		selectedId, selectedText = id, text
		if id and isAdded then
			KEYBIND_STRIP:UpdateKeybindButtonGroup(keybinds)
		elseif id then
			KEYBIND_STRIP:AddKeybindButtonGroup(keybinds)
			isAdded = true
		elseif isAdded then
			KEYBIND_STRIP:RemoveKeybindButtonGroup(keybinds)
			isAdded = false
		end
	end

	-- The game calls this when the selected line changes and when the list of lines gets the focus.
	SecurePostHook(ZO_ChatMenu_Gamepad, "RefreshTooltip", function(self, targetData)
		local data = targetData or self.list:GetTargetData()
		local id, text
		if data and type(data.text) == "string" and self.scene:GetState() == SCENE_SHOWN and self.chatEntryPanelFocalArea:IsFocused() then
			id, text = zo_strmatch(data.text, LINK_PATTERN)
		end
		SetSelected(id, text)
	end)
	SecurePostHook(ZO_ChatMenu_Gamepad, "OnChatEntryPanelDeactivated", function()
		SetSelected(nil, nil)
	end)
end

function Join.Setup()
	SetupChatScreen()
	GROUP_FINDER_GAMEPAD_LIST_SCENE:RegisterCallback("StateChange", OnResultsSceneStateChanged)
	-- Runs after the game's own callback, which fills the list.
	GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnGroupFinderSearchResultsReady", SelectTarget)
	LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, OnLinkClicked)
	LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, OnLinkClicked)
end
