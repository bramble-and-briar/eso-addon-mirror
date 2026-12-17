-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

-- ESO loads the catalogue, writ planner and station UI as separate files.
-- Share one namespace between them.
LFAlchemist = {}
local A = LFAlchemist
local skill = CRAFTING_TYPE_ALCHEMY

-- Update 51 reagent and trait IDs. Compare Potion Maker and Lazy Writ
-- Crafter. Knowledge comes from ESO by trait ID, never by slot order.
local traits = {
    "Restore Health", "Ravage Health", "Restore Magicka", "Ravage Magicka",
    "Restore Stamina", "Ravage Stamina", "Increase Spell Resist", "Breach",
    "Increase Armor", "Fracture", "Increase Power", "Cowardice",
    [15] = "Critical", [16] = "Uncertainty", [19] = "Unstoppable", [20] = "Entrapment",
    [21] = "Detection", [22] = "Invisible", [23] = "Speed", [24] = "Hindrance",
    [25] = "Protection", [26] = "Vulnerability", [27] = "Lingering Health",
    [28] = "Gradual Ravage Health", [29] = "Vitality", [30] = "Defile",
    [31] = "Heroism", [32] = "Timidity", [33] = "Damage Shield", [34] = "Heal Absorption",
    [35] = "Force", [36] = "Enervation", [37] = "Mending", [38] = "Vexation",
}
A.traits = traits
local data = {
    [30148] = { 4, 34, 1, 22 },    -- Blue Entoloma
    [30149] = { 10, 2, 35, 6 },    -- Stinkhorn
    [30151] = { 2, 4, 6, 20 },     -- Emetic Russula
    [30152] = { 8, 2, 11, 4 },     -- Violet Coprinus
    [30153] = { 36, 23, 22, 19 },  -- Namira's Rot
    [30154] = { 36, 4, 7, 21 },    -- White Cap
    [30155] = { 6, 1, 24, 12 },    -- Luminous Russula
    [30156] = { 12, 6, 9, 36 },    -- Imp Stool
    [30157] = { 5, 11, 34, 23 },   -- Blessed Thistle
    [30158] = { 35, 3, 8, 15 },    -- Lady's Smock
    [30159] = { 15, 24, 21, 19 },  -- Wormwood
    [30160] = { 7, 1, 37, 3 },     -- Bugloss
    [30161] = { 3, 11, 2, 21 },    -- Corn Flower
    [30162] = { 11, 5, 10, 15 },   -- Dragonthorn
    [30163] = { 9, 1, 12, 5 },     -- Mountain Flower
    [30164] = { 1, 3, 5, 19 },     -- Columbine
    [30165] = { 2, 16, 22, 34 },   -- Nirnroot
    [30166] = { 1, 15, 20, 33 },   -- Water Hyacinth
    [77581] = { 10, 16, 21, 37 },  -- Torchbug Thorax
    [77583] = { 8, 9, 25, 29 },    -- Beetle Scuttle
    [77584] = { 24, 22, 33, 30 },  -- Spider Egg
    [77585] = { 1, 33, 27, 29 },   -- Butterfly Wing
    [77587] = { 6, 26, 28, 29 },   -- Fleshfly Larva
    [77589] = { 38, 23, 26, 27 },  -- Scrib Jelly
    [77590] = { 2, 25, 28, 30 },   -- Nightshade
    [77591] = { 7, 9, 25, 30 },    -- Mudcrab Chitin
    [139019] = { 37, 23, 29, 25 }, -- Powdered Mother of Pearl
    [139020] = { 7, 24, 26, 30 },  -- Clam Gall
    [150669] = { 32, 4, 38, 21 },  -- Chaurus Egg
    [150670] = { 32, 2, 3, 25 },   -- Vile Coagulant
    [150671] = { 3, 16, 31, 23 },  -- Dragon Rheum
    [150672] = { 32, 35, 28, 1 },  -- Crimson Nirnroot
    [150731] = { 27, 5, 31, 30 },  -- Dragon's Blood
    [150789] = { 31, 26, 22, 29 }, -- Dragon's Bile
    [224357] = { 31, 11, 37, 33 }, -- Cultivated Cryptpods
    [224358] = { 30, 34, 12, 20 }, -- Daedra-Blood Maggots
    [224359] = { 31, 5, 35, 21 },  -- Fossilized Verminous Bones
    [224360] = { 38, 34, 30, 8 },  -- Winter's Grave Tongue
}
A.data = data

function A.Name(link)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
end

-- For names and icons when the item isn't in the player's inventory.
function A.BaseLink(id)
    return "|H0:item:" .. id .. string.rep(":0", 20) .. "|h|h"
end

-- Check one ingredient stack. If FCOItemSaver offers a protection check,
-- only an explicit false makes that stack available.
function A.Locked(bag, slot)
    if IsItemPlayerLocked(bag, slot) then return true end

    local check = FCOIS and FCOIS.IsAlchemyDestroyLocked

    if not check then return false end

    local ok, locked = pcall(check, bag, slot)

    return not ok or locked ~= false
end

-- Opposing traits occupy consecutive IDs, starting with an odd ID.
local function Opposite(id)
    return id % 2 == 0 and id - 1 or id + 1
end

A.Opposite = Opposite

-- In each pair the odd ID is beneficial in a potion. Detection (21)
-- and Invisible (22) cancel each other but both are beneficial.
function A.IsBeneficial(id)
    return id % 2 == 1 or id == 22
end

-- ESO uses the same trait IDs for both solvents. Name the poison by
-- what it does to the target, but keep the reagent name searchable.
local poisonNames = { [21] = "Prevent Stealth", [22] = "Mark Target" }

function A.EffectName(id, poison)
    return poison and poisonNames[id] or traits[id]
end

local effectSearch = {}

for id, name in pairs(traits) do
    effectSearch[id] = zo_strlower(poisonNames[id] and name .. " · " .. poisonNames[id] or name)
end

A.effectSearch = effectSearch

function A.Label(effects, poison)
    local names = {}

    for i, id in ipairs(effects) do names[i] = A.EffectName(id, poison) end

    return table.concat(names, " · ")
end

-- Cache both names for each effect independently of the selected solvent.
local function SearchText(name, effects)
    local parts = { zo_strlower(name) }

    for _, id in ipairs(effects) do parts[#parts + 1] = effectSearch[id] end

    return table.concat(parts, " · ")
end

-- All three inputs must contribute to a suggested combination. The
-- manual mixer can also inspect a redundant or cancelling third input.
function A.Formula(ids, suggest)
    local counts, effects, cancelled = {}, {}, {}

    for _, id in ipairs(ids) do
        if not data[id] then return end

        for _, t in ipairs(data[id]) do counts[t] = (counts[t] or 0) + 1 end
    end

    for t, n in pairs(counts) do
        if n >= 2 then
            local list = counts[Opposite(t)] and cancelled or effects

            list[#list + 1] = t
        end
    end

    if suggest and #effects == 0 then return end

    if suggest and #ids == 3 then
        for _, id in ipairs(ids) do
            local useful

            for _, t in ipairs(data[id]) do
                if counts[t] >= 2 and not counts[Opposite(t)] then useful = true end
            end

            if not useful then return end
        end
    end

    table.sort(effects)
    table.sort(cancelled)
    local product = table.concat(effects, ":")
    local key, extended = product, nil

    -- Three matching traits can extend an effect. Do not combine that
    -- result's stock or favourite with the ordinary two-way match.
    for _, t in ipairs(effects) do
        if counts[t] == 3 then
            key = key .. "+" .. t
            extended = extended or {}
            extended[#extended + 1] = t
        end
    end

    return { ids = ids, key = table.concat(ids, ":"), effects = effects, cancelled = cancelled,
        product = product, variant = key, extended = extended }
end

local function PairWithout(ids, index)
    local pair = { ids[1], ids[2], ids[3] }

    table.remove(pair, index)

    return A.Formula(pair)
end

-- When all matches cancel, suggest one removal that leaves a working pair.
function A.RestoredEffect(formula)
    if #formula.ids ~= 3 or #formula.effects > 0 or #formula.cancelled == 0 then return end

    for i, id in ipairs(formula.ids) do
        local pair = PairWithout(formula.ids, i)

        if #pair.effects > 0 then return id, pair.effects[1] end
    end
end

-- Only warn when removing one reagent leaves exactly the same result.
-- A reagent can suppress an unwanted effect or extend a shared one.
function A.RedundantReagent(formula)
    if not formula or #formula.ids ~= 3 or #formula.effects == 0 then return end

    local ids = formula.ids

    for i, id in ipairs(ids) do
        if PairWithout(ids, i).variant == formula.variant then return id end
    end
end

-- A third matching Restore Health reagent extends the recovery buff,
-- not the amount of health restored. Poisons use different effects.
local recovery = { [1] = "Health recovery", [3] = "Magicka recovery", [5] = "Stamina recovery" }

function A.Duration(formula, poison)
    if not formula.extended then return end

    local names = {}

    for i, id in ipairs(formula.extended) do
        names[i] = not poison and recovery[id] or A.EffectName(id, poison)
    end

    return "Longer " .. table.concat(names, ", ")
end

local formulas, byProduct

-- Index each useful pair and triple once. The product index groups all
-- recipes a writ can accept, including longer durations.
local function BuildFormulas()
    local ids = {}

    for id in pairs(data) do ids[#ids + 1] = id end

    table.sort(ids)
    formulas, byProduct = {}, {}

    local function Add(ingredients)
        local f = A.Formula(ingredients, true)

        if not f then return end

        formulas[#formulas + 1] = f
        local group = byProduct[f.product] or {}

        group[#group + 1] = f
        byProduct[f.product] = group
    end

    for i, a in ipairs(ids) do
        for j = i + 1, #ids do
            Add({ a, ids[j] })

            for k = j + 1, #ids do
                Add({ a, ids[j], ids[k] })
            end
        end
    end
end

-- Writs specify effects, regardless of duration or solvent.
function A.Formulas(product)
    if not formulas then BuildFormulas() end
    if product then return byProduct[product] or {} end

    return formulas
end

-- Missing reagents have no bag slot. The link API reports knowledge by
-- position, which needn't match the order of the trait IDs in our data.
-- Count discoveries without guessing which trait each position represents.
function A.MissingDiscoveries(inv)
    if inv.missingDiscoveries then return inv.missingDiscoveries end

    local missing = {}

    for id, traits in pairs(data) do
        if not inv[id] then
            local link = A.BaseLink(id)
            local unknown = 0

            for i = 1, #traits do
                if GetItemLinkReagentTraitInfo(link, i) == false then unknown = unknown + 1 end
            end

            if unknown > 0 then
                local name = A.Name(link)

                missing[#missing + 1] = { id = id, link = link, name = name, icon = GetItemLinkInfo(link),
                    usable = 0, unknown = unknown, traits = traits, search = SearchText(name, traits) }
            end
        end
    end

    table.sort(missing, function(a, b) return a.name < b.name end)
    inv.missingDiscoveries = missing

    return missing
end

-- Build a snapshot keyed by item ID, with sorted lists for the menus. Sum
-- usable stacks across all four bags for crafting. Keep a separate count
-- for the solvent menu and the largest usable slot for ESO's recipe queries.
function A.Inventory()
    local inv = { reagents = {}, solvents = {}, third = ZO_Alchemy_IsThirdAlchemySlotUnlocked() }
    local slots = SHARED_INVENTORY:GenerateFullSlotData(function(slot)
        return slot.itemType == ITEMTYPE_REAGENT or IsAlchemySolvent(slot.itemType)
    end, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL)

    for _, slot in ipairs(slots) do
        local b, s = slot.bagId, slot.slotIndex
        local trade, kind, rank, level, cp = GetItemCraftingInfo(b, s)

        if trade == skill and (kind == ITEMTYPE_REAGENT or IsAlchemySolvent(kind)) then
            local id = GetItemId(b, s)
            local entry = inv[id]

            if not entry then
                local link = GetItemLink(b, s, LINK_STYLE_DEFAULT)

                entry = { id = id, link = link, name = A.Name(link), icon = GetItemLinkInfo(link),
                    usable = 0, protected = 0, count = 0, kind = kind }
                inv[id] = entry

                if kind == ITEMTYPE_REAGENT then
                    entry.known, entry.traits = {}, data[id] or {}

                    for _, t in ipairs(entry.traits) do
                        if DoesAlchemyItemHaveKnownTrait(b, s, t) then entry.known[t] = true end
                    end

                    inv.reagents[#inv.reagents + 1] = entry
                else
                    entry.rank, entry.poison = rank, kind == ITEMTYPE_POISON_BASE
                    entry.level, entry.cp, entry.carried = level, cp, 0
                    entry.unlocked = rank <= GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL)
                    inv.solvents[#inv.solvents + 1] = entry
                end
            end

            local count = slot.stackCount

            if A.Locked(b, s) then
                entry.protected = entry.protected + count
            else
                entry.usable = entry.usable + count

                if entry.carried and (b == BAG_BACKPACK or b == BAG_VIRTUAL) then
                    entry.carried = entry.carried + count
                end

                if count > entry.count then
                    entry.count, entry.bag, entry.slot = count, b, s
                end
            end
        end
    end

    table.sort(inv.reagents, function(a, b) return a.name < b.name end)
    table.sort(inv.solvents, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end

        return a.id > b.id
    end)

    return inv
end

local function Available(inv, f)
    if #f.ids > 2 and not inv.third then return false end

    for _, id in ipairs(f.ids) do
        if not inv[id] or inv[id].usable == 0 then return false end
    end

    return true
end

-- Append the traits this reagent would teach from the surviving effects.
function A.AddDiscoveries(list, r, effects)
    for _, t in ipairs(r.traits) do
        if not r.known[t] then
            for _, effect in ipairs(effects) do
                if effect == t then list[#list + 1] = { reagent = r, trait = t } end
            end
        end
    end
end

-- Resolve a formula against the current inventory. Return its ingredients,
-- limiting stock and discoveries, or nil if a slot or reagent is missing.
function A.Mix(inv, f)
    if not f or not Available(inv, f) then return end

    local m = { formula = f, learn = {}, ingredients = {}, stock = math.huge, names = {} }

    for i, id in ipairs(f.ids) do
        local r = inv[id]

        m.ingredients[i], m.names[i] = r, r.name
        m.stock = math.min(m.stock, r.usable)

        if not next(r.known) then m.single = true end

        A.AddDiscoveries(m.learn, r, f.effects)
    end

    m.name = table.concat(m.names, " + ")

    return m
end

-- Cache only for this inventory/skill snapshot. Enumerating the recipes
-- doesn't require asking ESO for result links.
function A.Mixes(inv, product)
    inv.mixes = inv.mixes or {}
    local key = product or "all"

    if inv.mixes[key] then return inv.mixes[key] end

    local mixes = {}

    for _, f in ipairs(A.Formulas(product)) do
        local mix = A.Mix(inv, f)

        if mix then mixes[#mixes + 1] = mix end
    end

    table.sort(mixes, function(a, b)
        if #a.learn ~= #b.learn then return #a.learn > #b.learn end
        if #a.ingredients ~= #b.ingredients then return #a.ingredients < #b.ingredients end
        if a.stock ~= b.stock then return a.stock > b.stock end

        return a.formula.key < b.formula.key
    end)

    inv.mixes[key] = mixes

    return mixes
end

-- Check every surviving potion effect, including unselected side effects.
local function Matches(m, filters, beneficialOnly)
    if beneficialOnly then
        for _, id in ipairs(m.formula.effects) do
            if not A.IsBeneficial(id) then return false end
        end
    end

    -- Selected traits are true for required and false for excluded.
    for wanted, required in pairs(filters) do
        local found = false

        for _, t in ipairs(m.formula.effects) do
            if wanted == t then found = true end
        end

        if required ~= found then return false end
    end

    return true
end

-- Keep the two nil slots for a missing third reagent. The ninth argument
-- is the link style, desired traits or iteration count, depending on the API.
local function Args(solvent, mix)
    local a, b, c = unpack(mix.ingredients)

    return { solvent.bag, solvent.slot, a.bag, a.slot, b.bag, b.slot, c and c.bag, c and c.slot, LINK_STYLE_DEFAULT }
end

-- The solvent determines the tier and whether the result is a poison.
-- Look up ESO's localised name once per result, across alternative recipes,
-- keystrokes and visible rows. The cache expires with the inventory.
function A.Preview(solvent, mix)
    solvent.previews = solvent.previews or {}
    local key = mix.formula.variant
    local preview = solvent.previews[key]

    if preview == nil then
        local link, state = GetAlchemyResultingItemLink(unpack(Args(solvent, mix), 1, 9))

        if state == PROSPECTIVE_ALCHEMY_RESULT_KNOWN and link and link ~= "" then
            local name = A.Name(link)

            preview = { link = link, name = name, search = zo_strlower(name) }
        else
            preview = false
        end

        solvent.previews[key] = preview
    end

    return preview
end

local function MatchesText(mix, query, solvent)
    if query == "" then return true end

    mix.search = mix.search or SearchText(mix.name, mix.formula.effects)

    if mix.search:find(query, 1, true) then return true end

    local preview = solvent and A.Preview(solvent, mix)

    return preview and preview.search:find(query, 1, true)
end

-- Return one row per discovery in Learn or one per product variant in
-- Recipes. The selected type determines the effect names even when the
-- player has no usable solvent. Sort by name, then effects and duration.
function A.Search(inv, learn, filters, focus, query, solvent, options)
    options = options or {}
    local poison = solvent and solvent.poison or options.poison
    local groups, rows = {}, {}

    for _, m in ipairs(A.Mixes(inv)) do
        local f = m.formula

        if learn == (#m.learn > 0) and (learn or Matches(m, filters, options.beneficialOnly))
            and MatchesText(m, query, not learn and solvent) then
            if learn then
                local include = not focus

                for _, item in ipairs(m.learn) do
                    if item.reagent.id == focus then include = true end
                end

                if include then
                    rows[#rows + 1] = { key = f.key, name = m.name, subtitle = A.Label(f.effects, poison), mixes = { m },
                        value = "+" .. #m.learn .. " new", icon = m.ingredients[1].icon }
                end
            else
                local group = groups[f.variant]

                if not group then
                    local preview = solvent and A.Preview(solvent, m)
                    local label = A.Label(f.effects, poison)

                    group = { key = f.variant, mixes = {}, effectLabel = label,
                        name = preview and preview.name or label, link = preview and preview.link,
                        sortName = preview and preview.search or zo_strlower(label) }
                    groups[f.variant] = group
                    rows[#rows + 1] = group
                end

                group.mixes[#group.mixes + 1] = m
            end
        end
    end

    if not learn then
        table.sort(rows, function(a, b)
            if a.sortName ~= b.sortName then return a.sortName < b.sortName end
            if a.effectLabel ~= b.effectLabel then return a.effectLabel < b.effectLabel end

            return a.key < b.key
        end)
    end

    return rows
end

-- Ask ESO for this exact recipe's yield, limit and known product. Unknown
-- results and discoveries can only be crafted one batch at a time.
function A.Result(solvent, mix)
    if not solvent or not mix or not solvent.bag or not solvent.unlocked or #mix.formula.effects == 0 then return end

    local args = Args(solvent, mix)
    local link, state = GetAlchemyResultingItemLink(unpack(args, 1, 9))

    if state == PROSPECTIVE_ALCHEMY_RESULT_UNCRAFTABLE then return end

    local known = state == PROSPECTIVE_ALCHEMY_RESULT_KNOWN and link and link ~= ""
    local maximum, reason = GetMaxIterationsPossibleForAlchemyItem(unpack(args, 1, 8))
    local yield = GetAlchemyResultQuantity(solvent.bag, solvent.slot, 1)

    if not yield or yield < 1 then return end

    maximum = math.min(maximum, solvent.usable, mix.stock)

    if not known or mix.single or #mix.learn > 0 then maximum = math.min(1, maximum) end

    local result = { mix = mix, base = solvent, maximum = maximum, yield = yield, args = args,
        key = solvent.id .. ":" .. mix.formula.key, icon = solvent.icon }

    if known then
        result.link, result.name, result.icon = link, A.Name(link), GetItemLinkInfo(link)
        result.pack, result.bank = GetItemLinkStacks(link)
    else
        result.name = A.Label(mix.formula.effects, solvent.poison)
    end

    if maximum < 1 then result.problem = GetString("SI_TRADESKILLRESULT", reason) end

    return result
end

function A.Craft(result, count)
    local args = result.args

    args[9] = count
    CraftAlchemyItem(unpack(args, 1, 9))
end
