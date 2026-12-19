--[[
    Tech - UI.lua
    ------------------------------------------------------------------
    Two independent top-level windows:
      1. Danger alert   (TechAlertWindow)
      2. Burst timers   (TechBarsWindow)

    * Both use gamepad fonts and are shown only while the HUD is showing.
    * While unlocked or in "Test Bars & Alerts" preview, both windows stay
      visible over menus (including the gamepad Settings > Add-ons screen)
      so you can watch them move and resize as you change the sliders. A
      mouse can also drag them on PC.
    * Scale multiplies every size (fonts, bar width / height, spacing)
      instead of using SetScale, so text stays sharp at any scale.
    * Burst bars are compact (160 x 14 by default, 2 px apart), one solid
      colour per skill and no skill name: just the "4.2s" countdown, with
      an optional caster initial or name (Settings > Bar label).
    * Visibility follows SCENE_MANAGER scene changes instead of a HUD
      fade fragment, so unlocking can never race a fade-out animation.
    * One update loop (50 ms) drives the alert fade and every bar. It only
      runs while something is on screen and costs nothing otherwise.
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

local alert = {}           -- alert window parts and state
local barsWin = { rows = {} }
local updating = false
local sortBuffer = {}

local function Now()
    return GetFrameTimeSeconds()
end

----------------------------------------------------------------------
-- Positioning (offsets from the centre of the screen)
----------------------------------------------------------------------
local function AnchorWindow(tlw, cfg)
    tlw:ClearAnchors()
    tlw:SetAnchor(CENTER, GuiRoot, CENTER, cfg.offsetX, cfg.offsetY)
end

-- Mouse drag on PC. On console the X / Y sliders do the same job.
local function SaveDraggedPosition(control, cfg)
    local cx, cy = control:GetCenter()
    local rx, ry = GuiRoot:GetCenter()
    cfg.offsetX = zo_round(cx - rx)
    cfg.offsetY = zo_round(cy - ry)
    AnchorWindow(control, cfg)
end

local function CreateFrameBackdrop(parent, r, g, b)
    local bg = WM:CreateControl("$(parent)Frame", parent, CT_BACKDROP)
    bg:SetAnchorFill(parent)
    bg:SetCenterColor(0, 0, 0, 0.45)
    bg:SetEdgeColor(r, g, b, 0.95)
    bg:SetEdgeTexture("", 2, 2, 2, 0)
    bg:SetHidden(true)
    return bg
end

local function CreateHint(parent, text)
    local hint = WM:CreateControl("$(parent)Hint", parent, CT_LABEL)
    hint:SetAnchor(BOTTOM, parent, TOP, 0, -4)
    hint:SetFont(string.format(FONT_MEDIUM, 20))
    hint:SetColor(1, 1, 1, 1)
    hint:SetText(text)
    hint:SetHidden(true)
    return hint
end

----------------------------------------------------------------------
-- Danger alert window
----------------------------------------------------------------------
local function CreateAlertWindow()
    local tlw = WM:CreateTopLevelWindow("TechAlertWindow")
    tlw:SetDimensions(1000, 110)
    tlw:SetClampedToScreen(true)
    tlw:SetDrawTier(DT_HIGH)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetHandler("OnMoveStop", function(control)
        SaveDraggedPosition(control, Tech.sv.alerts)
    end)

    local label = WM:CreateControl("$(parent)Label", tlw, CT_LABEL)
    label:SetAnchorFill(tlw)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDrawLevel(2)
    label:SetHidden(true)

    alert.tlw = tlw
    alert.label = label
    alert.bg = CreateFrameBackdrop(tlw, 0.94, 0.27, 0.27)
    alert.hint = CreateHint(tlw, "Danger alert (unlocked): move with the X / Y sliders")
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

    -- Unlocked preview text so the frame can be positioned.
    if Tech.state.unlocked and not alert.previewShown then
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
-- Burst timer window
----------------------------------------------------------------------
local function CreateBarRow(parent, index)
    local row = WM:CreateControl("$(parent)Row" .. index, parent, CT_CONTROL)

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
    tag:SetDrawLevel(3)

    local timeLabel = WM:CreateControl("$(parent)Time", row, CT_LABEL)
    timeLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    timeLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    timeLabel:SetColor(1, 1, 1, 1)
    timeLabel:SetDrawLevel(3)

    row:SetHidden(true)
    return { control = row, bar = bar, tag = tag, time = timeLabel }
end

local function CreateBarsWindow()
    local tlw = WM:CreateTopLevelWindow("TechBarsWindow")
    tlw:SetClampedToScreen(true)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetHandler("OnMoveStop", function(control)
        SaveDraggedPosition(control, Tech.sv.bars)
    end)

    barsWin.tlw = tlw
    barsWin.bg = CreateFrameBackdrop(tlw, 0.23, 0.51, 0.96)
    barsWin.hint = CreateHint(tlw, "Burst timers (unlocked): move with the X / Y sliders")
    for i = 1, MAX_BARS do
        barsWin.rows[i] = CreateBarRow(tlw, i)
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
-- this row changes (serial) or the label setting changes.
local function SetRow(row, serial, tag, skill, remaining, duration)
    row.visible = true
    if row.serial ~= serial or row.tagText ~= tag then
        row.serial = serial
        row.tagText = tag
        row.tag:SetText(tag)
        row.bar:SetColor(skill.r, skill.g, skill.b, 1)
        row.lastTenths = nil
    end
    row.bar:SetMinMax(0, math.max(0.1, duration))
    row.bar:SetValue(remaining)
    local tenths = math.floor(remaining * 10)
    if row.lastTenths ~= tenths then
        row.lastTenths = tenths
        row.time:SetText(string.format("%.1fs", tenths / 10))
    end
    row.control:SetHidden(false)
end

local function SortByEnd(a, b)
    return a.endAt < b.endAt
end

local PREVIEW_REMAINING = { 2.4, 5.8, 11.1, 1.2 }
local PREVIEW_CASTERS = { nil, "Groupmate One", "Groupmate Two", "Groupmate Three" }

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
            local skill = Tech.Data.BURST[entry.skillKey]
            if skill then
                -- Caster text is built once per bar / setting change, not every frame.
                if entry.tagMode ~= mode or entry.tagNames ~= useDisplayNames then
                    entry.tag = CasterTag(entry, mode)
                    entry.tagMode = mode
                    entry.tagNames = useDisplayNames
                end
                shown = shown + 1
                SetRow(rows[shown], entry.serial, entry.tag, skill, math.max(0, entry.endAt - now), entry.duration)
            end
        end
        ZO_ClearNumericallyIndexedTable(sortBuffer)
    elseif Tech.state.unlocked then
        -- Static sample bars so the frame can be positioned.
        local order = Tech.Data.BURST_ORDER
        for i = 1, math.min(limit, #order) do
            local skill = Tech.Data.BURST[order[i]]
            local sample = { caster = PREVIEW_CASTERS[i] or Tech.playerName or "You", isSelf = (i == 1) }
            SetRow(rows[i], -i, CasterTag(sample, mode), skill, PREVIEW_REMAINING[i] or 1, skill.duration)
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

local function OnUpdate()
    local now = Now()
    local state = Tech.state
    if state.preview then
        Tech.TickPreview()
    end
    local alertBusy = UpdateAlert(now)
    local barsBusy = UpdateBars(now)
    if not alertBusy and not barsBusy and not state.unlocked and not state.preview then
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
-- Layout, unlock and init
----------------------------------------------------------------------
function UI.ApplyLayout()
    if not UI.initialized then
        return
    end
    local sv = Tech.sv

    local a = sv.alerts
    local aScale = a.scale or 1
    local alertFont = math.max(12, zo_round(a.fontSize * aScale))
    alert.label:SetFont(string.format(FONT_BOLD, alertFont))
    alert.tlw:SetDimensions(math.min(GuiRoot:GetWidth(), zo_round(1000 * aScale)), math.max(60, alertFont * 2))
    AnchorWindow(alert.tlw, a)

    local b = sv.bars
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
    local barFont = string.format(FONT_BAR, fontSize)
    for i = 1, MAX_BARS do
        local row = barsWin.rows[i]
        local offset = (i - 1) * (height + spacing)
        row.control:ClearAnchors()
        row.control:SetDimensions(width, height)
        if b.growUp then
            row.control:SetAnchor(BOTTOMLEFT, barsWin.tlw, BOTTOMLEFT, 0, -offset)
        else
            row.control:SetAnchor(TOPLEFT, barsWin.tlw, TOPLEFT, 0, offset)
        end
        row.tag:ClearAnchors()
        row.tag:SetAnchor(LEFT, row.control, LEFT, pad, 0)
        row.tag:SetAnchor(RIGHT, row.control, RIGHT, -timeWidth, 0)
        row.time:ClearAnchors()
        row.time:SetAnchor(RIGHT, row.control, RIGHT, -pad, 0)
        row.tag:SetFont(barFont)
        row.time:SetFont(barFont)
        row.serial = nil -- force a text refresh with the new font
    end
    UI.RequestUpdate()
end

local function IsHudShowing()
    return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
end

-- Shown with the HUD, or always while unlocked / previewing (so sliders give
-- live feedback in the settings menu).
function UI.RefreshVisibility()
    if not UI.initialized then
        return
    end
    local state = Tech.state
    local visible = state.unlocked or state.preview or IsHudShowing()
    alert.tlw:SetHidden(not visible)
    barsWin.tlw:SetHidden(not visible)
end

local function OnSceneStateChanged(scene, oldState, newState)
    if scene == HUD_SCENE or scene == HUD_UI_SCENE then
        UI.RefreshVisibility()
    end
end

function UI.SetUnlocked(unlocked)
    if not UI.initialized then
        return
    end
    local windows = { alert, barsWin }
    for i = 1, #windows do
        local win = windows[i]
        win.tlw:SetMouseEnabled(unlocked)
        win.tlw:SetMovable(unlocked)
        win.bg:SetHidden(not unlocked)
        win.hint:SetHidden(not unlocked)
    end
    if not unlocked and not alert.active then
        alert.label:SetHidden(true)
    end
    alert.previewShown = false
    UI.RefreshVisibility()
    UI.RequestUpdate()
end

function UI.Initialize()
    CreateAlertWindow()
    CreateBarsWindow()
    UI.initialized = true
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneStateChanged)
    UI.RefreshVisibility()
    UI.ApplyLayout()
end
