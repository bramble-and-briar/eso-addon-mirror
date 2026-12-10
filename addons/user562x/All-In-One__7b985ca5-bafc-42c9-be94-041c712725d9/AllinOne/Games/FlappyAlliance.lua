local ME = AllinOne
local FA = {}
ME.FlappyAlliance = FA

--------------------------------------------------
-- Config
--------------------------------------------------
FA.defaults = {
    flappyBest = 0,
}

FA.moving = false

local SCENE_NAME   = ME.name .. "_FlappyAlliance"
local UPDATE_NAME  = ME.name .. "_FlappyAllianceTick"

local AREA_W       = 1100
local AREA_H       = 680
local HEADER_H     = 84
local GROUND_H     = 36
local PANEL_H      = HEADER_H + AREA_H + GROUND_H
local PANEL_CORNER = 18
local PLAYER_SIZE  = 72
local PLAYER_X     = 300
local HIT_RADIUS   = PLAYER_SIZE * 0.36
local ICON_SIZE    = 56
local ICON_STEP    = 46
local PIPE_W       = 74
local CAP_W        = 92
local CAP_H        = 28
local LINE         = 4
local COLUMN_COUNT = 4
local COLUMN_GAP   = 380
local ICONS_PER    = math.ceil(AREA_H / ICON_STEP) + 2

local GRAVITY      = 2000
local FLAP_SPEED   = -640
local MAX_FALL     = 1000
local MAX_STEP     = 0.05
local RESTART_WAIT = 0.6

local SPEED_START  = 260
local SPEED_STEP   = 18
local SPEED_MAX    = 440
local GAP_START    = 250
local GAP_STEP     = 10
local GAP_MIN      = 165
local RANGE_START  = 120
local RANGE_STEP   = 25
local EDGE_MARGIN  = 50
local LEVEL_EVERY  = 5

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
local STATE_OVER    = 3

local game = {
    state    = STATE_READY,
    y        = AREA_H / 2,
    speedY   = 0,
    score    = 0,
    lastMs   = nil,
    overAt   = 0,
    bob      = 0,
    newBest  = false,
    columns  = {},
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return ME.savedVariables
end

local function Best()
    return tonumber(SV() and SV().flappyBest) or 0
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

local function Enemies()
    local own = GetUnitAlliance("player")
    local list = {}
    for i = 1, #ALLIANCES do
        if ALLIANCES[i] ~= own then list[#list + 1] = ALLIANCES[i] end
    end
    if #list < 2 then list = { ALLIANCES[2], ALLIANCES[3] } end
    return list
end

local function Level()
    return zo_floor(game.score / LEVEL_EVERY)
end

local function Speed()
    return zo_min(SPEED_START + Level() * SPEED_STEP, SPEED_MAX)
end

local function GapSize()
    return zo_max(GAP_START - Level() * GAP_STEP, GAP_MIN)
end

local function GapRange(gap)
    local most = (AREA_H - gap) / 2 - EDGE_MARGIN
    return zo_max(0, zo_min(RANGE_START + Level() * RANGE_STEP, most))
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

local function NewHalf(name, area)
    local half = { fills = {}, lines = {} }
    for i = 1, 2 do half.fills[i] = Solid(name .. "Fill" .. i, area, 2) end
    for i = 1, 6 do half.lines[i] = Solid(name .. "Line" .. i, area, 4) end
    return half
end

function FA:CreateScreen()
    if self.panel then return end
    local panel = WINDOW_MANAGER:CreateTopLevelWindow(ME.name .. "_FlappyPanel")
    panel:SetDimensions(AREA_W, PANEL_H)
    panel:SetAnchor(CENTER, GuiRoot, CENTER, 0, -30)
    panel:SetHidden(true)
    panel:SetDrawTier(DT_HIGH)
    self.panel = panel

    local box = ME:CreateRoundBox(ME.name .. "_FlappyBox", panel, 0)
    box.control:SetAnchorFill(panel)
    box:SetFillColor(0, 0, 0, 0.88)
    box:SetEdgeColor(0, 0, 0, 0)
    box:SetCorner(PANEL_CORNER)
    self.box = box

    Strip(ME.name .. "_FlappyHeader", panel, 0, HEADER_H, true)
    Strip(ME.name .. "_FlappyGround", panel, HEADER_H + AREA_H, GROUND_H, false)

    local frame = ME:CreateRoundBox(ME.name .. "_FlappyFrame", panel, 11)
    frame.control:SetAnchorFill(panel)
    frame:SetFillColor(0, 0, 0, 0)
    frame:SetCorner(PANEL_CORNER)
    self.frame = frame

    local area = WINDOW_MANAGER:CreateControl(ME.name .. "_FlappyArea", panel, CT_CONTROL)
    area:SetDimensions(AREA_W, AREA_H)
    area:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, HEADER_H)
    area:SetDrawLevel(2)
    self.area = area

    for c = 1, COLUMN_COUNT do
        local column = { x = 0, gapY = AREA_H / 2, gap = GAP_START, passed = false, icons = {}, halves = {} }
        for h = 1, 2 do
            column.halves[h] = NewHalf(ME.name .. "_FlappyPipe" .. c .. "_" .. h, area)
        end
        for i = 1, ICONS_PER * 2 do
            local icon = WINDOW_MANAGER:CreateControl(ME.name .. "_FlappyIcon" .. c .. "_" .. i, area, CT_TEXTURE)
            icon:SetDimensions(ICON_SIZE, ICON_SIZE)
            icon:SetDrawLevel(7)
            column.icons[i] = icon
        end
        game.columns[c] = column
    end

    local player = WINDOW_MANAGER:CreateControl(ME.name .. "_FlappyPlayer", area, CT_TEXTURE)
    player:SetDimensions(PLAYER_SIZE, PLAYER_SIZE)
    player:SetDrawLevel(9)
    self.player = player

    local score = WINDOW_MANAGER:CreateControl(ME.name .. "_FlappyScore", panel, CT_LABEL)
    score:SetFont(FONT_SCORE)
    score:SetAnchor(CENTER, panel, TOP, 0, HEADER_H / 2)
    score:SetDrawLevel(10)
    self.scoreLabel = score

    local title = WINDOW_MANAGER:CreateControl(ME.name .. "_FlappyTitle", panel, CT_LABEL)
    title:SetFont(FONT_SMALL)
    title:SetAnchor(LEFT, panel, TOPLEFT, 24, HEADER_H / 2)
    title:SetDrawLevel(10)
    self.titleLabel = title

    local best = WINDOW_MANAGER:CreateControl(ME.name .. "_FlappyBest", panel, CT_LABEL)
    best:SetFont(FONT_SMALL)
    best:SetAnchor(RIGHT, panel, TOPRIGHT, -24, HEADER_H / 2)
    best:SetDrawLevel(10)
    self.bestLabel = best

    local message = WINDOW_MANAGER:CreateControl(ME.name .. "_FlappyMessage", panel, CT_LABEL)
    message:SetFont(FONT_MESSAGE)
    message:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    message:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    message:SetAnchor(CENTER, area, CENTER, 0, 40)
    message:SetDrawLevel(10)
    self.messageLabel = message
end

function FA:ApplyAlliances()
    local own = GetUnitAlliance("player")
    local enemies = Enemies()
    self.player:SetTexture(AllianceIcon(own))
    self.player:SetColor(AllianceColor(own))
    for c = 1, COLUMN_COUNT do
        local column = game.columns[c]
        local icons = column.icons
        for i = 1, #icons do
            local alliance = i <= ICONS_PER and enemies[1] or enemies[2]
            icons[i]:SetTexture(AllianceIcon(alliance))
            icons[i]:SetColor(AllianceColor(alliance))
        end
        for h = 1, 2 do
            local r, g, b = AllianceColor(enemies[h])
            local half = column.halves[h]
            for i = 1, #half.fills do half.fills[i]:SetCenterColor(0.08, 0.08, 0.08, 0.95) end
            for i = 1, #half.lines do half.lines[i]:SetCenterColor(r, g, b, 1) end
        end
    end
    self.titleLabel:SetText(ME:Accent("Flappy Alliance"))
end

--------------------------------------------------
-- Columns
--------------------------------------------------
local function PlaceIcon(icon, centerX, centerY)
    local half = ICON_SIZE / 2
    local left, top = centerX - half, centerY - half
    local visLeft, visRight = zo_max(left, 0), zo_min(left + ICON_SIZE, AREA_W)
    local visTop, visBottom = zo_max(top, 0), zo_min(top + ICON_SIZE, AREA_H)
    if visRight <= visLeft or visBottom <= visTop then
        icon:SetHidden(true)
        return
    end
    icon:SetHidden(false)
    icon:SetDimensions(visRight - visLeft, visBottom - visTop)
    icon:SetTextureCoords((visLeft - left) / ICON_SIZE, (visRight - left) / ICON_SIZE,
        (visTop - top) / ICON_SIZE, (visBottom - top) / ICON_SIZE)
    icon:ClearAnchors()
    icon:SetAnchor(TOPLEFT, FA.area, TOPLEFT, visLeft, visTop)
end

local function PlaceRect(control, left, top, right, bottom)
    left, right = zo_max(left, 0), zo_min(right, AREA_W)
    top, bottom = zo_max(top, 0), zo_min(bottom, AREA_H)
    if right - left < 1 or bottom - top < 1 then
        control:SetHidden(true)
        return
    end
    control:SetHidden(false)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, FA.area, TOPLEFT, left, top)
    control:SetAnchor(BOTTOMRIGHT, FA.area, TOPLEFT, right, bottom)
end

local function PlaceHalf(half, x, mouth, dir)
    local lip = mouth - dir * CAP_H
    local far = dir > 0 and -AREA_H or AREA_H * 2
    local pipeL, pipeR = x - PIPE_W / 2, x + PIPE_W / 2
    local capL, capR = x - CAP_W / 2, x + CAP_W / 2
    local function Span(a, b) return zo_min(a, b), zo_max(a, b) end
    local bodyT, bodyB = Span(far, lip)
    local lipT, lipB = Span(lip, mouth)
    local stepT, stepB = Span(lip, lip - dir * LINE)
    local fills, lines = half.fills, half.lines
    PlaceRect(fills[1], pipeL, bodyT, pipeR, bodyB)
    PlaceRect(fills[2], capL, lipT, capR, lipB)
    PlaceRect(lines[1], pipeL, bodyT, pipeL + LINE, bodyB)
    PlaceRect(lines[2], pipeR - LINE, bodyT, pipeR, bodyB)
    PlaceRect(lines[3], capL, stepT, pipeL + LINE, stepB)
    PlaceRect(lines[4], pipeR - LINE, stepT, capR, stepB)
    PlaceRect(lines[5], capL, lipT, capL + LINE, lipB)
    PlaceRect(lines[6], capR - LINE, lipT, capR, lipB)
end

local function PlaceColumn(column)
    local x = column.x
    local top = column.gapY - column.gap / 2
    local bottom = column.gapY + column.gap / 2
    PlaceHalf(column.halves[1], x, top, 1)
    PlaceHalf(column.halves[2], x, bottom, -1)
    local icons = column.icons
    local first = ICON_SIZE / 2 + LINE
    for i = 1, ICONS_PER do
        PlaceIcon(icons[i], x, top - first - (i - 1) * ICON_STEP)
        PlaceIcon(icons[ICONS_PER + i], x, bottom + first + (i - 1) * ICON_STEP)
    end
end

local function NewGap(column, previousY)
    local gap = GapSize()
    local range = GapRange(gap)
    local center = AREA_H / 2 + (math.random() * 2 - 1) * range
    if previousY then
        local reach = 220 + Level() * 10
        center = zo_clamp(center, previousY - reach, previousY + reach)
    end
    local low = gap / 2 + EDGE_MARGIN
    local high = AREA_H - gap / 2 - EDGE_MARGIN
    column.gap = gap
    column.gapY = zo_clamp(center, low, high)
    column.passed = false
end

local function ResetColumns()
    local previousY = nil
    for c = 1, COLUMN_COUNT do
        local column = game.columns[c]
        column.x = AREA_W + CAP_W + (c - 1) * COLUMN_GAP
        NewGap(column, previousY)
        previousY = column.gapY
        PlaceColumn(column)
    end
end

local function FarthestX()
    local farthest = 0
    for c = 1, COLUMN_COUNT do
        farthest = zo_max(farthest, game.columns[c].x)
    end
    return farthest
end

local function LastGapY()
    local farthest, gapY = -1, nil
    for c = 1, COLUMN_COUNT do
        local column = game.columns[c]
        if column.x > farthest then farthest, gapY = column.x, column.gapY end
    end
    return gapY
end

--------------------------------------------------
-- Game
--------------------------------------------------
function FA:RefreshText()
    if game.state == STATE_READY then
        self.scoreLabel:SetText("")
        self.messageLabel:SetText("Tap " .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to flap.\nKeep tapping to stay up and fly through the gaps.")
    elseif game.state == STATE_PLAYING then
        self.scoreLabel:SetText(tostring(game.score))
        self.messageLabel:SetText("")
    else
        self.scoreLabel:SetText(tostring(game.score))
        local lines = { "Game Over", "Score: " .. game.score .. "  ·  Best: " .. Best() }
        if game.newBest then lines[#lines + 1] = ME:Accent("New best!") end
        self.messageLabel:SetText(table.concat(lines, "\n"))
    end
    self.bestLabel:SetText("Best: " .. Best())
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
end

function FA:PlacePlayer()
    self.player:ClearAnchors()
    self.player:SetAnchor(CENTER, self.area, TOPLEFT, PLAYER_X, game.y)
    local tilt = zo_clamp(game.speedY / MAX_FALL, -0.5, 1) * 0.6
    self.player:SetTextureRotation(-tilt, 0.5, 0.5)
end

function FA:Reset()
    game.state = STATE_READY
    game.y = AREA_H / 2
    game.speedY = 0
    game.score = 0
    game.bob = 0
    game.newBest = false
    ResetColumns()
    self:PlacePlayer()
    self:RefreshText()
end

function FA:Flap()
    if game.state == STATE_OVER then
        if ((GetFrameTimeMilliseconds() / 1000) - game.overAt) < RESTART_WAIT then return end
        self:Reset()
        return
    end
    if game.state == STATE_READY then
        game.state = STATE_PLAYING
        self:RefreshText()
    end
    game.speedY = FLAP_SPEED
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
end

function FA:GameOver()
    game.state = STATE_OVER
    game.overAt = (GetFrameTimeMilliseconds() / 1000)
    game.newBest = game.score > Best()
    if game.newBest then SV().flappyBest = game.score end
    PlaySound(SOUNDS.NEGATIVE_CLICK)
    self:RefreshText()
end

local function HitsRect(left, top, right, bottom)
    return PLAYER_X + HIT_RADIUS > left and PLAYER_X - HIT_RADIUS < right
        and game.y + HIT_RADIUS > top and game.y - HIT_RADIUS < bottom
end

local function HitsColumn(column)
    local x = column.x
    local top = column.gapY - column.gap / 2
    local bottom = column.gapY + column.gap / 2
    return HitsRect(x - PIPE_W / 2, -AREA_H, x + PIPE_W / 2, top)
        or HitsRect(x - CAP_W / 2, top - CAP_H, x + CAP_W / 2, top)
        or HitsRect(x - PIPE_W / 2, bottom, x + PIPE_W / 2, AREA_H * 2)
        or HitsRect(x - CAP_W / 2, bottom, x + CAP_W / 2, bottom + CAP_H)
end

function FA:Tick()
    local now = GetFrameTimeMilliseconds()
    local step = game.lastMs and zo_min((now - game.lastMs) / 1000, MAX_STEP) or 0
    game.lastMs = now
    if step <= 0 then return end

    if game.state == STATE_READY then
        game.bob = game.bob + step
        game.y = AREA_H / 2 + math.sin(game.bob * 4) * 12
        game.speedY = 0
        self:PlacePlayer()
        return
    end
    if game.state ~= STATE_PLAYING then return end

    game.speedY = zo_min(game.speedY + GRAVITY * step, MAX_FALL)
    game.y = game.y + game.speedY * step
    if game.y - PLAYER_SIZE / 2 < 0 then
        game.y = PLAYER_SIZE / 2
        game.speedY = 0
    end

    local speed = Speed()
    for c = 1, COLUMN_COUNT do
        local column = game.columns[c]
        column.x = column.x - speed * step
        if column.x < -CAP_W then
            local previousY = LastGapY()
            column.x = FarthestX() + COLUMN_GAP
            NewGap(column, previousY)
        end
        if not column.passed and column.x + CAP_W / 2 < PLAYER_X - HIT_RADIUS then
            column.passed = true
            game.score = game.score + 1
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            self.scoreLabel:SetText(tostring(game.score))
        end
        PlaceColumn(column)
    end
    self:PlacePlayer()

    if game.y + HIT_RADIUS > AREA_H then
        game.y = AREA_H - HIT_RADIUS
        self:PlacePlayer()
        self:GameOver()
        return
    end
    for c = 1, COLUMN_COUNT do
        if HitsColumn(game.columns[c]) then
            self:GameOver()
            return
        end
    end
end

--------------------------------------------------
-- Scene
--------------------------------------------------
FA.keybinds = {
    alignment = KEYBIND_STRIP_ALIGN_CENTER,
    {
        name     = function()
            if game.state == STATE_OVER then return "Play Again" end
            if game.state == STATE_READY then return "Start" end
            return "Flap"
        end,
        keybind  = "UI_SHORTCUT_PRIMARY",
        callback = function() FA:Flap() end,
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

function FA:Scene()
    if self.scene then return self.scene end
    self:CreateScreen()
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(self.panel))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            FA:OnShowing()
        elseif newState == SCENE_HIDDEN then
            FA:OnHidden()
        end
    end)
    self.scene = scene
    return scene
end

function FA:OnShowing()
    self:ApplyAlliances()
    self:Reset()
    game.lastMs = nil
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, function() FA:Tick() end)
end

function FA:OnHidden()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
    if game.state == STATE_PLAYING and game.score > Best() then SV().flappyBest = game.score end
    game.state = STATE_READY
    game.lastMs = nil
    self.moving = false
end

function FA:Play()
    if self.moving then return end
    self.moving = true
    self:Scene()
    SCENE_MANAGER:Push(SCENE_NAME)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function FA:SubmenuOption()
    return {
        type    = "submenu",
        name    = "Flappy Alliance",
        tooltip = function()
            return "Fly your alliance's symbol through the gaps between columns of the other alliances' symbols.\n"
                .. ME:Bullets({
                    "Each column you pass is 1 point",
                    "Hit a column or the ground and it's over",
                    "It gets faster and harder as your score goes up",
                })
                .. "\n\n" .. ME:TipGood("Best score: " .. Best()) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
        end,
        options = {
            {
                type       = "button",
                name       = "Play",
                buttonText = "Play",
                tooltip    = function()
                    return "Starts Flappy Alliance.\n" .. ME:Bullets({
                            "Tap " .. ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to flap",
                            "Press " .. ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
                        }) .. "\n\n" .. ME:TipGood("Best score: " .. Best())
                end,
                func       = function() FA:Play() end,
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function FA:ResetSkipKeys()
    return { "flappyBest" }
end

ME:RegisterFeature(FA)
