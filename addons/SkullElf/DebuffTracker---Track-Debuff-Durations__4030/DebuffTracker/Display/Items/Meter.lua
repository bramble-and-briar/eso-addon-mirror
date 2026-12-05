-- Number tiles (display "Meter").

local DT = DebuffTracker
local D = DT.Displays
local U = DT.Util
local C = DT.Const
local Style = DT.Style
local WM = WINDOW_MANAGER
local Items, Display, P = D.Items, D.Display, D.Parts
local Backdrop, Label, NONE, WHITE, BLACK, ICON_BG = P.Backdrop, P.Label, P.NONE, P.WHITE, P.BLACK, P.ICON_BG
local TextColors, TimeLeft, SetProc = P.TextColors, P.TimeLeft, P.SetProc

-- Meter --------------------------------------------------------------------
-- A number tile (character stats, or any value): a caption above a big number, a coloured accent line on
-- the left, and -- for values with a cap -- a thin gauge along the bottom. Several entries sit side by side
-- (or stacked), one tile each. The number rolls to its new value (ease-out), like an odometer.
-- (Meterskull's stats are all here; the look is DebuffTracker's own.)

Items.meter = {}
local GOLD = C.GOLD

function Items.meter.Create(display)
    local tile = WM:CreateControl(nil, display.content, CT_CONTROL)
    local it = { control = tile, type = "meter" }
    it.bg = Backdrop(tile, { 0, 0, 0, 0.8 }, NONE, 1, 1)
    it.bg:SetAnchorFill()
    -- the line on the left: a dim track, and the part that fills up toward the cap (or all of it)
    it.track = Backdrop(tile, NONE, NONE, 1, 2)
    it.fill = Backdrop(tile, GOLD, NONE, 1, 3)
    it.caption = Label(tile, 4, TEXT_ALIGN_LEFT)
    it.value = Label(tile, 4, TEXT_ALIGN_RIGHT)
    it.edge = Backdrop(tile, NONE, NONE, 1, 10)
    it.edge:SetAnchor(TOPLEFT, tile, TOPLEFT, -1, -1)
    it.edge:SetAnchor(BOTTOMRIGHT, tile, BOTTOMRIGHT, 1, 1)
    it.edge:SetDrawLayer(DL_OVERLAY)
    return it
end

-- the number: big and bold, right-aligned (digits line up across stacked tiles); a font set on the Text tab wins
local function MeterNumberFont(ds, h)
    local size = (ds.fontSize and ds.fontSize > 0) and ds.fontSize or U.Clamp(math.floor(h * 0.62 + 0.5), 12, 72)
    local face = ds.fontFace == "MEDIUM_FONT" and "BOLD_FONT" or ds.fontFace
    local effect = ds.fontEffect == "none" and "" or ("|" .. (ds.fontEffect or "soft-shadow-thick"))
    return string.format("$(%s)|%d%s", face, size, effect), size
end

function Items.meter.Configure(it, display)
    local ds, look = display.ds, display.look
    local w, h = ds.meterWidth, ds.meterHeight
    it.control:SetDimensions(w, h)
    local e = look.windowEdge
    it.bg:SetEdgeColor(e[1], e[2], e[3], e[4])
    local barW = ds.meterAccent and math.max(3, math.floor(h / 11)) or 0
    it.barW, it.barH = barW, h
    it.track:SetHidden(not ds.meterAccent)
    it.fill:SetHidden(not ds.meterAccent)
    it.track:ClearAnchors()
    it.track:SetAnchor(TOPLEFT, it.control, TOPLEFT, 0, 0)
    it.track:SetDimensions(barW, h)
    it.fill:ClearAnchors()
    it.fill:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, 0, 0)
    it.fill:SetDimensions(barW, h)
    local padL = barW + math.max(5, math.floor(h / 8))
    -- the caption: a short tag in the top left corner, a third of the height (16 px on a 48 px tile) unless
    -- "Caption size" sets it
    local capSize = (ds.meterCaptionSize or 0) > 0 and ds.meterCaptionSize or U.Clamp(math.floor(h * 0.33 + 0.5), 11, 26)
    it.caption:SetHidden(not ds.meterCaption)
    it.caption:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", capSize))
    it.caption:SetDimensions(w - padL - 4, math.ceil(capSize * 1.3))
    it.caption:ClearAnchors()
    it.caption:SetAnchor(TOPLEFT, it.control, TOPLEFT, padL, 1)
    local font, size = MeterNumberFont(ds, h)
    it.value:SetFont(font)
    local lineH = math.ceil(size * 1.25)
    it.value:SetDimensions(w - padL - 6, lineH)
    it.value:ClearAnchors()
    if ds.meterCaption then
        -- in the lower part, under the caption (the caption is on the left, the number on the right)
        it.value:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, -6, math.floor(size * 0.14))
    else
        it.value:SetAnchor(RIGHT, it.control, RIGHT, -6, Style.TextNudge(size))
    end
    it.animMs = C.METER_ANIM_MS[ds.meterAnim] or 0
    local b = math.max(1, ds.borderSize or 2)
    it.edge:ClearAnchors()
    it.edge:SetAnchor(TOPLEFT, it.control, TOPLEFT, -b, -b)
    it.edge:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, b, b)
    it.edge:SetEdgeTexture(nil, 1, 1, b)
    it.lastValueText = nil
    it.configured = display.configVersion
end

-- Against your target, the cap tells you how you're doing (Skooma-Tools' penetration calculator colours the same
-- way: red under 18200, green up to 20000, blue above): red below the cap, green at it, blue more than 10 % over
-- (wasted). Only for "vs. my target" stats, with a target.
local CAP_LOW, CAP_OK, CAP_OVER = { 0.96, 0.42, 0.38, 1 }, { 0.40, 0.88, 0.48, 1 }, { 0.45, 0.72, 1, 1 }
D.METER_CAP_COLORS = { low = CAP_LOW, ok = CAP_OK, over = CAP_OVER }
local CAP_JUDGED = { penTarget = true, critTarget = true }
local function CapColor(ds, s)
    if not (ds.meterCapColors and s.max and s.max > 0 and s.value and CAP_JUDGED[s.stat] and s.vsTarget) then return nil end
    local raw = s.value / s.max
    if raw < 1 then return CAP_LOW end
    if raw > 1.1 then return CAP_OVER end
    return CAP_OK
end
D.MeterCapColor = CapColor

local function MeterNumber(ds, s, now)
    if s.value ~= nil and s.fmt then return s.value, s.fmt end
    return nil, nil
end

local function EaseOut(t) return t >= 1 and 1 or (1 - 2 ^ (-10 * t)) end

function Items.meter.Set(it, display, s, now)
    local ds = display.ds
    local look = s.look
    it.state = s
    it.caption:SetText(s.caption or s.name or "")
    Style.SetColor(it.caption, ds.meterCaptionColor)
    local cap = CapColor(ds, s)
    -- the line: a rule's Color, else the cap colour, else the stat's colour (gold; recoveries in their resource colour)
    local ac = (look and look.color) or cap or s.accent or GOLD
    local capped = ds.meterGauge and s.max ~= nil and s.max > 0 and s.value ~= nil
    if capped then
        -- fills up toward the cap (full at or over it), on a dim track
        local frac = math.max(0.04, math.min(1, s.value / s.max))
        it.fill:SetHeight(math.floor(frac * it.barH + 0.5))
        it.track:SetCenterColor(ac[1], ac[2], ac[3], 0.22)
    else
        it.fill:SetHeight(it.barH)
        it.track:SetCenterColor(0, 0, 0, 0)
    end
    it.fill:SetCenterColor(ac[1], ac[2], ac[3], ac[4] or 1)
    -- the tile's background: the window background colour (a rule's "Background color" wins)
    local bg = (look and look.background) or ds.background
    it.bg:SetCenterColor(bg[1], bg[2], bg[3], bg[4] or 1)
    -- the number's colour: a rule's text colour / colour (thresholds), else the cap colour, else the text colour
    local tc = (look and (look.textColor or look.color)) or cap or ds.textColor
    Style.SetColor(it.value, tc)
    -- target value of the roll
    local v, fmt = MeterNumber(ds, s, now)
    it.fmt = fmt
    if v ~= nil then
        if it.to == nil or it.animMs <= 0 then
            it.from, it.to, it.cur, it.t0 = v, v, v, nil
        elseif v ~= it.to then
            it.from, it.to, it.t0 = it.cur or v, v, GetFrameTimeMilliseconds()
        end
    else
        it.to, it.cur, it.t0 = nil, nil, nil
    end
    -- border: rule glow / "Border around every entry"
    if look and look.glow then
        it.edge:SetEdgeColor(look.glow[1], look.glow[2], look.glow[3], look.glow[4] or 1)
    elseif ds.rowBorder then
        local c = ds.borderColor
        it.edge:SetEdgeColor(c[1], c[2], c[3], c[4] or 1)
    else
        it.edge:SetEdgeColor(0, 0, 0, 0)
    end
    it.control:SetScale((look and look.scale) or 1)
end

function Items.meter.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s then return end
    local text
    if it.to ~= nil then
        if it.t0 then
            local t = (nowMs - it.t0) / it.animMs
            if t >= 1 then it.cur, it.t0 = it.to, nil
            else it.cur = it.from + (it.to - it.from) * EaseOut(t) end
        end
        local v = it.cur
        text = string.format(it.fmt, it.fmt:find("d") and math.floor(v + 0.5) or v)
    elseif s.text then
        text = s.text
    elseif s.active and (s.expire or 0) > 0 and (s.duration or 0) > 0 then
        text = U.FormatTime(TimeLeft(ds, s, now), ds.timeFormat)
    elseif s.pct and s.max then
        text = string.format("%d%%", math.floor(s.pct + 0.5))
    else
        text = ""
    end
    if text ~= it.lastValueText then it.value:SetText(text); it.lastValueText = text end
    local alpha = ((s.active or s.ready or s.expired) and 1 or 0.65) * ((s.look and s.look.alpha) or 1)
    if (s.look and s.look.pulse) or Style.ShouldBlink(ds, s, now) then alpha = alpha * Style.PulseAlpha(nowMs, 0.35) end
    it.control:SetAlpha(alpha)
end
