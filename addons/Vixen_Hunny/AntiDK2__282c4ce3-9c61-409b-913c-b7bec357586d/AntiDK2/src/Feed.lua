--[[---------------------------------------------------------------------------
    AntiDK2 - Feed (LibFights)

    LibFights owns EVENT_COMBAT_EVENT for you as source and target. AntiDK2
    subscribes to its callbacks instead of registering its own combat
    listeners:
        COMBAT_EVENT   incoming hits, DoT ticks, stagger / CC effects on you
        DEATH          your death, with LibFights' death recap
        FIGHT_STARTED / FIGHT_ENDED   history rows and state resets
        LOGGING_*      the LIVE / IDLE dot on the radar

    The one thing LibFights can't see is a buff on an enemy (Seething Fury
    and Flame Lash stacks live on the DK). Those come from EVENT_EFFECT_CHANGED
    on `reticleover`, filtered to the two ability ids so it costs nothing.
-----------------------------------------------------------------------------]]

local ADK  = AntiDK2
local Feed = ADK.Feed
local T    = ADK.Trackers
local IDS  = ADK.IDS
local LF   = LibFights

local DIR_IN, DIR_SELF = 2, 3
if LF and LF.Fight and LF.Fight.DIR then
    DIR_IN, DIR_SELF = LF.Fight.DIR.IN, LF.Fight.DIR.SELF
end

local EFFECT_RESULT = {
    [ACTION_RESULT_EFFECT_GAINED] = true,
    [ACTION_RESULT_EFFECT_GAINED_DURATION or -1] = true,
}
local DOT_RESULT = {
    [ACTION_RESULT_DOT_TICK] = false,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
}

function Feed.HasLibFights()
    return type(LF) == "table" and type(LF.RegisterCallback) == "function"
end

function Feed.IsLive()
    return Feed.HasLibFights() and LF.Is_Logging and LF.Is_Logging() or false
end

function Feed.CurrentFight()
    return Feed.HasLibFights() and LF.GetCurrentFight and LF.GetCurrentFight() or nil
end

-- ── LibFights callbacks ──────────────────────────────────────────────────────
local function OnCombat(f, dir, cat, result, abilityId, hit, overflow, srcId, tgtId, damageType)
    if dir ~= DIR_IN and dir ~= DIR_SELF then return end
    local source = f:GetUnitName(srcId) or ""
    hit = hit or 0

    -- Wing Buffet: stagger effect on you (often reported with you as source)
    if abilityId == IDS.WING_BUFFET then
        if EFFECT_RESULT[result] then T.OnWingBuffet(dir == DIR_SELF and "" or source) end
        return
    end
    if dir ~= DIR_IN then return end

    local isDK = ADK.Data.IsDKAbility(abilityId)
    if cat == "damage" and hit > 0 then
        T.OnIncomingDamage(source, abilityId, hit, isDK)
    end

    if abilityId == IDS.CORROSIVE_ARMOR then
        local crit = DOT_RESULT[result]
        if crit ~= nil then T.OnCorrosiveTick(source, hit, crit) end
    elseif abilityId == IDS.MOLTEN_ATTACK then
        if cat == "damage" or cat == "avoid" then T.OnMoltenWhipHit(source) end
    elseif abilityId == IDS.MOLTEN_WHIP then
        if EFFECT_RESULT[result] then T.AddWhipStack(source) end
    elseif abilityId == IDS.POWER_LASH then
        if cat == "damage" or cat == "avoid" then T.OnPowerLashHit(source) end
    elseif T.ALERT_IDS[abilityId] and result ~= ACTION_RESULT_EFFECT_FADED then
        -- one alert per cast: the first damage/effect/CC result opens it,
        -- Alerts.Show folds repeats from the same source into that card
        T.OnDangerAbility(abilityId, source)
    end
end

local function OnDeath(f, d)
    if d and d.unitTag == "player" then T.OnPlayerDeath(d.recap) end
end

local function OnFightStarted(f) T.OnFightStarted(f and f.id) end
local function OnFightEnded(f)   T.OnFightEnded(f and f.id) end

local function OnLoggingChanged()
    if ADK.UI.Radar then ADK.UI.Radar.MarkDirty() end
end

-- ── Enemy buffs (reticle target) ─────────────────────────────────────────────
local function OnTargetEffect(_, changeType, _, _, _, _, _, stackCount, _, _, _, _, _, unitName, _, abilityId)
    local name = ADK.CleanName(unitName)
    if name == "" or ADK.IsPlayerName(name) then return end
    local stacks = (changeType == EFFECT_RESULT_FADED) and 0 or (stackCount or 1)
    if abilityId == IDS.MOLTEN_WHIP then
        T.SetWhipStacks(name, stacks)
    elseif abilityId == IDS.POWER_LASH_EFFECT then
        -- the empowerment is "5 lashes ready"; stackCount is 0 on some ranks
        if changeType ~= EFFECT_RESULT_FADED and stacks <= 1 then stacks = T.LASH_MAX end
        T.SetLashStacks(name, stacks)
    end
end

local function RegisterTargetEffects()
    for _, id in ipairs({ IDS.MOLTEN_WHIP, IDS.POWER_LASH_EFFECT }) do
        local ns = ADK.name .. "_Effect" .. id
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, OnTargetEffect)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_ABILITY_ID, id, REGISTER_FILTER_UNIT_TAG, "reticleover")
    end
end

-- ── Logging ──────────────────────────────────────────────────────────────────
function Feed.EnsureLogging()
    if not Feed.HasLibFights() or not ADK.Get("autoStartLibFights") then return end
    if not LF.Is_Logging() then LF.Start_Logging() end
end

local function OnCombatState(_, inCombat)
    if inCombat then Feed.EnsureLogging() end
end

function Feed.Init()
    if not Feed.HasLibFights() then
        ADK.Msg(ADK.Colorize(ADK.COLORS.DANGER, "LibFights is missing or out of date - combat tracking is off."))
        return false
    end
    local EV = LF.EVENTS
    LF.RegisterCallback(EV.COMBAT_EVENT,    OnCombat)
    LF.RegisterCallback(EV.DEATH,           OnDeath)
    LF.RegisterCallback(EV.FIGHT_STARTED,   OnFightStarted)
    LF.RegisterCallback(EV.FIGHT_ENDED,     OnFightEnded)
    LF.RegisterCallback(EV.LOGGING_STARTED, OnLoggingChanged)
    LF.RegisterCallback(EV.LOGGING_STOPPED, OnLoggingChanged)

    RegisterTargetEffects()
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_CombatState", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    -- Fallback reset: LibFights only reports deaths inside a fight
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_Dead", EVENT_PLAYER_DEAD, function()
        if not Feed.CurrentFight() then T.OnPlayerDeath(nil) end
    end)
    return true
end

-- ── Model read-outs for the UI ───────────────────────────────────────────────
function Feed.IncomingDR()
    if not (LF and LF.Models and LF.Models.GetIncomingDR) then return nil end
    local ok, r = pcall(LF.Models.GetIncomingDR)
    if ok and r and (r.totalDRPct or 0) > 0 then return r.totalDRPct end
    return nil
end

--- predicted (average, peak) of an enemy ability hitting you right now
function Feed.PredictIncoming(abilityId, damageType)
    if not (LF and LF.Models and LF.Models.PredictIncomingHit) then return nil end
    local ok, avg, peak = pcall(LF.Models.PredictIncomingHit, abilityId, damageType or DAMAGE_TYPE_POISON)
    if ok then return avg, peak end
    return nil
end

function Feed.FightClock()
    local f = Feed.CurrentFight()
    if not f then return nil end
    local ok, sec = pcall(f.GetDurationSec, f)
    local okD, dtps = pcall(f.GetDTPS, f)
    return ok and sec or nil, okD and dtps or nil
end
