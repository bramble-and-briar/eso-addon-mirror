local ME = AllinOne
local GF = ME.GameFrame

--------------------------------------------------
-- Config
--------------------------------------------------
local G = ME.ArcadeGame:New("AllianceRun", {
    title         = "Alliance Run",
    bestKey       = "runBest",
    pressName     = "Jump",
    secondaryName = "Slide",
    messageY      = -150,
    frameOptions  = { noSky = true },
})

local AREA_W       = GF.WORLD_W
local AREA_H       = GF.WORLD_H

local HORIZON      = 230
local CAM_H        = 2.2
local CAM_BACK     = 3.2
local FOCAL        = 611
local CAM_FOLLOW   = 0.35
local CAM_TURN     = 12
local NEAR_CUT     = 0.4
local ITEM_DEPTH   = 1.2
local DRAW_DIST    = 40
local BEHIND       = 12
local SEGMENT      = 2

local ROAD_HALF    = 1.5
local LANE_LINE    = 0.03
local EDGE_LINE    = 0.06
local CORNER_R     = 4
local CORNER_MID   = CORNER_R + ROAD_HALF
local CORNER_STEPS = 9
local QUARTER      = math.pi / 2

local START_SPEED  = 9
local SPEED_UP     = 0.1
local MAX_SPEED    = 20
local CORNER_SPEED = 14
local PACE_CHANGE  = 25
local LANE_SPEED   = 10
local JUMP_SPEED   = 6.5
local GRAVITY      = 20
local DIVE_SPEED   = 12
local SLIDE_TIME   = 0.6
local SHIELD_TIME  = 6
local MAGNET_TIME  = 8
local MAGNET_REACH = 9
local SAFE_TIME    = 1.5
local SUBSTEP      = 0.02

local TURN_EARLY   = 0.65
local TURN_LATE    = 0.1
local FIRST_ROAD   = 65
local ROAD_MIN     = 45
local ROAD_MAX     = 85
local FIRST_ITEM   = 16
local GAP_LENGTH   = 2.5
local HOLES_AFTER  = 150
local GAPS_AFTER   = 250
local BALLS_AFTER  = 300
local BALL_SPEED   = 4
local BALL_REACH   = 22
local HIT_DEPTH    = 0.45
local HIT_WIDTH    = 0.7
local LIP_DEPTH    = 0.18

local SLIDE_H      = 0.4
local LOW_H        = 0.5
local HIGH_BOTTOM  = 0.42
local HIGH_TOP     = 0.92
local WALL_H       = 1.5
local BALL_SIZE    = 0.84

local PLAYER_SIZE  = 0.6
local COIN_SIZE    = 0.35
local POWER_SIZE   = 0.5
local COIN_HEIGHT  = 0.45

local CHASE_TIME   = 5
local CHASE_NEAR   = -0.12
local CHASE_FAR    = -1.7
local CHASE_SPEED  = 3
local CHASE_SIZE   = 0.45

local COIN_POINTS  = 10
local POWER_POINTS = 50
local START_LIVES  = 3
local GOLD_LIFE    = 50

local STICK_PRESS   = 0.6
local STICK_RELEASE = 0.3

local ROAD_A = { 0.2, 0.24, 0.34 }
local ROAD_B = { 0.16, 0.19, 0.28 }
local LINE   = { 0.3, 0.35, 0.48 }
local LIP    = { 0.34, 0.4, 0.55 }
local BLACK  = { 0, 0, 0 }
local METAL  = { 0.78, 0.8, 0.86 }

local SKY_TEXTURE   = "EsoUI/Art/Champion/champion_sky.dds"
local CLOUD_TEXTURE = "EsoUI/Art/Champion/champion_sky_cloud1.dds"

local LANES = { -1, 0, 1 }

local LEVEL_ROAD, LEVEL_LINE, LEVEL_GAP, LEVEL_LIP = 9, 10, 11, 12
local LEVEL_PLAYER = 200

local pools = {}
local used  = {}
local own   = { 1, 1, 1 }
local yawCos, yawSin = 1, 0
local camX, camZ = 0, 0
local shiftX = 0

--------------------------------------------------
-- Camera
--------------------------------------------------
local function ToCamera(x, z)
    local dx, dz = x - camX, z - camZ
    return dx * yawCos - dz * yawSin + shiftX, dx * yawSin + dz * yawCos + CAM_BACK
end

local Same = function(x, z) return x, z end

local function FromLastRoad(x, z)
    local side = G.trail.side
    return -side * (z - CORNER_MID), side * x - CORNER_MID
end

local nextSide = 1

local function FromCorner(x, z)
    return x, z + G.length
end

local function FromNextRoad(x, z)
    return nextSide * (z + CORNER_MID), G.length + CORNER_MID - nextSide * x
end

--------------------------------------------------
-- Shapes
--------------------------------------------------
local function Layer(control, layer, level)
    control:SetDrawTier(DT_HIGH)
    control:SetDrawLayer(layer)
    control:SetDrawLevel(level)
    control.level = level
    return control
end

local function SetLevel(control, level)
    if control.level ~= level then
        control.level = level
        control:SetDrawLevel(level)
    end
end

local function Take(kind)
    used[kind] = (used[kind] or 0) + 1
    local pool = pools[kind]
    if not pool then
        pool = {}
        pools[kind] = pool
    end
    local item = pool[used[kind]]
    if not item then
        local name = G.uiName .. kind .. used[kind]
        if kind == "poly" then
            item = Layer(WINDOW_MANAGER:CreateControl(name, G.view, CT_POLYGON), DL_BACKGROUND, LEVEL_ROAD)
            item:SetAnchorFill(G.view)
            item.count = 0
        elseif kind == "box" then
            item = Layer(GF.Solid(name, G.view, 10), DL_CONTROLS, 10)
        else
            item = Layer(GF.Picture(name, G.view, 10), DL_CONTROLS, 10)
        end
        pool[used[kind]] = item
    end
    if item:IsHidden() then item:SetHidden(false) end
    return item
end

local function HideUnused()
    for kind, pool in pairs(pools) do
        for i = (used[kind] or 0) + 1, #pool do
            if not pool[i]:IsHidden() then pool[i]:SetHidden(true) end
        end
        used[kind] = 0
    end
end

local inX, inY, outX, outY = {}, {}, {}, {}

local function Cut(count, a, b, c)
    local kept = 0
    for i = 1, count do
        local j = i % count + 1
        local di = a * inX[i] + b * inY[i] + c
        local dj = a * inX[j] + b * inY[j] + c
        if di >= 0 then
            kept = kept + 1
            outX[kept], outY[kept] = inX[i], inY[i]
        end
        if (di >= 0) ~= (dj >= 0) then
            local t = di / (di - dj)
            kept = kept + 1
            outX[kept], outY[kept] = inX[i] + (inX[j] - inX[i]) * t, inY[i] + (inY[j] - inY[i]) * t
        end
    end
    inX, outX = outX, inX
    inY, outY = outY, inY
    return kept
end

local function Ground(map, level, color, x1, z1, x2, z2, x3, z3, x4, z4)
    x1, z1 = map(x1, z1)
    x2, z2 = map(x2, z2)
    x3, z3 = map(x3, z3)
    x4, z4 = map(x4, z4)
    inX[1], inY[1] = ToCamera(x1, z1)
    inX[2], inY[2] = ToCamera(x2, z2)
    inX[3], inY[3] = ToCamera(x3, z3)
    inX[4], inY[4] = ToCamera(x4, z4)
    local count = Cut(4, 0, 1, -NEAR_CUT)
    if count < 3 then return end
    for i = 1, count do
        local scale = FOCAL / inY[i]
        inX[i], inY[i] = AREA_W / 2 + inX[i] * scale, HORIZON + CAM_H * scale
    end
    count = Cut(count, 1, 0, 0)
    if count >= 3 then count = Cut(count, -1, 0, AREA_W) end
    if count >= 3 then count = Cut(count, 0, -1, AREA_H) end
    if count < 3 then return end
    local area = 0
    for i = 1, count do
        local j = i % count + 1
        area = area + inX[i] * inY[j] - inX[j] * inY[i]
    end
    if math.abs(area) < 1 then return end
    if area < 0 then
        for i = 1, zo_floor(count / 2) do
            local j = count + 1 - i
            inX[i], inX[j] = inX[j], inX[i]
            inY[i], inY[j] = inY[j], inY[i]
        end
    end
    local poly = Take("poly")
    if poly.count ~= count then
        poly:ClearPoints()
        for i = 1, count do poly:AddPoint(inX[i] / AREA_W, inY[i] / AREA_H) end
        poly.count = count
    else
        for i = 1, count do poly:SetPoint(i, inX[i] / AREA_W, inY[i] / AREA_H) end
    end
    poly:SetCenterColor(color[1], color[2], color[3], 1)
    SetLevel(poly, level)
end

local function Strip(map, level, color, left, right, z1, z2)
    if z2 > z1 then Ground(map, level, color, left, z1, left, z2, right, z2, right, z1) end
end

local function Board(kind, x, z, y1, y2, width, offset, over)
    local cx, depth = ToCamera(x, z)
    if depth < ITEM_DEPTH or depth > DRAW_DIST + CAM_BACK then return nil end
    local scale = FOCAL / depth
    local control = Take(kind)
    local pixelW, pixelH = zo_max(1, width * scale), zo_max(1, (y2 - y1) * scale)
    control:ClearAnchors()
    control:SetAnchor(CENTER, G.view, TOPLEFT, AREA_W / 2 + (cx + (offset or 0)) * scale, HORIZON + (CAM_H - (y1 + y2) / 2) * scale)
    control:SetDimensions(pixelW, pixelH)
    SetLevel(control, 20 + zo_floor((DRAW_DIST + CAM_BACK - depth) * 3) + (over or 0))
    return control
end

--------------------------------------------------
-- Screen
--------------------------------------------------
function G:Build(area)
    local view = WINDOW_MANAGER:CreateControl(self.uiName .. "View", area, CT_SCROLL)
    view:SetDimensions(AREA_W, AREA_H)
    view:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
    view:SetDrawLevel(2)
    self.view = view

    local back = Layer(GF.Solid(self.uiName .. "Back", view, 1), DL_BACKGROUND, 1)
    back:SetCenterColor(0.01, 0.01, 0.015, 1)
    back:SetAnchorFill(view)
    self.sky = Layer(GF.Picture(self.uiName .. "Sky", view, 2, SKY_TEXTURE), DL_BACKGROUND, 2)
    self.sky:SetAddressMode(TEX_MODE_WRAP)
    self.sky:SetColor(0.7, 0.7, 0.8, 1)
    self.sky:SetAnchorFill(view)
    self.cloud = Layer(GF.Picture(self.uiName .. "Cloud", view, 3, CLOUD_TEXTURE), DL_BACKGROUND, 3)
    self.cloud:SetAddressMode(TEX_MODE_WRAP)
    self.cloud:SetBlendMode(TEX_BLEND_MODE_ADD)
    self.cloud:SetColor(0.5, 0.45, 0.65, 0.35)
    self.cloud:SetAnchorFill(view)

    self.shadow = Layer(GF.Solid(self.uiName .. "Shadow", view, LEVEL_PLAYER - 2), DL_CONTROLS, LEVEL_PLAYER - 2)
    self.shadow:SetCenterColor(0, 0, 0, 0.45)
    self.icon = Layer(GF.Picture(self.uiName .. "Player", view, LEVEL_PLAYER), DL_CONTROLS, LEVEL_PLAYER)
    self.pull = Layer(GF.Picture(self.uiName .. "Pull", view, LEVEL_PLAYER + 1, GF.TEX_MAGNET), DL_CONTROLS, LEVEL_PLAYER + 1)
    self.pull:SetDimensions(40, 40)
    self.pull:SetAnchor(BOTTOM, self.icon, TOP, 0, -4)
    self.chasers = {}
    for i = 1, 2 do
        self.chasers[i] = Layer(GF.Picture(self.uiName .. "Chaser" .. i, view, LEVEL_PLAYER + 2), DL_CONTROLS, LEVEL_PLAYER + 2)
        self.chasers[i]:SetHidden(true)
    end

    self.livesLabel = Layer(GF.NewLabel(self.uiName .. "Lives", area, self.FONT_HUD), DL_OVERLAY, 112)
    self.livesLabel:SetAnchor(TOPLEFT, area, TOPLEFT, 24, 16)
    self.goldLabel = Layer(GF.NewLabel(self.uiName .. "Gold", area, self.FONT_HUD), DL_OVERLAY, 112)
    self.goldLabel:SetAnchor(TOPLEFT, self.livesLabel, BOTTOMLEFT, 0, 4)
    self.distanceLabel = Layer(GF.NewLabel(self.uiName .. "Distance", area, self.FONT_HUD), DL_OVERLAY, 112)
    self.distanceLabel:SetAnchor(TOPRIGHT, area, TOPRIGHT, -24, 16)
end

function G:ApplyAlliances()
    local alliance = GetUnitAlliance("player")
    own[1], own[2], own[3] = ME:AllianceColor(alliance)
    self.icon:SetTexture(GF.AllianceIcon(alliance))
    self.foes = GF.Enemies()
    for i = 1, #self.chasers do
        local foe = self.foes[i] or self.foes[1]
        self.chasers[i]:SetTexture(GF.AllianceIcon(foe))
        self.chasers[i]:SetColor(ME:AllianceColor(foe))
    end
end

--------------------------------------------------
-- Road
--------------------------------------------------
function G:Early()
    return zo_max(5, self.pace * TURN_EARLY)
end

function G:Late()
    return zo_max(1, self.pace * TURN_LATE)
end

function G:Add(kind, s, lane)
    local item = { kind = kind, s = s, lane = lane, x = lane and LANES[lane] or 0 }
    self.items[#self.items + 1] = item
    return item
end

local picked = { false, false, false }

local function PickLanes(count)
    for i = 1, 3 do picked[i] = false end
    while count > 0 do
        local lane = math.random(1, 3)
        if not picked[lane] then
            picked[lane] = true
            count = count - 1
        end
    end
    return picked
end

function G:AddGold(s, lane, count)
    for i = 0, count - 1 do self:Add("coin", s + i * 1.5, lane) end
end

function G:Foe()
    return self.foes[math.random(1, #self.foes)]
end

function G:BuildRoad(length, first)
    self.items = {}
    self.s = 0
    self.length = length
    self.queued = nil
    local kind = math.random(1, 3)
    self.turnLeft = kind ~= 2
    self.turnRight = kind ~= 1

    local pace = self.pace
    local s = first
    local stop = length - self:Early() - 3
    while s < stop do
        local roll = math.random()
        local far = self.distance + s
        if roll < 0.2 then
            self:AddGold(s, math.random(1, 3), 5)
            s = s + 6
        elseif roll < 0.4 then
            local lanes = PickLanes(math.random(1, 3))
            local over
            for lane = 1, 3 do
                if lanes[lane] then
                    self:Add("low", s, lane)
                    over = over or lane
                end
            end
            local reach = pace * 0.13
            for i = -2, 2 do
                self:Add("coin", s + i * reach, over).height = COIN_HEIGHT + 0.95 * (1 - (i / 2.6) ^ 2)
            end
        elseif roll < 0.58 then
            local lanes = PickLanes(math.random(1, 3))
            local foe = self:Foe()
            for lane = 1, 3 do
                if lanes[lane] then self:Add("high", s, lane).foe = foe end
            end
        elseif roll < 0.72 then
            local lanes = PickLanes(math.random(1, 2))
            for lane = 1, 3 do
                if lanes[lane] then self:Add("wall", s, lane).foe = self:Foe() else self:Add("coin", s, lane) end
            end
        elseif roll < 0.8 and far > HOLES_AFTER then
            local lanes = PickLanes(math.random(1, 2))
            for lane = 1, 3 do
                if lanes[lane] then self:Add("hole", s, lane).length = GAP_LENGTH else self:AddGold(s, lane, 2) end
            end
            s = s + GAP_LENGTH
        elseif roll < 0.86 and far > BALLS_AFTER then
            s = s + 6
            self:Add("ball", s, math.random(1, 3)).foe = self:Foe()
        elseif roll < 0.92 and far > GAPS_AFTER then
            self:Add("gap", s).length = GAP_LENGTH
            s = s + GAP_LENGTH
        elseif roll < 0.95 then
            self:AddGold(s, math.random(1, 3), 4)
        else
            self:Add(math.random() < 0.5 and "magnet" or "power", s, math.random(1, 3))
        end
        s = s + 7 + math.random() * 4 + pace * 0.3
    end
end

function G:NewRoad(first)
    local length = ROAD_MIN + math.random() * (ROAD_MAX - ROAD_MIN)
    first = first or FIRST_ITEM
    self:BuildRoad(zo_max(length, first + self:Early() + 20), first)
end

function G:BeginTurn(side)
    local late = zo_max(0, self.s - self.length)
    self.trail = { side = side, left = self.turnLeft, right = self.turnRight }
    self.turn = { side = side, angle = 0, late = late }
    self.yaw = self.yaw - side * QUARTER
    self:NewRoad(zo_max(FIRST_ITEM, self.pace * 0.95))
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
end

function G:PlaceCamera()
    local turn = self.turn
    if turn then
        local radius = CORNER_MID - turn.side * self.x
        camX = -turn.side * (turn.late + math.sin(turn.angle) * radius - CORNER_MID)
        camZ = -math.cos(turn.angle) * radius
    else
        camX, camZ = self.x, self.s
    end
    yawCos, yawSin = math.cos(self.yaw), math.sin(self.yaw)
    shiftX = self.x * (1 - CAM_FOLLOW)
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
local function DrawStraight(map, z1, z2, offset)
    if z2 <= z1 then return end
    local index = zo_floor((z1 + offset) / SEGMENT)
    local z = z1
    while z < z2 do
        local stop = zo_min((index + 1) * SEGMENT - offset, z2)
        Strip(map, LEVEL_ROAD, index % 2 == 0 and ROAD_A or ROAD_B, -ROAD_HALF, ROAD_HALF, z, stop)
        z = stop
        index = index + 1
    end
    Strip(map, LEVEL_LINE, own, -ROAD_HALF, -ROAD_HALF + EDGE_LINE, z1, z2)
    Strip(map, LEVEL_LINE, own, ROAD_HALF - EDGE_LINE, ROAD_HALF, z1, z2)
    Strip(map, LEVEL_LINE, LINE, -0.5 - LANE_LINE, -0.5 + LANE_LINE, z1, z2)
    Strip(map, LEVEL_LINE, LINE, 0.5 - LANE_LINE, 0.5 + LANE_LINE, z1, z2)
end

local cosA, sinA, cosB, sinB, curveSide = 1, 0, 1, 0, 1

local function Band(map, level, color, inner, outer)
    local cx = curveSide * CORNER_MID
    Ground(map, level, color,
        cx - curveSide * cosA * inner, sinA * inner,
        cx - curveSide * cosB * inner, sinB * inner,
        cx - curveSide * cosB * outer, sinB * outer,
        cx - curveSide * cosA * outer, sinA * outer)
end

local function DrawCurve(map, side)
    curveSide = side
    local inner, outer = CORNER_R, CORNER_R + ROAD_HALF * 2
    for step = 1, CORNER_STEPS do
        local a, b = (step - 1) / CORNER_STEPS * QUARTER, step / CORNER_STEPS * QUARTER
        cosA, sinA, cosB, sinB = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
        Band(map, LEVEL_ROAD, step % 2 == 0 and ROAD_A or ROAD_B, inner, outer)
        Band(map, LEVEL_LINE, own, inner, inner + EDGE_LINE)
        Band(map, LEVEL_LINE, own, outer - EDGE_LINE, outer)
        Band(map, LEVEL_LINE, LINE, inner + 1 - LANE_LINE, inner + 1 + LANE_LINE)
        Band(map, LEVEL_LINE, LINE, inner + 2 - LANE_LINE, inner + 2 + LANE_LINE)
    end
end

local function DrawSign(map, left, right, lit)
    local x, z = map(0, CORNER_R + ROAD_HALF * 2 + 1)
    for side = -1, 1, 2 do
        local post = Board("box", x, z, 0, 2.2, 0.1, side * 1.85)
        if post then post:SetCenterColor(0.43, 0.4, 0.47, 1) end
    end
    local board = Board("box", x, z, 1, 2.2, 4, 0, 1)
    if not board then return end
    if lit then board:SetCenterColor(0.48, 0.18, 0.49, 1) else board:SetCenterColor(0.14, 0.1, 0.17, 1) end
    for side = -1, 1, 2 do
        if (side < 0 and left) or (side > 0 and right) then
            local arrow = Board("arrow", x, z, 1.15, 2.05, 0.9, (left and right) and side or 0, 2)
            arrow:SetTexture(GF.TEX_ARROW)
            arrow:SetTextureCoords(side > 0 and 0 or 1, side > 0 and 1 or 0, 0, 1)
            if lit then arrow:SetColor(1, 1, 1, 1) else arrow:SetColor(0.84, 0.35, 0.84, 1) end
        end
    end
end

function G:DrawRoad()
    local trail = self.trail
    if trail then
        DrawStraight(FromLastRoad, -BEHIND, 0, 0)
        DrawCurve(FromLastRoad, trail.side)
        DrawSign(FromLastRoad, trail.left, trail.right, true)
    end
    DrawStraight(Same, trail and 0 or self.s - BEHIND, zo_min(self.length, camZ + DRAW_DIST), 0)
    if self.length < camZ + DRAW_DIST then
        for side = -1, 1, 2 do
            if (side < 0 and self.turnLeft) or (side > 0 and self.turnRight) then
                nextSide = side
                DrawCurve(FromCorner, side)
                DrawStraight(FromNextRoad, 0, DRAW_DIST, 0)
            end
        end
        local ahead = self.length - self.s
        DrawSign(FromCorner, self.turnLeft, self.turnRight, not self.turn and ahead <= self:Early())
    end
end

function G:DrawItems()
    local pulse = 1 + math.sin(self.time * 6) * 0.12
    for i = 1, #self.items do
        local item = self.items[i]
        local z = item.s
        if not item.taken and z + (item.length or 0) > camZ - 1.2 and z < camZ + DRAW_DIST then
            local kind, x = item.kind, item.x
            if kind == "coin" then
                local y = item.height or COIN_HEIGHT
                local coin = Board("coin", x, z, y - COIN_SIZE / 2, y + COIN_SIZE / 2, COIN_SIZE)
                if coin and not coin.ready then
                    coin.ready = true
                    coin:SetTexture(GF.ICON_GOLD)
                end
            elseif kind == "power" or kind == "magnet" then
                local half = POWER_SIZE * pulse / 2
                local prize = Board("prize", x, z, 0.55 - half, 0.55 + half, half * 2)
                if prize then prize:SetTexture(kind == "power" and GF.ICON_POWER or GF.TEX_MAGNET) end
            elseif kind == "low" then
                local spikes = Board("spikes", x, z, 0, LOW_H, 0.9)
                if spikes and not spikes.ready then
                    spikes.ready = true
                    spikes:SetTexture(GF.TEX_SPIKES)
                end
            elseif kind == "high" then
                for side = -1, 1, 2 do
                    local post = Board("box", x, z, 0, HIGH_TOP, 0.07, side * 0.435)
                    if post then post:SetCenterColor(METAL[1], METAL[2], METAL[3], 1) end
                end
                local r, g, b = ME:AllianceColor(item.foe)
                local bar = Board("box", x, z, HIGH_BOTTOM, HIGH_TOP, 0.94, 0, 1)
                if bar then bar:SetCenterColor(r * 0.8, g * 0.8, b * 0.8, 1) end
                self:DrawBadge(item, x, z, 0.47, 0.87, 0, 0, 0, 0.45)
            elseif kind == "wall" then
                local r, g, b = ME:AllianceColor(item.foe)
                local pillar = Board("box", x, z, 0, WALL_H, 0.8)
                if pillar then pillar:SetCenterColor(r * 0.4, g * 0.4, b * 0.4, 1) end
                self:DrawBadge(item, x, z, 0.6, 1.2, r, g, b, 1)
            elseif kind == "ball" then
                local ball = Board("ball", x, z, 0, BALL_SIZE, BALL_SIZE)
                if ball then
                    ball:SetTexture(GF.TEX_BOULDER)
                    ball:SetTextureRotation(z * 2.4, 0.5, 0.5)
                end
            else
                local left, right = x - 0.5, x + 0.5
                if kind == "gap" then left, right = -ROAD_HALF, ROAD_HALF end
                Strip(Same, LEVEL_GAP, BLACK, left, right, z, z + item.length)
                Strip(Same, LEVEL_LIP, LIP, left, right, z + item.length - LIP_DEPTH, z + item.length)
            end
        end
    end
end

function G:DrawBadge(item, x, z, y1, y2, r, g, b, a)
    local badge = Board("badge", x, z, y1, y2, y2 - y1, 0, 2)
    if not badge then return end
    if badge.foe ~= item.foe then
        badge.foe = item.foe
        badge:SetTexture(GF.AllianceIcon(item.foe))
    end
    badge:SetColor(r, g, b, a)
end

function G:DrawPlayer()
    local scale = FOCAL / CAM_BACK
    local left = AREA_W / 2 + shiftX * scale
    local height = (self.slideEnd > self.time and self.y <= 0) and SLIDE_H or 1
    self.icon:ClearAnchors()
    self.icon:SetAnchor(CENTER, self.view, TOPLEFT, left, HORIZON + (CAM_H - self.y - PLAYER_SIZE * height / 2) * scale)
    self.icon:SetDimensions(PLAYER_SIZE * scale, PLAYER_SIZE * scale * height)
    local lean = 0
    if self.turn then lean = -self.turn.side * math.sin(self.turn.angle * 2) * 0.22 end
    self.icon:SetTextureRotation(lean, 0.5, 0.5)
    local shielded, safe = self.shieldEnd > self.time, self.safeEnd > self.time
    if (shielded or safe) and zo_floor(self.time * 8) % 2 == 0 then
        self.icon:SetColor(1, 1, 1, safe and not shielded and 0.5 or 1)
    else
        self.icon:SetColor(own[1], own[2], own[3], 1)
    end
    self.pull:SetHidden(self.magnetEnd <= self.time)

    local shadowW = PLAYER_SIZE * scale * zo_max(0.4, 1 - self.y * 0.4)
    self.shadow:ClearAnchors()
    self.shadow:SetAnchor(CENTER, self.view, TOPLEFT, left, HORIZON + CAM_H * scale)
    self.shadow:SetDimensions(shadowW, zo_max(4, shadowW * 0.18))

    local visible = self.chaseZ > CHASE_FAR + 0.05
    local chaseScale = FOCAL / (CAM_BACK + self.chaseZ)
    for i = 1, #self.chasers do
        local chaser = self.chasers[i]
        chaser:SetHidden(not visible)
        if visible then
            local bob = math.abs(math.sin(self.time * 11 + i)) * 0.12
            chaser:ClearAnchors()
            chaser:SetAnchor(CENTER, self.view, TOPLEFT, AREA_W / 2 + (shiftX + (i == 1 and -0.55 or 0.55)) * chaseScale, HORIZON + (CAM_H - CHASE_SIZE / 2 - bob) * chaseScale)
            chaser:SetDimensions(CHASE_SIZE * chaseScale, CHASE_SIZE * chaseScale)
        end
    end
end

function G:Draw()
    self:PlaceCamera()
    local drift = self.time * 0.004
    self.sky:SetTextureCoords(drift, drift + 2, 0, 0.86)
    self.cloud:SetTextureCoords(drift * 3, drift * 3 + 1, 0, 1)
    self:DrawRoad()
    self:DrawItems()
    HideUnused()
    self:DrawPlayer()
end

function G:RefreshLabels()
    self.livesLabel:SetText("Lives: " .. self:LivesText())
    self.goldLabel:SetText(zo_iconFormat(GF.ICON_GOLD, 28, 28) .. " " .. self.gold % GOLD_LIFE .. " / " .. GOLD_LIFE)
    self.shownMeters = nil
    self:RefreshDistance()
end

function G:RefreshDistance()
    local meters = zo_floor(self.distance)
    self.score = meters + self.bonus
    if meters == self.shownMeters then return end
    self.shownMeters = meters
    self.distanceLabel:SetText(meters .. " m")
end

--------------------------------------------------
-- Setup
--------------------------------------------------
function G:Reset()
    self.lives = START_LIVES
    self.gold = 0
    self.bonus = 0
    self.runTime = 0
    self.speed, self.pace = START_SPEED, START_SPEED
    self.distance = 0
    self.x, self.y, self.lane, self.fall = 0, 0, 2, 0
    self.yaw = 0
    self.turn, self.trail = nil, nil
    self.slideEnd, self.shieldEnd, self.safeEnd, self.magnetEnd = 0, 0, 0, 0
    self.chaseEnd, self.chaseZ = 0, CHASE_FAR
    self:BuildRoad(FIRST_ROAD, FIRST_ITEM)
    self:Draw()
end

function G:Clear()
    self.items = {}
end

--------------------------------------------------
-- Actions
--------------------------------------------------
function G:Press()
    if self.state ~= self.STATE_PLAYING or self.y > 0 then return end
    self.fall = JUMP_SPEED
    self.slideEnd = 0
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
end

function G:Secondary()
    if self.state ~= self.STATE_PLAYING then return end
    if self.y > 0 then self.fall = zo_min(self.fall, -DIVE_SPEED) end
    self.slideEnd = self.time + SLIDE_TIME
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
end

function G:Side(direction)
    if self.state ~= self.STATE_PLAYING then return end
    local open = (direction < 0 and self.turnLeft) or (direction > 0 and self.turnRight)
    if not self.turn and open and self.length - self.s <= self:Early() then
        self.queued = direction
        return
    end
    self.lane = zo_max(1, zo_min(3, self.lane + direction))
end

--------------------------------------------------
-- Hits
--------------------------------------------------
function G:Crash(text, after)
    self.lives = self.lives - 1
    self:RefreshDistance()
    if self.lives <= 0 then
        self:GameOver()
        return
    end
    PlaySound(SOUNDS.NEGATIVE_CLICK)
    self.chaseEnd = 0
    self:Wait(text, function()
        after()
        G.chaseZ = CHASE_FAR
        G.safeEnd = G.time + SAFE_TIME
        G.y, G.fall, G.slideEnd = 0, 0, 0
        G:Draw()
    end)
end

function G:ClearAhead()
    for i = 1, #self.items do
        local item = self.items[i]
        local kind = item.kind
        if kind ~= "coin" and kind ~= "power" and kind ~= "magnet" and item.s + (item.length or 0) > self.s - 1 and item.s < self.s + 10 then
            item.taken = true
        end
    end
end

function G:TakeGold(item)
    item.taken = true
    self.gold = self.gold + 1
    self.bonus = self.bonus + COIN_POINTS
    if self.gold % GOLD_LIFE == 0 then
        self.lives = self.lives + 1
        self:Pop(self.view, AREA_W / 2, 190, "Extra life!")
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    end
    self:RefreshLabels()
end

function G:HitItem(item, bottom, top)
    local kind = item.kind
    local hit = kind == "wall" or (kind == "low" and bottom < LOW_H) or (kind == "high" and top > HIGH_BOTTOM) or (kind == "ball" and bottom < 0.7)
    if not hit then return false end
    if item.lane ~= self.lane and math.abs(self.x - LANES[self.lane]) > 0.05 then
        item.brushed = true
        if self.chaseEnd > self.time then
            self:Crash("Caught!", function() G:ClearAhead() end)
            return true
        end
        self.chaseEnd = self.time + CHASE_TIME
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return false
    end
    item.taken = true
    self:Crash("Crashed!", function() G:ClearAhead() end)
    return true
end

function G:CheckItems(dt)
    local height = (self.slideEnd > self.time and self.y <= 0) and SLIDE_H or 1
    local bottom, top = self.y, self.y + PLAYER_SIZE * height
    local safe = self.shieldEnd > self.time or self.safeEnd > self.time
    local pulling = self.magnetEnd > self.time
    for i = 1, #self.items do
        local item = self.items[i]
        if not item.taken then
            local kind = item.kind
            if kind == "ball" and item.s - self.s < BALL_REACH then item.s = item.s - BALL_SPEED * dt end
            local z = item.s - self.s
            if kind == "coin" and pulling and z < MAGNET_REACH and z > -HIT_DEPTH then
                item.x = item.x + (self.x - item.x) * zo_min(1, dt * 9)
                item.pulled = true
            end
            if kind == "gap" or kind == "hole" then
                if z <= 0 and z + item.length >= 0 and bottom <= 0 and (kind == "gap" or math.abs(item.x - self.x) < 0.5) then
                    if safe then
                        self.fall = JUMP_SPEED
                    else
                        item.taken = true
                        self:Crash("You fell!", function()
                            G.s = item.s + item.length + 1
                            G:ClearAhead()
                        end)
                        return
                    end
                end
            elseif math.abs(z) <= HIT_DEPTH and math.abs(item.x - self.x) < HIT_WIDTH then
                if kind == "coin" then
                    if item.pulled or not item.height or math.abs(item.height - self.y - 0.3) <= 0.75 then self:TakeGold(item) end
                elseif kind == "power" or kind == "magnet" then
                    item.taken = true
                    self.bonus = self.bonus + POWER_POINTS
                    if kind == "power" then self.shieldEnd = self.time + SHIELD_TIME else self.magnetEnd = self.time + MAGNET_TIME end
                    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
                elseif not safe and not item.brushed then
                    if self:HitItem(item, bottom, top) then return end
                end
            end
        end
    end
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:MoveForward(dt)
    self.runTime = self.runTime + dt
    self.speed = zo_min(START_SPEED + self.runTime * SPEED_UP, MAX_SPEED)
    local slow = self.turn or (self.queued and self.length - self.s < 3)
    local target = slow and zo_min(self.speed, CORNER_SPEED) or self.speed
    if self.pace < target then
        self.pace = zo_min(target, self.pace + PACE_CHANGE * dt)
    else
        self.pace = zo_max(target, self.pace - PACE_CHANGE * dt)
    end
    local move = self.pace * dt
    self.distance = self.distance + move

    local turn = self.turn
    local face = 0
    if turn then
        turn.angle = turn.angle + move / (CORNER_MID - turn.side * self.x)
        if turn.angle >= QUARTER then
            self.x = self.x - turn.side * turn.late
            self.s = 0
            self.turn = nil
        else
            face = turn.side * (turn.angle - QUARTER)
        end
    else
        self.s = self.s + move
        if self.trail and self.s > CAM_BACK then self.trail = nil end
        if self.queued and self.s >= self.length then
            self:BeginTurn(self.queued)
            face = -self.turn.side * QUARTER
        elseif self.s > self.length + self:Late() then
            self:Crash("You missed the turn!", function()
                G.trail, G.turn, G.yaw = nil, nil, 0
                G:NewRoad()
            end)
            return
        end
    end
    self.yaw = self.yaw + (face - self.yaw) * zo_min(1, dt * CAM_TURN)
    if face == 0 and math.abs(self.yaw) < 0.001 then self.yaw = 0 end
end

function G:Update(dt)
    self:MoveForward(dt)
    if self.state ~= self.STATE_PLAYING then return end

    local targetX = LANES[self.lane]
    if self.x < targetX then
        self.x = zo_min(targetX, self.x + LANE_SPEED * dt)
    elseif self.x > targetX then
        self.x = zo_max(targetX, self.x - LANE_SPEED * dt)
    end
    if self.y > 0 or self.fall > 0 then
        self.fall = self.fall - GRAVITY * dt
        self.y = self.y + self.fall * dt
        if self.y <= 0 then self.y, self.fall = 0, 0 end
    end

    local chaseTarget = self.chaseEnd > self.time and CHASE_NEAR or CHASE_FAR
    if self.chaseZ < chaseTarget then
        self.chaseZ = zo_min(chaseTarget, self.chaseZ + CHASE_SPEED * dt)
    else
        self.chaseZ = zo_max(chaseTarget, self.chaseZ - CHASE_SPEED * dt)
    end
    if not self.turn then self:CheckItems(dt) end
end

function G:Advance(step)
    while step > 0 and self.state == self.STATE_PLAYING do
        local dt = zo_min(step, SUBSTEP)
        step = step - dt
        self:Update(dt)
    end
    self:Draw()
    self:RefreshDistance()
    self:ShowScore()
end

--------------------------------------------------
-- Input
--------------------------------------------------
function G:ReadStick()
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    x, y = x or 0, y or 0
    local wide, tall = math.abs(x), math.abs(y)
    if wide >= STICK_PRESS and wide >= tall then
        if not self.heldX and not self.paused then self:Side(x > 0 and 1 or -1) end
        self.heldX = true
    elseif wide < STICK_RELEASE then
        self.heldX = false
    end
    if tall >= STICK_PRESS and tall > wide then
        if not self.heldY and not self.paused then
            if y > 0 then self:Press() else self:Secondary() end
        end
        self.heldY = true
    elseif tall < STICK_RELEASE then
        self.heldY = false
    end
end

--------------------------------------------------
-- Text
--------------------------------------------------
function G:ReadyText()
    return ME:Stick() .. " Left or right changes lanes, and turns at corners.\n"
        .. "The sign at each corner shows which way you can turn.\n"
        .. "Up or " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " jumps  ·  Down or " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " slides\n"
        .. zo_iconFormat(GF.ICON_POWER, 36, 36) .. " makes you safe  ·  " .. zo_iconFormat(GF.TEX_MAGNET, 36, 36) .. " pulls in gold"
end

function G:Description()
    return "Run down an endless road, dodging what the other alliances put in your way."
end

function G:RuleLines()
    return {
        "Every meter is 1 point and gold is 10",
        "Every " .. GOLD_LIFE .. " gold gives you a life",
        "Jump over spikes, gaps and boulders, slide under banners and go around pillars",
        "Turn at every corner or you run off the road. The sign lights up when you can turn",
        "Clipping something while changing lanes brings the other alliances right behind you, and doing it again before they fall back gets you caught",
        zo_iconFormat(GF.ICON_POWER, 32, 32) .. " makes you safe for a few seconds",
        zo_iconFormat(GF.TEX_MAGNET, 32, 32) .. " pulls in nearby gold for a few seconds",
        "You start with 3 lives, and you keep getting faster",
    }
end

function G:ControlLines()
    return {
        ME:Stick() .. " Left or right changes lanes, and turns at corners",
        "Up or " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " jumps",
        "Down or " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " slides",
    }
end
