-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The alchemy station: potions and poisons by what they do. From the herbs that are there, and the
-- effects you know of them, it works out every mix and shows the best way to each.
local HUD = BlackmoonHerald
local Craft = HUD.Craft
local POTIONS, POISONS, FAVOURITES, MIX, FURNITURE = 1, 2, 3, 4, 5
local STRIDE = 5 -- the game gives five things for each effect of a herb

local S = { key = "alchemy", scene = "alchemy", name = "alchemy", title = "Alchemy", craft = CRAFTING_TYPE_ALCHEMY,
    about = "Potions and poisons by what they do, with the best mix from your herbs.",
    taken = "Waits: PotionMaker works at this station. Switch it off to see ours.",
    hint = "Click one to see what it takes.", manyHint = "Tick the herbs to mix.",
    choices = { "Potions", "Poisons", "Favorites", "Mix yourself", "Furnishings" }, game = { [FURNITURE] = ZO_ALCHEMY_MODE_RECIPES } }
Craft.Station(S)
local state = S.state
state.solvent = {}
local solvents, herbs, mixes, byKey, wanted = {}, {}, {}, {}, {}

function S.Taken() return PotMaker ~= nil end
function S.Game() return ALCHEMY end
function S.Keys() return ALCHEMY.keybindStripDescriptor end
function S.GoTo(what) if what then ZO_MenuBar_SelectDescriptor(ALCHEMY.modeBar, what) end end
function S.LeaveRecipes() if ALCHEMY.mode == ZO_ALCHEMY_MODE_RECIPES then ZO_MenuBar_SelectDescriptor(ALCHEMY.modeBar, ZO_ALCHEMY_MODE_CREATION) end end

-- Effects that hurt: good in a poison, seldom wanted in a potion.
local HARM = { "ravage", "fracture", "breach", "maim", "cowardice", "defile", "enervation", "entrapment", "hindrance", "uncertainty", "vulnerability", "timidity" }
local function Harms(name)
    name = zo_strlower(name)
    for _, word in ipairs(HARM) do if name:find(word, 1, true) then return true end end
end

local function Traits(...)
    local list = {}
    for i = 1, NUM_ALCHEMY_TRAITS_PER_REAGENT or 4 do
        local name, _, _, cancels = select((i - 1) * STRIDE + 1, ...)
        list[i] = name and name ~= "" and { name = name, cancels = cancels } or nil
    end
    return list
end

-- The effects of some herbs together, sorted: what two of them share and no other one cancels.
local function Effects(some)
    local counts, gone, found = {}, {}, {}
    for _, herb in ipairs(some) do
        for i = 1, 4 do
            local t = herb.traits[i]
            if t then
                counts[t.name] = (counts[t.name] or 0) + 1
                if t.cancels and t.cancels ~= "" then gone[t.cancels] = true end
            end
        end
    end
    for name, count in pairs(counts) do if count > 1 and not gone[name] then found[#found + 1] = name end end
    table.sort(found)
    return found
end

local function Consider(...)
    local some = { ... }
    local effects = Effects(some)
    if #effects == 0 then return end
    local key = table.concat(effects, ", ")
    local mix = byKey[key]
    if not mix then
        mix = { effects = effects, name = key, ways = 0 }
        for _, name in ipairs(effects) do mix.harms = mix.harms or Harms(name) end
        byKey[key] = mix
        mixes[#mixes + 1] = mix
    end
    -- Few herbs of which there are many come first, costly ones last.
    local worth = -#some * 100000
    local least = math.huge
    for _, herb in ipairs(some) do
        least = zo_min(least, herb.count)
        if HUD.PRECIOUS_HERBS[herb.id] then worth = worth - 1000000 end
    end
    worth = worth + zo_min(least, 9999)
    mix.ways = mix.ways + 1
    if not mix.worth or worth > mix.worth then mix.worth, mix.herbs, mix.least = worth, some, least end
end

function S.Read()
    solvents, herbs, mixes, byKey, wanted = {}, {}, {}, {}, {}
    local seen = {}
    Craft.EachItem({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }, function(bag, slot)
        local craft, kind, rank, level, champion = GetItemCraftingInfo(bag, slot)
        if craft ~= CRAFTING_TYPE_ALCHEMY then return end
        local id, count = GetItemId(bag, slot), GetSlotStackSize(bag, slot)
        if seen[id] then
            seen[id].count = seen[id].count + count
        elseif IsAlchemySolvent(kind) then
            seen[id] = { key = id, value = id, id = id, bag = bag, slot = slot, count = count, poison = kind == ITEMTYPE_POISON_BASE, rank = rank or 0, level = level or 1, champion = champion or 0 }
            solvents[#solvents + 1] = seen[id]
        elseif kind == ITEMTYPE_REAGENT then
            seen[id] = { key = id, id = id, bag = bag, slot = slot, count = count, traits = Traits(GetAlchemyItemTraits(bag, slot)) }
            herbs[#herbs + 1] = seen[id]
        end
    end)
    for _, thing in pairs(seen) do
        thing.name = Craft.Clean(GetItemName(thing.bag, thing.slot))
        thing.icon = (GetItemInfo(thing.bag, thing.slot))
        thing.link = GetItemLink(thing.bag, thing.slot)
    end
    table.sort(herbs, function(a, b) return a.name < b.name end)
    table.sort(solvents, function(a, b) return a.level + a.champion > b.level + b.champion end)
    S.third = GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_THIRD_SLOT) ~= 0
    for i = 1, #herbs do
        for j = i + 1, #herbs do
            Consider(herbs[i], herbs[j])
            if S.third then for k = j + 1, #herbs do Consider(herbs[i], herbs[j], herbs[k]) end end
        end
    end
    -- The daily writs name one effect and a solvent.
    for _, n in ipairs(HUD.WritNeeds()) do
        if n.craft == CRAFTING_TYPE_ALCHEMY and not n.bring and not n.master then
            local trait = GetTraitIdFromBasePotion(n.id)
            local base
            for _, s in ipairs(solvents) do if IsAlchemySolventForItemAndMaterialId(s.bag, s.slot, n.id, n.material) then base = s end end
            if trait and trait ~= 0 then
                for _, mix in ipairs(mixes) do
                    local fits = #mix.effects == 1
                    for _, herb in ipairs(mix.herbs) do fits = fits and DoesAlchemyItemHaveKnownTrait(herb.bag, herb.slot, trait) end
                    if fits then wanted[#wanted + 1] = { mix = mix, count = n.count, base = base, poison = base and base.poison } end
                end
            end
        end
    end
end

-- The chosen solvent, else the best one that you can make and drink.
local function Solvent(poison)
    local rank = GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL)
    local level, champion = GetUnitLevel("player"), GetUnitEffectiveChampionPoints("player")
    local best
    for _, s in ipairs(solvents) do
        if s.poison == poison then
            if s.id == state.solvent[poison] then return s end
            if s.rank <= rank and s.level <= level and s.champion <= champion then best = best or s end
        end
    end
    if best then return best end
    for _, s in ipairs(solvents) do if s.poison == poison and s.rank <= rank then best = s end end
    if best then return best end
    for _, s in ipairs(solvents) do if s.poison == poison then best = s end end
    return best
end

local function SolventOption(poison, name)
    return { name = name,
        text = function()
            local s = Solvent(poison)
            return s and Craft.Level(s.level, s.champion) .. ", " .. s.count or "none in stock"
        end,
        values = function()
            local list = {}
            for _, s in ipairs(solvents) do
                if s.poison == poison then
                    s.right, s.about, s.grey = s.count .. " in stock", "For " .. (poison and "poisons" or "potions") .. " of " .. zo_strlower(Craft.Level(s.level, s.champion)), s.rank > GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL)
                    s.below = s.grey and "Needs Solvent Proficiency " .. s.rank or ""
                    list[#list + 1] = s
                end
            end
            return list
        end,
        get = function() local s = Solvent(poison) return s and s.id end,
        set = function(value) state.solvent[poison] = value end }
end

function S.Options(choice)
    local options = {}
    if choice == MIX then
        options[1] = { name = "Make a", text = function() return state.mixPoison and "Poison" or "Potion" end,
            values = function() return { { key = 1, name = "Potion", value = false }, { key = 2, name = "Poison", value = true } } end,
            get = function() return state.mixPoison == true end, set = function(value) state.mixPoison = value end }
        options[2] = SolventOption(state.mixPoison == true, state.mixPoison and "Oil" or "Water")
    else
        if choice ~= POISONS then options[#options + 1] = SolventOption(false, "Water for potions") end
        if choice ~= POTIONS then options[#options + 1] = SolventOption(true, "Oil for poisons") end
    end
    if choice ~= FAVOURITES then
        options[#options + 1] = { name = "Effect",
            text = function() return state.effect and Craft.Clean(state.effect) or "Any effect" end,
            values = function()
                local names, seen = {}, {}
                for _, herb in ipairs(herbs) do
                    for i = 1, 4 do
                        local t = herb.traits[i]
                        if t and not seen[t.name] then
                            seen[t.name] = { key = t.name, name = Craft.Clean(t.name), value = t.name, many = 0 }
                            names[#names + 1] = seen[t.name]
                        end
                        if t then seen[t.name].many = seen[t.name].many + 1 end
                    end
                end
                table.sort(names, function(a, b) return a.name < b.name end)
                for _, n in ipairs(names) do
                    n.right = n.many == 1 and "1 herb" or n.many .. " herbs"
                    n.grey = n.many < 2
                end
                table.insert(names, 1, { key = "", name = "Any effect" })
                return names
            end,
            get = function() return state.effect end, set = function(value) state.effect = value end }
    end
    return options
end

local function Known(herb)
    local names, unknown = {}, 0
    for i = 1, 4 do if herb.traits[i] then names[#names + 1] = Craft.Clean(herb.traits[i].name) else unknown = unknown + 1 end end
    return table.concat(names, ", "), unknown
end

local function At(base, some)
    return base.bag, base.slot, some[1].bag, some[1].slot, some[2].bag, some[2].slot, some[3] and some[3].bag, some[3] and some[3].slot
end

local function AddMixes(items, poison)
    local base = Solvent(poison)
    for _, mix in ipairs(mixes) do
        local fits = not state.effect or S.window.chosen == FAVOURITES
        for _, name in ipairs(mix.effects) do fits = fits or name == state.effect end
        local fav = "alchemy:" .. (poison and "poison:" or "potion:") .. mix.name
        if S.window.chosen == FAVOURITES then fits = HUD.sv.craftFavourites[fav] end
        if fits then
            local names = {}
            for i, herb in ipairs(mix.herbs) do names[i] = herb.name end
            local writ, writBase
            for _, w in ipairs(wanted) do if w.mix == mix and (w.poison or false) == poison then writ, writBase = w.count, w.base end end
            local possible = base and zo_min(mix.least, base.count) or 0
            local hard = base and base.rank > GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL) and "Needs Solvent Proficiency " .. base.rank
            local item = { key = fav, fav = fav, mix = mix, poison = poison, base = base, writ = writ,
                name = (S.window.chosen == FAVOURITES and (poison and "Poison: " or "Potion: ") or "") .. Craft.Clean(mix.name), about = table.concat(names, " + "),
                right = hard and "Not possible" or base and possible .. " possible" or poison and "No oil" or "No water", grey = possible < 1 or hard,
                below = writ and string.format("Your writ wants %d%s", writ, writBase and writBase ~= base and " with " .. writBase.name or "") or hard or mix.ways > 1 and "best of " .. mix.ways .. " ways" or "",
                belowColour = writ and Craft.GOLD or nil }
            item.Link = function() return base and (GetAlchemyResultingItemLink(base.bag, base.slot, mix.herbs[1].bag, mix.herbs[1].slot, mix.herbs[2].bag, mix.herbs[2].slot, mix.herbs[3] and mix.herbs[3].bag, mix.herbs[3] and mix.herbs[3].slot, LINK_STYLE_DEFAULT)) end
            item.icon = base and base.icon or mix.herbs[1].icon
            item.first = writ and base and zo_ceil(writ / zo_max(GetAlchemyResultQuantity(base.bag, base.slot, 1) or 1, 1)) or 1
            item.sort = writ and 0 or (mix.harms or false) == poison and 1 or 2
            if S.Matches(item.name, item.about) then items[#items + 1] = item end
        end
    end
end

function S.List(choice)
    local items = {}
    if choice == MIX then
        for _, herb in ipairs(herbs) do
            local names, unknown = Known(herb)
            local fits = not state.effect
            for i = 1, 4 do fits = fits or herb.traits[i] and herb.traits[i].name == state.effect end
            if fits and S.Matches(herb.name, names) then
                herb.about = names ~= "" and names or "None of its effects is known yet"
                herb.right = herb.count .. " in stock"
                herb.below = unknown > 0 and unknown .. (unknown == 1 and " effect" or " effects") .. " to find out" or ""
                herb.belowColour = Craft.GOLD
                items[#items + 1] = herb
            end
        end
        return items
    end
    if choice ~= POISONS then AddMixes(items, false) end
    if choice ~= POTIONS then AddMixes(items, true) end
    table.sort(items, function(a, b)
        if a.sort ~= b.sort then return a.sort < b.sort end
        return a.name < b.name
    end)
    return items
end

function S.Many(choice) return choice == MIX and { most = S.third and 3 or 2 } or nil end

function S.Empty(choice)
    if choice == FAVOURITES then return "No favorites that your herbs allow. Click the star behind a potion to keep it here." end
    if #herbs < 2 then return "You need at least two different herbs. They grow beside most roads." end
    if state.effect then return "Nothing with this effect. Choose any effect to see the rest." end
    return "None of your herbs share an effect that you know. Under Mix yourself you can find out new ones."
end

local function PlanMix(base, some, title)
    local uses = { { base.name, 1, base.count } }
    for _, herb in ipairs(some) do uses[#uses + 1] = { herb.name, 1, herb.count } end
    local most, why = 0, nil
    if base.rank > GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL) then
        why = "Needs Solvent Proficiency " .. base.rank
    else
        most, why = GetMaxIterationsPossibleForAlchemyItem(At(base, some))
        why = most < 1 and Craft.Reason(why) or nil
    end
    local each = zo_max(GetAlchemyResultQuantity(base.bag, base.slot, 1) or 1, 1)
    return { title = title .. (each > 1 and string.format(", %d each time", each) or ""), name = title, each = each, uses = uses, most = most, why = why, verb = "Mix %d",
        cost = function(n) return GetCostToCraftAlchemyItem(base.bag, base.slot, n) end,
        run = function(n)
            local a, b, c, d, e, f, g, h = At(base, some)
            CraftAlchemyItem(a, b, c, d, e, f, g, h, n)
        end }
end

function S.Plan(item)
    if not item.base then return { title = item.name, uses = {}, most = 0, why = item.poison and "You have no oil for poisons. Enemies drop it." or "You have no water for potions. It is found at springs and in water skins." } end
    local link = item.Link()
    local plan = PlanMix(item.base, item.mix.herbs, link and link ~= "" and Craft.Clean(GetItemLinkName(link)) or item.name)
    for _, herb in ipairs(item.mix.herbs) do if HUD.PRECIOUS_HERBS[herb.id] and plan.most > 0 then plan.why, plan.whyColour = herb.name .. " is worth a lot of gold.", Craft.GOLD end end
    return plan
end

function S.PlanTicked(some)
    if #some < 2 then return { title = some[1].name, uses = {}, most = 0, why = "Tick another herb to mix it with.", whyColour = Craft.NOTE } end
    local base = Solvent(state.mixPoison == true)
    if not base then return { title = "Nothing to mix them in", uses = {}, most = 0, why = state.mixPoison and "You have no oil." or "You have no water." } end
    local effects = Effects(some)
    local plan = PlanMix(base, some, #effects > 0 and Craft.Clean(table.concat(effects, ", ")) or "A mix with no effect that you know")
    if #effects == 0 and plan.most > 0 then
        plan.why, plan.whyColour, plan.most, plan.single, plan.ask = "Effects that they share are learned. If there are none, the herbs are lost.", Craft.GOLD, 1, true, "Really try it?"
    end
    return plan
end

function S.Start()
    S.Read()
    local first = wanted[1]
    if not first or not first.base then return end
    state.effect = nil
    state.solvent[first.base.poison] = first.base.id
    return first.base.poison and POISONS or POTIONS, true
end
