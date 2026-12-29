CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Conservative assumptions for the optional PvP forecast.
-- Unknown target statistics remain scenarios supplied by the live adapter.
CombatCue.Pvp = {}
local P = CombatCue.Pvp
local function finite(n) return type(n) == "number" and n == n and n > 0 and n < math.huge end
function P.Policy(profile, hostile, playerTarget, maxHealth, battleSpirit, english)
    if profile ~= "pvp" then return false end
    if not english then return false, "PvP forecast needs English effect names." end
    if not battleSpirit or not finite(battleSpirit.remaining) or battleSpirit.remaining < 8 then
        return false, "Battle Spirit is not observable."
    end
    if hostile and (not playerTarget or not finite(maxHealth) or maxHealth <= 100) then
        return false, "A player target with observable Health is required."
    end
    return true
end
function P.Target(target, names)
    target.pvpForecast = true
    target.pvpDefenses = {}
    for _, name in ipairs({ "major protection", "minor protection", "major evasion", "minor evasion", "major resolve", "minor resolve" }) do
        local visible = names and names[name]
        if visible and finite(visible.remaining) then target.pvpDefenses[name] = visible.remaining end
    end
end
-- This assumed cleanse rate discounts removable single-target damage over time.
-- It is a sensitivity heuristic, not a measured enemy behavior rate.
function P.MarkDot(tick, source, at)
    if source.kind == "dot" and source.targetMode == "single" and not source.isProc
        and not source.statusEffect and not source.pet then tick.pvpDotStartedAt = at end
end
function P.ArmorBonus(target)
    if not target.pvpForecast or target.kind ~= "player" then return 0 end
    local t, defenses = target.pvpTime or 0, target.pvpDefenses or {}
    return ((defenses["major resolve"] or 0) > t and 5948 or 0)
        + ((defenses["minor resolve"] or 0) > t and 2974 or 0)
end
function P.DamageFactor(component, target)
    if not target.pvpForecast or target.kind ~= "player" then return 1 end
    local t, defenses = target.pvpTime or 0, target.pvpDefenses or {}
    local factor = 0.5
    if (defenses["major protection"] or 0) > t then factor = factor * 0.90 end
    if (defenses["minor protection"] or 0) > t then factor = factor * 0.95 end
    if component.targetMode == "area" then
        if (defenses["major evasion"] or 0) > t then factor = factor * 0.80 end
        if (defenses["minor evasion"] or 0) > t then factor = factor * 0.90 end
    end
    if component.pvpDotStartedAt then
        factor = factor * math.exp(-0.12 * math.max(0, t - component.pvpDotStartedAt))
    end
    return factor
end
function P.HealFactor(stats) return stats.pvpForecast and 0.45 or 1 end
