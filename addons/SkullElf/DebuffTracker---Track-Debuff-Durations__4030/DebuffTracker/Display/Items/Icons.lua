-- Icon entries (display "Icons", proc cards) and "Above heads" entries (the same icon, placed by Display/World.lua).

local DT = DebuffTracker
local D = DT.Displays
local U = DT.Util
local C = DT.Const
local Style = DT.Style
local WM = WINDOW_MANAGER
local Items, Display, P = D.Items, D.Display, D.Parts
local Backdrop, Label, NONE, WHITE, BLACK, ICON_BG = P.Backdrop, P.Label, P.NONE, P.WHITE, P.BLACK, P.ICON_BG
local TextColors, TimeLeft, SetProc = P.TextColors, P.TimeLeft, P.SetProc
local SetCard, FitBigNumber      -- defined below, used before that

-- Icons --------------------------------------------------------------------

-- Proc cards ("Proc details on icons", on by default): resource sets show a gauge of your resource
-- inside the icon with a line where the bonus is full, the bonus as the big number and the resource %
-- on a strip at the bottom -- green when the bonus is full, gold when partial. A proc with a buff
-- (Roaring Opportunist's Major Slayer) shows the seconds left on you (top right) and how many allies
-- have it from you (bottom left). A proc that needs a low resource (Martial Knowledge: stamina under
-- 50%) shows that resource the same way, green while it can proc; a proc counter (Pearls of Ehlnofey)
-- shows its count as the big number, red while procs are wasted (full ultimate). A running proc gets a
-- green frame.
local GROUP_ICON = "/esoui/art/mainmenu/menubar_group_up.dds"
local FRAME_SQUARE = "/esoui/art/actionbar/gamepad/gp_abilityframe64.dds"     -- what Cooldowns uses
local FRAME_ROUND = "/esoui/art/actionbar/passiveabilityframe_round_up.dds"
local CARD = {
    max = { 0.36, 0.95, 0.45, 1 }, part = { 1, 0.80, 0.30, 1 }, none = { 0.62, 0.62, 0.62, 1 },
    info = { 0.45, 0.85, 1, 1 }, wasted = { 0.95, 0.30, 0.30, 1 },
    frame = { 1, 1, 1, 0.9 }, frameDown = { 0.5, 0.5, 0.5, 1 },
    gaugeOk = { 0.30, 0.90, 0.40, 0.45 }, gaugeBad = { 0.90, 0.25, 0.25, 0.45 },
    gauge = { magicka = { 0.30, 0.55, 1, 0.42 }, stamina = { 0.35, 0.85, 0.40, 0.42 },
              ultimate = { 0.95, 0.78, 0.30, 0.42 }, health = { 0.85, 0.25, 0.25, 0.42 } },
}
D.CARD = CARD

-- With the game's ability frame drawn over a proc icon, the frame's dark band covers the icon's edge: the
-- stack count, the buff time, the players count and the resource gauge move inside the frame's opening
-- so they sit on the picture, not on the frame.
local FRAME_BAND = 0.1      -- the frame's band, as a share of the icon size
-- [position] = { point, x sign, y sign, alignment }
-- "Trim the icon's own edge": the share cut off each side (other addons crop ability icons the same way: Alpha Squad
-- UI 0.04, Vixen's Group Frames 0.07)
local function IconTrim(ds)
    return math.max(0, ds.iconTrim or 0) / 100
end
D.IconTrim = IconTrim

local STACK_POS = {
    bottomright = { BOTTOMRIGHT, -1, -1, TEXT_ALIGN_RIGHT }, bottomleft = { BOTTOMLEFT, 1, -1, TEXT_ALIGN_LEFT },
    topright = { TOPRIGHT, -1, 1, TEXT_ALIGN_RIGHT }, topleft = { TOPLEFT, 1, 1, TEXT_ALIGN_LEFT },
    top = { TOP, 0, 1, TEXT_ALIGN_CENTER }, bottom = { BOTTOM, 0, -1, TEXT_ALIGN_CENTER },
}
local function CardInset(it, inset)
    if it.cardInset == inset then return end
    it.cardInset = inset
    local c = it.control
    -- the stack count in the corner (or edge) the tracker picked
    local sp = STACK_POS[it.stackPos or "bottomright"] or STACK_POS.bottomright
    it.stack:ClearAnchors()
    it.stack:SetAnchor(sp[1], c, sp[1], sp[2] * (2 + inset), sp[3] * inset)
    it.stack:SetHorizontalAlignment(sp[4])
    -- (the corner numbers move by "Buff time: move" / "Players: move", out of the icon too)
    local o = it.cornerMove or {}
    it.info:ClearAnchors()
    it.info:SetAnchor(TOPRIGHT, c, TOPRIGHT, -2 - inset + (o.ix or 0), inset + (o.iy or 0))
    it.alliesIcon:ClearAnchors()
    -- raised by half the gap between the line and the icon, so the number's line ends at the same edge
    -- distance as the buff time's line starts at the top
    local lift = math.floor(((it.cornerLine or 0) - (it.cornerFont or 0)) / 2 + 0.5)
    it.alliesIcon:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, 2 + inset + (o.ax or 0), -inset - lift + (o.ay or 0))
    local e = 2 + inset
    it.gauge:ClearAnchors()
    it.gauge:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, e, -e)
    it.gauge:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -e, -e)
    it.band:ClearAnchors()
    it.band:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, e, -e)
    it.band:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -e, -e)
    it.mark:SetDimensions(math.max(4, (it.frameSize or 40) - 2 - 2 * inset), 3)
end

-- The big number between the corner numbers and the % strip (at the default size they'd touch).
-- The free height is measured between the GLYPHS (digits are ~0.72 of the font size, centred in a line
-- ~1.3x the size): below the top corner's digits, above the strip's / the bottom corners' digits, with a
-- small gap; the big number is sized to fit it (never above its usual size, and a font size the player set
-- is kept) and centred in it. The label itself stays a full line tall (a shorter label cuts the text).
-- Also applies "Timer text: move" (ExoY's indicator offset).
local GLYPH = 0.72
function FitBigNumber(it, ds, on, strip, info, bottomCorner)
    local sz = it.frameSize or ds.iconSize
    local inset = it.cardInset or 0
    local base = Style.FontSize(ds, sz, 0.38, 11, 32)
    local fs, cy = base, 0
    if on and (strip or info or bottomCorner) then
        local e = 2 + inset
        local gap = math.max(1, math.floor(sz / 32 + 0.5))
        local top, bottom = e, sz - e
        local cf, line = it.cornerFont or 12, it.cornerLine or 16
        if info then top = inset + line / 2 + cf * GLYPH / 2 end
        if strip then
            local bandTop = sz - e - (it.bandH or 12)
            bottom = bandTop + (it.bandH or 12) / 2 - (it.bandFont or 10) * GLYPH / 2
        elseif bottomCorner then
            local bf = math.max(cf, it.stackFont or cf)
            bottom = sz - inset - math.ceil(bf * 1.3) / 2 - bf * GLYPH / 2
        end
        local avail = bottom - top - 2 * gap
        if not (ds.fontSize and ds.fontSize > 0) then
            fs = math.max(8, math.min(base, math.floor(avail / GLYPH)))
        end
        cy = math.floor((top + bottom) / 2 - sz / 2 + 0.5)
    end
    local ox, oy = ds.timerOffsetX or 0, ds.timerOffsetY or 0
    local key = fs .. ":" .. cy .. ":" .. ox .. ":" .. oy .. ":" .. sz
    if it.timeFit == key then return end
    it.timeFit = key
    local face, effect = ds.fontFace, ds.fontEffect
    it.time:SetFont(effect == "none" and string.format("$(%s)|%d", face, fs) or string.format("$(%s)|%d|%s", face, fs, effect))
    it.time:SetDimensions(sz + 20, math.ceil(fs * 1.35))
    it.time:ClearAnchors()
    it.time:SetAnchor(CENTER, it.control, CENTER, ox, cy + oy)
end

-- The proc card colours, from the tracker (Text & colors > Proc colors) with the built-in palette as the
-- default: full bonus / running / can proc, partial bonus, can't proc / wasted, the blue buff-time number.
local function Palette(ds)
    local ok, part, bad = ds.procColorOk or CARD.max, ds.procColorPart or CARD.part, ds.procColorBad or CARD.wasted
    return {
        max = ok, part = part, none = CARD.none, wasted = bad, info = ds.procColorInfo or CARD.info,
        gaugeOk = { ok[1], ok[2], ok[3], 0.45 }, gaugeBad = { bad[1], bad[2], bad[3], 0.45 },
    }
end

function SetCard(it, display, s, look, target)
    local ds = display.ds
    local on = ds.procCards and display.kind ~= "heads" and display.kind ~= "onframes"
    local P = Palette(ds)
    local framedNow = on and ds.gameFrame and s.procKey ~= nil
    CardInset(it, framedNow and math.floor((it.frameSize or ds.iconSize) * FRAME_BAND + 0.5) or 0)
    -- (the gauge and its line can be switched off -- the state colours stay: green while it runs or can proc, the
    -- cooldown look while it can't)
    local gauge = on and s.gauge ~= nil and ds.procGauge
    it.gauge:SetHidden(not gauge)
    local strip = gauge and ds.procPercent
    it.band:SetHidden(not strip)
    it.bandText:SetHidden(not strip)
    it.mark:SetHidden(not (gauge and s.gaugeMark))
    if gauge then
        local inner = (it.size or ds.iconSize) - 4 - 2 * (it.cardInset or 0)
        -- with a line (the proc / full-bonus threshold): green at or below it, red above it;
        -- otherwise the resource's own colour (ultimate sets)
        local g = CARD.gauge[s.gaugePower or "ultimate"] or CARD.gauge.ultimate
        if s.gaugeMark then g = (s.level == "max") and P.gaugeOk or P.gaugeBad end
        it.gauge:SetCenterColor(g[1], g[2], g[3], g[4])
        it.gauge:SetHeight(math.max(1, inner * U.Clamp(s.gauge, 0, 1)))
        if s.gaugeMark then
            it.mark:ClearAnchors()
            it.mark:SetAnchor(CENTER, it.control, BOTTOM, 0, -(2 + (it.cardInset or 0) + inner * s.gaugeMark))
        end
        local lc = P[s.level or "none"] or P.none
        it.bandText:SetText(s.badge or "")
        it.bandText:SetColor(lc[1], lc[2], lc[3], 1)
        it.band:SetCenterColor(lc[1] * 0.18, lc[2] * 0.18, lc[3] * 0.18, 0.78)
        -- the bonus: big, in the level colour (a rule's timer / text colour still wins). A gated proc's
        -- number is its timer: it keeps the timer colours.
        if not (look and (look.timerColor or look.textColor)) then
            if s.counted then
                -- proc counter: red while the proc is wasted (Pearls with a full ultimate), else gold
                local cc = s.wasted and P.wasted or P.part
                it.time:SetColor(cc[1], cc[2], cc[3], 1)
            elseif not s.gate then
                it.time:SetColor(lc[1], lc[2], lc[3], 1)
            end
        end
        if s.counted then it.stack:SetHidden(true) end     -- the count is the big number
    end
    local info = on and s.info ~= nil
    it.info:SetHidden(not info)
    if info then
        it.info:SetText(U.FormatTemplate("{info}", s, 0))
        local ic = s.infoFull and P.max or P.info      -- green at the maximum (like ExoY's "max")
        it.info:SetColor(ic[1], ic[2], ic[3], 1)
    end
    -- stacks coloured by how full they are (ExoY: green at the most, Z'en low / medium / high)
    if on and s.stackLevel and not (look and look.stackColor) and not ds.separateTextColors then
        local sc = (s.stackLevel == "max" and P.max) or (s.stackLevel == "bad" and P.wasted) or (s.stackLevel == "info" and P.info) or P.part
        it.stack:SetColor(sc[1], sc[2], sc[3], 1)
    end
    -- the game's ability frame around proc icons (round for class passives), tinted by state
    local framed = on and ds.gameFrame and s.procKey ~= nil
    it.gameFrame:SetHidden(not framed)
    if framed then
        local round = s.procKind == "passive"
        local tex = round and FRAME_ROUND or FRAME_SQUARE
        if it.gameFrameTex ~= tex then it.gameFrame:SetTexture(tex); it.gameFrameTex = tex end
        local fs = it.frameSize or ds.iconSize
        if round then fs = fs + math.floor(fs * 5 / 64 + 0.5) end
        it.gameFrame:SetDimensions(fs, fs)
        local fc
        if gauge then fc = (s.level == "max" and P.max) or (s.level == "part" and P.part) or CARD.frame
        elseif s.cooldown or s.phase == 2 then fc = CARD.frameDown
        elseif s.active then fc = P.max
        elseif s.gate and s.level == "max" then fc = P.max       -- (gauge hidden: ready and able to proc)
        else fc = CARD.frame end
        it.gameFrame:SetColor(fc[1], fc[2], fc[3], fc[4] or 1)
    end
    local allies = on and ((s.allies or 0) > 0 or (s.alliesZero and s.allies == 0))
    it.alliesIcon:SetHidden(not allies or ds.procAlliesIcon == false)
    it.allies:SetHidden(not allies)
    if allies then
        it.allies:SetText(tostring(s.allies))
        -- green: it reached everyone it could; gold: fewer
        local ac = (s.alliesFull and P.max) or (s.alliesLow and P.part) or WHITE
        it.allies:SetColor(ac[1], ac[2], ac[3], 1)
    end
    -- (a corner number moved away no longer takes room from the big number)
    local infoIn = info and (ds.procInfoX or 0) == 0 and (ds.procInfoY or 0) == 0
    local alliesIn = allies and (ds.procAlliesX or 0) == 0 and (ds.procAlliesY or 0) == 0
    if display.kind ~= "heads" and display.kind ~= "onframes" then FitBigNumber(it, ds, on, strip, infoIn, alliesIn or not it.stack:IsHidden()) end
    -- the frame tells the state, unless a rule or the target highlight already coloured it
    if on and not it.glowing and not target and not (look and look.color) and (s.procKey or gauge) then
        local c
        if s.gate then
            -- running, or ready and able to proc (under the limit): green; on cooldown / can't proc: plain
            c = ((s.active and not s.cooldown and s.phase ~= 2) or (s.ready and s.level == "max")) and P.max or nil
        elseif gauge then c = (s.level == "max" and P.max) or (s.level == "part" and P.part) or nil
        elseif s.active and not s.cooldown and s.phase ~= 2 then c = P.max end
        if c then it.edge:SetEdgeColor(c[1], c[2], c[3], 1) end
    end
end

Items.icons = {}

function Items.icons.Create(display)
    local cell = WM:CreateControl(nil, display.content, CT_CONTROL)
    local it = { control = cell, type = "icons" }
    -- the plate behind the icon: no edge of its own (a backdrop always draws its edge INSIDE itself, ignoring
    -- Border thickness). The outline is
    -- it.edge, outside the icon, as thick as Border thickness, black when nothing colours it.
    it.frame = Backdrop(cell, { 0, 0, 0, 0.6 }, NONE, 1, 1)
    it.frame:SetAnchorFill()
    it.ghost = WM:CreateControl(nil, cell, CT_TEXTURE)     -- faded full icon behind a shrinking one
    it.ghost:SetDrawLevel(1)
    it.ghost:SetAnchor(TOPLEFT, cell, TOPLEFT, 2, 2)
    it.ghost:SetAnchor(BOTTOMRIGHT, cell, BOTTOMRIGHT, -2, -2)
    it.ghost:SetDesaturation(1)
    it.ghost:SetAlpha(0.3)
    it.ghost:SetHidden(true)
    it.icon = WM:CreateControl(nil, cell, CT_TEXTURE)
    it.icon:SetDrawLevel(2)
    it.icon:SetAnchor(TOPLEFT, cell, TOPLEFT, 2, 2)
    it.icon:SetAnchor(BOTTOMRIGHT, cell, BOTTOMRIGHT, -2, -2)
    it.sweep = Backdrop(cell, { 0, 0, 0, 0.62 }, NONE, 1, 3)
    it.time = Label(cell, 5, TEXT_ALIGN_CENTER)
    it.time:SetAnchor(CENTER, cell, CENTER, 0, 0)
    it.stack = Label(cell, 5, TEXT_ALIGN_RIGHT)
    it.stack:SetAnchor(BOTTOMRIGHT, cell, BOTTOMRIGHT, -2, 0)
    it.name = Label(cell, 5, TEXT_ALIGN_CENTER)
    it.edge = Backdrop(cell, NONE, NONE, 2, 10)
    it.edge:SetAnchor(TOPLEFT, cell, TOPLEFT, -1, -1)
    it.edge:SetAnchor(BOTTOMRIGHT, cell, BOTTOMRIGHT, 1, 1)
    it.edge:SetDrawLayer(DL_OVERLAY)
    -- proc card extras (created hidden; see SetCard)
    it.gauge = Backdrop(cell, NONE, NONE, 0, 3)          -- resource level, filling up from the bottom
    it.gauge:SetHidden(true)
    it.mark = Backdrop(cell, { 1, 1, 1, 0.9 }, { 0, 0, 0, 0.9 }, 1, 4)   -- where the bonus is full
    it.mark:SetHidden(true)
    it.band = Backdrop(cell, { 0, 0, 0, 0.62 }, NONE, 0, 4)   -- resource % strip along the bottom
    it.band:SetHidden(true)
    it.bandText = Label(cell, 6, TEXT_ALIGN_CENTER)
    it.bandText:SetAnchor(CENTER, it.band, CENTER, 0, 0)
    it.bandText:SetHidden(true)
    it.info = Label(cell, 6, TEXT_ALIGN_RIGHT)            -- the proc's buff: seconds left on you
    it.info:SetAnchor(TOPRIGHT, cell, TOPRIGHT, -2, 0)
    it.info:SetHidden(true)
    it.alliesIcon = WM:CreateControl(nil, cell, CT_TEXTURE)  -- ...and how many allies have it from you
    it.alliesIcon:SetTexture(GROUP_ICON)
    it.alliesIcon:SetDrawLevel(6)
    it.alliesIcon:SetHidden(true)
    it.gameFrame = WM:CreateControl(nil, cell, CT_TEXTURE)  -- the action bar's own ability frame (like Cooldowns)
    it.gameFrame:SetDrawLevel(4)
    it.gameFrame:SetAnchor(CENTER, cell, CENTER, 0, 0)
    it.gameFrame:SetHidden(true)
    it.allies = Label(cell, 6, TEXT_ALIGN_LEFT)
    it.allies:SetAnchor(LEFT, it.alliesIcon, RIGHT, 0, 0)
    it.allies:SetHidden(true)
    return it
end

function Items.icons.Configure(it, display)
    local ds = display.ds
    local sz = ds.iconSize
    it.control:SetDimensions(sz, sz)
    -- the picture's distance from its square: Icon padding, 0 = the picture fills the square
    local pad = ds.iconPadding or 2
    -- ...and "Trim the icon's own edge": the game's ability icons have a thin dark rim drawn into the picture, so even
    -- with no padding and no background a ~1 px dark line stays inside the border. Other addons crop it the
    -- same way (Vixen's Group Frames 0.07, Alpha Squad UI 0.04 of each side, with SetTextureCoords).
    local cr = IconTrim(ds)
    for _, tex in ipairs({ it.icon, it.ghost }) do
        tex:ClearAnchors()
        tex:SetAnchor(TOPLEFT, it.control, TOPLEFT, pad, pad)
        tex:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, -pad, -pad)
        tex:SetTextureCoords(cr, 1 - cr, cr, 1 - cr)
    end
    it.shrunk = nil
    it.ghost:SetHidden(true)          -- (the shrinking timer shows it again)
    -- the coloured border: drawn just outside the icon, as thick as the tracker says (0: no plain outline; a
    -- glow, the target highlight or a rule's colour still draw 1 px)
    local b = math.max(1, ds.borderSize or 2)
    it.edge:ClearAnchors()
    it.edge:SetAnchor(TOPLEFT, it.control, TOPLEFT, -b, -b)
    it.edge:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, b, b)
    it.edge:SetEdgeTexture(nil, 1, 1, b)
    local inner = sz - 4
    it.gauge:ClearAnchors()
    it.gauge:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, 2, -2)
    it.gauge:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, -2, -2)
    it.mark:SetDimensions(inner + 2, 3)
    local bandH = math.max(9, math.floor(sz * 0.24))
    it.band:ClearAnchors()
    it.band:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, 2, -2)
    it.band:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, -2, -2)
    it.band:SetHeight(bandH)
    it.bandText:SetFont(Style.IconFont(ds, sz, 0.21, 8, 22))
    it.bandH, it.bandFont = bandH, U.Clamp(math.floor(sz * 0.21 + 0.5), 8, 22)
    it.bandText:SetDimensions(inner, bandH)
    -- the two corner numbers match: same font, same line height; the players icon is as tall as the
    -- digits and sits on the same line as its number
    local fpx = U.Clamp(math.floor(sz * 0.24 + 0.5), 9, 26)
    local lineH = math.ceil(fpx * 1.3)
    it.cornerLine, it.cornerFont = lineH, fpx
    -- "Buff time: size" / "Players: size" (0 = the corner size above)
    local ipx = (ds.procInfoSize or 0) > 0 and ds.procInfoSize or fpx
    local apx = (ds.procAlliesSize or 0) > 0 and ds.procAlliesSize or fpx
    it.info:SetFont(Style.FontAt(ds, ipx))
    it.info:SetDimensions(math.max(inner, math.ceil(ipx * 3)), math.ceil(ipx * 1.3))
    -- the players icon as tall as its digits; "Players icon" off: no icon (the count starts where it was)
    it.alliesIcon:SetDimensions(ds.procAlliesIcon == false and 0 or apx, apx)
    it.allies:SetFont(Style.FontAt(ds, apx))
    it.allies:SetDimensions(math.max(inner, math.ceil(apx * 3)), math.ceil(apx * 1.3))
    it.cornerMove = { ix = ds.procInfoX or 0, iy = ds.procInfoY or 0, ax = ds.procAlliesX or 0, ay = ds.procAlliesY or 0 }
    it.allies:ClearAnchors()
    it.allies:SetAnchor(LEFT, it.alliesIcon, RIGHT, 1, 0)
    it.frameSize = sz
    it.cardInset = nil          -- re-placed by SetCard (inside the game frame or not)
    it.time:SetFont(Style.Font(ds, sz, 0.38, 11, 32))
    local ss = (ds.iconStackSize or 0) > 0 and ds.iconStackSize or U.Clamp(math.floor(sz * 0.3 + 0.5), 10, 28)
    it.stack:SetFont(Style.FontAt(ds, ss))
    it.stack:SetHeight(math.ceil(ss * 1.3))
    it.stackFont = ss
    it.stackPos = ds.iconStackPos
    it.cardInset = nil
    it.timeFit = nil
    it.name:SetFont(Style.Font(ds, sz, 0.28, 10, 18))
    it.name:SetDimensions(sz + 30, 18)
    it.name:ClearAnchors()
    it.name:SetAnchor(TOP, it.control, BOTTOM, 0, 1)
    it.configured = display.configVersion
end

function Items.icons.Set(it, display, s, now)
    local ds = display.ds
    local look = s.look
    it.state = s
    it.icon:SetTexture(s.icon or C.DEFAULT_ICON)
    local tint = display.ds.iconTint                   -- "Icon tint": darken / colour a too-bright icon
    it.icon:SetColor(tint[1], tint[2], tint[3], 1)     -- (its transparency is applied as the icon's alpha below)
    it.ghost:SetTexture(s.icon or C.DEFAULT_ICON)
    it.icon:SetDesaturation(((not s.active and not s.ready and not s.expired and ds.desaturateInactive)
        or (s.cooldown and ds.cooldownDesaturate) or (look and look.grey)) and 1 or 0)
    -- "Icon tint" transparency = how see-through the icon picture is (0% = only the border, e.g. a ring around
    -- a potion slot). The border, timer and stacks stay as they are.
    local tintA = ds.iconTint[4] or 1
    it.icon:SetAlpha(((s.active or s.ready or s.expired) and 1 or 0.55) * tintA)
    it.ghost:SetAlpha(0.3 * tintA)
    local hasStacks = ds.showStacks and ((s.stacks or 0) > 1 or (s.allStacks and s.active and s.stacks ~= nil))
    it.stack:SetHidden(not hasStacks)
    if hasStacks then it.stack:SetText(tostring(s.stacks)) end
    it.time:SetHidden(not ds.showTimer)
    local showName = ds.iconLabelFormat ~= ""
    it.name:SetHidden(not showName)
    if showName then it.name:SetText(U.FormatTemplate(ds.iconLabelFormat, s, now, ds.timeFormat, ds.numberFormat)) end
    local tc, timerC, stackC = TextColors(ds, look)
    if s.cooldown and not (look and (look.timerColor or look.textColor)) then timerC = ds.cooldownColor end
    Style.SetColor(it.time, timerC); Style.SetColor(it.stack, stackC); Style.SetColor(it.name, tc)
    -- every entry about the target is highlighted: active, missing, "ready" and just-ended ones
    local target = ds.highlightTarget and s.isTarget
    if look and look.glow then
        it.glowing = true
    else
        it.glowing = false
        local c = target and display.look.highlightEdge or ((look and look.color) or (s.expired and Style.EXPIRED)
            or BLACK)
        local plain = not (target or (look and look.color) or s.expired)
        if plain and ds.rowBorder then
            local b = ds.borderColor
            it.edge:SetEdgeColor(b[1], b[2], b[3], b[4] or 1)
        elseif plain and (ds.borderSize or 2) == 0 then
            it.edge:SetEdgeColor(0, 0, 0, 0)        -- Border thickness 0: no plain outline
        else
            it.edge:SetEdgeColor(c[1], c[2], c[3], c[4] or 1)
        end
    end
    it.control:SetScale((look and look.scale) or 1)
    SetProc(it, it.icon, look and look.proc)
    -- the square behind the picture: Icon background (Text & colors), faded with the picture; a rule's "Entry
    -- background" is kept as set
    local bg = (look and look.background) or ds.iconBg or ICON_BG
    it.frame:SetCenterColor(bg[1], bg[2], bg[3], (bg[4] or 1) * ((look and look.background) and 1 or tintA))
    it.lastTimeText = nil
    SetCard(it, display, s, look, target)
end

function Items.icons.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s then return end
    local look = s.look
    local sz = it.size or ds.iconSize
    local frac = Style.Fraction(s, now, ds)
    local timed = s.active and (s.duration or 0) > 0 and (s.expire or 0) > 0
    local covered = 0
    if s.pct and s.max and not s.text then covered = 1 - frac elseif timed then covered = 1 - frac end
    if ds.iconTimer == "none" then covered = 0 end     -- no sweep, no shrinking
    local shrink = ds.iconTimer == "shrinkV" or ds.iconTimer == "shrinkH"
    local pad, cr = ds.iconPadding or 2, IconTrim(ds)
    if shrink or it.shrunk then
        -- the icon itself empties (cropped, not squashed); a faded copy shows what's gone
        local inner = sz - 2 * pad
        local f = shrink and math.max(0.001, 1 - covered) or 1
        local span = 1 - 2 * cr
        it.icon:ClearAnchors()
        if shrink and ds.iconTimer == "shrinkH" then
            it.icon:SetAnchor(TOPLEFT, it.control, TOPLEFT, pad, pad)
            it.icon:SetDimensions(inner * f, inner)
            it.icon:SetTextureCoords(cr, cr + span * f, cr, 1 - cr)
        elseif shrink then
            it.icon:SetAnchor(BOTTOMLEFT, it.control, BOTTOMLEFT, pad, -pad)
            it.icon:SetDimensions(inner, inner * f)
            it.icon:SetTextureCoords(cr, 1 - cr, 1 - cr - span * f, 1 - cr)
        else
            it.icon:SetAnchor(TOPLEFT, it.control, TOPLEFT, pad, pad)
            it.icon:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, -pad, -pad)
            it.icon:SetTextureCoords(cr, 1 - cr, cr, 1 - cr)
        end
        it.ghost:SetHidden(not shrink)
        it.shrunk = shrink
        covered = 0
    end
    if covered > 0.001 then
        it.sweep:SetHidden(false)
        it.sweep:ClearAnchors()
        it.sweep:SetAnchor(TOPLEFT, it.control, TOPLEFT, pad, pad)
        it.sweep:SetAnchor(TOPRIGHT, it.control, TOPRIGHT, -pad, pad)
        it.sweep:SetHeight(math.max(1, (sz - 2 * pad) * covered))
    else
        it.sweep:SetHidden(true)
    end
    if ds.showTimer then
        local text = ""
        if s.text then text = s.text
        elseif s.fillUp then text = string.format("%d%%", math.floor(frac * 100))
        elseif s.pct and s.max then text = string.format("%d%%", math.floor(s.pct + 0.5))
        elseif s.expired then text = "+" .. U.FormatTime(now - s.endedAt, ds.timeFormat)
        elseif timed then text = U.FormatTime(TimeLeft(ds, s, now), ds.timeFormat) end
        if text ~= it.lastTimeText then it.time:SetText(text); it.lastTimeText = text end
        if timed and not s.cooldown and not (look and (look.textColor or look.timerColor)) and not ds.separateTextColors then
            local c = Style.Color(ds, frac)
            if ds.colorMode ~= "solid" and frac < 0.34 then it.time:SetColor(c[1], c[2], c[3], 1) end
        end
    end
    local alpha = 1
    if (look and look.pulse) or Style.ShouldBlink(ds, s, now) then alpha = Style.PulseAlpha(nowMs, 0.35) end
    it.control:SetAlpha(alpha * (it.headAlpha or 1) * ((look and look.alpha) or 1))
    if it.glowing then
        local g = look.glow
        it.edge:SetEdgeColor(g[1], g[2], g[3], (g[4] or 1) * Style.PulseAlpha(nowMs, 0.25))
    end
end

-- Above heads ----------------------------------------------------------------
-- Icon cells like "icons", placed every frame over their unit by DT.World (Display/World.lua),
-- which also sizes them (distance shrink x rule scale) and fades them with distance.

Items.heads = {}

function Items.heads.Create(display)
    local it = Items.icons.Create(display)
    it.type = "heads"
    return it
end

function Items.heads.Configure(it, display)
    -- the icon's own look as on "Icons": Icon padding, Trim the icon's own edge, Border thickness
    Items.icons.Configure(it, display)
    it.size, it.timeFont, it.stackFont = nil, nil, nil
    it.name:SetHidden(true)
    it.configured = display.configVersion
end

function Items.heads.Set(it, display, s, now)
    Items.icons.Set(it, display, s, now)
    -- Above heads, a "missing" icon IS the alert (e.g. "this ally has no Major Courage"): full colour.
    -- Only in "Always" mode, where lit and missing icons sit side by side, does missing go grey.
    -- A rule's "Grey icon" still greys it (e.g. "I'm in combat = no").
    local tr = display.tracker and display.tracker.trigger
    if not s.active and not s.expired and not (s.look and s.look.grey)
        and not (tr and tr.mode == "always" and display.ds.desaturateInactive) then
        it.icon:SetDesaturation(0)
        it.icon:SetAlpha(1)
    end
    it.name:SetHidden(true)
    it.control:SetScale(1)
    -- stays hidden until DT.World has placed it over its unit (no flash at a stale position)
    if not it.placed then it.control:SetHidden(true) end
    it.lookScale = (s.look and s.look.scale) or 1
end

Items.heads.Animate = Items.icons.Animate

-- Size an above-heads cell (called by DT.World when the wanted size changes).
function D.SizeHeadItem(it, display, size)
    if it.size and math.abs(it.size - size) < 0.75 then return end
    it.size = size
    it.control:SetDimensions(size, size)
    local ds = display.ds
    local tf = Style.Font(ds, size, 0.38, 10, 32)
    -- Stack count size (Text & colors) as on "Icons"; Auto follows the icon's size
    local sf = (ds.iconStackSize or 0) > 0 and Style.FontAt(ds, ds.iconStackSize) or Style.Font(ds, size, 0.3, 9, 24)
    if tf ~= it.timeFont then it.time:SetFont(tf); it.timeFont = tf end
    if sf ~= it.stackFont then it.stack:SetFont(sf); it.stackFont = sf end
    -- "Timer text: move right / left / down / up" as on "Icons"
    it.time:ClearAnchors()
    it.time:SetAnchor(CENTER, it.control, CENTER, ds.timerOffsetX or 0, ds.timerOffsetY or 0)
end
