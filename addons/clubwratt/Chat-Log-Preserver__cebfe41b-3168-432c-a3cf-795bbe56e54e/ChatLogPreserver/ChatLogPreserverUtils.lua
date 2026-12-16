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

---The history entry for a chat line: the line as one string, or in pieces when it is too long to save.
---@param message string
---@param category number
---@return ChatLogPreserverSavedMessage
function ChatLogPreserverUtils.SavedEntry(message, category)
    if #message <= ChatLogPreserverUtils.MAX_SAVED_STRING_BYTES then
        return { message = message, category = category }
    end
    return {
        parts = ChatLogPreserverUtils.Pieces(message, ChatLogPreserverUtils.MAX_SAVED_STRING_BYTES),
        category = category,
    }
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
