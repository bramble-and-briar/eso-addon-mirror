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

local G = LFGearCrafter

local function SetId(link)
    local has, _, _, _, _, id = GetItemLinkSetInfo(link, false)

    return has and id or 0
end

G.SetId = SetId

-- The smithing API takes a one-based trait index. The plan stores the trait
-- type, including zero for an untraited piece.
local function Preview(pattern, material, amount, style, trait)
    return GetSmithingPatternResultLink(pattern, material, amount, style, trait + 1, LINK_STYLE_DEFAULT)
end

-- Return the cost, skill rank and level of one material tier for a pattern,
-- or nil when the tier has no usable recipe.
function G.Material(pattern, index)
    local _, _, n, _, _, _, _, _, _, rank, level, cp = GetSmithingPatternMaterialItemInfo(pattern, index)

    if not n or n <= 0 then return end

    return { n = n, index = index, rank = rank, level = level, cp = cp,
        name = (cp and "CP " or "Level ") .. level }
end

-- Read a pattern at the given material tier. Use the preview link to identify
-- the actual piece and set at this station.
function G.Pattern(pattern, material)
    local _, _, _, numMaterials, required, known = GetSmithingPatternInfo(pattern)

    if not numMaterials or numMaterials < material then return end

    local m = G.Material(pattern, material)

    if not m then return end

    local style

    if not DoesSmithingTypeIgnoreStyleItems(GetCraftingInteractionType()) then
        style = GetFirstKnownItemStyleId(pattern) or 1
    end

    local link = Preview(pattern, material, m.n, style, ITEM_TRAIT_TYPE_NONE)

    if not link or link == "" then return end

    return { pattern = pattern, name = G.Format(GetItemLinkName(link)), link = link, m = m,
        required = required, known = known, set = SetId(link), equip = GetItemLinkEquipType(link),
        armour = GetItemLinkArmorType(link), weapon = GetItemLinkWeaponType(link) }
end

-- Record the sets available for this craft and the original grandmaster
-- selection so it can be restored on exit.
function G.Bench(skill)
    local bench = { skill = skill, sets = {}, grand = ZO_Smithing_IsConsolidatedStationCraftingMode() }

    if bench.grand then
        bench.original = GetActiveConsolidatedSmithingItemSetId()

        for i = 1, GetNumConsolidatedSmithingSets() do
            if IsConsolidatedSmithingSetIndexUnlocked(i) then
                bench.sets[GetConsolidatedSmithingItemSetIdByIndex(i)] = i
            end
        end
    elseif CanSmithingSetPatternsBeCraftedHere() then
        for i = 1, GetNumSmithingPatterns() do
            if select(5, GetSmithingPatternInfo(i)) > 0 then
                local data = G.Pattern(i, 1)

                if data and data.set > 0 then
                    bench.sets[data.set] = true
                    break
                end
            end
        end
    end

    return bench
end

-- Select the requested set on a grandmaster bench or check it on a fixed
-- bench. Zero selects ordinary gear. Return whether the choice is valid.
function G.Activate(bench, id)
    if id ~= 0 and not bench.sets[id] then return false end

    if bench.grand then
        if id ~= 0 and not IsConsolidatedSmithingItemSetIdUnlocked(id) then return false end

        if (GetActiveConsolidatedSmithingItemSetId() or 0) ~= id then
            SetActiveConsolidatedSmithingSetByIndex(bench.sets[id])
        end

        return (GetActiveConsolidatedSmithingItemSetId() or 0) == id
    end

    return id == 0 or CanSpecificSmithingItemSetPatternBeCraftedHere(id)
end

-- Add a material to the review and return its shared row. Combine costs by
-- item ID so jobs drawing on the same stock cannot each spend it all.
local function Cost(p, link, n, owned)
    if not link or link == "" or not n or n <= 0 then
        p.problem = "Material requirements unavailable."
        p.incompleteCosts = true

        return
    end

    local id = GetItemLinkItemId(link)
    local row = p.costs[id]

    if not row then
        row = G.Item(link)
        row.n, row.owned = 0, owned or G.Owned(link)
        p.costs[id], p.right[#p.right + 1] = row, row
    end

    row.n = row.n + n
    row.value, row.warn = row.n .. " / " .. row.owned, row.n > row.owned

    if row.warn and not p.problem then p.problem = "Not enough " .. row.name .. "." end

    return row
end

-- Return the guaranteed amount, available stock and material link for the
-- step from quality q to the next quality.
function G.Improvement(skill, q)
    local amount = GetSmithingGuaranteedImprovementItemAmount(skill, q)
    local _, _, stack = GetSmithingImprovementItemInfo(skill, q)

    return amount, stack, GetSmithingImprovementItemLink(skill, q, LINK_STYLE_DEFAULT)
end

-- Charge the page for every improvement on all copies. Return the steps
-- indexed by starting quality so the queue can deduct them individually.
local function UpgradeCosts(p, skill, start, target, n)
    local steps = {}

    for q = start, target - 1 do
        local amount, stack, link = G.Improvement(skill, q)

        if not amount or amount < 1 then
            p.problem = "Cannot guarantee improvement."
            p.incompleteCosts = true

            return
        end

        local row = Cost(p, link, n * amount, stack)

        if row then
            row.sub = G.qualities[q] .. " → " .. G.qualities[q + 1]
            steps[q] = { row = row, amount = amount }
        end
    end

    return steps
end

local function UpgradeSubtitle(item, quality)
    return item.location .. " · " .. G.qualities[quality] .. " · " .. item.setName .. " · " .. item.value
end

-- Build the review for one visible item. Bind confirmation to its identity,
-- current link, location and target quality.
function G.pages.Upgrade(s, p)
    p.search, p.title, p.action = "Search items or sets", "Upgrade equipment", "Upgrade"

    local items = G.Gear(s, "Improvement")

    G.GearFilters(p, s, items)
    G.Bank(p, s)

    local chosen

    for _, item in ipairs(items) do
        if G.Matches(s, item.name .. " " .. item.sub) and (not s.quality or s.quality == item.q)
            and (not s.trait or s.trait == item.value) then
            item.mark = item.id == s.id
            item.click = function() s.id, s.target = item.id, item.q + 1 end

            if item.mark then chosen = item end

            p.left[#p.left + 1] = item
        end
    end

    if not chosen then
        s.id = nil
        return
    end

    local x = chosen

    s.target = math.max(x.q + 1, s.target)
    p.title, p.subtitle = x.name, UpgradeSubtitle(x, x.q)

    local options = { unpack(G.qualityLabels, x.q + 1) }

    G.Field(p.options, "Target quality", options, G.qualityLabels[s.target], function(_, i)
        s.target = x.q + i
    end)

    local steps = UpgradeCosts(p, s.skill, x.q, s.target, 1)

    p.hint = "100% success at every step"
    p.action, p.confirm = "Upgrade to " .. G.qualities[s.target], "Confirm upgrade to " .. G.qualities[s.target]
    p.jobs = { { target = s.target, item = x, row = x, upgrades = steps, start = x.q } }
    p.signature = table.concat({ x.id, x.bag, x.slot, x.link, s.target }, ":")
end

-- Keep the style ID paired with the displayed name after sorting. Create
-- retains an unavailable selection when the chosen pieces change.
function G.StyleField(s, fields, list)
    table.sort(list, function(a, b) return a.name < b.name end)

    local names, current = {}

    for i, v in ipairs(list) do
        names[i] = v.name

        if v.id == s.style then current = v.name end
    end

    if not current and s.style then
        current = G.Format(GetItemStyleName(s.style)) .. " (unknown)"
        table.insert(names, 1, current)
        table.insert(list, 1, { id = s.style })
    end

    G.Field(fields, "Style", names, current, function(_, i)
        s.style = list[i].id

        if s.tab == "Daily writs" then s.chosenStyle = s.style end
    end)

    fields[#fields].searchable = #names > 1
end

-- Offer styles known for every selected pattern. Default to the one with the
-- most style stones unless the player has already chosen.
function G.Styles(s, p, patterns)
    if DoesSmithingTypeIgnoreStyleItems(s.skill) then return end

    local function known(id)
        for _, pattern in ipairs(patterns) do
            if not IsSmithingStyleKnown(id, pattern) then return false end
        end

        return true
    end

    local list, best, available = {}, nil, -1

    for i = 1, GetNumValidItemStyles() do
        local id = GetValidItemStyleId(i)

        if id > 0 and id ~= GetUniversalStyleId() and known(id) then
            local num = GetCurrentSmithingStyleItemCount(id)

            if num > available then best, available = id, num end

            list[#list + 1] = { id = id, name = G.Format(GetItemStyleName(id)) .. " (" .. num .. ")" }
        end
    end

    s.style = s.style or best
    G.StyleField(s, p.options, list)
end

-- Resolve the result link, material quantity and style without checking
-- crafting capacity or preparing a request.
local function CreationPreview(pattern, material, set, trait, style)
    local _, _, _, count, required, known = GetSmithingPatternInfo(pattern)

    if not count or material > count then return nil, "Pattern unavailable." end
    if known < required then return nil, required .. " traits required" end

    local m = G.Material(pattern, material)

    if not m then return nil, "Invalid material" end

    if not DoesSmithingTypeIgnoreStyleItems(GetCraftingInteractionType()) then
        if not style or not IsSmithingStyleKnown(style, pattern) then
            return nil, "Style unknown", CRAFTING_RESULT_MUST_LEARN_STYLE
        end

        if not CanSmithingStyleBeUsedOnPattern(style, pattern, material, m.n) then
            return nil, "Style unavailable"
        end
    else
        style = nil
    end

    if trait ~= ITEM_TRAIT_TYPE_NONE and (not IsSmithingTraitItemValidForPattern(pattern, trait + 1)
        or not IsSmithingTraitKnownForPattern(pattern, trait)) then
        return nil, "Trait unknown"
    end

    local result = Preview(pattern, material, m.n, style, trait)

    if not result or result == "" or SetId(result) ~= set or GetItemLinkTraitType(result) ~= trait
        or (style and GetItemLinkItemStyle(result) ~= style) then
        return nil, "Check set, style and trait."
    end

    return { result = result, n = m.n, style = style }
end

-- Resolve a recipe at the active set. Return the job, any blocking message
-- and ESO's failure code. A valid preview can still have zero capacity.
function G.Job(pattern, material, set, trait, style, quality)
    local job, problem, failure = CreationPreview(pattern, material, set, trait, style)

    if not job then return nil, problem, failure end

    local max, reason = GetMaxIterationsPossibleForSmithingItem(pattern, material, job.n, job.style, trait + 1, false)

    -- A grandmaster station can switch to a different set before the
    -- materials for all the sealed writs are totalled.
    job.pattern, job.material, job.set, job.trait = pattern, material, set, trait
    job.materialLink = GetSmithingPatternMaterialItemLink(pattern, material, LINK_STYLE_DEFAULT)
    job.stock = GetCurrentSmithingMaterialItemCount(pattern, material)
    job.target, job.maximum = quality, max or 0

    if not max or max < 1 then
        return job, (reason and GetString("SI_TRADESKILLRESULT", reason)) or "Cannot craft", reason
    end

    return job
end

-- Add the base material and any style stones for these copies. Return both
-- rows so the queue can update the remaining quantities.
local function CreationCosts(p, job, copies, stock)
    local base = Cost(p, job.materialLink, job.n * copies, stock)
    local style

    if job.style then
        style = Cost(p, GetItemStyleMaterialLink(job.style, LINK_STYLE_DEFAULT), copies,
            GetCurrentSmithingStyleItemCount(job.style))
    end

    return base, style
end

-- Append the requested copies to the page, charge all materials and keep the
-- source row for progress updates.
function G.AddJob(p, job, skill, copies, row)
    job.row = row
    job.baseCost, job.styleCost = CreationCosts(p, job, copies, job.stock)

    if job.trait ~= ITEM_TRAIT_TYPE_NONE then
        job.traitCost = Cost(p, GetSmithingTraitItemLink(job.trait + 1, LINK_STYLE_DEFAULT), copies,
            GetCurrentSmithingTraitItemCount(job.trait + 1))
    end

    job.upgrades = UpgradeCosts(p, skill, 1, job.target, copies)

    if copies > job.maximum then p.problem = p.problem or "Cannot craft that quantity." end

    job.copies = copies
    p.jobs[#p.jobs + 1] = job
    p.total = p.total + copies
end

function G.DailyStyleLabel(id, count)
    return G.Format(GetItemStyleName(id)) .. " × " .. count
end

-- Each daily objective is a single request, even for multiple copies.
-- The job index advances only after the whole request has been verified.
-- Inventory events can then update stock without deducting a batch twice.
function G.DailyMaterials(q)
    local p = G.NewPage()
    local style

    for i = q.index, #q.page.jobs do
        local job = q.page.jobs[i]
        local stock = GetCurrentSmithingMaterialItemCount(job.pattern, job.material)
        local _, stone = CreationCosts(p, job, job.copies, stock)

        if stone then style = G.DailyStyleLabel(job.style, stone.owned) end
    end

    return p.right, style
end

-- Check backpack space and build the signature compared on both button
-- presses. The order of jobs matters even when their costs are identical.
function G.FinishPlan(p)
    local keys = {}

    for _, j in ipairs(p.jobs) do
        keys[#keys + 1] = table.concat({ j.result, j.target, j.copies, j.writ or "", j.quest or "", j.condition or "" }, ":")
    end

    p.freeSlots = GetNumBagFreeSlots(BAG_BACKPACK)

    if p.total > p.freeSlots then p.problem = "Not enough backpack space." end
    if p.total > 0 then p.signature = table.concat(keys, ";") end
end

-- The reviewed rows are shared by all jobs using the same material.
-- Subtract one verified step at a time, without changing the craft request.
local function Spent(row, amount)
    if not row then return end

    row.n, row.owned = row.n - amount, G.Owned(row.link)
    row.value, row.warn = row.n .. " / " .. row.owned, row.n > row.owned
end

-- Update the reviewed costs and source row after a verified step. The queue
-- still points at the piece that just changed.
function G.RecordStep(q, job, mode)
    local row, quality = job.row, q.item.q

    if job.quest then
        row.activeStep, row.gold, row.sub = nil, true, "Requirement met"
        return
    elseif mode == "create" then
        Spent(job.baseCost, job.n)
        Spent(job.styleCost, 1)
        Spent(job.traitCost, 1)

        -- Keep the tick on the running job until its last upgrade, but
        -- don't offer to craft the same item again if the queue stops.
        q.session.selected[job.writ or row.key] = nil
    else
        local upgrade = job.upgrades[quality - 1]

        Spent(upgrade.row, upgrade.amount)
    end

    if job.item then row.quality = quality end
    if quality ~= job.target or q.copy < (job.copies or 1) then return end

    row.activeStep, row.mark, row.gold = nil, nil, true
    row.status = (job.copies or 1) > 1 and "Items ready" or "Item ready"
end

-- Mark the current job and update the page totals. Return the progress text
-- for the action area.
function G.SmithingProgress(q)
    local p, job = q.page, q.page.jobs[q.index]

    if q.serial == 1 then
        for _, queued in ipairs(p.jobs) do
            if queued.quest then
                queued.row.sub = "Queued"
            else
                queued.row.status = "Queued"
            end
        end
    end

    local row = job.row

    row.activeStep = true

    if job.quest then
        row.sub = "Crafting…"
    elseif q.item then
        row.status = "Upgrading to " .. G.qualities[q.item.q + 1] .. "…"
    else
        row.status = "Crafting…"
    end

    if job.item then
        p.subtitle = UpgradeSubtitle(row, q.item.q)
        return (q.item.q - job.start) .. " of " .. (job.target - job.start) .. " upgrades completed"
    elseif job.writ then
        p.subtitle = (p.total - q.finished) .. " selected · " .. G.Count(p.ready + q.finished)
            .. " ready · " .. p.blocked .. " blocked"
    elseif job.quest then
        p.subtitle = (p.dailyReady + q.finished) .. " / " .. p.dailyTotal .. " ready · No set · Normal"
    elseif q.iterations > 1 then
        row.sub = q.iterations .. " copies"
    elseif job.copies > 1 then
        row.sub = "Copy " .. q.copy .. " of " .. job.copies
    end

    return q.finished .. " of " .. p.total .. " completed"
end

local bodySlots = { [EQUIP_TYPE_CHEST] = "Chest", [EQUIP_TYPE_HAND] = "Hands", [EQUIP_TYPE_WAIST] = "Waist",
    [EQUIP_TYPE_LEGS] = "Legs", [EQUIP_TYPE_FEET] = "Feet", [EQUIP_TYPE_HEAD] = "Head", [EQUIP_TYPE_SHOULDERS] = "Shoulders" }

-- Populate the Create set menu from the current bench. Only grandmaster
-- benches need a searchable list.
local function SetPicker(s, p)
    local list, names = {}, { "No set" }

    for id in pairs(s.bench.sets) do
        list[#list + 1] = { name = G.Format(GetItemSetName(id)), id = id }
    end

    table.sort(list, function(a, b) return a.name < b.name end)

    local current = names[1]

    for _, x in ipairs(list) do
        names[#names + 1] = x.name

        if x.id == s.set then current = x.name end
    end

    G.Field(p.filters, "Set", names, current, function(_, i)
        s.set = i == 1 and 0 or list[i - 1].id
    end)

    p.filters[1].searchable = s.bench.grand and #list > 0
    p.title = current
end

-- Offer the equipment groups for this craft. Changing group clears the
-- selected patterns.
local function Group(s, p)
    local groups

    if s.skill == CRAFTING_TYPE_CLOTHIER then
        groups = { "Medium", "Light" }
    elseif s.skill == CRAFTING_TYPE_BLACKSMITHING then
        groups = { "Heavy", "Weapons" }
    elseif s.skill == CRAFTING_TYPE_WOODWORKING then
        groups = { "Weapons", "Shields" }
    else
        groups = { "Jewelry" }
    end

    s.group = s.group or groups[1]

    if #groups > 1 then
        G.Field(p.filters, "Type", groups, s.group, function(name)
            s.group, s.selected, s.trait = name, {}, nil
        end)
    end
end

local function FitsGroup(s, data)
    if s.skill == CRAFTING_TYPE_JEWELRYCRAFTING then return true end
    if s.group == "Weapons" then return data.equip ~= EQUIP_TYPE_OFF_HAND and not bodySlots[data.equip] end
    if s.group == "Shields" then return data.equip == EQUIP_TYPE_OFF_HAND end
    if s.group == "Medium" then return data.armour == ARMORTYPE_MEDIUM end
    if s.group == "Light" then return data.armour == ARMORTYPE_LIGHT end

    return data.armour == ARMORTYPE_HEAVY
end

-- Use the first pattern for the level and trait menus. Style choices must
-- cover every selected pattern.
local function Options(s, p, first, selected)
    local levels, values, current = {}, {}
    local rank = GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(s.skill))

    for i = select(4, GetSmithingPatternInfo(first)), 1, -1 do
        local m = G.Material(first, i)

        if m then
            levels[#levels + 1], values[#values + 1] = m.name, i

            if not s.material and (rank >= m.rank or i == 1) then s.material = i end
            if s.material == i then current = m.name end
        end
    end

    s.target = s.target or 1
    G.Field(p.options, "Level", levels, current, function(_, i) s.material = values[i] end)
    G.Field(p.options, "Quality", G.qualityLabels, G.qualityLabels[s.target], function(_, i) s.target = i end)

    local traits, ids = { "No trait" }, { ITEM_TRAIT_TYPE_NONE }

    s.trait = s.trait or ITEM_TRAIT_TYPE_NONE

    local value = traits[1]

    for _, data in ipairs(ZO_CraftingUtils_GetSmithingTraitItemInfo()) do
        if data.type ~= ITEM_TRAIT_TYPE_NONE and IsSmithingTraitItemValidForPattern(first, data.index) then
            local name = GetString("SI_ITEMTRAITTYPE", data.type)

            traits[#traits + 1], ids[#ids + 1] = name, data.type

            if s.trait == data.type then value = name end
        end
    end

    G.Field(p.options, "Trait", traits, value, function(_, i) s.trait = ids[i] end)
    G.Styles(s, p, #selected > 0 and selected or { first })
end

-- A robe and a jerkin share an equip slot. Look up the base icon without
-- the crafted motif, returning nil if we can't identify the item.
function G.IsRobe(link)
    local id = GetItemLinkItemId(link)

    if not id or id == 0 then return end

    local base = string.format("|H1:item:%d:0:50:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:10000:0|h|h", id)
    local icon = GetItemLinkIcon(base)

    if not icon or icon == "" then return end

    return icon == "/esoui/art/icons/gear_breton_light_robe_d.dds"
end

-- Pattern indices and their order can change with the set. Keep the
-- selection on the piece, using the current index only for crafting.
local function PieceKey(data)
    local key = table.concat({ data.equip, data.armour, data.weapon }, ":")

    if data.equip == EQUIP_TYPE_CHEST and data.armour == ARMORTYPE_LIGHT then
        local robe = G.IsRobe(data.link)

        if robe ~= nil then return key .. (robe and ":robe" or ":jerkin") end
    end

    return key
end

-- Divide the plan totals by the current batch count to get the cost
-- of one batch, including repeated pieces such as a pair of rings.
local function BatchLimit(p, selectedCount)
    if selectedCount == 0 or #p.jobs ~= selectedCount or p.incompleteCosts then return 0 end

    local batches = p.amount.n
    local limit = math.floor(p.freeSlots / (p.total / batches))
    local reason = "Limited by backpack space"

    for _, row in ipairs(p.right) do
        local needed = row.n / batches
        local available = math.floor(row.owned / needed)

        if available < limit then
            limit, reason = available, "Limited by " .. row.name
        end
    end

    for _, job in ipairs(p.jobs) do
        local available = math.floor(job.maximum / (job.copies / batches))

        if available < limit then
            limit, reason = available, "ESO batch limit"
        end
    end

    if limit == 0 then return 0 end

    return limit, "Can craft up to " .. G.Batches(limit) .. " · " .. reason
end

local function JewellerySummary(rings, necklaces)
    local parts = {}

    if rings > 0 then parts[#parts + 1] = rings .. (rings == 1 and " ring" or " rings") end

    if necklaces > 0 then
        parts[#parts + 1] = necklaces .. (necklaces == 1 and " necklace" or " necklaces")
    end

    return table.concat(parts, " · ")
end

-- Return the links for a single piece or a set of distinct armour slots.
-- Leave preview unavailable if any selected pattern is unresolved.
local function PreviewLinks(jobs, selectedCount)
    -- Every selected pattern needs a result, regardless of copy count.
    if selectedCount == 0 or #jobs ~= selectedCount then return end
    if selectedCount == 1 then return { jobs[1].result } end

    local links, slots = {}, {}

    for i, job in ipairs(jobs) do
        local slot = GetItemLinkEquipType(job.result)

        if not bodySlots[slot] or slots[slot] then return end

        links[i], slots[slot] = job.result, true
    end

    return links
end

-- Show the patterns already on the bench. Keep the user's Create settings
-- separate so another crafter's set and our preview defaults are temporary.
function G.BusyCreatePage(s)
    local set = s.set or 0

    if s.bench.grand then set = GetActiveConsolidatedSmithingItemSetId() or 0 end
    if s.page and s.page.busySet == set and #s.page.left > 0 then return end

    local preview = { skill = s.skill, bench = s.bench, set = set, group = s.group,
        material = s.material, trait = s.trait, style = s.style, target = s.target,
        quantity = s.quantity, selected = s.set == set and s.selected or {} }
    local p = G.NewPage()

    p.busySet = set
    p.empty = "Crafting in progress…"
    G.pages.Create(preview, p)

    return p
end

-- Build the pattern list and costs for the session's selected pieces. While
-- another craft is running, show previews without changing the active set or
-- creating jobs.
function G.pages.Create(s, p)
    s.set = s.set or 0
    SetPicker(s, p)
    Group(s, p)

    if not p.busySet and not G.Activate(s.bench, s.set) then
        p.problem = "Set unavailable at this station."
        return
    end

    local patterns, counts = {}, {}

    for i = 1, GetNumSmithingPatterns() do
        local _, _, _, num, required = GetSmithingPatternInfo(i)

        if num > 0 and (required > 0) == (s.set > 0) then
            local data = G.Pattern(i, 1)

            if data and data.set == s.set and FitsGroup(s, data) then
                data.key = PieceKey(data)
                counts[data.key] = (counts[data.key] or 0) + 1
                patterns[#patterns + 1] = data
            end
        end
    end

    if #patterns == 0 then
        p.problem = "No patterns available."
        return
    end

    local selected = {}

    for _, base in ipairs(patterns) do
        -- Keep indistinguishable patterns individually selectable within
        -- this set, but never guess which one to carry to a different set.
        if counts[base.key] > 1 then
            base.key = base.key .. ":" .. s.set .. ":" .. base.pattern
        end

        if s.selected[base.key] then selected[#selected + 1] = base.pattern end
    end

    Options(s, p, selected[1] or patterns[1].pattern, selected)

    local jewellery = s.skill == CRAFTING_TYPE_JEWELRYCRAFTING
    local resolve = p.busySet and CreationPreview or G.Job
    local ringKey, necklaceKey
    local rings, necklaces = 0, 0
    local five, used, visible = {}, {}, {}

    for _, base in ipairs(patterns) do
        local i, key = base.pattern, base.key
        local data = G.Pattern(i, s.material)

        if data then
            visible[key] = true

            local slot = bodySlots[data.equip]

            if slot and slot ~= "Head" and slot ~= "Shoulders" and not used[slot] then
                five[#five + 1], used[slot] = key, true
            end

            local item, problem = resolve(i, s.material, s.set, s.trait, s.style, s.target)
            local row = G.Item(item and item.result or data.link)

            row.key, row.mark = key, s.selected[key] ~= nil
            row.sub = (slot and slot .. " · " or "") .. (problem or
                (data.required > 0 and data.known .. " / " .. data.required .. " traits" or data.m.name))
            row.warn = problem ~= nil

            if jewellery then
                if data.equip == EQUIP_TYPE_RING then ringKey = key end
                if data.equip == EQUIP_TYPE_NECK then necklaceKey = key end

                row.quantity = s.selected[key] or 0
                row.max = GetBagSize(BAG_BACKPACK)

                row.adjust = function(delta)
                    local n = math.min(row.quantity + delta, row.max)

                    s.selected[key] = n > 0 and n or nil
                end
            end

            row.click = function()
                if row.mark then
                    s.selected[key] = nil
                else
                    s.selected[key] = jewellery and 1 or true
                end
            end

            p.left[#p.left + 1] = row

            if row.mark then
                local copies = (row.quantity or 1) * s.quantity

                if data.equip == EQUIP_TYPE_RING then rings = rings + copies end
                if data.equip == EQUIP_TYPE_NECK then necklaces = necklaces + copies end
                if problem then p.problem = p.problem or row.name .. " · " .. problem end

                if p.busySet then
                    p.total = p.total + copies
                elseif item then
                    G.AddJob(p, item, s.skill, copies, row)
                end
            end
        end
    end

    local selectedCount = 0

    for key in pairs(s.selected) do
        selectedCount = selectedCount + 1

        if not visible[key] then
            p.problem = "Cannot match a selected item. Clear selection or change set."
        end
    end

    if ringKey and necklaceKey then
        G.Tool(p, "Three pieces", function()
            s.selected = { [ringKey] = 2, [necklaceKey] = 1 }
        end)
    elseif #five == 5 then
        G.Tool(p, "Five pieces", function()
            s.selected = {}

            for _, key in ipairs(five) do s.selected[key] = true end
        end)
    end

    G.Tool(p, "Clear selection", function() s.selected = {} end)

    if not jewellery then p.previewLinks = PreviewLinks(p.jobs, selectedCount) end

    p.amount = { label = "Batches", n = s.quantity, set = function(n) s.quantity = n end }

    local summary = rings + necklaces > 0 and JewellerySummary(rings, necklaces)
        or G.Count(p.total) .. " · " .. s.group

    p.subtitle = summary .. " · " .. G.qualities[s.target]
    p.action = p.total > 0 and "Craft " .. G.Count(p.total) or "Craft"

    if p.busySet then return end
    if LibLFCrafting.NeedsConfirmation(p.total, s.target) then p.confirm = "Confirm " .. G.Count(p.total) end

    G.FinishPlan(p)

    -- Keep manual entry available for checking the cost of a larger batch.
    p.amount.inputMax = math.max(1, p.freeSlots)
    p.amount.max, p.hint = BatchLimit(p, selectedCount)

    if selectedCount == 0 then p.hint = "Select an item to craft." end
end
