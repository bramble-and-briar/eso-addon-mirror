-- The picture in Battle HUD: a small copy of your screen with every box that is on in the role you look at, each in
-- its place and at its size. Click a box for its card, drag it to move it on the real screen too.

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox
local B = Roles.BattleHud
local Screen = B.Screen

local NAME = "LibFury_BattleHudScreen"
local EDGE = 2                     -- the outline of the picture, in the color of the role
local MIN_W, MIN_H = 26, 10        -- a box in the picture is never smaller than this
local DRAG_FROM = 4                -- a press that moves less than this is a click
local GUESS_W, GUESS_TOP, GUESS_ROW, GUESS_ROWS = 260, 32, 20, 10
local GUESS_MIDDLE = { 120, 60 }   -- a box that grows from its middle and was not made yet
local BUTTON_W, BUTTON_H = 170, 30

local BELOW = 150                  -- room under the picture for its caption, buttons and help

local T, picture, edge, caption, none, help, window, leftOf, topOf, rightOf
local width, height, scale = 0, 0, 1
local marks, drag = {}, nil

-- How big the box is on the real screen: the box itself when it was made, else a guess from its ticked lines.
local function RealSize(A, piece, place)
    if place.win then
        local w, h = place.win:GetDimensions()
        if w > 0 and h > 0 then return w, h end
    end
    local size = place.Size() / 100
    if piece.middle then return GUESS_MIDDLE[1] * size, GUESS_MIDDLE[2] * size end
    local ticked = 0
    for _, line in ipairs(piece.lines or {}) do
        if A.LineOn(piece.key, line.key) then ticked = ticked + 1 end
    end
    return (piece.width or GUESS_W) * size, (GUESS_TOP + GUESS_ROW * zo_clamp(ticked, 1, GUESS_ROWS)) * size
end

local function PlaceMark(mark, x, y)
    mark.x, mark.y = zo_clamp(x, 0, width - mark.w), zo_clamp(y, 0, height - mark.h)
    mark:ClearAnchors()
    mark:SetAnchor(TOPLEFT, picture, TOPLEFT, mark.x, mark.y)
end

-- Dragging: the mark follows the mouse; on release the real box gets the place the mark has
local function Follow()
    local x, y = GetUIMousePosition()
    local dx, dy = x - drag.mx, y - drag.my
    if not drag.moved and math.abs(dx) + math.abs(dy) < DRAG_FROM then return end
    drag.moved = true
    PlaceMark(drag.mark, drag.x + dx, drag.y + dy)
end

local function Drop()
    if not drag then return end
    local mark, moved = drag.mark, drag.moved
    drag = nil
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    local A = B.Viewed()
    if moved and A then
        local rootW, rootH = GuiRoot:GetDimensions()
        A.PlaceOf(mark.furyKey).MoveTo(mark.x / scale - rootW / 2, mark.y / scale - rootH / 2, mark.realW, mark.realH)
        A.RefreshAll()
    end
    B.Select(mark.furyKey)
end

local function MarkDown(mark, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local x, y = GetUIMousePosition()
    drag = { mark = mark, mx = x, my = y, x = mark.x, y = mark.y, moved = false }
    T.HideTip()
    -- check-ok timer-every-frame: follows the mouse only while a box in the picture is held down
    EVENT_MANAGER:RegisterForUpdate(NAME, 0, Follow)
end
local function MarkEnter(mark)
    if drag then return end
    T.ShowTip(mark, string.format(GetString(SI_LIBFURY_BH_MARK_TIP), mark.furyTitle))
end
local function MarkExit() T.HideTip() end
local MARK_OWN = { OnMouseDown = MarkDown, OnMouseUp = Drop, OnMouseEnter = MarkEnter, OnMouseExit = MarkExit,
    OnEffectivelyHidden = Drop }

local function Mark(key)
    local mark = marks[key]
    if mark then return mark end
    local name = NAME .. "Mark" .. key
    mark = L.Make(name, picture, "DragControl", MARK_OWN)
    mark:SetMouseEnabled(true)
    mark.furyKey = key
    mark.rim = T.Rect(name .. "Rim", mark, T.EDGE, DL_CONTROLS, 1)
    mark.rim:SetAnchorFill(mark)
    mark.fill = T.Rect(name .. "Fill", mark, T.PANEL, DL_CONTROLS, 2)
    mark.fill:SetAnchor(TOPLEFT, mark, TOPLEFT, 1, 1)
    mark.fill:SetAnchor(BOTTOMRIGHT, mark, BOTTOMRIGHT, -1, -1)
    mark.label = RoleBox.Label(T, name .. "Name", mark, 13, T.BLUE)
    mark.label:SetAnchor(TOPLEFT, mark, TOPLEFT, 3, 0)
    mark.label:SetAnchor(BOTTOMRIGHT, mark, BOTTOMRIGHT, -2, 0)
    mark.label:SetMaxLineCount(1)
    mark.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    mark.label:SetDrawLayer(DL_TEXT)
    marks[key] = mark
    return mark
end

local function DrawMark(A, piece)
    local key = piece.key
    local mark = Mark(key)
    local place = A.PlaceOf(key)
    local w, h = RealSize(A, piece, place)
    local x, y = place.TopLeft(w, h)
    local rootW, rootH = GuiRoot:GetDimensions()
    mark.realW, mark.realH, mark.furyTitle = w, h, B.Title(piece)
    mark.w, mark.h = math.max(w * scale, MIN_W), math.max(h * scale, MIN_H)
    mark:SetDimensions(mark.w, mark.h)
    PlaceMark(mark, (x + rootW / 2) * scale, (y + rootH / 2) * scale)
    mark.label:SetText(mark.furyTitle)
    T.Paint(mark.rim, key == B.sel and T.TEXT or T.EDGE)
    T.Paint(mark.fill, key == B.sel and T.SELECT or T.PANEL)
    mark:SetDrawLevel(key == B.sel and 2 or 1)
    mark:SetHidden(false)
end

local function Move()
    local A = B.Viewed()
    if not A then return end
    B.Hide()
    T.StartMoving(function() B.Show(A) end)
end

local function Reset()
    local A = B.Viewed()
    if not A then return end
    local yes = GetString(SI_LIBFURY_TOOL_RESET_PLACES)
    T.Confirm(yes, A.resetTip, yes, function()
        A.FirstPlaces()
        Roles.Refresh()
        B.Redraw()
    end)
end

local function BuildButtons(parent)
    local move = T.Button(NAME .. "Move", parent, GetString(SI_LIBFURY_TOOL_MOVE), Move, GetString(SI_LIBFURY_TOOL_MOVE_TIP))
    move:SetDimensions(BUTTON_W, BUTTON_H)
    move:SetAnchor(TOPLEFT, caption, BOTTOMLEFT, 0, 12)
    local reset = T.Button(NAME .. "Reset", parent, GetString(SI_LIBFURY_TOOL_RESET_PLACES), Reset, function()
        local A = B.Viewed()
        return A and A.resetTip or nil
    end)
    reset:SetDimensions(BUTTON_W, BUTTON_H)
    reset:SetAnchor(LEFT, move, RIGHT, 10, 0)
    help = RoleBox.Label(T, NAME .. "Help", parent, 16, T.SUB)
    help:SetAnchor(TOPLEFT, move, BOTTOMLEFT, 0, 16)
    help:SetText(GetString(SI_LIBFURY_BH_HELP))
end

-- The picture is as big as the window lets it be: as wide as the room between the shelf and the card, and no
-- taller than what is left above its caption and buttons. Called again when the window is resized.
function Screen.Layout()
    local rootW, rootH = GuiRoot:GetDimensions()
    local room = window:GetWidth() - leftOf - rightOf - 2 * EDGE
    local roomH = window:GetHeight() - topOf - BELOW - 2 * EDGE
    scale = math.min(room / rootW, roomH / rootH)
    width, height = rootW * scale, rootH * scale
    edge:SetDimensions(width + 2 * EDGE, height + 2 * EDGE)
    picture:SetDimensions(width, height)
    none:SetWidth(width - 60)
    caption:SetWidth(room)
    help:SetWidth(room)
end

-- left, top: where the picture starts in the window; right: what the card takes on the other side.
function Screen.Build(theme, win, left, top, right)
    T, window, leftOf, topOf, rightOf = theme, win, left, top, right
    edge = T.Rect(NAME .. "Edge", win, T.EDGE, DL_BACKGROUND, 2)
    edge:SetAnchor(TOPLEFT, win, TOPLEFT, left, top)
    picture = WINDOW_MANAGER:CreateControl(NAME, win, CT_CONTROL)
    picture:SetAnchor(TOPLEFT, edge, TOPLEFT, EDGE, EDGE)
    local back = T.Rect(NAME .. "Back", picture, T.VOID, DL_BACKGROUND, 3)
    back:SetAnchorFill(picture)
    none = RoleBox.Label(T, NAME .. "None", picture, 17, T.MUTED, TEXT_ALIGN_CENTER)
    none:SetAnchor(CENTER, picture, CENTER, 0, 0)
    none:SetText(GetString(SI_LIBFURY_BH_NONE_ON))
    caption = RoleBox.Label(T, NAME .. "Caption", win, 16, T.SUB)
    caption:SetAnchor(TOPLEFT, edge, BOTTOMLEFT, 0, 8)
    BuildButtons(win)
    Screen.Layout()
end

function Screen.Draw()
    local A = B.Viewed()
    if not A or drag then return end
    local sv, on, all = A.SV(), 0, 0
    for _, piece in ipairs(Roles.Pieces.pieces) do
        all = all + 1
        local isOn = sv[piece.key .. "On"] == true
        if isOn then on = on + 1 end
        if isOn and not (piece.Inside and piece.Inside(A)) then
            DrawMark(A, piece)
        elseif marks[piece.key] then
            marks[piece.key]:SetHidden(true)
        end
    end
    none:SetHidden(on > 0)
    local r, g, b = Roles.Pieces.GlowColor(B.view)
    edge:SetColor(r, g, b, 1)
    caption:SetText(string.format(GetString(SI_LIBFURY_BH_CAPTION), Roles.Name(B.view), on, all))
end
