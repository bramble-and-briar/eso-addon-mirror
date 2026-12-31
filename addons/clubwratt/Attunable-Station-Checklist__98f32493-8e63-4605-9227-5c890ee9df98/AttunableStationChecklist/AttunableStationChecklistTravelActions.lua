-- AttunableStationChecklistTravelActions.lua: getting to a site: travel to its wayshrine, or mark it on the map.
local ASC = AttunableStationChecklist
local Travel = {}

---@param nodeIndex integer 0 for none
---@return boolean known discovered, and its zone owned
function Travel.IsKnown(nodeIndex)
    if nodeIndex == 0 then
        return false
    end
    local known, _, _, _, _, _, _, _, isLocked = GetFastTravelNodeInfo(nodeIndex)
    return known and not isLocked
end

---@param nodeIndex integer
---@return string
function Travel.NodeName(nodeIndex)
    return zo_strformat(SI_WORLD_MAP_LOCATION_NAME, (select(2, GetFastTravelNodeInfo(nodeIndex))))
end

---Whether the player can travel now; says why not.
---@return boolean
function Travel.CanLeave()
    if IsUnitDead("player") then
        ASC.Alert("You cannot travel while dead.")
        return false
    elseif IsInCampaign() or not CanLeaveCurrentLocationViaTeleport() then
        ASC.Alert("You cannot travel from here.")
        return false
    end
    return true
end

---Travel to a discovered wayshrine at the game's price. No dialog: the button already names the price, and a
---dialog an add-on shows can leave the game's own dialogs' buttons broken until the interface reloads.
---@param nodeIndex integer
function Travel.Go(nodeIndex)
    local cost, currency = GetRecallCost(nodeIndex), GetRecallCurrency(nodeIndex)
    if not Travel.CanLeave() then
        return
    elseif cost > GetCurrencyAmount(currency, CURRENCY_LOCATION_CHARACTER) then
        ASC.Alert(zo_strformat("The trip costs <<1>> gold, more than you carry.", ZO_CommaDelimitNumber(cost)))
    else
        FastTravelToNode(nodeIndex)
        SCENE_MANAGER:ShowBaseScene()
    end
end

---What Read finds with a map set. The game gives places only for the map now set, so the map is set, read, and
---put back as it was within the call; nothing is drawn meanwhile.
---@param mapId integer
---@param Read fun(): any, any
---@return any first nil when the map cannot be set
---@return any second
function Travel.OnMap(mapId, Read)
    local mapBefore = GetCurrentMapId()
    if mapBefore == mapId then
        return Read()
    end
    local first, second
    SetMapToMapId(mapId)
    if GetCurrentMapId() == mapId then
        first, second = Read()
    end
    SetMapToPlayerLocation()
    if GetCurrentMapId() ~= mapBefore then
        SetMapToMapId(mapBefore)
    end
    return first, second
end

local TAMRIEL_MAP_INDEX = 1
-- How far, in map widths, the game's own place for a site may lie from the table's. Two sites are never nearer
-- than 0.13 to each other.
local SAME_SITE = 0.05

---Where a site is on the map now set. The game knows the exact place of every site, discovered or not, but not
---which set it is for; the table knows the set, and the place to within about 0.01.
---@param site AscSite
---@return number x
---@return number y
function Travel.PlaceOnMap(site)
    local zoneIndex = GetCurrentMapZoneIndex()
    for poiIndex = 1, GetNumPOIs(zoneIndex) do
        local x, y, _, icon = GetPOIMapInfo(zoneIndex, poiIndex)
        if icon:find("crafting", 1, true) and zo_abs(x - site.x) < SAME_SITE and zo_abs(y - site.y) < SAME_SITE then
            return x, y
        end
    end
    return site.x, site.y
end

---Put the game's destination marker on a site without opening the map, for a trip about to start: on arrival the
---map and the compass already lead to the site.
---@param site AscSite
function Travel.Mark(site)
    Travel.OnMap(site.mapId, function()
        local x, y = Travel.PlaceOnMap(site)
        PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT, MAP_TYPE_LOCATION_CENTERED, x, y)
    end)
end

---Open the world map at a site, with the game's destination marker on it. The compass shows the marker too.
---@param site AscSite
function Travel.ShowOnMap(site)
    -- SetMapById redraws the map, and keeps it from going back to the player as it opens, only when it changes
    -- the map (worldmap.lua, SetMapById and OnWorldMapShowing). From the Tamriel map every site's map is a change.
    SetMapToMapListIndex(TAMRIEL_MAP_INDEX)
    WORLD_MAP_MANAGER:SetMapById(site.mapId)
    local x, y = Travel.PlaceOnMap(site)
    PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT, MAP_TYPE_LOCATION_CENTERED, x, y)
    ZO_WorldMap_PanToNormalizedPosition(x, y)
    ZO_WorldMap_ShowWorldMap()
end

ASC.Travel = Travel
