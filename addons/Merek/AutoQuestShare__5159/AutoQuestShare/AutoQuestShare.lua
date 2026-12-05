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

-- Create settings menu
local function CreateSettingsMenu()
    local LAM = LibAddonMenu2

    if not LAM then
        Message("LibAddonMenu not found!")
        return
    end

    local panelData = {
        type = "panel",
        name = "AutoQuestShare",
        displayName = "AutoQuestShare",
        author = "Custom",
        version = "0.4",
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

-- Handle incoming shared quests
local function OnQuestShared(eventCode, questId)

    if not settings.autoAcceptShared then
        return
    end

    local questName = GetOfferedQuestShareInfo(questId)

    AcceptSharedQuest(questId)

    if settings.shareMessages then
        Message("Attempting to accept shared quest: " ..
            (questName or tostring(questId)))
    end
end

-- Handle newly accepted quests
local function OnQuestAdded(eventCode, questIndex)

    if not settings.autoShare then
        return
    end

    if GetGroupSize() <= 0 then
        return
    end

    zo_callLater(function()

        if not settings.autoShare then
            return
        end

        if GetGroupSize() <= 0 then
            return
        end

        if not questIndex
            or questIndex < 1
            or questIndex > GetNumJournalQuests() then
            return
        end

        if GetIsQuestSharable(questIndex) then

            local questName = GetJournalQuestInfo(questIndex)

            ShareQuest(questIndex)

            if settings.shareMessages then
                Message("Requested sharing: " .. questName)
            end

        elseif settings.shareMessages then

            local questName = GetJournalQuestInfo(questIndex)

            Message("Quest cannot be shared: " .. questName)
        end

    end, 1000)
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

    -- Register quest events
    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME,
        EVENT_QUEST_ADDED,
        OnQuestAdded
    )

    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME,
        EVENT_QUEST_SHARED,
        OnQuestShared
    )

end

-- Register addon initialization
EVENT_MANAGER:RegisterForEvent(
    ADDON_NAME,
    EVENT_ADD_ON_LOADED,
    OnAddonLoaded
)
