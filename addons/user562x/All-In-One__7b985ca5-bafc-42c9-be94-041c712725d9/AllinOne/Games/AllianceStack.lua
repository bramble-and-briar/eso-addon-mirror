local ME = AllinOne
local AS = {}
ME.AllianceStack = AS

--------------------------------------------------
-- Config
--------------------------------------------------
AS.defaults = {
    stackBest = 0,
}

AS.moving = false

local SCENE_NAME   = ME.name .. "_AllianceStack"
local UPDATE_NAME  = ME.name .. "_AllianceStackTick"
local NAME         = ME.name .. "_Stack"

local COLS         = 12
local ROWS         = 18
local TILE         = 36
local AREA_W       = 1100
local AREA_H       = 680
local HEADER_H     = 84
local GROUND_H     = 44
local PANEL_H      = HEADER_H + AREA_H + GROUND_H
local PANEL_CORNER = 18
local BOARD_W      = COLS * TILE
local BOARD_H      = ROWS * TILE
local BOARD_X      = (AREA_W - BOARD_W) / 2
local BOARD_Y      = (AREA_H - BOARD_H) / 2
local BADGE_SIZE   = 24
local NEXT_TILE    = 30
local NEXT_BADGE   = 20
local NEXT_CELLS   = 4
local SIDE_GAP     = 60

local START_FALL     = 0.8
local FALL_DOWN      = 0.85
local FALL_MIN       = 0.08
local LOCK_TIME      = 0.5
local LOCK_MOVES     = 15
local CLEAR_TIME     = 0.3
local FLASH_TIME     = 1.2
local ROWS_PER_LEVEL = 10
local RESTART_WAIT   = 0.6
local MAX_STEP       = 0.05

local ROW_POINTS     = { 100, 400, 900, 1600 }
local SOFT_POINTS    = 1
local DROP_POINTS    = 2
local ALLIANCE_BONUS = 2

local EMPTY_R, EMPTY_G, EMPTY_B = 0.05, 0.06, 0.09
local GRID_R, GRID_G, GRID_B    = 0.11, 0.13, 0.18

local FONT_SCORE   = "$(GAMEPAD_BOLD_FONT)|64|soft-shadow-thick"
local FONT_SMALL   = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"
local FONT_MESSAGE = "$(GAMEPAD_BOLD_FONT)|40|soft-shadow-thick"

local ALLIANCES = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }

local ALLIANCE_BADGES = {
    [ALLIANCE_ALDMERI_DOMINION]    = "EsoUI/Art/Stats/allianceBadge_aldmeri.dds",
    [ALLIANCE_EBONHEART_PACT]      = "EsoUI/Art/Stats/allianceBadge_ebonheart.dds",
    [ALLIANCE_DAGGERFALL_COVENANT] = "EsoUI/Art/Stats/allianceBadge_daggerfall.dds",
}

local SHAPES = {
    { size = 4, cells = { { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } } },
    { size = 2, cells = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } },
    { size = 3, cells = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
    { size = 3, cells = { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } } },
    { size = 3, cells = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } } },
    { size = 3, cells = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
    { size = 3, cells = { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
}

local KICKS = { { 0, 0 }, { -1, 0 }, { 1, 0 }, { -2, 0 }, { 2, 0 }, { 0, -1 } }

local STATE_READY   = 1
local STATE_PLAYING = 2
local STATE_OVER    = 3

local game = {
    state     = STATE_READY,
    score     = 0,
    rows      = 0,
    level     = 1,
    time      = 0,
    lastMs    = nil,
    overAt    = 0,
    newBest   = false,
    board     = {},
    piece     = nil,
    nextShape = 1,
    nextAlly  = ALLIANCES[1],
    lastShape = nil,
    fallTimer = 0,
    lockTimer = 0,
    lockMoves = 0,
    clearing  = nil,
    clearEnd  = 0,
    flashText = nil,
    flashEnd  = 0,
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return ME.savedVariables
end

local function Best()
    return tonumber(SV() and SV().stackBest) or 0
end

local function AllianceIcon(alliance)
    return ALLIANCE_BADGES[alliance] or ZO_GetAllianceSymbolIcon(alliance) or ""
end

local function AllianceColor(alliance)
    local color = GetAllianceColor and GetAllianceColor(alliance)
    if color then return color:UnpackRGB() end
    return 1, 1, 1
end

local function ButtonIcon(key)
    return ZO_Keybindings_GenerateIconKeyMarkup(key, 100) or ""
end

local function BuildRotations()
    for i = 1, #SHAPES do
        local shape = SHAPES[i]
        local rotations = { shape.cells }
        for r = 2, 4 do
            local before = rotations[r - 1]
            local turned = {}
            for k = 1, #before do
                turned[k] = { shape.size - 1 - before[k][2], before[k][1] }
            end
            rotations[r] = turned
        end
        shape.rotations = rotations
    end
end
BuildRotations()

local function Cells(piece)
    return SHAPES[piece.shape].rotations[piece.rot]
end

local function Fits(shape, rot, x, y)
    local cells = SHAPES[shape].rotations[rot]
    local board = game.board
    for k = 1, #cells do
        local cx, cy = x + cells[k][1], y + cells[k][2]
        if cx < 0 or cx >= COLS or cy >= ROWS then return false end
        if cy >= 0 and board[cy][cx] then return false end
    end
    return true
end

local function Grounded()
    local piece = game.piece
    return piece and not Fits(piece.shape, piece.rot, piece.x, piece.y + 1)
end

local function FallTime()
    return zo_max(START_FALL * FALL_DOWN ^ (game.level - 1), FALL_MIN)
end

local function RandomShape()
    local shape = math.random(1, #SHAPES)
    if shape == game.lastShape then shape = math.random(1, #SHAPES) end
    game.lastShape = shape
    return shape
end

local function RandomAlliance()
    return ALLIANCES[math.random(1, #ALLIANCES)]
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

local function NewCell(name, parent, x, y, size, badgeSize)
    local back = Solid(name, parent, 4)
    back:SetDimensions(size - 2, size - 2)
    back:SetAnchor(TOPLEFT, parent, TOPLEFT, x + 1, y + 1)
    local fill = Solid(name .. "Fill", back, 5)
    fill:SetAnchor(TOPLEFT, back, TOPLEFT, 2, 2)
    fill:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -2, -2)
    local badge = WINDOW_MANAGER:CreateControl(name .. "Badge", back, CT_TEXTURE)
    badge:SetDimensions(badgeSize, badgeSize)
    badge:SetAnchor(CENTER, back, CENTER, 0, 0)
    badge:SetDrawLevel(6)
    badge:SetColor(0, 0, 0, 0.35)
    badge:SetHidden(true)
    return { back = back, fill = fill, badge = badge, value = nil }
end

local function SetCell(cell, value, hideEmpty)
    if cell.value == value then return end
    cell.value = value
    if value == 0 then
        cell.back:SetHidden(hideEmpty and true or false)
        cell.back:SetCenterColor(GRID_R, GRID_G, GRID_B, 1)
        cell.fill:SetCenterColor(EMPTY_R, EMPTY_G, EMPTY_B, 1)
        cell.badge:SetHidden(true)
    elseif value == "flash" then
        cell.back:SetHidden(false)
        cell.back:SetCenterColor(0.8, 0.8, 0.8, 1)
        cell.fill:SetCenterColor(1, 1, 1, 1)
        cell.badge:SetHidden(true)
    else
        local r, g, b = AllianceColor(value)
        cell.back:SetHidden(false)
        cell.back:SetCenterColor(r * 0.45, g * 0.45, b * 0.45, 1)
        cell.fill:SetCenterColor(r * 0.85, g * 0.85, b * 0.85, 1)
        cell.badge:SetTexture(AllianceIcon(value))
        cell.badge:SetHidden(false)
    end
end

function AS:CreateScreen()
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

    local border = Solid(NAME .. "Border", area, 3)
    border:SetCenterColor(GRID_R, GRID_G, GRID_B, 1)
    border:SetAnchor(TOPLEFT, area, TOPLEFT, BOARD_X - 4, BOARD_Y - 4)
    border:SetAnchor(BOTTOMRIGHT, area, TOPLEFT, BOARD_X + BOARD_W + 4, BOARD_Y + BOARD_H + 4)
    self.border = border

    self.cells = {}
    for r = 0, ROWS - 1 do
        self.cells[r] = {}
        for c = 0, COLS - 1 do
            self.cells[r][c] = NewCell(NAME .. "Cell" .. r .. "_" .. c, area, BOARD_X + c * TILE, BOARD_Y + r * TILE, TILE, BADGE_SIZE)
        end
    end

    local nextX = BOARD_X + BOARD_W + SIDE_GAP
    local nextY = BOARD_Y + 50
    self.nextLabel = NewLabel(NAME .. "NextLabel", area, FONT_SMALL)
    self.nextLabel:SetAnchor(BOTTOMLEFT, area, TOPLEFT, nextX, nextY - 8)
    self.nextLabel:SetText("Next")
    self.nextCells = {}
    for r = 0, NEXT_CELLS - 1 do
        self.nextCells[r] = {}
        for c = 0, NEXT_CELLS - 1 do
            self.nextCells[r][c] = NewCell(NAME .. "Next" .. r .. "_" .. c, area, nextX + c * NEXT_TILE, nextY + r * NEXT_TILE, NEXT_TILE, NEXT_BADGE)
        end
    end

    self.scoreLabel = NewLabel(NAME .. "Score", panel, FONT_SCORE)
    self.scoreLabel:SetAnchor(CENTER, panel, TOP, 0, HEADER_H / 2)

    self.titleLabel = NewLabel(NAME .. "Title", panel, FONT_SMALL)
    self.titleLabel:SetAnchor(LEFT, panel, TOPLEFT, 24, HEADER_H / 2)

    self.bestLabel = NewLabel(NAME .. "Best", panel, FONT_SMALL)
    self.bestLabel:SetAnchor(RIGHT, panel, TOPRIGHT, -24, HEADER_H / 2)

    local groundY = HEADER_H + AREA_H + GROUND_H / 2
    self.rowsLabel = NewLabel(NAME .. "Rows", panel, FONT_SMALL)
    self.rowsLabel:SetAnchor(LEFT, panel, TOPLEFT, 24, groundY)

    self.levelLabel = NewLabel(NAME .. "Level", panel, FONT_SMALL)
    self.levelLabel:SetAnchor(RIGHT, panel, TOPRIGHT, -24, groundY)

    self.messageLabel = NewLabel(NAME .. "Message", panel, FONT_MESSAGE)
    self.messageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetAnchor(CENTER, area, CENTER, 0, 0)
    self.messageLabel:SetDrawLevel(12)

    self.flashLabel = NewLabel(NAME .. "Flash", area, FONT_MESSAGE)
    self.flashLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.flashLabel:SetAnchor(CENTER, area, TOPLEFT, BOARD_X / 2, AREA_H / 2)

    local shade = Solid(NAME .. "Shade", area, 11)
    shade:SetCenterColor(0, 0, 0, 0.8)
    shade:SetAnchor(TOPLEFT, self.messageLabel, TOPLEFT, -30, -16)
    shade:SetAnchor(BOTTOMRIGHT, self.messageLabel, BOTTOMRIGHT, 30, 16)
    self.shade = shade
end

function AS:ApplyAlliances()
    self.titleLabel:SetText(ME:Accent("Alliance Stack"))
    for r = 0, ROWS - 1 do
        for c = 0, COLS - 1 do self.cells[r][c].value = nil end
    end
    for r = 0, NEXT_CELLS - 1 do
        for c = 0, NEXT_CELLS - 1 do self.nextCells[r][c].value = nil end
    end
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
function AS:DrawBoard()
    local board = game.board
    local shown = {}
    local piece = game.state ~= STATE_OVER and game.piece
    if piece then
        local cells = Cells(piece)
        for k = 1, #cells do
            local cx, cy = piece.x + cells[k][1], piece.y + cells[k][2]
            if cy >= 0 then shown[cy * COLS + cx] = piece.alliance end
        end
    end
    local clearing = game.clearing
    for r = 0, ROWS - 1 do
        local row = board[r]
        local flash = clearing and clearing[r]
        for c = 0, COLS - 1 do
            local value
            if flash then
                value = "flash"
            else
                value = shown[r * COLS + c] or row[c] or 0
            end
            SetCell(self.cells[r][c], value, false)
        end
    end
end

function AS:DrawNext()
    local shape = SHAPES[game.nextShape]
    local cells = shape.cells
    local fill = {}
    local offX = zo_floor((NEXT_CELLS - shape.size) / 2)
    local offY = shape.size == 4 and 0 or 1
    for k = 1, #cells do
        fill[(cells[k][2] + offY) * NEXT_CELLS + cells[k][1] + offX] = true
    end
    local visible = game.state == STATE_PLAYING
    self.nextLabel:SetHidden(not visible)
    for r = 0, NEXT_CELLS - 1 do
        for c = 0, NEXT_CELLS - 1 do
            local value = (visible and fill[r * NEXT_CELLS + c]) and game.nextAlly or 0
            SetCell(self.nextCells[r][c], value, true)
        end
    end
end

function AS:RefreshText()
    local state = game.state
    self.scoreLabel:SetText(state == STATE_READY and "" or tostring(game.score))
    self.bestLabel:SetText("Best: " .. Best())
    self.levelLabel:SetText("Level " .. game.level)
    self.rowsLabel:SetText("Rows: " .. game.rows)

    local message = ""
    if state == STATE_READY then
        message = "Move with the left stick or D-pad, and hold down to drop faster.\n"
            .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " turns the piece  ·  " .. ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " drops it straight down\n"
            .. "Fill a row from side to side to clear it.\nA row all in one alliance's color scores double."
    elseif state == STATE_OVER then
        local lines = { "Game Over", "Score: " .. game.score .. "  ·  Best: " .. Best() }
        if game.newBest then lines[#lines + 1] = ME:Accent("New best!") end
        message = table.concat(lines, "\n")
    end
    self.flashLabel:SetText((state == STATE_PLAYING and game.flashText) or "")
    self.messageLabel:SetText(message)
    self.shade:SetHidden(message == "")
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
end

function AS:Redraw()
    self:DrawBoard()
    self:DrawNext()
end

--------------------------------------------------
-- Setup
--------------------------------------------------
function AS:ClearBoard()
    for r = 0, ROWS - 1 do
        game.board[r] = {}
    end
end

function AS:Spawn()
    local shape = game.nextShape
    local alliance = game.nextAlly
    game.nextShape = RandomShape()
    game.nextAlly = RandomAlliance()
    local size = SHAPES[shape].size
    local top = ROWS
    local cells = SHAPES[shape].cells
    for k = 1, #cells do top = zo_min(top, cells[k][2]) end
    game.piece = { shape = shape, rot = 1, x = zo_floor((COLS - size) / 2), y = -top, alliance = alliance }
    game.fallTimer = 0
    game.lockTimer = 0
    game.lockMoves = 0
    if not Fits(shape, 1, game.piece.x, game.piece.y) then
        self:GameOver()
        return
    end
    self:Redraw()
end

function AS:Reset()
    game.state = STATE_READY
    game.score = 0
    game.rows = 0
    game.level = 1
    game.time = 0
    game.newBest = false
    game.piece = nil
    game.clearing = nil
    game.flashText = nil
    game.lastShape = nil
    self:ClearBoard()
    game.nextShape = RandomShape()
    game.nextAlly = RandomAlliance()
    self:Redraw()
    self:RefreshText()
end

function AS:Start()
    if game.state == STATE_OVER then
        if ((GetFrameTimeMilliseconds() / 1000) - game.overAt) < RESTART_WAIT then return end
        self:Reset()
        return
    end
    if game.state == STATE_READY then
        game.state = STATE_PLAYING
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        self:Spawn()
        self:RefreshText()
    end
end

function AS:GameOver()
    game.state = STATE_OVER
    game.overAt = (GetFrameTimeMilliseconds() / 1000)
    game.newBest = game.score > Best()
    if game.newBest then SV().stackBest = game.score end
    PlaySound(SOUNDS.NEGATIVE_CLICK)
    self:Redraw()
    self:RefreshText()
end

--------------------------------------------------
-- Pieces
--------------------------------------------------
local function CanControl()
    return game.state == STATE_PLAYING and game.piece and not game.clearing
end

function AS:AfterMove()
    if Grounded() and game.lockMoves < LOCK_MOVES then
        game.lockTimer = 0
        game.lockMoves = game.lockMoves + 1
    end
    self:DrawBoard()
end

function AS:Shift(dx)
    if not CanControl() then return end
    local piece = game.piece
    if Fits(piece.shape, piece.rot, piece.x + dx, piece.y) then
        piece.x = piece.x + dx
        self:AfterMove()
    end
end

function AS:Rotate()
    if game.state ~= STATE_PLAYING then
        self:Start()
        return
    end
    if not CanControl() then return end
    local piece = game.piece
    if piece.shape == 2 then return end
    local rot = piece.rot % 4 + 1
    for i = 1, #KICKS do
        local x, y = piece.x + KICKS[i][1], piece.y + KICKS[i][2]
        if Fits(piece.shape, rot, x, y) then
            piece.rot, piece.x, piece.y = rot, x, y
            PlaySound(SOUNDS.GAMEPAD_MENU_UP)
            self:AfterMove()
            return
        end
    end
end

function AS:SoftDrop()
    if not CanControl() then return end
    local piece = game.piece
    if Fits(piece.shape, piece.rot, piece.x, piece.y + 1) then
        piece.y = piece.y + 1
        game.fallTimer = 0
        game.score = game.score + SOFT_POINTS
        self.scoreLabel:SetText(tostring(game.score))
        self:DrawBoard()
    end
end

function AS:HardDrop()
    if not CanControl() then return end
    local piece = game.piece
    while Fits(piece.shape, piece.rot, piece.x, piece.y + 1) do
        piece.y = piece.y + 1
        game.score = game.score + DROP_POINTS
    end
    self.scoreLabel:SetText(tostring(game.score))
    self:Lock()
end

function AS:Lock()
    local piece = game.piece
    local cells = Cells(piece)
    local board = game.board
    local over = false
    for k = 1, #cells do
        local cx, cy = piece.x + cells[k][1], piece.y + cells[k][2]
        if cy < 0 then
            over = true
        else
            board[cy][cx] = piece.alliance
        end
    end
    game.piece = nil
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    if over then
        self:GameOver()
        return
    end
    local full, count = {}, 0
    for r = 0, ROWS - 1 do
        local row = board[r]
        local filled = true
        for c = 0, COLS - 1 do
            if not row[c] then filled = false break end
        end
        if filled then
            full[r] = true
            count = count + 1
        end
    end
    if count > 0 then
        game.clearing = full
        game.clearEnd = game.time + CLEAR_TIME
        self:DrawBoard()
        return
    end
    self:Spawn()
end

function AS:FinishClear()
    local full = game.clearing
    local board = game.board
    local count, oneAlliance = 0, false
    for r = 0, ROWS - 1 do
        if full[r] then
            count = count + 1
            local first = board[r][0]
            local same = true
            for c = 1, COLS - 1 do
                if board[r][c] ~= first then same = false break end
            end
            if same then oneAlliance = true end
        end
    end
    local kept = {}
    for r = ROWS - 1, 0, -1 do
        if not full[r] then kept[#kept + 1] = board[r] end
    end
    for r = ROWS - 1, 0, -1 do
        board[r] = kept[ROWS - r] or {}
    end
    game.clearing = nil

    local points = (ROW_POINTS[count] or ROW_POINTS[#ROW_POINTS]) * game.level
    local lines = {}
    if count >= 4 then lines[#lines + 1] = count .. " rows!" end
    if oneAlliance then
        points = points * ALLIANCE_BONUS
        lines[#lines + 1] = ME:Accent("One alliance row! x" .. ALLIANCE_BONUS)
    end
    game.score = game.score + points
    game.rows = game.rows + count
    local level = 1 + zo_floor(game.rows / ROWS_PER_LEVEL)
    if level > game.level then
        game.level = level
        lines[#lines + 1] = "Level " .. level
    end
    if #lines > 0 then
        game.flashText = table.concat(lines, "\n")
        game.flashEnd = game.time + FLASH_TIME
    end
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    self:Spawn()
    if game.state == STATE_PLAYING then self:RefreshText() end
end

--------------------------------------------------
-- Game
--------------------------------------------------
function AS:Tick()
    local now = GetFrameTimeMilliseconds()
    local step = game.lastMs and zo_min((now - game.lastMs) / 1000, MAX_STEP) or 0
    game.lastMs = now
    if step <= 0 or game.state ~= STATE_PLAYING then return end
    game.time = game.time + step

    if game.flashText and game.time >= game.flashEnd then
        game.flashText = nil
        self:RefreshText()
    end

    if game.clearing then
        if game.time >= game.clearEnd then self:FinishClear() end
        return
    end

    local piece = game.piece
    if not piece then return end

    if Grounded() then
        game.fallTimer = 0
        game.lockTimer = game.lockTimer + step
        if game.lockTimer >= LOCK_TIME then self:Lock() end
        return
    end

    game.lockTimer = 0
    game.fallTimer = game.fallTimer + step
    local fall = FallTime()
    local moved = false
    while game.fallTimer >= fall do
        game.fallTimer = game.fallTimer - fall
        if Fits(piece.shape, piece.rot, piece.x, piece.y + 1) then
            piece.y = piece.y + 1
            moved = true
        else
            game.fallTimer = 0
            break
        end
    end
    if moved then self:DrawBoard() end
end

--------------------------------------------------
-- Input
--------------------------------------------------
local inputVertical = {
    MoveNext     = function() AS:SoftDrop() end,
    MovePrevious = function() end,
}

local inputHorizontal = {
    MoveNext     = function() AS:Shift(1) end,
    MovePrevious = function() AS:Shift(-1) end,
}

local inputActive = false

local function ActivateInput()
    if inputActive or not (ZO_GamepadFocus and ZO_GamepadFocus.UpdateDirectionalInput) then return end
    inputVertical.UpdateDirectionalInput = ZO_GamepadFocus.UpdateDirectionalInput
    inputHorizontal.UpdateDirectionalInput = ZO_GamepadFocus.UpdateDirectionalInput
    inputVertical.movementController = inputVertical.movementController or ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
    inputHorizontal.movementController = inputHorizontal.movementController or ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
    DIRECTIONAL_INPUT:Activate(inputVertical, AS.panel)
    DIRECTIONAL_INPUT:Activate(inputHorizontal, AS.panel)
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
AS.keybinds = {
    alignment = KEYBIND_STRIP_ALIGN_CENTER,
    {
        name     = function()
            if game.state == STATE_OVER then return "Play Again" end
            if game.state == STATE_READY then return "Start" end
            return "Turn"
        end,
        keybind  = "UI_SHORTCUT_PRIMARY",
        callback = function() AS:Rotate() end,
    },
    {
        name     = "Drop",
        keybind  = "UI_SHORTCUT_SECONDARY",
        visible  = function() return game.state == STATE_PLAYING end,
        callback = function() AS:HardDrop() end,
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

function AS:Scene()
    if self.scene then return self.scene end
    self:CreateScreen()
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(self.panel))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            AS:OnShowing()
        elseif newState == SCENE_HIDDEN then
            AS:OnHidden()
        end
    end)
    self.scene = scene
    return scene
end

function AS:OnShowing()
    self:ApplyAlliances()
    self:Reset()
    game.lastMs = nil
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
    ActivateInput()
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, function() AS:Tick() end)
end

function AS:OnHidden()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    DeactivateInput()
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
    if game.state == STATE_PLAYING and game.score > Best() then SV().stackBest = game.score end
    game.state = STATE_READY
    game.lastMs = nil
    game.piece = nil
    game.clearing = nil
    self.moving = false
end

function AS:Play()
    if self.moving then return end
    self.moving = true
    self:Scene()
    SCENE_MANAGER:Push(SCENE_NAME)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function AS:SubmenuOption()
    return {
        type    = "submenu",
        name    = "Alliance Stack",
        tooltip = function()
            return "Stack falling alliance blocks and fill rows from side to side to clear them.\n"
                .. ME:Bullets({
                    "Clearing 1, 2, 3 or 4 rows at once is 100, 400, 900 or 1,600 points, times your level",
                    "A cleared row all in one alliance's color scores double",
                    "Every 10 rows is a new level, where pieces fall faster",
                    "The game ends when the stack reaches the top",
                })
                .. "\n\n" .. ME:TipGood("Best score: " .. Best()) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
        end,
        options = {
            {
                type       = "button",
                name       = "Play",
                buttonText = "Play",
                tooltip    = function()
                    return "Starts Alliance Stack.\n" .. ME:Bullets({
                            "Move with the left stick or D-pad, and hold down to drop faster",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to turn the piece",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " to drop it straight down",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
                        }) .. "\n\n" .. ME:TipGood("Best score: " .. Best())
                end,
                func       = function() AS:Play() end,
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AS:ResetSkipKeys()
    return { "stackBest" }
end

ME:RegisterFeature(AS)
