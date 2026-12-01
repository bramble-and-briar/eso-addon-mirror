FastReset = FastReset or {}
FastReset.Share = FastReset.Share or {}

local LGB = LibGroupBroadcast
local _LGBHandler = {}
local _LGBProtocols = {}
local MESSAGE_ID_FASTRESET = 35

FastReset.Share = {
    MAXDEATHCOUNT = {
        OFFSET = 0,
        SIZE = 6,
        VALUE = 1
    },
    DEATHCOUNT = {
        OFFSET = 7,
        SIZE = 6,
        VALUE = 0
    },
    EXITINSTANCE = {
        OFFSET = 13,
        SIZE = 1,
        VALUE = 0
    },
    INNEWTRIAL = {
        OFFSET = 14,
        SIZE = 1,
        VALUE = 0
    },
    RESETREADY = { VALUE = 0 },

    DeathCountDelay = 10000,
}


function FastReset.Share:TransmitData(now)
    local data = {}
    data.maxDeathCount = FastReset.Share.MAXDEATHCOUNT.VALUE
    -- Death limits are at most 48. Reserve the unused high bit of the existing
    -- 7-bit counter for reset completion; keep protocol 35's wire layout intact.
    data.deathCount = (FastReset.Share.DEATHCOUNT.VALUE % 64)
        + (FastReset.Share.RESETREADY.VALUE==1 and 64 or 0)
    data.exitInstance = FastReset.Share.EXITINSTANCE.VALUE == 1
    data.inNewTrial = FastReset.Share.INNEWTRIAL.VALUE == 1

    local protocol=_LGBProtocols[MESSAGE_ID_FASTRESET]
    if not protocol then return false end
    if protocol.IsEnabled and not protocol:IsEnabled() then
        if data.exitInstance then d('[FastReset] Verlassen-Signal blockiert: FastReset-Datenfreigabe in LibGroupBroadcast pruefen.') end
        return false
    end
    -- Status updates must not delete an exit command waiting for broadcast.
    return protocol:Send(data,{replaceQueuedMessages=false}) ~= false
end


local function messageHandler(unitTag, data)
    local exit=data.exitInstance == true or data.exitInstance == 1
    if exit then FastReset.debug('Verlassen-Signal empfangen von '..tostring(unitTag)) end
    if not FastReset.savedVariables.enabled then
        if exit then FastReset.debug('Signal ignoriert: FastReset ist AUS.') end
        return
    end
    if not IsUnitGroupLeader(unitTag) then
        if exit then FastReset.debug('Signal ignoriert: Absender ist nicht Gruppenleiter.') end
        return
    end

    FastReset.Share.MAXDEATHCOUNT.VALUE = data.maxDeathCount
    FastReset.Share.DEATHCOUNT.VALUE = data.deathCount % 64
    FastReset.Share.RESETREADY.VALUE = data.deathCount>=64 and 1 or 0
    FastReset.Share.INNEWTRIAL.VALUE = (data.inNewTrial == true or data.inNewTrial == 1) and 1 or 0

    if (data.exitInstance == true or data.exitInstance == 1) and not IsUnitGroupLeader("player")
        and GetUnitZoneIndex(unitTag)==GetUnitZoneIndex("player") then
        FastReset.Member.KickRecieved()
        --d("recieved exit command")
    end
    if exit and not IsUnitGroupLeader('player') and GetUnitZoneIndex(unitTag)~=GetUnitZoneIndex('player') then
        FastReset.debug('Signal ignoriert: Gruppenleiter und Spieler sind nicht in derselben Zone.')
    end
    if data.inNewTrial == true or data.inNewTrial == 1 then
        --d("recieved that the leader is in the new trial and we can port to him")
    end
end

local function declareLGBProtocols()
    local CreateNumericField = LGB.CreateNumericField
    local CreateFlagField = LGB.CreateFlagField

    local protocolOptions = {
        isRelevantInCombat = true,
        replaceQueuedMessages = false
    }

    local handler = LGB:RegisterHandler("FastReset")
    handler:SetDisplayName("FastReset")
    handler:SetDescription("Allows automatically resetting a trial instance when deaths occur")

    local protocolFastReset = handler:DeclareProtocol(MESSAGE_ID_FASTRESET, "FastReset")
    protocolFastReset:AddField(CreateNumericField("maxDeathCount", {
        minValue = 0,
        maxValue = 127,
    }))
    protocolFastReset:AddField(CreateNumericField("deathCount", {
        minValue = 0,
        maxValue = 127,
    }))
    protocolFastReset:AddField(CreateFlagField("exitInstance", {
        defaultValue = false,
    }))
    protocolFastReset:AddField(CreateFlagField("inNewTrial", {
        defaultValue = false,
    }))
    protocolFastReset:OnData(messageHandler)
    protocolFastReset:Finalize(protocolOptions)

    _LGBHandler = handler
    _LGBProtocols[MESSAGE_ID_FASTRESET] = protocolFastReset
end

function FastReset.Share:Register()
    declareLGBProtocols()
end
function FastReset.Share:Unregister()
    d("")
end
