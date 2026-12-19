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
local step = QUEST_MAIN_STEP_INDEX

local writs = LibLFCrafting.Writs

G.dailyCrafts = {
    writs.GetCraft(CRAFTING_TYPE_BLACKSMITHING),
    writs.GetCraft(CRAFTING_TYPE_CLOTHIER),
    writs.GetCraft(CRAFTING_TYPE_WOODWORKING),
    writs.GetCraft(CRAFTING_TYPE_JEWELRYCRAFTING),
}

-- Keep one channel per trade across station visits. A late result still
-- belongs to the request that started it.
G.dailyRequests, G.writChannels = {}, {}

for _, craft in ipairs(G.dailyCrafts) do
    local channel = LibLFCrafting.Crafting.Channel(craft.skill)

    G.writChannels[craft.skill] = channel
    G.dailyRequests[craft.skill] = LibLFCrafting.Crafting.Requests(channel)
end

-- Return this trade's daily conditions and quest index. Keep completed
-- objectives so the review can show progress on the whole writ.
local function DailyConditions(skill)
    local daily = LibLFCrafting.DailyWrits
    local index, conditions = daily.Find(skill)

    G.dailyRequests[skill]:Check(index)

    local entries = {}

    for _, c in ipairs(conditions or {}) do
        if c.craftingType == skill and not c.isMasterWrit then
            local text, owned, needed = daily.Condition(index, c.conditionIndex)

            if needed and needed > 0 then
                entries[#entries + 1] = { text = text, owned = owned, needed = needed,
                    itemId = c.itemId, materialItemId = c.materialItemId, index = index, condition = c.conditionIndex }
            end
        end
    end

    return entries, index
end

function G.HasPendingDailyWrit(skill)
    for _, c in ipairs(DailyConditions(skill)) do
        if c.owned < c.needed then return true end
    end

    return false
end

-- At delivery the advisor can drop the writ or keep stale item indices.
-- Check the journal before treating those indices as crafting requirements.
local function DailyProgress(skill)
    local daily, index = DailyConditions(skill)
    local writs = LibLFCrafting.DailyWrits

    index = index or writs.Find(skill, true)

    if not index then return daily end

    local journal = writs.Read(index)

    if journal.crafted and (#daily == 0 or #journal.items == 0) then
        return { delivery = true }
    end

    daily.active = true

    return daily
end

-- Fill the requirements pane and count credited pieces before looking up
-- patterns. A writ awaiting delivery has no further jobs.
local function DailyRequirements(p, daily)
    p.title, p.action = "Writ requirements", "Craft writ"

    if #daily == 0 then
        if daily.delivery then
            p.complete, p.action, p.empty = true, "Writ complete", "All requirements met."
            p.title, p.subtitle = "Ready for delivery", "Take the goods to the delivery crate."
        else
            p.title = ""
            p.empty = daily.active and "Check the writ in your journal." or "No active daily writ for this craft."
        end

        return
    end

    local count, ready = 0, 0

    for i, c in ipairs(daily) do
        local missing = c.needed - c.owned

        p.left[i] = { name = c.text, value = c.owned .. " / " .. c.needed,
            sub = missing > 0 and "Make " .. missing or "Requirement met" }

        count, ready = count + c.needed, ready + c.owned
    end

    p.dailyReady, p.dailyTotal = ready, count
    p.subtitle = ready .. " / " .. count .. " ready · No set · Normal"

    if ready == count then
        p.complete, p.action, p.hint = true, "Writ complete", "All required items are ready."
    end
end

-- Return whether the previous read-only page still describes the same
-- objectives, including their journal positions and counts.
local function SameProgress(previous, daily)
    if not previous or #previous ~= #daily or previous.delivery ~= daily.delivery
        or previous.active ~= daily.active then
        return false
    end

    for i, c in ipairs(daily) do
        local old = previous[i]

        if old.text ~= c.text or old.owned ~= c.owned or old.needed ~= c.needed
            or old.itemId ~= c.itemId or old.materialItemId ~= c.materialItemId
            or old.index ~= c.index or old.condition ~= c.condition then
            return false
        end
    end

    return true
end

-- Read the base pattern without changing the selected set or building a
-- job. Keep the journal text if the station can't preview this requirement.
local function PreviewBusyItem(skill, c, row)
    if not c.itemId or c.itemId <= 0 or not c.materialItemId or c.materialItemId <= 0 then return end

    local pattern, material = GetSmithingPatternInfoForItemId(c.itemId, c.materialItemId, skill)

    if not pattern or pattern < 1 or pattern > GetNumSmithingPatterns() or not material or material < 1 then
        return
    end

    local data = G.Pattern(pattern, material)

    if not data or data.set ~= 0 or data.name == "" or GetItemLinkItemId(data.link) ~= c.itemId then
        return
    end

    -- ESO may stop matching a requirement once it has been credited.
    if c.owned < c.needed and not DoesItemLinkFulfillJournalQuestCondition(
        data.link, c.index, step, c.condition, true) then
        return
    end

    row.name, row.link, row.icon = data.name, data.link, GetItemLinkInfo(data.link)
end

-- Keep polling for late journal credit, but only reuse a page that was
-- drawn without a crafting plan. Preparing one can change the active set.
function G.BusyDailyPage(s)
    local daily = DailyProgress(s.skill)

    if s.page and SameProgress(s.page.busyDaily, daily) then return end

    local p = G.NewPage()

    p.busyDaily = daily
    DailyRequirements(p, daily)

    for i, c in ipairs(daily) do PreviewBusyItem(s.skill, c, p.left[i]) end

    return p
end

local styles, allowed

local function RacialStyle(id)
    return id <= 9 or id == GetImperialStyleId()
end

-- Store item style IDs for this server. Seed only a missing list so players
-- can disable every style by leaving the list empty.
function G.LoadDailyStyles(account)
    styles, allowed = {}, {}

    local saved = account.dailyStyles

    for i = 1, GetNumValidItemStyles() do
        local id = GetValidItemStyleId(i)

        if id > 0 and id ~= GetUniversalStyleId() then
            styles[#styles + 1] = id

            local value = type(saved) == "table" and saved[id]

            if type(saved) ~= "table" or (value ~= nil and type(value) ~= "boolean") then
                value = RacialStyle(id)
            end

            if value then allowed[id] = true end
        end
    end

    account.dailyStyles = allowed
end

-- With no pending items, show knowledge across the current trade. With
-- a writ, only the chapters needed for the remaining pieces matter.
-- Return the reason a style is unavailable and whether it is fully known.
local function StyleStatus(id, pieces)
    local known, usable = 0, true
    local count = #pieces > 0 and #pieces or GetNumSmithingPatterns()

    for i = 1, count do
        local c = pieces[i]

        if IsSmithingStyleKnown(id, c and c.pattern or i) then
            known = known + 1

            if c and not CanSmithingStyleBeUsedOnPattern(id, c.pattern, c.material, c.data.m.n) then
                usable = false
            end
        end
    end

    if known == 0 then return #pieces > 0 and "Unknown for this writ" or "Unknown for this craft" end
    if known < count then return "Missing chapters" end
    if not usable then return "Unavailable for this writ", true end

    return nil, true
end

-- Group unavailable styles last, with allowed styles first in each group.
-- Keep rows in place while ticking several styles until the next open.
function G.DailyStyleChoices(p, list)
    local opening = not list

    if opening then
        list = {}

        for _, id in ipairs(styles) do
            local link = GetItemStyleMaterialLink(id, LINK_STYLE_DEFAULT)
            local name, material = G.Format(GetItemStyleName(id)), G.Format(GetItemLinkName(link))

            list[#list + 1] = { id = id, name = name, material = material, search = name .. " " .. material }
        end
    end

    for _, style in ipairs(list) do
        style.allowed = allowed[style.id]
        style.status = StyleStatus(style.id, p.stylePieces)
        style.stock = GetCurrentSmithingStyleItemCount(style.id)
    end

    if opening then
        table.sort(list, function(a, b)
            if (a.status == nil) ~= (b.status == nil) then return a.status == nil end
            if a.allowed ~= b.allowed then return a.allowed == true end

            return a.name < b.name
        end)
    end

    return list
end

function G.ToggleDailyStyle(id)
    allowed[id] = not allowed[id] or nil
end

function G.ResetDailyStyles()
    for _, id in ipairs(styles) do
        allowed[id] = RacialStyle(id) or nil
    end
end

-- A manual choice lasts for this page. Otherwise use the largest eligible
-- stack, including when an inventory change or a toggle alters the plan.
local function DailyStyles(s, p, pieces, total)
    if DoesSmithingTypeIgnoreStyleItems(s.skill) then return end

    p.stylePieces = pieces

    local count, list, best, stock = 0, {}, nil, -1
    local chosen, known

    for _, id in ipairs(styles) do
        if allowed[id] then
            count = count + 1

            if total > 0 then
                local status, learnt = StyleStatus(id, pieces)

                if not status then
                    local num = GetCurrentSmithingStyleItemCount(id)

                    if num > stock then best, stock = id, num end
                    if id == s.chosenStyle then chosen = id end

                    list[#list + 1] = { id = id, name = G.DailyStyleLabel(id, num) }
                elseif learnt then
                    known = true
                end
            end
        end
    end

    s.chosenStyle, s.style = chosen, chosen or best

    if best then
        G.StyleField(s, p.filters, list)
    else
        G.Field(p.filters, "Style", { total > 0 and "None available" or "No items needed" })
    end

    G.Field(p.filters, "Allowed styles", { count .. " allowed" })
    p.filters[2].searchable, p.filters[2].editor = true, true

    if total == 0 then return end
    if count == 0 then return "No styles allowed for daily writs." end

    if not best then
        if known then return "No allowed style can be used for this writ." end

        return "No allowed style known for all required items."
    end

    if stock < total then return "Not enough style stones for any allowed style." end
end

-- Plan the outstanding copies for this trade. Choose a style for the whole
-- batch before checking each result against its journal condition.
G.pages["Daily writs"] = function(s, p)
    local daily = DailyProgress(s.skill)

    DailyRequirements(p, daily)

    if #daily > 0 then G.Activate(s.bench, 0) end

    local pieces, total = {}, 0

    for _, c in ipairs(daily) do
        c.pattern, c.material = GetSmithingPatternInfoForItemId(c.itemId, c.materialItemId, s.skill)
        c.waiting = G.dailyRequests[s.skill]:Pending(c.condition, c.index)

        if c.pattern and c.material then c.data = G.Pattern(c.pattern, c.material) end

        if c.data and c.needed > c.owned and not c.waiting then
            pieces[#pieces + 1] = c
            total = total + c.needed - c.owned
        end
    end

    local styleProblem = DailyStyles(s, p, pieces, total)

    if #daily == 0 then return end

    for i, c in ipairs(daily) do
        local row, missing = p.left[i], c.needed - c.owned

        if c.data then
            row.name, row.link, row.icon = c.data.name, c.data.link, GetItemLinkInfo(c.data.link)

            if missing > 0 and c.waiting then
                row.sub = "Waiting for journal update."
                p.hint = row.sub
            elseif missing > 0 and styleProblem and not s.style then
                row.warn = true
            elseif missing > 0 then
                local job, problem = G.Job(c.pattern, c.material, 0, ITEM_TRAIT_TYPE_NONE, s.style, 1)

                if job and DoesItemLinkFulfillJournalQuestCondition(job.result, c.index, step, c.condition, true) then
                    job.quest, job.index, job.condition = GetJournalQuestId(c.index), c.index, c.condition
                    row.link = job.result
                    G.AddJob(p, job, s.skill, missing, row)
                else
                    problem = problem or "Check this writ in the default UI."
                end

                if problem then p.problem, row.warn, row.sub = problem, true, problem end
            end
        elseif missing > 0 then
            p.problem = "Could not identify a writ pattern."
        end
    end

    G.FinishPlan(p)

    if styleProblem then p.problem = styleProblem end
    if not p.complete then p.action = LibLFCrafting.UI.DailyText(p.total) end
    if LibLFCrafting.NeedsConfirmation(p.total) then p.confirm = "Confirm " .. G.Count(p.total) end
end

local master = LibLFCrafting.MasterWrits

-- Sealed writs give an item template ID. List these in each trade's
-- non-set pattern order, then index them by ID for backpack scans.
local function Patterns(ids)
    local patterns = {}

    for index, id in ipairs(ids) do patterns[id] = index end

    return patterns
end

local basePatterns = {
    [CRAFTING_TYPE_BLACKSMITHING] = Patterns({
        53, 56, 59, 68, 69, 67, 62, -- axe, mace, sword, greataxe, maul, greatsword, dagger
        46, 50, 52, 44, 49, 47, 48, -- heavy armour
    }),
    [CRAFTING_TYPE_CLOTHIER] = Patterns({
        28, 75, 32, 34, 26, 31, 29, 30, -- light armour, robe then jerkin
        37, 41, 43, 35, 40, 38, 39, -- medium armour
    }),
    [CRAFTING_TYPE_WOODWORKING] = Patterns({ 70, 65, 72, 73, 74, 71 }), -- bow, shield, fire, frost, lightning, healing
    [CRAFTING_TYPE_JEWELRYCRAFTING] = Patterns({ 24, 18 }), -- ring, necklace
}

-- Validate a sealed or accepted order in place. Give matching orders the same
-- product key so the library can reserve backpack gear for the quest.
local function Decode(w)
    w.base = basePatterns[w.skill][w.template]

    if DoesSmithingTypeIgnoreStyleItems(w.skill) then w.style = 0 end

    if (w.link and (not w.base or not w.material or w.material <= 0)) or not w.set or w.set <= 0
        or not w.trait or w.trait <= 0 or w.trait > ITEM_TRAIT_TYPE_ITERATION_END
        or not w.style or (not DoesSmithingTypeIgnoreStyleItems(w.skill) and w.style <= 0)
        or not w.target or w.target < 2 or w.target > 5 then
        w.problem = "Unknown writ"
        return
    end

    -- Match sealed and accepted copies by template. Only the journal
    -- carries a material item ID, and ESO may know new templates first.
    w.product = table.concat({ w.skill, w.template or 0, w.target, w.set, w.trait, w.style }, ":")
end

local function SameShape(base, link)
    return GetItemLinkEquipType(link) == base.equip and GetItemLinkArmorType(link) == base.armour
        and GetItemLinkWeaponType(link) == base.weapon
end

-- Attach the station recipe to the order only if the result matches the
-- resolved level and any item ID supplied by ESO.
local function MakeJob(w, pattern, material)
    local job, problem, reason = G.Job(pattern, material, w.set, w.trait, w.style, w.target)

    if job then
        local id, m = GetItemLinkItemId(job.result), w.data.m
        local level = m.cp and GetItemLinkRequiredChampionPoints(job.result) or GetItemLinkRequiredLevel(job.result)

        if level ~= m.level or (w.extra.expected and w.extra.expected > 0 and id ~= w.extra.expected) then
            w.problem = "Result mismatch"
            return
        end

        w.extra.expected = id
    end

    w.job, w.problem, w.extra.reason = job, problem, reason
end

-- The journal supplies the material item ID used by ESO's crafting advisor.
local function ResolveJournal(s, w)
    if not w.template or w.template <= 0 then
        w.problem = "Unknown pattern"
        return
    end

    if not w.material or w.material <= 0 then
        w.problem = "Unknown material"
        return
    end

    if not G.Activate(s.bench, w.set) then
        w.problem = "Set unavailable"
        return
    end

    local pattern, material, expected = GetSmithingPatternInfoForItemSet(w.template, w.set, w.material, w.trait)

    if pattern and material and pattern <= GetNumSmithingPatterns() then
        w.data = G.Pattern(pattern, material)
    end

    if not w.data then
        w.problem = "Check pattern"
        return
    end

    w.extra.expected = expected
    MakeJob(w, pattern, material)
end

-- Locate the sealed writ's station pattern by result, including jewellery sets
-- whose ring and necklace are in the opposite order to the base patterns.
local function ResolveSealed(s, w)
    if w.problem then return end

    if w.base < 1 or w.base > GetNumSmithingPatterns() then
        w.problem = "Unknown pattern"
        return
    end

    local _, _, _, num, required = GetSmithingPatternInfo(w.base)

    if not num or required ~= 0 then
        w.problem = "Unknown pattern"
        return
    end

    local base

    for i = num, 1, -1 do
        local m = G.Material(w.base, i)

        if m and m.cp and m.level == 150 then
            base = G.Pattern(w.base, i)
            break
        end
    end

    if not base then
        w.problem = "CP 150 unavailable"
        return
    end

    w.data = base

    local materialId = GetItemLinkItemId(GetSmithingPatternMaterialItemLink(w.base, base.m.index, LINK_STYLE_DEFAULT))
    local available = G.Activate(s.bench, w.set)
    local pattern, _, expected = GetSmithingPatternInfoForItemSet(w.template, w.set, materialId, w.trait)

    w.extra.expected = expected

    if not available then
        w.problem = "Set unavailable"
        return
    end

    local candidates = {}

    for i = 1, GetNumSmithingPatterns() do
        if select(5, GetSmithingPatternInfo(i)) > 0 then
            local data = G.Pattern(i, base.m.index)

            if data and data.set == w.set and SameShape(base, data.link) then
                candidates[#candidates + 1] = i
            end
        end
    end

    local match

    for _, i in ipairs(candidates) do
        if i == pattern or #candidates == 1 then
            match = i
            break
        end
    end

    -- Both robe and jerkin occupy the same slot. Only use a confirmed
    -- template match when the slot alone is ambiguous.
    if not match then
        w.problem = "Check pattern"
        return
    end

    MakeJob(w, match, base.m.index)
end

local resultLabels = {
    [CRAFTING_RESULT_NEEDS_SMITHING_MATERIAL] = "Missing materials",
    [CRAFTING_RESULT_NEEDS_STYLE_MATERIAL] = "Missing style stone",
    [CRAFTING_RESULT_NEEDS_TRAIT_MATERIAL] = "Missing trait stone",
    [CRAFTING_RESULT_NEED_COMPONENTS_FOR_CRAFT] = "Missing materials",
    [CRAFTING_RESULT_MUST_LEARN_TRAIT] = "Trait unknown",
    [CRAFTING_RESULT_INVENTORY_FULL] = "Backpack full",
}

-- ESO can report a single generic failure even when several components
-- are missing. Check one writ at a time, including every improvement.
local function CheckSupplies(w)
    local lines, shortage = {}

    local function Missing(label, link, need, have)
        shortage = shortage and shortage ~= label and "Missing materials" or label

        if link and link ~= "" then
            lines[#lines + 1] = master.Shortage(G.Format(GetItemLinkName(link)), need, have)
        end
    end

    local job, m = w.job, w.data.m
    local need = job and job.n or m.n
    local have = job and job.stock or GetCurrentSmithingMaterialItemCount(w.data.pattern, m.index)

    if have < need then
        local link = job and job.materialLink or GetSmithingPatternMaterialItemLink(w.data.pattern, m.index, LINK_STYLE_DEFAULT)

        Missing("Missing materials", link, need, have)
    end

    if w.style > 0 and not DoesSmithingTypeIgnoreStyleItems(w.skill) and GetCurrentSmithingStyleItemCount(w.style) == 0 then
        Missing("Missing style stone", GetItemStyleMaterialLink(w.style, LINK_STYLE_DEFAULT), 1, 0)
    end

    if GetCurrentSmithingTraitItemCount(w.trait + 1) == 0 then
        Missing("Missing trait stone", GetSmithingTraitItemLink(w.trait + 1, LINK_STYLE_DEFAULT), 1, 0)
    end

    for q = 1, w.target - 1 do
        local n, stock, link = G.Improvement(w.skill, q)

        if not n or n < 1 then
            w.problem = w.problem or "Cannot upgrade"
        elseif stock < n then
            Missing("Missing tempers", link, n, stock)
        end
    end

    if w.extra.reason == CRAFTING_RESULT_MUST_LEARN_STYLE then
        w.problem = "Motif unknown"
        table.insert(lines, 1, "Learn the " .. G.Format(GetItemStyleName(w.style)) .. " style for " .. w.data.name .. ".")
    elseif w.extra.reason then
        local label = resultLabels[w.extra.reason]

        if not label or not shortage then table.insert(lines, 1, w.problem) end

        w.problem = shortage or label or "Cannot craft"
    else
        w.problem = w.problem or shortage
    end

    if #lines > 0 then w.row.details = lines end
end

-- Match a backpack link to a resolved pattern. Return "uncertain" when the
-- slot alone cannot distinguish a robe from a jerkin.
local function StationPattern(w, link)
    if not w.data or not SameShape(w.data, link) then return false end

    if w.extra.expected and w.extra.expected > 0 and GetItemLinkItemId(link) ~= w.extra.expected then
        return false
    end

    if (not w.extra.expected or w.extra.expected == 0) and w.data.armour == ARMORTYPE_LIGHT
        and w.data.equip == EQUIP_TYPE_CHEST then
        return "uncertain"
    end

    return true
end

-- Only CP 150 pieces can cover sealed writs, including the copies set
-- aside for an identical active quest before allocating the remainder.
local function SealedMatch(pattern)
    return function(w, link)
        if GetItemLinkRequiredChampionPoints(link) == 150
            and GetItemLinkFunctionalQuality(link) == w.target and GetItemLinkTraitType(link) == w.trait
            and (w.style == 0 or GetItemLinkItemStyle(link) == w.style) then
            return pattern(w, link)
        end
    end
end

G.masterSpec = {
    skills = { CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER,
        CRAFTING_TYPE_WOODWORKING, CRAFTING_TYPE_JEWELRYCRAFTING },
    types = { ITEMTYPE_ARMOR, ITEMTYPE_WEAPON },
    decode = Decode,
    stockKey = function(link)
        local set = G.SetId(link)

        if set > 0 then return set end
    end,
    matches = SealedMatch(function(w, link) return w.base and G.InventoryPattern(w, link) end),
}

-- Fill the writ row from the resolved pattern. Only check supplies for pieces
-- that still need crafting and have no allocation problem.
local function Describe(w)
    if w.data then
        if not w.ready and not w.problemCode then CheckSupplies(w) end

        w.row.name = w.data.name .. " · " .. G.Format(GetItemSetName(w.set))
        w.row.sub = GetString("SI_ITEMTRAITTYPE", w.trait)
            .. (w.style > 0 and " · " .. G.Format(GetItemStyleName(w.style)) or "")
        w.row.quality = w.target
    end

    if not w.ready and not w.job then w.problem = w.problem or "Unavailable" end
end

local stationMatch = SealedMatch(StationPattern)

-- Distinguish delayed credit (false) from a changed or missing order (nil).
-- Reuse the decoded journal when checking the next sealed piece.
function G.MasterWritCredited(skill, key, journal)
    if not journal then
        journal = master.Accepted(skill)

        for _, w in ipairs(journal) do Decode(w) end
    end

    master.IncludeJournal({}, journal)

    for _, w in ipairs(journal) do
        if w.key == key and w.needed == 1 then return w.ready end
    end
end

-- Reallocate backpack gear between pieces, including reservations for
-- accepted and unselected writs. Reuse the confirmed patterns so checking
-- the next writ doesn't switch sets on a grandmaster bench.
function G.SealedWritNeeded(skill, orders, job)
    local patterns = {}

    for _, w in ipairs(orders) do
        if w.link and w.product then patterns[w.product] = w end
    end

    -- Use the reviewed pattern for each matching sealed order and return the
    -- comparison function for the new backpack scan.
    local function Prepare(current)
        for _, w in ipairs(current) do
            local pattern = patterns[w.product]

            if pattern then w.data, w.extra.expected = pattern.data, pattern.extra.expected end
        end

        return stationMatch
    end

    local result = master.Scan(G.masterSpec, { skill = skill, prepare = Prepare })

    if job.requiredQuest and not G.MasterWritCredited(skill, job.requiredQuest, result.accepted) then
        return false
    end

    for _, w in ipairs(result.sealed) do
        if w.key == job.writ then return not w.ready and not w.problem end
    end

    return false
end

-- LibLFCrafting 0.1 and 0.2 reserve missing pieces too. Only the station
-- can offer to fill that reservation in the same queue. The product key
-- omits the material tier, so compare the resolved items as well.
local function PairReservedWrit(w, quest)
    if not quest or quest.ready or quest.problem or not w.key or not w.job or w.job.maximum < 1
        or not G.SameProduct(quest.job.result, w.job.result) then
        w.problem = "Quest first"
        return
    end

    w.problemCode, w.problem = nil, nil
    w.requiresActive = quest
end

-- Return the accepted and sealed orders for this station with their display
-- rows and any available crafting jobs. Restore the original set after
-- resolving each group.
local function Orders(s)
    local function Prepare(rows)
        local previous = s.bench.grand and GetActiveConsolidatedSmithingItemSetId() or 0

        -- Resolve all orders for each set together on a grandmaster bench.
        table.sort(rows, function(a, b) return (a.set or 0) < (b.set or 0) end)

        for _, w in ipairs(rows) do ResolveSealed(s, w) end

        G.Activate(s.bench, previous)

        return stationMatch
    end

    local result = master.Scan(G.masterSpec, { skill = s.skill, prepare = Prepare })
    local orders, stock, journal = result.sealed, result.stock, result.accepted
    local sealed, active = #orders, {}

    master.IncludeJournal(orders, journal)

    if #journal > 0 then
        local previous = s.bench.grand and GetActiveConsolidatedSmithingItemSetId() or 0

        for _, w in ipairs(journal) do
            w.row = { journal = true, name = "Master writ", icon = "EsoUI/Art/Inventory/inventory_tabIcon_quest_up.dds" }

            if w.product and not w.problem then
                ResolveJournal(s, w)

                -- A matching piece can arrive before the journal credits it.
                -- Do not offer another copy during that interval.
                if not w.ready then
                    for _, item in ipairs(stock[w.set] or {}) do
                        if w.job and GetItemLinkFunctionalQuality(item.link) == w.target
                            and G.SameProduct(w.job.result, item.link) then
                            w.problem = "Check journal"
                            break
                        end
                    end
                end
            end

            Describe(w)

            if w.product then
                -- Never guess which of two identical journal conditions to fill.
                if active[w.product] == nil then
                    active[w.product] = w
                else
                    active[w.product] = false
                end
            end

            w.row.sub = w.row.sub and ("Active quest · " .. G.qualities[w.target] .. " · " .. w.row.sub) or "Active quest"
        end

        G.Activate(s.bench, previous)
    end

    for i = 1, sealed do
        local w = orders[i]

        w.row = G.Item(w.link)

        if w.problemCode == "reserved" then PairReservedWrit(w, active[w.product]) end

        Describe(w)
        w.quality, w.sortName = w.target, zo_strlower(w.row.name)
    end

    for _, w in ipairs(orders) do
        if not w.ready and not w.problem and G.writChannels[s.skill]:Pending(w.product) then
            w.problem = "Waiting for item"
        end
    end

    return orders
end

-- Reconcile the selection with the available orders and total the costs.
-- Sorting and selection changes can reuse the previous scan.
G.pages["Master writs"] = function(s, p, previous)
    local orders = previous and previous.orders or Orders(s)

    p.orders, p.sort = orders, s.sort or "Quality"

    if not previous or previous.sort ~= p.sort then
        master.Sort(orders, p.sort == "Name")
    end

    local chosen = master.Selection(orders, s.selected)

    p.title, p.hint = chosen.title, ""

    for _, w in ipairs(orders) do
        local row = w.row

        if w.ready then
            row.value, row.gold = "Item ready", true
        elseif w.problem then
            row.warn, row.value = true, w.problem
        else
            row.value, row.mark = "Can craft", w.marked
            row.click = function() master.Toggle(w, s.selected) end

            if row.mark then
                w.job.writ, w.job.sealedLink, w.job.slot = w.key, w.link, w.slot
                w.job.product = w.product

                if w.questIndex then
                    -- The sort puts quests first. Rebuild the dependency each
                    -- time the player changes the selection.
                    w.job.journalSkill, w.job.waitForCredit = w.skill, false
                elseif w.requiresActive then
                    if not w.requiresActive.marked then
                        p.problem = "Select the active writ too."
                    else
                        w.requiresActive.job.waitForCredit = true
                        w.job.requiredQuest = w.requiresActive.key
                    end
                end

                G.AddJob(p, w.job, s.skill, 1, row)
            end
        end

        p.left[#p.left + 1] = row
    end

    s.selected = chosen.selected

    local selectable = #orders - chosen.ready - chosen.blocked

    G.Tool(p, "Select all (" .. selectable .. ")", function()
        s.selected = chosen.available
    end, false, chosen.count == selectable)

    G.Tool(p, "Clear selection", function() s.selected = {} end, false, p.total == 0)

    p.ready, p.blocked = chosen.ready, chosen.blocked
    p.subtitle = p.total .. " selected · " .. G.Count(p.ready) .. " ready · " .. p.blocked .. " blocked"
    p.action = LibLFCrafting.UI.CraftLabel(false, p.total, "writ", "Craft selected")
    p.confirm = LibLFCrafting.UI.CraftLabel(true, p.total, "writ")

    G.FinishPlan(p)
end
