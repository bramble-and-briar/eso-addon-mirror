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

local hud = {}
LFGroupFramesHUD = hud

local DEFAULT_X, DEFAULT_Y = 28, 100
local PET_GAP, COMPANION_INDENT = 8, 10
local PADDING, ICON_GAP, MIN_NAME_WIDTH = 4, 3, 24
local BUFF_GAP, BUFF_BORDER, MAX_BUFF_SIZE = 2, 2, 24
local BUFF_UPDATE = "LFGroupFramesBuffTimers"
local PREVIEW_BUFF_GAP = 1
local CLASS_ICON_PADDING = 2
local LEADER_ICON = "/esoui/art/unitframes/groupicon_leader.dds"
local WARDEN_KEYBOARD_ICON = "/esoui/art/icons/class/class_warden.dds"
local HEALING_BLOCKED_TEXTURE = "/LFGroupFrames/art/healing-blocked.dds"
local HEALING_BLOCKED_CAP_U = 24 / 512
local SOFT_BEVEL_CAP_TEXTURE = "/LFGroupFrames/art/soft-bevel-cap.dds"
local reducedHealingColor = { 0.62, 0.34, 0.83 }
local palettes = {
    light = {
        [LFG_ROLE_TANK] = { 0.26, 0.72, 0.38 },
        [LFG_ROLE_HEAL] = { 0.25, 0.55, 0.88 },
        [LFG_ROLE_DPS] = { 0.78, 0.27, 0.29 },
        unassigned = { 0.50, 0.53, 0.58 },
        follower = { 0.86, 0.68, 0.24 },
    },
    deep = {
        [LFG_ROLE_TANK] = { 0.12, 0.50, 0.07 },
        [LFG_ROLE_HEAL] = { 0.06, 0.27, 0.67 },
        [LFG_ROLE_DPS] = { 0.72, 0.12, 0.07 },
        unassigned = { 0.38, 0.40, 0.45 },
        follower = { 0.76, 0.54, 0.10 },
    },
}
local materialPresets = {
    { key = "matte", name = "Matte", texture = "/LFGroupFrames/art/matte-bar.dds" },
    { key = "satin", name = "Satin", texture = "/LFGroupFrames/art/straight-bar.dds" },
    { key = "softBevel", name = "Soft Bevel", texture = "/LFGroupFrames/art/soft-bevel-bar.dds" },
    { key = "minimalistic", name = "Minimalistic (LUIE)", mediaKey = "Minimalistic" },
    { key = "innerShadow", name = "Inner Shadow", mediaKey = "Inner Shadow" },
}
-- Match the apparent size of UI Regular while leaving room for taller strokes.
local fontPresets = {
    { name = "Default (UI Bold)", face = "$(BOLD_FONT)" },
    { name = "UI Regular", face = "$(MEDIUM_FONT)" },
    { name = "Gamepad Light", face = "$(GAMEPAD_LIGHT_FONT)", sizeScale = 19 / 16 },
    { name = "Gamepad Regular", face = "$(GAMEPAD_MEDIUM_FONT)", sizeScale = 18 / 16 },
    { name = "Gamepad Bold", face = "$(GAMEPAD_BOLD_FONT)", sizeScale = 18 / 16 },
    { name = "Antique", face = "$(ANTIQUE_FONT)", sizeScale = 18 / 16 },
    { name = "Handwritten", face = "$(HANDWRITTEN_FONT)" },
    { name = "Stone Tablet", face = "$(STONE_TABLET_FONT)", sizeScale = 14 / 16 },
}
local materialTextures = {}
local rows = {}
local activeBuffs = {}
local updatingBuffs = false
local windowShown = false
local window, fragment, editor
local hasRows = false

local function createTexture(parent, layer, level)
    local texture = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    texture:SetMouseEnabled(false)
    texture:SetDrawLayer(layer)
    texture:SetDrawLevel(level)
    return texture
end

local function createHealingBlocked(parent)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    control:SetMouseEnabled(false)
    control:SetAnchorFill(parent)

    local left = createTexture(control, DL_BACKGROUND, 3)
    local middle = createTexture(control, DL_BACKGROUND, 3)
    local right = createTexture(control, DL_BACKGROUND, 3)
    left:SetAnchor(LEFT, control, LEFT, 1, 0)
    middle:SetAnchor(CENTER, control, CENTER)
    right:SetAnchor(RIGHT, control, RIGHT, -1, 0)
    left:SetTexture(HEALING_BLOCKED_TEXTURE)
    middle:SetTexture(HEALING_BLOCKED_TEXTURE)
    right:SetTexture(HEALING_BLOCKED_TEXTURE)
    left:SetTextureCoords(0, HEALING_BLOCKED_CAP_U, 0, 1)
    middle:SetTextureCoords(HEALING_BLOCKED_CAP_U, 1 - HEALING_BLOCKED_CAP_U, 0, 1)
    right:SetTextureCoords(1 - HEALING_BLOCKED_CAP_U, 1, 0, 1)
    return { control = control, left = left, middle = middle, right = right }
end

local function createLabel(parent)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_CONTROLS)
    label:SetDrawLevel(1)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return label
end

local function createBuffIcon(parent)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    control:SetMouseEnabled(false)
    control:SetCenterColor(0.06, 0.08, 0.07, 1)
    control:SetEdgeColor(0, 0, 0, 0)
    local icon = createTexture(control, DL_CONTROLS, 0)
    icon:SetAnchor(CENTER, control, CENTER)
    local edges = {}
    -- Anchor each strip at its far end so the gap advances clockwise from top centre.
    for index, position in ipairs({
        { TOPRIGHT, TOPRIGHT, 0, true }, { BOTTOMRIGHT, BOTTOMRIGHT, -BUFF_BORDER, false },
        { BOTTOMLEFT, BOTTOMLEFT, 0, true }, { TOPLEFT, TOPLEFT, BUFF_BORDER, false },
        { TOPRIGHT, TOP, 0, true },
    }) do
        local strip = WINDOW_MANAGER:CreateControl(nil, control, CT_BACKDROP)
        strip:SetMouseEnabled(false)
        strip:SetDrawLayer(DL_CONTROLS)
        strip:SetDrawLevel(1)
        strip:SetAnchor(position[1], control, position[2], 0, position[3])
        strip:SetCenterColor(0.22, 1, 0.26, 1)
        strip:SetEdgeColor(0, 0, 0, 0)
        edges[index] = { control = strip, horizontal = position[4] }
    end
    return { control = control, icon = icon, edges = edges }
end

local function setBuffHidden(part, hidden)
    if part.hidden ~= hidden then
        part.hidden = hidden
        part.control:SetHidden(hidden)
    end
end

local function updateBuffIcon(badge, effect, now)
    local duration = effect.ending - effect.started
    local elapsed = math.max(0, now - effect.started)
    if effect.repeats then elapsed = elapsed % (duration + PREVIEW_BUFF_GAP) end
    setBuffHidden(badge, elapsed >= duration)
    if elapsed >= duration then return effect.repeats end

    if effect.icon ~= badge.texture then
        badge.icon:SetTexture(effect.icon)
        badge.texture = effect.icon
    end
    local spent = elapsed / duration * badge.perimeter
    for _, edge in ipairs(badge.edges) do
        local length = math.max(0, edge.length - spent)
        if length ~= edge.shownLength then
            edge.shownLength = length
            setBuffHidden(edge, length <= 0)
            if length > 0 then
                if edge.horizontal then edge.control:SetWidth(length) else edge.control:SetHeight(length) end
            end
        end
        spent = math.max(0, spent - edge.length)
    end
    return true
end

local function updateBuffTimers()
    local now = GetGameTimeSeconds()
    for badge, effect in pairs(activeBuffs) do
        if not updateBuffIcon(badge, effect, now) then activeBuffs[badge] = nil end
    end
    if not next(activeBuffs) then
        EVENT_MANAGER:UnregisterForUpdate(BUFF_UPDATE)
        updatingBuffs = false
    end
end

local function syncBuffTimer()
    local needed = windowShown and next(activeBuffs) ~= nil
    if needed == updatingBuffs then return end
    updatingBuffs = needed
    if needed then
        EVENT_MANAGER:RegisterForUpdate(BUFF_UPDATE, 40, updateBuffTimers)
    else
        EVENT_MANAGER:UnregisterForUpdate(BUFF_UPDATE)
    end
end

local function paintBuff(badge, effect, now)
    if effect then
        if not updateBuffIcon(badge, effect, now) then activeBuffs[badge] = nil end
    else
        setBuffHidden(badge, true)
    end
end

function hud.SetBuffs(row, buffs)
    local now = GetGameTimeSeconds()
    for key, badge in pairs(row.buffIcons) do
        local effect = buffs and buffs[key]
        activeBuffs[badge] = effect
        if windowShown then paintBuff(badge, effect, now) end
    end
    syncBuffTimer()
end

local function layoutBuffs(row, buffs, keys, size)
    if buffs then
        for index, key in ipairs(keys) do
            local badge = row.buffIcons[key]
            if not badge then
                badge = createBuffIcon(row.control)
                row.buffIcons[key] = badge
            end
            badge.control:ClearAnchors()
            badge.control:SetAnchor(LEFT, row.control, RIGHT, BUFF_GAP + (index - 1) * (size + BUFF_GAP), 0)
            badge.control:SetDimensions(size, size)
            badge.icon:SetDimensions(size - 2 * BUFF_BORDER, size - 2 * BUFF_BORDER)
            badge.perimeter = 4 * size - 4 * BUFF_BORDER
            for edgeIndex, edge in ipairs(badge.edges) do
                edge.shownLength = nil
                if edge.horizontal then
                    edge.length = (edgeIndex == 3) and size or size / 2
                    edge.control:SetHeight(BUFF_BORDER)
                else
                    edge.length = size - 2 * BUFF_BORDER
                    edge.control:SetWidth(BUFF_BORDER)
                end
            end
        end
    end
    hud.SetBuffs(row, buffs)
end

local function createRow()
    local control = WINDOW_MANAGER:CreateControl(nil, window, CT_CONTROL)
    control:SetMouseEnabled(false)

    local track = createTexture(control, DL_BACKGROUND, 0)
    track:SetAnchorFill(control)
    track:SetColor(0.10, 0.12, 0.15, 1)

    local fill = createTexture(control, DL_BACKGROUND, 1)
    fill:SetAnchor(LEFT, control, LEFT)

    local shield = createTexture(control, DL_BACKGROUND, 2)
    shield:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT)
    shield:SetColor(0.47, 0.79, 0.9, 1)

    local border = WINDOW_MANAGER:CreateControl(nil, control, CT_BACKDROP)
    border:SetMouseEnabled(false)
    border:SetAnchorFill(control)
    border:SetDrawLayer(DL_BACKGROUND)
    border:SetDrawLevel(5)
    border:SetCenterColor(0, 0, 0, 0)
    border:SetEdgeTexture(nil, 1, 1, 1, 0)
    border:SetEdgeColor(0, 0, 0, 1)

    local icon = createTexture(control, DL_CONTROLS, 0)

    local leader = createTexture(control, DL_CONTROLS, 1)
    leader:SetTexture(LEADER_ICON)

    local readout = createLabel(control)
    readout:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    readout:SetAnchor(RIGHT, control, RIGHT, -PADDING, 0)

    local name = createLabel(control)
    name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)

    local healingBlocked = createHealingBlocked(control)

    local trauma = createTexture(control, DL_BACKGROUND, 4)
    trauma:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 1)
    trauma:SetColor(1, 0.86, 0.28, 1)

    local fillCap = createTexture(control, DL_BACKGROUND, 1)
    fillCap:SetAnchor(LEFT, fill, RIGHT)
    fillCap:SetTexture(SOFT_BEVEL_CAP_TEXTURE)
    fillCap:SetHidden(true)

    local row = { control = control, track = track, fill = fill, fillCap = fillCap, shield = shield,
        icon = icon, leader = leader, readout = readout, name = name,
        healingBlocked = healingBlocked, trauma = trauma, buffIcons = {} }
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        local target = row.whisperTarget
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside and target and not hud.IsEditing()
            and IsUnitOnline(row.tag) and GetUnitName(row.tag) == target then
            StartChatInput("", CHAT_CHANNEL_WHISPER, target)
        end
    end)
    return row
end

local function setFill(texture, width, fraction)
    texture:SetHidden(fraction == 0)
    if fraction > 0 then
        texture:SetWidth(width * fraction)
        texture:SetTextureCoords(0, fraction, 0, 1)
    end
end

function hud.SetShield(row, value)
    row.shieldAmount = value or 0
    local fraction = 0
    if row.showShield and not row.status and row.maximum > 0 then
        fraction = math.max(0, math.min(1, row.shieldAmount / row.maximum))
    end
    setFill(row.shield, row.width, fraction)
end

function hud.SetReducedHealing(row, active)
    local color = active and reducedHealingColor or row.roleColor
    row.fill:SetColor(color[1], color[2], color[3], 1)
    if row.fillCapWidth then row.fillCap:SetColor(color[1], color[2], color[3], 1) end
end

function hud.SetHealingBlocked(row, active)
    row.healingBlocked.control:SetHidden(row.status ~= nil or not active)
end

function hud.SetTrauma(row, value)
    row.traumaAmount = value or 0
    local fraction = 0
    if not row.status and row.maximum > 0 then
        fraction = math.max(0, math.min(1, row.traumaAmount / row.maximum))
    end
    setFill(row.trauma, row.width, fraction)
end

function hud.SetHealth(row, value, maximum)
    row.health = value
    local fraction = 0
    local text = row.status
    if not text and maximum > 0 then
        fraction = math.max(0, math.min(1, value / maximum))
        text = ("%d%%"):format(math.floor(fraction * 100 + 0.5))
    end
    row.readout:SetHidden(not text)
    if text then row.readout:SetText(text) end
    if row.fillCapWidth then
        row.fillCap:SetHidden(fraction == 0)
        if fraction > 0 then
            -- Leave a body to anchor to even when the fill is narrower than the cap.
            local capWidth = math.min(row.fillCapWidth, row.width * fraction / 2)
            row.fillCap:SetWidth(capWidth)
            fraction = fraction - capWidth / row.width
        end
    end
    setFill(row.fill, row.width, fraction)
    if row.maximum ~= maximum then
        row.maximum = maximum
        if row.showShield and row.shieldAmount > 0 then
            hud.SetShield(row, row.shieldAmount)
        end
        if row.traumaAmount > 0 then hud.SetTrauma(row, row.traumaAmount) end
    end
end

function hud.ResolveMaterial(key)
    return materialTextures[key] and key or "matte"
end

function hud.GetMaterialChoices()
    local names, keys = {}, {}
    for _, preset in ipairs(materialPresets) do
        if materialTextures[preset.key] then
            names[#names + 1] = preset.name
            keys[#keys + 1] = preset.key
        end
    end
    return names, keys
end

function hud.ResolvePalette(key)
    return palettes[key] and key or "light"
end

function hud.GetFontChoices()
    local names, faces = {}, {}
    for index, font in ipairs(fontPresets) do
        names[index], faces[index] = font.name, font.face
    end
    return names, faces
end

local function findFontPreset(face)
    for _, font in ipairs(fontPresets) do
        if face == font.face then return font end
    end
    return fontPresets[1]
end

function hud.ResolveFont(face)
    return findFontPreset(face).face
end

function hud.FontDescriptor(face, size, maxSize)
    local font = findFontPreset(face)
    local scaledSize = size * (font.sizeScale or 1)
    local fittedSize = math.floor(math.min(scaledSize + 0.5, maxSize))
    return ("%s|%d|outline"):format(font.face, fittedSize)
end

local function saturatedColors(palette, saturation)
    if saturation == 1 then return palette end
    local colors = {}
    for role, color in pairs(palette) do
        local r, g, b = color[1], color[2], color[3]
        local gray = 0.2126 * r + 0.7152 * g + 0.0722 * b
        local function adjust(channel)
            return math.max(0, math.min(1, gray + (channel - gray) * saturation))
        end
        colors[role] = { adjust(r), adjust(g), adjust(b) }
    end
    return colors
end

local function styleBar(row, entry, style)
    if row.texture ~= style.texture then
        row.track:SetTexture(style.texture)
        row.fill:SetTexture(style.texture)
        row.shield:SetTexture(style.texture)
        row.trauma:SetTexture(style.texture)
        row.texture = style.texture
    end
    row.roleColor = style.colors[entry.role] or style.colors.unassigned
    hud.SetReducedHealing(row, entry.reducedHealing)
    if row.fillCapWidth then row.fillCap:SetAlpha(style.fillAlpha) end
    row.fill:SetAlpha(style.fillAlpha)
    row.track:SetAlpha(style.trackAlpha)
end

function hud.SetInRange(row, inRange)
    row.control:SetAlpha(inRange and 1 or 0.42)
end

local function drawRow(row, entry, y, style)
    local width, height, font = style.width, style.height, style.font
    local indent = entry.companion and COMPANION_INDENT or 0
    row.width = width - indent
    row.status = entry.status
    row.tag = entry.tag
    row.whisperTarget = style.canWhisper and entry.whisperTarget or nil
    row.control:SetMouseEnabled(row.whisperTarget ~= nil)
    row.showShield = style.showShields ~= "off"
    row.shieldAmount = 0
    row.traumaAmount = 0
    row.control:ClearAnchors()
    row.control:SetAnchor(TOPLEFT, window, TOPLEFT, indent, y)
    row.control:SetDimensions(row.width, height)
    row.tracksRange = entry.outOfRange ~= nil and not entry.companion
    hud.SetInRange(row, not entry.outOfRange)

    local classIconSize = math.min(20, height - 2)
    -- The visible art in the keyboard Warden texture sits lower than the other icons.
    local classIconOffset = entry.icon == WARDEN_KEYBOARD_ICON and -2.5 or -1
    row.icon:ClearAnchors()
    row.icon:SetAnchor(LEFT, row.control, LEFT, CLASS_ICON_PADDING, classIconOffset)
    row.icon:SetDimensions(classIconSize, classIconSize)
    if entry.icon then row.icon:SetTexture(entry.icon) end
    row.icon:SetHidden(not entry.icon)
    local left = entry.icon and CLASS_ICON_PADDING + classIconSize + ICON_GAP or PADDING

    -- Reserve room for up to 100% so the name doesn't shift as health changes.
    local leaderSize = math.min(18, height - 4)
    local leaderWidth = entry.leader and leaderSize + ICON_GAP or 0
    row.readout:SetFont(font)
    local readoutText = entry.status or "100%"
    local readoutWidth = math.ceil(row.readout:GetStringWidth(readoutText) / GetUIGlobalScale()) + 2
    if entry.status then
        readoutWidth = math.min(readoutWidth, row.width - left - PADDING - leaderWidth - ICON_GAP - MIN_NAME_WIDTH)
    end
    row.readout:SetDimensions(readoutWidth, height)

    local right = PADDING + readoutWidth + ICON_GAP
    row.leader:ClearAnchors()
    row.leader:SetAnchor(RIGHT, row.control, RIGHT, -right, 0)
    row.leader:SetDimensions(leaderSize, leaderSize)
    row.leader:SetHidden(not entry.leader)

    row.name:ClearAnchors()
    row.name:SetAnchor(LEFT, row.control, LEFT, left, 0)
    row.name:SetFont(font)
    row.name:SetDimensions(math.max(1, row.width - left - right - leaderWidth), height)
    row.name:SetText(entry.name)

    row.fill:SetHeight(height)
    row.fillCapWidth = style.roundedFill and height / 3 or nil
    if row.fillCapWidth then
        row.fillCap:SetHeight(height)
    else
        row.fillCap:SetHidden(true)
    end
    row.shield:SetHeight(style.showShields == "thin" and height / 4 or height)
    row.trauma:SetHeight(math.floor(height / 4))
    -- Inset the plate inside the row border and keep the riveted ends proportional to its height.
    local plateHeight = height - 2
    local capWidth = math.floor(plateHeight / 2)
    row.healingBlocked.left:SetDimensions(capWidth, plateHeight)
    row.healingBlocked.middle:SetDimensions(row.width - 2 - 2 * capWidth, plateHeight)
    row.healingBlocked.right:SetDimensions(capWidth, plateHeight)
    styleBar(row, entry, style)
    hud.SetHealth(row, entry.health, entry.maximum)
    hud.SetShield(row, entry.shield)
    hud.SetTrauma(row, entry.trauma)
    hud.SetHealingBlocked(row, entry.noHealing)
    layoutBuffs(row, entry.buffs, style.buffKeys, style.buffSize)
    row.control:SetHidden(false)
end

function hud.Draw(entries, settings, buffKeys)
    local width, height = settings.width, settings.height
    local material = hud.ResolveMaterial(settings.material)
    local style = {
        width = width, height = height,
        font = hud.FontDescriptor(settings.font, math.min(16, height - 4), height - 2),
        colors = saturatedColors(palettes[hud.ResolvePalette(settings.palette)], settings.saturation / 100),
        texture = materialTextures[material], roundedFill = material == "softBevel",
        trackAlpha = settings.trackOpacity / 100, fillAlpha = settings.fillOpacity / 100,
        showShields = settings.showShields,
        buffKeys = buffKeys, buffSize = math.min(height - 2, MAX_BUFF_SIZE),
        canWhisper = not hud.IsEditing() and IsChatSystemAvailableForCurrentPlatform(),
    }
    local unitRows = {}
    local y = 0
    for index, entry in ipairs(entries) do
        if entry.pet and index > 1 and not entries[index - 1].pet then y = y + PET_GAP end
        if not rows[index] then rows[index] = createRow() end
        local row = rows[index]
        drawRow(row, entry, y, style)
        if entry.tag then unitRows[entry.tag] = row end
        y = y + height
    end
    for index = #entries + 1, #rows do
        local row = rows[index]
        hud.SetBuffs(row, nil)
        row.whisperTarget = nil
        row.control:SetMouseEnabled(false)
        row.control:SetHidden(true)
    end

    local frameWidth = width + #buffKeys * (style.buffSize + BUFF_GAP)
    local frameHeight = math.max(height, y)
    if window:GetWidth() ~= frameWidth or window:GetHeight() ~= frameHeight then
        window:SetDimensions(frameWidth, frameHeight)
        window.hudElementRef:SetDimensions(frameWidth, frameHeight)
        if hud.IsEditing() then HUD_EDITOR_KEYBOARD:RefreshAllElements() end
    end
    local visible = #entries > 0
    if visible ~= hasRows then
        hasRows = visible
        fragment:Refresh()
    end
    return unitRows
end

function hud.IsEditing()
    return editor:IsShowing()
end

function hud.Initialize(width, height, onEditorChanged)
    local media = LuiMedia and LuiMedia.GetStatusbarTextures and LuiMedia.GetStatusbarTextures() or {}
    for _, preset in ipairs(materialPresets) do
        materialTextures[preset.key] = preset.texture or media[preset.mediaKey]
    end

    window = WINDOW_MANAGER:CreateTopLevelWindow("LFGroupFramesWindow")
    local defaultAnchor = ZO_Anchor:New(TOPLEFT, GuiRoot, TOPLEFT, DEFAULT_X, DEFAULT_Y)
    defaultAnchor:Set(window)
    window:SetDimensions(width, height)
    window:SetClampedToScreen(true)
    window:SetMouseEnabled(false)
    window:SetHidden(true)

    window:SetHandler("OnEffectivelyHidden", function()
        windowShown = false
        syncBuffTimer()
    end)
    window:SetHandler("OnEffectivelyShown", function()
        windowShown = true
        local now = GetGameTimeSeconds()
        for _, row in ipairs(rows) do
            for _, badge in pairs(row.buffIcons) do paintBuff(badge, activeBuffs[badge], now) end
        end
        syncBuffTimer()
    end)

    local reference = WINDOW_MANAGER:CreateControl(nil, window, CT_CONTROL)
    reference:SetAnchor(TOPLEFT, window, TOPLEFT)
    reference:SetDimensions(width, height)
    window.hudElementRef = reference

    local config = { defaultAnchor = defaultAnchor }
    local keyboard = HUD_MANAGER:RegisterKeyboardElement(window, "LFGroupFrames", config)
    local gamepad = HUD_MANAGER:RegisterGamepadElement(window, "LFGroupFrames", config)
    local function restorePosition()
        local element = IsInGamepadPreferredMode() and gamepad or keyboard
        element:RevertOffsetModifications()
    end
    if HUD_MANAGER:GetSavedProfile(1) then
        restorePosition()
    else
        HUD_MANAGER:RegisterCallback("SavedVarsReady", restorePosition)
    end

    editor = HUD_EDITOR_SCENE_KEYBOARD
    fragment = ZO_SimpleSceneFragment:New(window)
    fragment:SetConditional(function() return hasRows end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    LOOT_SCENE:AddFragment(fragment)
    SIEGE_BAR_SCENE:AddFragment(fragment)
    SIEGE_BAR_UI_SCENE:AddFragment(fragment)
    HOUSING_EDITOR_HUD_SCENE:AddFragment(fragment)
    HOUSING_EDITOR_HUD_UI_SCENE:AddFragment(fragment)
    BATTLEGROUND_SCOREBOARD_IN_GAME_SCENE:AddFragment(fragment)
    BATTLEGROUND_SCOREBOARD_IN_GAME_UI_SCENE:AddFragment(fragment)
    BATTLEGROUND_SCOREBOARD_END_OF_GAME_SCENE:AddFragment(fragment)
    editor:AddFragment(fragment)
    editor:RegisterCallback("StateChange", onEditorChanged)
end
