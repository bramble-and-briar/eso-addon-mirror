local ME = AllinOne
local GF = ME.GameFrame
local Board = ME.BoardGame

--------------------------------------------------
-- Config
--------------------------------------------------
local G = Board:New("AllianceBridge", {
    title        = "Alliance Bridge",
    gameId       = 6,
    boards       = 0,
    recordsKey   = "bridgeRecords",
    levelKey     = "bridgeLevel",
    frameOptions = { noSky = true },
    live         = true,
    tickMs       = 0,
})

local AREA_W      = GF.WORLD_W
local AREA_H      = GF.WORLD_H
local ROWS        = 12
local GOAL        = ROWS + 1
local RNG_MOD     = 2147483647

local COUNTDOWN   = 3
local CRACK_TIME  = 4
local CRACK_WARN  = 1.8
local HOP_TIME    = 0.28
local HOP_FAST    = 0.15
local HOP_HEIGHT  = 0.55
local FALL_TIME   = 1.1
local FALL_SPEED  = 9
local WAIT_LIMIT  = 6
local STICK_PRESS   = 0.6
local STICK_RELEASE = 0.3

local HORIZON     = 150
local CAM_H       = 2.5
local CAM_BACK    = 4.2
local CAM_FOLLOW  = 7
local FOCAL       = 560
local NEAR        = CAM_H * FOCAL / (AREA_H - HORIZON)
local ROW_STEP    = 1.5
local ROW_GAP     = 0.15
local PANE_X      = 0.2
local PANE_W      = 1.35
local PANE_EDGE   = 0.05
local LEDGE_HALF  = 1.75
local BADGE_SIZE  = 0.62
local BADGE_SHIFT = 0.28
local SHARDS      = 6
local SHARD_TIME  = 0.7

local PANEL_W     = 360
local PANEL_H     = 230

local GLASS       = { 0.13, 0.2, 0.27 }
local GLASS_EDGE  = { 0.66, 0.86, 0.95 }
local SAFE        = { 0.12, 0.3, 0.19 }
local SAFE_EDGE   = { 0.44, 0.83, 0.54 }
local HOLE        = { 0.015, 0.012, 0.03 }
local HOLE_EDGE   = { 0.42, 0.2, 0.24 }
local DANGER      = { 0.45, 0.14, 0.12 }
local STONE       = { 0.17, 0.16, 0.25 }
local RAIL        = { 0.42, 0.39, 0.5 }

local MOVE_STATE  = 1
local MOVE_DONE   = 2

local FONT_NAME   = "$(GAMEPAD_BOLD_FONT)|30|soft-shadow-thick"
local FONT_LINES  = "$(GAMEPAD_MEDIUM_FONT)|30|soft-shadow-thick"

local SKY_TEXTURE   = "EsoUI/Art/Champion/champion_sky.dds"
local CLOUD_TEXTURE = "EsoUI/Art/Champion/champion_sky_cloud1.dds"

local THINK = {
    Easy   = { known = { 0.7, 1.1 }, guess = { 2, 3.2 } },
    Normal = { known = { 0.45, 0.75 }, guess = { 1.2, 2.4 } },
    Hard   = { known = { 0.32, 0.42 }, guess = { 0.6, 1.2 } },
}

--------------------------------------------------
-- Bridge
--------------------------------------------------
local function Spot(row, side)
    if row <= 0 then return 0, -0.9 end
    if row >= GOAL then return 0, ROWS * ROW_STEP + 1.3 end
    return side * (PANE_X + PANE_W / 2), (row - 1) * ROW_STEP + ROW_GAP + (ROW_STEP - ROW_GAP) / 2
end

local function NewRunner()
    local x, z = Spot(0)
    return { row = 0, side = 0, x = x, z = z, y = 0, falls = 0, since = 0, clock = 0, path = {} }
end

function G:Reset()
    local value = self.match and self.match.seed or math.random(1, RNG_MOD - 2)
    value = value % (RNG_MOD - 1) + 1
    self.safe = {}
    for row = 1, ROWS do
        value = value * 16807 % RNG_MOD
        self.safe[row] = value * 2 > RNG_MOD and 1 or -1
    end
    self.known = {}
    self.broken = {}
    self.me = NewRunner()
    self.them = NewRunner()
    self.clock = -COUNTDOWN
    self.startMs = GetFrameTimeMilliseconds()
    self.paused = false
    self.blocked = false
    self.unsent = false
    self.camera = self.me.z
    self.repaint = true
    self.shownCount = nil
end

function G:Begin()
    Board.Begin(self, false)
    self.them.nextAt = self:ThinkTime(true)
end

function G:SetTurn()
    self.myTurn = false
    self.aiAt = nil
    self:Redraw()
    self:RefreshText()
end

--------------------------------------------------
-- Moving
--------------------------------------------------
function G:Hop(runner, row, side, fast)
    local x, z = Spot(row, side)
    runner.hop = { fromX = runner.x, fromZ = runner.z, toX = x, toZ = z, part = 0, time = fast and HOP_FAST or HOP_TIME }
    runner.row, runner.side = row, side
    runner.warned = false
    if runner == self.me then PlaySound(SOUNDS.GAMEPAD_MENU_UP) end
end

function G:Fall(runner)
    runner.falling = 0
    runner.fellRow = runner.row
    runner.row, runner.side = 0, 0
    if runner == self.me or not self.match then runner.falls = runner.falls + 1 end
    if runner == self.me then
        self.queued = nil
        self.unsent = true
        PlaySound(SOUNDS.NEGATIVE_CLICK)
    end
    self:RefreshPanels()
end

function G:BreakGlass(row)
    if self.broken[row] then return end
    self.broken[row] = true
    self.known[row] = true
    self.repaint = true
    local x, z = Spot(row, -self.safe[row])
    self.shatter = { x = x, z = z, time = 0 }
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
end

function G:Land(runner)
    runner.since = self.clock
    local row = runner.row
    if row >= GOAL then
        if runner == self.me then
            runner.done = self.clock
            runner.doneAt = self.clock
            self:SendMove(MOVE_DONE, 0, 0, zo_floor(runner.done * 1000))
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        elseif not self.match then
            runner.done = self.clock
        end
        self:RefreshText()
        return
    end
    if runner.side ~= self.safe[row] then
        self:BreakGlass(row)
        self:Fall(runner)
        return
    end
    if not self.known[row] then
        self.known[row] = true
        self.repaint = true
    end
    if runner == self.me then self.unsent = true end
    if row == ROWS and (runner == self.me or not self.match) then
        self:Hop(runner, GOAL, 0)
    elseif runner == self.them and not self.match then
        runner.nextAt = self.clock + self:ThinkTime(self.known[row + 1])
    elseif runner == self.me and self.queued then
        local side = self.queued
        self.queued = nil
        self:Pick(side)
    end
    self:RefreshPanels()
end

function G:Pick(side)
    local me = self.me
    if self.state ~= Board.STATE_PLAYING or self.paused or self.clock < 0 or me.falling or me.done or me.row >= GOAL then return end
    if me.hop then
        self.queued = side
        return
    end
    local row = me.row + 1
    if self.broken[row] and side ~= self.safe[row] then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    self:Hop(me, row, side)
end

function G:StepRunner(runner, step)
    if runner.falling then
        runner.falling = runner.falling + step
        runner.y = -FALL_SPEED * runner.falling * runner.falling
        if runner.falling >= FALL_TIME then
            runner.falling = nil
            runner.x, runner.z = Spot(0)
            runner.y = 0
            runner.since = self.clock
            runner.warned = false
            runner.nextAt = self.clock + self:ThinkTime(self.known[1])
        end
        return
    end
    local hop = runner.hop
    if hop then
        hop.part = hop.part + step / hop.time
        if hop.part >= 1 then
            runner.x, runner.z, runner.y = hop.toX, hop.toZ, 0
            runner.hop = nil
            self:Land(runner)
        else
            runner.x = hop.fromX + (hop.toX - hop.fromX) * hop.part
            runner.z = hop.fromZ + (hop.toZ - hop.fromZ) * hop.part
            runner.y = HOP_HEIGHT * 4 * hop.part * (1 - hop.part)
        end
    end
end

function G:CheckCrack(runner)
    if runner.hop or runner.falling or runner.done or runner.row >= GOAL then return end
    local left = CRACK_TIME - (self.clock - runner.since)
    if left <= CRACK_WARN and not runner.warned then
        runner.warned = true
        self:RefreshPanels()
    end
    if left > 0 then return end
    if runner.row > 0 then
        self:Fall(runner)
    else
        self:Hop(runner, 1, self.known[1] and self.safe[1] or (math.random() < 0.5 and -1 or 1))
    end
end

--------------------------------------------------
-- Computer
--------------------------------------------------
function G:ThinkTime(known)
    local think = THINK[self:Level()] or THINK.Normal
    local range = known and think.known or think.guess
    return range[1] + math.random() * (range[2] - range[1])
end

function G:StepComputer()
    local them = self.them
    if them.hop or them.falling or them.done or self.clock < (them.nextAt or 0) then return end
    local row = them.row + 1
    if row > ROWS then return end
    if self:Level() == "Hard" and not self.known[row] and self.me.row >= them.row - 1 and not self.me.falling
        and self.clock - them.since < CRACK_TIME - 0.5 then
        return
    end
    self:Hop(them, row, self.known[row] and self.safe[row] or (math.random() < 0.5 and -1 or 1))
end

--------------------------------------------------
-- Group Member
--------------------------------------------------
function G:SendState()
    local mask = 0
    for row = 1, ROWS do
        if self.broken[row] then mask = mask + 2 ^ (row - 1) end
    end
    local me = self.me
    self.unsent = false
    self:SendMove(MOVE_STATE, me.row + me.falls * 32, mask, zo_floor(zo_max(0, self.clock) * 1000))
end

function G:SendSoon()
    if not self.unsent or self.me.hop then return end
    if GetGroupAddOnDataBroadcastCooldownRemainingMS and GetGroupAddOnDataBroadcastCooldownRemainingMS() > 0 then return end
    local lib = rawget(_G, "LibUser562")
    if lib and lib.GetGroupMessagesWaiting and lib:GetGroupMessagesWaiting() > 0 then return end
    self:SendState()
end

function G:OnRemote(a, b, c, d)
    if self.state ~= Board.STATE_PLAYING then return end
    local them = self.them
    them.clock = (d or 0) / 1000
    if a == MOVE_DONE then
        them.done = them.clock
        them.path[#them.path + 1] = GOAL
        self:RefreshText()
        return
    end
    local row, falls = (b or 0) % 32, zo_floor((b or 0) / 32)
    local mask = c or 0
    local fell
    for index = 1, ROWS do
        if zo_floor(mask / 2 ^ (index - 1)) % 2 == 1 and not self.broken[index] then
            if falls > them.falls and not fell then fell = index else self:BreakGlass(index) end
        end
    end
    if falls > them.falls then
        them.path[#them.path + 1] = fell and -fell or "fall"
        them.falls = falls
    end
    if row > 0 then them.path[#them.path + 1] = zo_min(row, ROWS) end
    self:RefreshPanels()
end

function G:StepMember()
    local them = self.them
    if them.hop or them.falling then return end
    local target = them.path[1]
    if not target then return end
    if target == "fall" then
        table.remove(them.path, 1)
        if them.row > 0 then self:Fall(them) end
        return
    end
    local fake = target < 0
    local row = math.abs(target)
    if them.row >= row then
        table.remove(them.path, 1)
        if fake then
            self:BreakGlass(row)
            self:Fall(them)
        end
        return
    end
    local nextRow = them.row + 1
    if nextRow == row then table.remove(them.path, 1) end
    if nextRow >= GOAL then
        self:Hop(them, GOAL, 0, true)
    else
        local side = self.safe[nextRow]
        if fake and nextRow == row then side = -side end
        self:Hop(them, nextRow, side, #them.path > 0 or row - nextRow > 0)
    end
end

--------------------------------------------------
-- Winning
--------------------------------------------------
function G:Settle()
    local me, them = self.me, self.them
    local won
    if not self.match then
        if me.done then won = true elseif them.done then won = false end
    elseif me.done and them.done then
        if me.done == them.done then won = self.match.first == true else won = me.done < them.done end
    elseif me.done then
        if them.clock >= me.done or self.clock - me.doneAt > WAIT_LIMIT then won = true end
    elseif them.done and self.clock >= them.done then
        won = false
        self:SendState()
    end
    if won == nil then return end
    local text
    if won then
        text = string.format("You crossed in %.1f seconds with %d %s.", me.done, me.falls, me.falls == 1 and "fall" or "falls")
    else
        text = (self.match and self:OpponentName() or "The computer") .. " crossed first."
    end
    self:Finish(won and "win" or "lose", text)
end

--------------------------------------------------
-- Pausing
--------------------------------------------------
G.CheckInterrupt = ME.ArcadeGame.CheckInterrupt

function G:Running()
    return self.state == Board.STATE_PLAYING and not self.match
end

function G:SetPaused(paused, reason)
    if paused and not self:Running() then return end
    self.paused = paused
    self:Notice(paused and (reason or "Paused\nPress " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " to keep playing") or nil)
end

function G:TertiaryName()
    return self.paused and "Keep Playing" or "Pause"
end

function G:TertiaryVisible()
    return self:Running()
end

function G:Tertiary()
    self:SetPaused(not self.paused)
end

--------------------------------------------------
-- Loop
--------------------------------------------------
function G:OnTick(step)
    if not self.match then self:CheckInterrupt() end
    if self.paused then return end
    if self.match then
        self.clock = (GetFrameTimeMilliseconds() - self.startMs) / 1000 - COUNTDOWN
    else
        self.clock = self.clock + step
    end
    local count = self.clock < 0 and math.ceil(-self.clock) or 0
    if count ~= self.shownCount then
        self.shownCount = count
        self.statusLabel:SetText(self:StatusText())
        PlaySound(count > 0 and SOUNDS.GAMEPAD_MENU_DOWN or SOUNDS.GAMEPAD_MENU_FORWARD)
    end
    if self.clock >= 0 then
        self:CheckCrack(self.me)
        if self.match then self:StepMember() else self:StepComputer() end
        self:StepRunner(self.me, step)
        self:StepRunner(self.them, step)
        if self.match then self:SendSoon() end
    end
    self:Draw(step)
    self:Settle()
end

--------------------------------------------------
-- Input
--------------------------------------------------
function G:ReadStick()
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    x, y = x or 0, y or 0
    if math.abs(x) >= STICK_PRESS and math.abs(x) > math.abs(y) then
        if not self.held then
            self.held = true
            self:Pick(x > 0 and 1 or -1)
        end
    elseif math.abs(x) < STICK_RELEASE then
        self.held = false
    end
end

function G:ActivateInput()
    if self.inputActive then return end
    local game = self
    self.input = self.input or { UpdateDirectionalInput = function() game:ReadStick() end }
    self.held = true
    DIRECTIONAL_INPUT:Activate(self.input, self.panel)
    self.inputActive = true
end

function G:DeactivateInput()
    if not self.inputActive then return end
    DIRECTIONAL_INPUT:Deactivate(self.input)
    self.inputActive = false
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function Layer(control, layer, level)
    control:SetDrawTier(DT_HIGH)
    control:SetDrawLayer(layer)
    control:SetDrawLevel(level)
    return control
end

function G:NewQuad(name, level, color)
    local quad = Layer(WINDOW_MANAGER:CreateControl(self.uiName .. name, self.view, CT_POLYGON), DL_BACKGROUND, level)
    quad:SetAnchorFill(self.view)
    quad:SetCenterColor(color[1], color[2], color[3], 1)
    for _ = 1, 4 do quad:AddPoint(0, 0) end
    return quad
end

local function PlaceQuad(quad, x1, x2, z1, z2)
    local near = zo_max(z1 - G.camera + CAM_BACK, NEAR)
    local far = z2 - G.camera + CAM_BACK
    if far <= near then
        quad:SetHidden(true)
        return
    end
    local n, f = FOCAL / near, FOCAL / far
    quad:SetHidden(false)
    quad:SetPoint(1, 0.5 + x1 * f / AREA_W, (HORIZON + CAM_H * f) / AREA_H)
    quad:SetPoint(2, 0.5 + x2 * f / AREA_W, (HORIZON + CAM_H * f) / AREA_H)
    quad:SetPoint(3, 0.5 + x2 * n / AREA_W, (HORIZON + CAM_H * n) / AREA_H)
    quad:SetPoint(4, 0.5 + x1 * n / AREA_W, (HORIZON + CAM_H * n) / AREA_H)
end

local function PlaceIcon(control, x, y, z, size)
    local depth = z - G.camera + CAM_BACK
    if depth < 1.2 then
        control:SetHidden(true)
        return
    end
    local scale = FOCAL / depth
    control:SetHidden(false)
    control:ClearAnchors()
    control:SetAnchor(CENTER, G.view, TOPLEFT, AREA_W / 2 + x * scale, HORIZON + (CAM_H - y) * scale)
    control:SetDimensions(size * scale, size * scale)
end

function G:NewPanel(side, area)
    local name = self.uiName .. "Panel" .. side
    local box = ME:CreateRoundBox(name, area, 3)
    box:SetCorner(16)
    box:SetFillColor(0.02, 0.02, 0.03, 0.78)
    box.control:SetAnchor(TOPLEFT, area, TOPLEFT, side == 1 and 24 or AREA_W - 24 - PANEL_W, 24)
    box.control:SetDimensions(PANEL_W, PANEL_H)
    for i = 1, #box.fill do Layer(box.fill[i], DL_CONTROLS, 20) end
    for i = 1, #box.edge do Layer(box.edge[i], DL_CONTROLS, 21) end
    local panel = { box = box }
    panel.badge = Layer(GF.Picture(name .. "Badge", box.control, 22), DL_CONTROLS, 22)
    panel.badge:SetDimensions(52, 52)
    panel.badge:SetAnchor(TOPLEFT, box.control, TOPLEFT, 18, 18)
    panel.name = Layer(GF.NewLabel(name .. "Name", box.control, FONT_NAME, 24), DL_CONTROLS, 24)
    panel.name:SetDimensions(PANEL_W - 96, 46)
    panel.name:SetAnchor(LEFT, panel.badge, RIGHT, 12, 0)
    panel.lines = Layer(GF.NewLabel(name .. "Lines", box.control, FONT_LINES, 24), DL_CONTROLS, 24)
    panel.lines:SetAnchor(TOPLEFT, panel.badge, BOTTOMLEFT, 0, 14)
    panel.lines:SetColor(0.82, 0.84, 0.9, 1)
    return panel
end

function G:OnCreate()
    local area = self.area
    local view = WINDOW_MANAGER:CreateControl(self.uiName .. "View", area, CT_SCROLL)
    view:SetDimensions(AREA_W, AREA_H)
    view:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
    self.view = view
    local back = Layer(GF.Solid(self.uiName .. "Back", view, 1), DL_BACKGROUND, 1)
    back:SetCenterColor(0.01, 0.01, 0.015, 1)
    back:SetAnchorFill(view)
    local sky = Layer(GF.Picture(self.uiName .. "Sky", view, 2, SKY_TEXTURE), DL_BACKGROUND, 2)
    sky:SetAddressMode(TEX_MODE_WRAP)
    sky:SetTextureCoords(0, 2, 0, 0.86)
    sky:SetColor(0.7, 0.7, 0.8, 1)
    sky:SetAnchorFill(view)
    local cloud = Layer(GF.Picture(self.uiName .. "Cloud", view, 3, CLOUD_TEXTURE), DL_BACKGROUND, 3)
    cloud:SetBlendMode(TEX_BLEND_MODE_ADD)
    cloud:SetColor(0.5, 0.45, 0.65, 0.35)
    cloud:SetAnchorFill(view)

    self.rails = {}
    for i = 1, 3 do self.rails[i] = self:NewQuad("Rail" .. i, 5, RAIL) end
    self.ledges = {}
    for i = 1, 2 do
        self.ledges[i] = { edge = self:NewQuad("LedgeEdge" .. i, 6, STONE), fill = self:NewQuad("Ledge" .. i, 7, STONE) }
    end
    self.panes = {}
    for row = 1, ROWS do
        self.panes[row] = {}
        for side = -1, 1, 2 do
            local name = "Pane" .. row .. (side < 0 and "Left" or "Right")
            self.panes[row][side] = { edge = self:NewQuad(name .. "Edge", 6, GLASS_EDGE), fill = self:NewQuad(name, 7, GLASS) }
        end
    end

    self.pole = Layer(GF.Solid(self.uiName .. "Pole", view, 8), DL_CONTROLS, 8)
    self.pole:SetCenterColor(0.75, 0.75, 0.75, 1)
    self.banner = Layer(GF.Picture(self.uiName .. "Banner", view, 9), DL_CONTROLS, 9)
    self.crack = Layer(GF.Picture(self.uiName .. "Crack", view, 10, GF.TEX_CRACK), DL_CONTROLS, 10)
    self.shards = {}
    for i = 1, SHARDS do
        self.shards[i] = Layer(GF.Picture(self.uiName .. "Shard" .. i, view, 11, GF.TEX_FLAG), DL_CONTROLS, 11)
        self.shards[i]:SetColor(0.75, 0.9, 1, 0.8)
        self.shards[i]:SetHidden(true)
    end
    self.theirBadge = Layer(GF.Picture(self.uiName .. "TheirBadge", view, 14), DL_CONTROLS, 14)
    self.myBadge = Layer(GF.Picture(self.uiName .. "MyBadge", view, 15), DL_CONTROLS, 15)
    self.racePanels = { self:NewPanel(1, area), self:NewPanel(2, area) }
end

--------------------------------------------------
-- Drawing
--------------------------------------------------
local function SetPane(pane, fill, edge)
    if pane.shown == fill then return end
    pane.shown = fill
    pane.fill:SetCenterColor(fill[1], fill[2], fill[3], 1)
    pane.edge:SetCenterColor(edge[1], edge[2], edge[3], 1)
end

function G:Danger(runner)
    return runner.warned and not runner.hop and not runner.falling and runner.row > 0
end

function G:PaintGlass()
    local flash = zo_floor(zo_max(0, self.clock) * 6) % 2 == 0
    local me = self.me
    for row = 1, ROWS do
        for side = -1, 1, 2 do
            local pane = self.panes[row][side]
            if self.known[row] and side == self.safe[row] then
                local risky = flash and self:Danger(me) and me.row == row
                SetPane(pane, risky and DANGER or SAFE, SAFE_EDGE)
            elseif self.broken[row] then
                SetPane(pane, HOLE, HOLE_EDGE)
            else
                SetPane(pane, GLASS, GLASS_EDGE)
            end
        end
    end
end

function G:PlaceBridge()
    local length = ROWS * ROW_STEP + ROW_GAP
    for i = 1, 3 do
        local x = (i - 2) * LEDGE_HALF
        PlaceQuad(self.rails[i], x - 0.05, x + 0.05, 0, length)
    end
    PlaceQuad(self.ledges[1].edge, -LEDGE_HALF - 0.05, LEDGE_HALF + 0.05, -3, 0)
    PlaceQuad(self.ledges[1].fill, -LEDGE_HALF, LEDGE_HALF, -3, -PANE_EDGE)
    PlaceQuad(self.ledges[2].edge, -LEDGE_HALF - 0.05, LEDGE_HALF + 0.05, length, length + 3)
    PlaceQuad(self.ledges[2].fill, -LEDGE_HALF, LEDGE_HALF, length + PANE_EDGE, length + 3 - PANE_EDGE)
    for row = 1, ROWS do
        local z1, z2 = (row - 1) * ROW_STEP + ROW_GAP, row * ROW_STEP
        for side = -1, 1, 2 do
            local x1 = side < 0 and -PANE_X - PANE_W or PANE_X
            local pane = self.panes[row][side]
            PlaceQuad(pane.edge, x1, x1 + PANE_W, z1, z2)
            PlaceQuad(pane.fill, x1 + PANE_EDGE, x1 + PANE_W - PANE_EDGE, z1 + PANE_EDGE, z2 - PANE_EDGE)
        end
    end
    local scale = FOCAL / (length + 2.2 - self.camera + CAM_BACK)
    self.pole:ClearAnchors()
    self.pole:SetAnchor(BOTTOM, self.view, TOPLEFT, AREA_W / 2, HORIZON + CAM_H * scale)
    self.pole:SetDimensions(zo_max(2, 0.06 * scale), 2.4 * scale)
    self.banner:ClearAnchors()
    self.banner:SetAnchor(CENTER, self.view, TOPLEFT, AREA_W / 2, HORIZON + (CAM_H - 2.6) * scale)
    self.banner:SetDimensions(scale, scale)
end

function G:DrawRunner(control, runner, shift)
    local grounded = runner.row > 0 and runner.row < GOAL or runner.falling
    PlaceIcon(control, runner.x + (grounded and shift or shift * 2), runner.y + BADGE_SIZE / 2, runner.z, BADGE_SIZE)
    control:SetAlpha(runner.falling and zo_max(0, 1 - runner.falling / FALL_TIME * 1.3) or 1)
end

function G:DrawShards(step)
    local shatter = self.shatter
    if not shatter then return end
    shatter.time = shatter.time + step
    local over = shatter.time >= SHARD_TIME
    for i = 1, SHARDS do
        if over then
            self.shards[i]:SetHidden(true)
        else
            local x = shatter.x + ((i - 1) % 3 - 1) * 0.4 * (1 + shatter.time)
            local z = shatter.z + (i > 3 and 0.3 or -0.3)
            PlaceIcon(self.shards[i], x, -FALL_SPEED * 0.8 * shatter.time * shatter.time, z, 0.26)
            self.shards[i]:SetTextureRotation(shatter.time * 6 + i, 0.5, 0.5)
        end
    end
    if over then self.shatter = nil end
end

function G:Draw(step)
    if not self.panes then return end
    local me = self.me
    local target = me.falling and self.camera or me.z
    local camera = self.camera + (target - self.camera) * zo_min(1, (step or 1) * CAM_FOLLOW)
    if math.abs(target - camera) < 0.002 then camera = target end
    if camera ~= self.camera or self.repaint then
        self.camera = camera
        self:PlaceBridge()
    end
    self.repaint = false
    self:PaintGlass()
    self:DrawRunner(self.theirBadge, self.them, BADGE_SHIFT)
    self:DrawRunner(self.myBadge, me, -BADGE_SHIFT)
    if self:Danger(me) then
        PlaceIcon(self.crack, me.x, 0, me.z, 1.1)
        local width, height = self.crack:GetDimensions()
        self.crack:SetDimensions(width, height * 0.5)
    else
        self.crack:SetHidden(true)
    end
    self:DrawShards(step or 0)
end

function G:Redraw()
    if not self.panes or not self.me then return end
    self.banner:SetTexture(self.myIcon)
    self.banner:SetColor(self.myColor[1], self.myColor[2], self.myColor[3], 1)
    self.myBadge:SetTexture(self.myIcon)
    self.myBadge:SetColor(self.myColor[1], self.myColor[2], self.myColor[3], 1)
    self.theirBadge:SetTexture(self.theirIcon)
    self.theirBadge:SetColor(self.theirColor[1], self.theirColor[2], self.theirColor[3], 1)
    for i = 1, 2 do self.ledges[i].edge:SetCenterColor(self.myColor[1], self.myColor[2], self.myColor[3], 1) end
    self.repaint = true
    self:Draw(0)
end

function G:RefreshPanels()
    if not self.racePanels or not self.me then return end
    for side = 1, 2 do
        local panel = self.racePanels[side]
        local runner = side == 1 and self.me or self.them
        local color = side == 1 and self.myColor or self.theirColor
        panel.badge:SetTexture(side == 1 and self.myIcon or self.theirIcon)
        panel.badge:SetColor(color[1], color[2], color[3], 1)
        panel.name:SetText(self:SideName(side))
        local lines = { runner.row >= GOAL and "Across!" or "Glass " .. runner.row .. " of " .. ROWS, "Falls: " .. runner.falls }
        if self.state == Board.STATE_PLAYING and self:Danger(runner) then lines[3] = ME:TipWarn("The glass is cracking!") end
        panel.lines:SetText(table.concat(lines, "\n"))
        if side == 1 then
            panel.box:SetEdgeColor(ME:AccentRGB())
        else
            panel.box:SetEdgeColor(0.75, 0.75, 0.75, 0.35)
        end
    end
end

--------------------------------------------------
-- Text
--------------------------------------------------
function G:StatusText()
    if self.clock < 0 then return "Get ready... " .. math.ceil(-self.clock) end
    if self.me.done then return "You made it! Waiting for " .. self:OpponentName() end
    return ME:Accent("Pick left or right")
end

function G:Instructions()
    return "Every row has 2 pieces of glass. One is safe and one is fake.\n"
        .. "Push " .. ME:Stick() .. " left or right to hop onto one.\n\n"
        .. "Fake glass breaks and you go back to the start.\n"
        .. "Don't stand still, or the glass cracks under you after " .. CRACK_TIME .. " seconds.\n"
        .. "First one across wins."
end

function G:Description()
    return "Hop across a glass bridge and be the first one to reach the other side. You both go at the same time."
end

function G:RuleLines()
    return {
        "The bridge has " .. ROWS .. " rows. In each row, one piece of glass is safe and one is fake",
        "Fake glass breaks and you go back to the start",
        "Broken glass stays broken for both of you, and safe glass turns green once someone lands on it",
        "Glass cracks if you stand on it for " .. CRACK_TIME .. " seconds, and you go back to the start",
        "If you wait " .. CRACK_TIME .. " seconds at the start, you hop on your own",
        "With a group member, you see their hops a second or two late",
    }
end

function G:ControlLines()
    return {
        "Push " .. ME:Stick() .. " left or right to hop to the next row",
        "Press " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " to pause when you play solo",
        "Press " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
    }
end

function G:LevelLines()
    return {
        "Easy: takes its time",
        "Normal: keeps up with you",
        "Hard: hops fast, and waits for you to find the fake glass",
    }
end
