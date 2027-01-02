-- Fury's Command Center: the Inbox tab of the window (its rows, the Addon pick, search, the two buttons). See View.lua.

local CC = FurysCommandCenter
local T = CC.Theme
local I = CC.viewInner
local GAP, CARD_W, FALLBACK_GLYPH, LEVEL_COLOR, inboxRows = I.GAP, I.CARD_W, I.FALLBACK_GLYPH, I.LEVEL_COLOR, I.inboxRows
local Label, SmallButton = I.Label, I.SmallButton

-- Inbox tab
local INBOX_ROW = 28

-- Click and hover are shared by all rows and read the row's message (row.furyItem).
local function InboxClicked(self)
    local item = self.furyItem
    if not item then return end
    SCENE_MANAGER:HideTopLevel(I.win)
    CC.OpenMessage(item)
end

local function InboxEntered(self)
    local item = self.furyItem
    if not item then return end
    local who = item.who and item.who ~= GetDisplayName() and string.format(GetString(SI_FURYSCOMMANDCENTER_ON_ACCOUNT), item.who) or ""
    -- The tip reads "Hidden" in Stealth mode too, like the row
    T.ShowTip(self, T.Scrub(item.addon .. "\n" .. item.text .. who) .. GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_OPEN))
end

local INBOX_OWN = { OnClicked = InboxClicked, OnMouseEnter = InboxEntered, OnMouseExit = T.HideTip }

local function InboxRow(i, child)
    local row = inboxRows[i]
    if row then return row end
    row = LibFury.Make("FurysCommandCenterInboxRow" .. i, child, "Button", INBOX_OWN)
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
    text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)   -- a long line ends in dots, not mid-word
    row.furyStripe, row.furyIcon, row.furyWhen, row.furyText = stripe, icon, when, text
    inboxRows[i] = row
    return row
end

-- The two buttons right of the search box, made once.
local function InboxButtons(child)
    local markRead = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxRead")
        or SmallButton("FurysCommandCenterInboxRead", child, GetString(SI_FURYSCOMMANDCENTER_MARK_ALL_READ),
            GetString(SI_FURYSCOMMANDCENTER_TAKES_THE_UNREAD_NUMBER_OFF_THE), function()
            CC.MarkAllRead()
            CC.RefreshView()
        end)
    local clear = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxClear")
        or SmallButton("FurysCommandCenterInboxClear", child, GetString(SI_FURYSCOMMANDCENTER_CLEAR_ALL),
            GetString(SI_FURYSCOMMANDCENTER_REMOVES_EVERY_MESSAGE_FROM_THE_INBOX), function()
            T.Confirm(GetString(SI_FURYSCOMMANDCENTER_CLEAR_THE_INBOX),
                GetString(SI_FURYSCOMMANDCENTER_REMOVE_EVERY_MESSAGE_FROM_THE_INBOX),
                GetString(SI_FURYSCOMMANDCENTER_CLEAR), function()
                CC.ClearInbox()
                CC.RefreshView()
            end)
        end)
    markRead:SetWidth(140)
    clear:SetWidth(120)
    return markRead, clear
end

-- One row per message, from y down.
local function PaintInboxRows(child, list, y)
    for i, item in ipairs(list) do
        local row = InboxRow(i, child)
        local entry = CC.addons[item.addon]
        row.furyIcon:SetTexture(entry and entry.glyph or FALLBACK_GLYPH)
        row.furyStripe:SetHidden(i % 2 == 1)
        row.furyText:SetText(T.Scrub(item.text))   -- hidden accounts read "Hidden"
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

local function LayoutInbox()
    local child = I.bodyInbox:GetNamedChild("ScrollChild")
    for _, row in pairs(inboxRows) do row:SetHidden(true) end
    local intro = Label("FurysCommandCenterInboxIntro", child, T.FONT_BODY, T.SUB, "", 2 * CARD_W + GAP)
    intro:ClearAnchors()
    intro:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    local markRead, clear = InboxButtons(child)

    -- An Addon drop-down (tick several) and a search box on the left, the two actions on the right.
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
    T.SetDrop(drop,
        { prefix = GetString(SI_FURYSCOMMANDCENTER_ADDON), choices = choices, value = CC.saved and CC.saved.inboxAddon or "", multi = true,
            allId = "",
        tip = GetString(SI_FURYSCOMMANDCENTER_WHICH_ADDONS_MESSAGES_TO_SHOW),
        onPick = function(value)
            CC.saved.inboxAddon = value
            CC.RefreshView()
        end })
    local search = WINDOW_MANAGER:GetControlByName("FurysCommandCenterInboxSearch")
        or T.SearchBox("FurysCommandCenterInboxSearch", child, 220, GetString(SI_COLLECTIONS_BOOK_SEARCH_EDIT_DEFAULT),
            function() CC.RefreshView() end,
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
    PaintInboxRows(child, list, y)
end

I.InboxRow, I.LayoutInbox = InboxRow, LayoutInbox
