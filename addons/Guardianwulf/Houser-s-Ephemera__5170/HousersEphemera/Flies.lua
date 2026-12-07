-- Houser's Ephemera: the flies (user idea, Dec 6 2026: "buzzing flies for a necromancer's lair").
--   flies      "Flies"        a small swarm of bottle flies darting round the paper; now and then one lands,
--                             crawls a few steps and rubs its front legs, then darts back up.
--   fliesrot   "Flies, rot"   the same, a few more, over a faint sickly-green haze rising off the paper
--                             (so the swarm shows in dark lairs), and maggots writhing on the page.
-- Walk up close and the swarm scatters, then drifts back.
-- Test: /ephemera glow flies | fliesrot ;  /ephemera flies scatter
local HE = HousersEphemera
local ADD, MIX = TEX_BLEND_MODE_ADD, TEX_BLEND_MODE_ALPHA

HE.GLOWS.flies    = { pulse = 0.4, depth = 0.1, layers = { {0.55, 0.60, 0.40, 0.015, ADD}, {0.50, 0.55, 0.35, 0.010, ADD}, {0.60, 0.60, 0.45, 0.008, ADD} } }   -- always 3 layers (main glow code reads 3)
HE.GLOWS.fliesrot = { pulse = 0.5, depth = 0.2, layers = { {0.45, 0.75, 0.25, 0.05, ADD}, {0.60, 0.85, 0.30, 0.03, ADD}, {0.35, 0.60, 0.20, 0.02, ADD} } }
local KIND = { flies = false, fliesrot = true }   -- value = rot haze on
for _, k in ipairs({ "flies", "fliesrot" }) do
    local have = false
    for _, o in ipairs(HE.GLOW_ORDER) do if o == k then have = true end end
    if not have then table.insert(HE.GLOW_ORDER, k) end
end
if HE.GLOW_CHOICES then
    local have = false
    for _, c in ipairs(HE.GLOW_CHOICES) do if c.key == "flies" then have = true end end
    if not have then
        table.insert(HE.GLOW_CHOICES, { key = "flies", label = "Flies" })
        table.insert(HE.GLOW_CHOICES, { key = "fliesrot", label = "Flies, rot" })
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

local MAXFLIES = 9
local MAGGOTS, MSEGS = 6, 5
local FRAMES = { "fly_a.dds", "fly_b.dds", "fly_sit.dds", "fly_rub.dds" }
local function slotFor(i)
    local s = slots[i]
    if s then return s end
    s = { flies = {}, wisps = {} }
    s.haze = make3D("glow.dds", ADD, 1)
    for k = 1, 4 do s.wisps[k] = make3D("glow.dds", MIX, 1); s.wisps[k].ph = k / 4; s.wisps[k].x = (k - 2.5) * 6 end
    s.maggots = {}
    for m = 1, MAGGOTS do
        s.maggots[m] = {}
        for k = 1, MSEGS do s.maggots[m][k] = make3D("worm_seg.dds", MIX, 3) end
    end
    for k = 1, MAXFLIES do
        local f = { pics = {} }
        for j, tex in ipairs(FRAMES) do f.pics[j] = make3D(tex, MIX, 4) end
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

local state = {}
local forceScatter = false

local function inGameView()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

local function rnd(a, b) return a + math.random() * (b - a) end

-- a new point to dash to: inside the swarm's box (wider while scattered)
-- maggots: a body that follows its head's trail (as in Crawlers.lua)
local function trailPush(T, step)
    local h = T.hist[1]
    if not h then T.hist[1] = { T.x, T.z }; return end
    local dx, dz = T.x - h[1], T.z - h[2]
    if dx * dx + dz * dz >= step * step then
        table.insert(T.hist, 1, { T.x, T.z })
        if #T.hist > 30 then table.remove(T.hist) end
    end
end
local function trailAt(T, dist)
    local ax, az, left = T.x, T.z, dist
    for _, p in ipairs(T.hist) do
        local dx, dz = p[1] - ax, p[2] - az
        local L = math.sqrt(dx * dx + dz * dz)
        if L >= left and L > 0 then local u = left / L; return ax + dx * u, az + dz * u end
        left = left - L; ax, az = p[1], p[2]
    end
    return ax, az
end

local function newTarget(F, wide)
    local m = wide and 2.2 or 1
    F.tx, F.ty, F.tz = rnd(-28, 28) * m, rnd(9, 38) * (wide and 1.4 or 1), rnd(-14, 14) * m
end

local function draw()
    if not world then return end
    for _, t in ipairs(all) do t:SetHidden(true) end
    if not HE.sv or HE.sv.sparkles == false or HE._glowTest or not HE.papers or #HE.papers == 0 or not inGameView() then return end
    local now = GetFrameTimeSeconds()
    local facing = GetPlayerCameraHeading() + math.pi
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    local gs, brightAll = HE.sv.glowSize or 1, HE.sv.glowBright or 1
    local scatterNow = forceScatter; forceScatter = false
    for i, e in ipairs(HE.papers) do
        local paper = HE.GetPaper(e.n)
        local key = (HE.sv.glowPreview and HE.GLOWS[HE.sv.glowPreview]) and HE.sv.glowPreview or (paper and paper.glow)
        local rot = KIND[key or ""]
        if paper and rot ~= nil then
            local S = slotFor(i)
            local idk = Id64ToString(e.id)
            local st = state[idk]
            local dt = 0
            if st then dt = math.max(0, math.min(0.1, now - st.last)) end
            if not st then
                st = { flies = {}, nextLand = now + rnd(2, 5), scatterUntil = 0, wasNear = false }
                for k = 1, MAXFLIES do
                    local F = { x = rnd(-25, 25), y = rnd(10, 35), z = rnd(-10, 10), vx = 0, vy = 0, vz = 0,
                                mode = "fly", retarget = 0, roll = 0, ph = math.random() * 10 }
                    newTarget(F)
                    st.flies[k] = F
                end
                state[idk] = st
            end
            st.last = now
            local dx, dz = px - e.x, pz - e.z
            local len = math.max(1, math.sqrt(dx * dx + dz * dz))
            local fx, fz, rx, rz = dx / len, dz / len, dz / len, -dx / len
            local bright = (1 - math.max(0, math.min(1, (len - 500) / 700))) * brightAll
            local pull = math.min(8, len * 0.5) + 3
            local ox, oy, oz = e.x + fx * pull, e.y, e.z + fz * pull
            local function put(t, side, up, w, h, roll, fwd)
                fwd = fwd or 0
                t:Set3DLocalDimensions(w / 100, h / 100)
                t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(ox + rx * side + fx * fwd, oy + up, oz + rz * side + fz * fwd))
                t:Set3DRenderSpaceOrientation(0, facing, roll or 0)
                t:SetHidden(false)
            end

            -- a visitor walking up startles them (once per approach), or /ephemera flies scatter
            local near = len < 250
            if (near and not st.wasNear) or scatterNow then
                st.scatterUntil = now + 2.2
                for _, F in ipairs(st.flies) do
                    if F.mode ~= "fly" then F.mode = "fly" end
                    newTarget(F, true); F.retarget = now + rnd(0.2, 0.5)
                    F.vy = F.vy + rnd(40, 80)                                  -- everyone jumps up at once
                end
            end
            st.wasNear = near
            local scattered = now < st.scatterUntil

            -- the rot: a faint sickly light on the paper and slow green wisps rising off it
            if rot then
                local beat = 0.5 + 0.5 * math.sin(now * 0.7 + i)
                S.haze:SetColor(0.45, 0.70, 0.20, 1)
                S.haze:SetAlpha(math.min(1, (0.20 + 0.08 * beat) * bright))
                put(S.haze, 0, 14 * gs, 60 * gs, 36 * gs, 0, -3)
                for k, w in ipairs(S.wisps) do
                    local u = (now / 5 + w.ph) % 1
                    w:SetColor(0.30, 0.42, 0.12, 1)
                    w:SetAlpha(math.min(1, math.sin(u * math.pi) * 0.22 * bright))
                    put(w, (w.x + 4 * math.sin(now * 0.6 + k * 2)) * gs, (4 + 34 * u) * gs, (10 + 14 * u) * gs, (8 + 10 * u) * gs,
                        0.3 * math.sin(now * 0.4 + k), -2)
                end
            end

            -- maggots writhing on the paper (Flies, rot only): pale grubs inching about in pulses
            if rot then
                local size = 1.3 * gs
                local ground = 0.4 * gs + 0.22 * size
                if not st.M then
                    st.M = {}
                    for m = 1, MAGGOTS do
                        local T = { x = rnd(-13, 13), z = rnd(-3, 3), hist = {}, ph = rnd(0, 6.28), tx = 0, tz = 0, retarget = 0 }
                        local a = rnd(0, 6.28)
                        for k = 8, 1, -1 do T.hist[#T.hist + 1] = { T.x - math.cos(a) * k * 0.25, T.z - math.sin(a) * k * 0.1 } end
                        local h = {}; for k = #T.hist, 1, -1 do h[#h + 1] = T.hist[k] end; T.hist = h
                        st.M[m] = T
                    end
                end
                for m, T in ipairs(st.M) do
                    if now >= T.retarget then T.tx, T.tz = rnd(-14, 14), rnd(-3, 3); T.retarget = now + rnd(3, 8) end
                    local pulse = math.max(0, math.sin(now * 3.4 + T.ph)) ^ 2
                    local ddx, ddz = T.tx - T.x, T.tz - T.z
                    local L = math.sqrt(ddx * ddx + ddz * ddz)
                    if L > 0.4 then
                        local step = (scattered and 2.4 or 1.0) * pulse * dt * 1.8
                        T.x, T.z = T.x + ddx / L * step, T.z + ddz / L * step
                    else T.retarget = 0 end
                    trailPush(T, 0.2)
                    for k = 1, MSEGS do
                        local squeeze = 1 + 0.3 * math.sin(now * 3.4 + T.ph - k * 0.7)
                        local x, z = trailAt(T, (k - 1) * 0.36 * size / gs * squeeze)
                        local wig = 0.2 * math.sin(now * 5 + T.ph - k)
                        local taper = (k == 1) and 0.75 or ((k == MSEGS) and 0.8 or 1)
                        local t = S.maggots[m][k]
                        t:SetColor(0.96, 0.93, 0.82, 1)
                        t:SetAlpha(math.min(1, bright))
                        put(t, x * gs, ground + wig * gs, size * taper, size * taper * 0.8, 0, z * gs + 1 - k * 0.01)
                    end
                end
            end

            -- one comes down onto the paper every few seconds (never while they're scattered)
            local count = rot and 9 or 7
            if now >= st.nextLand and not scattered then
                local k = math.random(1, count)
                local F = st.flies[k]
                if F.mode == "fly" then F.mode = "land"; F.tx, F.ty, F.tz = rnd(-12, 12), 0, rnd(-2, 2) end
                st.nextLand = now + rnd(3, 7)
            end

            for k = 1, MAXFLIES do
                local F, P = st.flies[k], S.flies[k]
                if k <= count then
                    local size = 3.2 * gs
                    local sitUp = (1 + size * 0.42) / gs                         -- feet on the paper, not floating
                    local frame
                    if F.mode == "sit" then
                        -- crawl in little bursts, stop, sometimes rub the front legs together
                        if now >= F.nextStep then
                            F.stepFrom, F.stepAt = { F.x, F.z }, now
                            local a = rnd(0, 2 * math.pi)
                            F.sx, F.sz = math.max(-14, math.min(14, F.x + 2.2 * math.cos(a))), F.z
                            F.roll = (F.sx > F.x and -1 or 1) * rnd(0.6, 1.4)
                            F.nextStep = now + rnd(0.5, 1.4)
                            F.rubUntil = (math.random() < 0.35) and (now + 0.35 + rnd(0.6, 1.2)) or 0
                        end
                        if F.stepAt then
                            local u = math.min(1, (now - F.stepAt) / 0.3)
                            F.x = F.stepFrom[1] + (F.sx - F.stepFrom[1]) * u
                            if u >= 1 then F.stepAt = nil end
                        end
                        F.y = sitUp
                        local rubbing = F.rubUntil and now < F.rubUntil and now > F.rubUntil - 1.2 and not F.stepAt
                        frame = (rubbing and (math.floor(now * 9) % 2 == 0)) and 4 or 3
                        if now >= F.leaveAt then
                            F.mode = "fly"; F.retarget = 0; F.vy = 50                -- and off it goes
                        end
                    else
                        -- flight: steer hard toward the target, cap the speed, so it darts in straight
                        -- lines and turns sharply, with a nervous jitter; new target every fraction of a second
                        if F.mode == "fly" and now >= F.retarget then
                            newTarget(F, scattered)
                            F.retarget = now + rnd(0.25, 0.8)
                            if math.random() < 0.15 then F.retarget = now + rnd(0.6, 1.0); F.hover = now + 0.5 end  -- a moment's hover
                        end
                        local tx, ty = F.tx, (F.mode == "land") and sitUp or F.ty
                        local ax, ay, az = tx - F.x, ty - F.y, F.tz - F.z
                        local acc = (F.mode == "land") and 9 or 22
                        F.vx = F.vx + ax * acc * dt + rnd(-1, 1) * 260 * dt
                        F.vy = F.vy + ay * acc * dt + rnd(-1, 1) * 200 * dt
                        F.vz = F.vz + az * acc * dt
                        local maxV = (F.mode == "land") and 25 or (scattered and 120 or 70)
                        if F.hover and now < F.hover then maxV = 8 end
                        local v = math.sqrt(F.vx * F.vx + F.vy * F.vy + F.vz * F.vz)
                        if v > maxV then local c = maxV / v; F.vx, F.vy, F.vz = F.vx * c, F.vy * c, F.vz * c end
                        local damp = 1 - math.min(1, dt * 2.5)
                        F.vx, F.vy, F.vz = F.vx * damp, F.vy * damp, F.vz * damp
                        F.x, F.y, F.z = F.x + F.vx * dt, F.y + F.vy * dt, F.z + F.vz * dt
                        if F.y < sitUp then F.y = sitUp; F.vy = math.abs(F.vy) end      -- never through the paper
                        if F.vx * F.vx + F.vy * F.vy > 4 then                         -- face where it's going
                            local want = -math.atan2(F.vx, F.vy)
                            local dd = (want - F.roll + math.pi) % (2 * math.pi) - math.pi
                            F.roll = F.roll + dd * math.min(1, dt * 18)
                        end
                        if F.mode == "land" and math.abs(F.x - tx) + math.abs(F.y - ty) < 1.2 then
                            F.mode = "sit"; F.vx, F.vy, F.vz = 0, 0, 0
                            F.leaveAt = now + rnd(3, 6); F.nextStep = now + rnd(0.3, 0.8)
                            F.roll = rnd(-0.6, 0.6)
                        end
                        frame = (math.floor((now + F.ph) * 30) % 2 == 0) and 1 or 2          -- wings a blur
                    end
                    local pic = P.pics[frame]
                    pic:SetColor(1, 1, 1, 1)
                    pic:SetAlpha(math.min(1, bright))
                    put(pic, F.x * gs, F.y * gs, size, size, F.roll, F.z * gs + 2)
                end
            end
        end
    end
end

---------------------------------------------------------------- commands
local mainSlash = SLASH_COMMANDS["/ephemera"]
SLASH_COMMANDS["/ephemera"] = function(arg)
    local cmd, rest = zo_strtrim(arg or ""):match("^(%S*)%s*(.-)$")
    if zo_strlower(cmd or "") == "flies" then
        forceScatter = true
        say("Shoo!")
        return
    end
    return mainSlash(arg)
end

EVENT_MANAGER:RegisterForEvent("HousersEphemeraFlies", EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= "HousersEphemera" then return end
    EVENT_MANAGER:UnregisterForEvent("HousersEphemeraFlies", EVENT_ADD_ON_LOADED)
    world = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraFliesWorld")
    world:SetHidden(false); world:SetDimensions(1, 1); world:SetMouseEnabled(false); world:SetClampedToScreen(false)
    world:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, -10, -10)
    world:Create3DRenderSpace(); world:SetDrawLayer(DL_BACKGROUND); world:SetDrawTier(DT_LOW)
    EVENT_MANAGER:RegisterForEvent("HousersEphemeraFlies", EVENT_PLAYER_ACTIVATED, function() refresh(); state = {} end)
    EVENT_MANAGER:RegisterForUpdate("HousersEphemeraFliesDraw", 0, draw)
end)
