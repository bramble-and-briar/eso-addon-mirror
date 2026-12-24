local initialized = false
local inStation = false

local IDLE_UPDATE_NAME      = "LeoTrainer_WaitStationIdle"
local IDLE_EVENT_NS         = "LeoTrainer_IdleGuard"
local IDLE_POLL_MS          = 100
local IDLE_DELAY_MS         = 350
local EXTRACT_IDLE_DELAY_MS = 850
local PA_BETWEEN_ITEMS_MS   = 2800 -- exceeds PAWorkerRefine's 2000 ms double-check timer
local PA_SETTLE_DELAY_MS    = 150
local ANIM_WAIT_CAP_MS      = 5000
local CLOSE_BLOCK_MS        = 50
local PA_CLOSE_BLOCK_MS     = 150

local waitingForIdle        = false
local runningAutoWork       = false
local blockCloseUntilMs     = 0
local blockedAutoClose      = false
local closeHookInstalled    = false
local craftingAnimActive    = false
local sawCraftActivity      = false
local sawExtractionActivity = false
local paCloseReceived       = false
local paCloseAtMs           = 0
local lastActivityMs        = 0
local lastObservedMode      = nil
local animWaitStartMs       = nil

local function getCurrentStationMode()
    local station = GetCraftingInteractionType()
    if station == CRAFTING_TYPE_ENCHANTING then
        return ENCHANTING and ENCHANTING.enchantingMode or nil
    end
    return SMITHING and SMITHING.mode or nil
end

local function isExtractionModeActive()
    local station = GetCraftingInteractionType()
    if station == CRAFTING_TYPE_ENCHANTING then
        return ENCHANTING and ENCHANTING.enchantingMode == ENCHANTING_MODE_EXTRACTION
    end
    return SMITHING and (SMITHING.mode == SMITHING_MODE_DECONSTRUCTION or SMITHING.mode == SMITHING_MODE_REFINEMENT)
end

local function isCraftingAnimationActive()
    if craftingAnimActive then
        return true
    end
    if ZO_CraftingUtils_IsPerformingCraftProcess and ZO_CraftingUtils_IsPerformingCraftProcess() then
        return true
    end
    return false
end

local function armAutoCloseBlock(windowMs)
    if not inStation or (not waitingForIdle and not runningAutoWork) then return end
    local target = GetGameTimeMilliseconds() + (windowMs or CLOSE_BLOCK_MS)
    if target > blockCloseUntilMs then
        blockCloseUntilMs = target
    end
end

local function onPAStationClose()
    if not inStation or (not waitingForIdle and not runningAutoWork) then return end
    paCloseReceived = true
    paCloseAtMs = GetGameTimeMilliseconds()
    if isExtractionModeActive() then
        sawExtractionActivity = true
    end
    armAutoCloseBlock(PA_CLOSE_BLOCK_MS)
    LeoTrainer.debug("PA signaled station close")
end

local function onCraftingAnimationsStarted()
    craftingAnimActive = true
    if inStation and waitingForIdle then
        sawCraftActivity = true
        if isExtractionModeActive() then
            sawExtractionActivity = true
        end
        lastActivityMs = GetGameTimeMilliseconds()
    end
end

local function onCraftingAnimationsStopped()
    craftingAnimActive = false
    animWaitStartMs = nil
    if inStation and waitingForIdle then
        sawCraftActivity = true
        if isExtractionModeActive() then
            sawExtractionActivity = true
        end
        lastActivityMs = GetGameTimeMilliseconds()
    end
end

local function installAutoCloseGuard()
    if closeHookInstalled then return end
    closeHookInstalled = true

    CALLBACK_MANAGER:RegisterCallback("PersonalAssistant_AutomaticCraftingStationClose", onPAStationClose)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", onCraftingAnimationsStarted)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", onCraftingAnimationsStopped)

    ZO_PreHook(SCENE_MANAGER, "ShowBaseScene", function()
        if not inStation then return false end
        if not waitingForIdle and not runningAutoWork then return false end
        if GetGameTimeMilliseconds() <= blockCloseUntilMs then
            blockedAutoClose = true
            LeoTrainer.debug("Blocked programmatic ShowBaseScene")
            return true
        end
        return false
    end)
end

local function clearIdleGuard()
    EVENT_MANAGER:UnregisterForUpdate(IDLE_UPDATE_NAME)
    EVENT_MANAGER:UnregisterForEvent(IDLE_EVENT_NS, EVENT_CRAFT_STARTED)
    EVENT_MANAGER:UnregisterForEvent(IDLE_EVENT_NS, EVENT_CRAFT_COMPLETED)
    waitingForIdle = false
    animWaitStartMs = nil
end

local function resetIdleState()
    sawCraftActivity = false
    sawExtractionActivity = isExtractionModeActive()
    paCloseReceived = false
    paCloseAtMs = 0
    lastActivityMs = GetGameTimeMilliseconds()
    lastObservedMode = getCurrentStationMode()
    animWaitStartMs = nil
end

local function hasAutoWork(craftSkill)
    local s = LeoTrainer.settings
    if not s then return false end

    if s.research and s.research.auto and LeoTrainer.research.HasAutoWork and LeoTrainer.research.HasAutoWork(craftSkill) then
        return true
    end

    if s.deconstruct and s.deconstruct.auto and LeoTrainer.deconstruct.queue then
        if #LeoTrainer.deconstruct.queue > 0 and LeoTrainer.deconstruct.ShouldDeconstruct(craftSkill) then
            return true
        end
    end

    if s.craft and s.craft.auto and LeoTrainer.craft.HasAutoWork and LeoTrainer.craft.HasAutoWork(craftSkill) then
        return true
    end

    return false
end

local function startLeoTrainerStages(craftSkill)
    clearIdleGuard()
    if not inStation then return end

    LeoTrainer.debug(string.format("StartStages: sawCraft=%s sawExtract=%s paClose=%s blocked=%s quietMs=%d mode=%s",
        tostring(sawCraftActivity), tostring(sawExtractionActivity), tostring(paCloseReceived),
        tostring(blockedAutoClose), GetGameTimeMilliseconds() - lastActivityMs, tostring(getCurrentStationMode())))

    if LeoTrainer.research and LeoTrainer.research.queue then
        LeoTrainer.research.queue = {}
    end
    if LeoTrainer.deconstruct and LeoTrainer.deconstruct.queue then
        LeoTrainer.deconstruct.queue = {}
    end
    LeoTrainer.ScanBags(craftSkill, true)

    if not hasAutoWork(craftSkill) then
        if blockedAutoClose then
            blockedAutoClose = false
            SCENE_MANAGER:ShowBaseScene()
        else
            if LeoTrainer.research.UpdateKeybind then
                LeoTrainer.research.UpdateKeybind(craftSkill)
            end
            if LeoTrainer.deconstruct.UpdateKeybind then
                LeoTrainer.deconstruct.UpdateKeybind(craftSkill)
            end
        end
        return
    end

    runningAutoWork = true
    LeoTrainer.stage = LeoTrainer.STAGE.RESEARCH
    LeoTrainer.continueAtStation(craftSkill)
end

local function scheduleIdleCheck(craftSkill)
    EVENT_MANAGER:UnregisterForUpdate(IDLE_UPDATE_NAME)
    EVENT_MANAGER:RegisterForUpdate(IDLE_UPDATE_NAME, IDLE_POLL_MS, function()
        if not inStation or not waitingForIdle then
            clearIdleGuard()
            return
        end

        local now = GetGameTimeMilliseconds()
        local currentMode = getCurrentStationMode()
        if lastObservedMode == nil and currentMode ~= nil then
            lastObservedMode = currentMode
        elseif currentMode ~= nil and currentMode ~= lastObservedMode then
            lastObservedMode = currentMode
            sawCraftActivity = true
            lastActivityMs = now
        end

        if isExtractionModeActive() then
            sawExtractionActivity = true
        end

        if IsPerformingCraftProcess() then
            sawCraftActivity = true
            lastActivityMs = now
            animWaitStartMs = nil
            return
        end

        if isCraftingAnimationActive() then
            sawCraftActivity = true
            lastActivityMs = now
            animWaitStartMs = animWaitStartMs or now
            if (now - animWaitStartMs) < ANIM_WAIT_CAP_MS then
                return
            end
            craftingAnimActive = false
        else
            animWaitStartMs = nil
        end

        local requiredQuietMs
        if paCloseReceived then
            requiredQuietMs = sawExtractionActivity and EXTRACT_IDLE_DELAY_MS or PA_SETTLE_DELAY_MS
            if (now - paCloseAtMs) < PA_SETTLE_DELAY_MS then
                return
            end
        elseif sawCraftActivity then
            requiredQuietMs = PA_BETWEEN_ITEMS_MS
        elseif sawExtractionActivity then
            requiredQuietMs = EXTRACT_IDLE_DELAY_MS
        else
            requiredQuietMs = IDLE_DELAY_MS
        end

        if (now - lastActivityMs) < requiredQuietMs then
            return
        end

        startLeoTrainerStages(craftSkill)
    end)
end

function LeoTrainer.GetItemUniqueIdString(bagId, slotIndex)
    if not bagId or not slotIndex then return nil end
    local id64 = GetItemUniqueId(bagId, slotIndex)
    if not id64 or id64 == 0 then return nil end
    return Id64ToString(id64)
end

function LeoTrainer.GetCharIdFromName(name)
    if not name or name == "" or name == "Anyone" then return nil end
    local targetName = zo_strformat("<<1>>", name)
    for i = 1, GetNumCharacters() do
        local rawName, _, _, _, _, _, charId = GetCharacterInfo(i)
        if charId and charId ~= "" then
            if zo_strformat("<<1>>", rawName) == targetName then
                return charId
            end
        end
    end
    return nil
end

function LeoTrainer.GetCurrentCharacterKey()
    local charId = GetCurrentCharacterId and GetCurrentCharacterId()
    if charId and charId ~= "" then
        return charId
    end
    local playerName = GetUnitName("player")
    if playerName and playerName ~= "" then
        return zo_strformat("<<1>>", playerName)
    end
    return nil
end

function LeoTrainer.GetCharacterId(char)
    if not char then
        return LeoTrainer.GetCurrentCharacterKey()
    end
    if char.bio then
        if char.bio.id and char.bio.id ~= "" then
            return char.bio.id
        end
        if char.bio.name and char.bio.name ~= "" then
            local resolvedId = LeoTrainer.GetCharIdFromName(char.bio.name)
            if resolvedId then
                return resolvedId
            end
            return zo_strformat("<<1>>", char.bio.name)
        end
    end
    return nil
end

function LeoTrainer.IsSameCharacter(keyA, keyB)
    if not keyA or not keyB then return false end
    if tostring(keyA) == tostring(keyB) then return true end
    local normA = LeoTrainer.GetCharIdFromName(keyA) or tostring(keyA)
    local normB = LeoTrainer.GetCharIdFromName(keyB) or tostring(keyB)
    return normA == normB
end

function LeoTrainer.GetCharNameById(charId)
    if not charId or charId == "" or charId == "Anyone" then return charId end
    local char = LeoAltholic.GetCharById and LeoAltholic.GetCharById(charId)
    if char and char.bio and char.bio.name then
        return char.bio.name
    end
    if LeoAltholic.ExportCharacters then
        for _, c in pairs(LeoAltholic.ExportCharacters()) do
            if LeoTrainer.GetCharacterId(c) == charId and c.bio and c.bio.name then
                return c.bio.name
            end
        end
    end
    for i = 1, GetNumCharacters() do
        local rawName, _, _, _, _, _, id = GetCharacterInfo(i)
        local cleanName = rawName and zo_strformat("<<1>>", rawName)
        if id == charId or cleanName == charId then
            return cleanName
        end
    end
    return charId
end

function LeoTrainer.PruneReservations()
    if not LeoTrainer.data or not LeoTrainer.data.reservations then return end

    local inBackpack = {}
    local inBank = {}
    local bankBags = { BAG_BANK }
    if IsESOPlusSubscriber() then
        table.insert(bankBags, BAG_SUBSCRIBER_BANK)
    end

    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slotIndex) ~= 0 then
            local uid = LeoTrainer.GetItemUniqueIdString(BAG_BACKPACK, slotIndex)
            if uid then inBackpack[uid] = true end
        end
    end

    for _, bagId in ipairs(bankBags) do
        for slotIndex = 0, GetBagSize(bagId) - 1 do
            if GetItemId(bagId, slotIndex) ~= 0 then
                local uid = LeoTrainer.GetItemUniqueIdString(bagId, slotIndex)
                if uid then inBank[uid] = true end
            end
        end
    end

    local myId = LeoTrainer.GetCurrentCharacterKey()
    local toRemove = {}

    for uid, res in pairs(LeoTrainer.data.reservations) do
        if inBank[uid] then
            res.inBank = true
        end

        local missingFromBank = res.inBank and not inBank[uid] and not inBackpack[uid]
        local missingFromCrafter = LeoTrainer.IsSameCharacter(res.craftedBy, myId) and not inBackpack[uid] and not inBank[uid]

        if missingFromBank or missingFromCrafter then
            table.insert(toRemove, uid)
        elseif res.trainee and res.trainee ~= "Anyone" then
            local traineeChar = LeoAltholic.GetCharById and LeoAltholic.GetCharById(res.trainee)
            if not traineeChar and LeoAltholic.ExportCharacters then
                for _, c in pairs(LeoAltholic.ExportCharacters()) do
                    if LeoTrainer.IsSameCharacter(LeoTrainer.GetCharacterId(c), res.trainee) then
                        traineeChar = c
                        break
                    end
                end
            end
            if traineeChar and LeoTrainer.IsTraitKnownOrFinished(traineeChar, res.craft, res.line, res.trait) then
                res.trainee = "Anyone"
            end
        end
    end

    for _, uid in ipairs(toRemove) do
        LeoTrainer.data.reservations[uid] = nil
    end
end

function LeoTrainer.IsInUsableStation()
    local station = GetCraftingInteractionType()

    return station == CRAFTING_TYPE_BLACKSMITHING or
        station == CRAFTING_TYPE_WOODWORKING or
        station == CRAFTING_TYPE_CLOTHIER or
        station == CRAFTING_TYPE_JEWELRYCRAFTING or
        station == CRAFTING_TYPE_ENCHANTING
end

function LeoTrainer.LLC_Completed(event, station, result)
    if event == LLC_NO_FURTHER_CRAFT_POSSIBLE then
        LeoTrainer.debug("Nothing more to craft at this station.")
        if runningAutoWork and LeoTrainer.stage == LeoTrainer.STAGE.CRAFT then
            LeoTrainer.nextStage(true)
        end
        return
    end

    if event ~= LLC_CRAFT_SUCCESS then return end

    if not result or result.Requester ~= LeoTrainer.name then return end

    local queueData = LeoTrainer.data.craftQueue[result.reference]
    if queueData then
        queueData.crafted = true
        local uid = LeoTrainer.GetItemUniqueIdString(result.bag, result.slot)
        if uid then
            LeoTrainer.data.reservations = LeoTrainer.data.reservations or {}
            LeoTrainer.data.reservations[uid] = {
                trainee = queueData.trainee or "Anyone",
                craftedBy = LeoTrainer.GetCurrentCharacterKey(),
                craft = queueData.craft,
                line = queueData.line,
                trait = queueData.trait,
                inBank = false,
            }
        end
    end
    LeoTrainer.ui.queueScroll:RefreshData()

    LeoTrainer.craft.MarkItem(result.bag, result.slot)

    if LeoTrainer.craft.StillHaveCraftToDo(station) then return end

    LeoTrainer.debug("All crafts done at this station.")
    if runningAutoWork and LeoTrainer.stage == LeoTrainer.STAGE.CRAFT then
        LeoTrainer.nextStage(true)
    end
end

function LeoTrainer.nextStage(moreDelay)
    local craftSkill = GetCraftingInteractionType()
    if not inStation or not runningAutoWork or craftSkill <= 0 then
        LeoTrainer.stage = LeoTrainer.STAGE.START
        return
    end
    local prevStage = LeoTrainer.stage
    LeoTrainer.stage = LeoTrainer.stage + 1
    if LeoTrainer.stage > LeoTrainer.STAGE.DONE then
        LeoTrainer.stage = LeoTrainer.STAGE.START
    end
    local delay = 10
    if moreDelay then
        delay = (prevStage == LeoTrainer.STAGE.DECONSTRUCT) and EXTRACT_IDLE_DELAY_MS or 200
    end
    zo_callLater(function() LeoTrainer.continueAtStation(craftSkill) end, delay)
end

function LeoTrainer.onAutoWorkComplete(animWaitStarted, isRetry)
    local now = GetGameTimeMilliseconds()
    if not isRetry then
        LeoTrainer.debug(string.format("AutoWorkComplete: inStation=%s blocked=%s autoExit=%s",
            tostring(inStation), tostring(blockedAutoClose), tostring(LeoTrainer.settings.autoExit)))
    end

    if not inStation or (not blockedAutoClose and not LeoTrainer.settings.autoExit) then
        runningAutoWork = false
        blockCloseUntilMs = 0
        if not inStation then
            blockedAutoClose = false
        end
        LeoTrainer.stage = LeoTrainer.STAGE.START
        return
    end

    if IsPerformingCraftProcess() then
        zo_callLater(function() LeoTrainer.onAutoWorkComplete(nil, true) end, IDLE_POLL_MS)
        return
    end

    if isCraftingAnimationActive() then
        local startedAt = animWaitStarted or now
        if (now - startedAt) < ANIM_WAIT_CAP_MS then
            zo_callLater(function() LeoTrainer.onAutoWorkComplete(startedAt, true) end, IDLE_POLL_MS)
            return
        end
        craftingAnimActive = false
    end

    runningAutoWork = false
    blockCloseUntilMs = 0
    blockedAutoClose = false
    LeoTrainer.stage = LeoTrainer.STAGE.START
    SCENE_MANAGER:ShowBaseScene()
end

function LeoTrainer.continueAtStation(craftSkill, animWaitStarted)
    if not inStation or not runningAutoWork then return end

    local now = GetGameTimeMilliseconds()
    if IsPerformingCraftProcess() then
        zo_callLater(function() LeoTrainer.continueAtStation(craftSkill) end, IDLE_POLL_MS)
        return
    end

    if isCraftingAnimationActive() then
        local startedAt = animWaitStarted or now
        if (now - startedAt) < ANIM_WAIT_CAP_MS then
            zo_callLater(function() LeoTrainer.continueAtStation(craftSkill, startedAt) end, IDLE_POLL_MS)
            return
        end
        craftingAnimActive = false
    end

    if LeoTrainer.stage == LeoTrainer.STAGE.RESEARCH then
        zo_callLater(function()
            if not inStation or not runningAutoWork then return end
            LeoTrainer.research.OnStationEnter(craftSkill)
        end, 10)
        return
    end

    if LeoTrainer.stage == LeoTrainer.STAGE.DECONSTRUCT then
        zo_callLater(function()
            if not inStation or not runningAutoWork then return end
            LeoTrainer.deconstruct.OnStationEnter(craftSkill)
        end, 10)
        return
    end

    if LeoTrainer.stage == LeoTrainer.STAGE.CRAFT then
        zo_callLater(function()
            if not inStation or not runningAutoWork then return end
            LeoTrainer.craft.OnStationEnter(craftSkill)
        end, 10)
        return
    end

    if LeoTrainer.stage == LeoTrainer.STAGE.DONE then
        LeoTrainer.onAutoWorkComplete()
        return
    end
end

function LeoTrainer.stationEnter(craftSkill, sameStation)
    if sameStation and inStation then return end
    if not LeoTrainer.IsInUsableStation() then return end

    clearIdleGuard()
    inStation = true
    runningAutoWork = false
    blockedAutoClose = false
    blockCloseUntilMs = 0
    craftingAnimActive = false
    paCloseReceived = false
    paCloseAtMs = 0
    LeoTrainer.stage = LeoTrainer.STAGE.START

    if LeoTrainer.research and LeoTrainer.research.queue then
        LeoTrainer.research.queue = {}
    end
    if LeoTrainer.deconstruct and LeoTrainer.deconstruct.queue then
        LeoTrainer.deconstruct.queue = {}
    end

    LeoTrainer.ScanBags(craftSkill)
    LeoTrainer.ui.OnStationEnter(craftSkill)

    if not hasAutoWork(craftSkill) then
        if LeoTrainer.research.UpdateKeybind then
            LeoTrainer.research.UpdateKeybind(craftSkill)
        end
        if LeoTrainer.deconstruct.UpdateKeybind then
            LeoTrainer.deconstruct.UpdateKeybind(craftSkill)
        end
        return
    end

    resetIdleState()
    waitingForIdle = true

    EVENT_MANAGER:RegisterForEvent(IDLE_EVENT_NS, EVENT_CRAFT_STARTED, function()
        if not inStation or not waitingForIdle then return end
        sawCraftActivity = true
        if isExtractionModeActive() then
            sawExtractionActivity = true
        end
        lastActivityMs = GetGameTimeMilliseconds()
    end)

    EVENT_MANAGER:RegisterForEvent(IDLE_EVENT_NS, EVENT_CRAFT_COMPLETED, function()
        if not inStation or not waitingForIdle then return end
        sawCraftActivity = true
        if isExtractionModeActive() then
            sawExtractionActivity = true
        end
        lastActivityMs = GetGameTimeMilliseconds()
        armAutoCloseBlock(CLOSE_BLOCK_MS)
    end)

    scheduleIdleCheck(craftSkill)
end

function LeoTrainer.stationExit(_, craftSkill)
    inStation = false
    runningAutoWork = false
    blockedAutoClose = false
    blockCloseUntilMs = 0
    craftingAnimActive = false
    sawCraftActivity = false
    sawExtractionActivity = false
    paCloseReceived = false
    paCloseAtMs = 0
    lastObservedMode = nil
    LeoTrainer.stage = LeoTrainer.STAGE.START
    clearIdleGuard()
    EVENT_MANAGER:UnregisterForEvent(LeoTrainer.name, EVENT_CRAFT_COMPLETED)

    LeoTrainer.ui.OnStationExit(craftSkill)
    LeoTrainer.research.OnStationExit(craftSkill)
    LeoTrainer.deconstruct.OnStationExit(craftSkill)
    LeoTrainer.craft.OnStationExit(craftSkill)
end

local woodworkingWeapons = {
    [WEAPONTYPE_BOW]             = true,
    [WEAPONTYPE_SHIELD]          = true,
    [WEAPONTYPE_FIRE_STAFF]      = true,
    [WEAPONTYPE_FROST_STAFF]     = true,
    [WEAPONTYPE_LIGHTNING_STAFF] = true,
    [WEAPONTYPE_HEALING_STAFF]   = true,
}

function LeoTrainer.CraftToLineSkill(craftSkill)
    local skillType, skillLineIndex = GetCraftingSkillLineIndices(craftSkill)
    if skillType == SKILL_TYPE_TRADESKILL and skillLineIndex and skillLineIndex > 0 then
        return skillLineIndex
    end
    return 0
end

function LeoTrainer.ItemLinkToCraftskill(itemLink)
    if not itemLink or itemLink == "" then return 0 end

    local weaponType = GetItemLinkWeaponType(itemLink)
    if weaponType and weaponType ~= WEAPONTYPE_NONE then
        if woodworkingWeapons[weaponType] then
            return CRAFTING_TYPE_WOODWORKING
        end
        return CRAFTING_TYPE_BLACKSMITHING
    end

    local armorType = GetItemLinkArmorType(itemLink)
    if armorType == ARMORTYPE_HEAVY then
        return CRAFTING_TYPE_BLACKSMITHING
    elseif armorType == ARMORTYPE_LIGHT or armorType == ARMORTYPE_MEDIUM then
        return CRAFTING_TYPE_CLOTHIER
    end

    local equipType = GetItemLinkEquipType(itemLink)
    if equipType == EQUIP_TYPE_NECK or equipType == EQUIP_TYPE_RING then
        return CRAFTING_TYPE_JEWELRYCRAFTING
    end

    if GetItemSoundCategoryFromLink(itemLink) == ITEM_SOUND_CATEGORY_ENCHANTMENT then
        return CRAFTING_TYPE_ENCHANTING
    end

    return 0
end

function LeoTrainer.IsTraitKnownOrFinished(char, craftSkill, line, trait)
    local altholicKey
    if char and char.bio then
        if char.bio.id and char.bio.id ~= "" then
            altholicKey = char.bio.id
        else
            altholicKey = char.bio.name
        end
    end
    local isKnown, isResearching = LeoAltholic.ResearchStatus(craftSkill, line, trait, altholicKey)
    if isKnown or isResearching then
        return true
    end
    if char and char.research and char.research.doing and char.research.doing[craftSkill] then
        for _, researching in pairs(char.research.doing[craftSkill]) do
            if researching.line == line and researching.trait == trait then
                return true
            end
        end
    end
    return false
end

local function isLineBeingResearched(research, craft, line)
    if not research or not research.doing or not research.doing[craft] then return false end
    for _, researching in pairs(research.doing[craft]) do
        if researching.line == line then
            if researching.doneAt and researching.doneAt - GetTimeStamp() > 0 then
                return true
            end
        end
    end
    return false
end

local function get(tbl, k, ...)
    if tbl == nil or tbl[k] == nil then return nil end
    if select('#', ...) == 0 then return tbl[k] end
    return get(tbl[k], ...)
end

local function set(tbl, k, maybeValue, ...)
    if select('#', ...) == 0 then
        tbl[k] = maybeValue
        return
    end
    if tbl[k] == nil then tbl[k] = {} end
    set(tbl[k], maybeValue, ...)
end

function LeoTrainer.GetPriorityLineList(charIdFilter, craftSkillFilter)
    local allChars = LeoAltholic.ExportCharacters()
    local charList = {}
    if charIdFilter == nil then
        for _, char in pairs(allChars) do
            if LeoTrainer.GetCharacterId(char) then
                table.insert(charList, char)
            end
        end
    else
        for _, char in pairs(allChars) do
            if LeoTrainer.IsSameCharacter(LeoTrainer.GetCharacterId(char), charIdFilter) then
                table.insert(charList, char)
                break
            end
        end
    end

    local craftSkillList = LeoAltholic.craftResearch
    if craftSkillFilter ~= nil then craftSkillList = {craftSkillFilter} end
    local knownCount = {}
    local unknownTraits = {}
    local lineList = {}
    for _, char in pairs(charList) do
        local charId = LeoTrainer.GetCharacterId(char)
        for _, craftSkill in pairs(craftSkillList) do
            set(lineList, charId, craftSkill, {})

            if LeoTrainer.isTrackingSkill(charId, craftSkill) and LeoTrainer.canFillSlotWithSkill(charId, craftSkill) then

                for line = 1, GetNumSmithingResearchLines(craftSkill) do
                    local lineName, _, numTraits = GetSmithingResearchLineInfo(craftSkill, line)

                    set(unknownTraits, charId, craftSkill, line, {})
                    set(knownCount, charId, craftSkill, line, 0)

                    for trait = 1, numTraits do
                        if LeoTrainer.IsTraitKnownOrFinished(char, craftSkill, line, trait) then
                            local numKnown = get(knownCount, charId, craftSkill, line)
                            numKnown = numKnown + 1
                            set(knownCount, charId, craftSkill, line, numKnown)
                        else
                            table.insert(unknownTraits[charId][craftSkill][line], trait)
                        end
                    end

                    table.insert(lineList[charId][craftSkill], {
                        line = line,
                        lineName = lineName,
                        count = knownCount[charId][craftSkill][line],
                        unknownTraits = unknownTraits[charId][craftSkill][line],
                        isResearching = isLineBeingResearched(char.research, craftSkill, line)
                    })
                end

                table.sort(lineList[charId][craftSkill], function(a, b)
                    if a.count == b.count then
                        return a.line < b.line
                    end
                    return a.count < b.count
                end)

            end
        end
    end

    return lineList
end

function LeoTrainer.ScanBags(craftSkill, suppressLog)
    LeoTrainer.PruneReservations()

    local shouldResearch = LeoTrainer.research.ShouldResearch(craftSkill)
    local shouldDeconstruct = LeoTrainer.deconstruct.ShouldDeconstruct(craftSkill)
    local list = {}
    local bags = { BAG_BACKPACK, BAG_BANK }
    if IsESOPlusSubscriber() then
        table.insert(bags, BAG_SUBSCRIBER_BANK)
    end

    for _, bagId in ipairs(bags) do
        local bagSize = GetBagSize(bagId)
        for slotIndex = 0, bagSize - 1 do
            if GetItemId(bagId, slotIndex) ~= 0 then
                local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
                local itemCraftSkill = LeoTrainer.ItemLinkToCraftskill(itemLink)
                if itemCraftSkill ~= nil and itemCraftSkill > 0 and itemCraftSkill == craftSkill then
                    local handled = false
                    if shouldResearch then
                        handled = LeoTrainer.research.HandleItem(bagId, slotIndex, itemLink, craftSkill, suppressLog)
                    end
                    if not handled and shouldDeconstruct then
                        handled = LeoTrainer.deconstruct.HandleItem(bagId, slotIndex, itemLink, craftSkill, suppressLog)
                    end
                end
            end
        end
    end

    return list
end

function LeoTrainer.isTrackingSkill(charId, craftId)
    return charId and LeoTrainer.data.trackedTraits[charId] and LeoTrainer.data.trackedTraits[charId][craftId] or false
end

function LeoTrainer.setTrackingSkill(charId, craftId, tracking)
    if not charId then return end
    LeoTrainer.data.trackedTraits[charId] = LeoTrainer.data.trackedTraits[charId] or {}
    LeoTrainer.data.trackedTraits[charId][craftId] = tracking
end

function LeoTrainer.canFillSlotWithSkill(charId, craftId)
    return charId and LeoTrainer.data.fillSlot[charId] and LeoTrainer.data.fillSlot[charId][craftId] or false
end

function LeoTrainer.setFillSlotWithSkill(charId, craftId, tracking)
    if not charId then return end
    LeoTrainer.data.fillSlot[charId] = LeoTrainer.data.fillSlot[charId] or {}
    LeoTrainer.data.fillSlot[charId][craftId] = tracking
end

local function copyLegacyTable(source, target)
    if type(source) ~= "table" or type(target) ~= "table" then return end
    for k, v in pairs(source) do
        if k ~= "version" and k ~= "$LastCharacterName" then
            if type(v) == "table" and type(target[k]) == "table" then
                copyLegacyTable(v, target[k])
            else
                target[k] = ZO_DeepTableCopy(v)
            end
        end
    end
end

local function normalizeSavedVarCharKeys()
    local nameToId = {}
    for i = 1, GetNumCharacters() do
        local rawName, _, _, _, _, _, charId = GetCharacterInfo(i)
        if charId and charId ~= "" then
            local cleanName = zo_strformat("<<1>>", rawName)
            nameToId[cleanName] = charId
        end
    end

    local function migrateCharKeys(tbl)
        if type(tbl) ~= "table" then return end
        local pending = {}
        for key, value in pairs(tbl) do
            local resolvedId = nameToId[key]
            if resolvedId and resolvedId ~= key then
                table.insert(pending, { oldKey = key, newId = resolvedId, value = value })
            end
        end
        for _, entry in ipairs(pending) do
            if tbl[entry.newId] == nil then
                tbl[entry.newId] = entry.value
            elseif type(tbl[entry.newId]) == "table" and type(entry.value) == "table" then
                for k, v in pairs(entry.value) do
                    if v == true then tbl[entry.newId][k] = true end
                end
            end
            tbl[entry.oldKey] = nil
        end
    end

    migrateCharKeys(LeoTrainer.data.trackedTraits)
    migrateCharKeys(LeoTrainer.data.fillSlot)

    if LeoTrainer.settings.defaultTrainer and nameToId[LeoTrainer.settings.defaultTrainer] then
        LeoTrainer.settings.defaultTrainer = nameToId[LeoTrainer.settings.defaultTrainer]
    end

    if LeoTrainer.data.craftQueue then
        for _, item in pairs(LeoTrainer.data.craftQueue) do
            if item.trainer and nameToId[item.trainer] then
                item.trainer = nameToId[item.trainer]
            end
            if item.trainee and nameToId[item.trainee] then
                item.trainee = nameToId[item.trainee]
            end
            if item.knownList then
                for idx, trainerKey in ipairs(item.knownList) do
                    if nameToId[trainerKey] then
                        item.knownList[idx] = nameToId[trainerKey]
                    end
                end
            end
        end
    end

    if LeoTrainer.data.reservations then
        for _, res in pairs(LeoTrainer.data.reservations) do
            if res.trainee and nameToId[res.trainee] then
                res.trainee = nameToId[res.trainee]
            end
            if res.craftedBy and nameToId[res.craftedBy] then
                res.craftedBy = nameToId[res.craftedBy]
            end
        end
    end
end

local function migrateLegacySavedVars(worldName)
    if LeoTrainer.data.migratedFromLegacy then return end

    local displayName = GetDisplayName()
    local currentCharId = GetCurrentCharacterId()

    local legacySettingsRoot = LeoTrainer_Settings and LeoTrainer_Settings["Default"] and LeoTrainer_Settings["Default"][displayName]
    if legacySettingsRoot then
        local legacyAccount = legacySettingsRoot["$AccountWide"] or legacySettingsRoot["Account"]
        local legacyChar = legacySettingsRoot["Characters"] and currentCharId and legacySettingsRoot["Characters"][currentCharId]
        if legacyChar and legacyChar.accountWide == false then
            LeoTrainer.settingsControl.accountWide = false
            LeoTrainer.settings = ZO_SavedVars:NewCharacterIdSettings("LeoTrainer_Settings", 1, nil, LeoTrainer.settingsDefaults, worldName)
            copyLegacyTable(legacyChar, LeoTrainer.settings)
        elseif legacyAccount then
            copyLegacyTable(legacyAccount, LeoTrainer.settings)
        end
    end

    local legacyDataRoot = LeoTrainer_Data and LeoTrainer_Data["Default"] and LeoTrainer_Data["Default"][displayName]
    if legacyDataRoot and legacyDataRoot["$AccountWide"] then
        copyLegacyTable(legacyDataRoot["$AccountWide"], LeoTrainer.data)
    end

    LeoTrainer.data.migratedFromLegacy = true
end

function LeoTrainer.InitSavedVars()
    local worldName = GetWorldName()

    LeoTrainer.settingsControl = ZO_SavedVars:NewAccountWide("LeoTrainer_Settings", 1, "AccountWide", { accountWide = true }, worldName)

    if LeoTrainer.settingsControl.accountWide then
        LeoTrainer.settings = ZO_SavedVars:NewAccountWide("LeoTrainer_Settings", 1, nil, LeoTrainer.settingsDefaults, worldName)
    else
        LeoTrainer.settings = ZO_SavedVars:NewCharacterIdSettings("LeoTrainer_Settings", 1, nil, LeoTrainer.settingsDefaults, worldName)
    end

    LeoTrainer.data = ZO_SavedVars:NewAccountWide("LeoTrainer_Data", 1, nil, LeoTrainer.dataDefaults, worldName)

    migrateLegacySavedVars(worldName)
    normalizeSavedVarCharKeys()

    LeoTrainer.data.reservations = LeoTrainer.data.reservations or {}
    LeoTrainer.settings.loaded = true
    LeoTrainer.data.loaded = true
end

function LeoTrainer.Initialize()
    LeoTrainer.InitSavedVars()

    if LeoTrainer.data.defaultTrainer ~= nil and LeoTrainer.settings.defaultTrainer == "Anyone" then
        LeoTrainer.settings.defaultTrainer = LeoTrainer.data.defaultTrainer
        LeoTrainer.data.defaultTrainer = nil
    end

    if LeoTrainer.data.silent == nil then LeoTrainer.data.silent = false end

    if LeoTrainer.settings.deconstruct.maxQuality[CRAFTING_TYPE_ENCHANTING] == nil then
        LeoTrainer.settings.deconstruct.maxQuality[CRAFTING_TYPE_ENCHANTING] = ITEM_FUNCTIONAL_QUALITY_ARCANE
    end

    LeoTrainer.stage = LeoTrainer.STAGE.START
    installAutoCloseGuard()

    LeoTrainer.craft.Initialize()
    LeoTrainer.research.Initialize()
    LeoTrainer.bank.Initialize()
    LeoTrainer.ui.Initialize()

    SLASH_COMMANDS["/leotrainer"] = function(cmd)
        cmd = (cmd or ""):match("^%s*(.-)%s*$")
        if cmd == "" then
            LeoTrainer.ui:ToggleUI()
            return
        end

        if cmd == "debug" then
            if not LeoTrainer.isDebug then
                LeoTrainer.isDebug = true
                LeoTrainer.debug("Debug mode ON")
            else
                LeoTrainer.isDebug = false
                LeoTrainer.log("Debug mode OFF")
            end
            return
        end

        if cmd == "decon" and LeoTrainer.IsInUsableStation() then
            LeoTrainer.deconstruct.DoDeconstruct()
        end
    end
end

function LeoTrainer.log(message, force)
    if force == nil then force = false end
    if LeoTrainer.data.silent == true and not force then return end

    CHAT_ROUTER:AddSystemMessage(LeoTrainer.chatPrefix .. message)
end

function LeoTrainer.debug(message)
    if not LeoTrainer.isDebug then return end
    LeoTrainer.log('[D] ' .. message, true)
end

local function onNewMovementInUIMode(eventCode)
    if not LeoTrainerWindow:IsHidden() then LeoTrainer.ui:CloseUI() end
end

local function onChampionPerksSceneStateChange(oldState, newState)
    if newState == SCENE_SHOWING then
        if not LeoTrainerWindow:IsHidden() then LeoTrainer.ui:CloseUI() end
    end
end

local function finishStartup()
    if initialized then return end
    if not LeoAltholic or not LeoAltholic.ExportCharacters then return end
    initialized = true

    CALLBACK_MANAGER:UnregisterCallback("LeoAltholicInitialized", finishStartup)
    SCENE_MANAGER:RegisterTopLevel(LeoTrainerWindow, false)

    LeoTrainer.Initialize()

    EVENT_MANAGER:RegisterForEvent(LeoTrainer.name, EVENT_CRAFTING_STATION_INTERACT, function(_, craftSkill, sameStation)
        LeoTrainer.stationEnter(craftSkill, sameStation)
    end)
    EVENT_MANAGER:RegisterForEvent(LeoTrainer.name, EVENT_END_CRAFTING_STATION_INTERACT, LeoTrainer.stationExit)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel) LeoTrainer.settingsMenu:OnSettingsControlsCreated(panel) end)
    EVENT_MANAGER:RegisterForEvent(LeoTrainer.name, EVENT_NEW_MOVEMENT_IN_UI_MODE, onNewMovementInUIMode)
    CHAMPION_PERKS_SCENE:RegisterCallback('StateChange', onChampionPerksSceneStateChange)

    LeoTrainer.LLC = LibLazyCrafting:AddRequestingAddon(LeoTrainer.name, true, LeoTrainer.LLC_Completed)

    LeoTrainer.debug("started.")
end

function LeoTrainer.OnAddOnLoaded(event, addonName)
    if addonName == LeoTrainer.name then
        EVENT_MANAGER:UnregisterForEvent(LeoTrainer.name, EVENT_ADD_ON_LOADED)
        finishStartup()
    end
end

EVENT_MANAGER:RegisterForEvent(LeoTrainer.name, EVENT_ADD_ON_LOADED, LeoTrainer.OnAddOnLoaded)
CALLBACK_MANAGER:RegisterCallback("LeoAltholicInitialized", finishStartup)