-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local rewards = LibLFCrafting.Rewards
local key, pack = "LibLFCraftingRewards", BAG_BACKPACK
local expected, batch, active
local initialized, hooked
local readyAt = 0
local WAIT_MS = 60000

local function Identity(slot)
    local id = GetItemUniqueId(pack, slot)
    local value = id and Id64ToString(id)

    if value and value ~= "0" then return value end
end

-- Return existing container identities for the reward ID or shipment set.
-- Skip automation if any matching box cannot be identified.
local function Snapshot(item, shipments)
    local before = {}

    for i = 0, GetBagSize(pack) - 1 do
        local current = GetItemId(pack, i)

        if current == item or (shipments and shipments[current]) then
            local id = Identity(i)
            if not id then return end

            before[id] = true
        end
    end

    return before
end

-- Return the new box's slot and identity, or a third result of true if
-- ambiguous. Older boxes can move to any slot, including a vacated one.
local function NewBox(item, before)
    local slot, id

    for i = 0, GetBagSize(pack) - 1 do
        if GetItemId(pack, i) == item then
            local candidate = Identity(i)

            if candidate and not before[candidate] then
                if slot then return nil, nil, true end

                slot, id = i, candidate
            end
        end
    end

    return slot, id
end

local function SameBox(job)
    return GetItemId(pack, job.slot) == job.item and Identity(job.slot) == job.id
        and GetItemType(pack, job.slot) == ITEMTYPE_CONTAINER and GetSlotStackSize(pack, job.slot) == 1
end

-- Distinguish a moved container from one consumed by looting.
local function Moved(job)
    for i = 0, GetBagSize(pack) - 1 do
        if i ~= job.slot and GetItemId(pack, i) == job.item and Identity(i) == job.id then
            return true
        end
    end

    return false
end

-- The loot window and the player's loot receipts can both report the
-- shipment. Never start opening containers just because they appeared in
-- the backpack while the queue was running.
local function NoteShipment(job, item)
    if job.shipments and job.shipments[item] then
        if job.shipment and job.shipment ~= item then job.manual = "Check backpack" end

        job.shipment = item
    end
end

local function MatchesTarget(job)
    local name, kind = GetLootTargetInfo()

    return kind == INTERACT_TARGET_TYPE_ITEM and name and name ~= ""
        and zo_strformat(SI_TOOLTIP_ITEM_NAME, name) == job.name
end

local function EmptyLoot()
    return GetNumLootItems() == 0 and not next(LOOT_SHARED:GetLootCurrencyInformation())
end

-- Return true to suppress the stock window while taking this job's loot.
-- Loot events don't identify the source slot. Another crate can have the
-- same name, so stop as soon as we receive loot or lose the original box.
local function TryLoot(job, name)
    if job.received or job.manual or job.closed then return end
    if job.looted and (not job.hidden or not SameBox(job)) then return end

    -- After our LootAll the target can clear before the receipt or slot
    -- change. Wait for those events without taking or closing unnamed loot.
    if job.hidden and name == "" and GetLootTargetInfo() == "" and EmptyLoot() then
        return true
    end

    if (name and name ~= job.name) or not MatchesTarget(job) then
        job.manual = "Check backpack"
        return
    end

    if not job.enabled() or IsInGamepadPreferredMode() or IsUnitInCombat("player")
        or not SameBox(job) or IsItemPlayerLocked(pack, job.slot) then
        job.manual = "Check loot"
        return
    end

    local n = GetNumLootItems()

    if n > GetNumBagFreeSlots(pack) then
        job.manual = "Check bag space"
        return
    end

    local missingLink

    for i = 1, n do
        local lootId, _, _, _, _, _, _, stolen = GetLootItemInfo(i)

        if stolen then
            job.manual = "Check loot"
            return
        end

        if job.shipments then
            local link = GetLootItemLink(lootId, LINK_STYLE_DEFAULT)

            if link and link ~= "" then
                NoteShipment(job, GetItemLinkItemId(link))
            else
                missingLink = true
            end
        end
    end

    local hasLoot = n > 0

    for currency = CURT_ITERATION_BEGIN, CURT_ITERATION_END do
        if IsCurrencyValid(currency) then
            local amount, stolen = GetLootCurrency(currency)

            if stolen > 0 then
                job.manual = "Check loot"
                return
            end

            if amount > 0 then
                local location = GetCurrencyPlayerStoredLocation(currency)

                if GetCurrencyAmount(currency, location) + amount > GetMaxPossibleCurrency(currency, location) then
                    job.manual = "Currency limit"
                    return
                end

                hasLoot = true
            end
        end
    end

    if job.looted then return job.hidden and not job.manual end

    if hasLoot and not job.manual then
        -- Receipts lack a source slot. Only use them after LootAll if
        -- the original window left an item unidentified.
        if missingLink then job.missingLinkAt = GetGameTimeMilliseconds() end

        job.looted = true
        job.hidden = hooked
        LootAll(true)

        return active == job and job.hidden and not job.manual
    end
end

-- The stock EVENT_LOOT_UPDATED listener can show the loot scene before
-- our own event handler runs. Intercept only the keyboard window, and
-- only while we're taking the contents of the requested container.
local function LootUpdated(_, name)
    local job = active
    if not job then return end

    -- A final empty update can follow the receipt and slot removal.
    -- Nothing remains to take, but we may still need to end looting.
    if job.hidden and name == job.name and MatchesTarget(job) and EmptyLoot() then return true end
    if TryLoot(job, name) then return true end

    job.hidden = nil
end

-- A failure can arrive after LootAll returns. Hand a still-open window
-- back to ESO once the queue no longer owns it.
local function RestoreLoot(job)
    if job.hidden and IsLooting() and MatchesTarget(job) then
        job.hidden = nil

        local _, _, action, owned = GetLootTargetInfo()

        SYSTEMS:GetObject("loot"):UpdateLootWindow(job.name, action, owned)
    end
end

local function ClearActive()
    if active then
        EVENT_MANAGER:UnregisterForEvent(key, hooked and EVENT_LOOT_CLOSED or EVENT_LOOT_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(key, EVENT_LOOT_RECEIVED)
        EVENT_MANAGER:UnregisterForEvent(key, EVENT_LOOT_ITEM_FAILED)
        active = nil
    end
end

-- Attach loot handlers before using the container. Return false if it
-- cannot be used yet. Once attempted, wait for the result without retrying.
local function Open(job, now)
    local usable, quickslot = IsItemUsable(pack, job.slot)

    if not usable or quickslot or not CanInteractWithItem(pack, job.slot) then return false end

    job.name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(pack, job.slot))

    if job.shipments then job.before = Snapshot(nil, job.shipments) end

    job.status = job.shipment and "Opening shipment…" or "Opening reward…"
    job.deadline = now + 6000
    active = job

    if not hooked and LOOT_WINDOW and LOOT_WINDOW.UpdateLootWindow then
        ZO_PreHook(LOOT_WINDOW, "UpdateLootWindow", LootUpdated)
        hooked = true
    end

    if hooked then
        EVENT_MANAGER:RegisterForEvent(key, EVENT_LOOT_CLOSED, function()
            job.closed, job.hidden = true, nil
        end)
    else
        EVENT_MANAGER:RegisterForEvent(key, EVENT_LOOT_UPDATED, function() TryLoot(job) end)
    end

    EVENT_MANAGER:RegisterForEvent(key, EVENT_LOOT_RECEIVED, function(_, _, _, _, _, _, selfLoot, _, _, item)
        if selfLoot then
            job.received = job.received or GetGameTimeMilliseconds()

            if not job.looted or job.missingLinkAt then NoteShipment(job, item) end
        end
    end)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_LOOT_ITEM_FAILED, function() job.manual = "Check loot" end)

    if IsProtectedFunction("UseItem") then
        if CallSecureProtected("UseItem", pack, job.slot) == false then job.manual = "Check backpack" end
    else
        UseItem(pack, job.slot)
    end

    return true
end

-- Advance the queue, returning unresolved loot to the player on failure.
local function Finish(job, problem)
    ClearActive()
    job.before = nil

    if problem then
        job.skipped, job.status = true, problem
        RestoreLoot(job)
    else
        job.opened, job.status = true, "Reward opened"
    end

    batch.index = batch.index + 1
end

-- Wait for the reported shipment to appear, then reuse the same job
-- for the inner container. Leave ambiguous matches to the player.
local function QueueShipment(job, now)
    if not job.before then return Finish(job, "Check backpack") end

    local slot, id, ambiguous = NewBox(job.shipment, job.before)

    if not slot then
        if ambiguous or now >= job.deadline then return Finish(job, "Check backpack") end

        return
    end

    -- Keep the same progress row and run all the usual checks before
    -- using this slot. Only the outer reward can yield a shipment.
    ClearActive()
    job.item, job.slot, job.id = job.shipment, slot, id
    job.before, job.shipments, job.received, job.looted = nil, nil, nil, nil
    job.closed, job.hidden, job.missingLinkAt = nil, nil, nil
    job.status, job.deadline = "Waiting", now + WAIT_MS
end

local function OnHUD()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

-- Manual deliveries can interrupt looting too. Check all seven trades,
-- including those without a registered addon or a visible progress row.
local function HasDelivery()
    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) and LibLFCrafting.Writs.IsDailyQuestId(GetJournalQuestId(index))
            and GetJournalQuestRepeatType(index) == QUEST_REPEAT_DAILY
            and LibLFCrafting.DailyWrits.Read(index).crafted then return true end
    end

    return false
end

-- Invalidate the cached answer on journal changes. Only scan when the
-- queue is ready to open a box, never on every 200 ms poll.
local function JournalChanged()
    if batch then batch.hasDelivery = nil end
end

local function WatchJournal(enable)
    for _, event in ipairs({ EVENT_QUEST_ADDED, EVENT_QUEST_ADVANCED,
        EVENT_QUEST_CONDITION_COUNTER_CHANGED, EVENT_QUEST_LIST_UPDATED }) do
        if enable then
            EVENT_MANAGER:RegisterForEvent(key, event, JournalChanged)
        else
            EVENT_MANAGER:UnregisterForEvent(key, event)
        end
    end
end

local function WaitingAtCrate(now)
    if now >= batch.crateDeadline then return false end
    if batch.hasDelivery == nil then batch.hasDelivery = HasDelivery() end

    if batch.hasDelivery and LibLFCrafting.Writs.IsTargetingDeliveryCrate() then
        batch.heldAt = now
        return true
    end

    return false
end

-- Advance one container at the current game time in milliseconds.
-- An active job has already issued its one UseItem call.
local function Advance(job, now)
    if active then
        -- The client's auto-loot can skip the loot window. Wait for the
        -- box to disappear as well as loot evidence. Never retry UseItem.
        if job.manual then return Finish(job, job.manual) end

        -- Without a scene transition the usual scene-hidden callback
        -- cannot end looting. Close only an empty, still-matching window.
        if job.hidden and IsLooting() and MatchesTarget(job) and EmptyLoot() then
            job.hidden = nil
            EndLooting()
        end

        if not IsLooting() and (job.received or job.looted) and not SameBox(job) then
            if Moved(job) then return Finish(job, "Check backpack") end

            if job.shipments then
                if job.shipment then return QueueShipment(job, now) end

                -- Allow two ticks for shipment receipts. An incomplete
                -- window can close before even the first receipt arrives.
                local since = job.missingLinkAt or (not job.looted and job.received)

                if since and now - since < 400 then return end
            end

            return Finish(job)
        end

        if now >= job.deadline then return Finish(job, "Check backpack") end

        return
    end

    if not job.enabled() or not SameBox(job) or IsItemPlayerLocked(pack, job.slot) then
        return Finish(job, "Skipped")
    end

    if now >= job.deadline then return Finish(job, "Check backpack") end

    if not OnHUD() or IsLooting() or GetInteractionType() ~= INTERACTION_NONE
        or IsInteractionUsingInteractCamera() or GetCraftingInteractionType() ~= CRAFTING_TYPE_INVALID then
        -- Leaving a conversation can extend the hand-in delay, never shorten it.
        readyAt = math.max(readyAt, now + 1500)
        job.status = "Waiting"
    elseif now < readyAt then
        job.status = "Waiting"
    elseif IsUnitInCombat("player") or IsUnitDead("player") or IsUnitSwimming("player") then
        job.status = "Paused"
    elseif GetNumBagFreeSlots(pack) < 1 then
        job.status = "Bag full"
    elseif GetItemCooldownInfo(pack, job.slot) > 0 or WaitingAtCrate(now) or not Open(job, now) then
        job.status = "Waiting"
    end
end

local function Reset()
    if batch then WatchJournal(false) end
    ClearActive()
    expected, batch, readyAt = {}, nil, 0
    LibLFCrafting.Tracker.SetBatch(nil)
end

-- Poll the current batch and briefly retain its last status. Ignore
-- timers from a batch discarded on logout or an input mode change.
local function Tick(current)
    if batch ~= current then return end

    if IsInGamepadPreferredMode() then
        if active then RestoreLoot(active) end

        return Reset()
    end

    local now = GetGameTimeMilliseconds()
    local job = batch[batch.index]

    if job then
        -- Time spent yielding to the crate must not expire this box or
        -- those behind it. Never extend the deadline of an active use.
        if batch.heldAt then
            local elapsed = math.min(now, batch.crateDeadline) - batch.heldAt

            for i = batch.index, #batch do
                batch[i].deadline = math.min(batch[i].deadline + elapsed, now + WAIT_MS)
            end

            batch.heldAt = nil
        end

        Advance(job, now)
    elseif not batch.hide then
        batch.hide = now + 2500
    elseif now >= batch.hide then
        WatchJournal(false)
        batch = nil
        LibLFCrafting.Tracker.SetBatch(nil)
        return
    end

    LibLFCrafting.Tracker.SetBatch(batch)
    zo_callLater(function() Tick(current) end, 200)
end

-- Append to the shared queue. The hand-in starts the delay even if the
-- inventory update takes a while to arrive.
local function Enqueue(job)
    local now = GetGameTimeMilliseconds()
    local start = not batch

    if start then
        batch = { index = 1, crateDeadline = now + WAIT_MS }
        WatchJournal(true)
    end

    batch[#batch + 1] = job
    batch.hide = nil
    job.deadline = now + WAIT_MS

    if start then Tick(batch) end
end

-- Completion and inventory changes can arrive in either order. Compare
-- against the pre-claim identities, including boxes in other slots.
local function FindNewBox(job, attempts)
    if expected[job.quest] ~= job then return end

    local slot, id, ambiguous = NewBox(job.item, job.before)

    if not slot and not ambiguous and attempts < 15 then
        return zo_callLater(function() FindNewBox(job, attempts + 1) end, 150)
    end

    expected[job.quest] = nil

    if not slot or not job.enabled() or IsInGamepadPreferredMode() then return end

    job.slot, job.id, job.before = slot, id, nil

    if SameBox(job) then Enqueue(job) end
end

-- Give the player three seconds after each daily hand-in, including
-- trades whose rewards we leave unopened. Only look for expected boxes.
local function Removed(_, completed, index, _, _, _, quest)
    if not batch and not next(expected) then return end
    JournalChanged()

    if completed and LibLFCrafting.Writs.IsDailyQuestId(quest) then
        readyAt = GetGameTimeMilliseconds() + 3000
    end

    local job = expected[quest]
    if not job or job.index ~= index or job.completed then return end

    if not completed then
        expected[quest] = nil
        return
    end

    job.completed = true
    FindNewBox(job, 0)
end

local function Initialize()
    initialized, expected = true, {}
    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_REMOVED, Removed)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_PLAYER_DEACTIVATED, Reset)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_CHATTER_END, function()
        for quest, job in pairs(expected) do
            if not job.completed then
                zo_callLater(function()
                    if expected[quest] == job and not job.completed then expected[quest] = nil end
                end, 3000)
            end
        end
    end)
end

-- Called by Writs before claiming a daily reward. Pass the journal index,
-- quest ID, GetCraft record and an enabled() callback to recheck before
-- opening. Queue only a single, newly identified reward container.
function rewards.Expect(index, quest, craft, enabled)
    if not initialized then Initialize() end

    expected[quest] = nil

    local item

    for i = 1, GetJournalQuestNumRewards(index) do
        local kind, _, count = GetJournalQuestRewardInfo(index, i)

        if kind == REWARD_TYPE_AUTO_ITEM and count == 1 then
            local id = GetJournalQuestRewardItemId(index, i)

            for _, reward in ipairs(craft.rewards) do
                if id == reward then
                    if item then return end

                    item = id
                end
            end
        end
    end

    if not item then return end

    local before = Snapshot(item)
    if not before then return end

    expected[quest] = { skill = craft.skill, quest = quest, index = index, item = item,
        enabled = enabled, before = before, shipments = craft.shipments }
end
