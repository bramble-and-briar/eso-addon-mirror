-- Everything that moves. Runs every frame, but only touches bars on screen and
-- only changes what is different from the frame before.
local PGB = PixelGroupBuffs
local Effects = {}
PGB.Effects = Effects

local sin, max, min = math.sin, math.max, math.min
local MOTION = { off = 0, slow = 4, fast = 14 } -- pattern pixels a second
local SWEEP_EVERY, SWEEP_TIME = 3.2, 0.8
local POP_TIME = 0.45
local FRAME_STEP = 0.04 -- borders change 25 times a second, which still looks smooth

-- A soft rainbow. hue goes round once from 0 to 1.
local function Rainbow(hue)
    local turn = hue * 6.2832
    return 0.62 + 0.38 * sin(turn), 0.62 + 0.38 * sin(turn + 2.0944), 0.62 + 0.38 * sin(turn + 4.1888)
end

-- Full is green, half is yellow, nearly gone is red.
local function ByTime(fraction)
    if fraction > 0.5 then return 1 - (fraction - 0.5) * 1.3, 0.85, 0.3 end
    return 1, 0.22 + fraction * 1.26, 0.25 + fraction * 0.1
end

local function Color(panel, row, v, now, fraction, left)
    local c, mode = panel.cfg.color, v.colorMode
    local low = left and left <= v.warnAt
    local shade = low and v.flash and 0.72 + 0.28 * sin(now * 9) or 1
    if low and v.warnOn then
        c = v.warnColor
    elseif mode == "fade" then
        local d = panel.cfg.color2
        return c[1] * shade, c[2] * shade, c[3] * shade, d[1] * shade, d[2] * shade, d[3] * shade
    elseif mode == "time" then
        local r, g, b = ByTime(fraction)
        return r * shade, g * shade, b * shade
    elseif mode == "rainbow" then
        local r, g, b = Rainbow(now * 0.12 + row.index * 0.07)
        local r2, g2, b2 = Rainbow(now * 0.12 + row.index * 0.07 + 0.3)
        return r * shade, g * shade, b * shade, r2 * shade, g2 * shade, b2 * shade
    end
    return c[1] * shade, c[2] * shade, c[3] * shade
end

function Effects:Row(panel, row, v, now)
    local bar = row.bar
    if not row.on then
        bar:SetLength(0, 0)
        return
    end
    local left = row.endsAt and max(0, row.endsAt - now)
    local fraction = left and min(1, left / row.length) or 1
    local px = fraction * bar.steps
    if not v.smooth then px = math.ceil(px) end

    bar:SetLength(px, (now * MOTION[v.motion]) % 16)
    if not bar.shown then return end
    bar:SetColor(Color(panel, row, v, now, fraction, left))
    bar:Spark(v.spark and left and 0.75 + 0.2 * sin(now * 8 + row.index) or nil)

    local pop = v.pop and row.popAt and 1 - (now - row.popAt) / POP_TIME
    bar:Flash(pop and pop > 0 and 0.55 * pop * pop or nil)

    local sweep = v.sweep and ((now - row.index * 0.07) % SWEEP_EVERY) / SWEEP_TIME
    bar:Sweep(sweep and sweep < 1 and sweep or nil)
end

function Effects:Border(index, panel, v, now)
    if v.frameFx == "none" or now < (panel.nextBorder or 0) then return end
    panel.nextBorder = now + FRAME_STEP
    local r, g, b
    if v.frameFx == "rainbow" then
        r, g, b = Rainbow(now * 0.1 + index * 0.12)
    else
        local c, k = v.trimColor, 0.8 + 0.35 * sin(now * 2.2)
        r, g, b = min(1, c[1] * k), min(1, c[2] * k), min(1, c[3] * k)
    end
    panel.header:Tint(r, g, b)
    panel.box:Tint(r, g, b)
end

function Effects:Frame(now)
    local Panels = PGB.Panels
    if not Panels.shown then return end
    for index, panel in ipairs(Panels.list) do
        if panel.active and not panel.asleep then
            local v = panel.view
            for i = 1, panel.used or 0 do self:Row(panel, panel.rows[i], v, now) end
            self:Border(index, panel, v, now)
        end
    end
end
