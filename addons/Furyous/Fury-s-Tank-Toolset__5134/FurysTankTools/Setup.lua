-- Fury's Tank Toolset - Setup check (a tab of the Tank Toolset window): what your gear gives you right now, and how
-- long your buffs and the enemy's debuffs were up in your last fight. The numbers come from LibFury (Defense.lua).

local TT = FurysTankTools
local SU = {}
TT.Setup = SU

local Roles, FR = LibFury.Roles, LibFury.Fight
local Defense = Roles.Defense
local RESIST_CAP, BLOCK_CAP, Taken = Defense.RESIST_CAP, Defense.BLOCK_CAP, Defense.Taken
local HIT = 100000             -- the example hit
local GOOD_UP, FAIR_UP = 0.9, 0.5

local TIPS = {
    ["Major Resolve"] = SI_FURYSTANKTOOLS_MORE_PHYSICAL_AND_SPELL_RESISTANCE_ALREADY,
    ["Minor Resolve"] = SI_FURYSTANKTOOLS_MORE_PHYSICAL_AND_SPELL_RESISTANCE_ALREADY,
    ["Major Protection"] = SI_FURYSTANKTOOLS_N10_LESS_DAMAGE_TAKEN_COUNTED_IN,
    ["Minor Protection"] = SI_FURYSTANKTOOLS_N5_LESS_DAMAGE_TAKEN_COUNTED_IN,
    ["Major Evasion"] = SI_FURYSTANKTOOLS_LESS_DAMAGE_FROM_AREA_ATTACKS_NOT,
    ["Minor Evasion"] = SI_FURYSTANKTOOLS_LESS_DAMAGE_FROM_AREA_ATTACKS_NOT,
    ["Major Breach"] = SI_FURYSTANKTOOLS_LESS_RESISTANCE_ON_THE_TARGET_MORE,
    ["Minor Breach"] = SI_FURYSTANKTOOLS_LESS_RESISTANCE_ON_THE_TARGET_MORE,
    ["Major Vulnerability"] = SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_DAMAGE,
    ["Minor Vulnerability"] = SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_DAMAGE,
    ["Major Maim"] = SI_FURYSTANKTOOLS_THE_TARGET_DOES_LESS_DAMAGE,
    ["Minor Maim"] = SI_FURYSTANKTOOLS_THE_TARGET_DOES_LESS_DAMAGE,
    ["Off Balance"] = SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_DAMAGE_HEAVY,
    ["Minor Brittle"] = SI_FURYSTANKTOOLS_THE_TARGET_TAKES_MORE_CRITICAL_DAMAGE,
    ["Minor Lifesteal"] = SI_FURYSTANKTOOLS_YOUR_GROUP_HEALS_A_LITTLE_WHEN,
    ["Minor Magickasteal"] = SI_FURYSTANKTOOLS_YOUR_GROUP_GETS_MAGICKA_BACK_WHEN,
    Crusher = SI_FURYSTANKTOOLS_LESS_RESISTANCE_ON_THE_TARGET_FROM,
}
function SU.EffectTip(name) return TIPS[name] and GetString(TIPS[name]) end

local function Num(value) return TT.Theme.Num(zo_round(value)) end
local function Pct(share) return TT.Theme.Fmt("%.1f%%", share * 100) end
local function PctPoints(value) return TT.Theme.Fmt("%.1f%%", value) end
local function Title(L, text, tip) L.Add(GetString(text), "title", nil, nil, tip and GetString(tip)) end

-- Your numbers
-- How far a number is from its cap. small, big = how much over is fine, and how much is a waste.
local function Cap(value, cap, Text, small, big)
    if value < cap then return string.format(GetString(SI_FURYSTANKTOOLS_N_UNDER), Text(cap - value)) end
    if value == cap then return { GetString(SI_FURYSTANKTOOLS_AT_THE_CAP), "good" } end
    local over = value - cap
    local color = over <= small and "good" or over <= big and "warn" or "bad"
    return { string.format(GetString(SI_FURYSTANKTOOLS_N_OVER_WASTED), Text(over)), color }
end

local function DrawCaps(L, s)
    Title(L, SI_LIBFURY_YOUR_NUMBERS)
    L.Heads(GetString(SI_FURYSTANKTOOLS_NOW), GetString(SI_FURYSTANKTOOLS_CAP))
    local cap = { Num(RESIST_CAP), "muted" }
    for _, row in ipairs({ { SI_LIBFURY_PHYSICAL_RESIST, s.physical, SI_FURYSTANKTOOLS_STOPS_PHYSICAL_BLEED_POISON_AND_DISEASE },
        { SI_LIBFURY_SPELL_RESIST, s.spell, SI_FURYSTANKTOOLS_STOPS_FLAME_FROST_SHOCK_AND_MAGIC } }) do
        local over = Cap(row[2], RESIST_CAP, Num, Defense.OVER_SMALL, Defense.OVER_BIG)
        L.Row(GetString(row[1]), { Num(row[2]), cap, over }, GetString(row[3]))
    end
    L.Row(GetString(SI_LIBFURY_BLOCK_MITIGATION),
        { PctPoints(s.block), { PctPoints(BLOCK_CAP), "muted" }, Cap(s.block, BLOCK_CAP, PctPoints, 0, 0) },
        GetString(SI_FURYSTANKTOOLS_HOW_MUCH_OF_A_HIT_YOUR_2))
    L.Row(GetString(SI_LIBFURY_CRIT_RESIST), { Num(s.critResist), { GetString(SI_FURYSTANKTOOLS_NONE), "muted" },
        { GetString(SI_FURYSTANKTOOLS_PVP_ONLY), "muted" } }, GetString(SI_FURYSTANKTOOLS_LESS_DAMAGE_FROM_CRITICAL_HITS_IT))
    L.Row(GetString(SI_LIBFURY_MAX_HEALTH), { Num(s.health) }, GetString(SI_FURYSTANKTOOLS_YOUR_MAXIMUM_HEALTH_RIGHT_NOW_BUFFS))
end

-- Damage you take, and how big a hit you could take
local KINDS = {
    { "physical", SI_FURYSTANKTOOLS_PHYSICAL_DAMAGE_STOPPED, SI_FURYSTANKTOOLS_HOW_MUCH_OF_A_PHYSICAL_HIT_YOU_DON_T_TAKE,
        SI_FURYSTANKTOOLS_N100_000_PHYSICAL_HIT_BECOMES, SI_FURYSTANKTOOLS_WHAT_IS_LEFT_OF_A_100_000_PHYSICAL_HIT_AFTER,
        SI_FURYSTANKTOOLS_AGAINST_PHYSICAL_DAMAGE, SI_FURYSTANKTOOLS_YOUR_MAX_HEALTH_DIVIDED_BY_THE },
    { "spell", SI_FURYSTANKTOOLS_SPELL_DAMAGE_STOPPED, SI_FURYSTANKTOOLS_HOW_MUCH_OF_A_SPELL_HIT_YOU_DON_T_TAKE,
        SI_FURYSTANKTOOLS_N100_000_SPELL_HIT_BECOMES, SI_FURYSTANKTOOLS_WHAT_IS_LEFT_OF_A_100_000_SPELL_HIT_AFTER,
        SI_FURYSTANKTOOLS_AGAINST_SPELL_DAMAGE, SI_FURYSTANKTOOLS_YOUR_MAX_HEALTH_DIVIDED_BY_THE_2 },
}

-- A Major and Minor pair: how much the two stop together, and which of them you have.
local function PairText(s, name, left)
    local major, minor = s.buffs[Roles.EffectName("Major " .. name)], s.buffs[Roles.EffectName("Minor " .. name)]
    if not major and not minor then return GetString(SI_FURYSTANKTOOLS_NONE) end
    local which = major and minor and SI_FURYSTANKTOOLS_MAJOR_AND_MINOR or major and SI_FURYSTANKTOOLS_MAJOR or SI_FURYSTANKTOOLS_MINOR
    return string.format("%s (%s)", Pct(1 - left), GetString(which))
end

-- What the numbers count: the 10% every character has, Protection, Aegis and your champion stars.
local function Counted(s)
    local stars = {}
    for _, star in ipairs(s.cp.stars) do
        if star.counted then stars[#stars + 1] = star.name .. " " .. Pct(star.value) end
    end
    return string.format(GetString(SI_FURYSTANKTOOLS_COUNTED_PROTECTION_CHAMPION_POINTS), Pct(s.everyone),
        PairText(s, "Protection", s.protectionLeft), PairText(s, "Aegis", s.aegisLeft),
        #stars > 0 and table.concat(stars, ", ") or GetString(SI_FURYSTANKTOOLS_NONE))
end

-- What else is counted: skills that cut damage taken for each charge you hold. Nothing without one.
local function Others(L, s)
    local list = {}
    for _, other in ipairs(s.others) do list[#list + 1] = other.name .. " " .. Pct(other.value) end
    if #list == 0 then return end
    L.Add(string.format(GetString(SI_FURYSTANKTOOLS_COUNTED_OTHERS), table.concat(list, ", ")), "sub")
end

local function DrawTaken(L, s)
    local open, blocking = GetString(SI_FURYSTANKTOOLS_NOT_BLOCKING), GetString(SI_FURYSTANKTOOLS_BLOCKING)
    Title(L, SI_FURYSTANKTOOLS_DAMAGE_YOU_TAKE, SI_FURYSTANKTOOLS_WORKED_OUT_FROM_YOUR_RESISTANCE_YOUR)
    L.Heads(open, blocking)
    for _, kind in ipairs(KINDS) do
        local free, guarded = Taken(kind[1], s, false), Taken(kind[1], s, true)
        L.Row(GetString(kind[2]), { { Pct(free), "good" }, { Pct(guarded), "good" } }, GetString(kind[3]))
        L.Row("    " .. GetString(kind[4]), { Num(HIT * (1 - free)), Num(HIT * (1 - guarded)) }, GetString(kind[5]))
    end
    L.Add(Counted(s), "sub")
    Others(L, s)
    Title(L, SI_FURYSTANKTOOLS_EFFECTIVE_HEALTH, SI_FURYSTANKTOOLS_HOW_BIG_A_HIT_YOU_COULD)
    L.Heads(open, blocking)
    for _, kind in ipairs(KINDS) do
        L.Row(GetString(kind[6]), { Num(s.health / (1 - Taken(kind[1], s, false))), Num(s.health / (1 - Taken(kind[1], s, true))) },
            GetString(kind[7]))
    end
end

local function DrawSustain(L, s)
    local cost = math.max(s.blockCost, 1)
    Title(L, SI_FURYSTANKTOOLS_BLOCK_SUSTAIN)
    L.Row(GetString(SI_FURYSTANKTOOLS_BLOCK_COST_PER_HIT), { Num(s.blockCost) },
        GetString(SI_FURYSTANKTOOLS_WHAT_ONE_BLOCKED_HIT_COSTS_YOU_2))
    L.Row(GetString(SI_FURYSTANKTOOLS_BLOCKS_FROM_FULL_STAMINA), { Num(math.floor(s.stamina / cost)) },
        GetString(SI_FURYSTANKTOOLS_YOUR_MAX_STAMINA_DIVIDED_BY_THE))
    L.Row(GetString(SI_FURYSTANKTOOLS_BLOCKS_FROM_FULL_MAGICKA), { Num(math.floor(s.magicka / cost)) },
        GetString(SI_FURYSTANKTOOLS_YOUR_MAX_MAGICKA_DIVIDED_BY_THE))
    L.Add(GetString(SI_FURYSTANKTOOLS_NOT_COUNTING_REGEN_THE_REGEN_OF), "sub")
end

-- Effects: up right now, and how much of your last fight
local function Uptime(count, looks)
    if looks == 0 then return { "-", "muted" } end
    local share = (count or 0) / looks
    local color = share >= GOOD_UP and "good" or share >= FAIR_UP and "warn" or share > 0 and "low" or "muted"
    return { zo_round(share * 100) .. "%", color }
end

local function DrawEffects(L, names, has, counts, looks)
    L.Heads(GetString(SI_FURYSTANKTOOLS_NOW), GetString(SI_LIBFURY_TRK_H_UP))
    for _, name in ipairs(names) do
        local shown = Roles.EffectName(name)
        local now = has[shown] and { GetString(SI_FURYSTANKTOOLS_UP), "good" } or { "-", "muted" }
        L.Row(shown, { now, Uptime(counts[name], looks) }, SU.EffectTip(name))
    end
end

local function DrawUptimes(L, s)
    local FI = TT.Fight
    local d, going = FI.Last()
    local length = string.format(GetString(SI_FURYSTANKTOOLS_UPTIME_IN_YOUR_FIGHT),
        GetString(going and SI_FURYSTANKTOOLS_CURRENT or SI_FURYSTANKTOOLS_LAST_2), LibFury.Clock(d.ms or 0))
    Title(L, SI_FURYSTANKTOOLS_YOUR_DEFENSIVE_BUFFS, SI_FURYSTANKTOOLS_THE_BUFFS_ON_YOU_WITH_TRACK)
    if d.looks > 0 then L.Add(length, "sub") else TT.NoFights(L) end
    DrawEffects(L, FI.BUFFS, s.buffs, d.buffs, d.looks)
    Title(L, SI_LIBFURY_BOX_DEBUFFS, SI_FURYSTANKTOOLS_UPTIME_HOW_MUCH_OF_THE_FIGHT)
    if d.targetName then
        L.Add(string.format(GetString(SI_LIBFURY_PAGE_LINE), d.targetName, length), "sub")
    else
        L.Add(GetString(SI_FURYSTANKTOOLS_NO_TARGET_YET_FIGHT_A_BOSS), "sub")
    end
    local target = FR.Target()
    DrawEffects(L, FI.DEBUFFS, target and FR.Names(target) or {}, d.debuffs, d.targetLooks)
end

-- Champion points: your defensive stars, and what of them is in the numbers
local STATUS = { stat = SI_FURYSTANKTOOLS_IN_YOUR_STATS, area = SI_FURYSTANKTOOLS_AREA_ATTACKS_ONLY,
    overtime = SI_FURYSTANKTOOLS_OVER_TIME_ONLY }
local VALUE_KINDS = { physical = true, spell = true, hit = true }
local BUILT_IN = "built-in table"     -- Defense.lua's word for a value that the game's text did not give

local function InNumbers(star)
    if star.pvpOnly then return { GetString(SI_FURYSTANKTOOLS_PVP_ONLY), "muted" } end
    if star.slottable and not star.slotted then
        return { GetString(SI_FURYSTANKTOOLS_NO_NOT_SLOTTED), "muted" }
    end
    if star.unread and VALUE_KINDS[star.kind] then
        return { GetString(SI_FURYSTANKTOOLS_VALUE_NOT_READ), "warn" }
    end
    if not star.counted then return { GetString(STATUS[star.kind] or SI_FURYSTANKTOOLS_NO), "sub" } end
    return { string.format(GetString(SI_FURYSTANKTOOLS_YES_PCT), Pct(star.value)), star.source == BUILT_IN and "warn" or "good" }
end

local function DrawChampion(L, s)
    Title(L, SI_FURYSTANKTOOLS_CHAMPION_POINTS_DEFENSE, SI_FURYSTANKTOOLS_YOUR_DEFENSIVE_CHAMPION_STARS_WITH_POINTS)
    if #s.cp.stars == 0 then
        return L.Add(GetString(SI_FURYSTANKTOOLS_NO_POINTS_IN_HARDY_ELEMENTAL_AEGIS), "sub")
    end
    L.Heads(GetString(SI_FURYSTANKTOOLS_POINTS), GetString(SI_FURYSTANKTOOLS_SLOT), GetString(SI_FURYSTANKTOOLS_IN_THE_NUMBERS))
    for _, star in ipairs(s.cp.stars) do
        local slot = star.slottable and (star.slotted and SI_FURYSTANKTOOLS_SLOTTED or SI_FURYSTANKTOOLS_NOT_SLOTTED)
            or SI_FURYSTANKTOOLS_PASSIVE
        L.Row(star.name, { tostring(star.points), { GetString(slot), slot == SI_FURYSTANKTOOLS_NOT_SLOTTED and "muted" }, InNumbers(star) },
            star.text)
    end
end

-- The whole tab (the window calls this with its line list).
function SU.Fill(L)
    local s, slotted = Defense.Read(), 0
    LibFury.Loadout.EachSkill(function() slotted = slotted + 1 end)
    DrawCaps(L, s)
    DrawTaken(L, s)
    DrawSustain(L, s)
    DrawUptimes(L, s)
    TT.Check.Gear(L)
    DrawChampion(L, s)
    TT.Check.Ready(L, slotted)
    TT.Check.Compare(L)
end

-- /ftank cpinfo: each defensive star as the tab reads it, with the game's text, for checking.
function TT.ChampionInfo()
    Defense.ChampionChanged()
    local cp = Defense.Read().cp
    TT.Msg(string.format("Champion stars counted: physical %s, spell %s, every hit %s.", Pct(cp.physical), Pct(cp.spell), Pct(cp.hit)))
    if #cp.stars == 0 then TT.Msg("No points in any of the defensive stars the Setup check knows.") end
    for _, star in ipairs(cp.stars) do
        local slot = star.slottable and (star.slotted and "slotted" or "not slotted") or "passive"
        TT.Msg(string.format("%s: %d points, %s, value %s (from %s), counted %s%s. Stages %d (jump points %s).", star.name, star.points,
            slot, Pct(star.value), star.source, tostring(star.counted), star.pvpOnly and ", PvP only" or "", star.stages,
            star.jumps ~= "" and star.jumps or "not available"))
        TT.Msg("  Bonus text: " .. (star.bonusRaw ~= "" and star.bonusRaw or "(none)"))
        TT.Msg("  Description: " .. (star.description ~= "" and star.description or "(none)"))
    end
end
