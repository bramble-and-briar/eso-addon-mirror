-- Tiny Quests: hides the quest tracker, or shrinks it to one small line.
-- Your quests are never abandoned or untracked. Only the display changes.

local NAME = "TinyQuests"
local REASON = "TinyQuests" -- our own entry in the game's list of "why is this hidden"

local HIDDEN, TINY, NORMAL = "hidden", "tiny", "normal"

local DEFAULTS = {
    mode = HIDDEN,
    where = "all",          -- all / pvp / combat
    text = "objective",     -- objective / name / both
    size = 16,
    width = 350,
    opacity = 80,
    x = 98,                 -- percent of the screen
    y = 5,
    color = { r = 1, g = 1, b = 1 },
    hidePursuits = false,
    hidePopups = false,
    timerReturns = false,
}

local MODES = {
    { name = "Hidden", data = HIDDEN },
    { name = "Tiny line", data = TINY },
    { name = "Normal", data = NORMAL },
}
local PLACES = {
    { name = "Everywhere", data = "all" },
    { name = "PvP only", data = "pvp" },
    { name = "In combat only", data = "combat" },
}
local TEXTS = {
    { name = "Objective", data = "objective" },
    { name = "Quest name", data = "name" },
    { name = "Name and objective", data = "both" },
}

local sv, line, preview, lineFragment
local popupsSuppressed = false
local refreshQueued = false
local previewId = 0

----------------------------------------------------------------------
-- What the tiny line says
----------------------------------------------------------------------

local function FocusedQuest()
    for i = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(i) and GetTrackedIsAssisted(TRACK_TYPE_QUEST, i) then
            return i
        end
    end
end

-- First unfinished objective, plus how many others are open.
local function Objective(quest)
    local first, count = nil, 0
    for step = 1, GetJournalQuestNumSteps(quest) do
        local _, visibility, stepType, override, conditions = GetJournalQuestStepInfo(quest, step)
        local isMain = step == QUEST_MAIN_STEP_INDEX
        -- Same rules as the game's tracker, but optional steps and hints are left out.
        if isMain or (visibility == nil and stepType ~= QUEST_STEP_TYPE_END) then
            if override and override ~= "" then
                first = first or override
                count = count + 1
            else
                for c = 1, conditions or 0 do
                    local text, _, _, isFail, isDone, _, isVisible = GetJournalQuestConditionInfo(quest, step, c)
                    if text ~= "" and isVisible and not isFail and not isDone then
                        first = first or text
                        count = count + 1
                    end
                end
            end
        end
    end
    if first and count > 1 then
        return string.format("%s (+%d)", first, count - 1)
    end
    return first
end

local function LineText()
    if IsZoneStoryAssisted() then
        local zoneId, completionType, activityId = GetTrackedZoneStoryActivityInfo()
        if zoneId ~= 0 then
            return GetZoneStoryShortDescriptionByActivityId(zoneId, completionType, activityId)
        end
    end

    local quest = FocusedQuest()
    if not quest then return "" end

    local name = GetJournalQuestInfo(quest)
    if sv.text == "name" then return name end

    local objective = Objective(quest)
    if not objective then return name end
    if sv.text == "both" then return name .. ": " .. objective end
    return objective
end

----------------------------------------------------------------------
-- The tiny line itself
----------------------------------------------------------------------

local function CreateLine(name)
    local window = WINDOW_MANAGER:CreateTopLevelWindow(name)
    window:SetMouseEnabled(false)
    window:SetHidden(true)
    window:SetDimensions(1, 1)
    window.label = WINDOW_MANAGER:CreateControl(name .. "Label", window, CT_LABEL)
    window.label:SetMaxLineCount(1)
    window.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return window
end

local function StyleLine(window)
    local label = window.label
    label:SetFont(string.format("$(GAMEPAD_BOLD_FONT)|%d|soft-shadow-thick", sv.size))
    label:SetColor(sv.color.r, sv.color.g, sv.color.b, 1)
    label:SetAlpha(sv.opacity / 100)
    label:SetDimensionConstraints(0, 0, sv.width, 0)

    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, GuiRoot:GetWidth() * sv.x / 100, GuiRoot:GetHeight() * sv.y / 100)

    -- Text grows towards the middle of the screen, so it never runs off the edge.
    local point = TOP
    if sv.x < 34 then point = TOPLEFT elseif sv.x > 66 then point = TOPRIGHT end
    label:ClearAnchors()
    label:SetAnchor(point, window, TOPLEFT, 0, 0)
end

-- The HUD is hidden while the settings are open, so show a copy for a few seconds.
local function ShowPreview()
    if sv.mode ~= TINY then
        preview:SetHidden(true)
        return
    end
    StyleLine(preview)
    local text = LineText()
    preview.label:SetText(text ~= "" and text or "Talk to the Prophet")
    preview:SetHidden(false)

    previewId = previewId + 1
    local id = previewId
    zo_callLater(function()
        if id == previewId then preview:SetHidden(true) end
    end, 4000)
end

----------------------------------------------------------------------
-- Hiding
----------------------------------------------------------------------

local function QuestTimerRunning()
    for i = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(i) then
            local _, _, visible = GetJournalQuestTimerInfo(i)
            if visible then return true end
        end
    end
    return false
end

local function ShouldAct()
    if sv.mode == NORMAL then return false end
    if sv.where == "pvp" then
        return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
    elseif sv.where == "combat" then
        return IsUnitInCombat("player")
    end
    return true
end

local function HideTracker(tracker, hide)
    if tracker and tracker.GetFragment then
        tracker:GetFragment():SetHiddenForReason(REASON, hide, 0, 0)
    end
end

local function SuppressPopups(suppress)
    -- The game counts these calls, so only call when our state really changes.
    if suppress == popupsSuppressed or not CENTER_SCREEN_ANNOUNCE then return end
    popupsSuppressed = suppress
    local types = {
        CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_ADDED,
        CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_PROGRESSION_CHANGED,
        CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_CONDITION_COMPLETED,
    }
    for _, csaType in ipairs(types) do
        if suppress then
            CENTER_SCREEN_ANNOUNCE:SupressAnnouncementByType(csaType) -- the game spells it this way
        else
            CENTER_SCREEN_ANNOUNCE:ResumeAnnouncementByType(csaType)
        end
    end
end

local function Apply()
    local act = ShouldAct()
    local hideQuests = act and not (sv.timerReturns and QuestTimerRunning())

    HideTracker(FOCUSED_QUEST_TRACKER, hideQuests)
    HideTracker(ZONE_STORY_TRACKER, hideQuests)
    HideTracker(TIMED_ACTIVITY_TRACKER, act and sv.hidePursuits)
    HideTracker(ACHIEVEMENT_TRACKER, act and sv.hidePursuits)
    SuppressPopups(act and sv.hidePopups)

    local text = ""
    if hideQuests and sv.mode == TINY then
        text = LineText()
        StyleLine(line)
        line.label:SetText(text)
    end
    lineFragment:SetHiddenForReason(REASON, text == "", 0, 0)
end

-- Quest events arrive in bursts, so do the work once per burst.
local function QueueApply()
    if refreshQueued then return end
    refreshQueued = true
    zo_callLater(function()
        refreshQueued = false
        Apply()
    end, 50)
end

----------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------

local function NameOf(list, data)
    for _, item in ipairs(list) do
        if item.data == data then return item.name end
    end
    return list[1].name
end

local function DataOf(list, name)
    for _, item in ipairs(list) do
        if item.name == name then return item.data end
    end
end

local function SetMode(mode)
    sv.mode = mode
    Apply()
end

local function CreateSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end -- the /tinyquests command still works without it

    local panel = LHAS:AddAddon("Tiny Quests", { allowDefaults = true, allowRefresh = true })

    local function Changed()
        Apply()
        ShowPreview()
    end
    local function NotTiny() return sv.mode ~= TINY end

    local function Section(label)
        panel:AddSetting({ type = LHAS.ST_SECTION, label = label })
    end
    local function Dropdown(key, label, tooltip, items, disable)
        panel:AddSetting({
            type = LHAS.ST_DROPDOWN, label = label, tooltip = tooltip, items = items, disable = disable,
            default = NameOf(items, DEFAULTS[key]),
            getFunction = function() return NameOf(items, sv[key]) end,
            setFunction = function(_, name)
                sv[key] = DataOf(items, name) or sv[key]
                Changed()
            end,
        })
    end
    local function Slider(key, label, tooltip, min, max, step, unit)
        panel:AddSetting({
            type = LHAS.ST_SLIDER, label = label, tooltip = tooltip, disable = NotTiny,
            min = min, max = max, step = step, unit = unit, format = "%d",
            default = DEFAULTS[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value)
                sv[key] = value
                Changed()
            end,
        })
    end
    local function Checkbox(key, label, tooltip)
        panel:AddSetting({
            type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip,
            default = DEFAULTS[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value)
                sv[key] = value
                Apply()
            end,
        })
    end

    Section("Quest tracker")
    Dropdown("mode", "Quest tracker", "Hidden removes it. Tiny line shrinks it to one small line. Normal is the game's own tracker.", MODES)
    Dropdown("where", "Hide or shrink it", "Outside the places you pick, the normal tracker shows.", PLACES)
    Checkbox("timerReturns", "Show it for timed quests", "Brings the normal tracker back while a quest countdown is running.")

    Section("Tiny line")
    Dropdown("text", "Show", "What the tiny line says.", TEXTS, NotTiny)
    Slider("size", "Text size", "Smaller number, smaller text.", 8, 32, 1, "")
    Slider("width", "Longest width", "Longer text is cut off with dots.", 100, 800, 10, "")
    Slider("opacity", "Opacity", "Lower is more see-through.", 10, 100, 5, "%")
    Slider("x", "Left / right", "0 is the left edge, 100 is the right edge.", 0, 100, 1, "%")
    Slider("y", "Up / down", "0 is the top edge, 100 is the bottom edge.", 0, 100, 1, "%")
    panel:AddSetting({
        type = LHAS.ST_COLOR, label = "Text colour", disable = NotTiny,
        default = { DEFAULTS.color.r, DEFAULTS.color.g, DEFAULTS.color.b, 1 },
        getFunction = function() return sv.color.r, sv.color.g, sv.color.b, 1 end,
        setFunction = function(r, g, b)
            sv.color.r, sv.color.g, sv.color.b = r, g, b
            Changed()
        end,
    })

    Section("Hide more")
    Checkbox("hidePopups", "Hide quest pop-ups", "Hides the new quest and objective messages in the middle of the screen, and their sounds. Quest complete still shows.")
    Checkbox("hidePursuits", "Hide pinned pursuits", "Also hides pinned Golden Pursuits, Tamriel Tomes tasks and achievements.")

    -- These two change the game's own settings, so they stay as you set them.
    local COMPASS = {
        { name = "Off", data = COMPASS_ACTIVE_QUESTS_CHOICE_OFF },
        { name = "Focused quest", data = COMPASS_ACTIVE_QUESTS_CHOICE_FOCUSED },
        { name = "All quests", data = COMPASS_ACTIVE_QUESTS_CHOICE_ON },
    }
    panel:AddSetting({
        type = LHAS.ST_DROPDOWN, label = "Compass: my quests", items = COMPASS,
        tooltip = "Changes the game's own compass setting. It stays changed if you remove this add-on.",
        getFunction = function()
            return NameOf(COMPASS, tonumber(GetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_ACTIVE_QUESTS)))
        end,
        setFunction = function(_, name)
            local choice = DataOf(COMPASS, name)
            if choice then SetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_ACTIVE_QUESTS, tostring(choice)) end
        end,
    })
    panel:AddSetting({
        type = LHAS.ST_CHECKBOX, label = "Compass: quest givers",
        tooltip = "Changes the game's own compass setting. It stays changed if you remove this add-on.",
        getFunction = function() return GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_COMPASS_QUEST_GIVERS) end,
        setFunction = function(value)
            if value ~= nil then SetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_QUEST_GIVERS, tostring(value)) end
        end,
    })
end

-- /tinyquests            steps through hidden, tiny, normal
-- /tinyquests hidden     goes straight to one
local function SlashCommand(argument)
    argument = zo_strlower(argument or ""):gsub("%s", "")
    local wanted
    for i, item in ipairs(MODES) do
        if argument == item.data then
            wanted = item
        elseif argument == "" and item.data == sv.mode then
            wanted = MODES[i % #MODES + 1]
        end
    end
    if not wanted then
        d("Tiny Quests: use /tinyquests hidden, tiny or normal")
        return
    end
    SetMode(wanted.data)
    d("Tiny Quests: " .. wanted.name)
end

----------------------------------------------------------------------
-- Start-up
----------------------------------------------------------------------

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide("TinyQuestsSV", 1, nil, DEFAULTS)

    line = CreateLine("TinyQuestsLine")
    preview = CreateLine("TinyQuestsPreview")
    preview:SetDrawTier(DT_HIGH)

    lineFragment = ZO_HUDFadeSceneFragment:New(line, 0, 0)
    lineFragment:SetHiddenForReason(REASON, true, 0, 0)
    HUD_SCENE:AddFragment(lineFragment)
    HUD_UI_SCENE:AddFragment(lineFragment)

    CreateSettings()
    if not LibHarvensAddonSettings then
        -- Say why there is no settings menu, once chat is ready.
        EVENT_MANAGER:RegisterForEvent(NAME .. "NoMenu", EVENT_PLAYER_ACTIVATED, function()
            EVENT_MANAGER:UnregisterForEvent(NAME .. "NoMenu", EVENT_PLAYER_ACTIVATED)
            d("Tiny Quests: install LibVotans to get the settings menu. Until then, use /tinyquests hidden, tiny or normal")
        end)
    end
    SLASH_COMMANDS["/tinyquests"] = SlashCommand

    for _, event in ipairs({
        EVENT_PLAYER_ACTIVATED, EVENT_PLAYER_COMBAT_STATE, EVENT_TRACKING_UPDATE, EVENT_SCREEN_RESIZED,
        EVENT_QUEST_ADDED, EVENT_QUEST_REMOVED, EVENT_QUEST_ADVANCED, EVENT_QUEST_LIST_UPDATED,
        EVENT_QUEST_CONDITION_COUNTER_CHANGED, EVENT_QUEST_CONDITION_OVERRIDE_TEXT_CHANGED,
        EVENT_QUEST_TIMER_UPDATED,
        EVENT_ZONE_STORY_ACTIVITY_TRACKED, EVENT_ZONE_STORY_ACTIVITY_UNTRACKED, EVENT_ZONE_STORY_ACTIVITY_TRACKING_INIT,
    }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, QueueApply)
    end
    FOCUSED_QUEST_TRACKER:RegisterCallback("QuestTrackerAssistStateChanged", QueueApply)

    Apply() -- hide straight away, so the tracker doesn't flash up at login
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
