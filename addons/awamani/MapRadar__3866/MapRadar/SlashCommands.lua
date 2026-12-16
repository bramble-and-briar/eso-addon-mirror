-- ==================================================================================================
-- Slash commands (/mapradar, /mr)

local MR = MapRadar

-- Flip container[key] and echo its new state, e.g. "Show names: ON"
local function toggleFlag(container, key, label)
    container[key] = not container[key]
    d(label .. ": " .. (container[key] and "ON" or "OFF"))
end

local function slashCommands(args)
    if args == "config" then
        MapRadar_toggleSettings()
    end

    if args == "mode" then
        MR.setOverlayMode(not MR.config.isOverlayMode)
    end

    -- Simple on/off toggles: arg -> { container, key, label }.
    -- Built here rather than at module scope because MR.config and MR.accountData only exist after init.
    local toggles = {
        share = {MR.accountData, "shareCalibrationData", "Share map data"},
        devmode = {MR.accountData, "developerMode", "Developer mode"},
        all = {MR, "showAllPins", "Show all pins"},
        names = {MR, "showPinNames", "Show names"},
        para = {MR, "showPinParams", "Show params"},
        debug = {MR.config, "showDebug", "Show Debug"},
        calibrate = {MR.config, "showCalibrate", "Show calibrate"},
        analyzer = {MR.config, "showAnalyzer", "Show analyzer"},
        speed = {MR.config, "showSpeedometer", "Show Speedometer"}
    }

    local toggle = toggles[args]
    if toggle then
        toggleFlag(toggle[1], toggle[2], toggle[3])
    end

    if args == "recalibrate" then
        -- Discards a bad auto-calibration so collection and auto-save run again for this map
        -- (zone data still takes precedence on maps that have it); the simulated value goes too,
        -- since a map that has one is not measured again
        if ZO_WorldMap_IsWorldMapShowing() then
            -- The current map is then the one browsed, not necessarily the player's
            d("Close the map first: /mr recalibrate works on the map you're on")
        else
            local mapId = GetCurrentMapId()
            MapRadar.accountData.worldScaleData[mapId] = nil
            MapRadar.accountData.worldScaleDataSimulated[mapId] = nil
            MapRadar.accountData.worldScaleDataInfo[mapId] = nil
            MapRadar.accountData.worldScaleDataApiDrift[mapId] = nil
            d(zo_strformat("Recalibrating map <<1>> (<<2>>)", GetMapNameById(mapId), mapId))
        end
    end

    CALLBACK_MANAGER:FireCallbacks("MapRadar_Reset")
    CALLBACK_MANAGER:FireCallbacks("OnMapRadarSlashCommand", args)
end

SLASH_COMMANDS["/mapradar"] = slashCommands
SLASH_COMMANDS["/mr"] = slashCommands
