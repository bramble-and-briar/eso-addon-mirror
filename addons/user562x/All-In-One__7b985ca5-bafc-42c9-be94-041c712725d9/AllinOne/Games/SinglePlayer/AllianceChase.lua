local ME = AllinOne
local GF = ME.GameFrame

--------------------------------------------------
-- Config
--------------------------------------------------
local G = ME.ArcadeGame:New("AllianceChase", {
    title   = "Alliance Chase",
    bestKey = "chaseBest",
})

local MAZES = {
    {
        "########################",
        "#o.........##.........o#",
        "#.##.#####.##.#####.##.#",
        "#......................#",
        "#.##.#.##########.#.##.#",
        "#....#............#....#",
        "####.#.####--####.#.####",
        "T   .#.#PPPPPPPP#.#.   T",
        "####.#.##########.#.####",
        "#..........S...........#",
        "#.##.###.#....#.###.##.#",
        "#o.#................#.o#",
        "#..#.#.###.##.###.#.#..#",
        "#....#............#....#",
        "########################",
    },
    {
        "########################",
        "#o....................o#",
        "#.####.###.##.###.####.#",
        "#.#....#...##...#....#.#",
        "#.#.##.#.######.#.##.#.#",
        "#....#............#....#",
        "####.#.####--####.#.####",
        "T   .#.#PPPPPPPP#.#.   T",
        "####.#.##########.#.####",
        "#..........S...........#",
        "#.##.###.######.###.##.#",
        "#o#..#.....##.....#..#o#",
        "#.#.##.###.##.###.##.#.#",
        "#......................#",
        "########################",
    },
    {
        "########################",
        "#o...#............#...o#",
        "#.##.#.###.##.###.#.##.#",
        "#.#....###....###....#.#",
        "#.#.##.###.##.###.##.#.#",
        "#....#............#....#",
        "####.#.####--####.#.####",
        "T   .#.#PPPPPPPP#.#.   T",
        "####.#.##########.#.####",
        "#..........S...........#",
        "#.#.##.###.##.###.##.#.#",
        "#o..#......##......#..o#",
        "#.#.#.####.##.####.#.#.#",
        "#......................#",
        "########################",
    },
}

local COLS         = 24
local ROWS         = 15
local TILE         = 45
local AREA_W       = GF.WORLD_W
local AREA_H       = GF.WORLD_H
local OFFSET_X     = (AREA_W - COLS * TILE) / 2
local OFFSET_Y     = (AREA_H - ROWS * TILE) / 2

local ACTOR_SIZE   = 38
local COIN_SIZE    = 16
local POWER_SIZE   = 32
local CHEST_SIZE   = 40
local EDGE         = 3

local START_LIVES  = 3
local HIT_DISTANCE = 0.6
local SNAP         = 0.0002
local PEN_WAIT     = 3

local PLAYER_SPEED     = 6
local PLAYER_SPEED_UP  = 0.2
local PLAYER_SPEED_MAX = 7.5
local ENEMY_SPEED      = 5
local ENEMY_SPEED_UP   = 0.35
local ENEMY_SPEED_MAX  = 7.2
local SCARED_SPEED     = 3.2
local SCARED_TIME      = 7
local SCARED_TIME_DOWN = 0.5
local SCARED_TIME_MIN  = 3
local SCARED_FLASH     = 2
local HUNT_TIME        = 20
local REST_TIME        = 5
local CHEST_TIME       = 10

local COIN_POINTS   = 10
local POWER_POINTS  = 50
local ENEMY_POINTS  = 200
local CHEST_POINTS  = 500

local START_X, START_Y = 11, 9
local DOOR_Y        = 5
local DOOR_XS       = { 11, 12 }
local PEN_SLOTS     = { { 9, 7 }, { 10, 7 }, { 13, 7 }, { 14, 7 } }
local RELEASE_GAPS  = { 0, 3, 6, 9 }
local CORNERS       = { { COLS - 2, 1 }, { 1, 1 }, { COLS - 2, ROWS - 2 }, { 1, ROWS - 2 } }

local FONT_SIDE = "$(GAMEPAD_BOLD_FONT)|34|soft-shadow-thick"

local DIRECTIONS = {
    { dx = 0,  dy = -1 },
    { dx = -1, dy = 0 },
    { dx = 0,  dy = 1 },
    { dx = 1,  dy = 0 },
}

local maze    = MAZES[1]
local player  = { x = 0, y = 0, dx = 0, dy = 0 }
local enemies = {}
local coinAt  = {}
local powers  = {}
local options = {}
local pools   = { wall = {}, edge = {}, coin = {} }
local used    = { wall = 0, edge = 0, coin = 0 }

--------------------------------------------------
-- Maze
--------------------------------------------------
local function Cell(c, r)
    local row = maze[r + 1]
    if not row then return "#" end
    c = c % COLS
    return row:sub(c + 1, c + 1)
end

local function Wall(c, r)
    return c >= 0 and c < COLS and r >= 0 and r < ROWS and Cell(c, r) == "#"
end

local function Walkable(c, r)
    local ch = Cell(c, r)
    return ch ~= "#" and ch ~= "P" and ch ~= "-"
end

local function Round(v)
    return zo_floor(v + 0.5)
end

local function CellCenter(x, y)
    return OFFSET_X + x * TILE + TILE / 2, OFFSET_Y + y * TILE + TILE / 2
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function Take(kind)
    used[kind] = used[kind] + 1
    local item = pools[kind][used[kind]]
    if not item then
        local name = G.uiName .. kind .. used[kind]
        if kind == "coin" then
            item = GF.Picture(name, G.area, 4)
        else
            item = GF.Solid(name, G.area, kind == "wall" and 2 or 3)
        end
        pools[kind][used[kind]] = item
    end
    item:ClearAnchors()
    item:SetHidden(false)
    return item
end

local function PlaceRect(kind, left, top, width, height)
    local item = Take(kind)
    item:SetAnchor(TOPLEFT, G.area, TOPLEFT, OFFSET_X + left, OFFSET_Y + top)
    item:SetDimensions(width, height)
    return item
end

local function DrawEdges(r, g, b)
    r, g, b = r * 0.8, g * 0.8, b * 0.8
    for side = -1, 1, 2 do
        for row = 0, ROWS - 1 do
            local c = 0
            while c < COLS do
                local start = c
                while Wall(c, row) and not Wall(c, row + side) do c = c + 1 end
                if c > start then
                    PlaceRect("edge", start * TILE, side < 0 and row * TILE or (row + 1) * TILE - EDGE, (c - start) * TILE, EDGE):SetCenterColor(r, g, b, 1)
                else
                    c = c + 1
                end
            end
        end
        for col = 0, COLS - 1 do
            local row = 0
            while row < ROWS do
                local start = row
                while Wall(col, row) and not Wall(col + side, row) do row = row + 1 end
                if row > start then
                    PlaceRect("edge", side < 0 and col * TILE or (col + 1) * TILE - EDGE, start * TILE, EDGE, (row - start) * TILE):SetCenterColor(r, g, b, 1)
                else
                    row = row + 1
                end
            end
        end
    end
end

local function DrawWalls()
    local covered = {}
    for r = 0, ROWS - 1 do
        for c = 0, COLS - 1 do
            if Wall(c, r) and not covered[r * COLS + c] then
                local width = 1
                while Wall(c + width, r) and not covered[r * COLS + c + width] do width = width + 1 end
                local height = 1
                local more = true
                while more do
                    for i = 0, width - 1 do
                        if not Wall(c + i, r + height) or covered[(r + height) * COLS + c + i] then more = false break end
                    end
                    if more then height = height + 1 end
                end
                for y = 0, height - 1 do
                    for x = 0, width - 1 do covered[(r + y) * COLS + c + x] = true end
                end
                PlaceRect("wall", c * TILE, r * TILE, width * TILE, height * TILE):SetCenterColor(0.11, 0.13, 0.21, 1)
            end
        end
    end
end

function G:LoadMaze()
    maze = MAZES[(self.level - 1) % #MAZES + 1]
    for kind in pairs(used) do used[kind] = 0 end
    DrawWalls()
    DrawEdges(ME:AllianceColor(GetUnitAlliance("player")))
    coinAt = {}
    powers = {}
    self.left = 0
    for r = 0, ROWS - 1 do
        for c = 0, COLS - 1 do
            local ch = Cell(c, r)
            if ch == "." or ch == "o" then
                local power = ch == "o"
                local coin = Take("coin")
                local size = power and POWER_SIZE or COIN_SIZE
                coin:SetTexture(power and GF.ICON_POWER or GF.ICON_GOLD)
                coin:SetDimensions(size, size)
                local x, y = CellCenter(c, r)
                coin:SetAnchor(CENTER, self.area, TOPLEFT, x, y)
                coinAt[r * COLS + c] = coin
                if power then powers[#powers + 1] = coin end
                self.left = self.left + 1
            end
        end
    end
    self.half = zo_floor(self.left / 2)
    self.chestEnd = nil
    self.chest:SetHidden(true)
    for kind, pool in pairs(pools) do
        for i = used[kind] + 1, #pool do pool[i]:SetHidden(true) end
    end
end

function G:Build(area)
    local backing = GF.Solid(self.uiName .. "Back", area, 1)
    backing:SetCenterColor(0.01, 0.01, 0.02, 0.88)
    backing:SetAnchor(TOPLEFT, area, TOPLEFT, OFFSET_X, OFFSET_Y)
    backing:SetDimensions(COLS * TILE, ROWS * TILE)

    local door = GF.Solid(self.uiName .. "Door", area, 2)
    door:SetCenterColor(0.6, 0.6, 0.6, 1)
    door:SetAnchor(TOPLEFT, area, TOPLEFT, OFFSET_X + DOOR_XS[1] * TILE, OFFSET_Y + 6.5 * TILE - 3)
    door:SetDimensions(TILE * 2, 6)

    self.chest = GF.Picture(self.uiName .. "Chest", area, 5, GF.TEX_CHEST)
    self.chest:SetDimensions(CHEST_SIZE, CHEST_SIZE)
    local x, y = CellCenter(START_X, START_Y)
    self.chest:SetAnchor(CENTER, area, TOPLEFT, x, y)

    for i = 1, #PEN_SLOTS do
        local icon = GF.Picture(self.uiName .. "Enemy" .. i, area, 8)
        icon:SetDimensions(ACTOR_SIZE, ACTOR_SIZE)
        enemies[i] = { control = icon, kind = i, x = 0, y = 0, dx = 0, dy = 0, inPen = true, release = 0 }
    end
    self.player = GF.Picture(self.uiName .. "Player", area, 9)
    self.player:SetDimensions(ACTOR_SIZE, ACTOR_SIZE)

    self.livesLabel = GF.NewLabel(self.uiName .. "Lives", area, FONT_SIDE)
    self.livesLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.livesLabel:SetAnchor(CENTER, area, TOPLEFT, OFFSET_X / 2, AREA_H / 2)
    self.levelLabel = GF.NewLabel(self.uiName .. "Level", area, FONT_SIDE)
    self.levelLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.levelLabel:SetAnchor(CENTER, area, TOPLEFT, AREA_W - OFFSET_X / 2, AREA_H / 2)
end

function G:ApplyAlliances()
    local own = GetUnitAlliance("player")
    self.player:SetTexture(GF.AllianceIcon(own))
    self.player:SetColor(ME:AllianceColor(own))
    local list = GF.Enemies()
    for i = 1, #enemies do
        local enemy = enemies[i]
        local alliance = list[(i - 1) % 2 + 1]
        enemy.r, enemy.g, enemy.b = ME:AllianceColor(alliance)
        enemy.control:SetTexture(GF.AllianceIcon(alliance))
    end
end

function G:RefreshLabels()
    self.levelLabel:SetText("Level\n" .. self.level)
    self.livesLabel:SetText("Lives\n" .. self:LivesText())
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
local function Place(control, x, y)
    local px, py = CellCenter(x, y)
    control:ClearAnchors()
    control:SetAnchor(CENTER, G.area, TOPLEFT, px, py)
    control:SetHidden(x < -0.5 or x > COLS - 0.5)
end

function G:DrawActors()
    local now = self.time
    local flashing = self.scaredEnd - now < SCARED_FLASH and zo_floor(now * 4) % 2 == 0
    for i = 1, #enemies do
        local enemy = enemies[i]
        if enemy.inPen then
            Place(enemy.control, PEN_SLOTS[i][1], PEN_SLOTS[i][2] + math.sin(now * 3 + i) * 0.15)
            enemy.control:SetColor(enemy.r, enemy.g, enemy.b, enemy.waiting and 0.4 or 1)
        else
            Place(enemy.control, enemy.x, enemy.y)
            if enemy.scared and not flashing then
                enemy.control:SetColor(1, 1, 1, 1)
            else
                enemy.control:SetColor(enemy.r, enemy.g, enemy.b, 1)
            end
        end
    end
    local pulse = POWER_SIZE + math.sin(now * 6) * 4
    for i = 1, #powers do powers[i]:SetDimensions(pulse, pulse) end
end

--------------------------------------------------
-- Setup
--------------------------------------------------
function G:ResetPositions()
    player.x, player.y, player.dx, player.dy = START_X, START_Y, 0, 0
    self.want = nil
    self.scaredEnd = 0
    self.huntStart = self.time
    for i = 1, #enemies do
        local enemy = enemies[i]
        enemy.inPen, enemy.waiting, enemy.scared = true, false, false
        enemy.dx, enemy.dy = 0, 0
        enemy.release = self.time + RELEASE_GAPS[i]
    end
    Place(self.player, player.x, player.y)
    self:DrawActors()
end

function G:Reset()
    self.lives = START_LIVES
    self.level = 1
    self.chain = 0
    self:LoadMaze()
    self:ResetPositions()
end

function G:OnStart()
    self:ResetPositions()
    self.want = self.startWant
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
end

--------------------------------------------------
-- Movement
--------------------------------------------------
local function Move(entity, distance, choose)
    local guard = 0
    while distance > 0 and guard < 8 do
        guard = guard + 1
        if entity.dx == 0 and entity.dy == 0 then
            choose(entity)
            if entity.dx == 0 and entity.dy == 0 then return end
        end
        local horizontal = entity.dx ~= 0
        local pos = horizontal and entity.x or entity.y
        local dir = horizontal and entity.dx or entity.dy
        local target = dir > 0 and (zo_floor(pos + 0.0001) + 1) or (math.ceil(pos - 0.0001) - 1)
        local remaining = math.abs(target - pos)
        local arrived = distance >= remaining - SNAP
        if arrived then
            pos = target
            distance = zo_max(0, distance - remaining)
        else
            pos = pos + dir * distance
            distance = 0
        end
        if horizontal then
            entity.x = pos
            if pos < 0 and arrived then entity.x = pos + COLS elseif pos >= COLS then entity.x = pos - COLS end
        else
            entity.y = pos
        end
        if arrived then choose(entity) end
    end
end

local function CanReverse(entity)
    if entity.dx == 0 and entity.dy == 0 then return false end
    local cx, cy = Round(entity.x), Round(entity.y)
    if math.abs(entity.x - cx) > 0.0001 or math.abs(entity.y - cy) > 0.0001 then return true end
    return Walkable(cx - entity.dx, cy - entity.dy)
end

local function ChoosePlayer(entity)
    local cx, cy = Round(entity.x), Round(entity.y)
    local want = G.want
    if want and Walkable(cx + want.dx, cy + want.dy) then
        entity.dx, entity.dy = want.dx, want.dy
    elseif not Walkable(cx + entity.dx, cy + entity.dy) then
        entity.dx, entity.dy = 0, 0
    end
end

local function EnemyTarget(enemy)
    local px, py = Round(player.x), Round(player.y)
    if (G.time - G.huntStart) % (HUNT_TIME + REST_TIME) > HUNT_TIME then
        return CORNERS[enemy.kind][1], CORNERS[enemy.kind][2]
    end
    if enemy.kind == 2 then
        return px + player.dx * 4, py + player.dy * 4
    elseif enemy.kind == 3 then
        if (enemy.x - px) ^ 2 + (enemy.y - py) ^ 2 < 36 then return CORNERS[3][1], CORNERS[3][2] end
    elseif enemy.kind == 4 and math.random() < 0.5 then
        return math.random(0, COLS - 1), math.random(0, ROWS - 1)
    end
    return px, py
end

local function ChooseEnemy(enemy)
    local cx, cy = Round(enemy.x), Round(enemy.y)
    local count = 0
    for i = 1, #DIRECTIONS do
        local d = DIRECTIONS[i]
        local reverse = d.dx == -enemy.dx and d.dy == -enemy.dy and (enemy.dx ~= 0 or enemy.dy ~= 0)
        if not reverse and Walkable(cx + d.dx, cy + d.dy) then
            count = count + 1
            options[count] = d
        end
    end
    if count == 0 then
        enemy.dx, enemy.dy = -enemy.dx, -enemy.dy
        return
    end
    local pick
    if enemy.scared then
        pick = options[math.random(1, count)]
    else
        local tx, ty = EnemyTarget(enemy)
        local bestDistance
        for i = 1, count do
            local d = options[i]
            local distance = (cx + d.dx - tx) ^ 2 + (cy + d.dy - ty) ^ 2
            if not bestDistance or distance < bestDistance then bestDistance, pick = distance, d end
        end
    end
    enemy.dx, enemy.dy = pick.dx, pick.dy
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:Scare()
    self.scaredEnd = self.time + zo_max(SCARED_TIME - (self.level - 1) * SCARED_TIME_DOWN, SCARED_TIME_MIN)
    self.chain = 0
    for i = 1, #enemies do
        local enemy = enemies[i]
        if not enemy.inPen then
            enemy.scared = true
            if CanReverse(enemy) then enemy.dx, enemy.dy = -enemy.dx, -enemy.dy end
        end
    end
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
end

function G:Collect()
    local cx, cy = Round(player.x), Round(player.y)
    if math.abs(player.x - cx) > 0.3 or math.abs(player.y - cy) > 0.3 then return end
    local index = cy * COLS + cx % COLS
    if self.chestEnd and cx == START_X and cy == START_Y then
        self.chestEnd = nil
        self.chest:SetHidden(true)
        self.score = self.score + CHEST_POINTS
        local x, y = CellCenter(START_X, START_Y)
        self:Pop(self.area, x, y - 34, "+" .. CHEST_POINTS)
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    end
    local coin = coinAt[index]
    if not coin then return end
    coinAt[index] = nil
    coin:SetHidden(true)
    self.left = self.left - 1
    if Cell(cx, cy) == "o" then
        self.score = self.score + POWER_POINTS
        for i = #powers, 1, -1 do
            if powers[i] == coin then table.remove(powers, i) end
        end
        self:Scare()
    else
        self.score = self.score + COIN_POINTS
    end
    if self.left == self.half then
        self.chestEnd = self.time + CHEST_TIME
        self.chest:SetHidden(false)
    end
    if self.left <= 0 then
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        self:Wait("Level " .. self.level .. " cleared!", function()
            G.level = G.level + 1
            G:LoadMaze()
            G:ResetPositions()
        end)
    end
end

function G:CheckHits()
    for i = 1, #enemies do
        local enemy = enemies[i]
        if not enemy.inPen and (enemy.x - player.x) ^ 2 + (enemy.y - player.y) ^ 2 < HIT_DISTANCE ^ 2 then
            if enemy.scared then
                self.chain = self.chain + 1
                local points = zo_floor(ENEMY_POINTS * 2 ^ (self.chain - 1))
                self.score = self.score + points
                local x, y = CellCenter(enemy.x, enemy.y)
                self:Pop(self.area, x, y - 30, "+" .. points)
                enemy.inPen, enemy.waiting, enemy.scared = true, true, false
                enemy.dx, enemy.dy = 0, 0
                enemy.release = self.time + PEN_WAIT
                PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            else
                self.lives = self.lives - 1
                if self.lives <= 0 then
                    self:GameOver()
                else
                    PlaySound(SOUNDS.NEGATIVE_CLICK)
                    self:Wait("Caught!", function() G:ResetPositions() end)
                end
                return
            end
        end
    end
end

function G:Idle()
    self:DrawActors()
end

function G:Advance(step)
    local want = self.want
    if want and want.dx == -player.dx and want.dy == -player.dy and CanReverse(player) then
        player.dx, player.dy = want.dx, want.dy
    end
    Move(player, zo_min(PLAYER_SPEED + (self.level - 1) * PLAYER_SPEED_UP, PLAYER_SPEED_MAX) * step, ChoosePlayer)
    Place(self.player, player.x, player.y)
    if self.chestEnd and self.time >= self.chestEnd then
        self.chestEnd = nil
        self.chest:SetHidden(true)
    end
    self:Collect()
    self:ShowScore()
    if self.state ~= self.STATE_PLAYING then return end

    local speed = zo_min(ENEMY_SPEED + (self.level - 1) * ENEMY_SPEED_UP, ENEMY_SPEED_MAX)
    local scaredOver = self.scaredEnd <= self.time
    for i = 1, #enemies do
        local enemy = enemies[i]
        if scaredOver then enemy.scared = false end
        if enemy.inPen then
            if self.time >= enemy.release then
                enemy.inPen, enemy.waiting = false, false
                enemy.x, enemy.y = DOOR_XS[(i - 1) % 2 + 1], DOOR_Y
                enemy.dx, enemy.dy = (i % 2 == 0) and 1 or -1, 0
            end
        else
            Move(enemy, (enemy.scared and SCARED_SPEED or speed) * step, ChooseEnemy)
        end
    end
    self:DrawActors()
    self:CheckHits()
    self:ShowScore()
end

--------------------------------------------------
-- Input
--------------------------------------------------
function G:Move(dx, dy)
    if self.paused then return end
    local pick
    for i = 1, #DIRECTIONS do
        if DIRECTIONS[i].dx == dx and DIRECTIONS[i].dy == dy then pick = DIRECTIONS[i] end
    end
    if self.state == self.STATE_READY then
        self.startWant = pick
        self:Start()
        self.startWant = nil
    end
    self.want = pick
end

--------------------------------------------------
-- Text
--------------------------------------------------
function G:ReadyText()
    return "Move with " .. ME:Stick() .. " or the D-pad.\nCollect all the gold and get away from the other alliances.\n"
        .. zo_iconFormat(GF.ICON_POWER, 36, 36) .. " turns them white for a few seconds so you can chase them."
end

function G:Description()
    return "Run your alliance's symbol through 3 mazes, collecting gold while the other alliances chase you."
end

function G:RuleLines()
    return {
        "Gold is 10 points",
        zo_iconFormat(GF.ICON_POWER, 32, 32) .. " turns them white for a few seconds so you can chase them, for 200, 400, 800 and 1,600 points",
        "They flash back to their color just before it ends",
        zo_iconFormat(GF.TEX_CHEST, 32, 32) .. " shows up once in every level for 10 seconds, for 500 points",
        "They stop chasing you for 5 seconds every now and then",
        "You have 3 lives",
        "Clear the maze to go to the next one, where they get faster",
    }
end

function G:ControlLines()
    return { "Move with " .. ME:Stick() .. " or the D-pad" }
end
