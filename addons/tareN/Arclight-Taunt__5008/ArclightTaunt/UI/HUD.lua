-- Arclight Taunt | Taunt list layout, row rendering and HUD updates
-- Loaded in manifest order; requires Core.lua and uses its shared namespace.
local A = ArclightTaunt
local T = A.T
local BOSS_ICON_TEXTURE = A.BOSS_ICON_TEXTURE
local BOSS_WARNING_TEXTURE = A.BOSS_WARNING_TEXTURE
local BOSS_EARLY_TEXTURE = A.BOSS_EARLY_TEXTURE
local C = A.C
local COLUMN_GAP = A.COLUMN_GAP
local Clamp = A.Clamp
local FONT_HEADER = A.FONT_HEADER
local FONT_MORE = A.FONT_MORE
local FONT_NAME = A.FONT_NAME
local FONT_TIME = A.FONT_TIME
local FOOTER_HEIGHT = A.FOOTER_HEIGHT
local Label = A.Label
local MEDIA_TRACK_PATH = A.MEDIA_TRACK_PATH
local Now = A.Now
local RETICLE_SCAN_INTERVAL = A.RETICLE_SCAN_INTERVAL
local ROW_HEIGHT = A.ROW_HEIGHT
local SMART_TIME_DECIMAL_AT = A.SMART_TIME_DECIMAL_AT
local SetColor = A.SetColor
local Solid = A.Solid
local WM = A.WM
local BOSS_ICON_WIDTH = 18
local BOSS_ICON_HEIGHT_RATIO = 0.88
local MARKER_SLOT_WIDTH = 18
local ICON_GROUP_GAP = 3
local FOCUS_BORDER = {0.83, 0.94, 1, 1}

local function DrawOrder(control, layer, level)
    control:SetDrawLayer(layer)
    control:SetDrawLevel(level)
end

local function GetListTopInset()
    return A.capHeight or 2
end
local function GetColumnWidth()
    return A.saved.width or 280
end
local function GetColumnGap(scale, globalScale)
    if A.saved.columns == 1 or not A.saved.highlightTarget then return COLUMN_GAP end
    local _, pixelUnit = A.PixelAlignedBarHeight(scale or A.renderScale or A.saved.scale, globalScale)
    local pad = A.FocusMetrics(pixelUnit)
    return math.max(COLUMN_GAP, pad)
end
local function GetWidth(scale)
    return GetColumnWidth() * A.saved.columns + GetColumnGap(scale) * (A.saved.columns - 1)
end
local function MinimumRowHeight(fullMode)
    local first = A.rows[1]
    local barHeight = fullMode and 0 or (first and first.barHeight or A.saved.barHeight)
    return (A.minRowContentHeight or 0) + (fullMode and 2 or math.ceil(barHeight))
end
local function GetRowHeight(fullMode)
    return MinimumRowHeight(fullMode) + (A.saved.rowHeightExtra or 0)
end
-- Saved x/y are intentionally never clamped to one person's monitor. The
-- temporary screen position may differ at smaller resolutions, but switching
-- back restores the original saved layout.
local function Layout()
    if not A.root or A.dragActive then return end
    A.root:ClearAnchors()
    local anchor = A.saved.growUp and BOTTOMLEFT or TOPLEFT
    A.root:SetAnchor(anchor, GuiRoot, TOPLEFT,
        A.screenX or A.saved.x, A.screenY or A.saved.y)
    A.root:SetScale(A.renderScale or A.saved.scale)
end
local function ScreenBounds(width, height, resolvedScale, sw, sh)
    if A.dragActive then return end
    if not sw then sw, sh = GuiRoot:GetWidth(), GuiRoot:GetHeight() end
    if sw <= 0 or sh <= 0 then
        return
    end
    -- Fit the complete two-column view when possible, not only its origin.
    local scale = resolvedScale or A.saved.scale
    local edge = A.saved.highlightTarget and (A.focusPadding or 2) or 0
    if A.saved.fitToScreen and not resolvedScale then
        scale = math.min(scale, (sw - 8) / math.max(1, width + 2 * edge),
            (sh - 8) / math.max(1, height + 2 * edge))
    end
    scale = math.max(0.1, scale)
    local pad = edge * scale
    local x = Clamp(A.saved.x, pad, math.max(pad, sw - width * scale - pad))
    local y = A.saved.growUp
        and Clamp(A.saved.y, height * scale + pad, sh - pad)
        or Clamp(A.saved.y, pad, math.max(pad, sh - height * scale - pad))
    if A.screenX ~= x or A.screenY ~= y or A.renderScale ~= scale then
        local changedScale = A.renderScale ~= scale
        A.screenX, A.screenY, A.renderScale = x, y, scale
        Layout()
        if changedScale then A.ApplyMedia() end
    end
end
-- Start from the saved preference, never the preceding progress style's scale.
-- Pixel-rounded bars depend on the final scale; shrink monotonically until the
-- measured row layout fits. Pure bounded layout arithmetic, no control writes.
local function ResolveListScale(rowCount, full, footerHeight, moveExtra, sw, sh, globalScale)
    local saved, scale = A.saved, A.saved.scale
    if not saved.fitToScreen then return scale end
    if sw <= 0 or sh <= 0 then return scale end
    for _ = 1, 8 do
        local barHeight, pixelUnit = A.PixelAlignedBarHeight(scale, globalScale)
        local pad, gap = A.FocusMetrics(pixelUnit)
        if not saved.highlightTarget then pad, gap = 0, 0 end
        local rowHeight = (A.minRowContentHeight or 0) + (full and 2 or math.ceil(barHeight)) + (saved.rowHeightExtra or 0)
        local height = math.max(2, pixelUnit)
            + rowCount * (rowHeight + math.max(saved.rowGap, gap)) + footerHeight + moveExtra
        local width = GetColumnWidth() * saved.columns + math.max(COLUMN_GAP, pad) * (saved.columns - 1)
        local nextScale = math.max(0.1, math.min(scale, (sw - 8) / math.max(1, width + 2 * pad),
            (sh - 8) / math.max(1, height + 2 * pad)))
        if nextScale >= scale then break end
        scale = nextScale
    end
    return scale
end
local function SavePosition()
    if not A.root then return end
    A.root:StopMovingOrResizing()
    A.saved.x = math.floor(A.root:GetLeft() + 0.5)
    local y = A.saved.growUp and A.root:GetBottom() or A.root:GetTop()
    A.saved.y = math.floor(y + 0.5)
    A.dragActive = false
    A.screenX, A.screenY = nil, nil
    Layout()
end
local function IsListDraggable()
    return A.moving == true or A.saved.lockPosition == false
end
local function FinishPositionDrags()
    if A.dragActive then SavePosition() end
    A.SaveReticlePosition()
end
local function ApplyPositionLock()
    if A.root and A.dragSurface then
        local draggable = IsListDraggable() and A.listVisible == true
        if A.listDraggable ~= draggable then
            if not draggable and A.dragActive then SavePosition() end
            A.listDraggable = draggable
            A.root:SetMouseEnabled(draggable)
            A.root:SetMovable(draggable)
            A.dragSurface:SetMouseEnabled(draggable)
            A.SetHidden(A.dragSurface, not draggable)
        end
        A.SetHidden(A.moveTint, not (draggable and A.moving))
    end
    A.SetReticleMoving(A.IsReticleDraggable())
end
local function SetPositionLocked(locked)
    if type(locked) ~= "boolean" then return end
    FinishPositionDrags()
    A.saved.lockPosition = locked
    ApplyPositionLock()
    A.Tick()
end
-- In edit mode the *whole* HUD is an explicit drag surface. Unlike the old
-- click-once-and-auto-lock approach, the user can reposition it repeatedly.
-- Common placement temporarily owns a frozen list preview and both displays.
local function SetMoving(moving)
    moving = moving == true
    if (A.moving == true) == moving then return end
    if moving then
        A.SetReticleMoveMode(false, true)
        -- The temporary drag permission is derived from A.moving.
        A.moveStartedDemo = not A.demo
        A.moveWasPaused = A.demoPausedAt ~= nil
        if not A.demo or not A.demoEntries or #A.demoEntries == 0 then A.SetDemoEnabled(true) end
        A.SetDemoPaused(true)
        -- A previously running boss-only preview can happen to be between
        -- boss applications. Refresh samples rather than dragging an empty box.
        local active, lost = A.Gather(Now(), false, A.saved.bossListOnly)
        if #active + #lost == 0 then A.demoEntries = A.CreateDemo() end
    end
    A.moving = moving
    if not moving then
        if A.dragActive then
            SavePosition()
            A.dragActive = false
        end
        if A.moveStartedDemo then A.SetDemoEnabled(false)
        elseif not A.moveWasPaused then A.SetDemoPaused(false) end
        A.moveStartedDemo, A.moveWasPaused = nil, nil
    end
    ApplyPositionLock()
end

local function FinishPlacement()
    local moving = A.moving or A.reticleMoving
    FinishPositionDrags()
    if A.moving then SetMoving(false) end
    if A.reticleMoving then A.SetReticleMoveMode(false, true) end
    return moving
end

local function EndDisplayPreviews(deferTick)
    local bossPreview = A.pendingBossPreview ~= nil
    if not bossPreview then
        for _, alert in pairs(A.bossAlerts) do if alert.isPreview then bossPreview = true; break end end
    end
    local preview = A.demo or A.moving or A.reticlePreview or A.reticleMoving or bossPreview
    if not preview then return false end
    FinishPlacement()
    A.SetDemoEnabled(false)
    A.reticlePreview, A.reticlePreviewAt, A.reticlePreviewCrosshair = nil, nil, nil
    A.reticleDirty = true
    A.StopBossWarningPreview(true)
    ApplyPositionLock()
    -- Boss samples already refresh the panel at their deferred stop edge.
    -- List/crosshair-only previews need one refresh for their live controls.
    if not bossPreview and A.settingsOpen and A.RefreshSettingsPanel then A.RefreshSettingsPanel() end
    if not deferTick then A.Tick() end
    return true
end

local function NewRow()
    -- Independent appearance alpha; it never interferes with entrance alpha.
    local gate = WM:CreateControl(nil, A.root, CT_CONTROL)
    gate:SetAnchorFill(A.root)
    local box = WM:CreateControl(nil, gate, CT_CONTROL)
    box:SetDimensions(GetColumnWidth(), ROW_HEIGHT)
    A.SetHidden(box, true)

    local bg = Solid(box, C.row)
    bg:SetAnchorFill(box)

    local bgTexture = WM:CreateControl(nil, box, CT_TEXTURE)
    bgTexture:SetResizeToFitFile(false)
    bgTexture:SetAnchorFill(box)
    A.SetHidden(bgTexture, true)

    -- Optional large progress display: the coloured portion spans the row's
    -- entire height. Its anchor determines which edge retreats as time passes.
    -- It is a tint, not a bright solid
    -- plate, so all white/gold names and warning-coloured timers stay legible.
    local fullFill = Solid(box, C.fullSafe)
    fullFill:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
    fullFill:SetDimensions(GetColumnWidth(), ROW_HEIGHT)
    fullFill:SetAutoRectClipChildren(true)
    fullFill:SetPixelRoundingEnabled(false)
    A.SetHidden(fullFill, true)

    -- Fixed-width surface shading gives the whole row depth, independently
    -- of the shrinking countdown fill. Existing DDS contains its own alpha.
    local surface = WM:CreateControl(nil, box, CT_TEXTURE)
    surface:SetResizeToFitFile(false)
    surface:SetTexture(A.MEDIA_BG_OBSIDIAN_PATH)
    surface:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
    surface:SetDimensions(GetColumnWidth(), ROW_HEIGHT)
    surface:SetColor(1, 1, 1, 1)
    A.SetHidden(surface, true)


    local accent = Solid(box, C.safe)
    accent:SetPixelRoundingEnabled(false)
    accent:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
    accent:SetDimensions(5, ROW_HEIGHT - 4)


    -- A tiny self-contained skull icon; no extra dependency or world marker.
    local bossIcon = WM:CreateControl(nil, box, CT_TEXTURE)
    bossIcon:SetResizeToFitFile(false)
    bossIcon:SetTexture(BOSS_ICON_TEXTURE)
    -- Trim only transparent margins at draw time; keep the skull aspect ratio.
    bossIcon:SetTextureCoords(0.125, 0.875, 0.125, 0.875)
    SetColor(bossIcon, C.bossIcon)
    bossIcon:SetAnchor(TOPLEFT, box, TOPLEFT, 10, 3)
    bossIcon:SetDimensions(BOSS_ICON_WIDTH, BOSS_ICON_WIDTH * BOSS_ICON_HEIGHT_RATIO)
    bossIcon:SetPixelRoundingEnabled(true)
    A.SetHidden(bossIcon, true)

    local name = Label(box, FONT_NAME, C.white)
    name:SetAnchor(TOPLEFT, box, TOPLEFT, 12, 1)
    name:SetDimensions(GetColumnWidth() - 79, ROW_HEIGHT - 4)

    -- The timer sits directly on the row background, without a separate plate.
    -- Leave a fixed-width column so lengthy enemy names cannot overlap the clock.
    local time = Label(box, FONT_TIME, C.safe, TEXT_ALIGN_RIGHT)
    time:SetAnchor(TOPRIGHT, box, TOPRIGHT, -9, 1)
    time:SetDimensions(53, ROW_HEIGHT - 4)

    -- A clipped, fixed-height region keeps the narrow strip independent of
    -- texture-file dimensions and all full-height row decoration.
    local barRegion = WM:CreateControl(nil, box, CT_CONTROL)
    barRegion:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, 0)
    barRegion:SetDimensions(GetColumnWidth(), 4)
    barRegion:SetAutoRectClipChildren(true)
    local track = Solid(barRegion, C.track)
    -- ESO rounds the texture's final screen rectangle to device pixels.
    -- Avoid differently sized strips in adjacent rows at 110% HUD scaling.
    track:SetPixelRoundingEnabled(true)
    track:SetAnchor(BOTTOMLEFT, barRegion, BOTTOMLEFT, 0, 0)
    track:SetDimensions(GetColumnWidth(), 4)

    local trackTexture = WM:CreateControl(nil, barRegion, CT_TEXTURE)
    trackTexture:SetResizeToFitFile(false)
    trackTexture:SetTexture(MEDIA_TRACK_PATH)
    trackTexture:SetPixelRoundingEnabled(true)
    trackTexture:SetAnchor(BOTTOMLEFT, barRegion, BOTTOMLEFT, 0, 0)
    trackTexture:SetDimensions(GetColumnWidth(), 4)
    A.SetHidden(trackTexture, true)

    local fill = Solid(barRegion, C.safe)
    fill:SetAutoRectClipChildren(true)
    fill:SetResizeToFitFile(false)
    fill:SetPixelRoundingEnabled(false)
    fill:SetAnchor(BOTTOMLEFT, barRegion, BOTTOMLEFT, 0, 0)
    fill:SetDimensions(GetColumnWidth(), 4)

    -- Kept separate from the existing solid bar. Do not SetTexture("") on
    -- a previously textured control; ESO can expose a white fallback.
    local mediaFill = Solid(barRegion, C.safe)
    mediaFill:SetAutoRectClipChildren(true)
    mediaFill:SetResizeToFitFile(false)
    mediaFill:SetPixelRoundingEnabled(false)
    mediaFill:SetAnchor(BOTTOMLEFT, barRegion, BOTTOMLEFT, 0, 0)
    mediaFill:SetDimensions(GetColumnWidth(), 4)
    A.SetHidden(mediaFill, true)

    -- A tiny gradient follows the native fill edge through anchors alone.
    -- The fill clips it to its remaining width, including the final subpixel.
    local progressTip = Solid(fill, C.safe)
    progressTip:SetResizeToFitFile(false)
    progressTip:SetPixelRoundingEnabled(false)
    A.SetHidden(progressTip, true)

    local contrastEdge = Solid(box, C.highDivider)
    contrastEdge:SetPixelRoundingEnabled(true)
    contrastEdge:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
    contrastEdge:SetDimensions(GetColumnWidth(), 1)
    A.SetHidden(contrastEdge, true)

    -- Keep the author's preferred pale outline permanently at full strength.
    local focusOutline = {}
    for _, side in ipairs({"top", "bottom", "left", "right"}) do
        local edge = Solid(box, FOCUS_BORDER)
        -- Geometry already reserves a physical pixel outside the row; native
        -- rounding must not move these external edges back onto its fill.
        edge:SetPixelRoundingEnabled(false)
        DrawOrder(edge, DL_OVERLAY, 1)
        A.SetHidden(edge, true)
        focusOutline[side] = edge
    end

    -- A short light sweep runs only on the external top/bottom outline.
    -- The pale base outline never dims and the clipped glint cannot tint a bar.
    local focusViewport = WM:CreateControl(nil, box, CT_CONTROL)
    focusViewport:SetAnchor(TOPLEFT, box, TOPLEFT, -2, -2)
    focusViewport:SetAutoRectClipChildren(true)
    focusViewport:SetMouseEnabled(false)
    DrawOrder(focusViewport, DL_OVERLAY, 2)
    A.SetHidden(focusViewport, true)
    local focusSweep = WM:CreateControl(nil, focusViewport, CT_CONTROL)
    focusSweep:SetDimensions(64, ROW_HEIGHT + 4)
    local focusGlints = {}
    for i = 1, 4 do
        local glint = Solid(focusSweep, C.focusLight)
        glint:SetPixelRoundingEnabled(false)
        local left = i % 2 == 1
        local first, last = left and 0 or 1, left and 1 or 0
        glint:SetGradientColors(ORIENTATION_HORIZONTAL, 1, 1, 0.98, first, 1, 1, 0.98, last)
        glint:SetAnchor(i <= 2 and TOPLEFT or BOTTOMLEFT, focusSweep, i <= 2 and TOPLEFT or BOTTOMLEFT, left and 0 or 32, 0)
        glint:SetDimensions(32, 2)
        DrawOrder(glint, DL_OVERLAY, 2)
        focusGlints[i] = glint
    end
    local progressRegion = WM:CreateControl(nil, box, CT_CONTROL)
    progressRegion:SetDimensions(GetColumnWidth(), ROW_HEIGHT)

    -- Equal default texture levels are ambiguous in ESO. Explicit ordering
    -- keeps the fill behind the fixed surface, urgency stripe, icon and text.
    DrawOrder(bg, DL_BACKGROUND, 0)
    DrawOrder(bgTexture, DL_BACKGROUND, 1)
    DrawOrder(fullFill, DL_BACKGROUND, 2)
    DrawOrder(surface, DL_BACKGROUND, 3)
    DrawOrder(barRegion, DL_CONTROLS, 0)
    DrawOrder(track, DL_CONTROLS, 0)
    DrawOrder(trackTexture, DL_CONTROLS, 1)
    DrawOrder(fill, DL_CONTROLS, 2)
    DrawOrder(mediaFill, DL_CONTROLS, 3)
    DrawOrder(accent, DL_CONTROLS, 4)
    DrawOrder(contrastEdge, DL_CONTROLS, 6)
    DrawOrder(name, DL_TEXT, 0)
    DrawOrder(time, DL_TEXT, 0)
    DrawOrder(bossIcon, DL_TEXT, 1)

    return {box = box, gate = gate, bg = bg, bgTexture = bgTexture, fullFill = fullFill, accent = accent,
            focusViewport = focusViewport, focusSweep = focusSweep, focusGlints = focusGlints, focusOutline = focusOutline,
            progressRegion = progressRegion,
            bossIcon = bossIcon, name = name, time = time,
            barRegion = barRegion, track = track, trackTexture = trackTexture, fill = fill,
            mediaFill = mediaFill, surface = surface, progressTip = progressTip,
            useMediaFill = false, contrastEdge = contrastEdge}
end

local function GrowRowPool(capacity)
    for i = #A.rows + 1, capacity do
        A.rows[i] = NewRow()
    end
end

-- Two controls are created once and reused. The compact early slot has a fixed
-- position below the red slot, so neither warning jumps when the other changes.
local function MakeBossAlert(kind)
    local compact = kind == "early"
    local iconCenterX, dividerX, textX, textRightInset = 36, 67, 73, 15
    local alert = A.bossAlerts[kind]
    alert.width, alert.height = 458, compact and 56 or 88
    alert.offsetY = compact and 96 or 0
    alert.revealDistance = compact and alert.height or nil
    alert.progressWidth = alert.width - 5
    alert.textWidth = alert.width - textX - textRightInset
    alert.titleSize, alert.subtitleSize = compact and 16 or 20, compact and 14 or 17
    alert.titleMinimum, alert.subtitleMinimum = 10, compact and 10 or 11
    local root = WM:CreateTopLevelWindow(compact and "ArclightTauntBossEarlyAlert" or "ArclightTauntBossAlert")
    alert.root = root
    root:SetDimensions(alert.width, alert.height)
    if root.SetPixelRoundingEnabled then root:SetPixelRoundingEnabled(true) end
    root:SetDrawTier(DT_HIGH)
    root:SetMouseEnabled(false)
    A.SetHidden(root, true)
    if compact then
        alert.frameHandler = function(_, time)
            if alert.visibleUntil then A.UpdateBossAlert(time or Now(), kind) end
        end
    end
    alert.frameUpdatesEnabled = false
    local body = root
    if compact then
        root:SetAutoRectClipChildren(true)
        body = WM:CreateControl(nil, root, CT_CONTROL)
        body:SetDimensions(alert.width, alert.height)
        if body.SetPixelRoundingEnabled then body:SetPixelRoundingEnabled(false) end
        body:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
        alert.content, alert.contentOffset = body, 0
    end
    local background = WM:CreateControl(nil, body, CT_TEXTURE)
    background:SetTexture(compact and BOSS_EARLY_TEXTURE or BOSS_WARNING_TEXTURE)
    background:SetAnchorFill(body)
    DrawOrder(background, DL_BACKGROUND, 0)
    SetColor(background, C.alertBackground, A.saved.bossAlertOpacity / 100)
    alert.backgroundControl = background
    -- The neutral DDS carries a soft edge accent without a solid colour wash.
    -- It follows the same clipped body during the early reveal.
    alert.accent = WM:CreateControl(nil, body, CT_TEXTURE)
    alert.accent:SetTexture(A.BOSS_BANNER_ACCENT_TEXTURE)
    alert.accent:SetAnchorFill(body)
    DrawOrder(alert.accent, DL_BACKGROUND, 1)

    local edgeColor = compact and C.safe or C.alertEdge
    local hairColor = compact and C.alertEarlyHairline or C.alertHairline
    alert.edge = Solid(body, edgeColor)
    alert.edge:SetAnchor(TOPLEFT, body, TOPLEFT, 0, 0)
    alert.edge:SetDimensions(5, alert.height)
    DrawOrder(alert.edge, DL_CONTROLS, 1)
    alert.icon = WM:CreateControl(nil, body, CT_TEXTURE)
    alert.icon:SetResizeToFitFile(false)
    alert.icon:SetTexture(BOSS_ICON_TEXTURE)
    alert.icon:SetTextureCoords(0.125, 0.875, 0.125, 0.875)
    local iconWidth = compact and 32 or 48
    local iconHeight = iconWidth * BOSS_ICON_HEIGHT_RATIO
    alert.icon:SetAnchor(TOPLEFT, body, TOPLEFT, iconCenterX - iconWidth / 2, (alert.height - iconHeight) / 2)
    alert.icon:SetDimensions(iconWidth, iconHeight)
    SetColor(alert.icon, C.bossIcon)
    DrawOrder(alert.icon, DL_TEXT, 1)

    alert.title = Label(body, FONT_HEADER, compact and C.alertEarlyTitle or C.alertTitle)
    alert.title:SetAnchor(TOPLEFT, body, TOPLEFT, textX, compact and 6 or 13)
    alert.title:SetDimensions(alert.textWidth, compact and 22 or 32)
    alert.title:SetText("")
    DrawOrder(alert.title, DL_TEXT, 2)
    alert.subtitle = Label(body, FONT_NAME, C.bossName)
    alert.subtitle:SetAnchor(TOPLEFT, body, TOPLEFT, textX, compact and 29 or 47)
    alert.subtitle:SetDimensions(alert.textWidth, compact and 20 or 27)
    alert.subtitle:SetText("")
    DrawOrder(alert.subtitle, DL_TEXT, 2)
    alert.measure = WM:CreateControl(nil, root, CT_LABEL)
    alert.measure:SetDimensions(10000, 1000)
    A.SetHidden(alert.measure, true)
    local divider = Solid(body, compact and C.alertEarlyHairline or {0.57, 0.37, 0.43, 0.55})
    alert.divider = divider
    divider:SetAnchor(TOPLEFT, body, TOPLEFT, dividerX, compact and 8 or 13)
    divider:SetDimensions(1, compact and 40 or 63)
    DrawOrder(divider, DL_CONTROLS, 1)
    alert.topLine = Solid(body, hairColor)
    alert.topLine:SetAnchor(TOPLEFT, body, TOPLEFT, 0, 0)
    alert.topLine:SetDimensions(alert.width, 1)
    alert.topLine:SetPixelRoundingEnabled(true)
    DrawOrder(alert.topLine, DL_CONTROLS, 1)
    local track = Solid(body, compact and {0.10, 0.30, 0.27, 0.65} or {0.33, 0.16, 0.22, 0.65})
    alert.track = track
    track:SetAnchor(BOTTOMLEFT, body, BOTTOMLEFT, 5, 0)
    track:SetDimensions(alert.progressWidth, 3)
    DrawOrder(track, DL_CONTROLS, 1)
    alert.timerFill = Solid(body, edgeColor)
    alert.timerFill:SetAnchor(BOTTOMLEFT, body, BOTTOMLEFT, 5, 0)
    alert.timerFill:SetDimensions(alert.progressWidth, 3)
    alert.timerFill:SetPixelRoundingEnabled(false)
    DrawOrder(alert.timerFill, DL_CONTROLS, 2)
end
local function MakeUI()
    local root = WM:CreateTopLevelWindow("ArclightTauntHUD")
    A.root = root
    A.listVisible, A.listDraggable = false, nil
    root:SetDimensions(GetWidth(), GetListTopInset())
    root:SetDrawTier(DT_HIGH)
    root:SetClampedToScreen(true)
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    A.SetHidden(root, true)
    Layout()

    -- A quiet, text-free cap above each populated column; no status header.
    A.columnCaps = {}
    for i = 1, 2 do
        local cap = WM:CreateControl(nil, root, CT_CONTROL)
        cap:SetDimensions(GetColumnWidth(), 2)
        local background = Solid(cap, C.header)
        background:SetAnchorFill(cap)
        local rails = {}
        for half = 1, 2 do
            local rail = Solid(cap, C.muted)
            local first, last = half == 1 and 0.08 or 0.5, half == 1 and 0.5 or 0.08
            rail:SetGradientColors(ORIENTATION_HORIZONTAL, 0.67, 0.73, 0.79, first, 0.67, 0.73, 0.79, last)
            rail:SetAnchor(TOPLEFT, cap, TOPLEFT, 0, 0)
            rails[half] = rail
        end
        A.columnCaps[i] = {root = cap, rails = rails}
        A.SetHidden(cap, true)
    end

    A.footer = Solid(root, C.header)
    A.SetHidden(A.footer, true)
    A.footer:SetDimensions(GetWidth(), FOOTER_HEIGHT)
    A.more = Label(root, FONT_MORE, C.muted)
    A.SetHidden(A.more, true)
    A.more:SetDimensions(GetWidth() - 14, FOOTER_HEIGHT)

    GrowRowPool(A.saved.limit * A.saved.columns)

    -- Keep the working drag behavior; create a separate full-size mouse target
    -- *last* so the text/row textures never consume the dragging gestures.
    A.moveTint = Solid(root, C.moveTint)
    A.moveTint:SetAnchorFill(root)
    A.SetHidden(A.moveTint, true)

    A.dragSurface = WM:CreateControl(nil, root, CT_CONTROL)
    A.dragSurface:SetAnchorFill(root)
    A.dragSurface:SetMouseEnabled(false)
    A.SetHidden(A.dragSurface, true)
    A.dragSurface:SetHandler("OnMouseDown", function(_, button)
        if A.listDraggable and button == MOUSE_BUTTON_INDEX_LEFT then
            A.dragActive = true
            root:StartMoving()
        end
    end)
    A.dragSurface:SetHandler("OnMouseUp", function(_, button)
        if A.dragActive and button == MOUSE_BUTTON_INDEX_LEFT then
            SavePosition() -- StopMovingOrResizing, persist X/Y and re-anchor
            -- A paused preview has no next tick to fit a window resized mid-drag.
            if A.demoPausedAt then A.Tick() end
        end
    end)

    A.moveHint = Label(root, FONT_MORE, C.white, TEXT_ALIGN_CENTER)
    A.moveHint:SetDimensions(GetWidth(), 18)
    A.SetHidden(A.moveHint, true)
    A.moveHint:SetText(T("HOLD LEFT CLICK + DRAG   |   LOCK IN SETTINGS"))

    MakeBossAlert("expired")
    MakeBossAlert("early")
    A.PositionBossAlerts()
end

local function InWorldHUD()
    if A.moving or A.demo or not A.saved.hideInMenus then return true end
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
-- Keep invalidation order explicit: geometry, appearance, identity, then countdown.
-- Existing row caches remain authoritative; no per-frame context tables.
local function UpdateRowLayout(r, t, i, rowsPerCol, topInset, columnWidth, now, saved, fullMode, rowGap, rowHeight)
    local col = math.floor((i - 1) / rowsPerCol)
    local mirrored, highContrast = saved.mirrorTauntList == true, saved.highContrast == true
    if mirrored then col = saved.columns - 1 - col end
    local line = (i - 1) % rowsPerCol
    A.PlaceRow(r, t, now, col * (columnWidth + A.layoutColumnGap), topInset + line * (rowHeight + rowGap))
    if r.lastRowHeight ~= rowHeight then
        r.box:SetHeight(rowHeight)
        r.lastRowHeight = rowHeight
    end
    if r.lastMirrored ~= mirrored then
        local nameSide = mirrored and TOPRIGHT or TOPLEFT
        local timerSide = mirrored and TOPLEFT or TOPRIGHT
        local sign = mirrored and -1 or 1
        r.accent:ClearAnchors(); r.accent:SetAnchor(nameSide, r.box, nameSide, 0, 0)
        r.time:ClearAnchors(); r.time:SetAnchor(timerSide, r.box, timerSide, -sign * 9, 0)
        r.name:SetHorizontalAlignment(mirrored and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        r.time:SetHorizontalAlignment(mirrored and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
        local fillSide = mirrored and BOTTOMRIGHT or BOTTOMLEFT
        r.fill:ClearAnchors(); r.fill:SetAnchor(fillSide, r.barRegion, fillSide, 0, 0)
        r.mediaFill:ClearAnchors(); r.mediaFill:SetAnchor(fillSide, r.barRegion, fillSide, 0, 0)
        -- Only texture coordinates change, never glyphs or saved media paths.
        r.mediaFill:SetTextureCoords(mirrored and 1 or 0, mirrored and 0 or 1, 0, 1)
        r.lastMirrored, r.lastBossIcon = mirrored, nil
    end
    if r.lastHighContrast ~= highContrast then
        A.SetHidden(r.contrastEdge, not highContrast)
        r.lastHighContrast = highContrast
    end
    local contentHeight = fullMode and rowHeight or rowHeight - (r.barHeight or saved.barHeight)
    local focusPad = A.focusPadding or 2
    local focusClearance = A.focusClearance or 0
    local focusVerticalPad = math.min(focusPad, rowGap)
    if r.lastContentHeight ~= contentHeight or r.lastContentWidth ~= columnWidth
        or r.lastContentContrast ~= highContrast or r.lastContentRowHeight ~= rowHeight
        or r.lastFocusThickness ~= r.focusThickness or r.lastFocusPadding ~= focusPad
        or r.lastFocusClearance ~= focusClearance
        or r.lastFocusVerticalPadding ~= focusVerticalPad then
        r.name:SetHeight(contentHeight)
        r.time:SetHeight(contentHeight)
        r.fullFill:SetHeight(rowHeight)
        -- Continue the urgency stripe through the narrow countdown's corner.
        r.accent:SetHeight(rowHeight)
        r.surface:SetDimensions(columnWidth, contentHeight)
        r.progressRegion:SetHeight(rowHeight)
        r.focusViewport:ClearAnchors()
        -- Clip the shimmer to the real gap so it cannot paint a neighbor.
        r.focusViewport:SetAnchor(TOPLEFT, r.box, TOPLEFT, -focusPad, -focusVerticalPad)
        r.focusViewport:SetDimensions(columnWidth + 2 * focusPad, rowHeight + 2 * focusVerticalPad)
        r.focusSweep:SetHeight(rowHeight + 2 * focusVerticalPad)
        for _, glint in ipairs(r.focusGlints) do glint:SetHeight(focusVerticalPad) end
        r.focusTravelWidth = columnWidth + 2 * focusPad
        local edge = r.focusThickness or (highContrast and 2 or 1)
        for side, outline in pairs(r.focusOutline) do
            local outside = edge + focusClearance
            local x, y, w, h = -outside, -outside, columnWidth + 2 * outside, edge
            if side == "bottom" then y = rowHeight + focusClearance
            elseif side == "left" then y, w, h = -focusClearance, edge, rowHeight + 2 * focusClearance
            elseif side == "right" then x, y, w, h = columnWidth + focusClearance, -focusClearance, edge, rowHeight + 2 * focusClearance end
            outline:ClearAnchors()
            outline:SetAnchor(TOPLEFT, r.box, TOPLEFT, x, y)
            outline:SetDimensions(w, h)
        end
        r.lastContentHeight, r.lastContentWidth, r.lastContentContrast = contentHeight, columnWidth, highContrast
        r.lastContentRowHeight = rowHeight
        r.lastFocusThickness = edge
        r.lastFocusPadding = focusPad
        r.lastFocusClearance = focusClearance
        r.lastFocusVerticalPadding = focusVerticalPad
        r.lastBossIcon, r.lastMarkerIcon = nil, nil
    end
    return mirrored, highContrast, contentHeight
end

local function SetCountdownColor(r, danger, warning, highContrast)
    local color
    if highContrast or A.paletteProfile == "custom" then
        color = danger and C.timeDanger or (warning and C.timeWarning or C.timeSafe)
    else
        color = danger and C.danger or (warning and C.warning or C.safe)
    end
    if r.lastTimeColor ~= color then SetColor(r.time, color); r.lastTimeColor = color end
end

local function UpdateRowAppearance(r, t, now, saved, fullMode, highContrast)
    local expired = A.IsLost(t, now)
    local remaining = math.max(0, t.endTime - now)
    local warning = expired or remaining <= saved.warningAt
    local danger = expired or remaining <= saved.dangerAt
    local color = danger and (highContrast and C.highDanger or C.danger) or (warning and C.warning or C.safe)
    local focusId = A.demo and A.demoFocusId or A.activeTarget
    local selected = saved.highlightTarget and t.unitId == focusId

    local rowColor = C.row
    -- In full-row mode the fill itself indicates urgency; avoid a
    -- competing background tint on the unfilled part of the row.
    if saved.subtleWarningBg and not fullMode and not highContrast then
        rowColor = danger and C.dangerRow or (warning and C.warningRow or C.row)
    end
    if highContrast then
        rowColor = fullMode and C.highRow or (danger and C.highDangerRow or (warning and C.highWarningRow or C.highSafeRow))
    end
    local opacity = highContrast and 1 or saved.opacity
    if r.lastRowColor ~= rowColor or r.lastOpacity ~= opacity then
        SetColor(r.bg, rowColor, opacity)
        r.lastRowColor, r.lastOpacity = rowColor, opacity
    end
    -- Legacy textured backgrounds share the same opacity slider as the base.
    if not highContrast and r.backgroundTexturePath and saved.backgroundKey ~= A.MEDIA_BG_NONE
        and r.lastBackgroundOpacity ~= saved.opacity then
        r.bgTexture:SetColor(1, 1, 1, saved.opacity)
        r.lastBackgroundOpacity = saved.opacity
    end
    -- Only issue native SetColor calls when the urgency band changes.
    -- Native size animations move the fills independently of this model tick.
    if r.lastUrgencyColor ~= color then
        SetColor(r.accent, color)
        SetColor(r.fill, color)
        SetColor(r.mediaFill, color)
        r.lastUrgencyColor = color
    end
    A.SetHidden(r.surface, not highContrast)
    local accentWidth = danger and 7 or (warning and 5 or (highContrast and 4 or 3))

    SetCountdownColor(r, danger, warning, highContrast)
    return expired, remaining, warning, danger, color, accentWidth, selected
end

local function UpdateRowIdentity(r, t, now, saved, mirrored, contentHeight, columnWidth, selected)
    -- The boss name uses an independent, constant high-contrast
    -- colour. Red/yellow/turquoise remain exclusive to taunt urgency.
    -- This also holds when the boss is the selected target.
    local boss = A.BossVisible(t)
    local specialBossName = boss and saved.highlightBossNames
    local nameColor = specialBossName and C.bossName or C.white
    if r.lastNameColor ~= nameColor then
        SetColor(r.name, nameColor)
        r.lastNameColor = nameColor
    end
    -- The focus marking stays visually separate from the severity
    -- colour: no replacing the red/yellow/turquoise countdown.
    A.AnimateRowFocus(r, selected, now)
    A.AnimateRowEntry(r, t, now, selected)
    local showBoss = saved.showBossIcon and boss
    A.SetHidden(r.bossIcon, not showBoss)
    local markerTexture = saved.showTargetMarkers and t.targetMarkerTexture
    local showMarker = type(markerTexture) == "string" and markerTexture ~= ""
    if showMarker and not r.targetMarkerIcon then
        r.targetMarkerIcon = WM:CreateControl(nil, r.box, CT_TEXTURE)
        r.targetMarkerIcon:SetResizeToFitFile(false)
        r.targetMarkerIcon:SetColor(1, 1, 1, 1)
        DrawOrder(r.targetMarkerIcon, DL_TEXT, 1)
    end
    if r.targetMarkerIcon then
        A.SetHidden(r.targetMarkerIcon, not showMarker)
        if showMarker and r.lastTargetMarkerTexture ~= markerTexture then
            r.targetMarkerIcon:SetTexture(markerTexture)
            r.lastTargetMarkerTexture = markerTexture
        end
    end
    -- The skull texture and its constant bone-ivory tint do not
    -- change when a taunt's remaining time changes.
    local displayName = t.name or T("Unknown enemy")
    if r.lastDisplayName ~= displayName then
        r.name:SetText(displayName)
        r.lastDisplayName = displayName
    end
    -- Mirror the group around its fixed urgency-side icon; short names never
    -- move the skull away from the stripe.
    local markerOffset = showBoss and BOSS_ICON_WIDTH + ICON_GROUP_GAP or 0
    local iconSpace = showMarker and markerOffset + MARKER_SLOT_WIDTH or (showBoss and BOSS_ICON_WIDTH or 0)
    if r.lastBossIcon ~= showBoss or r.lastMarkerIcon ~= showMarker then
        r.name:ClearAnchors()
        local side = mirrored and TOPRIGHT or TOPLEFT
        local inset = 12 + iconSpace
        r.name:SetAnchor(side, r.box, side, mirrored and -inset or inset, 0)
        r.lastBossIcon, r.lastMarkerIcon = showBoss, showMarker
    end
    local nameWidth = columnWidth - 79 - iconSpace
    if r.lastNameWidth ~= nameWidth then
        r.name:SetWidth(nameWidth)
        r.lastNameWidth = nameWidth
    end
    if r.lastIconContentHeight ~= contentHeight or r.lastIconMirrored ~= mirrored then
        r.bossIcon:ClearAnchors()
        local size = math.min(BOSS_ICON_WIDTH, contentHeight - 2)
        local iconHeight = size * BOSS_ICON_HEIGHT_RATIO
        r.bossIcon:SetDimensions(size, iconHeight)
        local y = (contentHeight - iconHeight) / 2
        if mirrored then
            r.bossIcon:SetAnchor(TOPRIGHT, r.box, TOPRIGHT, -10, y)
        else
            r.bossIcon:SetAnchor(TOPLEFT, r.box, TOPLEFT, 10, y)
        end
        r.lastIconContentHeight, r.lastIconMirrored = contentHeight, mirrored
    end
    if showMarker and (r.lastMarkerHeight ~= contentHeight or r.lastMarkerMirrored ~= mirrored
        or r.lastMarkerBoss ~= showBoss) then
        local side = mirrored and TOPRIGHT or TOPLEFT
        local inset = 10 + markerOffset
        local size = math.min(16, contentHeight - 2)
        r.targetMarkerIcon:ClearAnchors()
        r.targetMarkerIcon:SetDimensions(size, size)
        r.targetMarkerIcon:SetAnchor(side, r.box, side, mirrored and -inset or inset, (contentHeight - size) / 2)
        r.lastMarkerHeight, r.lastMarkerMirrored, r.lastMarkerBoss = contentHeight, mirrored, showBoss
    end
    if r.lastColumnWidth ~= columnWidth then
        r.box:SetWidth(columnWidth)
        r.lastColumnWidth = columnWidth
    end
end

local function UpdateRowProgress(r, t, now, saved, fullMode, highContrast, columnWidth, mirrored,
    expired, remaining, warning, danger, color, accentWidth)
    -- The persistent urgency stripe is outside the countdown's usable distance.
    -- Scale time over that distance, rather than hiding the final seconds under it.
    local progressWidth = columnWidth - accentWidth
    if r.lastProgressMirrored ~= mirrored then
        local fullSide = mirrored and TOPRIGHT or TOPLEFT
        local farSide = mirrored and TOPLEFT or TOPRIGHT
        local stripSide = mirrored and BOTTOMRIGHT or BOTTOMLEFT
        r.progressRegion:ClearAnchors(); r.progressRegion:SetAnchor(farSide, r.box, farSide, 0, 0)
        r.fullFill:ClearAnchors(); r.fullFill:SetAnchor(fullSide, r.progressRegion, fullSide, 0, 0)
        r.barRegion:ClearAnchors(); r.barRegion:SetAnchor(stripSide, r.progressRegion, stripSide, 0, 0)
        r.contrastEdge:ClearAnchors(); r.contrastEdge:SetAnchor(fullSide, r.progressRegion, fullSide, 0, 0)
        r.lastProgressMirrored = mirrored
    end
    A.AnimateRowAccent(r, t, now, columnWidth, accentWidth, fullMode, highContrast)
    r.lastProgressWidth, r.lastProgressInset = progressWidth, accentWidth
    local barHidden = expired or remaining <= 0
    A.AnimateRowProgress(r, t, now, progressWidth, fullMode, highContrast, expired)
    local fillColor = danger and C.fullDanger or (warning and C.fullWarning or C.fullSafe)
    if highContrast then
        fillColor = danger and C.highFullDanger or (warning and C.highFullWarning or C.highFullSafe)
    end
    if r.lastFullColor ~= fillColor then
        SetColor(r.fullFill, fillColor)
        r.lastFullColor = fillColor
    end
    A.SetHidden(r.fullFill, not fullMode or barHidden)
    -- Full-row and narrow modes share the same persistent urgency marker.
    A.SetHidden(r.accent, false)
    A.SetHidden(r.barRegion, fullMode)
    local texturedTrack = saved.texturedTrack and not highContrast
    A.SetHidden(r.track, fullMode or texturedTrack)
    A.SetHidden(r.trackTexture, fullMode or not texturedTrack)
    A.SetHidden(r.fill, fullMode or barHidden or r.useMediaFill)
    A.SetHidden(r.mediaFill, fullMode or barHidden or not r.useMediaFill)
    local tipParent = fullMode and r.fullFill or (r.useMediaFill and r.mediaFill or r.fill)
    local pixelUnit = A.focusClearance or 1
    if r.tipParent ~= tipParent or r.tipMirrored ~= mirrored or r.tipPixelUnit ~= pixelUnit then
        local top = mirrored and TOPLEFT or TOPRIGHT
        local bottom = mirrored and BOTTOMLEFT or BOTTOMRIGHT
        r.progressTip:SetParent(tipParent)
        r.progressTip:ClearAnchors()
        r.progressTip:SetAnchor(top, tipParent, top, 0, 0)
        r.progressTip:SetAnchor(bottom, tipParent, bottom, 0, 0)
        r.progressTip:SetWidth(2 * pixelUnit)
        r.progressTip:SetGradientColors(ORIENTATION_HORIZONTAL,
            1, 1, 1, mirrored and 1 or 0, 1, 1, 1, mirrored and 0 or 1)
        DrawOrder(r.progressTip, fullMode and DL_BACKGROUND or DL_CONTROLS, 4)
        r.tipParent, r.tipMirrored, r.tipPixelUnit = tipParent, mirrored, pixelUnit
    end
    if r.lastTipColor ~= color or r.lastTipFull ~= fullMode then
        SetColor(r.progressTip, color, fullMode and 0.5 or 0.9)
        r.lastTipColor, r.lastTipFull = color, fullMode
    end
    A.SetHidden(r.progressTip, barHidden)
end

local function UpdateRowCountdown(r, remaining, expired, smartTime)
    -- Always show numerical seconds, including expired (0,0).
    -- Explicit decimal comma avoids depending on ESO/client locale.
    local decimals = expired or not smartTime or remaining <= SMART_TIME_DECIMAL_AT
    local value = expired and 0 or math.ceil(decimals and remaining * 10 or remaining)
    if r.lastTimerValue == value and r.lastTimerDecimals == decimals then return end
    r.lastTimerValue, r.lastTimerDecimals = value, decimals
    local displayTime
    if expired then
        displayTime = "0,0"
    elseif decimals then
        displayTime = string.format("%.1f", value / 10):gsub("%.", ",")
    else
        displayTime = tostring(value)
    end
    r.time:SetText(displayTime)
    r.lastDisplayTime = displayTime
end

local function RenderRow(r, t, i, rowsPerCol, topInset, columnWidth, now, saved, fullMode, rowGap, rowHeight)
    local mirrored, highContrast, contentHeight = UpdateRowLayout(r, t, i, rowsPerCol, topInset, columnWidth,
        now, saved, fullMode, rowGap, rowHeight)
    local expired, remaining, warning, danger, color, accentWidth, selected =
        UpdateRowAppearance(r, t, now, saved, fullMode, highContrast)
    UpdateRowIdentity(r, t, now, saved, mirrored, contentHeight, columnWidth, selected)
    UpdateRowProgress(r, t, now, saved, fullMode, highContrast, columnWidth, mirrored,
        expired, remaining, warning, danger, color, accentWidth)
    UpdateRowCountdown(r, remaining, expired, saved.smartTime)
    A.AnimateRowGloss(r, t, now, columnWidth, fullMode, danger)
end

local function ObserveTargets(now)
    if not A.demo and (A.reticleDirty or not A.lastReticleScan or now - A.lastReticleScan >= RETICLE_SCAN_INTERVAL) then
        A.lastReticleScan = now
        if next(A.targets) then
            A.TargetChanged()
        elseif A.ReticleNeedsUpdate() then
            -- No record to correlate or mark. Boss-only mode still needs its
            -- ordinary classification pass before deciding whether to scan.
            A.TargetChanged(not A.saved.reticleBossOnly)
        elseif A.activeTarget then
            A.activeTarget = nil
        end
    end
end

local function UpdateTargets(now, renderList)
    -- Catch overdue timers before Gather reaps them. A frame hitch longer
    -- than the normal two-second linger must not silently lose a boss alert.
    if A.inCombat and (A.saved.bossAlertText or A.saved.bossAlertSound) and next(A.targets) then
        A.QueueBossLosses(A.targets, now)
    end
    -- Pending warnings still refer to their original target/generation. Process
    -- them before Gather can remove a two-second-old loss after a frame hitch.
    A.ProcessBossWarnings(now)
    local active, lost
    if renderList then
        -- Gather renders sample rows in preview. Live effects still use the
        -- combat clock for cleanup and warnings, even if the sample is paused.
        if A.demo and next(A.targets) then A.MaintainLiveTargets(now) end
        active, lost = A.Gather(now, false, A.saved.bossListOnly)
    else
        A.MaintainLiveTargets(now)
    end
    A.ExpireBossAlert(now)
    A.CheckEarlyBossWarnings(now)
    return active, lost
end

local function UpdateDemoFocus(now, items)
    if not A.demo then return end
    now = A.DemoNow(now)
    if A.demoFocusUntil and now < A.demoFocusUntil then
        for _, t in ipairs(items) do
            if t.unitId == A.demoFocusId then return end
        end
    end
    -- Keep preview focus on a visible row, independent of new taunts.
    -- Work only at focus changes, using already selected visible records.
    local newest, firstActive, fallback
    for _, t in ipairs(items) do
        fallback = fallback or t
        if t.endTime > now then
            firstActive = firstActive or t
            if not newest or t.startTime > newest.startTime then newest = t end
        end
    end
    local candidates = {}
    for _, t in ipairs(items) do
        if t.endTime > now and t ~= newest and t.unitId ~= A.demoFocusId then
            candidates[#candidates + 1] = t
        end
    end
    local candidate = #candidates > 0 and candidates[math.random(#candidates)] or firstActive or fallback
    A.demoFocusId = candidate and candidate.unitId or nil
    A.demoFocusUntil = candidate and now + 5 + math.random(3000) / 1000 or nil
end

-- Reassign pooled controls by record identity only when membership/order/layout
-- changes. The regular tick neither rebuilds this map nor restarts transitions.
local function PrepareRows(items, now, saved, rowsPerCol, rowHeight, rowGap, topInset, columnWidth, focusId)
    local previous = A.lastVisibleItems
    local layoutChanged = A.rowLayoutScale ~= A.renderScale or A.rowLayoutWidth ~= columnWidth
        or A.rowLayoutHeight ~= rowHeight or A.rowLayoutGap ~= rowGap or A.rowLayoutTop ~= topInset
        or A.rowLayoutColumnGap ~= A.layoutColumnGap or A.rowLayoutLimit ~= rowsPerCol
        or A.rowLayoutColumns ~= saved.columns or A.rowLayoutMirror ~= saved.mirrorTauntList
        or A.rowLayoutFull ~= saved.barDisplay or A.rowLayoutDemo ~= A.demo
        or A.rowLayoutReduced ~= saved.reduceAnimations
    local changed = layoutChanged or not previous or #previous ~= #items
    local visibleFocus
    for i, target in ipairs(items) do
        if focusId and target.unitId == focusId then visibleFocus = focusId end
        if not previous or previous[i] ~= target then changed = true end
        local row = A.rows[i]
        -- The old slot can belong to a removed arrival. Only its own record
        -- can force an urgent reveal; a selected survivor inheriting that slot
        -- must not cancel otherwise safe compaction.
        if row and row.displayTarget == target and row.revealAt
            and (target.unitId == focusId or target.endTime - now <= saved.dangerAt) then
            changed = true
        end
    end
    A.ObserveFocus(visibleFocus, now)
    if not changed then return end
    local wanted, byTarget, oldRanks, spare, ordered = {}, {}, {}, {}, {}
    for _, target in ipairs(items) do wanted[target] = true end
    for i, row in ipairs(A.rows) do
        if row.displayTarget and wanted[row.displayTarget] then
            byTarget[row.displayTarget], oldRanks[row.displayTarget] = row, i
        else spare[#spare + 1] = row end
    end
    local consistent = not layoutChanged and not saved.reduceAnimations
    local lastRanks, blockedColumns = {}, {}
    for i, target in ipairs(items) do
        local rank = oldRanks[target]
        local column = math.floor((i - 1) / rowsPerCol)
        if rank and math.floor((rank - 1) / rowsPerCol) == column then
            local col = saved.mirrorTauntList and saved.columns - 1 - column or column
            if lastRanks[col] and rank < lastRanks[col] then blockedColumns[col] = true end
            lastRanks[col] = rank
        end
    end
    local geometry, movingColumns, spareIndex = {}, {}, 1
    for i, target in ipairs(items) do
        local row = byTarget[target]
        local existing = row ~= nil
        if not row then
            row, spareIndex = spare[spareIndex], spareIndex + 1
            A.StopRowAnimations(row)
        end
        ordered[i] = row
        local col = math.floor((i - 1) / rowsPerCol)
        if saved.mirrorTauntList then col = saved.columns - 1 - col end
        local x = col * (columnWidth + A.layoutColumnGap)
        local y = topInset + ((i - 1) % rowsPerCol) * (rowHeight + rowGap)
        local oldX, oldY = A.RowPosition(row, now)
        local move = consistent and not blockedColumns[col] and existing
            and oldX == x and oldY and math.abs(oldY - y) > .001
        if move then movingColumns[col] = true end
        local arrival = not existing or oldX ~= x
        -- Do not extend an interrupted arrival or hold an urgent/selected record
        -- behind an animation. Settle that column to the latest real state.
        if row.revealAt or (arrival and (target.unitId == focusId or target.endTime - now <= saved.dangerAt)) then
            blockedColumns[col] = true
        end
        geometry[i] = {col = col, x = x, y = y, move = move, fromY = oldY, arrival = arrival, existing = existing}
    end
    for i, target in ipairs(items) do
        local row, plan = ordered[i], geometry[i]
        local moves = movingColumns[plan.col] and not blockedColumns[plan.col]
        if layoutChanged or not plan.existing or row.placementTarget ~= target
            or row.placementX ~= plan.x or row.placementY ~= plan.y or plan.move or row.revealAt then
            row.placementPlan = {move = moves and plan.move, fromY = plan.fromY, wait = moves and plan.arrival}
        end
        row.displayTarget = target
    end
    for i = spareIndex, #spare do ordered[#ordered + 1] = spare[i] end
    A.rows = ordered
    A.rowLayoutScale, A.rowLayoutWidth, A.rowLayoutHeight = A.renderScale, columnWidth, rowHeight
    A.rowLayoutGap, A.rowLayoutTop, A.rowLayoutColumnGap = rowGap, topInset, A.layoutColumnGap
    A.rowLayoutLimit, A.rowLayoutColumns, A.rowLayoutMirror = rowsPerCol, saved.columns, saved.mirrorTauntList
    A.rowLayoutFull, A.rowLayoutDemo = saved.barDisplay, A.demo
    A.rowLayoutReduced = saved.reduceAnimations
end

local function RenderList(now, active, lost, items, saved)
    UpdateDemoFocus(now, items)
    local focusId = saved.highlightTarget
        and (A.demo and A.demoFocusId or A.activeTarget) or nil
    A.rowVisualsSuspended = false
    local total = #active + #lost
    local visible = #items
    local hidden = total - visible

    local mirrored = saved.mirrorTauntList == true
    if A.lastListMirrored ~= mirrored then
        A.more:SetHorizontalAlignment(mirrored and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        A.lastListMirrored = mirrored
    end
    -- A changing total must not move the column boundary back and forth.
    local rowsPerCol = saved.limit
    local rowCount = math.min(rowsPerCol, visible)
    local peakReset = A.peakColumns ~= saved.columns or A.peakLimit ~= saved.limit
        or A.peakScale ~= saved.scale or A.peakDemo ~= A.demoAt
        or A.peakBossOnly ~= saved.bossListOnly or A.peakBossMode ~= saved.bossMode
    if peakReset or not (A.inCombat or A.demo) then
        A.listPeakRows, A.listPeakFooter = rowCount, 0
    end
    A.peakColumns, A.peakLimit, A.peakScale, A.peakDemo = saved.columns, saved.limit, saved.scale, A.demoAt
    A.peakBossOnly, A.peakBossMode = saved.bossListOnly, saved.bossMode
    A.listPeakRows = math.max(A.listPeakRows or 0, rowCount)
    A.listPeakFooter = math.max(A.listPeakFooter or 0, hidden > 0 and FOOTER_HEIGHT or 0)
    local fullMode = saved.barDisplay == "full"
    local moveExtra = A.moving and 18 or 0
    local globalScale = GetUIGlobalScale()
    local sw, sh
    local resolvedScale = A.renderScale or saved.scale
    if not A.dragActive then
        sw, sh = GuiRoot:GetWidth(), GuiRoot:GetHeight()
        resolvedScale = ResolveListScale(A.listPeakRows, fullMode, A.listPeakFooter, moveExtra, sw, sh, globalScale)
    end
    A.layoutColumnGap = GetColumnGap(resolvedScale, globalScale)
    local columnWidth = GetColumnWidth()
    local width = columnWidth * saved.columns + A.layoutColumnGap * (saved.columns - 1)
    local scaleChanged = A.renderScale ~= resolvedScale
    if scaleChanged then
        A.renderScale = resolvedScale
        Layout()
    end
    if scaleChanged or A.mediaUIScale ~= globalScale then A.ApplyMedia(globalScale) end
    local topInset = GetListTopInset()
    -- Reserve room for an external outline even if a saved profile uses zero
    -- spacing. Do not change its preference or make rows jump on target changes.
    local rowGap = math.max(saved.rowGap, saved.highlightTarget and (A.focusRowGap or 2) or 0)
    local rowHeight = GetRowHeight(fullMode)
    local rowRegionHeight = rowCount * (rowHeight + rowGap)
    local footerY = topInset + rowRegionHeight
    -- Keep the transparent combat envelope stable while a pull shrinks. This
    -- avoids repeated rescaling/clamping and top shifts of a bottom anchor.
    local hudHeight = topInset + A.listPeakRows * (rowHeight + rowGap) + A.listPeakFooter + moveExtra
    if A.lastRootWidth ~= width or A.lastRootHeight ~= hudHeight then
        A.root:SetDimensions(width, hudHeight)
        A.lastRootWidth, A.lastRootHeight = width, hudHeight
    end
    ScreenBounds(width, hudHeight, resolvedScale, sw, sh)

    local columnsUsed = visible > rowsPerCol and 2 or (visible > 0 and 1 or 0)
    for i, cap in ipairs(A.columnCaps) do
        local column = i - 1
        local occupied = column < saved.columns and (mirrored and column >= saved.columns - columnsUsed
            or not mirrored and column < columnsUsed)
        A.SetHidden(cap.root, not occupied)
        if occupied and (cap.width ~= columnWidth or cap.gap ~= A.layoutColumnGap) then
            cap.root:ClearAnchors()
            cap.root:SetAnchor(TOPLEFT, A.root, TOPLEFT, column * (columnWidth + A.layoutColumnGap), 0)
            cap.root:SetWidth(columnWidth)
            for half, rail in ipairs(cap.rails) do
                rail:ClearAnchors()
                rail:SetAnchor(TOPLEFT, cap.root, TOPLEFT, (half - 1) * columnWidth / 2, 0)
                rail:SetWidth(columnWidth / 2)
            end
            cap.width, cap.gap = columnWidth, A.layoutColumnGap
        end
    end

    A.SetHidden(A.footer, hidden == 0)
    A.SetHidden(A.more, hidden == 0)
    if hidden > 0 then
        if A.lastFooterWidth ~= width or A.lastFooterY ~= footerY or A.lastFooterMirrored ~= mirrored then
            A.footer:SetWidth(width)
            A.footer:ClearAnchors()
            A.footer:SetAnchor(TOPLEFT, A.root, TOPLEFT, 0, footerY)
            A.more:ClearAnchors()
            local side = mirrored and TOPRIGHT or TOPLEFT
            A.more:SetAnchor(side, A.root, side, mirrored and -9 or 9, footerY)
            A.more:SetWidth(width - 14)
            A.lastFooterWidth, A.lastFooterY = width, footerY
            A.lastFooterMirrored = mirrored
        end
        if A.lastHiddenCount ~= hidden or A.lastFooterLanguage ~= A.language then
            local label = hidden == 1 and T("more (one)") or T("more")
            A.more:SetText(string.format("+%d %s", hidden, label))
            A.lastHiddenCount, A.lastFooterLanguage = hidden, A.language
        end
    end
    A.SetHidden(A.moveHint, not A.moving)
    if A.moving then
        A.moveHint:SetWidth(width)
        A.moveHint:ClearAnchors()
        A.moveHint:SetAnchor(BOTTOMLEFT, A.root, BOTTOMLEFT, 0, 0)
    end

    PrepareRows(items, now, saved, rowsPerCol, rowHeight, rowGap, topInset, columnWidth, focusId)
    for i = 1, #A.rows do
        local row = A.rows[i]
        A.SetHidden(row.box, i > visible)
        if i <= visible then
            RenderRow(row, items[i], i, rowsPerCol, topInset, columnWidth, now, saved, fullMode, rowGap, rowHeight)
        elseif row.displayTarget or row.progressTarget or row.focusRunning or row.focusSerial
            or row.placementRunning or row.revealRunning then
            A.StopRowAnimations(row)
        end
    end
    A.lastVisibleItems = items
end

local listVisibilityOverride

local function IsTauntListShown(saved)
    if listVisibilityOverride ~= nil then return listVisibilityOverride end
    return saved.showTauntList ~= false
end

function A.ClearTauntListVisibilityOverride()
    if listVisibilityOverride == nil then return false end
    listVisibilityOverride = nil
    return true
end

function A.ToggleTauntListVisibility()
    if not A.root or A.demo or A.moving then return false end
    if not A.ClearTauntListVisibilityOverride() then
        listVisibilityOverride = not IsTauntListShown(A.saved)
    end
    A.Tick()
    return true
end

local function Tick(reselectOrder, periodic)
    if not A.root then return end
    -- A separate crosshair or banner preview can keep the scheduler awake.
    -- Explicit settings, drag, resize and combat updates still take the full path.
    if periodic and A.demoPausedAt and A.demo and A.lastVisibleItems and not A.dragActive
        and not A.effectTickPending and not next(A.targets) and not A.pendingBossWarnings then
        local now = Now()
        A.ExpireBossAlert(now)
        A.UpdateReticleIndicator(now)
        A.RefreshUpdateState()
        return
    end
    A.effectTickPending = nil
    local now, saved = Now(), A.saved
    -- Allocate on startup or a capacity increase, independently of combat,
    -- visibility and preview. Shrinking the list keeps allocated rows reusable.
    local capacity = saved.limit * saved.columns
    if #A.rows < capacity then
        GrowRowPool(capacity)
        A.ApplyMedia()
    end
    ObserveTargets(now)
    -- The indicator and banners can keep the tick awake on their own.
    local canRenderList = A.demo or A.moving
        or (IsTauntListShown(saved) and next(A.targets) ~= nil and InWorldHUD())
    local active, lost = UpdateTargets(now, canRenderList)
    local hideRoot = not canRenderList or (not A.demo and not A.moving and #active + #lost == 0)
    if hideRoot and A.dragActive then SavePosition() end
    A.listVisible = not hideRoot
    A.SetHidden(A.root, hideRoot)
    ApplyPositionLock()
    if hideRoot then A.UpdateReticleIndicator(now) end
    A.RefreshUpdateState()
    -- Model/warnings keep running in menus and with the list switched off.
    -- Selection and all enemy-row
    -- rendering resume from current data on the first visible tick.
    if hideRoot then
        A.lastVisibleItems = nil
        A.listPeakRows, A.listPeakFooter = nil, nil
        if not A.rowVisualsSuspended then
            A.ObserveFocus(nil, A.DemoNow(now))
            for _, row in ipairs(A.rows) do A.StopRowAnimations(row) end
            A.rowVisualsSuspended = true
        end
        return
    end
    local displayNow = A.DemoNow(now)
    -- Gather already owns a fresh, sorted array. In the common case every
    -- active row fits, so this array is also the final display order.
    local items = active
    if #lost > 0 or #active > capacity or saved.pinBosses then
        items = A.SelectVisible(active, lost, capacity)
        if #lost > 0 and reselectOrder ~= true then
            items = A.StabilizeVisible(items, displayNow, #active == 0)
        end
    end
    RenderList(displayNow, active, lost, items, saved)
    A.UpdateReticleIndicator(now)
end


-- Public entry points used across modules.
A.GetListTopInset = GetListTopInset
A.GetColumnWidth = GetColumnWidth
A.GetWidth = GetWidth
A.MinimumRowHeight = MinimumRowHeight
A.Layout = Layout
A.ScreenBounds = ScreenBounds
A.SavePosition = SavePosition
A.IsListDraggable = IsListDraggable
A.FinishPositionDrags = FinishPositionDrags
A.FinishPlacement = FinishPlacement
A.GrowRowPool = GrowRowPool
A.ApplyPositionLock = ApplyPositionLock
A.SetPositionLocked = SetPositionLocked
A.EndDisplayPreviews = EndDisplayPreviews
A.SetMoving = SetMoving
A.NewRow = NewRow
A.MakeUI = MakeUI
A.InWorldHUD = InWorldHUD
A.Tick = Tick
