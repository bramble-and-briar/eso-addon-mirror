local ME = AllinOne
local Board = ME.BoardGame

--------------------------------------------------
-- Config
--------------------------------------------------
local SIZE   = 3
local MISTAKES = { Easy = 0.6, Normal = 0.2, Hard = 0 }

local G = Board:New("AllianceThree", {
    title     = "Alliance Three",
    gameId    = 4,
    cols      = SIZE,
    rows      = SIZE,
    iconScale = 0.62,
    recordsKey = "threeRecords",
    levelKey   = "threeLevel",
    oldKeys    = { "threeWins", "threeGroupWins" },
})

local MINE   = 1
local THEIRS = 2

local LINES = {
    { 0, 1, 2 }, { 3, 4, 5 }, { 6, 7, 8 },
    { 0, 3, 6 }, { 1, 4, 7 }, { 2, 5, 8 },
    { 0, 4, 8 }, { 2, 4, 6 },
}

--------------------------------------------------
-- Rules
--------------------------------------------------
local function Winner(cells)
    for i = 1, #LINES do
        local a, b, c = LINES[i][1], LINES[i][2], LINES[i][3]
        local who = cells[a]
        if who ~= 0 and cells[b] == who and cells[c] == who then return who, LINES[i] end
    end
    return nil
end

local function Full(cells)
    for i = 0, 8 do
        if cells[i] == 0 then return false end
    end
    return true
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:Reset()
    self.marks = {}
    for i = 0, 8 do self.marks[i] = 0 end
    self.winLine = nil
    self.cx, self.cy = 1, 1
end

function G:Instructions()
    return "Take turns placing badges on the board.\n"
        .. "Get 3 in a row across, up and down, or diagonally to win.\n\n"
        .. ME:Stick() .. " or D-pad picks a square  ·  " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " places your badge"
end

function G:Description()
    return "Place your alliance badge and be the first to get 3 in a row."
end

function G:RuleLines()
    return {
        "3 in a row can go across, up and down, or diagonally",
        "If every square fills up with no 3 in a row, it's a tie",
    }
end

function G:ControlLines()
    return {
        AllinOne:Stick() .. " or D-pad picks a square",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to place your badge",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
    }
end

function G:LevelLines()
    return {
        "Easy: makes a lot of mistakes",
        "Normal: makes a mistake now and then",
        "Hard: never makes a mistake, so the best you can do is tie",
    }
end

function G:ActName()
    return "Place"
end

function G:Redraw()
    local marks = self.marks
    if not marks then return end
    local win = {}
    if self.winLine then
        for i = 1, #self.winLine do win[self.winLine[i]] = true end
    end
    for i = 0, 8 do
        local x, y = i % SIZE, zo_floor(i / SIZE)
        local who = marks[i]
        local fill, icon, color
        if who == MINE then
            fill, icon, color = { self.myColor[1] * 0.35, self.myColor[2] * 0.35, self.myColor[3] * 0.35 }, self.myIcon, self.myColor
        elseif who == THEIRS then
            fill, icon, color = { self.theirColor[1] * 0.35, self.theirColor[2] * 0.35, self.theirColor[3] * 0.35 }, self.theirIcon, self.theirColor
        end
        self:Paint(1, x, y, fill, icon, color)
        self:Highlight(1, x, y, win[i] and Board.CURSOR or nil)
    end
    if self.state == Board.STATE_PLAYING and self.myTurn then
        self:ShowCursor(1, self.cx, self.cy)
    else
        self:ShowCursor(nil)
    end
    self:ShowLast()
end

function G:Place(index, who)
    if self.marks[index] ~= 0 then return false end
    self.marks[index] = who
    self:SetLast(1, index % SIZE, zo_floor(index / SIZE), who == MINE)
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    local winner, line = Winner(self.marks)
    if winner then
        self.winLine = line
        self:Finish(winner == MINE and "win" or "lose")
        return true
    end
    if Full(self.marks) then
        self:Finish("tie")
        return true
    end
    self:SetTurn(who ~= MINE)
    return true
end

function G:Act()
    local index = self.cy * SIZE + self.cx
    if self.marks[index] ~= 0 then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    self:SendMove(index + 1)
    self:Place(index, MINE)
end

function G:OnRemote(a)
    if self.state ~= Board.STATE_PLAYING or self.myTurn then return end
    local index = (a or 0) - 1
    if index < 0 or index > 8 then return end
    self:Place(index, THEIRS)
end

--------------------------------------------------
-- Computer
--------------------------------------------------
local function Minimax(marks, who, depth)
    local winner = Winner(marks)
    if winner == THEIRS then return 10 - depth end
    if winner == MINE then return depth - 10 end
    if Full(marks) then return 0 end
    local best = who == THEIRS and -100 or 100
    for i = 0, 8 do
        if marks[i] == 0 then
            marks[i] = who
            local score = Minimax(marks, who == THEIRS and MINE or THEIRS, depth + 1)
            marks[i] = 0
            if who == THEIRS then
                if score > best then best = score end
            elseif score < best then
                best = score
            end
        end
    end
    return best
end

function G:AiTurn()
    local marks = self.marks
    local open = {}
    for i = 0, 8 do
        if marks[i] == 0 then open[#open + 1] = i end
    end
    if #open == 0 then return end
    if math.random() < MISTAKES[self:Level()] then
        self:Place(open[math.random(1, #open)], THEIRS)
        return
    end
    local best, bestScore = {}, nil
    for i = 1, #open do
        local index = open[i]
        marks[index] = THEIRS
        local score = Minimax(marks, MINE, 1)
        marks[index] = 0
        if not bestScore or score > bestScore then
            best, bestScore = { index }, score
        elseif score == bestScore then
            best[#best + 1] = index
        end
    end
    self:Place(best[math.random(1, #best)], THEIRS)
end
