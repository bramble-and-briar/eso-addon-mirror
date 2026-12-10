-- InstantAddOnBrowserOpeningSearchActions.lua: the add-on browser opens without its search for every add-on.
-- Interface: Install().
--
-- The game searches for every add-on each time the screen opens: ZO_ModBrowser_Gamepad:OnShowing rebuilds
-- the tab bar, the tab selected calls SetSearchType, and that calls ExecuteSearch. Between the scene's
-- "showing" and "shown" this file stands in for the Browse filter's PrepareFilters, which the game asks
-- before it sends a search, so the opening search is refused and never sent. The Installed tab's filter is
-- left alone, and once the screen is shown the Browse filter is the game's own again.
--
-- The game's engine calls for searching are not in the public API, so they may be closed to add-on code,
-- and such a call fails when an add-on's function is anywhere on the call stack. Nothing here wraps a
-- function that reaches the engine: a search that is sent runs with the game's code alone.
local OpeningSearchActions = {}

---Stands in for the Browse filter's PrepareFilters while the screen opens. The game sends a search only
---when PrepareFilters returns true (ZO_ModBrowser_Search_Manager:ExecuteSearchInternal).
local function RefuseSearch()
    return false
end

local function GetBrowseFilters()
    return MOD_BROWSER_SEARCH_MANAGER:GetSearchFilters(MOD_BROWSER_SEARCH_TYPE_BROWSE)
end

---Runs before the screen's own OnShowing: the scene tells its listeners before its fragments.
---Browse opens as it does on a fresh login, with an empty search box and an empty list.
local function PrepareOpening()
    local filters = GetBrowseFilters()
    filters:SetSearchText("")
    -- The search box shows the text of the tab's filter, and the game searches when the two differ.
    if MOD_BROWSER_GAMEPAD.searchType == MOD_BROWSER_SEARCH_TYPE_BROWSE then
        MOD_BROWSER_GAMEPAD.searchEdit:SetText("")
    end
    -- Rows of the search before the screen last closed would otherwise show until a search replaces them.
    ZO_ClearNumericallyIndexedTable(MOD_BROWSER_SEARCH_MANAGER:GetSearchResults())
    filters.PrepareFilters = RefuseSearch
end

---Back to the filter class's own PrepareFilters, so every later search is the game's alone.
local function ReleaseOpening()
    GetBrowseFilters().PrepareFilters = nil
end

local function OnSceneStateChange(_oldState, newState)
    if newState == SCENE_SHOWING then
        PrepareOpening()
    else
        ReleaseOpening()
    end
end

function OpeningSearchActions.Install()
    MOD_BROWSER_SCENE_GAMEPAD:RegisterCallback("StateChange", OnSceneStateChange)
end

InstantAddOnBrowser.OpeningSearchActions = OpeningSearchActions
