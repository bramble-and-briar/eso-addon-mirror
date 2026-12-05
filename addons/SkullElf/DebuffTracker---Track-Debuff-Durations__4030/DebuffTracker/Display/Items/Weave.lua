-- The weave strip (display "Weave strip", trigger "Weaving").

local DT = DebuffTracker
local D = DT.Displays
local U = DT.Util
local C = DT.Const
local Style = DT.Style
local WM = WINDOW_MANAGER
local Items, Display, P = D.Items, D.Display, D.Parts
local Backdrop, Label, NONE, WHITE, BLACK, ICON_BG = P.Backdrop, P.Label, P.NONE, P.WHITE, P.BLACK, P.ICON_BG
local TextColors, TimeLeft, SetProc = P.TextColors, P.TimeLeft, P.SetProc

-- Weave strip ----------------------------------------------------------------
-- One column per skill you cast (trigger "Weaving", Core/Weave.lua), the newest on the right -- quiet when it's clean,
-- loud when it's not:
--   * the skill as a DebuffTracker icon tile; greyed when no light attack went in;
--   * under it a thin line that only grows with the time lost (empty = on time), in the colour of how it went;
--   * under that the ms in its colour -- an on-time 0 in the good colour; M / X / Q in red when the light attack
--     didn't make it; a small blue B tag on the icon's corner for a bash-weave;
--   * the fight's average as one of DebuffTracker's number tiles at the end of the strip (the Meter display's look: a
--     dark plate, a coloured line on its left, a gold caption, a big number).
-- Motion: a new skill's line grows to its length, the average rolls to its new value (like the Meter tiles).
-- Nothing round it, no header; nothing shown until the first skill of a fight. Empty slots draw nothing.

Items.weave = {}
local WEAVE_QUIET = { 0.60, 0.63, 0.66, 1 }       -- an on-time 0: there, but not asking for attention
local WEAVE_GROW = 0.22                           -- s: a new line grows in

local function WeaveLineH(ds) return math.max(3, math.floor(ds.iconSize * 0.1 + 0.5)) end
local function WeaveNumFs(ds) return U.Clamp(math.floor(ds.iconSize * 0.33 + 0.5), 11, 26) end
-- a column: the icon, 3 px, the line, the number's line
function D.WeaveCellH(ds) return ds.iconSize + 3 + WeaveLineH(ds) + math.ceil(WeaveNumFs(ds) * 1.3) end
local function EaseOut3(t) t = U.Clamp(t, 0, 1); return 1 - (1 - t) ^ 3 end

function Items.weave.Create(display)
    local it = Items.icons.Create(display)
    it.type = "weave"
    it.track = WM:CreateControl(nil, it.control, CT_TEXTURE)
    it.track:SetDrawLevel(2)
    it.line = WM:CreateControl(nil, it.control, CT_TEXTURE)
    it.line:SetDrawLevel(3)
    it.num = Label(it.control, 6, TEXT_ALIGN_CENTER)
    return it
end

function Items.weave.Configure(it, display)
    Items.icons.Configure(it, display)
    local ds = display.ds
    for _, c in ipairs({ it.name, it.time, it.stack, it.gauge, it.mark, it.gameFrame, it.alliesIcon, it.allies, it.sweep, it.ghost,
            it.band, it.bandText }) do
        c:SetHidden(true)
    end
    local w, lh, fs = ds.iconSize, WeaveLineH(ds), WeaveNumFs(ds)
    it.lineH = lh
    it.track:ClearAnchors()
    it.track:SetAnchor(TOPLEFT, it.control, BOTTOMLEFT, 0, 3)
    it.track:SetDimensions(w, lh)
    it.track:SetColor(0, 0, 0, 0.55)
    it.line:ClearAnchors()
    it.line:SetAnchor(TOPLEFT, it.track, TOPLEFT, 0, 0)
    it.line:SetHeight(lh)
    it.num:SetFont(Style.FontAt(ds, fs))
    it.num:ClearAnchors()
    it.num:SetAnchor(TOP, it.track, BOTTOM, 0, 0)
    it.num:SetDimensions(w + 12, math.ceil(fs * 1.3))
    -- the bash-weave's tag: small, on the icon's top right corner
    local bs = math.max(11, math.floor(w * 0.32 + 0.5))
    it.info:SetFont(Style.FontAt(ds, bs))
    it.info:ClearAnchors()
    it.info:SetAnchor(TOPRIGHT, it.control, TOPRIGHT, -1, -math.floor(bs * 0.12))
    it.info:SetDimensions(w, math.ceil(bs * 1.3))
    it.lineLen, it.lineShown = nil, nil
end

-- the colour for a time lost: good up to weaveGoodMs, okay half way to weaveSlowMs, slow from it on (blended)
function D.WeaveColor(ds, delay)
    local good, slow = ds.weaveGoodMs, ds.weaveSlowMs
    if delay <= good then return ds.weaveGoodColor end
    if delay >= slow then return ds.weaveSlowColor end
    local mid = (good + slow) / 2
    if delay <= mid then return U.LerpColor(ds.weaveGoodColor, ds.weaveOkColor, (delay - good) / math.max(1, mid - good)) end
    return U.LerpColor(ds.weaveOkColor, ds.weaveSlowColor, (delay - mid) / math.max(1, slow - mid))
end

-- the number under the line: the ms (0 = on time or early), the letter when the light attack didn't make it
function D.WeaveText(s)
    if s.weaveEmpty or not s.weaveSettled then return "" end
    if s.weaveLight ~= "ok" then return s.weaveLetter or "" end
    if not s.weaveDelay then return "" end
    return tostring((s.weaveDelay <= 1) and 0 or math.floor(s.weaveDelay + 0.5))
end

function Items.weave.Set(it, display, s, now)
    local ds = display.ds
    local look = s.look
    if it.state == nil or it.state.key ~= s.key then it.bornAt, it.lineShown = now, nil end
    it.state = s
    it.control:SetHidden(s.weaveEmpty == true)
    if s.weaveEmpty then return end
    local bg = (look and look.background) or ds.iconBg or ICON_BG
    it.frame:SetCenterColor(bg[1], bg[2], bg[3], bg[4] or 1)
    local missed = s.weaveSettled and s.weaveLight ~= "ok"
    local showIcon = ds.weaveIcons and s.icon ~= nil
    it.icon:SetHidden(not showIcon)
    if showIcon then
        it.icon:SetTexture(s.icon)
        local tint = ds.iconTint
        it.icon:SetColor(tint[1], tint[2], tint[3], 1)
        it.icon:SetDesaturation(missed and 0.8 or 0)
        it.icon:SetAlpha((missed and 0.6 or 1) * (tint[4] or 1))
    end
    if look and look.glow then
        it.glowing = true
    else
        it.glowing = false
        local b = ds.rowBorder and ds.borderColor or nil
        if b then it.edge:SetEdgeColor(b[1], b[2], b[3], b[4] or 1)
        else it.edge:SetEdgeColor(0, 0, 0, (ds.borderSize or 2) == 0 and 0 or 0.85) end
    end
    -- how it went: the line's length and colour, the number's colour
    local c, len = nil, 0
    if s.weaveSettled and not missed and s.weaveDelay then
        c = D.WeaveColor(ds, s.weaveDelay)
        len = s.weaveDelay <= ds.weaveGoodMs and 0 or U.Clamp(s.weaveDelay / ds.weaveScaleMs, 0, 1)
    end
    if look and look.color then c = look.color end
    it.lineColor, it.lineTarget = c, len
    local text = D.WeaveText(s)
    it.num:SetText(text)
    local nc
    if look and look.textColor then nc = look.textColor
    elseif missed then nc = ds.weaveMissColor
    elseif s.weaveDelay and s.weaveDelay <= ds.weaveGoodMs then nc = ds.weaveGoodColor     -- on time: good, not just "nothing"
    else nc = c or WEAVE_QUIET end
    it.num:SetColor(nc[1], nc[2], nc[3], nc[4] or 1)
    local bash = s.weaveSettled and s.weaveLight == "ok" and s.weaveBash and (s.weaveLetter or "") ~= ""
    it.info:SetHidden(not bash)
    if bash then
        it.info:SetText(s.weaveLetter)
        local ic = ds.procColorInfo or CARD.info
        it.info:SetColor(ic[1], ic[2], ic[3], 1)
    end
    it.control:SetScale(1)
end

function Items.weave.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s or s.weaveEmpty then return end
    local look = s.look
    -- the line grows in once the skill is judged
    local target = it.lineTarget or 0
    if target > 0 and it.lineColor then
        if not it.lineShown then it.lineShown = now end
        local f = EaseOut3((now - it.lineShown) / WEAVE_GROW)
        local w = math.floor(target * ds.iconSize * f + 0.5)
        if w ~= it.lineLen then
            it.lineLen = w
            it.line:SetWidth(math.max(1, w))
        end
        it.line:SetHidden(w < 1)
        local c = it.lineColor
        it.line:SetColor(c[1], c[2], c[3], c[4] or 1)
    else
        it.line:SetHidden(true)
        it.lineLen = 0
    end
    local alpha = (look and look.alpha) or 1
    if look and look.pulse then alpha = alpha * Style.PulseAlpha(nowMs, 0.35) end
    it.control:SetAlpha(alpha)
    if it.glowing and look and look.glow then
        local g = look.glow
        it.edge:SetEdgeColor(g[1], g[2], g[3], (g[4] or 1) * Style.PulseAlpha(nowMs, 0.25))
    end
end

-- The average tile: the Meter display's look (a dark plate, a coloured line on its left, a gold caption, a big number
-- that rolls to its new value).
local function WeaveTile(self)
    local t = self.weaveTile
    if t then return t end
    t = {}
    t.plate = Backdrop(self.window, { 0.055, 0.067, 0.082, 0.82 }, { 0.29, 0.32, 0.36, 1 }, 1, 1)
    t.accent = WM:CreateControl(nil, t.plate, CT_TEXTURE)
    t.accent:SetDrawLevel(2)
    t.caption = Label(t.plate, 3, TEXT_ALIGN_LEFT)
    t.value = Label(t.plate, 3, TEXT_ALIGN_LEFT)
    self.weaveTile = t
    return t
end
D.WEAVE_TILE_GAP = 10
function D.WeaveTileW(ds) return math.floor(ds.iconSize * 1.75 + 0.5) end

function Display:WeaveTileUpdate(avg, now)
    local t = self.weaveTile
    if not t or t.plate:IsHidden() then return end
    local ds = self.ds
    -- the number rolls to its new value
    if avg then
        if t.target ~= avg then t.from, t.target, t.since = t.shown or avg, avg, now end
        local f = EaseOut3((now - (t.since or now)) / 0.35)
        t.shown = (t.from or avg) + (t.target - (t.from or avg)) * f
    else
        t.shown, t.target = nil, nil
    end
    local text = t.shown and string.format("%.2fs", t.shown / 1000) or "-"
    if text ~= t.text then t.value:SetText(text); t.text = text end
    local c = t.shown and D.WeaveColor(ds, t.shown) or WEAVE_QUIET
    t.value:SetColor(c[1], c[2], c[3], 1)
    t.accent:SetColor(c[1], c[2], c[3], 1)
end

D.WeaveTile = WeaveTile
