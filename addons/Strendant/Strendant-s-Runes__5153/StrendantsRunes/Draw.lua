-- Strendant's Runes - drawing helpers: heading calibration, 3D sprites (shown, sized and
-- coloured only on change), slot controls, mirrored slots, sparks, texture levels

local R = StrendantsRunes
local I = R.I
local Clamp, st, RT, EachRune = I.Clamp, I.st, I.RT, I.EachRune
local atan2, TWO_PI = I.atan2, I.TWO_PI
local TEX = R.TEX
local MAX_SPARKS, SPARKS_PER_RUNE = 220, I.SPARKS_PER_RUNE

-- drawing state the files share (numbers change, so they live in a table):
-- frame = frame counter, detail = this frame refreshes colours, live = sparks flying,
-- vis = visible sprites, axes = the game has the 3D axis setters, map / cal = heading mapping,
-- perf = performance level, cam = the camera probe control
local V = { frame = 0, detail = true, live = 0, vis = 0, axes = false, cal = false }
I.V = V

---------------------------------------------------------------------------
-- Heading: map the game's heading angle onto render-space directions.
-- The camera heading and the camera's forward vector are both known, so the
-- right mapping (axis order and signs) is learned while the camera moves.
---------------------------------------------------------------------------

local MAPS = {}
for _, sw in ipairs({ false, true }) do
    for _, a in ipairs({ 1, -1 }) do
        for _, b in ipairs({ 1, -1 }) do MAPS[#MAPS + 1] = { sw = sw, a = a, b = b, score = 0 } end
    end
end
V.map = MAPS[1]
local function HeadingDir(h, m)
    local x, z = math.sin(h), math.cos(h)
    if m.sw then x, z = z, x end
    return x * m.a, z * m.b
end
-- learns until one mapping is clearly ahead, then stops (the mapping never changes)
V.cal = false
local function Calibrate(camH, fx, fz)
    if V.cal then return end
    local best, bs, second = nil, -1e9, -1e9
    for _, m in ipairs(MAPS) do
        local x, z = HeadingDir(camH, m)
        m.score = m.score + x * fx + z * fz
        if m.score > bs then second = bs; bs, best = m.score, m
        elseif m.score > second then second = m.score end
    end
    V.map = best
    if bs - second > 200 then V.cal = true end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local ctl = {}          -- ctl[ring][slot] = { rune, glow, mark }
local guides = {}
local WHITE = { 1, 1, 1 }
local sparks = {}
local F, Rv, U = { 0, 0, 1 }, { 1, 0, 0 }, { 0, 1, 0 }
local view = {}         -- last frame's numbers, for /runes debug
R.view = view
local jumpBase

-- show / hide a control only when its state really changes
local function Vis(t, v)
    if t.vis_ ~= v then
        t.vis_ = v
        t:SetHidden(not v)
        V.vis = V.vis + (v and 1 or -1)
    end
end

-- size: only when it changes
local function Dim(t, w, h)
    if t.w_ ~= w or t.h_ ~= h then
        t.w_, t.h_ = w, h
        t:Set3DLocalDimensions(w, h)
    end
end

-- colour: only on V.detail frames (or when the sprite is just appearing), and only if it changed
local function Col(t, r, g, b, a)
    if not V.detail and t.vis_ then return end
    if t.r_ ~= r or t.g_ ~= g or t.b_ ~= b or math.abs((t.a_ or -1) - a) > 0.003 then
        t.r_, t.g_, t.b_, t.a_ = r, g, b, a
        t:SetColor(r, g, b, a)
    end
end

local function New3D(name, file, add, level)
    local t = WINDOW_MANAGER:CreateControl(name, R.win, CT_TEXTURE)
    t:SetTexture(TEX .. file)
    t:Create3DRenderSpace()
    t:Set3DRenderSpaceUsesDepthBuffer(false)
    if add then t:SetBlendMode(TEX_BLEND_MODE_ADD) end
    t:SetDrawLevel(level or 1)
    t:SetHidden(true)
    t.vis_ = false
    return t
end

-- 3.20: position and turn a sprite only when they change. Standing still with a still camera,
-- most runes keep both, and every call into the game costs more than comparing a few numbers.
local function Org(t, x, y, z)
    if t.ox_ ~= x or t.oy_ ~= y or t.oz_ ~= z then
        t.ox_, t.oy_, t.oz_ = x, y, z
        t:Set3DRenderSpaceOrigin(x, y, z)
    end
end

-- facing the camera: V.camGen changes whenever the camera turns (Update)
V.camGen = 0
local function Face(t)
    if t.cg_ == V.camGen then return end
    t.cg_, t.fx_ = V.camGen, nil
    if V.axes then
        t:Set3DRenderSpaceForward(F[1], F[2], F[3])
        t:Set3DRenderSpaceRight(Rv[1], Rv[2], Rv[3])
        t:Set3DRenderSpaceUp(U[1], U[2], U[3])
    else
        t:Set3DRenderSpaceOrientation(math.asin(Clamp(-F[2], -1, 1)), atan2(F[1], F[3]), 0)
    end
end

-- sprite facing along F with up U; right = hand * (U x F)
local function FaceAxes(t, fx, fy, fz, ux, uy, uz, hand)
    if t.fx_ == fx and t.fy_ == fy and t.fz_ == fz and t.ux_ == ux and t.uy_ == uy and t.uz_ == uz and t.hd_ == hand then return end
    t.fx_, t.fy_, t.fz_, t.ux_, t.uy_, t.uz_, t.hd_, t.cg_ = fx, fy, fz, ux, uy, uz, hand, nil
    if V.axes then
        t:Set3DRenderSpaceForward(fx, fy, fz)
        t:Set3DRenderSpaceRight((uy * fz - uz * fy) * hand, (uz * fx - ux * fz) * hand, (ux * fy - uy * fx) * hand)
        t:Set3DRenderSpaceUp(ux, uy, uz)
    else
        t:Set3DRenderSpaceOrientation(math.asin(Clamp(-fy, -1, 1)), atan2(fx, fz), 0)
    end
end

-- o = unit offset from the ring centre, (hx, hz) = horizontal away-from-camera, u = ring normal
-- a rune on Strendant's Celestial Cloaks: lies on the cloth (set per slot in the draw loop)
local cloakFace = { on = false }
local function FaceRune(t, ring, ox, oy, oz, hx, hz, hand, ux, uy, uz)
    if cloakFace.on then
        local c = cloakFace
        FaceAxes(t, c.fx, c.fy, c.fz, c.ux, c.uy, c.uz, hand)
        return
    end
    local facing = ring.facing or "upright"
    if facing == "camera" then
        Face(t)
        return
    end
    local lean = ring.runesTilt
    if not lean then ux, uy, uz = 0, 1, 0 end
    local fx, fy, fz
    if facing == "outward" then
        fx, fy, fz = -ox, -oy, -oz
    else
        fx, fy, fz = hx, 0, hz
    end
    -- keep the forward vector perpendicular to up
    local dp = fx * ux + fy * uy + fz * uz
    fx, fy, fz = fx - dp * ux, fy - dp * uy, fz - dp * uz
    local l = math.sqrt(fx * fx + fy * fy + fz * fz)
    if l < 1e-4 then fx, fy, fz, l = hx, 0, hz, 1 end
    FaceAxes(t, fx / l, fy / l, fz / l, ux, uy, uz, hand)
end

-- set a texture only when it changes
local function Tex(t, file)
    if t.tex_ ~= file then
        t.tex_ = file
        t:SetTexture(TEX .. file .. ".dds")
    end
end

-- controls of one slot: glow, background (+ the leading step while loading), symbol,
-- two crossed flask sprites, and the setup marker. Created when first needed.
local function SlotCtl(ri, si)
    ctl[ri] = ctl[ri] or {}
    local c = ctl[ri][si]
    if not c then
        c = { base = "StrendantsRunesR" .. ri .. "S" .. si }
        c.glow = New3D(c.base .. "Glow", "glow.dds", true, 1)
        c.mark = New3D(c.base .. "Mark", "spark.dds", true, 4)
        ctl[ri][si] = c
    end
    return c
end
local PART_LEVEL_OF          -- (set below: PART_LEVEL)
local function Part(c, key, file, level)
    local t = c[key]
    if not t then
        t = New3D(c.base .. key, file .. ".dds", false, level)
        t.tex_ = file
        if c.depth_ then t:Set3DRenderSpaceUsesDepthBuffer(true) end
        if c.lvl_ and c.lvl_ ~= 0 and PART_LEVEL_OF then t:SetDrawLevel(c.lvl_ + (PART_LEVEL_OF[key] or level or 1)) end
        c[key] = t
    end
    return t
end
local PARTS = { "glow", "bg", "bg2", "bg3", "sym", "fl1", "fl2", "fl3", "fl4", "fo1", "fo2", "ol1", "ol2" }
-- the parts that follow the ring's depth setting. Not the glow: a sprite with the depth buffer
-- marks its whole square as near, the glow's dark corners too, and whatever is drawn after it
-- behind that square (the cloak) is cut out in a box. The glow stays without it.
local DEPTH_PARTS = { "bg", "bg2", "bg3", "sym", "fl1", "fl2", "fl3", "fl4", "fo1", "fo2", "ol1", "ol2" }

-- 3.20: draw levels of a slot's parts: their own order (background under symbol) on top of a base
-- that grows as the rune nears the camera (depth buffer on), 0 otherwise; set only on change
local PART_LEVEL = { bg = 2, bg2 = 2, bg3 = 2, sym = 3, fl1 = 2, fl2 = 2, fl3 = 3, fl4 = 3, fo1 = 1, fo2 = 1, ol1 = 1, ol2 = 1 }
local function DepthLevels(c, base)
    if c.lvl_ == base then return end
    c.lvl_ = base
    for _, key in ipairs(DEPTH_PARTS) do
        local t = c[key]
        if t then t:SetDrawLevel(base + PART_LEVEL[key]) end
    end
end
I.DepthLevels = DepthLevels
PART_LEVEL_OF = PART_LEVEL

-- the character and the world cover the slot's rune (per ring), set only on change
local function SlotDepth(c, on)
    if c.depth_ == on then return end
    c.depth_ = on
    for _, key in ipairs(DEPTH_PARTS) do
        local t = c[key]
        if t then t:Set3DRenderSpaceUsesDepthBuffer(on) end
    end
end

-- where a mirrored rune's copy goes: straight across; with an odd count, the farther
-- empty one of the two opposite slots (or the first of them if both are taken)
function R.MirrorSlot(ring, si)
    local n = ring.count
    if n % 2 == 0 then return (si - 1 + math.floor(n / 2)) % n + 1 end
    local a = (si - 1 + math.floor(n / 2)) % n + 1
    local b = (si - 1 + math.ceil(n / 2)) % n + 1
    if not ring.slots[a] then return a end
    if not ring.slots[b] then return b end
    return a
end
-- the runes a ring shows per slot (mirrored copies included) and which slots are copies.
-- Kept per ring until the settings change (I.slotGen), rebuilt every frame while the setup is open.
-- An effect ring hands out the list FillEffectRings keeps for it (no copy).
local NO_GHOSTS = {}
local slotCache = setmetatable({}, { __mode = "k" })    -- ring -> { gen, eff = {}, ghost = {} }
local function EffectiveSlots(ring)
    if I.KIND_OF[ring.auto or ""] then return I.AutoFor(ring).slots, NO_GHOSTS end
    local sc = slotCache[ring]
    if not sc then sc = { gen = -1, eff = {}, ghost = {} }; slotCache[ring] = sc end
    if sc.gen == I.slotGen and not R.setupOpen then return sc.eff, sc.ghost end
    sc.gen = R.setupOpen and -1 or I.slotGen
    local eff, ghost = sc.eff, sc.ghost
    for si = 1, R.MAX_SLOTS do eff[si], ghost[si] = nil, nil end
    for si = 1, ring.count do eff[si] = ring.slots[si] end
    for si = 1, ring.count do
        local rune = ring.slots[si]
        if rune and rune.mirror then
            local m = R.MirrorSlot(ring, si)
            if m ~= si then eff[m], ghost[m] = rune, si end
        end
    end
    return eff, ghost
end
R.EffectiveSlots = EffectiveSlots

local function Guide(ri)
    local g = guides[ri]
    if not g then
        g = New3D("StrendantsRunesGuide" .. ri, "guide.dds", false, 0)
        g:Set3DRenderSpaceUsesDepthBuffer(true)
        g:Set3DRenderSpaceOrientation(math.pi / 2, 0, 0)
        g:SetColor(1, 1, 1, 0.9)
        guides[ri] = g
    end
    return g
end

-- sparks: a pool of sprites (at most MAX_SPARKS), free ones kept on a stack
local freeSparks = {}
local function Spark(x, y, z, col, scale)
    local s = freeSparks[#freeSparks]
    if s then
        freeSparks[#freeSparks] = nil
    else
        if #sparks >= MAX_SPARKS then return end
        s = { tex = New3D("StrendantsRunesSpark" .. (#sparks + 1), "spark.dds", true, 4) }
        sparks[#sparks + 1] = s
    end
    local a = math.random() * TWO_PI
    local sp = 0.4 + math.random() * 1.3
    V.live = V.live + 1
    s.live = true
    s.x, s.y, s.z = x, y, z
    s.vx, s.vy, s.vz = math.cos(a) * sp, 0.2 + math.random() * 1.3, math.sin(a) * sp
    s.life, s.max = 0, 0.45 + math.random() * 0.5
    s.size = (0.04 + math.random() * 0.07) * ((R.P and R.P.sparkSize) or 1) * (scale or 1)
    s.r, s.g, s.b = col[1], col[2], col[3]
end

local function BurstAll()
    EachRune(function(rune)
        local t = RT(rune)
        if t.vis and t.vis > 0.05 then
            for _ = 1, SPARKS_PER_RUNE do Spark(t.wx, t.wy, t.wz, rune.color) end
        end
    end)
end
R.BurstAll = BurstAll

local function UpdateSparks(dt)
    if V.live == 0 then return end
    local drag = math.exp(-3 * dt)
    for _, s in ipairs(sparks) do
        if s.live then
            s.life = s.life + dt
            if s.life >= s.max then
                s.live = false
                V.live = V.live - 1
                Vis(s.tex, false)
                freeSparks[#freeSparks + 1] = s
            else
                s.vx, s.vy, s.vz = s.vx * drag, s.vy * drag + 0.3 * dt, s.vz * drag
                s.x, s.y, s.z = s.x + s.vx * dt, s.y + s.vy * dt, s.z + s.vz * dt
                local k = 1 - s.life / s.max
                local size = s.size * (0.4 + 0.6 * k)
                s.tex:Set3DLocalDimensions(size, size)
                s.tex:Set3DRenderSpaceOrigin(s.x, s.y, s.z)
                Face(s.tex)
                s.tex:SetColor(s.r, s.g, s.b, k * k)
                Vis(s.tex, true)
            end
        end
    end
end

-- player position in render space (metres), with a jump estimate from the non-raw position
local function PlayerPos(dt)
    local _, wx, wy, wz = GetUnitRawWorldPosition("player")
    local px, py, pz = WorldPositionToGuiRender3DPosition(wx, wy, wz)
    view.rawY = wy
    if GetUnitWorldPosition then
        local _, _, wy2 = GetUnitWorldPosition("player")
        view.worldY = wy2
        if wy2 then
            local diff = (wy2 - wy) / 100
            if not jumpBase or diff < jumpBase then jumpBase = diff else jumpBase = jumpBase + 0.3 * dt end
            st.jumpOffset = Clamp(diff - jumpBase, 0, 4)
        end
    end
    return px, py + st.jumpOffset, pz
end

-- screen pixels per world unit at distance 1 (for the rune's size on screen); refreshed once a second.
-- The game's field of view setting is read when it exists, else a typical 50 degrees.
local focalV, focalT = 1000, -1
local function Focal(now)
    if now - focalT < 1000 and focalT >= 0 then return focalV end
    focalT = now
    local h = (GuiRoot and GuiRoot:GetHeight() or 1080) * ((GetUIGlobalScale and GetUIGlobalScale()) or 1)
    local fov = 50
    if CAMERA_SETTING_THIRD_PERSON_FIELD_OF_VIEW and SETTING_TYPE_CAMERA then
        local ok, v = pcall(GetSetting, SETTING_TYPE_CAMERA, CAMERA_SETTING_THIRD_PERSON_FIELD_OF_VIEW)
        v = ok and tonumber(v)
        if v and v > 20 and v < 120 then fov = v end
    end
    focalV = h / (2 * math.tan(math.rad(fov) / 2))
    return focalV
end
R.Focal = function() return focalV end

-- levels by the rune's size on screen: 128 px (the plain names; since 3.20 also for big runes, the
-- thin full-size textures are gone) and bold ("_b", 64 px, below the setting); back up a level only
-- past its limit plus a margin, so it does not flip back and forth. (Levels 0 and 1 are both the
-- 128 px textures now: kept as two so the old limits still work.)
local MID_FACTOR, MARGIN = 1.6, 1.15
local LOD_SUFFIX = { [0] = "", [1] = "", [2] = "_b" }     -- 3.20: the plain name is the 128 px texture (no thin full size any more)
local function LodFor(lod, px, limit)
    local mid = limit * MID_FACTOR
    local want = px < limit and 2 or (px < mid and 1 or 0)
    if want < lod then
        if lod == 2 and px <= limit * MARGIN then want = 2
        elseif want == 0 and px <= mid * MARGIN then want = 1 end
    end
    return want
end
R.LodFor = LodFor
local function SmallOnScreen(c, size, x, y, z, cx, cy, cz, focal, limit)
    if limit <= 0 then c.lod = 0; c.small = false return "" end
    local depth = (x - cx) * F[1] + (y - cy) * F[2] + (z - cz) * F[3]
    local px = depth > 0.05 and size * focal / depth or 9999
    c.px = px
    c.lod = LodFor(c.lod or 0, px, limit)
    c.small = c.lod == 2
    return LOD_SUFFIX[c.lod]
end

-- performance levels: positions are always updated every frame; colours, fades and blinking
-- are refreshed at "interval" (seconds); Light also drops the glow
local PERF = {
    quality  = { interval = 0,      glow = true },
    balanced = { interval = 1 / 30, glow = true },
    light    = { interval = 1 / 15, glow = false },
}
R.PERF = PERF
V.perf = PERF.balanced

I.HeadingDir, I.Calibrate = HeadingDir, Calibrate
I.ctl, I.guides, I.WHITE, I.F, I.Rv, I.U, I.view = ctl, guides, WHITE, F, Rv, U, view
I.Vis, I.Dim, I.Col, I.New3D, I.Tex, I.Org = Vis, Dim, Col, New3D, Tex, Org
I.Face, I.FaceAxes, I.FaceRune, I.cloakFace = Face, FaceAxes, FaceRune, cloakFace
I.SlotCtl, I.Part, I.PARTS, I.SlotDepth, I.EffectiveSlots = SlotCtl, Part, PARTS, SlotDepth, EffectiveSlots
I.Guide, I.Spark, I.BurstAll, I.UpdateSparks, I.PlayerPos = Guide, Spark, BurstAll, UpdateSparks, PlayerPos
I.Focal, I.SmallOnScreen, I.PERF = Focal, SmallOnScreen, PERF
