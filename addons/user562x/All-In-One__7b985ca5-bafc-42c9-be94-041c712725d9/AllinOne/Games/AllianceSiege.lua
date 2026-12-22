local ME = AllinOne
local Board = ME.BoardGame

--------------------------------------------------
-- Config
--------------------------------------------------
local SIZE  = 8
local KEEPS = { 4, 3, 3, 2 }

local G = Board:New("AllianceSiege", {
    title       = "Alliance Siege",
    gameId      = 2,
    cols        = SIZE,
    rows        = SIZE,
    boards      = 2,
    iconScale   = 0.66,
    boardLabels = { "Your land", "Their land" },
    recordsKey = "siegeRecords",
    levelKey   = "siegeLevel",
    oldKeys    = { "siegeWins", "siegeGroupWins" },
})

local MOVE_READY  = 1
local MOVE_GUESS  = 2
local MOVE_RESULT = 3

local STONE     = { 0.34, 0.35, 0.4 }
local MISS_DOT  = { 0.5, 0.52, 0.58 }
local BURNT     = { 0.45, 0.1, 0.08 }
local FIRE_DOT  = { 1, 0.45, 0.15 }

local TOTAL = 0
for i = 1, #KEEPS do TOTAL = TOTAL + KEEPS[i] end

--------------------------------------------------
-- Keeps
--------------------------------------------------
local function EmptyGrid(value)
    local grid = {}
    for x = 0, SIZE - 1 do
        grid[x] = {}
        for y = 0, SIZE - 1 do grid[x][y] = value end
    end
    return grid
end

local function PlaceKeeps()
    for _ = 1, 200 do
        local grid = EmptyGrid(0)
        local keeps = {}
        local ok = true
        for index = 1, #KEEPS do
            local size = KEEPS[index]
            local placed = false
            for _ = 1, 100 do
                local horizontal = math.random() < 0.5
                local x0 = math.random(0, horizontal and SIZE - size or SIZE - 1)
                local y0 = math.random(0, horizontal and SIZE - 1 or SIZE - size)
                local free = true
                for i = 0, size - 1 do
                    local x, y = x0 + (horizontal and i or 0), y0 + (horizontal and 0 or i)
                    if grid[x][y] ~= 0 then free = false break end
                end
                if free then
                    local keep = { size = size, x = x0, y = y0, horizontal = horizontal, hits = 0 }
                    for i = 0, size - 1 do
                        local x, y = x0 + (horizontal and i or 0), y0 + (horizontal and 0 or i)
                        grid[x][y] = index
                    end
                    keeps[index] = keep
                    placed = true
                    break
                end
            end
            if not placed then ok = false break end
        end
        if ok then return grid, keeps end
    end
    return EmptyGrid(0), {}
end

local function KeepCells(keep)
    local list = {}
    for i = 0, keep.size - 1 do
        list[#list + 1] = { keep.x + (keep.horizontal and i or 0), keep.y + (keep.horizontal and 0 or i) }
    end
    return list
end

local function Fire(grid, keeps, x, y)
    local index = grid[x][y]
    if index == 0 then return false, 0, false end
    local keep = keeps[index]
    keep.hits = keep.hits + 1
    local sunk = keep.hits >= keep.size and index or 0
    local all = true
    for i = 1, #keeps do
        if keeps[i].hits < keeps[i].size then all = false break end
    end
    return true, sunk, all
end

--------------------------------------------------
-- Game
--------------------------------------------------
function G:Reset()
    self.myGrid, self.myKeeps = PlaceKeeps()
    self.incoming = EmptyGrid(nil)
    self.shots = EmptyGrid(nil)
    self.phase = "place"
    self.meReady = false
    self.themReady = false
    self.aiGrid, self.aiKeeps = nil, nil
    self.aiShots = nil
    self.sunk = {}
    self.cx, self.cy = 3, 3
end

local TILE_W   = 30
local TILE_GAP = 34
local ROW_GAP  = 42

local function KeepRows(name, parent, top)
    local rows = {}
    for index = 1, #KEEPS do
        rows[index] = {}
        for i = 1, KEEPS[index] do
            local box = Board.Solid(name .. index .. "_" .. i, parent, 8)
            box:SetDimensions(TILE_W, TILE_W - 2)
            box:SetAnchor(TOP, parent, TOP, (i - (KEEPS[index] + 1) / 2) * TILE_GAP, top + (index - 1) * ROW_GAP)
            rows[index][i] = box
        end
    end
    return rows
end

function G:OnCreate()
    local parent = self.middlePanel.box.control
    self.theirRows = KeepRows(self.uiName .. "Theirs", parent, 78)
    self.myRows = KeepRows(self.uiName .. "Mine", parent, 338)
    self.middlePanel.bottom:ClearAnchors()
    self.middlePanel.bottom:SetAnchor(TOP, parent, TOP, 0, 290)
end

function G:ShowKeeps()
    if not self.myRows then return end
    for index = 1, #KEEPS do
        local hits = self.myKeeps[index] and self.myKeeps[index].hits or 0
        for i = 1, KEEPS[index] do
            local color = self.sunk[index] and BURNT or self.theirColor
            self.theirRows[index][i]:SetCenterColor(color[1], color[2], color[3], 1)
            color = i <= hits and BURNT or self.myColor
            self.myRows[index][i]:SetCenterColor(color[1], color[2], color[3], 1)
        end
    end
end

function G:MiddleLines()
    return { ME:Accent("Their keeps") }, { ME:Accent("Your keeps") }
end

function G:Begin(first)
    self.first = first
    Board.Begin(self, true)
end

function G:OnMatchStart()
    self.myTurn = true
    self:Redraw()
    self:RefreshText()
end

function G:Instructions()
    return "Hide your 4 keeps, then take turns firing at the other side's land.\n"
        .. "Burn down all of their keeps first to win.\n\n"
        .. ME:Stick() .. " or D-pad aims  ·  " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " fires"
end

function G:Description()
    return "Hide your keeps and take turns firing at the other side's land until one side's keeps are all burned down."
end

function G:RuleLines()
    return {
        "Each side has 4 keeps that take up 4, 3, 3 and 2 squares",
        "Before the fight, " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " shuffles where your keeps are",
        "A hit shows fire, a miss shows a grey dot",
        "When a whole keep burns down, it shows on their land, and turns red in the list in the middle",
    }
end

function G:ControlLines()
    return {
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " to shuffle your keeps, then " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " when you're ready",
        AllinOne:Stick() .. " or D-pad aims at their land",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to fire",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
    }
end

function G:LevelLines()
    return {
        "Easy: fires almost anywhere",
        "Normal: goes after a keep once it hits it",
        "Hard: works out where your keeps are most likely to be",
    }
end

function G:ActName()
    if self.phase == "place" then return "Ready" end
    return "Fire"
end

function G:SecondaryName()
    return "Shuffle"
end

function G:SecondaryVisible()
    return self.state == Board.STATE_PLAYING and self.phase == "place" and not self.meReady
end

function G:Secondary()
    if not self:SecondaryVisible() then return end
    self.myGrid, self.myKeeps = PlaceKeeps()
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    self:Redraw()
end

function G:StatusText()
    if self.phase == "place" then
        if not self.meReady then return ME:Accent("Hide your keeps") end
        return "Waiting for " .. self:OpponentName()
    end
    return Board.StatusText(self)
end

function G:Hint()
    if self.phase == "place" then return "Your keeps: " .. TOTAL .. " squares" end
    return ""
end

function G:Redraw()
    if not self.myGrid then return end
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            local keep = self.myGrid[x][y] ~= 0
            local shot = self.incoming[x][y]
            local fill, icon, color, dot
            if keep then
                fill, icon, color = STONE, self.myIcon, self.myColor
                if shot == "hit" then
                    fill, color, dot = BURNT, { self.myColor[1], self.myColor[2], self.myColor[3], 0.5 }, FIRE_DOT
                end
            elseif shot == "miss" then
                dot = MISS_DOT
            end
            self:Paint(1, x, y, fill, icon, color, nil, dot)

            local mark = self.shots[x][y]
            fill, icon, color, dot = nil, nil, nil, nil
            if mark == "miss" then
                dot = MISS_DOT
            elseif mark == "hit" then
                fill, dot = BURNT, FIRE_DOT
            elseif mark == "sunk" then
                fill, icon, color = { self.theirColor[1] * 0.35, self.theirColor[2] * 0.35, self.theirColor[3] * 0.35 }, self.theirIcon, self.theirColor
                dot = FIRE_DOT
            end
            self:Paint(2, x, y, fill, icon, color, nil, dot)
        end
    end
    if self.state == Board.STATE_PLAYING and self.phase == "battle" and self.myTurn then
        self:ShowCursor(2, self.cx, self.cy)
    else
        self:ShowCursor(nil)
    end
    self:ShowLast()
    self:ShowKeeps()
end

function G:StartBattle()
    self.phase = "battle"
    if self.match then
        self:SetTurn(self.match.first)
    else
        self:SetTurn(self.first)
    end
end

function G:Act()
    if self.phase == "place" then
        if self.meReady then return end
        self.meReady = true
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        if self.match then
            self:SendMove(MOVE_READY)
            if self.themReady then
                self:StartBattle()
            else
                self.myTurn = false
                self:Redraw()
                self:RefreshText()
            end
        else
            self.aiGrid, self.aiKeeps = PlaceKeeps()
            self.aiShots = EmptyGrid(nil)
            self:StartBattle()
        end
        return
    end
    local x, y = self.cx, self.cy
    if self.shots[x][y] then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    if self.match then
        self.shots[x][y] = "wait"
        self:SendMove(MOVE_GUESS, y * SIZE + x + 1)
        self.myTurn = false
        self:Redraw()
        self:RefreshText()
        return
    end
    local hit, sunk, all = Fire(self.aiGrid, self.aiKeeps, x, y)
    self:MarkShot(x, y, hit, sunk, all, sunk > 0 and self.aiKeeps[sunk] or nil)
end

function G:MarkShot(x, y, hit, sunk, all, keep)
    self.shots[x][y] = hit and "hit" or "miss"
    PlaySound(hit and SOUNDS.GAMEPAD_MENU_FORWARD or SOUNDS.GAMEPAD_MENU_DOWN)
    if sunk and sunk > 0 then self.sunk[sunk] = true end
    if keep then
        local cells = KeepCells(keep)
        for i = 1, #cells do self.shots[cells[i][1]][cells[i][2]] = "sunk" end
    end
    if all then
        self:Finish("win", "You burned down all of their keeps.")
        return
    end
    self:SetTurn(false)
end

function G:TakeShot(x, y)
    local hit, sunk, all = Fire(self.myGrid, self.myKeeps, x, y)
    self.incoming[x][y] = hit and "hit" or "miss"
    self:SetLast(1, x, y, false)
    PlaySound(hit and SOUNDS.NEGATIVE_CLICK or SOUNDS.GAMEPAD_MENU_DOWN)
    return hit, sunk, all
end

function G:OnRemote(a, b, c, d)
    if self.state ~= Board.STATE_PLAYING then return end
    if a == MOVE_READY then
        self.themReady = true
        if self.meReady and self.phase == "place" then self:StartBattle() else self:RefreshText() end
        return
    end
    local cell = (b or 1) - 1
    local x, y = cell % SIZE, zo_floor(cell / SIZE)
    if x < 0 or x >= SIZE or y < 0 or y >= SIZE then return end
    if a == MOVE_GUESS then
        if self.myTurn or self.incoming[x][y] then return end
        local hit, sunk, all = self:TakeShot(x, y)
        local keep = sunk > 0 and self.myKeeps[sunk] or nil
        local code = (hit and 1 or 0) + (all and 2 or 0) + sunk * 4
        local origin = keep and ((keep.y * SIZE + keep.x) + (keep.horizontal and 64 or 0) + 1) or 0
        self:SendMove(MOVE_RESULT, b, code, origin)
        if all then
            self:Finish("lose", "All of your keeps burned down.")
            return
        end
        self:SetTurn(true)
    elseif a == MOVE_RESULT then
        if self.shots[x][y] ~= "wait" then return end
        local hit = (c or 0) % 2 == 1
        local all = zo_floor((c or 0) / 2) % 2 == 1
        local sunk = zo_floor((c or 0) / 4)
        local keep
        if sunk > 0 and (d or 0) > 0 then
            local origin = d - 1
            local horizontal = origin >= 64
            origin = origin % 64
            keep = { size = KEEPS[sunk] or 2, x = origin % SIZE, y = zo_floor(origin / SIZE), horizontal = horizontal }
        end
        self:MarkShot(x, y, hit, sunk, all, keep)
    end
end

--------------------------------------------------
-- Computer
--------------------------------------------------
function G:AiLikely()
    local shots = self.aiShots
    local best, spots = 0, {}
    local counts = EmptyGrid(0)
    for index = 1, #KEEPS do
        if self.myKeeps[index].hits < KEEPS[index] then
            local size = KEEPS[index]
            for flat = 0, 1 do
                for x = 0, SIZE - 1 - flat * (size - 1) do
                    for y = 0, SIZE - 1 - (1 - flat) * (size - 1) do
                        local fits, hits = true, 0
                        for i = 0, size - 1 do
                            local mark = shots[x + i * flat][y + i * (1 - flat)]
                            if mark == "miss" or mark == "sunk" then fits = false break end
                            if mark == "hit" then hits = hits + 1 end
                        end
                        if fits then
                            local weight = 1 + hits * hits * 20
                            for i = 0, size - 1 do
                                local cx, cy = x + i * flat, y + i * (1 - flat)
                                if not shots[cx][cy] then counts[cx][cy] = counts[cx][cy] + weight end
                            end
                        end
                    end
                end
            end
        end
    end
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            if counts[x][y] > best then best, spots = counts[x][y], {} end
            if best > 0 and counts[x][y] == best then spots[#spots + 1] = { x, y } end
        end
    end
    local pick = spots[math.random(1, zo_max(1, #spots))]
    if pick then return pick[1], pick[2] end
    return nil
end

function G:AiAnywhere()
    local open = {}
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            if not self.aiShots[x][y] then open[#open + 1] = { x, y } end
        end
    end
    local pick = open[math.random(1, #open)]
    return pick[1], pick[2]
end

function G:AiPick()
    local level = self:Level()
    if level == "Easy" and math.random() < 0.65 then return self:AiAnywhere() end
    if level == "Hard" then
        local x, y = self:AiLikely()
        if x then return x, y end
    end
    local shots = self.aiShots
    local targets = {}
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            if shots[x][y] == "hit" then
                local neighbors = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
                for i = 1, 4 do
                    local nx, ny = x + neighbors[i][1], y + neighbors[i][2]
                    if nx >= 0 and nx < SIZE and ny >= 0 and ny < SIZE and not shots[nx][ny] then
                        local weight = 1
                        local bx, by = x - neighbors[i][1], y - neighbors[i][2]
                        if bx >= 0 and bx < SIZE and by >= 0 and by < SIZE and shots[bx][by] == "hit" then weight = 3 end
                        targets[#targets + 1] = { nx, ny, weight }
                    end
                end
            end
        end
    end
    if #targets > 0 then
        local best = 0
        for i = 1, #targets do best = zo_max(best, targets[i][3]) end
        local top = {}
        for i = 1, #targets do
            if targets[i][3] == best then top[#top + 1] = targets[i] end
        end
        local pick = top[math.random(1, #top)]
        return pick[1], pick[2]
    end
    local open = {}
    for x = 0, SIZE - 1 do
        for y = 0, SIZE - 1 do
            if not shots[x][y] and (x + y) % 2 == 0 then open[#open + 1] = { x, y } end
        end
    end
    if #open == 0 then
        for x = 0, SIZE - 1 do
            for y = 0, SIZE - 1 do
                if not shots[x][y] then open[#open + 1] = { x, y } end
            end
        end
    end
    local pick = open[math.random(1, #open)]
    return pick[1], pick[2]
end

function G:AiTurn()
    if self.phase ~= "battle" then return end
    local x, y = self:AiPick()
    local hit, sunk, all = self:TakeShot(x, y)
    self.aiShots[x][y] = hit and "hit" or "miss"
    if sunk > 0 then
        local cells = KeepCells(self.myKeeps[sunk])
        for i = 1, #cells do self.aiShots[cells[i][1]][cells[i][2]] = "sunk" end
    end
    if all then
        self:Finish("lose", "All of your keeps burned down.")
        return
    end
    self:SetTurn(true)
end
