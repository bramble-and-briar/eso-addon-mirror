-- TrialPositions_Settings.lua
-- Appearance settings and unlimited, user-saved custom theme presets.
TrialPositions = TrialPositions or {}
local TP = TrialPositions

local PANEL_ID = "TrialPositionsAppearanceOptions"

local function deepCopy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for key, child in pairs(value) do copy[deepCopy(key, seen)] = deepCopy(child, seen) end
    return copy
end

local refreshCustomControls
local getSelectedPreset

local function refreshThemeHistoryButtons()
    if not _G then return end
    for _, reference in ipairs({
        "TrialPositionsThemeEditButton",
        "TrialPositionsThemeCreateButton",
        "TrialPositionsThemeRenameButton",
        "TrialPositionsThemeDeleteButton",
        "TrialPositionsThemeUndoButton",
        "TrialPositionsThemeRedoButton",
        "TrialPositionsThemeSaveButton",
        "TrialPositionsThemeDiscardButton",
    }) do
        local control = _G[reference]
        if control and control.UpdateDisabled then control:UpdateDisabled() end
    end
end

local function getWorkingSV()
    -- While editing, the draft is the single source of truth. Never merge
    -- SavedVariables back into it: that can resurrect deleted presets and
    -- expose presets whose colors are not present in the active draft.
    return TP.ThemeDraft or TP.SV
end

local function findCustomThemeIn(sv, themeId)
    if not sv or type(sv.customThemes) ~= "table" or themeId == nil then return nil end
    local wantedId = tostring(themeId)
    for _, preset in ipairs(sv.customThemes) do
        if preset and preset.id ~= nil and tostring(preset.id) == wantedId then
            return preset
        end
    end
    return nil
end

local function ensureCustomThemeList(sv)
    if not sv then return nil end
    if type(sv.customThemes) ~= "table" then
        -- A missing collection is repaired as an empty collection in the
        -- editable copy. Never call table.insert/remove on a nil value.
        sv.customThemes = {}
    end
    return sv.customThemes
end

local function createThemeDraftFromSavedVariables()
    local saved = TP.SV
    if not saved then return nil end

    -- ZO_SavedVars may expose account values through a metatable (__index).
    -- A generic pairs()/deepCopy(TP.SV) can therefore produce an empty draft
    -- even though saved.theme and saved.customThemes are readable. Copy only
    -- the theme fields explicitly so the draft always contains the real data.
    local savedThemes = saved.customThemes
    return {
        theme = saved.theme or "dark",
        selectedCustomTheme = saved.selectedCustomTheme,
        customThemes = type(savedThemes) == "table" and deepCopy(savedThemes) or {},
        nextCustomThemeId = math.max(1, tonumber(saved.nextCustomThemeId) or 1),
        pendingCustomThemeName = type(saved.pendingCustomThemeName) == "string"
            and saved.pendingCustomThemeName or "",
        windowOpacity = math.max(10, math.min(100,
            math.floor((tonumber(saved.windowOpacity) or 90) + 0.5))),
    }
end

local function beginThemeEdit()
    if not TP.SV then return nil end
    if not TP.ThemeDraft then
        TP.ThemeDraft = createThemeDraftFromSavedVariables()
        TP.ThemeDraft.pendingCustomThemeName = ""
        TP.ThemeUndo = {}
        TP.ThemeRedo = {}
    end
    ensureCustomThemeList(TP.ThemeDraft)
    if TP.ThemeDraft.nextCustomThemeId == nil then
        TP.ThemeDraft.nextCustomThemeId = math.max(1, tonumber(TP.SV.nextCustomThemeId) or 1)
    end
    -- Explicit edit transaction: lock selection and enable its action controls.
    -- Avoid refreshing the whole panel from inside an LAM callback.
    local dropdown = _G and _G.TrialPositionsThemeDropdown
    if dropdown and dropdown.UpdateDisabled then dropdown:UpdateDisabled() end
    refreshThemeHistoryButtons()
    return TP.ThemeDraft
end

function TP.EditSelectedCustomTheme()
    if TP.ThemeDraft then return end
    local selected = getSelectedPreset()
    if not selected then
        TP.msg("Select a custom theme before editing it.")
        refreshCustomControls()
        return
    end
    beginThemeEdit()
    refreshCustomControls()
    TP.msg(string.format("Editing '%s'. Save or discard to finish.", selected.name or "Custom theme"))
end

local function pushThemeUndo()
    local draft = beginThemeEdit()
    if not draft then return nil end
    TP.ThemeUndo = TP.ThemeUndo or {}
    TP.ThemeRedo = TP.ThemeRedo or {}
    TP.ThemeUndo[#TP.ThemeUndo + 1] = deepCopy(draft)
    while #TP.ThemeUndo > 3 do table.remove(TP.ThemeUndo, 1) end
    -- A new edit starts a new history branch, so old redo states are no longer valid.
    TP.ThemeRedo = {}
    refreshThemeHistoryButtons()
    return draft
end

function TP.UndoThemeEdit()
    if not TP.ThemeDraft or not TP.ThemeUndo or #TP.ThemeUndo == 0 then return end
    TP.ThemeRedo = TP.ThemeRedo or {}
    TP.ThemeRedo[#TP.ThemeRedo + 1] = deepCopy(TP.ThemeDraft)
    while #TP.ThemeRedo > 3 do table.remove(TP.ThemeRedo, 1) end
    TP.ThemeDraft = table.remove(TP.ThemeUndo)
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
end

function TP.RedoThemeEdit()
    if not TP.ThemeDraft or not TP.ThemeRedo or #TP.ThemeRedo == 0 then return end
    TP.ThemeUndo = TP.ThemeUndo or {}
    TP.ThemeUndo[#TP.ThemeUndo + 1] = deepCopy(TP.ThemeDraft)
    while #TP.ThemeUndo > 3 do table.remove(TP.ThemeUndo, 1) end
    TP.ThemeDraft = table.remove(TP.ThemeRedo)
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
end

function TP.SaveThemeEdits()
    if not TP.ThemeDraft or not TP.SV then return end

    local draft = TP.ThemeDraft
    -- Commit the draft as one logical transaction. Keep SavedVariables' root
    -- table intact (other addon data lives there), and never replace a valid
    -- saved theme collection with an empty table if the draft is malformed.
    TP.SV.theme = draft.theme or TP.SV.theme or "dark"
    if type(draft.customThemes) == "table" then
        TP.SV.customThemes = deepCopy(draft.customThemes)
    end
    TP.SV.selectedCustomTheme = draft.selectedCustomTheme
    TP.SV.nextCustomThemeId = math.max(1, tonumber(draft.nextCustomThemeId) or tonumber(TP.SV.nextCustomThemeId) or 1)
    TP.SV.pendingCustomThemeName = type(draft.pendingCustomThemeName) == "string"
        and draft.pendingCustomThemeName or TP.SV.pendingCustomThemeName or ""
    TP.SV.windowOpacity = math.max(10, math.min(100,
        math.floor((tonumber(draft.windowOpacity) or tonumber(TP.SV.windowOpacity) or 90) + 0.5)))

    TP.ThemeDraft, TP.ThemeUndo, TP.ThemeRedo = nil, nil, nil
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
    TP.msg("Appearance changes saved.")
end

function TP.DiscardThemeEdits()
    if not TP.ThemeDraft then return end
    TP.ThemeDraft, TP.ThemeUndo, TP.ThemeRedo = nil, nil, nil
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
    TP.msg("Appearance changes discarded.")
end


local COLOR_GROUPS = {
    {
        name = "Surfaces & Structure",
        description = "One Surface color defines the panel family. Header, assignment rows, borders and dividers are derived automatically.",
        fields = {
            { key = "background", name = "Surface color (window, header & rows)", linked = "Rebuilds the related surfaces, borders and dividers as one coordinated neutral family." },
        },
    },
    {
        name = "Typography",
        description = "One Primary text color controls the main labels. Secondary labels and headings are derived from it for a consistent hierarchy.",
        fields = {
            { key = "text", name = "Primary text color (labels & navigation)", linked = "Updates title, section, trial selector, player labels and both navigation tabs as one text family." },
        },
    },
    {
        name = "Selection & Hover",
        description = "One Accent color controls interaction. Selected markers, action icons, selected surfaces, borders and hover states are derived from it.",
        fields = {
            { key = "accent", name = "Accent color (selection, hover & actions)", linked = "Recalculates the active marker, contextual action icons, selected-row tint and hover treatment while keeping text readable." },
        },
    },
    {
        name = "Status & Alerts",
        description = "One Alert color is reserved for destructive actions and player warnings, separate from the theme accent.",
        fields = {
            { key = "clearText", name = "Alert color (Clear / Missing / Offline)", linked = "Updates Clear, Missing and Offline states together, including derived hover and pressed shades." },
        },
    },
    {
        name = "Individual Overrides (optional)",
        description = "Expert-only exceptions. These values override the generated role colors above. Leave this closed for a clean, coordinated theme.",
        fields = {
            { key = "backgroundEdge", name = "Window border override" },
            { key = "header", name = "Header surface override" },
            { key = "headerEdge", name = "Header border override" },
            { key = "row", name = "Assignment row surface override" },
            { key = "rowEdge", name = "Assignment row border override" },
            { key = "divider", name = "Section divider override" },
            { key = "title", name = "Window title text override" },
            { key = "section", name = "Section heading text override" },
            { key = "zoneText", name = "Trial selector text override" },
            { key = "playerText", name = "Player label override" },
            { key = "activeMark", name = "Selected marker override" },
            { key = "activeText", name = "Selected assignment text override" },
            { key = "activeRow", name = "Selected row surface override" },
            { key = "activeEdge", name = "Selected row border override" },
            { key = "hoverText", name = "Hovered text override" },
            { key = "hoverRow", name = "Hovered row surface override" },
            { key = "hoverEdge", name = "Hovered row border override" },
            { key = "clearHoverText", name = "Clear action hover override" },
            { key = "clearPressedText", name = "Clear action pressed override" },
            { key = "missingText", name = "Missing player override" },
            { key = "offlineText", name = "Offline player override" },
        },
    },
}

local BUILT_IN_THEMES = {
    { name = "Midnight Slate", value = "dark" },
    { name = "Pearl Dawn", value = "light" },
    { name = "Midnight Rose", value = "pinkDark" },
    { name = "Strawberry Milk", value = "pinkLight" },
    { name = "Aldmeri Gold", value = "dominionYellow" },
    { name = "Daggerfall Blue", value = "covenantBlue" },
    { name = "Ebonheart Red", value = "pactRed" },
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
        -- Selection color is derived from the saved background, accent and text.
        -- Keep it out of custom-theme SavedVariables rather than persisting a stale copy.
        if key ~= "editSelection" and type(color) == "table" then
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

getSelectedPreset = function()
    local sv = getWorkingSV()
    if not sv or sv.theme ~= "custom" then return nil end
    return findCustomThemeIn(sv, sv.selectedCustomTheme)
end

local function getPaletteToCopy()
    return copyPalette(TP.UI:GetPalette())
end

local function makeUniqueName(baseName, excludedId)
    local used = {}
    for _, preset in ipairs((getWorkingSV() and getWorkingSV().customThemes) or {}) do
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
    local sv = getWorkingSV()
    if not sv then return "dark" end
    if sv.theme == "custom" then
        local preset = findCustomThemeIn(sv, sv.selectedCustomTheme)
        if preset then return "custom:" .. tostring(preset.id) end
        return "dark"
    end
    return sv.theme or "dark"
end

local function refreshThemeDropdown()
    local control = _G and _G.TrialPositionsThemeDropdown
    if not control or not control.UpdateChoices or not control.data then return end

    local choices, values = {}, {}
    for _, theme in ipairs(BUILT_IN_THEMES) do
        choices[#choices + 1] = theme.name
        values[#values + 1] = theme.value
    end

    -- Display only the active collection. Merging TP.SV into a draft makes a
    -- deleted preset reappear in the dropdown even though its colors have
    -- already been removed from the draft.
    for _, preset in ipairs((getWorkingSV() and getWorkingSV().customThemes) or {}) do
        if preset and preset.id ~= nil and preset.name then
            choices[#choices + 1] = "[Custom] " .. preset.name
            values[#values + 1] = "custom:" .. tostring(preset.id)
        end
    end

    control.data.choices = choices
    control.data.choicesValues = values
    control:UpdateChoices(choices, values)
    control:UpdateValue()
    if control.UpdateDisabled then control:UpdateDisabled() end
end

refreshCustomControls = function()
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
    for _, reference in ipairs({"TrialPositionsCustomAccentColor", "TrialPositionsCustomSurfaceColor"}) do
        local control = _G and _G[reference]
        if control then
            if control.UpdateValue then control:UpdateValue() end
            if control.UpdateDisabled then control:UpdateDisabled() end
        end
    end
    local refs = {
        "TrialPositionsThemeEditButton", "TrialPositionsThemeCreateButton",
        "TrialPositionsThemeRenameButton", "TrialPositionsThemeDeleteButton",
    }
    for _, reference in ipairs(refs) do
        local control = _G and _G[reference]
        if control and control.UpdateDisabled then control:UpdateDisabled() end
    end
    local nameBox = _G and _G.TrialPositionsCustomThemeName
    if nameBox then
        if nameBox.UpdateValue then nameBox:UpdateValue() end
        if nameBox.UpdateDisabled then nameBox:UpdateDisabled() end
    end

    refreshThemeHistoryButtons()
end

function TP.CreateCustomThemePreset()
    if TP.ThemeDraft then
        TP.msg("Finish the current edit with Save or Discard before creating another theme.")
        return
    end
    local name = TP.TrimText(TP.PendingCustomThemeName or "")
    if name == "" then
        TP.msg("Enter a name for the new custom theme first.")
        return
    end
    name = TP.TrimText(name, 40)

    local sv = beginThemeEdit()
    if not sv then return end
    -- A creation is undoable: Undo returns to the pre-creation draft while
    -- keeping the edit session open; Discard abandons the whole transaction.
    TP.ThemeUndo = { deepCopy(sv) }
    TP.ThemeRedo = {}
    local themes = ensureCustomThemeList(sv)
    sv.nextCustomThemeId = math.max(1, tonumber(sv.nextCustomThemeId) or 1)
    local id = "tp_theme_" .. tostring(sv.nextCustomThemeId)
    while findCustomThemeIn(sv, id) do
        sv.nextCustomThemeId = sv.nextCustomThemeId + 1
        id = "tp_theme_" .. tostring(sv.nextCustomThemeId)
    end
    sv.nextCustomThemeId = sv.nextCustomThemeId + 1

    local preset = {
        id = id,
        name = makeUniqueName(name),
        colors = getPaletteToCopy(),
    }
    table.insert(themes, preset)
    sv.pendingCustomThemeName = ""
    sv.selectedCustomTheme = id
    sv.theme = "custom"
    TP.PendingCustomThemeName = ""
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
    TP.msg(string.format("Custom theme '%s' created. Edit it now, then Save or Discard.", preset.name))
end

function TP.RenameSelectedCustomTheme()
    local sv = TP.ThemeDraft
    local selected = getSelectedPreset()
    if not sv or not selected then
        TP.msg("Select a custom theme and press Edit before renaming it.")
        return
    end
    local name = TP.TrimText(sv.pendingCustomThemeName or "")
    if name == "" then
        TP.msg("Enter the new theme name first.")
        return
    end
    name = TP.TrimText(name, 40)
    local selectedId = tostring(selected.id)

    pushThemeUndo()
    local preset = findCustomThemeIn(sv, selectedId)
    if not preset then
        TP.msg("The selected custom theme could not be found in the edit draft.")
        refreshCustomControls()
        return
    end
    local renamed = makeUniqueName(name, preset.id)
    preset.name = renamed
    sv.pendingCustomThemeName = ""
    refreshCustomControls()
    TP.msg(string.format("Theme renamed to '%s'. Save to keep the change.", renamed))
end

function TP.DeleteSelectedCustomTheme()
    -- Delete is intentionally unavailable outside an explicit edit session.
    local sv = TP.ThemeDraft
    local selected = getSelectedPreset()
    if not sv or not selected or selected.id == nil then
        TP.msg("Select a custom theme and press Edit before deleting it.")
        refreshCustomControls()
        return
    end

    local selectedId = tostring(selected.id)
    local deletedName = selected.name or "Custom theme"
    pushThemeUndo()

    -- Resolve the row again from the one authoritative draft collection.
    local themes = ensureCustomThemeList(sv)
    local selectedIndex
    for index, preset in ipairs(themes) do
        if preset and preset.id ~= nil and tostring(preset.id) == selectedId then
            selectedIndex = index
            break
        end
    end
    if not selectedIndex then
        TP.msg("The selected custom theme is no longer in this edit session.")
        refreshCustomControls()
        return
    end

    local removed = table.remove(themes, selectedIndex)
    deletedName = (removed and removed.name) or deletedName
    if #themes > 0 then
        local nextIndex = math.min(selectedIndex, #themes)
        sv.selectedCustomTheme = themes[nextIndex].id
        sv.theme = "custom"
    else
        sv.selectedCustomTheme = nil
        sv.theme = "dark"
    end

    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
    TP.msg(string.format("Custom theme '%s' deleted. Save to confirm or Discard to restore it.", deletedName))
end

local function setActiveTheme(selection)
    -- Selecting a theme only activates it. Editing is a separate, explicit action.
    -- Once Edit is pressed, stale dropdown callbacks are rejected until Save/Discard.
    if TP.ThemeDraft then
        TP.msg("Finish editing with Save or Discard before switching themes.")
        refreshCustomControls()
        return
    end
    local saved = TP.SV
    if not saved then return end

    local customId = type(selection) == "string" and selection:match("^custom:(.+)$") or nil
    if customId then
        if not findCustomThemeIn(saved, customId) then
            TP.msg("That custom theme is no longer available.")
            refreshCustomControls()
            return
        end
        if saved.theme == "custom" and tostring(saved.selectedCustomTheme) == tostring(customId) then
            return
        end
        saved.theme = "custom"
        saved.selectedCustomTheme = customId
    else
        if selection == "pink" then selection = "pinkDark" end -- legacy key migration
        local isBuiltIn = false
        for _, theme in ipairs(BUILT_IN_THEMES) do
            if theme.value == selection then isBuiltIn = true break end
        end
        selection = isBuiltIn and selection or "dark"
        if saved.theme == selection then return end
        saved.theme = selection
    end

    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
end

local function getQuickColor(colorKey)
    local preset = getSelectedPreset()
    local color = preset and preset.colors and preset.colors[colorKey]
    if type(color) ~= "table" then color = TP.UI:GetPalette()[colorKey] end
    return color[1] or 1, color[2] or 1, color[3] or 1
end

local function setQuickAccentColor(r, g, b)
    if not TP.ThemeDraft or not getSelectedPreset() then return end
    pushThemeUndo()
    local preset = getSelectedPreset()
    if not preset then return end
    preset.colors = preset.colors or {}
    TP.Themes:ApplyAccentColor(preset.colors, r, g, b)
    TP.Themes:InvalidateCustomPaletteCache()
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
end

local function setQuickSurfaceColor(r, g, b)
    if not TP.ThemeDraft or not getSelectedPreset() then return end
    pushThemeUndo()
    local preset = getSelectedPreset()
    if not preset then return end
    preset.colors = preset.colors or {}
    TP.Themes:ApplySurfaceColor(preset.colors, r, g, b)
    TP.Themes:InvalidateCustomPaletteCache()
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
end

local function buildQuickColorControl(name, tooltip, colorKey, reference, setFunc)
    local defaultColor = TP.UI:GetPalette()[colorKey] or TP.UI:GetBuiltInPalette("dark")[colorKey] or {1, 1, 1, 1}
    return {
        type = "colorpicker",
        name = name,
        tooltip = tooltip,
        width = "full",
        reference = reference,
        disabled = function() return not TP.ThemeDraft or getSelectedPreset() == nil end,
        default = {r = defaultColor[1], g = defaultColor[2], b = defaultColor[3]},
        getFunc = function() return getQuickColor(colorKey) end,
        setFunc = setFunc,
    }
end

local function buildColorControls(group)
    local controls = {}
    for _, field in ipairs(group.fields) do
        local colorKey = field.key
        local defaultColor = TP.UI:GetPalette()[colorKey] or TP.UI:GetBuiltInPalette("dark")[colorKey] or {1, 1, 1, 1}
        controls[#controls + 1] = {
            type = "colorpicker",
            name = field.name,
            tooltip = field.linked or "Individual override for this visual state. Save or discard your changes when finished.",
            width = "full",
            reference = "TrialPositionsCustomColor_" .. colorKey,
            disabled = function() return not TP.ThemeDraft or getSelectedPreset() == nil end,
            default = { r = defaultColor[1], g = defaultColor[2], b = defaultColor[3], a = defaultColor[4] or 1 },
            getFunc = function()
                local preset = getSelectedPreset()
                local color = preset and preset.colors and preset.colors[colorKey]
                if type(color) ~= "table" then
                    color = TP.UI:GetPalette()[colorKey] or TP.UI:GetBuiltInPalette("dark")[colorKey] or {1, 1, 1, 1}
                end
                return color[1] or 1, color[2] or 1, color[3] or 1, color[4] == nil and 1 or color[4]
            end,
            setFunc = function(r, g, b, a)
                if not TP.ThemeDraft or not getSelectedPreset() then return end
                pushThemeUndo()
                local preset = getSelectedPreset()
                if not preset then return end
                preset.colors = preset.colors or {}
                local color = { clampColor(r), clampColor(g), clampColor(b), clampColor(a) }
                preset.colors[colorKey] = color

                -- Base-role controls use the same linked derivation as Guided
                -- Adjustments. The remaining fields are explicit expert overrides.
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
                TP.Themes:InvalidateCustomPaletteCache()

                -- Changes remain pending until Save; refresh all linked swatches
                -- so the editor never displays stale values for derived roles.
                if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
                refreshCustomControls()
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
        version = TP.VERSION.display,
        registerForDefaults = false,
        registerForRefresh = true,
    }

    TP.settingsPanel = lam:RegisterAddonPanel(PANEL_ID, panelData)
    if not TP.settingsPanel then
        TP.settingsUnavailable = true
        return false
    end

    -- RegisterAddonPanel returned a panel; the earlier nil check exits when
    -- the optional settings library cannot create one.
    ZO_PostHookHandler(TP.settingsPanel, "OnShow", function()
        -- Opening the panel is not an edit. Draft/Undo/Redo are created
        -- lazily by the first real user change.
        if refreshCustomControls then refreshCustomControls() end
        if TP.UI and TP.UI.EnsureShown then TP.UI:EnsureShown() end
    end)

    local options = {
        { type = "header", name = "Appearance" },
        {
            type = "description",
            text = "Selecting a theme only activates it. To change a custom theme, select it and use Edit under My themes. Built-in designs can be copied first.",
        },
        {
            type = "dropdown",
            name = "Theme",
            tooltip = "Select one of the built-in designs or a saved custom theme.",
            choices = {"Midnight Slate", "Pearl Dawn", "Midnight Rose", "Strawberry Milk", "Aldmeri Gold", "Daggerfall Blue", "Ebonheart Red"},
            choicesValues = {"dark", "light", "pinkDark", "pinkLight", "dominionYellow", "covenantBlue", "pactRed"},
            getFunc = getThemeDropdownValue,
            setFunc = setActiveTheme,
            default = "dark",
            disabled = function() return TP.ThemeDraft ~= nil end,
            width = "full",
            scrollable = true,
            reference = "TrialPositionsThemeDropdown",
        },
        {
            type = "button", name = "Edit custom theme", tooltip = "Start editing the selected custom theme. Built-in designs must be copied first.",
            func = TP.EditSelectedCustomTheme, width = "half",
            disabled = function() return TP.ThemeDraft ~= nil or getSelectedPreset() == nil end,
            reference = "TrialPositionsThemeEditButton",
        },
        { type = "header", name = "Window" },
        {
            type = "slider",
            name = "Window opacity (%)",
            tooltip = "90% keeps the current default transparency. 100% makes the main window and popup surfaces fully opaque.",
            min = 10,
            max = 100,
            step = 1,
            decimals = 0,
            clampInput = true,
            getFunc = function() return (getWorkingSV() and tonumber(getWorkingSV().windowOpacity)) or 90 end,
            setFunc = function(value)
                value = math.max(10, math.min(100, math.floor((tonumber(value) or 90) + 0.5)))
                local current = getWorkingSV()
                if current and tonumber(current.windowOpacity) == value then return end
                if TP.ThemeDraft then
                    pushThemeUndo()
                    TP.ThemeDraft.windowOpacity = value
                else
                    -- Window opacity is a global preference, not part of a preset edit.
                    TP.SV.windowOpacity = value
                end
                if TP.UI and TP.UI.ApplyOpacity then TP.UI:ApplyOpacity() end
                if refreshCustomControls then refreshCustomControls() end
            end,
            default = 90,
            width = "full",
            reference = "TrialPositionsWindowOpacitySlider",
        },
        { type = "header", name = "My themes" },
        {
            type = "description",
            text = "Create a custom copy from the selected design, or rename and delete custom themes while an edit session is active.",
        },
        {
            type = "editbox",
            name = "Theme name",
            tooltip = "Enter a name for Create copy. While editing, enter a new name for Rename.",
            getFunc = function()
                if TP.ThemeDraft then return TP.ThemeDraft.pendingCustomThemeName or "" end
                return TP.PendingCustomThemeName or ""
            end,
            setFunc = function(value)
                value = TP.TrimText(value, 40)
                if TP.ThemeDraft then
                    TP.ThemeDraft.pendingCustomThemeName = value
                else
                    TP.PendingCustomThemeName = value
                end
                refreshCustomControls()
            end,
            default = "",
            maxChars = 40,
            width = "full",
            reference = "TrialPositionsCustomThemeName",
        },
        {
            type = "button", name = "Create copy", tooltip = "Create a custom copy of the currently selected design and enter edit mode.",
            func = TP.CreateCustomThemePreset, width = "half",
            disabled = function() return TP.ThemeDraft ~= nil or TP.TrimText(TP.PendingCustomThemeName or "") == "" end,
            reference = "TrialPositionsThemeCreateButton",
        },
        {
            type = "button", name = "Rename", tooltip = "Rename the selected custom theme. Requires Edit mode.",
            func = TP.RenameSelectedCustomTheme, width = "half",
            disabled = function() return not TP.ThemeDraft or getSelectedPreset() == nil or TP.TrimText(TP.ThemeDraft.pendingCustomThemeName or "") == "" end,
            reference = "TrialPositionsThemeRenameButton",
        },
        {
            type = "button", name = "Delete", tooltip = "Delete the selected custom theme. Requires Edit mode; Save confirms the deletion.",
            func = TP.DeleteSelectedCustomTheme, width = "half", isDangerous = true,
            disabled = function() return not TP.ThemeDraft or getSelectedPreset() == nil end,
            reference = "TrialPositionsThemeDeleteButton",
        },
        { type = "header", name = "Edit session" },
        {
            type = "description",
            text = "Edit a selected custom theme first. Undo and Redo keep up to three steps; Save commits your changes and Discard restores the previous version.",
        },
        {
            type = "button", name = "Undo", tooltip = "Undo the most recent change. Up to three steps are available.",
            func = TP.UndoThemeEdit, width = "half",
            disabled = function() return not TP.ThemeDraft or not TP.ThemeUndo or #TP.ThemeUndo == 0 end,
            reference = "TrialPositionsThemeUndoButton",
        },
        {
            type = "button", name = "Redo", tooltip = "Redo a change that was just undone. Up to three steps are available.",
            func = TP.RedoThemeEdit, width = "half",
            disabled = function() return not TP.ThemeDraft or not TP.ThemeRedo or #TP.ThemeRedo == 0 end,
            reference = "TrialPositionsThemeRedoButton",
        },
        {
            type = "button", name = "Save", tooltip = "Save and apply all pending appearance changes.",
            func = TP.SaveThemeEdits, width = "half",
            disabled = function() return not TP.ThemeDraft end,
            reference = "TrialPositionsThemeSaveButton",
        },
        {
            type = "button", name = "Discard", tooltip = "Discard all pending appearance changes and restore the saved appearance.",
            func = TP.DiscardThemeEdits, width = "half", isDangerous = true,
            disabled = function() return not TP.ThemeDraft end,
            reference = "TrialPositionsThemeDiscardButton",
        },
        { type = "header", name = "Quick customization" },
        {
            type = "description",
            text = "Create or select a custom theme to enable these controls. Related colors are adjusted together.",
        },
        buildQuickColorControl(
            "Window color",
            "Changes the main window and derives matching header/row surfaces, borders and readable base text together.",
            "background", "TrialPositionsCustomSurfaceColor", setQuickSurfaceColor
        ),
        buildQuickColorControl(
            "Accent color",
            "Applies one accent consistently to the header, selected assignments, navigation highlight, hover states and action icons.",
            "accent", "TrialPositionsCustomAccentColor", setQuickAccentColor
        ),
        { type = "header", name = "Advanced color settings" },
        {
            type = "description",
            text = "Four base roles define the design: Surface, Primary text, Accent and Alert. Related UI colors are generated automatically. Open Individual Overrides only for a deliberate exception. Changes remain pending until Save.",
        },
    }

    for _, group in ipairs(COLOR_GROUPS) do
        local groupControls = {}
        if group.description then
            groupControls[#groupControls + 1] = {
                type = "description",
                text = group.description,
            }
        end
        for _, control in ipairs(buildColorControls(group)) do
            groupControls[#groupControls + 1] = control
        end
        options[#options + 1] = {
            type = "submenu",
            name = group.name,
            controls = groupControls,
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

    -- Opening Settings only displays the current appearance. Do not create a
    -- pending transaction until the user actually changes something.
    if refreshCustomControls then refreshCustomControls() end
    if TP.UI and TP.UI.EnsureShown then TP.UI:EnsureShown() end

    local lam = LibAddonMenu2
    if lam and type(lam.OpenToPanel) == "function" then
        lam:OpenToPanel(TP.settingsPanel)
    else
        TP.msg("Open Settings > Add-ons > TrialPositions to change the panel appearance.")
    end
end
