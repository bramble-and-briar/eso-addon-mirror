local ME = AllinOne
local Board = ME.BoardGame

--------------------------------------------------
-- Config
--------------------------------------------------
local COLS = 7
local ROWS = 6
local NEED = 4

local G = Board:New("AllianceFour", {
    title     = "Alliance Four",
    gameId    = 1,
    cols      = COLS,
    rows      = ROWS,
    hoverRow  = true,
    recordsKey = "fourRecords",
    levelKey   = "fourLevel",
    oldKeys    = { "fourWins", "fourGroupWins" },
})

local MINE   = 1
local THEIRS = 2

local DIRECTIONS = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }

--------------------------------------------------
-- Rules
--------------------------------------------------
local function Drop(grid, col)
    for y = ROWS - 1, 0, -1 do
        if grid[col][y] == 0 then return y end
    end
    return nil
end

local function LineFrom(grid, x, y, who)
    for d = 1, #DIRECTIONS do
        local dx, dy = DIRECTIONS[d][1], DIRECTIONS[d][2]
        local cells = { { x, y } }
        for step = 1, NEED - 1 do
            local nx, ny = x + dx * step, y + dy * step
            if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS or grid[nx][ny] ~= who then break end
            cells[#cells + 1] = { nx, ny }
        end
        for step = 1, NEED - 1 do
            local nx, ny = x - dx * step, y - dy * step
            if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS or grid[nx][ny] ~= who then break end
            cells[#cells + 1] = { nx, ny }
        end
        if #cells >= NEED then return cells end
    end
    return nil
end

local function Full(grid)
    for x = 0, COLS - 1 do
        if grid[x][0] == 0 then return false end
    end
    return true
end

local function WouldWin(grid, col, who)
    local y = Drop(grid, col)
    if not y then return false end
    grid[col][y] = who
    local win = LineFrom(grid, col, y, who) ~= nil
    grid[col][y] = 0
    return win
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:Reset()
    self.grid = {}
    for x = 0, COLS - 1 do
        self.grid[x] = {}
        for y = 0, ROWS - 1 do self.grid[x][y] = 0 end
    end
    self.winCells = nil
    self.cx, self.cy = 3, 0
end

function G:SideLines(side)
    local who = side == 1 and MINE or THEIRS
    local used = 0
    for x = 0, COLS - 1 do
        for y = 0, ROWS - 1 do
            if self.grid and self.grid[x][y] == who then used = used + 1 end
        end
    end
    return { "Badges left: " .. zo_floor(COLS * ROWS / 2 - used) }
end

function G:Instructions()
    return "Take turns dropping badges into the columns.\n"
        .. "Get 4 in a row across, up and down, or diagonally to win.\n\n"
        .. ME:Stick() .. " or D-pad picks a column  ·  " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " drops your badge"
end

function G:Description()
    return "Drop your alliance badge into a column and be the first to get 4 in a row."
end

function G:RuleLines()
    return {
        "4 in a row can go across, up and down, or diagonally",
        "If the board fills up with no 4 in a row, it's a tie",
    }
end

function G:ControlLines()
    return {
        AllinOne:Stick() .. " or D-pad picks a column",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to drop your badge",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
    }
end

function G:LevelLines()
    return {
        "Easy: misses some of your 4 in a rows",
        "Normal: almost always blocks you",
        "Hard: thinks a few turns ahead",
    }
end

function G:ActName()
    return "Drop"
end

function G:CursorMoved(dx)
    self.cx = zo_max(0, zo_min(COLS - 1, self.cx + dx))
    self:Redraw()
end

function G:Redraw()
    local grid = self.grid
    if not grid then return end
    local win = {}
    if self.winCells then
        for i = 1, #self.winCells do win[self.winCells[i][1] * 10 + self.winCells[i][2]] = true end
    end
    for x = 0, COLS - 1 do
        for y = 0, ROWS - 1 do
            local who = grid[x][y]
            local fill, icon, color
            if who == MINE then
                fill, icon, color = { self.myColor[1] * 0.35, self.myColor[2] * 0.35, self.myColor[3] * 0.35 }, self.myIcon, self.myColor
            elseif who == THEIRS then
                fill, icon, color = { self.theirColor[1] * 0.35, self.theirColor[2] * 0.35, self.theirColor[3] * 0.35 }, self.theirIcon, self.theirColor
            end
            self:Paint(1, x, y, fill, icon, color)
            self:Highlight(1, x, y, win[x * 10 + y] and Board.CURSOR or nil)
        end
    end
    if self.state == Board.STATE_PLAYING and self.myTurn then
        self:ShowHover(1, self.cx, self.myIcon, self.myColor)
    else
        self:ShowHover(1, nil)
    end
    self:ShowCursor(nil)
    self:ShowLast()
end

function G:Place(col, who)
    local y = Drop(self.grid, col)
    if not y then return false end
    self.grid[col][y] = who
    self:SetLast(1, col, y, who == MINE)
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    local line = LineFrom(self.grid, col, y, who)
    if line then
        self.winCells = line
        self:Finish(who == MINE and "win" or "lose")
        return true
    end
    if Full(self.grid) then
        self:Finish("tie")
        return true
    end
    self:SetTurn(who ~= MINE)
    return true
end

function G:Act()
    local col = self.cx
    if not Drop(self.grid, col) then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    self:SendMove(col + 1)
    self:Place(col, MINE)
end

function G:OnRemote(a)
    if self.state ~= Board.STATE_PLAYING or self.myTurn then return end
    local col = (a or 0) - 1
    if col < 0 or col >= COLS then return end
    self:Place(col, THEIRS)
end

--------------------------------------------------
-- Computer
--------------------------------------------------
local function Score(grid, col)
    local y = Drop(grid, col)
    if not y then return -1000 end
    local score = 6 - math.abs(col - 3) * 2
    grid[col][y] = THEIRS
    for x = 0, COLS - 1 do
        if WouldWin(grid, x, MINE) then score = score - 100 end
    end
    for d = 1, #DIRECTIONS do
        local dx, dy = DIRECTIONS[d][1], DIRECTIONS[d][2]
        local run = 1
        for step = 1, 2 do
            local nx, ny = col + dx * step, y + dy * step
            if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS or grid[nx][ny] ~= THEIRS then break end
            run = run + 1
        end
        for step = 1, 2 do
            local nx, ny = col - dx * step, y - dy * step
            if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS or grid[nx][ny] ~= THEIRS then break end
            run = run + 1
        end
        score = score + run * 2
    end
    grid[col][y] = 0
    return score + math.random() * 3
end

local ORDER = { 3, 2, 4, 1, 5, 0, 6 }
local SEARCH_DEPTH = 5

local function Makes4(grid, x, y, who)
    for d = 1, #DIRECTIONS do
        local dx, dy = DIRECTIONS[d][1], DIRECTIONS[d][2]
        local run = 1
        for side = -1, 1, 2 do
            local nx, ny = x + dx * side, y + dy * side
            while run < NEED and nx >= 0 and nx < COLS and ny >= 0 and ny < ROWS and grid[nx][ny] == who do
                run = run + 1
                nx, ny = nx + dx * side, ny + dy * side
            end
        end
        if run >= NEED then return true end
    end
    return false
end

local function Search(grid, who, depth, low, high)
    local best
    for i = 1, COLS do
        local x = ORDER[i]
        local y = Drop(grid, x)
        if y then
            local score
            if Makes4(grid, x, y, who) then
                score = 100 + depth
            elseif depth <= 1 then
                score = 3 - math.abs(x - 3)
            else
                grid[x][y] = who
                score = -Search(grid, who == MINE and THEIRS or MINE, depth - 1, -high, -low)
                grid[x][y] = 0
            end
            if not best or score > best then best = score end
            if best > low then low = best end
            if low >= high then break end
        end
    end
    return best or 0
end

function G:AiHard()
    local grid = self.grid
    local open = {}
    for i = 1, COLS do
        if Drop(grid, ORDER[i]) then open[#open + 1] = ORDER[i] end
    end
    self:Think(open, function(x)
        local y = Drop(grid, x)
        if Makes4(grid, x, y, THEIRS) then return 1000 end
        grid[x][y] = THEIRS
        local score = -Search(grid, MINE, SEARCH_DEPTH, -1000, 1000) + math.random() * 0.5
        grid[x][y] = 0
        return score
    end, function(x) G:Place(x, THEIRS) end)
end

function G:AiEasy()
    local grid = self.grid
    for x = 0, COLS - 1 do
        if WouldWin(grid, x, THEIRS) and math.random() < 0.6 then return self:Place(x, THEIRS) end
    end
    for x = 0, COLS - 1 do
        if WouldWin(grid, x, MINE) and math.random() < 0.45 then return self:Place(x, THEIRS) end
    end
    local open = {}
    for x = 0, COLS - 1 do
        if Drop(grid, x) then open[#open + 1] = x end
    end
    if #open > 0 then self:Place(open[math.random(1, #open)], THEIRS) end
end

function G:AiTurn()
    local level = self:Level()
    if level == "Hard" then return self:AiHard() end
    if level == "Easy" then return self:AiEasy() end
    local grid = self.grid
    for x = 0, COLS - 1 do
        if WouldWin(grid, x, THEIRS) then
            self:Place(x, THEIRS)
            return
        end
    end
    for x = 0, COLS - 1 do
        if WouldWin(grid, x, MINE) and math.random() < 0.9 then
            self:Place(x, THEIRS)
            return
        end
    end
    local best, bestScore
    for x = 0, COLS - 1 do
        local score = Score(grid, x)
        if score > -1000 and (not bestScore or score > bestScore) then
            best, bestScore = x, score
        end
    end
    if best then self:Place(best, THEIRS) end
end
