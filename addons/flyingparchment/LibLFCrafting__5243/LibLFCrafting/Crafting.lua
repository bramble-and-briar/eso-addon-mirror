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

local crafting = LibLFCrafting.Crafting

local Channel = {}
Channel.__index = Channel

-- Keep one channel per trade across station visits. Use it for both
-- journal and product requests so only one submission at a time
-- can own the next ESO result for this crafting type.
function crafting.Channel(skill)
    return setmetatable({ skill = skill, submitted = {} }, Channel)
end

-- Has ESO still to answer a product request? Used by the event probe.
function Channel:AwaitingProduct()
    return self.inFlight ~= nil
end

-- Test before planning another order. An unanswered request blocks the
-- whole trade. During inventory verification only its product is reserved,
-- so identical products must share a key, even across different writs.
function Channel:Pending(key)
    return self.inFlight ~= nil or self.submitted[key] ~= nil or self.journal ~= nil
end

-- Forward EVENT_CRAFT_FAILED with a display message. ESO gives no request
-- ID. Ignore a failure at another trade, but allow an interruption on exit.
function Channel:Fail(message)
    local journal = self.journal
    if not self.inFlight and not journal then return false end

    local skill = GetCraftingInteractionType()
    if self.skill and skill and skill ~= 0 and skill ~= CRAFTING_TYPE_INVALID and skill ~= self.skill then return end

    if journal then
        journal:Resolve(false, message)
    else
        self.inFlight:Fail(message)
    end

    return true
end

local Request = {}
Request.__index = Request

-- Release before calling the host. It may synchronously submit the
-- next step, even another batch of the same product.
local function Resolve(request, problem, result)
    if request.done then return end

    request.done = true
    local host = request.host
    request.host = nil
    local channel = request.channel

    if channel then
        if channel.inFlight == request then channel.inFlight = nil end

        channel.submitted[request.key] = nil
    end

    if not host.current() then
        if host.refresh then host.refresh() end
    elseif problem then
        host.finish(problem)
    elseif not host.active() then
        host.finish("Writ crafting stopped.")
    else
        host.advance(result, request.stopped)
    end
end

local function Begin(host, channel)
    local request = setmetatable({ host = host, key = host.key, channel = channel }, Request)

    if channel then
        assert(host.key, "Missing product key")
        if channel:Pending(host.key) then return nil end

        channel.submitted[host.key], channel.inFlight = request, request
    end

    zo_callLater(function()
        if request.done then return end

        local host = request.host
        if host.expire then host.expire() end

        Resolve(request, host.timeoutMessage or "Check your inventory for the result.")
    end, host.timeout or 15000)

    return request
end

-- Call before submitting to ESO. Pass a stable host.key
-- for the product. Begin returns a request or nil if the key is blocked.
-- Skip submission on nil. Route both success and failure to the channel.
--
-- Supply current() to identify the original queue and active() to check
-- that the station is still open. Both must return true to advance.
-- verify(checks) returns a result, false to retry, or false and an error.
-- It may run after exit on a shared channel, so keep it read-only.
-- advance(result, stopped) or finish(message) runs only for the original
-- queue. An optional refresh() can update a later visit instead.
--
-- timeout is in ms from Begin (default 15000). On timeout, expire() runs
-- if supplied, then the request fails with timeoutMessage or a default.
function Channel:Begin(host)
    return Begin(host, self)
end

-- Standalone steps use the same timer and verification without reserving a product.
function crafting.Begin(host)
    return Begin(host)
end

-- Let verification finish. Check the stopped flag in host.advance()
-- before submitting another step.
function Request:Stop()
    self.stopped = true
end

-- Reject an unanswered submission, optionally supplying a display message.
function Request:Fail(message)
    if not self.completed then Resolve(self, message or "Crafting failed.") end
end

-- On matching success call channel:Complete(), even after
-- exit. Wait delay ms (default 100), then poll after the craft animation.
-- The first verification sees checks == 0.
function Request:Complete(delay)
    if self.completed or self.done then return end

    self.completed = true
    local host, checks = self.host, 0

    if self.channel then self.channel.inFlight = nil end

    local function Poll()
        if self.done then return end

        -- Channel verifiers are read-only, so a detached request can still
        -- release its product. Daily journal trackers reconcile independently
        -- and must not touch a detached page.
        if not self.channel then
            if not host.current() then return end
            if not host.active() then return Resolve(self, "Writ crafting stopped.") end
        end

        if not ZO_CraftingUtils_IsPerformingCraftProcess() then
            local result, problem = host.verify(checks)

            if problem or result then return Resolve(self, problem, result) end

            checks = checks + 1
        end

        zo_callLater(Poll, 100)
    end

    zo_callLater(Poll, delay or 100)
end

local Requests = {}
Requests.__index = Requests

-- Keep the returned tracker across visits. Share the trade's Crafting.Channel
-- with other trackers and product requests. Journal credit can arrive
-- long after the request succeeds.
function crafting.Requests(channel)
    assert(channel, "Missing crafting channel")
    return setmetatable({ quests = {}, channel = channel }, Requests)
end

-- Forget the journal slot and any outstanding request when the quest leaves.
function Requests:Remove(index)
    if not index then return end

    self.quests[index] = nil

    if self.inFlight and self.inFlight.questIndex == index then
        self.channel.journal, self.inFlight = nil, nil
    end
end

-- A delivery step can replace the item condition before its counter updates.
local function Credited(index, condition)
    if LibLFCrafting.DailyWrits.Ending(index) then return true end

    local _, current, required = LibLFCrafting.DailyWrits.Condition(index, condition)

    return required and required > 0 and current == required
end

-- Drop credited jobs from one quest, keeping any unanswered submission.
local function Reconcile(self, index, quest, credited)
    for key, request in pairs(quest.submitted) do
        if credited(index, key, request.data) then
            -- Credit can precede EVENT_CRAFT_COMPLETED. Keep ownership
            -- of that event until it arrives or the request expires.
            if self.inFlight == request then
                request.credited = true
            else
                quest.submitted[key] = nil
            end
        end
    end

    if not next(quest.submitted) then self:Remove(index) end
end

-- Reconcile jobs without changing the identity of any other quest.
-- Omit index to check all tracked quests. The default keys are condition
-- indices. For other keys supply credited(index, key, data), returning
-- true once the journal and any expected stock have caught up.
function Requests:Check(index, credited)
    for slot, quest in pairs(self.quests) do
        if GetJournalQuestId(slot) ~= quest.id then
            self:Remove(slot)
        elseif not index or slot == index then
            Reconcile(self, slot, quest, credited or Credited)
        end
    end
end

-- On journal events reconcile index (or all quests if omitted) using the
-- same credited callback as Check, leaving all other slots untouched.
function Requests:QuestChanged(index, credited)
    if not index then return self:Check(nil, credited) end

    local quest = self.quests[index]

    if not quest then return end
    if GetJournalQuestId(index) ~= quest.id then return self:Remove(index) end

    Reconcile(self, index, quest, credited or Credited)
end

-- Return whether to skip key for index, which must be explicit.
function Requests:Pending(key, index)
    -- Wait for a result before starting another objective. Once ESO
    -- reports success only that objective is blocked by journal lag.
    assert(index, "Missing quest index")
    local quest = self.quests[index]
    return self.channel:Pending(key) or (quest ~= nil and quest.submitted[key] ~= nil)
end

-- Keep a successful job reserved until journal credit. Resolve only the
-- sequence that actually submitted it, even after another visit.
function Requests:Resolve(success, message)
    local request = self.inFlight
    if not request then return end

    if success and not request.credited then
        self.channel.journal, self.inFlight = nil, nil
    else
        self:RemoveJob(request)
    end

    local sequence = request.sequence
    request.sequence = nil

    if success then
        sequence:Complete(sequence.host.delay)
    else
        sequence.request:Fail(message)
    end
end

function Requests:RemoveJob(request)
    self.channel.journal, self.inFlight = nil, nil

    local quest = self.quests[request.questIndex]
    quest.submitted[request.key] = nil

    if not next(quest.submitted) then self:Remove(request.questIndex) end
end

-- Start one step. Keep addon data separate from private credit flags.
-- expire(unanswered) reports whether the deadline freed the trade.
function Requests:Begin(sequence, options)
    local key = assert(options.key, "Missing objective key")
    if self.channel:Pending(key) then return false end

    -- A queued step belongs to its original quest, even if the advisor
    -- has since selected a different one.
    local host = sequence.host
    local index = host.questIndex
    if GetJournalQuestId(index) ~= host.questId then return false end

    local quest = self.quests[index]

    if quest then
        if quest.id ~= host.questId or quest.submitted[key] then return false end
    else
        quest = { id = host.questId, submitted = {} }
        self.quests[index] = quest
    end

    local request = {
        sequence = sequence, key = key, questIndex = index, data = options.data,
    }
    self.channel.journal = self
    quest.submitted[key], self.inFlight = request, request

    sequence:Begin(function()
        -- Only unanswered requests expire. An old timer must never
        -- release a successful batch or a later attempt at the same job.
        local unanswered = self.inFlight == request

        if unanswered then self:RemoveJob(request) end
        if options.expire then options.expire(unanswered) end
    end)
    return true
end

local Sequence = {}
Sequence.__index = Sequence

-- Return a sequence for one reviewed plan. Set host.questIndex, questId
-- and count (ESO requests, including all copies in each request).
-- Supply current() and active() as for Crafting.Begin, advance(nextStep)
-- to recheck and submit the next job, and finish(message) to end the run.
--
-- Optional verify(checks) follows Crafting.Begin. For automatic closing,
-- pass autoClose from Options:AutoClose and optionally ready() returning
-- whether to close and whether to keep waiting for journal credit.
function crafting.Sequence(host)
    return setmetatable({ host = host, step = 0 }, Sequence)
end

-- Update the stop button and message label. Pass custom progress text as
-- the third argument.
function Sequence:Draw(button, message, progress)
    LibLFCrafting.UI.StopButton(button, self.stopped)
    message:SetText(self.stopped and "Stopping after this step…" or progress
        or string.format("Crafting %d of %d…", self.step, self.host.count))
end

-- Finish the current request without advancing or closing the station.
function Sequence:Stop()
    self.stopped = true
end

local function CanClose(host)
    return host.autoClose and host.autoClose() and GetJournalQuestId(host.questIndex) == host.questId
end

-- Start the next step immediately before submission. Pass an optional
-- timeout callback. Use Requests:Begin instead when tracking journal credit.
function Sequence:Begin(expire)
    self.step = self.step + 1

    local host, step = self.host, self.step
    local verified, close, journalChecks = false, false, 0

    -- Verify the product once. Only the last step waits for permission
    -- to close, and it can finish successfully with the station still open.
    local function Verify(checks)
        if not verified and host.verify then
            local ok, problem = host.verify(checks)

            if problem or not ok then return false, problem end

            verified = true
        end

        if self.stopped or step < host.count or not CanClose(host) then return true end

        -- Give the journal up to a second to catch up after the last craft.
        local waiting

        if host.ready then
            close, waiting = host.ready()
        else
            close, waiting = LibLFCrafting.DailyWrits.Read(host.questIndex).crafted, true
        end

        journalChecks = journalChecks + 1

        return close or not waiting or journalChecks > 10
    end

    -- The host can change station or preferences while handling finish().
    local function Advance()
        if self.stopped then
            return host.finish(step < host.count and "Stopped. Check the remaining items." or "Stopped.")
        end

        if step < host.count then return host.advance(step + 1) end

        host.finish()

        if close and host.active() and CanClose(host) then SCENE_MANAGER:ShowBaseScene() end
    end

    self.request = LibLFCrafting.Crafting.Begin({
        current = host.current, active = host.active, timeout = host.timeout,
        timeoutMessage = host.timeoutMessage, expire = expire,
        verify = Verify, advance = Advance, finish = host.finish,
    })
end

-- On matching success start verification after delay ms (default 100).
function Sequence:Complete(delay)
    self.request:Complete(delay)
end

function Sequence:Step()
    return self.step
end

function Sequence:IsStopped()
    return not not self.stopped
end

Request.IsStopped = Sequence.IsStopped

-- Forward the matching trade's completion here, even after leaving the
-- station. ESO can send an empty result before an interruption. A custom
-- matcher can reject a different product without freeing a detached job.
function Channel:Complete()
    local tracker = self.journal
    local request = self.inFlight or (tracker and tracker.inFlight)
    if not request then return false end

    local host = tracker and request.sequence.host or request.host

    if host.matches then
        local matches, problem = host.matches(request.key)

        if not matches then
            if problem and host.current() then return self:Fail(problem) end

            return false
        end
    elseif GetNumLastCraftingResultItemsAndPenalty() == 0 then
        return false
    end

    if tracker then
        tracker:Resolve(true)
    else
        request:Complete(host.delay)
    end

    return true
end

-- The raw message also carries refining jobs. The caller owns validation,
-- including units per iteration. Success still needs a crafting result.
function crafting.SendDeconstructMessage(items)
    -- ESO adds smaller stacks first. Discard a partially built request on
    -- failure so a rejected input cannot silently shorten the batch.
    local sorted = {}

    for i, item in ipairs(items) do sorted[i] = item end

    table.sort(sorted, function(a, b) return a.count < b.count end)
    PrepareDeconstructMessage()

    for _, item in ipairs(sorted) do
        if not AddItemToDeconstructMessage(item.bag, item.slot, item.count) then
            PrepareDeconstructMessage()
            return false
        end
    end

    return SendDeconstructMessage()
end
