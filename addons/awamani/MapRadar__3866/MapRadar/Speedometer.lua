local speedometer = nil
local getUnitRawWorldPosition = GetUnitRawWorldPosition
local getFrameTimeMilliseconds = GetFrameTimeMilliseconds

-- The previous reading; ms is nil until the first one after switching on
local data = {}
local shownText = nil

local function CreateSpeedometer()

    local speedPos = MapRadar.config.speedPosition
    speedometer = MapRadarCommon.CreateLabel("$(parent)speedLabel", MapRadarContainer, "")
    speedometer:SetAnchor(speedPos.point, GuiRoot, speedPos.relativePoint, speedPos.offsetX, speedPos.offsetY)
    speedometer:SetMouseEnabled(true)
    speedometer:SetMovable(true)

    speedometer:SetFont("$(BOLD_FONT)|28|outline")

    speedometer:SetHandler(
        "OnMoveStop", function()
            local _, point, _, relativePoint, offsetX, offsetY = speedometer:GetAnchor(0)
            MapRadar.config.speedPosition = {
                point = point,
                relativePoint = relativePoint,
                offsetX = offsetX,
                offsetY = offsetY
             }
        end)
end

local function MapRadar_InitSpeedometer()
    CreateSpeedometer()
end

local function EnableOrDisableSpeedometer()
    if (speedometer ~= nil and speedometer.SetHidden ~= nil) then
        speedometer:SetHidden(not MapRadar.config.showSpeedometer)
    end

    if MapRadar.config.showSpeedometer then
        -- Every /mr command and settings change comes here; only a new loop starts from scratch
        if not EVENT_MANAGER:UnregisterForUpdate("MapRadar_Speedometer") then
            data.ms = nil
        end
        EVENT_MANAGER:RegisterForUpdate(
            "MapRadar_Speedometer", 200, function()
                local zoneId, wx, wy, wz = getUnitRawWorldPosition("player")
                local ms = getFrameTimeMilliseconds()
                local mps = 0

                -- The interval is only a minimum, so divide by the real time; a zone change (a port) isn't speed
                if data.ms ~= nil and data.zoneId == zoneId and ms > data.ms then
                    local metres = zo_distance3D(data.wx, data.wy, data.wz, wx, wy, wz) / 100
                    mps = metres * 1000 / (ms - data.ms)
                end
                data.zoneId, data.wx, data.wy, data.wz, data.ms = zoneId, wx, wy, wz, ms

                local text = zo_strformat("<<1>> m/s", zo_roundToNearest(mps, 0.1))
                if text ~= shownText then
                    shownText = text
                    speedometer:SetText(text)
                end
            end)
    else
        EVENT_MANAGER:UnregisterForUpdate("MapRadar_Speedometer")
    end
end

local function MapRadar_ToggleSpeedometer()
    if MapRadar.config.showSpeedometer and speedometer == nil then
        MapRadar_InitSpeedometer()
    end

    EnableOrDisableSpeedometer()
end

CALLBACK_MANAGER:RegisterCallback(
    "OnMapRadarInitialized", function()
        MapRadar_ToggleSpeedometer()

    end)

CALLBACK_MANAGER:RegisterCallback("OnMapRadarSlashCommand", MapRadar_ToggleSpeedometer)
CALLBACK_MANAGER:RegisterCallback("MapRadar_Reset", MapRadar_ToggleSpeedometer)
