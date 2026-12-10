local ME = AllinOne
local AL = {}
ME.AllianceLeap = AL

--------------------------------------------------
-- Config
--------------------------------------------------
AL.defaults = {
    leapBest = 0,
}

AL.moving = false

local SCENE_NAME   = ME.name .. "_AllianceLeap"
local UPDATE_NAME  = ME.name .. "_AllianceLeapTick"
local NAME         = ME.name .. "_Leap"

local LEVELS = {
    {
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                                                        ",
        "                                                    cpc                                 ",
        "                        cccc                        ===                                 ",
        "                        ====    cc                                                      ",
        "          cc                    ##                                    ##                ",
        " P  cccccc##      ccccc         ##       e     cccc            cccccc###       F        ",
        "################  ###########################  #############   #########################",
        "################  ###########################  #############   #########################",
    },
    {
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                                                                                           ",
        "                                       ccc                 cc                                              ",
        "                         cc            ===                 ==        ##                                    ",
        "                         ##                                         ###                                    ",
        " P  cccc         e       ##       cccc              e              ####      ccccc   e            F        ",
        "########   #########   #######    #########   ############     ##########    ###########   ################",
        "########   #########   #######    #########   ############     ##########    ###########   ################",
    },
    {
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                                                                                                                      ",
        "                                   cpc                                                                                                ",
        "                                   ===                 cc               cccc                                                          ",
        "                   cc                                  ##               ====                             ##                           ",
        "                   ##                                  ##                                               ###                           ",
        " P        e     e  ##   e                e    e     e  ##           e           e            e      e  ####     cccc   e     F        ",
        "############################   ############################   #####################    ######################   ######################",
        "############################   ############################   #####################    ######################   ######################",
    },
    {
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                                                                               ",
        "                                                   cpc                                                         ",
        "         cc       ccc            cc                ===   ccc             cc     cc         cc                  ",
        "         ==       ===            ==      ##              ===             ==     ##         ==                  ",
        "                                        ###                                     ##                             ",
        " P                          e          ####                         e           ##             cccc   F        ",
        "#######      ###       ########      ######    ########       #########      #####    ###      ################",
        "#######      ###       ########      ######    ########       #########      #####    ###      ################",
    },
    {
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                                                                                            ",
        "                                                                      cpc                                                                   ",
        "                           cc    cc                                   ===   ccc                    cc        cc                             ",
        "                           ==    ##                   ##                    ===                    ##        ==                             ",
        "                                 ##                  ###                                           ##                                       ",
        " P        e           e          ##   e    e        ####          e                  e    e        ##   e             e            F        ",
        "#############    ########      ###############    ######    ##############       ############    ##########      ########    ###############",
        "#############    ########      ###############    ######    ##############       ############    ##########      ########    ###############",
    },
}

local ROWS         = 17
local TILE         = 40
local AREA_W       = 1100
local AREA_H       = ROWS * TILE
local HEADER_H     = 84
local GROUND_H     = 44
local PANEL_H      = HEADER_H + AREA_H + GROUND_H
local PANEL_CORNER = 18

local PLAYER_W     = 0.7
local PLAYER_H     = 0.9
local PLAYER_ICON  = 40
local ENEMY_W      = 0.8
local ENEMY_H      = 0.8
local ENEMY_ICON   = 36
local COIN_SIZE    = 22
local POWER_SIZE   = 34
local BANNER_SIZE  = 60
local BANNER_POLE  = 6
local LIFE_SIZE    = 28

local START_LIVES  = 3
local SUBSTEP      = 1 / 120
local MAX_STEP     = 0.05
local RESTART_WAIT = 0.6
local PAUSE_TIME   = 1.6
local CAMERA_LEAD  = 0.4

local RUN_SPEED    = 7.5
local RUN_ACCEL    = 45
local STICK_DEAD   = 0.25
local GRAVITY      = 60
local GRAVITY_HOLD = 32
local JUMP_SPEED   = 17
local MAX_FALL     = 22
local BOUNCE_SPEED = 12
local COYOTE_TIME  = 0.1
local JUMP_BUFFER  = 0.12

local ENEMY_SPEED      = 2
local ENEMY_SPEED_UP   = 0.35
local SHIELD_TIME      = 6

local COIN_POINTS   = 10
local POWER_POINTS  = 50
local ENEMY_POINTS  = 100
local LEVEL_POINTS  = 500

local BLOCK_R, BLOCK_G, BLOCK_B = 0.16, 0.19, 0.28
local EDGE_LINE = 4

local ICON_COIN  = "/esoui/art/currency/gold_mipmap.dds"
local ICON_POWER = "/esoui/art/currency/alliancepoints.dds"

local FONT_SCORE   = "$(GAMEPAD_BOLD_FONT)|64|soft-shadow-thick"
local FONT_SMALL   = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"
local FONT_MESSAGE = "$(GAMEPAD_BOLD_FONT)|40|soft-shadow-thick"

local ALLIANCES = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

local ALLIANCE_BADGES = {
    [ALLIANCE_ALDMERI_DOMINION]    = "EsoUI/Art/Stats/allianceBadge_aldmeri.dds",
    [ALLIANCE_EBONHEART_PACT]      = "EsoUI/Art/Stats/allianceBadge_ebonheart.dds",
    [ALLIANCE_DAGGERFALL_COVENANT] = "EsoUI/Art/Stats/allianceBadge_daggerfall.dds",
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
    shieldEnd  = 0,
    won        = false,
    newBest    = false,
    stickX     = 0,
    jumpHeld   = false,
    jumpAt     = -1,
    groundAt   = -1,
    camera     = 0,
    width      = 0,
    map        = nil,
    player     = { x = 0, y = 0, vx = 0, vy = 0, onGround = false },
    enemies    = {},
    pickups    = {},
    goalX      = 0,
}

local pools = { block = {}, line = {}, coin = {}, enemy = {} }
local used = { block = 0, line = 0, coin = 0, enemy = 0 }

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return ME.savedVariables
end

local function Best()
    return tonumber(SV() and SV().leapBest) or 0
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
    local map = game.map
    if r < 0 or r >= ROWS then return " " end
    if c < 0 or c >= game.width then return "#" end
    return map[r + 1]:sub(c + 1, c + 1)
end

local function Solid(c, r)
    local ch = Cell(c, r)
    return ch == "#" or ch == "="
end

local function BoxHitsSolid(x, y, w, h)
    local c1, c2 = zo_floor(x), zo_floor(x + w - 0.0001)
    local r1, r2 = zo_floor(y), zo_floor(y + h - 0.0001)
    for c = c1, c2 do
        for r = r1, r2 do
            if Solid(c, r) then return true end
        end
    end
    return false
end

local function Overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function Backdrop(name, parent, level)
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
    local square = Backdrop(name .. "Square", panel, 1)
    square:SetCenterColor(0.02, 0.02, 0.03, 1)
    local squareTop = roundTop and (top + height - PANEL_CORNER) or top
    square:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, squareTop)
    square:SetAnchor(BOTTOMRIGHT, panel, TOPRIGHT, 0, squareTop + PANEL_CORNER)
    local line = Backdrop(name .. "Line", panel, 3)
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

local function Take(kind)
    used[kind] = used[kind] + 1
    local pool = pools[kind]
    local control = pool[used[kind]]
    if not control then
        local name = NAME .. kind .. used[kind]
        if kind == "block" then
            control = Backdrop(name, AL.world, 2)
            control:SetCenterColor(BLOCK_R, BLOCK_G, BLOCK_B, 1)
        elseif kind == "line" then
            control = Backdrop(name, AL.world, 3)
        else
            control = WINDOW_MANAGER:CreateControl(name, AL.world, CT_TEXTURE)
            control:SetDrawLevel(kind == "enemy" and 7 or 4)
        end
        pool[used[kind]] = control
    end
    control:SetHidden(false)
    control:ClearAnchors()
    return control
end

local function ReleaseAll()
    for kind, pool in pairs(pools) do
        for i = 1, #pool do pool[i]:SetHidden(true) end
        used[kind] = 0
    end
end

function AL:CreateScreen()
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

    local view = WINDOW_MANAGER:CreateControl(NAME .. "View", panel, CT_SCROLL)
    view:SetDimensions(AREA_W, AREA_H)
    view:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, HEADER_H)
    self.view = view

    local world = WINDOW_MANAGER:CreateControl(NAME .. "World", view, CT_CONTROL)
    world:SetDimensions(TILE, AREA_H)
    world:SetAnchor(TOPLEFT, view, TOPLEFT, 0, 0)
    self.world = world

    local pole = Backdrop(NAME .. "Pole", world, 5)
    pole:SetCenterColor(0.75, 0.75, 0.75, 1)
    self.pole = pole

    local banner = WINDOW_MANAGER:CreateControl(NAME .. "Banner", world, CT_TEXTURE)
    banner:SetDimensions(BANNER_SIZE, BANNER_SIZE)
    banner:SetDrawLevel(6)
    self.banner = banner

    local player = WINDOW_MANAGER:CreateControl(NAME .. "Player", world, CT_TEXTURE)
    player:SetDimensions(PLAYER_ICON, PLAYER_ICON)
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
    self.messageLabel:SetAnchor(CENTER, view, CENTER, 0, -60)
    self.messageLabel:SetDrawLevel(12)

    local shade = Backdrop(NAME .. "Shade", panel, 11)
    shade:SetCenterColor(0, 0, 0, 0.7)
    shade:SetAnchor(TOPLEFT, self.messageLabel, TOPLEFT, -30, -16)
    shade:SetAnchor(BOTTOMRIGHT, self.messageLabel, BOTTOMRIGHT, 30, 16)
    self.shade = shade
end

function AL:ApplyAlliances()
    local own = GetUnitAlliance("player")
    self.own = own
    self.ownR, self.ownG, self.ownB = AllianceColor(own)
    self.enemyAlliances = Enemies()
    self.player:SetTexture(AllianceIcon(own))
    self.player:SetColor(self.ownR, self.ownG, self.ownB, 1)
    self.banner:SetTexture(AllianceIcon(own))
    self.banner:SetColor(self.ownR, self.ownG, self.ownB, 1)
    self.titleLabel:SetText(ME:Accent("Alliance Leap"))
end

--------------------------------------------------
-- Level
--------------------------------------------------
local function PlaceAt(control, x, y, w, h)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, AL.world, TOPLEFT, x * TILE, y * TILE)
    control:SetDimensions(w * TILE, h * TILE)
end

function AL:BuildBlocks()
    for r = 0, ROWS - 1 do
        local c = 0
        while c < game.width do
            if Solid(c, r) then
                local start = c
                while c < game.width and Solid(c, r) do c = c + 1 end
                local block = Take("block")
                PlaceAt(block, start, r, c - start, 1)
                local s = start
                while s < c do
                    if Solid(s, r - 1) then
                        s = s + 1
                    else
                        local e = s
                        while e < c and not Solid(e, r - 1) do e = e + 1 end
                        local line = Take("line")
                        line:SetCenterColor(self.ownR, self.ownG, self.ownB, 1)
                        line:ClearAnchors()
                        line:SetAnchor(TOPLEFT, self.world, TOPLEFT, s * TILE, r * TILE)
                        line:SetDimensions((e - s) * TILE, EDGE_LINE)
                        s = e
                    end
                end
            else
                c = c + 1
            end
        end
    end
end

function AL:LoadLevel()
    ReleaseAll()
    local map = LEVELS[game.level]
    game.map = map
    game.width = #map[1]
    game.enemies = {}
    game.pickups = {}
    game.shieldEnd = 0
    self.world:SetDimensions(game.width * TILE, AREA_H)
    self:BuildBlocks()
    local enemyIndex = 0
    for r = 0, ROWS - 1 do
        local row = map[r + 1]
        for c = 0, game.width - 1 do
            local ch = row:sub(c + 1, c + 1)
            if ch == "c" or ch == "p" then
                local power = ch == "p"
                local size = power and POWER_SIZE or COIN_SIZE
                local icon = Take("coin")
                icon:SetTexture(power and ICON_POWER or ICON_COIN)
                icon:SetDimensions(size, size)
                icon:SetAnchor(CENTER, self.world, TOPLEFT, (c + 0.5) * TILE, (r + 0.5) * TILE)
                game.pickups[#game.pickups + 1] = { x = c, y = r, power = power, taken = false, control = icon }
            elseif ch == "e" then
                enemyIndex = enemyIndex + 1
                local alliance = self.enemyAlliances[(enemyIndex - 1) % 2 + 1]
                local icon = Take("enemy")
                icon:SetTexture(AllianceIcon(alliance))
                icon:SetColor(AllianceColor(alliance))
                icon:SetDimensions(ENEMY_ICON, ENEMY_ICON)
                game.enemies[#game.enemies + 1] = {
                    x = c + (1 - ENEMY_W) / 2, y = r + 1 - ENEMY_H, dir = -1,
                    alive = true, control = icon,
                }
            elseif ch == "P" then
                game.startX, game.startY = c + (1 - PLAYER_W) / 2, r + 1 - PLAYER_H
            elseif ch == "F" then
                game.goalX = c
                local top = r + 1 - BANNER_POLE
                self.pole:ClearAnchors()
                self.pole:SetAnchor(TOPLEFT, self.world, TOPLEFT, (c + 0.5) * TILE - 3, top * TILE)
                self.pole:SetDimensions(6, BANNER_POLE * TILE)
                self.banner:ClearAnchors()
                self.banner:SetAnchor(CENTER, self.world, TOPLEFT, (c + 0.5) * TILE, top * TILE)
            end
        end
    end
    self:ResetPlayer()
end

function AL:ResetPlayer()
    local player = game.player
    player.x, player.y = game.startX or 1, game.startY or 13
    player.vx, player.vy = 0, 0
    player.onGround = false
    game.jumpAt = -1
    game.groundAt = -1
    game.camera = 0
    self:Draw()
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
function AL:Draw()
    local player = game.player
    local target = player.x * TILE - AREA_W * CAMERA_LEAD
    local maxCamera = zo_max(0, game.width * TILE - AREA_W)
    game.camera = zo_clamp(target, 0, maxCamera)
    self.world:ClearAnchors()
    self.world:SetAnchor(TOPLEFT, self.view, TOPLEFT, -zo_floor(game.camera), 0)

    self.player:ClearAnchors()
    self.player:SetAnchor(CENTER, self.world, TOPLEFT, (player.x + PLAYER_W / 2) * TILE, (player.y + PLAYER_H / 2) * TILE)
    local shielded = game.shieldEnd > game.time
    if shielded and zo_floor(game.time * 8) % 2 == 0 then
        self.player:SetColor(1, 1, 1, 1)
    else
        self.player:SetColor(self.ownR, self.ownG, self.ownB, 1)
    end
    self.player:SetTextureRotation(-player.vx / RUN_SPEED * 0.15, 0.5, 0.5)

    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        if enemy.alive then
            enemy.control:ClearAnchors()
            enemy.control:SetAnchor(CENTER, self.world, TOPLEFT, (enemy.x + ENEMY_W / 2) * TILE, (enemy.y + ENEMY_H / 2) * TILE)
        end
    end

    local pulse = POWER_SIZE + math.sin(game.time * 6) * 4
    for i = 1, #game.pickups do
        local pickup = game.pickups[i]
        if pickup.power and not pickup.taken then pickup.control:SetDimensions(pulse, pulse) end
    end
end

function AL:RefreshText()
    local state = game.state
    self.scoreLabel:SetText(state == STATE_READY and "" or tostring(game.score))
    self.bestLabel:SetText("Best: " .. Best())
    self.levelLabel:SetText("Level " .. game.level .. " of " .. #LEVELS)
    local lives = {}
    local own = AllianceIcon(self.own)
    for i = 1, game.lives do lives[i] = zo_iconFormatInheritColor(own, LIFE_SIZE, LIFE_SIZE) end
    self.livesLabel:SetText("Lives: |c" .. AllianceHex(self.own) .. table.concat(lives, " ") .. "|r")

    local message = ""
    if state == STATE_READY then
        message = "Move with the left stick.\nPress " .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to jump, hold it to jump higher.\n"
            .. "Jump on the other alliances and reach your banner.\n"
            .. zo_iconFormat(ICON_POWER, 36, 36) .. " makes you safe for a few seconds."
    elseif state == STATE_PAUSED then
        message = self.pauseText or ""
    elseif state == STATE_OVER then
        local lines = { game.won and "You won!" or "Game Over", "Score: " .. game.score .. "  ·  Best: " .. Best() }
        if game.newBest then lines[#lines + 1] = ME:Accent("New best!") end
        message = table.concat(lines, "\n")
    end
    self.messageLabel:SetText(message)
    self.shade:SetHidden(message == "")
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
end

--------------------------------------------------
-- Game
--------------------------------------------------
function AL:Reset()
    game.state = STATE_READY
    game.score = 0
    game.lives = START_LIVES
    game.level = 1
    game.time = 0
    game.won = false
    game.newBest = false
    game.jumpHeld = false
    self:LoadLevel()
    self:RefreshText()
end

function AL:Pause(text, after)
    game.state = STATE_PAUSED
    game.resumeAt = game.time + PAUSE_TIME
    game.afterPause = after
    self.pauseText = text
    self:RefreshText()
end

function AL:GameOver(won)
    game.state = STATE_OVER
    game.won = won == true
    game.overAt = (GetFrameTimeMilliseconds() / 1000)
    game.newBest = game.score > Best()
    if game.newBest then SV().leapBest = game.score end
    self:RefreshText()
end

function AL:AddScore(points)
    game.score = game.score + points
    self.scoreLabel:SetText(tostring(game.score))
end

function AL:LoseLife(text)
    game.lives = game.lives - 1
    PlaySound(SOUNDS.NEGATIVE_CLICK)
    if game.lives <= 0 then
        self:GameOver(false)
        return
    end
    self:Pause(text, function() AL:LoadLevel() end)
end

function AL:LevelDone()
    self:AddScore(LEVEL_POINTS)
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    if game.level >= #LEVELS then
        self:GameOver(true)
        return
    end
    self:Pause("Level " .. game.level .. " cleared!", function()
        game.level = game.level + 1
        AL:LoadLevel()
    end)
end

function AL:Jump(up)
    if up then
        game.jumpHeld = false
        return
    end
    if game.state == STATE_OVER then
        if ((GetFrameTimeMilliseconds() / 1000) - game.overAt) < RESTART_WAIT then return end
        self:Reset()
        return
    end
    if game.state == STATE_READY then
        game.state = STATE_PLAYING
        self:RefreshText()
    end
    game.jumpHeld = true
    game.jumpAt = game.time
end

local function TryJump(player)
    if game.jumpAt < 0 or game.time - game.jumpAt > JUMP_BUFFER then return end
    if player.onGround or game.time - game.groundAt <= COYOTE_TIME then
        player.vy = -JUMP_SPEED
        player.onGround = false
        game.jumpAt = -1
        game.groundAt = -1
        PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    end
end

local function MovePlayer(player, dt)
    local stick = game.stickX
    local target = 0
    if math.abs(stick) > STICK_DEAD then target = (stick > 0 and 1 or -1) * RUN_SPEED * zo_min(1, math.abs(stick) * 1.25) end
    if player.vx < target then
        player.vx = zo_min(target, player.vx + RUN_ACCEL * dt)
    elseif player.vx > target then
        player.vx = zo_max(target, player.vx - RUN_ACCEL * dt)
    end

    TryJump(player)
    local gravity = (player.vy < 0 and game.jumpHeld) and GRAVITY_HOLD or GRAVITY
    player.vy = zo_min(player.vy + gravity * dt, MAX_FALL)

    local nx = player.x + player.vx * dt
    if BoxHitsSolid(nx, player.y, PLAYER_W, PLAYER_H) then
        if player.vx > 0 then
            nx = zo_floor(nx + PLAYER_W) - PLAYER_W - 0.0001
        elseif player.vx < 0 then
            nx = zo_floor(nx) + 1
        end
        player.vx = 0
    end
    player.x = nx

    local ny = player.y + player.vy * dt
    player.onGround = false
    if BoxHitsSolid(player.x, ny, PLAYER_W, PLAYER_H) then
        if player.vy > 0 then
            ny = zo_floor(ny + PLAYER_H) - PLAYER_H
            player.onGround = true
            game.groundAt = game.time
        elseif player.vy < 0 then
            ny = zo_floor(ny) + 1
        end
        player.vy = 0
    end
    player.y = ny
end

local function MoveEnemy(enemy, dt)
    local speed = ENEMY_SPEED + (game.level - 1) * ENEMY_SPEED_UP
    local nx = enemy.x + enemy.dir * speed * dt
    local front = enemy.dir > 0 and (nx + ENEMY_W) or nx
    local footRow = zo_floor(enemy.y + ENEMY_H + 0.01)
    local midRow = zo_floor(enemy.y + ENEMY_H / 2)
    if Solid(zo_floor(front), midRow) or not Solid(zo_floor(front), footRow) then
        enemy.dir = -enemy.dir
    else
        enemy.x = nx
    end
end

function AL:CheckPickups(player)
    for i = 1, #game.pickups do
        local pickup = game.pickups[i]
        if not pickup.taken and Overlap(player.x, player.y, PLAYER_W, PLAYER_H, pickup.x + 0.2, pickup.y + 0.2, 0.6, 0.6) then
            pickup.taken = true
            pickup.control:SetHidden(true)
            if pickup.power then
                game.shieldEnd = game.time + SHIELD_TIME
                self:AddScore(POWER_POINTS)
                PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            else
                self:AddScore(COIN_POINTS)
            end
        end
    end
end

function AL:CheckEnemies(player, previousBottom)
    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        if enemy.alive and Overlap(player.x, player.y, PLAYER_W, PLAYER_H, enemy.x, enemy.y, ENEMY_W, ENEMY_H) then
            local stomp = player.vy > 0 and previousBottom <= enemy.y + 0.35
            if stomp or game.shieldEnd > game.time then
                enemy.alive = false
                enemy.control:SetHidden(true)
                self:AddScore(ENEMY_POINTS)
                PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
                if stomp then
                    player.vy = -BOUNCE_SPEED
                    if game.jumpHeld then player.vy = -JUMP_SPEED end
                end
            else
                self:LoseLife("Ouch!")
                return true
            end
        end
    end
    return false
end

function AL:Update(dt)
    game.time = game.time + dt
    local player = game.player
    local previousBottom = player.y + PLAYER_H
    MovePlayer(player, dt)
    for i = 1, #game.enemies do
        local enemy = game.enemies[i]
        if enemy.alive then MoveEnemy(enemy, dt) end
    end
    self:CheckPickups(player)
    if self:CheckEnemies(player, previousBottom) then return end
    if player.y > ROWS + 1 then
        self:LoseLife("You fell!")
        return
    end
    if player.x + PLAYER_W >= game.goalX + 0.3 then
        self:LevelDone()
    end
end

function AL:Tick()
    local now = GetFrameTimeMilliseconds()
    local step = game.lastMs and zo_min((now - game.lastMs) / 1000, MAX_STEP) or 0
    game.lastMs = now
    if step <= 0 then return end

    if game.state == STATE_READY or game.state == STATE_OVER then
        game.time = game.time + step
        return
    end
    if game.state == STATE_PAUSED then
        game.time = game.time + step
        if game.time >= game.resumeAt then
            local after = game.afterPause
            game.afterPause = nil
            game.state = STATE_PLAYING
            if after then after() end
            self:RefreshText()
        end
        return
    end

    local remaining = step
    while remaining > 0 and game.state == STATE_PLAYING do
        local dt = zo_min(SUBSTEP, remaining)
        remaining = remaining - dt
        self:Update(dt)
    end
    self:Draw()
end

--------------------------------------------------
-- Input
--------------------------------------------------
local input = {}

function input:UpdateDirectionalInput()
    game.stickX = DIRECTIONAL_INPUT:GetX(ZO_DI_LEFT_STICK)
end

--------------------------------------------------
-- Scene
--------------------------------------------------
AL.keybinds = {
    alignment = KEYBIND_STRIP_ALIGN_CENTER,
    {
        name         = function()
            if game.state == STATE_OVER then return "Play Again" end
            if game.state == STATE_READY then return "Start" end
            return "Jump"
        end,
        keybind      = "UI_SHORTCUT_PRIMARY",
        handlesKeyUp = true,
        callback     = function(up) AL:Jump(up) end,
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

function AL:Scene()
    if self.scene then return self.scene end
    self:CreateScreen()
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(self.panel))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            AL:OnShowing()
        elseif newState == SCENE_HIDDEN then
            AL:OnHidden()
        end
    end)
    self.scene = scene
    return scene
end

function AL:OnShowing()
    self:ApplyAlliances()
    self:Reset()
    game.lastMs = nil
    game.stickX = 0
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
    DIRECTIONAL_INPUT:Activate(input, self.panel)
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, function() AL:Tick() end)
end

function AL:OnHidden()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    DIRECTIONAL_INPUT:Deactivate(input)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
    if (game.state == STATE_PLAYING or game.state == STATE_PAUSED) and game.score > Best() then SV().leapBest = game.score end
    game.state = STATE_READY
    game.lastMs = nil
    game.jumpHeld = false
    self.moving = false
end

function AL:Play()
    if self.moving then return end
    self.moving = true
    self:Scene()
    SCENE_MANAGER:Push(SCENE_NAME)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function AL:SubmenuOption()
    return {
        type    = "submenu",
        name    = "Alliance Leap",
        tooltip = function()
            return "Run and jump your alliance's symbol through " .. #LEVELS .. " levels to reach your banner.\n"
                .. ME:Bullets({
                    "Gold is 10 points",
                    "Jump on the other alliances for 100 points, but touching them from the side costs a life",
                    zo_iconFormat(ICON_POWER, 32, 32) .. " makes you safe for a few seconds",
                    "Reaching your banner is 500 points",
                    "You have 3 lives, and falling into a gap costs one",
                })
                .. "\n\n" .. ME:TipGood("Best score: " .. Best()) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
        end,
        options = {
            {
                type       = "button",
                name       = "Play",
                buttonText = "Play",
                tooltip    = function()
                    return "Starts Alliance Leap.\n" .. ME:Bullets({
                            "Move with the left stick",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to jump, hold it to jump higher",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
                        }) .. "\n\n" .. ME:TipGood("Best score: " .. Best())
                end,
                func       = function() AL:Play() end,
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AL:ResetSkipKeys()
    return { "leapBest" }
end

ME:RegisterFeature(AL)
