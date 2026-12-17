-- BSD Zero Clause License
--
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

local A, lib = LFAlchemist, LibLFCrafting
local daily, master = lib.DailyWrits, lib.MasterWrits
local skill, step = CRAFTING_TYPE_ALCHEMY, QUEST_MAIN_STEP_INDEX
local channel = lib.Crafting.Channel(skill)

A.channel = channel
local portions = 16
local masterSolvents = { [199] = 64501, [239] = 75365 }

-- Alchemy packs three 6-bit trait IDs into separate bytes. A prolonged
-- effect can set a high bit. Sealed links store the IDs separately.
local function DecodeEffects(value)
    if not value or value <= 0 then return end

    return { math.floor(value / 65536) % 64, math.floor(value / 256) % 64, value % 64 }
end

-- Validate a master writ's solvent tier and three distinct traits. Sort the
-- effects in place so sealed orders, journal entries and stock share a key.
local function Product(material, effects)
    if not masterSolvents[material] or not effects then return end

    for i = 1, 3 do
        if not A.traits[effects[i]] then return end
    end

    table.sort(effects)

    if effects[1] == effects[2] or effects[2] == effects[3] then return end

    return material .. ":" .. table.concat(effects, ":")
end

-- Item links store all effects in one field, including duration flags.
local function EncodedEffects(link)
    local encoded = select(24, ZO_LinkHandler_ParseLink(link))

    return tonumber(encoded)
end

-- Daily stacks must have just the requested effect, without duration
-- flags. ESO can put that effect in any of the three bytes.
local function Plain(raw, wanted)
    return raw == wanted or raw == wanted * 256 or raw == wanted * 65536
end

-- Return the master writ key for a CP 150 potion or poison link.
local function StockKey(link)
    local kind = GetItemLinkItemType(link)

    if kind ~= ITEMTYPE_POTION and kind ~= ITEMTYPE_POISON then return end
    if GetItemLinkRequiredChampionPoints(link) ~= 150 then return end

    return Product(kind == ITEMTYPE_POISON and 239 or 199, DecodeEffects(EncodedEffects(link)))
end

-- Fill a library row from either the journal's packed traits or the three
-- separate fields on a sealed writ.
local function Decode(row)
    row.effects = row.effects or DecodeEffects(row.encoded)
    row.product = Product(row.material, row.effects)

    if not row.product then
        row.problem, row.name = "Unknown order", "Alchemist writ"
    else
        row.name = A.Label(row.effects, row.material == 239)
        row.extra.effectKey = table.concat(row.effects, ":")
        row.group = row.product
    end

    row.sortName = row.name
end

local spec = {
    skills = { skill }, types = { ITEMTYPE_POTION, ITEMTYPE_POISON },
    decode = Decode, stockKey = StockKey, quantity = portions,
}

local function AlchemyStock(bag, slot)
    local kind = GetItemType(bag, slot)

    return kind == ITEMTYPE_POTION or kind == ITEMTYPE_POISON
end

local function UnlockedStock(bag, slot)
    return AlchemyStock(bag, slot) and not IsItemPlayerLocked(bag, slot)
end

-- A credited order can still have insufficient unlocked stock. Require
-- this character's exact solvent and effects, even with markers disabled.
local function CanDeliver(order)
    return master.Owned(spec, nil, order.product, UnlockedStock) >= order.needed
end

-- LibLFCrafting passes an undecoded copy of the accepted order at Rolis.
function spec.canDeliver(order)
    Decode(order)

    return order.product ~= nil and CanDeliver(order)
end

-- Register the decoder even when ticks are off. Return the library's
-- callback for applying changes to the marker setting.
function A.Markers(settings)
    return master.Register(spec, function() return settings.markCompleted end)
end

-- Count finished items in the backpack after a craft. Master writs match
-- this character's product across durations. Dailies track the exact stack.
function A.Owned(job)
    if job.product then
        -- Match the same set of stacks as the original master.Scan.
        return master.Owned(spec, nil, job.product, AlchemyStock)
    end

    local backpack = GetItemLinkStacks(job.result.link)

    return backpack
end

-- Record the expected change in finished stock for count crafting
-- iterations. Only master writ jobs carry a product key.
local function Job(result, count, owned, product)
    return { result = result, count = count, before = owned, product = product,
        after = owned + count * result.yield }
end

-- Keep a record of the actual ingredients, yield and order identities
-- shown to the player. A refresh must never silently replace a recipe.
function A.Signature(job)
    return table.concat({ job.product or job.questId or "manual", job.result.key,
        job.count, job.result.yield, job.before, job.result.link or "",
        job.orders and table.concat(job.orders, ",") or "" }, "|")
end

-- Check a daily craft against ESO's limit and the quantities reserved
-- for delivery.
local function Fits(result, count, used)
    if not result or not result.link or result.maximum < count then return false end

    local base = result.base

    if base.usable - (used[base.id] or 0) < count then return false end

    for _, r in ipairs(result.mix.ingredients) do
        if r.usable - (used[r.id] or 0) < count then return false end
    end

    return true
end

local reorder, moving, failed
local pack = BAG_BACKPACK

local function DailyQuestId(q)
    if lib.Writs.IsDailyQuest(skill, q) then return GetJournalQuestId(q) end
end

-- Compare whole-backpack totals by link so a move, split or merge cannot
-- look like a hand-in. The journal may already credit every variant.
local function PotionCounts(id)
    local counts = {}

    for slot = 0, GetBagSize(pack) - 1 do
        if GetItemId(pack, slot) == id then
            local link = GetItemLink(pack, slot, LINK_STYLE_DEFAULT)

            if link and GetItemLinkItemType(link) == ITEMTYPE_POTION then
                counts[link] = (counts[link] or 0) + GetSlotStackSize(pack, slot)
            end
        end
    end

    return counts
end

-- Return the lost link only when the sole change was one missing potion.
local function ConsumedPotion(before, after)
    local lost

    for link, count in pairs(before) do
        local difference = count - (after[link] or 0)

        if difference == 1 and not lost then
            lost = link
        elseif difference ~= 0 then
            return
        end
    end

    for link in pairs(after) do
        if not before[link] then return end
    end

    return lost
end

-- Watch the delivery dialogue and report a confirmed loss of a multi-effect
-- potion. Return a toggle for the character setting.
function A.DebugHandIns(enabled)
    local key = "LFAlchemistHandIns"
    local pending, reporting

    local function Clear()
        pending, reporting = nil, nil
    end

    -- Save the quest identity and all competing stacks before delivery.
    local function Snapshot(q, quest)
        for i = 1, GetJournalQuestNumConditions(q, step) do
            local id, material, trade = GetQuestConditionItemInfo(q, step, i)

            if trade == skill and id and id > 0 and material and material > 0 then
                local counts = PotionCounts(id)

                if next(counts) then
                    pending = { q = q, quest = quest, id = id, counts = counts }
                    return
                end
            end
        end
    end

    local function Crate()
        pending = nil

        if not lib.Writs.IsDeliveryCrate(skill, GetUnitName("interact")) then return end

        for q = 1, MAX_JOURNAL_QUESTS do
            local quest = DailyQuestId(q)

            if quest then return Snapshot(q, quest) end
        end
    end

    local function Dialog(_, q)
        -- Prefer the snapshot taken before placing the goods. Some
        -- interactions go directly to the reward dialogue.
        local quest = DailyQuestId(q)

        if quest and not pending then Snapshot(q, quest) end
    end

    -- Match completion to the original journal slot and quest ID before
    -- comparing inventory snapshots.
    local function Removed(_, completed, q, _, _, _, quest)
        if not pending or pending.q ~= q or pending.quest ~= quest then return end

        local test = pending

        pending = nil

        if not completed then return end

        reporting = test

        local function Report(tries)
            if reporting ~= test then return end

            local link = ConsumedPotion(test.counts, PotionCounts(test.id))

            if not link and tries > 0 then
                return zo_callLater(function() Report(tries - 1) end, 250)
            end

            reporting = nil

            if not link then return end

            local names = {}

            for _, trait in ipairs(DecodeEffects(EncodedEffects(link)) or {}) do
                if trait > 0 then names[#names + 1] = A.traits[trait] or ("Trait " .. trait) end
            end

            if #names > 1 then
                d("LFAlchemist: Daily writ used " .. A.Name(link) .. " (" .. table.concat(names, ", ") .. ").")
            end
        end

        -- The server can update the backpack after removing the quest.
        zo_callLater(function() Report(8) end, 500)
    end

    local events = {
        [EVENT_CHATTER_BEGIN] = Crate, [EVENT_QUEST_COMPLETE_DIALOG] = Dialog,
        [EVENT_QUEST_REMOVED] = Removed, [EVENT_PLAYER_DEACTIVATED] = Clear,
    }
    local registered = false

    local function Toggle(on)
        if registered == on then return end

        registered = on
        Clear()

        for event, handler in pairs(events) do
            if on then
                EVENT_MANAGER:RegisterForEvent(key, event, handler)
            else
                EVENT_MANAGER:UnregisterForEvent(key, event)
            end
        end
    end

    if enabled then Toggle(true) end

    return Toggle
end

-- PTS daily writs identify the tier by material. Ranks 6 and 7 both
-- requested Cloud Mist (142). Use the accepted writ even if the player
-- has since changed Solvent Proficiency or used their last solvent.
local dailyLevels = { [71] = 3, [74] = 20, [76] = 30, [78] = 40 }
local dailyChampionPoints = { [141] = 10, [142] = 50, [199] = 150, [239] = 150 }

-- Credited conditions can stop matching individual slots. Only fall
-- back to the link for known tiers. Level 10 and CP 10 are distinct.
local function SameTier(link, material)
    local cp = GetItemLinkRequiredChampionPoints(link)

    if cp > 0 then return dailyChampionPoints[material] == cp end

    return dailyLevels[material] == GetItemLinkRequiredLevel(link)
end

-- Inspect the backpack again, including other variants with the same
-- base item ID and tier. Only CP 150 potions support reordering.
local function DeliveryStock(q, item, id, material)
    local wanted = GetTraitIdFromBasePotion(id)
    local plain, other, locked = 0, 0, 0
    local unknown, name, plainLink
    local noun = GetItemLinkItemType(A.BaseLink(id)) == ITEMTYPE_POISON and "poison" or "potion"
    local quest = reorder and material == 199 and item.required == 1 and noun == "potion" and DailyQuestId(q)
    local plainSlot, otherSlot, empty

    for slot = 0, GetBagSize(pack) - 1 do
        local slotId = GetItemId(pack, slot)

        if not slotId or slotId == 0 then
            empty = slot
        elseif slotId == id then
            local link = GetItemLink(pack, slot, LINK_STYLE_DEFAULT)
            local matches = DoesItemFulfillJournalQuestCondition(pack, slot, q, step, item.condition)

            if not link or link == "" then
                unknown = true
            elseif matches or SameTier(link, material) then
                local raw = EncodedEffects(link)
                local count = GetSlotStackSize(pack, slot)
                local effects = quest and DecodeEffects(raw)

                if raw then name = name or A.Name(link) end

                if IsItemPlayerLocked(pack, slot) and count > 0 then
                    locked = locked + count
                elseif not raw or raw <= 0 or not wanted or not A.traits[wanted] or count < 1
                    or (quest and (GetItemLinkRequiredChampionPoints(link) ~= 150
                        or GetItemLinkItemType(link) ~= ITEMTYPE_POTION
                        or (effects[1] ~= wanted and effects[2] ~= wanted and effects[3] ~= wanted)))
                    or not IsItemLinkCrafted(link) then
                    unknown = true
                elseif Plain(raw, wanted) then
                    plain = plain + count
                    plainLink, plainSlot = link, slot
                else
                    other = other + count
                    otherSlot = slot
                end
            end
        end
    end

    local check = { plain = plain, other = other, locked = locked, condition = item.condition, name = name,
        plainLink = plainLink, orderQuest = quest,
        safe = plain >= item.required and other == 0 and locked == 0 and not unknown }

    if locked > 0 then
        check.status = "Locked " .. noun
        check.message = "Unlock the plain " .. noun .. " for delivery. Bank any other versions."
    elseif quest and other > 0 and not unknown then
        -- A partial move can free a slot and change the next proposed
        -- source. Stop the whole reorder until the player checks the bag.
        if failed and failed.q == q and failed.quest == quest then
            check.status = "Move failed"
            check.message = "Check your backpack. Toggle Reorder writ potions to retry."
        elseif not plainSlot then
            check.needsPlain = true
            check.status = "Need plain potion"
            check.message = "Craft or withdraw a plain " .. name .. " before hand-in."
        elseif A.Locked(pack, plainSlot) then
            check.status = "Protected potion"
            check.message = "Check the protected plain potion before hand-in."
        elseif plainSlot > otherSlot then
            -- PTS writs 6100 and 6101 consumed the highest matching slot,
            -- even when the lower stack was moved last. Recheck at the crate.
            check.safe = true
        elseif not empty then
            check.status = "Backpack full"
            check.message = "Free a backpack slot to reorder writ potions."
        else
            -- Prefer moving only the plain stack. If the highest slots
            -- are occupied, first free the highest matching slot.
            local from = empty > otherSlot and plainSlot or otherSlot
            local link = GetItemLink(pack, from, LINK_STYLE_DEFAULT)
            local count = GetSlotStackSize(pack, from)

            if from == otherSlot and A.Locked(pack, from) then
                check.status = "Protected potion"
                check.message = "Cannot reorder protected stacks. Check your backpack before hand-in."
            else
                check.move = { q = q, quest = quest, id = id, from = from, to = empty, link = link, count = count }
                check.status = "Reordering"
                check.message = "Wait for the plain potion to move before hand-in."
            end
        end
    elseif other > 0 then
        check.status = plain > 0 and ("Mixed " .. noun .. "s") or ("Wrong " .. noun)
        check.message = "Keep only plain " .. noun .. "s for this writ. Bank the other versions."
    elseif unknown or (not check.safe and (item.count >= item.required or daily.Ending(q))) then
        check.status = "Check backpack"
        check.message = "Check your backpack for a plain " .. noun .. " before hand-in."
    end

    return check
end

-- Return the hand-in decision and any warning for a daily journal snapshot.
-- Only the inventory watcher may act on a proposed move.
function A.CheckDelivery(q, journal)
    local check

    -- Once the goods are in the crate, the manifest is an ending step
    -- with neither item requirements nor a delivery objective. An ending
    -- step alone isn't enough because ESO can still list a potion to verify.
    if journal.ending and #journal.items == 0 and not journal.delivery and DailyQuestId(q) then
        check = { safe = true }
    end

    for _, item in ipairs(journal.items) do
        local id, material, trade = GetQuestConditionItemInfo(q, step, item.condition)

        if trade == skill and material and material > 0 and id and id > 0 then
            if check then
                check = nil
                break
            end

            check = DeliveryStock(q, item, id, material)
        end
    end

    check = check or { safe = false, status = "Check writ", message = "Cannot verify the writ item. Check the journal." }

    if moving and moving.q == q then
        check.safe, check.needsPlain, check.move = false, nil, nil
        check.status, check.message = "Reordering", "Checking the new potion order before hand-in."
    end

    if check.status and daily.LazyWritWarning(skill, "handIn") then
        check.message = check.message .. " Lazy Writ Crafter can still hand it in."
    end

    return check
end

function A.DeliveryCounts(check)
    local counts = string.format("%d plain, %d other", check.plain, check.other)

    if check.locked == 0 then return counts end

    local locked = check.locked .. " locked"

    if check.plain + check.other == 0 then return locked end

    return locked .. ", " .. counts
end

-- Supply the shared HUD tooltip with verified potion counts, falling back to
-- the library for delivery ingredients.
function A.DailyRequirement(q, condition, cache)
    local id = GetQuestConditionItemInfo(q, step, condition)

    if not id or id <= 0 then return end

    local check = cache.check

    if check and check.condition == condition then
        local name = check.name or A.Name(A.BaseLink(id))

        if check.status then
            return name .. " · " .. A.DeliveryCounts(check) .. " in backpack"
        end

        if check.plainLink then
            local _, bank = GetItemLinkStacks(check.plainLink)

            return name, check.plain, bank
        end
    end

    local _, backpack, bank = daily.Requirement(q, condition, cache)

    return A.Name(A.BaseLink(id)), backpack, bank
end

-- This must also run for pre-crafted writs, with no station visit, HUD
-- or LF hand-in automation. Never initiate a move from a tooltip or a
-- crate callback. Verify each server update before planning another move.
function A.WatchWritPotions(enabled, changed)
    reorder = enabled
    local key = "LFAlchemistWritPotions"
    local active, queued, notice, suspended
    local Check

    local function Refresh()
        lib.Tracker.Refresh(skill)
        changed()
    end

    local function Cancel()
        active, queued, moving, failed, notice = nil, nil, nil, nil, nil
    end

    -- Request one whole-stack move and verify both slots before rescanning.
    -- A changed quest or a cancelled request invalidates the timer.
    local function Move(move)
        moving = move

        local function Verify(tries)
            if moving ~= move then return end

            if DailyQuestId(move.q) ~= move.quest then
                Cancel()
                return
            end

            local moved = GetItemId(pack, move.to) == move.id
                and GetItemLink(pack, move.to, LINK_STYLE_DEFAULT) == move.link
                and GetSlotStackSize(pack, move.to) == move.count
                and GetItemId(pack, move.from) ~= move.id

            if not moved and tries > 0 then
                return zo_callLater(function() Verify(tries - 1) end, 100)
            end

            moving = nil

            if not moved then failed = move end

            Check()
            Refresh()
        end

        local ok = pcall(function()
            if IsProtectedFunction("RequestMoveItem") then
                CallSecureProtected("RequestMoveItem", pack, move.from, pack, move.to, move.count)
            else
                RequestMoveItem(pack, move.from, pack, move.to, move.count)
            end
        end)

        if not ok then return Verify(0) end

        zo_callLater(function() Verify(20) end, 100)
    end

    Check = function()
        if not reorder or suspended or moving then return end

        local q = active

        if not q or not DailyQuestId(q) then
            active, failed, notice = nil, nil, nil

            for index = 1, MAX_JOURNAL_QUESTS do
                if DailyQuestId(index) then
                    active = index
                    break
                end
            end

            q = active
        end

        if not q then return end

        local check = A.CheckDelivery(q, daily.Read(q))

        if check.move then
            if IsUnitInCombat("player") or ZO_CraftingUtils_IsPerformingCraftProcess() then return end

            return Move(check.move)
        end

        if check.safe then failed = nil end

        -- Without the HUD, a failed move would otherwise be silent.
        local warning = check.orderQuest and check.other > 0 and check.message

        if warning and notice ~= warning then d("LFAlchemist: " .. warning) end

        notice = warning
    end

    local function Schedule()
        if not reorder or suspended or queued or moving then return end

        local token = {}

        queued = token
        zo_callLater(function()
            if queued ~= token then return end

            queued = nil
            Check()
        end, 100)
    end

    local function InventoryChanged()
        if active then Schedule() end
    end

    for _, event in ipairs({ EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_INVENTORY_SLOT_LOCKED,
        EVENT_INVENTORY_SLOT_UNLOCKED }) do
        EVENT_MANAGER:RegisterForEvent(key, event, InventoryChanged)
        EVENT_MANAGER:AddFilterForEvent(key, event, REGISTER_FILTER_BAG_ID, pack)
    end

    EVENT_MANAGER:RegisterForEvent(key, EVENT_INVENTORY_FULL_UPDATE, InventoryChanged)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_PLAYER_COMBAT_STATE, InventoryChanged)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_CRAFT_COMPLETED, InventoryChanged)

    -- The item and completion events can both arrive while moves are deferred.
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", InventoryChanged)

    for _, event in ipairs({ EVENT_QUEST_ADDED, EVENT_QUEST_LIST_UPDATED, EVENT_QUEST_ADVANCED,
        EVENT_QUEST_CONDITION_COUNTER_CHANGED }) do
        EVENT_MANAGER:RegisterForEvent(key, event, Schedule)
    end

    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_REMOVED, function(_, _, index)
        if active == index then Cancel() end
    end)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_PLAYER_DEACTIVATED, function()
        suspended = true
        Cancel()
    end)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_PLAYER_ACTIVATED, function()
        suspended = false
        Schedule()
    end)

    return function(enabled)
        Cancel()
        reorder = enabled
        Schedule()
        Refresh()
    end
end

-- Use the same target for both results. Filling a 1,000-poison stack
-- would spend far more reagents than a player might expect from a writ.
local topUpLimit = 100

-- Choose a known pair for the requested journal item, reserving delivery
-- materials and respecting exclusions. Return a job or a reason. A top-up
-- uses only whole batches that fit under the backpack limit.
local function DailyRecipe(inv, q, target, used, exclude, top)
    local base

    for _, s in ipairs(inv.solvents) do
        if s.bag and IsAlchemySolventForItemAndMaterialId(s.bag, s.slot, target.id, target.material) then
            base = s
            break
        end
    end

    if not base then return nil, "Missing solvent." end
    if not base.unlocked then return nil, "Requires a higher Solvent Proficiency." end

    local desired = GetTraitIdFromBasePotion(target.id)
    local best, shortage, excluded

    for _, m in ipairs(A.Mixes(inv, tostring(desired))) do
        -- Use a plain two-reagent result so every top-up stacks with
        -- the same item, even if this character changes ingredients.
        if #m.learn == 0 and #m.ingredients == 2 then
            local r = A.Result(base, m)

            if r and r.link and GetItemLinkItemId(r.link) == target.id
                and Plain(EncodedEffects(r.link), desired)
                and GetAlchemyResultingItemIdIfKnown(unpack(r.args, 1, 8)) == target.id then
                local count = math.ceil((target.replacement or (target.required - target.count)) / r.yield)

                if top then
                    count = math.max(0, math.floor((topUpLimit - r.pack) / r.yield))
                end

                local job = Job(r, count, r.pack)

                job.questIndex, job.questId, job.condition = q, GetJournalQuestId(q), target.condition
                job.credit, job.top = target.required, top

                if count == 0 then
                    return job
                elseif not Fits(r, count, used) then
                    shortage = true
                elseif exclude[m.ingredients[1].id] or exclude[m.ingredients[2].id] then
                    excluded = true
                else
                    -- Prefer ordinary, plentiful reagents to rare drops.
                    local score = m.stock

                    for _, reagent in ipairs(m.ingredients) do
                        if reagent.id == 30164 or reagent.id >= 139019 then score = score - 10000000 end
                    end

                    job.score = score

                    if not best or score > best.score then best = job end

                    -- Known pairs arrive in descending stock order. No
                    -- later score can beat an unpenalised pair that fits.
                    if score == m.stock then return best end
                end
            end
        end
    end

    if best then return best end
    if excluded then return nil, "All usable recipes need an excluded reagent." end

    return nil, shortage and "Insufficient usable ingredients." or "No known matching recipe."
end

-- Read the daily writ once and plan the minimum and top-up independently.
-- Return the rows and delivery check even if neither action is available.
function A.Daily(inv, exclude)
    local q = daily.Find(skill, true)
    local plan = { rows = {}, index = q }

    if not q then
        plan.problem = "No daily alchemy writ."
        return plan
    end

    local journal, reserve, target, targetRow = daily.Read(q), {}
    local check = A.CheckDelivery(q, journal)

    plan.delivery = check
    plan.ready = journal.crafted and check.safe

    for _, item in ipairs(journal.items) do
        local id, material, trade = GetQuestConditionItemInfo(q, step, item.condition)
        local row = { name = item.text, value = item.count .. " / " .. item.required,
            ready = item.count == item.required }

        -- Completed conditions can have empty journal text, even when
        -- their item IDs and counts are still available.
        if id and id > 0 then
            local link = inv[id] and inv[id].link or A.BaseLink(id)

            row.name, row.icon = A.Name(link), GetItemLinkInfo(link)
        end

        if not row.name or not row.name:find("%S") then row.name = "Writ requirement" end

        plan.rows[#plan.rows + 1] = row

        if trade == skill and material and material > 0 and id and id > 0 then
            if target then
                plan.problem = "Check the writ requirements."
                return plan
            end

            target, targetRow, item.id, item.material = item, row, id, material
            row.subtitle = row.ready and "Requirement met" or "Craft"

            if check.status then
                row.ready, row.problem = false, true
                row.subtitle = check.status

                if check.plain then
                    row.value = check.locked > 0 and (check.locked .. " locked") or (check.plain .. " / " .. item.required)

                    if check.other > 0 and check.plain < item.required and item.count >= item.required then
                        target.replacement = item.required - check.plain
                    end
                end
            end
        else
            if not id or id <= 0 then
                plan.problem = "Cannot identify the delivery materials."
                return plan
            end

            reserve[id] = (reserve[id] or 0) + item.required
            row.subtitle = row.ready and "Ready for delivery" or "Reserve " .. item.required .. " for delivery"

            if inv[id] then row.link = inv[id].link end
        end
    end

    if not target then
        plan.problem = plan.ready and "Ready for delivery." or "No item listed in the journal."

        return plan
    end

    plan.minimum, plan.problem = DailyRecipe(inv, q, target, reserve, exclude, false)
    plan.top, plan.topProblem = DailyRecipe(inv, q, target, reserve, exclude, true)
    local job = plan.minimum or plan.top

    if job then
        local r = job.result

        targetRow.name, targetRow.icon, targetRow.link = r.name, r.icon, r.link
    end

    plan.holiday = journal.questType == QUEST_TYPE_HOLIDAY_EVENT

    return plan
end

-- Return true once the job no longer needs credit. A removed or replaced
-- quest no longer owns the condition. Stock is checked separately.
function A.Credited(job)
    if not job.questIndex or GetJournalQuestId(job.questIndex) ~= job.questId then return true end
    if daily.Ending(job.questIndex) then return true end

    local _, current = daily.Condition(job.questIndex, job.condition)

    return current and current >= job.credit
end

-- Only consult the full catalogue after the normal crafting checks fail.
-- Show one way to finish the writ, without asking ESO to preview absent
-- items or combining the requirements of alternative recipes.
local function MasterBlock(inv, row)
    local best, reason, details

    for _, f in ipairs(A.Formulas(row.extra.effectKey)) do
        local missing, protected, unknown = {}, {}, {}

        for _, id in ipairs(f.ids) do
            local r = inv[id]

            if not r then
                missing[#missing + 1] = A.Name(A.BaseLink(id))
            elseif r.usable == 0 then
                protected[#protected + 1] = r.name
            else
                A.AddDiscoveries(unknown, r, f.effects)
            end
        end

        local unavailable = #missing + #protected

        if unavailable == 0 and #unknown == 0 then return nil, "Check recipe" end

        if not best or unavailable < best or (unavailable == best and unavailable + #unknown < #details) then
            best, details = unavailable, {}
            reason = #missing > 0 and "Missing reagent" or #protected > 0 and "Protected" or "Unlearnt trait"

            for _, name in ipairs(missing) do details[#details + 1] = "Need " .. name end

            for _, name in ipairs(protected) do details[#details + 1] = "Protected · " .. name end

            for _, item in ipairs(unknown) do
                local effect = A.EffectName(item.trait, row.material == 239)

                details[#details + 1] = "Learn " .. effect .. " on " .. item.reagent.name
            end
        end
    end

    return nil, reason or "No known recipe", details
end

-- Return usable recipes for one master order, or a blocker and optional
-- details. Also keep smaller batches for later copies of the same order.
local function MasterRecipes(inv, row)
    local base = inv[masterSolvents[row.material]]

    if not base or not base.bag then
        return nil, "Missing solvent", { "Need " .. A.Name(A.BaseLink(masterSolvents[row.material])) }
    end

    if not base.unlocked then return nil, "Solvent Proficiency" end
    if not inv.third then return nil, "Laboratory Use" end

    local choices, shortage, mismatch = {}, nil, false
    local shorter = {}

    for _, m in ipairs(A.Mixes(inv, row.extra.effectKey)) do
        if #m.learn == 0 then
            local r = A.Result(base, m)

            if r and r.link and StockKey(r.link) == row.product then
                local count = math.ceil(row.missing / r.yield)
                local args = r.args

                args[9] = row.encoded

                if row.questIndex and GetAlchemyResultingItemIdIfKnown(unpack(args, 1, 9)) ~= row.item then
                    mismatch = true
                elseif r.maximum >= count then
                    choices[#choices + 1] = r
                else
                    -- Whole batches can leave enough surplus that a later
                    -- copy needs one fewer iteration than the first.
                    if r.maximum > 0 then shorter[#shorter + 1] = r end

                    local lines = {}

                    local function Short(item)
                        local line = master.Shortage(item.name, count, item.usable, item.protected)

                        if line then lines[#lines + 1] = line end
                    end

                    Short(base)

                    for _, reagent in ipairs(m.ingredients) do Short(reagent) end

                    if not shortage or #lines < #shortage then shortage = lines end
                end
            end
        end
    end

    if #choices > 0 then
        for _, r in ipairs(shorter) do choices[#choices + 1] = r end

        return choices
    end

    if shortage then return nil, "Not enough materials", shortage end
    if mismatch then return nil, "Journal mismatch" end

    return MasterBlock(inv, row)
end

-- PlanOrders shares one recipe list per product. Copies are interchangeable
-- only when they also need the same number of iterations. During a queue
-- each row must keep the particular recipe the player confirmed.
local function GroupOrders(orders, confirmed)
    local groups, byRecipe = {}, {}

    for i, order in ipairs(orders) do
        local recipes, count = order.choices, order.count
        local sizes = byRecipe[recipes] or {}
        local group = sizes[count]

        if not group then
            group = { index = i, count = count, orders = {}, options = {} }

            for _, r in ipairs(recipes) do
                if r.maximum >= count and (not confirmed or confirmed[order.row.key] == r.key) then
                    group.options[#group.options + 1] = { result = r, costs = {} }
                end
            end

            if #group.options == 0 then return end

            groups[#groups + 1] = group

            if not confirmed then
                byRecipe[recipes] = sizes
                sizes[count] = group
            end
        end

        group.orders[#group.orders + 1] = order
    end

    return groups
end

-- Reserve the solvent and any reagent present in every option. For the
-- rest, track the most each group could use. An ingredient that can cover
-- that entire demand cannot constrain the search or link two groups.
local function ReserveCommon(groups)
    local stock = {}

    local function Supply(item)
        local supply = stock[item.id]

        if not supply then
            supply = { left = item.usable, demand = 0, groups = {} }
            stock[item.id] = supply
        end

        return supply
    end

    for _, group in ipairs(groups) do
        local need = #group.orders * group.count
        local base = Supply(group.options[1].result.base)

        if base.left < need then return false end

        base.left = base.left - need
        group.uses = {}

        for _, option in ipairs(group.options) do
            for _, item in ipairs(option.result.mix.ingredients) do
                local supply = Supply(item)

                group.uses[supply] = (group.uses[supply] or 0) + 1
            end
        end

        for supply, uses in pairs(group.uses) do
            if uses == #group.options then
                if supply.left < need then return false end

                supply.left = supply.left - need
            else
                supply.demand = supply.demand + need
                supply.groups[#supply.groups + 1] = group
            end
        end
    end

    -- All mandatory reservations must be in place before testing scarcity.
    for _, group in ipairs(groups) do
        for _, option in ipairs(group.options) do
            for _, item in ipairs(option.result.mix.ingredients) do
                local supply = stock[item.id]

                if group.uses[supply] < #group.options and supply.left < supply.demand then
                    option.costs[#option.costs + 1] = supply
                end
            end
        end
    end

    return true
end

-- Return all groups connected through scarce optional ingredients. A
-- shortage elsewhere must never cause us to retry this component.
local function Component(first)
    local groups = { first }
    first.visited = true

    -- Appending neighbours to the list also queues them for inspection.
    for _, group in ipairs(groups) do
        for supply, uses in pairs(group.uses) do
            if uses < #group.options and supply.left < supply.demand and not supply.visited then
                supply.visited = true

                for _, other in ipairs(supply.groups) do
                    if not other.visited then
                        other.visited = true
                        groups[#groups + 1] = other
                    end
                end
            end
        end
    end

    table.sort(groups, function(a, b)
        if #a.options ~= #b.options then return #a.options < #b.options end

        return a.index < b.index
    end)

    return groups
end

-- Pick one ingredient to charge this recipe to when estimating capacity.
-- Prefer scarce ingredients used by many alternatives. Any ingredient
-- from the recipe gives a valid upper bound.
local function Charge(group, option)
    local best

    for _, supply in ipairs(option.costs) do
        if not best or supply.left / group.uses[supply] < best.left / group.uses[best] then
            best = supply
        end
    end

    return best
end

-- Count each charged ingredient's stock just once across alternatives.
-- Any shortfall must use the current recipe. Return nil if even that is
-- impossible. Check this group alone, then include each competing group
-- in turn. Different batch sizes can share stock, so compare raw units.
local function MinimumCopies(groups, i, first, needed)
    local current = groups[i]
    local counted = {}
    local missing, minimum = needed * current.count, 0

    for k = i, #groups do
        local group = groups[k]
        local remainder = 0

        if k > i then missing = missing + #group.orders * group.count end

        for j = k == i and first + 1 or 1, #group.options do
            local supply = Charge(group, group.options[j])

            -- An option without scarce costs can cover the whole group.
            if not supply then return minimum end

            if not counted[supply] then
                counted[supply] = true
                missing = missing - supply.left

                -- Leftovers cannot cover part of a copy. A later group
                -- may be able to use them, so round only the first bound.
                if k == i then remainder = remainder + supply.left % current.count end
            end
        end

        local shortfall = missing + remainder

        if shortfall > 0 then
            -- If this recipe needs stock already counted in full above,
            -- choosing it cannot cover any of the shortfall.
            for _, supply in ipairs(current.options[first].costs) do
                if counted[supply] then return nil end
            end

            minimum = math.max(minimum, math.ceil(shortfall / current.count))
        end
    end

    return minimum
end

-- Try counts in recipe preference order. Assigning k copies at once
-- avoids exploring permutations of the same set of recipes. Return true
-- and fill in each original order only when the whole component fits.
local function Solve(groups)
    local function Choose(i, first, needed)
        local group = groups[i]
        local option = group.options[first]
        -- If all costs were reserved or plentiful, using this recipe for
        -- every remaining copy leaves the most stock for later orders.
        local least = #option.costs == 0 and needed or MinimumCopies(groups, i, first, needed)

        if not least then return false end

        local most = needed

        for _, supply in ipairs(option.costs) do
            most = math.min(most, math.floor(supply.left / group.count))
        end

        for copies = most, least, -1 do
            local used = copies * group.count

            for _, supply in ipairs(option.costs) do supply.left = supply.left - used end

            local fits

            if copies < needed then
                fits = Choose(i, first + 1, needed - copies)
            else
                fits = i == #groups or Choose(i + 1, 1, #groups[i + 1].orders)
            end

            if fits then
                local done = #group.orders - needed

                for j = done + 1, done + copies do group.orders[j].result = option.result end

                return true
            end

            for _, supply in ipairs(option.costs) do supply.left = supply.left + used end
        end

        return false
    end

    return Choose(1, 1, #groups[1].orders)
end

-- Return a blocker on failure. Never reorder the display or craft queue.
local function Allocate(orders, confirmed)
    local groups = GroupOrders(orders, confirmed)

    if not groups or not ReserveCommon(groups) then return "Not enough materials" end

    for _, group in ipairs(groups) do
        if not group.visited and not Solve(Component(group)) then return "Not enough materials" end
    end
end

-- A failed search produces no jobs. Price one complete set of recipes
-- separately so the player can see the combined shortfalls. Prefer
-- recipes that add the fewest missing units, keeping list order for ties.
-- Alternative recipes may move a shortage to a different ingredient.
local function Shortages(orders)
    local totals, materials, alternatives = {}, {}, false

    local function Add(item, count)
        if not totals[item.id] then materials[#materials + 1] = item end

        totals[item.id] = (totals[item.id] or 0) + count
    end

    for _, order in ipairs(orders) do
        local best, cost

        -- The first copy may use a partial stack. Later copies can need
        -- more than any recipe can currently make. Price them in full.
        for _, recipe in ipairs(order.choices) do
            local missing = 0

            for _, item in ipairs(recipe.mix.ingredients) do
                local left = math.max(0, item.usable - (totals[item.id] or 0))

                missing = missing + math.max(0, order.count - left)
            end

            if best then alternatives = true end
            if not best or missing < cost then best, cost = recipe, missing end
        end

        order.row.details = { best.mix.name }
        Add(best.base, order.count)

        for _, item in ipairs(best.mix.ingredients) do Add(item, order.count) end
    end

    local rows = {}

    for _, item in ipairs(materials) do
        local need = totals[item.id]

        if need > item.usable then
            local stock = string.format("Need %d · %d usable", need, item.usable)

            if item.protected > 0 then stock = stock .. " · " .. item.protected .. " protected" end

            rows[#rows + 1] = { name = item.name, icon = item.icon, link = item.link, problem = true,
                subtitle = stock, value = (need - item.usable) .. " short" }
        end
    end

    if #rows > 0 then return rows, alternatives end
end

-- Price the marked rows in display order, allocate ingredients and merge
-- adjacent batches that ESO can craft in one request. Populate the plan in
-- place.
local function PlanOrders(p, choices, confirmed)
    local orders, totals = {}, {}

    for _, row in ipairs(p.rows) do
        if row.marked then
            -- Only the first copy can use the existing partial stack.
            -- Carry excess output from whole batches over to the next.
            local total = totals[row.product]

            if not total then
                total = { owned = row.stock.owned, needed = row.stock.owned + row.missing }
                totals[row.product] = total
            else
                total.needed = total.needed + portions
            end

            local recipes = choices[row.product]
            local yield = recipes[1].yield

            row.missing = total.needed - total.owned
            row.value = "Make " .. row.missing
            local count = math.ceil(row.missing / yield)

            orders[#orders + 1] = { row = row, choices = recipes, count = count, before = total.owned }
            total.owned = total.owned + count * yield
        end
    end

    p.problem = Allocate(orders, confirmed)

    if p.problem then
        if not confirmed then p.shortages, p.alternatives = Shortages(orders) end

        return
    end

    for _, order in ipairs(orders) do
        local row, r = order.row, order.result

        row.details = { r.mix.name }
        local job = p.jobs[#p.jobs]

        if job and job.product == row.product and job.result.key == r.key
            and job.count + order.count <= r.maximum then
            job.count = job.count + order.count
            job.after = job.after + order.count * r.yield
        else
            job = Job(r, order.count, order.before, row.product)
            job.orders = {}

            if row.questIndex then
                job.questIndex, job.questId = row.questIndex, row.questId
                job.condition, job.credit = row.condition, row.needed
            end

            p.jobs[#p.jobs + 1] = job
        end

        job.orders[#job.orders + 1] = row.key
    end
end

-- Return the reconciled selection, rows and jobs for the current inventory.
-- During a queue, confirmed maps each remaining order key to the recipe the
-- player reviewed.
function A.Master(inv, selection, confirmed)
    local result = master.Scan(spec)
    local rows, stock, journal = result.sealed, result.stock, result.accepted

    master.IncludeJournal(rows, journal, true)

    for _, row in ipairs(journal) do
        if row.product then
            row.stock = stock[row.product]

            if row.ready and not CanDeliver(row) then
                row.ready, row.problem = false, "Check backpack"
                row.details = { "Need " .. row.needed .. " unlocked from this character" }
            elseif not row.ready and row.stock.owned ~= row.current then
                -- Neither a stale counter nor a delayed inventory update
                -- is a reliable starting quantity for the next batch.
                row.problem = "Check journal"
            end
        end
    end

    master.Sort(rows, true)
    local choices = {}

    for _, row in ipairs(rows) do
        local kind = row.material == 239 and "Poison" or "Potion"

        row.subtitle = (row.questIndex and "Accepted" or "Sealed") .. " · " .. kind

        if not row.ready and not row.problem then
            row.missing = row.questIndex and row.needed - row.current or portions - row.stock.left
            local recipes, reason, details = choices[row.product]

            if not recipes then
                recipes, reason, details = MasterRecipes(inv, row)
                choices[row.product] = recipes
            end

            if not recipes then
                row.problem, row.details = reason, details
            else
                local result = recipes[1]

                row.details = { result.mix.name }
                row.icon = row.icon or result.icon
            end
        end

        if row.problem and row.details and row.details[1] then
            row.subtitle = row.subtitle .. " · " .. row.details[1]
        end

        row.value = row.ready and "Ready" or row.problem or ("Make " .. row.missing)
    end

    local p = master.Selection(rows, selection)

    p.rows, p.jobs = rows, {}
    PlanOrders(p, choices, confirmed)

    return p
end
