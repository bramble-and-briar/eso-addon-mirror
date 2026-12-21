-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- TrackersQuest.lua: Active journal cache, turn-in readiness detection, quest bucket state machine,
-- runtime quest event handlers, NPC attribution persistence, and /dt verifyids diagnostics.

local DT = DailyTracker
local Trackers = DT.Trackers
local I = Trackers._internal

local SafeLower = I.SafeLower
local NotifyUI = I.NotifyUI
local SECONDS_IN_DAY = I.SECONDS_IN_DAY

local JOURNAL_SYNC_DEBOUNCE_MS = 50
local JOURNAL_SYNC_UPDATE_NAME = (DT.name or "DailyTracker") .. "_JournalSync"
local RECENT_COMPLETE_WINDOW_MS = 2000

-- Cache of active journal quests keyed by questName, normalized name, and questId (when > 0)
local activeJournalByName = {}
local activeJournalByNormName = {}
local activeJournalById = {}
local recentlyCompletedByName = {}
local lastUncachedCompleteByName = {}

--------------------------------------------------------------------------------
-- Quest State Recording (Started / Completed / Abandoned)
--------------------------------------------------------------------------------

local function MakeQuestInstanceKey(questId, questName)
    if questId and questId > 0 then
        return questId
    end
    return questName or ""
end

local function RecomputeBucketReadyState(rec)
    if not rec then return end
    if not rec.activeQuests or next(rec.activeQuests) == nil then
        rec.readyQuests = nil
        rec.readyToTurnIn = nil
        return
    end
    if type(rec.readyQuests) ~= "table" then
        rec.readyQuests = nil
        rec.readyToTurnIn = nil
        return
    end
    for qKey in pairs(rec.readyQuests) do
        if not rec.activeQuests[qKey] then
            rec.readyQuests[qKey] = nil
        end
    end
    if next(rec.readyQuests) ~= nil then
        rec.readyToTurnIn = true
    else
        rec.readyQuests = nil
        rec.readyToTurnIn = nil
    end
end

local function RecomputeCraftingReadyCount(c)
    if not c then return end
    local count = 0
    if type(c.ready) == "table" then
        for craftKey, isReady in pairs(c.ready) do
            if isReady and c.started and c.started[craftKey] then
                count = count + 1
            else
                c.ready[craftKey] = nil
            end
        end
        if count == 0 then
            c.ready = nil
        end
    end
    c.readyCount = count
end

local function RecomputeBucketStartedDay(rec)
    if not rec.activeQuests or next(rec.activeQuests) == nil then
        rec.activeQuests = nil
        rec.hasActiveQuest = nil
        rec.startedDay = nil
        rec.readyQuests = nil
        rec.readyToTurnIn = nil
        if not rec.doneDay then
            rec.questName = nil
            rec.questId = nil
        end
        return
    end
    rec.hasActiveQuest = true
    local minDay = nil
    local hasLegacyBool = false
    local anyRemainingKey = nil
    local currentStillActive = false
    for qKey, v in pairs(rec.activeQuests) do
        if not anyRemainingKey then
            anyRemainingKey = qKey
        end
        if (rec.questId and rec.questId > 0 and qKey == rec.questId)
            or (rec.questName and rec.questName ~= "" and qKey == rec.questName)
        then
            currentStillActive = true
        end
        if type(v) == "number" and v > 0 then
            if not minDay or v < minDay then
                minDay = v
            end
        elseif v == true then
            hasLegacyBool = true
        end
    end
    if not currentStillActive and anyRemainingKey ~= nil then
        local remInfo = (type(anyRemainingKey) == "number" and activeJournalById[anyRemainingKey])
            or (type(anyRemainingKey) == "string" and activeJournalByName[anyRemainingKey])
            or nil
        if remInfo then
            rec.questName = remInfo.questName
            rec.questId = remInfo.questId
        elseif type(anyRemainingKey) == "number" then
            rec.questId = anyRemainingKey
            rec.questName = (GetQuestName and GetQuestName(anyRemainingKey)) or rec.questName
        elseif type(anyRemainingKey) == "string" then
            rec.questName = anyRemainingKey
            rec.questId = 0
        end
    end
    if minDay then
        if hasLegacyBool and type(rec.startedDay) == "number" and rec.startedDay > 0 and rec.startedDay < minDay then
            minDay = rec.startedDay
        end
        rec.startedDay = minDay
    end
    RecomputeBucketReadyState(rec)
end

local function MarkTaskQuestStarted(rec, questKey, questName, questId, startDayKey, isPickup, isReady)
    if questKey == "" then return end
    local hadActiveTable = (type(rec.activeQuests) == "table")
    rec.activeQuests = hadActiveTable and rec.activeQuests or {}
    local existing = rec.activeQuests[questKey]
    -- Migrate a prior name-keyed entry if we now have a numeric questId key
    if existing == nil and type(questKey) == "number" and questName and questName ~= "" and rec.activeQuests[questName] ~= nil then
        existing = rec.activeQuests[questName]
        rec.activeQuests[questName] = nil
        if type(rec.readyQuests) == "table" and rec.readyQuests[questName] ~= nil then
            rec.readyQuests[questName] = nil
        end
    end
    if isPickup then
        -- Explicit EVENT_QUEST_ADDED pickup always stamps today's server day for this quest instance
        rec.activeQuests[questKey] = startDayKey
    elseif type(existing) == "number" and existing > 0 then
        -- Preserve already-recorded startedDay (today's pickup or older banked date)
        rec.activeQuests[questKey] = existing
    elseif existing == true and type(rec.startedDay) == "number" and rec.startedDay > 0 then
        -- Preserve legacy boolean entries' existing banked startedDay on upgrade
        rec.activeQuests[questKey] = rec.startedDay
    elseif not hadActiveTable and rec.hasActiveQuest and type(rec.startedDay) == "number" and rec.startedDay > 0
        and ((questId and questId > 0 and rec.questId == questId)
            or (questName and questName ~= "" and rec.questName == questName))
    then
        -- Preserve legacy bucket-level startedDay when upgrading a record that predates rec.activeQuests
        rec.activeQuests[questKey] = rec.startedDay
    else
        -- Pre-existing journal quest discovered via snapshot with no recorded start date -> yesterdayKey
        rec.activeQuests[questKey] = startDayKey
    end
    if isReady == true then
        rec.readyQuests = rec.readyQuests or {}
        rec.readyQuests[questKey] = true
    elseif isReady == false and type(rec.readyQuests) == "table" then
        rec.readyQuests[questKey] = nil
    end
    rec.hasActiveQuest = true
    rec.questName = questName
    rec.questId = questId
    RecomputeBucketStartedDay(rec)
end

local function ClearQuestFromBucket(rec, questKey, questId, questName)
    if rec.activeQuests then
        if questKey ~= "" then rec.activeQuests[questKey] = nil end
        if questId and questId > 0 then rec.activeQuests[questId] = nil end
        if questName and questName ~= "" then rec.activeQuests[questName] = nil end
    end
    if type(rec.readyQuests) == "table" then
        if questKey ~= "" then rec.readyQuests[questKey] = nil end
        if questId and questId > 0 then rec.readyQuests[questId] = nil end
        if questName and questName ~= "" then rec.readyQuests[questName] = nil end
    end
    RecomputeBucketStartedDay(rec)
end

local function MarkTaskQuestCompleted(rec, questKey, questName, questId, todayKey)
    rec.doneDay = todayKey
    rec.questName = questName
    rec.questId = questId
    ClearQuestFromBucket(rec, questKey, questId, questName)
end

local function MarkTaskQuestAbandoned(rec, questKey, questId, questName)
    if not rec then return end
    ClearQuestFromBucket(rec, questKey, questId, questName)
end

local function MarkCraftingCertified(c, craftKey)
    c.certified[craftKey] = true
    c.certifiedCount = I.CountCertified(c.certified)
end

local function PropagateTaskUnlock(charRec, taskKey)
    if taskKey == "dragonguard" then
        charRec.unlocks.dragonguard = true
    elseif taskKey == "tales_of_tribute" then
        charRec.unlocks.talesOfTribute = true
        local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)
        if acctRec then
            acctRec.talesOfTributeUnlocked = true
        end
    end
end

local function ResolveQuestBucket(charRec, classified, create)
    local kind = classified.kind
    if kind == "task" then
        local map = charRec.tasks
        local key = classified.taskKey
        if not map then return nil, nil, nil end
        local rec = map[key]
        if not rec and create then
            rec = {}
            map[key] = rec
        end
        return rec, map, key
    elseif kind == "event" then
        local map = charRec.eventDailies
        local key = classified.key
        if not map then return nil, nil, nil end
        local rec = map[key]
        if not rec and create then
            rec = { label = classified.label }
            map[key] = rec
        end
        if rec and create then rec.label = classified.label end
        return rec, map, key
    elseif kind == "zone" then
        local map = charRec.zoneDailies
        local key = classified.key
        if not map then return nil, nil, nil end
        local rec = map[key]
        if not rec and create then
            rec = { zone = classified.zone, category = classified.category, label = classified.label }
            map[key] = rec
        end
        if rec and create then rec.label = classified.label end
        return rec, map, key
    end
    return nil, nil, nil
end

local function RecordQuestStarted(charRec, classified, questName, questId, todayKey, startDayKey, isPickup, isReady)
    if not classified then return end
    local effectiveStartDay = startDayKey or todayKey
    local qKey = MakeQuestInstanceKey(questId, questName)

    if classified.kind == "crafting" then
        local c = charRec.crafting
        MarkCraftingCertified(c, classified.craftKey)

        -- Roll over ONLY c.done / c.bankedDone on new server day; NEVER wipe c.started (preserves mauve banked writs!)
        if c.dayKey ~= todayKey then
            c.dayKey = todayKey
            c.done = {}
            c.bankedDone = {}
        end
        local existingStart = c.started[classified.craftKey]
        if isPickup or type(existingStart) ~= "number" or existingStart <= 0 then
            c.started[classified.craftKey] = effectiveStartDay
        end
        if isReady == true then
            c.ready = c.ready or {}
            c.ready[classified.craftKey] = true
        elseif isReady == false and type(c.ready) == "table" then
            c.ready[classified.craftKey] = nil
        end
        RecomputeCraftingReadyCount(c)
        return
    end

    local rec = ResolveQuestBucket(charRec, classified, true)
    if not rec then return end
    MarkTaskQuestStarted(rec, qKey, questName, questId, effectiveStartDay, isPickup, isReady)
    if classified.kind == "event" and isPickup then
        rec.acceptedDay = todayKey
    end
    if classified.kind == "task" then
        PropagateTaskUnlock(charRec, classified.taskKey)
    end
end

local function SetQuestReadyState(charRec, classified, questName, questId, isReady)
    if not charRec or not classified then return end
    local qKey = MakeQuestInstanceKey(questId, questName)

    if classified.kind == "crafting" then
        local c = charRec.crafting
        if isReady then
            c.ready = c.ready or {}
            c.ready[classified.craftKey] = true
        elseif type(c.ready) == "table" then
            c.ready[classified.craftKey] = nil
        end
        RecomputeCraftingReadyCount(c)
        return
    end

    local rec = ResolveQuestBucket(charRec, classified, false)
    if not rec then return end

    if qKey ~= "" then
        if isReady then
            rec.readyQuests = rec.readyQuests or {}
            rec.readyQuests[qKey] = true
        elseif type(rec.readyQuests) == "table" then
            rec.readyQuests[qKey] = nil
            if questId and questId > 0 then rec.readyQuests[questId] = nil end
            if questName and questName ~= "" then rec.readyQuests[questName] = nil end
        end
    end
    RecomputeBucketReadyState(rec)
end

local function RecordQuestCompleted(charRec, classified, questName, questId, todayKey)
    if not classified then return end
    local qKey = MakeQuestInstanceKey(questId, questName)

    if classified.kind == "crafting" then
        local c = charRec.crafting
        local craftKey = classified.craftKey
        MarkCraftingCertified(c, craftKey)

        local prevStartedDay = c.started and c.started[craftKey]
        -- Roll over ONLY c.done / c.bankedDone on new server day; preserve other in-progress writs in c.started
        if c.dayKey ~= todayKey then
            c.dayKey = todayKey
            c.done = {}
            c.bankedDone = {}
        end
        c.started[craftKey] = nil
        if type(c.ready) == "table" then
            c.ready[craftKey] = nil
        end
        RecomputeCraftingReadyCount(c)

        -- Turning in a banked writ started on an earlier server day only consumes today's board writ
        -- when daysElapsed is a multiple of that profession's ESO rotation cycle (3d for BS/CL/WW/JW/EN/PR,
        -- 4d for lower-tier Alchemy 5415-5418, 8d for max-tier Alchemy 6098-6105).
        if type(prevStartedDay) == "number" and prevStartedDay > 0 and prevStartedDay < todayKey then
            c.bankedDone = c.bankedDone or {}
            c.bankedDone[craftKey] = todayKey

            local daysElapsed = (DT.ResetTime and DT.ResetTime.DaysBetweenKeys)
                and DT.ResetTime.DaysBetweenKeys(todayKey, prevStartedDay)
                or nil
            local cycleDays = (DT.QuestCatalog and DT.QuestCatalog.GetCraftingWritCycleDays)
                and DT.QuestCatalog.GetCraftingWritCycleDays(craftKey, questId)
                or nil

            if type(daysElapsed) == "number" and daysElapsed > 0 and daysElapsed < 9999
                and type(cycleDays) == "number" and cycleDays > 0
                and (daysElapsed % cycleDays) ~= 0
            then
                local existingDone = c.done[craftKey]
                if type(existingDone) ~= "number" or existingDone < prevStartedDay then
                    c.done[craftKey] = prevStartedDay
                end
            else
                c.done[craftKey] = todayKey
            end
        else
            c.done[craftKey] = todayKey
            if type(c.bankedDone) == "table" then
                c.bankedDone[craftKey] = nil
            end
        end
        c.lastCompletedDay = todayKey
        return
    end

    local rec = ResolveQuestBucket(charRec, classified, true)
    if not rec then return end
    MarkTaskQuestCompleted(rec, qKey, questName, questId, todayKey)
    if classified.kind == "task" then
        PropagateTaskUnlock(charRec, classified.taskKey)
    end
end

local function CanPruneQuestBucket(charRec, key, rec, todayKey)
    if not rec then return false end
    if rec.hasActiveQuest or rec.startedDay or rec.doneDay or rec.readyToTurnIn then
        return false
    end
    if DT.DataStore and DT.DataStore.IsRowPinned and DT.DataStore.IsRowPinned(key) then
        return false
    end
    if charRec and DT.DataStore and DT.DataStore.GetOverride and DT.DataStore.GetOverride(charRec, key, todayKey) then
        return false
    end
    return true
end

local function RecordQuestAbandoned(charRec, classified, questName, questId)
    if not classified then return end
    local qKey = MakeQuestInstanceKey(questId, questName)
    local todayKey = DT.ResetTime and DT.ResetTime.GetTodayKey and DT.ResetTime.GetTodayKey(DT.server) or nil

    if classified.kind == "crafting" then
        if charRec.crafting.started then
            charRec.crafting.started[classified.craftKey] = nil
        end
        if type(charRec.crafting.ready) == "table" then
            charRec.crafting.ready[classified.craftKey] = nil
        end
        RecomputeCraftingReadyCount(charRec.crafting)
        return
    end

    local rec, map, key = ResolveQuestBucket(charRec, classified, false)
    if not rec then return end
    MarkTaskQuestAbandoned(rec, qKey, questId, questName)
    if map and key and CanPruneQuestBucket(charRec, key, rec, todayKey) then
        map[key] = nil
    end
end

--------------------------------------------------------------------------------
-- Journal Cache, NPC Attribution, Turn-in Readiness, and Active Journal Snapshot
--------------------------------------------------------------------------------

local function NormalizeQuestName(name)
    if not name or name == "" then return "" end
    return SafeLower(zo_strformat("<<1>>", name))
end

local function CacheJournalEntry(info)
    if info.questName and info.questName ~= "" then
        activeJournalByName[info.questName] = info
        local norm = NormalizeQuestName(info.questName)
        if norm ~= "" then
            info.normQuestName = norm
            activeJournalByNormName[norm] = info
        end
    end
    if info.questId and info.questId > 0 then
        activeJournalById[info.questId] = info
    end
end

local function UncacheJournalEntry(questName, questId)
    local cached = (questId and questId > 0 and activeJournalById[questId]) or (questName and activeJournalByName[questName])
    local norm = (questName and questName ~= "") and NormalizeQuestName(questName) or ""
    if not cached and norm ~= "" then
        cached = activeJournalByNormName[norm]
    end
    if cached then
        if cached.questName then activeJournalByName[cached.questName] = nil end
        if cached.normQuestName and cached.normQuestName ~= "" then activeJournalByNormName[cached.normQuestName] = nil end
        if cached.questId and cached.questId > 0 then activeJournalById[cached.questId] = nil end
    end
    if questName then activeJournalByName[questName] = nil end
    if norm ~= "" then activeJournalByNormName[norm] = nil end
    if questId and questId > 0 then activeJournalById[questId] = nil end
end

local function FindCachedJournalEntry(questId, questName)
    if questId and questId > 0 and activeJournalById[questId] then
        return activeJournalById[questId]
    end
    if questName and questName ~= "" then
        local exact = activeJournalByName[questName]
        if exact then
            return exact
        end
        local normTarget = NormalizeQuestName(questName)
        if normTarget ~= "" then
            return activeJournalByNormName[normTarget]
        end
    end
    return nil
end

local function MakeQuestNpcKey(questId, questName)
    if questId and questId > 0 then
        return questId
    end
    local lower = SafeLower(questName)
    return lower ~= "" and lower or nil
end

local function SaveActiveQuestNpc(charRec, questId, questName, npcName)
    if not charRec or not npcName or npcName == "" then return end
    local npcKey = MakeQuestNpcKey(questId, questName)
    if not npcKey then return end
    charRec.activeQuestNpcs = charRec.activeQuestNpcs or {}
    charRec.activeQuestNpcs[npcKey] = npcName
end

local function GetSavedActiveQuestNpc(charRec, questId, questName)
    if not charRec or type(charRec.activeQuestNpcs) ~= "table" then return "" end
    if questId and questId > 0 and charRec.activeQuestNpcs[questId] then
        return charRec.activeQuestNpcs[questId]
    end
    local lower = SafeLower(questName)
    if lower ~= "" and charRec.activeQuestNpcs[lower] then
        return charRec.activeQuestNpcs[lower]
    end
    return ""
end

local function ClearActiveQuestNpc(charRec, questId, questName)
    if not charRec or type(charRec.activeQuestNpcs) ~= "table" then return end
    if questId and questId > 0 then
        charRec.activeQuestNpcs[questId] = nil
    end
    local lower = SafeLower(questName)
    if lower ~= "" then
        charRec.activeQuestNpcs[lower] = nil
    end
end

-- Localized "Deliver" condition substrings for Daily Crafting Writs when ESO keeps
-- GetJournalQuestIsComplete == false and IsJournalQuestStepEnding == false on the
-- "Deliver Goods to Nearest Writ Quartermaster" step (verified against DolgubonsLazyWritCreator).
local CRAFT_DELIVER_PATTERNS = {
    "deliver",    -- EN ("Deliver Goods to Nearest Writ Quartermaster")
    "beliefer",   -- DE ("Beliefert...")
    "livre",      -- FR ("Livrez...")
    "entrega",    -- ES ("Entrega...")
    "доставить",  -- RU ("Доставить...")
    "届ける",      -- JP
    "dostarcz",   -- PL
    "交付",        -- ZH-CN
    "递交",        -- ZH-CN variant
    "送达",        -- ZH-CN variant
}

-- Localized turn-in condition phrases for non-crafting dailies / Undaunted pledges
-- whose final turn-in step uses a normal step type instead of QUEST_STEP_TYPE_END.
local TURN_IN_CONDITION_PATTERNS = {
    "return to ",        -- EN ("Return to Urgarlag Chief-Bane", "Return to Maj al-Ragath", ...)
    "report back to ",   -- EN ("Report back to ...")
    "kehrt zu",          -- DE ("Kehrt zu ...")
    "kehrt nach",        -- DE ("Kehrt nach ...")
    "retournez voir",    -- FR ("Retournez voir ...")
    "retournez auprès",  -- FR ("Retournez auprès de ...")
    "regresa con",       -- ES ("Regresa con ...")
    "vuelve con",        -- ES ("Vuelve con ...")
    "вернитесь к",       -- RU ("Вернитесь к ...")
    "に戻る",             -- JP ("...に戻る")
    "のところに戻る",      -- JP ("...のところに戻る")
    "wróć do",           -- PL ("Wróć do ...")
    "回到",               -- ZH-CN ("回到...")
    "复命",               -- ZH-CN ("向...复命")
}

-- Native ESO turn-in readiness check (zero per-quest lookup tables):
-- 1. GetJournalQuestIsComplete(jIdx): authoritative for quests whose objectives are complete
-- 2. GetJournalQuestStepInfo(..., QUEST_MAIN_STEP_INDEX) -> QUEST_STEP_TYPE_END: main step is the terminal turn-in step
-- 3. IsJournalQuestStepEnding(jIdx, QUEST_MAIN_STEP_INDEX, 1): catches step-ending turn-in states
-- 4. For QUEST_TYPE_CRAFTING: scans main-step conditions for localized "Deliver" turn-in condition
--    (reqItemId == 0) with zero remaining incomplete item conditions (matches DolgubonsLazyWritCreator StatusBar.lua).
-- 5. For non-crafting quests (e.g. Undaunted Pledges): scans visible main-step conditions for a localized
--    "Return to ..." turn-in condition with zero other incomplete visible conditions.
local function IsJournalQuestReadyToTurnIn(jIdx, questType)
    if not jIdx or not IsValidQuestIndex(jIdx) then return false end
    if GetJournalQuestIsComplete and GetJournalQuestIsComplete(jIdx) then
        return true
    end
    local mainStep = QUEST_MAIN_STEP_INDEX or 1
    if QUEST_STEP_TYPE_END and GetJournalQuestStepInfo then
        local _, _, stepType = GetJournalQuestStepInfo(jIdx, mainStep)
        if stepType == QUEST_STEP_TYPE_END then
            return true
        end
    end
    if IsJournalQuestStepEnding and IsJournalQuestStepEnding(jIdx, mainStep, 1) then
        return true
    end

    local qType = questType or GetJournalQuestType(jIdx)
    if GetJournalQuestConditionInfo then
        local numCond = (GetJournalQuestNumConditions and GetJournalQuestNumConditions(jIdx, mainStep)) or 0
        if numCond > 0 then
            if qType == QUEST_TYPE_CRAFTING then
                local hasDeliverCondition = false
                local hasIncompleteItemCondition = false
                for cIdx = 1, numCond do
                    local condText, curCount, maxCount, isFail, isCondComplete = GetJournalQuestConditionInfo(jIdx, mainStep, cIdx)
                    if not isFail then
                        local reqItemId = (GetQuestConditionItemInfo and GetQuestConditionItemInfo(jIdx, mainStep, cIdx)) or 0
                        if reqItemId and reqItemId > 0 then
                            if not isCondComplete and (maxCount or 0) > 0 and (curCount or 0) < maxCount then
                                hasIncompleteItemCondition = true
                            end
                        elseif condText and condText ~= "" then
                            local lowerCond = SafeLower(zo_strformat("<<1>>", condText))
                            for _, pat in ipairs(CRAFT_DELIVER_PATTERNS) do
                                if lowerCond:find(pat, 1, true) then
                                    hasDeliverCondition = true
                                    break
                                end
                            end
                        end
                    end
                end
                if hasDeliverCondition and not hasIncompleteItemCondition then
                    return true
                end
            else
                local hasTurnInCondition = false
                local hasOtherIncompleteCondition = false
                for cIdx = 1, numCond do
                    local condText, curCount, maxCount, isFail, isCondComplete, _, isVisible = GetJournalQuestConditionInfo(jIdx, mainStep, cIdx)
                    if not isFail and isVisible ~= false and condText and condText ~= "" then
                        local isDone = (isCondComplete == true)
                            or ((maxCount or 0) > 0 and (curCount or 0) >= maxCount)
                        if not isDone then
                            local lowerCond = SafeLower(zo_strformat("<<1>>", condText))
                            local matchedTurnIn = false
                            for _, pat in ipairs(TURN_IN_CONDITION_PATTERNS) do
                                if lowerCond:find(pat, 1, true) then
                                    matchedTurnIn = true
                                    break
                                end
                            end
                            if matchedTurnIn then
                                hasTurnInCondition = true
                            else
                                hasOtherIncompleteCondition = true
                            end
                        end
                    end
                end
                if hasTurnInCondition and not hasOtherIncompleteCondition then
                    return true
                end
            end
        end
    end
    return false
end

local function ReadJournalQuestDescriptor(jIdx, npcName)
    local questName = GetJournalQuestName(jIdx)
    local questType = GetJournalQuestType(jIdx)
    local repeatType = GetJournalQuestRepeatType(jIdx)
    -- Strictly repeatable quests only (excludes both QUEST_REPEAT_NOT_REPEATABLE [0]
    -- and once-per-event holiday intros QUEST_REPEAT_EVENT_RESET [3])
    local isRepeatable = (repeatType == QUEST_REPEAT_DAILY or repeatType == QUEST_REPEAT_REPEATABLE)
    local zoneName, _, zoneIndex = GetJournalQuestLocationInfo(jIdx)
    local zoneId = 0
    if zoneIndex then
        zoneId = GetZoneId(zoneIndex)
    end
    local questId = (GetJournalQuestId and GetJournalQuestId(jIdx)) or 0
    -- 11th return of GetJournalQuestInfo is zoneDisplayType (ZONE_DISPLAY_TYPE_DUNGEON, etc.)
    local instanceType = GetJournalQuestInfo and select(11, GetJournalQuestInfo(jIdx)) or nil
    local isReadyToTurnIn = IsJournalQuestReadyToTurnIn(jIdx, questType)

    local craftType = nil
    local isMasterWrit = nil
    if questType == QUEST_TYPE_CRAFTING then
        if GetQuestConditionMasterWritInfo then
            isMasterWrit = (GetQuestConditionMasterWritInfo(jIdx, 1, 1) ~= nil)
        end
        if GetQuestConditionItemInfo then
            local numCond = (GetJournalQuestNumConditions and GetJournalQuestNumConditions(jIdx, 1)) or 5
            if numCond < 5 then numCond = 5 end
            for cIdx = 1, numCond do
                local _, _, cType = GetQuestConditionItemInfo(jIdx, 1, cIdx)
                if cType and cType ~= 0 then
                    craftType = cType
                    break
                end
            end
        end
    end

    return {
        questName = questName,
        name = questName,
        questId = questId,
        questType = questType,
        repeatType = repeatType,
        isRepeatable = isRepeatable,
        zoneName = zoneName or "",
        zoneId = zoneId,
        npcName = npcName or "",
        instanceType = instanceType,
        craftType = craftType,
        isMasterWrit = isMasterWrit,
        isReadyToTurnIn = isReadyToTurnIn,
    }
end

local function SyncActiveQuestTable(charRec, map, activeSets, readySets, todayKey, defaultStartDay, pruneEmpty)
    local fallbackDay = defaultStartDay or todayKey
    for key, rec in pairs(map or {}) do
        local liveSet = activeSets[key]
        if liveSet and next(liveSet) ~= nil then
            local existing = type(rec.activeQuests) == "table" and rec.activeQuests or {}
            local merged = {}
            local liveReady = readySets and readySets[key] or nil
            local mergedReady = nil
            for qKey in pairs(liveSet) do
                local prev = existing[qKey]
                if type(prev) == "number" and prev > 0 then
                    merged[qKey] = prev
                elseif prev == true and type(rec.startedDay) == "number" and rec.startedDay > 0 then
                    merged[qKey] = rec.startedDay
                else
                    merged[qKey] = fallbackDay
                end
                if liveReady and liveReady[qKey] then
                    mergedReady = mergedReady or {}
                    mergedReady[qKey] = true
                end
            end
            rec.activeQuests = merged
            rec.readyQuests = mergedReady
            RecomputeBucketStartedDay(rec)
        else
            rec.activeQuests = nil
            rec.hasActiveQuest = nil
            rec.startedDay = nil
            rec.readyQuests = nil
            rec.readyToTurnIn = nil
            if not rec.doneDay then
                rec.questName = nil
                rec.questId = nil
            end
            if pruneEmpty and CanPruneQuestBucket(charRec, key, rec, todayKey) then
                map[key] = nil
            end
        end
    end
end

local function SnapshotActiveJournal(charRec, todayKey, now)
    EVENT_MANAGER:UnregisterForUpdate(JOURNAL_SYNC_UPDATE_NAME)
    local ts = (type(now) == "number" and now >= SECONDS_IN_DAY) and now or GetTimeStamp()
    local yesterdayKey = DT.ResetTime.GetServerDayKey(DT.server, ts - SECONDS_IN_DAY)
    if todayKey and yesterdayKey >= todayKey then
        yesterdayKey = DT.ResetTime.GetServerDayKey(DT.server, ts - (2 * SECONDS_IN_DAY))
    end

    local prevById = activeJournalById
    local prevByName = activeJournalByName
    activeJournalByName = {}
    activeJournalByNormName = {}
    activeJournalById = {}
    charRec.activeQuestNpcs = charRec.activeQuestNpcs or {}

    local activeCrafting = {}
    local readyCrafting = {}
    local activeTaskSets = {}
    local readyTaskSets = {}
    local activeEventSets = {}
    local readyEventSets = {}
    local activeZoneSets = {}
    local readyZoneSets = {}
    local liveNpcKeys = {}

    local function AddToSet(map, bucketKey, qKey)
        map[bucketKey] = map[bucketKey] or {}
        map[bucketKey][qKey] = true
    end

    local maxSlots = MAX_JOURNAL_QUESTS or 25
    for jIdx = 1, maxSlots do
        if IsValidQuestIndex(jIdx) then
            local peekName = GetJournalQuestName(jIdx)
            local peekId = (GetJournalQuestId and GetJournalQuestId(jIdx)) or 0
            local preservedNpc = GetSavedActiveQuestNpc(charRec, peekId, peekName)
            if preservedNpc == "" then
                local prev = (peekId > 0 and prevById[peekId]) or prevByName[peekName]
                if prev and prev.npcName and prev.npcName ~= "" then
                    preservedNpc = prev.npcName
                end
            end

            local info = ReadJournalQuestDescriptor(jIdx, preservedNpc)
            local classified = DT.QuestCatalog.ClassifyQuest(info)
            if classified then
                info.classified = classified
                CacheJournalEntry(info)
                -- Pre-existing journal quests discovered via snapshot default to yesterdayKey
                -- (only EVENT_QUEST_ADDED marks a quest as started today); already-recorded start days are preserved.
                RecordQuestStarted(charRec, classified, info.questName, info.questId, todayKey, yesterdayKey, false, info.isReadyToTurnIn)

                if preservedNpc ~= "" then
                    local npcKey = MakeQuestNpcKey(info.questId, info.questName)
                    if npcKey then
                        charRec.activeQuestNpcs[npcKey] = preservedNpc
                        liveNpcKeys[npcKey] = true
                    end
                end

                local qKey = MakeQuestInstanceKey(info.questId, info.questName)
                if classified.kind == "crafting" then
                    activeCrafting[classified.craftKey] = true
                    if info.isReadyToTurnIn then
                        readyCrafting[classified.craftKey] = true
                    end
                elseif classified.kind == "task" then
                    AddToSet(activeTaskSets, classified.taskKey, qKey)
                    if info.isReadyToTurnIn then AddToSet(readyTaskSets, classified.taskKey, qKey) end
                elseif classified.kind == "event" then
                    AddToSet(activeEventSets, classified.key, qKey)
                    if info.isReadyToTurnIn then AddToSet(readyEventSets, classified.key, qKey) end
                elseif classified.kind == "zone" then
                    AddToSet(activeZoneSets, classified.key, qKey)
                    if info.isReadyToTurnIn then AddToSet(readyZoneSets, classified.key, qKey) end
                end
            end
        end
    end

    -- Prune stale persisted NPC attributions for quests no longer in the journal
    for npcKey in pairs(charRec.activeQuestNpcs) do
        if not liveNpcKeys[npcKey] then
            charRec.activeQuestNpcs[npcKey] = nil
        end
    end

    -- Clear stale startedDay / ready / activeQuests flags for quests no longer in the character's journal
    for craftKey in pairs(charRec.crafting.started or {}) do
        if not activeCrafting[craftKey] then
            charRec.crafting.started[craftKey] = nil
        end
    end
    local nextCraftReady = nil
    for craftKey in pairs(readyCrafting) do
        if activeCrafting[craftKey] then
            nextCraftReady = nextCraftReady or {}
            nextCraftReady[craftKey] = true
        end
    end
    charRec.crafting.ready = nextCraftReady
    RecomputeCraftingReadyCount(charRec.crafting)

    SyncActiveQuestTable(charRec, charRec.tasks, activeTaskSets, readyTaskSets, todayKey, yesterdayKey, true)
    SyncActiveQuestTable(charRec, charRec.eventDailies, activeEventSets, readyEventSets, todayKey, yesterdayKey, true)
    SyncActiveQuestTable(charRec, charRec.zoneDailies, activeZoneSets, readyZoneSets, todayKey, yesterdayKey, true)
end
I.SnapshotActiveJournal = SnapshotActiveJournal

--------------------------------------------------------------------------------
-- Runtime Quest Event Handlers
--------------------------------------------------------------------------------

local function PruneRecentQuestMap(map, nowMs, isTableEntry)
    for k, v in pairs(map) do
        local ts = isTableEntry and (type(v) == "table" and v.ms or 0) or v
        if type(ts) ~= "number" or (nowMs - ts) >= RECENT_COMPLETE_WINDOW_MS then
            map[k] = nil
        end
    end
end

local function OnQuestAdded(eventCode, journalIndex, questName, objectiveName)
    if not IsValidQuestIndex(journalIndex) then return end
    if not DT.DataStore or not DT.DataStore.root then return end

    -- Keep I.lastInteractName alive until OnChatterEnd so multi-quest NPCs/boards retain attribution,
    -- and only attach it while actively in an NPC/quest interaction (prevents attributing shared quests).
    local npcName = ""
    local interactType = GetInteractionType()
    local inNpcInteraction = (interactType == nil)
        or (interactType == INTERACTION_CONVERSATION)
        or (interactType == INTERACTION_QUEST)
    if inNpcInteraction then
        npcName = I.lastInteractName or ""
        if npcName == "" and GetUnitName then
            npcName = zo_strformat("<<1>>", GetUnitName("interact"))
        end
    end

    local info = ReadJournalQuestDescriptor(journalIndex, npcName)
    if info.questName == "" and questName then
        info.questName = questName
        info.name = questName
    end

    local classified = DT.QuestCatalog.ClassifyQuest(info)
    if not classified then return end

    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not charRec then return end

    info.classified = classified
    CacheJournalEntry(info)
    if npcName ~= "" then
        SaveActiveQuestNpc(charRec, info.questId, info.questName, npcName)
    end

    local todayKey = DT.ResetTime.GetTodayKey(DT.server)
    RecordQuestStarted(charRec, classified, info.questName, info.questId, todayKey, todayKey, true, info.isReadyToTurnIn)
    NotifyUI()
end

local function OnQuestComplete(eventCode, questName, level, previousExperience, currentExperience, championPoints, questType, zoneDisplayType)
    if not DT.DataStore or not DT.DataStore.root then return end

    local cached = FindCachedJournalEntry(0, questName)
    local classified = cached and cached.classified
    local questId = cached and cached.questId or 0
    local nowMs = GetGameTimeMilliseconds()

    -- Never fabricate QUEST_REPEAT_DAILY here; if uncached, stash authoritative questType for OnQuestRemoved
    -- (which provides questId -> GetQuestRepeatableType and may get 0 from GetCompletedQuestInfo on dailies).
    if not classified then
        if questName and questName ~= "" then
            PruneRecentQuestMap(lastUncachedCompleteByName, nowMs, true)
            lastUncachedCompleteByName[questName] = { questType = questType or 0, ms = nowMs }
        end
        return
    end

    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not charRec then return end

    UncacheJournalEntry(questName, questId)
    ClearActiveQuestNpc(charRec, questId, questName)
    if questName and questName ~= "" then
        PruneRecentQuestMap(recentlyCompletedByName, nowMs, false)
        recentlyCompletedByName[questName] = nowMs
    end
    local todayKey = DT.ResetTime.GetTodayKey(DT.server)
    RecordQuestCompleted(charRec, classified, questName, questId, todayKey)
    NotifyUI()
end

local function DoScheduledJournalSync()
    EVENT_MANAGER:UnregisterForUpdate(JOURNAL_SYNC_UPDATE_NAME)
    if not DT.DataStore or not DT.DataStore.root then return end
    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not charRec then return end
    local now = GetTimeStamp()
    local todayKey = DT.ResetTime.GetServerDayKey(DT.server, now)
    SnapshotActiveJournal(charRec, todayKey, now)
    NotifyUI()
end

local function ScheduleJournalSync()
    EVENT_MANAGER:UnregisterForUpdate(JOURNAL_SYNC_UPDATE_NAME)
    EVENT_MANAGER:RegisterForUpdate(JOURNAL_SYNC_UPDATE_NAME, JOURNAL_SYNC_DEBOUNCE_MS, DoScheduledJournalSync)
end

local function OnQuestRemoved(eventCode, isCompleted, journalIndex, questName, zoneIndex, poiIndex, questId)
    if not DT.DataStore or not DT.DataStore.root then return end

    local cached = FindCachedJournalEntry(questId, questName)
    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not charRec then
        UncacheJournalEntry(questName, questId)
        return
    end

    local resolvedQuestId = (questId and questId > 0) and questId or (cached and cached.questId) or 0
    if resolvedQuestId <= 0 and questName and questName ~= ""
        and DT.QuestCatalog and DT.QuestCatalog.ResolveQuestIdByName
    then
        local lqdId = DT.QuestCatalog.ResolveQuestIdByName(questName)
        if type(lqdId) == "number" and lqdId > 0 then
            resolvedQuestId = lqdId
        end
    end

    if isCompleted then
        local classified = cached and cached.classified
        local savedNpc = (cached and cached.npcName) or GetSavedActiveQuestNpc(charRec, resolvedQuestId, questName)

        -- Skip uncached fallback if OnQuestComplete just recorded this exact quest milliseconds ago
        local nowMs = GetGameTimeMilliseconds()
        local recentMs = (questName and questName ~= "") and recentlyCompletedByName[questName] or nil
        local justHandled = (recentMs ~= nil) and ((nowMs - recentMs) < RECENT_COMPLETE_WINDOW_MS)
        if recentMs ~= nil then
            recentlyCompletedByName[questName] = nil
        end

        -- Authoritative fallback using real questId -> GetQuestRepeatableType + GetCompletedQuestInfo
        if not classified and not justHandled and resolvedQuestId > 0 then
            local repeatType = (GetQuestRepeatableType and GetQuestRepeatableType(resolvedQuestId)) or QUEST_REPEAT_NOT_REPEATABLE
            if repeatType == QUEST_REPEAT_DAILY or repeatType == QUEST_REPEAT_REPEATABLE then
                local cName, cQuestType = "", 0
                if GetCompletedQuestInfo then
                    cName, cQuestType = GetCompletedQuestInfo(resolvedQuestId)
                end
                local resolvedQuestType = cQuestType or 0
                local uncachedEntry = (questName and questName ~= "") and lastUncachedCompleteByName[questName] or nil
                if uncachedEntry ~= nil then
                    lastUncachedCompleteByName[questName] = nil
                    if resolvedQuestType == 0 and (nowMs - (uncachedEntry.ms or 0)) < RECENT_COMPLETE_WINDOW_MS then
                        resolvedQuestType = uncachedEntry.questType or 0
                    end
                end
                local cZoneName = ""
                if GetCompletedQuestLocationInfo then
                    cZoneName = GetCompletedQuestLocationInfo(resolvedQuestId)
                end
                local zId = 0
                if zoneIndex then
                    zId = GetZoneId(zoneIndex)
                end
                local resolvedName = (cName and cName ~= "") and cName or (questName or "")
                classified = DT.QuestCatalog.ClassifyQuest({
                    questName = resolvedName,
                    name = resolvedName,
                    questId = resolvedQuestId,
                    questType = resolvedQuestType,
                    repeatType = repeatType,
                    isRepeatable = true,
                    zoneName = cZoneName,
                    zoneId = zId,
                    npcName = savedNpc or "",
                })
            end
        end

        ClearActiveQuestNpc(charRec, resolvedQuestId, questName)
        UncacheJournalEntry(questName, resolvedQuestId)
        if classified then
            local todayKey = DT.ResetTime.GetTodayKey(DT.server)
            RecordQuestCompleted(charRec, classified, questName, resolvedQuestId, todayKey)
            NotifyUI()
        end
        return
    end

    -- Quest was abandoned: clear immediately if cached, then always reconcile against the live 25-slot
    -- journal via a single-shot 50ms sync so uncached/unformatted/0-ID abandons are always reflected in /dt.
    ClearActiveQuestNpc(charRec, resolvedQuestId, questName)
    if cached and cached.classified then
        RecordQuestAbandoned(charRec, cached.classified, questName, resolvedQuestId)
    end
    UncacheJournalEntry(questName, resolvedQuestId)
    NotifyUI()
    ScheduleJournalSync()
end

local function UpdateCachedQuestReadyState(journalIndex, cached, isComplete)
    local nowReady = (isComplete == true) or IsJournalQuestReadyToTurnIn(journalIndex, cached.questType)
    if nowReady == (cached.isReadyToTurnIn == true) then
        return
    end
    cached.isReadyToTurnIn = nowReady
    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not charRec then return end
    SetQuestReadyState(charRec, cached.classified, cached.questName, cached.questId, nowReady)
    NotifyUI()
end

-- Low-overhead turn-in readiness listener: ignores untracked quests and unchanged sub-steps;
-- updates readyToTurnIn / crafting.readyCount and refreshes UI ONLY when a tracked quest flips ready state.
local function OnQuestAdvanced(eventCode, journalIndex, questName, isPushed, isComplete, mainStepChanged)
    if not IsValidQuestIndex(journalIndex) then return end
    if not DT.DataStore or not DT.DataStore.root then return end

    local questId = (GetJournalQuestId and GetJournalQuestId(journalIndex)) or 0
    local cached = FindCachedJournalEntry(questId, questName)
    if cached then
        UpdateCachedQuestReadyState(journalIndex, cached, isComplete)
        return
    end

    -- Uncached quest: ignore minor sub-condition ticks so story/non-tracked quests incur zero work
    if not isComplete and not mainStepChanged then return end

    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not charRec then return end
    local savedNpc = GetSavedActiveQuestNpc(charRec, questId, questName)
    local info = ReadJournalQuestDescriptor(journalIndex, savedNpc)
    if info.questName == "" and questName then
        info.questName = questName
        info.name = questName
    end
    local classified = DT.QuestCatalog.ClassifyQuest(info)
    if not classified then return end

    if isComplete == true then
        info.isReadyToTurnIn = true
    end
    info.classified = classified
    CacheJournalEntry(info)
    ScheduleJournalSync()
end

-- Ultra-low-overhead condition-change listener for crafting writs / quests that flip to "Deliver Goods"
-- via EVENT_QUEST_CONDITION_COUNTER_CHANGED: ignores intermediate ticks and untracked quests immediately.
local function OnQuestConditionCounterChanged(
    eventCode, journalIndex, questName, conditionText, conditionType,
    currConditionVal, newConditionVal, conditionMax, isFailCondition,
    stepOverrideText, isPushed, isQuestComplete, isConditionComplete,
    isStepHidden, isConditionCompleteStatusChanged, isConditionCompletableBySiblingStatusChanged
)
    if not isQuestComplete and not isConditionCompleteStatusChanged and not isConditionCompletableBySiblingStatusChanged then
        return
    end
    if not IsValidQuestIndex(journalIndex) then return end
    if not DT.DataStore or not DT.DataStore.root then return end

    local questId = (GetJournalQuestId and GetJournalQuestId(journalIndex)) or 0
    local cached = FindCachedJournalEntry(questId, questName)
    if not cached then return end

    UpdateCachedQuestReadyState(journalIndex, cached, isQuestComplete)
end

function I.RegisterQuestEvents()
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_QUEST_ADDED, OnQuestAdded)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_QUEST_ADVANCED, OnQuestAdvanced)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_QUEST_CONDITION_COUNTER_CHANGED, OnQuestConditionCounterChanged)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_QUEST_COMPLETE, OnQuestComplete)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_QUEST_REMOVED, OnQuestRemoved)
end

--------------------------------------------------------------------------------
-- Explicit User-Invoked Catalog ID Verification (/dt verifyids ONLY)
--------------------------------------------------------------------------------

local function FormatQuestVerifyEntry(prefix, qid)
    local qName = (GetQuestName and GetQuestName(qid)) or ""
    local done = (HasCompletedQuest and HasCompletedQuest(qid)) and "DONE" or "no"
    local nativeStr = qName ~= "" and qName or "MISSING"
    local lqdSuffix = ""
    if DT.QuestCatalog and DT.QuestCatalog.GetLibQuestDataInfo then
        local lqd = DT.QuestCatalog.GetLibQuestDataInfo(qid)
        if lqd and lqd.available then
            local enStr = (lqd.enName and lqd.enName ~= "") and lqd.enName or "MISSING"
            local repStr = lqd.repeatType ~= nil and tostring(lqd.repeatType) or "?"
            local flag = ""
            if qName == "" and enStr == "MISSING" then
                flag = " !MISSING"
            elseif qName == "" or enStr == "MISSING" then
                flag = " !PARTIAL"
            elseif lqd.localName and lqd.localName ~= "" and SafeLower(lqd.localName) ~= SafeLower(qName) then
                flag = " !MISMATCH"
            end
            lqdSuffix = string.format(" LQD(en=%s/repeat=%s%s)", enStr, repStr, flag)
        end
    end
    if prefix then
        return string.format("%s(%d)=%s[%s]%s", prefix, qid, nativeStr, done, lqdSuffix)
    end
    return string.format("%d=%s[%s]%s", qid, nativeStr, done, lqdSuffix)
end

function Trackers.VerifyCatalogIds()
    DT.Msg("--- Catalog ID Verification ---")
    local lqdLoaded = DT.QuestCatalog and DT.QuestCatalog.IsLibQuestDataAvailable
        and DT.QuestCatalog.IsLibQuestDataAvailable() or false
    DT.Msg("LibQuestData: " .. (lqdLoaded and "loaded" or "not loaded"))

    -- Crafting certification quest IDs
    local certParts = {}
    for _, craftKey in ipairs(DT.QuestCatalog.CRAFT_KEYS_ORDER) do
        local spec = DT.QuestCatalog.CRAFT_CERT_QUESTS[craftKey]
        local ids = type(spec) == "table" and spec or { spec }
        for _, qid in ipairs(ids) do
            table.insert(certParts, FormatQuestVerifyEntry(craftKey, qid))
        end
    end
    DT.Msg("Certs: " .. table.concat(certParts, "; "))

    -- Unlock quest IDs
    for unlockKey, qids in pairs(DT.QuestCatalog.UNLOCK_QUESTS) do
        local parts = {}
        for _, qid in ipairs(qids) do
            table.insert(parts, FormatQuestVerifyEntry(nil, qid))
        end
        DT.Msg("Unlock " .. unlockKey .. ": " .. table.concat(parts, "; "))
    end

    -- Companion intro quest IDs
    local compParts = {}
    for _, comp in ipairs(Trackers.COMPANION_CATALOG) do
        if comp.introQuestId then
            table.insert(compParts, FormatQuestVerifyEntry(comp.key, comp.introQuestId))
        end
    end
    DT.Msg("Companions: " .. table.concat(compParts, "; "))

    -- Dragonguard Operative achievement IDs
    local achParts = {}
    if type(GetAchievementInfo) == "function" then
        for _, achId in ipairs(DT.QuestCatalog.DRAGONGUARD_OPERATIVE_IDS or {}) do
            local achName, _, _, _, completed = GetAchievementInfo(achId)
            table.insert(achParts, string.format("%d=%s[%s]", achId, (achName and achName ~= "") and achName or "MISSING", completed and "DONE" or "no"))
        end
    end
    DT.Msg("DG Operative Ach: " .. table.concat(achParts, "; "))

    -- Skill line IDs & passive ability IDs
    local skParts = {}
    for _, target in ipairs(I.SKILL_TARGETS or {}) do
        local sName = (target.skillLineId and GetSkillLineNameById and GetSkillLineNameById(target.skillLineId)) or ""
        table.insert(skParts, string.format("%s(%d)=%s", target.key, target.skillLineId or 0, sName ~= "" and sName or "MISSING"))
    end
    DT.Msg("SkillLines: " .. table.concat(skParts, "; "))

    local abParts = {}
    local ssId = I.SHADOWY_SUPPLIER_ABILITY_ID
    local ssName = (GetAbilityName and GetAbilityName(ssId)) or ""
    table.insert(abParts, string.format("shadowy(%d)=%s", ssId, ssName ~= "" and ssName or "MISSING"))
    for _, trade in ipairs(I.HIRELING_TRADES or {}) do
        local aName = (GetAbilityName and GetAbilityName(trade.abilityId)) or ""
        table.insert(abParts, string.format("%s(%d)=%s", trade.key, trade.abilityId or 0, aName ~= "" and aName or "MISSING"))
    end
    DT.Msg("Passives: " .. table.concat(abParts, "; "))
end
