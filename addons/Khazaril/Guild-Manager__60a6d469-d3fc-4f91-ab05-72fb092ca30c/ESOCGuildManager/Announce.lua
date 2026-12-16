-- Guild Manager: telling the guild. Every member sees these without any add-on.
-- Message of the Day: Guild Manager owns only lines that start with its own labels ("Raffle:"),
-- and leaves everything else the officers wrote alone.
-- Guild chat: add-ons can't send chat by themselves, so the button opens guild chat with the
-- message already typed, and the officer presses send.

local GM = ESOC_GuildManager
local Announce = {}
GM.Announce = Announce

local CHAT_LIMIT = 350
local MOTD_FALLBACK_LIMIT = 1000

function Announce.MotdLimit()
    local limit = rawget(_G, "MAX_GUILD_MOTD_LENGTH")
    return type(limit) == "number" and limit > 0 and limit or MOTD_FALLBACK_LIMIT
end

-- The Message of the Day with every line starting with 'label' replaced by 'line' (or removed if line is nil).
function Announce.WithLine(motd, label, line)
    local lines, placed = {}, false
    local lowerLabel = string.lower(label)
    for text in string.gmatch((motd or "") .. "\n", "(.-)\n") do
        local mine = string.sub(string.lower(text), 1, #lowerLabel) == lowerLabel
        if mine then
            if line and not placed then lines[#lines + 1] = line placed = true end
        else
            lines[#lines + 1] = text
        end
    end
    while #lines > 0 and lines[#lines] == "" do lines[#lines] = nil end
    if line and not placed then lines[#lines + 1] = line end
    return table.concat(lines, "\n")
end

-- Writes one line into the Message of the Day. Returns ok, message.
function Announce.SetMotdLine(guildId, label, line)
    if not GM.Can(guildId, GUILD_PERMISSION_SET_MOTD) then
        return false, "your rank can't edit the Message of the Day. Ask an officer who can to add: " .. (line or "")
    end
    local text = Announce.WithLine(GM.Safe(GetGuildMotD, guildId) or "", label, line)
    if #text > Announce.MotdLimit() then
        return false, "the Message of the Day would be too long (" .. #text .. " of " .. Announce.MotdLimit()
            .. " letters). Shorten the rest of it first."
    end
    if not pcall(SetGuildMotD, guildId, text) then
        return false, "the game wouldn't change the Message of the Day"
    end
    return true, "Message of the Day updated."
end

-- Opens guild chat for this guild with the text typed in. The officer presses send.
-- On Xbox the game can refuse to open chat for an add-on (it errors when chat takes focus).
-- Then the text is put into guild chat without opening it, and the officer opens chat
-- themselves: the game keeps the text and the channel, so it's ready to send.
local function chatSystem()
    local get = rawget(_G, "ZO_GetChatSystem")
    local system = type(get) == "function" and GM.Safe(get) or nil
    return system or rawget(_G, "CHAT_SYSTEM")
end

local function isOpen(system)
    if not system then return false end
    local ok, open = pcall(function() return system:IsTextEntryOpen() end)
    return ok and open and true or false
end

-- Puts the text into chat on this channel without opening it. Returns ok, error.
function Announce.Prefill(channel, text)
    local system = chatSystem()
    if not system then return false, "no chat system" end
    return pcall(function()
        system:SetChannel(channel)
        system.textEntry:SetText(text)
    end)
end

function Announce.Chat(guildId, text)
    text = tostring(text or "")
    if text == "" then return false, "there's nothing to post." end
    if #text > CHAT_LIMIT then text = string.sub(text, 1, CHAT_LIMIT - 3) .. "..." end
    local channel = GM.ChatChannel(guildId)
    if not channel then return false, "couldn't find this guild's chat." end
    if IsChatSystemAvailableForCurrentPlatform and not GM.Safe(IsChatSystemAvailableForCurrentPlatform) then
        return false, "chat is turned off on this console."
    end
    pcall(function() SCENE_MANAGER:ShowBaseScene() end)
    zo_callLater(function()
        local ok, err = pcall(StartChatInput, text, channel)
        if ok and isOpen(chatSystem()) then return end
        local g = GM.Guild(guildId)
        GM.Log(g, "Chat didn't open by itself" .. (err and (": " .. tostring(err)) or "") .. ".")
        local filled, fillErr = Announce.Prefill(channel, text)
        if filled then
            GM.Alert("your message is waiting in guild chat. Open chat and press send.")
        else
            GM.Log(g, "Couldn't put the message in chat: " .. tostring(fillErr))
            GM.Alert("couldn't open guild chat. The reason is on the Log tab.")
        end
    end, 600)
    return true
end
