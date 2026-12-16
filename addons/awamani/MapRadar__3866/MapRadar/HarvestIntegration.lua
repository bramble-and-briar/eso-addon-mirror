-- ==================================================================================================
-- HarvestMap integration
-- Builds MapRadar's custom pin layer from the HarvestMap addon's node cache and keeps it in sync
-- with HarvestMap's zone/map/filter events.

local MR = MapRadar

-- Localize global objects for better performance
local getPlayerCameraHeading = GetPlayerCameraHeading
local getMapPlayerPosition = GetMapPlayerPosition
local refreshMeterCoefficient = MapRadarPinBase.RefreshMeterCoefficient -- MapRadarPinBase.lua loads first

-- ==================================================================================================
-- Custom pin layer methods

-- The player's texture and color for a HarvestMap pin type, through HarvestMap's getters (Options/GetterSetter.lua);
-- older versions without them: the saved texture and the default color
local function getPinTypeLayout(pinTypeId)
    if Harvest.GetPinTypeTexture and Harvest.GetPinColor then
        local r, g, b = Harvest.GetPinColor(pinTypeId)
        return Harvest.GetPinTypeTexture(pinTypeId), {r = r, g = g, b = b}
    end
    return Harvest.settings.savedVars.settings.pinLayouts[pinTypeId].texture,
        Harvest.settings.defaultSettings.pinLayouts[pinTypeId].tint
end

local function MapRadar_ClearHarvestPins()
    -- Dispose pins
    for k, _ in pairs(MR.customPinLayer) do
        MR.customPinLayer[k]:Dispose()
        MR.customPinLayer[k] = nil
    end
end

-- Global: also invoked from MapRadar.lua (MapRadar_Reset callback in initialize)
function MapRadar_LoadHarvestPins()
    MapRadar_ClearHarvestPins()

    if not MapRadar.modeSettings.showHarvestMap then
        return
    end

    local harvestMapPins = Harvest["mapPins"]

    -- -- List Harvest mapPins module elements
    -- MR.debug("harvestMapPins module -------------------------------------------------")
    -- for key, v in pairs(harvestMapPins) do
    --     MR.debug("<<1>>: <<2>>", key, MR.getStrVal(v))
    -- end

    -- This can be null if Harvest has disabled "Show on minimap"
    if (harvestMapPins.mapCache) then
        -- MR.debug("harvestMapPins.mapCache --------------------------------------------------")
        -- for key, v in pairs(harvestMapPins.mapCache) do
        --     MR.debug("<<1>>: <<2>>", key, MR.getStrVal(v))
        -- end

        local playerX, playerY = getMapPlayerPosition("player")
        local heading = getPlayerCameraHeading()
        refreshMeterCoefficient()

        -- MR.debug("harvestMapPins.mapCache.divisions --------------------------------------------------")
        for pinTypeId, division in pairs(harvestMapPins.mapCache.divisions) do
            if Harvest.InRangePins.worldFilterProfile[pinTypeId] then
                -- MR.debug("-------------------- PinTypeId <<1>>", MR.getStrVal(pinTypeId))
                local texturePath, tint = getPinTypeLayout(pinTypeId)

                for diviKey, divI in pairs(division) do
                    -- MR.debug("<<1>>: <<2>> --------------", diviKey, MR.getStrVal(divI))

                    for nodeKey, nodeId in pairs(divI) do
                        local x, y = harvestMapPins.mapCache:GetLocal(nodeId)
                        -- MR.debug("<<1>>: <<2>>  (<<3>> <<4>>) <<5>>", nodeKey, MR.getStrVal(nodeId), MR.getStrVal(x), MR.getStrVal(y), texturePath)

                        local customPin = MapRadarHarvestPin:New(nodeId, x, y, pinTypeId, texturePath, tint)
                        customPin:UpdatePin(playerX, playerY, heading, true)
                        MR.customPinLayer[nodeId] = customPin
                        -- MR.debug("Added customPin with key: <<1>>", nodeId)
                    end
                end
            end
        end
    end
end

-- ==================================================================================================
-- Event handlers

local function onPlayerActivated(eventCode, initial)
    -- All addons already loaded at this stage.
    if Harvest then
        -- Guard against HarvestMap renaming/removing events (e.g. NEW_NODES_LOADED_TO_CACHE
        -- was replaced by NEW_ZONE_ENTERED), so a missing event degrades gracefully
        -- instead of crashing on login inside CallbackManager:RegisterCallback.
        local function safeRegister(eventId, callback)
            if eventId then
                Harvest.callbackManager:RegisterCallback(eventId, callback)
            end
        end

        safeRegister(
            Harvest.events.NEW_ZONE_ENTERED, function()
                MapRadar_LoadHarvestPins()
            end
        )

        safeRegister(
            Harvest.events.MAP_CHANGE, function()
                MapRadar_LoadHarvestPins()
            end
        )

        safeRegister(
            Harvest.events.FILTER_PROFILE_CHANGED, function()
                MapRadar_LoadHarvestPins()
            end
        )
    end

    -- Prevents from firing this event each zone change
    EVENT_MANAGER:UnregisterForEvent("MapRadar", EVENT_PLAYER_ACTIVATED)
end

EVENT_MANAGER:RegisterForEvent("MapRadar", EVENT_PLAYER_ACTIVATED, onPlayerActivated)
