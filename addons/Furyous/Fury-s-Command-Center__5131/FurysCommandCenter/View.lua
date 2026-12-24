-- The view (/fury): the Command Center's window, in three tabs. Its settings are on its page in
-- Settings > Addons (Settings.lua; 1.0.10: the old Settings tab is gone).
--   Bridge    (1.0.17, Bridge.lua) what needs you, most urgent first, and what is coming up.
--   Addons    a card per installed Fury addon: what it does, its tiles with their numbers,
--             Open and Settings. Then a card for each Fury addon you don't have yet, with a
--             button to its ESOUI page (this is where "More from Fury" lives now).
--   Inbox     (1.0.8) messages from Fury's addons, newest first, once the inbox is turned on.

local CC = FurysCommandCenter
local T = CC.Theme

local WIDTH, HEIGHT = 900, 660   -- 1.0.17: the smallest size; the window can be dragged bigger
local MARGIN, GAP = 20, 14
local CARD_W = (WIDTH - 2 * MARGIN - GAP - 16) / 2   -- 16: the scroll bar
local TILE_ROW = 26
local TOP = 98   -- where the tab bodies start
local FALLBACK_GLYPH = "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
local LEVEL_COLOR = { bad = T.BAD, warn = T.WARN, good = T.GOOD }

local win, tabBridge, bodyBridge, tabAddons, bodyAddons, tabInbox, bodyInbox, resize
local inboxRows = {}   -- message rows on the Inbox tab, made once and reused
local current = "bridge"
local cards = {}       -- key -> card control

local function Label(name, parent, font, color, text, width)
    local label = WINDOW_MANAGER:GetControlByName(name) or WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    T.Paint(label, color)
    if width then label:SetWidth(width) end
    label:SetText(text)
    return label
end

local function SmallButton(name, parent, text, tip, onClick)
    local button = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton"))
    button:SetDimensions(110, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    T.Tip(button, tip)
    return button
end

------------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------------
-- The frame of a card: a darker panel with an indigo edge, the addon's icon and name.
local function CardFrame(key, glyph)
    local index = 0
    for _ in pairs(cards) do index = index + 1 end
    local name = "FurysCommandCenterCard" .. (index + 1)
    local child = bodyAddons:GetNamedChild("ScrollChild")
    local card = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    card:SetWidth(CARD_W)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", card, CT_BACKDROP)
    bg:SetAnchorFill(card)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetCenterColor(T.STRIPE:UnpackRGBA())
    bg:SetEdgeColor(T.EDGE:UnpackRGBA())
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", card, CT_TEXTURE)
    icon:SetDimensions(36, 36)
    icon:SetAnchor(TOPLEFT, card, TOPLEFT, 10, 8)
    icon:SetTexture(glyph or FALLBACK_GLYPH)
    card.furyIcon = icon
    card.furyTiles = {}
    cards[key] = card
    return card
end

-- A small text link at the bottom of a card ("Open", "Settings"): violet, white on hover.
local function Link(name, parent, text, width, tip, onClick)
    local link = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    link:SetFont(T.Font(LibFury.FONT_14))
    link:SetNormalFontColor(T.VIOLET:UnpackRGBA())
    link:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    link:SetPressedFontColor(T.TEXT:UnpackRGBA())
    link:SetText(text)
    -- 2026.12.19.03: as wide as its words need (longer in other languages), never narrower than before
    local need = link:GetLabelControl():GetStringWidth(text) / GetUIGlobalScale() + 6
    link:SetDimensions(math.max(width, need), 22)
    link:SetHandler("OnClicked", onClick)
    T.Tip(link, tip)
    return link
end

-- How many of a card's lines need you (number > 0), and the most urgent level among them.
local RANK = { good = 1, warn = 2, bad = 3 }

local function Needs(list)
    local busy, worst = 0, nil
    for i = 1, #list do
        local n, level = CC.CountOf(list[i])
        level = RANK[level] and level or "warn"   -- 1.0.17: a level it doesn't know counts as "warn"
        if n > 0 and level ~= "good" then
            busy = busy + 1
            if not worst or RANK[level] > RANK[worst] then worst = level end
        end
    end
    return busy, worst
end

-- A status line's click and hover code, set once when the line is made. It reads the tile from
-- the line (1.0.11: before, both were made again for every line every 3 seconds).
local function RowClicked(self)
    SCENE_MANAGER:HideTopLevel(win)   -- out of the way of the screen the line opens
    CC.OpenTile(self.furyTile)
end

local function RowEntered(self)
    local tile = self.furyTile
    local tip = CC.TileTip(tile)
    T.ShowTip(self, tile.name .. (tip and tip ~= "" and ("\n" .. tip) or "") .. GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_OPEN))
end

local function TileRow(card, i)
    local row = card.furyTiles[i]
    if row then return row end
    local rowName = card:GetName() .. "Tile" .. i
    row = WINDOW_MANAGER:CreateControl(rowName, card, CT_BUTTON)
    row:SetDimensions(CARD_W - 24, TILE_ROW)
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(22, 22)
    icon:SetAnchor(LEFT, row, LEFT, 0, 0)
    local count = WINDOW_MANAGER:CreateControl("$(parent)Count", row, CT_LABEL)
    count:SetFont(T.Font(LibFury.FONT_18))
    count:SetAnchor(RIGHT, row, RIGHT, -4, 0)
    local text = WINDOW_MANAGER:CreateControl("$(parent)Text", row, CT_LABEL)
    text:SetFont(T.FONT_BODY)
    text:SetAnchor(LEFT, icon, RIGHT, 8, 0)
    text:SetAnchor(RIGHT, count, LEFT, -8, 0)
    text:SetMaxLineCount(1)
    row.furyIcon, row.furyText, row.furyCount = icon, text, count
    row:SetHandler("OnClicked", RowClicked)
    row:SetHandler("OnMouseEnter", RowEntered)
    row:SetHandler("OnMouseExit", T.HideTip)
    card.furyTiles[i] = row
    return row
end

-- The numbers on a card: its "needs you" line and each status line's words, number and colors.
-- Only what changed since the last time is sent to the screen.
local function PaintCard(card, entry, list)
    local busy, worst = Needs(list)
    local stateText, stateColor = "", T.GOOD
    if #list > 0 and busy == 0 then
        stateText = GetString(SI_FURYSCOMMANDCENTER_ALL_CLEAR)
    elseif #list > 0 then
        stateText = busy == 1 and (GetString(SI_FURYSCOMMANDCENTER_N1_NEEDS_YOU)) or zo_strformat(GetString(SI_FURYSCOMMANDCENTER_N_NEED_YOU), tostring(busy))
        stateColor = LEVEL_COLOR[worst] or T.WARN
    end
    if card.furyStateText ~= stateText or card.furyStateColor ~= stateColor then
        card.furyStateText, card.furyStateColor = stateText, stateColor
        card.furyState:SetText(stateText)
        -- 2026.12.19.03: a smaller size when the words would run into the addon's name (other languages)
        local nameW = card.furyName:GetStringWidth(card.furyName:GetText()) / GetUIGlobalScale()
        T.FitFont(card.furyState, T.FONT_HEADER, CARD_W - 12 - (10 + 36 + 8) - nameW - 14)
        T.Paint(card.furyState, stateColor)
    end
    for i = 1, #list do
        local tile = list[i]
        local row = card.furyTiles[i]
        row.furyTile = tile
        local n, level = CC.CountOf(tile)
        local color = n > 0 and (LEVEL_COLOR[level or "warn"] or T.WARN) or T.MUTED
        local glyph = tile.glyph or entry.glyph or FALLBACK_GLYPH
        local line = CC.TileLine(tile)
        if row.furyGlyph ~= glyph then
            row.furyGlyph = glyph
            row.furyIcon:SetTexture(glyph)
        end
        if row.furyLine ~= line then
            row.furyLine = line
            row.furyText:SetText(line)
        end
        if row.furyN ~= n then
            row.furyN = n
            row.furyIcon:SetAlpha(n > 0 and 1 or 0.45)
            T.Paint(row.furyText, n > 0 and T.TEXT or T.SUB)
            row.furyCount:SetText(n > 0 and tostring(n) or "")
        end
        if row.furyColor ~= color then
            row.furyColor = color
            T.Paint(row.furyCount, color)
        end
    end
    card.furyBusy = busy
end

-- A card for an installed addon, status first: one line per thing it watches, each with its
-- number in color (click a line to open it), then small Open and Settings links.
local function AddonCard(entry, list)
    local key = "addon:" .. entry.name
    local card = cards[key]
    if not card then
        card = CardFrame(key, entry.glyph)
        local name = card:GetName()
        card.furyName = Label(name .. "Name", card, T.FONT_SECTION, T.TEXT, entry.name)
        card.furyName:SetAnchor(LEFT, card.furyIcon, RIGHT, 8, 0)
        card.furyState = Label(name .. "State", card, T.FONT_HEADER, T.GOOD, "")
        card.furyState:SetAnchor(TOPRIGHT, card, TOPRIGHT, -12, 18)
        card.furyNone = Label(name .. "None", card, T.FONT_BODY, T.MUTED,
            GetString(SI_FURYSCOMMANDCENTER_NOTHING_TO_REPORT_FROM_THIS_ADDON), CARD_W - 24)
        card.furyOpen = Link(name .. "Open", card, GetString(SI_URL_DIALOG_OPEN), 48, zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPENS_NAME), entry.name), function()
            entry.open()
        end)
        card.furySettings = Link(name .. "Settings", card, GetString(SI_GAME_MENU_SETTINGS), 72, zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_SETTINGS_OF_ADDON), entry.name), function()
            if entry.settings then entry.settings() end
        end)
        card.furySettings:SetAnchor(LEFT, card.furyOpen, RIGHT, 16, 0)
    end
    card.furyIcon:SetTexture(entry.glyph or FALLBACK_GLYPH)
    T.Paint(card.furyIcon, T.VIOLET)
    card.furySettings:SetHidden(entry.settings == nil)

    -- one status line per tile: icon, its words, its number; a click opens it
    local y = 52
    card.furyNone:SetHidden(#list > 0)
    if #list == 0 then
        card.furyNone:ClearAnchors()
        card.furyNone:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y)
        y = y + card.furyNone:GetTextHeight() + 4
    end
    for _, row in pairs(card.furyTiles) do row:SetHidden(true) end
    for i = 1, #list do
        local row = TileRow(card, i)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y)
        row:SetHidden(false)
        y = y + TILE_ROW
    end
    PaintCard(card, entry, list)
    card.furyOpen:ClearAnchors()
    card.furyOpen:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y + 6)
    card:SetHeight(y + 6 + 20 + 10)
    card.furyHasTiles = #list > 0
    card.furyRows = #list
    card.furyEntry = entry
    return card
end

-- A card for a Fury addon that is not installed: what it does and a button to its ESOUI page.
local function MoreCard(more)
    local key = "more:" .. more.global
    local card = cards[key]
    if not card then
        card = CardFrame(key, "/esoui/art/buttons/plus_up.dds")
        local name = card:GetName()
        card.furyName = Label(name .. "Name", card, T.FONT_SECTION, T.SUB, more.name)
        card.furyName:SetAnchor(LEFT, card.furyIcon, RIGHT, 8, 0)
        card.furyAbout = Label(name .. "About", card, T.FONT_BODY, T.MUTED, "", CARD_W - 24)
        card.furyAbout:SetAnchor(TOPLEFT, card, TOPLEFT, 12, 50)
        card.furyGet = SmallButton(name .. "Get", card, GetString(SI_FURYSCOMMANDCENTER_GET_IT), zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_ESOUI_PAGE_OF_ADDON), more.name), function()
            RequestOpenUnsafeURL(more.url)
        end)
    end
    T.Paint(card.furyIcon, T.MUTED)
    local about = more.about:gsub("^%l", string.upper)
    card.furyAbout:SetText(about)
    local y = 50 + card.furyAbout:GetTextHeight() + 8
    card.furyGet:ClearAnchors()
    card.furyGet:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y)
    card:SetHeight(y + 28 + 12)
    return card
end

local function LayoutAddons()
    local child = bodyAddons:GetNamedChild("ScrollChild")
    for _, card in pairs(cards) do
        card:SetHidden(true)
        card.furyRows = nil   -- not on the tab (set again below for the cards that are)
    end
    local list = {}
    -- A to Z by name, the same order as the strip (1.0.22: then the addons that asked to be last)
    for _, entry in ipairs(CC.AddonTabList()) do
        -- the Command Center's own card shows only once you turned a built-in tile on
        local tileList = CC.CardTiles(entry)
        if not entry.builtin or #tileList > 0 then list[#list + 1] = AddonCard(entry, tileList) end
    end

    -- the Fury addons not installed yet (only the public ones; More from Fury)
    local more = {}
    for _, entry in ipairs(T.More()) do
        if _G[entry.global] == nil then more[#more + 1] = MoreCard(entry) end
    end

    local y = 0
    local function Place(group)
        for i = 1, #group, 2 do
            local left, right = group[i], group[i + 1]
            left:ClearAnchors()
            left:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
            left:SetHidden(false)
            local h = left:GetHeight()
            if right then
                right:ClearAnchors()
                right:SetAnchor(TOPLEFT, child, TOPLEFT, CARD_W + GAP, y)
                right:SetHidden(false)
                h = zo_max(h, right:GetHeight())
            end
            y = y + h + GAP
        end
    end
    Place(list)
    if #list == 0 then
        local none = Label("FurysCommandCenterNone", child, T.FONT_BODY, T.SUB,
            GetString(SI_FURYSCOMMANDCENTER_NO_FURY_ADDON_HAS_PUT_ITSELF), 2 * CARD_W)
        none:ClearAnchors()
        none:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
        y = y + 40
    elseif WINDOW_MANAGER:GetControlByName("FurysCommandCenterNone") then
        WINDOW_MANAGER:GetControlByName("FurysCommandCenterNone"):SetHidden(true)
    end
    local moreTitle = Label("FurysCommandCenterMoreTitle", child, T.FONT_SECTION, T.BLUE, T.MORE_TITLE)
    moreTitle:SetHidden(#more == 0)
    if #more > 0 then
        moreTitle:ClearAnchors()
        moreTitle:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y + 4)
        y = y + 40
        Place(more)
    end
    local help = Label("FurysCommandCenterHelp", child, T.FONT_BODY, T.MUTED,
        GetString(SI_FURYSCOMMANDCENTER_FURY_OPENS_THIS_WINDOW_FURY_STRIP), 2 * CARD_W + GAP)
    help:ClearAnchors()
    help:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y + 4)
end

------------------------------------------------------------------------------
-- Inbox tab (1.0.8)
------------------------------------------------------------------------------
local INBOX_ROW = 28

local function InboxRow(i, child)
    local row = inboxRows[i]
    if row then return row end
    row = WINDOW_MANAGER:CreateControl("FurysCommandCenterInboxRow" .. i, child, CT_BUTTON)
    row:SetDimensions(2 * CARD_W + GAP, INBOX_ROW)
    local stripe = T.Rect("$(parent)Stripe", row, T.STRIPE, DL_BACKGROUND, 0)
    stripe:SetAnchorFill(row)
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(22, 22)
    icon:SetAnchor(LEFT, row, LEFT, 6, 0)
    local when = WINDOW_MANAGER:CreateControl("$(parent)When", row, CT_LABEL)
    when:SetFont(T.FONT_BODY)
    when:SetAnchor(RIGHT, row, RIGHT, -8, 0)
    local text = WINDOW_MANAGER:CreateControl("$(parent)Text", row, CT_LABEL)
    text:SetFont(T.FONT_BODY)
    text:SetAnchor(LEFT, icon, RIGHT, 8, 0)
    text:SetAnchor(RIGHT, row, RIGHT, -110, 0)
    text:SetMaxLineCount(1)
    row.furyStripe, row.furyIcon, row.furyWhen, row.furyText = stripe, icon, when, text
    -- 2026.12.21.04 (ESO Profiler): click and hover are set once and read the row's message
    -- (row.furyItem); before, every layout gave every row two new handlers.
    row:SetHandler("OnClicked", function(self)
        local item = self.furyItem
        if not item then return end
        SCENE_MANAGER:HideTopLevel(win)
        CC.OpenMessage(item)
    end)
    row:SetHandler("OnMouseEnter", function(self)
        local item = self.furyItem
        if not item then return end
        local who = item.who and item.who ~= GetDisplayName() and string.format(GetString(SI_FURYSCOMMANDCENTER_ON_ACCOUNT), item.who) or ""
        -- 2026.12.21.12: the tip reads "Hidden" in Stealth mode too, like the row
        T.ShowTip(self, T.Scrub(item.addon .. "\n" .. item.text .. who) .. GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_OPEN))
    end)
    row:SetHandler("OnMouseExit", T.HideTip)
    inboxRows[i] = row
    return row
end

local function LayoutInbox()
    local child = bodyInbox:GetNamedChild("ScrollChild")
    for _, row in pairs(inboxRows) do row:SetHidden(true) end
    local intro = Label("FurysCommandCenterInboxIntro", child, T.FONT_BODY, T.SUB, "", 2 * CARD_W + GAP)
    intro:ClearAnchors()
    intro:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    local markRead = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxRead")
        or SmallButton("FurysCommandCenterInboxRead", child, GetString(SI_FURYSCOMMANDCENTER_MARK_ALL_READ), GetString(SI_FURYSCOMMANDCENTER_TAKES_THE_UNREAD_NUMBER_OFF_THE), function()
            CC.MarkAllRead()
            CC.RefreshView()
        end)
    local clear = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxClear")
        or SmallButton("FurysCommandCenterInboxClear", child, GetString(SI_FURYSCOMMANDCENTER_CLEAR_ALL), GetString(SI_FURYSCOMMANDCENTER_REMOVES_EVERY_MESSAGE_FROM_THE_INBOX), function()
            T.Confirm(GetString(SI_FURYSCOMMANDCENTER_CLEAR_THE_INBOX), GetString(SI_FURYSCOMMANDCENTER_REMOVE_EVERY_MESSAGE_FROM_THE_INBOX), GetString(SI_FURYSCOMMANDCENTER_CLEAR), function()
                CC.ClearInbox()
                CC.RefreshView()
            end)
        end)
    markRead:SetWidth(140)
    clear:SetWidth(120)

    -- 2026.12.11.01 (list standard): an Addon drop-down (tick several) and a search box on the
    -- left, the two actions on the right.
    local list = CC.InboxList()
    local total = #list
    local choices, seen = { { id = "", label = GetString(SI_FURYSCOMMANDCENTER_ALL_ADDONS) } }, {}
    for _, item in ipairs(list) do
        if not seen[item.addon] then
            seen[item.addon] = true
            choices[#choices + 1] = { id = item.addon, label = item.addon }
        end
    end
    T.SortChoices(choices, "")
    local bar = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxBar")
    if not bar then
        bar = WINDOW_MANAGER:CreateControl("FurysCommandCenterInboxBar", child, CT_CONTROL)
        bar:SetDimensions(2 * CARD_W + GAP, 30)
    end
    local drop = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxAddon") or T.DropDown("FurysCommandCenterInboxAddon", child)
    T.SetDrop(drop, { prefix = GetString(SI_FURYSCOMMANDCENTER_ADDON), choices = choices, value = CC.saved and CC.saved.inboxAddon or "", multi = true, allId = "",
        tip = GetString(SI_FURYSCOMMANDCENTER_WHICH_ADDONS_MESSAGES_TO_SHOW),
        onPick = function(value)
            CC.saved.inboxAddon = value
            CC.RefreshView()
        end })
    local search = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxSearch")
        or T.SearchBox("FurysCommandCenterInboxSearch", child, 220, GetString(SI_COLLECTIONS_BOOK_SEARCH_EDIT_DEFAULT), function() CC.RefreshView() end,
            GetString(SI_FURYSCOMMANDCENTER_TYPE_PART_OF_A_MESSAGE_OR))
    if total > 0 then
        local picked, shown = drop.furyDrop.value, {}
        for _, item in ipairs(list) do
            if T.IsPicked(picked, item.addon, "") then shown[#shown + 1] = item end
        end
        list = T.SearchRows(shown, search:GetSearch(), function(item) return item.addon .. " " .. item.text end)
    end
    if not CC.InboxOn() then
        intro:SetText(GetString(SI_FURYSCOMMANDCENTER_THE_INBOX_IS_TURNED_OFF_TURN))
    elseif total == 0 then
        intro:SetText(GetString(SI_FURYSCOMMANDCENTER_NO_MESSAGES_YET_YOUR_FURY_ADDONS))
    elseif #list == 0 then
        intro:SetText(GetString(SI_FURYSCOMMANDCENTER_NO_MESSAGE_FITS_THE_ADDON_PICK))
    else
        intro:SetText(GetString(SI_FURYSCOMMANDCENTER_WHAT_HAPPENED_NEWEST_FIRST_CLICK_A))
    end
    local y = intro:GetTextHeight() + 10
    markRead:SetHidden(total == 0)
    clear:SetHidden(total == 0)
    drop:SetHidden(total == 0)
    search:SetHidden(total == 0)
    if total > 0 then
        bar:ClearAnchors()
        bar:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
        T.LayoutBar(bar, { drop, search }, { markRead, clear }, 8)
        y = y + 40
    end
    for i, item in ipairs(list) do
        local row = InboxRow(i, child)
        local entry = CC.addons[item.addon]
        row.furyIcon:SetTexture(entry and entry.glyph or FALLBACK_GLYPH)
        row.furyStripe:SetHidden(i % 2 == 1)
        row.furyText:SetText(T.Scrub(item.text))   -- 1.0.30: hidden accounts read "Hidden"
        T.Paint(row.furyText, item.unread and (LEVEL_COLOR[item.level] or T.WARN) or T.SUB)
        row.furyWhen:SetText(CC.WhenText(item.at))
        T.Paint(row.furyWhen, T.MUTED)
        row.furyItem = item
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
        row:SetHidden(false)
        y = y + INBOX_ROW
    end
end

local function InboxTabText()
    local n = CC.UnreadCount()
    return n > 0 and string.format(GetString(SI_FURYSCOMMANDCENTER_INBOX), n) or GetString(SI_FURYSCOMMANDCENTER_INBOX_2)
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function ShowTab(which)
    if which ~= "addons" and which ~= "inbox" then which = "bridge" end
    current = which
    T.TabActive(tabBridge, which == "bridge")
    bodyBridge:SetHidden(which ~= "bridge")
    T.TabActive(tabAddons, which == "addons")
    T.TabActive(tabInbox, which == "inbox")
    bodyAddons:SetHidden(which ~= "addons")
    bodyInbox:SetHidden(which ~= "inbox")
    if which == "inbox" then
        LayoutInbox()   -- unread lines show in color this time, then count as read
        for _, item in ipairs(CC.InboxList()) do item.unread = nil end
        if CC.RepaintHome then CC.RepaintHome() end
    elseif which == "addons" then
        LayoutAddons()
    else
        CC.LayoutBridge(win:GetWidth() - 2 * MARGIN, win:GetHeight() - TOP - 16)
    end
    tabInbox:SetText(InboxTabText())
end

local function Body(name)
    local body = WINDOW_MANAGER:CreateControlFromVirtual(name, win, "ZO_ScrollContainer")
    body:SetAnchor(TOPLEFT, win, TOPLEFT, MARGIN, TOP)
    body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -MARGIN + 4, -16)
    return body
end

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow("FurysCommandCenterView")
    win:SetHidden(true)
    win:SetDimensions(WIDTH, HEIGHT)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetEdgeTexture("", 1, 1, 2, 0)
    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 52, 10)
    T.Window(win)
    T.SetTitle(win, CC.title, CC.version)

    local close = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 14)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:HideTopLevel(win) end)
    T.CloseTip(close)
    T.Gear(win, close, CC.OpenSettings, GetString(SI_FURYSCOMMANDCENTER_OPENS_SETTINGS_ADDONS_FURY_S_COMMAND))
    -- 1.0.31: Start here, as in every Fury addon: the first-time walkthrough (Settings.lua).
    T.StartButton(win, function() CC.ShowWalkthrough() end,
        GetString(SI_FURYSCOMMANDCENTER_NEW_HERE_A_SHORT_GUIDE_THROUGH))

    tabBridge = T.Tab("$(parent)TabBridge", win)
    tabBridge:SetDimensions(110, 32)
    tabBridge:SetAnchor(TOPLEFT, win, TOPLEFT, MARGIN, 54)
    tabBridge:SetText(GetString(SI_FURYSCOMMANDCENTER_BRIDGE))
    tabBridge:SetHandler("OnClicked", function() ShowTab("bridge") end)
    T.Tip(tabBridge, GetString(SI_FURYSCOMMANDCENTER_WHAT_NEEDS_YOU_ACROSS_ALL_YOUR))
    tabAddons = T.Tab("$(parent)TabAddons", win)
    tabAddons:SetDimensions(110, 32)
    tabAddons:SetAnchor(LEFT, tabBridge, RIGHT, 6, 0)
    tabAddons:SetText(GetString(SI_FURYSCOMMANDCENTER_ADDONS))
    tabAddons:SetHandler("OnClicked", function() ShowTab("addons") end)
    T.Tip(tabAddons, GetString(SI_FURYSCOMMANDCENTER_YOUR_FURY_ADDONS_WHAT_EACH_ONE))
    tabInbox = T.Tab("$(parent)TabInbox", win)
    tabInbox:SetDimensions(110, 32)
    tabInbox:SetAnchor(LEFT, tabAddons, RIGHT, 6, 0)
    tabInbox:SetText(GetString(SI_FURYSCOMMANDCENTER_INBOX_2))
    tabInbox:SetHandler("OnClicked", function() ShowTab("inbox") end)
    T.Tip(tabInbox, GetString(SI_FURYSCOMMANDCENTER_MESSAGES_FROM_YOUR_FURY_ADDONS_WHAT))
    local line = T.Rect("$(parent)TabLine", win, T.EDGE, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, MARGIN, 87)
    line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -MARGIN, 87)
    line:SetHeight(1)

    bodyAddons = Body("$(parent)Addons")
    bodyInbox = Body("$(parent)Inbox")
    bodyBridge = CC.BuildBridge(win, function() SCENE_MANAGER:HideTopLevel(win) end)
    bodyBridge:SetAnchor(TOPLEFT, win, TOPLEFT, MARGIN, TOP)
    bodyBridge:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -MARGIN, -16)

    -- 1.0.17: drag any edge to make the window bigger; the size is remembered.
    resize = T.Resizable(win, {
        minW = WIDTH, minH = HEIGHT,
        get = function() return CC.saved.viewSize end,
        save = function(w, h) CC.saved.viewSize = { w = w, h = h } end,
        onSize = function()
            if current == "bridge" and not win:IsHidden() then
                CC.LayoutBridge(win:GetWidth() - 2 * MARGIN, win:GetHeight() - TOP - 16)
            end
        end,
    })
    ZO_PostHookHandler(win, "OnEffectivelyHidden", function()
        CC.BridgeClosed()
        CC.SyncCounting()   -- 1.0.23: the count timer stops when neither this window nor the strip shows
    end)
    ZO_PostHookHandler(win, "OnEffectivelyShown", function() CC.SyncCounting() end)

    SCENE_MANAGER:RegisterTopLevel(win, false)
end

-- 2026.12.21.04 (ESO Profiler: the first open took about 0.2 s and each tab's first look as
-- much again): the window, the Bridge, the inbox rows and the addon cards are made ahead of
-- time, a step at a time, once you stand idle after login (LibFury.Prebuild). The window stays
-- hidden; opening it lays the tab out with what is new then.
-- 2026.12.23.01 (full review B1, B7): made ahead only when this character opened the window in
-- the last 7 days (LibFury 2026.12.23.03; an older LibFury makes it ahead every time). Two jobs
-- with one key: noteOpen() notes the opening and builds the window only; the tabs fill in as
-- before. Before the Bridge is laid out, every tile is counted once, one tile per step, so the
-- first (heaviest) counts no longer share one frame.
local INBOX_PREWARM = 30
local noteOpen = LibFury.Prebuild({ function() if not win then Build() end end }, "FurysCommandCenter.view")
local warmTile = 0
local prebuild = {
    function()
        warmTile = warmTile + 1
        local tile = CC.TileList()[warmTile]
        if not tile then return end
        CC.CountOf(tile)
        return true
    end,
    function()
        if not win then Build() end
        CC.LayoutBridge(win:GetWidth() - 2 * MARGIN, win:GetHeight() - TOP - 16)
    end,
}
for step = 1, INBOX_PREWARM / 10 do
    prebuild[#prebuild + 1] = function()
        local child = bodyInbox:GetNamedChild("ScrollChild")
        for i = step * 10 - 9, zo_min(#CC.InboxList(), step * 10) do
            if not inboxRows[i] then InboxRow(i, child):SetHidden(true) end
        end
    end
end
-- one addon card a step, made and filled now; LayoutAddons places them when the tab opens
local looked = {}
for _ = 1, 16 do
    prebuild[#prebuild + 1] = function()
        for _, entry in ipairs(CC.AddonTabList()) do
            local key = "addon:" .. entry.name
            if not looked[key] then
                looked[key] = true
                local tileList = CC.CardTiles(entry)
                if not cards[key] and (not entry.builtin or #tileList > 0) then
                    AddonCard(entry, tileList):SetHidden(true)
                    return
                end
            end
        end
    end
end
LibFury.Prebuild(prebuild, "FurysCommandCenter.view")

-- Opens the view on a tab ("bridge", "addons" or "inbox"; default: the one last shown). "settings" opens
-- the settings page in Settings > Addons.
function CC.OpenView(which)
    if which == "settings" then
        CC.OpenSettings()
        return
    end
    noteOpen()
    if not win then Build() end
    if win:IsHidden() then
        CC.BridgeOpened()
        resize:Fit()
    end
    ShowTab(which or current)
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
    -- 1.0.31: Start here, the first time on a new install
    if CC.saved.walkthroughPending then zo_callLater(CC.ShowWalkthrough, 200) end
end

function CC.HideView()
    if win and not win:IsHidden() then SCENE_MANAGER:HideTopLevel(win) end
end

function CC.ToggleView()
    if win and not win:IsHidden() then
        SCENE_MANAGER:HideTopLevel(win)
    else
        CC.OpenView()
    end
end

-- Lays the open tab out again (new registration, a setting, a number changed).
function CC.RefreshView()
    if win and not win:IsHidden() then ShowTab(current) end
end

-- Is the Command Center window on screen? (The strip keeps counting for it.)
function CC.ViewOpen()
    return win ~= nil and not win:IsHidden()
end

-- The Addons tab's numbers again (every few seconds while the strip counts).
-- 1.0.11: only the numbers are gone over, and only what changed is redrawn. The whole tab is laid
-- out again only when a card would gain or lose a line. Before, every card was hidden, rebuilt
-- and placed again every 3 seconds while the window was open.
function CC.RefreshCards()
    if not (win and not win:IsHidden()) then return end
    if current == "bridge" then
        CC.PaintBridge()
        return
    end
    if current ~= "addons" then return end
    local addonList = CC.AddonList()
    for i = 1, #addonList do
        local entry = addonList[i]
        local list = CC.CardTiles(entry)
        local card = cards["addon:" .. entry.name]
        local rows = card and card.furyRows
        local wanted = #list
        if entry.builtin and wanted == 0 then wanted = nil end   -- that card is not on the tab
        if rows ~= wanted or (card and card.furyEntry ~= entry) then
            LayoutAddons()
            return
        end
    end
    for i = 1, #addonList do
        local entry = addonList[i]
        local card = cards["addon:" .. entry.name]
        if card and card.furyRows then PaintCard(card, entry, CC.CardTiles(entry)) end
    end
end
