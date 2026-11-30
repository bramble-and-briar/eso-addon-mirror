local A = AddOnAddOff
local C = {}
local arenas = { [635] = true, [677] = true, [1082] = true, [1227] = true }
A.Content = C
local function read(name, ...)
    local fn = _G[name]
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
end
function C.Snapshot()
    local index = read("GetUnitZoneIndex", "player")
    local zone = index and read("GetZoneId", index)
    local poiType
    if GetCurrentSubZonePOIIndices and GetPOIZoneCompletionType then
        local ok, poiZone, poi = pcall(GetCurrentSubZonePOIIndices)
        if ok and poiZone and poi and poiZone > 0 and poi > 0 then
            poiType = read("GetPOIZoneCompletionType", poiZone, poi)
        end
    end
    local kind
    if poiType and ZONE_COMPLETION_TYPE_DELVES and poiType == ZONE_COMPLETION_TYPE_DELVES then kind = "Delve" end
    if poiType and ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS and poiType == ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS then kind = "PublicDungeon" end
    local cyrodiil, imperialCity, battleground = read("IsInCyrodiil"), read("IsInImperialCity"), read("IsActiveWorldBattleground")
    local raid, dungeon = read("IsPlayerInRaid"), read("IsUnitInDungeon", "player")
    local reliable = cyrodiil ~= nil and imperialCity ~= nil and battleground ~= nil and raid ~= nil and dungeon ~= nil
    return { reliable = reliable, zone = zone, parent = zone and read("GetParentZoneId", zone), poiKind = kind,
        pvp = cyrodiil or imperialCity or battleground,
        raid = raid, dungeon = dungeon,
        archive = read("IsInstanceEndlessDungeon"),
        housing = (read("GetCurrentZoneHouseId") or 0) > 0 }
end
function C.Classify(snapshot, config)
    if not snapshot.zone or snapshot.zone <= 0 then return nil end
    local override = config.zoneOverrides[snapshot.zone]
    if override and config.profiles[override] then return override end
    if snapshot.reliable == false then return nil end
    if snapshot.pvp then return "PvP" end
    if snapshot.housing then return "World" end
    if snapshot.poiKind then return "World" end
    if snapshot.archive or snapshot.zone == 1436 then return "PvE" end
    if arenas[snapshot.zone] or arenas[snapshot.parent] then return "PvE" end
    if snapshot.raid then return "PvE" end
    if snapshot.dungeon then return "PvE" end
    return "World"
end
