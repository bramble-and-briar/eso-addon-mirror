--[[
  Tamriel Splits — settings window
  A custom window (not ESO's standard settings page), styled to match the timer.
  Open it with the small gear button on the timer.

  Small widget kit at the top (toggle, slider, segmented, select, edit box, button, list),
  then the four pages: Appearance, Timing, Splits, Records.
]]

local TS = TamrielSplits
local WM = WINDOW_MANAGER
local S = { current = "appearance", pinned = false }
TS.SettingsWindow = S
local EM = EVENT_MANAGER

-- Window size can change (resizable), so these are updated before pages are (re)built.
local MIN_W, MIN_H, MAX_W, MAX_H = 840, 680, 1400, 1000
local WIN_W, WIN_H = 920, 680
local SIDE_W = 190
local PAGE_X, PAGE_Y = SIDE_W + 28, 70
local PAGE_W = WIN_W - SIDE_W - 56
local PAGE_H = WIN_H - PAGE_Y - 20

local function SetSize(w, h)
    WIN_W = zo_clamp(math.floor(w + 0.5), MIN_W, MAX_W)
    WIN_H = zo_clamp(math.floor(h + 0.5), MIN_H, MAX_H)
    PAGE_W = WIN_W - SIDE_W - 56
    PAGE_H = WIN_H - PAGE_Y - 20
end

local F = {
    brand  = "$(BOLD_FONT)|22|soft-shadow-thin",
    title  = "$(BOLD_FONT)|24|soft-shadow-thin",
    tab    = "$(BOLD_FONT)|17|soft-shadow-thin",
    label  = "$(MEDIUM_FONT)|16|soft-shadow-thin",
    small  = "$(MEDIUM_FONT)|14|soft-shadow-thin",
    cap    = "$(BOLD_FONT)|12|soft-shadow-thin",
    button = "$(BOLD_FONT)|15|soft-shadow-thin",
}

-- Theme. text / accent / bg follow the colours chosen for the timer (see ApplyTheme);
-- side, dim, faint and onAccent are worked out from them.
local C = {
    bg      = { 0.075, 0.084, 0.106 },
    side    = { 0.040, 0.046, 0.060 },
    field   = { 1, 1, 1, 0.08 },
    fieldHi = { 1, 1, 1, 0.15 },
    line    = { 1, 1, 1, 0.16 },
    text    = { 0.97, 0.97, 0.98 },
    dim     = { 0.76, 0.79, 0.84 },
    faint   = { 0.56, 0.60, 0.66 },
    accent  = { 0.42, 0.71, 1.00 },
    onAccent= { 0.04, 0.07, 0.12 },
    danger  = { 1.00, 0.45, 0.45 },
    gold    = { 1.00, 0.80, 0.26 },
}

local DEFAULT_BG = { 0.075, 0.084, 0.106 }

local function Mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end
local function SetRGB(dst, src) dst[1], dst[2], dst[3] = src[1], src[2], src[3] end

-- Copies the timer's colours into the settings theme (in place, so every C.xxx reference follows).
local function ApplyTheme()
    if not TS.GetColor then return end
    local text = { TS.GetColor("text") }
    local accent = { TS.GetColor("accent") }
    -- the settings window keeps its own darker default background unless you picked one
    local bg = (TS.sv and TS.sv.colors and TS.sv.colors.bg) and { TS.GetColor("bg") } or DEFAULT_BG
    SetRGB(C.text, text)
    SetRGB(C.accent, accent)
    SetRGB(C.bg, bg)
    SetRGB(C.side, Mix(bg, { 0, 0, 0 }, 0.45))
    SetRGB(C.dim, Mix(bg, text, 0.78))
    SetRGB(C.faint, Mix(bg, text, 0.56))
    -- dark text on a light accent, light text on a dark one
    local lum = 0.299 * accent[1] + 0.587 * accent[2] + 0.114 * accent[3]
    SetRGB(C.onAccent, lum > 0.5 and { 0.04, 0.07, 0.12 } or { 0.97, 0.97, 0.98 })
end

local function HexOfC(c)
    return string.format("%02X%02X%02X", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

----------------------------------------------------------------------
-- Basics
----------------------------------------------------------------------
local counter = 0
-- ESO passes a parent's transparency down to its children. Our backgrounds are mostly
-- see-through, so every control opts out; otherwise text on them turns invisible.
local function Solid(ctrl)
    if ctrl.SetInheritAlpha then ctrl:SetInheritAlpha(false) end
    return ctrl
end

local created = {}          -- every control made, so mouse-wheel scrolling can be wired up after a build
local function Ctl(parent, ctype)
    counter = counter + 1
    local c = Solid(WM:CreateControl("TamrielSplitsSet" .. counter, parent, ctype))
    created[#created + 1] = c
    return c
end

local function Rect(parent, c, a)
    local t = Ctl(parent, CT_TEXTURE)
    t:SetColor(c[1], c[2], c[3], a or c[4] or 1)
    return t
end

local function SetCol(ctrl, c, a) ctrl:SetColor(c[1], c[2], c[3], a or c[4] or 1) end

-- 1px border around a control
local function Outline(ctrl, c, a)
    local o = Ctl(ctrl, CT_BACKDROP)
    o:SetAnchorFill(ctrl)
    o:SetCenterColor(0, 0, 0, 0)
    c = c or C.line
    o:SetEdgeColor(c[1], c[2], c[3], a or c[4] or 1)
    o:SetEdgeTexture("", 1, 1, 1, 0)
    return o
end

local function Text(parent, font, c, align)
    local l = Ctl(parent, CT_LABEL)
    l:SetFont(font)
    SetCol(l, c or C.text)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return l
end

local function Place(ctrl, parent, x, y, w, h)
    ctrl:ClearAnchors()
    ctrl:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    if w and h then ctrl:SetDimensions(w, h) end
    -- scrollable areas remember how far down their content reaches
    if parent and parent.trackH and h then parent.contentH = math.max(parent.contentH or 0, y + h) end
end

local function Val(v) if type(v) == "function" then return v() end return v end

-- Every widget registers a sync function so the whole window can refresh after a change.
local syncers = {}
local function OnSync(fn) syncers[#syncers + 1] = fn end
local function ResetSyncers() syncers = {} end
local function SyncAll()
    for _, fn in ipairs(syncers) do fn() end
end
TS.Settings_Sync = SyncAll

-- Makes any control clickable by laying an invisible ESO button over it.
-- (Real buttons always receive clicks; see-through textures may not.)
-- Callbacks get the visual control, so hover colours can be set on it.
local function Clickable(ctrl, onClick, onEnter, onExit)
    local hit = Ctl(ctrl, CT_BUTTON)
    hit:SetAnchorFill(ctrl)
    hit:SetMouseEnabled(true)
    hit:SetHandler("OnClicked", function() onClick(ctrl) end)
    if onEnter then hit:SetHandler("OnMouseEnter", function() onEnter(ctrl) end) end
    if onExit then hit:SetHandler("OnMouseExit", function() onExit(ctrl) end) end
    ctrl.hit = hit
    return hit
end

-- A box that scrolls with the mouse wheel when what's inside is taller than the box.
-- Returns the frame (show/hide this) and the content (build into this).
local SCROLL_STEP = 40
local function Scrollable(parent, x, y, w, h)
    local frame = Ctl(parent, CT_CONTROL)
    Place(frame, parent, x, y, w + 14, h)
    local view = Ctl(frame, CT_SCROLL)
    Place(view, frame, 0, 0, w, h)
    view:SetMouseEnabled(true)
    local content = Ctl(view, CT_CONTROL)
    content:SetAnchor(TOPLEFT, view, TOPLEFT, 0, 0)
    content:SetDimensions(w, h)
    content.trackH, content.contentH = true, 0
    local track = Rect(frame, C.field, 0.10)
    Place(track, frame, w + 6, 0, 5, h)
    local thumb = Rect(track, C.accent, 0.75)
    local offset, thumbTop, thumbH = 0, 0, h
    local grab
    local function Range() return math.max(0, (content.contentH or 0) + 12 - h) end
    local function Apply()
        local range = Range()
        offset = zo_clamp(offset, 0, range)
        content:SetDimensions(w, math.max(h, (content.contentH or 0) + 12))
        if view.SetVerticalScroll then view:SetVerticalScroll(offset) end
        track:SetHidden(range <= 0)
        if range > 0 then
            thumbH = math.max(24, h * h / (h + range))
            thumbTop = (h - thumbH) * offset / range
            thumb:ClearAnchors()
            thumb:SetAnchor(TOPLEFT, track, TOPLEFT, 0, thumbTop)
            thumb:SetDimensions(5, thumbH)
        end
        if grab then grab:SetHidden(range <= 0) end
    end
    local function Wheel(_, delta)
        offset = offset - delta * SCROLL_STEP
        Apply()
    end
    view:SetHandler("OnMouseWheel", Wheel)

    -- Grab area over the scrollbar (wider than the bar so it's easy to hit):
    -- drag the thumb to scroll, or click above / below it to jump a page.
    local function MouseY() if GetUIMousePosition then local _, my = GetUIMousePosition() return my end return 0 end
    grab = Ctl(frame, CT_CONTROL)
    Place(grab, frame, w + 1, 0, 14, h)
    grab:SetMouseEnabled(true)
    grab:SetHandler("OnMouseWheel", Wheel)
    grab:SetHandler("OnMouseDown", function(self, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local rel = MouseY() - (self:GetTop() or 0)
        if rel < thumbTop then offset = offset - h Apply() return end
        if rel > thumbTop + thumbH then offset = offset + h Apply() return end
        local startY, startOffset = MouseY(), offset
        self:SetHandler("OnUpdate", function()
            local range = Range()
            local travel = h - thumbH
            if travel > 0 then
                offset = startOffset + (MouseY() - startY) * range / travel
                Apply()
            end
        end)
    end)
    grab:SetHandler("OnMouseUp", function(self) self:SetHandler("OnUpdate", nil) end)
    content.scrollWheel, content.scrollApply = Wheel, Apply
    content.scrollTop = function() offset = 0 Apply() end
    content.frame = frame
    return frame, content
end

-- Controls that catch the mouse (buttons, fields) would swallow the wheel, so pass it on to the
-- nearest scrollable area above them. Lists keep their own wheel handling.
local function WireWheel()
    for _, c in ipairs(created) do
        local enabled = c.IsMouseEnabled and c:IsMouseEnabled()
        local has = c.GetHandler and c:GetHandler("OnMouseWheel")
        if enabled and not has then
            c:SetHandler("OnMouseWheel", function(self, delta)
                local p = self
                while p do
                    if p.scrollWheel then return p.scrollWheel(p, delta) end
                    p = p.GetParent and p:GetParent() or nil
                end
            end)
        end
    end
    created = {}
end

----------------------------------------------------------------------
-- Widgets (each returns the height it used)
----------------------------------------------------------------------
-- Label + optional description on the left, switch on the right.
local function Toggle(page, y, label, desc, get, set)
    local row = Ctl(page, CT_CONTROL)
    Place(row, page, 0, y, PAGE_W, desc and 46 or 30)
    local l = Text(row, F.label)
    Place(l, row, 0, 0, PAGE_W - 70, 22)
    l:SetText(label)
    if desc then
        local d = Text(row, F.small, C.dim)
        Place(d, row, 0, 22, PAGE_W - 70, 18)
        if type(desc) == "function" then OnSync(function() d:SetText(desc()) end) else d:SetText(desc) end
    end
    local track = Rect(row, C.field)
    track:SetDimensions(44, 22)
    Outline(track)
    track:SetAnchor(TOPRIGHT, row, TOPRIGHT, 0, 2)
    local knob = Rect(track, C.text)
    knob:SetDimensions(16, 16)

    local function Sync()
        local on = get()
        if on then SetCol(track, C.accent, 1) else SetCol(track, C.fieldHi) end
        knob:ClearAnchors()
        knob:SetAnchor(on and RIGHT or LEFT, track, on and RIGHT or LEFT, on and -3 or 3, 0)
        SetCol(knob, on and C.onAccent or C.dim)
    end
    Clickable(row, function() set(not get()) SyncAll() end)
    OnSync(Sync)
    return desc and 58 or 40
end

-- Label + value on top, draggable bar below.
local function Slider(page, y, label, min, max, step, get, set, fmt)
    local PAGE_W = PAGE_W
    local box = Ctl(page, CT_CONTROL)
    Place(box, page, 0, y, PAGE_W, 44)
    local l = Text(box, F.label)
    Place(l, box, 0, 0, PAGE_W - 80, 22)
    l:SetText(label)
    local v = Text(box, F.label, C.accent, TEXT_ALIGN_RIGHT)
    Place(v, box, PAGE_W - 80, 0, 80, 22)

    local hit = Ctl(box, CT_CONTROL)
    Place(hit, box, 0, 24, PAGE_W, 18)
    local track = Rect(hit, C.line)
    track:SetDimensions(PAGE_W, 4)
    track:SetAnchor(LEFT, hit, LEFT, 0, 0)
    local fill = Rect(hit, C.accent)
    fill:SetAnchor(LEFT, hit, LEFT, 0, 0)
    fill:SetHeight(4)
    local knob = Rect(hit, { 1, 1, 1 })
    knob:SetDimensions(14, 14)

    local function Sync()
        local value = get()
        local frac = (max > min) and zo_clamp((value - min) / (max - min), 0, 1) or 0
        fill:SetWidth(math.max(1, PAGE_W * frac))
        knob:ClearAnchors()
        knob:SetAnchor(CENTER, hit, LEFT, PAGE_W * frac, 0)
        v:SetText(fmt and fmt(value) or tostring(value))
    end
    local function FromMouse()
        local mx = GetUIMousePosition()
        local frac = zo_clamp((mx - hit:GetLeft()) / PAGE_W, 0, 1)
        local value = min + math.floor(frac * (max - min) / step + 0.5) * step
        if value ~= get() then set(value) Sync() end
    end
    local updName = "TamrielSplitsSlider" .. counter
    hit:SetMouseEnabled(true)
    hit:SetHandler("OnMouseDown", function()
        FromMouse()
        EM:RegisterForUpdate(updName, 0, FromMouse)
    end)
    hit:SetHandler("OnMouseUp", function()
        EM:UnregisterForUpdate(updName)
        SyncAll()
    end)
    OnSync(Sync)
    return 56
end

-- Caption + a row of options, one selected.
local function Segmented(page, x, y, w, label, options, get, set)
    local box = Ctl(page, CT_CONTROL)
    Place(box, page, x, y, w, 52)
    local top = 0
    if label then
        local l = Text(box, F.cap, C.faint)
        Place(l, box, 0, 0, w, 14)
        l:SetText(zo_strupper(label))
        top = 18
    end
    local count = #options
    local gap = 4
    local perRow = count
    -- Not enough room for every option on one line: use two lines.
    if count > 2 and (w - gap * (count - 1)) / count < 76 then perRow = math.ceil(count / 2) end
    local lines = math.ceil(count / perRow)
    local bw = (w - gap * (perRow - 1)) / perRow
    local buttons = {}
    for i, opt in ipairs(options) do
        local b = Rect(box, C.field)
        local col, line = (i - 1) % perRow, math.floor((i - 1) / perRow)
        Place(b, box, col * (bw + gap), top + line * 34, bw, 30)
        Outline(b)
        local t = Text(b, F.button, C.dim, TEXT_ALIGN_CENTER)
        t:SetAnchorFill(b)
        t:SetText(opt.label)
        b.text, b.value = t, opt.value
        Clickable(b, function() set(opt.value) SyncAll() end)
        buttons[i] = b
    end
    OnSync(function()
        local cur = get()
        for _, b in ipairs(buttons) do
            local on = (b.value == cur)
            if on then SetCol(b, C.accent, 1) else SetCol(b, C.field) end
            SetCol(b.text, on and C.onAccent or C.dim)
        end
    end)
    return top + lines * 34 - 4 + 14
end

-- Floating list used by Select. One shared popup for the whole window.
local popup = {}
local POPUP_ROWS = 10
local function ClosePopup()
    if popup.win then popup.win:SetHidden(true) end
end

local function BuildPopup()
    local win = WM:CreateTopLevelWindow("TamrielSplitsPopup")
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetAnchorFill(GuiRoot)
    win:SetHidden(true)
    popup.win = win
    -- Clicking anywhere outside the list closes it.
    local catcher = Ctl(win, CT_CONTROL)
    catcher:SetAnchorFill(win)
    catcher:SetMouseEnabled(true)
    catcher:SetHandler("OnMouseUp", ClosePopup)

    local panel = Rect(win, { 0.09, 0.10, 0.13 }, 0.98)
    panel:SetMouseEnabled(true)
    popup.panel = panel
    local edge = Ctl(panel, CT_BACKDROP)
    edge:SetAnchorFill(panel)
    edge:SetCenterColor(0, 0, 0, 0)
    edge:SetEdgeColor(C.accent[1], C.accent[2], C.accent[3], 0.5)
    edge:SetEdgeTexture("", 1, 1, 1, 0)

    popup.rows = {}
    for i = 1, POPUP_ROWS do
        local r = Rect(panel, C.field, 0)
        local t = Text(r, F.label)
        t:SetAnchor(LEFT, r, LEFT, 10, 0)
        r.text = t
        Clickable(r, function(self)
            local idx = popup.offset + i
            local value = popup.values[idx]
            ClosePopup()
            if idx <= #popup.labels then popup.onPick(value) SyncAll() end
        end, function(self) SetCol(self, C.accent, 0.35) end, function(self) SetCol(self, C.field, 0) end)
        popup.rows[i] = r
    end
    local function PopupWheel(_, delta)
        local maxOff = math.max(0, #popup.labels - POPUP_ROWS)
        popup.offset = zo_clamp(popup.offset - delta, 0, maxOff)
        popup.Draw()
    end
    panel:SetHandler("OnMouseWheel", PopupWheel)
    for _, r in ipairs(popup.rows) do r.hit:SetHandler("OnMouseWheel", PopupWheel) end
    function popup.Draw()
        for i, r in ipairs(popup.rows) do
            local idx = popup.offset + i
            local label = popup.labels[idx]
            r:SetHidden(label == nil)
            if label then
                r.text:SetText(label)
                SetCol(r.text, (popup.values[idx] == popup.current) and C.accent or C.text)
            end
        end
    end
end

local function OpenPopup(anchor, width, labels, values, current, onPick)
    if not popup.win then BuildPopup() end
    popup.labels, popup.values, popup.current, popup.onPick = labels, values, current, onPick
    local shown = math.min(#labels, POPUP_ROWS)
    -- Start scrolled so the current choice is visible.
    local curIdx = 1
    for i, v in ipairs(values) do if v == current then curIdx = i end end
    popup.offset = zo_clamp(curIdx - math.floor(POPUP_ROWS / 2), 0, math.max(0, #labels - POPUP_ROWS))
    popup.panel:SetDimensions(width, shown * 28 + 8)
    popup.panel:ClearAnchors()
    popup.panel:SetAnchor(TOPLEFT, anchor, BOTTOMLEFT, 0, 4)
    for i, r in ipairs(popup.rows) do
        Place(r, popup.panel, 4, 4 + (i - 1) * 28, width - 8, 28)
        r.text:SetDimensions(width - 28, 28)
    end
    popup.Draw()
    popup.win:SetHidden(false)
end

-- Caption + box showing the current choice; click for a list.
local function Select(page, x, y, w, label, choices, get, set, disabled)
    local box = Ctl(page, CT_CONTROL)
    Place(box, page, x, y, w, 52)
    local l = Text(box, F.cap, C.faint)
    Place(l, box, 0, 0, w, 14)
    l:SetText(zo_strupper(label))
    local field = Rect(box, C.field)
    Place(field, box, 0, 18, w, 30)
    Outline(field)
    local t = Text(field, F.label)
    Place(t, field, 10, 0, w - 34, 30)
    t:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    local caret = Text(field, F.small, C.dim, TEXT_ALIGN_CENTER)
    Place(caret, field, w - 24, 0, 20, 30)
    caret:SetText("v")

    local function IsDisabled() return disabled and disabled() end
    Clickable(field, function()
        if IsDisabled() then return end
        local labels, values = choices()
        OpenPopup(field, w, labels, values, get(), set)
    end, function() if not IsDisabled() then SetCol(field, C.fieldHi) end end,
       function() SetCol(field, C.field) end)

    OnSync(function()
        local labels, values = choices()
        local cur, text = get(), "-"
        for i, v in ipairs(values) do if v == cur then text = labels[i] end end
        t:SetText(text)
        local off = IsDisabled()
        SetCol(t, off and C.faint or C.text)
        caret:SetHidden(off)
    end)
    return 60
end

-- Caption + text box. Saves when you press Enter or click away.
local function Edit(page, x, y, w, label, get, set, disabled, maxChars)
    local box = Ctl(page, CT_CONTROL)
    Place(box, page, x, y, w, 52)
    local l = Text(box, F.cap, C.faint)
    Place(l, box, 0, 0, w, 14)
    l:SetText(zo_strupper(label))
    local field = Rect(box, C.field)
    Place(field, box, 0, 18, w, 30)
    local fieldEdge = Outline(field)
    counter = counter + 1
    local edit = Solid(WM:CreateControlFromVirtual("TamrielSplitsSet" .. counter, field, "ZO_DefaultEditForBackdrop"))
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, field, TOPLEFT, 10, 6)
    edit:SetAnchor(BOTTOMRIGHT, field, BOTTOMRIGHT, -10, -4)
    edit:SetFont(F.label)
    edit:SetMaxInputChars(maxChars or 120)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnFocusGained", function()
        SetCol(field, C.fieldHi)
        fieldEdge:SetEdgeColor(C.accent[1], C.accent[2], C.accent[3], 1)
    end)
    edit:SetHandler("OnFocusLost", function(self)
        SetCol(field, C.field)
        fieldEdge:SetEdgeColor(C.line[1], C.line[2], C.line[3], C.line[4])
        if not (disabled and disabled()) then set(self:GetText()) end
        SyncAll()
    end)
    OnSync(function()
        local off = disabled and disabled()
        if not edit:HasFocus() then edit:SetText(get() or "") end
        if edit.SetEditEnabled then edit:SetEditEnabled(not off) end
        edit:SetColor(off and C.faint[1] or C.text[1], off and C.faint[2] or C.text[2], off and C.faint[3] or C.text[3], 1)
    end)
    return 60, edit
end

-- Flat button. confirm = needs a second click within 3 seconds (for anything destructive).
local function Button(page, x, y, w, label, onClick, opts)
    opts = opts or {}
    local b = Rect(page, C.field)
    Place(b, page, x, y, w, 32)
    local edge = Outline(b)
    local t = Text(b, F.button, C.text, TEXT_ALIGN_CENTER)
    t:SetAnchorFill(b)
    local armedUntil = 0
    local function Disabled() return opts.disabled and opts.disabled() end
    local function Paint(hover)
        local off = Disabled()
        local armed = GetGameTimeMilliseconds() < armedUntil
        t:SetText(armed and "Click again to confirm" or Val(label))
        edge:SetHidden(off or opts.primary or armed)
        if off then
            SetCol(b, C.field, 0.035) SetCol(t, C.faint)
        elseif armed then
            SetCol(b, C.danger, 1) SetCol(t, C.onAccent)
        elseif opts.primary then
            SetCol(b, C.accent, hover and 0.85 or 1) SetCol(t, C.onAccent)
        else
            SetCol(b, hover and C.fieldHi or C.field) SetCol(t, opts.danger and C.danger or C.text)
        end
    end
    Clickable(b, function()
        if Disabled() then return end
        if opts.confirm and GetGameTimeMilliseconds() >= armedUntil then
            armedUntil = GetGameTimeMilliseconds() + 3000
            Paint(true)
            zo_callLater(function() Paint(false) end, 3050)
            return
        end
        armedUntil = 0
        onClick()
        SyncAll()
    end, function() Paint(true) end, function() Paint(false) end)
    OnSync(function() Paint(false) end)
    Paint(false)                       -- show the label right away, before the first sync
    -- buttons outside the pages (sidebar) survive page rebuilds, so repaint them with the frame
    if opts.keep then S.keepPaint = S.keepPaint or {} S.keepPaint[#S.keepPaint + 1] = Paint end
    return 40
end

local function Note(page, x, y, w, h, text, font, color)
    local l = Text(page, font or F.small, color or C.dim)
    Place(l, page, x, y, w, h)
    l:SetVerticalAlignment(TEXT_ALIGN_TOP)
    if type(text) == "function" then
        OnSync(function() l:SetText(text()) end)
    else
        l:SetText(text)
    end
    return l
end

-- Scrollable, clickable list of rows (the split list).
local function List(page, x, y, w, rows, items, getSel, setSel, emptyText, tagW)
    tagW = tagW or math.min(108, math.floor(w * 0.35))
    local ROW = 28
    local SB = 10                     -- scrollbar width
    local lw = w - 4 - SB             -- row width
    local box = Rect(page, C.field, 0.04)
    Place(box, page, x, y, w, rows * ROW + 4)
    Outline(box)
    box:SetMouseEnabled(true)
    local offset = 0
    local lastSel, lastCount = nil, nil
    local lines = {}

    -- Scrollbar: track + thumb. Click above/below the thumb to page.
    local track = Rect(box, C.field, 0.10)
    Place(track, box, w - SB - 1, 3, SB - 3, rows * ROW - 2)
    local thumb = Rect(track, C.accent, 0.75)

    local Draw
    local function Scroll(delta)
        offset = offset + delta
        Draw()
    end

    function Draw()
        local list = items()
        local sel = getSel()
        local maxOff = math.max(0, #list - rows)
        -- Only jump to the selection when it changes (or the list changes), so scrolling sticks.
        if sel ~= lastSel or #list ~= lastCount then
            if sel - offset > rows then offset = sel - rows end
            if sel <= offset then offset = math.max(0, sel - 1) end
            lastSel, lastCount = sel, #list
        end
        offset = zo_clamp(offset, 0, maxOff)
        for i, line in ipairs(lines) do
            local idx = offset + i
            local item = list[idx]
            line:SetHidden(item == nil)
            if item then
                line.idx = idx
                line.num:SetText(tostring(idx))
                line.text:SetText(item.label)
                line.full = item.label
                line.tag:SetText(item.tag or "")
                local on = (idx == sel)
                SetCol(line, on and C.accent or C.field, on and 0.30 or 0)
                line.bar:SetHidden(not on)
                SetCol(line.text, on and C.text or (item.dim and C.faint or C.text))
            end
        end
        if #list == 0 then
            lines[1]:SetHidden(false)
            lines[1].num:SetText("")
            lines[1].tag:SetText("")
            lines[1].text:SetText(emptyText or "No splits yet. Add one, or do a run.")
            SetCol(lines[1].text, C.faint)
            lines[1].bar:SetHidden(true)
            SetCol(lines[1], C.field, 0)
            lines[1].idx = nil
            lines[1].full = nil
        end
        -- scrollbar
        local scrollable = #list > rows
        track:SetHidden(not scrollable)
        if scrollable then
            local th = rows * ROW - 2
            local size = math.max(18, th * rows / #list)
            local pos = (th - size) * (offset / maxOff)
            thumb:ClearAnchors()
            thumb:SetAnchor(TOPLEFT, track, TOPLEFT, 0, pos)
            thumb:SetDimensions(SB - 3, size)
            track.thumbTop, track.thumbSize = pos, size
        end
    end

    local function OnWheel(_, delta) Scroll(-delta) end
    for i = 1, rows do
        local line = Rect(box, C.field, 0)
        Place(line, box, 2, 2 + (i - 1) * ROW, lw, ROW)
        line.bar = Rect(line, C.accent)
        Place(line.bar, line, 0, 4, 3, ROW - 8)
        line.num = Text(line, F.small, C.faint, TEXT_ALIGN_RIGHT)
        Place(line.num, line, 6, 0, 22, ROW)
        line.text = Text(line, F.label)
        Place(line.text, line, 36, 0, lw - 42 - tagW, ROW)
        line.text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        line.tag = Text(line, F.small, C.faint, TEXT_ALIGN_RIGHT)
        Place(line.tag, line, lw - 8 - tagW, 0, tagW, ROW)
        line.tag:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        local hit = Clickable(line, function(self)
            if self.idx then setSel(self.idx) SyncAll() end
        end, function(self)
            -- Full text on hover, for anything cut short.
            if self.idx and self.full and InformationTooltip then
                InitializeTooltip(InformationTooltip, self, RIGHT, -8, 0, LEFT)
                SetTooltipText(InformationTooltip, self.full)
            end
        end, function()
            if InformationTooltip then ClearTooltip(InformationTooltip) end
        end)
        -- The wheel goes to whatever is under the mouse, so every row passes it on.
        hit:SetHandler("OnMouseWheel", OnWheel)
        lines[i] = line
    end
    box:SetHandler("OnMouseWheel", OnWheel)
    local trackHit = Clickable(track, function()
        local _, my = GetUIMousePosition()
        local rel = my - track:GetTop()
        if rel < (track.thumbTop or 0) then Scroll(-rows) else Scroll(rows) end
    end)
    trackHit:SetHandler("OnMouseWheel", OnWheel)
    OnSync(Draw)
    return rows * ROW + 12
end

----------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------
local function Pct(v) return string.format("%d%%", v) end

-- Hex colour codes for the colour boxes: "5BDB85" <-> 0..1 values.
local function HexOf(r, g, b)
    return string.format("%02X%02X%02X", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
local function ParseHex(text)
    local h = (text or ""):gsub("^%s*#?", ""):gsub("%s+$", "")
    if not h:match("^%x%x%x%x%x%x$") then return nil end
    return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end
TS.ParseHexColor = ParseHex

local function BuildAppearance(p)
    local sv = TS.sv
    local y = 0
    y = y + Toggle(p, y, "Hide the timer", "Turns the timer window off everywhere, even in instances. Splits keep recording. The Show / hide window keybind does the same.",
        function() return sv.hidden end, function(v) sv.hidden = v TS.UI_UpdateVisibility() end)
    y = y + Toggle(p, y, "Lock window", "Unlock to drag it, resize it from the edges, or scroll over it to scale.",
        function() return sv.locked end, function(v) sv.locked = v TS.UI_Layout() end)
    y = y + Toggle(p, y, "Always show the timer", "Keep it on screen everywhere, even outside dungeons, trials and arenas.",
        function() return not sv.onlyInInstances end, function(v) sv.onlyInInstances = not v TS.UI_UpdateVisibility() end)
    y = y + Toggle(p, y, "Show stats", "Best possible, sum of best, previous segment and personal best.",
        function() return sv.showFooter end, function(v) sv.showFooter = v TS.UI_Layout() end)
    y = y + Toggle(p, y, "Show time in instance", "How long you've been inside this instance since zoning in (not the run or trial timer).",
        function() return sv.showInstanceTime end, function(v) sv.showInstanceTime = v TS.UI_InstanceTick() end)
    y = y + Toggle(p, y, "Show best segment", "Column with your fastest time ever for each segment on its own. Gain / loss compares against it.",
        function() return sv.showBestSeg ~= false end, function(v) sv.showBestSeg = v TS.UI_Layout() TS.UI_Refresh() end)
    y = y + 6
    y = y + Slider(p, y, "Scale", 50, 200, 5, function() return math.floor((sv.scale or 1) * 100 + 0.5) end,
        function(v) sv.scale = v / 100 TS.UI_Layout() end, Pct)
    y = y + Slider(p, y, "Width", 240, 640, 10, function() return sv.width or 320 end,
        function(v) sv.width = v TS.UI_Layout() end, function(v) return v .. " px" end)
    y = y + Slider(p, y, "Visible split rows", 1, 20, 1, function() return sv.rows or 8 end,
        function(v) sv.rows = v TS.UI_Layout() end)
    y = y + Slider(p, y, "Background opacity", 0, 100, 5, function() return math.floor((sv.bgAlpha or 0.9) * 100 + 0.5) end,
        function(v) sv.bgAlpha = v / 100 TS.UI_Layout() end, Pct)
    local leftW = math.floor(PAGE_W * 0.58)
    Segmented(p, 0, y, leftW, "Timer precision",
        { { label = "0.1", value = 1 }, { label = "0.01", value = 2 } },
        function() return TS.Precision() end,
        function(v) sv.precision = v TS.UI_Layout() if TS.IsRunning() then TS.UI_StartTicker() end end)
    y = y + Segmented(p, leftW + 16, y, PAGE_W - leftW - 16, "Collapse toward",
        { { label = "Top", value = "top" }, { label = "Bottom", value = "bottom" } },
        function() return sv.collapseDir or "top" end,
        function(v) sv.collapseDir = v TS.UI_SavePosition() end)

    -- Hide group (works like HideGroupNecro)
    y = y + 14
    Note(p, 0, y, PAGE_W, 16, "HIDE GROUP", F.cap, C.faint)
    y = y + 20
    y = y + Toggle(p, y, "Hide group members",
        "Members vanish after their next bar swap or loading screen. Also /hidegroup or a keybind.",
        function() return TS.HideGroup and TS.HideGroup.IsOn() end, function(v) TS.HideGroup.Set(v) end)
    Note(p, 0, y, PAGE_W, 36, "Necromancers with Siphon or Tether slotted see the group again when combat starts (to use corpses), until the next loading screen.", F.small, C.faint)
    y = y + 42
    local half = math.floor((PAGE_W - 16) / 2)
    Segmented(p, 0, y, half, "Group nameplates while hidden",
        { { label = "Hide", value = "never" }, { label = "Always show", value = "always" }, { label = "Don't change", value = "keep" } },
        function() return sv.hgPlates or "never" end, function(v) sv.hgPlates = v TS.HideGroup.RefreshPlates() end)
    y = y + Segmented(p, half + 16, y, PAGE_W - half - 16, "Group health bars while hidden",
        { { label = "Hide", value = "never" }, { label = "Always show", value = "always" }, { label = "Don't change", value = "keep" } },
        function() return sv.hgBars or "never" end, function(v) sv.hgBars = v TS.HideGroup.RefreshPlates() end)


    y = y + 10
    -- Colours of the timer window: click a swatch for the game's colour picker, or type a hex code.
    local cap = Text(p, F.cap, C.faint)
    Place(cap, p, 0, y, PAGE_W, 14)
    cap:SetText("COLOURS  |c" .. HexOfC(C.faint) .. "(click a swatch, or type a hex code like 5BDB85)|r")
    y = y + 18
    local resetW, gap = 84, 8
    local n = #TS.COLOR_KEYS
    local tw = math.floor((PAGE_W - resetW - gap * n) / n)
    for i, info in ipairs(TS.COLOR_KEYS) do
        local key = info.key
        local x = (i - 1) * (tw + gap)
        local sw = Rect(p, C.field)
        Place(sw, p, x, y, tw, 26)
        Outline(sw)
        Clickable(sw, function()
            if not (COLOR_PICKER and COLOR_PICKER.Show) then return end
            local r, g, b = TS.GetColor(key)
            COLOR_PICKER:Show(function(nr, ng, nb) TS.SetColor(key, nr, ng, nb) SyncAll() end, r, g, b, 1, info.label)
        end)
        OnSync(function() local r, g, b = TS.GetColor(key) sw:SetColor(r, g, b, 1) end)
        Edit(p, x, y + 32, tw, info.short or info.label, function() return HexOf(TS.GetColor(key)) end,
            function(v) local r, g, b = ParseHex(v) if r then TS.SetColor(key, r, g, b) end end, nil, 7)
    end
    Button(p, PAGE_W - resetW, y - 3, resetW, "Reset", function() TS.ResetColors() end,
        { confirm = true, disabled = function() return TS.sv.colors == nil end })
end

local function BuildTiming(p)
    local sv = TS.sv
    local y = 0
    Note(p, 0, y, PAGE_W, 16, "WHEN THE TIMER STARTS", F.cap, C.faint)
    Note(p, 0, y + 18, PAGE_W, 40, "Veteran trials: when the game's own trial timer starts.\nNormal trials, dungeons, arenas and custom instances: on your first fight.", F.small, C.dim)
    y = y + 66
    y = y + Toggle(p, y, "Split automatically", "Turn off to split only with your keybind.",
        function() return sv.autoSplit end, function(v) sv.autoSplit = v end)
    y = y + Toggle(p, y, "Chat messages", "Finish times, new personal bests and notices in chat.",
        function() return sv.chatMessages end, function(v) sv.chatMessages = v end)
    y = y + Toggle(p, y, "Share instance time with group",
        function()
            local g = TS.GroupSync
            if g and g.Available() then return "Everyone with Tamriel Splits uses the earliest entry time, so the instance clock counts from the first person in." end
            if g and g.error then return "|cF26666Group sharing couldn't start: " .. g.error .. "|r" end
            return "|cFFCC42Needs the LibGroupBroadcast library (install it with Minion).|r"
        end,
        function() return TS.sv.shareInstanceTime ~= false end,
        function(v) TS.sv.shareInstanceTime = v if v and TS.GroupSync then TS.GroupSync.Broadcast() end end)
    y = y + Toggle(p, y, "Ask before saving a new personal best", "Lets you discard a PB if a split misfired or the run doesn't count.",
        function() return sv.confirmPB end, function(v) sv.confirmPB = v end)

    y = y + 10
    local box = Rect(p, C.field, 0.05)
    Place(box, p, 0, y, PAGE_W, 112)
    Outline(box)
    Note(box, 14, 12, PAGE_W - 28, 20, "KEYBINDS", F.cap, C.faint)
    Note(box, 14, 32, PAGE_W - 28, 74,
        "Start / Split, Undo, Skip, Reset, Show / hide window, Share last run, Open settings\n" ..
        "and Hide / show group members\n" ..
        "are in Controls > Keybindings > Tamriel Splits.\n" ..
        "Chat: /splits  or  /splitsettings", F.small, C.dim)
end

-- Panels that cover the Splits page (New instance, Export, Import).
local overlays = {}
local function CloseOverlays()
    for _, f in pairs(overlays) do f:SetHidden(true) end
end

local function MakeOverlay(p, id)
    counter = counter + 1
    local win = Solid(WM:CreateTopLevelWindow("TamrielSplitsOverlay" .. counter))
    win:SetDrawTier(DT_HIGH)
    win:SetHidden(true)
    win:SetAnchor(TOPLEFT, p.frame or p, TOPLEFT, -8, -8)   -- over the page, not moving with its scroll
    win:SetDimensions(PAGE_W + 30, PAGE_H + 8)
    local bg = Rect(win, C.bg, 0.99)
    bg:SetAnchorFill(win)
    Outline(bg, C.accent, 0.6)
    Clickable(bg, function() end)   -- swallow clicks so the page behind can't be used
    local _, form = Scrollable(win, 8, 4, PAGE_W, PAGE_H)
    form.SetHidden = function(_, hidden) win:SetHidden(hidden) end   -- "close" hides the whole overlay
    bg.scrollWheel = form.scrollWheel
    overlays[id] = win
    win.content = form
    return form
end

-- "New instance" form: shown over the Splits page.
local draft = { name = "", category = "other", vet = false }
local newForm
local BuildNewInstanceForm
function BuildNewInstanceForm(p)
    local E = TS.Editor
    local form = MakeOverlay(p, "new")
    newForm = form

    local W = math.min(PAGE_W - 40, 520)
    local x, y = 24, 20
    Note(form, x, y, W, 28, "New instance", F.title, C.text)
    y = y + 36
    Note(form, x, y, W, 40, "For any place without built-in splits: new dungeons, delves, public dungeons, overland routes. The name must match the zone name exactly, so standing in it and using \"Use where I am\" is easiest.", F.small, C.dim)
    y = y + 54
    y = y + Edit(form, x, y, W, "Name", function() return draft.name end, function(v) draft.name = zo_strtrim(v or "") end)
    Button(form, x, y - 6, 200, "Use where I am", function()
        if TS.zone then
            draft.name = TS.zone.name
            draft.vet = TS.zone.vet and true or false
            draft.category = TS.GuessCategoryHere()
        end
    end)
    Note(form, x + 212, y, W - 212, 30, function()
        return TS.zone and ("You're in: |cFFFFFF" .. TS.zone.name .. "|r" .. (TS.zone.vet and " (Veteran)" or "")) or ""
    end, F.small, C.dim)
    y = y + 44
    local cats = {}
    for i, c in ipairs(E.CATEGORIES) do cats[i] = { label = c.label, value = c.id } end
    y = y + Segmented(form, x, y, W, "Type", cats, function() return draft.category end, function(v) draft.category = v end)
    y = y + Segmented(form, x, y, W, "Difficulty", { { label = "Normal", value = false }, { label = "Veteran", value = true } },
        function() return draft.vet end, function(v) draft.vet = v end)
    Note(form, x, y - 8, W, 20, "Places without difficulty settings (delves, overland) use Normal.", F.small, C.faint)
    y = y + 24
    Button(form, x, y, 160, "Create", function()
        if E.CreateInstance(draft.name, draft.category, draft.vet) then
            form:SetHidden(true)
            S.Show("splits")
        end
    end, { primary = true, disabled = function() return draft.name == "" end })
    Button(form, x + 172, y, 120, "Cancel", function() form:SetHidden(true) end)
end

local function CloseNewInstance()
    CloseOverlays()
end

-- Export: the share code in a text box, selected and ready for Ctrl+C.
local exportEdit
local function BuildExportForm(p)
    local E = TS.Editor
    local form = MakeOverlay(p, "export")
    local W = PAGE_W - 40
    local x, y = 24, 20
    Note(form, x, y, W, 28, function()
        return "Export splits  |c" .. HexOfC(C.faint) .. "" .. (E.name or "") .. (E.vet and " (Veteran)" or " (Normal)") .. "|r"
    end, F.title, C.text)
    y = y + 36
    Note(form, x, y, W, 40, "This code contains the split names and what ends each split. None of your times are included. Click the box and press Ctrl+A, then Ctrl+C to copy it.", F.small, C.dim)
    y = y + 50
    local h, edit = Edit(form, x, y, W, "Share code", function() return E.ExportCode() end, function() end, nil, 8000)
    exportEdit = edit
    y = y + h + 4
    Button(form, x, y, 160, "Select code", function()
        exportEdit:TakeFocus()
        exportEdit:SelectAll()
    end, { primary = true })
    Button(form, x + 172, y, 120, "Close", function() form:SetHidden(true) end)
end

-- Conditions: several triggers for one split (all of them, or any one).
local function BuildCondsForm(p)
    local E = TS.Editor
    local form = MakeOverlay(p, "conds")
    local W = PAGE_W - 40
    local x, y = 24, 20
    Note(form, x, y, W, 28, function() return "Conditions  |c" .. HexOfC(C.faint) .. "" .. (E.Route()[E.row] or "") .. "|r" end, F.title, C.text)
    y = y + 36
    Note(form, x, y, W, 36, "Add several things that end this split. Boss conditions count wherever you are in the run; the others count while this is the current split.", F.small, C.dim)
    y = y + 44
    y = y + Segmented(form, x, y, math.min(W, 420), "The split fills when",
        { { label = "All of these happen", value = "all" }, { label = "Any one happens", value = "any" } },
        function() return E.GetMode() end, function(v) E.SetMode(v) end)
    local types = {}
    for i, t in ipairs(TS.TRIGGER_TYPES) do types[i] = t end
    local typeW = 210
    local xW = 40
    local hereW = 70
    local textW = W - typeW - xW - hereW - 24
    for ci = 1, E.MAX_CONDS do
        local row = Ctl(form, CT_CONTROL)
        Place(row, form, x, y, W, 60)
        Select(row, 0, 0, typeW, (ci == 1) and "Ends when (1)" or ("Condition " .. ci),
            function()
                local l, v = {}, {}
                for i, t in ipairs(types) do l[i], v[i] = t.label, t.id end
                return l, v
            end,
            function() return E.CondKind(ci) end, function(v) E.SetCondKind(ci, v) end)
        Edit(row, typeW + 8, 0, textW, "Trigger text", function() return E.CondText(ci) end,
            function(v) E.SetCondText(ci, v) end)
        Button(row, typeW + 8 + textW + 8, 18, hereW, "Line...", function() S.OpenSpot(ci, "conds") end,
            { disabled = function() return E.CondKind(ci) ~= "spot" end })
        if ci > 1 then
            Button(row, W - xW, 18, xW, "X", function() E.RemoveCond(ci) end, { danger = true })
        end
        OnSync(function() row:SetHidden(ci > #E.Conds()) end)
        y = y + 60
    end
    Button(form, x, y + 4, 180, "+ Add condition", function() E.AddCond() end,
        { disabled = function() return #E.Conds() >= E.MAX_CONDS end })
    Button(form, x + 192, y + 4, 120, "Done", function() form:SetHidden(true) end, { primary = true })
end

-- Line setup: both ends captured by standing in place.
local function BuildSpotForm(p)
    local E = TS.Editor
    local form = MakeOverlay(p, "spot")
    local W = math.min(PAGE_W - 40, 520)
    local x, y = 24, 20
    Note(form, x, y, W, 28, function() return "Line setup  |c" .. HexOfC(C.faint) .. "" .. (E.Route()[E.row] or "") .. "|r" end, F.title, C.text)
    y = y + 36
    y = y + Segmented(form, x, y, W, "Who counts",
        { { label = "Only me", value = false }, { label = "Anyone in group", value = true } },
        function() return E.SpotGroup(E.spotCi) end, function(v) E.SetSpotGroup(E.spotCi, v) end)

    local half = (W - 8) / 2
    Note(form, x, y, W, 36, "Stand at each end of the line (e.g. both sides of a doorway). The split fills when you cross it, either way.", F.small, C.dim)
    Button(form, x, y + 40, half, "Set point A here", function() E.SetSpotPoint(E.spotCi, 1) end, { primary = true })
    Button(form, x + half + 8, y + 40, half, "Set point B here", function() E.SetSpotPoint(E.spotCi, 2) end, { primary = true })
    y = y + 84
    -- fine-tune an end after placing it (1 m per click)
    y = y + Segmented(form, x, y, W, "Adjust point (1 m per click)",
        { { label = "Point A", value = 1 }, { label = "Point B", value = 2 } },
        function() return E.nudgePoint end, function(v) E.nudgePoint = v end)
    local q = (W - 24) / 4
    local function noPoint()
        local sp = E.Spot(E.spotCi)
        return not (sp and ((E.nudgePoint == 2) and sp.p2 or sp.p1))
    end
    local function noLine() local sp = E.Spot(E.spotCi) return not (sp and sp.complete) end
    Button(form, x, y, q, "Toward me", function() E.NudgeSpot(E.spotCi, nil, "toward") end, { disabled = noPoint })
    Button(form, x + (q + 8), y, q, "Away from me", function() E.NudgeSpot(E.spotCi, nil, "away") end, { disabled = noPoint })
    Button(form, x + (q + 8) * 2, y, q, "Longer", function() E.NudgeSpot(E.spotCi, nil, "longer") end, { disabled = noLine })
    Button(form, x + (q + 8) * 3, y, q, "Shorter", function() E.NudgeSpot(E.spotCi, nil, "shorter") end, { disabled = noLine })
    y = y + 40
    Note(form, x, y, W, 20, "Turn on Show on ground to watch the point move.", F.small, C.faint)
    y = y + 30

    local status = Rect(form, C.field, 0.05)
    Place(status, form, x, y, W, 40)
    Outline(status)
    Note(status, 12, 10, W - 24, 22, function() return E.SpotStatus(E.spotCi) end, F.label, C.text)
    y = y + 52
    Note(form, x, y, W, 20, "Pin the settings window to watch this update while you move.", F.small, C.faint)
    y = y + 28
    Button(form, x + 132, y, 200, function()
        return (TS.SpotViz and TS.SpotViz.IsShown()) and "Hide from ground" or "Show on ground"
    end, function()
        local V = TS.SpotViz
        if not V then return end
        if V.IsShown() then V.Hide() else V.Show(E.SpotGetter(E.spotCi)) end
    end, { disabled = function() return not (TS.SpotViz and TS.SpotViz.Available()) end })
    Button(form, x, y, 120, "Done", function()
        form:SetHidden(true)
        if S.spotReturn then S.OpenOverlay(S.spotReturn) end
    end, { primary = true })
end

-- Import: paste a code, preview it, pick difficulty, import.
local importDraft = { code = "", apply = "code" }
local function ImportTargets(parsed)
    if importDraft.apply == "both" then return { false, true } end
    if importDraft.apply == "n" then return { false } end
    if importDraft.apply == "v" then return { true } end
    return { parsed.vet }
end

local function BuildImportForm(p)
    local E = TS.Editor
    local form = MakeOverlay(p, "import")
    local W = PAGE_W - 40
    local x, y = 24, 20
    Note(form, x, y, W, 28, "Import splits", F.title, C.text)
    y = y + 36
    Note(form, x, y, W, 40, "Paste a share code (Ctrl+V), then press Enter or click outside the box to preview it. Importing replaces that instance's split list; your PB times are kept.", F.small, C.dim)
    y = y + 50
    y = y + Edit(form, x, y, W, "Share code", function() return importDraft.code end,
        function(v) importDraft.code = v or "" end, nil, 8000)
    Note(form, x, y - 6, W, 64, function()
        local parsed, err = E.ParseCode(importDraft.code)
        if not parsed then return "|c" .. HexOfC(C.faint) .. "" .. err .. "|r" end
        local names = {}
        for i, r in ipairs(parsed.rows) do if i <= 6 then names[#names + 1] = r.label end end
        local more = (#parsed.rows > 6) and string.format(" (+%d more)", #parsed.rows - 6) or ""
        return string.format("|cFFFFFF%s|r  ·  %d splits\n%s%s", parsed.name, #parsed.rows, table.concat(names, ", "), more)
    end, F.small, C.dim)
    y = y + 62
    y = y + Segmented(form, x, y, W, "Apply to",
        { { label = "Difficulty in the code", value = "code" }, { label = "Normal", value = "n" },
          { label = "Veteran", value = "v" }, { label = "Both", value = "both" } },
        function() return importDraft.apply end, function(v) importDraft.apply = v end)
    Button(form, x, y, 160, "Import", function()
        local parsed = E.ParseCode(importDraft.code)
        if parsed and E.ImportCode(parsed, ImportTargets(parsed)) then
            form:SetHidden(true)
            S.Show("splits")
        end
    end, { primary = true, disabled = function()
        local parsed = E.ParseCode(importDraft.code)
        return not parsed or E.ImportBlocked(parsed, ImportTargets(parsed))
    end })
    Button(form, x + 172, y, 120, "Cancel", function() form:SetHidden(true) end)
    Note(form, x + 306, y + 6, W - 306, 24, function()
        local parsed = E.ParseCode(importDraft.code)
        if parsed and E.ImportBlocked(parsed, ImportTargets(parsed)) then
            return "|cF26666Finish or reset your run there first.|r"
        end
        return ""
    end, F.small, C.dim)
end

local function BuildSplits(p)
    local E = TS.Editor
    local LEFT_W = zo_clamp(math.floor(PAGE_W * 0.45), 250, 460)
    local RX = LEFT_W + 24
    local RW = PAGE_W - RX
    local y = 0

    -- Left column: what to edit + the split list
    local cats = {}
    for i, c in ipairs(E.CATEGORIES) do cats[i] = { label = c.label, value = c.id } end
    y = y + Segmented(p, 0, y, LEFT_W, nil, cats, function() return E.category end, function(v) E.SetCategory(v) end)
    y = y + Select(p, 0, y, LEFT_W, "Instance",
        function()
            local l = E.ZoneChoices()
            if #l == 0 then return { "None yet. Use New instance." }, { false } end
            return l, l
        end,
        function() return E.name or false end, function(v) if v then E.name = v E.row = 1 end end)
    do
        local half = (LEFT_W - 6) / 2
        Button(p, 0, y - 6, half, "+  New instance", function() S.OpenNewInstance() end)
        Button(p, half + 6, y - 6, half, "Delete instance", function() E.DeleteInstance() end,
            { danger = true, confirm = true, disabled = function() return not E.IsCustom() end })
        y = y + 36
    end
    y = y + Segmented(p, 0, y, LEFT_W, nil,
        { { label = "Normal", value = false }, { label = "Veteran", value = true } },
        function() return E.vet end, function(v) E.vet = v E.row = 1 end)
    local listRows = zo_clamp(math.floor((PAGE_H - y - 12 - 80) / 28), 4, 24)
    y = y + List(p, 0, y, LEFT_W, listRows,
        function()
            local d = E.Data(false)
            local out = {}
            for i, label in ipairs(E.Route()) do
                local kind = TS.RowType(d, i)
                local t = TS.TRIGGER_BY_ID[kind]
                local tag = (kind ~= "boss" and kind ~= "trial" and t) and t.label or ""
                local extra = d.extraConds and d.extraConds[i]
                if extra and #extra > 0 then
                    local mode = (d.condMode and d.condMode[i] == "any") and "any" or "all"
                    tag = (tag ~= "" and (tag .. " ") or "") .. string.format("+%d %s", #extra, mode)
                end
                out[i] = { label = label, tag = tag }
            end
            return out
        end,
        function() return E.row end, function(v) E.row = v end)

    local half = (LEFT_W - 6) / 2
    Button(p, 0, y, half, "Move up", function() E.MoveUp() end,
        { disabled = function() return not E.CanEditRow() or E.row <= 1 end })
    Button(p, half + 6, y, half, "Move down", function() E.MoveDown() end,
        { disabled = function()
            local r = E.Route()
            return not E.CanEditRow() or not r[E.row + 1] or r[E.row + 1] == TS.TRIAL_END_LABEL
        end })
    y = y + 38
    Button(p, 0, y, half, "Add split below", function() E.AddBelow() end,
        { primary = true, disabled = function() return E.name == nil end })
    Button(p, half + 6, y, half, "Delete split", function() E.Delete() end,
        { danger = true, confirm = true, disabled = function() return not E.CanEditRow() end })

    -- Right column: the selected split
    local ry = 0
    Note(p, RX, ry, RW, 18, "SELECTED SPLIT", F.cap, C.faint)
    ry = ry + 22
    ry = ry + Edit(p, RX, ry, RW, "Name", function() return E.Route()[E.row] or "" end,
        function(v) E.Rename(v) end, function() return not E.CanEditRow() end)
    local types = {}
    for i, t in ipairs(TS.TRIGGER_TYPES) do types[i] = t end
    local condW = 118
    Button(p, RX + RW - condW, ry + 18, condW, function()
        local n = #E.Conds()
        if n <= 1 then return "+ Conditions" end
        return string.format("%d conditions", n)
    end, function() S.OpenOverlay("conds") end, { disabled = function() return not E.CanEditRow() end })
    ry = ry + Select(p, RX, ry, RW - condW - 6, "Ends when",
        function()
            local l, v = {}, {}
            for i, t in ipairs(types) do l[i], v[i] = t.label, t.id end
            return l, v
        end,
        function() return E.GetType() end, function(v) E.SetType(v) end,
        function() return not E.CanEditRow() end)
    ry = ry + Edit(p, RX, ry, RW, "Trigger text", function() return E.GetTriggers() end,
        function(v) E.SetTriggers(v) end, function() return not E.CanEditRow() end)
    Note(p, RX, ry - 6, RW, 36, function()
        if TS.IsRunning() and TS.run.zoneKey == E.Key() then
            return "|cFFCC42A run is in progress here: adding, deleting or moving splits will reset it.|r"
        end
        if E.Route()[E.row] == TS.TRIAL_END_LABEL then return "Filled when the game completes the trial. This split stays last." end
        if E.GetType() == "spot" then return E.SpotStatus(1) end
        return E.TypeHint()
    end)
    do
        local box = Ctl(p, CT_CONTROL)
        Place(box, p, RX, ry - 4, RW, 32)
        Button(box, RW - 140, 0, 140, "Set up line", function() S.OpenSpot(1) end,
            { primary = true, disabled = function() return not E.CanEditRow() end })
        OnSync(function() box:SetHidden(E.GetType() ~= "spot") end)
    end
    ry = ry + 38

    -- Remembered here: everything seen in this instance, ready to turn into splits
    local kinds = {}
    for i, k in ipairs(E.MEMORY_KINDS) do kinds[i] = { label = k.label, value = k.id } end
    ry = ry + Segmented(p, RX, ry, RW, "Remembered here", kinds,
        function() return E.memKind end, function(v) E.memKind = v E.memRow = 1 end)
    local memRows = zo_clamp(math.floor((PAGE_H - ry - 40 - 80 - 12 - 40) / 28), 3, 14)
    ry = ry + List(p, RX, ry, RW, memRows,
        function()
            local out = {}
            for i, e in ipairs(E.MemoryItems()) do
                local label = e.text
                if E.memKind == "say" and e.tag then label = e.tag .. ": " .. e.text end
                out[i] = { label = label, tag = (e.tag == "boss") and "boss" or "" }
            end
            return out
        end,
        function() return E.memRow end, function(v) E.memRow = v end,
        "Nothing remembered yet.", 40)
    local detail = Note(p, RX, ry - 8, RW, 38, function()
        local e = E.SelectedMemory()
        if not e then return "|c" .. HexOfC(C.faint) .. "Play this instance: areas, enemies, NPC lines and quest updates collect here.|r" end
        local text = e.text
        if E.memKind == "say" and e.tag then text = e.tag .. ": " .. text end
        return text
    end, F.small, C.text)
    detail:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    ry = ry + 36
    local mhalf = (RW - 6) / 2
    Button(p, RX, ry - 4, mhalf, "Use as trigger", function() E.UseMemory() end,
        { disabled = function() return not E.CanUseMemory() end })
    Button(p, RX + mhalf + 6, ry - 4, mhalf, "Add as split", function() E.AddFromMemory() end,
        { primary = true, disabled = function() return not E.CanAddMemory() end })
    ry = ry + 40

    local rhalf = (RW - 6) / 2
    Button(p, RX, ry, rhalf, "Export splits", function() S.OpenOverlay("export") end,
        { disabled = function() return E.name == nil or #E.Route() == 0 end })
    Button(p, RX + rhalf + 6, ry, rhalf, "Import splits", function() S.OpenOverlay("import") end)
    ry = ry + 40
    Button(p, RX, ry, RW, "Restore built-in splits", function() E.RestoreDefault() end,
        { confirm = true, disabled = function() return not E.HasPreset() end })

    BuildNewInstanceForm(p)
    BuildExportForm(p)
    BuildImportForm(p)
    BuildCondsForm(p)
    BuildSpotForm(p)
end

local function BuildRecords(p)
    local E = TS.Editor
    local y = 0
    Note(p, 0, y, PAGE_W, 40, "Records follow the dungeon / trial chosen on the Splits page (or wherever you are standing when you open settings).", F.small, C.dim)
    y = y + 46

    local card = Rect(p, C.field, 0.05)
    Place(card, p, 0, y, PAGE_W, 150)
    Outline(card)
    local title = Note(card, 16, 14, PAGE_W - 32, 24, function()
        if not E.name then return "-" end
        return E.name .. (E.vet and ("  |c" .. HexOfC(C.accent) .. "Veteran|r") or ("  |c" .. HexOfC(C.faint) .. "Normal|r"))
    end, F.title, C.text)
    local stats = {
        { "PERSONAL BEST", function(d) return d.pb and d.pb.total end, C.gold },
        { "SUM OF BEST",   function(d)
            local sum, n = 0, #d.route
            if n == 0 then return nil end
            for i = 1, n do if not (d.best and d.best[i]) then return nil end sum = sum + d.best[i] end
            return sum
        end, C.text },
        { "SPLITS",        function(d) return nil, tostring(#d.route) end, C.text },
    }
    local colW = (PAGE_W - 32) / #stats
    for i, s in ipairs(stats) do
        Note(card, 16 + (i - 1) * colW, 64, colW, 16, s[1], F.cap, C.faint)
        Note(card, 16 + (i - 1) * colW, 84, colW, 40, function()
            local d = E.Data(false)
            if not d then return "-" end
            local ms, txt = s[2](d)
            return txt or TS.FormatTime(ms)
        end, F.title, s[3])
    end
    y = y + 166

    Button(p, 0, y, 260, "Clear records for this dungeon", function() E.ClearRecords() end,
        { danger = true, confirm = true, disabled = function() return not E.Key() or not TS.sv.zones[E.Key()] end })
    Note(p, 274, y + 2, PAGE_W - 274, 32, "Deletes the PB and best segments for this difficulty. Your custom splits are kept.", F.small, C.dim)
    y = y + 48
    Button(p, 0, y, 260, "Reset the run in progress", function() TS.ResetRun() end,
        { disabled = function() return not TS.IsRunning() end })
    y = y + 48
    Button(p, 0, y, 260, "Forget remembered areas and enemies", function() E.ForgetMemory() end,
        { danger = true, confirm = true, disabled = function() return not (E.name and TS.MemoryFor(E.name, false)) end })
    Note(p, 274, y + 2, PAGE_W - 274, 32, "Clears the Remembered here list for this instance. It fills up again as you play.", F.small, C.dim)
end

local scoreSel = 1
local function BuildScores(p)
    local y = 0
    Note(p, 0, y, PAGE_W, 36, "Your 10 most recent veteran trial scores, from all profiles. Select one and press Show on screen to see the end-of-trial score again.", F.small, C.dim)
    y = y + 44
    local LW = math.min(380, math.floor(PAGE_W * 0.58))
    local function Entries() return TS.sv.recentScores or {} end
    List(p, 0, y, LW, 10,
        function()
            local out = {}
            for i, e in ipairs(Entries()) do
                out[i] = { label = e.name .. (e.vet and "" or " (Normal)"), tag = ZO_CommaDelimitNumber(e.score or 0) }
            end
            return out
        end,
        function() return scoreSel end, function(v) scoreSel = v end,
        "No trial scores yet. Finish a veteran trial and it shows up here.", 90)

    local RX = LW + 24
    local RW = PAGE_W - RX
    local function Sel() return Entries()[scoreSel] end
    Note(p, RX, y, RW, 28, function() local e = Sel() return e and e.name or "-" end, F.title, C.text)
    local fields = {
        { "SCORE",    function(e) return ZO_CommaDelimitNumber(e.score or 0) end, C.gold },
        { "TIME",     function(e) return TS.ClockText(e.time) end, C.text },
        { "VITALITY", function(e) return TS.ScoreVitalityText(e) end, C.text },
        { "DATE",     function(e)
            if GetDateStringFromTimestamp then return GetDateStringFromTimestamp(e.date) end
            return "-"
        end, C.dim },
        { "PROFILE",  function(e) return e.profile or "-" end, C.dim },
    }
    local fy = y + 40
    for _, f in ipairs(fields) do
        Note(p, RX, fy, RW, 14, f[1], F.cap, C.faint)
        Note(p, RX, fy + 15, RW, 24, function()
            local e = Sel()
            return e and f[2](e) or "-"
        end, F.label, f[3])
        fy = fy + 46
    end
    Button(p, RX, fy + 4, RW, "Show on screen", function()
        local e = Sel()
        if not e then return end
        -- The announcement plays on the normal game view, so close settings first (unless pinned).
        if not S.pinned then TS.CloseSettings() end
        zo_callLater(function() TS.ShowScore(e) end, 250)
    end, { primary = true, disabled = function() return Sel() == nil end })
end

local profSel = nil
local function BuildProfiles(p)
    local y = 0
    Note(p, 0, y, PAGE_W, 40, "Each profile has its own splits, personal bests, best segments and run history, for example one per group. Your settings and the remembered areas and enemies are shared by all profiles.", F.small, C.dim)
    y = y + 50
    local LW = math.min(320, math.floor(PAGE_W * 0.5))
    local function Selected()
        local names = TS.ProfileNames()
        for _, n in ipairs(names) do if n == profSel then return n end end
        profSel = TS.ActiveProfile()
        return profSel
    end
    local function SelIndex()
        local cur = Selected()
        for i, n in ipairs(TS.ProfileNames()) do if n == cur then return i end end
        return 1
    end
    local rows = zo_clamp(math.floor((PAGE_H - y - 20) / 28), 4, 14)
    List(p, 0, y, LW, rows,
        function()
            local out = {}
            for i, n in ipairs(TS.ProfileNames()) do
                out[i] = { label = n, tag = (n == TS.ActiveProfile()) and "active" or "" }
            end
            return out
        end,
        SelIndex, function(i) profSel = TS.ProfileNames()[i] end, nil, 60)

    local RX = LW + 24
    local RW = PAGE_W - RX
    local ry = y
    Note(p, RX, ry, RW, 30, function()
        local n = Selected()
        return n .. ((n == TS.ActiveProfile()) and ("  |c" .. HexOfC(C.accent) .. "(active)|r") or "")
    end, F.title, C.text)
    ry = ry + 40
    Button(p, RX, ry, RW, "Switch to this profile", function() TS.SwitchProfile(Selected()) end,
        { primary = true, disabled = function() return Selected() == TS.ActiveProfile() end })
    ry = ry + 48
    ry = ry + Edit(p, RX, ry, RW, "Rename", function() return Selected() end,
        function(v)
            local old = Selected()
            if TS.RenameProfile(old, v) then profSel = zo_strtrim(v) end
        end)
    local half = (RW - 6) / 2
    Button(p, RX, ry, half, "New profile", function()
        local i, name = 1, nil
        repeat i = i + 1 name = "Profile " .. i until TS.ValidProfileName(name)
        profSel = TS.CreateProfile(name)
    end)
    Button(p, RX + half + 6, ry, half, "Duplicate", function()
        local base = Selected() .. " copy"
        local name, i = base, 1
        while not TS.ValidProfileName(name) do i = i + 1 name = base .. " " .. i end
        profSel = TS.CreateProfile(name, Selected())
    end)
    ry = ry + 40
    Note(p, RX, ry, RW, 36, "New starts with the built-in splits only. Duplicate copies the selected profile's splits and triggers, without any times.", F.small, C.dim)
    ry = ry + 44
    Button(p, RX, ry, RW, "Delete profile", function()
        local n = Selected()
        if TS.DeleteProfile(n) then profSel = TS.ActiveProfile() end
    end, { danger = true, confirm = true, disabled = function()
        return Selected() == TS.ActiveProfile() or #TS.ProfileNames() <= 1
    end })
    Note(p, RX, ry + 38, RW, 20, function()
        if Selected() == TS.ActiveProfile() then return "Switch to another profile to delete this one." end
        return ""
    end, F.small, C.faint)
end

----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------
-- Developer tab: only added for accounts in TS.DEV_ACCOUNTS.
local function BuildDeveloper(p)
    local y = 0
    Note(p, 0, y, PAGE_W, 36, "Only visible to developer accounts. Everything the addon decides during a run is logged here, newest first.", F.small, C.dim)
    y = y + 42

    -- Debug log: every debug message (combat, boss bars, health 0, deaths, wipes, splits, loads)
    Note(p, 0, y, PAGE_W, 22, "Debug log", F.title, C.text)
    y = y + 28
    y = y + Toggle(p, y, "Also show debug messages in chat", "Same as /splits debug. The log below fills either way.",
        function() return TS.debug == true end, function(v) TS.debug = v end)
    local logH = 260
    local field = Rect(p, C.field, 0.05)
    Place(field, p, 0, y, PAGE_W, logH)
    Outline(field)
    counter = counter + 1
    local edit = Solid(WM:CreateControlFromVirtual("TamrielSplitsDebugLog" .. counter, field, "ZO_DefaultEditMultiLineForBackdrop"))
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, field, TOPLEFT, 10, 8)
    edit:SetAnchor(BOTTOMRIGHT, field, BOTTOMRIGHT, -10, -8)
    edit:SetFont(F.small)
    edit:SetMaxInputChars(60000)
    local function LogText()
        local log = TS.sv.debugLog or {}
        if #log == 0 then return "Nothing logged yet. Do a pull or a run." end
        local lines = {}
        for k = #log, 1, -1 do lines[#lines + 1] = log[k] end      -- newest first
        return table.concat(lines, "\n")
    end
    local shown = ""
    local function Fill() shown = LogText() edit:SetText(shown) end
    -- read-only: you can select and copy (Ctrl+C), but typing is undone
    edit:SetHandler("OnTextChanged", function(self) if self:GetText() ~= shown then self:SetText(shown) end end)
    edit:SetHandler("OnMouseWheel", function(self, delta)
        if self.GetTopLineIndex and self.SetTopLineIndex then
            self:SetTopLineIndex(math.max(1, self:GetTopLineIndex() - delta * 3))
        end
    end)
    OnSync(Fill)
    Fill()
    TS.OnDebugLog = function() if not edit:IsHidden() then Fill() end end
    y = y + logH + 8
    local bw = math.floor((PAGE_W - 16) / 3)
    Button(p, 0, y, bw, "Select all (then Ctrl+C)", function() edit:TakeFocus() edit:SelectAll() end)
    Button(p, bw + 8, y, bw, "Refresh", function() Fill() end)
    Button(p, (bw + 8) * 2, y, bw, "Clear debug log", function() TS.sv.debugLog = {} Fill() end,
        { disabled = function() return #(TS.sv.debugLog or {}) == 0 end })
    y = y + 50

    -- What made each split fill, newest first
    Note(p, 0, y, PAGE_W, 22, "Why splits ended", F.title, C.text)
    y = y + 28
    local devSel = 1
    local function Log() return TS.sv.devLog or {} end
    y = y + List(p, 0, y, PAGE_W, 6,
        function()
            local out = {}
            for k, e in ipairs(Log()) do
                out[k] = { label = string.format("%s  |c" .. HexOfC(C.faint) .. "(split %d, %s)|r", e.name or "?", e.row or 0, e.zone or "?"),
                           tag = TS.FormatTime(e.t) }
            end
            return out
        end,
        function() return devSel end, function(k) devSel = k end, "No splits logged yet. Do a run.")
    y = y + 6
    local detail = Rect(p, C.field, 0.05)
    Place(detail, p, 0, y, PAGE_W, 96)
    Outline(detail)
    Note(detail, 12, 8, PAGE_W - 24, 82, function()
        local e = Log()[devSel]
        if not e then return "Select a split to see what filled it." end
        return e.why or ""
    end, F.small, C.text)
    y = y + 104
    Button(p, 0, y, 160, "Clear split log", function() TS.sv.devLog = {} devSel = 1 end, { disabled = function() return #Log() == 0 end })
    y = y + 56

    -- Resets
    Note(p, 0, y, PAGE_W, 22, "Reset", F.title, C.text)
    y = y + 28
    Note(p, 0, y, PAGE_W, 20, "Both buttons reload the UI right away. Click twice to confirm.", F.small, C.dim)
    y = y + 26
    local w = math.min(320, PAGE_W)
    Button(p, 0, y, w, "Reset all settings to defaults", function() TS.DevResetSettings() end, { danger = true, confirm = true })
    Note(p, 0, y + 38, PAGE_W, 36, "Settings and window position only. Splits, personal bests, profiles and scores stay.", F.small, C.faint)
    y = y + 84
    Button(p, 0, y, w, "Wipe everything (fresh install)", function() TS.DevWipeAll() end, { danger = true, confirm = true })
    Note(p, 0, y + 38, PAGE_W, 36, "Also deletes every split list, personal best, best segment, profile and score.", F.small, C.faint)
end

local PAGES = {
    { id = "appearance", label = "Appearance", build = BuildAppearance },
    { id = "timing",     label = "Timing",     build = BuildTiming },
    { id = "splits",     label = "Splits",     build = BuildSplits },
    { id = "records",    label = "Records",    build = BuildRecords },
    { id = "scores",     label = "Scores",     build = BuildScores },
    { id = "profiles",   label = "Profiles",   build = BuildProfiles },
}


function S.OpenSpot(ci, returnTo)
    TS.Editor.spotCi = ci or 1
    S.spotReturn = returnTo
    -- make sure the condition is a line trigger
    if TS.Editor.CondKind(TS.Editor.spotCi) ~= "spot" then TS.Editor.SetCondKind(TS.Editor.spotCi, "spot") end
    S.OpenOverlay("spot")
end

function S.OpenOverlay(id)
    ClosePopup()
    CloseOverlays()
    if id == "import" then importDraft.code = "" importDraft.apply = "code" end
    local f = overlays[id]
    if f then
        f:SetHidden(false)
        if f.content and f.content.scrollTop then f.content.scrollTop() end
    end
    SyncAll()
    if id == "export" and exportEdit then
        exportEdit:TakeFocus()
        exportEdit:SelectAll()
    end
end

function S.OpenNewInstance()
    ClosePopup()
    draft.name = ""
    draft.category = (TS.Editor.category ~= "trial" and TS.Editor.category ~= "arena") and TS.Editor.category or "other"
    draft.vet = false
    CloseOverlays()
    if newForm then newForm:SetHidden(false) end
    SyncAll()
end

function S.Show(id)
    S.current = id or S.current
    for _, pg in ipairs(PAGES) do
        local on = (pg.id == S.current)
        pg.control:SetHidden(not on)
        SetCol(pg.tab, on and C.accent or C.field, on and 1 or nil)
        pg.tab.bar:SetHidden(not on)
        pg.tab.edge:SetHidden(on)
        SetCol(pg.tab.text, on and C.onAccent or C.dim)
    end
    S.heading:SetText((function() for _, pg in ipairs(PAGES) do if pg.id == S.current then return pg.label end end end)())
    ClosePopup()
    if S.current ~= "splits" then CloseNewInstance() end
    SyncAll()
end

-- The scrolling content of a page (by id), e.g. for tests.
function S.PageContent(id)
    for _, pg in ipairs(PAGES) do if pg.id == id then return pg.content end end
end

-- (Re)builds every page for the current window size. Old pages are hidden and left unused.
function S.BuildPages()
    ResetSyncers()
    for _, pg in ipairs(PAGES) do
        if pg.control then pg.control:SetHidden(true) end
        local frame, c = Scrollable(S.win, PAGE_X, PAGE_Y, PAGE_W, PAGE_H)
        pg.control, pg.content = frame, c
        pg.build(c)
        c.scrollApply()
        for _, f in pairs(overlays) do if f.content then f.content.scrollApply() end end
    end
    WireWheel()
    S.PaintPin()
end

----------------------------------------------------------------------
-- Pinning: a pinned window stays on screen while you play (and close the cursor with Esc).
----------------------------------------------------------------------
local function HudScenes() return { HUD_SCENE, HUD_UI_SCENE } end

function S.SetPinned(on)
    if on == S.pinned then return end
    S.pinned = on
    for _, scene in ipairs(HudScenes()) do
        if on then scene:AddFragment(S.fragment) else scene:RemoveFragment(S.fragment) end
    end
    if on then
        EM:RegisterForUpdate(TS.name .. "_SettingsLive", 500, function()
            if not S.win:IsHidden() then SyncAll() end
        end)
    else
        EM:UnregisterForUpdate(TS.name .. "_SettingsLive")
        if not SCENE_MANAGER:IsShowing("TamrielSplitsSettings") then S.win:SetHidden(true) end
    end
    S.PaintPin()
end

function S.PaintPin(hover)
    local b = S.pinButton
    if not b then return end
    if S.pinned then
        SetCol(b, C.accent, hover and 0.85 or 1)
        SetCol(b.text, C.onAccent)
        b.text:SetText("Pinned")
        b.edge:SetHidden(true)
    else
        SetCol(b, hover and C.fieldHi or C.field)
        SetCol(b.text, C.dim)
        b.text:SetText("Pin")
        b.edge:SetHidden(false)
    end
end

----------------------------------------------------------------------
-- Build the window frame
----------------------------------------------------------------------
function TS.SettingsWindow_Create()
    local sv = TS.sv
    SetSize(sv.setW or WIN_W, sv.setH or WIN_H)
    ApplyTheme()

    local win = WM:CreateTopLevelWindow("TamrielSplitsSettings")
    S.win = win
    win:SetDimensions(WIN_W, WIN_H)
    if sv.setLeft and sv.setTop then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.setLeft, sv.setTop)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetResizeHandleSize(8)
    win:SetDimensionConstraints(MIN_W, MIN_H, MAX_W, MAX_H)
    win:SetHandler("OnMoveStop", function(self) sv.setLeft, sv.setTop = self:GetLeft(), self:GetTop() end)
    win:SetHandler("OnResizeStart", function() ClosePopup() CloseNewInstance() end)
    win:SetHandler("OnResizeStop", function(self)
        local w, h = self:GetDimensions()
        SetSize(w, h)
        sv.setW, sv.setH = WIN_W, WIN_H
        sv.setLeft, sv.setTop = self:GetLeft(), self:GetTop()
        self:ClearAnchors()
        self:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.setLeft, sv.setTop)
        self:SetDimensions(WIN_W, WIN_H)
        S.BuildPages()
        S.Show(S.current)
    end)

    local bg = Rect(win, C.bg, 0.99)
    bg:SetAnchorFill(win)
    S.frameBg = bg
    local edge = Ctl(win, CT_BACKDROP)
    edge:SetAnchorFill(win)
    edge:SetCenterColor(0, 0, 0, 0)
    edge:SetEdgeColor(1, 1, 1, 0.16)
    edge:SetEdgeTexture("", 1, 1, 1, 0)

    -- Sidebar (stretches with the window's height)
    local side = Rect(win, C.side, 1)
    S.side = side
    side:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    side:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 0, 0)
    side:SetWidth(SIDE_W)
    local divider = Rect(win, C.line)
    divider:SetAnchor(TOPLEFT, win, TOPLEFT, SIDE_W, 0)
    divider:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SIDE_W, 0)
    divider:SetWidth(1)
    local brand = Text(side, F.brand)
    Place(brand, side, 22, 22, SIDE_W - 30, 26)
    S.brand = brand
    local ver = Text(side, F.small, C.faint)
    S.ver = ver
    Place(ver, side, 22, 48, SIDE_W - 30, 18)
    ver:SetText("v" .. TS.version .. "  ·  by Sazane")

    if TS.IsDev() and not S.devTab then S.devTab = true; PAGES[#PAGES + 1] = { id = "dev", label = "Developer", build = BuildDeveloper } end
    for i, pg in ipairs(PAGES) do
        local tab = Rect(side, C.field)
        Place(tab, side, 12, 92 + (i - 1) * 48, SIDE_W - 24, 40)
        tab.edge = Outline(tab)
        tab.bar = Rect(tab, C.onAccent)
        Place(tab.bar, tab, 0, 0, 4, 40)
        tab.text = Text(tab, F.tab, C.dim)
        Place(tab.text, tab, 18, 0, SIDE_W - 54, 40)
        tab.text:SetText(pg.label)
        Clickable(tab, function() S.Show(pg.id) end,
            function(self) if S.current ~= pg.id then SetCol(self, C.fieldHi) SetCol(self.text, C.text) end end,
            function(self) if S.current ~= pg.id then SetCol(self, C.field) SetCol(self.text, C.dim) end end)
        pg.tab = tab
    end

    -- GitHub / Feedback / Donate, just above the hint
    local links = Ctl(side, CT_CONTROL)
    links:SetAnchor(BOTTOMLEFT, side, BOTTOMLEFT, 12, -92)
    links:SetDimensions(SIDE_W - 24, 116)
    Button(links, 0, 0, SIDE_W - 24, "GitHub", function() TS.OpenGitHub() end, { keep = true })
    Button(links, 0, 40, SIDE_W - 24, "Feedback", function() TS.OpenFeedback() end, { keep = true })
    Button(links, 0, 80, SIDE_W - 24, "Donate", function() TS.OpenDonate() end, { primary = true, keep = true })

    local hint = Text(side, F.small, C.faint)
    S.hint = hint
    hint:SetAnchor(BOTTOMLEFT, side, BOTTOMLEFT, 22, -18)
    hint:SetDimensions(SIDE_W - 34, 66)
    hint:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
    hint:SetText("Drag the edges to resize.\nPin keeps this window open while you play.")

    -- Header (stretches with the window's width)
    S.heading = Text(win, F.title)
    S.closeX = nil
    Place(S.heading, win, PAGE_X, 18, 300, 32)
    local rule = Rect(win, C.line)
    rule:SetAnchor(TOPLEFT, win, TOPLEFT, PAGE_X, 54)
    rule:SetAnchor(TOPRIGHT, win, TOPRIGHT, -28, 54)
    rule:SetHeight(1)

    local close = Rect(win, C.field)
    close:SetDimensions(32, 32)
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 16)
    Outline(close)
    local x = Text(close, F.button, C.dim, TEXT_ALIGN_CENTER)
    S.closeX = x
    x:SetAnchorFill(close)
    x:SetText("X")
    Clickable(close, function() TS.CloseSettings(true) end,
        function(self) SetCol(self, C.danger, 1) SetCol(x, C.onAccent) end,
        function(self) SetCol(self, C.field) SetCol(x, C.dim) end)

    local pin = Rect(win, C.field)
    pin:SetDimensions(84, 32)
    pin:SetAnchor(TOPRIGHT, close, TOPLEFT, -8, 0)
    pin.edge = Outline(pin)
    pin.text = Text(pin, F.button, C.dim, TEXT_ALIGN_CENTER)
    pin.text:SetAnchorFill(pin)
    Clickable(pin, function() S.SetPinned(not S.pinned) end,
        function() S.PaintPin(true) end, function() S.PaintPin(false) end)
    S.pinButton = pin

    -- Its own scene: shows the mouse, closes with Esc, and keeps the timer visible for live preview.
    S.fragment = ZO_SimpleSceneFragment:New(win)
    local scene = ZO_Scene:New("TamrielSplitsSettings", SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(S.fragment)
    if TS.ui.fragment then scene:AddFragment(TS.ui.fragment) end
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            -- While pinned, keep whatever you were editing selected.
            if not S.pinned then TS.Editor.SelectCurrentZone() end
            S.Show(S.current)
        elseif newState == SCENE_HIDDEN then
            ClosePopup()
            if not S.pinned then CloseNewInstance() end
        end
    end)
    S.scene = scene
    TS.Editor.Refresh = SyncAll

    S.Repaint()
    S.BuildPages()
    S.Show("appearance")
end

-- Repaints the window frame (sidebar, header, buttons) in the current theme.
function S.Repaint()
    if not S.win then return end
    SetCol(S.frameBg, C.bg, 0.99)
    SetCol(S.side, C.side, 1)
    S.brand:SetText("|c" .. HexOfC(C.accent) .. "Tamriel|r Splits")
    SetCol(S.brand, C.text)
    SetCol(S.ver, C.faint)
    SetCol(S.hint, C.faint)
    SetCol(S.heading, C.text)
    if S.closeX then SetCol(S.closeX, C.dim) end
    for _, paint in ipairs(S.keepPaint or {}) do paint(false) end
    S.PaintPin()
end

-- The timer's colours changed: update the theme now, and rebuild the pages shortly after
-- (waiting a moment so dragging around in the colour picker doesn't rebuild on every step).
function TS.SettingsWindow_Theme()
    ApplyTheme()
    if not S.win then return end
    S.Repaint()
    EVENT_MANAGER:UnregisterForUpdate("TamrielSplits_Theme")
    EVENT_MANAGER:RegisterForUpdate("TamrielSplits_Theme", 400, function()
        EVENT_MANAGER:UnregisterForUpdate("TamrielSplits_Theme")
        S.BuildPages()
        S.Show(S.current)
    end)
end

-- Gear button: opens the window with the mouse cursor (or closes it if it's open and not pinned).
function TS.OpenSettings()
    if not S.scene then return end
    if SCENE_MANAGER:IsShowing("TamrielSplitsSettings") then
        TS.CloseSettings()
    else
        SCENE_MANAGER:Show("TamrielSplitsSettings")
    end
end

-- force = the X button: always closes, and unpins.
function TS.CloseSettings(force)
    ClosePopup()
    if force and S.pinned then S.SetPinned(false) end
    if SCENE_MANAGER:IsShowing("TamrielSplitsSettings") then
        SCENE_MANAGER:ShowBaseScene()
    end
    if force then S.win:SetHidden(true) CloseNewInstance() end
end
