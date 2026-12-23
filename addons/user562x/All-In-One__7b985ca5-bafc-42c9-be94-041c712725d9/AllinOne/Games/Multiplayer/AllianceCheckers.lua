local ME = AllinOne
local Board = ME.BoardGame

--------------------------------------------------
-- Config
--------------------------------------------------
local SIZE      = 8
local DRAW_MOVES = 60
local KING_ICON = "EsoUI/Art/Compass/groupLeader.dds"

local G = Board:New("AllianceCheckers", {
    title     = "Alliance Checkers",
    gameId    = 3,
    cols      = SIZE,
    rows      = SIZE,
    iconScale = 0.7,
    recordsKey = "checkersRecords",
    levelKey   = "checkersLevel",
    oldKeys    = { "checkersWins", "checkersGroupWins" },
})

local MINE   = 1
local THEIRS = 2

local DARK  = { 0.1, 0.12, 0.17 }
local LIGHT = { 0.26, 0.3, 0.4 }
local DOT   = { 0.85, 0.85, 0.85 }
local PICKED = { 1, 1, 1 }
local MUST   = { 0.44, 0.83, 0.54 }

local ALL_DIRS = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }

--------------------------------------------------
-- Rules
--------------------------------------------------
local function Inside(x, y)
    return x >= 0 and x < SIZE and y >= 0 and y < SIZE
end

local function Forward(who)
    return who == MINE and -1 or 1
end

local function Dirs(piece)
    if piece.king then return ALL_DIRS end
    local f = Forward(piece.who)
    return { { -1, f }, { 1, f } }
end

local function Captures(grid, x, y)
    local piece = grid[x][y]
    local list = {}
    if not piece then return list end
    local dirs = Dirs(piece)
    for i = 1, #dirs do
        local dx, dy = dirs[i][1], dirs[i][2]
        local mx, my, tx, ty = x + dx, y + dy, x + dx * 2, y + dy * 2
        if Inside(tx, ty) and not grid[tx][ty] then
            local middle = grid[mx][my]
            if middle and middle.who ~= piece.who then
                list[#list + 1] = { fx = x, fy = y, tx = tx, ty = ty, cx = mx, cy = my }
            end
        end
    end
    return list
end

local function Steps(grid, x, y)
    local piece = grid[x][y]
    local list = {}
    if not piece then return list end
    local dirs = Dirs(piece)
    for i = 1, #dirs do
        local tx, ty = x + dirs[i][1], y + dirs[i][2]
        if Inside(tx, ty) and not grid[tx][ty] then
            list[#list + 1] = { fx = x, fy = y, tx = tx, ty = ty }
        end
    end
    return list
end

local function AllMoves(grid, who)
    local captures, steps = {}, {}
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            local piece = grid[x][y]
            if piece and piece.who == who then
                local c = Captures(grid, x, y)
                for i = 1, #c do captures[#captures + 1] = c[i] end
                if #captures == 0 then
                    local s = Steps(grid, x, y)
                    for i = 1, #s do steps[#steps + 1] = s[i] end
                end
            end
        end
    end
    if #captures > 0 then return captures, true end
    return steps, false
end

local function KingRow(who)
    return who == MINE and 0 or SIZE - 1
end

local function Apply(grid, move)
    local piece = grid[move.fx][move.fy]
    grid[move.fx][move.fy] = nil
    grid[move.tx][move.ty] = piece
    local captured = false
    if move.cx then
        grid[move.cx][move.cy] = nil
        captured = true
    end
    local crowned = false
    if not piece.king and move.ty == KingRow(piece.who) then
        piece.king = true
        crowned = true
    end
    return captured, crowned
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:SideLines(side)
    local who = side == 1 and MINE or THEIRS
    local mine, kings, theirs = 0, 0, 0
    if self.grid then
        for x = 0, SIZE - 1 do
            for y = 0, SIZE - 1 do
                local piece = self.grid[x][y]
                if piece and piece.who == who then
                    mine = mine + 1
                    if piece.king then kings = kings + 1 end
                elseif piece then
                    theirs = theirs + 1
                end
            end
        end
    end
    return { "Pieces: " .. mine, "Kings: " .. kings, "Captured: " .. (12 - theirs) }
end

function G:Reset()
    self.grid = {}
    for x = 0, SIZE - 1 do self.grid[x] = {} end
    for y = 0, SIZE - 1 do
        for x = 0, SIZE - 1 do
            if (x + y) % 2 == 1 then
                if y <= 2 then self.grid[x][y] = { who = THEIRS } end
                if y >= SIZE - 3 then self.grid[x][y] = { who = MINE } end
            end
        end
    end
    self.picked = nil
    self.chain = nil
    self.quiet = 0
    self.cx, self.cy = 2, 5
end

function G:Instructions()
    return "Move diagonally forward and jump over pieces to take them.\n"
        .. "If you can jump, you have to. Reach the far side to become a king.\n\n"
        .. ME:Stick() .. " or D-pad moves  ·  " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " picks a piece, then where it goes"
end

function G:Description()
    return "Checkers with alliance badges. Take all of the other side's pieces, or leave them with no moves, to win."
end

function G:RuleLines()
    return {
        "Pieces move one square diagonally forward",
        "Jump over a piece to take it, and keep jumping if you can",
        "If you can jump, you have to. Pieces that can jump have a green outline",
        "A piece that reaches the far side becomes a king and can move backward too",
        "60 moves in a row with no jumps is a tie",
    }
end

function G:ControlLines()
    return {
        AllinOne:Stick() .. " or D-pad moves around the board",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " on a piece to pick it, then on a dot to move there",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " on the picked piece again to put it back",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
    }
end

function G:LevelLines()
    return {
        "Easy: moves without much of a plan",
        "Normal: takes your pieces and tries to keep its own safe",
        "Hard: thinks a few turns ahead",
    }
end

function G:ActName()
    local piece = self.grid and self.grid[self.cx] and self.grid[self.cx][self.cy]
    if self.picked and not self.chain and self.picked.x == self.cx and self.picked.y == self.cy then return "Put Back" end
    if piece and piece.who == MINE and not self.chain then return "Pick" end
    return "Move"
end

function G:LegalFor(x, y)
    local moves, capturing = AllMoves(self.grid, MINE)
    local list = {}
    for i = 1, #moves do
        local m = moves[i]
        if m.fx == x and m.fy == y then list[#list + 1] = m end
    end
    return list, capturing
end

function G:Destinations()
    local set = {}
    local from = self.chain or self.picked
    if not from or not self.myTurn then return set end
    local list
    if self.chain then
        list = Captures(self.grid, from.x, from.y)
    else
        list = self:LegalFor(from.x, from.y)
    end
    for i = 1, #list do set[list[i].tx * 10 + list[i].ty] = list[i] end
    return set
end

function G:Redraw()
    local grid = self.grid
    if not grid then return end
    local targets = self:Destinations()
    local from = self.chain or self.picked
    local must
    if self.state == Board.STATE_PLAYING and self.myTurn and not from then
        local moves, capturing = AllMoves(grid, MINE)
        if capturing then
            must = {}
            for i = 1, #moves do must[moves[i].fx * 10 + moves[i].fy] = true end
        end
    end
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            local dark = (x + y) % 2 == 1
            local piece = grid[x][y]
            local fill = dark and DARK or LIGHT
            local icon, color, mark
            if piece then
                local base = piece.who == MINE and self.myColor or self.theirColor
                fill = { base[1] * 0.3, base[2] * 0.3, base[3] * 0.3 }
                icon = piece.who == MINE and self.myIcon or self.theirIcon
                color = base
                if piece.king then mark = KING_ICON end
            end
            local dot = targets[x * 10 + y] and DOT or nil
            self:Paint(1, x, y, fill, icon, color, mark, dot)
            local picked = from and from.x == x and from.y == y
            self:Highlight(1, x, y, picked and PICKED or (must and must[x * 10 + y] and MUST) or nil)
        end
    end
    if self.state == Board.STATE_PLAYING and self.myTurn then
        self:ShowCursor(1, self.cx, self.cy)
    else
        self:ShowCursor(nil)
    end
    self:ShowLast()
end

function G:Hint()
    if self.chain then return "Keep jumping" end
    local _, capturing = AllMoves(self.grid, self.myTurn and MINE or THEIRS)
    if capturing and self.myTurn then return "You have to jump" end
    return ""
end

function G:EndTurn(who)
    local other = who == MINE and THEIRS or MINE
    local moves = AllMoves(self.grid, other)
    if #moves == 0 then
        self:Finish(who == MINE and "win" or "lose")
        return
    end
    if self.quiet >= DRAW_MOVES then
        self:Finish("tie", DRAW_MOVES .. " moves with no jumps.")
        return
    end
    self:SetTurn(other == MINE)
end

function G:DoMove(move, who)
    local captured, crowned = Apply(self.grid, move)
    self:SetLast(1, move.tx, move.ty, who == MINE)
    PlaySound(captured and SOUNDS.GAMEPAD_MENU_FORWARD or SOUNDS.GAMEPAD_MENU_DOWN)
    if captured then
        self.quiet = 0
        if not crowned and #Captures(self.grid, move.tx, move.ty) > 0 then
            self.chain = { x = move.tx, y = move.ty }
            self.picked = nil
            if who == MINE then
                self.cx, self.cy = move.tx, move.ty
                self:Redraw()
                self:RefreshText()
            else
                self:SetTurn(false)
            end
            return true
        end
    else
        self.quiet = self.quiet + 1
    end
    self.chain = nil
    self.picked = nil
    self:EndTurn(who)
    return false
end

local function Flip(x, y)
    return (SIZE - 1 - y) * SIZE + (SIZE - 1 - x) + 1
end

local function Unflip(value)
    value = (value or 1) - 1
    return value % SIZE, zo_floor(value / SIZE)
end

function G:Act()
    local x, y = self.cx, self.cy
    local targets = self:Destinations()
    local move = targets[x * 10 + y]
    if move then
        self:SendMove(Flip(move.fx, move.fy), Flip(move.tx, move.ty))
        self:DoMove(move, MINE)
        return
    end
    if self.chain then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    if self.picked and self.picked.x == x and self.picked.y == y then
        self.picked = nil
        self:Redraw()
        KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
        return
    end
    local piece = self.grid[x][y]
    if piece and piece.who == MINE and #self:LegalFor(x, y) > 0 then
        self.picked = { x = x, y = y }
        PlaySound(SOUNDS.GAMEPAD_MENU_UP)
        self:Redraw()
        KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
        return
    end
    PlaySound(SOUNDS.NEGATIVE_CLICK)
end

function G:CursorMoved(dx, dy)
    self.cx = zo_max(0, zo_min(SIZE - 1, self.cx + dx))
    self.cy = zo_max(0, zo_min(SIZE - 1, self.cy + dy))
    self:Redraw()
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
end

function G:OnRemote(a, b)
    if self.state ~= Board.STATE_PLAYING or self.myTurn then return end
    local fx, fy = Unflip(a)
    local tx, ty = Unflip(b)
    if not Inside(fx, fy) or not Inside(tx, ty) then return end
    local piece = self.grid[fx][fy]
    if not piece or piece.who ~= THEIRS then return end
    local move = { fx = fx, fy = fy, tx = tx, ty = ty }
    if math.abs(tx - fx) == 2 then
        move.cx, move.cy = (fx + tx) / 2, (fy + ty) / 2
    end
    self:DoMove(move, THEIRS)
end

--------------------------------------------------
-- Computer
--------------------------------------------------
local function Threatened(grid, x, y)
    for i = 1, #ALL_DIRS do
        local dx, dy = ALL_DIRS[i][1], ALL_DIRS[i][2]
        local ax, ay = x + dx, y + dy
        local bx, by = x - dx, y - dy
        if Inside(ax, ay) and Inside(bx, by) then
            local attacker = grid[ax][ay]
            if attacker and attacker.who == MINE and not grid[bx][by] then
                local f = Forward(MINE)
                if attacker.king or (y - ay) == f then return true end
            end
        end
    end
    return false
end

local function CopyGrid(grid)
    local copy = {}
    for x = 0, SIZE - 1 do
        copy[x] = {}
        for y = 0, SIZE - 1 do
            local p = grid[x][y]
            if p then copy[x][y] = { who = p.who, king = p.king } end
        end
    end
    return copy
end

local SEARCH_DEPTH = 4

local function Material(grid)
    local score = 0
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            local piece = grid[x][y]
            if piece then
                local value = piece.king and 17 or 10
                if not piece.king then value = value + (piece.who == THEIRS and y or SIZE - 1 - y) * 0.2 end
                score = score + (piece.who == THEIRS and value or -value)
            end
        end
    end
    return score
end

local Search

local function Try(grid, move, who, depth, low, high)
    local piece = grid[move.fx][move.fy]
    local wasKing = piece.king
    local taken = move.cx and grid[move.cx][move.cy] or nil
    local captured, crowned = Apply(grid, move)
    local score
    if captured and not crowned and #Captures(grid, move.tx, move.ty) > 0 then
        score = Search(grid, who, depth, low, high, move.tx, move.ty)
    else
        score = Search(grid, who == MINE and THEIRS or MINE, depth - 1, low, high)
    end
    grid[move.tx][move.ty] = nil
    grid[move.fx][move.fy] = piece
    piece.king = wasKing
    if taken then grid[move.cx][move.cy] = taken end
    return score
end

function Search(grid, who, depth, low, high, chainX, chainY)
    local moves
    if chainX then moves = Captures(grid, chainX, chainY) else moves = AllMoves(grid, who) end
    if #moves == 0 then return who == THEIRS and -500 - depth or 500 + depth end
    if depth <= 0 and not chainX then return Material(grid) end
    local best
    for i = 1, #moves do
        local score = Try(grid, moves[i], who, depth, low, high)
        if who == THEIRS then
            if not best or score > best then best = score end
            if best > low then low = best end
        else
            if not best or score < best then best = score end
            if best < high then high = best end
        end
        if low >= high then break end
    end
    return best
end

function G:AiHard(moves)
    local grid = self.grid
    self:Think(moves, function(move)
        if #moves == 1 then return 0 end
        return Try(grid, move, THEIRS, SEARCH_DEPTH, -1000, 1000) + math.random() * 0.3
    end, function(move) G:DoMove(move, THEIRS) end)
end

function G:AiTurn()
    local moves
    if self.chain then
        moves = Captures(self.grid, self.chain.x, self.chain.y)
    else
        moves = AllMoves(self.grid, THEIRS)
    end
    if #moves == 0 then return end
    local level = self:Level()
    if level == "Hard" then
        self:AiHard(moves)
        return
    end
    if level == "Easy" and math.random() < 0.7 then
        self:DoMove(moves[math.random(1, #moves)], THEIRS)
        return
    end
    local best, bestScore
    for i = 1, #moves do
        local m = moves[i]
        local copy = CopyGrid(self.grid)
        local captured, crowned = Apply(copy, m)
        local score = math.random() * 2
        if captured then score = score + 10 end
        if crowned then score = score + 6 end
        if captured and not crowned and #Captures(copy, m.tx, m.ty) > 0 then score = score + 8 end
        if Threatened(copy, m.tx, m.ty) then score = score - 9 end
        if Threatened(self.grid, m.fx, m.fy) then score = score + 4 end
        if not copy[m.tx][m.ty].king then score = score + m.ty * 0.3 end
        if m.tx == 0 or m.tx == SIZE - 1 then score = score + 1 end
        if not bestScore or score > bestScore then best, bestScore = m, score end
    end
    self:DoMove(best, THEIRS)
end
