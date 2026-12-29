-- Pixel Ult Border: palettes, shapes, animations and ready-made looks
PixelUltBorder = PixelUltBorder or {}
local P = PixelUltBorder

local floor, abs, sin, cos, pi = math.floor, math.abs, math.sin, math.cos, math.pi
local max, min, sqrt = math.max, math.min, math.sqrt
local TAU = pi * 2
local function frac(x) return x - floor(x) end
P.frac = frac

---------------------------------------------------------------------------
-- Palettes (hex colours, blended in a loop)
---------------------------------------------------------------------------
P.CUSTOM = "My colours"
P.paletteOrder = {
    "Rainbow", "Pastel rainbow", "Neon", "Fire", "Ice", "Toxic", "Galaxy", "Sunset", "Ocean",
    "Gold", "Blood", "Cotton candy", "Sakura", "Storm", "Slime", "White", P.CUSTOM,
}
P.palettes = {
    ["Rainbow"]        = { "FF2020", "FF9A00", "FFF000", "28E838", "18C8FF", "4048FF", "C030FF" },
    ["Pastel rainbow"] = { "FF9AA8", "FFD0A0", "FFF6A8", "B0F4B8", "A8E0FF", "C0B8FF", "F4B0F0" },
    ["Neon"]           = { "FF00A0", "00F0FF", "B8FF00", "9A20FF" },
    ["Fire"]           = { "FFF090", "FFB000", "FF5A00", "D01800", "FF5A00", "FFB000" },
    ["Ice"]            = { "FFFFFF", "A8F0FF", "40B0FF", "2060E0", "40B0FF", "A8F0FF" },
    ["Toxic"]          = { "D8FF20", "60F020", "109830", "60F020" },
    ["Galaxy"]         = { "2818A0", "8030F0", "FF60D0", "FFFFFF", "60A0FF" },
    ["Sunset"]         = { "FFD860", "FF8840", "FF4878", "9038C0", "FF4878", "FF8840" },
    ["Ocean"]          = { "083888", "1080D0", "20D8D0", "C0FFF0", "20D8D0", "1080D0" },
    ["Gold"]           = { "FFF8C0", "FFD030", "C88008", "FFD030" },
    ["Blood"]          = { "FF3030", "A00010", "480008", "A00010" },
    ["Cotton candy"]   = { "FF90D0", "FFD0F0", "90D8FF", "FFD0F0" },
    ["Sakura"]         = { "FFFFFF", "FFC0D8", "FF78A8", "FFC0D8" },
    ["Storm"]          = { "FFFFFF", "A0C0FF", "6050FF", "F0F060" },
    ["Slime"]          = { "40FF90", "A0FFD0", "20C070" },
    ["White"]          = { "FFFFFF", "D0D0E0" },
}

local LUT = 96
P.LUT = LUT
local function hex(h)
    return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end

-- Copies a theme into the look's own colours, so every one can be edited on the wheel
P.MAX_COLOURS = 7
function P.LoadTheme(look, name)
    look.palette = name
    local pal = P.palettes[name]
    if not pal then return look end
    look.colours = #pal
    for i = 1, P.MAX_COLOURS do look["c" .. i] = { hex(pal[(i - 1) % #pal + 1]) } end
    return look
end

-- Fills three flat arrays so the per-frame code never creates garbage
function P.BuildLUT(look, R, G, B)
    local cols, n = {}, look.colours
    for i = 1, n do cols[i] = look["c" .. i] end
    for i = 1, LUT do
        local u = (i - 1) / LUT * n
        local a = floor(u)
        local f = u - a
        if look.chunky then f = f < 0.5 and 0 or 1 end
        local x, y = cols[a % n + 1], cols[(a + 1) % n + 1]
        R[i] = x[1] + (y[1] - x[1]) * f
        G[i] = x[2] + (y[2] - x[2]) * f
        B[i] = x[3] + (y[3] - x[3]) * f
    end
end

---------------------------------------------------------------------------
-- Shapes. Closed outlines, 1 = half the icon, y points down, clockwise from
-- the top middle.
---------------------------------------------------------------------------
P.shapeOrder = {
    "Square", "Stepped square", "Notched square", "Castle", "Spiked square", "Zigzag square", "Stitched square",
    "Side bars", "Top and bottom", "Middle bars", "Rounded", "Circle", "Octagon", "Diamond", "Hexagon", "Heart", "Star", "Crown", "Cat ears", "Corners", "Dotted",
}

local function cut(c)
    return { { 0, -1 }, { 1 - c, -1 }, { 1, -1 + c }, { 1, 1 - c }, { 1 - c, 1 }, { -1 + c, 1 }, { -1, 1 - c }, { -1, -1 + c }, { -1 + c, -1 } }
end
local SQUARE = { { 0, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }
local function curve(n, fn)
    local t = {}
    for i = 0, n - 1 do local x, y = fn(i / n * TAU) t[#t + 1] = { x, y } end
    return t
end
local star = {}
for i = 0, 9 do
    local r = i % 2 == 0 and 1.95 or 1.18
    local a = i / 10 * TAU
    star[#star + 1] = { sin(a) * r, -cos(a) * r }
end
-- Builds a square whose four sides all bulge by off(u), u = -1 to 1 along the side
local function sided(us, off)
    local t = {}
    local function add(side, u)
        local x, y = u, -1 - off(u)
        for _ = 1, side do x, y = -y, x end
        t[#t + 1] = { x, y }
    end
    for _, u in ipairs(us) do if u >= 0 then add(0, u) end end
    for side = 1, 3 do for _, u in ipairs(us) do add(side, u) end end
    for _, u in ipairs(us) do if u < 0 then add(0, u) end end
    return t
end
local teeth = {}
for i = -4, 4 do teeth[#teeth + 1] = i / 4 end
P.shapes = {
    ["Stepped square"]  = { { 0, -1.12 }, { 0.6, -1.12 }, { 0.6, -0.96 }, { 0.82, -0.96 }, { 0.82, -0.82 }, { 0.96, -0.82 }, { 0.96, -0.6 }, { 1.12, -0.6 },
        { 1.12, 0.6 }, { 0.96, 0.6 }, { 0.96, 0.82 }, { 0.82, 0.82 }, { 0.82, 0.96 }, { 0.6, 0.96 }, { 0.6, 1.12 },
        { -0.6, 1.12 }, { -0.6, 0.96 }, { -0.82, 0.96 }, { -0.82, 0.82 }, { -0.96, 0.82 }, { -0.96, 0.6 }, { -1.12, 0.6 },
        { -1.12, -0.6 }, { -0.96, -0.6 }, { -0.96, -0.82 }, { -0.82, -0.82 }, { -0.82, -0.96 }, { -0.6, -0.96 }, { -0.6, -1.12 } },
    ["Notched square"]  = sided({ -1.2, -0.3, -0.299, 0, 0.299, 0.3, 1.2 }, function(u) return abs(u) < 0.3 and 0 or 0.2 end),
    ["Castle"]          = sided({ -1, -0.72, -0.719, -0.43, -0.429, -0.14, -0.139, 0, 0.139, 0.14, 0.429, 0.43, 0.719, 0.72, 1 },
        function(u) local a = abs(u) return (a < 0.14 or (a >= 0.43 and a < 0.72)) and 0.28 or 0 end),
    ["Spiked square"]   = sided({ -1, -0.25, 0, 0.25, 1 }, function(u) return u == 0 and 0.55 or 0 end),
    ["Zigzag square"]   = sided(teeth, function(u) return abs(floor(u * 4 + 0.5)) % 2 == 1 and 0.34 or 0 end),
    ["Stitched square"] = SQUARE,
    ["Side bars"]       = SQUARE,
    ["Top and bottom"]  = SQUARE,
    ["Middle bars"]     = SQUARE,
    ["Square"]   = SQUARE,
    ["Rounded"]  = cut(0.24),
    ["Circle"]   = curve(72, function(a) return sin(a) * 1.28, -cos(a) * 1.28 end),
    ["Octagon"]  = (function() local t = cut(0.586) for _, v in ipairs(t) do v[1], v[2] = v[1] * 1.2, v[2] * 1.2 end return t end)(),
    ["Diamond"]  = { { 0, -1.75 }, { 1.75, 0 }, { 0, 1.75 }, { -1.75, 0 } },
    ["Hexagon"]  = { { 0, -1.55 }, { 1.34, -0.78 }, { 1.34, 0.78 }, { 0, 1.55 }, { -1.34, 0.78 }, { -1.34, -0.78 } },
    ["Heart"]    = curve(96, function(a)
        local s = sin(a)
        return 1.6 * s * s * s, -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) / 16 * 1.75 - 0.05
    end),
    ["Star"]     = star,
    ["Crown"]    = { { 0, -1.85 }, { 0.5, -1.15 }, { 1, -1.75 }, { 1, 1 }, { -1, 1 }, { -1, -1.75 }, { -0.5, -1.15 } },
    ["Cat ears"] = { { 0, -1 }, { 0.3, -1 }, { 0.9, -1.75 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 }, { -0.9, -1.75 }, { -0.3, -1 } },
    ["Corners"]  = SQUARE,
    ["Dotted"]   = SQUARE,
}

-- These push their pixels straight out from the nearest side
local boxy = {}
for i, n in ipairs(P.shapeOrder) do if i <= 11 then boxy[n] = true end end
boxy["Corners"], boxy["Dotted"] = true, true

local MAX_BLOCKS = 360
P.MAX_BLOCKS = MAX_BLOCKS

-- Turns a shape into grid-snapped pixel blocks. Returns the block count.
-- out.x, out.y   centre offset      out.p   0-1 position along the outline
-- out.nx, out.ny outward direction  out.ring, out.outer
function P.BuildBlocks(look, slot, k, out)
    local pts = P.shapes[look.shape] or SQUARE
    local size = max(1, floor(look.size * k + 0.5))
    local used, n = {}, 0
    out.size = size
    local rings = look.rings
    out.n0 = 1
    for ring = 1, rings do
        local half = slot * k / 2 + look.gap * k + (ring - 0.5) * size + (ring - 1) * look.ringGap * size
        -- outline length
        local total, m = 0, #pts
        for i = 1, m do
            local a, b = pts[i], pts[i % m + 1]
            total = total + sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
        end
        if ring > 1 and n + total * half / size > MAX_BLOCKS then break end
        local step = size / half / 5
        local walked, first = 0, n
        for i = 1, m do
            local a, b = pts[i], pts[i % m + 1]
            local dx, dy = b[1] - a[1], b[2] - a[2]
            local len = sqrt(dx * dx + dy * dy)
            local steps = len > 1e-6 and max(1, floor(len / step + 0.5)) or 0
            for s = 0, steps - 1 do
                local f = s / steps
                local gx = floor((a[1] + dx * f) * half / size + 0.5)
                local gy = floor((a[2] + dy * f) * half / size + 0.5)
                local key = gx * 4096 + gy
                if not used[key] and n < MAX_BLOCKS then
                    used[key] = true
                    local keep, boxNormal = true, false
                    if look.shape == "Corners" then
                        keep = abs(a[1] + dx * f) > 0.5 and abs(a[2] + dy * f) > 0.5
                    elseif look.shape == "Dotted" then
                        keep = (gx + gy) % 2 == 0
                    elseif boxy[look.shape] then
                        local u, v = abs(a[1] + dx * f), abs(a[2] + dy * f)
                        if look.shape == "Side bars" then keep = u > 0.999 and v < 0.85
                        elseif look.shape == "Top and bottom" then keep = v > 0.999 and u < 0.85
                        elseif look.shape == "Middle bars" then keep = min(u, v) < 0.5
                        elseif look.shape == "Stitched square" then keep = frac((min(u, v) + 0.18) / 0.72) < 0.5 end
                    end
                    if keep and boxy[look.shape] then
                        boxNormal = true
                    end
                    if keep then
                        n = n + 1
                        local x, y = gx * size, gy * size
                        out.x[n], out.y[n] = x, y
                        if boxNormal then
                            local side = abs(x) > abs(y)
                            out.nx[n] = side and (x > 0 and 1 or -1) or 0
                            out.ny[n] = side and 0 or (y > 0 and 1 or -1)
                        else
                            out.nx[n], out.ny[n] = dy / len, -dx / len
                        end
                        out.p[n] = (walked + len * f) / total
                        out.ring[n] = ring
                    end
                end
            end
            walked = walked + len
        end
        if ring == 1 then out.n0 = max(1, n - first) end
        out.outer = ring
    end
    out.half = slot * k / 2 + (look.gap + rings * look.size + (rings - 1) * look.ringGap * look.size) * k
    out.n = n
    return n
end

---------------------------------------------------------------------------
-- Animations: fn(p, s, i) -> brightness 0-1, colour shift, outward push
-- p is the direction-adjusted position. s holds phase, count, tail, rnd,
-- yn (height -1 top to 1 bottom), n0, snake state.
---------------------------------------------------------------------------
P.styleOrder = { "Flow", "Comet", "Snake", "Marching ants", "Arcade bulbs", "Scanner", "Fill up", "Sparkle", "Fire", "Lightning", "Equalizer", "Ripple", "Pixel rain",
    "Crossing comets", "Side to side", "Corner chase", "Corners meet", "Middle out", "Checkerboard", "Shine sweep",
    "Ring tunnel", "Vortex", "Stacker", "Dot muncher", "Rising tide", "Code", "Glitch", "Quarter turn",
    "Side punch", "Squeeze box", "Corner punch", "Shatter", "Building blocks", "Teeth", "Radar",
}

local function hash(a, b)
    return frac(sin(a * 12.9898 + b * 78.233) * 43758.5453)
end

P.styles = {
    ["Flow"] = function() return 1, 0, 0 end,

    ["Comet"] = function(p, s)
        local u = frac(s.count * (p - s.phase))
        local start = 1 - s.tail
        if u < start then return 0, 0, 0 end
        local a = (u - start) / s.tail
        return a * (0.45 + 0.55 * a), 0, 0
    end,

    ["Snake"] = function(p, s)
        local back = frac(s.head - p)
        if back < 0.5 / s.n0 or 1 - back < 0.5 / s.n0 then return 1, 0, 0 end
        if back < s.snakeLen then return 0.85 - 0.35 * back / s.snakeLen, 0, 0 end
        local d = abs(p - s.apple)
        if min(d, 1 - d) < 0.6 / s.n0 then return 2, 0, 0 end      -- 2 = the snack
        return 0, 0, 0
    end,

    ["Marching ants"] = function(p, s)
        return frac((p - s.phase * 0.35) * s.count * 4) < 0.55 and 1 or 0, 0, 0
    end,

    ["Arcade bulbs"] = function(p, s)
        return (floor(p * s.n0 + 0.5) + floor(s.phase * 6)) % 3 == 0 and 1 or 0.18, 0, 0
    end,

    ["Scanner"] = function(p, s)
        local q = p < 0.5 and p * 2 or (1 - p) * 2
        local f = frac(s.phase * 0.7) * 2
        local pos = f < 1 and f or 2 - f
        local a = 1 - abs(q - pos) / max(0.08, s.tail * 0.6)
        return a > 0 and a or 0, 0, 0
    end,

    ["Fill up"] = function(p, s)
        local f = frac(s.phase * 0.6) * 1.35
        if f > 1 then return 1 - (f - 1) * 2, 0, 0 end
        return p <= f and 1 or 0, 0, 0
    end,

    ["Sparkle"] = function(p, s, i)
        local v = sin((s.phase * 1.4 + s.rnd[i]) * TAU)
        return v > 0 and v * v or 0, s.rnd[i] * 0.3, 0
    end,

    ["Fire"] = function(p, s, i)
        local r = s.rnd[i]
        local n = 0.5 + 0.28 * sin((s.phase * 5 + r) * TAU) + 0.22 * sin((s.phase * 3.1 + p * 9) * TAU)
        local up = 1 - (s.yn[i] + 1) / 2
        return 0.55 + 0.45 * n, n * 0.25, n * (0.5 + 2.6 * up)
    end,

    ["Lightning"] = function(p, s, i)
        local tick = floor(s.phase * 14)
        local h = hash(i, tick)
        local bolt = hash(tick, 7)
        local d = abs(p - bolt)
        if min(d, 1 - d) < s.tail * 0.35 then return 1, h * 0.4, (h - 0.3) * 2.6 end
        return h > 0.72 and 0.55 or 0.1, 0, 0
    end,

    ["Equalizer"] = function(p, s)
        local bar = floor(p * s.count * 8)
        local v = abs(sin((s.phase * 1.3 + hash(bar, 3)) * TAU) * (0.55 + 0.45 * sin(s.phase * 4 + bar)))
        return 0.45 + 0.55 * v, 0, v * 4
    end,

    ["Ripple"] = function(p, s)
        local v = 0.5 + 0.5 * sin((p - s.phase * 0.6) * s.count * 2 * TAU)
        return 0.3 + 0.7 * v, 0, v * 1.8
    end,

    -- square effects. s.side 0-3 = top, right, bottom, left; s.along -1 to 1 on
    -- that side; s.ring = ring number; s.rings = ring count
    ["Crossing comets"] = function(p, s)
        local a = frac(p - s.phase)
        local b = frac(-p - s.phase)
        local m = max(a, b)
        local start = 1 - s.tail * 0.6
        return m > start and (m - start) / (1 - start) or 0, a > b and 0 or 0.5, 0
    end,

    ["Side to side"] = function(_, s, i)
        local d = (s.phase * 3 - s.side[i]) % 4
        return d < 1 and 1 or max(0, 1 - (d - 1) / (s.tail * 2)), 0, 0
    end,

    ["Corner chase"] = function(_, s, i)
        local near = max(0, 1 - (1 - abs(s.along[i])) / (0.25 + s.tail))
        local corner = s.xn[i] > 0 and (s.yn[i] < 0 and 0 or 1) or (s.yn[i] > 0 and 2 or 3)
        local d = (s.phase * 3 - corner) % 4
        return near * max(0, 1 - d / 2), 0, 0
    end,

    ["Corners meet"] = function(_, s, i)
        local f = 0.5 - 0.5 * cos(s.phase * TAU)
        return 1 - abs(s.along[i]) <= f and 1 or 0, 0, 0
    end,

    ["Middle out"] = function(_, s, i)
        local f = frac(s.phase) * 1.5
        local d = f - abs(s.along[i])
        return d >= 0 and max(0, 1 - d / (0.4 + s.tail)) or 0, 0, 0
    end,

    ["Checkerboard"] = function(p, s, i)
        local cell = floor(p * s.count * 8) + s.ring[i] + floor(s.phase * 3)
        return cell % 2 == 0 and 1 or 0, 0, 0
    end,

    ["Shine sweep"] = function(_, s, i)
        local f = frac(s.phase * 0.7) * 3.6 - 1.8
        local d = abs((s.xn[i] + s.yn[i]) * 0.7 - f) / (0.15 + s.tail * 0.7)
        return 0.25 + 0.75 * max(0, 1 - d), 0, 0
    end,

    ["Ring tunnel"] = function(_, s, i)
        local d = (s.phase * 4 - s.ring[i]) % max(2, s.rings)
        return max(0, 1 - d / max(1, s.rings - 0.5)), s.ring[i] * 0.12, 0
    end,

    ["Vortex"] = function(p, s, i)
        local u = frac(s.count * (p - s.phase) + s.ring[i] * 0.16)
        local start = 1 - s.tail
        return u > start and (u - start) / s.tail or 0, s.ring[i] * 0.08, 0
    end,

    ["Stacker"] = function(p, s)
        local t = s.phase * 0.5
        local blocks = 12
        local f = frac(t) * (blocks + 2)
        local done = floor(f)
        if done >= blocks then return floor(s.phase * 3) % 2 == 0 and 1 or 0.35, 0, 0 end
        if p < done / blocks then return 0.85, 0, 0 end
        local at = 1 - (f - done) * (1 - done / blocks)       -- the next piece slides in
        return p <= at and p > at - 1 / blocks and 1 or 0, 0, 0
    end,

    ["Dot muncher"] = function(p, s)
        local head = frac(s.phase)
        local back = frac(head - p)
        if back < 2.5 / s.n0 then
            return (back < 1 / s.n0 and floor(s.phase * 30) % 2 == 0) and 0.2 or 1, 0, 0
        end
        return p > head and floor(p * s.n0 + 0.5) % 4 == 0 and 2 or 0, 0, 0
    end,

    ["Rising tide"] = function(_, s, i)
        local level = 1 - (0.5 - 0.5 * cos(s.phase * 0.6 * TAU)) * 2.2
        local y = s.yn[i] + 0.09 * sin(s.xn[i] * 7 + s.phase * 14)
        if y < level then return 0, 0, 0 end
        return y - level < 0.16 and 1 or 0.6, (y - level) * 0.15, 0
    end,

    ["Code"] = function(p, s, i)
        local cell = floor(p * s.n0 / 2)
        return hash(cell + s.ring[i] * 31, floor(s.phase * 5 + s.ring[i] * 0.4)) > 0.5 and 1 or 0.08, 0, 0
    end,

    ["Glitch"] = function(_, s, i)
        local tick = floor(s.phase * 9)
        local band = floor((s.yn[i] + 1) * 4)
        local h = hash(band, tick)
        if h > 0.7 then return 1, 0.35, (hash(tick, band) - 0.4) * 4 end
        return 0.75, 0, 0
    end,

    ["Quarter turn"] = function(p, s)
        local q = floor(p * 4)
        local on = floor(s.phase * 3) % 2
        local f = frac(s.phase * 3)
        return q % 2 == on and 1 - f * 0.3 or f * 0.3, q * 0.25, 0
    end,

    ["Side punch"] = function(_, s, i)
        local d = (s.phase * 3 - s.side[i]) % 4
        local v = d < 1 and sin(d * pi) or 0
        return 0.5 + 0.5 * v, 0, v * 3.5
    end,

    ["Squeeze box"] = function(_, s, i)
        local v = sin(s.phase * 1.4 * TAU)
        if s.side[i] % 2 == 1 then v = -v end
        return 0.65 + 0.35 * v, 0, 1.2 + v * 1.6
    end,

    ["Corner punch"] = function(_, s, i)
        local near = max(0, (abs(s.along[i]) - 0.55) / 0.45)
        local v = abs(sin(s.phase * 1.2 * TAU))
        return 0.4 + 0.6 * near * v, near * 0.2, near * v * 3
    end,

    ["Shatter"] = function(_, s, i)
        local f = frac(s.phase * 0.6)
        if f < 0.35 then return 1, 0, 0 end
        local v = sin((f - 0.35) / 0.65 * pi)
        return 1 - 0.55 * v, s.rnd[i] * 0.3 * v, v * (1 + s.rnd[i] * 5)
    end,

    ["Building blocks"] = function(p, s)
        local f = frac(s.phase * 0.5) * 1.5
        local cell = hash(floor(p * 16), floor(s.phase * 0.5))
        if f > 1.2 then return max(0, 1 - (f - 1.2) / 0.3), 0, 0 end
        local d = f - cell
        if d < 0 then return 0, 0, 0 end
        return 1, 0, max(0, 1 - d * 7) * 5
    end,

    ["Teeth"] = function(p, s)
        local up = floor(p * s.count * 12 - s.phase * 3) % 2 == 0
        return up and 1 or 0.45, 0, up and 1.4 or 0
    end,

    ["Radar"] = function(_, s, i)
        local a = frac(s.phase * 0.8 - s.angle[i])
        return a < s.tail and 1 - a / s.tail or 0, 0, 0
    end,

    ["Pixel rain"] = function(p, s, i)
        local col = floor(s.xn[i] * 6)
        local u = frac(s.phase * 1.2 + hash(col, 5) - s.yn[i] * 0.5)
        return u < s.tail and 1 - u / s.tail or 0, 0, 0
    end,
}
P.pushStyles = { ["Fire"] = true, ["Lightning"] = true, ["Equalizer"] = true, ["Ripple"] = true, ["Glitch"] = true, ["Side punch"] = true,
    ["Squeeze box"] = true, ["Corner punch"] = true, ["Shatter"] = true, ["Building blocks"] = true, ["Teeth"] = true,
}

-- Second layer that plays outside the border
P.auraOrder = {
    "Off", "Echo squares out", "Echo squares in", "Pulsing frames", "Blinking frames", "Orbiting cubes", "Two-way cubes",
    "Corner cubes", "Corner cubes fly out", "Cube equalizer", "Cube rain", "Square trail",
}
P.style2Order = { "Off" }
for i, n in ipairs(P.styleOrder) do P.style2Order[i + 1] = n end

---------------------------------------------------------------------------
-- 3x5 pixel letters
---------------------------------------------------------------------------
P.glyphs = {
    A = "010101111101101", B = "110101110101110", D = "110101101101110", E = "111100110100111",
    G = "011100101101011", I = "111010010010111", K = "101101110101101", L = "100100100100111",
    M = "101111111101101", N = "110101101101101", O = "111101101101111", P = "110101110100100",
    R = "110101110101101", S = "011100010001110", T = "111010010010010", U = "101101101101111",
    W = "101101111111101", X = "101101010101101", Y = "101101010010010", H = "101101111101101",
    C = "011100100100011", F = "111100110100100",
    ["0"] = "111101101101111", ["1"] = "010110010010111", ["2"] = "110001010100111", ["3"] = "110001010001110",
    ["4"] = "101101111001001", ["5"] = "111100110001110", ["6"] = "011100111101111", ["7"] = "111001010010010",
    ["8"] = "111101111101111", ["9"] = "111101111001110", ["%"] = "101001010100101", ["!"] = "010010010000010",
}
P.wordOrder = { "Off", "READY!", "ULT!", "BOOM!", "GO GO!", "NUKE!", "PRESS IT!", "WIPE EM!", "RAWR!", "UWU!" }

---------------------------------------------------------------------------
-- Looks
---------------------------------------------------------------------------
P.base = {
    shape = "Square", size = 4, rings = 2, gap = 2, outline = true,
    style = "Flow", speed = 4, dir = "Clockwise", count = 2, tail = 45, unlit = 10, style2 = "Off", ringGap = 0,
    aura = "Off", auraCount = 3, auraSpeed = 4, auraReach = 50, auraOpacity = 70, auraMatch = true, auraC = { 1, 1, 1 },
    palette = "Rainbow", chunky = false, spread = 1, colourSpeed = 4,
    -- parts either follow the border or use their own wheel colour
    glowMatch = true, glowC = { 0.4, 0.8, 1 }, sparkMatch = true, sparkC = { 1, 0.9, 0.4 },
    burstMatch = true, burstC = { 1, 1, 1 }, wordMatch = true, wordC = { 1, 1, 1 },
    unlitMatch = true, unlitC = { 0.35, 0.35, 0.45 },
    outlineC = { 0, 0, 0 }, snackC = { 1, 1, 1 },
    pulse = "Breathe", pulseSpeed = 8, pulseDim = 35, pulseGrow = 0,
    glow = 45, sparks = 0, sparkDir = "Up", burst = true, castBurst = true,
    word = "Off", wordBelow = false, wordHop = true, opacity = 100,
}
P.LoadTheme(P.base, "Rainbow")
P.presetOrder = {
    "Rainbow Pulse", "Rainbow Chase", "Dragon Fire", "Frostbite", "Thunderstruck", "Hungry Snake",
    "Arcade Night", "Heartbeat", "Kitty Mode", "Golden Emperor", "Galaxy Star", "Vampire",
    "Toxic Rain", "Bass Drop", "Cotton Candy", "Sniper Lock",
    "Sonar", "Black Hole", "Cube Orbit", "Castle Siege", "Shattered", "Hacker", "Glitched Out", "Tetra Stack",
    "Hypno Squares", "Piston", "Jaws", "Tidal Box", "Checkmate", "Corner Kick", "Dot Muncher", "Stitches",
    "Crossfire", "Boom Box", "Spike Trap", "Shiny Card",
}
P.presets = {
    ["Rainbow Pulse"]  = { spread = 1, pulse = "Breathe", pulseDim = 50, pulseGrow = 8, glow = 60 },
    ["Rainbow Chase"]  = { style = "Comet", count = 2, tail = 80, speed = 5, dir = "Rings alternate", pulse = "Off", glow = 55 },
    ["Dragon Fire"]    = { style = "Fire", palette = "Fire", speed = 3, pulse = "Off", sparks = 14, glow = 70, spread = 2, size = 4, rings = 2 },
    ["Frostbite"]      = { style = "Sparkle", palette = "Ice", shape = "Hexagon", unlit = 35, sparks = 8, sparkDir = "Down", pulse = "Breathe", pulseDim = 20 },
    ["Thunderstruck"]  = { style = "Lightning", palette = "Storm", speed = 5, tail = 60, pulse = "Off", glow = 75, sparks = 6, sparkDir = "Outward" },
    ["Hungry Snake"]   = { style = "Snake", palette = "Slime", rings = 1, size = 6, speed = 4, spread = 0, colourSpeed = 1, unlit = 12, pulse = "Off", glow = 20 },
    ["Arcade Night"]   = { style = "Arcade bulbs", palette = "Neon", chunky = true, size = 5, rings = 2, spread = 2, pulse = "Off", word = "READY!" },
    ["Heartbeat"]      = { shape = "Heart", palette = "Sakura", spread = 0.5, pulse = "Heartbeat", pulseDim = 40, pulseGrow = 14, pulseSpeed = 10, sparks = 5 },
    ["Kitty Mode"]     = { shape = "Cat ears", palette = "Pastel rainbow", style = "Flow", spread = 1, pulse = "Breathe", pulseDim = 15, sparks = 5, word = "RAWR!", wordBelow = true },
    ["Golden Emperor"] = { shape = "Crown", palette = "Gold", style = "Ripple", count = 1, speed = 3, sparks = 8, glow = 65, pulse = "Off" },
    ["Galaxy Star"]    = { shape = "Star", palette = "Galaxy", style = "Flow", spread = 2, sparks = 12, sparkDir = "Outward", pulse = "Breathe", pulseDim = 25 },
    ["Vampire"]        = { shape = "Diamond", palette = "Blood", style = "Flow", spread = 2, pulse = "Heartbeat", pulseDim = 60, sparks = 8, sparkDir = "Down" },
    ["Toxic Rain"]     = { style = "Pixel rain", palette = "Toxic", tail = 60, unlit = 15, sparks = 8, sparkDir = "Down", pulse = "Off", rings = 3, size = 3 },
    ["Bass Drop"]      = { style = "Equalizer", palette = "Sunset", speed = 4, count = 2, pulse = "Off", spread = 1, rings = 2 },
    ["Cotton Candy"]   = { shape = "Circle", palette = "Cotton candy", style = "Marching ants", count = 2, unlit = 40, pulse = "Breathe", pulseDim = 20 },
    ["Sonar"]          = { palette = "Ocean", aura = "Echo squares out", auraCount = 3, auraReach = 70, pulseDim = 25 },
    ["Black Hole"]     = { palette = "Galaxy", style = "Vortex", rings = 3, count = 2, tail = 70, aura = "Echo squares in", auraCount = 4, pulse = "Off", auraReach = 70 },
    ["Cube Orbit"]     = { palette = "Neon", spread = 1, aura = "Two-way cubes", auraCount = 4, rings = 1, size = 5, auraReach = 30 },
    ["Castle Siege"]   = { shape = "Castle", palette = "Gold", style = "Shine sweep", aura = "Corner cubes", pulse = "Off", auraReach = 40 },
    ["Shattered"]      = { style = "Shatter", palette = "Ice", speed = 5, pulse = "Off", size = 5 },
    ["Hacker"]         = { style = "Code", palette = "Toxic", rings = 3, size = 4, pulse = "Off", aura = "Cube rain", auraCount = 6, glow = 60 },
    ["Glitched Out"]   = { style = "Glitch", palette = "Neon", chunky = true, pulse = "Off", spread = 2, aura = "Blinking frames", auraCount = 2, auraReach = 25 },
    ["Tetra Stack"]    = { style = "Stacker", palette = "Rainbow", chunky = true, size = 6, rings = 2, spread = 2, colourSpeed = 1, pulse = "Off" },
    ["Hypno Squares"]  = { style = "Ring tunnel", palette = "Cotton candy", rings = 4, size = 3, ringGap = 1, spread = 0, speed = 5, pulse = "Off", aura = "Echo squares out", auraCount = 2 },
    ["Piston"]         = { style = "Side punch", palette = "Sunset", size = 5, speed = 5, pulse = "Off" },
    ["Jaws"]           = { style = "Teeth", palette = "Blood", count = 2, speed = 5, pulse = "Off", glow = 65, spread = 2 },
    ["Tidal Box"]      = { style = "Rising tide", palette = "Ocean", rings = 3, unlit = 12, pulse = "Off" },
    ["Checkmate"]      = { style = "Checkerboard", palette = "White", size = 5, rings = 2, count = 2, speed = 3, pulse = "Off", outline = true },
    ["Corner Kick"]    = { style = "Corner chase", palette = "Slime", tail = 60, speed = 6, pulse = "Off", aura = "Corner cubes fly out", auraCount = 3 },
    ["Dot Muncher"]    = { style = "Dot muncher", palette = "Gold", rings = 1, size = 6, unlit = 15, spread = 0, colourSpeed = 0, pulse = "Off", glow = 25 },
    ["Stitches"]       = { shape = "Stitched square", palette = "Sakura", style = "Flow", spread = 2, pulse = "Breathe", pulseGrow = 8 },
    ["Crossfire"]      = { style = "Crossing comets", palette = "Fire", tail = 60, speed = 6, pulse = "Off", sparks = 8, sparkDir = "Outward" },
    ["Boom Box"]       = { style = "Squeeze box", palette = "Neon", pulse = "Off", aura = "Cube equalizer", auraCount = 6, speed = 4 },
    ["Spike Trap"]     = { shape = "Spiked square", palette = "Storm", style = "Middle out", tail = 60, unlit = 25, pulse = "Off", aura = "Pulsing frames", auraCount = 1 },
    ["Shiny Card"]     = { shape = "Stepped square", palette = "Pastel rainbow", style = "Shine sweep", spread = 2, pulse = "Off", rings = 2, sparks = 6 },
    ["Sniper Lock"]    = { shape = "Corners", palette = "Rainbow", spread = 0, rings = 2, pulse = "Breathe", pulseSpeed = 12, pulseGrow = 18, pulseDim = 30 },
}

local function copy(t)
    local r = {}
    for k, v in pairs(t) do r[k] = type(v) == "table" and copy(v) or v end
    return r
end
P.Copy = copy

function P.MakePreset(name)
    local look = copy(P.base)
    for k, v in pairs(P.presets[name] or {}) do look[k] = v end
    return P.LoadTheme(look, look.palette)
end

-- Brings looks saved by an older version up to date without losing their colours
function P.UpgradeLook(look, old)
    for k, v in pairs(P.base) do
        if look[k] == nil then look[k] = type(v) == "table" and copy(v) or v end
    end
    if old then
        if look.palette == P.CUSTOM then look.colours = 3 else P.LoadTheme(look, look.palette) end
    end
end

---------------------------------------------------------------------------
-- Ult building border: each entry gives a block's place in the fill, 0-1
---------------------------------------------------------------------------
P.buildOrder = {
    "Clockwise", "Anticlockwise", "Clockwise from corner", "Both sides up", "Both sides down", "Rising from the bottom",
    "Corners to middle", "Middle to corners", "Ten blocks", "Ring by ring", "Random pixels",
}
P.buildFills = {
    ["Clockwise"]              = function(p) return p end,
    ["Anticlockwise"]          = function(p) return frac(1 - p) end,
    ["Clockwise from corner"]  = function(p) return frac(p + 0.125) end,
    ["Both sides up"]          = function(p) return 1 - 2 * min(p, 1 - p) end,
    ["Both sides down"]        = function(p) return 2 * min(p, 1 - p) end,
    ["Rising from the bottom"] = function(_, s, i) return (1 - s.yn[i]) / 2 end,
    ["Corners to middle"]      = function(_, s, i) return 1 - abs(s.along[i]) end,
    ["Middle to corners"]      = function(_, s, i) return abs(s.along[i]) end,
    ["Ten blocks"]             = function(p)
        if frac(p * 10) < 0.2 then return 2 end        -- 2 = a gap that never lights
        return (floor(p * 10) + 1) / 10
    end,
    ["Ring by ring"]           = function(p, s, i) return (s.ring[i] - 1 + p) / s.rings end,
    ["Random pixels"]          = function(_, s, i) return s.rnd[i] end,
}

-- The building border borrows the ready look, then applies its own options
function P.MakeBuildLook(sv, base)
    local look = copy(base)
    if not sv.buildSame then
        look.shape, look.size, look.rings, look.gap = sv.buildShape, sv.buildSize, sv.buildRings, sv.buildGap
        look.ringGap = 0
    end
    look.word, look.aura, look.pulse, look.style, look.style2 = "Off", "Off", "Off", "Flow", "Off"
    look.sparks, look.glow, look.opacity = 0, sv.buildGlow, sv.buildOpacity
    return look
end

function P.RandomLook()
    local function pick(t) return t[math.random(#t)] end
    local look = copy(P.base)
    look.shape, look.style = pick(P.shapeOrder), pick(P.styleOrder)
    if math.random() < 0.6 then look.shape = P.shapeOrder[math.random(11)] end
    if math.random() < 0.25 then look.style2 = pick(P.styleOrder) end
    if math.random() < 0.5 then look.aura = pick(P.auraOrder) end
    look.auraCount, look.auraSpeed, look.auraReach = math.random(1, 6), math.random(2, 6), math.random(2, 8) * 10
    look.palette = P.paletteOrder[math.random(#P.paletteOrder - 1)]
    look.size, look.rings = math.random(3, 6), math.random(1, 3)
    look.speed, look.colourSpeed = math.random(2, 7), math.random(1, 7)
    look.count, look.tail, look.unlit = math.random(1, 4), math.random(3, 8) * 10, math.random(1, 4) * 10
    look.spread = math.random(0, 4) / 2
    look.dir = pick({ "Clockwise", "Anticlockwise", "Rings alternate" })
    look.chunky = math.random() < 0.3
    look.pulse = pick({ "Off", "Breathe", "Heartbeat" })
    look.pulseGrow = math.random(0, 3) * 5
    look.glow = math.random(2, 8) * 10
    look.sparks = math.random() < 0.6 and math.random(4, 16) or 0
    look.sparkDir = pick({ "Up", "Down", "Outward" })
    return P.LoadTheme(look, look.palette)
end
