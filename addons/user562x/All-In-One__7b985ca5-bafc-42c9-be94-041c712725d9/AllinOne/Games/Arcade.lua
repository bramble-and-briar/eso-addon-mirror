local ME = AllinOne
local GF = ME.GameFrame
local Arcade = {}
Arcade.__index = Arcade
ME.ArcadeGame = Arcade

--------------------------------------------------
-- Config
--------------------------------------------------
Arcade.STATE_READY   = 1
Arcade.STATE_PLAYING = 2
Arcade.STATE_WAIT    = 3
Arcade.STATE_OVER    = 4

local STATE_READY, STATE_PLAYING, STATE_WAIT, STATE_OVER = 1, 2, 3, 4

local MAX_STEP     = 0.05
local RESTART_WAIT = 0.6
local WAIT_TIME    = 1.5
local LIFE_SIZE    = 28
local MAX_POPS     = 4
local POP_TIME     = 1.1
local POP_RISE     = 50

local FONT_MESSAGE = "$(GAMEPAD_BOLD_FONT)|40|soft-shadow-thick"
Arcade.FONT_HUD    = "$(GAMEPAD_BOLD_FONT)|32|soft-shadow-thick"

--------------------------------------------------
-- Creating
--------------------------------------------------
function Arcade:New(key, def)
    local game = setmetatable(def, Arcade)
    game.key = key
    game.uiName = ME.name .. "_" .. key
    game.sceneName = game.uiName
    game.tickName = game.uiName .. "Tick"
    game.defaults = { [def.bestKey] = 0 }
    game.state = STATE_READY
    game.score = 0
    game.time = 0
    game.stickX, game.stickY = 0, 0
    game.moving = false
    ME[key] = game
    ME:RegisterFeature(game)
    return game
end

function Arcade:Best()
    local sv = ME.savedVariables
    return tonumber(sv and sv[self.bestKey]) or 0
end

function Arcade:SaveBest()
    if self.score <= self:Best() then return false end
    ME.savedVariables[self.bestKey] = self.score
    return true
end

function Arcade:ResetSkipKeys()
    return { self.bestKey }
end

--------------------------------------------------
-- Screen
--------------------------------------------------
function Arcade:CreateScreen()
    if self.frame then return end
    local frame = GF:Create(self.uiName, self.frameOptions)
    self.frame = frame
    self.area = frame.area
    self:Build(frame.area)

    local message = GF.NewLabel(self.uiName .. "Message", frame.area, FONT_MESSAGE, 601)
    message:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    message:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    message:SetAnchor(CENTER, frame.area, CENTER, 0, self.messageY or 0)
    self.messageLabel = message

    local shade = GF.Solid(self.uiName .. "Shade", frame.area, 600)
    shade:SetCenterColor(0, 0, 0, 0.8)
    shade:SetAnchor(TOPLEFT, message, TOPLEFT, -30, -16)
    shade:SetAnchor(BOTTOMRIGHT, message, BOTTOMRIGHT, 30, 16)
    self.shade = shade
    if self.frameOptions and self.frameOptions.noSky then
        shade:SetDrawLayer(DL_OVERLAY)
        message:SetDrawLayer(DL_OVERLAY)
    end
end

function Arcade:LivesText()
    local own = GetUnitAlliance("player")
    local icon = zo_iconFormatInheritColor(GF.AllianceIcon(own), LIFE_SIZE, LIFE_SIZE)
    local text
    if self.lives > 5 then
        text = icon .. " x" .. self.lives
    else
        local list = {}
        for i = 1, self.lives do list[i] = icon end
        text = table.concat(list, " ")
    end
    return "|c" .. GF.AllianceHex(own) .. text .. "|r"
end

function Arcade:ShowScore()
    local shown = self.state == STATE_READY and "" or self.score
    if shown == self.shownScore then return end
    self.shownScore = shown
    self.frame.center:SetText(tostring(shown))
end

function Arcade:MessageText()
    if self.paused then
        if self.pauseReason then return self.pauseReason end
        return "Paused\nPress " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " to keep playing"
    end
    if self.state == STATE_READY then return self:ReadyText() end
    if self.state == STATE_WAIT then return self.waitText or "" end
    if self.state == STATE_OVER then
        local lines = { self.won and "You won!" or "Game Over", "Score: " .. self.score .. "  ·  Best: " .. self:Best() }
        if self.newBest then lines[#lines + 1] = ME:Accent("New best!") end
        return table.concat(lines, "\n")
    end
    return ""
end

function Arcade:Refresh()
    self:ShowScore()
    GF:SetRight(self.frame, "Best: " .. self:Best())
    if self.RefreshLabels then self:RefreshLabels() end
    local message = self:MessageText()
    self.messageLabel:SetText(message)
    self.shade:SetHidden(message == "")
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds)
end

--------------------------------------------------
-- Pop-Ups
--------------------------------------------------
function Arcade:Pop(parent, x, y, text)
    self.pops = self.pops or {}
    local pop
    for i = 1, #self.pops do
        if not self.pops[i].active then pop = self.pops[i] break end
    end
    if not pop then
        if #self.pops >= MAX_POPS then return end
        local index = #self.pops + 1
        pop = { label = GF.NewLabel(self.uiName .. "Pop" .. index, parent, Arcade.FONT_HUD, 520) }
        pop.label:SetColor(1, 0.91, 0.63, 1)
        if self.frame.noSky then pop.label:SetDrawLayer(DL_OVERLAY) end
        self.pops[index] = pop
    end
    pop.active = true
    pop.x, pop.y, pop.start, pop.parent = x, y, self.time, parent
    pop.label:SetText(text)
    pop.label:SetAlpha(1)
    pop.label:SetHidden(false)
    pop.label:ClearAnchors()
    pop.label:SetAnchor(CENTER, parent, TOPLEFT, x, y)
end

function Arcade:UpdatePops()
    if not self.pops then return end
    for i = 1, #self.pops do
        local pop = self.pops[i]
        if pop.active then
            local part = (self.time - pop.start) / POP_TIME
            if part >= 1 or part < 0 then
                pop.active = false
                pop.label:SetHidden(true)
            else
                pop.label:SetAlpha(1 - part * part)
                pop.label:ClearAnchors()
                pop.label:SetAnchor(CENTER, pop.parent, TOPLEFT, pop.x, pop.y - part * POP_RISE)
            end
        end
    end
end

function Arcade:ClearPops()
    if not self.pops then return end
    for i = 1, #self.pops do
        self.pops[i].active = false
        self.pops[i].label:SetHidden(true)
    end
end

--------------------------------------------------
-- States
--------------------------------------------------
function Arcade:Restart()
    self.state = STATE_READY
    self.score = 0
    self.time = 0
    self.won = false
    self.newBest = false
    self.paused = false
    self.pauseReason = nil
    self.after = nil
    self:ClearPops()
    self:Reset()
    self:Refresh()
end

function Arcade:Start()
    self.state = STATE_PLAYING
    if self.OnStart then self:OnStart() end
    self:Refresh()
end

function Arcade:Wait(text, after)
    self.state = STATE_WAIT
    self.waitText = text
    self.resumeAt = self.time + WAIT_TIME
    self.after = after
    self:Refresh()
end

function Arcade:GameOver(won)
    self.state = STATE_OVER
    self.won = won == true
    self.overAt = GetFrameTimeMilliseconds()
    self.newBest = self:SaveBest()
    PlaySound(won and SOUNDS.GAMEPAD_MENU_FORWARD or SOUNDS.NEGATIVE_CLICK)
    self:Refresh()
end

function Arcade:Running()
    return self.state == STATE_PLAYING or self.state == STATE_WAIT
end

function Arcade:SetPaused(paused, reason)
    if paused and not self:Running() then return end
    self.paused = paused
    self.pauseReason = paused and reason or nil
    self:Refresh()
end

function Arcade:CheckInterrupt()
    local dialog = ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() or false
    local queue = HasLFGReadyCheckNotification and HasLFGReadyCheckNotification() or false
    local blocked = dialog or queue
    if blocked and not self.blocked and self:Running() and not self.paused then
        local reason
        if queue then
            reason = ME:Accent("Your queue is ready!") .. "\nPress " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit and answer it, or "
                .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " to keep playing"
        end
        self:SetPaused(true, reason)
    end
    self.blocked = blocked
end

function Arcade:Primary(up)
    if up then
        if self.Release then self:Release() end
        return
    end
    if self.paused then
        self:SetPaused(false)
        return
    end
    if self.state == STATE_OVER then
        if GetFrameTimeMilliseconds() - self.overAt >= RESTART_WAIT * 1000 then self:Restart() end
        return
    end
    if self.state == STATE_READY then
        self:Start()
        if self.startsWithPress then self:Press() end
        return
    end
    if self.Press then self:Press() end
end

--------------------------------------------------
-- Problems
--------------------------------------------------
function Arcade:Fail(problem)
    if self.failed then return end
    self.failed = true
    ME:Chat(ME:ChatPrefix("Games") .. self.title .. " closed because of an error: " .. tostring(problem))
    local game = self
    zo_callLater(function()
        if SCENE_MANAGER:IsShowing(game.sceneName) then SCENE_MANAGER:HideCurrentScene() end
    end, 0)
end

function Arcade:Safely(method, ...)
    if self.failed then return end
    local ok, problem = pcall(method, self, ...)
    if not ok then self:Fail(problem) end
end

--------------------------------------------------
-- Stick
--------------------------------------------------
local function FocusInput(game, direction, dx, dy)
    local input = {
        UpdateDirectionalInput = ZO_GamepadFocus.UpdateDirectionalInput,
        movementController     = ZO_MovementController:New(direction),
        MoveNext               = function() game:Safely(game.Move, dx, dy) end,
        MovePrevious           = function() game:Safely(game.Move, -dx, -dy) end,
    }
    if game.fastMoves then
        input.movementController:SetNumTicksToStartAccelerating(0)
        input.movementController:SetAccelerationMagnitudeFactor(5)
    end
    return input
end

function Arcade:BuildInputs()
    if self.inputs then return self.inputs end
    local game = self
    if self.Move then
        self.inputs = {
            FocusInput(self, MOVEMENT_CONTROLLER_DIRECTION_VERTICAL, 0, 1),
            FocusInput(self, MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL, 1, 0),
        }
    elseif self.ReadStick then
        self.inputs = { { UpdateDirectionalInput = function() game:Safely(game.ReadStick) end } }
    else
        self.inputs = {}
    end
    return self.inputs
end

--------------------------------------------------
-- Loop
--------------------------------------------------
function Arcade:Tick()
    local now = GetFrameTimeMilliseconds()
    local step = self.lastMs and zo_min((now - self.lastMs) / 1000, MAX_STEP) or 0
    self.lastMs = now
    if step <= 0 then return end
    self:CheckInterrupt()
    if self.paused or self.state == STATE_OVER then return end
    self.time = self.time + step
    self:UpdatePops()
    if self.state == STATE_READY then
        if self.Idle then self:Idle(step) end
    elseif self.state == STATE_WAIT then
        if self.time >= self.resumeAt then
            local after = self.after
            self.after = nil
            self.state = STATE_PLAYING
            if after then after() end
            self:Refresh()
        end
    else
        self:Advance(step)
    end
end

--------------------------------------------------
-- Buttons
--------------------------------------------------
function Arcade:BuildKeybinds()
    if self.keybinds then return end
    local game = self
    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        {
            name         = function()
                if game.paused then return "Keep Playing" end
                if game.state == STATE_OVER then return "Play Again" end
                if game.state == STATE_READY then return "Start" end
                return game.pressName or ""
            end,
            keybind      = "UI_SHORTCUT_PRIMARY",
            handlesKeyUp = game.Release ~= nil,
            visible      = function() return game.pressName ~= nil or not game:Running() or game.paused == true end,
            callback     = function(up) game:Primary(up == true) end,
        },
        {
            name     = game.secondaryName or "",
            keybind  = "UI_SHORTCUT_SECONDARY",
            visible  = function() return game.Secondary ~= nil and game:Running() and not game.paused end,
            callback = function() game:Secondary() end,
        },
        {
            name     = game.shoulderName or "",
            keybind  = "UI_SHORTCUT_LEFT_SHOULDER",
            visible  = function() return game.Shoulder ~= nil and game:Running() and not game.paused end,
            callback = function() game:Shoulder() end,
        },
        {
            name     = function() return game.paused and "Keep Playing" or "Pause" end,
            keybind  = "UI_SHORTCUT_TERTIARY",
            visible  = function() return game:Running() end,
            callback = function() game:SetPaused(not game.paused) end,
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

--------------------------------------------------
-- Scene
--------------------------------------------------
function Arcade:Scene()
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

function Arcade:OnShowing()
    GF:Use(self.frame)
    self.frame.title:SetText(ME:Accent(self.title))
    self.shownScore = nil
    self.lastMs = nil
    self.blocked = false
    self.stickX, self.stickY = 0, 0
    if self.ApplyAlliances then self:ApplyAlliances() end
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
    self:Restart()
    self.failed = false
    local inputs = self:BuildInputs()
    for i = 1, #inputs do DIRECTIONAL_INPUT:Activate(inputs[i], self.frame.panel) end
    local game = self
    EVENT_MANAGER:RegisterForUpdate(self.tickName, 0, function() game:Safely(game.Tick) end)
end

function Arcade:OnHidden()
    EVENT_MANAGER:UnregisterForUpdate(self.tickName)
    for i = 1, #self.inputs do DIRECTIONAL_INPUT:Deactivate(self.inputs[i]) end
    KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
    if self:Running() then self:SaveBest() end
    self.state = STATE_READY
    self.paused = false
    self.lastMs = nil
    self.after = nil
    if self.Clear then self:Clear() end
    self.moving = false
end

function Arcade:Play()
    if self.moving then return end
    self.moving = true
    self:Scene()
    SCENE_MANAGER:Push(self.sceneName)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function Arcade:SubmenuOption()
    local game = self
    return {
        type    = "submenu",
        name    = self.title,
        tooltip = function()
            return game:Description() .. "\n" .. ME:Bullets(game:RuleLines())
                .. "\n\n" .. ME:TipGood("Best score: " .. game:Best()) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
        end,
        options = {
            {
                type       = "button",
                name       = "Play",
                buttonText = "Play",
                tooltip    = function()
                    local lines = game:ControlLines()
                    lines[#lines + 1] = "Press " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " to pause"
                    lines[#lines + 1] = "Press " .. GF.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit"
                    return "Starts " .. game.title .. ".\n" .. ME:Bullets(lines)
                        .. "\n\nIt pauses by itself when a pop-up opens or your queue is ready."
                        .. "\n\n" .. ME:TipGood("Best score: " .. game:Best())
                end,
                func       = function() game:Play() end,
            },
        },
    }
end
