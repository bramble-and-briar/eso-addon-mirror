--[[
    Tech - UI.lua
    ------------------------------------------------------------------
    The frame registry, the danger alert, the burst bars and the single
    update loop.

    Frames (each is a top-level window with offsetX / offsetY / scale in
    SavedVariables, all registered here with UI.CreateFrame):
      alerts   TechAlertWindow    danger alert text          (this file)
      bars     TechBarsWindow     burst timer bars           (this file)
      sets     TechSetsWindow     gear set icons             (SetTracker.lua)
      debuffs  TechDebuffsWindow  Major debuff icons         (DebuffTracker.lua)
      siege    TechSiegeWindow    siege icons                (SiegeTracker.lua)
      riposte  TechRiposteWindow  Riposte Champion star      (RiposteTracker.lua)
      perf     TechPerfWindow     FPS and ping               (PerfMeter.lua)

    Offsets count from the centre of the screen, except for frames made
    with an anchor point (the FPS / ping readout uses BOTTOMLEFT: offsets
    from the bottom-left corner, so it stays in the corner on any screen).

    Since 1.3.0 the set, debuff and siege trackers draw icons with the
    countdown over them (IconTile.lua), not bars. Only the burst timers
    are bars.

    * Frames show with the HUD. While unlocked, previewing or repositioning
      they stay visible over menus with outlines and sample content, so
      sliders and the joystick give live feedback.
    * Scale multiplies every size (fonts, bar width / height, spacing)
      instead of using SetScale, so text stays sharp at any scale.
    * Burst bars are compact (160 x 14 by default, 2 px apart), one solid
      colour per skill (players can pick any RGBA colour) and no skill
      name: just the "4.2s" countdown, with an optional caster initial or
      name (Settings > Bar label).
    * One update loop (50 ms) drives the alert fade, every bar and the
      icon trackers. It only runs while something is counting down.
]]

local Tech = Tech
Tech.UI = Tech.UI or {}
local UI = Tech.UI

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local UPDATE_NAME = Tech.name .. "UIUpdate"
local UPDATE_MS   = 50
local MAX_BARS    = 12
local FONT_BOLD   = "$(GAMEPAD_BOLD_FONT)|%d|soft-shadow-thick"
local FONT_MEDIUM = "$(GAMEPAD_MEDIUM_FONT)|%d|soft-shadow-thin"
local FONT_BAR    = "$(GAMEPAD_BOLD_FONT)|%d|soft-shadow-thin"
local POP_TIME    = 0.15 -- seconds the alert "pops" bigger when it appears

UI.FONT_BOLD = FONT_BOLD
UI.FONT_BAR  = FONT_BAR

local alert = {}           -- alert window parts and state
local barsWin = { rows = {} }
local updating = false
local sortBuffer = {}

local frames = {}          -- registered frames, in settings order
local frameByKey = {}
local highlightedKey       -- frame selected in the reposition dialog

local function Now()
    return GetFrameTimeSeconds()
end

-- "4.2s" texts, built once each and reused by every bar.
local barTimeText = {}
local MAX_CACHED_TENTHS = 600
local function BarTimeText(tenths)
    local text = barTimeText[tenths]
    if not text then
        text = string.format("%.1fs", tenths / 10)
        if tenths >= 0 and tenths <= MAX_CACHED_TENTHS then
            barTimeText[tenths] = text
        end
    end
    return text
end

----------------------------------------------------------------------
-- Frame registry and positioning (offsets from the frame's anchor point
-- on the screen: the centre unless a frame was made with another point)
----------------------------------------------------------------------
local function AnchorWindow(tlw, cfg, point)
    point = point or CENTER
    tlw:ClearAnchors()
    tlw:SetAnchor(point, GuiRoot, point, cfg.offsetX, cfg.offsetY)
end

-- Mouse drag on PC. On console the X / Y sliders or the joystick do this.
local function SaveDraggedPosition(control, cfg, point)
    if point == BOTTOMLEFT then
        cfg.offsetX = zo_round(control:GetLeft() - GuiRoot:GetLeft())
        cfg.offsetY = zo_round(control:GetBottom() - GuiRoot:GetBottom())
    else
        local cx, cy = control:GetCenter()
        local rx, ry = GuiRoot:GetCenter()
        cfg.offsetX = zo_round(cx - rx)
        cfg.offsetY = zo_round(cy - ry)
    end
    AnchorWindow(control, cfg, point)
    UI.RefreshHints()
end

local function CreateFrameBackdrop(parent)
    local bg = WM:CreateControl("$(parent)Frame", parent, CT_BACKDROP)
    bg:SetAnchorFill(parent)
    bg:SetCenterColor(0, 0, 0, 0.45)
    bg:SetEdgeColor(1, 1, 1, 0.6)
    bg:SetEdgeTexture("", 2, 2, 2, 0)
    bg:SetHidden(true)
    return bg
end

local function CreateHint(parent)
    local hint = WM:CreateControl("$(parent)Hint", parent, CT_LABEL)
    hint:SetAnchor(BOTTOM, parent, TOP, 0, -4)
    hint:SetFont(string.format(FONT_MEDIUM, 18))
    hint:SetColor(1, 1, 1, 1)
    hint:SetHidden(true)
    return hint
end

-- Creates a movable top-level window and registers it.
--   key   : SavedVariables table name (Tech.sv[key] has offsetX / offsetY / scale)
--   label : name shown in the hint and in the reposition dialog
--   point : optional anchor point (CENTER when nil, or BOTTOMLEFT)
function UI.CreateFrame(key, label, windowName, point)
    point = point or CENTER
    local tlw = WM:CreateTopLevelWindow(windowName)
    tlw:SetClampedToScreen(true)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetHandler("OnMoveStop", function(control)
        Tech.RunGuarded("Tech frame drag", SaveDraggedPosition, control, Tech.sv[key], point)
    end)
    local frame = {
        key = key,
        label = label,
        point = point,
        tlw = tlw,
        bg = CreateFrameBackdrop(tlw),
        hint = CreateHint(tlw),
    }
    frames[#frames + 1] = frame
    frameByKey[key] = frame
    return frame
end

function UI.GetFrames()
    return frames
end

function UI.GetFrame(key)
    return frameByKey[key]
end

-- Re-anchors one frame from its saved offsets (cheap; used while moving).
function UI.AnchorFrame(key)
    local frame = frameByKey[key]
    if frame and Tech.sv then
        AnchorWindow(frame.tlw, Tech.sv[key], frame.point)
        UI.RefreshHints()
    end
end

-- Offset limits that keep the whole frame on screen.
-- Returns minX, maxX, minY, maxY.
function UI.GetOffsetRange(frame)
    local spareW = math.max(0, math.floor(GuiRoot:GetWidth() - frame.tlw:GetWidth()))
    local spareH = math.max(0, math.floor(GuiRoot:GetHeight() - frame.tlw:GetHeight()))
    if frame.point == BOTTOMLEFT then
        return 0, spareW, -spareH, 0
    end
    local halfW, halfH = math.floor(spareW / 2), math.floor(spareH / 2)
    return -halfW, halfW, -halfH, halfH
end

----------------------------------------------------------------------
-- Danger alert window
----------------------------------------------------------------------
local function CreateAlertWindow()
    local frame = UI.CreateFrame("alerts", "Danger alert", "TechAlertWindow")
    local tlw = frame.tlw
    tlw:SetDimensions(1000, 110)
    tlw:SetDrawTier(DT_HIGH)

    local label = WM:CreateControl("$(parent)Label", tlw, CT_LABEL)
    label:SetAnchorFill(tlw)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDrawLevel(2)
    label:SetHidden(true)

    alert.frame = frame
    alert.tlw = tlw
    alert.label = label
    alert.active = false
    alert.previewShown = false
    alert.priority = 0
    alert.shownAt = 0
end

function UI.CanShowAlert(priority)
    if not alert.active then
        return true
    end
    -- Once the current alert starts fading anything may replace it.
    if (Now() - alert.shownAt) >= Tech.sv.alerts.holdTime then
        return true
    end
    return (priority or 0) >= alert.priority
end

function UI.ShowAlert(text, r, g, b, priority)
    if not UI.initialized then
        return
    end
    alert.label:SetText(text)
    alert.label:SetColor(r or 1, g or 1, b or 1, 1)
    alert.label:SetAlpha(1)
    alert.label:SetScale(1)
    alert.label:SetHidden(false)
    alert.shownAt = Now()
    alert.priority = priority or 0
    alert.active = true
    alert.previewShown = false
    UI.RequestUpdate()
end

function UI.ForceHideAlert()
    if not UI.initialized then
        return
    end
    alert.active = false
    alert.previewShown = false
    alert.label:SetHidden(true)
end

function UI.IsAlertActive()
    return alert.active == true
end

local function UpdateAlert(now)
    if alert.active then
        local cfg = Tech.sv.alerts
        local elapsed = now - alert.shownAt
        local fade = math.max(0.01, cfg.fadeTime)
        if elapsed < POP_TIME then
            alert.label:SetScale(1 + (POP_TIME - elapsed))
        else
            alert.label:SetScale(1)
        end
        if elapsed <= cfg.holdTime then
            alert.label:SetAlpha(1)
            return true
        elseif elapsed <= cfg.holdTime + fade then
            alert.label:SetAlpha(1 - (elapsed - cfg.holdTime) / fade)
            return true
        end
        alert.active = false
        alert.label:SetHidden(true)
    end

    -- Sample text while frames are being positioned.
    if Tech.IsLayoutMode() and not alert.previewShown then
        local entry = Tech.Data.DANGER.NEGATE
        alert.label:SetText(Tech.GetAlertText("NEGATE"))
        alert.label:SetColor(entry.r, entry.g, entry.b, 1)
        alert.label:SetAlpha(1)
        alert.label:SetScale(1)
        alert.label:SetHidden(false)
        alert.previewShown = true
    end
    return false
end

----------------------------------------------------------------------
-- Timer rows (the burst bars)
----------------------------------------------------------------------
-- A row: dark track, solid status bar fill, a left tag and a right
-- countdown. Callers may add more parts to the returned table.
function UI.CreateTimerRow(parent, name)
    local row = WM:CreateControl(name, parent, CT_CONTROL)

    -- Dark track behind the fill so the colour reads on any background.
    local bg = WM:CreateControl("$(parent)Bg", row, CT_TEXTURE)
    bg:SetAnchorFill(row)
    bg:SetColor(0, 0, 0, 0.55)
    bg:SetDrawLevel(0)

    -- No texture file: a status bar without one draws a flat, solid colour
    -- (the same way the game's own ZO_TimerBar does).
    local bar = WM:CreateControl("$(parent)Bar", row, CT_STATUSBAR)
    bar:SetAnchor(TOPLEFT, row, TOPLEFT, 1, 1)
    bar:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -1, -1)
    bar:SetMinMax(0, 1)
    bar:SetValue(1)
    bar:SetDrawLevel(1)

    local tag = WM:CreateControl("$(parent)Tag", row, CT_LABEL)
    tag:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    tag:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    tag:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    tag:SetColor(1, 1, 1, 1)
    tag:SetDrawLevel(4)

    local timeLabel = WM:CreateControl("$(parent)Time", row, CT_LABEL)
    timeLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    timeLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    timeLabel:SetColor(1, 1, 1, 1)
    timeLabel:SetDrawLevel(4)

    row:SetHidden(true)
    return { control = row, bg = bg, bar = bar, tag = tag, time = timeLabel }
end

-- Sizes a row and its labels.
function UI.LayoutTimerRow(row, width, height, fontSize, pad, timeWidth)
    local font = string.format(FONT_BAR, fontSize)
    row.control:SetDimensions(width, height)
    row.tag:ClearAnchors()
    row.tag:SetAnchor(LEFT, row.control, LEFT, pad, 0)
    row.tag:SetAnchor(RIGHT, row.control, RIGHT, -timeWidth, 0)
    row.time:ClearAnchors()
    row.time:SetAnchor(RIGHT, row.control, RIGHT, -pad, 0)
    row.tag:SetFont(font)
    row.time:SetFont(font)
end

----------------------------------------------------------------------
-- Burst timer window
----------------------------------------------------------------------
local function CreateBarsWindow()
    local frame = UI.CreateFrame("bars", "Burst timers", "TechBarsWindow")
    barsWin.frame = frame
    barsWin.tlw = frame.tlw
    for i = 1, MAX_BARS do
        barsWin.rows[i] = UI.CreateTimerRow(frame.tlw, "$(parent)Row" .. i)
    end
end

-- First letter of a name (UTF-8 safe), ignoring the "@" of account names.
local function Initial(name)
    name = tostring(name or ""):gsub("^@", "")
    local first = name:match("^[%z\1-\127\194-\244][\128-\191]*") or ""
    return string.upper(first)
end

-- The small caster text on a bar, or "" for countdown only.
local function CasterTag(entry, mode)
    if mode == "NAME" then
        return Tech.GetCasterLabel(entry)
    elseif mode == "INITIAL" then
        return Initial(Tech.GetCasterLabel(entry))
    end
    return ""
end

-- Fills one row. Colour and caster text are only set when the bar shown in
-- this row changes (serial), the label setting changes or a colour changes.
local function SetRow(row, serial, tag, skillKey, remaining, duration)
    row.visible = true
    if row.serial ~= serial or row.tagText ~= tag or row.colorVersion ~= Tech.colorVersion then
        row.serial = serial
        row.tagText = tag
        row.colorVersion = Tech.colorVersion
        row.tag:SetText(tag)
        row.bar:SetColor(Tech.GetSkillColor(skillKey))
        row.lastTenths = nil
    end
    row.bar:SetMinMax(0, math.max(0.1, duration))
    row.bar:SetValue(remaining)
    local tenths = math.floor(remaining * 10)
    if row.lastTenths ~= tenths then
        row.lastTenths = tenths
        row.time:SetText(BarTimeText(tenths))
    end
    row.control:SetHidden(false)
end

local function SortByEnd(a, b)
    return a.endAt < b.endAt
end

local PREVIEW_REMAINING = { 2.4, 5.8, 11.1, 1.2, 3.3 }
local PREVIEW_CASTERS = { nil, "Groupmate One", "Groupmate Two", "Groupmate Three", "Groupmate Four" }

local function UpdateBars(now)
    local hasBars = Tech.TickBursts(now)
    local cfg = Tech.sv.bars
    local rows = barsWin.rows
    local limit = math.min(MAX_BARS, cfg.maxBars)
    local mode = cfg.labelMode or "NONE"
    local useDisplayNames = cfg.useDisplayNames
    local shown = 0

    if cfg.enabled and hasBars then
        local list = Tech.bursts
        ZO_ClearNumericallyIndexedTable(sortBuffer)
        for i = 1, #list do
            sortBuffer[i] = list[i]
        end
        table.sort(sortBuffer, SortByEnd)
        for i = 1, math.min(limit, #sortBuffer) do
            local entry = sortBuffer[i]
            if Tech.Data.BURST[entry.skillKey] then
                -- Caster text is built once per bar / setting change, not every frame.
                if entry.tagMode ~= mode or entry.tagNames ~= useDisplayNames then
                    entry.tag = CasterTag(entry, mode)
                    entry.tagMode = mode
                    entry.tagNames = useDisplayNames
                end
                shown = shown + 1
                SetRow(rows[shown], entry.serial, entry.tag, entry.skillKey, math.max(0, entry.endAt - now), entry.duration)
            end
        end
        ZO_ClearNumericallyIndexedTable(sortBuffer)
    elseif Tech.IsLayoutMode() then
        -- Static sample bars so the frame can be positioned.
        local order = Tech.Data.BURST_ORDER
        for i = 1, math.min(limit, #order) do
            local skill = Tech.Data.BURST[order[i]]
            local sample = { caster = PREVIEW_CASTERS[i] or Tech.playerName or "You", isSelf = (i == 1) }
            SetRow(rows[i], -i, CasterTag(sample, mode), order[i], PREVIEW_REMAINING[i] or 1, skill.duration)
            shown = i
        end
    end

    for i = shown + 1, MAX_BARS do
        local row = rows[i]
        if row.visible then
            row.visible = false
            row.serial = nil
            row.tagText = nil
            row.control:SetHidden(true)
        end
    end
    return hasBars and cfg.enabled
end

----------------------------------------------------------------------
-- Update loop (only registered while something is on screen)
----------------------------------------------------------------------
local function StopUpdates()
    if updating then
        updating = false
        EM:UnregisterForUpdate(UPDATE_NAME)
    end
end

local function UpdateAll()
    local now = Now()
    local state = Tech.state
    if state.preview then
        Tech.TickPreview()
    end
    local busy = UpdateAlert(now)
    busy = UpdateBars(now) or busy
    busy = Tech.Sets.Update(now) or busy
    busy = Tech.Debuffs.Update(now) or busy
    busy = Tech.Siege.Update(now) or busy
    busy = Tech.Riposte.Update(now) or busy
    if not busy and not state.preview and not Tech.IsLayoutMode() then
        StopUpdates()
    end
end

-- An error stops the loop (reported once in chat) instead of repeating
-- every 50 ms; the next alert, bar or setting change starts it again.
local function OnUpdate()
    if not Tech.RunGuarded("Tech display update", UpdateAll) then
        StopUpdates()
    end
end

function UI.RequestUpdate()
    if not UI.initialized or updating then
        return
    end
    updating = true
    EM:RegisterForUpdate(UPDATE_NAME, UPDATE_MS, OnUpdate)
end

----------------------------------------------------------------------
-- Layout, layout mode (outlines / hints) and init
----------------------------------------------------------------------
local function LayoutAlert()
    local a = Tech.sv.alerts
    local aScale = a.scale or 1
    local alertFont = math.max(12, zo_round(a.fontSize * aScale))
    alert.label:SetFont(string.format(FONT_BOLD, alertFont))
    alert.tlw:SetDimensions(math.min(GuiRoot:GetWidth(), zo_round(1000 * aScale)), math.max(60, alertFont * 2))
    AnchorWindow(alert.tlw, a)
end

local function LayoutBars()
    local b = Tech.sv.bars
    local s = b.scale or 1
    local width = zo_round(b.width * s)
    local height = math.max(8, zo_round(b.height * s))
    local spacing = zo_round(b.spacing * s)
    local fontSize = math.max(8, zo_round(b.fontSize * s))
    local pad = math.max(2, zo_round(4 * s))
    local timeWidth = zo_round(fontSize * 3.2) + pad -- room for "15.0s"
    local count = math.min(MAX_BARS, b.maxBars)
    barsWin.tlw:SetDimensions(width, count * height + math.max(0, count - 1) * spacing)
    AnchorWindow(barsWin.tlw, b)
    for i = 1, MAX_BARS do
        local row = barsWin.rows[i]
        local offset = (i - 1) * (height + spacing)
        row.control:ClearAnchors()
        if b.growUp then
            row.control:SetAnchor(BOTTOMLEFT, barsWin.tlw, BOTTOMLEFT, 0, -offset)
        else
            row.control:SetAnchor(TOPLEFT, barsWin.tlw, TOPLEFT, 0, offset)
        end
        UI.LayoutTimerRow(row, width, height, fontSize, pad, timeWidth)
        row.serial = nil -- force a text refresh with the new font
    end
end

function UI.ApplyLayout()
    if not UI.initialized then
        return
    end
    LayoutAlert()
    LayoutBars()
    Tech.Sets.ApplyLayout()
    Tech.Debuffs.ApplyLayout()
    Tech.Siege.ApplyLayout()
    Tech.Riposte.ApplyLayout()
    Tech.Perf.ApplyLayout()
    UI.RefreshHints()
    UI.RequestUpdate()
end

local function IsHudShowing()
    return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
end

-- Shown with the HUD, or always while previewing / positioning (so sliders
-- and the joystick give live feedback in menus).
function UI.RefreshVisibility()
    if not UI.initialized then
        return
    end
    local visible = Tech.state.preview or Tech.IsLayoutMode() or IsHudShowing()
    for i = 1, #frames do
        frames[i].tlw:SetHidden(not visible)
    end
end

local function OnSceneStateChanged(scene, oldState, newState)
    if scene == HUD_SCENE or scene == HUD_UI_SCENE then
        UI.RefreshVisibility()
    end
end

-- Hint text above each frame while positioning. The frame selected in the
-- reposition dialog is highlighted and shows its exact values.
function UI.RefreshHints()
    if not UI.initialized or not Tech.IsLayoutMode() then
        return
    end
    for i = 1, #frames do
        local frame = frames[i]
        local cfg = Tech.sv[frame.key]
        if frame.key == highlightedKey then
            frame.bg:SetEdgeColor(1, 0.84, 0.2, 1)
            frame.bg:SetCenterColor(0.25, 0.2, 0, 0.45)
            frame.hint:SetColor(1, 0.84, 0.2, 1)
            frame.hint:SetText(string.format("> %s   X %d   Y %d   x%.2f",
                frame.label, zo_round(cfg.offsetX), zo_round(cfg.offsetY), cfg.scale or 1))
        else
            frame.bg:SetEdgeColor(1, 1, 1, 0.6)
            frame.bg:SetCenterColor(0, 0, 0, 0.45)
            frame.hint:SetColor(1, 1, 1, 0.8)
            frame.hint:SetText(frame.label)
        end
    end
end

function UI.SetHighlightedFrame(key)
    highlightedKey = key
    UI.RefreshHints()
end

-- Outlines, hints and sample content follow Tech.IsLayoutMode(); mouse
-- dragging only while "Unlock frames" is on (PC).
function UI.RefreshLayoutMode()
    if not UI.initialized then
        return
    end
    local layout = Tech.IsLayoutMode()
    local mouse = Tech.state.unlocked
    local raise = Tech.state.repositioning
    for i = 1, #frames do
        local frame = frames[i]
        frame.tlw:SetMouseEnabled(mouse)
        frame.tlw:SetMovable(mouse)
        frame.bg:SetHidden(not layout)
        frame.hint:SetHidden(not layout)
        -- Draw over the reposition dialog while it is open.
        if raise and not frame.baseTier then
            frame.baseTier = frame.tlw:GetDrawTier()
            frame.tlw:SetDrawTier(DT_HIGH)
        elseif not raise and frame.baseTier then
            frame.tlw:SetDrawTier(frame.baseTier)
            frame.baseTier = nil
        end
    end
    if not layout then
        highlightedKey = nil
        if not alert.active then
            alert.label:SetHidden(true)
        end
    end
    alert.previewShown = false
    UI.RefreshHints()
    UI.RefreshVisibility()
    Tech.Perf.Refresh()
    UI.RequestUpdate()
end

function UI.Initialize()
    CreateAlertWindow()
    CreateBarsWindow()
    UI.initialized = true
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", Tech.Guard("Tech HUD visibility", OnSceneStateChanged))
end

-- Called by Core once every module has created its frame.
function UI.FinishInitialize()
    UI.RefreshVisibility()
    UI.ApplyLayout()
end
