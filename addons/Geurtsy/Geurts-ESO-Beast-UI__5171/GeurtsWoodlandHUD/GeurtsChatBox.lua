local hud = GeurtsWoodlandHUD
hud.chatBox = {}

local chat = hud.chatBox
local NAME = "GeurtsWoodlandChatBox"
local NEW_TAB_DIALOG = NAME .. "CreateTab"
local EMOTE_DIALOG = NAME .. "Emotes"
local HISTORY_SAVED_VARIABLES = "GeurtsWoodlandHUDChatHistory"
local WIDTH, HEIGHT = 402, 232
local MESSAGE_LIMIT, TAB_LIMIT = 300, 16
local BUTTON_HEIGHT, GAP, ICON_WIDTH = 30, 5, 34
local TAB_MIN_WIDTH, TAB_MAX_WIDTH = 68, 124
local FILTER_WIDTH, COMPACT_FILTER_WIDTH, EMOTE_WIDTH = 136, 74, 70
local BUTTON_STYLE = {stretch = true, fontSize = 14}
local ICON_STYLE = {stretch = true, fontSize = 17}
local COMPOSER_INSET = 2
local CHANNEL_BUTTON_WIDTH, CHANNEL_COLUMNS, CHANNEL_INSET = 96, 3, 8
local DETAIL_FIELDS = {"role", "class", "level", "rank"}
local PLAYER_CATEGORIES = {}

do
    local categories = ZO_ChatSystem_GetEventCategoryMappings()[EVENT_CHAT_MESSAGE_CHANNEL]
    for channel, info in pairs(ZO_ChatSystem_GetChannelInfo()) do
        local category = categories[channel]
        if category and info.playerLinkable then PLAYER_CATEGORIES[category] = true end
    end
end

local function Trim(text)
    return text:match("^%s*(.-)%s*$")
end

local function Matches(tab, category)
    return tab and (not tab.filters or tab.filters[category] == true)
end

local function IsGuildCategory(category)
    return category >= CHAT_CATEGORY_GUILD_1 and category <= CHAT_CATEGORY_OFFICER_5
end

local function IsClockText(text)
    local clock = text:upper():gsub("%s*[AP]M$", "")
    return clock:match("^%d%d?:%d%d$") or clock:match("^%d%d?:%d%d:%d%d%.?%d*$")
end

local function ReadTimestamp(message)
    -- ChatTabSelector can put its copy link before the clock. pChat can link the clock itself.
    message = message:gsub("^%s*|c%x%x%x%x%x%x|Hignore:c_button:%d+|h[^|]*|h|r%s*", "", 1)
    local color = message:match("^%s*(|[cC]%x%x%x%x%x%x)") or ""
    local candidate = Trim(message):sub(#color + 1)
    local label, rest = candidate:match("^%[([^%]]+)%](.*)$")
    if not label then label, rest = candidate:match("^|H%d+:p:[^|]+|h([^|]+)|h(.*)$") end
    if not label then label, rest = candidate:match("^([%d:.]+)|r(%s.*)$") end
    if label then
        local clock = label:match("^%[(.+)%]$") or label
        if IsClockText(clock) then
            rest = Trim(Trim(rest):gsub("^|[rR]", "", 1))
            if rest ~= "" then return rest, clock end
        end
    end
    return message
end

local classByIcon
local function GetPrefixClass(prefix)
    if not prefix:find("|t", 1, true) then return end
    if not classByIcon then
        classByIcon = {}
        for index = 1, GetNumClasses() do
            local classId, _, _, _, _, _, icon = GetClassInfo(index)
            if icon and icon ~= "" then classByIcon[icon:lower()] = GetClassName(GENDER_NEUTER, classId) end
        end
    end
    for icon in prefix:gmatch("|t[^:|]+:[^:|]+:([^|]+)|t") do
        local class = classByIcon[icon:lower()]
        if class then return class end
    end
end

local function GetMessageParts(message, category)
    local compact, clock = ReadTimestamp(message)
    if PLAYER_CATEGORIES[category] then
        for position, kind, identity, caption, nextPosition in compact:gmatch("()|H%d+:([^:|]+):([^|]+)|h([^|]*)|h()") do
            if kind == CHARACTER_LINK_TYPE or kind == DISPLAY_NAME_LINK_TYPE then
                local tail = compact:sub(nextPosition):gsub("^|[rR]", "", 1)
                local body = tail:match("^%s*:%s*(.+)$") or tail:match("^%s*：%s*(.+)$")
                    or tail:match("^%s*|H%d+:p:[^|]+|h.-|h%s*:%s*(.+)$")
                if not body and (category == CHAT_CATEGORY_SAY or category == CHAT_CATEGORY_YELL
                    or category == CHAT_CATEGORY_ZONE) then
                    body = tail:match("^%s+[^:|]-:%s*(.+)$")
                end
                local prefix = compact:sub(1, position - 1)
                local level = prefix:match("%[([cC][pP]%d+)%]") or prefix:match("%[(%d+)%]")
                if body then
                    local sender = compact:sub(position, nextPosition - 1)
                    local direction = category == CHAT_CATEGORY_WHISPER_OUTGOING and "To " or ""
                    compact = direction .. sender .. ": " .. Trim(body:gsub("^|[rR]", "", 1))
                end
                return compact, clock, identity, kind, caption, level, GetPrefixClass(prefix)
            end
        end
    end
    return compact, clock
end

local function GetChannelGuild(category)
    if not IsGuildCategory(category) then return end
    local officer = category >= CHAT_CATEGORY_OFFICER_1
    local index = category - (officer and CHAT_CATEGORY_OFFICER_1 or CHAT_CATEGORY_GUILD_1) + 1
    if index <= GetNumGuilds() then
        local guildId = GetGuildId(index)
        if guildId and guildId > 0 then return guildId, officer end
    end
end

local function FormatLevel(level, champion)
    if level and level > 0 then
        return champion and champion > 0 and string.format("%d (CP %d)", level, champion) or tostring(level)
    end
end

local function FindSenderUnit(account, character)
    local function MatchesUnit(unit)
        return unit and unit ~= "" and ((account and GetUnitDisplayName(unit) == account)
            or (character and GetRawUnitName(unit) == character))
    end
    if MatchesUnit("player") then return "player" end
    for index = 1, GetGroupSize() do
        local unit = GetGroupUnitTagByIndex(index)
        if MatchesUnit(unit) then return unit end
    end
end

local function ReadSenderDetails(category, sender, kind, fromDisplayName)
    if not PLAYER_CATEGORIES[category] or category == CHAT_CATEGORY_WHISPER_OUTGOING then return end
    local account = type(fromDisplayName) == "string" and fromDisplayName ~= "" and fromDisplayName or nil
    local character
    if sender then
        if kind == DISPLAY_NAME_LINK_TYPE or IsDecoratedDisplayName(sender) then
            account = account or sender
        elseif kind == CHARACTER_LINK_TYPE then
            character = sender
        end
    end
    if account and not IsDecoratedDisplayName(account) then account = DecorateDisplayName(account) end
    if not account and not character then return end

    local details = {}
    local unit = FindSenderUnit(account, character)
    if unit then
        local role = GetGroupMemberSelectedRole(unit)
        details.role = role and role ~= LFG_ROLE_INVALID and GetString("SI_LFGROLE", role) or nil
        details.class = GetUnitClass(unit)
        details.level = FormatLevel(GetUnitLevel(unit), GetUnitChampionPoints(unit))
    end

    local channelGuild = GetChannelGuild(category)
    if account and channelGuild then
        local member = GetGuildMemberIndexFromDisplayName(channelGuild, account)
        if member then
            local _, _, rank = GetGuildMemberInfo(channelGuild, member)
            if rank then details.rank = GetGuildRankCustomName(channelGuild, rank) end
        end
    end
    if account and (not details.class or details.class == "") then
        for index = 1, GetNumGuilds() do
            local guild = channelGuild or GetGuildId(index)
            local member = GetGuildMemberIndexFromDisplayName(guild, account)
            if member then
                local hasCharacter, _, _, class, _, level, champion = GetGuildMemberCharacterInfo(guild, member)
                if hasCharacter then
                    details.class = class and class > 0 and GetClassName(GENDER_NEUTER, class) or nil
                    details.level = FormatLevel(level, champion)
                    break
                end
            end
            if channelGuild then break end
        end
    end
    return next(details) and details or nil
end

local function LoadHistory()
    local history = ZO_SavedVars:NewCharacterIdSettings(HISTORY_SAVED_VARIABLES, 1, nil, {}, GetWorldName())
    local stored = history.messages
    local messages = {}
    if type(stored) == "table" then
        local maxCategory = GetNumChatCategories()
        for index = math.max(1, #stored - MESSAGE_LIMIT + 1), #stored do
            local entry = stored[index]
            if type(entry) == "table" and type(entry.text) == "string" and entry.text ~= ""
                and type(entry.category) == "number" and entry.category >= 1 and entry.category <= maxCategory
                and entry.category == math.floor(entry.category) then
                local r, g, b = entry.r, entry.g, entry.b
                if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
                    r, g, b = GetChatCategoryColor(entry.category)
                end
                local timestamp = entry.timestamp
                if type(timestamp) ~= "number" or not (timestamp > 0 and timestamp < 4294967296) then
                    timestamp = nil
                end
                local details
                if type(entry.details) == "table" then
                    details = {}
                    for _, field in ipairs(DETAIL_FIELDS) do
                        if type(entry.details[field]) == "string" then details[field] = entry.details[field] end
                    end
                end
                messages[#messages + 1] = {
                    text = entry.text, timestamp = timestamp, category = entry.category,
                    r = r, g = g, b = b, details = details,
                }
            end
        end
    end
    history.messages = messages
    return messages
end

function chat:Initialize(root, settings, style)
    self.root, self.settings, self.style = root, settings, style
    self.messages, self.buttons, self.hiddenContainers = LoadHistory(), {}, {}
    settings.chatBox = settings.chatBox or {}
    self.saved = settings.chatBox

    local window = style.Control(root, CT_CONTROL, WIDTH, HEIGHT, 0, 0)
    self.control = window
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    self:Anchor()
    local colors = style.colors
    local frame = style.Backdrop(window, WIDTH, HEIGHT, 0, 0, colors.panel, colors.border)
    frame:ClearAnchors()
    frame:SetAnchorFill(window)
    style.RoundPanel(frame)
    self.frame = frame

    self.tabBar = style.Control(window, CT_CONTROL, 1, BUTTON_HEIGHT, 0, 0)
    self.plus, self.plusLabel = style.Button(self.tabBar, ICON_WIDTH, BUTTON_HEIGHT, 0, 0, function()
        self:OpenNewTabDialog()
    end, ICON_STYLE)
    self.plusLabel:SetText("+")
    self.more, self.moreLabel = style.Button(self.tabBar, ICON_WIDTH, BUTTON_HEIGHT, 0, 0, function()
        self:OpenOverflow()
    end, ICON_STYLE)
    self.moreLabel:SetText("…")
    self.filterButton, self.filterLabel = style.Button(self.tabBar, FILTER_WIDTH, BUTTON_HEIGHT, 0, 0, function()
        if self.filterTab then self:CloseFilters() else self:OpenFilters(self.saved.tabs[self.selected]) end
    end, BUTTON_STYLE)

    local emoteButton, emoteLabel = style.Button(self.tabBar, EMOTE_WIDTH, BUTTON_HEIGHT, 0, 0,
        function() self:OpenEmoteDialog() end, BUTTON_STYLE)
    self.emoteButton = emoteButton
    emoteLabel:SetText("Emotes")

    self:CreateMessageView(window)

    local composer = style.Backdrop(window, 1, 24, 0, 0, colors.panel, colors.border)
    self.composer = composer
    self.rename = self:CreateEdit(composer, "TabName")
    self.rename:SetMaxInputChars(28)
    self.rename:SetHidden(true)
    self.rename:SetHandler("OnEnter", function() self:FinishRename(true) end)
    self.rename:SetHandler("OnEscape", function() self:FinishRename(false) end)

    local target = {
        control = window,
        move = function(dx, dy)
            self.saved.position = {
                point = TOPLEFT, x = window:GetLeft() - root:GetLeft() + dx,
                y = window:GetTop() - root:GetTop() + dy,
            }
            self:Anchor()
        end,
        reset = function()
            self.saved.position = nil
            self:Anchor()
        end,
    }
    style.panels:EnableResize(target, "chat", function() self:ApplyAppearance() end)
    style.panels:Bind(frame, target)
    style.panels:AddCorners(frame)

    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", function(message, category, _, fromDisplayName, _, _, color)
        self:AddMessage(message, category, color, fromDisplayName)
    end)
end

function chat:CreateEdit(parent, suffix)
    local edit = WINDOW_MANAGER:CreateControl(NAME .. suffix, parent, CT_EDITBOX)
    edit:SetMouseEnabled(true)
    edit:SetEditEnabled(true)
    edit:SetPasteEnabled(true)
    edit:SetCopyEnabled(true)
    edit:SetMaxInputChars(350)
    return edit
end

function chat:Anchor()
    local position = not self.locked and self.saved.position
    local point = position and position.point or BOTTOMLEFT
    local x, y = self.style.Inset()
    self.style.Anchor(self.control, point, self.root, position and position.x or x, position and position.y or -y)
end

function chat:ApplyAppearance()
    if not self.active then return end
    local settings, panels = self.settings, self.style.panels
    local scale = panels:Scale("chat") * panels:ModeScale()
    local width, height = WIDTH, HEIGHT
    if self.locked then
        local column = self.style.DockWidth()
        scale = math.min(scale, column / 240)
        width = column / scale
        local defaultHeight = math.min(HEIGHT * 1.25, math.max(HEIGHT, self.root:GetHeight() * 0.5 / scale)) * 1.25
        local preferredHeight = defaultHeight * settings.geurtsyChatHeightPercent / 100 * scale
        height = math.min(self.style.DockHeight(preferredHeight), self.style.DockHeightLimit()) / scale
    end
    local fontSize = self.native:GetFontSizeFromSetting()
    local font = settings.showMatrixChatFont
        and string.format(self.style.font, fontSize) or self.native.primaryContainer:GetChatFontFormatString(fontSize)
    if self.font ~= font then
        self.font = font
        self.rename:SetFont(font)
    end
    local composerHeight = math.max(24, self.mounted.control:GetHeight() + 2 * COMPOSER_INSET)
    if self.composer:GetHeight() ~= composerHeight then self.composer:SetHeight(composerHeight) end
    local sides, top, bottom = settings.chatSidePadding, settings.chatTopPadding, settings.chatBottomPadding
    if scale ~= self.scale or width ~= self.width or height ~= self.height
        or sides ~= self.sides or top ~= self.top or bottom ~= self.bottom then
        self.scale, self.sides, self.top, self.bottom = scale, sides, top, bottom
        self.width, self.height = width, height
        self.control:SetScale(scale)
        self.control:SetDimensions(width, height)
        local window = self.control
        self.tabBar:SetWidth(width - 2 * sides)
        self.style.Anchor(self.tabBar, TOPLEFT, window, sides, top)
        self.composer:ClearAnchors()
        self.composer:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, sides, -bottom)
        self.composer:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -sides, -bottom)
        self.messageScroll:ClearAnchors()
        self.messageScroll:SetAnchor(TOPLEFT, self.tabBar, BOTTOMLEFT, 1, 5)
        self.messageScroll:SetAnchor(BOTTOMRIGHT, self.composer, TOPRIGHT, -1, -5)
        self.rename:ClearAnchors()
        self.rename:SetAnchor(TOPLEFT, self.composer, TOPLEFT, 6, 3)
        self.rename:SetAnchor(BOTTOMRIGHT, self.composer, BOTTOMRIGHT, -4, -3)
        self:LayoutTabs()
    end
    self:ResizeMessageRows(math.max(1, width - 2 * sides - 2), font)
    self:RefreshVisibility()
end

function chat:LoadTabs(native)
    if self.saved.tabs and #self.saved.tabs > 0 then return end
    local container = native.primaryContainer
    local tabs = {}
    local selected = container.tabGroup and container.tabGroup:GetClickedButton()
    for index = 1, math.min(#container.windows, TAB_LIMIT) do
        local filters = {}
        for category = 1, GetNumChatCategories() do
            if IsChatContainerTabCategoryEnabled(container.id, index, category) then filters[category] = true end
        end
        tabs[index] = {name = container:GetTabName(index), filters = filters}
        if selected == container.windows[index].tab then self.saved.selected = index end
    end
    if #tabs == 0 then tabs[1] = {name = "General"} end
    self.saved.tabs = tabs
end

function chat:LayoutTabs()
    local tabs = self.saved.tabs
    local rowWidth = self.width - 2 * self.sides
    local oneIcon = ICON_WIDTH + GAP
    local twoIcons = ICON_WIDTH + oneIcon
    local minTabsWidth = TAB_MIN_WIDTH + GAP + (#tabs > 1 and twoIcons or ICON_WIDTH)
    local fullLabel = rowWidth - EMOTE_WIDTH - GAP >= 340
    local filterWidth = fullLabel and FILTER_WIDTH or COMPACT_FILTER_WIDTH
    local available = rowWidth - filterWidth - EMOTE_WIDTH - 2 * GAP
    local actionY = 0
    if available < minTabsWidth then
        fullLabel = rowWidth >= FILTER_WIDTH + EMOTE_WIDTH + GAP
        available = rowWidth
        filterWidth = fullLabel and FILTER_WIDTH or COMPACT_FILTER_WIDTH
        actionY = BUTTON_HEIGHT + GAP
    end
    self.tabBar:SetHeight(BUTTON_HEIGHT + actionY)
    self.filterButton:SetWidth(filterWidth)
    self.filterButton:ClearAnchors()
    self.filterButton:SetAnchor(TOPRIGHT, self.tabBar, TOPRIGHT, 0, actionY)
    self.emoteButton:ClearAnchors()
    self.emoteButton:SetAnchor(TOPRIGHT, self.filterButton, TOPLEFT, -GAP, 0)
    self.filterLabel:SetText(fullLabel and "Filter Channels" or "Filters")
    local slots = #tabs
    local width = math.floor((available - ICON_WIDTH) / slots) - GAP
    local overflow = width < TAB_MIN_WIDTH
    if overflow then
        slots = math.max(1, math.floor((available - twoIcons) / (TAB_MIN_WIDTH + GAP)))
        width = math.floor((available - twoIcons) / slots) - GAP
    end
    width = math.min(TAB_MAX_WIDTH, width)
    local first = math.max(1, math.min(self.selected - slots + 1, #tabs - slots + 1))
    local x = 0
    for slot = 1, slots do
        local entry = self.buttons[slot]
        if not entry then
            entry = {}
            entry.button, entry.label = self.style.Button(self.tabBar, width, BUTTON_HEIGHT, 0, 0, function()
                self:SelectTab(entry.index)
            end, BUTTON_STYLE)
            entry.button:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
            entry.button:SetHandler("OnMouseUp", function(button, mouseButton, inside)
                if inside and mouseButton == MOUSE_BUTTON_INDEX_RIGHT then self:OpenTabMenu(button, entry.index) end
            end)
            self.buttons[slot] = entry
        end
        local index = first + slot - 1
        entry.index = index
        entry.button:SetWidth(width)
        self.style.Anchor(entry.button, TOPLEFT, self.tabBar, x, 0)
        self.style.Color(entry.label, index == self.selected and self.style.colors.gold or self.style.colors.text)
        entry.label:SetText(tabs[index].name)
        entry.button:SetHidden(false)
        x = x + width + GAP
    end
    for slot = slots + 1, #self.buttons do self.buttons[slot].button:SetHidden(true) end
    self.style.Anchor(self.plus, TOPLEFT, self.tabBar, x, 0)
    self.plus:SetEnabled(#tabs < TAB_LIMIT)
    self.style.Anchor(self.more, TOPLEFT, self.tabBar, x + oneIcon, 0)
    self.more:SetHidden(not overflow)
end

function chat:SelectTab(index)
    self:CloseChannelPicker()
    self.selected, self.saved.selected = index, index
    self:LayoutTabs()
    self:RenderMessages()
    if self.filterTab then self:OpenFilters(self.saved.tabs[index]) end
end

function chat:OpenOverflow()
    ClearMenu()
    for index, tab in ipairs(self.saved.tabs) do
        AddMenuItem(tab.name, function() self:SelectTab(index) end)
    end
    ShowMenu(self.more)
end

function chat:OpenTabMenu(button, index)
    local tabs = self.saved.tabs
    local tab = tabs[index]
    ClearMenu()
    AddMenuItem("Rename tab", function() self:BeginRename(index) end)
    AddMenuItem("Filter Channels", function() self:OpenFilters(tab) end)
    if #tabs > 1 then
        AddMenuItem("Remove tab", function()
            table.remove(tabs, index)
            local selected = self.selected > index and self.selected - 1 or self.selected
            self:SelectTab(math.min(selected, #tabs))
        end)
    end
    ShowMenu(button)
end

local function FilterSections()
    return {
        {name = "Channels", first = CHAT_CATEGORY_HEADER_CHANNELS, last = CHAT_CATEGORY_HEADER_COMBAT - 1,
            excludeGuilds = true},
        {name = "Guilds", first = CHAT_CATEGORY_GUILD_1, last = CHAT_CATEGORY_OFFICER_5},
        {name = "Combat and rewards", first = CHAT_CATEGORY_HEADER_COMBAT, last = GetNumChatCategories()},
    }
end

local function BuildFilterRows(style, scroll, rows, sections, width, rowHeight, fontSize, toggle)
    local colors = style.colors
    ZO_Scroll_SetUseFadeGradient(scroll, false)
    local body = scroll:GetNamedChild("ScrollChild")
    body:SetResizeToFitPadding(0, 4)
    local y = 0
    for _, section in ipairs(sections) do
        local heading = style.Label(body, width, rowHeight, 0, y, fontSize, colors.gold, nil, true, true)
        heading:SetText(section.name)
        y = y + rowHeight + 4
        for category = section.first, section.last do
            local name = GetString("SI_CHATCHANNELCATEGORIES", category)
            if name ~= "" and not (section.excludeGuilds and IsGuildCategory(category))
                and not IsChannelCategoryCommunicationRestricted(category) then
                local _, check = style.Button(body, rowHeight + 2, rowHeight, 0, y, function() toggle(category) end,
                    ICON_STYLE)
                local labelX = rowHeight + 10
                local label = style.Label(body, width - labelX, rowHeight, labelX, y, fontSize, colors.text,
                    nil, false, true)
                label:SetText(name)
                label:SetDrawLayer(DL_TEXT)
                label:SetMouseEnabled(true)
                style.Hover(label)
                label:SetHandler("OnMouseUp", function(_, mouseButton, inside)
                    if inside and mouseButton == MOUSE_BUTTON_INDEX_LEFT then toggle(category) end
                end)
                rows[#rows + 1] = {category = category, check = check, label = label, name = name}
                y = y + rowHeight + 4
            end
        end
        y = y + 6
    end
end

local function RefreshFilterRows(rows, tab)
    for _, row in ipairs(rows) do
        row.check:SetText(Matches(tab, row.category) and "✓" or "")
        local guildId, officer = GetChannelGuild(row.category)
        local name = guildId and GetGuildName(guildId)
        row.label:SetText(name and (officer and name .. " (Officer)" or name) or row.name)
    end
end

local function ToggleChannel(tab, category)
    local enabled = Matches(tab, category)
    local filters = tab.filters
    if not filters then
        filters = {}
        for id = 1, GetNumChatCategories() do filters[id] = true end
    end
    filters[category] = not enabled or nil
    return filters
end

function chat:CreateFilterPanel()
    local style, colors = self.style, self.style.colors
    local width, height, inset = 328, 344, 12
    local panel = style.Control(self.control, CT_CONTROL, width, height, 0, 0)
    panel:SetDrawTier(DT_HIGH)
    panel:SetClampedToScreen(true)
    panel:SetMouseEnabled(true)
    panel:SetHidden(true)
    self.filterPanel = panel
    local frame = style.Backdrop(panel, width, height, 0, 0, colors.panel, colors.border)
    style.RoundPanel(frame)

    local title = style.Label(panel, width - 2 * inset, 21, inset, 8, 15, colors.gold, nil, true, true)
    title:SetText("Filter Channels")
    self.filterTabName = style.Label(panel, width - 2 * inset, 18, inset, 29, 12, colors.text, nil, false, true)

    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "FilterScroll", panel, "ZO_ScrollContainer")
    scroll:ClearAnchors()
    scroll:SetAnchor(TOPLEFT, panel, TOPLEFT, inset, 53)
    scroll:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -inset, -49)
    self.filterScroll = scroll
    self.filterRows = {}
    BuildFilterRows(style, scroll, self.filterRows, FilterSections(), width - 2 * inset - 20, 26, 13,
        function(category)
            if self.filterTab then self:SetChannelFilters(ToggleChannel(self.filterTab, category)) end
        end)

    local footerY = height - BUTTON_HEIGHT - inset
    local _, all = style.Button(panel, 72, BUTTON_HEIGHT, inset, footerY, function()
        self:SetChannelFilters(nil)
    end, BUTTON_STYLE)
    all:SetText("All")
    local _, none = style.Button(panel, 72, BUTTON_HEIGHT, inset + 78, footerY, function()
        self:SetChannelFilters({})
    end, BUTTON_STYLE)
    none:SetText("None")
    local _, done = style.Button(panel, 78, BUTTON_HEIGHT, width - inset - 78, footerY, function()
        self:CloseFilters()
    end, BUTTON_STYLE)
    done:SetText("Done")
end

function chat:OpenFilters(tab)
    self:CloseChannelPicker()
    if not self.filterPanel then self:CreateFilterPanel() end
    self.filterTab = tab
    self.filterTabName:SetText(tab.name)
    local scale = self.control:GetScale()
    local above = self.control:GetTop() - self.root:GetTop()
    local point, relative, offset = BOTTOMLEFT, TOPLEFT, -GAP
    if above < self.filterPanel:GetHeight() * scale
        and above < self.root:GetBottom() - self.control:GetBottom() then
        point, relative, offset = TOPLEFT, BOTTOMLEFT, GAP
    end
    self.filterPanel:ClearAnchors()
    self.filterPanel:SetAnchor(point, self.control, relative, 0, offset)
    self.filterPanel:SetHidden(false)
    ZO_Scroll_ResetToTop(self.filterScroll)
    RefreshFilterRows(self.filterRows, tab)
end

function chat:CloseFilters()
    self.filterTab = nil
    if self.filterPanel then self.filterPanel:SetHidden(true) end
end

function chat:SetChannelFilters(filters)
    local tab = self.filterTab
    if not tab then return end
    tab.filters = filters
    if tab == self.saved.tabs[self.selected] then self:RenderMessages() end
    RefreshFilterRows(self.filterRows, tab)
end

local function CreateCenteredDialog(style, suffix, width, height)
    local colors = style.colors
    local window = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. suffix, GuiRoot, "ZO_CustomDialogFrame")
    window:SetResizeToFitDescendents(false)
    window:GetNamedChild("BG"):SetHidden(true)
    local content = style.Control(window, CT_CONTROL, width, height, 0, 0)
    style.Anchor(content, CENTER, window, 0, 0)
    local background = style.Backdrop(content, width, height, 0, 0, colors.panel, colors.border)
    style.RoundPanel(background)

    local function FitToScreen()
        local availableWidth = math.max(1, GuiRoot:GetWidth() - 32)
        local availableHeight = math.max(1, GuiRoot:GetHeight() - 32)
        local scale = math.min(1, availableWidth / width, availableHeight / height)
        content:SetScale(scale)
        window:SetDimensions(width * scale, height * scale)
    end
    window:RegisterForEvent(EVENT_SCREEN_RESIZED, FitToScreen)
    return window, content, FitToScreen
end

function chat:CreateNewTabDialog()
    local style, colors = self.style, self.style.colors
    local width, inset, columnGap = 936, 24, 16
    local nameY, listY, footerY, footerHeight = 70, 130, 584, 42
    local window, content, FitToScreen = CreateCenteredDialog(style, "NewTab", width, 650)
    local title = style.Label(content, width - 2 * inset, 34, inset, 20, 24, colors.gold, nil, true, true)
    title:SetText("New Chat Tab")
    local nameLabel = style.Label(content, 100, 40, inset, nameY, 16, colors.text, nil, true, true)
    nameLabel:SetText("Tab name")
    local field = style.Backdrop(content, width - 2 * inset - 104, 40, inset + 104, nameY,
        colors.counterBackground, colors.border)
    style.RoundPanel(field)
    local edit = self:CreateEdit(field, "NewTabName")
    edit:SetAnchor(TOPLEFT, field, TOPLEFT, 10, 3)
    edit:SetAnchor(BOTTOMRIGHT, field, BOTTOMRIGHT, -10, -3)
    edit:SetFont(string.format(style.font, 16))
    edit:SetMaxInputChars(28)

    local rows, scrolls = {}, {}
    local function SetDraftFilters(filters)
        local draft = window.data
        if draft then
            draft.filters = filters
            RefreshFilterRows(rows, draft)
        end
    end
    local function ToggleDraftChannel(category)
        if window.data then SetDraftFilters(ToggleChannel(window.data, category)) end
    end

    local columnWidth = math.floor((width - 2 * inset - 2 * columnGap) / 3)
    local columnHeight = footerY - listY - 16
    for index, section in ipairs(FilterSections()) do
        local x = inset + (index - 1) * (columnWidth + columnGap)
        local back = style.Backdrop(content, columnWidth, columnHeight, x, listY,
            colors.counterBackground, colors.border)
        style.RoundPanel(back)
        local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "NewTabFilters" .. index, content,
            "ZO_ScrollContainer")
        scroll:SetDimensions(columnWidth - 20, columnHeight - 20)
        style.Anchor(scroll, TOPLEFT, content, x + 10, listY + 10)
        BuildFilterRows(style, scroll, rows, {section}, columnWidth - 40, 32, 16, ToggleDraftChannel)
        scrolls[index] = scroll
    end

    local function Cancel()
        ZO_Dialogs_ReleaseDialog(NEW_TAB_DIALOG)
    end
    local function Create()
        local draft = window.data
        local name = Trim(edit:GetText())
        local tabs = self.saved.tabs
        if draft and self.active and name ~= "" and #tabs < TAB_LIMIT
            and ZO_Dialogs_ReleaseDialogOnButtonPress(NEW_TAB_DIALOG) then
            local index = #tabs + 1
            tabs[index] = {name = name, filters = draft.filters}
            self:SelectTab(index)
        end
    end
    local controls = {stretch = true, fontSize = 16}
    local _, all = style.Button(content, 128, footerHeight, inset, footerY,
        function() SetDraftFilters(nil) end, controls)
    all:SetText("Select All")
    local _, none = style.Button(content, 128, footerHeight, inset + 140, footerY,
        function() SetDraftFilters({}) end, controls)
    none:SetText("Clear All")
    local _, cancel = style.Button(content, 110, footerHeight, width - inset - 134 - 122, footerY,
        Cancel, controls)
    cancel:SetText(GetString(SI_DIALOG_CANCEL))
    local create, createLabel = style.Button(content, 134, footerHeight, width - inset - 134, footerY,
        Create, {stretch = true, fontSize = 16, border = colors.green})
    createLabel:SetText("Create Tab")
    edit:SetHandler("OnTextChanged", function(control) create:SetEnabled(Trim(control:GetText()) ~= "") end)
    edit:SetHandler("OnEscape", Cancel)
    edit:SetHandler("OnEnter", Create)

    ZO_Dialogs_RegisterCustomDialog(NEW_TAB_DIALOG, {
        customControl = window,
        setup = function(_, draft)
            FitToScreen()
            edit:SetText(GetString(SI_CHAT_DIALOG_NEW_TAB))
            create:SetEnabled(Trim(edit:GetText()) ~= "")
            RefreshFilterRows(rows, draft)
            for _, scroll in ipairs(scrolls) do ZO_Scroll_ResetToTop(scroll) end
        end,
        finishedCallback = function(control)
            edit:LoseFocus()
            control.data = nil
        end,
    })
    self.newTabDialog, self.newTabEdit = window, edit
end

function chat:OpenNewTabDialog()
    if not self.active or #self.saved.tabs >= TAB_LIMIT or ZO_Dialogs_IsShowingDialog() then return end
    self:CloseChannelPicker()
    ClearMenu()
    self:CloseFilters()
    self:FinishRename(false)
    if self.native:IsTextEntryOpen() then self.native:CloseTextEntry(true) end
    self:HideMessageTooltip()
    if not self.newTabDialog then self:CreateNewTabDialog() end
    if ZO_Dialogs_ShowDialog(NEW_TAB_DIALOG, {}) then
        local edit = self.newTabEdit
        edit:TakeFocus()
        edit:SetSelection(0, zo_strlen(edit:GetText()))
    end
end

local function IsEmoteAvailable(index)
    if not index or index < 1 then return false end
    local collectibleId = GetEmoteCollectibleId(index)
    if collectibleId and collectibleId > 0 then return IsCollectibleUnlocked(collectibleId), true end
    return true, false
end

local function ReadEmotes()
    local emotes, categories = {}, {}
    for index = 1, GetNumEmotes() do
        local commands, category, id, name = GetEmoteInfo(index)
        local command = commands and commands:match("%S+")
        local available, collectible = IsEmoteAvailable(index)
        if command and available then
            name = name ~= "" and zo_strformat(SI_PLAYER_EMOTE_NAME, name) or command
            if not categories[category] then
                local categoryName = GetString("SI_EMOTECATEGORY", category)
                categories[category] = categoryName and categoryName ~= "" and categoryName or "Other"
            end
            emotes[#emotes + 1] = {
                id = id, name = name, command = command, sortName = zo_strlower(name),
                search = zo_strlower(name .. " " .. commands), category = category, collectible = collectible,
            }
        end
    end
    table.sort(emotes, function(left, right)
        if left.sortName == right.sortName then return left.command < right.command end
        return left.sortName < right.sortName
    end)
    return emotes, categories
end

function chat:CreateEmoteDialog()
    local style, colors = self.style, self.style.colors
    if type(self.saved.emoteFavourites) ~= "table" then self.saved.emoteFavourites = {} end
    local favourites = self.saved.emoteFavourites
    local width, inset, visibleRows, rowHeight, rowStep = 936, 24, 12, 34, 40
    local listY, listX, sidebarWidth = 112, 258, 210
    local listHeight = (visibleRows - 1) * rowStep + rowHeight
    local footerY = listY + listHeight + 14
    local resultsWidth = width - listX - inset
    local starWidth, scrollbarWidth = 44, 22
    local rowWidth = resultsWidth - starWidth - scrollbarWidth - GAP
    local window, content, FitToScreen = CreateCenteredDialog(style, "EmotePicker", width, footerY + 60)
    local title = style.Label(content, sidebarWidth, 42, inset, 16, 24, colors.gold, nil, true, true)
    title:SetText("Emotes")
    local categoryTitle = style.Label(content, sidebarWidth, 36, inset, 65, 15, colors.gold, nil, true, true)
    categoryTitle:SetText("Categories")

    local searchFrame = style.Backdrop(content, resultsWidth, 42, listX, 16, colors.counterBackground,
        colors.border)
    local search = self:CreateEdit(searchFrame, "EmoteSearch")
    search:SetAnchor(TOPLEFT, searchFrame, TOPLEFT, 10, 2)
    search:SetAnchor(BOTTOMRIGHT, searchFrame, BOTTOMRIGHT, -10, -2)
    search:SetFont(string.format(style.font, 16))
    search:SetDefaultText("Search emote name or command")

    local categoryScroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "EmoteCategories", content,
        "ZO_ScrollContainer")
    categoryScroll:SetDimensions(sidebarWidth, listHeight)
    style.Anchor(categoryScroll, TOPLEFT, content, inset, listY)
    ZO_Scroll_SetUseFadeGradient(categoryScroll, false)
    local categoryBody = categoryScroll:GetNamedChild("ScrollChild")

    local slider = style.Control(content, CT_SLIDER, 14, listHeight, width - inset - 14, listY)
    slider:SetOrientation(ORIENTATION_VERTICAL)
    slider:SetValueStep(1)
    slider:SetThumbFlushWithExtents(true)
    slider:SetMouseEnabled(true)
    local thumb = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
    slider:SetThumbTexture(thumb, thumb, thumb, 10, 15, 0, 0, 1, 1)
    style.Color(slider:GetThumbTextureControl(), colors.green)
    local empty = style.Label(content, resultsWidth, rowHeight, listX, listY + (listHeight - rowHeight) / 2,
        16, colors.text, TEXT_ALIGN_CENTER, false, true)
    local count = style.Label(content, resultsWidth - 110, 36, listX, footerY, 14, colors.muted, nil, false, true)

    local activeCategory, activeFilter = nil, "all"
    local emotes, matches, rows, categoryButtons, filterButtons = {}, {}, {}, {}, {}
    local function HideStarTooltip(button)
        if InformationTooltip:GetOwner() == button then ZO_Tooltips_HideTextTooltip() end
    end
    local function Render(offset)
        offset = math.floor(offset)
        for index, row in ipairs(rows) do
            local emote = matches[offset + index]
            if row.emote ~= emote then HideStarTooltip(row.star) end
            row.emote = emote
            row.button:SetHidden(not emote)
            row.star:SetHidden(not emote)
            if emote then
                local favourite = favourites[tostring(emote.id)] == true
                row.name:SetText(emote.name)
                row.command:SetText(emote.command)
                style.Color(row.starIcon, favourite and colors.gold or colors.muted)
                row.starIcon:SetAlpha(favourite and 1 or 0.55)
            end
        end
        empty:SetHidden(#matches > 0)
    end
    local function Scroll(_, delta)
        slider:SetValue(zo_clamp(slider:GetValue() - delta, 0, math.max(0, #matches - visibleRows)))
    end
    local function Filter(resetScroll)
        local query = zo_strlower(Trim(search:GetText()))
        matches = {}
        for _, emote in ipairs(emotes) do
            local matchesFilter = activeFilter == "all"
                or (activeFilter == "favourites" and favourites[tostring(emote.id)] == true)
                or (activeFilter == "builtIn" and not emote.collectible)
                or (activeFilter == "collectibles" and emote.collectible)
            if matchesFilter and (not activeCategory or emote.category == activeCategory)
                and emote.search:find(query, 1, true) then
                matches[#matches + 1] = emote
            end
        end
        local maxOffset = math.max(0, #matches - visibleRows)
        local offset = resetScroll and 0 or math.min(slider:GetValue(), maxOffset)
        slider:SetMinMax(0, math.max(1, maxOffset))
        slider:SetValue(offset)
        slider:SetHidden(maxOffset == 0)
        empty:SetText(activeFilter == "favourites" and "No favourites match these filters" or "No matching emotes")
        count:SetText(string.format("%d %s", #matches, #matches == 1 and "emote" or "emotes"))
        Render(offset)
    end
    local function UpdateCategorySelection()
        for _, entry in ipairs(categoryButtons) do
            style.Color(entry.label, entry.category == activeCategory and colors.gold or colors.text)
        end
    end
    local function RebuildCategories(categories)
        if activeCategory and not categories[activeCategory] then activeCategory = nil end
        local choices = {}
        for category, name in pairs(categories) do
            choices[#choices + 1] = {category = category, name = name}
        end
        table.sort(choices, function(left, right)
            if left.name == right.name then return left.category < right.category end
            return zo_strlower(left.name) < zo_strlower(right.name)
        end)
        table.insert(choices, 1, {name = "All Categories"})
        for index, choice in ipairs(choices) do
            local entry = categoryButtons[index]
            if not entry then
                entry = {}
                entry.button, entry.label = style.Button(categoryBody, sidebarWidth - 20, 32, 0, (index - 1) * 37,
                    function()
                        activeCategory = entry.category
                        UpdateCategorySelection()
                        Filter(true)
                    end, BUTTON_STYLE)
                categoryButtons[index] = entry
            end
            entry.category = choice.category
            entry.label:SetText(choice.name)
            entry.button:SetHidden(false)
            entry.button:SetExcludeFromResizeToFitExtents(false)
        end
        for index = #choices + 1, #categoryButtons do
            local button = categoryButtons[index].button
            button:SetHidden(true)
            button:SetExcludeFromResizeToFitExtents(true)
        end
        UpdateCategorySelection()
    end
    local function RefreshEmotes()
        local categories
        emotes, categories = ReadEmotes()
        RebuildCategories(categories)
        Filter(false)
    end
    local function Cancel()
        ZO_Dialogs_ReleaseDialog(EMOTE_DIALOG)
    end

    local filterX = listX
    local filters = {
        {id = "all", name = "All", width = 76},
        {id = "favourites", name = "Favourites", width = 124},
        {id = "builtIn", name = "Built-in", width = 108},
        {id = "collectibles", name = "Collectibles", width = 132},
    }
    for _, filter in ipairs(filters) do
        local _, label = style.Button(content, filter.width, 34, filterX, 65, function()
            activeFilter = filter.id
            for id, buttonLabel in pairs(filterButtons) do
                style.Color(buttonLabel, id == activeFilter and colors.gold or colors.text)
            end
            Filter(true)
        end, BUTTON_STYLE)
        label:SetText(filter.name)
        style.Color(label, filter.id == activeFilter and colors.gold or colors.text)
        filterButtons[filter.id] = label
        filterX = filterX + filter.width + 8
    end
    local list = style.Control(content, CT_CONTROL, resultsWidth, listHeight, listX, listY)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", Scroll)
    slider:SetHandler("OnMouseWheel", Scroll)
    slider:SetHandler("OnValueChanged", function(_, offset) Render(offset) end)

    for slot = 1, visibleRows do
        local row, y = {}, (slot - 1) * rowStep
        row.button, row.name = style.Button(list, rowWidth, rowHeight, 0, y, function()
            local emote = row.emote
            local index = emote and GetEmoteIndex(emote.id)
            if IsEmoteAvailable(index) and ZO_Dialogs_ReleaseDialogOnButtonPress(EMOTE_DIALOG) then
                PlayEmoteByIndex(index)
            end
        end, {stretch = true, fontSize = 15})
        row.button:SetHandler("OnMouseWheel", Scroll)
        row.name:ClearAnchors()
        row.name:SetAnchor(TOPLEFT, row.button, TOPLEFT, 12, 0)
        row.name:SetWidth(rowWidth - 220)
        row.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        row.command = style.Label(row.button, 190, rowHeight, rowWidth - 202, 0, 13, colors.muted,
            TEXT_ALIGN_RIGHT, false, true)
        row.command:SetDrawLayer(DL_TEXT)
        row.star = style.Button(list, starWidth, rowHeight, rowWidth + GAP, y, function()
            local emote = row.emote
            if not emote or not ZO_Dialogs_IsShowing(EMOTE_DIALOG)
                or not IsEmoteAvailable(GetEmoteIndex(emote.id)) then return end
            local key = tostring(emote.id)
            favourites[key] = favourites[key] ~= true or nil
            HideStarTooltip(row.star)
            Filter(false)
        end, BUTTON_STYLE)
        row.starIcon = style.Control(row.star, CT_TEXTURE, 21, 21, 0, 0)
        style.Anchor(row.starIcon, CENTER, row.star, 0, 0)
        row.starIcon:SetTexture("EsoUI/Art/Collections/Favorite_StarOnly.dds")
        row.starIcon:SetDrawLayer(DL_TEXT)
        row.starIcon:SetMouseEnabled(false)
        ZO_PostHookHandler(row.star, "OnMouseEnter", function(control)
            if not row.emote then return end
            local isFavourite = favourites[tostring(row.emote.id)] == true
            local hint = isFavourite and "Remove from Favourites" or "Add to Favourites"
            ZO_Tooltips_ShowTextTooltip(control, TOP, hint)
        end)
        ZO_PostHookHandler(row.star, "OnMouseExit", HideStarTooltip)
        row.star:SetHandler("OnMouseWheel", Scroll)
        rows[slot] = row
    end
    local _, close = style.Button(content, 94, 36, width - inset - 94, footerY, Cancel, BUTTON_STYLE)
    close:SetText(GetString(SI_DIALOG_CLOSE))
    search:SetHandler("OnTextChanged", function() Filter(true) end)
    search:SetHandler("OnEscape", Cancel)

    ZO_Dialogs_RegisterCustomDialog(EMOTE_DIALOG, {
        customControl = window,
        setup = function()
            FitToScreen()
            search:SetText("")
            slider:SetValue(0)
            RefreshEmotes()
            ZO_Scroll_ResetToTop(categoryScroll)
        end,
        finishedCallback = function()
            search:LoseFocus()
            for _, row in ipairs(rows) do HideStarTooltip(row.star) end
        end,
    })
    PLAYER_EMOTE_MANAGER:RegisterCallback("EmoteListUpdated", function()
        if ZO_Dialogs_IsShowing(EMOTE_DIALOG) then RefreshEmotes() end
    end)
    self.emoteDialog, self.emoteSearch = window, search
end

function chat:OpenEmoteDialog()
    if not self.active or ZO_Dialogs_IsShowingDialog() then return end
    ClearMenu()
    self:CloseChannelPicker()
    self:CloseFilters()
    self:FinishRename(false)
    self:HideMessageTooltip()
    if self.native:IsTextEntryOpen() then self.native:CloseTextEntry(true) end
    if not self.emoteDialog then self:CreateEmoteDialog() end
    if ZO_Dialogs_ShowDialog(EMOTE_DIALOG) then self.emoteSearch:TakeFocus() end
end

function chat:BeginRename(index)
    self:CloseFilters()
    if self.native:IsTextEntryOpen() then self.native:CloseTextEntry(true) end
    self.renaming = index
    self.mounted.control:SetHidden(true)
    local name = self.saved.tabs[index].name
    self.rename:SetText(name)
    self.rename:SetHidden(false)
    self.rename:TakeFocus()
    self.rename:SetSelection(0, zo_strlen(name))
end

function chat:FinishRename(accept)
    local index = self.renaming
    if not index then return end
    local name = Trim(self.rename:GetText())
    self.renaming = nil
    self.rename:LoseFocus()
    self.rename:SetHidden(true)
    self.mounted.control:SetHidden(false)
    if accept and name ~= "" then
        self.saved.tabs[index].name = name
        self:SelectTab(index)
    end
end

function chat:CreateMessageView(window)
    local scroll = WINDOW_MANAGER:CreateControl(NAME .. "Messages", window, CT_SCROLL)
    self.messageScroll = scroll
    self.messageBody = self.style.Control(scroll, CT_CONTROL, 1, 1, 0, 0)
    self.messageRows, self.freeRows = {}, {}
    self.messageHeight, self.followLatest = 0, true
    scroll:SetScrollBounding(SCROLL_BOUNDING_CONTAINED)
    scroll:SetMouseEnabled(true)
    scroll:SetHandler("OnMouseWheel", function(_, delta) self:ScrollMessages(delta) end)
    scroll:SetHandler("OnRectHeightChanged", function() self:SyncMessageExtent() end)
    scroll:SetHandler("OnScrollExtentsChanged", function()
        if self.followLatest then scroll:SetVerticalScroll(scroll:GetVerticalScrollExtent()) end
    end)
    scroll:SetHandler("OnEffectivelyHidden", function() self:HideMessageTooltip() end)
end

function chat:HideMessageTooltip(row)
    local owner = self.hoveredMessage
    if owner and (not row or owner == row) then
        if InformationTooltip:GetOwner() == owner then ClearTooltip(InformationTooltip) end
        self.hoveredMessage = nil
    end
end

function chat:ShowMessageTooltip(row)
    self:RefreshVisibility()
    local record = row.record
    if not record or self.messageScroll:IsControlHidden() then return end
    self:HideMessageTooltip()
    self.hoveredMessage = row

    local tooltip = InformationTooltip
    InitializeTooltip(tooltip, row, LEFT, 10, 0, RIGHT)
    local _, clock, _, _, sender, level, class = GetMessageParts(record.text, record.category)
    local guildId, officer = GetChannelGuild(record.category)
    local channel = guildId and GetGuildName(guildId) or GetString("SI_CHATCHANNELCATEGORIES", record.category)
    if guildId and officer then channel = channel .. " (Officer)" end
    if sender and sender ~= "" then tooltip:AddLine(sender, "ZoFontWinH5") end
    if channel and channel ~= "" then tooltip:AddLine(channel, "ZoFontGame") end
    if not clock and record.timestamp then clock = os.date("%H:%M:%S", record.timestamp) end
    if clock then tooltip:AddLine("Time: " .. clock, "ZoFontGame") end

    local details = record.details or {}
    if details.role then tooltip:AddLine("Role: " .. details.role, "ZoFontGame") end
    class = details.class or class
    if class and class ~= "" then tooltip:AddLine("Class: " .. class, "ZoFontGame") end
    level = details.level or level
    if level then tooltip:AddLine("Level: " .. level, "ZoFontGame") end
    if details.rank then tooltip:AddLine("Guild rank: " .. details.rank, "ZoFontGame") end
end

function chat:ScrollMessages(delta)
    self:HideMessageTooltip()
    local scroll = self.messageScroll
    local extent = scroll:GetVerticalScrollExtent()
    local offset = zo_clamp(scroll:GetVerticalScroll() - delta * 44, 0, extent)
    self.followLatest = offset >= extent - 1
    scroll:SetVerticalScroll(offset)
end

function chat:SyncMessageExtent()
    local body, scroll = self.messageBody, self.messageScroll
    local offset = math.max(0, scroll:GetHeight() / scroll:GetScale() - self.messageHeight)
    if self.messageInset ~= offset then
        self.messageInset = offset
        self.style.Anchor(body, TOPLEFT, scroll, 0, offset)
    end
    local height = math.max(1, self.messageHeight)
    if self.bodyHeight ~= height then
        self.bodyHeight = height
        body:SetHeight(height)
    end
    if self.followLatest then scroll:SetVerticalScroll(scroll:GetVerticalScrollExtent()) end
end

function chat:SizeMessageRow(row)
    row:SetFont(self.messageFont)
    row:SetWidth(self.messageWidth)
    row:SetHeight(0)
    local lineHeight = row:GetFontHeight()
    row.messageHeight = math.ceil(math.max(lineHeight, row:GetTextHeight(), row:GetNumLines() * lineHeight)) + 2
    row:SetHeight(row.messageHeight)
    self.messageHeight = self.messageHeight + row.messageHeight
end

function chat:ResizeMessageRows(width, font)
    if width == self.messageWidth and font == self.messageFont then return end
    self:HideMessageTooltip()
    self.messageWidth, self.messageFont = width, font
    self.messageBody:SetWidth(width)
    self.messageHeight = 0
    for _, row in ipairs(self.messageRows) do self:SizeMessageRow(row) end
    self:SyncMessageExtent()
end

function chat:AddMessageRow(record, message)
    local row = table.remove(self.freeRows)
    if not row then
        row = WINDOW_MANAGER:CreateControl(nil, self.messageBody, CT_LABEL)
        row:SetMouseEnabled(true)
        row:SetLinkEnabled(true)
        row:SetVerticalAlignment(TEXT_ALIGN_TOP)
        row:SetDrawLayer(DL_TEXT)
        row:SetHandler("OnLinkMouseUp", function(control, _, link, button)
            self:HideMessageTooltip(control)
            ZO_LinkHandler_OnLinkMouseUp(link, button, control)
        end)
        row:SetHandler("OnMouseEnter", function(control) self:ShowMessageTooltip(control) end)
        row:SetHandler("OnMouseExit", function(control) self:HideMessageTooltip(control) end)
        row:SetHandler("OnMouseWheel", function(_, delta) self:ScrollMessages(delta) end)
    end

    local rows = self.messageRows
    local previous = rows[#rows]
    row:ClearAnchors()
    row:SetAnchor(TOPLEFT, previous or self.messageBody, previous and BOTTOMLEFT or TOPLEFT, 0, 0)
    row.record = record
    row:SetColor(record.r, record.g, record.b, 1)
    row:SetText(message or GetMessageParts(record.text, record.category))
    self:SizeMessageRow(row)
    rows[#rows + 1] = row
    row:SetHidden(false)
end

function chat:ReleaseMessageRow(row)
    self:HideMessageTooltip(row)
    row:SetHidden(true)
    row:ClearAnchors()
    row.record = nil
    self.freeRows[#self.freeRows + 1] = row
end

function chat:AddMessage(message, category, color, fromDisplayName)
    if not self.settings.enabled or not self.settings.showMatrixChat or self.settings.hudTheme ~= "matrix" then return end
    if type(message) ~= "string" or message == "" then return end
    category = category or CHAT_CATEGORY_SYSTEM
    local r, g, b
    if color then r, g, b = color:UnpackRGB() else r, g, b = GetChatCategoryColor(category) end
    local compact, _, sender, kind = GetMessageParts(message, category)
    local details = ReadSenderDetails(category, sender, kind, fromDisplayName)
    local record = {
        text = message, timestamp = GetTimeStamp(), category = category, r = r, g = g, b = b, details = details,
    }
    local messages, rows = self.messages, self.messageRows
    local removedHeight
    if #messages >= MESSAGE_LIMIT then
        local oldest = table.remove(messages, 1)
        if rows[1] and rows[1].record == oldest then
            local first = table.remove(rows, 1)
            removedHeight = first.messageHeight
            self.messageHeight = self.messageHeight - removedHeight
            if rows[1] then self.style.Anchor(rows[1], TOPLEFT, self.messageBody, 0, 0) end
            self:ReleaseMessageRow(first)
        end
    end
    messages[#messages + 1] = record
    local visible = self.active and Matches(self.saved.tabs[self.selected], category)
    if visible then self:AddMessageRow(record, compact) end
    if visible or removedHeight then
        local scroll = self.messageScroll
        local offset = scroll:GetVerticalScroll()
        self:SyncMessageExtent()
        if removedHeight and not self.followLatest then scroll:SetVerticalScroll(math.max(0, offset - removedHeight)) end
    end
    if visible and self.onCombatMessage then self.onCombatMessage(compact, r, g, b) end
end

function chat:RenderMessages()
    local tab = self.saved.tabs[self.selected]
    self:HideMessageTooltip()
    for index = #self.messageRows, 1, -1 do
        self:ReleaseMessageRow(table.remove(self.messageRows))
    end
    self.messageHeight, self.followLatest = 0, true
    for _, record in ipairs(self.messages) do
        if Matches(tab, record.category) then self:AddMessageRow(record) end
    end
    self:SyncMessageExtent()
end

local function IsChannelAvailable(channel)
    return channel and (not channel.requires or channel.requires(channel.id))
        and not IsChannelCategoryCommunicationRestricted(GetChannelCategoryFromChannel(channel.id))
end

function chat:CloseChannelPicker()
    if self.channelPicker and not self.channelPicker:IsHidden() then
        self.channelPicker:SetHidden(true)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "ChannelPicker", EVENT_GLOBAL_MOUSE_DOWN)
    end
end

function chat:ChooseChannel(switch)
    self:CloseChannelPicker()
    if not self.active or not self.mounted then return end
    local native = self.native
    local channel = native.switchLookup[switch]
    if not IsChannelAvailable(channel) then return end

    if channel.target then
        native:StartTextEntry(switch .. " ", nil, nil, true)
    else
        native:StartTextEntry(native.textEntry:GetText(), channel.id, nil, true)
    end
end

function chat:ToggleChannelPicker()
    if self.channelPicker and not self.channelPicker:IsHidden() then
        self:CloseChannelPicker()
        return
    end
    if ZO_Dialogs_IsShowingDialog() then return end

    ClearMenu()
    self:CloseFilters()
    self:HideMessageTooltip()
    local native = self.native
    local switches = {}
    for id in pairs(native.channelData) do
        local switch = native.switchLookup[id]
        if switch and IsChannelAvailable(native.switchLookup[switch]) then
            switches[#switches + 1] = switch
        end
    end
    if #switches == 0 then return end

    table.sort(switches)
    local picker, style = self.channelPicker, self.style
    local colors = style.colors
    if not picker then
        picker = style.Control(self.control, CT_CONTROL, 1, 1, 0, 0)
        picker:SetDrawTier(DT_HIGH)
        picker:SetInheritAlpha(false)
        picker:SetClampedToScreen(true)
        picker:SetMouseEnabled(true)
        picker:SetHidden(true)
        local backing = style.Backdrop(picker, 1, 1, 0, 0, colors.panel, colors.border)
        backing:ClearAnchors()
        backing:SetAnchorFill(picker)
        style.RoundPanel(backing)
        self.channelPicker, self.channelButtons = picker, {}
    end

    local columns = math.min(CHANNEL_COLUMNS, #switches)
    local rows = math.ceil(#switches / columns)
    picker:SetDimensions(2 * CHANNEL_INSET + columns * CHANNEL_BUTTON_WIDTH + (columns - 1) * GAP,
        2 * CHANNEL_INSET + rows * BUTTON_HEIGHT + (rows - 1) * GAP)
    picker:ClearAnchors()
    picker:SetAnchor(BOTTOMLEFT, self.composer, TOPLEFT, 0, -GAP)

    local current = native:GetCurrentChannelData()
    for index, switch in ipairs(switches) do
        local entry = self.channelButtons[index]
        if not entry then
            entry = {}
            local button, label = style.Button(picker, CHANNEL_BUTTON_WIDTH, BUTTON_HEIGHT, 0, 0,
                function() self:ChooseChannel(entry.switch) end, BUTTON_STYLE)
            local selected = style.Backdrop(button, CHANNEL_BUTTON_WIDTH, BUTTON_HEIGHT, 0, 0,
                colors.counterBackground, colors.green)
            selected:ClearAnchors()
            selected:SetAnchorFill(button)
            selected:SetDrawLayer(DL_CONTROLS)
            selected:SetMouseEnabled(false)
            entry.button, entry.label, entry.selected = button, label, selected
            self.channelButtons[index] = entry
        end
        entry.switch = switch
        local channel = native.switchLookup[switch]
        local r, g, b = ZO_ChatSystem_GetCategoryColorFromChannel(channel.id)
        entry.label:SetText(switch)
        entry.label:SetColor(r, g, b, 1)
        entry.selected:SetHidden(not current or current.id ~= channel.id)
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        style.Anchor(entry.button, TOPLEFT, picker, CHANNEL_INSET + column * (CHANNEL_BUTTON_WIDTH + GAP),
            CHANNEL_INSET + row * (BUTTON_HEIGHT + GAP))
        entry.button:SetHidden(false)
    end
    for index = #switches + 1, #self.channelButtons do self.channelButtons[index].button:SetHidden(true) end

    picker:SetHidden(false)
    EVENT_MANAGER:RegisterForEvent(NAME .. "ChannelPicker", EVENT_GLOBAL_MOUSE_DOWN, function()
        if not MouseIsOver(picker) and not MouseIsOver(native.textEntry.channelLabel) then
            self:CloseChannelPicker()
        end
    end)
end

function chat:IsEditing()
    return self.active and (self.renaming ~= nil or self.native:IsTextEntryOpen())
end

function chat:RestoreNative()
    if not self.hidingNative then return end
    self.hidingNative = nil
    self.native.control:SetHidden(self.native:IsHidden())
end

function chat:MountComposer()
    local control = self.native.textEntry:GetControl()
    local state = {control = control, parent = control:GetParent(), hidden = control:IsHidden(), anchors = {}}
    for index = 0, control:GetNumAnchors() - 1 do
        local anchor = {control:GetAnchor(index)}
        if anchor[1] then state.anchors[#state.anchors + 1] = anchor end
    end
    self.mounted = state

    -- Move the native input group to keep ESO’s send handler. If ESO rejects the reparent or anchors, roll back.
    local ok = pcall(function()
        control:SetParent(self.composer)
        if control:GetParent() ~= self.composer then return end
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, self.composer, TOPLEFT, COMPOSER_INSET, COMPOSER_INSET)
        control:SetAnchor(TOPRIGHT, self.composer, TOPRIGHT, -COMPOSER_INSET, COMPOSER_INSET)
        control:SetHidden(false)
    end)
    if ok and control:GetParent() == self.composer then return true end
    self:RestoreComposer()
    return false
end

function chat:RestoreComposer()
    local state = self.mounted
    if not state then return end
    self.mounted = nil
    local control = state.control
    if control:GetParent() == self.composer then
        control:SetParent(state.parent)
        control:ClearAnchors()
        for _, anchor in ipairs(state.anchors) do control:SetAnchor(unpack(anchor, 2, 7)) end
        control:SetHidden(state.hidden)
    end
end

function chat:HookNative(native)
    ZO_PreHook(native, "ShowTextEntryMenu", function()
        if self.active and self.mounted then
            self:ToggleChannelPicker()
            return true
        end
    end)
    ZO_PreHookHandler(native.textEntry:GetEditControl(), "OnEscape", function()
        if self.channelPicker and not self.channelPicker:IsHidden() then
            self:CloseChannelPicker()
            return true
        end
    end)

    -- ChatTabSelector can send formatted player messages straight to the native container.
    SecurePostHook(native.primaryContainer, "AddEventMessageToContainer", function(_, message, category, _, color)
        if CHAT_ROUTER:GetFireCallbackDepth() == 0 then
            self:AddMessage(message, category, color)
        end
    end)

    -- In combat the Beast window may be hidden until the native input is about to take focus.
    ZO_PreHook(native.textEntry, "Open", function()
        if not self.active then return end
        self.openingNative = true
        self:FinishRename(false)
        self:RefreshVisibility()
    end)
    SecurePostHook(native.textEntry, "Open", function()
        self.openingNative = nil
        self:RefreshVisibility()
    end)
    SecurePostHook(native, "RefreshVisibility", function() self:RefreshVisibility() end)
end

function chat:SetEnabled(enabled, native, locked)
    self.locked = locked
    enabled = enabled and not self.composerUnavailable
    if enabled and not self.native then
        self.native = native
        self:LoadTabs(native)
        self:HookNative(native)
        self.selected = math.max(1, math.min(self.saved.selected or 1, #self.saved.tabs))
    end
    local activating = enabled and not self.active
    if enabled ~= self.active then
        if enabled and not self:MountComposer() then
            self.composerUnavailable = true
            enabled = false
        end
        self.active = enabled
        if not enabled then
            self:FinishRename(false)
            self:CloseFilters()
            self:CloseChannelPicker()
            if self.newTabDialog then ZO_Dialogs_ReleaseDialog(NEW_TAB_DIALOG) end
            if self.emoteDialog then ZO_Dialogs_ReleaseDialog(EMOTE_DIALOG) end
            self:RestoreNative()
            self:RestoreComposer()
            for control, hidden in pairs(self.hiddenContainers) do control:SetHidden(hidden) end
            self.hiddenContainers = {}
            self.control:SetHidden(true)
        end
    end
    if not enabled then return end
    for index, container in ipairs(native.containers) do
        if index > 1 then
            local control = container.control
            if self.hiddenContainers[control] == nil then self.hiddenContainers[control] = control:IsHidden() end
            if not control:IsHidden() then control:SetHidden(true) end
        end
    end
    if self.controlLocked ~= locked then
        self.controlLocked = locked
        self:Anchor()
    end
    self:ApplyAppearance()
    if activating then self:RenderMessages() end
end

function chat:SetCombat(active, onMessage, onOpen)
    self.combat, self.onCombatMessage, self.onCombatOpen = active, onMessage, onOpen
    if active and self.filterTab and not self:IsEditing() then self:CloseFilters() end
    self:RefreshVisibility()
end

function chat:RefreshVisibility()
    if not self.active then return end
    local nativeEditing = self.openingNative or self.native:IsTextEntryOpen()
    if not self.native.control:IsHidden() then
        self.hidingNative = true
        self.native.control:SetHidden(true)
    end
    local editing = nativeEditing or self.renaming ~= nil
    self.control:SetHidden(self.style.IsLayoutHidden() or self.combat and not editing)
    if self.channelPicker and not self.channelPicker:IsHidden()
        and (self.control:IsHidden() or not (nativeEditing or IsGameCameraUIModeActive())) then
        self:CloseChannelPicker()
    end
    if editing and not self.wasEditing and self.onCombatOpen then self.onCombatOpen() end
    self.wasEditing = editing
    local mouse = not self.control:IsHidden() and MouseIsOver(self.control)
    local fade = editing or mouse
    local idle = math.max(0.22, 1 - self.settings.chatFadeAmount / 100)
    self.frame:SetAlpha(self.settings.chatOpacity / 100)
    self.control:SetAlpha(fade and 1 or idle)
end
