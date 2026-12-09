-- Bar entries (display "Bars"): a fill with the ability icon, name, timer and stacks; also the health pieces
-- (shield, trauma, can't be healed) that group frames use.

local DT = DebuffTracker
local D = DT.Displays
local U = DT.Util
local C = DT.Const
local Style = DT.Style
local WM = WINDOW_MANAGER
local Items, Display, P = D.Items, D.Display, D.Parts
local Backdrop, Label, NONE, WHITE, BLACK, ICON_BG = P.Backdrop, P.Label, P.NONE, P.WHITE, P.BLACK, P.ICON_BG
local TextColors, TimeLeft, SetProc = P.TextColors, P.TimeLeft, P.SetProc

-- Bars ---------------------------------------------------------------------

Items.bars = {}

function Items.bars.Create(display)
    local row = WM:CreateControl(nil, display.content, CT_CONTROL)
    local it = { control = row, type = "bars" }
    it.track = Backdrop(row, { 0, 0, 0, 0.4 }, { 0, 0, 0, 0.75 }, 1, 1)
    it.track:SetAnchorFill()
    it.icon = WM:CreateControl(nil, row, CT_TEXTURE)
    it.icon:SetDrawLevel(2)
    it.bar = WM:CreateControl(nil, row, CT_STATUSBAR)
    it.bar:SetDrawLevel(2)
    it.bar:SetMinMax(0, 1)
    -- the end window (global cooldown: your ping) -- drawn over the bar where it runs out
    it.zone = WM:CreateControl(nil, row, CT_TEXTURE)
    it.zone:SetDrawLevel(3)
    it.zone:SetHidden(true)
    it.stack = Label(row, 4, TEXT_ALIGN_CENTER)
    it.time = Label(row, 4, TEXT_ALIGN_RIGHT)
    it.name = Label(row, 4, TEXT_ALIGN_LEFT)
    it.stripe = Backdrop(row, { 1, 0.88, 0.5, 1 }, { 0, 0, 0, 0.8 }, 1, 5)
    -- target highlight / glow border: drawn just OUTSIDE the row and on the overlay layer, so the
    -- bar fill (same rectangle as the row) can never paint over it
    it.edge = Backdrop(row, NONE, NONE, 1, 10)
    it.edge:SetAnchor(TOPLEFT, row, TOPLEFT, -1, -1)
    it.edge:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 1, 1)
    it.edge:SetDrawLayer(DL_OVERLAY)
    return it
end

function Items.bars.Configure(it, display)
    local ds, look = display.ds, display.look
    local h, w = ds.height, display.rowWidth
    it.control:SetDimensions(w, h)
    local font = Style.Font(ds, h)
    it.name:SetFont(font); it.time:SetFont(font); it.stack:SetFont(font)
    it.timeWidths, it.timeBoxW, it.lastTimeText = nil, nil, nil     -- new font: measure the timer again
    it.track:SetHidden(not look.track)
    if not it.customBg then
        local tc = ds.trackColor or { 0, 0, 0, 0.4 }
        it.track:SetCenterColor(tc[1], tc[2], tc[3], tc[4] or 1)
    end
    -- the track has no edge of its own (a backdrop draws its edge INSIDE itself, ignoring Border thickness);
    -- the row's outline is it.edge, see SetHighlight
    it.track:SetEdgeColor(0, 0, 0, 0)
    it.bar:SetTexture(ds.texture)
    it.bar:SetAlpha(ds.barAlpha)
    it.bar:SetBarAlignment(ds.fillReverse and BAR_ALIGNMENT_REVERSE or BAR_ALIGNMENT_NORMAL)
    it.icon:SetHidden(not ds.showRowIcon)
    it.icon:ClearAnchors()
    it.bar:ClearAnchors()
    if it.bar2 then it.bar2:SetHidden(true) end
    it.centred, it.zoneSide, it.barCut = false, nil, 0
    it.hvKey = nil      -- shield / trauma pieces: laid out again (new size or colours)
    it.vertical = ds.vertical == true
    if ds.vertical then
        -- a column: icon at the bottom, the bar above it filling upward, timer on top
        local colW, colH = h, ds.width
        it.control:SetDimensions(colW, colH)
        local iconH = ds.showRowIcon and colW or 0
        it.icon:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, 0, 0)
        it.icon:SetDimensions(colW, colW)
        it.bar:SetAnchor(TOPLEFT, it.control, TOPLEFT, 0, 0)
        it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, -iconH)
        it.bar:SetOrientation(ORIENTATION_VERTICAL)
        local small = Style.Font(ds, colW, 0.5, 9, 16)
        it.time:SetFont(small); it.stack:SetFont(small)
        it.time:SetDimensions(colW + 16, 18)
        it.stack:SetDimensions(colW, 16)
        it.stripe:SetHidden(true)
        it.configured = display.configVersion
        it.lastLayoutKey = nil
        return
    end
    it.bar:SetOrientation(ORIENTATION_HORIZONTAL)
    local iconW = ds.showRowIcon and h or 0
    it.icon:SetAnchor(TOPLEFT, it.control, TOPLEFT, 0, 0)
    it.icon:SetDimensions(h, h)
    it.bar:SetAnchor(TOPLEFT, it.control, TOPLEFT, iconW, 0)
    it.barLen = w - iconW
    if ds.fillCenter then
        -- empties toward the middle (Combat Metronome's "Center" bar): two halves, each anchored at the centre
        if not it.bar2 then
            it.bar2 = WM:CreateControl(nil, it.control, CT_STATUSBAR)
            it.bar2:SetDrawLevel(2)
            it.bar2:SetMinMax(0, 1)
        end
        it.bar2:SetHidden(false)
        it.bar2:SetTexture(ds.texture)
        it.bar2:SetAlpha(ds.barAlpha)
        it.bar2:ClearAnchors()
        it.bar2:SetAnchor(TOPLEFT, it.control, TOP, iconW / 2, 0)
        it.bar2:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, 0)
        it.bar2:SetOrientation(ORIENTATION_HORIZONTAL)
        it.bar2:SetBarAlignment(BAR_ALIGNMENT_NORMAL)
        it.bar:SetBarAlignment(BAR_ALIGNMENT_REVERSE)
        it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOM, iconW / 2, 0)
    else
        if it.bar2 then it.bar2:SetHidden(true) end
        it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, 0)
    end
    it.centred = ds.fillCenter == true
    it.zoneSide = nil
    -- a font bigger than the row: the text boxes grow to the font's line height, still centred on the row, and
    -- the timer gets room for its digits (a label shorter than its text gets cut to "R..." by the game)
    local fs = Style.FontSize(ds, h)
    it.nudge = Style.TextNudge(fs)
    it.lineH = math.max(h, math.ceil(fs * 1.35))
    -- the stack box is as tall as the line, like the name and the timer (a label shorter than its text doesn't centre
    -- it, so "x2" would sit lower than the timer next to it). No badge behind it: on a see-through window that's a
    -- dark box of its own; the count is plain text like the timer.
    it.stack:SetDimensions(math.max(28, math.ceil(fs * 2)), it.lineH)
    it.stack:ClearAnchors()
    it.stack:SetAnchor(RIGHT, it.control, RIGHT, -4, it.nudge)
    it.time:SetDimensions(math.max(48, math.ceil(fs * 2.8)), it.lineH)
    it.stripe:ClearAnchors()
    it.stripe:SetAnchor(TOPLEFT, it.control, TOPLEFT, iconW, 0)
    it.stripe:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, iconW, 0)
    it.stripe:SetWidth(5)
    local b = math.max(1, ds.borderSize or 2)
    it.edge:ClearAnchors()
    it.edge:SetAnchor(TOPLEFT, it.control, TOPLEFT, -b, -b)
    it.edge:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, b, b)
    it.edge:SetEdgeTexture(nil, 1, 1, b)
    it.configured = display.configVersion
    it.lastLayoutKey = nil
end

local function SetHighlight(it, display, s, look)
    local ds, lk = display.ds, display.look
    -- every entry about the target is highlighted: active, missing, "ready" and just-ended ones
    local target = ds.highlightTarget and s.isTarget
    it.highlighted = target
    if look and look.glow then
        it.edge:SetEdgeColor(look.glow[1], look.glow[2], look.glow[3], look.glow[4] or 1)
        it.glowing = true
    elseif target then
        local c = lk.highlightEdge
        it.edge:SetEdgeColor(c[1], c[2], c[3], c[4])
        it.glowing = false
    elseif display.ds.rowBorder then
        -- "Border around every entry": one clean border, as thick as "Border thickness"
        local c = display.ds.borderColor
        it.edge:SetEdgeColor(c[1], c[2], c[3], c[4] or 1)
        it.glowing = false
    else
        -- the plain dark outline (styles with a track), as thick as Border thickness (0: none)
        it.edge:SetEdgeColor(0, 0, 0, (lk.track and (ds.borderSize or 2) > 0) and 0.75 or 0)
        it.glowing = false
    end
    if it.stripe then it.stripe:SetHidden(not (target and lk.stripe)) end
end

function Items.bars.Set(it, display, s, now)
    local ds = display.ds
    local look = s.look
    it.state = s
    local hasStacks = ds.showStacks and ((s.stacks or 0) > 1 or (s.allStacks and s.active and s.stacks ~= nil))
    -- layout never depends on the highlight: highlighting only shows/hides overlays (edge, stripe), so
    -- nothing in the row moves when your target changes
    local key = (hasStacks and "s" or "-") .. (ds.showTimer and "t" or "-")
    it.stack:SetHidden(not hasStacks)
    if hasStacks then it.stack:SetText("x" .. s.stacks) end
    it.time:SetHidden(not ds.showTimer)
    it.name:SetHidden(not ds.showName or ds.vertical)
    SetHighlight(it, display, s, look)
    local layoutKey = key .. (ds.vertical and "v" or "") .. (ds.labelPos or "left")
    if ds.vertical then
        if it.lastLayoutKey ~= layoutKey then
            it.lastLayoutKey = layoutKey
            it.time:ClearAnchors()
            it.time:SetAnchor(TOP, it.control, TOP, 0, 1)
            it.time:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            it.stack:ClearAnchors()
            it.stack:SetAnchor(TOP, it.time, BOTTOM, 0, 0)
        end
    elseif it.lastLayoutKey ~= layoutKey then
        it.time:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        it.lastLayoutKey = layoutKey
        -- name and timer boxes are as tall as the row with the text centred in them, nudged down a
        -- pixel or two so the letters (not their line box) sit in the middle
        local nudge = it.nudge or 1
        it.time:ClearAnchors()
        if hasStacks then it.time:SetAnchor(RIGHT, it.stack, LEFT, -4, 0)
        else it.time:SetAnchor(RIGHT, it.control, RIGHT, -5, nudge) end
        -- room for the target stripe is always reserved (styles that have one), highlighted or not
        local left = (ds.showRowIcon and ds.height or 0) + (display.look.stripe and 10 or 5)
        it.name:ClearAnchors()
        local pos = ds.labelPos or "left"
        if pos == "above" or pos == "aboveCenter" then
            -- above the bar (e.g. the skill's name over the global cooldown bar): the whole row's width,
            -- sitting on the bar's top edge; the rows make room for it (Display layout)
            it.name:SetAnchor(BOTTOMLEFT, it.control, TOPLEFT, (ds.showRowIcon and ds.height or 0), -1)
            it.name:SetAnchor(BOTTOMRIGHT, it.control, TOPRIGHT, 0, -1)
        else
            it.name:SetAnchor(LEFT, it.control, LEFT, left, nudge)
            if ds.showTimer then it.name:SetAnchor(RIGHT, it.time, LEFT, -5, 0)
            else it.name:SetAnchor(RIGHT, it.control, RIGHT, -5, nudge) end
        end
        it.name:SetHorizontalAlignment((pos == "center" or pos == "aboveCenter") and TEXT_ALIGN_CENTER or TEXT_ALIGN_LEFT)
        it.name:SetHeight(it.lineH or ds.height)
    end
    if ds.showName then
        it.name:SetText(U.FormatTemplate(ds.labelFormat, s, now, ds.timeFormat, ds.numberFormat))
    end
    it.icon:SetTexture(s.icon or C.DEFAULT_ICON)
    local tint = display.ds.iconTint                   -- "Icon tint": darken / colour a too-bright icon...
    it.icon:SetColor(tint[1], tint[2], tint[3], 1)
    it.icon:SetAlpha(tint[4] or 1)                     -- ...and its transparency (once, not squared)
    it.icon:SetDesaturation(((not s.active and not s.ready and not s.expired and ds.desaturateInactive)
        or (s.cooldown and ds.cooldownDesaturate) or (look and look.grey)) and 1 or 0)
    local tc, timerC, stackC = TextColors(ds, look)
    if s.cooldown and not (look and (look.timerColor or look.textColor)) then timerC = ds.cooldownColor end
    Style.SetColor(it.name, tc); Style.SetColor(it.time, timerC); Style.SetColor(it.stack, stackC)
    SetProc(it, ds.showRowIcon and it.icon or it.control, look and look.proc)
    local bg = look and look.background
    if bg then
        it.track:SetHidden(false)
        it.track:SetCenterColor(bg[1], bg[2], bg[3], bg[4] or 1)
        it.customBg = true
    elseif it.customBg then
        it.customBg = nil
        local tc = display.ds.trackColor or { 0, 0, 0, 0.4 }
        it.track:SetCenterColor(tc[1], tc[2], tc[3], tc[4] or 1)
        it.track:SetHidden(not display.look.track)
    end
    it.lastTimeText = nil
end

-- The timer box on a bar is as wide as the timer it shows, and the name gets the rest of the row (a fixed
-- box would leave a big font room for only a few letters of a name). The width is
-- measured for the text with every digit as "0", so it only changes when the timer gains or loses a
-- character (10.0 -> 9.9), not every tenth of a second: the name doesn't flicker.
local function FitTimerBox(it, text, winScale)
    local w = 0
    if text ~= "" then
        -- measured without colour markup ("|cRRGGBB...|r": the shield's "+6k"), digits as "0"
        local key = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%d", "0")
        local cache = it.timeWidths
        if not cache or it.timeWidthCount > 24 or it.timeWidthsScale ~= winScale then
            cache = {}; it.timeWidths = cache; it.timeWidthCount = 0; it.timeWidthsScale = winScale
        end
        w = cache[key]
        if not w then
            if not it.time.GetStringWidth then return end      -- keep the fixed box
            local raw = it.time:GetStringWidth(key) or 0
            -- screen pixels or UI units (esoui divides by the UI scale in one place and not in another), and the
            -- window's own scale: a window made smaller (e.g. at 0.75) measures
            -- its text smaller than the box it needs in its own units. Take the largest, so the timer is never cut.
            local scale = (GetUIGlobalScale and GetUIGlobalScale()) or 1
            if scale <= 0 then scale = 1 end
            local ws = (winScale and winScale > 0) and winScale or 1
            w = math.ceil(math.max(raw, raw / scale, raw / ws, raw / (scale * ws))) + 4
            cache[key] = w
            it.timeWidthCount = it.timeWidthCount + 1
        end
    end
    if w ~= it.timeBoxW then it.time:SetWidth(w); it.timeBoxW = w end
end

-- s.zone (0-1 of the bar): a window at the end the bar runs out toward (left; right with "Fill from the right";
-- the bottom of a column), in the display's zone colour
-- The bar's full length (without an end window cut off it)
local function BarFullLength(it, ds)
    if it.vertical then
        return ds.width - (ds.showRowIcon and ds.height or 0)
    end
    return it.barLen or ds.width
end

-- The bar(s), `cut` px short at the end they run out toward: the end window (the global cooldown's ping) sits there
-- BESIDE the fill, the way Combat Metronome draws it -- its ping segment and its progress segment never overlap
-- (DariansUtilities Bar:Update lays the segments end to end), so the window's colour never mixes with the bar's.
local function AnchorBars(it, ds, cut)
    it.barCut = cut
    it.bar:ClearAnchors()
    if ds.vertical then
        local iconH = ds.showRowIcon and ds.height or 0
        it.bar:SetAnchor(TOPLEFT, it.control, TOPLEFT, 0, 0)
        it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, -iconH - cut)
        return
    end
    local iconW = ds.showRowIcon and ds.height or 0
    if it.centred and it.bar2 then
        it.bar:SetAnchor(TOPLEFT, it.control, TOPLEFT, iconW, 0)
        it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOM, iconW / 2 - cut / 2, 0)
        it.bar2:ClearAnchors()
        it.bar2:SetAnchor(TOPLEFT, it.control, TOP, iconW / 2 + cut / 2, 0)
        it.bar2:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, 0)
    elseif ds.fillReverse then
        it.bar:SetAnchor(TOPLEFT, it.control, TOPLEFT, iconW, 0)
        it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, -cut, 0)
    else
        it.bar:SetAnchor(TOPLEFT, it.control, TOPLEFT, iconW + cut, 0)
        it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, 0)
    end
end
D.AnchorBars = AnchorBars

-- what the (shortened) bar shows for a fraction of the whole: the fill reaches the window's edge when the time left
-- is the window
local function CutValue(it, ds, frac)
    local cut = it.barCut or 0
    if cut <= 0 then return frac end
    local full = BarFullLength(it, ds)
    if full <= cut then return 0 end
    return U.Clamp((frac * full - cut) / (full - cut), 0, 1)
end

local function ShowZone(it, ds, s)
    local z = s.active and s.zone or 0
    if z <= 0 then
        if it.zoneShown then it.zone:SetHidden(true); it.zoneShown = false end
        if (it.barCut or 0) > 0 then AnchorBars(it, ds, 0) end
        return
    end
    local key = (ds.vertical and "v" or (it.centred and "c") or (ds.fillReverse and "r" or "l"))
    if it.zoneSide ~= key then
        -- (anchored to the row, not the bar: the bar itself is shortened by the window)
        it.zone:ClearAnchors()
        local icon = ds.showRowIcon and ds.height or 0
        if key == "c" then
            -- both halves run out toward the middle: the window sits there
            it.zone:SetAnchor(CENTER, it.control, CENTER, icon / 2, 0)
            it.zone:SetHeight(ds.height)
        elseif ds.vertical then
            it.zone:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, 0, -icon); it.zone:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, -icon)
        elseif ds.fillReverse then
            it.zone:SetAnchor(TOPRIGHT, it.control, TOPRIGHT, 0, 0); it.zone:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, 0)
        else
            it.zone:SetAnchor(TOPLEFT, it.control, TOPLEFT, icon, 0); it.zone:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, icon, 0)
        end
        it.zoneSide = key
    end
    local c = ds.zoneColor or { 1, 0.88, 0.5, 0.45 }
    it.zone:SetColor(c[1], c[2], c[3], c[4] or 1)
    local len = BarFullLength(it, ds)
    if not len or len <= 0 then len = ds.width end
    it.zoneLen = math.max(1, math.floor(z * len + 0.5))
    if ds.vertical then it.zone:SetHeight(it.zoneLen) else it.zone:SetWidth(it.zoneLen) end
    if it.barCut ~= it.zoneLen then AnchorBars(it, ds, it.zoneLen) end
    if not it.zoneShown then it.zone:SetHidden(false); it.zoneShown = true end
end

-- Shield, trauma and "can't be healed" on a health bar, drawn the way LuiExtended's unit frames draw them
-- (UnitAttributeVisuals/PowerShield.lua): the fill is the health you can use (health minus trauma), trauma is the piece
-- of the bar right after it (health that heals away first), the damage shield is a see-through layer from the empty
-- end, and "can't be healed" darkens the health that's left. Three textures over the bar, under the text, made the
-- first time a bar shows one; not on bars that empty toward the middle or are cut by an end window.
local HV_PARTS = { "noHeal", "trauma", "shield" }
local function HealthSegment(it, ds, tex, a, b, len)
    a, b = U.Clamp(a, 0, 1), U.Clamp(b, 0, 1)
    local size = math.floor((b - a) * len + 0.5)
    if size < 1 then tex:SetHidden(true); return end
    local at = math.floor(a * len + 0.5)
    tex:ClearAnchors()
    if it.vertical then
        tex:SetAnchor(BOTTOMLEFT, it.bar, BOTTOMLEFT, 0, -at)
        tex:SetAnchor(BOTTOMRIGHT, it.bar, BOTTOMRIGHT, 0, -at)
        tex:SetHeight(size)
    elseif ds.fillReverse then
        tex:SetAnchor(TOPRIGHT, it.bar, TOPRIGHT, -at, 0)
        tex:SetAnchor(BOTTOMRIGHT, it.bar, BOTTOMRIGHT, -at, 0)
        tex:SetWidth(size)
    else
        tex:SetAnchor(TOPLEFT, it.bar, TOPLEFT, at, 0)
        tex:SetAnchor(BOTTOMLEFT, it.bar, BOTTOMLEFT, at, 0)
        tex:SetWidth(size)
    end
    tex:SetHidden(false)
end

local function HideHealthVisuals(it)
    if not it.hvShown then return end
    for _, k in ipairs(HV_PARTS) do if it.hv[k] then it.hv[k]:SetHidden(true) end end
    it.hvShown, it.hvKey = false, nil
end

-- returns the fill fraction to show instead (health minus trauma), or nil when the bar shows nothing of this
local function ShowHealthVisuals(it, ds, s)
    local max = s.max or 0
    local shield, trauma = s.shield or 0, s.trauma or 0
    if not s.healthVisuals or max <= 0 or it.centred or (it.barCut or 0) > 0
            or (shield <= 0 and trauma <= 0 and not s.noHeal) then
        HideHealthVisuals(it)
        return nil
    end
    local value = s.value or 0
    local usable = math.max(0, value - trauma) / max
    local health = value / max
    local len = BarFullLength(it, ds)
    local key = table.concat({ math.floor(usable * len + 0.5), math.floor(health * len + 0.5),
        math.floor(math.min(1, shield / max) * len + 0.5), s.noHeal and 1 or 0, len,
        it.vertical and "v" or (ds.fillReverse and "r" or "l") }, ":")
    if key ~= it.hvKey then
        it.hvKey = key
        it.hv = it.hv or {}
        for _, k in ipairs(HV_PARTS) do
            if not it.hv[k] then
                local tex = WM:CreateControl(nil, it.control, CT_TEXTURE)
                -- on the bar's own draw layer, one level up (a texture's default layer is below a status bar's: on
                -- its own it draws behind the bar), under the text
                tex:SetDrawLayer(it.bar:GetDrawLayer())
                tex:SetDrawLevel(it.bar:GetDrawLevel() + 1)
                tex:SetHidden(true)
                -- a group frame already faded out of range: the new piece fades with it
                tex:SetAlpha(it.pieceFade or it.fade or 1)
                it.hv[k] = tex
            end
        end
        local function Paint(k, c, a, b)
            local tex = it.hv[k]
            tex:SetColor(c[1], c[2], c[3], c[4] or 1)
            HealthSegment(it, ds, tex, a, b, len)
        end
        if trauma > 0 then Paint("trauma", ds.traumaColor, usable, health) else it.hv.trauma:SetHidden(true) end
        if s.noHeal then Paint("noHeal", ds.noHealColor, 0, usable) else it.hv.noHeal:SetHidden(true) end
        if shield > 0 then Paint("shield", ds.shieldColor, 0, math.min(1, shield / max)) else it.hv.shield:SetHidden(true) end
        it.hvShown = true
    end
    return usable
end

function Items.bars.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s then return end
    local look = s.look
    local frac = Style.Fraction(s, now, ds)
    if s.zone or it.zoneShown then ShowZone(it, ds, s) end
    if s.healthVisuals or it.hvShown then frac = ShowHealthVisuals(it, ds, s) or frac end
    local v = CutValue(it, ds, frac)
    it.bar:SetValue(v)
    if it.centred and it.bar2 then it.bar2:SetValue(v) end
    local color
    -- a rule colour wins even on missing/ready entries (e.g. "ready" in green)
    if look and look.color then color = look.color
    elseif s.invulnerable and ds.invulnerableOn then color = ds.invulnerableColor
    elseif s.expired then color = Style.EXPIRED
    elseif s.cooldown then color = ds.cooldownColor
    elseif not s.active then color = Style.INACTIVE
    else color = Style.Color(ds, frac) end
    it.bar:SetColor(color[1], color[2], color[3], color[4] or 1)
    if it.centred and it.bar2 then it.bar2:SetColor(color[1], color[2], color[3], color[4] or 1) end
    if ds.showTimer then
        local text = ""
        if s.text then text = s.text
        elseif s.fillUp then text = string.format("%d%%", math.floor(Style.Fraction(s, now, ds) * 100))
        elseif s.pct and s.max then text = D.ValueText(ds.valueText, s, ds.valueShield, ds.shieldColor, ds.numberFormat)
        elseif s.expired then text = "+" .. U.FormatTime(now - s.endedAt, ds.timeFormat)
        elseif s.active and (s.expire or 0) > 0 and (s.duration or 0) > 0 then text = U.FormatTime(TimeLeft(ds, s, now), ds.timeFormat)
        end
        if text ~= it.lastTimeText then
            it.time:SetText(text); it.lastTimeText = text
            if not ds.vertical then FitTimerBox(it, text, ds.scale) end
        end
    end
    local alpha = ((s.active or s.ready or s.expired) and 1 or 0.65) * ((look and look.alpha) or 1)
    if (look and look.pulse) or Style.ShouldBlink(ds, s, now) then
        alpha = alpha * Style.PulseAlpha(nowMs, 0.35)
    end
    it.control:SetAlpha(alpha)
    if it.glowing then
        local g = look.glow
        it.edge:SetEdgeColor(g[1], g[2], g[3], (g[4] or 1) * Style.PulseAlpha(nowMs, 0.3))
    end
end

P.SetHighlight, P.ShowHealthVisuals, P.HideHealthVisuals = SetHighlight, ShowHealthVisuals, HideHealthVisuals
P.FitTimerBox = FitTimerBox
