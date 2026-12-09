-- Cheapest-path planner shared by both addons. Pure Lua: no game API, so tests/run.py can load it
-- into a bare Lua 5.1 runtime.
--
-- input = {
--   currentRank, currentXP,            -- skill line rank and cumulative XP
--   maxRank,                           -- 50
--   rankStartXP = { [r] = xp },        -- cumulative XP at which rank r starts, r = 1..maxRank
--   passives = { {                     -- skill passives that gate better crafts
--       key, name,
--       purchased,                     -- ranks bought so far (0 if none)
--       level,                         -- effective level the game reports (may exceed purchased: auto-grant)
--       ranks = { [k] = { lineRank, cost } },
--   } },
--   pointsAvailable,
--   candidates = { {                   -- one craft option
--       key, label,
--       xp, xpSource,                  -- XP per craft and "measured" | "saved" | "estimate"
--       ingredients = { { id, qty } },
--       requires = { [passiveKey] = minLevel },
--       oneOff = { id, cost, label },  -- optional: bought once before first use (e.g. a recipe)
--       bonuses = { { key, xp } },     -- optional: extra XP earned once per key, on the first craft
--                                      -- of a candidate listing it; a key earned by an earlier step
--                                      -- earns nothing again (alchemy: each reagent trait a pair
--                                      -- would teach, keyed "reagent:trait")
--       preference,                    -- optional tie-break, lower wins
--   } },
--   prices = { [itemId] = gold | nil },
--   owned  = { [itemId] = count },
--   ownedValue,                        -- 0..1: what an owned unit is worth relative to its market price
-- }
--
-- Returns a plan: { segments, shopping, oneOffs, totals, points, warnings, complete, estimated }.

local NS = TrainerCore_Target
NS.Planner = NS.Planner or {}
local Planner = NS.Planner

local EPS = 1e-9
local MAX_PASSES = 4
local MAX_STEPS_PER_SEGMENT = 50

local function ceil(x) return math.ceil(x - EPS) end

-- Line ranks at which a not-yet-bought passive rank unlocks, after the current rank and before max.
local function collectBreakpoints(input)
    local set, list = {}, {}
    for _, passive in ipairs(input.passives or {}) do
        for k, rankInfo in pairs(passive.ranks or {}) do
            local lr = rankInfo.lineRank
            if k > (passive.purchased or 0) and lr and lr > input.currentRank and lr < input.maxRank and not set[lr] then
                set[lr] = true
                list[#list + 1] = lr
            end
        end
    end
    table.sort(list)
    return list
end

local function eligible(candidate, levels)
    for key, minLevel in pairs(candidate.requires or {}) do
        if (levels[key] or 0) < minLevel then return false end
    end
    return true
end

-- Cost of `crafts` crafts of a candidate given the remaining stock. Returns nil if a unit must be
-- bought but has no price.
local function costOf(candidate, crafts, ctx)
    local gold, value, unpricedOwned = 0, 0, false
    for _, ing in ipairs(candidate.ingredients) do
        local need = ing.qty * crafts
        local stock = ctx.stock[ing.id] or 0
        local fromStock = math.min(need, stock)
        local buy = need - fromStock
        local price = ctx.prices[ing.id]
        if price == nil then
            if buy > 0 then return nil end
            if fromStock > 0 then unpricedOwned = true end
        else
            gold = gold + buy * price
            value = value + fromStock * price
        end
    end
    return gold, value, unpricedOwned
end

-- How many crafts the current stock alone supports.
local function stockCrafts(candidate, ctx)
    local n = math.huge
    for _, ing in ipairs(candidate.ingredients) do
        n = math.min(n, math.floor((ctx.stock[ing.id] or 0) / ing.qty))
    end
    if n == math.huge then n = 0 end
    return n
end

-- The once-only bonus XP a candidate would still earn: its keys not earned yet.
local function bonusOf(candidate, ctx)
    local xp = 0
    for _, b in ipairs(candidate.bonuses or {}) do
        if not ctx.bonusTaken[b.key] then xp = xp + (b.xp or 0) end
    end
    return xp
end

local function evaluate(candidate, crafts, segXP, ctx, coverage)
    local gold, value, unpricedOwned = costOf(candidate, crafts, ctx)
    if gold == nil then return nil end
    local oneOffShare, oneOffCost = 0, 0
    local oneOff = candidate.oneOff
    if oneOff and not ctx.acquired[oneOff.id] then
        if oneOff.cost == nil then return nil end
        oneOffCost = oneOff.cost
        local cover = coverage[candidate.key] or ctx.remainingXP
        local share = cover > 0 and math.min(1, segXP / cover) or 1
        oneOffShare = oneOff.cost * share
    end
    local bonusXp = bonusOf(candidate, ctx)
    local xp = crafts * candidate.xp + bonusXp
    local score = (gold + value * ctx.ownedValue + oneOffShare) / xp
    return {
        candidate = candidate, crafts = crafts, xp = xp, gold = gold + oneOffCost, ingredientGold = gold,
        value = value, oneOffCost = oneOffCost, score = score, unpricedOwned = unpricedOwned, bonusXp = bonusXp,
    }
end

local function better(a, b)
    if b == nil then return true end
    if a.score < b.score - EPS then return true end
    if a.score > b.score + EPS then return false end
    -- Ties: finish the segment rather than take a stock-only step, avoid one-off purchases,
    -- then honour the candidate's own preference, then a stable key order.
    if a.fullSegment ~= b.fullSegment then return a.fullSegment end
    if (a.oneOffCost > 0) ~= (b.oneOffCost > 0) then return a.oneOffCost == 0 end
    local pa, pb = a.candidate.preference or 0, b.candidate.preference or 0
    if pa ~= pb then return pa < pb end
    return tostring(a.candidate.key) < tostring(b.candidate.key)
end

local function applyStep(step, ctx, shopping)
    for _, ing in ipairs(step.candidate.ingredients) do
        local need = ing.qty * step.crafts
        local stock = ctx.stock[ing.id] or 0
        local fromStock = math.min(need, stock)
        ctx.stock[ing.id] = stock - fromStock
        local entry = shopping[ing.id]
        if not entry then
            entry = { id = ing.id, buy = 0, owned = 0, price = ctx.prices[ing.id] }
            shopping[ing.id] = entry
        end
        entry.owned = entry.owned + fromStock
        entry.buy = entry.buy + (need - fromStock)
    end
    for _, b in ipairs(step.candidate.bonuses or {}) do ctx.bonusTaken[b.key] = true end
    local oneOff = step.candidate.oneOff
    if oneOff and not ctx.acquired[oneOff.id] then
        ctx.acquired[oneOff.id] = true
        ctx.oneOffs[#ctx.oneOffs + 1] = { id = oneOff.id, cost = oneOff.cost, label = oneOff.label, source = oneOff.source, key = step.candidate.key }
    end
end

local function runPass(input, coverage)
    local maxRank = input.maxRank
    local ctx = {
        stock = {}, prices = input.prices or {}, acquired = {}, oneOffs = {}, bonusTaken = {},
        ownedValue = input.ownedValue or 1,
    }
    for id, n in pairs(input.owned or {}) do ctx.stock[id] = n end
    for _, id in ipairs(input.alreadyAcquired or {}) do ctx.acquired[id] = true end

    local levels, nextRank = {}, {}
    for _, p in ipairs(input.passives or {}) do
        levels[p.key] = math.max(p.level or 0, p.purchased or 0)
        nextRank[p.key] = (p.purchased or 0) + 1
    end

    local plan = {
        segments = {}, shopping = {}, oneOffs = ctx.oneOffs, warnings = {},
        totals = { gold = 0, value = 0, crafts = 0, xp = 0, oneOffGold = 0 },
        points = { needed = 0, available = input.pointsAvailable or 0, short = 0 },
        complete = false, estimated = 0,
    }
    local pointsLeft = input.pointsAvailable or 0
    local xpNow = input.currentXP
    local finalXP = input.rankStartXP[maxRank]

    if input.currentRank >= maxRank or (finalXP and xpNow >= finalXP) then
        plan.complete = true
        return plan, 0
    end
    if not finalXP then
        plan.warnings[#plan.warnings + 1] = "XP needed for the last rank is unknown."
        return plan, math.huge
    end

    local breakpoints = collectBreakpoints(input)
    local starts = { input.currentRank }
    for _, lr in ipairs(breakpoints) do starts[#starts + 1] = lr end

    local used = {}
    for i, startRank in ipairs(starts) do
        local endRank = starts[i + 1] or maxRank
        local segment = { fromRank = startRank, toRank = endRank, buys = {}, steps = {}, xp = 0, gold = 0, value = 0 }

        -- Spend points on every passive rank that unlocks by the start of this segment. Ranks no
        -- planned craft ends up needing are dropped afterwards (pruneBuys).
        for _, p in ipairs(input.passives or {}) do
            while true do
                local k = nextRank[p.key]
                local info = p.ranks and p.ranks[k]
                if not info or not info.lineRank or info.lineRank > startRank or info.lineRank >= maxRank then break end
                local cost = info.cost or 1
                plan.points.needed = plan.points.needed + cost
                local bought = pointsLeft >= cost
                if bought then
                    pointsLeft = pointsLeft - cost
                    levels[p.key] = math.max(levels[p.key] or 0, k)
                else
                    plan.points.short = plan.points.short + cost
                end
                segment.buys[#segment.buys + 1] = { passive = p.key, name = p.name, rank = k, lineRank = info.lineRank, bought = bought, cost = cost }
                nextRank[p.key] = k + 1
            end
        end

        local targetXP = input.rankStartXP[endRank]
        if not targetXP then
            plan.warnings[#plan.warnings + 1] = string.format("XP needed for rank %d is unknown.", endRank)
            return plan, math.huge
        end
        local segXP = targetXP - xpNow
        local guard = 0
        while segXP > EPS do
            guard = guard + 1
            if guard > MAX_STEPS_PER_SEGMENT then break end
            ctx.remainingXP = finalXP - xpNow
            local best
            for _, c in ipairs(input.candidates or {}) do
                if c.xp and c.xp > 0 and eligible(c, levels) then
                    -- A once-only bonus counts towards the segment: fewer crafts, at least one.
                    local full = math.max(1, ceil((segXP - bonusOf(c, ctx)) / c.xp))
                    local option = evaluate(c, full, segXP, ctx, coverage)
                    if option then
                        option.fullSegment = true
                        if better(option, best) then best = option end
                    end
                    if ctx.ownedValue < 1 then
                        local k = math.min(stockCrafts(c, ctx), full)
                        if k > 0 and k < full then
                            local partial = evaluate(c, k, k * c.xp + bonusOf(c, ctx), ctx, coverage)
                            if partial then
                                partial.fullSegment = false
                                if better(partial, best) then best = partial end
                            end
                        end
                    end
                end
            end
            if not best then
                plan.warnings[#plan.warnings + 1] = string.format(
                    "No affordable, priced craft is available between ranks %d and %d.", startRank, endRank)
                plan.segments[#plan.segments + 1] = segment
                return plan, math.huge
            end
            applyStep(best, ctx, plan.shopping)
            segment.steps[#segment.steps + 1] = best
            segment.xp = segment.xp + best.xp
            segment.gold = segment.gold + best.gold
            segment.value = segment.value + best.value
            if best.unpricedOwned then segment.unpricedOwned = true end
            if best.candidate.xpSource == "estimate" then segment.estimated = true end
            used[best.candidate.key] = (used[best.candidate.key] or 0) + best.xp
            xpNow = xpNow + best.xp
            segXP = targetXP - xpNow
            plan.totals.crafts = plan.totals.crafts + best.crafts
            plan.totals.xp = plan.totals.xp + best.xp
            plan.totals.gold = plan.totals.gold + best.gold
            plan.totals.value = plan.totals.value + best.value
            plan.totals.oneOffGold = plan.totals.oneOffGold + best.oneOffCost
        end
        if segment.estimated then plan.estimated = plan.estimated + 1 end
        plan.segments[#plan.segments + 1] = segment
    end

    plan.complete = true
    plan.used = used
    return plan, plan.totals.gold + plan.totals.value * (input.ownedValue or 1)
end

-- Highest level of each passive that some planned craft requires.
local function neededLevels(plan, need)
    need = need or {}
    for _, seg in ipairs(plan.segments) do
        for _, step in ipairs(seg.steps) do
            for key, level in pairs(step.candidate.requires or {}) do
                need[key] = math.max(need[key] or 0, level)
            end
        end
    end
    return need
end

-- Keeps only the passive ranks in `need` (a rank that unlocks nothing cheaper is a skill point
-- kept), moves each to the first segment where a planned craft needs it (a rank bought only as
-- the step to a higher one waits until that one is due), and recounts the points against what is
-- available, in order.
local function pruneBuys(plan, input, need)
    -- First segment whose crafts need each passive at each level.
    local firstUse = {}
    for i, seg in ipairs(plan.segments) do
        for _, step in ipairs(seg.steps) do
            for key, level in pairs(step.candidate.requires or {}) do
                firstUse[key] = firstUse[key] or {}
                for k = 1, level do
                    if not firstUse[key][k] then firstUse[key][k] = i end
                end
            end
        end
    end
    local moved = {}
    for i, seg in ipairs(plan.segments) do
        for _, b in ipairs(seg.buys) do
            if b.rank <= (need[b.passive] or 0) then
                local at = math.max(i, (firstUse[b.passive] and firstUse[b.passive][b.rank]) or i)
                moved[at] = moved[at] or {}
                moved[at][#moved[at] + 1] = b
            end
        end
    end
    local left, needed, short = input.pointsAvailable or 0, 0, 0
    for i, seg in ipairs(plan.segments) do
        seg.buys = moved[i] or {}
        table.sort(seg.buys, function(a, b)
            if a.passive ~= b.passive then return a.passive < b.passive end
            return a.rank < b.rank
        end)
        for _, b in ipairs(seg.buys) do
            local cost = b.cost or 1
            needed = needed + cost
            b.bought = left >= cost
            if b.bought then left = left - cost else short = short + cost end
        end
    end
    plan.points.needed, plan.points.short = needed, short
    if short > 0 then
        plan.warnings[#plan.warnings + 1] = string.format(
            "%d more skill point(s) are needed than are available; the plan uses lower tiers where points are missing.",
            short)
    end
end

local function signature(used)
    local keys = {}
    for k in pairs(used or {}) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    return table.concat(keys, "|")
end

local function bestOf(input)
    local coverage = {}
    local bestPlan, bestCost, lastSig
    for _ = 1, MAX_PASSES do
        local plan, cost = runPass(input, coverage)
        if bestPlan == nil or cost < bestCost - EPS then
            bestPlan, bestCost = plan, cost
        end
        local sig = signature(plan.used)
        if sig == lastSig then break end
        lastSig = sig
        -- Next pass: amortise one-off costs over the XP each candidate actually covered.
        coverage = {}
        for key, xp in pairs(plan.used or {}) do coverage[key] = xp end
    end
    return bestPlan
end

function Planner.Run(input)
    assert(input and input.rankStartXP and input.maxRank and input.currentRank and input.currentXP, "incomplete planner input")
    local bestPlan = bestOf(input)
    local need = neededLevels(bestPlan)
    if bestPlan.points.short > 0 then
        -- Short of points: the ranks worth buying are the ones a plan with every point would use.
        local free = {}
        for k, v in pairs(input) do free[k] = v end
        free.pointsAvailable = math.huge
        neededLevels(bestOf(free), need)
    end
    pruneBuys(bestPlan, input, need)
    -- Flatten the shopping list into a sorted array.
    local list = {}
    for _, entry in pairs(bestPlan.shopping) do list[#list + 1] = entry end
    table.sort(list, function(a, b)
        local ga, gb = a.buy * (a.price or 0), b.buy * (b.price or 0)
        if ga ~= gb then return ga > gb end
        return a.id < b.id
    end)
    bestPlan.shoppingList = list
    return bestPlan
end

-- The first thing to do from the current state: passive ranks due now, and the first craft step.
function Planner.NextAction(plan)
    local seg = plan and plan.segments and plan.segments[1]
    if not seg then return nil end
    local due = {}
    for _, b in ipairs(seg.buys) do
        if b.bought then due[#due + 1] = b end
    end
    return { buys = due, step = seg.steps[1], segment = seg }
end
