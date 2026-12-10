local ADDON = "GeurtsWoodlandHUD"
local NAME = "GeurtsWoodlandHeavyAttack"
local trace = GeurtsESOBeast.log.For("HUD", "HeavyAttack")
local HEAVY_ATTACK_SLOT = 2
local ATLAS_COLUMNS = 8
local LAST_FRAME = ATLAS_COLUMNS * ATLAS_COLUMNS - 1
local COMPLETION_HOLD_MS = 150
local FINISH_TOLERANCE_MS = 100

local hitResults = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
    [ACTION_RESULT_DAMAGE_SHIELDED] = true,
    [ACTION_RESULT_DODGED] = true,
    [ACTION_RESULT_MISS] = true,
    [ACTION_RESULT_IMMUNE] = true,
}

local function Initialize(reticle)
    local ring = WINDOW_MANAGER:CreateControl(NAME .. "Ring", reticle, CT_TEXTURE)
    ring:SetAnchor(CENTER, ZO_ReticleContainerReticle, CENTER)
    ring:SetDimensions(56, 56)
    ring:SetDrawLayer(DL_OVERLAY)
    ring:SetTexture("/GeurtsWoodlandHUD/HeavyAttackRing.dds")
    ring:SetHidden(true)

    local attackId, chargeStart, chargeEnd, hideAt, lastFrame
    local channeled
    local worldSuspended, jumpPending = false, false

    local function ShowFrame(frame)
        if lastFrame == frame then return end
        lastFrame = frame
        local column = frame % ATLAS_COLUMNS
        local row = math.floor(frame / ATLAS_COLUMNS)
        ring:SetTextureCoords(column / ATLAS_COLUMNS, (column + 1) / ATLAS_COLUMNS,
            row / ATLAS_COLUMNS, (row + 1) / ATLAS_COLUMNS)
    end

    local function HideRing()
        if not attackId and not hideAt then return end
        attackId, hideAt = nil, nil
        ring:SetHidden(true)
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end

    local function CompleteCharge(now)
        attackId = nil
        hideAt = now + COMPLETION_HOLD_MS
        ShowFrame(LAST_FRAME)
    end

    local function CanShowRing()
        return not reticle:IsControlHidden()
            and IsGameCameraActive() and not IsGameCameraUIModeActive() and not IsBlockActive()
    end

    local function CanReadWorld()
        return not worldSuspended and IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
    end

    local function UpdateRing()
        local now = GetFrameTimeMilliseconds()
        if not CanReadWorld() or not CanShowRing() or (hideAt and now >= hideAt) then
            HideRing()
        elseif attackId then
            if now >= chargeEnd then
                CompleteCharge(now)
            else
                ShowFrame(math.floor(LAST_FRAME * (now - chargeStart) / (chargeEnd - chargeStart)))
            end
        end
    end

    local function OnCombatEvent(_, result, isError, _, _, slotType, _, _, _, _, _, _, _, _, _, _, abilityId)
        local now = GetFrameTimeMilliseconds()
        if result == ACTION_RESULT_BEGIN or result == ACTION_RESULT_BEGIN_CHANNEL then
            if isError or slotType ~= ACTION_SLOT_TYPE_HEAVY_ATTACK or abilityId == attackId then return end
            if not CanReadWorld() then
                trace.Sample("charge-start-skipped", "reason", "world-transition")
                return
            end
            if not CanShowRing() or abilityId ~= GetSlotBoundId(HEAVY_ATTACK_SLOT) then return end

            local isChanneled, duration = GetAbilityCastInfo(abilityId)
            if not duration or duration <= 0 then return end

            EVENT_MANAGER:UnregisterForUpdate(NAME)
            attackId, chargeStart, chargeEnd = abilityId, now, now + duration
            channeled, hideAt = isChanneled or result == ACTION_RESULT_BEGIN_CHANNEL, nil
            ShowFrame(0)
            ring:SetHidden(false)
            EVENT_MANAGER:RegisterForUpdate(NAME, 0, UpdateRing)
        elseif attackId and abilityId == attackId then
            if isError or result == ACTION_RESULT_INTERRUPT then
                HideRing()
            elseif hitResults[result] then
                if now >= chargeEnd - FINISH_TOLERANCE_MS then
                    CompleteCharge(now)
                elseif not channeled and now > chargeStart then
                    HideRing()
                end
            end
        end
    end

    local source = NAME .. "Outgoing"
    EVENT_MANAGER:RegisterForEvent(source, EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:AddFilterForEvent(source, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)

    local incoming = NAME .. "Interrupt"
    EVENT_MANAGER:RegisterForEvent(incoming, EVENT_COMBAT_EVENT, HideRing)
    EVENT_MANAGER:AddFilterForEvent(incoming, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EVENT_MANAGER:AddFilterForEvent(incoming, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_INTERRUPT)

    -- The heavy slot can reset when the player releases early, even with no hit event.
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_UPDATE_COOLDOWNS, function()
        if not attackId then return end
        if not CanReadWorld() then
            HideRing()
            return
        end
        local now = GetFrameTimeMilliseconds()
        if now <= chargeStart or now >= chargeEnd - FINISH_TOLERANCE_MS then return end

        local remaining, duration, global = GetSlotCooldownInfo(HEAVY_ATTACK_SLOT)
        local skillRemaining, _, skillGlobal = GetSlotCooldownInfo(ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1)
        if (not global and remaining == duration) or (skillGlobal and skillRemaining > 0) then
            HideRing()
        end
    end)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, HideRing)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEAD, HideRing)
    local function Suspend(reason)
        worldSuspended = true
        if attackId or hideAt then trace.Event("charge-canceled", "reason", reason) end
        HideRing()
    end

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PREPARE_FOR_JUMP, function()
        jumpPending = true
        Suspend("prepare-for-jump")
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        Suspend("player-deactivated")
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_DISCONNECTED_FROM_SERVER, function()
        jumpPending = false
        Suspend("server-disconnected")
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_JUMP_FAILED, function()
        if jumpPending then worldSuspended, jumpPending = false, false end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        worldSuspended, jumpPending = false, false
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    if ZO_ReticleContainer and ZO_ReticleContainerReticle then
        Initialize(ZO_ReticleContainer)
    end
end)
