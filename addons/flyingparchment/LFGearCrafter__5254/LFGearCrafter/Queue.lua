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
local pack, step = BAG_BACKPACK, QUEST_MAIN_STEP_INDEX

-- The station has a single asynchronous craft channel. Never resume a
-- request across a scene change, a different station or a second visit.
local function Current(q)
    return q.session.pending == q and G.IsCurrent(q.session)
end

-- Release the queue only if its session still owns it. Report any partial
-- progress alongside the optional reason for stopping.
local function Finish(q, message)
    if q.session.pending ~= q then return end

    local s = q.session

    s.pending, s.review = nil, nil

    if q.panel then
        q.panel:Finish(message or "Completed.")
        LibLFCrafting.Tracker.Refresh(s.skill)

        return
    end

    -- Don't leave dependent copies selected after an interrupted quest
    -- piece. The player may still need to finish it on the Upgrade tab.
    local current = q.page.jobs[q.index]

    if current and current.waitForCredit then
        for _, job in ipairs(q.page.jobs) do
            if job.requiredQuest == current.writ then s.selected[job.writ] = nil end
        end
    end

    if q.page.refineStep then
        -- An interrupted request may already have spent some materials.
        -- Never offer to repeat an unverified quantity.
        if q.packet or not message then s.selected, s.id = {}, nil end

        if q.finished > 0 then
            local count = ZO_CommaDelimitNumber(q.finished) .. (q.finished == 1 and " batch" or " batches")

            message = "Refined " .. count .. "." .. (message and " " .. message or "")
        end
    elseif message and q.finished > 0 then
        message = q.finished .. " completed. " .. message
    end

    if not message and (s.tab == "Research" or s.tab == "Upgrade") then
        s.selected, s.id, s.research = {}, nil, nil
    end

    -- The daily page distinguishes verified output from journal credit.
    s.message = message or (not q.daily and "Completed." or nil)
    G.Refresh(s)
end

local BeginSmithing

-- Arm the completion handler for this step before sending it to ESO. A false
-- return means the queue stopped without submitting the request.
local function WaitForResult(q, mode)
    q.waiting, q.serial = mode, q.serial + 1

    if not q.panel then G.Busy(q.session) end

    if q.daily then
        local requests = G.dailyRequests[q.session.skill]

        if not requests:Begin(q.daily, { key = q.page.jobs[q.index].condition, expire = G.DailyRequestExpired }) then
            Finish(q, "Waiting for journal update.")
            return false
        end

        return
    end

    local job = q.page.jobs[q.index]

    if mode == "upgrade" or (mode == "create" and job.writ) then
        return BeginSmithing(q, job, mode)
    end

    -- A timer from a previous step must never stop the current one.
    local serial = q.serial

    zo_callLater(function()
        if Current(q) and q.serial == serial then Finish(q, "No result received. Check your inventory.") end
    end, 20000)
end

-- The game limits both the number of materials and the total number
-- of iterations per request. Only the reviewed quantities can be queued.
local function Refine(q)
    local size = q.page.refineStep

    if q.finished == q.page.total then return Finish(q) end
    if q.stop then return Finish(q, "Stopped.") end

    if size ~= GetRequiredSmithingRefinementStackSize() then
        return Finish(q, "Batch size changed. Review the selection.")
    end

    local materials = G.RawMaterials(q.session)

    for _, job in ipairs(q.page.jobs) do
        local current = materials[job.id]

        job.row.owned = current and current.owned or 0
    end

    local packet, room = {}, MAX_ITERATIONS_PER_DECONSTRUCTION

    for _, job in ipairs(q.page.jobs) do
        if room == 0 or #packet == MAX_ITEM_SLOTS_PER_DECONSTRUCTION then break end

        if job.remaining > 0 then
            local row = materials[job.id]

            if not row or row.owned < job.remaining * size then
                return Finish(q, "Materials or protection changed. Review the selection.")
            end

            local n = math.min(room, job.remaining)

            packet[#packet + 1] = { bag = row.bag, slot = row.slot, count = n * size,
                job = job, batches = n }

            room = room - n
        end
    end

    q.packet = packet
    WaitForResult(q, "refine")

    if not LibLFCrafting.Crafting.SendDeconstructMessage(packet) then
        q.packet = nil
        Finish(q, "Request rejected. Review the selection.")
    end
end

-- Compare equipment links across improvements. Quality changes at each step,
-- so the caller checks it separately.
function G.SameProduct(expected, actual)
    return actual and actual ~= "" and GetItemLinkItemId(expected) == GetItemLinkItemId(actual)
        and GetItemLinkTraitType(expected) == GetItemLinkTraitType(actual)
        and GetItemLinkItemStyle(expected) == GetItemLinkItemStyle(actual)
        and GetItemLinkRequiredChampionPoints(expected) == GetItemLinkRequiredChampionPoints(actual)
        and GetItemLinkRequiredLevel(expected) == GetItemLinkRequiredLevel(actual)
        and G.SetId(expected) == G.SetId(actual)
end

-- Return matching normal pieces made by this character whose unique IDs were
-- absent from the backpack before the request.
local function NewProducts(q, job)
    local found, seen = {}, {}

    for i = 0, GetBagSize(pack) - 1 do
        local id = G.Identity(pack, i)

        if id and not q.before[id] and not seen[id] then
            local link = GetItemLink(pack, i, LINK_STYLE_DEFAULT)

            if G.SameProduct(job.result, link) and GetItemFunctionalQuality(pack, i) == 1
                and GetItemCreatorName(pack, i) == GetUnitName("player") then
                seen[id] = true
                found[#found + 1] = { bag = pack, slot = i, link = link, id = id, q = 1 }
            end
        end
    end

    return found
end

-- Check that the reviewed writ still refers to the same order. For a daily
-- objective the missing count must also match the requested quantity.
local function WritValid(job)
    if job.journalSkill then
        return LibLFCrafting.MasterWrits.JournalValid(G.masterSpec, job.journalSkill, job.writ)
    elseif job.writ then
        return G.Identity(pack, job.slot) == job.writ and GetItemLink(pack, job.slot, LINK_STYLE_DEFAULT) == job.sealedLink
    elseif job.quest then
        if GetJournalQuestId(job.index) ~= job.quest then return false end

        local _, current, target = GetJournalQuestConditionInfo(job.index, step, job.condition)

        return current and target and target - current == job.copies
            and DoesItemLinkFulfillJournalQuestCondition(job.result, job.index, step, job.condition, true)
    end

    return true
end

-- Submit one guaranteed improvement for the queue's current piece. Recheck
-- its identity and protection before spending any materials.
local function Improve(q, x)
    local skill = q.session.skill
    local b, i = x.bag, x.slot

    if G.Identity(b, i) ~= x.id or GetItemLink(b, i, LINK_STYLE_DEFAULT) ~= x.link
        or GetItemFunctionalQuality(b, i) ~= x.q or not CanItemBeSmithingImproved(b, i, skill)
        or not G.Unprotected(skill, "Improvement", b, i) then
        return Finish(q, "Item or protection changed. Check the remaining upgrades.")
    end

    local amount, stock = G.Improvement(skill, x.q)

    if not amount or amount < 1 or stock < amount or GetSmithingImprovementChance(b, i, amount, skill) < 100 then
        return Finish(q, "Cannot guarantee this upgrade.")
    end

    if WaitForResult(q, "upgrade") == false then return end

    ImproveSmithingItem(b, i, amount)
end

-- Choose the next request from the reviewed plan. Finish improving the
-- current piece before starting another copy or moving to the next job.
local function Continue(q)
    if not Current(q) then return end

    local job = q.page.jobs[q.index]

    if not job then return Finish(q) end

    if q.stop then
        if q.item then
            return Finish(q, "Stopped at " .. G.qualities[q.item.q] .. ". Finish this item on the Upgrade tab.")
        end

        if q.copy > 1 then
            local left = job.copies - q.copy + 1

            return Finish(q, "Stopped with " .. left .. (left == 1 and " copy" or " copies") .. " left for this item.")
        end

        return Finish(q, "Stopped. Check the remaining items.")
    end

    if job.quest and G.dailyRequests[q.session.skill]:Pending(job.condition, job.index) then
        return Finish(q, "Waiting for journal update.")
    end

    if not WritValid(job) then return Finish(q, "Writ changed. Review the remaining items.") end
    if q.item then return Improve(q, q.item) end

    if job.item then
        q.item = job.item
        return Improve(q, q.item)
    end

    -- Confirmation checked the first piece. Finish any upgrades in
    -- progress before checking whether the next piece is still needed.
    if job.sealedLink and q.index > 1 and not G.SealedWritNeeded(q.session.skill, q.page.orders, job) then
        return Finish(q, "Matching gear changed. Review the remaining writs.")
    end

    -- Batch identical normal items. Finish every upgrade on one copy
    -- before making the next so an interruption can't strand a whole batch.
    q.iterations = job.target == ITEM_DISPLAY_QUALITY_NORMAL and job.copies or 1

    if GetNumBagFreeSlots(pack) < q.iterations or not G.Activate(q.session.bench, job.set) then
        return Finish(q, "Check the selected set and backpack space.")
    end

    local check, reason = G.Job(job.pattern, job.material, job.set, job.trait, job.style, job.target)

    if reason or not check or check.result ~= job.result or check.n ~= job.n then
        return Finish(q, reason or "Crafting result changed.")
    end

    if check.maximum < q.iterations then return Finish(q, "Cannot craft that quantity.") end

    for quality = 1, job.target - 1 do
        local amount, stock = G.Improvement(q.session.skill, quality)

        if not amount or amount < 1 or stock < amount then return Finish(q, "Upgrade materials changed.") end
    end

    q.before = {}

    for i = 0, GetBagSize(pack) - 1 do
        local id = G.Identity(pack, i)

        if id then q.before[id] = true end
    end

    if WaitForResult(q, "create") == false then return end

    CraftSmithingItem(job.pattern, job.material, job.n, job.style, job.trait + 1, false, q.iterations)
end

-- Apply a verified creation or improvement to the review. Advance the copy
-- and job counters only at the target quality.
local function RecordItem(q, job, mode)
    G.RecordStep(q, job, mode)

    if q.item.q == job.target then
        q.finished, q.item = q.finished + 1, nil

        if q.copy < (job.copies or 1) then
            q.copy = q.copy + 1
        else
            q.index, q.copy = q.index + 1, 1
        end
    end
end

-- Return the new pieces, false to wait for inventory updates, or false and a
-- reason to stop. Shared writ requests have their own deadline.
local function Created(q, job, checks)
    local products = NewProducts(q, job)

    -- Inventory updates can arrive separately. Verify the entire
    -- request before counting any copies, without resubmitting it.
    if #products ~= q.iterations then
        if #products < q.iterations and (job.writ or checks < 20) then return false end
        if q.iterations > 1 then return false, "Could not verify the batch. Check your backpack." end

        return false, "Could not identify the new item. Check your backpack."
    end

    return products
end

-- Count the verified copies and update the remaining backpack space or daily
-- objective shown in the review.
local function RecordCreated(q, job, products)
    if job.writ then G.UpdateWritSpace(GetNumBagFreeSlots(pack), q.page.total - q.index) end

    for _, product in ipairs(products) do
        q.item = product
        RecordItem(q, job, "create")
    end

    if job.quest then
        local _, current, target = LibLFCrafting.DailyWrits.Condition(job.index, job.condition)

        if current and target then job.row.value = current .. " / " .. target end
    end
end

-- For ordinary and daily crafts, record the batch as soon as every copy is
-- visible. Return the verification status and any error to the caller.
local function VerifyCreated(q, checks)
    local job = q.page.jobs[q.index]
    local products, problem = Created(q, job, checks)

    if not products then return false, problem end

    RecordCreated(q, job, products)

    return true
end

-- An unchanged item can be the pre-upgrade snapshot. A replacement,
-- another product or an unexpected quality must never be improved.
local function VerifyUpgrade(x)
    local link = GetItemLink(x.bag, x.slot, LINK_STYLE_DEFAULT)

    if G.Identity(x.bag, x.slot) == x.id and G.SameProduct(x.link, link) then
        local quality = GetItemFunctionalQuality(x.bag, x.slot)
        local linked = GetItemLinkFunctionalQuality(link)

        if quality == x.q + 1 and linked == quality then return link end

        -- The slot and its link can update separately. Wait under the
        -- request deadline while both still describe this transition.
        if (quality == x.q or quality == x.q + 1) and (linked == x.q or linked == x.q + 1) then
            return false
        end
    end

    return false, "Could not verify the upgraded item."
end

-- Reserve a creation or improvement request. Writs share a channel across
-- visits so a late result can release its reservation after the window
-- closes. Return false if the product is already pending.
BeginSmithing = function(q, job, mode)
    local s = q.session

    -- Verification can outlive the session. Leave changes to the review and
    -- the next submission to Advance.
    local function Verify(checks)
        if mode == "create" then return Created(q, job, checks) end

        local link, problem = VerifyUpgrade(q.item)

        -- Keep the final upgrade on the existing request deadline until
        -- both the exact piece and the reviewed quest have advanced.
        if link and job.waitForCredit and q.item.q + 1 == job.target and Current(q) and not q.request:IsStopped() then
            local credited = G.MasterWritCredited(s.skill, job.writ)

            if credited == nil then return false, "Writ changed. Review the remaining items." end
            if not credited then return false end
        end

        return link, problem
    end

    local function Advance(result, stopped)
        if mode == "create" then
            RecordCreated(q, job, result)
        else
            q.item.q, q.item.link = q.item.q + 1, result
            RecordItem(q, job, mode)
        end

        q.stop, q.request = stopped, nil
        Continue(q)
    end

    local host = {
        key = job.product, delay = 150,
        current = function() return s.pending == q end,
        active = function() return G.IsCurrent(s) end,
        timeout = 20000, timeoutMessage = "No result received. Check your inventory.",
        verify = Verify, advance = Advance, refresh = G.RefreshWritRequests,
        finish = function(message) Finish(q, message) end,
    }

    if job.writ then
        q.request = G.writChannels[s.skill]:Begin(host)
    else
        q.request = LibLFCrafting.Crafting.Begin(host)
    end

    if not q.request then
        Finish(q, "Waiting for the previous item.")
        return false
    end
end

-- Poll after a completion event for steps handled outside the shared request
-- channel. Count animation and inventory retries separately.
local function Result(q, mode, attempts, inventoryChecks)
    if not Current(q) then return end

    if ZO_CraftingUtils_IsPerformingCraftProcess() then
        if attempts >= 120 then return Finish(q, "Crafting is busy. Check your inventory.") end

        return zo_callLater(function() Result(q, mode, attempts + 1, inventoryChecks) end, 100)
    end

    if mode == "single" or mode == "research" then return Finish(q) end

    if mode == "refine" then
        -- Refining can yield another selected material. Count completed
        -- batches from the request since the net change can be smaller.
        for _, item in ipairs(q.packet) do
            local job = item.job

            job.remaining = job.remaining - item.batches
            q.session.selected[job.id] = job.remaining > 0 and job.remaining or nil
            q.finished = q.finished + item.batches
        end

        q.packet = nil

        return Refine(q)
    end

    local verified, message = VerifyCreated(q, inventoryChecks)

    if message then return Finish(q, message) end

    if not verified then
        return zo_callLater(function() Result(q, mode, attempts, inventoryChecks + 1) end, 100)
    end

    Continue(q)
end

-- Route a completion event to the current step. Research also has to match
-- the reviewed line and trait.
function G.Complete(s, skill, line, trait)
    local q = s and s.pending

    if not q or not Current(q) or not q.waiting then return end

    if skill ~= s.skill and not (s.tab == "Furniture" and skill == CRAFTING_TYPE_PROVISIONING) then
        return Finish(q, "Another craft started. Check your inventory.")
    end

    local research = q.page.research

    if research then
        if line ~= research.line or trait ~= research.trait then return end
    elseif line then
        return
    end

    -- Writ completions belong to the channel. An empty result can
    -- precede an interruption and must not advance the queue here.
    if q.daily or (q.request and q.page.jobs[q.index].writ) then return end

    local mode = q.waiting

    q.waiting = nil

    if q.request then return q.request:Complete(150) end

    zo_callLater(function() Result(q, mode, 0, 0) end, 150)
end

function G.Fail(s, reason)
    if not s or not s.pending then return end
    if s.pending.request then return s.pending.request:Fail(reason) end

    Finish(s.pending, reason)
end

-- The shared panel validates and sends the batch. Use the same station
-- channel, timeout and delayed completion as other single requests.
function G.BeginPanelRequest(s, panel)
    local q = { session = s, panel = panel, page = G.NewPage(), serial = 0 }

    s.pending = q
    WaitForResult(q, "single")
end

-- Start the reviewed page for this session. Only an automatic daily run
-- supplies an autoClose callback to the shared sequence.
function G.Start(s, p, autoClose)
    if not G.IsCurrent(s) or s.pending or p.problem or not p.signature or ZO_CraftingUtils_IsPerformingCraftProcess() then
        return
    end

    local q = { session = s, page = p, serial = 0, index = 1, copy = 1, finished = 0 }

    s.pending, s.review, s.message = q, nil, nil

    if p.dailyTotal then
        local first = p.jobs[1]

        q.daily = LibLFCrafting.Crafting.Sequence({
            count = #p.jobs, delay = 150, questIndex = first.index, questId = first.quest,
            current = function() return s.pending == q end,
            active = function() return G.IsCurrent(s) and s.tab == "Daily writs" end,
            autoClose = autoClose,
            timeout = 20000, timeoutMessage = "No result received. Check your inventory.",
            verify = function(checks) return VerifyCreated(q, checks) end,
            advance = function() Continue(q) end,
            finish = function(message) Finish(q, message) end,
        })
    end

    if p.refineStep then return Refine(q) end

    if p.send then
        WaitForResult(q, p.research and "research" or "single")

        if not p.send() then Finish(q, "Request rejected. Review the selection.") end
    else
        Continue(q)
    end
end
