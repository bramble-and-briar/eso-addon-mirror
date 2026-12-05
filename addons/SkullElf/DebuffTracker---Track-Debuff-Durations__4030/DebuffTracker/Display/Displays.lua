-- On-screen displays. One window per tracker; its entries (bars, icons, text lines, or a big
-- alert) are pooled per display and reused by state key, so an entry that persists between ticks
-- keeps its control (no flicker, no churn). Fill/sweep/pulse animate every frame from the state's
-- times; labels refresh at most every 0.1s.

local DT = DebuffTracker
local D = DT.Displays
local U = DT.Util
local C = DT.Const
local Style = DT.Style
local WM = WINDOW_MANAGER

local displays = {}     -- [trackerId] = display
local spare = {}        -- released display objects, reused for new trackers
local counter = 0
D.extraScenes = {}      -- scenes (besides the HUD) the displays also show in: the editor

local Display = {}
Display.__index = Display
-- display types with no window of their own: their entries are placed on other things (allies' heads, group frames)
D.NO_WINDOW = { heads = true, onframes = true }

------------------------------------------------------------------------------
-- Small control helpers
------------------------------------------------------------------------------

local function Backdrop(parent, center, edge, edgeSize, level)
    local b = WM:CreateControl(nil, parent, CT_BACKDROP)
    b:SetCenterColor(center[1], center[2], center[3], center[4])
    b:SetEdgeColor(edge[1], edge[2], edge[3], edge[4])
    -- SetEdgeTexture(file, fileWidth, fileHeight, edgeSize): the file size must be a power of two above
    -- zero even without a file; the 4th argument is the border's thickness
    b:SetEdgeTexture(nil, 1, 1, math.max(1, edgeSize or 1))
    if level then b:SetDrawLevel(level) end
    return b
end

local function Label(parent, level, align)
    local l = WM:CreateControl(nil, parent, CT_LABEL)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    l:SetMaxLineCount(1)
    if level then l:SetDrawLevel(level) end
    return l
end

local NONE = { 0, 0, 0, 0 }
-- colours used as fallbacks every update (constants, not a new table each time)
local WHITE, BLACK, ICON_BG = { 1, 1, 1, 1 }, { 0, 0, 0, 1 }, { 0, 0, 0, 0.6 }

-- "Proc highlight" rule: the game's animated action-bar proc glow around an icon (or a bar row).
local PROC_TEXTURE = "/esoui/art/actionbar/abilityhighlight_mage_med.dds"
-- text colours: rule > separate timer/stack colour (if enabled) > text colour
local function TextColors(ds, look)
    local tc = (look and look.textColor) or ds.textColor
    local timer = (look and look.timerColor) or (ds.separateTextColors and ds.timerColor) or tc
    local stack = (look and look.stackColor) or (ds.separateTextColors and ds.stackColor) or tc
    return tc, timer, stack
end
D.TextColors = TextColors

-- The number on a running ability timer: time left of the part it's in (active, then cooldown), or with
-- "Timer counts down to: ready" the time until it can happen again, also while its buff is up
local function TimeLeft(ds, s, now)
    if ds.timerTo == "ready" and (s.phase == 1 or s.cycleWhole) and (s.cdEnd or 0) > (s.expire or 0) then return s.cdEnd - now end
    return s.expire - now
end
D.TimeLeft = TimeLeft

local function SetProc(it, around, on)
    if not on then
        if it.procTex and not it.procTex:IsHidden() then
            it.procTex:SetHidden(true)
            if it.procAnim then it.procAnim:Stop() end
        end
        return
    end
    if not it.procTex then
        local t = WM:CreateControl(nil, it.control, CT_TEXTURE)
        t:SetTexture(PROC_TEXTURE)
        t:SetDrawLevel(8)
        t:SetHidden(true)
        it.procTex = t
        local timeline = ANIMATION_MANAGER:CreateTimeline()
        local anim = timeline:InsertAnimation(ANIMATION_TEXTURE, t)
        anim:SetImageData(64, 1)
        anim:SetFramerate(64)
        timeline:SetPlaybackType(ANIMATION_PLAYBACK_LOOP, LOOP_INDEFINITELY)
        it.procAnim = timeline
    end
    local t = it.procTex
    if it.procAround ~= around then
        it.procAround = around
        t:ClearAnchors()
        t:SetAnchor(TOPLEFT, around, TOPLEFT, -4, -4)
        t:SetAnchor(BOTTOMRIGHT, around, BOTTOMRIGHT, 4, 4)
    end
    if t:IsHidden() then
        t:SetHidden(false)
        if it.procAnim then it.procAnim:PlayFromStart() end
    end
end
D.SetProc = SetProc

local function GrowPoint(grow)
    if grow == "up" then return BOTTOMLEFT end
    if grow == "left" then return TOPRIGHT end
    return TOPLEFT
end

------------------------------------------------------------------------------
-- Item types
------------------------------------------------------------------------------

local Items = {}

-- shared with the item types (Display/Items/*.lua)
D.Items, D.Display = Items, Display
-- A value's text on a bar or a group frame: mode "value" (24.5k), "pct" (85%), "both" or "none"; with `shield`, a
-- damage shield on the unit follows it in the shield colour ("24.5k +6k").
function D.ValueText(mode, s, shield, shieldColor, numFmt)
    local pct = string.format("%d%%", math.floor((s.pct or 0) + 0.5))
    local text
    if mode == "none" then text = ""
    elseif mode == "pct" then text = pct
    elseif mode == "both" then text = U.NumberText(s.value, numFmt, true) .. "  " .. pct
    else text = U.NumberText(s.value, numFmt, true) end
    if shield and (s.shield or 0) > 0 then
        text = text .. (text ~= "" and " " or "") .. "|c" .. U.ColorToHex(shieldColor):sub(1, 6) .. "+" .. U.NumberText(s.shield, numFmt, true) .. "|r"
    end
    return text
end

D.Parts = {
    Backdrop = Backdrop, Label = Label, NONE = NONE, WHITE = WHITE, BLACK = BLACK, ICON_BG = ICON_BG,
    TextColors = TextColors, TimeLeft = TimeLeft, SetProc = SetProc,
}

------------------------------------------------------------------------------
-- Display object
------------------------------------------------------------------------------

local function NewDisplay()
    counter = counter + 1
    local self = setmetatable({}, Display)
    local win = WM:CreateTopLevelWindow("DebuffTracker5_Display" .. counter)
    win:SetHidden(true)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(false)
    win:SetMovable(false)
    self.window = win
    self.baseTier = win:GetDrawTier()
    self.fragment = ZO_HUDFadeSceneFragment:New(win)
    self.fragment:SetHiddenForReason("logic", true)
    HUD_SCENE:AddFragment(self.fragment)
    HUD_UI_SCENE:AddFragment(self.fragment)
    for _, scene in ipairs(D.extraScenes) do scene:AddFragment(self.fragment) end

    self.bg = Backdrop(win, { 0, 0, 0, 0.8 }, { 0, 0, 0, 1 }, 1, 0)
    self.bg:SetAnchorFill()

    self.header = WM:CreateControl(nil, win, CT_CONTROL)
    self.iconFrame = Backdrop(self.header, C.GOLD_BG, C.GOLD_DIM, 1, 1)
    self.icon = WM:CreateControl(nil, self.header, CT_TEXTURE)
    self.icon:SetDrawLevel(2)
    self.iconFrame:SetAnchor(TOPLEFT, self.icon, TOPLEFT, -2, -2)
    self.iconFrame:SetAnchor(BOTTOMRIGHT, self.icon, BOTTOMRIGHT, 2, 2)
    self.title = Label(self.header, 2, TEXT_ALIGN_LEFT)
    self.uptime = Label(self.header, 3, TEXT_ALIGN_RIGHT)
    self.uptime:SetColor(0.62, 0.88, 0.80, 1)
    self.uptimeBadge = Backdrop(self.header, { 0.114, 0.620, 0.459, 0.18 }, NONE, 1, 2)
    self.uptimeBadge:SetAnchor(TOPLEFT, self.uptime, TOPLEFT, -5, -1)
    self.uptimeBadge:SetAnchor(BOTTOMRIGHT, self.uptime, BOTTOMRIGHT, 5, 1)
    self.divider = Backdrop(win, { 0.23, 0.25, 0.28, 1 }, NONE, 1, 1)
    self.divider:SetHeight(1)

    self.content = WM:CreateControl(nil, win, CT_CONTROL)
    self.content:SetAnchorFill()

    -- Unlock-mode decoration: gold frame + name tag.
    self.unlockEdge = Backdrop(win, { 0.95, 0.82, 0.48, 0.08 }, C.GOLD, 1, 20)
    self.unlockEdge:SetAnchor(TOPLEFT, win, TOPLEFT, -2, -2)
    self.unlockEdge:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 2, 2)
    self.unlockTag = Label(win, 21, TEXT_ALIGN_LEFT)
    self.unlockTag:SetFont("$(BOLD_FONT)|12|soft-shadow-thick")
    self.unlockTag:SetColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
    self.unlockTag:SetAnchor(BOTTOMLEFT, win, TOPLEFT, 0, -3)
    self.unlockEdge:SetHidden(true)
    self.unlockTag:SetHidden(true)

    self.pools = { bars = {}, icons = {}, text = {}, alert = {}, heads = {}, meter = {}, frames = {}, onframes = {}, framebar = {}, weave = {} }
    self.active = {}
    self.order = {}
    self.configVersion = 0

    win:SetHandler("OnUpdate", function() self:Animate() end)
    win:SetHandler("OnMoveStop", function() self:OnMoved() end)
    -- With the editor open (windows not unlocked): click a tracker on screen to open it in the editor;
    -- hovering shows the gold frame and its name, like move mode.
    win:SetHandler("OnMouseUp", function(_, button, upInside)
        if DT.unlocked or not self.tracker or not D.ClickToEdit() then return end
        if upInside ~= false and (button == nil or button == MOUSE_BUTTON_INDEX_LEFT) then
            DT.UI.Edit(self.tracker.id)
        end
    end)
    win:SetHandler("OnMouseEnter", function()
        if DT.unlocked or not self.tracker or not D.ClickToEdit() then return end
        self.hover = true
        self.unlockTag:SetText(self.tracker.name)
        self.unlockEdge:SetHidden(false)
        self.unlockTag:SetHidden(false)
    end)
    win:SetHandler("OnMouseExit", function()
        if not self.hover then return end
        self.hover = false
        if not DT.unlocked then self.unlockEdge:SetHidden(true); self.unlockTag:SetHidden(true) end
    end)
    return self
end

function Display:Acquire(kind)
    local pool = self.pools[kind]
    local it = table.remove(pool)
    if not it then it = Items[kind].Create(self) end
    it.control:SetHidden(false)
    if it.configured ~= self.configVersion then Items[kind].Configure(it, self) end
    return it
end

function Display:ReleaseItem(it)
    it.control:SetHidden(true)
    it.placed = nil
    it.state = nil
    it.shownAt = nil
    table.insert(self.pools[it.type], it)
end

function Display:ReleaseAll()
    for key, it in pairs(self.active) do self:ReleaseItem(it) end
    self.active = {}
    self.order = {}
end

-- Apply a tracker's display settings (called on every rebuild / edit).
function Display:Configure(tracker)
    self.tracker = tracker
    local ds = tracker.display
    self.ds = ds
    self.look = Style.Look(ds)
    -- "On group frames" shown as a bar along each frame is its own kind of entry
    local kind = (ds.type == "onframes" and ds.frameShow == "bar") and "framebar" or ds.type
    if self.kind ~= kind then
        if self.kind == "onframes" or self.kind == "framebar" then DT.GroupFrames.SetActive(self, false) end
        if self.kind == "frames" then DT.GroupFrames.FramesGone(self) end
        self:ReleaseAll()
    end
    self.kind = kind
    self.configVersion = self.configVersion + 1
    local look = self.look
    self.rowWidth = ds.width - 2 * look.padX

    local bg = ds.background
    self.bg:SetCenterColor(bg[1], bg[2], bg[3], bg[4])
    local e = ds.windowEdge or look.windowEdge
    self.bg:SetEdgeColor(e[1], e[2], e[3], e[4])
    self.bg:SetEdgeTexture(nil, 1, 1, math.max(1, ds.windowEdgeSize or 0))
    local plain = ds.type == "alert" or ds.type == "text"
    -- above heads / on group frames: placed on other things, no window of their own
    local heads = ds.type == "heads" or ds.type == "onframes"
    -- meters are tiles with their own background: the window's only shows behind a header
    -- a fully transparent background: no box at all, its border included ("just floating text")
    -- (a see-through box with a border of its own keeps the border: WeaveDelays' frame round an empty box)
    local edgeOnly = ds.windowEdge ~= nil and (ds.windowEdge[4] or 1) > 0.01
    self.bg:SetHidden(ds.type == "alert" or heads or (ds.type == "meter" and not ds.showHeader) or ((bg[4] or 1) <= 0.01 and not edgeOnly))
    self.window:SetAlpha(ds.alpha)
    self.window:SetScale(heads and 1 or ds.scale)
    self.window:SetDrawLevel(ds.drawLevel or 0)
    self:ApplyTier()

    -- Header
    local showHeader = ds.showHeader and ds.type ~= "alert" and not heads
    -- "Header text size": the title in the tracker's own font and outline, and the header as tall as that line needs
    local hfs = ds.headerFontSize or 0
    self.headerHeight = showHeader and math.max(math.floor(28 * look.headerScale + 0.5), hfs > 0 and math.ceil(hfs * 1.45) or 0) or 0
    self.header:SetHidden(not showHeader)
    self.divider:SetHidden(not (showHeader and look.divider and not plain))
    if showHeader then
        local hh = self.headerHeight
        local iconSize = math.max(12, hh - 8)
        self.icon:SetDimensions(iconSize, iconSize)
        self.icon:SetTexture(DT.Triggers.TrackerIcon(tracker))
        self.icon:ClearAnchors()
        self.icon:SetAnchor(LEFT, self.header, LEFT, look.iconFrame and 7 or 5, 0)
        self.iconFrame:SetHidden(not look.iconFrame)
        self.title:SetFont(hfs > 0 and Style.FontAt(ds, hfs) or look.titleFont)
        Style.SetColor(self.title, look.titleColor)
        self.titleRight = nil      -- anchored by HeaderText (it knows whether the uptime is showing)
        self.title:SetHeight(hh)
        self.uptime:SetFont(ds.style == "compact" and "$(MEDIUM_FONT)|11|soft-shadow-thin" or "$(MEDIUM_FONT)|12|soft-shadow-thin")
        self.uptime:ClearAnchors()
        self.uptime:SetAnchor(RIGHT, self.header, RIGHT, -9, 0)
    end
    for _, it in pairs(self.active) do Items[it.type].Configure(it, self) end
    self.layoutDirty = true
    self.lastCount = nil
end

-- The title runs up to the uptime badge when it shows, else to the window's edge (stopping at the badge's room with
-- no badge would cut a narrow window's name for nothing). Re-anchored only when that changes.
local TITLE_RIGHT_UPTIME, TITLE_RIGHT_PLAIN = 52, 8
local function AnchorTitle(self, right)
    if self.titleRight == right then return end
    self.titleRight = right
    self.title:ClearAnchors()
    self.title:SetAnchor(LEFT, self.icon, RIGHT, self.look.iconFrame and 8 or 5, 0)
    self.title:SetAnchor(RIGHT, self.header, RIGHT, -right, 0)
end

function Display:HeaderText(tracker, rt)
    local ds = self.ds
    local title = ds.title ~= "" and ds.title or tracker.name
    local up = ds.showUptime and rt and rt.uptime
    if self.kind == "weave" then
        -- (the average is the tile at the strip's end: no badge)
        local avg = nil
        self.uptime:SetHidden(not avg)
        self.uptimeBadge:SetHidden(not (avg and self.look.iconFrame))
        if avg then self.uptime:SetText(string.format("%.2f s", avg / 1000)) end
        AnchorTitle(self, avg and TITLE_RIGHT_UPTIME or TITLE_RIGHT_PLAIN)
        self.title:SetText(title)
        return
    end
    if self.look.uptimeInTitle then
        if up then title = string.format("%s - %d%%", title, math.floor(up + 0.5)) end
        self.uptime:SetHidden(true)
        self.uptimeBadge:SetHidden(true)
    else
        self.uptime:SetHidden(not up)
        self.uptimeBadge:SetHidden(not (up and self.look.iconFrame))
        if up then self.uptime:SetText(string.format("%d%%", math.floor(up + 0.5))) end
    end
    AnchorTitle(self, (up and not self.look.uptimeInTitle) and TITLE_RIGHT_UPTIME or TITLE_RIGHT_PLAIN)
    self.title:SetText(title)
end

-- Has the order of entries changed since the last layout? (compared key by key against the keys kept
-- from the last layout: no string is built every update)
local function OrderChanged(self, order)
    local last = self.lastOrderKeys
    if not last then last = {}; self.lastOrderKeys = last end
    local n = #order
    local changed = #last ~= n
    for i = 1, n do
        local it = order[i]
        local k = it.state and it.state.key
        if last[i] ~= k then changed = true; last[i] = k end
    end
    for i = #last, n + 1, -1 do last[i] = nil end
    return changed
end

-- Position entries and size the window.
function Display:Layout()
    local ds, look = self.ds, self.look
    if self.weaveTile and ds.type ~= "weave" then self.weaveTile.plate:SetHidden(true) end
    if ds.type == "heads" or ds.type == "onframes" then
        -- a full-screen layer; DT.World places the entries over each ally every frame
        self.header:SetHidden(true)
        self.divider:SetHidden(true)
        return
    end
    local order = self.order
    local n = #order
    local grow = ds.grow
    local hh = self.headerHeight
    -- the window's frame is as wide on every side: below the entries and, without a header, above them too,
    -- the side padding is used
    local padBottom = math.max(look.padBottom, look.padX)
    local padTop = (hh > 0) and look.padTop or padBottom
    local width, height

    if ds.type == "alert" then
        local it = order[1]
        width = it and it.control:GetWidth() or 300
        height = it and it.control:GetHeight() or 80
        if it then
            it.control:ClearAnchors()
            it.control:SetAnchor(TOP, self.window, TOP, 0, 0)
        end
    elseif ds.type == "icons" then
        local sz, gap = ds.iconSize, ds.spacing
        local cols = math.max(1, ds.columns)
        local nameH = ds.iconLabelFormat ~= "" and 20 or 0
        local vertical = grow == "down" or grow == "up"
        local perLine = cols
        local lines = math.max(1, math.ceil(n / perLine))
        local used = math.min(n, perLine)
        local cellW, cellH = sz + gap, sz + nameH + gap
        if vertical then
            width = math.max(1, lines) * cellW - gap + 2 * look.padX
            height = math.max(1, used) * cellH - gap
        else
            width = math.max(1, used) * cellW - gap + 2 * look.padX
            height = lines * cellH - gap
        end
        if hh > 0 then width = math.max(width, 140) end
        height = hh + padTop + math.max(height, sz) + padBottom
        -- empty: just the header (no empty square below it); moving windows keeps a square to grab
        if n == 0 and hh > 0 and not DT.unlocked then height = hh end
        for i, it in ipairs(order) do
            local idx = i - 1
            local col, row
            if vertical then row, col = idx % perLine, math.floor(idx / perLine)
            else col, row = idx % perLine, math.floor(idx / perLine) end
            local x = look.padX + col * cellW
            local y = hh + padTop + row * cellH
            it.control:ClearAnchors()
            if grow == "left" then
                it.control:SetAnchor(TOPRIGHT, self.window, TOPRIGHT, -x, y)
            elseif grow == "up" then
                it.control:SetAnchor(BOTTOMLEFT, self.window, BOTTOMLEFT, x, -(hh + padTop + row * cellH + nameH))
            else
                it.control:SetAnchor(TOPLEFT, self.window, TOPLEFT, x, y)
            end
        end
    elseif ds.type == "weave" then
        -- columns in rows (slots per row, the newest at the end), the average tile after them
        local w = ds.iconSize
        local gap = math.max(1, ds.spacing)
        local perLine = math.max(1, ds.columns)
        local lines = math.max(1, math.ceil(n / perLine))
        local cellH = D.WeaveCellH(ds)
        local tileW = ds.weaveAverage and D.WeaveTileW(ds) or 0
        local gridW = perLine * (w + gap) - gap
        width = gridW + (tileW > 0 and (D.WEAVE_TILE_GAP + tileW) or 0) + 2 * look.padX
        if hh > 0 then width = math.max(width, 160) end
        local top = hh + padTop
        height = top + lines * (cellH + gap) - gap + padBottom
        for i, it in ipairs(order) do
            local idx = i - 1
            local col, row = idx % perLine, math.floor(idx / perLine)
            it.control:ClearAnchors()
            it.control:SetAnchor(TOPLEFT, self.window, TOPLEFT, look.padX + col * (w + gap), top + row * (cellH + gap))
        end
        local t = D.WeaveTile(self)
        t.plate:SetHidden(tileW == 0)
        if tileW > 0 then
            -- beside the last row, as tall as an icon
            local y = top + (lines - 1) * (cellH + gap)
            t.plate:ClearAnchors()
            t.plate:SetAnchor(TOPLEFT, self.window, TOPLEFT, look.padX + gridW + D.WEAVE_TILE_GAP, y)
            t.plate:SetDimensions(tileW, w)
            t.accent:ClearAnchors()
            t.accent:SetAnchor(TOPLEFT, t.plate, TOPLEFT, 1, 1)
            t.accent:SetAnchor(BOTTOMLEFT, t.plate, BOTTOMLEFT, 1, -1)
            t.accent:SetWidth(3)
            local cap = math.max(10, math.floor(w * 0.26 + 0.5))
            local val = math.max(12, math.floor(w * 0.46 + 0.5))
            t.caption:SetFont(Style.FontAt(ds, cap))
            t.caption:SetText(DT.L("avg"))
            local cc = ds.meterCaptionColor or { 0.95, 0.87, 0.64, 1 }
            t.caption:SetColor(cc[1], cc[2], cc[3], cc[4] or 1)
            t.caption:ClearAnchors()
            t.caption:SetAnchor(TOPLEFT, t.plate, TOPLEFT, 9, math.floor(w * 0.06))
            t.caption:SetDimensions(tileW - 12, math.ceil(cap * 1.3))
            t.value:SetFont(Style.FontAt(ds, val))
            t.value:ClearAnchors()
            t.value:SetAnchor(BOTTOMLEFT, t.plate, BOTTOMLEFT, 9, -math.floor(w * 0.02))
            t.value:SetDimensions(tileW - 12, math.ceil(val * 1.3))
            t.text = nil
        end
    elseif ds.type == "meter" then
        -- rows of "Tiles per line", left to right; Grow says where the next row goes (down / up) or that
        -- tiles fill from the right (left)
        local tw, th, gap = ds.meterWidth, ds.meterHeight, ds.spacing
        local perLine = math.max(1, ds.columns)
        local lines = math.max(1, math.ceil(n / perLine))
        local used = math.max(1, math.min(n, perLine))
        local pad = hh > 0 and look.padX or 0
        width = used * (tw + gap) - gap + 2 * pad
        height = lines * (th + gap) - gap
        if hh > 0 then width = math.max(width, 140) end
        local top = hh > 0 and (hh + padTop) or 0
        height = top + height + (hh > 0 and padBottom or 0)
        for i, it in ipairs(order) do
            local idx = i - 1
            local col, row = idx % perLine, math.floor(idx / perLine)
            local x = pad + col * (tw + gap)
            local y = top + row * (th + gap)
            it.control:ClearAnchors()
            if grow == "left" then
                it.control:SetAnchor(TOPRIGHT, self.window, TOPRIGHT, -x, y)
            elseif grow == "up" then
                it.control:SetAnchor(BOTTOMLEFT, self.window, BOTTOMLEFT, x, -y)
            else
                it.control:SetAnchor(TOPLEFT, self.window, TOPLEFT, x, y)
            end
        end
    elseif ds.type == "bars" and ds.vertical then
        local colW, colH = ds.height, ds.width
        local step = colW + math.max(ds.spacing, 2)
        width = math.max(n, 1) * step - (step - colW) + 2 * look.padX
        if hh > 0 then width = math.max(width, 140) end
        height = hh + padTop + colH + padBottom
        for i, it in ipairs(order) do
            local x = look.padX + (i - 1) * step
            it.control:ClearAnchors()
            if grow == "left" then
                it.control:SetAnchor(TOPRIGHT, self.window, TOPRIGHT, -x, hh + padTop)
            elseif grow == "up" then
                it.control:SetAnchor(BOTTOMLEFT, self.window, BOTTOMLEFT, x, -(hh + padTop))
            else
                it.control:SetAnchor(TOPLEFT, self.window, TOPLEFT, x, hh + padTop)
            end
        end
    else
        local h = ds.type == "text" and D.TextRowHeight(ds) or ds.height
        -- a label above each bar takes a line of its own
        local above = (ds.type == "bars" and not ds.vertical and ds.showName and (ds.labelPos == "above" or ds.labelPos == "aboveCenter"))
            and math.ceil(Style.FontSize(ds, h) * 1.35) or 0
        local barLike = ds.type == "bars" or ds.type == "frames"
        local step = h + above + (barLike and math.max(ds.spacing, 0) or 2)
        -- "Bars per column" (BuffTheGroup's 6 x 2; group frames: "Frames per column"): a new column after that many
        local perCol = (barLike and (ds.barRows or 0) > 0) and ds.barRows or math.max(n, 1)
        local cols = math.max(1, math.ceil(n / perCol))
        local rows = math.min(n, perCol)
        local colStep = ds.width - 2 * look.padX + math.max(ds.spacing, 2)
        width = ds.width + (cols - 1) * colStep
        local body = rows > 0 and (rows * step - (step - h - above)) or 0
        height = hh + (n > 0 and (padTop + body + padBottom) or 0)
        for i, it in ipairs(order) do
            local col, row = math.floor((i - 1) / perCol), (i - 1) % perCol
            local x = look.padX + col * colStep
            local y = hh + padTop + row * step + (grow == "up" and 0 or above)
            it.control:ClearAnchors()
            if grow == "up" then
                it.control:SetAnchor(BOTTOMLEFT, self.window, BOTTOMLEFT, x, -y)
            else
                it.control:SetAnchor(TOPLEFT, self.window, TOPLEFT, x, y)
            end
        end
    end

    -- Header sits at the far end from the growth direction.
    self.header:ClearAnchors()
    self.divider:ClearAnchors()
    if grow == "up" then
        self.header:SetAnchor(BOTTOMLEFT, self.window, BOTTOMLEFT, 0, 0)
        self.divider:SetAnchor(BOTTOMLEFT, self.header, TOPLEFT, 0, 0)
    else
        self.header:SetAnchor(TOPLEFT, self.window, TOPLEFT, 0, 0)
        self.divider:SetAnchor(TOPLEFT, self.header, BOTTOMLEFT, 0, 0)
    end
    self.header:SetDimensions(width, hh)
    self.divider:SetWidth(width)
    self.window:SetDimensions(width, math.max(height, 1))
end

function Display:Render(tracker, states, now, ctx, rt, test)
    if self.tracker ~= tracker then self:Configure(tracker) end
    local kind = self.kind
    -- the tables of the previous update are reused (two of each, swapped: Animate reads `order` between updates)
    local newActive, order, seen = self.spareActive or {}, self.spareOrder or {}, self.seen or {}
    for k in pairs(seen) do seen[k] = nil end
    for i = #order, 1, -1 do order[i] = nil end
    self.seen = seen
    local placed = kind == "heads" or kind == "onframes" or kind == "framebar"
    local keepSlots = tracker.display.keepSlots and not placed and kind ~= "alert" and kind ~= "frames" and kind ~= "weave"
    local drawn = 0
    for i, s in ipairs(states) do
        -- keys must be unique: a repeated key would orphan an item that then stays frozen on screen
        if seen[s.key] then s.key = tostring(s.key) .. "#" .. i end
        seen[s.key] = true
        local it = self.active[s.key]
        if it and it.type ~= kind then self:ReleaseItem(it); it = nil end
        if it then self.active[s.key] = nil else it = self:Acquire(kind) end
        newActive[s.key] = it
        order[i] = it
        Items[kind].Set(it, self, s, now)
        -- "Keep a gap for missing entries": a missing entry keeps its place, but nothing is drawn there
        local blank = keepSlots and s.active == false and not s.ready and not s.expired and not s.cooldown
        -- above heads, only DT.World shows an icon, once it has placed it over its person (showing it here as well
        -- would fight the world pass every frame: an icon whose person can't be placed would flicker)
        if not placed then it.control:SetHidden(blank or s.weaveEmpty == true) end
        if not blank then drawn = drawn + 1 end
    end
    local oldActive, oldOrder = self.active, self.order
    for k, it in pairs(oldActive) do self:ReleaseItem(it); oldActive[k] = nil end
    self.active, self.order = newActive, order
    self.spareActive, self.spareOrder = oldActive, oldOrder

    local changed = OrderChanged(self, order)
    if self.layoutDirty or changed then
        self.layoutDirty = false
        self:Layout()
    end
    if not self.header:IsHidden() then self:HeaderText(tracker, rt) end

    if kind == "heads" then
        self.unlockEdge:SetHidden(true)
        self.unlockTag:SetHidden(true)
        self.window:SetMouseEnabled(false)
        self.window:SetMovable(false)
        if #states > 0 then self:Show() else self:Hide() end
        DT.World.SetActive(self, #states > 0)
        self:Animate(true)
        return
    end
    if kind == "onframes" or kind == "framebar" then
        -- placed on the group frames at the end of the update (DT.GroupFrames.Place), once every frame is drawn
        self.unlockEdge:SetHidden(true)
        self.unlockTag:SetHidden(true)
        self.window:SetMouseEnabled(false)
        self.window:SetMovable(false)
        if #states > 0 then self:Show() else self:Hide() end
        DT.GroupFrames.SetActive(self, #states > 0)
        self:Animate(true)
        return
    end
    DT.World.SetActive(self, false)
    local unlocked = DT.unlocked
    local clickable = not unlocked and D.ClickToEdit()
    if not clickable then self.hover = false end
    -- "Keep the window visible when empty" keeps the window's HEADER on screen between fights (so bars don't
    -- pop in and out). Without a header there is nothing to keep (it would be an empty dark square).
    local keepEmpty = tracker.display.showEmpty and (self.headerHeight or 0) > 0
    local visible = drawn > 0 or keepEmpty or unlocked
    if unlocked or self.hover then
        self.unlockTag:SetText(tracker.name)
    end
    self.unlockEdge:SetHidden(not (unlocked or self.hover))
    self.unlockTag:SetHidden(not (unlocked or self.hover))
    self.window:SetMouseEnabled(unlocked or clickable)
    self.window:SetMovable(unlocked)
    if visible then self:Show() else self:Hide() end
    if kind == "frames" then DT.GroupFrames.FramesRendered(self, visible) end
    if kind == "weave" then
        self.weaveAvgValue = states[1] and states[1].weaveAvg
        if not self.header:IsHidden() then self:HeaderText(tracker, rt) end
    end
    self:Animate(true)
end

function Display:Animate(force)
    if not self.kind then return end
    local now = U.Now()
    local nowMs = GetFrameTimeMilliseconds()
    -- Settings > Performance, "Move bars and timers every frame" off: only as often as the trackers update
    local st = DT.Profiles.Settings()
    -- (each update still redraws: Render forces it)
    if st.smoothTimers == false then
        if not force and self.lastAnimMs and nowMs >= self.lastAnimMs and nowMs - self.lastAnimMs < DT.Engine.UpdateMs() then
            return
        end
        self.lastAnimMs = nowMs
    end
    local f = Items[self.kind].Animate
    for _, it in ipairs(self.order) do f(it, self, now, nowMs) end
    if self.kind == "weave" then self:WeaveTileUpdate(self.weaveAvgValue, now) end
end

-- Visibility goes ONLY through the fragment's hidden reason: the fragment shows the window when one
-- of its scenes (HUD, HUD UI, the editor) is showing and the reason is clear. Calling SetHidden(false)
-- directly would also show it on top of menus like the inventory.
function Display:Show()
    if self.hidden == false then return end
    self.hidden = false
    self.fragment:SetHiddenForReason("logic", false)
end

function Display:Hide()
    if self.kind == "heads" then DT.World.SetActive(self, false) end
    if self.kind == "onframes" or self.kind == "framebar" then DT.GroupFrames.SetActive(self, false) end
    if self.kind == "frames" then DT.GroupFrames.FramesHidden(self) end
    if self.hidden == true then return end
    self.hidden = true
    self.fragment:SetHiddenForReason("logic", true)
end

function Display:Release()
    DT.World.SetActive(self, false)
    DT.GroupFrames.SetActive(self, false)
    DT.GroupFrames.FramesGone(self)
    self:ReleaseAll()
    self:Hide()
    self.tracker, self.ds, self.kind = nil, nil, nil
end

function Display:OnMoved()
    local t = self.tracker
    if not t then return end
    local point = GrowPoint(t.display.grow)
    local cx, cy = GuiRoot:GetWidth() / 2, GuiRoot:GetHeight() / 2
    local x = (point == TOPRIGHT) and self.window:GetRight() or self.window:GetLeft()
    local y = (point == BOTTOMLEFT) and self.window:GetBottom() or self.window:GetTop()
    local settings = DT.Profiles.Settings()
    local grid = settings.snapToGrid and settings.gridSize or 1
    t.position.x = U.Round(x - cx, grid)
    t.position.y = U.Round(y - cy, grid)
    t.position.anchorTo = ""
    D.ApplyPositions()
    DT.UI.OnTrackerMoved(t)
end

------------------------------------------------------------------------------
-- Collection
------------------------------------------------------------------------------

function D.Get(id)
    return displays[id]
end

function D.All()
    return displays
end

local function AnchorTarget(t, trackersById)
    local seen = { [t.id] = true }
    local cur = t
    for _ = 1, 30 do
        local nextId = cur.position.anchorTo
        if nextId == "" or not trackersById[nextId] then break end
        if seen[nextId] then return nil end       -- cycle: fall back to screen position
        seen[nextId] = true
        cur = trackersById[nextId]
    end
    local id = t.position.anchorTo
    -- an above-heads tracker has no window of its own to attach to
    if id ~= "" and trackersById[id] and not D.NO_WINDOW[trackersById[id].display.type] and displays[id] then return displays[id] end
    return nil
end

-- Attached windows: [side] = { [align] = { my point, the target's point } }. "start" lines up the left (top) edges,
-- "center" the middles, "end" the right (bottom) edges.
local ATTACH = {
    below = { vertical = true, sign = 1, start = { TOPLEFT, BOTTOMLEFT }, center = { TOP, BOTTOM }, ["end"] = { TOPRIGHT, BOTTOMRIGHT } },
    above = { vertical = true, sign = -1, start = { BOTTOMLEFT, TOPLEFT }, center = { BOTTOM, TOP }, ["end"] = { BOTTOMRIGHT, TOPRIGHT } },
    right = { vertical = false, sign = 1, start = { TOPLEFT, TOPRIGHT }, center = { LEFT, RIGHT }, ["end"] = { BOTTOMLEFT, BOTTOMRIGHT } },
    left = { vertical = false, sign = -1, start = { TOPRIGHT, TOPLEFT }, center = { RIGHT, LEFT }, ["end"] = { BOTTOMRIGHT, BOTTOMLEFT } },
}

-- Move mode: the windows go above the editor (the editor and the trackers share the low tier, and clicking the
-- editor's button brings it to the front). Back to their own tier when locked.
function Display:ApplyTier()
    local tier = DT.unlocked and DT_MEDIUM or self.baseTier
    if tier and tier ~= self.tier then self.window:SetDrawTier(tier); self.tier = tier end
end
function D.ApplyTiers()
    for _, d in pairs(displays) do d:ApplyTier() end
end

function D.ApplyPositions()
    local byId = DT.Engine.byId
    for id, d in pairs(displays) do
        local t = byId[id]
        if t then
            local w = d.window
            local p = t.position
            w:ClearAnchors()
            local target = not D.NO_WINDOW[t.display.type] and AnchorTarget(t, byId)
            if D.NO_WINDOW[t.display.type] then
                w:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
                w:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, 0, 0)
            elseif target then
                local tw, gap, shift = target.window, p.gap, p.anchorShift or 0
                local a = ATTACH[p.anchorSide] or ATTACH.below
                local pts = a[p.anchorAlign] or a.start
                if a.vertical then
                    w:SetAnchor(pts[1], tw, pts[2], shift, a.sign * gap)
                else
                    w:SetAnchor(pts[1], tw, pts[2], a.sign * gap, shift)
                end
            else
                w:SetAnchor(GrowPoint(t.display.grow), GuiRoot, CENTER, p.x, p.y)
            end
        end
    end
end

function D.Sync(trackers)
    local keep = {}
    for _, t in ipairs(trackers) do
        keep[t.id] = true
        local d = displays[t.id]
        if not d then
            d = table.remove(spare) or NewDisplay()
            displays[t.id] = d
        end
        d:Configure(t)
    end
    for id, d in pairs(displays) do
        if not keep[id] then
            d:Release()
            spare[#spare + 1] = d
            displays[id] = nil
        end
    end
    D.ApplyPositions()
end

-- Make displays visible inside another scene too (the editor, for live WYSIWYG editing).
-- Is the editor on screen, so clicking a tracker window opens it there?
function D.ClickToEdit()
    local ui = DT.UI
    return ui ~= nil and ui.window ~= nil and not ui.window:IsHidden()
end

function D.AddScene(scene)
    D.extraScenes[#D.extraScenes + 1] = scene
    for _, d in pairs(displays) do scene:AddFragment(d.fragment) end
    for _, d in ipairs(spare) do scene:AddFragment(d.fragment) end
end

