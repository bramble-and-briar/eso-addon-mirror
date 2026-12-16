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

local catalogue = LFRuneCrafterCatalogue
local writs = {}
catalogue.writs = writs
local pack, step = BAG_BACKPACK, QUEST_MAIN_STEP_INDEX
local glyphs = {}
for _, pair in ipairs(catalogue.glyphPairs) do
    for i = 2, 3 do
        glyphs[pair[i]] = { essence = pair[1], polarity = i }
    end
end

-- Resolve only the requested combination. The catalogue applies the same
-- passive, stack, discovery and protection checks as the Runes tab.
local function Recipe(id, level, quality, inventory, runes)
    local glyph = glyphs[id]
    local picks = { level[glyph.polarity], glyph.essence, catalogue.qualities[quality][2] }
    local recipe = catalogue.RuneCombination(picks, runes, inventory)
    recipe.preview = catalogue.FallbackGlyphLink(id, level, quality)
    if recipe.maximum == 0 then
        recipe.problem = recipe.limits[1] or "Unavailable"
    elseif not recipe.link and not recipe.discovery then
        recipe.problem = "No result"
    end
    return recipe
end

local function Describe(row, recipe)
    local link = recipe.preview
    row.name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    row.icon, row.quality = GetItemLinkInfo(link), GetItemLinkFunctionalQuality(link)
    row.recipe = recipe
end

local function DailyQuest()
    for _, quest in ipairs(CRAFT_ADVISOR_MANAGER.questMasterList or {}) do
        for _, c in ipairs(quest.conditionData) do
            if c.craftingType == CRAFTING_TYPE_ENCHANTING and not c.isMasterWrit
                and GetJournalQuestRepeatType(quest.questIndex) == QUEST_REPEAT_DAILY then
                return quest.questIndex
            end
        end
    end
end

local function DailyCondition(index, i)
    local text, owned, needed = GetJournalQuestConditionInfo(index, step, i)
    if not needed or needed <= 0 or not text or text == "" then return end
    -- The advisor can still list the writ when the journal has advanced
    -- to delivery. Only the glyph and the rune to acquire have item IDs.
    local id, material, skill = GetQuestConditionItemInfo(index, step, i)
    if id and id > 0 then return text, owned, needed, id, material, skill end
end

local function DailyStatus(index, glyphCondition)
    local ready = true
    for i = 1, GetJournalQuestNumConditions(index, step) do
        local text, owned, needed = DailyCondition(index, i)
        if text and owned < needed then
            -- An earlier acquisition step can still be open while ESO
            -- is registering the glyph we just crafted.
            if i == glyphCondition then return false, true end
            ready = false
        end
    end
    return ready, false
end

function writs.HasPendingDaily()
    local index = DailyQuest()
    return index ~= nil and not DailyStatus(index)
end

function writs.DailyReady(job)
    if GetJournalQuestId(job.questIndex) ~= job.questId then return false end
    return DailyStatus(job.questIndex, job.condition)
end

local function DailyRecipe(index, condition, id, inventory, runes)
    if not glyphs[id] then return end
    local function Matches(link)
        return DoesItemLinkFulfillJournalQuestCondition(link, index, step, condition, true)
    end
    for _, level in ipairs(catalogue.levels) do
        if Matches(catalogue.FallbackGlyphLink(id, level, 1)) then
            local recipe = Recipe(id, level, 1, inventory, runes)
            if recipe.link and not Matches(recipe.link) then recipe.problem = "Result mismatch" end
            return recipe
        end
    end
end

function writs.Daily(inventory, submittedKey)
    local rows, index = {}, DailyQuest()
    if not index then return rows end
    local _, runes = catalogue.Runes(inventory)
    -- The journal also includes the rune to acquire. Only the glyph
    -- condition has a crafting material code.
    for i = 1, GetJournalQuestNumConditions(index, step) do
        local text, owned, needed, id, material, skill = DailyCondition(index, i)
        if text then
            local missing = math.max(0, needed - owned)
            local row = { name = text, value = owned .. " / " .. needed, locked = true,
                ready = missing == 0, owned = math.min(owned, needed), needed = needed }
            row.subtitle = row.ready and "Requirement met" or "Acquire " .. missing
            if skill == CRAFTING_TYPE_ENCHANTING and material and material > 0 then
                local recipe = DailyRecipe(index, i, id, inventory, runes)
                if recipe then
                    Describe(row, recipe)
                    row.link = recipe.link or recipe.preview
                end
                if missing > 0 then
                    row.questIndex, row.questId, row.condition = index, GetJournalQuestId(index), i
                    row.key = row.questId .. ":" .. i
                    row.count = missing
                    row.problem = not recipe and "Unknown glyph" or recipe.problem
                    if row.key == submittedKey then
                        row.problem = "Waiting for journal update."
                    elseif recipe and not row.problem and recipe.maximum < missing then
                        row.problem = "Cannot craft the full quantity."
                    end
                    row.subtitle = row.problem or "Make " .. missing
                    row.short = row.problem ~= nil
                end
            elseif runes[id] then
                row.icon = runes[id].icon
            end
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- Sealed enchanting links use the glyph ID, a level code and a quality
-- index in the same fields read by WritWorthy and Lazy Writ Crafter.
local levels = { [207] = 150, [225] = 160 }
local function Product(link)
    local _, cp = GetItemLinkGlyphMinLevels(link)
    return GetItemLinkItemId(link) .. ":" .. (cp or 0) .. ":" .. GetItemLinkFunctionalQuality(link)
end

local function SlotId(slot)
    local uid = GetItemUniqueId(pack, slot)
    if uid then return Id64ToString(uid) end
end

local function Order(slot, link)
    local icon = GetItemLinkInfo(link)
    if not icon or not zo_strlower(icon):match("master_writ_enchanting%.dds$") then return end
    local row = { slot = slot, name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link)),
        link = link, icon = icon, count = 1 }
    row.key = SlotId(slot)
    local parts = { ZO_LinkHandler_ParseLink(link) }
    local id, cp, quality = tonumber(parts[10]), levels[tonumber(parts[11])], tonumber(parts[12])
    if not glyphs[id] or not cp or (quality ~= 4 and quality ~= 5) then
        row.problem = "Unknown writ"
        return row
    end
    row.product = id .. ":" .. cp .. ":" .. catalogue.qualities[quality][1]
    row.id, row.cp, row.qualityIndex = id, cp, quality
    row.level = catalogue.levels[cp == 160 and 1 or 2]
    return row
end

local function BackpackOrders(watched)
    local rows, made, uncertain = {}, {}, {}
    local player = GetUnitName("player")
    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, pack)) do
        local slot = data.slotIndex
        local id = GetItemId(pack, slot)
        if GetItemType(pack, slot) == ITEMTYPE_MASTER_WRIT then
            local row = Order(slot, GetItemLink(pack, slot, LINK_STYLE_DEFAULT))
            if row then
                rows[#rows + 1] = row
                if watched then watched[slot] = true end
            end
        elseif glyphs[id] then
            local link = GetItemLink(pack, slot, LINK_STYLE_DEFAULT)
            if IsItemLinkCrafted(link) then
                if watched then watched[slot] = true end
                local creator, product = GetItemCreatorName(pack, slot), Product(link)
                if not creator or creator == "" then
                    uncertain[product] = true
                elseif creator == player then
                    made[product] = (made[product] or 0) + GetSlotStackSize(pack, slot)
                end
            end
        end
    end
    -- Allocate duplicates before display sorting. Keep the original count
    -- to verify that a craft actually added the expected glyph.
    table.sort(rows, function(a, b) return a.slot < b.slot end)
    local used = {}
    for _, row in ipairs(rows) do
        local product = row.product
        row.made = made[product] or 0
        if row.made > (used[product] or 0) then
            used[product] = (used[product] or 0) + 1
            row.ready, row.problem = true, nil
        elseif uncertain[product] then
            row.problem = "Check match"
        elseif not row.key or row.key == "0" then
            row.problem = "Unavailable"
        end
    end
    rows.made = made
    return rows
end

-- Use the same matches as the master writs tab, without a station preview.
function writs.InitializeInventoryMarkers(settings)
    local list, ready, watched, scheduled
    local function UpdateRow(row, slot)
        local marker = row.lfRuneCrafterTick
        local id = ready and slot.bagId == pack and ready[slot.slotIndex]
        -- A recycled row or a replacement in the same slot can precede the refresh.
        if not id or id ~= SlotId(slot.slotIndex) then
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
            row.lfRuneCrafterTick = marker
        end
        marker:SetHidden(false)
    end

    local function Refresh()
        ready, watched = {}, {}
        for _, order in ipairs(BackpackOrders(watched)) do
            if order.ready and order.key and order.key ~= "0" then ready[order.slot] = order.key end
        end
        ZO_ScrollList_RefreshVisible(list, nil, UpdateRow)
    end

    local function Changed(_, bag, slot)
        if scheduled or not watched then return end
        -- Remember previous matches so removing a glyph also clears its tick.
        if slot and not watched[slot] and GetItemType(bag, slot) ~= ITEMTYPE_MASTER_WRIT
            and not glyphs[GetItemId(bag, slot)] then return end
        local pending = watched
        scheduled = true
        zo_callLater(function()
            if watched ~= pending then return end
            scheduled = nil
            Refresh()
        end, 100)
    end

    local function Watch(enable)
        if enable == (watched ~= nil) then return end
        local key = "LFRuneCrafterInventory"
        if enable then
            EVENT_MANAGER:RegisterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Changed)
            EVENT_MANAGER:AddFilterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, pack)
            EVENT_MANAGER:RegisterForEvent(key, EVENT_INVENTORY_FULL_UPDATE, Changed)
            Refresh()
        else
            EVENT_MANAGER:UnregisterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
            EVENT_MANAGER:UnregisterForEvent(key, EVENT_INVENTORY_FULL_UPDATE)
            ready, watched, scheduled = nil, nil, nil
            ZO_ScrollList_RefreshVisible(list, nil, UpdateRow)
        end
    end

    local function Apply()
        if settings.markCompleted and not list then
            list = ZO_PlayerInventoryList
            local backpack = ZO_ScrollList_GetDataTypeTable(list, 1)
            SecurePostHook(backpack, "setupCallback", UpdateRow)
            ZO_PostHookHandler(list, "OnEffectivelyShown", function() Watch(settings.markCompleted) end)
            ZO_PostHookHandler(list, "OnEffectivelyHidden", function() Watch(false) end)
        end
        Watch(settings.markCompleted and not list:IsHidden())
    end
    Apply()
    return Apply
end

function writs.Master(inventory)
    local rows, recipes = BackpackOrders(), {}
    local _, runes = catalogue.Runes(inventory)
    for _, row in ipairs(rows) do
        local product = row.product
        if product then
            local recipe = recipes[product]
            if not recipe then
                recipe = Recipe(row.id, row.level, row.qualityIndex, inventory, runes)
                if Product(recipe.preview) ~= product or (recipe.link and Product(recipe.link) ~= product) then
                    recipe.problem = "Result mismatch"
                end
                recipes[product] = recipe
            end
            Describe(row, recipe)
            if not row.ready then row.problem = row.problem or recipe.problem end
            row.subtitle = "CP " .. row.cp .. " · " .. GetString("SI_ITEMQUALITY", row.quality)
        end
        row.locked = row.ready or row.problem ~= nil
        row.short = row.problem ~= nil
        row.value = row.ready and "Item ready" or row.problem or "Can craft"
        if row.problem and #row.problem > 17 then
            row.value, row.subtitle = "Blocked", row.problem
        end
        row.sortName = zo_strlower(row.name)
    end
    return rows
end

local function AddJob(plan, row)
    local recipe = row.recipe
    if not recipe then plan.problem = row.problem return end
    plan.jobs[#plan.jobs + 1] = row
    plan.total = plan.total + row.count
    plan.problem = plan.problem or row.problem
    for _, rune in ipairs(recipe.materials) do
        if rune.id then
            local material = plan.byId[rune.id]
            if not material then
                material = { name = rune.name, icon = rune.icon, quality = rune.quality, link = rune.link,
                    available = rune.available, needed = 0 }
                plan.byId[rune.id] = material
                plan.materials[#plan.materials + 1] = material
            end
            material.needed = material.needed + row.count
            material.short = material.needed > material.available
            if material.short then plan.problem = plan.problem or "Not enough available " .. rune.name end
        end
    end
end

function writs.Plan(mode, rows, selection, byName)
    local p = { materials = {}, byId = {}, jobs = {}, total = 0, free = GetNumBagFreeSlots(pack) }
    local ready, count = 0, 0
    if mode == "daily" then
        for _, row in ipairs(rows) do
            ready, count = ready + row.owned, count + row.needed
            if row.count then AddJob(p, row) end
        end
        p.title, p.action = "Writ requirements", "Craft writ"
        p.subtitle = ready .. " / " .. count .. " ready · Normal"
        if #rows == 0 then
            p.subtitle = "No active daily writ for this craft."
        elseif ready == count then
            p.action, p.hint = "Writ complete", "All required items are ready."
        elseif #p.jobs == 0 then
            p.hint = "Check the remaining requirements in your journal."
        elseif #p.jobs > 1 then
            p.problem = "Check this writ in the default UI."
        end
    else
        table.sort(rows, function(a, b)
            if not byName and a.quality ~= b.quality then return (a.quality or 0) > (b.quality or 0) end
            if a.sortName ~= b.sortName then return a.sortName < b.sortName end
            -- Keep identical products together even when sorting by name
            -- mixes qualities or two tiers have the same display name.
            if a.product ~= b.product then return (a.product or "") < (b.product or "") end
            return a.slot < b.slot
        end)
        p.selected, p.available = {}, {}
        for _, row in ipairs(rows) do
            if row.ready then ready = ready + 1 end
            if not row.locked then
                count = count + 1
                p.available[row.key] = row.link
                if selection[row.key] == row.link then
                    p.selected[row.key] = row.link
                    AddJob(p, row)
                end
            end
        end
        p.title = #rows .. (#rows == 1 and " sealed writ" or " sealed writs") .. " in backpack"
        p.subtitle = p.total .. " selected · " .. ready .. " ready · " .. (#rows - ready - count) .. " blocked"
        p.action = count == p.total and "Craft " .. p.total or "Craft selected (" .. p.total .. ")"
        p.confirm = "Confirm " .. p.total .. (p.total == 1 and " glyph" or " glyphs")
        p.selectAll = count > p.total
    end
    if p.total > p.free then p.problem = "Not enough free backpack slots." end
    return p
end

function writs.SameJobs(before, after, offset)
    offset = offset or 0
    if #before ~= #after + offset then return false end
    for i, row in ipairs(after) do
        local old = before[i + offset]
        if old.key ~= row.key or old.link ~= row.link or old.count ~= row.count
            or old.recipe.key ~= row.recipe.key then return false end
    end
    return true
end
