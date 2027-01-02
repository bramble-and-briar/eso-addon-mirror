-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The alchemy station: potions and poisons by what they do. From the herbs that are there it works
-- out every mix and shows the best way to each, every other way, and which mixes teach something.
-- The same window opens anywhere as a planner (/herald potions). It needs no other addon.
local HUD = BlackmoonHerald
local Craft = HUD.Craft
local EM = EVENT_MANAGER
local STRIDE = 5 -- the game gives five things for each effect of a herb
local SHOWN = 300 -- rows at most; a search or the choices above narrow the rest
local EFFECT_SLOTS = 4
local BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }
local HERBS_FROM = { bag = { [BAG_BACKPACK] = true, [BAG_VIRTUAL] = true }, bank = { [BAG_BANK] = true, [BAG_SUBSCRIBER_BANK] = true } }

-- What each herb can do, for the effects that the game still hides from you and for herbs that you
-- don't have (game version 101051). What the game itself says about a herb always wins.
local HERBS = {
    [30148] = "Ravage Magicka, Heal Absorption, Restore Health, Invisible", -- Blue Entoloma
    [30149] = "Fracture, Ravage Health, Force, Ravage Stamina", -- Stinkhorn
    [30151] = "Ravage Health, Ravage Magicka, Ravage Stamina, Entrapment", -- Emetic Russula
    [30152] = "Breach, Ravage Health, Increase Power, Ravage Magicka", -- Violet Coprinus
    [30153] = "Enervation, Speed, Invisible, Unstoppable", -- Namira's Rot
    [30154] = "Enervation, Ravage Magicka, Increase Spell Resist, Detection", -- White Cap
    [30155] = "Ravage Stamina, Restore Health, Hindrance, Cowardice", -- Luminous Russula
    [30156] = "Cowardice, Ravage Stamina, Increase Armor, Enervation", -- Imp Stool
    [30157] = "Restore Stamina, Increase Power, Heal Absorption, Speed", -- Blessed Thistle
    [30158] = "Force, Restore Magicka, Breach, Critical", -- Lady's Smock
    [30159] = "Critical, Hindrance, Detection, Unstoppable", -- Wormwood
    [30160] = "Increase Spell Resist, Restore Health, Mending, Restore Magicka", -- Bugloss
    [30161] = "Restore Magicka, Increase Power, Ravage Health, Detection", -- Corn Flower
    [30162] = "Increase Power, Restore Stamina, Fracture, Critical", -- Dragonthorn
    [30163] = "Increase Armor, Restore Health, Cowardice, Restore Stamina", -- Mountain Flower
    [30164] = "Restore Health, Restore Magicka, Restore Stamina, Unstoppable", -- Columbine
    [30165] = "Ravage Health, Uncertainty, Invisible, Heal Absorption", -- Nirnroot
    [30166] = "Restore Health, Critical, Entrapment, Damage Shield", -- Water Hyacinth
    [77581] = "Fracture, Uncertainty, Detection, Mending", -- Torchbug Thorax
    [77583] = "Breach, Increase Armor, Protection, Vitality", -- Beetle Scuttle
    [77584] = "Hindrance, Invisible, Damage Shield, Defile", -- Spider Egg
    [77585] = "Restore Health, Damage Shield, Lingering Health, Vitality", -- Butterfly Wing
    [77587] = "Ravage Stamina, Vulnerability, Gradual Ravage Health, Vitality", -- Fleshfly Larva
    [77589] = "Vexation, Speed, Vulnerability, Lingering Health", -- Scrib Jelly
    [77590] = "Ravage Health, Protection, Gradual Ravage Health, Defile", -- Nightshade
    [77591] = "Increase Spell Resist, Increase Armor, Protection, Defile", -- Mudcrab Chitin
    [139019] = "Mending, Speed, Vitality, Protection", -- Powdered Mother of Pearl
    [139020] = "Increase Spell Resist, Hindrance, Vulnerability, Defile", -- Clam Gall
    [150669] = "Timidity, Ravage Magicka, Vexation, Detection", -- Chaurus Egg
    [150670] = "Timidity, Ravage Health, Restore Magicka, Protection", -- Vile Coagulant
    [150671] = "Restore Magicka, Uncertainty, Heroism, Speed", -- Dragon Rheum
    [150672] = "Timidity, Force, Gradual Ravage Health, Restore Health", -- Crimson Nirnroot
    [150731] = "Lingering Health, Restore Stamina, Heroism, Defile", -- Dragon's Blood
    [150789] = "Heroism, Vulnerability, Invisible, Vitality", -- Dragon's Bile
    [224357] = "Heroism, Increase Power, Mending, Damage Shield", -- Cultivated Cryptpods
    [224358] = "Defile, Heal Absorption, Cowardice, Entrapment", -- Daedra-Blood Maggots
    [224359] = "Heroism, Restore Stamina, Force, Detection", -- Fossilized Verminous Bones
    [224360] = "Vexation, Heal Absorption, Defile, Breach", -- Winter's Grave Tongue
}
-- Effects that cancel each other.
local OPPOSITE = {}
for a, b in pairs({
    ["restore health"] = "ravage health", ["restore magicka"] = "ravage magicka", ["restore stamina"] = "ravage stamina",
    ["increase armor"] = "fracture", ["increase spell resist"] = "breach", ["increase power"] = "cowardice", ["critical"] = "uncertainty",
    ["force"] = "enervation", ["mending"] = "vexation", ["damage shield"] = "heal absorption", ["speed"] = "hindrance",
    ["unstoppable"] = "entrapment", ["invisible"] = "detection", ["vitality"] = "defile", ["protection"] = "vulnerability",
    ["heroism"] = "timidity", ["lingering health"] = "gradual ravage health",
}) do OPPOSITE[a], OPPOSITE[b] = b, a end

-- Effects that hurt: good in a poison, seldom wanted in a potion.
local HARM = { "ravage", "fracture", "breach", "maim", "cowardice", "defile", "enervation", "entrapment", "hindrance", "uncertainty", "vulnerability", "timidity", "vexation", "absorption" }
local function Harms(name)
    for _, word in ipairs(HARM) do if name:find(word, 1, true) then return true end end
    return false
end

local function Key(name) return zo_strlower(Craft.Clean(name)) end
local function Rank() return GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL) end

-- Solvents and herbs that are there ---------------------------------------------------------------
local solvents, herbs, byId, wanted, third = {}, {}, {}, {}, false
local label = {} -- effect in small letters -> its name as the game writes it

-- Things that the addons FCO ItemSaver and Item Saver keep safe are left alone.
local function Protected(bag, slot)
    if FCOIS and FCOIS.IsAlchemyDestroyLocked and FCOIS.IsAlchemyDestroyLocked(bag, slot) then return true end
    return ItemSaver_IsItemSaved ~= nil and ItemSaver_IsItemSaved(bag, slot) or false
end

-- The effects that the game shows, then the ones it hides, as far as our list agrees with the game.
local function Learn(herb, known)
    herb.traits, herb.has, herb.unknown = {}, {}, EFFECT_SLOTS
    local function Add(name, cancels, guess)
        local key = Key(name)
        if herb.has[key] then return end
        label[key] = not guess and name or label[key] or name
        local trait = { key = key, cancels = cancels and cancels ~= "" and Key(cancels) or OPPOSITE[key], guess = guess }
        herb.traits[#herb.traits + 1], herb.has[key] = trait, trait
        if not guess then herb.unknown = herb.unknown - 1 end
    end
    for _, trait in ipairs(known) do Add(trait[1], trait[2]) end
    local list = HERBS[herb.id]
    if not list or herb.unknown == 0 or GetCVar("language.2") ~= "en" then return end
    local all, agree = {}, 0
    for name in list:gmatch("[^,]+") do all[#all + 1] = name:match("^%s*(.-)%s*$") end
    for _, name in ipairs(all) do if herb.has[Key(name)] then agree = agree + 1 end end
    if agree == #herb.traits then for _, name in ipairs(all) do Add(name, nil, true) end end
end

local function KnownInBag(bag, slot)
    local list = {}
    local function Take(...)
        for i = 1, EFFECT_SLOTS do
            local name, _, _, cancels = select((i - 1) * STRIDE + 1, ...)
            if name and name ~= "" then list[#list + 1] = { name, cancels } end
        end
    end
    Take(GetAlchemyItemTraits(bag, slot))
    return list
end

local function KnownByLink(link)
    local list = {}
    for i = 1, EFFECT_SLOTS do
        local known, name = GetItemLinkReagentTraitInfo(link, i)
        if known and name and name ~= "" then list[#list + 1] = { name } end
    end
    return list
end

-- from: "all", "bag", "bank", or "lack", which adds the herbs that you don't have.
local function ReadStock(from)
    solvents, herbs, byId = {}, {}, {}
    local allowed = HERBS_FROM[from]
    Craft.EachItem(BAGS, function(bag, slot)
        local craft, kind, rank, level, champion = GetItemCraftingInfo(bag, slot)
        if craft ~= CRAFTING_TYPE_ALCHEMY or Protected(bag, slot) or allowed and kind == ITEMTYPE_REAGENT and not allowed[bag] then return end
        local id, count = GetItemId(bag, slot), GetSlotStackSize(bag, slot)
        local thing = byId[id]
        if thing then
            thing.count = thing.count + count
            return
        end
        if IsAlchemySolvent(kind) then
            thing = { value = id, poison = kind == ITEMTYPE_POISON_BASE, rank = rank or 0, level = level or 1, champion = champion or 0 }
            solvents[#solvents + 1] = thing
        elseif kind == ITEMTYPE_REAGENT then
            thing = {}
            herbs[#herbs + 1] = thing
        else
            return
        end
        thing.key, thing.id, thing.bag, thing.slot, thing.count = id, id, bag, slot, count
        thing.name, thing.icon, thing.link = Craft.Clean(GetItemName(bag, slot)), (GetItemInfo(bag, slot)), GetItemLink(bag, slot)
        byId[id] = thing
        if not thing.rank then Learn(thing, KnownInBag(bag, slot)) end
    end)
    if from == "lack" then
        for id in pairs(HERBS) do
            if not byId[id] then
                local link = string.format("|H0:item:%d%s|h|h", id, (":0"):rep(20))
                local herb = { key = id, id = id, count = 0, name = Craft.Clean(GetItemLinkName(link)), icon = GetItemLinkIcon(link), link = link }
                herbs[#herbs + 1], byId[id] = herb, herb
                Learn(herb, KnownByLink(link))
            end
        end
    end
    table.sort(herbs, function(a, b) return a.name < b.name end)
    table.sort(solvents, function(a, b) return a.level + a.champion > b.level + b.champion end)
end

-- Every mix ------------------------------------------------------------------------------------------
-- What two of the herbs share works, unless another one cancels it.
local function Combine(some)
    local a, b, c = some[1], some[2], some[3]
    local effects, teach, all = {}, {}, false
    local function Try(first, second, other)
        for _, trait in ipairs(first.traits) do
            local key, against = trait.key, trait.cancels
            if second.has[key] and not (other and other ~= c and other.has[key])
                and not (against and (a.has[against] or b.has[against] or c and c.has[against])) then
                effects[#effects + 1] = key
                if c and a.has[key] and b.has[key] and c.has[key] then all = true end
                for _, herb in ipairs(some) do if herb.has[key] and herb.has[key].guess then teach[#teach + 1] = { herb, key } end end
            end
        end
    end
    Try(a, b, c)
    if c then
        Try(a, c, b)
        Try(b, c, a)
    end
    table.sort(effects, function(x, y) return label[x] < label[y] end)
    return effects, teach, all
end

local combos, made = {}, nil -- kept until a herb or an effect is new, as there can be thousands
local function Titled(effects)
    local names = {}
    for i, key in ipairs(effects) do names[i] = label[key] end
    return table.concat(names, ", ")
end

local function BuildCombos(size)
    local sign = { size }
    for _, herb in ipairs(herbs) do
        sign[#sign + 1] = herb.id
        for _, trait in ipairs(herb.traits) do sign[#sign + 1] = trait.key .. (trait.guess and "?" or "") end
    end
    sign = table.concat(sign, ";")
    if sign == made then return end
    combos, made = {}, sign
    local shares, pair = {}, {}
    local function Add(...)
        local some = { ... }
        local effects, teach, all = Combine(some)
        if #effects == 0 then return end
        local combo = { ids = {}, set = {}, effects = effects, harms = false, teach = {} }
        local names = {}
        for i, herb in ipairs(some) do combo.ids[i], names[i] = herb.id, herb.name end
        for _, key in ipairs(effects) do
            combo.set[key] = true
            combo.harms = combo.harms or Harms(key)
        end
        combo.name, combo.about = Titled(effects), table.concat(names, " + ")
        for i, t in ipairs(teach) do combo.teach[i] = t[2] end
        return combo, all
    end
    for i, a in ipairs(herbs) do
        shares[a], pair[a] = {}, {}
        for j = 1, #herbs do
            for _, trait in ipairs(a.traits) do if herbs[j] ~= a and herbs[j].has[trait.key] then shares[a][herbs[j]] = true end end
        end
    end
    for i = 1, #herbs do
        for j = i + 1, #herbs do
            local a, b = herbs[i], herbs[j]
            if shares[a][b] then
                local combo = Add(a, b)
                if combo then combos[#combos + 1], pair[a][b] = combo, combo.name end
            end
        end
    end
    if size < 3 then return end
    for i = 1, #herbs do
        for j = i + 1, #herbs do
            for k = j + 1, #herbs do
                local a, b, c = herbs[i], herbs[j], herbs[k]
                if shares[a][b] or shares[a][c] or shares[b][c] then
                    local combo, all = Add(a, b, c)
                    -- A third herb that adds nothing is only wasted.
                    if combo and (all or combo.name ~= pair[a][b] and combo.name ~= pair[a][c] and combo.name ~= pair[b][c]) then combos[#combos + 1] = combo end
                end
            end
        end
    end
end

local function Some(combo)
    local some = {}
    for i, id in ipairs(combo.ids) do some[i] = byId[id] end
    return some
end

-- How many of it the herbs allow, and how good a way it is: known effects, few herbs, plenty of
-- them, and nothing that is worth a lot of gold.
local function Weigh(combo)
    local least, worth = math.huge, -#combo.ids * 100000
    for _, id in ipairs(combo.ids) do
        least = zo_min(least, byId[id].count)
        if HUD.PRECIOUS_HERBS[id] then worth = worth - 1000000 end
    end
    if #combo.teach > 0 then worth = worth - 10000000 end
    if least < 1 then worth = worth - 100000000 end
    return least, worth + zo_min(least, 9999)
end

-- The writs: the daily ones name one effect and a solvent, the master writs three effects.
local function ReadWrits()
    wanted = {}
    for _, n in ipairs(HUD.WritNeeds()) do
        if n.craft == CRAFTING_TYPE_ALCHEMY and not n.bring then
            local base
            for _, s in ipairs(solvents) do if IsAlchemySolventForItemAndMaterialId(s.bag, s.slot, n.id, n.material) then base = s end end
            local trait = not n.master and GetTraitIdFromBasePotion(n.id)
            local able, best, most = {}, nil, nil
            for _, herb in ipairs(herbs) do
                if herb.count > 0 then
                    if n.master then able[herb.id] = DoesAlchemyItemHaveKnownEncodedTrait(herb.bag, herb.slot, n.effects)
                    elseif trait and trait ~= 0 then able[herb.id] = DoesAlchemyItemHaveKnownTrait(herb.bag, herb.slot, trait) end
                end
            end
            for _, combo in ipairs(combos) do
                local fits = #combo.effects == (n.master and 3 or 1) and (not n.master or #combo.ids == 3 and third and base ~= nil)
                for _, id in ipairs(combo.ids) do fits = fits and able[id] end
                if fits then
                    local _, worth = Weigh(combo)
                    if not most or worth > most then
                        if n.master then
                            local h = Some(combo)
                            fits = GetAlchemyResultingItemIdIfKnown(base.bag, base.slot, h[1].bag, h[1].slot, h[2].bag, h[2].slot, h[3].bag, h[3].slot, n.effects) == n.id
                        end
                        if fits then best, most = combo, worth end
                    end
                end
            end
            if best then wanted[#wanted + 1] = { combo = best, count = n.count, base = base, poison = base ~= nil and base.poison, master = n.master } end
        end
    end
end

-- One window: at the station, or anywhere as a planner ---------------------------------------------------

local function Build(S, away)
local POTIONS, POISONS, RECIPES, LEARN, FAVOURITES, MIX, FURNITURE = 1, 2, 3, 4, 5, 6, 7
S.craft, S.away = CRAFTING_TYPE_ALCHEMY, away
S.hint, S.manyHint = "Click one to see what it takes.", "Tick the herbs to mix."
S.choices = { "Potions", "Poisons", "Every recipe", "Learn effects", "Favorites", "Mix yourself", not away and "Furnishings" or nil }
S.game = {}
Craft.Station(S)
local state = S.state
state.solvent, state.with, state.without, state.herbs = {}, {}, {}, {}
local last -- the potion that was looked at last: its recipes come first

function S.Read()
    third = GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_THIRD_SLOT) ~= 0
    ReadStock(state.from or "all")
    BuildCombos((third or state.size == "plan") and 3 or 2)
    ReadWrits()
end

-- The chosen solvent, else the best one that you can make and drink. To learn, the lowest will do.
local function Solvent(poison)
    local rank = Rank()
    local level, champion = GetUnitLevel("player"), GetUnitEffectiveChampionPoints("player")
    local best, able, any
    for _, s in ipairs(solvents) do
        if s.poison == poison then
            if s.id == state.solvent[poison] then return s end
            any = s
            if s.rank <= rank then
                able = s
                if s.level <= level and s.champion <= champion then best = best or s end
            end
        end
    end
    if S.window and S.window.chosen == LEARN then return able or any end
    return best or able or any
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
                    s.right, s.about, s.grey = s.count .. " in stock", "For " .. (poison and "poisons" or "potions") .. " of " .. zo_strlower(Craft.Level(s.level, s.champion)), s.rank > Rank()
                    s.below = s.grey and "Needs Solvent Proficiency " .. s.rank or ""
                    list[#list + 1] = s
                end
            end
            return list
        end,
        get = function() local s = Solvent(poison) return s and s.id end,
        set = function(value) state.solvent[poison] = value end }
end

local function EffectNames()
    local names, seen = {}, {}
    for _, herb in ipairs(herbs) do
        for _, trait in ipairs(herb.traits) do
            local n = seen[trait.key]
            if not n then
                n = { key = trait.key, name = Craft.Clean(label[trait.key]), value = trait.key, many = 0 }
                seen[trait.key], names[#names + 1] = n, n
            end
            n.many = n.many + 1
        end
    end
    table.sort(names, function(a, b) return a.name < b.name end)
    for _, n in ipairs(names) do
        n.right = n.many == 1 and "1 herb" or n.many .. " herbs"
        n.grey = n.many < 2
    end
    return names
end

-- Several things can be ticked. other: what may not be ticked at the same time.
local function Ticks(name, set, none, plural, list, other)
    return { name = name, many = true,
        text = function()
            local count, one = 0, nil
            for key in pairs(set) do if key ~= "only" then count, one = count + 1, key end end
            if count == 0 then return none end
            if count > 1 then return (set.only and "Only " or "") .. count .. " " .. plural end
            return (set.only and "Only " or "") .. (byId[one] and byId[one].name or label[one] and Craft.Clean(label[one]) or "1 chosen")
        end,
        values = function()
            local values = list()
            for _, v in ipairs(values) do v.on = set[v.value] == true end
            table.insert(values, 1, { key = "", name = none })
            return values
        end,
        get = function() end,
        set = function(value)
            if value == nil then for key in pairs(set) do set[key] = nil end return end
            set[value] = not set[value] or nil
            if other then other[value] = nil end
        end }
end

local function Known(herb)
    local names, hidden = {}, {}
    for _, trait in ipairs(herb.traits) do
        local to = trait.guess and hidden or names
        to[#to + 1] = Craft.Clean(label[trait.key])
    end
    return table.concat(names, ", "), table.concat(hidden, ", ")
end

local function HerbNames()
    local list = { { key = "only", name = "Nothing but these", value = "only", about = "Else a recipe fits when one of them is in it." } }
    for _, herb in ipairs(herbs) do
        list[#list + 1] = { key = herb.id, name = herb.name, value = herb.id, icon = herb.icon, link = herb.link, about = (Known(herb)),
            right = herb.count > 0 and herb.count .. " in stock" or "You have none", grey = herb.count < 1 }
    end
    return list
end

-- One of a few fixed things: { value, name, explanation }
local function Pick(name, key, list)
    return { name = name,
        text = function() for _, v in ipairs(list) do if v[1] == state[key] then return v[2] end end return list[1][2] end,
        values = function()
            local values = {}
            for i, v in ipairs(list) do values[i] = { key = i, name = v[2], value = v[1], about = v[3] } end
            return values
        end,
        get = function() return state[key] end, set = function(value) state[key] = value end }
end

local KINDS = { { false, "Potion" }, { true, "Poison" } }
local FROM = { { nil, "All that you have", "Your bag, your bank and your craft bag." }, { "bag", "Only the bag", "Your bag and your craft bag." }, { "bank", "Only the bank" }, { "lack", "Also what you lack", "Shows what you could mix if you had every herb." } }
local SIZE = { { nil, "Up to three" }, { 2, "Only two" }, { "plan", "Plan with three", "As if you had the third place for herbs, from the skill Laboratory Use." } }

function S.Options(choice)
    local options = {}
    if state.kind == nil then state.kind = false end
    if choice == MIX then
        options[1] = Pick("Make a", "kind", KINDS)
        options[2] = SolventOption(state.kind, state.kind and "Oil" or "Water")
        options[3] = Ticks("With the effects", state.with, "Any effect", "effects", EffectNames, state.without)
        options[4] = Pick("Sorted by", "order", { { nil, "Name" }, { "count", "How many you have" } })
        options[5] = Pick("Herbs from", "from", { FROM[1], FROM[2], FROM[3] })
        return options
    end
    if choice == POTIONS or choice == LEARN or choice == FAVOURITES then options[#options + 1] = SolventOption(false, "Water for potions") end
    if choice == POISONS or choice == FAVOURITES then options[#options + 1] = SolventOption(true, "Oil for poisons") end
    if choice == RECIPES then options[#options + 1] = Pick("Make a", "kind", KINDS) end
    if choice ~= FAVOURITES then
        options[#options + 1] = Ticks("With the effects", state.with, "Any effect", "effects", EffectNames, state.without)
        options[#options + 1] = Ticks("Without the effects", state.without, "None left out", "effects", EffectNames, state.with)
        options[#options + 1] = Ticks("With the herbs", state.herbs, "Any herb", "herbs", HerbNames)
        options[#options + 1] = Pick("How many herbs", "size", SIZE)
    end
    options[#options + 1] = Pick("Herbs from", "from", FROM)
    return options
end

-- Whether a recipe fits what is chosen above the list.
local function Fits(combo)
    if state.size == 2 and #combo.ids > 2 then return false end
    for key in pairs(state.with) do if not combo.set[key] then return false end end
    for key in pairs(state.without) do if combo.set[key] then return false end end
    local asked, found, others = false, false, false
    for id in pairs(state.herbs) do asked = asked or id ~= "only" end
    if not asked then return true end
    for _, id in ipairs(combo.ids) do if state.herbs[id] then found = true else others = true end end
    return found and not (others and state.herbs.only)
end

local function At(base, some)
    return base.bag, base.slot, some[1].bag, some[1].slot, some[2].bag, some[2].slot, some[3] and some[3].bag, some[3] and some[3].slot
end

local function Lacking(some)
    local names = {}
    for _, herb in ipairs(some) do if herb.count < 1 then names[#names + 1] = herb.name end end
    if #names == 0 then return end
    return "You lack " .. table.concat(names, ", "), #names == 1 and "You lack " .. names[1] or "You lack " .. #names .. " of the herbs"
end

-- Why it can't be mixed whatever the stock is.
local function Barred(base, count)
    if base and base.rank > Rank() then return "Needs Solvent Proficiency " .. base.rank end
    if count > 2 and not third then return "Needs the third place, skill Laboratory Use" end
end

local function Lesson(combo)
    local names, seen = {}, {}
    for _, key in ipairs(combo.teach) do
        if not seen[key] then seen[key], names[#names + 1] = true, Craft.Clean(label[key]) end
    end
    return "Teaches " .. table.concat(names, ", "), #names == 1 and "Teaches " .. names[1] or "Teaches " .. #names .. " effects"
end

-- way: a row for this very recipe, else for the potion with its best recipe.
local function Row(combo, poison, way, ways, writ)
    local some, base, chosen = Some(combo), Solvent(poison), S.window.chosen
    local least = Weigh(combo)
    local fav = "alchemy:" .. (poison and "poison:" or "potion:") .. (way and table.concat(combo.ids, "-") or combo.name)
    local possible, barred, lacks = base and zo_min(least, base.count) or 0, Barred(base, #combo.ids), select(2, Lacking(some))
    local note = writ and string.format("Your %s wants %d%s", writ.master and "master writ" or "writ", writ.count, writ.base and writ.base ~= base and " with " .. writ.base.name or "")
        or barred or lacks or #combo.teach > 0 and select(2, Lesson(combo)) or ways and ways > 1 and "best of " .. ways .. " ways" or ""
    local item = { key = fav, fav = fav, combo = combo, poison = poison, base = base, some = some, writ = writ and writ.count,
        name = (chosen == FAVOURITES and (poison and "Poison: " or "Potion: ") or "") .. Craft.Clean(combo.name), about = combo.about,
        right = barred and "Not possible" or base and possible .. " possible" or poison and "No oil" or "No water", grey = possible < 1 or barred ~= nil,
        below = note, belowColour = (writ or not barred and not lacks and #combo.teach > 0) and Craft.GOLD or nil }
    function item.Link()
        if not base or lacks then return end
        local a, b, c, d, e, f, g, h = At(base, some)
        return (GetAlchemyResultingItemLink(a, b, c, d, e, f, g, h, LINK_STYLE_DEFAULT))
    end
    item.icon = base and base.icon or some[1].icon
    item.first = writ and base and zo_ceil(writ.count / zo_max(GetAlchemyResultQuantity(base.bag, base.slot, 1) or 1, 1)) or 1
    return item
end

local function WritFor(name, poison)
    for _, w in ipairs(wanted) do if w.combo.name == name and w.poison == poison then return w end end
end

local function Search(combo, poison)
    return S.Matches(combo.name, combo.about, S.window.chosen == FAVOURITES and (poison and "poison" or "potion") or nil)
end

-- Potions or poisons: one row for each, with its best recipe.
local function AddBest(rows, poison, only)
    local groups = {}
    for _, combo in ipairs(combos) do
        local fits
        if only then fits = only[combo.name] else fits = Fits(combo) end
        if fits then
            local _, worth = Weigh(combo)
            local g = groups[combo.name]
            if not g then
                g = { ways = 0 }
                groups[combo.name] = g
            end
            g.ways = g.ways + 1
            if not g.worth or worth > g.worth then g.worth, g.combo = worth, combo end
        end
    end
    for name, g in pairs(groups) do
        if Search(g.combo, poison) then
            local writ = WritFor(name, poison)
            local combo = writ and writ.combo or g.combo
            rows[#rows + 1] = { combo, poison, false, g.ways, writ, name = name,
                sort = writ and 0 or #combo.teach > 0 and 3 or combo.harms == poison and 1 or 2 }
        end
    end
end

local function List(choice)
    local rows = {}
    if choice == POTIONS or choice == POISONS then
        AddBest(rows, choice == POISONS)
    elseif choice == FAVOURITES then
        for _, poison in ipairs({ false, true }) do
            local start = "alchemy:" .. (poison and "poison:" or "potion:")
            local names = {}
            for _, combo in ipairs(combos) do
                if HUD.sv.craftFavourites[start .. combo.name] then names[combo.name] = true end
                if HUD.sv.craftFavourites[start .. table.concat(combo.ids, "-")] and Search(combo, poison) then
                    rows[#rows + 1] = { combo, poison, true, name = combo.name, sort = 2 }
                end
            end
            if next(names) then AddBest(rows, poison, names) end
        end
    else
        for _, combo in ipairs(combos) do
            if Fits(combo) and (choice == RECIPES or #combo.teach > 0) and Search(combo) then
                local least, worth = Weigh(combo)
                local row = { combo, choice == RECIPES and state.kind == true, true, name = combo.name }
                if choice == RECIPES then
                    row.sort, row.worth = combo.name == last and 1 or #combo.teach > 0 and 3 or 2, -worth
                else -- what teaches most comes first; what you can't mix now, last
                    row.sort = #combo.ids / 10 - #combo.teach + (least < 1 and 100 or 0)
                    for _, id in ipairs(combo.ids) do if HUD.PRECIOUS_HERBS[id] then row.sort = row.sort + 50 end end
                    row.worth = -least
                end
                rows[#rows + 1] = row
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.sort ~= b.sort then return a.sort < b.sort end
        if choice ~= LEARN and a.name ~= b.name then return a.name < b.name end
        if (a.worth or 0) ~= (b.worth or 0) then return (a.worth or 0) < (b.worth or 0) end
        return a[1].about < b[1].about
    end)
    local items = {}
    for i = 1, zo_min(#rows, SHOWN) do items[i] = Row(unpack(rows[i], 1, 5)) end
    if #rows > SHOWN then items[SHOWN + 1] = { key = "more", more = true, name = "There are " .. #rows - SHOWN .. " more", about = "Search, or choose effects or herbs above, to see them.", grey = true } end
    return items
end

function S.List(choice)
    if choice ~= MIX then return List(choice) end
    local items = {}
    for _, herb in ipairs(herbs) do
        local names, hidden = Known(herb)
        local fits = herb.count > 0
        for key in pairs(state.with) do fits = fits and herb.has[key] ~= nil end
        if fits and S.Matches(herb.name, names, hidden) then
            herb.about = names ~= "" and names or "None of its effects is known yet"
            herb.right = herb.count .. " in stock"
            herb.below = herb.unknown == 0 and "" or hidden ~= "" and herb.unknown < 3 and "To find out: " .. hidden or herb.unknown .. (herb.unknown == 1 and " effect" or " effects") .. " to find out"
            herb.belowColour = Craft.GOLD
            items[#items + 1] = herb
        end
    end
    if state.order == "count" then table.sort(items, function(a, b) return a.count == b.count and a.name < b.name or a.count > b.count end) end
    return items
end

function S.Many(choice) return choice == MIX and { most = third and 3 or 2 } or nil end

function S.Empty(choice)
    if choice == FAVOURITES then return "No favorites that your herbs allow. Click the star behind a potion or a recipe to keep it here." end
    if #herbs < 2 then return "You need at least two different herbs. They grow beside most roads." end
    if next(state.with) or next(state.without) or next(state.herbs) or state.size == 2 then return "Nothing fits what you chose above. The first line of each choice takes it back." end
    if choice == LEARN then
        for _, herb in ipairs(herbs) do if herb.unknown > 0 then return "None of these herbs can teach each other something new. Try herbs that you lack." end end
        return "You know every effect of these herbs."
    end
    return "None of your herbs share an effect. Choose to see also what you lack."
end

local function PlanMix(base, some, title, combo)
    local uses = { { base.name, 1, base.count } }
    for _, herb in ipairs(some) do uses[#uses + 1] = { herb.name, 1, herb.count } end
    local most, colour = 0, nil
    local why = Barred(base, #some) or (Lacking(some))
    if not why and away then
        why, colour = "Mix it at an alchemy station.", Craft.NOTE
    elseif not why then
        most, why = GetMaxIterationsPossibleForAlchemyItem(At(base, some))
        why = most < 1 and Craft.Reason(why) or nil
    end
    if (most > 0 or away) and combo and (not why or colour) then
        for _, herb in ipairs(some) do if HUD.PRECIOUS_HERBS[herb.id] then why, colour = herb.name .. " is worth a lot of gold.", Craft.GOLD end end
        if not colour or colour == Craft.NOTE then if #combo.teach > 0 then why, colour = (Lesson(combo)), Craft.GOLD end end
    end
    local each = zo_max(GetAlchemyResultQuantity(base.bag, base.slot, 1) or 1, 1)
    return { title = title .. (each > 1 and string.format(", %d each time", each) or ""), name = title, each = each, uses = uses, most = most, why = why, whyColour = colour, verb = "Mix %d",
        cost = function(n) return GetCostToCraftAlchemyItem(base.bag, base.slot, n) end,
        run = function(n)
            local a, b, c, d, e, f, g, h = At(base, some)
            CraftAlchemyItem(a, b, c, d, e, f, g, h, n)
        end }
end

function S.Plan(item)
    if item.more then return { title = item.about, uses = {}, most = 0, colour = Craft.NOTE } end
    last = item.combo.name
    if not item.base then return { title = item.name, uses = {}, most = 0, why = item.poison and "You have no oil for poisons. Enemies drop it." or "You have no water for potions. It is found at springs and in water skins." } end
    local link = item.Link()
    return PlanMix(item.base, item.some, link and link ~= "" and Craft.Clean(GetItemLinkName(link)) or item.name, item.combo)
end

function S.PlanTicked(some)
    if #some < 2 then return { title = some[1].name, uses = {}, most = 0, why = "Tick another herb to mix it with.", whyColour = Craft.NOTE } end
    local base = Solvent(state.kind == true)
    if not base then return { title = "Nothing to mix them in", uses = {}, most = 0, why = state.kind and "You have no oil." or "You have no water." } end
    local effects, teach = Combine(some)
    local combo = { teach = {} }
    for i, t in ipairs(teach) do combo.teach[i] = t[2] end
    local plan = PlanMix(base, some, #effects > 0 and Craft.Clean(Titled(effects)) or "A mix with no effect that you know", combo)
    if #effects == 0 and plan.most > 0 then
        plan.why, plan.whyColour, plan.most, plan.single, plan.ask = "Effects that they share are learned. If there are none, the herbs are lost.", Craft.GOLD, 1, true, "Really try it?"
    end
    return plan
end

function S.Start()
    S.Read()
    local first = wanted[1]
    if not first or not first.base then return end
    for _, set in ipairs({ state.with, state.without, state.herbs }) do for key in pairs(set) do set[key] = nil end end
    if state.size == 2 then state.size = nil end
    state.solvent[first.base.poison] = first.base.id
    return first.base.poison and POISONS or POTIONS, true
end
if not away then Craft.Furnish(S, FURNITURE, ZO_ALCHEMY_MODE_RECIPES) end
end

-- At the station ------------------------------------------------------------------------------------
local S = { key = "alchemy", scene = "alchemy", name = "alchemy", title = "Alchemy",
    about = "Potions and poisons by what they do, with every recipe your herbs allow.",
    taken = "Waits: PotionMaker works at this station. Switch it off to see ours." }
Build(S, false)
function S.Taken() return PotMaker ~= nil end
function S.Game() return ALCHEMY end
function S.Keys() return ALCHEMY.keybindStripDescriptor end
function S.GoTo(what) if what then ZO_MenuBar_SelectDescriptor(ALCHEMY.modeBar, what) end end
function S.LeaveRecipes() if ALCHEMY.mode == ZO_ALCHEMY_MODE_RECIPES then ZO_MenuBar_SelectDescriptor(ALCHEMY.modeBar, ZO_ALCHEMY_MODE_CREATION) end end

-- What a mix brought, behind "Made: ...": the effects that it taught and the experience.
EM:RegisterForEvent("BlackmoonHeraldAlchemyLearned", EVENT_CRAFT_COMPLETED, Craft.Guard(function(_, craft)
    if craft ~= CRAFTING_TYPE_ALCHEMY or not S.making then return end
    local names, seen = {}, {}
    for i = 1, GetNumLastCraftingResultLearnedTraits() do
        local name = Craft.Clean((GetLastCraftingResultLearnedTraitInfo(i)))
        if not seen[name] then seen[name], names[#names + 1] = true, name end
    end
    if #names > 0 then S.making = S.making .. ". Learned: " .. table.concat(names, ", ") end
end))
EM:RegisterForEvent("BlackmoonHeraldAlchemySkill", EVENT_SKILL_XP_UPDATE, Craft.Guard(function(_, _, _, reason, _, before, now)
    if not S.making or reason ~= PROGRESS_REASON_TRADESKILL and reason ~= PROGRESS_REASON_TRADESKILL_TRAIT then return end
    local gained = now - before
    if gained > 0 then S.making = string.format("%s. Alchemy +%d", S.making, gained) end
end))

-- The planner, away from the station -----------------------------------------------------------------
local P = { key = "potions", name = "potions", title = "Potions", about = "Every potion and poison your herbs allow, away from the station." }
Build(P, true)
function P.Taken() return false end

function HUD.TogglePotions(delay)
    local function Open()
        if HUD.CraftWindow() then return end -- a station is open
        if not P.window then P.Create() end
        if not P.window:IsHidden() then return HUD.HideWindow(P.window) end
        HUD.ShowWindow(P.window)
        P.Opened()
    end
    if delay and delay > 0 then zo_callLater(Craft.Guard(Open), delay) else Craft.Guard(Open)() end
end
