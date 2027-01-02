-- Fury's Quality of Life - how a line of our own chat looks: names, brackets and guild numbers. The game writes
-- the line; this changes what stands before the words. The colors are the game's own. Used by OwnChat.lua.

local QOL = FurysQualityOfLife
local Style = {}
QOL.ChatStyle = Style

local PLAYER_LINK = "|H(%d):(%a+):([^|:]*)|h(.-)|h"
local CHANNEL_LINK = "(|H%d:channel:[^|]*|h)%[(.-)%](|h)"
local ACCOUNT, CHARACTER = "display", "character"            -- the game's names for a link to a player
local PCHAT_NAMES = { "account", "character", "both", "both" }

local S                                                      -- QOL.SV()
local SHORT = { [CHAT_CHANNEL_SAY] = "", [CHAT_CHANNEL_YELL] = "", [CHAT_CHANNEL_PARTY] = "", [CHAT_CHANNEL_ZONE] = "",
    [CHAT_CHANNEL_WHISPER] = "", [CHAT_CHANNEL_WHISPER_SENT] = "-> " }

-- The guild number a channel stands for, and whether it is officer chat.
local function GuildSlot(channel)
    if channel >= CHAT_CHANNEL_GUILD_1 and channel <= CHAT_CHANNEL_GUILD_5 then
        return channel - CHAT_CHANNEL_GUILD_1 + 1
    end
    if channel >= CHAT_CHANNEL_OFFICER_1 and channel <= CHAT_CHANNEL_OFFICER_5 then
        return channel - CHAT_CHANNEL_OFFICER_1 + 1, true
    end
end

-- The character a guild member is on, or was last.
local function GuildCharacter(guild, account)
    local member = GetGuildMemberIndexFromDisplayName(guild, account)
    if not member then return end
    local has, name = GetGuildMemberCharacterInfo(guild, member)
    return has and name or nil
end

-- Which name to show and what a click on it means; nothing = as the game has it.
local function NameOf(channel, from, account)
    local slot = GuildSlot(channel)
    local isAccount = string.sub(from, 1, 1) == "@"
    if isAccount then account = from end
    local character = not isAccount and from or nil
    local wanted = S.chatNames
    if slot then
        local guild = GetGuildId(slot)
        local kept = S.chatLook and S.chatLook.guildNames
        wanted = kept and kept[guild] or "game"
        if wanted == "character" or wanted == "both" then character = GuildCharacter(guild, account) end
    end
    if wanted == "game" or account == "" then return end
    if wanted == "account" then return account, ACCOUNT, string.sub(account, 2) end
    if not character or character == "" then return end
    local shown = zo_strformat(SI_UNIT_NAME, character)
    if wanted == "both" then return shown .. account, ACCOUNT, string.sub(account, 2) end
    return shown, CHARACTER, character
end

-- The player's name in what stands before the words, as a link; with the text that comes with it.
local function PlayerLink(head, channel, from, account)
    local link
    head = string.gsub(head, PLAYER_LINK, function(style, kind, id, shown)
        if link or (kind ~= ACCOUNT and kind ~= CHARACTER) then return end
        local bare = string.match(shown, "^%[(.*)%]$")
        local name, newKind, newId = NameOf(channel, from, account)
        shown, kind, id = name or bare or shown, newKind or kind, newId or id
        if bare and S.chatBrackets then shown = "[" .. shown .. "]" end
        link = string.format("|H%s:%s:%s|h%s|h", style, kind, id, shown)
        return link
    end)
    return head, link
end

local function GuildTag(head, channel)
    local slot, officer = GuildSlot(channel)
    if not slot then return head end
    local tags = S.chatLook and S.chatLook[officer and "officerTags" or "guildTags"]
    local tag = tags and tags[GetGuildId(slot)]
    return (string.gsub(head, CHANNEL_LINK, function(front, name, back)
        if tag and tag ~= "" then name = tag end
        if S.chatGuildNumbers then name = slot .. "-" .. name end
        return front .. "[" .. name .. "]" .. back
    end, 1))
end

-- The game's finished line, which ends with the words, in the look you picked.
function Style.Line(line, words, channel, from, account)
    if words == "" or string.sub(line, -#words) ~= words then return line end
    local head, link = PlayerLink(string.sub(line, 1, -#words - 1), channel, from, account or "")
    head = GuildTag(head, channel)
    if S.chatShort and link and SHORT[channel] then head = SHORT[channel] .. link .. ": " end
    return head .. words
end

-- The game's own color of each channel
local function Shift(hex, by)
    local parts = {}
    for i = 1, 5, 2 do
        local value = tonumber(string.sub(hex, i, i + 1), 16) + by * 255
        parts[#parts + 1] = string.format("%02x", zo_clamp(zo_floor(value), 0, 255))
    end
    return table.concat(parts)
end

local CHANNELS = {
    [CHAT_CATEGORY_SAY] = CHAT_CHANNEL_SAY, [CHAT_CATEGORY_YELL] = CHAT_CHANNEL_YELL,
    [CHAT_CATEGORY_PARTY] = CHAT_CHANNEL_PARTY, [CHAT_CATEGORY_EMOTE] = CHAT_CHANNEL_EMOTE,
    [CHAT_CATEGORY_WHISPER_INCOMING] = CHAT_CHANNEL_WHISPER, [CHAT_CATEGORY_WHISPER_OUTGOING] = CHAT_CHANNEL_WHISPER_SENT,
    [CHAT_CATEGORY_SYSTEM] = CHAT_CHANNEL_SYSTEM, [CHAT_CATEGORY_ZONE] = CHAT_CHANNEL_ZONE,
    [CHAT_CATEGORY_ZONE_ENGLISH] = CHAT_CHANNEL_ZONE_LANGUAGE_1, [CHAT_CATEGORY_ZONE_FRENCH] = CHAT_CHANNEL_ZONE_LANGUAGE_2,
    [CHAT_CATEGORY_ZONE_GERMAN] = CHAT_CHANNEL_ZONE_LANGUAGE_3, [CHAT_CATEGORY_ZONE_JAPANESE] = CHAT_CHANNEL_ZONE_LANGUAGE_4,
    [CHAT_CATEGORY_ZONE_RUSSIAN] = CHAT_CHANNEL_ZONE_LANGUAGE_5, [CHAT_CATEGORY_ZONE_SPANISH] = CHAT_CHANNEL_ZONE_LANGUAGE_6,
    [CHAT_CATEGORY_ZONE_CHINESE_S] = CHAT_CHANNEL_ZONE_LANGUAGE_7,
    [CHAT_CATEGORY_GUILD_1] = CHAT_CHANNEL_GUILD_1, [CHAT_CATEGORY_GUILD_2] = CHAT_CHANNEL_GUILD_2,
    [CHAT_CATEGORY_GUILD_3] = CHAT_CHANNEL_GUILD_3, [CHAT_CATEGORY_GUILD_4] = CHAT_CHANNEL_GUILD_4,
    [CHAT_CATEGORY_GUILD_5] = CHAT_CHANNEL_GUILD_5,
    [CHAT_CATEGORY_OFFICER_1] = CHAT_CHANNEL_OFFICER_1, [CHAT_CATEGORY_OFFICER_2] = CHAT_CHANNEL_OFFICER_2,
    [CHAT_CATEGORY_OFFICER_3] = CHAT_CHANNEL_OFFICER_3, [CHAT_CATEGORY_OFFICER_4] = CHAT_CHANNEL_OFFICER_4,
    [CHAT_CATEGORY_OFFICER_5] = CHAT_CHANNEL_OFFICER_5,
    [CHAT_CATEGORY_MONSTER_SAY] = CHAT_CHANNEL_MONSTER_SAY, [CHAT_CATEGORY_MONSTER_YELL] = CHAT_CHANNEL_MONSTER_YELL,
    [CHAT_CATEGORY_MONSTER_WHISPER] = CHAT_CHANNEL_MONSTER_WHISPER, [CHAT_CATEGORY_MONSTER_EMOTE] = CHAT_CHANNEL_MONSTER_EMOTE,
}
QOL.chatColorChoices, QOL.chatColorValues = {}, {}          -- the drop-down list, filled in place

local function ColorOf(category)
    return ZO_ColorDef:New(GetChatCategoryColor(category))
end

-- "Officer chat (nUber)"; nil for a guild you don't have.
local function ChannelName(category)
    local name, slot = GetString("SI_CHATCHANNELCATEGORIES", category), GuildSlot(CHANNELS[category])
    if not slot then return name end
    if slot > GetNumGuilds() then return end
    return string.format("%s (%s)", name, GetGuildName(GetGuildId(slot)))
end

function QOL.FillChatColorChoices()
    local list = {}
    for category in pairs(CHANNELS) do
        local name = ChannelName(category)
        if name then list[#list + 1] = { name = name, category = category } end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    ZO_ClearNumericallyIndexedTable(QOL.chatColorChoices)
    ZO_ClearNumericallyIndexedTable(QOL.chatColorValues)
    for i, entry in ipairs(list) do
        QOL.chatColorChoices[i] = ColorOf(entry.category):Colorize(entry.name)
        QOL.chatColorValues[i] = entry.category
    end
end

-- The game's own color picker for one channel; Done runs once a color is picked.
function QOL.PickChatColor(category, Done)
    SYSTEMS:GetObject("colorPicker"):Show(function(r, g, b)
        SetChatCategoryColor(category, r, g, b)
        -- for the characters pChat's colors still have to reach
        local colors = S.chatLook and S.chatLook.colors
        if colors then colors[CHANNELS[category]] = ZO_ColorDef:New(r, g, b):ToHex() end
        QOL.FillChatColorChoices()
        Done()
    end, ColorOf(category):UnpackRGB())
end

-- What came over from pChat, taken out of chatLook.later so it happens once
-- pChat numbers its colors 2 x channel = name, + 1 = words, and lets one channel stand for others of its kind.
local function Colors(later)
    local function Source(channel)
        local slot, officer = GuildSlot(channel)
        if slot and later.allGuildsSameColour then
            return officer and CHAT_CHANNEL_OFFICER_1 or CHAT_CHANNEL_GUILD_1
        end
        if later.allZonesSameColour and channel >= CHAT_CHANNEL_ZONE_LANGUAGE_1 then
            return CHAT_CHANNEL_ZONE
        end
        if later.allNPCSameColour and channel >= CHAT_CHANNEL_MONSTER_SAY and channel <= CHAT_CHANNEL_MONSTER_EMOTE then
            return CHAT_CHANNEL_MONSTER_SAY
        end
        return channel
    end
    -- it shows the words a little lighter than the color it saves
    local step = (later.diffforESOcolors or 40) / 10
    local lighter = step / (100 - (later.diffChatColorsLightenValue or 30))
    local colors = {}
    for number in pairs(later.colours) do
        if type(number) == "number" and number % 2 == 0 then
            local source = Source(number / 2)
            local name = string.match(later.colours[2 * source] or "", "^|c(%x%x%x%x%x%x)$")
            local text = string.match(later.colours[2 * source + 1] or "", "^|c(%x%x%x%x%x%x)$")
            if later.oneColour then
                colors[number / 2] = name
            elseif text then
                colors[number / 2] = Shift(text, lighter)
            end
        end
    end
    return colors
end

local function TakeNames(later, look)
    look.guildNames = {}
    for guild, number in pairs(later.formatguild or {}) do look.guildNames[guild] = PCHAT_NAMES[number] end
    look.guildTags, look.officerTags = later.guildTags, later.officertag
    S.chatNames = PCHAT_NAMES[later.geoChannelsFormat] or "account"
    S.chatBrackets = not later.disableBrackets
    S.chatGuildNumbers = later.showGuildNumbers == true
    S.chatShort = later.delzonetags == true
end

function Style.TakeOver()
    local look = S.chatLook
    local later = look and look.later
    if not later or not later.colours then return end
    TakeNames(later, look)
    if not later.useESOcolors then look.colors = Colors(later) end
    for _, key in ipairs({ "colours", "useESOcolors", "oneColour", "allGuildsSameColour", "allZonesSameColour",
        "allNPCSameColour", "timestampcolorislcol", "formatguild", "groupNames", "geoChannelsFormat", "disableBrackets",
        "delzonetags", "showGuildNumbers", "guildTags", "officertag", "diffforESOcolors",
        "diffChatColorsDarkenValue", "diffChatColorsLightenValue" }) do
        later[key] = nil
    end
end

-- pChat's colors go into the game's own settings, which every character has for itself: once for each. After that the
-- game's settings are the only ones.
function Style.Paint()
    local look = S.chatLook
    if not look or not look.colors then return end
    look.painted = look.painted or {}
    local character = GetCurrentCharacterId()
    if look.painted[character] then return end
    look.painted[character] = true
    for category, channel in pairs(CHANNELS) do
        local color = look.colors[channel]
        if color then SetChatCategoryColor(category, ZO_ColorDef:New(color):UnpackRGB()) end
    end
    QOL.FillChatColorChoices()
end

function Style.Init()
    S = QOL.SV()
    Style.TakeOver()
end
