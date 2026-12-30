-- Battle Box: the numbers of the fight you are in, or of the last one. Every role has every line; the
-- Tank page shows the same lines.

local L = LibFury
local Roles, Hud = L.Roles, L.Roles.Pieces
local N = Roles.Now

local TICK = 500
local MISS_RED = 2000            -- ms: a new missed block shows red this long

local function Pct(share) return zo_round(share * 100) .. "%" end

-- A share and its color: green from `good` up, orange from `fair` up, red under that.
local function Share(share, good, fair)
    if not share then return "-", "MUTED" end
    return Pct(share), share >= good and "GOOD" or share >= fair and "WARN" or "BAD"
end

-- "123.4k, 5,200/s"; after a fight the second number is its average.
local function Total(c, now, T, sum, healed)
    local format = "%s, %s/s"
    if c.endMs then format = GetString(SI_LIBFURY_TOTAL_AVG) end
    return string.format(format, T.Short(sum), T.Short(N.InPerSecond(c, now, healed)))
end

-- The average of a resource, and how much of the fight it was low.
local function Level(key)
    return function(c)
        if c.samples == 0 then return "-", "MUTED" end
        local average = c.level[key] / c.samples
        local _, color = Share(average, 0.6, 0.35)
        if c.low[key] > 0 then
            return zo_strformat(SI_LIBFURY_PCT_LOW_TIME, Pct(average), L.Clock(c.low[key] * N.TICK)), color
        end
        return Pct(average), color
    end
end

local function Debuff(english)
    return function(c) return Share(c.targetLooks > 0 and (c.debuffs[english] or 0) / c.targetLooks or nil, 0.9, 0.7) end
end

local LINES = {
    { key = "time", name = SI_LIBFURY_LIVE_TIME, tip = SI_LIBFURY_LIVE_TIME_TIP, needs = { "time" },
        value = function(c, now) return L.Clock(N.Ms(c, now)), "TEXT" end },
    { key = "taunt", role = "tank", name = SI_LIBFURY_LINE_TAUNT, tip = SI_LIBFURY_LINE_TAUNT_TIP, needs = { "taunts" },
        value = function(_, now) return Share(Roles.Taunts.Uptime(Roles.Taunts.Fight(), now), 0.9, 0.7) end },
    { key = "block", role = "tank", name = SI_LIBFURY_LINE_BLOCK, tip = SI_LIBFURY_LINE_BLOCK_TIP, needs = { "levels" },
        value = function(c) return c.samples > 0 and Pct(c.blockSamples / c.samples) or "-", "TEXT" end },
    { key = "taken", role = "tank", name = SI_LIBFURY_LINE_TAKEN, tip = SI_LIBFURY_LINE_TAKEN_TIP, needs = { "taken" },
        value = function(c, now, T) return Total(c, now, T, c.taken), "TEXT" end },
    { key = "biggest", role = "tank", name = SI_LIBFURY_LINE_BIGGEST, tip = SI_LIBFURY_LINE_BIGGEST_TIP, needs = { "taken" },
        value = function(c, _, T) return T.Short(c.biggest), "TEXT" end },
    { key = "healed", role = "tank", name = SI_LIBFURY_LINE_HEALED, tip = SI_LIBFURY_LINE_HEALED_TIP, needs = { "taken" },
        value = function(c, now, T) return Total(c, now, T, c.healed, true) end },
    { key = "blocked", role = "tank", name = SI_LIBFURY_LINE_BLOCKED, tip = SI_LIBFURY_LINE_BLOCKED_TIP, needs = { "taken" },
        value = function(c)
            if c.canBlock == 0 then return "-", "MUTED" end
            local share, color = Share(c.blocks / c.canBlock, 0.7, 0.4)
            return string.format("%d / %d (%s)", c.blocks, c.canBlock, share), color
        end },
    { key = "missed", role = "tank", name = SI_LIBFURY_LINE_MISSED, tip = SI_LIBFURY_LINE_MISSED_TIP, needs = { "taken" },
        value = function(c, now, T)
            local miss = c.miss
            if miss.count == 0 then return "0" end
            local color = now - miss.lastMs < MISS_RED and "BAD" or "WARN"
            return string.format(GetString(SI_LIBFURY_MISSED_LAST), miss.count, T.Short(miss.last)), color
        end },
    { key = "health", late = true, name = SI_ATTRIBUTES1, tip = SI_LIBFURY_LINE_HEALTH_TIP, needs = { "levels" },
        value = Level("health") },
    { key = "stamina", late = true, name = SI_ATTRIBUTES3, tip = SI_LIBFURY_LINE_STAMINA_TIP, needs = { "levels" },
        value = Level("stamina") },
    { key = "magicka", late = true, name = SI_ATTRIBUTES2, tip = SI_LIBFURY_LINE_MAGICKA_TIP, needs = { "levels" },
        value = Level("magicka") },
    { key = "base", role = "tank", name = SI_LIBFURY_LINE_BASE, tip = SI_LIBFURY_LINE_BASE_TIP, needs = { "taken" },
        value = function(c, _, T)
            if c.base <= 0 then return "-", "MUTED" end
            local saved = math.max(1 - c.taken / c.base, 0)
            return string.format(GetString(SI_LIBFURY_SAVED_PCT), T.Short(c.base), zo_round(saved * 100)), "TEXT"
        end },
    { key = "shield", role = "tank", name = SI_LIBFURY_SHIELDED, tip = SI_LIBFURY_LINE_SHIELD_TIP, needs = { "taken" },
        value = function(c, _, T) return T.Short(c.shield), "TEXT" end },
    { key = "majorBreach", late = true, name = Roles.Effect("Major Breach"), tip = SI_LIBFURY_LINE_MAJOR_BREACH_TIP,
        needs = { "debuffs" }, value = Debuff("Major Breach") },
    { key = "minorBreach", late = true, name = Roles.Effect("Minor Breach"), tip = SI_LIBFURY_LINE_MINOR_BREACH_TIP,
        needs = { "debuffs" }, value = Debuff("Minor Breach") },
    { key = "minorVuln", late = true, name = Roles.Effect("Minor Vulnerability"), tip = SI_LIBFURY_LINE_MINOR_VULN_TIP,
        needs = { "debuffs" }, value = Debuff("Minor Vulnerability") },
    { key = "offBalance", late = true, name = SI_LIBFURY_OFF_BALANCE, tip = SI_LIBFURY_LINE_OFF_BALANCE_TIP, needs = { "debuffs" },
        value = Debuff("Off Balance") },
    { key = "hps", role = "healer", name = SI_LIBFURY_HEALING, tip = SI_LIBFURY_LINE_HPS_TIP, needs = { "healing" },
        value = function(c, now, T) return T.Short(N.Hps(c, now)) end },
    { key = "raw", role = "healer", name = SI_LIBFURY_LINE_RAW, tip = SI_LIBFURY_LINE_RAW_TIP, needs = { "healing" },
        value = function(c, now, T) return T.Short(N.Hps(c, now, true)), "TEXT" end },
    { key = "over", role = "healer", name = SI_LIBFURY_OVERHEAL, tip = SI_LIBFURY_LINE_OVER_TIP, needs = { "healing" },
        value = function(c)
            local total = c.healing + c.overheal
            return Pct(total > 0 and c.overheal / total or 0), "TEXT"
        end },
    { key = "gaveShield", role = "healer", name = SI_LIBFURY_LINE_GAVE_SHIELD, tip = SI_LIBFURY_LINE_GAVE_SHIELD_TIP,
        needs = { "healing" }, value = function(c, now, T) return T.Short(N.Shielded(c, now)) end },
    { key = "hpsShield", role = "healer", name = SI_LIBFURY_LINE_HPS_SHIELD, tip = SI_LIBFURY_LINE_HPS_SHIELD_TIP,
        needs = { "healing" }, value = function(c, now, T) return T.Short(N.Hps(c, now) + N.Shielded(c, now)) end },
    { key = "dps", role = "dps", name = SI_LIBFURY_LINE_DPS, tip = SI_LIBFURY_LINE_DPS_TIP, needs = { "damage" },
        value = function(c, now, T) return T.Short(N.Dps(c, now)) end },
    { key = "boss", role = "dps", name = SI_LIBFURY_LINE_BOSS, tip = SI_LIBFURY_LINE_BOSS_TIP, needs = { "damage" },
        value = function(c, now, T)
            if not c.boss then return "-", "MUTED" end
            return T.Short(N.Dps(c, now, true))
        end },
    { key = "onBoss", role = "dps", name = SI_LIBFURY_LINE_ON_BOSS, tip = SI_LIBFURY_LINE_ON_BOSS_TIP, needs = { "damage" },
        value = function(c)
            if not c.boss or c.all.dmg == 0 then return "-", "MUTED" end
            return Pct(c.onBoss.dmg / c.all.dmg), "TEXT"
        end },
    { key = "crits", role = "dps", name = SI_LIBFURY_LINE_CRITS, tip = SI_LIBFURY_LINE_CRITS_TIP, needs = { "damage" },
        value = function(c)
            if c.hitsOut == 0 then return "-", "MUTED" end
            return Pct(c.critsOut / c.hitsOut), "TEXT"
        end },
    { key = "best", role = "dps", name = SI_LIBFURY_LINE_BEST, tip = SI_LIBFURY_LINE_BEST_TIP, needs = { "damage" },
        value = function(c, _, T) return T.Short(c.best), "TEXT" end },
    { key = "deaths", role = "healer", name = SI_LIBFURY_LINE_DEATHS, tip = SI_LIBFURY_LINE_DEATHS_TIP, needs = { "deaths" },
        value = function(c) return tostring(c.deaths), c.deaths == 0 and "GOOD" or "BAD" end },
}

for _, line in ipairs(Roles.Share.LINES) do LINES[#LINES + 1] = line end

local liveBox = {
    key = "live", title = SI_LIBFURY_LIVE_TITLE, tip = SI_LIBFURY_LIVE_SHOW_TIP, lines = LINES, first = { -640, 170 },
    start = { tank = { "time", "taunt", "block", "taken", "biggest", "healed", "blocked", "missed", "health", "stamina", "magicka",
        "base", "shield", "tankOthers", "healerOthers", "dpsOthers" },
        healer = { "time", "hps", "raw", "over", "gaveShield", "hpsShield", "tankOthers", "healerOthers", "dpsOthers" },
        dps = { "time", "dps", "boss", "tankOthers", "healerOthers", "dpsOthers" } },
    defaults = { liveLook = "column", liveBossOnly = false, missPercent = 30 }, walk = { "liveLook" },
}

function liveBox.Make(A, piece)
    A.RowBox(piece, TICK, function(R, now)
        local sv, T, c = A.SV(), A.Theme, N.Fight()
        R.Strip(sv.liveLook == "strip")
        for _, line in ipairs(A.HudLines("live")) do
            if sv.liveLines[line.key] and line.rows then
                line.rows(R, T)
            elseif sv.liveLines[line.key] then
                local text, color = "-", "MUTED"
                if c.startMs > 0 then text, color = line.value(c, now, T) end
                R.Add(Hud.Text(line.name), text, { color = T[color or "GOOD"], tip = line.tip })
            end
        end
        local rhythm = Hud.byKey.rhythm
        if rhythm.Inside(A) and A.RoleOk("rhythm" .. A.about.only) then rhythm.Rows(R, A, now) end
        return R.Count() > 0
    end)
end

function liveBox.Settings(A, off)
    return {
        shows = { A.Slider("missPercent", GetString(SI_LIBFURY_BIG_HIT), GetString(SI_LIBFURY_BIG_HIT_TIP), 5, 100, 1, off) },
        when = { A.Switch("liveBossOnly", GetString(SI_LIBFURY_LIVE_BOSS_ONLY), GetString(SI_LIBFURY_LIVE_BOSS_ONLY_TIP),
            function() return off() or not A.SV().liveCombatOnly end) },
        look = { A.Choice("liveLook", GetString(SI_LIBFURY_LAYOUT), GetString(SI_LIBFURY_LIVE_LOOK_TIP),
            { GetString(SI_LIBFURY_LIVE_LOOK_COLUMN), GetString(SI_LIBFURY_LIVE_LOOK_STRIP) }, { "column", "strip" }, off) },
    }
end

Hud.Add(liveBox)
