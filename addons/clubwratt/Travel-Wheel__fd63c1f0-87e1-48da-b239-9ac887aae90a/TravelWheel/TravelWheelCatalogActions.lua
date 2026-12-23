-- TravelWheelCatalogActions.lua: Reads what the game offers to travel to:
-- wayshrines by zone, houses, House Tours favorites, campaigns, battleground
-- queues, and the players a free trip can be made to.

local TravelWheelCatalogActions = {}

local Utils = TravelWheel.CatalogUtils

-- The battleground finder lists its queues under one of these by level.
local function BattlegroundActivityTypes()
    return {
        LFG_ACTIVITY_BATTLE_GROUND_CHAMPION,
        LFG_ACTIVITY_BATTLE_GROUND_NON_CHAMPION,
        LFG_ACTIVITY_BATTLE_GROUND_LOW_LEVEL,
    }
end

---@type TravelWheelZone[]|nil
local zones = nil
---@type table<integer, TravelWheelNode[]>
local nodesByZone = {}

---Every discovered fast travel node except houses (houses are their own
---kind), grouped by zone. Built once and again after a discovery.
local function BuildNodes()
    zones = {}
    nodesByZone = {}
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, rawName, _, _, icon, _, poiType, _, collectibleLocked = GetFastTravelNodeInfo(nodeIndex)
        local name = Utils.CleanName(rawName)
        if known and not collectibleLocked and poiType ~= POI_TYPE_HOUSE and name ~= ""
            and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) then
            local zoneIndex = GetFastTravelNodePOIIndicies(nodeIndex)
            local zoneId = type(zoneIndex) == "number" and GetZoneId(zoneIndex) or 0
            if zoneId ~= 0 then
                if not nodesByZone[zoneId] then
                    nodesByZone[zoneId] = {}
                    zones[#zones + 1] = { zoneId = zoneId, name = Utils.CleanName(GetZoneNameById(zoneId)) }
                end
                local nodes = nodesByZone[zoneId]
                nodes[#nodes + 1] = { nodeIndex = nodeIndex, name = name, icon = icon, zoneId = zoneId }
            end
        end
    end
    Utils.SortByName(zones)
    for _, nodes in pairs(nodesByZone) do
        Utils.SortByName(nodes)
    end
end

---@return TravelWheelZone[] zones Zones with a discovered node, by name
function TravelWheelCatalogActions.Zones()
    if not zones then
        BuildNodes()
    end
    return zones
end

---@param zoneId integer
---@return TravelWheelNode[] nodes Discovered nodes of the zone, by name
function TravelWheelCatalogActions.Nodes(zoneId)
    if not zones then
        BuildNodes()
    end
    return nodesByZone[zoneId] or {}
end

---@return integer zoneId The zone the map shows for where the player stands
function TravelWheelCatalogActions.PlayerZoneId()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    return Utils.OverlandZoneId(zoneId, GetParentZoneId(zoneId))
end

---@param zoneId integer
---@return string
function TravelWheelCatalogActions.ZoneName(zoneId)
    return Utils.CleanName(GetZoneNameById(zoneId))
end

-- ---------------------------------------------------------------- free trips

-- The alliance war zones: entered by their campaign's queue, not by a trip to a player.
local ALLIANCE_WAR_ZONES = { [181] = true, [584] = true, [643] = true }

---@type TravelWheelZone[]|nil
local freeZones = nil
---@type table<integer, boolean>
local isFreeZone = {}

---The zones a trip to a player can be made into: every one with a fast
---travel node, discovered or not, that the game lets this account jump into.
---@return TravelWheelZone[] zones By name
function TravelWheelCatalogActions.FreeZones()
    if freeZones then
        return freeZones
    end
    freeZones, isFreeZone = {}, {}
    local seen = {}
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local zoneIndex = GetFastTravelNodePOIIndicies(nodeIndex)
        local nodeZoneId = type(zoneIndex) == "number" and GetZoneId(zoneIndex) or 0
        local zoneId = Utils.OverlandZoneId(nodeZoneId, GetParentZoneId(nodeZoneId))
        if zoneId ~= 0 and not seen[zoneId] then
            seen[zoneId] = true
            local name = TravelWheelCatalogActions.ZoneName(zoneId)
            if name ~= "" and not ALLIANCE_WAR_ZONES[zoneId] and CanJumpToPlayerInZone(zoneId) then
                isFreeZone[zoneId] = true
                freeZones[#freeZones + 1] = { zoneId = zoneId, name = name }
            end
        end
    end
    return Utils.SortByName(freeZones)
end

---@param zoneId integer
---@return boolean
function TravelWheelCatalogActions.IsFreeZone(zoneId)
    TravelWheelCatalogActions.FreeZones()
    return isFreeZone[zoneId] == true
end

---The players the player knows who stand in a zone, each once: the group
---first, then friends, then guildmates. Read from the game at the press, and
---only as far as it takes to find enough.
---@param inZone fun(zoneId: integer): boolean
---@param limit integer
---@return TravelWheelRide[] rides
function TravelWheelCatalogActions.Rides(inZone, limit)
    local rides = {}
    local seen = { [GetDisplayName()] = true }
    ---@param name string
    ---@param source "group"|"friend"|"guild"
    ---@param zoneId integer|nil
    ---@return boolean enough
    local function Take(name, source, zoneId)
        if zoneId and zoneId ~= 0 and name ~= "" and not seen[name] and inZone(zoneId) then
            seen[name] = true
            rides[#rides + 1] = { name = name, source = source, zoneId = zoneId }
        end
        return #rides >= limit
    end

    for index = 1, GetGroupSize() do
        local unitTag = GetGroupUnitTagByIndex(index)
        if unitTag and IsUnitOnline(unitTag) and CanJumpToGroupMember(unitTag) then
            local zoneIndex = GetUnitZoneIndex(unitTag)
            if Take(GetUnitDisplayName(unitTag), "group", zoneIndex and GetZoneId(zoneIndex)) then
                return rides
            end
        end
    end
    for index = 1, GetNumFriends() do
        local name, _, status = GetFriendInfo(index)
        if status ~= PLAYER_STATUS_OFFLINE then
            local _, _, _, _, _, _, _, zoneId = GetFriendCharacterInfo(index)
            if Take(name, "friend", zoneId) then
                return rides
            end
        end
    end
    for guildIndex = 1, GetNumGuilds() do
        local guildId = GetGuildId(guildIndex)
        for index = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, index)
            if status ~= PLAYER_STATUS_OFFLINE then
                local _, _, _, _, _, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, index)
                if Take(name, "guild", zoneId) then
                    return rides
                end
            end
        end
    end
    return rides
end

---@param index integer
---@return TravelWheelFriend
local function ReadFriend(index)
    local displayName, _, status = GetFriendInfo(index)
    local _, _, _, _, _, _, _, zoneId = GetFriendCharacterInfo(index)
    return {
        displayName = displayName,
        name = ZO_FormatUserFacingDisplayName(displayName),
        online = status ~= PLAYER_STATUS_OFFLINE,
        zoneId = zoneId or 0,
    }
end

---@return TravelWheelFriend[] friends The friends list, by name
function TravelWheelCatalogActions.Friends()
    local friends = {}
    for index = 1, GetNumFriends() do
        friends[index] = ReadFriend(index)
    end
    return Utils.SortByName(friends)
end

---@param displayName string
---@return TravelWheelFriend|nil
function TravelWheelCatalogActions.Friend(displayName)
    for index = 1, GetNumFriends() do
        if GetFriendInfo(index) == displayName then
            return ReadFriend(index)
        end
    end
    return nil
end

---Point the game's map at where the quest goes on: a condition still open,
---the step's ending, a condition met, else the quest's zone. The order the
---game's own Show On Map takes (ZO_WorldMap_ShowQuestOnMap).
---@param questIndex integer
---@return boolean pointed
local function SetMapToQuest(questIndex)
    for _, met in ipairs({ false, true }) do
        for stepIndex = QUEST_MAIN_STEP_INDEX, GetJournalQuestNumSteps(questIndex) do
            for conditionIndex = 1, GetJournalQuestNumConditions(questIndex, stepIndex) do
                local _, _, _, isComplete = GetJournalQuestConditionValues(questIndex, stepIndex, conditionIndex)
                if isComplete == met
                    and SetMapToQuestCondition(questIndex, stepIndex, conditionIndex) ~= SET_MAP_RESULT_FAILED then
                    return true
                end
            end
            if not met and IsJournalQuestStepEnding(questIndex, stepIndex)
                and SetMapToQuestStepEnding(questIndex, stepIndex) ~= SET_MAP_RESULT_FAILED then
                return true
            end
        end
    end
    return SetMapToQuestZone(questIndex) ~= SET_MAP_RESULT_FAILED
end

---The zone the focused quest goes on in. Only the game's map knows it, so
---the map is pointed at the quest, read, and put back as it was within the
---call.
---@return integer|nil zoneId
---@return string|nil reason
function TravelWheelCatalogActions.FocusedQuestZoneId()
    local questIndex = QUEST_JOURNAL_MANAGER:GetFocusedQuestIndex()
    if not questIndex or not IsValidQuestIndex(questIndex) then
        return nil, "no quest is focused"
    end
    local mapBefore = GetCurrentMapId()
    local zoneIndex = SetMapToQuest(questIndex) and GetCurrentMapZoneIndex() or nil
    SetMapToPlayerLocation()
    if GetCurrentMapId() ~= mapBefore then
        SetMapToMapId(mapBefore)
    end
    local zoneId = zoneIndex and GetZoneId(zoneIndex) or 0
    if zoneId == 0 then
        return nil, "the game does not say which zone the focused quest is in"
    end
    return Utils.OverlandZoneId(zoneId, GetParentZoneId(zoneId)), nil
end

---@param zoneId integer
---@return TravelWheelHouse|nil house A house the player owns in the zone
function TravelWheelCatalogActions.OwnHouseInZone(zoneId)
    for _, house in ipairs(TravelWheelCatalogActions.Houses()) do
        if GetHouseFoundInZoneId(house.houseId) == zoneId then
            return house
        end
    end
    return nil
end

-- ---------------------------------------------------------------- houses

---@return TravelWheelHouse[] houses The houses the player owns, by name
function TravelWheelCatalogActions.Houses()
    local houses = {}
    for index = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE) do
        local collectibleId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, index)
        local name = Utils.CleanName(GetCollectibleName(collectibleId))
        local houseId = GetCollectibleReferenceId(collectibleId)
        if name ~= "" and houseId ~= 0 and IsCollectibleUnlocked(collectibleId) then
            houses[#houses + 1] = {
                houseId = houseId,
                name = name,
                icon = GetCollectibleIcon(collectibleId),
            }
        end
    end
    return Utils.SortByName(houses)
end

-- ---------------------------------------------------------------- House Tours favorites
--
-- The favorites arrive from the server when a search is run. The game's
-- search manager runs it (filters, cooldown), and holds a state per list;
-- the listings themselves are read from the game, which keeps the last
-- answer whatever state the manager is left in.

---@type fun()[] Called when House Tours has answered or begun a favorites search
local favoriteListeners = {}

---@return "unavailable"|"asking"|"ready" status Whether the favorites can be read now
function TravelWheelCatalogActions.FavoritesStatus()
    if GetHouseToursStatus() ~= HOUSE_TOURS_STATUS_READY then
        return "unavailable"
    end
    local state = HOUSE_TOURS_SEARCH_MANAGER:GetSearchState(HOUSE_TOURS_LISTING_TYPE_FAVORITE)
    if state == ZO_HOUSE_TOURS_SEARCH_STATES.QUEUED or state == ZO_HOUSE_TOURS_SEARCH_STATES.WAITING then
        return "asking"
    end
    return "ready"
end

---@return TravelWheelHouse[] houses Other players' houses favorited in House Tours, by name; empty until the list has arrived
function TravelWheelCatalogActions.FavoriteHouses()
    local houses = {}
    for index = 1, GetNumHouseToursSearchListings(HOUSE_TOURS_LISTING_TYPE_FAVORITE) do
        local listing = ZO_HouseToursListingSearchData:New(HOUSE_TOURS_LISTING_TYPE_FAVORITE, index)
        local houseId = listing:GetHouseId()
        local owner = listing:GetOwnerDisplayName()
        local name = Utils.CleanName(listing:GetHouseName())
        if houseId ~= 0 and owner ~= "" and name ~= "" then
            local ownerName = ZO_FormatUserFacingDisplayName(owner)
            local tags = listing:GetTags()
            houses[#houses + 1] = {
                houseId = houseId,
                name = string.format("%s (%s)", name, ownerName),
                icon = listing:GetCollectibleIcon() or "",
                owner = owner,
                ownerName = ownerName,
                nickname = listing:GetNickname() or "",
                tags = #tags > 0 and listing:GetFormattedTagsText() or "",
                furnitureCount = listing:GetFurnitureCount(),
            }
        end
    end
    return Utils.SortByName(houses)
end

---Ask the server for the player's House Tours favorites, through the game's
---search manager. Nothing is sent while House Tours is not up (its status
---event asks again) or while a search waits out the cooldown (the manager
---sends that one itself).
---@param reason string Why it was asked; names the call site, nothing reads it
---@param evenWhileWaiting boolean|nil Ask although an earlier search has not been answered: the player is looking at an empty list, and that answer may never come
function TravelWheelCatalogActions.RequestFavoriteHouses(reason, evenWhileWaiting)
    local state = HOUSE_TOURS_SEARCH_MANAGER:GetSearchState(HOUSE_TOURS_LISTING_TYPE_FAVORITE)
    local send = GetHouseToursStatus() == HOUSE_TOURS_STATUS_READY
        and state ~= ZO_HOUSE_TOURS_SEARCH_STATES.QUEUED
        and (state ~= ZO_HOUSE_TOURS_SEARCH_STATES.WAITING or evenWhileWaiting == true)
    if send then
        HOUSE_TOURS_SEARCH_MANAGER:ExecuteSearch(HOUSE_TOURS_LISTING_TYPE_FAVORITE)
    end
end

---@param listener fun() Called when House Tours has answered or begun a favorites search: the list may have changed
function TravelWheelCatalogActions.OnFavorites(listener)
    favoriteListeners[#favoriteListeners + 1] = listener
end

---@return TravelWheelCampaign[] campaigns The campaigns the game lists, in its order
function TravelWheelCatalogActions.Campaigns()
    local campaigns = {}
    for _, data in ipairs(CAMPAIGN_BROWSER_MANAGER:GetCampaignDataList()) do
        campaigns[#campaigns + 1] = {
            campaignId = data.id,
            name = data.name,
            imperialCity = data.isImperialCityCampaign == true,
        }
    end
    return campaigns
end

---The battleground queues the Activity Finder lists for this character, in
---the finder's order: its sets (a set is a queue, such as a solo or a group
---one; a single arena is not offered), the ones the game has switched on
---(`IsActive`), at this character's level. The lock on each is the game's
---own, kept current by the finder: a solo queue in a group, a cooldown.
---@return TravelWheelQueue[] queues
function TravelWheelCatalogActions.Battlegrounds()
    local queues = {}
    for _, activityType in ipairs(BattlegroundActivityTypes()) do
        for _, location in ipairs(ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activityType) or {}) do
            if location:IsSetEntryType() and location:IsActive() and location:DoesPlayerMeetLevelRequirements() then
                queues[#queues + 1] = {
                    setId = location:GetId(),
                    name = Utils.CleanName(location:GetRawName()),
                    gameTypes = location:GetSetTypesListText() or "",
                    locked = location:IsLocked() == true,
                    lockReason = tostring(location:GetLockReasonText() or ""),
                }
            end
        end
    end
    return queues
end

function TravelWheelCatalogActions.Initialize()
    local name = TravelWheel.name .. "_Catalog"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_FAST_TRAVEL_NETWORK_UPDATED, function()
        zones = nil
        freeZones = nil
    end)
    -- What the game lets the account jump into is asked again in every place.
    EVENT_MANAGER:RegisterForEvent(name .. "_FreeZones", EVENT_PLAYER_ACTIVATED, function()
        freeZones = nil
    end)
    -- The campaign list arrives from the server on request; ask once per
    -- session (a queue press asks again when the list is still empty).
    -- So does the list of House Tours favorites, and again when it changes.
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_ACTIVATED)
        QueryCampaignSelectionData()
        TravelWheelCatalogActions.RequestFavoriteHouses("entered the world")
    end)
    HOUSE_TOURS_SEARCH_MANAGER:RegisterCallback("OnFavoritesChanged", function()
        TravelWheelCatalogActions.RequestFavoriteHouses("favorites changed")
    end)
    -- House Tours came up after the world loaded: nothing was sent before.
    EVENT_MANAGER:RegisterForEvent(name, EVENT_HOUSE_TOURS_STATUS_UPDATED, function()
        if #TravelWheelCatalogActions.FavoriteHouses() == 0 then
            TravelWheelCatalogActions.RequestFavoriteHouses("house tours status")
        end
    end)
    HOUSE_TOURS_SEARCH_MANAGER:RegisterCallback("OnSearchStateChanged", function(_, listingType)
        if listingType == HOUSE_TOURS_LISTING_TYPE_FAVORITE then
            for _, listener in ipairs(favoriteListeners) do
                listener()
            end
        end
    end)
end

TravelWheel.CatalogActions = TravelWheelCatalogActions
