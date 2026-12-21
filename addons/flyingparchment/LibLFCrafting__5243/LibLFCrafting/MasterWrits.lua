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

local master = {}
LibLFCrafting.MasterWrits = master

local pack = BAG_BACKPACK
local skills = {
    clothier = CRAFTING_TYPE_CLOTHIER, jewelry = CRAFTING_TYPE_JEWELRYCRAFTING,
    woodworking = CRAFTING_TYPE_WOODWORKING, blacksmithing = CRAFTING_TYPE_BLACKSMITHING,
    alchemy = CRAFTING_TYPE_ALCHEMY, enchanting = CRAFTING_TYPE_ENCHANTING, provisioning = CRAFTING_TYPE_PROVISIONING,
}

local function Identity(slot)
    local uid = GetItemUniqueId(pack, slot)
    local key = uid and Id64ToString(uid)

    if key and key ~= "0" then return key end
end

-- The advisor filters by station and available sets. Read the journal
-- directly, including satisfied conditions hidden from the quest tracker.
local remembered = {}

-- Return the main-step orders for this journal slot, or reuse the last
-- known orders if the same quest has advanced to delivery.
local function ReadQuest(index)
    -- On PC PTS, Masterful Jewelry (6451) kept its main-step craft
    -- condition at 1/1 alongside the delivery objective, even after
    -- /reloadui. GetQuestConditionMasterWritInfo still returned the
    -- same template, set, trait and quality. The condition's completion
    -- flag stayed false and both slot and link checks returned false.
    -- Read the target even at full credit so a fresh scan reserves it
    -- before allocating any gear to identical sealed writs.
    local step = QUEST_MAIN_STEP_INDEX
    local orders

    for i = 1, GetJournalQuestNumConditions(index, step) do
        local _, current, needed, fail, _, _, _, kind = GetJournalQuestConditionInfo(index, step, i)

        if not fail and kind == QUEST_CONDITION_TYPE_CRAFT_RANDOM_WRIT_ITEM and needed > 0 then
            local item, material, skill, quality, template, set, trait, style, encoded =
                GetQuestConditionMasterWritInfo(index, step, i)

            if skill then
                orders = orders or { id = GetJournalQuestId(index) }
                orders[#orders + 1] = { questIndex = index, questId = orders.id, condition = i,
                    skill = skill, current = current, needed = needed,
                    item = item, material = material, target = quality, template = template,
                    set = set, trait = trait, style = style, encoded = encoded }
            end
        end
    end

    -- Keep this fallback session-local. The delivery-only tests simulate
    -- a missing craft condition. Check the journal after /reloadui on
    -- the affected craft before considering SavedVariables, since a
    -- stale target could reserve items for a different writ.
    local previous = remembered[index]

    if not orders and previous and previous.id == GetJournalQuestId(index)
        and (GetJournalQuestIsComplete(index) or IsJournalQuestStepEnding(index, step)) then
        for _, order in ipairs(previous) do order.current = order.needed end

        return previous
    end

    remembered[index] = orders

    return orders
end

-- Decoders have a private extension table. Never put decoded fields in
-- the journal cache, which can be reused after the item condition vanishes.
local function CopyOrder(order)
    local copy = {}

    for k, v in pairs(order) do copy[k] = v end

    copy.extra = {}
    return copy
end

-- Return copies of accepted master writ conditions, optionally limited to
-- one crafting type. Each has questIndex, questId, condition, current and
-- needed. Decode the copies freely without changing the delivery cache.
function master.Accepted(filter)
    local orders = {}

    for _, quest in ipairs(QUEST_JOURNAL_MANAGER:GetQuestList()) do
        local conditions = ReadQuest(quest.questIndex)

        if conditions then
            for _, order in ipairs(conditions) do
                if not filter or filter == order.skill then
                    orders[#orders + 1] = CopyOrder(order)
                end
            end
        end
    end

    return orders
end

-- Sealed link positions follow WritWorthy and Lazy Writ Crafter.
-- For equipment the first field is a template, not the quest's item ID.
local function Sealed(slot, bySkill)
    local link = GetItemLink(pack, slot, LINK_STYLE_DEFAULT)
    local icon = GetItemLinkInfo(link)
    local skill = icon and skills[zo_strlower(icon):match("master_writ_(%a+)%.dds$")]
    local batch = bySkill[skill]
    if not batch then return end

    local parts = { ZO_LinkHandler_ParseLink(link) }
    local row = { extra = {}, slot = slot, key = Identity(slot), skill = skill, link = link, icon = icon,
        material = tonumber(parts[11]), target = tonumber(parts[12]), set = tonumber(parts[13]),
        trait = tonumber(parts[14]), style = tonumber(parts[15]) }

    if skill == CRAFTING_TYPE_ALCHEMY then
        row.material = tonumber(parts[10])
        row.effects = { tonumber(parts[11]), tonumber(parts[12]), tonumber(parts[13]) }
    elseif skill == CRAFTING_TYPE_PROVISIONING or skill == CRAFTING_TYPE_ENCHANTING then
        row.item = tonumber(parts[10])
    else
        row.template = tonumber(parts[10])
    end

    batch.spec.decode(row)
    batch.rows[#batch.rows + 1] = row
end

-- Return the shared stock record for this product or equipment set.
local function Stock(batch, key)
    local stock = batch.stock[key]

    if not stock then
        stock = { owned = 0, room = 0, reserved = 0 }
        batch.stock[key] = stock
    end

    return stock
end

-- Count this character's crafted stock, optionally restricted to product.
-- Keep unidentified creators separate so they cannot earn a completion tick.
local function ReadItem(batch, slot, player, product)
    local link = GetItemLink(pack, slot, LINK_STYLE_DEFAULT)
    if not IsItemLinkCrafted(link) then return end

    local key = batch.spec.stockKey(link)
    if not key or (product and key ~= product) then return end

    local creator = GetItemCreatorName(pack, slot)
    local unknown = not creator or creator == ""
    if not unknown and zo_strformat(SI_UNIT_NAME, creator) ~= player then return end

    local stock = Stock(batch, key)

    if batch.spec.matches then
        stock[#stock + 1] = { link = link, unknown = unknown }
    elseif unknown then
        stock.uncertain = true
    else
        local count, capacity = GetSlotStackSize(pack, slot)

        stock.owned = stock.owned + count

        if capacity then
            stock.room = stock.room + capacity - count
            stock.capacity = capacity
        end
    end
end

-- Count this character's crafted backpack stack items, including reserved
-- stock. Pass the expected stockKey as product when several variants
-- share itemId, as for glyphs. Use this to verify delayed inventory updates.
function master.Owned(spec, itemId, product, eligible)
    product = product or itemId

    local batch = { spec = spec, stock = {} }
    local player = zo_strformat(SI_UNIT_NAME, GetUnitName("player"))

    for slot = 0, GetBagSize(pack) - 1 do
        if (not itemId or GetItemId(pack, slot) == itemId) and (not eligible or eligible(pack, slot)) then
            ReadItem(batch, slot, player, product)
        end
    end

    return Stock(batch, product).owned
end

-- Branch on problemCode. The player-facing wording can change independently.
local problems = {
    uncertain = "Check match",
    reserved = "Accepted writ",
    unavailable = "Unavailable",
    journal = "Check journal",
}

local function Block(row, code)
    row.problemCode, row.problem = code, problems[code]
end

-- Consume one unused, definite match. Return false with a warning when
-- only a possible match is available.
local function Take(items, row, matches)
    local uncertain

    for _, item in ipairs(items) do
        if not item.used then
            local match = matches(row, item.link)

            if match == true and not item.unknown then
                item.used = true

                return true
            elseif match then
                uncertain = true
            end
        end
    end

    if uncertain then return false, "uncertain" end

    return false
end

-- Allocate individual pieces to accepted orders before sealed writs.
local function AssignPieces(batch, matches)
    -- A missing piece blocks only sealed orders with the same requirements,
    -- even at a different set bench.
    local missing = {}

    for _, order in ipairs(batch.accepted) do
        for i = 1, order.needed do
            local found, problem = Take(batch.stock[order.set] or {}, order, batch.spec.matches)

            if not found then
                missing[order.product] = problem or "reserved"
                break
            end
        end
    end

    for _, row in ipairs(batch.rows) do
        local problem = missing[row.product]

        if not problem then
            row.ready, problem = Take(batch.stock[row.set] or {}, row, matches)
        end

        if not row.ready and problem then Block(row, problem) end
    end
end

-- Reserve the full journal requirement, including credited portions,
-- then allocate one writ's quantity to each sealed order in slot order.
local function AssignStacks(batch)
    local quantity = batch.spec.quantity

    for _, order in ipairs(batch.accepted) do
        local stock = Stock(batch, order.product)
        stock.reserved = stock.reserved + order.needed
    end

    for _, row in ipairs(batch.rows) do
        if row.product then
            local stock = Stock(batch, row.product)
            row.stock = stock

            -- Keep the absolute count for checking results. All copies
            -- share the final remainder for planning partial stacks.
            stock.left = stock.left or math.max(0, stock.owned - stock.reserved)

            if stock.left >= quantity then
                row.ready = true
                stock.left = stock.left - quantity
            elseif stock.uncertain then
                Block(row, "uncertain")
            elseif stock.owned < stock.reserved then
                Block(row, "reserved")
            end
        end
    end
end

-- Scan the backpack once across all specs. Return a batch per spec and
-- record relevant slots in watched when tracking inventory changes.
local function Scan(specs, filter, prepare, watched, accepted)
    local bySkill, byType, batches = {}, {}, {}

    for _, spec in ipairs(specs) do
        local batch = { spec = spec, rows = {}, journal = {}, accepted = {}, stock = {} }
        batches[#batches + 1] = batch

        for _, skill in ipairs(spec.skills) do
            if not filter or skill == filter then bySkill[skill] = batch end
        end

        for _, kind in ipairs(spec.types) do
            byType[kind] = byType[kind] or {}
            table.insert(byType[kind], batch)
        end
    end

    local player = zo_strformat(SI_UNIT_NAME, GetUnitName("player"))

    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, pack)) do
        local slot = data.slotIndex
        local kind = GetItemType(pack, slot)

        if kind == ITEMTYPE_MASTER_WRIT then
            Sealed(slot, bySkill)
        elseif byType[kind] then
            for _, batch in ipairs(byType[kind]) do ReadItem(batch, slot, player) end
        end

        if watched and (kind == ITEMTYPE_MASTER_WRIT or byType[kind]) then watched[slot] = true end
    end

    for _, source in ipairs(accepted or master.Accepted(filter)) do
        local batch = bySkill[source.skill]

        if batch then
            local order = CopyOrder(source)
            batch.spec.decode(order)

            -- Show every order for this craft, but only reserve known products.
            batch.journal[#batch.journal + 1] = order

            if order.product then batch.accepted[#batch.accepted + 1] = order end
        end
    end

    for _, batch in ipairs(batches) do
        local rows = batch.rows
        local matches = prepare and prepare(rows) or batch.spec.matches

        -- Resolve station patterns before allocating, then use slot order
        -- regardless of the order in which sets were visited or displayed.
        table.sort(rows, function(a, b) return a.slot < b.slot end)

        if matches then
            AssignPieces(batch, matches)
        else
            AssignStacks(batch)
        end

        for _, row in ipairs(rows) do
            if not row.key and not row.ready and not row.problem then Block(row, "unavailable") end
        end
    end

    return batches
end

-- Return separate arrays of sealed and accepted orders, including
-- unsupported journal conditions. Only known products reserve stock.
function master.Scan(spec, options)
    options = options or {}
    local batch = Scan({ spec }, options.skill, options.prepare)[1]

    return {
        sealed = batch.rows, accepted = batch.journal, stock = batch.stock,
        hasReservations = #batch.accepted > 0,
    }
end

-- A journal order has no sealed link. Include the target as well as
-- the quest identity so replacing a requirement invalidates a review.
local function JournalKey(w)
    return table.concat({ "quest", w.questIndex, w.questId, w.condition, w.product, w.material or 0 }, ":")
end

-- Append journal rows from Scan to rows in place before sorting. Set
-- stackable for orders that may require several portions per condition.
function master.IncludeJournal(rows, journal, stackable)
    for _, w in ipairs(journal) do
        if w.product then
            w.key = JournalKey(w)

            -- A credited condition can still have a false completion flag.
            w.ready = w.current >= w.needed

            if not stackable and not w.ready and w.needed ~= 1 then Block(w, "journal") end
        end

        rows[#rows + 1] = w
    end
end

-- Between steps, check that the journal key from IncludeJournal still
-- identifies an uncredited, single-item order for this spec and skill.
function master.JournalValid(spec, skill, key)
    for _, w in ipairs(master.Accepted(skill)) do
        spec.decode(w)

        if w.product and JournalKey(w) == key and w.needed == 1 and w.current == 0 then return true end
    end

    return false
end

-- Sort in place, accepted quests first. For sealed rows provide sortName
-- and optionally group and quality. Pass true to skip quality ordering.
function master.Sort(rows, byName)
    table.sort(rows, function(a, b)
        if a.questIndex or b.questIndex then
            if not a.questIndex or not b.questIndex then return b.questIndex == nil end
            if a.questIndex ~= b.questIndex then return a.questIndex < b.questIndex end

            return a.condition < b.condition
        end

        local aq, bq = a.quality or 0, b.quality or 0

        if not byName and aq ~= bq then return aq > bq end
        if a.sortName ~= b.sortName then return a.sortName < b.sortName end

        if a.group ~= b.group then
            if not a.group or not b.group then return a.group == nil end

            return a.group < b.group
        end

        return a.slot < b.slot
    end)
end

local function SelectionTarget(row)
    if row.questIndex then return row.product end

    return row.link
end

-- Toggle an available row in the selection map, then call Selection to
-- update row.marked and the counts.
function master.Toggle(row, selection)
    selection[row.key] = not row.marked and SelectionTarget(row) or nil
end

-- Reconcile the previous selection (initially {}) against fresh rows.
-- Set row.marked and return a table with selected and available maps,
-- count, ready, blocked and title. Pass its selected map back to Selection
-- after the next scan.
function master.Selection(rows, selection)
    local sealed = 0
    local p = { selected = {}, available = {}, count = 0, ready = 0, blocked = 0 }

    for _, row in ipairs(rows) do
        if not row.questIndex then sealed = sealed + 1 end

        row.marked = false

        if row.ready then
            p.ready = p.ready + 1
        elseif row.problem or not row.key then
            p.blocked = p.blocked + 1
        else
            local target = SelectionTarget(row)
            p.available[row.key] = target

            if selection[row.key] == target then
                p.selected[row.key], row.marked = target, true
                p.count = p.count + 1
            end
        end
    end

    p.title = sealed .. (sealed == 1 and " sealed writ" or " sealed writs") .. " in backpack"

    if sealed < #rows then p.title = "Active quest · " .. p.title end

    return p
end

-- Return a tooltip line only when usable stock (have) falls short.
-- Pass protected separately for locked items.
function master.Shortage(name, need, have, protected)
    if have >= need then return end

    if protected and protected > 0 then
        return string.format("%s · %d short (need %d, have %d usable, %d protected)",
            name, need - have, need, have, protected)
    end

    return string.format("%s · %d missing (need %d, have %d)", name, need - have, need, have)
end

-- After setting ItemTooltip's link, append the supplied lines in colour.
function master.AddDetails(lines, colour)
    if not lines or #lines == 0 then return end

    ZO_Tooltip_AddDivider(ItemTooltip)

    for _, line in ipairs(lines) do
        ItemTooltip:AddLine(line, "ZoFontGameMedium", colour:UnpackRGB())
    end
end

-- The stock result handler also displays currencies and runs separately
-- from the craft completion event. Ask the owner about the current job
-- at display time, without keeping a list of previously crafted items.
local resultFilters = {}

-- Register once per addon name. Return true from matches(link) to hide
-- the stock item notification for the current request. Recheck the active
-- station and pending product each time, including during verification.
function master.RegisterResultFilter(name, matches)
    if not next(resultFilters) then
        -- Hook the class so later class hooks still reach the keyboard
        -- instance. Older consumer mocks define the method directly.
        local keyboard = ZO_CraftingResults_Keyboard or CRAFTING_RESULTS

        ZO_PreHook(keyboard, "DisplayCraftingResult", function(self, result)
            if self ~= CRAFTING_RESULTS or result.resultType ~= ZO_CRAFTING_RESULT_TYPE.ITEM then return end

            local link = result.itemLink
            if not link or link == "" then return end

            for _, filter in pairs(resultFilters) do
                if filter(link) then return true end
            end
        end)
    end

    resultFilters[name] = matches
end

-- All consumers share a single inventory hook. A delayed update belongs
-- only to the view that scheduled it, even across a quick close/reopen.
local registrations, owners, list, watching = {}, {}

-- Return a delivery record for one fully credited master writ, or nil
-- if the journal slot cannot be matched unambiguously.
function master.Delivery(index)
    local id = GetJournalQuestId(index)

    if not LibLFCrafting.Writs.IsMasterQuestId(id) then return end

    local orders = ReadQuest(index)
    if not orders or #orders ~= 1 then return end

    local order = orders[1]

    if order.current >= order.needed then
        local selection = CopyOrder(order)
        selection.master, selection.index, selection.quest = true, index, id
        return selection
    end
end

-- The addon owns product-specific checks. Alchemy must fail closed if
-- no decoder registered a delivery check, even with markers disabled.
function master.CanDeliver(selection)
    local owner = owners[selection.skill]
    local check = owner and owner.spec.canDeliver

    if check then return check(CopyOrder(selection)) == true end

    return selection.skill ~= CRAFTING_TYPE_ALCHEMY
end

local eventKey = "LibLFCraftingMasterWrits"

-- Recheck slot identity before showing a tick on a recycled inventory row.
local function UpdateRow(row, slot)
    local marker = row.lfMasterWritTick
    local key = watching and slot.bagId == pack and watching.ready[slot.slotIndex]

    if not key or key ~= Identity(slot.slotIndex) then
        if marker then marker:SetHidden(true) end

        return
    end

    if not marker then
        local button = row:GetNamedChild("Button")

        marker = WINDOW_MANAGER:CreateControl(nil, button, CT_TEXTURE)
        marker:SetDimensions(22, 22)
        marker:SetTexture("EsoUI/Art/Miscellaneous/check_icon_32.dds")
        marker:SetColor(0.15, 1, 0.2, 1)
        marker:SetDrawTier(DT_HIGH)
        marker:SetAnchor(BOTTOMRIGHT, button:GetNamedChild("Icon"), BOTTOMRIGHT, 2, 2)
        row.lfMasterWritTick = marker
    end

    marker:SetHidden(false)
end

-- Rebuild the shared set of marked slots and repaint visible rows.
local function Refresh()
    local slots, ready = {}, {}
    watching.accepted = watching.accepted or master.Accepted()
    local batches = Scan(watching.specs, nil, nil, slots, watching.accepted)

    for _, batch in ipairs(batches) do
        for _, row in ipairs(batch.rows) do
            if row.ready and row.key then ready[row.slot] = row.key end
        end
    end

    watching.ready, watching.slots, watching.scheduled = ready, slots, nil
    ZO_ScrollList_RefreshVisible(list, nil, UpdateRow)
end

-- Coalesce inventory changes for the current visit to the backpack.
local function Changed()
    local pending = watching
    if not pending or pending.scheduled then return end

    pending.scheduled = true

    zo_callLater(function()
        if watching == pending then Refresh() end
    end, 100)
end

local function QuestChanged()
    -- Invalidate even if a bag event already scheduled a refresh.
    if watching then watching.accepted = nil end

    Changed()
end

-- Include previously watched slots so removing the last item triggers a scan.
local function SlotChanged(_, bag, slot)
    if not watching or watching.scheduled then return end

    local kind = GetItemType(bag, slot)

    if watching.slots[slot] or kind == ITEMTYPE_MASTER_WRIT or watching.types[kind] then Changed() end
end

-- Watch bag and quest changes only while the list is shown and at least
-- one registration has completion ticks enabled.
local function Watch(show)
    local specs, types = {}, {}

    if show then
        for _, registration in pairs(registrations) do
            if registration.enabled() then
                local spec = registration.spec
                specs[#specs + 1] = spec

                for _, kind in ipairs(spec.types) do types[kind] = true end
            end
        end
    end

    local enabled = #specs > 0

    if enabled ~= (watching ~= nil) then
        for _, event in ipairs({ EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_INVENTORY_FULL_UPDATE,
            EVENT_QUEST_ADVANCED, EVENT_QUEST_LIST_UPDATED,
            EVENT_QUEST_CONDITION_COUNTER_CHANGED }) do
            if enabled then
                local callback = QuestChanged

                if event == EVENT_INVENTORY_SINGLE_SLOT_UPDATE then
                    callback = SlotChanged
                elseif event == EVENT_INVENTORY_FULL_UPDATE then
                    callback = Changed
                end

                EVENT_MANAGER:RegisterForEvent(eventKey, event, callback)
            else
                EVENT_MANAGER:UnregisterForEvent(eventKey, event)
            end
        end

        if enabled then
            EVENT_MANAGER:AddFilterForEvent(eventKey, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, pack)
        end
    end

    if enabled then
        watching = { specs = specs, types = types }
        Refresh()
    elseif watching then
        watching = nil
        ZO_ScrollList_RefreshVisible(list, nil, UpdateRow)
    end
end

-- Install shared hooks once, then apply all current marker preferences.
local function Apply()
    if not list then
        -- Track quest identity even while ticks are off. Only inspect
        -- the new quest here, without scanning the backpack.
        EVENT_MANAGER:RegisterForEvent(eventKey, EVENT_QUEST_ADDED, function(_, index)
            if index then
                remembered[index] = nil
                ReadQuest(index)
            end

            QuestChanged()
        end)

        EVENT_MANAGER:RegisterForEvent(eventKey, EVENT_QUEST_REMOVED, function(_, _, index)
            if index then remembered[index] = nil end

            QuestChanged()
        end)

        list = ZO_PlayerInventoryList
        SecurePostHook(ZO_ScrollList_GetDataTypeTable(list, 1), "setupCallback", UpdateRow)
        ZO_PostHookHandler(list, "OnEffectivelyShown", function() Watch(true) end)
        ZO_PostHookHandler(list, "OnEffectivelyHidden", function() Watch(false) end)
    end

    Watch(not list:IsHidden())
end

-- Register once per addon. Call the returned function after changing
-- the enabled() preference. Keep the spec registered even with ticks off
-- so alchemy hand-in can still decode the required effects.
--
-- Supply arrays of crafting types (skills) and product item types (types).
-- decode(row) sets row.product to the same key for a sealed order (slot,
-- key, link) and its Accepted counterpart. Leave unsupported products nil.
-- Alchemy uses effects on sealed rows and encoded on journal rows.
--
-- For stacks supply quantity per writ and stockKey(link) returning the
-- product key. For equipment stockKey returns the set ID instead. Supply
-- matches(row, link) returning true, "uncertain" or false for each piece.
function master.Register(spec, enabled)
    assert(type(enabled) == "function", "Missing marker preference")
    local registration = { spec = spec, enabled = enabled }

    for _, skill in ipairs(spec.skills) do
        local owner = owners[skill]
        assert(not owner or owner.spec == spec, "Duplicate master writ skill")
    end

    registrations[spec] = registration

    for _, skill in ipairs(spec.skills) do owners[skill] = registration end

    Apply()

    return Apply
end
