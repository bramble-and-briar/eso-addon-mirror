GoldNation.Guild = {}

local EVENT_NAMESPACE = "GoldNationGuild"
local guildNames = {}
local pendingBankStackGuildId
local activeBankStackJob
local readyGuildBankId

local BANK_STACK_UPDATE_DELAY_MS = 150
local BANK_STACK_TIMEOUT_MS = 5000

local function HasBankModifyPermission(guildId)
    return guildId
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_DEPOSIT)
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_WITHDRAW)
        or false
end

local function CallGameAction(functionName, ...)
    if IsProtectedFunction(functionName) then
        CallSecureProtected(functionName, ...)
    else
        _G[functionName](...)
    end
end

local function BuildBankStackPlan()
    local groupsByKey = {}
    local groups = {}
    local plan = {}
    local freeSlotsBefore = GetNumBagFreeSlots(BAG_GUILDBANK)

    for slotIndex = 0, GetBagSize(BAG_GUILDBANK) - 1 do
        local itemLink = GetItemLink(BAG_GUILDBANK, slotIndex)
        if itemLink and itemLink ~= "" and IsItemLinkStackable(itemLink) then
            local stackCount, maxStack = GetSlotStackSize(BAG_GUILDBANK, slotIndex)
            if stackCount and maxStack and stackCount > 0 and stackCount < maxStack then
                local groupKey = itemLink .. "\31" .. tostring(maxStack)
                local group = groupsByKey[groupKey]
                if not group then
                    group = {
                        itemLink = itemLink,
                        maxStack = maxStack,
                        slots = {},
                    }
                    groupsByKey[groupKey] = group
                    groups[#groups + 1] = group
                end

                group.slots[#group.slots + 1] = {
                    slotIndex = slotIndex,
                    stackCount = stackCount,
                }
            end
        end
    end

    local slotsFreed = 0
    for _, group in ipairs(groups) do
        local totalCount = 0
        for _, slot in ipairs(group.slots) do
            totalCount = totalCount + slot.stackCount
        end

        local targetSlotCount = math.ceil(totalCount / group.maxStack)
        slotsFreed = slotsFreed + #group.slots - targetSlotCount

        local targetCounts = {}
        for targetIndex = 1, targetSlotCount do
            targetCounts[targetIndex] = group.slots[targetIndex].stackCount
        end

        for sourceIndex = targetSlotCount + 1, #group.slots do
            local sourceSlot = group.slots[sourceIndex]
            local sourceRemaining = sourceSlot.stackCount

            for targetIndex = 1, targetSlotCount do
                local targetSlot = group.slots[targetIndex]
                local targetSpace = group.maxStack - targetCounts[targetIndex]
                local moveCount = math.min(sourceRemaining, targetSpace)
                if moveCount > 0 then
                    plan[#plan + 1] = {
                        itemLink = group.itemLink,
                        sourceSlot = sourceSlot.slotIndex,
                        targetSlot = targetSlot.slotIndex,
                        sourceCountBefore = sourceRemaining,
                        targetCountBefore = targetCounts[targetIndex],
                        moveCount = moveCount,
                    }
                    sourceRemaining = sourceRemaining - moveCount
                    targetCounts[targetIndex] = targetCounts[targetIndex] + moveCount
                    if sourceRemaining == 0 then
                        break
                    end
                end
            end
        end
    end

    local freeSlotsAfter = math.min(
        GetBagSize(BAG_GUILDBANK),
        freeSlotsBefore + slotsFreed
    )
    return plan, freeSlotsBefore, freeSlotsAfter
end

local function GetBankSlotStackCount(slotIndex)
    return select(1, GetSlotStackSize(BAG_GUILDBANK, slotIndex)) or 0
end

local function IsBankStackMoveComplete(move)
    local sourceCount = GetBankSlotStackCount(move.sourceSlot)
    local targetCount = GetBankSlotStackCount(move.targetSlot)
    local targetItemLink = GetItemLink(BAG_GUILDBANK, move.targetSlot)

    return sourceCount == move.sourceCountBefore - move.moveCount
        and targetCount == move.targetCountBefore + move.moveCount
        and targetItemLink == move.itemLink
end

local function DebugBankStack(message)
    if savedVariables.GN_DebugMode then
        GoldNation.DeliverMessage(message, "info")
    end
end

local ProcessNextBankStackMove

local function FinishBankStacking(job, errorMessage)
    if activeBankStackJob ~= job then
        return
    end

    activeBankStackJob = nil
    local freeSlotsAfter
    if IsGuildBankOpen() and GetSelectedGuildBankId() == job.guildId then
        freeSlotsAfter = GetNumBagFreeSlots(BAG_GUILDBANK)
    end

    if errorMessage then
        GoldNation.DeliverMessage(
            string.format("Guild bank stacking stopped after %d edits: %s", job.completed, errorMessage),
            "error"
        )
    else
        GoldNation.DeliverMessage(
            string.format(
                "Stack Banked Items complete: %d edits; free slots %d -> %d.",
                job.completed,
                job.freeSlotsBefore,
                freeSlotsAfter or job.projectedFreeSlots
            ),
            "success"
        )
    end

    DebugBankStack(string.format(
        "Guild bank cleanup: %d/%d edits; free slots %d -> %s (projected %d).",
        job.completed,
        #job.plan,
        job.freeSlotsBefore,
        tostring(freeSlotsAfter or "unavailable"),
        job.projectedFreeSlots
    ))
end

local function CompleteBankStackMove(job, move)
    if activeBankStackJob ~= job or job.currentMove ~= move or not job.waitingForUpdate then
        return
    end
    if not IsBankStackMoveComplete(move) then
        return
    end

    job.currentMove = nil
    job.waitingForUpdate = false
    job.confirmationQueued = false
    job.completed = job.completed + 1
    job.nextMove = job.nextMove + 1
    zo_callLater(function()
        ProcessNextBankStackMove(job)
    end, BANK_STACK_UPDATE_DELAY_MS)
end

ProcessNextBankStackMove = function(job)
    if activeBankStackJob ~= job then
        return
    end
    if not IsGuildBankOpen() or GetSelectedGuildBankId() ~= job.guildId then
        FinishBankStacking(job, "the selected guild bank was closed or changed.")
        return
    end
    if not HasBankModifyPermission(job.guildId) then
        FinishBankStacking(job, "bank deposit or withdrawal permission is no longer available.")
        return
    end

    local move = job.plan[job.nextMove]
    if not move then
        FinishBankStacking(job)
        return
    end

    local sourceItemLink = GetItemLink(BAG_GUILDBANK, move.sourceSlot)
    local targetItemLink = GetItemLink(BAG_GUILDBANK, move.targetSlot)
    local sourceCount = GetBankSlotStackCount(move.sourceSlot)
    local targetCount = GetBankSlotStackCount(move.targetSlot)
    if sourceItemLink ~= move.itemLink or targetItemLink ~= move.itemLink
        or sourceCount ~= move.sourceCountBefore or targetCount ~= move.targetCountBefore then
        FinishBankStacking(job, "bank contents changed before a planned move could be applied.")
        return
    end

    job.currentMove = move
    job.waitingForUpdate = true
    CallGameAction(
        "RequestMoveItem",
        BAG_GUILDBANK,
        move.sourceSlot,
        BAG_GUILDBANK,
        move.targetSlot,
        move.moveCount
    )

    zo_callLater(function()
        if activeBankStackJob == job and job.currentMove == move then
            if IsBankStackMoveComplete(move) then
                CompleteBankStackMove(job, move)
            else
                FinishBankStacking(job, "the bank did not confirm a stack move.")
            end
        end
    end, BANK_STACK_TIMEOUT_MS)
end

local function StartBankStacking(guildId)
    if activeBankStackJob then
        GoldNation.DeliverMessage("Guild bank stacking is already in progress.", "error")
        return
    end
    if not IsGuildBankOpen() or GetSelectedGuildBankId() ~= guildId then
        GoldNation.DeliverMessage("The selected guild bank is no longer open; stacking was not started.", "error")
        return
    end
    if not HasBankModifyPermission(guildId) then
        GoldNation.DeliverMessage("Guild bank stacking requires deposit and withdrawal permissions.", "error")
        return
    end

    local plan, freeSlotsBefore, projectedFreeSlots = BuildBankStackPlan()
    DebugBankStack(string.format(
        "Guild bank stack plan: %d edits possible; free slots %d -> %d.",
        #plan,
        freeSlotsBefore,
        projectedFreeSlots
    ))

    if #plan == 0 then
        GoldNation.DeliverMessage(
            string.format("No stackable bank items can be combined; %d free slots available.", freeSlotsBefore),
            "info"
        )
        return
    end

    activeBankStackJob = {
        guildId = guildId,
        plan = plan,
        nextMove = 1,
        completed = 0,
        freeSlotsBefore = freeSlotsBefore,
        projectedFreeSlots = projectedFreeSlots,
    }
    ProcessNextBankStackMove(activeBankStackJob)
end

local function OnGuildBankItemsReady()
    readyGuildBankId = GetSelectedGuildBankId()
    if pendingBankStackGuildId and readyGuildBankId == pendingBankStackGuildId then
        local guildId = pendingBankStackGuildId
        pendingBankStackGuildId = nil
        zo_callLater(function()
            StartBankStacking(guildId)
        end, 0)
    end
end

local function OnGuildBankSlotUpdated(_, slotIndex, updatedByLocalPlayer)
    local job = activeBankStackJob
    local move = job and job.currentMove
    if not move or not job.waitingForUpdate or not updatedByLocalPlayer
        or (slotIndex ~= move.sourceSlot and slotIndex ~= move.targetSlot)
        or job.confirmationQueued then
        return
    end

    job.confirmationQueued = true
    zo_callLater(function()
        if activeBankStackJob == job and job.currentMove == move then
            job.confirmationQueued = false
            CompleteBankStackMove(job, move)
        end
    end, BANK_STACK_UPDATE_DELAY_MS)
end

local function OnGuildBankClosed()
    readyGuildBankId = nil
    if activeBankStackJob then
        FinishBankStacking(activeBankStackJob, "the guild bank was closed.")
    end
end

local function GetGuildIdByName(guildName)
    for guildIndex = 1, GetNumGuilds() do
        local guildId = GetGuildId(guildIndex)
        if GetGuildName(guildId) == guildName then
            return guildId
        end
    end
end

local function HasAnyPermission(guildId, permissions)
    for _, permission in ipairs(permissions) do
        if DoesPlayerHaveGuildPermission(guildId, permission) then
            return true
        end
    end
    return false
end

function GoldNation.Guild.GetGuildNames()
    return guildNames
end

function GoldNation.Guild.GetSelectedGuildName()
    return savedVariables.GN_SelectedGuildName
end

function GoldNation.Guild.GetSelectedGuildId()
    return GetGuildIdByName(savedVariables.GN_SelectedGuildName)
end

function GoldNation.Guild.QueueBankStacking()
    local guildId = GoldNation.Guild.GetSelectedGuildId()
    if not HasBankModifyPermission(guildId) then
        GoldNation.DeliverMessage("Guild bank stacking requires deposit and withdrawal permissions.", "error")
        return
    end
    if activeBankStackJob then
        GoldNation.DeliverMessage("Guild bank stacking is already in progress.", "error")
        return
    end

    local guildName = GetGuildName(guildId)
    if readyGuildBankId == guildId and IsGuildBankOpen()
        and GetSelectedGuildBankId() == guildId then
        GoldNation.DeliverMessage("Stacking " .. guildName .. " bank items.", "info")
        zo_callLater(function()
            StartBankStacking(guildId)
        end, 0)
    else
        pendingBankStackGuildId = guildId
        GoldNation.DeliverMessage(
            "Stacking queued for " .. guildName .. ". Open that guild bank to run it.",
            "info"
        )
    end
end

function GoldNation.Guild.CanModifySelectedGuildBank()
    return HasBankModifyPermission(GoldNation.Guild.GetSelectedGuildId())
end

function GoldNation.Guild.SetSelectedGuildName(guildName)
    if type(guildName) ~= "string" then
        return
    end

    if guildName ~= "" and not GetGuildIdByName(guildName) then
        return
    end

    savedVariables.GN_SelectedGuildName = guildName
    if GoldNation.Menu and GoldNation.Menu.RefreshGuildPermissions then
        GoldNation.Menu.RefreshGuildPermissions()
    end
end

function GoldNation.Guild.GetSelectedGuildPermissions()
    local guildId = GetGuildIdByName(savedVariables.GN_SelectedGuildName)
    if not guildId then
        return {
            bank = false,
            mail = false,
            store = false,
            manageUsers = false,
        }
    end

    return {
        bank = HasAnyPermission(guildId, {
            GUILD_PERMISSION_BANK_DEPOSIT,
            GUILD_PERMISSION_BANK_WITHDRAW,
            GUILD_PERMISSION_BANK_WITHDRAW_GOLD,
            GUILD_PERMISSION_BANK_VIEW_GOLD,
        }),
        mail = DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_SEND_DELETE_GUILD_MAILER),
        store = HasAnyPermission(guildId, {
            GUILD_PERMISSION_STORE_SELL,
            GUILD_PERMISSION_GUILD_KIOSK_BID,
        }),
        manageUsers = HasAnyPermission(guildId, {
            GUILD_PERMISSION_MANAGE_APPLICATIONS,
            GUILD_PERMISSION_INVITE,
            GUILD_PERMISSION_PROMOTE,
            GUILD_PERMISSION_REMOVE,
            GUILD_PERMISSION_DEMOTE,
            GUILD_PERMISSION_PERMISSION_EDIT,
        }),
    }
end

local function RefreshGuilds()
    guildNames = {}
    for guildIndex = 1, GetNumGuilds() do
        local guildId = GetGuildId(guildIndex)
        guildNames[#guildNames + 1] = GetGuildName(guildId)
    end
    table.sort(guildNames)

    local selectedGuildName = savedVariables.GN_SelectedGuildName
    if selectedGuildName ~= "" and not GetGuildIdByName(selectedGuildName) then
        selectedGuildName = ""
    end
    if selectedGuildName == "" and #guildNames > 0 then
        selectedGuildName = guildNames[1]
    end
    savedVariables.GN_SelectedGuildName = selectedGuildName

    if GoldNation.Menu and GoldNation.Menu.RefreshGuildControls then
        GoldNation.Menu.RefreshGuildControls(guildNames)
    end
end

local function OnGuildMembershipChanged()
    zo_callLater(RefreshGuilds, 0)
end

function GoldNation.Guild.Initialize()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_SELF_JOINED_GUILD, OnGuildMembershipChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_SELF_LEFT_GUILD, OnGuildMembershipChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_OPEN_GUILD_BANK, function()
        readyGuildBankId = nil
    end)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_CLOSE_GUILD_BANK, OnGuildBankClosed)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_BANK_SELECTED, function()
        readyGuildBankId = nil
    end)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_BANK_DESELECTED, function()
        readyGuildBankId = nil
    end)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_BANK_ITEMS_READY, OnGuildBankItemsReady)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_BANK_ITEM_ADDED, OnGuildBankSlotUpdated)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_BANK_ITEM_REMOVED, OnGuildBankSlotUpdated)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_GUILD_BANK_UPDATED_QUANTITY, OnGuildBankSlotUpdated)
    RefreshGuilds()
end
