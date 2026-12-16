--[[
  Tamriel Splits — window
  Built entirely in Lua. Layout, top to bottom:
    header (zone, difficulty, boss progress) + thin progress bar
    split rows (status stripe | boss | +/- vs PB | split time)
    big timer with current segment time
    2x2 stats grid
]]

local TS = TamrielSplits
local WM = WINDOW_MANAGER

local WIDTH    = 320
local PAD      = 10
local HEADER_H = 50
local ROW_H    = 24
local TIMER_H  = 52
local STAT_H   = 34
local MAX_ROWS = 20

local FONT_TITLE = "$(BOLD_FONT)|18|soft-shadow-thin"
local FONT_SMALL = "$(MEDIUM_FONT)|12|soft-shadow-thin"
local FONT_ROW   = "$(MEDIUM_FONT)|15|soft-shadow-thin"
local FONT_ROWB  = "$(BOLD_FONT)|15|soft-shadow-thin"
local FONT_TIMER = "$(BOLD_FONT)|42|soft-shadow-thick"
local FONT_TENTH = "$(BOLD_FONT)|24|soft-shadow-thick"
local FONT_CAP   = "$(BOLD_FONT)|11|soft-shadow-thin"
local FONT_STAT  = "$(BOLD_FONT)|15|soft-shadow-thin"

local ui = {}
TS.ui = ui

-- Colours. The ones in TS.COLOR_KEYS can be changed in settings (Appearance tab); the rest are fixed.
local C = {
    text   = { 0.93, 0.93, 0.95 },
    dim    = { 0.52, 0.55, 0.60 },
    faint  = { 0.32, 0.35, 0.40 },
    accent = { 0.42, 0.71, 1.00 },
    ahead  = { 0.36, 0.86, 0.52 },
    behind = { 0.95, 0.40, 0.40 },
    gold   = { 1.00, 0.80, 0.26 },
    bg     = { 0.05, 0.06, 0.08 },
}
TS.COLOR_KEYS = {
    { key = "text",   label = "Text and timer", short = "Text" },
    { key = "ahead",  label = "Gaining time",   short = "Gaining" },
    { key = "behind", label = "Losing time",    short = "Losing" },
    { key = "accent", label = "Accent",         short = "Accent" },
    { key = "bg",     label = "Background",     short = "Background" },
}
local DEFAULT_COLORS = {}
for _, k in ipairs(TS.COLOR_KEYS) do DEFAULT_COLORS[k.key] = { C[k.key][1], C[k.key][2], C[k.key][3] } end

function TS.GetColor(key)
    local c = C[key]
    return c[1], c[2], c[3]
end

function TS.DefaultColor(key)
    local c = DEFAULT_COLORS[key]
    return c[1], c[2], c[3]
end

-- Copies saved colours into C (in place, so everything holding C.xxx sees the change),
-- then repaints the controls whose colour is only set when they're built.
function TS.UI_ApplyColors()
    local saved = TS.sv and TS.sv.colors or {}
    for key, def in pairs(DEFAULT_COLORS) do
        local c = saved[key] or def
        C[key][1], C[key][2], C[key][3] = c[1], c[2], c[3]
    end
    if TS.SettingsWindow_Theme then TS.SettingsWindow_Theme() end
    if not ui.win then return end
    local a = C.accent
    ui.fold:SetPressedFontColor(a[1], a[2], a[3], 1)
    ui.bar:SetColor(a[1], a[2], a[3], 1)
    for _, row in ipairs(ui.rows) do row.hl:SetColor(a[1], a[2], a[3], 0.16) end
    for _, dot in ipairs(ui.gripDots or {}) do dot:SetColor(a[1], a[2], a[3], 0.8) end
    ui.title:SetColor(C.text[1], C.text[2], C.text[3], 1)
    ui.inst:SetColor(C.text[1], C.text[2], C.text[3], 1)
    if TS.UI_InstanceTick then TS.UI_InstanceTick() end
    TS.UI_Layout()
    TS.UI_Refresh()
end

function TS.SetColor(key, r, g, b)
    TS.sv.colors = TS.sv.colors or {}
    TS.sv.colors[key] = { r, g, b }
    TS.UI_ApplyColors()
end

function TS.ResetColors()
    TS.sv.colors = nil
    TS.UI_ApplyColors()
end

-- Background: the saved colour at the top, a little lighter at the bottom.
local function PaintBackground(alpha)
    local b = C.bg
    ui.bg:SetColor(b[1], b[2], b[3], alpha)
    if ui.bg.SetGradientColors then
        local function up(v) return math.min(1, v + 0.04) end
        ui.bg:SetGradientColors(ORIENTATION_VERTICAL, b[1], b[2], b[3], alpha, up(b[1]), up(b[2]), up(b[3]), alpha * 0.95)
    end
end


local MIN_W, MAX_W = 240, 640
local function W() return zo_clamp(TS.sv.width or WIDTH, MIN_W, MAX_W) end

-- The window is pinned by its top edge or its bottom edge ("Collapse toward"),
-- so collapsing/expanding keeps that edge where it is.
function TS.UI_ApplyAnchor()
    local sv, win = TS.sv, ui.win
    win:ClearAnchors()
    if sv.collapseDir == "bottom" and sv.left and sv.bottomOff then
        win:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, sv.left, sv.bottomOff)
    elseif sv.left and sv.top then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.left, sv.top)
    else
        win:SetAnchor(RIGHT, GuiRoot, RIGHT, -40, -120)
    end
end

function TS.UI_SavePosition()
    local sv, win = TS.sv, ui.win
    sv.left, sv.top = win:GetLeft(), win:GetTop()
    sv.bottomOff = win:GetBottom() - GuiRoot:GetHeight()
    TS.UI_ApplyAnchor()
end

-- Height of everything except the split rows
local function FixedHeight()
    return HEADER_H + 2 + 6 + 4 + TIMER_H + (TS.sv.showFooter and STAT_H * 2 or 0) + PAD - 4
end

local function Col(ctrl, c, a) ctrl:SetColor(c[1], c[2], c[3], a or 1) end

local function Label(name, parent, font, align)
    local l = WM:CreateControl(name, parent, CT_LABEL)
    l:SetFont(font)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    Col(l, C.text)
    return l
end

local function Rect(name, parent, r, g, b, a)
    local t = WM:CreateControl(name, parent, CT_TEXTURE)
    t:SetColor(r, g, b, a)
    return t
end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
function TS.UI_Create()
    local sv = TS.sv
    local win = WM:CreateTopLevelWindow("TamrielSplitsWindow")
    ui.win = win
    win:SetDimensions(WIDTH, 200)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetMovable(not sv.locked)
    TS.UI_ApplyAnchor()
    win:SetHandler("OnMoveStop", function() TS.UI_SavePosition() end)

    -- Resizing (while unlocked): width follows the mouse, height picks how many split rows show.
    win:SetHandler("OnResizeStart", function()
        EVENT_MANAGER:RegisterForUpdate(TS.name .. "_Resize", 0, function() TS.UI_ApplyResize(false) end)
    end)
    win:SetHandler("OnResizeStop", function(self)
        EVENT_MANAGER:UnregisterForUpdate(TS.name .. "_Resize")
        TS.UI_ApplyResize(true)
    end)
    -- Mouse wheel over the unlocked window scales it.
    win:SetHandler("OnMouseWheel", function(_, delta)
        if sv.locked then return end
        sv.scale = zo_clamp((sv.scale or 1) + delta * 0.05, 0.5, 2)
        TS.UI_Layout()
    end)

    -- Panel background with a soft top-to-bottom shade
    local bg = Rect("$(parent)BG", win, 0.05, 0.06, 0.08, 0.90)
    bg:SetAnchorFill(win)
    ui.bg = bg
    local edge = WM:CreateControl("$(parent)Edge", win, CT_BACKDROP)
    edge:SetAnchorFill(win)
    edge:SetCenterColor(0, 0, 0, 0)
    edge:SetEdgeColor(1, 1, 1, 0.10)
    edge:SetEdgeTexture("", 1, 1, 1, 0)

    -- Header
    ui.title = Label("$(parent)Title", win, FONT_TITLE)
    ui.title:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 8)
    ui.title:SetDimensions(WIDTH - PAD * 2 - 50, 22)

    -- Small settings (gear) button in the top-right corner
    local gear = WM:CreateControl("$(parent)Gear", win, CT_BUTTON)
    gear:SetDimensions(20, 20)
    gear:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD + 4, 9)
    gear:SetNormalTexture("EsoUI/Art/ChatWindow/chat_options_up.dds")
    gear:SetPressedTexture("EsoUI/Art/ChatWindow/chat_options_down.dds")
    gear:SetMouseOverTexture("EsoUI/Art/ChatWindow/chat_options_over.dds")
    gear:SetAlpha(0.6)
    gear:SetHandler("OnMouseEnter", function(self)
        self:SetAlpha(1)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, "Settings")
    end)
    gear:SetHandler("OnMouseExit", function(self)
        self:SetAlpha(0.6)
        ClearTooltip(InformationTooltip)
    end)
    gear:SetHandler("OnClicked", function() if TS.OpenSettings then TS.OpenSettings() end end)
    ui.gear = gear

    -- Collapse / expand button: collapsed shows only the main time
    local fold = WM:CreateControl("$(parent)Fold", win, CT_BUTTON)
    fold:SetDimensions(20, 20)
    fold:SetFont("$(BOLD_FONT)|18|soft-shadow-thin")
    fold:SetNormalFontColor(C.dim[1], C.dim[2], C.dim[3], 1)
    fold:SetMouseOverFontColor(1, 1, 1, 1)
    fold:SetPressedFontColor(C.accent[1], C.accent[2], C.accent[3], 1)
    fold:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    fold:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    fold:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, TS.sv.collapsed and "Show splits" or "Collapse to just the timer")
    end)
    fold:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    fold:SetHandler("OnClicked", function() TS.ToggleCollapsed() end)
    ui.fold = fold

    ui.progress = Label("$(parent)Prog", win, FONT_ROWB, TEXT_ALIGN_RIGHT)
    ui.progress:SetAnchor(TOPRIGHT, fold, TOPLEFT, -4, -1)
    ui.progress:SetDimensions(50, 22)

    ui.sub = Label("$(parent)Sub", win, FONT_SMALL)
    ui.sub:SetAnchor(TOPLEFT, ui.title, BOTTOMLEFT, 0, 0)
    ui.sub:SetDimensions(WIDTH - PAD * 2, 16)
    Col(ui.sub, C.dim)

    -- Optional "time in instance" clock (right side of the difficulty line)
    ui.inst = Label("$(parent)Inst", win, "$(BOLD_FONT)|16|soft-shadow-thick", TEXT_ALIGN_RIGHT)
    ui.inst:SetDimensions(190, 20)
    Col(ui.inst, C.text)
    ui.inst:SetHidden(true)

    ui.barBG = Rect("$(parent)BarBG", win, 1, 1, 1, 0.07)
    ui.barBG:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, HEADER_H - 4)
    ui.barBG:SetDimensions(WIDTH - PAD * 2, 2)
    ui.bar = Rect("$(parent)Bar", win, C.accent[1], C.accent[2], C.accent[3], 1)
    ui.bar:SetAnchor(TOPLEFT, ui.barBG, TOPLEFT, 0, 0)
    ui.bar:SetDimensions(0, 2)

    -- Rows
    ui.rows = {}
    for i = 1, MAX_ROWS do
        local row = WM:CreateControl("$(parent)Row" .. i, win, CT_CONTROL)
        row:SetDimensions(WIDTH - PAD * 2, ROW_H)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, HEADER_H + 2 + (i - 1) * ROW_H)

        row.stripe = Rect("$(parent)Stripe", row, 1, 1, 1, (i % 2 == 0) and 0.025 or 0)
        row.stripe:SetAnchorFill(row)
        row.hl = Rect("$(parent)HL", row, C.accent[1], C.accent[2], C.accent[3], 0.16)
        row.hl:SetAnchorFill(row)
        row.hl:SetHidden(true)
        row.status = Rect("$(parent)Status", row, 1, 1, 1, 0.15)
        row.status:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 3)
        row.status:SetDimensions(3, ROW_H - 6)

        row.name = Label("$(parent)Name", row, FONT_ROW)
        row.name:SetAnchor(LEFT, row, LEFT, 10, 0)
        row.name:SetDimensions(140, ROW_H)

        -- personal best total time at this split
        row.best = Label("$(parent)Best", row, FONT_ROW, TEXT_ALIGN_RIGHT)
        row.best:SetDimensions(62, ROW_H)

        row.time = Label("$(parent)Time", row, FONT_ROWB, TEXT_ALIGN_RIGHT)
        row.time:SetDimensions(74, ROW_H)

        row.delta = Label("$(parent)Delta", row, FONT_ROW, TEXT_ALIGN_RIGHT)
        row.delta:SetAnchor(RIGHT, row.time, LEFT, -6, 0)
        row.delta:SetDimensions(70, ROW_H)

        ui.rows[i] = row
    end

    ui.divider = Rect("$(parent)Div", win, 1, 1, 1, 0.08)
    ui.divider:SetDimensions(WIDTH - PAD * 2, 1)

    -- Timer
    ui.segCap = Label("$(parent)SegCap", win, FONT_CAP)
    ui.segCap:SetText("SEGMENT")
    ui.segCap:SetDimensions(100, 14)
    Col(ui.segCap, C.faint)
    ui.seg = Label("$(parent)Seg", win, FONT_STAT)
    ui.seg:SetDimensions(100, 18)
    Col(ui.seg, C.dim)

    ui.tenths = Label("$(parent)Tenths", win, FONT_TENTH, TEXT_ALIGN_LEFT)
    ui.tenths:SetDimensions(52, 30)
    ui.timer = Label("$(parent)Timer", win, FONT_TIMER, TEXT_ALIGN_RIGHT)
    ui.timer:SetDimensions(190, TIMER_H)
    ui.timer:SetAnchor(BOTTOMRIGHT, ui.tenths, BOTTOMLEFT, 0, 4)

    -- Stats grid (2 x 2)
    ui.stats = {}
    local names = { "BEST POSSIBLE", "SUM OF BEST", "PREVIOUS SEGMENT", "PERSONAL BEST" }
    local colW = (WIDTH - PAD * 2) / 2
    for i, text in ipairs(names) do
        local cap = Label("$(parent)StatCap" .. i, win, FONT_CAP)
        cap:SetText(text)
        cap:SetDimensions(colW - 6, 14)
        Col(cap, C.faint)
        local val = Label("$(parent)StatVal" .. i, win, FONT_STAT)
        val:SetDimensions(colW - 6, 18)
        ui.stats[i] = { cap = cap, val = val, col = (i - 1) % 2, line = math.floor((i - 1) / 2) }
    end

    ui.grip = WM:CreateControl("$(parent)Grip", win, CT_CONTROL)
    ui.grip:SetDimensions(12, 12)
    ui.grip:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -3, -3)
    ui.gripDots = {}
    for i = 0, 2 do
        local dot = Rect("$(parent)Dot" .. i, ui.grip, C.accent[1], C.accent[2], C.accent[3], 0.8)
        ui.gripDots[#ui.gripDots + 1] = dot
        dot:SetDimensions(3 + i * 4, 2)
        dot:SetAnchor(BOTTOMRIGHT, ui.grip, BOTTOMRIGHT, 0, -i * 4)
    end

    -- Start hidden and let the HUD fragment show it. A new window is visible straight away, and the
    -- fragment would then never hide it until the first load screen (it showed everywhere at login).
    win:SetHidden(true)
    ui.fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(ui.fragment)
    HUD_UI_SCENE:AddFragment(ui.fragment)

    TS.UI_Layout()
end

-- live = true while the mouse is still dragging an edge (don't fight it by resizing the window)
local COLLAPSED_H = 62
local COLLAPSED_H_CLOCK = 84   -- taller when the instance clock is shown

-- Collapsed: just the big timer, with the expand and settings buttons stacked on the right.
local function LayoutCollapsed()
    local sv = TS.sv
    local show = { ui.timer, ui.tenths, ui.fold, ui.gear }
    local hide = { ui.title, ui.sub, ui.progress, ui.barBG, ui.bar, ui.divider, ui.segCap, ui.seg, ui.grip }
    for _, c in ipairs(hide) do c:SetHidden(true) end
    for _, c in ipairs(show) do c:SetHidden(false) end
    for _, row in ipairs(ui.rows) do row:SetHidden(true) end
    for _, st in ipairs(ui.stats) do st.cap:SetHidden(true) st.val:SetHidden(true) end

    ui.fold:ClearAnchors()
    ui.fold:SetAnchor(TOPRIGHT, ui.win, TOPRIGHT, -6, 8)
    ui.fold:SetText("+")
    ui.gear:ClearAnchors()
    ui.gear:SetAnchor(TOPRIGHT, ui.win, TOPRIGHT, -6, 34)
    ui.tenths:SetWidth(8 + 14 * TS.Precision())
    ui.centerKey = nil              -- the tick centres the time once it knows the text width
    ui.inst:ClearAnchors()
    ui.inst:SetAnchor(BOTTOM, ui.win, BOTTOM, 0, -4)
    ui.inst:SetWidth(W() - 60)
    ui.inst:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    PaintBackground(zo_clamp(sv.bgAlpha or 0.9, 0, 1))
    local h = (sv.showInstanceTime and TS.instance) and COLLAPSED_H_CLOCK or COLLAPSED_H
    local w = W()                   -- same width as the full window
    ui.win:SetDimensionConstraints(w, h, w, h)
    ui.win:SetDimensions(w, h)
    TS.UI_ApplyAnchor()
    ui.win:SetResizeHandleSize(0)
    ui.win:SetScale(sv.scale or 1)
    ui.win:SetMovable(not sv.locked)
    TS.UI_UpdateVisibility()
    TS.UI_Tick()
end

function TS.ToggleCollapsed()
    TS.sv.collapsed = not TS.sv.collapsed
    TS.UI_Layout()
end

function TS.UI_Layout(live)
    local sv = TS.sv
    if sv.collapsed then return LayoutCollapsed() end
    -- expanded: bring back everything the collapsed view hid
    for _, c in ipairs({ ui.title, ui.sub, ui.progress, ui.barBG, ui.bar, ui.divider, ui.segCap, ui.seg }) do c:SetHidden(false) end
    ui.fold:ClearAnchors()
    ui.fold:SetAnchor(TOPRIGHT, ui.gear, TOPLEFT, -2, 0)
    ui.fold:SetText("-")
    ui.gear:ClearAnchors()
    ui.gear:SetAnchor(TOPRIGHT, ui.win, TOPRIGHT, -PAD + 4, 9)
    ui.inst:ClearAnchors()
    ui.inst:SetAnchor(TOPRIGHT, ui.win, TOPRIGHT, -PAD, 28)
    ui.inst:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local w = W()
    local inner = w - PAD * 2
    local rows = zo_clamp(sv.rows or 8, 1, MAX_ROWS)

    ui.title:SetWidth(inner - 108)
    ui.sub:SetWidth(inner)
    ui.barBG:SetWidth(inner)
    for i, row in ipairs(ui.rows) do
        row:SetHidden(i > rows)
        row:SetWidth(inner)
        -- right to left: [personal best time] split time, ahead/behind, name
        local bestW = (sv.showBestSeg ~= false) and 68 or 0
        row.best:SetHidden(bestW == 0)
        row.best:ClearAnchors()
        row.best:SetAnchor(RIGHT, row, RIGHT, -4, 0)
        row.time:ClearAnchors()
        if bestW > 0 then row.time:SetAnchor(RIGHT, row.best, LEFT, -6, 0)
        else row.time:SetAnchor(RIGHT, row, RIGHT, -4, 0) end
        row.name:SetWidth(math.max(50, inner - 10 - 74 - 6 - 70 - 8 - bestW))
    end

    local y = HEADER_H + 2 + rows * ROW_H + 6
    ui.divider:SetWidth(inner)
    ui.divider:ClearAnchors()
    ui.divider:SetAnchor(TOPLEFT, ui.win, TOPLEFT, PAD, y)
    y = y + 4

    ui.tenths:SetWidth(8 + 14 * TS.Precision())
    ui.tenths:ClearAnchors()
    ui.tenths:SetAnchor(TOPRIGHT, ui.win, TOPRIGHT, -PAD, y + 16)
    ui.centerKey = nil
    ui.segCap:ClearAnchors()
    ui.segCap:SetAnchor(TOPLEFT, ui.win, TOPLEFT, PAD + 2, y + 12)
    ui.seg:ClearAnchors()
    ui.seg:SetAnchor(TOPLEFT, ui.segCap, BOTTOMLEFT, 0, 0)
    y = y + TIMER_H

    local colW = inner / 2
    for _, st in ipairs(ui.stats) do
        st.cap:SetHidden(not sv.showFooter)
        st.val:SetHidden(not sv.showFooter)
        st.cap:SetWidth(colW - 6)
        st.val:SetWidth(colW - 6)
        st.cap:ClearAnchors()
        st.cap:SetAnchor(TOPLEFT, ui.win, TOPLEFT, PAD + 2 + st.col * colW, y + st.line * STAT_H)
        st.val:ClearAnchors()
        st.val:SetAnchor(TOPLEFT, st.cap, BOTTOMLEFT, 0, 0)
    end
    if sv.showFooter then y = y + STAT_H * 2 end

    PaintBackground(zo_clamp(sv.bgAlpha or 0.9, 0, 1))

    local fixed = FixedHeight()
    ui.win:SetDimensionConstraints(MIN_W, fixed + ROW_H, MAX_W, fixed + ROW_H * MAX_ROWS)
    if not live then
        ui.win:SetDimensions(w, y + PAD - 4)
        TS.UI_ApplyAnchor()
    end
    ui.win:SetScale(sv.scale or 1)
    ui.win:SetMovable(not sv.locked)
    ui.win:SetResizeHandleSize(sv.locked and 0 or 8)
    ui.grip:SetHidden(sv.locked)
    TS.UI_UpdateVisibility()
    TS.UI_Refresh()
end

-- Turns the window's dragged size into a width and a row count.
function TS.UI_ApplyResize(final)
    local sv = TS.sv
    local w, h = ui.win:GetDimensions()
    sv.width = zo_clamp(math.floor(w + 0.5), MIN_W, MAX_W)
    sv.rows = zo_clamp(math.floor((h - FixedHeight()) / ROW_H + 0.5), 1, MAX_ROWS)
    if final then
        TS.UI_SavePosition()
        if TS.Settings_Sync then TS.Settings_Sync() end
    end
    TS.UI_Layout(not final)
end

----------------------------------------------------------------------
-- Visibility
----------------------------------------------------------------------
local function SetHiddenFor(reason, hidden)
    local frag = ui.fragment
    if frag and frag.SetHiddenForReason then
        frag:SetHiddenForReason(reason, hidden, 0, 0)
    else
        ui.reasons = ui.reasons or {}
        ui.reasons[reason] = hidden or nil
        ui.win:SetHidden(next(ui.reasons) ~= nil)
    end
end

function TS.UI_UpdateVisibility()
    if not ui.win then return end
    local sv = TS.sv
    local outside = sv.onlyInInstances and not (TS.zone and TS.zone.eligible)
    SetHiddenFor("zone", outside and sv.locked)   -- unlocked = always visible so you can place it
    SetHiddenFor("user", sv.hidden)
end

function TS.ToggleWindow()
    TS.sv.hidden = not TS.sv.hidden
    TS.UI_UpdateVisibility()
    if TS.Settings_Sync then TS.Settings_Sync() end
end

function TS.UI_OnZoneChanged()
    TS.UI_UpdateVisibility()
    TS.UI_Refresh()
end

function TS.UI_StartTicker()
    -- Every frame for hundredths, so the digits never stall.
    local interval = (TS.Precision() >= 2) and 0 or 50
    EVENT_MANAGER:UnregisterForUpdate(TS.name .. "_Tick")
    EVENT_MANAGER:RegisterForUpdate(TS.name .. "_Tick", interval, TS.UI_Tick)
end

function TS.UI_StopTicker()
    EVENT_MANAGER:UnregisterForUpdate(TS.name .. "_Tick")
    TS.UI_Tick()
end

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------
local function Compare()
    local r, z = TS.run, TS.zone
    if r then return r.compare or {} end
    return (z and z.data and z.data.pb and z.data.pb.splits) or {}
end

-- Best segment per split (fastest you've done each segment on its own). During a run, the bests
-- from when it started, so a segment you just beat still shows what you were up against.
local function BestSegments()
    local r, z = TS.run, TS.zone
    if r and r.bestAtStart then return r.bestAtStart end
    return (z and z.data and z.data.best) or {}
end

local function BuildList()
    local z, r = TS.zone, TS.run
    local list = {}
    local route = (z and z.data and z.data.route) or {}
    local pb = Compare()
    local best = BestSegments()
    local n = math.max(#route, r and #r.splits or 0)
    for i = 1, n do
        local s = r and r.splits[i]
        list[i] = {
            name = (s and s.name) or route[i] or ("Split " .. i),
            t = s and s.t,
            done = s ~= nil and s.t ~= nil,
            skipped = s ~= nil and s.t == nil,
            pb = pb[i],
            best = best[i],
        }
        -- this run's time for the segment alone (needs the split before it to have a time)
        local prev = (i == 1) and 0 or (r and r.splits[i - 1] and r.splits[i - 1].t)
        if list[i].t and prev then list[i].seg = list[i].t - prev end
    end
    if r and not r.finished and #route == 0 then
        list[#list + 1] = { name = "Next boss…" }
    end
    return list
end

local function CurrentIndex()
    local r = TS.run
    if not r or r.finished then return nil end
    return #r.splits + 1
end

local function LastSplitTime()
    local r = TS.run
    if not r then return 0 end
    for i = #r.splits, 1, -1 do
        if r.splits[i].t then return r.splits[i].t end
    end
    return 0
end

function TS.UI_Refresh()
    if not ui.win then return end
    local z, r = TS.zone, TS.run

    local list = BuildList()
    ui.list = list
    local total = #((z and z.data and z.data.route) or {})
    local doneCount = 0
    for _, e in ipairs(list) do if e.done then doneCount = doneCount + 1 end end

    if z and z.data then
        ui.title:SetText(z.name)
        local diff = z.vet and ("|c" .. TS.AccentHex() .. "VETERAN|r") or ("|c" .. TS.DimHex() .. "NORMAL|r")
        if #TS.ProfileNames() > 1 then
            ui.sub:SetText(diff .. "   |c" .. TS.DimHex() .. "·|r   " .. TS.ActiveProfile())
        else
            ui.sub:SetText(diff)
        end
        ui.progress:SetText(total > 0 and string.format("%d/%d", doneCount, total) or "")
        Col(ui.progress, (total > 0 and doneCount == total) and C.text or C.dim)
        local frac = total > 0 and (doneCount / total) or 0
        ui.bar:SetWidth(math.max(0, (W() - PAD * 2) * frac))
    else
        ui.title:SetText("Tamriel Splits")
        ui.sub:SetText(TS.sv.locked and "Enter a dungeon, trial or arena" or "Unlocked — drag to move, lock in settings")
        ui.progress:SetText("")
        ui.bar:SetWidth(0)
    end

    local rows = zo_clamp(TS.sv.rows or 8, 1, MAX_ROWS)
    local cur = CurrentIndex()
    -- before a run starts, show the top of the list; after it finishes, show the end
    local focus = cur or ((TS.run and TS.run.finished) and #list or 1)
    local first = zo_clamp(focus - rows + 2, 1, math.max(1, #list - rows + 1))

    for i = 1, rows do
        local row = ui.rows[i]
        local idx = first + i - 1
        local e = list[idx]
        row.idx = idx
        local isCur = (idx == cur)
        row.hl:SetHidden(not isCur)
        -- best segment: fastest you've done this segment on its own
        if e and row.best then
            local b = e.best
            row.best:SetText(b and TS.FormatTime(b) or "—")
            Col(row.best, b and C.dim or C.faint)
        end

        if not e then
            row.name:SetText("") row.delta:SetText("") row.time:SetText("") row.best:SetText("")
            row.status:SetColor(1, 1, 1, 0)
        elseif e.done then
            row.name:SetText(e.name)
            Col(row.name, C.text)
            row.time:SetText(TS.FormatTime(e.t))
            Col(row.time, C.text)
            -- green = this segment was at least as fast as your best segment, red = slower
            local delta = (e.seg and e.best) and (e.seg - e.best)
            local c = delta and (delta <= 0 and C.ahead or C.behind) or C.accent
            row.delta:SetText(delta and TS.FormatDelta(delta) or "")
            Col(row.delta, c)
            Col(row.status, c, 0.95)
        elseif e.skipped then
            row.name:SetText(e.name)
            Col(row.name, C.faint)
            row.time:SetText("—")
            Col(row.time, C.faint)
            row.delta:SetText("skipped")
            Col(row.delta, C.faint)
            Col(row.best, C.faint)
            Col(row.status, C.faint, 0.6)
        else
            row.name:SetText(e.name)
            Col(row.name, isCur and C.text or C.dim)
            -- not reached yet: show your PB run's split time, dimmed (replaced by your time when you get there)
            row.time:SetText(e.pb and TS.FormatTime(e.pb) or "")
            Col(row.time, C.faint)
            row.delta:SetText("")
            if isCur then Col(row.status, C.accent, 1) else row.status:SetColor(1, 1, 1, 0.10) end
        end
    end

    TS.UI_Tick()
end

local function SplitTenths(text)
    local main, tenth = text:match("^(.*)(%.%d+)$")
    if main then return main, tenth end
    return text, ""
end

function TS.UI_Tick()
    if not ui.win then return end
    local r = TS.run
    local elapsed = TS.Elapsed()
    local cur = CurrentIndex()
    local pb = Compare()

    local main, tenth = SplitTenths(TS.FormatTime(elapsed))
    ui.timer:SetText(main)
    ui.tenths:SetText(tenth)
    if TS.sv.collapsed then
        local mw = ui.timer:GetTextWidth() or 0
        local tw = ui.tenths:GetTextWidth() or 0
        local key = math.floor(mw) .. ":" .. math.floor(tw)
        if key ~= ui.centerKey then
            ui.centerKey = key
            local y = (TS.sv.showInstanceTime and TS.instance) and 16 or 22
            ui.tenths:ClearAnchors()
            ui.tenths:SetAnchor(TOPLEFT, ui.win, TOP, -(mw + tw) / 2 + mw, y)
        end
    end

    -- the big timer stays white while a run is going or finished
    local c = r and C.text or C.dim
    Col(ui.timer, c)
    Col(ui.tenths, c)

    ui.seg:SetText(r and TS.FormatTime(math.max(0, (r.finished and 0 or elapsed) - (r.finished and 0 or LastSplitTime()))) or "-")

    -- The current split's row runs live: this segment so far vs your best segment.
    if cur and r and not r.finished then
        local bestSeg = BestSegments()[cur]
        for _, row in ipairs(ui.rows) do
            if row.idx == cur and not row:IsHidden() then
                if bestSeg then
                    local delta = (elapsed - LastSplitTime()) - bestSeg
                    row.delta:SetText(TS.FormatDelta(delta))
                    Col(row.delta, delta <= 0 and C.ahead or C.behind)
                else
                    row.delta:SetText("")
                end
            end
        end
    end

    if TS.sv.showFooter then
        local s = TS.GetComparison() or {}
        local st = ui.stats
        st[1].val:SetText(TS.FormatTime(s.bestPossible))
        st[2].val:SetText(TS.FormatTime(s.sumOfBest))
        st[3].val:SetText(s.prevSegDelta and TS.FormatDelta(s.prevSegDelta) or "-")
        Col(st[3].val, s.prevSegDelta and (s.prevSegDelta <= 0 and C.ahead or C.behind) or C.text)
        st[4].val:SetText(TS.FormatTime(s.pb))
        Col(st[4].val, C.text)
    end
end

-- Whole-second clock: 4:07 or 1:02:03
local function Clock(ms)
    local secs = math.floor(ms / 1000)
    local h, m, sec = math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
    return string.format("%d:%02d", m, sec)
end

function TS.UI_InstanceTick()
    if not ui.inst then return end
    local ms = TS.sv.showInstanceTime and TS.InstanceElapsed()
    local shown = ms and true or false
    if TS.sv.collapsed and ui.instShown ~= shown then
        ui.instShown = shown
        TS.UI_Layout()
    end
    ui.instShown = shown
    ui.inst:SetHidden(not ms)
    if ms then
        local group = (TS.instance and TS.instance.from) and ("  |c" .. TS.DimHex() .. "(group)|r") or ""
        ui.inst:SetText("|c" .. TS.AccentHex() .. "IN INSTANCE|r  " .. Clock(ms) .. group)
    end
end
