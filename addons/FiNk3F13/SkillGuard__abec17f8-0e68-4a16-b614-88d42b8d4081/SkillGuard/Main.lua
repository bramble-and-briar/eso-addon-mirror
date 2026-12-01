local SG = SkillGuard
local bars = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local firstSlot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
local lastSlot = ACTION_BAR_ULTIMATE_SLOT_INDEX -- excludes ultimate, quickslots and attacks
local registered, stackDefaults = {}, {}

local function AddFamily(target, seed, value)
    target[seed] = value
    local hasProgression, progression = GetAbilityProgressionXPInfoFromAbilityId(seed)
    if hasProgression then
        for morph = 0, 2 do
            for rank = 1, 4 do
                local id = GetAbilityProgressionAbilityId(progression, morph, rank)
                if id and id > 0 then target[id] = value end
            end
        end
    end
end

function SG.AbilityAt(slot, bar)
    local slotType = GetSlotType(slot, bar)
    if slotType ~= ACTION_TYPE_ABILITY and slotType ~= ACTION_TYPE_CRAFTED_ABILITY then
        return nil
    end
    local id = GetSlotBoundId(slot, bar)
    if slotType == ACTION_TYPE_CRAFTED_ABILITY then
        id = GetAbilityIdForCraftedAbilityId(id)
    end
    if id and id > 0 then return id end
end

function SG.Rule(id)
    local rule = SG.saved.rules[id]
    local protect = false
    local goal = stackDefaults[id] or 0
    if rule then
        if rule.protect ~= nil then protect = rule.protect end
        if rule.stackGoal ~= nil then goal = rule.stackGoal end
    end
    return protect, goal
end

function SG.SetRule(id, key, value)
    if not id then return end
    SG.saved.rules[id] = SG.saved.rules[id] or {}
    SG.saved.rules[id][key] = value
    SG.RefreshRegistrations()
end

function SG.State(slot, bar, expectedId)
    local id = SG.AbilityAt(slot, bar)
    if not id or (expectedId and id ~= expectedId) then return nil end
    local protect, goal = SG.Rule(id)
    local effectiveId = GetEffectiveAbilityIdForAbilityOnHotbar(id, bar)
    return {
        enabled = SG.saved.enabled,
        paused = SG.paused,
        dead = IsUnitDead("player"),
        normalBar = bar == HOTBAR_CATEGORY_PRIMARY or bar == HOTBAR_CATEGORY_BACKUP,
        protect = protect,
        timersEnabled = GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR_TIMERS),
        transformed = effectiveId and effectiveId > 0 and effectiveId ~= id,
        remainingMs = math.max(0, GetActionSlotEffectTimeRemaining(slot, bar) or 0),
        stacks = math.max(0, GetActionSlotEffectStackCount(slot, bar) or 0),
        stackGoal = goal,
        releaseMs = SG.saved.releaseMs,
    }, id
end

function SG.ShouldBlock(slot, id)
    if slot < firstSlot or slot > lastSlot then return false end
    local state = SG.State(slot, GetActiveHotbarCategory(), id)
    if not state then return false end
    local block = SG.Decide(state)
    return block
end

function SG.RefreshRegistrations()
    local wanted = {}
    for _, bar in ipairs(bars) do
        for slot = firstSlot, lastSlot do
            local id = SG.AbilityAt(slot, bar)
            if id and SG.Rule(id) then wanted[id] = true end
        end
    end
    for id in pairs(registered) do
        if not wanted[id] then
            SG.Blocker.UnregisterSkillBlock(SG.name, id)
            registered[id] = nil
        end
    end
    for id in pairs(wanted) do
        if not registered[id] then
            -- The actual library uses showError=false for silent blocking.
            SG.Blocker.RegisterSkillBlock(SG.name, id, SG.ShouldBlock, false)
            registered[id] = true
        end
    end
end

function SG.Notify(text)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "SkillGuard: " .. text)
end

local function OnLoaded(_, name)
    if name ~= SG.name then return end
    EVENT_MANAGER:UnregisterForEvent(SG.name, EVENT_ADD_ON_LOADED)
    SG.saved = ZO_SavedVars:NewCharacterIdSettings("SkillGuardSaved", 1, nil,
        { enabled = true, releaseMs = 0, rules = {} }, GetWorldName())
    SG.paused = false
    -- Grim Focus family: five native action-bar stacks release the shot.
    AddFamily(stackDefaults, 61902, 5)
    stackDefaults[61927], stackDefaults[61919] = 5, 5
    SG.RefreshRegistrations()
    SG.CreateSettings()
    for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_HOTBAR_SLOT_UPDATED,
        EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED }) do
        EVENT_MANAGER:RegisterForEvent(SG.name, event, SG.RefreshRegistrations)
    end
    SLASH_COMMANDS["/skillguard"] = function(text)
        if text == "pause" then
            SG.paused = not SG.paused
            SG.Notify(SG.paused and "pausiert" or "aktiv")
        else
            LibHarvensAddonSettings.ShowSettingsMenu(SG.panel)
        end
    end
end

EVENT_MANAGER:RegisterForEvent(SG.name, EVENT_ADD_ON_LOADED, OnLoaded)
