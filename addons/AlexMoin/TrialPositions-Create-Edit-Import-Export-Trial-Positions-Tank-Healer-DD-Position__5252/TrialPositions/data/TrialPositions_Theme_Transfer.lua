-- TrialPositions_Theme_Transfer.lua
-- Theme import/export, validation and storage (TPD format).

local TP = TrialPositions
local Model = TP.ThemeModel
local apply_theme_change = Model.apply_theme_change
local isThemeRecord = Model.isThemeRecord
local findCustomThemeIn = Model.findCustomThemeIn

local TPD_TRANSFER_MAX_CHARS = TP.TPA_TRANSFER_LIMITS and TP.TPA_TRANSFER_LIMITS.maxChars or 28000
local TPD_IMPORT_EDIT_MAX_CHARS = TPD_TRANSFER_MAX_CHARS + 1
local TPD_TRANSFER_VERSION = 1
local TPD_MAX_THEMES_PER_BUNDLE = 50
local TPD_REQUIRED_COLORS = {"background", "accent", "text", "clearText"}

local tpdHexEncode = TP.TransferHexEncode
local function tpdHexDecode(value)
    if value == "" then return nil end
    return TP.TransferHexDecode(value)
end

local theme_color_keys, theme_color_set
local function getAllowedThemeColorKeys()
    if theme_color_keys then return theme_color_set, theme_color_keys end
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
    if #keys > 0 then theme_color_set, theme_color_keys = allowed, keys end
    return allowed, keys
end

local function resolveTPDExportSelection(selection, sv)
    if type(selection) ~= "string" then
        return nil, "Select a valid custom design to export."
    end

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
    local code = payload .. "\nCHECK;" .. TP.TransferChecksum(payload)
    if #code > TPD_TRANSFER_MAX_CHARS then
        return nil, "This TPD bundle is too large to share. Export fewer designs at once."
    end
    return code, #uniqueSelections
end

local function normalizeTPDInput(code)
    if type(code) ~= "string" then return nil, "Paste a complete TPD design bundle first." end

    if #code > TPD_TRANSFER_MAX_CHARS then
        return nil, "This TPD bundle is too large to import. Export fewer designs at once."
    end
    if TP.TrimText(code, TPD_TRANSFER_MAX_CHARS + 1) == "" then
        return nil, "Paste a complete TPD design bundle first."
    end

    code = TP.NormalizeTransferEnvelope(code)

    code = code:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")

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
    if TP.TransferChecksum(payload) ~= string.upper(check) then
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

    local source, parseError = parseTPDCode(code)
    if not source then return false, parseError end
    if TP.ThemeDraft then
        return false, "Finish the current design edit with Save or Discard before importing designs."
    end
    if not TP.SV then return false, "Appearance settings are not ready. Please try again." end

    local stagedThemes, used_ids, used_names = {}, {}, {}
    local savedTrash = type(TP.SV.customThemeTrash) == "table" and TP.SV.customThemeTrash or {}
    local existing = type(TP.SV.customThemes) == "table" and TP.SV.customThemes or {}
    for index, preset in pairs(existing) do
        stagedThemes[index] = preset
        if isThemeRecord(preset) then
            used_ids[tostring(preset.id)] = true
            if type(preset.name) == "string" then used_names[string.lower(preset.name)] = true end
        end
    end
    for _, preset in ipairs(savedTrash) do
        if isThemeRecord(preset) then used_ids[tostring(preset.id)] = true end
    end
    local stagedNextId = TP.SafeIdCounter(TP.SV.nextCustomThemeId)
    local importedNames, lastId = {}, nil
    for _, incoming in ipairs(source.themes) do
        local id
        repeat
            id = "tp_theme_" .. tostring(stagedNextId)
            stagedNextId = stagedNextId + 1
        until not used_ids[id]
        used_ids[id] = true
        local safeName, suffix = incoming.name, 2
        while used_names[string.lower(safeName)] do
            safeName = string.format("%s (%d)", incoming.name, suffix)
            suffix = suffix + 1
        end
        used_names[string.lower(safeName)] = true
        stagedThemes[#stagedThemes + 1] = {id = id, name = safeName, colors = incoming.colors}
        importedNames[#importedNames + 1] = safeName
        lastId = id
    end

    TP.SV.customThemes = stagedThemes
    TP.SV.customThemeTrash = savedTrash
    TP.SV.nextCustomThemeId = stagedNextId
    TP.SV.selectedCustomTheme = lastId
    TP.SV.theme = "custom"
    TP.SV.pendingCustomThemeName = ""
    TP.PendingCustomThemeName = ""
    if TP.Themes and TP.Themes.InvalidateCustomPaletteCache then TP.Themes:InvalidateCustomPaletteCache() end
    apply_theme_change()
    TP.NotifySuccess(string.format("Imported and saved %d design%s.", #importedNames, #importedNames == 1 and "" or "s"))
    return true, #importedNames, importedNames
end

local TPD_TRANSFER_LIMITS = {
    maxChars = TPD_TRANSFER_MAX_CHARS,
    importEditMaxChars = TPD_IMPORT_EDIT_MAX_CHARS,
    maxThemes = TPD_MAX_THEMES_PER_BUNDLE,
}
TP.TPD_TRANSFER_LIMITS = TPD_TRANSFER_LIMITS
