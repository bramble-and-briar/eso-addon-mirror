MapRadar = {
    pinPool = ZO_ControlPool:New("PinTemplate", MapRadarContainer, "Pin"),
    pointerPool = ZO_ControlPool:New("PointerTemplate", MapRadarContainer, "Pointer"),
    pinLabelPool = ZO_ControlPool:New("LabelTemplate", MapRadarContainer, "Distance"),
    maxRadarDistance = 0, -- radar radius in UI units, icons further out stay on the edge (is set in setOverlayMode())
    pinSize = 0, -- positionLabel = {},
    activePins = {},
    customPinLayer = {},
    modeSettings = {},
    scale = 1, -- This meant to be used and scale param when measuring and calibrating pins on different zones
    value = function(valueOrMethod, ...)
        if type(valueOrMethod) == "function" then
            -- MapRadar.debugDebounce("Execute method with params: <<1>>", MapRadar.getStrVal(...))
            return valueOrMethod(...)
        else
            return valueOrMethod
        end
    end, -- ==================================================================================================
    -- Debug stuff
    showAllPins = false,
    showPinLoc = false,
    showPinNames = false,
    showPinParams = false,
    lastdebugMsg = "",
    getStrVal = function(obj)
        if obj == nil then
            return "nil"
        end
        return tostring(obj)
    end,
    tablelength = function(T)
        local count = 0
        for _ in pairs(T) do
            count = count + 1
        end
        return count
    end,
    listElements = function(obj)
        MapRadar.debug("-------------------------------------------------")
        for key, val in pairs(obj) do
            MapRadar.debug("<<1>>: <<2>>", key, MapRadar.getStrVal(val))
        end
    end
}

local MR = MapRadar

function MapRadar.debug(formatString, ...)
    if (not MR.config.showDebug) then
        return
    end

    d(zo_strformat(formatString, ...))
end

function MapRadar.debugDebounce(formatString, ...)
    if (not MR.config.showDebug) then
        return
    end
    local msg = zo_strformat(formatString, ...)

    if MapRadar.lastdebugMsg == msg then
        return
    end

    d(msg)

    MapRadar.lastdebugMsg = msg
end

local radarContainer = MapRadarContainer
local radarTexture = MapRadarContainerRadarTexture

-- Localize global objects for better performance
local isWorldMapShowing = ZO_WorldMap_IsWorldMapShowing -- keyboard "worldMap" and gamepad "gamepad_worldMap"
local getPlayerCameraHeading = GetPlayerCameraHeading
local getMapPlayerPosition = GetMapPlayerPosition
local pinManager = ZO_WorldMap_GetPinManager()
local refreshMeterCoefficient -- set in initialize (MapRadarPinBase.lua loads after this file)
local trackTravel -- set in initialize
local updatePins -- set in initialize
local updateDirtyPins -- set in initialize

local UIWidth, UIHeight = GuiRoot:GetDimensions()
local playerPin = pinManager:GetPlayerPin()

-- World map pins that failed IsValidPin, remembered per pin object while its type and tag stay the same,
-- so the many pins the radar does not show are not checked again on every refresh. Cleared on settings
-- changes and every few seconds, since a pin's icon (which IsValidPin filters on) can change in place.
local REJECTED_PINS_LIFETIME = 25 -- pin refresh passes (~5 s)
local rejectedPinTypes, rejectedPinTags
local rejectedPinPasses = 0

local function clearRejectedPins()
    rejectedPinTypes = setmetatable({}, {__mode = "k"})
    rejectedPinTags = setmetatable({}, {__mode = "k"})
    rejectedPinPasses = 0
end
clearRejectedPins()

-- A shown pin stays valid until the settings change (every settings control and slash command fires MapRadar_Reset)
-- or its type or texture changes (mapPinIntegrityCheck marks it corrupted), so it's only checked again then
local isRecheckDue = false

-- Nothing is drawn while the radar is off screen (menus, dialogues, the world map: the container's fragment is only in
-- the hud scenes). The world map also shows other maps' pins in the pin manager, so pins must not be taken from it then
local function isRadarPaused()
    return radarContainer:IsHidden() or isWorldMapShowing()
end

-- https://esoapi.uesp.net/100031/src/ingame/map/mappin.lua.html
-- https://esodata.uesp.net/100025/src/ingame/map/worldmap.lua.html
local function registerMapPins()
    if isRadarPaused() then
        return
    end

    local pins = pinManager:GetActiveObjects()

    -- Dispose pins gone from the world map, changed (corrupted) or, after a settings change, no longer wanted
    local isRecheck = isRecheckDue
    isRecheckDue = false
    for k, radarPin in pairs(MR.activePins) do
        if pins[k] ~= radarPin.pin or radarPin.isCorrupted or isRecheck and not MapRadarPin:IsValidPin(radarPin.pin) then
            MR.activePins[k]:Dispose()
            MR.activePins[k] = nil
        end
    end

    local playerX, playerY = getMapPlayerPosition("player")
    local heading = getPlayerCameraHeading()
    refreshMeterCoefficient()

    rejectedPinPasses = rejectedPinPasses + 1
    if rejectedPinPasses > REJECTED_PINS_LIFETIME then
        clearRejectedPins()
    end

    -- Add new pins that did not exist
    for key, pin in pairs(pins) do
        if MR.activePins[key] == nil then
            local pinType = pin:GetPinType()
            local pinTag = pin.m_PinTag -- ZO_MapPin has no getter for it
            local rejectedType = rejectedPinTypes[pin]

            if rejectedType == nil or rejectedType ~= pinType or rejectedPinTags[pin] ~= pinTag then
                if not MapRadarPin:IsValidPin(pin) then
                    rejectedPinTypes[pin] = pinType
                    rejectedPinTags[pin] = pinTag
                elseif pin.normalizedX and pin.normalizedY then
                    local radarPin = MapRadarPin:New(pin, key)
                    radarPin:UpdatePin(playerX, playerY, heading, true)
                    MR.activePins[key] = radarPin
                end
            end
        end
    end

    -- Same icon on the same spot (e.g. added by several addons) is drawn once
    MapRadarPinBase.MarkDuplicates(MR.activePins)
end

-- ==================================================================================================
-- Mode change
local function setVisibilityForRadarTexture()
    local isHidden = MR.config.isOverlayMode or MR.config.radarSettings.hideRadarTexture
    radarTexture:SetHidden(isHidden)
end

local function setOverlayMode(flag)
    MR.playerPinTexture:ClearAnchors()

    if flag then
        MR.playerPinTexture:SetAnchor(CENTER, GuiRoot, BOTTOM, 0, -UIHeight * 0.4)
        MR.maxRadarDistance = UIHeight * 0.5
        MR.pinSize = 25
    else
        MR.playerPinTexture:SetAnchor(CENTER, MapRadarContainer, CENTER)
        MR.maxRadarDistance = 110
        MR.pinSize = 20
    end

    MR.config.isOverlayMode = flag

    if flag then
        MR.modeSettings = MR.config.overlaySettings
    else
        MR.modeSettings = MR.config.radarSettings
    end

    setVisibilityForRadarTexture()
    CALLBACK_MANAGER:FireCallbacks("MapRadar_Reset")
end

-- Exposed for SlashCommands.lua (the hotkey block below keeps using the local)
MR.setOverlayMode = setOverlayMode

local function updateOverlay()
    if MR.config.isOverlayMode then
        setOverlayMode(true)
    end
end

-- ==================================================================================================
-- Event handlers
local playerHeading, playerX, playerY = 0, 0, 0
local function mapUpdate()
    if isRadarPaused() then
        return
    end

    local px, py = getMapPlayerPosition("player")
    local heading = getPlayerCameraHeading()

    local hasTurned = playerHeading ~= heading
    local hasPlayerMoved = hasTurned or playerX ~= px or playerY ~= py
    playerHeading = heading
    playerX = px
    playerY = py

    if hasTurned then
        radarTexture:SetTextureRotation(-heading, 0.5, 0.5)
    end

    -- One coefficient lookup per tick, shared by all pins
    refreshMeterCoefficient()
    trackTravel(playerX, playerY)

    -- reposition pins
    for key, radarPin in pairs(MR.activePins) do
        radarPin:UpdatePin(playerX, playerY, heading, hasPlayerMoved)
    end

    if hasPlayerMoved then
        updatePins(MR.customPinLayer, playerX, playerY, heading)
    else
        -- Standing still: only pins easing to a new edge stacking offset or with changed duplicate state
        updateDirtyPins(playerX, playerY, heading)
    end
end

local function mapPinIntegrityCheck()
    if isRadarPaused() then
        return
    end

    for key, radarPin in pairs(MR.activePins) do
        if not radarPin:CheckIntegrity() then
            radarPin.isCorrupted = true
            CALLBACK_MANAGER:FireCallbacks("MapRadar_CorruptedPin")
        end
    end
end

local function stackEdgePins()
    if isRadarPaused() then
        return -- Pins are not repositioned while the radar is off screen
    end

    MapRadarPinBase.StackEdgePins()
end

-- ==================================================================================================
-- Init / Load

local function initialize(eventType, addonName)
    if addonName ~= "MapRadar" then
        return
    end
    EVENT_MANAGER:UnregisterForEvent("MapRadar", EVENT_ADD_ON_LOADED)

    CALLBACK_MANAGER:FireCallbacks("OnMapRadarInitializing")

    local playerPinTexture = CreateControl("$(parent)PlayerPin", MapRadarContainer, CT_TEXTURE)
    playerPinTexture:SetTexture("EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds")
    playerPinTexture:SetDimensions(20, 20)
    playerPinTexture:SetAlpha(0.5)
    MR.playerPinTexture = playerPinTexture

    -- Set mode to radar from start (should be saved to variables later)
    setOverlayMode(MR.config.isOverlayMode)

    local fragment = ZO_SimpleSceneFragment:New(MapRadarContainer)
    SCENE_MANAGER:GetScene("hudui"):AddFragment(fragment)
    SCENE_MANAGER:GetScene("hud"):AddFragment(fragment)

    refreshMeterCoefficient = MapRadarPinBase.RefreshMeterCoefficient
    trackTravel = MapRadarPinBase.TrackTravel
    updatePins = MapRadarPinBase.UpdatePins
    updateDirtyPins = MapRadarPinBase.UpdateDirtyPins

    EVENT_MANAGER:RegisterForUpdate("MapRadar_OnUpdate", 30, MR.Profile("OnUpdate", mapUpdate))
    EVENT_MANAGER:RegisterForUpdate("MapRadar_PinRefresh", 200, MR.Profile("PinRefresh", registerMapPins))
    EVENT_MANAGER:RegisterForUpdate("MapRadar_PinCheck", 300, MR.Profile("PinCheck", mapPinIntegrityCheck))
    EVENT_MANAGER:RegisterForUpdate("MapRadar_EdgeStack", 200, MR.Profile("EdgeStack", stackEdgePins))

    -- HarvestMap's own zone/map events do the first load
    local loadedHarvestSettings = MR.modeSettings.showHarvestMap and MR.modeSettings or false

    CALLBACK_MANAGER:RegisterCallback(
        "MapRadar_Reset",
        function()
            playerHeading = 0

            -- Settings may have changed which world map pins are valid
            clearRejectedPins()
            isRecheckDue = true

            -- Rebuilding HarvestMap pins is expensive and slider drags reset on every step,
            -- so only do it when they are switched on or off or the mode changes
            local harvestSettings = MR.modeSettings.showHarvestMap and MR.modeSettings or false
            if harvestSettings ~= loadedHarvestSettings then
                loadedHarvestSettings = harvestSettings
                MapRadar_LoadHarvestPins()
            end

            setVisibilityForRadarTexture()
        end
    )

    CALLBACK_MANAGER:FireCallbacks("OnMapRadarInitialized")
end

-- ==================================================================================================
-- Event subscription

-- Quest changes need no events of their own: registerMapPins runs every 200 ms and picks up added or removed quest
-- pins, a quest pin that moves is redrawn by MapRadarPin:UpdatePin, and one whose icon changes by mapPinIntegrityCheck

EVENT_MANAGER:RegisterForEvent(
    "MapRadar",
    EVENT_ALL_GUI_SCREENS_RESIZED,
    function()
        UIWidth, UIHeight = GuiRoot:GetDimensions()
        updateOverlay()
    end
)

EVENT_MANAGER:RegisterForEvent("MapRadar", EVENT_ADD_ON_LOADED, initialize)
-- ==================================================================================================
-- Key binding

local hotkeyDebouncer =
    MapRadarCommon.Debouncer:New(
    function(count)
        if count == 1 then
            return setOverlayMode(not MR.config.isOverlayMode)
        end

        if count == 2 then
            return MapRadar_toggleSettings()
        end

        if count == 3 then
            -- ZO_ActionBarAssignmentManager:SetCurrentHotbar(HOTBAR_CATEGORY_BACKUP)
            -- ZO_ActionBarAssignmentManager.hotbarProxy()

            -- local addonManager = GetAddOnManager()

            -- for i = 1, addonManager:GetNumAddOns() do
            --     local name, _, _, _, _, state = addonManager:GetAddOnInfo(i)
            --     if state == ADDON_STATE_ENABLED then
            --         MR.debug(name)
            --     end
            -- end

            local x, y = getMapPlayerPosition("player")
            PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT, MAP_TYPE_LOCATION_CENTERED, x, y)
        end
    end
)

ZO_CreateStringId("SI_BINDING_NAME_MAPRADAR_HOTKEY", "Hotkey")

-- Handler for configured hotkey
function MapRadar_Hotkey()
    hotkeyDebouncer:Invoke()
end

