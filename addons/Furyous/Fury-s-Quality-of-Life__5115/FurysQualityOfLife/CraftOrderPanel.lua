-- Crafting order: the small panel that leads through an order. It stays up while you walk and at the
-- stations; the × hides it until an order is added or "Show next stop" is pressed.

local QOL = FurysQualityOfLife
local I = QOL.orderInner

local NAME = QOL.name .. "CraftPanel"
local W, PAD = 360, 14
local INNER = W - 2 * PAD
local STATE_W = 110
local ROW_H, BAR_H, TITLE_H = 24, 6, 44
local MAX_ROWS = 9
-- Where it shows: the game screen and the crafting stations, mouse or gamepad
local SCENES = { "hud", "hudui", "smithing", "enchanting", "gamepad_smithing_root", "gamepad_smithing_creation",
    "gamepad_enchanting_mode", "gamepad_enchanting_creation" }

local panel      -- its parts, made when an order is first in work
local shown = false

local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(NAME .. name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    QOL.Theme.Paint(label, color)
    return label
end

local function MakeRow(index)
    local T = QOL.Theme
    local row = { name = Label("Row" .. index, panel.top, T.FONT_BODY, T.TEXT),
        state = Label("State" .. index, panel.top, T.FONT_BODY, T.SUB) }
    row.name:SetDimensions(INNER - STATE_W, ROW_H)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.name:SetMaxLineCount(1)
    row.name:SetAnchor(TOPLEFT, panel.track, BOTTOMLEFT, 0, 8 + (index - 1) * ROW_H)
    row.state:SetDimensions(STATE_W, ROW_H)
    row.state:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.state:SetMaxLineCount(1)
    row.state:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    row.state:SetAnchor(TOPLEFT, row.name, TOPRIGHT, 0, 0)
    panel.rows[index] = row
    return row
end

local function Place()
    local spot = QOL.SV().craftPanelSpot
    panel.top:ClearAnchors()
    panel.top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot and spot.x or 40, spot and spot.y or 140)
end

local function MakeWindow()
    local T = QOL.Theme
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    top:SetDimensions(W, 200)
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetHidden(true)
    top:SetHandler("OnMoveStop", function()
        QOL.SV().craftPanelSpot = { x = zo_round(top:GetLeft()), y = zo_round(top:GetTop()) }
    end)
    WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label("Title", top, T.FONT_SECTION, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, PAD, 8)
    title:SetText(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_PANEL))
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -8, 8)
    close:SetHandler("OnClicked", function()
        T.HideTip()
        QOL.SV().craftPanelOff = true
        I.ShowPanel()
    end)
    T.CloseTip(close, GetString(SI_FURYSQUALITYOFLIFE_CRAFT_PANEL_CLOSE))
    T.Window(top, { small = true, still = true })
    T.NotMain(top)
    return top
end

local function Make()
    local T = QOL.Theme
    local top = MakeWindow()
    panel = { top = top, rows = {} }
    panel.box = T.Rect(NAME .. "Box", top, T.SELECT, DL_BACKGROUND, 3)
    panel.box:SetAnchor(TOPLEFT, top, TOPLEFT, PAD, TITLE_H)
    panel.box:SetWidth(INNER)
    panel.now = Label("Now", top, T.FONT_BOLD, T.TEXT)
    panel.now:SetWidth(INNER - 16)
    panel.now:SetAnchor(TOPLEFT, panel.box, TOPLEFT, 8, 6)
    panel.text = Label("Text", top, T.FONT_BODY, T.TEXT)
    panel.text:SetWidth(INNER - 16)
    panel.text:SetAnchor(TOPLEFT, panel.now, BOTTOMLEFT, 0, 2)
    panel.picks = WINDOW_MANAGER:CreateControl(NAME .. "Picks", top, CT_CONTROL)
    panel.picks:SetWidth(INNER)
    panel.picks:SetAnchor(TOPLEFT, panel.box, BOTTOMLEFT, 0, 8)
    panel.who = Label("Who", top, T.FONT_BOLD, T.TEXT)
    panel.who:SetDimensions(INNER - STATE_W - 40, ROW_H)
    panel.who:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    panel.who:SetMaxLineCount(1)
    panel.count = Label("Count", top, T.FONT_BODY, T.SUB)
    panel.count:SetDimensions(STATE_W + 40, ROW_H)
    panel.count:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    panel.count:SetAnchor(TOPLEFT, panel.who, TOPRIGHT, 0, 0)
    panel.track = T.Rect(NAME .. "Track", top, T.VOID, DL_BACKGROUND, 3)
    panel.track:SetDimensions(INNER, BAR_H)
    panel.track:SetAnchor(TOPLEFT, panel.who, BOTTOMLEFT, 0, 4)
    panel.bar = T.Rect(NAME .. "Bar", top, T.VIOLET, DL_BACKGROUND, 4)
    panel.bar:SetHeight(BAR_H)
    panel.bar:SetAnchor(TOPLEFT, panel.track, TOPLEFT, 0, 0)
    panel.fragment = ZO_SimpleSceneFragment:New(top)
    Place()
end

local function ShowInScenes(on)
    if on == shown then return end
    shown = on
    for _, name in ipairs(SCENES) do
        local scene = SCENE_MANAGER:GetScene(name)
        if scene and on then scene:AddFragment(panel.fragment) end
        if scene and not on then scene:RemoveFragment(panel.fragment) end
    end
end

function I.PanelIsUp() return shown end

-- Filling it

local BOX_COLOR = { good = "GOOD", bad = "BAD" }

local function FillTop(left, stop, mine)
    local T = QOL.Theme
    local title, text, mood = I.WhatNow(left, stop, mine)
    panel.now:SetText(title)
    T.Paint(panel.now, T[BOX_COLOR[mood] or "WARN"])
    panel.text:SetText(text)
    panel.box:SetHeight(6 + panel.now:GetTextHeight() + 2 + panel.text:GetTextHeight() + 8)
    local picks, visit = {}, I.Visit()
    if not stop and I.IsReady(left.order, mine) then
        picks = I.MailPicks(left.order)
    elseif visit and (visit.state == "declined" or visit.state == "stuck") then
        picks[1] = { text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_START), tip = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_START_HERE_TIP),
            run = I.StartHere }
    end
    if picks[1] then picks[1].kind = "main" end
    return I.FillButtons(panel.picks, picks, INNER)
end

local function FillRow(index, name, state, color)
    local row = panel.rows[index] or MakeRow(index)
    row.name:SetText(name)
    row.state:SetText(state)
    QOL.Theme.Paint(row.state, color)
    row.name:SetHidden(false)
    row.state:SetHidden(false)
end

-- One line per stop and the mail at the end. Long orders show the stops from the last finished one on.
local function FillRows(stops, nextStop)
    local T = QOL.Theme
    local first = 1
    while #stops - first + 2 > MAX_ROWS and stops[first].left == 0 do first = first + 1 end
    local count = 0
    for at = first, zo_min(#stops, first + MAX_ROWS - 2) do
        count = count + 1
        local stop = stops[at]
        local state, color = I.StopState(stop, nextStop)
        FillRow(count, at .. ". " .. I.StopName(stop) .. ": " .. stop.total, state, color)
    end
    count = count + 1
    FillRow(count, #stops + 1 .. ". " .. GetString(SI_FURYSQUALITYOFLIFE_CRAFT_STOP_MAIL),
        GetString(nextStop and SI_FURYSQUALITYOFLIFE_CRAFT_LAST or SI_FURYSQUALITYOFLIFE_CRAFT_NOW), nextStop and T.SUB or T.WARN)
    for index = count + 1, #panel.rows do
        panel.rows[index].name:SetHidden(true)
        panel.rows[index].state:SetHidden(true)
    end
    return count
end

-- Draws the panel anew, or hides it when no order is in work.
function I.ShowPanel()
    local list, shares
    if I.Ready() and not QOL.SV().craftPanelOff then list, shares = I.Left() end
    local left = list and I.FrontOrder(list)
    if not left then
        if panel then ShowInScenes(false) end
        return
    end
    if not panel then Make() end
    local order = left.order
    local stops = I.Stops(order, left.rows)
    local nextStop = I.NextStop(stops)
    local picksHeight = FillTop(left, nextStop, shares[order])
    local made, total = #order.links - #left.rows, #order.links
    panel.who:SetText(order.name)
    panel.who:ClearAnchors()
    panel.who:SetAnchor(TOPLEFT, panel.picks, picksHeight > 0 and BOTTOMLEFT or TOPLEFT, 0, picksHeight > 0 and 8 or 0)
    panel.count:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_N_CRAFTED), made, total))
    panel.bar:SetWidth(zo_max(1, INNER * made / total))
    local rows = FillRows(stops, nextStop)
    panel.top:SetHeight(TITLE_H + panel.box:GetHeight() + 8 + picksHeight + 8 + ROW_H + 4 + BAR_H + 8 + rows * ROW_H + PAD)
    ShowInScenes(true)
end

function I.PanelOn()
    QOL.SV().craftPanelOff = nil
    I.ShowPanel()
end
