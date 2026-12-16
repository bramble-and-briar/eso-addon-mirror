ArdysTether = ArdysTether or {}
local AT = ArdysTether

local floor = math.floor

-- Guard range warning: your Guard color up close, yellow (caution) from 9 m,
-- red (danger) from 12 m. Guard snaps at 15 m.
local CAUTION_CM = 900
local DANGER_CM  = 1200

-- Hue (0..1) to a fully saturated, fully bright colour
local function Spectrum(hue)
    local scaled = (hue % 1) * 6
    local sector = floor(scaled)
    local rise = scaled - sector
    local fall = 1 - rise
    if sector == 0 then return 1, rise, 0
    elseif sector == 1 then return fall, 1, 0
    elseif sector == 2 then return 0, 1, rise
    elseif sector == 3 then return 0, fall, 1
    elseif sector == 4 then return rise, 0, 1
    end
    return 1, 0, fall
end

-- spec = { colour = {r,g,b}, rainbow = bool, fade = bool }
-- position (0..1) along the beam, used for the rainbow sweep
function AT.BeamColour(spec, distanceCm, position, nowMs)
    local alpha = AT.sv.alpha

    if spec.rainbow then
        local r, g, b = Spectrum(nowMs / 4000 - position * 0.6)
        return r, g, b, alpha
    end

    local base = spec.colour
    local r, g, b = base[1], base[2], base[3]

    if spec.fade then
        if distanceCm >= DANGER_CM then
            r, g, b = 1, 0, 0 -- red
        elseif distanceCm >= CAUTION_CM then
            r, g, b = 1, 1, 0 -- yellow
        end
    end

    return r, g, b, alpha
end
