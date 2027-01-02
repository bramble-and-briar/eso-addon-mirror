-- Fury's Quality of Life - Chat times and copy. Puts the time in front of the lines of the game's chat, keeps them
-- for 14 days, brings the last day back at login and lets you right-click a line to copy it. The game still writes
-- the line itself. While another chat addon writes the lines, this one stays out of the way. Saved format: CODE-NOTES.

local QOL = FurysQualityOfLife
local N = QOL.ChatNotes

local NAME = QOL.name .. "OwnChat"
local KEEP_SECONDS = 14 * 24 * 3600
local MOST_LINES, MOST_TOGETHER = 10000, 25000  -- per account, and all accounts together
local TRIM_SLACK = 200          -- past the limit, lines go in steps of this many
local BACK_HOURS, BACK_LINES = 24, 1000          -- what comes back at login; a chat box holds 1,000 lines
local SETTLE_MS = 1000          -- other chat addons take over the lines as you arrive, a moment after us
local LINK_TYPE = "fqolchat"
local MOST_IN_LINK = 100        -- bytes; the game drops the start of a link with long words (seen with 319 letters)
local LINE = "^(%d+);(%w+);(%d*);([^;]*);([^;]*);(.*)$"
local SYSTEM = "S"

local GUILD_CHANNELS = { CHAT_CHANNEL_GUILD_1, CHAT_CHANNEL_GUILD_2, CHAT_CHANNEL_GUILD_3, CHAT_CHANNEL_GUILD_4,
    CHAT_CHANNEL_GUILD_5 }
local OFFICER_CHANNELS = { CHAT_CHANNEL_OFFICER_1, CHAT_CHANNEL_OFFICER_2, CHAT_CHANNEL_OFFICER_3, CHAT_CHANNEL_OFFICER_4,
    CHAT_CHANNEL_OFFICER_5 }
local NOT_SAVED = { [CHAT_CHANNEL_MONSTER_SAY] = true, [CHAT_CHANNEL_MONSTER_YELL] = true,
    [CHAT_CHANNEL_MONSTER_WHISPER] = true, [CHAT_CHANNEL_MONSTER_EMOTE] = true }

local S                         -- QOL.SV()
local gameLine = CHAT_ROUTER:GetRegisteredMessageFormatters()[EVENT_CHAT_MESSAGE_CHANNEL]
local below = gameLine          -- who wrote the channel lines when we came: the game, or an addon that adds to its lines
local installed, active = false, false
local reached = false           -- one of our functions has seen the line being written
local wrapped = {}              -- [what the game calls a kind of line] = our function for it
local clickable = {}            -- the lines you can right-click since login
local numbers = {}              -- [line] = its place in that list
local savedBefore = 0           -- how many saved lines are from before this login
local FILL_MS = 4               -- old lines go back this long per frame: all at once froze the game for a second at login
local fills, filling = {}, false    -- the fills that wait: { key, picked, at, Add, Done }

local function Saved(account)
    S.chatLines = S.chatLines or {}
    account = account or GetDisplayName()
    S.chatLines[account] = S.chatLines[account] or {}
    return S.chatLines[account]
end

-- Drops the first lines of a list, in place.
local function DropFirst(list, drop)
    local count = #list
    for i = 1, count do list[i] = list[i + drop] end
end

local function TimeOf(line)
    return tonumber(string.match(line, "^%d+"))
end

local function DropOld(list, most)
    local drop, oldest = zo_max(#list - most, 0), GetTimeStamp() - KEEP_SECONDS
    while drop < #list do
        local time = TimeOf(list[drop + 1])
        if time and time >= oldest then break end
        drop = drop + 1
    end
    if drop > 0 then DropFirst(list, drop) end
end

-- All accounts together: the biggest histories are cut to the same length until the rest fits.
local function DropTogether()
    local sizes, total = {}, 0
    for _, list in pairs(S.chatLines) do
        sizes[#sizes + 1] = #list
        total = total + #list
    end
    if total <= MOST_TOGETHER then return end
    table.sort(sizes)
    local left, share = MOST_TOGETHER, 0
    for i, size in ipairs(sizes) do
        share = zo_floor(left / (#sizes - i + 1))
        if size > share then break end
        left = left - size
    end
    for _, list in pairs(S.chatLines) do DropOld(list, share) end
end

-- A long line is saved in pieces; every piece after the first starts with a "+".
local function Save(line, list)
    list = list or Saved()
    local cut = N.CutAt(line)
    while cut < #line do
        list[#list + 1] = string.sub(line, 1, cut)
        line = "+" .. string.sub(line, cut + 1)
        cut = N.CutAt(line)
    end
    list[#list + 1] = line
    if #list > MOST_LINES + TRIM_SLACK then DropOld(list, MOST_LINES) end
end

-- The newest saved lines, newest first and whole, as long as Take returns true for them.
local function NewestFirst(list, from, Take)
    local rest = ""
    for i = from, 1, -1 do
        local piece = list[i]
        if string.sub(piece, 1, 1) == "+" then
            rest = string.sub(piece, 2) .. rest
        else
            if not Take(piece .. rest) then return end
            rest = ""
        end
    end
end

-- Guild chats: the game numbers the guilds, and the numbers change, so the guild itself is saved.
local function GuildOf(channel, GuildAt)
    for slot = 1, #GUILD_CHANNELS do
        if channel == GUILD_CHANNELS[slot] then return "G", GuildAt(slot) end
        if channel == OFFICER_CHANNELS[slot] then return "O", GuildAt(slot) end
    end
    return channel, ""
end

local function ChannelOf(kind, guild)
    if kind ~= "G" and kind ~= "O" then return tonumber(kind) end
    for slot = 1, GetNumGuilds() do
        if GetGuildId(slot) == tonumber(guild) then
            return kind == "G" and GUILD_CHANNELS[slot] or OFFICER_CHANNELS[slot]
        end
    end
end

local function CategoryOf(kind, guild)
    if kind == SYSTEM then return CHAT_CATEGORY_SYSTEM end
    local channel = ChannelOf(kind, guild)
    return channel and GetChannelCategoryFromChannel(channel)
end

local function NumberOf(line)
    if not numbers[line] then
        clickable[#clickable + 1] = line
        numbers[line] = #clickable
    end
    return numbers[line]
end

-- Words you can right-click, as links that follow each other. address = the number of the web address they are part of.
local function LinkTo(words, id, address)
    local parts = {}
    if address then id = id .. ":u" .. address end
    while words ~= "" do
        local cut = N.CutAt(words, MOST_IN_LINK)
        local afterSpace = cut < #words and string.match(string.sub(words, 1, cut), "^.* ()")
        if afterSpace then cut = afterSpace - 1 end
        parts[#parts + 1] = string.format("|H1:%s:%s|h%s|h", LINK_TYPE, id, string.sub(words, 1, cut))
        words = string.sub(words, cut + 1)
    end
    return table.concat(parts)
end

-- Words with a color or picture in them stay as they are.
local function Clickable(words, id)
    if words == "" or not id or zo_plainstrfind(words, "|") then return words end
    return QOL.ChatWords.Mark(words, function(part, address) return LinkTo(part, id, address) end)
end

-- The links in a text keep working: only the words between them become ours. account = whose words, nil for none.
local function ClickableText(text, id, account)
    local parts, at = {}, 1
    QOL.ChatWords.Start(id, not account or account == GetDisplayName())
    for first, link, after in string.gmatch(text, "()(|H.-|h.-|h)()") do
        parts[#parts + 1] = Clickable(string.sub(text, at, first - 1), id)
        parts[#parts + 1] = link
        at = after
    end
    parts[#parts + 1] = Clickable(string.sub(text, at), id)
    return table.concat(parts)
end

-- The time as text: HH H (24 hours) hh h (12 hours) m s A a (AM am), all the rest as it stands.
local function TimeText(format, time)
    local now = os.date("*t", time)
    local half = now.hour < 12 and "am" or "pm"
    local twelve = (now.hour + 11) % 12 + 1
    local parts = { { "xy", "" }, { "HH", string.format("%02d", now.hour) }, { "H", now.hour },
        { "hh", string.format("%02d", twelve) }, { "h", twelve }, { "m", string.format("%02d", now.min) },
        { "s", string.format("%02d", now.sec) }, { "A", zo_strupper(half) }, { "a", half } }
    for _, part in ipairs(parts) do format = string.gsub(format, part[1], part[2]) end
    return format
end

local function Stamp(time, id)
    local look = S.chatLook or {}
    local format = look.time or "HH:m"
    if format == "" then return "" end
    local text = "[" .. TimeText(format, time) .. "]"
    if id then text = string.format("|H1:%s:%d:t|h%s|h", LINK_TYPE, id, text) end
    text = text .. " "
    if not look.timeColor then return text end
    return "|c" .. look.timeColor .. text .. "|r"
end

-- A saved line as the chat shows it; nil when its guild is gone.
local function Shown(line, id)
    local time, kind, guild, from, account, text = string.match(line, LINE)
    if not time then return end
    local words = ClickableText(text, id, kind ~= SYSTEM and account or nil)
    if kind ~= SYSTEM then
        local channel = ChannelOf(kind, guild)
        if not channel or not gameLine then return end
        local written = gameLine(channel, from, words, false, account)
        words = written and QOL.ChatStyle.Line(written, words, channel, from, account)
    end
    return words and Stamp(tonumber(time), id) .. words
end

-- Without links, colors and pictures. An item link has no name of its own.
local function Plain(text)
    text = string.gsub(text, "|H%d:(.-)|h(.-)|h", function(data, words)
        if words ~= "" then return words end
        return "[" .. (N.LinkName(data) or data) .. "]"
    end)
    text = string.gsub(text, "|t.-|t", "")
    text = string.gsub(text, "|c%x%x%x%x%x%x", "")
    return (string.gsub(text, "|r", ""))
end

-- New lines
local function OnChannel(channel, from, text, isCustomerService, account)
    reached = true
    if not active then return below(channel, from, text, isCustomerService, account) end
    if QOL.ChatWords.IsRepeat(channel, account or from, text) then return end
    local time = GetTimeStamp()
    local kind, guild = GuildOf(channel, GetGuildId)
    local line = table.concat({ time, kind, guild, from, account or "", text }, ";")
    local id = NumberOf(line)
    local words = ClickableText(text, id, not NOT_SAVED[channel] and (account or from) or nil)
    local message, target, shownAccount, _, narration, color = below(channel, from, words, isCustomerService, account)
    if not message then return end
    QOL.ChatWords.Sound(channel)
    message = QOL.ChatStyle.Line(message, words, channel, from, account)
    if not NOT_SAVED[channel] then Save(line) end
    return Stamp(time, id) .. message, target, shownAccount, text, narration, color
end

local function OnOther(message, target, account, raw, ...)
    reached = true
    if not active or not message or message == "" then return message, target, account, raw, ... end
    local time = GetTimeStamp()
    local line = table.concat({ time, SYSTEM, "", "", "", message }, ";")
    local id = NumberOf(line)
    Save(line)
    if not raw or raw == "" then raw = message end
    return Stamp(time, id) .. ClickableText(message, id), target, account, raw, ...
end

-- System messages, friends, groups: whoever writes the line, the game or a library, the time goes in front.
local function WrapOthers()
    for kind, Write in pairs(CHAT_ROUTER:GetRegisteredMessageFormatters()) do
        if kind ~= EVENT_CHAT_MESSAGE_CHANNEL and wrapped[kind] ~= Write then
            wrapped[kind] = function(...) return OnOther(Write(...)) end
            CHAT_ROUTER:RegisterMessageFormatter(kind, wrapped[kind])
        end
    end
end

-- Copying
local function ShowBox(title, hint, text, selected)
    N.CopyBox = N.CopyBox or LibFury.RoleBox.TextWindow(QOL.Theme, NAME .. "Copy")
    N.CopyBox(title, hint, text, selected)
end

local function ShowCopy(title, text)
    ShowBox(title, GetString(SI_LIBFURY_COPY_HINT), text, true)
end

-- For the copy window (ChatCopy.lua)
QOL.ChatStore = { LINE = LINE, Plain = Plain, CategoryOf = CategoryOf }

-- Calls Take(line) for an account's lines, newest first, as long as it returns true.
function QOL.ChatStore.Each(account, Take)
    local list = Saved(account)
    NewestFirst(list, #list, Take)
end

function QOL.ChatStore.Show(line) return Plain(Shown(line) or "") end

function QOL.ChatStore.Stamp(time) return Plain(Stamp(time)) end

local function CopyTab()
    QOL.ShowChatCopy(CHAT_SYSTEM.primaryContainer.currentBuffer:GetParent().tab.index)
end

local function OnLink(_, button, _, _, linkType, id, part)
    if linkType ~= LINK_TYPE then return end
    local line = clickable[tonumber(id)]
    local address = string.match(part or "", "^u(%d+)$")
    if address and button == MOUSE_BUTTON_INDEX_LEFT then
        QOL.ChatWords.Open(tonumber(id), tonumber(address))
    end
    if button ~= MOUSE_BUTTON_INDEX_RIGHT or not line then return true end
    ClearMenu()
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_COPY_MESSAGE), function()
        local _, _, _, _, _, text = string.match(line, LINE)
        ShowCopy(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_COPY_MESSAGE), Plain(text))
    end)
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_COPY_LINE), function()
        ShowCopy(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_COPY_LINE), Plain(Shown(line) or ""))
    end)
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_COPY_TAB), CopyTab)
    ShowMenu()
    return true
end

-- History
-- Calls Add(line, category, tabs) for the newest saved lines, oldest first; tabs = those of the given ones that show it.
-- Every tab gets its own BACK_LINES at most.
local FillSome

-- What still waits for this key is not wanted any more (its chat box is being filled anew).
function QOL.DropChatFill(key)
    for i = #fills, 1, -1 do
        if fills[i].key == key then table.remove(fills, i) end
    end
end

local function EachBack(from, hours, tabs, Make, Write, key, Done)
    local container, oldest = CHAT_SYSTEM.primaryContainer.id, GetTimeStamp() - hours * 3600
    local picked, room = {}, {}
    for _, tab in ipairs(tabs) do room[tab] = BACK_LINES end
    NewestFirst(Saved(), from, function(line)
        if (TimeOf(line) or 0) < oldest then return false end
        local _, kind, guild = string.match(line, LINE)
        local category, shows = kind and CategoryOf(kind, guild), {}
        for _, tab in ipairs(category and tabs or {}) do
            if room[tab] > 0 and IsChatContainerTabCategoryEnabled(container, tab, category) then
                room[tab] = room[tab] - 1
                shows[#shows + 1] = tab
            end
        end
        if #shows > 0 then picked[#picked + 1] = { line = line, category = category, tabs = shows } end
        return true
    end)
    if not key then
        for i = #picked, 1, -1 do
            local made = Make(picked[i].line, picked[i].category, picked[i].tabs)
            if made then Write(made) end
        end
        return
    end
    QOL.DropChatFill(key)
    fills[#fills + 1] = { key = key, picked = picked, at = #picked, made = {}, Make = Make, Write = Write, Done = Done }
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Fill")
    -- check-ok timer-every-frame: runs only while old lines wait, 4 ms a frame, and ends itself after the last
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Fill", 0, function() FillSome() end)
end

-- A few milliseconds' worth of the waiting lines, or with all = true every one of them. A chat box's lines are
-- made ready over the frames and written together in one: written a few per frame, the box scrolled through them.
function FillSome(all)
    if filling then return end
    filling = true
    local start = GetGameTimeMilliseconds()
    while fills[1] do
        local fill = fills[1]
        local one = fill.picked[fill.at]
        if one then
            fill.at = fill.at - 1
            fill.made[#fill.made + 1] = fill.Make(one.line, one.category, one.tabs)
        else
            table.remove(fills, 1)
            for _, made in ipairs(fill.made) do fill.Write(made) end
            if fill.Done then fill.Done() end
        end
        if not all and GetGameTimeMilliseconds() - start >= FILL_MS then break end
    end
    filling = false
    if not fills[1] then EVENT_MANAGER:UnregisterForUpdate(NAME .. "Fill") end
end

-- A new line is about to be written: the old ones that still wait go in first, so the order stays right.
function QOL.FinishChatFill()
    if fills[1] then FillSome(true) end
end

local function MakeBack(line, category, tabs)
    local text = Shown(line, NumberOf(line))
    return text and { text = text, category = category, tabs = tabs }
end

local function PutBack(made)
    local main = CHAT_SYSTEM.primaryContainer
    for _, tab in ipairs(made.tabs) do main:AddEventMessageToWindow(main.windows[tab], made.text, made.category) end
end

-- The main chat goes back as far as the chat windows do, so both show the same.
local function BringBack()
    local hours, tabs = S.chatLook and S.chatLook.hours or BACK_HOURS, {}
    if S.chatWindows then hours = zo_max(hours, S.chatWinHours) end
    for tab in ipairs(CHAT_SYSTEM.primaryContainer.windows) do tabs[tab] = tab end
    EachBack(savedBefore, hours, tabs, MakeBack, PutBack, "main")
end

-- For ChatWords.lua: a channel as it is saved, and back.
function QOL.ChatKind(channel)
    return GuildOf(channel, GetGuildId)
end

QOL.ChatChannel = ChannelOf

-- For the chat windows (ChatWindows.lua): when our saved lines begin, nil while this is off, and the lines of a tab.
function QOL.OwnChatSince()
    return active and (TimeOf(Saved()[1] or "") or GetTimeStamp()) or nil
end

-- With a key the lines are made ready a few per frame and come together (an older fill under the same key is
-- dropped), Done runs after the last.
function QOL.OwnChatLines(tab, hours, Add, key, Done)
    EachBack(#Saved(), hours, { tab }, function(line, category)
        local text = Shown(line, NumberOf(line))
        return text and { text = text, category = category }
    end, function(made)
        Add(made.text, GetChatCategoryColor(made.category))
    end, key, Done)
end

-- Coming from pChat: its settings and history, read while it is loaded. Nothing of pChat's is changed.
-- What ours can't do yet waits in chatLook.later under pChat's own names, so nobody has to do this twice.
local LATER = { "colours", "useESOcolors", "oneColour", "allGuildsSameColour", "allZonesSameColour", "allNPCSameColour",
    "timestampcolorislcol", "formatguild", "groupNames", "geoChannelsFormat", "disableBrackets", "delzonetags",
    "showGuildNumbers", "guildTags", "officertag", "excl", "changeColor", "color", "capitalize", "extras", "selfsend",
    "selfchar", "wholenames", "ding", "dingSoundName", "notifyIM", "notifyIMIndex", "soundforincwhisps", "urlHandling",
    "enableChatTabChannel", "chatTabChannel", "defaultTab", "defaultchannel", "chatTextFadeBegin", "chatTextFadeDuration",
    "alwaysShowChat", "chatScrolledUpWarning", "chatSyncConfig", "chatMinimizedAtLaunch", "chatMinimizedInMenus",
    "chatMaximizedAfterMenus", "floodProtect", "floodGracePeriod", "teleportContextMenuAtChat", "windowDarkness",
    "diffforESOcolors", "diffChatColorsDarkenValue", "diffChatColorsLightenValue" }
local PCHAT_SAY = 98            -- pChat saves say, channel 0, under this number
local PCHAT_TIME = "^|c%x%x%x%x%x%x%[%d+:%d+[^%]]*%] |r"

local function TakeLook(theirs)
    local later = {}
    for _, key in ipairs(LATER) do
        local value = theirs[key]
        if type(value) == "table" then value = ZO_DeepTableCopy(value) end
        later[key] = value
    end
    local color = string.match(theirs.colours and theirs.colours.timestamp or "", "^|c(%x%x%x%x%x%x)$")
    S.chatLook = { time = theirs.showTimestamp and theirs.timestampFormat or "", timeColor = color,
        hours = theirs.timeBeforeRestore, later = later }
    QOL.ChatLook.TakeOver()
    QOL.ChatStyle.TakeOver()
    QOL.ChatStyle.Paint()
    QOL.ChatWords.TakeOver()
end

-- One of pChat's lines in our format. guilds = the account's guild ids by number, as pChat noted them.
local function FromPChat(theirs, guilds)
    local time, channel, text = theirs.rawTimestamp, theirs.channel, theirs.rawText
    if not time or not channel or not text or time < GetTimeStamp() - KEEP_SECONDS then return end
    if channel == PCHAT_SAY then channel = CHAT_CHANNEL_SAY end
    if channel == CHAT_CHANNEL_SYSTEM then
        return table.concat({ time, SYSTEM, "", "", "", (string.gsub(text, PCHAT_TIME, "")) }, ";")
    end
    local kind, guild = GuildOf(channel, function(slot) return guilds[slot] end)
    if not guild then return end
    local from = theirs.rawFrom or ""
    local account = string.sub(from, 1, 1) == "@" and from or ""
    return table.concat({ time, kind, guild, from, account, text }, ";")
end

-- Puts lines among the saved ones of an account, by time; those that are there already stay single.
local function Merge(account, added)
    local list, all, have = Saved(account), {}, {}
    NewestFirst(list, #list, function(line)
        table.insert(all, 1, line)
        have[line] = true
        return true
    end)
    local count = 0
    for _, line in ipairs(added) do
        if not have[line] then
            have[line] = true
            all[#all + 1] = line
            count = count + 1
        end
    end
    local order = {}
    for i, line in ipairs(all) do order[i] = { line = line, time = TimeOf(line), at = i } end
    table.sort(order, function(a, b)
        if a.time ~= b.time then return a.time < b.time end
        return a.at < b.at
    end)
    ZO_ClearNumericallyIndexedTable(list)
    for _, entry in ipairs(order) do Save(entry.line, list) end
    DropOld(list, MOST_LINES)
    return count
end

local function TakeHistory(accounts)
    local total = 0
    for account, saved in pairs(accounts) do
        local theirs = saved["$AccountWide"] or {}
        local guilds, numbers, added = {}, {}, {}
        for slot, guild in pairs(theirs.guildNames or {}) do guilds[slot] = guild.id end
        for number in pairs(theirs.LineStrings or {}) do numbers[#numbers + 1] = number end
        table.sort(numbers)
        for _, number in ipairs(numbers) do added[#added + 1] = FromPChat(theirs.LineStrings[number], guilds) end
        if #added > 0 then total = total + Merge(account, added) end
    end
    DropTogether()
    return total
end

function QOL.TakeOverPChat()
    -- both are there only while pChat is loaded
    local pChat, all = rawget(_G, "pChat"), rawget(_G, "PCHAT_OPTS")
    local saved = all and all[GetWorldName()]
    if not pChat or not pChat.db or not saved then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_TAKE_NONE))
        return
    end
    TakeLook(pChat.db)
    local count = TakeHistory(saved)
    ShowBox(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_TAKE), GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_TAKE_NEXT),
        zo_strformat(SI_FURYSQUALITYOFLIFE_OWNCHAT_TAKE_DONE, count))
end

-- Switches
local function Writer()
    return CHAT_ROUTER:GetRegisteredMessageFormatters()[EVENT_CHAT_MESSAGE_CHANNEL]
end

-- An addon that writes the whole chat itself. Others only add to a line and call the writer before them, ours.
local function OtherChat()
    return rawget(_G, "pChat") or rawget(_G, "rChat")
end

local function StepAside()
    active = false
    local list = Saved()
    for i = #list, savedBefore + 1, -1 do list[i] = nil end
    QOL.RefillChatWindows()
end

-- A chat line that came past none of our functions: somebody we don't know took the lines over.
local function OnWritten(_, category)
    if active and not reached and category and category ~= CHAT_CATEGORY_SYSTEM then active = false end
    reached = false
end

local function Install()
    if installed then return end
    installed = true
    below = Writer()
    CHAT_ROUTER:RegisterMessageFormatter(EVENT_CHAT_MESSAGE_CHANNEL, OnChannel)
    WrapOthers()
    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnWritten)
    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, OnLink)
    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, OnLink)
    ZO_PreHook(SharedChatContainer, "CalculateConstraints", QOL.ChatLook.LiftLimit)
    ZO_PreHook(SharedChatContainer, "AddEventMessageToWindow", function() QOL.FinishChatFill() end)
    SecurePostHook(CHAT_SYSTEM, "CreateNewChatTab", function()
        if active then QOL.ChatLook.FadeText() end
    end)
end

-- Once you are in the world: another chat addon has taken the lines, or they are ours.
local function Settle()
    if not active then return end
    if OtherChat() then
        StepAside()
        return
    end
    WrapOthers()
    QOL.ChatStyle.Paint()
    QOL.ChatLook.TakeShared()
    QOL.ChatLook.Apply()
    QOL.ChatWords.Settle()
    QOL.NoteChatGuilds()
    QOL.RefreshChatInMenus()
    BringBack()
    QOL.RefillChatWindows()
end

function QOL.RefreshOwnChat()
    active = false
    if not S.ownChat then
        QOL.RefreshChatDark()
        QOL.RefillChatWindows()
        return
    end
    if OtherChat() then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_OWNCHAT_OTHER))
        return
    end
    Install()
    active = true
    QOL.ChatStyle.Paint()
    QOL.ChatLook.Apply()
    QOL.ChatWords.Settle()
    QOL.NoteChatGuilds()
    QOL.RefreshChatInMenus()
    QOL.RefreshChatSame()
    QOL.RefillChatWindows()
end

function QOL.InitOwnChat()
    S = QOL.SV()
    QOL.ChatStyle.Init()
    QOL.ChatLook.Init()
    QOL.ChatWords.Init()
    if S.chatLines then
        for _, list in pairs(S.chatLines) do DropOld(list, MOST_LINES) end
        DropTogether()
    end
    if not S.ownChat or OtherChat() then return end
    savedBefore = #Saved()
    Install()
    active = true
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        zo_callLater(Settle, SETTLE_MS)
    end)
end
