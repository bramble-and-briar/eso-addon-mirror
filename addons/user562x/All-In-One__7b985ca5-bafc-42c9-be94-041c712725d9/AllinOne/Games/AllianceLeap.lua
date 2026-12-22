local ME = AllinOne
local GF = ME.GameFrame

--------------------------------------------------
-- Config
--------------------------------------------------
local G = ME.ArcadeGame:New("AllianceLeap", {
    title           = "Alliance Leap",
    bestKey         = "leapBest",
    savedVersion    = 2,
    pressName       = "Jump",
    startsWithPress = true,
    messageY        = -60,
})

local LEVELS       = ME.LeapLevels
local ROWS         = 17
local GROUND_TOP   = 15
local TILE         = 40
local AREA_W       = GF.WORLD_W
local AREA_H       = ROWS * TILE

local PLAYER_W     = 0.7
local PLAYER_H     = 0.9
local ENEMY_SIZE   = 0.8
local COIN_SIZE    = 22
local POWER_SIZE   = 34
local BANNER_SIZE  = 60
local BANNER_POLE  = 6
local EDGE_LINE    = 4
local KEEP_SIZE    = 260
local WINGS_W      = 84
local WINGS_H      = 42

local START_LIVES  = 3
local GOLD_LIFE    = 50
local SUBSTEP      = 1 / 120
local CAMERA_LEAD  = 0.4
local ACTIVE_RANGE = 26

local RUN_SPEED    = 7.5
local RUN_ACCEL    = 45
local STICK_DEAD   = 0.25
local GRAVITY      = 60
local GRAVITY_HOLD = 32
local JUMP_SPEED   = 17
local PAD_SPEED    = 25
local MAX_FALL     = 22
local BOUNCE_SPEED = 12
local COYOTE_TIME  = 0.1
local JUMP_BUFFER  = 0.12
local ENEMY_SPEED  = 2
local HOP_EVERY    = 1.5
local HOP_TIME     = 0.8
local HOP_HEIGHT   = 2.6
local SHIELD_TIME  = 6

local COIN_POINTS   = 10
local POWER_POINTS  = 50
local ENEMY_POINTS  = 100
local LEVEL_POINTS  = 500
local SECOND_POINTS = 10
local CHEST_GOLD    = 5

local SOLID, CHEST, OPENED, SPIKE, PAD = 1, 2, 3, 4, 5

local pools = {}
local used  = {}

--------------------------------------------------
-- Map
--------------------------------------------------
function G:Cell(c, r)
    if r < 0 or r >= ROWS then return nil end
    if c < 0 or c >= self.width then return SOLID end
    return self.map[r * self.width + c]
end

function G:IsSolid(c, r)
    local cell = self:Cell(c, r)
    return cell ~= nil and cell <= OPENED
end

function G:Hits(x, y)
    for c = zo_floor(x), zo_floor(x + PLAYER_W - 0.0001) do
        for r = zo_floor(y), zo_floor(y + PLAYER_H - 0.0001) do
            if self:IsSolid(c, r) then return true end
        end
    end
    return false
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function Take(kind, parent, level, texture)
    used[kind] = (used[kind] or 0) + 1
    local pool = pools[kind]
    if not pool then
        pool = {}
        pools[kind] = pool
    end
    local control = pool[used[kind]]
    if not control then
        local name = G.uiName .. kind .. used[kind]
        if texture then
            control = GF.Picture(name, parent, level, texture)
        else
            control = GF.Solid(name, parent, level)
        end
        pool[used[kind]] = control
    end
    control:SetHidden(false)
    control:ClearAnchors()
    return control
end

local function HideUnused()
    for kind, pool in pairs(pools) do
        for i = (used[kind] or 0) + 1, #pool do pool[i]:SetHidden(true) end
    end
end

local function PlaceAt(control, x, y, w, h)
    control:SetAnchor(TOPLEFT, G.world, TOPLEFT, x * TILE, y * TILE)
    control:SetDimensions(w * TILE, h * TILE)
    return control
end

function G:Build(area)
    local view = WINDOW_MANAGER:CreateControl(self.uiName .. "View", area, CT_SCROLL)
    view:SetDimensions(AREA_W, AREA_H)
    view:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
    self.view = view
    self.farLayer = WINDOW_MANAGER:CreateControl(self.uiName .. "Far", view, CT_CONTROL)
    self.nearLayer = WINDOW_MANAGER:CreateControl(self.uiName .. "Near", view, CT_CONTROL)
    self.world = WINDOW_MANAGER:CreateControl(self.uiName .. "World", view, CT_CONTROL)
    self.farLayer:SetDimensions(TILE, AREA_H)
    self.nearLayer:SetDimensions(TILE, AREA_H)

    self.pole = GF.Solid(self.uiName .. "Pole", self.world, 7)
    self.pole:SetCenterColor(0.75, 0.75, 0.75, 1)
    self.pole:SetDimensions(6, BANNER_POLE * TILE)
    self.banner = GF.Picture(self.uiName .. "Banner", self.world, 8)
    self.banner:SetDimensions(BANNER_SIZE, BANNER_SIZE)
    self.icon = GF.Picture(self.uiName .. "Player", self.world, 12)
    self.icon:SetDimensions(TILE, TILE)

    self.livesLabel = GF.NewLabel(self.uiName .. "Lives", area, self.FONT_HUD, 20)
    self.livesLabel:SetAnchor(TOPLEFT, area, TOPLEFT, 24, 16)
    self.goldLabel = GF.NewLabel(self.uiName .. "Gold", area, self.FONT_HUD, 20)
    self.goldLabel:SetAnchor(TOPLEFT, self.livesLabel, BOTTOMLEFT, 0, 4)
    self.levelLabel = GF.NewLabel(self.uiName .. "Level", area, self.FONT_HUD, 20)
    self.levelLabel:SetAnchor(TOPRIGHT, area, TOPRIGHT, -24, 16)
end

function G:ApplyAlliances()
    local own = GetUnitAlliance("player")
    self.ownR, self.ownG, self.ownB = ME:AllianceColor(own)
    self.icon:SetTexture(GF.AllianceIcon(own))
    self.banner:SetTexture(GF.AllianceIcon(own))
    self.banner:SetColor(self.ownR, self.ownG, self.ownB, 1)
    self.foes = GF.Enemies()
end

--------------------------------------------------
-- Level
--------------------------------------------------
function G:DrawKeeps(layer, kind, color, spacing, lift, follow, flags)
    local count = math.ceil((self.width * TILE * follow + AREA_W) / spacing) + 1
    for i = 1, count do
        local size = KEEP_SIZE + (i * 37 % 5) * 26
        local keep = Take(kind, layer, flags and 3 or 2, GF.TEX_KEEP)
        local left = (i - 1) * spacing - 60
        keep:SetDimensions(size, size)
        keep:SetAnchor(BOTTOMLEFT, layer, BOTTOMLEFT, left, lift)
        keep:SetColor(color[1], color[2], color[3], 1)
        local fill = Take(kind .. "Base", layer, flags and 3 or 2)
        fill:SetAnchor(TOPLEFT, keep, BOTTOMLEFT, 0, -2)
        fill:SetDimensions(spacing + 2, zo_max(1, -lift + 4))
        fill:SetCenterColor(color[1], color[2], color[3], 1)
        local wall = Take(kind .. "Wall", layer, flags and 3 or 2)
        wall:SetAnchor(BOTTOMLEFT, keep, BOTTOMLEFT, 0, 0)
        wall:SetDimensions(spacing + 2, size * 0.24)
        wall:SetCenterColor(color[1], color[2], color[3], 1)
        if flags then
            local flag = Take("keepFlag", layer, 4, GF.TEX_FLAG)
            local r, g, b = ME:AllianceColor(GF.ALLIANCES[i % #GF.ALLIANCES + 1])
            flag:SetColor(r * 0.6, g * 0.6, b * 0.6, 1)
            flag:SetDimensions(38, 24)
            flag:SetAnchor(BOTTOMLEFT, keep, TOPLEFT, size * 0.52, size * 0.02)
            local pole = Take("keepPole", layer, 4)
            pole:SetCenterColor(color[1], color[2], color[3], 1)
            pole:SetDimensions(4, size * 0.02 + 40)
            pole:SetAnchor(TOPRIGHT, flag, TOPLEFT, 0, 0)
        end
    end
end

function G:DrawBlock(x1, y1, x2, y2)
    local brick = Take("brick", self.world, 5, GF.TEX_BRICK)
    brick:SetAddressMode(TEX_MODE_WRAP)
    brick:SetColor(0.2, 0.23, 0.34, 1)
    brick:SetTextureCoords(x1 / 2, (x2 + 1) / 2, y1 / 2, (y2 + 1) / 2)
    PlaceAt(brick, x1, y1, x2 - x1 + 1, y2 - y1 + 1)
    local start
    for c = x1, x2 + 1 do
        local open = c <= x2 and not self:IsSolid(c, y1 - 1)
        if open and not start then start = c end
        if not open and start then
            local line = Take("line", self.world, 6)
            line:SetCenterColor(self.ownR, self.ownG, self.ownB, 1)
            line:SetAnchor(TOPLEFT, self.world, TOPLEFT, start * TILE, y1 * TILE)
            line:SetDimensions((c - start) * TILE, EDGE_LINE)
            start = nil
        end
    end
end

function G:FillMap(level)
    local width = level.width
    local map = {}
    self.map, self.width = map, width
    local function Fill(x1, y1, x2, y2, value)
        for r = y1, y2 do
            for c = x1, x2 do map[r * width + c] = value end
        end
    end
    for _, g in ipairs(level.ground) do Fill(g[1], GROUND_TOP, g[2], ROWS - 1, SOLID) end
    for _, b in ipairs(level.blocks) do Fill(b[1], b[2], b[3], b[4], SOLID) end
    for _, c in ipairs(level.chests or {}) do Fill(c[1], c[2], c[1], c[2], CHEST) end
    for _, s in ipairs(level.spikes or {}) do Fill(s[1], s[2], s[1] + s[3] - 1, s[2], SPIKE) end
    for _, p in ipairs(level.pads or {}) do Fill(p[1], p[2], p[1], p[2], PAD) end
end

function G:AddCoin(x, y, power)
    local icon = Take(power and "power" or "coin", self.world, 7, power and GF.ICON_POWER or GF.ICON_GOLD)
    local size = power and POWER_SIZE or COIN_SIZE
    icon:SetDimensions(size, size)
    icon:SetAnchor(CENTER, self.world, TOPLEFT, (x + 0.5) * TILE, (y + 0.5) * TILE)
    self.pickups[#self.pickups + 1] = { x = x, y = y, power = power, control = icon }
end

function G:AddEnemies(list, kind)
    for _, spot in ipairs(list or {}) do
        local index = #self.enemies + 1
        local alliance = self.foes[index % #self.foes + 1]
        local icon = Take("enemy", self.world, 10, GF.TEX_WINGS)
        icon:SetTexture(GF.AllianceIcon(alliance))
        icon:SetColor(ME:AllianceColor(alliance))
        icon:SetDimensions(TILE * 0.9, TILE * 0.9)
        local enemy = { kind = kind, homeX = spot[1] + 0.1, homeY = spot[2] + 0.2, control = icon }
        if kind == "fly" then
            enemy.wings = Take("wings", self.world, 9, GF.TEX_WINGS)
            enemy.wings:SetAnchor(CENTER, icon, CENTER, 0, -4)
        end
        self.enemies[index] = enemy
    end
end

function G:LoadLevel()
    for kind in pairs(used) do used[kind] = 0 end
    local level = LEVELS[self.level]
    self:FillMap(level)
    self.par = level.par
    self.levelTime = 0
    self.world:SetDimensions(level.width * TILE, AREA_H)
    GF:SetSky(level.sky[1], level.sky[2], level.sky[3])
    self:DrawKeeps(self.farLayer, "far", level.far, 470, -110, 0.18, false)
    self:DrawKeeps(self.nearLayer, "near", level.near, 540, -20, 0.38, true)

    for _, g in ipairs(level.ground) do self:DrawBlock(g[1], GROUND_TOP, g[2], ROWS - 1) end
    for _, b in ipairs(level.blocks) do self:DrawBlock(b[1], b[2], b[3], b[4]) end
    self.chests = {}
    for _, c in ipairs(level.chests or {}) do
        local chest = Take("chest", self.world, 6, GF.TEX_CHEST)
        chest:SetColor(1, 1, 1, 1)
        PlaceAt(chest, c[1], c[2], 1, 1)
        self.chests[c[2] * level.width + c[1]] = chest
    end
    for _, s in ipairs(level.spikes or {}) do
        for i = 0, s[3] - 1 do
            local spikes = Take("spikes", self.world, 6, GF.TEX_SPIKES)
            spikes:SetTextureCoords(0, 0.75, 0, 1)
            spikes:SetAnchor(BOTTOMLEFT, self.world, TOPLEFT, (s[1] + i) * TILE, (s[2] + 1) * TILE)
            spikes:SetDimensions(TILE, TILE * 0.6)
        end
    end
    for _, p in ipairs(level.pads or {}) do
        local foot = Take("padFoot", self.world, 6)
        foot:SetCenterColor(0.3, 0.27, 0.38, 1)
        PlaceAt(foot, p[1] + 0.1, p[2] + 0.75, 0.8, 0.25)
        local pad = Take("pad", self.world, 7)
        pad:SetCenterColor(0.84, 0.35, 0.84, 1)
        PlaceAt(pad, p[1], p[2] + 0.55, 1, 0.2)
    end

    self.pickups = {}
    for _, g in ipairs(level.gold) do
        for i = 0, g[3] - 1 do self:AddCoin(g[1] + i, g[2], false) end
    end
    for _, p in ipairs(level.power or {}) do self:AddCoin(p[1], p[2], true) end

    self.flags = {}
    for _, f in ipairs(level.flags) do
        local pole = Take("flagPole", self.world, 6)
        pole:SetCenterColor(0.6, 0.58, 0.64, 1)
        PlaceAt(pole, f[1] + 0.45, f[2] - 2.4, 0.12, 3.4)
        local cloth = Take("flag", self.world, 6, GF.TEX_FLAG)
        cloth:SetColor(0.4, 0.38, 0.44, 1)
        PlaceAt(cloth, f[1] + 0.57, f[2] - 2.4, 1.1, 1)
        self.flags[#self.flags + 1] = { x = f[1], y = f[2], control = cloth }
    end

    self.movers = {}
    for _, m in ipairs(level.movers or {}) do
        local body = Take("mover", self.world, 6)
        body:SetCenterColor(0.3, 0.27, 0.38, 1)
        body:SetDimensions(m[3] * TILE, 16)
        local top = Take("moverTop", self.world, 7)
        top:SetCenterColor(0.84, 0.35, 0.84, 1)
        top:SetDimensions(m[3] * TILE, EDGE_LINE)
        top:SetAnchor(TOPLEFT, body, TOPLEFT, 0, 0)
        self.movers[#self.movers + 1] = { homeX = m[1], homeY = m[2], width = m[3], sideways = m[4], upDown = m[5], speed = m[6], x = m[1], y = m[2] + m[5], dx = 0, dy = 0, control = body }
    end

    self.enemies = {}
    self:AddEnemies(level.walk, "walk")
    self:AddEnemies(level.hop, "hop")
    self:AddEnemies(level.fly, "fly")

    self.goalX = level.goal[1]
    local top = level.goal[2] + 1 - BANNER_POLE
    self.pole:ClearAnchors()
    self.pole:SetAnchor(TOPLEFT, self.world, TOPLEFT, (self.goalX + 0.5) * TILE - 3, top * TILE)
    self.banner:ClearAnchors()
    self.banner:SetAnchor(CENTER, self.world, TOPLEFT, (self.goalX + 0.5) * TILE, top * TILE)

    self.spawnX, self.spawnY = 3.15, GROUND_TOP - PLAYER_H
    HideUnused()
    self:Spawn()
end

function G:Spawn()
    self.p = { x = self.spawnX, y = self.spawnY, vx = 0, vy = 0, ground = false }
    self.jumpAt, self.groundAt = -1, -1
    self.shieldEnd = 0
    for i = 1, #self.enemies do
        local enemy = self.enemies[i]
        enemy.x, enemy.y = enemy.homeX, enemy.homeY
        enemy.dir, enemy.clock, enemy.alive = -1, i * 0.37, true
        enemy.control:SetHidden(false)
    end
    self:Draw()
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
function G:Draw()
    local p = self.p
    local camera = zo_floor(zo_clamp(p.x * TILE - AREA_W * CAMERA_LEAD, 0, zo_max(0, self.width * TILE - AREA_W)))
    self.world:ClearAnchors()
    self.world:SetAnchor(TOPLEFT, self.view, TOPLEFT, -camera, 0)
    self.farLayer:ClearAnchors()
    self.farLayer:SetAnchor(TOPLEFT, self.view, TOPLEFT, -camera * 0.18, 0)
    self.nearLayer:ClearAnchors()
    self.nearLayer:SetAnchor(TOPLEFT, self.view, TOPLEFT, -camera * 0.38, 0)

    self.icon:ClearAnchors()
    self.icon:SetAnchor(CENTER, self.world, TOPLEFT, (p.x + PLAYER_W / 2) * TILE, (p.y + PLAYER_H / 2) * TILE)
    if self.shieldEnd > self.time and zo_floor(self.time * 8) % 2 == 0 then
        self.icon:SetColor(1, 1, 1, 1)
    else
        self.icon:SetColor(self.ownR, self.ownG, self.ownB, 1)
    end
    self.icon:SetTextureRotation(-p.vx / RUN_SPEED * 0.15, 0.5, 0.5)

    for i = 1, #self.enemies do
        local enemy = self.enemies[i]
        if enemy.alive and math.abs(enemy.x - p.x) < ACTIVE_RANGE + 6 then
            enemy.control:ClearAnchors()
            enemy.control:SetAnchor(CENTER, self.world, TOPLEFT, (enemy.x + ENEMY_SIZE / 2) * TILE, (enemy.y + ENEMY_SIZE / 2) * TILE)
            if enemy.wings then enemy.wings:SetDimensions(WINGS_W, WINGS_H * (0.75 + math.sin(self.time * 16) * 0.35)) end
        end
        if enemy.wings then enemy.wings:SetHidden(not enemy.alive) end
    end
    for i = 1, #self.movers do
        local mover = self.movers[i]
        mover.control:ClearAnchors()
        mover.control:SetAnchor(TOPLEFT, self.world, TOPLEFT, mover.x * TILE, mover.y * TILE)
    end
end

function G:RefreshLabels()
    self.livesLabel:SetText("Lives: " .. self:LivesText())
    self.goldLabel:SetText(zo_iconFormat(GF.ICON_GOLD, 28, 28) .. " " .. self.gold % GOLD_LIFE .. " / " .. GOLD_LIFE)
    self.shownSecond = zo_floor(self.levelTime)
    self.levelLabel:SetText("Level " .. self.level .. " of " .. #LEVELS .. "  ·  " .. self.shownSecond .. " / " .. self.par .. "s")
end

--------------------------------------------------
-- States
--------------------------------------------------
function G:Reset()
    self.lives = START_LIVES
    self.level = 1
    self.gold = 0
    self.held = false
    self:LoadLevel()
end

function G:Clear()
    self.held = false
end

function G:Press()
    self.held = true
    self.jumpAt = self.time
end

function G:Release()
    self.held = false
end

function G:LoseLife(text)
    self.lives = self.lives - 1
    if self.lives <= 0 then
        self:GameOver(false)
        return
    end
    PlaySound(SOUNDS.NEGATIVE_CLICK)
    self:Wait(text, function() G:Spawn() end)
end

function G:LevelDone()
    local bonus = zo_max(0, zo_floor(self.par - self.levelTime)) * SECOND_POINTS
    self.score = self.score + LEVEL_POINTS + bonus
    if self.level >= #LEVELS then
        self:GameOver(true)
        return
    end
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    self:Wait("Level " .. self.level .. " cleared!\nTime bonus: +" .. bonus, function()
        G.level = G.level + 1
        G:LoadLevel()
    end)
end

function G:AddGold(count, x, y)
    local before = zo_floor(self.gold / GOLD_LIFE)
    self.gold = self.gold + count
    self.score = self.score + count * COIN_POINTS
    if count > 1 then self:Pop(self.world, (x + 0.5) * TILE, y * TILE, "+" .. count * COIN_POINTS) end
    if zo_floor(self.gold / GOLD_LIFE) > before then
        self.lives = self.lives + 1
        self:Pop(self.world, (x + 0.5) * TILE, (y - 1) * TILE, "Extra life!")
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    end
    self:RefreshLabels()
end

--------------------------------------------------
-- Moving
--------------------------------------------------
function G:MoveMovers(dt)
    for i = 1, #self.movers do
        local mover = self.movers[i]
        local angle = self.levelTime * mover.speed
        local x = mover.homeX + mover.sideways / 2 * (1 - math.cos(angle))
        local y = mover.homeY + mover.upDown * math.cos(angle)
        mover.dx, mover.dy = x - mover.x, y - mover.y
        mover.x, mover.y = x, y
    end
end

function G:BumpChest(p, row)
    if row < 0 then return end
    local spots = { zo_floor(p.x + PLAYER_W / 2), zo_floor(p.x), zo_floor(p.x + PLAYER_W - 0.0001) }
    for i = 1, #spots do
        if self:Cell(spots[i], row) == CHEST then
            local index = row * self.width + spots[i]
            self.map[index] = OPENED
            if self.chests[index] then self.chests[index]:SetColor(0.35, 0.33, 0.4, 1) end
            self:AddGold(CHEST_GOLD, spots[i], row - 0.6)
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            return
        end
    end
end

function G:MovePlayer(dt)
    local p = self.p
    local ride = p.ride
    if ride then
        if not self:Hits(p.x + ride.dx, p.y) then p.x = p.x + ride.dx end
        p.y = ride.y - PLAYER_H
    end

    local target = 0
    if math.abs(self.stickX) > STICK_DEAD then
        target = (self.stickX > 0 and 1 or -1) * RUN_SPEED * zo_min(1, math.abs(self.stickX) * 1.25)
    end
    if p.vx < target then
        p.vx = zo_min(target, p.vx + RUN_ACCEL * dt)
    else
        p.vx = zo_max(target, p.vx - RUN_ACCEL * dt)
    end

    if self.jumpAt >= 0 and self.time - self.jumpAt <= JUMP_BUFFER and (p.ground or self.time - self.groundAt <= COYOTE_TIME) then
        p.vy, p.ground, p.ride, p.bounced = -JUMP_SPEED, false, nil, false
        ride = nil
        self.jumpAt, self.groundAt = -1, -1
        PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    end
    local floaty = p.vy < 0 and (self.held or p.bounced)
    p.vy = zo_min(p.vy + (floaty and GRAVITY_HOLD or GRAVITY) * dt, MAX_FALL)

    local nx = p.x + p.vx * dt
    if self:Hits(nx, p.y) then
        if p.vx > 0 then
            nx = zo_floor(nx + PLAYER_W) - PLAYER_W - 0.0001
        elseif p.vx < 0 then
            nx = zo_floor(nx) + 1
        end
        p.vx = 0
    end
    p.x = nx

    local ny = p.y + p.vy * dt
    p.ground, p.ride = false, nil
    if self:Hits(p.x, ny) then
        if p.vy > 0 then
            ny = zo_floor(ny + PLAYER_H) - PLAYER_H
            p.ground, p.bounced = true, false
            self.groundAt = self.time
        elseif p.vy < 0 then
            ny = zo_floor(ny) + 1
            self:BumpChest(p, ny - 1)
        end
        p.vy = 0
    elseif p.vy >= 0 then
        for i = 1, #self.movers do
            local mover = self.movers[i]
            local over = p.x + PLAYER_W > mover.x and p.x < mover.x + mover.width
            local wasAbove = mover == ride or p.y + PLAYER_H <= mover.y - zo_min(0, mover.dy) + 0.07
            if over and wasAbove and ny + PLAYER_H >= mover.y - (mover == ride and 0.2 or 0) then
                ny = mover.y - PLAYER_H
                p.vy, p.ground, p.ride, p.bounced = 0, true, mover, false
                self.groundAt = self.time
                break
            end
        end
    end
    p.y = ny
end

function G:MoveEnemy(enemy, dt)
    enemy.clock = enemy.clock + dt
    if enemy.kind == "fly" then
        enemy.x = enemy.homeX + math.sin(enemy.clock * 1.1) * 3
        enemy.y = enemy.homeY + math.sin(enemy.clock * 2.6) * 1.1
        return
    end
    local speed = ENEMY_SPEED + (self.level - 1) * 0.2
    if enemy.kind == "hop" then
        local part = (enemy.clock % HOP_EVERY) / HOP_TIME
        enemy.y = enemy.homeY - (part < 1 and 4 * HOP_HEIGHT * part * (1 - part) or 0)
        speed = speed * 0.7
    end
    local nx = enemy.x + enemy.dir * speed * dt
    local front = zo_floor(enemy.dir > 0 and nx + ENEMY_SIZE or nx)
    local row = zo_floor(enemy.homeY + 0.4)
    if self:Cell(front, row) or not self:IsSolid(front, row + 1) then
        enemy.dir = -enemy.dir
    else
        enemy.x = nx
    end
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:CheckPickups(p)
    for i = 1, #self.pickups do
        local pickup = self.pickups[i]
        if not pickup.taken and p.x < pickup.x + 0.8 and p.x + PLAYER_W > pickup.x + 0.2
            and p.y < pickup.y + 0.8 and p.y + PLAYER_H > pickup.y + 0.2 then
            pickup.taken = true
            pickup.control:SetHidden(true)
            if pickup.power then
                self.shieldEnd = self.time + SHIELD_TIME
                self.score = self.score + POWER_POINTS
                PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            else
                self:AddGold(1, pickup.x, pickup.y)
            end
        end
    end
end

function G:CheckEnemies(p, feet, dt)
    for i = 1, #self.enemies do
        local enemy = self.enemies[i]
        if enemy.alive and math.abs(enemy.x - p.x) < ACTIVE_RANGE then
            self:MoveEnemy(enemy, dt)
            if p.x < enemy.x + ENEMY_SIZE and p.x + PLAYER_W > enemy.x and p.y < enemy.y + ENEMY_SIZE and p.y + PLAYER_H > enemy.y then
                local stomp = p.vy > 0 and feet <= enemy.y + (enemy.kind == "walk" and 0.35 or 0.5)
                if not stomp and self.shieldEnd <= self.time then
                    self:LoseLife("Ouch!")
                    return
                end
                enemy.alive = false
                enemy.control:SetHidden(true)
                self.score = self.score + ENEMY_POINTS
                self:Pop(self.world, (enemy.x + 0.4) * TILE, enemy.y * TILE, "+" .. ENEMY_POINTS)
                PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
                if stomp then p.vy = self.held and -JUMP_SPEED or -BOUNCE_SPEED end
            end
        end
    end
end

function G:CheckFloor(p)
    local c, r = zo_floor(p.x + PLAYER_W / 2), zo_floor(p.y + PLAYER_H - 0.05)
    local cell = self:Cell(c, r)
    if cell == PAD and p.vy >= 0 then
        p.vy, p.bounced, p.ride, p.ground = -PAD_SPEED, true, nil, false
        self.groundAt = -1
        PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    elseif cell == SPIKE and p.y + PLAYER_H > r + 0.45 and self.shieldEnd <= self.time then
        self:LoseLife("Ouch!")
    end
end

function G:Update(dt)
    self.levelTime = self.levelTime + dt
    self:MoveMovers(dt)
    local p = self.p
    local feet = p.y + PLAYER_H
    self:MovePlayer(dt)
    self:CheckFloor(p)
    if self.state ~= self.STATE_PLAYING then return end
    self:CheckEnemies(p, feet, dt)
    if self.state ~= self.STATE_PLAYING then return end
    self:CheckPickups(p)
    for i = 1, #self.flags do
        local flag = self.flags[i]
        if not flag.reached and p.x > flag.x then
            flag.reached = true
            flag.control:SetColor(self.ownR, self.ownG, self.ownB, 1)
            self.spawnX, self.spawnY = flag.x + 0.15, flag.y + 1 - PLAYER_H
            self:Pop(self.world, (flag.x + 0.5) * TILE, (flag.y - 3) * TILE, "Spot saved!")
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        end
    end
    if p.y > ROWS + 1 then
        self:LoseLife("You fell!")
    elseif p.x + PLAYER_W >= self.goalX + 0.3 then
        self:LevelDone()
    end
end

function G:Advance(step)
    while step > 0 and self.state == self.STATE_PLAYING do
        local dt = zo_min(SUBSTEP, step)
        step = step - dt
        self:Update(dt)
    end
    self:Draw()
    self:ShowScore()
    if zo_floor(self.levelTime) ~= self.shownSecond then self:RefreshLabels() end
end

function G:ReadStick()
    self.stickX = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK) or 0
end

--------------------------------------------------
-- Text
--------------------------------------------------
function G:ReadyText()
    return "Move with " .. ME:Stick() .. ".\nPress " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to jump, hold it to jump higher.\n"
        .. "Jump on the other alliances and reach your banner.\n"
        .. "Hit " .. zo_iconFormat(GF.TEX_CHEST, 36, 36) .. " from below for gold.\n"
        .. zo_iconFormat(GF.ICON_POWER, 36, 36) .. " makes you safe for a few seconds."
end

function G:Description()
    return "Run and jump your alliance's symbol through " .. #LEVELS .. " levels to reach your banner."
end

function G:RuleLines()
    return {
        "Gold is 10 points, and every " .. GOLD_LIFE .. " gold gives you a life",
        "Hit " .. zo_iconFormat(GF.TEX_CHEST, 32, 32) .. " from below for " .. CHEST_GOLD .. " gold",
        "Jump on the other alliances for 100 points, but touching them any other way costs a life",
        "Spikes and falling into a gap cost a life too",
        zo_iconFormat(GF.ICON_POWER, 32, 32) .. " makes you safe from enemies and spikes for a few seconds",
        "Flags save your spot, so you come back there when you lose a life",
        "Reaching your banner is 500 points, plus 10 for every second you finish before the time at the top right",
        "You start with 3 lives",
    }
end

function G:ControlLines()
    return {
        "Move with " .. ME:Stick(),
        "Press " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to jump, hold it to jump higher",
    }
end
