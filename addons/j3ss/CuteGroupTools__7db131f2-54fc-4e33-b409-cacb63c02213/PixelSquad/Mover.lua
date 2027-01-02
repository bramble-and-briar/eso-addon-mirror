-- Move mode for a controller: its own screen, so the sticks move the frames and not your character.
local PS = PixelSquad
local NAME = "PixelSquadMove"
local Mover = {}
PS.Mover = Mover

local function Nudge(x, y)
    PS.sv.x = zo_clamp(PS.sv.x + x, 0, zo_max(0, GuiRoot:GetWidth() - PS.window:GetWidth()))
    PS.sv.y = zo_clamp(PS.sv.y + y, 0, zo_max(0, GuiRoot:GetHeight() - PS.window:GetHeight()))
    PS.PlaceWindow()
end

local function Resize(percent)
    PS.sv.size = zo_clamp(zo_round(PS.sv.size * 50 + percent) / 50, 0.2, 10)
    PS.Rebuild()
    Nudge(0, 0)
end

local function Lengthen(amount)
    PS.sv.barWidth = zo_clamp(PS.sv.barWidth + amount, 40, 600)
    PS.Rebuild()
    Nudge(0, 0)
end

-- The further the stick is pushed, the faster it goes. A light push gives pixel by pixel control.
local function Speed(value, seconds)
    return value * zo_abs(value) * 900 * seconds + value * 40 * seconds
end

local function Steer(self, seconds)
    seconds = zo_min(seconds or 0, 0.05)
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    if x ~= 0 or y ~= 0 then Nudge(Speed(x, seconds), -Speed(y, seconds)) end

    -- D-pad: one step per press, then repeating while held.
    x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_DPAD)
    if x ~= 0 or y ~= 0 then
        self.held = (self.held or -1) + (self.held and seconds or 1)
        if self.held == 0 or self.held > 0.35 then Nudge(x > 0 and 1 or x < 0 and -1 or 0, y > 0 and -1 or y < 0 and 1 or 0) end
    else
        self.held = nil
    end

    -- Right stick: overall size, collected into whole percents.
    local _, size = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
    if size ~= 0 then
        self.sizing = (self.sizing or 0) + size * zo_abs(size) * 60 * seconds
        local whole = self.sizing > 0 and zo_floor(self.sizing) or zo_ceil(self.sizing)
        if whole ~= 0 then
            self.sizing = self.sizing - whole
            Resize(whole)
        end
    else
        self.sizing = 0
    end
end

function Mover:UpdateDirectionalInput(seconds) PS.Safe(Steer)(self, seconds) end

local function Button(name, keybind, callback, side)
    return { name = name, keybind = keybind, callback = PS.Safe(callback), alignment = side }
end

local function Build()
    local scene = ZO_Scene:New(NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    local buttons = {
        Button("Save", "UI_SHORTCUT_PRIMARY", function() Mover:Finish(true) end, KEYBIND_STRIP_ALIGN_LEFT),
        Button("Cancel", "UI_SHORTCUT_NEGATIVE", function() Mover:Finish(false) end, KEYBIND_STRIP_ALIGN_LEFT),
        Button("Centre", "UI_SHORTCUT_SECONDARY", function()
            PS.sv.x = (GuiRoot:GetWidth() - PS.window:GetWidth()) / 2
            Nudge(0, 0)
        end, KEYBIND_STRIP_ALIGN_LEFT),
        Button("Smaller", "UI_SHORTCUT_LEFT_SHOULDER", function() Resize(-1) end, KEYBIND_STRIP_ALIGN_RIGHT),
        Button("Bigger", "UI_SHORTCUT_RIGHT_SHOULDER", function() Resize(1) end, KEYBIND_STRIP_ALIGN_RIGHT),
        Button("Shorter bars", "UI_SHORTCUT_LEFT_TRIGGER", function() Lengthen(-4) end, KEYBIND_STRIP_ALIGN_RIGHT),
        Button("Longer bars", "UI_SHORTCUT_RIGHT_TRIGGER", function() Lengthen(4) end, KEYBIND_STRIP_ALIGN_RIGHT),
    }
    scene:RegisterCallback("StateChange", PS.Safe(function(_, state)
        if state == SCENE_SHOWING then
            Mover.active, Mover.held, Mover.sizing = true, nil, 0
            Mover.hadPreview = PS.preview
            PS.SetPreview(true)
            KEYBIND_STRIP:AddKeybindButtonGroup(buttons)
            DIRECTIONAL_INPUT:Activate(Mover, PS.window)
        elseif state == SCENE_HIDDEN and Mover.active then
            -- Also reached when something else closes the screen; that keeps what was set.
            Mover.active = false
            DIRECTIONAL_INPUT:Deactivate(Mover)
            KEYBIND_STRIP:RemoveKeybindButtonGroup(buttons)
            PS.sv.x, PS.sv.y = zo_round(PS.sv.x), zo_round(PS.sv.y)
            PS.SetPreview(Mover.hadPreview)
        end
    end))
    Mover.scene = scene
end

function Mover:Start()
    if not IsInGamepadPreferredMode() then
        -- Keyboard and mouse: unlock and drag instead.
        PS.sv.locked = false
        PS.SetPreview(true)
        SCENE_MANAGER:ShowBaseScene()
        return
    end
    if not self.scene then Build() end
    self.before = { x = PS.sv.x, y = PS.sv.y, size = PS.sv.size, barWidth = PS.sv.barWidth }
    SCENE_MANAGER:Show(NAME)
end

function Mover:Finish(keep)
    if not keep then
        for key, value in pairs(self.before) do PS.sv[key] = value end
        PS.Rebuild()
    end
    SCENE_MANAGER:ShowBaseScene()
end

function Mover:Status()
    return string.format("x %d  y %d  size %d%%", zo_round(PS.sv.x), zo_round(PS.sv.y), zo_round(PS.sv.size * 50))
end
