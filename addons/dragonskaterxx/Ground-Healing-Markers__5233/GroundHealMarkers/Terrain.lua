GroundHealMarkers = GroundHealMarkers or {}
local GHM = GroundHealMarkers

--[[
  Terrain.lua - learns the shape of the ground.

  ESO gives addons no way to ask "how high is the ground here?". It does give
  the exact position of units that stand on the ground: you and your group
  members (player characters only). This module records
  those positions into a 1 m grid, but only while the unit is really on the
  ground (not jumping, falling, swimming or mounted). It answers height questions
  by fitting a small local plane through the nearby samples. Where nobody has
  stood yet, it extrapolates from the surrounding samples. Far from any data it
  returns nil, and callers fall back to a flat floor at your feet.

  The grid is saved per zone, so trials, dungeons and arenas you play often are
  already mapped the next time.

  Units: world centimetres (GetUnitRawWorldPosition); y is up.
]]

local T = {}
GHM.Terrain = T

local floor, sqrt, exp, abs, min, max = math.floor, math.sqrt, math.exp, math.abs, math.min, math.max
local HUGE = math.huge

local CELL = 100              -- cm: one grid cell
local BLOCK = 8               -- cells per block side (unit of saving and change tracking)
local SAME_LEVEL = 120        -- cm: samples closer than this vertically are the same floor
local MAX_LEVELS = 3          -- floors per cell (bridges, balconies, the road under them)
local N_CAP = 30              -- sample weight cap per level
local MAX_MEM_LEVELS = 90000  -- in-memory cap per zone visit
local BYTES_PER_POINT = 23     -- measured: one saved ground point takes about this much of the file
local MIN_ZONE_CAP = 40000    -- saved points per zone, at least (more with a bigger memory limit)
local SAVE_MIN_WEIGHT = 0.7   -- don't save one-off weak samples
local CHUNK_CHARS = 1800      -- saved strings are split below this length

local FINE = 100              -- cm: spacing of the cached fine height lattice
local COARSE = 400            -- cm: spacing of the coarse lattice (where data is thin)
local BUCKET = 300            -- cm: reference-height bucket (keeps bridge and road apart)

--[[ How often cached heights are recomputed (1.7.4). In a group every footstep near a
     marker makes the cached heights there outdated; recomputing them on every redraw
     was the addon's main cost in trials. Now a cached height is recomputed at most once
     per REFIT_MS (the ground doesn't move, it only gets known a little better), a wide
     (coarse) one at most once per COARSE_MIN_MS. FRAME_BUDGET: outdated heights recomputed
     per frame at most (a wide fit counts COARSE_COST); new ones are always worked out.
     Lite mode waits longer and does less per frame. ]]
local REFIT_MS, SPARSE_MS, COARSE_MIN_MS, COARSE_MAX_MS, FRAME_BUDGET, COARSE_COST
local RAY_STEP                -- m between ground checks along the aiming ray
local groupEvery              -- learn from each group member every Nth tick
function T.SetLite(lite)
    if lite then
        REFIT_MS, SPARSE_MS, COARSE_MIN_MS, COARSE_MAX_MS = 5000, 10000, 10000, 20000
        FRAME_BUDGET, COARSE_COST = 40, 6
        RAY_STEP, groupEvery = 0.5, 4
    else
        REFIT_MS, SPARSE_MS, COARSE_MIN_MS, COARSE_MAX_MS = 2500, 5000, 4000, 8000
        FRAME_BUDGET, COARSE_COST = 150, 1
        RAY_STEP, groupEvery = 0.25, 1
    end
end
T.SetLite(false)

local TRUST_PLAYER, TRUST_GROUP = 1.0, 0.8
local GROUP_MAX_DIST2 = 15000 * 15000

local sv
local zoneId                  -- zone being learned (nil = none yet)
local persist                 -- sv.terrain[zone] while saving is allowed
local learnHere = true         -- false: "Only learn in group instances" and this is not one (saved ground is still used)
local zoneKind                -- GHM.ZoneKind() of the zone being learned
local blocks = {}             -- blocks[bx][bz] = block, or false = nothing saved there
local nrev = {}               -- nrev[bx][bz]: bumped when this block or a neighbour changes
local fineCache, coarseCache = {}, {}
local dirtyBlocks = {}
local levelCount = 0
local frameStamp, budget = -1, 0
local tickCount = 0

T.lastGroundY = nil
T.showPoints = false
T.stats = { samples = 0, rate = 0, rateSamples = 0, rateT = 0, fineNodes = 0, coarseNodes = 0, fits = 0, coarseFits = 0 }

------------------------------------------------------------------------
-- Small 3x3 solver for weighted plane fits  h = a + b*dx + c*dz
-- (sums of w, w*dx, w*dz, w*dx^2, w*dx*dz, w*dz^2, w*h, w*dx*h, w*dz*h;
--  lam is a ridge that pulls the slopes toward flat when the data can't tell)
------------------------------------------------------------------------
function T.Solve3(s0, sa, sb, saa, sab, sbb, sh, sah, sbh, lam)
    local a22, a33 = saa + lam, sbb + lam
    local m11 = a22 * a33 - sab * sab
    local det = s0 * m11 - sa * (sa * a33 - sab * sb) + sb * (sa * sab - a22 * sb)
    if det <= 1e-10 * s0 * max(a22 * a33, 1e-12) then
        return sh / s0, 0, 0
    end
    local x1 = (sh * m11 - sa * (sah * a33 - sab * sbh) + sb * (sah * sab - a22 * sbh)) / det
    local x2 = (s0 * (sah * a33 - sab * sbh) - sh * (sa * a33 - sab * sb) + sb * (sa * sbh - sah * sb)) / det
    local x3 = (s0 * (a22 * sbh - sah * sab) - sa * (sa * sbh - sah * sb) + sh * (sa * sab - a22 * sb)) / det
    return x1, x2, x3
end
local Solve3 = T.Solve3

------------------------------------------------------------------------
-- Storage: blocks of 8x8 cells, each cell holds up to 3 levels (floors).
-- level = { x, z, y, weight, y at last change notice, weight at last change notice }
-- x/z/y is the running mean of the samples, i.e. a real point on the ground.
------------------------------------------------------------------------
local function NewBlock(bx, bz)
    return { bx = bx, bz = bz, cells = {}, count = 0, savedCount = 0 } -- count: cells made
end

local function ParseInto(b, s)
    local baseX, baseZ = b.bx * BLOCK, b.bz * BLOCK
    local n = 0
    for li, ox, oz, y, w in string.gmatch(s, "(%d+):(%d+):(%d+):(%-?%d+):(%d+)") do
        li = tonumber(li)
        if li and li >= 0 and li < BLOCK * BLOCK then
            local cix = baseX + li % BLOCK
            local ciz = baseZ + floor(li / BLOCK)
            local yy, ww = tonumber(y), tonumber(w) / 10
            local cell = b.cells[li]
            if not cell then cell = {}; b.cells[li] = cell; b.count = b.count + 1 end
            if #cell < MAX_LEVELS then
                cell[#cell + 1] = { cix * CELL + tonumber(ox), ciz * CELL + tonumber(oz), yy, ww, yy, ww }
                n = n + 1
            end
        end
    end
    return n
end

local function LoadBlock(bx, bz)
    local saved = persist and persist.b[bx .. "," .. bz]
    if not saved then return false end
    local b = NewBlock(bx, bz)
    local n = 0
    if type(saved) == "table" then
        for _, s in ipairs(saved) do
            if type(s) == "string" then n = n + ParseInto(b, s) end
        end
    elseif type(saved) == "string" then
        n = ParseInto(b, saved)
    end
    b.savedCount = n
    levelCount = levelCount + n
    return b
end

local function GetBlock(bx, bz, create)
    local col = blocks[bx]
    if not col then col = {}; blocks[bx] = col end
    local b = col[bz]
    if b == nil then
        b = LoadBlock(bx, bz)
        col[bz] = b
    end
    if not b and create then
        b = NewBlock(bx, bz)
        col[bz] = b
    end
    return b or nil
end

local function GetCell(ix, iz)
    local bx, bz = floor(ix / BLOCK), floor(iz / BLOCK)
    local b = GetBlock(bx, bz, false)
    if not b then return nil end
    return b.cells[(ix - bx * BLOCK) + BLOCK * (iz - bz * BLOCK)]
end
T.GetCell = GetCell -- (for the offline tests)

local function GetNRev(bx, bz)
    local col = nrev[bx]
    return col and col[bz] or 0
end

-- something changed in block (bx, bz): cached heights in it and its neighbours are outdated
local function BumpRegion(bx, bz)
    for i = bx - 1, bx + 1 do
        local col = nrev[i]
        if not col then col = {}; nrev[i] = col end
        for j = bz - 1, bz + 1 do col[j] = (col[j] or 0) + 1 end
    end
end

-- the level of a cell closest to a reference height
local function PickLevel(cell, refY)
    local L = cell[1]
    if cell[2] then
        local bd = abs(L[3] - refY)
        for k = 2, #cell do
            local d = abs(cell[k][3] - refY)
            if d < bd then L, bd = cell[k], d end
        end
    end
    return L
end

------------------------------------------------------------------------
-- Learning
------------------------------------------------------------------------
-- x, y, z: a point on the ground (world cm). trust: how reliable the source is.
function T.AddSample(x, y, z, trust, isPlayer)
    if not zoneId then return end
    local ix, iz = floor(x / CELL), floor(z / CELL)
    local bx, bz = floor(ix / BLOCK), floor(iz / BLOCK)
    local b = GetBlock(bx, bz, true)
    local li = (ix - bx * BLOCK) + BLOCK * (iz - bz * BLOCK)
    local cell = b.cells[li]
    local significant = false
    if not cell then
        if levelCount >= MAX_MEM_LEVELS then return end
        cell = {}
        b.cells[li] = cell
        b.count = b.count + 1
    end

    if isPlayer then
        -- you are standing right here, so nothing can be a floor just above your feet
        -- (clears junk left by an undetected jump or a hovering creature)
        for k = #cell, 1, -1 do
            local L = cell[k]
            local dy = L[3] - y
            if dy > 40 and dy < 190 and abs(L[1] - x) < 45 and abs(L[2] - z) < 45 then
                table.remove(cell, k)
                levelCount = levelCount - 1
                significant = true
            end
        end
    end

    local best, bestD
    for k = 1, #cell do
        local d = abs(cell[k][3] - y)
        if d < SAME_LEVEL and (not best or d < bestD) then best, bestD = cell[k], d end
    end

    if best then
        local n = best[4]
        local f = trust / (n + trust)
        best[1] = best[1] + (x - best[1]) * f
        best[2] = best[2] + (z - best[2]) * f
        best[3] = best[3] + (y - best[3]) * f
        best[4] = min(n + trust, N_CAP)
        -- only invalidate cached heights when the surface really moved or became trustworthy
        if abs(best[3] - best[5]) > 4 or (best[6] < 2 and best[4] >= 2) then
            best[5], best[6] = best[3], best[4]
            significant = true
        end
    else
        if #cell >= MAX_LEVELS then
            local wk = 1
            for k = 2, #cell do
                if cell[k][4] < cell[wk][4] then wk = k end
            end
            if cell[wk][4] > trust * 2 then return end -- what we have is better
            table.remove(cell, wk)
            levelCount = levelCount - 1
        end
        cell[#cell + 1] = { x, z, y, trust, y, trust }
        levelCount = levelCount + 1
        significant = true
    end

    if significant then BumpRegion(bx, bz) end
    if not b.dirty then
        b.dirty = true
        dirtyBlocks[b] = true
    end
    T.stats.samples = T.stats.samples + 1
end

------------------------------------------------------------------------
-- Height queries
------------------------------------------------------------------------
--[[ The local fits get b0, c0: the slope expected from the wider area (coarse fit). Where the nearby samples
     can't tell the slope in some direction (e.g. they all lie on one walked line),
     the fit takes that slope instead of assuming flat ground. ]]
-- scratch arrays for the fits (offsets in metres from the query point, weight)
local SX, SZ, SY, SW = {}, {}, {}, {}

--[[ Several floors (a bridge over a road, a balcony): the samples around a query can
     belong to different surfaces. The anchor is the sample that best matches the
     height we ask about (close by, close to refY); only samples that can be on the
     same surface as the anchor (no steeper than ~40-50 degrees from it) are used. ]]
local function Anchor(n, distWeight)
    local anchor, best = 1, HUGE
    for k = 1, n do
        local score = abs(SY[k]) + distWeight * sqrt(SX[k] * SX[k] + SZ[k] * SZ[k])
        if score < best then best, anchor = score, k end
    end
    return SX[anchor], SZ[anchor], SY[anchor]
end

-- can a sample dy metres above/below the anchor, da metres away from it, be on the same
-- surface? Steep (~40 degrees) close by, gentle (~14 degrees) further out.
local function SameSurface(dy, da)
    return abs(dy) <= 1.0 + 0.8 * min(da, 2.5) + 0.25 * max(0, da - 2.5)
end

--[[ Local fit: samples within R metres, gaussian weights (sigma metres).
     Fine: R 2.5, sigma 0.9. Mid (gaps, e.g. between jump landings): R 5, sigma 2.4.
     (1.9.0: these numbers were tuned on 86,000 points of ground walked in game, by hiding
     part of them and checking the heights worked out there.) ]]
local function FitLocal(x, z, refY, b0, c0, R, sigma)
    -- the cells within R, block by block (a lookup per cell was half of the cost)
    local x0, x1 = floor(x / CELL - R), floor(x / CELL + R)
    local z0, z1 = floor(z / CELL - R), floor(z / CELL + R)
    local R2, k2 = R * R, 0.5 / (sigma * sigma)
    local n = 0
    for bx = floor(x0 / BLOCK), floor(x1 / BLOCK) do
        local cx = bx * BLOCK
        local i0, i1 = max(x0 - cx, 0), min(x1 - cx, BLOCK - 1)
        for bz = floor(z0 / BLOCK), floor(z1 / BLOCK) do
            local b = GetBlock(bx, bz, false)
            if b then
                local cells, cz = b.cells, bz * BLOCK
                for row = max(z0 - cz, 0) * BLOCK, min(z1 - cz, BLOCK - 1) * BLOCK, BLOCK do
                    for li = row + i0, row + i1 do
                        local cell = cells[li]
                        local L = cell and cell[1]
                        if L then
                            if cell[2] then L = PickLevel(cell, refY) end
                            local dx, dz = (L[1] - x) * 0.01, (L[2] - z) * 0.01
                            local d2 = dx * dx + dz * dz
                            if d2 < R2 then
                                local w = L[4] * 0.5
                                n = n + 1
                                SX[n], SZ[n], SY[n] = dx, dz, (L[3] - refY) * 0.01
                                SW[n] = (w < 1 and w or 1) * exp(-d2 * k2)
                            end
                        end
                    end
                end
            end
        end
    end
    if n == 0 then return nil end
    local ax, az, ay = Anchor(n, 0.5)
    local sw, sx, sz, sxx, sxz, szz, sy, sxy, szy = 0, 0, 0, 0, 0, 0, 0, 0, 0
    local ymin, ymax = HUGE, -HUGE
    for k = 1, n do
        local dx, dz, yy = SX[k], SZ[k], SY[k]
        local ex, ez = dx - ax, dz - az
        if SameSurface(yy - ay, sqrt(ex * ex + ez * ez)) then
            local w = SW[k]
            sw = sw + w; sx = sx + w * dx; sz = sz + w * dz
            sxx = sxx + w * dx * dx; sxz = sxz + w * dx * dz; szz = szz + w * dz * dz
            sy = sy + w * yy; sxy = sxy + w * dx * yy; szy = szy + w * dz * yy
            if yy < ymin then ymin = yy end
            if yy > ymax then ymax = yy end
        end
    end
    if sw < 0.15 then return nil end
    local lam = 0.1 * sw * sigma * sigma
    local h = Solve3(sw, sx, sz, sxx, sxz, szz, sy, sxy + lam * (b0 or 0), szy + lam * (c0 or 0), lam)
    h = max(ymin - 1.5, min(ymax + 1.5, h))
    --[[ weak: the samples can't tell the slope in some direction (narrow spread, e.g. one
         walked line) and lie off to the side, so the expected slope (b0, c0) matters ]]
    local mx, mz = sx / sw, sz / sw
    local cxx, czz, cxz = sxx / sw - mx * mx, szz / sw - mz * mz, sxz / sw - mx * mz
    local half = (cxx - czz) * 0.5
    local spread = (cxx + czz) * 0.5 - sqrt(half * half + cxz * cxz)
    local weak = spread < 0.2 and mx * mx + mz * mz > 0.0625
    return refY + h * 100, weak
end

-- a few of a block's cells, spread evenly over it: plenty for the wide fits, which look at
-- 25 blocks (1.9.0: they used to read every cell). Picked again once the block has filled up more.
local THIN = 5
local function ThinCells(b)
    if not b.thin or b.count > b.thinAt * 1.3 then
        local list, n = {}, 0
        for li = 0, BLOCK * BLOCK - 1 do
            local cell = b.cells[li]
            if cell and cell[1] then n = n + 1; list[n] = cell end
        end
        local keep = min(n, THIN)
        for k = 1, keep do list[k] = list[floor((k - 0.5) * n / keep) + 1] end
        for k = keep + 1, n do list[k] = nil end
        b.thin, b.thinAt, b.thinW = list, b.count, keep > 0 and n / keep or 0
    end
    return b.thin, b.thinW -- each stands for thinW cells
end

-- Coarse fit for thin data: samples within 16 m, sigma 2.5 m, slopes extrapolated
-- (gently limited) from what is known around.
local function FitCoarse(x, z, refY)
    local bx0, bz0 = floor(floor(x / CELL) / BLOCK), floor(floor(z / CELL) / BLOCK)
    local n = 0
    for bx = bx0 - 2, bx0 + 2 do
        for bz = bz0 - 2, bz0 + 2 do
            local b = GetBlock(bx, bz, false)
            if b then
                local thin, share = ThinCells(b)
                for k = 1, #thin do
                    local cell = thin[k]
                    if cell[1] then
                        local L = PickLevel(cell, refY)
                        local dx, dz = (L[1] - x) * 0.01, (L[2] - z) * 0.01
                        local d2 = dx * dx + dz * dz
                        if d2 < 256 then
                            n = n + 1
                            SX[n], SZ[n], SY[n] = dx, dz, (L[3] - refY) * 0.01
                            SW[n] = share * min(1, L[4] * 0.5) * exp(-d2 * 0.08)
                        end
                    end
                end
            end
        end
    end
    if n < 3 then return nil end
    --[[ Stay on the anchor's surface:
         pass 1: the surface right around the anchor (within 6 m, no steeper than ~40°)
         pass 2: everything that lies near that local plane extended outwards
         pass 3: the same, samples far off the pass-2 plane count much less
         so another floor (a bridge seen from the road) never bends the result. ]]
    local ax, az, ay = Anchor(n, 0.3)
    local h, b, c = ay, 0, 0
    local h1, b1, c1 = ay, 0, 0
    local ymin, ymax, nearest, count, sw
    for pass = 1, 3 do
        local sx, sz, sxx, sxz, szz, sy, sxy, szy = 0, 0, 0, 0, 0, 0, 0, 0
        sw, ymin, ymax, nearest, count = 0, HUGE, -HUGE, HUGE, 0
        for k = 1, n do
            local dx, dz, yy = SX[k], SZ[k], SY[k]
            local ex, ez = dx - ax, dz - az
            local da = sqrt(ex * ex + ez * ez)
            local keep
            if pass == 1 then
                keep = da <= 6 and SameSurface(yy - ay, da)
            else
                keep = abs(yy - (h1 + b1 * dx + c1 * dz)) <= 1.0 + 0.3 * da
            end
            if keep then
                local w = SW[k]
                if pass == 3 then
                    local r = yy - (h + b * dx + c * dz)
                    w = w / (1 + r * r)
                end
                sw = sw + w; sx = sx + w * dx; sz = sz + w * dz
                sxx = sxx + w * dx * dx; sxz = sxz + w * dx * dz; szz = szz + w * dz * dz
                sy = sy + w * yy; sxy = sxy + w * dx * yy; szy = szy + w * dz * yy
                if yy < ymin then ymin = yy end
                if yy > ymax then ymax = yy end
                local d2 = dx * dx + dz * dz
                if d2 < nearest then nearest = d2 end
                count = count + 1
            end
        end
        if pass == 1 then
            -- too little around the anchor: start from a flat floor at its height
            if count >= 3 and sw > 0 then
                h1, b1, c1 = Solve3(sw, sx, sz, sxx, sxz, szz, sy, sxy, szy, 0.3 * sw)
                h, b, c = h1, b1, c1
            end
        else
            if count < 3 or sw <= 0 then return nil end
            h, b, c = Solve3(sw, sx, sz, sxx, sxz, szz, sy, sxy, szy, 0.3 * sw)
        end
    end
    local margin = 1.5 + 0.45 * sqrt(nearest)
    h = max(ymin - margin, min(ymax + margin, h))
    -- slopes steeper than ~55 degrees are noise
    b, c = max(-1.5, min(1.5, b)), max(-1.5, min(1.5, c))
    return refY + h * 100, b, c
end

local function Stamp()
    local f = GetFrameTimeMilliseconds()
    if f ~= frameStamp then
        frameStamp = f
        budget = FRAME_BUDGET
    end
    return f
end

local function CacheSlot(cache, bucket, ix)
    local cb = cache[bucket]
    if not cb then cb = {}; cache[bucket] = cb end
    local col = cb[ix]
    if not col then col = {}; cb[ix] = col end
    return col
end

-- coarse node: { height or false, rev, time, slope x, slope z }
-- (refreshed now and then even if its own block didn't change: it looks 16 m around)
local function CoarseNode(ix, iz, bucket, now)
    local col = CacheSlot(coarseCache, bucket, ix)
    local node = col[iz]
    local age = node and now - node[3]
    if node and (age < COARSE_MIN_MS or budget <= 0) then return node end
    local rev = GetNRev(floor(floor(ix * COARSE / CELL) / BLOCK), floor(floor(iz * COARSE / CELL) / BLOCK))
    if node then
        if node[2] == rev and age < COARSE_MAX_MS then return node end
    else
        node = {}
        col[iz] = node
        T.stats.coarseNodes = T.stats.coarseNodes + 1
    end
    budget = budget - COARSE_COST
    T.stats.coarseFits = T.stats.coarseFits + 1
    local h, b, c = FitCoarse(ix * COARSE, iz * COARSE, bucket * BUCKET + BUCKET * 0.5)
    node[1], node[2], node[3], node[4], node[5] = h or false, rev, now, b or 0, c or 0
    return node
end

-- wide-area height and slope at x, z (bilinear over the 4 m lattice), or nil
local function CoarseSample(x, z, bucket, now)
    local fx, fz = x / COARSE, z / COARSE
    local ix, iz = floor(fx), floor(fz)
    local tx, tz = fx - ix, fz - iz
    local n00 = CoarseNode(ix, iz, bucket, now)
    local n10 = CoarseNode(ix + 1, iz, bucket, now)
    local n01 = CoarseNode(ix, iz + 1, bucket, now)
    local n11 = CoarseNode(ix + 1, iz + 1, bucket, now)
    local w00, w10, w01, w11 = (1 - tx) * (1 - tz), tx * (1 - tz), (1 - tx) * tz, tx * tz
    local sw, sh, sb, sc = 0, 0, 0, 0
    if n00[1] then sw, sh, sb, sc = sw + w00, sh + w00 * n00[1], sb + w00 * n00[4], sc + w00 * n00[5] end
    if n10[1] then sw, sh, sb, sc = sw + w10, sh + w10 * n10[1], sb + w10 * n10[4], sc + w10 * n10[5] end
    if n01[1] then sw, sh, sb, sc = sw + w01, sh + w01 * n01[1], sb + w01 * n01[4], sc + w01 * n01[5] end
    if n11[1] then sw, sh, sb, sc = sw + w11, sh + w11 * n11[1], sb + w11 * n11[4], sc + w11 * n11[5] end
    if sw <= 1e-6 then
        -- right at the edge of the known area: any corner with data
        local s, n, bb, cc = 0, 0, 0, 0
        if n00[1] then s, n, bb, cc = s + n00[1], n + 1, bb + n00[4], cc + n00[5] end
        if n10[1] then s, n, bb, cc = s + n10[1], n + 1, bb + n10[4], cc + n10[5] end
        if n01[1] then s, n, bb, cc = s + n01[1], n + 1, bb + n01[4], cc + n01[5] end
        if n11[1] then s, n, bb, cc = s + n11[1], n + 1, bb + n11[4], cc + n11[5] end
        if n == 0 then return nil end
        return s / n, bb / n, cc / n
    end
    return sh / sw, sb / sw, sc / sw
end

-- fine node: { height or false, rev, time, sparse (filled in from far away) }
local function FineNode(ix, iz, bucket, now)
    local col = CacheSlot(fineCache, bucket, ix)
    local node = col[iz]
    local age = node and now - node[3]
    if node and (age < REFIT_MS or budget <= 0) then return node[1] or nil end
    local rev = GetNRev(floor(floor(ix * FINE / CELL) / BLOCK), floor(floor(iz * FINE / CELL) / BLOCK))
    if node then
        if node[2] == rev and (not node[4] or age < SPARSE_MS) then return node[1] or nil end
    else
        node = {}
        col[iz] = node
        T.stats.fineNodes = T.stats.fineNodes + 1
    end
    budget = budget - 1
    T.stats.fits = T.stats.fits + 1
    local x, z = ix * FINE, iz * FINE
    local ref = bucket * BUCKET + BUCKET * 0.5
    -- the wide-area fit is the expensive part: only when the samples close by need it
    local h, weak = FitLocal(x, z, ref, nil, nil, 2.5, 0.9)
    local sparse = false
    if weak then
        local _, bc, cc = CoarseSample(x, z, bucket, now)
        if bc then h = FitLocal(x, z, ref, bc, cc, 2.5, 0.9) end
    elseif not h then
        -- nothing close: a wider look (gaps between jump landings), then the coarse fit
        local hc, bc, cc = CoarseSample(x, z, bucket, now)
        h = FitLocal(x, z, ref, bc, cc, 5, 2.4) or hc
        sparse = true
    end
    node[1], node[2], node[3], node[4] = h or false, rev, now, sparse
    return h
end

--[[ Ground height (world cm) at x, z, or nil if nothing is known around.
     refY: a height near the answer (your feet, the marker's centre). Only used to
     choose between stacked floors (bridge vs. the road under it). ]]
function T.Height(x, z, refY)
    if not zoneId then return nil end
    local now = Stamp()
    local bucket = floor((refY or T.lastGroundY or 0) / BUCKET)
    local fx, fz = x / FINE, z / FINE
    local ix, iz = floor(fx), floor(fz)
    local tx, tz = fx - ix, fz - iz
    local h00 = FineNode(ix, iz, bucket, now)
    local h10 = FineNode(ix + 1, iz, bucket, now)
    local h01 = FineNode(ix, iz + 1, bucket, now)
    local h11 = FineNode(ix + 1, iz + 1, bucket, now)
    if not (h00 or h10 or h01 or h11) then return nil end
    -- the node closest to refY decides the floor; nodes 2+ m off it (the other side of
    -- a bridge edge) or unknown take its height instead of blending floors together
    local ref = refY or T.lastGroundY or 0
    local a, bd = nil, HUGE
    if h00 and abs(h00 - ref) < bd then a, bd = h00, abs(h00 - ref) end
    if h10 and abs(h10 - ref) < bd then a, bd = h10, abs(h10 - ref) end
    if h01 and abs(h01 - ref) < bd then a, bd = h01, abs(h01 - ref) end
    if h11 and abs(h11 - ref) < bd then a, bd = h11, abs(h11 - ref) end
    if not h00 or abs(h00 - a) > 200 then h00 = a end
    if not h10 or abs(h10 - a) > 200 then h10 = a end
    if not h01 or abs(h01 - a) > 200 then h01 = a end
    if not h11 or abs(h11 - a) > 200 then h11 = a end
    return (h00 + (h10 - h00) * tx) * (1 - tz) + (h01 + (h11 - h01) * tx) * tz
end

-- has anyone stood at about height y (within tol cm) at x, z or in the cells around it?
function T.HasFloor(x, z, y, tol)
    local ix, iz = floor(x / CELL), floor(z / CELL)
    for i = ix - 1, ix + 1 do
        for j = iz - 1, iz + 1 do
            local cell = GetCell(i, j)
            if cell and cell[1] and abs(PickLevel(cell, y)[3] - y) < tol then return true end
        end
    end
    return false
end

--[[ First point where a ray meets the learned ground.
     ox, oy, oz: start (world cm); dx, dy, dz: unit direction; t0..t1: metres along the ray.
     refY: the ground at the start. From there each height is looked up near the one before it, so the ray
     follows the slope you stand on instead of picking floors by your own height (1.9.0); unknown ground
     goes on level. Returns x, y, z (cm) or nil. ]]
function T.Raycast(ox, oy, oz, dx, dy, dz, t0, t1, refY)
    local step = RAY_STEP -- the crossing is then narrowed down to millimetres
    local t = t0
    local prevAbove, prevT = nil, t0
    local Height = T.Height
    while t <= t1 do
        local px, py, pz = ox + dx * t * 100, oy + dy * t * 100, oz + dz * t * 100
        local h = Height(px, pz, refY) or refY
        refY = h
        local above = py > h
        if prevAbove and not above then
            local lo, hi = prevT, t
            for _ = 1, 10 do
                local mid = (lo + hi) * 0.5
                local mx, my, mz = ox + dx * mid * 100, oy + dy * mid * 100, oz + dz * mid * 100
                if my > (Height(mx, mz, refY) or refY) then lo = mid else hi = mid end
            end
            local hx, hz = ox + dx * hi * 100, oz + dz * hi * 100
            return hx, Height(hx, hz, refY) or refY, hz
        end
        prevAbove, prevT = above, t
        t = t + step
    end
    return nil
end

------------------------------------------------------------------------
-- Your own footing
------------------------------------------------------------------------
local function Airborne(tag)
    return IsUnitInAir(tag) or IsUnitFalling(tag)
end

--[[ Where you stand: x, groundY, z, grounded.
     While jumping or falling, the ground is taken from the learned terrain under
     you (or your last footing), never from your position in the air. ]]
function T.PlayerGround()
    local _, x, y, z = GetUnitRawWorldPosition("player")
    if not Airborne("player") then
        T.lastGroundY = y
        return x, y, z, true
    end
    local ref = T.lastGroundY or y
    local h = T.Height(x, z, ref)
    return x, min(h or ref, y), z, false
end

------------------------------------------------------------------------
-- Sampling (every 100 ms)
------------------------------------------------------------------------
local function SampleUnit(tag, trust, px, pz)
    if not DoesUnitExist(tag) then return end
    local zid, x, y, z = GetUnitRawWorldPosition(tag)
    if zid ~= zoneId or (x == 0 and z == 0) then return end
    if px and (x - px) * (x - px) + (z - pz) * (z - pz) > GROUP_MAX_DIST2 then return end
    if Airborne(tag) or IsUnitSwimming(tag) then return end
    T.AddSample(x, y, z, trust, false)
end

local DOT_FILE = "GroundHealMarkers/textures/circle_fill.dds"
local dots = {}

local function HideDots(from)
    for k = #dots, from, -1 do
        GHM.Mesh.ReleaseTex(dots[k])
        dots[k] = nil
    end
end

-- /ghm dots: shows every learned ground point within ~14 m (white = solid, green tint = few samples,
-- yellow = cell with more than one floor)
function T.UpdatePoints()
    if not T.showPoints or not zoneId or not GHM.Mesh then
        HideDots(1)
        return
    end
    local _, px, py, pz = GetUnitRawWorldPosition("player")
    local pix, piz = floor(px / CELL), floor(pz / CELL)
    local n = 0
    for ix = pix - 14, pix + 14 do
        for iz = piz - 14, piz + 14 do
            local cell = GetCell(ix, iz)
            if cell then
                for k = 1, #cell do
                    local L = cell[k]
                    if n < 700 and abs(L[3] - py) < 1500 then
                        n = n + 1
                        local c = dots[n]
                        if not c then
                            c = GHM.Mesh.AcquireTex(DOT_FILE)
                            dots[n] = c
                        end
                        local ox, oy, oz = WorldPositionToGuiRender3DPosition(L[1], L[3] + 4, L[2])
                        GHM.Mesh.PlaceFlat(c, ox, oy, oz, 0.2, 0)
                        local trust = min(1, L[4] / 2)
                        if #cell > 1 then
                            c:SetColor(1, 0.8, 0.1, 0.95)
                        else
                            c:SetColor(1 - 0.6 * (1 - trust), 1, 1 - 0.6 * (1 - trust), 0.55 + 0.45 * trust)
                        end
                    end
                end
            end
        end
    end
    HideDots(n + 1)
end

function T.Tick()
    -- always on: the jump and aiming fixes need the learned ground
    if not zoneId or not sv or not sv.enabled then return end
    tickCount = tickCount + 1
    local _, x, y, z = GetUnitRawWorldPosition("player")
    if not Airborne("player") then
        T.lastGroundY = y
        if learnHere and not IsUnitSwimming("player") and not IsMounted() then
            T.AddSample(x, y, z, TRUST_PLAYER, true)
        end
    end
    if learnHere and sv.terrainFromGroup and IsUnitGrouped("player") then
        -- lite mode: each member every 4th tick, a quarter of the group per tick
        local slot = tickCount % groupEvery
        for i = 1, GetGroupSize() do
            if i % groupEvery == slot then
                local tag = GetGroupUnitTagByIndex(i)
                if tag and not AreUnitsEqual(tag, "player") then
                    SampleUnit(tag, TRUST_GROUP, x, z)
                end
            end
        end
    end

    -- write changed ground into the saved variables a little at a time (4 blocks a second)
    if tickCount % 5 == 0 then
        T.SaveDirty(2)
        T.UpdatePoints()
    end

    local now = GetGameTimeMilliseconds()
    if now - T.stats.rateT >= 2000 then
        T.stats.rate = (T.stats.samples - T.stats.rateSamples) * 1000 / max(1, now - T.stats.rateT)
        T.stats.rateSamples, T.stats.rateT = T.stats.samples, now
    end
end

------------------------------------------------------------------------
-- Saving (SavedVariables, per zone; strings like "li:ox:oz:y:w;...")
------------------------------------------------------------------------
local function SaveBlock(b)
    b.dirty = false
    dirtyBlocks[b] = nil
    if not persist or not sv.terrainSave then return end
    local key = b.bx .. "," .. b.bz
    if persist.b[key] == nil and (persist.c or 0) >= T.ZoneCap() then return end

    local parts, count = {}, 0
    for li, cell in pairs(b.cells) do
        local cix = b.bx * BLOCK + li % BLOCK
        local ciz = b.bz * BLOCK + floor(li / BLOCK)
        for k = 1, #cell do
            local L = cell[k]
            if L[4] >= SAVE_MIN_WEIGHT then
                local ox = max(0, min(99, floor(L[1] - cix * CELL + 0.5)))
                local oz = max(0, min(99, floor(L[2] - ciz * CELL + 0.5)))
                count = count + 1
                parts[count] = li .. ":" .. ox .. ":" .. oz .. ":" .. floor(L[3] + 0.5) .. ":" .. floor(L[4] * 10 + 0.5)
            end
        end
    end

    local chunks, cur, curLen = {}, {}, 0
    for i = 1, count do
        local s = parts[i]
        if curLen + #s + 1 > CHUNK_CHARS and #cur > 0 then
            chunks[#chunks + 1] = table.concat(cur, ";")
            cur, curLen = {}, 0
        end
        cur[#cur + 1] = s
        curLen = curLen + #s + 1
    end
    if #cur > 0 then chunks[#chunks + 1] = table.concat(cur, ";") end

    persist.c = max(0, (persist.c or 0) - (b.savedCount or 0) + count)
    b.savedCount = count
    if count == 0 then
        persist.b[key] = nil
    elseif #chunks == 1 then
        persist.b[key] = chunks[1]
    else
        persist.b[key] = chunks
    end
    persist.t = GetTimeStamp()
end

function T.SaveDirty(maxBlocks)
    local n = 0
    for b in pairs(dirtyBlocks) do
        SaveBlock(b)
        n = n + 1
        if n >= maxBlocks then return end
    end
end

------------------------------------------------------------------------
-- Memory limits (1.6.7: set in the Memory section, sv.terrainMaxMB)
------------------------------------------------------------------------
function T.MaxBytes()
    return max(1, tonumber(sv and sv.terrainMaxMB) or 5) * 1000000
end

-- saved points one zone may hold: 40% of the limit, at least 40,000 (~0.9 MB)
function T.ZoneCap()
    return max(MIN_ZONE_CAP, floor(T.MaxBytes() * 0.4 / BYTES_PER_POINT))
end

-- about how many bytes a saved zone takes in the SavedVariables file
local function ZoneBytes(zone)
    local n = 60
    for key, v in pairs(zone.b) do
        if type(v) == "string" then
            n = n + #v + #key + 16
        elseif type(v) == "table" then
            n = n + #key + 16
            for _, s in ipairs(v) do n = n + #tostring(s) + 12 end
        end
    end
    return n
end

-- keep the saved data under the limit: drop the zones you haven't visited longest
-- (runs at login / reload; the zone you are in is never dropped)
function T.PruneSaved()
    local total, list = 0, {}
    for key, zone in pairs(sv.terrain) do
        if type(zone) ~= "table" or type(zone.b) ~= "table" then
            sv.terrain[key] = nil
        else
            local bytes = ZoneBytes(zone)
            total = total + bytes
            list[#list + 1] = { key = key, t = zone.t or 0, bytes = bytes }
        end
    end
    local cap = T.MaxBytes()
    if total <= cap then return 0 end
    table.sort(list, function(a, b) return a.t < b.t end)
    local dropped = 0
    for _, z in ipairs(list) do
        if total <= cap * 0.8 then break end
        if z.key ~= tostring(zoneId) then
            sv.terrain[z.key] = nil
            total = total - z.bytes
            dropped = dropped + 1
        end
    end
    return dropped
end

-- the numbers the Memory section shows
local KINDS = { "overland", "delve", "dungeon", "trial", "arena" }
function T.GetMemoryStats()
    if not sv then return nil end -- saved data not loaded yet
    local by = {}
    for _, k in ipairs(KINDS) do by[k] = { bytes = 0, zones = 0, points = 0 } end
    by.unsorted = { bytes = 0, zones = 0, points = 0 }
    local total = 0
    for _, zone in pairs(sv.terrain) do
        if type(zone) == "table" and type(zone.b) == "table" then
            local e = by[zone.k] or by.unsorted
            local bytes = ZoneBytes(zone)
            e.bytes, e.zones, e.points = e.bytes + bytes, e.zones + 1, e.points + (zone.c or 0)
            total = total + bytes
        end
    end
    local here = zoneId and sv.terrain[tostring(zoneId)]
    return {
        by = by, total = total, limit = T.MaxBytes(), zoneCap = T.ZoneCap(),
        kind = zoneKind, learning = learnHere and zoneId ~= nil, saving = persist ~= nil,
        hereBytes = (type(here) == "table" and type(here.b) == "table") and ZoneBytes(here) or 0,
        herePoints = type(here) == "table" and here.c or 0,
        inMemory = levelCount,
    }
end

------------------------------------------------------------------------
-- Zone handling
------------------------------------------------------------------------
local function ResetMemory()
    HideDots(1)
    blocks, nrev, fineCache, coarseCache, dirtyBlocks = {}, {}, {}, {}, {}
    levelCount = 0
    T.stats.fineNodes, T.stats.coarseNodes = 0, 0
end

local function OpenZone(zid)
    zoneId = (zid and zid ~= 0) and zid or nil
    persist = nil
    zoneKind = zoneId and GHM.ZoneKind and GHM.ZoneKind(zoneId) or "overland"
    local instance = zoneKind == "dungeon" or zoneKind == "trial" or zoneKind == "arena"
    learnHere = zoneKind ~= "house" and (instance or not (GHM.LearnOnlyInInstances and GHM.LearnOnlyInInstances()))
    if zoneId and sv.terrainSave and zoneKind ~= "house" then
        local key = tostring(zoneId)
        persist = sv.terrain[key]
        if type(persist) ~= "table" or type(persist.b) ~= "table" then
            persist = nil
            -- a new zone only gets a saved entry when ground is learned there
            if learnHere then
                persist = { b = {}, c = 0 }
                sv.terrain[key] = persist
            end
        end
        if persist then
            persist.t = GetTimeStamp()
            persist.k = zoneKind -- sorts it in the Memory section
        end
    end
end

function T.Init(savedVars)
    sv = savedVars
    if type(sv.terrain) ~= "table" then sv.terrain = {} end
    T.PruneSaved()
end

function T.OnPlayerActivated()
    T.SaveDirty(HUGE)
    ResetMemory()
    local zid, _, y = GetUnitRawWorldPosition("player")
    T.lastGroundY = y
    OpenZone(zid)
end

function T.OnPlayerDeactivated()
    T.SaveDirty(HUGE)
end

function T.ForgetZone()
    if zoneId then sv.terrain[tostring(zoneId)] = nil end
    dirtyBlocks = {}
    ResetMemory()
    OpenZone(zoneId)
end

function T.ForgetAll()
    sv.terrain = {}
    dirtyBlocks = {}
    ResetMemory()
    OpenZone(zoneId)
end

-- saving or "Only learn in group instances" switched in the settings
function T.RefreshSaving()
    T.SaveDirty(HUGE)
    OpenZone(zoneId)
end

function T.GetStats()
    local zones, total = 0, 0
    for _, zone in pairs(sv.terrain) do
        zones = zones + 1
        total = total + (zone.c or 0)
    end
    return {
        zone = zoneId,
        levels = levelCount,
        saved = persist and persist.c or 0,
        saving = persist ~= nil,
        savedZones = zones,
        savedTotal = total,
        rate = T.stats.rate,
        fineNodes = T.stats.fineNodes,
        coarseNodes = T.stats.coarseNodes,
    }
end

-- number of learned ground points within r metres of (x, z)
function T.CountNear(x, z, r)
    local n = 0
    local cr = floor(r)
    local ix0, iz0 = floor(x / CELL), floor(z / CELL)
    for ix = ix0 - cr, ix0 + cr do
        for iz = iz0 - cr, iz0 + cr do
            local cell = GetCell(ix, iz)
            if cell then n = n + #cell end
        end
    end
    return n
end
