-- Houser's Ephemera: creepy-crawlies and gore (user ideas, Dec 6 2026, for scary builds).
--   centipede  "Centipede"                 a rust-red centipede crawls round the paper, legs rippling down
--                                          its body; now and then it stops and lifts its head, feelers
--                                          twitching. Walk up close and it scurries.
--   wormcult   "Worm Cult grave worms"     grave worms inch and wriggle across the paper over a sickly
--                                          purple-green necromantic light, motes rising; one sometimes
--                                          rears up and sways.
--   heart      "A heart, still beating"    a cut-out heart lying on its side on the paper in a pool of its
--                                          own blood, beating (lub-dub) in a red glow, now and then spurting;
--                                          it beats faster when someone comes close.
-- Test: /ephemera glow centipede | wormcult | heart ;  /ephemera crawl  (startle them now)
local HE = HousersEphemera
local ADD, MIX = TEX_BLEND_MODE_ADD, TEX_BLEND_MODE_ALPHA

HE.GLOWS.centipede = { pulse = 0.4, depth = 0.1, layers = { {1.00, 0.55, 0.25, 0.02, ADD}, {0.90, 0.45, 0.20, 0.012, ADD}, {1.00, 0.65, 0.35, 0.008, ADD} } }   -- always 3 layers
HE.GLOWS.wormcult  = { pulse = 0.6, depth = 0.2, layers = { {0.55, 0.30, 0.75, 0.05, ADD}, {0.40, 0.80, 0.35, 0.03, ADD}, {0.04, 0.02, 0.05, 0.25, MIX} } }
HE.GLOWS.heart     = { pulse = 0.9, depth = 0.2, layers = { {1.00, 0.10, 0.10, 0.06, ADD}, {0.80, 0.05, 0.05, 0.04, ADD}, {1.00, 0.25, 0.15, 0.03, ADD} } }
local KIND = { centipede = "centipede", wormcult = "worms", heart = "heart" }
local NEW = { { "centipede", "Centipede" }, { "wormcult", "Worm Cult grave worms" }, { "heart", "A heart, still beating" } }
for _, n in ipairs(NEW) do
    local have = false
    for _, o in ipairs(HE.GLOW_ORDER) do if o == n[1] then have = true end end
    if not have then table.insert(HE.GLOW_ORDER, n[1]) end
end
if HE.GLOW_CHOICES then
    for _, n in ipairs(NEW) do
        local have = false
        for _, c in ipairs(HE.GLOW_CHOICES) do if c.key == n[1] then have = true end end
        if not have then table.insert(HE.GLOW_CHOICES, { key = n[1], label = n[2] }) end
    end
end

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end
local function rnd(a, b) return a + math.random() * (b - a) end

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
local function plainUV(t, flip)
    if flip then t:SetVertexUV(1, 1, 0); t:SetVertexUV(2, 0, 0); t:SetVertexUV(4, 1, 1); t:SetVertexUV(8, 0, 1)
    else t:SetVertexUV(1, 0, 0); t:SetVertexUV(2, 1, 0); t:SetVertexUV(4, 0, 1); t:SetVertexUV(8, 1, 1) end
end

local CSEGS, WORMS, WSEGS, DROPS, MOTES = 18, 5, 1, 3, 6
local UPW, LIEW, MOUND = 4, 3, 7
local HLAYERS = 9
local function slotFor(i)
    local s = slots[i]
    if s then return s end
    s = {}
    -- centipede: head, body segments (two leg frames each), tail
    s.cHead = make3D("cent_head.dds", MIX, 5)
    s.cTail = make3D("cent_tail.dds", MIX, 4)
    s.cShadows = {}
    for k = 1, 6 do s.cShadows[k] = make3D("glow.dds", MIX, 2) end
    s.wShadows = {}
    for w = 1, WORMS do s.wShadows[w] = make3D("glow.dds", MIX, 2) end
    s.cSegs = {}
    for k = 1, CSEGS do s.cSegs[k] = { make3D("cent_seg_a.dds", MIX, 4), make3D("cent_seg_b.dds", MIX, 4) } end
    -- worms
    s.wGlow = make3D("glow.dds", ADD, 1)
    s.wDark = make3D("glow.dds", MIX, 1)
    s.worms = {}
    for w = 1, WORMS do
        s.worms[w] = {}
        for k = 1, WSEGS do s.worms[w][k] = make3D("worm_seg.dds", MIX, 3) end
    end
    -- (user, 17:33: refs of thick ringed worms, and worms poking out of a mound of grave dirt)
    s.mound = {}
    for j = 1, MOUND do s.mound[j] = make3D("dirt.dds", MIX, 1 + j) end
    s.upW, s.lieW = {}, {}
    for w = 1, UPW do s.upW[w] = { make3D("wormup_a.dds", MIX, 10), make3D("wormup_b.dds", MIX, 10), make3D("wormup_c.dds", MIX, 10) } end
    for w = 1, LIEW do s.lieW[w] = { make3D("wormlie_a.dds", MIX, 9), make3D("wormlie_b.dds", MIX, 9), make3D("wormlie_c.dds", MIX, 9) } end
    s.motes = {}
    for k = 1, MOTES do s.motes[k] = make3D("glint.dds", ADD, 2); s.motes[k].ph = k / MOTES; s.motes[k].x = rnd(-14, 14) end
    -- heart
    s.hGlow = make3D("glow.dds", ADD, 1)
    s.hCore = make3D("glow.dds", ADD, 2)
    s.hPool = make3D("glow.dds", MIX, 1)
    s.heart = make3D("heart.dds", MIX, 4)
    -- (user, 17:16: "it's flat") the heart is now a stack of flat slices lying on the paper, smaller towards
    -- the top like a dome, darker underneath, so from any angle it has thickness and bulk
    s.hLayers = {}
    for j = 1, HLAYERS do s.hLayers[j] = make3D("heart.dds", MIX, 3 + j) end
    s.drops, s.splats = {}, {}
    for k = 1, DROPS do s.drops[k] = make3D("blood_drop.dds", MIX, 5); s.splats[k] = make3D("glow.dds", MIX, 2) end
    slots[i] = s
    return s
end

local function refresh()
    if not world then return end
    world:Destroy3DRenderSpace(); world:Create3DRenderSpace()
    for _, t in ipairs(all) do t:Destroy3DRenderSpace(); t:Create3DRenderSpace(); t:Set3DRenderSpaceUsesDepthBuffer(false) end
end

---------------------------------------------------------------- a body that follows its head's trail
-- T = { x, y, z (the head), hist = { {x,y,z}, ... } newest first }
local function trailPush(T, step)
    local h = T.hist[1]
    if not h then T.hist[1] = { T.x, T.y, T.z }; return end
    local dx, dy, dz = T.x - h[1], T.y - h[2], T.z - h[3]
    if dx * dx + dy * dy + dz * dz >= step * step then
        table.insert(T.hist, 1, { T.x, T.y, T.z })
        if #T.hist > T.maxHist then table.remove(T.hist) end
    end
end
-- the point `dist` cm back along the trail from the head
local function trailAt(T, dist)
    local ax, ay, az = T.x, T.y, T.z
    local left = dist
    for _, p in ipairs(T.hist) do
        local dx, dy, dz = p[1] - ax, p[2] - ay, p[3] - az
        local L = math.sqrt(dx * dx + dy * dy + dz * dz)
        if L >= left and L > 0 then
            local u = left / L
            return ax + dx * u, ay + dy * u, az + dz * u
        end
        left = left - L
        ax, ay, az = p[1], p[2], p[3]
    end
    return ax, ay, az
end

local state = {}
local forceStartle = false

local function inGameView()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

-- the lub-dub: a strong beat, then a softer one, then rest (0..1)
local function beat(u)
    local function bump(c, w) local d = (u - c) / w; return math.exp(-d * d) end
    return math.min(1, bump(0.07, 0.05) + 0.6 * bump(0.30, 0.05))
end

local function draw()
    if not world then return end
    for _, t in ipairs(all) do t:SetHidden(true) end
    if not HE.sv or HE.sv.sparkles == false or HE._glowTest or not HE.papers or #HE.papers == 0 or not inGameView() then return end
    local now = GetFrameTimeSeconds()
    local facing = GetPlayerCameraHeading() + math.pi
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    local gs, brightAll = HE.sv.glowSize or 1, HE.sv.glowBright or 1
    local startle = forceStartle; forceStartle = false
    for i, e in ipairs(HE.papers) do
        local paper = HE.GetPaper(e.n)
        local key = (HE.sv.glowPreview and HE.GLOWS[HE.sv.glowPreview]) and HE.sv.glowPreview or (paper and paper.glow)
        local kind = KIND[key or ""]
        if paper and kind then
            local S = slotFor(i)
            local idk = Id64ToString(e.id) .. kind
            local st = state[idk]
            if not st then st = { last = now }; state[idk] = st end
            local dt = math.max(0, math.min(0.1, now - st.last)); st.last = now
            local dx, dz = px - e.x, pz - e.z
            local len = math.max(1, math.sqrt(dx * dx + dz * dz))
            local fx, fz, rx, rz = dx / len, dz / len, dz / len, -dx / len
            local bright = (1 - math.max(0, math.min(1, (len - 500) / 700))) * brightAll
            local pull = math.min(8, len * 0.5) + 3
            local ox, oy, oz = e.x + fx * pull, e.y, e.z + fz * pull
            local function put(t, side, up, w, h, roll, fwd, pitch)
                fwd = fwd or 0
                t:Set3DLocalDimensions(w / 100, h / 100)
                t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(ox + rx * side + fx * fwd, oy + up, oz + rz * side + fz * fwd))
                t:Set3DRenderSpaceOrientation(pitch or 0, facing, roll or 0)
                t:SetHidden(false)
            end
            local FLAT = math.pi / 2                                              -- pitch that lays a picture flat on the paper
            local near = len < 250
            local arrived = (near and not st.wasNear) or startle
            st.wasNear = near

            if kind == "centipede" then
                ------------------------------------------------ Centipede
                local size = 6 * gs
                local feet = 0.4 * gs + 0.36 * size                            -- legs on the paper, not floating (user, 17:02)
                local spacing = 0.30 * size / gs                                -- overlapping plates: one armoured body, not beads (17:14)
                if not st.T then
                    st.T = { x = 0, y = 0, z = 0, hist = {}, maxHist = 120 }
                    st.a, st.legT, st.nextPause, st.dir = rnd(0, 6.28), 0, now + rnd(5, 9), (math.random() < 0.5) and 1 or -1
                    st.flips = {}
                    -- lay its body out behind it along the loop it's about to walk
                    for k = 60, 0, -1 do
                        local a = st.a - st.dir * k * 0.02
                        st.T.x, st.T.z = 17 * math.cos(a), 5 * math.sin(a)
                        trailPush(st.T, 0.4)
                    end
                end
                if arrived then st.scurry = now + 3; st.pauseUntil = nil end
                local speed = 6
                if st.scurry and now < st.scurry then speed = 22 end
                local paused = st.pauseUntil and now < st.pauseUntil
                if not paused and now >= st.nextPause and not (st.scurry and now < st.scurry) then
                    st.pauseStart = now; st.pauseUntil = now + rnd(1.8, 3); st.nextPause = st.pauseUntil + rnd(7, 13)
                    if math.random() < 0.3 then st.dir = -st.dir end              -- sometimes turns back after a pause
                    paused = true
                end
                if paused then speed = 0 end
                -- round an oval loop on the paper (radius ~17 cm across, 5 cm deep), wobbling as it goes
                local R = 17
                st.a = st.a + st.dir * speed * dt / R
                local T = st.T
                T.x = 17 * math.cos(st.a) + 1.2 * math.sin(st.a * 5)
                T.z = 5 * math.sin(st.a)
                T.y = 0
                trailPush(T, 0.4)
                st.legT = st.legT + dt * speed * 0.9
                local lift = 0
                if paused then lift = math.min(1, (now - st.pauseStart) * 3, (st.pauseUntil - now) * 3) end
                -- body segments, then the tail, each facing along the trail
                local function seg(t, dist, k, sz, flipDefault)
                    local x, y, z = trailAt(T, dist)
                    local x2 = trailAt(T, math.max(0, dist - spacing))
                    local flip = st.flips[k]
                    if math.abs(x2 - x) > spacing * 0.15 then flip = (x2 < x) end         -- pictures face right
                    if flip == nil then flip = flipDefault end
                    st.flips[k] = flip
                    plainUV(t, flip)
                    t:SetColor(1, 1, 1, 1); t:SetAlpha(math.min(1, bright))
                    local bob = 0.15 * math.sin(st.legT * 2 + k)
                    put(t, x * gs, feet + (y + bob) * gs, sz, sz, 0, z * gs + 1)
                    return flip
                end
                local headFlip = false
                for k = 1, CSEGS do
                    local f = (math.floor(st.legT + k * 0.5) % 2) + 1
                    seg(S.cSegs[k][f], k * spacing, k, size, headFlip)
                end
                seg(S.cTail, (CSEGS + 1) * spacing, CSEGS + 1, size, headFlip)
                for k = 1, 6 do                                                -- a soft shadow under the body, so it sits ON the page
                    local x, _, z = trailAt(T, (k - 1) * 2.6 * spacing)
                    local sh = S.cShadows[k]
                    sh:SetColor(0, 0, 0, 1); sh:SetAlpha(math.min(1, 0.45 * bright))
                    put(sh, x * gs, 0.3 * gs, 3.2 * spacing * gs, 1.6 * gs, 0, z * gs + 0.8)
                end
                -- head, raised and tilted while it pauses, feelers twitching
                local hx2 = trailAt(T, spacing)
                local hFlip = st.flips.head
                if math.abs(T.x - hx2) > spacing * 0.15 then hFlip = (T.x < hx2) end
                if hFlip == nil then hFlip = false end
                st.flips.head = hFlip
                plainUV(S.cHead, hFlip)
                S.cHead:SetColor(1, 1, 1, 1); S.cHead:SetAlpha(math.min(1, bright))
                local tw = paused and (0.06 * math.sin(now * 23) + 0.04 * math.sin(now * 37)) or 0
                local tilt = (hFlip and -1 or 1) * (0.35 * lift) + tw
                put(S.cHead, T.x * gs, feet + (T.y + 2.2 * lift) * gs, size, size, tilt, T.z * gs + 1)

            elseif kind == "worms" then
                ------------------------------------------------ Worm Cult grave worms
                local beatW = 0.5 + 0.5 * math.sin(now * 0.9 + i)
                S.wGlow:SetColor(0.45, 0.25, 0.70, 1)                         -- necromantic violet light on the paper
                S.wGlow:SetAlpha(math.min(1, (0.22 + 0.10 * beatW) * bright))
                put(S.wGlow, 0, 6 * gs, 54 * gs, 22 * gs, 0, -2)
                S.wDark:SetColor(0.02, 0.05, 0.02, 1)                         -- grave-damp darkness round it
                S.wDark:SetAlpha(math.min(1, 0.30 * bright))
                put(S.wDark, 0, 4 * gs, 64 * gs, 18 * gs, 0, -3)
                for k, m in ipairs(S.motes) do                                -- sickly green motes drifting up
                    local u = (now / 4 + m.ph) % 1
                    m:SetColor(0.55, 1.0, 0.45, 1)
                    m:SetAlpha(math.min(1, math.sin(u * math.pi) * 0.7 * bright))
                    put(m, (m.x + 2 * math.sin(now + k * 3)) * gs, (2 + 26 * u) * gs, 1.4 * gs, 1.4 * gs, 0, 0)
                end
                -- (user, 17:33: still a miss -> refs: thick ringed fleshy worms, worms poking out of a grave-dirt mound)
                -- A mound of grave dirt (flat clods stacked into a dome, like the heart) with fat worms rising out of
                -- it, wriggling and sinking back, and a few more crawling over the page around it.
                local R, Hm = 14, 5                                               -- mound radius and height, cm
                for j = 1, MOUND do
                    local u = (j - 1) / (MOUND - 1)
                    local r = R * math.sqrt(math.max(0.04, 1 - (u * 0.92) ^ 2))
                    local shade = 0.55 + 0.45 * u
                    local t = S.mound[j]
                    t:SetColor(shade, shade, shade, 1); t:SetAlpha(math.min(1, bright))
                    put(t, (0.6 * math.sin(j * 2.1)) * gs, (0.3 + u * Hm) * gs, 2.2 * r * gs, 2.2 * r * gs * 0.8, 0, 1 + 0.5 * math.cos(j * 1.7), FLAT)
                end
                local function surface(x, z)                                      -- height of the mound at (x, z)
                    local dd = math.sqrt(x * x + (z * 1.25) ^ 2) / R
                    return 0.3 + Hm * math.sqrt(math.max(0, 1 - dd * dd))
                end
                st.U = st.U or {}
                if arrived then for _, U in ipairs(st.U) do if U.phase == "rise" or U.phase == "up" then U.phase, U.t0 = "sink", now - 0.5 end end end
                local h = 9 * gs                                                  -- an upright worm picture, base at the bottom
                for w = 1, UPW do
                    local U = st.U[w]
                    if not U then U = { phase = "wait", t0 = now, wait = rnd(0, 2.5) }; st.U[w] = U end
                    local age = now - U.t0
                    if U.phase == "wait" and age >= U.wait then
                        local a, rr = rnd(0, 6.28), rnd(2, 8)
                        U.x, U.z, U.flip, U.ph = rr * math.cos(a), rr * math.sin(a) * 0.6, math.random() < 0.5, rnd(0, 6)
                        U.phase, U.t0, U.hold = "rise", now, rnd(2.5, 5); age = 0
                    elseif U.phase == "rise" and age >= 1.2 then U.phase, U.t0 = "up", now; age = 0
                    elseif U.phase == "up" and age >= U.hold then U.phase, U.t0 = "sink", now; age = 0
                    elseif U.phase == "sink" and age >= 1.0 then U.phase, U.t0, U.wait = "wait", now, rnd(0.8, 3); age = 0 end
                    local f = 0
                    if U.phase == "rise" then f = age / 1.2 elseif U.phase == "up" then f = 1 elseif U.phase == "sink" then f = 1 - age / 1.0 end
                    f = math.max(0, math.min(1, f))
                    if f > 0.02 then
                        local seq = { 1, 2, 3, 2 }
                        local fr = seq[math.floor((now + U.ph) * 2.6) % 4 + 1]
                        local t = S.upW[w][fr]
                        local u0, u1 = 0, 1
                        if U.flip then u0, u1 = 1, 0 end
                        t:SetVertexUV(1, u0, 0); t:SetVertexUV(2, u1, 0); t:SetVertexUV(4, u0, f); t:SetVertexUV(8, u1, f)   -- only the part above the dirt
                        t:SetColor(1, 1, 1, 1); t:SetAlpha(math.min(1, bright))
                        local base = surface(U.x, U.z) - 0.6
                        put(t, U.x * gs, base * gs + h * f / 2, h, h * f, 0.08 * math.sin(now * 1.7 + U.ph), U.z * gs + 2)
                    end
                end
                -- worms crawling over the page round the mound, lying flat, slowly writhing
                st.L = st.L or {}
                for w = 1, LIEW do
                    local Lw = st.L[w]
                    if not Lw then
                        Lw = { x = rnd(-16, 16), z = ({ 9, -8, 10 })[w], dir = (math.random() < 0.5) and 1 or -1, ph = rnd(0, 6) }
                        st.L[w] = Lw
                    end
                    local v = ((st.hurryUntil or 0) > now) and 3.5 or 1.0
                    local pulse = 0.3 + 0.7 * math.max(0, math.sin(now * 2 + Lw.ph)) ^ 2
                    Lw.x = Lw.x + Lw.dir * v * pulse * dt
                    if Lw.x > 17 then Lw.dir = -1 elseif Lw.x < -17 then Lw.dir = 1 end
                    local seq = { 1, 2, 3, 2 }
                    local fr = seq[math.floor((now + Lw.ph) * 1.8) % 4 + 1]
                    for k = 1, 3 do
                        local t = S.lieW[w][k]
                        if k == fr then
                            if Lw.dir > 0 then t:SetVertexUV(1, 0, 0); t:SetVertexUV(2, 1, 0); t:SetVertexUV(4, 0, 1); t:SetVertexUV(8, 1, 1)
                            else t:SetVertexUV(1, 1, 0); t:SetVertexUV(2, 0, 0); t:SetVertexUV(4, 1, 1); t:SetVertexUV(8, 0, 1) end
                            t:SetColor(1, 1, 1, 1); t:SetAlpha(math.min(1, bright))
                            put(t, Lw.x * gs, 0.5 * gs, 10 * gs, 10 * gs, 0, Lw.z * gs + 1, FLAT)
                        end
                    end
                end
                if arrived then st.hurryUntil = now + 2.5 end

            else
                ------------------------------------------------ A heart, still beating
                -- (user, Dec 6 17:01: lying on its side ON the book, not floating)
                local period = near and 0.62 or 0.95                              -- it beats faster when you come close
                st.phase = ((st.phase or 0) + dt / period) % 1
                local b = beat(st.phase)
                local size = 23 * gs                                              -- fist-sized (user, 17:25: "this one is small")
                local H = 7 * gs                                                -- how tall the heart's mound stands
                local swell = 1 + 0.08 * b
                local cy = 1 * gs
                S.hPool:SetColor(0.35, 0.0, 0.01, 1)                               -- the blood it lies in, flat on the page, spreading each beat
                S.hPool:SetAlpha(math.min(1, (0.70 + 0.1 * b) * bright))
                put(S.hPool, 0, 0.3 * gs, (34 + 3 * b) * gs, (26 + 2 * b) * gs, 0, 1.5, FLAT)
                S.hGlow:SetColor(1, 0.08, 0.06, 1)                                 -- a red glow over it, pulsing
                S.hGlow:SetAlpha(math.min(1, (0.25 + 0.45 * b) * bright))
                put(S.hGlow, 0, 8 * gs, (46 + 10 * b) * gs, (34 + 8 * b) * gs, 0, -2)
                S.hCore:SetColor(1, 0.25, 0.15, 1)
                S.hCore:SetAlpha(math.min(1, (0.12 + 0.30 * b) * bright))
                put(S.hCore, 0, 5 * gs, 26 * gs, 16 * gs, 0, -1)
                -- the slices: a dome profile, darker and redder below, the top one lit; all swell on the beat
                local hh = H * (1 + 0.15 * b)
                for j = 1, HLAYERS do
                    local u = (j - 1) / (HLAYERS - 1)
                    local r = math.sqrt(math.max(0.05, 1 - (u * 0.92) ^ 2))
                    local shade = 0.40 + 0.60 * u
                    local t = S.hLayers[j]
                    t:SetColor(shade, shade * (1 - 0.1 * b), shade * (1 - 0.1 * b), 1)
                    t:SetAlpha(math.min(1, bright))
                    local sz = size * swell * r
                    put(t, 0, cy + u * hh, sz, sz, 0, 1.5, FLAT)
                end
                cy = cy + hh * 0.6                                                 -- spurts leave from up on the heart
                -- now and then, on a beat, a little spurt of blood from a cut vessel that spatters the page
                st.drops = st.drops or {}
                local onBeat = st.phase < (st.prevPhase or 0) ; st.prevPhase = st.phase
                if onBeat and (not st.nextDrip or now >= st.nextDrip) then
                    for k = 1, DROPS do
                        if not st.drops[k] then
                            st.drops[k] = { x = rnd(5, 8) / gs, y = (cy / gs) + 2, vx = rnd(6, 16), vy = rnd(25, 40) }
                            break
                        end
                    end
                    st.nextDrip = now + rnd(1.5, 4)
                end
                for k = 1, DROPS do
                    local D = st.drops[k]
                    if D then
                        if not D.landed then
                            D.vy = D.vy - 400 * dt
                            D.x, D.y = D.x + D.vx * dt, D.y + D.vy * dt
                            S.drops[k]:SetColor(1, 1, 1, 1); S.drops[k]:SetAlpha(math.min(1, bright))
                            put(S.drops[k], D.x * gs, D.y * gs, 1.0 * gs, 1.3 * gs, -math.atan2(D.vx, D.vy) + math.pi, 2)
                            if D.y <= 1.2 then D.landed = now end
                        else
                            local u = (now - D.landed) / 1.5
                            if u >= 1 then st.drops[k] = nil
                            else
                                S.splats[k]:SetColor(0.45, 0.0, 0.01, 1)
                                S.splats[k]:SetAlpha(math.min(1, (1 - u) * 0.8 * bright))
                                put(S.splats[k], D.x * gs, 0.4 * gs, (1.5 + 1.5 * math.min(1, u * 4)) * gs, (1.2 + 1.2 * math.min(1, u * 4)) * gs, 0, 1.2 + (D.z or 0), FLAT)
                            end
                        end
                    end
                end
            end
        end
    end
end

---------------------------------------------------------------- commands
local mainSlash = SLASH_COMMANDS["/ephemera"]
SLASH_COMMANDS["/ephemera"] = function(arg)
    local cmd = zo_strtrim(arg or ""):match("^(%S*)")
    if zo_strlower(cmd or "") == "explicit" then                  -- show/hide story links rated Explicit on AO3
        HE.sv.showExplicit = not HE.sv.showExplicit
        say(HE.sv.showExplicit and "Story links rated Explicit will now show." or "Story links rated Explicit are hidden again.")
        return
    end
    if zo_strlower(cmd or "") == "fitdebug" then                  -- report how big the text came out on our pages
        HE.sv.fitDebug = not HE.sv.fitDebug
        say("Text-size report " .. (HE.sv.fitDebug and "on: open a paper to see the size it chose." or "off."))
        return
    end
    if zo_strlower(cmd or "") == "crawl" then
        forceStartle = true
        say("Something stirs...")
        return
    end
    return mainSlash(arg)
end

EVENT_MANAGER:RegisterForEvent("HousersEphemeraCrawlers", EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= "HousersEphemera" then return end
    EVENT_MANAGER:UnregisterForEvent("HousersEphemeraCrawlers", EVENT_ADD_ON_LOADED)
    world = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraCrawlersWorld")
    world:SetHidden(false); world:SetDimensions(1, 1); world:SetMouseEnabled(false); world:SetClampedToScreen(false)
    world:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, -10, -10)
    world:Create3DRenderSpace(); world:SetDrawLayer(DL_BACKGROUND); world:SetDrawTier(DT_LOW)
    EVENT_MANAGER:RegisterForEvent("HousersEphemeraCrawlers", EVENT_PLAYER_ACTIVATED, function() refresh(); state = {} end)
    EVENT_MANAGER:RegisterForUpdate("HousersEphemeraCrawlersDraw", 0, draw)
end)
