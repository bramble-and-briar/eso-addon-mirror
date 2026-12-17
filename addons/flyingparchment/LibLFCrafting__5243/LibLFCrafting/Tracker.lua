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

local tracker = LibLFCrafting.Tracker
local key = "LibLFCraftingTracker"
local crafts, quests, options, saved
local pending, tracked = {}, {}
local batch, dismiss, interaction

-- Decide which HUD rows to show. An explicit progress preference gates
-- even reward rows, independently of whether the queue runs.
local function Enabled(skill, field)
    local callbacks = options[skill]
    if not callbacks then return end

    if callbacks.progress then
        if not callbacks.progress() then return false end
        if field == "progress" then return true end
    elseif field == "progress" then
        field = "pickup"
    end

    local check = callbacks[field]
    return check and check()
end

-- Return enabled crafting types in display order for the HUD editor.
local function EnabledSkills()
    local skills = {}

    for _, craft in ipairs(crafts) do
        local skill = craft.skill

        if Enabled(skill, "progress") or Enabled(skill, "openRewards") then
            skills[#skills + 1] = skill
        end
    end

    return skills
end

-- Resolve item names and stock only while the player is looking at the row.
local function WritTooltip(skill, entry)
    if tracked[skill] ~= entry or entry.handed or not IsValidQuestIndex(entry.index)
        or GetJournalQuestId(entry.index) ~= entry.quest then return end

    local details = { title = zo_strformat("<<1>>", GetQuestName(entry.quest)) }
    local describe = options[skill].requirement
    local cache = { items = entry.items, check = entry.check }

    for _, item in ipairs(entry.items) do
        local name, backpack, bank

        if describe then name, backpack, bank = describe(entry.index, item.condition, cache) end

        if not name or name == "" then
            -- Some journal strings already include the counter.
            name = (item.text or ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")

            if name == "" then name = GetCraftingSkillName(skill) end
        end

        local warning = entry.check and entry.check.status and entry.check.condition == item.condition

        details[#details + 1] = {
            name = name, count = item.count, required = not warning and item.required or nil,
            backpack = backpack, bank = bank,
        }
    end

    if entry.check and entry.check.message then
        table.insert(details, 1, { name = entry.check.message })
    elseif #entry.items == 0 then
        details[1] = { name = entry.delivery and entry.delivery ~= "" and entry.delivery
            or (entry.crafted and "Ready for delivery" or "Checking…") }
    end

    return details
end

-- Choose one status for the craft. Delivery warnings take precedence
-- over a full journal counter.
local function WritRow(skill, entry)
    if entry.handed then return { skill = skill, status = "Handed in", done = true } end

    if entry.check and entry.check.status then
        return { skill = skill, status = entry.check.status, warning = true }
    end

    if entry.crafted then return { skill = skill, status = "Crafted", done = true } end

    local station = options[skill].station
    local busy, missing

    if station then busy, missing = station() end

    if missing then return { skill = skill, status = "Missing materials", warning = true } end

    local ready, total = entry.ready, entry.total

    if total == 0 then return { skill = skill, status = "Checking…" } end

    local count = ready .. "/" .. total

    if busy then return { skill = skill, status = "Crafting (" .. count .. ")" } end
    if ready > 0 then return { skill = skill, status = count .. " ready" } end

    return { skill = skill, status = "Not crafted", muted = true }
end

-- Allow station and writ dialogue scenes only while tracking a quest.
local function ProgressScene(scene)
    if not scene then return false end
    if scene == HUD_SCENE or scene == HUD_UI_SCENE or scene == LOOT_SCENE then return true end
    if not next(tracked) then return false end

    return scene == SMITHING_SCENE or scene == ENCHANTING_SCENE or scene == PROVISIONER_SCENE
        or scene == ALCHEMY_SCENE
        or (interaction and scene == SCENE_MANAGER:GetScene("interact"))
end

-- Check both ends of a transition so a departing HUD hides immediately.
local function CanShow()
    local nextScene = SCENE_MANAGER:GetNextScene()

    return not IsInGamepadPreferredMode() and ProgressScene(SCENE_MANAGER:GetCurrentScene())
        and (not nextScene or ProgressScene(nextScene))
end

-- Merge tracked quests and reward jobs in craft order. Advance the
-- heading from crafting to hand-in to rewards as each phase finishes.
local function Draw()
    local visible = CanShow()
    if batch then batch.visible = visible end

    if not visible then return LibLFCrafting.Progress.Show(nil) end

    local rows, jobs = {}, {}
    local crafted, handed, opened, rewards = 0, 0, 0, 0

    for _, job in ipairs(batch or {}) do jobs[job.skill] = job end

    for _, craft in ipairs(crafts) do
        local skill = craft.skill
        local entry, job = tracked[skill], jobs[skill]

        if entry then job = entry.reward end
        if job and not Enabled(skill, "openRewards") then job = nil end

        if entry or job then
            if job then
                rewards = rewards + 1

                if job.opened then opened = opened + 1 end

                rows[#rows + 1] = { skill = skill, status = job.status or "Waiting",
                    done = job.opened, warning = job.skipped }
            else
                local row = WritRow(skill, entry)
                if not entry.handed then row.tooltip = entry.tooltip end

                rows[#rows + 1] = row
            end

            if job or entry.handed then handed = handed + 1 end

            if job or entry.handed or (entry.crafted and (not entry.check or entry.check.safe)) then
                crafted = crafted + 1
            end
        end
    end

    if #rows == 0 then return LibLFCrafting.Progress.Show(nil) end

    if crafted < #rows then
        rows.value, rows.total, rows.phase = crafted, #rows, "crafted"
    elseif handed < #rows or rewards == 0 then
        rows.value, rows.total, rows.phase = handed, #rows, "handed in"
    else
        rows.value, rows.total, rows.phase = opened, rewards, "rewards opened"
    end

    LibLFCrafting.Progress.Show(rows)
end

local function AllHanded()
    for _, entry in pairs(tracked) do
        if not entry.handed then return false end
    end

    return true
end

-- Use the reward queue's own completion delay when crates are being opened.
local function Refresh()
    if not next(tracked) and not batch then return LibLFCrafting.Progress.Show(nil) end

    if not batch and not dismiss and AllHanded() then
        local token = {}
        dismiss = token

        zo_callLater(function()
            if dismiss == token then
                dismiss, tracked = nil, {}
                LibLFCrafting.Progress.Show(nil)
            end
        end, 2500)
    end

    Draw()
end

-- Called by the shared reward queue with its live batch, or nil on reset.
-- Keep completed jobs visible alongside writs still in progress.
function tracker.SetBatch(current)
    -- The queue mutates jobs in place every 200 ms. Only their status,
    -- eligibility and the visibility of the panel affect the display.
    local changed = current ~= batch or (current and current.visible ~= CanShow())

    -- Retain early rewards while other writs are active, even if the
    -- last loot event arrived with the panel hidden.
    for _, job in ipairs(current or {}) do
        local enabled = Enabled(job.skill, "openRewards")
        if job.lastStatus ~= job.status or job.lastEnabled ~= enabled then changed = true end

        job.lastStatus, job.lastEnabled = job.status, enabled

        local entry = tracked[job.skill]

        if entry and entry.quest == job.quest and entry.reward ~= job then
            entry.reward = job
            changed = true
        end
    end

    if current and not changed then return end

    if batch and not current and AllHanded() then tracked = {} end

    batch, dismiss = current, nil
    Refresh()
end

-- Keep the panel visible during this board or delivery conversation.
function tracker.WritInteraction()
    if interaction then return end

    interaction = true

    if next(tracked) then Draw() end
end

-- Match the next quest addition to an automatic pickup for this craft.
function tracker.ExpectPickup(skill)
    local token = {}
    pending[skill] = token

    zo_callLater(function()
        if pending[skill] == token then pending[skill] = nil end
    end, 5000)
end

-- Return the registered crafting type and quest ID for a daily journal slot.
local function Match(index)
    if not IsValidQuestIndex(index) then return end

    local quest = GetJournalQuestId(index)
    local craft = quests[quest]

    if craft and GetJournalQuestRepeatType(index) == QUEST_REPEAT_DAILY then return craft.skill, quest end
end

-- Refresh the journal snapshot and delivery warning for a tracked writ.
local function ReadEntry(skill, entry)
    LibLFCrafting.DailyWrits.Read(entry.index, entry)

    local check = options[skill].deliveryCheck
    entry.check = check and check(entry.index, entry)

    -- Keep the same tooltip callback across unrelated row updates.
    entry.tooltip = function() return WritTooltip(skill, entry) end
end

-- Swapping two variants need not change a credited quest counter. Coalesce
-- backpack updates and only recheck a writ that is still being tracked.
local watched = {}

-- Writs.Register calls this once per craft with a delivery check.
function tracker.WatchDelivery(skill)
    if watched[skill] then return end

    watched[skill] = true

    local namespace = key .. "Delivery" .. skill
    local queued

    local function Changed()
        local entry = tracked[skill]
        if not entry or entry.handed or queued == entry or not options[skill].deliveryCheck then return end

        queued = entry

        zo_callLater(function()
            if queued ~= entry then return end

            queued = nil

            if tracked[skill] == entry and not entry.handed then tracker.Refresh(skill) end
        end, 100)
    end

    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Changed)
    EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_INVENTORY_FULL_UPDATE, Changed)
end

-- Track the current slot, saving only the quest ID across reloads.
local function Track(index, skill, quest)
    dismiss = nil

    local entry = { index = index, quest = quest }

    tracked[skill], saved[skill] = entry, quest
    ReadEntry(skill, entry)
end

-- Match journal additions to opted-in crafts, including manual pickups.
local function Added(_, index)
    local skill, quest = Match(index)

    if not skill then return end

    -- An explicit progress preference also covers manually accepted writs.
    -- Older clients only track their own pickups and LWC's.
    if not options[skill].progress and not pending[skill]
        and not LibLFCrafting.DailyWrits.LazyWritWarning(skill, "pickup") then return end

    pending[skill] = nil

    if not Enabled(skill, "progress") then return end

    Track(index, skill, quest)
    Draw()

    -- The server can credit pre-crafted items just after EVENT_QUEST_ADDED.
    local entry = tracked[skill]

    zo_callLater(function()
        if tracked[skill] == entry and not entry.handed then tracker.Refresh(skill) end
    end, 200)
end

-- Keep completed rows until dismissal, but drop abandoned writs at once.
local function Removed(_, completed, index, _, _, _, quest)
    for skill, entry in pairs(tracked) do
        if entry.quest == quest and entry.index == index and not entry.handed then
            saved[skill] = nil

            if completed then
                entry.handed = true
            else
                tracked[skill] = nil
            end

            return Refresh()
        end
    end
end

-- Drop disabled rows and invalidate the tooltip if ESO reused the slot.
local function UpdateEntry(skill, entry)
    if not Enabled(skill, "progress") then
        tracked[skill], saved[skill] = nil, nil
    elseif not entry.handed and IsValidQuestIndex(entry.index) and GetJournalQuestId(entry.index) == entry.quest then
        ReadEntry(skill, entry)
    else
        entry.tooltip = nil
    end
end

-- Call after station state or preferences change for a registered craft.
-- Pass true when enabling progress to pick up a writ already in the journal.
function tracker.Refresh(skill, findWrit)
    if tracked[skill] then
        UpdateEntry(skill, tracked[skill])
    elseif findWrit and options and Enabled(skill, "progress") then
        -- A player may enable progress after taking today's writ.
        for index = 1, MAX_JOURNAL_QUESTS do
            local craft, quest = Match(index)

            if craft == skill then
                Track(index, skill, quest)
                break
            end
        end
    elseif not batch then
        return
    end

    Refresh()
end

-- Update the changed slot, or reconcile all active writs on a full update.
local function JournalChanged(_, index)
    local changed = false

    for skill, entry in pairs(tracked) do
        if not entry.handed and (not index or index == entry.index) then
            UpdateEntry(skill, entry)
            changed = true
        end
    end

    -- A pickup event can arrive before its journal entry is available.
    -- Retry opted-in crafts once ESO supplies the full list.
    if not index then
        for slot = 1, MAX_JOURNAL_QUESTS do
            local skill, quest = Match(slot)

            if skill and not tracked[skill] and options[skill].progress and Enabled(skill, "progress") then
                Track(slot, skill, quest)
                changed = true
            end
        end
    end

    if changed then Refresh() end
end

-- Rebuild tracked rows from current journal slots after player activation.
local function Restore()
    for index = 1, MAX_JOURNAL_QUESTS do
        local skill, quest = Match(index)

        if skill and (options[skill].progress or saved[skill] == quest) and Enabled(skill, "progress") then
            Track(index, skill, quest)
        end
    end

    for skill in pairs(saved) do
        if not tracked[skill] then saved[skill] = nil end
    end

    Refresh()
end

-- Called once by Writs.Register. Keep the shared craft list, quest ID
-- lookup and callback tables by reference for later registrations.
function tracker.Initialize(allCrafts, byQuest, callbacks, profile)
    crafts, quests, options = allCrafts, byQuest, callbacks

    if type(profile.active) ~= "table" then profile.active = {} end

    saved = profile.active
    LibLFCrafting.Progress.Initialize(#crafts, EnabledSkills)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_ADDED, Added)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_REMOVED, Removed)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_ADVANCED, JournalChanged)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_CONDITION_COUNTER_CHANGED, JournalChanged)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_QUEST_LIST_UPDATED, JournalChanged)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_PLAYER_ACTIVATED, Restore)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_PLAYER_DEACTIVATED, function()
        pending, tracked, batch, dismiss, interaction = {}, {}, nil, nil, nil
        LibLFCrafting.Progress.Show(nil)
    end)

    EVENT_MANAGER:RegisterForEvent(key, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, Refresh)

    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, state)
        if interaction and state == SCENE_HIDDEN and scene == SCENE_MANAGER:GetScene("interact") then
            interaction = nil
        end

        if next(tracked) or batch then Draw() end
    end)
end
