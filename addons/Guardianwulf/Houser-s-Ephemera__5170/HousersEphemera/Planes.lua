-- Houser's Ephemera: Planes.lua. Two glows from beyond Mundus (Dec 6 2026, user ideas).
-- Load after HousersEphemera.lua and Styles.lua in the manifest (next to Web.lua).
--   anchor     "Molag Bal's Dark Anchor": a spiked iron ring hovering over the book with a swirling white-violet
--              portal, chains down to hooks driven into the book's edges. Every few seconds the chains reel in
--              and jolt, the ring dips and the portal flares; live violet lightning strikes the book (a new
--              jagged bolt each time, strobing, sometimes in bursts), sparks spit where it lands, and arcs
--              crawl down the chains when the anchor jolts.
--   aedra      "The Aedra, eight planets": an orrery of the eight Divines' planets on tilted orbits round
--              Magnus' warm glow, inner ones faster, stars of Aetherius twinkling round it.
--   aedranine  "The Aedra, nine (with Talos)": the same, with Talos a faint ninth planet that comes and goes.
--   mara       "Mara's rings": two golden rings float over the book, circle each other, come together and link,
--              glow warmly with a few rising sparks, then drift apart again (a slow 10-second cycle).
--   sheo       "Sheogorath's butterflies": Uncle Sheo's butterflies (split Mania-gold / Dementia-purple wings,
--              purple with red eyespots, gold with red-violet edges) flit and loop round the book trailing gold
--              glitter; now and then one lands on the cover and slowly opens and closes its wings.
-- Test: /ephemera glow anchor | aedra | aedranine | sheo ;  /ephemera anchor pull  (make the anchor jolt now)
local HE = HousersEphemera
local ADD, MIX = TEX_BLEND_MODE_ADD, TEX_BLEND_MODE_ALPHA

HE.GLOWS.anchor    = { pulse = 0.6, depth = 0.20, layers = { {0.55, 0.25, 1.00, 0.06, ADD}, {0.35, 0.10, 0.70, 0.05, ADD}, {0.75, 0.55, 1.00, 0.03, ADD} } }
HE.GLOWS.aedra     = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.88, 0.65, 0.04, ADD}, {0.70, 0.70, 1.00, 0.03, ADD}, {1.00, 0.95, 0.85, 0.02, ADD} } }
HE.GLOWS.aedranine = HE.GLOWS.aedra
HE.GLOWS.mara      = { pulse = 0.4, depth = 0.15, layers = { {1.00, 0.80, 0.60, 0.04, ADD}, {1.00, 0.70, 0.70, 0.03, ADD}, {1.00, 0.92, 0.75, 0.02, ADD} } }
HE.GLOWS.sheo      = { pulse = 0.7, depth = 0.15, layers = { {1.00, 0.80, 0.35, 0.04, ADD}, {0.60, 0.25, 0.90, 0.04, ADD}, {1.00, 0.90, 0.60, 0.02, ADD} } }
local KIND = { anchor = "anchor", aedra = "aedra", aedranine = "aedra", sheo = "sheo", mara = "mara" }
for _, k in ipairs({ "anchor", "aedra", "aedranine", "sheo", "mara" }) do
    local have = false
    for _, o in ipairs(HE.GLOW_ORDER) do if o == k then have = true end end
    if not have then table.insert(HE.GLOW_ORDER, k) end
end
if HE.GLOW_CHOICES then
    local have = false
    for _, c in ipairs(HE.GLOW_CHOICES) do if c.key == "anchor" then have = true end end
    if not have then
        table.insert(HE.GLOW_CHOICES, { key = "anchor", label = "Molag Bal's Dark Anchor" })
        table.insert(HE.GLOW_CHOICES, { key = "aedra", label = "The Aedra, eight planets" })
        table.insert(HE.GLOW_CHOICES, { key = "aedranine", label = "The Aedra, nine (with Talos)" })
        table.insert(HE.GLOW_CHOICES, { key = "sheo", label = "Sheogorath's butterflies" })
    end
    local haveMara = false
    for _, c in ipairs(HE.GLOW_CHOICES) do if c.key == "mara" then haveMara = true end end
    if not haveMara then
        table.insert(HE.GLOW_CHOICES, { key = "mara", label = "Mara's rings" })
    end
end

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end

---------------------------------------------------------------- 3D pieces
local world
local slots, all = {}, {}
local function make3D(tex, blend, level)
    local t = WINDOW_MANAGER:CreateControl(nil, world, CT_TEXTURE)
    t:SetTexture(HE.TEX .. tex)
    t:ClearAnchors()
    t:SetAnchor(CENTER, world, CENTER, 0, 0)
    t:SetAddressMode(TEX_MODE_CLAMP)
    t:SetHidden(true)
    t:Create3DRenderSpace()
    t:Set3DRenderSpaceUsesDepthBuffer(false)
    t:SetBlendMode(blend or MIX)
    t:SetDrawLevel(level or 1)
    all[#all + 1] = t
    return t
end

local PLANETS = {   -- the Aedra; colours are ours (lore gives planets, not colours)
    { "Akatosh",  {1.00, 0.75, 0.35} }, { "Arkay",    {0.70, 0.63, 0.85} }, { "Dibella", {1.00, 0.60, 0.73} },
    { "Julianos", {0.45, 0.65, 1.00} }, { "Kynareth", {0.55, 0.90, 1.00} }, { "Mara",    {1.00, 0.88, 0.63} },
    { "Stendarr", {0.92, 0.94, 0.98} }, { "Zenithar", {0.85, 0.70, 0.38} }, { "Talos",   {0.80, 0.84, 1.00} },
}

local function slotFor(i)
    local s = slots[i]
    if s then return s end
    s = {}
    -- anchor
    s.ring = make3D("anchor_ring.dds", MIX, 4)
    s.core = make3D("anchor_core.dds", ADD, 3)
    s.coreGlow = make3D("glow.dds", ADD, 2)
    s.smoke = make3D("glow.dds", MIX, 1)
    s.pool = make3D("glow.dds", ADD, 1)
    s.chains, s.hooks = {}, {}
    for k = 1, 2 do
        local c = make3D("anchor_chain.dds", MIX, 3); c:SetAddressMode(TEX_MODE_WRAP)
        s.chains[k] = c
        s.hooks[k] = make3D("anchor_hook.dds", MIX, 4)
    end
    s.bolts = {}
    for k = 1, 3 do
        s.bolts[k] = make3D("anchor_bolt1.dds", ADD, 5)
    end
    s.arcs = {}
    for k = 1, 4 do s.arcs[k] = make3D("anchor_arc.dds", ADD, 5) end
    s.sparks = {}
    for k = 1, 8 do s.sparks[k] = make3D("glint.dds", ADD, 5) end
    s.flash = make3D("glow.dds", ADD, 2)
    -- orrery
    s.sun = make3D("glow.dds", ADD, 2)
    s.sunCore = make3D("glow.dds", ADD, 2)
    s.orbits, s.planets = {}, {}
    for k = 1, #PLANETS do
        s.orbits[k] = make3D("orrery_orbit.dds", ADD, 1)
        s.planets[k] = make3D("orrery_planet.dds", MIX, 3)
        s.planets[k].a0 = math.random() * 6.28
    end
    s.stars = {}
    for k = 1, 16 do
        local st = make3D("glint.dds", ADD, 1)
        st.sx, st.sy = (math.random() - 0.5) * 0.9, (math.random() - 0.5) * 0.55
        st.ph, st.sp = math.random(), 0.25 + math.random() * 0.5
        s.stars[k] = st
    end
    -- Mara's rings: two rings, the first ring's lower half again (drawn over the second so they look linked),
    -- a warm light and a few sparks
    s.maraA = make3D("mara_ring.dds", MIX, 2)
    s.maraB = make3D("mara_ring.dds", MIX, 3)
    s.maraAh = make3D("mara_ring_half.dds", MIX, 4)
    s.maraGlow = make3D("glow.dds", ADD, 1)
    s.maraSparks = {}
    for k = 1, 8 do s.maraSparks[k] = make3D("glint.dds", ADD, 5); s.maraSparks[k].ph = math.random(); s.maraSparks[k].x = (math.random() - 0.5) * 8 end
    -- Sheogorath's butterflies: each has its three flap pictures, and a short glitter trail
    s.flies = {}
    local DESIGN = { 1, 2, 1, 3, 2, 1, 3 }
    for k = 1, #DESIGN do
        local f = { pics = {}, trail = {} }
        for j, fr in ipairs({ "a", "b", "c" }) do f.pics[j] = make3D("sheo_fly" .. DESIGN[k] .. "_" .. fr .. ".dds", MIX, 4) end
        for j = 1, 4 do f.trail[j] = make3D("glint.dds", ADD, 3) end
        s.flies[k] = f
    end
    slots[i] = s
    return s
end

local function refresh()
    if not world then return end
    world:Destroy3DRenderSpace(); world:Create3DRenderSpace()
    for _, t in ipairs(all) do t:Destroy3DRenderSpace(); t:Create3DRenderSpace(); t:Set3DRenderSpaceUsesDepthBuffer(false) end
end

-- turn a picture inside its square by moving its corners (as the main glow does)
local function spin(t, theta)
    local c, sn = math.cos(theta), math.sin(theta)
    local function corner(x, y) return 0.5 + x * c - y * sn, 0.5 + x * sn + y * c end
    t:SetVertexUV(1, corner(-0.5, -0.5)); t:SetVertexUV(2, corner(0.5, -0.5))
    t:SetVertexUV(4, corner(-0.5, 0.5)); t:SetVertexUV(8, corner(0.5, 0.5))
end
local function plainUV(t, flip)
    if flip then t:SetVertexUV(1, 1, 0); t:SetVertexUV(2, 0, 0); t:SetVertexUV(4, 1, 1); t:SetVertexUV(8, 0, 1)
    else t:SetVertexUV(1, 0, 0); t:SetVertexUV(2, 1, 0); t:SetVertexUV(4, 0, 1); t:SetVertexUV(8, 1, 1) end
end

local state = {}
local force = false

local function inGameView()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

local function draw()
    if not world then return end
    for _, t in ipairs(all) do t:SetHidden(true) end
    if not HE.sv or HE.sv.sparkles == false or HE._glowTest or not HE.papers or #HE.papers == 0 or not inGameView() then return end
    local now = GetFrameTimeSeconds()
    local facing = GetPlayerCameraHeading() + math.pi
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    local gs, brightAll = HE.sv.glowSize or 1, HE.sv.glowBright or 1
    local forced = force; force = false
    for i, e in ipairs(HE.papers) do
        local paper = HE.GetPaper(e.n)
        local key = (HE.sv.glowPreview and HE.GLOWS[HE.sv.glowPreview]) and HE.sv.glowPreview or (paper and paper.glow)
        local kind = KIND[key or ""]
        if paper and kind then
            local S = slotFor(i)
            local idk = Id64ToString(e.id)
            local st = state[idk] or { nextPull = now + 3, nextStrike = now + 1.5 }
            state[idk] = st
            local dx, dz = px - e.x, pz - e.z
            local len = math.max(1, math.sqrt(dx * dx + dz * dz))
            local fx, fz, rx, rz = dx / len, dz / len, dz / len, -dx / len
            local bright = (1 - math.max(0, math.min(1, (len - 500) / 700))) * brightAll
            local pull = math.min(8, len * 0.5) + 3
            local ox, oy, oz = e.x + fx * pull, e.y, e.z + fz * pull
            -- side, up in cm on the picture plane (up from the book), fwd toward the visitor
            local function put(t, side, up, w, h, roll, fwd)
                fwd = fwd or 0
                t:Set3DLocalDimensions(w / 100, h / 100)
                t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(ox + rx * side + fx * fwd, oy + up, oz + rz * side + fz * fwd))
                t:Set3DRenderSpaceOrientation(0, facing, roll or 0)
                t:SetHidden(false)
            end
            -- stretch a picture from point a to point b (side, up), width w cm; returns its length
            local function span(t, a1, a2, b1, b2, w, fwd)
                local ddx, ddy = b1 - a1, b2 - a2
                local L = math.sqrt(ddx * ddx + ddy * ddy)
                put(t, (a1 + b1) / 2, (a2 + b2) / 2, w, L, -math.atan2(ddx, ddy), fwd)
                return L
            end

            if kind == "anchor" then
                ------------------------------------------------ Molag Bal's Dark Anchor
                if forced or now >= st.nextPull then st.pullAt = now; st.nextPull = now + 8 + math.random() * 4 end
                local dip, jolt, reel, flare = 0, 0, 0, 0
                if st.pullAt then
                    local t = now - st.pullAt
                    if t < 0.9 then local u = t / 0.9; dip = 4 * u * u; reel = u; flare = u
                    elseif t < 1.25 then dip = 4; reel = 1; flare = 1; jolt = 1 - (t - 0.9) / 0.35
                    elseif t < 2.4 then local u = (t - 1.25) / 1.15; dip = 4 * (1 - u * u * (3 - 2 * u)); reel = 1; flare = 1 - u
                    else st.pullAt = nil end
                    st.reelOff = (st.reelBase or 0) + reel * 1.8           -- the chains run up into the ring
                    if not st.pullAt then st.reelBase = st.reelOff end
                end
                local shake = jolt > 0 and 0.6 * jolt * math.sin(now * 70) or 0
                -- (user, Dec 6: "almost cute") bigger and meaner: a 44 cm ring with long hooked claws, darkness
                -- boiling round it, heavy chains to big hooks, a violet glow pooling on the book underneath
                local W = 80 * gs                                       -- the (square) ring picture; the ring itself is ~55% of it
                local ringUp = (75 + 1.8 * math.sin(now * 0.7 + i) - dip) * gs
                local ringSide = shake
                local roll = 0.04 * math.sin(now * 0.35 + i)
                S.smoke:SetColor(0.05, 0.01, 0.07, 1)                     -- darkness bleeding out round the anchor
                S.smoke:SetAlpha(math.min(1, (0.45 + 0.1 * math.sin(now * 0.9 + i)) * bright))
                put(S.smoke, ringSide, ringUp - 4 * gs, 1.5 * W, 0.8 * W, 0.1 * math.sin(now * 0.3), -4)
                S.coreGlow:SetColor(0.55, 0.30, 1.0, 1)
                S.coreGlow:SetAlpha(math.min(1, (0.35 + 0.4 * flare + 0.08 * math.sin(now * 2 + i)) * bright))
                put(S.coreGlow, ringSide, ringUp, 0.95 * W, 0.55 * W, 0, -2)
                S.core:SetColor(1, 1, 1, 1)
                S.core:SetAlpha(math.min(1, (0.9 + 0.1 * flare) * bright))
                spin(S.core, -now * 0.6)
                put(S.core, ringSide, ringUp, 0.40 * W * (1 + 0.05 * flare), 0.145 * W * (1 + 0.05 * flare), roll, -1)
                S.ring:SetColor(1, 1, 1, 1)
                S.ring:SetAlpha(math.min(1, bright))
                put(S.ring, ringSide, ringUp - 0.158 * W, W, W, roll, 0)  -- the ring sits high in its square picture
                S.pool:SetColor(0.55, 0.25, 1.0, 1)                       -- its light pooling on the book
                S.pool:SetAlpha(math.min(1, (0.22 + 0.35 * flare) * bright))
                put(S.pool, 0, 3 * gs, 50 * gs, 16 * gs, 0, 1)
                -- heavy chains from the ring's underside to big hooks bitten into the book
                local mounts = {}
                for k, side in ipairs({ -1, 1 }) do
                    local mx, my = ringSide + side * 0.128 * W, ringUp - 0.089 * W
                    local hx, hy = side * 16 * gs, (7 + 0.5 * jolt * math.sin(now * 50 + k)) * gs
                    local c = S.chains[k]
                    c:SetColor(1, 1, 1, 1)
                    c:SetAlpha(math.min(1, bright))
                    local L = span(c, hx, hy, mx, my, 3.2 * gs, 0.5)
                    local links = L / (6.4 * gs)
                    local off = st.reelOff or 0
                    c:SetVertexUV(1, 0, off); c:SetVertexUV(2, 1, off); c:SetVertexUV(4, 0, off + links); c:SetVertexUV(8, 1, off + links)
                    local h = S.hooks[k]
                    h:SetColor(1, 1, 1, 1)
                    h:SetAlpha(math.min(1, bright))
                    put(h, hx, hy - 5.5 * gs, 13 * gs, 13 * gs, 0, 1)
                    mounts[k] = { mx, my, hx, hy }
                end
                -- live lightning: a fresh bolt each strike, strobing on-off-on, sometimes a burst of two or three
                if forced or now >= st.nextStrike then
                    st.strikeAt = now
                    st.nextStrike = now + 1.2 + math.random() * 2.2
                    st.burst = {}
                    local n = (math.random() < 0.3) and (2 + math.random(0, 1)) or 1
                    for k = 1, n do
                        st.burst[k] = { v = math.random(1, 4), flip = math.random() < 0.5, delay = (k - 1) * (0.08 + math.random() * 0.1),
                                        top = (math.random() - 0.5) * 22 * gs, foot = (math.random() - 0.5) * 18 * gs }
                    end
                end
                if st.strikeAt and st.burst then
                    local t = now - st.strikeAt
                    for k, B in ipairs(st.burst) do
                        local tb = t - B.delay
                        -- strobe: on 0-0.06, off, on 0.10-0.18, faint flicker to 0.30
                        local a = (tb >= 0 and tb < 0.06 and 1) or (tb >= 0.10 and tb < 0.18 and 0.9) or (tb >= 0.18 and tb < 0.30 and 0.35 * math.abs(math.sin(tb * 90))) or 0
                        if a > 0 then
                            local bt = S.bolts[k]
                            if bt._v ~= B.v then bt:SetTexture(HE.TEX .. "anchor_bolt" .. B.v .. ".dds"); bt._v = B.v end
                            plainUV(bt, B.flip)
                            bt:SetColor(0.85, 0.7, 1, 1)
                            bt:SetAlpha(math.min(1, a * bright))
                            span(bt, B.foot, 4 * gs, ringSide + B.top * 0.6, ringUp - 0.12 * W, 10 * gs, 2)
                            -- a flash where it lands
                            S.flash:SetColor(0.65, 0.45, 1, 1)
                            S.flash:SetAlpha(math.min(1, 0.5 * a * bright))
                            put(S.flash, B.foot, 5 * gs, 22 * gs, 14 * gs, 0, 1)
                        end
                    end
                    -- sparks spitting from the first strike's landing spot
                    local B = st.burst[1]
                    if t < 0.6 and B then
                        for k, sp in ipairs(S.sparks) do
                            local ang = (k / #S.sparks) * math.pi + 0.2 * math.sin(k * 7.1 + st.strikeAt)
                            local u = t / 0.6
                            local r = 9 * gs * u * (0.6 + 0.4 * math.sin(k * 3.3))
                            sp:SetColor(0.9, 0.8, 1, 1)
                            sp:SetAlpha(math.min(1, (1 - u) * 1.2 * bright))
                            put(sp, B.foot + math.cos(ang) * r, 4 * gs + math.sin(ang) * r - 10 * gs * u * u, 2.2 * gs, 2.2 * gs, 0, 2)
                        end
                    end
                end
                -- arcs crawling down the chains while the anchor jolts and settles
                if st.pullAt and now - st.pullAt > 0.8 and now - st.pullAt < 2.0 then
                    local t = now - st.pullAt - 0.8
                    for k, arc in ipairs(S.arcs) do
                        local m = mounts[(k - 1) % 2 + 1]
                        local u = (t * 1.4 + (k > 2 and 0.45 or 0)) % 1                 -- position down the chain
                        local x1, y1 = m[1] + (m[3] - m[1]) * u, m[2] + (m[4] - m[2]) * u
                        local u2 = math.min(1, u + 0.12)
                        local x2, y2 = m[1] + (m[3] - m[1]) * u2, m[2] + (m[4] - m[2]) * u2
                        plainUV(arc, math.floor(now * 20 + k) % 2 == 0)                  -- flickers by flipping
                        arc:SetColor(0.8, 0.6, 1, 1)
                        arc:SetAlpha(math.min(1, (0.6 + 0.4 * math.sin(now * 40 + k)) * bright))
                        span(arc, x2, y2, x1, y1, 2.4 * gs, 1.5)
                    end
                end

            elseif kind == "mara" then
                ------------------------------------------------ Mara's rings
                local P = 10
                local t = (now + i * 2.3) % P
                local function smooth(u) u = math.max(0, math.min(1, u)); return u * u * (3 - 2 * u) end
                local w                                                        -- 0 apart .. 1 linked
                if t < 3 then w = 0 elseif t < 4.5 then w = smooth((t - 3) / 1.5) elseif t < 7.5 then w = 1 else w = 1 - smooth((t - 7.5) / 2.5) end
                local D = 9 * gs                                               -- each ring 9 cm across
                local cy = (24 + 1.2 * math.sin(now * 0.8 + i)) * gs            -- kept low over the book, like the orrery
                -- (fixed Dec 6: the old "orbit * (1 - w)" swept through dozens of turns while they linked - the rings went
                -- frantic) now a slow, continuous half-turn while they part and another as they come back together
                local ang
                if t < 3 then ang = math.pi + math.pi * t / 3                 -- coming round to side by side
                elseif t < 7.5 then ang = 0                                   -- linked
                else ang = math.pi * (t - 7.5) / 2.5 end                      -- drifting apart
                local dist = 14 * gs * (1 - w) + 0.62 * D * w
                local ax, ay = -math.cos(ang) * dist / 2, -math.sin(ang) * dist / 2 * 0.45
                local roll = 0.08 * math.sin(now * 0.7 + i) * w
                S.maraGlow:SetColor(1, 0.82, 0.6, 1)
                S.maraGlow:SetAlpha(math.min(1, (0.18 + 0.35 * w + 0.05 * math.sin(now * 2.1)) * bright))
                put(S.maraGlow, 0, cy, 34 * gs, 26 * gs, 0, -2)
                for _, r in ipairs({ S.maraA, S.maraB, S.maraAh }) do r:SetColor(1, 1, 1, 1); r:SetAlpha(math.min(1, bright)) end
                put(S.maraA, ax, cy + ay, D, D, roll, 0)
                put(S.maraB, -ax, cy - ay, D, D, roll, 0.3)
                if w > 0.6 then put(S.maraAh, ax, cy + ay, D, D, roll, 0.6) end
                if w > 0.85 then                                               -- a few warm sparks rising from the link
                    for k, sp in ipairs(S.maraSparks) do
                        local u = (now / 1.8 + sp.ph) % 1
                        sp:SetColor(1, 0.9, 0.6, 1)
                        sp:SetAlpha(math.min(1, math.min(u * 5, 1 - u) * 0.9 * bright))
                        put(sp, sp.x * gs + 1.5 * math.sin(now * 2 + k), cy + (2 + 16 * u) * gs, 1.6 * gs, 1.6 * gs, 0, 1)
                    end
                end

            elseif kind == "sheo" then
                ------------------------------------------------ Sheogorath's butterflies
                local dt = math.max(0, math.min(0.1, now - (st.last or now))); st.last = now
                if not st.flies then
                    st.flies = {}
                    for k = 1, #S.flies do
                        st.flies[k] = { x = (math.random() - 0.5) * 40, y = 15 + math.random() * 35, z = (math.random() - 0.5) * 16,
                                        tx = 0, ty = 30, tz = 0, retarget = 0, mode = "fly", roll = 0, ph = math.random() * 10,
                                        hist = {}, histT = 0 }
                    end
                    st.nextLand = now + 4 + math.random() * 4
                end
                if now >= st.nextLand then                                         -- one comes down to rest on the cover
                    local k = math.random(1, #st.flies)
                    local F = st.flies[k]
                    if F.mode == "fly" then F.mode = "land"; F.tx, F.ty, F.tz = (math.random() - 0.5) * 12, 4.5, 0 end
                    st.nextLand = now + 10 + math.random() * 6
                end
                for k, F in ipairs(st.flies) do
                    local P = S.flies[k]
                    if F.mode == "fly" and now >= F.retarget then                  -- a new whim every second or two
                        F.tx, F.ty, F.tz = (math.random() - 0.5) * 56, 10 + math.random() * 45, (math.random() - 0.5) * 24
                        F.retarget = now + 0.8 + math.random() * 1.7
                    end
                    local ox0, oy0 = F.x, F.y
                    if F.mode == "sit" then
                        if now >= F.leaveAt then F.mode = "fly"; F.retarget = 0 end
                    else
                        local rate = (F.mode == "land") and 2.2 or 1.4
                        local j = (F.mode == "land") and 0 or 1
                        F.x = F.x + (F.tx - F.x) * math.min(1, dt * rate) + j * 9 * dt * math.sin(now * 3.1 + F.ph)
                        F.y = F.y + (F.ty - F.y) * math.min(1, dt * rate) + j * 7 * dt * math.sin(now * 4.3 + F.ph * 2)
                        F.z = F.z + (F.tz - F.z) * math.min(1, dt * rate)
                        if F.mode == "land" and math.abs(F.x - F.tx) + math.abs(F.y - F.ty) < 0.6 then
                            F.mode = "sit"; F.leaveAt = now + 4 + math.random() * 2; F.roll = (math.random() - 0.5) * 0.8
                        end
                        local vx, vy = F.x - ox0, F.y - oy0
                        if vx * vx + vy * vy > 1e-6 then
                            local want = -math.atan2(vx, vy)
                            local dd = (want - F.roll + math.pi) % (2 * math.pi) - math.pi
                            F.roll = F.roll + dd * math.min(1, dt * 8)
                        end
                    end
                    -- wings: a fast flutter in flight (open, half, closed, half...), a slow open-and-close at rest
                    local frame
                    if F.mode == "sit" then
                        local w = 0.5 + 0.5 * math.sin(now * 1.6 + F.ph)
                        frame = (w > 0.66) and 1 or ((w > 0.33) and 2 or 3)
                    else
                        local seq = { 1, 2, 3, 2 }
                        frame = seq[math.floor((now + F.ph) * 36) % 4 + 1]
                    end
                    local size = 5.5 * gs * (1 + 0.012 * F.z)
                    for j2, pic in ipairs(P.pics) do
                        if j2 == frame then
                            pic:SetColor(1, 1, 1, 1)
                            pic:SetAlpha(math.min(1, bright))
                            put(pic, F.x * gs, F.y * gs, size, size, F.roll, F.z * gs + 2)
                        end
                    end
                    -- gold glitter left behind in the air
                    if now - F.histT > 0.07 and F.mode ~= "sit" then
                        F.histT = now
                        table.insert(F.hist, 1, { F.x, F.y - 1, F.z })
                        if #F.hist > #P.trail then table.remove(F.hist) end
                    end
                    for j2, gl in ipairs(P.trail) do
                        local hp = F.hist[j2]
                        if hp and F.mode ~= "sit" then
                            gl:SetColor(1, 0.9, 0.55, 1)
                            gl:SetAlpha(math.min(1, (1 - j2 / (#P.trail + 1)) * 0.8 * bright))
                            put(gl, hp[1] * gs, hp[2] * gs, (1.4 - 0.2 * j2) * gs, (1.4 - 0.2 * j2) * gs, 0, hp[3] * gs + 1)
                        end
                    end
                end

            else
                ------------------------------------------------ the Aedra orrery
                local nine = key == "aedranine"
                local cy = 20 * gs                                              -- low over the cover (user: "press the floating bits down closer to the book")
                local tilt = 0.32
                local beat = 0.5 + 0.5 * math.sin(now * 0.8 + i)
                S.sun:SetColor(1, 0.85, 0.55, 1)
                S.sun:SetAlpha(math.min(1, (0.35 + 0.1 * beat) * bright))
                put(S.sun, 0, cy, 22 * gs, 22 * gs, 0, 0)
                S.sunCore:SetColor(1, 0.97, 0.85, 1)
                S.sunCore:SetAlpha(math.min(1, (0.6 + 0.15 * beat) * bright))
                put(S.sunCore, 0, cy, 7 * gs, 7 * gs, 0, 0.5)
                for k, st2 in ipairs(S.stars) do                                   -- stars of Aetherius
                    local tw = math.max(0, math.sin((now * st2.sp + st2.ph) * 2 * math.pi)) ^ 4
                    if tw > 0.02 then
                        st2:SetColor(0.9, 0.88, 1, 1)
                        st2:SetAlpha(math.min(1, tw * 0.9 * bright))
                        put(st2, st2.sx * 70 * gs, cy + st2.sy * 60 * gs, (1.2 + 1.8 * tw) * gs, (1.2 + 1.8 * tw) * gs, 0, -3)
                    end
                end
                local count = nine and 9 or 8
                for k = 1, count do
                    local name, col = PLANETS[k][1], PLANETS[k][2]
                    local R = (6 + 3.1 * k) * gs
                    local faint = 1
                    if name == "Talos" then faint = 0.25 + 0.3 * (0.5 + 0.5 * math.sin(now * 0.25)) end   -- comes and goes
                    local ob = S.orbits[k]
                    ob:SetColor(0.75, 0.72, 1, 1)
                    ob:SetAlpha(math.min(1, 0.22 * faint * bright))
                    put(ob, 0, cy, 2 * R, 2 * R * tilt, 0, -2)
                    local pl = S.planets[k]
                    local a = pl.a0 + now * 1.6 / (k ^ 1.25)                        -- inner planets faster
                    local far = math.sin(a)                                         -- +1 = far side of the orbit
                    local size = (1.6 + 0.12 * k) * gs * (1 - 0.12 * far)
                    pl:SetColor(col[1], col[2], col[3], 1)
                    pl:SetAlpha(math.min(1, (1 - 0.25 * math.max(0, far)) * faint * bright))
                    pl:SetDrawLevel(far > 0 and 1 or 3)                             -- behind the sun on the far side
                    put(pl, R * math.cos(a), cy + R * tilt * far, size, size, 0, far > 0 and -1 or 1)
                end
            end
        end
    end
end

---------------------------------------------------------------- commands
local mainSlash = SLASH_COMMANDS["/ephemera"]
SLASH_COMMANDS["/ephemera"] = function(arg)
    local cmd, rest = zo_strtrim(arg or ""):match("^(%S*)%s*(.-)$")
    if zo_strlower(cmd or "") == "anchor" then
        force = true
        say("The anchor pulls...")
        return
    end
    return mainSlash(arg)
end

EVENT_MANAGER:RegisterForEvent("HousersEphemeraPlanes", EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= "HousersEphemera" then return end
    EVENT_MANAGER:UnregisterForEvent("HousersEphemeraPlanes", EVENT_ADD_ON_LOADED)
    world = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraPlanesWorld")
    world:SetHidden(false); world:SetDimensions(1, 1); world:SetMouseEnabled(false); world:SetClampedToScreen(false)
    world:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, -10, -10)
    world:Create3DRenderSpace(); world:SetDrawLayer(DL_BACKGROUND); world:SetDrawTier(DT_LOW)
    EVENT_MANAGER:RegisterForEvent("HousersEphemeraPlanes", EVENT_PLAYER_ACTIVATED, function() refresh(); state = {} end)
    EVENT_MANAGER:RegisterForUpdate("HousersEphemeraPlanesDraw", 0, draw)
end)
