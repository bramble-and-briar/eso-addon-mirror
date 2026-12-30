-- Fury's DPS Toolset - Setup check (a tab of the DPS Toolset window). Outcomes only: what your setup
-- does, never what to use.

local DT = FurysDPSToolset
local SU = {}
DT.Setup = SU

local CRIT_CAP = LibFury.Roles.CRIT_CAP
local STATS = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL, STAT_MAGICKA_MAX, STAT_STAMINA_MAX }

local function Numbers(L, line)
    local T = DT.Theme
    local armor = DT.Fight.ENEMY_ARMOR
    L.Add(GetString(SI_LIBFURY_YOUR_NUMBERS), "title")
    local pen = math.max(GetPlayerStat(STAT_PHYSICAL_PENETRATION), GetPlayerStat(STAT_SPELL_PENETRATION))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_PEN), T.Num(pen), T.Num(armor)), pen > armor and "warn" or nil)
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_PEN_NOTE), "sub", 2)
    local _, _, crit = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
    if crit then
        crit = LibFury.Roles.CritWithBase(crit)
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

-- What is on your bars. Returns how many skills are slotted.
local function Bars(L)
    local sk = DT.Skills.Scan()
    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_BARS), "title")
    if DT.SV().heavyBuild then L.Add(GetString(SI_FURYSDPSTOOLSET_HEAVY_BUILD), "sub") end
    if #sk.timed > 0 then
        local names = {}
        for _, info in ipairs(sk.timed) do names[#names + 1] = string.format("%s (%d s)", info.name, zo_round(info.dur / 1000)) end
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_KEEP), #sk.timed, table.concat(names, ", ")))
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_NOTHING_TO_KEEP), "sub")
    end
    local fin = {}
    for _, info in ipairs(sk.skills) do
        if info.line then
            fin[#fin + 1] = string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_FINISHER_ONE), info.name, info.line)
        end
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
            L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON), barIndex) .. " "
                .. string.format(GetString(SI_FURYSDPSTOOLSET_FIX_POISON_DETAIL), e.name), "warn")
        else
            L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SETUP_ENCHANT), barIndex, e.name, DT.Theme.Fmt("%.1f", e.cd / 1000)))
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
