-- VisualKeybinds: VisualKeybinds.lua
-- Strictly passive, read-only ESO keybind scanner, modifier filter, live search,
-- mode-grouped hover tooltips, and /vkb slash command. Pure Lua 5.1.

VisualKeybinds = VisualKeybinds or {}
local VisualKeybinds = VisualKeybinds

local ADDON_NAME = "VisualKeybinds"
local SAVED_VARS_NAME = "VisualKeybindsSavedVars"
local SAVED_VARS_VERSION = 1
local MAX_BINDING_SLOTS = 4

local MIN_WINDOW_WIDTH = 910
local CHROME_HEIGHT = 122 -- Header + divider + modifier bar + margins

local DEFAULT_SAVED_VARS = {
    layoutId = "ANSI_FULL",
    offsetX = nil,
    offsetY = nil,
}

-- Visual color palette (r, g, b, a)
local COLORS = {
    ASSIGNED_BG     = { 0.11, 0.25, 0.36, 0.94 },
    ASSIGNED_EDGE   = { 0.38, 0.80, 0.98, 1.00 },
    ASSIGNED_TEXT   = { 0.95, 0.98, 1.00, 1.00 },
    ASSIGNED_ALPHA  = 1.00,

    UNASSIGNED_BG    = { 0.10, 0.11, 0.13, 0.82 },
    UNASSIGNED_EDGE  = { 0.26, 0.29, 0.34, 0.70 },
    UNASSIGNED_TEXT  = { 0.58, 0.62, 0.68, 1.00 },
    UNASSIGNED_ALPHA = 0.38,

    MATCH_BG        = { 0.36, 0.25, 0.05, 0.96 },
    MATCH_EDGE      = { 1.00, 0.84, 0.24, 1.00 },
    MATCH_TEXT      = { 1.00, 0.97, 0.86, 1.00 },
    MATCH_ALPHA     = 1.00,
    MATCH_GLOW      = { 1.00, 0.84, 0.31, 0.26 },

    DIMMED_BG       = { 0.08, 0.09, 0.11, 0.80 },
    DIMMED_EDGE     = { 0.20, 0.22, 0.26, 0.55 },
    DIMMED_TEXT     = { 0.45, 0.48, 0.52, 1.00 },
    DIMMED_ALPHA    = 0.22,

    HOVER_EDGE      = { 1.00, 0.95, 0.72, 1.00 },

    MOD_ACTIVE_BG   = { 0.14, 0.34, 0.48, 0.90 },
    MOD_ACTIVE_EDGE = { 0.45, 0.85, 1.00, 1.00 },

    MOUSE_SHELL_BG   = { 0.07, 0.08, 0.10, 0.86 },
    MOUSE_SHELL_EDGE = { 0.32, 0.38, 0.46, 0.85 },
    MOUSE_PALM_BG    = { 0.10, 0.11, 0.14, 0.72 },
    MOUSE_PALM_EDGE  = { 0.24, 0.28, 0.34, 0.65 },
}

-- Modifier filter definitions matching XML buttons
local MODIFIER_FILTERS = {
    { key = "NONE",       label = "None",       buttonSuffix = "BtnNone" },
    { key = "SHIFT",      label = "Shift",      buttonSuffix = "BtnShift" },
    { key = "CTRL",       label = "Ctrl",       buttonSuffix = "BtnCtrl" },
    { key = "ALT",        label = "Alt",        buttonSuffix = "BtnAlt" },
    { key = "CTRL+SHIFT", label = "Ctrl+Shift", buttonSuffix = "BtnCtrlShift" },
}

-- Standard ESO action layer names mapped to clean, readable mode headers
local LAYER_NAME_MAP = {
    ["general"]                  = "Standard Action",
    ["mount"]                    = "When Mounted",
    ["mounted"]                  = "When Mounted",
    ["siege"]                    = "Siege Weapons",
    ["siege weapons"]            = "Siege Weapons",
    ["housing"]                  = "Housing Editor",
    ["housing editor"]           = "Housing Editor",
    ["housing editor placement"] = "Housing Editor",
    ["user interface shortcuts"] = "User Interface",
    ["user interface"]           = "User Interface",
    ["ui"]                       = "User Interface",
    ["dialog"]                   = "Dialogue",
    ["dialogue"]                 = "Dialogue",
    ["conversation"]             = "Dialogue",
    ["notifications"]            = "Notifications",
    ["battlegrounds"]            = "Battlegrounds",
}

-- Mode display priority in hover tooltips
local MODE_SORT_PRIORITY = {
    ["Standard Action"] = 1,
    ["When Mounted"]    = 2,
    ["Siege Weapons"]   = 3,
    ["Housing Editor"]  = 4,
    ["User Interface"]  = 5,
    ["Dialogue"]        = 6,
    ["Notifications"]   = 7,
    ["Battlegrounds"]   = 8,
}

-- Standard base-game category names (categories outside this set are shown as custom/addon tags)
local BASE_CATEGORY_SET = {
    ["general"] = true,
    ["movement"] = true,
    ["combat"] = true,
    ["camera"] = true,
    ["interactions"] = true,
    ["user interface"] = true,
    ["quickslots"] = true,
    ["targeting"] = true,
    ["miscellaneous"] = true,
    ["housing"] = true,
    ["housing editor"] = true,
    ["siege"] = true,
    ["mount"] = true,
    ["dialog"] = true,
    ["dialogue"] = true,
    ["notifications"] = true,
    ["social"] = true,
    ["emotes"] = true,
    ["audio"] = true,
    ["accessibility"] = true,
}

-- Safe string trim helper (Lua 5.1 compatible)
local function TrimString(str)
    if type(str) ~= "string" then
        return ""
    end
    return string.match(str, "^%s*(.-)%s*$") or ""
end

-- Check whether a keycode represents a specific modifier
local function IsShiftCode(kc)
    return kc ~= nil and kc ~= KEY_INVALID and kc == KEY_SHIFT
end

local function IsCtrlCode(kc)
    return kc ~= nil and kc ~= KEY_INVALID and kc == KEY_CTRL
end

local function IsAltCode(kc)
    return kc ~= nil and kc ~= KEY_INVALID and kc == KEY_ALT
end

local function IsCommandCode(kc)
    return kc ~= nil and kc ~= KEY_INVALID and kc == KEY_COMMAND
end

-- Normalize ESO modifier slots (mod1..mod4) into a canonical key and display string
local function NormalizeModifiers(mod1, mod2, mod3, mod4)
    local hasCtrl = false
    local hasAlt = false
    local hasShift = false
    local hasCmd = false

    local mods = { mod1, mod2, mod3, mod4 }
    for i = 1, 4 do
        local m = mods[i]
        if type(m) == "number" and m ~= KEY_INVALID and m > 0 then
            if IsCtrlCode(m) then
                hasCtrl = true
            elseif IsAltCode(m) then
                hasAlt = true
            elseif IsShiftCode(m) then
                hasShift = true
            elseif IsCommandCode(m) then
                hasCmd = true
            end
        end
    end

    local keyParts = {}
    local labelParts = {}

    if hasCtrl then
        table.insert(keyParts, "CTRL")
        table.insert(labelParts, "Ctrl")
    end
    if hasAlt then
        table.insert(keyParts, "ALT")
        table.insert(labelParts, "Alt")
    end
    if hasShift then
        table.insert(keyParts, "SHIFT")
        table.insert(labelParts, "Shift")
    end
    if hasCmd then
        table.insert(keyParts, "CMD")
        table.insert(labelParts, "Cmd")
    end

    if #keyParts == 0 then
        return "NONE", ""
    end

    return table.concat(keyParts, "+"), table.concat(labelParts, " + ")
end

-- Translate an internal ESO action layer name into a clean, readable mode header
local function TranslateLayerName(rawLayerName)
    local cleaned = TrimString(rawLayerName)
    if cleaned == "" then
        return "Standard Action"
    end

    local lower = string.lower(cleaned)
    if LAYER_NAME_MAP[lower] then
        return LAYER_NAME_MAP[lower]
    end

    -- Handle localized or slightly extended ESO layer variants cleanly
    if string.find(lower, "mount", 1, true) then
        return "When Mounted"
    elseif string.find(lower, "siege", 1, true) then
        return "Siege Weapons"
    elseif string.find(lower, "housing", 1, true) then
        return "Housing Editor"
    end

    return cleaned
end

-- Resolve localized action display name from ESO's SI_BINDING_NAME_ table
local function ResolveActionDisplayName(actionName)
    if type(actionName) ~= "string" or actionName == "" then
        return "Unknown Action"
    end

    local stringId = _G["SI_BINDING_NAME_" .. actionName]
    if stringId ~= nil and GetString then
        local localized = TrimString(GetString(stringId))
        if localized ~= "" then
            return localized
        end
    end

    -- Clean fallback for third-party actions registered without a string ID
    local fallback = string.gsub(actionName, "_", " ")
    return TrimString(fallback)
end

-- Resolve a readable short key name for modifier tags (e.g., "[Shift + H]")
local function FormatKeyTag(keyCode, keyDef)
    if GetKeyName and type(keyCode) == "number" and keyCode ~= KEY_INVALID and keyCode > 0 then
        local osName = TrimString(GetKeyName(keyCode))
        if osName ~= "" then
            return osName
        end
    end
    if keyDef and VisualKeybinds.Layouts then
        return VisualKeybinds.Layouts.GetInputDisplayName(keyDef)
    end
    return tostring(keyCode)
end

-- Register localized ESO SI_KEYBINDINGS_LAYER_* aliases if available on the client
function VisualKeybinds:RegisterLocalizedLayerAliases()
    if not GetString then
        return
    end
    local knownGlobals = {
        { "SI_KEYBINDINGS_LAYER_GENERAL", "Standard Action" },
        { "SI_KEYBINDINGS_LAYER_SIEGE", "Siege Weapons" },
        { "SI_KEYBINDINGS_LAYER_HOUSING_EDITOR", "Housing Editor" },
        { "SI_KEYBINDINGS_LAYER_USER_INTERFACE_SHORTCUTS", "User Interface" },
        { "SI_KEYBINDINGS_LAYER_DIALOG", "Dialogue" },
        { "SI_KEYBINDINGS_LAYER_NOTIFICATIONS", "Notifications" },
        { "SI_KEYBINDINGS_LAYER_BATTLEGROUNDS", "Battlegrounds" },
    }
    for i = 1, #knownGlobals do
        local strId = _G[knownGlobals[i][1]]
        if strId ~= nil then
            local loc = TrimString(GetString(strId))
            if loc ~= "" then
                LAYER_NAME_MAP[string.lower(loc)] = knownGlobals[i][2]
            end
        end
    end
end

-- Strictly read-only scan of all ESO action layers, categories, actions, and binding slots (1..4)
function VisualKeybinds:ScanKeybindings()
    local byModAndKey = {}
    local byKeyAllMods = {}
    local totalBindings = 0

    local maxBindings = (GetMaxBindingsPerAction and GetMaxBindingsPerAction()) or MAX_BINDING_SLOTS
    local numLayers = (GetNumActionLayers and GetNumActionLayers()) or 0
    for layerIndex = 1, numLayers do
        local layerName, numCategories = GetActionLayerInfo(layerIndex)
        numCategories = numCategories or 0
        local modeHeader = TranslateLayerName(layerName)

        for categoryIndex = 1, numCategories do
            local categoryName, numActions = GetActionLayerCategoryInfo(layerIndex, categoryIndex)
            numActions = numActions or 0
            local cleanCategory = TrimString(categoryName)
            local lowerCategory = string.lower(cleanCategory)
            local isCustomCategory = (cleanCategory ~= "")
                and (not BASE_CATEGORY_SET[lowerCategory])
                and (lowerCategory ~= string.lower(modeHeader))

            for actionIndex = 1, numActions do
                local actionName, _, isHidden = GetActionInfo(layerIndex, categoryIndex, actionIndex)
                if actionName and actionName ~= "" and not isHidden then
                    local displayName = ResolveActionDisplayName(actionName)
                    local searchHaystack = string.lower(
                        displayName .. " " .. actionName .. " " .. cleanCategory .. " " .. modeHeader
                    )

                    for bindingIndex = 1, maxBindings do
                        local keyCode, mod1, mod2, mod3, mod4 = GetActionBindingInfo(
                            layerIndex, categoryIndex, actionIndex, bindingIndex
                        )

                        local isValidKey = (type(keyCode) == "number")
                            and (keyCode ~= KEY_INVALID)
                            and (keyCode > 0)

                        -- Ignore gamepad-only bindings so keyboard/mouse search stays clean
                        if isValidKey and IsKeyCodeGamepadKey and IsKeyCodeGamepadKey(keyCode) then
                            isValidKey = false
                        end

                        if isValidKey then
                            local modKey, modDisplay = NormalizeModifiers(mod1, mod2, mod3, mod4)
                            local entry = {
                                keyCode = keyCode,
                                modKey = modKey,
                                modDisplay = modDisplay,
                                layerIndex = layerIndex,
                                modeHeader = modeHeader,
                                categoryName = cleanCategory,
                                customCategory = isCustomCategory and cleanCategory or nil,
                                actionName = actionName,
                                displayName = displayName,
                                searchHaystack = searchHaystack,
                            }

                            if not byModAndKey[modKey] then
                                byModAndKey[modKey] = {}
                            end
                            if not byModAndKey[modKey][keyCode] then
                                byModAndKey[modKey][keyCode] = {}
                            end
                            table.insert(byModAndKey[modKey][keyCode], entry)

                            if not byKeyAllMods[keyCode] then
                                byKeyAllMods[keyCode] = {}
                            end
                            table.insert(byKeyAllMods[keyCode], entry)

                            totalBindings = totalBindings + 1
                        end
                    end
                end
            end
        end
    end

    self.bindingsByModAndKey = byModAndKey
    self.bindingsByKeyAllMods = byKeyAllMods
    self.totalBindings = totalBindings
    self.isDirty = false
end

-- Gather deduplicated bindings for a keycap/mouse descriptor under the current filter or search query
function VisualKeybinds:GetEntriesForInput(keyDef)
    local results = {}
    if not keyDef or not keyDef.keyCodes or #keyDef.keyCodes == 0 then
        return results
    end

    local seen = {}
    local query = self.searchQuery or ""
    local isSearchActive = (query ~= "")

    for i = 1, #keyDef.keyCodes do
        local kc = keyDef.keyCodes[i]
        local list
        if isSearchActive then
            list = self.bindingsByKeyAllMods and self.bindingsByKeyAllMods[kc]
        else
            local modBucket = self.bindingsByModAndKey and self.bindingsByModAndKey[self.activeModifier]
            list = modBucket and modBucket[kc]
        end

        if list then
            for j = 1, #list do
                local entry = list[j]
                local include = true
                if isSearchActive then
                    include = (string.find(entry.searchHaystack, query, 1, true) ~= nil)
                end

                if include then
                    local dedupKey = entry.modeHeader .. "\0" .. entry.modKey .. "\0" .. entry.displayName .. "\0" .. (entry.customCategory or "")
                    if not seen[dedupKey] then
                        seen[dedupKey] = true
                        table.insert(results, entry)
                    end
                end
            end
        end
    end

    return results
end

-- Return logical border offset equal to exact whole physical pixels (1px PP / 2px vanilla)
function VisualKeybinds:GetBorderOffset()
    local uiScale = (GetUIGlobalScale and GetUIGlobalScale()) or 1.0
    if type(uiScale) ~= "number" or uiScale <= 0 then
        uiScale = 1.0
    end
    local borderPx = self.edgeSize or 2
    return borderPx / uiScale
end

-- Apply normal/search/hover visual state to a single keycap or mouse button control
function VisualKeybinds:ApplyControlVisual(control, isHovered)
    if not control or control:IsHidden() then
        return
    end

    local border = control:GetNamedChild("Border")
    local fill = control:GetNamedChild("Fill")
    local glow = control:GetNamedChild("Glow")
    local label = control:GetNamedChild("Label")
    local badge = control:GetNamedChild("Badge")

    local entries = control.cachedEntries or {}
    local count = #entries
    local hasBindings = (count > 0)
    local isSearchActive = (self.searchQuery ~= nil and self.searchQuery ~= "")

    local bgColor, edgeColor, textColor, alpha
    local showGlow = false

    if isSearchActive then
        if hasBindings then
            bgColor = COLORS.MATCH_BG
            edgeColor = COLORS.MATCH_EDGE
            textColor = COLORS.MATCH_TEXT
            alpha = COLORS.MATCH_ALPHA
            showGlow = true
        else
            bgColor = COLORS.DIMMED_BG
            edgeColor = COLORS.DIMMED_EDGE
            textColor = COLORS.DIMMED_TEXT
            alpha = COLORS.DIMMED_ALPHA
        end
    else
        if hasBindings then
            bgColor = COLORS.ASSIGNED_BG
            edgeColor = COLORS.ASSIGNED_EDGE
            textColor = COLORS.ASSIGNED_TEXT
            alpha = COLORS.ASSIGNED_ALPHA
        else
            bgColor = COLORS.UNASSIGNED_BG
            edgeColor = COLORS.UNASSIGNED_EDGE
            textColor = COLORS.UNASSIGNED_TEXT
            alpha = COLORS.UNASSIGNED_ALPHA
        end
    end

    if isHovered then
        edgeColor = COLORS.HOVER_EDGE
        if alpha < 0.85 then
            alpha = 0.85
        end
    end

    control:SetAlpha(alpha)

    local inset = self:GetBorderOffset()
    if border then
        border:SetColor(unpack(edgeColor))
    end
    if fill then
        fill:ClearAnchors()
        fill:SetAnchor(TOPLEFT, control, TOPLEFT, inset, inset)
        fill:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -inset, -inset)
        fill:SetColor(unpack(bgColor))
    end

    if glow then
        if showGlow then
            glow:ClearAnchors()
            glow:SetAnchor(TOPLEFT, control, TOPLEFT, inset, inset)
            glow:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -inset, -inset)
            glow:SetColor(unpack(COLORS.MATCH_GLOW))
            glow:SetHidden(false)
        else
            glow:SetHidden(true)
        end
    end

    if label then
        label:SetColor(unpack(textColor))
    end

    if badge then
        if count > 1 and not (control.keyDef and control.keyDef.hideLabel) then
            badge:SetText(tostring(count))
            if isSearchActive then
                badge:SetColor(1.0, 0.88, 0.45, 1.0)
            else
                badge:SetColor(0.66, 0.90, 1.0, 0.9)
            end
            badge:SetHidden(false)
        else
            badge:SetHidden(true)
        end
    end
end

-- Update all active keyboard and mouse controls + header status summary
function VisualKeybinds:RefreshVisuals()
    local isSearchActive = (self.searchQuery ~= nil and self.searchQuery ~= "")
    local highlightedKeys = 0
    local countedLinkGroups = {}

    local function UpdateControlList(list)
        if not list then
            return
        end
        for i = 1, #list do
            local ctrl = list[i]
            if not ctrl:IsHidden() and ctrl.keyDef then
                local entries = self:GetEntriesForInput(ctrl.keyDef)
                ctrl.cachedEntries = entries
                self:ApplyControlVisual(ctrl, ctrl.isHovered)

                if #entries > 0 then
                    local group = ctrl.keyDef.linkGroup
                    if group then
                        if not countedLinkGroups[group] then
                            countedLinkGroups[group] = true
                            highlightedKeys = highlightedKeys + 1
                        end
                    else
                        highlightedKeys = highlightedKeys + 1
                    end
                end
            end
        end
    end

    UpdateControlList(self.activeKeyboardControls)
    UpdateControlList(self.mouseControls)

    if self.statusLabel then
        if isSearchActive then
            local suffix = (highlightedKeys == 1) and " matching input" or " matching inputs"
            self.statusLabel:SetText("|cFFD54F" .. tostring(highlightedKeys) .. suffix .. "|r")
        else
            local modLabel = self:GetModifierDisplayLabel(self.activeModifier)
            local suffix = (highlightedKeys == 1) and " bound input" or " bound inputs"
            self.statusLabel:SetText(tostring(highlightedKeys) .. suffix .. " (" .. modLabel .. ")")
        end
    end
end

function VisualKeybinds:GetModifierDisplayLabel(modKey)
    for i = 1, #MODIFIER_FILTERS do
        if MODIFIER_FILTERS[i].key == modKey then
            return MODIFIER_FILTERS[i].label
        end
    end
    return modKey or "None"
end

-- Update modifier filter button active visuals
function VisualKeybinds:UpdateModifierButtonStates()
    if not self.modifierButtons then
        return
    end
    local isSearchActive = (self.searchQuery ~= nil and self.searchQuery ~= "")

    for i = 1, #self.modifierButtons do
        local btn = self.modifierButtons[i]
        local isActive = (btn.modifierKey == self.activeModifier)
        local highlight = btn:GetNamedChild("ActiveHighlight")
        if highlight then
            if isActive then
                local edgeSize = self.edgeSize or 2
                highlight:SetEdgeTexture("", 1, 1, edgeSize)
                highlight:SetCenterColor(unpack(COLORS.MOD_ACTIVE_BG))
                highlight:SetEdgeColor(unpack(COLORS.MOD_ACTIVE_EDGE))
                highlight:SetHidden(false)
            else
                highlight:SetHidden(true)
            end
        end
        btn:SetAlpha(isSearchActive and (isActive and 0.80 or 0.55) or (isActive and 1.0 or 0.78))
    end
end

-- Set active modifier filter and repaint diagram
function VisualKeybinds:SetModifierFilter(modKey)
    self.activeModifier = modKey or "NONE"
    self:UpdateModifierButtonStates()
    self:RefreshVisuals()
end

function VisualKeybinds:OnModifierButtonClicked(buttonControl)
    if buttonControl and buttonControl.modifierKey then
        self:SetModifierFilter(buttonControl.modifierKey)
    end
end

-- Live search box handler
function VisualKeybinds:OnSearchTextChanged(editBox)
    local rawText = editBox:GetText() or ""
    local trimmed = TrimString(rawText)
    self.searchQuery = string.lower(trimmed)

    if self.searchPlaceholder then
        self.searchPlaceholder:SetHidden(rawText ~= "")
    end
    if self.searchClearButton then
        self.searchClearButton:SetHidden(rawText == "")
    end

    self:UpdateModifierButtonStates()
    self:RefreshVisuals()
end

function VisualKeybinds:OnSearchEscape(editBox)
    if editBox then
        editBox:LoseFocus()
    end
end

function VisualKeybinds:ClearSearch()
    if self.searchEdit then
        self.searchEdit:SetText("")
        self.searchEdit:LoseFocus()
    end
    self.searchQuery = ""
    if self.searchPlaceholder then
        self.searchPlaceholder:SetHidden(false)
    end
    if self.searchClearButton then
        self.searchClearButton:SetHidden(true)
    end
    self:UpdateModifierButtonStates()
    self:RefreshVisuals()
end

-- Hover highlight helper (syncs linked ISO Enter pieces together)
function VisualKeybinds:SetControlHoverState(control, isHovered)
    local group = control.keyDef and control.keyDef.linkGroup
    if group and self.linkedGroups and self.linkedGroups[group] then
        local members = self.linkedGroups[group]
        for i = 1, #members do
            members[i].isHovered = isHovered
            self:ApplyControlVisual(members[i], isHovered)
        end
    else
        control.isHovered = isHovered
        self:ApplyControlVisual(control, isHovered)
    end
end

-- Unpack an ESO ZO_ColorDef safely with fallback RGB values
local function UnpackColorDef(colorDef, fr, fg, fb)
    if colorDef and type(colorDef.UnpackRGB) == "function" then
        return colorDef:UnpackRGB()
    end
    return fr, fg, fb
end

-- Mode-grouped hover tooltip builder matching native ESO game tooltips
function VisualKeybinds:OnInputMouseEnter(control)
    if not control or not control.keyDef then
        return
    end

    self:SetControlHoverState(control, true)

    local keyDef = control.keyDef
    local entries = control.cachedEntries or self:GetEntriesForInput(keyDef)
    local inputName = self.Layouts.GetInputDisplayName(keyDef)
    local isSearchActive = (self.searchQuery ~= nil and self.searchQuery ~= "")

    local titleR, titleG, titleB = UnpackColorDef(ZO_SELECTED_TEXT, 1, 1, 1)
    local headerR, headerG, headerB = UnpackColorDef(ZO_NORMAL_TEXT, 0.77, 0.76, 0.62)
    local bodyR, bodyG, bodyB = UnpackColorDef(ZO_TOOLTIP_DEFAULT_COLOR, 0.85, 0.85, 0.85)
    local mutedR, mutedG, mutedB = UnpackColorDef(ZO_DISABLED_TEXT, 0.55, 0.55, 0.55)

    InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -6, TOP)

    -- Native uppercase tooltip title matching game tooltips
    local headerText = inputName
    if not isSearchActive and self.activeModifier ~= "NONE" then
        headerText = self:GetModifierDisplayLabel(self.activeModifier) .. " + " .. inputName
    end
    InformationTooltip:AddLine(
        headerText,
        "ZoFontWinH3",
        titleR, titleG, titleB,
        CENTER,
        MODIFY_TEXT_TYPE_UPPERCASE,
        TEXT_ALIGN_CENTER
    )

    if #entries == 0 then
        if type(ZO_Tooltip_AddDivider) == "function" then
            pcall(ZO_Tooltip_AddDivider, InformationTooltip)
        end
        local emptyMsg = isSearchActive and "No matching bindings" or "Unassigned"
        InformationTooltip:AddLine(
            emptyMsg,
            "",
            mutedR, mutedG, mutedB,
            CENTER,
            MODIFY_TEXT_TYPE_NONE,
            TEXT_ALIGN_CENTER
        )
        return
    end

    -- Group entries by translated Action Layer / Mode header
    local groupsByMode = {}
    local modeList = {}

    for i = 1, #entries do
        local entry = entries[i]
        local mode = entry.modeHeader
        if not groupsByMode[mode] then
            groupsByMode[mode] = {
                mode = mode,
                priority = MODE_SORT_PRIORITY[mode] or (100 + entry.layerIndex),
                items = {},
            }
            table.insert(modeList, groupsByMode[mode])
        end
        table.insert(groupsByMode[mode].items, entry)
    end

    table.sort(modeList, function(a, b)
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return a.mode < b.mode
    end)

    for g = 1, #modeList do
        local group = modeList[g]

        if g > 1 and InformationTooltip.AddVerticalPadding then
            InformationTooltip:AddVerticalPadding(6)
        end

        -- Native ESO horizontal divider rule (automatically skinned by PerfectPixel when installed)
        if type(ZO_Tooltip_AddDivider) == "function" then
            pcall(ZO_Tooltip_AddDivider, InformationTooltip)
        end

        InformationTooltip:AddLine(
            group.mode,
            "ZoFontWinH4",
            headerR, headerG, headerB,
            CENTER,
            MODIFY_TEXT_TYPE_NONE,
            TEXT_ALIGN_CENTER
        )

        if InformationTooltip.AddVerticalPadding then
            InformationTooltip:AddVerticalPadding(4)
        end

        table.sort(group.items, function(a, b)
            if a.modKey ~= b.modKey then
                return a.modKey < b.modKey
            end
            return a.displayName < b.displayName
        end)

        for k = 1, #group.items do
            local item = group.items[k]
            local line = item.displayName

            -- During live search, append required modifier tag when match is on a different modifier layer
            if isSearchActive and item.modKey ~= self.activeModifier then
                local keyTag = FormatKeyTag(item.keyCode, keyDef)
                local tagText = (item.modDisplay ~= "")
                    and ("[" .. item.modDisplay .. " + " .. keyTag .. "]")
                    or ("[" .. keyTag .. "]")
                if ZO_NORMAL_TEXT and type(ZO_NORMAL_TEXT.Colorize) == "function" then
                    line = ZO_NORMAL_TEXT:Colorize(tagText) .. " " .. line
                else
                    line = "|cC5C29E" .. tagText .. "|r " .. line
                end
            end

            -- Preserve custom/third-party addon category names clearly in muted native color
            if item.customCategory then
                local catText = "(" .. item.customCategory .. ")"
                if ZO_DISABLED_TEXT and type(ZO_DISABLED_TEXT.Colorize) == "function" then
                    line = line .. " " .. ZO_DISABLED_TEXT:Colorize(catText)
                else
                    line = line .. " |c888888" .. catText .. "|r"
                end
            end

            -- Empty font string ("") uses ESO's native InformationTooltip body font & size
            InformationTooltip:AddLine(
                line,
                "",
                bodyR, bodyG, bodyB,
                CENTER,
                MODIFY_TEXT_TYPE_NONE,
                TEXT_ALIGN_CENTER
            )
        end
    end
end

function VisualKeybinds:OnInputMouseExit(control)
    if control then
        self:SetControlHoverState(control, false)
    end
    ClearTooltip(InformationTooltip)
end

-- Build or rebuild keyboard keycaps for the selected regional layout
function VisualKeybinds:BuildKeyboardLayout(layoutId)
    local Layouts = self.Layouts
    local layoutDef = Layouts.DEFINITIONS[layoutId]
    if not layoutDef then
        layoutId = "ANSI_FULL"
        layoutDef = Layouts.DEFINITIONS[layoutId]
    end

    self.currentLayoutId = layoutId
    if self.savedVars then
        self.savedVars.layoutId = layoutId
    end

    -- Hide all pooled keyboard controls before repopulating
    for i = 1, #self.keycapPool do
        local ctrl = self.keycapPool[i]
        ctrl:SetHidden(true)
        ctrl.keyDef = nil
        ctrl.cachedEntries = nil
        ctrl.isHovered = false
    end

    self.activeKeyboardControls = {}
    self.linkedGroups = {}

    local borderPx = self.edgeSize or 2
    local keys = layoutDef.keys
    for i = 1, #keys do
        local keyDef = keys[i]
        local ctrl = self.keycapPool[i]
        if not ctrl then
            ctrl = WINDOW_MANAGER:CreateControlFromVirtual(
                "VisualKeybinds_Keycap_" .. tostring(i),
                self.keyboardArea,
                "VisualKeybinds_KeycapTemplate"
            )
            self.keycapPool[i] = ctrl
        end

        local px, py, pw, ph = Layouts.GetKeyPixelRect(keyDef, borderPx)
        ctrl:ClearAnchors()
        ctrl:SetAnchor(TOPLEFT, self.keyboardArea, TOPLEFT, px, py)
        ctrl:SetDimensions(pw, ph)
        ctrl.keyDef = keyDef
        ctrl.isHovered = false

        local label = ctrl:GetNamedChild("Label")
        if label then
            if keyDef.hideLabel then
                label:SetText("")
            else
                label:SetText(keyDef.label or "")
            end
        end

        -- Ensure the top piece of an ISO Enter renders cleanly over the extended bottom seam
        if keyDef.linkGroup then
            if not self.linkedGroups[keyDef.linkGroup] then
                self.linkedGroups[keyDef.linkGroup] = {}
            end
            table.insert(self.linkedGroups[keyDef.linkGroup], ctrl)
            ctrl:SetDrawLevel(keyDef.extendTopGap and 1 or 2)
        else
            ctrl:SetDrawLevel(1)
        end

        ctrl:SetHidden(false)
        table.insert(self.activeKeyboardControls, ctrl)
    end

    -- Resize keyboard stage, align mouse panel, and resize top-level window on snapped pixels
    local uiScale = Layouts.GetScaledMetrics()
    local kbWidth, kbHeight = Layouts.GetKeyboardPixelDimensions(layoutId)
    local mouseWidth = Layouts.SnapToPixel(Layouts.MOUSE.width, uiScale)
    local mouseHeight = Layouts.SnapToPixel(Layouts.MOUSE.height, uiScale)
    local mouseGap = Layouts.SnapToPixel(Layouts.MOUSE_GAP, uiScale)
    local stageHeight = math.max(kbHeight, mouseHeight)

    local contentWidth = kbWidth + mouseGap + mouseWidth
    local windowWidth = Layouts.SnapToPixel(math.max(MIN_WINDOW_WIDTH, contentWidth + 32), uiScale)
    local windowHeight = Layouts.SnapToPixel(CHROME_HEIGHT + stageHeight + 16, uiScale)
    local startX = Layouts.SnapToPixel(math.max(0, (windowWidth - 32 - contentWidth) / 2), uiScale)

    self.keyboardArea:SetDimensions(kbWidth, kbHeight)
    self.keyboardArea:ClearAnchors()
    local kbOffsetY = Layouts.SnapToPixel((stageHeight - kbHeight) / 2, uiScale)
    self.keyboardArea:SetAnchor(TOPLEFT, self.diagramContainer, TOPLEFT, startX, kbOffsetY)

    self.mouseArea:SetDimensions(mouseWidth, mouseHeight)
    self.mouseArea:ClearAnchors()
    local mouseOffsetY = Layouts.SnapToPixel((stageHeight - mouseHeight) / 2, uiScale)
    self.mouseArea:SetAnchor(TOPLEFT, self.diagramContainer, TOPLEFT, Layouts.SnapToPixel(startX + kbWidth + mouseGap, uiScale), mouseOffsetY)

    self.window:SetDimensions(windowWidth, windowHeight)

    self:RefreshVisuals()
end

-- Build interactive graphical mouse panel buttons once during initialization
function VisualKeybinds:BuildMousePanel()
    local mouseDef = self.Layouts.MOUSE
    self.mouseControls = {}

    local edgeSize = self.edgeSize or 2

    local shellBg = self.mouseArea:GetNamedChild("ShellBg")
    if shellBg then
        shellBg:SetEdgeTexture("", 1, 1, edgeSize)
        shellBg:SetCenterColor(unpack(COLORS.MOUSE_SHELL_BG))
        shellBg:SetEdgeColor(unpack(COLORS.MOUSE_SHELL_EDGE))
    end

    local palmRest = self.mouseArea:GetNamedChild("PalmRest")
    if palmRest then
        palmRest:SetEdgeTexture("", 1, 1, edgeSize)
        palmRest:SetCenterColor(unpack(COLORS.MOUSE_PALM_BG))
        palmRest:SetEdgeColor(unpack(COLORS.MOUSE_PALM_EDGE))
    end

    local Layouts = self.Layouts
    local uiScale = Layouts.GetScaledMetrics()

    for i = 1, #mouseDef.buttons do
        local btnDef = mouseDef.buttons[i]
        local ctrl = WINDOW_MANAGER:CreateControlFromVirtual(
            "VisualKeybinds_MouseBtn_" .. btnDef.id,
            self.mouseArea,
            "VisualKeybinds_KeycapTemplate"
        )
        ctrl:ClearAnchors()
        ctrl:SetAnchor(TOPLEFT, self.mouseArea, TOPLEFT, Layouts.SnapToPixel(btnDef.px, uiScale), Layouts.SnapToPixel(btnDef.py, uiScale))
        ctrl:SetDimensions(Layouts.SnapToPixel(btnDef.pw, uiScale), Layouts.SnapToPixel(btnDef.ph, uiScale))
        ctrl.keyDef = btnDef
        ctrl.isHovered = false

        local label = ctrl:GetNamedChild("Label")
        if label then
            label:SetText(btnDef.label or "")
        end

        ctrl:SetHidden(false)
        table.insert(self.mouseControls, ctrl)
    end
end

-- Populate native ZO_ComboBox dropdown with the 6 regional keyboard layouts
function VisualKeybinds:InitializeLayoutDropdown()
    local comboBox = ZO_ComboBox_ObjectFromContainer(self.layoutDropdownControl)
    if not comboBox then
        return
    end

    comboBox:SetSortsItems(false)
    comboBox:ClearItems()

    local Layouts = self.Layouts
    local savedLayoutId = (self.savedVars and self.savedVars.layoutId) or "ANSI_FULL"
    if not Layouts.DEFINITIONS[savedLayoutId] then
        savedLayoutId = "ANSI_FULL"
    end

    local selectedName = Layouts.DEFINITIONS[savedLayoutId].name

    for i = 1, #Layouts.ORDER do
        local layoutId = Layouts.ORDER[i]
        local def = Layouts.DEFINITIONS[layoutId]
        if def then
            local entry = comboBox:CreateItemEntry(def.name, function()
                self:BuildKeyboardLayout(layoutId)
            end)
            comboBox:AddItem(entry)
        end
    end

    comboBox:SetSelectedItem(selectedName)
    self.layoutComboBox = comboBox
end

-- Restore and persist window position in VisualKeybindsSavedVars
function VisualKeybinds:RestoreWindowPosition()
    if self.savedVars and self.savedVars.offsetX ~= nil and self.savedVars.offsetY ~= nil then
        local uiScale = self.Layouts.GetScaledMetrics()
        self.window:ClearAnchors()
        self.window:SetAnchor(
            TOPLEFT,
            GuiRoot,
            TOPLEFT,
            self.Layouts.SnapToPixel(self.savedVars.offsetX, uiScale),
            self.Layouts.SnapToPixel(self.savedVars.offsetY, uiScale)
        )
    end
end

function VisualKeybinds:OnWindowMoveStop(windowControl)
    if self.savedVars and windowControl then
        local uiScale = self.Layouts.GetScaledMetrics()
        local x = self.Layouts.SnapToPixel(windowControl:GetLeft(), uiScale)
        local y = self.Layouts.SnapToPixel(windowControl:GetTop(), uiScale)
        self.savedVars.offsetX = x
        self.savedVars.offsetY = y
        windowControl:ClearAnchors()
        windowControl:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    end
end

-- Window visibility lifecycle integrated with ESO SCENE_MANAGER (supports ESC close)
function VisualKeybinds:Show()
    if SCENE_MANAGER and SCENE_MANAGER.ShowTopLevel then
        SCENE_MANAGER:ShowTopLevel(self.window)
    else
        self.window:SetHidden(false)
    end
end

function VisualKeybinds:Hide()
    if self.searchEdit then
        self.searchEdit:LoseFocus()
    end
    ClearTooltip(InformationTooltip)
    if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel then
        SCENE_MANAGER:HideTopLevel(self.window)
    else
        self.window:SetHidden(true)
    end
end

function VisualKeybinds:Toggle()
    if SCENE_MANAGER and SCENE_MANAGER.ToggleTopLevel then
        SCENE_MANAGER:ToggleTopLevel(self.window)
    else
        if self.window:IsHidden() then
            self:Show()
        else
            self:Hide()
        end
    end
end

function VisualKeybinds:OnWindowShow()
    self:ScanKeybindings()
    self:UpdateModifierButtonStates()
    self:RefreshVisuals()
end

function VisualKeybinds:OnWindowHide()
    if self.searchEdit then
        self.searchEdit:LoseFocus()
    end
    ClearTooltip(InformationTooltip)
end

-- Refresh cached read-only lookup table when ESO keybindings change
function VisualKeybinds:OnKeybindingChanged()
    self.isDirty = true
    if self.window and not self.window:IsHidden() then
        self:ScanKeybindings()
        self:RefreshVisuals()
    end
end

-- Optional PerfectPixel visual integration (only runs if PerfectPixel is installed)
function VisualKeybinds:ApplyPerfectPixelSkin()
    local pp = (type(PP) == "table" and PP) or (type(PerfectPixel) == "table" and PerfectPixel) or nil
    if not pp then
        return
    end

    self.isPerfectPixelActive = true
    self.edgeSize = 1

    -- Resolve PerfectPixel backdrop/edge colors if exposed, with clean PP dark fallbacks
    local bgR, bgG, bgB, bgA = 0.04, 0.04, 0.05, 0.92
    local edgeR, edgeG, edgeB, edgeA = 0.28, 0.28, 0.32, 0.90

    if type(pp.savedVars) == "table" and type(pp.savedVars.WindowStyle) == "table" then
        local ws = pp.savedVars.WindowStyle
        if type(ws.skin_backdrop_col) == "table" and #ws.skin_backdrop_col >= 4 then
            bgR, bgG, bgB, bgA = ws.skin_backdrop_col[1], ws.skin_backdrop_col[2], ws.skin_backdrop_col[3], ws.skin_backdrop_col[4]
        end
        if type(ws.skin_edge_col) == "table" and #ws.skin_edge_col >= 4 then
            edgeR, edgeG, edgeB, edgeA = ws.skin_edge_col[1], ws.skin_edge_col[2], ws.skin_edge_col[3], ws.skin_edge_col[4]
        end
    end

    -- Apply PerfectPixel flat dark window backdrop cleanly
    local windowBg = self.window:GetNamedChild("Bg")
    local appliedNativePPBg = false
    if type(pp.CreateBackground) == "function" then
        local ok = pcall(pp.CreateBackground, self.window, nil, nil, nil, 0, 0, 0, 0)
        if ok then
            appliedNativePPBg = true
            if windowBg then
                windowBg:SetHidden(true)
            end
        end
    end

    if not appliedNativePPBg and windowBg then
        pcall(function()
            if type(windowBg.SetCenterTexture) == "function" then
                windowBg:SetCenterTexture("")
            end
            if type(windowBg.SetEdgeTexture) == "function" then
                windowBg:SetEdgeTexture("", 1, 1, 1)
            end
            if type(windowBg.SetCenterColor) == "function" then
                windowBg:SetCenterColor(bgR, bgG, bgB, bgA)
            end
            if type(windowBg.SetEdgeColor) == "function" then
                windowBg:SetEdgeColor(edgeR, edgeG, edgeB, edgeA)
            end
        end)
    end

    -- Restyle the search box backdrop to match PerfectPixel's dark flat input style
    local header = self.window:GetNamedChild("Header")
    local searchBg = header and header:GetNamedChild("SearchBg")
    if searchBg then
        local styledSearchBg = false
        local ok = pcall(function()
            if type(searchBg.SetCenterTexture) == "function" and type(searchBg.SetEdgeTexture) == "function" then
                searchBg:SetCenterTexture("")
                searchBg:SetEdgeTexture("", 1, 1, 1)
                searchBg:SetCenterColor(0.06, 0.06, 0.08, 0.94)
                searchBg:SetEdgeColor(edgeR, edgeG, edgeB, 0.95)
                styledSearchBg = true
            end
        end)
        if ok and styledSearchBg then
            if self.searchPlaceholder then
                self.searchPlaceholder:SetColor(0.55, 0.60, 0.68, 1.0)
            end
            if self.searchEdit and type(self.searchEdit.SetColor) == "function" then
                pcall(self.searchEdit.SetColor, self.searchEdit, 0.95, 0.97, 1.0, 1.0)
            end
        end
    end

    -- Apply PerfectPixel header typography if available
    if type(pp.Font) == "function" and type(pp.f) == "table" and pp.f.u67 then
        local titleLabel = header and header:GetNamedChild("Title")
        if titleLabel then
            pcall(pp.Font, titleLabel, pp.f.u67, 20, "outline", 0.9, nil, nil, nil, nil, 0, 0)
        end
        if self.statusLabel then
            pcall(pp.Font, self.statusLabel, pp.f.u67, 14, "outline", 0.85, nil, nil, nil, nil, 0, 0)
        end
    end
end

-- Main addon initialization
function VisualKeybinds:Initialize()
    self.savedVars = ZO_SavedVars:NewAccountWide(SAVED_VARS_NAME, SAVED_VARS_VERSION, nil, DEFAULT_SAVED_VARS, GetWorldName())
    self.activeModifier = "NONE"
    self.searchQuery = ""
    self.keycapPool = {}
    self.activeKeyboardControls = {}
    self.mouseControls = {}
    self.linkedGroups = {}
    self.isDirty = true
    self.isPerfectPixelActive = false
    self.edgeSize = 2

    self:RegisterLocalizedLayerAliases()

    -- Cache XML control references
    self.window = VisualKeybinds_Window
    local header = self.window:GetNamedChild("Header")
    local modifierBar = self.window:GetNamedChild("ModifierBar")
    local searchBg = header:GetNamedChild("SearchBg")

    self.layoutDropdownControl = header:GetNamedChild("LayoutDropdown")
    self.searchEdit = searchBg:GetNamedChild("Edit")
    self.searchPlaceholder = searchBg:GetNamedChild("Placeholder")
    self.searchClearButton = searchBg:GetNamedChild("Clear")
    self.statusLabel = header:GetNamedChild("StatusLabel")

    self.diagramContainer = self.window:GetNamedChild("DiagramContainer")
    self.keyboardArea = self.diagramContainer:GetNamedChild("KeyboardArea")
    self.mouseArea = self.diagramContainer:GetNamedChild("MouseArea")

    -- Bind modifier filter buttons
    self.modifierButtons = {}
    for i = 1, #MODIFIER_FILTERS do
        local filterDef = MODIFIER_FILTERS[i]
        local btn = modifierBar:GetNamedChild(filterDef.buttonSuffix)
        if btn then
            btn.modifierKey = filterDef.key
            table.insert(self.modifierButtons, btn)
        end
    end

    -- Register top-level window with ESO SCENE_MANAGER for native ESC closing and UI cursor mode
    if SCENE_MANAGER and SCENE_MANAGER.RegisterTopLevel then
        SCENE_MANAGER:RegisterTopLevel(self.window, false)
    end

    self:ApplyPerfectPixelSkin()
    self:RestoreWindowPosition()
    self:BuildMousePanel()
    self:InitializeLayoutDropdown()
    self:ScanKeybindings()
    self:BuildKeyboardLayout(self.savedVars.layoutId or "ANSI_FULL")
    self:UpdateModifierButtonStates()

    -- Register read-only keybinding change events
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_KEYBINDING_SET, function()
        self:OnKeybindingChanged()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_KEYBINDING_CLEARED, function()
        self:OnKeybindingChanged()
    end)
    if EVENT_KEYBINDINGS_LOADED then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_KEYBINDINGS_LOADED, function()
            self:OnKeybindingChanged()
        end)
    end

    -- Register slash commands (/vk, /vkb, /visualkeybinds)
    SLASH_COMMANDS["/vk"] = function()
        self:Toggle()
    end
    SLASH_COMMANDS["/vkb"] = function()
        self:Toggle()
    end
    SLASH_COMMANDS["/visualkeybinds"] = function()
        self:Toggle()
    end
end

-- Bootstrap on EVENT_ADD_ON_LOADED and unregister immediately
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    VisualKeybinds:Initialize()
end)
