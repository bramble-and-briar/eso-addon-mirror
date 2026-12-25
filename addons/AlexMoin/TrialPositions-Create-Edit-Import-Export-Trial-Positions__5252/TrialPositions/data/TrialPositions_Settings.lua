-- TrialPositions_Settings.lua
-- Appearance settings and unlimited, user-saved custom theme presets.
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
local setControlPosition
local openThemeOrganizer
local openThemeExportPicker
local resolveAppearanceScrollControls
local scheduleAppearancePreviewBuild
local themeManagerControlSerial = 0
local appearanceWindowSerial = 0

local function refreshThemeHistoryButtons()
    if refreshCustomControls then refreshCustomControls() end
end

local function getWorkingSV()
    -- While editing, the draft is the single source of truth. Never merge
    -- SavedVariables back into it: that can resurrect deleted presets and
    -- expose presets whose colors are not present in the active draft.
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
        TP.ThemeDraft.nextCustomThemeId = math.max(1, tonumber(TP.SV.nextCustomThemeId) or 1)
    end
    -- Explicit edit transaction: lock design selection while the draft is active.
    refreshThemeHistoryButtons()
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

local function pushThemeUndo(skipRefresh)
    local draft = beginThemeEdit()
    if not draft then return nil end
    TP.ThemeUndo = TP.ThemeUndo or {}
    TP.ThemeRedo = TP.ThemeRedo or {}
    TP.ThemeUndo[#TP.ThemeUndo + 1] = deepCopy(draft)
    while #TP.ThemeUndo > 3 do table.remove(TP.ThemeUndo, 1) end
    -- A new edit starts a new history branch, so old redo states are no longer valid.
    TP.ThemeRedo = {}
    if not skipRefresh then refreshThemeHistoryButtons() end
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
    -- A partially typed name is only an input candidate; only the explicit
    -- Rename action changes a preset name, so never persist an unused candidate.
    TP.SV.pendingCustomThemeName = ""
    TP.PendingCustomThemeName = ""

    -- Window opacity is a global UI preference, not part of a theme draft.
    -- It is saved immediately by the slider and must not be reverted by Save/Discard.
    TP.ThemeDraft, TP.ThemeUndo, TP.ThemeRedo = nil, nil, nil
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
    TP.NotifySuccess("Appearance changes saved.")
end

function TP.DiscardThemeEdits()
    if not TP.ThemeDraft then return end
    TP.ThemeDraft, TP.ThemeUndo, TP.ThemeRedo = nil, nil, nil
    TP.PendingCustomThemeName = ""
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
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
    -- Gallery order is stable within each brightness column. Dark and light
    -- variants are intentionally grouped in corresponding family order.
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


-- Portable TrialPositions Design (TPD) bundle exchange.
-- TPD intentionally mirrors TPA's chat-safe record framing, canonical checksum,
-- bounded ASCII payload and transactional import, but transfers palettes only.
local TPD_TRANSFER_MAX_CHARS = TP.TPA_TRANSFER_LIMITS and TP.TPA_TRANSFER_LIMITS.maxChars or 28000
local TPD_IMPORT_EDIT_MAX_CHARS = TPD_TRANSFER_MAX_CHARS + 1
local TPD_TRANSFER_VERSION = 1
local TPD_MAX_THEMES_PER_BUNDLE = 50
local TPD_REQUIRED_COLORS = {"background", "accent", "text", "clearText"}

local function tpdChecksum(value)
    local checksum = 0
    for index = 1, #value do
        checksum = (checksum * 31 + string.byte(value, index)) % 2147483647
    end
    return string.format("%08X", checksum)
end

local function tpdHexEncode(value)
    local out = {}
    for index = 1, #value do
        out[index] = string.format("%02X", string.byte(value, index))
    end
    return table.concat(out)
end

local function tpdHexDecode(value)
    if type(value) ~= "string" or #value == 0 or (#value % 2) ~= 0 or value:find("[^%x]") then
        return nil
    end
    local out = {}
    for index = 1, #value, 2 do
        out[#out + 1] = string.char(tonumber(value:sub(index, index + 1), 16))
    end
    return table.concat(out)
end

local function getAllowedThemeColorKeys()
    local allowed, keys = {}, {}
    local palette = TP.UI and TP.UI.GetBuiltInPalette and TP.UI:GetBuiltInPalette("dark") or nil
    if type(palette) ~= "table" then return allowed, keys end
    for key, value in pairs(palette) do
        if type(key) == "string" and key ~= "editSelection" and type(value) == "table"
            and type(value[1]) == "number" and type(value[2]) == "number"
            and type(value[3]) == "number" then
            allowed[key] = true
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    return allowed, keys
end

local function resolveTPDExportSelection(selection, sv)
    if type(selection) ~= "string" then
        return nil, "Select a valid custom design to export."
    end

    -- Enforce the policy at the data boundary too: UI filtering alone is not
    -- sufficient because this function is also callable by every export path.
    if selection:match("^builtin:") then
        return nil, "Built-in designs cannot be exported. Create a custom copy first."
    end

    local kind, id = selection:match("^(custom):(.+)$")
    if kind == "custom" then
        local preset = findCustomThemeIn(sv, id)
        if preset and type(preset.colors) == "table" then
            return TP.TrimText(preset.name or "Custom design", 40), preset.colors
        end
    end
    return nil, "A selected custom design no longer exists. Refresh the Appearance window and try again."
end

function TP.GetAllThemeExportSelections()
    local selections, seen = {}, {}
    if TP.ThemeDraft then return selections end
    local sv = TP.SV
    local presets = sv and sv.customThemes
    if type(presets) ~= "table" then return selections end

    for _, preset in ipairs(presets) do
        if isThemeRecord(preset) then
            local id = tostring(preset.id)
            if not seen[id] then
                seen[id] = true
                selections[#selections + 1] = "custom:" .. id
            end
        end
    end
    return selections
end

function TP.ExportCustomThemes(selections)
    if TP.ThemeDraft then
        return nil, "Save or discard the current design edit before exporting designs."
    end
    local sv = TP.SV
    if type(selections) ~= "table" then
        return nil, "Select at least one saved custom design to export."
    end

    local selectionCount = 0
    for key, selection in pairs(selections) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            return nil, "The export selection must be a sequential list."
        end
        selectionCount = selectionCount + 1
        if type(selection) ~= "string" or selection == "" then
            return nil, "The export selection contains an invalid entry."
        end
        if selection:match("^builtin:") then
            return nil, "Built-in designs cannot be exported. Create a custom copy first."
        end
        if not selection:match("^custom:.+") then
            return nil, "Only saved custom designs can be exported."
        end
    end
    if selectionCount == 0 or selectionCount ~= #selections then
        return nil, "Select at least one saved custom design to export using a sequential list."
    end
    if selectionCount > TPD_MAX_THEMES_PER_BUNDLE then
        return nil, "A TPD bundle can contain at most " .. tostring(TPD_MAX_THEMES_PER_BUNDLE) .. " designs."
    end

    local _, keys = getAllowedThemeColorKeys()
    if #keys == 0 then return nil, "The theme palette is not available right now." end

    local lines = {"TPD", "BUNDLE;" .. tostring(TPD_TRANSFER_VERSION)}
    local uniqueSelections, seenSelections = {}, {}
    for _, selection in ipairs(selections) do
        if type(selection) ~= "string" or selection == "" then
            return nil, "The export selection contains an invalid entry."
        end
        if not seenSelections[selection] then
            seenSelections[selection] = true
            uniqueSelections[#uniqueSelections + 1] = selection
        end
    end
    if #uniqueSelections == 0 then return nil, "Select at least one saved custom design to export." end
    if #uniqueSelections > TPD_MAX_THEMES_PER_BUNDLE then
        return nil, "A TPD bundle can contain at most " .. tostring(TPD_MAX_THEMES_PER_BUNDLE) .. " designs."
    end

    lines[#lines + 1] = "THEMES;" .. tostring(#uniqueSelections)
    for _, selection in ipairs(uniqueSelections) do
        local name, colors = resolveTPDExportSelection(selection, sv)
        if not name or type(colors) ~= "table" then
            return nil, name or "The selected design could not be read."
        end
        name = TP.TrimText(name, 40)
        if name == "" then return nil, "A selected design has no valid name." end
        lines[#lines + 1] = "THEME;" .. tpdHexEncode(name)

        local exported = {}
        for _, key in ipairs(keys) do
            local color = colors[key]
            if color ~= nil then
                if type(color) ~= "table" then
                    return nil, "The selected design contains an invalid color entry: " .. key
                end
                local channels = {}
                for channel = 1, 4 do
                    local value = tonumber(color[channel])
                    if channel == 4 and value == nil then value = 1 end
                    if not value or value ~= value or value < 0 or value > 1 then
                        return nil, "The selected design contains an invalid color value: " .. key
                    end
                    channels[channel] = string.format("%.4f", value)
                end
                lines[#lines + 1] = "COLOR;" .. key .. ";" .. table.concat(channels, ";")
                exported[key] = true
            end
        end
        for _, key in ipairs(TPD_REQUIRED_COLORS) do
            if not exported[key] then
                return nil, "The selected design is missing a required color: " .. key
            end
        end
    end

    local payload = table.concat(lines, "\n")
    local code = payload .. "\nCHECK;" .. tpdChecksum(payload)
    if #code > TPD_TRANSFER_MAX_CHARS then
        return nil, "This TPD bundle is too large to share. Export fewer designs at once."
    end
    return code, #uniqueSelections
end

local function normalizeTPDInput(code)
    if type(code) ~= "string" then return nil, "Paste a complete TPD design bundle first." end
    -- Match TPA's native EditBox ceiling and detect the +1 truncation sentinel.
    if #code > TPD_TRANSFER_MAX_CHARS then
        return nil, "This TPD bundle is too large to import. Export fewer designs at once."
    end
    if TP.TrimText(code, TPD_TRANSFER_MAX_CHARS + 1) == "" then
        return nil, "Paste a complete TPD design bundle first."
    end

    -- Same normalization as TPA: chat/clipboard clients may flatten line breaks,
    -- convert spaces, add a BOM/zero-width characters, or wrap Markdown fences.
    code = code:gsub("\r\n", "\n"):gsub("\r", "\n")
    code = code:gsub("\194\160", " ") -- non-breaking spaces
    code = code:gsub("\226\128\139", "") -- zero-width spaces
    code = code:gsub("^\239\187\191", "") -- UTF-8 BOM
    code = code:gsub("^%s*```[%w_-]*%s*", "")
    code = code:gsub("%s*```%s*$", "")
    -- TPD never emits ESO rich-text markup. Strip wrappers if a chat client
    -- copied the code from a colored chat message; all payload data is ASCII HEX.
    code = code:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")

    -- Restore canonical record boundaries when chat removed every newline.
    code = code:gsub("^(%s*TPD)(BUNDLE;[0-9]+)", "%1\n%2")
    code = code:gsub("BUNDLE;([0-9]+)THEMES;", "BUNDLE;%1\nTHEMES;")
    code = code:gsub("THEMES;", "\nTHEMES;")
    code = code:gsub("THEME;", "\nTHEME;")
    code = code:gsub("COLOR;", "\nCOLOR;")
    code = code:gsub("CHECK;", "\nCHECK;")

    local lines = {}
    for record in code:gmatch("%S+") do
        lines[#lines + 1] = record
    end
    return lines
end

local function parseTPDCode(code)
    if type(code) == "string" then
        local prefix = code:sub(1, 128)
        prefix = prefix:gsub("^\239\187\191", "")
        prefix = prefix:gsub("^%s*```[%w_-]*%s*", "")
        local isAssignmentBundle = prefix:match("^%s*TPA[%sB]") ~= nil
            or prefix:match("^%s*TPCA4[%sB]") ~= nil
        if isAssignmentBundle then
            return nil, "This is an assignment export, not an Appearance design. Nothing was imported. Open Your Assignments and choose Import there."
        end
    end
    local lines, normalizeError = normalizeTPDInput(code)
    if not lines then return nil, normalizeError end
    if lines[1] == "TPA" or lines[1] == "TPCA4" then
        return nil, "This is an assignment export, not an Appearance design. Nothing was imported. Open Your Assignments and choose Import there."
    end
    if #lines < 8 or lines[1] ~= "TPD" then
        return nil, "This is not a valid TrialPositions Design (TPD) bundle."
    end

    local bundleVersion = lines[2] and lines[2]:match("^BUNDLE;(%d+)$")
    if bundleVersion ~= tostring(TPD_TRANSFER_VERSION) then
        return nil, "This TPD bundle uses an unsupported format version."
    end
    local declaredCount = lines[3] and lines[3]:match("^THEMES;(%d+)$")
    declaredCount = tonumber(declaredCount)
    if not declaredCount or declaredCount < 1 or declaredCount > TPD_MAX_THEMES_PER_BUNDLE then
        return nil, "The TPD bundle has an invalid design count."
    end

    local check = lines[#lines] and lines[#lines]:match("^CHECK;([%x]+)$")
    if not check or #check ~= 8 then
        return nil, "The TPD bundle is incomplete or has no checksum."
    end
    local payloadLines = {}
    for index = 1, #lines - 1 do payloadLines[index] = lines[index] end
    local payload = table.concat(payloadLines, "\n")
    if tpdChecksum(payload) ~= string.upper(check) then
        return nil, "The TPD checksum does not match. Please copy the complete code again."
    end

    local allowed, allowedKeys = getAllowedThemeColorKeys()
    if #allowedKeys == 0 then return nil, "The theme palette is not available right now." end
    local imported, index, totalColorRecords = {}, 4, 0
    while index < #lines do
        local nameHex = (lines[index] or ""):match("^THEME;([%x]+)$")
        local decodedName = nameHex and tpdHexDecode(nameHex) or nil
        if not decodedName then
            return nil, "The TPD bundle contains an invalid design name."
        end
        local name = TP.TrimText(decodedName, 40)
        if name == "" or #decodedName > 40 then
            return nil, "The TPD bundle contains an invalid design name."
        end
        index = index + 1

        local colors, seen = {}, {}
        while index < #lines and not (lines[index] or ""):match("^THEME;") do
            local key, red, green, blue, alpha = (lines[index] or ""):match(
                "^COLOR;([%w_]+);([%d%.]+);([%d%.]+);([%d%.]+);([%d%.]+)$")
            if not key or not allowed[key] or seen[key] then
                return nil, "A TPD design contains an unknown, malformed or duplicate color entry."
            end
            local values = {tonumber(red), tonumber(green), tonumber(blue), tonumber(alpha)}
            for channel = 1, 4 do
                local value = values[channel]
                if not value or value ~= value or value < 0 or value > 1 then
                    return nil, "A TPD design contains a color channel outside the 0–1 range."
                end
            end
            seen[key] = true
            colors[key] = values
            totalColorRecords = totalColorRecords + 1
            if totalColorRecords > TPD_MAX_THEMES_PER_BUNDLE * #allowedKeys then
                return nil, "The TPD bundle contains too many color records."
            end
            index = index + 1
        end
        for _, key in ipairs(TPD_REQUIRED_COLORS) do
            if not seen[key] then
                return nil, "The TPD design is missing a required color: " .. key
            end
        end
        imported[#imported + 1] = {name = name, colors = colors}
        if #imported > TPD_MAX_THEMES_PER_BUNDLE then
            return nil, "The TPD bundle contains too many designs."
        end
    end

    if #imported ~= declaredCount then
        return nil, "The TPD design count does not match the bundle contents."
    end
    if #imported == 0 then return nil, "The TPD bundle contains no designs." end
    return {format = "TPD", themes = imported}
end

function TP.ImportCustomThemes(code)
    -- Parse and validate the complete bundle before touching SavedVariables.
    -- Imports are completed transfer actions and therefore commit immediately;
    -- they do not join the color-edit Save/Discard transaction.
    local source, parseError = parseTPDCode(code)
    if not source then return false, parseError end
    if TP.ThemeDraft then
        return false, "Finish the current design edit with Save or Discard before importing designs."
    end
    if not TP.SV then return false, "Appearance settings are not ready. Please try again." end

    local stagedThemes = type(TP.SV.customThemes) == "table" and deepCopy(TP.SV.customThemes) or {}
    local savedTrash = type(TP.SV.customThemeTrash) == "table" and TP.SV.customThemeTrash or {}
    local stagedNextId = math.max(1, tonumber(TP.SV.nextCustomThemeId) or 1)
    local importedNames, lastId = {}, nil

    local function uniqueName(baseName)
        local used = {}
        for _, preset in ipairs(stagedThemes) do
            if isThemeRecord(preset) and type(preset.name) == "string" then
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

    for _, incoming in ipairs(source.themes) do
        local id = "tp_theme_" .. tostring(stagedNextId)
        local idUsed = true
        while idUsed do
            idUsed = false
            for _, existing in ipairs(stagedThemes) do
                if isThemeRecord(existing) and tostring(existing.id) == id then
                    idUsed = true
                    break
                end
            end
            if not idUsed then
                for _, trashed in ipairs(savedTrash) do
                    if isThemeRecord(trashed) and tostring(trashed.id) == id then
                        idUsed = true
                        break
                    end
                end
            end
            if idUsed then stagedNextId = stagedNextId + 1; id = "tp_theme_" .. tostring(stagedNextId) end
        end
        stagedNextId = stagedNextId + 1
        local safeName = uniqueName(incoming.name)
        stagedThemes[#stagedThemes + 1] = {id = id, name = safeName, colors = deepCopy(incoming.colors)}
        importedNames[#importedNames + 1] = safeName
        lastId = id
    end

    -- One commit point: all designs are saved together or none are.
    TP.SV.customThemes = stagedThemes
    TP.SV.customThemeTrash = savedTrash
    TP.SV.nextCustomThemeId = stagedNextId
    TP.SV.selectedCustomTheme = lastId
    TP.SV.theme = "custom"
    TP.SV.pendingCustomThemeName = ""
    TP.PendingCustomThemeName = ""
    if TP.Themes and TP.Themes.InvalidateCustomPaletteCache then TP.Themes:InvalidateCustomPaletteCache() end
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
    TP.NotifySuccess(string.format("Imported and saved %d design%s.", #importedNames, #importedNames == 1 and "" or "s"))
    return true, #importedNames, importedNames
end

local TPD_TRANSFER_LIMITS = {
    maxChars = TPD_TRANSFER_MAX_CHARS,
    importEditMaxChars = TPD_IMPORT_EDIT_MAX_CHARS,
    maxThemes = TPD_MAX_THEMES_PER_BUNDLE,
}
TP.TPD_TRANSFER_LIMITS = TPD_TRANSFER_LIMITS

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
    -- Selecting a theme only activates it. Editing is a separate, explicit action.
    -- Once Edit is pressed, stale dropdown callbacks are rejected until Save/Discard.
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
    -- Match the theme system's simple luminance threshold as a fallback for
    -- older/custom palette shapes that do not carry a typography tag.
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

    pushThemeUndo(true)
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

    TP.Themes:InvalidateCustomPaletteCache()
    if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
    refreshCustomControls()
    return true
end

local APPEARANCE_WINDOW_DEFAULT_DRAW_LEVEL = 9500

local function setAppearanceWindowBelowNativeDialog(belowDialog)
    local window = TP.AppearanceWindow
    if not window then return end

    if belowDialog then
        -- The native ESO COLOR_PICKER is a ZO_Dialog. TrialPositions creates
        -- its appearance editor as a high-level independent top-level window;
        -- its 9500 overlay draw level can therefore cover the native dialog.
        -- Lower only this editor while the shared picker is active.
        if window.SetDrawTier and DT_LOW then window:SetDrawTier(DT_LOW) end
        if window.SetDrawLayer and DL_CONTROLS then window:SetDrawLayer(DL_CONTROLS) end
        if window.SetDrawLevel then window:SetDrawLevel(0) end
    else
        -- Restore the exact high-overlay placement used by UI:CreateChildWindow.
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
    -- Preserve the owner through the native dialog's close transition. The
    -- dialog callback runs before ESO releases the modal scene, so restore on
    -- a finite, one-shot ScriptEventManager update after that transition.
    if ui then ui.nativeModalChildWindow = window end

    local function onColorPickerClosed(red, green, blue, alpha)
        -- ESO invokes the callback for both Accept and Cancel. Both paths keep
        -- the owning Appearance editor; Cancel returns the original color.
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

    -- COLOR_PICKER and Show are verified native ESO keyboard UI objects in the
    -- supplied 12.1.7 source. Do not mask an unexpected host/API failure.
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

local function createAppearanceLabel(parent, text, x, y, width, height, font, color, alignment)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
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
    -- Keep each theme card bound to its own palette. Hover callbacks run later,
    -- after the current active theme may have changed, so the active palette is
    -- not a reliable fallback for a card that previews a different design.
    palette = palette or button.tpPalette or getAppearancePalette()
    local bgColor, edgeColor, textColor
    if state == "active" or state == "primary" then
        bgColor, edgeColor, textColor = palette.activeRow or palette.row,
            (state == "primary" and (palette.accent or palette.activeEdge) or palette.activeEdge) or palette.rowEdge,
            palette.text
    elseif state == "danger" then
        -- Destructive actions stay visually restrained but remain distinguishable
        -- in both light and dark palettes through the theme's alert color.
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

local function createAppearanceButton(parent, text, x, y, width, height, callback, options)
    options = options or {}
    local button = WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    button:SetDimensions(width, height)
    button:SetEnabled(true)
    button:SetMouseEnabled(true)
    button:SetAlpha(1)
    button.tpDisabled = false
    if button.SetClickSound then button:SetClickSound("Click") end

    local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
    bg:SetAnchorFill(button)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    button.bg = bg

    local label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
    label:SetAnchor(TOPLEFT, button, TOPLEFT, options.labelInset or 8, 0)
    label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -(options.rightInset or 6), 0)
    label:SetFont(options.font or TP.GetThemedFont("MEDIUM_FONT", 13))
    label:SetText(text or "")
    label:SetHorizontalAlignment(options.alignment or TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    button.label = label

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
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside and not control.tpDisabled and callback then
            callback(control)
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


local function openThemeTransferWindow(mode, selectedThemes, preparedExportCode, preparedExportCount)
    local appearance = TP.AppearanceWindow
    if not TP.UI or not TP.UI.CreateChildWindow then return end
    local dialog = TP.ThemeTransferWindow
    if not dialog then
        dialog = TP.UI:CreateChildWindow("TrialPositionsThemeTransferWindow")
        TP.ThemeTransferWindow = dialog
        dialog:SetDimensions(640, 620)
        dialog:SetMovable(true)
        dialog:SetMouseEnabled(true)
        dialog:SetClampedToScreen(true)
        dialog:ClearAnchors()
        dialog:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

        local palette = getAppearancePalette()
        local bg = WINDOW_MANAGER:CreateControl(nil, dialog, CT_BACKDROP)
        bg:SetAnchorFill(dialog)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        dialog.bg = bg
        local header = WINDOW_MANAGER:CreateControl(nil, dialog, CT_BACKDROP)
        header:SetAnchor(TOPLEFT, dialog, TOPLEFT, 0, 0)
        header:SetDimensions(640, 38)
        header:SetEdgeTexture(nil, 1, 1, 1)
        dialog.header = header
        dialog.headerLabel = createAppearanceLabel(header, "SHARE DESIGNS", 14, 0, 612, 38,
            TP.GetThemedFont("BOLD_FONT", 15), palette.title)
        dialog.instruction = createAppearanceLabel(dialog, "", 18, 48, 604, 38,
            TP.GetPlainThemedFont("ZoFontGame"), palette.text)
        dialog.sizeLabel = createAppearanceLabel(dialog, "", 18, 88, 604, 22,
            TP.GetPlainThemedFont("ZoFontGameSmall"), palette.section)

        local editBackdrop = WINDOW_MANAGER:CreateControl(nil, dialog, CT_BACKDROP)
        editBackdrop:SetAnchor(TOPLEFT, dialog, TOPLEFT, 18, 116)
        editBackdrop:SetDimensions(604, 418)
        editBackdrop:SetEdgeTexture(nil, 1, 1, 1)
        dialog.editBackdrop = editBackdrop
        local edit = WINDOW_MANAGER:CreateControl(nil, dialog, CT_EDITBOX)
        edit:SetAnchor(TOPLEFT, dialog, TOPLEFT, 24, 120)
        edit:SetDimensions(592, 410)
        edit:SetFont(TP.GetPlainThemedFont("ZoFontGame"))
        edit:SetMaxInputChars(TPD_IMPORT_EDIT_MAX_CHARS)
        edit:SetMultiLine(true)
        if edit.SetNewLineEnabled then edit:SetNewLineEnabled(true) end
        if edit.SetCopyEnabled then edit:SetCopyEnabled(true) end
        edit:SetMouseEnabled(true)
        edit.tpKeyboardAllowed = true
        edit:SetKeyboardEnabled(false)
        edit:SetEditEnabled(true)
        edit:SetHandler("OnMouseDown", function(control)
            if control.TakeFocus then control:TakeFocus() end
        end)
        edit:SetHandler("OnEscape", function()
            TP.UI:CancelActiveChildWindow(dialog)
        end)
        dialog.edit = edit
        dialog.controls = {edit}

        dialog.actionButton = createAppearanceButton(dialog, "Import", 430, 570, 104, 32,
            function()
                if dialog.mode ~= "import" then return end
                local ok, result = TP.ImportCustomThemes(dialog.edit:GetText() or "")
                if not ok then
                    TP.NotifyWarning(nil, result or "The designs could not be imported.")
                    return
                end
                TP.UI:HideChildWindow(dialog)
            end)
        dialog.cancelButton = createAppearanceButton(dialog, "Cancel", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(dialog) end)
        dialog.selectAllButton = createAppearanceButton(dialog, "Select all", 416, 570, 118, 32,
            function()
                if dialog.edit.TakeFocus then dialog.edit:TakeFocus() end
                if dialog.edit.SelectAll then dialog.edit:SelectAll() end
            end)
        dialog.closeButton = createAppearanceButton(dialog, "Close", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(dialog) end)

        dialog:SetHandler("OnHide", function()
            local parent = TP.AppearanceWindow
            local ui = TP.UI
            if not parent or not ui or ui.suppressChildWindowRestore or not parent:IsHidden() then return end
            local main = ui.window
            local canRestore = dialog.parentOpenedWithoutMainPanel == true
                or (dialog.mainPanelWasVisible == true and main and not main:IsHidden())
            if not canRestore then return end
            for child in pairs(ui.childWindows or {}) do
                if child ~= dialog and child ~= parent and child and not child:IsHidden() then
                    return
                end
            end
            parent.openedWithoutMainPanel = dialog.parentOpenedWithoutMainPanel == true
            dialog.parentOpenedWithoutMainPanel = false
            -- Parent state is refreshed by every successful import/change path;
            -- restoring it after a read-only/export dialog must not relayout the
            -- entire Appearance gallery on the close frame.
            ui:ShowChildWindow(parent)
        end)
    end

    local palette = getAppearancePalette()
    dialog.header:SetCenterColor(unpack(palette.header or palette.background))
    dialog.header:SetEdgeColor(unpack(palette.headerEdge or palette.backgroundEdge))
    dialog.bg:SetCenterColor(unpack(palette.background))
    dialog.bg:SetEdgeColor(unpack(palette.backgroundEdge))
    dialog.headerLabel:SetColor(unpack(palette.title))
    dialog.instruction:SetColor(unpack(palette.text))
    dialog.sizeLabel:SetColor(unpack(palette.section))
    if TP.UI.StyleEditableField then TP.UI:StyleEditableField(dialog.edit, dialog.editBackdrop, palette, true) end
    dialog.edit:SetColor(unpack(palette.text))
    dialog.edit:SetMaxInputChars(TPD_IMPORT_EDIT_MAX_CHARS)
    dialog.mode = mode
    if dialog.edit.ClearFocus then dialog.edit:ClearFocus() end
    dialog.edit:SetKeyboardEnabled(false)
    dialog.edit.tpKeyboardAllowed = true
    dialog.edit:SetHandler("OnTextChanged", function(control)
        if dialog.mode ~= "import" then return end
        local importText = control:GetText() or ""
        local canImport = #TP.TrimText(importText, TPD_TRANSFER_MAX_CHARS) > 0
            and #importText <= TPD_TRANSFER_MAX_CHARS
        updateAppearanceButton(dialog.actionButton, "Import", "primary", not canImport, palette)
    end)
    dialog.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
    dialog.parentOpenedWithoutMainPanel = appearance and appearance.openedWithoutMainPanel == true or false
    if appearance then appearance.tpKeepUiModeOnHide = true end
    dialog.actionButton:SetHidden(mode ~= "import")
    dialog.cancelButton:SetHidden(mode ~= "import")
    dialog.selectAllButton:SetHidden(mode ~= "export")
    dialog.closeButton:SetHidden(mode ~= "export")

    if mode == "export" then
        local code, exportedCount = preparedExportCode, preparedExportCount
        if type(code) ~= "string" then
            code, exportedCount = TP.ExportCustomThemes(selectedThemes)
        end
        if not code then
            TP.NotifyWarning(nil, exportedCount or "Select at least one saved custom design to export.")
            return
        end
        dialog.headerLabel:SetText(exportedCount == 1 and "EXPORT DESIGN" or "EXPORT DESIGNS")
        dialog.instruction:SetText("Share this TPD code with a friend. They can paste it into Import designs. Press Ctrl+C to copy. TPD is designed to survive chat clients that remove line breaks.")
        dialog.edit:SetText(code)
        -- Keep the edit control enabled so players can select/copy the code
        -- through ESO's normal Ctrl+C path. No direct clipboard API is used.
        dialog.edit:SetEditEnabled(true)
        dialog.edit:SetKeyboardEnabled(false)
        dialog.edit:SetMouseEnabled(true)
        dialog.sizeLabel:SetText("TPD bundle: " .. tostring(exportedCount) .. " design(s) · " .. tostring(#code) .. " characters · colors and names only")
    else
        dialog.headerLabel:SetText("IMPORT DESIGNS")
        dialog.instruction:SetText("Paste a TPD bundle from a friend. All designs are validated first and saved immediately as new [CUSTOM] cards; existing designs are never overwritten.")
        dialog.edit:SetEditEnabled(true)
        dialog.edit:SetKeyboardEnabled(false)
        dialog.edit:SetMouseEnabled(true)
        dialog.edit:SetText("")
        updateAppearanceButton(dialog.actionButton, "Import", "primary", true, palette)
        dialog.sizeLabel:SetText("Maximum size: " .. tostring(TPD_TRANSFER_MAX_CHARS) .. " characters · up to " .. tostring(TPD_MAX_THEMES_PER_BUNDLE) .. " designs")
    end
    if TP.UI.ApplyAuxiliaryWindowOpacity then TP.UI:ApplyAuxiliaryWindowOpacity(dialog) end
    TP.UI:ShowChildWindow(dialog)
    -- Acquire keyboard input only after the dialog is visible and this EditBox
    -- actually receives focus. Export stays selected for the normal Ctrl+C path.
    if dialog.edit.TakeFocus then dialog.edit:TakeFocus() end
    if mode == "export" and dialog.edit.SelectAll then dialog.edit:SelectAll() end
end

-- Multi-design export picker mirrors the assignment export selector: choose
-- saved custom designs, select all, clear, then create one TPD bundle.
openThemeExportPicker = function()
    if not TP.UI or not TP.UI.CreateChildWindow then return end
    if TP.ThemeDraft then
        TP.NotifyWarning(nil, "Save or discard the current design edit before exporting designs.")
        return
    end

    local picker = TP.ThemeExportPickerWindow
    if not picker then
        picker = TP.UI:CreateChildWindow("TrialPositionsThemeExportPicker")
        TP.ThemeExportPickerWindow = picker
        picker:SetDimensions(640, 620)
        picker:SetMovable(true)
        picker:SetMouseEnabled(true)
        picker:SetClampedToScreen(true)
        picker:ClearAnchors()
        picker:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

        local palette = getAppearancePalette()
        picker.bg = WINDOW_MANAGER:CreateControl(nil, picker, CT_BACKDROP)
        picker.bg:SetAnchorFill(picker)
        picker.bg:SetEdgeTexture(nil, 1, 1, 1)

        picker.header = WINDOW_MANAGER:CreateControl(nil, picker, CT_BACKDROP)
        picker.header:SetDimensions(640, 36)
        picker.header:SetAnchor(TOPLEFT, picker, TOPLEFT, 0, 0)
        picker.header:SetEdgeTexture(nil, 1, 1, 1)
        picker.headerLabel = createAppearanceLabel(picker.header, "EXPORT DESIGNS",
            14, 0, 612, 36, TP.GetPlainThemedFont("ZoFontWinH4"), palette.title)

        picker.instruction = createAppearanceLabel(picker,
            "Select saved [CUSTOM] designs to share. Built-in designs must be copied first.",
            18, 44, 604, 22, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
        picker.status = createAppearanceLabel(picker, "", 18, 70, 350, 18,
            TP.GetPlainThemedFont("ZoFontGameSmall"), palette.section)
        picker.limitInfo = createAppearanceLabel(picker,
            "Maximum 50 designs · 28,000 characters per export code.",
            18, 88, 420, 14, TP.GetPlainThemedFont("ZoFontGameSmall"), palette.zoneText)

        -- Match the assignment export selector's shared child-window geometry.
        picker.selectAllButton = createAppearanceButton(picker, "Select all", 454, 68, 94, 28,
            function()
                for _, selectionKey in ipairs(picker.entries) do
                    picker.selected[selectionKey] = true
                end
                picker.refresh()
            end)
        picker.clearButton = createAppearanceButton(picker, "Clear", 556, 68, 66, 28,
            function()
                picker.selected = {}
                picker.refresh()
            end)

        picker.scrollViewport = WINDOW_MANAGER:CreateControlFromVirtual(
            "TrialPositionsThemeExportPickerScroll", picker, "ZO_ScrollContainer")
        ZO_Scroll_Initialize(picker.scrollViewport)
        picker.scrollViewport.useScrollbar = true
        picker.scrollViewport.isScrollBarEthereal = true
        picker.scrollViewport.scrollIndicatorEnabled = false
        picker.scrollViewport.useFadeGradient = false
        picker.scrollViewport:SetAnchor(TOPLEFT, picker, TOPLEFT, 18, 104)
        picker.scrollViewport:SetDimensions(604, 446)
        picker.scrollArea, picker.scrollChild = resolveAppearanceScrollControls(picker.scrollViewport)
        if picker.scrollChild.GetParent and picker.scrollChild.SetParent
            and picker.scrollChild:GetParent() ~= picker.scrollArea then
            picker.scrollChild:SetParent(picker.scrollArea)
        end
        picker.scrollChild:ClearAnchors()
        picker.scrollChild:SetAnchor(TOPLEFT, picker.scrollArea, TOPLEFT, 0, 0)
        if TP.UI.ExpandScrollArea then
            TP.UI:ExpandScrollArea(picker.scrollViewport, picker.scrollArea)
        end

        picker.footerDivider = WINDOW_MANAGER:CreateControl(nil, picker, CT_BACKDROP)
        picker.footerDivider:SetDimensions(604, 1)
        picker.footerDivider:SetAnchor(TOPLEFT, picker, TOPLEFT, 18, 554)
        picker.footerDivider:SetEdgeTexture(nil, 1, 1, 1)

        picker.rows = {}
        picker.exportButton = createAppearanceButton(picker, "Export selected", 426, 570, 110, 32,
            function()
                local selected = {}
                for _, selectionKey in ipairs(picker.entries) do
                    if picker.selected[selectionKey] then
                        selected[#selected + 1] = selectionKey
                    end
                end
                if #selected == 0 then
                    TP.NotifyWarning(nil, "Select at least one saved custom design to export.")
                    return
                end
                local code, err = TP.ExportCustomThemes(selected)
                if not code then
                    TP.NotifyWarning(nil, err or "Could not export selected designs.")
                    return
                end
                local appearance = TP.AppearanceWindow
                picker.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
                picker.parentOpenedWithoutMainPanel = appearance and appearance.openedWithoutMainPanel == true or false
                if appearance then appearance.tpKeepUiModeOnHide = true end
                TP.UI:HideChildWindow(picker)
                openThemeTransferWindow("export", selected, code, #selected)
            end)
        picker.closeButton = createAppearanceButton(picker, "Close", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(picker) end)

        picker:SetHandler("OnHide", function()
            local parent, ui = TP.AppearanceWindow, TP.UI
            if not parent or not ui or ui.suppressChildWindowRestore or not parent:IsHidden() then return end
            local main = ui.window
            local canRestore = picker.parentOpenedWithoutMainPanel == true
                or (picker.mainPanelWasVisible == true and main and not main:IsHidden())
            if not canRestore then return end
            for child in pairs(ui.childWindows or {}) do
                if child ~= picker and child ~= parent and child and not child:IsHidden() then return end
            end
            parent.openedWithoutMainPanel = picker.parentOpenedWithoutMainPanel == true
            picker.parentOpenedWithoutMainPanel = false
            ui:ShowChildWindow(parent)
        end)
    end

    picker.mode = "export"
    picker.selected = {}
    picker.entries = TP.GetAllThemeExportSelections()
    local palette = getAppearancePalette()
    if TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(picker.bg, palette.background, palette.backgroundEdge)
        TP.UI:SetBackdropPalette(picker.header, palette.header, palette.headerEdge)
        TP.UI:SetBackdropPalette(picker.footerDivider, palette.backgroundEdge, palette.backgroundEdge)
    else
        picker.bg:SetCenterColor(unpack(palette.background))
        picker.bg:SetEdgeColor(unpack(palette.backgroundEdge))
        picker.header:SetCenterColor(unpack(palette.header))
        picker.header:SetEdgeColor(unpack(palette.headerEdge))
        picker.footerDivider:SetCenterColor(unpack(palette.backgroundEdge))
        picker.footerDivider:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    picker.headerLabel:SetColor(unpack(palette.title))
    picker.instruction:SetColor(unpack(palette.zoneText))
    picker.limitInfo:SetColor(unpack(palette.zoneText))
    picker.status:SetColor(unpack(palette.section))

    for _, row in ipairs(picker.rows) do
        row.check:SetHidden(true)
        row.select:SetHidden(true)
    end
    picker.names = {}

    local y = 4
    for index, selectionKey in ipairs(picker.entries) do
        local customId = selectionKey:match("^custom:(.+)$")
        local preset = findCustomThemeIn(TP.SV, customId)
        local name = preset and preset.name or "Missing custom design"
        picker.names[selectionKey] = tostring(name or "Unknown design")
        local row = picker.rows[index]
        if not row then
            row = {}
            local function toggleSelection(control)
                local key = control.themeKey
                picker.selected[key] = not picker.selected[key]
                picker.refresh()
            end
            row.check = createAppearanceButton(picker.scrollChild, "[ ]", 0, 0, 30, 28,
                toggleSelection)
            row.select = createAppearanceButton(picker.scrollChild, "", 36, 0, 568, 28,
                toggleSelection, {alignment = TEXT_ALIGN_LEFT, labelInset = 10, rightInset = 8})
            picker.rows[index] = row
        end
        row.key = selectionKey
        row.check.themeKey = selectionKey
        row.select.themeKey = selectionKey
        row.check:SetHidden(false)
        row.select:SetHidden(false)
        setControlPosition(row.check, picker.scrollChild, 0, y, 30, 28)
        setControlPosition(row.select, picker.scrollChild, 36, y, 568, 28)
        row.select.label:SetText("[CUSTOM] " .. picker.names[selectionKey])
        y = y + 32
    end
    picker.scrollChild:SetDimensions(604, math.max(446, y + 4))

    picker.refresh = function()
        local selectedCount = 0
        for index, selectionKey in ipairs(picker.entries) do
            local row = picker.rows[index]
            local selected = picker.selected[selectionKey] == true
            if selected then selectedCount = selectedCount + 1 end
            updateAppearanceButton(row.check, selected and "[x]" or "[ ]",
                selected and "active" or "normal", false, palette)
            updateAppearanceButton(row.select,
                "[CUSTOM] " .. picker.names[selectionKey],
                selected and "active" or "normal", false, palette)
        end
        picker.status:SetText(tostring(selectedCount) .. " selected · "
            .. tostring(#picker.entries) .. " custom designs available")
        updateAppearanceButton(picker.exportButton, "Export selected", "normal",
            selectedCount == 0, palette)
        updateAppearanceButton(picker.selectAllButton, "Select all", "normal",
            selectedCount == #picker.entries, palette)
        updateAppearanceButton(picker.clearButton, "Clear", "normal",
            selectedCount == 0, palette)
        ZO_Scroll_UpdateScrollBar(picker.scrollViewport, true)
        if TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(picker.scrollViewport, picker.scrollArea)
        end
    end
    picker.refresh()
    ZO_Scroll_ResetToTop(picker.scrollViewport)
    picker.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
    picker.parentOpenedWithoutMainPanel = TP.AppearanceWindow
        and TP.AppearanceWindow.openedWithoutMainPanel == true or false
    if TP.AppearanceWindow then TP.AppearanceWindow.tpKeepUiModeOnHide = true end
    if TP.UI.ApplyAuxiliaryWindowOpacity then TP.UI:ApplyAuxiliaryWindowOpacity(picker) end
    TP.UI:ShowChildWindow(picker)
end

-- Custom theme organizer and Bin. This mirrors the assignment manager's
-- selection/reorder/trash workflow, but operates only on saved custom themes.
-- Keep the custom-design organizer and Bin on the same frame and viewport
-- geometry as the custom-assignment organizer and Bin.
local THEME_MANAGER_WIDTH, THEME_MANAGER_HEIGHT = 640, 620
local THEME_MANAGER_LIST_HEIGHT = 446
local THEME_TRASH_LIMIT = 20
local THEME_TRASH_ORDER_VERSION = 1

local function getThemeTrash()
    if not TP.SV then return {} end
    if type(TP.SV.customThemeTrash) ~= "table" then TP.SV.customThemeTrash = {} end
    local trash = TP.SV.customThemeTrash
    if TP.SV.customThemeTrashOrderVersion ~= THEME_TRASH_ORDER_VERSION then
        -- Earlier builds appended deleted themes (oldest first). Reverse once
        -- so the Bin matches Assignment Bin's newest-first retention policy.
        local newestFirst = {}
        for index = #trash, 1, -1 do
            newestFirst[#newestFirst + 1] = trash[index]
        end
        trash = newestFirst
        TP.SV.customThemeTrash = trash
        TP.SV.customThemeTrashOrderVersion = THEME_TRASH_ORDER_VERSION
    end
    while #trash > THEME_TRASH_LIMIT do
        table.remove(trash)
    end
    return trash
end

local function pushThemeTrash(entry)
    local trash = getThemeTrash()
    table.insert(trash, 1, entry)
    while #trash > THEME_TRASH_LIMIT do
        table.remove(trash)
    end
end

openThemeOrganizer = function(mode)
    if not TP.UI or not TP.UI.CreateChildWindow or not TP.SV then return end
    if TP.ThemeDraft then
        TP.NotifyWarning(nil, "Save or discard the current design edit before organizing designs.")
        return
    end
    local parent = TP.AppearanceWindow
    local managerKey = (mode == "bin") and "CustomThemeBinWindow" or "CustomThemeManagerWindow"
    local managerName = (mode == "bin")
        and "TrialPositionsCustomThemeBin" or "TrialPositionsCustomThemeManager"
    local manager = TP[managerKey]
    -- A cached child is reusable only when its entire behavior/control set was
    -- initialized. Checking refresh alone can keep a half-built dialog whose
    -- row callbacks or scroll controls are still missing.
    local managerReady = manager
        and type(manager.refresh) == "function"
        and type(manager.moveEntry) == "function"
        and type(manager.restoreSelected) == "function"
        and type(manager.performPrimary) == "function"
        and manager.scrollViewport and manager.scrollArea and manager.scrollChild
        and manager.headerLabel and manager.instruction and manager.status and manager.footerDivider
        and manager.selectAllButton and manager.clearButton and manager.restoreSelectedButton
        and manager.primaryButton and manager.closeButton
        and manager.rowPool and manager.selected
    if manager and not managerReady then
        if manager.SetHidden then manager:SetHidden(true) end
        if TP.UI.childWindows then TP.UI.childWindows[manager] = nil end
        TP.ThemeManagerRecoverySerial = (tonumber(TP.ThemeManagerRecoverySerial) or 0) + 1
        managerName = managerName .. "Recovery" .. tostring(TP.ThemeManagerRecoverySerial)
        TP[managerKey] = nil
        manager = nil
    end
    if not manager then
        manager = TP.UI:CreateChildWindow(managerName)
        TP[managerKey] = manager
        manager:SetDimensions(THEME_MANAGER_WIDTH, THEME_MANAGER_HEIGHT)
        manager:SetMovable(true); manager:SetClampedToScreen(true)
        manager:ClearAnchors(); manager:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
        local bg = WINDOW_MANAGER:CreateControl(nil, manager, CT_BACKDROP)
        bg:SetAnchorFill(manager); bg:SetEdgeTexture(nil, 1, 1, 1); manager.bg = bg
        local header = WINDOW_MANAGER:CreateControl(nil, manager, CT_BACKDROP)
        header:SetAnchor(TOPLEFT, manager, TOPLEFT, 0, 0); header:SetDimensions(THEME_MANAGER_WIDTH, 36)
        header:SetEdgeTexture(nil, 1, 1, 1); manager.header = header
        local palette = getAppearancePalette()
        manager.headerLabel = createAppearanceLabel(header, "ORGANIZE CUSTOM DESIGNS", 14, 0, 612, 36,
            TP.GetPlainThemedFont("ZoFontWinH4"), palette.title)
        manager.instruction = createAppearanceLabel(manager, "Select designs, change their order, or move them to the Bin.",
            18, 44, 604, 24, TP.GetPlainThemedFont("ZoFontGameSmall"), palette.text)
        manager.status = createAppearanceLabel(manager, "", 18, 72, 350, 20,
            TP.GetPlainThemedFont("ZoFontGameSmall"), palette.section)
        local footerDivider = WINDOW_MANAGER:CreateControl(nil, manager, CT_BACKDROP)
        footerDivider:SetAnchor(TOPLEFT, manager, TOPLEFT, 18, 554)
        footerDivider:SetDimensions(604, 1)
        footerDivider:SetEdgeTexture(nil, 1, 1, 1)
        manager.footerDivider = footerDivider
        -- ScrollContainer names are global in the ESO control registry. The
        -- Organizer and Bin are separate windows, and recovery can recreate
        -- either one during the same UI session, so every instance needs a
        -- unique virtual-control name.
        themeManagerControlSerial = themeManagerControlSerial + 1
        local scrollControlName = managerName .. "Scroll" .. tostring(themeManagerControlSerial)
        local viewport = WINDOW_MANAGER:CreateControlFromVirtual(scrollControlName, manager, "ZO_ScrollContainer")
        manager.scrollViewport = viewport
        ZO_Scroll_Initialize(viewport)
        viewport:SetAnchor(TOPLEFT, manager, TOPLEFT, 18, 104); viewport:SetDimensions(604, THEME_MANAGER_LIST_HEIGHT)
        viewport.useScrollbar = true
        viewport.isScrollBarEthereal = true
        local scrollArea = viewport:GetNamedChild("Scroll")
        local scrollChild = scrollArea and scrollArea:GetNamedChild("Child")
        manager.scrollArea, manager.scrollChild = scrollArea, scrollChild
        if TP.UI and TP.UI.ExpandScrollArea then TP.UI:ExpandScrollArea(viewport, scrollArea) end
        manager.rowPool, manager.selected = {}, {}
        manager.emptyLabel = createAppearanceLabel(manager.scrollChild,
            "No custom designs yet. Create a copy or import a TPD bundle first.",
            12, 12, 580, 36, TP.GetPlainThemedFont("ZoFontGame"), getAppearancePalette().zoneText)
        manager.darkGroupHeader = createAppearanceLabel(manager.scrollChild, "DARK DESIGNS",
            4, 8, 580, 24, TP.GetThemedFont("BOLD_FONT", 13), getAppearancePalette().section)
        manager.lightGroupHeader = createAppearanceLabel(manager.scrollChild, "LIGHT DESIGNS",
            4, 8, 580, 24, TP.GetThemedFont("BOLD_FONT", 13), getAppearancePalette().section)
        manager.selectAllButton = createAppearanceButton(manager, "Select all", 454, 68, 94, 28,
            function()
                if not manager.currentEntries or #manager.currentEntries == 0 then return end
                manager.selected = {}
                manager.deleteArmed = false
                for _, entry in ipairs(manager.currentEntries) do manager.selected[tostring(entry.id)] = true end
                manager.refresh()
            end)
        manager.clearButton = createAppearanceButton(manager, "Clear", 556, 68, 66, 28,
            function()
                manager.selected = {}
                manager.deleteArmed = false
                manager.refresh()
            end)
        manager.restoreSelectedButton = createAppearanceButton(manager, "Restore selected", 276, 570, 126, 32,
            function() manager.restoreSelected() end)
        -- The Bin footer mirrors the Assignment Bin exactly: three separate
        -- actions with a 10-unit gap and no overlapping hit areas.
        manager.primaryButton = createAppearanceButton(manager, "Move selected to Bin", 360, 570, 168, 32,
            function() manager.performPrimary() end)
        manager.closeButton = createAppearanceButton(manager, "Close", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(manager) end)

        manager.refresh = function()
            local p = getAppearancePalette()
            local isBin = manager.mode == "bin"
            local sourceEntries = isBin and getThemeTrash()
                or (type(TP.SV.customThemes) == "table" and TP.SV.customThemes or {})
            local entries = {}
            for _, entry in ipairs(sourceEntries) do
                if isThemeRecord(entry) then entries[#entries + 1] = entry end
            end
            local displayEntries, rowYPositions = {}, {}
            local contentHeight = THEME_MANAGER_LIST_HEIGHT
            if isBin then
                for _, entry in ipairs(entries) do
                    displayEntries[#displayEntries + 1] = entry
                    rowYPositions[#rowYPositions + 1] = 8 + (#displayEntries - 1) * 36
                end
                manager.darkGroupHeader:SetHidden(true)
                manager.lightGroupHeader:SetHidden(true)
            else
                local darkEntries, lightEntries = {}, {}
                for _, entry in ipairs(entries) do
                    local entryPalette = TP.Themes and TP.Themes.GetCustomThemePalette
                        and TP.Themes:GetCustomThemePalette(entry.id, entry.colors) or nil
                    if isLightDesignPalette(entryPalette) then
                        lightEntries[#lightEntries + 1] = entry
                    else
                        darkEntries[#darkEntries + 1] = entry
                    end
                end
                local y = 8
                manager.darkGroupHeader:SetHidden(false)
                manager.darkGroupHeader:SetText("DARK DESIGNS (" .. tostring(#darkEntries) .. ")")
                manager.darkGroupHeader:SetColor(unpack(p.section))
                setControlPosition(manager.darkGroupHeader, manager.scrollChild, 4, y, 580, 24)
                y = y + 26
                for _, entry in ipairs(darkEntries) do
                    displayEntries[#displayEntries + 1] = entry
                    rowYPositions[#rowYPositions + 1] = y
                    y = y + 36
                end
                y = y + 8
                manager.lightGroupHeader:SetHidden(false)
                manager.lightGroupHeader:SetText("LIGHT DESIGNS (" .. tostring(#lightEntries) .. ")")
                manager.lightGroupHeader:SetColor(unpack(p.section))
                setControlPosition(manager.lightGroupHeader, manager.scrollChild, 4, y, 580, 24)
                y = y + 26
                for _, entry in ipairs(lightEntries) do
                    displayEntries[#displayEntries + 1] = entry
                    rowYPositions[#rowYPositions + 1] = y
                    y = y + 36
                end
                contentHeight = math.max(THEME_MANAGER_LIST_HEIGHT, y + 12)
            end
            manager.currentEntries = displayEntries
            manager.headerLabel:SetText(isBin and "CUSTOM DESIGN BIN" or "ORGANIZE CUSTOM DESIGNS")
            manager.instruction:SetText(isBin
                and "Restore selected designs or delete them. Deletion requires confirmation and cannot be undone."
                or "Select multiple designs to move them to the Bin. Use the arrows to change gallery order.")
            manager.status:SetText(isBin
                and (tostring(#entries) .. " design(s) in Bin  ·  keeps " .. tostring(THEME_TRASH_LIMIT) .. " most recent")
                or (tostring(#entries) .. " saved custom design(s)"))
            manager.emptyLabel:SetText(isBin and "The Bin is empty." or "No custom designs yet. Create a copy or import a TPD bundle first.")
            manager.bg:SetCenterColor(unpack(p.background)); manager.bg:SetEdgeColor(unpack(p.backgroundEdge))
            manager.header:SetCenterColor(unpack(p.header)); manager.header:SetEdgeColor(unpack(p.headerEdge))
            manager.footerDivider:SetCenterColor(unpack(p.backgroundEdge))
            manager.footerDivider:SetEdgeColor(unpack(p.backgroundEdge))
            manager.headerLabel:SetColor(unpack(p.title)); manager.instruction:SetColor(unpack(p.zoneText)); manager.status:SetColor(unpack(p.section))
            for _, row in ipairs(manager.rowPool) do
                row.check:SetHidden(true); row.label:SetHidden(true); row.up:SetHidden(true); row.down:SetHidden(true)
            end
            manager.emptyLabel:SetHidden(#entries > 0)
            manager.emptyLabel:SetColor(unpack(p.zoneText))
            if #entries == 0 then
                manager.darkGroupHeader:SetHidden(true)
                manager.lightGroupHeader:SetHidden(true)
                setControlPosition(manager.emptyLabel, manager.scrollChild, 12, 12, 580, 36)
            end
            for index, entry in ipairs(displayEntries) do
                local row = manager.rowPool[index]
                if not row then
                    row = {}
                    row.check = createAppearanceButton(manager.scrollChild, "[ ]", 0, 0, 30, 28,
                        function(control)
                            local id = tostring(control.themeEntryId or "")
                            manager.selected[id] = manager.selected[id] and nil or true
                            manager.deleteArmed = false
                            manager.refresh()
                        end, {font = TP.GetThemedFont("MEDIUM_FONT", 12)})
                    row.label = createAppearanceLabel(manager.scrollChild, "", 36, 0, 446, 28, TP.GetPlainThemedFont("ZoFontGame"), p.text)
                    row.up = createAppearanceButton(manager.scrollChild, "↑", 488, 0, 36, 28,
                        function(control) manager.moveEntry(control.themeEntryId, -1) end)
                    row.down = createAppearanceButton(manager.scrollChild, "↓", 530, 0, 36, 28,
                        function(control) manager.moveEntry(control.themeEntryId, 1) end)
                    manager.rowPool[index] = row
                end
                local id = tostring(entry.id or "")
                row.check.themeEntryId, row.up.themeEntryId, row.down.themeEntryId = id, id, id
                local rowY = rowYPositions[index] or (8 + (index - 1) * 36)
                row.check:SetHidden(false); row.label:SetHidden(false)
                setControlPosition(row.check, manager.scrollChild, 0, rowY, 30, 28)
                setControlPosition(row.label, manager.scrollChild, 36, rowY, 446, 28)
                row.label:SetText(tostring(entry.name or "Unnamed design")); row.label:SetColor(unpack(p.text))
                updateAppearanceButton(row.check, manager.selected[id] and "[x]" or "[ ]", manager.selected[id] and "primary" or "normal", false, p)
                if not isBin then
                    row.up:SetHidden(false); row.down:SetHidden(false)
                    setControlPosition(row.up, manager.scrollChild, 488, rowY, 36, 28)
                    setControlPosition(row.down, manager.scrollChild, 530, rowY, 36, 28)
                    local entryPalette = TP.Themes and TP.Themes.GetCustomThemePalette
                        and TP.Themes:GetCustomThemePalette(entry.id, entry.colors) or nil
                    local entryIsLight = isLightDesignPalette(entryPalette)
                    local previousEntry = displayEntries[index - 1]
                    local nextEntry = displayEntries[index + 1]
                    local previousPalette = previousEntry and TP.Themes
                        and TP.Themes:GetCustomThemePalette(previousEntry.id, previousEntry.colors) or nil
                    local nextPalette = nextEntry and TP.Themes
                        and TP.Themes:GetCustomThemePalette(nextEntry.id, nextEntry.colors) or nil
                    local previousSame = previousEntry ~= nil
                        and isLightDesignPalette(previousPalette) == entryIsLight
                    local nextSame = nextEntry ~= nil
                        and isLightDesignPalette(nextPalette) == entryIsLight
                    updateAppearanceButton(row.up, "↑", "normal", not previousSame, p)
                    updateAppearanceButton(row.down, "↓", "normal", not nextSame, p)
                end
            end
            if isBin then
                contentHeight = math.max(THEME_MANAGER_LIST_HEIGHT, 16 + #entries * 36)
            end
            manager.scrollChild:SetDimensions(604, math.max(THEME_MANAGER_LIST_HEIGHT, contentHeight))
            manager.scrollViewport.useScrollbar = true
            manager.scrollViewport.isScrollBarEthereal = true
            ZO_Scroll_UpdateScrollBar(manager.scrollViewport, true)
            if TP.UI and TP.UI.HideScrollDecorationsFor then TP.UI:HideScrollDecorationsFor(manager.scrollViewport, manager.scrollArea) end
            local count = 0
            for _, entry in ipairs(displayEntries) do
                if manager.selected[tostring(entry.id)] then count = count + 1 end
            end
            updateAppearanceButton(manager.selectAllButton, "Select all", "normal",
                #displayEntries == 0 or count >= #displayEntries, p)
            updateAppearanceButton(manager.clearButton, "Clear", "normal", count == 0, p)
            manager.restoreSelectedButton:SetHidden(not isBin)
            if isBin then
                -- Keep the Design Bin footer pixel-aligned with Assignment Bin:
                -- Restore [276..402], Delete [412..534], Close [544..622].
                setControlPosition(manager.restoreSelectedButton, manager, 276, 570, 126, 32)
                setControlPosition(manager.primaryButton, manager, 412, 570, 122, 32)
                updateAppearanceButton(manager.restoreSelectedButton, "Restore selected", "normal", count == 0, p)
                local deleteLabel = manager.deleteArmed and ("Confirm (" .. tostring(count) .. ")") or "Delete selected"
                updateAppearanceButton(manager.primaryButton, deleteLabel, "danger", count == 0, p)
            else
                setControlPosition(manager.primaryButton, manager, 360, 570, 168, 32)
                updateAppearanceButton(manager.restoreSelectedButton, "Restore selected", "normal", true, p)
                updateAppearanceButton(manager.primaryButton, "Move selected to Bin", "primary", count == 0, p)
            end
            setControlPosition(manager.closeButton, manager, 544, 570, 78, 32)
            updateAppearanceButton(manager.closeButton, "Close", "normal", false, p)
            if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then TP.UI:ApplyAuxiliaryWindowOpacity(manager) end
        end
        manager.moveEntry = function(id, delta)
            if type(id) ~= "string" and type(id) ~= "number" then return false end
            if not TP.SV or type(TP.SV.customThemes) ~= "table" then return false end
            delta = tonumber(delta)
            if delta ~= -1 and delta ~= 1 then return false end
            local list = TP.SV.customThemes
            local currentIndex, currentIsLight
            for index, preset in ipairs(list) do
                if isThemeRecord(preset) and tostring(preset.id) == tostring(id) then
                    currentIndex = index
                    local currentPalette = TP.Themes and TP.Themes.GetCustomThemePalette
                        and TP.Themes:GetCustomThemePalette(preset.id, preset.colors) or nil
                    currentIsLight = isLightDesignPalette(currentPalette)
                    break
                end
            end
            local moved = false
            if currentIndex then
                local step = delta
                local targetIndex = currentIndex + step
                while targetIndex >= 1 and targetIndex <= #list do
                    local targetPreset = list[targetIndex]
                    local targetPalette = isThemeRecord(targetPreset)
                        and TP.Themes and TP.Themes.GetCustomThemePalette
                        and TP.Themes:GetCustomThemePalette(targetPreset.id, targetPreset.colors) or nil
                    if isThemeRecord(targetPreset)
                        and isLightDesignPalette(targetPalette) == currentIsLight then
                        list[currentIndex], list[targetIndex] = list[targetIndex], list[currentIndex]
                        moved = true
                        break
                    end
                    targetIndex = targetIndex + step
                end
            end
            if moved then
                manager.refresh()
                if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
            end
            return moved
        end
        local function getRestoredThemeId(preset)
            local originalId = tostring(preset.id or "")
            if originalId ~= "" and not findCustomThemeIn(TP.SV, originalId) then return originalId end
            local nextId = math.max(1, tonumber(TP.SV.nextCustomThemeId) or 1)
            local candidate = "tp_theme_" .. tostring(nextId)
            local used = true
            while used do
                used = findCustomThemeIn(TP.SV, candidate) ~= nil
                if not used then
                    for _, trashed in ipairs(getThemeTrash()) do
                        if trashed ~= preset and isThemeRecord(trashed)
                            and tostring(trashed.id) == candidate then
                            used = true
                            break
                        end
                    end
                end
                if used then nextId = nextId + 1; candidate = "tp_theme_" .. tostring(nextId) end
            end
            TP.SV.nextCustomThemeId = nextId + 1
            return candidate
        end
        manager.restoreSelected = function()
            if manager.mode ~= "bin" then return end
            local selected = manager.selected or {}
            local trash = getThemeTrash()
            local restoredCount = 0
            for index = #trash, 1, -1 do
                local preset = trash[index]
                if isThemeRecord(preset) and selected[tostring(preset.id)] then
                    local restored = deepCopy(preset)
                    restored.deletedAt = nil
                    restored.id = getRestoredThemeId(preset)
                    restored.name = makeUniqueName(restored.name or "Custom design")
                    table.insert(ensureCustomThemeList(TP.SV), restored)
                    table.remove(trash, index)
                    restoredCount = restoredCount + 1
                end
            end
            manager.selected = {}
            manager.deleteArmed = false
            if TP.Themes and TP.Themes.InvalidateCustomPaletteCache then TP.Themes:InvalidateCustomPaletteCache() end
            manager.refresh()
            if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
            if restoredCount > 0 then TP.NotifySuccess("Restored " .. tostring(restoredCount) .. " design(s).") end
        end
        manager.performPrimary = function()
            local selected = manager.selected or {}
            local count = 0
            for _, entry in ipairs(manager.currentEntries or {}) do
                if selected[tostring(entry.id)] then count = count + 1 end
            end
            if count == 0 then return end
            if manager.mode == "bin" then
                -- Match Assignment Bin's explicit two-press confirmation. The
                -- first press only arms deletion and displays the selected count;
                -- only a second press on the still-current selection deletes.
                if not manager.deleteArmed then
                    manager.deleteArmed = true
                    manager.refresh()
                    TP.NotifyWarning(nil, "Press Confirm (" .. tostring(count)
                        .. ") to permanently delete the selected designs.")
                    return
                end
                local trash = getThemeTrash()
                for index = #trash, 1, -1 do
                    local preset = trash[index]
                    if isThemeRecord(preset) and selected[tostring(preset.id)] then
                        table.remove(trash, index)
                    end
                end
                manager.selected = {}; manager.deleteArmed = false; manager.refresh(); TP.NotifySuccess("Selected designs permanently deleted from the Bin.")
            else
                local themes = ensureCustomThemeList(TP.SV)
                local previousTrashCount = #getThemeTrash()
                local removedActive, movedCount = false, 0
                for index = #themes, 1, -1 do
                    local preset = themes[index]
                    if isThemeRecord(preset) and selected[tostring(preset.id)] then
                        if TP.SV.theme == "custom" and tostring(TP.SV.selectedCustomTheme) == tostring(preset.id) then
                            removedActive = true
                        end
                        local copy = deepCopy(preset)
                        copy.deletedAt = GetTimeStamp and GetTimeStamp() or 0
                        pushThemeTrash(copy)
                        table.remove(themes, index)
                        movedCount = movedCount + 1
                    end
                end
                if removedActive then TP.SV.theme = "dark"; TP.SV.selectedCustomTheme = nil end
                if TP.Themes and TP.Themes.InvalidateCustomPaletteCache then TP.Themes:InvalidateCustomPaletteCache() end
                manager.selected = {}; manager.refresh()
                if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
                if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
                if movedCount > 0 then
                    local retentionMessage = previousTrashCount + movedCount > THEME_TRASH_LIMIT
                        and (" The oldest entries were discarded to keep only "
                            .. tostring(THEME_TRASH_LIMIT) .. " designs.")
                        or (" The Bin keeps up to " .. tostring(THEME_TRASH_LIMIT) .. " most recent designs.")
                    TP.NotifySuccess("Moved " .. tostring(movedCount) .. " design(s) to the Bin." .. retentionMessage)
                end
            end
        end
        manager:SetHandler("OnHide", function()
            local ui, appearance = TP.UI, TP.AppearanceWindow
            if not appearance or not ui or ui.suppressChildWindowRestore or not appearance:IsHidden() then return end
            local main = ui.window
            local canRestore = manager.parentOpenedWithoutMainPanel == true or (manager.mainPanelWasVisible == true and main and not main:IsHidden())
            if not canRestore then return end
            for child in pairs(ui.childWindows or {}) do if child ~= manager and child ~= appearance and child and not child:IsHidden() then return end end
            appearance.openedWithoutMainPanel = manager.parentOpenedWithoutMainPanel == true
            manager.parentOpenedWithoutMainPanel = false
            -- Organizer/Bin mutations refresh Appearance at their commit point.
            -- Closing without a mutation should not force another full layout.
            ui:ShowChildWindow(appearance)
        end)
    end
    manager.mode = mode or "organize"; manager.selected = {}; manager.deleteArmed = false
    manager.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
    manager.parentOpenedWithoutMainPanel = parent and parent.openedWithoutMainPanel == true or false
    if parent then parent.tpKeepUiModeOnHide = true end
    if type(manager.refresh) ~= "function" then
        TP.NotifyError("TP-THEME-002")
        return
    end
    manager.refresh()
    TP.UI:ShowChildWindow(manager)
end

-- Compact live miniature used by built-in theme cards. These are native ESO
-- controls (not external image files), so they always reflect the actual theme
-- palette and remain crisp at the UI scale selected by the player.
local function createThemePreviewBlock(parent, x, y, width, height)
    local block = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    block:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    block:SetDimensions(width, height)
    block:SetEdgeTexture(nil, 1, 1, 1)
    block:SetMouseEnabled(false)
    return block
end

local function createThemePreview(button)
    local panel = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
    panel:SetAnchor(TOPRIGHT, button, TOPRIGHT, -8, 8)
    panel:SetDimensions(78, 34)
    panel:SetEdgeTexture(nil, 1, 1, 1)
    panel:SetMouseEnabled(false)

    local preview = {
        panel = panel,
        header = createThemePreviewBlock(panel, 3, 3, 72, 6),
        titleLine = createThemePreviewBlock(panel, 7, 12, 31, 3),
        normalRow = createThemePreviewBlock(panel, 3, 18, 72, 5),
        activeRow = createThemePreviewBlock(panel, 3, 25, 72, 6),
        accentMark = createThemePreviewBlock(panel, 3, 25, 3, 6),
    }
    return preview
end

local function updateThemePreview(button, palette)
    local preview = button and button.themePreview
    if not preview or not palette then return end
    local background = palette.background or palette.row
    local edge = palette.backgroundEdge or palette.rowEdge or palette.accent
    local header = palette.header or palette.activeRow or palette.row
    local headerEdge = palette.headerEdge or edge
    local row = palette.row or background
    local activeRow = palette.activeRow or row
    local text = palette.text or palette.title
    local accent = palette.accent or palette.activeMark

    preview.panel:SetCenterColor(unpack(background))
    preview.panel:SetEdgeColor(unpack(edge))
    preview.header:SetCenterColor(unpack(header))
    preview.header:SetEdgeColor(unpack(headerEdge))
    preview.titleLine:SetCenterColor(unpack(text))
    preview.titleLine:SetEdgeColor(unpack(text))
    preview.normalRow:SetCenterColor(unpack(row))
    preview.normalRow:SetEdgeColor(unpack(palette.rowEdge or edge))
    preview.activeRow:SetCenterColor(unpack(activeRow))
    preview.activeRow:SetEdgeColor(unpack(palette.activeEdge or edge))
    preview.accentMark:SetCenterColor(unpack(accent))
    preview.accentMark:SetEdgeColor(unpack(accent))
end

local function createColorSwatch(parent, colorKey, x, y, width, height)
    local button = WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    button:SetDimensions(width, height)
    button:SetEnabled(true)
    button:SetMouseEnabled(true)
    button:SetAlpha(1)
    button.tpDisabled = false
    if button.SetClickSound then button:SetClickSound("Click") end
    local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
    bg:SetAnchorFill(button)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    button.bg = bg
    button.colorKey = colorKey
    button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside and not control.tpDisabled then
            openThemeColorPicker(control.colorKey)
        end
    end)
    return button
end

local function styleColorSwatch(button, colorKey, disabled, palette)
    if not button then return end
    palette = palette or getAppearancePalette()
    local color = getThemeColor(colorKey)
    if button.bg then
        button.bg:SetCenterColor(unpack(color))
        button.bg:SetEdgeColor(unpack(disabled and palette.rowEdge or palette.activeEdge or palette.rowEdge))
    end
    button.tpDisabled = disabled and true or false
    if TP.UI and TP.UI.SetButtonEnabled then
        TP.UI:SetButtonEnabled(button, not button.tpDisabled)
    else
        button:SetEnabled(not button.tpDisabled)
        button:SetMouseEnabled(not button.tpDisabled)
        button:SetAlpha(button.tpDisabled and 0.42 or 1)
    end
end

local function setScrollContentHeight(window, height)
    window.scrollChild:SetDimensions(APPEARANCE_CONTENT_WIDTH, math.max(APPEARANCE_SCROLL_HEIGHT, height + 12))
    ZO_Scroll_UpdateScrollBar(window.scrollViewport, true)
end

setControlPosition = function(control, parent, x, y, width, height)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, height)
end

resolveAppearanceScrollControls = function(viewport)
    if not viewport or type(viewport.GetNamedChild) ~= "function" then
        return nil, nil
    end

    local scrollArea = viewport:GetNamedChild("Scroll")
    local scrollChild = scrollArea and scrollArea.GetNamedChild
        and scrollArea:GetNamedChild("Child") or nil
    if not scrollChild then
        scrollChild = viewport:GetNamedChild("ScrollChild")
    end
    if not scrollArea and scrollChild and scrollChild.GetParent then
        scrollArea = scrollChild:GetParent()
    end
    return scrollArea, scrollChild
end

local function discardIncompleteAppearanceWindow(window)
    if window then
        window:SetHidden(true)
        if TP.UI and TP.UI.childWindows then TP.UI.childWindows[window] = nil end
        if TP.UI and TP.UI.activeChildWindow == window then TP.UI.activeChildWindow = nil end
    end
    if TP.AppearanceWindow == window then TP.AppearanceWindow = nil end
    if TP.UI and TP.UI.UpdateChildWindowEscapeActionLayer then
        TP.UI:UpdateChildWindowEscapeActionLayer()
    end
    TP.NotifyError("TP-THEME-002")
end

local function createAppearanceWindow()
    if TP.AppearanceWindow then return TP.AppearanceWindow end
    if not TP.UI or type(TP.UI.CreateChildWindow) ~= "function" then return nil end

    appearanceWindowSerial = appearanceWindowSerial + 1
    local serial = appearanceWindowSerial
    local window = TP.UI:CreateChildWindow("TrialPositionsAppearanceWindow" .. tostring(serial))
    if window then window.tpAppearanceSerial = serial end
    if not window then
        discardIncompleteAppearanceWindow(nil)
        return nil
    end
    window:SetDimensions(APPEARANCE_WINDOW_WIDTH, APPEARANCE_WINDOW_HEIGHT)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local palette = getAppearancePalette()
    local bg = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    bg:SetAnchorFill(window)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    window.bg = bg

    local header = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    header:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    header:SetDimensions(APPEARANCE_WINDOW_WIDTH, 38)
    header:SetEdgeTexture(nil, 1, 1, 1)
    window.header = header
    window.headerLabel = createAppearanceLabel(header, "APPEARANCE & DESIGNS", 14, 0,
        APPEARANCE_WINDOW_WIDTH - 28, 38, TP.GetThemedFont("BOLD_FONT", 15), palette.title)

    local viewport = WINDOW_MANAGER:CreateControlFromVirtual(
        "TrialPositionsAppearanceScroll" .. tostring(serial), window, "ZO_ScrollContainer")
    if not viewport then
        discardIncompleteAppearanceWindow(window)
        return nil
    end
    ZO_Scroll_Initialize(viewport)
    viewport.useScrollbar = true
    viewport.scrollIndicatorEnabled = false
    viewport.useFadeGradient = false

    -- Resolve the actual ESO template hierarchy, including the outer-child
    -- lookup used by the main panel and the other assignment dialogs.
    local scrollArea, scrollChild = resolveAppearanceScrollControls(viewport)
    if not scrollArea or not scrollChild then
        -- Retire the partial top-level control and retry with fresh unique
        -- virtual-control names on the next open attempt.
        discardIncompleteAppearanceWindow(window)
        return nil
    end
    if scrollChild.GetParent and scrollChild.SetParent and scrollChild:GetParent() ~= scrollArea then
        scrollChild:SetParent(scrollArea)
    end
    scrollChild:ClearAnchors()
    scrollChild:SetAnchor(TOPLEFT, scrollArea, TOPLEFT, 0, 0)
    viewport:SetAnchor(TOPLEFT, window, TOPLEFT, 18, APPEARANCE_SCROLL_TOP)
    viewport:SetDimensions(APPEARANCE_CONTENT_WIDTH, APPEARANCE_SCROLL_HEIGHT)
    if TP.UI.ExpandScrollArea then TP.UI:ExpandScrollArea(viewport, scrollArea) end
    if TP.UI.InstallHiddenScrollbarHooksFor then
        TP.UI:InstallHiddenScrollbarHooksFor(viewport, scrollArea)
    end
    window.scrollViewport, window.scrollArea, window.scrollChild = viewport, scrollArea, scrollChild

    window.controls = {}
    window.designCards = window.designCards or {}
    window.baseColorLabels = {}
    window.baseColorSwatches = {}
    window.advancedColorLabels = {}
    window.advancedColorSwatches = {}
    window.showAdvanced = false

    local footerY = 642
    window.undoButton = createAppearanceButton(window, "Undo", 18, footerY, 66, 30,
        TP.UndoThemeEdit)
    window.redoButton = createAppearanceButton(window, "Redo", 90, footerY, 66, 30,
        TP.RedoThemeEdit)
    -- Keep every close path (footer button, Escape/keybind layer, or another
    -- child-window transition) on the same lifecycle. When Appearance was
    -- opened without the main panel, closing it must also leave ESO UI mode.
    -- Previously this cleanup lived only in the footer button callback, so
    -- Escape could hide the editor but leave the cursor/UI mode active.
    window.closeFooterButton = createAppearanceButton(window, "Close", 570, footerY, 102, 30,
        function()
            TP.UI:HideChildWindow(window)
        end)

    window:SetHandler("OnShow", function()
        if scheduleAppearancePreviewBuild then
            scheduleAppearancePreviewBuild(window)
        end
    end)

    window:SetHandler("OnHide", function()
        if TP.UI and TP.UI.HideThemedMenuForParent then
            TP.UI:HideThemedMenuForParent(window)
        end

        local globalCloseInProgress = TP.UI and TP.UI.suppressChildWindowRestore == true
        local preserveUiModeForChild = window.tpKeepUiModeOnHide == true or globalCloseInProgress
        window.tpKeepUiModeOnHide = false
        local shouldExitUIMode = window.openedWithoutMainPanel == true and not preserveUiModeForChild
        window.openedWithoutMainPanel = false
        if shouldExitUIMode and TP.UI and TP.UI.window
            and TP.UI.window:IsHidden() and IsGameCameraUIModeActive() then
            SCENE_MANAGER:SetInUIMode(false)
        end
    end)

    TP.AppearanceWindow = window
    TP.UI:ApplyAuxiliaryWindowOpacity(window)
    return window
end

local function ensureAppearanceStaticControls(window)
    if window.staticControlsCreated then return end
    local parent = window.scrollChild
    local palette = getAppearancePalette()

    window.builtInHeader = createAppearanceLabel(parent, "1. CHOOSE A DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.builtInInstructions = createAppearanceLabel(parent,
        "Choose a built-in or [CUSTOM] card. It becomes active and can be copied below.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    -- Dark and light designs have independent, invisible-scrollbar viewports.
    -- Each side can be scrolled without moving the other side.
    local function createDesignColumn(name)
        local viewport = WINDOW_MANAGER:CreateControlFromVirtual(name .. tostring(appearanceWindowSerial), parent, "ZO_ScrollContainer")
        if not viewport then return nil end
        ZO_Scroll_Initialize(viewport)
        viewport.useScrollbar = true -- retain wheel range; hide the visual scrollbar only.
        viewport.isScrollBarEthereal = true
        viewport.scrollIndicatorEnabled = false
        viewport.useFadeGradient = false
        local scrollArea, scrollChild = resolveAppearanceScrollControls(viewport)
        if not scrollArea or not scrollChild then return nil end
        if scrollChild.GetParent and scrollChild.SetParent and scrollChild:GetParent() ~= scrollArea then
            scrollChild:SetParent(scrollArea)
        end
        scrollChild:ClearAnchors()
        scrollChild:SetAnchor(TOPLEFT, scrollArea, TOPLEFT, 0, 0)
        if TP.UI and TP.UI.ExpandScrollArea then TP.UI:ExpandScrollArea(viewport, scrollArea) end
        if TP.UI and TP.UI.InstallHiddenScrollbarHooksFor then
            TP.UI:InstallHiddenScrollbarHooksFor(viewport, scrollArea)
        end
        viewport.useScrollbar = true
        viewport.isScrollBarEthereal = true
        viewport:SetDimensions(DESIGN_COLUMN_WIDTH, DESIGN_GALLERY_HEIGHT)
        return viewport, scrollArea, scrollChild
    end
    local darkViewport, darkArea, darkChild = createDesignColumn("TrialPositionsAppearanceDarkGallery")
    local lightViewport, lightArea, lightChild = createDesignColumn("TrialPositionsAppearanceLightGallery")
    if not darkViewport or not lightViewport then
        return false
    end
    window.darkDesignViewport, window.darkDesignScrollArea, window.darkDesignScrollChild = darkViewport, darkArea, darkChild
    window.lightDesignViewport, window.lightDesignScrollArea, window.lightDesignScrollChild = lightViewport, lightArea, lightChild
    window.darkDesignCards, window.lightDesignCards = {}, {}
    window.designCards = {}
    window.darkDesignsLabel = createAppearanceLabel(parent, "DARK DESIGNS", 0, 0,
        DESIGN_COLUMN_WIDTH, 18, TP.GetThemedFont("BOLD_FONT", 11), palette.section)
    window.lightDesignsLabel = createAppearanceLabel(parent, "LIGHT DESIGNS", 0, 0,
        DESIGN_COLUMN_WIDTH, 18, TP.GetThemedFont("BOLD_FONT", 11), palette.section)

    window.customHeader = createAppearanceLabel(parent, "2. CREATE YOUR OWN DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.copyInstructions = createAppearanceLabel(parent,
        "Give the active design a name, then create a separate copy. The built-in or saved source stays unchanged.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.copySourceLabel = createAppearanceLabel(parent, "Starting design: Midnight Slate", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 20, TP.GetThemedFont("MEDIUM_FONT", 12), palette.text)
    window.nameLabel = createAppearanceLabel(parent, "Name your copy", 0, 0, 300, 22,
        TP.GetThemedFont("MEDIUM_FONT", 12), palette.zoneText)

    local nameBackdrop = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    nameBackdrop:SetEdgeTexture(nil, 1, 1, 1)
    window.nameBackdrop = nameBackdrop
    local nameEdit = WINDOW_MANAGER:CreateControl(nil, parent, CT_EDITBOX)
    nameEdit:SetFont(TP.GetPlainThemedFont("ZoFontGame"))
    nameEdit:SetMaxInputChars(40)
    nameEdit:SetMouseEnabled(true)
    -- Do not reserve normal keybindings while Appearance is merely visible.
    -- StyleEditableField enables keyboard input only after this field gains focus.
    nameEdit.tpKeyboardAllowed = true
    nameEdit:SetKeyboardEnabled(false)
    nameEdit:SetEditEnabled(true)
    nameEdit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    nameEdit:SetHandler("OnEscape", function()
        TP.UI:CancelActiveChildWindow(window)
    end)
    nameEdit:SetHandler("OnTextChanged", function(control)
        if window.refreshing then return end
        local value = TP.TrimText(control:GetText(), 40)
        if TP.ThemeDraft then
            TP.ThemeDraft.pendingCustomThemeName = value
        else
            TP.PendingCustomThemeName = value
        end
        local selected = getSelectedPreset()
        if window.createCopyButton then
            updateAppearanceButton(window.createCopyButton, "Create copy", "primary",
                TP.ThemeDraft ~= nil or value == "")
        end
        if window.renameButton then
            updateAppearanceButton(window.renameButton, "Rename design", "primary",
                not TP.ThemeDraft or selected == nil or value == "")
        end
    end)
    nameEdit.background = nameBackdrop
    if TP.UI and TP.UI.StyleEditableField then
        TP.UI:StyleEditableField(nameEdit, nameBackdrop, palette, true)
    end
    window.nameEdit = nameEdit
    table.insert(window.controls, nameEdit)

    window.createCopyButton = createAppearanceButton(parent, "Create copy", 0, 0, 224, 28,
        function()
            TP.PendingCustomThemeName = TP.TrimText(window.nameEdit:GetText(), 40)
            if window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.CreateCustomThemePreset()
        end)
    window.renameButton = createAppearanceButton(parent, "Rename design", 0, 0, 224, 28,
        function()
            if TP.ThemeDraft then TP.ThemeDraft.pendingCustomThemeName = TP.TrimText(window.nameEdit:GetText(), 40) end
            if window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.RenameSelectedCustomTheme()
        end)
    window.editSelectedButton = createAppearanceButton(parent, "Edit selected design", 0, 0, 224, 30,
        TP.EditSelectedCustomTheme)
    window.inlineSaveButton = createAppearanceButton(parent, "Save", 0, 0, 108, 30,
        function()
            if window.nameEdit and window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.SaveThemeEdits()
        end)
    window.inlineDiscardButton = createAppearanceButton(parent, "Discard", 116, 0, 108, 30,
        function()
            if window.nameEdit and window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.DiscardThemeEdits()
        end)
    window.exportThemeButton = createAppearanceButton(parent, "Export", 0, 0, 150, 28,
        function() openThemeExportPicker() end)
    window.importThemeButton = createAppearanceButton(parent, "Import", 0, 0, 150, 28,
        function()
            TP.RefreshAppearanceWindow()
            openThemeTransferWindow("import")
        end)
    window.organizeThemesButton = createAppearanceButton(parent, "Organize", 0, 0, 150, 28,
        function() openThemeOrganizer("organize") end)
    window.binThemesButton = createAppearanceButton(parent, "Bin", 0, 0, 150, 28,
        function() openThemeOrganizer("bin") end)

    window.myDesignsHeader = createAppearanceLabel(parent, "3. MANAGE SELECTED DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.myDesignsInstructions = createAppearanceLabel(parent,
        "Select a [CUSTOM] card above to edit it below. Delete saved designs in Organize.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.customEmptyLabel = createAppearanceLabel(parent,
        "No custom designs yet. Select a built-in design above, enter a name below and create a copy.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 36, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.manageHint = createAppearanceLabel(parent, "", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 28, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    window.customizeHeader = createAppearanceLabel(parent, "4. CUSTOMIZE YOUR DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.customizeDescription = createAppearanceLabel(parent,
        "Color controls are locked until you select a saved design and choose Edit selected design.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    for index, field in ipairs(BASE_COLOR_FIELDS) do
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local x = column * 330
        local y = row * 34
        window.baseColorLabels[index] = createAppearanceLabel(parent, field.name, 0, 0, 270, 28,
            TP.GetPlainThemedFont("ZoFontGame"), palette.text)
        window.baseColorSwatches[index] = createColorSwatch(parent, field.key, 0, 0, 34, 26)
    end

    window.advancedToggle = createAppearanceButton(parent, "Advanced mode", 0, 0,
        180, 28, function()
            window.showAdvanced = not window.showAdvanced
            TP.RefreshAppearanceWindow()
        end, {alignment = TEXT_ALIGN_LEFT, labelInset = 8})
    window.advancedDescription = createAppearanceLabel(parent,
        "Advanced mode exposes individual color overrides. These take priority over the coordinated base colors.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 24, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    for index, field in ipairs(ADVANCED_COLOR_FIELDS) do
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local x = column * 330
        local y = row * 30
        window.advancedColorLabels[index] = createAppearanceLabel(parent, field.name, 0, 0,
            275, 26, TP.GetPlainThemedFont("ZoFontGame"), palette.text)
        window.advancedColorSwatches[index] = createColorSwatch(parent, field.key, 0, 0, 34, 24)
    end

    window.opacityHeader = createAppearanceLabel(parent, "WINDOW OPACITY", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.opacityDescription = createAppearanceLabel(parent,
        "Adjusts window surfaces only. Text and controls stay opaque (30–100%).", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 24, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.opacityValue = createAppearanceLabel(parent, "90%", 0, 0, 52, 24,
        TP.GetThemedFont("BOLD_FONT", 13), palette.text, TEXT_ALIGN_RIGHT)
    window.opacitySlider = WINDOW_MANAGER:CreateControlFromVirtual(
        "TrialPositionsAppearanceOpacitySlider" .. tostring(appearanceWindowSerial), parent, "ZO_Slider")
    window.opacitySlider:SetMinMax(30, 100)
    window.opacitySlider:SetValueStep(1)
    window.opacitySlider:SetMouseEnabled(true)
    window.opacitySliderBackdrop = window.opacitySlider.GetNamedChild
        and window.opacitySlider:GetNamedChild("Backdrop") or nil
    window.opacitySliderThumb = window.opacitySlider.GetThumbTextureControl
        and window.opacitySlider:GetThumbTextureControl() or nil
    window.opacitySlider:SetHandler("OnValueChanged", function(control, value)
        if window.refreshing or not TP.SV then return end
        local numericValue = tonumber(value)
        if not numericValue or numericValue ~= numericValue
            or numericValue == math.huge or numericValue == -math.huge then
            return
        end
        numericValue = math.max(30, math.min(100, math.floor(numericValue + 0.5)))
        local current = TP.UI and TP.UI.GetWindowOpacityValue
            and TP.UI:GetWindowOpacityValue() or 95
        if current == numericValue then return end

        -- This is a global preference: apply and persist it immediately,
        -- independently of any active custom-theme Save/Discard transaction.
        TP.SV.windowOpacity = numericValue
        window.opacityValue:SetText(tostring(numericValue) .. "%")
        if TP.UI and TP.UI.ApplyOpacity then TP.UI:ApplyOpacity() end
    end)

    window.staticControlsCreated = true
    return true
end

-- Theme previews contain several native ESO controls. Build them in small,
-- one-shot batches after the gallery is visible instead of creating every
-- miniature in the same frame as the Appearance window. This is a finite
-- queue, not a recurring update loop; it pauses while the window is hidden.
local THEME_PREVIEW_BATCH_SIZE = 3
local THEME_PREVIEW_BATCH_DELAY_MS = 10

scheduleAppearancePreviewBuild = function(window)
    if not window or window.themePreviewBuildScheduled then return end
    local queue = window.pendingThemePreviewCards
    local nextIndex = window.pendingThemePreviewIndex or 1
    if type(queue) ~= "table" or nextIndex > #queue then return end

    local function buildNextBatch()
        if window and not window:IsHidden() then
            local processed = 0
            while nextIndex <= #queue and processed < THEME_PREVIEW_BATCH_SIZE do
                local button = queue[nextIndex]
                nextIndex = nextIndex + 1
                processed = processed + 1
                if button then
                    button.tpPreviewQueued = false
                    local palette = button.tpPreviewPalette
                    if not button:IsHidden() and palette then
                        if not button.themePreview then
                            button.themePreview = createThemePreview(button)
                        end
                        if button.tpPreviewPaletteApplied ~= palette then
                            updateThemePreview(button, palette)
                            button.tpPreviewPaletteApplied = palette
                        end
                    end
                end
            end
        else
            -- Keep the remaining queue for the next time Appearance is shown.
            window.themePreviewBuildScheduled = false
            return
        end

        window.pendingThemePreviewIndex = nextIndex
        if nextIndex <= #queue then
            local updateId = "TrialPositions_AppearancePreview_"
                .. tostring(window.tpAppearanceSerial) .. "_" .. tostring(nextIndex)
            EVENT_MANAGER:RegisterForUpdate(updateId, THEME_PREVIEW_BATCH_DELAY_MS,
                buildNextBatch, true)
        else
            window.pendingThemePreviewCards = nil
            window.pendingThemePreviewIndex = nil
            window.themePreviewBuildScheduled = false
        end
    end

    window.themePreviewBuildScheduled = true
    local updateId = "TrialPositions_AppearancePreview_"
        .. tostring(window.tpAppearanceSerial) .. "_" .. tostring(nextIndex)
    EVENT_MANAGER:RegisterForUpdate(updateId, THEME_PREVIEW_BATCH_DELAY_MS,
        buildNextBatch, true)
end

local function queueAppearancePreview(window, button, palette)
    button.tpPreviewPalette = palette
    if button.themePreview then
        if button.tpPreviewPaletteApplied ~= palette then
            updateThemePreview(button, palette)
            button.tpPreviewPaletteApplied = palette
        end
        return
    end
    if button.tpPreviewQueued then return end
    window.pendingThemePreviewCards = window.pendingThemePreviewCards or {}
    window.pendingThemePreviewCards[#window.pendingThemePreviewCards + 1] = button
    button.tpPreviewQueued = true
end

-- Shared handler: installed once per pooled card. Metadata is stored on the
-- card itself, so every Appearance refresh avoids allocating new closures or
-- replacing native event handlers for the same control.
local function onDesignCardMouseUp(control, mouseButton, upInside)
    if not upInside then return end
    local window = control.tpAppearanceWindow
    if not window or control.tpDisabled then return end

    if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
        if control.themeId ~= nil then
            setActiveTheme("custom:" .. tostring(control.themeId))
        elseif control.themeValue then
            setActiveTheme(control.themeValue)
        end
        return
    end

    if mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT then return end
    local isCustom = control.tpCardIsCustom == true
    -- Built-in designs are read-only seeds. Users can copy one into their own
    -- custom collection, but the original built-in palette is never exportable.
    if not isCustom then return end
    local themeId = control.themeId
    local selection = "custom:" .. tostring(themeId)
    local menuItems = {
        {label = "Export this custom design", callback = function()
            local code, err = TP.ExportCustomThemes({selection})
            if not code then
                TP.NotifyWarning(nil, err or "Could not export this custom design.")
                return
            end
            local appearance = TP.AppearanceWindow
            if appearance then appearance.tpKeepUiModeOnHide = true end
            openThemeTransferWindow("export", {selection})
        end},
    }

    if isCustom then
        menuItems[#menuItems + 1] = {separator = true}
        menuItems[#menuItems + 1] = {label = "Move to Bin", tone = "danger", callback = function()
            local saved = TP.SV
            local foundIndex, foundPreset
            for i, preset in ipairs((saved and saved.customThemes) or {}) do
                if isThemeRecord(preset) and tostring(preset.id) == tostring(themeId) then
                    foundIndex, foundPreset = i, preset
                    break
                end
            end
            if not foundPreset then
                TP.NotifyWarning(nil, "This custom design no longer exists.")
                return
            end
            local previousTrashCount = #getThemeTrash()
            local copy = deepCopy(foundPreset)
            copy.deletedAt = GetTimeStamp and GetTimeStamp() or 0
            pushThemeTrash(copy)
            table.remove(saved.customThemes, foundIndex)
            if saved.theme == "custom" and tostring(saved.selectedCustomTheme) == tostring(themeId) then
                saved.theme, saved.selectedCustomTheme = "dark", nil
                if TP.UI and TP.UI.ApplyTheme then TP.UI:ApplyTheme() end
            end
            if TP.Themes and TP.Themes.InvalidateCustomPaletteCache then
                TP.Themes:InvalidateCustomPaletteCache()
            end
            if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
            if previousTrashCount >= THEME_TRASH_LIMIT then
                TP.NotifySuccess("Design moved to the Bin. The oldest entry was discarded to keep only the 20 most recent designs.")
            else
                TP.NotifySuccess("Design moved to the Bin.")
            end
        end}
    end

    if TP.UI and TP.UI.ShowThemedMenu then
        TP.UI:ShowThemedMenu(control, menuItems, {parentWindow = window})
    end
end

local function ensureDesignCard(window, index, parent, pool)
    pool = pool or window.designCards
    local button = pool[index]
    if button then return button end

    button = createAppearanceButton(parent, "", 0, 0,
        DESIGN_CARD_WIDTH, DESIGN_CARD_HEIGHT,
        nil, {alignment = TEXT_ALIGN_LEFT, labelInset = 17, rightInset = 96})
    local mark = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
    mark:SetAnchor(TOPLEFT, button, TOPLEFT, 0, 0)
    mark:SetDimensions(5, DESIGN_CARD_HEIGHT)
    mark:SetEdgeTexture(nil, 1, 1, 1)
    button.accentMark = mark
    button.tpAppearanceWindow = window
    button.tpLayoutParent = parent
    button:SetHandler("OnMouseUp", onDesignCardMouseUp)
    -- themePreview is intentionally created later in small visible batches.
    button.themePreview = nil
    button.tpPreviewQueued = false
    pool[index] = button
    window.designCards[#window.designCards + 1] = button
    return button
end

local function refreshAppearanceLayout(window)
    local parent = window.scrollChild
    local palette = getAppearancePalette()
    local y = 0
    local editing = TP.ThemeDraft ~= nil
    local selectedPreset = getSelectedPreset()
    local workingSV = getWorkingSV()
    local customThemes = workingSV and type(workingSV.customThemes) == "table"
        and workingSV.customThemes or {}
    local activeName = getActiveDesignName()
    local canRename = editing and selectedPreset ~= nil
    local canCreateCopy = not editing and TP.TrimText(TP.PendingCustomThemeName or "") ~= ""
    local canEditSelected = not editing and selectedPreset ~= nil
    local canCustomize = editing and selectedPreset ~= nil

    window.headerLabel:SetColor(unpack(palette.title))
    window.headerLabel:SetFont(TP.GetThemedFont("BOLD_FONT", 15))
    window.builtInHeader:SetColor(unpack(palette.section))
    window.customHeader:SetColor(unpack(palette.section))
    window.customHeader:SetText(editing and "2. EDIT YOUR DESIGN" or "2. CREATE YOUR OWN DESIGN")
    window.myDesignsHeader:SetColor(unpack(palette.section))
    window.customizeHeader:SetColor(unpack(palette.section))
    window.opacityHeader:SetColor(palette.section[1], palette.section[2], palette.section[3], 1)
    window.nameLabel:SetColor(unpack(palette.zoneText))

    -- Step 1: every built-in card applies immediately. During a custom edit
    -- transaction switching is paused and the reason is stated explicitly.
    setControlPosition(window.builtInHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    window.builtInInstructions:SetText(editing
        and "Design switching is paused while you edit. Finish with Save or Discard below to unlock the cards."
        or "Choose a built-in or [CUSTOM] card. It becomes active and can be copied below.")
    window.builtInInstructions:SetColor(unpack(palette.zoneText))
    setControlPosition(window.builtInInstructions, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
    y = y + 34

    local galleryHeaderY = y
    setControlPosition(window.darkDesignsLabel, parent, 0, galleryHeaderY, DESIGN_COLUMN_WIDTH, 20)
    setControlPosition(window.lightDesignsLabel, parent, DESIGN_COLUMN_WIDTH + DESIGN_COLUMN_GAP,
        galleryHeaderY, DESIGN_COLUMN_WIDTH, 20)
    window.darkDesignsLabel:SetColor(unpack(palette.section))
    window.lightDesignsLabel:SetColor(unpack(palette.section))
    local galleryY = galleryHeaderY + 22
    setControlPosition(window.darkDesignViewport, parent, 0, galleryY, DESIGN_COLUMN_WIDTH, DESIGN_GALLERY_HEIGHT)
    setControlPosition(window.lightDesignViewport, parent, DESIGN_COLUMN_WIDTH + DESIGN_COLUMN_GAP,
        galleryY, DESIGN_COLUMN_WIDTH, DESIGN_GALLERY_HEIGHT)

    local darkEntries, lightEntries = {}, {}
    for _, theme in ipairs(BUILT_IN_THEMES) do
        local cardPalette = TP.UI:GetBuiltInPalette(theme.value)
        local target = isLightDesignPalette(cardPalette) and lightEntries or darkEntries
        target[#target + 1] = {
            name = theme.name, selection = theme.value,
            themeValue = theme.value, palette = cardPalette, isCustom = false,
        }
    end
    for _, preset in ipairs(customThemes) do
        if isThemeRecord(preset) then
            local cardPalette = TP.Themes:GetCustomThemePalette(preset.id, preset.colors)
                or TP.UI:GetBuiltInPalette("dark")
            local target = isLightDesignPalette(cardPalette) and lightEntries or darkEntries
            target[#target + 1] = {
                name = tostring(preset.name or "My design"), selection = "custom:" .. tostring(preset.id),
                themeId = preset.id,
                palette = cardPalette, isCustom = true,
            }
        end
    end

    local activeSelection = activeThemeSelection()
    local function layoutDesignColumn(entries, scrollChild, pool)
        local contentY = 4
        for index, entry in ipairs(entries) do
            local button = ensureDesignCard(window, index, scrollChild, pool)
            if button:IsHidden() then button:SetHidden(false) end
            local cardY = contentY
            if button.tpLayoutParent ~= scrollChild or button.tpLayoutY ~= cardY then
                setControlPosition(button, scrollChild, 0, cardY, DESIGN_CARD_WIDTH, DESIGN_CARD_HEIGHT)
                button.tpLayoutParent, button.tpLayoutY = scrollChild, cardY
            end
            button.themeValue, button.themeId = entry.themeValue, entry.themeId
            button.tpCardIsCustom = entry.isCustom == true
            button.tpPreviewPalette = entry.palette
            local active = activeSelection == entry.selection
            local displayName = (entry.isCustom and "[CUSTOM] " or "") .. entry.name
            local cardState = active and "active" or "normal"
            if button.tpCardText ~= (displayName .. (active and "   • ACTIVE" or ""))
                or button.tpCardState ~= cardState
                or button.tpCardDisabled ~= editing
                or button.tpCardPalette ~= entry.palette then
                updateAppearanceButton(button, displayName .. (active and "   • ACTIVE" or ""),
                    cardState, editing, entry.palette)
                button.tpCardText = displayName .. (active and "   • ACTIVE" or "")
                button.tpCardState = cardState
                button.tpCardDisabled = editing
                button.tpCardPalette = entry.palette
                local accent = entry.palette.accent or entry.palette.activeMark or entry.palette.text
                button.accentMark:SetCenterColor(unpack(accent))
                button.accentMark:SetEdgeColor(unpack(accent))
            end
            queueAppearancePreview(window, button, entry.palette)
            contentY = contentY + DESIGN_CARD_HEIGHT + DESIGN_CARD_ROW_GAP
        end
        for index = #entries + 1, #pool do pool[index]:SetHidden(true) end
        scrollChild:SetDimensions(DESIGN_SCROLL_CONTENT_WIDTH, math.max(DESIGN_GALLERY_HEIGHT, contentY + 4))
    end
    layoutDesignColumn(darkEntries, window.darkDesignScrollChild, window.darkDesignCards)
    layoutDesignColumn(lightEntries, window.lightDesignScrollChild, window.lightDesignCards)
    ZO_Scroll_UpdateScrollBar(window.darkDesignViewport, true)
    ZO_Scroll_UpdateScrollBar(window.lightDesignViewport, true)
    if TP.UI and TP.UI.HideScrollDecorationsFor then
        TP.UI:HideScrollDecorationsFor(window.darkDesignViewport, window.darkDesignScrollArea)
        TP.UI:HideScrollDecorationsFor(window.lightDesignViewport, window.lightDesignScrollArea)
    end
    y = y + 22 + DESIGN_GALLERY_HEIGHT + 10

    -- Window opacity is intentionally always available and applies immediately.
    y = y + 6
    setControlPosition(window.opacityHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    setControlPosition(window.opacityDescription, parent, 0, y, 520, 24)
    window.opacityDescription:SetText("Adjusts window surfaces only; text and controls stay opaque. Default: 95%.")
    window.opacityDescription:SetColor(palette.zoneText[1], palette.zoneText[2], palette.zoneText[3], 1)
    setControlPosition(window.opacityValue, parent, APPEARANCE_CONTENT_WIDTH - 62, y, 62, 24)
    window.opacityValue:SetColor(palette.text[1], palette.text[2], palette.text[3], 1)
    y = y + 28
    setControlPosition(window.opacitySlider, parent, 0, y, APPEARANCE_CONTENT_WIDTH - 10, 24)
    local sliderEdge = palette.activeEdge or palette.section
    if window.opacitySliderBackdrop then
        window.opacitySliderBackdrop:SetCenterColor(unpack(palette.row))
        window.opacitySliderBackdrop:SetEdgeColor(sliderEdge[1], sliderEdge[2], sliderEdge[3], 1)
    end
    if window.opacitySliderThumb then
        window.opacitySliderThumb:SetColor(sliderEdge[1], sliderEdge[2], sliderEdge[3], 1)
    end
    local opacity = TP.UI and TP.UI.GetWindowOpacityValue
        and TP.UI:GetWindowOpacityValue() or 95
    window.opacityValue:SetText(tostring(opacity) .. "%")
    window.refreshing = true
    window.opacitySlider:SetValue(opacity)
    window.refreshing = false
    y = y + 42

    -- Step 2: the current design is the explicit source. No hidden prerequisite:
    -- enter a name and press the adjacent, highlighted Create copy button.
    setControlPosition(window.customHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    local copyInstructions
    if editing and selectedPreset then
        copyInstructions = "Rename this saved design, or finish with Save / Discard."
    elseif editing then
        copyInstructions = "Finish the current edit with Save or Discard before creating a copy."
    else
        copyInstructions = "The active design is your starting point. Enter a name and choose Create copy; the source stays unchanged."
    end
    window.copyInstructions:SetText(copyInstructions)
    window.copyInstructions:SetColor(unpack(palette.zoneText))
    setControlPosition(window.copyInstructions, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
    y = y + 32

    window.copySourceLabel:SetText(editing and ("Editing design: " .. (selectedPreset and selectedPreset.name or "No design selected"))
        or ("Starting design: " .. activeName))
    window.copySourceLabel:SetColor(unpack(editing and palette.activeText or palette.text))
    setControlPosition(window.copySourceLabel, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 20)
    y = y + 22

    window.nameLabel:SetText(editing and selectedPreset and "New name for this design"
        or (editing and "No design selected" or "Name your copy"))
    setControlPosition(window.nameLabel, parent, 0, y, 300, 20)
    y = y + 20
    setControlPosition(window.nameBackdrop, parent, 0, y, 420, 30)
    setControlPosition(window.nameEdit, parent, 6, y, 408, 30)
    if TP.UI and TP.UI.StyleEditableField then
        TP.UI:StyleEditableField(window.nameEdit, window.nameBackdrop, palette, true)
    else
        window.nameBackdrop:SetCenterColor(unpack(palette.editBackground or palette.row))
        window.nameBackdrop:SetEdgeColor(unpack(palette.editBorder or palette.rowEdge))
    end
    window.nameEdit:SetFont(TP.GetPlainThemedFont("ZoFontGame"))
    window.nameEdit:SetColor(unpack(palette.text))
    local nameEditEnabled = not editing or canRename
    window.nameEdit.tpKeyboardAllowed = nameEditEnabled
    window.nameEdit:SetEditEnabled(nameEditEnabled)
    window.nameEdit:SetMouseEnabled(nameEditEnabled)
    window.nameEdit:SetKeyboardEnabled(nameEditEnabled and window.nameEdit:HasFocus() or false)
    window.nameEdit:SetAlpha(nameEditEnabled and 1 or 0.42)
    window.refreshing = true
    if not window.nameEdit:HasFocus() then
        local pendingName = editing and TP.ThemeDraft.pendingCustomThemeName or TP.PendingCustomThemeName or ""
        if window.nameEdit:GetText() ~= pendingName then window.nameEdit:SetText(pendingName) end
    end
    window.refreshing = false

    setControlPosition(window.createCopyButton, parent, 430, y, 224, 30)
    setControlPosition(window.renameButton, parent, 430, y, 224, 30)
    window.createCopyButton:SetHidden(editing)
    window.renameButton:SetHidden(not canRename)
    updateAppearanceButton(window.createCopyButton, "Create copy", "primary", not canCreateCopy, palette)
    updateAppearanceButton(window.renameButton, "Rename design", "primary",
        not canRename or TP.TrimText(TP.ThemeDraft and TP.ThemeDraft.pendingCustomThemeName or "") == "", palette)
    y = y + 38

    -- Saved designs are listed before their actions: select first, then edit.
    setControlPosition(window.myDesignsHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    local designsHint
    if editing then
        designsHint = "Design selection is locked during editing. Use Save or Discard below to finish."
    elseif selectedPreset then
        designsHint = "A [CUSTOM] design is active. Choose Edit selected design to change it."
    else
        designsHint = "Select a [CUSTOM] card above, then choose Edit selected design."
    end
    window.myDesignsInstructions:SetText(designsHint)
    window.myDesignsInstructions:SetColor(unpack(palette.zoneText))
    setControlPosition(window.myDesignsInstructions, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
    y = y + 32

    if #customThemes == 0 then
        window.customEmptyLabel:SetHidden(false)
        window.customEmptyLabel:SetText("No custom designs yet. Select any built-in design above and create a copy below.")
        setControlPosition(window.customEmptyLabel, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
        window.customEmptyLabel:SetColor(unpack(palette.zoneText))
        y = y + 32
    else
        window.customEmptyLabel:SetHidden(true)
    end

    -- Outside an edit, offer Edit only for a saved custom design. During an
    -- edit transaction, Save and Discard occupy this same left-aligned slot;
    -- deletion remains exclusively in Organize, where undo/trash is managed.
    setControlPosition(window.editSelectedButton, parent, 0, y, 224, 30)
    setControlPosition(window.inlineSaveButton, parent, 0, y, 108, 30)
    setControlPosition(window.inlineDiscardButton, parent, 116, y, 108, 30)
    window.editSelectedButton:SetHidden(not canEditSelected)
    window.inlineSaveButton:SetHidden(not editing)
    window.inlineDiscardButton:SetHidden(not editing)
    updateAppearanceButton(window.editSelectedButton, "Edit selected design", "primary",
        false, palette)
    updateAppearanceButton(window.inlineSaveButton, "Save", "primary", not editing, palette)
    updateAppearanceButton(window.inlineDiscardButton, "Discard", "normal", not editing, palette)
    if canEditSelected or editing then y = y + 36 end

    -- Transfer actions are paired in a two-column grid; library organization
    -- actions sit directly below them. Every button shares the same width and
    -- visual weight, with no arbitrary default highlight on Export.
    local actionGap = 8
    local actionWidth = (APPEARANCE_CONTENT_WIDTH - actionGap) / 2
    setControlPosition(window.importThemeButton, parent, 0, y, actionWidth, 30)
    setControlPosition(window.exportThemeButton, parent, actionWidth + actionGap, y, actionWidth, 30)
    y = y + 36
    setControlPosition(window.organizeThemesButton, parent, 0, y, actionWidth, 30)
    setControlPosition(window.binThemesButton, parent, actionWidth + actionGap, y, actionWidth, 30)
    updateAppearanceButton(window.importThemeButton, "Import", "normal", editing, palette)
    updateAppearanceButton(window.exportThemeButton, "Export", "normal", editing, palette)
    updateAppearanceButton(window.organizeThemesButton, "Organize", "normal", editing, palette)
    updateAppearanceButton(window.binThemesButton, "Bin", "normal", editing, palette)
    y = y + 36

    local manageHint
    if editing and selectedPreset then
        manageHint = "Save keeps your design changes. Discard restores the last saved design."
    elseif editing then
        manageHint = "No saved design is selected. Save or Discard to finish this edit session."
    elseif selectedPreset then
        manageHint = "Only saved [CUSTOM] designs can be edited. Delete designs in Organize; copy built-ins before exporting."
    else
        manageHint = "Only saved [CUSTOM] designs can be exported. Copy a built-in design first; imported designs become new custom cards."
    end
    window.manageHint:SetText(manageHint)
    window.manageHint:SetColor(unpack(palette.zoneText))
    setControlPosition(window.manageHint, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 28)
    y = y + 30

    -- Color fields are visible but dimmed until the user explicitly enters Edit.
    setControlPosition(window.customizeHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    local description
    if canCustomize then
        description = "Editing " .. tostring(selectedPreset.name or "this design") .. ". Color controls are enabled; Save keeps your changes and Discard reverts them."
    elseif selectedPreset then
        description = "Choose Edit selected design above to unlock its color controls."
    else
        description = "Select a [CUSTOM] design and choose Edit selected design to unlock colors."
    end
    window.customizeDescription:SetText(description)
    window.customizeDescription:SetColor(unpack(palette.zoneText))
    setControlPosition(window.customizeDescription, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 32)
    y = y + 34

    for index, field in ipairs(BASE_COLOR_FIELDS) do
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local x = column * 330
        local rowY = y + row * 34
        setControlPosition(window.baseColorLabels[index], parent, x, rowY, 270, 28)
        window.baseColorLabels[index]:SetText(field.name)
        local labelColor = canCustomize and palette.text or palette.zoneText
        window.baseColorLabels[index]:SetColor(unpack(labelColor))
        setControlPosition(window.baseColorSwatches[index], parent, x + 278, rowY + 1, 36, 26)
        styleColorSwatch(window.baseColorSwatches[index], field.key, not canCustomize, palette)
    end
    y = y + 2 * 34 + 8

    setControlPosition(window.advancedToggle, parent, 0, y, 260, 28)
    updateAppearanceButton(window.advancedToggle,
        window.showAdvanced and "Advanced mode: ON" or "Advanced mode: OFF",
        window.showAdvanced and "primary" or "normal", not canCustomize, palette)
    y = y + 32
    if window.showAdvanced and canCustomize then
        setControlPosition(window.advancedDescription, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 24)
        window.advancedDescription:SetHidden(false)
        window.advancedDescription:SetColor(unpack(palette.zoneText))
        y = y + 24
        for index, field in ipairs(ADVANCED_COLOR_FIELDS) do
            local column = (index - 1) % 2
            local row = math.floor((index - 1) / 2)
            local x = column * 330
            local rowY = y + row * 30
            local label = window.advancedColorLabels[index]
            local swatch = window.advancedColorSwatches[index]
            label:SetHidden(false)
            setControlPosition(label, parent, x, rowY, 275, 26)
            label:SetText(field.name)
            label:SetColor(unpack(palette.text))
            swatch:SetHidden(false)
            setControlPosition(swatch, parent, x + 280, rowY + 1, 34, 24)
            styleColorSwatch(swatch, field.key, false, palette)
        end
        y = y + math.ceil(#ADVANCED_COLOR_FIELDS / 2) * 30 + 8
    else
        window.advancedDescription:SetHidden(true)
        window.showAdvanced = window.showAdvanced and canCustomize or false
        for index = 1, #window.advancedColorLabels do
            window.advancedColorLabels[index]:SetHidden(true)
            window.advancedColorSwatches[index]:SetHidden(true)
        end
    end

    setScrollContentHeight(window, y)

    -- Footer uses the same enabled/disabled treatment as every other action.
    updateAppearanceButton(window.undoButton, "Undo", "normal",
        not editing or not TP.ThemeUndo or #TP.ThemeUndo == 0, palette)
    updateAppearanceButton(window.redoButton, "Redo", "normal",
        not editing or not TP.ThemeRedo or #TP.ThemeRedo == 0, palette)
    updateAppearanceButton(window.inlineSaveButton, "Save", "primary", not editing, palette)
    updateAppearanceButton(window.inlineDiscardButton, "Discard", "normal", not editing, palette)
    updateAppearanceButton(window.closeFooterButton, "Close", "normal", false, palette)

    if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then
        TP.UI:ApplyAuxiliaryWindowOpacity(window)
    end
end

function TP.RefreshAppearanceWindow()
    local window = TP.AppearanceWindow
    if not window then return false end
    ensureAppearanceStaticControls(window)
    if not window.staticControlsCreated then
        discardIncompleteAppearanceWindow(window)
        return false
    end
    refreshAppearanceLayout(window)
    window.appearanceLayoutReady = true
    if not window:IsHidden() then scheduleAppearancePreviewBuild(window) end
    return true
end

function TP.InitializeSettings()
    -- Appearance controls are native TrialPositions UI. No external settings
    -- library is registered or required; construct the window lazily on demand.
    return true
end

function TP.OpenSettings()
    if not TP.InitializeSettings() then return false end
    if not TP.UI then return false end
    if not TP.UI.window then TP.UI:Create() end
    local window = createAppearanceWindow()
    if not window then return false end

    window.openedWithoutMainPanel = not TP.UI.window or TP.UI.window:IsHidden()
    -- The complete gallery/layout is refreshed by every state-changing path.
    -- Re-running it on an unchanged gear-button reopen used to relayout every
    -- control, recalculate custom palettes and restyle every card on the click
    -- frame, which caused the visible micro-stutter users reported.
    if not window.appearanceLayoutReady then
        if not TP.RefreshAppearanceWindow() then return false end
    end
    local shown = TP.UI:ShowChildWindow(window)
    if shown then scheduleAppearancePreviewBuild(window) end
    return shown
end
