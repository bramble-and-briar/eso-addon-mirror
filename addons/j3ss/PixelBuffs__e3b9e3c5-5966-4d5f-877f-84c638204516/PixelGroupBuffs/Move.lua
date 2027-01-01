-- Move with the right stick while the settings menu is open.
-- It only reads the stick. It never takes over controls, buttons or screens,
-- so it cannot get in the way of the game or other add-ons.
local PGB = PixelGroupBuffs
local Panels = PGB.Panels
local Move = { on = false }
PGB.Move = Move

local SPEED = 800       -- screen units a second with the stick fully pushed
local IGNORE = 0.15     -- a resting stick is never perfectly still

local function Save()
    local sv = PGB.sv
    local saved = { sv = sv, x = sv.x, y = sv.y, panels = {} }
    for i, cfg in ipairs(sv.panels) do
        saved.panels[i] = { own = cfg.own, x = cfg.x, y = cfg.y }
    end
    return saved
end

function Move:Start()
    if self.on then return end
    self.on, self.last, self.saved = true, nil, Save()
    Panels:SetMoving(true)
end

-- What you moved is already saved; this only stops listening to the stick.
function Move:Stop()
    if not self.on then return end
    self.on = false
    Panels:SetMoving(false)
end

function Move:CanUndo()
    return self.saved ~= nil and self.saved.sv == PGB.sv
end

function Move:Undo()
    if not self:CanUndo() then return end
    local saved, sv = self.saved, PGB.sv
    sv.x, sv.y = saved.x, saved.y
    for i, cfg in ipairs(sv.panels) do
        cfg.own, cfg.x, cfg.y = saved.panels[i].own, saved.panels[i].x, saved.panels[i].y
    end
    Panels:Refresh()
end

function Move:Frame(now)
    if not self.on then return end
    local seconds = math.min(0.1, now - (self.last or now)) -- a hitch must not fling the panels
    self.last = now
    local x, y = GetGamepadRightStickX(true) or 0, GetGamepadRightStickY(true) or 0
    local push = math.min(1, math.sqrt(x * x + y * y))
    if push < IGNORE or seconds <= 0 then return end
    -- A light push moves slowly, a full push moves fast.
    Panels:MoveBy(PGB.editing, x * push * SPEED * seconds, -y * push * SPEED * seconds)
end
