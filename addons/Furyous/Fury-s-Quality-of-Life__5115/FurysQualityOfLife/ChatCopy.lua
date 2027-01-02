-- Fury's Quality of Life - Chat times and copy, the copy window: the saved chat of an account as plain text, picked by
-- channel, zone language and guild, in pages the game's text box can hold. OwnChat.lua keeps the lines (QOL.ChatStore).

local QOL = FurysQualityOfLife
local Text = GetString

local NAME = QOL.name .. "ChatCopy"
local PAGE_BYTES = 19000       -- the text box takes 20,000 characters
local TAG_BYTES = 60           -- a shown line is at most this much longer than the saved one (time, guild name)
local WIDTH, HEIGHT = 940, 660
local LEFT_W, ROW_H = 300, 26
local LANGUAGES = 7
local OTHER = "other"          -- channels without a tick of their own

-- Ticks by channel: { key, name, its channels }. Zone languages and guilds follow in Groups.
local CHANNELS = {
    { "say", SI_CHAT_CHANNEL_NAME_SAY, CHAT_CHANNEL_SAY },
    { "yell", SI_CHAT_CHANNEL_NAME_YELL, CHAT_CHANNEL_YELL },
    { "tell", SI_CHAT_CHANNEL_NAME_WHISPER, CHAT_CHANNEL_WHISPER, CHAT_CHANNEL_WHISPER_SENT },
    { "group", SI_CHAT_CHANNEL_NAME_PARTY, CHAT_CHANNEL_PARTY },
    { "emote", SI_CHAT_CHANNEL_NAME_EMOTE, CHAT_CHANNEL_EMOTE },
    { "zone", SI_CHAT_CHANNEL_NAME_ZONE, CHAT_CHANNEL_ZONE },
}
local SYSTEM = "S"

local keyOf = {}               -- [saved kind of a channel line] = its tick
for _, entry in ipairs(CHANNELS) do
    for i = 3, #entry do keyOf[tostring(entry[i])] = entry[1] end
end
for i = 0, LANGUAGES - 1 do keyOf[tostring(CHAT_CHANNEL_ZONE_LANGUAGE_1 + i)] = "zone" .. i end

local T, win                   -- the theme and the window, made when first opened
local ui = {}                  -- its parts
local account                  -- whose chat is shown
local on = {}                  -- [tick] = true
local groups = {}              -- the ticks now there: { title, ticks = { { key, name, category } } }
local picked = {}              -- the lines that pass the ticks, oldest first
local pages, page = {}, 1      -- { first, last } in picked, newest page first
local plain = {}               -- [line] = its text for the search, while the window is open
local hits, hit = {}, 0        -- places in picked that hold the searched words, newest first

-- Which tick a saved line belongs to
local function KeyOf(line)
    local kind, guild = string.match(line, "^%d+;(%w+);(%d*);")
    if kind == SYSTEM then return kind end
    if kind == "G" or kind == "O" then return kind .. guild end
    return keyOf[kind or ""] or OTHER
end

-- Guild names are saved: another account's guilds have none in the game.
function QOL.NoteChatGuilds()
    local S = QOL.SV()
    S.chatGuildNames = S.chatGuildNames or {}
    for slot = 1, GetNumGuilds() do
        local id = GetGuildId(slot)
        S.chatGuildNames[tostring(id)] = GetGuildName(id)
    end
end

local function GuildName(id)
    return (QOL.SV().chatGuildNames or {})[id] or id
end

-- The line as text. A guild this account is not in has no channel in the game, so that line is put together here.
local function PlainLine(line)
    local shown = QOL.ChatStore.Show(line)
    if shown ~= "" then return shown end
    local time, _, guild, from, _, text = string.match(line, QOL.ChatStore.LINE)
    if not time then return "" end
    return string.format("%s[%s] %s: %s", QOL.ChatStore.Stamp(tonumber(time)), GuildName(guild), from, QOL.ChatStore.Plain(text))
end

-- What can be ticked
local function CategoryOf(channel)
    return GetChannelCategoryFromChannel(channel)
end

local function GuildTicks(lines)
    local ids, list = {}, {}
    for _, line in ipairs(lines) do
        local id = string.match(KeyOf(line), "^[GO](%d+)$")
        if id then ids[id] = true end
    end
    if account == GetDisplayName() then
        for slot = 1, GetNumGuilds() do ids[tostring(GetGuildId(slot))] = true end
    end
    for id in pairs(ids) do list[#list + 1] = { id = id, name = GuildName(id) } end
    table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    local ticks = {}
    for _, guild in ipairs(list) do
        ticks[#ticks + 1] = { key = "G" .. guild.id, name = guild.name, category = QOL.ChatStore.CategoryOf("G", guild.id) }
        ticks[#ticks + 1] = { key = "O" .. guild.id, name = Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_OFFICER),
            category = QOL.ChatStore.CategoryOf("O", guild.id) }
    end
    return ticks
end

local function FindGroups(lines)
    local channels, languages = {}, {}
    for _, entry in ipairs(CHANNELS) do
        channels[#channels + 1] = { key = entry[1], name = Text(entry[2]), category = CategoryOf(entry[3]) }
    end
    channels[#channels + 1] = { key = SYSTEM, name = Text("SI_CHATCHANNELCATEGORIES", CHAT_CATEGORY_SYSTEM),
        category = CHAT_CATEGORY_SYSTEM }
    for i = 0, LANGUAGES - 1 do
        local category = CategoryOf(CHAT_CHANNEL_ZONE_LANGUAGE_1 + i)
        languages[#languages + 1] = { key = "zone" .. i, name = Text("SI_CHATCHANNELCATEGORIES", category), category = category }
    end
    groups = {
        { title = Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_CHANNELS), ticks = channels },
        { title = Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_LANGUAGES), ticks = languages },
        { title = Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_GUILDS), ticks = GuildTicks(lines) },
    }
end

-- The ticks of a chat tab; without a tab, all of them.
local function TickTab(tab)
    local main = CHAT_SYSTEM.primaryContainer
    for _, group in ipairs(groups) do
        for _, tick in ipairs(group.ticks) do
            on[tick.key] = not tab or not tick.category or IsChatContainerTabCategoryEnabled(main.id, tab, tick.category)
        end
    end
end

-- The lines
local function Lines()
    local list = {}
    QOL.ChatStore.Each(account, function(line)
        list[#list + 1] = line
        return true
    end)
    for i = 1, zo_floor(#list / 2) do list[i], list[#list + 1 - i] = list[#list + 1 - i], list[i] end
    return list
end

local function MakePages()
    pages, page = {}, 1
    local last, size = #picked, 0
    for i = #picked, 1, -1 do
        local bytes = #picked[i] + TAG_BYTES
        if size > 0 and size + bytes > PAGE_BYTES then
            pages[#pages + 1] = { i + 1, last }
            last, size = i, 0
        end
        size = size + bytes
    end
    if last > 0 then pages[#pages + 1] = { 1, last } end
end

-- Who wrote and what, without drawing the whole line; words = the text alone.
local function NameAndWords(line)
    local _, _, _, from, writer, text = string.match(line, QOL.ChatStore.LINE)
    local words = QOL.ChatStore.Plain(text or "")
    return zo_strlower((from or "") .. " " .. (writer or "") .. " " .. words), words
end

-- Where the searched words stand in a shown line: in what was written, else in the name. Counted in
-- letters, as the text box counts them: a letter can take more than one byte.
local function FindIn(text, line)
    local low, search = zo_strlower(text), ui.find:GetSearch()
    local _, words = NameAndWords(line)
    local first = string.find(low, search, zo_max(#text - #words + 1, 1), true) or string.find(low, search, 1, true)
    -- check-ok text-cut-by-bytes: a found word begins at a whole letter, so the cut before it is clean
    if first then return ZoUTF8StringLength(string.sub(low, 1, first - 1)), ZoUTF8StringLength(search) end
    return 0, ZoUTF8StringLength(text)
end

-- Drawing the text. mark = the line (its place in picked) to jump to.
local function DrawText(mark)
    local part, lines, size, from = pages[page], {}, 0, nil
    for i = part and part[1] or 1, part and part[2] or 0 do
        local text = PlainLine(picked[i])
        if i == mark then from = size end
        lines[#lines + 1] = text
        size = size + ZoUTF8StringLength(text) + 1
    end
    ui.box:SetText(#lines > 0 and table.concat(lines, "\n") or Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_EMPTY))
    ui.page:SetText(zo_strformat(SI_FURYSQUALITYOFLIFE_COPYCHAT_PAGE, page, zo_max(#pages, 1)))
    ui.older:SetEnabled(page < #pages)
    ui.newer:SetEnabled(page > 1)
    if not from then return end
    local before, length = FindIn(lines[mark - part[1] + 1], picked[mark])
    ui.box:SetCursorPosition(from + before)
    ui.box:SetSelection(from + before, from + before + length)
end

-- The search
local function PlainForSearch(line)
    if not plain[line] then plain[line] = NameAndWords(line) end
    return plain[line]
end

local function DrawFound()
    local searching = ui.find:GetSearch() ~= ""
    ui.next:SetEnabled(#hits > 0)
    ui.found:SetText(searching and zo_strformat(SI_FURYSQUALITYOFLIFE_COPYCHAT_FOUND, hit, #hits) or "")
end

local function PageOf(index)
    for i, part in ipairs(pages) do
        if index >= part[1] and index <= part[2] then return i end
    end
    return 1
end

-- From the newest hit to the oldest, then again.
local function NextHit()
    if #hits == 0 then return end
    hit = hit % #hits + 1
    page = PageOf(hits[hit])
    DrawFound()
    DrawText(hits[hit])
end

local function Search()
    hits, hit = {}, 0
    local search = ui.find:GetSearch()
    if search ~= "" then
        for i = #picked, 1, -1 do
            if string.find(PlainForSearch(picked[i]), search, 1, true) then hits[#hits + 1] = i end
        end
    end
    if #hits > 0 then
        NextHit()
        return
    end
    DrawFound()
    DrawText()
end

local function Turn(by)
    page = zo_clamp(page + by, 1, zo_max(#pages, 1))
    DrawText()
end

local function Pick()
    picked = {}
    for _, line in ipairs(ui.lines) do
        local key = KeyOf(line)
        if on[key] or key == OTHER and on.say then picked[#picked + 1] = line end
    end
    MakePages()
    Search()
end

-- The ticks on the left
local function NewCheck(i)
    local check = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Check" .. i, ui.left, "ZO_CheckButton")
    check:SetDimensions(18, 18)
    check.label = LibFury.RoleBox.Label(T, NAME .. "CheckText" .. i, ui.left, 16, T.TEXT)
    check.label:SetAnchor(LEFT, check, RIGHT, 6, 0)
    check.label:SetHeight(ROW_H - 4)
    check.label:SetMaxLineCount(1)
    check.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    ZO_CheckButton_SetToggleFunction(check, function(_, checked)
        on[check.furyKey] = checked == true
        Pick()
    end)
    return check
end

local function TickAll(list, value)
    for _, group in ipairs(list) do
        for _, tick in ipairs(group.ticks) do on[tick.key] = value end
    end
end

local function DrawTicks()
    for _, check in ipairs(ui.checks) do
        if check.furyKey then ZO_CheckButton_SetCheckState(check, on[check.furyKey] == true) end
    end
end

-- "All" and "None" for some of the groups, beside a heading
local function AllNone(name, heading, Groups)
    local function Set(value)
        TickAll(Groups(), value)
        DrawTicks()
        Pick()
    end
    local none = T.Button(name .. "None", ui.left, Text(SI_FURYSQUALITYOFLIFE_NONE), function() Set(false) end)
    local all = T.Button(name .. "All", ui.left, Text(SI_FURYSQUALITYOFLIFE_ALL), function() Set(true) end)
    for _, button in ipairs({ none, all }) do
        button:SetHeight(24)
        T.FitButton(button, 60)
    end
    none:SetAnchor(RIGHT, heading, LEFT, LEFT_W - 20, 0)
    all:SetAnchor(RIGHT, none, LEFT, -6, 0)
end

local function Heading(name, color)
    local label = LibFury.RoleBox.Label(T, name, ui.left, 18, color)
    label:SetDimensions(LEFT_W - 150, ROW_H)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function PlaceCheck(used, tick, x, y, width)
    local check = ui.checks[used] or NewCheck(used)
    ui.checks[used] = check
    check.furyKey = tick.key
    check.label:SetText(tick.name)
    check.label:SetWidth(width - 30)
    check:ClearAnchors()
    check:SetAnchor(TOPLEFT, ui.left, TOPLEFT, x, y + 4)
    check:SetHidden(false)
    check.label:SetHidden(false)
end

-- Two in a row; a guild's name gets most of its row, "Officer" the rest.
local function LayoutTicks()
    local used, y = 0, 40
    for i, group in ipairs(groups) do
        local heading = ui.headings[i]
        heading:ClearAnchors()
        heading:SetAnchor(TOPLEFT, ui.left, TOPLEFT, 0, y)
        y = y + ROW_H + 4
        local first = i == #groups and LEFT_W - 110 or LEFT_W / 2
        for at, tick in ipairs(group.ticks) do
            used = used + 1
            local second = at % 2 == 0
            PlaceCheck(used, tick, second and first or 0, y, second and LEFT_W - 10 - first or first)
            if second or at == #group.ticks then y = y + ROW_H end
        end
        y = y + 10
    end
    for i = used + 1, #ui.checks do
        ui.checks[i].furyKey = nil
        ui.checks[i]:SetHidden(true)
        ui.checks[i].label:SetHidden(true)
    end
    ui.left:SetHeight(y)
end

local Load

local function DrawAccounts()
    local choices = {}
    for name in pairs(QOL.SV().chatLines or {}) do
        if name == GetDisplayName() or not T.HiddenAccount(name) then
            choices[#choices + 1] = { id = name, label = T.Account(name) }
        end
    end
    T.SortChoices(choices, GetDisplayName())
    T.SetDrop(ui.account, { choices = choices, value = account, allId = GetDisplayName(), min = 180,
        onPick = function(name) Load(name) end })
end

-- Another account: its guilds are others, everything else stays ticked as it was.
function Load(name, tab)
    local first = account == nil or tab ~= nil
    account = name
    ui.lines, plain = Lines(), {}
    local before = on
    FindGroups(ui.lines)
    on = {}
    TickTab(tab)
    if not first then
        for key in pairs(on) do
            if before[key] ~= nil then on[key] = before[key] end
        end
    end
    DrawAccounts()
    LayoutTicks()
    DrawTicks()
    Pick()
end

-- The window
local function BuildLeft()
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Left", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 104)
    scroll:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -20)
    scroll:SetWidth(LEFT_W + 10)
    ui.left = scroll:GetNamedChild("ScrollChild")
    ui.left:SetWidth(LEFT_W - 10)
    ui.checks, ui.headings = {}, {}
    local all = Heading(NAME .. "AllTicks", T.TEXT)
    all:SetAnchor(TOPLEFT, ui.left, TOPLEFT, 0, 4)
    all:SetText(Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_ALL))
    AllNone(NAME .. "AllTicks", all, function() return groups end)
    for i = 1, 3 do
        local heading = Heading(NAME .. "Group" .. i, T.VIOLET)
        heading:SetText(groups[i].title)
        ui.headings[i] = heading
        AllNone(NAME .. "Group" .. i, heading, function() return { groups[i] } end)
    end
end

local function BuildText()
    local back = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "BoxBg", win, "ZO_MultiLineEditBackdrop_Keyboard")
    back:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_W + 50, 104)
    back:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -64)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Box", back, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.Font(T.FONT_BODY))
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(20000)
    T.SkinEdit(back, box)
    ui.back, ui.box = back, box
end

local function BuildBars()
    ui.account = T.DropDown(NAME .. "Account", win)
    ui.account:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 62)
    ui.find = T.SearchBox(NAME .. "Find", win, 240, nil, Search)
    ui.find:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_W + 50, 62)
    ui.next = T.Button(NAME .. "Next", win, Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_NEXT), function()
        NextHit()
        ui.box:TakeFocus()
    end,
        Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_NEXT_TIP))
    ui.next:SetAnchor(LEFT, ui.find, RIGHT, 8, 0)
    ui.found = LibFury.RoleBox.Label(T, NAME .. "Found", win, 16, T.SUB)
    ui.found:SetAnchor(LEFT, ui.next, RIGHT, 10, 0)
    ui.older = T.Button(NAME .. "Older", win, Text(SI_LIBFURY_CARD_OLDER), function() Turn(1) end)
    ui.older:SetAnchor(TOPLEFT, ui.back, BOTTOMLEFT, 0, 12)
    ui.page = LibFury.RoleBox.Label(T, NAME .. "Page", win, 16, T.SUB)
    ui.page:SetAnchor(LEFT, ui.older, RIGHT, 10, 0)
    ui.newer = T.Button(NAME .. "Newer", win, Text(SI_LIBFURY_CARD_NEWER), function() Turn(-1) end)
    ui.newer:SetAnchor(LEFT, ui.page, RIGHT, 10, 0)
    local select = T.Button(NAME .. "Select", win, Text(SI_LIBFURY_W_SELECT_ALL), function()
        ui.box:TakeFocus()
        ui.box:SelectAll()
    end, Text(SI_LIBFURY_W_SELECTS_ALL_THE_TEXT_THEN_PRESS))
    select:SetAnchor(TOPRIGHT, ui.back, BOTTOMRIGHT, 0, 12)
    for _, button in ipairs({ ui.next, ui.older, ui.newer, select }) do T.FitButton(button, 80) end
end

local function Build()
    T = QOL.Theme
    win = LibFury.RoleBox.Window(T, NAME, WIDTH, HEIGHT, Text(SI_FURYSQUALITYOFLIFE_COPYCHAT))
    FindGroups({})
    BuildLeft()
    BuildText()
    BuildBars()
    T.KeepSize(win)
    win:SetHandler("OnHide", function() ui.lines, picked, pages, plain, hits = {}, {}, {}, {}, {} end, "FuryChatCopy")
end

-- tab = the chat tab whose channels are ticked to begin with; nil = all.
function QOL.ShowChatCopy(tab)
    if not win then Build() end
    account = nil
    Load(GetDisplayName(), tab)
    LibFury.RoleBox.Show(T, win)
end
