--[[
    Location names: world map, tooltips, wayshrines, keeps, Cadwell's Almanac,
    activity finder, friends/guild/group lists, zone change announcement.

    Global API functions are overridden only where the UI offers no more
    targeted hook point. Add-ons that need the original names are handled
    by a compatibility mode (see ConfigureSharedScopes).
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE
local STYLE = Util.STYLE

local Locations = RuESO:NewModule("locations", {
    options = { OPTION.LOCATIONS },
    requiresDatabase = true,
})

---------------------------------------------------------------------------
-- Mode and compatibility
---------------------------------------------------------------------------

-- bypassDepth > 0: the caller needs the original names.
local bypassDepth = 0

local function Mode()
    if bypassDepth > 0 then
        return MODE.RU
    end
    return RuESO:GetOption(OPTION.LOCATIONS)
end

local function IsActive()
    return Mode() ~= MODE.RU
end

local function EnterBypass()
    bypassDepth = bypassDepth + 1
end
local function LeaveBypass()
    bypassDepth = bypassDepth - 1
end

---------------------------------------------------------------------------
-- Translation
---------------------------------------------------------------------------

local data
local staticLocations

-- English location name or nil.
function Locations.Lookup(name)
    local key = Util.Key(name)
    if not key then
        return nil
    end
    return data.Locations[key] or staticLocations[key]
end

-- Some hooked functions are polled every frame (map mouseover), so results are
-- memoized per mode and style.
local translations = Util.NewMemo(4000)
local NO_STYLE = ""

-- Final name. Without a translation the original string is returned unchanged.
function Locations.Translate(name, style)
    local mode = Mode()
    if mode == MODE.RU or name == nil or name == "" then
        return name
    end
    local styleKey = style or NO_STYLE
    local cached = translations:Get(mode, styleKey, name)
    if cached then
        return cached
    end
    local english = Locations.Lookup(name)
    local result = english and Util.Compose(mode, Util.Display(name, SI_ZONE_NAME), english, style) or name
    return translations:Set(mode, styleKey, name, result)
end

local Translate = Locations.Translate

---------------------------------------------------------------------------
-- Global API functions
---------------------------------------------------------------------------

local function InstallGlobalHooks()
    -- Map location tooltip header.
    Hooks.WrapGlobal("GetMapLocationTooltipHeader", function(original, ...)
        local header = original(...)
        if IsActive() then
            header = Translate(header, STYLE.DIM)
        end
        return header
    end)

    -- Points of interest: map tooltips, discovery announcements.
    Hooks.WrapGlobal("GetPOIInfo", function(original, ...)
        local name, level, startDescription, finishedDescription = original(...)
        if IsActive() then
            name = Translate(name, STYLE.PAREN)
        end
        return name, level, startDescription, finishedDescription
    end)

    -- Label of the map area under the cursor.
    Hooks.WrapGlobal("GetMapMouseoverInfo", function(original, ...)
        local name, textureFile, width, height, offsetX, offsetY, mapId = original(...)
        if IsActive() then
            name = Translate(name, STYLE.NEWLINE)
        end
        return name, textureFile, width, height, offsetX, offsetY, mapId
    end)

    -- Wayshrines, houses, dungeons on the map.
    Hooks.WrapGlobal("GetFastTravelNodeInfo", function(original, ...)
        local known, name, x, y, icon, glowIcon, poiType, isShownInCurrentMap, linkedCollectibleIsLocked = original(...)
        if IsActive() then
            name = Translate(name, STYLE.PAREN)
        end
        return known, name, x, y, icon, glowIcon, poiType, isShownInCurrentMap, linkedCollectibleIsLocked
    end)

    -- Cyrodiil keeps.
    Hooks.WrapGlobal("GetKeepName", function(original, ...)
        local name = original(...)
        if IsActive() then
            name = Translate(name, STYLE.PAREN)
        end
        return name
    end)

    -- Cadwell's Almanac.
    Hooks.WrapGlobal("GetCadwellZoneInfo", function(original, ...)
        local name, description, order = original(...)
        if IsActive() then
            name = Translate(name, STYLE.PAREN)
        end
        return name, description, order
    end)
end

---------------------------------------------------------------------------
-- Targeted hooks
---------------------------------------------------------------------------

local function TranslatedGetMapName(...)
    return Translate(RuESO.Raw.GetMapName(...), STYLE.PAREN)
end

local function TranslatedGetMapInfoByIndex(...)
    local name, mapType, mapContentType, zoneIndex, description = RuESO.Raw.GetMapInfoByIndex(...)
    return Translate(name, STYLE.PAREN), mapType, mapContentType, zoneIndex, description
end

local function InstallScopedHooks()
    -- World map title.
    Hooks.ScopeGlobals(_G, "ZO_WorldMap_GetMapTitle", { GetMapName = TranslatedGetMapName })

    -- Map locations list.
    Hooks.ScopeGlobals(ZO_MapLocationsData_Singleton, "RefreshLocationList", { GetMapInfoByIndex = TranslatedGetMapInfoByIndex })

    -- Antiquarian guild zone.
    Hooks.Wrap(ANTIQUITY_MANAGER, "GetAntiquarianGuildZoneName", function(original, ...)
        return Translate(original(...), STYLE.PAREN)
    end)

    -- Location in friends, guild and group lists (keyboard and gamepad).
    Hooks.WrapGlobal("ZO_SocialList_SharedSocialSetup", function(original, control, rowData, ...)
        original(control, rowData, ...)
        if IsActive() and rowData and rowData.hasCharacter and rowData.formattedZone then
            local zoneLabel = control:GetNamedChild("Zone")
            if zoneLabel then
                zoneLabel:SetText(Translate(rowData.formattedZone, STYLE.PAREN))
            end
        end
    end)

    -- Activity finder: dungeon and activity set names.
    local function TranslateActivityName(original, location)
        local name = original(location)
        if not IsActive() or not name then
            return name
        end
        local rawName = location:GetRawName()
        local english = Locations.Lookup(rawName)
        if not english then
            return name
        end
        local candidates = {
            ZO_CachedStrFormat(SI_LFG_ACTIVITY_NAME, rawName),
            Util.Display(rawName, SI_ZONE_NAME),
            rawName,
        }
        for _, candidate in ipairs(candidates) do
            if candidate ~= "" and Util.Contains(name, candidate) then
                return Util.PlainReplace(name, candidate, Util.Compose(Mode(), candidate, english, STYLE.PAREN))
            end
        end
        return name
    end
    Hooks.Wrap(ZO_ActivityFinderLocation_Base, "GetNameKeyboard", TranslateActivityName)
    Hooks.Wrap(ZO_ActivityFinderLocation_Base, "GetNameGamepad", TranslateActivityName)

    -- Zone entry announcement.
    local handlers = ZO_AlertText_GetHandlers()
    local zoneChangedHandler = handlers[EVENT_ZONE_CHANGED]
    if zoneChangedHandler then
        handlers[EVENT_ZONE_CHANGED] = function(zoneName, subzoneName, ...)
            if IsActive() then
                zoneName = Translate(zoneName, STYLE.DIM)
                subzoneName = Translate(subzoneName, STYLE.DIM)
            end
            return zoneChangedHandler(zoneName, subzoneName, ...)
        end
    end
end

---------------------------------------------------------------------------
-- Compatibility with other add-ons
---------------------------------------------------------------------------

-- Methods of other add-ons may be renamed or removed in their updates.
local function Scope(target, methodName, enter, leave)
    if type(target[methodName]) == "function" then
        Hooks.Around(target, methodName, enter, leave)
    end
end

-- Shared with the NPC module (trader names in map tooltips), so it must work
-- whichever of the two modules is installed first.
local sharedScopesConfigured = false

function Locations.ConfigureSharedScopes()
    if sharedScopesConfigured then
        return
    end
    sharedScopesConfigured = true
    -- AwesomeGuildStore stores traders and stores in its saved data keyed by
    -- trader names (map tooltip lines, GetUnitName) and map location names.
    -- Its data collection gets the original names, so the keys do not depend
    -- on RuESO settings and match the names it reads elsewhere.
    local ags = AwesomeGuildStore
    local storeLocationHelper = ags and ags.class and ags.class.StoreLocationHelper
    if storeLocationHelper then
        Scope(storeLocationHelper, "CollectStoresOnCurrentMap", EnterBypass, LeaveBypass)
        Scope(storeLocationHelper, "UpdateKioskAndStore", EnterBypass, LeaveBypass)
    end
end

-- True inside a compatibility scope that needs the original names.
function Locations.IsBypassed()
    return bypassDepth > 0
end

-- Lets third-party add-ons get the original names:
-- RuESO.modules.locations.RunWithOriginalNames(func, ...)
function Locations.RunWithOriginalNames(func, ...)
    EnterBypass()
    return Hooks.Finally(LeaveBypass, nil, func, ...)
end

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------

-- The map locations lists are built once on UI load, before the hooks.
-- The keyboard BuildLocationList cannot be called again (it registers its
-- data type and appends to the list), so its entries are replaced here.
local KEYBOARD_LOCATION_DATA = 1 -- LOCATION_DATA in worldmaplocations_keyboard.lua

local function RefreshMapLocations()
    WORLD_MAP_LOCATIONS_DATA:RefreshLocationList()
    GAMEPAD_WORLD_MAP_LOCATIONS:BuildLocationList()
    -- Keyboard only.
    if WORLD_MAP_LOCATIONS then
        local list = WORLD_MAP_LOCATIONS.list
        ZO_ScrollList_Clear(list)
        local scrollData = ZO_ScrollList_GetDataList(list)
        for _, entry in ipairs(WORLD_MAP_LOCATIONS_DATA:GetLocationList()) do
            scrollData[#scrollData + 1] = ZO_ScrollList_CreateDataEntry(KEYBOARD_LOCATION_DATA, entry)
        end
        ZO_ScrollList_Commit(list)
    end
end

local function RefreshUserInterface()
    RefreshMapLocations()
    -- Keyboard only.
    if CADWELLS_ALMANAC then
        CADWELLS_ALMANAC:RefreshList()
    end
    FRIENDS_LIST_MANAGER:RefreshData()
    GUILD_ROSTER_MANAGER:RefreshData()
    CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
end

function Locations:Install(fromOptionChange)
    data = RuESO.Database:GetData()
    staticLocations = RuESO.Static.GetLocations()

    InstallGlobalHooks()
    InstallScopedHooks()
    Locations.ConfigureSharedScopes()

    -- After an option change, Refresh redraws everything right away.
    if not fromOptionChange then
        RefreshMapLocations()
    end
end

function Locations:Refresh()
    data = RuESO.Database:GetData()
    RefreshUserInterface()
end
