--[[
    Tech - Core.lua
    ------------------------------------------------------------------
    Namespace, SavedVariables, combat / effect event handling, the burst
    timer model, PvP zone gating, zone-change cleanup and slash commands.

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
      * These listeners only exist while you are in a PvP zone (unless
        "Only active in PvP zones" is off).
      * Debug mode adds six broad listeners that find new IDs by English
        name. It is off by default and resets nothing else.

    Console notes
      * No keyboard-only APIs. Everything the slash commands do is also in
        the gamepad settings menu (Settings.lua).
      * Zone changes (EVENT_PLAYER_ACTIVATED) clear every runtime table:
        bars, throttles, toggle states, name caches and spare pool entries.
]]

Tech = Tech or {}
local Tech = Tech

Tech.name        = "Tech"            -- must match the folder and manifest name exactly
Tech.displayName = "Tech"
Tech.version     = "1.0.0"
Tech.svName      = "TechSavedVars"   -- must match "## SavedVariables:" in Tech.addon
Tech.svVersion   = 1

local EM = EVENT_MANAGER
local NS = Tech.name

----------------------------------------------------------------------
-- Defaults (category / skill tables are filled from AbilityData.lua)
----------------------------------------------------------------------
Tech.defaults = {
    enabled = true,
    pvpOnly = true,   -- only listen in Cyrodiil, Imperial City and battlegrounds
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
        useDisplayNames = false,
        scale           = 1.0,
        width           = 320,
        height          = 26,
        spacing         = 4,
        maxBars         = 8,
        fontSize        = 18,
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
local lastAlertAt = {}   -- [dangerKey] = frame time of last alert
local lastHitAt = {}     -- [caster .. skillKey] = frame time of last hit
local toggles = {}       -- [caster .. skillKey] = caster while a toggle aura is on
local debugSeen = {}     -- [abilityId] = true, so debug prints each id once
local debugSeenCount = 0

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
end

-- [character name] = account name for everyone in the group (you included).
function Tech.GetRosterNames()
    return displayNameByChar
end

-- The name shown on a bar.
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

-- These results exist in game (other current add-ons use them) but are not
-- in the public API enum list, so fall back to their known values.
local RESULT_BEGIN                  = ACTION_RESULT_BEGIN or 2200
local RESULT_EFFECT_GAINED          = ACTION_RESULT_EFFECT_GAINED or 2240
local RESULT_EFFECT_GAINED_DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245

-- You, your pets, your companion and your group. Everything else is treated
-- as hostile: enemy players arrive as COMBAT_UNIT_TYPE_OTHER, and ground
-- effects and siege often as COMBAT_UNIT_TYPE_NONE.
local FRIENDLY_SOURCE = MakeSet(
    COMBAT_UNIT_TYPE_PLAYER,
    COMBAT_UNIT_TYPE_PLAYER_PET,
    COMBAT_UNIT_TYPE_PLAYER_COMPANION,
    COMBAT_UNIT_TYPE_GROUP)

local function IsHostileSource(sourceType)
    return not FRIENDLY_SOURCE[sourceType]
end

local DAMAGE_RESULTS = MakeSet(
    ACTION_RESULT_DAMAGE,
    ACTION_RESULT_CRITICAL_DAMAGE,
    ACTION_RESULT_DOT_TICK,
    ACTION_RESULT_DOT_TICK_CRITICAL,
    ACTION_RESULT_BLOCKED_DAMAGE,
    ACTION_RESULT_DAMAGE_SHIELDED,
    ACTION_RESULT_ABSORBED)

local START_RESULTS = MakeSet(
    RESULT_BEGIN,
    RESULT_EFFECT_GAINED,
    RESULT_EFFECT_GAINED_DURATION)

local DANGER_RESULTS = MakeSet(
    ACTION_RESULT_SNARED,
    ACTION_RESULT_STUNNED,
    ACTION_RESULT_SILENCED)
for result in pairs(DAMAGE_RESULTS) do DANGER_RESULTS[result] = true end
for result in pairs(START_RESULTS) do DANGER_RESULTS[result] = true end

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

-- Per-ID listener: a tracked hostile ability hit, snared, silenced or
-- started a cast on you.
local function OnDangerCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                   sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                   log, sourceUnitId, targetUnitId, abilityId)
    if not DANGER_RESULTS[result] or not IsHostileSource(sourceType) then
        return
    end
    local key = L.dangerById[abilityId]
    if key then
        Tech.TriggerAlert(key)
    end
end

-- Per-ID listener: a tracked hostile debuff landed on you
-- (Major Defile, Negate silence, Permafrost chill...).
local function OnDangerEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                     stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                     statusEffectType, unitName, unitId, abilityId, sourceType)
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then
        return
    end
    if not IsHostileSource(sourceType) then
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
    if not DANGER_RESULTS[result] or not IsHostileSource(sourceType) then
        return
    end
    local key = L.dangerByName[abilityName]
    if key then
        DebugOnce(abilityId, string.format("Matched '%s' by NAME. Add ID %d to %s in AbilityData.lua",
            tostring(abilityName), abilityId, key))
        Tech.TriggerAlert(key)
    elseif DAMAGE_RESULTS[result] then
        DebugOnce(abilityId, string.format("Hostile hit: %s  id=%d", tostring(abilityName), abilityId))
    end
end

local function OnDebugDangerEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                   stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                   statusEffectType, unitName, unitId, abilityId, sourceType)
    if L.dangerById[abilityId] or L.ignoreById[abilityId] then
        return
    end
    if changeType ~= EFFECT_RESULT_GAINED or not IsHostileSource(sourceType) then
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
--           phase, label, text... }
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

local function ToggleKey(caster, skillKey)
    return caster .. "\031" .. skillKey
end

-- Moves an entry into its follow-up phase (Deep Fissure 2nd hit) or removes it.
local function FinishEntry(entry, now)
    local skill = BURST[entry.skillKey]
    if skill.repeating and toggles[ToggleKey(entry.caster, entry.skillKey)] then
        entry.startAt  = now
        entry.duration = skill.duration
        entry.endAt    = now + skill.duration
        return
    end
    if entry.phase == 1 and skill.followUp then
        entry.phase    = 2
        entry.label    = skill.followUp.label
        entry.startAt  = now
        entry.duration = skill.followUp.delay
        entry.endAt    = now + skill.followUp.delay
        return
    end
    local index = IndexOf(entry)
    if index then
        ReleaseEntryAt(index)
    end
end

-- The live first-phase bar of one caster's skill (test bars excluded).
function Tech.FindBurst(skillKey, caster)
    for i = 1, #bursts do
        local b = bursts[i]
        if b.skillKey == skillKey and b.caster == caster and b.phase == 1 and not b.isTest then
            return b
        end
    end
end

-- Starts (or merges into) a bar for skillKey cast by caster.
--   durationOverride : seconds (also the bar's full length)
--   endAtOverride    : absolute frame time, e.g. from a buff's end time
--   origin           : nil = game event, "shared" = group sync, "test" = preview
function Tech.StartBurst(skillKey, caster, isSelf, durationOverride, endAtOverride, origin)
    local skill = BURST[skillKey]
    if not skill then
        return
    end
    local now = Now()
    local isTest = (origin == "test")
    -- Ignore an end time that is already in the past.
    if endAtOverride and endAtOverride <= now + 0.05 then
        endAtOverride = nil
    end
    local count, existing, oldest = 0, nil, nil

    -- Only first-phase bars count. A pending follow-up bar (Deep Fissure's
    -- 2nd hit) stays when the same player casts again.
    for i = 1, #bursts do
        local b = bursts[i]
        if b.skillKey == skillKey and b.caster == caster and b.phase == 1 and (b.isTest == true) == isTest then
            count = count + 1
            if (now - b.startAt) <= 1.0 then
                existing = b
            end
            if not oldest or b.startAt < oldest.startAt then
                oldest = b
            end
        end
    end

    -- Several events arrive for one cast (cast, buff gained...). Merge them.
    if existing then
        if endAtOverride then
            existing.endAt = endAtOverride
            existing.duration = math.max(0.1, endAtOverride - existing.startAt)
        end
        return
    end

    -- A toggled aura that is already cycling ignores extra start events.
    if skill.repeating and oldest then
        return
    end

    if count >= (skill.maxPerCaster or 1) and oldest then
        local index = IndexOf(oldest)
        if index then
            ReleaseEntryAt(index)
        end
    end

    local duration = durationOverride or skill.duration
    local entry = AcquireEntry()
    entry.skillKey = skillKey
    entry.caster   = caster
    entry.isSelf   = isSelf and true or false
    entry.isTest   = isTest
    entry.startAt  = now
    entry.endAt    = endAtOverride or (now + duration)
    entry.duration = math.max(entry.endAt - now, durationOverride or 0)
    entry.phase    = 1
    entry.label    = skill.label
    bursts[#bursts + 1] = entry

    -- Your own real cast: tell group members who run Tech (GroupSync.lua).
    if isSelf and origin == nil then
        Tech.Sync.QueueOwnCast(skillKey)
    end

    Tech.UI.RequestUpdate()
end

-- A real buff end time arrived for an existing bar.
function Tech.UpdateBurstEnd(skillKey, caster, endTime)
    if endTime <= Now() + 0.05 then
        return
    end
    local b = Tech.FindBurst(skillKey, caster)
    if b then
        b.endAt = endTime
        b.duration = math.max(0.1, endTime - b.startAt)
    end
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

-- A tracked skill dealt damage: use it to keep the bar in sync.
function Tech.BurstHit(skillKey, caster, isSelf)
    local skill = BURST[skillKey]
    local now = Now()
    local hitKey = ToggleKey(caster, skillKey)
    local last = lastHitAt[hitKey]
    if last and (now - last) < 0.5 then
        return -- one wave hitting many enemies only counts once
    end
    lastHitAt[hitKey] = now

    if skill.repeating then
        local b = Tech.FindBurst(skillKey, caster)
        if b then
            b.startAt, b.duration, b.endAt = now, skill.duration, now + skill.duration
            return
        end
        Tech.StartBurst(skillKey, caster, isSelf)
        return
    end

    -- Finish the bar closest to 0 if it is nearly done anyway.
    local best
    for i = 1, #bursts do
        local b = bursts[i]
        if b.skillKey == skillKey and b.caster == caster and not b.isTest then
            if not best or b.endAt < best.endAt then
                best = b
            end
        end
    end
    if best and (best.endAt - now) <= 1.5 then
        FinishEntry(best, now)
    end
end

-- Called by the UI update loop. Returns true while any bar is active.
function Tech.TickBursts(now)
    for i = #bursts, 1, -1 do
        local b = bursts[i]
        if b and now >= b.endAt then
            FinishEntry(b, now)
        end
    end
    return #bursts > 0
end

function Tech.ClearBursts()
    for i = #bursts, 1, -1 do
        ReleaseEntryAt(i)
    end
    ZO_ClearTable(toggles)
    ZO_ClearTable(lastHitAt)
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
    if not GroupBarsWanted(skillKey) then
        return
    end
    local skill = BURST[skillKey]
    if skill.repeating then
        toggles[ToggleKey(caster, skillKey)] = caster
    end
    if remaining <= 0.05 then
        return
    end
    local endAt = Now() + remaining
    -- Correct a bar that combat events already started for this cast.
    local b = Tech.FindBurst(skillKey, caster)
    if b then
        b.endAt = endAt
        b.duration = math.max(0.1, endAt - b.startAt)
        return
    end
    Tech.StartBurst(skillKey, caster, false, skill.duration, endAt, "shared")
end

-- A group member toggled a repeating aura (Incinerate) off.
function Tech.StopSharedBurst(skillKey, caster)
    toggles[ToggleKey(caster, skillKey)] = nil
    Tech.RemoveBursts(skillKey, caster)
end

----------------------------------------------------------------------
-- Burst event handlers
----------------------------------------------------------------------
local function ProcessBurstCombat(skillKey, result, sourceType, sourceName, hitValue)
    if not SkillEnabled(skillKey) then
        return
    end
    local isSelf = (sourceType == COMBAT_UNIT_TYPE_PLAYER)
    local bars = Tech.sv.bars
    if (isSelf and not bars.showSelf) or (not isSelf and not bars.showGroup) then
        return
    end
    local caster = isSelf and Tech.playerName or Tech.FormatName(sourceName)

    if START_RESULTS[result] then
        local duration
        if result == RESULT_EFFECT_GAINED_DURATION and BURST[skillKey].trustEffectDuration and hitValue and hitValue > 0 then
            duration = hitValue / 1000
        end
        Tech.StartBurst(skillKey, caster, isSelf, duration)
    else
        Tech.BurstHit(skillKey, caster, isSelf)
    end
end

-- Per-ID listener, registered twice per ID: source = you, source = group.
local function OnBurstCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                  sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                  log, sourceUnitId, targetUnitId, abilityId)
    local skillKey
    if START_RESULTS[result] then
        skillKey = L.burstStartById[abilityId]
    elseif DAMAGE_RESULTS[result] then
        skillKey = L.burstHitById[abilityId]
    end
    if skillKey then
        ProcessBurstCombat(skillKey, result, sourceType, sourceName, hitValue)
    end
end

-- Buff on the caster ("player" or "group1".."group12").
local function ProcessBurstEffect(skillKey, changeType, unitTag, beginTime, endTime, abilityId, sourceType)
    if not SkillEnabled(skillKey) then
        return
    end
    local isSelf = (unitTag == "player")
    if not isSelf and AreUnitsEqual(unitTag, "player") then
        return -- your own groupN tag; the "player" registration handles it
    end
    if sourceType == COMBAT_UNIT_TYPE_OTHER then
        return -- applied by someone outside the group
    end
    local bars = Tech.sv.bars
    if (isSelf and not bars.showSelf) or (not isSelf and not bars.showGroup) then
        return
    end

    local skill = BURST[skillKey]
    local caster = isSelf and Tech.playerName or Tech.FormatName(GetUnitName(unitTag))
    local hasRealDuration = skill.trustEffectDuration and endTime and beginTime and endTime > beginTime
    -- Only the aura's own ID marks a toggle on / off, never a same-named pulse.
    local isToggleId = skill.toggleIds and skill.toggleIds[abilityId]

    if changeType == EFFECT_RESULT_GAINED then
        if isToggleId then
            toggles[ToggleKey(caster, skillKey)] = caster
        end
        Tech.StartBurst(skillKey, caster, isSelf, nil, hasRealDuration and endTime or nil)
    elseif changeType == EFFECT_RESULT_UPDATED then
        if hasRealDuration then
            Tech.UpdateBurstEnd(skillKey, caster, endTime)
        end
    elseif changeType == EFFECT_RESULT_FADED then
        if isToggleId then
            toggles[ToggleKey(caster, skillKey)] = nil
            Tech.RemoveBursts(skillKey, caster)
            if isSelf then
                Tech.Sync.SendOwnStop(skillKey)
            end
        end
    end
end

-- Per-ID listener, registered twice per start ID: unit tag "player", prefix "group".
local function OnBurstEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                    stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                    statusEffectType, unitName, unitId, abilityId, sourceType)
    local skillKey = L.burstStartById[abilityId]
    if skillKey then
        ProcessBurstEffect(skillKey, changeType, unitTag, beginTime, endTime, abilityId, sourceType)
    end
end

-- Debug only: broad listeners that match unknown IDs by English name.
local function OnDebugBurstCombat(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                                  sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                                  log, sourceUnitId, targetUnitId, abilityId)
    if L.burstStartById[abilityId] or L.burstHitById[abilityId] or L.ignoreById[abilityId] then
        return
    end
    local isStart = START_RESULTS[result]
    if not isStart and not DAMAGE_RESULTS[result] then
        return
    end
    local skillKey = L.burstByName[abilityName]
    if not skillKey then
        return
    end
    DebugOnce(abilityId, string.format("%s matched by NAME (%s). Add ID %d to %s %s in AbilityData.lua",
        tostring(abilityName), isStart and "start" or "hit", abilityId, skillKey, isStart and "startIds" or "hitIds"))
    ProcessBurstCombat(skillKey, result, sourceType, sourceName, hitValue)
end

local function OnDebugBurstEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                  stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                  statusEffectType, unitName, unitId, abilityId, sourceType)
    if L.burstStartById[abilityId] or L.ignoreById[abilityId] then
        return
    end
    local skillKey = L.burstByName[effectName]
    if not skillKey then
        return
    end
    DebugOnce(abilityId, string.format("Buff '%s' on %s matched by NAME. Add ID %d to %s startIds in AbilityData.lua",
        tostring(effectName), tostring(unitTag), abilityId, skillKey))
    ProcessBurstEffect(skillKey, changeType, unitTag, beginTime, endTime, abilityId, sourceType)
end

----------------------------------------------------------------------
-- Listener registration and PvP zone gating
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
    for abilityId in pairs(L.burstCombatIds) do
        Listen(burstRegs, NS .. "BCS" .. abilityId, EVENT_COMBAT_EVENT, OnBurstCombatEvent,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
        Listen(burstRegs, NS .. "BCG" .. abilityId, EVENT_COMBAT_EVENT, OnBurstCombatEvent,
            REGISTER_FILTER_ABILITY_ID, abilityId,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_GROUP,
            REGISTER_FILTER_IS_ERROR, false)
    end
    for abilityId in pairs(L.burstStartById) do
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
    local zoneOk = sv.enabled and ((not sv.pvpOnly) or Tech.IsInPvPZone())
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

local PREVIEW_NAMES = { nil, "Groupmate One", "Groupmate Two", "Groupmate Three" }

local function HasTestBurst(skillKey)
    for i = 1, #bursts do
        local b = bursts[i]
        if b.isTest and b.skillKey == skillKey then
            return true
        end
    end
    return false
end

-- One looping sample bar per tracked skill, each restarting when it ends.
function Tech.TickPreview()
    if not Tech.state.preview then
        return
    end
    local order = Tech.Data.BURST_ORDER
    for i = 1, #order do
        local skillKey = order[i]
        if not HasTestBurst(skillKey) then
            local caster = PREVIEW_NAMES[i] or Tech.playerName or "You"
            Tech.StartBurst(skillKey, caster, i == 1, BURST[skillKey].duration + i * 0.7, nil, "test")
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
        PREVIEW_NAMES[1] = Tech.playerName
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
    Tech.ClearBursts()                       -- bars, toggle states, hit dedupe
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
        Print("Debug " .. (sv.debug and "ON: unknown hostile ability IDs will print in chat." or "OFF"))
    elseif cmd == "on" or cmd == "off" then
        sv.enabled = (cmd == "on")
        Tech.RefreshActivation()
        Print(sv.enabled and "Enabled." or "Disabled.")
    elseif cmd == "status" or cmd == "mem" then
        Print(string.format("Listening: %s | PvP zone: %s | Listeners: %d | Active bars: %d",
            tostring(Tech.IsListening()), tostring(Tech.IsInPvPZone()), Tech.GetListenerCount(), #bursts))
        Print(Tech.Sync.GetStatusText() .. " | " .. Tech.GetMemoryText())
    else
        Print("Commands: /tech unlock | lock | test | reset | alert <x> <y> | bars <x> <y> | scale alert|bars <n> | debug | on | off | status")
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
    for key, entry in pairs(data.DANGER) do
        Tech.defaults.alerts.categories[key] = { enabled = true, text = entry.text }
    end
    for key in pairs(data.BURST) do
        Tech.defaults.bars.skills[key] = { enabled = true }
    end
end

local function OnPlayerActivated()
    Tech.ResetSession()
    Tech.RebuildRoster()
    Tech.RefreshActivation()
    Tech.UI.ApplyLayout()
    Tech.Sync.OnPlayerActivated()
end

-- Drops bars and toggle states of players who left the group, so a shared
-- Incinerate loop can never outlive its caster's membership.
local function PruneDepartedCasters()
    local roster = Tech.GetRosterNames()
    for i = #bursts, 1, -1 do
        local b = bursts[i]
        if not b.isSelf and not b.isTest and not roster[b.caster] then
            ReleaseEntryAt(i)
        end
    end
    for key, caster in pairs(toggles) do
        if caster ~= Tech.playerName and not roster[caster] then
            toggles[key] = nil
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

    -- Account-wide so every character shares one layout. Small on disk:
    -- values equal to the defaults are not written.
    Tech.sv = ZO_SavedVars:NewAccountWide(Tech.svName, Tech.svVersion, nil, Tech.defaults)

    Tech.RebuildRoster()
    Tech.UI.Initialize()
    Tech.Sync.Initialize()
    Tech.Settings.Initialize()

    EM:RegisterForEvent(NS, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(NS .. "GroupJoin", EVENT_GROUP_MEMBER_JOINED, OnGroupChanged)
    EM:RegisterForEvent(NS .. "GroupLeft", EVENT_GROUP_MEMBER_LEFT, OnGroupChanged)
    EM:RegisterForEvent(NS .. "GroupUpdate", EVENT_GROUP_UPDATE, OnGroupChanged)

    SLASH_COMMANDS["/tech"] = SlashHandler
end

EM:RegisterForEvent(NS, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
