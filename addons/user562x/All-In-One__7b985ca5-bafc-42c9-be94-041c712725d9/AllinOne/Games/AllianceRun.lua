local ME = AllinOne
local AR = {}
ME.AllianceRun = AR

--------------------------------------------------
-- Config
--------------------------------------------------
AR.defaults = {
    runBest = 0,
}

AR.moving = false

local SCENE_NAME   = ME.name .. "_AllianceRun"
local UPDATE_NAME  = ME.name .. "_AllianceRunTick"
local NAME         = ME.name .. "_Run"

local AREA_W       = ME.GameFrame.WORLD_W
local AREA_H       = ME.GameFrame.WORLD_H
local LIFE_SIZE    = 28

local HORIZON      = 230
local CAM_H        = 2.2
local CAM_BACK     = 3.2
local FOCAL        = 611
local CAM_FOLLOW   = 0.35
local Z_NEAR       = CAM_H * FOCAL / (AREA_H - HORIZON) - CAM_BACK
local DRAW_DIST    = 40
local SEGMENT      = 2
local NUM_STRIPES  = DRAW_DIST / SEGMENT + 2

local ROAD_HALF    = 1.5
local ROAD_W       = ROAD_HALF * 2
local LANE_LINE    = 0.03
local EDGE_LINE    = 0.06
local SIDE_REACH   = 40
local CORNER_R     = 2
local CORNER_STEPS = 8

local START_SPEED  = 9
local SPEED_UP     = 0.1
local MAX_SPEED    = 20
local LANE_SPEED   = 10
local JUMP_SPEED   = 6.5
local GRAVITY      = 20
local DIVE_SPEED   = 12
local SLIDE_TIME   = 0.6
local SHIELD_TIME  = 6
local SAFE_TIME    = 1.5
local TURN_TIME    = 0.9
local MIN_DEPTH    = 0.5
local ITEM_DEPTH   = 1.6
local CHASE_TIME   = 5
local CHASE_NEAR   = -0.12
local CHASE_FAR    = -1.7
local CHASE_SPEED  = 3
local CHASE_SIZE   = 0.45
local LIP_DEPTH    = 0.18
local MAX_STEP     = 0.05
local SUBSTEP      = 0.02
local PAUSE_TIME   = 1.4
local RESTART_WAIT = 0.6

local TURN_BEFORE  = 5
local FIRST_ROAD   = 70
local ROAD_MIN     = 45
local ROAD_MAX     = 85
local FIRST_ITEM   = 16
local CORNER_CLEAR = 9
local GAP_LENGTH   = 2.5
local GAPS_AFTER   = 250
local HIT_DEPTH    = 0.45
local HIT_WIDTH    = 0.7

local STAND_H      = 1.0
local SLIDE_H      = 0.4
local LOW_H        = 0.5
local HIGH_BOTTOM  = 0.42
local HIGH_TOP     = 0.92
local WALL_H       = 1.5

local PLAYER_SIZE  = 0.6
local COIN_SIZE    = 0.35
local POWER_SIZE   = 0.5
local COIN_HEIGHT  = 0.45

local COIN_POINTS  = 10
local POWER_POINTS = 50
local START_LIVES  = 3

local SKY_R, SKY_G, SKY_B       = 0.01, 0.01, 0.015
local SKY_TINT                  = { 0.7, 0.7, 0.8 }
local CLOUD_TINT                = { 0.5, 0.45, 0.65, 0.35 }
local ROAD_A                    = { 0.2, 0.24, 0.34 }
local ROAD_B                    = { 0.16, 0.19, 0.28 }
local LINE_R, LINE_G, LINE_B    = 0.3, 0.35, 0.48
local LIP_R, LIP_G, LIP_B       = 0.34, 0.4, 0.55
local METAL                     = { 0.78, 0.8, 0.86 }
local METAL_DARK                = { 0.48, 0.5, 0.56 }
local SPIKES                    = 4
local SPIKE_HALF                = 0.45

local FONT_HUD     = "$(GAMEPAD_BOLD_FONT)|32|soft-shadow-thick"
local FONT_MESSAGE = "$(GAMEPAD_BOLD_FONT)|40|soft-shadow-thick"

local ALLIANCES = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

local ALLIANCE_BADGES = {
    [ALLIANCE_ALDMERI_DOMINION]    = "EsoUI/Art/Stats/allianceBadge_aldmeri.dds",
    [ALLIANCE_EBONHEART_PACT]      = "EsoUI/Art/Stats/allianceBadge_ebonheart.dds",
    [ALLIANCE_DAGGERFALL_COVENANT] = "EsoUI/Art/Stats/allianceBadge_daggerfall.dds",
}

local ICON_COIN  = "/esoui/art/currency/gold_mipmap.dds"
local SKY_TEXTURE   = "EsoUI/Art/Champion/champion_sky.dds"
local CLOUD_TEXTURE = "EsoUI/Art/Champion/champion_sky_cloud1.dds"
local ICON_POWER = "/esoui/art/currency/alliancepoints.dds"

local LANES = { -1, 0, 1 }

local STATE_READY   = 1
local STATE_PLAYING = 2
local STATE_PAUSED  = 3
local STATE_OVER    = 4

local game = {
    state      = STATE_READY,
    score      = 0,
    bonus      = 0,
    lives      = START_LIVES,
    time       = 0,
    lastMs     = nil,
    overAt     = 0,
    resumeAt   = 0,
    afterPause = nil,
    newBest    = false,
    speed      = START_SPEED,
    distance   = 0,
    s          = 0,
    roadLen    = FIRST_ROAD,
    turnLeft   = false,
    turnRight  = false,
    turned     = false,
    yaw        = 0,
    yawFrom    = 0,
    turnFrom   = 0,
    turnOffset = 0,
    trail      = nil,
    turnStart  = 0,
    chaseEnd   = 0,
    chaseZ     = CHASE_FAR,
    shieldEnd  = 0,
    safeEnd    = 0,
    items      = {},
    player     = { x = 0, lane = 2, y = 0, vy = 0, slideEnd = 0 },
    stickX     = 0,
    stickY     = 0,
    heldX      = false,
    heldY      = false,
}

local pools = {}
local used = {}
local yawCos, yawSin = 1, 0

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return ME.savedVariables
end

local function Best()
    return tonumber(SV() and SV().runBest) or 0
end

local function AllianceIcon(alliance)
    return ALLIANCE_BADGES[alliance] or ZO_GetAllianceSymbolIcon(alliance) or ""
end

local function AllianceColor(alliance)
    local color = GetAllianceColor and GetAllianceColor(alliance)
    if color then return color:UnpackRGB() end
    return 1, 1, 1
end

local function AllianceHex(alliance)
    local color = GetAllianceColor and GetAllianceColor(alliance)
    if color and color.ToHex then return color:ToHex() end
    return "FFFFFF"
end

local function ButtonIcon(key)
    return ZO_Keybindings_GenerateIconKeyMarkup(key, 100) or ""
end

local function Enemies()
    local own = GetUnitAlliance("player")
    local list = {}
    for i = 1, #ALLIANCES do
        if ALLIANCES[i] ~= own then list[#list + 1] = ALLIANCES[i] end
    end
    if #list < 2 then list = { ALLIANCES[2], ALLIANCES[3] } end
    return list
end

local function ViewX()
    return game.player.x + game.turnOffset
end

local function Depth(x, z)
    if yawSin == 0 then return z + CAM_BACK end
    return (x - ViewX()) * yawSin + z * yawCos + CAM_BACK
end

local function Project(x, y, z)
    local px = ViewX()
    local rx, rz = x - px, z
    if yawSin ~= 0 then
        rx, rz = rx * yawCos - z * yawSin, rx * yawSin + z * yawCos
    end
    local scale = FOCAL / zo_max(rz + CAM_BACK, 0.05)
    return AREA_W / 2 + (rx + game.player.x * (1 - CAM_FOLLOW)) * scale, HORIZON + (CAM_H - y) * scale, scale
end

local function Clamp(v, low, high)
    if v < low then return low end
    if v > high then return high end
    return v
end

local function PlayerHeight()
    local player = game.player
    if player.slideEnd > game.time and player.y <= 0 then return SLIDE_H end
    return STAND_H
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function Solid(name, parent, level)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    c:SetEdgeTexture("", 1, 1, 1, 0)
    c:SetEdgeColor(0, 0, 0, 0)
    c:SetDrawLevel(level)
    return c
end

local function Layer(control, layer, level)
    control:SetDrawTier(DT_HIGH)
    control:SetDrawLayer(layer)
    control:SetDrawLevel(level)
    return control
end



local function NewLabel(name, parent, font)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    label:SetDrawLevel(110)
    return label
end

local function NewQuad(name, parent, level, r, g, b)
    local quad = WINDOW_MANAGER:CreateControl(name, parent, CT_POLYGON)
    quad:SetAnchorFill(parent)
    Layer(quad, DL_BACKGROUND, level)
    quad:SetCenterColor(r, g, b, 1)
    for _ = 1, 4 do quad:AddPoint(0, 0) end
    quad:SetHidden(true)
    return quad
end

local function Point(quad, index, x, y)
    quad:SetPoint(index, Clamp(x, -2, AREA_W + 2) / AREA_W, Clamp(y, -AREA_H, AREA_H * 2) / AREA_H)
end

local function PlaceTriangle(tri, ax, ay, bx, by, cx, cy, z, level, color)
    if Depth(ax, z) < ITEM_DEPTH or Depth(bx, z) < ITEM_DEPTH then
        tri:SetHidden(true)
        return
    end
    local x1, y1 = Project(ax, ay, z)
    local x2, y2 = Project(bx, by, z)
    local x3, y3 = Project(cx, cy, z)
    Point(tri, 1, x1, y1)
    Point(tri, 2, x2, y2)
    Point(tri, 3, x3, y3)
    tri:SetCenterColor(color[1], color[2], color[3], 1)
    tri:SetDrawLevel(level)
end

local trailMap = nil

local function GroundPoly(quad, x1, z1, x2, z2, x3, z3, x4, z4)
    if trailMap then
        x1, z1 = trailMap(x1, z1)
        x2, z2 = trailMap(x2, z2)
        x3, z3 = trailMap(x3, z3)
        x4, z4 = trailMap(x4, z4)
    end
    if Depth(x1, z1) < MIN_DEPTH or Depth(x2, z2) < MIN_DEPTH
        or Depth(x3, z3) < MIN_DEPTH or Depth(x4, z4) < MIN_DEPTH then
        if not quad:IsHidden() then quad:SetHidden(true) end
        return
    end
    local ax, ay = Project(x1, 0, z1)
    local bx, by = Project(x2, 0, z2)
    local cx, cy = Project(x3, 0, z3)
    local dx, dy = Project(x4, 0, z4)
    Point(quad, 1, ax, ay)
    Point(quad, 2, bx, by)
    Point(quad, 3, cx, cy)
    Point(quad, 4, dx, dy)
    quad:SetHidden(false)
end

local function GroundQuad(quad, xLeft, xRight, zNear, zFar)
    if Depth(xLeft, zNear) < MIN_DEPTH or Depth(xRight, zNear) < MIN_DEPTH
        or Depth(xLeft, zFar) < MIN_DEPTH or Depth(xRight, zFar) < MIN_DEPTH then
        if not quad:IsHidden() then quad:SetHidden(true) end
        return
    end
    local flx, fly = Project(xLeft, 0, zFar)
    local frx, fry = Project(xRight, 0, zFar)
    local nrx, nry = Project(xRight, 0, zNear)
    local nlx, nly = Project(xLeft, 0, zNear)
    Point(quad, 1, flx, fly)
    Point(quad, 2, frx, fry)
    Point(quad, 3, nrx, nry)
    Point(quad, 4, nlx, nly)
    quad:SetHidden(false)
end

local function Take(kind)
    used[kind] = (used[kind] or 0) + 1
    pools[kind] = pools[kind] or {}
    local pool = pools[kind]
    local item = pool[used[kind]]
    if not item then
        local name = NAME .. kind .. used[kind]
        local view = AR.view
        if kind == "coin" or kind == "power" or kind == "badge" then
            item = WINDOW_MANAGER:CreateControl(name, view, CT_TEXTURE)
            Layer(item, DL_CONTROLS, 10)
            if kind == "coin" then item:SetTexture(ICON_COIN) end
            if kind == "power" then item:SetTexture(ICON_POWER) end
        elseif kind == "spike" then
            item = WINDOW_MANAGER:CreateControl(name, view, CT_POLYGON)
            item:SetAnchorFill(view)
            Layer(item, DL_CONTROLS, 10)
            for _ = 1, 3 do item:AddPoint(0, 0) end
        elseif kind == "arm" then
            item = NewQuad(name, view, 9, 1, 1, 1)
        elseif kind == "armLine" then
            item = NewQuad(name, view, 10, 1, 1, 1)
        elseif kind == "gap" then
            item = NewQuad(name, view, 11, 0, 0, 0)
        elseif kind == "lip" then
            item = NewQuad(name, view, 12, LIP_R, LIP_G, LIP_B)
        else
            item = Layer(Solid(name, view, 10), DL_CONTROLS, 10)
        end
        pool[used[kind]] = item
    end
    item:SetHidden(false)
    return item
end

local function ReleaseAll()
    for kind, pool in pairs(pools) do
        for i = (used[kind] or 0) + 1, #pool do
            if not pool[i]:IsHidden() then pool[i]:SetHidden(true) end
        end
    end
end

local function PlaceBox(control, x1, x2, y1, y2, z, level)
    if Depth(x1, z) < ITEM_DEPTH or Depth(x2, z) < ITEM_DEPTH then
        control:SetHidden(true)
        return
    end
    local left, top = Project(x1, y2, z)
    local right, bottom = Project(x2, y1, z)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, AR.view, TOPLEFT, left, top)
    control:SetDimensions(zo_max(1, right - left), zo_max(1, bottom - top))
    control:SetDrawLevel(level)
end

local function PlaceIcon(control, x, y, z, size, level)
    if Depth(x, z) < ITEM_DEPTH then
        control:SetHidden(true)
        return
    end
    local cx, cy, scale = Project(x, y, z)
    local pixels = zo_max(2, size * scale)
    control:ClearAnchors()
    control:SetAnchor(CENTER, AR.view, TOPLEFT, cx, cy)
    control:SetDimensions(pixels, pixels)
    control:SetDrawLevel(level)
end

function AR:CreateScreen()
    if self.panel then return end
    local frame = ME.GameFrame:Create(NAME, { noSky = true })
    self.frame = frame
    self.panel = frame.panel
    local area = frame.area

    local view = WINDOW_MANAGER:CreateControl(NAME .. "View", area, CT_SCROLL)
    view:SetDimensions(AREA_W, AREA_H)
    view:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
    view:SetDrawLevel(2)
    self.view = view

    local skyBack = Layer(Solid(NAME .. "SkyBack", view, 1), DL_BACKGROUND, 1)
    skyBack:SetCenterColor(SKY_R, SKY_G, SKY_B, 1)
    skyBack:SetAnchorFill(view)

    local sky = Layer(WINDOW_MANAGER:CreateControl(NAME .. "Sky", view, CT_TEXTURE), DL_BACKGROUND, 2)
    sky:SetTexture(SKY_TEXTURE)
    sky:SetAddressMode(TEX_MODE_WRAP)
    sky:SetColor(SKY_TINT[1], SKY_TINT[2], SKY_TINT[3], 1)
    sky:SetAnchorFill(view)
    self.sky = sky

    local cloud = Layer(WINDOW_MANAGER:CreateControl(NAME .. "Cloud", view, CT_TEXTURE), DL_BACKGROUND, 3)
    cloud:SetTexture(CLOUD_TEXTURE)
    cloud:SetAddressMode(TEX_MODE_WRAP)
    cloud:SetBlendMode(TEX_BLEND_MODE_ADD)
    cloud:SetColor(CLOUD_TINT[1], CLOUD_TINT[2], CLOUD_TINT[3], CLOUD_TINT[4])
    cloud:SetAnchorFill(view)
    self.cloud = cloud

    self.stripes = {}
    for i = 1, NUM_STRIPES do
        self.stripes[i] = NewQuad(NAME .. "Stripe" .. i, view, 9, 1, 1, 1)
    end
    self.laneLines = {
        NewQuad(NAME .. "LaneLeft", view, 10, LINE_R, LINE_G, LINE_B),
        NewQuad(NAME .. "LaneRight", view, 10, LINE_R, LINE_G, LINE_B),
    }
    self.edgeLines = {
        NewQuad(NAME .. "EdgeLeft", view, 10, 1, 1, 1),
        NewQuad(NAME .. "EdgeRight", view, 10, 1, 1, 1),
    }

    local shadow = Layer(Solid(NAME .. "Shadow", view, 98), DL_CONTROLS, 98)
    shadow:SetCenterColor(0, 0, 0, 0.45)
    self.shadow = shadow

    local player = Layer(WINDOW_MANAGER:CreateControl(NAME .. "Player", view, CT_TEXTURE), DL_CONTROLS, 100)
    self.player = player

    self.chasers = {}
    for i = 1, 2 do
        self.chasers[i] = Layer(WINDOW_MANAGER:CreateControl(NAME .. "Chaser" .. i, view, CT_TEXTURE), DL_CONTROLS, 102)
        self.chasers[i]:SetHidden(true)
    end

    self.scoreLabel = frame.center
    self.titleLabel = frame.title
    self.bestLabel = frame.right

    self.livesLabel = Layer(NewLabel(NAME .. "Lives", area, FONT_HUD), DL_OVERLAY, 112)
    self.livesLabel:SetAnchor(TOPLEFT, area, TOPLEFT, 24, 16)

    self.distanceLabel = Layer(NewLabel(NAME .. "Distance", area, FONT_HUD), DL_OVERLAY, 112)
    self.distanceLabel:SetAnchor(TOPRIGHT, area, TOPRIGHT, -24, 16)

    self.messageLabel = NewLabel(NAME .. "Message", area, FONT_MESSAGE)
    self.messageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetAnchor(CENTER, view, TOPLEFT, AREA_W / 2, HORIZON - 40)
    Layer(self.messageLabel, DL_OVERLAY, 112)

    local shade = Layer(Solid(NAME .. "Shade", area, 111), DL_OVERLAY, 111)
    shade:SetCenterColor(0, 0, 0, 0.75)
    shade:SetAnchor(TOPLEFT, self.messageLabel, TOPLEFT, -30, -16)
    shade:SetAnchor(BOTTOMRIGHT, self.messageLabel, BOTTOMRIGHT, 30, 16)
    self.shade = shade
end

function AR:ApplyAlliances()
    local own = GetUnitAlliance("player")
    self.own = own
    self.enemies = Enemies()
    self.ownR, self.ownG, self.ownB = AllianceColor(own)
    self.player:SetTexture(AllianceIcon(own))
    for i = 1, #self.edgeLines do self.edgeLines[i]:SetCenterColor(self.ownR, self.ownG, self.ownB, 1) end
    for i = 1, #self.chasers do
        local alliance = self.enemies[i] or self.enemies[1]
        self.chasers[i]:SetTexture(AllianceIcon(alliance))
        self.chasers[i]:SetColor(AllianceColor(alliance))
    end
    self.titleLabel:SetText(ME:Accent("Alliance Run"))
end

--------------------------------------------------
-- Road
--------------------------------------------------
local function AddItem(kind, s, lane, extra)
    local item = { kind = kind, s = s, lane = lane, x = lane and LANES[lane] or 0, taken = false }
    if extra then
        for k, v in pairs(extra) do item[k] = v end
    end
    game.items[#game.items + 1] = item
    return item
end

local function PickLanes(count)
    local lanes = { 1, 2, 3 }
    for i = 3, 2, -1 do
        local j = math.random(1, i)
        lanes[i], lanes[j] = lanes[j], lanes[i]
    end
    local picked = {}
    for i = 1, count do picked[lanes[i]] = true end
    return picked
end

local function AddCoins(s, lane, count)
    for i = 0, count - 1 do AddItem("coin", s + i * 1.5, lane) end
end

function AR:BuildRoad(length)
    game.items = {}
    game.s = 0
    game.roadLen = length
    game.turned = false
    local kind = math.random(1, 3)
    game.turnLeft = kind ~= 2
    game.turnRight = kind ~= 1

    local s = FIRST_ITEM
    local stop = length - CORNER_CLEAR
    while s < stop do
        local roll = math.random()
        if roll < 0.2 then
            AddCoins(s, math.random(1, 3), 5)
            s = s + 6
        elseif roll < 0.4 then
            local lanes = PickLanes(math.random(1, 3))
            for lane = 1, 3 do
                if lanes[lane] then AddItem("low", s, lane) end
            end
            if not lanes[2] then AddCoins(s - 3, 2, 3) end
        elseif roll < 0.58 then
            local lanes = PickLanes(math.random(1, 3))
            local alliance = self.enemies[math.random(1, #self.enemies)]
            for lane = 1, 3 do
                if lanes[lane] then AddItem("high", s, lane, { alliance = alliance }) end
            end
        elseif roll < 0.8 then
            local lanes = PickLanes(math.random(1, 2))
            for lane = 1, 3 do
                if lanes[lane] then
                    AddItem("wall", s, lane, { alliance = self.enemies[math.random(1, #self.enemies)] })
                else
                    AddItem("coin", s, lane)
                end
            end
        elseif roll < 0.92 and game.distance + s > GAPS_AFTER then
            AddItem("gap", s, nil, { length = GAP_LENGTH })
            s = s + GAP_LENGTH
        elseif roll < 0.97 then
            AddCoins(s, math.random(1, 3), 4)
        else
            AddItem("power", s, math.random(1, 3))
        end
        s = s + 7 + math.random() * 4 + game.speed * 0.3
    end
end

function AR:NewRoad(direction, offset)
    local length = ROAD_MIN + math.random() * (ROAD_MAX - ROAD_MIN)
    self:BuildRoad(length)
    if direction then
        game.yawFrom = -direction * math.pi / 2
        game.yaw = game.yawFrom
        game.turnStart = game.time
        game.turnFrom = direction * (offset or 0)
        game.turnOffset = game.turnFrom
    else
        game.yaw = 0
        game.turnFrom = 0
        game.turnOffset = 0
        game.trail = nil
    end
    local player = game.player
    player.lane = 2
    player.x = 0
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
function AR:ArmLine(x1, x2, z1, z2, r, g, b)
    local zNear, zFar = z1, zo_min(z2, DRAW_DIST)
    if zNear >= zFar then return end
    local quad = Take("armLine")
    quad:SetCenterColor(r or 1, g or 1, b or 1, 1)
    GroundQuad(quad, x1, x2, zNear, zFar)
end

function AR:CurveBand(side, cornerZ, r1, r2, kind, color, step)
    local cx, cz = side * (ROAD_HALF + CORNER_R), cornerZ - CORNER_R
    local a1, a2 = (step - 1) / CORNER_STEPS * math.pi / 2, step / CORNER_STEPS * math.pi / 2
    local c1, s1, c2, s2 = math.cos(a1), math.sin(a1), math.cos(a2), math.sin(a2)
    local quad = Take(kind)
    quad:SetCenterColor(color[1], color[2], color[3], 1)
    GroundPoly(quad,
        cx - side * c1 * r1, cz + s1 * r1,
        cx - side * c2 * r1, cz + s2 * r1,
        cx - side * c2 * r2, cz + s2 * r2,
        cx - side * c1 * r2, cz + s1 * r2)
end

function AR:DrawCurve(side, cornerZ)
    local own = { self.ownR, self.ownG, self.ownB }
    local line = { LINE_R, LINE_G, LINE_B }
    local inner, outer = CORNER_R, CORNER_R + ROAD_W
    for step = 1, CORNER_STEPS do
        local color = step % 2 == 0 and ROAD_A or ROAD_B
        self:CurveBand(side, cornerZ, inner, outer, "arm", color, step)
        self:CurveBand(side, cornerZ, inner, inner + EDGE_LINE, "armLine", own, step)
        self:CurveBand(side, cornerZ, outer - EDGE_LINE, outer, "armLine", own, step)
        self:CurveBand(side, cornerZ, inner + 1 - LANE_LINE, inner + 1 + LANE_LINE, "armLine", line, step)
        self:CurveBand(side, cornerZ, inner + 2 - LANE_LINE, inner + 2 + LANE_LINE, "armLine", line, step)
    end
end

function AR:DrawArm(side, cornerZ)
    local zNear = zo_max(cornerZ, Z_NEAR)
    local zFar = zo_min(cornerZ + ROAD_W, DRAW_DIST)
    if zNear >= zFar then return end
    local x = ROAD_HALF + CORNER_R
    while x < SIDE_REACH do
        local index = zo_floor(x / SEGMENT)
        local stop = zo_min((index + 1) * SEGMENT, SIDE_REACH)
        local color = index % 2 == 0 and ROAD_A or ROAD_B
        local quad = Take("arm")
        quad:SetCenterColor(color[1], color[2], color[3], 1)
        if side > 0 then
            GroundQuad(quad, x, stop, zNear, zFar)
        else
            GroundQuad(quad, -stop, -x, zNear, zFar)
        end
        x = stop
    end
    local inner, outer = ROAD_HALF + CORNER_R, SIDE_REACH
    if side < 0 then inner, outer = -SIDE_REACH, -ROAD_HALF - CORNER_R end
    local middle = cornerZ + ROAD_HALF
    self:ArmLine(inner, outer, cornerZ, cornerZ + EDGE_LINE, self.ownR, self.ownG, self.ownB)
    self:ArmLine(inner, outer, cornerZ + ROAD_W - EDGE_LINE, cornerZ + ROAD_W, self.ownR, self.ownG, self.ownB)
    self:ArmLine(inner, outer, middle - 0.5 - LANE_LINE, middle - 0.5 + LANE_LINE, LINE_R, LINE_G, LINE_B)
    self:ArmLine(inner, outer, middle + 0.5 - LANE_LINE, middle + 0.5 + LANE_LINE, LINE_R, LINE_G, LINE_B)
end

local TRAIL_BACK = 30

function AR:DrawTrail()
    local trail = game.trail
    if not trail then return end
    if game.s > ROAD_W + CORNER_R * 2 + CAM_BACK + 2 then
        game.trail = nil
        return
    end
    local side, corner, px = trail.side, trail.corner, trail.px
    trailMap = function(x, z)
        return -side * (z - (corner + ROAD_HALF)), side * (x - px) - game.s
    end
    local own = { self.ownR, self.ownG, self.ownB }
    local line = { LINE_R, LINE_G, LINE_B }
    local top = corner - CORNER_R
    local z = top
    local index = 0
    while z > top - TRAIL_BACK do
        local low = z - SEGMENT
        local color = index % 2 == 0 and ROAD_A or ROAD_B
        local quad = Take("arm")
        quad:SetCenterColor(color[1], color[2], color[3], 1)
        GroundPoly(quad, -ROAD_HALF, low, ROAD_HALF, low, ROAD_HALF, z, -ROAD_HALF, z)
        z = low
        index = index + 1
    end
    local bottom = top - TRAIL_BACK
    local function Strip(x1, x2, color)
        local quad = Take("armLine")
        quad:SetCenterColor(color[1], color[2], color[3], 1)
        GroundPoly(quad, x1, bottom, x2, bottom, x2, top, x1, top)
    end
    Strip(-ROAD_HALF, -ROAD_HALF + EDGE_LINE, own)
    Strip(ROAD_HALF - EDGE_LINE, ROAD_HALF, own)
    Strip(-0.5 - LANE_LINE, -0.5 + LANE_LINE, line)
    Strip(0.5 - LANE_LINE, 0.5 + LANE_LINE, line)
    self:DrawCurve(side, corner)
    trailMap = nil
end

function AR:DrawRoad()
    local s = game.s
    local cornerZ = game.roadLen - s
    local roadEnd = zo_min(DRAW_DIST, cornerZ - CORNER_R)
    local roadStart = game.trail and zo_max(Z_NEAR, game.trail.start - s) or Z_NEAR
    local first = zo_floor((s + Z_NEAR) / SEGMENT)
    for i = 1, NUM_STRIPES do
        local index = first + i - 1
        local zNear = zo_max(index * SEGMENT - s, roadStart)
        local zFar = zo_min(index * SEGMENT - s + SEGMENT, roadEnd)
        local quad = self.stripes[i]
        if zNear >= zFar then
            if not quad:IsHidden() then quad:SetHidden(true) end
        else
            local color = index % 2 == 0 and ROAD_A or ROAD_B
            quad:SetCenterColor(color[1], color[2], color[3], 1)
            GroundQuad(quad, -ROAD_HALF, ROAD_HALF, zNear, zFar)
        end
    end

    if cornerZ - CORNER_R < DRAW_DIST then
        if game.turnLeft then
            self:DrawCurve(-1, cornerZ)
            self:DrawArm(-1, cornerZ)
        end
        if game.turnRight then
            self:DrawCurve(1, cornerZ)
            self:DrawArm(1, cornerZ)
        end
    end

    local lineEnd = zo_min(DRAW_DIST, cornerZ - CORNER_R)
    if lineEnd > roadStart then
        GroundQuad(self.laneLines[1], -0.5 - LANE_LINE, -0.5 + LANE_LINE, roadStart, lineEnd)
        GroundQuad(self.laneLines[2], 0.5 - LANE_LINE, 0.5 + LANE_LINE, roadStart, lineEnd)
        GroundQuad(self.edgeLines[1], -ROAD_HALF, -ROAD_HALF + EDGE_LINE, roadStart, lineEnd)
        GroundQuad(self.edgeLines[2], ROAD_HALF - EDGE_LINE, ROAD_HALF, roadStart, lineEnd)
    else
        for i = 1, 2 do
            self.laneLines[i]:SetHidden(true)
            self.edgeLines[i]:SetHidden(true)
        end
    end
end

local function DepthLevel(z)
    return 10 + zo_floor((DRAW_DIST - z) * 2)
end

function AR:DrawItems()
    local s = game.s
    local items = game.items
    local pulse = 1 + math.sin(game.time * 6) * 0.12
    for i = 1, #items do
        local item = items[i]
        local z = item.s - s
        if not item.taken and z + (item.length or 0) > Z_NEAR - 1 and z < DRAW_DIST then
            local kind = item.kind
            local level = DepthLevel(z)
            if kind == "coin" then
                PlaceIcon(Take("coin"), item.x, COIN_HEIGHT, z, COIN_SIZE, level)
            elseif kind == "power" then
                PlaceIcon(Take("power"), item.x, COIN_HEIGHT + 0.1, z, POWER_SIZE * pulse, level)
            elseif kind == "low" then
                local base = Take("box")
                base:SetCenterColor(METAL_DARK[1] * 0.6, METAL_DARK[2] * 0.6, METAL_DARK[3] * 0.6, 1)
                PlaceBox(base, item.x - SPIKE_HALF, item.x + SPIKE_HALF, 0, 0.06, z, level + 1)
                local width = SPIKE_HALF * 2 / SPIKES
                for n = 1, SPIKES do
                    local left = item.x - SPIKE_HALF + (n - 1) * width
                    local mid = left + width / 2
                    PlaceTriangle(Take("spike"), left, 0, mid, 0, mid, LOW_H, z, level, METAL)
                    PlaceTriangle(Take("spike"), mid, 0, left + width, 0, mid, LOW_H, z, level, METAL_DARK)
                end
            elseif kind == "high" then
                local r, g, b = AllianceColor(item.alliance)
                local postLeft = Take("box")
                postLeft:SetCenterColor(METAL[1], METAL[2], METAL[3], 1)
                PlaceBox(postLeft, item.x - 0.47, item.x - 0.4, 0, HIGH_TOP, z, level)
                local postRight = Take("box")
                postRight:SetCenterColor(METAL[1], METAL[2], METAL[3], 1)
                PlaceBox(postRight, item.x + 0.4, item.x + 0.47, 0, HIGH_TOP, z, level)
                local bar = Take("box")
                bar:SetCenterColor(r * 0.8, g * 0.8, b * 0.8, 1)
                PlaceBox(bar, item.x - 0.47, item.x + 0.47, HIGH_BOTTOM, HIGH_TOP, z, level + 1)
                local badge = Take("badge")
                badge:SetTexture(AllianceIcon(item.alliance))
                badge:SetColor(0, 0, 0, 0.45)
                PlaceIcon(badge, item.x, (HIGH_BOTTOM + HIGH_TOP) / 2, z, 0.4, level + 2)
            elseif kind == "wall" then
                local r, g, b = AllianceColor(item.alliance)
                local pillar = Take("box")
                pillar:SetCenterColor(r * 0.4, g * 0.4, b * 0.4, 1)
                PlaceBox(pillar, item.x - 0.4, item.x + 0.4, 0, WALL_H, z, level)
                local badge = Take("badge")
                badge:SetTexture(AllianceIcon(item.alliance))
                badge:SetColor(r, g, b, 1)
                PlaceIcon(badge, item.x, WALL_H * 0.6, z, 0.6, level + 1)
            elseif kind == "gap" then
                local far = z + item.length
                GroundQuad(Take("gap"), -ROAD_HALF, ROAD_HALF, zo_max(z, Z_NEAR), zo_min(far, DRAW_DIST))
                if far - LIP_DEPTH > Z_NEAR and far < DRAW_DIST then
                    GroundQuad(Take("lip"), -ROAD_HALF, ROAD_HALF, zo_max(far - LIP_DEPTH, Z_NEAR), far)
                end
            end
        end
    end
end

function AR:DrawChasers()
    local z = game.chaseZ
    local visible = z > CHASE_FAR + 0.05
    local player = game.player
    for i = 1, #self.chasers do
        local chaser = self.chasers[i]
        if visible then
            local side = i == 1 and -1 or 1
            local bob = math.abs(math.sin(game.time * 11 + i)) * 0.12
            local cx, cy, scale = Project(ViewX() + side * 0.55, CHASE_SIZE / 2 + bob, z)
            local size = CHASE_SIZE * scale
            chaser:ClearAnchors()
            chaser:SetAnchor(CENTER, self.view, TOPLEFT, cx, cy)
            chaser:SetDimensions(size, size)
            if chaser:IsHidden() then chaser:SetHidden(false) end
        elseif not chaser:IsHidden() then
            chaser:SetHidden(true)
        end
    end
end

function AR:DrawSky()
    local drift = game.time * 0.004
    self.sky:SetTextureCoords(drift, drift + 2, 0, 0.86)
    local cloudDrift = game.time * 0.012
    self.cloud:SetTextureCoords(cloudDrift, cloudDrift + 1, 0, 1)
end

function AR:DrawPlayer()
    local player = game.player
    local height = PlayerHeight()
    local size = PLAYER_SIZE
    local cx, cy, scale = Project(ViewX(), player.y + size * height / 2, 0)
    local width = size * scale
    local tall = size * scale * height
    self.player:ClearAnchors()
    self.player:SetAnchor(CENTER, self.view, TOPLEFT, cx, cy)
    self.player:SetDimensions(width, tall)
    local shielded = game.shieldEnd > game.time
    local safe = game.safeEnd > game.time
    if (shielded or safe) and zo_floor(game.time * 8) % 2 == 0 then
        self.player:SetColor(1, 1, 1, safe and not shielded and 0.5 or 1)
    else
        self.player:SetColor(self.ownR, self.ownG, self.ownB, 1)
    end

    local sx, sy, sScale = Project(ViewX(), 0, 0)
    local shadowW = size * sScale * zo_max(0.4, 1 - player.y * 0.4)
    self.shadow:ClearAnchors()
    self.shadow:SetAnchor(CENTER, self.view, TOPLEFT, sx, sy)
    self.shadow:SetDimensions(shadowW, zo_max(4, shadowW * 0.18))
end

function AR:Draw()
    for kind in pairs(used) do used[kind] = 0 end
    yawCos, yawSin = math.cos(game.yaw), math.sin(game.yaw)
    if math.abs(yawSin) < 0.0001 then yawCos, yawSin = 1, 0 end
    self:DrawSky()
    self:DrawTrail()
    self:DrawRoad()
    self:DrawItems()
    ReleaseAll()
    self:DrawPlayer()
    self:DrawChasers()
end

function AR:RefreshScore()
    local meters = zo_floor(game.distance)
    game.score = meters + game.bonus
    local shown = game.state == STATE_READY and -1 or game.score
    if shown ~= self.shownScore then
        self.shownScore = shown
        self.scoreLabel:SetText(shown < 0 and "" or tostring(shown))
    end
    if meters ~= self.shownMeters then
        self.shownMeters = meters
        self.distanceLabel:SetText(meters .. " m")
    end
end

function AR:RefreshText()
    local state = game.state
    self:RefreshScore()
    ME.GameFrame:SetRight(self.frame, "Best: " .. Best())
    local lives = {}
    local own = AllianceIcon(self.own)
    for i = 1, game.lives do lives[i] = zo_iconFormatInheritColor(own, LIFE_SIZE, LIFE_SIZE) end
    self.livesLabel:SetText("Lives: |c" .. AllianceHex(self.own) .. table.concat(lives, " ") .. "|r")

    local message = ""
    if state == STATE_READY then
        message = ME:Stick() .. " Left or right changes lanes, and turns at corners.\n"
            .. "Up or " .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " jumps over spikes and gaps.\n"
            .. "Down or " .. ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " slides under banners.\n"
            .. zo_iconFormat(ICON_POWER, 36, 36) .. " makes you safe for a few seconds."
    elseif state == STATE_PAUSED then
        message = self.pauseText or ""
    elseif state == STATE_OVER then
        local lines = { "Game Over", "Score: " .. game.score .. "  ·  Best: " .. Best() }
        if game.newBest then lines[#lines + 1] = ME:Accent("New best!") end
        message = table.concat(lines, "\n")
    end
    self.messageLabel:SetText(message)
    self.shade:SetHidden(message == "")
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
end

--------------------------------------------------
-- Setup
--------------------------------------------------
function AR:Reset()
    game.state = STATE_READY
    game.bonus = 0
    game.lives = START_LIVES
    game.time = 0
    game.newBest = false
    game.speed = START_SPEED
    game.distance = 0
    game.yaw = 0
    game.turnOffset = 0
    game.turnFrom = 0
    game.trail = nil
    game.chaseEnd = 0
    game.chaseZ = CHASE_FAR
    game.shieldEnd = 0
    game.safeEnd = 0
    local player = game.player
    player.lane, player.x, player.y, player.vy, player.slideEnd = 2, 0, 0, 0, 0
    self:BuildRoad(FIRST_ROAD)
    self:Draw()
    self:RefreshText()
end

function AR:Start()
    if game.state == STATE_OVER then
        if ((GetFrameTimeMilliseconds() / 1000) - game.overAt) < RESTART_WAIT then return end
        self:Reset()
        return
    end
    if game.state == STATE_READY then
        game.state = STATE_PLAYING
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        self:RefreshText()
    end
end

function AR:Pause(text, after)
    game.state = STATE_PAUSED
    game.resumeAt = game.time + PAUSE_TIME
    game.afterPause = after
    self.pauseText = text
    self:RefreshText()
end

function AR:GameOver()
    game.state = STATE_OVER
    game.overAt = (GetFrameTimeMilliseconds() / 1000)
    self:RefreshScore()
    game.newBest = game.score > Best()
    if game.newBest then SV().runBest = game.score end
    self:RefreshText()
end

--------------------------------------------------
-- Actions
--------------------------------------------------
function AR:Jump()
    if game.state ~= STATE_PLAYING then
        self:Start()
        return
    end
    local player = game.player
    if player.y <= 0 then
        player.vy = JUMP_SPEED
        player.slideEnd = 0
        PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    end
end

function AR:Slide()
    if game.state ~= STATE_PLAYING then return end
    local player = game.player
    if player.y > 0 then
        player.vy = zo_min(player.vy, -DIVE_SPEED)
    end
    player.slideEnd = game.time + SLIDE_TIME
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
end

local function InTurnWindow()
    local cornerZ = game.roadLen - game.s
    return cornerZ <= TURN_BEFORE and not game.turned
end

function AR:Side(direction)
    if game.state ~= STATE_PLAYING then return end
    if InTurnWindow() and ((direction < 0 and game.turnLeft) or (direction > 0 and game.turnRight)) then
        game.turned = true
        local ahead = zo_max(0, game.roadLen - game.s)
        local px = game.player.x
        game.distance = game.distance + ahead
        self:NewRoad(direction, ahead + ROAD_HALF)
        game.trail = { side = direction, corner = ahead, px = px, start = ROAD_HALF + CORNER_R - direction * px }
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        return
    end
    local player = game.player
    player.lane = zo_max(1, zo_min(3, player.lane + direction))
end

--------------------------------------------------
-- Game
--------------------------------------------------
function AR:Crash(text, after)
    PlaySound(SOUNDS.NEGATIVE_CLICK)
    game.lives = game.lives - 1
    if game.lives <= 0 then
        self:GameOver()
        return
    end
    game.chaseEnd = 0
    self:Pause(text, function()
        if after then after() end
        game.chaseZ = CHASE_FAR
        game.safeEnd = game.time + SAFE_TIME
        local player = game.player
        player.y, player.vy, player.slideEnd = 0, 0, 0
    end)
end

function AR:ClearAhead(distance)
    local s = game.s
    for i = 1, #game.items do
        local item = game.items[i]
        if item.kind ~= "coin" and item.kind ~= "power" and item.s + (item.length or 0) > s - 1 and item.s < s + distance then
            item.taken = true
        end
    end
end

function AR:CheckItems()
    local player = game.player
    local s = game.s
    local height = PlayerHeight()
    local bottom, top = player.y, player.y + PLAYER_SIZE * height
    local safe = game.shieldEnd > game.time or game.safeEnd > game.time
    local items = game.items
    for i = 1, #items do
        local item = items[i]
        if not item.taken then
            local z = item.s - s
            local kind = item.kind
            if kind == "gap" then
                if z <= 0 and z + item.length >= 0 and bottom <= 0 then
                    if safe then
                        player.vy = JUMP_SPEED
                    else
                        item.taken = true
                        self:Crash("You fell!", function()
                            game.s = item.s + item.length + 1
                            AR:ClearAhead(10)
                        end)
                        return
                    end
                end
            elseif math.abs(z) <= HIT_DEPTH and math.abs(item.x - player.x) < HIT_WIDTH then
                if kind == "coin" then
                    item.taken = true
                    game.bonus = game.bonus + COIN_POINTS
                elseif kind == "power" then
                    item.taken = true
                    game.bonus = game.bonus + POWER_POINTS
                    game.shieldEnd = game.time + SHIELD_TIME
                    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
                elseif not safe and not item.brushed then
                    local hit = false
                    if kind == "low" then
                        hit = bottom < LOW_H
                    elseif kind == "high" then
                        hit = top > HIGH_BOTTOM
                    elseif kind == "wall" then
                        hit = true
                    end
                    if hit then
                        if item.lane ~= player.lane and math.abs(player.x - LANES[player.lane]) > 0.05 then
                            item.brushed = true
                            if game.chaseEnd > game.time then
                                self:Crash("Caught!", function() AR:ClearAhead(10) end)
                                return
                            end
                            game.chaseEnd = game.time + CHASE_TIME
                            PlaySound(SOUNDS.NEGATIVE_CLICK)
                        else
                            item.taken = true
                            self:Crash("Crashed!", function() AR:ClearAhead(10) end)
                            return
                        end
                    end
                end
            end
        end
    end
end

function AR:Update(dt)
    game.speed = zo_min(START_SPEED + game.time * SPEED_UP, MAX_SPEED)
    local move = game.speed * dt
    game.s = game.s + move * math.cos(game.yaw)
    game.distance = game.distance + move

    local player = game.player
    local targetX = LANES[player.lane]
    if player.x < targetX then
        player.x = zo_min(targetX, player.x + LANE_SPEED * dt)
    elseif player.x > targetX then
        player.x = zo_max(targetX, player.x - LANE_SPEED * dt)
    end

    if player.y > 0 or player.vy > 0 then
        player.vy = player.vy - GRAVITY * dt
        player.y = player.y + player.vy * dt
        if player.y <= 0 then
            player.y, player.vy = 0, 0
        end
    end

    if game.yaw ~= 0 then
        local t = (game.time - game.turnStart) / TURN_TIME
        if t >= 1 then
            game.yaw = 0
            game.turnOffset = 0
        else
            local ease = 1 - t * t * (3 - 2 * t)
            game.yaw = game.yawFrom * ease
            game.turnOffset = game.turnFrom * ease
        end
    end

    local chasing = game.chaseEnd > game.time
    local chaseTarget = chasing and CHASE_NEAR or CHASE_FAR
    if game.chaseZ < chaseTarget then
        game.chaseZ = zo_min(chaseTarget, game.chaseZ + CHASE_SPEED * dt)
    elseif game.chaseZ > chaseTarget then
        game.chaseZ = zo_max(chaseTarget, game.chaseZ - CHASE_SPEED * dt)
    end

    self:CheckItems()
    if game.state ~= STATE_PLAYING then return end

    if game.s > game.roadLen + ROAD_W * 0.6 and not game.turned then
        self:Crash("You missed the turn!", function()
            game.distance = game.distance - (game.s - game.roadLen)
            AR:NewRoad()
        end)
    end
end

function AR:Tick()
    local now = GetFrameTimeMilliseconds()
    local step = game.lastMs and zo_min((now - game.lastMs) / 1000, MAX_STEP) or 0
    game.lastMs = now
    if step <= 0 then return end

    if game.state == STATE_READY or game.state == STATE_OVER then return end

    if game.state == STATE_PAUSED then
        game.time = game.time + step
        if game.time >= game.resumeAt then
            local after = game.afterPause
            game.afterPause = nil
            game.state = STATE_PLAYING
            if after then after() end
            self:Draw()
            self:RefreshText()
        end
        return
    end

    local left = step
    while left > 0 and game.state == STATE_PLAYING do
        local dt = zo_min(left, SUBSTEP)
        left = left - dt
        game.time = game.time + dt
        self:Update(dt)
    end
    game.time = game.time + left
    self:Draw()
    self:RefreshScore()
end

--------------------------------------------------
-- Input
--------------------------------------------------
local STICK_PRESS   = 0.6
local STICK_RELEASE = 0.3

local input = {}

function input:UpdateDirectionalInput()
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    x, y = x or 0, y or 0
    if math.abs(x) >= STICK_PRESS and math.abs(x) >= math.abs(y) then
        if not game.heldX then
            game.heldX = true
            AR:Side(x > 0 and 1 or -1)
        end
    elseif math.abs(x) < STICK_RELEASE then
        game.heldX = false
    end
    if math.abs(y) >= STICK_PRESS and math.abs(y) > math.abs(x) then
        if not game.heldY then
            game.heldY = true
            if y > 0 then AR:Jump() else AR:Slide() end
        end
    elseif math.abs(y) < STICK_RELEASE then
        game.heldY = false
    end
end

--------------------------------------------------
-- Scene
--------------------------------------------------
AR.keybinds = {
    alignment = KEYBIND_STRIP_ALIGN_CENTER,
    {
        name     = function()
            if game.state == STATE_OVER then return "Play Again" end
            if game.state == STATE_READY then return "Start" end
            return "Jump"
        end,
        keybind  = "UI_SHORTCUT_PRIMARY",
        callback = function() AR:Jump() end,
    },
    {
        name     = "Slide",
        keybind  = "UI_SHORTCUT_SECONDARY",
        visible  = function() return game.state == STATE_PLAYING or game.state == STATE_PAUSED end,
        callback = function() AR:Slide() end,
    },
    {
        name     = "Quit",
        keybind  = "UI_SHORTCUT_NEGATIVE",
        callback = function()
            PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
            SCENE_MANAGER:HideCurrentScene()
        end,
    },
}

function AR:Scene()
    if self.scene then return self.scene end
    self:CreateScreen()
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(self.panel))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            AR:OnShowing()
        elseif newState == SCENE_HIDDEN then
            AR:OnHidden()
        end
    end)
    self.scene = scene
    return scene
end

function AR:OnShowing()
    self:ApplyAlliances()
    self:Reset()
    game.lastMs = nil
    game.heldX, game.heldY = false, false
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
    DIRECTIONAL_INPUT:Activate(input, self.panel)
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, function() AR:Tick() end)
end

function AR:OnHidden()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    DIRECTIONAL_INPUT:Deactivate(input)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
    if game.state == STATE_PLAYING or game.state == STATE_PAUSED then
        self:RefreshScore()
        if game.score > Best() then SV().runBest = game.score end
    end
    game.state = STATE_READY
    game.lastMs = nil
    game.items = {}
    self.moving = false
end

function AR:Play()
    if self.moving then return end
    self.moving = true
    self:Scene()
    SCENE_MANAGER:Push(SCENE_NAME)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function AR:SubmenuOption()
    return {
        type    = "submenu",
        name    = "Alliance Run",
        tooltip = function()
            return "Run down an endless road, dodging what the other alliances put in your way.\n"
                .. ME:Bullets({
                    "Every meter is 1 point and gold is 10",
                    "Jump over spikes and gaps, slide under banners and go around pillars",
                    "Turn at every corner or you run off the road",
                    "Clipping something while changing lanes brings the other alliances right behind you, and doing it again before they fall back gets you caught",
                    zo_iconFormat(ICON_POWER, 32, 32) .. " makes you safe for a few seconds",
                    "You have 3 lives, and you keep getting faster",
                })
                .. "\n\n" .. ME:TipGood("Best score: " .. Best()) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
        end,
        options = {
            {
                type       = "button",
                name       = "Play",
                buttonText = "Play",
                tooltip    = function()
                    return "Starts Alliance Run.\n" .. ME:Bullets({
                            ME:Stick() .. " Left or right changes lanes, and turns at corners",
                            "Up or " .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " jumps",
                            "Down or " .. ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " slides",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
                        }) .. "\n\n" .. ME:TipGood("Best score: " .. Best())
                end,
                func       = function() AR:Play() end,
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AR:ResetSkipKeys()
    return { "runBest" }
end

ME:RegisterFeature(AR)
