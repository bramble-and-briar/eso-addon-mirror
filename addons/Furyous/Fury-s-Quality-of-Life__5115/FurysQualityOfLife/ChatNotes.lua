-- Fury's Quality of Life - Chat log. The game's ChatLog.log has the words of your chat, but not the account, the
-- guild names, the names of linked items or any system message. This keeps those, one short text a line, for the
-- Windows side to join by time. The line format is in docs/CODE-NOTES.md: change it there too.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "Notes"
local KEEP_SECONDS = 14 * 24 * 3600
local MOST_LINES = 25000        -- all accounts together; far more would make the saved file unreadable for the game
local TRIM_SLACK = 500          -- past the limit, lines go in steps of this many
local MOST_BYTES = 1500         -- the game cuts a saved text at 1,999 bytes
local GUILDS_AGAIN = 24 * 3600  -- the guild names are noted again after this long

local S                         -- QOL.SV()
local state = "off"             -- "off", "on", or "skip" (this account is left out)
local named = {}                -- links whose name is noted since login

local N = {}
QOL.ChatNotes = N               -- used by ChatNotesEvents.lua

local function Lines()
    S.noteLines = S.noteLines or {}
    return S.noteLines
end

-- The oldest lines go: past 14 days, and past the most there may be.
local function DropOld()
    local lines, count = Lines(), #Lines()
    local oldest, drop = GetTimeStamp() - KEEP_SECONDS, zo_max(count - MOST_LINES, 0)
    while drop < count do
        local time = tonumber(string.match(lines[drop + 1], "^%d+"))
        if time and time >= oldest then break end
        drop = drop + 1
    end
    if drop == 0 then return end
    local kept = {}
    for i = drop + 1, count do kept[#kept + 1] = lines[i] end
    S.noteLines = kept
end

-- Where a long text can be cut without cutting a letter in two.
function N.CutAt(text, most)
    local cut = most or MOST_BYTES
    if #text <= cut then return #text end
    while cut > 1 do
        local byte = string.byte(text, cut + 1)
        if byte < 128 or byte >= 192 then break end
        cut = cut - 1
    end
    return cut
end

local function Write(time, kind, text)
    local lines = Lines()
    while #text > MOST_BYTES do
        local cut = N.CutAt(text)
        lines[#lines + 1] = string.format("%d;%s;%s", time, kind, string.sub(text, 1, cut))
        text, kind = string.sub(text, cut + 1), "+"
    end
    lines[#lines + 1] = string.format("%d;%s;%s", time, kind, text)
    if #lines > MOST_LINES + TRIM_SLACK then DropOld() end
end

-- One line: the kind, then its parts. Only the last part may hold a ";".
function N.Add(kind, ...)
    Write(GetTimeStamp(), kind, table.concat({ ... }, ";"))
end

-- "item:4512:..." out of a link: what the game's log has too, whatever the brackets.
function N.LinkData(link)
    return string.match(link, "|H%d:(.-)|h") or ""
end

function N.ItemName(link)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
end

-- Names of linked things
local NAME_OF = {
    item = function(_, link) return N.ItemName(link) end,
    collectible = function(id) return zo_strformat(SI_UNIT_NAME, GetCollectibleName(id)) end,
    achievement = function(id) return zo_strformat(SI_UNIT_NAME, GetAchievementName(id)) end,
    ability = function(id) return zo_strformat(SI_ABILITY_NAME, GetAbilityName(id)) end,
}

-- The name for a link's data, or nil; with it the kind and the link.
function N.LinkName(data)
    local kind, id = string.match(data, "^(%a+):(%d+)")
    local NameOf = NAME_OF[kind]
    if not NameOf then return end
    local link = string.format("|H1:%s|h|h", data)
    local name = NameOf(tonumber(id), link)
    if name ~= "" then return name, kind, link end
end

local function NoteLink(data)
    if named[data] then return end
    named[data] = true
    local name, kind, link = N.LinkName(data)
    if not name then return end
    local quality = 0
    if kind == "item" then quality = GetItemLinkDisplayQuality(link) end
    N.Add("N", quality, data, name)
end

local function OnChat(_, _, _, text)
    if not zo_plainstrfind(text, "|H") then return end
    for data in string.gmatch(text, "|H%d:(.-)|h") do NoteLink(data) end
end

-- System messages, from the game and from addons. The text before a chat addon dressed it up, when there is one.
local function OnLine(message, category, _, _, rawMessage)
    if category ~= CHAT_CATEGORY_SYSTEM then return end
    local text = rawMessage
    if not text or text == "" then text = message end
    if not text or text == "" then return end
    N.Add("M", QOL.WithoutLineNumbers(text))
end

-- The five guild numbers of the game's log mean other guilds on each account.
local function NoteGuilds()
    local names = {}
    for slot = 1, GetNumGuilds() do names[slot] = GetGuildName(GetGuildId(slot)) end
    local all = GetDisplayName() .. ";" .. table.concat(names, ";")
    local now = GetTimeStamp()
    if S.noteGuilds == all and now - (S.noteGuildsTime or 0) < GUILDS_AGAIN then return end
    S.noteGuilds, S.noteGuildsTime = all, now
    for slot, name in ipairs(names) do N.Add("G", slot, name) end
end

-- When a stretch of play ends. The game saves after this, so the last one stands in noteEnd until the next login.
local function OnLeave()
    S.noteEnd = GetTimeStamp()
end

local function CloseLast()
    if not S.noteEnd then return end
    Write(S.noteEnd, "E", "")
    S.noteEnd = nil
end

local function ListenBasics(on)
    for _, event in ipairs({ EVENT_CHAT_MESSAGE_CHANNEL, EVENT_GUILD_SELF_JOINED_GUILD, EVENT_GUILD_SELF_LEFT_GUILD,
        EVENT_PLAYER_DEACTIVATED }) do
        EVENT_MANAGER:UnregisterForEvent(NAME, event)
    end
    CHAT_ROUTER:UnregisterCallback("FormattedChatMessage", OnLine)
    if state ~= "off" then EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, OnLeave) end
    if not on then return end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CHAT_MESSAGE_CHANNEL, OnChat)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_SELF_JOINED_GUILD, NoteGuilds)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_SELF_LEFT_GUILD, NoteGuilds)
    if S.noteSystem then CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnLine) end
end

local function Wanted()
    if not S.notes then return "off" end
    return S.noteSkip and S.noteSkip[GetDisplayName()] and "skip" or "on"
end

-- An account that is left out gets a line that says so, without its name.
local function Begin()
    CloseLast()
    if state == "on" then
        named = {}
        N.Add("S", GetDisplayName(), GetWorldName(), zo_strformat(SI_UNIT_NAME, GetUnitName("player")))
        NoteGuilds()
    elseif state == "skip" then
        N.Add("X", "")
    end
end

-- Switches
function QOL.RefreshChatNotes()
    local before = state
    state = Wanted()
    if state ~= before then
        if before ~= "off" then S.noteEnd = GetTimeStamp() end
        Begin()
    end
    ListenBasics(state == "on")
    QOL.ListenNoteEvents(state == "on")
    if state == "on" and S.noteGameLog and not IsChatLogEnabled() then SetChatLogEnabled(true) end
end

function QOL.IsAccountLeftOut()
    return S.noteSkip ~= nil and S.noteSkip[GetDisplayName()] == true
end

function QOL.LeaveAccountOut(out)
    S.noteSkip = S.noteSkip or {}
    S.noteSkip[GetDisplayName()] = out or nil
    QOL.RefreshChatNotes()
end

function QOL.InitChatNotes()
    S = QOL.SV()
    if S.noteLines then DropOld() end
    if not S.notes then return end
    -- the names of the player and the guilds are only sure once you are in the world
    EVENT_MANAGER:RegisterForEvent(NAME .. "Start", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Start", EVENT_PLAYER_ACTIVATED)
        QOL.RefreshChatNotes()
    end)
end
