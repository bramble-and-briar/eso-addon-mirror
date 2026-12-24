-- Fury's Guild Crier - settings panel (LibAddonMenu-2.0) and rotation reminder
--
-- Edits to text, channel and weight apply right away and update the menu.
-- Deleting and renaming change the layout of this panel, which LibAddonMenu can
-- only rebuild with a UI reload, so those reload, always after a Confirm / Cancel pop-up
-- (1.31.0, Albert: nothing reloads without asking). Adding does not (1.31.0, Albert):
-- a new message goes into the menu and rotation at once and shows on this panel
-- after the next /reloadui, so you can add several in a row.

local GT = FurysGuildToolset
local GC = GT.Crier

local CHANNEL_NAMES  = { GetString(SI_FURYSGUILDTOOLSET_GUILD_2), GetString(SI_LIBFURY_W_ZONE), GetString(SI_FURYSGUILDTOOLSET_WHISPER) }
local CHANNEL_VALUES = { "guild", "zone", "whisper" }

local function ChanValue(m)
    local c = (m.chan or ""):lower()
    if c == "zone" or c == "whisper" then return c end
    return "guild"
end

local function SetChan(m, v)
    if v == "guild" then m.chan = nil else m.chan = v end
end

local function CleanText(v)
    v = (v or ""):gsub("[\r\n]+", " ")
    return zo_strtrim(v)
end

local function IndexOf(msg)
    for i, m in ipairs(GC.Messages()) do
        if m == msg then return i end
    end
end

local function Preview(text)
    local t = text or ""
    if #t > 45 then t = t:sub(1, 45) .. "..." end
    return t
end

local function LengthLabel(m)
    local len = #(m.text or "")
    if len > GC.MAX_CHAT then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_CHARACTERS_TOO_LONG), len, GC.MAX_CHAT)
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_CHARACTERS), len, GC.MAX_CHAT)
end

-- ---------- rotation reminder ----------
local TIMER_NAME = "FurysGuildToolset_CrierTimer"

local function ChatBusy()
    return CHAT_SYSTEM:IsTextEntryOpen()
end

-- One reminder at a time: while a reminder is waiting for combat to end or for you to
-- finish typing, the interval timer doesn't queue another one.
local function TryReminder()
    if IsUnitInCombat("player") then
        GC.reminderPending = true          -- OnCombatState tries again when combat ends
        return
    end
    if ChatBusy() then
        GC.reminderPending = true
        zo_callLater(TryReminder, 30000)   -- don't stomp on what you're typing
        return
    end
    GC.reminderPending = false
    GC.sv.timerLastAt = GetTimeStamp()     -- saved, so the next one is on time after logouts and reloads
    if GC.sv.timerAutoLoad then
        GC.Say(GetString(SI_FURYSGUILDTOOLSET_REMINDER_NEXT_ROTATION_MESSAGE_LOADED_INTO), "crier", "imp")
        GC.Post(true)
    else
        if GT.Util.OnScreen("crier") then PlaySound(SOUNDS.NEW_NOTIFICATION); GT.Theme.Note(GetString(SI_FURYSGUILDTOOLSET_GUILD_CRIER_TIME_FOR_A_GUILD), "info") end
        GC.Say(GetString(SI_FURYSGUILDTOOLSET_TIME_FOR_A_GUILD_MESSAGE_USE), "crier", "alert")
    end
end

function GC.FireReminder()
    if GC.reminderPending then return end   -- one is already waiting
    TryReminder()
end

-- The time of the last reminder is saved (sv.timerLastAt, account-wide), so the
-- interval keeps counting through logouts, character switches and /reloadui.
-- A check every 15 seconds fires the reminder once the interval has passed since
-- the last one. If it came due while you were offline, it fires soon after login.
local CHECK_MS = 15000

local function CheckReminder()
    local minutes = tonumber(GC.sv.timerMinutes) or 0
    if minutes <= 0 then return end
    if GetTimeStamp() - (GC.sv.timerLastAt or 0) >= minutes * 60 then
        GC.FireReminder()
    end
end

function GC.StartTimer()
    EVENT_MANAGER:UnregisterForUpdate(TIMER_NAME)
    local minutes = tonumber(GC.sv.timerMinutes) or 0
    if minutes > 0 then
        if not GC.sv.timerLastAt then GC.sv.timerLastAt = GetTimeStamp() end   -- first start: full interval
        EVENT_MANAGER:RegisterForUpdate(TIMER_NAME, CHECK_MS, CheckReminder)
    end
    -- 1.34.67: the end of a fight matters only to a reminder held back during it, so the
    -- fight listener runs only while the reminder timer is on.
    GC.WatchCombat(minutes > 0)
end

local function OnCombatState(_, inCombat)
    -- TryReminder handles a busy chat box itself; testing it here left the reminder stuck
    if not inCombat and GC.reminderPending then
        zo_callLater(function() TryReminder() end, 3000)
    end
end

-- ---------- panel ----------
local addForm = { newCat = "", chan = "guild", weight = 0, text = "" }
local renameForm = {}
local prefixForm = {}   -- section name -> the prefix typed for "Add to every message" (1.32.0)
local quickAdd = {}
local quickAddChan, quickAddWeight = {}, {}
local panel

-- Messages added since the last reload: they are in the menu and rotation, not on this panel yet.
local addedSinceReload = 0
local ADD_WARNING = GetString(SI_FURYSGUILDTOOLSET_DOES_NOT_RELOAD_THE_UI_THE)

-- textId (optional): the whole chat line, when it isn't "Added to <where>."
local function Added(where, textId)
    addedSinceReload = addedSinceReload + 1
    GC.MessagesChanged()
    GC.Say(string.format(GetString(textId or SI_FURYSGUILDTOOLSET_ADDED_TO_IT_S_IN_THE),
        where, addedSinceReload))
    if panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
end

-- Character counters that count while you type (1.31.0, Albert: they only changed after you
-- clicked out of the box). LibAddonMenu builds the controls when the panel first opens; each
-- box gets a reference name, and once the controls exist its label is updated on every
-- keystroke. onText(text), when given, also keeps the typed text (used by the Add boxes, so
-- Add works without clicking out of the box first).
local liveBoxes, liveBoxCount = {}, 0
local function LiveRef(labelFor, onText)
    liveBoxCount = liveBoxCount + 1
    local ref = "FurysGuildToolset_CrierBox" .. liveBoxCount
    liveBoxes[#liveBoxes + 1] = { ref = ref, labelFor = labelFor, onText = onText }
    return ref
end

local function HookLiveBoxes(createdPanel)
    if createdPanel ~= panel then return end
    for _, box in ipairs(liveBoxes) do
        local control = _G[box.ref]
        if control and not box.hooked then
            box.hooked = true
            ZO_PostHookHandler(control.editbox, "OnTextChanged", function(edit)
                local text = edit:GetText()
                if box.onText then box.onText(text) end
                control.label:SetText(box.labelFor(text))
            end)
        end
    end
end

local function CountLabel(prefix, text)
    local len = #(text or "")
    local s = string.format(GetString(SI_FURYSGUILDTOOLSET_CHARACTERS_2), prefix, len, GC.MAX_CHAT)
    if len > GC.MAX_CHAT then s = string.format(GetString(SI_FURYSGUILDTOOLSET_COUNT_LABEL_TOO_LONG), s) end
    return s
end

local ADD_NOTE = GetString(SI_FURYSGUILDTOOLSET_NEW_MESSAGES_ARE_IN_THE_FCRIER)

local function GuildChoices()
    local names, values = {}, {}
    for i = 1, 5 do
        local id = GetGuildId(i)
        if id and id ~= 0 then
            names[#names + 1] = GetGuildName(id)
            values[#values + 1] = i
        end
    end
    if #names == 0 then names, values = { GetString(SI_FURYSGUILDTOOLSET_GUILD_1) }, { 1 } end
    return names, values
end

local function MessageControls(m, controls)
    controls[#controls + 1] = {
        type = "editbox",
        name = function() return LengthLabel(m) end,
        reference = LiveRef(function(text) return LengthLabel({ text = text }) end),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_EDIT_THE_MESSAGE_THEN_CLICK_OUTSIDE),
        isMultiline = true,
        isExtraWide = true,
        width = "full",
        maxChars = 1000,
        getFunc = function() return m.text or "" end,
        setFunc = function(v)
            v = CleanText(v)
            if v ~= "" then
                GC.TextChanged(m.text, v)
                m.text = v
            end
            GC.MessagesChanged()
        end,
    }
    controls[#controls + 1] = {
        type = "dropdown",
        name = GetString(SI_FURYSGUILDTOOLSET_CHANNEL),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_GUILD_POSTS_TO_THE_GUILD_PICKED),
        choices = CHANNEL_NAMES,
        choicesValues = CHANNEL_VALUES,
        width = "half",
        getFunc = function() return ChanValue(m) end,
        setFunc = function(v) SetChan(m, v); GC.MessagesChanged() end,
    }
    controls[#controls + 1] = {
        type = "slider",
        name = GetString(SI_FURYSGUILDTOOLSET_ROTATION_WEIGHT),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_N0_MENU_ONLY_HIGHER_NUMBERS_COME),
        min = 0, max = 5, step = 1,
        width = "half",
        getFunc = function() return tonumber(m.weight) or 0 end,
        setFunc = function(v)
            if v == 0 then m.weight = nil else m.weight = v end
            GC.MessagesChanged()
        end,
    }
    controls[#controls + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_DELETE_MESSAGE),
        tooltip = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_DELETE_MESSAGE_PREVIEW), Preview(m.text)) end,
        width = "half",
        warning = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_DELETES_THIS_MESSAGE),
        func = function()
            GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_DELETE_MESSAGE),
                string.format(GetString(SI_FURYSGUILDTOOLSET_DELETE_THIS_MESSAGE_FOR_GOOD_RELOADS), Preview(m.text)),
                function()
                    local i = IndexOf(m)
                    if i then table.remove(GC.Messages(), i) end
                    ReloadUI("ingame")
                end)
        end,
    }
end

local function SectionSubmenu(cat)
    local controls = {}
    local count = 0
    renameForm[cat] = cat
    for _, m in ipairs(GC.Messages()) do
        if (m.cat or "Messages") == cat then
            if count > 0 then controls[#controls + 1] = { type = "divider", alpha = 0.3 } end
            MessageControls(m, controls)
            count = count + 1
        end
    end
    controls[#controls + 1] = { type = "divider" }
    controls[#controls + 1] = {
        type = "editbox",
        name = GetString(SI_FURYSGUILDTOOLSET_RENAME_THIS_SECTION),
        width = "half",
        getFunc = function() return renameForm[cat] end,
        setFunc = function(v) renameForm[cat] = CleanText(v) end,
    }
    controls[#controls + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_APPLY_RENAME),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_RENAMES_THIS_SECTION_TO_THE_NAME),
        width = "half",
        warning = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_RELOADS_THE_UI),
        func = function()
            local new = renameForm[cat]
            if not new or new == "" or new == cat then return end
            GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_RENAME_SECTION),
                string.format(GetString(SI_FURYSGUILDTOOLSET_RENAME_THE_SECTION_TO_THIS_RELOADS), cat, new),
                function()
                    for _, m in ipairs(GC.Messages()) do
                        if (m.cat or "Messages") == cat then m.cat = new end
                    end
                    ReloadUI("ingame")
                end)
        end,
    }
    -- 1.32.0: one prefix for every message of the section, for example "PSA - ". Messages that
    -- already start with it are left alone, so a second click changes nothing.
    controls[#controls + 1] = {
        type = "editbox",
        name = GetString(SI_FURYSGUILDTOOLSET_PREFIX_FOR_EVERY_MESSAGE),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_TEXT_TO_PUT_IN_FRONT_OF),
        width = "half",
        getFunc = function() return prefixForm[cat] or "" end,
        setFunc = function(v) prefixForm[cat] = CleanText(v) end,
    }
    controls[#controls + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_ADD_PREFIX),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_TEXT_TYPED_ON_THE),
        width = "half",
        func = function()
            local typed = prefixForm[cat] or ""
            if typed == "" then
                GC.Say(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_PREFIX_FIRST_THEN_CLICK))
                return
            end
            local prefix = typed .. " "
            local todo, tooLong = {}, 0
            for _, m in ipairs(GC.Messages()) do
                if (m.cat or "Messages") == cat and string.sub(m.text or "", 1, #prefix) ~= prefix then
                    todo[#todo + 1] = m
                    if #(m.text or "") + #prefix > GC.MAX_CHAT then tooLong = tooLong + 1 end
                end
            end
            if #todo == 0 then
                GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_EVERY_MESSAGE_IN_ALREADY_STARTS_WITH), cat, typed))
                return
            end
            local body = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_IN_FRONT_OF_MESSAGE_S), typed, #todo, cat)
            if tooLong > 0 then
                body = body .. string.format(GetString(SI_FURYSGUILDTOOLSET_OF_THEM_WILL_BE_LONGER_THAN), tooLong, GC.MAX_CHAT)
            end
            GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_PREFIX), body, function()
                for _, m in ipairs(todo) do
                    GC.TextChanged(m.text, prefix .. (m.text or ""))
                    m.text = prefix .. (m.text or "")
                end
                GC.MessagesChanged()
                GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_ADDED_TO_MESSAGE_S_IN), typed, #todo, cat))
                if panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
            end)
        end,
    }
    -- Quick add, right inside the section
    local sectionChan = "guild"
    for _, m in ipairs(GC.Messages()) do
        if (m.cat or "Messages") == cat then sectionChan = ChanValue(m) break end
    end
    local sectionWeight = 0
    for _, m in ipairs(GC.Messages()) do
        if (m.cat or "Messages") == cat then sectionWeight = tonumber(m.weight) or 0 break end
    end
    quickAdd[cat] = quickAdd[cat] or ""
    quickAddChan[cat] = quickAddChan[cat] or sectionChan
    quickAddWeight[cat] = quickAddWeight[cat] or sectionWeight
    local function AddLabel(text) return CountLabel(string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_A_MESSAGE_TO), cat), text) end
    controls[#controls + 1] = { type = "divider" }
    controls[#controls + 1] = { type = "description", text = ADD_NOTE }
    controls[#controls + 1] = {
        type = "editbox",
        name = function() return AddLabel(quickAdd[cat]) end,
        reference = LiveRef(AddLabel, function(text) quickAdd[cat] = CleanText(text) end),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_NEW_MESSAGE_PICK_ITS),
        isMultiline = true,
        isExtraWide = true,
        width = "full",
        maxChars = 1000,
        getFunc = function() return quickAdd[cat] end,
        setFunc = function(v) quickAdd[cat] = CleanText(v) end,
    }
    controls[#controls + 1] = {
        type = "dropdown",
        name = GetString(SI_FURYSGUILDTOOLSET_CHANNEL_FOR_THE_NEW_MESSAGE),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_GUILD_POSTS_TO_THE_GUILD_PICKED_2),
        choices = CHANNEL_NAMES,
        choicesValues = CHANNEL_VALUES,
        width = "half",
        getFunc = function() return quickAddChan[cat] end,
        setFunc = function(v) quickAddChan[cat] = v end,
    }
    controls[#controls + 1] = {
        type = "slider",
        name = GetString(SI_FURYSGUILDTOOLSET_ROTATION_WEIGHT_FOR_THE_NEW_MESSAGE),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_N0_MENU_ONLY_HIGHER_NUMBERS_COME_2),
        min = 0, max = 5, step = 1,
        width = "half",
        getFunc = function() return quickAddWeight[cat] end,
        setFunc = function(v) quickAddWeight[cat] = v end,
    }
    controls[#controls + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_ADD),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ADDS_THE_MESSAGE_TYPED_ABOVE_TO),
        width = "half",
        warning = ADD_WARNING,
        func = function()
            local text = quickAdd[cat] or ""
            if text == "" then
                GC.Say(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_MESSAGE_FIRST_THEN_CLICK))
                return
            end
            if #text > GC.MAX_CHAT then
                GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_THAT_MESSAGE_IS_CHARACTERS_CHAT_TAKES), #text, GC.MAX_CHAT))
                return
            end
            local m = { cat = cat, text = text }
            SetChan(m, quickAddChan[cat])
            if quickAddWeight[cat] > 0 then m.weight = quickAddWeight[cat] end
            local list, pos = GC.Messages(), nil
            for i, x in ipairs(list) do
                if (x.cat or "Messages") == cat then pos = i end
            end
            table.insert(list, (pos and pos + 1) or (#list + 1), m)
            quickAdd[cat] = ""
            Added(cat)
        end,
    }
    return {
        type = "submenu",
        name = string.format("%s (%d)", cat, count),
        controls = controls,
    }
end

local function AddSubmenu(cats)
    return {
        type = "submenu",
        name = GetString(SI_FURYSGUILDTOOLSET_ADD_A_NEW_SECTION),
        controls = {
            { type = "description", text = ADD_NOTE },
            {
                type = "editbox",
                name = GetString(SI_FURYSGUILDTOOLSET_SECTION_NAME),
                width = "full",
                getFunc = function() return addForm.newCat end,
                setFunc = function(v) addForm.newCat = CleanText(v) end,
            },
            {
                type = "dropdown",
                name = GetString(SI_FURYSGUILDTOOLSET_CHANNEL),
                choices = CHANNEL_NAMES,
                choicesValues = CHANNEL_VALUES,
                width = "half",
                getFunc = LibFury.SvGet(addForm, "chan"),
                setFunc = LibFury.SvSet(addForm, "chan"),
            },
            {
                type = "slider",
                name = GetString(SI_FURYSGUILDTOOLSET_ROTATION_WEIGHT),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_N0_MENU_ONLY),
                min = 0, max = 5, step = 1,
                width = "half",
                getFunc = LibFury.SvGet(addForm, "weight"),
                setFunc = LibFury.SvSet(addForm, "weight"),
            },
            {
                type = "editbox",
                name = function() return CountLabel(GetString(SI_FURYSGUILDTOOLSET_FIRST_MESSAGE), addForm.text) end,
                reference = LiveRef(function(text) return CountLabel(GetString(SI_FURYSGUILDTOOLSET_FIRST_MESSAGE), text) end,
                    function(text) addForm.text = CleanText(text) end),
                isMultiline = true,
                isExtraWide = true,
                width = "full",
                maxChars = 1000,
                getFunc = function() return addForm.text end,
                setFunc = function(v) addForm.text = CleanText(v) end,
            },
            {
                type = "button",
                name = GetString(SI_FURYSGUILDTOOLSET_ADD_SECTION),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_CREATES_A_NEW_SECTION_WITH_THE),
                warning = ADD_WARNING,
                func = function()
                    if addForm.newCat == "" then
                        GC.Say(GetString(SI_FURYSGUILDTOOLSET_GIVE_THE_NEW_SECTION_A_NAME))
                        return
                    end
                    if addForm.text == "" then
                        GC.Say(GetString(SI_FURYSGUILDTOOLSET_A_SECTION_NEEDS_AT_LEAST_ONE))
                        return
                    end
                    if #addForm.text > GC.MAX_CHAT then
                        GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_THAT_MESSAGE_IS_CHARACTERS_CHAT_TAKES), #addForm.text, GC.MAX_CHAT))
                        return
                    end
                    local cat = addForm.newCat
                    local m = { cat = cat, text = addForm.text }
                    SetChan(m, addForm.chan)
                    if addForm.weight > 0 then m.weight = addForm.weight end
                    -- Keep sections together: insert after the last message in that section
                    local list, pos = GC.Messages(), nil
                    for i, x in ipairs(list) do
                        if (x.cat or "Messages") == cat then pos = i end
                    end
                    table.insert(list, (pos and pos + 1) or (#list + 1), m)
                    addForm.newCat, addForm.text = "", ""
                    Added(cat, SI_FURYSGUILDTOOLSET_ADDED_TO_THE_NEW_SECTION)
                end,
            },
        },
    }
end

-- Adds messages from Messages.lua that aren't in the list yet (matched by text).
-- With onlyCat, adds only that section, placed after the last message already in it.
local function ImportDefaults(onlyCat)
    local have, list, added = {}, GC.Messages(), 0
    for _, m in ipairs(list) do have[m.text or ""] = true end
    for _, m in ipairs(GC.CopyDefaults()) do
        if not have[m.text or ""] and (not onlyCat or m.cat == onlyCat) then
            local pos = #list + 1
            if onlyCat then
                for i, x in ipairs(list) do
                    if (x.cat or "Messages") == onlyCat then pos = i + 1 end
                end
            end
            table.insert(list, pos, m)
            have[m.text or ""] = true
            added = added + 1
        end
    end
    return added
end

local function BuildOptions()
    local o = {}
    o[#o + 1] = {
        type = "description",
        text = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_MENU_WITH_CRIER_OR),
    }

    -- General
    local gNames, gValues = GuildChoices()
    o[#o + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GENERAL), tip = GetString(SI_FURYSGUILDTOOLSET_WHICH_GUILD_THE_MESSAGES_GO_TO) }
    o[#o + 1] = {
        type = "dropdown",
        name = GetString(SI_FURYSGUILDTOOLSET_POST_GUILD_MESSAGES_TO_2),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_WHOSE_CHAT_GETS_THE),
        choices = gNames,
        choicesValues = gValues,
        getFunc = function() return GC.sv.guild end,
        setFunc = function(v) GC.sv.guild = v; if GC.RefreshHeader then GC.RefreshHeader() end end,
    }
    o[#o + 1] = {
        type = "checkbox",
        name = GetString(SI_FURYSGUILDTOOLSET_CLOSE_THE_MENU_AFTER_CLICKING_A),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ON_THE_MENU_CLOSES_WHEN_YOU),
        getFunc = function() return GC.sv.closeOnClick end,
        setFunc = function(v) GC.sv.closeOnClick = v end,
    }
    o[#o + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_RESET_MENU_POSITION),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_MOVES_THE_CRIER_POP_OUT_WINDOW),
        width = "half",
        func = function()
            GC.sv.winX, GC.sv.winY = nil, nil
            if GC.window then
                GC.window:ClearAnchors()
                GC.window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
            end
        end,
    }

    -- Rotation
    o[#o + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_ROTATION_REMINDER), tip = GetString(SI_FURYSGUILDTOOLSET_A_REMINDER_NOW_AND_THEN_TO) }
    o[#o + 1] = {
        type = "slider",
        name = GetString(SI_FURYSGUILDTOOLSET_REMIND_ME_EVERY_MINUTES),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_N0_OFF_COUNTS_FROM_THE_LAST),
        min = 0, max = 120, step = 5,
        getFunc = function() return GC.sv.timerMinutes or 0 end,
        setFunc = function(v) GC.sv.timerMinutes = v; GC.StartTimer() end,
    }
    o[#o + 1] = {
        type = "checkbox",
        name = GetString(SI_FURYSGUILDTOOLSET_LOAD_THE_NEXT_MESSAGE_INTO_CHAT),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ON_THE_REMINDER_PUTS_THE_NEXT),
        disabled = function() return (GC.sv.timerMinutes or 0) == 0 end,
        getFunc = function() return GC.sv.timerAutoLoad end,
        setFunc = function(v) GC.sv.timerAutoLoad = v end,
    }
    o[#o + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_RESTART_ROTATION),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_START_THE_ROTATION_OVER_FROM_THE),
        width = "half",
        func = function() GC.ResetRotation(); GC.Say(GetString(SI_FURYSGUILDTOOLSET_ROTATION_RESET)) end,
    }
    o[#o + 1] = GT.Theme.ChatLines("crier", GetString(SI_FURYSGUILDTOOLSET_THE_REMINDER_S_CHAT_LINE))   -- 2026.12.11: Chat messages levels

    -- Messages
    local cats = GC.Categories()
    o[#o + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_MESSAGES) }   -- 1.34.32: stays a heading; each section below is a box
    for _, cat in ipairs(cats) do
        o[#o + 1] = SectionSubmenu(cat)
    end
    o[#o + 1] = AddSubmenu(cats)

    -- Defaults
    o[#o + 1] = {
        type = "submenu",
        name = GetString(SI_FURYSGUILDTOOLSET_DEFAULTS_MESSAGES_LUA),
        controls = {
            {
                type = "description",
                text = GetString(SI_FURYSGUILDTOOLSET_MESSAGES_LUA_HOLDS_THE_STARTING_LIST),
            },
            {
                type = "button",
                name = GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_MESSAGES),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_ADDS_ANY_MESSAGE_FROM_MESSAGES_LUA),
                width = "half",
                warning = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_RELOADS_THE_UI),
                func = function()
                    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_MESSAGES),
                        GetString(SI_FURYSGUILDTOOLSET_ADD_EVERY_MESSAGE_FROM_MESSAGES_LUA),
                        function()
                            GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_N_NEW_MESSAGE_S_IMPORTED), ImportDefaults(nil)))
                            ReloadUI("ingame")
                        end)
                end,
            },
            {
                type = "button",
                name = GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_TIPS),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_ADDS_ONLY_THE_TIPS_FROM_MESSAGES),
                width = "half",
                warning = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_RELOADS_THE_UI),
                func = function()
                    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_TIPS),
                        GetString(SI_FURYSGUILDTOOLSET_ADD_THE_TIPS_FROM_MESSAGES_LUA),
                        function()
                            GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_N_NEW_TIP_S_IMPORTED), ImportDefaults("Tips")))
                            ReloadUI("ingame")
                        end)
                end,
            },
            {
                type = "button",
                name = GetString(SI_FURYSGUILDTOOLSET_RESET_TO_MESSAGES_LUA),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_REPLACES_ALL_YOUR_MESSAGES_WITH_THE),
                width = "half",
                warning = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_REPLACES_ALL_YOUR_MESSAGES),
                func = function()
                    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_RESET_TO_MESSAGES_LUA),
                        GetString(SI_FURYSGUILDTOOLSET_REPLACE_ALL_YOUR_MESSAGES_WITH_THE),
                        function()
                            GC.sv.messages = GC.CopyDefaults()
                            GC.ResetRotation()
                            ReloadUI("ingame")
                        end)
                end,
            },
        },
    }
    return o
end

function GC.WatchCombat(on)
    if on then
        EVENT_MANAGER:RegisterForEvent(GC.name .. "Combat", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    else
        EVENT_MANAGER:UnregisterForEvent(GC.name .. "Combat", EVENT_PLAYER_COMBAT_STATE)
        GC.reminderPending = false
    end
end

function GC.InitSettings()

    local LAM = LibAddonMenu2

    -- Guild names aren't always ready at load, so build the panel once
    -- the player is in the world.
    local function Register()
        EVENT_MANAGER:UnregisterForEvent(GC.name .. "Settings", EVENT_PLAYER_ACTIVATED)
        panel = LAM:RegisterAddonPanel("FurysGuildToolset_CrierPanel", {
            type = "panel",
            name = "Fury's Guild Toolset - Crier",
            displayName = "|c" .. GT.Theme.HEX.VIOLET .. "Fury's Guild Toolset: Guild Crier|r",
            author = "Furyous",
            version = GT.version,
            website = GT.website,
            registerForRefresh = true,
        })
        -- 1.34.48: boxes are sorted A to Z, except the message sections: those keep the order
        -- you gave them, which is the order of the Crier menu.
        local options, inMessages = BuildOptions(), false
        for _, option in ipairs(options) do
            if option.type == "header" and option.name == GetString(SI_FURYSGUILDTOOLSET_MESSAGES) then
                inMessages = true
            elseif inMessages and option.type == "submenu" then
                option.fixed = true
            end
        end
        LAM:RegisterOptionControls("FurysGuildToolset_CrierPanel", GT.Settings:Boxes(options))   -- 1.34.32: in boxes
        GT.Theme.StylePanel(panel)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", HookLiveBoxes)
    end
    Register()  -- the toolset calls InitSettings once you're in the world, so guild names are ready
end

function GC.OpenSettings()
    if panel then LibAddonMenu2:OpenToPanel(panel) end
end
