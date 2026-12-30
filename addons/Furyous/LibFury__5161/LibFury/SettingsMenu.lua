-- The settings window, part 4: the left side: the search box, the Jump to links and the menu with one line per
-- page.

local L = LibFury
local Inner = L.inner
local S = Inner.Settings
local Paint, NewName, Label, Select = Inner.Paint, S.NewName, S.Label, S.Select

local MENU_W, PAD = S.MENU_W, S.PAD
local MENU_FIRST = 16

-- A menu with 3 or more group headings gets a "Jump to" row under the search box, one text
-- link per group, the same look as the Jump to row on the game's settings page.
local function JumpLink(W, parent, text, font, color, tip, onClick)
    local T = W.T
    local link = WINDOW_MANAGER:CreateControl(NewName(W), parent, CT_BUTTON)
    link:SetFont(font)
    link:SetText(text)
    link:SetNormalFontColor(color:UnpackRGBA())
    link:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    link:SetClickSound("Click")
    link:SetDimensions(link:GetLabelControl():GetTextDimensions())
    link:SetHandler("OnClicked", onClick)
    T.Tip(link, tip)
    return link
end

local function JumpTo(W, entry)
    local sw = W.sw
    local row
    for _, made in ipairs(sw.rows) do
        if made.entry == entry then row = made end
    end
    if not row then return end
    if W.search and W.search:GetText() ~= "" then
        -- the menu is laid out again first; scroll once that is done (next frame)
        W.search:SetText("")
        zo_callLater(function()
            if not row:IsHidden() then ZO_Scroll_ScrollControlToTop(W.menu, row) end
        end, 0)
    elseif not row:IsHidden() then
        ZO_Scroll_ScrollControlToTop(W.menu, row)
    end
end

-- A group heading in the menu: a small blue label with a thin line, not clickable.
local function GroupRow(W, entry, index)
    local T, sw, name = W.T, W.sw, W.name
    local row = WINDOW_MANAGER:CreateControl(name .. "Menu" .. index, W.menuChild, CT_CONTROL)
    local label = Label(W, row, T.FONT_SMALL, T.BLUE, MENU_W - 24)
    label:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 6, -4)
    label:SetText(zo_strupper(entry.title))
    local line = T.Rect(row:GetName() .. "Line", row, T.EDGE, DL_BACKGROUND, 2)
    line:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 6, 0)
    line:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -6, 0)
    line:SetHeight(1)
    row:SetDimensions(MENU_W - 12, 32)
    -- With Jump to links on top, every group heading but the first also has a small "Back to
    -- top" link on its right (like the settings page's headings).
    if sw.jump and entry ~= sw.firstGroup then
        local top = JumpLink(W, row, GetString(SI_LIBFURY_BACK_TO_TOP), T.FONT_SMALL, T.SUB,
            GetString(SI_LIBFURY_SCROLLS_THIS_LIST_BACK_TO_THE), function() ZO_Scroll_ResetToTop(W.menu) end)
        top:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -6, -4)
        label:SetWidth(MENU_W - 24 - top:GetWidth() - 8)
        -- a heading that needs two lines makes its row taller
        row:SetHeight(zo_max(32, label:GetTextHeight() + 12))
    end
    function row.Refresh() end
    row.entry = entry
    return row
end

local function MenuRow(W, entry, index)
    if entry.group then return GroupRow(W, entry, index) end
    local T, sw, name = W.T, W.sw, W.name
    local hover = false
    local row
    local function Entered()
        hover = true
        row.Refresh()
        if entry.tip then T.ShowTip(row, entry.tip) end
    end
    local function Left()
        hover = false
        row.Refresh()
        T.HideTip()
    end
    local function Clicked(_, button, upInside)
        if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        PlaySound(SOUNDS.DEFAULT_CLICK)
        Select(W, entry)
    end
    row = L.Make(name .. "Menu" .. index, W.menuChild, "Control",
        { OnMouseEnter = Entered, OnMouseExit = Left, OnMouseUp = Clicked })
    row:SetMouseEnabled(true)
    local light = T.Rect(row:GetName() .. "Light", row, T.VIOLET, DL_BACKGROUND, 2)
    light:SetAnchorFill(row)
    -- The entry you are on also has a violet bar on its left, so it never rests on color alone.
    local bar = T.Rect(row:GetName() .. "Bar", row, T.VIOLET, DL_CONTROLS, 3)
    bar:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 3)
    bar:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, -3)
    bar:SetWidth(3)
    local label = Label(W, row, T.FONT_BODY, T.SUB, MENU_W - 66)
    label:SetAnchor(LEFT, row, LEFT, 12, 0)
    label:SetMaxLineCount(2)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetText(entry.title)
    row:SetDimensions(MENU_W - 12, zo_max(30, label:GetTextHeight() + 10))
    local word = Label(W, row, T.FONT_SMALL, T.MUTED, 34)
    word:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    word:SetAnchor(RIGHT, row, RIGHT, -8, 0)
    function row.Refresh()
        local chosen = sw.selected == entry
        light:SetHidden(not (chosen or hover))
        if T.ESO then
            -- The ESO theme uses one flat color, not a fade made
            -- with corner colors.
            -- A plain light grey, no texture (.08's game textures were teal).
            light:SetColor(1, 1, 1, chosen and 0.16 or 0.08)
        else
            T.FadeRight(light, T.VIOLET, chosen and 0.36 or 0.18)
        end
        bar:SetHidden(not chosen)
        Paint(label, (chosen or hover) and T.TEXT or T.SUB)
        local on
        if entry.state then on = entry.state() end
        if entry.count then
            -- A kind of help says how many of its rows have something on.
            local count = entry.count()
            word:SetText(string.format("%d", count))
            Paint(word, count > 0 and T.GOOD or T.MUTED)
        elseif on == nil then
            word:SetText("")
        else
            word:SetText(on and (GetString(SI_CHECK_BUTTON_ON)) or GetString(SI_CHECK_BUTTON_OFF))
            Paint(word, on and T.GOOD or T.MUTED)
        end
    end
    row.entry = entry
    return row
end

-- Lays the menu out again, keeping only the entries the search finds.
local function Filter(W)
    local sw = W.sw
    local words = zo_strlower(W.search and W.search:GetText() or "")
    local previous, first
    -- A group heading shows while at least one entry under it does.
    local groupShows, group = {}, nil
    for _, row in ipairs(sw.rows) do
        if row.entry.group then
            group = row
        elseif group and (words == "" or zo_plainstrfind(row.entry.words, words)) then
            groupShows[group] = true
        end
    end
    for _, row in ipairs(sw.rows) do
        local show
        if row.entry.group then
            show = groupShows[row] == true
        else
            show = words == "" or zo_plainstrfind(row.entry.words, words)
        end
        row:SetHidden(not show)
        row:ClearAnchors()
        if show then
            if previous then
                row:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, 2)
            else
                row:SetAnchor(TOPLEFT, W.menuChild, TOPLEFT, 0, 0)
            end
            previous = row
            if not row.entry.group then first = first or row end
        end
    end
    sw.empty:SetHidden(previous ~= nil)
    -- The page you are on stays unless the search hides it; then the first one found opens.
    if first and sw.selected and words ~= "" and not zo_plainstrfind(sw.selected.words, words) then
        Select(W, first.entry)
    elseif sw.current and sw.current.furyDraw then
        sw.current.furyDraw()   -- a kind of help keeps only its rows with the word
    end
end

-- The search box. Returns its frame.
local function AddSearch(W, top)
    local T, win, name = W.T, W.win, W.name
    local searchBack = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Search", win, "ZO_EditBackdrop")
    searchBack:SetDimensions(MENU_W, 30)
    searchBack:SetAnchor(TOPLEFT, W.frame, TOPLEFT, PAD, top)
    W.search = WINDOW_MANAGER:CreateControlFromVirtual(name .. "SearchEdit", searchBack, "ZO_DefaultEditForBackdrop")
    T.SkinEdit(searchBack, W.search)
    local hint = Label(W, searchBack, T.FONT_BODY, T.MUTED, MENU_W - 20)
    hint:SetText(GetString(SI_LIBFURY_SEARCH_SETTINGS))
    hint:SetAnchor(LEFT, searchBack, LEFT, 10, 0)
    hint:SetDrawLayer(DL_CONTROLS)
    hint:SetDrawLevel(10)
    W.search:SetHandler("OnTextChanged", function(self)
        hint:SetHidden(self:GetText() ~= "")
        Filter(W)
    end)
    W.search:SetHandler("OnEscape", function(self)
        if self:GetText() ~= "" then self:SetText("") else self:LoseFocus() end
    end)
    T.Tip(searchBack, GetString(SI_LIBFURY_TYPE_A_WORD_TO_KEEP_ONLY))
    return searchBack
end

-- The Jump to row, between the search box and the menu. Returns the control the menu hangs under.
local function AddJumpRow(W, searchBack)
    local T, sw, win, name = W.T, W.sw, W.win, W.name
    if not sw.jump then return searchBack end
    local jump = WINDOW_MANAGER:CreateControl(name .. "Jump", win, CT_CONTROL)
    jump:SetAnchor(TOPLEFT, searchBack, BOTTOMLEFT, 0, 8)
    local label = WINDOW_MANAGER:CreateControl(name .. "JumpLabel", jump, CT_LABEL)
    label:SetFont(T.FONT_BODY)
    Paint(label, T.SUB)
    label:SetText(GetString(SI_LIBFURY_JUMP_TO))
    label:SetAnchor(TOPLEFT, jump, TOPLEFT, 6, 0)
    local x, y, gap, h = 6 + label:GetTextWidth() + 10, 0, 14, label:GetTextHeight()
    local function Place(entry)
        local link = JumpLink(W, jump, entry.title, T.FONT_BODY, T.VIOLET,
            string.format(GetString(SI_LIBFURY_SCROLLS_THE_LIST_TO_THE_GROUP), entry.title), function() JumpTo(W, entry) end)
        local w, lh = link:GetDimensions()
        h = zo_max(h, lh)
        if x + w > MENU_W and x > 6 then x, y = 6, y + h + 2 end
        link:SetAnchor(TOPLEFT, jump, TOPLEFT, x, y)
        x = x + w + gap
    end
    for _, entry in ipairs(sw.entries) do
        if entry.group then Place(entry) end
    end
    jump:SetDimensions(MENU_W, y + h)
    return jump
end

local function AddMenu(W, menuTop)
    local T, sw, win, name = W.T, W.sw, W.win, W.name
    W.menu = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Menu", win, "ZO_ScrollContainer")
    W.menu:SetAnchor(TOPLEFT, menuTop, BOTTOMLEFT, 0, 10)
    W.menu:SetAnchor(BOTTOMLEFT, W.frame, BOTTOMLEFT, PAD, -PAD)
    W.menu:SetWidth(MENU_W)
    W.menuChild = W.menu:GetNamedChild("ScrollChild")
    -- The menu rows you see first are made at once, the rest (below the fold) a few per frame.
    -- Before, every row was made in the click that opened the window.
    local made = 0
    local function MakeRows(upTo)
        while made < upTo and made < #sw.entries do
            made = made + 1
            local row = MenuRow(W, sw.entries[made], made)
            sw.rows[made] = row
            row.Refresh()
        end
    end
    MakeRows(MENU_FIRST)
    if made < #sw.entries then
        LibAsync:Create(name .. "MenuRows"):Call(function()
            MakeRows(made + 1)
            sw.rows[made]:SetHidden(true)
            if made < #sw.entries then return true end
            Filter(W)
            for _, row in ipairs(sw.rows) do row.Refresh() end   -- see sw:Show
            return false
        end)
    end
    sw.empty = Label(W, W.menuChild, T.FONT_BODY, T.MUTED, MENU_W - 20)
    sw.empty:SetText(GetString(SI_LIBFURY_NOTHING_FOUND_ESC_CLEARS_THE_SEARCH))
    sw.empty:SetAnchor(TOPLEFT, W.menuChild, TOPLEFT, 12, 6)
end

S.Filter, S.AddSearch, S.AddJumpRow, S.AddMenu = Filter, AddSearch, AddJumpRow, AddMenu
