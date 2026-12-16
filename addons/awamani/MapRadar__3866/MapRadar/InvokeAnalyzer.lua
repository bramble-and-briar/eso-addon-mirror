local dataForm = nil -- created when the analyzer is first shown
local pinManager = ZO_WorldMap_GetPinManager()

local AnalyzerData = {
    pinCreateCount = 0,
    pinRemoveCount = 0,
    pinUpdateCount = 0,
    pinCorruptedCount = 0,
    pointerCreatinCount = 0,
    pointerRotateCount = 0
 }

local function CreateInvokeAnalyzerDataForm()

    dataForm = MapRadarCommon.DataForm:New("InvokeAnalyzerDataForm", MapRadarContainer)
    dataForm:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 100, 200)

    dataForm:AddStack(
        "Pins", function()
            return MapRadar.tablelength(pinManager:GetActiveObjects())
        end)
    dataForm:AddStack(
        "ActivePins", function()
            return MapRadar.tablelength(MapRadar.activePins)
        end)
    dataForm:AddStack(
        "Pin Create", function()
            return AnalyzerData.pinCreateCount
        end)
    dataForm:AddStack(
        "Pin Remove", function()
            return AnalyzerData.pinRemoveCount
        end)
    dataForm:AddStack(
        "Pin Update", function()
            return AnalyzerData.pinUpdateCount
        end)
    dataForm:AddStack(
        "Pin Corrupted", function()
            return AnalyzerData.pinCorruptedCount
        end)

    -- Profiling: CPU-ms per second (reset each 1000ms in the reader below)
    dataForm:AddStack(
        "OnUpdate ms/s", function()
            return MapRadar.FormatProfile("OnUpdate")
        end)
    dataForm:AddStack(
        "PinRefresh ms/s", function()
            return MapRadar.FormatProfile("PinRefresh")
        end)
    dataForm:AddStack(
        "PinCheck ms/s", function()
            return MapRadar.FormatProfile("PinCheck")
        end)
    dataForm:AddStack(
        "EdgeStack ms/s", function()
            return MapRadar.FormatProfile("EdgeStack")
        end)
    dataForm:AddStack(
        "Calibrator ms/s", function()
            return MapRadar.FormatProfile("Calibrator")
        end)
end

local function countNewPin()
    AnalyzerData.pinCreateCount = AnalyzerData.pinCreateCount + 1
end

local function countRemovedPin()
    AnalyzerData.pinRemoveCount = AnalyzerData.pinRemoveCount + 1
end

local function countUpdatedPin()
    AnalyzerData.pinUpdateCount = AnalyzerData.pinUpdateCount + 1
end

local function countCorruptedPin()
    AnalyzerData.pinCorruptedCount = AnalyzerData.pinCorruptedCount + 1
end

local function resetCounters()
    AnalyzerData.pinCreateCount = 0
    AnalyzerData.pinRemoveCount = 0
    AnalyzerData.pinUpdateCount = 0
    AnalyzerData.pinCorruptedCount = 0

    -- Reset profiling so totalMs reads as CPU-ms per second
    MapRadar.ResetProfile("OnUpdate")
    MapRadar.ResetProfile("PinRefresh")
    MapRadar.ResetProfile("PinCheck")
    MapRadar.ResetProfile("EdgeStack")
    MapRadar.ResetProfile("Calibrator")
end

-- The update counter runs on every pin update of every draw tick, so counters are only
-- registered while the analyzer is shown
local isCounting = false
local function SetCounting(isEnabled)
    if isEnabled == isCounting then
        return
    end
    isCounting = isEnabled

    -- The pins only fire their callbacks while they're counted (MapRadarPinBase.lua, which loads after this file)
    MapRadarPinBase.SetPinCallbacksEnabled(isEnabled)

    if isEnabled then
        -- Start from zero, so the first reading isn't everything left over from the last time it was shown
        resetCounters()
        CALLBACK_MANAGER:RegisterCallback("OnMapRadar_NewPin", countNewPin)
        CALLBACK_MANAGER:RegisterCallback("OnMapRadar_RemovePin", countRemovedPin)
        CALLBACK_MANAGER:RegisterCallback("OnMapRadar_UpdatePin", countUpdatedPin)
        CALLBACK_MANAGER:RegisterCallback("MapRadar_CorruptedPin", countCorruptedPin)
    else
        CALLBACK_MANAGER:UnregisterCallback("OnMapRadar_NewPin", countNewPin)
        CALLBACK_MANAGER:UnregisterCallback("OnMapRadar_RemovePin", countRemovedPin)
        CALLBACK_MANAGER:UnregisterCallback("OnMapRadar_UpdatePin", countUpdatedPin)
        CALLBACK_MANAGER:UnregisterCallback("MapRadar_CorruptedPin", countCorruptedPin)
    end
end

local function MapRadar_InitInvokeAnalyzer()
    CreateInvokeAnalyzerDataForm()
    d("InvokeAnalyzer enabled")
end

local function EnableOrDisableAnalyzer()
    if MapRadar.config.showAnalyzer and dataForm == nil then
        MapRadar_InitInvokeAnalyzer()
    end

    if dataForm ~= nil then
        dataForm:SetHidden(not MapRadar.config.showAnalyzer)
    end

    SetCounting(MapRadar.config.showAnalyzer)

    if MapRadar.config.showAnalyzer then
        EVENT_MANAGER:RegisterForUpdate(
            "MapRadar_AnalyzerReader", 1000, function()

                if not MapRadar.config.showAnalyzer then
                    return
                end

                dataForm:Update()
                resetCounters()

                --[[
            local mapScrollHidden = MapRadar.getStrVal(ZO_WorldMapScroll:IsHidden())
            local navOverlayShowing = MapRadar.getStrVal(WORLD_MAP_AUTO_NAVIGATION_OVERLAY_FRAGMENT:IsShowing())
            local worldmapShowing = MapRadar.getStrVal(SCENE_MANAGER:IsShowing("worldMap"))
    
            MapRadar.debugDebounce("Scroll hidden: <<1>>,  NavOverlay: <<2>>,  WorldMap: <<3>>", mapScrollHidden, navOverlayShowing, worldmapShowing)
    --]]
            end)
    else
        EVENT_MANAGER:UnregisterForUpdate("MapRadar_AnalyzerReader")
    end
end

CALLBACK_MANAGER:RegisterCallback("OnMapRadarInitializing", EnableOrDisableAnalyzer)
CALLBACK_MANAGER:RegisterCallback("OnMapRadarSlashCommand", EnableOrDisableAnalyzer)
