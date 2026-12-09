-- Houser's Ephemera: Festivals.lua. Festivals of light from many traditions (Dec 8 2026, user: "All inclusive!").
-- Load after HousersEphemera.lua and Styles.lua in the manifest (next to Planes.lua).
--   menorah  "Hanukkah menorah": a nine-branched hanukkiah stands on the book; the shamash (the raised helper
--            candle) is lit first, then the eight candles light one after another, glow and flicker for a
--            while, and go out softly before it begins again.
--   kinara   "Kwanzaa kinara": seven candles, three red, the black one in the middle and three green; the black
--            is lit first, then the others outwards from the middle, side by side.
--   diya     "Diwali diyas": three little clay lamps on the book, their flames always dancing, warm light pooling.
--   lantern  "Lunar New Year lanterns": two red paper lanterns float over the book, swaying gently and glowing.
-- Test: /ephemera glow menorah | kinara | diya | lantern
local HE = HousersEphemera
local ADD, MIX = TEX_BLEND_MODE_ADD, TEX_BLEND_MODE_ALPHA

HE.GLOWS.menorah = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.85, 0.55, 0.03, ADD}, {0.70, 0.80, 1.00, 0.02, ADD}, {1.00, 0.92, 0.70, 0.02, ADD} } }   -- always 3 layers
HE.GLOWS.kinara  = { pulse = 0.3, depth = 0.10, layers = { {1.00, 0.80, 0.50, 0.03, ADD}, {1.00, 0.60, 0.50, 0.02, ADD}, {0.70, 1.00, 0.60, 0.02, ADD} } }
HE.GLOWS.diya    = { pulse = 0.4, depth = 0.15, layers = { {1.00, 0.70, 0.30, 0.05, ADD}, {1.00, 0.55, 0.25, 0.04, ADD}, {1.00, 0.85, 0.45, 0.03, ADD} } }
HE.GLOWS.lantern = { pulse = 0.4, depth = 0.10, layers = { {1.00, 0.35, 0.25, 0.04, ADD}, {1.00, 0.70, 0.30, 0.03, ADD}, {1.00, 0.50, 0.35, 0.02, ADD} } }
local NAMES = { { "menorah", "Hanukkah menorah" }, { "kinara", "Kwanzaa kinara" }, { "diya", "Diwali diyas" }, { "lantern", "Lunar New Year lanterns" } }
for _, n in ipairs(NAMES) do
    local have = false
    for _, o in ipairs(HE.GLOW_ORDER) do if o == n[1] then have = true end end
    if not have then table.insert(HE.GLOW_ORDER, n[1]) end
    if HE.GLOW_CHOICES then
        local c = false
        for _, g in ipairs(HE.GLOW_CHOICES) do if g.key == n[1] then c = true end end
        if not c then table.insert(HE.GLOW_CHOICES, { key = n[1], label = n[2] }) end
    end
end

-- where the wicks are on the pictures (0..1 across, 0..1 down), from tools/make_festivals.py
local MENORAH_TIPS = { 0.109, 0.199, 0.289, 0.379, 0.621, 0.711, 0.801, 0.891 }
local MENORAH_Y, SHAMASH_Y = 0.152, 0.012
local KINARA_X = { 0.133, 0.25, 0.367, 0.5, 0.633, 0.75, 0.867 }
local KINARA_Y, KINARA_MID_Y = 0.395, 0.324
local KINARA_ORDER = { 4, 3, 5, 2, 6, 1, 7 }                 -- the black in the middle first, then outwards
local DIYA_TIP = { 0.945, 0.344 }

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
    s = { flames = {}, halos = {} }
    s.pool = make3D("glow.dds", ADD, 1)
    s.menorah = make3D("fest_menorah.dds", MIX, 2)
    s.kinara = make3D("fest_kinara.dds", MIX, 2)
    s.diyas = {}
    for k = 1, 3 do s.diyas[k] = make3D("fest_diya.dds", MIX, 2) end
    s.lanterns, s.lanternGlow = {}, {}
    for k = 1, 2 do s.lanternGlow[k] = make3D("glow.dds", ADD, 1); s.lanterns[k] = make3D("fest_lantern.dds", MIX, 3) end
    for k = 1, 9 do s.halos[k] = make3D("glow.dds", ADD, 3); s.flames[k] = make3D("fest_flame.dds", ADD, 4) end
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
        if paper and (key == "menorah" or key == "kinara" or key == "diya" or key == "lantern") then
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
            -- a flame (with its little halo) standing on a wick at (side, up); lit 0..1
            local function flame(k, side, up, lit, size)
                if lit <= 0 then return end
                size = (size or 1) * gs
                local fl = 1 + 0.10 * math.sin(now * 13 + k * 1.7) + 0.06 * math.sin(now * 23 + k)
                local h = 3.0 * size * fl * (0.4 + 0.6 * lit)
                local f, g = S.flames[k], S.halos[k]
                f:SetColor(1, 1, 1, 1); f:SetAlpha(math.min(1, lit * bright))
                put(f, side + 0.08 * size * math.sin(now * 9 + k), up + h * 0.42, 1.5 * size, h, 0.06 * math.sin(now * 7 + k), 1)
                g:SetColor(1, 0.75, 0.4, 1); g:SetAlpha(math.min(1, (0.35 + 0.08 * math.sin(now * 11 + k)) * lit * bright))
                put(g, side, up + h * 0.4, 7 * size, 7 * size, 0, 0.5)
            end
            local function smooth(u) u = math.max(0, math.min(1, u)); return u * u * (3 - 2 * u) end

            if key == "menorah" then
                -- a 22 cm hanukkiah standing on the book; a 16-second cycle: shamash, then the eight, hold, out
                local W = 22 * gs
                local cy = W / 2 + 1 * gs
                S.menorah:SetColor(1, 1, 1, 1); S.menorah:SetAlpha(math.min(1, bright))
                put(S.menorah, 0, cy, W, W, 0, 0)
                local t = (now + i * 3.1) % 16
                local out = t > 14 and 1 - smooth((t - 14) / 1.5) or 1
                flame(9, 0, cy + (0.5 - SHAMASH_Y) * W - 0.3 * gs, smooth(t - 1) * out, 0.9)
                for k = 1, 8 do
                    flame(k, (MENORAH_TIPS[k] - 0.5) * W, cy + (0.5 - MENORAH_Y) * W - 0.3 * gs, smooth((t - 2.2 - k * 1.0) * 2) * out, 0.8)
                end
                S.pool:SetColor(1, 0.8, 0.45, 1)
                S.pool:SetAlpha(math.min(1, 0.25 * out * bright * smooth(t - 1)))
                put(S.pool, 0, cy + 4 * gs, 34 * gs, 20 * gs, 0, -2)

            elseif key == "kinara" then
                local W = 24 * gs
                local cy = W / 2 - 1 * gs
                S.kinara:SetColor(1, 1, 1, 1); S.kinara:SetAlpha(math.min(1, bright))
                put(S.kinara, 0, cy, W, W, 0, 0)
                local t = (now + i * 2.7) % 15
                local out = t > 13 and 1 - smooth((t - 13) / 1.5) or 1
                for n, k in ipairs(KINARA_ORDER) do
                    local y = (k == 4) and KINARA_MID_Y or KINARA_Y
                    flame(k, (KINARA_X[k] - 0.5) * W, cy + (0.5 - y) * W - 0.3 * gs, smooth((t - 1 - (n - 1) * 1.1) * 2) * out, 0.85)
                end
                S.pool:SetColor(1, 0.78, 0.45, 1)
                S.pool:SetAlpha(math.min(1, 0.22 * out * bright))
                put(S.pool, 0, cy, 36 * gs, 18 * gs, 0, -2)

            elseif key == "diya" then
                local W, H = 9 * gs, 6.75 * gs
                for k = 1, 3 do
                    local side = (k - 2) * 10 * gs
                    local d = S.diyas[k]
                    d:SetColor(1, 1, 1, 1); d:SetAlpha(math.min(1, bright))
                    put(d, side, H / 2, W, H, 0, 0)
                    flame(k, side + (DIYA_TIP[1] - 0.5) * W, H / 2 + (0.5 - DIYA_TIP[2]) * H - 0.2 * gs, 1, 1.5)   -- bigger: 0.9 read as a dot (Dec 8)
                end
                S.pool:SetColor(1, 0.65, 0.3, 1)
                S.pool:SetAlpha(math.min(1, (0.32 + 0.05 * math.sin(now * 3.3)) * bright))
                put(S.pool, 0, 4 * gs, 44 * gs, 18 * gs, 0, -2)

            elseif key == "lantern" then
                for k = 1, 2 do
                    local side = (k == 1 and -7 or 7) * gs
                    local up = (26 + (k == 1 and 0 or 5) + 1.2 * math.sin(now * 0.9 + k * 2 + i)) * gs
                    local roll = 0.07 * math.sin(now * 0.8 + k * 1.3 + i)
                    local g = S.lanternGlow[k]
                    g:SetColor(1, 0.45, 0.25, 1)
                    g:SetAlpha(math.min(1, (0.45 + 0.1 * math.sin(now * 2.2 + k)) * bright))
                    put(g, side, up + 1.5 * gs, 22 * gs, 22 * gs, 0, -1)
                    local l = S.lanterns[k]
                    l:SetColor(1, 1, 1, 1); l:SetAlpha(math.min(1, bright))
                    put(l, side, up, 9 * gs, 13.5 * gs, roll, 0)
                end
            end
        end
    end
end

EVENT_MANAGER:RegisterForEvent("HousersEphemeraFestivals", EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= "HousersEphemera" then return end
    EVENT_MANAGER:UnregisterForEvent("HousersEphemeraFestivals", EVENT_ADD_ON_LOADED)
    world = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraFestivalsWorld")
    world:SetHidden(false); world:SetDimensions(1, 1); world:SetMouseEnabled(false); world:SetClampedToScreen(false)
    world:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, -10, -10)
    world:Create3DRenderSpace(); world:SetDrawLayer(DL_BACKGROUND); world:SetDrawTier(DT_LOW)
    EVENT_MANAGER:RegisterForEvent("HousersEphemeraFestivals", EVENT_PLAYER_ACTIVATED, function() refresh() end)
    EVENT_MANAGER:RegisterForUpdate("HousersEphemeraFestivalsDraw", 0, draw)
end)
