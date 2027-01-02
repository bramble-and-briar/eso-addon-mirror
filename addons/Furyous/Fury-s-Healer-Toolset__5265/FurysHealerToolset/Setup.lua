-- Fury's Healer Toolset - Setup check (a tab of the Healer Toolset window). Outcomes, not recipes: it
-- never names a skill, set or champion star you should use. It reads your own bars, passives, gear and
-- stars from the game's own text and says what kinds of things they do, the way Tank Toolset says
-- "taunt" without saying which one. Nothing here is a hand-kept list: names show only for things you
-- already have.

local HT = FurysHealerToolset
local SU = {}
HT.Setup = SU

local CHECK = LibFury.RoleTest.Mark(true)      -- the same check mark as everywhere in the role toolsets
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local KIND_ORDER = { "burst", "hot", "ground", "shield", "area", "single" }
local KIND_NAME = {
    burst = SI_FURYSHEALERTOOLSET_SETUP_BURST, hot = SI_FURYSHEALERTOOLSET_SETUP_HOT, ground = SI_FURYSHEALERTOOLSET_SETUP_GROUND,
    shield = SI_FURYSHEALERTOOLSET_SETUP_SHIELD, area = SI_FURYSHEALERTOOLSET_SETUP_AREA, single = SI_FURYSHEALERTOOLSET_SETUP_SINGLE,
}

local function Join(list)
    return table.concat(list, ", ")
end

-- Every slotted ability once, with the bars it is on: id -> { front = bool, back = bool }.
local function Slotted()
    local out, order = {}, {}
    LibFury.Loadout.EachSkill(function(id, _, bar)
        if not out[id] then
            out[id] = {}
            order[#order + 1] = id
        end
        out[id][bar == HOTBAR_CATEGORY_PRIMARY and "front" or "back"] = true
    end)
    return out, order
end

local function Name(id)
    return zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
end

-- Kinds of healing
local function DrawKinds(L, order)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_KINDS), "title")
    local byKind, kindsOf = {}, {}
    for _, kind in ipairs(KIND_ORDER) do byKind[kind] = {} end
    for _, id in ipairs(order) do
        local k = HT.Skills.Kinds(id)
        kindsOf[id] = k
        for _, kind in ipairs(k and KIND_ORDER or {}) do
            if k[kind] then table.insert(byKind[kind], Name(id)) end
        end
    end
    local none = false
    L.Heads(GetString(SI_LIBFURY_W_COUNT))
    for _, kind in ipairs(KIND_ORDER) do
        local names = byKind[kind]
        local name = GetString(KIND_NAME[kind])
        if #names > 0 then
            L.Row(name, { { tostring(#names), "good" } }, string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_COUNT), name, #names))
            L.Add("    " .. Join(names), "sub", 2)
        else
            none = true
            L.Row(name, { { "0", "muted" } }, string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_NONE_ON_BARS), name))
        end
    end
    if none then L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_YOUR_CALL), "sub", 2) end
    return kindsOf
end

-- What your setup gives the group
local function DrawGives(L, sk)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_GIVES), "title")
    local lists = { buff = {}, debuff = {}, synergy = {}, set = {} }
    local mine = {}
    for _, row in ipairs(sk.rows) do
        if lists[row.kind] then table.insert(lists[row.kind], row.name) end
        mine[row.name] = true
    end
    local heads = {
        { "buff", SI_FURYSHEALERTOOLSET_SETUP_BUFFS }, { "debuff", SI_LIBFURY_BOX_DEBUFFS },
        { "synergy", SI_FURYSHEALERTOOLSET_SETUP_SYNERGIES }, { "set", SI_FURYSHEALERTOOLSET_SETUP_SETS },
    }
    local any = false
    for _, head in ipairs(heads) do
        local list = lists[head[1]]
        if #list > 0 then
            if not any then L.Heads(GetString(SI_LIBFURY_W_COUNT)) end
            any = true
            L.Row(GetString(head[2]), { { tostring(#list), "good" } },
                string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_COUNT), GetString(head[2]), #list))
            L.Add("    " .. Join(list), "sub", 2)
        end
    end
    if not any then L.Add(GetString(SI_FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    -- The buffs your Group buffs box shows that nothing of yours gives.
    local missing = {}
    for _, line in ipairs(HT.HudLines("grid")) do
        -- Major and Minor effects only: a set name here would read as advice to wear it.
        local effect = string.find(line.key, "^Major ") or string.find(line.key, "^Minor ")
        local name = LibFury.Roles.EffectName(line.key)
        if effect and HT.LineOn("grid", line.key) and not mine[name] then missing[#missing + 1] = name end
    end
    if #missing > 0 then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_NOT_YOURS), Join(missing)))
        L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NOT_YOURS_SUB), "sub", 2)
    end
end

-- Your numbers: shown, not judged
local NUMBERS = { STAT_MAGICKA_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_SPELL_POWER, STAT_HEALING_DONE, STAT_HEALTH_MAX }

-- More facts (information only): your mundus stone's number with your Divines armor pieces.
-- The stone's own number comes from its text; each Divines piece adds the percent in its trait text.
local ARMOR_SLOTS = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS,
    EQUIP_SLOT_FEET }

-- The first number in a text, with its % sign if it has one. The text is put into English number form
-- first (LibFury.English), so "9,1 %" on a German, French, Spanish or Russian client reads as 9.1 and
-- not as 91.
local function FirstNumber(text)
    text = LibFury.English(text or "")
    local num, pct = string.match(text, "(%d[%d,%.]*)[%s\194\160]*(%%?)")
    if not num then return nil end
    num = string.gsub(string.gsub(num, ",", ""), "%.$", "")
    return tonumber(num), pct == "%"
end

local function DrawMundus(L)
    local divines, pieces = 0, 0
    for _, slot in ipairs(ARMOR_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local trait, text = GetItemLinkTraitInfo(link)
            if trait == ITEM_TRAIT_TYPE_ARMOR_DIVINES then
                pieces = pieces + 1
                divines = divines + (FirstNumber(text) or 0)
            end
        end
    end
    local found = false
    local names, ids = LibFury.Loadout.Mundus()
    for i, name in ipairs(names) do
        local base, isPct = FirstNumber(GetAbilityDescription(ids[i]))
        if base then
            found = true
            local value = base * (1 + divines / 100)
            local shown = isPct and (tostring(zo_round(value * 10) / 10) .. "%") or HT.Theme.Num(zo_round(value))
            local from = isPct and (tostring(base) .. "%") or HT.Theme.Num(base)
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_MUNDUS_LINE), name, from, pieces,
                tostring(zo_round(divines * 10) / 10) .. "%", shown))
        end
    end
    if not found then L.Add(GetString(SI_LIBFURY_SETUP_NO_MUNDUS), "sub") end
end

local function DrawNumbers(L, line)
    local T = HT.Theme
    L.Add(GetString(SI_LIBFURY_YOUR_NUMBERS), "title")
    L.Heads(GetString(SI_LIBFURY_H_NOW))
    for _, stat in ipairs(NUMBERS) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        local value = T.Num(GetPlayerStat(stat))
        if stat == STAT_HEALING_DONE then
            local _, _, percent = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_HEALING_DONE)
            value = zo_strformat(SI_STAT_VALUE_PERCENT, percent)
        end
        L.Row(name, { value }, string.format(line, name, value))
    end
    if HT.SV().xMundus then DrawMundus(L) end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NOT_JUDGED), "sub")
end

-- Champion points, as in Tank Toolset: the stars you slotted, checked against your bars.
-- A star whose text is about a kind of heal is matched against the heals of that kind on your bars
-- (English client only: over time, area, single target, direct). Other stars show their own text.
local STAR_KINDS = {
    { "over time", "hot" }, { "area", "area" }, { "single target", "single" }, { "direct", "burst" },
}

local function HealsFor(text, kindsOf)
    local low = zo_strlower(text)
    local want
    if LibFury.LANG == "en" then
        for _, pair in ipairs(STAR_KINDS) do
            if string.find(low, pair[1], 1, true) then want = pair[2] break end
        end
    end
    -- Only a star about a kind of heal gets a count (not one that heals you on a trigger).
    if not want then return nil end
    local n = 0
    for _, k in pairs(kindsOf) do
        if k and (k.burst or k.hot) and (not want or k[want]) then n = n + 1 end
    end
    return n
end

local function DrawChampion(L, kindsOf)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_CHAMPION), "title")
    local stars, trees = LibFury.Loadout.Stars()
    local any = false
    L.Heads(GetString(SI_LIBFURY_H_POINTS))
    for _, star in ipairs(stars) do
        local id, name = star.id, star.name
        if id > 0 then
            any = true
            local points = GetNumPointsSpentOnChampionSkill(id)
            local bonus = LibFury.Text.Plain(GetChampionSkillCurrentBonusText(id, points))
            local about = LibFury.Text.Plain(GetChampionSkillDescription(id, 0))
            local n = LibFury.Text.HasWord(zo_strlower(about), SI_LIBFURY_MATCH_HEAL) and HealsFor(about, kindsOf)
            L.Row((n and n > 0 and CHECK or "") .. name, { { tostring(points), n and n > 0 and "good" or nil } }, about)
            if n and n > 0 then
                L.Add("    " .. string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_STAR_BOOSTS), n), "sub", 2)
            elseif n then
                L.Add("    " .. GetString(SI_FURYSHEALERTOOLSET_SETUP_STAR_BOOSTS_NONE), "sub", 2)
            end
            if bonus ~= "" then L.Add("    " .. bonus, "sub", 2) end
        end
    end
    if not any then L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NO_STARS), "sub") end
    for _, tree in ipairs(trees) do
        if tree.filled < tree.slots then
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_STAR_SLOTS), tree.name, tree.filled, tree.slots))
        end
    end
end

-- Bar swap facts
-- True when a skill that sits on the other bar gives this effect too.
local function OnOtherBar(givers, slotted, id, bars, row)
    for _, other in ipairs(givers[row]) do
        local otherBars = slotted[other]
        if other ~= id and (otherBars.front ~= bars.front or otherBars.back ~= bars.back) then return true end
    end
    return false
end

local function DrawSwap(L, sk, slotted)
    local facts = {}
    for _, f in ipairs(sk.oneBarSets or {}) do
        facts[#facts + 1] = string.format(GetString(f.bar == "front" and SI_FURYSHEALERTOOLSET_SETUP_SET_FRONT
                or SI_FURYSHEALERTOOLSET_SETUP_SET_BACK),
            f.name)
    end
    local givers = {}   -- effect row -> the slotted skills that give it
    for id in pairs(slotted) do
        for _, row in ipairs(sk.byAbility[id] or {}) do
            givers[row] = givers[row] or {}
            table.insert(givers[row], id)
        end
    end
    local done = {}
    for id, bars in pairs(slotted) do
        local oneBar = not (bars.front and bars.back)
        for _, row in ipairs(oneBar and sk.byAbility[id] or {}) do
            local fresh = row.kind ~= "synergy" and not done[row.key]
            -- Only when no skill on the other bar gives it too.
            if fresh and not OnOtherBar(givers, slotted, id, bars, row) then
                done[row.key] = true
                facts[#facts + 1] = string.format(GetString(bars.front and SI_FURYSHEALERTOOLSET_SETUP_EFFECT_FRONT
                        or SI_FURYSHEALERTOOLSET_SETUP_EFFECT_BACK),
                    row.name)
            end
        end
    end
    if #facts == 0 then return end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_SWAP), "title")
    table.sort(facts)
    for _, fact in ipairs(facts) do L.Add(fact) end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_SWAP_SUB), "sub")
end

-- Look it up: your slotted skills on ESO-Skillbook and your worn sets on ESO-Sets. A click opens
-- the page after the game's own "open this link?" confirm. English client only: both sites name
-- their pages after the English names.
local SKILL_URL = "https://eso-skillbook.com/skill/"
local SET_URL = "https://eso-sets.com/set/"

-- "Ink-Scribe's Verve" -> "ink-scribes-verve" (the sites' page names).
local function Slug(name)
    local s = zo_strlower(name)
    s = string.gsub(s, "['\226\128\153]", "")
    s = string.gsub(s, "[^%w]+", "-")
    s = string.gsub(s, "^%-+", "")
    s = string.gsub(s, "%-+$", "")
    return s
end
SU.Slug = Slug

local function DrawLookUp(L, order, sk)
    if L.copying or GetCVar("language.2") ~= "en" then return end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LOOKUP), "title")
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LOOKUP_SUB), "sub")
    for _, id in ipairs(order) do
        local name = Name(id)
        if name ~= "" then
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_LOOKUP_SKILL), name), nil, 2, SKILL_URL .. Slug(name))
        end
    end
    local sets = {}
    for name in pairs(sk.setNames) do sets[#sets + 1] = name end
    table.sort(sets)
    for _, name in ipairs(sets) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_LOOKUP_SET), name), nil, 2, SET_URL .. Slug(name))
    end
end

-- The whole tab (the Page window calls this with its line list).
function SU.Fill(L, line)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_INTRO), "sub", 0)
    local slotted, order = Slotted()
    local sk = HT.Skills.Scan()
    DrawNumbers(L, line)
    local kindsOf = DrawKinds(L, order)
    DrawGives(L, sk)
    local count = 0
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            if GetSlotType(slot, bar) ~= ACTION_TYPE_NOTHING then count = count + 1 end
        end
    end
    HT.Check.Gear(L)
    DrawChampion(L, kindsOf)
    HT.Check.Ready(L, count)
    HT.Check.Compare(L)
    DrawSwap(L, sk, slotted)
    DrawLookUp(L, order, sk)
end
