-- Move mode: push the group block or the crown warning around with the left stick.
local PGU = PixelGroupUlt
local SCENE = "PixelGroupUltMove"
local FAST, SLOW = 700, 60   -- UI units per second

local Mover = {}

-- Everything here works with the top left corner of the thing being moved.
local targets = {
    group = {
        get = function() return PGU.sv.x, PGU.sv.y end,
        set = function(x, y) PGU.SetPosition(x, y) end,
        size = function() return PGU.BlockSize(PGU.MAX) end,
        keep = function() return 60, 60 end,
    },
    warning = {
        get = function() return PGU.GetWarningPosition() end,
        set = function(x, y) PGU.SetWarningPosition(x, y) end,
        size = function() return PGU.WarningSize() end,
        keep = function() return PGU.WarningSize() end,
    },
}
Mover.target = targets.group
PGU.mover = Mover

-- An error in here would jam the sticks for the whole UI, so it is caught.
function Mover:UpdateDirectionalInput(dt)
    PGU.Try("Moving", self.Step, self, dt)
end

function Mover:Step(dt)
    -- The d-pad cannot be read by add-ons (IsKeyDown is private), so the right stick is the slow one.
    DIRECTIONAL_INPUT:Consume(ZO_DI_LEFT_STICK, ZO_DI_RIGHT_STICK, ZO_DI_DPAD)
    local dx, dy = GetGamepadLeftStickX(true), GetGamepadLeftStickY(true)
    local speed = FAST
    if dx == 0 and dy == 0 then
        dx, dy = GetGamepadRightStickX(true), GetGamepadRightStickY(true)
        speed = SLOW
    end
    if dx ~= 0 or dy ~= 0 then
        -- Exact position is kept apart from the saved whole number so slow pushes still add up.
        local kw, kh = self.target.keep()
        self.x = zo_clamp(self.x + dx * speed * dt, 0, zo_max(0, GuiRoot:GetWidth() - kw))
        self.y = zo_clamp(self.y - dy * speed * dt, 0, zo_max(0, GuiRoot:GetHeight() - kh))
        self.target.set(self.x, self.y)
    end
end

function Mover:Jump(x, y)
    self.x, self.y = x, y
    self.target.set(x, y)
end

function PGU.StartMoving(what)
    Mover.target = targets[what] or targets.group
    SCENE_MANAGER:Push(SCENE)
end

function PGU.InitMover()
    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)

    local keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "Save position",
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function()
                Mover.saved = true
                SCENE_MANAGER:HideCurrentScene()
            end,
        },
        {
            name = "Centre it",
            keybind = "UI_SHORTCUT_SECONDARY",
            callback = function()
                local w, h = Mover.target.size()
                Mover:Jump(zo_max(0, (GuiRoot:GetWidth() - w) / 2), zo_max(0, (GuiRoot:GetHeight() - h) / 2))
            end,
        },
        {
            name = "Cancel",
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() SCENE_MANAGER:HideCurrentScene() end,
        },
    }

    local function OnState(state)
        if state == SCENE_SHOWN then
            Mover.saved = false
            Mover.startX, Mover.startY = Mover.target.get()
            Mover.x, Mover.y = Mover.startX, Mover.startY
            PGU.SetPreview(true)
            KEYBIND_STRIP:RemoveDefaultExit()
            KEYBIND_STRIP:AddKeybindButtonGroup(keybinds)
            DIRECTIONAL_INPUT:Activate(Mover, PGU.root)
            Mover.active = true
        elseif state == SCENE_HIDING and Mover.active then
            Mover.active = false
            DIRECTIONAL_INPUT:Deactivate(Mover)
            KEYBIND_STRIP:RemoveKeybindButtonGroup(keybinds)
            KEYBIND_STRIP:RestoreDefaultExit()
            if not Mover.saved then Mover.target.set(Mover.startX, Mover.startY) end
        end
    end
    scene:RegisterCallback("StateChange", function(_, state) PGU.Try("Move mode", OnState, state) end)

    SLASH_COMMANDS["/pgumove"] = function() PGU.StartMoving("group") end
end
