-- Fury's Quality of Life - Chat times and copy, what the words of a line do: web addresses you can click, words of yours
-- that light up with a sound, a sound for tells, the same message only once, and the channel each tab talks in.

local QOL = FurysQualityOfLife
QOL.ChatWords = {}
local Words = QOL.ChatWords

local LINK_COLOR = "6fb7ff"
local MARK = "|t100%:100%:" .. QOL.name .. "/Art/NameMark.dds|t"     -- as high as the text
local REPEAT_SECONDS = 180     -- the same words of the same player come again after this long
local MOST_SEEN = 500          -- messages kept for that
local PCHAT_SAY = 98           -- pChat's own number for say, next to the game's 0

local S                        -- QOL.SV()
local lineId, lights, lit      -- the line being written: its number, whether your words light up in it, whether one did
local addresses = {}           -- [line number] = its web addresses in order
local wordsOf, wordList        -- the setting as text, and as a list
local seen, seenCount = {}, 0  -- [player and words] = when it was shown
local following, settling = false, false
local menuHooked = false

-- Your words
local function MyWords()
    if wordsOf == S.chatWords then return wordList end
    wordsOf, wordList = S.chatWords, {}
    for word in string.gmatch(S.chatWords, "[^,\n]+") do
        word = zo_strlower(zo_strtrim(word))
        if word ~= "" then wordList[#wordList + 1] = word end
    end
    return wordList
end

-- Part of a longer word? Only asked in Latin letters: other languages write words without spaces or with endings.
local function InsideWord(text, first, last)
    local function IsLetter(at)
        local byte = string.byte(text, at)
        return byte ~= nil and (byte >= 128 or string.find(string.char(byte), "%w") ~= nil)
    end
    if string.find(string.sub(text, first, last), "[\128-\255]") then return false end
    return first > 1 and IsLetter(first - 1) or IsLetter(last + 1)
end

local function FindWord(text, word, from)
    local first, last = string.find(text, word, from, true)
    while first and InsideWord(text, first, last) do
        first, last = string.find(text, word, last + 1, true)
    end
    return first, last
end

local function NextWord(text, from)
    local first, last
    for _, word in ipairs(MyWords()) do
        local a, b = FindWord(text, word, from)
        if a and (not first or a < first or a == first and b > last) then first, last = a, b end
    end
    return first, last
end

-- Words between two web addresses
local function Light(words, Link, parts)
    local low = zo_strlower(words)
    local at = 1
    while lights and #low == #words do
        local first, last = NextWord(low, at)
        if not first then break end
        lit = true
        parts[#parts + 1] = Link(string.sub(words, at, first - 1))
        if S.chatWordMark then parts[#parts + 1] = MARK end
        parts[#parts + 1] = "|c" .. S.chatWordColor .. Link(string.sub(words, first, last)) .. "|r"
        at = last + 1
    end
    parts[#parts + 1] = Link(string.sub(words, at))
end

-- Web addresses
local function NextAddress(words, from)
    if not S.chatLinks then return end
    local low = zo_strlower(words)
    local first = string.find(low, "https?://%w", from)
    local plain = string.find(low, "www%.%w", from)   -- the game's Lua has no %f, so the letter before is looked at by hand
    while plain and plain > 1 and string.find(low, "^%w", plain - 1) do plain = string.find(low, "www%.%w", plain + 1) end
    if plain and (not first or plain < first) then first = plain end
    if not first then return end
    local address = string.match(words, "^%S+", first)
    address = string.gsub(address, "[%.,;:!%?%)%]\"'>]+$", "")
    return first, first + #address - 1, address
end

-- A new line begins. id = its number, mine = nothing lights up in it.
function Words.Start(id, mine)
    lineId, lights, lit = id, not mine and #MyWords() > 0, false
    if id then addresses[id] = nil end
end

-- Did one of your words light up in the line since Start?
function Words.Lit() return lit end

-- The words of a line as links. Link(words, number) makes them, number = the web address they are part of.
function Words.Mark(words, Link)
    local parts, at = {}, 1
    while true do
        local first, last, address = NextAddress(words, at)
        if not first then break end
        Light(string.sub(words, at, first - 1), Link, parts)
        addresses[lineId] = addresses[lineId] or {}
        table.insert(addresses[lineId], address)
        parts[#parts + 1] = "|c" .. LINK_COLOR .. Link(string.sub(words, first, last), #addresses[lineId]) .. "|r"
        at = last + 1
    end
    Light(string.sub(words, at), Link, parts)
    return table.concat(parts)
end

-- The game asks before it opens the browser.
function Words.Open(id, number)
    local address = addresses[id] and addresses[id][number]
    if not address then return end
    if not string.find(zo_strlower(address), "^http") then address = "https://" .. address end
    RequestOpenUnsafeURL(address)
end

-- Sounds
local function Play(key)
    if key ~= "NONE" and SOUNDS[key] then PlaySound(SOUNDS[key]) end
end

function Words.Sound(channel)
    if channel == CHAT_CHANNEL_WHISPER and S.chatTellSound ~= "NONE" then
        Play(S.chatTellSound)
    elseif lit then
        Play(S.chatWordSound)
    end
end

-- The sounds to pick from, and the ones brought over from pChat.
function Words.Sounds()
    local list, have = {}, {}
    for _, choice in ipairs(QOL.ALERT_SOUNDS) do
        list[#list + 1] = choice
        have[choice[1]] = true
    end
    for _, key in ipairs({ S.chatWordSound, S.chatTellSound }) do
        if not have[key] then table.insert(list, 1, { key, (string.gsub(key, "_", " ")) }) end
        have[key] = true
    end
    return list
end

-- Zone chat: the same words of the same player
local function IsZone(channel)
    return channel == CHAT_CHANNEL_ZONE
        or channel >= CHAT_CHANNEL_ZONE_LANGUAGE_1 and channel <= CHAT_CHANNEL_ZONE_LANGUAGE_7
end

function Words.IsRepeat(channel, account, text)
    if not S.chatNoRepeats or not IsZone(channel) or account == GetDisplayName() then return false end
    local key, now = account .. " " .. text, GetTimeStamp()
    if seen[key] and now - seen[key] < REPEAT_SECONDS then return true end
    if seenCount >= MOST_SEEN then seen, seenCount = {}, 0 end
    seen[key], seenCount = now, seenCount + 1
    return false
end

-- The channel of each tab: chatTabTalk[account][tab name] = "kind;guild;player", guilds by id as in the saved lines.
local function TabTalk()
    local all, account = S.chatTabTalk or {}, GetDisplayName()
    S.chatTabTalk = all
    all[account] = all[account] or {}
    return all[account]
end

local function CurrentTab()
    local main = CHAT_SYSTEM.primaryContainer
    local buffer = main.currentBuffer
    local tab = buffer and buffer:GetParent().tab
    return tab and GetChatContainerTabInfo(main.id, tab.index)
end

local function NoteChannel(_, channel, player)
    if settling or type(channel) ~= "number" or not S.chatTabChannel or not QOL.OwnChatSince() then return end
    local tab = CurrentTab()
    local kind, guild = QOL.ChatKind(channel)
    if not tab or not guild then return end
    TabTalk()[tab] = kind .. ";" .. guild .. ";" .. (type(player) == "string" and player or "")
end

local function UseChannel()
    if not S.chatTabChannel or not QOL.OwnChatSince() then return end
    local kind, guild, player = string.match(TabTalk()[CurrentTab() or ""] or "", "^(%w+);(%d*);(.*)$")
    local channel = kind and QOL.ChatChannel(kind, guild)
    if not channel or channel == CHAT_CHANNEL_WHISPER and player == "" then return end
    settling = true
    CHAT_SYSTEM:SetChannel(channel, player ~= "" and player or nil)
    settling = false
end

-- pChat noted the channels by tab number, for the account that was on.
local function TakeTabs()
    local later = S.chatLook and S.chatLook.later
    local theirs = later and later.chatTabChannel
    if not theirs then return end
    later.chatTabChannel = nil
    local main, talk = CHAT_SYSTEM.primaryContainer, TabTalk()
    for index, saved in pairs(theirs) do
        local channel = type(saved) == "table" and saved.channel
        if channel == PCHAT_SAY then channel = CHAT_CHANNEL_SAY end
        local tab = main.windows[index] and GetChatContainerTabInfo(main.id, index)
        local kind, guild
        if channel and channel ~= CHAT_CHANNEL_WHISPER then kind, guild = QOL.ChatKind(channel) end
        if tab and guild then talk[tab] = kind .. ";" .. guild .. ";" end
    end
end

-- Travel, in the menu of a name. The name is an account ("@Name") or a character.
local function IsThem(name, account, character)
    if string.sub(name, 1, 1) == "@" then return name == account end
    return character ~= nil and character ~= "" and name == zo_strformat(SI_UNIT_NAME, character)
end

local function InGroup(name)
    for index = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(index)
        if IsThem(name, GetUnitDisplayName(tag), GetUnitName(tag)) then return tag end
    end
end

local function OnlineFriend(name)
    for index = 1, GetNumFriends() do
        local account, _, status = GetFriendInfo(index)
        local _, character = GetFriendCharacterInfo(index)
        if IsThem(name, account, character) then return status ~= PLAYER_STATUS_OFFLINE and account end
    end
end

local function OnlineMember(guild, name)
    for index = 1, GetNumGuildMembers(guild) do
        local account, _, _, status = GetGuildMemberInfo(guild, index)
        local _, character = GetGuildMemberCharacterInfo(guild, index)
        if IsThem(name, account, character) then return status ~= PLAYER_STATUS_OFFLINE and account end
    end
end

-- The game lets you travel to your group, your friends and members of your guilds. Returns its function and the name for it.
local function WayTo(name)
    local tag = InGroup(name)
    if tag then return IsUnitOnline(tag) and JumpToGroupMember, GetUnitName(tag) end
    local friend = OnlineFriend(name)
    if friend then return JumpToFriend, friend end
    for index = 1, GetNumGuilds() do
        local member = OnlineMember(GetGuildId(index), name)
        if member then return JumpToGuildMember, member end
    end
end

local function AddTravel(_, name)
    if not S.chatTravel or not QOL.OwnChatSince() or not name then return end
    name = zo_strformat(SI_UNIT_NAME, name)
    if IsThem(name, GetDisplayName(), GetUnitName("player")) then return end
    local Jump, who = WayTo(name)
    if not Jump then return end
    AddMenuItem(GetString(SI_SOCIAL_MENU_JUMP_TO_PLAYER), function() Jump(who) end)
    ShowMenu()
end

function QOL.RefreshChatTravel()
    if menuHooked or not S.chatTravel or not S.ownChat then return end
    menuHooked = true
    SecurePostHook(CHAT_SYSTEM, "ShowPlayerContextMenu", AddTravel)
end

-- Once the chat stands after a login.
function Words.Settle()
    TakeTabs()
    QOL.RefreshChatTravel()
    if following then return end
    following = true
    SecurePostHook(CHAT_SYSTEM, "SetChannel", NoteChannel)
    SecurePostHook(CHAT_SYSTEM.primaryContainer, "HandleTabClick", UseChannel)
end

-- What came over from pChat, taken out of chatLook.later so it happens once
local function KeyOfSound(value)
    for key, sound in pairs(SOUNDS) do
        if sound == value or key == value then return key end
    end
    return "NONE"
end

function Words.TakeOver()
    local later = S.chatLook and S.chatLook.later
    if later and later.teleportContextMenuAtChat ~= nil then
        S.chatTravel = later.teleportContextMenuAtChat
        later.teleportContextMenuAtChat = nil
    end
    if not later or later.extras == nil then return end
    S.chatWords = string.gsub(zo_strtrim(later.extras), "%s*\n%s*", ", ")
    if string.find(later.color or "", "^%x%x%x%x%x%x$") then S.chatWordColor = later.color end
    S.chatWordSound = later.ding and KeyOfSound(later.dingSoundName) or "NONE"
    S.chatTellSound = KeyOfSound(later.soundforincwhisps)
    S.chatLinks = later.urlHandling ~= false
    S.chatNoRepeats = later.floodProtect == true
    S.chatTabChannel = later.enableChatTabChannel == true
    for _, key in ipairs({ "extras", "color", "changeColor", "capitalize", "excl", "wholenames", "selfsend", "selfchar",
        "ding", "dingSoundName", "soundforincwhisps", "urlHandling", "floodProtect", "floodGracePeriod",
        "enableChatTabChannel" }) do
        later[key] = nil
    end
end

function Words.PickColor(Done)
    SYSTEMS:GetObject("colorPicker"):Show(function(r, g, b)
        S.chatWordColor = ZO_ColorDef:New(r, g, b):ToHex()
        Done()
    end, ZO_ColorDef:New(S.chatWordColor):UnpackRGB())
end

function Words.Init()
    S = QOL.SV()
    Words.TakeOver()
end
