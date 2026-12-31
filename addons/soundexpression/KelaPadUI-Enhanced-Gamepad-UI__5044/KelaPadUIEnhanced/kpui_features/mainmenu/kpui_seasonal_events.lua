-- Detects running seasonal events from the event pins on the zone maps.
-- Add-ons cannot read the game's event announcements, but every event merchant and
-- festival site has a map location with its own icon, in every language. The pins decide
-- whether an event is running; KelaPadUI.EventSchedule only adds when it ends.

local KelaPadUI = KelaPadUI

local EVENT_PIN_ICON = "servicepin_event"
-- Belkarth Festival Grounds: a site several events share, so its title names none of them.
local SHARED_SITE_MAP_ID = 1126 -- Craglorn
-- EVENT_HOLIDAYS_CHANGED asks for a new scan; this only covers a missed one.
local RESCAN_SECONDS = 3600

local cachedPins = {}
-- True when the scan stopped at the first pin, so the list cannot name the event.
local pinsArePartial = false
local needsScan = true
local scannedAt = nil

-- Returns the title of each visible event pin as a list of { header, mapId }. A full scan
-- visits every map and takes about 20 ms, so `firstOnly` stops at the first pin.
local function CollectEventPins(firstOnly)
    local pins = {}
    for mapIndex = 1, GetNumMaps() do
        local mapId = GetMapIdByIndex(mapIndex)
        if SetMapToMapId(mapId) ~= SET_MAP_RESULT_FAILED then
            for i = 1, GetNumMapLocations() do
                local icon = IsMapLocationVisible(i) and GetMapLocationIcon(i)
                if icon and zo_plainstrfind(zo_strlower(icon), EVENT_PIN_ICON) then
                    table.insert(pins, { header = GetMapLocationTooltipHeader(i), mapId = mapId })
                    if firstOnly then
                        return pins
                    end
                end
            end
        end
    end
    return pins
end

-- Names the running event after its own festival site. One event can have several
-- sites and two events can overlap, and the pins cannot tell those apart, so the
-- general name is used unless exactly one site title is left.
local function GetEventNameFromPins(pins)
    if pinsArePartial then
        return GetString(KELA_DASHBOARD_SEASONAL_EVENT)
    end

    local headerCount = {}
    local merchantHeader = nil
    for _, pin in ipairs(pins) do
        local count = (headerCount[pin.header] or 0) + 1
        headerCount[pin.header] = count
        -- The event merchants share one title and stand on more maps than any festival.
        if count > 1 and count > (merchantHeader and headerCount[merchantHeader] or 0) then
            merchantHeader = pin.header
        end
    end

    local siteHeader = nil
    for _, pin in ipairs(pins) do
        if pin.header ~= "" and pin.header ~= merchantHeader and pin.mapId ~= SHARED_SITE_MAP_ID then
            if siteHeader and siteHeader ~= pin.header then
                return GetString(KELA_DASHBOARD_SEASONAL_EVENT)
            end
            siteHeader = pin.header
        end
    end
    return siteHeader and zo_strformat("<<1>>", siteHeader) or GetString(KELA_DASHBOARD_SEASONAL_EVENT)
end

-- The schedule entries whose dates include `now`. An outdated or damaged download of the
-- schedule only means no end times.
local function GetScheduledEvents(now)
    local scheduled = {}
    for _, entry in ipairs(KelaPadUI.EventSchedule or {}) do
        if entry.startsAt <= now and now < entry.endsAt then
            table.insert(scheduled, entry)
        end
    end
    return scheduled
end

-- The schedule is in English, so other languages take a single event's name from the map.
local function IsNamedBySchedule(scheduled)
    return #scheduled > 1 or (#scheduled == 1 and GetCVar("Language.2") == "en")
end

local function BuildEvents(pins, scheduled)
    local events = {}
    if #pins > 0 then
        if IsNamedBySchedule(scheduled) then
            for _, entry in ipairs(scheduled) do
                table.insert(events, { name = entry.name, endsAt = entry.endsAt })
            end
        else
            local entry = scheduled[1]
            table.insert(events, { name = GetEventNameFromPins(pins), endsAt = entry and entry.endsAt })
        end
    end
    -- Event zones such as the Night Market have their own check instead of a pin.
    if IsAdventureZoneActive() then
        table.insert(events, { name = zo_strformat(SI_ADVENTURE_ZONE_TITLE_FORMATTER, GetAdventureZoneDisplayName()) })
    end
    return events
end

-- The current map is shared with the whole UI, so it is restored after the scan and
-- never changed while the player is looking at it.
local function ScanEventPins(firstOnly)
    if ZO_WorldMap_IsWorldMapShowing() then
        return
    end

    local originalMapId = GetCurrentMapId()
    cachedPins = CollectEventPins(firstOnly)
    if SetMapToMapId(originalMapId) == SET_MAP_RESULT_FAILED then
        SetMapToPlayerLocation()
    end

    pinsArePartial = firstOnly and #cachedPins > 0
    needsScan = false
    scannedAt = GetTimeStamp()
end

-- Returns the running seasonal events as a list of { name, endsAt }, empty when there are
-- none. `endsAt` is a timestamp, or nil when the schedule does not know the event.
function KelaPadUI.GetActiveSeasonalEvents()
    local scheduled = GetScheduledEvents(GetTimeStamp())
    local namedBySchedule = IsNamedBySchedule(scheduled)
    if needsScan or (pinsArePartial and not namedBySchedule) then
        ScanEventPins(namedBySchedule)
    end
    return BuildEvents(cachedPins, scheduled)
end

function KelaPadUI.SetupSeasonalEvents()
    EVENT_MANAGER:RegisterForEvent("KelaPadUI_SeasonalEvents", EVENT_HOLIDAYS_CHANGED, function()
        needsScan = true
    end)

    -- Refresh old results at the end of a loading screen, where the scan cannot be noticed.
    -- Without an earlier scan nothing uses the result, for example with the dashboard off.
    EVENT_MANAGER:RegisterForEvent("KelaPadUI_SeasonalEvents", EVENT_PLAYER_ACTIVATED, function()
        if scannedAt and (needsScan or GetTimeStamp() - scannedAt >= RESCAN_SECONDS) then
            ScanEventPins(IsNamedBySchedule(GetScheduledEvents(GetTimeStamp())))
        end
    end)
end
