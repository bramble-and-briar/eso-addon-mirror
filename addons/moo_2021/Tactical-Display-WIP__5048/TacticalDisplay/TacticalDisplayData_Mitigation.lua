TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Data = TacticalDisplay.Data or {}
TacticalDisplay.Data.Mitigation = TacticalDisplay.Data.Mitigation or {}
local _Mitigation = TacticalDisplay.Data.Mitigation
-------------------------------------------------------------------------------
-- Track opponent mitigation
--
-- opponent = {
--     lastMitigation = 75, -- Mitigation % calculated by measurable player damages
-- }
-------------------------------------------------------------------------------

local _MEASURABLE_PLAYER_ABILITIES = TacticalDisplay.Base.MEASURABLE_PLAYER_ABILITIES
local _ClearTable = TacticalDisplay.Utilities.ClearTable
local _LogError = TacticalDisplay.Utilities.LogError
local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog -- boolean

-------------------------------------------------------------------------------

-- Ability id to player damage value.
-- Value 0 means it needs updating.
-- Only listed abilities are considered measurable.
local _measurablePlayerDamageByAbility = {}

local function ExtractDamageFromAbilityDescription(description)
    if description == nil then
        return nil
    end

    local numberText = description:match("%d+")
    if numberText == nil then
        return nil
    end

    return tonumber(numberText)
end

local function GetMeasurablePlayerDamage(abilityId, abilityName)
    local damage = _measurablePlayerDamageByAbility[abilityId]
    if damage == nil then
        return nil
    elseif damage == 0 then
        local descr = GetAbilityDescription(abilityId, nil, "player")
        local newDamage = ExtractDamageFromAbilityDescription(descr)
        if newDamage ~= nil and newDamage > 0 then
            _measurablePlayerDamageByAbility[abilityId] = newDamage
            if _debugLog then
                _LogDebug(string.format("Refresh player ability %d %s = %d from: %s",
                    abilityId, abilityName, newDamage, descr))
            end
            return newDamage
        else
            _LogError(string.format("Failed to refresh player ability %d %s from: %s",
                abilityId, abilityName, descr))
            return nil
        end
    else
        return damage
    end
end

function _Mitigation.UpdateOpponentMitigation(opponent, abilityId, abilityName, totalDamage)
    -- Note this is inaccurate if damage lands right after bar-swapping or buf change
    local sourceDamage = GetMeasurablePlayerDamage(abilityId, abilityName) or 0
    if sourceDamage == 0 then
        return
    end

    local mitigation = math.floor((1 - totalDamage / sourceDamage) * 100 + 0.5)
    if mitigation >= 0 then
        opponent.lastMitigation = mitigation
        if _debugLog then
            _LogDebug(string.format("Update mitigation %d %s %d => %s %d, mitigated %d%%",
                abilityId, abilityName, sourceDamage,
                opponent.name, totalDamage, mitigation))
        end
    end
end

-------------------------------------------------------------------------------

local function ResetMeasurablePlayerDamage()
    _ClearTable(_measurablePlayerDamageByAbility)
    for abilityId in pairs(_MEASURABLE_PLAYER_ABILITIES) do
        _measurablePlayerDamageByAbility[abilityId] = 0
    end
end

-------------------------------------------------------------------------------

function _Mitigation.Initialize(savedVars, debug)
    _debugLog = debug
end

local REG_PLAYER_ACTIVATED = "TacticalDisplay_Base_PlayerActivated"
local REG_BAR_SWAPPED = "TacticalDisplay_Base_BarSwapped"

function _Mitigation.Enable()
    EVENT_MANAGER:RegisterForEvent(REG_PLAYER_ACTIVATED, EVENT_PLAYER_ACTIVATED, ResetMeasurablePlayerDamage)
    EVENT_MANAGER:RegisterForEvent(REG_BAR_SWAPPED, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, ResetMeasurablePlayerDamage)
end

function _Mitigation.Disable()
    EVENT_MANAGER:UnregisterForEvent(REG_PLAYER_ACTIVATED, EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(REG_BAR_SWAPPED, EVENT_ACTIVE_WEAPON_PAIR_CHANGED)
    ResetMeasurablePlayerDamage()
end

function _Mitigation.UpdateParameters(debug)
    _debugLog = debug
end
