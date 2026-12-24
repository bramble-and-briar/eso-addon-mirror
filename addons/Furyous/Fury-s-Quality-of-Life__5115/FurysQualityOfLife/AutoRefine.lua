-- Fury's Quality of Life - Auto refine (2026.12.13.04)
-- When the player opens a blacksmithing, clothing, woodworking or jewelry station, the raw
-- materials of that craft are refined, a batch at a time within the game's limits, through the
-- game's own refine call. It only runs at a station the player opened, and only when every check
-- the player kept on passes; a check that stops it says so in one chat line per visit.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "AutoRefine"
local METICULOUS_DISASSEMBLY = 83   -- champion skill id (Craft tree)

-- the craft's extraction passive: its bonus and the ability that names it in chat
local EXTRACTION = {
    [CRAFTING_TYPE_BLACKSMITHING] = { bonus = NON_COMBAT_BONUS_BLACKSMITHING_EXTRACT_LEVEL, ability = 48165 },
    [CRAFTING_TYPE_CLOTHIER] = { bonus = NON_COMBAT_BONUS_CLOTHIER_EXTRACT_LEVEL, ability = 48195 },
    [CRAFTING_TYPE_WOODWORKING] = { bonus = NON_COMBAT_BONUS_WOODWORKING_EXTRACT_LEVEL, ability = 48180 },
    [CRAFTING_TYPE_JEWELRYCRAFTING] = { bonus = NON_COMBAT_BONUS_JEWELRYCRAFTING_EXTRACT_LEVEL, ability = 103645 },
}
local EXTRACTION_MAX = 4
-- 2026.12.13.15: enchanting's extraction passive (Runestone Extraction) has 3 ranks
local ENCHANT_EXTRACTION = { bonus = NON_COMBAT_BONUS_ENCHANTING_DECONSTRUCTION_UPGRADE, ability = 46769, max = 3 }
local BUSY_RETRY_MS = 500
local BUSY_GIVE_UP_MS = 30000

local CRAFT_NAMES = {
    [CRAFTING_TYPE_BLACKSMITHING] = GetString(SI_FURYSQUALITYOFLIFE_BLACKSMITHING),
    [CRAFTING_TYPE_CLOTHIER] = GetString(SI_FURYSQUALITYOFLIFE_CLOTHING),
    [CRAFTING_TYPE_WOODWORKING] = GetString(SI_FURYSQUALITYOFLIFE_WOODWORKING),
    [CRAFTING_TYPE_JEWELRYCRAFTING] = GetString(SI_FURYSQUALITYOFLIFE_JEWELRY),
}

local FREE_SLOTS = 5

local craft = nil        -- the craft of the station open now, nil when none
local refined = nil      -- what this visit refined: link -> count, in order
local order = nil
local batches, stopped = 0, false

local function Say(text, kind)
    QOL.Msg(text, "refine", kind)
end

-- 2026.12.13.12 (Albert: say if it ran and, if not, why): every visit ends with a colored line.
-- Green = ran, yellow = waiting, red = didn't run (important, so chat levels and pop-ups apply).
local function Ran(text) Say("|c" .. QOL.Theme.HEX.GOOD .. text .. "|r", "minor") end
local function Waiting(text) Say("|c" .. QOL.Theme.HEX.WARN .. text .. "|r", "minor") end
local function DidNot(text) Say("|c" .. QOL.Theme.HEX.BAD .. text .. "|r", "imp") end
-- 2026.12.13.19 (Albert: Important = you need to act or something broke): red too, but informational
-- when it didn't run because of your own setting or choice (passive not maxed, Not now, you left)
local function Skipped(text) Say("|c" .. QOL.Theme.HEX.BAD .. text .. "|r", "minor") end

-- 2026.12.13.05: shared with auto deconstruct
-- 2026.12.13.08 (Albert): Meticulous Disassembly is a passive Craft star, not a slottable one, so the
-- check is its points: nil when maxed, else the reason for the "blocked" line.
local function MeticulousShort()
    local spent = GetNumPointsSpentOnChampionSkill(METICULOUS_DISASSEMBLY)
    local most = GetChampionSkillMaxPoints(METICULOUS_DISASSEMBLY)
    if spent >= most then return nil end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_STAR_IS_NOT_MAXED_POINTS), GetChampionSkillName(METICULOUS_DISASSEMBLY), tostring(spent), tostring(most))
end

-- 2026.12.13.14 (Albert: never wait for a hand-in, writs are turned in elsewhere): only a "craft
-- this" step counts. The delivery step that follows is tied to the same craft, so it kept the wait
-- going until the writ was handed in.
local CRAFT_STEPS = {
    [QUEST_CONDITION_TYPE_CRAFT_ITEM] = true,
    [QUEST_CONDITION_TYPE_CRAFT_RANDOM_WRIT_ITEM] = true,
}

-- What one writ step is: its text, whether it is done, its craft, and whether it holds the wait.
local function WritStep(quest, condition, craftType)
    local text, _, _, _, isComplete, _, _, conditionType = GetJournalQuestConditionInfo(quest, 1, condition, false)
    local _, _, writCraft = GetQuestConditionMasterWritInfo(quest, 1, condition)
    if not writCraft then
        _, _, writCraft = GetQuestConditionItemInfo(quest, 1, condition)
    end
    local counts = not isComplete and CRAFT_STEPS[conditionType] == true and writCraft == craftType
    return zo_strformat("<<1>>", text), isComplete, writCraft, conditionType, counts
end

-- The text of a "craft this" step for this craft that is not made yet, or nil when there is none.
local function HasWrit(craftType)
    for quest = 1, GetNumJournalQuests() do
        if GetJournalQuestType(quest) == QUEST_TYPE_CRAFTING then
            for condition = 1, GetJournalQuestNumConditions(quest, 1) do
                local text, _, _, _, counts = WritStep(quest, condition, craftType)
                if counts then return text end
            end
        end
    end
    return nil
end

-- /qol writcheck: every step of every crafting writ, and whether it holds auto refine and auto
-- deconstruct at the station open now (or at no station).
function QOL.WritCheck()
    local here = GetCraftingInteractionType()
    local any = false
    for quest = 1, GetNumJournalQuests() do
        if GetJournalQuestType(quest) == QUEST_TYPE_CRAFTING then
            any = true
            QOL.Msg(zo_strformat("<<1>>", GetJournalQuestName(quest)) .. ":")
            for condition = 1, GetJournalQuestNumConditions(quest, 1) do
                local text, isComplete, writCraft, conditionType, counts = WritStep(quest, condition, here)
                local craftName = CRAFT_NAMES[writCraft] or (writCraft == CRAFTING_TYPE_ENCHANTING and "enchanting") or tostring(writCraft)
                QOL.Msg("  " .. text .. " | " .. (isComplete and "done" or "not done") .. ", craft " .. craftName
                    .. ", step type " .. tostring(conditionType) .. (CRAFT_STEPS[conditionType] and " (craft step)" or " (not a craft step)")
                    .. (counts and " | WAITS here" or ""))
            end
        end
    end
    if not any then QOL.Msg("No crafting writs in your journal.") end
end

-- 2026.12.13.06 (Albert: wait for the writ, don't skip): `fn` runs once the writ items for this
-- craft are made, checked after each craft and each quest step change while the station is open.
local WRIT_EVENT = QOL.name .. "WritWait"
local waiters = {}

local function StopListening()
    if next(waiters) then return end
    EVENT_MANAGER:UnregisterForEvent(WRIT_EVENT, EVENT_CRAFT_COMPLETED)
    EVENT_MANAGER:UnregisterForEvent(WRIT_EVENT, EVENT_QUEST_CONDITION_COUNTER_CHANGED)
end

local function CheckWaiters()
    -- a moment for the journal to catch up with the craft
    zo_callLater(function()
        for key, w in pairs(waiters) do
            if not HasWrit(w.craft) then
                waiters[key] = nil
                w.fn()
            end
        end
        StopListening()
    end, 800)
end

-- Returns true when it waits (fn runs later), false when there is nothing to wait for.
local function WhenWritDone(key, craftType, fn)
    if not HasWrit(craftType) then return false end
    waiters[key] = { craft = craftType, fn = fn }
    EVENT_MANAGER:RegisterForEvent(WRIT_EVENT, EVENT_CRAFT_COMPLETED, CheckWaiters)
    EVENT_MANAGER:RegisterForEvent(WRIT_EVENT, EVENT_QUEST_CONDITION_COUNTER_CHANGED, CheckWaiters)
    return true
end

local function StopWritWait(key)
    waiters[key] = nil
    StopListening()
end

local function ExtractionMaxed(craftType)
    local extraction, max = EXTRACTION[craftType], EXTRACTION_MAX
    if craftType == CRAFTING_TYPE_ENCHANTING then extraction, max = ENCHANT_EXTRACTION, ENCHANT_EXTRACTION.max end
    if not extraction or GetNonCombatBonus(extraction.bonus) >= max then return true end
    return false, zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_EXTRACTION_IS_NOT_MAXED), GetAbilityName(extraction.ability))
end

-- 2026.12.13.15: true while the game, or the crafting library a writ crafter uses, is still
-- crafting. Starting then gets nothing done, so auto refine and deconstruct wait for it.
local function CraftBusy()
    if ZO_CraftingUtils_IsPerformingCraftProcess() then return true end
    local llc = LibLazyCrafting
    return type(llc) == "table" and type(llc.IsPerformingCraftProcess) == "function"
        and llc:IsPerformingCraftProcess() == true
end

-- 2026.12.13.15: which craft deconstructs this item (the assistant takes all of them)
local DECON_CRAFTS = { CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_WOODWORKING,
    CRAFTING_TYPE_JEWELRYCRAFTING, CRAFTING_TYPE_ENCHANTING }
local function CraftOfItem(bag, slot)
    for _, c in ipairs(DECON_CRAFTS) do
        if CanItemBeDeconstructed(bag, slot, c) then return c end
    end
    return nil
end

QOL.CraftChecks = {
    CraftBusy = CraftBusy,
    CraftOfItem = CraftOfItem,
    BUSY_RETRY_MS = BUSY_RETRY_MS,
    BUSY_GIVE_UP_MS = BUSY_GIVE_UP_MS,
    MeticulousShort = MeticulousShort,
    HasWrit = HasWrit,
    WhenWritDone = WhenWritDone,
    StopWritWait = StopWritWait,
    ExtractionMaxed = ExtractionMaxed,
    CRAFT_NAMES = CRAFT_NAMES,
    FREE_SLOTS = FREE_SLOTS,
}

-- nil when auto refine may run here, else the reason for the "blocked" line (and true when the
-- reason is bag room, the one that is important)
local function BlockedBecause(craftType)
    local sv = QOL.SV()
    if sv.refineNeedMeticulous then
        local why = MeticulousShort()
        if why then return why end
    end
    if sv.refineNeedExtraction then
        local maxed, why = ExtractionMaxed(craftType)
        if not maxed then return why end
    end
    if sv.refineNeedRoom and not IsESOPlusSubscriber() then
        local free = GetNumBagFreeSlots(BAG_BACKPACK)
        if free < FREE_SLOTS then
            return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_ONLY_N_FREE_BAG_SLOTS), tostring(free)), true
        end
    end
    return nil
end

local function Refinable(bag, slot, perTurn)
    if not CanItemBeRefined(bag, slot, craft) then return 0 end
    if IsItemPlayerLocked(bag, slot) then return 0 end
    -- jewelry grains are the coloured (better than Normal) raw jewelry materials
    if QOL.SV().refineSkipGrains and craft == CRAFTING_TYPE_JEWELRYCRAFTING
        and GetItemFunctionalQuality(bag, slot) > ITEM_FUNCTIONAL_QUALITY_NORMAL then
        return 0
    end
    local stack = GetSlotStackSize(bag, slot)
    return zo_floor(stack / perTurn) * perTurn
end

-- Everything that can be refined now, backpack and craft bag.
local function Collect()
    local perTurn = GetRequiredSmithingRefinementStackSize()
    local list = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local amount = Refinable(BAG_BACKPACK, slot, perTurn)
        if amount > 0 then list[#list + 1] = { bag = BAG_BACKPACK, slot = slot, amount = amount } end
    end
    local slot = GetNextVirtualBagSlotId(nil)
    while slot do
        local amount = Refinable(BAG_VIRTUAL, slot, perTurn)
        if amount > 0 then list[#list + 1] = { bag = BAG_VIRTUAL, slot = slot, amount = amount } end
        slot = GetNextVirtualBagSlotId(slot)
    end
    return list, perTurn
end

local function Report()
    if not order then return end
    if #order == 0 then
        if not stopped then Ran(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_RAN_NOTHING_TO_REFINE)) end
        return
    end
    local parts = {}
    for _, link in ipairs(order) do
        if refined[link] > 0 then parts[#parts + 1] = link .. " x" .. refined[link] end   -- 2026.12.23.06: not a refused batch
    end
    Ran(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_RAN_LIST), table.concat(parts, ", ")))
end

-- One batch: as much as the game takes in one go. Returns true when a batch was sent,
-- "busy" while crafting is still going (2026.12.13.15: was false, which ended the run).
local sentBatch   -- 2026.12.23.06: { [link] = amount } of the batch the game has not answered yet

-- 2026.12.23.06 (full review A6): a batch the game refused comes off the report again.
local function UncountBatch()
    if not sentBatch then return end
    for link, amount in pairs(sentBatch) do
        if refined and refined[link] then refined[link] = refined[link] - amount end
    end
    sentBatch = nil
end

local function NextBatch()
    if not craft then return false end
    if CraftBusy() then return "busy" end
    -- the bag can fill up between batches when refined materials land in it
    if QOL.SV().refineNeedRoom and not IsESOPlusSubscriber() and GetNumBagFreeSlots(BAG_BACKPACK) < FREE_SLOTS then
        stopped = true
        local free = GetNumBagFreeSlots(BAG_BACKPACK)
        if batches == 0 then
            DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_DIDN_T_RUN_ONLY_N_FREE_BAG_SLOTS), tostring(free)))
        elseif batches == 1 then
            DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_STOPPED_AFTER_1_BATCH_ONLY_N_FREE), tostring(free)))
        else
            DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_STOPPED_AFTER_N_BATCHES_ONLY_N_FREE), tostring(batches), tostring(free)))
        end
        return false
    end
    local list, perTurn = Collect()
    if #list == 0 then return false end
    local turnsLeft, slotsLeft = MAX_ITERATIONS_PER_DECONSTRUCTION, MAX_ITEM_SLOTS_PER_DECONSTRUCTION
    PrepareDeconstructMessage()
    local any = false
    local sent = {}
    for _, item in ipairs(list) do
        if turnsLeft <= 0 or slotsLeft <= 0 then break end
        local amount = zo_min(item.amount, turnsLeft * perTurn)
        local link = GetItemLink(item.bag, item.slot, LINK_STYLE_BRACKETS)
        if AddItemToDeconstructMessage(item.bag, item.slot, amount) then
            any = true
            turnsLeft = turnsLeft - amount / perTurn
            slotsLeft = slotsLeft - 1
            if not refined[link] then
                refined[link] = 0
                order[#order + 1] = link
            end
            refined[link] = refined[link] + amount
            sent[link] = (sent[link] or 0) + amount
        else
            break
        end
    end
    if any then
        sentBatch = sent
        -- 2026.12.23.06: the game says at once when it does not take the batch
        if not SendDeconstructMessage() then
            UncountBatch()
            return false
        end
        batches = batches + 1
    end
    return any
end

local function Finish()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_CRAFT_COMPLETED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_CRAFT_FAILED)
    sentBatch = nil
    Report()
    refined, order = nil, nil
    -- 2026.12.13.05: auto deconstruct waits for auto refine to finish
    if QOL.AutoDeconAfterRefine then QOL.AutoDeconAfterRefine() end
end

local writWaiting = false

-- 2026.12.13.05: true while auto refine is working (or waiting for a writ) at this station
function QOL.AutoRefineBusy() return refined ~= nil or writWaiting end
function QOL.AutoRefineWritWaiting() return writWaiting end

-- 2026.12.13.15: one step at a time; a newer Schedule replaces an older one, so crafts from
-- other addons can't start a second chain. While crafting is busy it tries again every half second.
local tick, busySince = 0, nil
local Schedule
local function Step()
    if not refined then return end
    local r = NextBatch()
    if r == "busy" then
        local now = GetGameTimeMilliseconds()
        busySince = busySince or now
        if now - busySince < BUSY_GIVE_UP_MS then
            Schedule(BUSY_RETRY_MS)
            return
        end
        stopped = true
        if batches == 0 then
            DidNot(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_DIDN_T_RUN_THE))
        else
            if batches == 1 then
                DidNot(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_STOPPED_AFTER_1_BATCH_STATION_STILL_CRAFTING))
            else
                DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_STOPPED_AFTER_N_BATCHES_STATION_STILL_CRAFTING), tostring(batches)))
            end
        end
        busySince = nil
        Finish()
        return
    end
    busySince = nil
    if not r then Finish() end
end
Schedule = function(ms)
    tick = tick + 1
    local mine = tick
    zo_callLater(function() if mine == tick then Step() end end, ms)
end

local function OnCraftCompleted()
    sentBatch = nil
    -- a moment for the bags to update before the next batch is collected
    Schedule(300)
end

-- 2026.12.23.06 (full review A6): the game refused our batch after it was sent. No "craft
-- completed" follows, so the run used to hang (and auto deconstruct never started after it).
local function OnCraftFailed()
    if not refined or not sentBatch then return end   -- not our batch
    UncountBatch()
    tick = tick + 1   -- a step already scheduled does nothing
    Finish()
end

local function OnStationOpened(_, craftType, _, craftMode)
    if not EXTRACTION[craftType] then return end   -- not one of the four smithing crafts
    -- 2026.12.13.05: never at a deconstruction assistant
    if ZO_Smithing_IsUniversalDeconstructionCraftingMode(craftMode) then return end
    craft = craftType
    -- 2026.12.13.14: the checks come first, so a failed one says so at once instead of hiding
    -- behind the writ wait
    local early, room = BlockedBecause(craftType)
    if early then
        local line = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_DIDN_T_RUN_REASON), early)
        if room then DidNot(line) else Skipped(line) end
        return
    end
    local function Begin()
        writWaiting = false
        if not craft then return end
        local reason, room = BlockedBecause(craft)
        if reason then
            local line = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_DIDN_T_RUN_REASON), reason)
            if room then DidNot(line) else Skipped(line) end
            if QOL.AutoDeconAfterRefine then QOL.AutoDeconAfterRefine() end
            return
        end
        refined, order = {}, {}
        batches, stopped = 0, false
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFT_COMPLETED, OnCraftCompleted)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFT_FAILED, OnCraftFailed)
        busySince = nil
        -- after the station's own screens are up
        Schedule(500)
    end
    -- 2026.12.13.06: a writ for this craft goes first; auto refine starts once its items are made
    local step = HasWrit(craftType)
    if step and WhenWritDone("refine", craftType, Begin) then
        writWaiting = true
        Waiting(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_WAITING_FOR_WRIT), CRAFT_NAMES[craftType], step))
        return
    end
    Begin()
end

local function OnStationClosed()
    if writWaiting and craft then
        Skipped(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_DIDN_T_RUN_YOU_LEFT_BEFORE_WRIT), CRAFT_NAMES[craft]))
    end
    craft = nil
    writWaiting = false
    StopWritWait("refine")
    tick = tick + 1   -- drops any step still scheduled
    if refined and busySince and batches == 0 then
        stopped = true
        Skipped(GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_DIDN_T_RUN_YOU_2))
    end
    busySince = nil
    if refined then Finish() end
end

-- Listens only while the switch is on.
local listening = false
function QOL.RefreshAutoRefine()
    local on = QOL.SV().autoRefine == true
    if on == listening then return end
    listening = on
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT, OnStationOpened)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_END_CRAFTING_STATION_INTERACT, OnStationClosed)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_END_CRAFTING_STATION_INTERACT)
        OnStationClosed()
    end
end
