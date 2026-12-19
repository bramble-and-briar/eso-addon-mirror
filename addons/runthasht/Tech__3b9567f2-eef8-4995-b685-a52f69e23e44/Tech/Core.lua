--[[
    Tech - Core.lua
    ------------------------------------------------------------------
    Namespace, SavedVariables, combat / effect event handling, the burst
    timer model, PvP zone and duel gating, zone-change cleanup, the
    /techdebug hostile ability logger and slash commands.

    Event model (the pattern used by Action Duration Reminder, Srendarr and
    LibCombatAlerts)
      * Every tracked ability ID gets its own EVENT_COMBAT_EVENT and
        EVENT_EFFECT_CHANGED registration, filtered in the engine with
        REGISTER_FILTER_ABILITY_ID plus a unit filter:
          danger   target = you (combat) / unit tag "player" (effects)
          bursts   source = you or your group (combat) /
                   unit tag "player" or prefix "group" (effects)
        Events for every other ability are dropped by the game before
        they reach Lua, so a 60-player Cyrodiil fight costs nothing for
        abilities Tech does not track.
      * Burst timers only listen to each skill's CAST IDs. Periodic tick /
        pulse IDs are never registered, so they can never restart a bar.
      * Listeners exist while you are in a PvP zone or a duel (unless
        "Only active in PvP zones" is off, then everywhere).

    Who counts as hostile
      Everyone except you, your pets / companion and your group. A duel
      opponent counts as hostile even when they are in your group.

    Console notes
      * No keyboard-only APIs. Everything the slash commands do is also in
        the gamepad settings menu (Settings.lua).
      * Zone changes (EVENT_PLAYER_ACTIVATED) clear every runtime table:
        bars, throttles, name caches, duel state and spare pool entries.
]]

Tech = Tech or {}
local Tech = Tech

Tech.name        = "Tech"            -- must match the folder and manifest name exactly
Tech.displayName = "Tech"
Tech.version     = "1.1.0"
Tech.svName      = "TechSavedVars"   -- must match "## SavedVariables:" in Tech.addon
Tech.svVersion   = 1

local EM = EVENT_MANAGER
local NS = Tech.name

-- Bump when the compact bar layout defaults change, so existing players
-- get the new sizes once (their positions are kept).
local BAR_LAYOUT_VERSION = 2

----------------------------------------------------------------------
-- Defaults (category / skill tables are filled from AbilityData.lua)
----------------------------------------------------------------------
Tech.defaults = {
    enabled = true,
    pvpOnly = true,   -- only listen in Cyrodiil, Imperial City, battlegrounds and duels
    debug   = false,  -- broad listeners + chat output to find new ability IDs
    alerts = {
        enabled  = true,
        scale    = 1.0,
        fontSize = 48,
        holdTime = 1.6,   -- seconds fully visible
        fadeTime = 0.4,   -- seconds to fade out
        throttle = 2.0,   -- per-alert-type cooldown in seconds
        sound    = "GENERAL_ALERT_ERROR",
        offsetX  = 0,     -- offsets are from the screen centre
        offsetY  = -260,
        categories = {},
    },
    bars = {
        enabled         = true,
        showSelf        = true,
        showGroup       = true,
        labelMode       = "NONE",  -- NONE (countdown only), INITIAL or NAME
        useDisplayNames = false,
        scale           = 1.0,
        width           = 160,
        height          = 14,
        spacing         = 2,
        maxBars         = 8,
        fontSize        = 11,
        growUp          = false,
        offsetX         = 430,
        offsetY         = 40,
        skills = {},
    },
    sync = {
        send    = true,   -- broadcast your own casts (needs LibGroupBroadcast)
        receive = true,   -- show casts shared by group members running Tech
    },
}

Tech.SOUND_CHOICES = {
    { name = "None",                 data = "NONE" },
    { name = "Alert (error buzz)",   data = "GENERAL_ALERT_ERROR" },
    { name = "Duel start",           data = "DUEL_START" },
    { name = "Countdown tick",       data = "COUNTDOWN_TICK" },
    { name = "New notification",     data = "NEW_NOTIFICATION" },
    { name = "Ultimate ready",       data = "ABILITY_ULTIMATE_READY" },
}

Tech.LABEL_CHOICES = {
    { name = "Countdown only",            data = "NONE" },
    { name = "Caster initial + countdown", data = "INITIAL" },
    { name = "Caster name + countdown",    data = "NAME" },
}

----------------------------------------------------------------------
-- Runtime state (never saved)
----------------------------------------------------------------------
Tech.state = {
    dangerActive = false,
    burstActive  = false,
    debugMode    = 0,      -- 0 off, 1 danger, 2 bursts, 3 both
    unlocked     = false,
    preview      = false,
}

Tech.bursts = {}         -- active burst bar entries (see StartBurst)
local bursts = Tech.bursts
local burstPool = {}     -- recycled entry tables, fewer allocations in big fights
local POOL_KEEP = 16     -- spare entries kept after a zone change
local MERGE_WINDOW = 1.0 -- seconds: events this close to a bar's start are the same cast
local FADE_GRACE = 0.5   -- seconds a faded aura waits before its bar is removed
local entrySerial = 0    -- bumps on every new / restarted bar (lets the UI refresh rows)
local lastAlertAt = {}   -- [dangerKey] = frame time of last alert
local debugSeen = {}     -- [abilityId] = true, so debug prints each id once
local debugSeenCount = 0

local duel = { active = false, partner = nil, partnerGrouped = false }

local L                  -- lookup tables built from AbilityData
local BURST              -- Tech.Data.BURST, set at load

local function Now()
    return GetFrameTimeSeconds()
end

local function Print(msg)
    d("|cF97316[Tech]|r " .. tostring(msg))
end
Tech.Print = Print

----------------------------------------------------------------------
-- Names
----------------------------------------------------------------------
local nameCache, nameCacheSize = {}, 0
local displayNameByChar = {}

-- Strips gender / grammar markup such as "^Mx" from character names.
function Tech.FormatName(rawName)
    if not rawName or rawName == "" then
        return "?"
    end
    local cached = nameCache[rawName]
    if cached then
        return cached
    end
    if nameCacheSize > 200 then
        ZO_ClearTable(nameCache)
        nameCacheSize = 0
    end
    local formatted = zo_strformat(SI_UNIT_NAME, rawName)
    nameCache[rawName] = formatted
    nameCacheSize = nameCacheSize + 1
    return formatted
end

function Tech.RebuildRoster()
    ZO_ClearTable(displayNameByChar)
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then
            displayNameByChar[Tech.FormatName(GetUnitName(tag))] = GetUnitDisplayName(tag)
        end
    end
    Tech.playerName = Tech.FormatName(GetUnitName("player"))
    Tech.playerDisplayName = GetUnitDisplayName("player")
    duel.partnerGrouped = duel.partner ~= nil and displayNameByChar[duel.partner] ~= nil
end

-- [character name] = account name for everyone in the group (you included).
function Tech.GetRosterNames()
    return displayNameByChar
end

-- The caster name used on a bar (character or account name).
function Tech.GetCasterLabel(entry)
    if Tech.sv.bars.useDisplayNames then
        if entry.isSelf then
            return Tech.playerDisplayName or entry.caster
        end
        local displayName = displayNameByChar[entry.caster]
        if displayName and displayName ~= "" then
            return displayName
        end
    end
    return entry.caster
end

----------------------------------------------------------------------
-- Duels: an opponent may be in your group, and duels happen outside
-- PvP zones, so both need special handling.
----------------------------------------------------------------------
local function SetDuel(active, partnerName)
    duel.active = active and true or false
    if duel.active and partnerName and partnerName ~= "" then
        duel.partner = Tech.FormatName(partnerName)
    elseif not duel.active then
        duel.partner = nil
    end
    duel.partnerGrouped = duel.partner ~= nil and displayNameByChar[duel.partner] ~= nil
    if Tech.sv then
        Tech.RefreshActivation()
    end
end

local function ReadDuelFromGame()
    local duelState, partnerName = GetDuelInfo()
    local active = (DUEL_STATE_DUELING ~= nil and duelState == DUEL_STATE_DUELING)
        or (DUEL_STATE_DUEL_PENDING ~= nil and duelState == DUEL_STATE_DUEL_PENDING)
    return active, partnerName
end

local function OnDuelStarting()
    local _, partnerName = GetDuelInfo()
    SetDuel(true, partnerName)
end

local function OnDuelFinished()
    SetDuel(false)
end

function Tech.IsDueling()
    return duel.active
end

----------------------------------------------------------------------
-- Hostility
----------------------------------------------------------------------
-- Builds a lookup set and skips any constant that is nil, so a renamed
-- game constant can never break loading with "table index is nil".
local function MakeSet(...)
    local set = {}
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if value ~= nil then
            set[value] = true
        end
    end
    return set
end

-- You, your pets, your companion and your group. Everything else is
-- hostile: enemy players (other alliance, or a duel opponent outside your
-- group) arrive as COMBAT_UNIT_TYPE_OTHER, ground effects and siege often
-- as COMBAT_UNIT_TYPE_NONE.
local FRIENDLY_SOURCE = MakeSet(
    COMBAT_UNIT_TYPE_PLAYER,
    COMBAT_UNIT_TYPE_PLAYER_PET,
    COMBAT_UNIT_TYPE_PLAYER_COMPANION,
    COMBAT_UNIT_TYPE_GROUP)

-- sourceName is nil for effects (the game does not say who applied them).
local function IsHostile(sourceType, sourceName)
    if not FRIENDLY_SOURCE[sourceType] then
        return true
    end
    -- A duel opponent who is also in your group arrives as a group member.
    if duel.active and sourceType == COMBAT_UNIT_TYPE_GROUP then
        if sourceName and sourceName ~= "" then
            return Tech.FormatName(sourceName) == duel.partner
        end
        return duel.partnerGrouped
    end
    return false
end
Tech.IsHostile = IsHostile

----------------------------------------------------------------------
-- Danger alerts
----------------------------------------------------------------------
function Tech.GetAlertText(key)
    local cfg = Tech.sv.alerts.categories[key]
    if cfg and cfg.text and cfg.text ~= "" then
        return cfg.text
    end
    return Tech.Data.DANGER[key].text
end

-- ignoreThrottle / silent are used by the preview.
function Tech.TriggerAlert(key, ignoreThrottle, silent)
    local sv = Tech.sv
    local entry = Tech.Data.DANGER[key]
    local cfg = sv.alerts.categories[key]
    if not entry or not cfg or not cfg.enabled then
        return
    end

    local now = Now()
    if not ignoreThrottle then
        local last = lastAlertAt[key]
        if last and (now - last) < sv.alerts.throttle then
            return
        end
    end

    -- A lower priority alert does not hide a higher one that is still on screen.
    if not Tech.UI.CanShowAlert(entry.priority) then
        return
    end

    if not ignoreThrottle then
        lastAlertAt[key] = now
    end
    Tech.UI.ShowAlert(Tech.GetAlertText(key), entry.r, entry.g, entry.b, entry.priority)

    local soundKey = sv.alerts.sound
    if not silent and soundKey and soundKey ~= "NONE" and SOUNDS[soundKey] then
        PlaySound(SOUNDS[soundKey])
    end
end

-- These results exist in game (other current add-ons use them) but are not
-- in the public API enum list, so fall back to their known values.
local RESULT_BEGIN                  = ACTION_RESULT_BEGIN or 2200
local RESULT_EFFECT_GAINED          = ACTION_RESULT_EFFECT_GAINED or 2240
local RESULT_EFFECT_GAINED_DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245
local RESULT_EFFECT_FADED           = ACTION_RESULT_EFFECT_FADED or 2250

local START_RESULTS = MakeSet(
    RESULT_BEGIN,
    RESULT_EFFECT_GAINED,
    RESULT_EFFECT_GAINED_DURATION)

-- A tracked hostile ID that touches you in ANY way is a reason to move:
-- damage, a shield or block soaking it, a dodge roll through it, CC
-- immunity, snare, root, stun, silence or the ground effect starting.
-- Only these results do not count (the effect ending, deaths, heals).
local DANGER_SKIP_RESULTS = MakeSet(
    RESULT_EFFECT_FADED,
    ACTION_RESULT_DIED,
    ACTION_RESULT_DIED_XP,
    ACTION_RESULT_KILLING_BLOW,
    ACTION_RESULT_HEAL,
    ACTION_RESULT_CRITICAL_HEAL,
    ACTION_RESULT_HOT_TICK,
    ACTION_RESULT_HOT_TICK_CRITICAL)

local function DebugOnce(abilityId, msg)
    if debugSeen[abilityId] then
        return
    end
    if debugSeenCount > 300 then
        ZO_ClearTable(debugSeen)
        debugSeenCount = 0
    end
    debugSeen[abilityId] = true
    debugSeenCount = debugSeenCount + 1
    Print(msg)
end

-- Per-ID listener (target = you): a tracked hostile ability touched you.
local function OnDangerCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                   sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                   log, sourceUnitId, targetUnitId, abilityId)
    if DANGER_SKIP_RESULTS[result] or not IsHostile(sourceType, sourceName) then
        return
    end
    local key = L.dangerById[abilityId]
    if key then
        Tech.TriggerAlert(key)
    end
end

-- Per-ID listener (unit tag "player"): a tracked hostile debuff landed on
-- you (Major Defile, Shackle snare, Negate silence, Permafrost chill...).
local function OnDangerEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                     stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                     statusEffectType, unitName, unitId, abilityId, sourceType)
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then
        return
    end
    if not IsHostile(sourceType, nil) then
        return
    end
    local key = L.dangerById[abilityId]
    if key then
        Tech.TriggerAlert(key)
    end
end

-- Debug only: broad listener, matches unknown IDs by English name.
local function OnDebugDangerCombat(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                   sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                   log, sourceUnitId, targetUnitId, abilityId)
    if L.dangerById[abilityId] or L.ignoreById[abilityId] then
        return -- the per-ID listener already handles it
    end
    if DANGER_SKIP_RESULTS[result] or not IsHostile(sourceType, sourceName) then
        return
    end
    local key = L.dangerByName[abilityName]
    if key then
        DebugOnce(abilityId, string.format("Matched '%s' by NAME. Add ID %d to %s in AbilityData.lua",
            tostring(abilityName), abilityId, key))
        Tech.TriggerAlert(key)
    end
end

local function OnDebugDangerEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                   stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                   statusEffectType, unitName, unitId, abilityId, sourceType)
    if L.dangerById[abilityId] or L.ignoreById[abilityId] then
        return
    end
    if changeType ~= EFFECT_RESULT_GAINED or not IsHostile(sourceType, nil) then
        return
    end
    local key = L.dangerByName[effectName]
    if key then
        DebugOnce(abilityId, string.format("Debuff '%s' matched by NAME. Add ID %d to %s in AbilityData.lua",
            tostring(effectName), abilityId, key))
        Tech.TriggerAlert(key)
    end
end

----------------------------------------------------------------------
-- Burst timer model
-- entry = { skillKey, caster, isSelf, isTest, startAt, endAt, duration,
--           phase, serial, fadeAt, tag... }
--
-- One bar per caster + skill. A bar always runs for the skill's full,
-- hardcoded duration (AbilityData.lua). Once it runs:
--   * more events for the same cast (within MERGE_WINDOW) are merged
--   * anything else is ignored, UNLESS the event proves a brand-new cast
--     (newCast); only then does the bar restart at full duration
--   * when it reaches 0.0 it moves to its follow-up phase or is removed;
--     the next cast after that starts a fresh bar
----------------------------------------------------------------------
local function AcquireEntry()
    local entry = table.remove(burstPool)
    return entry or {}
end

local function ReleaseEntryAt(index)
    local entry = table.remove(bursts, index)
    if entry then
        ZO_ClearTable(entry)
        burstPool[#burstPool + 1] = entry
    end
end

local function IndexOf(entry)
    for i = 1, #bursts do
        if bursts[i] == entry then
            return i
        end
    end
end

local function NextSerial()
    entrySerial = entrySerial + 1
    return entrySerial
end

-- Full length of a skill from cast to its last hit (used to recognise a
-- cast buff that was just applied at full length).
local function FullLength(skill)
    return skill.duration + (skill.followUp and skill.followUp.delay or 0)
end

-- Sets an entry to a fresh full-duration first phase.
local function ArmEntry(entry, now, endAt)
    local skill = BURST[entry.skillKey]
    entry.phase    = 1
    entry.startAt  = now
    entry.endAt    = endAt or (now + skill.duration)
    entry.duration = math.max(entry.endAt - now, skill.duration)
    entry.fadeAt   = nil
    entry.serial   = NextSerial()
end

-- Moves an entry into its follow-up phase (Deep Fissure 2nd hit) or removes it.
local function FinishEntry(entry, now)
    local skill = BURST[entry.skillKey]
    if entry.phase == 1 and skill and skill.followUp then
        entry.phase    = 2
        entry.startAt  = now
        entry.duration = skill.followUp.delay
        entry.endAt    = now + skill.followUp.delay
        entry.fadeAt   = nil
        entry.serial   = NextSerial()
        return
    end
    local index = IndexOf(entry)
    if index then
        ReleaseEntryAt(index)
    end
end

-- The running first-phase bar of one caster's skill (test bars excluded).
function Tech.FindBurst(skillKey, caster)
    local now = Now()
    for i = 1, #bursts do
        local b = bursts[i]
        if b.skillKey == skillKey and b.caster == caster and b.phase == 1 and not b.isTest and b.endAt > now then
            return b
        end
    end
end

local function FindOwnBar(skillKey, caster, isTest, now)
    for i = 1, #bursts do
        local b = bursts[i]
        if b.skillKey == skillKey and b.caster == caster and b.phase == 1
            and (b.isTest == true) == isTest and b.endAt > now then
            return b
        end
    end
end

-- Starts a full-duration bar for skillKey cast by caster.
--   newCast : true only when the event proves a brand-new cast (a cast
--             begin, or the cast buff applied fresh at full length). Only
--             then may a bar that is already running restart.
--   endAtOverride : absolute frame time (group sync, preview)
--   origin  : nil = game event, "shared" = group sync, "test" = preview
function Tech.StartBurst(skillKey, caster, isSelf, newCast, endAtOverride, origin)
    local skill = BURST[skillKey]
    if not skill or not caster then
        return
    end
    local now = Now()
    local isTest = (origin == "test")
    if endAtOverride and endAtOverride <= now + 0.05 then
        endAtOverride = nil
    end

    local running = FindOwnBar(skillKey, caster, isTest, now)
    if running then
        running.fadeAt = nil -- the aura is (still) there
        if (now - running.startAt) <= MERGE_WINDOW then
            return -- the same cast reported by several events
        end
        if not newCast then
            return -- a periodic tick or repeat: never reset a running bar
        end
        ArmEntry(running, now, endAtOverride)
    else
        local entry = AcquireEntry()
        entry.skillKey = skillKey
        entry.caster   = caster
        entry.isSelf   = isSelf and true or false
        entry.isTest   = isTest
        ArmEntry(entry, now, endAtOverride)
        bursts[#bursts + 1] = entry
    end

    -- Your own real cast: tell group members who run Tech (GroupSync.lua).
    if isSelf and origin == nil then
        Tech.Sync.QueueOwnCast(skillKey)
    end
    Tech.UI.RequestUpdate()
end

-- The cast aura of a skill that ends early (caster died, purged) faded.
-- The bar is removed after a short grace period, unless the aura comes
-- straight back (a recast swaps it).
local function MarkBurstFaded(skillKey, caster)
    local b = Tech.FindBurst(skillKey, caster)
    if not b then
        return
    end
    local now = Now()
    if (now - b.startAt) < 0.3 or (b.endAt - now) < 0.6 then
        return -- just started, or ending on time anyway
    end
    b.fadeAt = now + FADE_GRACE
end

function Tech.RemoveBursts(skillKey, caster)
    for i = #bursts, 1, -1 do
        local b = bursts[i]
        if b.skillKey == skillKey and b.caster == caster and not b.isTest then
            ReleaseEntryAt(i)
        end
    end
end

-- Removes every bar of one skill (used when the skill is turned off).
function Tech.RemoveSkillBursts(skillKey)
    for i = #bursts, 1, -1 do
        if bursts[i].skillKey == skillKey then
            ReleaseEntryAt(i)
        end
    end
end

function Tech.RemoveTestBursts()
    for i = #bursts, 1, -1 do
        if bursts[i].isTest then
            ReleaseEntryAt(i)
        end
    end
end

-- Called by the UI update loop. Returns true while any bar is active.
function Tech.TickBursts(now)
    for i = #bursts, 1, -1 do
        local b = bursts[i]
        if b then
            if b.fadeAt and now >= b.fadeAt then
                local isSelf, skillKey = b.isSelf, b.skillKey
                ReleaseEntryAt(i)
                if isSelf then
                    Tech.Sync.SendOwnStop(skillKey)
                end
            elseif now >= b.endAt then
                FinishEntry(b, now)
            end
        end
    end
    return #bursts > 0
end

function Tech.ClearBursts()
    for i = #bursts, 1, -1 do
        ReleaseEntryAt(i)
    end
end

----------------------------------------------------------------------
-- Group sync entry points (called by GroupSync.lua)
----------------------------------------------------------------------
local function SkillEnabled(skillKey)
    local cfg = Tech.sv.bars.skills[skillKey]
    return cfg and cfg.enabled
end

local function GroupBarsWanted(skillKey)
    local sv = Tech.sv
    return Tech.state.burstActive and sv.bars.showGroup and SkillEnabled(skillKey)
end

-- A group member running Tech shared a cast that ends `remaining` seconds from now.
function Tech.ApplySharedBurst(skillKey, caster, remaining)
    if not GroupBarsWanted(skillKey) or remaining <= 0.05 then
        return
    end
    local skill = BURST[skillKey]
    local now = Now()
    local endAt = now + remaining
    local castAt = endAt - skill.duration
    local b = Tech.FindBurst(skillKey, caster)
    if b then
        local drift = castAt - b.startAt
        if drift > MERGE_WINDOW + 0.5 then
            -- A newer cast than the running bar: restart it.
            ArmEntry(b, now, endAt)
        elseif drift >= -(MERGE_WINDOW + 0.5) then
            -- The same cast: adopt the caster's exact timing.
            b.startAt = castAt
            b.endAt = endAt
            b.duration = skill.duration
        end
        Tech.UI.RequestUpdate()
        return
    end
    Tech.StartBurst(skillKey, caster, false, true, endAt, "shared")
end

-- A group member's aura ended early (they died, or an older Tech version
-- turned a toggle off).
function Tech.StopSharedBurst(skillKey, caster)
    Tech.RemoveBursts(skillKey, caster)
end

----------------------------------------------------------------------
-- Burst event handlers (cast IDs only)
----------------------------------------------------------------------
local function CasterAllowed(isSelf)
    local bars = Tech.sv.bars
    if isSelf then
        return bars.showSelf
    end
    return bars.showGroup
end

-- Per-ID listener, registered twice per cast ID: source = you, source = group.
local function OnBurstCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                  sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                  log, sourceUnitId, targetUnitId, abilityId)
    if not START_RESULTS[result] then
        return -- damage from a cast ID never touches the timer
    end
    local skillKey = L.burstCastById[abilityId]
    if not skillKey or not SkillEnabled(skillKey) then
        return
    end
    local isSelf = (sourceType == COMBAT_UNIT_TYPE_PLAYER)
    if not CasterAllowed(isSelf) then
        return
    end
    local caster = isSelf and Tech.playerName or Tech.FormatName(sourceName)
    -- Only a cast BEGIN proves a brand-new cast here. A "gained" result can
    -- also come from the aura being re-applied, so it may start a bar but
    -- never restart a running one (the effect listener below checks the
    -- buff's real begin time for recasts instead).
    Tech.StartBurst(skillKey, caster, isSelf, result == RESULT_BEGIN)
end

-- Per-ID listener, registered twice per cast ID: unit tag "player", prefix
-- "group". The cast buff / aura sits on the caster.
local function OnBurstEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                    stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                    statusEffectType, unitName, unitId, abilityId, sourceType)
    local skillKey = L.burstCastById[abilityId]
    if not skillKey or not SkillEnabled(skillKey) then
        return
    end
    local isSelf = (unitTag == "player")
    if not isSelf and AreUnitsEqual(unitTag, "player") then
        return -- your own groupN tag; the "player" registration handles it
    end
    if sourceType == COMBAT_UNIT_TYPE_OTHER then
        return -- applied by someone outside the group
    end
    if not CasterAllowed(isSelf) then
        return
    end
    local skill = BURST[skillKey]
    local caster = isSelf and Tech.playerName or Tech.FormatName(GetUnitName(unitTag))

    if changeType == EFFECT_RESULT_FADED then
        if skill.endsOnFade then
            MarkBurstFaded(skillKey, caster)
        end
        return
    end
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then
        return
    end
    -- New cast = applied just now, at (close to) full length. A stack or
    -- tooltip update keeps the old begin time and never restarts a bar.
    local newCast = beginTime and endTime and (Now() - beginTime) <= 1.0
        and (endTime - beginTime) >= FullLength(skill) * 0.8
    Tech.StartBurst(skillKey, caster, isSelf, newCast and true or false)
end

-- Debug only: broad listeners that point at unknown cast IDs by English
-- name. They print, but never start or change a bar.
local function OnDebugBurstCombat(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                  sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                  log, sourceUnitId, targetUnitId, abilityId)
    if not START_RESULTS[result] or L.burstCastById[abilityId] or L.ignoreById[abilityId] then
        return
    end
    local skillKey = L.burstByName[abilityName]
    if skillKey then
        DebugOnce(abilityId, string.format("%s start (result %d, %d ms) matched by NAME: ID %d. If it is the CAST, add it to %s castIds; if it repeats every few seconds, add it to tickIds.",
            tostring(abilityName), result, hitValue or 0, abilityId, skillKey))
    end
end

local function OnDebugBurstEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                  stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                  statusEffectType, unitName, unitId, abilityId, sourceType)
    if changeType ~= EFFECT_RESULT_GAINED or L.burstCastById[abilityId] or L.ignoreById[abilityId] then
        return
    end
    local skillKey = L.burstByName[effectName]
    if skillKey then
        DebugOnce(abilityId, string.format("Buff '%s' (%.1f s) on %s matched by NAME: ID %d. If it is the CAST, add it to %s castIds; if it repeats, add it to tickIds.",
            tostring(effectName), (endTime or 0) - (beginTime or 0), tostring(unitTag), abilityId, skillKey))
    end
end

----------------------------------------------------------------------
-- /techdebug: prints every hostile ability that touches you for 10 s
----------------------------------------------------------------------
local HOSTILE_LOG_SECONDS = 10
local HOSTILE_LOG_MAX_LINES = 40
local hostileLog = { active = false, token = 0, seen = {}, lines = 0 }

local function DescribeTracking(abilityId)
    local key = L.dangerById[abilityId]
    if key then
        return "|c22C55E[tracked: " .. key .. "]|r"
    end
    if L.ignoreById[abilityId] then
        return "|c9CA3AF[known, ignored]|r"
    end
    return "|cFACC15[NOT TRACKED]|r"
end

local function LogHostile(kind, abilityId, name, detail)
    if hostileLog.seen[abilityId] or hostileLog.lines >= HOSTILE_LOG_MAX_LINES then
        return
    end
    hostileLog.seen[abilityId] = true
    hostileLog.lines = hostileLog.lines + 1
    if not name or name == "" then
        name = GetAbilityName(abilityId)
    end
    Print(string.format("%s ID %d  %s  (%s) %s", kind, abilityId, tostring(name), detail, DescribeTracking(abilityId)))
end

local function OnHostileLogCombat(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                  sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                  log, sourceUnitId, targetUnitId, abilityId)
    if not abilityId or abilityId == 0 or not IsHostile(sourceType, sourceName) then
        return
    end
    local from = (sourceName and sourceName ~= "") and Tech.FormatName(sourceName) or "ground / siege"
    LogHostile("HIT", abilityId, abilityName, string.format("result %d from %s", result, from))
end

local function OnHostileLogEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                  stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                  statusEffectType, unitName, unitId, abilityId, sourceType)
    if changeType ~= EFFECT_RESULT_GAINED or not abilityId or abilityId == 0 or not IsHostile(sourceType, nil) then
        return
    end
    LogHostile("DEBUFF", abilityId, effectName, string.format("%.1f s on you", (endTime or 0) - (beginTime or 0)))
end

function Tech.StopHostileLog(silent)
    if not hostileLog.active then
        return
    end
    EM:UnregisterForEvent(NS .. "HostileLogC", EVENT_COMBAT_EVENT)
    EM:UnregisterForEvent(NS .. "HostileLogE", EVENT_EFFECT_CHANGED)
    hostileLog.active = false
    hostileLog.token = hostileLog.token + 1 -- cancels the pending auto-stop
    if not silent then
        if hostileLog.lines == 0 then
            Print("Hostile log done: nothing hostile touched you.")
        else
            Print(string.format("Hostile log done: %d abilities. Add NOT TRACKED IDs to AbilityData.lua.", hostileLog.lines))
        end
    end
end

-- Works everywhere (any zone, duels, with or without the PvP-only option).
function Tech.StartHostileLog()
    hostileLog.token = hostileLog.token + 1
    local token = hostileLog.token
    ZO_ClearTable(hostileLog.seen)
    hostileLog.lines = 0
    if not hostileLog.active then
        EM:RegisterForEvent(NS .. "HostileLogC", EVENT_COMBAT_EVENT, OnHostileLogCombat)
        EM:AddFilterForEvent(NS .. "HostileLogC", EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
        EM:RegisterForEvent(NS .. "HostileLogE", EVENT_EFFECT_CHANGED, OnHostileLogEffect)
        EM:AddFilterForEvent(NS .. "HostileLogE", EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_UNIT_TAG, "player")
        hostileLog.active = true
    end
    Print(string.format("Logging hostile abilities that touch you for %d seconds...", HOSTILE_LOG_SECONDS))
    zo_callLater(function()
        if hostileLog.token == token then
            Tech.StopHostileLog()
        end
    end, HOSTILE_LOG_SECONDS * 1000)
end

function Tech.ToggleHostileLog()
    if hostileLog.active then
        Tech.StopHostileLog()
    else
        Tech.StartHostileLog()
    end
end

function Tech.IsHostileLogActive()
    return hostileLog.active
end

----------------------------------------------------------------------
-- Listener registration and PvP zone / duel gating
----------------------------------------------------------------------
-- Each list holds name, event, name, event... so the same listeners can be removed.
local dangerRegs, burstRegs, debugRegs = {}, {}, {}

local function Listen(list, name, event, callback, ...)
    if EM:RegisterForEvent(name, event, callback) then
        if select("#", ...) > 0 then
            EM:AddFilterForEvent(name, event, ...)
        end
        list[#list + 1] = name
        list[#list + 1] = event
    end
end

local function UnlistenAll(list)
    for i = 1, #list, 2 do
        EM:UnregisterForEvent(list[i], list[i + 1])
    end
    ZO_ClearNumericallyIndexedTable(list)
end

local function RegisterDanger()
    for abilityId in pairs(L.dangerById) do
        Listen(dangerRegs, NS .. "DC" .. abilityId, EVENT_COMBAT_EVENT, OnDangerCombatEvent,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
        Listen(dangerRegs, NS .. "DE" .. abilityId, EVENT_EFFECT_CHANGED, OnDangerEffectChanged,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_UNIT_TAG, "player")
    end
end

local function RegisterBurst()
    for abilityId in pairs(L.burstCastById) do
        Listen(burstRegs, NS .. "BCS" .. abilityId, EVENT_COMBAT_EVENT, OnBurstCombatEvent,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
        Listen(burstRegs, NS .. "BCG" .. abilityId, EVENT_COMBAT_EVENT, OnBurstCombatEvent,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_GROUP,
            REGISTER_FILTER_IS_ERROR, false)
        Listen(burstRegs, NS .. "BES" .. abilityId, EVENT_EFFECT_CHANGED, OnBurstEffectChanged,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_UNIT_TAG, "player")
        Listen(burstRegs, NS .. "BEG" .. abilityId, EVENT_EFFECT_CHANGED, OnBurstEffectChanged,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    end
end

local function RegisterDebug(withDanger, withBurst)
    if withDanger then
        Listen(debugRegs, NS .. "DbgDC", EVENT_COMBAT_EVENT, OnDebugDangerCombat,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
        Listen(debugRegs, NS .. "DbgDE", EVENT_EFFECT_CHANGED, OnDebugDangerEffect,
            REGISTER_FILTER_UNIT_TAG, "player")
    end
    if withBurst then
        Listen(debugRegs, NS .. "DbgBCS", EVENT_COMBAT_EVENT, OnDebugBurstCombat,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
        Listen(debugRegs, NS .. "DbgBCG", EVENT_COMBAT_EVENT, OnDebugBurstCombat,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_GROUP,
            REGISTER_FILTER_IS_ERROR, false)
        Listen(debugRegs, NS .. "DbgBES", EVENT_EFFECT_CHANGED, OnDebugBurstEffect,
            REGISTER_FILTER_UNIT_TAG, "player")
        Listen(debugRegs, NS .. "DbgBEG", EVENT_EFFECT_CHANGED, OnDebugBurstEffect,
            REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    end
end

function Tech.IsInPvPZone()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

-- Registers only the listeners that are needed right now.
function Tech.RefreshActivation()
    local sv = Tech.sv
    local state = Tech.state
    local zoneOk = sv.enabled and ((not sv.pvpOnly) or Tech.IsInPvPZone() or duel.active)
    local wantDanger = zoneOk and sv.alerts.enabled
    local wantBurst = zoneOk and sv.bars.enabled

    if wantDanger ~= state.dangerActive then
        if wantDanger then RegisterDanger() else UnlistenAll(dangerRegs) end
        state.dangerActive = wantDanger
    end
    if wantBurst ~= state.burstActive then
        if wantBurst then
            RegisterBurst()
        else
            UnlistenAll(burstRegs)
            Tech.ClearBursts()
        end
        state.burstActive = wantBurst
    end

    local debugMode = 0
    if sv.debug then
        debugMode = (wantDanger and 1 or 0) + (wantBurst and 2 or 0)
    end
    if debugMode ~= state.debugMode then
        UnlistenAll(debugRegs)
        if debugMode > 0 then
            RegisterDebug(wantDanger, wantBurst)
        end
        state.debugMode = debugMode
    end
    Tech.UI.RequestUpdate()
end

function Tech.IsListening()
    return Tech.state.dangerActive or Tech.state.burstActive
end

function Tech.GetListenerCount()
    return (#dangerRegs + #burstRegs + #debugRegs) / 2
end

----------------------------------------------------------------------
-- Positions, unlock and preview
----------------------------------------------------------------------
function Tech.SetUnlocked(unlocked)
    Tech.state.unlocked = unlocked and true or false
    Tech.UI.SetUnlocked(Tech.state.unlocked)
end

function Tech.ResetPositions()
    local def = Tech.defaults
    local sv = Tech.sv
    sv.alerts.offsetX, sv.alerts.offsetY = def.alerts.offsetX, def.alerts.offsetY
    sv.bars.offsetX, sv.bars.offsetY = def.bars.offsetX, def.bars.offsetY
    sv.alerts.scale, sv.bars.scale = def.alerts.scale, def.bars.scale
    Tech.UI.ApplyLayout()
end

-- Shows the next enabled alert type. Used by the preview and /tech test.
function Tech.TestAlert(silent)
    if not Tech.sv.alerts.enabled then
        return
    end
    local order = Tech.Data.DANGER_ORDER
    for _ = 1, #order do
        Tech.testAlertIndex = ((Tech.testAlertIndex or 0) % #order) + 1
        local key = order[Tech.testAlertIndex]
        local cfg = Tech.sv.alerts.categories[key]
        if cfg and cfg.enabled then
            Tech.UI.ForceHideAlert()
            Tech.TriggerAlert(key, true, silent)
            return
        end
    end
end

local PREVIEW_NAMES = { "You", "Groupmate One", "Groupmate Two", "Groupmate Three" }

local function HasTestBurst(skillKey)
    for i = 1, #bursts do
        local b = bursts[i]
        if b.isTest and b.skillKey == skillKey then
            return true
        end
    end
    return false
end

-- One looping compact sample bar per tracked skill, each restarting when
-- it ends, exactly as real bars look.
function Tech.TickPreview()
    if not Tech.state.preview then
        return
    end
    local order = Tech.Data.BURST_ORDER
    local now = Now()
    for i = 1, #order do
        local skillKey = order[i]
        if not HasTestBurst(skillKey) then
            local caster = PREVIEW_NAMES[i] or "You"
            -- Staggered so the sample bars do not all restart together.
            Tech.StartBurst(skillKey, caster, i == 1, true, now + BURST[skillKey].duration + i * 0.7, "test")
        end
    end
    if not Tech.UI.IsAlertActive() then
        Tech.TestAlert(true)
    end
end

local function OnPreviewCombatState(eventCode, inCombat)
    if inCombat then
        Tech.SetPreview(false)
        Print("Preview turned off: you entered combat.")
    end
end

-- "Test Bars & Alerts": looping sample alert + bars, visible over menus.
-- Turns itself off when you enter combat or change zone.
function Tech.SetPreview(on)
    on = on and true or false
    local state = Tech.state
    if state.preview == on then
        return
    end
    state.preview = on
    if on then
        EM:RegisterForEvent(NS .. "PreviewCombat", EVENT_PLAYER_COMBAT_STATE, OnPreviewCombatState)
        PREVIEW_NAMES[1] = Tech.playerName or "You"
    else
        EM:UnregisterForEvent(NS .. "PreviewCombat", EVENT_PLAYER_COMBAT_STATE)
        Tech.RemoveTestBursts()
        Tech.UI.ForceHideAlert()
    end
    Tech.UI.RefreshVisibility()
    Tech.UI.RequestUpdate()
end

----------------------------------------------------------------------
-- Zone change cleanup (EVENT_PLAYER_ACTIVATED)
----------------------------------------------------------------------
function Tech.ResetSession()
    Tech.SetPreview(false)
    Tech.ClearBursts()
    ZO_ClearTable(lastAlertAt)
    ZO_ClearTable(debugSeen)
    debugSeenCount = 0
    ZO_ClearTable(nameCache)                 -- enemy names from the last zone
    nameCacheSize = 0
    for i = #burstPool, POOL_KEEP + 1, -1 do -- drop spare tables beyond a few
        burstPool[i] = nil
    end
    Tech.UI.ForceHideAlert()
    Tech.Sync.Reset()
end

----------------------------------------------------------------------
-- Slash commands (optional on console; the settings menu covers everything)
----------------------------------------------------------------------
local function ParseXY(args)
    local x, y = args:match("^%s*(%-?%d+)%s+(%-?%d+)%s*$")
    return tonumber(x), tonumber(y)
end

local function SlashHandler(text)
    local cmd, rest = (text or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = string.lower(cmd or "")
    local sv = Tech.sv

    if cmd == "unlock" then
        Tech.SetUnlocked(true)
        Print("Frames unlocked. Move them with the X / Y sliders (or drag with a mouse). /tech lock when done.")
    elseif cmd == "lock" then
        Tech.SetUnlocked(false)
        Print("Frames locked.")
    elseif cmd == "test" or cmd == "preview" then
        Tech.SetPreview(not Tech.state.preview)
        Print(Tech.state.preview and "Preview on. /tech test again to stop." or "Preview off.")
    elseif cmd == "reset" then
        Tech.ResetPositions()
        Print("Positions and scale reset.")
    elseif cmd == "alert" or cmd == "bars" then
        local x, y = ParseXY(rest)
        if not x then
            Print("Usage: /tech " .. cmd .. " <x> <y>   (offset from screen centre)")
            return
        end
        local target = (cmd == "alert") and sv.alerts or sv.bars
        target.offsetX, target.offsetY = x, y
        Tech.UI.ApplyLayout()
    elseif cmd == "scale" then
        local which, value = rest:match("^(%a+)%s+([%d%.]+)$")
        value = tonumber(value)
        if (which == "alert" or which == "bars") and value then
            local target = (which == "alert") and sv.alerts or sv.bars
            target.scale = zo_clamp(value, 0.5, 2)
            Tech.UI.ApplyLayout()
        else
            Print("Usage: /tech scale alert|bars <0.5 - 2.0>")
        end
    elseif cmd == "debug" then
        sv.debug = not sv.debug
        Tech.RefreshActivation()
        Print("ID finder " .. (sv.debug and "ON: abilities matched by name only will print in chat." or "OFF"))
    elseif cmd == "log" then
        Tech.ToggleHostileLog()
    elseif cmd == "on" or cmd == "off" then
        sv.enabled = (cmd == "on")
        Tech.RefreshActivation()
        Print(sv.enabled and "Enabled." or "Disabled.")
    elseif cmd == "status" or cmd == "mem" then
        Print(string.format("Listening: %s | PvP zone: %s | Duel: %s | Listeners: %d | Active bars: %d",
            tostring(Tech.IsListening()), tostring(Tech.IsInPvPZone()), tostring(duel.active),
            Tech.GetListenerCount(), #bursts))
        Print(Tech.Sync.GetStatusText() .. " | " .. Tech.GetMemoryText())
    else
        Print("Commands: /tech unlock | lock | test | reset | alert <x> <y> | bars <x> <y> | scale alert|bars <n> | debug | log | on | off | status")
        Print("/techdebug logs every hostile ability that touches you for 10 seconds.")
    end
end

-- Console shares one add-on memory pool. Show it so players can check headroom.
function Tech.GetMemoryText()
    local used = GetTotalUserAddOnMemoryPoolUsageMB and GetTotalUserAddOnMemoryPoolUsageMB() or 0
    local cap = GetTotalUserAddOnMemoryPoolCapacityMB and GetTotalUserAddOnMemoryPoolCapacityMB() or 0
    if cap and cap > 0 then
        return string.format("All add-ons: %.1f / %.0f MB", used, cap)
    end
    return "Add-on memory pool: not reported on this platform"
end

----------------------------------------------------------------------
-- Initialisation
----------------------------------------------------------------------
local function BuildDefaults()
    local data = Tech.Data
    for key in pairs(data.DANGER) do
        -- text stays nil until the player types their own (defaults then
        -- follow AbilityData.lua, even when it changes in an update)
        Tech.defaults.alerts.categories[key] = { enabled = true }
    end
    for key in pairs(data.BURST) do
        Tech.defaults.bars.skills[key] = { enabled = true }
    end
end

-- One-time upgrades of saved settings from older versions.
local OLD_DEFAULT_TEXTS = {
    STANDARD = { ["MOVE: DK STANDARD"] = true },
}

local function MigrateSavedVars(sv)
    -- 1.0.0 stored every default alert text: drop them so new defaults apply.
    for key, cfg in pairs(sv.alerts.categories) do
        local entry = Tech.Data.DANGER[key]
        local old = OLD_DEFAULT_TEXTS[key]
        if entry and cfg.text and (cfg.text == entry.text or (old and old[cfg.text])) then
            cfg.text = nil
        end
    end
    -- Compact bars: apply the new sizes once, keep positions and scale.
    if (sv.barLayout or 1) < BAR_LAYOUT_VERSION then
        local b, def = sv.bars, Tech.defaults.bars
        b.width, b.height, b.spacing, b.fontSize = def.width, def.height, def.spacing, def.fontSize
        b.labelMode = def.labelMode
        sv.barLayout = BAR_LAYOUT_VERSION
    end
end

local function OnPlayerActivated()
    Tech.ResetSession()
    Tech.RebuildRoster()
    local active, partnerName = ReadDuelFromGame()
    duel.active = active and true or false
    duel.partner = (active and partnerName and partnerName ~= "") and Tech.FormatName(partnerName) or nil
    duel.partnerGrouped = duel.partner ~= nil and displayNameByChar[duel.partner] ~= nil
    Tech.RefreshActivation()
    Tech.UI.ApplyLayout()
    Tech.Sync.OnPlayerActivated()
end

-- Drops bars of players who left the group.
local function PruneDepartedCasters()
    local roster = Tech.GetRosterNames()
    for i = #bursts, 1, -1 do
        local b = bursts[i]
        if not b.isSelf and not b.isTest and not roster[b.caster] then
            ReleaseEntryAt(i)
        end
    end
end

local function OnGroupChanged()
    Tech.RebuildRoster()
    PruneDepartedCasters()
end

local function OnAddOnLoaded(eventCode, addOnName)
    if addOnName ~= Tech.name then
        return
    end
    EM:UnregisterForEvent(NS, EVENT_ADD_ON_LOADED)

    BURST = Tech.Data.BURST
    BuildDefaults()
    L = Tech.Data.BuildLookups()
    Tech.lookups = L

    -- Account-wide so every character shares one layout.
    Tech.sv = ZO_SavedVars:NewAccountWide(Tech.svName, Tech.svVersion, nil, Tech.defaults)
    MigrateSavedVars(Tech.sv)

    Tech.RebuildRoster()
    Tech.UI.Initialize()
    Tech.Sync.Initialize()
    Tech.Settings.Initialize()

    EM:RegisterForEvent(NS, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(NS .. "GroupJoin", EVENT_GROUP_MEMBER_JOINED, OnGroupChanged)
    EM:RegisterForEvent(NS .. "GroupLeft", EVENT_GROUP_MEMBER_LEFT, OnGroupChanged)
    EM:RegisterForEvent(NS .. "GroupUpdate", EVENT_GROUP_UPDATE, OnGroupChanged)
    -- Duels: listen from the countdown on, even outside PvP zones.
    EM:RegisterForEvent(NS .. "DuelCountdown", EVENT_DUEL_COUNTDOWN, OnDuelStarting)
    EM:RegisterForEvent(NS .. "DuelStarted", EVENT_DUEL_STARTED, OnDuelStarting)
    EM:RegisterForEvent(NS .. "DuelFinished", EVENT_DUEL_FINISHED, OnDuelFinished)

    SLASH_COMMANDS["/tech"] = SlashHandler
    SLASH_COMMANDS["/techdebug"] = Tech.ToggleHostileLog
end

EM:RegisterForEvent(NS, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
