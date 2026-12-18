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

local daily = {}
LibLFCrafting.DailyWrits = daily

-- Return whether the journal quest is complete or on its ending step.
function daily.Ending(index)
    return GetJournalQuestIsComplete(index) or IsJournalQuestStepEnding(index, QUEST_MAIN_STEP_INDEX)
end

local function IsWritCandidate(index)
    if GetJournalQuestRepeatType(index) ~= QUEST_REPEAT_DAILY then return false end

    local questType = GetJournalQuestType(index)
    return questType == QUEST_TYPE_CRAFTING or questType == QUEST_TYPE_HOLIDAY_EVENT
end

-- Return the journal index and all advisor conditions if this daily quest
-- has a non-master condition for the requested crafting type.
local function Match(quest, skill, includeDelivery)
    if not quest then return end

    local index = quest.questIndex
    if not IsWritCandidate(index) or (not includeDelivery and daily.Ending(index)) then return end

    for _, condition in ipairs(quest.conditionData) do
        if condition.craftingType == skill and not condition.isMasterWrit then
            return index, quest.conditionData
        end
    end
end

-- Find a daily or holiday writ for skill, preferring the advisor selection.
-- Returns the journal index and advisor conditions, or nothing if absent.
-- Pass true to include ending quests and search known journal IDs too.
-- A journal-only match returns just the index.
function daily.Find(skill, includeDelivery)
    local advisor = CRAFT_ADVISOR_MANAGER
    local quests = advisor.questMasterList or {}
    local selected = quests[advisor.selectedMasterListIndex]
    local index, conditions = Match(selected, skill, includeDelivery)

    if index then return index, conditions end

    for _, quest in ipairs(quests) do
        if quest ~= selected then
            index, conditions = Match(quest, skill, includeDelivery)

            if index then return index, conditions end
        end
    end

    if not includeDelivery then return end

    -- At delivery the advisor can drop the writ. Stack top-ups still
    -- need its journal entry, even when both recipes are already credited.
    local listed = {}

    for _, quest in ipairs(quests) do
        if #quest.conditionData > 0 then listed[quest.questIndex] = true end
    end

    local craft = LibLFCrafting.Writs.GetCraft(skill)

    for slot = 1, MAX_JOURNAL_QUESTS do
        if not listed[slot] and IsValidQuestIndex(slot) and IsWritCandidate(slot) then
            local id = GetJournalQuestId(slot)

            for _, dailyId in ipairs(craft.quests) do
                if id == dailyId then return slot end
            end
        end
    end
end

-- Read main-step condition i. Return text, credited count (capped at the
-- requirement), required count and type. Skip failure conditions.
function daily.Condition(index, i)
    local text, current, required, fail, complete, _, _, kind =
        GetJournalQuestConditionInfo(index, QUEST_MAIN_STEP_INDEX, i)

    if fail then return end

    required = required or 0

    return text, complete and required or math.min(current or 0, required), required, kind
end

-- Return the journal snapshot, updating entry in place if given. The items
-- array holds craft and gather conditions. Fields ready and total count
-- individual items. The crafted flag also covers a delivery-only objective.
-- Use the journal because the advisor filters by station.
function daily.Read(index, entry)
    entry = entry or { index = index }

    local step = QUEST_MAIN_STEP_INDEX
    local ready, total, delivery = 0, 0, nil
    local items = {}

    for i = 1, GetJournalQuestNumConditions(index, step) do
        local text, count, required, kind = daily.Condition(index, i)

        if required then
            if kind == QUEST_CONDITION_TYPE_GATHER_ITEM or kind == QUEST_CONDITION_TYPE_CRAFT_ITEM then
                if required > 0 then
                    total = total + required
                    ready = ready + count
                    items[#items + 1] = { condition = i, text = text, count = count, required = required, kind = kind }
                end
            elseif kind == QUEST_CONDITION_TYPE_GIVE_ITEM or kind == QUEST_CONDITION_TYPE_INTERACT_OBJECT
                or kind == QUEST_CONDITION_TYPE_INTERACT_SIMPLE_OBJECT or kind == QUEST_CONDITION_TYPE_TALK_TO
                or kind == QUEST_CONDITION_TYPE_INTERACT_OBJECT_IN_STATE
                or kind == QUEST_CONDITION_TYPE_INTERACT_SIMPLE_OBJECT_IN_STATE then
                delivery = text or ""
            end
        end
    end

    entry.questType = GetJournalQuestType(index)
    entry.ready, entry.total, entry.items, entry.delivery = ready, total, items, delivery
    entry.ending = daily.Ending(index)
    entry.crafted = entry.ending
        or (total > 0 and ready == total) or (total == 0 and delivery ~= nil)

    return entry
end

local lazyWrits = LibLFCrafting.Integration("LibLFCrafting", "Lazy Writ Crafter", {
    id = "DolgubonsLazyWritCreator", api = "WritCreater", method = true, required = true,
    message = "LibLFCrafting couldn't read the third-party addon Lazy Writ Crafter's settings. "
        .. "To avoid doing the same work twice, LF crafting addons will pause automatic writ pickup, "
        .. "crafting, hand-in and reward opening until the settings are available again.",
    validate = function(profile)
        -- GetSettings returns false while the addon is loading.
        if profile ~= false and type(profile) ~= "table" then return "Expected a settings table" end
    end,
})

local function LazyWritPickup(settings, skill)
    return settings and settings.autoAccept and settings[skill] ~= false
end

-- Return a warning for pickup, craft, handIn or openRewards if Lazy Writ
-- Crafter handles that action, otherwise nil. Read its active profile each
-- time. autoAccept covers both ends, but only pickup checks the craft.
function daily.LazyWritWarning(skill, action)
    if not action or not WritCreater then return end

    local settings = lazyWrits:Call("GetSettings")

    if not settings then
        return "Automation paused until Lazy Writ Crafter's settings are available."
    end

    if action == "pickup" and LazyWritPickup(settings, skill) then
        return "Lazy Writ Crafter automatically accepts writs for this craft."
    elseif action == "craft" and settings.autoCraft and settings[skill] then
        -- Alchemy also supports taking the quest without crafting it.
        if skill == CRAFTING_TYPE_ALCHEMY and settings[skill] == "nocraft" then return end

        return "Lazy Writ Crafter is set to craft these writs automatically."
    elseif action == "handIn" and settings.autoAccept then
        return "Lazy Writ Crafter automatically hands in completed writs for all crafts."
    elseif action == "openRewards" and settings.lootContainerOnReceipt then
        local autoLoot = settings.autoLoot

        if not settings.ignoreAuto then
            autoLoot = GetSetting(SETTING_TYPE_LOOT, LOOT_SETTING_AUTO_LOOT) == "1"
        end

        if autoLoot then return "Lazy Writ Crafter automatically opens reward crates for all crafts." end
    end
end

-- Only the three station steps share a level. Board pickup, hand-in
-- and rewards stay independent even if all station automation is off.
local Options = {}
Options.__index = Options

local heading = "Automation"
local rowHeight, headerHeight, columnGap, indent = 28, 32, 16, 14

local function Label(text, warning)
    if not warning then return text end

    return "|c888888" .. text .. "  (LWC)|r"
end

local function Notice(skill, row)
    local warning = daily.LazyWritWarning(skill, row.action)

    if warning then return warning .. " You can still change this setting for when LWC is off." end
end

local function Preference(key, value)
    -- Earlier PTS builds stored a tick made during LWC pickup as "afterLWC".
    return value == true or (key == "takeWrits" and value == "afterLWC")
end

-- The first PTS version used a single checkbox. Its "progress" value
-- meant the player wanted the panel while LWC took care of pickup.
local function ProgressPreference(value, pickup, rewards, skill)
    if value ~= nil then return value == true end
    if pickup == true or pickup == "progress" then return true end
    if rewards ~= true then return false end

    -- Reward opening used to show progress unless LWC handled pickup.
    -- A temporary pause while its settings load mustn't become a saved opt-out.
    local settings = WritCreater and lazyWrits:Call("GetSettings")
    return not LazyWritPickup(settings, skill)
end

-- Preserve nil for missing settings so old profiles can inherit progress.
-- A malformed per-trade value explicitly disables the option.
local function TradePreference(values, skill)
    if type(values) == "table" then return values[skill] end
    if values ~= nil then return false end
end

local function Level(value)
    if type(value) == "number" and value >= 0 and value <= 3 and value % 1 == 0 then return value end

    return 0
end

-- Migrate only the preferences owned by this registration. A partially
-- migrated profile can already have newer choices in the nested table.
local function Preferences(profile, keys)
    if type(profile.writs) ~= "table" then profile.writs = {} end

    local saved = profile.writs

    for key in pairs(keys) do
        local current, old = saved[key], profile[key]

        if current == nil then
            saved[key] = old
        elseif type(current) == "table" and type(old) == "table" then
            for id, value in pairs(old) do
                if current[id] == nil then current[id] = value end
            end
        end

        profile[key] = nil
    end

    return saved
end

-- Retain preferences for crafts outside the current registration.
local function CopyPreferences(old)
    local copy = {}

    if type(old) == "table" then
        for id, value in pairs(old) do copy[id] = value end
    end

    return copy
end

-- Supply a single skill or an array of craft records and select the
-- active skill on station entry. Extra checkboxes follow the built-ins.
function daily.Options(options)
    local skill = assert(options.skill or options.crafts, "Missing writ skill")
    -- Pairs run left to right at the station. The settings menu groups them separately.
    -- Keep the three dependent station steps together in the left column.
    local rows = {
        { key = "takeWrits", action = "pickup", label = "Take writs",
            tooltip = "Take this craft's daily writ when you interact with the writ board." },
        { key = "handInWrits", action = "handIn", label = "Hand in writs",
            tooltip = "Hand in daily writs at the delivery crate and completed master writs when you talk to Rolis Hlaalu." },
        { step = 1, label = "Open writs tab",
            tooltip = "Open the Daily writs tab when you interact with the crafting station while you have an active writ." },
        { key = "openWritRewards", action = "openRewards", label = "Open reward crates",
            tooltip = "Open new reward crates for this craft after hand-in." },
        { step = 2, action = "craft", label = "Craft the writ",
            tooltip = "Automatically craft any items you still need for the writ." },
        { key = "showWritProgress", label = "Show writ progress",
            tooltip = "Show this craft's progress in the Daily writs panel." },
        { step = 3, action = "craft", label = "Close the window",
            tooltip = "Close the station after automatic crafting finishes and the writ is ready to hand in." },
    }

    local keys = { dailyAutomation = true }

    for _, row in ipairs(rows) do
        if row.key then keys[row.key] = true end
    end

    local firstExtra = #rows + 1

    for _, row in ipairs(options.extras or {}) do
        assert(type(row.key) == "string" and row.key ~= "" and row.key ~= "writs"
            and not keys[row.key] and not row.step, "Invalid writ option key")
        keys[row.key] = true
        rows[#rows + 1] = row
    end

    local settings = Preferences(options.settings, keys)

    local self = setmetatable({ settings = settings, rows = rows, boxes = {}, firstExtra = firstExtra }, Options)

    if type(skill) == "table" then
        -- Older smithing profiles used one level for all four trades.
        self.perSkill = true
        self.crafts = skill

        local saved = settings.dailyAutomation
        local levels = CopyPreferences(saved)

        for _, craft in ipairs(skill) do
            local value = saved
            if type(saved) == "table" then value = saved[craft.skill] end

            levels[craft.skill] = Level(value)
        end

        settings.dailyAutomation = levels

        local pickup, rewards = settings.takeWrits, settings.openWritRewards

        for _, row in ipairs(rows) do
            if row.key then
                local old = settings[row.key]
                local values = CopyPreferences(old)

                for _, craft in ipairs(skill) do
                    local id = craft.skill
                    local value = TradePreference(old, id)

                    if row.key == "showWritProgress" then
                        value = ProgressPreference(value, TradePreference(pickup, id), TradePreference(rewards, id), id)
                    end

                    values[id] = Preference(row.key, value)
                end

                settings[row.key] = values
            end
        end
    else
        self.skill = skill
        settings.showWritProgress = ProgressPreference(settings.showWritProgress, settings.takeWrits,
            settings.openWritRewards, skill)
        settings.dailyAutomation = Level(settings.dailyAutomation)

        for _, row in ipairs(rows) do
            if row.key then settings[row.key] = Preference(row.key, settings[row.key]) end
        end
    end

    return self
end

-- Read a saved preference for skill without applying a Lazy Writ Crafter veto.
function Options:Get(skill, key)
    if self.perSkill then return self.settings[key][skill] end

    return self.settings[key]
end

-- A manual return from the stock UI can select the daily tab again.
-- Only a fresh station visit can start a craft or arm automatic closing.
function Options:Entry(entering, fromStock)
    local level = self:Get(self.skill, "dailyAutomation")
    local open = (entering == true or fromStock == true) and level >= 1
    local craft = entering == true and level >= 2 and not daily.LazyWritWarning(self.skill, "craft")
    return open, craft
end

-- For an automatic run started with closing enabled, return a function
-- that rechecks the preference at the end. Otherwise return nothing.
function Options:AutoClose(automatic)
    local skill = self.skill

    if automatic and self:Get(skill, "dailyAutomation") == 3 then
        return function()
            return self:Get(skill, "dailyAutomation") == 3 and not daily.LazyWritWarning(skill, "craft")
        end
    end
end

-- Default requirement callback for equipment and glyphs. Return nil to
-- use the journal label, then backpack and bank counts when known.
-- Share cache.items across one tooltip so each bag is scanned once.
function daily.Requirement(index, condition, cache)
    local step = QUEST_MAIN_STEP_INDEX

    if not cache.targets then
        local wanted = {}
        cache.targets = {}

        for _, item in ipairs(cache.items) do
            local id = GetQuestConditionItemInfo(index, step, item.condition)

            if id and id > 0 then
                wanted[id] = wanted[id] or {}
                cache.targets[item.condition] = { slots = wanted[id], item = item }
            end
        end

        if not next(wanted) then return end

        for _, slot in ipairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK)) do
            local slots = wanted[GetItemId(slot.bagId, slot.slotIndex)]

            if slots then slots[#slots + 1] = slot end
        end
    end

    local target = cache.targets[condition]
    if not target then return end

    local backpack, bank = 0, 0

    for _, slot in ipairs(target.slots) do
        if target.item.kind == QUEST_CONDITION_TYPE_GATHER_ITEM or DoesItemLinkFulfillJournalQuestCondition(
            GetItemLink(slot.bagId, slot.slotIndex, LINK_STYLE_DEFAULT), index, step, condition, true) then
            if slot.bagId == BAG_BACKPACK then
                backpack = backpack + slot.stackCount
            else
                bank = bank + slot.stackCount
            end
        end
    end

    -- Credited conditions can stop matching even the correct item.
    if target.item.count == target.item.required and #target.slots > 0 and backpack + bank == 0 then return end

    return nil, backpack, bank
end

-- Register one trade using the live preferences and Writs.Register callback
-- signatures. Omit requirement to use DailyWrits.Requirement.
function Options:Register(skill, callbacks)
    callbacks = callbacks or {}
    LibLFCrafting.Writs.Register(skill, {
        pickup = function() return self:Get(skill, "takeWrits") end,
        progress = function() return self:Get(skill, "showWritProgress") end,
        handIn = function() return self:Get(skill, "handInWrits") end,
        openRewards = function() return self:Get(skill, "openWritRewards") end,
        station = callbacks.station, requirement = callbacks.requirement or daily.Requirement,
        deliveryCheck = callbacks.deliveryCheck,
    })
end

-- Return the minimum automation level needed to enable this row.
local function Required(row)
    return row.step and row.step - 1 or row.requires or 0
end

-- Read a checkbox from its saved flag or the shared station automation level.
function Options:Checked(skill, row)
    if row.key then return self:Get(skill, row.key) end

    return self:Get(skill, "dailyAutomation") >= row.step
end

-- Apply a station or menu toggle, dropping dependent steps when a
-- prerequisite is cleared. Keep the station controls and HUD in sync.
function Options:Set(skill, row, checked, includePrerequisites)
    local level = self:Get(skill, "dailyAutomation")
    -- Only the grid can opt into earlier station steps in the same click.
    if checked and level < Required(row) and not (row.step and includePrerequisites) then return end

    local key, value = row.key, checked

    if row.step then
        key = "dailyAutomation"
        value = checked and math.max(level, row.step) or math.min(level, row.step - 1)
    end

    if self.perSkill then
        self.settings[key][skill] = value
    else
        self.settings[key] = value
    end

    if self.skill == skill then self:Update() end

    LibLFCrafting.Tracker.Refresh(skill, key == "showWritProgress" and value)
end

-- Build a normal LAM checkbox for a specialist option or a standalone menu.
function Options:MenuCheckbox(skill, i, name)
    local row = self.rows[i]
    local data = {
        type = "checkbox", width = "full", name = name, default = false, tooltip = row.tooltip,
        setFunc = function(value) self:Set(skill, row, value) end,
        disabled = function() return self:Get(skill, "dailyAutomation") < Required(row) end,
    }

    if row.action then
        data.reference = "LibLFCraftingDaily" .. skill .. "_" .. i
        data.warning = function() return Notice(skill, row) end
        data.name = Label(name, data.warning())
    end

    data.getFunc = function()
        -- LAM refreshes values and warnings, but sets the label only
        -- once. Recolour it when returning from LWC's settings.
        if data.warning then
            local text = Label(name, data.warning())

            if text ~= data.name then
                data.name = text

                local control = _G[data.reference]

                if control and control.label then control.label:SetText(text) end
            end
        end

        return self:Checked(skill, row)
    end

    return data
end

-- Return LibAddonMenu control definitions for skill (default current) and
-- the index at which to insert a custom option just before hand-in.
function Options:Menu(skill)
    skill = skill or self.skill
    local items = {}

    for i, row in ipairs(self.rows) do
        local name = string.rep("    ", Required(row)) .. row.label
        items[i] = self:MenuCheckbox(skill, i, name)
    end

    -- Match the station's row order above, then arrange the same controls
    -- in a single column. Keep the optional top-up beside its prerequisite.
    local take, deliver, show, rewards, craft, progress, close = unpack(items)
    local controls = {
        take, progress,
        { type = "header", name = "At the crafting station" },
        show, craft,
    }

    for i = self.firstExtra, #items do controls[#controls + 1] = items[i] end

    controls[#controls + 1] = close
    controls[#controls + 1] = { type = "header", name = "Delivery and rewards" }

    -- Alchemy can insert its potion setting before hand-in.
    local handInIndex = #controls + 1

    controls[handInIndex] = deliver
    controls[handInIndex + 1] = rewards

    return controls, handInIndex
end

-- Fit the visible label in the column, ignoring LWC colour markup.
local function Fit(box, text, width)
    box.label:SetScale(1)

    local available = width - box:GetWidth() - 5
    local visible = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local measured = box.label:GetStringWidth(visible) / GetUIGlobalScale()

    if measured > available then box.label:SetScale(available / measured) end
end

-- Refresh station checkboxes. Pass true when reopening to skip unchanged
-- values and warnings.
function Options:Update(onlyChanged)
    for i, box in ipairs(self.boxes) do
        local row = self.rows[i]
        local warning = Notice(self.skill, row)
        local checked = self:Checked(self.skill, row)
        local enabled = self:Get(self.skill, "dailyAutomation") >= Required(row)

        if not onlyChanged or box.writWarning ~= warning or box.writChecked ~= checked or box.writEnabled ~= enabled then
            box.writWarning, box.writChecked, box.writEnabled = warning, checked, enabled

            local text = Label(row.label, warning)

            box.label:SetText(text)
            Fit(box, text, self.columnWidth - box.writIndent)
            box.tooltipText = warning and ((row.tooltip or row.label) .. "\n\n" .. warning) or row.tooltip
            ZO_CheckButton_SetCheckState(box, checked)
            ZO_CheckButton_SetEnableState(box, enabled)
        end
    end
end

-- Select the current trade for station controls and automation decisions.
function Options:SetSkill(skill)
    self.skill = skill
    self:Update()
end

-- Create the station controls once under root using name as a prefix.
-- Supply layout.width, layout.margin (bottom) and layout.active(). Add
-- firstIndex and paired showTooltip and clearTooltip handlers as needed.
function Options:Create(root, name, layout)
    self.columnWidth = (layout.width - columnGap) / 2

    local lines = math.ceil(#self.rows / 2)
    self.height = lines * rowHeight + headerHeight

    local header = WINDOW_MANAGER:CreateControl(name .. "DailyHeading", root, CT_LABEL)
    header:SetDimensions(layout.width, 22)
    header:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 24, -layout.margin - lines * rowHeight)
    header:SetFont("ZoFontGameBold")
    header:SetColor(0.92, 0.73, 0.45, 1)
    header:SetText(heading)
    self.header = header

    local first = layout.firstIndex or 0
    local extra = self.rows[self.firstExtra]

    for i, row in ipairs(self.rows) do
        local box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "DailyOption" .. (first + i - 1), root, "ZO_CheckButton")

        self.boxes[i] = box
        box:SetDimensions(20, 20)

        local column, line = (i - 1) % 2, math.floor((i - 1) / 2)

        -- Put the optional top-up beside Craft the writ without changing
        -- control names or the order of the settings menu.
        if extra and extra.requires == 2 then
            if row == extra then line = line - 1 end
            if row.key == "showWritProgress" then line = line + 1 end
        end

        box.writIndent = row.step and Required(row) * indent or 0
        local x = 24 + column * (self.columnWidth + columnGap) + box.writIndent
        local y = -layout.margin - (lines - line - 1) * rowHeight

        box:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, x, y)
        ZO_CheckButton_SetLabelText(box, "")

        if row.tooltip or row.action then
            local clear = layout.clearTooltip or LibLFCrafting.UI.ClearButtonTooltip
            ZO_PostHookHandler(box, "OnMouseEnter", layout.showTooltip or LibLFCrafting.UI.ShowButtonTooltip)
            ZO_PostHookHandler(box, "OnMouseExit", clear)
            ZO_PostHookHandler(box, "OnEffectivelyHidden", clear)
        end

        ZO_CheckButton_SetToggleFunction(box, function(_, checked)
            if layout.active() then self:Set(self.skill, row, checked) end
        end)
    end

    if self.skill then self:SetSkill(self.skill) end
end

-- Set station control visibility and return the height to reserve.
function Options:Show(visible)
    if visible then self:Update(true) end

    self.header:SetHidden(not visible)

    for _, box in ipairs(self.boxes) do box:SetHidden(not visible) end

    return visible and self.height or 0
end
