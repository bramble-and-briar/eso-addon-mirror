-- The card of Battle HUD: the box you clicked. Which roles it shows in, when, how big, and its lines, each with the
-- roles it is ticked in. Everything else a box can do stays on the settings page, one click away.

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox
local B = Roles.BattleHud
local Card = B.Card

local NAME = "LibFury_BattleHudCard"
local ROW_H, GAP = 28, 6
local SLIDER_STEP = 5

local T, scroll, child, width
local title, tip, showIn, combat, size, head, note, more, own, waysHead, choice
local rows, ways = {}, {}
local WAY_NAMES = { alerts = SI_LIBFURY_BH_WAY_LINES, warn = SI_LIBFURY_BH_WAY_WORD, cross = SI_LIBFURY_BH_WAY_ICON }

-- A name that says more under the mouse (label.furyTip).
local function LineEnter(label)
    if label.furyTip then T.ShowTip(label, Roles.Pieces.Text(label.furyTip)) end
end
local function LineExit() T.HideTip() end
local LINE_OWN = { OnMouseEnter = LineEnter, OnMouseExit = LineExit }
local function TipLabel(name, parent, font, lineTip)
    local label = L.Make(name, parent, "Label", LINE_OWN)
    label:SetFont(T.Font(font))
    T.Paint(label, T.TEXT)
    label:SetMouseEnabled(true)
    label.furyTip = lineTip
    return label
end

-- A name on the left and the three role icons on the right.
local function ChipRow(name, text, rowTip)
    local row = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    row:SetDimensions(width, ROW_H)
    row.chips = B.Chips(name .. "Chips", row)
    row.chips:SetAnchor(RIGHT, row, RIGHT, 0, 0)
    row.label = TipLabel(name .. "Name", row, L.FONT_17, rowTip)
    row.label:SetAnchor(LEFT, row, LEFT, 0, 0)
    row.label:SetAnchor(RIGHT, row.chips, LEFT, -8, 0)
    row.label:SetMaxLineCount(1)
    row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    if text then row.label:SetText(GetString(text)) end
    return row
end

local function Under(control, above, gap)
    control:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, gap or GAP)
    return control
end

-- The three ways of an alert stand in the place of "Show it in": each with the roles it is on in. A click on a
-- name shows that way's box in the rest of the card.
local function WayUp(row, button, upInside)
    if upInside and button == MOUSE_BUTTON_INDEX_LEFT then B.Select(row.furyKey) end
end
local function WayEnter(row) T.ShowTip(row, Roles.Pieces.Text(Roles.Pieces.byKey[row.furyKey].tip)) end
local function WayExit() T.HideTip() end
local WAY_OWN = { OnMouseUp = WayUp, OnMouseEnter = WayEnter, OnMouseExit = WayExit }

local function BuildWays(above)
    waysHead = Under(RoleBox.Label(T, NAME .. "Ways", child, 17, T.SUB), above, 12)
    waysHead:SetWidth(width)
    waysHead:SetText(GetString(SI_LIBFURY_BH_WAYS))
    local previous = waysHead
    for i, key in ipairs(B.WAYS) do
        local name = NAME .. "Way" .. key
        local row = L.Make(name, child, "Control", WAY_OWN)
        row:SetDimensions(width, ROW_H)
        row:SetMouseEnabled(true)
        row.furyKey = key
        row.back = T.Rect(name .. "Back", row, T.SELECT, DL_BACKGROUND, 2)
        row.back:SetAnchorFill(row)
        row.chips = B.Chips(name .. "Chips", row)
        row.chips:SetAnchor(RIGHT, row, RIGHT, -2, 0)
        row.label = RoleBox.Label(T, name .. "Name", row, 17, T.TEXT)
        row.label:SetAnchor(LEFT, row, LEFT, 6, 0)
        row.label:SetAnchor(RIGHT, row.chips, LEFT, -8, 0)
        row.label:SetMaxLineCount(1)
        row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        row.label:SetText(GetString(WAY_NAMES[key]))
        ways[i] = Under(row, previous, i == 1 and GAP or 0)
        previous = row
    end
end

-- Shows the ways for a box that is one of them, and puts "Only in combat" under what stands there.
local function DrawWays(piece)
    local shown = B.RowOf(piece.key) ~= piece.key or piece.key == B.WAYS[1]
    waysHead:SetHidden(not shown)
    showIn:SetHidden(shown)
    for _, row in ipairs(ways) do
        local has = shown and Roles.Pieces.byKey[row.furyKey] ~= nil
        row:SetHidden(not has)
        if has then
            row.back:SetHidden(row.furyKey ~= piece.key)
            row.chips.Set(B.FieldRule(row.furyKey .. "On"), GetString(WAY_NAMES[row.furyKey]))
        end
    end
    combat:ClearAnchors()
    Under(combat, shown and ways[#ways] or showIn, shown and 10 or GAP)
end

-- A box can have one choice of its own on the card (piece.choice = { field, name, tip }), with the role icons.
local function ChoiceEnter(label)
    local piece = Roles.Pieces.byKey[B.sel]
    if piece and piece.choice then T.ShowTip(label, GetString(piece.choice.tip)) end
end
local function ChoiceExit() T.HideTip() end
local CHOICE_OWN = { OnMouseEnter = ChoiceEnter, OnMouseExit = ChoiceExit }

local function BuildChoice()
    local name = NAME .. "Choice"
    choice = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    choice:SetDimensions(width, ROW_H)
    choice.chips = B.Chips(name .. "Chips", choice)
    choice.chips:SetAnchor(RIGHT, choice, RIGHT, 0, 0)
    choice.label = L.Make(name .. "Name", choice, "Label", CHOICE_OWN)
    choice.label:SetFont(T.Font(L.FONT_17))
    choice.label:SetAnchor(LEFT, choice, LEFT, 0, 0)
    choice.label:SetAnchor(RIGHT, choice.chips, LEFT, -8, 0)
    choice.label:SetMaxLineCount(1)
    choice.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    choice.label:SetMouseEnabled(true)
    T.Paint(choice.label, T.TEXT)
    Under(choice, combat)
end

local function DrawChoice(piece)
    local extra = piece.choice
    choice:SetHidden(extra == nil)
    if extra then
        choice.label:SetText(GetString(extra.name))
        choice.chips.Set(B.FieldRule(extra.field), GetString(extra.name))
    end
    size:ClearAnchors()
    Under(size, extra and choice or combat)
end

-- The size of the box in the role you look at, the same number its settings page has.
local function SetSize(_, value, reason)
    if reason == EVENT_REASON_SOFTWARE then return end
    local A = B.Viewed()
    if not A then return end
    value = zo_round(value / SLIDER_STEP) * SLIDER_STEP
    size.value:SetText(tostring(value))
    A.PlaceOf(B.sel).SetSize(value)
    A.RefreshAll()
    B.Screen.Draw()
end

local function BuildSize()
    local name = NAME .. "Size"
    size = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    size:SetDimensions(width, ROW_H)
    size.label = TipLabel(name .. "Name", size, L.FONT_17, SI_LIBFURY_BH_SIZE_TIP)
    size.label:SetAnchor(LEFT, size, LEFT, 0, 0)
    size.label:SetText(GetString(SI_LIBFURY_W_SIZE))
    size.value = RoleBox.Label(T, name .. "Value", size, 17, T.TEXT, TEXT_ALIGN_RIGHT)
    size.value:SetDimensions(40, ROW_H - 6)
    size.value:SetAnchor(RIGHT, size, RIGHT, 0, 0)
    size.slider = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Slider", size, "ZO_Slider")
    size.slider:SetDimensions(150, 16)
    size.slider:SetAnchor(RIGHT, size.value, LEFT, -10, 0)
    size.slider:SetValueStep(SLIDER_STEP)
    size.slider:SetHandler("OnValueChanged", SetSize)
    if T.ESO then return end
    local track = size.slider:GetNamedChild("Backdrop")
    track:SetCenterColor(T.VOID:UnpackRGBA())
    track:SetEdgeColor(T.VIOLET:UnpackRGBA())
end

-- "More options": the box's whole settings section, as a window of its own. Closing it brings Battle HUD back.
local windows = {}

local function BoxOptions(A, key)
    for i, piece in ipairs(Roles.Pieces.pieces) do
        if piece.key == key then return A.hudBoxes and A.hudBoxes[i] end
    end
end

local function OpenSettings()
    local A = B.Viewed()
    local box = A and BoxOptions(A, B.sel)
    if not box then return end
    local id = A.about.key .. B.sel
    if not windows[id] then
        local name = B.Title(Roles.Pieces.byKey[B.sel])
        windows[id] = A.Theme.SettingsWindow(nil, { title = name, version = A.title, name = "FuryBox" .. B.sel, plain = true,
            steps = { { title = name, controls = box.controls } }, onDone = function() B.Show(A) end })
    end
    B.Hide()
    windows[id]:Show(1)
end

-- A box can have a window of its own (piece.Open, openName, openTip): a button for it stands under "More options".
local function OpenOwn()
    local A = B.Viewed()
    if not A then return end
    B.Hide()
    Roles.Pieces.byKey[B.sel].Open(A)
end

local function DrawOwn(piece)
    own:SetHidden(piece.Open == nil)
    if piece.Open then own:SetText(GetString(piece.openName)) end
    head:ClearAnchors()
    Under(head, piece.Open and own or more, 16)
end

function Card.Build(theme, win, cardWidth, top, pad)
    T, width = theme, cardWidth - pad
    scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME, win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPRIGHT, win, TOPRIGHT, -pad, top)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -pad, -pad)
    scroll:SetWidth(cardWidth)
    child = scroll:GetNamedChild("ScrollChild")
    title = RoleBox.Label(T, NAME .. "Title", child, 22, T.BLUE)
    title:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    title:SetWidth(width)
    tip = Under(RoleBox.Label(T, NAME .. "Tip", child, 16, T.SUB), title)
    tip:SetWidth(width)
    showIn = Under(ChipRow(NAME .. "ShowIn", SI_LIBFURY_SHOW_IN, SI_LIBFURY_SHOW_IN_TIP), tip, 12)
    BuildWays(tip)
    combat = Under(ChipRow(NAME .. "Combat", SI_LIBFURY_W_ONLY_IN_COMBAT, SI_LIBFURY_TOOL_COMBAT_ONLY_TIP), showIn)
    BuildSize()
    BuildChoice()
    more = T.Button(NAME .. "More", child, GetString(SI_LIBFURY_BH_MORE), OpenSettings, function()
        local A = B.Viewed()
        return A and string.format(GetString(SI_LIBFURY_BH_MORE_BOX_TIP), Roles.Name(B.view)) or nil
    end)
    more:SetDimensions(width, 28)
    Under(more, size, 10)
    own = T.Button(NAME .. "Own", child, "", OpenOwn, function() return GetString(Roles.Pieces.byKey[B.sel].openTip) end, "main")
    own:SetDimensions(width, 28)
    Under(own, more)
    head = RoleBox.Label(T, NAME .. "Head", child, 20, T.BLUE)
    head:SetText(GetString(SI_LIBFURY_WHAT_IT_SHOWS))
    note = Under(RoleBox.Label(T, NAME .. "Note", child, 16, T.MUTED), head)
    note:SetWidth(width)
end

-- The line rows: made as a box needs them, one under the other, and kept.
local function Row(i)
    local row = rows[i]
    if row then return row end
    local name = NAME .. "Line" .. i
    row = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    row:SetDimensions(width, ROW_H)
    Under(row, rows[i - 1] or head, i == 1 and GAP or 0)
    row.chips = B.Chips(name .. "Chips", row)
    row.chips:SetAnchor(RIGHT, row, RIGHT, 0, 0)
    row.label = TipLabel(name .. "Name", row, L.FONT_16)
    row.label:SetAnchor(LEFT, row, LEFT, 0, 0)
    row.label:SetAnchor(RIGHT, row.chips, LEFT, -8, 0)
    row.label:SetMaxLineCount(1)
    row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    rows[i] = row
    return row
end

-- The lines of the box in the order of the role you look at; with a word in Find, the ones that have it.
local function Lines(A, piece)
    local list = {}
    for _, line in ipairs(piece.lines and A.HudLines(piece.key) or {}) do
        if B.LineFits(line) then list[#list + 1] = line end
    end
    if #list == 0 and piece.lines then return A.HudLines(piece.key) end
    return list
end

-- The trackers box has no lines to tick: the card names the effects you picked.
local function Tracked(A)
    local names = {}
    for _, tracker in ipairs(A.SV().trackers or {}) do names[#names + 1] = tracker.name end
    if #names == 0 then return GetString(SI_LIBFURY_SH_BOX_TRK) end
    return table.concat(names, ", ")
end

local function DrawLines(A, piece)
    local lines = Lines(A, piece)
    for i, line in ipairs(lines) do
        local row = Row(i)
        local name = Roles.Pieces.Text(line.name)
        row:SetHidden(false)
        row.label:SetText(name)
        row.label.furyTip = line.tip
        T.Paint(row.label, (line.role == nil or line.role == B.view or line.also == B.view) and T.TEXT or T.SUB)
        row.chips.Set(B.LineRule(piece.key, line.key), name)
    end
    for i = #lines + 1, #rows do rows[i]:SetHidden(true) end
    note:SetHidden(#lines > 0)
    note:SetText(piece.key == "trk" and Tracked(A) or GetString(SI_LIBFURY_BH_NO_LINES))
end

function Card.Draw()
    local A, piece = B.Viewed(), Roles.Pieces.byKey[B.sel]
    scroll:SetHidden(piece == nil)
    if not A or not piece then return end
    local name = B.Title(piece)
    title:SetText(B.Title(Roles.Pieces.byKey[B.RowOf(piece.key)] or piece))
    tip:SetText(Roles.Pieces.Text(piece.tip))
    DrawWays(piece)
    showIn.chips.Set(B.FieldRule(piece.key .. "On"), name)
    combat.chips.Set(B.FieldRule(piece.key .. "CombatOnly"), GetString(SI_LIBFURY_W_ONLY_IN_COMBAT))
    local place = A.PlaceOf(piece.key)
    size.slider:SetMinMax(place.low, place.high)
    size.slider:SetValue(place.Size())
    size.value:SetText(tostring(place.Size()))
    DrawChoice(piece)
    DrawOwn(piece)
    DrawLines(A, piece)
end
