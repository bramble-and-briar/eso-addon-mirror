-- The board (/fct): one row per character, one tab per group of columns.
-- What each cell says and how it looks is decided in Core/Board.lua; this file only draws it.
local CT = FurysCharacterTracker
local U = CT.Util
local Board = CT.Board
local X = CT.TEXT
local Win = {}
CT.Window = Win

local ROW_TYPE = 1
local ROW_HEIGHT = 28
local MAX_CELLS = 16
local GAP = 6
local ROW_WIDTH = 1368   -- in the smallest window (1420 wide); RowWidth() is the width now
local MIN_W, MIN_H = 1420, 784   -- 1.9.15: the old fixed size is the smallest
local function RowWidth()
    return FurysCharacterTracker_Window:GetWidth() - 52
end
local LIVE_MS = 60000   -- tabs with timers redraw once a minute while the board is open

-- Colors: violet tile = maxed, bar = in progress, dim dash = not started, blue = your own pick.
local T = CT.Theme                    -- Fury Night colors and fonts (LibFury)
local VIOLET = T.RGB.VIOLET
local INK = T.RGB.VOID                -- text on a maxed tile
local FONT_ON_TILE = LibFury.FONT_18_PLAIN   -- 1.9.17: no shadow on the light tile
local TEXT = T.RGB.TEXT
local DIM = T.RGB.MUTED
local PICK = T.RGB.BLUE
local HEAD = T.RGB.BLUE               -- column headers
local SUB = T.RGB.SUB

-- The game's own sort arrows, drawn inside the column title.
local SORT_UP = " |t16:16:EsoUI/Art/Miscellaneous/list_sortUp.dds|t"
local SORT_DOWN = " |t16:16:EsoUI/Art/Miscellaneous/list_sortDown.dds|t"

local ALIGN = { left = TEXT_ALIGN_LEFT, center = TEXT_ALIGN_CENTER }

local function CurrentView()
    return Board.View()
end

-- Hover text --------------------------------------------------------------------------

-- Pinned to the mouse position on the screen, not to the cell: cells are reused and moved
-- every time the board redraws, and a tooltip pinned to one could end up anchored in a loop.
local function ShowTip(text)
    if not text or text == "" then return end
    local x, y = GetUIMousePosition()
    T.ShowTipAt(nil, text, TOPLEFT, GuiRoot, TOPLEFT, x + 18, y + 18)   -- 1.9.10: the Fury Night tip box
end

local function HideTip()
    T.HideTip()
end

-- Gives a control a hover text: `tipFn` returns it when the mouse comes in. Other windows of the
-- addon use this too.
-- 1.9.22: the two handlers are made once and shared by every control (they used to be two new
-- functions per control).
local function TipEnter(self)
    if self.furyRow then T.RowHover(self.furyRow, true) end
    if self.furyEnter then self.furyEnter(self) end
    if self.furyTip then ShowTip(self.furyTip()) end
    T.LightButton(self, true)
end

local function TipExit(self)
    if self.furyRow then T.RowHover(self.furyRow, false) end
    if self.furyExit then self.furyExit(self) end
    T.LightButton(self, false)
    HideTip()
end

local function SetTip(control, tipFn)
    control.furyTip = tipFn
    if not control.furyTipHooked then
        control.furyTipHooked = true
        control:SetHandler("OnMouseEnter", TipEnter)
        control:SetHandler("OnMouseExit", TipExit)
    end
end
Win.SetTip, Win.HideTip = SetTip, HideTip

-- Setup -------------------------------------------------------------------------------

local function Button(name, parent, text, width, tip, onClick)
    local button = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton"))
    button:SetDimensions(width, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    SetTip(button, function() return tip end)
    return button
end
Win.Button = Button

function Win:BuildTabs()
    self.tabs = {}
    local parent = FurysCharacterTracker_WindowViews
    for i, view in ipairs(CT.VIEWS) do
        -- 2026.12.21.07 (one-product review, A4): the shared Fury tab (LibFury T.Tab), the same as
        -- every other Fury window: a button, with the violet line under the tab you are on. It
        -- was a label drawn here. tab.label is that button; its text control is tab.text.
        local button = T.Tab("FurysCharacterTracker_WindowTab" .. i, parent)
        button:SetText(view.title)
        local tab = { view = view, label = button, text = button:GetLabelControl() }
        SetTip(button, function() return view.tip end)
        button:SetHandler("OnClicked", function() self:Show(view.id) end)
        self.tabs[i] = tab
    end
    self:LayoutTabs()
end

-- 2026.12.11.03: only the tabs turned on in Settings > Tabs to track sit in the row. Laid out again
-- only when that list changes.
function Win:LayoutTabs()
    local shown, ids = {}, {}
    for _, view in ipairs(Board.Views()) do shown[view.id] = true ids[#ids + 1] = view.id end
    local key = table.concat(ids, ",")
    if key == self.tabsKey then return end
    self.tabsKey = key
    local parent, x = FurysCharacterTracker_WindowViews, 0
    -- 1.7.0: with many tabs the row can run out of room, so the space around each title
    -- shrinks until every tab fits.
    local pad, textWidth = 22, 0
    local room = parent:GetWidth()
    -- 2026.12.21.07: the shared tab font first; when the tabs you track don't fit with it, the
    -- smaller font this row had before.
    for _, font in ipairs({ T.FONT_TAB, T.Font(LibFury.FONT_16) }) do
        textWidth = 0
        for _, tab in ipairs(self.tabs) do
            tab.label:SetFont(font)
            if shown[tab.view.id] then textWidth = textWidth + zo_round(tab.text:GetTextWidth()) end
        end
        if room <= 0 or textWidth + #ids * 10 <= room then break end
    end
    if room > 0 and textWidth + #ids * (pad + 2) > room then
        pad = math.max(8, math.floor((room - textWidth) / #ids) - 2)
    end
    for _, tab in ipairs(self.tabs) do
        local label = tab.label
        label:ClearAnchors()
        tab.shown = shown[tab.view.id] == true
        label:SetHidden(not tab.shown)
        if tab.shown then
            local width = zo_round(tab.text:GetTextWidth()) + pad
            label:SetDimensions(width, 30)
            label:SetAnchor(LEFT, parent, LEFT, x, 0)
            x = x + width + 2
        end
    end
end

function Win:PaintTab(tab)
    T.TabActive(tab.label, tab.active == true)
end

function Win:Initialize()
    self.control = FurysCharacterTracker_Window
    self.list = FurysCharacterTracker_WindowList
    SCENE_MANAGER:RegisterTopLevel(FurysCharacterTracker_Window, false)
    FurysCharacterTracker_Window:SetHandler("OnHide", function()
        HideTip()
        EVENT_MANAGER:UnregisterForUpdate(CT.name .. "Board")
    end)

    ZO_ScrollList_AddDataType(self.list, ROW_TYPE, "FurysCharacterTracker_Row", ROW_HEIGHT, function(control, data)
        CT.ThemeRow(control, "FurysCharacterTracker_Row")
        self:SetupRow(control, data)
    end)

    -- Column headers, made once and reused by every tab.
    self.headers = {}
    for i = 1, MAX_CELLS do
        local label = WINDOW_MANAGER:CreateControl("FurysCharacterTracker_WindowHeaderCol" .. i, FurysCharacterTracker_WindowHeader, CT_LABEL)
        label:SetFont(T.FONT_HEADER)
        label:SetColor(HEAD[1], HEAD[2], HEAD[3], 1)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMouseEnabled(true)
        label:SetHidden(true)
        self.headers[i] = label
    end

    self:BuildTabs()

    -- Buttons under the board (the list is in Data/Text.lua).
    local actions = {
        timers = function() CT.Timers:Toggle() end,
        brag = function() CT.Brag:Toggle() end,
        copy = function() CT.TextWindow:ShowCopy(CT.Pages.DiscordTable(CurrentView().id)) end,
        export = function() CT.ConfirmExport() end,
        scan = function() CT.ReadNow() end,
    }
    -- 2026.12.11.01 (list standard): the Account drop-down and the search box sit on the left,
    -- the actions on the right with Copy for Discord and Export to Excel last (Win:LayoutFooter).
    self.footer = {}
    for i, def in ipairs(X.FOOTER) do
        local button = Button("FurysCharacterTracker_WindowFooter" .. i, FurysCharacterTracker_WindowFooter, def.label, 80, def.tip, actions[def.id])
        self.footer[def.id] = button
    end

    FurysCharacterTracker_WindowLegend:SetText(X.LEGEND)   -- 2026.12.19.04: the ESO theme words it in UI/Fury.lua
    -- 1.5.6: the version sits in the title, and Start here right after it, as in every Fury addon.
    T.SetTitle(FurysCharacterTracker_Window, CT.displayName, CT.version)
    FurysCharacterTracker_WindowSubtitle:SetText("")
    SetTip(FurysCharacterTracker_WindowSummary, function() return self.summaryTip end)

    -- Which account and megaserver you are looking at.
    -- 2026.12.11.01: a standard drop-down (ticked pick), first on the left under the board.
    local picker = T.DropDown("FurysCharacterTracker_WindowAccount", FurysCharacterTracker_WindowFooter)
    self.accountButton = picker
    self.search = T.SearchBox("FurysCharacterTracker_WindowSearch", FurysCharacterTracker_WindowFooter, 190, X.SEARCH_HINT,
        function() self:Refresh() end, X.SEARCH_TIP)

    -- Settings: the gear left of the account button.
    local gear = WINDOW_MANAGER:CreateControl("FurysCharacterTracker_WindowSettings", FurysCharacterTracker_Window, CT_BUTTON)
    gear:SetDimensions(32, 32)
    gear:SetAnchor(TOPRIGHT, FurysCharacterTracker_Window, TOPRIGHT, -52, 10)
    gear:SetNormalTexture("/esoui/art/chatwindow/chat_options_up.dds")
    gear:SetPressedTexture("/esoui/art/chatwindow/chat_options_down.dds")
    gear:SetMouseOverTexture("/esoui/art/chatwindow/chat_options_over.dds")
    gear:SetHandler("OnClicked", function() CT.Settings:Open() end)
    SetTip(gear, function() return X.SETTINGS_TIP end)

    -- Start here: the one-page guide, right after the title (LibFury), as in every Fury addon.
    T.StartButton(FurysCharacterTracker_Window, function() CT.Walkthrough:Show() end, X.START_TIP)
    -- The other Fury addons, one click each, in the title bar (LibFury).
    T.TitleIcons(FurysCharacterTracker_Window, gear)

    local pos = CT.sv.window
    if pos then
        self.control:ClearAnchors()
        self.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    end

    -- 1.9.15 (Albert, as in the Guild Toolset): drag any edge or corner to resize. Never smaller
    -- than the old 1420 x 784, never bigger than the screen; the size is remembered.
    self.resize = T.Resizable(FurysCharacterTracker_Window, {
        minW = MIN_W, minH = MIN_H,
        get = function() return CT.sv.windowSize end,
        save = function(w, h) CT.sv.windowSize = { w = w, h = h } end,
        moved = Win.SavePosition,
        onSize = function()
            Win:ApplyWidth()
            if not FurysCharacterTracker_Window:IsHidden() then Win:Refresh() end
        end,
    })
    self.resize:Fit()
end

-- 1.9.15: the bars that were 1384 wide follow the window (18 px room each side).
function Win:ApplyWidth()
    local width = FurysCharacterTracker_Window:GetWidth() - 36
    for _, name in ipairs({ "Views", "ViewsLine", "Summary", "Header", "HeaderLine", "TotalsLine", "Totals", "Footer" }) do
        FurysCharacterTracker_Window:GetNamedChild(name):SetWidth(width)
    end
end

function Win.SavePosition()
    CT.sv.window = { x = FurysCharacterTracker_Window:GetLeft(), y = FurysCharacterTracker_Window:GetTop() }
end

-- Show / hide -------------------------------------------------------------------------

function Win:Toggle()
    if FurysCharacterTracker_Window:IsHidden() then self:Show() else self:Hide() end
end

function Win:Show(viewId)
    if viewId then CT.sv.lastView = viewId end
    CT.sv.boardOpened = true   -- 2026.12.11.08: the board is made ready after login from now on
    self:StopWarm()
    if FurysCharacterTracker_Window:IsHidden() and self.resize then self.resize:Fit() end
    SCENE_MANAGER:ShowTopLevel(FurysCharacterTracker_Window)
    CT.Raise(FurysCharacterTracker_Window)
    self:Refresh()
    -- New install: the Start here walkthrough opens with the board, once (1.9.26).
    if not CT.sv.startShown then
        CT.sv.startShown = true
        CT.Walkthrough:Show()
    end
end

function Win:Hide()
    SCENE_MANAGER:HideTopLevel(FurysCharacterTracker_Window)
end

-- Several things can ask for a redraw in the same moment (a read finishing, a writ changing):
-- they become one redraw a tenth of a second later.
function Win:RefreshIfShown()
    if self.redrawQueued or not self.control or self.control:IsHidden() then return end
    self.redrawQueued = true
    zo_callLater(function()
        self.redrawQueued = false
        if not self.control:IsHidden() then self:Refresh() end
    end, 100)
end

-- Cells -------------------------------------------------------------------------------

-- 1.9.21: one click handler and one hover text for every cell, made once with the cell. They
-- read what the cell shows now (label.furyE, furyColumn, furyUnread), so a redraw no longer hands
-- every cell two new functions.
local RowMenu
local function CellClick(label, button, upInside)
    if not upInside then return end
    local unread = label.furyUnread
    if unread then
        if button == MOUSE_BUTTON_INDEX_RIGHT then RowMenu(nil, unread) end
        return
    end
    local e, column = label.furyE, label.furyColumn
    if not e or not column then return end
    if button == MOUSE_BUTTON_INDEX_RIGHT then
        RowMenu(e)
    elseif column.pick then
        Win.Pick(label, e.id, column.pick.field, column.pick.values)
    elseif column.note then
        CT.TextWindow:ShowNote(e.id)
    else
        CT.Details:Show(e.id)
    end
end

-- 1.9.21: a row makes only as many cells as the tab has columns (it used to make all 16, three
-- controls each, the first time the board opened). A tab with more columns adds the rest then.
local function EnsureCells(row, count)
    row.cells = row.cells or {}
    count = zo_min(MAX_CELLS, count or MAX_CELLS)
    if #row.cells >= count then return end
    local base = row:GetName()
    for i = #row.cells + 1, count do
        local label = WINDOW_MANAGER:CreateControl(base .. "Cell" .. i, row, CT_LABEL)
        label:SetDrawLayer(DL_TEXT)
        label:SetFont(CT.Theme.Font(LibFury.FONT_18))
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMouseEnabled(true)
        row.cells[i] = { label = label, row = row, index = i }
    end
end

-- 1.9.22: a cell's violet tile and progress bar are made the first time the cell needs one (most
-- cells never do). They used to be made for every cell, two thirds of the controls on first open.
local function CellRect(cell, kind)
    local rect = cell[kind]
    if rect then return rect end
    local name = cell.row:GetName() .. (kind == "tile" and "Tile" or "Bar") .. cell.index
    if kind == "tile" then
        -- Above the row's stripe (level 3) and hover highlight (level 5), under the cell text.
        rect = T.Rect(name, cell.row, T.VIOLET, DL_BACKGROUND, 8)
        -- 2026.12.19.04: the ESO theme's accent is the game's white text color, so its tile is a
        -- light grey (white, mostly see-through) that the text stays readable on.
        rect:SetColor(VIOLET[1], VIOLET[2], VIOLET[3], T.ESO and 0.32 or 0.9)
    else
        -- How far along an in-progress cell is: a faint bar from the left edge.
        rect = T.Rect(name, cell.row, T.VIOLET, DL_BACKGROUND, 7)
        rect:SetColor(VIOLET[1], VIOLET[2], VIOLET[3], T.ESO and 0.12 or 0.24)
    end
    rect:SetAnchor(LEFT, cell.row, LEFT, cell.x or 6, 0)
    rect:SetDimensions(cell.w or 10, ROW_HEIGHT - 4)
    cell[kind] = rect
    return rect
end

local function PlaceRect(rect, row, x, width)
    rect:ClearAnchors()
    rect:SetAnchor(LEFT, row, LEFT, x, 0)
    rect:SetDimensions(width, ROW_HEIGHT - 4)
end

local function HideRects(cell)
    if cell.tile then cell.tile:SetHidden(true) end
    if cell.bar then cell.bar:SetHidden(true) end
end

-- Cells of the board's rows get their click and hover text once (not the totals row).
local function HookCell(cell)
    local label = cell.label
    if label.furyCellHooked then return end
    label.furyCellHooked = true
    SetTip(label, function()
        if label.furyUnreadTip then return label.furyUnreadTip end
        if label.furyE and label.furyColumn then return Board.Tip(label.furyColumn, label.furyE) end
    end)
    label:SetHandler("OnMouseUp", CellClick)
end

-- Draws one cell from what Core/Board.lua says about it.
local function PaintCell(cell, column, e)
    local look = Board.Cell(column, e)
    local text = look.text
    local icon = column.icon and column.icon(e)
    if icon then text = U.Icon(icon, 20) .. " " .. text end
    if look.maxed then CellRect(cell, "tile"):SetHidden(false) elseif cell.tile then cell.tile:SetHidden(true) end
    if look.pct then
        local bar = CellRect(cell, "bar")
        bar:SetHidden(false)
        bar:SetWidth(math.max(2, zo_round(column.width * math.min(1, look.pct))))
    elseif cell.bar then
        cell.bar:SetHidden(true)
    end
    cell.label:SetText(text)
    -- 1.9.17 (Albert: numbers on the violet tiles looked blurry): dark text on a light tile gets no
    -- shadow. The thick shadow drew a dark halo around dark letters, which read as a blur.
    cell.label:SetFont(CT.Theme.Font(look.maxed and FONT_ON_TILE or LibFury.FONT_18))
    local rgb = (look.maxed and INK) or (look.warn and T.RGB.WARN) or (look.pick and PICK) or (look.dim and DIM) or TEXT
    cell.label:SetColor(rgb[1], rgb[2], rgb[3], 1)
end

local function LayoutCells(row, columns)
    row:SetWidth(RowWidth())   -- 1.9.15: rows follow the window
    local x = 6
    for i, cell in ipairs(row.cells) do
        local column = columns[i]
        if column then
            cell.x, cell.w = x, column.width
            if cell.tile then PlaceRect(cell.tile, row, x, column.width) end
            if cell.bar then PlaceRect(cell.bar, row, x, column.width) end
            cell.label:ClearAnchors()
            cell.label:SetAnchor(LEFT, row, LEFT, x + 4, 0)
            cell.label:SetDimensions(column.width - 8, ROW_HEIGHT)
            cell.label:SetHorizontalAlignment(ALIGN[column.align] or TEXT_ALIGN_CENTER)
            cell.label:SetHidden(false)
            x = x + column.width + GAP
        else
            cell.label:SetHidden(true)
            HideRects(cell)
        end
    end
end

-- Menus -------------------------------------------------------------------------------

-- 2026.12.11.01: the pick has a ticked box in front of it (LibFury), not color and "<" alone.
local Marked = T.Pick

-- The accounts and megaservers for the Account drop-down (yours first, then A to Z), and the
-- one on the board now.
local function AccountChoices()
    local choices, current = {}, 1
    for i, entry in ipairs(CT.Accounts()) do
        choices[i] = { id = i, label = CT.ViewLabel(entry), text = entry == CT.home and string.format(GetString(SI_FURYSCHARACTERTRACKER_ACCOUNT_YOU), CT.ViewLabel(entry)) or CT.ViewLabel(entry), entry = entry }
        if entry.world == CT.view.world and entry.account == CT.view.account then current = i end
    end
    return choices, current
end

-- Dropdown of accounts and megaservers.
function Win.PickAccount(owner)
    local choices, current = AccountChoices()
    T.ShowChoices(owner, choices, current, function(id) CT.SetView(choices[id].entry) end)
end

-- Filters left, actions right, Copy for Discord and Export to Excel last.
function Win:LayoutFooter()
    local f = self.footer
    -- 2026.12.11.02: every button as wide as its text (measured here, not when it was made), 8
    -- between them, and the search box takes the room that is left (120 to 220 wide).
    local GAP_X = 8
    local right = { f.timers, f.brag, f.scan, f.copy, f.export }
    local used = self.accountButton:GetWidth() + GAP_X
    for _, button in ipairs(right) do
        local width = T.FitButton(button, 80)
        if not button:IsControlHidden() then used = used + width + GAP_X end
    end
    local room = FurysCharacterTracker_WindowFooter:GetWidth() - used - 16
    self.search:SetWidth(math.max(120, math.min(220, room)))
    T.LayoutBar(FurysCharacterTracker_WindowFooter, { self.accountButton, self.search }, right, GAP_X)
end

-- The rows that hold what is in the search box: the name or anything a column on this tab says.
local function SearchEntries(entries, columns, text)
    return T.SearchRows(entries, text, function(e)
        local parts = { tostring(e.name or "") }
        for _, column in ipairs(columns) do parts[#parts + 1] = tostring(Board.Cell(column, e).text or "") end
        return table.concat(parts, " ")
    end)
end

-- Dropdown for one of your picks. The current choice is marked.
function Win.Pick(owner, id, field, values)
    local current = (CT.Data().manual[id] or {})[field] or ""
    ClearMenu()
    for _, value in ipairs(values) do
        AddMenuItem(Marked(value == "" and (GetString(SI_FURYSCHARACTERTRACKER_NONE)) or CT.Roster.PickText(value), value == current), function()
            CT.Roster:SetManual(id, field, value)
            Win:Refresh()
        end)
    end
    ShowMenu(owner)
end

-- Moving a row changes your own order, so the tab goes back to it if it was sorted by a column.
local function Move(id, where)
    if CT.Roster:Move(id, where) then
        CT.sv.sort[CurrentView().id] = nil
        Win:Refresh()
    end
end

-- Right-click on a row. `e` is the board entry; for a character not read yet, `unread` is what
-- the game says about it.
RowMenu = function(e, unread)   -- 1.9.21: declared above CellClick
    local name = e and e.name or unread.name
    ClearMenu()
    if e then
        AddMenuItem(string.format(GetString(SI_FURYSCHARACTERTRACKER_DETAILS_FOR_NAME), name), function() CT.Details:Show(e.id) end)
        AddMenuItem(e.m.note and (GetString(SI_FURYSCHARACTERTRACKER_EDIT_THE_NOTE)) or GetString(SI_FURYSCHARACTERTRACKER_WRITE_A_NOTE), function() CT.TextWindow:ShowNote(e.id) end)
        AddMenuItem(string.format(GetString(SI_FURYSCHARACTERTRACKER_COPY_NAME_FOR_DISCORD), name), function()
            local entry = CT.Roster:Entry(e.id)
            if entry then CT.TextWindow:ShowCopy(CT.Pages.DiscordCharacter(entry)) end
        end)
        AddMenuItem(GetString(SI_FURYSCHARACTERTRACKER_MOVE_UP), function() Move(e.id, "up") end)
        AddMenuItem(GetString(SI_FURYSCHARACTERTRACKER_MOVE_DOWN), function() Move(e.id, "down") end)
        AddMenuItem(GetString(SI_FURYSCHARACTERTRACKER_MOVE_TO_THE_TOP), function() Move(e.id, "top") end)
        AddMenuItem(GetString(SI_FURYSCHARACTERTRACKER_MOVE_TO_THE_BOTTOM), function() Move(e.id, "bottom") end)
    end
    AddMenuItem(string.format(GetString(SI_FURYSCHARACTERTRACKER_REMOVE_NAME_FROM_THE_BOARD), name), function()
        CT.Roster:Hide(e and e.id or unread.key)
        Win:Refresh()
        U.Print(GetString(SI_FURYSCHARACTERTRACKER_TURNED_OFF_IT_LEFT_THE_BOARD), name)
    end)
    ShowMenu()
end

-- Rows --------------------------------------------------------------------------------

-- A character the addon has not read yet: its name and class (the game knows those for every
-- character), then one line across the row saying how to fill it in.
local function SetupUnreadRow(row, data, columns)
    local info = data.unread
    local tip = Board.UnreadTip(info)
    for i, cell in ipairs(row.cells) do
        HideRects(cell)
        local text
        if i == 1 then text = info.name elseif i == 2 then text = info.class or "" elseif i == 3 then text = X.UNREAD end
        cell.label:SetHidden(text == nil)
        if text then
            if i == 3 then
                -- One wide cell from the third column to the end of the row.
                local x = 6 + columns[1].width + GAP + columns[2].width + GAP + 4
                cell.label:SetDimensions(RowWidth() - x - 6, ROW_HEIGHT)
            end
            cell.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            cell.label:SetText(text)
            cell.label:SetFont(CT.Theme.Font(LibFury.FONT_18))
            cell.label:SetColor(DIM[1], DIM[2], DIM[3], 1)
            cell.label.furyRow = row
            cell.label.furyUnread, cell.label.furyUnreadTip = info, tip
            cell.label.furyE, cell.label.furyColumn = nil, nil
            HookCell(cell)
        end
    end
end

function Win:SetupRow(row, data)
    local columns = self.columns
    EnsureCells(row, zo_max(#columns, 3))
    LayoutCells(row, columns)
    row:GetNamedChild("Stripe"):SetHidden(data.stripe ~= true)
    T.RowHover(row, false)
    if data.unread then return SetupUnreadRow(row, data, columns) end
    local e = data.entry
    for i, cell in ipairs(row.cells) do
        local column = columns[i]
        if column then
            PaintCell(cell, column, e)
            cell.label.furyRow = row
            cell.label.furyE, cell.label.furyColumn = e, column
            cell.label.furyUnread, cell.label.furyUnreadTip = nil, nil
            HookCell(cell)
        end
    end
end

-- The bottom row: how many characters have each column maxed (or the sum, for plain numbers).
function Win:SetupTotals(totals)
    local row = FurysCharacterTracker_WindowTotals
    EnsureCells(row, #self.columns)
    LayoutCells(row, self.columns)
    for i, cell in ipairs(row.cells) do
        if self.columns[i] then
            HideRects(cell)
            cell.label:SetText(totals[i])
            cell.label:SetFont(CT.Theme.Font(LibFury.FONT_18_THICK))
            cell.label:SetColor(VIOLET[1], VIOLET[2], VIOLET[3], 1)
            cell.label:SetMouseEnabled(false)
        end
    end
end

-- 2026.12.11.08 (release checks: the board's first open took 0.8 s, most of it making cells):
-- 30 s after login, with the board closed and out of combat, the rows that fit in the window
-- and their cells are made one row per frame, so the first open only fills them in. Only for
-- players who have opened the board before. Opening the board stops it at once.
-- 2026.12.13.02: the rows are made by a LibAsync task, one row per step, as many steps in a
-- frame as this computer has time for (before: one row per frame on every computer).
local WARM = CT.name .. "Warm"
local warmTask = LibAsync:Create(WARM)
local warmKeys, warmPool

function Win:StopWarm()
    if not warmKeys then return end
    warmTask:Cancel()
    for _, key in ipairs(warmKeys) do warmPool:ReleaseObject(key) end
    warmKeys, warmPool = nil, nil
end

function Win:Warm()
    if self.warmed or not CT.sv.boardOpened or not self.control:IsHidden() then return end
    self.warmed = true
    local view = CurrentView()
    -- 2026.12.21.04 (ESO Profiler: the first click on another tab took 0.34 s, making cells): the
    -- rows get as many cells as the widest tab you track, not only the tab the board opens on.
    local count = 3
    for _, other in ipairs(Board.Views()) do count = zo_max(count, #Board.Columns(other)) end
    local entries, unread = Board.Rows(view)
    local fit = math.ceil(self.list:GetHeight() / ROW_HEIGHT) + 1
    if fit < 2 then fit = 20 end
    local rows = zo_min(#entries + #unread, fit)
    local pool = ZO_ScrollList_GetDataTypeTable(self.list, ROW_TYPE).pool
    local keys = {}
    warmKeys, warmPool = keys, pool
    EnsureCells(FurysCharacterTracker_WindowTotals, count)
    local function Step(task)
        if warmKeys ~= keys then return false end   -- the board was opened: StopWarm gave the rows back
        if #keys >= rows or not self.control:IsHidden() then
            for _, key in ipairs(keys) do pool:ReleaseObject(key) end
            warmKeys, warmPool = nil, nil
            return false
        end
        if IsUnitInCombat("player") then
            task:Delay(1000, Step)
            return false
        end
        local row, key = pool:AcquireObject()
        keys[#keys + 1] = key
        EnsureCells(row, count)
        for _, cell in ipairs(row.cells) do HookCell(cell) end
        return true
    end
    warmTask:Call(Step)
end

-- Refresh -----------------------------------------------------------------------------

-- 1.9.14 (Albert: "numbers are wider" in the header font): the columns share out the row's
-- room by what they hold. Each column is measured (its widest cell, its heading with the sort
-- arrow); a number column too narrow for its text gets the row's unused room first, then
-- borrows from columns with room to spare, so the board keeps its width. Text columns (names)
-- may stay cut (Albert: "focus on numbers").
-- 1.9.15: in a window wider than the old one, the extra room is shared out over the columns
-- in proportion to their widths.
-- 2026.12.21.09 (Albert: "the maxed and other class just keep jumping outside the window"): a tab whose
-- columns add up to more than the row (the Class tab with the Armory build column) shares the
-- row's room out in proportion too, so the last columns never run past the edge.
local function SpreadColumns(columns)
    local total = 0
    for _, column in ipairs(columns) do total = total + column.width end
    if total == 0 then return columns end
    local gaps = 12 + (#columns - 1) * GAP
    local over = total > ROW_WIDTH - gaps
    local extra = RowWidth() - ROW_WIDTH
    if not over and extra <= 0 then return columns end
    local room = RowWidth() - gaps
    local spread = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if over then
            copy.width = zo_floor(column.width * room / total)
        else
            copy.width = column.width + zo_floor(extra * column.width / total)
        end
        spread[i] = copy
    end
    return spread
end

-- 2026.12.21.10: a tab may give a column its own width (view.widths = { [column key] = width }).
local function ViewWidths(columns, view)
    if not view.widths then return columns end
    local own = {}
    for i, column in ipairs(columns) do
        local width = view.widths[column.key]
        if width then
            local copy = {}
            for k, v in pairs(column) do copy[k] = v end
            copy.width = width
            own[i] = copy
        else
            own[i] = column
        end
    end
    return own
end

local function FitColumns(columns, entries)
    local measure = Win.measure
    if not measure then
        measure = WINDOW_MANAGER:CreateControl("FurysCharacterTracker_WindowMeasure", FurysCharacterTracker_Window, CT_LABEL)
        measure:SetHidden(true)
        Win.measure = measure
    end
    local function Width(font, text)
        measure:SetFont(CT.Theme.Font(font))
        text = tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        local icons = 0
        text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
        return measure:GetStringWidth(text) / GetUIGlobalScale() + icons
    end
    local need, used, grows = {}, 12, {}
    for i, column in ipairs(columns) do
        need[i] = Width(T.FONT_HEADER, Board.Title(column)) + 26
        grows[i] = true
        for n, e in ipairs(entries) do
            if n > 200 then break end
            local cell = Board.Cell(column, e)
            local font = cell.maxed and FONT_ON_TILE or LibFury.FONT_18
            local plain = tostring(cell.text or ""):gsub("|t[^|]*|t", ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
            if plain ~= "" and plain ~= "-" and (plain:find("%d") == nil or plain:find("%a%a") ~= nil) then grows[i] = false end
            local width = Width(font, cell.text) + 14
            if width > need[i] then need[i] = width end
        end
        used = used + column.width + (i > 1 and GAP or 0)
    end
    local short, spare = 0, math.max(0, RowWidth() - used)
    for i, column in ipairs(columns) do
        if need[i] > column.width then
            if grows[i] then short = short + need[i] - column.width end
        else spare = spare + column.width - need[i] end
    end
    if short == 0 or spare == 0 then return columns end
    local free = math.max(0, RowWidth() - used)
    local borrow = math.max(0, math.min(short, spare) - free)
    local lend = spare - free
    local fitted = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if need[i] > column.width then
            if grows[i] then copy.width = column.width + math.floor((need[i] - column.width) * math.min(short, spare) / short) end
        elseif lend > 0 then
            copy.width = column.width - math.floor((column.width - need[i]) * borrow / lend)
        end
        fitted[i] = copy
    end
    return fitted
end

function Win:Refresh()
    HideTip()
    self:LayoutTabs()
    local view = CurrentView()
    local columns = Board.Columns(view)
    for _, tab in ipairs(self.tabs) do
        tab.active = tab.view == view
        if tab.shown then self:PaintTab(tab) end
    end

    local entries, unread = Board.Rows(view)
    local searching = self.search:GetSearch() ~= ""
    if searching then
        entries = SearchEntries(entries, columns, self.search:GetSearch())
        unread = T.SearchRows(unread, self.search:GetSearch(), function(info) return info.name end)
    end
    columns = FitColumns(SpreadColumns(ViewWidths(columns, view)), entries)
    self.columns = columns
    local sort = Board.Sort(view)

    -- Headers.
    local x = 6
    for i, label in ipairs(self.headers) do
        local column = columns[i]
        if column then
            local arrow = (sort and sort.key == column.key) and (sort.desc and SORT_DOWN or SORT_UP) or ""
            label:ClearAnchors()
            label:SetAnchor(LEFT, FurysCharacterTracker_WindowHeader, LEFT, x + 4, 0)
            label:SetDimensions(column.width - 8, 26)
            label:SetHorizontalAlignment(ALIGN[column.align] or TEXT_ALIGN_CENTER)
            label:SetText(Board.Title(column) .. arrow)
            label:SetHandler("OnMouseUp", function(_, _, upInside)
                if not upInside then return end
                Board.ClickSort(view, column)
                self:Refresh()
            end)
            SetTip(label, function() return Board.HeadTip(column) end)
            label:SetHidden(false)
            x = x + column.width + GAP
        else
            label:SetHidden(true)
        end
    end

    ZO_ScrollList_Clear(self.list)
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    for i, entry in ipairs(entries) do
        scrollData[#scrollData + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, { entry = entry, stripe = (i % 2 == 0) })
    end
    -- Characters not read yet come last, dim, whatever the sort.
    for i, info in ipairs(unread) do
        scrollData[#scrollData + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, { unread = info, stripe = ((#entries + i) % 2 == 0) })
    end
    ZO_ScrollList_Commit(self.list)
    self:SetupTotals(Board.Totals(view, columns, entries))

    self.footer.scan:SetHidden(not CT.IsHome())
    local choices, current = AccountChoices()
    T.SetDrop(self.accountButton, { prefix = GetString(SI_FURYSCHARACTERTRACKER_ACCOUNT_2), choices = choices, value = current, tip = X.ACCOUNT_TIP, min = 160,
        onPick = function(id) CT.SetView(choices[id].entry) end })
    self:LayoutFooter()

    local summary
    summary, self.summaryTip = Board.Summary(view, entries, unread)
    FurysCharacterTracker_WindowSummary:SetText(summary)

    -- Tabs with timers keep counting while the board is open.
    EVENT_MANAGER:UnregisterForUpdate(CT.name .. "Board")
    if view.live then
        EVENT_MANAGER:RegisterForUpdate(CT.name .. "Board", LIVE_MS, function() self:RefreshIfShown() end)
    end
end
