-- The settings window, part 6: kinds of help. An addon with many features sorts them by what they do for you
-- (opts.kinds). Each kind is one page of short rows; the few choices that repeat are small buttons at the end of
-- every row, and the rest of the picked row's settings are on a card on the right. More in docs/CODE-NOTES.md.

local L = LibFury
local Inner = L.inner
local S = Inner.Settings
local Paint = Inner.Paint
local Value, Plain, NewName, Label, Place, Off = S.Value, S.Plain, S.NewName, S.Label, S.Place, S.Off

local PAD = S.PAD
local CARD_W = 340
S.KINDS_W = 1180                                   -- the window with a card on its right
local ROW_H, ROW_GAP = 32, 2
local CHIP_H, CHIP_GAP, CHIP_PAD = 24, 6, 10
local SCROLL_W = 28
local TICK = "|t16:16:EsoUI/Art/Cadwell/check.dds:inheritcolor|t "
local NO_ENTRY = {}                                -- a card is not a page of the menu

-- A row has something on when one of its small buttons is lit; a row without buttons says so itself (row.state).
local function RowOn(row)
    for _, option in pairs(row.chips or {}) do
        if option.getFunc() == true then return true end
    end
    return row.state ~= nil and row.state() == true
end

-- What a column's button says while it is off: its own word (column.off), "Off" for the plain on/off column,
-- nothing (the same word, unlit) for a column that names what the row does.
local function OffWord(column)
    if column.off then return Plain(Value(column.off)) end
    if column.key == "on" then return GetString(SI_CHECK_BUTTON_OFF) end
end

-- Columns whose word only tells the ways of one row apart. On a row with no other small button they say On or Off.
-- Not "skip" and "hide": "Friend online lines: On" would read as the opposite.
local PLAIN = { button = true, auto = true, show = true, alert = true }
local ON_OFF = { key = "on", title = SI_CHECK_BUTTON_ON }

-- The column a row's button is drawn as.
local function ShownAs(row, column)
    if PLAIN[column.key] and NonContiguousCount(row.chips) == 1 then return ON_OFF end
    return column
end

-- Small buttons: a word that is lit (with a tick) when on
local function PaintChip(chip)
    local T, option = chip.furyT, chip.furyOption
    local on, off = option.getFunc() == true, Off(option)
    chip.furyIsOn = on
    chip.label:SetText(on and (TICK .. chip.furyWord) or chip.furyOffWord or chip.furyWord)
    Paint(chip.label, (on and not off) and T.TEXT or T.MUTED)
    local r, g, b = (on and T.VIOLET or T.EDGE):UnpackRGB()
    chip.back:SetColor(r, g, b, off and 0.15 or (on and 0.55 or 0.3))
end

-- A click does the button's job and also opens its row's settings on the card. A grayed-out button only opens them.
-- A row that "Only what is on" hides with this click leaves the card as it is.
local function ChipUp(chip, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local W, option, row = chip.furyW, chip.furyOption, chip.furyRow
    if not Off(option) then option.setFunc(not chip.furyIsOn) end
    if row and (RowOn(row.furyRow) or not W.sw.onlyOn) then row.furyPage.sel = row end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    W.Changed()
end

local function ChipEnter(chip)
    local text = Value(chip.furyOption.tooltip)
    local state = GetString(chip.furyIsOn and SI_LIBFURY_KIND_CHIP_ON or SI_LIBFURY_KIND_CHIP_OFF)
    chip.furyT.ShowTip(chip, { title = chip.furyWhat, text = (text and text ~= "") and (text .. "\n\n" .. state) or state })
end

local function ChipExit(chip) chip.furyT.HideTip() end

local CHIP_OWN = { OnMouseUp = ChipUp, OnMouseEnter = ChipEnter, OnMouseExit = ChipExit }

-- option: a check box of the option list. word: what the button says. what: the title of its hover tip.
local function NewChip(W, parent, option, word, what, width)
    local T = W.T
    local chip = L.Make(NewName(W), parent, "Control", CHIP_OWN)
    chip:SetDimensions(width, CHIP_H)
    chip:SetMouseEnabled(true)
    chip.back = T.Rect(NewName(W), chip, T.EDGE, DL_CONTROLS, 1)
    chip.back:SetAnchorFill(chip)
    chip.label = Label(W, chip, T.Font(L.FONT_16), T.MUTED, width)
    chip.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    chip.label:SetMaxLineCount(1)
    chip.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    chip.label:SetAnchor(CENTER, chip, CENTER, 0, 0)
    chip.label:SetDrawLayer(DL_TEXT)
    chip.furyT, chip.furyW, chip.furyOption, chip.furyWord, chip.furyWhat = T, W, option, word, what
    return chip
end

-- How wide each column's button is: its word with a tick or its off word, measured once for the page.
local function ChipWidths(W, page, columns)
    local probe = Label(W, page, W.T.Font(L.FONT_16), W.T.MUTED, 400)
    probe:SetHidden(true)
    local widths, total = {}, 0
    for i, column in ipairs(columns) do
        probe:SetText(TICK .. Plain(Value(column.title)))
        local lit = probe:GetTextWidth()
        probe:SetText(OffWord(column) or "")
        widths[i] = zo_ceil(zo_max(lit, probe:GetTextWidth())) + 2 * CHIP_PAD
        total = total + widths[i] + CHIP_GAP
    end
    return widths, total
end

-- The card: the rest of the picked row's settings, on the right
local function BuildCard(W, kind, row)
    local T = W.T
    local card = WINDOW_MANAGER:CreateControl(NewName(W), W.cardChild, CT_CONTROL)
    local width = CARD_W - SCROLL_W
    card:SetWidth(width)
    card.refresh = {}
    local P = { T = T, W = W, page = card, width = width, entry = NO_ENTRY, height = 0, stack = true }
    local title = Label(W, card, T.FONT_HEADER, T.BLUE, width)
    title:SetText(row.title)
    Place(P, title, title:GetTextHeight(), 0)
    local line = T.Rect(NewName(W), card, T.VIOLET, DL_CONTROLS, 1)
    line:SetDimensions(width, 2)
    T.FadeRight(line, T.VIOLET)
    Place(P, line, 2, 6)
    -- The row's small buttons as plain switches, then everything else it has.
    for _, column in ipairs(kind.columns) do
        local option = row.chips[column.key]
        if option and not option.furyToggle then S.Add(P, option) end
    end
    for _, option in ipairs(row.controls) do S.Add(P, option) end
    card:SetHeight(P.height + 20)
    return card
end

local function DrawCard(W, page)
    local sw = W.sw
    local row = page.sel and page.sel.furyRow
    local card = row and sw.cards[row]
    if row and not card then
        card = BuildCard(W, page.kind, row)
        sw.cards[row] = card
    end
    if sw.card ~= card then
        if sw.card then
            sw.card:SetParent(sw.holder)
            sw.card:ClearAnchors()
        end
        sw.card = card
        if card then
            card:SetParent(W.cardChild)
            card:ClearAnchors()
            card:SetAnchor(TOPLEFT, W.cardChild, TOPLEFT, 0, 0)
            ZO_Scroll_ResetToTop(W.card)
        end
    end
    W.cardHint:SetHidden(card ~= nil)
    for _, refresh in ipairs(card and card.refresh or {}) do refresh() end
end

-- The rows of a page
local function Pick(control)
    local page = control.furyPage
    if page.sel == control then return end
    page.sel = control
    page.furyDraw()
end

local function RowUp(control, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    Pick(control)
end

local function RowEnter(control)
    control.furyHover = true
    control.back:SetHidden(false)
    local row = control.furyRow
    if row.tip and row.tip ~= "" then
        control.furyT.ShowTip(control, { title = row.title, text = row.tip })
    end
end

local function RowExit(control)
    control.furyHover = false
    control.back:SetHidden(control.furyPage.sel ~= control)
    control.furyT.HideTip()
end

local NAME_MIN = 200   -- what a row keeps for its name at least
local ROW_OWN = { OnMouseUp = RowUp, OnMouseEnter = RowEnter, OnMouseExit = RowExit }

-- How wide a row's own small buttons are together.
local function OwnWidth(columns, row, widths)
    local used = 0
    for i, column in ipairs(columns) do
        if row.chips[column.key] then used = used + widths[i] + CHIP_GAP end
    end
    return used
end

-- One small button, x from the row's end.
local function AddChip(W, control, option, column, width, x)
    local title, onOff = control.furyRow.title, column == ON_OFF
    local word = onOff and GetString(column.title) or Plain(Value(column.title))
    local long = column.long and Plain(Value(column.long)) or word   -- column.long: its whole name
    local chip = NewChip(W, control, option, word, onOff and title or (long .. ": " .. title), width)
    chip.furyOffWord, chip.furyRow = OffWord(column), control
    chip:SetAnchor(RIGHT, control, RIGHT, x, 0)
    control.chips[#control.chips + 1] = chip
end

local function NewRow(W, page, row, widths, chipsWidth)
    local T, width = W.T, page.furyWidth
    local control = L.Make(NewName(W), page, "Control", ROW_OWN)
    control:SetDimensions(width, ROW_H)
    control:SetMouseEnabled(true)
    control.furyT, control.furyPage, control.furyRow, control.chips = T, page, row, {}
    control.back = T.Rect(NewName(W), control, T.SELECT, DL_BACKGROUND, 2)
    control.back:SetAnchorFill(control)
    -- Every column keeps its place while all of them fit in half the row. If not, a row packs only its own
    -- buttons at its end, narrower when they would leave the name less than NAME_MIN.
    local grid, used = chipsWidth <= width / 2, OwnWidth(page.kind.columns, row, widths)
    local scale = zo_min(1, (width - NAME_MIN) / zo_max(used, 1))
    local x = -4
    for i = #page.kind.columns, 1, -1 do
        local column = page.kind.columns[i]
        local option = row.chips[column.key]
        local wide = grid and widths[i] or zo_floor(widths[i] * scale)
        local shown = ShownAs(row, column)
        if option and shown == ON_OFF then
            AddChip(W, control, option, shown, widths.onOff, -4)   -- always at the row's end, under each other
            x = -4 - widths.onOff - CHIP_GAP
            break
        end
        if option then AddChip(W, control, option, column, wide, x) end
        if option or grid then x = x - wide - CHIP_GAP end
    end
    control.label = Label(W, control, T.FONT_BODY, T.TEXT, width + x - 16)
    control.label:SetAnchor(LEFT, control, LEFT, 8, 0)
    control.label:SetMaxLineCount(1)
    control.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    control.label:SetText(row.title)
    -- A row without small buttons says On or Off in words.
    if #control.chips == 0 and row.state then
        control.word = Label(W, control, T.FONT_BOLD, T.MUTED, 60)
        control.word:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        control.word:SetAnchor(RIGHT, control, RIGHT, -8, 0)
    end
    return control
end

local function PaintRow(control, on)
    local T = control.furyT
    for _, chip in ipairs(control.chips) do PaintChip(chip) end
    if control.word then
        control.word:SetText(GetString(on and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF))
        Paint(control.word, on and T.GOOD or T.MUTED)
    end
    control.back:SetHidden(control.furyPage.sel ~= control and not control.furyHover)
end

-- Lays the page out again: only the rows the search finds, and with "Only what is on" only those.
local function Draw(W, page)
    local sw = W.sw
    local words = zo_strlower(W.search and W.search:GetText() or "")
    PaintChip(page.only)
    local y, first, picked = page.furyTop, nil, false
    for _, control in ipairs(page.rows) do
        local row = control.furyRow
        local on = RowOn(row)
        local shown = (words == "" or zo_plainstrfind(row.words, words)) and (on or not sw.onlyOn)
        control:SetHidden(not shown)
        if shown then
            control:ClearAnchors()
            control:SetAnchor(TOPLEFT, page, TOPLEFT, 0, y)
            y = y + ROW_H + ROW_GAP
            first = first or control
            picked = picked or control == page.sel
        end
    end
    if not picked then page.sel = first end
    for _, control in ipairs(page.rows) do
        if not control:IsHidden() then PaintRow(control, RowOn(control.furyRow)) end
    end
    page.none:SetHidden(first ~= nil)
    page.none:SetText(GetString(sw.onlyOn and SI_LIBFURY_KIND_NONE_ON or SI_LIBFURY_BH_FOUND_NONE))
    page:SetHeight(y + 40)
    DrawCard(W, page)
end

-- "Only what is on", at the top right of every kind's page. One choice for the whole window.
local function AddOnly(W, P)
    local T, sw, page = W.T, W.sw, P.page
    local word = GetString(SI_LIBFURY_KIND_ONLY_ON)
    local option = { tooltip = GetString(SI_LIBFURY_KIND_ONLY_ON_TIP),
        getFunc = function() return sw.onlyOn == true end, setFunc = function(on) sw.onlyOn = on end }
    local probe = Label(W, page, T.Font(L.FONT_16), T.MUTED, 400)
    probe:SetHidden(true)
    probe:SetText(TICK .. word)
    local holder = WINDOW_MANAGER:CreateControl(NewName(W), page, CT_CONTROL)
    holder:SetDimensions(P.width, CHIP_H)
    Place(P, holder, CHIP_H, 10)
    page.only = NewChip(W, holder, option, word, word, zo_ceil(probe:GetTextWidth()) + 2 * CHIP_PAD)
    page.only:SetAnchor(RIGHT, holder, RIGHT, -4, 0)
end

function S.BuildKindPage(W, entry)
    local T, kind = W.T, entry.kind
    local width = W.windowW - S.MENU_W - 4 * PAD - CARD_W - SCROLL_W
    local page = WINDOW_MANAGER:CreateControl(NewName(W), W.bodyChild, CT_CONTROL)
    page:SetWidth(width)
    page.kind, page.furyWidth, page.rows = kind, width, {}
    local P = { T = T, W = W, page = page, width = width, entry = entry, height = 0 }
    S.AddTitle(P, entry)
    AddOnly(W, P)
    page.furyTop = P.height + 8
    local widths, chipsWidth = ChipWidths(W, page, kind.columns)
    widths.onOff = ChipWidths(W, page, { { key = ON_OFF.key, title = GetString(ON_OFF.title) } })[1]
    for index, row in ipairs(kind.rows) do page.rows[index] = NewRow(W, page, row, widths, chipsWidth) end
    page.none = Label(W, page, T.FONT_BODY, T.MUTED, width)
    page.none:SetAnchor(TOPLEFT, page, TOPLEFT, 8, page.furyTop + 4)
    function page.furyDraw() Draw(W, page) end
    page.refresh = { page.furyDraw }
    return page
end

-- The card's place: right of the page, with a thin line between. Hidden on a page that is not a kind of help.
function S.AddCard(W, top)
    local T, win, frame, name = W.T, W.win, W.frame, W.name
    W.card = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Card", win, "ZO_ScrollContainer")
    W.card:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -PAD, top)
    W.card:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -PAD, -PAD)
    W.card:SetWidth(CARD_W)
    W.cardChild = W.card:GetNamedChild("ScrollChild")
    W.cardLine = T.Rect(name .. "CardLine", win, T.EDGE, DL_BACKGROUND, 2)
    W.cardLine:SetAlpha(0.7)
    W.cardLine:SetAnchor(TOPRIGHT, W.card, TOPLEFT, -PAD / 2, 0)
    W.cardLine:SetAnchor(BOTTOMRIGHT, W.card, BOTTOMLEFT, -PAD / 2, 0)
    W.cardLine:SetWidth(1)
    W.cardHint = Label(W, W.cardChild, T.FONT_BODY, T.MUTED, CARD_W - SCROLL_W)
    W.cardHint:SetText(GetString(SI_LIBFURY_KIND_CARD_HINT))
    W.cardHint:SetAnchor(TOPLEFT, W.cardChild, TOPLEFT, 0, 4)
end

-- The page is as wide as the window lets it: up to the card on a kind of help, up to the edge on any other page.
function S.FitBody(W, entry)
    if not W.card then return end
    local wide = entry.kind ~= nil
    W.card:SetHidden(not wide)
    W.cardLine:SetHidden(not wide)
    W.body:ClearAnchors()
    W.body:SetAnchor(TOPLEFT, W.frame, TOPLEFT, PAD * 2 + S.MENU_W, W.bodyTop)
    W.body:SetAnchor(BOTTOMRIGHT, W.frame, BOTTOMRIGHT, wide and -(2 * PAD + CARD_W) or -PAD, -PAD)
end

-- What a search looks through for one row: its name, its hover text and everything on its card.
local function RowWords(row)
    local inside = {}
    for _, option in pairs(row.chips) do inside[#inside + 1] = option end
    for _, option in ipairs(row.controls) do inside[#inside + 1] = option end
    local words = S.Words({ controls = inside }, { row.title, row.tip or "" })
    return zo_strlower(table.concat(words, " "))
end

local function CountOn(kind)
    local count = 0
    for _, row in ipairs(kind.rows) do
        if RowOn(row) then count = count + 1 end
    end
    return count
end

-- The kinds of help come first in the menu, after the overview.
function S.AddKinds(entries, opts)
    local at = opts.overview and 1 or 0
    for index, kind in ipairs(opts.kinds) do
        local words = {}
        for _, row in ipairs(kind.rows) do
            row.title, row.tip = Plain(Value(row.title)), Value(row.tip)
            row.chips, row.controls = row.chips or {}, row.controls or {}
            row.words = RowWords(row)
            words[#words + 1] = row.words
        end
        local title, text = Plain(Value(kind.title)), Value(kind.text)
        table.insert(entries, at + index, { title = title, kind = kind, controls = {}, intro = text, tip = text,
            count = function() return CountOn(kind) end, words = zo_strlower(title) .. " " .. table.concat(words, " ") })
    end
end

Inner.AddPart(function(T, K)
    -- A small button for an option that is not a check box: the Chat lines list (lines or no lines), or a list
    -- with one choice that means off (option.offValue, e.g. "No sound"). The list itself stays on the card.
    function T.ToggleOf(option, name)
        if option.type == "checkbox" then return option end
        local toggle = { type = "checkbox", name = name, tooltip = option.tooltip, disabled = option.disabled,
            furyToggle = true, getFunc = option.furyChatOn, setFunc = option.furySetChatOn }
        if toggle.getFunc then return toggle end
        toggle.getFunc = function() return option.getFunc() ~= option.offValue end
        toggle.setFunc = function(on)
            if on then return option.setFunc(option.furyWas or option.default) end
            option.furyWas = option.getFunc()
            option.setFunc(option.offValue)
        end
        return toggle
    end

    -- The same kinds for the game's settings page: a heading per kind, and under it a box per row with the row's
    -- small buttons as switches and then everything from its card. Give the result to T.Boxes.
    local function RowOptions(kind, row, out)
        out[#out + 1] = { type = "header", name = row.title, state = function() return RowOn(row) end }
        for _, column in ipairs(kind.columns) do
            local option = row.chips and row.chips[column.key]
            if option and not option.furyToggle then out[#out + 1] = option end
        end
        for _, option in ipairs(row.controls or {}) do out[#out + 1] = option end
    end

    function T.KindOptions(kinds, out)
        out = out or {}
        for index, kind in ipairs(kinds) do
            -- kind.reference: the heading's name on the page, for a Jump to link
            kind.reference = kind.reference or (K.ADDON_NAME .. "_Kind" .. index)
            out[#out + 1] = { type = "header", name = kind.title, group = true, reference = kind.reference }
            for _, row in ipairs(kind.rows) do RowOptions(kind, row, out) end
        end
        return out
    end

    -- The door: one big button, first on the game's settings page, that opens the addon's own settings window.
    function T.DoorOption(onClick, key)
        local reference = K.ADDON_NAME .. "_Door" .. (key or "")   -- key: for an addon with several pages
        return { type = "custom", width = "full", minHeight = 56, reference = reference, createFunc = function(control)
            local width = control:GetWidth()
            if width < 100 then width = 510 end   -- LibAddonMenu's full-width row
            local button = T.Button(reference .. "Button", control, GetString(SI_LIBFURY_KIND_DOOR), onClick,
                string.format(GetString(SI_LIBFURY_KIND_DOOR_TIP), K.MENU_NAME))
            button:SetDimensions(width, 48)
            button:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 4)
        end }
    end
end)

-- Kinds made from an addon's boxed settings list (T.Boxes): a group heading starts a kind, each box is a row.
-- Small buttons: On (a check box marked furyOn, or the box's first one when it says what the box's state says),
-- Chat (its Chat lines list), and an option marked furyChip = <a column key of opts.columns>. docs/CODE-NOTES.md.
local function ChipKey(box, option, first)
    if option.furyChatOn then return "chat" end
    if option.furyChip then return option.furyChip end
    if option.type ~= "checkbox" or option.furyOn == false then return end
    local same = first and box.state and (box.state() == true) == (option.getFunc() == true)
    return (option.furyOn or same) and "on" or nil
end

local function BoxRow(T, box)
    local title = Plain(Value(box.furyPlain or box.name))
    local row = { title = title, chips = {}, controls = {}, state = box.state }
    local first = true
    for _, option in ipairs(box.controls or {}) do
        local key = ChipKey(box, option, first)
        local text = option.type == "description" or option.type == "header"
        first = first and text
        if key and not row.chips[key] then row.chips[key] = T.ToggleOf(option, title) end
        if row.chips[key or ""] ~= option then row.controls[#row.controls + 1] = option end
        row.tip = row.tip or (option.type == "description" and option.text) or option.tooltip
    end
    return row
end

local function NewKind(title, opts)
    local columns = { { key = "on", title = GetString(SI_CHECK_BUTTON_ON) } }
    for _, column in ipairs(opts.columns or {}) do columns[#columns + 1] = column end
    columns[#columns + 1] = { key = "chat", title = GetString(SI_LIBFURY_KIND_CHAT) }
    local text = opts.texts and opts.texts[title] or opts.text or GetString(SI_LIBFURY_KIND_BOXES_TEXT)
    return { title = title, text = text, columns = columns, rows = {} }
end

-- A box marked furyRows is a kind of its own: a row for each of its tick boxes. What else it holds is on the
-- card of a first row with the box's name.
local function RowsKind(T, box, opts)
    local title = Plain(Value(box.furyPlain or box.name))
    local kind = NewKind(title, opts)
    local top = { title = title, chips = {}, controls = {} }
    for _, option in ipairs(box.controls or {}) do
        if option.type == "checkbox" then
            kind.rows[#kind.rows + 1] = { title = Plain(Value(option.name)), tip = Value(option.tooltip),
                chips = { on = option }, controls = {} }
        elseif option.type == "description" and not top.tip then
            top.tip = option.text
        elseif option.type ~= "header" then
            top.controls[#top.controls + 1] = option
            if option.furyChatOn then top.chips.chat = T.ToggleOf(option, title) end
        end
    end
    kind.text = top.tip or kind.text
    top.tip = top.tip or kind.text
    if #top.controls > 0 then table.insert(kind.rows, 1, top) end
    return kind
end

-- Only the columns a kind uses, and only the kinds that have rows.
local function UsedOnly(kinds)
    local out = {}
    for _, kind in ipairs(kinds) do
        local used, columns = {}, {}
        for _, row in ipairs(kind.rows) do
            for key in pairs(row.chips) do used[key] = true end
        end
        for _, column in ipairs(kind.columns) do
            if used[column.key] then columns[#columns + 1] = column end
        end
        kind.columns = columns
        if #kind.rows > 0 then out[#out + 1] = kind end
    end
    return out
end

Inner.AddPart(function(T)
    -- The boxes every addon has are not features: they come back as `rest`, the pages after the kinds, and so do
    -- a box marked furyRest and what follows a plain heading.
    local SHARED = { [GetString(SI_LIBFURY_CHAT_MESSAGES)] = true, [GetString(SI_LIBFURY_THEME)] = true,
        [GetString(SI_LIBFURY_WINDOWS)] = true }

    function T.BoxKinds(options, opts)
        opts = opts or {}
        local kinds, rest, kind, tail = {}, {}, nil, false
        for _, option in ipairs(options) do
            local name = Plain(Value(option.furyPlain or option.name or ""))
            local box = option.type == "submenu"
            if option.type == "header" and option.group then
                kind = NewKind(name, opts)
                kinds[#kinds + 1] = kind
                tail = false
            elseif box and option.furyRows then
                kinds[#kinds + 1] = RowsKind(T, option, opts)
                tail = false
            elseif box and not SHARED[name] and not option.furyRest then
                if not kind then
                    kind = NewKind(opts.kind or GetString(SI_LIBFURY_KIND_FEATURES), opts)
                    kinds[#kinds + 1] = kind
                end
                kind.rows[#kind.rows + 1] = BoxRow(T, option)
                tail = false
            elseif box or (option.type == "header" and not option.sub) then
                rest[#rest + 1] = option
                tail = not box
            elseif tail then
                rest[#rest + 1] = option
            end
        end
        return UsedOnly(kinds), rest
    end

    -- An addon's settings window from its boxed list, made the first time it opens. opts: as T.SettingsWindow
    -- and T.BoxKinds. Put T.DoorOption(function() window:Show() end) first on the page.
    function T.BoxWindow(options, opts)
        local window = {}
        -- The gear opens the game's own page of these settings, unless the addon says otherwise.
        opts.gear = opts.gear or function() LibAddonMenu2:OpenToPanel(opts.panel) end
        opts.gearTip = opts.gearTip or GetString(SI_LIBFURY_KIND_GEAR_TIP)
        local function Made()
            if not window.sw then
                local kinds, rest = T.BoxKinds(options, opts)
                opts.kinds = kinds
                window.sw = T.SettingsWindow(rest, opts)
            end
            return window.sw
        end
        function window:Show(title) Made():Show(title) end
        function window:Toggle() Made():Toggle() end
        function window:Hide() if self.sw then self.sw:Hide() end end
        function window:IsShown() return self.sw ~= nil and self.sw:IsShown() end
        function window:Refresh() if self.sw then self.sw:Refresh() end end
        return window
    end

    -- The same, with the big button that opens it put first on the page: call it on the finished list, right
    -- before LibAddonMenu gets it.
    function T.BoxDoor(options, opts)
        local window = T.BoxWindow(options, opts)
        table.insert(options, 1, T.DoorOption(function() window:Show() end))
        return window
    end
end)
