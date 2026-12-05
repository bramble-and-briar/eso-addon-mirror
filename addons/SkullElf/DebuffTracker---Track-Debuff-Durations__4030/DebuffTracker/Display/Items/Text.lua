-- Text lines (display "Text") and the big screen alert (display "Alert").

local DT = DebuffTracker
local D = DT.Displays
local U = DT.Util
local C = DT.Const
local Style = DT.Style
local WM = WINDOW_MANAGER
local Items, Display, P = D.Items, D.Display, D.Parts
local Backdrop, Label, NONE, WHITE, BLACK, ICON_BG = P.Backdrop, P.Label, P.NONE, P.WHITE, P.BLACK, P.ICON_BG
local TextColors, TimeLeft, SetProc = P.TextColors, P.TimeLeft, P.SetProc

-- Text ---------------------------------------------------------------------

Items.text = {}

-- A text line's height: the row height, or the font's line height when that's taller (thin rows)
function D.TextRowHeight(ds)
    return math.max(ds.height, math.ceil(Style.FontSize(ds, ds.height, 0.7, 11, 40) * 1.35))
end

function Items.text.Create(display)
    local l = Label(display.content, 4, TEXT_ALIGN_LEFT)
    return { control = l, type = "text", label = l }
end

function Items.text.Configure(it, display)
    local ds = display.ds
    it.label:SetFont(Style.Font(ds, ds.height, 0.7, 11, 40))
    -- a row lower than the text (row height down to 1 px): the label keeps the font's line height
    it.label:SetDimensions(display.rowWidth, D.TextRowHeight(ds))
    it.label:SetHorizontalAlignment(ds.textCenter and TEXT_ALIGN_CENTER or (ds.grow == "left" and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT))
    it.configured = display.configVersion
end

function Items.text.Set(it, display, s, now)
    it.state = s
    it.nextText = 0
    local tc = (s.look and s.look.textColor) or (s.look and s.look.color) or display.ds.textColor
    if not s.active then tc = Style.INACTIVE end
    Style.SetColor(it.label, tc)
end

function Items.text.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s then return end
    if now >= (it.nextText or 0) then
        it.nextText = now + 0.1
        it.label:SetText(U.FormatTemplate(ds.textFormat, s, now, ds.timeFormat, ds.numberFormat))
    end
    local alpha = (s.look and s.look.alpha) or 1
    if (s.look and s.look.pulse) or Style.ShouldBlink(ds, s, now) then alpha = alpha * Style.PulseAlpha(nowMs, 0.35) end
    it.label:SetAlpha(alpha)
end

-- Big alert ----------------------------------------------------------------

Items.alert = {}

function Items.alert.Create(display)
    local box = WM:CreateControl(nil, display.content, CT_CONTROL)
    local it = { control = box, type = "alert" }
    it.icon = WM:CreateControl(nil, box, CT_TEXTURE)
    it.icon:SetDrawLevel(2)
    it.frame = Backdrop(box, NONE, { 0, 0, 0, 1 }, 2, 3)
    it.label = Label(box, 4, TEXT_ALIGN_CENTER)
    it.time = Label(box, 5, TEXT_ALIGN_CENTER)
    return it
end

function Items.alert.Configure(it, display)
    local ds = display.ds
    local sz = ds.iconSize * 1.5
    it.icon:ClearAnchors()
    it.icon:SetAnchor(TOP, it.control, TOP, 0, 0)
    it.icon:SetDimensions(sz, sz)
    it.frame:ClearAnchors()
    it.frame:SetAnchor(TOPLEFT, it.icon, TOPLEFT, -2, -2)
    it.frame:SetAnchor(BOTTOMRIGHT, it.icon, BOTTOMRIGHT, 2, 2)
    it.time:ClearAnchors()
    it.time:SetAnchor(CENTER, it.icon, CENTER, 0, 0)
    it.time:SetFont(Style.Font(ds, sz, 0.4, 14, 48))
    it.label:SetFont(Style.Font(ds, sz, 0.4, 16, 48))
    it.label:SetDimensions(math.max(sz * 4, 300), sz * 0.6)
    it.label:ClearAnchors()
    it.label:SetAnchor(TOP, it.icon, BOTTOM, 0, 6)
    it.control:SetDimensions(math.max(sz * 4, 300), sz + 8 + sz * 0.6)
    it.configured = display.configVersion
end

function Items.alert.Set(it, display, s, now)
    local ds = display.ds
    it.state = s
    it.icon:SetTexture(s.icon or C.DEFAULT_ICON)
    Style.SetColor(it.icon, display.ds.iconTint)       -- "Icon tint": darken / colour a too-bright icon
    it.icon:SetDesaturation((not s.active and ds.desaturateInactive) and 1 or 0)
    it.label:SetText(U.FormatTemplate(ds.alertFormat, s, now, ds.timeFormat, ds.numberFormat))
    local tc = (s.look and s.look.textColor) or ds.textColor
    Style.SetColor(it.label, tc)
    local c = (s.look and (s.look.glow or s.look.color)) or BLACK
    it.frame:SetEdgeColor(c[1], c[2], c[3], c[4] or 1)
    it.lastTimeText = nil
    if not it.shownAt then it.shownAt = now end
end

function Items.alert.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s then return end
    if ds.showTimer then
        local text = ""
        if s.text then text = s.text
        elseif s.active and (s.expire or 0) > 0 and (s.duration or 0) > 0 then text = U.FormatTime(TimeLeft(ds, s, now), ds.timeFormat)
        elseif s.pct and s.max then text = string.format("%d%%", math.floor(s.pct + 0.5)) end
        if text ~= it.lastTimeText then it.time:SetText(text); it.lastTimeText = text end
    end
    -- Pop in, then pulse gently (strongly when a rule asks for it).
    local age = now - (it.shownAt or now)
    local scale = age < 0.15 and (1.25 - age / 0.15 * 0.25) or 1
    it.control:SetScale(scale * ((s.look and s.look.scale) or 1))
    local pulse = (s.look and s.look.pulse) or Style.ShouldBlink(ds, s, now)
    it.control:SetAlpha(pulse and Style.PulseAlpha(nowMs, 0.35) or Style.PulseAlpha(nowMs * 0.5, 0.8))
end
