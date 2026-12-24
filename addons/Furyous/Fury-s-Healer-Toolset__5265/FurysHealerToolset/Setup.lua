-- Fury's Healer Toolset - Setup check (a tab of the Healer Toolset window).
-- Outcomes, not recipes (Albert 2026-12-20): it never names a skill, set or champion star you
-- should use. It reads your own bars, passives, gear and stars from the game's own text and says
-- what kinds of things they do, the way Tank Toolset says "taunt" without saying which one.
-- Nothing here is a hand-kept list: names show only for things you already have.
--   kinds        kinds of healing on your bars (burst, over time, ground, shield, area, single)
--   gives        buffs, enemy debuffs, synergies and set effects you give; which buffs of your
--                Group buffs box nothing of yours gives
--   numbers      max magicka, magicka recovery, spell damage, healing done, max health
--   champion     the stars you slotted and what they do for the heals on your bars (as in Tank
--                Toolset: checked and shown, never recommended); empty star slots
--   gear         generic lines: pieces that can still go to gold, under your level, no enchant, no trait
--   ready        your longest timed effect (food), mundus, gear condition, weapon charge, empty
--                bar slots, unspent points
--   swap         set bonuses only full on one bar, effects only on one bar

local HT = FurysHealerToolset
local SU = {}
HT.Setup = SU

local CHECK = "|t18:18:EsoUI/Art/Miscellaneous/check_icon_32.dds|t "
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
    for b, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            local id = HT.Skills.SlotAbility(slot, bar)
            if id and id > 0 then
                if not out[id] then
                    out[id] = {}
                    order[#order + 1] = id
                end
                out[id][b == 1 and "front" or "back"] = true
            end
        end
    end
    return out, order
end

local function Name(id)
    return zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
end

------------------------------------------------------------------------------
-- Kinds of healing
------------------------------------------------------------------------------
local function DrawKinds(L, order)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_KINDS), "title")
    local byKind, kindsOf = {}, {}
    for _, kind in ipairs(KIND_ORDER) do byKind[kind] = {} end
    for _, id in ipairs(order) do
        local k = HT.Skills.Kinds(id)
        kindsOf[id] = k
        if k then
            for _, kind in ipairs(KIND_ORDER) do
                if k[kind] then table.insert(byKind[kind], Name(id)) end
            end
        end
    end
    local none = {}
    for _, kind in ipairs(KIND_ORDER) do
        local names = byKind[kind]
        if #names > 0 then
            L.Add(CHECK .. string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_COUNT), GetString(KIND_NAME[kind]), #names), "good")
            L.Add(Join(names), "sub", 2)
        else
            none[#none + 1] = GetString(KIND_NAME[kind])
        end
    end
    if #none > 0 then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_NONE_ON_BARS), Join(none)))
        L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_YOUR_CALL), "sub", 2)
    end
    return kindsOf
end

------------------------------------------------------------------------------
-- What your setup gives the group
------------------------------------------------------------------------------
local function DrawGives(L, sk)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_GIVES), "title")
    local lists = { buff = {}, debuff = {}, synergy = {}, set = {} }
    local mine = {}
    for _, row in ipairs(sk.rows) do
        if lists[row.kind] then table.insert(lists[row.kind], row.name) end
        mine[row.name] = true
    end
    local heads = {
        { "buff", SI_FURYSHEALERTOOLSET_SETUP_BUFFS }, { "debuff", SI_FURYSHEALERTOOLSET_SETUP_DEBUFFS },
        { "synergy", SI_FURYSHEALERTOOLSET_SETUP_SYNERGIES }, { "set", SI_FURYSHEALERTOOLSET_SETUP_SETS },
    }
    local any = false
    for _, head in ipairs(heads) do
        local list = lists[head[1]]
        if #list > 0 then
            any = true
            L.Add(CHECK .. string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_COUNT), GetString(head[2]), #list), "good")
            L.Add(Join(list), "sub", 2)
        end
    end
    if not any then L.Add(GetString(SI_FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    -- The buffs your Group buffs box shows that nothing of yours gives.
    local missing = {}
    for _, buff in ipairs(HT.GRID_BUFFS) do
        -- Major and Minor effects only: a set name here would read as advice to wear it.
        local effect = string.find(buff.name, "^Major ") or string.find(buff.name, "^Minor ")
        local name = HT.EffectName(buff.name)
        if effect and HT.GridColOn(buff) and not mine[name] then missing[#missing + 1] = name end
    end
    if #missing > 0 then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_NOT_YOURS), Join(missing)))
        L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NOT_YOURS_SUB), "sub", 2)
    end
end

------------------------------------------------------------------------------
-- Your numbers: shown, not judged
------------------------------------------------------------------------------
local NUMBERS = { STAT_MAGICKA_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_SPELL_POWER, STAT_HEALING_DONE, STAT_HEALTH_MAX }

-- More facts (information only): your mundus stone's number with your Divines armor pieces.
-- The stone's own number comes from its text; each Divines piece adds the percent in its trait text.
local ARMOR_SLOTS = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET }

-- The first number in a text, with its % sign if it has one.
-- 2026.12.23.03: the text is put into English number form first (LibFury.English), so "9,1 %" on
-- a German, French, Spanish or Russian client reads as 9.1 and not as 91. A space before the
-- percent sign (also the non-breaking one) is allowed.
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
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        local name, _, _, _, _, _, _, _, _, _, id = GetUnitBuffInfo("player", index)
        local base, isPct = FirstNumber(GetAbilityDescription(id))
        if base then
            found = true
            local value = base * (1 + divines / 100)
            local shown = isPct and (tostring(zo_round(value * 10) / 10) .. "%") or HT.Theme.Num(zo_round(value))
            local from = isPct and (tostring(base) .. "%") or HT.Theme.Num(base)
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_X_MUNDUS_LINE), zo_strformat(SI_ABILITY_NAME, name), from,
                pieces, tostring(zo_round(divines * 10) / 10) .. "%", shown))
        end
    end
    if not found then L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NO_MUNDUS), "sub") end
end

local function DrawNumbers(L, line)
    local T = HT.Theme
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NUMBERS), "title")
    for _, stat in ipairs(NUMBERS) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        if stat == STAT_HEALING_DONE then
            local _, _, percent = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_HEALING_DONE)
            L.Add(string.format(line, name, zo_strformat(SI_STAT_VALUE_PERCENT, percent)))
        else
            L.Add(string.format(line, name, T.Num(GetPlayerStat(stat))))
        end
    end
    if HT.SV().xMundus then DrawMundus(L) end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NOT_JUDGED), "sub")
end

------------------------------------------------------------------------------
-- Champion points, as in Tank Toolset: the stars you slotted, checked against your bars.
-- A star whose text is about a kind of heal is matched against the heals of that kind on your bars
-- (English client only: over time, area, single target, direct). Other stars show their own text.
------------------------------------------------------------------------------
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
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    local trees, treeOrder = {}, {}
    local any = false
    for slot = first, last do
        local discipline = GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION)
        local tree = trees[discipline]
        if not tree then
            tree = { name = zo_strformat(SI_CHAMPION_CONSTELLATION_NAME_FORMAT, GetChampionDisciplineName(discipline)), slots = 0, filled = 0 }
            trees[discipline] = tree
            treeOrder[#treeOrder + 1] = tree
        end
        tree.slots = tree.slots + 1
        local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
        if id and id ~= 0 then
            any = true
            tree.filled = tree.filled + 1
            local points = GetNumPointsSpentOnChampionSkill(id)
            local name = zo_strformat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(id))
            local bonus = HT.Skills.Plain(GetChampionSkillCurrentBonusText(id, points))
            local about = HT.Skills.Plain(GetChampionSkillDescription(id, 0))
            local n = HT.Skills.HasWord(zo_strlower(about), SI_FURYSHEALERTOOLSET_MATCH_HEAL) and HealsFor(about, kindsOf)
            if n then
                if n > 0 then
                    L.Add(CHECK .. name, "good")
                    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_STAR_BOOSTS), n), "sub", 2)
                else
                    L.Add(name)
                    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_STAR_BOOSTS_NONE), "sub", 2)
                end
            else
                L.Add(name)
            end
            if bonus ~= "" then L.Add(bonus, "sub", 2) end
        end
    end
    if not any then L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NO_STARS), "sub") end
    for _, tree in ipairs(treeOrder) do
        if tree.filled < tree.slots then
            L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_STAR_SLOTS), tree.name, tree.filled, tree.slots))
        end
    end
end

------------------------------------------------------------------------------
-- Ready to go
------------------------------------------------------------------------------
local WORN = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local LONG_MIN, LONG_MAX = 20 * 60, 3 * 60 * 60   -- food and drink last 30 min to 2 h

-- Your gear: generic lines only (counts, never a named set or piece), the same in every Fury role toolset.
local GEAR_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}

local function DrawGear(L)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_GEAR), "title")
    local cap = GetChampionPointsPlayerProgressionCap()
    local capped = GetPlayerChampionPointsEarned() >= cap
    local total, notGold, under, noEnchant, noTrait = 0, 0, 0, 0, 0
    for _, slot in ipairs(GEAR_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            total = total + 1
            if GetItemLinkFunctionalQuality(link) < ITEM_FUNCTIONAL_QUALITY_LEGENDARY then notGold = notGold + 1 end
            if capped and GetItemLinkRequiredChampionPoints(link) < cap then under = under + 1 end
            local _, header = GetItemLinkEnchantInfo(link)
            if not header or header == "" then noEnchant = noEnchant + 1 end
            if GetItemLinkTraitInfo(link) == ITEM_TRAIT_TYPE_NONE then noTrait = noTrait + 1 end
        end
    end
    local lines = {
        { notGold, SI_FURYSHEALERTOOLSET_GEAR_NOT_GOLD }, { under, SI_FURYSHEALERTOOLSET_GEAR_UNDER_LEVEL },
        { noEnchant, SI_FURYSHEALERTOOLSET_GEAR_NO_ENCHANT }, { noTrait, SI_FURYSHEALERTOOLSET_GEAR_NO_TRAIT },
    }
    local any = false
    for _, l in ipairs(lines) do
        if l[1] > 0 then
            any = true
            L.Add(string.format(GetString(l[2]), l[1], total), "warn")
        end
    end
    if not any then L.Add(CHECK .. string.format(GetString(SI_FURYSHEALERTOOLSET_GEAR_GOOD), total), "good") end
end

local function Left(seconds)
    local m = math.floor(seconds / 60)
    if m >= 60 then return string.format("%d h %02d m", math.floor(m / 60), m % 60) end
    return string.format("%d m", m)
end

local function DrawReady(L, slottedCount)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_READY), "title")
    -- Your longest timed effect between 20 minutes and 3 hours: food or drink, most of the time.
    local now = GetFrameTimeSeconds()
    local best, bestLeft
    for i = 1, GetNumBuffs("player") do
        local name, started, ends, _, _, _, _, effectType = GetUnitBuffInfo("player", i)
        local length = ends - started
        if effectType == BUFF_EFFECT_TYPE_BUFF and length >= LONG_MIN and length <= LONG_MAX and ends - now > 0 then
            if not bestLeft or ends - now > bestLeft then best, bestLeft = name, ends - now end
        end
    end
    if best then
        L.Add(CHECK .. string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_FOOD), zo_strformat(SI_ABILITY_NAME, best), Left(bestLeft)), "good")
    else
        L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NO_FOOD), "warn")
    end
    local mundus = {}
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        mundus[#mundus + 1] = zo_strformat(SI_ABILITY_NAME, (GetUnitBuffInfo("player", index)))
    end
    if #mundus > 0 then
        L.Add(CHECK .. string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_MUNDUS), Join(mundus)), "good")
    else
        L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_NO_MUNDUS), "warn")
    end
    local condition, charge = 100, 100
    for _, slot in ipairs(WORN) do
        if DoesItemHaveDurability(BAG_WORN, slot) then condition = math.min(condition, GetItemCondition(BAG_WORN, slot)) end
        if IsItemChargeable(BAG_WORN, slot) then
            local charges, maxCharges = GetChargeInfoForItem(BAG_WORN, slot)
            if maxCharges > 0 then charge = math.min(charge, zo_round(charges / maxCharges * 100)) end
        end
    end
    L.Add((condition >= 25 and CHECK or "") .. string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_CONDITION), condition), condition >= 25 and "good" or "warn")
    L.Add((charge >= 10 and CHECK or "") .. string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_CHARGE), charge), charge >= 10 and "good" or "warn")
    local empty = 12 - slottedCount
    if empty > 0 then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_SETUP_EMPTY_SLOTS), empty), "warn") end
    local cp = 0
    for index = 1, GetNumChampionDisciplines() do cp = cp + GetNumUnspentChampionPoints(GetChampionDisciplineId(index)) end
    local unspent = {
        { GetAvailableSkillPoints(), SI_FURYSHEALERTOOLSET_SETUP_SKILL_POINTS },
        { GetAttributeUnspentPoints(), SI_FURYSHEALERTOOLSET_SETUP_ATTRIBUTE_POINTS },
        { cp, SI_FURYSHEALERTOOLSET_SETUP_CHAMPION_POINTS },
    }
    for _, u in ipairs(unspent) do
        if u[1] > 0 then L.Add(string.format(GetString(u[2]), u[1])) end
    end
end

------------------------------------------------------------------------------
-- Bar swap facts
------------------------------------------------------------------------------
local function DrawSwap(L, sk, slotted)
    local facts = {}
    for _, f in ipairs(sk.oneBarSets or {}) do
        facts[#facts + 1] = string.format(GetString(f.bar == "front" and SI_FURYSHEALERTOOLSET_SETUP_SET_FRONT or SI_FURYSHEALERTOOLSET_SETUP_SET_BACK), f.name)
    end
    local done = {}
    for id, bars in pairs(slotted) do
        if not (bars.front and bars.back) then
            for _, row in ipairs(sk.byAbility[id] or {}) do
                if row.kind ~= "synergy" and not done[row.key] then
                    -- Only when no skill on the other bar gives it too.
                    local both = false
                    for other, otherBars in pairs(slotted) do
                        if other ~= id then
                            for _, r in ipairs(sk.byAbility[other] or {}) do
                                if r == row and (otherBars.front ~= bars.front or otherBars.back ~= bars.back) then both = true end
                            end
                        end
                    end
                    if not both then
                        done[row.key] = true
                        facts[#facts + 1] = string.format(GetString(bars.front and SI_FURYSHEALERTOOLSET_SETUP_EFFECT_FRONT or SI_FURYSHEALERTOOLSET_SETUP_EFFECT_BACK), row.name)
                    end
                end
            end
        end
    end
    if #facts == 0 then return end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_SWAP), "title")
    table.sort(facts)
    for _, fact in ipairs(facts) do L.Add(fact) end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_SWAP_SUB), "sub")
end

------------------------------------------------------------------------------
-- Look it up: your slotted skills on ESO-Skillbook and your worn sets on ESO-Sets. A click opens
-- the page after the game's own "open this link?" confirm. English client only: both sites name
-- their pages after the English names.
------------------------------------------------------------------------------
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
        if name ~= "" then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_LOOKUP_SKILL), name), nil, 2, SKILL_URL .. Slug(name)) end
    end
    local sets = {}
    for name in pairs(sk.setNames) do sets[#sets + 1] = name end
    table.sort(sets)
    for _, name in ipairs(sets) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_LOOKUP_SET), name), nil, 2, SET_URL .. Slug(name))
    end
end

------------------------------------------------------------------------------
-- The whole tab (the Page window calls this with its line list).
------------------------------------------------------------------------------
function SU.Fill(L, line)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SETUP_INTRO), "sub", 0)
    local slotted, order = Slotted()
    local sk = HT.Skills.Scan()
    local kindsOf = DrawKinds(L, order)
    DrawGives(L, sk)
    DrawNumbers(L, line)
    DrawChampion(L, kindsOf)
    local count = 0
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            if GetSlotType(slot, bar) ~= ACTION_TYPE_NOTHING then count = count + 1 end
        end
    end
    DrawGear(L)
    -- Compare gear: the shared part of Fury's role toolsets (LibFury.Compare), kept per character.
    local sv, id = HT.SV(), GetCurrentCharacterId()
    LibFury.Compare.Fill({ T = HT.Theme, L = L, role = "healer", name = "FurysHealerToolset_Compare",
        parent = HT.PageWindow() and HT.PageWindow().child,
        get = function() return sv.compare and sv.compare[id] end,
        set = function(saved)
            sv.compare = sv.compare or {}
            sv.compare[id] = saved
        end,
        redraw = function() HT.RefreshPage("setup") end })
    DrawReady(L, count)
    DrawSwap(L, sk, slotted)
    DrawLookUp(L, order, sk)
end

-- Copy as text: the same lines, one per row, for pasting.
function SU.Text()
    local out = {}
    local L = { copying = true }
    function L.Add(text) out[#out + 1] = (string.gsub(text, "|t[^|]*|t ?", "")) end
    SU.Fill(L, GetString(SI_FURYSHEALERTOOLSET_PAGE_LINE))
    return table.concat(out, "\n")
end
