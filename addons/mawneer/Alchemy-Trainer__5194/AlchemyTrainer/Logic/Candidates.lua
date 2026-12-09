-- Builds the planner's craft options for alchemy. Pure Lua.
--
-- A craft is one solvent plus two reagents that share a trait. XP depends on the solvent (assumed;
-- the addon measures it), so for each solvent only the cheapest few pairs matter, plus pairs the
-- player already owns enough of to matter when owned items are valued below market.

local NS = TrainerCore_Target
NS.Candidates = NS.Candidates or {}
local Candidates = NS.Candidates

local PAIRS_PER_SOLVENT = 4      -- cheapest pairs kept per solvent
local OWNED_PAIRS_PER_SOLVENT = 4 -- best-stocked pairs kept per solvent

-- traitsById: { [reagentId] = { "TraitA", ... } }. Returns every pair sharing at least one trait,
-- as { a, b, shared = { trait, ... } } with a < b.
function Candidates.ValidPairs(traitsById)
    local ids = {}
    for id in pairs(traitsById) do ids[#ids + 1] = id end
    table.sort(ids)
    local sets = {}
    for _, id in ipairs(ids) do
        local s = {}
        for _, t in ipairs(traitsById[id]) do s[t] = true end
        sets[id] = s
    end
    local pairsList = {}
    for i = 1, #ids do
        for j = i + 1, #ids do
            local a, b = ids[i], ids[j]
            local shared = {}
            for _, t in ipairs(traitsById[b]) do
                if sets[a][t] then shared[#shared + 1] = t end
            end
            if #shared > 0 then
                pairsList[#pairsList + 1] = { a = a, b = b, shared = shared }
            end
        end
    end
    return pairsList
end

-- Trait discovery. A craft whose reagents share a trait the character does not know yet teaches it
-- to every reagent of the mix that has it, and gives extra XP: a flat amount per trait learned,
-- whatever the solvent (measured in game: 150 base, the same with Ichor and Grease, 2 traits +300,
-- 4 traits +600). Each reagent trait is learned once, so the planner counts each (reagent, trait)
-- once, whichever pair teaches it first.
Candidates.DISCOVERY_XP = 150 -- base XP per trait learned, before inspiration bonuses

-- Traits that take effect in a mix (shared by two or more reagents, opposite absent).
local function activeTraits(combo, traits, opposites)
    local count, has = {}, {}
    for _, id in ipairs(combo) do
        for _, t in ipairs(traits[id] or {}) do
            count[t] = (count[t] or 0) + 1
            has[t] = true
        end
    end
    local active = {}
    for t, n in pairs(count) do
        if n >= 2 and not (opposites and opposites[t] and has[opposites[t]]) then active[#active + 1] = t end
    end
    table.sort(active)
    return active
end
Candidates.ActiveTraits = activeTraits

-- What a mix would teach: { { id, trait } } for every reagent with an active trait it does not
-- know. Empty when the mix makes nothing.
function Candidates.Learns(combo, traits, known, opposites)
    local out = {}
    for _, t in ipairs(activeTraits(combo, traits, opposites)) do
        for _, id in ipairs(combo) do
            local has = false
            for _, x in ipairs(traits[id] or {}) do if x == t then has = true end end
            if has and not (known[id] and known[id][t]) then out[#out + 1] = { id = id, trait = t } end
        end
    end
    return out
end

local function pairPrice(pair, prices)
    local pa, pb = prices[pair.a], prices[pair.b]
    if pa == nil or pb == nil then return nil end
    return pa + pb
end

-- args = {
--   solvents = { { id, tier, kind = "potion" | "poison", requiredLevel, name } },
--   pairs = Candidates.ValidPairs(...),
--   prices, owned,
--   xpFor = function(solvent) -> xp, source,
--   maxReagentPrice,             -- optional cap per reagent unit
--   usePotions, usePoisons,      -- default true
--   reagentName = function(id) -> string,
--   discovery = {                -- optional: trait-learning bonus
--       traits = { [id] = { trait x4 } }, known = { [id] = { [trait] = true } }, opposites,
--       xpPerTrait,              -- XP one trait learned gives this character (bonus included)
--   },
-- }
function Candidates.Build(args)
    local prices, owned = args.prices or {}, args.owned or {}
    local cap = args.maxReagentPrice
    local name = args.reagentName or tostring

    -- Rank pairs once: by market price, and by how many crafts the stock covers.
    local usable = {}
    for _, p in ipairs(args.pairs) do
        local pa, pb = prices[p.a], prices[p.b]
        local overCap = cap and ((pa and pa > cap) or (pb and pb > cap))
        if not overCap then usable[#usable + 1] = p end
    end
    local byPrice = {}
    for _, p in ipairs(usable) do
        if pairPrice(p, prices) then byPrice[#byPrice + 1] = p end
    end
    table.sort(byPrice, function(x, y)
        local px, py = pairPrice(x, prices), pairPrice(y, prices)
        if px ~= py then return px < py end
        if x.a ~= y.a then return x.a < y.a end
        return x.b < y.b
    end)
    local byStock = {}
    for _, p in ipairs(usable) do
        local n = math.min(owned[p.a] or 0, owned[p.b] or 0)
        if n > 0 then byStock[#byStock + 1] = { pair = p, n = n } end
    end
    table.sort(byStock, function(x, y)
        if x.n ~= y.n then return x.n > y.n end
        if x.pair.a ~= y.pair.a then return x.pair.a < y.pair.a end
        return x.pair.b < y.pair.b
    end)

    local chosen, seen = {}, {}
    local function keep(p)
        local k = p.a .. ":" .. p.b
        if not seen[k] then seen[k] = true chosen[#chosen + 1] = p end
    end
    for i = 1, math.min(PAIRS_PER_SOLVENT, #byPrice) do keep(byPrice[i]) end
    for i = 1, math.min(OWNED_PAIRS_PER_SOLVENT, #byStock) do keep(byStock[i].pair) end

    -- What each kept pair would teach this character, as the planner's once-only bonuses.
    local bonusesOf = {}
    local d = args.discovery
    for _, p in ipairs(chosen) do
        local list = {}
        if d and (d.xpPerTrait or 0) > 0 then
            for _, l in ipairs(Candidates.Learns({ p.a, p.b }, d.traits, d.known or {}, d.opposites)) do
                list[#list + 1] = { key = l.id .. ":" .. l.trait, xp = d.xpPerTrait }
            end
        end
        bonusesOf[p] = list
    end

    local list = {}
    for _, s in ipairs(args.solvents) do
        local allowed = (s.kind == "poison" and args.usePoisons ~= false) or (s.kind ~= "poison" and args.usePotions ~= false)
        local xp, source = args.xpFor(s)
        if allowed and xp and xp > 0 then
            for _, p in ipairs(chosen) do
                list[#list + 1] = {
                    key = string.format("%d:%d:%d", s.id, p.a, p.b),
                    label = string.format("%s + %s + %s", s.name or tostring(s.id), name(p.a), name(p.b)),
                    xp = xp, xpSource = source,
                    ingredients = { { id = s.id, qty = 1 }, { id = p.a, qty = 1 }, { id = p.b, qty = 1 } },
                    requires = { solvent = s.requiredLevel or s.tier },
                    -- Prefer potions on ties (they sell and stack the same way, but are the default UI).
                    preference = (s.kind == "poison") and 1 or 0,
                    solvent = s.id, reagents = { p.a, p.b }, shared = p.shared,
                    bonuses = bonusesOf[p],
                }
            end
        end
    end
    return list
end

-- Rough XP per craft for a solvent the player has not measured yet, used only until a real value
-- is known. It assumes about 6 crafts per rank with the newest solvent in the band where the
-- solvent unlocks — a guess, shown as "estimated" everywhere it is used.
-- rankStartXP: cumulative XP per rank; unlockRank: skill line rank where the solvent unlocks.
function Candidates.EstimateXp(rankStartXP, unlockRank, maxRank)
    local r = math.max(1, math.min(unlockRank or 1, (maxRank or 50) - 1))
    local a, b = rankStartXP[r], rankStartXP[r + 1]
    if not a or not b or b <= a then return nil end
    return math.max(1, math.floor((b - a) / 6))
end
