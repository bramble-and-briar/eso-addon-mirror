-- The damage, healing and defense numbers of the Meter, which Boxes.lua adds to its own lines, and what they read.

local L = LibFury
local Roles, Hud = L.Roles, L.Roles.Pieces
local FR = L.Fight

-- Critical damage and healing: everyone has 50% before any bonus, and the game's own number leaves that out
-- (docs/CODE-NOTES.md, "Critical damage").
local CRIT_BASE, CRIT_CAP = 50, 125
Roles.CRIT_CAP = CRIT_CAP
function Roles.CritWithBase(percent) return CRIT_BASE + (percent or 0) end

local PEN_SLACK = 1500          -- this much over an enemy's armor is not called wasted yet
local BREACH = { ["Major Breach"] = 5948, ["Minor Breach"] = 2974 }   -- armor taken off
local BRITTLE = { ["Major Brittle"] = 20, ["Minor Brittle"] = 10 }    -- critical damage taken

local function Percent(stat) return select(3, GetAdvancedStatValue(stat)) or 0 end
local function OwnPen() return math.max(GetPlayerStat(STAT_PHYSICAL_PENETRATION), GetPlayerStat(STAT_SPELL_PENETRATION)) end
local function OwnCrit() return Roles.CritWithBase(Percent(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)) end

-- What the listed effects on your target add up to, or nil with no enemy to look at.
local function OnTarget(effects)
    local tag = FR.Target()
    if not tag then return nil end
    local has, sum = FR.Names(tag), 0
    for english, amount in pairs(effects) do
        if has[Roles.EffectName(english)] then sum = sum + amount end
    end
    return sum
end

-- "104% (x2.04)": the bonus, and how many times a normal hit a critical one does.
local function Crit(T, percent)
    local color = percent > CRIT_CAP and "WARN" or percent == CRIT_CAP and "GOOD" or "TEXT"
    return T.Fmt("%d%% (x%.2f)", zo_round(percent), 1 + math.min(percent, CRIT_CAP) / 100), color
end

local function Stat(stat) return function(T) return T.Num(GetPlayerStat(stat)), "TEXT" end end
local function Share(stat) return function(T) return T.Fmt("%.1f%%", Percent(stat)), "TEXT" end end
local function Cost(stat) return function(T) return T.Num(select(2, GetAdvancedStatValue(stat)) or 0), "TEXT" end end
-- The game's own name of a stat.
local function Name(stat) return function() return zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat)) end end

-- also = a second role whose own line it is; late = everyone's, listed after the role's own lines;
-- after = the line it stands under.
Hud.METER_MORE = {
    { key = "pen", role = "dps", name = SI_LIBFURY_PENETRATION, tip = SI_LIBFURY_PENETRATION_TIP,
        value = function(T) return T.Num(OwnPen()), "TEXT" end },
    { key = "penTarget", role = "dps", name = SI_LIBFURY_PEN_TARGET, tip = SI_LIBFURY_PEN_TARGET_TIP, value = function(T)
        local off = OnTarget(BREACH)
        if not off then return "-", "MUTED" end
        local pen, armor = OwnPen() + off, Roles.ENEMY_ARMOR
        return T.Num(pen) .. " / " .. T.Num(armor), pen > armor + PEN_SLACK and "WARN" or pen >= armor and "GOOD" or "TEXT"
    end },
    { key = "critChance", role = "dps", also = "healer", name = SI_LIBFURY_CRIT_CHANCE, tip = SI_LIBFURY_CRIT_CHANCE_TIP,
        value = function(T)
            local rating = math.max(GetPlayerStat(STAT_CRITICAL_STRIKE), GetPlayerStat(STAT_SPELL_CRITICAL))
            return T.Fmt("%.1f%%", GetCriticalStrikeChance(rating)), "TEXT"
        end },
    { key = "critDamage", role = "dps", name = SI_LIBFURY_CRIT_DAMAGE, tip = SI_LIBFURY_CRIT_DAMAGE_TIP,
        value = function(T) return Crit(T, OwnCrit()) end },
    { key = "critTarget", role = "dps", name = SI_LIBFURY_CRIT_TARGET, tip = SI_LIBFURY_CRIT_TARGET_TIP, value = function(T)
        local more = OnTarget(BRITTLE)
        if not more then return "-", "MUTED" end
        return Crit(T, OwnCrit() + more)
    end },
    { key = "power", role = "dps", also = "healer", name = SI_LIBFURY_POWER, tip = SI_LIBFURY_POWER_TIP,
        value = function(T) return T.Num(math.max(GetPlayerStat(STAT_POWER), GetPlayerStat(STAT_SPELL_POWER))), "TEXT" end },
    { key = "healingDone", role = "healer", name = Name(STAT_HEALING_DONE), tip = SI_LIBFURY_HEALING_DONE_TIP,
        value = Share(ADVANCED_STAT_DISPLAY_TYPE_HEALING_DONE) },
    { key = "critHealing", role = "healer", name = SI_LIBFURY_CRIT_HEALING, tip = SI_LIBFURY_CRIT_HEALING_TIP,
        value = function(T) return Crit(T, Roles.CritWithBase(Percent(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_HEALING))) end },
    { key = "healingTaken", role = "tank", name = Name(STAT_HEALING_TAKEN), tip = SI_LIBFURY_HEALING_TAKEN_TIP,
        value = Share(ADVANCED_STAT_DISPLAY_TYPE_HEALING_TAKEN) },
    { key = "dodgeCost", role = "tank", name = SI_LIBFURY_DODGE_COST, tip = SI_LIBFURY_DODGE_COST_TIP,
        value = Cost(ADVANCED_STAT_DISPLAY_TYPE_DODGE_COST) },
    { key = "breakCost", role = "tank", name = SI_LIBFURY_BREAK_COST, tip = SI_LIBFURY_BREAK_COST_TIP,
        value = Cost(ADVANCED_STAT_DISPLAY_TYPE_CC_BREAK_COST) },
    { key = "maxMagicka", late = true, name = Name(STAT_MAGICKA_MAX), tip = SI_LIBFURY_MAX_MAGICKA_TIP, after = "health",
        value = Stat(STAT_MAGICKA_MAX) },
    { key = "maxStamina", late = true, name = Name(STAT_STAMINA_MAX), tip = SI_LIBFURY_MAX_STAMINA_TIP, after = "maxMagicka",
        value = Stat(STAT_STAMINA_MAX) },
    { key = "healthRegen", late = true, name = SI_LIBFURY_HEALTH_REGEN, tip = SI_LIBFURY_HEALTH_REGEN_TIP, after = "maxStamina",
        value = Stat(STAT_HEALTH_REGEN_COMBAT) },
}

-- What a new install ticks in each role.
Hud.METER_START = {
    tank = { "physical", "spell", "mitigation", "cost" },
    healer = { "power", "critChance", "healingDone", "maxMagicka", "magicka" },
    dps = { "pen", "penTarget", "critChance", "critDamage", "power" },
}
