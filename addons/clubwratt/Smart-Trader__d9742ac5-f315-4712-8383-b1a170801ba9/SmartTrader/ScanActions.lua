-- ScanActions.lua: Imperative actions for guild scanning
-- These functions have side effects (mutate scanState, call APIs)
--
-- A scan is one ScanState table, made by StartFullScan and held at SmartTrader.state.scanState until the
-- next scan replaces it. It runs while `active`; EndScan is the one place it stops, whatever stopped it.
-- Its timers carry their own scan and do nothing once it has ended. The game has no call to take back a
-- search, so a search out when its scan ends is answered later: EndScan notes its id and OnSearchComplete
-- swallows that answer (it can predate a clearing, and must not put last week's places back).

local ScanActions = {}
local ipairs = ipairs -- LuaLS: mark standard iterator as defined

---End a scan, whatever ended it: its last search answered, /st stop, a clearing, or a search the game
---refused (MUTATES scan, state.stoppedSearchIds). A scan ends once; `"scan"` fires then.
---@param scan ScanState
local function EndScan(scan)
    if not scan.active then
        return
    end
    scan.active = false
    scan.searchQueue = {}
    if scan.currentSearchId then
        SmartTrader.state.stoppedSearchIds[scan.currentSearchId] = true -- its answer is still to come
        scan.currentSearchId = nil
        scan.currentSearchParams = nil
    end
    if SmartTrader.FireAPICallbacks then SmartTrader.FireAPICallbacks("scan") end -- SmartTrader.API: the scan has ended
end

---Execute a single search from the queue
---@param scan ScanState the scan the search belongs to
---@param searchParams SearchParams
local function ExecuteSearch(scan, searchParams)
    if not scan.active then
        return -- the scan ended while this waited
    end

    if GuildFinderIsSearchOnCooldown() then
        zo_callLater(function()
            ExecuteSearch(scan, searchParams)
        end, 1000)
        return
    end

    -- Set search filters
    SetGuildFinderFocusSearchFilter(searchParams.focus.value)
    SetGuildFinderHasTradersSearchFilter(true)
    SetGuildFinderChampionPointsFilterValues(0, 3600)

    -- Clear all size filters first
    local allSizes = {
        { value = GUILD_SIZE_ATTRIBUTE_VALUE_SMALL,    name = "Small" },
        { value = GUILD_SIZE_ATTRIBUTE_VALUE_MEDIUM,   name = "Medium" },
        { value = GUILD_SIZE_ATTRIBUTE_VALUE_LARGE,    name = "Large" },
        { value = GUILD_SIZE_ATTRIBUTE_VALUE_GIGANTIC, name = "Gigantic" },
    }

    for _, size in ipairs(allSizes) do
        SetGuildFinderSizeFilterValue(size.value, false)
    end

    -- Set only the sizes we want
    for _, size in ipairs(searchParams.sizes) do
        SetGuildFinderSizeFilterValue(size.value, true)
    end

    -- Handle alliance filters
    if searchParams.alliance then
        SetGuildFinderAllianceFilterValue(ALLIANCE_ALDMERI_DOMINION, false)
        SetGuildFinderAllianceFilterValue(ALLIANCE_DAGGERFALL_COVENANT, false)
        SetGuildFinderAllianceFilterValue(ALLIANCE_EBONHEART_PACT, false)
        SetGuildFinderAllianceFilterValue(searchParams.alliance.value, true)
    else
        SetGuildFinderAllianceFilterValue(ALLIANCE_ALDMERI_DOMINION, false)
        SetGuildFinderAllianceFilterValue(ALLIANCE_DAGGERFALL_COVENANT, false)
        SetGuildFinderAllianceFilterValue(ALLIANCE_EBONHEART_PACT, false)
    end

    -- Start the search
    local searchId = GuildFinderRequestSearch()

    if searchId then
        scan.currentSearchId = searchId
        scan.currentSearchParams = searchParams
    else
        EndScan(scan) -- the game refused the search
    end
end

---Process the next search in the queue (MUTATES scan)
---@param scan ScanState
local function ProcessNextSearch(scan)
    if #scan.searchQueue == 0 then
        EndScan(scan)
        return
    end

    local searchParams = table.remove(scan.searchQueue, 1)

    zo_callLater(function()
        ExecuteSearch(scan, searchParams)
    end, 3000)
end

---Handle search overflow by splitting the search (MUTATES scan)
---@param scanState ScanState
---@param searchParams SearchParams
local function HandleSearchOverflow(scanState, searchParams)
    local ScanUtils = SmartTrader.ScanUtils
    local splits, warning = ScanUtils.SplitSearchParams(searchParams)

    if warning then
        table.insert(scanState.overflowWarnings, warning)
    end

    -- Insert splits at the front of the queue
    for i = #splits, 1, -1 do
        table.insert(scanState.searchQueue, 1, splits[i])
    end

    scanState.totalSearches = scanState.totalSearches + #splits
end

---Start a full scan for all guilds with traders (MUTATES scanState)
function ScanActions.StartFullScan()
    local ScanUtils = SmartTrader.ScanUtils
    local scanState = SmartTrader.state.scanState

    if scanState.active then
        return
    end

    -- If cache is currently "expired" (or was cleared), set the next expiry so
    -- we don't re-trigger the auto-rescan on the next PLAYER_ACTIVATED (zone load).
    local savedVars = SmartTrader.state.savedVars
    local now = GetTimeStamp()
    if savedVars and ((not savedVars.nextFlipTime) or (now >= savedVars.nextFlipTime)) then
        -- SmartTrader.API: this moves a past cache time on without emptying last week's places. An
        -- entry 2.1.91 wrote has no time of its own and the API lets the cache's time speak for it,
        -- so it is given the time 0 here: older than any flip. Nothing else reads the field.
        -- the user, 2026-12-06: "We want to use the Smart Trader add-on to determine the actual locations"
        if savedVars.nextFlipTime and type(savedVars.guildDataById) == "table" then
            for _, data in pairs(savedVars.guildDataById) do
                if type(data) == "table" and data.traderName and type(data.locationTime) ~= "number" then
                    data.locationTime = 0
                end
            end
        end
        local GuildUtils = SmartTrader.GuildUtils
        local baseFlip = GuildUtils.GetNextTraderFlipTime(GetWorldName(), now)
        local grace = 15 * 60 + math.random(0, 15 * 60)
        savedVars.nextFlipTime = baseFlip + grace
    end

    -- A new scan: its own state
    ---@type ScanState
    local scan = {
        active = true,
        searchQueue = ScanUtils.BuildSearchQueue(),
        currentSearchId = nil,
        currentSearchParams = nil,
        searchesCompleted = 0,
        totalSearches = 0,
        overflowWarnings = {}
    }
    scan.totalSearches = #scan.searchQueue
    SmartTrader.state.scanState = scan

    ProcessNextSearch(scan)
end

---Cancel ongoing scan (MUTATES scanState): it ends at once
function ScanActions.CancelScan()
    EndScan(SmartTrader.state.scanState)
end

---Called when Guild Finder search completes (MUTATES scanState, guildCache)
---@param searchId number
function ScanActions.OnSearchComplete(searchId)
    local GuildActions = SmartTrader.GuildActions
    local numResults = GuildFinderGetNumSearchResults()
    local scanState = SmartTrader.state.scanState

    -- The answer to a search of a scan that has ended: swallowed (prevents late caching after clear)
    local stoppedSearchIds = SmartTrader.state.stoppedSearchIds
    if stoppedSearchIds[searchId] then
        stoppedSearchIds[searchId] = nil
        return
    end

    if numResults == 0 then
        if searchId == scanState.currentSearchId then
            scanState.currentSearchId = nil
            scanState.searchesCompleted = scanState.searchesCompleted + 1
            ProcessNextSearch(scanState)
        end
        return
    end

    local isOurSearch = (searchId == scanState.currentSearchId)
    local searchParams = scanState.currentSearchParams

    if isOurSearch then
        scanState.currentSearchId = nil
        scanState.searchesCompleted = scanState.searchesCompleted + 1

        if numResults >= 100 then
            HandleSearchOverflow(scanState, searchParams)
        end
    end

    -- Cache all results
    local cached = 0
    for i = 1, numResults do
        local guildId = GuildFinderGetSearchResultGuildId(i)
        if guildId and guildId ~= 0 then
            if GuildActions.CacheFromGuildFinder(guildId) then
                cached = cached + 1
            end
        end
    end

    if isOurSearch then
        ProcessNextSearch(scanState)
    else
        if cached > 0 then
            if SmartTrader.FireAPICallbacks then SmartTrader.FireAPICallbacks("scan") end -- SmartTrader.API: a search of the player's own
        end
    end
end

SmartTrader.ScanActions = ScanActions
