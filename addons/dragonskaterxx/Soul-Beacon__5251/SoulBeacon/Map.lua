--[[
  A map of chances: where can the soul be? 33 x 33 cells of a metre, each with how likely the soul is there.

    at first      the place where the crosshair last had this enemy; if it never had it: where enemies usually
                  die around you
    a look        the crosshair's target is its corpse. The game is generous with corpses: it takes one up to 12
                  degrees beside the crosshair. So a look does not say "there", only "within this cone". Looks from
                  different places and directions leave what their cones have in common.
    other bodies  several enemies with the same name may lie around. Then a look may mean one of the others.
    your own way  whoever comes within 1.5 m of a soul has it (96.5 % of 658 souls). No pickup: it isn't there.

  Nothing is ever settled: a wrong first idea goes away as soon as something speaks against it.

  There is one soul at a time, so there is one map: the big lists are made once and used again.
]]
local SB = SoulBeacon
local M = {}
SB.Map = M

local HALF = 16
local WIDTH = 2 * HALF + 1
local CELLS = WIDTH * WIDTH
local CONE = 0.21                        -- radians: inside of it a corpse counts as under the crosshair
local ABOVE, ABOVE_SPREAD = 0.02, 0.09   -- radians: you look a bit below it (median of 60 looks)
local AHEAD, AHEAD_SPREAD, SIDE_SPREAD = 3.3, 4.1, 3.6 -- metres from you: where enemies die that you never aimed at
local TRUST = 0.8                        -- chance that a place the crosshair knew is right (unless known.trust says)
local NOT_IT = 0.05                      -- chance that a look means a corpse this addon knows nothing about
local REACH = 1.5                        -- metres: so near you would have it
local KERNEL = 1.3                       -- metres: how wide a heap of chances counts as one place
local KERNEL_END = 48                    -- metres^2: from there on a cell adds less than a millionth to the heap
local DOUBT = 1.4                        -- without a known place to start from, the distance is mostly habit: be this much less sure

local exp, sqrt, max, min, floor = math.exp, math.sqrt, math.max, math.min, math.floor

-- one number per cell, row by row. Only how they compare counts, they don't add up to 1
local base = {}                          -- the chances, with everything that is settled
local post = {}                          -- the same with the looks at the corpse under the crosshair
local broad = {}                         -- where enemies usually die around you
local seen, like = {}, {}                -- how well the cell fits those looks: logarithm, and as a factor
local been = {}                          -- you were there

-- how well a corpse at dx, dy, dz from the camera fits a look (the logarithm of it; 0 = very well, -8 = not at all).
-- The same is written out in M.Look for the cells
local function Fit(cam, dx, dy, dz, above)
    local depth = dx * cam.fx + dy * cam.fy + dz * cam.fz
    if depth < 0.5 then return -8 end
    local u = (dx * cam.rx + dy * cam.ry + dz * cam.rz) / depth
    local v = (dx * cam.ux + dy * cam.uy + dz * cam.uz) / depth
    local t = (u * u + v * v) / (CONE * CONE)
    t = t * t
    v = (v - ABOVE) / ABOVE_SPREAD
    return max(-8, -t * t - above * v * v)
end

-- how well a corpse at dx, dz from you fits the skills that reach it and those that don't
local function Reach(dx, dz, lo, hi)
    local d = sqrt(dx * dx + dz * dz)
    if d < lo then return -min(2, (lo - d) * (lo - d)) elseif d > hi then return -min(2, (d - hi) * (d - hi)) end
    return 0
end

-- climb from x, z to the top of the heap there. px, pz, pw: the first n cells that count
local px, pz, pw = {}, {}, {}
local function Climb(n, x, z)
    local k = -0.5 / (KERNEL * KERNEL)
    local height = 0
    for _ = 1, 6 do
        local sw, sx, sz = 0, 0, 0
        for i = 1, n do
            local cx, cz = px[i], pz[i]
            local d = (cx - x) * (cx - x) + (cz - z) * (cz - z)
            if d < KERNEL_END then
                local w = pw[i] * exp(k * d)
                sw, sx, sz = sw + w, sx + w * cx, sz + w * cz
            end
        end
        if sw <= 0 then break end
        local nx, nz = sx / sw, sz / sw
        local still = (nx - x) * (nx - x) + (nz - z) * (nz - z) < 0.0025
        x, z, height = nx, nz, sw
        if still then break end
    end
    return height, x, z
end

-- the best place m.x, m.z, and m.off: three chances in four that it is within so many metres of it
local rings = {}
local function Judge(m)
    local chances = base
    if m.serial then
        -- what the looks at one corpse in a row say: it is the soul's, or one of the others
        local n = #m.others + m.unknown
        local sum = m.unknown * m.anywhere
        for _, o in ipairs(m.others) do sum = sum + exp(o.seen) end
        local mine, other = (1 - NOT_IT) / (n + 1), (1 - NOT_IT) * sum / (n + 1) + NOT_IT * m.anywhere
        for i = 1, CELLS do post[i] = base[i] * (mine * like[i] + other) end
        chances = post
    end
    local top, topAt = 0, 1
    for i = 1, CELLS do
        local p = chances[i]
        if p > top then top, topAt = p, i end
    end
    -- the cells that count, and their middle
    local x0, z0 = m.x0, m.z0
    local n, i, least = 0, 0, top * 0.01
    local mx, mz, mw = 0, 0, 0
    for row = 1, WIDTH do
        local z = z0 + row
        for col = 1, WIDTH do
            i = i + 1
            local p = chances[i]
            if p > least then
                n = n + 1
                local x = x0 + col
                px[n], pz[n], pw[n] = x, z, p
                mx, mz, mw = mx + x * p, mz + z * p, mw + p
            end
        end
    end
    local topRow = floor((topAt - 1) / WIDTH)
    local best, x, z = Climb(n, mx / mw, mz / mw)
    local h, x2, z2 = Climb(n, x0 + topAt - topRow * WIDTH, z0 + topRow + 1)
    if h > best then best, x, z = h, x2, z2 end
    if m.x then -- the old place stays unless the new one is clearly better: no jumping to and fro
        h, x2, z2 = Climb(n, m.x, m.z)
        if h * 1.15 > best then x, z = x2, z2 end
    end
    m.x, m.z = x, z
    for k = 0, 60 do rings[k] = 0 end
    for j = 1, n do
        local dx, dz = px[j] - x, pz[j] - z
        local k = min(60, floor(sqrt(dx * dx + dz * dz) * 4))
        rings[k] = rings[k] + pw[j]
    end
    local sum, off = 0, 15
    for k = 0, 60 do
        sum = sum + rings[k]
        if sum >= 0.75 * mw then off = (k + 1) / 4 break end
    end
    m.off = off * m.doubt
end

-- you: yx, yz; fx, fz: the way you look (length 1). known: x, z and its variances xx, xz, zz, or nil
function M.New(yx, yz, fx, fz, known)
    local m = { doubt = known and 1 or DOUBT, looks = 0 }
    local cx, cz = yx + fx * AHEAD, yz + fz * AHEAD
    local ia, ib, ic, peak, rest = 0, 0, 0, 0, 1
    if known then
        cx, cz = known.x, known.z
        local det = known.xx * known.zz - known.xz * known.xz
        ia, ib, ic = known.zz / det, -known.xz / det, known.xx / det
        local trust = known.trust or TRUST
        peak, rest = trust / sqrt(det), 1 - trust
    end
    local x0, z0 = cx - HALF - 1, cz - HALF - 1
    m.x0, m.z0 = x0, z0
    local flat = 1 / (AHEAD_SPREAD * SIDE_SPREAD)
    local i, total = 0, 0
    for row = 1, WIDTH do
        local z = z0 + row
        local dz, kz = z - yz, z - cz
        for col = 1, WIDTH do
            i = i + 1
            local x = x0 + col
            local dx = x - yx
            local a = (dx * fx + dz * fz - AHEAD) / AHEAD_SPREAD
            local s = (dx * fz - dz * fx) / SIDE_SPREAD
            local t = 1 + (a * a + s * s) / 3
            local b = flat / (t * t * sqrt(t)) -- (some die far away)
            local p = rest * b
            if known then
                local kx = x - cx
                p = p + peak * exp(-0.5 * (ia * kx * kx + 2 * ib * kx * kz + ic * kz * kz))
            end
            base[i], broad[i], been[i] = p, b, false
            total = total + b
        end
    end
    m.total = total                      -- of broad
    Judge(m)
    return m
end

-- is the camera where it was at the last look?
function M.SameView(m, cam)
    local turned = 1 - (cam.fx * m.fx + cam.fy * m.fy + cam.fz * m.fz) -- (angle squared / 2)
    return turned < 0.0006 and (cam.x - m.cx) ^ 2 + (cam.y - m.cy) ^ 2 + (cam.z - m.cz) ^ 2 < 0.36
end

-- The crosshair has another corpse that can be the soul's. serial: changes with the crosshair's target.
-- others: the other bodies it could be, { x, z } or without a place. What the looks at the one before said stays
function M.Target(m, serial, others)
    if m.serial then base, post = post, base end -- (post is always up to date)
    m.serial, m.first = serial, true
    m.others, m.unknown = {}, 0
    for _, o in ipairs(others) do
        if o.x then m.others[#m.others + 1] = { x = o.x, z = o.z, seen = 0 } else m.unknown = m.unknown + 1 end
    end
end

-- a look at that corpse. y: the height it lies at; yx, yz, lo, hi: you, and between which distances from you it is
function M.Look(m, cam, y, now, yx, yz, lo, hi)
    m.lookedAt, m.cx, m.cy, m.cz, m.fx, m.fy, m.fz = now, cam.x, cam.y, cam.z, cam.fx, cam.fy, cam.fz
    m.looks = m.looks + 1
    local above = 0.5 / m.looks -- (a habit, not a measurement: many looks don't make it surer)
    local dy = y - cam.y
    local first = m.first
    local camX, camZ, x0, z0 = cam.x, cam.z, m.x0, m.z0
    local fx, fz, rx, rz, ux, uz = cam.fx, cam.fz, cam.rx, cam.rz, cam.ux, cam.uz
    local lo2, hi2 = lo * lo, hi * hi
    local i, anywhere = 0, 0
    for row = 1, WIDTH do
        local dz, ez = z0 + row - camZ, z0 + row - yz
        local f0, r0, u0 = dy * cam.fy + dz * fz, dy * cam.ry + dz * rz, dy * cam.uy + dz * uz
        for col = 1, WIDTH do
            i = i + 1
            local dx, s = x0 + col - camX, -8
            local depth = dx * fx + f0
            if depth >= 0.5 then -- (see Fit)
                local u, v = (dx * rx + r0) / depth, (dx * ux + u0) / depth
                local t = (u * u + v * v) / (CONE * CONE)
                if t < 1.7 then -- (1.7 ^ 4 > 8)
                    t = t * t
                    v = (v - ABOVE) / ABOVE_SPREAD
                    s = -t * t - above * v * v
                    if s < -8 then s = -8 end
                end
            end
            local ex = x0 + col - yx
            local d = ex * ex + ez * ez
            if d < lo2 or d > hi2 then s = s + Reach(ex, ez, lo, hi) end
            if not first then s = s + seen[i] end
            local e = exp(s)
            seen[i], like[i] = s, e
            anywhere = anywhere + broad[i] * e
        end
    end
    m.first = false
    m.anywhere = anywhere / m.total -- (how well a body fits that I know no place of)
    for _, o in ipairs(m.others) do
        o.seen = o.seen + Fit(cam, o.x - cam.x, dy, o.z - cam.z, above) + Reach(o.x - yx, o.z - yz, lo, hi)
    end
    Judge(m)
end

-- you stood at yx, yz and did not pick it up. true: that says something new
function M.NotHere(m, yx, yz)
    local x0, z0 = m.x0, m.z0
    local changed = false
    for row = max(1, floor(yz - REACH - z0)), min(WIDTH, floor(yz + REACH - z0) + 1) do
        for col = max(1, floor(yx - REACH - x0)), min(WIDTH, floor(yx + REACH - x0) + 1) do
            local i = (row - 1) * WIDTH + col
            local dx, dz = x0 + col - yx, z0 + row - yz
            if not been[i] and dx * dx + dz * dz < REACH * REACH then
                been[i], changed = true, true
                base[i] = base[i] * 0.1
            end
        end
    end
    if changed then Judge(m) end
    return changed
end
