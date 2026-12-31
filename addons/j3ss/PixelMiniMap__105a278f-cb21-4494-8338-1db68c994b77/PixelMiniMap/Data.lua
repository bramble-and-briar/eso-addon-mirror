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

---------------------------------------------------------------- the alliance war
local function KeepArt(keepId)
    local t = GetKeepType(keepId)
    if t == KEEPTYPE_KEEP or t == KEEPTYPE_BORDER_KEEP then return "keep" end
    if t == KEEPTYPE_OUTPOST then return "outpost" end
    if t == KEEPTYPE_TOWN then return "town_war" end
    if t == KEEPTYPE_RESOURCE then
        local r = GetKeepResourceType(keepId)
        return r == RESOURCETYPE_ORE and "mine" or r == RESOURCETYPE_WOOD and "lumber" or "farm"
    end
end

-- Who owns each keep and whether its flags are under attack. Light enough to ask once a second.
function D.CheckKeeps()
    for _, p in ipairs(D.keeps or {}) do
        local alliance, flagged = GetKeepAlliance(p.keepId, p.bg), GetKeepUnderAttack(p.keepId, p.bg) and true or false
        if alliance ~= p.alliance or flagged ~= p.flagged then
            p.alliance, p.flagged = alliance, flagged
            local pinType = GetKeepPinInfo(p.keepId, p.bg)
            local data = ZO_MapPin and ZO_MapPin.PIN_DATA and ZO_MapPin.PIN_DATA[pinType]
            p.gameIcon = data and type(data.texture) == "string" and data.texture or nil
            PMM.Fire("keep", p)
        end
    end
end

-- Forward camps: spot, exact radius and side all come from the game.
local CAMP
D.camps = {}
function D.CheckCamps()
    CAMP = CAMP or {
        [MAP_PIN_TYPE_FORWARD_CAMP_ALDMERI_DOMINION] = ALLIANCE_ALDMERI_DOMINION,
        [MAP_PIN_TYPE_FORWARD_CAMP_EBONHEART_PACT] = ALLIANCE_EBONHEART_PACT,
        [MAP_PIN_TYPE_FORWARD_CAMP_DAGGERFALL_COVENANT] = ALLIANCE_DAGGERFALL_COVENANT,
    }
    local n, changed = 0, false
    if D.war then
        for i = 1, GetNumForwardCamps(BGQUERY_LOCAL) do
            local pinType, x, y, radius = GetForwardCampPinInfo(BGQUERY_LOCAL, i)
            local side = CAMP[pinType]
            if side and x > 0 and y > 0 and x < 1 and y < 1 then
                n = n + 1
                local c = D.camps[n]
                if not c then c = {} D.camps[n] = c end
                if c.x ~= x or c.y ~= y or c.r ~= radius or c.side ~= side then
                    changed = true
                    c.x, c.y, c.r, c.side = x, y, radius, side
                    local data = ZO_MapPin and ZO_MapPin.PIN_DATA and ZO_MapPin.PIN_DATA[pinType]
                    c.game = data and type(data.texture) == "string" and data.texture or nil
                end
            end
        end
    end
    for i = #D.camps, n + 1, -1 do D.camps[i] = nil changed = true end
    if changed then PMM.Fire("camps") end
end

-- Fights: the same crossed swords the big map shows. Two swords for two alliances, three when all of them are in it.
local FIGHT
D.fights = {}
function D.CheckFights()
    if not FIGHT then
        FIGHT = {}
        local function add(icon, small, medium, large)
            FIGHT[small], FIGHT[medium], FIGHT[large] = { icon, 1 }, { icon, 1.25 }, { icon, 1.5 }
        end
        add("fight_all", MAP_PIN_TYPE_TRI_BATTLE_SMALL, MAP_PIN_TYPE_TRI_BATTLE_MEDIUM, MAP_PIN_TYPE_TRI_BATTLE_LARGE)
        add("fight_ad_ep", MAP_PIN_TYPE_ALDMERI_VS_EBONHEART_SMALL, MAP_PIN_TYPE_ALDMERI_VS_EBONHEART_MEDIUM, MAP_PIN_TYPE_ALDMERI_VS_EBONHEART_LARGE)
        add("fight_ad_dc", MAP_PIN_TYPE_ALDMERI_VS_DAGGERFALL_SMALL, MAP_PIN_TYPE_ALDMERI_VS_DAGGERFALL_MEDIUM, MAP_PIN_TYPE_ALDMERI_VS_DAGGERFALL_LARGE)
        add("fight_ep_dc", MAP_PIN_TYPE_EBONHEART_VS_DAGGERFALL_SMALL, MAP_PIN_TYPE_EBONHEART_VS_DAGGERFALL_MEDIUM, MAP_PIN_TYPE_EBONHEART_VS_DAGGERFALL_LARGE)
    end
    local n = 0
    if D.war then
        for i = 1, GetNumKillLocations() do
            local pinType, x, y = GetKillLocationPinInfo(i)
            local kind = FIGHT[pinType]
            if kind and x > 0 and y > 0 and x < 1 and y < 1 then
                n = n + 1
                local f = D.fights[n]
                if not f then f = {} D.fights[n] = f end
                f.x, f.y, f.icon, f.size = x, y, kind[1], kind[2]
                local data = ZO_MapPin and ZO_MapPin.PIN_DATA and ZO_MapPin.PIN_DATA[pinType]
                f.game = data and type(data.texture) == "string" and data.texture or nil
            end
        end
    end
    for i = #D.fights, n + 1, -1 do D.fights[i] = nil end
end

-- Volendrung: the game lists it among the war objectives, and only gives a spot while it is showing on the map.
local hammerIds, hammerLook = nil, 0
function D.Hammer(now)
    if not D.war then hammerIds = nil return end
    if not hammerIds and now > hammerLook then
        hammerLook = now + 5
        for i = 1, GetNumObjectives() do
            local keepId, objectiveId, bg = GetObjectiveIdsForIndex(i)
            if IsLocalBattlegroundContext(bg) and GetObjectiveType(keepId, objectiveId, bg) == OBJECTIVE_DAEDRIC_WEAPON then
                hammerIds = { keepId, objectiveId, bg }
                break
            end
        end
    end
    if not hammerIds then return end
    local pinType, x, y = GetObjectivePinInfo(hammerIds[1], hammerIds[2], hammerIds[3])
    if not pinType or pinType == MAP_PIN_TYPE_INVALID or not x or (x == 0 and y == 0) then return end
    local side = pinType == MAP_PIN_TYPE_AVA_DAEDRIC_ARTIFACT_VOLENDRUNG_ALDMERI and ALLIANCE_ALDMERI_DOMINION
        or pinType == MAP_PIN_TYPE_AVA_DAEDRIC_ARTIFACT_VOLENDRUNG_EBONHEART and ALLIANCE_EBONHEART_PACT
        or pinType == MAP_PIN_TYPE_AVA_DAEDRIC_ARTIFACT_VOLENDRUNG_DAGGERFALL and ALLIANCE_DAGGERFALL_COVENANT or 0
    local data = ZO_MapPin and ZO_MapPin.PIN_DATA and ZO_MapPin.PIN_DATA[pinType]
    return x, y, side, data and type(data.texture) == "string" and data.texture or nil
end

---------------------------------------------------------------- build the pin list
local lastBuild = -10
-- It runs as a small job, a few dozen places per frame, so it can never cause a hitch.
-- The old icons stay up until the new list is ready.
local SLICE = 40
local done_ = 0
local function Breathe()
    done_ = done_ + 1
    if done_ >= SLICE then
        done_ = 0
        coroutine.yield()
    end
end

local function Build()
    D.serial = D.serial + 1
    local list, counts = {}, {}
    local mapType = GetMapType()
    if mapType == MAPTYPE_WORLD or mapType == MAPTYPE_COSMIC then
        D.pins, D.byKey, D.keeps, D.counts = list, {}, nil, counts
        PMM.Fire("pins")
        return
    end

    local zoneIndex = GetCurrentMapZoneIndex()
    local mapId = GetCurrentMapId()

    -- places
    if zoneIndex then
        for i = 1, GetNumPOIs(zoneIndex) do
            Breathe()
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
        Breathe()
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
            Breathe()
            local id = GetZoneSkyshardId(zoneId, i)
            local done = GetSkyshardDiscoveryStatus(id) == SKYSHARD_DISCOVERY_STATUS_ACQUIRED
            if done then have = have + 1 end
            local x, y, shown = GetNormalizedPositionForSkyshardId(id)
            if shown then
                Add(list, "shards", "s" .. id, x, y, "shard", not done, "SKYSHARD", GetSkyshardHint(id),
                    done and "EsoUI/Art/MapPins/skyshard_complete.dds" or "EsoUI/Art/MapPins/skyshard_seen.dds")
            end
        end
        if total > 0 then counts.shards, counts.shardsAll = have, total end
    end

    -- lorebooks: the game gives no book positions, so ask the LoreBooks add-on when it is installed
    if type(LoreBooks_GetLocalData) == "function" then
        local ok, books = pcall(LoreBooks_GetLocalData, mapId)
        if ok and type(books) == "table" then
            for i, b in ipairs(books) do
                Breathe()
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
    counts.places, counts.placesAll = done, all

    -- shops and services keep their own game icon
    for i = 1, GetNumMapLocations() do
        if IsMapLocationVisible(i) then
            local icon, x, y = GetMapLocationIcon(i)
            if icon and icon ~= "" then Add(list, "shops", "l" .. i, x, y, "shop", false, nil, nil, icon) end
        end
    end

    -- keeps, outposts, resources and towns
    local keeps = {}
    if D.war then
        for i = 1, GetNumKeeps() do
            Breathe()
            local keepId, bg = GetKeepKeysByIndex(i)
            if keepId and keepId ~= 0 and IsLocalBattlegroundContext(bg) then
                local pinType, x, y = GetKeepPinInfo(keepId, bg)
                local art = KeepArt(keepId)
                if art and pinType ~= MAP_PIN_TYPE_INVALID then
                    local before = #list
                    Add(list, "keeps", "k" .. keepId, x, y, art, false, PMM.Clean(GetKeepName(keepId)))
                    if #list > before then
                        local p = list[#list]
                        p.keepId, p.bg, p.small = keepId, bg, art == "mine" or art == "lumber" or art == "farm"
                        keeps[#keeps + 1] = p
                    end
                end
            end
        end
    end
    local byKey = {}
    for _, p in ipairs(list) do byKey[p.key] = p end
    D.pins, D.byKey, D.keeps, D.counts = list, byKey, keeps, counts
    D.CheckKeeps()
    PMM.Fire("pins")
end

local job, jobMap
function D.Work()
    if not job then return end
    if GetCurrentMapId() ~= jobMap then job, dirty = nil, true return end      -- the map moved on, start over
    local ok, err = coroutine.resume(job)
    if not ok then job = nil error(err, 0) end
    if job and coroutine.status(job) == "dead" then job = nil end
end

---------------------------------------------------------------- follow the player from map to map
local lastMap, lastTile
local waitUntil, jumps = 0, 0
local questAt
function D.Tick(now)
    if now >= waitUntil and not ZO_WorldMap_IsWorldMapShowing() and not DoesCurrentMapMatchMapForPlayerLocation() then
        if SetMapToPlayerLocation() == SET_MAP_RESULT_MAP_CHANGED then
            questAt = now + 0.6                                 -- let the closing map settle first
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
        D.pins, D.byKey, D.keeps, D.counts, job = {}, {}, nil, {}, nil      -- those belonged to the other map
        D.war = GetMapContentType() == MAP_CONTENT_AVA
        PMM.Fire("map")
        dirty, lastBuild = true, -10
        questAt = now + 0.2
    elseif not D.measured then
        Measure()
    end
    if D.war and now - (D.lastKeeps or 0) > 1 then
        D.lastKeeps = now
        D.CheckKeeps()
        D.CheckCamps()
        D.CheckFights()
    elseif not D.war and #D.camps + #D.fights > 0 then
        D.CheckCamps()
        D.CheckFights()
    end
    -- a burst of game updates becomes one rebuild
    if dirty and not job and now - lastBuild > 1 and now - (D.shownAt or -10) > (#D.pins > 0 and 0.8 or 0) then
        dirty, lastBuild, done_ = false, now, 0
        job, jobMap = coroutine.create(Build), id
    end
    -- only the quest you are tracking, not the whole journal
    if questAt and now >= questAt then
        questAt = nil
        local q = QUEST_JOURNAL_MANAGER and QUEST_JOURNAL_MANAGER:GetFocusedQuestIndex()
        if q and WORLD_MAP_QUEST_BREADCRUMBS and IsValidQuestIndex(q) then WORLD_MAP_QUEST_BREADCRUMBS:RefreshQuest(q) end
    end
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
    -- The big map is only asked to redraw when what it last drew is not where you are now.
    local drawn
    local function Here() return tostring(GetCurrentMapId()) .. tostring(GetMapTileTexture(1)) end
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function() drawn = Here() end)
    local function CatchUp(_, state)
        if state ~= SCENE_SHOWING then return end
        D.sawBigMap = true
        if drawn and drawn ~= Here() and DoesCurrentMapMatchMapForPlayerLocation() then
            CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        end
    end
    if WORLD_MAP_SCENE then WORLD_MAP_SCENE:RegisterCallback("StateChange", CatchUp) end
    if GAMEPAD_WORLD_MAP_SCENE then GAMEPAD_WORLD_MAP_SCENE:RegisterCallback("StateChange", CatchUp) end
    local events = { EVENT_POI_DISCOVERED, EVENT_POI_UPDATED, EVENT_POIS_INITIALIZED, EVENT_SKYSHARDS_UPDATED, EVENT_FAST_TRAVEL_NETWORK_UPDATED,
        EVENT_LORE_BOOK_LEARNED, EVENT_KEEPS_INITIALIZED, EVENT_PLAYER_ACTIVATED }
    for _, e in ipairs(events) do EVENT_MANAGER:RegisterForEvent("PixelMiniMapData", e, Dirty) end
    PMM.On("data", Dirty)
    -- a keep changing hands or being flagged only touches that keep, never the whole map
    local function Soon() D.lastKeeps = 0 end
    EVENT_MANAGER:RegisterForEvent("PixelMiniMapKeeps", EVENT_KEEP_ALLIANCE_OWNER_CHANGED, Soon)
    EVENT_MANAGER:RegisterForEvent("PixelMiniMapKeeps", EVENT_KEEP_UNDER_ATTACK_CHANGED, Soon)
    EVENT_MANAGER:RegisterForEvent("PixelMiniMapKeeps", EVENT_FORWARD_CAMPS_UPDATED, Soon)
    EVENT_MANAGER:RegisterForEvent("PixelMiniMapKeeps", EVENT_KILL_LOCATIONS_UPDATED, Soon)
end
