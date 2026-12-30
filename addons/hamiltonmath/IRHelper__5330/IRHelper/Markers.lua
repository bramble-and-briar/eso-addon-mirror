-- /irh show : draws each saved protector spot in the room so you can check it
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
