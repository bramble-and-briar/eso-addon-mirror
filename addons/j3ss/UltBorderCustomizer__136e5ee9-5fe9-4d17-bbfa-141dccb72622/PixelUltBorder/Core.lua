-- Pixel Ult Border: detects when the ultimate is ready and draws the border
local P = PixelUltBorder
local ADDON = "PixelUltBorder"

local floor, abs, sin, cos, pi, exp = math.floor, math.abs, math.sin, math.cos, math.pi, math.exp
local max, min, random = math.max, math.min, math.random
local TAU = pi * 2
local atan2 = math.atan2
local frac, LUT = P.frac, P.LUT
local ULT = COMBAT_MECHANIC_FLAGS_ULTIMATE
local SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
local FULL_TANK = 500
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER

P.defaults = {
    enabled = true, combatOnly = false, fps = 30,
    look = P.MakePreset("Rainbow Pulse"),
    saved = {}, backLook = "Same as main", fullLook = "Turbo speed", surprise = false,
    hideGameGlow = true, removeGameBorder = true,
    buildOn = true, buildFill = "Clockwise", buildSame = true,
    buildShape = "Square", buildSize = 4, buildRings = 2, buildGap = 2,
    buildMode = "Match the ready border", buildEffect = "Shimmer", buildHype = true, buildTip = true, buildQuarter = false,
    buildOpacity = 90, buildEmpty = 25, buildGlow = 25, buildNumber = "Off", buildNumberBelow = false,
    buildC1 = { 1, 0.25, 0.2 }, buildC2 = { 1, 0.8, 0.15 }, buildC3 = { 0.25, 1, 0.4 },
    buildEmptyC = { 0.25, 0.25, 0.35 }, buildTipC = { 1, 1, 1 }, buildNumberC = { 1, 1, 1 },
    place = "On my ult button", x = 0, y = 25, iconSize = 64, freeIcon = true,
    sound = "None",
}

local sv
local root, freeTop, menuTop, icon, iconBack
local blocks, outlines, glows, sparks, bursts, letters, auras, digits = {}, {}, {}, {}, {}, {}, {}, {}
local LR, LG, LB = {}, {}, {}
local out = { x = {}, y = {}, nx = {}, ny = {}, p = {}, ring = {}, n = 0, half = 40, size = 4, n0 = 1, outer = 1 }
local S = { phase = 0, count = 2, tail = 0.4, n0 = 1, rnd = {}, xn = {}, yn = {}, side = {}, along = {}, angle = {}, ring = out.ring, rings = 1, head = 0, apple = 0.5, snakeLen = 0.1 }
for i = 1, P.MAX_BLOCKS do S.rnd[i] = random() end

local mode = "off"              -- off, ready, charge, menu, test
local look, builtLook, builtPlace
local dirty = true
local wasReady, wasCategory = false, nil
local surpriseLook
local colourPhase, pulsePhase, clock, acc, last = 0, 0, 0, 0, nil
local pct, turbo = 1, 1
local filling = false           -- true while the building border is on show
local shownPct, buildPhase, quarter, digitText = 0, 0, 0, nil
local order = {}
local buildLook, buildBase
local menuBuild, demoStart, testFill = false, 0, 0
local DEMO_FILL = 6
local menuUntil, testUntil, atRealSpot = 0, 0, false
local sparkCount, burstLive, letterCount, spawnDebt = 0, 0, 0, 0
local placed = true             -- false while blocks sit away from their home spot

local function now() return GetFrameTimeSeconds() end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------
local function newTexture(level, additive)
    local t = WM:CreateControl(nil, root, CT_TEXTURE)
    t:SetDrawLayer(DL_OVERLAY)
    t:SetDrawLevel(level)
    if additive then t:SetBlendMode(TEX_BLEND_MODE_ADD) end
    t:SetHidden(true)
    return t
end

local function pooled(pool, i, level, additive)
    local t = pool[i]
    if not t then
        t = newTexture(level, additive)
        pool[i] = t
    end
    return t
end

local function hideFrom(pool, i)
    for j = i, #pool do pool[j]:SetHidden(true) end
end

local function put(t, x, y)
    t:ClearAnchors()
    t:SetAnchor(CENTER, root, CENTER, x, y)
end

local function gameButton()
    return ZO_ActionBar_GetButton and ZO_ActionBar_GetButton(SLOT, GetActiveHotbarCategory()) or nil
end

local function gameSlot()
    local b = gameButton()
    return b and b.slot or _G["ActionButton" .. SLOT]
end

---------------------------------------------------------------------------
-- Building the border
---------------------------------------------------------------------------
-- how far above or below the middle text must sit to clear the border
local TALL = { ["Star"] = true, ["Crown"] = true, ["Diamond"] = true, ["Cat ears"] = true, ["Heart"] = true, ["Spiked square"] = true }
local function edgeGap(px, below)
    if below then return out.half * (P.shapes[look.shape] == P.shapes["Square"] and 1.05 or 1.3) + px * 3 end
    if TALL[look.shape] then return out.half * 1.8 + px * 2 end
    return out.half * (look.shape == "Square" and 1.05 or 1.25) + px * 3
end

-- draws pixel text into a pool, centred at the top or bottom. Returns the pieces used.
local function layText(pool, word, px, below, tier)
    local count = 0
    local x0 = -(#word * 4 - 1) * px / 2 + px / 2
    local gap = edgeGap(px, below)
    local y0 = below and gap or -gap - px * 4
    for li = 1, #word do
        local g = P.glyphs[word:sub(li, li)]
        if g then
            -- vertical runs become one tall texture
            for cx = 0, 2 do
                local start
                for cy = 0, 5 do
                    local on = cy < 5 and g:sub(cy * 3 + cx + 1, cy * 3 + cx + 1) == "1"
                    if on and not start then start = cy end
                    if start and not on then
                        count = count + 1
                        local t = pooled(pool, count, 15)
                        t.li = li
                        t.hx = x0 + ((li - 1) * 4 + cx) * px
                        t.hy = y0 + (start + (cy - start - 1) / 2) * px
                        t:SetDimensions(px, (cy - start) * px)
                        t:SetDrawTier(tier)
                        t:SetHidden(false)
                        put(t, t.hx, t.hy)
                        start = nil
                    end
                end
            end
        end
    end
    hideFrom(pool, count + 1)
    return count
end

local function buildWord(tier)
    letterCount = 0
    if look.word == "Off" then
        hideFrom(letters, 1)
    else
        letterCount = layText(letters, look.word, max(2, floor(out.size * 0.6 + 0.5)), look.wordBelow, tier)
    end
end

local function build()
    local inMenu = mode == "menu" and not atRealSpot
    local onButton = not inMenu and sv.place == "On my ult button"
    local slot, k, parent, tier = 70, 1, nil, DT_MEDIUM
    if inMenu then
        parent, k, tier = menuTop, 2, DT_HIGH
        slot = 64
    elseif onButton and gameSlot() then
        parent = gameSlot()
        slot = IsInGamepadPreferredMode() and 67 or 47
    else
        parent = freeTop
        slot = sv.iconSize
        freeTop:ClearAnchors()
        freeTop:SetAnchor(CENTER, GuiRoot, CENTER, GuiRoot:GetWidth() * sv.x / 100, GuiRoot:GetHeight() * sv.y / 100)
        if mode == "menu" then tier = DT_HIGH end
    end
    menuTop:SetHidden(mode ~= "menu")
    if mode == "menu" and atRealSpot and parent == freeTop then
        -- the HUD layer is hidden in menus, so borrow the menu layer at the real spot
        menuTop:ClearAnchors()
        menuTop:SetAnchor(CENTER, GuiRoot, CENTER, GuiRoot:GetWidth() * sv.x / 100, GuiRoot:GetHeight() * sv.y / 100)
        parent = menuTop
    elseif inMenu then
        menuTop:ClearAnchors()
        menuTop:SetAnchor(CENTER, GuiRoot, CENTER, GuiRoot:GetWidth() * 0.27, 0)
    end
    root:SetParent(parent)
    root:ClearAnchors()
    root:SetAnchor(CENTER, parent, CENTER, 0, 0)

    local showIcon = parent == menuTop or (parent == freeTop and sv.freeIcon)
    icon:SetHidden(not showIcon)
    iconBack:SetHidden(not showIcon)
    if showIcon then
        local tex = GetSlotTexture(SLOT, GetActiveHotbarCategory())
        local ok = tex and tex ~= ""
        icon:SetHidden(not ok)
        if ok then icon:SetTexture(tex) end
        icon:SetDimensions(slot * k, slot * k)
        iconBack:SetDimensions(slot * k, slot * k)
        icon:SetDrawTier(tier)
        iconBack:SetDrawTier(tier)
    end

    P.BuildLUT(look, LR, LG, LB)
    P.BuildBlocks(look, slot, k, out)
    local size = out.size
    for i = 1, out.n do
        S.xn[i], S.yn[i] = out.x[i] / out.half, max(-1, min(1, out.y[i] / out.half))
        local xn, yn = S.xn[i], S.yn[i]
        if abs(xn) > abs(yn) then
            S.side[i], S.along[i] = xn > 0 and 1 or 3, yn / abs(xn)
        else
            S.side[i], S.along[i] = yn < 0 and 0 or 2, yn ~= 0 and xn / abs(yn) or 0
        end
        S.angle[i] = frac(atan2(xn, -yn) / TAU)
        local b = pooled(blocks, i, 12)
        b:SetDimensions(size, size)
        b:SetDrawTier(tier)
        b:SetHidden(false)
        put(b, out.x[i], out.y[i])
        local o = pooled(outlines, i, 10)
        o:SetHidden(not look.outline)
        if look.outline then
            local edge = max(1, floor(size / 4 + 0.5))
            o:SetDimensions(size + edge * 2, size + edge * 2)
            o:SetDrawTier(tier)
            o:ClearAnchors()
            o:SetAnchor(CENTER, b, CENTER, 0, 0)
        end
        local g = pooled(glows, i, 9, true)
        local lit = look.glow > 0 and out.ring[i] == out.outer
        g.on = lit
        g:SetHidden(not lit)
        if lit then
            g:SetDimensions(size * 4, size * 4)
            g:SetDrawTier(tier)
            g:ClearAnchors()
            g:SetAnchor(CENTER, b, CENTER, 0, 0)
        end
    end
    hideFrom(blocks, out.n + 1)
    hideFrom(outlines, out.n + 1)
    hideFrom(glows, out.n + 1)
    for _, s in ipairs(sparks) do s:SetDrawTier(tier) end
    for _, s in ipairs(bursts) do s:SetDrawTier(tier) end
    for _, s in ipairs(auras) do s:SetDrawTier(tier) end
    hideFrom(auras, 1)
    hideFrom(digits, 1)
    digitText = nil
    if filling then
        for i = 1, #sparks do sparks[i]:SetHidden(true) sparks[i].life = 0 end
    end
    P.tier = tier
    buildWord(tier)

    S.rings = out.outer
    S.n0, S.count, S.tail = out.n0, look.count, look.tail / 100
    S.head, S.snakeLen, S.apple = 0, 4 / S.n0, 0.5
    if filling then
        local fill = P.buildFills[sv.buildFill] or P.buildFills["Clockwise"]
        for i = 1, out.n do order[i] = fill(out.p[i], S, i) end
    end
    placed = true
    builtLook, builtPlace, dirty = look, inMenu, false
end

local function showBorder(show)
    for i = 1, out.n do
        blocks[i]:SetHidden(not show)
        outlines[i]:SetHidden(not (show and look.outline))
        glows[i]:SetHidden(not (show and glows[i].on))
    end
    for i = 1, letterCount do letters[i]:SetHidden(not (show and not filling)) end
    if not show then
        icon:SetHidden(true)
        iconBack:SetHidden(true)
        for i = 1, #sparks do sparks[i]:SetHidden(true) sparks[i].life = 0 end
        hideFrom(auras, 1)
        hideFrom(digits, 1)
    end
end

---------------------------------------------------------------------------
-- Bursts and floating sparks
---------------------------------------------------------------------------
local function colourAt(u)
    local c = floor(frac(u) * LUT) + 1
    return LR[c], LG[c], LB[c]
end

-- a part's own wheel colour, or the border colour at position u when it matches
local function partColour(part, u)
    if look[part .. "Match"] then return colourAt(u) end
    local c = look[part .. "C"]
    return c[1], c[2], c[3]
end

local BURST = 32
local function fireBurst(power)
    if out.n == 0 then return end
    burstLive = 1
    for i = 1, BURST do
        local t = pooled(bursts, i, 14)
        local a = (i + random() * 0.6) / BURST * TAU
        local v = out.half * (1.2 + random() * 1.6) * power
        t.vx, t.vy = cos(a) * v, sin(a) * v
        t.x, t.y = cos(a) * out.half * 0.9, sin(a) * out.half * 0.9
        t.r, t.g, t.b = partColour("burst", i / BURST)
        local s = out.size * (random() < 0.4 and 1.5 or 1)
        t:SetDimensions(s, s)
        t:SetDrawTier(P.tier)
        t:SetHidden(false)
    end
end

P.Burst = fireBurst

local function tickBurst(dt)
    if burstLive <= 0 then return end
    burstLive = burstLive - dt / 0.7
    if burstLive <= 0 then
        burstLive = 0
        hideFrom(bursts, 1)
        return
    end
    for i = 1, #bursts do
        local t = bursts[i]
        t.x, t.y = t.x + t.vx * dt, t.y + t.vy * dt
        t.vx, t.vy = t.vx * (1 - 1.6 * dt), t.vy * (1 - 1.6 * dt)
        put(t, floor(t.x), floor(t.y))
        t:SetColor(t.r, t.g, t.b, min(1, burstLive * 1.6))
    end
end

local function tickSparks(dt)
    local want = look.sparks
    spawnDebt = min(3, spawnDebt + dt * want / 0.9)
    for i = 1, want do
        local t = pooled(sparks, i, 13)
        if (t.life or 0) <= 0 and spawnDebt >= 1 and out.n > 0 then
            spawnDebt = spawnDebt - 1
            local b = random(out.n)
            t.life, t.span = 1, 0.6 + random() * 0.7
            t.x, t.y = out.x[b], out.y[b]
            local v = out.half * (0.5 + random() * 0.7)
            if look.sparkDir == "Outward" then
                t.vx, t.vy = out.nx[b] * v, out.ny[b] * v
            else
                t.vx = (random() - 0.5) * v * 0.6
                t.vy = look.sparkDir == "Down" and v or -v
            end
            t.r, t.g, t.b = partColour("spark", random())
            local s = max(1, floor(out.size * (0.5 + random() * 0.5) + 0.5))
            t:SetDimensions(s, s)
            t:SetDrawTier(P.tier)
            t:SetHidden(false)
        end
        if (t.life or 0) > 0 then
            t.life = t.life - dt / t.span
            if t.life <= 0 then
                t:SetHidden(true)
            else
                t.x, t.y = t.x + t.vx * dt, t.y + t.vy * dt
                put(t, floor(t.x), floor(t.y))
                t:SetColor(t.r, t.g, t.b, t.life * look.opacity / 100)
            end
        end
    end
    for i = want + 1, #sparks do sparks[i]:SetHidden(true) sparks[i].life = 0 end
end

---------------------------------------------------------------------------
-- The outer effect: whole squares and cubes around the border
---------------------------------------------------------------------------
local auraPhase, auraUsed = 0, 0
local function auraRect(x, y, w, h, r, g, b, a)
    auraUsed = auraUsed + 1
    local t = pooled(auras, auraUsed, 8)
    t:SetDrawTier(P.tier)
    t:SetDimensions(max(1, floor(w + 0.5)), max(1, floor(h + 0.5)))
    put(t, floor(x + 0.5), floor(y + 0.5))
    t:SetColor(r, g, b, max(0, min(1, a * look.auraOpacity / 100 * look.opacity / 100)))
    t:SetHidden(false)
end

local function auraFrame(half, th, u, a)
    local r, g, b = partColour("aura", u)
    auraRect(0, -half, half * 2 + th, th, r, g, b, a)
    auraRect(0, half, half * 2 + th, th, r, g, b, a)
    auraRect(-half, 0, th, half * 2 - th, r, g, b, a)
    auraRect(half, 0, th, half * 2 - th, r, g, b, a)
end

-- point at u (0-1) around a square, clockwise from the top left
local function onSquare(u, half)
    u = frac(u) * 4
    local side, f = floor(u), (u - floor(u)) * 2 - 1
    if side == 0 then return f * half, -half end
    if side == 1 then return half, f * half end
    if side == 2 then return -f * half, half end
    return -half, -f * half
end

local function auraCube(x, y, s, u, a)
    local r, g, b = partColour("aura", u)
    auraRect(x, y, s, s, r, g, b, a)
end

local function tickAura(dt)
    local kind = look.aura
    auraUsed = 0
    if kind ~= "Off" then
        auraPhase = auraPhase + dt * look.auraSpeed * 0.12 * turbo
        local n, t = look.auraCount, auraPhase
        local size, near = out.size, out.half + out.size * 1.5
        local reach = out.half * look.auraReach / 100
        local far = near + reach
        local cube = size * 2
        if kind == "Echo squares out" or kind == "Echo squares in" then
            for i = 1, n do
                local f = frac(t + i / n)
                local a = 1 - f
                if kind == "Echo squares in" then
                    f = 1 - f
                    a = 1 - f
                end
                auraFrame(near + reach * f, max(1, size * 0.75), i / n - t * 0.3, min(1, a * 1.2))
            end
        elseif kind == "Pulsing frames" or kind == "Blinking frames" then
            for i = 1, n do
                local a
                if kind == "Pulsing frames" then
                    a = 0.55 + 0.45 * sin((t * 1.5 - i / 6) * TAU)
                else
                    a = floor(t * 2.5) % max(2, n) == i - 1 and 1 or 0.15
                end
                auraFrame(near + reach * (i - 0.5) / n, max(1, size * 0.75), i / n - t * 0.3, a)
            end
        elseif kind == "Orbiting cubes" or kind == "Two-way cubes" or kind == "Square trail" then
            local trail = kind == "Square trail" and 6 or 3
            for i = 1, n do
                local back = kind == "Two-way cubes" and i % 2 == 0
                for j = 0, trail - 1 do
                    local u = t * 0.6 + i / n - j * 0.022
                    if back then u = -u end
                    local x, y = onSquare(u, near + reach * (back and 0.9 or 0.35))
                    auraCube(x, y, cube * (1 - j / (trail + 1)), i / n + j * 0.05 - t * 0.3, 1 - j / trail)
                end
            end
        elseif kind == "Corner cubes" or kind == "Corner cubes fly out" then
            local fly = kind == "Corner cubes fly out"
            for i = 1, fly and n or 1 do
                local f = fly and frac(t + i / n) or 0.5 + 0.5 * sin(t * 2 * TAU)
                local d = fly and near + reach * f or near + reach * 0.25
                local s = fly and cube * (1.2 - 0.7 * f) or cube * (1 + f)
                local a = fly and 1 - f or 0.6 + 0.4 * f
                for c = 0, 3 do
                    auraCube(c % 2 == 0 and -d or d, c < 2 and -d or d, s, c / 4 - t * 0.3, a)
                end
            end
        elseif kind == "Cube equalizer" then
            local bars = n * 2 + 1
            local gap = near * 2 / bars
            for i = 1, bars do
                local v = abs(sin((t * 1.3 + frac(i * 0.618)) * TAU) * (0.6 + 0.4 * sin(t * 5 + i)))
                local h = size + reach * v
                local x = -near + gap * (i - 0.5)
                local r, g, b = partColour("aura", i / bars - t * 0.3)
                auraRect(x, -near - h / 2, gap * 0.65, h, r, g, b, 0.9)
                auraRect(x, near + h / 2, gap * 0.65, h, r, g, b, 0.9)
            end
        elseif kind == "Cube rain" then
            for i = 1, n * 4 do
                local lane = frac(i * 0.618)
                local f = frac(t * (0.6 + 0.5 * frac(i * 0.37)) + frac(i * 0.77))
                local x = (lane * 2 - 1) * far
                -- lanes stay outside the icon, on the left and right
                if abs(x) < near then x = x < 0 and -near - lane * reach or near + (1 - lane) * reach end
                auraCube(x, (f * 2 - 1) * far, size * (0.8 + frac(i * 0.29)), i / n * 0.25, sin(f * pi))
            end
        end
    end
    hideFrom(auras, auraUsed + 1)
end

---------------------------------------------------------------------------
-- Per-frame drawing
---------------------------------------------------------------------------
local function pulseValue()
    local kind, f = look.pulse, frac(pulsePhase)
    if kind == "Breathe" then return 0.5 - 0.5 * cos(f * TAU) end
    if kind == "Heartbeat" then
        return min(1, exp(-((f - 0.15) / 0.06) ^ 2) + 0.7 * exp(-((f - 0.38) / 0.07) ^ 2))
    end
    if kind == "Blink" then return f < 0.6 and 1 or 0 end
    return 1
end

local function tickSnake(dt)
    local before = S.head
    S.head = frac(S.head + dt * look.speed * 0.09 * turbo)
    local step = frac(S.head - before)
    if frac(S.apple - before) <= step + 0.5 / S.n0 then
        S.snakeLen = S.snakeLen + 3 / S.n0
        if S.snakeLen > 0.6 then S.snakeLen = 4 / S.n0 end
        S.apple = frac(S.head + 0.15 + random() * (0.8 - S.snakeLen))
    end
end

-- colour u (0-1) of the way through the three building colours
local function buildColour(u)
    local a, b, f = sv.buildC1, sv.buildC2, u * 2
    if u > 0.5 then a, b, f = sv.buildC2, sv.buildC3, u * 2 - 1 end
    f = max(0, min(1, f))
    return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f
end

local function drawBuilding(dt)
    local target = pct
    if mode ~= "charge" then
        -- the preview fills up, waits a moment, then starts again
        target = min(1, ((now() - demoStart) % (DEMO_FILL + 1.5)) / DEMO_FILL)
    end
    if target < shownPct - 0.5 then shownPct = target end
    shownPct = shownPct + (target - shownPct) * min(1, dt * 8)
    local full = shownPct
    if target - full < 0.002 and full - target < 0.002 then full = target shownPct = target end

    local near = sv.buildHype and max(0, full - 0.7) / 0.3 or 0
    buildPhase = buildPhase + dt * (0.45 + near * 1.1)
    colourPhase = colourPhase + dt * look.colourSpeed * 0.08
    local match, whole = sv.buildMode == "Match the ready border", sv.buildMode == "Change as it fills"
    local wr, wg, wb = buildColour(full)
    local ec, tc, oc = sv.buildEmptyC, sv.buildTipC, look.outlineC
    local opacity, empty = sv.buildOpacity / 100, sv.buildEmpty / 100
    local glowK = look.glow / 100 * 0.16
    local tip = sv.buildTip and sv.buildFill ~= "Random pixels" and max(0.03, 1.5 / S.n0) or 0
    if sv.buildFill == "Ten blocks" then tip = tip > 0 and 0.1 or 0 end
    local effect = sv.buildEffect
    local breathe = effect == "Breathe" and 0.72 + 0.28 * cos(buildPhase * TAU) or 1

    for i = 1, out.n do
        local o, p = order[i], out.p[i]
        local r, g, b, a
        local lit = o <= full and full > 0
        if lit then
            if tip > 0 and full < 1 and full - o < tip then
                r, g, b, a = tc[1], tc[2], tc[3], 1
            else
                if match then r, g, b = colourAt(p * look.spread - colourPhase)
                elseif whole then r, g, b = wr, wg, wb
                else r, g, b = buildColour(min(1, o)) end
                a = breathe
                if effect == "Shimmer" then a = 0.8 + 0.2 * sin((o * 2 - buildPhase) * TAU) end
                if near > 0 then a = a * (1 - near * 0.25 * (0.5 + 0.5 * cos(buildPhase * TAU))) end
            end
        else
            r, g, b, a = ec[1], ec[2], ec[3], empty
        end
        a = a * opacity
        blocks[i]:SetColor(r, g, b, a)
        if look.outline then outlines[i]:SetColor(oc[1], oc[2], oc[3], a * 0.8) end
        if glows[i].on then glows[i]:SetColor(r, g, b, lit and a * glowK or 0) end
    end

    local q = floor(full * 4 + 0.001)
    if q > quarter and q < 4 and sv.buildQuarter then P.Burst(0.6) end
    quarter = q

    if sv.buildNumber ~= "Off" then
        local text
        if sv.buildNumber == "Percent" then text = floor(full * 100 + 0.001) .. "%"
        elseif mode == "charge" then text = tostring(GetUnitPower("player", ULT) or 0)
        else text = tostring(floor(full * 250)) end
        if text ~= digitText then
            digitText = text
            local n = layText(digits, text, max(2, floor(out.size * 0.6 + 0.5)), sv.buildNumberBelow, P.tier)
            local c = sv.buildNumberC
            for i = 1, n do digits[i]:SetColor(c[1], c[2], c[3], opacity) end
        end
    end
end

local function draw(dt)
    if filling then return drawBuilding(dt) end

    S.phase = S.phase + dt * look.speed * 0.09 * turbo
    colourPhase = colourPhase + dt * look.colourSpeed * 0.08 * turbo
    pulsePhase = pulsePhase + dt * look.pulseSpeed / 10
    clock = clock + dt
    if look.style == "Snake" or look.style2 == "Snake" then tickSnake(dt) end

    local style = P.styles[look.style] or P.styles["Flow"]
    local extra = look.style2 ~= "Off" and look.style2 ~= look.style and P.styles[look.style2] or nil
    local v = pulseValue()
    local dim = look.pulse == "Off" and 1 or 1 - look.pulseDim / 100 * (1 - v)
    local grow = look.pulse == "Off" and 0 or look.pulseGrow / 100 * v
    local moves = P.pushStyles[look.style] or (extra and P.pushStyles[look.style2]) or (look.pulse ~= "Off" and look.pulseGrow > 0)
    local base, opacity = look.unlit / 100, look.opacity / 100
    local size, spread, outline = out.size, look.spread, look.outline
    local glowK = look.glow / 100 * 0.16
    local alternate, back = look.dir == "Rings alternate", look.dir == "Anticlockwise"
    local oc, sc = look.outlineC, look.snackC
    local uc = not look.unlitMatch and look.unlitC or nil
    local gc = not look.glowMatch and look.glowC or nil
    local px, py, pp, ring, nx, ny = out.x, out.y, out.p, out.ring, out.nx, out.ny

    for i = 1, out.n do
        local p = pp[i]
        if back or (alternate and ring[i] % 2 == 0) then p = frac(1 - p) end
        local a, shift, push = style(p, S, i)
        if extra then
            local a2, shift2, push2 = extra(p, S, i)
            if a2 > a then a, shift = a2, shift2 end
            push = push + push2
        end
        local r, g, b
        if a > 1 then
            r, g, b, a = sc[1], sc[2], sc[3], 1
        else
            local c = floor(frac(p * spread - colourPhase + shift) * LUT) + 1
            r, g, b = LR[c], LG[c], LB[c]
            if uc then
                r, g, b = uc[1] + (r - uc[1]) * a, uc[2] + (g - uc[2]) * a, uc[3] + (b - uc[3]) * a
            end
            a = base + (1 - base) * a
        end
        a = a * dim * opacity
        local t = blocks[i]
        t:SetColor(r, g, b, a)
        if outline then outlines[i]:SetColor(oc[1], oc[2], oc[3], a * 0.8) end
        if glowK > 0 and glows[i].on then
            if gc then r, g, b = gc[1], gc[2], gc[3] end
            glows[i]:SetColor(r, g, b, a * glowK)
        end
        if moves then
            local d = push * size * ring[i] / out.outer
            t:ClearAnchors()
            t:SetAnchor(CENTER, root, CENTER, floor(px[i] * (1 + grow) + nx[i] * d + 0.5), floor(py[i] * (1 + grow) + ny[i] * d + 0.5))
        end
    end
    if moves then
        placed = false
    elseif not placed then
        for i = 1, out.n do put(blocks[i], px[i], py[i]) end
        placed = true
    end

    for i = 1, letterCount do
        local t = letters[i]
        local r, g, b = partColour("word", t.li * 0.11 - colourPhase)
        t:SetColor(r, g, b, opacity)
        if look.wordHop then
            put(t, t.hx, t.hy - floor(max(0, sin(clock * 6 - t.li * 0.7)) * size * 0.9 + 0.5))
        end
    end
    tickSparks(dt)
    tickAura(dt)
end

---------------------------------------------------------------------------
-- Ready detection
---------------------------------------------------------------------------
local LOOK_SLOTS = { ["Saved look 1"] = 1, ["Saved look 2"] = 2, ["Saved look 3"] = 3 }

local function pickLook(category, power)
    turbo = 1
    if mode == "menu" then return sv.look end
    if power >= FULL_TANK then
        if sv.fullLook == "Turbo speed" then turbo = 2 end
        local s = LOOK_SLOTS[sv.fullLook]
        if s and sv.saved[s] then return sv.saved[s] end
    end
    if sv.surprise and surpriseLook then return surpriseLook end
    if category == HOTBAR_CATEGORY_BACKUP then
        local s = LOOK_SLOTS[sv.backLook]
        if s and sv.saved[s] then return sv.saved[s] end
    end
    return sv.look
end

local function setGameArt(slot, name, hide)
    local c = slot:GetNamedChild(name)
    local a = hide and 0 or 1
    if c and c:GetAlpha() ~= a then c:SetAlpha(a) end
end

local flashHidden = false
local function updateGameArt()
    local slot = gameSlot()
    if not slot then return end
    local ours = sv.enabled and sv.place == "On my ult button"
    local glow = ours and sv.hideGameGlow and true or false
    setGameArt(slot, "ReadyBurst", glow)
    setGameArt(slot, "ReadyLoop", glow)
    local frame = ours and sv.removeGameBorder and true or false
    setGameArt(slot, "Frame", frame)
    setGameArt(slot, "FillAnimationLeft", frame)
    setGameArt(slot, "FillAnimationRight", frame)
    setGameArt(slot, "Decoration", frame)
    -- the game animates this flash's transparency itself, so blank its picture instead
    local flash = slot:GetNamedChild("Glow")
    if flash and (frame or flashHidden) then
        if frame then flash:SetTextureCoords(0, 0, 0, 0) else flash:SetTextureCoords(0.1171875, 0.8828125, 0.1171875, 0.8828125) end
        flashHidden = frame
    end
end

function P.Refresh(fromPower)
    if not sv then return end
    local t = now()
    local category = GetActiveHotbarCategory()
    local power = GetUnitPower("player", ULT) or 0
    local cost = GetSlotAbilityCost(SLOT, ULT, category) or 0
    local used = IsSlotUsed(SLOT, category) and cost > 0 and not IsUnitDead("player")
    local ready = used and power >= cost
    pct = used and min(1, power / cost) or 0

    local justReady = fromPower and ready and not wasReady and category == wasCategory
    local justCast = fromPower and wasReady and not ready and category == wasCategory and not IsUnitDead("player")
    if ready and not wasReady and sv.surprise then surpriseLook = P.RandomLook() end
    wasReady, wasCategory = ready, category

    local shown = sv.enabled and (not sv.combatOnly or IsUnitInCombat("player"))
    local old = mode
    if t < menuUntil then mode = "menu"
    elseif t < testUntil then mode = "test"
    elseif shown and ready then mode = "ready"
    elseif shown and used and sv.buildOn then mode = "charge"
    else mode = "off" end

    local wasFilling = filling
    filling = mode == "charge" or (mode == "menu" and menuBuild) or (mode == "test" and t < testFill)
    local changed = mode ~= old or filling ~= wasFilling
    if filling and changed then
        digitText = nil
        shownPct = mode == "charge" and wasFilling and shownPct or (mode == "charge" and pct or 0)
        quarter = floor(shownPct * 4)
    end
    -- when it goes away, keep the old look so the cast burst matches it
    if mode ~= "off" then
        look = pickLook(category, filling and 0 or power)
        if filling then
            if dirty or not buildLook or buildBase ~= look then
                buildBase, buildLook = look, P.MakeBuildLook(sv, look)
            end
            look = buildLook
        end
        if dirty or look ~= builtLook or (mode == "menu" and not atRealSpot) ~= builtPlace or changed then
            build()
            showBorder(true)
        end
    elseif changed then
        menuTop:SetHidden(true)
        showBorder(false)
    end
    updateGameArt()

    if shown and justReady then
        if look.burst then fireBurst(1) end
        if sv.sound ~= "None" and P.sounds[sv.sound] then PlaySound(SOUNDS[P.sounds[sv.sound]]) end
    elseif shown and justCast and look and look.castBurst then
        fireBurst(1.8)
    end
    root:SetHidden(mode == "off" and burstLive <= 0)
end

local function onUpdate(_, time)
    local dt = time - (last or time)
    last = time
    acc = acc + dt
    if acc < 1 / sv.fps - 0.002 then return end
    dt = min(acc, 0.1)
    acc = 0
    if (mode == "menu" and time >= menuUntil) or (mode == "test" and time >= testUntil) then
        P.Refresh()
    elseif mode == "test" and filling and time >= testFill then
        P.Refresh()
        if look.burst then fireBurst(1) end
    end
    if mode ~= "off" then draw(dt) end
    tickBurst(dt)
    if mode == "off" and burstLive <= 0 then root:SetHidden(true) end
end

---------------------------------------------------------------------------
-- Used by the settings menu
---------------------------------------------------------------------------
-- Live preview beside the menu. atSpot shows it where it really sits (free mode).
-- building = true previews the ult building border filling up instead.
function P.Changed(atSpot, burst, building)
    if not (building and menuBuild and mode == "menu") then demoStart = now() end
    menuBuild = building and true or false
    dirty = true
    atRealSpot = atSpot and sv.place ~= "On my ult button" or false
    menuUntil = now() + 8
    testUntil = 0
    P.Refresh()
    if burst then fireBurst(1) end
end

function P.TestOnHud()
    menuUntil, menuBuild = 0, false
    demoStart = now()
    testFill = sv.buildOn and demoStart + DEMO_FILL + 0.5 or 0
    testUntil = now() + 20
    dirty = true
    P.Refresh()
end

function P.SV() return sv end

P.soundOrder = { "None", "Level up", "Duel start", "Duel won", "Crown gems", "Achievement", "Tel Var max", "Champion point" }
P.sounds = {
    ["Level up"] = "LEVEL_UP", ["Duel start"] = "DUEL_START", ["Duel won"] = "DUEL_WON",
    ["Crown gems"] = "CROWN_CRATES_GAIN_GEMS", ["Achievement"] = "ACHIEVEMENT_AWARDED",
    ["Tel Var max"] = "TELVAR_MULTIPLIERMAX", ["Champion point"] = "CHAMPION_POINT_GAINED",
}

---------------------------------------------------------------------------
-- Start-up
---------------------------------------------------------------------------
local function start()
    sv = ZO_SavedVars:NewAccountWide("PixelUltBorderSV", 1, nil, P.defaults)
    local old = not sv.wheelColours
    P.UpgradeLook(sv.look, old)
    for i = 1, 3 do
        if sv.saved[i] then P.UpgradeLook(sv.saved[i], old) end
    end
    sv.wheelColours = true
    if not sv.buildReady then
        -- keep a filling colour picked in an older version
        local look = sv.look
        if look.chargeMatch == false and look.chargeC then
            sv.buildMode = "Blend around the border"
            for i = 1, 3 do sv["buildC" .. i] = P.Copy(look.chargeC) end
        end
        sv.buildReady = true
    end

    freeTop = WM:CreateTopLevelWindow(ADDON .. "Free")
    freeTop:SetDimensions(10, 10)
    freeTop:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    local fragment = ZO_HUDFadeSceneFragment:New(freeTop)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)

    menuTop = WM:CreateTopLevelWindow(ADDON .. "Menu")
    menuTop:SetDimensions(10, 10)
    menuTop:SetDrawTier(DT_HIGH)
    menuTop:SetHidden(true)

    root = WM:CreateControl(ADDON .. "Root", freeTop, CT_CONTROL)
    root:SetDimensions(10, 10)
    root:SetHidden(true)
    iconBack, icon = newTexture(1), newTexture(2)
    iconBack:SetColor(0.05, 0.05, 0.08, 0.85)
    put(iconBack, 0, 0)
    put(icon, 0, 0)
    root:SetHandler("OnUpdate", onUpdate)

    local function on(event, fn) EM:RegisterForEvent(ADDON, event, fn) end
    local function again() P.Refresh() end
    local function rebuild() dirty = true P.Refresh() end
    on(EVENT_POWER_UPDATE, function() P.Refresh(true) end)
    EM:AddFilterForEvent(ADDON, EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, ULT, REGISTER_FILTER_UNIT_TAG, "player")
    on(EVENT_ACTIVE_WEAPON_PAIR_CHANGED, again)
    on(EVENT_ULTIMATE_ABILITY_COST_CHANGED, again)
    on(EVENT_PLAYER_COMBAT_STATE, again)
    on(EVENT_PLAYER_DEAD, again)
    on(EVENT_PLAYER_ALIVE, again)
    on(EVENT_PLAYER_ACTIVATED, rebuild)
    on(EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, rebuild)
    on(EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, rebuild)
    on(EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, rebuild)
    on(EVENT_ACTION_SLOT_UPDATED, function(_, slot) if slot == SLOT then rebuild() end end)

    if P.BuildSettings then P.BuildSettings(sv) end
    SLASH_COMMANDS["/ultborder"] = function(arg)
        if arg == "random" then
            sv.look = P.RandomLook()
        end
        P.TestOnHud()
    end
end

EM:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EM:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    start()
end)
