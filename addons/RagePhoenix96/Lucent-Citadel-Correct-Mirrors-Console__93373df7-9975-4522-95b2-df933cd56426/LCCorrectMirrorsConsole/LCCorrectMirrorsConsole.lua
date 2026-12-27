local name = "LCCorrectMirrorsConsole"
local events = EVENT_MANAGER
local pins = {}
local root, showing, hooksInstalled

-- World coordinates in centimeters, clockwise from the south mirror.
-- Encounter health values and mirror locations cross-checked with CrutchAlerts by Kyzeragon.
local mirrors = {
    {149272, 22868, 90657}, -- 1 S
    {147477, 22869, 89756}, -- 2 SW
    {146628, 22867, 87851}, -- 3 W
    {147488, 22868, 86178}, -- 4 NW
    {149348, 22867, 85334}, -- 5 N
    {151041, 22864, 86169}, -- 6 NE
    {151956, 22867, 87950}, -- 7 E
    {151169, 22864, 89708}, -- 8 SE
}

local function InVeteranCitadel()
    return GetZoneId(GetUnitZoneIndex("player")) == 1478
        and GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN
end

local function CreatePins()
    root = WINDOW_MANAGER:CreateTopLevelWindow(name .. "HUD")
    root:SetHidden(true)
    local hud = ZO_HUDFadeSceneFragment:New(root, DEFAULT_SCENE_TRANSITION_TIME, 0)
    HUD_SCENE:AddFragment(hud)
    HUD_UI_SCENE:AddFragment(hud)

    for i = 1, #mirrors do
        local pin = WINDOW_MANAGER:CreateControl(name .. "Pin" .. i, root, CT_CONTROL)
        pin:SetHidden(true)
        pin:SetSpace(SPACE_WORLD)
        pin:SetAnchor(CENTER, GuiRoot, CENTER)
        pin:SetDimensions(100, 100)
        pin:SetTransformNormalizedOriginPoint(0.5, 0.5)
        pin:SetTransformScale(0.01)

        local badge = WINDOW_MANAGER:CreateControl(nil, pin, CT_BACKDROP)
        badge:SetAnchor(CENTER, pin, CENTER)
        badge:SetDimensions(76, 76)
        badge:SetCenterColor(0.28, 0.015, 0.025, 0.92)
        badge:SetEdgeColor(1, 0.76, 0.4, 1)
        badge:SetEdgeTexture("", 2, 2, 4, 0)
        badge:SetTransformNormalizedOriginPoint(0.5, 0.5)
        badge:SetTransformRotation(0, 0, math.pi / 4)

        local number = WINDOW_MANAGER:CreateControl(nil, pin, CT_LABEL)
        number:SetAnchor(CENTER, pin, CENTER)
        number:SetDimensions(100, 100)
        number:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        number:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        number:SetFont("$(GAMEPAD_BOLD_FONT)|64|thick-outline")
        number:SetColor(1, 1, 1, 1)
        number:SetText(tostring(i))
        pins[i] = pin
    end
end

local function FaceCamera()
    local x, y, z = GetCameraForward(SPACE_WORLD)
    local yaw = zo_atan2(x, z) - math.pi
    local pitch = zo_atan2(y, math.sqrt(x * x + z * z))
    for i = 1, #pins do
        pins[i]:SetTransformRotation(pitch, yaw, 0)
    end
end

-- Optional compatibility only. Leave other encounters and saved preferences alone.
local function AvoidDuplicates()
    local ca = CrutchAlerts
    if type(ca) ~= "table" or not ca.savedOptions or not ca.savedOptions.lucentcitadel then return end
    if type(ca.DisableIcon) ~= "function" or type(ca.DisableIconGroup) ~= "function" then return end
    for i = 1, 8 do ca.DisableIcon("OrphicNum" .. i) end
    ca.DisableIconGroup("OrphicDirections")
    ca.DisableIconGroup("OrphicDirectionsVet")
    if hooksInstalled or not ZO_PreHook then return end
    if type(ca.EnableIcon) ~= "function" or type(ca.EnableIconGroup) ~= "function" then return end
    ZO_PreHook(ca, "EnableIcon", function(id)
        return showing and type(id) == "string" and id:match("^OrphicNum[1-8]$") ~= nil
    end)
    ZO_PreHook(ca, "EnableIconGroup", function(id)
        return showing and (id == "OrphicDirections" or id == "OrphicDirectionsVet")
    end)
    hooksInstalled = true
end

local function Hide()
    if not showing then return end
    showing = false
    events:UnregisterForUpdate(name .. "Camera")
    for i = 1, #pins do pins[i]:SetHidden(true) end
end

local function Refresh()
    local _, health = GetUnitPower("boss1", COMBAT_MECHANIC_FLAGS_HEALTH)
    if (health ~= 65201356 and health ~= 97802032) or not InVeteranCitadel() then
        Hide()
        return
    end
    if showing then return end
    if not root then CreatePins() end
    for i, pos in ipairs(mirrors) do
        pins[i]:SetTransformOffset(WorldPositionToGuiRender3DPosition(pos[1], pos[2] + 75, pos[3]))
    end
    FaceCamera()
    for i = 1, #pins do pins[i]:SetHidden(false) end
    showing = true
    events:RegisterForUpdate(name .. "Camera", 33, FaceCamera)
    AvoidDuplicates()
end

local function Leave()
    events:UnregisterForEvent(name, EVENT_BOSSES_CHANGED)
    events:UnregisterForUpdate(name .. "Check")
    Hide()
end

local function Enter()
    Leave()
    if not InVeteranCitadel() then return end
    events:RegisterForEvent(name, EVENT_BOSSES_CHANGED, Refresh)
    -- Boss health can populate after the boss-change event or a reload.
    events:RegisterForUpdate(name .. "Check", 1000, Refresh)
    Refresh()
end

events:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, Enter)
events:RegisterForEvent(name, EVENT_ZONE_CHANGED, Enter)
events:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, Leave)
