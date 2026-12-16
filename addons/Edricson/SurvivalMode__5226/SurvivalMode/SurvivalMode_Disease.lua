-- SurvivalMode_Disease.lua
-- Manages contraction, progression, and curing of the 6 independent diseases.

SurvivalMode = SurvivalMode or {}
local RN = SurvivalMode

local Disease = {}
RN.Disease = Disease

-- State shape: sv.diseaseState[diseaseId] = {
--   severity = 1|2|3, onsetTime = epoch, careCureProgress = 0,
--   progressionSeconds = 0, progressionRollSeconds = 0,   -- untreated-stage escalation clock (Mild/Moderate only)
--   recoverySeconds = 0, recoveryRollSeconds = 0,          -- self-cure clock (frostbite/heatstroke, Mild only)
-- }

local exposureSeconds = {
    sustainedCold = 0,  -- frostbite
    sustainedHeat = 0,  -- heatstroke
}

-- Frostbite/Heatstroke: minimum sustained exposure to extreme cold/heat
-- before there's even a CHANCE to roll the disease (the actual roll still
-- only fires sv.settings.diseaseChances.frostbite/.heatstroke of the time
-- once this elapses — this is the wait, not the odds). Originally 90s, then
-- bumped to 600s (10 minutes) per the "at least 10 minutes of un-managed
-- exposure" spec, then reduced to 300s (5 minutes) per request.
Disease.EXPOSURE_THRESHOLD_SECONDS = 300

-- ─────────────────────────────────────────────────────────────────────────────
-- Contraction / progression
-- ─────────────────────────────────────────────────────────────────────────────
function Disease.ContractOrEscalate(sv, diseaseId)
    local def = RN.Diseases[diseaseId]
    if not def then return nil end

    local state = sv.diseaseState[diseaseId]
    if not state then
        sv.diseaseState[diseaseId] = { severity = RN.SEVERITY_MILD, onsetTime = GetTimeStamp(), careCureProgress = 0 }
        Disease.OnDiseaseChanged(diseaseId, RN.SEVERITY_MILD)
        local hint = RN.Feedback.GetCureHintText(diseaseId, RN.SEVERITY_MILD)
        RN.Feedback.Notify(string.format(
            "You have contracted %s.%s", def.name, hint and (" " .. hint) or ""
        ))
        return RN.SEVERITY_MILD
    else
        local newSeverity = math.min(RN.SEVERITY_SEVERE, state.severity + 1)
        if newSeverity ~= state.severity then
            state.severity = newSeverity
            state.careCureProgress = 0
            state.progressionSeconds = 0
            state.progressionRollSeconds = 0
            Disease.OnDiseaseChanged(diseaseId, newSeverity)
            local severityName = ({ "Mild", "Moderate", "Severe" })[newSeverity] or "?"
            local hint = RN.Feedback.GetCureHintText(diseaseId, newSeverity)
            RN.Feedback.Notify(string.format(
                "Your %s has worsened to %s.%s", def.name, severityName, hint and (" " .. hint) or ""
            ))
        end
        return state.severity
    end
end

-- Directly sets a disease's severity, bypassing normal contraction rolls.
-- Used by /survival debug disease <index> <severity>. severity must be 1-3; pass
-- nil/0 to clear the disease entirely instead.
function Disease.SetSeverityDirect(sv, diseaseId, severity)
    local def = RN.Diseases[diseaseId]
    if not def then return false end

    if not severity or severity < 1 then
        if sv.diseaseState[diseaseId] then
            sv.diseaseState[diseaseId] = nil
            Disease.OnDiseaseCured(diseaseId)
            RN.Feedback.Notify(string.format("[debug] %s cleared.", def.name))
        end
        return true
    end

    severity = math.max(1, math.min(3, severity))
    sv.diseaseState[diseaseId] = { severity = severity, onsetTime = GetTimeStamp(), careCureProgress = 0 }
    Disease.OnDiseaseChanged(diseaseId, severity)
    local severityName = ({ "Mild", "Moderate", "Severe" })[severity] or "?"
    RN.Feedback.Notify(string.format("[debug] %s set to %s.", def.name, severityName))
    return true
end

-- Downgrades severity by 1 (or cures entirely if already Mild). Resets
-- careCureProgress either way.
local function DowngradeOrCure(sv, diseaseId)
    local state = sv.diseaseState[diseaseId]
    if not state then return end
    if state.severity <= RN.SEVERITY_MILD then
        sv.diseaseState[diseaseId] = nil
        Disease.OnDiseaseCured(diseaseId)
    else
        state.severity = state.severity - 1
        state.careCureProgress = 0
        state.progressionSeconds = 0
        state.progressionRollSeconds = 0
        Disease.OnDiseaseChanged(diseaseId, state.severity)
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Per-tick trigger checks (cold/swimming/low-health)
-- ─────────────────────────────────────────────────────────────────────────────
function Disease.OnTick(sv, tickSeconds)
    Disease.CheckSustainedCold(sv, tickSeconds)
    Disease.CheckSustainedHeat(sv, tickSeconds)
    Disease.CheckProgression(sv, tickSeconds)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Stage progression: an UNTREATED disease sitting at Mild or Moderate for at
-- least PROGRESSION_THRESHOLD_SECONDS (30 real-world minutes) starts rolling
-- a chance, every PROGRESSION_REROLL_INTERVAL_SECONDS thereafter, to worsen
-- one stage on its own — same threshold-then-reroll shape as the sustained-
-- exposure contraction logic below (CheckSustainedExposure), just driven by
-- "still afflicted at this stage" instead of "still exposed," and applying to
-- ALL 5 diseases, not only the two temperature ones. Severe cases don't
-- roll — there's no stage above Severe to escalate to.
--
-- state.progressionSeconds/progressionRollSeconds live on the disease's own
-- (saved-variable) state table rather than a session-only local, so the
-- clock keeps running across a relog instead of resetting — same reasoning
-- as leaving onsetTime alone: an untreated disease shouldn't get a free
-- reprieve just because the player logged out. Any severity change (escalate
-- here, downgrade/cure via care-cure or ingredient, or /survival debug disease)
-- resets both fields to 0, so the 30-minute clock always reflects time spent
-- untreated AT THE CURRENT stage, not cumulative time since original onset.
--
-- PROGRESSION_CHANCE isn't spec'd anywhere — 15% per 5-minute reroll (so
-- roughly even odds of at least one escalation roll landing within the first
-- ~30 minutes past threshold) is a reasonable starting default, not a
-- confirmed balance number. Worth exposing in Settings and tuning from
-- actual play rather than trusting this guess long-term.
-- ─────────────────────────────────────────────────────────────────────────────
Disease.PROGRESSION_THRESHOLD_SECONDS = 1800  -- 30 minutes
Disease.PROGRESSION_REROLL_INTERVAL_SECONDS = 300  -- 5 minutes
Disease.PROGRESSION_CHANCE = 0.15  -- 15% per reroll once past threshold

function Disease.CheckProgression(sv, tickSeconds)
    if sv.settings.diseaseSystemEnabled == false then return end

    for diseaseId, state in pairs(sv.diseaseState) do
        if state.severity < RN.SEVERITY_SEVERE then
            state.progressionSeconds = (state.progressionSeconds or 0) + tickSeconds
            if state.progressionSeconds >= Disease.PROGRESSION_THRESHOLD_SECONDS then
                state.progressionRollSeconds = (state.progressionRollSeconds or 0) + tickSeconds
                if state.progressionRollSeconds >= Disease.PROGRESSION_REROLL_INTERVAL_SECONDS then
                    state.progressionRollSeconds = 0
                    if math.random() < Disease.PROGRESSION_CHANCE then
                        -- ContractOrEscalate itself resets progressionSeconds/
                        -- progressionRollSeconds back to 0 on the severity
                        -- change (see the "else" branch above), and fires the
                        -- normal "has worsened to <Severity>" notification —
                        -- no separate messaging needed here.
                        Disease.ContractOrEscalate(sv, diseaseId)
                    end
                end
            end
        end
    end
end

local function RollContraction(sv, diseaseId)
    -- Single choke point for BOTH contraction paths (exposure re-rolls via
    -- CheckSustainedExposure below, and combat-hit rolls via OnCombatEvent
    -- further down this file) — gating it here covers new contraction and
    -- severity escalation (ContractOrEscalate handles both) for either path
    -- with one check, rather than needing to gate each caller separately.
    -- masterEnabled is checked here too (not just diseaseSystemEnabled)
    -- because OnCombatEvent is its own always-registered event handler, not
    -- something that flows through the main OnTick's masterEnabled gate.
    if sv.settings.masterEnabled == false or sv.settings.diseaseSystemEnabled == false then return end

    local chance = sv.settings.diseaseChances[diseaseId]
    if chance and math.random() < chance then
        Disease.ContractOrEscalate(sv, diseaseId)
    end
end

-- REVISED PER REQUEST: the contraction roll now REPEATS every
-- EXPOSURE_REROLL_INTERVAL_SECONDS (60s) once the initial
-- EXPOSURE_THRESHOLD_SECONDS (600s) exposure window is met, continuing for
-- as long as the player stays in the qualifying temperature range — not
-- just a single roll at the 600s mark. It stops repeating, per request,
-- the moment EITHER condition is met: the player contracts the disease
-- (sv.diseaseState[diseaseId] becomes non-nil), OR they leave the
-- qualifying temperature range (at which point both timers reset to 0, so
-- re-entering starts the full 600s wait over from scratch).
Disease.EXPOSURE_REROLL_INTERVAL_SECONDS = 60

local rollTimerSeconds = { sustainedCold = 0, sustainedHeat = 0 }

-- Shared by CheckSustainedCold/CheckSustainedHeat below — kind is
-- "sustainedCold" or "sustainedHeat" (matches the exposureSeconds/
-- rollTimerSeconds table keys), diseaseId is "frostbite"/"heatstroke".
local function CheckSustainedExposure(sv, tickSeconds, kind, diseaseId, isExposed)
    if not isExposed then
        exposureSeconds[kind] = 0
        rollTimerSeconds[kind] = 0
        return
    end

    exposureSeconds[kind] = exposureSeconds[kind] + tickSeconds

    if exposureSeconds[kind] < Disease.EXPOSURE_THRESHOLD_SECONDS then
        return  -- still waiting out the initial 600s exposure window
    end

    if sv.diseaseState[diseaseId] then
        -- Already contracted — per request, stop rolling once contracted.
        -- (Doesn't reset exposureSeconds here; see the reset-on-contraction
        -- comment below for why that happens at the moment of contraction
        -- instead, not on every subsequent already-contracted tick.)
        return
    end

    rollTimerSeconds[kind] = rollTimerSeconds[kind] + tickSeconds
    if rollTimerSeconds[kind] >= Disease.EXPOSURE_REROLL_INTERVAL_SECONDS then
        rollTimerSeconds[kind] = 0
        RollContraction(sv, diseaseId)
        if sv.diseaseState[diseaseId] then
            -- Just contracted on this roll: reset the long exposure timer
            -- too, so that if this gets cured later while the player is
            -- STILL standing in the same cold/heat, it takes a full fresh
            -- 600s wait before any new roll can happen again, rather than
            -- immediately resuming 60s re-rolls right after a cure.
            exposureSeconds[kind] = 0
        end
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Self-cure: a MILD (stage 1) frostbite/heatstroke case has a chance to clear
-- up on its own once the player has been OUT of the qualifying temperature
-- range continuously for RECOVERY_THRESHOLD_SECONDS (30 real-world minutes),
-- rerolling every RECOVERY_REROLL_INTERVAL_SECONDS after that — the mirror
-- image of CheckSustainedExposure above (threshold-then-reroll while a
-- condition holds), just keyed off "no longer exposed" instead of "exposed,"
-- and off "still Mild" instead of "not yet contracted." Moderate/Severe cases
-- don't self-cure this way — only the mild stage was asked for; a worse case
-- still needs an ingredient or the care-cure path.
--
-- Counters live on the disease's own state table (state.recoverySeconds/
-- recoveryRollSeconds), same reasoning as the progression counters above —
-- persists across a relog rather than resetting one. Cleared automatically
-- the moment isExposed goes true again, the disease is no longer Mild
-- (escalated or cured by other means), or it's cured here.
-- ─────────────────────────────────────────────────────────────────────────────
Disease.RECOVERY_THRESHOLD_SECONDS = 1800  -- 30 minutes
Disease.RECOVERY_REROLL_INTERVAL_SECONDS = 300  -- 5 minutes
Disease.RECOVERY_CHANCE = 0.15  -- 15% per reroll once past threshold — same guessed default as PROGRESSION_CHANCE, tune later

local function CheckRecovery(sv, tickSeconds, diseaseId, isExposed)
    local state = sv.diseaseState[diseaseId]
    if not state or state.severity ~= RN.SEVERITY_MILD then return end

    if isExposed then
        state.recoverySeconds = 0
        state.recoveryRollSeconds = 0
        return
    end

    state.recoverySeconds = (state.recoverySeconds or 0) + tickSeconds
    if state.recoverySeconds < Disease.RECOVERY_THRESHOLD_SECONDS then return end

    state.recoveryRollSeconds = (state.recoveryRollSeconds or 0) + tickSeconds
    if state.recoveryRollSeconds >= Disease.RECOVERY_REROLL_INTERVAL_SECONDS then
        state.recoveryRollSeconds = 0
        if math.random() < Disease.RECOVERY_CHANCE then
            local def = RN.Diseases[diseaseId]
            RN.Feedback.Notify(string.format(
                "Your %s clears up on its own.", def and def.name or diseaseId
            ))
            -- At Mild, DowngradeOrCure's severity<=Mild branch fully cures
            -- (removes the state entirely), which also drops recoverySeconds/
            -- recoveryRollSeconds along with it — no separate reset needed.
            DowngradeOrCure(sv, diseaseId)
        end
    end
end

-- Frostbite: see the long comment on the frostbite entry in Data.lua for why
-- GetCurrentTemperature()'s existing Frostfall-preferred/LibZoneTemp-fallback
-- priority already satisfies the "optional Frostfall" requirement with no
-- extra branching needed here.
function Disease.CheckSustainedCold(sv, tickSeconds)
    local temp = RN.Calculator.GetCurrentTemperature()
    local isExposed = temp ~= nil and temp < RN.Calculator.COMFORT_MIN
    CheckSustainedExposure(sv, tickSeconds, "sustainedCold", "frostbite", isExposed)
    CheckRecovery(sv, tickSeconds, "frostbite", isExposed)
end

-- Heatstroke: mirrors CheckSustainedCold exactly, just the hot side of the
-- same comfort band and same temperature source priority.
function Disease.CheckSustainedHeat(sv, tickSeconds)
    local temp = RN.Calculator.GetCurrentTemperature()
    local isExposed = temp ~= nil and temp > RN.Calculator.COMFORT_MAX
    CheckSustainedExposure(sv, tickSeconds, "sustainedHeat", "heatstroke", isExposed)
    CheckRecovery(sv, tickSeconds, "heatstroke", isExposed)
end

-- Read-only status for the /survival debug frostbitetimer / heatstroketimer
-- commands (SurvivalMode.lua). kind is "cold" or "heat" —
-- returns nil for anything else. sv is required now (to check whether the
-- disease is already contracted, which changes what's actually happening).
-- This reads the EXACT SAME exposureSeconds/rollTimerSeconds counters
-- CheckSustainedCold/CheckSustainedHeat themselves use — a live view of the
-- real state, not a parallel estimate that could drift out of sync with it.
function Disease.GetSustainedExposureStatus(kind, sv)
    local temp = RN.Calculator.GetCurrentTemperature()
    local exposed, key, diseaseId
    if kind == "cold" then
        exposed = temp ~= nil and temp < RN.Calculator.COMFORT_MIN
        key, diseaseId = "sustainedCold", "frostbite"
    elseif kind == "heat" then
        exposed = temp ~= nil and temp > RN.Calculator.COMFORT_MAX
        key, diseaseId = "sustainedHeat", "heatstroke"
    else
        return nil
    end

    local elapsed = exposureSeconds[key]
    local pastThreshold = elapsed >= Disease.EXPOSURE_THRESHOLD_SECONDS
    local contracted = sv and sv.diseaseState[diseaseId] ~= nil or false

    local remaining
    if not pastThreshold then
        remaining = math.max(0, Disease.EXPOSURE_THRESHOLD_SECONDS - elapsed)
    else
        remaining = math.max(0, Disease.EXPOSURE_REROLL_INTERVAL_SECONDS - rollTimerSeconds[key])
    end

    return {
        exposed = exposed,
        temp = temp,
        contracted = contracted,
        elapsedSeconds = elapsed,
        thresholdSeconds = Disease.EXPOSURE_THRESHOLD_SECONDS,
        pastThreshold = pastThreshold,
        rerollIntervalSeconds = Disease.EXPOSURE_REROLL_INTERVAL_SECONDS,
        rollTimerSeconds = rollTimerSeconds[key],
        remainingSeconds = remaining,
    }
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Mage's Bane, Fighter's Bane, and Thief's Bane: all three triggered by
-- taking real typed combat damage, each with its own very slim default
-- chance per hit (sv.settings.diseaseChances.<id>). Each entry below is a
-- LIST, not a single id — DAMAGE_TYPE_DISEASE, for instance, feeds
-- thiefsBane, rolling independently off its own diseaseChances value (see
-- RollContraction).
--
-- DAMAGE_TYPE_DISEASE and DAMAGE_TYPE_MAGIC carry over unchanged from the
-- earlier wormwoodPlague/magicBlight implementation and are confirmed-real
-- globals (already in production use). The rest — DAMAGE_TYPE_FIRE,
-- DAMAGE_TYPE_SHOCK, DAMAGE_TYPE_COLD (mageBane's widened trigger), and
-- DAMAGE_TYPE_POISON, DAMAGE_TYPE_PHYSICAL (fightersBane/thiefsBane's new
-- triggers) — are believed-real but NOT individually confirmed against a
-- live client.
--
-- A PREVIOUS VERSION OF THIS TABLE HARD-CRASHED ON LOAD: it used
-- DAMAGE_TYPE_FROST as a literal table key, but that global doesn't exist
-- (the real ESO constant is DAMAGE_TYPE_COLD — "Frost Damage" is flavor
-- text, the engine kept the older "Cold" name). A nonexistent global
-- resolves to nil, and Lua throws "table index is nil" the moment a literal
-- constructor tries to use nil as a key — at FILE LOAD time, so the whole
-- addon failed to load, not just this one trigger.
--
-- To make sure a wrong/renamed constant can NEVER do that again, this table
-- is now built defensively at runtime via AddDiseaseTrigger below: any
-- damage-type global that doesn't currently exist is silently skipped
-- (printed once to chat instead of crashing) rather than used as a literal
-- key. Also dropped DAMAGE_TYPE_BLEED entirely — "Bleed" appears to be a
-- status effect carried under Physical damage rather than its own distinct
-- DamageType in ESO's combat model, not a separate constant — so
-- Fighter's Bane is wired to DAMAGE_TYPE_PHYSICAL only for now. If a real
-- distinct Bleed damage-type constant is later confirmed, add it the same
-- way (AddDiseaseTrigger("fightersBane", "DAMAGE_TYPE_BLEED")).
--
-- PARAMETER ORDER UNVERIFIED IN A LIVE CLIENT: matches the commonly
-- documented EVENT_COMBAT_EVENT signature — confirm against
-- https://wiki.esoui.com/EVENT_COMBAT_EVENT before trusting it blindly.
-- ─────────────────────────────────────────────────────────────────────────────
local DAMAGE_TYPE_TO_DISEASES = {}
local _unresolvedDamageTypeGlobals = {}

-- globalName is passed as a STRING (e.g. "DAMAGE_TYPE_FIRE") precisely so a
-- nonexistent global never has to appear as a literal, eagerly-evaluated
-- table key — _G[globalName] resolving to nil is just a normal nil value
-- here, not an indexing error.
local function AddDiseaseTrigger(diseaseId, globalName)
    local damageType = _G[globalName]
    if damageType == nil then
        table.insert(_unresolvedDamageTypeGlobals, globalName)
        return
    end
    DAMAGE_TYPE_TO_DISEASES[damageType] = DAMAGE_TYPE_TO_DISEASES[damageType] or {}
    table.insert(DAMAGE_TYPE_TO_DISEASES[damageType], diseaseId)
end

AddDiseaseTrigger("thiefsBane",   "DAMAGE_TYPE_DISEASE")
AddDiseaseTrigger("thiefsBane",   "DAMAGE_TYPE_POISON")
AddDiseaseTrigger("mageBane",     "DAMAGE_TYPE_MAGIC")
AddDiseaseTrigger("mageBane",     "DAMAGE_TYPE_FIRE")
AddDiseaseTrigger("mageBane",     "DAMAGE_TYPE_COLD")
AddDiseaseTrigger("mageBane",     "DAMAGE_TYPE_SHOCK")
AddDiseaseTrigger("fightersBane", "DAMAGE_TYPE_PHYSICAL")

if #_unresolvedDamageTypeGlobals > 0 then
    CHAT_SYSTEM:AddMessage(string.format(
        "|c88CCFF[Survival Mode]|r Some disease damage-type triggers didn't resolve and were skipped (no contraction chance from them until fixed): %s",
        table.concat(_unresolvedDamageTypeGlobals, ", ")
    ))
end

local function OnCombatEvent(eventCode, result, isError, abilityName, abilityGraphic,
                              abilityActionSlotType, sourceName, sourceType, targetName, targetType,
                              hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId,
                              overflow)
    if targetType ~= COMBAT_UNIT_TYPE_PLAYER then return end
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then return end

    local isDamage = (result == ACTION_RESULT_DAMAGE) or (result == ACTION_RESULT_CRITICAL_DAMAGE)
                      or (result == ACTION_RESULT_DOT_TICK) or (result == ACTION_RESULT_DOT_TICK_CRITICAL)
    if not isDamage then return end

    local diseaseIds = DAMAGE_TYPE_TO_DISEASES[damageType]
    if not diseaseIds then return end

    local sv = RN.SavedVars
    for _, diseaseId in ipairs(diseaseIds) do
        RollContraction(sv, diseaseId)
    end
end

-- Registered from Disease.Initialize(), called by OnAddOnLoaded in the main
-- file — not here at file scope, so RN.SavedVars is guaranteed to exist
-- before this can fire.
function Disease.Initialize()
    EVENT_MANAGER:RegisterForEvent("SurvivalMode_CombatEvent", EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:AddFilterForEvent("SurvivalMode_CombatEvent", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)

    -- Potions are drunk from the carried backpack. Filtered to BAG_BACKPACK and
    -- to INVENTORY_UPDATE_REASON_DEFAULT (excludes durability/charge updates).
    EVENT_MANAGER:RegisterForEvent("SurvivalMode_RemedyInventory", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        Disease.OnRemedyInventoryChange)
    EVENT_MANAGER:AddFilterForEvent("SurvivalMode_RemedyInventory", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)

    -- "An item was actually used" confirmation (no item details, just the
    -- fact). Separates drinking a potion from selling, mailing, splitting or
    -- dropping it — all of which also shrink a stack.
    EVENT_MANAGER:RegisterForEvent("SurvivalMode_RemedyItemUsed", EVENT_INVENTORY_ITEM_USED,
        Disease.OnInventoryItemUsed)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Curing: drinking a potion YOU brewed yourself cures every active sickness.
-- Which potion doesn't matter — only that this character made it at an alchemy
-- station (tracked by the crafting ledger in the main file, RN.CraftLedger).
-- Potions that were bought, looted or gifted do nothing for a sickness. The
-- old ingredient cures and care-cure were removed.
--
-- Detection: a potion stack shrinking (EVENT_INVENTORY_SINGLE_SLOT_UPDATE) is
-- only counted when confirmed by EVENT_INVENTORY_ITEM_USED, in either order
-- (ESO doesn't guarantee which fires first), via a small pending queue —
-- same bidirectional idea as the food/drink handler in the main file.
-- ─────────────────────────────────────────────────────────────────────────────
local POTION_CONFIRM_WINDOW_MS = 1000
local _lastItemUsedMs = 0
local _pendingPotions = {}
local _lastRemedyLinkBySlot = {}

local function PrunePendingPotions()
    local now = GetGameTimeMilliseconds()
    for i = #_pendingPotions, 1, -1 do
        if now - _pendingPotions[i].timeMs > POTION_CONFIRM_WINDOW_MS then
            table.remove(_pendingPotions, i)
        end
    end
end

local function OnPotionConsumed(itemLink, itemName)
    local sv = RN.SavedVars
    if not sv or sv.settings.masterEnabled == false then return end

    -- Always spend the ledger credit (the potion is gone either way), then
    -- see whether there is anything to cure.
    local crafted, takeReason, creditSource = RN.Food.Take(sv, RN.GetPotionLedgerKey(itemLink))

    local active = {}
    for diseaseId in pairs(sv.diseaseState) do table.insert(active, diseaseId) end
    if #active == 0 then return end

    if not crafted then
        if takeReason == "held" then
            RN.Feedback.Notify(string.format(
                "You've used up your held potions - the %s does nothing for your sickness. They refill when you next brew something.", itemName), { chatOnly = true })
        else
            RN.Feedback.Notify(string.format(
                "You didn't brew the %s yourself - it does nothing for your sickness.", itemName), { chatOnly = true })
        end
        return
    end

    -- A found/stolen potion only works some of the time (unknown origin).
    if creditSource == "found" then
        local chance = sv.settings.foundPotionCureChancePercent or 40
        if math.random(100) > chance then
            RN.Feedback.Notify(string.format(
                "The %s you found doesn't seem to help your sickness.", itemName), { chatOnly = true })
            return
        end
    end

    for _, diseaseId in ipairs(active) do
        sv.diseaseState[diseaseId] = nil
        Disease.OnDiseaseCured(diseaseId)
        local def = RN.Diseases[diseaseId]
        RN.Feedback.Notify(string.format(
            creditSource == "found" and "The %s you found cures your %s." or "The %s you brewed yourself cures your %s.",
            itemName, def and def.name or diseaseId))
    end
end

function Disease.OnInventoryItemUsed()
    _lastItemUsedMs = GetGameTimeMilliseconds()
    PrunePendingPotions()
    -- Forward direction: a potion shrink was already waiting for this.
    local entry = table.remove(_pendingPotions, 1)
    if entry then
        _lastItemUsedMs = 0   -- this confirmation is spent
        OnPotionConsumed(entry.itemLink, entry.itemName)
    end
end

function Disease.OnRemedyInventoryChange(eventCode, bagId, slotId, isNewItem, itemSoundCategory, updateReason, stackCountChange)
    if bagId ~= BAG_BACKPACK then return end

    local key         = bagId .. ":" .. slotId
    local prevLink    = _lastRemedyLinkBySlot[key]
    local currentLink = GetItemLink(bagId, slotId)
    local itemLink    = (currentLink ~= "" and currentLink) or prevLink
    _lastRemedyLinkBySlot[key] = (currentLink ~= "" and currentLink) or nil

    if stackCountChange >= 0 then return end
    if not itemLink or itemLink == "" then return end
    if RN.IsTradeWindowOpen() then return end
    if RN.SavedVars.settings.masterEnabled == false then return end
    if GetItemLinkItemType(itemLink) ~= ITEMTYPE_POTION then return end

    local itemName = GetItemLinkName(itemLink) or "potion"

    -- Backward direction: the "used" confirmation already arrived.
    if (GetGameTimeMilliseconds() - _lastItemUsedMs) <= POTION_CONFIRM_WINDOW_MS then
        _lastItemUsedMs = 0
        OnPotionConsumed(itemLink, itemName)
        return
    end

    -- Forward direction: hold it briefly in case the confirmation follows.
    PrunePendingPotions()
    table.insert(_pendingPotions, { itemLink = itemLink, itemName = itemName, timeMs = GetGameTimeMilliseconds() })
end

-- (registered above, inside Disease.Initialize())

-- ─────────────────────────────────────────────────────────────────────────────
-- Overlay hooks
-- ─────────────────────────────────────────────────────────────────────────────
function Disease.OnDiseaseChanged(diseaseId, newSeverity)
    if RN.Overlay and RN.Overlay.RefreshDisease then
        RN.Overlay.RefreshDisease(diseaseId, newSeverity)
    end
end

function Disease.OnDiseaseCured(diseaseId)
    if RN.Overlay and RN.Overlay.ClearDisease then
        RN.Overlay.ClearDisease(diseaseId)
    end
end
