-- TrialPositions_Theme_Model.lua
-- Theme editing, undo/redo, persistence and preset selection.

TrialPositions = TrialPositions or {}
local TP = TrialPositions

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

local function apply_theme_change()
    if TP.UI and TP.UI.window and TP.UI.ApplyTheme then
        TP.UI:ApplyTheme()
    elseif refreshCustomControls then
        refreshCustomControls()
    end
end

local function getWorkingSV()

    return TP.ThemeDraft or TP.SV
end

local function isThemeRecord(preset)
    if type(preset) ~= "table" then return false end
    local idType = type(preset.id)
    return (idType == "string" or idType == "number") and tostring(preset.id) ~= ""
end

local function findCustomThemeIn(sv, themeId)
    if not sv or type(sv.customThemes) ~= "table" or themeId == nil then return nil end
    local wantedId = tostring(themeId)
    for _, preset in ipairs(sv.customThemes) do
        if isThemeRecord(preset) and tostring(preset.id) == wantedId then
            return preset
        end
    end
    return nil
end

local function ensureCustomThemeList(sv)
    if not sv then return nil end
    if type(sv.customThemes) ~= "table" then

        sv.customThemes = {}
    end
    return sv.customThemes
end

local function createThemeDraftFromSavedVariables()
    local saved = TP.SV
    if not saved then return nil end

    local savedThemes = saved.customThemes
    return {
        theme = saved.theme or "dark",
        selectedCustomTheme = saved.selectedCustomTheme,
        customThemes = type(savedThemes) == "table" and deepCopy(savedThemes) or {},
        nextCustomThemeId = TP.SafeIdCounter(saved.nextCustomThemeId),
        pendingCustomThemeName = type(saved.pendingCustomThemeName) == "string"
            and saved.pendingCustomThemeName or "",
    }
end

local function beginThemeEdit()
    if not TP.SV then return nil end
    if not TP.ThemeDraft then
        TP.ThemeDraft = createThemeDraftFromSavedVariables()
        TP.ThemeDraft.pendingCustomThemeName = ""
        TP.PendingCustomThemeName = ""
        TP.ThemeUndo = {}
        TP.ThemeRedo = {}
    end
    ensureCustomThemeList(TP.ThemeDraft)
    if TP.ThemeDraft.nextCustomThemeId == nil then
        TP.ThemeDraft.nextCustomThemeId = TP.SafeIdCounter(TP.SV.nextCustomThemeId)
    end

    return TP.ThemeDraft
end

function TP.EditSelectedCustomTheme()
    if TP.ThemeDraft then return end
    if TP.AppearanceWindow and TP.AppearanceWindow.nameEdit
        and TP.AppearanceWindow.nameEdit.ClearFocus then
        TP.AppearanceWindow.nameEdit:ClearFocus()
    end
    local selected = getSelectedPreset()
    if not selected then
        TP.NotifyWarning(nil, "Select a custom theme before editing it.")
        refreshCustomControls()
        return
    end
    beginThemeEdit()
    refreshCustomControls()
    TP.NotifyInfo(string.format("Editing '%s'. Save or discard to finish.", selected.name or "Custom theme"))
end

-- Copy only the selected preset; other presets are shared with history.
-- Shared presets must not be modified in place.
local function snapshot_draft(draft)
    local copy = {}
    for key, value in pairs(draft) do copy[key] = value end
    local items = {}
    local selected = findCustomThemeIn(draft, draft.selectedCustomTheme)
    for i, preset in pairs(draft.customThemes) do
        items[i] = preset == selected and deepCopy(preset) or preset
    end
    copy.customThemes = items
    return copy
end

local function pushThemeUndo()
    local draft = beginThemeEdit()
    if not draft then return nil end
    TP.ThemeUndo = TP.ThemeUndo or {}
    TP.ThemeRedo = TP.ThemeRedo or {}
    TP.ThemeUndo[#TP.ThemeUndo + 1] = snapshot_draft(draft)
    while #TP.ThemeUndo > 3 do table.remove(TP.ThemeUndo, 1) end

    -- Starting a new edit invalidates redo history.
    TP.ThemeRedo = {}
    return draft
end

-- Transfer draft ownership between history stacks without copying.
local function move_history(source, destination)
    if not TP.ThemeDraft or not source or #source == 0 then return end
    destination[#destination + 1] = TP.ThemeDraft
    if #destination > 3 then table.remove(destination, 1) end
    TP.ThemeDraft = table.remove(source)
    apply_theme_change()
end

function TP.UndoThemeEdit()
    if not TP.ThemeDraft then return end
    TP.ThemeRedo = TP.ThemeRedo or {}
    move_history(TP.ThemeUndo, TP.ThemeRedo)
end

function TP.RedoThemeEdit()
    if not TP.ThemeDraft then return end
    TP.ThemeUndo = TP.ThemeUndo or {}
    move_history(TP.ThemeRedo, TP.ThemeUndo)
end

function TP.SaveThemeEdits()
    if not TP.ThemeDraft or not TP.SV then return end

    local draft = TP.ThemeDraft

    TP.SV.theme = draft.theme or TP.SV.theme or "dark"
    if type(draft.customThemes) == "table" then
        TP.SV.customThemes = deepCopy(draft.customThemes)
    end
    TP.SV.selectedCustomTheme = draft.selectedCustomTheme
    TP.SV.nextCustomThemeId = TP.SafeIdCounter(draft.nextCustomThemeId or TP.SV.nextCustomThemeId)

    TP.SV.pendingCustomThemeName = ""
    TP.PendingCustomThemeName = ""

    TP.ThemeDraft, TP.ThemeUndo, TP.ThemeRedo = nil, nil, nil
    apply_theme_change()
    TP.NotifySuccess("Appearance changes saved.")
end

function TP.DiscardThemeEdits()
    if not TP.ThemeDraft then return end
    TP.ThemeDraft, TP.ThemeUndo, TP.ThemeRedo = nil, nil, nil
    TP.PendingCustomThemeName = ""
    apply_theme_change()
    TP.NotifySuccess("Appearance changes discarded.")
end

local ADVANCED_COLOR_FIELDS = {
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
    { key = "missingText", name = "Missing / offline / dead status" },
    { key = "lockedText", name = "Locked assignment text override" },
}

local BUILT_IN_THEMES = {

    { name = "Midnight Slate", value = "dark" },
    { name = "Tamriel Classic", value = "tamrielClassic" },
    { name = "Midnight Rose", value = "pinkDark" },
    { name = "Aldmeri Gold", value = "dominionYellow" },
    { name = "Daggerfall Blue", value = "covenantBlue" },
    { name = "Arcane Amethyst", value = "arcaneAmethyst" },
    { name = "Ebonheart Red", value = "pactRed" },
    { name = "Pearl Dawn", value = "light" },
    { name = "Tamriel Ivory", value = "tamrielIvory" },
    { name = "Strawberry Milk", value = "pinkLight" },
    { name = "Aldmeri Parchment", value = "imperialParchment" },
    { name = "Daggerfall Dawn", value = "glacialPearl" },
    { name = "Amethyst Dawn", value = "amethystDawn" },
    { name = "Ebonheart Dawn", value = "pactDawn" },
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
    local workingSV = getWorkingSV()
    local themes = workingSV and type(workingSV.customThemes) == "table"
        and workingSV.customThemes or {}
    for _, preset in ipairs(themes) do
        if isThemeRecord(preset) and preset.id ~= excludedId and type(preset.name) == "string" then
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

refreshCustomControls = function()
    if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
end

function TP.CreateCustomThemePreset()
    if TP.ThemeDraft then
        TP.NotifyWarning("TP-THEME-001")
        return
    end
    local name = TP.TrimText(TP.PendingCustomThemeName or "")
    if name == "" then
        TP.NotifyWarning(nil, "Enter a name for the new custom theme first.")
        return
    end
    name = TP.TrimText(name, 40)

    local sv = beginThemeEdit()
    if not sv then return end

    TP.ThemeUndo = { snapshot_draft(sv) }
    TP.ThemeRedo = {}
    local themes = ensureCustomThemeList(sv)
    sv.nextCustomThemeId = TP.SafeIdCounter(sv.nextCustomThemeId)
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
    apply_theme_change()
    TP.NotifySuccess(string.format("Custom theme '%s' created. Save to keep it, or Discard to undo it.", preset.name))
end

function TP.RenameSelectedCustomTheme()
    local sv = TP.ThemeDraft
    local selected = getSelectedPreset()
    if not sv or not selected then
        TP.NotifyWarning(nil, "Select a custom theme and press Edit before renaming it.")
        return
    end
    local name = TP.TrimText(sv.pendingCustomThemeName or "")
    if name == "" then
        TP.NotifyWarning(nil, "Enter the new theme name first.")
        return
    end
    name = TP.TrimText(name, 40)
    local selectedId = tostring(selected.id)

    pushThemeUndo()
    local preset = findCustomThemeIn(sv, selectedId)
    if not preset then
        TP.NotifyWarning(nil, "This custom theme is no longer available in the current edit. Cancel the edit and try again.")
        refreshCustomControls()
        return
    end
    local renamed = makeUniqueName(name, preset.id)
    preset.name = renamed
    sv.pendingCustomThemeName = ""
    refreshCustomControls()
    TP.NotifySuccess(string.format("Theme renamed to '%s' in the current edit. Save to keep the change.", renamed))
end

local function setActiveTheme(selection)

    if TP.ThemeDraft then
        TP.NotifyWarning("TP-THEME-001")
        refreshCustomControls()
        return
    end
    local saved = TP.SV
    if not saved then return end

    local customId = type(selection) == "string" and selection:match("^custom:(.+)$") or nil
    if customId then
        if not findCustomThemeIn(saved, customId) then
            TP.NotifyWarning(nil, "That custom theme is no longer available. Refresh the theme list and try again.")
            refreshCustomControls()
            return
        end
        if saved.theme == "custom" and tostring(saved.selectedCustomTheme) == tostring(customId) then
            return
        end
        saved.theme = "custom"
        saved.selectedCustomTheme = customId
    else
        if selection == "pink" then selection = "pinkDark" end
        if not TP.Themes:IsBuiltIn(selection) then selection = "dark" end
        if saved.theme == selection then return end
        saved.theme = selection
    end

    apply_theme_change()
end

TP.ThemeModel = {
    deepCopy = deepCopy,
    refreshCustomControls = refreshCustomControls,
    getSelectedPreset = getSelectedPreset,
    apply_theme_change = apply_theme_change,
    getWorkingSV = getWorkingSV,
    isThemeRecord = isThemeRecord,
    findCustomThemeIn = findCustomThemeIn,
    ensureCustomThemeList = ensureCustomThemeList,
    pushThemeUndo = pushThemeUndo,
    ADVANCED_COLOR_FIELDS = ADVANCED_COLOR_FIELDS,
    BUILT_IN_THEMES = BUILT_IN_THEMES,
    clampColor = clampColor,
    makeUniqueName = makeUniqueName,
    setActiveTheme = setActiveTheme,
}
