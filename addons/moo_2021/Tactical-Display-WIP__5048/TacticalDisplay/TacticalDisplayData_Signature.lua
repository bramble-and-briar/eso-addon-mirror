TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Data = TacticalDisplay.Data or {}
TacticalDisplay.Data.Signature = TacticalDisplay.Data.Signature or {}
local _Signature = TacticalDisplay.Data.Signature
-------------------------------------------------------------------------------
-- Track opponent signature abilities
--
-- opponent = {
--     numAttacks = 15, -- attack counter; used in place of time counters for expiry or updates
--     signature = {},  -- [mainAbilityId] = {abilityName, abilityIcon, lastUsed}
-- }
-------------------------------------------------------------------------------

local _SIGNATURE_ABILITIES = TacticalDisplay.Base.SIGNATURE_ABILITIES
local _UpdateOpponentBuff = TacticalDisplay.Data.Buffs.UpdateOpponentBuff
local _UpdateOpponentProc = TacticalDisplay.Data.Procs.UpdateOpponentProc
local _LogDebug = TacticalDisplay.Utilities.LogDebug
local _GetAbilityIconCached = TacticalDisplay.Utilities.GetAbilityIconCached

local _debugLog     -- boolean
local _signatureTTL -- how long to keep signature; unit = num of received attacks
local _testMode     -- include monsters and mark all their attacks as signature

-------------------------------------------------------------------------------

function _Signature.EnsureOpponentSignature(opponent)
    opponent.numAttacks = opponent.numAttacks or 0
    opponent.signature = opponent.signature or {}
end

-- returns {updatedSignature, updatedBuff, updatedProc}
function _Signature.UpdateOpponentSignature(opponent, isMonster)
    opponent.numAttacks = opponent.numAttacks + 1
    local numAttacks = opponent.numAttacks

    local lastDealtAttack = opponent.lastDealtAttack
    if not lastDealtAttack.sessionTimeMs then
        return false, false, false
    end

    local maybeSigDef = _SIGNATURE_ABILITIES[lastDealtAttack.abilityId]
    local signature = opponent.signature
    local updatedSignature, updatedBuff, updatedProc

    if (_testMode and isMonster) or maybeSigDef ~= nil then
        local mainAbilityId = maybeSigDef and maybeSigDef.main or lastDealtAttack.abilityId
        local sitem = signature[mainAbilityId]
        if not sitem then
            sitem = {
                abilityName = lastDealtAttack.abilityName,
                abilityIcon = _GetAbilityIconCached(mainAbilityId) or lastDealtAttack.abilityIcon,
            }
            signature[mainAbilityId] = sitem
        end
        sitem.lastUsed = numAttacks
        updatedSignature = true

        updatedBuff = _UpdateOpponentBuff(opponent, mainAbilityId, lastDealtAttack.sessionTimeMs)
        updatedProc = _UpdateOpponentProc(opponent, mainAbilityId, lastDealtAttack.sessionTimeMs)
    end

    if numAttacks % 10 == 0 then
        local expiry = numAttacks - _signatureTTL
        for abilityId, sitem in pairs(signature) do
            if not sitem.lastUsed or sitem.lastUsed < expiry then
                signature[abilityId] = nil
                if _debugLog then
                    _LogDebug(string.format("Expire signature ability from [%s]: %d %s: %d < %d - %d",
                        opponent.name, abilityId, sitem.abilityName,
                        sitem.lastUsed or 0, numAttacks, _signatureTTL))
                end
            end
        end
    end

    return updatedSignature, updatedBuff, updatedProc
end

-------------------------------------------------------------------------------

function _Signature.Initialize(savedVars, debug)
    _debugLog = debug
end

function _Signature.Enable()
end

function _Signature.Disable()
end

function _Signature.UpdateParameters(debug, testMode, signatureTTL)
    _debugLog = debug
    _testMode = testMode
    _signatureTTL = signatureTTL
end
