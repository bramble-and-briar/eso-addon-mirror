-- TrialPositions_Settings.lua
-- Appearance settings and unlimited, user-saved custom theme presets.
TrialPositions = TrialPositions or {}
local TP = TrialPositions

local PANEL_ID = "TrialPositionsAppearanceOptions"

local COLOR_GROUPS = {
    {
        name = "Window & Header",
        fields = {
            { key = "background", name = "Window background" },
            { key = "backgroundEdge", name = "Window border" },
            { key = "header", name = "Title bar background" },
            { key = "headerEdge", name = "Title bar border" },
            { key = "accent", name = "Title accent bar" },
            { key = "title", name = "Title text" },
            { key = "divider", name = "Dividers" },
        },
    },
    {
        name = "Sections & Rows",
        fields = {
            { key = "section", name = "Section headings" },
            { key = "row", name = "Assignment row background" },
            { key = "rowEdge", name = "Assignment row border" },
            { key = "text", name = "Main assignment text" },
            { key = "playerText", name = "Player names" },
            { key = "zoneText", name = "Trial name / footer" },
            { key = "healText", name = "Healer text" },
            { key = "hoverText", name = "Hovered text" },
            { key = "hoverRow", name = "Hovered row background" },
            { key = "hoverEdge", name = "Hovered row border" },
        },
    },
    {
        name = "Active Assignments",
        fields = {
            { key = "activeMark", name = "Active marker" },
            { key = "activeText", name = "Active assignment text" },
            { key = "activeRow", name = "Active row background" },
            { key = "activeEdge", name = "Active row border" },
        },
    },
    {
        name = "Status & Alerts",
        fields = {
            { key = "clearText", name = "Clear all text" },
            { key = "clearHoverText", name = "Clear all hover text" },
            { key = "clearPressedText", name = "Clear all pressed text" },
            { key = "missingText", name = "Missing player text" },
            { key = "offlineText", name = "Offline player text" },
        },
    },
}

local BUILT_IN_THEMES = {
    { name = "Dark (Default)", value = "dark" },
    { name = "Light", value = "light" },
    { name = "Pink-Dark", value = "pinkDark" },
    { name = "Pink-Light", value = "pinkLight" },
    { name = "Dominion-Yellow", value = "dominionYellow" },
    { name = "Covenant-Blue", value = "covenantBlue" },
    { name = "Pact-Red", value = "pactRed" },
}

local function clampColor(value)
    value = tonumber(value)
    if not value then return 1 end
    return math.max(0, math.min(1, value))
end

local function copyPalette(source)
    local copy = {}
    if type(source) ~= "table" then return copy end
    for key, color in pairs(source) do
        if type(color) == "table" then
            copy[key] = {
                clampColor(color[1]),
                clampColor(color[2]),
                clampColor(color[3]),
                clampColor(color[4] == nil and 1 or color[4]),
            }
        end
    end
    return copy
end

local function getSelectedPreset()
    if not TP.SV or TP.SV.theme ~= "custom" or not TP.UI then return nil end
    return TP.UI:GetCustomThemeById(TP.SV.selectedCustomTheme)
end

local function getPaletteToCopy()
    if TP.SV and TP.SV.theme == "custom" then
        local selected = getSelectedPreset()
        if selected and selected.colors then return copyPalette(selected.colors) end
    end
    local theme = TP.SV and TP.SV.theme or "dark"
    return copyPalette(TP.UI:GetBuiltInPalette(theme))
end

local function makeUniqueName(baseName, excludedId)
    local used = {}
    for _, preset in ipairs((TP.SV and TP.SV.customThemes) or {}) do
        if preset and preset.id ~= excludedId and preset.name then
            used[string.lower(preset.name)] = true
        end
    end
    if not used[string.lower(baseName)] then return baseName end
    local suffix = 2
    while true do
        local candidate = string.format("%s (%d)", baseName, suffix)
        if not used[string.lower(candidate)] then return candidate end
        suffix = suffix + 1
    end
end

local function getThemeDropdownValue()
    if not TP.SV then return "dark" end
    if TP.SV.theme == "custom" and TP.SV.selectedCustomTheme
        and TP.UI and TP.UI:GetCustomThemeById(TP.SV.selectedCustomTheme) then
        return "custom:" .. tostring(TP.SV.selectedCustomTheme)
    end
    return TP.SV.theme or "dark"
end

local function refreshThemeDropdown()
    local control = _G and _G.TrialPositionsThemeDropdown
    if not control or not control.UpdateChoices or not control.data then return end

    local choices, values = {}, {}
    for _, theme in ipairs(BUILT_IN_THEMES) do
        choices[#choices + 1] = theme.name
        values[#values + 1] = theme.value
    end

    for _, preset in ipairs((TP.SV and TP.SV.customThemes) or {}) do
        if preset and preset.id and preset.name then
            choices[#choices + 1] = "[Custom] " .. preset.name
            values[#values + 1] = "custom:" .. tostring(preset.id)
        end
    end

    control.data.choices = choices
    control.data.choicesValues = values
    control:UpdateChoices(choices, values)
    control:UpdateValue()
end

local function refreshCustomControls()
    refreshThemeDropdown()
    for _, group in ipairs(COLOR_GROUPS) do
        for _, field in ipairs(group.fields) do
            local control = _G and _G["TrialPositionsCustomColor_" .. field.key]
            if control then
                if control.UpdateValue then control:UpdateValue() end
                if control.UpdateDisabled then control:UpdateDisabled() end
            end
        end
    end
    local deleteButton = _G and _G.TrialPositionsDeleteCustomTheme
    if deleteButton and deleteButton.UpdateDisabled then deleteButton:UpdateDisabled() end
    local renameButton = _G and _G.TrialPositionsRenameCustomTheme
    if renameButton and renameButton.UpdateDisabled then renameButton:UpdateDisabled() end
    local nameBox = _G and _G.TrialPositionsCustomThemeName
    if nameBox and nameBox.UpdateValue then nameBox:UpdateValue() end
end

local function applySelectedTheme()
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
end

function TP.CreateCustomThemePreset()
    if not TP.SV then return end
    local name = TP.TrimText(TP.SV.pendingCustomThemeName)
    if name == "" then
        TP.msg("Enter a name for the new custom theme first.")
        return
    end
    name = TP.TrimText(name, 40)

    TP.SV.customThemes = TP.SV.customThemes or {}
    TP.SV.nextCustomThemeId = math.max(1, tonumber(TP.SV.nextCustomThemeId) or 1)
    local id = "tp_theme_" .. tostring(TP.SV.nextCustomThemeId)
    while TP.UI:GetCustomThemeById(id) do
        TP.SV.nextCustomThemeId = TP.SV.nextCustomThemeId + 1
        id = "tp_theme_" .. tostring(TP.SV.nextCustomThemeId)
    end
    TP.SV.nextCustomThemeId = TP.SV.nextCustomThemeId + 1

    local preset = {
        id = id,
        name = makeUniqueName(name),
        colors = getPaletteToCopy(),
    }
    table.insert(TP.SV.customThemes, preset)
    TP.SV.pendingCustomThemeName = ""
    TP.SV.selectedCustomTheme = id
    TP.SV.theme = "custom"
    applySelectedTheme()
    TP.msg(string.format("Custom theme '%s' created.", preset.name))
end

function TP.RenameSelectedCustomTheme()
    local preset = getSelectedPreset()
    if not preset or not TP.SV then
        TP.msg("Select a saved custom theme in Color theme first.")
        return
    end
    local name = TP.TrimText(TP.SV.pendingCustomThemeName)
    if name == "" then
        TP.msg("Enter the new theme name first.")
        return
    end
    name = TP.TrimText(name, 40)
    local renamed = makeUniqueName(name, preset.id)
    local oldName = preset.name
    preset.name = renamed
    TP.SV.pendingCustomThemeName = ""
    refreshCustomControls()
    TP.msg(string.format("Custom theme '%s' renamed to '%s'.", oldName, renamed))
end

function TP.DeleteSelectedCustomTheme()
    if not TP.SV or type(TP.SV.customThemes) ~= "table" then return end
    local selected = getSelectedPreset()
    if not selected then
        TP.msg("Select a saved custom theme in Color theme first.")
        return
    end

    local selectedId = selected.id
    for index, preset in ipairs(TP.SV.customThemes) do
        if preset and preset.id == selectedId then
            local deletedName = preset.name or "Custom theme"
            table.remove(TP.SV.customThemes, index)
            if #TP.SV.customThemes > 0 then
                local nextIndex = math.min(index, #TP.SV.customThemes)
                TP.SV.selectedCustomTheme = TP.SV.customThemes[nextIndex].id
                TP.SV.theme = "custom"
            else
                TP.SV.selectedCustomTheme = nil
                TP.SV.theme = "dark"
            end
            applySelectedTheme()
            TP.msg(string.format("Custom theme '%s' deleted.", deletedName))
            return
        end
    end
end

local function setActiveTheme(selection)
    if not TP.SV then return end
    local customId = type(selection) == "string" and selection:match("^custom:(.+)$") or nil
    if customId then
        local preset = TP.UI and TP.UI:GetCustomThemeById(customId)
        if not preset then
            TP.msg("That saved custom theme could not be found.")
            refreshCustomControls()
            return
        end
        TP.SV.theme = "custom"
        TP.SV.selectedCustomTheme = customId
    else
        if selection == "pink" then selection = "pinkDark" end -- legacy key migration
        local isBuiltIn = false
        for _, theme in ipairs(BUILT_IN_THEMES) do
            if theme.value == selection then isBuiltIn = true break end
        end
        TP.SV.theme = isBuiltIn and selection or "dark"
    end
    applySelectedTheme()
end

local function buildColorControls(group)
    local controls = {}
    for _, field in ipairs(group.fields) do
        local colorKey = field.key
        local defaultColor = TP.UI:GetBuiltInPalette("dark")[colorKey] or {1, 1, 1, 1}
        controls[#controls + 1] = {
            type = "colorpicker",
            name = field.name,
            tooltip = "Edit the currently selected custom theme. Changes are saved immediately.",
            width = "full",
            reference = "TrialPositionsCustomColor_" .. colorKey,
            disabled = function() return getSelectedPreset() == nil end,
            default = { r = defaultColor[1], g = defaultColor[2], b = defaultColor[3], a = defaultColor[4] or 1 },
            getFunc = function()
                local preset = getSelectedPreset()
                local color = preset and preset.colors and preset.colors[colorKey]
                if type(color) ~= "table" then
                    color = TP.UI:GetBuiltInPalette("dark")[colorKey] or {1, 1, 1, 1}
                end
                return color[1] or 1, color[2] or 1, color[3] or 1, color[4] == nil and 1 or color[4]
            end,
            setFunc = function(r, g, b, a)
                local preset = getSelectedPreset()
                if not preset then return end
                preset.colors = preset.colors or {}
                preset.colors[colorKey] = { clampColor(r), clampColor(g), clampColor(b), clampColor(a) }
                -- Changes are written to the active preset immediately.
                if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
            end,
        }
    end
    return controls
end

function TP.InitializeSettings()
    if TP.settingsPanel then return true end

    local lam = LibAddonMenu2
    if not lam or type(lam.RegisterAddonPanel) ~= "function" or type(lam.RegisterOptionControls) ~= "function" then
        TP.settingsUnavailable = true
        return false
    end

    local panelData = {
        type = "panel",
        name = "TrialPositions",
        displayName = "TrialPositions",
        author = TP.author or "@AlexMoin",
        version = TP.version or "unknown",
        registerForDefaults = false,
        registerForRefresh = true,
    }

    TP.settingsPanel = lam:RegisterAddonPanel(PANEL_ID, panelData)
    if not TP.settingsPanel then
        TP.settingsUnavailable = true
        return false
    end

    local options = {
        { type = "header", name = "Appearance" },
        {
            type = "description",
            text = "Choose a built-in theme or one of your saved custom themes. "
                .. "Custom themes can be edited directly after selecting them.",
        },
        {
            type = "dropdown",
            name = "Color theme",
            tooltip = "Built-in themes and all saved custom themes are listed here. Selecting a custom theme activates it for editing.",
            choices = {"Dark (Default)", "Light", "Pink-Dark", "Pink-Light", "Dominion-Yellow", "Covenant-Blue", "Pact-Red"},
            choicesValues = {"dark", "light", "pinkDark", "pinkLight", "dominionYellow", "covenantBlue", "pactRed"},
            getFunc = getThemeDropdownValue,
            setFunc = setActiveTheme,
            default = "dark",
            width = "full",
            scrollable = true,
            reference = "TrialPositionsThemeDropdown",
        },
        {
            type = "slider",
            name = "Window opacity (%)",
            tooltip = "90% keeps the current default theme transparency. 100% makes the main window and popup surfaces fully opaque. Lower values make the interface more transparent.",
            min = 10,
            max = 100,
            step = 1,
            decimals = 0,
            clampInput = true,
            getFunc = function() return (TP.SV and tonumber(TP.SV.windowOpacity)) or 90 end,
            setFunc = function(value)
                value = math.max(10, math.min(100, math.floor((tonumber(value) or 90) + 0.5)))
                if TP.SV then TP.SV.windowOpacity = value end
                if TP.UI and TP.UI.ApplyOpacity then TP.UI:ApplyOpacity() end
            end,
            default = 90,
            width = "full",
            reference = "TrialPositionsWindowOpacitySlider",
        },
        { type = "header", name = "Custom Theme Management" },
        {
            type = "description",
            text = "Select a saved custom theme above to edit it. Create a new theme from the currently selected built-in or custom theme. Existing presets are retained.",
        },
        {
            type = "editbox",
            name = "Theme name",
            tooltip = "Enter a name to create a new custom theme or rename the currently selected custom theme.",
            getFunc = function() return (TP.SV and TP.SV.pendingCustomThemeName) or "" end,
            setFunc = function(value) if TP.SV then TP.SV.pendingCustomThemeName = TP.TrimText(value) end end,
            default = "",
            maxChars = 40,
            width = "full",
            reference = "TrialPositionsCustomThemeName",
        },
        {
            type = "button",
            name = "Create new custom theme",
            tooltip = "Creates and activates a new independent custom theme copied from the currently selected theme.",
            func = TP.CreateCustomThemePreset,
            width = "full",
        },
        {
            type = "button",
            name = "Rename selected custom theme",
            tooltip = "Renames the custom theme currently selected in Color theme.",
            func = TP.RenameSelectedCustomTheme,
            disabled = function() return getSelectedPreset() == nil end,
            width = "full",
            reference = "TrialPositionsRenameCustomTheme",
        },
        {
            type = "button",
            name = "Delete selected custom theme",
            tooltip = "Permanently deletes only the custom theme currently selected in Color theme. Built-in themes cannot be deleted.",
            func = TP.DeleteSelectedCustomTheme,
            isDangerous = true,
            warning = "This permanently removes the selected saved custom theme.",
            disabled = function() return getSelectedPreset() == nil end,
            width = "full",
            reference = "TrialPositionsDeleteCustomTheme",
        },
        { type = "header", name = "Custom Theme Colors" },
        {
            type = "description",
            text = "Color controls are enabled only when a saved custom theme is selected. Every change is saved immediately and applied in-game.",
        },
    }

    for _, group in ipairs(COLOR_GROUPS) do
        options[#options + 1] = {
            type = "submenu",
            name = group.name,
            controls = buildColorControls(group),
        }
    end

    lam:RegisterOptionControls(PANEL_ID, options)
    TP.settingsOptions = options
    TP.settingsUnavailable = false
    refreshCustomControls()
    return true
end

function TP.OpenSettings()
    if not TP.settingsPanel and not TP.InitializeSettings() then
        TP.msg("Appearance settings require LibAddonMenu-2.0. Install or enable that library, then reload the UI.")
        return
    end

    local lam = LibAddonMenu2
    if lam and type(lam.OpenToPanel) == "function" then
        lam:OpenToPanel(TP.settingsPanel)
    else
        TP.msg("Open Settings > Add-ons > TrialPositions to change the panel appearance.")
    end
end
