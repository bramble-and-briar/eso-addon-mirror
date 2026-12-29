BoundArmamentsTracker.StackTracker = {}

local Tracker = BoundArmamentsTracker.StackTracker

Tracker.ABILITY_ID = 203447
Tracker.currentStacks = 0

function Tracker:Initialize()
    self.currentStacks = 0

    EVENT_MANAGER:RegisterForEvent(
        BoundArmamentsTracker.name,
        EVENT_EFFECT_CHANGED,
        self.OnEffectChanged
    )
end

function Tracker.OnEffectChanged(
    eventCode,
    changeType,
    effectSlot,
    effectName,
    unitTag,
    beginTime,
    endTime,
    stackCount,
    iconName,
    buffType,
    effectType,
    abilityType,
    statusEffectType,
    unitName,
    unitId,
    abilityId
)
    if abilityId ~= Tracker.ABILITY_ID then
        return
    end

    -- Bei entferntem Effekt auf 0 setzen
    if changeType == EFFECT_RESULT_FADED then
        Tracker.currentStacks = 0
    else
        Tracker.currentStacks = stackCount or 0
    end

    -- Anzeige aktualisieren
    BoundArmamentsTracker:UpdateShards(
        Tracker.currentStacks
    )
end
