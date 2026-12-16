-- ZenModeChatChannelActions.lua: Which channels the chat on the HUD takes.
--
-- The game keeps, per chat tab, which channels the tab takes, and a PC player ticks them in the chat's options
-- dialog (ingame/chatsystem/chatoptions.lua). The gamepad UI has no such screen, so the settings page offers the
-- same ticks for the tab the HUD chat is showing, written by the game's own
-- SharedChatContainer:SetWindowFilterEnabled (sharedchatsystem.lua:857).
--
-- This add-on saves none of it. The ticks are the game's: they hold with the UI hidden or not, and they stay when
-- the add-on is gone. The chat menu's log is fed apart from the tabs (chatmenu_gamepad.lua:100) and keeps every
-- channel.

local ZenModeChatChannelActions = {}

local Utils = ZenMode.ChatUtils

-- Asked about by name at load: a console keeps some functions from add-ons, and touching one raises.
local CHANNEL_FUNCTIONS = {
    "IsChatSystemAvailableForCurrentPlatform", "IsChatContainerTabCategoryEnabled", "SetChatContainerTabCategoryEnabled",
    "IsChannelCategoryCommunicationRestricted", "GetGuildId", "GetGuildName",
}

-- The order of the rows, as in the game's dialog (CHANNEL_ORDERING_WEIGHT, chatoptions.lua:35-56). The dialog
-- leaves system messages out; here they are a row, after the rest.
local CHANNEL_ORDER = {
    [CHAT_CATEGORY_SAY] = 10,
    [CHAT_CATEGORY_YELL] = 20,
    [CHAT_CATEGORY_WHISPER_INCOMING] = 30,
    [CHAT_CATEGORY_PARTY] = 40,
    [CHAT_CATEGORY_EMOTE] = 50,
    [CHAT_CATEGORY_ZONE] = 80,
    [CHAT_CATEGORY_ZONE_ENGLISH] = 90,
    [CHAT_CATEGORY_ZONE_FRENCH] = 100,
    [CHAT_CATEGORY_ZONE_GERMAN] = 110,
    [CHAT_CATEGORY_ZONE_JAPANESE] = 120,
    [CHAT_CATEGORY_ZONE_RUSSIAN] = 130,
    [CHAT_CATEGORY_ZONE_SPANISH] = 140,
    [CHAT_CATEGORY_ZONE_CHINESE_S] = 150,
    [CHAT_CATEGORY_SYSTEM] = 1000,
}
-- A channel the table above does not know comes after the ones it does, by its number.
local UNLISTED_ORDER = 200

---One row of the settings page.
---@class ZenModeChatChannel
---@field name string|fun(): string
---@field categories integer[] Ticked together, as the game's dialog does; the first one is the one read
---@field order number
---@field guildIndex integer|nil For a guild's two rows: which of the player's guilds

---@type ZenModeChatChannel[]
local channels = {}
local available = false

---The tab the HUD chat is showing, as the game's filter functions name it.
---@return table|nil container The game's chat container; nil until the game has loaded its chat, at the first arrival in the world
---@return integer|nil tabIndex
local function ShowingTab()
    local container = GAMEPAD_CHAT_SYSTEM.primaryContainer
    if not container then
        return nil, nil
    end
    local windows, showing = container.windows, container.currentBuffer
    for index = 1, #windows do
        if windows[index].buffer == showing then
            return container, index
        end
    end
    return nil, nil
end

---The categories a message can arrive under on this platform: the system's, and those of the channels the game
---formats a message for (ChannelInfo in chatdata.lua, read by the router at chathandlers.lua:45-47). A console
---has no entry for the zone's language channels (chatdata.lua:380), so it gets no row for them.
---@return table<integer, boolean>
local function ReachableCategories()
    local reachable = { [CHAT_CATEGORY_SYSTEM] = true }
    local channelInfo = ZO_ChatSystem_GetChannelInfo()
    local categoryOfChannel = ZO_ChatSystem_GetEventCategoryMappings()[EVENT_CHAT_MESSAGE_CHANNEL]
    for channel, category in pairs(categoryOfChannel) do
        if channelInfo[channel] and channelInfo[channel].format then
            reachable[category] = true
        end
    end
    return reachable
end

---The rows: what the game's dialog offers (ChatOptions:BuildFilterButtons and InitializeGuildFilters,
---chatoptions.lua:157-245), less what the HUD chat never takes or this platform never sends, plus system messages.
local function BuildChannels()
    local whisper = nil
    local reachable = ReachableCategories()
    local firstGuild, lastOfficer = CHAT_CATEGORY_HEADER_GUILDS, CHAT_CATEGORY_HEADER_GUILDS + 2 * MAX_GUILDS - 1
    for category = CHAT_CATEGORY_HEADER_CHANNELS, CHAT_CATEGORY_HEADER_COMBAT - 1 do
        local isGuild = category >= firstGuild and category <= lastOfficer
        if not isGuild and reachable[category] and Utils.IsOnHudChat(category)
            and not IsChannelCategoryCommunicationRestricted(category)
            and GetString("SI_CHATCHANNELCATEGORIES", category) ~= "" then
            if category == CHAT_CATEGORY_WHISPER_INCOMING or category == CHAT_CATEGORY_WHISPER_OUTGOING then
                -- One row for both directions (COMBINED_CHANNELS, chatoptions.lua:6-9).
                if not whisper then
                    whisper = {
                        name = GetString(SI_CHAT_CHANNEL_NAME_WHISPER),
                        categories = {},
                        order = CHANNEL_ORDER[CHAT_CATEGORY_WHISPER_INCOMING],
                    }
                    channels[#channels + 1] = whisper
                end
                whisper.categories[#whisper.categories + 1] = category
            else
                channels[#channels + 1] = {
                    name = GetString("SI_CHATCHANNELCATEGORIES", category),
                    categories = { category },
                    order = CHANNEL_ORDER[category] or (UNLISTED_ORDER + category),
                }
            end
        end
    end
    table.sort(channels, function(left, right)
        return left.order < right.order
    end)

    -- A guild's place among the player's guilds is its channel: the first guild talks on Guild 1 and Officer 1.
    for guildIndex = 1, MAX_GUILDS do
        for _, category in ipairs({ firstGuild + guildIndex - 1, firstGuild + guildIndex - 1 + MAX_GUILDS }) do
            channels[#channels + 1] = {
                name = function()
                    local slot = GetString("SI_CHATCHANNELCATEGORIES", category)
                    local guildName = GetGuildName(GetGuildId(guildIndex))
                    return guildName ~= "" and (slot .. ": " .. guildName) or slot
                end,
                categories = { category },
                order = 0,
                guildIndex = guildIndex,
            }
        end
    end
end

---@return boolean available The game's chat is there for the add-on to read and tick
function ZenModeChatChannelActions.IsAvailable()
    return available
end

local NO_CHANNELS = {}

---@return ZenModeChatChannel[] channels Empty where IsAvailable is false
function ZenModeChatChannelActions.Channels()
    return available and channels or NO_CHANNELS
end

---@param guildIndex integer
---@return boolean
function ZenModeChatChannelActions.HasGuild(guildIndex)
    return GetGuildName(GetGuildId(guildIndex)) ~= ""
end

---Whether the game puts a message of this category on the HUD chat: the two conditions of its own path, the
---tab's tick (SharedChatContainer:AddEventMessageToContainer, sharedchatsystem.lua:881) and never what creatures
---say (ZO_GamepadChatSystem:OnFormattedChatMessage, gamepadchatsystem.lua:396).
---@param category integer
---@return boolean
function ZenModeChatChannelActions.Takes(category)
    if not Utils.IsOnHudChat(category) then
        return false
    end
    local container, tabIndex = ShowingTab()
    if not tabIndex then
        return false
    end
    return IsChatContainerTabCategoryEnabled(container.id, tabIndex, category)
end

---@param channel ZenModeChatChannel
---@return boolean on The tab the HUD chat is showing takes this channel
function ZenModeChatChannelActions.IsChannelOn(channel)
    local container, tabIndex = ShowingTab()
    if not tabIndex then
        return false
    end
    return IsChatContainerTabCategoryEnabled(container.id, tabIndex, channel.categories[1])
end

---@param channel ZenModeChatChannel
---@param on boolean
function ZenModeChatChannelActions.SetChannelOn(channel, on)
    local container, tabIndex = ShowingTab()
    if not tabIndex then
        return
    end
    for index = 1, #channel.categories do
        container:SetWindowFilterEnabled(tabIndex, channel.categories[index], on)
    end
    ZenMode.Log(string.format("chat channel %s (category %d) on tab %d: %s",
        type(channel.name) == "function" and channel.name() or channel.name, channel.categories[1], tabIndex,
        on and "on" or "off"))
end

---@return string|nil missing In words what this client lacks for it; nil where all is there
local function Missing()
    for index = 1, #CHANNEL_FUNCTIONS do
        local name = CHANNEL_FUNCTIONS[index]
        if IsPrivateFunction(name) or IsProtectedFunction(name) then
            return name .. " is closed to add-ons"
        end
    end
    if not IsChatSystemAvailableForCurrentPlatform() then
        return "this platform has no text chat"
    end
    if type(rawget(_G, "GAMEPAD_CHAT_SYSTEM")) ~= "table" then
        return "the game has no GAMEPAD_CHAT_SYSTEM"
    end
    if type(rawget(_G, "ZO_ChatSystem_GetChannelInfo")) ~= "function"
        or type(rawget(_G, "ZO_ChatSystem_GetEventCategoryMappings")) ~= "function" then
        return "the game has no table of its chat channels"
    end
    return nil
end

function ZenModeChatChannelActions.Initialize()
    local missing = Missing()
    if missing then
        ZenMode.Log("chat channels left alone: " .. missing)
        return
    end
    BuildChannels()
    available = true
end

ZenMode.ChatChannelActions = ZenModeChatChannelActions
