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

local catalogue, pack = LFProvisioner, BAG_BACKPACK
local writs = {}
catalogue.master = writs
-- Standard sealed provisioning writs request eight portions. Chef and
-- Brewer change the yield per iteration, not the number to turn in.
local PORTIONS = 8
local ACTIVE_QUEST = LibLFCrafting.UI.gold:Colorize("Active quest")

local master = LibLFCrafting.MasterWrits
writs.channel = LibLFCrafting.Crafting.Channel(CRAFTING_TYPE_PROVISIONING)
writs.requests = LibLFCrafting.Crafting.Requests(writs.channel)

local function Consumable(kind)
    return kind == ITEMTYPE_FOOD or kind == ITEMTYPE_DRINK
end

local function Decode(row)
    local id = row.item
    if row.questIndex then
        if id and id > 0 then row.product = id end
        row.name = "Provisioning writ"
    else
        row.name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(row.link))
    end
    row.problem = "Unknown recipe"
    if not id or id <= 0 then return end
    row.extra.requestedId = id
    local skill, list, index = GetRecipeInfoFromItemId(id)
    if skill ~= CRAFTING_TYPE_PROVISIONING or not list or not index then return end
    local result = GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT)
    if not result or result == "" or GetItemLinkItemId(result) ~= id then return end
    if not Consumable(GetItemLinkItemType(result)) then return end
    if row.questIndex then row.link = result end
    row.id, row.list, row.index, row.problem = id, list, index, nil
    row.name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(result))
    row.icon, row.quality = GetItemLinkInfo(result), GetItemLinkFunctionalQuality(result)
    row.product, row.group = id, id
end

local spec = {
    skills = { CRAFTING_TYPE_PROVISIONING }, types = { ITEMTYPE_FOOD, ITEMTYPE_DRINK },
    decode = Decode, quantity = PORTIONS, stockKey = GetItemLinkItemId,
}

function writs.Owned(id)
    return master.Owned(spec, id)
end

local function CheckRecipe(row, entry)
    if not entry then return "Unknown recipe" end
    local known, _, _, _, _, _, station, id = GetRecipeInfo(entry.list, entry.index)
    if not known then return "Unknown recipe" end
    if station ~= CRAFTING_TYPE_PROVISIONING or id ~= row.id or entry.list ~= row.list
        or entry.index ~= row.index or GetItemLinkItemId(entry.link) ~= id then return "Result mismatch" end
    catalogue.Refresh(entry)
    local yield = GetRecipeResultQuantity(entry.list, entry.index, 1)
    if not yield or yield <= 0 then return "No yield" end
    row.entry, row.yield = entry, yield
    local count = math.ceil(row.missing / yield)
    local lines = {}
    for i, ingredient in ipairs(entry.ingredients) do
        local have = GetCurrentRecipeIngredientCount(entry.list, entry.index, i)
        local need = ingredient.needed * count
        local shortage = master.Shortage(ingredient.name, need, have)
        if shortage then lines[#lines + 1] = shortage end
    end
    if #lines > 0 then
        row.details = lines
        return "Missing ingredients"
    elseif count > entry.maximum then
        row.details = { entry.problem ~= "" and entry.problem or "Cannot make enough " .. entry.name .. "." }
        return "Cannot craft"
    end
end

local function AddProduct(p, group, materials)
    local first = group[1]
    local entry, stock, yield = first.entry, first.stock, first.yield

    -- The active order already accounts for its share of the stack.
    -- Only the remainder after all ready orders is spare for sealed writs.
    if first.requiresActive then
        p.problem = "Select the active writ for " .. entry.name .. " too."
        return
    end

    -- Round once per product. When ESO limits a request, split at an
    -- order boundary and carry the extra portions into the next request.
    local count, needed, job = 0, -(stock.left or 0), nil
    for _, row in ipairs(group) do
        needed = needed + (row.questIndex and row.missing or PORTIONS)
        if not job or needed > entry.maximum * yield then
            if job then
                count = count + job.count
                needed = needed - job.items
            end
            if needed > entry.maximum * yield then
                p.problem = "Cannot make enough " .. entry.name .. "."
                return
            end
            job = { entry = entry, before = stock.owned + count * yield, orders = {} }
            if row.questIndex then
                job.questIndex, job.questId = row.questIndex, row.questId
                job.remaining, job.backpack = row.needed - row.current, GetItemLinkStacks(entry.link)
                job.mixed = #group > 1
            end
            p.jobs[#p.jobs + 1] = job
        end
        job.orders[#job.orders + 1] = row
        job.count = math.ceil(needed / yield)
        job.items = job.count * yield
    end

    count = count + job.count
    local items = count * yield
    p.crafts, p.total = p.crafts + count, p.total + items
    p.slots = p.slots + math.ceil(math.max(0, items - stock.room) / (stock.capacity or catalogue.defaultStackSize))
    p.results[#p.results + 1] = { name = entry.name, icon = entry.icon, quality = entry.quality,
        link = entry.link, owned = stock.owned, after = stock.owned + items }
    catalogue.AddIngredients(p, materials, entry, count)
end

-- Like WritWorthy, look up the food or drink directly when ESO can't
-- resolve the recipe. Only a verified recipe may set row.id for crafting.
local resultLinkFormat = "|H0:item:%d:1:36" .. string.rep(":0", 18) .. "|h|h"
local function RequestedName(id)
    local link = string.format(resultLinkFormat, id)
    if GetItemLinkItemId(link) ~= id or not Consumable(GetItemLinkItemType(link)) then return end
    local name = GetItemLinkName(link)
    if name and name ~= "" then return zo_strformat(SI_TOOLTIP_ITEM_NAME, name) end
end

local function StationRows(entries)
    local result = master.Scan(spec)
    local rows, stock, journal = result.sealed, result.stock, result.accepted
    master.IncludeJournal(rows, journal, true)
    local recipes = {}
    for _, entry in ipairs(entries) do
        if entry.kind then recipes[entry.id] = entry end
    end

    -- A journal counter and the corresponding backpack items describe
    -- the same portions. Either can arrive first. The library has already
    -- reserved the full quest target before assigning any sealed orders.
    local active = {}
    for _, row in ipairs(journal) do
        if row.id then
            active[row.id] = row
            row.stock = stock[row.id]
            row.missing = math.max(0, row.needed - math.max(row.current, row.stock.owned))
            row.ready = row.missing == 0
        end
    end

    for _, row in ipairs(rows) do
        local quest = active[row.id]
        if not row.questIndex and row.stock then
            row.missing = PORTIONS - row.stock.left

            -- The library blocks a sealed order until the reservation
            -- is filled. At the station we can fill it in the same batch.
            if row.problemCode == "reserved" and quest and row.key then
                if quest.current > row.stock.owned then
                    row.problem = "Check backpack"
                else
                    row.problemCode, row.problem = nil, nil
                    row.requiresActive = true
                end
            end
        end
        if not row.ready and not row.problem then
            if quest and writs.requests:Pending(row.id, quest.questIndex) then
                row.problem = "Waiting for credit"
            elseif writs.channel:Pending(row.id) then
                row.problem = "Waiting for items"
            else
                row.problem = CheckRecipe(row, recipes[row.id])
            end
        end
        if row.id then
            local quality = GetString("SI_ITEMQUALITY", row.quality)
            if row.questIndex then
                row.subtitle = string.format("%s · %d / %d portions", ACTIVE_QUEST, row.needed - row.missing, row.needed)
            elseif row.ready then
                row.subtitle = quality .. " · " .. PORTIONS .. " in backpack"
            elseif row.entry then
                row.subtitle = string.format("%s · %d per writ · %d per craft", quality, PORTIONS, row.yield)
                if row.stock.left > 0 then
                    row.subtitle = row.subtitle .. " · " .. row.stock.left .. " spare"
                end
            else
                row.subtitle = quality .. " · " .. PORTIONS .. " per writ"
            end
        elseif row.extra.requestedId then
            row.name = RequestedName(row.extra.requestedId) or row.name
        end
        row.sortName = zo_strlower(row.name)
    end
    return rows
end

-- Sorting and changing checkboxes reuse the visible orders. Inventory
-- events and both presses of the craft button always resolve them anew.
function writs.Plan(entries, selection, byName, cached)
    local rows = cached or StationRows(entries)
    local materials = {}
    local p = master.Selection(rows, selection)
    p.rows, p.jobs, p.ingredients, p.results = rows, {}, {}, {}
    p.total, p.crafts, p.slots, p.free = 0, 0, 0, GetNumBagFreeSlots(pack)
    master.Sort(rows, byName)

    -- Keep the active recipe first even after the first request of a
    -- split batch satisfies the quest and only its sealed copies remain.
    local groups, byId = {}, {}
    for _, row in ipairs(rows) do
        if row.marked or (row.questIndex and row.id) then
            local group = byId[row.id]
            if not group then
                group = {}
                byId[row.id] = group
                groups[#groups + 1] = group
            end
            if row.marked then group[#group + 1] = row end
        end
    end
    for _, group in ipairs(groups) do
        if #group > 0 then AddProduct(p, group, materials) end
    end
    if p.slots > p.free then p.problem = "Not enough free backpack slots." end
    return p
end

-- Never transfer a confirmation to a smaller selection or a replacement
-- writ, even if it asks for exactly the same recipe.
function writs.SameJobs(before, after, offset)
    offset = offset or 0
    if #before ~= #after + offset then return false end
    for i, job in ipairs(after) do
        local old = before[i + offset]
        if old.entry.id ~= job.entry.id or old.count ~= job.count or old.items ~= job.items
            or old.remaining ~= job.remaining or old.before ~= job.before or old.backpack ~= job.backpack
            or old.mixed ~= job.mixed or #old.orders ~= #job.orders then return false end
        for j, row in ipairs(job.orders) do
            local previous = old.orders[j]
            if row.key ~= previous.key or row.link ~= previous.link then return false end
        end
    end
    return true
end

function writs.InitializeInventoryMarkers(settings)
    return master.Register(spec, function() return settings.markCompleted end)
end
