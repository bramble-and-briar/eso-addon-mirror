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

local daily = LibLFCrafting.DailyWrits

local function DailyCondition(index, i)
    local text, owned, needed = daily.Condition(index, i)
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
    local index = daily.Find(CRAFTING_TYPE_ENCHANTING)
    return index ~= nil and not DailyStatus(index)
end

function writs.DailyReady(job)
    if GetJournalQuestId(job.questIndex) ~= job.questId then return false end
    if daily.Ending(job.questIndex) then return true, false end
    return DailyStatus(job.questIndex, job.condition)
end

-- A late completion can belong to a different craft after leaving the
-- station. Compare with the submitted glyph even if the quest has advanced.
function writs.MatchesDailyResult(job)
    local id = GetItemLinkItemId(job.link)
    local quality = GetItemLinkFunctionalQuality(job.link)
    local wantedLevel, wantedCP = GetItemLinkGlyphMinLevels(job.link)

    for i = 1, GetNumLastCraftingResultItemsAndPenalty() do
        local link = GetLastCraftingResultItemLink(i, LINK_STYLE_DEFAULT)

        if link and link ~= "" and GetItemLinkItemId(link) == id and GetItemLinkFunctionalQuality(link) == quality then
            local level, cp = GetItemLinkGlyphMinLevels(link)
            if level == wantedLevel and cp == wantedCP then return true end
        end
    end

    return false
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

function writs.Daily(inventory, requests)
    local rows, index = {}, daily.Find(CRAFTING_TYPE_ENCHANTING, true)
    requests:Check(index)
    if not index then return rows end
    rows.active = true
    if daily.Ending(index) then
        rows.delivery = true
        return rows
    end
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
                    if requests:Pending(i, index) then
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

    -- The delivery objective can replace both items before the ending step.
    if #rows == 0 then rows.delivery = daily.Read(index).crafted end

    return rows
end

-- Sealed enchanting links use the glyph ID, a level code and a quality
-- index in the same fields read by WritWorthy and Lazy Writ Crafter.
local levels = { [207] = 150, [225] = 160 }
local function Product(link)
    local _, cp = GetItemLinkGlyphMinLevels(link)
    return GetItemLinkItemId(link) .. ":" .. (cp or 0) .. ":" .. GetItemLinkFunctionalQuality(link)
end

function writs.MatchesResult(row, link)
    -- A glyph ID is shared by all levels and qualities of that effect.
    return GetItemLinkItemId(link) == row.id and Product(link) == row.product
end

local master = LibLFCrafting.MasterWrits
writs.channel = LibLFCrafting.Crafting.Channel(CRAFTING_TYPE_ENCHANTING)
local function Decode(row)
    if row.link then row.name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(row.link)) end
    local id, cp, quality = row.item, levels[row.material], row.target
    local glyph = glyphs[id]
    if not glyph or (quality ~= 4 and quality ~= 5) then
        row.problem = "Unknown writ"
        return
    end
    if row.questIndex then
        -- The craft advisor resolves journal material IDs directly. ESO
        -- returns nil for undiscovered runes, so retain the known codes
        -- used by sealed writs in that case.
        local potency, essence, aspect = GetRunesForItemIdIfKnown(id, row.material, quality)
        if potency then
            if essence ~= glyph.essence or aspect ~= catalogue.qualities[quality][2] then
                row.problem = "Result mismatch"
                return
            end
            cp = potency == catalogue.levels[1][glyph.polarity] and 160
                or potency == catalogue.levels[2][glyph.polarity] and 150 or nil
        end
    end
    if not cp then
        row.problem = "Unknown writ"
        return
    end
    row.product = id .. ":" .. cp .. ":" .. catalogue.qualities[quality][1]
    row.group, row.count = row.product, 1
    row.id, row.cp, row.extra.qualityIndex = id, cp, quality
    row.level = catalogue.levels[cp == 160 and 1 or 2]
end

local spec = {
    skills = { CRAFTING_TYPE_ENCHANTING },
    types = { ITEMTYPE_GLYPH_ARMOR, ITEMTYPE_GLYPH_WEAPON, ITEMTYPE_GLYPH_JEWELRY },
    decode = Decode, stockKey = Product, quantity = 1,
}

function writs.InitializeInventoryMarkers(settings)
    return master.Register(spec, function() return settings.markCompleted end)
end

function writs.Owned(row)
    return master.Owned(spec, row.id, row.product)
end

-- A missing stack can prevent the native preview from checking the other
-- slots. Report all three requirements from the inventory scan instead.
local function Shortages(recipe)
    local lines = {}
    for _, rune in ipairs(recipe.materials) do
        if rune.id then
            local shortage = master.Shortage(rune.name, rune.needed, rune.available, rune.protected)
            if shortage then lines[#lines + 1] = shortage end
            if rune.requirement then lines[#lines + 1] = rune.requirement end
        end
    end
    if #lines > 0 then return lines end
end

function writs.Master(inventory)
    local result = master.Scan(spec)
    local rows, stock, journal = result.sealed, result.stock, result.accepted
    master.IncludeJournal(rows, journal)
    for _, row in ipairs(journal) do
        row.name = "Master writ"
        row.icon = "EsoUI/Art/Inventory/inventory_tabIcon_quest_up.dds"
        if row.product then
            row.stock = stock[row.product]
            if not row.ready and (row.stock.owned > 0 or row.stock.uncertain) then
                row.problem = "Check journal"
            end
        end
    end
    local recipes = {}
    local _, runes = catalogue.Runes(inventory)
    for _, row in ipairs(rows) do
        local product = row.product
        if product then
            if not row.ready and not row.problem and writs.channel:Pending(product) then
                row.problem = "Waiting for item"
            end
            row.made = row.stock.owned
            local recipe = recipes[product]
            if not recipe then
                recipe = Recipe(row.id, row.level, row.extra.qualityIndex, inventory, runes)
                if Product(recipe.preview) ~= product or (recipe.link and Product(recipe.link) ~= product) then
                    recipe.problem = "Result mismatch"
                end
                recipes[product] = recipe
            end
            Describe(row, recipe)
            if not row.ready and not row.problem and recipe.problem then
                row.problem = recipe.problem
                row.details = Shortages(recipe)
            end
            row.subtitle = "CP " .. row.cp .. " · " .. GetString("SI_ITEMQUALITY", row.quality)
        end
        if row.questIndex then
            row.preview = row.recipe and row.recipe.preview
            row.subtitle = row.subtitle and ("Active quest · " .. row.subtitle) or "Active quest"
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
                    available = rune.available, protected = rune.protected, needed = 0 }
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
    if mode == "daily" then
        local ready, count = 0, 0
        for _, row in ipairs(rows) do
            ready, count = ready + row.owned, count + row.needed
            if row.count then AddJob(p, row) end
        end
        p.title, p.action = "Writ requirements", LibLFCrafting.UI.DailyText(p.total)
        if rows.delivery then
            p.complete, p.action, p.empty = true, "Writ complete", "All requirements met."
            p.title, p.subtitle = "Ready for delivery", "Take the goods to the Enchanter Delivery Crate."
        elseif #rows == 0 then
            p.title = ""
            p.empty = rows.active and "Check the writ in your journal." or "No active daily enchanting writ."
        else
            p.subtitle = ready .. " / " .. count .. " ready · Normal"
            if ready == count then
                p.complete, p.action, p.hint = true, "Writ complete", "All required items are ready."
            elseif #p.jobs == 0 then
                p.hint = "Check the remaining requirements in your journal."
            elseif #p.jobs > 1 then
                p.problem = "Check this writ in the default UI."
            end
        end
    else
        master.Sort(rows, byName)
        local chosen = master.Selection(rows, selection)
        p.selected, p.available, p.title = chosen.selected, chosen.available, chosen.title
        for _, row in ipairs(rows) do
            if row.marked then AddJob(p, row) end
        end
        p.subtitle = p.total .. " selected · " .. chosen.ready .. " ready · " .. chosen.blocked .. " blocked"
        p.selectable = #rows - chosen.ready - chosen.blocked
        p.action = LibLFCrafting.UI.CraftLabel(false, p.total, "writ", "Craft selected")
    end
    if mode == "master" or LibLFCrafting.NeedsConfirmation(p.total) then
        p.confirm = LibLFCrafting.UI.CraftLabel(true, p.total, mode == "master" and "writ" or "glyph")
    end
    -- Several individually craftable orders can exhaust a shared rune.
    for _, material in ipairs(p.materials) do
        if material.short then
            material.details = { master.Shortage(material.name, material.needed, material.available, material.protected) }
        end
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
