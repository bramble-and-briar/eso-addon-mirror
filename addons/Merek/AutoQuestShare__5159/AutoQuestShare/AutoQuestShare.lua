local ADDON_NAME = "AutoQuestShare"
local PANEL_NAME = "AutoQuestShareSettings"

local defaults = {
    autoShare = true,
    autoAcceptShared = true,
    shareMessages = true,
}

local settings

-- Chat notifications
local function Message(text)
    if CHAT_SYSTEM then
        CHAT_SYSTEM:AddMessage(
            "|c00FF00AutoQuestShare:|r " .. text
        )
    end
end

-- Handle incoming shared quests
local function OnQuestShared(eventCode, questId)

    local questName = GetOfferedQuestShareInfo(questId)

    AcceptSharedQuest(questId)

    if settings.shareMessages then
        Message("Attempting to accept shared quest: " ..
            (questName or tostring(questId)))
    end
end

-- Handle newly accepted quests
local function OnQuestAdded(eventCode, questIndex, questName, objectiveName)

    if GetGroupSize() <= 0 then
        return
    end

    -- Remember the quest name before waiting
    local addedQuestName = questName

    zo_callLater(function()

        if GetGroupSize() <= 0 then
            return
        end

        if not addedQuestName or addedQuestName == "" then
            return
        end

        -- Find the quest again using its name
        local matchingIndex = nil
        local matchCount = 0

        for i = 1, GetNumJournalQuests() do
            if GetJournalQuestName(i) == addedQuestName then
                matchingIndex = i
                matchCount = matchCount + 1
            end
        end

        -- Only continue if exactly one matching quest exists
        if matchCount ~= 1 then
            return
        end

        if GetIsQuestSharable(matchingIndex) then

            ShareQuest(matchingIndex)

            if settings.shareMessages then
                Message("Requested sharing: " .. addedQuestName)
            end

        elseif settings.shareMessages then

            Message("Quest cannot be shared: " .. addedQuestName)

        end

    end, 1000)
end

-- Update event registrations based on current settings
local function UpdateEventRegistrations()

    -- Unregister both events first
    EVENT_MANAGER:UnregisterForEvent(
        ADDON_NAME,
        EVENT_QUEST_ADDED
    )

    EVENT_MANAGER:UnregisterForEvent(
        ADDON_NAME,
        EVENT_QUEST_SHARED
    )

    -- Register quest sharing event only when enabled
    if settings.autoShare then

        EVENT_MANAGER:RegisterForEvent(
            ADDON_NAME,
            EVENT_QUEST_ADDED,
            OnQuestAdded
        )

    end

    -- Register quest acceptance event only when enabled
    if settings.autoAcceptShared then

        EVENT_MANAGER:RegisterForEvent(
            ADDON_NAME,
            EVENT_QUEST_SHARED,
            OnQuestShared
        )

    end
end

-- Create settings menu
local function CreateSettingsMenu()

    local LAM = LibAddonMenu2

    local panelData = {
        type = "panel",
        name = "AutoQuestShare",
        displayName = "AutoQuestShare",
        author = "Merek",
        version = "1.0.2",
        registerForRefresh = true,
        registerForDefaults = true,
    }

    LAM:RegisterAddonPanel(PANEL_NAME, panelData)

    local options = {
        {
            type = "description",
            text = "Automatically share eligible quests with your group.",
        },

        {
            type = "checkbox",
            name = "Automatically share quests",
            tooltip = "Automatically attempt to share newly accepted quests when grouped.",
            getFunc = function()
                return settings.autoShare
            end,
            setFunc = function(value)

                settings.autoShare = value

                UpdateEventRegistrations()

                Message("Automatic sharing " ..
                    (value and "enabled." or "disabled."))
            end,
            default = defaults.autoShare,
        },

        {
            type = "checkbox",
            name = "Automatically accept shared quests",
            tooltip = "Automatically accept quests shared with you by group members.",
            getFunc = function()
                return settings.autoAcceptShared
            end,
            setFunc = function(value)

                settings.autoAcceptShared = value

                UpdateEventRegistrations()

                Message("Automatic quest acceptance " ..
                    (value and "enabled." or "disabled."))
            end,
            default = defaults.autoAcceptShared,
        },

        {
            type = "checkbox",
            name = "Quest sharing notifications",
            tooltip = "Show chat messages when the addon attempts to share or accept quests.",
            getFunc = function()
                return settings.shareMessages
            end,
            setFunc = function(value)
                settings.shareMessages = value
            end,
            default = defaults.shareMessages,
        },
    }

    LAM:RegisterOptionControls(PANEL_NAME, options)
end

-- Initialize addon
local function OnAddonLoaded(eventCode, addonName)

    if addonName ~= ADDON_NAME then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(
        ADDON_NAME,
        EVENT_ADD_ON_LOADED
    )

    settings = ZO_SavedVars:NewAccountWide(
        "AutoQuestShareSavedVariables",
        1,
        nil,
        defaults
    )

    CreateSettingsMenu()

    -- Register only the events required by current settings
    UpdateEventRegistrations()

end

-- Register addon initialization
EVENT_MANAGER:RegisterForEvent(
    ADDON_NAME,
    EVENT_ADD_ON_LOADED,
    OnAddonLoaded
)
