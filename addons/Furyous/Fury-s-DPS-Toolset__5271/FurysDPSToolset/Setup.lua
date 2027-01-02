-- Fury's DPS Toolset - Setup check (a tab of the DPS Toolset window). Outcomes only: what your setup
-- does, never what to use.

local DT = FurysDPSToolset
local SU = {}
DT.Setup = SU

local CRIT_CAP = LibFury.Roles.CRIT_CAP
local STATS = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL, STAT_MAGICKA_MAX, STAT_STAMINA_MAX }

local function Say(id, ...) return string.format(GetString(id), ...) end

-- Your numbers: what you have now and, where the game has one, the cap.
local function Numbers(L, line)
    local T = DT.Theme
    local armor = DT.Fight.ENEMY_ARMOR
    L.Add(GetString(SI_LIBFURY_YOUR_NUMBERS), "title")
    L.Heads(GetString(SI_LIBFURY_H_NOW), GetString(SI_LIBFURY_H_CAP))
    local pen = math.max(GetPlayerStat(STAT_PHYSICAL_PENETRATION), GetPlayerStat(STAT_SPELL_PENETRATION))
    L.Row(GetString(SI_LIBFURY_PENETRATION), { { T.Num(pen), pen > armor and "warn" or nil }, T.Num(armor) },
        Say(SI_FURYSDPSTOOLSET_SETUP_PEN, T.Num(pen), T.Num(armor)))
    local _, _, crit = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
    if crit then
        crit = LibFury.Roles.CritWithBase(crit)
        L.Row(GetString(SI_FURYSDPSTOOLSET_CRITICAL_DAMAGE),
            { { zo_round(crit) .. "%", crit > CRIT_CAP and "warn" or nil }, CRIT_CAP .. "%" },
            Say(SI_FURYSDPSTOOLSET_SETUP_CRIT, zo_round(crit), CRIT_CAP))
    end
    for _, stat in ipairs(STATS) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        local value = T.Num(GetPlayerStat(stat))
        if stat == STAT_CRITICAL_STRIKE or stat == STAT_SPELL_CRITICAL then
            value = T.Fmt("%.1f%%", GetCriticalStrikeChance(GetPlayerStat(stat)))
        end
        L.Row(name, { value }, string.format(line, name, value))
    end
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_PEN_NOTE), "sub")
end

-- What is on your bars: a row for each thing found, the sentence it stands for as its hover text. Returns how many
-- skills are slotted.
local function Bars(L)
    local sk = DT.Skills.Scan()
    local none = { GetString(SI_LIBFURY_GEAR_NONE), "warn" }
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_BARS), "title")
    if DT.SV().heavyBuild then L.Add(GetString(SI_FURYSDPSTOOLSET_HEAVY_BUILD), "sub") end
    L.Heads(GetString(SI_LIBFURY_W_COUNT))
    local names = {}
    for _, info in ipairs(sk.timed) do names[#names + 1] = string.format("%s (%d s)", info.name, zo_round(info.dur / 1000)) end
    L.Row(GetString(SI_FURYSDPSTOOLSET_R_KEEP), { tostring(#sk.timed) }, #sk.timed > 0
        and Say(SI_FURYSDPSTOOLSET_SETUP_KEEP, #sk.timed, table.concat(names, ", ")) or GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_KEEP))
    if #names > 0 then L.Add("    " .. table.concat(names, ", "), "sub", 2) end
    local fin = {}
    for _, info in ipairs(sk.skills) do
        if info.line then fin[#fin + 1] = Say(SI_FURYSDPSTOOLSET_SETUP_FINISHER_ONE, info.name, info.line) end
    end
    L.Row(GetString(SI_FURYSDPSTOOLSET_R_FINISHERS), { #fin > 0 and tostring(#fin) or none }, #fin > 0
        and Say(SI_FURYSDPSTOOLSET_SETUP_FINISHER, table.concat(fin, ", ")) or GetString(SI_FURYSDPSTOOLSET_SETUP_NO_FINISHER))
    if #fin > 0 then L.Add("    " .. table.concat(fin, ", "), "sub", 2) end
    L.Row(GetString(SI_FURYSDPSTOOLSET_R_ULTIMATES), { sk.ults > 0 and tostring(sk.ults) or none }, sk.ults > 0
        and Say(SI_FURYSDPSTOOLSET_SETUP_ULT, sk.ults, sk.ultCost) or GetString(SI_FURYSDPSTOOLSET_SETUP_NO_ULT))
    for _, e in ipairs(sk.enchants) do
        local barIndex = e.bar == HOTBAR_CATEGORY_BACKUP and 2 or 1
        if e.poison then
            L.Add(Say(SI_FURYSDPSTOOLSET_FIX_POISON, barIndex) .. " " .. Say(SI_FURYSDPSTOOLSET_FIX_POISON_DETAIL, e.name), "warn")
        else
            L.Add(Say(SI_FURYSDPSTOOLSET_SETUP_ENCHANT, barIndex, e.name, DT.Theme.Fmt("%.1f", e.cd / 1000)), "sub")
        end
    end
    return sk.slotted
end

function SU.Fill(L, line)
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_INTRO), "sub", 0)
    Numbers(L, line)
    local slotted = Bars(L)
    DT.Check.Gear(L)
    DT.Check.Ready(L, slotted)
    DT.Check.Compare(L)
end
