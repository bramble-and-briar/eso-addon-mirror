-- Fury's Quality of Life - Group finder window fit to QoL and Fury's theme: a tiny window on the HUD
-- that lists the game's group finder listings as they post. This file searches, follows the game's
-- events and holds the switches and keys; GroupFinderListings, Rows, Window and Tools do the rest.

local QOL = FurysQualityOfLife
local GF = QOL.GF
local S = QOL.SV
local HasDifficulty, CategoryName = GF.HasDifficulty, GF.CategoryName

local NAME = GF.NAME
local SEARCH_EVERY_MS = 30000    -- a fresh search this often while the window is up (live updates come between)
local JOIN_WINDOW_S = 900        -- a group joined this long after applying counts as "joined from the group finder"

local active = false         -- events, callbacks and the search timer are in place
local paused = false         -- the game's own Group Finder is open: hands off the search
local seen = {}              -- listing key -> true, per category, for the watch list
local seenReady = false      -- the first search of a category fills `seen` without alerts

-- Watch list
local function Watch(d)
    if not S().gfWatch then return end
    local wanted = (d.place ~= "" and S().gfWatchList[d.place]) or (S().gfWatchBoss and d.lastBoss)
    if wanted and not d.joined and not d.applied then GF.ShowToast(d) end
end

-- Searching

-- When the window may show: the switch, not hidden by key, not hosting a listing, not in a
-- battleground, level 10 or more, and (if picked) not inside a dungeon or trial.
local function Allowed()
    if not S().gf or not S().gfShown then return false end
    if HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING) then
        return false
    end
    if GetCurrentBattlegroundId() ~= 0 then return false end
    if GetUnitLevel("player") < 10 then return false end
    if S().gfHideInstance and (IsUnitInDungeon("player") or IsPlayerInRaid()) then return false end
    return true
end

local function GameFinderOpen()
    return GROUP_FINDER_KEYBOARD_FRAGMENT:IsShowing()
end

-- The board searches at login and every 30 seconds. When the server answers one slowly, the game puts
-- "This is an unusually long search." in its corner alerts, though you never opened its Group Finder.
local gameLongSearch
local function QuietLongSearch(on)
    local handlers = ZO_AlertText_GetHandlers()
    if on and not gameLongSearch then
        gameLongSearch = handlers[EVENT_GROUP_FINDER_LONG_SEARCH_WARNING]
        if gameLongSearch then
            handlers[EVENT_GROUP_FINDER_LONG_SEARCH_WARNING] = function(...)
                if GameFinderOpen() then return gameLongSearch(...) end
            end
        end
    elseif not on and gameLongSearch then
        handlers[EVENT_GROUP_FINDER_LONG_SEARCH_WARNING] = gameLongSearch
        gameLongSearch = nil
    end
end

local function ApplyFilter()
    SetGroupFinderFilterCategory(S().gfCategory, false)
    if HasDifficulty(S().gfCategory) and GetGroupFinderFilterNumPrimaryOptions() >= DUNGEON_DIFFICULTY_VETERAN then
        SetGroupFinderFilterPrimaryOptionByIndex(S().gfVet and DUNGEON_DIFFICULTY_VETERAN or DUNGEON_DIFFICULTY_NORMAL, true)
    end
    SetGroupFinderFilterEnforceRoles(not S().gfAllRoles)
end

function GF.Search()
    if paused or GameFinderOpen() or GF.Asking() then return end
    ApplyFilter()
    RequestSetGroupFinderExpectingUpdates(true)
    GROUP_FINDER_SEARCH_MANAGER:ExecuteSearch()
end

-- The listings to show; one not seen before goes past the watch list.
local function ReadAll()
    local list = {}
    for i = 1, GetGroupFinderSearchNumListings() do
        local d = GF.ReadListing(i)
        if d.category == S().gfCategory and GF.Shows(d) then
            list[#list + 1] = d
            local fresh = not seen[d.key]
            if fresh then seen[d.key] = true end
            if fresh and seenReady then Watch(d) end
        end
    end
    seenReady = true
    return list
end

function GF.Refresh()
    if not GF.win then return end
    -- While a search runs, or when the results are of a search the game's own Group Finder made for
    -- another category, the rows stay as they are.
    if GetGroupFinderFilterCategory() ~= S().gfCategory or not GROUP_FINDER_SEARCH_MANAGER:IsSearchStateReady() then
        GF.Draw()
        return
    end
    GF.DropOldQuestion()
    local list = ReadAll()
    -- Your group, then your application, then the rest in the game's order.
    table.sort(list, function(a, b)
        if a.joined ~= b.joined then return a.joined end
        if a.applied ~= b.applied then return a.applied end
        return a.index < b.index
    end)
    GF.rows = list
    GF.Draw()
end

-- The game's events
-- The game can send several result updates in a row: they are drawn once, a quarter second later.
local function OnResults()
    if paused then return end
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Results", 250, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Results")
        if not paused then GF.Refresh() end
    end)
end

local function OnGameFinder(_, newState)
    if newState == SCENE_FRAGMENT_SHOWING then
        paused = true
    elseif newState == SCENE_FRAGMENT_HIDDEN then
        paused = false
        if active then GF.Search() end
    end
end

local function OnApplyResult(_, result)
    if result == GROUP_FINDER_ACTION_RESULT_SUCCESS then GF.lastApply = GetFrameTimeSeconds() end
    if active then GF.Refresh() end
end

local function OnJoined(_, _, _, isLocalPlayer)
    if isLocalPlayer and S().gfGearCheck and GF.lastApply > 0 and GetFrameTimeSeconds() - GF.lastApply < JOIN_WINDOW_S then
        GF.lastApply = 0
        QOL.GearCheckOnJoin()
    end
    if active then GF.Refresh() end
end

local function Listen(on)
    local events = {
        [EVENT_GROUP_FINDER_APPLY_TO_GROUP_LISTING_RESULT] = OnApplyResult,
        [EVENT_GROUP_FINDER_REMOVE_GROUP_LISTING_APPLICATION] = function() GF.Refresh() end,
        [EVENT_GROUP_MEMBER_LEFT] = function() GF.Refresh() end,
    }
    for event, fn in pairs(events) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. event, event)
        if on then EVENT_MANAGER:RegisterForEvent(NAME .. event, event, fn) end
    end
    if on then
        GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnGroupFinderSearchResultsReady", OnResults)
        GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnGroupFinderSearchResultsUpdated", OnResults)
        GROUP_FINDER_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnGameFinder)
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Search", SEARCH_EVERY_MS, GF.Search)
        QuietLongSearch(true)
    else
        GROUP_FINDER_SEARCH_MANAGER:UnregisterCallback("OnGroupFinderSearchResultsReady", OnResults)
        GROUP_FINDER_SEARCH_MANAGER:UnregisterCallback("OnGroupFinderSearchResultsUpdated", OnResults)
        GROUP_FINDER_KEYBOARD_FRAGMENT:UnregisterCallback("StateChange", OnGameFinder)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Search")
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Results")
        QuietLongSearch(false)
        GF.SetBlink(false)
        if not GameFinderOpen() then RequestSetGroupFinderExpectingUpdates(false) end
    end
end

-- Shows or hides the window and starts or stops the searching to match.
local function Update()
    local allowed = Allowed()
    if allowed then GF.MakeWindow() end
    GF.SetWindowShown(allowed)
    if allowed == active then return end
    active = allowed
    Listen(allowed)
    if not allowed then return end
    paused = GameFinderOpen()
    GF.Search()
    GF.Refresh()
end

-- Command Center tile: groups in the window for a watched place that still need your role.
function QOL.GroupFinderWatchedOpen()
    local sv = QOL.SV()
    if not sv or not sv.gf or not active then return 0, {} end
    local mine = GetSelectedLFGRole()
    local lines = {}
    for _, d in ipairs(GF.rows) do
        local r = d.roles[mine]
        if d.place ~= "" and sv.gfWatchList[d.place] and r and r.have < r.want and not d.joined then
            local line = d.title
            if d.short ~= "" then line = string.format("[%s] %s", d.short, d.title) end
            lines[#lines + 1] = line
        end
    end
    return #lines, lines
end

-- Events that change whether the window may show. Registered while the switch is on.
local watching = false
local function WatchState(on)
    if on == watching then return end
    watching = on
    GF.ToolsWatch(on)
    local function Again() Update() end
    local events = {
        EVENT_PLAYER_ACTIVATED, EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT,
        EVENT_GROUP_FINDER_REMOVE_GROUP_LISTING_RESULT, EVENT_GROUP_FINDER_STATUS_UPDATED,
    }
    for _, event in ipairs(events) do
        EVENT_MANAGER:UnregisterForEvent(NAME .. "State" .. event, event)
        if on then EVENT_MANAGER:RegisterForEvent(NAME .. "State" .. event, event, Again) end
    end
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Joined", EVENT_GROUP_MEMBER_JOINED)
    if on then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE, Again)
        EVENT_MANAGER:AddFilterForEvent(NAME .. "Level", EVENT_LEVEL_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:RegisterForEvent(NAME .. "Joined", EVENT_GROUP_MEMBER_JOINED, OnJoined)
    end
end

-- Switches, buttons and keys
-- Switches, buttons and keys
function QOL.RefreshGroupFinder()
    if not S().gf and not watching and not GF.win then return end   -- never turned on: nothing made
    WatchState(S().gf)
    Update()
    if active then
        if GF.win then GF.Place() end
        GF.Refresh()
    end
end

-- A filter switch changed: the next search uses it; the shown rows follow at once.
function QOL.GroupFinderResearch()
    if active then
        GF.Search()
        GF.Refresh()
    end
end

-- Another category or difficulty: the old rows go, and nothing counts as seen.
local function StartOver()
    GF.rows = {}
    if GF.win then GF.Draw() end
    if active then GF.Search() end
end

function QOL.GroupFinderCategory(category)
    if S().gfCategory ~= category then
        S().gfCategory = category
        seen, seenReady = {}, false
    end
    StartOver()
end

-- Key: next category in the drop-down's order.
function QOL.GroupFinderNextCategory()
    if not S().gf then return end
    local list = GF.Categories()
    if #list == 0 then return end
    local nextOne = list[1]
    for i, category in ipairs(list) do
        if category == S().gfCategory then nextOne = list[i % #list + 1] end
    end
    QOL.GroupFinderCategory(nextOne)
end

-- Key and the toggle icon: Normal or Veteran.
function QOL.GroupFinderDifficulty()
    if not S().gf or not HasDifficulty(S().gfCategory) then return end
    S().gfVet = not S().gfVet
    PlaySound(S().gfVet and SOUNDS.DUNGEON_DIFFICULTY_VETERAN or SOUNDS.DUNGEON_DIFFICULTY_NORMAL)
    seen, seenReady = {}, false
    StartOver()
end

-- Key and /fgroupfinder: show or hide the window (turns the feature on if it was off). Turning it on
-- this way says so in chat, with where to turn it off.
function QOL.ToggleGroupFinder()
    if not S().gf then
        S().gf = true
        S().gfShown = true
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_GF_TURNED_ON_BY_KEY))
    else
        S().gfShown = not S().gfShown
    end
    QOL.RefreshGroupFinder()
end

function QOL.ResetGroupFinderSpot()
    S().gfSpot = nil
    if GF.win then GF.Place() end
end

-- For the settings
-- For the settings: the lists kept by right-click (watched places, hidden places, blacklist).
function QOL.GroupFinderListChoices(field)
    local names = {}
    for name in pairs(S()[field]) do names[#names + 1] = name end
    table.sort(names)
    return names
end

function QOL.GroupFinderCategoryChoices()
    local list = {}
    for category = GROUP_FINDER_CATEGORY_ITERATION_BEGIN, GROUP_FINDER_CATEGORY_ITERATION_END do
        list[#list + 1] = { id = category, name = CategoryName(category) }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function QOL.GroupFinderWords() return GF.WordList() end
function QOL.SetGroupFinderWords(text)
    S().gfWordList = text
    if active then GF.Refresh() end
end
function QOL.GroupFinderWhisper() return GF.WhisperTemplate() end
function QOL.SetGroupFinderWhisper(text) S().gfWhisperText = text end

function QOL.InitGroupFinder()
    local sv = QOL.SV()
    sv.gfSkipCat = sv.gfSkipCat or {}
    sv.gfWatchList = sv.gfWatchList or {}
    sv.gfHidden = sv.gfHidden or {}
    sv.gfBlacklist = sv.gfBlacklist or {}
    sv.gfSaved = sv.gfSaved or {}
    sv.gfColors = sv.gfColors or {}
    sv.gfCategory = sv.gfCategory or GROUP_FINDER_CATEGORY_TRIAL
    QOL.Theme.Slash(QOL.ToggleGroupFinder, "/fgroupfinder")
    if sv.gf then QOL.RefreshGroupFinder() end
end
