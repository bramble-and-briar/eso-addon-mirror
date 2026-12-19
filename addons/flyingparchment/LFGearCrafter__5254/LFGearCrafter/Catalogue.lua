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

LFGearCrafter = { pages = {}, qualities = { "Normal", "Fine", "Superior", "Epic", "Legendary" } }

local G = LFGearCrafter

G.qualityLabels = {}

for i, name in ipairs(G.qualities) do
    G.qualityLabels[i] = GetItemQualityColor(i):Colorize(name)
end

-- Each tab fills its own page with rows, controls and jobs. The queue keeps
-- the reviewed page until the last request finishes.
function G.NewPage()
    return { left = {}, right = {}, tools = {}, filters = {}, options = {}, jobs = {}, costs = {}, total = 0 }
end

-- Append a dropdown to a page's filters or options. The change callback
-- receives the selected label and its index.
function G.Field(list, label, options, value, change)
    list[#list + 1] = { label = label, choices = options, value = value, change = change }
end

function G.Tool(p, name, callback, active, disabled)
    p.tools[#p.tools + 1] = { name = name, click = callback, active = active, disabled = disabled }
end

function G.Count(n)
    return n .. (n == 1 and " item" or " items")
end

function G.Batches(n)
    return ZO_CommaDelimitNumber(n) .. (n == 1 and " batch" or " batches")
end

function G.Format(name)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
end

function G.Matches(s, text)
    return zo_strlower(text):find(s.search, 1, true) ~= nil
end

-- Return the unique ID as a string, or nil for an empty or unidentified slot.
-- Bag and slot alone can refer to a different item after a refresh.
function G.Identity(bag, slot)
    local uid = GetItemUniqueId(bag, slot)
    local id = uid and Id64ToString(uid)

    if id and id ~= "0" then return id end
end

function G.Owned(link)
    local pack, bank, craft = GetItemLinkStacks(link)

    return pack + bank + craft
end

function G.Item(link, sub)
    return { name = G.Format(GetItemLinkName(link)), icon = GetItemLinkInfo(link),
        link = link, sub = sub, quality = GetItemLinkDisplayQuality(link) }
end

-- Return slot data for the backpack and, when requested, both banks and the
-- craft bag.
function G.Bags(bank, virtual)
    local bags = { BAG_BACKPACK }

    if bank then bags = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK } end
    if virtual then bags[#bags + 1] = BAG_VIRTUAL end

    return SHARED_INVENTORY:GenerateFullSlotData(nil, unpack(bags))
end

-- Return whether the item can be used for this operation after checking
-- the player lock and the craft's FCOItemSaver rules.
function G.Unprotected(skill, kind, bag, slot)
    if IsItemPlayerLocked(bag, slot) then return false end

    if LibLFCrafting.FCOIS then
        return not LibLFCrafting.FCOIS("LFGearCrafter"):Gear(kind, skill == CRAFTING_TYPE_JEWELRYCRAFTING, bag, slot)
    end

    -- With LibLFCrafting 0.1.0 we have to call FCOItemSaver directly.
    if not FCOIS then return true end

    local key = skill == CRAFTING_TYPE_JEWELRYCRAFTING and "IsJewelry" or "Is"
    local check = FCOIS[key .. kind .. "Locked"] or FCOIS["Is" .. kind .. "Locked"]

    if not check then return false end

    local ok, locked = pcall(check, bag, slot)

    return ok and locked == false
end

local function SortName(a, b)
    if a.name == b.name then return (a.id or "") < (b.id or "") end

    return a.name < b.name
end

-- Return sorted candidates for research or improvement in the session's
-- visible bags. Research still needs a check against the exact line and
-- trait.
function G.Gear(s, kind)
    local items = {}

    for _, data in pairs(G.Bags(s.bank)) do
        local b, i = data.bagId, data.slotIndex
        local traitInfo = GetItemTraitInformation(b, i)
        local eligible

        if kind == "Improvement" then
            eligible = CanItemBeSmithingImproved(b, i, s.skill) and GetItemFunctionalQuality(b, i) < 5
        else
            eligible = GetItemTrait(b, i) ~= ITEM_TRAIT_TYPE_NONE and not IsItemInArmory(b, i)
                and traitInfo ~= ITEM_TRAIT_INFORMATION_RETRAITED and traitInfo ~= ITEM_TRAIT_INFORMATION_RECONSTRUCTED
        end

        if eligible and G.Unprotected(s.skill, kind, b, i) then
            local link, id = GetItemLink(b, i, LINK_STYLE_DEFAULT), G.Identity(b, i)

            if id and link ~= "" then
                local row = G.Item(link)
                local hasSet, name = GetItemLinkSetInfo(link, false)

                row.id, row.bag, row.slot = id, b, i
                row.q, row.trait = GetItemFunctionalQuality(b, i), GetItemTrait(b, i)
                row.value = GetString("SI_ITEMTRAITTYPE", row.trait)

                if kind == "Improvement" then row.traitInfo = traitInfo end

                row.location = b == BAG_BACKPACK and "Backpack" or "Bank"
                row.setName = hasSet and G.Format(name) or "No set"
                row.sub = row.location .. " · " .. row.setName
                items[#items + 1] = row
            end
        end
    end

    table.sort(items, SortName)

    return items
end

function G.Bank(p, s)
    G.Tool(p, "Include bank", function()
        s.bank = not s.bank
        s.settings.bank = s.bank
    end, s.bank)
end

local qualityChoices = { "Any quality", unpack(G.qualityLabels) }

local function QualityFilter(p, s)
    G.Field(p.filters, "Quality", qualityChoices, qualityChoices[(s.quality or 0) + 1], function(_, i)
        s.quality = i > 1 and i - 1 or nil
    end)
end

-- Build the trait and quality menus from the candidate rows. Keep the
-- selected trait visible even when the last matching item disappears.
function G.GearFilters(p, s, items)
    local names, seen = { "Any trait" }, {}

    for _, x in ipairs(items) do
        local name = x.value or x.trait

        if not seen[name] then names[#names + 1], seen[name] = name, true end
    end

    if s.trait and not seen[s.trait] then names[#names + 1] = s.trait end

    G.Field(p.filters, "Trait", names, s.trait or names[1], function(name)
        s.trait = name ~= names[1] and name or nil
    end)

    QualityFilter(p, s)
end

-- A refinement request can consume a stack in one bag and leave the
-- rest in another. Resolve the representative slot again for each request.
function G.RawMaterials(s)
    local map = {}

    for _, d in pairs(G.Bags(true, true)) do
        local b, i = d.bagId, d.slotIndex

        if CanItemBeRefined(b, i, s.skill) and G.Unprotected(s.skill, "Refinement", b, i) then
            local id = GetItemInstanceId(b, i)

            if id and not map[id] then
                local row = G.Item(GetItemLink(b, i, LINK_STYLE_DEFAULT))

                row.id, row.owned, row.bag, row.slot = id, 0, b, i
                map[id] = row
            end

            if id then map[id].owned = map[id].owned + GetSlotStackSize(b, i) end
        end
    end

    return map
end

local function RefineDetail(owned, value)
    return "Use " .. ZO_CommaDelimitNumber(value) .. " · " .. ZO_CommaDelimitNumber(owned - value) .. " left"
end

-- Update both lists from the queue's remaining batches and return the
-- progress text for the footer.
function G.RefineProgress(q)
    local p = q.page

    for _, job in ipairs(p.jobs) do
        local row, detail = job.row, job.detail
        local done = job.remaining == 0

        row.activeStep, row.refinable = nil, false
        row.value = ZO_CommaDelimitNumber(row.owned) .. " owned"
        row.batchText = done and "Refined" or "Queued"
        detail.n, detail.editing = job.remaining, nil

        if done then
            row.mark = nil
        else
            detail.value = G.Batches(job.remaining)
            detail.sub = RefineDetail(row.owned, job.remaining * p.refineStep)
        end
    end

    for _, item in ipairs(q.packet) do
        local job = item.job

        job.row.activeStep, job.row.batchText = true, "Refining…"
        job.detail.editing = true
    end

    local left = p.total - q.finished

    p.subtitle = G.Batches(left) .. " · " .. ZO_CommaDelimitNumber(left * p.refineStep) .. " raw materials remaining"

    return "Refined " .. ZO_CommaDelimitNumber(q.finished) .. " / " .. ZO_CommaDelimitNumber(p.total) .. " batches"
end

-- Build the refinement plan from the current stock. Keep batch counts by
-- material ID and drop selections that no longer make a whole batch.
function G.pages.Refine(s, p)
    local step, chosen, ids = GetRequiredSmithingRefinementStackSize(), {}, {}

    p.title = "Selected for refinement"

    for _, row in pairs(G.RawMaterials(s)) do
        row.max = math.floor(row.owned / step)
        row.refinable = row.max > 0
        p.left[#p.left + 1] = row
    end

    table.sort(p.left, function(a, b)
        if a.refinable ~= b.refinable then return a.refinable end

        return SortName(a, b)
    end)

    local function adjust(row, value)
        s.selected[row.id] = value > 0 and math.min(value, row.max) or nil
        s.id = row.id
    end

    for _, row in ipairs(p.left) do
        local n = math.min(row.max, s.selected[row.id] or 0)

        row.value = ZO_CommaDelimitNumber(row.owned) .. " owned"
        row.batchText = row.refinable and G.Batches(row.max) or "Need " .. (step - row.owned) .. " more"

        if row.refinable then
            row.mark = n > 0
            row.click = function() adjust(row, n > 0 and 0 or row.max) end
        end

        if n > 0 then
            chosen[row.id] = n

            local value = n * step
            local detail = G.Item(row.link, RefineDetail(row.owned, value))

            detail.value, detail.editing = G.Batches(n), s.id == row.id
            detail.click = function() s.id = row.id end
            p.right[#p.right + 1] = detail

            if detail.editing then
                p.amount = { label = "Batches", n = n, max = row.max, set = function(v) adjust(row, v) end }
            end

            ids[#ids + 1] = row.id .. ":" .. n
            p.total = p.total + n
            p.jobs[#p.jobs + 1] = { id = row.id, remaining = n, row = row, detail = detail }
        end
    end

    s.selected = chosen

    G.Tool(p, "Select all", function()
        s.selected, s.id = {}, nil

        for _, row in ipairs(p.left) do
            if row.refinable then adjust(row, row.max) end
        end
    end)

    G.Tool(p, "Clear selection", function() s.selected, s.id = {}, nil end)

    p.subtitle = G.Batches(p.total) .. " · " .. ZO_CommaDelimitNumber(p.total * step) .. " raw materials"

    if #p.right >= 2 then
        p.hint = "Select a material above to adjust its batch count."
    end

    p.action = p.total > 0 and "Refine " .. G.Batches(p.total) or "Refine"

    if LibLFCrafting.NeedsConfirmation(p.total) then p.confirm = "Confirm " .. G.Batches(p.total) end

    p.refineStep = step

    if p.total > 0 then
        p.signature = step .. ":" .. table.concat(ids, ";")
    end
end

local function Duration(seconds)
    local days, hours = math.floor(seconds / 86400), math.floor(seconds / 3600) % 24
    local minutes = math.floor(seconds / 60) % 60
    local parts = {}

    if days > 0 then parts[#parts + 1] = days .. "d" end
    if hours > 0 then parts[#parts + 1] = hours .. "h" end
    if minutes > 0 then parts[#parts + 1] = minutes .. "m" end

    return #parts > 0 and table.concat(parts, " ") or "<1m"
end

-- A trait can occur on several lines. Only the game's check for the
-- specific line and trait tells us which one a piece of gear belongs to.
local function ResearchLines(s)
    local gear, lines = {}, {}

    for _, item in ipairs(G.Gear(s, "Research")) do
        local group = gear[item.trait] or {}

        group[#group + 1] = item
        gear[item.trait] = group
    end

    for i = 1, GetNumSmithingResearchLines(s.skill) do
        local name, icon, num, duration = GetSmithingResearchLineInfo(s.skill, i)
        local line = { name = G.Format(name), icon = icon, duration = duration, traits = {}, known = 0, index = i }

        for j = 1, num do
            local kind, description, known = GetSmithingResearchLineTraitInfo(s.skill, i, j)
            local _, remaining = GetSmithingResearchLineTraitTimes(s.skill, i, j)
            local t = { name = GetString("SI_ITEMTRAITTYPE", kind), index = j, kind = kind,
                description = description, known = known, remaining = remaining, items = {} }

            if known then line.known = line.known + 1 end
            if remaining and remaining > 0 then line.active = t end

            line.traits[j] = t
        end

        if not line.active then
            for _, t in ipairs(line.traits) do
                if not t.known and gear[t.kind] then
                    for _, item in ipairs(gear[t.kind]) do
                        if CanItemBeSmithingTraitResearched(item.bag, item.slot, s.skill, i, t.index) then
                            t.items[#t.items + 1] = item
                        end
                    end
                end
            end
        end

        line.value = line.known .. " / " .. num
        lines[i] = line
    end

    return lines
end

-- Show the eligible donors for one trait. Bind confirmation to the selected
-- item and its current location.
local function ResearchItems(s, p, line, t, items)
    p.traitHeading = t.name .. " · " .. Duration(line.duration)
    p.traitDescription = t.description
    p.right = items
    p.hint = "Choose an item. Research permanently destroys it."

    if s.allTraits then
        p.backToTraits = function() s.research, s.id = nil, nil end
    end

    local selected

    for _, item in ipairs(items) do
        item.editing = s.id == item.id
        item.click = function() s.id = item.id end

        if item.editing then selected = item end
    end

    if not selected then
        s.id = nil
        return
    end

    if p.problem then return end

    p.signature = table.concat({ line.index, t.index, selected.id, selected.bag, selected.slot, selected.link }, ":")
    p.confirm = "Destroy item and research " .. t.name
    p.research = { line = line.index, trait = t.index }

    p.send = function()
        ResearchSmithingTrait(selected.bag, selected.slot)
        return true
    end
end

-- Return a trait row for the selected research line. Only traits with visible
-- donors can open the item list.
local function ResearchTrait(s, line, t, items)
    local row = { name = t.name, sub = t.description, icon = select(3, GetSmithingTraitItemInfo(t.kind + 1)) }

    row.value = t.known and "Known" or (line.active == t and Duration(t.remaining))
        or (line.active and "Line busy") or G.Count(#items)

    if #items > 0 then
        row.gold = true
        row.click = function() s.research, s.id = t.index, nil end
    end

    return row
end

local function ResearchOrder(a, b)
    if a.duration ~= b.duration then return a.duration < b.duration end
    if a.name ~= b.name then return a.name < b.name end

    return a.traitName < b.traitName
end

local function ResearchLineRow(s, line, count)
    local row = { name = line.name, icon = line.icon, value = line.value, editing = s.line == line.index }

    if line.active then
        row.sub = line.active.name .. " · " .. Duration(line.active.remaining)
        row.inProgress = true
    elseif count > 0 then
        row.sub = count .. (count == 1 and " trait available" or " traits available")
        row.available = true
    else
        row.sub = line.known == #line.traits and "All traits known" or "No research items"
    end

    row.click = function() s.line, s.research, s.id = line.index, nil, nil end

    return row
end

-- Build either a list of available traits or a list of all research lines.
-- Keep a donor selected only while it passes the current filters.
function G.pages.Research(s, p, previous)
    -- Reuse the scan while browsing. Inventory events and both presses
    -- of the research button always rebuild it from the current bags.
    p.bank = s.bank
    p.lines = previous and previous.bank == s.bank and previous.lines or ResearchLines(s)
    p.timers = {}

    local available, complete = {}, 0
    local selected, trait, candidates, canChoose

    for i, line in ipairs(p.lines) do
        local busy = line.active

        if busy then
            p.timers[#p.timers + 1] = line.name .. " · " .. busy.name .. " · " .. Duration(busy.remaining)
        end

        local done = line.known == #line.traits

        if done then complete = complete + 1 end

        local matches = G.Matches(s, line.name)
        local count, visible = 0, false
        local ready, other = {}, {}

        for _, t in ipairs(line.traits) do
            local match = matches or G.Matches(s, t.name)
            local items = t.items

            if not match then
                items = {}

                for _, item in ipairs(t.items) do
                    if G.Matches(s, item.name) then items[#items + 1] = item end
                end
            end

            if #items > 0 then
                count = count + 1

                local row = { name = line.name, icon = line.icon, value = line.value, duration = line.duration,
                    traitName = t.name, sub = t.name .. " · " .. G.Count(#items) .. " · " .. Duration(line.duration),
                    editing = s.line == i and s.research == t.index }

                row.click = function() s.line, s.research, s.id = i, t.index, nil end
                available[#available + 1] = row

                if row.editing then selected, trait, candidates = line, t, items end
            end

            if match or #items > 0 then
                visible = true

                if s.allTraits and s.line == i then
                    local group = #items > 0 and ready or other

                    group[#group + 1] = ResearchTrait(s, line, t, items)
                end
            end
        end

        if s.allTraits and visible then
            local row = ResearchLineRow(s, line, count)

            p.left[#p.left + 1] = row

            if row.editing then
                selected, canChoose = line, count > 0
                p.right = ready

                for _, entry in ipairs(other) do p.right[#p.right + 1] = entry end
            end
        end
    end

    if not s.allTraits then
        table.sort(available, ResearchOrder)
        p.left = available
    end

    local function mode(all)
        s.allTraits, s.line, s.research, s.id = all, nil, nil, nil
    end

    G.Tool(p, "Available (" .. #available .. ")", function() mode(false) end, not s.allTraits)
    G.Tool(p, "All traits", function() mode(true) end, s.allTraits)
    G.Bank(p, s)

    p.search = "Search equipment, traits or items"
    p.title = selected and selected.name or "Trait research"
    p.action = "Start research"

    local max = GetMaxSimultaneousSmithingResearch(s.skill)

    p.subtitle = #p.timers .. " / " .. max .. " research slots in use"

    if #p.timers >= max then p.problem = "All research slots are in use." end
    if not selected then s.line = nil end
    if not trait then s.research, s.id = nil, nil end

    if #p.lines > 0 and complete == #p.lines then
        p.empty, p.hideAction = "You know all traits for this craft.", true
    elseif #p.left == 0 and s.search == "" then
        p.empty = s.bank and "No eligible items in your backpack or bank."
            or "No eligible items in your backpack. Try Include bank."
        p.hint = "Choose All traits to see what you still need."
    elseif selected and not canChoose and s.allTraits then
        if selected.active then
            p.hint = "Research is already in progress on this line."
        elseif selected.known == #selected.traits then
            p.hint = "You know all traits for this line."
        else
            p.hint = "No eligible items for the traits shown."
        end
    elseif #p.left > 0 then
        p.hint = s.allTraits and "Select a line, then a trait with an eligible item." or "Select a trait to see eligible items."
    end

    if trait then ResearchItems(s, p, selected, trait, candidates) end

    p.line, p.trait, p.allTraits = s.line, s.research, s.allTraits
end
