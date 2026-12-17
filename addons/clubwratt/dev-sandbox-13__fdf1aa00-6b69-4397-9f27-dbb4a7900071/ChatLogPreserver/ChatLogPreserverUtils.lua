-- ChatLogPreserverUtils.lua: Pure helpers

local ChatLogPreserverUtils = {}

-- The console does not save a string of 2000 bytes or more, and a saved table holding one fails the whole
-- save: every add-on's saved variables stop reaching the disk until the game restarts. A chat line has no
-- such limit (an add-on can print one of any length), so a longer line is saved in pieces under this.
ChatLogPreserverUtils.MAX_SAVED_STRING_BYTES = 1900

---Cuts text into pieces of at most maxBytes bytes, never inside a UTF-8 character.
---@param text string
---@param maxBytes number
---@return string[]
function ChatLogPreserverUtils.Pieces(text, maxBytes)
    local pieces = {}
    local pos, length = 1, #text
    while length - pos + 1 > maxBytes do
        local stop = pos + maxBytes - 1
        -- A byte of the form 10xxxxxx continues a character: the cut moves back to before the character.
        while stop > pos do
            local following = string.byte(text, stop + 1)
            if following < 128 or following >= 192 then
                break
            end
            stop = stop - 1
        end
        pieces[#pieces + 1] = string.sub(text, pos, stop)
        pos = stop + 1
    end
    pieces[#pieces + 1] = string.sub(text, pos)
    return pieces
end

---The history entry for a chat line: the line as one string, or in pieces when it is too long to save, with
---what the game's chat history builds a row's links and actions from (ZO_ChatMenu_Gamepad:AddMessage).
---`raw` says the game gave the line its raw text; the text itself is not saved, since the saved line holds
---the same links (see ReplayValues). Every entry saved from 0.0.5 has `raw`, so an entry without it is one
---saved by 0.0.4 or earlier.
---@param message string
---@param category number
---@param targetChannel number|nil the channel of an incoming whisper, from the router
---@param fromDisplayName string|nil the sender's account name
---@param hasRaw boolean
---@param colorHex string|nil the line's own colour (the kill feed's), as ZO_ColorDef:ToARGBHex gives it
---@return ChatLogPreserverSavedMessage
function ChatLogPreserverUtils.SavedEntry(message, category, targetChannel, fromDisplayName, hasRaw, colorHex)
    local maxBytes = ChatLogPreserverUtils.MAX_SAVED_STRING_BYTES
    local entry = { category = category, raw = hasRaw }
    if #message <= maxBytes then
        entry.message = message
    else
        entry.parts = ChatLogPreserverUtils.Pieces(message, maxBytes)
    end
    if type(targetChannel) == "number" then
        entry.to = targetChannel
    end
    -- An account name is a few bytes; a longer text there came from an add-on and is left out whole.
    if type(fromDisplayName) == "string" and fromDisplayName ~= "" and #fromDisplayName <= maxBytes then
        entry.from = fromDisplayName
    end
    if type(colorHex) == "string" and #colorHex <= maxBytes then
        entry.color = colorHex
    end
    return entry
end

-- The categories of a player's chat line: those the game gives the channels players speak in
-- (MultiLevelEventToCategoryMappings of EVENT_CHAT_MESSAGE_CHANNEL, ingame/chatsystem/chatdata.lua:85-121),
-- without the system channel's and the monsters'. A row's links come only from the raw text the game hands
-- a channel's line. A line saved by 0.0.4 or earlier did not say whether it had raw text, so its category
-- decides: a player's line gets its links back, and a system or add-on line stays plain text.
local PLAYER_CATEGORIES = {
    [CHAT_CATEGORY_SAY] = true,
    [CHAT_CATEGORY_YELL] = true,
    [CHAT_CATEGORY_WHISPER_INCOMING] = true,
    [CHAT_CATEGORY_WHISPER_OUTGOING] = true,
    [CHAT_CATEGORY_ZONE] = true,
    [CHAT_CATEGORY_PARTY] = true,
    [CHAT_CATEGORY_EMOTE] = true,
    [CHAT_CATEGORY_GUILD_1] = true,
    [CHAT_CATEGORY_GUILD_2] = true,
    [CHAT_CATEGORY_GUILD_3] = true,
    [CHAT_CATEGORY_GUILD_4] = true,
    [CHAT_CATEGORY_GUILD_5] = true,
    [CHAT_CATEGORY_OFFICER_1] = true,
    [CHAT_CATEGORY_OFFICER_2] = true,
    [CHAT_CATEGORY_OFFICER_3] = true,
    [CHAT_CATEGORY_OFFICER_4] = true,
    [CHAT_CATEGORY_OFFICER_5] = true,
    [CHAT_CATEGORY_ZONE_ENGLISH] = true,
    [CHAT_CATEGORY_ZONE_FRENCH] = true,
    [CHAT_CATEGORY_ZONE_GERMAN] = true,
    [CHAT_CATEGORY_ZONE_JAPANESE] = true,
    [CHAT_CATEGORY_ZONE_RUSSIAN] = true,
    [CHAT_CATEGORY_ZONE_SPANISH] = true,
    [CHAT_CATEGORY_ZONE_CHINESE_S] = true,
}

---Whether an entry was saved by 0.0.4 or earlier, which kept only the line and its category.
---@param entry ChatLogPreserverSavedMessage
---@return boolean
function ChatLogPreserverUtils.IsSavedBefore(entry)
    return entry.raw == nil
end

---What a saved line hands the game's chat again, in the order of the router's "FormattedChatMessage":
---the line, its category, the whisper's channel, the sender's account name, the text links are read from,
---and the colour as hex. The saved line stands in for the raw text: the history reads links from it only
---(ZO_ExtractLinksFromText with ZO_VALID_LINK_TYPES_CHAT, chatmenu_gamepad.lua:248-251), and the links the
---formatted line adds, the channel's and the sender's, are of types that list leaves out
---(zo_linkhandler.lua:22-32), so both texts give the same links.
---@param entry ChatLogPreserverSavedMessage
---@return string message, number category, number|nil targetChannel, string|nil fromDisplayName, string|nil rawText, string|nil colorHex
function ChatLogPreserverUtils.ReplayValues(entry)
    local message = ChatLogPreserverUtils.MessageOf(entry)
    local hasRaw = entry.raw
    if hasRaw == nil then
        hasRaw = PLAYER_CATEGORIES[entry.category] == true
    end
    return message, entry.category, entry.to, entry.from, hasRaw and message or nil, entry.color
end

---The chat line a history entry holds, whole.
---@param entry ChatLogPreserverSavedMessage
---@return string
function ChatLogPreserverUtils.MessageOf(entry)
    if entry.parts then
        return table.concat(entry.parts)
    end
    return entry.message
end

---What the console log says of a line that had to be saved in pieces: its size, its links and how it
---begins, with the markup taken out so the add-on that printed it can be read off.
---@param message string
---@param pieces number
---@return string
function ChatLogPreserverUtils.LongLineNote(message, pieces)
    local _, links = string.gsub(message, "|H", "")
    local plain = string.gsub(message, "|H.-|h(.-)|h", "%1")
    plain = string.gsub(plain, "|t.-|t", "")
    plain = string.gsub(plain, "|c%x%x%x%x%x%x", "")
    plain = string.gsub(plain, "|r", "")
    return string.format("long chat line: %d bytes, %d links, saved in %d pieces; it begins: %s",
        #message, links, pieces, ChatLogPreserverUtils.Pieces(plain, 120)[1])
end

-- How many lines the game's chat holds, so how many of a longer history are worth printing again: its chat
-- window keeps 200 (maxHistoryLines of ZO_ChatBufferLinkTemplate, sharedchatsystem.xml) and its gamepad chat
-- menu 200 (ZO_CHAT_MENU_GAMEPAD_LOG_MAX_SIZE). The whole history stays in the saved log.
ChatLogPreserverUtils.GAME_CHAT_LINES = 200

---The newest `count` entries of a history, oldest first, as a list of its own.
---@param history ChatLogPreserverSavedMessage[]|nil
---@param count number
---@return ChatLogPreserverSavedMessage[]
function ChatLogPreserverUtils.Newest(history, count)
    local newest = {}
    if not history then
        return newest
    end
    for i = math.max(1, #history - count + 1), #history do
        newest[#newest + 1] = history[i]
    end
    return newest
end

---@param history ChatLogPreserverSavedMessage[]|nil
---@param maxLines number|nil
---@param newestFirst boolean|nil
---@return string
function ChatLogPreserverUtils.BuildHistoryText(history, maxLines, newestFirst)
    if not history or #history == 0 then
        return "No saved chat history."
    end

    local totalLines = #history
    local startIndex = 1
    if maxLines and maxLines > 0 and totalLines > maxLines then
        startIndex = totalLines - maxLines + 1
    end

    local lines = {}
    if newestFirst then
        for i = totalLines, startIndex, -1 do
            lines[#lines + 1] = ChatLogPreserverUtils.MessageOf(history[i])
        end
    else
        for i = startIndex, totalLines do
            lines[#lines + 1] = ChatLogPreserverUtils.MessageOf(history[i])
        end
    end

    return table.concat(lines, "\n")
end

---@param history ChatLogPreserverSavedMessage[]|nil
---@param maxEntries number
function ChatLogPreserverUtils.TrimHistory(history, maxEntries)
    if not history or maxEntries == nil or maxEntries <= 0 then
        return
    end

    local extra = #history - maxEntries
    if extra <= 0 then
        return
    end

    for _ = 1, extra do
        table.remove(history, 1)
    end
end

ChatLogPreserver.Utils = ChatLogPreserverUtils
