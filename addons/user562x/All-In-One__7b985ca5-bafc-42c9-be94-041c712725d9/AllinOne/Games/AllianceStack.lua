local ME = AllinOne
local GF = ME.GameFrame

--------------------------------------------------
-- Config
--------------------------------------------------
local G = ME.ArcadeGame:New("AllianceStack", {
    title         = "Alliance Stack",
    bestKey       = "stackBest",
    pressName     = "Turn",
    secondaryName = "Drop",
    shoulderName  = "Hold",
    fastMoves     = true,
})

local COLS         = 12
local ROWS         = 18
local TILE         = 36
local AREA_W       = GF.WORLD_W
local AREA_H       = GF.WORLD_H
local BOARD_W      = COLS * TILE
local BOARD_H      = ROWS * TILE
local BOARD_X      = (AREA_W - BOARD_W) / 2
local BOARD_Y      = (AREA_H - BOARD_H) / 2
local BADGE_PART   = 0.66
local SIDE_TILE    = 46
local SIDE_GAP     = 60
local SIDE_MARGIN  = 40
local SIDE_W       = BOARD_X - SIDE_GAP - SIDE_MARGIN

local START_FALL     = 0.8
local FALL_DOWN      = 0.85
local FALL_MIN       = 0.08
local LOCK_TIME      = 0.5
local LOCK_MOVES     = 15
local CLEAR_TIME     = 0.3
local FLASH_TIME     = 1.2
local ROWS_PER_LEVEL = 10

local ROW_POINTS     = { 100, 400, 900, 1600 }
local SOFT_POINTS    = 1
local DROP_POINTS    = 2
local ALLIANCE_BONUS = 2
local FLASH          = "flash"

local EMPTY_R, EMPTY_G, EMPTY_B = 0.05, 0.06, 0.09
local GRID_R, GRID_G, GRID_B    = 0.11, 0.13, 0.18

local FONT_SIDE = "$(GAMEPAD_BOLD_FONT)|40|soft-shadow-thick"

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

local board = {}
local cells = {}
local shown = {}
local bag   = {}

--------------------------------------------------
-- Pieces
--------------------------------------------------
local function Rotations(shape)
    if shape.rotations then return shape.rotations end
    local rotations = { shape.cells }
    for r = 2, 4 do
        local before, turned = rotations[r - 1], {}
        for k = 1, #before do turned[k] = { shape.size - 1 - before[k][2], before[k][1] } end
        rotations[r] = turned
    end
    shape.rotations = rotations
    return rotations
end

local function Fits(shape, rot, x, y)
    local list = Rotations(SHAPES[shape])[rot]
    for k = 1, #list do
        local cx, cy = x + list[k][1], y + list[k][2]
        if cx < 0 or cx >= COLS or cy >= ROWS then return false end
        if cy >= 0 and board[cy][cx] then return false end
    end
    return true
end

local function NextPiece()
    if #bag == 0 then
        for i = 1, #SHAPES do bag[i] = i end
        for i = #bag, 2, -1 do
            local j = math.random(1, i)
            bag[i], bag[j] = bag[j], bag[i]
        end
    end
    return { shape = table.remove(bag), alliance = GF.ALLIANCES[math.random(1, #GF.ALLIANCES)] }
end

local function Grounded()
    local piece = G.piece
    return piece and not Fits(piece.shape, piece.rot, piece.x, piece.y + 1)
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function NewCell(name, parent, size)
    local fill = GF.Solid(name, parent, 5)
    fill:SetDimensions(size - 4, size - 4)
    local badge = GF.Picture(name .. "Badge", fill, 6)
    badge:SetDimensions(size * BADGE_PART, size * BADGE_PART)
    badge:SetAnchor(CENTER, fill, CENTER, 0, 0)
    badge:SetColor(0, 0, 0, 0.35)
    return { fill = fill, badge = badge }
end

local function PaintCell(cell, value)
    if cell.value == value then return end
    cell.value = value
    if not value then
        cell.fill:SetHidden(true)
        return
    end
    cell.fill:SetHidden(false)
    if value == FLASH then
        cell.fill:SetCenterColor(1, 1, 1, 1)
        cell.badge:SetHidden(true)
    else
        local r, g, b = ME:AllianceColor(value)
        cell.fill:SetCenterColor(r * 0.85, g * 0.85, b * 0.85, 1)
        cell.badge:SetTexture(GF.AllianceIcon(value))
        cell.badge:SetHidden(false)
    end
end

local function SideBox(name, area, left)
    local box = ME:CreateRoundBox(name, area, 2)
    box:SetCorner(16)
    box:SetFillColor(0.02, 0.02, 0.03, 0.78)
    box.control:SetAnchor(TOPLEFT, area, TOPLEFT, left, BOARD_Y)
    box.control:SetDimensions(SIDE_W, BOARD_H)
end

local function SideLabel(name, area, x, y)
    local label = GF.NewLabel(name, area, FONT_SIDE)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchor(CENTER, area, TOPLEFT, x, y)
    return label
end

local function SidePiece(name, area, top)
    local side = { top = top }
    for k = 1, 4 do side[k] = NewCell(name .. k, area, SIDE_TILE) end
    return side
end

function G:Build(area)
    SideBox(self.uiName .. "LeftBox", area, SIDE_MARGIN)
    SideBox(self.uiName .. "RightBox", area, AREA_W - SIDE_MARGIN - SIDE_W)

    local border = GF.Solid(self.uiName .. "Border", area, 3)
    border:SetCenterColor(GRID_R, GRID_G, GRID_B, 1)
    border:SetAnchor(TOPLEFT, area, TOPLEFT, BOARD_X - 4, BOARD_Y - 4)
    border:SetDimensions(BOARD_W + 8, BOARD_H + 8)
    local back = GF.Solid(self.uiName .. "Back", area, 4)
    back:SetCenterColor(EMPTY_R, EMPTY_G, EMPTY_B, 1)
    back:SetAnchor(TOPLEFT, area, TOPLEFT, BOARD_X, BOARD_Y)
    back:SetDimensions(BOARD_W, BOARD_H)
    for c = 1, COLS - 1 do
        local line = GF.Solid(self.uiName .. "Col" .. c, area, 4)
        line:SetCenterColor(GRID_R, GRID_G, GRID_B, 1)
        line:SetAnchor(TOPLEFT, area, TOPLEFT, BOARD_X + c * TILE - 1, BOARD_Y)
        line:SetDimensions(2, BOARD_H)
    end
    for r = 1, ROWS - 1 do
        local line = GF.Solid(self.uiName .. "Row" .. r, area, 4)
        line:SetCenterColor(GRID_R, GRID_G, GRID_B, 1)
        line:SetAnchor(TOPLEFT, area, TOPLEFT, BOARD_X, BOARD_Y + r * TILE - 1)
        line:SetDimensions(BOARD_W, 2)
    end

    self.ghost = {}
    for k = 1, 4 do
        local outer = GF.Solid(self.uiName .. "Ghost" .. k, area, 5)
        outer:SetDimensions(TILE - 4, TILE - 4)
        outer:SetHidden(true)
        local inner = GF.Solid(self.uiName .. "GhostIn" .. k, outer, 6)
        inner:SetAnchor(TOPLEFT, outer, TOPLEFT, 3, 3)
        inner:SetAnchor(BOTTOMRIGHT, outer, BOTTOMRIGHT, -3, -3)
        self.ghost[k] = { outer = outer, inner = inner }
    end

    local leftX = SIDE_MARGIN + SIDE_W / 2
    local rightX = AREA_W - SIDE_MARGIN - SIDE_W / 2
    self.nextLabel = SideLabel(self.uiName .. "NextLabel", area, leftX, BOARD_Y + 60)
    self.nextLabel:SetText("Next")
    self.nextPiece = SidePiece(self.uiName .. "Next", area, BOARD_Y + 100)
    self.holdLabel = SideLabel(self.uiName .. "HoldLabel", area, leftX, BOARD_Y + 270)
    self.holdLabel:SetText("Hold")
    self.holdPiece = SidePiece(self.uiName .. "Hold", area, BOARD_Y + 310)
    self.holdHint = SideLabel(self.uiName .. "HoldHint", area, leftX, BOARD_Y + 370)
    self.holdHint:SetText("Press " .. GF.ButtonIcon(KEY_GAMEPAD_LEFT_SHOULDER))
    self.flashLabel = SideLabel(self.uiName .. "Flash", area, leftX, BOARD_Y + 550)
    self.levelLabel = SideLabel(self.uiName .. "Level", area, rightX, BOARD_Y + BOARD_H * 0.35)
    self.rowsLabel = SideLabel(self.uiName .. "Rows", area, rightX, BOARD_Y + BOARD_H * 0.65)
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
local function BoardCell(index)
    local cell = cells[index]
    if not cell then
        cell = NewCell(G.uiName .. "Cell" .. index, G.area, TILE)
        local c, r = index % COLS, zo_floor(index / COLS)
        cell.fill:SetAnchor(TOPLEFT, G.area, TOPLEFT, BOARD_X + c * TILE + 2, BOARD_Y + r * TILE + 2)
        cells[index] = cell
    end
    return cell
end

function G:DrawGhost()
    local piece = self.state ~= self.STATE_OVER and not self.clearing and self.piece
    local list, y
    if piece then
        list = Rotations(SHAPES[piece.shape])[piece.rot]
        y = piece.y
        while Fits(piece.shape, piece.rot, piece.x, y + 1) do y = y + 1 end
    end
    for k = 1, 4 do
        local ghost = self.ghost[k]
        local cx, cy
        if piece then cx, cy = piece.x + list[k][1], y + list[k][2] end
        if not piece or cy < 0 or shown[cy * COLS + cx] then
            ghost.outer:SetHidden(true)
        else
            local r, g, b = ME:AllianceColor(piece.alliance)
            ghost.outer:SetHidden(false)
            ghost.outer:ClearAnchors()
            ghost.outer:SetAnchor(TOPLEFT, self.area, TOPLEFT, BOARD_X + cx * TILE + 2, BOARD_Y + cy * TILE + 2)
            ghost.outer:SetCenterColor(r, g, b, 1)
            ghost.inner:SetCenterColor(r * 0.2, g * 0.2, b * 0.2, 1)
        end
    end
end

function G:DrawBoard()
    for index in pairs(shown) do shown[index] = nil end
    local piece = self.state ~= self.STATE_OVER and self.piece
    if piece then
        local list = Rotations(SHAPES[piece.shape])[piece.rot]
        for k = 1, #list do
            local cx, cy = piece.x + list[k][1], piece.y + list[k][2]
            if cy >= 0 then shown[cy * COLS + cx] = piece.alliance end
        end
    end
    for r = 0, ROWS - 1 do
        local row = board[r]
        local flash = self.clearing and self.clearing[r]
        for c = 0, COLS - 1 do
            local index = r * COLS + c
            local value = flash and FLASH or shown[index] or row[c]
            if value or cells[index] then PaintCell(BoardCell(index), value) end
        end
    end
    self:DrawGhost()
end

local function DrawSide(side, piece)
    if not piece then
        for k = 1, 4 do PaintCell(side[k], nil) end
        return
    end
    local shape = SHAPES[piece.shape]
    local left = SIDE_MARGIN + (SIDE_W - shape.size * SIDE_TILE) / 2
    local lift = shape.size == 4 and SIDE_TILE or 0
    for k = 1, 4 do
        local spot = shape.cells[k]
        local fill = side[k].fill
        fill:ClearAnchors()
        fill:SetAnchor(TOPLEFT, G.area, TOPLEFT, left + spot[1] * SIDE_TILE + 2, side.top + spot[2] * SIDE_TILE + 2 - lift)
        PaintCell(side[k], piece.alliance)
    end
end

function G:DrawSides()
    local playing = self.state ~= self.STATE_READY
    DrawSide(self.nextPiece, playing and self.nextUp or nil)
    DrawSide(self.holdPiece, playing and self.held or nil)
    self.holdHint:SetHidden(self.held ~= nil)
end

function G:RefreshLabels()
    self.levelLabel:SetText("Level\n" .. self.level)
    self.rowsLabel:SetText("Rows\n" .. self.rows)
    self.flashLabel:SetText(self.flashText or "")
end

--------------------------------------------------
-- Setup
--------------------------------------------------
function G:Reset()
    self.rows = 0
    self.level = 1
    self.piece = nil
    self.held = nil
    self.swapped = false
    self.clearing = nil
    self.flashText = nil
    for r = 0, ROWS - 1 do board[r] = {} end
    for i = #bag, 1, -1 do bag[i] = nil end
    self.nextUp = NextPiece()
    self:DrawBoard()
    self:DrawSides()
end

function G:Clear()
    self.piece = nil
    self.clearing = nil
end

function G:OnStart()
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    self:Spawn()
end

function G:Spawn(piece)
    if not piece then
        piece = self.nextUp
        self.nextUp = NextPiece()
        self.swapped = false
    end
    local shape = SHAPES[piece.shape]
    local top = ROWS
    for k = 1, 4 do top = zo_min(top, shape.cells[k][2]) end
    self.piece = { shape = piece.shape, rot = 1, x = zo_floor((COLS - shape.size) / 2), y = -top, alliance = piece.alliance }
    self.fallTimer, self.lockTimer, self.lockMoves = 0, 0, 0
    if not Fits(piece.shape, 1, self.piece.x, self.piece.y) then
        self:GameOver()
        self:DrawBoard()
        return
    end
    self:DrawBoard()
    self:DrawSides()
end

--------------------------------------------------
-- Moves
--------------------------------------------------
local function CanControl()
    return G.state == G.STATE_PLAYING and G.piece and not G.clearing and not G.paused
end

function G:AfterMove()
    if Grounded() and self.lockMoves < LOCK_MOVES then
        self.lockTimer = 0
        self.lockMoves = self.lockMoves + 1
    end
    self:DrawBoard()
end

function G:Shift(dx)
    if not CanControl() then return end
    local piece = self.piece
    if Fits(piece.shape, piece.rot, piece.x + dx, piece.y) then
        piece.x = piece.x + dx
        self:AfterMove()
    end
end

function G:Press()
    if not CanControl() then return end
    local piece = self.piece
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

function G:SoftDrop()
    if not CanControl() then return end
    local piece = self.piece
    if Fits(piece.shape, piece.rot, piece.x, piece.y + 1) then
        piece.y = piece.y + 1
        self.fallTimer = 0
        self.score = self.score + SOFT_POINTS
        self:ShowScore()
        self:DrawBoard()
    end
end

function G:Secondary()
    if not CanControl() then return end
    local piece = self.piece
    while Fits(piece.shape, piece.rot, piece.x, piece.y + 1) do
        piece.y = piece.y + 1
        self.score = self.score + DROP_POINTS
    end
    self:ShowScore()
    self:Lock()
end

function G:Shoulder()
    if not CanControl() then return end
    if self.swapped then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    local held = self.held
    self.held = { shape = self.piece.shape, alliance = self.piece.alliance }
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    self:Spawn(held)
    self.swapped = true
end

function G:Lock()
    local piece = self.piece
    local list = Rotations(SHAPES[piece.shape])[piece.rot]
    local over = false
    for k = 1, 4 do
        local cx, cy = piece.x + list[k][1], piece.y + list[k][2]
        if cy < 0 then over = true else board[cy][cx] = piece.alliance end
    end
    self.piece = nil
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    if over then
        self:GameOver()
        self:DrawBoard()
        return
    end
    local full
    for r = 0, ROWS - 1 do
        local filled = true
        for c = 0, COLS - 1 do
            if not board[r][c] then filled = false break end
        end
        if filled then
            full = full or {}
            full[r] = true
        end
    end
    if full then
        self.clearing = full
        self.clearEnd = self.time + CLEAR_TIME
        self:DrawBoard()
        return
    end
    self:Spawn()
end

function G:FinishClear()
    local full = self.clearing
    local count, oneAlliance = 0, false
    for r = 0, ROWS - 1 do
        if full[r] then
            count = count + 1
            local same = true
            for c = 1, COLS - 1 do
                if board[r][c] ~= board[r][0] then same = false break end
            end
            if same then oneAlliance = true end
        end
    end
    local to = ROWS - 1
    for r = ROWS - 1, 0, -1 do
        if not full[r] then
            board[to] = board[r]
            to = to - 1
        end
    end
    for r = to, 0, -1 do board[r] = {} end
    self.clearing = nil

    local points = (ROW_POINTS[count] or ROW_POINTS[#ROW_POINTS]) * self.level
    local lines = {}
    if count >= 4 then lines[#lines + 1] = count .. " rows!" end
    if oneAlliance then
        points = points * ALLIANCE_BONUS
        lines[#lines + 1] = ME:Accent("One alliance row! x" .. ALLIANCE_BONUS)
    end
    self.score = self.score + points
    self.rows = self.rows + count
    local level = 1 + zo_floor(self.rows / ROWS_PER_LEVEL)
    if level > self.level then
        self.level = level
        lines[#lines + 1] = "Level " .. level
    end
    if #lines > 0 then
        self.flashText = table.concat(lines, "\n")
        self.flashEnd = self.time + FLASH_TIME
    end
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    self:Spawn()
    if self.state == self.STATE_PLAYING then self:Refresh() end
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:Move(dx, dy)
    if dx ~= 0 then
        self:Shift(dx)
    elseif dy > 0 then
        self:SoftDrop()
    end
end

function G:Advance(step)
    if self.flashText and self.time >= self.flashEnd then
        self.flashText = nil
        self:RefreshLabels()
    end
    if self.clearing then
        if self.time >= self.clearEnd then self:FinishClear() end
        return
    end
    local piece = self.piece
    if not piece then return end

    if Grounded() then
        self.fallTimer = 0
        self.lockTimer = self.lockTimer + step
        if self.lockTimer >= LOCK_TIME then self:Lock() end
        return
    end

    self.lockTimer = 0
    self.fallTimer = self.fallTimer + step
    local fall = zo_max(START_FALL * FALL_DOWN ^ (self.level - 1), FALL_MIN)
    local moved = false
    while self.fallTimer >= fall do
        self.fallTimer = self.fallTimer - fall
        if not Fits(piece.shape, piece.rot, piece.x, piece.y + 1) then
            self.fallTimer = 0
            break
        end
        piece.y = piece.y + 1
        moved = true
    end
    if moved then self:DrawBoard() end
end

--------------------------------------------------
-- Text
--------------------------------------------------
function G:ReadyText()
    return "Move with " .. ME:Stick() .. " or the D-pad, and hold down to drop faster.\n"
        .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " turns the piece  ·  " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " drops it straight down\n"
        .. GF.ButtonIcon(KEY_GAMEPAD_LEFT_SHOULDER) .. " holds a piece for later\n"
        .. "Fill a row from side to side to clear it.\nA row all in one alliance's color scores double."
end

function G:Description()
    return "Stack falling alliance blocks and fill rows from side to side to clear them."
end

function G:RuleLines()
    return {
        "Clearing 1, 2, 3 or 4 rows at once is 100, 400, 900 or 1,600 points, times your level",
        "A cleared row all in one alliance's color scores double",
        "The outline at the bottom shows where the piece will land",
        "Hold keeps a piece for later. You can use it once for each piece that falls",
        "Every 10 rows is a new level, where pieces fall faster",
        "The game ends when the stack reaches the top",
    }
end

function G:ControlLines()
    return {
        "Move with " .. ME:Stick() .. " or the D-pad, and hold down to drop faster",
        "Press " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to turn the piece",
        "Press " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " to drop it straight down",
        "Press " .. GF.ButtonIcon(KEY_GAMEPAD_LEFT_SHOULDER) .. " to hold it, or swap it with the one you're holding",
    }
end
