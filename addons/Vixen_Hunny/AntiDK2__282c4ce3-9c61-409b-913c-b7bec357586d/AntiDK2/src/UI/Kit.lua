--[[---------------------------------------------------------------------------
    AntiDK2 - UI Kit (clean)

    Design rules every panel follows:
      * one flat surface per panel, 1px hairline edge, no shadows or glows
      * 12px padding, 8px gaps, everything on that grid
      * three text tones: TEXT (values), MUTED (labels), FAINT (meta)
      * colour only where it means something: status words, stacks, bars
      * motion is a short fade, nothing else

      Kit.Surface  Kit.Label  Kit.Icon  Kit.Bar  Kit.Segments  Kit.Rule  Kit.Dot
      Kit.Window / ApplyWindow / SetUnlocked
      Kit.FadeIn / FadeOut / Ticker
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local Kit = {}
ADK.UI.Kit = Kit

local WM = WINDOW_MANAGER
local C  = ADK.COLORS

Kit.PAD = 12
Kit.GAP = 8

local uid = 0
local function Name(prefix)
    uid = uid + 1
    return string.format("AntiDK2_%s_%d", prefix, uid)
end

-- ── Primitives ───────────────────────────────────────────────────────────────

--- Solid rectangle (a texture control with no file draws a flat quad).
function Kit.Rect(parent, color, layer, level)
    local t = WM:CreateControl(Name("Rect"), parent, CT_TEXTURE)
    t:SetDrawLayer(layer or DL_CONTROLS)
    t:SetDrawLevel(level or 1)
    t:SetColor(ADK.RGB(color or C.WHITE, 1))
    return t
end

--- Flat panel background with a hairline edge.
function Kit.Surface(parent, w, h)
    local s = WM:CreateControl(Name("Surface"), parent, CT_CONTROL)
    s:SetDimensions(w, h)
    -- opacity 0 (the default) = fully transparent: no fill, no edge
    local alpha = (ADK.Get("glassOpacity") or 0) / 100
    local bg = WM:CreateControl(Name("SurfaceBg"), s, CT_BACKDROP)
    bg:SetAnchorFill(s)
    bg:SetCenterColor(ADK.RGB(C.SURFACE, alpha))
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetEdgeColor(ADK.RGB(C.RULE, alpha > 0 and C.RULE[4] or 0))
    bg:SetDrawLayer(DL_BACKGROUND)
    bg:SetHidden(alpha <= 0)
    s.bg = bg
    return s
end

function Kit.Label(parent, size, face, color, align)
    local l = WM:CreateControl(Name("Lbl"), parent, CT_LABEL)
    l:SetFont(ADK.Font(size or 14, face))
    l:SetColor(ADK.RGB(color or C.TEXT, 1))
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLayer(DL_TEXT or DL_CONTROLS)
    l:SetText("")
    return l
end

--- Plain ability icon, no frame.
function Kit.Icon(parent, size)
    local t = WM:CreateControl(Name("Icon"), parent, CT_TEXTURE)
    t:SetDimensions(size, size)
    t:SetDrawLayer(DL_CONTROLS)
    t:SetDrawLevel(2)
    local current
    function t:SetIcon(path)
        path = path or "/esoui/art/icons/icon_missing.dds"
        if path ~= current then current = path; self:SetTexture(path) end
    end
    return t
end

--- Hairline divider.
function Kit.Rule(parent)
    local r = Kit.Rect(parent, C.RULE, DL_CONTROLS, 1)
    r:SetHeight(1)
    return r
end

function Kit.Dot(parent, size, color)
    local d = Kit.Rect(parent, color or C.GOOD, DL_CONTROLS, 2)
    d:SetDimensions(size or 5, size or 5)
    return d
end

--- Flat progress bar on a faint track.
function Kit.Bar(parent, w, h, color)
    local bar = WM:CreateControl(Name("Bar"), parent, CT_CONTROL)
    bar:SetDimensions(w, h)
    local track = Kit.Rect(bar, C.TRACK, DL_CONTROLS, 1)
    track:SetAnchorFill(bar)
    local fill = Kit.Rect(bar, color or ADK.Theme().a1, DL_CONTROLS, 2)
    fill:SetAnchor(TOPLEFT, bar, TOPLEFT, 0, 0)
    fill:SetAnchor(BOTTOMLEFT, bar, BOTTOMLEFT, 0, 0)
    fill:SetWidth(0)
    bar.track, bar.fill = track, fill

    function bar:SetFill(c, alpha) fill:SetColor(ADK.RGB(c, 1)) end
    function bar:ShowTrack(show) track:SetHidden(not show) end
    function bar:SetValue(frac)
        local width = math.floor(self:GetWidth() * zo_clamp(frac or 0, 0, 1) + 0.5)
        fill:SetWidth(width)
        fill:SetHidden(width <= 0)
    end
    bar:SetValue(0)
    return bar
end

--- Stack meter as short horizontal segments: ▬▬▬
function Kit.Segments(parent, count, segW, h, gap)
    local row = WM:CreateControl(Name("Segs"), parent, CT_CONTROL)
    row:SetDimensions(count * segW + (count - 1) * gap, h)
    row.segs = {}
    for i = 1, count do
        local s = Kit.Rect(row, C.TRACK, DL_CONTROLS, 2)
        s:SetDimensions(segW, h)
        s:SetAnchor(LEFT, row, LEFT, (i - 1) * (segW + gap), 0)
        row.segs[i] = s
    end
    function row:Set(n, color)
        for i, s in ipairs(self.segs) do
            if i <= n then s:SetColor(ADK.RGB(color, 1)) else s:SetColor(ADK.RGB(C.TRACK, 1)) end
        end
    end
    return row
end

-- ── Windows ──────────────────────────────────────────────────────────────────
local windows = {}

-- ── Combat visibility ────────────────────────────────────────────────────────
-- With "hide out of combat" on, a window shows only while you are in combat,
-- while frames are unlocked, or while something holds it open (an alert that
-- landed just before the combat flag, the death recap after you died, a
-- preview). Implemented as a scene-fragment condition, so it also stays
-- hidden in menus.
-- A frame the player switched off never shows, whatever else is going on.
local frags, holdUntil = {}, {}

--- has the player left this frame switched on?
function Kit.IsEnabled(key)
    return not ADK.Get("hideAllFrames") and ADK.Get(ADK.WINDOWS[key].show) and true or false
end

local function ShouldShow(key)
    if not Kit.IsEnabled(key) then return false end
    if not ADK.Get("hideOutOfCombat") or ADK.Get("unlocked") then return true end
    -- asked live: a cached flag can stick when you zone out mid-fight
    return IsUnitInCombat("player") or (holdUntil[key] or 0) > ADK.Now()
end

function Kit.RefreshVisibility()
    for key, f in pairs(frags) do
        local show = ShouldShow(key)
        if show ~= f.shown then
            f.shown = show
            if f.frag then f.frag:Refresh() else f.win:SetHidden(not show) end
        end
    end
end

-- one pending timer for all holds, re-armed while any is still running
local holdTimer = false
local function ArmHoldTimer()
    if holdTimer then return end
    local now, nextAt = ADK.Now(), nil
    for _, at in pairs(holdUntil) do
        if at > now and (not nextAt or at < nextAt) then nextAt = at end
    end
    if not nextAt then return end
    holdTimer = true
    zo_callLater(function()
        holdTimer = false
        Kit.RefreshVisibility()
        ArmHoldTimer()
    end, nextAt - now + 50)
end

function Kit.ClearHolds()
    holdUntil = {}
    Kit.RefreshVisibility()
end

--- keep window `key` (or every window when key is nil) visible for ms
function Kit.Hold(key, ms)
    local untilAt = ADK.Now() + (ms or 3000)
    if key then
        holdUntil[key] = math.max(holdUntil[key] or 0, untilAt)
    else
        for k in pairs(ADK.WINDOWS) do holdUntil[k] = math.max(holdUntil[k] or 0, untilAt) end
    end
    Kit.RefreshVisibility()
    ArmHoldTimer()
end

local function AddToHUDScenes(win, key)
    if not ZO_HUDFadeSceneFragment then
        frags[key] = { win = win }
        return
    end
    local frag = ZO_HUDFadeSceneFragment:New(win)
    if frag.SetConditional then
        frag:SetConditional(function() return ShouldShow(key) end)
        frags[key] = { win = win, frag = frag }
    else
        frags[key] = { win = win }
    end
    if HUD_SCENE then HUD_SCENE:AddFragment(frag) end
    if HUD_UI_SCENE then HUD_UI_SCENE:AddFragment(frag) end
    if SCENE_MANAGER and SCENE_MANAGER.GetScene then
        local s = SCENE_MANAGER:GetScene("siegeBar")
        if s then s:AddFragment(frag) end
    end
end

--- Movable top-level bound to an ADK.WINDOWS entry. Hidden in menus; the
--- modules show and hide its children.
function Kit.Window(key, w, h)
    local def = ADK.WINDOWS[key]
    local win = WM:CreateTopLevelWindow(def.control)
    win:SetDimensions(w, h)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetMovable(false)
    win:SetMouseEnabled(false)
    win:SetHandler("OnMoveStop", function(self)
        local sv = ADK.savedVars
        if def.anchor == CENTER then
            sv[def.x] = math.floor(self:GetLeft() + self:GetWidth() / 2 - GuiRoot:GetWidth() / 2)
            sv[def.y] = math.floor(self:GetTop() + self:GetHeight() / 2 - GuiRoot:GetHeight() / 2)
        else
            sv[def.x] = math.floor(self:GetLeft())
            sv[def.y] = math.floor(self:GetTop())
        end
    end)

    -- outline + caption, only while unlocked
    local guide = WM:CreateControl(def.control .. "Guide", win, CT_BACKDROP)
    guide:SetAnchorFill(win)
    guide:SetCenterColor(0, 0, 0, 0)
    guide:SetEdgeTexture("", 1, 1, 1, 0)
    guide:SetEdgeColor(ADK.RGB(ADK.Theme().a1, 1))
    guide:SetDrawLayer(DL_OVERLAY)
    guide:SetHidden(true)
    local tag = Kit.Label(guide, 11, "bold", ADK.Theme().a1)
    tag:SetAnchor(BOTTOMLEFT, guide, TOPLEFT, 0, -4)
    tag:SetText(string.upper(key))
    win.guide = guide

    windows[key] = win
    Kit.ApplyWindow(key)
    AddToHUDScenes(win, key)
    return win
end

function Kit.ApplyWindow(key)
    local def, win = ADK.WINDOWS[key], windows[key]
    if not win then return end
    win:ClearAnchors()
    win:SetAnchor(def.anchor, GuiRoot, def.anchor, ADK.Get(def.x), ADK.Get(def.y))
    win:SetScale(ADK.Get(def.scale))
end

function Kit.SetUnlocked(unlocked)
    for _, win in pairs(windows) do
        win:SetMovable(unlocked)
        win:SetMouseEnabled(unlocked)
        win.guide:SetHidden(not unlocked)
    end
    if Kit.RefreshVisibility then Kit.RefreshVisibility() end
end

function Kit.GetWindow(key) return windows[key] end

-- ── Motion: alpha fades and per-frame tickers on one update loop ─────────────
local fades, tickers = {}, {}
local running = false
local LOOP = ADK.name .. "_Anim"
local fadeKeys, tickerKeys, finished = {}, {}, {}

local Step
local function EnsureRunning()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(LOOP, 0, Step)
end

-- Callbacks may add fades/tickers, so walk snapshots and run onDone last.
Step = function()
    local now = ADK.Now()
    local nF, nT, nD = 0, 0, 0
    for k in pairs(fades) do nF = nF + 1; fadeKeys[nF] = k end
    for k in pairs(tickers) do nT = nT + 1; tickerKeys[nT] = k end

    for i = 1, nF do
        local k = fadeKeys[i]; fadeKeys[i] = nil
        local f = fades[k]
        if f then
            local t = zo_clamp((now - f.start) / f.dur, 0, 1)
            local e = 1 - (1 - t) * (1 - t)            -- ease-out quad
            if not pcall(f.ctrl.SetAlpha, f.ctrl, f.from + (f.to - f.from) * e) then t = 1 end
            if t >= 1 then
                fades[k] = nil
                if f.onDone then nD = nD + 1; finished[nD] = f.onDone end
            end
        end
    end
    for i = 1, nT do
        local k = tickerKeys[i]; tickerKeys[i] = nil
        local fn = tickers[k]
        if fn then
            local ok, res = pcall(fn, now)
            if not ok then
                tickers[k] = nil
                ADK.Error("Animation " .. tostring(k), res)
            elseif res == false and tickers[k] == fn then
                tickers[k] = nil
            end
        end
    end
    for i = 1, nD do
        local fn = finished[i]; finished[i] = nil
        local ok, err = pcall(fn)
        if not ok then ADK.Error("Animation", err) end
    end
    if next(fades) == nil and next(tickers) == nil then
        running = false
        EVENT_MANAGER:UnregisterForUpdate(LOOP)
    end
end

local function Fade(ctrl, from, to, ms, onDone)
    fades[tostring(ctrl)] = { ctrl = ctrl, from = from, to = to, start = ADK.Now(), dur = math.max(1, ms), onDone = onDone }
    ctrl:SetAlpha(from)
    EnsureRunning()
end

function Kit.FadeIn(ctrl, ms)
    local from = ctrl:IsHidden() and 0 or ctrl:GetAlpha()
    ctrl:SetHidden(false)
    Fade(ctrl, from, 1, ms or 120)
end

function Kit.FadeOut(ctrl, ms, onDone)
    if ctrl:IsHidden() then if onDone then onDone() end return end
    Fade(ctrl, ctrl:GetAlpha(), 0, ms or 180, function()
        ctrl:SetHidden(true)
        ctrl:SetAlpha(1)
        if onDone then onDone() end
    end)
end

function Kit.StopFade(ctrl)
    fades[tostring(ctrl)] = nil
    ctrl:SetAlpha(1)
end

--- fn(now) runs every frame until it returns false or Kit.StopTicker(key).
function Kit.Ticker(key, fn)
    tickers[key] = fn
    EnsureRunning()
end

function Kit.StopTicker(key) tickers[key] = nil end
