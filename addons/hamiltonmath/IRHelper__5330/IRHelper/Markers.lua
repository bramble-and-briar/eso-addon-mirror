-- Things drawn in the room itself: a CONE marker over the teammate Llothis is
-- coning, and (/irh show) each saved protector spot so you can check it.
local IRH = IRHelper
local Markers = {}
IRH.Markers = Markers

local win, controls, shown = nil, {}, false
local UPDATE = IRH.name .. "Markers"

local function Create(key)
    local icon = WINDOW_MANAGER:CreateControl(nil, win, CT_TEXTURE)
    icon:SetTexture(ZO_GetPlatformTargetMarkerIcon(TARGET_MARKER_TYPE_EIGHT))
    icon:Create3DRenderSpace()
    icon:Set3DLocalDimensions(1, 1) -- metres
    icon:Set3DRenderSpaceUsesDepthBuffer(false) -- visible through walls and Olms

    local label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    label:SetFont("$(BOLD_FONT)|72|thick-outline")
    label:SetDimensions(800, 90)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetText(string.upper(key) .. "  " .. IRH.SPOT_NAMES[key])
    label:Create3DRenderSpace()
    label:SetScale(0.01)
    label:Set3DRenderSpaceUsesDepthBuffer(false)

    controls[key] = { icon = icon, label = label }
    return controls[key]
end

-- runs while markers are shown: follow saved positions and face the camera
local function Update()
    local _, _, y = GetUnitRawWorldPosition("player")
    local heading = GetPlayerCameraHeading()
    for _, key in ipairs(IRH.SPOTS) do
        local s = IRH.sv.spots[key]
        if s then
            local c = controls[key] or Create(key)
            for control, height in pairs({ [c.icon] = 150, [c.label] = 260 }) do -- cm
                control:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(s.x, y + height, s.z))
                control:Set3DRenderSpaceOrientation(0, heading, 0)
                control:SetHidden(false)
            end
        end
    end
end

function Markers.Hide()
    if not shown then return end
    shown = false
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    for _, c in pairs(controls) do
        c.icon:SetHidden(true)
        c.label:SetHidden(true)
    end
end

-- distance and direction from where you stand, relative to the camera
local function Describe(s)
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    local dx, dz = s.x - px, s.z - pz
    local metres = math.sqrt(dx * dx + dz * dz) / 100
    if metres < 1 then return "you are standing on it" end
    local fx, fz = IRH.Forward(GetPlayerCameraHeading())
    local ahead, right = dx * fx + dz * fz, dz * fx - dx * fz
    local way
    if math.abs(ahead) >= math.abs(right) then way = ahead > 0 and "ahead" or "behind"
    else way = right > 0 and "right" or "left" end
    return string.format("%.1fm %s", metres, way)
end

function Markers.Toggle()
    if shown then Markers.Hide() d("[IRH] Spot markers off") return end
    for _, key in ipairs(IRH.SPOTS) do
        local s = IRH.sv.spots[key]
        d(string.format("[IRH] %s %s: %s", key, IRH.SPOT_NAMES[key], s and Describe(s) or "not saved"))
    end
    if not win then
        win = WINDOW_MANAGER:CreateTopLevelWindow("IRHelperMarkers")
    end
    shown = true
    Update()
    EVENT_MANAGER:RegisterForUpdate(UPDATE, 50, Update)
    d("[IRH] Markers on. To fix one: stand on the right place, /irh setspot <code>. /irh show hides them.")
end

---------------------------------------------------------------------------
-- CONE marker: follows the targeted teammate until the cone is over.
-- The idea comes from ExoY's Support Icon Extention; the code is our own.
---------------------------------------------------------------------------
local coneWin, coneLabel, coneTag
local CONE = IRH.name .. "Cone"

local function HideCone()
    EVENT_MANAGER:UnregisterForUpdate(CONE)
    coneLabel:SetHidden(true)
end

local function FollowCone()
    local S = IRH.S
    if IRH.Now() >= S.coneUntil or S.coneOnMe or IRH.sv.coneMarker == false
        or not IRH.Shows("llothis") or not DoesUnitExist(coneTag) then
        return HideCone()
    end
    local _, x, y, z = GetUnitRawWorldPosition(coneTag)
    coneLabel:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(x, y + 320, z)) -- cm
    coneLabel:Set3DRenderSpaceOrientation(0, GetPlayerCameraHeading(), 0)
    coneLabel:SetHidden(false)
end

function Markers.Cone(tag)
    if IRH.sv.coneMarker == false or not IRH.Shows("llothis") then return end
    if not coneWin then
        coneWin = WINDOW_MANAGER:CreateTopLevelWindow("IRHelperCone")
        coneLabel = WINDOW_MANAGER:CreateControl(nil, coneWin, CT_LABEL)
        coneLabel:SetFont("$(BOLD_FONT)|72|thick-outline")
        coneLabel:SetDimensions(400, 180)
        coneLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        coneLabel:SetColor(1, .2, .15)
        coneLabel:SetText("CONE")
        coneLabel:Create3DRenderSpace()
        coneLabel:SetScale(0.01)
        coneLabel:Set3DRenderSpaceUsesDepthBuffer(false)
    end
    coneTag = tag
    FollowCone()
    EVENT_MANAGER:RegisterForUpdate(CONE, 20, FollowCone)
end
