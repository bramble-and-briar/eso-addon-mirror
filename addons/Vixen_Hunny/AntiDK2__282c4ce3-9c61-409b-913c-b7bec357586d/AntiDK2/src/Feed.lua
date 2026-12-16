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
    end
    -- Stun alerts (Petrify family, Standard) are NOT handled here: LibFights
    -- only forwards events once a fight is running, and a stun's first event
    -- is an "effect" result that never starts one. See the stun watch below.
end

-- ── Stun watch (direct, independent of LibFights) ───────────────────────────
-- Matched by skill NAME so every rank, morph and sub-effect id counts
-- (Petrify's stun, Fossilize's immobilize, the damage hit, ...). Results are
-- cached per ability id, so each id is name-checked once.
local familyCache = {}

local function FamilyOf(abilityId, abilityName)
    local fam = familyCache[abilityId]
    if fam ~= nil then return fam or nil end
    fam = T.FamilyForId(abilityId)
    if not fam then
        local name = abilityName
        if not name or name == "" then name = GetAbilityName(abilityId) end
        fam = T.FamilyForName(zo_strformat(SI_ABILITY_NAME, name or ""))
    end
    familyCache[abilityId] = fam or false
    return fam
end

-- Only effects OTHER players put on you count. Your own buffs (your own
-- Standard, your own Petrify / Fossilize morph buffs), your pets', your
-- companion's and your group's are ignored.
local FRIENDLY = {
    [COMBAT_UNIT_TYPE_PLAYER] = true,
    [COMBAT_UNIT_TYPE_PLAYER_PET or -1] = true,
    [COMBAT_UNIT_TYPE_PLAYER_COMPANION or -2] = true,
    [COMBAT_UNIT_TYPE_GROUP or -3] = true,
}
-- The one exception: the game sometimes reports the crowd control itself
-- (the stun / root landing on you) with you as the source. You can't stun
-- yourself, so these results are kept and credited to the last DK that hit you.
local CC_RESULT = {
    [ACTION_RESULT_STUNNED] = true,
    [ACTION_RESULT_ROOTED or -1] = true,
    [ACTION_RESULT_KNOCKBACK or -1] = true,
    [ACTION_RESULT_LEVITATED or -1] = true,
}

local function IsFromOthers(sourceType, sourceName)
    if FRIENDLY[sourceType] then return false end
    if ADK.IsPlayerName(sourceName) then return false end
    return true
end

--- name to credit, "" = credit the last DK that hit you, nil = ignore
local function StunSource(sourceName, sourceType, result)
    if IsFromOthers(sourceType, sourceName) then return ADK.CleanName(sourceName) end
    if CC_RESULT[result] and sourceType == COMBAT_UNIT_TYPE_PLAYER then return "" end
    return nil
end

-- /antidk debug: print matched stun events, and any unmatched hard CC on you,
-- so new or renamed ability ids can be spotted in chat
Feed.debugStuns = false
local CC_DEBUG = {
    [ACTION_RESULT_STUNNED] = true, [ACTION_RESULT_ROOTED or -1] = true,
    [ACTION_RESULT_KNOCKBACK or -1] = true, [ACTION_RESULT_FEARED or -1] = true,
}

local function OnStunCombat(_, result, _, abilityName, _, _, sourceName, sourceType, _, _, _, _, _, _, _, _, abilityId)
    if result == ACTION_RESULT_EFFECT_FADED then return end
    local fam = FamilyOf(abilityId, abilityName)
    if Feed.debugStuns and (fam or CC_DEBUG[result]) then
        ADK.Msg(string.format("%s id=%d \"%s\" result=%d from \"%s\"",
            fam and ADK.Colorize(ADK.COLORS.GOOD, "match " .. fam) or ADK.Colorize(ADK.COLORS.WARN, "unmatched CC"),
            abilityId, tostring(abilityName), result, tostring(sourceName)))
    end
    if not fam then return end
    local src = StunSource(sourceName, sourceType, result)
    if src == nil then return end            -- your own / your group's effect
    T.OnDangerFamily(fam, abilityId, src)
end

-- the stun as a debuff on you, in case no combat event names it
-- (arg 10 is the game's unused deprecatedBuffType; effectType is arg 11)
local function OnStunEffect(_, changeType, _, effectName, _, _, _, _, _, _, effectType, _, _, _, _, abilityId, sourceType)
    if changeType ~= EFFECT_RESULT_GAINED then return end
    if effectType ~= BUFF_EFFECT_TYPE_DEBUFF then return end       -- buffs are never a threat
    if FRIENDLY[sourceType] then return end                       -- yours / your group's
    local fam = FamilyOf(abilityId, effectName)
    if fam then T.OnDangerFamily(fam, abilityId, "") end
end

local function RegisterStunWatch()
    local ns = ADK.name .. "_StunCombat"
    EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, ADK.Guard("Stun watch", OnStunCombat))
    EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)

    ns = ADK.name .. "_StunEffect"
    EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, ADK.Guard("Stun debuff watch", OnStunEffect))
    EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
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
    if not IsUnitAttackable("reticleover") then return end      -- a friendly DK is no threat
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
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, ADK.Guard("Target buffs", OnTargetEffect))
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_ABILITY_ID, id, REGISTER_FILTER_UNIT_TAG, "reticleover")
    end
end

-- ── Logging ──────────────────────────────────────────────────────────────────
-- LibFights' defaults are built for parsing (raw log of 20,000 events per
-- fight, 25 fights kept in memory, target debuffs, power, casts). In
-- Cyrodiil, where fights start and end every few seconds, that grows until
-- the game unloads add-ons. AntiDK2 only needs hits on you, deaths and the
-- incoming-damage model, so it starts LibFights with this lean profile.
-- (Only applies when AntiDK2 is the one starting it.)
local LEAN_PROFILE = {
    rawEvents          = false,   -- no per-fight raw event log
    trackTargetEffects = false,   -- AntiDK2 watches reticle buffs itself
    trackPower         = false,
    trackCasts         = false,
    groupMode          = false,
    saveFights         = false,
    modelsEnabled      = true,    -- incoming DR + predicted Corrosive tick
    buildDetail        = "basic",
    statSampleMs       = 2000,
    maxFightsInMemory  = 3,
    deathRecapSize     = 12,
}

function Feed.EnsureLogging()
    if not Feed.HasLibFights() or not ADK.Get("autoStartLibFights") then return end
    if not LF.Is_Logging() then LF.Start_Logging(ZO_ShallowTableCopy(LEAN_PROFILE)) end
end

local function OnCombatState(_, inCombat)
    ADK.UI.Kit.RefreshVisibility()
    zo_callLater(ADK.UI.Kit.RefreshVisibility, 250)   -- in case the event beat IsUnitInCombat
    if inCombat then
        T.DropTestData()
        Feed.EnsureLogging()
    else
        T.ScheduleHistoryFlush()
    end
end

-- Every zone change: nothing from the last zone may stay on screen.
local function OnZoned() ADK.ClearFrames() end

-- Before a reload / logout / zone change: close the running fight and write
-- the buffered history while the old zone is still known.
local function OnLeaving()
    T.OnFightEnded()
    T.FlushHistory()
end

function Feed.Init()
    RegisterStunWatch()   -- works with or without LibFights
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_Zoned", EVENT_PLAYER_ACTIVATED, ADK.Guard("Zone change", OnZoned))
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_Alive", EVENT_PLAYER_ALIVE, ADK.Guard("Revive", ADK.UI.Kit.RefreshVisibility))
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_CombatState", EVENT_PLAYER_COMBAT_STATE, ADK.Guard("Combat state", OnCombatState))
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_Deactivated", EVENT_PLAYER_DEACTIVATED, ADK.Guard("History", OnLeaving))
    if not Feed.HasLibFights() then
        ADK.Msg(ADK.Colorize(ADK.COLORS.DANGER, "LibFights is missing or out of date - combat tracking is off."))
        return false
    end
    local EV = LF.EVENTS
    -- guarded: these run inside LibFights' own handlers, so an AntiDK2 error
    -- must never propagate into LibFights
    LF.RegisterCallback(EV.COMBAT_EVENT,    ADK.Guard("Combat feed", OnCombat))
    LF.RegisterCallback(EV.DEATH,           ADK.Guard("Death", OnDeath))
    LF.RegisterCallback(EV.FIGHT_STARTED,   ADK.Guard("Fight start", OnFightStarted))
    LF.RegisterCallback(EV.FIGHT_ENDED,     ADK.Guard("Fight end", OnFightEnded))
    LF.RegisterCallback(EV.LOGGING_STARTED, ADK.Guard("Logging", OnLoggingChanged))
    LF.RegisterCallback(EV.LOGGING_STOPPED, ADK.Guard("Logging", OnLoggingChanged))

    RegisterTargetEffects()
    -- Fallback reset: LibFights only reports deaths inside a fight
    EVENT_MANAGER:RegisterForEvent(ADK.name .. "_Dead", EVENT_PLAYER_DEAD, ADK.Guard("Death", function()
        if not Feed.CurrentFight() then T.OnPlayerDeath(nil) end
    end))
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
