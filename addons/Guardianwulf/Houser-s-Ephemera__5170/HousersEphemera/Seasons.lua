-- Houser's Ephemera: Seasons.lua (1.3.0, Dec 14 2026). Cozy glows for every season (user ideas, Dec 14 2026).
-- Load after HousersEphemera.lua and Styles.lua in the manifest (next to Festivals.lua).
--   autumn      "Fall leaves": maple and oak leaves in rust, gold and red drift down over the book, tumbling and
--               swaying, the way the snowfall glow's flakes do.
--   cornucopia  "Cornucopia": a horn of plenty spilling fruit, grapes and wheat rests on the book in warm amber
--               light, with a few leaves drifting down behind it.
--   kitty       "Ghost kitty": glowing paw prints pad across the book one step at a time and fade behind the cat,
--               the way a ghostly cat companion shows you something hidden. A new path every walk.
--   sun         "Little sun": a small warm sun hovers over the book, rays turning slowly, warming a pool of light
--               on the cover while tiny motes of heat rise off it.
--   candle      "Candlelight": a pillar candle on a brass dish beside the book, its flame flickering, light pooling.
--   moons       "Twin moons": Masser and Secunda drift slowly over the book, red and silver, in soft moonlight.
--   oven        "Fresh from the oven" (user, Dec 14 2026, for recipes): soft curls of steam rise and sway off the
--               paper in a warm kitchen glow, like a pie just set down to cool.
--   coin        "Gold coin" (user, Dec 14 2026): a gold coin hovers over the book, slowly revolving on its edge, its
--               face catching the light in a bright glint each time it turns toward you.
--   hollowjack  "Hollowjack" (user, Dec 14 2026, for the Witches Festival): a carved jack-o'-lantern floats over
--               the book, bobbing and swaying, candlelight flickering through its face, sparks drifting up.
--   toad        "Toad" (user, Dec 14 2026: "great for swamp houses... or witch houses"): a warty toad sits on the book,
--               throat pulsing, blinking now and then, while a fly buzzes about; suddenly the tongue lashes out,
--               snaps the fly back, gulp. A new fly wanders in a little later.
--   paint       "Paintbrush" (user, Dec 14 2026, for artists' studios): a brush rests in a glossy pool of marbled
--               paint lying on the book; the paint swirls slowly, a wet gleam slides across it, and little
--               ripples spread now and then.
--   testtube    "Spilled test tube" (user, Dec 14 2026): a tipped-over test tube lies on the book, glowing green
--               goo oozing out of it into a puddle that slowly spreads (and soaks away again), bubbles popping
--               in it and green fumes curling up. For alchemists and mad scientists.
--   music       "Dancing notes" (user, Dec 14 2026: "how can I have neglected our musicians/bards?"): golden
--               notes, now and then a treble clef, float up off the book, swaying and tipping as if to a tune.
--   pipe        "Pipe and saucer" (user, Dec 14 2026): a briar pipe rests on a porcelain teacup saucer, its ember
--               breathing softly, a thin ribbon of smoke wafting lazily up and curling away. Studies, libraries, taverns.
--   shieldad / shielddc / shieldep  "Alliance shield" (user, Dec 14 2026, to go with the "We regret to inform you"
--               letters): an embossed brass-rimmed shield in the alliance's colours, its emblem (the game's own
--               alliance art, pressed in gold) slowly revolving over the book in a soft glow of the alliance colour.
--   trout       "Leaping trout" (user, Dec 14 2026, for hunting lodges and outdoor homes): water shimmers on the book;
--               every few seconds a rainbow trout bursts up out of it in an arc, droplets flying, and dives back
--               in with a splash, leaving ripple rings.
--   firefly     "Lightning bug" (user, Dec 14 2026): one firefly slowly circles the paper, in front of it and behind,
--               its tail blinking yellow-green: a slow glow, then dark, with a faint trail while it's lit.
--   feather     "Drifting feather" (user, Dec 14 2026): a barred gryphon feather hovers over the book, swinging side to
--               side like a falling feather on a light breeze (rising a little at each end of the swing, tipping as
--               it goes), and now and then slowly turning so you see it edge-on.
--   bee         "Honeybee" (user, Dec 14 2026: "our fat happy honeybee buzzing around a book trailing pollen dust"):
--               a plump bumblebee loops round the book in lazy figure-eights, wings a blur, golden pollen
--               drifting down behind it.
-- Test: /ephemera glow autumn | cornucopia | kitty | sun | candle | moons
-- Textures from tools/make_seasons.py (season_*.dds); the candle flame reuses fest_flame.dds.
local HE = HousersEphemera
local ADD, MIX = TEX_BLEND_MODE_ADD, TEX_BLEND_MODE_ALPHA

-- the soft base glow the main file draws under every paper (always 3 layers: r, g, b, alpha, blend)
HE.GLOWS.autumn     = { pulse = 0.5, depth = 0.15, layers = { {1.00, 0.60, 0.25, 0.10, ADD}, {1.00, 0.45, 0.20, 0.07, ADD}, {1.00, 0.75, 0.35, 0.05, ADD} } }
HE.GLOWS.cornucopia = { pulse = 0.4, depth = 0.10, layers = { {1.00, 0.72, 0.38, 0.10, ADD}, {1.00, 0.60, 0.28, 0.06, ADD}, {1.00, 0.85, 0.50, 0.05, ADD} } }
HE.GLOWS.kitty      = { pulse = 0.4, depth = 0.20, layers = { {0.55, 0.80, 1.00, 0.06, ADD}, {0.70, 0.85, 1.00, 0.04, ADD}, {0.50, 0.70, 1.00, 0.03, ADD} } }
HE.GLOWS.sun        = { pulse = 0.5, depth = 0.10, layers = { {1.00, 0.80, 0.40, 0.12, ADD}, {1.00, 0.70, 0.30, 0.08, ADD}, {1.00, 0.90, 0.60, 0.06, ADD} } }
HE.GLOWS.candle     = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.78, 0.45, 0.05, ADD}, {1.00, 0.65, 0.35, 0.04, ADD}, {1.00, 0.88, 0.60, 0.03, ADD} } }
HE.GLOWS.oven       = { pulse = 0.4, depth = 0.10, layers = { {1.00, 0.75, 0.45, 0.09, ADD}, {1.00, 0.62, 0.35, 0.06, ADD}, {1.00, 0.85, 0.60, 0.05, ADD} } }
HE.GLOWS.coin       = { pulse = 0.4, depth = 0.10, layers = { {1.00, 0.82, 0.35, 0.09, ADD}, {1.00, 0.70, 0.25, 0.06, ADD}, {1.00, 0.92, 0.55, 0.05, ADD} } }
HE.GLOWS.hollowjack = { pulse = 0.6, depth = 0.15, layers = { {1.00, 0.55, 0.15, 0.10, ADD}, {1.00, 0.45, 0.10, 0.07, ADD}, {0.70, 0.30, 0.90, 0.04, ADD} } }
HE.GLOWS.toad       = { pulse = 0.4, depth = 0.10, layers = { {0.55, 0.85, 0.35, 0.06, ADD}, {0.45, 0.75, 0.30, 0.04, ADD}, {0.70, 0.90, 0.45, 0.03, ADD} } }
HE.GLOWS.paint      = { pulse = 0.4, depth = 0.10, layers = { {0.55, 0.70, 1.00, 0.06, ADD}, {0.80, 0.85, 1.00, 0.04, ADD}, {1.00, 0.85, 0.50, 0.03, ADD} } }
HE.GLOWS.testtube   = { pulse = 0.6, depth = 0.20, layers = { {0.45, 1.00, 0.30, 0.10, ADD}, {0.35, 0.90, 0.25, 0.07, ADD}, {0.60, 1.00, 0.45, 0.05, ADD} } }
HE.GLOWS.music      = { pulse = 0.7, depth = 0.15, layers = { {1.00, 0.85, 0.45, 0.08, ADD}, {1.00, 0.75, 0.40, 0.05, ADD}, {0.90, 0.80, 1.00, 0.04, ADD} } }
HE.GLOWS.pipe       = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.70, 0.40, 0.05, ADD}, {0.85, 0.80, 0.75, 0.04, ADD}, {1.00, 0.60, 0.30, 0.03, ADD} } }
HE.GLOWS.shieldad   = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.82, 0.35, 0.07, ADD}, {0.40, 0.80, 0.45, 0.05, ADD}, {1.00, 0.90, 0.55, 0.04, ADD} } }
HE.GLOWS.shielddc   = { pulse = 0.3, depth = 0.10, layers = { {0.45, 0.62, 1.00, 0.07, ADD}, {1.00, 0.85, 0.45, 0.04, ADD}, {0.55, 0.70, 1.00, 0.05, ADD} } }
HE.GLOWS.shieldep   = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.40, 0.30, 0.07, ADD}, {1.00, 0.80, 0.45, 0.04, ADD}, {1.00, 0.50, 0.35, 0.05, ADD} } }
HE.GLOWS.trout      = { pulse = 0.4, depth = 0.10, layers = { {0.45, 0.70, 1.00, 0.07, ADD}, {0.55, 0.85, 1.00, 0.05, ADD}, {0.40, 0.65, 0.95, 0.04, ADD} } }
HE.GLOWS.firefly    = { pulse = 0.3, depth = 0.10, layers = { {0.75, 1.00, 0.40, 0.04, ADD}, {0.90, 1.00, 0.50, 0.03, ADD}, {0.60, 0.90, 0.35, 0.02, ADD} } }
HE.GLOWS.welkynd    = { pulse = 0.5, depth = 0.14, layers = { {0.55, 0.80, 1.00, 0.10, ADD}, {0.40, 0.65, 1.00, 0.07, ADD}, {0.80, 0.92, 1.00, 0.05, ADD} } }
HE.GLOWS.varla      = { pulse = 0.5, depth = 0.16, layers = { {0.95, 0.95, 1.00, 0.10, ADD}, {0.85, 0.80, 1.00, 0.07, ADD}, {1.00, 0.92, 0.85, 0.05, ADD} } }
HE.GLOWS.starlight  = { pulse = 0.3, depth = 0.10, layers = { {0.80, 0.88, 1.00, 0.07, ADD}, {0.65, 0.75, 1.00, 0.05, ADD}, {0.95, 0.95, 1.00, 0.04, ADD} } }
HE.GLOWS.glyphs     = { pulse = 0.4, depth = 0.12, layers = { {0.50, 0.78, 1.00, 0.08, ADD}, {0.40, 0.65, 1.00, 0.06, ADD}, {0.75, 0.90, 1.00, 0.04, ADD} } }
HE.GLOWS.feather    = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.95, 0.85, 0.05, ADD}, {0.95, 0.88, 0.75, 0.04, ADD}, {1.00, 0.97, 0.90, 0.03, ADD} } }
HE.GLOWS.bee        = { pulse = 0.5, depth = 0.10, layers = { {1.00, 0.85, 0.35, 0.07, ADD}, {1.00, 0.75, 0.25, 0.05, ADD}, {1.00, 0.92, 0.55, 0.04, ADD} } }
HE.GLOWS.moons      = { pulse = 0.3, depth = 0.15, layers = { {0.70, 0.78, 1.00, 0.07, ADD}, {0.85, 0.75, 0.80, 0.05, ADD}, {0.65, 0.72, 1.00, 0.04, ADD} } }
local NAMES = { { "autumn", "Fall leaves" }, { "cornucopia", "Cornucopia" }, { "kitty", "Ghost kitty paw prints" },
                { "sun", "Little sun" }, { "candle", "Candlelight" }, { "moons", "Twin moons" }, { "bee", "Honeybee" }, { "oven", "Fresh from the oven" }, { "coin", "Gold coin" }, { "hollowjack", "Hollowjack" }, { "toad", "Toad and fly" }, { "paint", "Paintbrush" }, { "testtube", "Spilled test tube" }, { "music", "Dancing notes" }, { "pipe", "Pipe and saucer" }, { "shieldad", "Alliance shield, Aldmeri Dominion" },
                { "shielddc", "Alliance shield, Daggerfall Covenant" }, { "shieldep", "Alliance shield, Ebonheart Pact" }, { "trout", "Leaping trout" }, { "firefly", "Lightning bug" }, { "feather", "Drifting feather" },
                { "welkynd", "Welkynd stone" }, { "varla", "Varla stone" }, { "starlight", "Starlight of the Ayleids" }, { "glyphs", "Ring of Ayleid glyphs" } }
local MINE = {}
for _, n in ipairs(NAMES) do
    MINE[n[1]] = true
    local have = false
    for _, o in ipairs(HE.GLOW_ORDER) do if o == n[1] then have = true end end
    if not have then table.insert(HE.GLOW_ORDER, n[1]) end
    if HE.GLOW_CHOICES then
        local c = false
        for _, g in ipairs(HE.GLOW_CHOICES) do if g.key == n[1] then c = true end end
        if not c then table.insert(HE.GLOW_CHOICES, { key = n[1], label = n[2] }) end
    end
end

-- leaf colours: rust, gold, red, brown, amber
local LEAF_COLORS = { { 0.80, 0.33, 0.10 }, { 0.95, 0.70, 0.15 }, { 0.75, 0.12, 0.08 }, { 0.55, 0.32, 0.14 }, { 0.98, 0.52, 0.12 } }
local NLEAF = 14
local CANDLE_WICK = 0.25          -- the wick tip on season_candle.dds, from the top of the picture
local NPAW = 8
local NPOLLEN = 18
-- where things are on season_toad.dds (0..1 across, 0..1 down), from tools/make_seasons.py
-- alliance shields: field colour, glow colour, and which of the game's emblems (HE.EMBLEMS in Styles.lua) goes on it
local SHIELDS = {
    shieldad = { field = { 0.16, 0.40, 0.22 }, glow = { 1.00, 0.82, 0.35 }, emblem = "dominion" },
    shielddc = { field = { 0.17, 0.31, 0.62 }, glow = { 0.45, 0.62, 1.00 }, emblem = "covenant" },
    shieldep = { field = { 0.61, 0.16, 0.11 }, glow = { 1.00, 0.40, 0.30 }, emblem = "pact" },
}
-- the trout's nose follows its arc by tipping it (roll); if it looks back-to-front in game, change 1 to -1
local FISH_ROLL_SIGN = 1
local PIPE_BOWL = { 0.70, 0.31 }       -- the top of the pipe's bowl on season_pipe.dds
local TOAD_MOUTH, TOAD_EYE, TOAD_THROAT = { 0.90, 0.46 }, { 0.664, 0.297 }, { 0.78, 0.54 }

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

local function slotFor(i)
    local s = slots[i]
    if s then return s end
    s = { leaves = {}, paws = {}, motes = {} }
    s.pool = make3D("glow.dds", ADD, 1)
    s.pool2 = make3D("glow.dds", ADD, 1)
    for k = 1, NLEAF do
        local l = make3D(k % 2 == 0 and "season_oak.dds" or "season_maple.dds", MIX, 3)
        l.col = LEAF_COLORS[(k * 3) % #LEAF_COLORS + 1]
        l.lane = ((k * 7) % NLEAF) / (NLEAF - 1) - 0.5        -- spread across the book
        l.speed = 1 / (7 + (k * 5) % 5)                        -- one fall every 7 to 11 seconds
        l.phase = (k * 0.37) % 1
        l.spin = 0.6 + (k % 4) * 0.35
        l.sz = 3.2 + (k % 3) * 0.8
        s.leaves[k] = l
    end
    s.horn = make3D("season_cornucopia.dds", MIX, 2)
    for k = 1, NPAW do s.paws[k] = make3D("season_paw.dds", ADD, 3) end
    s.sun = make3D("season_sun.dds", ADD, 3)
    s.rays = make3D("season_rays.dds", ADD, 2)
    s.rays2 = make3D("season_rays.dds", ADD, 2)
    for k = 1, 5 do s.motes[k] = make3D("glow.dds", ADD, 3) end
    s.candle = make3D("season_candle.dds", MIX, 2)
    s.flame = make3D("fest_flame.dds", ADD, 4)
    s.halo = make3D("glow.dds", ADD, 3)
    s.masser = make3D("season_moon.dds", MIX, 3)
    s.secunda = make3D("season_moon.dds", MIX, 3)
    s.masserHalo = make3D("glow.dds", ADD, 2)
    s.secundaHalo = make3D("glow.dds", ADD, 2)
    s.pollen = {}
    for k = 1, NPOLLEN do s.pollen[k] = make3D("glow.dds", ADD, 2) end
    s.steam = {}
    for k = 1, 12 do s.steam[k] = make3D("glow.dds", ADD, 3) end
    s.coinEdge = make3D("season_coin.dds", MIX, 3)
    s.coin = make3D("season_coin.dds", MIX, 4)
    s.glint = make3D("sparkle.dds", ADD, 5)
    s.jackHalo = make3D("glow.dds", ADD, 2)
    s.jack = make3D("season_jack.dds", MIX, 3)
    s.jackFace = make3D("season_jackface.dds", ADD, 4)
    s.toad = make3D("season_toad.dds", MIX, 3)
    s.throat = make3D("season_toadthroat.dds", MIX, 2)
    s.lid = make3D("season_toadlid.dds", MIX, 4)
    s.tongue = make3D("season_tongue.dds", MIX, 5)
    s.flyA = make3D("fly_a.dds", MIX, 6)
    s.flyB = make3D("fly_b.dds", MIX, 6)
    s.paintPool = make3D("season_paintpool.dds", MIX, 2)
    s.brush = make3D("season_brush.dds", MIX, 4)
    s.gleam = make3D("glow.dds", ADD, 3)
    s.ripples = {}
    for k = 1, 3 do s.ripples[k] = make3D("ring.dds", ADD, 3) end
    s.ooze2 = make3D("season_ooze2.dds", MIX, 2)
    s.ooze1 = make3D("season_ooze1.dds", MIX, 3)
    s.tube = make3D("season_tube.dds", MIX, 4)
    s.oozeGlow = make3D("glow.dds", ADD, 1)
    s.bubbles = {}
    for k = 1, 9 do s.bubbles[k] = make3D("bubble.dds", ADD, 5) end
    s.blorp = make3D("bubble.dds", ADD, 6)
    s.blorpGlow = make3D("glow.dds", ADD, 5)
    s.fumes = {}
    for k = 1, 9 do s.fumes[k] = make3D("glow.dds", ADD, 3) end
    s.notes = {}
    for k = 1, 9 do
        s.notes[k] = make3D(k == 9 and "season_clef.dds" or ("season_note" .. ((k - 1) % 4 + 1) .. ".dds"), ADD, 4)
    end
    s.pipe = make3D("season_pipe.dds", MIX, 3)
    s.ember = make3D("glow.dds", ADD, 4)
    s.smoke = {}
    for k = 1, 20 do s.smoke[k] = make3D("glow.dds", MIX, 5) end
    s.shieldHalo = make3D("glow.dds", ADD, 1)
    s.shieldEdge = make3D("season_shieldrim.dds", MIX, 2)
    s.shieldField = make3D("season_shieldfield.dds", MIX, 3)
    s.shieldEmblem = make3D("glow.dds", MIX, 4)          -- its picture is set to the alliance emblem when first shown
    s.shieldRim = make3D("season_shieldrim.dds", MIX, 5)
    s.water = make3D("glow.dds", ADD, 1)
    s.trout = make3D("season_trout.dds", MIX, 4)
    s.drops = {}
    for k = 1, 12 do s.drops[k] = make3D("glow.dds", ADD, 5) end
    s.splashRings = {}
    for k = 1, 2 do s.splashRings[k] = make3D("ring.dds", ADD, 3) end
    s.ffTrail = {}
    for k = 1, 8 do s.ffTrail[k] = make3D("glow.dds", ADD, 3) end
    s.ffBody = make3D("season_firefly.dds", MIX, 4)
    s.ffLight = make3D("glow.dds", ADD, 5)
    s.ffHalo = make3D("glow.dds", ADD, 2)
    s.feather = make3D("season_feather.dds", MIX, 4)
    -- Ayleid set (1.3.0, user Dec 14 2026)
    s.crystal = make3D("ayleid_welkynd.dds", MIX, 4)
    s.crystalBack = make3D("ayleid_welkynd.dds", ADD, 3)
    s.aStars = {}
    for k = 1, 14 do s.aStars[k] = make3D("ayleid_star.dds", ADD, 4) end
    s.aGlyphs = {}
    for k = 1, 8 do s.aGlyphs[k] = make3D("ayleid_glyph" .. k .. ".dds", ADD, 4) end
    s.featherHalo = make3D("glow.dds", ADD, 2)
    s.wingBack = make3D("season_wing.dds", ADD, 3)
    s.beeBody = make3D("season_bee.dds", MIX, 4)
    s.wingFront = make3D("season_wing.dds", ADD, 5)
    slots[i] = s
    return s
end

local function refresh()
    if not world then return end
    world:Destroy3DRenderSpace(); world:Create3DRenderSpace()
    for _, t in ipairs(all) do t:Destroy3DRenderSpace(); t:Create3DRenderSpace(); t:Set3DRenderSpaceUsesDepthBuffer(false) end
end

local function inGameView()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

local function smooth(u) u = math.max(0, math.min(1, u)); return u * u * (3 - 2 * u) end

-- a small steady random number from whole numbers (the same on every frame, so paths don't jitter)
local function hash(a, b)
    local v = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
    return v - math.floor(v)
end

local function draw()
    if not world then return end
    for _, t in ipairs(all) do t:SetHidden(true) end
    if not HE.sv or HE.sv.sparkles == false or HE._glowTest or not HE.papers or #HE.papers == 0 or not inGameView() then return end
    local now = GetFrameTimeSeconds()
    local facing = GetPlayerCameraHeading() + math.pi
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    local gs, brightAll = HE.sv.glowSize or 1, HE.sv.glowBright or 1
    for i, e in ipairs(HE.papers) do
        local paper = HE.GetPaper(e.n)
        local key = (HE.sv.glowPreview and HE.GLOWS[HE.sv.glowPreview]) and HE.sv.glowPreview or (paper and paper.glow)
        if paper and MINE[key] then
            local S = slotFor(i)
            local dx, dz = px - e.x, pz - e.z
            local len = math.max(1, math.sqrt(dx * dx + dz * dz))
            local fx, fz, rx, rz = dx / len, dz / len, dz / len, -dx / len
            local bright = (1 - math.max(0, math.min(1, (len - 500) / 700))) * brightAll
            local pull = math.min(8, len * 0.5) + 3
            local ox, oy, oz = e.x + fx * pull, e.y, e.z + fz * pull
            -- side, up in cm on the picture plane (up from the book), fwd toward the visitor
            local function put(t, side, up, w, h, roll, fwd)
                t:Set3DLocalDimensions(w / 100, h / 100)
                t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(ox + rx * side + fx * (fwd or 0), oy + up, oz + rz * side + fz * (fwd or 0)))
                t:Set3DRenderSpaceOrientation(0, facing, roll or 0)
                t:SetHidden(false)
            end
            -- lying flat on top of the book, centred on the book itself (not pulled toward the visitor)
            local function flat(t, ax, az, w, h, heading)
                t:Set3DLocalDimensions(w / 100, h / 100)
                t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(e.x + ax, e.y + 3, e.z + az))
                t:Set3DRenderSpaceOrientation(math.pi / 2, heading, 0)
                t:SetHidden(false)
            end
            local function pool(t, r, g, b, a, w, h, up)
                t:SetColor(r, g, b, 1); t:SetAlpha(math.min(1, a * bright))
                put(t, 0, up or 3 * gs, w * gs, h * gs, 0, -2)
            end
            -- leaves falling from about 60 cm (n of them, across width cm)
            local function leaves(n, width, top)
                for k = 1, n do
                    local l = S.leaves[k]
                    local t01 = (now * l.speed + l.phase + i * 0.13) % 1
                    local side = l.lane * width * gs + 6 * gs * math.sin(now * 0.9 + k * 1.7)
                    local up = (top - top * t01) * gs
                    local a = math.min(1, t01 * 6, (1 - t01) * 5)
                    local tumble = math.abs(math.cos(now * l.spin + k))           -- the leaf turning over as it falls
                    l:SetColor(l.col[1], l.col[2], l.col[3], 1)
                    l:SetAlpha(math.min(1, a * bright))
                    put(l, side, up, l.sz * gs * (0.25 + 0.75 * tumble), l.sz * gs, 0.8 * math.sin(now * 0.7 * l.spin + k * 2), 1)
                end
            end

            if key == "autumn" then
                leaves(NLEAF, 50, 62)
                pool(S.pool, 1, 0.55, 0.2, 0.18, 40, 16)

            elseif key == "cornucopia" then
                local W, H = 30 * gs, 15 * gs
                S.horn:SetColor(1, 1, 1, 1); S.horn:SetAlpha(math.min(1, bright))
                put(S.horn, 0, H / 2, W, H, 0, 0)
                pool(S.pool, 1, 0.70, 0.35, 0.22 + 0.04 * math.sin(now * 1.3 + i), 46, 22, 6 * gs)
                leaves(5, 40, 55)

            elseif key == "kitty" then
                -- a walk of 8 steps every 11 seconds; each walk takes a new direction across the book
                local CYCLE, STEP, STRIDE = 11, 0.55, 4.2 * gs
                local walk = math.floor((now + i * 4.3) / CYCLE)
                local t = (now + i * 4.3) % CYCLE
                local heading = hash(walk, i) * 2 * math.pi
                local bend = (hash(walk, i + 9) - 0.5) * 0.5               -- a gentle curve to the path
                local hx, hz = math.sin(heading), math.cos(heading)
                local cx, cz = -hx * STRIDE * (NPAW - 1) / 2, -hz * STRIDE * (NPAW - 1) / 2    -- start so the walk centres on the book
                local dir = heading
                for k = 1, NPAW do
                    local p = S.paws[k]
                    local born = (k - 1) * STEP
                    local age = t - born
                    if age > 0 then
                        local a = math.min(1, age * 6) * (1 - smooth((age - 2.5) / 2.5))   -- appear, glow, fade behind the cat
                        if a > 0.01 then
                            local sideOff = (k % 2 == 0 and 1.6 or -1.6) * gs          -- left, right, left...
                            local ax = cx + math.cos(dir) * sideOff
                            local az = cz - math.sin(dir) * sideOff
                            p:SetColor(0.60, 0.85, 1.00, 1)
                            p:SetAlpha(math.min(1, a * bright))
                            flat(p, ax, az, 4.2 * gs, 4.2 * gs, dir)
                        end
                    end
                    dir = dir + bend / NPAW
                    cx, cz = cx + math.sin(dir) * STRIDE, cz + math.cos(dir) * STRIDE
                end
                pool(S.pool, 0.5, 0.75, 1, 0.10 + 0.03 * math.sin(now * 0.8), 36, 14)

            elseif key == "sun" then
                local up = (30 + 1.5 * math.sin(now * 0.7 + i)) * gs
                local warm = 0.85 + 0.15 * math.sin(now * 0.9 + i)
                S.rays:SetColor(1, 0.80, 0.40, 1); S.rays:SetAlpha(math.min(1, 0.28 * warm * bright))
                put(S.rays, 0, up, 24 * gs, 24 * gs, now * 0.12, 0)
                S.rays2:SetColor(1, 0.65, 0.30, 1); S.rays2:SetAlpha(math.min(1, 0.18 * warm * bright))
                put(S.rays2, 0, up, 17 * gs, 17 * gs, -now * 0.07 + 0.13, 0.2)
                S.sun:SetColor(1, 1, 1, 1); S.sun:SetAlpha(math.min(1, bright))
                put(S.sun, 0, up, 11 * gs * (0.97 + 0.03 * warm), 11 * gs * (0.97 + 0.03 * warm), 0, 0.5)
                -- the warmth on the cover, and a few motes of heat rising off it
                pool(S.pool, 1, 0.72, 0.35, 0.30 * warm, 36, 14)
                pool(S.pool2, 1, 0.85, 0.55, 0.18 * warm, 18, 8, 1 * gs)
                for k = 1, 5 do
                    local m = S.motes[k]
                    local u = (now * 0.22 + k * 0.2 + i * 0.1) % 1
                    m:SetColor(1, 0.80, 0.45, 1)
                    m:SetAlpha(math.min(1, 0.6 * math.sin(u * math.pi) * bright))
                    put(m, ((k - 3) * 5 + 2 * math.sin(now + k)) * gs, (2 + u * 18) * gs, 1.6 * gs, 1.6 * gs, 0, 0.8)
                end

            elseif key == "candle" then
                local W, H = 6 * gs, 12 * gs
                local side = 9 * gs
                S.candle:SetColor(1, 1, 1, 1); S.candle:SetAlpha(math.min(1, bright))
                put(S.candle, side, H / 2, W, H, 0, 0)
                local fl = 1 + 0.10 * math.sin(now * 13 + i) + 0.06 * math.sin(now * 23 + i * 2)
                local tipUp = H / 2 + (0.5 - CANDLE_WICK) * H
                local fh = 3.4 * gs * fl
                S.flame:SetColor(1, 1, 1, 1); S.flame:SetAlpha(math.min(1, bright))
                put(S.flame, side + 0.1 * gs * math.sin(now * 9 + i), tipUp + fh * 0.42, 1.7 * gs, fh, 0.06 * math.sin(now * 7 + i), 1)
                S.halo:SetColor(1, 0.75, 0.4, 1); S.halo:SetAlpha(math.min(1, (0.40 + 0.08 * math.sin(now * 11 + i)) * bright))
                put(S.halo, side, tipUp + fh * 0.4, 9 * gs, 9 * gs, 0, 0.5)
                S.pool:SetColor(1, 0.72, 0.38, 1); S.pool:SetAlpha(math.min(1, (0.22 + 0.04 * math.sin(now * 9 + i)) * bright))
                put(S.pool, side * 0.6, 6 * gs, 40 * gs, 22 * gs, 0, -2)

            elseif key == "moons" then
                -- Masser, the larger and redder, and Secunda, small and silver, drifting slowly round each other
                local a = now * 0.08 + i
                local mx, my = -8 + 2 * math.cos(a), 34 + 2 * math.sin(a)
                local sx, sy = 9 + 4 * math.cos(a * 1.6 + 2), 46 + 3 * math.sin(a * 1.6 + 2)
                S.masserHalo:SetColor(1, 0.62, 0.50, 1); S.masserHalo:SetAlpha(math.min(1, 0.30 * bright))
                put(S.masserHalo, mx * gs, my * gs, 26 * gs, 26 * gs, 0, -0.5)
                S.masser:SetColor(1, 0.84, 0.76, 1); S.masser:SetAlpha(math.min(1, bright))
                put(S.masser, mx * gs, my * gs, 12 * gs, 12 * gs, a * 0.2, 0)
                S.secundaHalo:SetColor(0.75, 0.85, 1, 1); S.secundaHalo:SetAlpha(math.min(1, 0.28 * bright))
                put(S.secundaHalo, sx * gs, sy * gs, 16 * gs, 16 * gs, 0, -0.4)
                S.secunda:SetColor(0.92, 0.95, 1, 1); S.secunda:SetAlpha(math.min(1, bright))
                put(S.secunda, sx * gs, sy * gs, 7 * gs, 7 * gs, -a * 0.3, 0.1)
                pool(S.pool, 0.70, 0.78, 1, 0.16, 40, 16)

            elseif key == "oven" then
                -- three curls of steam, each a string of soft puffs that rise, widen, sway and fade
                for k = 1, 12 do
                    local strand = (k - 1) % 3
                    local u = (now * 0.28 + (k - 1) / 12 + i * 0.17) % 1          -- 0 just leaving the paper, 1 gone
                    local side = (strand - 1) * 6 + (2 + 5 * u) * math.sin(now * 1.1 + u * 5 + strand * 2)
                    local m = S.steam[k]
                    m:SetColor(1, 0.97, 0.92, 1)
                    m:SetAlpha(math.min(1, 0.55 * math.sin(u * math.pi) ^ 1.5 * bright))
                    local w = (3 + 7 * u) * gs
                    put(m, side * gs, (3 + 26 * u) * gs, w, w * 1.3, 0, 0.5)
                end
                pool(S.pool, 1, 0.70, 0.40, 0.20 + 0.03 * math.sin(now * 1.2 + i), 38, 16)

            elseif key == "coin" then
                -- one turn every 7 seconds; the coin's width follows the turn, so it narrows to its edge and back
                local a = (now + i * 1.7) * (2 * math.pi / 7)
                local c = math.cos(a)
                local up = (22 + 1.2 * math.sin(now * 0.9 + i)) * gs
                local D = 9 * gs
                local w = math.max(0.06, math.abs(c)) * D
                local front = c >= 0
                local shade = front and 1 or 0.78                       -- the back is a little darker
                -- the coin's thickness: a darker copy just behind it, showing as a gold edge when it's side-on
                S.coinEdge:SetColor(0.55 * shade, 0.38 * shade, 0.10 * shade, 1); S.coinEdge:SetAlpha(math.min(1, bright))
                put(S.coinEdge, (front and 0.35 or -0.35) * gs * math.abs(math.sin(a)), up, math.max(w, 0.7 * gs), D, 0, -0.1)
                if front then S.coin:SetTextureCoords(0, 1, 0, 1) else S.coin:SetTextureCoords(1, 0, 0, 1) end
                S.coin:SetColor(shade, shade, shade, 1); S.coin:SetAlpha(math.min(1, bright))
                put(S.coin, 0, up, w, D, 0, 0)
                -- a glint when the face turns square to you
                local g = math.max(0, (math.abs(c) - 0.9) / 0.1) ^ 2
                if g > 0.01 then
                    S.glint:SetColor(1, 0.95, 0.75, 1); S.glint:SetAlpha(math.min(1, g * bright))
                    put(S.glint, -2.2 * gs, up + 2.4 * gs, 7 * gs * g, 7 * gs * g, now * 0.5, 0.3)
                end
                pool(S.pool, 1, 0.80, 0.35, 0.18 + 0.10 * math.abs(c), 34, 14)

            elseif key == "hollowjack" then
                local up = (24 + 2 * math.sin(now * 0.8 + i)) * gs
                local roll = 0.08 * math.sin(now * 0.6 + i * 2)
                local side = 1.2 * gs * math.sin(now * 0.45 + i)
                local fl = 0.75 + 0.15 * math.sin(now * 11 + i) + 0.10 * math.sin(now * 17 + i * 3)   -- the candle inside
                local D = 12 * gs
                S.jackHalo:SetColor(1, 0.50, 0.12, 1); S.jackHalo:SetAlpha(math.min(1, 0.35 * fl * bright))
                put(S.jackHalo, side, up, 30 * gs, 30 * gs, 0, -0.5)
                S.jack:SetColor(1, 1, 1, 1); S.jack:SetAlpha(math.min(1, bright))
                put(S.jack, side, up, D, D, roll, 0)
                S.jackFace:SetColor(1, 0.78, 0.30, 1); S.jackFace:SetAlpha(math.min(1, fl * bright))
                put(S.jackFace, side, up, D, D, roll, 0.2)
                for k = 1, 5 do                                           -- sparks rising off the stem
                    local m = S.motes[k]
                    local u = (now * 0.35 + k * 0.2 + i * 0.1) % 1
                    m:SetColor(1, 0.55, 0.15, 1)
                    m:SetAlpha(math.min(1, 0.8 * math.sin(u * math.pi) * bright))
                    put(m, side + (2 * math.sin(now * 2 + k * 1.3) + (k - 3)) * gs, up + (6 + u * 14) * gs, 1.2 * gs, 1.2 * gs, 0, 0.4)
                end
                pool(S.pool, 1, 0.50, 0.15, 0.20 * fl, 36, 14)

            elseif key == "toad" then
                local D = 12 * gs
                local function at(f) return (f[1] - 0.5) * D, D / 2 + (0.5 - f[2]) * D end
                local mx, my = at(TOAD_MOUTH)
                local t = (now + i * 3.7) % 10
                -- breathing: the throat sac swells and shrinks under the jaw; a big gulp after a catch
                local tx, ty = at(TOAD_THROAT)
                local puff = 0.55 + 0.12 * math.sin(now * 2.4 + i)
                if t > 6.35 and t < 7.2 then puff = puff + 0.5 * math.sin((t - 6.35) / 0.85 * math.pi) end
                S.throat:SetColor(1, 1, 1, 1); S.throat:SetAlpha(math.min(1, bright))
                put(S.throat, tx, ty - 0.5 * gs, 3.2 * gs * puff, 2.4 * gs * puff, 0, -0.1)
                S.toad:SetColor(1, 1, 1, 1); S.toad:SetAlpha(math.min(1, bright))
                put(S.toad, 0, D / 2, D, D, 0, 0)
                -- a slow blink now and then
                local bt = (now + i * 1.9) % 4.3
                if bt < 0.16 then
                    local ex, ey = at(TOAD_EYE)
                    S.lid:SetColor(1, 1, 1, 1); S.lid:SetAlpha(math.min(1, bright))
                    put(S.lid, ex, ey, 1.6 * gs, 1.6 * gs, 0, 0.1)
                end
                -- the fly: buzzing about to the toad's right; at 6 s it's caught
                local function fly(fs, fu)
                    local f = (math.floor(now * 30) % 2 == 0) and S.flyA or S.flyB
                    f:SetColor(1, 1, 1, 1); f:SetAlpha(math.min(1, bright))
                    put(f, fs, fu, 1.8 * gs, 1.8 * gs, 0.4 * math.sin(now * 9), 0.3)
                end
                local hs = (14 + 3 * math.sin(now * 2.1 + i) + 0.6 * math.sin(now * 23)) * gs
                local hu = (9 + 2 * math.sin(now * 1.7 + i) + 0.6 * math.sin(now * 19)) * gs
                local ss, su = 13 * gs, my + 1 * gs                        -- where the fly is when the tongue strikes
                if t < 6 then
                    local k = smooth((t - 5.2) / 0.8)                       -- drifting into range just before
                    local enter = 1 - smooth(t / 1.2)                       -- a new fly arriving from the right
                    fly(hs + (ss - hs) * k + 20 * gs * enter, hu + (su - hu) * k + 6 * gs * enter)
                elseif t < 6.35 then
                    -- out in 0.12 s, back in 0.23 s with the fly stuck to the tip
                    local reach = t < 6.12 and (t - 6) / 0.12 or 1 - (t - 6.12) / 0.23
                    local dx, dy = ss - mx, su - my
                    local L = math.sqrt(dx * dx + dy * dy) * reach
                    local ang = (math.atan2 or math.atan)(dy, dx)
                    local cx, cy = mx + math.cos(ang) * L / 2, my + math.sin(ang) * L / 2
                    S.tongue:SetColor(1, 1, 1, 1); S.tongue:SetAlpha(math.min(1, bright))
                    put(S.tongue, cx, cy, math.max(L, 0.3 * gs), 1.2 * gs, ang, 0.2)
                    if t >= 6.12 then fly(mx + math.cos(ang) * L, my + math.sin(ang) * L) end
                end
                pool(S.pool, 0.55, 0.85, 0.35, 0.14, 34, 14)

            elseif key == "paint" then
                -- lying flat on the book (like the paw prints); the pool turns very slowly, so the marbling swirls
                local hd = i * 1.1
                S.paintPool:SetColor(1, 1, 1, 1); S.paintPool:SetAlpha(math.min(1, bright))
                flat(S.paintPool, 0, 0, 20 * gs, 20 * gs, hd + now * 0.04)
                -- the brush lies across the pool, its paint-dipped tip resting in it
                S.brush:SetColor(1, 1, 1, 1); S.brush:SetAlpha(math.min(1, bright))
                flat(S.brush, 0, 0, 21 * gs, 2.6 * gs, hd + 0.7)
                -- a wet gleam drifting over the paint
                S.gleam:SetColor(1, 1, 1, 1); S.gleam:SetAlpha(math.min(1, (0.22 + 0.08 * math.sin(now * 0.9)) * bright))
                flat(S.gleam, 4 * gs * math.sin(now * 0.31 + i), 3 * gs * math.cos(now * 0.23 + i), 7 * gs, 3 * gs, hd + 0.3 * math.sin(now * 0.2))
                -- little rings spreading on the paint, one every couple of seconds, each somewhere new
                for k = 1, 3 do
                    local r = S.ripples[k]
                    local u = (now * 0.33 + k / 3 + i * 0.1) % 1
                    local n = math.floor(now * 0.33 + k / 3 + i * 0.1)
                    local ax = (hash(n, k) - 0.5) * 10 * gs
                    local az = (hash(k, n) - 0.5) * 10 * gs
                    r:SetColor(0.85, 0.92, 1, 1); r:SetAlpha(math.min(1, 0.45 * (1 - u) * bright))
                    flat(r, ax, az, (1 + 4 * u) * gs, (1 + 4 * u) * gs, 0)
                end
                pool(S.pool, 0.55, 0.70, 1, 0.12, 36, 14)

            elseif key == "testtube" then
                -- the three pictures share one canvas, so the spill always lines up with the tube's mouth
                local hd = i * 0.9 + 0.4
                local D = 18 * gs
                local t = (now + i * 2.3) % 18
                local a1 = smooth(t / 5) * (1 - smooth((t - 15) / 3))            -- spreading over 10 s, soaking away
                local a2 = smooth((t - 5) / 5) * (1 - smooth((t - 14) / 3))
                local glowA = 0.25 + 0.25 * a1 + 0.2 * a2 + 0.05 * math.sin(now * 2.1)
                S.oozeGlow:SetColor(0.45, 1, 0.3, 1); S.oozeGlow:SetAlpha(math.min(1, glowA * bright))
                flat(S.oozeGlow, 0, 0, D * 1.3, D * 1.3, hd)
                S.ooze2:SetColor(1, 1, 1, 1); S.ooze2:SetAlpha(math.min(1, a2 * bright))
                flat(S.ooze2, 0, 0, D, D, hd)
                S.ooze1:SetColor(1, 1, 1, 1); S.ooze1:SetAlpha(math.min(1, a1 * bright))
                flat(S.ooze1, 0, 0, D, D, hd)
                S.tube:SetColor(1, 1, 1, 1); S.tube:SetAlpha(math.min(1, bright))
                flat(S.tube, 0, 0, D, D, hd)
                -- the mouth of the tube is at the middle of the picture, so the big bubble needs no turning
                -- a big glossy bubble swells at the tube's mouth every 3 s, wobbles, and pops in a puff
                local bu = (now / 3 + i * 0.37) % 1
                local grow = smooth(bu / 0.8)
                if bu < 0.8 then
                    local wob = 1 + 0.06 * math.sin(now * 14)
                    local sz = (0.8 + 3.4 * grow) * gs
                    S.blorp:SetColor(0.65, 1, 0.5, 1); S.blorp:SetAlpha(math.min(1, (0.6 + 0.4 * grow) * bright))
                    put(S.blorp, 0, 0.8 * gs + sz * 0.5, sz * wob, sz / wob, 0, 0.8)
                else
                    local p = (bu - 0.8) / 0.2                                      -- the pop: a quick bright puff
                    S.blorpGlow:SetColor(0.6, 1, 0.45, 1); S.blorpGlow:SetAlpha(math.min(1, 0.7 * (1 - p) * bright))
                    put(S.blorpGlow, 0, 2.5 * gs + 3 * p * gs, (4 + 8 * p) * gs, (4 + 8 * p) * gs, 0, 0.8)
                end
                -- small bubbles all over the goo (more as the puddle spreads), rising a little and popping
                local nb = 3 + math.floor(6 * math.max(a1, a2))
                for k = 1, 9 do
                    local b = S.bubbles[k]
                    if k <= nb then
                        local u = (now * (0.55 + 0.1 * (k % 3)) + k * 0.13 + i * 0.1) % 1
                        local n = math.floor(now * (0.55 + 0.1 * (k % 3)) + k * 0.13 + i * 0.1)
                        local pop = u > 0.85 and (u - 0.85) / 0.15 or 0
                        local sz = (0.5 + 1.0 * u + 1.4 * pop) * gs
                        local spread = 5 + 7 * math.max(a1, a2)
                        b:SetColor(0.6, 1, 0.5, 1); b:SetAlpha(math.min(1, (u < 0.85 and 0.8 or 0.8 * (1 - pop)) * bright))
                        put(b, (hash(n, k) - 0.3) * spread * gs, (0.6 + 1.6 * u) * gs, sz, sz, 0, (hash(k, n) - 0.5) * spread * gs)
                    end
                end
                -- thick green fumes curling up: puffs that rise, widen, twist and thin out
                for k = 1, 9 do
                    local m = S.fumes[k]
                    local u = (now * 0.16 + k / 9 + i * 0.1) % 1
                    local curl = math.sin(now * 0.7 + k * 1.9 + u * 6) * (2 + 6 * u)
                    m:SetColor(0.45, 1, 0.35, 1)
                    m:SetAlpha(math.min(1, (0.30 + 0.25 * math.max(a1, a2)) * math.sin(u * math.pi) ^ 1.3 * bright))
                    local w = (3 + 10 * u) * gs
                    put(m, (((k % 3) - 1) * 2 + curl) * gs, (2 + 30 * u) * gs, w, w * 1.25, 0.3 * math.sin(now * 0.5 + k), 0.5)
                end
                pool(S.pool, 0.45, 1, 0.30, 0.14 + 0.08 * a2, 36, 14)

            elseif key == "music" then
                -- each note rises over about 4 s along its own lane, swaying to a beat (about 100 a minute)
                local beat = now * 1.7 * math.pi
                for k = 1, 9 do
                    local m = S.notes[k]
                    local speed = 0.20 + 0.04 * (k % 3)
                    local u = (now * speed + k * 0.37 + i * 0.21) % 1
                    local lane = ((k * 5) % 9) / 8 - 0.5
                    local side = (lane * 24 + 3 * math.sin(beat * 0.5 + k)) * gs
                    local up = (2 + 34 * u + 1.2 * math.abs(math.sin(beat + k))) * gs        -- a little hop on each beat
                    local a = math.min(1, u * 5, (1 - u) * 3)
                    local warm = 0.85 + 0.15 * math.sin(k * 1.9)
                    m:SetColor(1, 0.78 * warm + 0.1, 0.40 * warm, 1)
                    m:SetAlpha(math.min(1, a * bright))
                    local sz = (k == 9 and 7 or 5) * gs * (0.8 + 0.2 * math.sin(k * 2.7) + 0.1 * a)
                    put(m, side, up, sz, sz, 0.25 * math.sin(beat * 0.5 + k * 1.3), 0.5)
                end
                pool(S.pool, 1, 0.80, 0.45, 0.15 + 0.03 * math.abs(math.sin(beat)), 36, 14)

            elseif key == "pipe" then
                local W, H = 20 * gs, 10 * gs
                S.pipe:SetColor(1, 1, 1, 1); S.pipe:SetAlpha(math.min(1, bright))
                put(S.pipe, 0, H / 2, W, H, 0, 0)
                local bx, by = (PIPE_BOWL[1] - 0.5) * W, H / 2 + (0.5 - PIPE_BOWL[2]) * H
                -- the ember breathes slowly, as if someone just set the pipe down
                local breath = 0.55 + 0.25 * math.sin(now * 0.9 + i) + 0.08 * math.sin(now * 5.3 + i)
                S.ember:SetColor(1, 0.45, 0.15, 1); S.ember:SetAlpha(math.min(1, breath * bright))
                put(S.ember, bx, by + 0.2 * gs, 4 * gs, 2 * gs, 0, 0.3)
                -- one lazy ribbon of smoke: puffs that leave the bowl one after another, so together they draw
                -- a slow S-curve that drifts and widens as it rises (about 9 s from bowl to gone)
                for k = 1, 20 do
                    local m = S.smoke[k]
                    local u = (now / 9 + k / 20 + i * 0.07) % 1
                    local born = now - u * 9                                   -- when this puff left the bowl
                    local drift = math.sin(born * 0.35 + i) * 3                -- the ribbon wanders slowly
                    local curl = math.sin(u * 7 + born * 0.4) * (0.3 + 4 * u)
                    m:SetColor(0.82, 0.82, 0.84, 1)
                    m:SetAlpha(math.min(1, 0.30 * math.min(1, u * 8) * (1 - u) ^ 1.4 * bright))
                    local w = (1.6 + 7 * u) * gs
                    put(m, bx + (drift * u + curl) * gs, by + (1 + 30 * u) * gs, w, w * (1.6 - 0.5 * u), 0.4 * math.sin(born + k), 0.5)
                end
                pool(S.pool, 1, 0.75, 0.50, 0.10, 34, 14)

            elseif SHIELDS[key] then
                local sh = SHIELDS[key]
                -- the emblem picture comes from the game, the way the alliance wax seals get theirs
                if S.emblemKey ~= key then
                    S.emblemKey = key
                    local f = HE.EMBLEMS and HE.EMBLEMS[sh.emblem]
                    local path = f and f()
                    S.emblemOK = path ~= nil and path ~= ""
                    if S.emblemOK then
                        S.shieldEmblem:SetTexture(path)
                        if S.shieldEmblem.SetDesaturation then S.shieldEmblem:SetDesaturation(1) end   -- so it can be pressed in gold
                    end
                end
                -- one slow turn every 12 seconds
                local a = (now + i * 2.3) * (2 * math.pi / 12)
                local c = math.cos(a)
                local up = (24 + 1 * math.sin(now * 0.6 + i)) * gs
                local D = 14 * gs
                local w = math.max(0.05, math.abs(c)) * D
                local front = c >= 0
                local shade = front and 1 or 0.6
                S.shieldHalo:SetColor(sh.glow[1], sh.glow[2], sh.glow[3], 1)
                S.shieldHalo:SetAlpha(math.min(1, (0.25 + 0.12 * math.abs(c)) * bright))
                put(S.shieldHalo, 0, up, 30 * gs, 30 * gs, 0, -0.5)
                -- thickness: a darker copy of the rim just behind, showing when it's side-on
                S.shieldEdge:SetColor(0.45, 0.32, 0.10, 1); S.shieldEdge:SetAlpha(math.min(1, bright))
                put(S.shieldEdge, (front and 0.4 or -0.4) * gs * math.abs(math.sin(a)), up, math.max(w, 0.8 * gs), D, 0, -0.1)
                S.shieldField:SetColor(sh.field[1] * shade, sh.field[2] * shade, sh.field[3] * shade, 1); S.shieldField:SetAlpha(math.min(1, bright))
                put(S.shieldField, 0, up, w, D, 0, 0)
                if front and S.emblemOK then
                    if c >= 0 then S.shieldEmblem:SetTextureCoords(0, 1, 0, 1) end
                    S.shieldEmblem:SetColor(1, 0.86, 0.50, 1); S.shieldEmblem:SetAlpha(math.min(1, bright))
                    put(S.shieldEmblem, 0, up + 0.4 * gs, w * 0.62, D * 0.62, 0, 0.1)
                end
                S.shieldRim:SetColor(shade, shade, shade, 1); S.shieldRim:SetAlpha(math.min(1, bright))
                put(S.shieldRim, 0, up, w, D, 0, 0.2)
                pool(S.pool, sh.glow[1], sh.glow[2], sh.glow[3], 0.14, 36, 14)

            elseif key == "trout" then
                -- a watery shimmer lying on the book
                S.water:SetColor(0.45, 0.70, 1, 1); S.water:SetAlpha(math.min(1, (0.28 + 0.06 * math.sin(now * 1.3 + i)) * bright))
                flat(S.water, 0, 0, 30 * gs, 22 * gs, now * 0.05)
                -- one leap every 7 s: out at the left, a 1.3 s arc, back in at the right
                local CYCLE, JUMP = 7, 1.3
                local t = (now + i * 2.9) % CYCLE
                local x0, x1, peak = -9 * gs, 9 * gs, 19 * gs
                local function arc(u) return x0 + (x1 - x0) * u, peak * 4 * u * (1 - u) end
                if t < JUMP then
                    local u = t / JUMP
                    local fx, fy = arc(u)
                    local vx, vy = (x1 - x0), peak * 4 * (1 - 2 * u)               -- direction of travel
                    local ang = (math.atan2 or math.atan)(vy, vx) * FISH_ROLL_SIGN
                    local wiggle = 0.12 * math.sin(now * 18)
                    S.trout:SetColor(1, 1, 1, 1); S.trout:SetAlpha(math.min(1, math.min(1, u * 12, (1 - u) * 12) * bright))
                    put(S.trout, fx, fy + 1 * gs, 12 * gs, 6 * gs, ang + wiggle, 0.3)
                end
                -- splashes: droplets thrown up where the trout leaves the water and where it dives back in
                local function splash(t0, sx, n0, n1, big)
                    local a = t - t0
                    if a < 0 or a > 0.9 then return end
                    for k = n0, n1 do
                        local d = S.drops[k]
                        local spread = (hash(k, math.floor((now + i * 2.9) / CYCLE)) - 0.5) * 2
                        local vx0, vy0 = spread * 9 * gs * big, (14 + 6 * hash(k, 3)) * gs * big
                        local dx, dy = vx0 * a, vy0 * a - 32 * gs * a * a
                        if dy > -0.5 * gs then
                            d:SetColor(0.75, 0.90, 1, 1); d:SetAlpha(math.min(1, 0.9 * (1 - a / 0.9) * bright))
                            put(d, sx + dx, 1 * gs + dy, 1.2 * gs, 1.5 * gs, 0, 0.5)
                        end
                    end
                end
                splash(0, x0, 1, 5, 0.8)
                splash(JUMP, x1, 6, 12, 1.1)
                -- ripple rings spreading where it left and where it went back in
                for k, info in ipairs({ { 0, x0 }, { JUMP, x1 } }) do
                    local a = (t - info[1]) / 2.5
                    if a > 0 and a < 1 then
                        local r = S.splashRings[k]
                        r:SetColor(0.80, 0.92, 1, 1); r:SetAlpha(math.min(1, 0.6 * (1 - a) * bright))
                        flat(r, rx * info[2], rz * info[2], (1.5 + 9 * a) * gs, (1.5 + 9 * a) * gs, 0)
                    end
                end
                pool(S.pool, 0.45, 0.70, 1, 0.14, 36, 14)

            elseif key == "firefly" then
                -- a slow lap of the paper every 14 s, bobbing as it goes
                local function path(tt)
                    local a = tt * (2 * math.pi / 14) + i
                    return 13 * math.sin(a), 11 + 3 * math.sin(tt * 0.9 + i) + 1.5 * math.sin(tt * 2.3), 9 * math.cos(a)
                end
                -- the blink: about a second of glow (swelling and fading), then two seconds dark
                local function lit(tt)
                    local u = ((tt + i * 0.7) % 3) / 1.1
                    return u < 1 and math.sin(u * math.pi) ^ 1.5 or 0
                end
                local bs, bu, bf = path(now)
                local ps = path(now - 0.05)
                local right = bs >= ps
                local glow = lit(now)
                -- a faint trail where it was a moment ago, only while it was lit
                for k = 1, 8 do
                    local age = k * 0.12
                    local s0, u0, f0 = path(now - age)
                    local g = lit(now - age) * (1 - k / 9)
                    local m = S.ffTrail[k]
                    if g > 0.02 then
                        m:SetColor(0.80, 1, 0.40, 1); m:SetAlpha(math.min(1, 0.45 * g * bright))
                        put(m, s0 * gs, u0 * gs, 1.6 * gs, 1.6 * gs, 0, f0 * gs)
                    end
                end
                if right then S.ffBody:SetTextureCoords(0, 1, 0, 1) else S.ffBody:SetTextureCoords(1, 0, 0, 1) end
                S.ffBody:SetColor(1, 1, 1, 1); S.ffBody:SetAlpha(math.min(1, (0.75 + 0.25 * glow) * bright))
                put(S.ffBody, bs * gs, bu * gs, 2.2 * gs, 2.2 * gs, 0.1 * math.sin(now * 3), bf * gs)
                local tail = (right and -0.6 or 0.6) * gs                 -- the lantern is at the back
                if glow > 0.01 then
                    S.ffLight:SetColor(0.85, 1, 0.45, 1); S.ffLight:SetAlpha(math.min(1, glow * bright))
                    put(S.ffLight, bs * gs + tail, bu * gs - 0.2 * gs, 2.8 * gs, 2.8 * gs, 0, bf * gs + 0.1)
                    S.ffHalo:SetColor(0.75, 1, 0.35, 1); S.ffHalo:SetAlpha(math.min(1, 0.35 * glow * bright))
                    put(S.ffHalo, bs * gs + tail, bu * gs, 12 * gs, 12 * gs, 0, bf * gs - 0.1)
                end
                pool(S.pool, 0.75, 1, 0.40, 0.04 + 0.10 * glow, 34, 14)

            elseif key == "welkynd" or key == "varla" then
                -- a crystal hovering over the book, turning slowly (its width follows the turn) and pulsing;
                -- motes of light drift up into it. Varla: whiter, its colours shifting, a bright flare now and then
                local varla = key == "varla"
                S.crystal:SetTexture(HE.TEX .. (varla and "ayleid_varla.dds" or "ayleid_welkynd.dds"))
                S.crystalBack:SetTexture(HE.TEX .. (varla and "ayleid_varla.dds" or "ayleid_welkynd.dds"))
                local a = (now + i * 2.1) * (2 * math.pi / 11)
                local c = math.cos(a)
                local up = (21 + 1.4 * math.sin(now * 0.8 + i)) * gs
                local w = (0.45 + 0.55 * math.abs(c)) * 5.2 * gs
                local beat = 0.75 + 0.25 * math.sin(now * 2.2 + i)
                local flare = 0
                if varla then
                    local u = ((now + i * 1.3) % 7) / 0.9
                    if u < 1 then flare = math.sin(u * math.pi) end
                end
                if c >= 0 then S.crystal:SetTextureCoords(0, 1, 0, 1) else S.crystal:SetTextureCoords(1, 0, 0, 1) end
                local r, g, b = 1, 1, 1
                if varla then
                    local h = now * 0.6 + i
                    r, g, b = 0.88 + 0.12 * math.sin(h), 0.88 + 0.12 * math.sin(h + 2.1), 0.88 + 0.12 * math.sin(h + 4.2)
                end
                S.crystal:SetColor(r, g, b, 1); S.crystal:SetAlpha(math.min(1, bright))
                put(S.crystal, 0, up, w, 10.5 * gs, 0, 0)
                -- its light: a soft additive copy behind, breathing with the pulse
                S.crystalBack:SetColor(varla and 1 or 0.55, varla and 1 or 0.80, 1, 1)
                S.crystalBack:SetAlpha(math.min(1, (0.35 * beat + 0.6 * flare) * bright))
                put(S.crystalBack, 0, up, w * 1.5, 14 * gs, 0, -0.2)
                -- motes rising from the book into the crystal
                for k = 1, 8 do
                    local m = S.aStars[k]
                    local u = ((now * 0.25 + k / 8 + i * 0.37) % 1)
                    local ang = k * 2.4 + i
                    local rad = (1 - u) * 7
                    m:SetColor(varla and 1 or 0.65, varla and 0.95 or 0.88, 1, 1)
                    m:SetAlpha(math.min(1, math.sin(u * math.pi) * 0.8 * bright))
                    put(m, rad * math.sin(ang) * gs, (4 + u * (up / gs - 4)) * gs, 1.4 * gs, 1.4 * gs, now, rad * math.cos(ang) * gs)
                end
                for k = 9, 14 do S.aStars[k]:SetHidden(true) end
                if flare > 0.05 then
                    S.glint:SetColor(1, 1, 1, 1); S.glint:SetAlpha(math.min(1, flare * bright))
                    put(S.glint, 0, up, 12 * gs * flare, 12 * gs * flare, now * 0.3, 0.3)
                end
                pool(S.pool, varla and 0.95 or 0.55, varla and 0.92 or 0.80, 1, 0.16 + 0.08 * beat + 0.2 * flare, 34, 14)

            elseif key == "starlight" then
                -- the Ayleids worshipped the light of the stars: starlight spirals up from the pages and fades
                for k = 1, 14 do
                    local m = S.aStars[k]
                    local u = ((now / 9) + k / 14 + i * 0.21) % 1                   -- each rises over 9 s
                    local ang = u * 5.5 + k * 0.45 + i
                    local rad = (2 + 7 * u)
                    local tw = 0.7 + 0.3 * math.sin(now * 5 + k * 1.7)                -- a twinkle
                    m:SetColor(0.78 + 0.22 * ((k % 3) / 2), 0.86, 1, 1)
                    m:SetAlpha(math.min(1, math.sin(u * math.pi) ^ 0.8 * tw * bright))
                    local sz = (1.0 + 1.6 * (1 - math.abs(u - 0.4))) * gs
                    put(m, rad * math.sin(ang) * gs, (3 + 30 * u) * gs, sz, sz, now * 0.2 + k, rad * math.cos(ang) * gs)
                end
                pool(S.pool, 0.75, 0.85, 1, 0.14, 34, 14)

            elseif key == "glyphs" then
                -- a ring of softly lit Ayleid glyphs circling the book, each brightening in turn
                for k = 1, 8 do
                    local m = S.aGlyphs[k]
                    local ang = (now * (2 * math.pi / 24)) + k * (2 * math.pi / 8) + i
                    local lit = 0.45 + 0.55 * math.max(0, math.sin(now * 1.1 - k * 0.8)) ^ 2
                    local front = math.cos(ang)
                    m:SetColor(0.55, 0.82, 1, 1)
                    m:SetAlpha(math.min(1, lit * (0.55 + 0.45 * (front + 1) / 2) * bright))
                    put(m, 15 * math.sin(ang) * gs, (11 + 0.8 * math.sin(now * 1.3 + k)) * gs, 4.2 * gs, 4.2 * gs, 0, 15 * front * gs)
                end
                pool(S.pool, 0.50, 0.78, 1, 0.16, 38, 16)

            elseif key == "feather" then
                -- the swing: a slow pendulum, about 5 s each way and back, its ends a little higher than its middle
                local a = (now + i * 1.9) * (2 * math.pi / 5.2)
                local side = 7 * math.sin(a) * gs
                local up = (22 + 2.2 * (1 - math.cos(2 * a)) / 2 + 1.0 * math.sin(now * 0.37 + i)) * gs
                local tip = -0.38 * math.sin(a) + 0.05 * math.sin(now * 2.1)          -- tipping into the swing
                -- the turn: a slow quarter-turn and back now and then, so it shows its edge
                local spin = math.cos((now + i * 3.3) * (2 * math.pi / 17))
                local w = (0.25 + 0.75 * math.abs(spin)) * 3.6 * gs
                if spin >= 0 then S.feather:SetTextureCoords(0, 1, 0, 1) else S.feather:SetTextureCoords(1, 0, 0, 1) end
                S.featherHalo:SetColor(1, 0.95, 0.82, 1); S.featherHalo:SetAlpha(math.min(1, 0.22 * bright))
                put(S.featherHalo, side, up, 18 * gs, 22 * gs, 0, -0.3)
                S.feather:SetColor(1, 1, 1, 1); S.feather:SetAlpha(math.min(1, bright))
                put(S.feather, side, up, w, 14 * gs, tip, 0)
                pool(S.pool, 1, 0.95, 0.82, 0.10, 34, 14)

            elseif key == "bee" then
                -- a lazy figure-eight round the book: side to side, up and down, and in front of it and behind
                local function path(t)
                    local a = t * 0.85 + i * 1.3
                    return 16 * math.sin(a), 16 + 6 * math.sin(2 * a) + 1.2 * math.sin(t * 7), 7 * math.cos(a)
                end
                local bs, bu, bf = path(now)
                local ps = path(now - 0.05)
                local goingRight = bs >= ps
                -- pollen: where the bee was a moment ago, drifting down and fading
                for k = 1, NPOLLEN do
                    local age = k * 0.11
                    local s0, u0, f0 = path(now - age)
                    local m = S.pollen[k]
                    m:SetColor(1, 0.82, 0.30, 1)
                    m:SetAlpha(math.min(1, 0.75 * (1 - k / (NPOLLEN + 1)) * bright))
                    local wob = 0.6 * math.sin(k * 2.3 + now * 2)
                    put(m, (s0 + wob) * gs, (u0 - 1.5 - age * 3.5) * gs, 1.7 * gs, 1.7 * gs, 0, f0 * gs - 0.2)
                end
                local W = 8 * gs
                local tilt = (goingRight and -1 or 1) * 0.12 + 0.05 * math.sin(now * 5)
                local body = S.beeBody
                if goingRight then body:SetTextureCoords(0, 1, 0, 1) else body:SetTextureCoords(1, 0, 0, 1) end
                body:SetColor(1, 1, 1, 1); body:SetAlpha(math.min(1, bright))
                put(body, bs * gs, bu * gs, W, W, tilt, bf * gs)
                -- wings: a fast flutter (their height flicks between full and almost nothing)
                local flap = 0.35 + 0.65 * math.abs(math.sin(now * 38))
                local wx = (goingRight and -0.5 or 0.5) * gs
                for k, w in ipairs({ S.wingBack, S.wingFront }) do
                    w:SetColor(0.9, 0.97, 1, 1); w:SetAlpha(math.min(1, (k == 1 and 0.55 or 0.8) * bright))
                    put(w, bs * gs + wx + (k - 1.5) * 0.8 * gs, bu * gs + 3.2 * gs, 4 * gs, 4.5 * gs * flap, tilt + (goingRight and 0.4 or -0.4), bf * gs + (k == 1 and -0.1 or 0.1))
                end
                pool(S.pool, 1, 0.80, 0.35, 0.12, 36, 14)
            end
        end
    end
end

EVENT_MANAGER:RegisterForEvent("HousersEphemeraSeasons", EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= "HousersEphemera" then return end
    EVENT_MANAGER:UnregisterForEvent("HousersEphemeraSeasons", EVENT_ADD_ON_LOADED)
    world = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraSeasonsWorld")
    world:SetHidden(false); world:SetDimensions(1, 1); world:SetMouseEnabled(false); world:SetClampedToScreen(false)
    world:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, -10, -10)
    world:Create3DRenderSpace(); world:SetDrawLayer(DL_BACKGROUND); world:SetDrawTier(DT_LOW)
    EVENT_MANAGER:RegisterForEvent("HousersEphemeraSeasons", EVENT_PLAYER_ACTIVATED, function() refresh() end)
    EVENT_MANAGER:RegisterForUpdate("HousersEphemeraSeasonsDraw", 0, draw)
end)
