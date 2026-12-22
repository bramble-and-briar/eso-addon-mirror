local ME = AllinOne
local Board = {}
Board.__index = Board
ME.BoardGame = Board

--------------------------------------------------
-- Config
--------------------------------------------------
local GF           = ME.GameFrame
local AREA_W       = GF.WORLD_W
local AREA_H       = GF.WORLD_H
local MARGIN       = 20
local SIDE_GAP     = 40
local MIDDLE_W     = 240
local BOARD_SPACE  = 40
local LABEL_GAP    = 40
local HOVER_ROW    = 0.9
local PANEL_LEVEL  = 3
local AI_DELAY     = 0.7
local RESTART_WAIT = 0.6
local TICK_MS      = 50

local FONT_SMALL   = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"
local FONT_MESSAGE = "$(GAMEPAD_BOLD_FONT)|38|soft-shadow-thick"
local FONT_SIDE    = "$(GAMEPAD_BOLD_FONT)|36|soft-shadow-thick"
local FONT_LINES   = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"

Board.EMPTY  = { 0.07, 0.08, 0.11 }
Board.GRID   = { 0.16, 0.19, 0.28 }
Board.LIGHT  = { 0.24, 0.28, 0.38 }
Board.CURSOR = { 1, 1, 1 }

Board.STATE_READY   = 1
Board.STATE_PLAYING = 2
Board.STATE_OVER    = 3

local ALLIANCES = GF.ALLIANCES
local PALE = 0.65

local LEVEL_CHOICES = {
    { name = "Easy", value = "Easy" },
    { name = "Normal", value = "Normal" },
    { name = "Hard", value = "Hard" },
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
Board.AllianceIcon = GF.AllianceIcon
Board.ButtonIcon = GF.ButtonIcon
Board.Solid = GF.Solid
local Solid = GF.Solid
local NewLabel = GF.NewLabel

--------------------------------------------------
-- Creating
--------------------------------------------------
function Board:New(key, def)
    local game = setmetatable(def, Board)
    game.key = key
    game.sceneName = ME.name .. "_" .. key
    game.updateName = ME.name .. "_" .. key .. "Tick"
    game.uiName = ME.name .. "_" .. key
    game.defaults = {}
    if def.levelKey then game.defaults[def.levelKey] = "Normal" end
    game.boards = def.boards or 1
    game.cols = def.cols or 1
    game.rows = def.rows or 1
    if game.sides == nil then game.sides = game.boards == 1 end
    game:FitTile()
    game.state = Board.STATE_READY
    game.cx, game.cy = 0, 0
    ME[key] = game
    ME.Versus:AddGame(game)
    ME:RegisterFeature(game)
    return game
end

function Board:SV()
    return ME.savedVariables
end

local COMPUTER = "Computer"
local WIN_HEX  = "7ED37E"
local LOSS_HEX = "E05A4F"
local TIE_HEX  = "9A9A9A"

function Board:Records()
    local sv = self:SV()
    if not sv then return {} end
    if type(sv[self.recordsKey]) ~= "table" then sv[self.recordsKey] = {} end
    return sv[self.recordsKey]
end

function Board:RecordFor(name)
    local records = self:Records()
    local key = name or COMPUTER
    local entry = records[key]
    if type(entry) ~= "table" then
        entry = { w = 0, l = 0, t = 0, last = 0 }
        records[key] = entry
    end
    return entry
end

function Board:AddRecord(outcome)
    local match = self.match
    local entry = self:RecordFor(match and match.name or nil)
    if outcome == "win" then
        entry.w = (entry.w or 0) + 1
    elseif outcome == "lose" then
        entry.l = (entry.l or 0) + 1
    else
        entry.t = (entry.t or 0) + 1
    end
    entry.last = GetTimeStamp()
    if match then entry.alliance = match.alliance end
end

function Board:ScoreText(entry, plain)
    entry = entry or {}
    local w, l, t = entry.w or 0, entry.l or 0, entry.t or 0
    if plain then
        if t > 0 then return w .. "-" .. l .. "-" .. t end
        return w .. "-" .. l
    end
    local text = "|c" .. WIN_HEX .. w .. " W|r  ·  |c" .. LOSS_HEX .. l .. " L|r"
    if t > 0 then text = text .. "  ·  |c" .. TIE_HEX .. t .. " T|r" end
    return text
end

function Board:RecordLines()
    local records = self:Records()
    local lines = { "Computer:  " .. self:ScoreText(records[COMPUTER]) }
    local players = {}
    for name, entry in pairs(records) do
        if name ~= COMPUTER and type(entry) == "table" then
            players[#players + 1] = { name = name, entry = entry }
        end
    end
    table.sort(players, function(a, b) return (a.entry.last or 0) > (b.entry.last or 0) end)
    for i = 1, #players do
        local player = players[i]
        local name = player.name
        local color = GetAllianceColor and player.entry.alliance and GetAllianceColor(player.entry.alliance)
        if color and color.Colorize then name = color:Colorize(name) end
        lines[#lines + 1] = name .. ":  " .. self:ScoreText(player.entry)
    end
    return lines, #players
end

function Board:RecordTip()
    local lines, count = self:RecordLines()
    local text = ME:Accent("Record") .. "\n" .. table.concat(lines, "\n")
    if count > 1 then text = text .. "\n\nPlayers you've played most recently are listed first." end
    return text
end

--------------------------------------------------
-- Screen
--------------------------------------------------
function Board:FitTile()
    if self.boards == 0 then
        self.tile = 1
        return
    end
    local rows = self.rows + (self.hoverRow and HOVER_ROW or 0)
    local availH = AREA_H - MARGIN * 2 - (self.boardLabels and LABEL_GAP or 0)
    local availW
    if self.boards == 1 then
        availW = AREA_W - MARGIN * 2 - (self.sides and 2 * (SIDE_GAP + 300) or 0)
    else
        availW = (AREA_W - MARGIN * 2 - MIDDLE_W - BOARD_SPACE * 2) / 2
    end
    self.tile = zo_floor(zo_min(availW / self.cols, availH / rows))
    self.topSpace = self.hoverRow and zo_floor(self.tile * HOVER_ROW) or 0
end

function Board:BoardOrigin(index)
    local width = self.cols * self.tile
    local height = self.rows * self.tile
    local top = (AREA_H - height) / 2 + (self.boardLabels and LABEL_GAP / 2 or 0) + (self.topSpace or 0) / 2
    if self.boards == 1 then
        return (AREA_W - width) / 2, top
    end
    local gap = MIDDLE_W + BOARD_SPACE * 2
    local total = width * 2 + gap
    local left = (AREA_W - total) / 2
    return left + (index - 1) * (width + gap), top
end

function Board:CreateCell(b, x, y, left, top)
    local name = self.uiName .. "Cell" .. b .. "_" .. x .. "_" .. y
    local tile = self.tile
    local back = Solid(name, self.area, 4)
    back:SetDimensions(tile - 2, tile - 2)
    back:SetAnchor(TOPLEFT, self.area, TOPLEFT, left + x * tile + 1, top + y * tile + 1)
    back:SetCenterColor(Board.GRID[1], Board.GRID[2], Board.GRID[3], 1)
    local fill = Solid(name .. "Fill", back, 5)
    fill:SetAnchor(TOPLEFT, back, TOPLEFT, 3, 3)
    fill:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -3, -3)
    return { back = back, fill = fill, name = name }
end

function Board:CellIcon(cell)
    if not cell.icon then
        local size = zo_floor(self.tile * (self.iconScale or 0.72))
        cell.icon = GF.Picture(cell.name .. "Icon", cell.back, 6)
        cell.icon:SetDimensions(size, size)
        cell.icon:SetAnchor(CENTER, cell.back, CENTER, 0, 0)
    end
    return cell.icon
end

function Board:CellMark(cell)
    if not cell.mark then
        local size = zo_floor(self.tile * 0.34)
        cell.mark = GF.Picture(cell.name .. "Mark", cell.back, 7)
        cell.mark:SetDimensions(size, size)
        cell.mark:SetAnchor(TOPRIGHT, cell.back, TOPRIGHT, -4, 4)
    end
    return cell.mark
end

function Board:CellDot(cell)
    if not cell.dot then
        local size = zo_floor(self.tile * 0.2)
        cell.dot = Solid(cell.name .. "Dot", cell.back, 7)
        cell.dot:SetDimensions(size, size)
        cell.dot:SetAnchor(CENTER, cell.back, CENTER, 0, 0)
    end
    return cell.dot
end

local function NewOutline(name, parent, level)
    local lines = {}
    for i = 1, 4 do
        lines[i] = Solid(name .. i, parent, level)
        lines[i]:SetHidden(true)
    end
    return lines
end

function Board:CreateScreen()
    if self.panel then return end
    local frame = GF:Create(self.uiName, self.frameOptions)
    self.frame = frame
    self.panel = frame.panel
    local area = frame.area
    self.area = area

    self.cells = {}
    self.boardLabelControls = {}
    for b = 1, self.boards do
        local left, top = self:BoardOrigin(b)
        local border = Solid(self.uiName .. "Border" .. b, area, 3)
        border:SetCenterColor(Board.GRID[1], Board.GRID[2], Board.GRID[3], 1)
        border:SetAnchor(TOPLEFT, area, TOPLEFT, left - 4, top - 4)
        border:SetAnchor(BOTTOMRIGHT, area, TOPLEFT, left + self.cols * self.tile + 4, top + self.rows * self.tile + 4)
        self.cells[b] = {}
        for x = 0, self.cols - 1 do
            self.cells[b][x] = {}
            for y = 0, self.rows - 1 do
                self.cells[b][x][y] = self:CreateCell(b, x, y, left, top)
            end
        end
        if self.boardLabels then
            local label = NewLabel(self.uiName .. "BoardLabel" .. b, area, FONT_SMALL)
            label:SetAnchor(BOTTOM, area, TOPLEFT, left + self.cols * self.tile / 2, top - 12)
            label:SetText(self.boardLabels[b] or "")
            self.boardLabelControls[b] = label
        end
    end

    if self.boards > 0 then
        self.lastLines = NewOutline(self.uiName .. "Last", area, 8)
        self.cursorLines = NewOutline(self.uiName .. "Cursor", area, 9)
        for i = 1, 4 do self.cursorLines[i]:SetCenterColor(Board.CURSOR[1], Board.CURSOR[2], Board.CURSOR[3], 1) end
    end

    self.hover = WINDOW_MANAGER:CreateControl(self.uiName .. "Hover", area, CT_TEXTURE)
    self.hover:SetDrawLevel(9)
    self.hover:SetHidden(true)

    self.statusLabel = frame.center
    self.titleLabel = frame.title
    self.winsLabel = frame.right
    self.versusLabel = frame.rightSub
    self.hintLabel = frame.corner

    self:CreatePanels()

    self.messageLabel = NewLabel(self.uiName .. "Message", area, FONT_MESSAGE, 601)
    self.messageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.messageLabel:SetDimensionConstraints(0, 0, AREA_W - 160, 0)
    self.messageLabel:SetAnchor(CENTER, area, CENTER, 0, 0)

    local shade = Solid(self.uiName .. "Shade", area, 600)
    shade:SetCenterColor(0, 0, 0, 0.85)
    shade:SetAnchor(TOPLEFT, self.messageLabel, TOPLEFT, -30, -16)
    shade:SetAnchor(BOTTOMRIGHT, self.messageLabel, BOTTOMRIGHT, 30, 16)
    self.shade = shade
    if self.frameOptions and self.frameOptions.noSky then
        shade:SetDrawLayer(DL_OVERLAY)
        self.messageLabel:SetDrawLayer(DL_OVERLAY)
    end

    if self.OnCreate then self:OnCreate() end
end

--------------------------------------------------
-- Panels
--------------------------------------------------
local function PanelBox(name, parent, left, top, width, height)
    local box = ME:CreateRoundBox(name, parent, PANEL_LEVEL)
    box:SetCorner(16)
    box:SetFillColor(0.02, 0.02, 0.03, 0.78)
    box.control:SetAnchor(TOPLEFT, parent, TOPLEFT, left, top)
    box.control:SetDimensions(width, height)
    return box
end

local function TurnRGB()
    if ME.AccentRGB then
        local r, g, b = ME:AccentRGB()
        if r then return r, g, b end
    end
    return 0.88, 0.44, 0.88
end

function Board:CreatePanels()
    self.sidePanels = {}
    local area = self.area
    if self.boards == 1 and self.sides then
        local boardLeft = self:BoardOrigin(1)
        local width = boardLeft - SIDE_GAP - MARGIN
        local height = AREA_H - MARGIN * 2
        for side = 1, 2 do
            local left = side == 1 and MARGIN or (AREA_W - MARGIN - width)
            local name = self.uiName .. "Side" .. side
            local panel = { box = PanelBox(name, area, left, MARGIN, width, height) }
            local control = panel.box.control
            panel.badge = WINDOW_MANAGER:CreateControl(name .. "Badge", control, CT_TEXTURE)
            panel.badge:SetDimensions(150, 150)
            panel.badge:SetAnchor(CENTER, control, CENTER, 0, -110)
            panel.badge:SetDrawLevel(PANEL_LEVEL + 3)
            panel.name = NewLabel(name .. "Name", control, FONT_SIDE, PANEL_LEVEL + 4)
            panel.name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            panel.name:SetDimensions(width - 30, 50)
            panel.name:SetAnchor(TOP, panel.badge, BOTTOM, 0, 26)
            panel.lines = NewLabel(name .. "Lines", control, FONT_LINES, PANEL_LEVEL + 4)
            panel.lines:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            panel.lines:SetDimensions(width - 30, 260)
            panel.lines:SetAnchor(TOP, panel.name, BOTTOM, 0, 22)
            panel.lines:SetColor(0.82, 0.84, 0.9, 1)
            self.sidePanels[side] = panel
        end
    elseif self.boards == 2 then
        local left, top = self:BoardOrigin(1)
        local boardW = self.cols * self.tile
        local name = self.uiName .. "Middle"
        local panel = { box = PanelBox(name, area, left + boardW + BOARD_SPACE, top, MIDDLE_W, self.rows * self.tile) }
        panel.top = NewLabel(name .. "Top", panel.box.control, FONT_LINES, PANEL_LEVEL + 4)
        panel.top:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        panel.top:SetAnchor(TOP, panel.box.control, TOP, 0, 30)
        panel.bottom = NewLabel(name .. "Bottom", panel.box.control, FONT_LINES, PANEL_LEVEL + 4)
        panel.bottom:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        panel.bottom:SetAnchor(BOTTOM, panel.box.control, BOTTOM, 0, -30)
        self.middlePanel = panel
    end
end

function Board:SideName(side)
    if side == 1 then
        local classId = GetUnitClassId("player")
        return self:ClassMarkup(classId) .. "You"
    end
    if self.match then
        return self:ClassMarkup(self.match.classId) .. Board.OpponentName(self)
    end
    if self.levelKey then return "Computer (" .. self:Level() .. ")" end
    return "Computer"
end

function Board:Level()
    local sv = self:SV()
    local level = sv and sv[self.levelKey]
    if level == "Easy" or level == "Hard" then return level end
    return "Normal"
end

function Board:ClassMarkup(classId)
    if not (classId and classId ~= 0 and ZO_GetGamepadClassIcon and ME.ClassHex) then return "" end
    local icon = ZO_GetGamepadClassIcon(classId)
    if not icon or icon == "" then return "" end
    return "|c" .. ME:ClassHex(classId) .. zo_iconFormatInheritColor(icon, 40, 40) .. "|r "
end

function Board:RefreshPanels()
    if not self.sidePanels then return end
    local playing = self.state == Board.STATE_PLAYING
    local r, g, b = TurnRGB()
    for side = 1, #self.sidePanels do
        local panel = self.sidePanels[side]
        local icon = side == 1 and self.myIcon or self.theirIcon
        local color = side == 1 and self.myColor or self.theirColor
        panel.badge:SetTexture(icon or "")
        if color then panel.badge:SetColor(color[1], color[2], color[3], 1) end
        panel.name:SetText(self:SideName(side))
        local lines = self.SideLines and self:SideLines(side) or nil
        panel.lines:SetText(lines and table.concat(lines, "\n") or "")
        local turn = playing and ((side == 1) == (self.myTurn == true))
        if turn then
            panel.box:SetEdgeColor(r, g, b, 1)
        else
            panel.box:SetEdgeColor(0.75, 0.75, 0.75, 0.35)
        end
    end
    if self.middlePanel then
        local top, bottom
        if self.MiddleLines then top, bottom = self:MiddleLines() end
        self.middlePanel.top:SetText(top and table.concat(top, "\n") or "")
        self.middlePanel.bottom:SetText(bottom and table.concat(bottom, "\n") or "")
    end
end

--------------------------------------------------
-- Cells
--------------------------------------------------
function Board:Cell(b, x, y)
    local list = self.cells[b]
    return list and list[x] and list[x][y]
end

function Board:Paint(b, x, y, fill, icon, iconColor, mark, dot)
    local cell = self:Cell(b, x, y)
    if not cell then return end
    fill = fill or Board.EMPTY
    cell.fill:SetCenterColor(fill[1], fill[2], fill[3], 1)
    if icon then
        local control = self:CellIcon(cell)
        local c = iconColor or Board.CURSOR
        control:SetTexture(icon)
        control:SetColor(c[1], c[2], c[3], c[4] or 1)
        control:SetHidden(false)
    elseif cell.icon then
        cell.icon:SetHidden(true)
    end
    if mark then
        local control = self:CellMark(cell)
        control:SetTexture(mark)
        control:SetHidden(false)
    elseif cell.mark then
        cell.mark:SetHidden(true)
    end
    if dot then
        local control = self:CellDot(cell)
        control:SetCenterColor(dot[1], dot[2], dot[3], 1)
        control:SetHidden(false)
    elseif cell.dot then
        cell.dot:SetHidden(true)
    end
end

function Board:Highlight(b, x, y, color)
    local cell = self:Cell(b, x, y)
    if not cell then return end
    color = color or Board.GRID
    cell.back:SetCenterColor(color[1], color[2], color[3], 1)
end

local function Outline(lines, cell, t)
    for i = 1, 4 do lines[i]:SetHidden(cell == nil) end
    if not cell then return end
    local back = cell.back
    lines[1]:ClearAnchors()
    lines[1]:SetAnchor(TOPLEFT, back, TOPLEFT, -t, -t)
    lines[1]:SetAnchor(BOTTOMRIGHT, back, TOPRIGHT, t, 0)
    lines[2]:ClearAnchors()
    lines[2]:SetAnchor(TOPLEFT, back, BOTTOMLEFT, -t, 0)
    lines[2]:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, t, t)
    lines[3]:ClearAnchors()
    lines[3]:SetAnchor(TOPLEFT, back, TOPLEFT, -t, 0)
    lines[3]:SetAnchor(BOTTOMRIGHT, back, BOTTOMLEFT, 0, 0)
    lines[4]:ClearAnchors()
    lines[4]:SetAnchor(TOPLEFT, back, TOPRIGHT, 0, 0)
    lines[4]:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, t, 0)
end

function Board:ShowCursor(b, x, y)
    Outline(self.cursorLines, b and self:Cell(b, x, y) or nil, 3)
end

function Board:SetLast(b, x, y, mine)
    self.last = { b, x, y, mine }
end

function Board:ShowLast()
    local last = self.last
    local cell = last and self.state ~= Board.STATE_READY and self:Cell(last[1], last[2], last[3]) or nil
    if cell then
        local color = (last[4] or self.theirAlliance == self.myAlliance) and self.myColor or self.theirColor
        for i = 1, 4 do
            self.lastLines[i]:SetCenterColor(zo_min(1, color[1] * 1.25), zo_min(1, color[2] * 1.25), zo_min(1, color[3] * 1.25), 1)
        end
    end
    Outline(self.lastLines, cell, 5)
end

function Board:ShowHover(b, x, texture, color)
    if not texture then
        self.hover:SetHidden(true)
        return
    end
    local left, top = self:BoardOrigin(b)
    local size = zo_floor(self.tile * 0.8)
    self.hover:SetTexture(texture)
    self.hover:SetColor(color[1], color[2], color[3], 1)
    self.hover:SetDimensions(size, size)
    self.hover:ClearAnchors()
    self.hover:SetAnchor(BOTTOM, self.area, TOPLEFT, left + (x + 0.5) * self.tile, top - 10)
    self.hover:SetHidden(false)
end

--------------------------------------------------
-- Players
--------------------------------------------------
function Board:SetupSides()
    local own = GetUnitAlliance("player")
    self.myAlliance = own
    local other
    if self.match then
        other = self.match.alliance
    else
        local choices = {}
        for i = 1, #ALLIANCES do
            if ALLIANCES[i] ~= own then choices[#choices + 1] = ALLIANCES[i] end
        end
        other = choices[math.random(1, #choices)] or ALLIANCES[1]
    end
    self.theirAlliance = other
    local r, g, b = ME:AllianceColor(own)
    self.myColor = { r, g, b }
    r, g, b = ME:AllianceColor(other)
    if other == own then
        r, g, b = zo_lerp(r, 1, PALE), zo_lerp(g, 1, PALE), zo_lerp(b, 1, PALE)
    end
    self.theirColor = { r, g, b }
    self.myIcon = Board.AllianceIcon(own)
    self.theirIcon = Board.AllianceIcon(other)
end

function Board:OpponentName()
    if self.match then
        local color = GetAllianceColor and GetAllianceColor(self.match.alliance)
        if color and color.Colorize then return color:Colorize(self.match.name) end
        return self.match.name
    end
    return "the computer"
end

--------------------------------------------------
-- Text
--------------------------------------------------
function Board:RefreshText()
    self.titleLabel:SetText(ME:Accent(self.title))
    local entry = self:Records()[self.match and self.match.name or COMPUTER]
    self.winsLabel:SetText("Record: " .. self:ScoreText(entry, true))
    self.versusLabel:SetText("vs " .. self:OpponentName())
    self:RefreshPanels()

    local status = ""
    if self.state == Board.STATE_PLAYING then
        status = self:StatusText()
    elseif self.state == Board.STATE_OVER then
        status = self.result or ""
    end
    self.statusLabel:SetText(status)
    self.hintLabel:SetText(self.state == Board.STATE_PLAYING and (self.Hint and self:Hint() or "") or "")

    local message = ""
    if self.state == Board.STATE_READY then
        message = self:Instructions()
    elseif self.state == Board.STATE_OVER then
        message = self.overText or ""
    elseif self.notice then
        message = self.notice
    end
    self.messageLabel:SetText(message)
    self.shade:SetHidden(message == "")
    GF:PlaceRight(self.frame)
    if self.keybinds then KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds) end
end

function Board:StatusText()
    if self.myTurn then return ME:Accent("Your turn") end
    if self.match then return "Waiting for " .. self:OpponentName() end
    return "Computer's turn"
end

function Board:Notice(text)
    self.notice = text
    self:RefreshText()
end

--------------------------------------------------
-- Turns
--------------------------------------------------
function Board:SetTurn(mine)
    self.myTurn = mine
    if not mine and not self.match and self.state == Board.STATE_PLAYING then
        self.aiAt = self.time + AI_DELAY
    else
        self.aiAt = nil
    end
    self:Redraw()
    self:RefreshText()
end

function Board:SendMove(a, b, c, d)
    if self.match then ME.Versus:SendMove(a, b, c, d) end
end

function Board:Finish(outcome, text)
    self.state = Board.STATE_OVER
    self.overAt = GetFrameTimeMilliseconds() / 1000
    self.aiAt = nil
    if outcome == "win" then
        self.result = ME:Accent("You won!")
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    elseif outcome == "lose" then
        self.result = "You lost"
        PlaySound(SOUNDS.NEGATIVE_CLICK)
    else
        self.result = "It's a tie"
    end
    self:AddRecord(outcome)
    local lines = { self.result }
    if text then lines[#lines + 1] = text end
    lines[#lines + 1] = "Your record vs " .. self:OpponentName() .. ": " .. self:ScoreText(self:RecordFor(self.match and self.match.name or nil))
    self.overText = table.concat(lines, "\n")
    if self.match then ME.Versus:EndMatch() end
    self.wasMatch = self.match ~= nil
    self:Redraw()
    self:RefreshText()
end

function Board:OnOpponentLeft(text)
    if self.state ~= Board.STATE_PLAYING then return end
    self.state = Board.STATE_OVER
    self.overAt = GetFrameTimeMilliseconds() / 1000
    self.result = "Game ended"
    self.overText = text
    self.wasMatch = true
    self.match = nil
    self:Redraw()
    self:RefreshText()
end

--------------------------------------------------
-- Starting
--------------------------------------------------
function Board:Begin(first)
    self.state = Board.STATE_PLAYING
    self.notice = nil
    self.result = nil
    self.overText = nil
    self.time = 0
    self.last = nil
    self.thinking = nil
    self:SetupSides()
    self:Reset()
    self:SetTurn(first)
end

function Board:StartMatch(match)
    self.match = match
    self.wasMatch = true
    self.startMatch = true
    if self.scene and SCENE_MANAGER:IsShowing(self.sceneName) then
        self:Begin(match.first)
        if self.OnMatchStart then self:OnMatchStart() end
        return
    end
    self:Open()
end

function Board:PlaySolo()
    if ME.Versus:Busy() then
        ME:Chat(ME:ChatPrefix("Games") .. "Finish or cancel your group game first.")
        return
    end
    self.match = nil
    self.wasMatch = false
    self.startMatch = false
    self:Open()
end

function Board:PlayGroup()
    ME.Versus:Pick(self)
end

function Board:Primary()
    if self.state == Board.STATE_READY then
        self.iStart = true
        self:Begin(true)
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        return
    end
    if self.state == Board.STATE_OVER then
        if (GetFrameTimeMilliseconds() / 1000) - (self.overAt or 0) < RESTART_WAIT then return end
        if self.wasMatch then
            if ME.Versus:Rematch() then self:Notice("Rematch invite sent...") end
            return
        end
        self.iStart = not self.iStart
        self:Begin(self.iStart)
        return
    end
    if self.myTurn and self.Act then self:Act() end
end

function Board:PrimaryName()
    if self.state == Board.STATE_READY then return "Start" end
    if self.state == Board.STATE_OVER then return self.wasMatch and "Rematch" or "Play Again" end
    return self.ActName and self:ActName() or "Select"
end

--------------------------------------------------
-- Loop
--------------------------------------------------
function Board:Think(moves, score, done)
    self.thinking = { moves = moves, score = score, done = done, index = 0 }
end

function Board:ThinkStep()
    local job = self.thinking
    job.index = job.index + 1
    local move = job.moves[job.index]
    if move then
        local value = job.score(move)
        if not job.value or value > job.value then job.best, job.value = move, value end
    end
    if job.index >= #job.moves then
        self.thinking = nil
        if job.best then job.done(job.best) end
    end
end

function Board:Tick()
    local now = GetFrameTimeMilliseconds() / 1000
    local step = self.lastTick and zo_min(now - self.lastTick, 0.2) or 0
    self.lastTick = now
    self.time = (self.time or 0) + step
    if self.state ~= Board.STATE_PLAYING then return end
    if self.thinking then
        self:ThinkStep()
        return
    end
    if self.aiAt and self.time >= self.aiAt then
        self.aiAt = nil
        if self.AiTurn then self:AiTurn() end
    end
    if self.OnTick then self:OnTick(step) end
end

--------------------------------------------------
-- Input
--------------------------------------------------
function Board:MoveCursor(dx, dy)
    if self.state ~= Board.STATE_PLAYING then return end
    if self.CursorMoved then
        self:CursorMoved(dx, dy)
        return
    end
    self.cx = zo_max(0, zo_min(self.cols - 1, self.cx + dx))
    self.cy = zo_max(0, zo_min(self.rows - 1, self.cy + dy))
    self:Redraw()
end

function Board:BuildInput()
    if self.inputVertical then return end
    local game = self
    self.inputVertical = {
        MoveNext     = function() game:MoveCursor(0, 1) end,
        MovePrevious = function() game:MoveCursor(0, -1) end,
    }
    self.inputHorizontal = {
        MoveNext     = function() game:MoveCursor(1, 0) end,
        MovePrevious = function() game:MoveCursor(-1, 0) end,
    }
end

function Board:ActivateInput()
    if self.inputActive or not (ZO_GamepadFocus and ZO_GamepadFocus.UpdateDirectionalInput) then return end
    self:BuildInput()
    local v, h = self.inputVertical, self.inputHorizontal
    v.UpdateDirectionalInput = ZO_GamepadFocus.UpdateDirectionalInput
    h.UpdateDirectionalInput = ZO_GamepadFocus.UpdateDirectionalInput
    v.movementController = v.movementController or ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
    h.movementController = h.movementController or ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
    DIRECTIONAL_INPUT:Activate(v, self.panel)
    DIRECTIONAL_INPUT:Activate(h, self.panel)
    self.inputActive = true
end

function Board:DeactivateInput()
    if not self.inputActive then return end
    DIRECTIONAL_INPUT:Deactivate(self.inputVertical)
    DIRECTIONAL_INPUT:Deactivate(self.inputHorizontal)
    self.inputActive = false
end

--------------------------------------------------
-- Scene
--------------------------------------------------
function Board:BuildKeybinds()
    if self.keybinds then return end
    local game = self
    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        {
            name     = function() return game:PrimaryName() end,
            keybind  = "UI_SHORTCUT_PRIMARY",
            visible  = function()
                if game.state == Board.STATE_PLAYING then return game.myTurn == true end
                return true
            end,
            callback = function() game:Primary() end,
        },
        {
            name     = function() return game.SecondaryName and game:SecondaryName() or "" end,
            keybind  = "UI_SHORTCUT_SECONDARY",
            visible  = function() return game.SecondaryVisible ~= nil and game:SecondaryVisible() end,
            callback = function() if game.Secondary then game:Secondary() end end,
        },
        {
            name     = function() return game.TertiaryName and game:TertiaryName() or "" end,
            keybind  = "UI_SHORTCUT_TERTIARY",
            visible  = function() return game.TertiaryVisible ~= nil and game:TertiaryVisible() end,
            callback = function() if game.Tertiary then game:Tertiary() end end,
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
end

function Board:Scene()
    if self.scene then return self.scene end
    self:CreateScreen()
    self:BuildKeybinds()
    local scene = ZO_Scene:New(self.sceneName, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(self.frame.fragment)
    local game = self
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            game:OnShowing()
        elseif newState == SCENE_HIDDEN then
            game:OnHidden()
        end
    end)
    self.scene = scene
    return scene
end

function Board:OnShowing()
    GF:Use(self.frame)
    self.lastTick = nil
    self.time = 0
    self.aiAt = nil
    self.notice = nil
    self.last = nil
    if self.startMatch and self.match then
        self.startMatch = false
        self:Begin(self.match.first)
        if self.OnMatchStart then self:OnMatchStart() end
    else
        self.state = Board.STATE_READY
        self:SetupSides()
        self:Reset()
        self:Redraw()
        self:RefreshText()
    end
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
    self:ActivateInput()
    local game = self
    EVENT_MANAGER:RegisterForUpdate(self.updateName, self.tickMs or TICK_MS, function() game:Tick() end)
end

function Board:OnHidden()
    EVENT_MANAGER:UnregisterForUpdate(self.updateName)
    self:DeactivateInput()
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
    if self.match then
        ME.Versus:Leave()
        self.match = nil
    end
    self.state = Board.STATE_READY
    self.aiAt = nil
    self.thinking = nil
    self.moving = false
end

function Board:Open()
    if self.moving then return end
    self.moving = true
    self:Scene()
    SCENE_MANAGER:Push(self.sceneName)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function Board:SubmenuOption()
    local game = self
    local option = {
        type    = "submenu",
        name    = self.title,
        tooltip = function()
            return game:Description() .. "\n"
                .. ME:Bullets(game:RuleLines())
                .. "\n\nPlay on your own against the computer" .. (game.live and "" or ", where you take turns going first") .. ", or with someone in your group who also has All In One. "
                .. "To play with someone, you both need Group Sharing turned on in Group."
                .. "\n\n" .. game:RecordTip()
                .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
        end,
        options = {
            {
                type       = "button",
                name       = "Play Solo",
                buttonText = "Play Solo",
                tooltip    = function()
                    return "Play " .. game.title .. " against the computer.\n" .. ME:Bullets(game:ControlLines())
                end,
                func       = function() game:PlaySolo() end,
            },
            {
                type       = "button",
                name       = "Play With Group Member",
                buttonText = "Invite",
                tooltip    = function()
                    return "Pick someone in your group to play " .. game.title .. " with. They get a pop-up to accept or decline.\n"
                        .. ME:Bullets({
                            "Only people in your group who have All In One with Group Sharing on are listed",
                            "The invite goes away after 30 seconds if they don't answer",
                            "If either of you quits or leaves the group, the game ends",
                        })
                        .. "\n\n" .. ME:TipWarn("You both need Group Sharing turned on in Group.")
                end,
                func       = function() game:PlayGroup() end,
            },
        },
    }
    if self.levelKey then
        table.insert(option.options, 2, {
            type    = "selector",
            name    = "Computer Difficulty",
            choices = LEVEL_CHOICES,
            default = "Normal",
            tooltip = function()
                return "How well the computer plays when you play " .. game.title .. " solo.\n" .. ME:Bullets(game:LevelLines())
                    .. "\n\n" .. ME:DefaultTip("Normal")
            end,
            getFunc = function() return game:Level() end,
            setFunc = function(value) game:SV()[game.levelKey] = value end,
        })
    end
    return option
end

function Board:ResetSkipKeys()
    return { self.recordsKey }
end

function Board:Init()
    local sv = self:SV()
    if not sv or not self.oldKeys then return end
    for i = 1, #self.oldKeys do sv[self.oldKeys[i]] = nil end
end
