local ME = AllinOne
local AR = ME.Antiquity
local Shared = AR.share

--------------------------------------------------
-- Antiquarian's Eye
--------------------------------------------------
local eye = {
    careful    = false,
    confirming = false,
    digging    = false,
    retrying   = false,
    safety     = false,
    hooked     = false,
    waitSet    = nil,
}

function Shared.EyeId()
    local id = GetAntiquityScryingToolCollectibleId and GetAntiquityScryingToolCollectibleId()
    if id and id > 0 then return id end
    return Shared.EYE_FALLBACK_ID
end

local function AutoEyeOn()
    return Shared.SV().antiquityAutoEye == true
end

local function EyeZoneAllowed()
    if IsUnitInDungeon("player") or IsPlayerInAvAWorld() or IsActiveWorldBattleground() then return false end
    if GetCurrentZoneHouseId() > 0 then return false end
    local contentType = GetMapContentType()
    return contentType ~= MAP_CONTENT_AVA and contentType ~= MAP_CONTENT_BATTLEGROUND
        and contentType ~= MAP_CONTENT_DUNGEON
end

local function EyeWanted()
    if not AutoEyeOn() or eye.digging then return false end
    local tracked = GetTrackedAntiquityId()
    return tracked ~= nil and tracked > 0 and EyeZoneAllowed()
end

local function EyeOnCooldown(id)
    local remaining = GetCollectibleCooldownAndDuration(id)
    return remaining ~= nil and remaining > 0
end

local function WaitReasons()
    if eye.waitSet then return eye.waitSet end
    local set = {}
    for i = 1, #Shared.EYE_WAIT_REASONS do
        local value = _G[Shared.EYE_WAIT_REASONS[i]]
        if value ~= nil then set[value] = true end
    end
    eye.waitSet = set
    return set
end

local function EyeBlock(id)
    if not IsCollectibleUnlocked(id) then return "never" end
    if IsCollectibleValidForPlayer and not IsCollectibleValidForPlayer(id) then return "never" end
    local reason = GetCollectibleBlockReason(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
    if reason == nil or reason == COLLECTIBLE_USAGE_BLOCK_REASON_NOT_BLOCKED then return nil end
    if WaitReasons()[reason] then return "wait" end
    return "never"
end

function AR:StartEyeRetry()
    if eye.retrying then return end
    eye.retrying = true
    EVENT_MANAGER:RegisterForUpdate(Shared.EYE_RETRY_NAME, Shared.EYE_RETRY_MS, function() AR:TryEye() end)
end

function AR:StopEyeRetry()
    if not eye.retrying then return end
    eye.retrying = false
    EVENT_MANAGER:UnregisterForUpdate(Shared.EYE_RETRY_NAME)
end

function AR:TryEye()
    if not EyeWanted() then
        self:StopEyeRetry()
        return
    end
    if eye.confirming then return end
    local id = Shared.EyeId()
    if EyeOnCooldown(id) then
        self:StopEyeRetry()
        return
    end
    local block = EyeBlock(id)
    if block == "never" then
        self:StopEyeRetry()
        return
    elseif block == "wait" then
        self:StartEyeRetry()
        return
    end
    if Shared.SV().antiquityEyeStill and IsPlayerMoving() then
        self:StartEyeRetry()
        return
    end
    if eye.careful and (IsPlayerMoving() or IsUnitInCombat("player")) then
        self:StartEyeRetry()
        return
    end
    UseCollectible(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
    eye.confirming = true
    zo_callLater(function()
        eye.confirming = false
        if EyeOnCooldown(id) then
            eye.careful = false
            AR:StopEyeRetry()
        else
            eye.careful = true
            AR:StartEyeRetry()
        end
    end, Shared.EYE_CONFIRM_MS)
end

local function EyePromptType()
    local types = ZO_INTERACT_TYPE
    return types and types.DIG_SITE_EYE
end

function AR:HookEyePrompt()
    local p2p = PLAYER_TO_PLAYER
    if eye.hooked or not (p2p and type(p2p.ExistsInQueue) == "function") then return end
    eye.hooked = true
    local original = p2p.ExistsInQueue
    p2p.ExistsInQueue = function(object, interactType, ...)
        if interactType ~= nil and interactType == EyePromptType() and AutoEyeOn() then
            return true
        end
        return original(object, interactType, ...)
    end
end

function AR:ApplyEyePrompt()
    local p2p = PLAYER_TO_PLAYER
    if not p2p then return end
    self:HookEyePrompt()
    local promptType = EyePromptType()
    if AutoEyeOn() and promptType and p2p.RemoveFromIncomingQueue then
        p2p:RemoveFromIncomingQueue(promptType)
    end
end

function AR:RefreshEye()
    self:ApplyEyePrompt()
    if EyeWanted() then
        if not eye.safety then
            eye.safety = true
            EVENT_MANAGER:RegisterForUpdate(Shared.EYE_SAFETY_NAME, Shared.EYE_SAFETY_MS, function() AR:TryEye() end)
        end
        self:TryEye()
    else
        if eye.safety then
            eye.safety = false
            EVENT_MANAGER:UnregisterForUpdate(Shared.EYE_SAFETY_NAME)
        end
        self:StopEyeRetry()
    end
end

function AR:InstallEye()
    local function Refresh() AR:RefreshEye() end
    local function Try() AR:TryEye() end
    EVENT_MANAGER:RegisterForEvent(Shared.EYE_EVENT_NAME .. "Sites", EVENT_ANTIQUITY_DIG_SITES_UPDATED, Try)
    EVENT_MANAGER:RegisterForEvent(Shared.EYE_EVENT_NAME .. "Tracking", EVENT_ANTIQUITY_TRACKING_UPDATE, Refresh)
    EVENT_MANAGER:RegisterForEvent(Shared.EYE_EVENT_NAME .. "Ready", EVENT_ANTIQUITY_TRACKING_INITIALIZED, Refresh)
    EVENT_MANAGER:RegisterForEvent(Shared.EYE_EVENT_NAME .. "Combat", EVENT_PLAYER_COMBAT_STATE, Try)
    EVENT_MANAGER:RegisterForEvent(Shared.EYE_EVENT_NAME .. "Area", EVENT_PLAYER_IN_PIN_AREA_CHANGED, function(_, pinType)
        if pinType == MAP_PIN_TYPE_ANTIQUITY_DIG_SITE or pinType == MAP_PIN_TYPE_TRACKED_ANTIQUITY_DIG_SITE then
            AR:ApplyEyePrompt()
            AR:TryEye()
        end
    end)
    if EVENT_ANTIQUITY_DIGGING_READY_TO_PLAY then
        EVENT_MANAGER:RegisterForEvent(Shared.EYE_EVENT_NAME .. "DigStart", EVENT_ANTIQUITY_DIGGING_READY_TO_PLAY, function()
            eye.digging = true
            AR:RefreshEye()
        end)
    end
    if EVENT_ANTIQUITY_DIGGING_EXIT_RESPONSE then
        EVENT_MANAGER:RegisterForEvent(Shared.EYE_EVENT_NAME .. "DigEnd", EVENT_ANTIQUITY_DIGGING_EXIT_RESPONSE, function()
            eye.digging = false
            AR:RefreshEye()
        end)
    end
    if COLLECTIONS_BOOK_SINGLETON and COLLECTIONS_BOOK_SINGLETON.RegisterCallback then
        COLLECTIONS_BOOK_SINGLETON:RegisterCallback("OnUpdateCooldowns", Try)
    end
end
