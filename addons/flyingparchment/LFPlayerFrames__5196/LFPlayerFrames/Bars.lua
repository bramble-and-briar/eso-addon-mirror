-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local hud = LFPlayerFramesHUD
local bars = {}
hud.bars = bars

local colors = hud.colors
bars.DEFAULT_HEIGHT = 22
bars.DEFAULT_WIDTH = 192
bars.DEFAULT_GAP = 20
bars.TARGET_WIDTH, bars.TARGET_HEIGHT = 248, 28
local WINDOW_PADDING, DEFAULT_Y = 34, -150
local TARGET_Y = -104
local TARGET_BOSS_OUTSET = 3
local TARGET_MIN_INLINE_HEIGHT = 20
local SHIELD_HEIGHT, MOUNT_HEIGHT = 4, 8
local INFO_HEIGHT, INFO_PADDING = 20, 34
local CLASS_ICON_SIZE = 24
local XP_HEIGHT, XP_PADDING = 8, 12
local STRIP_LABEL_SPACE = 32
local LEVEL_XP_COLOR = { 0.93, 0.42, 0.10 }
local LABEL_PADDING, LABEL_GAP = 6, 5
local READOUT_FONT = "$(BOLD_FONT)|$(KB_16)|outline"
local TRACK_COLOR = { 0.22, 0.25, 0.30 }
local LOW_READOUT_COLOR = { 1, 0.72, 0.69 }
local BORDER_COLOR = { 0, 0, 0 }
local TARGET_BORDER_COLOR = { 0.78, 0.67, 0.48 }
local TARGET_BOSS_BORDER_COLOR = { 0.89, 0.76, 0.54 }
local SOFT_BEVEL_CAP_TEXTURE = "/LFPlayerFrames/art/soft-bevel-cap.dds"
local friendlyTarget = { 0.26, 0.45, 0.29 }
local neutralTarget = { 0.54, 0.42, 0.20 }
local targetFillColors = {
    [UNIT_REACTION_FRIENDLY] = friendlyTarget,
    [UNIT_REACTION_NPC_ALLY] = friendlyTarget,
    [UNIT_REACTION_PLAYER_ALLY] = friendlyTarget,
    [UNIT_REACTION_COMPANION] = friendlyTarget,
    [UNIT_REACTION_HOSTILE] = { 0.66, 0.29, 0.33 },
}
-- Compensate for where the visible glyph sits inside each keyboard texture.
local classIconOffsets = {
    ["class_warden.dds"] = -4,
    ["class_sorcerer.dds"] = -1,
}
local materialPresets = {
    { key = "satin", name = "Satin", texture = "/LFPlayerFrames/art/straight-bar.dds" },
    { key = "matte", name = "Matte", texture = "/LFPlayerFrames/art/matte-bar.dds" },
    { key = "softBevel", name = "Soft Bevel", texture = "/LFPlayerFrames/art/soft-bevel-bar.dds" },
    { key = "minimalistic", name = "Minimalistic (LUIE)", mediaKey = "Minimalistic" },
    { key = "innerShadow", name = "Inner Shadow", mediaKey = "Inner Shadow" },
}
local materialTextures = {}
local groupedLayouts = {
    row = { title = "Grouped row", suffix = "Row", widthInBars = 3,
        offsetInBars = 1, healthRow = 0, firstRow = 0, secondRow = 0 },
    stack = { title = "Stack", suffix = "Stack", widthInBars = 1,
        offsetInBars = 0, healthRow = -1, firstRow = 0, secondRow = 1 },
    pyramid = { title = "Pyramid", suffix = "Pyramid", widthInBars = 2,
        offsetInBars = 0.5, healthRow = -0.5, firstRow = 0.5, secondRow = 0.5 },
}
local layouts = {}
local activeLayout, staminaType, targetBar

local function rectangle(parent, name, level, color)
    local control = WINDOW_MANAGER:CreateControl("$(parent)" .. name, parent, CT_BACKDROP)
    control:SetDrawLayer(DL_BACKGROUND)
    control:SetDrawLevel(level)
    control:SetEdgeColor(0, 0, 0, 0)
    control:SetCenterColor(color[1], color[2], color[3], 1)
    return { control = control, color = color }
end

local function colorRectangle(rect, color)
    if rect.color == color then return end
    rect.control:SetCenterColor(color[1], color[2], color[3], 1)
    rect.color = color
end

local function createSurface(parent, name, level)
    local control = WINDOW_MANAGER:CreateControl("$(parent)" .. name, parent, CT_TEXTURE)
    control:SetDrawLayer(DL_BACKGROUND)
    control:SetDrawLevel(level)
    return { control = control }
end

local function label(parent, anchor, relativeTo, relativePoint, x, y, name)
    local control = hud.CreateLabel(parent, READOUT_FONT, name and "$(parent)" .. name)
    control:SetDrawLevel(8)
    control:SetAnchor(anchor, relativeTo, relativePoint, x, y)
    return { control = control }
end

local function createLabelPair(parent, leftName, rightName)
    local left = label(parent, LEFT, parent, LEFT, LABEL_PADDING, 0, leftName)
    local right = label(parent, RIGHT, parent, RIGHT, -LABEL_PADDING, 0, rightName)
    left.control:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    right.control:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    left.control:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return left, right
end

local function updateLabelPair(left, right, width, leftText, rightText)
    if rightText ~= right.labelText then
        hud.UpdateLabel(right, rightText)
        right.width = rightText and right.control:GetTextWidth() or 0
    end
    if leftText then
        local reserve = rightText and right.width + LABEL_GAP or 0
        local available = math.max(1, width - 2 * LABEL_PADDING - reserve)
        if available ~= left.width then
            left.control:SetWidth(available)
            left.width = available
        end
    end
    hud.UpdateLabel(left, leftText)
end

local function setRange(bar, rect, first, last)
    local shown = first < last
    local width, height = bar.width, bar.height
    if shown and (first ~= rect.first or last ~= rect.last or width ~= rect.barWidth or height ~= rect.barHeight) then
        rect.control:ClearAnchors()
        rect.control:SetAnchor(LEFT, bar.control, LEFT, first * width, 0)
        rect.control:SetDimensions((last - first) * width, height)
        rect.first, rect.last, rect.barWidth, rect.barHeight = first, last, width, height
    end
    if shown ~= rect.shown then
        rect.control:SetHidden(not shown)
        rect.shown = shown
    end
end

local function createBar(parent, name, height, width)
    width = width or bars.DEFAULT_WIDTH
    local control = WINDOW_MANAGER:CreateControl("$(parent)" .. name, parent, CT_CONTROL)
    control:SetDimensions(width, height)
    control:SetHidden(true)
    local track = createSurface(control, "Track", 0)
    track.control:SetAnchor(CENTER, control, CENTER)
    track.control:SetDimensions(width, height)
    local fill = createSurface(control, "Fill", 1)
    fill.control:SetHidden(true)
    return { control = control, width = width, height = height, track = track, fill = fill }
end

local function resizeOutline(outline, width, height)
    local padding = 2 * outline.outset
    width, height = width + padding, height + padding
    outline.control:SetDimensions(width, height)
    local thickness = outline.thickness
    outline.top:SetDimensions(width, thickness)
    outline.bottom:SetDimensions(width, thickness)
    outline.left:SetDimensions(thickness, height - 2 * thickness)
    outline.right:SetDimensions(thickness, height - 2 * thickness)
end

local function createOutline(bar, name, thickness, color, level, outset)
    local control = WINDOW_MANAGER:CreateControl("$(parent)" .. name, bar.control, CT_CONTROL)
    control:SetAnchor(CENTER, bar.control, CENTER)
    local function edge(label, point)
        local line = rectangle(control, label, level, color).control
        line:SetAnchor(point, control, point)
        return line
    end
    local outline = { control = control, thickness = thickness, outset = outset or 0,
        top = edge("Top", TOP), bottom = edge("Bottom", BOTTOM), left = edge("Left", LEFT), right = edge("Right", RIGHT) }
    resizeOutline(outline, bar.width, bar.height)
    return outline
end

local function createMarker(bar, name, level, height, bottomInset)
    local marker = rectangle(bar.control, name, level, colors.threshold)
    marker.control:SetDimensions(2, height)
    marker.control:SetHidden(true)
    marker.bottomInset = bottomInset
    return marker
end

local function updateMarker(bar, marker, fraction, color)
    if fraction and (marker.fraction ~= fraction or marker.barWidth ~= bar.width or marker.barHeight ~= bar.height) then
        local x = math.max(1, math.min(bar.width - 1, fraction * bar.width))
        local y = marker.bottomInset and bar.height / 2 - marker.bottomInset or 0
        local point = marker.bottomInset and BOTTOM or CENTER
        marker.control:ClearAnchors()
        marker.control:SetAnchor(point, bar.control, LEFT, x, y)
        marker.fraction, marker.barWidth, marker.barHeight = fraction, bar.width, bar.height
    end
    if fraction then colorRectangle(marker, color) end
    marker.control:SetHidden(fraction == nil)
end

local function createPlayerBar(parent, name, x, y)
    local bar = createBar(parent, name, bars.DEFAULT_HEIGHT)
    bar.control:SetAnchor(CENTER, parent, CENTER, x, y)
    bar.readout = label(bar.control, CENTER, bar.control, CENTER, 0, 0)
    bar.valueLabel, bar.percentLabel = createLabelPair(bar.control, "Value", "Percent")
    bar.border = createOutline(bar, "Border", 1, BORDER_COLOR, 4)
    bar.border.control:SetAlpha(0.9)
    bar.outline = createOutline(bar, "LowOutline", 2, colors.low, 5)
    bar.outline.control:SetHidden(true)
    bar.threshold = createMarker(bar, "Threshold", 6, bar.height)
    return bar
end

local function addDamageHighlight(bar)
    local damage = rectangle(bar.control, "Damage", 3, colors.damage)
    damage.control:SetHidden(true)
    bar.damage = hud.CreateDamageHighlight(damage, function(first, last) setRange(bar, damage, first, last) end)
end

local function createHealth(parent, y)
    local bar = createPlayerBar(parent, "Health", 0, y)
    bar.trauma = rectangle(bar.control, "Trauma", 2, colors.trauma)
    bar.trauma.control:SetHidden(true)
    addDamageHighlight(bar)
    local shield = createBar(parent, "Shield", SHIELD_HEIGHT)
    shield.control:SetAnchor(BOTTOM, bar.control, TOP, 0, -2)
    shield.readout = label(shield.control, BOTTOM, shield.control, TOP, 0, 1)
    bar.healingSymbols = label(bar.control, BOTTOMRIGHT, shield.control, TOPRIGHT, 0, 1).control
    return bar, shield
end

local function createResource(parent, name, x, y)
    local bar = createPlayerBar(parent, name, x, y)
    bar.dodge = createMarker(bar, "Dodge", 7, 10, 1)
    return bar
end

local function createMount(parent, alignWithXP)
    local bar = createBar(parent, "Mount", MOUNT_HEIGHT)
    bar.threshold = createMarker(bar, "Threshold", 5, MOUNT_HEIGHT)
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", bar.control, CT_TEXTURE)
    icon:SetTexture("/LFPlayerFrames/art/horse.dds")
    icon:SetDrawLayer(DL_BACKGROUND)
    icon:SetDrawLevel(6)
    icon:SetDimensions(16, 16)
    if alignWithXP then
        bar.leadingSpace = STRIP_LABEL_SPACE
        bar.border = createOutline(bar, "Border", 1, BORDER_COLOR, 4)
        bar.border.control:SetAlpha(0.9)
        icon:SetAnchor(RIGHT, bar.control, LEFT, -LABEL_GAP, 0)
    else
        icon:SetAnchor(LEFT, bar.control, LEFT, 3, 0)
    end
    return bar
end

local function windowHeight(height, geometry)
    local rows = geometry and geometry.secondRow - geometry.healthRow + 1 or 1
    return WINDOW_PADDING + height * rows
end

local function createLayout(name)
    local layout = {}
    local width, height = bars.DEFAULT_WIDTH, bars.DEFAULT_HEIGHT
    if name == "separate" then
        local distance = width + bars.DEFAULT_GAP
        local frameHeight = windowHeight(height)
        local magicka = hud.CreateWindow("LFPlayerFramesCustomMagicka", "LFPlayerFrames (Magicka)",
            BOTTOM, -distance, DEFAULT_Y, width, frameHeight, false)
        local health = hud.CreateWindow("LFPlayerFramesCustomHealth", "LFPlayerFrames (Health)",
            BOTTOM, 0, DEFAULT_Y, width, frameHeight, false)
        local stamina = hud.CreateWindow("LFPlayerFramesCustomStamina", "LFPlayerFrames (Stamina)",
            BOTTOM, distance, DEFAULT_Y, width, frameHeight, false)
        layout.windows = { magicka, health, stamina }
        layout.first = createResource(magicka, "Magicka", 0, 0)
        layout.second = createResource(stamina, "Stamina", 0, 0)
        layout.health, layout.shield = createHealth(health, 0)
        layout.mount = createMount(stamina)
    else
        local geometry = groupedLayouts[name]
        local distance = width * geometry.offsetInBars
        local window = hud.CreateWindow("LFPlayerFramesCustom" .. geometry.suffix,
            "LFPlayerFrames (" .. geometry.title .. ")", BOTTOM, 0, DEFAULT_Y, width * geometry.widthInBars,
            windowHeight(height, geometry), false)
        layout.windows = { window }
        layout.health, layout.shield = createHealth(window, geometry.healthRow * height)
        layout.first = createResource(window, "Primary", -distance, geometry.firstRow * height)
        layout.second = createResource(window, "Secondary", distance, geometry.secondRow * height)
        layout.mount = createMount(window, name == "stack")
    end
    layout.detailsParent = layout.windows[2] or layout.windows[1]
    local info = WINDOW_MANAGER:CreateControl("$(parent)CharacterInfo", layout.detailsParent, CT_CONTROL)
    info:SetDimensions(width, INFO_HEIGHT)
    info:SetHidden(true)
    local nameLabel, rankLabel = createLabelPair(info, "Name", "Rank")
    local classIcon = WINDOW_MANAGER:CreateControl("$(parent)ClassIcon", info, CT_TEXTURE)
    classIcon:SetDrawLayer(DL_BACKGROUND)
    classIcon:SetDrawLevel(8)
    classIcon:SetDimensions(CLASS_ICON_SIZE, CLASS_ICON_SIZE)
    classIcon:SetHidden(true)
    layout.info = { control = info, name = nameLabel, rank = rankLabel, classIcon = classIcon, iconSpace = 0 }
    local xp = createBar(layout.detailsParent, "Experience", XP_HEIGHT)
    xp.leadingSpace = STRIP_LABEL_SPACE
    xp.caption = label(xp.control, RIGHT, xp.control, LEFT, -LABEL_GAP, 0, "Caption")
    xp.border = createOutline(xp, "Border", 1, BORDER_COLOR, 4)
    xp.border.control:SetAlpha(0.9)
    layout.experience = xp
    layout.filledBars = { layout.health, layout.first, layout.second, layout.shield, layout.mount, xp }
    return layout
end

local function updateBar(bar, shown, value, maximum, fillColor, trackColor)
    bar.control:SetHidden(not shown)
    local fraction = 0
    if shown then
        if maximum > 0 then fraction = math.max(0, math.min(1, value / maximum)) end
        hud.SetColor(bar.track, trackColor or TRACK_COLOR)
        hud.SetColor(bar.fill, fillColor)
        local bodyEnd = fraction
        if bar.material == "softBevel" then
            -- Keep some body visible on fills narrower than the rounded tip.
            local capFraction = math.min(bar.height / (3 * bar.width), fraction / 2)
            bodyEnd = fraction - capFraction
            if bodyEnd > 0 and bodyEnd ~= bar.fill.last then
                bar.fill.control:SetTextureCoords(0, bodyEnd, 0, 1)
            end
            hud.SetColor(bar.fillCap, fillColor)
            setRange(bar, bar.fillCap, bodyEnd, fraction)
        end
        setRange(bar, bar.fill, 0, bodyEnd)
    end
    return fraction
end

local function updateBarAppearance(bar, material, trackOpacity, fillOpacity)
    if bar.material ~= material then
        local texture = materialTextures[material]
        bar.track.control:SetTexture(texture)
        bar.fill.control:SetTexture(texture)
        if material == "softBevel" then
            if not bar.fillCap then
                bar.fillCap = createSurface(bar.control, "FillCap", 1)
                bar.fillCap.control:SetTexture(SOFT_BEVEL_CAP_TEXTURE)
                bar.fillCap.control:SetHidden(true)
            end
            bar.fillCap.control:SetAlpha(fillOpacity / 100)
            bar.fill.last = nil
        elseif bar.fillCap then
            setRange(bar, bar.fillCap, 0, 0)
            bar.fill.control:SetTextureCoords(0, 1, 0, 1)
        end
        bar.material = material
    end
    if bar.trackOpacity ~= trackOpacity then
        bar.track.control:SetAlpha(trackOpacity / 100)
        bar.trackOpacity = trackOpacity
    end
    if bar.fillOpacity ~= fillOpacity then
        bar.fill.control:SetAlpha(fillOpacity / 100)
        if bar.fillCap then bar.fillCap.control:SetAlpha(fillOpacity / 100) end
        bar.fillOpacity = fillOpacity
    end
end

local function resizeTargetBar(bar, width, height)
    bar.width, bar.height = width, height
    bar.control:SetDimensions(width, height)
    bar.track.control:SetDimensions(width, height)
    resizeOutline(bar.border, width, height)
    resizeOutline(bar.eliteBorder, width, height)
    resizeOutline(bar.bossBorder, width, height)

    local name, percent = bar.nameLabel.control, bar.percentLabel.control
    local textHeight = math.ceil(math.max(name:GetFontHeight(), percent:GetFontHeight())) + 2
    local showAbove = height < math.max(TARGET_MIN_INLINE_HEIGHT, textHeight)
    local labelSpace = showAbove and (textHeight + TARGET_BOSS_OUTSET) or 0
    local padding = 2 * TARGET_BOSS_OUTSET
    hud.SetWindowDimensions(bar.window, width + padding, height + padding + labelSpace)
    bar.control:ClearAnchors()
    bar.control:SetAnchor(CENTER, bar.window, CENTER, 0, labelSpace / 2)
    name:ClearAnchors()
    percent:ClearAnchors()
    if showAbove then
        name:SetAnchor(BOTTOMLEFT, bar.control, TOPLEFT, LABEL_PADDING, -TARGET_BOSS_OUTSET)
        percent:SetAnchor(BOTTOMRIGHT, bar.control, TOPRIGHT, -LABEL_PADDING, -TARGET_BOSS_OUTSET)
    else
        name:SetAnchor(LEFT, bar.control, LEFT, LABEL_PADDING, 0)
        percent:SetAnchor(RIGHT, bar.control, RIGHT, -LABEL_PADDING, 0)
    end
end

local function createTargetBar(width, height)
    local padding = 2 * TARGET_BOSS_OUTSET
    local window = hud.CreateWindow("LFPlayerFramesTarget", "LFPlayerFrames (Target)", CENTER, 0, TARGET_Y,
        width + padding, height + padding, false)
    local bar = createBar(window, "Health", height, width)
    bar.window = window
    bar.nameLabel, bar.percentLabel = createLabelPair(bar.control, "Name", "Percent")
    bar.nameLabel.control:SetMaxLineCount(1)
    -- Draw the borders outside the bar so even a one-unit fill stays visible.
    bar.border = createOutline(bar, "Border", 1, BORDER_COLOR, 4, 1)
    bar.eliteBorder = createOutline(bar, "EliteBorder", 1, TARGET_BORDER_COLOR, 5, 1)
    bar.bossBorder = createOutline(bar, "BossBorder", 1, TARGET_BOSS_BORDER_COLOR, 5, TARGET_BOSS_OUTSET)
    resizeTargetBar(bar, width, height)
    addDamageHighlight(bar)
    return bar
end

function bars.ClearTargetDamageHighlight()
    if targetBar then targetBar.damage.timeline:Stop() end
end

function bars.RenderTarget(state, settings, editing)
    local enabled = settings.targetFrame ~= "curved"
    if not enabled and not targetBar then return end
    local width, height = settings.targetFrameWidth, settings.targetFrameHeight
    if not targetBar then targetBar = createTargetBar(width, height) end
    local bar = targetBar
    local enabledChanged = bar.window.lfEnabled ~= enabled
    hud.SetWindowEnabled(bar.window, enabled)
    local resized = false
    if enabled then
        resized = bar.width ~= width or bar.height ~= height
        if resized then resizeTargetBar(bar, width, height) end
        local material = hud.ResolveArcMaterial(settings.targetBarMaterial, "matte")
        updateBarAppearance(bar, material, settings.trackOpacity, settings.fillOpacity)
    end
    local target = state.targetHealth
    local shown = enabled and (editing or (state.showHorizontalTarget and target.exists and target.name ~= nil))
    local value, maximum = target.value, target.maximum
    local name, caption, difficulty, reaction = target.name, target.caption, target.difficulty, target.reaction
    if editing then
        name, caption, difficulty, reaction = "Target Preview", nil, MONSTER_DIFFICULTY_DEADLY, UNIT_REACTION_HOSTILE
        value, maximum = 64000, 100000
    elseif caption then
        name, value, maximum = name .. "  ·  " .. caption, 0, 0
    end
    updateBar(bar, shown, value, maximum, targetFillColors[reaction] or neutralTarget)
    local healthText = shown and maximum > 0 and hud.FormatPercent(math.min(value, maximum), maximum) or nil
    local playerInfo = editing and state.targetPreviewInfo or target.playerInfo
    if shown and playerInfo then
        local class = settings.showTargetClass and playerInfo.class or ""
        local alliance = settings.showTargetAlliance and playerInfo.alliance or ""
        local icons = class .. alliance
        if icons ~= "" then name = icons .. " " .. name end
        if settings.showTargetLevel and playerInfo.rank then
            healthText = healthText and playerInfo.rank .. " " .. healthText or playerInfo.rank
        end
    end
    updateLabelPair(bar.nameLabel, bar.percentLabel, bar.width, shown and name or nil, healthText)
    bar.eliteBorder.control:SetHidden(not (difficulty and difficulty > MONSTER_DIFFICULTY_EASY))
    bar.bossBorder.control:SetHidden(difficulty ~= MONSTER_DIFFICULTY_DEADLY)
    local beforeDamage = target.beforeDamage
    hud.UpdateDamageHighlight(bar.damage, target, shown and maximum > 0 and not editing,
        beforeDamage and beforeDamage > value and beforeDamage)
    if editing then
        if enabledChanged then
            HUD_MANAGER:RebuildAllElements()
        elseif resized then
            HUD_EDITOR_KEYBOARD:RefreshAllElements()
        end
    end
end

local function updatePlayerBar(bar, pool, shown, settings, fillColor, trackColor)
    local fraction = updateBar(bar, shown, pool.value, pool.maximum, fillColor or hud.customResourceColors[pool.type], trackColor)
    local threshold, low = hud.GetThreshold(settings[hud.resourceThresholdSettings[pool.type]],
        shown, pool.value, pool.maximum)
    updateMarker(bar, bar.threshold, settings.showThresholdMarkers and threshold or nil,
        low and colors.low or colors.threshold)
    bar.outline.control:SetHidden(not (settings.tintLow and low))
    local mode, compact = settings.customReadout, settings.compactValues
    local showNumber = shown and (mode == "number" or mode == "both")
    local showPercent = shown and (mode == "percent" or mode == "both")
    local color = low and LOW_READOUT_COLOR or colors.readout
    if settings.customReadoutLayout == "split" then
        local value = showNumber and (hud.FormatValue(pool.value, compact) .. " / " .. hud.FormatValue(pool.maximum, compact))
            or nil
        local percent = showPercent and hud.FormatPercent(pool.value, pool.maximum) or nil
        hud.UpdateLabel(bar.readout, nil)
        hud.SetColor(bar.valueLabel, color)
        hud.SetColor(bar.percentLabel, color)
        updateLabelPair(bar.valueLabel, bar.percentLabel, bar.width, value, percent)
    else
        updateLabelPair(bar.valueLabel, bar.percentLabel, bar.width, nil, nil)
        hud.SetColor(bar.readout, color)
        hud.UpdateLabel(bar.readout, hud.FormatReadout(pool.value, pool.maximum, showNumber, showPercent, compact))
    end
    return fraction
end

local function updateHealth(layout, state, settings, editing)
    local bar, pool = layout.health, state.health
    local shown = editing or state.showHealth
    local fraction = updatePlayerBar(bar, pool, shown, settings, state.defile and colors.defile or nil,
        state.noHealing and colors.noHealing or nil)
    local trauma = pool.maximum > 0 and math.min(fraction, state.trauma / pool.maximum) or 0
    setRange(bar, bar.trauma, fraction - trauma, fraction)
    hud.UpdateDamageHighlight(bar.damage, pool, state.showHealth and not editing, state.healthBeforeDamage)
    hud.UpdateHealingSymbols(bar, shown and settings.showHealingSymbols, state.defile, state.noHealing)

    local shield = layout.shield
    local shieldAmount = editing and not state.showShield and math.floor(pool.maximum / 3) or state.shield
    local showShield = editing or state.showShield
    updateBar(shield, showShield, shieldAmount, pool.maximum, colors.shield)
    hud.UpdateLabel(shield.readout, showShield and hud.FormatReadout(shieldAmount, pool.maximum,
        settings.showValue, settings.showPercent, settings.compactValues) or nil)
end

local function updateResource(bar, pool, shown, state, settings)
    updatePlayerBar(bar, pool, shown, settings)
    local cost = pool.type == staminaType and state.dodgeCost
    local fraction = shown and cost and pool.maximum > 0 and math.min(1, cost / pool.maximum) or nil
    updateMarker(bar, bar.dodge, fraction, fraction and pool.value >= cost and colors.affordable or colors.low)
end

local function updateMount(bar, anchor, state, settings, editing)
    if bar.anchor ~= anchor then
        bar.control:ClearAnchors()
        bar.control:SetAnchor(TOP, anchor.control, BOTTOM, (bar.leadingSpace or 0) / 2, 4)
        bar.anchor = anchor
    end
    local shown = editing or state.showMount
    local value, maximum = state.mount.value, state.mount.maximum
    if editing and not state.showMount then value, maximum = 75, 100 end
    local threshold, low = hud.GetThreshold(settings.mountThreshold, shown, value, maximum)
    updateBar(bar, shown, value, maximum, settings.tintLow and low and colors.low or colors.mount)
    updateMarker(bar, bar.threshold, settings.showThresholdMarkers and threshold or nil,
        low and colors.low or colors.threshold)
end

local function updateDetails(layout, name, state, settings, editing)
    local shown = editing or state.showHealth
    local progress, info = state.progression, layout.info
    local showInfo = shown and settings.showCharacterInfo and progress.rankText ~= nil
    info.control:SetHidden(not showInfo)
    if showInfo then
        local anchor, gap = layout.health.control, 4
        local shieldText = layout.shield.readout.labelText and layout.shield.readout.control
            or layout.health.healingSymbolText and layout.health.healingSymbols
        if shieldText or editing or state.showShield then anchor = layout.shield.control end
        if shieldText then gap = gap + 1 + shieldText:GetTextHeight() end
        if info.anchor ~= anchor or info.gap ~= gap then
            info.control:ClearAnchors()
            info.control:SetAnchor(BOTTOM, anchor, TOP, 0, -gap)
            info.anchor, info.gap = anchor, gap
        end
        if info.iconPath ~= progress.classIcon then
            info.iconPath = progress.classIcon
            info.iconSpace = info.iconPath and CLASS_ICON_SIZE + LABEL_GAP or 0
            if info.iconPath then
                local textureName = info.iconPath:lower():match("[^/]+$")
                local offset = classIconOffsets[textureName] or -2
                info.classIcon:SetTexture(info.iconPath)
                info.classIcon:ClearAnchors()
                info.classIcon:SetAnchor(LEFT, info.control, LEFT, LABEL_PADDING, offset)
            end
            info.classIcon:SetHidden(not info.iconPath)
            info.name.control:ClearAnchors()
            info.name.control:SetAnchor(LEFT, info.control, LEFT, LABEL_PADDING + info.iconSpace, 0)
        end
        updateLabelPair(info.name, info.rank, layout.width - info.iconSpace, progress.name, progress.rankText)
    end

    local xp = layout.experience
    local showXP = shown and settings.showExperienceBar and progress.maximum > 0
    if showXP then
        local gap = name ~= "separate" and (editing or state.showMount) and MOUNT_HEIGHT + 12 or 5
        local y = layout.bottomY + gap
        if xp.y ~= y then
            xp.control:ClearAnchors()
            xp.control:SetAnchor(TOP, layout.detailsParent, CENTER, xp.leadingSpace / 2, y)
            xp.y = y
        end
    end
    updateBar(xp, showXP, progress.experience, progress.maximum, progress.experienceColor or LEVEL_XP_COLOR)
    hud.UpdateLabel(xp.caption, showXP and progress.experienceText or nil)
end

function bars.ResolveMaterial(key)
    return materialTextures[key] and key or "satin"
end

function bars.IsKnownMaterial(key)
    -- A saved LuiMedia choice is still valid while the library is disabled.
    for _, preset in ipairs(materialPresets) do
        if preset.key == key then return true end
    end
    return false
end

function bars.GetMaterialChoices(includeMedia)
    local names, keys = {}, {}
    for _, preset in ipairs(materialPresets) do
        if preset.texture or (includeMedia and materialTextures[preset.key]) then
            names[#names + 1] = preset.name
            keys[#keys + 1] = preset.key
        end
    end
    return names, keys
end

local function updateAppearance(layout, settings)
    local material = bars.ResolveMaterial(settings.customBarMaterial)
    local trackOpacity, fillOpacity = settings.trackOpacity, settings.fillOpacity
    if layout.material ~= material or layout.trackOpacity ~= trackOpacity or layout.fillOpacity ~= fillOpacity then
        for _, bar in ipairs(layout.filledBars) do
            updateBarAppearance(bar, material, trackOpacity, fillOpacity)
        end
        layout.material, layout.trackOpacity = material, trackOpacity
    end
    if layout.fillOpacity ~= fillOpacity then
        layout.health.trauma.control:SetAlpha(fillOpacity / 100)
        layout.fillOpacity = fillOpacity
    end
end

local function updateDimensions(layout, name, settings)
    local width, height = settings.customBarWidth, settings.customBarHeight
    local scale = settings.customScale / 100
    local gap = name == "row" and settings.customBarGap or 0
    local sizeChanged = layout.width ~= width or layout.height ~= height
    local scaleChanged = layout.scale ~= scale
    local gapChanged = layout.gap ~= gap
    local header = settings.showCharacterInfo and INFO_PADDING or 0
    local footer = settings.showExperienceBar and XP_PADDING or 0
    local detailsChanged = layout.header ~= header or layout.footer ~= footer
    if not (sizeChanged or scaleChanged or gapChanged or detailsChanged) then return end

    if sizeChanged then
        for _, bar in ipairs(layout.filledBars) do
            bar.width = width - (bar.leadingSpace or 0)
            if bar.outline then
                bar.height = height
                bar.threshold.control:SetHeight(height)
                resizeOutline(bar.outline, bar.width, height)
            end
            if bar.border then resizeOutline(bar.border, bar.width, bar.height) end
            bar.control:SetDimensions(bar.width, bar.height)
            bar.track.control:SetDimensions(bar.width, bar.height)
        end
        layout.info.control:SetWidth(width)
    end
    if scaleChanged then
        for _, window in ipairs(layout.windows) do window:SetScale(scale) end
    end
    local geometry = groupedLayouts[name]
    if sizeChanged or gapChanged or detailsChanged then
        local window = layout.detailsParent
        local offset = (header - footer) / 2
        local frameHeight = windowHeight(height, geometry)
        local healthY, bottomRow = offset, offset
        if geometry then
            healthY = offset + geometry.healthRow * height
            bottomRow = offset + geometry.secondRow * height
            local distance = width * geometry.offsetInBars + gap
            layout.first.control:ClearAnchors()
            layout.first.control:SetAnchor(CENTER, window, CENTER, -distance, offset + geometry.firstRow * height)
            layout.second.control:ClearAnchors()
            layout.second.control:SetAnchor(CENTER, window, CENTER, distance, bottomRow)
            hud.SetWindowDimensions(window, width * geometry.widthInBars + 2 * gap, frameHeight + header + footer)
        else
            hud.SetWindowDimensions(window, width, frameHeight + header + footer)
            hud.SetWindowDimensions(layout.windows[1], width, frameHeight)
            hud.SetWindowDimensions(layout.windows[3], width, frameHeight)
        end
        layout.health.control:ClearAnchors()
        layout.health.control:SetAnchor(CENTER, window, CENTER, 0, healthY)
        layout.bottomY = bottomRow + height / 2
    end
    if name == "separate" and (sizeChanged or scaleChanged) then
        local distance = (width + bars.DEFAULT_GAP) * scale
        layout.windows[1]:SetLFDefaultOffsets(-distance, DEFAULT_Y)
        layout.windows[3]:SetLFDefaultOffsets(distance, DEFAULT_Y)
    end
    layout.width, layout.height, layout.scale, layout.gap = width, height, scale, gap
    layout.header, layout.footer = header, footer
    return true
end

function bars.Initialize(powerTypes)
    staminaType = powerTypes.stamina
    local media = LuiMedia and LuiMedia.GetStatusbarTextures and LuiMedia.GetStatusbarTextures() or {}
    for _, preset in ipairs(materialPresets) do
        materialTextures[preset.key] = preset.texture or media[preset.mediaKey]
    end
end

function bars.ClearDamageHighlight()
    if activeLayout then activeLayout.health.damage.timeline:Stop() end
end

function bars.Render(state, settings, editing)
    local name = state.showCustom and settings.customLayout or nil
    if name and not layouts[name] then layouts[name] = createLayout(name) end
    local layout = name and layouts[name] or nil
    local changingLayout = activeLayout ~= layout
    if changingLayout and activeLayout then
        bars.ClearDamageHighlight()
        for _, window in ipairs(activeLayout.windows) do hud.SetWindowEnabled(window, false) end
    end
    activeLayout = layout
    local resizing
    if layout then
        resizing = updateDimensions(layout, name, settings)
        updateAppearance(layout, settings)
        updateHealth(layout, state, settings, editing)
        local first, second = state.primary, state.secondary
        if name == "separate" or name == "row" then first, second = state.magicka, state.stamina end
        local showPlayer = editing or state.showPlayer
        updateResource(layout.first, first, showPlayer, state, settings)
        updateResource(layout.second, second, showPlayer, state, settings)
        local mountAnchor = name == "pyramid" and first.type == staminaType and layout.first or layout.second
        updateMount(layout.mount, mountAnchor, state, settings, editing)
        updateDetails(layout, name, state, settings, editing)
        if changingLayout then
            for _, window in ipairs(layout.windows) do hud.SetWindowEnabled(window, true) end
        end
    end
    if editing then
        if changingLayout then
            HUD_MANAGER:RebuildAllElements()
        elseif resizing then
            HUD_EDITOR_KEYBOARD:RefreshAllElements()
        end
    end
end
