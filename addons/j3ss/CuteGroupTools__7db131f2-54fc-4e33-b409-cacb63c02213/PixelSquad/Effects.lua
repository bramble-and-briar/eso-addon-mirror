-- What a ready ultimate looks like, and what happens when it is used.
-- Pieces are made once and reused. A piece only gets the calls it needs: size and visibility are skipped while unchanged.
local PS = PixelSquad
local sin, cos, PI = math.sin, math.cos, math.pi
local PATH = "PixelSquad/textures/"

-- file, number of pieces, and whether they sit behind the ult box
local KINDS = {
    sparkle = { "star", 4 }, orbit = { "dot", 4 }, bubbles = { "bubble", 4 }, sweep = { "white", 2 },
    flames = { "flame", 6 }, lightning = { "bolt", 3 }, rays = { "rays", 2, true }, rings = { "ringwave", 3, true },
    comet = { "dot", 6 }, hearts = { "heart", 4 }, vortex = { "dot", 6 }, confetti = { "white", 6 }, snow = { "dot", 6 },
    glitch = { "white", 2 },
    burst_flash = { "glow_round", 1 }, burst_wave = { "ringwave", 2 }, burst_stars = { "star", 8 },
    burst_confetti = { "white", 10 }, burst_bolts = { "bolt", 4 },
}

local function Get(ult, style)
    ult.fx = ult.fx or {}
    local set = ult.fx[style]
    if not set then
        local kind = KINDS[style]
        set = {}
        for i = 1, kind[2] do
            local tex = PS.Tex(ult.holder, kind[3] and 4 or 18, PATH .. kind[1] .. ".dds")
            tex:SetPixelRoundingEnabled(false)
            tex:SetHidden(true)
            set[i] = { tex = tex, parent = ult.holder, w = -1, h = -1, on = false }
        end
        ult.fx[style] = set
    end
    return set
end

local function Off(piece)
    if piece.on then
        piece.on = false
        piece.tex:SetHidden(true)
    end
end

-- x, y: the middle of the piece, from the top left of the ult box.
local function Show(piece, x, y, w, h, r, g, b, a)
    if a < 0.02 or w < 0.5 or h < 0.5 then return Off(piece) end
    local tex = piece.tex
    -- A size change under 5% cannot be seen on something this small and quick, so most frames only move the piece.
    local least = zo_max(0.3, piece.w * 0.05)
    if piece.w < 0 or zo_abs(w - piece.w) > least or zo_abs(h - piece.h) > least then
        piece.w, piece.h = w, h
        tex:SetDimensions(w, h)
    end
    PS.Move(tex, piece.parent, x - piece.w / 2, y - piece.h / 2)
    tex:SetColor(r, g, b, a)
    if not piece.on then
        piece.on = true
        tex:SetHidden(false)
    end
end

local function Scatter(n) return (sin(n * 12.9898) * 43758.5453) % 1 end   -- same number in, same spot out

-- A point on the edge of the box, 0 to 1 going round it clockwise.
local function OnEdge(t, w, h)
    local d = (t % 1) * 2 * (w + h)
    if d < w then return d, 0 end
    if d < w + h then return w, d - w end
    if d < 2 * w + h then return 2 * w + h - d, h end
    return 0, 2 * (w + h) - d
end

-- Bright colours all the way round, 0 to 1.
function PS.Rainbow(t)
    t = t * 2 * PI
    return 0.62 + 0.38 * cos(t), 0.62 + 0.38 * cos(t + 4.19), 0.62 + 0.38 * cos(t + 2.09)
end

-- Each effect: pieces, time, box width and height, unit size, colour, seed, ult
local Draw = {}

function Draw.sparkle(set, t, w, h, unit, c, seed)
    for i = 1, 4 do
        local p = t * 0.9 + i / 4
        local turn = zo_floor(p)
        local life = sin((p - turn) * PI)
        local size = unit * (0.18 + 0.34 * life)
        local x, y = OnEdge(i / 4 + turn * 0.38 + Scatter(turn * 7 + i * 3 + seed) * 0.2, w, h)
        Show(set[i], x, y, size, size, c[1], c[2], c[3], c[4] * life)
    end
end

function Draw.orbit(set, t, w, h, unit, c)
    for i = 1, 4 do
        local size = unit * (0.26 - i * 0.04)
        local x, y = OnEdge(t * 0.45 - (i - 1) * 0.045, w, h)
        Show(set[i], x, y, size, size, c[1], c[2], c[3], c[4] * (1.15 - i * 0.24))
    end
end

function Draw.comet(set, t, w, h, unit, c)
    for i = 1, 6 do
        local size = unit * (0.34 - i * 0.045)
        local x, y = OnEdge(t * 0.8 - (i - 1) * 0.03, w, h)
        local white = i == 1 and 0.7 or 0
        Show(set[i], x, y, size, size, c[1] + (1 - c[1]) * white, c[2] + (1 - c[2]) * white, c[3] + (1 - c[3]) * white, c[4] * (1.1 - i * 0.16))
    end
end

local function Rising(set, t, w, h, unit, c, seed, speed, small, sway)
    for i = 1, #set do
        local p = t * speed + i / #set
        local turn = zo_floor(p)
        local rise = p - turn
        local size = unit * (small + small * Scatter(turn + i * 5 + seed))
        local x = w * (0.12 + 0.76 * Scatter(turn * 3 + i + seed)) + sin(p * 9) * w * sway
        Show(set[i], x, h * (0.95 - 1.15 * rise), size, size, c[1], c[2], c[3], c[4] * zo_min(1, rise * 6, (1 - rise) * 2.5))
    end
end
function Draw.bubbles(set, t, w, h, unit, c, seed) Rising(set, t, w, h, unit, c, seed, 0.55, 0.16, 0.05) end
function Draw.hearts(set, t, w, h, unit, c, seed) Rising(set, t, w, h, unit, c, seed, 0.5, 0.2, 0.07) end

-- Hot at the bottom, turning red and shrinking as they lick up the box.
function Draw.flames(set, t, w, h, unit, c, seed)
    for i = 1, 6 do
        local p = t * 1.35 + i * 0.37
        local turn = zo_floor(p)
        local rise = p - turn
        local size = unit * (0.5 - 0.3 * rise) * (0.85 + 0.3 * Scatter(turn + i + seed))
        local x = w * ((i - 0.5) / 6 + (Scatter(turn * 5 + i) - 0.5) * 0.14)
        local deep = 1 + rise * rise * 5        -- the weaker colours fade first, so any colour burns deeper as it rises
        Show(set[i], x, h * (1.02 - 0.62 * rise), size * 0.8, size * 1.15,
            c[1] ^ deep, c[2] ^ deep, c[3] ^ deep, c[4] * zo_min(1, rise * 7, (1 - rise) * 2))
    end
end

-- A bolt snaps on, then fades. Each one waits its turn, so the box never strobes.
function Draw.lightning(set, t, w, h, unit, c, seed)
    for i = 1, 3 do
        local p = t * 0.85 + i / 3
        local turn = zo_floor(p)
        local life = zo_max(0, 1 - (p - turn) * 2)
        local piece = set[i]
        if life <= 0 then
            Off(piece)
        else
            if piece.turn ~= turn then
                piece.turn = turn
                local v = zo_floor(Scatter(turn * 3 + i + seed) * 4) / 4
                piece.tex:SetTextureCoords(v, v + 0.25, 0, 1)
                piece.side = Scatter(turn + i * 9 + seed)
            end
            Show(piece, w * (0.1 + 0.8 * piece.side), h * 0.5, unit * 0.62, h * 1.25, c[1], c[2], c[3], c[4] * zo_min(1, life * 1.8))
        end
    end
end

function Draw.rays(set, t, w, h, unit, c)
    local size = zo_max(w, h) * 2.1 * unit / zo_min(w, h)
    for i = 1, 2 do
        set[i].tex:SetTextureRotation(i == 1 and t * 0.7 or -t * 0.45, 0.5, 0.5)
        local s = i == 1 and size or size * 0.8
        Show(set[i], w / 2, h / 2, s, s, c[1], c[2], c[3], c[4] * (i == 1 and 0.75 or 0.45))
    end
end

function Draw.rings(set, t, w, h, unit, c)
    for i = 1, 3 do
        local p = (t * 0.55 + i / 3) % 1
        local s = 1.05 + p * 0.95 * unit / zo_min(w, h)
        Show(set[i], w / 2, h / 2, w * s, h * s, c[1], c[2], c[3], c[4] * (1 - p) * zo_min(1, p * 8))
    end
end

function Draw.vortex(set, t, w, h, unit, c)
    for i = 1, 6 do
        local p = (t * 0.5 + i / 6) % 1
        local reach, turn = (1 - p) * 0.85, p * 7 + i * 1.047
        local size = unit * (0.24 - 0.14 * p)
        Show(set[i], w / 2 + cos(turn) * w * reach, h / 2 + sin(turn) * h * reach, size, size, c[1], c[2], c[3], c[4] * zo_min(1, p * 5, (1 - p) * 5))
    end
end

function Draw.confetti(set, t, w, h, unit, c, seed)
    for i = 1, 6 do
        local p = t * 0.6 + i / 6
        local turn = zo_floor(p)
        local fall = p - turn
        local r, g, b = PS.Rainbow(Scatter(turn * 3 + i + seed))
        local size = unit * 0.15
        Show(set[i], w * Scatter(turn + i * 4 + seed) + sin(p * 11) * w * 0.05, h * (-0.15 + 1.2 * fall),
            size * (0.35 + 0.65 * zo_abs(cos(t * 6 + i))), size, r, g, b, c[4] * zo_min(1, fall * 6, (1 - fall) * 4))
    end
end

function Draw.snow(set, t, w, h, unit, c, seed)
    for i = 1, 6 do
        local p = t * 0.32 + i / 6
        local turn = zo_floor(p)
        local fall = p - turn
        local size = unit * (0.09 + 0.09 * Scatter(turn + i + seed))
        Show(set[i], w * Scatter(turn * 5 + i * 2 + seed) + sin(p * 8 + i) * w * 0.08, h * (-0.12 + 1.15 * fall), size, size, c[1], c[2], c[3], c[4] * zo_min(1, fall * 6, (1 - fall) * 4))
    end
end

-- A band of light crosses the icon, then rests.
function Draw.sweep(set, t, w, h, unit, c, _, _, inset)
    local inner, band = w - inset * 2, w * 0.28
    local middle = inset - band + (t * 0.6) % 1 * 2.2 * (inner + band * 2)
    for i = 1, 2 do
        local from = zo_max(inset, i == 1 and middle - band or middle)
        local to = zo_min(inset + inner, i == 1 and middle or middle + band)
        if to - from < 0.5 then
            Off(set[i])
        else
            Show(set[i], (from + to) / 2, h / 2, to - from, h - inset * 2, 1, 1, 1, 1)
            local a, b = 1 - zo_abs(from - middle) / band, 1 - zo_abs(to - middle) / band
            set[i].tex:SetGradientColors(ORIENTATION_HORIZONTAL, c[1], c[2], c[3], c[4] * 0.75 * a, c[1], c[2], c[3], c[4] * 0.75 * b)
        end
    end
end

-- The icon splits into two coloured ghosts for a moment, like a bad video signal.
function Draw.glitch(set, t, w, h, unit, c, seed, ult, inset)
    local p = t * 0.9
    local turn = zo_floor(p)
    local on = p - turn < 0.34 and ult.iconFile
    local step = zo_floor(t * 14)
    for i = 1, 2 do
        if on then
            if set[i].file ~= ult.iconFile then
                set[i].file = ult.iconFile
                set[i].tex:SetTexture(ult.iconFile)
                set[i].tex:SetTextureCoords(0.14, 0.86, 0.14, 0.86)
            end
            local iw, ih = w - inset * 2, h - inset * 2
            local push = (Scatter(step + i * 7 + seed) - 0.5) * iw * 0.27
            Show(set[i], w / 2 + push, h / 2, iw * 0.72, ih * 0.72, i == 1 and 0.2 or 1, i == 1 and 1 or 0.2, 1, 0.55)
        else
            Off(set[i])
        end
    end
end

-- Bursts run once, p goes 0 to 1.
function Draw.burst_flash(set, p, w, h, _, c)
    local grow = 1.4 + p * 1.8
    Show(set[1], w / 2, h / 2, w * grow, h * grow, c[1], c[2], c[3], (1 - p) * (1 - p))
end
function Draw.burst_wave(set, p, w, h, _, c)
    for i = 1, 2 do
        local q = zo_clamp(p * 1.35 - (i - 1) * 0.35, 0, 1)
        Show(set[i], w / 2, h / 2, w * (0.7 + q * 2), h * (0.7 + q * 2), c[1], c[2], c[3], q > 0 and c[4] * (1 - q) or 0)
    end
end
local function Thrown(set, p, w, h, unit, size, paint)
    local far = 1 - (1 - p) * (1 - p)
    for i = 1, #set do
        local a = i / #set * 2 * PI + 0.4
        local r, g, b = paint(i)
        local s = unit * size * (1 - 0.6 * p)
        Show(set[i], w / 2 + cos(a) * w * (0.3 + 0.85 * far), h / 2 + sin(a) * h * (0.3 + 0.85 * far) + h * 0.35 * p * p, s, s, r, g, b, zo_min(1, (1 - p) * 2))
    end
end
local thrown
local function OneColor() return thrown[1], thrown[2], thrown[3] end
local function ManyColors(i) return PS.Rainbow(i * 0.17) end
function Draw.burst_stars(set, p, w, h, unit, c) thrown = c Thrown(set, p, w, h, unit, 0.5, OneColor) end
function Draw.burst_confetti(set, p, w, h, unit) Thrown(set, p, w, h, unit, 0.2, ManyColors) end
function Draw.burst_bolts(set, p, w, h, unit, c)
    for i = 1, 4 do
        if p < 0.1 or set[i].turn == nil then
            set[i].turn = 0
            set[i].tex:SetTextureCoords((i - 1) / 4, i / 4, 0, 1)
        end
        local q = zo_clamp(p * 1.6 - i * 0.12, 0, 1)
        Show(set[i], w * (i - 0.5) / 4, h * 0.45, unit * 0.7, h * 1.6, c[1], c[2], c[3], q > 0 and (1 - q) or 0)
    end
end

local OWN = { flames = { 1, 0.78, 0.30, 1 }, lightning = { 0.72, 0.88, 1, 1 }, hearts = { 1, 0.42, 0.62, 1 }, snow = { 1, 1, 1, 1 } }

local function HideStyle(ult, style)
    local set = ult.fx and ult.fx[style]
    if set then for i = 1, #set do Off(set[i]) end end
end

function PS.HideEffect(ult)
    if ult.effect then HideStyle(ult, ult.effect) ult.effect = nil end
    if ult.effect2 then HideStyle(ult, ult.effect2) ult.effect2 = nil end
end

function PS.HideBurst(ult)
    if ult.burst then HideStyle(ult, ult.burst) ult.burst = nil end
end

-- Makes the pieces ahead of time, so the first ready ult does not have to.
function PS.PrepareEffects(ult, sv)
    if KINDS[sv.ultEffect] then Get(ult, sv.ultEffect) end
    if KINDS[sv.ultEffect2] then Get(ult, sv.ultEffect2) end
    if KINDS["burst_" .. sv.burstStyle] then Get(ult, "burst_" .. sv.burstStyle) end
end

-- w, h: size of the ult box in UI units. Called every frame while the ult is ready.
function PS.DrawEffect(ult, sv, now, seed, w, h, inset)
    local one = sv.ultEffect
    local two = sv.ultEffect2 ~= one and sv.ultEffect2 or nil
    if ult.effect ~= one or ult.effect2 ~= two then PS.HideEffect(ult) end
    ult.effect, ult.effect2 = one, two
    local t = now / 1000 * sv.effectSpeed / 100 + seed
    local unit = zo_min(w, h) * sv.effectSize / 100
    if KINDS[one] then Draw[one](Get(ult, one), t, w, h, unit, sv.effectOwn and OWN[one] or sv.colors.effect, seed, ult, inset) end
    if two and KINDS[two] then Draw[two](Get(ult, two), t + 0.5, w, h, unit, sv.effectOwn and OWN[two] or sv.colors.effect2, seed + 3, ult, inset) end
end

function PS.DrawBurst(ult, style, p, w, h, size, color)
    if ult.burst ~= style then
        PS.HideBurst(ult)
        ult.burst = style
    end
    Draw[style](Get(ult, style), p, w, h, zo_min(w, h) * size / 100, color)
end
