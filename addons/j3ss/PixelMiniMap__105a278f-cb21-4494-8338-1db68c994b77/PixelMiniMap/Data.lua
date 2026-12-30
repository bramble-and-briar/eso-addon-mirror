-- Pixel Mini Map : what is on the current map, and what is still to be found
local PMM = PixelMiniMap
local D = { pins = {}, metresX = nil, metresY = nil, counts = {}, serial = 0 }
PMM.Data = D

local dirty = true
local abs = math.abs

local function Dirty() dirty = true end

---------------------------------------------------------------- sorting places into kinds
local function KindOfPOI(zoneIndex, i, poiType, icon)
    local z = GetPOIZoneCompletionType(zoneIndex, i)
    if poiType == POI_TYPE_HOUSE then return "places", "town" end
    if z == ZONE_COMPLETION_TYPE_GROUP_BOSSES then return "bosses", "boss" end
    if z == ZONE_COMPLETION_TYPE_WORLD_EVENTS then return "events", "event" end
    if z == ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS or poiType == POI_TYPE_PUBLIC_DUNGEON or poiType == POI_TYPE_GROUP_DUNGEON then
        return "dungeons", "dungeon"
    end
    if z == ZONE_COMPLETION_TYPE_DELVES or z == ZONE_COMPLETION_TYPE_GROUP_DELVES then return "dungeons", "delve" end
    if z == ZONE_COMPLETION_TYPE_MUNDUS_STONES then return "places", "mundus" end
    if z == ZONE_COMPLETION_TYPE_SET_STATIONS then return "places", "anvil" end
    icon = icon and icon:lower() or ""
    if icon:find("groupboss", 1, true) then return "bosses", "boss" end
    if icon:find("portal", 1, true) then return "events", "event" end
    if icon:find("delve", 1, true) then return "dungeons", "delve" end
    if icon:find("dungeon", 1, true) or icon:find("raid", 1, true) or icon:find("instance", 1, true) then return "dungeons", "dungeon" end
    if icon:find("mundus", 1, true) then return "places", "mundus" end
    if icon:find("crafting", 1, true) then return "places", "anvil" end
    if icon:find("town", 1, true) or icon:find("city", 1, true) then return "places", "town" end
    return "places", "place"
end

-- setting that filters each kind on the map, and colour used while it is still to find
D.COLOR = { shards = "shard", books = "book", shrines = "shrine", dungeons = "dungeon", bosses = "boss", events = "event", places = "place" }
local WORD = { shards = "SKYSHARD", books = "LOREBOOK", shrines = "WAYSHRINE", bosses = "WORLD BOSS", events = "WORLD EVENT", places = "NEW PLACE" }
local ICONWORD = { delve = "DELVE", dungeon = "DUNGEON", mundus = "MUNDUS STONE", anvil = "CRAFTING SITE", town = "TOWN" }

local function Add(list, kind, key, x, y, icon, todo, name, hint, gameIcon)
    if not x or x <= 0 or y <= 0 or x >= 1 or y >= 1 then return end
    list[#list + 1] = {
        kind = kind, key = key, x = x, y = y, icon = icon, todo = todo, name = name, hint = hint, gameIcon = gameIcon,
        word = ICONWORD[icon] or WORD[kind],
    }
end

---------------------------------------------------------------- metres across this map
local function Measure()
    local function try(posFn, normFn)
        if not posFn or not normFn then return end
        local zone, x, y, z = posFn("player")
        if not zone or zone == 0 then return end
        local ax, ay = normFn(zone, x, y, z)
        local bx, by = normFn(zone, x + 20000, y, z + 20000)
        if not ax or not bx then return end
        local dx, dy = abs(bx - ax), abs(by - ay)
        if dx < 0.004 or dy < 0.004 or dx > 20 or dy > 20 then return end
        return 200 / dx, 200 / dy
    end
    local mx, my = try(GetUnitRawWorldPosition, GetRawNormalizedWorldPosition)
    if not mx then mx, my = try(GetUnitWorldPosition, GetNormalizedWorldPosition) end
    D.measured = mx ~= nil
    if not mx then
        mx = GetMapType() == MAPTYPE_SUBZONE and 600 or 3000   -- sensible guess, distances are hidden in this case
        my = mx
    end
    D.metresX, D.metresY = mx, my
end

---------------------------------------------------------------- build the pin list
local lastBuild = -10
local function Build(now)
    dirty = false
    lastBuild = now
    D.serial = D.serial + 1
    local list = {}
    local mapType = GetMapType()
    D.pins, D.byKey = list, {}
    D.counts.shards, D.counts.shardsAll = nil, nil
    if mapType == MAPTYPE_WORLD or mapType == MAPTYPE_COSMIC then PMM.Fire("pins") return end

    local zoneIndex = GetCurrentMapZoneIndex()
    local mapId = GetCurrentMapId()

    -- places
    if zoneIndex then
        for i = 1, GetNumPOIs(zoneIndex) do
            local x, y, _, icon, shown, locked, found = GetPOIMapInfo(zoneIndex, i)
            if shown then
                local poiType = GetPOIType(zoneIndex, i)
                if poiType ~= POI_TYPE_WAYSHRINE then
                    local name, _, startText = GetPOIInfo(zoneIndex, i)
                    if name and name ~= "" then
                        local kind, art = KindOfPOI(zoneIndex, i, poiType, icon)
                        local todo = not found and not locked and poiType ~= POI_TYPE_HOUSE
                        Add(list, kind, "p" .. zoneIndex .. ":" .. i, x, y, art, todo, PMM.Clean(name), startText, icon)
                    end
                end
            end
        end
    end

    -- wayshrines
    for i = 1, GetNumFastTravelNodes() do
        local known, name, x, y, icon, _, poiType, shown, locked = GetFastTravelNodeInfo(i)
        if shown and poiType == POI_TYPE_WAYSHRINE then
            Add(list, "shrines", "w" .. i, x, y, "shrine", not known and not locked, PMM.Clean(name), nil, icon)
        end
    end

    -- skyshards
    local zoneId = ZO_ExplorationUtils_GetZoneStoryZoneIdForCurrentMap()
    if zoneId and zoneId ~= 0 then
        local total = GetNumSkyshardsInZone(zoneId)
        local have = 0
        for i = 1, total do
            local id = GetZoneSkyshardId(zoneId, i)
            local done = GetSkyshardDiscoveryStatus(id) == SKYSHARD_DISCOVERY_STATUS_ACQUIRED
            if done then have = have + 1 end
            local x, y, shown = GetNormalizedPositionForSkyshardId(id)
            if shown then
                Add(list, "shards", "s" .. id, x, y, "shard", not done, "SKYSHARD", GetSkyshardHint(id),
                    done and "EsoUI/Art/MapPins/skyshard_complete.dds" or "EsoUI/Art/MapPins/skyshard_seen.dds")
            end
        end
        if total > 0 then D.counts.shards, D.counts.shardsAll = have, total end
    end

    -- lorebooks: the game gives no book positions, so ask the LoreBooks add-on when it is installed
    if type(LoreBooks_GetLocalData) == "function" then
        local ok, books = pcall(LoreBooks_GetLocalData, mapId)
        if ok and type(books) == "table" then
            for i, b in ipairs(books) do
                if type(b) == "table" and b[1] and b[3] and b[4] then
                    local title, icon, known = GetLoreBookInfo(1, b[3], b[4])
                    local set = GetLoreCollectionInfo(1, b[3])
                    Add(list, "books", "b" .. mapId .. ":" .. i, b[1], b[2], "book", not known, PMM.Clean(title), PMM.Clean(set), icon)
                end
            end
        end
    end

    -- place counter for the footer
    local done, all = 0, 0
    for _, p in ipairs(list) do
        if p.kind ~= "shards" and p.kind ~= "books" then
            all = all + 1
            if not p.todo then done = done + 1 end
        end
    end
    D.counts.places, D.counts.placesAll = done, all

    -- shops and services keep their own game icon
    for i = 1, GetNumMapLocations() do
        if IsMapLocationVisible(i) then
            local icon, x, y = GetMapLocationIcon(i)
            if icon and icon ~= "" then Add(list, "shops", "l" .. i, x, y, "shop", false, nil, nil, icon) end
        end
    end

    -- keeps
    if GetMapContentType() == MAP_CONTENT_AVA then
        for i = 1, GetNumKeeps() do
            local keepId, bg = GetKeepKeysByIndex(i)
            if keepId and keepId ~= 0 and IsLocalBattlegroundContext(bg) then
                local pinType, x, y = GetKeepPinInfo(keepId, bg)
                if pinType ~= MAP_PIN_TYPE_INVALID then
                    local kt = GetKeepType(keepId)
                    local art = (kt == KEEPTYPE_KEEP or kt == KEEPTYPE_ARTIFACT_KEEP or kt == KEEPTYPE_BORDER_KEEP) and "keep"
                        or kt == KEEPTYPE_OUTPOST and "outpost" or kt == KEEPTYPE_RESOURCE and "resource" or kt == KEEPTYPE_TOWN and "town"
                    if art then
                        Add(list, "keeps", "k" .. keepId, x, y, art, false, PMM.Clean(GetKeepName(keepId)))
                        local p = list[#list]
                        if p and p.key == "k" .. keepId then p.alliance = GetKeepAlliance(keepId, bg) end
                    end
                end
            end
        end
    end
    local byKey = {}
    for _, p in ipairs(list) do byKey[p.key] = p end
    D.byKey = byKey
    PMM.Fire("pins")
end

---------------------------------------------------------------- follow the player from map to map
local lastMap, lastTile
local waitUntil, jumps = 0, 0
function D.Tick(now)
    if now >= waitUntil and not ZO_WorldMap_IsWorldMapShowing() and not DoesCurrentMapMatchMapForPlayerLocation() then
        if SetMapToPlayerLocation() == SET_MAP_RESULT_MAP_CHANGED then
            D.stale = true                                      -- the big map catches up when it is opened
            if WORLD_MAP_QUEST_BREADCRUMBS then WORLD_MAP_QUEST_BREADCRUMBS:RefreshAllQuests() end
            jumps = jumps + 1
            -- another add-on may be holding the map somewhere else: do not fight over it
            waitUntil = now + (jumps > 4 and 5 or 0)
        else waitUntil = now + 2 end                       -- no map for this spot, ask less often
    elseif jumps > 0 then jumps = jumps - 0.1
    end
    local id, tile = GetCurrentMapId(), GetMapTileTexture(1)
    if id ~= lastMap or tile ~= lastTile then
        lastMap, lastTile = id, tile
        Measure()
        PMM.Fire("map")
        dirty, lastBuild = true, -10
    elseif not D.measured then
        Measure()
    end
    -- a burst of game updates becomes one rebuild
    if dirty and now - lastBuild > 1 then Build(now) end
end

-- Quest targets for the tracked quest on this map, reusing what the game already worked out.
function D.QuestTargets(out)
    local n = 0
    local q = QUEST_JOURNAL_MANAGER and QUEST_JOURNAL_MANAGER:GetFocusedQuestIndex()
    local steps = q and WORLD_MAP_QUEST_BREADCRUMBS and WORLD_MAP_QUEST_BREADCRUMBS:GetSteps(q)
    if steps then
        for _, conditions in pairs(steps) do
            for _, c in pairs(conditions) do
                if c.xLoc and c.insideCurrentMapWorld ~= false and c.xLoc > 0 and c.yLoc > 0 and c.xLoc < 1 and c.yLoc < 1 then
                    n = n + 1
                    out[n] = out[n] or {}
                    out[n].x, out[n].y = c.xLoc, c.yLoc
                end
            end
        end
    end
    return n
end

function D.Init()
    -- Redrawing the game's hidden big map at every border costs a visible hitch, so that waits until you open it.
    local function CatchUp(_, state)
        if state == SCENE_SHOWING and D.stale then
            D.stale = false
            CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        end
    end
    if WORLD_MAP_SCENE then WORLD_MAP_SCENE:RegisterCallback("StateChange", CatchUp) end
    if GAMEPAD_WORLD_MAP_SCENE then GAMEPAD_WORLD_MAP_SCENE:RegisterCallback("StateChange", CatchUp) end
    local events = { EVENT_POI_DISCOVERED, EVENT_POI_UPDATED, EVENT_POIS_INITIALIZED, EVENT_SKYSHARDS_UPDATED, EVENT_FAST_TRAVEL_NETWORK_UPDATED,
        EVENT_LORE_BOOK_LEARNED, EVENT_KEEP_ALLIANCE_OWNER_CHANGED, EVENT_PLAYER_ACTIVATED }
    for _, e in ipairs(events) do EVENT_MANAGER:RegisterForEvent("PixelMiniMapData", e, Dirty) end
    PMM.On("data", Dirty)
end
