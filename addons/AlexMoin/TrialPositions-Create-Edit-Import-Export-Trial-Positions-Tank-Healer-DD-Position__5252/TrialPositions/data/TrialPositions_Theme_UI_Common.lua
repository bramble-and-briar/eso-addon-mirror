-- TrialPositions_Theme_UI_Common.lua
-- Appearance dialog helpers, layout constants and color controls.

local TP = TrialPositions
local Model = TP.ThemeModel
local getSelectedPreset = Model.getSelectedPreset
local apply_theme_change = Model.apply_theme_change
local getWorkingSV = Model.getWorkingSV
local findCustomThemeIn = Model.findCustomThemeIn
local pushThemeUndo = Model.pushThemeUndo
local BUILT_IN_THEMES = Model.BUILT_IN_THEMES
local clampColor = Model.clampColor

local BASE_COLOR_FIELDS = {
    { key = "background", name = "Surface" },
    { key = "text", name = "Primary text" },
    { key = "accent", name = "Accent" },
    { key = "clearText", name = "Alert" },
}

local APPEARANCE_WINDOW_WIDTH = 690
local APPEARANCE_WINDOW_HEIGHT = 690
local APPEARANCE_SCROLL_TOP = 48
local APPEARANCE_SCROLL_HEIGHT = 566
local APPEARANCE_CONTENT_WIDTH = APPEARANCE_WINDOW_WIDTH - 36
local DESIGN_GALLERY_HEIGHT = 288
local DESIGN_COLUMN_GAP = 12
local DESIGN_COLUMN_WIDTH = (APPEARANCE_CONTENT_WIDTH - DESIGN_COLUMN_GAP) / 2
local DESIGN_SCROLL_CONTENT_WIDTH = DESIGN_COLUMN_WIDTH - 8
local DESIGN_CARD_WIDTH = DESIGN_SCROLL_CONTENT_WIDTH
local DESIGN_CARD_HEIGHT = 50
local DESIGN_CARD_ROW_GAP = 8

local function isLightDesignPalette(palette)
    if type(palette) ~= "table" then return false end
    if palette.typography == "light" then return true end
    if palette.typography == "dark" then return false end

    local background = palette.background
    if type(background) ~= "table" then return false end

    local luminance = (tonumber(background[1]) or 0) * 0.2126
        + (tonumber(background[2]) or 0) * 0.7152
        + (tonumber(background[3]) or 0) * 0.0722
    return luminance >= 0.52
end

local function activeThemeSelection()
    local sv = getWorkingSV()
    if not sv then return "dark" end
    if sv.theme == "custom" then
        local preset = findCustomThemeIn(sv, sv.selectedCustomTheme)
        return preset and ("custom:" .. tostring(preset.id)) or "dark"
    end
    return sv.theme or "dark"
end

local function getActiveDesignName()
    local sv = getWorkingSV() or TP.SV
    if not sv then return "Midnight Slate" end
    if sv.theme == "custom" then
        local preset = findCustomThemeIn(sv, sv.selectedCustomTheme)
        if preset then return tostring(preset.name or "My design") end
    end
    local current = sv.theme or "dark"
    for _, theme in ipairs(BUILT_IN_THEMES) do
        if theme.value == current then return theme.name end
    end
    return "Midnight Slate"
end

local function getThemeColor(colorKey)
    local preset = getSelectedPreset()
    local color = preset and preset.colors and preset.colors[colorKey]
    if type(color) ~= "table" then
        local palette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette() or nil
        color = palette and palette[colorKey]
    end
    if type(color) ~= "table" then
        local darkPalette = TP.UI and TP.UI.GetBuiltInPalette and TP.UI:GetBuiltInPalette("dark") or nil
        color = darkPalette and darkPalette[colorKey]
    end
    color = type(color) == "table" and color or {1, 1, 1, 1}
    return {
        clampColor(color[1]),
        clampColor(color[2]),
        clampColor(color[3]),
        clampColor(color[4] == nil and 1 or color[4]),
    }
end

local function colorsEqual(first, second)
    for index = 1, 4 do
        if math.abs((tonumber(first[index]) or 0) - (tonumber(second[index]) or 0)) > 0.001 then
            return false
        end
    end
    return true
end

local function applyThemeColor(colorKey, red, green, blue, alpha)
    if not TP.ThemeDraft or not getSelectedPreset() then return false end

    local color = {clampColor(red), clampColor(green), clampColor(blue), clampColor(alpha)}
    if colorsEqual(getThemeColor(colorKey), color) then return true end

    pushThemeUndo()
    local preset = getSelectedPreset()
    if not preset then return false end
    preset.colors = preset.colors or {}
    preset.colors[colorKey] = color

    if colorKey == "background" then
        TP.Themes:ApplySurfaceColor(preset.colors, color[1], color[2], color[3])
        preset.colors.background[4] = color[4]
    elseif colorKey == "accent" then
        TP.Themes:ApplyAccentColor(preset.colors, color[1], color[2], color[3])
    elseif colorKey == "text" then
        TP.Themes:ApplyPrimaryTextColor(preset.colors, color[1], color[2], color[3], color[4])
    elseif colorKey == "clearText" then
        TP.Themes:ApplyAlertColor(preset.colors, color[1], color[2], color[3], color[4])
    end

    TP.Themes:InvalidateCustomPaletteCache(preset.id)
    apply_theme_change()
    return true
end

local APPEARANCE_WINDOW_DEFAULT_DRAW_LEVEL = 9500

local function setAppearanceWindowBelowNativeDialog(belowDialog)
    local window = TP.AppearanceWindow
    if not window then return end

    if belowDialog then

        if window.SetDrawTier and DT_LOW then window:SetDrawTier(DT_LOW) end
        if window.SetDrawLayer and DL_CONTROLS then window:SetDrawLayer(DL_CONTROLS) end
        if window.SetDrawLevel then window:SetDrawLevel(0) end
    else

        if window.SetDrawTier and DT_MEDIUM then window:SetDrawTier(DT_MEDIUM) end
        if window.SetDrawLayer and DL_OVERLAY then window:SetDrawLayer(DL_OVERLAY) end
        if window.SetDrawLevel then
            window:SetDrawLevel(APPEARANCE_WINDOW_DEFAULT_DRAW_LEVEL)
        end
    end
end

local colorPickerRestoreSerial = 0
local COLOR_PICKER_RESTORE_DELAY_MS = 50

local function openThemeColorPicker(colorKey)
    if not TP.ThemeDraft or not getSelectedPreset() then
        TP.NotifyWarning("TP-THEME-001")
        return
    end
    if not COLOR_PICKER or type(COLOR_PICKER.Show) ~= "function" then
        TP.NotifyWarning(nil, "The ESO color picker is currently unavailable.")
        return
    end

    local original = getThemeColor(colorKey)
    local window = TP.AppearanceWindow
    local ui = TP.UI
    if ui and ui.HideTransientPopups then ui:HideTransientPopups() end

    setAppearanceWindowBelowNativeDialog(true)

    if ui then ui.nativeModalChildWindow = window end

    local function onColorPickerClosed(red, green, blue, alpha)

        local selected = {
            clampColor(red), clampColor(green), clampColor(blue), clampColor(alpha),
        }
        if not colorsEqual(original, selected) then
            applyThemeColor(colorKey, selected[1], selected[2], selected[3], selected[4])
        end

        colorPickerRestoreSerial = colorPickerRestoreSerial + 1
        local updateId = "TrialPositions_ColorPickerRestore_" .. tostring(colorPickerRestoreSerial)
        EVENT_MANAGER:RegisterForUpdate(updateId, COLOR_PICKER_RESTORE_DELAY_MS, function()
            setAppearanceWindowBelowNativeDialog(false)
            if not ui or ui.nativeModalChildWindow ~= window then return end
            if window and ui.childWindows and ui.childWindows[window] then
                if not IsGameCameraUIModeActive() then
                    SCENE_MANAGER:SetInUIMode(true)
                end
                if window:IsHidden() then ui:ShowChildWindow(window) end
                ui:UpdatePanelMouseInteractionForUIMode()
            end
            ui.nativeModalChildWindow = nil
        end, true)
    end

    COLOR_PICKER:Show(onColorPickerClosed,
        original[1], original[2], original[3], original[4])
end

local function getAppearancePalette()
    return TP.UI and TP.UI.GetPalette and TP.UI:GetPalette() or {
        background = {0.05, 0.06, 0.08, 1}, backgroundEdge = {0.2, 0.2, 0.2, 1},
        header = {0.1, 0.12, 0.15, 1}, headerEdge = {0.2, 0.2, 0.2, 1},
        row = {0.08, 0.09, 0.11, 1}, rowEdge = {0.2, 0.2, 0.2, 1},
        text = {0.9, 0.9, 0.9, 1}, title = {0.9, 0.9, 0.9, 1},
        section = {0.7, 0.75, 0.8, 1}, accent = {0.5, 0.6, 0.8, 1},
        activeRow = {0.12, 0.15, 0.2, 1}, activeEdge = {0.4, 0.5, 0.7, 1},
        hoverRow = {0.1, 0.12, 0.16, 1}, hoverEdge = {0.3, 0.4, 0.5, 1},
        hoverText = {1, 1, 1, 1}, zoneText = {0.65, 0.7, 0.75, 1},
        clearText = {0.85, 0.4, 0.4, 1}, divider = {0.3, 0.35, 0.4, 1},
    }
end

local function createAppearanceLabel(parent, text, x, y, width, height, font, color, alignment, pool, key)
    local label = pool and pool:AcquireListControl(parent, CT_LABEL, key)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    label:SetDimensions(width, height)
    label:SetFont(font or TP.GetThemedFont("MEDIUM_FONT", 13))
    label:SetText(text or "")
    label:SetColor(unpack(color or getAppearancePalette().text))
    label:SetHorizontalAlignment(alignment or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function setAppearanceButtonState(button, state, palette)
    if not button or not button.bg or not button.label then return end

    palette = palette or button.tpPalette or getAppearancePalette()
    local bgColor, edgeColor, textColor
    if state == "active" or state == "primary" then
        bgColor, edgeColor, textColor = palette.activeRow or palette.row,
            (state == "primary" and (palette.accent or palette.activeEdge) or palette.activeEdge) or palette.rowEdge,
            palette.text
    elseif state == "danger" then

        bgColor, edgeColor, textColor = palette.row,
            palette.clearText or palette.rowEdge, palette.clearText or palette.text
    elseif state == "hover" then
        bgColor, edgeColor, textColor = palette.hoverRow or palette.row,
            palette.hoverEdge or palette.rowEdge, palette.hoverText or palette.text
    elseif state == "disabled" then
        bgColor, edgeColor, textColor = palette.row, palette.rowEdge, palette.zoneText or palette.text
    else
        bgColor, edgeColor, textColor = palette.row, palette.rowEdge, palette.text
    end
    button.bg:SetCenterColor(unpack(bgColor))
    button.bg:SetEdgeColor(unpack(edgeColor))
    button.label:SetColor(unpack(textColor))
end

local function createAppearanceButton(parent, text, x, y, width, height, callback, options, pool, key)
    options = options or {}
    local button = pool and pool:AcquireListControl(parent, CT_BUTTON, key)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    button:SetDimensions(width, height)
    button:SetEnabled(true)
    button:SetMouseEnabled(true)
    button:SetAlpha(1)
    button.tpDisabled = false
    if button.SetClickSound then button:SetClickSound("Click") end

    local bg = button.bg
    if not bg then
        bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        button.bg = bg
    end

    local label = button.label or WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, button, TOPLEFT, options.labelInset or 8, 0)
    label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -(options.rightInset or 6), 0)
    label:SetFont(options.font or TP.GetThemedFont("MEDIUM_FONT", 13))
    label:SetText(text or "")
    label:SetHorizontalAlignment(options.alignment or TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    button.label = label

    button.tpAppearanceAction = callback
    button.tpAppearanceHandlers = true
    button:SetHandler("OnMouseEnter", function(control)
        if not control.tpDisabled then
            setAppearanceButtonState(control, "hover", control.tpPalette)
        end
    end)
    button:SetHandler("OnMouseExit", function(control)
        setAppearanceButtonState(control,
            control.tpDisabled and "disabled" or (control.tpState or "normal"),
            control.tpPalette)
    end)
    button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside and not control.tpDisabled and control.tpAppearanceAction then
            control.tpAppearanceAction(control)
        end
    end)
    setAppearanceButtonState(button, "normal")
    return button
end

local function updateAppearanceButton(button, text, state, disabled, palette)
    if not button then return end
    button.label:SetText(text or "")
    button.tpDisabled = disabled and true or false
    button.tpState = state or "normal"
    button.tpPalette = palette or button.tpPalette or getAppearancePalette()
    if TP.UI and TP.UI.SetButtonEnabled then
        TP.UI:SetButtonEnabled(button, not button.tpDisabled)
    else
        button:SetEnabled(not button.tpDisabled)
        button:SetMouseEnabled(not button.tpDisabled)
        button:SetAlpha(button.tpDisabled and 0.42 or 1)
    end
    setAppearanceButtonState(button, button.tpDisabled and "disabled" or button.tpState,
        button.tpPalette)
end

local function setControlPosition(control, parent, x, y, width, height)
    -- Appearance layout owns these anchors and dimensions. Parent movement
    -- automatically moves the anchored child; identical layout needs no writes.
    if control.tpPositionParent ~= parent or control.tpPositionX ~= x or control.tpPositionY ~= y then
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
        control.tpPositionParent, control.tpPositionX, control.tpPositionY = parent, x, y
    end
    if control.tpPositionWidth ~= width or control.tpPositionHeight ~= height then
        control:SetDimensions(width, height)
        control.tpPositionWidth, control.tpPositionHeight = width, height
    end
end

TP.ThemeUICommon = {
    BASE_COLOR_FIELDS = BASE_COLOR_FIELDS,
    APPEARANCE_WINDOW_WIDTH = APPEARANCE_WINDOW_WIDTH,
    APPEARANCE_WINDOW_HEIGHT = APPEARANCE_WINDOW_HEIGHT,
    APPEARANCE_SCROLL_TOP = APPEARANCE_SCROLL_TOP,
    APPEARANCE_SCROLL_HEIGHT = APPEARANCE_SCROLL_HEIGHT,
    APPEARANCE_CONTENT_WIDTH = APPEARANCE_CONTENT_WIDTH,
    DESIGN_GALLERY_HEIGHT = DESIGN_GALLERY_HEIGHT,
    DESIGN_COLUMN_GAP = DESIGN_COLUMN_GAP,
    DESIGN_COLUMN_WIDTH = DESIGN_COLUMN_WIDTH,
    DESIGN_SCROLL_CONTENT_WIDTH = DESIGN_SCROLL_CONTENT_WIDTH,
    DESIGN_CARD_WIDTH = DESIGN_CARD_WIDTH,
    DESIGN_CARD_HEIGHT = DESIGN_CARD_HEIGHT,
    DESIGN_CARD_ROW_GAP = DESIGN_CARD_ROW_GAP,
    isLightDesignPalette = isLightDesignPalette,
    activeThemeSelection = activeThemeSelection,
    getActiveDesignName = getActiveDesignName,
    getThemeColor = getThemeColor,
    openThemeColorPicker = openThemeColorPicker,
    getAppearancePalette = getAppearancePalette,
    createAppearanceLabel = createAppearanceLabel,
    createAppearanceButton = createAppearanceButton,
    updateAppearanceButton = updateAppearanceButton,
    setControlPosition = setControlPosition,
}
