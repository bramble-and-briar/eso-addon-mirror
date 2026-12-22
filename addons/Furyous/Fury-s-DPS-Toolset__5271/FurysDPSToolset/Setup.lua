-- Fury's DPS Toolset - Setup check (a tab of the DPS Toolset window)
-- Outcomes only: what your setup does, never what to use.
--   Your numbers     penetration against a trial enemy's 18,200 armor, critical damage against
--                    its cap of 125%, weapon and spell damage, critical chance, max resources
--   What your bars hold   effects to keep up, a finisher, ultimates, weapon enchants
--   Your gear        generic lines only (Albert 2026-12-21: "X can be upgraded to gold" is fine,
--                    never a named set): pieces not gold, pieces under your level, pieces with no
--                    enchant, pieces with no trait
--   Ready to go      food, mundus stone, weapon charge, empty bar slots, unspent points
-- Read when the tab opens or on Check again.

local DT = FurysDPSToolset
local SU = {}
DT.Setup = SU

local CHECK = "|t18:18:/esoui/art/cadwell/check.dds|t "
local CRIT_CAP = 125
local STATS = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL, STAT_MAGICKA_MAX, STAT_STAMINA_MAX }

local function Left(seconds)
    local minutes = math.floor(seconds / 60)
    if minutes >= 60 then return string.format(GetString(SI_FURYSDPSTOOLSET_H_M), math.floor(minutes / 60), minutes % 60) end
    return string.format(GetString(SI_FURYSDPSTOOLSET_M), minutes)
end

local function Numbers(L, line)
    local T = DT.Theme
    local armor = DT.Fight.ENEMY_ARMOR
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_NUMBERS), "title")
    local pen = math.max(GetPlayerStat(STAT_PHYSICAL_PENETRATION), GetPlayerStat(STAT_SPELL_PENETRATION))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_PEN), T.Num(pen), T.Num(armor)), pen > armor and "warn" or nil)
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_PEN_NOTE), "sub", 2)
    local _, _, crit = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
    if crit and crit > 0 then
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_CRIT), zo_round(crit), CRIT_CAP), crit > CRIT_CAP and "warn" or nil)
    end
    for _, stat in ipairs(STATS) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        local value = GetPlayerStat(stat)
        if stat == STAT_CRITICAL_STRIKE or stat == STAT_SPELL_CRITICAL then
            L.Add(string.format(line, name, DT.Theme.Fmt("%.1f%%", GetCriticalStrikeChance(value))))
        else
            L.Add(string.format(line, name, T.Num(value)))
        end
    end
end

local function Bars(L)
    local sk = DT.Skills.Scan()
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_BARS), "title")
    if #sk.rows > 0 then
        local names = {}
        for _, info in ipairs(sk.rows) do names[#names + 1] = string.format("%s (%d s)", info.name, zo_round(info.dur / 1000)) end
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_KEEP), #sk.rows, table.concat(names, ", ")))
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_KEEP), "sub")
    end
    local fin = {}
    for _, info in ipairs(sk.skills) do
        if info.line then fin[#fin + 1] = string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_FINISHER_ONE), info.name, info.line) end
    end
    if #fin > 0 then
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_FINISHER), table.concat(fin, ", ")))
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_NO_FINISHER), "sub")
    end
    if sk.ults > 0 then
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_ULT), sk.ults, sk.ultCost))
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_NO_ULT), "warn")
    end
    for _, e in ipairs(sk.enchants) do
        local barIndex = e.bar == HOTBAR_CATEGORY_BACKUP and 2 or 1
        if e.poison then
            L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON), barIndex) .. " " .. string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON_DETAIL), e.name), "warn")
        else
            L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_ENCHANT), barIndex, e.name, DT.Theme.Fmt("%.1f", e.cd / 1000)))
        end
    end
    local empty = 12 - sk.slotted
    return empty
end

-- Generic gear lines: counts only, never a named set or piece.
local function Gear(L)
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_GEAR), "title")
    local cap = GetChampionPointsPlayerProgressionCap()
    local capped = GetPlayerChampionPointsEarned() >= cap
    local total, notGold, under, noEnchant, noTrait = 0, 0, 0, 0, 0
    for _, slot in ipairs(DT.Report.WORN) do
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
        { notGold, SI_FURYSDPSTOOLSET_GEAR_NOT_GOLD }, { under, SI_FURYSDPSTOOLSET_GEAR_UNDER_LEVEL },
        { noEnchant, SI_FURYSDPSTOOLSET_GEAR_NO_ENCHANT }, { noTrait, SI_FURYSDPSTOOLSET_GEAR_NO_TRAIT },
    }
    local any = false
    for _, l in ipairs(lines) do
        if l[1] > 0 then
            any = true
            L.Add(string.format(GetString(l[2]), l[1], total), "warn")
        end
    end
    if not any then L.Add(CHECK .. string.format(GetString(SI_FURYSDPSTOOLSET_GEAR_GOOD), total), "good") end
end

local function Ready(L, empty)
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_READY), "title")
    local food, left = DT.Report.Food()
    if food then
        L.Add(CHECK .. string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_FOOD), food, Left(left)), "good")
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_NO_FOOD), "warn")
    end
    local mundus = DT.Report.Mundus()
    if #mundus > 0 then
        L.Add(CHECK .. string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_MUNDUS), table.concat(mundus, ", ")), "good")
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_NO_MUNDUS), "warn")
    end
    local charge = 100
    for _, slot in ipairs(DT.Report.WORN) do
        if IsItemChargeable(BAG_WORN, slot) then
            local charges, maxCharges = GetChargeInfoForItem(BAG_WORN, slot)
            if maxCharges > 0 then charge = math.min(charge, zo_round(charges / maxCharges * 100)) end
        end
    end
    L.Add((charge >= 10 and CHECK or "") .. string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_CHARGE), charge), charge >= 10 and "good" or "warn")
    if empty > 0 then L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_EMPTY_SLOTS), empty), "warn") end
    local cp = 0
    for index = 1, GetNumChampionDisciplines() do cp = cp + GetNumUnspentChampionPoints(GetChampionDisciplineId(index)) end
    local unspent = {
        { GetAvailableSkillPoints(), SI_FURYSDPSTOOLSET_SETUP_SKILL_POINTS },
        { GetAttributeUnspentPoints(), SI_FURYSDPSTOOLSET_SETUP_ATTRIBUTE_POINTS },
        { cp, SI_FURYSDPSTOOLSET_SETUP_CHAMPION_POINTS },
    }
    for _, u in ipairs(unspent) do
        if u[1] > 0 then L.Add(string.format(GetString(u[2]), u[1]), "warn") end
    end
end

-- Compare gear: the shared part of Fury's role toolsets (LibFury.Compare), kept per character.
local function Compare(L)
    local sv = DT.SV()
    local id = GetCurrentCharacterId()
    LibFury.Compare.Fill({ T = DT.Theme, L = L, role = "dps", name = "FurysDPSToolset_Compare",
        parent = DT.PageWindow() and DT.PageWindow().child,
        get = function() return sv.compare and sv.compare[id] end,
        set = function(saved)
            sv.compare = sv.compare or {}
            sv.compare[id] = saved
        end,
        redraw = function() DT.RefreshPage() end })
end

function SU.Fill(L, line)
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_INTRO), "sub", 0)
    Numbers(L, line)
    local empty = Bars(L)
    Gear(L)
    Compare(L)
    Ready(L, empty)
end

-- Copy as text: the same lines, plain.
function SU.Text()
    local out = {}
    local L = {}
    function L.Add(text)
        text = string.gsub(text, "|t[^|]*|t%s?", "")
        text = string.gsub(text, "|c%x%x%x%x%x%x", "")
        out[#out + 1] = (string.gsub(text, "|r", ""))
    end
    SU.Fill(L, "%s\t%s")
    return table.concat(out, "\n")
end
