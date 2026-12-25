BGMeter = BGMeter or {}
local BGMeter = BGMeter
BGMeter.UI = BGMeter.UI or {}

local P = BGMeter.Plot.primitives

local CupFx = {}

local GLINT = "EsoUI/Art/HUD/starburst.dds"
local DOT = "bgmeter/assets/dot.dds"
local PI = math.pi
local TAU = 2 * PI
local VERTS = { VERTEX_POINTS_TOPLEFT, VERTEX_POINTS_TOPRIGHT, VERTEX_POINTS_BOTTOMLEFT, VERTEX_POINTS_BOTTOMRIGHT }
local BLEND_ADD = TEX_BLEND_MODE_ADD
local BLEND_ALPHA = TEX_BLEND_MODE_ALPHA
local WHITE = { 1, 1, 1 }

local FLAME = { tex = "bgmeter/assets/fx/flame.dds", cols = 8, rows = 4, fps = 14 }
local BOLT = { tex = "bgmeter/assets/fx/bolt.dds", cols = 2, rows = 2 }
local FOOT = { flame = true, bolt = true }

local KIND = {
    glitter = { tex = GLINT, size = 7, pps = 4, dur0 = 0.90, dur1 = 1.50, vel0 = 18, vel1 = 40, elev0 = -2.40, elev1 = -0.70, grav = 70, scale0 = 0.90, scale1 = 0.25, drag = 0.40 },
    embers = { tex = DOT, size = 4, pps = 9, dur0 = 0.90, dur1 = 1.80, vel0 = 8, vel1 = 30, elev0 = 1.20, elev1 = 1.95, grav = 26, scale0 = 1.00, scale1 = 0.15, drag = 1.00, spread = 0.30, drop0 = 0.02, drop1 = 0.55 },
    snow = { tex = DOT, size = 3, pps = 7, dur0 = 1.60, dur1 = 2.60, vel0 = 4, vel1 = 10, elev0 = -1.95, elev1 = -1.20, grav = -5, scale0 = 1.00, scale1 = 0.60, drag = 1.00, spread = 0.48, drop0 = -0.10, drop1 = 0.55 },
    sparks = { tex = DOT, size = 3, pps = 10, dur0 = 0.25, dur1 = 0.55, vel0 = 35, vel1 = 80, elev0 = -3.14, elev1 = 3.14, grav = -40, scale0 = 1.00, scale1 = 0.20, drag = 2.00, spread = 0.22, drop0 = 0.12, drop1 = 0.45 },
    motes = { tex = DOT, size = 3, pps = 5, dur0 = 1.80, dur1 = 3.00, vel0 = 5, vel1 = 14, elev0 = 1.25, elev1 = 1.90, grav = 6, scale0 = 1.00, scale1 = 0.30, drag = 0.80, spread = 0.38, drop0 = 0.05, drop1 = 0.75 },
    drips = { tex = DOT, size = 3, pps = 3, dur0 = 0.70, dur1 = 1.00, vel0 = 0, vel1 = 4, elev0 = -1.75, elev1 = -1.40, grav = -110, scale0 = 1.00, scale1 = 0.70, drag = 0.40, spread = 0.27, drop0 = 0.44, drop1 = 0.52 },
    wisps = { tex = DOT, size = 4, pps = 8, dur0 = 1.00, dur1 = 1.90, vel0 = 10, vel1 = 26, elev0 = 1.30, elev1 = 1.85, grav = 30, scale0 = 1.00, scale1 = 0.20, drag = 1.00, spread = 0.26, drop0 = 0.02, drop1 = 0.14 },
    twinkle = { tex = GLINT, size = 9, pps = 4, dur0 = 0.50, dur1 = 1.00, vel0 = 0, vel1 = 2, elev0 = -3.14, elev1 = 3.14, grav = 0, scale0 = 1.00, scale1 = 0.20, drag = 0, spread = 0.42, drop0 = 0.05, drop1 = 0.85 },
}

CupFx.RECIPES = {
    mythic = {
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_mythic_core.dds", ms = 3400, lo = 0.10, hi = 0.55 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_mythic_veins.dds", ms = 1900, lo = 0.15, hi = 1.00, flow = 1.40 },
        { kind = "flame", x = 0.33, y = 0.09, w = 0.36, h = 0.36, color = { 1.00, 0.40, 0.07 }, alpha = 0.75, lead = 11 },
        { kind = "flame", x = 0.67, y = 0.09, w = 0.36, h = 0.36, color = { 1.00, 0.40, 0.07 }, alpha = 0.75, lead = 23 },
        { kind = "flame", x = 0.50, y = 0.09, w = 0.48, h = 0.54, color = { 1.00, 0.46, 0.10 }, alpha = 0.90 },
        { kind = "flame", x = 0.50, y = 0.09, w = 0.26, h = 0.32, color = { 1.00, 0.86, 0.48 }, alpha = 0.90, lead = 5 },
        { kind = "dust", fx = "embers", color = { 1.00, 0.45, 0.10 } },
    },
    frost = {
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_frost_shine.dds", ms = 2600, lo = 0.00, hi = 0.60, flow = 1.60 },
        { kind = "dust", fx = "snow", color = { 0.85, 0.95, 1.00 } },
    },
    storm = {
        strike = { every = 1150, jitter = 500, ms = 300 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_storm_arc.dds", ms = 1000, lo = 0.15, hi = 0.55, wave = "hum", strike = 0.90 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_storm.dds", ms = 1000, lo = 0.00, hi = 0.00, strike = 0.28 },
        { kind = "bolt", x = 0.50, y = 0.42, w = 0.80, h = 0.95, dx = 0.50, dy = 0.25, color = { 0.72, 0.86, 1.00 }, alpha = 1.00 },
        { kind = "dust", fx = "sparks", color = { 0.70, 0.88, 1.00 } },
    },
    wild = {
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_wild_sap.dds", ms = 3200, lo = 0.10, hi = 0.65, flow = 1.00 },
        { kind = "dust", fx = "motes", color = { 0.55, 1.00, 0.45 } },
    },
    abyss = {
        strike = { every = 2900, jitter = 1200, ms = 300 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_abyss_deep.dds", ms = 4200, lo = 0.05, hi = 0.50, strike = 0.80 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_abyss_dots.dds", ms = 1600, lo = 0.05, hi = 1.00, flow = 2.20 },
        { kind = "bolt", x = 0.50, y = 0.40, w = 0.60, h = 0.78, dx = 0.36, dy = 0.20, color = { 0.35, 1.00, 0.90 }, alpha = 0.90 },
        { kind = "dust", fx = "motes", color = { 0.30, 1.00, 0.90 } },
    },
    blood = {
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_blood_heart.dds", ms = 1100, lo = 0.05, hi = 0.85, wave = "beat" },
        { kind = "dust", fx = "drips", color = { 1.00, 0.12, 0.10 } },
    },
    soul = {
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_soul_brew.dds", ms = 2400, lo = 0.15, hi = 0.65 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_soul_eyes.dds", ms = 1300, lo = 0.20, hi = 1.00 },
        { kind = "flame", x = 0.33, y = 0.11, w = 0.36, h = 0.36, color = { 0.52, 0.24, 1.00 }, alpha = 0.75, lead = 11 },
        { kind = "flame", x = 0.67, y = 0.11, w = 0.36, h = 0.36, color = { 0.52, 0.24, 1.00 }, alpha = 0.75, lead = 23 },
        { kind = "flame", x = 0.50, y = 0.11, w = 0.48, h = 0.54, color = { 0.52, 0.30, 1.00 }, alpha = 0.90 },
        { kind = "flame", x = 0.50, y = 0.11, w = 0.26, h = 0.32, color = { 0.92, 0.80, 1.00 }, alpha = 0.90, lead = 5 },
        { kind = "dust", fx = "wisps", color = { 0.75, 0.50, 1.00 } },
    },
    dragon = {
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_dragon_core.dds", ms = 3400, lo = 0.10, hi = 0.55 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_dragon_veins.dds", ms = 1900, lo = 0.15, hi = 1.00, flow = 1.40 },
        { kind = "flame", x = 0.364, y = 0.36, w = 0.288, h = 0.288, color = { 1.00, 0.36, 0.06 }, alpha = 0.75, lead = 11 },
        { kind = "flame", x = 0.636, y = 0.36, w = 0.288, h = 0.288, color = { 1.00, 0.36, 0.06 }, alpha = 0.75, lead = 23 },
        { kind = "flame", x = 0.50, y = 0.36, w = 0.384, h = 0.432, color = { 1.00, 0.42, 0.09 }, alpha = 0.90 },
        { kind = "flame", x = 0.50, y = 0.36, w = 0.208, h = 0.256, color = { 1.00, 0.86, 0.48 }, alpha = 0.90, lead = 5 },
        { kind = "dust", fx = "embers", color = { 1.00, 0.42, 0.10 } },
    },
    night = {
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_night_galaxy.dds", ms = 3000, lo = 0.10, hi = 0.70 },
        { kind = "spin", tex = "bgmeter/assets/fx/swirl.dds", x = 0.47, y = 0.33, w = 0.32, h = 0.32, ms = 9000, color = { 0.72, 0.68, 1.00 }, alpha = 0.40 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_night_stars.dds", ms = 1100, lo = 0.00, hi = 1.00, flow = 2.50 },
        { kind = "fall", tex = "bgmeter/assets/fx/halo_back.dds", x = 0.51, y = 0.30, w = 0.95, h = 0.95, ms = 5400, from = 1.00, to = 0.72, color = { 0.78, 0.72, 1.00 }, alpha = 0.95, lead = 0, under = 3, drop = 0.50, rise = 0.16 },
        { kind = "fall", tex = "bgmeter/assets/fx/halo_front.dds", x = 0.51, y = 0.30, w = 0.95, h = 0.95, ms = 5400, from = 1.00, to = 0.72, color = { 0.78, 0.72, 1.00 }, alpha = 0.95, lead = 0, drop = 0.50, rise = 0.16 },
        { kind = "fall", tex = "bgmeter/assets/fx/halo_back.dds", x = 0.51, y = 0.30, w = 0.95, h = 0.95, ms = 5400, from = 1.00, to = 0.72, color = { 0.78, 0.72, 1.00 }, alpha = 0.95, lead = 1800, under = 3, drop = 0.50, rise = 0.16 },
        { kind = "fall", tex = "bgmeter/assets/fx/halo_front.dds", x = 0.51, y = 0.30, w = 0.95, h = 0.95, ms = 5400, from = 1.00, to = 0.72, color = { 0.78, 0.72, 1.00 }, alpha = 0.95, lead = 1800, drop = 0.50, rise = 0.16 },
        { kind = "fall", tex = "bgmeter/assets/fx/halo_back.dds", x = 0.51, y = 0.30, w = 0.95, h = 0.95, ms = 5400, from = 1.00, to = 0.72, color = { 0.78, 0.72, 1.00 }, alpha = 0.95, lead = 3600, under = 3, drop = 0.50, rise = 0.16 },
        { kind = "fall", tex = "bgmeter/assets/fx/halo_front.dds", x = 0.51, y = 0.30, w = 0.95, h = 0.95, ms = 5400, from = 1.00, to = 0.72, color = { 0.78, 0.72, 1.00 }, alpha = 0.95, lead = 3600, drop = 0.50, rise = 0.16 },
        { kind = "dust", fx = "twinkle", color = { 0.85, 0.88, 1.00 } },
    },
    celestial = {
        { kind = "spin", tex = "bgmeter/assets/fx/rays.dds", x = 0.505, y = 0.22, w = 0.98, h = 0.98, ms = 24000, lo = 0.25, hi = 0.60, pulse = 3200, color = { 1.00, 0.92, 0.65 }, under = 1 },
        { kind = "spin", tex = "bgmeter/assets/fx/vortex.dds", x = 0.505, y = 0.22, w = 0.31, h = 0.31, ms = 7000, alpha = 1.00, blend = "alpha", under = 2 },
        { kind = "spin", tex = "bgmeter/assets/fx/swirl.dds", x = 0.505, y = 0.22, w = 0.31, h = 0.31, ms = -3800, lo = 0.20, hi = 0.70, pulse = 2600, color = { 1.00, 0.95, 0.80 }, under = 3 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_celestial_gold.dds", ms = 2800, lo = 0.00, hi = 0.50, flow = 1.80 },
        { kind = "dust", fx = "motes", color = { 1.00, 0.95, 0.75 } },
    },
    war = {
        strike = { every = 2600, jitter = 250, ms = 300 },
        { kind = "spin", tex = "bgmeter/assets/fx/rays.dds", x = 0.50, y = 0.42, w = 1.30, h = 1.30, ms = 30000, lo = 0.15, hi = 0.60, pulse = 2600, color = { 1.00, 0.42, 0.10 }, under = 1 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_war_heat.dds", ms = 900, lo = 0.15, hi = 0.85, strike = 0.50 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_war_trim.dds", ms = 2600, lo = 0.05, hi = 0.60, flow = 1.60 },
        { kind = "glow", tex = "bgmeter/assets/trophies/cup_war.dds", ms = 1000, lo = 0.00, hi = 0.00, strike = 0.20 },
        { kind = "flame", x = 0.405, y = 0.31, w = 0.223, h = 0.223, color = { 1.00, 0.42, 0.08 }, alpha = 0.75, lead = 11 },
        { kind = "flame", x = 0.615, y = 0.31, w = 0.223, h = 0.223, color = { 1.00, 0.42, 0.08 }, alpha = 0.75, lead = 23 },
        { kind = "flame", x = 0.51, y = 0.31, w = 0.298, h = 0.335, color = { 1.00, 0.48, 0.11 }, alpha = 0.90 },
        { kind = "flame", x = 0.51, y = 0.31, w = 0.161, h = 0.198, color = { 1.00, 0.90, 0.60 }, alpha = 0.90, lead = 5 },
        { kind = "bolt", x = 0.51, y = 0.35, w = 0.70, h = 0.85, dx = 0.30, dy = 0.08, color = { 1.00, 0.86, 0.62 }, alpha = 1.00 },
        { kind = "ring", tex = "bgmeter/assets/fx/ring.dds", x = 0.50, y = 0.42, w = 1.00, h = 1.00, ms = 2600, from = 0.30, to = 1.30, color = { 1.00, 0.58, 0.22 }, alpha = 0.60, lead = 2350 },
        { kind = "dust", fx = "embers", color = { 1.00, 0.55, 0.15 } },
    },
}

function CupFx.available()
    return ZO_ControlParticleSystem ~= nil and ZO_NumericalPhysicsParticle_Control ~= nil and ZO_UniformRangeGenerator ~= nil
end

local Particle = ZO_NumericalPhysicsParticle_Control:Subclass()

function Particle:OnUpdate(timeS)
    local last = self.lastUpdateTimeS
    if last and timeS > last then
        ZO_NumericalPhysicsParticle_Control.OnUpdate(self, timeS)
    end
end

CupFx.Particle = Particle

function CupFx.sheen(parent, icon, tex, level)
    local s = P.icon(parent, tex)
    s:SetAnchorFill(icon)
    s:SetBlendMode(TEX_BLEND_MODE_ADD)
    s:SetDrawLevel(level or 3)
    s:SetHidden(true)
    return s
end

function CupFx.sheen_tick(s, g)
    if not s then return end
    if g == nil then
        if not s:IsHidden() then s:SetHidden(true) end
        return
    end
    local k = math.sin(PI * g) * 0.55
    local aL, aR = k * (1 - g), k * g
    if s.SetVertexColors then
        s:SetVertexColors(VERTS[1], 1, 1, 1, aL)
        s:SetVertexColors(VERTS[3], 1, 1, 1, aL)
        s:SetVertexColors(VERTS[2], 1, 1, 1, aR)
        s:SetVertexColors(VERTS[4], 1, 1, 1, aR)
    else
        s:SetColor(1, 1, 1, k * 0.5)
    end
    s:SetHidden(false)
end

function CupFx.particles(anchor, kind, r, g, b, level, w, h)
    if not CupFx.available() then return nil end
    local k = KIND[kind]
    if not k then return nil end
    w, h = w or 0, h or 0
    local ps = ZO_ControlParticleSystem:New(Particle)
    ps:SetParentControl(anchor)
    ps:SetParticlesPerSecond(k.pps)
    ps:SetParticleParameter("Texture", k.tex)
    ps:SetParticleParameter("BlendMode", BLEND_ADD)
    ps:SetParticleParameter("DrawLevel", level or 5)
    ps:SetParticleParameter("DrawLayer", DL_CONTROLS)
    ps:SetParticleParameter("AnchorPoint", CENTER)
    ps:SetParticleParameter("AnchorRelativePoint", TOP)
    ps:SetParticleParameter("Size", k.size)
    ps:SetParticleParameter("DurationS", ZO_UniformRangeGenerator:New(k.dur0, k.dur1))
    ps:SetParticleParameter("StartAlpha", 1)
    ps:SetParticleParameter("EndAlpha", 0)
    ps:SetParticleParameter("StartScale", k.scale0)
    ps:SetParticleParameter("EndScale", k.scale1)
    ps:SetParticleParameter("StartColorR", r)
    ps:SetParticleParameter("StartColorG", g)
    ps:SetParticleParameter("StartColorB", b)
    ps:SetParticleParameter("PhysicsInitialVelocityElevationRadians", ZO_UniformRangeGenerator:New(k.elev0, k.elev1))
    ps:SetParticleParameter("PhysicsInitialVelocityMagnitude", ZO_UniformRangeGenerator:New(k.vel0, k.vel1))
    ps:SetParticleParameter("PhysicsAccelerationElevationRadians1", PI / 2)
    ps:SetParticleParameter("PhysicsAccelerationMagnitude1", k.grav)
    ps:SetParticleParameter("PhysicsDragMultiplier", k.drag)
    if k.spread and w > 0 then
        ps:SetParticleParameter("StartOffsetX", ZO_UniformRangeGenerator:New(-k.spread * w, k.spread * w))
        ps:SetParticleParameter("StartOffsetY", ZO_UniformRangeGenerator:New(k.drop0 * h, k.drop1 * h))
    end
    return ps
end

function CupFx.stop(ps)
    if ps then ps:Stop() end
    return nil
end

function CupFx.rig(parent, icon, level, under)
    return { parent = parent, icon = icon, level = level or 4, under = under or 0, layers = {}, recipe = nil, ps = nil, w = 0, h = 0 }
end

local function hash(k, salt)
    local x = math.sin(k * 127.1 + salt * 311.7) * 43758.5453
    return x - math.floor(x)
end

local function strike(recipe, t)
    local s = recipe.strike
    if not s then return 0, 0 end
    local k = math.floor(t / s.every)
    local p = t - k * s.every - hash(k, 1) * s.jitter
    if p < 0 or p >= s.ms then return 0, k end
    if p < 45 then return 1, k end
    if p < 90 then return 0.25, k end
    if p < 135 then return 0.85, k end
    return 0.85 * (1 - (p - 135) / (s.ms - 135)), k
end

local function level(spec, t)
    local u
    local wave = spec.wave
    if wave == "beat" then
        local p = (t % spec.ms) / spec.ms
        u = 0
        if p < 0.14 then
            u = math.sin(PI * p / 0.14)
        elseif p > 0.24 and p < 0.40 then
            u = 0.6 * math.sin(PI * (p - 0.24) / 0.16)
        end
    elseif wave == "hum" then
        u = 0.5 + 0.5 * math.sin(t / 130) * math.sin(t / 47)
    else
        u = 0.5 + 0.5 * math.sin(TAU * t / spec.ms)
    end
    return spec.lo + (spec.hi - spec.lo) * u
end

local function paint(c, col, a)
    local r, g, b = col[1], col[2], col[3]
    for i = 1, 4 do c:SetVertexColors(VERTS[i], r, g, b, a) end
end

local function place(rig)
    local recipe = rig.recipe
    local w, h = rig.icon:GetWidth(), rig.icon:GetHeight()
    rig.w, rig.h = w, h
    for i = 1, #recipe do
        local spec, c = recipe[i], rig.layers[i]
        if c and spec.kind ~= "dust" then
            c:ClearAnchors()
            if spec.w then
                c:SetDimensions(spec.w * w, spec.h * h)
                c:SetAnchor(FOOT[spec.kind] and BOTTOM or CENTER, rig.icon, TOPLEFT, spec.x * w, spec.y * h)
            else
                c:SetAnchorFill(rig.icon)
            end
            c.k = nil
        end
    end
end

function CupFx.unload(rig)
    if not rig then return end
    for _, c in pairs(rig.layers) do c:SetHidden(true) end
    rig.ps = CupFx.stop(rig.ps)
    rig.recipe = nil
end

function CupFx.load(rig, name)
    if not rig then return end
    CupFx.unload(rig)
    local recipe = name and CupFx.RECIPES[name] or nil
    if not recipe then return end
    rig.recipe = recipe
    for i = 1, #recipe do
        local spec = recipe[i]
        local kind = spec.kind
        if kind ~= "dust" then
            local c = rig.layers[i]
            if not c then
                c = P.icon(rig.parent)
                rig.layers[i] = c
            end
            c:SetBlendMode(spec.blend == "alpha" and BLEND_ALPHA or BLEND_ADD)
            c:SetDrawLevel(spec.under and rig.under or (rig.level + i))
            c:SetColor(1, 1, 1, 1)
            c:SetAlpha(1)
            c:SetTextureCoords(0, 1, 0, 1)
            c:SetTextureRotation(0, 0.5, 0.5)
            c.frame, c.k = nil, nil
            if kind == "flame" then
                c:SetTexture(FLAME.tex)
                paint(c, spec.color, spec.alpha)
            elseif kind == "bolt" then
                c:SetTexture(BOLT.tex)
                paint(c, spec.color, 0)
            else
                c:SetTexture(spec.tex)
                paint(c, spec.color or WHITE, spec.lo or spec.alpha or 0)
            end
            c:SetHidden(false)
        end
    end
    place(rig)
    for i = 1, #recipe do
        local spec = recipe[i]
        if spec.kind == "dust" and not rig.ps then
            local col = spec.color
            rig.ps = CupFx.particles(rig.icon, spec.fx, col[1], col[2], col[3], rig.level + #recipe + 1, rig.w, rig.h)
            if rig.ps then rig.ps:Start() end
        end
    end
end

function CupFx.tick(rig, t)
    local recipe = rig and rig.recipe
    if not recipe then return end
    if rig.icon:GetWidth() ~= rig.w then place(rig) end
    local w, h = rig.w, rig.h
    local env, k = strike(recipe, t)
    local frames = FLAME.cols * FLAME.rows
    local beat = math.floor(t * FLAME.fps / 1000)
    for i = 1, #recipe do
        local spec, c = recipe[i], rig.layers[i]
        local kind = spec.kind
        if kind == "glow" then
            local col = spec.color or WHITE
            local gain = spec.strike and spec.strike * env or 0
            local low = level(spec, t) + gain
            if spec.flow then
                local high = level(spec, t - spec.flow * spec.ms / TAU) + gain
                c:SetVertexColors(VERTS[1], col[1], col[2], col[3], high)
                c:SetVertexColors(VERTS[2], col[1], col[2], col[3], high)
                c:SetVertexColors(VERTS[3], col[1], col[2], col[3], low)
                c:SetVertexColors(VERTS[4], col[1], col[2], col[3], low)
            else
                paint(c, col, low)
            end
        elseif kind == "flame" then
            local f = (beat + (spec.lead or 0)) % frames
            if c.frame ~= f then
                c.frame = f
                local col = f % FLAME.cols
                local row = (f - col) / FLAME.cols
                c:SetTextureCoords(col / FLAME.cols, (col + 1) / FLAME.cols, row / FLAME.rows, (row + 1) / FLAME.rows)
            end
        elseif kind == "bolt" then
            if env > 0 and c.k ~= k then
                c.k = k
                local v = math.floor(hash(k, 2 + i) * 4) % 4
                local col = v % BOLT.cols
                local row = (v - col) / BOLT.cols
                local l, r = col / BOLT.cols, (col + 1) / BOLT.cols
                if hash(k, 3 + i) > 0.5 then l, r = r, l end
                c:SetTextureCoords(l, r, row / BOLT.rows, (row + 1) / BOLT.rows)
                c:ClearAnchors()
                c:SetAnchor(BOTTOM, rig.icon, TOPLEFT, (spec.x + spec.dx * (hash(k, 4 + i) - 0.5)) * w, (spec.y + spec.dy * (hash(k, 5 + i) - 0.5)) * h)
            end
            paint(c, spec.color, env * spec.alpha)
        elseif kind == "spin" then
            c:SetTextureRotation(TAU * t / spec.ms, 0.5, 0.5)
            if spec.pulse then
                paint(c, spec.color or WHITE, spec.lo + (spec.hi - spec.lo) * (0.5 + 0.5 * math.sin(TAU * t / spec.pulse)))
            end
        elseif kind == "ring" then
            local u = ((t + (spec.lead or 0)) % spec.ms) / spec.ms
            local grow = 1 - (1 - u) * (1 - u)
            local size = spec.from + (spec.to - spec.from) * grow
            c:SetDimensions(spec.w * w * size, spec.h * h * size)
            local a = (1 - u) * (1 - u)
            if u < 0.12 then a = a * u / 0.12 end
            paint(c, spec.color or WHITE, spec.alpha * a)
        elseif kind == "fall" then
            local u = ((t + (spec.lead or 0)) % spec.ms) / spec.ms
            local size = spec.from + (spec.to - spec.from) * u
            c:SetDimensions(spec.w * w * size, spec.h * h * size)
            c:ClearAnchors()
            c:SetAnchor(CENTER, rig.icon, TOPLEFT, spec.x * w, (spec.y + spec.drop * u) * h)
            local f = 1 - u
            local a = f * math.sqrt(f)
            if u < spec.rise then a = a * u / spec.rise end
            paint(c, spec.color or WHITE, spec.alpha * a)
        end
    end
end

BGMeter.UI.cupfx = CupFx
