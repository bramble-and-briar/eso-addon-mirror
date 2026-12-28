-- Things drawn in the game world: the crown over the leader's head, and the arrow at the
-- player's feet that points to the crown, with the metres.
local PGU = PixelGroupUlt
local PI = math.pi
local EM = EVENT_MANAGER

-- A control in world space is measured in interface units. At a scale of 1/100 a size of 100 is one metre.
local UNIT = 100
local TEXT_PX = 4
local SMOOTH = 10         -- how fast the head crown follows late position updates

local window, crown, arrow, metres
local crownArt, arrowArt
local text
local smooth = {}

local function WorldControl(w, h)
    local c = WINDOW_MANAGER:CreateControl(nil, window, CT_CONTROL)
    c:SetSpace(SPACE_WORLD)
    c:SetDimensions(w, h)
    c:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    c:SetTransformNormalizedOriginPoint(.5, .5)
    c:SetScale(1 / UNIT)
    c:SetHidden(true)
    return c
end

local function FillWith(parent, file, w, h)
    local t = PGU.Texture(parent, file, 1)
    t:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    t:SetDimensions(w, h)
    return t
end

-- x, y, z are the game's world centimetres; y is up.
local function PutAt(control, x, y, z)
    local ox, _, oz = GuiRender3DPositionToWorldPosition(0, 0, 0)
    control:SetTransformOffset((x - ox) / 100, y / 100, (z - oz) / 100)
end

local function Position(tag)
    local zone, x, y, z = GetUnitRawWorldPosition(tag)
    if not zone or zone == 0 or (x == 0 and z == 0) then return nil end
    return zone, x, y, z
end

local function HideAll()
    crown:SetHidden(true)
    arrow:SetHidden(true)
    metres:SetHidden(true)
    smooth.x = nil
end

-- Late updates from far players arrive in steps, so the crown glides between them.
local function Follow(x, y, z)
    local s = smooth
    if not s.x or zo_distance3D(s.x, s.y, s.z, x, y, z) > 1500 then
        s.x, s.y, s.z = x, y, z
    else
        local k = zo_min(1, GetFrameDeltaTimeSeconds() * SMOOTH)
        s.x, s.y, s.z = s.x + (x - s.x) * k, s.y + (y - s.y) * k, s.z + (z - s.z) * k
    end
    return s.x, s.y, s.z
end

local function DrawCrown(x, y, z, distance, heading)
    local sv = PGU.sv
    local size = sv.headSize / 100
    -- Far away a fixed size shrinks to a dot, so it can grow past 20 metres.
    size = size * (1 + (zo_clamp(distance / 20, 1, 6) - 1) * sv.headGrowth / 100)
    PutAt(crown, x, y + sv.headHeight + (size - 1) * 35, z)
    crown:SetTransformRotation(0, heading, 0)
    crown:SetTransformScale(size)
    crown:SetAlpha(sv.headOpacity / 100)
    crown:SetHidden(false)
end

local function DrawArrow(px, py, pz, tx, tz, distance, heading)
    local sv, c = PGU.sv, PGU.sv.c
    local dx, dz = tx - px, tz - pz
    local flat = zo_sqrt(dx * dx + dz * dz)
    if distance < sv.arrowHide or flat < 1 then
        arrow:SetHidden(true)
        metres:SetHidden(true)
        return
    end
    dx, dz = dx / flat, dz / flat
    local size, alpha = sv.arrowSize / 100, sv.arrowOpacity / 100
    local y = py + sv.arrowHeight
    PutAt(arrow, px + dx * sv.arrowAway, y, pz + dz * sv.arrowAway)
    -- Laid flat, then turned so that the top of the picture faces the crown.
    arrow:SetTransformRotation(-PI / 2, math.atan2(-dx, -dz), 0)
    arrow:SetTransformScale(size)
    arrow:SetAlpha(alpha)
    local color = sv.arrowRange and (distance > sv.crownRange and c.far or c.near) or c.arrow
    arrowArt:SetColor(color[1], color[2], color[3], 1)
    arrow:SetHidden(false)

    metres:SetHidden(not sv.arrowMetres)
    if sv.arrowMetres then
        local out = sv.arrowAway + size * 50 + 30
        PutAt(metres, px + dx * out, y + 25, pz + dz * out)
        metres:SetTransformRotation(0, heading, 0)
        metres:SetTransformScale(sv.arrowTextSize / 100)
        metres:SetAlpha(alpha)
        text:Set(distance .. "m")
        text:Color(color)
    end
end

local function Update()
    local sv = PGU.sv
    if not (sv.headCrown or sv.arrow) or not (PGU.preview or PGU.worldOn) then return HideAll() end

    local zone, px, py, pz = Position("player")
    if not zone then return HideAll() end
    local heading = GetPlayerCameraHeading()
    local isCrown, x, y, z
    if PGU.preview then
        -- Example: a crown 18 metres ahead of the camera.
        x, y, z = px - zo_sin(heading) * 1800, py, pz - zo_cos(heading) * 1800
    else
        local tag = GetGroupLeaderUnitTag()
        if not IsUnitGrouped("player") or not tag or tag == "" or not IsUnitOnline(tag) then return HideAll() end
        local crownZone
        crownZone, x, y, z = Position(tag)
        if crownZone ~= zone then return HideAll() end
        isCrown = AreUnitsEqual(tag, "player")
    end
    local distance = zo_round(zo_distance3D(px, py, pz, x, y, z) / 100)

    if sv.headCrown and (not isCrown or sv.headSelf) then
        local cx, cy, cz = Follow(x, y, z)
        if isCrown then cx, cy, cz = px, py, pz end
        DrawCrown(cx, cy, cz, distance, heading)
    else
        crown:SetHidden(true)
        smooth.x = nil
    end

    if sv.arrow and not isCrown then
        DrawArrow(px, py, pz, x, z, distance, heading)
    else
        arrow:SetHidden(true)
        metres:SetHidden(true)
    end
end

function PGU.LayoutWorld()
    if not window then return end
    local k = PGU.sv.arrowStyle - 1
    local u, v = (k % 2) / 2, zo_floor(k / 2) / 2
    arrowArt:SetTextureCoords(u, u + .5, v, v + .5)
end

function PGU.InitWorld()
    window = WINDOW_MANAGER:CreateTopLevelWindow("PixelGroupUlt_World")
    window:SetMouseEnabled(false)
    window:SetDrawTier(DT_LOW)
    window:SetDrawLayer(DL_BACKGROUND)
    crown = WorldControl(100, 71)
    crownArt = FillWith(crown, "crown", 100, 71)
    arrow = WorldControl(100, 100)
    arrowArt = FillWith(arrow, "arrows", 100, 100)
    metres = WorldControl(200, 11 * TEXT_PX)
    text = PGU.NewText(metres, 2)
    text.scale = TEXT_PX
    text:Place(200 / TEXT_PX / 2, 2, .5)
    PGU.world = { crown = crown, arrow = arrow, metres = metres, text = text }
    PGU.LayoutWorld()

    local name = PGU.name .. "World"
    EM:RegisterForUpdate(name, 0, function()
        -- Runs every frame, so after an error it stops for good instead of failing forever.
        if not PGU.Try("Crown and arrow", Update) then
            EM:UnregisterForUpdate(name)
            HideAll()
        end
    end)
end
