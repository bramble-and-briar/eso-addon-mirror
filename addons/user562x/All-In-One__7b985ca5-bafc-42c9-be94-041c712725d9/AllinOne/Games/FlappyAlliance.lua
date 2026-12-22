local ME = AllinOne
local GF = ME.GameFrame

--------------------------------------------------
-- Config
--------------------------------------------------
local G = ME.ArcadeGame:New("FlappyAlliance", {
    title           = "Flappy Alliance",
    bestKey         = "flappyBest",
    pressName       = "Flap",
    startsWithPress = true,
    messageY        = 40,
})

local AREA_W       = GF.WORLD_W
local AREA_H       = GF.WORLD_H
local PLAYER_SIZE  = 72
local PLAYER_X     = 360
local FIRST_COLUMN = 900
local HIT_RADIUS   = PLAYER_SIZE * 0.36
local TOWER_W      = 74
local CAP_W        = 92
local CAP_H        = 24
local SPIKE_H      = 22
local LINE         = 4
local BANNER_W     = 48
local BANNER_H     = 84
local BADGE_SIZE   = 40
local GOLD_SIZE    = 40
local GOLD_REACH   = 44
local BRICK        = 68
local COLUMN_GAP   = 380
local COLUMN_COUNT = math.ceil((AREA_W + CAP_W * 2) / COLUMN_GAP) + 1

local GRAVITY      = 2000
local FLAP_SPEED   = -640
local MAX_FALL     = 1000

local SPEED_START  = 260
local SPEED_STEP   = 18
local SPEED_MAX    = 440
local GAP_START    = 250
local GAP_STEP     = 10
local GAP_MIN      = 165
local RANGE_START  = 120
local RANGE_STEP   = 25
local EDGE_MARGIN  = 50
local LEVEL_EVERY  = 5

local columns = {}

--------------------------------------------------
-- Difficulty
--------------------------------------------------
local function Level()
    return zo_floor(G.passed / LEVEL_EVERY)
end

local function GapSize()
    return zo_max(GAP_START - Level() * GAP_STEP, GAP_MIN)
end

local function GapRange(gap)
    local most = (AREA_H - gap) / 2 - EDGE_MARGIN
    return zo_max(0, zo_min(RANGE_START + Level() * RANGE_STEP, most))
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function NewHalf(name, parent, top)
    local half = {}
    half.tower = GF.Picture(name .. "Tower", parent, 2, GF.TEX_BRICK)
    half.tower:SetAddressMode(TEX_MODE_WRAP)
    half.tower:SetColor(0.24, 0.23, 0.35, 1)
    half.cap = GF.Solid(name .. "Cap", parent, 3)
    half.cap:SetCenterColor(0.23, 0.22, 0.33, 1)
    half.cap:SetDimensions(CAP_W, CAP_H)
    half.line = GF.Solid(name .. "Line", parent, 4)
    half.line:SetDimensions(CAP_W, LINE)
    half.spikes = GF.Picture(name .. "Spikes", parent, 3, GF.TEX_SPIKES)
    half.spikes:SetDimensions(CAP_W, SPIKE_H)
    if top then half.spikes:SetTextureCoords(0, 1, 1, 0) end
    half.banner = GF.Picture(name .. "Banner", parent, 5, GF.TEX_BANNER)
    half.banner:SetDimensions(BANNER_W, BANNER_H)
    half.badge = GF.Picture(name .. "Badge", parent, 6)
    half.badge:SetDimensions(BADGE_SIZE, BADGE_SIZE)
    half.badge:SetAnchor(TOP, half.banner, TOP, 0, 12)
    return half
end

function G:Build(area)
    local view = WINDOW_MANAGER:CreateControl(self.uiName .. "View", area, CT_SCROLL)
    view:SetDimensions(AREA_W, AREA_H)
    view:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
    self.view = view
    for c = 1, COLUMN_COUNT do
        local name = self.uiName .. "Column" .. c
        local holder = WINDOW_MANAGER:CreateControl(name, view, CT_CONTROL)
        holder:SetDimensions(2, AREA_H)
        local column = { holder = holder, x = 0, gapY = AREA_H / 2, gap = GAP_START }
        column.top = NewHalf(name .. "Top", holder, true)
        column.bottom = NewHalf(name .. "Bottom", holder, false)
        column.gold = GF.Picture(name .. "Gold", holder, 7, GF.ICON_GOLD)
        column.gold:SetDimensions(GOLD_SIZE, GOLD_SIZE)
        columns[c] = column
    end
    self.player = GF.Picture(self.uiName .. "Player", view, 9)
    self.player:SetDimensions(PLAYER_SIZE, PLAYER_SIZE)
end

function G:ApplyAlliances()
    local own = GetUnitAlliance("player")
    self.player:SetTexture(GF.AllianceIcon(own))
    self.player:SetColor(ME:AllianceColor(own))
    local enemies = GF.Enemies()
    for c = 1, COLUMN_COUNT do
        for i, half in ipairs({ columns[c].top, columns[c].bottom }) do
            local r, g, b = ME:AllianceColor(enemies[i])
            half.line:SetCenterColor(r, g, b, 1)
            half.banner:SetColor(r * 0.5, g * 0.5, b * 0.5, 1)
            half.badge:SetTexture(GF.AllianceIcon(enemies[i]))
            half.badge:SetColor(r, g, b, 1)
        end
    end
end

--------------------------------------------------
-- Columns
--------------------------------------------------
local function LayoutHalf(half, holder, mouth, dir)
    local base = mouth - dir * SPIKE_H
    local far = dir > 0 and 0 or AREA_H
    local height = zo_max(1, math.abs(base - far))
    local towerTop = dir > 0 and 0 or base
    half.tower:ClearAnchors()
    half.tower:SetAnchor(TOP, holder, TOPLEFT, 0, towerTop)
    half.tower:SetDimensions(TOWER_W, height)
    half.tower:SetTextureCoords(0, TOWER_W / BRICK, 0, height / BRICK)
    half.cap:ClearAnchors()
    half.cap:SetAnchor(TOP, holder, TOPLEFT, 0, dir > 0 and base - CAP_H or base)
    half.line:ClearAnchors()
    half.line:SetAnchor(TOP, holder, TOPLEFT, 0, dir > 0 and base - LINE or base)
    half.spikes:ClearAnchors()
    half.spikes:SetAnchor(TOP, holder, TOPLEFT, 0, dir > 0 and base or mouth)
    half.banner:ClearAnchors()
    half.banner:SetAnchor(TOP, holder, TOPLEFT, 0, dir > 0 and base - CAP_H - BANNER_H - 12 or base + CAP_H + 12)
end

local function MoveColumn(column)
    column.holder:ClearAnchors()
    column.holder:SetAnchor(TOPLEFT, G.view, TOPLEFT, column.x, 0)
end

local function NewGap(column, previousY)
    local gap = GapSize()
    local range = GapRange(gap)
    local center = AREA_H / 2 + (math.random() * 2 - 1) * range
    if previousY then
        local reach = 220 + Level() * 10
        center = zo_clamp(center, previousY - reach, previousY + reach)
    end
    column.gap = gap
    column.gapY = zo_clamp(center, gap / 2 + EDGE_MARGIN, AREA_H - gap / 2 - EDGE_MARGIN)
    column.done = false
    column.taken = false
    column.goldY = column.gapY + (math.random() - 0.5) * (gap - GOLD_SIZE * 2.6)
    column.gold:SetHidden(false)
    column.gold:ClearAnchors()
    column.gold:SetAnchor(CENTER, column.holder, TOPLEFT, 0, column.goldY)
    LayoutHalf(column.top, column.holder, column.gapY - gap / 2, 1)
    LayoutHalf(column.bottom, column.holder, column.gapY + gap / 2, -1)
end

local function LastColumn()
    local last = columns[1]
    for c = 2, COLUMN_COUNT do
        if columns[c].x > last.x then last = columns[c] end
    end
    return last
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:PlacePlayer()
    self.player:ClearAnchors()
    self.player:SetAnchor(CENTER, self.view, TOPLEFT, PLAYER_X, self.y)
    local tilt = zo_clamp(self.speedY / MAX_FALL, -0.5, 1) * 0.6
    self.player:SetTextureRotation(-tilt, 0.5, 0.5)
end

function G:Reset()
    self.y = AREA_H / 2
    self.speedY = 0
    self.passed = 0
    local previousY
    for c = 1, COLUMN_COUNT do
        local column = columns[c]
        column.x = PLAYER_X + FIRST_COLUMN + (c - 1) * COLUMN_GAP
        NewGap(column, previousY)
        previousY = column.gapY
        MoveColumn(column)
    end
    self:PlacePlayer()
end

function G:Press()
    self.speedY = FLAP_SPEED
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
end

function G:Idle()
    self.y = AREA_H / 2 + math.sin(self.time * 4) * 12
    self.speedY = 0
    self:PlacePlayer()
end

local function HitsRect(left, top, right, bottom)
    return PLAYER_X + HIT_RADIUS > left and PLAYER_X - HIT_RADIUS < right
        and G.y + HIT_RADIUS > top and G.y - HIT_RADIUS < bottom
end

local function HitsColumn(column)
    local x = column.x
    local top = column.gapY - column.gap / 2
    local bottom = column.gapY + column.gap / 2
    local lip = SPIKE_H + CAP_H
    return HitsRect(x - TOWER_W / 2, -AREA_H, x + TOWER_W / 2, top)
        or HitsRect(x - CAP_W / 2, top - lip, x + CAP_W / 2, top)
        or HitsRect(x - TOWER_W / 2, bottom, x + TOWER_W / 2, AREA_H * 2)
        or HitsRect(x - CAP_W / 2, bottom, x + CAP_W / 2, bottom + lip)
end

function G:Advance(step)
    self.speedY = zo_min(self.speedY + GRAVITY * step, MAX_FALL)
    self.y = self.y + self.speedY * step
    if self.y < PLAYER_SIZE / 2 then
        self.y = PLAYER_SIZE / 2
        self.speedY = 0
    end

    local move = zo_min(SPEED_START + Level() * SPEED_STEP, SPEED_MAX) * step
    local hit = false
    for c = 1, COLUMN_COUNT do
        local column = columns[c]
        column.x = column.x - move
        if column.x < -CAP_W then
            local last = LastColumn()
            column.x = last.x + COLUMN_GAP
            NewGap(column, last.gapY)
        end
        MoveColumn(column)
        if not column.taken and math.abs(column.x - PLAYER_X) < GOLD_REACH and math.abs(column.goldY - self.y) < GOLD_REACH then
            column.taken = true
            column.gold:SetHidden(true)
            self.score = self.score + 1
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        end
        if not column.done and column.x + CAP_W / 2 < PLAYER_X - HIT_RADIUS then
            column.done = true
            self.passed = self.passed + 1
            self.score = self.score + 1
        end
        if HitsColumn(column) then hit = true end
    end
    if self.y + HIT_RADIUS > AREA_H then
        self.y = AREA_H - HIT_RADIUS
        hit = true
    end
    self:PlacePlayer()
    self:ShowScore()
    if hit then self:GameOver() end
end

--------------------------------------------------
-- Text
--------------------------------------------------
function G:ReadyText()
    return "Tap " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to flap.\nFly through the gaps and grab the gold.\nWatch out for the spikes!"
end

function G:Description()
    return "Fly your alliance's symbol through the gaps between the other alliances' towers."
end

function G:RuleLines()
    return {
        "Each pair of towers you pass is 1 point",
        "Gold in a gap is 1 more point",
        "Hit a tower, its spikes or the ground and it's over",
        "It gets faster and harder the farther you go",
    }
end

function G:ControlLines()
    return { "Tap " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to flap" }
end
