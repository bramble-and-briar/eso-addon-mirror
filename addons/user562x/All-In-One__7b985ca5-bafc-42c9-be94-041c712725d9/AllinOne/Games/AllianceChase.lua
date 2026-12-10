local ME = AllinOne
local AC = {}
ME.AllianceChase = AC

--------------------------------------------------
-- Config
--------------------------------------------------
AC.defaults = {
    chaseBest = 0,
}

AC.moving = false

local SCENE_NAME   = ME.name .. "_AllianceChase"
local UPDATE_NAME  = ME.name .. "_AllianceChaseTick"
local NAME         = ME.name .. "_Chase"

local MAZE = {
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
}

local COLS         = #MAZE[1]
local ROWS         = #MAZE
local TILE         = 45
local AREA_W       = 1100
local AREA_H       = 680
local HEADER_H     = 84
local GROUND_H     = 44
local PANEL_H      = HEADER_H + AREA_H + GROUND_H
local PANEL_CORNER = 18
local OFFSET_X     = (AREA_W - COLS * TILE) / 2
local OFFSET_Y     = (AREA_H - ROWS * TILE) / 2

local PLAYER_SIZE  = 38
local ENEMY_SIZE   = 38
local COIN_SIZE    = 16
local POWER_SIZE   = 32
local LIFE_SIZE    = 28

local START_LIVES  = 3
local MAX_STEP     = 0.05
local HIT_DISTANCE = 0.6
local RESTART_WAIT = 0.6
local PAUSE_TIME   = 1.6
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

local COIN_POINTS   = 10
local POWER_POINTS  = 50
local ENEMY_POINTS  = 200

local DOOR_Y         = 5
local DOOR_XS        = { 11, 12 }
local PEN_SLOTS      = { { 9, 7 }, { 10, 7 }, { 13, 7 }, { 14, 7 } }
local RELEASE_GAPS   = { 0, 3, 6, 9 }

local WALL_R, WALL_G, WALL_B = 0.16, 0.19, 0.28

local FONT_SCORE   = "$(GAMEPAD_BOLD_FONT)|64|soft-shadow-thick"
local FONT_SMALL   = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"
local FONT_MESSAGE = "$(GAMEPAD_BOLD_FONT)|40|soft-shadow-thick"

local ALLIANCES = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

local ALLIANCE_BADGES = {
    [ALLIANCE_ALDMERI_DOMINION]    = "EsoUI/Art/Stats/allianceBadge_aldmeri.dds",
    [ALLIANCE_EBONHEART_PACT]      = "EsoUI/Art/Stats/allianceBadge_ebonheart.dds",
    [ALLIANCE_DAGGERFALL_COVENANT] = "EsoUI/Art/Stats/allianceBadge_daggerfall.dds",
}

local ICON_COIN  = "/esoui/art/currency/gold_mipmap.dds"
local ICON_POWER = "/esoui/art/currency/alliancepoints.dds"

local DIRECTIONS = {
    { dx = 0,  dy = -1 },
    { dx = -1, dy = 0 },
    { dx = 0,  dy = 1 },
    { dx = 1,  dy = 0 },
}

local STATE_READY   = 1
local STATE_PLAYING = 2
local STATE_PAUSED  = 3
local STATE_OVER    = 4

local game = {
    state      = STATE_READY,
    score      = 0,
    lives      = START_LIVES,
    level      = 1,
    time       = 0,
    lastMs     = nil,
    overAt     = 0,
    resumeAt   = 0,
    afterPause = nil,
    scaredEnd  = 0,
    chain      = 0,
    left       = 0,
    newBest    = false,
    want       = nil,
    player     = { x = 0, y = 0, dx = 0, dy = 0 },
    enemies    = {},
    coins      = {},
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return ME.savedVariables
end

local function Best()
    return tonumber(SV() and SV().chaseBest) or 0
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

local function Cell(c, r)
    local row = MAZE[r + 1]
    if not row then return "#" end
    c = c % COLS
    return row:sub(c + 1, c + 1)
end

local function Walkable(c, r)
    local ch = Cell(c, r)
    return ch ~= "#" and ch ~= "P" and ch ~= "-"
end

local function Round(v)
    return zo_floor(v + 0.5)
end

local function PlayerSpeed()
    return zo_min(PLAYER_SPEED + (game.level - 1) * PLAYER_SPEED_UP, PLAYER_SPEED_MAX)
end

local function EnemySpeed()
    return zo_min(ENEMY_SPEED + (game.level - 1) * ENEMY_SPEED_UP, ENEMY_SPEED_MAX)
end

local function ScaredTime()
    return zo_max(SCARED_TIME - (game.level - 1) * SCARED_TIME_DOWN, SCARED_TIME_MIN)
end

local function CellCenter(x, y)
    return OFFSET_X + x * TILE + TILE / 2, OFFSET_Y + y * TILE + TILE / 2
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

local function Strip(name, panel, top, height, roundTop)
    local box = ME:CreateRoundBox(name .. "Box", panel, 1)
    box:SetCorner(PANEL_CORNER)
    box:SetFillColor(0.02, 0.02, 0.03, 1)
    box:SetEdgeColor(0, 0, 0, 0)
    box.control:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, top)
    box.control:SetAnchor(BOTTOMRIGHT, panel, TOPRIGHT, 0, top + height)
    local square = Solid(name .. "Square", panel, 1)
    square:SetCenterColor(0.02, 0.02, 0.03, 1)
    local squareTop = roundTop and (top + height - PANEL_CORNER) or top
    square:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, squareTop)
    square:SetAnchor(BOTTOMRIGHT, panel, TOPRIGHT, 0, squareTop + PANEL_CORNER)
    local line = Solid(name .. "Line", panel, 3)
    line:SetCenterColor(0.45, 0.45, 0.45, 1)
    local lineY = roundTop and (top + height - 2) or top
    line:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, lineY)
    line:SetAnchor(BOTTOMRIGHT, panel, TOPRIGHT, 0, lineY + 2)
end

local function NewLabel(name, parent, font)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    label:SetDrawLevel(10)
    return label
end

function AC:CreateWalls()
    local area = self.area
    local count = 0
    for r = 0, ROWS - 1 do
        local c = 0
        while c < COLS do
            if Cell(c, r) == "#" then
                local start = c
                while c < COLS and Cell(c, r) == "#" do c = c + 1 end
                count = count + 1
                local wall = Solid(NAME .. "Wall" .. count, area, 2)
                wall:SetCenterColor(WALL_R, WALL_G, WALL_B, 1)
                wall:SetAnchor(TOPLEFT, area, TOPLEFT, OFFSET_X + start * TILE, OFFSET_Y + r * TILE)
                wall:SetAnchor(BOTTOMRIGHT, area, TOPLEFT, OFFSET_X + c * TILE, OFFSET_Y + (r + 1) * TILE)
            else
                if Cell(c, r) == "-" then
                    local door = Solid(NAME .. "Door" .. c, area, 2)
                    door:SetCenterColor(0.6, 0.6, 0.6, 1)
                    door:SetAnchor(TOPLEFT, area, TOPLEFT, OFFSET_X + c * TILE, OFFSET_Y + r * TILE + TILE / 2 - 3)
                    door:SetAnchor(BOTTOMRIGHT, area, TOPLEFT, OFFSET_X + (c + 1) * TILE, OFFSET_Y + r * TILE + TILE / 2 + 3)
                end
                c = c + 1
            end
        end
    end
end

function AC:CreateCoins()
    local area = self.area
    local coinIcon = ICON_COIN
    local powerIcon = ICON_POWER
    for r = 0, ROWS - 1 do
        for c = 0, COLS - 1 do
            local ch = Cell(c, r)
            if ch == "." or ch == "o" then
                local power = ch == "o"
                local size = power and POWER_SIZE or COIN_SIZE
                local icon = WINDOW_MANAGER:CreateControl(NAME .. "Coin" .. c .. "_" .. r, area, CT_TEXTURE)
                icon:SetTexture(power and powerIcon or coinIcon)
                icon:SetDimensions(size, size)
                icon:SetDrawLevel(4)
                local x, y = CellCenter(c, r)
                icon:SetAnchor(CENTER, area, TOPLEFT, x, y)
                game.coins[c .. "_" .. r] = { control = icon, power = power, eaten = false }
            end
        end
    end
end

function AC:CreateScreen()
    if self.panel then return end
    local panel = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Panel")
    panel:SetDimensions(AREA_W, PANEL_H)
    panel:SetAnchor(CENTER, GuiRoot, CENTER, 0, -30)
    panel:SetHidden(true)
    panel:SetDrawTier(DT_HIGH)
    self.panel = panel

    local box = ME:CreateRoundBox(NAME .. "Box", panel, 0)
    box.control:SetAnchorFill(panel)
    box:SetFillColor(0, 0, 0, 0.88)
    box:SetEdgeColor(0, 0, 0, 0)
    box:SetCorner(PANEL_CORNER)

    Strip(NAME .. "Header", panel, 0, HEADER_H, true)
    Strip(NAME .. "Ground", panel, HEADER_H + AREA_H, GROUND_H, false)

    local frame = ME:CreateRoundBox(NAME .. "Frame", panel, 11)
    frame.control:SetAnchorFill(panel)
    frame:SetFillColor(0, 0, 0, 0)
    frame:SetCorner(PANEL_CORNER)

    local area = WINDOW_MANAGER:CreateControl(NAME .. "Area", panel, CT_CONTROL)
    area:SetDimensions(AREA_W, AREA_H)
    area:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, HEADER_H)
    area:SetDrawLevel(2)
    self.area = area

    self:CreateWalls()
    self:CreateCoins()

    for i = 1, #PEN_SLOTS do
        local icon = WINDOW_MANAGER:CreateControl(NAME .. "Enemy" .. i, area, CT_TEXTURE)
        icon:SetDimensions(ENEMY_SIZE, ENEMY_SIZE)
        icon:SetDrawLevel(8)
        game.enemies[i] = { control = icon, kind = i, x = 0, y = 0, dx = 0, dy = 0, inPen = true, release = 0, scared = false }
    end

    local player = WINDOW_MANAGER:CreateControl(NAME .. "Player", area, CT_TEXTURE)
    player:SetDimensions(PLAYER_SIZE, PLAYER_SIZE)
    player:SetDrawLevel(9)
    self.player = player

    self.scoreLabel = NewLabel(NAME .. "Score", panel, FONT_SCORE)
    self.scoreLabel:SetAnchor(CENTER, panel, TOP, 0, HEADER_H / 2)

    self.titleLabel = NewLabel(NAME .. "Title", panel, FONT_SMALL)
    self.titleLabel:SetAnchor(LEFT, panel, TOPLEFT, 24, HEADER_H / 2)

    self.bestLabel = NewLabel(NAME .. "Best", panel, FONT_SMALL)
    self.bestLabel:SetAnchor(RIGHT, panel, TOPRIGHT, -24, HEADER_H / 2)

    local groundY = HEADER_H + AREA_H + GROUND_H / 2
    self.livesLabel = NewLabel(NAME .. "Lives", panel, FONT_SMALL)
    self.livesLabel:SetAnchor(LEFT, panel, TOPLEFT, 24, groundY)

    self.levelLabel = NewLabel(NAME .. "Level", panel, FONT_SMALL)
    self.levelLabel:SetAnchor(RIGHT, panel, TOPRIGHT, -24, groundY)

    self.messageLabel = NewLabel(NAME .. "Message", panel, FONT_MESSAGE)
    self.messageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetAnchor(CENTER, area, CENTER, 0, 0)
    self.messageLabel:SetDrawLevel(12)

    local shade = Solid(NAME .. "Shade", area, 11)
    shade:SetCenterColor(0, 0, 0, 0.7)
    shade:SetAnchor(TOPLEFT, self.messageLabel, TOPLEFT, -30, -16)
    shade:SetAnchor(BOTTOMRIGHT, self.messageLabel, BOTTOMRIGHT, 30, 16)
    self.shade = shade
end

function AC:ApplyAlliances()
    local own = GetUnitAlliance("player")
    local enemies = Enemies()
    self.player:SetTexture(AllianceIcon(own))
    self.player:SetColor(AllianceColor(own))
    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        enemy.alliance = enemies[(i - 1) % 2 + 1]
        enemy.r, enemy.g, enemy.b = AllianceColor(enemy.alliance)
        enemy.control:SetTexture(AllianceIcon(enemy.alliance))
    end
    self.titleLabel:SetText(ME:Accent("Alliance Chase"))
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
local function Place(control, x, y)
    local px, py = CellCenter(x, y)
    control:ClearAnchors()
    control:SetAnchor(CENTER, AC.area, TOPLEFT, px, py)
    control:SetHidden(x < -0.5 or x > COLS - 0.5)
end

function AC:DrawEnemies()
    local now = game.time
    local flashing = game.scaredEnd - now < SCARED_FLASH and zo_floor(now * 4) % 2 == 0
    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        local control = enemy.control
        if enemy.inPen then
            local slot = PEN_SLOTS[i]
            Place(control, slot[1], slot[2] + math.sin(now * 3 + i) * 0.15)
            control:SetColor(enemy.r or 1, enemy.g or 1, enemy.b or 1, enemy.waiting and 0.4 or 1)
        else
            Place(control, enemy.x, enemy.y)
            if enemy.scared then
                if flashing then
                    control:SetColor(enemy.r or 1, enemy.g or 1, enemy.b or 1, 1)
                else
                    control:SetColor(1, 1, 1, 1)
                end
            else
                control:SetColor(enemy.r or 1, enemy.g or 1, enemy.b or 1, 1)
            end
        end
    end
end

function AC:DrawPowers()
    local pulse = POWER_SIZE + math.sin(game.time * 6) * 4
    for _, coin in pairs(game.coins) do
        if coin.power and not coin.eaten then coin.control:SetDimensions(pulse, pulse) end
    end
end

function AC:RefreshText()
    local state = game.state
    self.scoreLabel:SetText(state == STATE_READY and "" or tostring(game.score))
    self.bestLabel:SetText("Best: " .. Best())
    self.levelLabel:SetText("Level " .. game.level)
    local lives = {}
    local alliance = GetUnitAlliance("player")
    local own = AllianceIcon(alliance)
    for i = 1, game.lives do lives[i] = zo_iconFormatInheritColor(own, LIFE_SIZE, LIFE_SIZE) end
    self.livesLabel:SetText("Lives: |c" .. AllianceHex(alliance) .. table.concat(lives, " ") .. "|r")

    local message = ""
    if state == STATE_READY then
        message = "Move with the left stick or D-pad.\nCollect every coin and get away from the other alliances.\n"
            .. zo_iconFormat(ICON_POWER, 36, 36) .. " turns them white for a few seconds so you can chase them."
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
local function StartPosition()
    for r = 0, ROWS - 1 do
        local c = MAZE[r + 1]:find("S", 1, true)
        if c then return c - 1, r end
    end
    return 11, 9
end

function AC:ResetCoins()
    game.left = 0
    for _, coin in pairs(game.coins) do
        coin.eaten = false
        coin.control:SetHidden(false)
        game.left = game.left + 1
    end
end

function AC:ResetPositions()
    local sx, sy = StartPosition()
    local player = game.player
    player.x, player.y, player.dx, player.dy = sx, sy, 0, 0
    game.want = nil
    game.scaredEnd = 0
    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        enemy.inPen = true
        enemy.waiting = false
        enemy.scared = false
        enemy.dx, enemy.dy = 0, 0
        enemy.release = game.time + RELEASE_GAPS[i]
    end
    Place(self.player, player.x, player.y)
    self:DrawEnemies()
end

function AC:Reset()
    game.state = STATE_READY
    game.score = 0
    game.lives = START_LIVES
    game.level = 1
    game.time = 0
    game.newBest = false
    self:ResetCoins()
    self:ResetPositions()
    self:DrawPowers()
    self:RefreshText()
end

function AC:Pause(text, after)
    game.state = STATE_PAUSED
    game.resumeAt = game.time + PAUSE_TIME
    game.afterPause = after
    self.pauseText = text
    self:RefreshText()
end

function AC:Start()
    if game.state == STATE_OVER then
        if ((GetFrameTimeMilliseconds() / 1000) - game.overAt) < RESTART_WAIT then return end
        self:Reset()
        return
    end
    if game.state == STATE_READY then
        game.state = STATE_PLAYING
        self:ResetPositions()
        self:RefreshText()
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    end
end

function AC:GameOver()
    game.state = STATE_OVER
    game.overAt = (GetFrameTimeMilliseconds() / 1000)
    game.newBest = game.score > Best()
    if game.newBest then SV().chaseBest = game.score end
    self:RefreshText()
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
        if distance < remaining then
            pos = pos + dir * distance
            distance = 0
        else
            pos = target
            distance = distance - remaining
        end
        if horizontal then entity.x = pos else entity.y = pos end
        if distance > 0 or math.abs(pos - Round(pos)) < 0.0001 then
            if horizontal then
                if entity.x < 0 then entity.x = entity.x + COLS elseif entity.x >= COLS then entity.x = entity.x - COLS end
            end
            if math.abs(pos - Round(pos)) < 0.0001 then choose(entity) end
        end
    end
end

local function CanReverse(entity)
    if entity.dx == 0 and entity.dy == 0 then return false end
    local cx, cy = Round(entity.x), Round(entity.y)
    if math.abs(entity.x - cx) > 0.0001 or math.abs(entity.y - cy) > 0.0001 then return true end
    return Walkable(cx - entity.dx, cy - entity.dy)
end

local function ChoosePlayer(player)
    local cx, cy = Round(player.x), Round(player.y)
    local want = game.want
    if want and Walkable(cx + want.dx, cy + want.dy) then
        player.dx, player.dy = want.dx, want.dy
    elseif not Walkable(cx + player.dx, cy + player.dy) then
        player.dx, player.dy = 0, 0
    end
end

local function EnemyTarget(enemy)
    local player = game.player
    local px, py = Round(player.x), Round(player.y)
    if enemy.kind == 2 then
        return px + player.dx * 4, py + player.dy * 4
    elseif enemy.kind == 3 then
        local ex, ey = Round(enemy.x), Round(enemy.y)
        if (ex - px) ^ 2 + (ey - py) ^ 2 < 36 then return 0, ROWS end
    elseif enemy.kind == 4 and math.random() < 0.5 then
        return math.random(0, COLS - 1), math.random(0, ROWS - 1)
    end
    return px, py
end

local function ChooseEnemy(enemy)
    local cx, cy = Round(enemy.x), Round(enemy.y)
    local options = {}
    for i = 1, #DIRECTIONS do
        local d = DIRECTIONS[i]
        local reverse = d.dx == -enemy.dx and d.dy == -enemy.dy and (enemy.dx ~= 0 or enemy.dy ~= 0)
        if not reverse and Walkable(cx + d.dx, cy + d.dy) then options[#options + 1] = d end
    end
    if #options == 0 then
        enemy.dx, enemy.dy = -enemy.dx, -enemy.dy
        return
    end
    local pick
    if enemy.scared then
        pick = options[math.random(1, #options)]
    else
        local tx, ty = EnemyTarget(enemy)
        local bestDistance
        for i = 1, #options do
            local d = options[i]
            local distance = (cx + d.dx - tx) ^ 2 + (cy + d.dy - ty) ^ 2
            if not bestDistance or distance < bestDistance then
                bestDistance, pick = distance, d
            end
        end
    end
    enemy.dx, enemy.dy = pick.dx, pick.dy
end

--------------------------------------------------
-- Game
--------------------------------------------------
function AC:EatAt(x, y)
    local cx, cy = Round(x), Round(y)
    if math.abs(x - cx) > 0.3 or math.abs(y - cy) > 0.3 then return end
    local coin = game.coins[(cx % COLS) .. "_" .. cy]
    if not coin or coin.eaten then return end
    coin.eaten = true
    coin.control:SetHidden(true)
    game.left = game.left - 1
    if coin.power then
        game.score = game.score + POWER_POINTS
        game.scaredEnd = game.time + ScaredTime()
        game.chain = 0
        for i = 1, #game.enemies do
            local enemy = game.enemies[i]
            if not enemy.inPen then
                enemy.scared = true
                if CanReverse(enemy) then enemy.dx, enemy.dy = -enemy.dx, -enemy.dy end
            end
        end
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    else
        game.score = game.score + COIN_POINTS
    end
    self.scoreLabel:SetText(tostring(game.score))
    if game.left <= 0 then
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        self:Pause("Level " .. game.level .. " cleared!", function()
            game.level = game.level + 1
            AC:ResetCoins()
            AC:ResetPositions()
        end)
    end
end

function AC:SendToPen(enemy)
    enemy.inPen = true
    enemy.waiting = true
    enemy.scared = false
    enemy.dx, enemy.dy = 0, 0
    enemy.release = game.time + PEN_WAIT
end

function AC:CheckHits()
    local player = game.player
    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        if not enemy.inPen and (enemy.x - player.x) ^ 2 + (enemy.y - player.y) ^ 2 < HIT_DISTANCE ^ 2 then
            if enemy.scared then
                game.chain = game.chain + 1
                game.score = game.score + zo_floor(ENEMY_POINTS * 2 ^ (game.chain - 1))
                self.scoreLabel:SetText(tostring(game.score))
                self:SendToPen(enemy)
                PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            else
                game.lives = game.lives - 1
                PlaySound(SOUNDS.NEGATIVE_CLICK)
                if game.lives <= 0 then
                    self:GameOver()
                else
                    self:Pause("Caught!", function() AC:ResetPositions() end)
                end
                return
            end
        end
    end
end

function AC:Tick()
    local now = GetFrameTimeMilliseconds()
    local step = game.lastMs and zo_min((now - game.lastMs) / 1000, MAX_STEP) or 0
    game.lastMs = now
    if step <= 0 then return end

    if game.state == STATE_READY then
        game.time = game.time + step
        self:DrawEnemies()
        self:DrawPowers()
        return
    end
    if game.state == STATE_OVER then return end

    game.time = game.time + step
    if game.state == STATE_PAUSED then
        self:DrawEnemies()
        if game.time >= game.resumeAt then
            local after = game.afterPause
            game.afterPause = nil
            game.state = STATE_PLAYING
            if after then after() end
            self:RefreshText()
        end
        return
    end

    local player = game.player
    local want = game.want
    if want and want.dx == -player.dx and want.dy == -player.dy and CanReverse(player) then
        player.dx, player.dy = want.dx, want.dy
    end
    Move(player, PlayerSpeed() * step, ChoosePlayer)
    Place(self.player, player.x, player.y)
    self:EatAt(player.x, player.y)
    if game.state ~= STATE_PLAYING then return end

    local scaredOver = game.scaredEnd <= game.time
    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        if scaredOver then enemy.scared = false end
        if enemy.inPen then
            if game.time >= enemy.release then
                enemy.inPen = false
                enemy.waiting = false
                enemy.x, enemy.y = DOOR_XS[(i - 1) % 2 + 1], DOOR_Y
                enemy.dx, enemy.dy = (i % 2 == 0) and 1 or -1, 0
            end
        else
            Move(enemy, (enemy.scared and SCARED_SPEED or EnemySpeed()) * step, ChooseEnemy)
        end
    end
    self:DrawEnemies()
    self:DrawPowers()
    self:CheckHits()
end

--------------------------------------------------
-- Input
--------------------------------------------------
local function Want(direction)
    game.want = DIRECTIONS[direction]
    if game.state == STATE_READY then AC:Start() end
end

local inputVertical = {
    MoveNext     = function() Want(3) end,
    MovePrevious = function() Want(1) end,
}

local inputHorizontal = {
    MoveNext     = function() Want(4) end,
    MovePrevious = function() Want(2) end,
}

local inputActive = false

local function ActivateInput()
    if inputActive or not (ZO_GamepadFocus and ZO_GamepadFocus.UpdateDirectionalInput) then return end
    inputVertical.UpdateDirectionalInput = ZO_GamepadFocus.UpdateDirectionalInput
    inputHorizontal.UpdateDirectionalInput = ZO_GamepadFocus.UpdateDirectionalInput
    inputVertical.movementController = inputVertical.movementController or ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
    inputHorizontal.movementController = inputHorizontal.movementController or ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
    DIRECTIONAL_INPUT:Activate(inputVertical, AC.panel)
    DIRECTIONAL_INPUT:Activate(inputHorizontal, AC.panel)
    inputActive = true
end

local function DeactivateInput()
    if not inputActive then return end
    DIRECTIONAL_INPUT:Deactivate(inputVertical)
    DIRECTIONAL_INPUT:Deactivate(inputHorizontal)
    inputActive = false
end

--------------------------------------------------
-- Scene
--------------------------------------------------
AC.keybinds = {
    alignment = KEYBIND_STRIP_ALIGN_CENTER,
    {
        name     = function()
            if game.state == STATE_OVER then return "Play Again" end
            return "Start"
        end,
        keybind  = "UI_SHORTCUT_PRIMARY",
        visible  = function() return game.state == STATE_READY or game.state == STATE_OVER end,
        callback = function() AC:Start() end,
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

function AC:Scene()
    if self.scene then return self.scene end
    self:CreateScreen()
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(self.panel))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            AC:OnShowing()
        elseif newState == SCENE_HIDDEN then
            AC:OnHidden()
        end
    end)
    self.scene = scene
    return scene
end

function AC:OnShowing()
    self:ApplyAlliances()
    self:Reset()
    game.lastMs = nil
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
    ActivateInput()
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, function() AC:Tick() end)
end

function AC:OnHidden()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    DeactivateInput()
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
    if (game.state == STATE_PLAYING or game.state == STATE_PAUSED) and game.score > Best() then SV().chaseBest = game.score end
    game.state = STATE_READY
    game.lastMs = nil
    self.moving = false
end

function AC:Play()
    if self.moving then return end
    self.moving = true
    self:Scene()
    SCENE_MANAGER:Push(SCENE_NAME)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function AC:SubmenuOption()
    return {
        type    = "submenu",
        name    = "Alliance Chase",
        tooltip = function()
            return "Run your alliance's symbol through a maze, collecting gold while the other alliances chase you.\n"
                .. ME:Bullets({
                    "Gold is 10 points",
                    zo_iconFormat(ICON_POWER, 32, 32) .. " turns them white for a few seconds so you can chase them, for 200, 400, 800 and 1,600 points",
                    "They flash back to their color just before it ends",
                    "You have 3 lives",
                    "Clear the maze to go up a level, where they get faster",
                })
                .. "\n\n" .. ME:TipGood("Best score: " .. Best()) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
        end,
        options = {
            {
                type       = "button",
                name       = "Play",
                buttonText = "Play",
                tooltip    = function()
                    return "Starts Alliance Chase.\n" .. ME:Bullets({
                            "Move with the left stick or D-pad",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
                        }) .. "\n\n" .. ME:TipGood("Best score: " .. Best())
                end,
                func       = function() AC:Play() end,
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AC:ResetSkipKeys()
    return { "chaseBest" }
end

ME:RegisterFeature(AC)
