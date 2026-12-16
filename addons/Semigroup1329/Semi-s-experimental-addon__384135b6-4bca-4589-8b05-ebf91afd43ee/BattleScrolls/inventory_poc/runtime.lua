if not BattleScrollsEnvironment.enabled then return end

---@class InventoryPocLootEntry
---@field name string
---@field quantity number
---@field icon string
---@field link string|nil
---@field quality number|nil
---@field lootType number|nil
---@field stolen boolean|nil
---@field currencyType number|nil
---@field questItemId number|nil
---@field antiquityId number|nil
---@field tributePatronId number|nil
---@field tributeCardIndex number|nil

---@class InventoryPocLogDetails
---@field slot number
---@field uniqueId string
---@field stack number
---@field vendorUnit number
---@field marketUnit number|nil
---@field styleMaterialLink string
---@field styleMaterialUnit number|nil
---@field traitMaterialLink string
---@field traitMaterialUnit number|nil
---@field improvementMaterialLink string|nil
---@field improvementMaterialUnit number|nil
---@field gearSaleMinimum number|nil

---@class InventoryPocLogEntry
---@field timestamp number
---@field character string
---@field action InventoryPocAction
---@field result 'done'|'uncertain'|'deferred'
---@field itemLink string
---@field itemId number
---@field quantity number
---@field gold number|nil
---@field reason InventoryPocReason|'priceCheck'|nil Includes saved green-price checks from earlier versions
---@field fromBag number
---@field toBag number|nil
---@field companionId number|nil
---@field guildId number|nil
---@field askingPrice number|nil
---@field fee number|nil
---@field buildName string|nil
---@field setupName string|nil
---@field buildIssue InventoryPocBuildIssue|nil
---@field details InventoryPocLogDetails|nil Absent on older entries
---@field discount number|nil Listing multiplier at the time of posting
---@field marketIssue InventoryPocMarketIssue|nil
---@field contents InventoryPocLootEntry[]|nil
---@field noticeKey string|nil Deferred notices with the same key are recorded once while the log retains them
---@field unread boolean|nil Set on problems until the log screen has shown them
---@class InventoryPocPending
---@field item InventoryPocItem
---@field action InventoryPocAction
---@field quantity number
---@field started number
---@field character string
---@field sourceTotal number
---@field toBag number|nil
---@field toSlot number|nil
---@field toCount number|nil
---@field destinationTotal number|nil
---@field companionId number|nil
---@field receipt boolean|nil
---@field conflicted boolean|nil
---@field gold number|nil
---@field guildId number|nil
---@field askingPrice number|nil
---@field fee number|nil
---@field reason InventoryPocReason|nil
---@field discount number|nil
---@field returned boolean|nil A listing of stock that already came back unsold
---@field finished boolean|nil Batch entries remain until the whole batch is reconciled
---@field useAttempts number|nil
---@field retryAt number|nil
---@field contents InventoryPocLootEntry[]|nil
---@class InventoryPocBatch
---@field action 'sell'|'deconstruct'|'equip'
---@field entries InventoryPocPending[]
---@field totals table<string, number> Bag/link totals before any requests were sent
---@class InventoryPocPass
---@field reserved table<string, boolean>
---@field backpack InventoryPocItem[]
---@field bank InventoryPocItem[]|nil
---@field worn InventoryPocItem[]|nil
---@field companionWorn InventoryPocItem[]|nil
---@class InventoryPocSaved
---@field enabled boolean
---@field log InventoryPocLogEntry[]
---@field reports InventoryPocSnapshot[]
---@field companions table<number, InventoryPocItem[]>
---@field builds table<string, InventoryPocBuildState>
---@field returns InventoryPocReturnsSaved
---@field quotes table<string, InventoryPocCachedQuote>
---@field quotesRevision number|nil `QUOTES_REVISION` the quotes were remembered under
---@field listings table<number, InventoryPocGuildListings> Listing counts as last read at a guild store
---@field coffers InventoryPocCofferSaved
---@field unread boolean|nil
---@field pending InventoryPocPending|nil
---@field batch InventoryPocBatch|nil
---@class InventoryPocSavedRoot
---@field accounts table<string, table<string, InventoryPocSaved>>

---@class InventoryPocRuntime
---@field saved InventoryPocSaved|nil
---@field enabled boolean
---@field registered boolean
---@field dirty boolean
---@field craftOpen boolean
---@field blocked table<string, boolean>
---@field useBlocked boolean The last pass left a pack use waiting until the player is idle on the HUD
---@field revision number
---@field lastInteraction number|nil
---@field ownVendorSale boolean|nil
---@field ownDeconstruction boolean|nil
---@field externalSaleUntil number|nil
---@field nextUseAt number|nil
---@field useRetryAt number|nil
---@field cancelled boolean
---@field visitFinished boolean Automation has handed this service visit back to the player
local poc = {
    enabled = false, registered = false, dirty = false, craftOpen = false,
    blocked = {}, useBlocked = false, revision = 0, cancelled = false, visitFinished = false,
}
BattleScrolls.inventoryPoc = poc

local facts = BattleScrolls.inventoryPocFacts
local policy = BattleScrolls.inventoryPocPolicy
local EVENT_NAME = 'BattleScrollsInventoryPoc'
local PROBE_EVENT_NAME = EVENT_NAME .. 'Probe'
local PROBE_BATCH_SIZE = 5
local ACCOUNTS = { ['@Semigroup'] = true, ['@Semigroup1329'] = true }
local MAX_LOG = 200
local INITIALIZE_DELAY_MS, START_DELAY_MS = 2000, 1000
local HELD_REPORT_DELAY_MS = 3000
local WORK_INTERVAL_MS, IDLE_INTERVAL_MS = 400, 1000
---A world interaction the player just attempted gets this long before a pack use may interrupt it.
local INTERACT_HOLD_MS = 2500
---@type table<number, boolean> Bags whose contents feed decisions, reservations or returns
local SCANNED_BAGS = { [BAG_BACKPACK] = true, [BAG_WORN] = true, [BAG_BANK] = true,
    [BAG_SUBSCRIBER_BANK] = true, [BAG_COMPANION_WORN] = true }
local startupCancelled = false
---@type number|nil
local updateInterval
---@type fun()
local update
---@type Fiber|nil
local startFiber
---@type Fiber|nil
local workFiber
---@type InventoryPocPass|nil
local workPass
---True from a service visit's start until its interaction ends; loot windows are not visits.
local visiting = false
---@type Fiber|nil
local probeFiber
---@type Fiber|nil
local useRetryFiber
local followupRequested = false
---@type number|nil Companion captured when this menu visit began
local companionVisitId
---@type table<string, boolean> Items handled manually during this bank visit, including split/merged stacks
local manualBankItems = {}
---@type table<string, boolean> One binding attempt per missing collection slot during a visit
local collectionAttempts = {}

---@param interval number
local function setUpdateInterval(interval)
    if not poc.enabled or updateInterval == interval then return end
    updateInterval = interval
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME)
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME, interval, update)
end

-- Schedule the next frame, coalescing receipts and bag events. The slower
-- watcher is only a timeout/state fallback, never a delay between operations.
local function resumeWork()
    if not poc.enabled then return end
    if (poc.cancelled or poc.visitFinished) and not (poc.saved.pending or poc.saved.batch
        or next(BattleScrolls.inventoryPocReturns.claims)) then return end
    followupRequested = true
    setUpdateInterval(0)
end

local function cancelUseRetry()
    if useRetryFiber then useRetryFiber:Cancel(); useRetryFiber = nil end
    poc.useRetryAt = nil
end

---@param deadline number
local function scheduleUseRetry(deadline)
    if poc.useRetryAt and poc.useRetryAt <= deadline then return end
    cancelUseRetry()
    poc.useRetryAt = deadline
    useRetryFiber = LibEffect.Async(function()
        LibEffect.SleepUntil(deadline):Await()
        useRetryFiber, poc.useRetryAt = nil, nil
        poc.resume()
    end):Run()
end

---@param pending InventoryPocPending
local function refreshChangedSlots(pending)
    if not workPass then return end
    local function refresh(items, bag, slot)
        if not items then return end
        local current = facts.item(bag, slot, workPass.reserved)
        for index, item in ipairs(items) do
            if item.bag == bag and item.slot == slot then
                if current then items[index] = current else table.remove(items, index) end
                return
            end
        end
        if current then items[#items + 1] = current end
    end
    refresh(pending.item.bag == BAG_BACKPACK and workPass.backpack or workPass.bank, pending.item.bag, pending.item.slot)
    if pending.toBag then
        local items = pending.toBag == BAG_COMPANION_WORN and workPass.companionWorn
            or (pending.toBag == BAG_BACKPACK and workPass.backpack or workPass.bank)
        refresh(items, pending.toBag, pending.toSlot)
    end
end

local function cancelStart()
    if startFiber then startFiber:Cancel(); startFiber = nil end
end

---A pass holding bank bags has one table per item across the pack and both
---bank bags. Bank and deconstruction visits discard and rebuild it after
---every batch.
local bankPassDiscarded = false

local function dropPass()
    if workPass and workPass.bank then bankPassDiscarded = true end
    workPass = nil
end

local function cancelPass()
    if workFiber then workFiber:Cancel(); workFiber = nil end
    dropPass()
end

---Run inside the work fiber before scanning. A discarded bank pass is
---reclaimed before its replacement allocates, as market pages are; smaller
---backpack passes leave the incremental cycles requested after each step.
local function reclaimDiscardedPass()
    if not bankPassDiscarded then return end
    bankPassDiscarded = false
    BattleScrolls.gc:CollectFullAsync():Await()
end

local function cancelProbe()
    EVENT_MANAGER:UnregisterForUpdate(PROBE_EVENT_NAME)
    if probeFiber then probeFiber:Cancel(); probeFiber = nil end
end

---The prices a decision was made at: saved with each log entry and shown
---for a pack item.
---@param item InventoryPocItem
---@return InventoryPocLogDetails
function poc.logDetails(item)
    return { slot = item.slot, uniqueId = item.uniqueId, stack = item.stack,
        vendorUnit = item.vendorUnit, marketUnit = item.marketUnit,
        styleMaterialLink = item.styleMaterialLink, styleMaterialUnit = item.styleMaterialUnit,
        traitMaterialLink = item.traitMaterialLink, traitMaterialUnit = item.traitMaterialUnit,
        improvementMaterialLink = item.improvementMaterialLink, improvementMaterialUnit = item.improvementMaterialUnit,
        gearSaleMinimum = item.kind == 'gear' and item.tradeable and policy.gearSaleMinimum(item) or nil }
end

---@param item InventoryPocItem
---@return string
local function itemKey(item)
    return tostring(item.bag) .. ':' .. tostring(item.slot) .. ':' .. item.uniqueId .. ':' .. item.link
end

---@type table<string, InventoryPocPending>
local openRetries = {}

---@param entry InventoryPocLogEntry
function poc.appendLog(entry)
    if not poc.saved then return end
    local log = poc.saved.log
    if entry.noticeKey then
        for index = #log, 1, -1 do
            if log[index].noticeKey == entry.noticeKey then return end
        end
    end
    log[#log + 1] = entry
    -- Only problems light the menu badge; deferred notices are routine.
    if entry.result == 'uncertain' then entry.unread, poc.saved.unread = true, true end
    while #log > MAX_LOG do table.remove(log, 1) end
    poc.revision = poc.revision + 1
    if BattleScrolls.inventoryPocUI then BattleScrolls.inventoryPocUI.refreshNewness() end
end

---@param pending InventoryPocPending
---@param result 'done'|'uncertain'
local function finish(pending, result)
    if pending.finished then return end
    openRetries[itemKey(pending.item)] = nil
    pending.finished = true
    if result == 'done' and pending.action == 'open' then
        BattleScrolls.inventoryPocCoffers.opened(pending.item.itemId, pending.contents)
    end
    poc.appendLog({ timestamp = GetTimeStamp(), character = pending.character, action = pending.action,
        result = result, itemLink = pending.item.link, itemId = pending.item.itemId, quantity = pending.quantity, gold = pending.gold,
        fromBag = pending.item.bag, toBag = pending.toBag, companionId = pending.companionId, guildId = pending.guildId,
        askingPrice = pending.askingPrice, fee = pending.fee, reason = pending.reason,
        details = poc.logDetails(pending.item), discount = pending.discount, contents = pending.contents })
    if result == 'uncertain' then poc.blocked[itemKey(pending.item)] = true end
    if result == 'done' and pending.action == 'list' and pending.returned then
        BattleScrolls.inventoryPocReturns.relisted(pending.item)
    end
    -- The bank handed over a listing a free slot can take: the player is on
    -- the way back to the guild store, so its pause after the last visit ends.
    if result == 'done' and pending.action == 'bank' and pending.toBag == BAG_BACKPACK
        and policy.decide(pending.item).action == 'list' and BattleScrolls.inventoryPocMarket.freeListingSlots() > 0 then
        BattleScrolls.inventoryPocServiceUI.resumeGuildStore()
    end
    if poc.saved.pending == pending then
        poc.saved.pending = nil
        -- Opened loot, learned recipes and binding change other slots: rescan.
        if result == 'done' and (pending.action == 'bank' or pending.action == 'destroy' or pending.action == 'list') then
            refreshChangedSlots(pending)
        else dropPass() end
    end
    poc.dirty = true
    BattleScrolls.inventoryPocReturns.requestSync()
end

---One notice per item instance and reason, kept across visits and reloads.
---@param item InventoryPocItem
---@param decision InventoryPocDecision
local function defer(item, decision)
    if decision.reason == 'price' and item.priceLoading then return end
    poc.appendLog({ timestamp = GetTimeStamp(), character = GetUnitName('player'), action = decision.action,
        result = 'deferred', itemLink = item.link, itemId = item.itemId, quantity = item.stack,
        reason = decision.reason, fromBag = item.bag, details = poc.logDetails(item),
        noticeKey = item.uniqueId .. ':' .. decision.reason })
end

---@return boolean
local function accountBankOpen()
    return IsBankOpen() and (GetBankingBag() == BAG_BANK or GetBankingBag() == BAG_SUBSCRIBER_BANK)
end

---@return InventoryPocActivity|nil
local function serviceActivity()
    local interaction = GetInteractionType()
    if IsBankOpen() then return 'bank' end
    if poc.craftOpen then return 'deconstruct' end
    if interaction == INTERACTION_VENDOR then return 'sell' end
    if interaction == INTERACTION_TRADINGHOUSE then return 'listings' end
    if interaction == INTERACTION_ARMORY then return 'armory' end
    if interaction == INTERACTION_COMPANION_MENU then return 'equip' end
end

---Keep the remaining visit under player control. Sent requests still reconcile.
function poc.finishVisit()
    poc.visitFinished = true
    poc.dirty = false
    dropPass()
end

---@param bag number
---@param slot number
---@param link string
---@return number
local function countAt(bag, slot, link)
    if GetItemLink(bag, slot, LINK_STYLE_DEFAULT) ~= link then return 0 end
    return (GetSlotStackSize(bag, slot))
end

---@param bag number
---@param link string
---@return number
local function countBag(bag, link)
    local total = 0
    for slot = 0, GetBagSize(bag) - 1 do total = total + countAt(bag, slot, link) end
    return total
end

---@param item InventoryPocItem
---@return string
local function totalKey(item)
    return tostring(item.bag) .. ':' .. item.link
end

---@param batch InventoryPocBatch
local function reconcileBatch(batch)
    if batch.action == 'equip' then
        local waiting = false
        for _, pending in ipairs(batch.entries) do
            if not pending.finished then
                local active = GetActiveCompanionDefId() == pending.companionId
                local equipped = active and facts.uniqueId(BAG_COMPANION_WORN, pending.toSlot) == pending.item.uniqueId
                    and facts.uniqueId(pending.item.bag, pending.item.slot) ~= pending.item.uniqueId
                if equipped then
                    finish(pending, 'done')
                    refreshChangedSlots(pending)
                elseif not active or GetFrameTimeMilliseconds() - pending.started > 5000 then
                    finish(pending, 'uncertain')
                    poc.finishVisit()
                else waiting = true end
            end
        end
        if not waiting then poc.saved.batch = nil end
        return
    end
    local consumed, totals, removed, bags = {}, {}, {}, {}
    for _, pending in ipairs(batch.entries) do bags[pending.item.bag] = true end
    -- Count each bag once, not once per distinct item in a large batch.
    for bag in pairs(bags) do
        for slot = 0, GetBagSize(bag) - 1 do
            local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
            if link ~= '' then
                local key = tostring(bag) .. ':' .. link
                totals[key] = (totals[key] or 0) + GetSlotStackSize(bag, slot)
            end
            if (slot + 1) % 20 == 0 then LibEffect.Yield():Await() end
        end
    end
    for index, pending in ipairs(batch.entries) do
        local item, key = pending.item, totalKey(pending.item)
        consumed[index] = countAt(item.bag, item.slot, item.link) == item.stack - pending.quantity
        if consumed[index] then removed[key] = (removed[key] or 0) + pending.quantity end
        if index % 5 == 0 then LibEffect.Yield():Await() end
    end
    local waiting = false
    for index, pending in ipairs(batch.entries) do
        if not pending.finished then
            local key = totalKey(pending.item)
            local proven = consumed[index] and pending.receipt and (totals[key] or 0) == batch.totals[key] - (removed[key] or 0)
            if pending.conflicted then finish(pending, 'uncertain')
            elseif proven then finish(pending, 'done')
            elseif GetFrameTimeMilliseconds() - pending.started > (batch.action == 'deconstruct' and 15000 or 5000) then
                finish(pending, 'uncertain')
            else waiting = true end
        end
        if index % 5 == 0 then LibEffect.Yield():Await() end
    end
    if not waiting then
        poc.saved.batch = nil
        dropPass()
    end
end

---@param candidate InventoryPocItem
---@param previous InventoryPocItem
---@return boolean
local function preferCollectionCopy(candidate, previous)
    if candidate.tradeable ~= previous.tradeable then return candidate.tradeable ~= true end
    if candidate.quality ~= previous.quality then return candidate.quality < previous.quality end
    if policy.validPrice(candidate.marketUnit) and policy.validPrice(previous.marketUnit)
        and candidate.marketUnit ~= previous.marketUnit then return candidate.marketUnit < previous.marketUnit end
    return candidate.vendorUnit < previous.vendorUnit
end

---@param action 'sell'|'deconstruct'
---@param items InventoryPocItem[]
---@param reserved table<string, boolean>
---@param building boolean|nil
---@return boolean
local function startBatch(action, items, reserved, building)
    if action == 'sell' and (GetInteractionType() ~= INTERACTION_VENDOR
        or (poc.externalSaleUntil and GetFrameTimeMilliseconds() < poc.externalSaleUntil)) then return false end
    if action == 'deconstruct' and (not poc.craftOpen or IsAwaitingCraftingProcessResponse()) then return false end
    local craft = GetCraftingInteractionType()
    local batch = { action = action, entries = {}, totals = {} } ---@type InventoryPocBatch
    for _, item in ipairs(items) do
        local key = totalKey(item)
        batch.totals[key] = (batch.totals[key] or 0) + item.stack
    end
    for index, item in ipairs(items) do
        if not poc.enabled or poc.cancelled or poc.visitFinished or IsUnitInCombat('player') or IsUnitDead('player')
            or (action == 'sell' and GetInteractionType() ~= INTERACTION_VENDOR)
            or (action == 'deconstruct' and not poc.craftOpen) then return poc.saved.batch ~= nil end
        if not poc.blocked[itemKey(item)] and not (building and item.kind == 'food')
            and policy.decide(item).action == action then
            local current = facts.item(item.bag, item.slot, reserved)
            if policy.sameItem(item, current) and not current.reserved then
                local decision = policy.decide(current)
                -- Merchants accept zero-value items; skipping them would strand them.
                local eligible = action == 'sell'
                    or action == 'deconstruct' and CanItemBeDeconstructed(item.bag, item.slot, craft ~= CRAFTING_TYPE_INVALID and craft or nil)
                if decision.action == action and eligible then
                    local pending = { item = current, action = action, quantity = policy.disposalQuantity(current), reason = decision.reason,
                        started = GetFrameTimeMilliseconds(), character = GetUnitName('player'), sourceTotal = batch.totals[totalKey(item)] }
                    batch.entries[#batch.entries + 1] = pending
                    if action == 'sell' then
                        -- Persist before submission. Receipts may arrive between
                        -- chunks; they do not cancel the remaining sales.
                        poc.saved.batch = batch
                        poc.ownVendorSale = true
                        SellInventoryItem(item.bag, item.slot, pending.quantity)
                        poc.ownVendorSale = false
                    end
                end
            end
        end
        if index % 5 == 0 then LibEffect.Yield():Await() end
    end
    if #batch.entries == 0 then return false end
    if action == 'deconstruct' then
        if not poc.craftOpen or IsAwaitingCraftingProcessResponse() then return false end
        -- Native ExtractAll prepares/adds/sends one message. Do the expensive
        -- classification above with yields, then commit without yielding: this
        -- builder is shared with the native UI and other crafting addons.
        local candidates = batch.entries
        batch.entries = {}
        poc.ownDeconstruction = true
        PrepareDeconstructMessage()
        for _, pending in ipairs(candidates) do
            local item = pending.item
            local same = countAt(item.bag, item.slot, item.link) == item.stack
                and facts.uniqueId(item.bag, item.slot) == item.uniqueId
            if same and not IsItemPlayerLocked(item.bag, item.slot) and not IsItemInArmory(item.bag, item.slot)
                and CanItemBeDeconstructed(item.bag, item.slot, craft ~= CRAFTING_TYPE_INVALID and craft or nil) then
                if not AddItemToDeconstructMessage(item.bag, item.slot, pending.quantity) then break end
                pending.started = GetFrameTimeMilliseconds()
                batch.entries[#batch.entries + 1] = pending
            end
        end
        local sent = false
        if #batch.entries > 0 then
            poc.saved.batch = batch
            sent = SendDeconstructMessage()
        end
        poc.ownDeconstruction = false
        if not sent then
            for _, pending in ipairs(batch.entries) do finish(pending, 'uncertain') end
            poc.saved.batch = nil
            return false
        end
    end
    return true
end

---@param item InventoryPocItem
---@param bags number[]
---@return number|nil, number|nil, number|nil, number|nil
local function destination(item, bags)
    for _, bag in ipairs(bags) do
        for slot = 0, GetBagSize(bag) - 1 do
            if GetItemLink(bag, slot, LINK_STYLE_DEFAULT) == item.link then
                local count, maxStack = GetSlotStackSize(bag, slot)
                if count < maxStack then return bag, slot, count, maxStack - count end
            end
        end
    end
    for _, bag in ipairs(bags) do
        local slot = FindFirstEmptySlotInBag(bag)
        if slot ~= nil then return bag, slot, 0, item.maxStack end
    end
end

---@return number[]
local function bankBags()
    return IsESOPlusSubscriber() and { BAG_BANK, BAG_SUBSCRIBER_BANK } or { BAG_BANK }
end

---The reticle offers a world interaction: a door, node, chest, skyshard or NPC.
---UseItem and the loot window cancel interactions the player starts, so a
---player facing one is about to act and pack uses wait.
---@return boolean
local function facingInteractable()
    if not GetGameCameraInteractableInfo() then return false end
    local action, _, blocked, _, additionalInfo = GetGameCameraInteractableActionInfo()
    return action ~= nil and not blocked and additionalInfo ~= ADDITIONAL_INTERACT_INFO_EMPTY
end

---The radial menu that opened last. ESO shows one at a time and keeps it in a
---file local, so the class's Show is where every wheel passes, other addons' included.
---@type ZO_RadialMenu|nil
local lastWheel

---A quick wheel is up. The loot window is an interaction, and an interaction
---closes an open wheel as if the player had picked the entry it points at.
---@return boolean
local function usingWheel()
    return lastWheel ~= nil and lastWheel:IsShown()
end

---@return boolean
local function canUseFromPack()
    ---@diagnostic disable-next-line: undefined-field -- ZO_SceneManager_Base defines IsShowingBaseScene
    local showingHud = SCENE_MANAGER:IsShowingBaseScene()
    return GetInteractionType() == INTERACTION_NONE and not IsInteractionPending()
        and not IsPlayerInteractingWithObject() and not IsPlayerMoving() and not IsPlayerTryingToMove()
        and not IsUnitSwimming('player') and not IsUnitInCombat('player') and not IsUnitDead('player')
        and not IsLooting() and not IsInteractionUsingInteractCamera() and showingHud
        and not facingInteractable() and not usingWheel()
end

---@param item InventoryPocItem
---@return number
local function useDelay(item)
    return math.max(GetSlotCooldownInfo(1), GetItemCooldownInfo(item.bag, item.slot),
        (poc.nextUseAt or 0) - GetFrameTimeMilliseconds())
end

---@param pending InventoryPocPending
local function useItem(pending)
    pending.started = GetFrameTimeMilliseconds()
    pending.useAttempts = (pending.useAttempts or 0) + 1
    pending.retryAt = nil
    poc.nextUseAt = pending.started + 1000 + GetLatency()
    BattleScrolls.inventoryPocUseUI.beginUse(pending)
    CallSecureProtected('UseItem', pending.item.bag, pending.item.slot)
end

---Containers whose currency has no room, one line each. Repeated on every
---activation on purpose: they wait until that currency is spent.
function poc.reportHeldContainers()
    if not poc.enabled then return end
    local coffers = BattleScrolls.inventoryPocCoffers
    ---@type table<number, boolean>
    local reported = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemId = GetItemId(BAG_BACKPACK, slot)
        local currency = itemId ~= 0 and not reported[itemId]
            and coffers.cappedCurrency(itemId, facts.uniqueId(BAG_BACKPACK, slot))
        if currency then
            reported[itemId] = true
            local location = GetCurrencyPlayerStoredLocation(currency)
            d(zo_strformat(GetString(BATTLESCROLLS_IPOC_CONTAINER_HELD), GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_BRACKETS),
                GetCurrencyName(currency, false, false), GetCurrencyAmount(currency, location),
                GetMaxPossibleCurrency(currency, location)))
        end
    end
end

---The container stays shut because its currency has no room: a wait, not a failure.
---@param pending InventoryPocPending
local function holdContainer(pending)
    BattleScrolls.inventoryPocCoffers.hold(pending.item.uniqueId)
    openRetries[itemKey(pending.item)] = nil
    pending.finished = true
    if poc.saved.pending == pending then poc.saved.pending = nil end
    dropPass()
    poc.dirty = true
    poc.reportHeldContainers()
end

---The loot handler left a currency without room inside the open container.
---@param taken boolean The rest of its contents came out and belongs in the log
function poc.holdContainer(taken)
    local pending = poc.enabled and poc.saved and poc.saved.pending
    if pending and pending.action == 'open' then
        if taken then
            BattleScrolls.inventoryPocCoffers.hold(pending.item.uniqueId)
            finish(pending, 'done')
            poc.reportHeldContainers()
        else
            holdContainer(pending)
        end
    end
    poc.resume()
end

---@param pending InventoryPocPending
local function reconcile(pending)
    if pending.conflicted then finish(pending, 'uncertain'); return end
    if pending.action == 'bind' then
        local item = pending.item
        local current = facts.item(item.bag, item.slot)
        -- Binding can update the link's bound flag. The instance, stack and
        -- native collection state identify the completed operation.
        if current and current.uniqueId == item.uniqueId and current.itemId == item.itemId
            and current.stack == item.stack and current.setCollected == true and IsItemBound(item.bag, item.slot) then
            finish(pending, 'done')
        elseif GetFrameTimeMilliseconds() - pending.started > 5000 then finish(pending, 'uncertain') end
        return
    end
    -- A bank closing does not turn its unloaded slots into proof of a transfer.
    if pending.toBag and not accountBankOpen() then
        if GetFrameTimeMilliseconds() - pending.started > 5000 then finish(pending, 'uncertain') end
        return
    end
    local count = countAt(pending.item.bag, pending.item.slot, pending.item.link)
    local consumed = count == pending.item.stack - pending.quantity
    consumed = consumed and countBag(pending.item.bag, pending.item.link) == pending.sourceTotal - pending.quantity
    local proven = false
    if consumed then
        if pending.action == 'bank' then
            proven = countAt(pending.toBag, pending.toSlot, pending.item.link) == pending.toCount + pending.quantity
                and countBag(pending.toBag, pending.item.link) == pending.destinationTotal + pending.quantity
        elseif pending.action == 'list' then
            proven = pending.receipt == true
        elseif pending.action == 'learn' then
            -- Knowledge is stronger evidence than a UseItem call or slot delta.
            if pending.item.kind == 'collectible' or pending.item.kind == 'fragment' then
                local known, progress = facts.collectibleKnowledge(pending.item.link)
                if pending.item.learnProgress then
                    proven = progress == pending.item.learnProgress + pending.quantity
                else
                    proven = known == true
                end
            elseif pending.item.kind == 'motif' then
                proven = IsItemLinkBookKnown(pending.item.link)
            elseif pending.item.kind == 'script' then
                proven = IsCraftedAbilityScriptUnlocked(GetItemLinkItemUseReferenceId(pending.item.link))
            else
                proven = IsItemLinkRecipeKnown(pending.item.link)
            end
        elseif pending.action == 'destroy' or pending.action == 'open' then
            proven = true
        end
    end
    if proven then finish(pending, 'done'); return end
    local now = GetFrameTimeMilliseconds()
    if pending.action == 'open' and now - pending.started > 5000 then
        local item = pending.item
        local unchanged = count == item.stack and countBag(item.bag, item.link) == pending.sourceTotal
            and facts.uniqueId(item.bag, item.slot) == item.uniqueId
        if unchanged and item.currencyContainer and BattleScrolls.inventoryPocCoffers.refused(item.itemId) then
            holdContainer(pending)
            return
        end
        if unchanged and not poc.cancelled and not poc.visitFinished
            and not IsItemPlayerLocked(item.bag, item.slot) and (pending.useAttempts or 1) < 3 then
            pending.retryAt = now + 1000 + GetLatency()
            openRetries[itemKey(item)] = pending
            scheduleUseRetry(pending.retryAt)
            poc.saved.pending = nil
            poc.dirty = true
            return
        end
    end
    if now - pending.started > (pending.action == 'list' and 15000 or 5000) then finish(pending, 'uncertain') end
end

---@param item InventoryPocItem
---@param quote InventoryPocQuote
---@param guildId number
---@param reserved table<string, boolean>
---@return boolean
---@return string|nil reason
function poc.post(item, quote, guildId, reserved)
    if not poc.enabled or poc.cancelled or poc.visitFinished or not poc.saved
        or poc.saved.pending or poc.saved.batch or poc.blocked[itemKey(item)] then return false, 'work-unavailable' end
    if GetInteractionType() ~= INTERACTION_TRADINGHOUSE or GetSelectedTradingHouseGuildId() ~= guildId then return false, 'interaction-changed' end
    -- The market owns the request subscription before calling this send.
    if not BattleScrolls.inventoryPocMarket.ownRequest or not TRADING_HOUSE_SEARCH:CanDoCommonOperation() then return false, 'request-busy' end
    local current = facts.item(item.bag, item.slot, reserved)
    if not policy.sameItem(item, current) or current.reserved or not IsItemSellableOnTradingHouse(item.bag, item.slot) then return false, 'item-changed' end
    current.marketUnit = quote.unitPrice
    local decision = policy.decide(current)
    if decision.action ~= 'list' then return false, 'decision-' .. decision.action .. '-' .. decision.reason end
    local quantity = policy.listingQuantity(current)
    if quantity == 0 or quote.quantity ~= quantity or quote.totalPrice ~= math.floor(quote.unitPrice * quantity) then return false, 'quote-changed' end
    -- ESO posts the entire slot stack. Its quantity argument can be ignored.
    if current.stack ~= quantity then return false, 'stack-not-prepared' end
    local used, capacity = BattleScrolls.inventoryPocMarket.listingCounts()
    local fee = GetTradingHousePostPriceInfo(quote.totalPrice)
    if used >= capacity then return false, 'slots-full' end
    if quote.totalPrice < policy.MIN_LISTING or quote.totalPrice > 2147483647 then return false, 'price-out-of-range' end
    if fee > GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) then return false, 'fee-unaffordable' end
    poc.saved.pending = { item = current, action = 'list', quantity = quantity, started = GetFrameTimeMilliseconds(),
        character = GetUnitName('player'), sourceTotal = countBag(item.bag, item.link), guildId = guildId,
        askingPrice = quote.totalPrice, fee = fee, reason = decision.reason, discount = quote.discount,
        returned = BattleScrolls.inventoryPocReturns.isDiscounted(current) or nil }
    BattleScrolls.inventoryPocMarket.listings[guildId] = { used = used, capacity = capacity, fresh = true }
    RequestPostItemOnTradingHouse(item.bag, item.slot, quantity, quote.totalPrice)
    return true
end

---Recheck matching stacks immediately before a fragment withdrawal. Unrelated
---slots were already scanned for the current pass; inventory changes cancel it.
---@param item InventoryPocItem
---@param items InventoryPocItem[]
---@param reserved table<string, boolean>
---@return number
local function availableCount(item, items, reserved)
    local count = 0
    for _, candidate in ipairs(items) do
        if candidate.link == item.link then
            local current = facts.item(candidate.bag, candidate.slot, reserved)
            if current and current.link == item.link and not current.reserved and not current.stolen and not current.crown then
                count = count + current.stack
            end
        end
    end
    return count
end

---@param item InventoryPocItem
---@param action InventoryPocAction
---@param reserved table<string, boolean>
---@param quantity number|nil
---@param toBackpack boolean|nil
---@param overflow boolean|nil A listing the pack has no room to wait with goes to the bank
---@return boolean
local function start(item, action, reserved, quantity, toBackpack, overflow)
    if poc.cancelled or poc.visitFinished or not poc.saved or poc.saved.pending or poc.saved.batch
        or poc.blocked[itemKey(item)] then return false end
    if (action == 'bank' or action == 'bind') and manualBankItems[item.link] then return false end
    local current = facts.item(item.bag, item.slot, reserved)
    if not policy.sameItem(item, current) or current.reserved then return false end
    local decision = policy.decide(current)
    if action ~= 'bank' and decision.action ~= action then return false end
    if action == 'bank' and not current.filledSoulGem then
        local withdraw = policy.withdrawQuantity(current, 0, current.stack) > 0
        if toBackpack and current.kind == 'fragment' and current.known == false then
            if not workPass or not workPass.bank then return false end
            local carried = availableCount(current, workPass.backpack, reserved)
            local banked = availableCount(current, workPass.bank, reserved)
            local needed = policy.withdrawQuantity(current, carried, banked)
            if needed == 0 then return false end
            quantity, withdraw = math.min(quantity or current.stack, needed), true
        end
        if toBackpack then
            if not withdraw then return false end
            quantity = math.min(quantity or current.stack, policy.disposalQuantity(current))
        elseif current.keepQuantity and current.keepQuantity > 0 then
            quantity = current.keepQuantity
        elseif decision.action ~= 'bank' and not (overflow and decision.action == 'list') then return false end
    end
    if quantity and quantity <= 0 then return false end
    local pending = { item = current, action = action, quantity = quantity or item.stack, reason = decision.reason,
        started = GetFrameTimeMilliseconds(), character = GetUnitName('player'), sourceTotal = countBag(item.bag, item.link) }
    if action == 'bank' then
        if not accountBankOpen() then return false end
        local bag, slot, count, room = destination(item, toBackpack and { BAG_BACKPACK } or bankBags())
        if not bag then return false end
        pending.toBag, pending.toSlot, pending.toCount = bag, slot, count
        pending.destinationTotal = countBag(bag, item.link)
        pending.quantity = math.min(pending.quantity, room)
    elseif action == 'bind' then
        local service = serviceActivity()
        if not canUseFromPack() and service ~= 'bank' and service ~= 'sell'
            and service ~= 'deconstruct' and service ~= 'listings' then poc.useBlocked = true; return false end
        if IsUnitInCombat('player') or IsUnitDead('player') or IsLooting()
            or not current.collectionKey or collectionAttempts[current.collectionKey]
            or not ZO_InventorySlot_WillItemBecomeBoundOnEquip(item.bag, item.slot) then return false end
        pending.quantity = 1
    elseif action == 'learn' or action == 'open' then
        if not current.usable then return false end
        if not canUseFromPack() then poc.useBlocked = true; return false end
        if action == 'open' and GetNumBagFreeSlots(BAG_BACKPACK) == 0 then return false end
        local now = GetFrameTimeMilliseconds()
        local retry = action == 'open' and openRetries[itemKey(item)]
        if retry then
            if now < (retry.retryAt or 0) then return false end
            pending.useAttempts = retry.useAttempts
        end
        local remaining = useDelay(current)
        if remaining > 0 then
            local retryAt = now + remaining + 300
            scheduleUseRetry(retryAt)
            return false
        end
        pending.quantity = action == 'learn' and (current.learnQuantity or 1) or 1
    elseif action == 'destroy' then
        if GetInteractionType() ~= INTERACTION_NONE then return false end
    else
        return false
    end
    poc.saved.pending = pending
    if action == 'bank' then
        CallSecureProtected('RequestMoveItem', item.bag, item.slot, pending.toBag, pending.toSlot, pending.quantity)
    elseif action == 'bind' then
        collectionAttempts[current.collectionKey] = true
        BindItem(item.bag, item.slot)
    elseif action == 'learn' or action == 'open' then
        openRetries[itemKey(item)] = nil
        useItem(pending)
    elseif action == 'destroy' then
        DestroyItem(item.bag, item.slot)
    end
    return true
end

---Build gear may be locked. Only the build module's current exact-ID transfer
---plan can bypass the cleanup reservation check, and only between pack/bank.
---@param item InventoryPocItem
---@param toBackpack boolean
---@return boolean
function poc.moveBuildItem(item, toBackpack)
    if not poc.enabled or poc.cancelled or poc.visitFinished or not poc.saved or poc.saved.pending or poc.saved.batch or not accountBankOpen()
        or poc.blocked[itemKey(item)] or manualBankItems[item.link] or IsUnitInCombat('player') then return false end
    local fromBank = item.bag == BAG_BANK or item.bag == BAG_SUBSCRIBER_BANK
    if toBackpack ~= fromBank or (not toBackpack and item.bag ~= BAG_BACKPACK) then return false end
    local current = facts.item(item.bag, item.slot)
    if not policy.sameItem(item, current) or item.stack ~= 1 then return false end
    local bag, slot, count = destination(item, toBackpack and { BAG_BACKPACK } or bankBags())
    if not bag then return false end
    poc.saved.pending = { item = current, action = 'bank', quantity = 1, reason = 'reserved', started = GetFrameTimeMilliseconds(),
        character = GetUnitName('player'), sourceTotal = countBag(item.bag, item.link),
        toBag = bag, toSlot = slot, toCount = count, destinationTotal = countBag(bag, item.link) }
    CallSecureProtected('RequestMoveItem', item.bag, item.slot, bag, slot, 1)
    return true
end

---@param pass InventoryPocPass
---@return InventoryPocItem[]
local function scanBank(pass)
    if not pass.bank then
        pass.bank = {}
        for _, bag in ipairs(bankBags()) do
            for _, item in ipairs(facts.bag(bag, pass.reserved)) do pass.bank[#pass.bank + 1] = item end
        end
    end
    return pass.bank
end

---@param pass InventoryPocPass
---@return boolean
local function collectWork(pass)
    local best, checked = nil, 0
    for _, items in ipairs({ pass.backpack, pass.bank }) do
        for _, item in ipairs(items) do
            if item.collectionKey and (not best or item.collectionKey == best.collectionKey)
                and not collectionAttempts[item.collectionKey]
                and not poc.blocked[itemKey(item)] and not manualBankItems[item.link]
                and policy.decide(item).action == 'bind' then
                if ZO_InventorySlot_WillItemBecomeBoundOnEquip(item.bag, item.slot)
                    and (not best or preferCollectionCopy(item, best)) then best = item end
                checked = checked + 1
                if checked % 5 == 0 then LibEffect.Yield():Await() end
            end
        end
    end
    return best ~= nil and start(best, 'bind', pass.reserved)
end

---Listings wait in the pack only as far as they can be posted soon: the free
---listing slots plus a reserve, in the order the guild store takes them. The
---rest wait in the bank. Items still waiting for a price are no listings yet.
---@param pass InventoryPocPass
---@return table<InventoryPocItem, boolean> overflow Stacks that belong in the bank
local function listingOverflow(pass)
    local market = BattleScrolls.inventoryPocMarket
    ---@type InventoryPocItem[]
    local queue = {}
    ---@type table<InventoryPocItem, number>
    local values = {}
    local checked = 0
    for _, items in ipairs({ pass.backpack, pass.bank }) do
        for _, item in ipairs(items) do
            if policy.decide(item).action == 'list' then
                queue[#queue + 1] = item
                values[item] = market.listingValue(item)
            end
            checked = checked + 1
            if checked % 20 == 0 then LibEffect.Yield():Await() end
        end
    end
    table.sort(queue, function(a, b)
        if values[a] ~= values[b] then return values[a] > values[b] end
        -- Equal listings stay where they are.
        local aCarried, bCarried = a.bag == BAG_BACKPACK, b.bag == BAG_BACKPACK
        if aCarried ~= bCarried then return aCarried end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    ---@type table<InventoryPocItem, boolean>
    local overflow = {}
    for rank = market.listingAllowance() + 1, #queue do overflow[queue[rank]] = true end
    return overflow
end

---@param pass InventoryPocPass
---@return boolean
local function bankWork(pass)
    local backpack, reserved = pass.backpack, pass.reserved
    local bank = scanBank(pass)
    for _, item in ipairs(backpack) do
        if (item.keepQuantity or 0) > 0 and not item.reserved and not item.stolen then
            if start(item, 'bank', reserved, item.keepQuantity) then return true end
        end
    end
    local packGems, bankGems = 0, 0
    for _, item in ipairs(backpack) do
        if item.filledSoulGem and not item.crown and not item.reserved then packGems = packGems + item.stack end
    end
    for _, item in ipairs(bank) do
        if item.filledSoulGem and not item.crown and not item.reserved then bankGems = bankGems + item.stack end
    end
    local transfer = policy.soulGemTransfer(packGems, bankGems)
    local source = transfer > 0 and backpack or bank
    if transfer ~= 0 then
        for _, item in ipairs(source) do
            if item.filledSoulGem and not item.crown and not item.reserved then
                if start(item, 'bank', reserved, math.min(math.abs(transfer), item.stack), transfer < 0) then return true end
            end
        end
    end
    local overflow = listingOverflow(pass)
    for _, item in ipairs(backpack) do
        if overflow[item] and start(item, 'bank', reserved, nil, false, true) then return true end
    end
    -- Rules are evaluated for this character, including crafter-only learning.
    -- Carry one use of unknown items; withdraw full stacks for disposal/trading.
    local carried, banked = {}, {}
    for _, item in ipairs(backpack) do
        if not item.reserved and not item.stolen and not item.crown then
            carried[item.link] = (carried[item.link] or 0) + item.stack
        end
    end
    for _, item in ipairs(bank) do
        if not item.reserved and not item.stolen and not item.crown then
            banked[item.link] = (banked[item.link] or 0) + item.stack
        end
    end
    for _, item in ipairs(bank) do
        local quantity = overflow[item] and 0 or policy.withdrawQuantity(item, carried[item.link] or 0, banked[item.link] or 0)
        if quantity > 0 then
            if start(item, 'bank', reserved, quantity, true) then return true end
        end
    end
    return false
end

local function companionWork()
    local companions = BattleScrolls.inventoryPocCompanions
    local function active()
        return poc.enabled and not poc.cancelled and not poc.visitFinished
            and GetInteractionType() == INTERACTION_COMPANION_MENU
            and GetActiveCompanionDefId() == companionVisitId
            and not IsUnitInCombat('player') and not IsUnitDead('player')
    end
    if not active() then poc.finishVisit(); return end
    if not workPass then
        reclaimDiscardedPass()
        local _, reserved = facts.wardrobe(true)
        local backpack = facts.bag(BAG_BACKPACK, reserved)
        local worn = facts.bag(BAG_COMPANION_WORN)
        if not active() then return end
        companions.refresh(backpack, worn)
        if not active() then return end
        workPass = { reserved = reserved, backpack = backpack, companionWorn = worn }
    end
    local available, locked, wornIds = {}, {}, {}
    for _, item in ipairs(workPass.backpack) do
        if item.kind == 'companion' and not poc.blocked[itemKey(item)] and IsEquipable(item.bag, item.slot) then
            available[#available + 1] = item
        end
    end
    for _, item in ipairs(workPass.companionWorn) do
        locked[item.slot] = IsItemPlayerLocked(BAG_COMPANION_WORN, item.slot)
        wornIds[item.slot] = item.uniqueId
    end
    local moves = companions.nextEquipment(companionVisitId, available, workPass.companionWorn, locked)
    if #moves == 0 then
        companions.capture()
        if active() then poc.finishVisit() end
        return
    end
    local batch = { action = 'equip', entries = {}, totals = {} } ---@type InventoryPocBatch
    -- Validate the complete group immediately before sending. Both rings
    -- go in this callback, with no intervening yield.
    for _, move in ipairs(moves) do
        local item = move.item
        local current = facts.item(item.bag, item.slot, workPass.reserved)
        if not policy.sameItem(item, current) or current.reserved or not IsEquipable(item.bag, item.slot)
            or IsItemPlayerLocked(BAG_COMPANION_WORN, move.slot)
            or facts.uniqueId(BAG_COMPANION_WORN, move.slot) ~= (wornIds[move.slot] or '0') then
            poc.finishVisit(); return
        end
        -- A two-handed weapon also takes the off hand's piece off.
        if move.slot == EQUIP_SLOT_MAIN_HAND
            and facts.uniqueId(BAG_COMPANION_WORN, EQUIP_SLOT_OFF_HAND) ~= (wornIds[EQUIP_SLOT_OFF_HAND] or '0') then
            poc.finishVisit(); return
        end
        if move.slot == EQUIP_SLOT_MAIN_HAND and item.equipType == EQUIP_TYPE_TWO_HAND
            and GetItemLink(BAG_COMPANION_WORN, EQUIP_SLOT_OFF_HAND, LINK_STYLE_DEFAULT) ~= ''
            and (locked[EQUIP_SLOT_OFF_HAND] or GetNumBagFreeSlots(BAG_BACKPACK) == 0) then poc.finishVisit(); return end
        batch.entries[#batch.entries + 1] = { item = current, action = 'equip', quantity = 1, reason = 'companion',
            started = GetFrameTimeMilliseconds(), character = GetUnitName('player'), sourceTotal = 1,
            toBag = BAG_COMPANION_WORN, toSlot = move.slot, companionId = companionVisitId }
    end
    if not active() then return end
    poc.saved.batch = batch
    for _, pending in ipairs(batch.entries) do
        CallSecureProtected('RequestMoveItem', pending.item.bag, pending.item.slot, BAG_COMPANION_WORN, pending.toSlot, 1)
    end
end

local function step()
    if not poc.enabled or not poc.saved then return end
    if poc.saved.batch then reconcileBatch(poc.saved.batch); if poc.saved.batch then return end end
    if poc.saved.pending then reconcile(poc.saved.pending); if poc.saved.pending then return end end
    if next(BattleScrolls.inventoryPocReturns.claims) then BattleScrolls.inventoryPocReturns.sync(); return end
    if not BattleScrolls.inventoryPocServiceUI.canAutomate() then poc.finishVisit(); return end
    if poc.cancelled or poc.visitFinished then poc.dirty = false; return end
    if GetInteractionType() == INTERACTION_COMPANION_MENU then
        if poc.dirty and not IsUnitInCombat('player') and not IsUnitDead('player') then companionWork() end
        return
    end
    local builds = BattleScrolls.inventoryPocBuilds
    local building = builds.request and builds.step({})
    -- WW can still be waiting on a skill, CP or food while a merchant is open.
    -- Allow vendor sales after fresh reservations, but leave transfers and uses
    -- until the build finishes so they cannot fight WW for equipment or food.
    if building and (builds.request.kind ~= 'wardrobe' or GetInteractionType() ~= INTERACTION_VENDOR) then return end
    if not poc.dirty or IsUnitInCombat('player') or IsUnitDead('player') or IsLooting() then return end
    if not workPass then
        reclaimDiscardedPass()
        BattleScrolls.inventoryPocReturns.sync()
        for key, retry in pairs(openRetries) do
            local item = retry.item
            if countAt(item.bag, item.slot, item.link) ~= item.stack
                or facts.uniqueId(item.bag, item.slot) ~= item.uniqueId then
                reconcile(retry)
                openRetries[key] = nil
            end
        end
        local _, reserved = facts.wardrobe(true)
        local backpack = facts.bag(BAG_BACKPACK, reserved)
        workPass = { reserved = reserved, backpack = backpack }
        if accountBankOpen() then scanBank(workPass) end
        BattleScrolls.inventoryPocCompanions.refresh(backpack, nil, workPass.bank)
        poc.useBlocked = false
    end
    local backpack, reserved = workPass.backpack, workPass.reserved
    if not building and builds.step(reserved, workPass) then return end
    if not building then
        if poc.craftOpen then scanBank(workPass) end
        if collectWork(workPass) then return end
    end
    if GetInteractionType() == INTERACTION_TRADINGHOUSE then
        poc.dirty = BattleScrolls.inventoryPocMarket.step(backpack, reserved)
        if not poc.dirty then poc.finishVisit() end
        return
    end
    if not building and accountBankOpen() and bankWork(workPass) then return end
    if GetInteractionType() == INTERACTION_VENDOR then
        if poc.externalSaleUntil and GetFrameTimeMilliseconds() < poc.externalSaleUntil then return end
        if startBatch('sell', backpack, reserved, building) then return end
    elseif poc.craftOpen and not building then
        if IsAwaitingCraftingProcessResponse() then return end
        local items = {}
        for _, item in ipairs(backpack) do items[#items + 1] = item end
        for _, item in ipairs(workPass.bank or {}) do items[#items + 1] = item end
        if startBatch('deconstruct', items, reserved) then return end
    end
    for _, item in ipairs(backpack) do
        local decision = policy.decide(item)
        if not building and decision.action == 'defer' then defer(item, decision)
        elseif not building and (decision.action == 'bank' or decision.action == 'learn'
            or decision.action == 'open' or decision.action == 'destroy') then
            if start(item, decision.action, reserved) then return end
        end
    end
    poc.dirty = false
    dropPass()
    if serviceActivity() and not builds.request then poc.finishVisit() end
end

function poc.wake()
    if not poc.enabled then return end
    if poc.cancelled or poc.visitFinished then resumeWork(); return end
    BattleScrolls.inventoryPocMarket.invalidate()
    cancelPass()
    poc.dirty = true
    resumeWork()
end

---Resume queue progress using the existing inventory scan.
function poc.resume()
    if not poc.enabled then return end
    if not poc.cancelled and not poc.visitFinished then poc.dirty = true end
    resumeWork()
end

---Cancel the remaining work for this interaction. Sent requests still reconcile.
function poc.cancelWork()
    if not poc.enabled then return end
    poc.cancelled = true
    if serviceActivity() then poc.finishVisit() end
    poc.lastInteraction = GetInteractionType()
    cancelPass()
    openRetries = {}
    cancelUseRetry()
    BattleScrolls.inventoryPocMarket.stop()
    BattleScrolls.inventoryPocBuilds.stop()
    poc.dirty = false
    resumeWork()
    BattleScrolls.inventoryPocWorkUI.refresh()
end

---@alias InventoryPocActivity 'checking'|'bank'|'sell'|'deconstruct'|'search'|'listings'|'list'|'open'|'learn'|'destroy'|'armory'|'wardrobe'|'equip'|'bind'

---@return InventoryPocActivity|nil action
---@return string|nil itemLink
---@return number|nil guildId
---@return number|nil count Items in the running batch
function poc.activity()
    if not poc.enabled or poc.cancelled or poc.visitFinished or not poc.saved
        or IsUnitInCombat('player') or IsUnitDead('player') or IsLooting() then return end
    local service = serviceActivity()
    local pending, batch = poc.saved.pending, poc.saved.batch
    if pending and pending.action == 'bind' then return 'bind', pending.item.link end
    if pending and (not service or service == pending.action or (service == 'listings' and pending.action == 'list')) then
        return pending.action, pending.item.link, pending.guildId
    end
    if batch and (not service or service == batch.action) then
        local remaining = 0
        for _, entry in ipairs(batch.entries) do
            if not entry.finished then remaining = remaining + 1 end
        end
        return batch.action, nil, nil, remaining
    end
    local builds, market = BattleScrolls.inventoryPocBuilds, BattleScrolls.inventoryPocMarket
    if builds.request and (not service or service == 'bank' or service == 'armory') then return builds.request.kind end
    if GetInteractionType() == INTERACTION_TRADINGHOUSE then
        if market.stopped or not poc.dirty then return end
        local search = market.search
        if search then
            local guildId = search.stage == 'ready' and GetSelectedTradingHouseGuildId() or search.guildIds[search.guildIndex]
            return search.stage == 'ready' and 'list' or 'search', search.item.link, guildId
        end
        return 'listings', nil, market.activityGuildId or GetSelectedTradingHouseGuildId()
    end
    if workFiber or poc.dirty or pending or batch or builds.request then
        if service then return service end
        if workFiber then return 'checking' end
    end
end

---@return boolean
local function needsWork()
    if not poc.enabled or not poc.saved then return false end
    if poc.saved.pending or poc.saved.batch or next(BattleScrolls.inventoryPocReturns.claims) then return true end
    if not BattleScrolls.inventoryPocServiceUI.canAutomate() then return false end
    if poc.cancelled or poc.visitFinished then return false end
    if IsUnitInCombat('player') or IsUnitDead('player') or IsLooting() then return false end
    if GetInteractionType() == INTERACTION_COMPANION_MENU then return poc.dirty end
    local buildRequest = BattleScrolls.inventoryPocBuilds.request
    if buildRequest then return buildRequest.kind ~= 'armory' end
    if not poc.dirty then return false end
    if GetInteractionType() == INTERACTION_TRADINGHOUSE then
        -- Read native readiness without rescanning bags or allocating fibers.
        if BattleScrolls.inventoryPocMarket.isWaiting() then return false end
    end
    return true
end

local workEffect = LibEffect.Async(step):Ensure(function()
    workFiber = nil
    BattleScrolls.gc:RequestGC(2)
    setUpdateInterval(followupRequested and 0 or (needsWork() and WORK_INTERVAL_MS or IDLE_INTERVAL_MS))
    BattleScrolls.inventoryPocWorkUI.refresh()
end)

update = function()
    if not poc.enabled then return end
    -- No effects, tables or bag reads on idle ticks. Movement, menus, the
    -- reticle and arbitrary interaction changes have no single event covering
    -- them, so a pack use left waiting polls its readiness.
    local interaction = GetInteractionType()
    local changed = interaction ~= poc.lastInteraction or (poc.useBlocked and not workFiber and canUseFromPack())
    if interaction ~= poc.lastInteraction then
        poc.visitFinished = false
        -- A cancellation covers the visit it was made in; leaving resumes background chores.
        if visiting and interaction == INTERACTION_NONE then poc.cancelled = false end
        visiting = false
        if interaction ~= INTERACTION_NONE and not IsLooting() then poc.beginVisit() end
    elseif visiting and interaction == INTERACTION_NONE then
        -- Combat or the server can end an interaction before the scene's
        -- cancellation records it. That cancellation covers the same visit,
        -- so background chores resume here as well.
        visiting, poc.cancelled, poc.visitFinished, changed = false, false, false, true
    elseif poc.visitFinished and not serviceActivity() then
        poc.visitFinished, changed = false, true
    end
    poc.lastInteraction = interaction
    local now = GetFrameTimeMilliseconds()
    if poc.externalSaleUntil and now >= poc.externalSaleUntil then poc.externalSaleUntil, changed = nil, true end
    if facts.pricesChanged() then changed = true end
    if changed then poc.wake() end
    if workFiber then BattleScrolls.inventoryPocWorkUI.refresh(); return end
    if not needsWork() then setUpdateInterval(IDLE_INTERVAL_MS); BattleScrolls.inventoryPocWorkUI.refresh(); return end
    followupRequested = false
    workFiber = workEffect:Run()
    BattleScrolls.inventoryPocWorkUI.refresh()
end

function poc.beginVisit()
    if not poc.enabled then return end
    poc.cancelled = false
    poc.visitFinished = false
    -- Opening events establish the visit before the periodic interaction check.
    poc.lastInteraction = GetInteractionType()
    visiting = poc.lastInteraction ~= INTERACTION_NONE
    if not BattleScrolls.inventoryPocServiceUI.canAutomate() then poc.finishVisit(); return end
    companionVisitId = poc.lastInteraction == INTERACTION_COMPANION_MENU and GetActiveCompanionDefId() or nil
    cancelUseRetry()
    poc.blocked = {}
    manualBankItems = {}
    collectionAttempts = {}
    poc.wake()
end

function poc.endVisit()
    if not poc.enabled then return end
    poc.finishVisit()
    if workFiber then workFiber:Cancel(); workFiber = nil end
    cancelUseRetry()
    resumeWork()
    BattleScrolls.inventoryPocWorkUI.refresh()
end

---@param pending InventoryPocPending
---@param bag number
---@param slot number
---@return boolean
local function expectedUpdate(pending, bag, slot)
    if pending.action == 'equip' then
        return (bag == pending.item.bag and slot == pending.item.slot) or (bag == BAG_COMPANION_WORN and slot == pending.toSlot)
    end
    if bag == pending.item.bag and slot == pending.item.slot then
        if pending.action == 'bind' then return facts.uniqueId(bag, slot) == pending.item.uniqueId end
        local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
        return (link == '' or link == pending.item.link)
            and countAt(bag, slot, pending.item.link) == pending.item.stack - pending.quantity
    end
    return pending.toBag ~= nil and bag == pending.toBag and slot == pending.toSlot
        and countAt(bag, slot, pending.item.link) == pending.toCount + pending.quantity
end

local function abandonBatch()
    if not poc.saved or not poc.saved.batch then return end
    for _, pending in ipairs(poc.saved.batch.entries) do finish(pending, 'uncertain') end
    poc.saved.batch = nil
end

---@param lines string[]
local function printProbe(lines)
    EVENT_MANAGER:UnregisterForUpdate(PROBE_EVENT_NAME)
    local index = 1
    EVENT_MANAGER:RegisterForUpdate(PROBE_EVENT_NAME, 100, function()
        if not poc.enabled then EVENT_MANAGER:UnregisterForUpdate(PROBE_EVENT_NAME); return end
        for _ = 1, PROBE_BATCH_SIZE do
            if not lines[index] then EVENT_MANAGER:UnregisterForUpdate(PROBE_EVENT_NAME); return end
            d(lines[index])
            index = index + 1
        end
        if index > #lines then EVENT_MANAGER:UnregisterForUpdate(PROBE_EVENT_NAME) end
    end)
end

---@param report InventoryPocSnapshot
---@param section string|nil
local function finishProbe(report, section)
    local reports = poc.saved.reports
    reports[#reports + 1] = report
    while #reports > 2 do table.remove(reports, 1) end
    if report.companionId > 0 then poc.saved.companions[report.companionId] = report.companionGear end
    local lines = { zo_strformat(GetString(BATTLESCROLLS_IPOC_CAPTURED), report.character, #report.items, #report.armory, #report.wardrobe) }
    local function add(line) lines[#lines + 1] = line end
    -- Machine-readable field labels below are a diagnostic protocol, not UI copy.
    add(string.format('IPOC world=%s api=%d guilds=%s companion=%d:%s', report.world, report.api,
        table.concat(report.guildIds, ','), report.companionId, report.companionName))
    if section == 'items' or section == 'unassigned' then
        for _, item in ipairs(report.items) do
            local decision = policy.decide(item)
            if section ~= 'unassigned' or decision.reason == 'unassigned' then
                add(string.format('IPOC item=%d slot=%d kind=%s q=%d trait=%d style=%d market=%s action=%s reason=%s %s',
                    item.itemId, item.slot, item.kind, item.quality, item.trait, item.style,
                    tostring(item.marketUnit), decision.action, decision.reason, item.link))
            end
        end
    elseif section == 'companion' then
        for _, item in ipairs(report.companionGear) do
            add(string.format('IPOC slot=%d q=%d trait=%d weapon=%d armor=%d %s', item.slot, item.quality,
                item.trait, item.weaponType, item.armorType, item.link))
        end
    elseif section == 'addons' then
        for _, addon in ipairs(report.addons) do add(string.format('IPOC addon=%s v=%d', addon.name, addon.version)) end
    else
        for _, build in ipairs(report.armory) do
            add(string.format('IPOC armory=%d %s', build.index, build.name))
            if section == 'armory' then
                for _, gear in ipairs(build.gear) do
                    add(string.format('IPOC equip=%d state=%d bag=%d slot=%d id=%s', gear.equipSlot,
                        gear.state, gear.bag, gear.slot, tostring(gear.uniqueId)))
                end
            end
        end
        for _, setup in ipairs(report.wardrobe) do
            add(string.format('IPOC ww=%s/%d/%d %s / %s gear=%d', setup.zone, setup.page, setup.index,
                setup.pageName, setup.name, #setup.gear))
        end
    end
    printProbe(lines)
end

---Explicit diagnostic entry point; snapshots never mutate game inventory.
---Both the backpack scan and chat output yield after five slots/lines.
---@param section string|nil
function poc.probe(section)
    if not poc.enabled or not poc.saved then return end
    cancelProbe()
    probeFiber = LibEffect.Async(function()
        local report, reserved = facts.snapshot({})
        report.items = facts.bag(BAG_BACKPACK, reserved)
        finishProbe(report, section)
    end):Ensure(function() probeFiber = nil; BattleScrolls.gc:RequestGC(2) end):Run()
end

---Everything the rules read for one item, as raw facts for the pack screen.
---@param item InventoryPocItem A scanned item with its reservation applied
---@return string[]
function poc.itemFacts(item)
    local itemType, specializedType = GetItemLinkItemType(item.link)
    local _, _, _, _, _, setId = GetItemLinkSetInfo(item.link, false)
    local decision = policy.decide(item)
    local styleMaterial = item.styleMaterialLink ~= '' and GetItemLinkItemId(item.styleMaterialLink) or 0
    local traitMaterial = item.traitMaterialLink ~= '' and GetItemLinkItemId(item.traitMaterialLink) or 0
    local lines = {
        string.format('item=%d bag=%d slot=%d count=%d type=%d sub=%d',
            item.itemId, item.bag, item.slot, item.stack, itemType, specializedType),
        string.format('kind=%s q=%d trait=%d style=%d set=%d', item.kind, item.quality, item.trait, item.style, setId),
        string.format('actor=%d equip=%d armor=%d weapon=%d level=%d cp=%d',
            item.actorCategory, item.equipType, item.armorType, item.weaponType, item.level, item.championPoints),
        string.format('action=%s reason=%s vendor=%s market=%s',
            decision.action, decision.reason, tostring(item.vendorUnit), tostring(item.marketUnit)),
        string.format('reserved=%s stolen=%s crown=%s known=%s crafterKnown=%s',
            tostring(item.reserved), tostring(item.stolen), tostring(item.crown), tostring(item.known), tostring(item.crafterKnown)),
        string.format('styleMat=%d price=%s traitMat=%d price=%s resolved=%s', styleMaterial,
            tostring(item.styleMaterialUnit), traitMaterial, tostring(item.traitMaterialUnit), tostring(item.traitMaterialResolved)),
        string.format('crafted=%s cannotSell=%s', tostring(item.crafted), tostring(item.cannotSell)),
    }
    if item.kind == 'gear' then
        lines[#lines + 1] = string.format('tradeable=%s collected=%s upgradeMat=%s price=%s saleMin=%s',
            tostring(item.tradeable), tostring(item.setCollected),
            tostring(item.improvementMaterialLink), tostring(item.improvementMaterialUnit), tostring(policy.gearSaleMinimum(item)))
        lines[#lines + 1] = string.format('baseMat=%d price=%s',
            item.baseMaterialLink ~= '' and GetItemLinkItemId(item.baseMaterialLink) or 0, tostring(item.baseMaterialUnit))
    end
    if item.kind == 'container' then
        lines[#lines + 1] = string.format('currencyContainer=%s cappedCurrency=%s openAfter=%s',
            tostring(item.currencyContainer), tostring(item.cappedCurrency), tostring(item.openAfter))
    end
    local flavor = GetItemLinkFlavorText(item.link)
    if flavor ~= '' then lines[#lines + 1] = 'flavor=' .. flavor end
    return lines
end

function poc.disable()
    startupCancelled = true
    cancelStart()
    cancelProbe()
    cancelUseRetry()
    if BattleScrolls.antiquityLeads then BattleScrolls.antiquityLeads.stop() end
    cancelPass()
    openRetries = {}
    if not poc.saved then return end
    BattleScrolls.inventoryPocBuilds.stop()
    poc.saved.enabled = false
    poc.enabled = false
    BattleScrolls.inventoryPocMarket.stop()
    BattleScrolls.inventoryPocCompanions.reset()
    BattleScrolls.inventoryPocReturns.reset()
    if poc.saved.pending then finish(poc.saved.pending, 'uncertain') end
    abandonBatch()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME)
    updateInterval = nil
    BattleScrolls.inventoryPocUI.setEnabled(false)
    d(GetString(BATTLESCROLLS_IPOC_DISABLED))
end

local function activate()
    startupCancelled = false
    cancelStart()
    poc.saved.enabled = true
    poc.enabled = true
    if not poc.registered then
        poc.registered = true
        local function otherSale()
            if not poc.enabled or poc.ownVendorSale then return end
            if not poc.visitFinished then poc.externalSaleUntil = GetFrameTimeMilliseconds() + 5000 end
            local batch = poc.saved.batch
            if batch and batch.action == 'sell' then
                for _, entry in ipairs(batch.entries) do entry.conflicted = true end
            end
            poc.wake()
        end
        -- A post hook leaves no addon frame under the wheel's own code (docs/inventory-addon/ui-taint.md).
        SecurePostHook(ZO_RadialMenu, 'Show', function(menu) lastWheel = menu end)
        ZO_PreHook('SellInventoryItem', otherSale)
        ZO_PreHook('SellAllJunk', otherSale)
        ZO_PreHook('PrepareDeconstructMessage', function()
            if not poc.enabled or poc.ownDeconstruction then return end
            local batch = poc.saved.batch
            if batch and batch.action == 'deconstruct' then
                for _, entry in ipairs(batch.entries) do entry.conflicted = true end
            end
            poc.wake()
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_event, bag, slot, _isNew, _sound, reason)
            if reason == INVENTORY_UPDATE_REASON_DURABILITY_CHANGE or reason == INVENTORY_UPDATE_REASON_ITEM_CHARGE
                or reason == INVENTORY_UPDATE_REASON_DYE_CHANGE then return end
            -- Craft-bag, guild-bank and house-storage updates change no rule
            -- input. Harvesting with ESO Plus would otherwise rescan the pack
            -- for every node.
            if not SCANNED_BAGS[bag] then return end
            BattleScrolls.inventoryPocReturns.requestSync()
            if poc.enabled and poc.saved and (reason == INVENTORY_UPDATE_REASON_DEFAULT or reason == nil) then
                local pending, batch = poc.saved.pending, poc.saved.batch
                if pending and expectedUpdate(pending, bag, slot) then resumeWork(); return end
                if batch then
                    for _, entry in ipairs(batch.entries) do
                        if expectedUpdate(entry, bag, slot) then resumeWork(); return end
                    end
                end
            end
            poc.wake()
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_FULL_UPDATE, function()
            BattleScrolls.inventoryPocReturns.requestSync()
            poc.wake()
        end)
        local function collectionUpdated()
            if not poc.enabled then return end
            if poc.saved.pending and poc.saved.pending.action == 'bind' then resumeWork()
            else poc.wake() end
        end
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ITEM_SET_COLLECTION_UPDATED, collectionUpdated)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ITEM_SET_COLLECTIONS_UPDATED, collectionUpdated)
        -- Native bank actions (including gamepad and partial-stack transfers)
        -- pick up the source before placing it. Observe that event rather than
        -- wrapping protected functions or changing native dialog callbacks.
        -- Our RequestMoveItem calls do not use the cursor.
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CURSOR_PICKUP, function(_, cursorType, bag, slot)
            if not poc.enabled or poc.visitFinished or cursorType ~= MOUSE_CONTENT_INVENTORY_ITEM or not accountBankOpen() then return end
            if bag ~= BAG_BACKPACK and bag ~= BAG_BANK and bag ~= BAG_SUBSCRIBER_BANK then return end
            local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
            if link == '' then return end
            manualBankItems[link] = true
            poc.wake()
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, function()
            BattleScrolls.inventoryPocCompanions.requestReport()
            -- The pack read stays out of the activation frame, like the other reminders.
            LibEffect.Async(function()
                LibEffect.Sleep(HELD_REPORT_DELAY_MS):Await()
                poc.reportHeldContainers()
            end):Run()
            poc.beginVisit()
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_OPEN_BANK, poc.beginVisit)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_OPEN_ARMORY_MENU, poc.beginVisit)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_OPEN_COMPANION_MENU, poc.beginVisit)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_OPEN_STORE, poc.beginVisit)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CLOSE_BANK, function()
            manualBankItems = {}
            poc.endVisit()
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CLOSE_STORE, poc.endVisit)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE, poc.wake)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ALIVE, poc.wake)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_DEAD, poc.wake)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_REINCARNATED, poc.wake)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_LOOT_CLOSED, poc.wake)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT, function(_, _, sameStation)
            local wasOpen = poc.craftOpen
            poc.craftOpen = true
            if not wasOpen or not sameStation then poc.beginVisit() end
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_END_CRAFTING_STATION_INTERACT, function()
            poc.craftOpen = false; poc.endVisit()
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFT_COMPLETED, function()
            local batch = poc.saved and poc.saved.batch
            if batch and batch.action == 'deconstruct' then
                for _, entry in ipairs(batch.entries) do entry.receipt = true end
                resumeWork()
            else
                poc.wake()
            end
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_SELL_RECEIPT, function(_, itemLink, quantity, gold)
            local batch = poc.saved and poc.saved.batch
            if batch and batch.action == 'sell' then
                -- The API calls this argument itemName, but sends an item link.
                -- Compare its data, not the visible name or link presentation
                -- (receipt links may have brackets, display text and color).
                local data = itemLink:match('|H%d+:(item:[^|]+)|h')
                for _, entry in ipairs(batch.entries) do
                    if data and not entry.receipt and quantity == entry.quantity
                        and data == entry.item.link:match('|H%d+:(item:[^|]+)|h') then
                        entry.receipt, entry.gold = true, gold
                        break
                    end
                end
            end
            resumeWork()
        end)
        -- Doors, skyshards, chests and nodes: the reticle and interaction
        -- state cover most of them, and the attempt itself covers the rest.
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CLIENT_INTERACT_RESULT, function()
            if not poc.enabled then return end
            poc.nextUseAt = math.max(poc.nextUseAt or 0, GetFrameTimeMilliseconds() + INTERACT_HOLD_MS)
        end)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_COMPANION_ACTIVATED, poc.wake)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_QUEST_COMPLETE, poc.wake)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_COLLECTIBLES_UNLOCK_STATE_CHANGED, poc.wake)
    end
    BattleScrolls.inventoryPocReturns.initialize()
    BattleScrolls.inventoryPocMarket.initialize()
    BattleScrolls.inventoryPocBuilds.initialize()
    BattleScrolls.inventoryPocUI.setEnabled(true)
    if IsPlayerActivated() then
        BattleScrolls.inventoryPocCompanions.requestReport()
        poc.reportHeldContainers()
    end
    poc.beginVisit()
    -- Activation may precede the helper's delayed startup. Start the reminder
    -- here as well so that enabling after login does not miss that activation.
    if IsPlayerActivated() and BattleScrolls.antiquityLeads then BattleScrolls.antiquityLeads.report() end
end

---Manual switch; the saved choice starts silently on later logins.
function poc.enable()
    if not ACCOUNTS[GetDisplayName()] or not poc.saved or poc.enabled then return end
    activate()
    d(GetString(BATTLESCROLLS_IPOC_ENABLED))
end

---@param entry InventoryPocLogEntry
---@return string
function poc.formatLog(entry)
    if entry.marketIssue then
        if entry.marketIssue.skipped then return zo_strformat(GetString(BATTLESCROLLS_IPOC_LISTING_SKIPPED), entry.itemLink) end
        return GetString(BATTLESCROLLS_IPOC_MARKET_STOPPED)
    end
    if entry.buildName then
        local id = entry.result == 'uncertain' and BATTLESCROLLS_IPOC_BUILD_INTERRUPTED
            or (entry.setupName and BATTLESCROLLS_IPOC_BUILD_READY or BATTLESCROLLS_IPOC_ARMORY_RESTORED)
        return zo_strformat(GetString(id), entry.buildName, entry.setupName or '')
    end
    if entry.result == 'uncertain' then
        return zo_strformat(GetString(BATTLESCROLLS_IPOC_UNCERTAIN), entry.quantity, entry.itemLink)
    end
    if entry.result == 'deferred' then
        local ids = { price = BATTLESCROLLS_IPOC_WAIT_PRICE, priceCheck = BATTLESCROLLS_IPOC_WAIT_PRICE_CHECK,
            knowledge = BATTLESCROLLS_IPOC_WAIT_KNOWLEDGE,
            companion = BATTLESCROLLS_IPOC_WAIT_COMPANION }
        return zo_strformat(GetString(ids[entry.reason]), entry.itemLink)
    end
    if entry.action == 'bank' then
        local bag = entry.toBag == BAG_SUBSCRIBER_BANK and BAG_BANK or entry.toBag
        return zo_strformat(GetString(BATTLESCROLLS_IPOC_MOVED), entry.quantity, entry.itemLink, GetString('SI_BAG', bag))
    end
    if entry.action == 'learn' then return zo_strformat(GetString(BATTLESCROLLS_IPOC_LEARNED), entry.itemLink) end
    if entry.action == 'bind' then return zo_strformat(GetString(BATTLESCROLLS_IPOC_COLLECTED), entry.itemLink) end
    if entry.action == 'equip' then return zo_strformat(GetString(BATTLESCROLLS_IPOC_EQUIPPED), entry.itemLink, GetCompanionName(entry.companionId)) end
    if entry.action == 'open' then return zo_strformat(GetString(BATTLESCROLLS_IPOC_OPENED), entry.itemLink) end
    if entry.action == 'list' then
        return zo_strformat(GetString(BATTLESCROLLS_IPOC_LISTED), entry.quantity, entry.itemLink,
            entry.askingPrice, GetGuildName(entry.guildId), entry.fee)
    end
    local ids = { sell = BATTLESCROLLS_IPOC_SOLD, deconstruct = BATTLESCROLLS_IPOC_DECONSTRUCTED, destroy = BATTLESCROLLS_IPOC_DESTROYED }
    return zo_strformat(GetString(ids[entry.action]), entry.quantity, entry.itemLink, entry.gold or 0)
end

---@param entry InventoryPocLootEntry
---@return string
function poc.formatLoot(entry)
    local name = entry.currencyType and GetCurrencyName(entry.currencyType, IsCountSingularForm(entry.quantity), false)
        or (entry.link and entry.link ~= '' and entry.link or entry.name)
    return zo_strformat(GetString(BATTLESCROLLS_IPOC_CONTENTS_ITEM), entry.quantity, name)
end

---@param count number|nil
function poc.log(count)
    if not poc.saved then return end
    local log = poc.saved.log
    for index = math.max(1, #log - (count or 10) + 1), #log do
        d(poc.formatLog(log[index]))
        for _, item in ipairs(log[index].contents or {}) do d(poc.formatLoot(item)) end
        if log[index].marketIssue then d(log[index].marketIssue.diagnostics) end
    end
end

local function scheduleStart()
    cancelStart()
    -- UI construction and inventory scans also stay out of PLAYER_ACTIVATED.
    startFiber = LibEffect.Async(function()
        BattleScrolls.startup.playerActivated:Await()
        LibEffect.Sleep(START_DELAY_MS):Await()
        startFiber = nil -- enable() must not cancel the fiber currently calling it.
        if not startupCancelled and poc.saved and poc.saved.enabled and not poc.enabled then activate() end
    end):Ensure(function() startFiber = nil end):Run()
end

---Raised when remembered quotes were computed wrongly: saved ones are dropped once.
---2: set gear was priced from its set's collection IDs, another trait's records.
---3: gear was priced from records of one or two sales in sets nobody trades.
local QUOTES_REVISION = 3

local function initialize()
    local root = rawget(_G, 'BattleScrollsInventoryPocSavedVariables') ---@type InventoryPocSavedRoot|nil
    if not root then
        root = { accounts = {} }
        BattleScrollsInventoryPocSavedVariables = root
    end
    local account = GetDisplayName()
    root.accounts[account] = root.accounts[account] or {}
    local worlds = root.accounts[account]
    local world = GetWorldName()
    worlds[world] = worlds[world] or { enabled = false, log = {}, reports = {}, companions = {}, builds = {},
        returns = { stock = {}, discounted = {}, relisted = {}, unsold = {} }, quotes = {}, listings = {} }
    poc.saved = worlds[world]
    poc.saved.builds = poc.saved.builds or {}
    poc.saved.returns = poc.saved.returns or { stock = {}, discounted = {}, relisted = {}, unsold = {} }
    poc.saved.returns.relisted = poc.saved.returns.relisted or {}
    poc.saved.returns.unsold = poc.saved.returns.unsold or {}
    -- Quotes of an older revision came from wrong prices. The next guild store visit checks again.
    if poc.saved.quotesRevision ~= QUOTES_REVISION then
        poc.saved.quotes, poc.saved.quotesRevision = {}, QUOTES_REVISION
    end
    -- Free listing slots decide how many listings the pack carries, and the
    -- guild store is the only place to count them: remember the last reading.
    poc.saved.listings = poc.saved.listings or {}
    for _, counts in pairs(poc.saved.listings) do counts.fresh = false end
    BattleScrolls.inventoryPocMarket.listings = poc.saved.listings
    local firstCofferTracking = poc.saved.coffers == nil
    poc.saved.coffers = poc.saved.coffers or { untilReset = {}, observed = {} }
    BattleScrolls.inventoryPocCoffers.initialize(poc.saved.coffers, poc.saved.log, firstCofferTracking)
    facts.quotes = poc.saved.quotes
    if startupCancelled then poc.saved.enabled = false end
    -- An interrupted request cannot be declared successful or blindly retried
    -- using bags that have not loaded yet. Preserve it as an uncertain record.
    if poc.saved.pending then finish(poc.saved.pending, 'uncertain') end
    abandonBatch()
    if poc.saved.enabled then scheduleStart() end
end

if ACCOUNTS[GetDisplayName()] then
    LibEffect.Async(function()
        BattleScrolls.startup.addonLoaded:Await()
        LibEffect.Sleep(INITIALIZE_DELAY_MS):Await()
        initialize()
    end):Run()
end
