-- How fast the heart beats at a distance, and the shape of one beat. Numbers only: nothing here asks the game anything.
HeartbeatCompass = HeartbeatCompass or {}
local HC = HeartbeatCompass

HC.name = "HeartbeatCompass"
HC.version = "0.2.0"

local Beat = {}
HC.Beat = Beat

Beat.TOGETHER = 6      -- metres: you have reached each other
Beat.NEAR = 20         -- metres: close enough to count as keeping company
Beat.APART = 60        -- metres: far enough again for the chase to start over
Beat.SETTLE_AFTER = 5  -- seconds of company before the heart calms down

local SLOW, FAST, RESTING = 45, 150, 40   -- beats a minute
local SECOND_BEAT = 0.28                  -- where the softer second thump falls in a beat

local function Clamp(x, low, high)
    if x < low then return low elseif x > high then return high end
    return x
end
Beat.Clamp = Clamp

---0 at the edge of the range, 1 when together.
function Beat.Closeness(metres, range)
    return Clamp((range - metres) / (range - Beat.TOGETHER), 0, 1)
end

---Beats a minute. The last stretch quickens most.
function Beat.Rate(closeness, settled)
    if settled then return RESTING end
    return SLOW + (FAST - SLOW) * closeness ^ 1.5
end

local function Thump(since)
    if since < 0 then return 0 end
    if since < 0.07 then return since / 0.07 end
    local left = 1 - (since - 0.07) / 0.24
    if left < 0 then return 0 end
    return left * left
end

---How swollen the heart is, 0 to 1, at a point (0 to 1) of its beat: a strong thump, then a softer one.
function Beat.Swell(phase)
    return Clamp(Thump(phase) + 0.6 * Thump(phase - SECOND_BEAT), 0, 1)
end

---Move the beat on by some seconds. Returns the new phase and which thump began: 1 strong, 2 soft, or nil.
function Beat.Step(phase, seconds, rate)
    local new = phase + seconds * rate / 60
    if new >= 1 then return new % 1, 1 end
    if phase < SECOND_BEAT and new >= SECOND_BEAT then return new, 2 end
    return new, nil
end

---Where something lies as seen by the camera, in radians: 0 ahead, positive to the right, at most pi either way.
---The world's x grows to the east and z to the south; the camera's heading grows anticlockwise from north.
function Beat.Bearing(dx, dz, heading)
    local angle = heading - math.atan2(-dx, -dz)
    return (angle + math.pi) % (2 * math.pi) - math.pi
end
