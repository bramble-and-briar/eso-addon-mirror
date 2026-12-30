-- Battle HUD: one window where every box of the HUD is set up for every role you have a toolset for. On the left the
-- boxes by what they are for, each with its role icons; in the middle a picture of your screen (BattleHudScreen.lua);
-- on the right the card of the box you clicked (BattleHudCard.lua). More in docs/CODE-NOTES.md.

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox
local B = { sel = "alerts", find = "", rules = {}, Card = {}, Screen = {}, Rules = {}, Kits = {} }
Roles.BattleHud = B

local NAME = "LibFury_BattleHud"
local WIDTH, HEIGHT = 1200, 740
local COLUMN_TOP, PAD, GAP = 100, 20, 16          -- where the three columns start, the window's edge, between columns
local SHELF_W, CARD_W = 320, 300
local ROW_H, HEAD_H, HEAD_GAP = 30, 46, 10
local CHIP, CHIP_GAP = 24, 4
local OFF_ALPHA = 0.4

local ICONS = { tank = "EsoUI/Art/LFG/LFG_icon_tank.dds", healer = "EsoUI/Art/LFG/LFG_icon_healer.dds",
    dps = "EsoUI/Art/LFG/LFG_icon_dps.dds" }

-- What a box is for: 1 tells you what to do now, 2 a timer to watch, 3 your numbers. A piece may say its own (group).
local GROUP_OF = { alerts = 1, cross = 1, warn = 1, deb = 2, grid = 2, keep = 2, list = 2, sets = 2, trk = 2,
    live = 3, meter = 3, res = 3, rhythm = 3 }
local GROUPS = { { SI_LIBFURY_BH_DO_NOW, SI_LIBFURY_BH_DO_NOW_TEXT }, { SI_LIBFURY_BH_TIMERS, SI_LIBFURY_BH_TIMERS_TEXT },
    { SI_LIBFURY_BH_NUMBERS, SI_LIBFURY_BH_NUMBERS_TEXT } }
local LAST_GROUP = #GROUPS

-- An alert reaches you three ways, each a box of its own on your screen. The shelf has one row for the three, and
-- the card lets you pick the way you look at.
local WAYS = { "alerts", "warn", "cross" }
local ROW_OF = { warn = "alerts", cross = "alerts" }
B.WAYS = WAYS

-- The shelf row a box is under.
function B.RowOf(key) return ROW_OF[key] or key end

-- The toolset of a role, when it is installed and has its settings.
local function Toolset(key)
    local def = Roles.list[key]
    local A = def and def.toolset
    return A and A.SV() and A or nil
end
B.Toolset = Toolset

function B.Title(piece) return Roles.Pieces.Text(piece.title) end

-- Role icons: a lit icon means on in that role
-- A rule says for one toolset: Has (it has the thing), Get and Set (on or off there).
function B.FieldRule(field)
    local rule = B.rules[field]
    if rule then return rule end
    rule = {
        Has = function(A) return A.defaults[field] ~= nil end,
        Get = function(A) return A.SV()[field] == true end,
        Set = function(A, on) A.SV()[field] = on end,
    }
    B.rules[field] = rule
    return rule
end

function B.LineRule(key, line)
    local field = key .. "Lines"
    local id = field .. "." .. line
    local rule = B.rules[id]
    if rule then return rule end
    rule = {
        Has = function(A) return A.SV()[field] ~= nil end,
        Get = function(A) return A.SV()[field][line] == true end,
        Set = function(A, on) A.SV()[field][line] = on end,
    }
    B.rules[id] = rule
    return rule
end

local function PaintChip(chip)
    local A, rule = Toolset(chip.furyRole), chip.furyRule
    local has = A ~= nil and rule ~= nil and rule.Has(A)
    chip:SetHidden(not has)
    if not has then return end
    chip.furyIsOn = rule.Get(A) == true
    if chip.furyIsOn then
        local r, g, b = Roles.Pieces.GlowColor(chip.furyRole)
        return chip:SetColor(r, g, b, 1)
    end
    local r, g, b = B.T.MUTED:UnpackRGB()
    chip:SetColor(r, g, b, OFF_ALPHA)
end

local function ChipUp(chip, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local A = Toolset(chip.furyRole)
    if not A then return end
    chip.furyRule.Set(A, not chip.furyIsOn)
    PlaySound(SOUNDS.DEFAULT_CLICK)
    Roles.Refresh()
    B.Redraw()
end

local function ChipEnter(chip)
    local text = GetString(chip.furyIsOn and SI_LIBFURY_BH_CHIP_ON or SI_LIBFURY_BH_CHIP_OFF)
    B.T.ShowTip(chip, string.format(text, chip.furyWhat, Roles.Name(chip.furyRole)))
end

local function ChipExit() B.T.HideTip() end

local CHIP_OWN = { OnMouseUp = ChipUp, OnMouseEnter = ChipEnter, OnMouseExit = ChipExit }

-- Three icons, one for each role, in a frame to anchor. frame.Set(rule, what) says what they turn on and off.
function B.Chips(name, parent)
    local frame = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    frame:SetDimensions(#Roles.order * (CHIP + CHIP_GAP) - CHIP_GAP, CHIP)
    local chips = {}
    for i, role in ipairs(Roles.order) do
        local chip = L.Make(name .. role, frame, "Texture", CHIP_OWN)
        chip:SetDimensions(CHIP, CHIP)
        chip:SetAnchor(LEFT, frame, LEFT, (i - 1) * (CHIP + CHIP_GAP), 0)
        chip:SetTexture(ICONS[role])
        chip:SetDrawLayer(DL_CONTROLS)      -- over the highlight of a picked row
        chip:SetMouseEnabled(true)
        chip.furyRole = role
        chips[i] = chip
    end
    function frame.Set(rule, what)
        for _, chip in ipairs(chips) do
            chip.furyRule, chip.furyWhat = rule, what
            PaintChip(chip)
        end
    end
    return frame
end

-- Find: a box fits when its name, what it is for or one of its lines has the word
local function Has(text, word)
    return text ~= nil and string.find(zo_strlower(text), word, 1, true) ~= nil
end

function B.LineFits(line)
    return B.find == "" or Has(Roles.Pieces.Text(line.name), B.find)
end

local function AnyLineFits(piece)
    for _, line in ipairs(piece.lines or {}) do
        if Has(Roles.Pieces.Text(line.name), B.find) then return true end
    end
    return false
end

function B.Fits(piece)
    if B.find == "" then return true end
    return Has(B.Title(piece), B.find) or Has(Roles.Pieces.Text(piece.tip), B.find) or AnyLineFits(piece)
end

-- The first way of a row that has the word; a row of one box is its own only way.
local function WayThatFits(key)
    local byKey = Roles.Pieces.byKey
    if key ~= WAYS[1] then return B.Fits(byKey[key]) and key or nil end
    for _, way in ipairs(WAYS) do
        if byKey[way] and B.Fits(byKey[way]) then return way end
    end
end

-- The row of the three ways is lit in a role while one of them is on there. Turning it on turns the lines on;
-- turning it off turns all three off.
local function SetWays(A, on)
    for i, way in ipairs(WAYS) do
        local rule = B.FieldRule(way .. "On")
        if rule.Has(A) and (i == 1 or not on) then rule.Set(A, on) end
    end
end

local function AnyWayOn(A)
    for _, way in ipairs(WAYS) do
        local rule = B.FieldRule(way .. "On")
        if rule.Has(A) and rule.Get(A) then return true end
    end
    return false
end

local function RowRule(key)
    if key ~= WAYS[1] then return B.FieldRule(key .. "On") end
    B.rules.ways = B.rules.ways or { Has = B.FieldRule(key .. "On").Has, Get = AnyWayOn, Set = SetWays }
    return B.rules.ways
end

-- The shelf: every box, by what it is for, A to Z
local function RowUp(row, button, upInside)
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    if B.RowOf(B.sel) ~= row.furyKey then B.Select(row.furyKey) end
end
local function RowEnter(row)
    row.furyHover = true
    row.back:SetHidden(false)
    B.T.ShowTip(row, Roles.Pieces.Text(Roles.Pieces.byKey[row.furyKey].tip))
end
local function RowExit(row)
    row.furyHover = false
    row.back:SetHidden(row.furyKey ~= B.RowOf(B.sel))
    B.T.HideTip()
end
local ROW_OWN = { OnMouseUp = RowUp, OnMouseEnter = RowEnter, OnMouseExit = RowExit }

local function NewRow(T, parent, piece)
    local name = NAME .. "Row" .. piece.key
    local row = L.Make(name, parent, "Control", ROW_OWN)
    row:SetDimensions(SHELF_W - PAD, ROW_H)
    row:SetMouseEnabled(true)
    row.furyKey, row.piece = piece.key, piece
    row.back = T.Rect(name .. "Back", row, T.SELECT, DL_BACKGROUND, 2)
    row.back:SetAnchorFill(row)
    row.chips = B.Chips(name .. "Chips", row)
    row.chips:SetAnchor(RIGHT, row, RIGHT, -4, 0)
    row.label = RoleBox.Label(T, name .. "Name", row, 18, T.TEXT)
    row.label:SetAnchor(LEFT, row, LEFT, 8, 0)
    row.label:SetAnchor(RIGHT, row.chips, LEFT, -8, 0)
    row.label:SetMaxLineCount(1)
    row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.label:SetText(B.Title(piece))
    return row
end

local function NewHead(T, parent, index, group)
    local name = NAME .. "Group" .. index
    local head = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    head:SetDimensions(SHELF_W - PAD, HEAD_H)
    local title = RoleBox.Label(T, name .. "Title", head, 20, T.BLUE)
    title:SetAnchor(TOPLEFT, head, TOPLEFT, 0, 0)
    title:SetText(GetString(group[1]))
    local text = RoleBox.Label(T, name .. "Text", head, 15, T.SUB)
    text:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, -2)
    text:SetText(GetString(group[2]))
    return head
end

local function BuildShelf(T, win)
    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Shelf", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, COLUMN_TOP)
    scroll:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -PAD)
    scroll:SetWidth(SHELF_W)
    local child = scroll:GetNamedChild("ScrollChild")
    local shelf = { groups = {} }
    for index, group in ipairs(GROUPS) do shelf.groups[index] = { head = NewHead(T, child, index, group), rows = {} } end
    for _, piece in ipairs(Roles.Pieces.pieces) do
        local rows = shelf.groups[piece.group or GROUP_OF[piece.key] or LAST_GROUP].rows
        if not ROW_OF[piece.key] then rows[#rows + 1] = NewRow(T, child, piece) end
    end
    for _, group in ipairs(shelf.groups) do
        table.sort(group.rows, function(a, b) return B.Title(a.piece) < B.Title(b.piece) end)
    end
    shelf.none = RoleBox.Label(T, NAME .. "ShelfNone", child, 16, T.MUTED)
    shelf.none:SetWidth(SHELF_W - PAD)
    shelf.none:SetText(GetString(SI_LIBFURY_BH_FOUND_NONE))
    shelf.child = child
    shelf.kits = B.Kits.Build(T, child, SHELF_W - PAD)
    return shelf
end

-- Puts a row or heading y under the top of the shelf, or hides it. Returns where the next one goes.
local function Put(shelf, control, y, shown, height)
    control:SetHidden(not shown)
    if not shown then return y end
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, shelf.child, TOPLEFT, 0, y)
    return y + height
end

local function DrawGroup(shelf, group, y)
    local fits = 0
    for _, row in ipairs(group.rows) do
        if WayThatFits(row.furyKey) then fits = fits + 1 end
    end
    y = Put(shelf, group.head, y, fits > 0, HEAD_H)
    for _, row in ipairs(group.rows) do
        local shown = WayThatFits(row.furyKey) ~= nil
        y = Put(shelf, row, y, shown, ROW_H)
        if shown then
            row.chips.Set(RowRule(row.furyKey), B.Title(row.piece))
            row.back:SetHidden(row.furyKey ~= B.RowOf(B.sel) and not row.furyHover)
        end
    end
    return fits > 0 and y + HEAD_GAP or y
end

-- The starter kit and the rules stand on top, out of the way while you look for a word.
local function DrawShelf(shelf)
    local top = Put(shelf, shelf.kits, 0, B.find == "", B.Kits.HEIGHT + HEAD_GAP)
    local y = top
    if top > 0 then B.Kits.Draw() end
    for _, group in ipairs(shelf.groups) do y = DrawGroup(shelf, group, y) end
    Put(shelf, shelf.none, y, y == top, 0)
end

-- The top bar: the role you are looking at, and Find
local function BuildTop(T, win)
    local top = { tabs = {} }
    local looking = RoleBox.Label(T, NAME .. "Looking", win, 18, T.SUB)
    looking:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 62)
    looking:SetText(GetString(SI_LIBFURY_BH_LOOKING))
    local previous = looking
    for _, role in ipairs(Roles.order) do
        if Toolset(role) then
            local tab = T.Tab(NAME .. "View" .. role, win, { OnClicked = function() B.View(role) end })
            tab:SetText(Roles.Name(role))
            tab:SetDimensions(tab:GetLabelControl():GetTextWidth() + 24, 30)
            tab:SetAnchor(LEFT, previous, RIGHT, 10, 0)
            top.tabs[role] = tab
            previous = tab
        end
    end
    local note = RoleBox.Label(T, NAME .. "LookingNote", win, 15, T.MUTED)
    note:SetAnchor(LEFT, previous, RIGHT, 16, 0)
    note:SetText(GetString(SI_LIBFURY_BH_LOOKING_NOTE))
    top.find = T.SearchBox(NAME .. "Find", win, 260, GetString(SI_LIBFURY_BH_FIND), function(text)
        B.find = zo_strlower(zo_strtrim(text))
        B.FindFirst()
        B.Redraw()
    end, GetString(SI_LIBFURY_BH_FIND_TIP))
    top.find:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, 58)
    return top
end

-- With a word in Find, the card goes to the first box that fits when the one you had does not.
function B.FindFirst()
    local pieces = Roles.Pieces
    if B.find == "" or (pieces.byKey[B.sel] and B.Fits(pieces.byKey[B.sel])) then return end
    for _, group in ipairs(B.shelf.groups) do
        for _, row in ipairs(group.rows) do
            local way = WayThatFits(row.furyKey)
            if way then
                B.sel = way
                return
            end
        end
    end
end

-- The window
local win

local function Build(A)
    local T = A.Theme
    B.T = T
    win = RoleBox.Window(T, NAME, WIDTH, HEIGHT, GetString(SI_LIBFURY_BH_TITLE))
    B.top = BuildTop(T, win)
    B.shelf = BuildShelf(T, win)
    local left = PAD + SHELF_W + GAP
    local right = PAD + CARD_W + GAP
    B.Screen.Build(T, win, left, COLUMN_TOP, right)
    B.Card.Build(T, win, CARD_W, COLUMN_TOP, PAD)
    B.Rules.Build(T, win, CARD_W, COLUMN_TOP, PAD)
    T.KeepSize(win, { onSize = function()
        B.Screen.Layout()
        B.Redraw()
    end })
end

function B.Redraw()
    if not win or win:IsHidden() then return end
    for role, tab in pairs(B.top.tabs) do B.T.TabActive(tab, role == B.view) end
    DrawShelf(B.shelf)
    B.Screen.Draw()
    B.Card.Draw()
    B.Rules.Draw()
end

function B.Select(key)
    B.sel = key
    B.Redraw()
end

function B.View(role)
    if not Toolset(role) then return end
    B.view = role
    B.Redraw()
end

-- The window, once it was opened.
function B.Window() return win end

-- The toolset whose role you are looking at.
function B.Viewed() return Toolset(B.view) end

function B.Hide()
    if win and not win:IsHidden() then SCENE_MANAGER:HideTopLevel(win) end
end

-- Opens it on the role of toolset A. Its own window and guide close first: every Fury window is see-through.
function B.Show(A)
    A.HideGuide()
    A.HidePage()
    B.view = A.about.key
    if not win then Build(A) end
    RoleBox.Show(B.T, win)
    B.Redraw()
end
