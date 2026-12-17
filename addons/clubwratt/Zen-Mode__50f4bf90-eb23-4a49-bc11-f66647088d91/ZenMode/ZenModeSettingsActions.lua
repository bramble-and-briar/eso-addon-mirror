-- ZenModeSettingsActions.lua: Gamepad-friendly settings page via
-- LibHarvensAddonSettings.

local ZenModeSettingsActions = {}

local HIDE_METHOD_ITEMS = {
    { name = "Fade it out", data = "fade" },
    { name = "Stop drawing it", data = "engine" },
}

-- The quest markers floating over targets in the world: one row per kind the game sets apart (MarkerUtils).
local MARKER_ROWS = {
    {
        setting = "showActiveQuestMarkers",
        label = "Show the active quest's markers",
        tooltip = "On: while the UI is hidden, the markers over the targets of the quest you follow still show, as with the UI up. Off: they go with the UI and come back with it.",
    },
    {
        setting = "showOtherQuestMarkers",
        label = "Show other quests' markers",
        tooltip = "On: while the UI is hidden, the markers over the targets of every other quest you have accepted still show, as with the UI up. Off: they go with the UI and come back with it.",
    },
    {
        setting = "showQuestGiverMarkers",
        label = "Show quest givers' markers",
        tooltip = "On: while the UI is hidden, the markers over those who offer you a quest still show, as with the UI up. Off: they go with the UI and come back with it.",
    },
    {
        setting = "showRepeatableQuestMarkers",
        label = "Show repeatable quests' markers",
        tooltip = "On: daily and other repeatable quests keep their markers while the UI is hidden, by the rows above. Off: theirs go with the UI, whichever quest they belong to.",
    },
    {
        setting = "showZoneStoryMarkers",
        label = "Show zone story markers",
        tooltip = "On: the zone's story quests keep their markers while the UI is hidden, by the rows above. Off: theirs go with the UI, whichever quest they belong to.",
    },
    {
        setting = "showDoorMarkers",
        label = "Show markers on doors",
        tooltip = "On: the markers on doors and passages that lead to a quest's target still show while the UI is hidden, for the quests the game's Compass Active Quests option gives them. Off: they go with the UI.",
    },
}

---@return ZenModeSavedVars
local function GetSettings()
    return ZenMode.state.savedVars
end

function ZenModeSettingsActions.Initialize()
    local LAS = _G["LibHarvensAddonSettings"]
    if not LAS or not LAS.AddAddon then
        return
    end

    local panel = LAS:AddAddon(ZenMode.title)
    panel.author = "clubwratt"
    panel.version = "v" .. tostring(ZenMode.version)

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Hide the UI",
        tooltip = "On: the whole UI is hidden while you play, and comes back for menus, dialogs, wheels, requests and death. Everything still works while it is hidden. The wheel entry Zen Mode (LibRadialMenu) flips this same switch.",
        getFunction = function()
            return GetSettings().enabled
        end,
        setFunction = function(value)
            ZenMode.VisibilityActions.SetEnabled(value)
        end,
    })

    panel:AddSetting({
        type = LAS.ST_DROPDOWN,
        label = "How the UI is hidden",
        tooltip = "Fade it out: the UI is made see-through, so the game keeps running it and X still interacts. Stop drawing it: the call the game's own Screenshot Mode makes; with it X has only jumped.",
        items = HIDE_METHOD_ITEMS,
        getFunction = function()
            for _, item in ipairs(HIDE_METHOD_ITEMS) do
                if item.data == GetSettings().hideMethod then
                    return item.name
                end
            end
        end,
        setFunction = function(_, _, item)
            -- The library also reports the one already shown.
            if item.data ~= GetSettings().hideMethod then
                ZenMode.VisibilityActions.SetHideMethod(item.data)
            end
        end,
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Show the interact prompt",
        tooltip = "On: while the UI is hidden, the prompt beside the reticle still shows what you are looking at and the button for it: a door, a trader, a node. With Fade it out only.",
        getFunction = function()
            return GetSettings().showInteractPrompt
        end,
        setFunction = function(value)
            GetSettings().showInteractPrompt = value
            ZenMode.VisibilityActions.Update()
        end,
    })

    if ZenMode.state.chat.available then
        panel:AddSetting({
            type = LAS.ST_CHECKBOX,
            label = "Show chat lines",
            tooltip = "On: while the UI is hidden, a new chat message still appears where the chat is, as a line of text with no box around it, and is gone when the UI comes back. Only with chat on the HUD switched on in the game's own options, and with Fade it out. Which channels: the section Chat channels below.",
            getFunction = function()
                return GetSettings().showChat
            end,
            setFunction = function(value)
                GetSettings().showChat = value
                ZenMode.VisibilityActions.Update()
            end,
        })

        panel:AddSetting({
            type = LAS.ST_CHECKBOX,
            label = "Chat lines fade out",
            tooltip = "On: each chat line fades out after the seconds below. Off: a line stays until newer lines push it out or the UI comes back.",
            getFunction = function()
                return GetSettings().chatFade
            end,
            setFunction = function(value)
                GetSettings().chatFade = value
            end,
        })

        panel:AddSetting({
            type = LAS.ST_SLIDER,
            label = "Seconds a chat line stays",
            tooltip = "With Chat lines fade out on: how long a chat line stays before it fades.",
            min = 1,
            max = 60,
            step = 1,
            format = "%d",
            getFunction = function()
                return GetSettings().chatLineSeconds
            end,
            setFunction = function(value)
                GetSettings().chatLineSeconds = value
            end,
            disable = function()
                return not GetSettings().chatFade
            end,
        })
    end

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Hide nameplates",
        tooltip = "On: the names over heads are switched off while the UI is hidden, and come back with it as you have them under Options > Nameplates. The wheel entry Toggle Nameplates (LibRadialMenu) flips this same switch.",
        getFunction = function()
            return GetSettings().hideNameplates
        end,
        setFunction = function(value)
            GetSettings().hideNameplates = value
            ZenMode.VisibilityActions.Update()
        end,
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Hide health bars",
        tooltip = "On: the health bars over heads and the group markers are switched off while the UI is hidden, as in the game's own Screenshot Mode, and come back with it.",
        getFunction = function()
            return GetSettings().hideHealthBars
        end,
        setFunction = function(value)
            GetSettings().hideHealthBars = value
            ZenMode.VisibilityActions.Update()
        end,
    })

    if ZenMode.state.markers.available then
        for _, row in ipairs(MARKER_ROWS) do
            panel:AddSetting({
                type = LAS.ST_CHECKBOX,
                label = row.label,
                tooltip = row.tooltip,
                getFunction = function()
                    return GetSettings()[row.setting]
                end,
                setFunction = function(value)
                    GetSettings()[row.setting] = value
                    ZenMode.VisibilityActions.Update()
                end,
            })
        end
    end

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Show the UI in combat",
        tooltip = "On: the UI comes back when a fight starts. Off: you fight without it.",
        getFunction = function()
            return GetSettings().showInCombat
        end,
        setFunction = function(value)
            GetSettings().showInCombat = value
        end,
    })

    panel:AddSetting({
        type = LAS.ST_SLIDER,
        label = "Seconds the UI stays after combat",
        tooltip = "With Show the UI in combat on: how long the UI stays once the fight is over, so it does not blink between two fights.",
        min = 0,
        max = 15,
        step = 1,
        format = "%d",
        getFunction = function()
            return GetSettings().combatLingerSeconds
        end,
        setFunction = function(value)
            GetSettings().combatLingerSeconds = value
        end,
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Show the UI in PvP areas",
        tooltip = "On: the UI is never hidden in Cyrodiil, Imperial City or a battleground.",
        getFunction = function()
            return GetSettings().showInPvp
        end,
        setFunction = function(value)
            GetSettings().showInPvp = value
        end,
    })

    -- Last: every row after a section's is inside it.
    local Channels = ZenMode.ChatChannelActions
    local channels = Channels.Channels()
    if #channels > 0 then
        panel:AddSetting({
            type = LAS.ST_SECTION,
            label = "Chat channels",
            tooltip = "Which channels the chat on the HUD takes, with the UI hidden or not: each guild's chat and officer chat, zone, say and the rest.",
        })
    end
    for index = 1, #channels do
        local channel = channels[index]
        local guildIndex = channel.guildIndex
        panel:AddSetting({
            type = LAS.ST_CHECKBOX,
            label = channel.name,
            tooltip = "On: the chat on the HUD takes this channel's messages. Off: they no longer appear there, with the UI hidden or not. It is the game's own setting for its chat, so it stays if this add-on is removed. The chat menu's log keeps every channel.",
            getFunction = function()
                return Channels.IsChannelOn(channel)
            end,
            setFunction = function(value)
                Channels.SetChannelOn(channel, value)
            end,
            -- A guild's rows wait for the player to have that many guilds.
            disable = guildIndex and function()
                return not Channels.HasGuild(guildIndex)
            end or nil,
        })
    end
end

ZenMode.SettingsActions = ZenModeSettingsActions
