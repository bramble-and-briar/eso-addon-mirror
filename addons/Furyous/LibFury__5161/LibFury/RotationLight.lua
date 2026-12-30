-- The rotation bar: was there a light attack before each skill, and if not, why. Fed with presses and with what the
-- game answers; it registers nothing itself.

local Rot = LibFury.Roles.Rotation

local LATE_MS = 700             -- a light attack's hit can come this long after the skill behind it
local SAME_MS = 150             -- hits this close together are one light attack
local Light = {}
Light.__index = Light

function Rot.NewLight() return setmetatable({ casts = {} }, Light) end

function Light:Press(now) self.pressed = now end

-- The hit or the miss belongs to the oldest cast that still waits for one, or else to the next cast.
function Light:Answer(what, now)
    if self.answeredAt and now - self.answeredAt < SAME_MS then return end
    self.answeredAt = now
    local waits = self.casts[1]
    if waits then
        waits.light = what
        table.remove(self.casts, 1)
    elseif self.pressed then
        self.answer = what
    end
end

-- A skill went off. mark.light becomes "hit", "noHit", "dropped", "notPressed", or nil while it isn't known yet.
function Light:Cast(mark, now)
    mark.light, mark.lightBy = self.answer, now + LATE_MS
    if not self.answer and not self.pressed then mark.light = "notPressed" end
    if not mark.light then self.casts[#self.casts + 1] = mark end
    self.pressed, self.answer = nil, nil
end

-- Pressed, but no answer came in time: the skill pushed it out.
function Light:Settle(now)
    while self.casts[1] and now > self.casts[1].lightBy do
        table.remove(self.casts, 1).light = "dropped"
    end
end
