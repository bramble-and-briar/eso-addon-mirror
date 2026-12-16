--[[
Copyright (C) 2026 flyingparchment

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
--]]

local hud = {}
LFInfoBar.hud = hud

local DEFAULT_X, DEFAULT_Y = -32, 36
local PADDING = 8
local BLOCK_GAP = 8
local WEAPON_ICON_GAP = 2
local ICON_SIZE = 20
local ICON_GAP = 3
local ROW_GAP = 2

local function makeBlock(parent, meter)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    control:SetHidden(true)
    local icon
    if meter.icon then
        icon = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
        icon:SetDrawLayer(DL_CONTROLS)
        icon:SetAnchor(LEFT, control, LEFT, 0, 0)
    end
    local label = WINDOW_MANAGER:CreateControl(nil, control, CT_LABEL)
    label:SetHorizontalAlignment(icon and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return {
        control = control,
        icon = icon,
        label = label,
        spec = meter,
    }
end

local function registerHudElement(window, settings)
    local keyboardElement = HUD_MANAGER:RegisterKeyboardElement(window, "LFInfoBar")
    local gamepadElement = HUD_MANAGER:RegisterGamepadElement(window, "LFInfoBar")

    local function restorePosition()
        -- Older versions stored absolute offsets from the same top-right anchor.
        local x = tonumber(settings.x) or DEFAULT_X
        local y = tonumber(settings.y) or DEFAULT_Y
        if x ~= DEFAULT_X or y ~= DEFAULT_Y then
            for _, element in ipairs({ keyboardElement, gamepadElement }) do
                if HUD_MANAGER:GetSavedAnchorOffsets(element) == nil then
                    HUD_MANAGER:SaveAnchorOffsets(element, x, y)
                end
            end
        end
        settings.x, settings.y = nil, nil

        local activeElement = IsInGamepadPreferredMode() and gamepadElement or keyboardElement
        activeElement:RevertOffsetModifications()
    end

    if HUD_MANAGER:GetSavedProfile(1) then
        restorePosition()
    else
        HUD_MANAGER:RegisterCallback("SavedVarsReady", restorePosition)
    end
end

function hud:Initialize(settings, onVisibilityChanged)
    local window = WINDOW_MANAGER:CreateTopLevelWindow("LFInfoBarWindow")
    window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, DEFAULT_X, DEFAULT_Y)
    window:SetHidden(true)
    window:SetClampedToScreen(true)
    window:SetMouseEnabled(false)
    self.window = window

    local reference = WINDOW_MANAGER:CreateControl(nil, window, CT_CONTROL)
    reference:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    window.hudElementRef = reference

    local background = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    background:SetAnchorFill(window)
    background:SetDrawLayer(DL_BACKGROUND)
    background:SetEdgeColor(0, 0, 0, 0)
    background:SetCenterColor(0.05, 0.08, 0.10, 0.88)
    self.background = background

    local rule = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    rule:SetCenterColor(0.50, 0.58, 0.61, 0.32)
    rule:SetEdgeColor(0, 0, 0, 0)
    rule:SetHeight(1)
    rule:SetDrawLayer(DL_BACKGROUND)
    rule:SetDrawLevel(1)
    rule:SetHidden(true)
    self.rule = rule

    self.blocks = {}
    for _, meter in ipairs(LFInfoBar.meters) do
        self.blocks[meter.id] = makeBlock(window, meter)
    end
    self:SetFontSize(settings.fontSize)
    self:SetBackgroundTransparency(settings.transparency)

    local editor = HUD_EDITOR_SCENE_KEYBOARD
    if editor then
        registerHudElement(window, settings)
    end

    local function includesBar(scene)
        return scene ~= nil and (scene == editor or scene:HasFragment(PLAYER_ATTRIBUTE_BARS_FRAGMENT))
    end

    local function refreshVisibility()
        local scene = SCENE_MANAGER:GetCurrentScene()
        local showing = includesBar(scene)
        if showing and not scene:IsShowing() then
            -- ESO keeps shared fragments visible while the outgoing scene closes.
            showing = includesBar(SCENE_MANAGER:GetNextScene())
        end
        local visible = showing and not (settings.hideInCombat and IsUnitInCombat("player"))
        window:SetHidden(not visible)
        -- Keep the editor's hit box stable while the user is dragging it.
        onVisibilityChanged(visible and not (scene == editor and editor:IsShowing()))
    end
    self.RefreshVisibility = refreshVisibility
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", refreshVisibility)
    refreshVisibility()
end

function hud:SetBackgroundTransparency(percent)
    self.background:SetAlpha(1 - percent / 100)
end

function hud:SetFontSize(size)
    local font = ("$(BOLD_FONT)|%d|soft-shadow-thin"):format(size)
    local scale = math.min(size / LFInfoBar.defaultFontSize, 1)
    local function scaled(units)
        return math.floor(units * scale + 0.5)
    end
    self.padding = scaled(PADDING)
    self.blockGap = scaled(BLOCK_GAP)
    self.weaponIconGap = scaled(WEAPON_ICON_GAP)
    self.rowGap = scaled(ROW_GAP)
    local height = 0
    for _, block in pairs(self.blocks) do
        block.iconSize = 0
        block.textInset = 0
        if block.icon then
            block.iconSize = scaled(block.spec.iconSize or ICON_SIZE)
            block.icon:SetDimensions(block.iconSize, block.iconSize)
            block.textInset = block.iconSize + scaled(ICON_GAP)
        end
        block.minWidth = scaled(block.spec.minWidth or 0)
        block.label:ClearAnchors()
        block.label:SetAnchor(LEFT, block.control, LEFT, block.textInset, 0)
        block.label:SetFont(font)
        height = math.max(height, block.iconSize, math.ceil(block.label:GetFontHeight()))
    end
    self.blockHeight = height + scaled(4)
    for _, block in pairs(self.blocks) do
        block.label:SetHeight(self.blockHeight)
    end
    self:RefreshLayout()
end

local function measureBlock(block)
    if block.text == "" then
        return block.iconSize
    end
    -- GetStringWidth reports pixels, while anchor offsets and sizes use UI units.
    local textWidth = math.ceil(block.label:GetStringWidth(block.text) / GetUIGlobalScale()) + 2
    return math.max(block.minWidth, textWidth) + block.textInset
end

function hud:RefreshLayout()
    for _, block in pairs(self.blocks) do
        if block.width then
            block.width = measureBlock(block)
        end
    end
    self:Layout()
end

function hud:SetMeter(id, text, colour, texture)
    local block = self.blocks[id]
    if text == nil then
        if block.width then
            block.control:SetHidden(true)
            block.width = nil
            return true
        end
        return false
    end

    if block.icon then
        texture = texture or block.spec.icon
        if texture ~= block.texture then
            block.icon:SetTexture(texture)
            block.texture = texture
        end
    end
    if colour ~= block.colour then
        if block.spec.tintIcon then
            block.icon:SetColor(colour[1], colour[2], colour[3], 1)
        end
        if not block.spec.tintIcon or block.spec.tintLabel then
            block.label:SetColor(colour[1], colour[2], colour[3], 1)
        end
        block.colour = colour
    end
    if block.width and text == block.text then
        return false
    end
    block.text = text
    block.label:SetText(text)
    block.label:SetHidden(text == "")
    local width = measureBlock(block)
    if width ~= block.width then
        block.control:SetHidden(false)
        block.width = width
        return true
    end
    return false
end

function hud:SetDimensions(width, height)
    self.window.hudElementRef:SetDimensions(width, height)
    self.window:SetDimensions(width, height)
end

function hud:Layout()
    local padding = self.padding
    local availableWidth = math.max(1, GuiRoot:GetWidth() - 2 * padding)
    local rows = {}
    local row
    local widest = 0
    for _, meter in ipairs(LFInfoBar.meters) do
        local block = self.blocks[meter.id]
        if block.width then
            local width = math.min(block.width, availableWidth)
            local previous = row and row[#row].block
            local gap = self.blockGap
            if meter.id == "offHand" and block.text == ""
                and previous and previous.spec.id == "mainHand" and previous.text == "" then
                gap = self.weaponIconGap
            end
            if not row or row.group ~= meter.row or row.width + gap + width > availableWidth then
                row = { group = meter.row, width = 0 }
                rows[#rows + 1] = row
            end
            if #row > 0 then
                row.width = row.width + gap
            end
            row[#row + 1] = { block = block, x = row.width, width = width }
            row.width = row.width + width
            widest = math.max(widest, row.width)
        end
    end

    if #rows == 0 then
        self.background:SetHidden(true)
        self.rule:SetHidden(true)
        -- The native editor can still select the bar with every readout disabled.
        self:SetDimensions(140, 32)
        return
    end

    self.background:SetHidden(false)
    local rowHeight = self.blockHeight + self.rowGap
    self:SetDimensions(widest + 2 * padding, #rows * rowHeight + padding - self.rowGap)
    local y = padding / 2
    local ruleY
    for _, entries in ipairs(rows) do
        local startX = padding + (widest - entries.width) / 2
        for _, entry in ipairs(entries) do
            local block = entry.block
            block.control:ClearAnchors()
            block.control:SetAnchor(TOPLEFT, self.window, TOPLEFT, startX + entry.x, y)
            block.control:SetDimensions(entry.width, self.blockHeight)
            if block.text ~= "" then
                block.label:SetWidth(math.max(1, entry.width - block.textInset))
            end
        end
        y = y + rowHeight
        if entries.group == 1 then
            ruleY = y - math.ceil(self.rowGap / 2)
        end
    end
    self.rule:SetHidden(not (ruleY and rows[#rows].group == 2))
    if ruleY and rows[#rows].group == 2 then
        self.rule:ClearAnchors()
        self.rule:SetAnchor(TOPLEFT, self.window, TOPLEFT, padding, ruleY)
        self.rule:SetAnchor(TOPRIGHT, self.window, TOPRIGHT, -padding, ruleY)
    end
end
