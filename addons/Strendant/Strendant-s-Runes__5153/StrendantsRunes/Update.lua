-- Strendant's Runes - the frame: places, turns and colours every rune on every ring

local R = StrendantsRunes
local I = R.I
local Clamp, Approach, st, RT, EachRune = I.Clamp, I.Approach, I.st, I.RT, I.EachRune
local TWO_PI = I.TWO_PI
local IN_SPEED, OUT_SPEED, FAST_OUT = I.IN_SPEED, I.OUT_SPEED, I.FAST_OUT
local SPARKS_PER_RUNE = I.SPARKS_PER_RUNE
local GUIDE_FRAC = 0.47                     -- ring radius inside guide.dds as a fraction of the texture width
local FIRST_PERSON = 1.0                    -- camera closer than this (m) to the chest = first person, hide all
local GLOW_ALPHA = 0.35
local RUNE_SCALE = 2.0                      -- runes are drawn this many times the "Rune size" setting
local SPIN_ACCEL = 240                      -- deg/s per second, spin speeds up and slows down smoothly
local SPARK_ON_USE = { ultimate = true, potion = true, quickslot = true, proc = true, dot = true, cooldown = true, food = true }   -- these burst into sparks when they go out

local V, view, F, Rv, U = I.V, I.view, I.F, I.Rv, I.U
local ctl, guides, WHITE = I.ctl, I.guides, I.WHITE
local Vis, Dim, Col, New3D, Tex, Org = I.Vis, I.Dim, I.Col, I.New3D, I.Tex, I.Org
local Face, FaceAxes, FaceRune, cloakFace = I.Face, I.FaceAxes, I.FaceRune, I.cloakFace
local SlotCtl, Part, PARTS, SlotDepth, EffectiveSlots = I.SlotCtl, I.Part, I.PARTS, I.SlotDepth, I.EffectiveSlots
local DepthLevels = I.DepthLevels
local Guide, Spark, BurstAll, UpdateSparks, PlayerPos = I.Guide, I.Spark, I.BurstAll, I.UpdateSparks, I.PlayerPos
local Focal, SmallOnScreen, PERF = I.Focal, I.SmallOnScreen, I.PERF
local HeadingDir, Calibrate = I.HeadingDir, I.Calibrate
local compassCtl, compassTargets, mv = I.compassCtl, I.compassTargets, I.mv
local blockHit = I.blockHit
local JOG_SPEED, MOVE_SMOOTH, MoveOffset, TrackMovement, UpdateCompass = I.JOG_SPEED, I.MOVE_SMOOTH, I.MoveOffset, I.TrackMovement, I.UpdateCompass

local lastMs = nil
local gAlpha, hideAlpha, wasHidden = 0, 1, false
local ringRT = setmetatable({}, { __mode = "k" })   -- spin state per ring
local cloakFill = {}

-- one sprite: size, place, colour, show (turning is up to the caller)
local function Sprite(t, w, h, x, y, z, r, g, b, a)
    Dim(t, w, h)
    Org(t, x, y, z)
    Col(t, r, g, b, a)
    Vis(t, true)
end
local detailAcc = 0
local idle = false

local function HideAll()
    for _, row in pairs(ctl) do
        for _, c in pairs(row) do
            for _, k in ipairs(PARTS) do if c[k] then Vis(c[k], false) end end
            Vis(c.mark, false)
        end
    end
    for _, g in pairs(guides) do Vis(g, false) end
    for _, c in pairs(compassCtl) do Vis(c.glow, false); Vis(c.core, false); c.alpha = 0 end
    EachRune(function(rune) RT(rune).vis = 0 end)
    mv.x = nil                  -- movement tracking starts fresh when we wake up
end

local function CompassBusy(P)
    for _, c in pairs(compassCtl) do if c.alpha > 0.01 then return true end end
    if not P.compass or P.off then return false end
    return #compassTargets > 0
end


local function Update()
    local P = R.P
    if not P or not R.win then return end
    local frameId = V.frame + 1
    V.frame = frameId
    local now = GetGameTimeMilliseconds()
    local dt = lastMs and Clamp((now - lastMs) / 1000, 0, 0.1) or 0
    lastMs = now
    local setup = R.setupOpen

    V.perf = PERF[P.perf or "balanced"] or PERF.balanced
    detailAcc = detailAcc + dt
    V.detail = setup or V.perf.interval <= 0 or detailAcc >= V.perf.interval
    if V.detail then detailAcc = 0 end

    local show = setup or (not P.off and (P.show == "always" or (P.show == "combat" and st.combat)))
    gAlpha = Approach(gAlpha, show and 1 or 0, dt, IN_SPEED, OUT_SPEED)

    local hidden = (not setup) and (st.hidden or (P.hideDodge ~= false and now < st.dodgeUntil))
    if hidden and not wasHidden and P.hideFx == "sparks" and gAlpha > 0.05 then
        BurstAll()
        hideAlpha = 0
    end
    wasHidden = hidden
    hideAlpha = Approach(hideAlpha, hidden and 0 or 1, dt, IN_SPEED, FAST_OUT)

    if not setup and gAlpha * hideAlpha <= 0.001 and V.live == 0 and not CompassBusy(P) then
        if not idle then HideAll(); idle = true end
        view.idle = true
        -- nothing to draw until something changes: stop the frame update and the poll
        -- (woken by combat, a settings change, the setup, zoning: I.Wake)
        if not show and not (P.compass and not P.off) and not I.PollBusy() then I.Sleep() end
        return
    end
    idle = false
    view.idle = false

    -- camera
    Set3DRenderSpaceToCurrentCamera(V.cam:GetName())
    local cx, cy, cz = V.cam:Get3DRenderSpaceOrigin()
    local camX, camY, camZ = cx, cy, cz
    local f1, f2, f3 = V.cam:Get3DRenderSpaceForward()
    local r1, r2, r3 = V.cam:Get3DRenderSpaceRight()
    local u1, u2, u3 = V.cam:Get3DRenderSpaceUp()
    if f1 ~= F[1] or f2 ~= F[2] or f3 ~= F[3] or r1 ~= Rv[1] or r2 ~= Rv[2] or r3 ~= Rv[3]
        or u1 ~= U[1] or u2 ~= U[2] or u3 ~= U[3] then
        F[1], F[2], F[3], Rv[1], Rv[2], Rv[3], U[1], U[2], U[3] = f1, f2, f3, r1, r2, r3, u1, u2, u3
        V.camGen = V.camGen + 1         -- sprites facing the camera turn again (Face)
    end

    local px, py, pz = PlayerPos(dt)
    -- 3.20: block runes react at once, so blocking is read every frame (only when there are any)
    if I.Cache().block then
        st.blocking = IsBlockActive() or st.shieldWall
    end
    TrackMovement(dt, px, pz)

    -- horizontal direction away from the camera
    local hx, hz = F[1], F[3]
    local hl = math.sqrt(hx * hx + hz * hz)
    if hl < 0.2 then hx, hz = U[1], U[3]; hl = math.sqrt(hx * hx + hz * hz) end
    if hl < 1e-4 then hx, hz, hl = 0, 1, 1 end
    hx, hz = hx / hl, hz / hl
    local hand = (hz * Rv[1] - hx * Rv[3]) < 0 and -1 or 1     -- which side is "right" in render space

    local camH = GetPlayerCameraHeading()
    Calibrate(camH, hx, hz)
    local _, _, charH = GetMapPlayerPosition("player")
    local chx, chz = HeadingDir(charH or camH, V.map)
    -- movement split into forward / sideways speed relative to the character (m/s)
    local chrx, chrz = chz * hand, -chx * hand
    local mvF = (mv.vx or 0) * chx + (mv.vz or 0) * chz
    local mvL = (mv.vx or 0) * chrx + (mv.vz or 0) * chrz
    view.mvF, view.mvL = mvF, mvL

    local dx, dy, dz = cx - px, cy - (py + 1.2), cz - pz
    local camDist = math.sqrt(dx * dx + dy * dy + dz * dz)
    local fp = camDist < FIRST_PERSON
    local master = fp and 0 or gAlpha * hideAlpha
    view.camDist, view.camH, view.charH, view.map, view.hand = camDist, camH, charH, V.map, hand
    view.camY, view.jump = cy, st.jumpOffset

    local pulse = 0.3 + 0.7 * math.abs(math.sin(now / 1000 * math.pi * 2.5))
    local focal, boldPx = Focal(now), P.boldBelow or 60

    for ri, ring in ipairs(P.rings) do
        local yC = py + ring.height

        -- ring frame: front f1, right r2, normal u2 (after tilting)
        local fx, fz = chx, chz
        if ring.follow == "camera" then fx, fz = hx, hz end
        local rx, rz = fz * hand, -fx * hand
        local ta, tb = math.rad(ring.tiltF or 0), math.rad(ring.tiltS or 0)
        local ca, sa = math.cos(ta), math.sin(ta)
        local f1x, f1y, f1z = fx * ca, -sa, fz * ca                 -- forward/back tilt around the right axis
        local u1x, u1y, u1z = fx * sa, ca, fz * sa
        local cb, sb = math.cos(tb), math.sin(tb)
        local r2x, r2y, r2z = rx * cb - u1x * sb, -u1y * sb, rz * cb - u1z * sb   -- sideways tilt around the front axis
        local u2x, u2y, u2z = u1x * cb + rx * sb, u1y * cb, u1z * cb + rz * sb
        local tilted = ta ~= 0 or tb ~= 0
        -- the direction the gap faces: away from the camera, or the ground for a vertical ring
        local ax, ay, az = hx, 0, hz
        local vertical = ring.plane == "vertical"
        if vertical then
            -- stands like a wheel facing (fx, fz); slot 1 at the top, the gap toward the ground
            f1x, f1y, f1z = 0, 1, 0
            r2x, r2y, r2z = rx, 0, rz
            u2x, u2y, u2z = fx, 0, fz
            ax, ay, az = 0, -1, 0
            tilted = true
        end

        -- spin
        local srt = ringRT[ring]
        if not srt then srt = { rot = 0, speed = 0 }; ringRT[ring] = srt end
        local target = 0
        if setup or ring.spinWhen ~= "combat" or st.combat then
            target = (ring.spin or 0) * ((not setup and st.alertLit) and (ring.spinBoost or 1) or 1)
        end
        srt.speed = Approach(srt.speed, target, dt, SPIN_ACCEL, SPIN_ACCEL)
        srt.rot = (srt.rot + math.rad(srt.speed) * dt) % TWO_PI
        -- 3.20: once the spin has stopped, the runes glide back home (slot 1 in front), the
        -- short way round, easing in (ring.spinHome, on unless switched off)
        if target == 0 and srt.speed == 0 and srt.rot ~= 0 and ring.spinHome ~= false then
            local r = srt.rot
            if r > math.pi then r = r - TWO_PI end
            local step = math.max(math.rad(20), math.abs(r) * 3) * dt
            if math.abs(r) <= step then r = 0 elseif r > 0 then r = r - step else r = r + step end
            srt.rot = r % TWO_PI
        end

        -- ring centre offsets: fixed (in the ring's own frame) + from movement (character frame)
        do
            local kf = 1 - math.exp(-dt / MOVE_SMOOTH)
            local wantF = MoveOffset(mvF, ring.runOff or 0, ring.sprintOff or 0, ring.backOff or 0)
            local wantL = (ring.strafeOff or 0) * Clamp(mvL / JOG_SPEED, -1, 1)
            if setup then wantF, wantL = 0, 0 end
            srt.mf = (srt.mf or 0) + (wantF - (srt.mf or 0)) * kf
            srt.ml = (srt.ml or 0) + (wantL - (srt.ml or 0)) * kf
        end
        local offX, offY = ring.offX or 0, ring.offY or 0
        local px = px + rx * offX + fx * offY + chx * srt.mf + chrx * srt.ml
        local pz = pz + rz * offX + fz * offY + chz * srt.mf + chrz * srt.ml

        local guide = Guide(ri)
        local onCloak = ring.follow == "cloak"
        cloakFace.on = false
        if setup and ring.enabled and not fp and not onCloak then
            local w = (ring.diameter / 2) / GUIDE_FRAC
            Dim(guide, w, w)
            Org(guide, px, yC, pz)
            if tilted then
                local sg = vertical and 1 or -1
                guide:Set3DRenderSpaceForward(sg * u2x, sg * u2y, sg * u2z)
                guide:Set3DRenderSpaceRight(r2x, r2y, r2z)
                guide:Set3DRenderSpaceUp(f1x, f1y, f1z)
            else
                guide:Set3DRenderSpaceOrientation(math.pi / 2, 0, 0)
            end
            Vis(guide, true)
        else
            Vis(guide, false)
        end

        -- opacity per active bar
        local barTarget = 1
        if ring.barMode == "bars" then
            local back = GetActiveHotbarCategory() == HOTBAR_CATEGORY_BACKUP
            barTarget = Clamp(((back and ring.backAlpha or ring.frontAlpha) or 100) / 100, 0, 1)
        end
        srt.barA = Approach(srt.barA or barTarget, barTarget, dt, 1 / 0.25, 1 / 0.25)
        local ringMaster = master * srt.barA

        if ring.enabled and ringMaster > 0.001 then
            local rad = ring.diameter / 2
            local halfGap = math.rad(Clamp(ring.gap or 0, 0, 170) / 2)
            local slots, ghosts = EffectiveSlots(ring)
            -- on the cloak: the filled slots in order, placed in a pattern by Strendant's Celestial Cloaks
            local CL = onCloak and StrendantsCloaks and StrendantsCloaks.RunePose
            local nFilled, fillIdx = 0, cloakFill
            if onCloak then
                for si = 1, ring.count do
                    fillIdx[si] = nil
                    if slots[si] and nFilled < 8 then nFilled = nFilled + 1; fillIdx[si] = nFilled end
                end
            end
            for si = 1, ring.count do
                local ang = (si - 1) / ring.count * TWO_PI + srt.rot
                local c1, s1 = math.cos(ang), math.sin(ang)
                local ox, oy, oz = f1x * c1 + r2x * s1, f1y * c1 + r2y * s1, f1z * c1 + r2z * s1
                local x, y, z = px + ox * rad, yC + oy * rad, pz + oz * rad
                local hl2 = math.sqrt(ox * ox + oz * oz)
                local phi = math.pi / 2
                if vertical then
                    phi = math.acos(Clamp(ox * ax + oy * ay + oz * az, -1, 1))     -- angle from the ground direction
                elseif hl2 > 1e-3 then
                    phi = math.acos(Clamp((ox * hx + oz * hz) / hl2, -1, 1))
                end
                local fade
                if halfGap <= 0 then fade = 1                -- gap 0: no fading at all
                elseif phi <= halfGap then fade = 0
                elseif phi >= math.pi / 2 then fade = 1
                else fade = (phi - halfGap) / (math.pi / 2 - halfGap) end

                local rune = slots[si]
                cloakFace.on = false
                if onCloak then
                    local pose = CL and fillIdx[si] and CL(fillIdx[si], nFilled)
                    if pose then
                        x, y, z = pose.x, pose.y, pose.z
                        fade = pose.a
                        cloakFace.on = true
                        cloakFace.fx, cloakFace.fy, cloakFace.fz = pose.fx, pose.fy, pose.fz
                        cloakFace.ux, cloakFace.uy, cloakFace.uz = pose.ux, pose.uy, pose.uz
                    else
                        fade = 0
                    end
                end
                local c = SlotCtl(ri, si)
                SlotDepth(c, ring.depth == true)
                if rune then
                    local t = RT(rune)
                    local k = rune.type
                    -- once per rune per frame (a mirrored rune is drawn twice)
                    if t.seen ~= frameId then
                        t.seen = frameId
                        if k == "block" then
                            -- shown while you block; a new blocked hit shakes it and throws sparks
                            -- (at most one burst every R.BLOCK_SPARK_MS)
                            t.lit = setup or st.blocking
                            t.sparkNow = false
                            if t.hitSeq ~= blockHit.seq then
                                local fresh = t.hitSeq ~= nil
                                t.hitSeq = blockHit.seq
                                if fresh and not setup and st.blocking then
                                    t.shakeAt, t.shakeK = now, blockHit.k
                                    if now - (t.sparkAt or -1e9) >= R.BLOCK_SPARK_MS then
                                        t.sparkAt = now
                                        t.sparkNow = true
                                    end
                                end
                            end
                        end
                        t.burst = not setup and t.prevLit and not t.lit and SPARK_ON_USE[k] and (t.vis or 0) > 0.02
                        if t.burst then t.alpha = 0 end
                        t.prevLit = t.lit
                        local A = Clamp((rune.aActive or 100) / 100, 0, 1)
                        local I = Clamp((rune.aInactive or 10) / 100, 0, 1)
                        local target
                        if k == "effect" then
                            -- effect rings: opacity by time left, blinking near the end
                            t.lit, t.blink = true, rune.eBlink or false
                            target = setup and A or (rune.eAlpha or 1)
                        elseif setup or t.lit then target = A
                        elseif k == "block" then target = 0
                        elseif R.LOADING[k] and t.prog then target = I * t.prog
                        else target = I end
                        if k == "block" then
                            local fi, fo = rune.fadeIn or 0.15, rune.fadeOut or 0.3
                            t.alpha = Approach(t.alpha, target, dt, fi > 0.01 and 1 / fi or 100, fo > 0.01 and 1 / fo or 100)
                        else
                            t.alpha = Approach(t.alpha, target, dt, IN_SPEED, OUT_SPEED)
                        end
                        t.vis = 0
                    end
                    local a = t.alpha * fade * ringMaster * ((not setup and t.lit and t.blink) and pulse or 1)
                    if ghosts[si] and setup then a = a * 0.5 end
                    if t.burst and fade > 0.05 then
                        for _ = 1, SPARKS_PER_RUNE do Spark(x, y, z, rune.color) end
                    end
                    local sizeMul = 1
                    if k == "block" then
                        -- the shake: a short jolt along the ring and up, and a small swell
                        if t.shakeAt then
                            local s = (now - t.shakeAt) / 1000
                            if s < 0.3 then
                                local f = (1 - s / 0.3) * (t.shakeK or 0.6) * (rune.shake or 100) / 100
                                local amp = ring.size * RUNE_SCALE * 0.12 * f
                                local sw = math.sin(s * 70)
                                x, y, z = x + r2x * amp * sw, y + amp * 0.6 * math.sin(s * 53 + 1.1), z + r2z * amp * sw
                                sizeMul = 1 + 0.10 * f
                            elseif s > 1 then
                                t.shakeAt = nil
                            end
                        end
                        if t.sparkNow and fade > 0.05 and t.alpha > 0.05 then
                            local sc, sk = t.lookCol or rune.color, (rune.sparkSize or 100) / 100
                            for _ = 1, (rune.sparks or 8) do Spark(x, y, z, sc, sk) end
                        end
                    end
                    t.wx, t.wy, t.wz = x, y, z
                    -- 3.20: with the depth buffer, a sprite's see-through corners hide what is drawn
                    -- after it. Runes nearer the camera get higher draw levels, so the far ones are
                    -- drawn first (10 cm steps up to 30 m)
                    if ring.depth then
                        local dx, dy, dz = x - camX, y - camY, z - camZ
                        local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                        DepthLevels(c, 10 + 4 * Clamp(math.floor((30 - dist) * 10), 0, 299))
                    else
                        DepthLevels(c, 0)
                    end
                    if a > t.vis then t.vis = a end
                    if a > 0.004 then
                        local col = rune.color
                        local size = ring.size * RUNE_SCALE * sizeMul
                        local d = R.TYPE_DEFAULT[k]
                        local symbol, aBg = rune.symbol, rune.aBg
                        if k == "block" then
                            -- the look of the stamina / magicka rune blocking costs
                            d = R.TYPE_DEFAULT[st.blockRes] or d
                            col = t.lookCol or col
                            symbol, aBg = t.lookSym, t.lookBg
                        end
                        local bs = SmallOnScreen(c, size, x, y, z, cx, cy, cz, focal, boldPx)
                        if k == "effect" then
                            -- an effect: the symbol alone (no background, no glow)
                            if rune.symbol then
                                local sym = Part(c, "sym", "sym_" .. rune.symbol, 3)
                                Tex(sym, "sym_" .. rune.symbol .. bs)
                                local ss = size * R.SYMBOL_SCALE
                                Dim(sym, ss, ss)
                                Org(sym, x, y, z)
                                FaceRune(sym, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                Col(sym, col[1], col[2], col[3], a)
                                Vis(sym, true)
                                c.symFrame = frameId
                            end
                            -- a minor one: a small circle close around it, a major one: a diamond outside
                            -- that (both when both are on you); the outline sprites have their line at 0.94
                            -- of their half-size
                            if rune.minor then
                                local o1 = Part(c, "ol1", "outline_ci", 1)
                                Tex(o1, "outline_ci" .. bs)
                                local os1 = size * R.MARK_MINOR
                                Dim(o1, os1, os1)
                                Org(o1, x, y, z)
                                FaceRune(o1, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                Col(o1, col[1], col[2], col[3], a * 0.85)
                                Vis(o1, true)
                                c.olFrame = frameId
                            end
                            if rune.major then
                                local o2 = Part(c, "ol2", "outline_di", 1)
                                Tex(o2, "outline_di" .. bs)
                                local os2 = size * R.MARK_MAJOR
                                Dim(o2, os2, os2)
                                Org(o2, x, y, z)
                                FaceRune(o2, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                Col(o2, col[1], col[2], col[3], a * 0.85)
                                Vis(o2, true)
                                c.ol2Frame = frameId
                            end
                        elseif R.FLASK[k] and rune.symbol and rune.symbol ~= "flask" then
                            -- potion / food with a chosen symbol: the symbol alone, no background
                            local sym = Part(c, "sym", "sym_" .. rune.symbol, 3)
                            Tex(sym, "sym_" .. rune.symbol .. bs)
                            local ss = size * R.SYMBOL_SCALE
                            Dim(sym, ss, ss)
                            Org(sym, x, y, z)
                            FaceRune(sym, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                            Col(sym, col[1], col[2], col[3], a)
                            Vis(sym, true)
                            c.symFrame = frameId
                        elseif R.FLASK[k] then
                            -- two crossed flask sprites: a cross seen from above, never a flat line
                            local f1, f2 = Part(c, "fl1", "flask", 2), Part(c, "fl2", "flask", 2)
                            local fs = size * 0.85
                            local nx, nz = 1, 0
                            if hl2 > 1e-3 then nx, nz = ox / hl2, oz / hl2 end
                            Sprite(f1, fs, fs, x, y, z, col[1], col[2], col[3], a)
                            Sprite(f2, fs, fs, x, y, z, col[1], col[2], col[3], a)
                            if cloakFace.on then
                                FaceRune(f1, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                Vis(f2, false)
                            else
                                FaceAxes(f1, nx, 0, nz, 0, 1, 0, hand)
                                FaceAxes(f2, -nz, 0, nx, 0, 1, 0, hand)
                            end
                            c.flFrame = frameId
                            -- cooldown: the flask fills up from the bottom (upright flasks only)
                            local fillP = (not setup) and (not t.lit) and t.prog
                            if fillP and fillP > 0.01 and not cloakFace.on then
                                local fa = (t.alpha > 0.005) and (Clamp((rune.aFill or 80) / 100, 0, 1) * fade * ringMaster) or 0
                                local fh = fs * fillP
                                local fy = y - (fs - fh) / 2
                                local f3, f4 = Part(c, "fl3", "flask", 3), Part(c, "fl4", "flask", 3)
                                if f3.cropP ~= fillP then f3:SetTextureCoords(0, 1, 1 - fillP, 1); f3.cropP = fillP end
                                if f4.cropP ~= fillP then f4:SetTextureCoords(0, 1, 1 - fillP, 1); f4.cropP = fillP end
                                Sprite(f3, fs, fh, x, fy, z, col[1], col[2], col[3], fa)
                                Sprite(f4, fs, fh, x, fy, z, col[1], col[2], col[3], fa)
                                FaceAxes(f3, nx, 0, nz, 0, 1, 0, hand)
                                FaceAxes(f4, -nz, 0, nx, 0, 1, 0, hand)
                                c.fillFrame = frameId
                            end
                            -- few left: a red outline (the flask's silhouette, a little bigger, behind it)
                            if t.low and not setup then
                                local os = fs * 1.16
                                local o1, o2 = Part(c, "fo1", "flask", 1), Part(c, "fo2", "flask", 1)
                                local oa = math.max(a, 0.35 * fade * ringMaster)
                                Sprite(o1, os, os, x, y, z, 1, 0.12, 0.08, oa)
                                Sprite(o2, os, os, x, y, z, 1, 0.12, 0.08, oa)
                                if cloakFace.on then
                                    FaceRune(o1, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                    Vis(o2, false)
                                else
                                    FaceAxes(o1, nx, 0, nz, 0, 1, 0, hand)
                                    FaceAxes(o2, -nz, 0, nx, 0, 1, 0, hand)
                                end
                                c.foFrame = frameId
                            end
                        else
                            local bg = Part(c, "bg", "bg_" .. d.bg, 2)
                            local bgA = Clamp((aBg or 50) / 100, 0, 1)
                            local loading = R.LOADING[k] and not setup and not t.lit and t.prog
                            local empty
                            -- 3.19: health / magicka / stamina fill clockwise with what you have (the
                            -- mount's stamina when riding): the whole background faint, the filled part
                            -- on it. The setup shows them full. (3.20: no fading-in next step any more,
                            -- one sprite less per rune; the fill moves in 1/24 steps.)
                            -- (3.20: the block rune fills with the resource blocking costs)
                            local rk = R.RESOURCE[k] and k or (k == "block" and st.blockRes) or nil
                            local resFill = rk and not setup and R.HasPie(d.bg)
                            if resFill then
                                local frac = (rk == "stamina" and st.mounted and st.power.mount) or st.power[rk] or 1
                                local steps = R.LOADING_STEPS
                                local f = Clamp(frac, 0, 1) * steps
                                local kk = math.floor(f)
                                empty = bg
                                Tex(empty, "bg_" .. d.bg .. bs)
                                bg = nil
                                if kk >= 1 then
                                    bg = Part(c, "bg2", "pie_" .. d.bg .. "_1", 2)
                                    Tex(bg, "pie_" .. d.bg .. "_" .. math.min(kk, steps) .. bs)
                                end
                            elseif loading then
                                local steps = R.LOADING_STEPS
                                local f = t.prog * steps
                                local kk = math.floor(f)
                                if kk >= 1 then Tex(bg, "pie_" .. d.bg .. "_" .. math.min(kk, steps) .. bs) end
                                if kk < 1 then bg = nil end
                            else
                                Tex(bg, "bg_" .. d.bg .. bs)
                            end
                            if empty then
                                Sprite(empty, size, size, x, y, z, col[1], col[2], col[3], a * bgA * R.RES_EMPTY)
                                FaceRune(empty, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                            end
                            if bg then
                                Sprite(bg, size, size, x, y, z, col[1], col[2], col[3], a * bgA)
                                FaceRune(bg, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                            end
                            if resFill then
                                c.bgFrame = frameId
                                if bg then c.bg2Frame = frameId end
                            else
                                if bg then c.bgFrame = frameId end
                            end
                            if k == "quickslot" then
                                -- the item's own icon (the game's texture, in its own colours)
                                local icon = t.icon
                                if (not icon or icon == "") and setup then icon = "/esoui/art/icons/consumable_potion_001_type_005.dds" end
                                if icon and icon ~= "" then
                                    local sym = Part(c, "sym", "sym_z1", 3)
                                    if sym.tex_ ~= icon then sym:SetTexture(icon); sym.tex_ = icon end
                                    local is = size * 0.5
                                    Dim(sym, is, is)
                                    Org(sym, x, y, z)
                                    FaceRune(sym, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                    Col(sym, 1, 1, 1, a)
                                    Vis(sym, true)
                                    c.symFrame = frameId
                                end
                                if t.low and not setup then
                                    local o1 = Part(c, "ol1", "outline_sq", 1)
                                    Tex(o1, "outline_sq" .. bs)
                                    local os1 = size * 1.08
                                    Dim(o1, os1, os1)
                                    Org(o1, x, y, z)
                                    FaceRune(o1, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                    Col(o1, 1, 0.12, 0.08, math.max(a, 0.35 * fade * ringMaster))
                                    Vis(o1, true)
                                    c.olFrame = frameId
                                end
                            elseif symbol then
                                local sym = Part(c, "sym", "sym_" .. symbol, 3)
                                Tex(sym, "sym_" .. symbol .. bs)
                                local ss = size * R.SYMBOL_SCALE
                                Dim(sym, ss, ss)
                                Org(sym, x, y, z)
                                FaceRune(sym, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                                Col(sym, col[1], col[2], col[3], a)
                                Vis(sym, true)
                                c.symFrame = frameId
                            end
                        end
                        if V.perf.glow and ring.glow and k ~= "effect" then
                        local gs = size * 1.6
                        Dim(c.glow, gs, gs)
                        Org(c.glow, x, y, z)
                        FaceRune(c.glow, ring, ox, oy, oz, hx, hz, hand, u2x, u2y, u2z)
                        Col(c.glow, col[1], col[2], col[3], a * GLOW_ALPHA * (t.lit and 1 or 0.4))
                        Vis(c.glow, true)
                        c.glowFrame = frameId
                        end
                    end
                end
                -- setup: white dots on empty slots, a bigger dot on the selected slot
                if setup and (not onCloak or cloakFace.on) then
                    local sel = (R.selRing == ri and R.selSlot == si)
                    if sel or not rune then
                        local s = sel and ring.size * 1.2 or ring.size * 0.3
                        Dim(c.mark, s, s)
                        Org(c.mark, x, y, z)
                        Face(c.mark)
                        Col(c.mark, 1, 1, 1, sel and 0.9 or math.max(0.25, fade) * 0.8)
                        Vis(c.mark, true)
                        c.mframe = frameId
                    end
                end
            end
        end
    end

    -- hide everything that was not drawn this frame
    for _, row in pairs(ctl) do
        for _, c in pairs(row) do
            if c.glowFrame ~= frameId then Vis(c.glow, false) end
            if c.bg and c.bgFrame ~= frameId then Vis(c.bg, false) end
            if c.bg2 and c.bg2Frame ~= frameId then Vis(c.bg2, false) end
            if c.bg3 and c.bg3Frame ~= frameId then Vis(c.bg3, false) end
            if c.sym and c.symFrame ~= frameId then Vis(c.sym, false) end
            if c.fl1 and c.flFrame ~= frameId then Vis(c.fl1, false); Vis(c.fl2, false) end
            if c.fl3 and c.fillFrame ~= frameId then Vis(c.fl3, false); Vis(c.fl4, false) end
            if c.fo1 and c.foFrame ~= frameId then Vis(c.fo1, false); Vis(c.fo2, false) end
            if c.ol1 and c.olFrame ~= frameId then Vis(c.ol1, false) end
            if c.ol2 and c.ol2Frame ~= frameId then Vis(c.ol2, false) end
            if c.mframe ~= frameId then Vis(c.mark, false) end
        end
    end
    for ri, g in pairs(guides) do
        if not P.rings[ri] then Vis(g, false) end
    end

    UpdateSparks(dt)
    UpdateCompass(dt, now, px, py, pz, fp)
end

local function CreateWorld()
    local wm = WINDOW_MANAGER
    local win = wm:CreateTopLevelWindow("StrendantsRunesWorld")
    win:SetMouseEnabled(false)
    win:SetMovable(false)
    win:SetAnchorFill(GuiRoot)
    win:SetDrawLayer(DL_BACKGROUND)
    win:SetDrawTier(DT_LOW)
    -- drawn after Strendant's Celestial Cloaks (level 0): with the depth buffer, a rune's square
    -- marks itself as near, corners too, and a cloak drawn after it would be cut out in boxes.
    -- Drawn last, the runes only test against the cloak (and hide behind it where they should).
    win:SetDrawLevel(1)
    R.win = win

    V.cam = wm:CreateControl("StrendantsRunesCamera", win, CT_CONTROL)
    V.cam:Create3DRenderSpace()
    V.cam:SetHidden(true)

    local frag = ZO_SimpleSceneFragment:New(win)
    R.worldFragment = frag
    HUD_SCENE:AddFragment(frag)
    HUD_UI_SCENE:AddFragment(frag)
    -- drawing and polling run only while the runes' fragment is shown (not in menus)
    frag:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWN then I.Wake()
        elseif newState == SCENE_FRAGMENT_HIDDEN then I.Sleep() end
    end)
end

-- The frame update and the 10x a second poll: registered while there is something to draw.
local em = EVENT_MANAGER
local awake = false
local function OnFrame() Update() end
function I.Wake()
    if awake or not (R.worldFragment and R.worldFragment:IsShowing()) then return end
    awake = true
    I.Poll()
    em:RegisterForUpdate(R.name .. "Poll", 100, I.Poll)
    em:RegisterForUpdate(R.name .. "Frame", 0, OnFrame)
end
function I.Sleep()
    if not awake then return end
    awake = false
    em:UnregisterForUpdate(R.name .. "Poll")
    em:UnregisterForUpdate(R.name .. "Frame")
end
function I.Awake() return awake end

I.Update, I.CreateWorld = Update, CreateWorld
-- the setup's "Reset position": the ring's runes back home at once (slot 1 in front)
function R.ResetRingSpin(ring)
    local srt = ringRT[ring]
    if srt then srt.rot, srt.speed = 0, 0 end
end
