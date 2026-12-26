-- Private MOMR settings, adapted from LibAddonMenu-2.0 r44's option data and
-- checkbox value handling. Copyright Ryan Lakanen (Seerah) and contributors.
-- Distributed under the Artistic License 2.0. See third-party/LibAddonMenu-LICENSE.txt.
-- This subset uses ESO's own gamepad templates directly, exposes no LAM globals,
-- and omits the library registry, keyboard window and console library converter.
local addon = MOMR
local MapPins, Markers = addon.internal.mapPins, addon.internal.markers
local SCENE_NAME = "MapOfManyRichesSettings"
local ICON = "EsoUI/Art/WorldMap/map_indexicon_key_down.dds"
local ADDONS_MENU_ID = "MapOfManyRichesAddons"
local ADDONS_ICON = "EsoUI/Art/Options/Gamepad/gp_options_addons.dds"
local FILTER_NAME = "MOMR map and compass markers"

local rows = {
    { key = "showTreasure", type = "checkbox", name = "Show treasure maps",
        tooltip = "Show treasure map pins and any enabled treasure markers." },
    { key = "showSurveys", type = "checkbox", name = "Show crafting surveys",
        tooltip = "Show survey pins and any enabled survey markers." },
    { key = "backpackOnly", type = "checkbox", name = "Only show items in backpack",
        tooltip = "Limit world map pins to items in your backpack. World markers always require a matching item." },
    { key = "pinSize", type = "slider", name = "Pin Size", min = 16, max = 36, step = 1,
        tooltip = "Adjust the size of survey and treasure pins on the map." },
    { key = "enableMarkers", type = "checkbox", name = "Enable Markers",
        tooltip = "Follow arrows to the turnaround marker, then return to the site. Numbers show copies in your backpack. Treasure dig sites also have a ground marker." },
    { key = "verticalMarkers", type = "checkbox", name = "Vertical site markers",
        tooltip = "With markers enabled, show a floating pointer above the survey or treasure site." },
    { key = "markerPins", type = "checkbox", name = "Map and compass markers",
        tooltip = "With markers enabled, highlight backpack items on the map, show counts in tooltips and mark nearby sites on the compass." },
    { key = "surveyColor", type = "color", name = "Survey marker color",
        tooltip = "Choose the color and opacity of survey markers." },
    { key = "treasureColor", type = "color", name = "Treasure marker color",
        tooltip = "Choose the color and opacity of treasure markers." },
    { key = "counterColor", type = "color", name = "Counter color",
        tooltip = "Choose the color and opacity of the copy count on each arrow." },
}

local keyboardFilters = {}
local function RefreshKeyboardFilters()
    if not WORLD_MAP_FILTERS then return end
    for _, name in ipairs({ "pvePanel", "pvpPanel" }) do
        local panel = WORLD_MAP_FILTERS[name]
        local button = keyboardFilters[panel]
        if panel and not button and addon.savedVars.enableMarkers then
            button = WINDOW_MANAGER:CreateControlFromVirtual(nil, panel.control, "ZO_CheckButton")
            ZO_CheckButton_SetLabelText(button, FILTER_NAME)
            ZO_CheckButton_SetToggleFunction(button, function(_, value) addon:SetPreference("markerPins", value) end)
            panel:AnchorControl(button)
            keyboardFilters[panel] = button
        end
        if button then
            button:SetHidden(not addon.savedVars.enableMarkers)
            ZO_CheckButton_SetCheckState(button, addon.savedVars.markerPins)
        end
    end
end

local function ApplySettings(key)
    if not key or key == "pinSize" then MapPins:SetLayoutKey(addon.pinType, "size", addon.savedVars.pinSize) end
    if not key or key == "markerPins" or key == "enableMarkers" then RefreshKeyboardFilters() end
    if key ~= "pinSize" and key ~= "backpackOnly" then Markers:SettingsChanged() end
    if key ~= "verticalMarkers" and key ~= "counterColor" then MapPins:RefreshPins(addon.pinType) end
    if addon.settingsUI and addon.settingsUI.active then addon:RefreshOptions() end
end

function addon:SetPreference(key, value)
    local default = self.defaults[key]
    if default == nil or type(value) ~= type(default) then return false end
    if key == "pinSize" and (value < 16 or value > 36 or value ~= math.floor(value)) then return false end
    if type(default) == "string" and not ZO_ColorDef.HexToRGBA(value) then return false end
    if self.savedVars[key] ~= value then
        self.savedVars[key] = value
        ApplySettings(key)
    end
    return true
end

function addon:ResetPreferences()
    for _, row in ipairs(rows) do self.savedVars[row.key] = self.defaults[row.key] end
    ApplySettings()
end

local function SetRowAppearance(control, row, selected)
    control.data = row
    local label = control:GetNamedChild("Name")
    label:SetText(row.name)
    label:SetColor(ZO_GamepadMenuEntryTemplate_GetLabelColor(selected, false):UnpackRGBA())
    SetMenuEntryFontFace(label, selected)
    control:SetAlpha(ZO_GamepadMenuEntryTemplate_GetAlpha(selected))
end

local function UpdateCheckbox(control, value)
    -- A false value is a write, while nil means read the current preference.
    if value ~= nil then addon:SetPreference(control.data.key, value) else value = addon.savedVars[control.data.key] end
    ZO_CheckButton_SetCheckState(control:GetNamedChild("Checkbox"), value)
    control:GetNamedChild("On"):SetColor((value and ZO_DEFAULT_ENABLED_COLOR or ZO_DEFAULT_DISABLED_COLOR):UnpackRGBA())
    control:GetNamedChild("Off"):SetColor((value and ZO_DEFAULT_DISABLED_COLOR or ZO_DEFAULT_ENABLED_COLOR):UnpackRGBA())
end

function addon:UpdateSettingsSelection()
    local ui = self.settingsUI
    if not ui or not ui.active then return end
    local control = ui.list:GetSelectedControl()
    local slider = control and control.slider
    if ui.activeSlider and ui.activeSlider ~= slider then ui.activeSlider:Deactivate() end
    ui.activeSlider = slider
    if slider then slider:Activate() end
    local row = ui.list:GetTargetData()
    if row then GAMEPAD_TOOLTIPS:LayoutSettingTooltip(GAMEPAD_LEFT_TOOLTIP, row.tooltip, "") end
    if ui.keybindsAdded then KEYBIND_STRIP:UpdateKeybindButtonGroup(ui.keybinds) end
end

function addon:RefreshOptions()
    local ui = self.settingsUI
    if not ui then return end
    -- Values change in place, so adjusting the slider keeps its input focus.
    ui.list:RefreshVisible()
    self:UpdateSettingsSelection()
end

function addon:CreateSettingsUI()
    if self.settingsUI then return end
    local window = MapOfManyRichesGamepad
    local container = window:GetNamedChild("MaskContainer")
    local header = container:GetNamedChild("HeaderContainer").header
    ZO_GamepadGenericHeader_Initialize(header, false)
    ZO_GamepadGenericHeader_RefreshData(header, { titleText = addon.addOnDisplayName })
    local list = ZO_GamepadVerticalItemParametricScrollList:New(container:GetNamedChild("List"))
    local ui = { window = window, header = header, list = list }
    self.settingsUI = ui
    list:SetAlignToScreenCenter(true)
    list:AddDataTemplate("ZO_GamepadOptionsCheckboxRow", function(control, row, selected)
        SetRowAppearance(control, row, selected)
        local checkbox = control:GetNamedChild("Checkbox")
        -- The row already has separate On/Off labels. Keep its inherited text
        -- button blank, including subsequent native checked-state updates.
        checkbox.checkedText, checkbox.uncheckedText = "", ""
        checkbox:SetText("")
        checkbox.selected = selected
        ZO_CheckButton_SetToggleFunction(checkbox, nil)
        UpdateCheckbox(control)
        ZO_CheckButton_SetToggleFunction(checkbox, function(_, value) UpdateCheckbox(control, value) end)
    end, ZO_GamepadMenuEntryTemplateParametricListFunction)
    list:AddDataTemplate("ZO_GamepadOptionsColorRow", function(control, row, selected)
        SetRowAppearance(control, row, selected)
        control:GetNamedChild("Color"):SetColor(ZO_ColorDef.HexToFloats(self.savedVars[row.key]))
    end, ZO_GamepadMenuEntryTemplateParametricListFunction)
    list:AddDataTemplate("MapOfManyRichesGamepadSlider", function(control, row, selected)
        SetRowAppearance(control, row, selected)
        local slider = control.slider
        slider:SetHandler("OnValueChanged", nil)
        slider:SetMinMax(row.min, row.max)
        slider:SetValueStep(row.step)
        slider:SetValue(addon.savedVars[row.key])
        control:GetNamedChild("ValueLabel"):SetText(addon.savedVars[row.key])
        slider:SetHandler("OnValueChanged", function(_, value)
            self:SetPreference(row.key, math.floor(value + .5))
        end)
    end, ZO_GamepadMenuEntryTemplateParametricListFunction)
    list:SetDataTemplateReleaseFunction("MapOfManyRichesGamepadSlider", function(control)
        control.slider:Deactivate()
        control.slider:SetHandler("OnValueChanged", nil)
    end)
    list:SetOnSelectedDataChangedCallback(function() self:UpdateSettingsSelection() end)
    list:SetOnTargetDataChangedCallback(function() self:UpdateSettingsSelection() end)
    ui.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { keybind = "UI_SHORTCUT_PRIMARY", name = function()
            local row = list:GetTargetData()
            return GetString(row and row.type == "checkbox" and SI_GAMEPAD_TOGGLE_OPTION or SI_GAMEPAD_SELECT_OPTION)
        end, visible = function()
            local row = list:GetTargetData()
            return row and row.type ~= "slider"
        end, callback = function()
            local control = list:GetSelectedControl()
            local row = control and control.data
            if row and row.type == "checkbox" then
                ZO_CheckButton_OnClicked(control:GetNamedChild("Checkbox"))
            elseif row and row.type == "color" then
                SYSTEMS:GetObject("colorPicker"):Show(function(r, g, b, a)
                    self:SetPreference(row.key, ZO_ColorDef.FloatsToHex(r, g, b, a))
                end, ZO_ColorDef.HexToFloats(self.savedVars[row.key]))
            end
        end },
        { keybind = "UI_SHORTCUT_SECONDARY", name = GetString(SI_OPTIONS_DEFAULTS), callback = function() self:ResetPreferences() end },
    }
    ZO_Gamepad_AddBackNavigationKeybindDescriptors(ui.keybinds, GAME_NAVIGATION_TYPE_BUTTON, function() SCENE_MANAGER:Hide(SCENE_NAME) end)
    local templates = { checkbox = "ZO_GamepadOptionsCheckboxRow", slider = "MapOfManyRichesGamepadSlider",
        color = "ZO_GamepadOptionsColorRow" }
    for _, row in ipairs(rows) do list:AddEntry(templates[row.type], row) end
    list:Commit()
end

function addon:OpenOptions()
    if self.settingsScene:IsShowing() then SCENE_MANAGER:Hide(SCENE_NAME)
    else SCENE_MANAGER:Push(SCENE_NAME) end
end

function addon:RegisterGamepadMenu()
    if not self.menuWatcherRegistered and MAIN_MENU_GAMEPAD_SCENE then
        self.menuWatcherRegistered = true
        MAIN_MENU_GAMEPAD_SCENE:RegisterCallback("StateChange", function(_, state)
            if state == SCENE_SHOWING or state == SCENE_SHOWN then self:RegisterGamepadMenu() end
        end)
    end
    if type(ZO_MENU_ENTRIES) ~= "table" or not MAIN_MENU_GAMEPAD then return false end
    local function CreateEntry(id, data)
        local entry = ZO_GamepadEntryData:New(data.name, data.icon)
        entry:SetIconTintOnSelection(true)
        entry:SetIconDisabledTintOnSelection(true)
        entry.id, entry.data = id, data
        return entry
    end
    local title, root = GetString(SI_GAME_MENU_ADDONS)
    for _, entry in ipairs(ZO_MENU_ENTRIES) do
        if entry.id ~= ADDONS_MENU_ID and type(entry.subMenu) == "table" and entry.data and type(entry.data.subMenu) == "table"
            and (entry.id == "LibHarvensAddonSettings" or entry.data.name == title) then root = entry; break end
    end
    local changed = false
    -- A common Add-ons menu may be created lazily on its first showing. Move
    -- only our entry into it, preserving its other addons and native callbacks.
    for index = #ZO_MENU_ENTRIES, 1, -1 do
        local entry = ZO_MENU_ENTRIES[index]
        if entry.id == ADDONS_MENU_ID and root then
            for i = #entry.subMenu, 1, -1 do
                if entry.subMenu[i].id == addon.addOnName then
                    table.remove(entry.subMenu, i)
                    table.remove(entry.data.subMenu, i)
                    changed = true
                end
            end
            if #entry.subMenu == 0 then table.remove(ZO_MENU_ENTRIES, index); changed = true end
        elseif entry.id == ADDONS_MENU_ID then root = entry end
    end
    if not root then
        root = CreateEntry(ADDONS_MENU_ID, { name = title, icon = ADDONS_ICON,
            customTemplate = "ZO_GamepadMenuEntryTemplateWithArrow", subMenu = {} })
        root.subMenu = {}
        local position = #ZO_MENU_ENTRIES + 1
        for index, entry in ipairs(ZO_MENU_ENTRIES) do
            if ZO_MENU_MAIN_ENTRIES and entry.id == ZO_MENU_MAIN_ENTRIES.ACTIVITY_FINDER then position = index; break end
        end
        table.insert(ZO_MENU_ENTRIES, position, root); changed = true
    end
    local exists = false
    for _, entry in ipairs(root.subMenu) do if entry.id == addon.addOnName then exists = true; break end end
    if not exists then
        local entry = CreateEntry(addon.addOnName, { name = addon.addOnDisplayName, icon = ICON, scene = SCENE_NAME })
        local position = #root.subMenu + 1
        for index, other in ipairs(root.subMenu) do
            local name = other.data and other.data.name
            if type(name) == "string" and name > entry.data.name then position = index; break end
        end
        table.insert(root.subMenu, position, entry)
        table.insert(root.data.subMenu, position, entry.data)
        changed = true
    end
    if changed then MAIN_MENU_GAMEPAD:RefreshMainList() end
    return true
end

-- Add a local filter row to the zone and Cyrodiil lists, using the same account
-- preference as the options panel. Leave native pin groups and filters intact.
local function AddMarkerFilter(panel)
    if not addon.savedVars.enableMarkers then return end
    local entry = ZO_GamepadEntryData:New(FILTER_NAME)
    entry.showSelectButton = true
    entry.currentValue = addon.savedVars.markerPins
    entry.onSelect = function()
        addon:SetPreference("markerPins", not addon.savedVars.markerPins)
        panel:BuildControls()
    end
    entry.narrationText = function(data) return ZO_FormatToggleNarrationText(data.text, data.currentValue) end
    panel.list:AddEntry("ZO_GamepadWorldMapFilterCheckboxOptionTemplate", entry)
end

local filtered = {}
local function RegisterFilters()
    RefreshKeyboardFilters()
    for _, name in ipairs({ "pvePanel", "pvpPanel" }) do
        local panel = GAMEPAD_WORLD_MAP_FILTERS and GAMEPAD_WORLD_MAP_FILTERS[name]
        if panel and not filtered[panel] then
            SecurePostHook(panel, "PreBuildControls", AddMarkerFilter)
            filtered[panel] = true
        end
    end
end

local toggles = { markers = "enableMarkers", vertical = "verticalMarkers", pins = "markerPins",
    surveys = "showSurveys", treasure = "showTreasure", backpack = "backpackOnly" }

local function Command(command)
    local verb, arg = tostring(command or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if verb == "" or verb == "settings" then addon:OpenOptions()
    elseif toggles[verb] and (arg == "on" or arg == "off") then addon:SetPreference(toggles[verb], arg == "on")
    elseif verb == "size" and addon:SetPreference("pinSize", tonumber(arg)) then return
    elseif verb == "defaults" then addon:ResetPreferences()
    elseif verb == "diag" or verb == "test" or verb == "testmaps" then Markers:Command(verb)
    else
        CHAT_ROUTER:AddSystemMessage("[MOMR] /momr settings, markers|vertical|pins|surveys|treasure|backpack on/off, size 16-36, defaults, diag, test, testmaps")
    end
end

function addon:CreateOptions()
    if self.settingsScene then return end
    self.settingsScene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    self.settingsScene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    self.settingsScene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_OPTIONS)
    self.settingsScene:AddFragment(FRAME_EMOTE_FRAGMENT_SYSTEM)
    self.settingsScene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    self.settingsScene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    self.settingsScene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    self.settingsScene:AddFragment(ZO_FadeSceneFragment:New(MapOfManyRichesGamepad))
    self.settingsScene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            self:CreateSettingsUI()
            self.settingsUI.active = true
            self.settingsUI.list:Activate()
            self:RefreshOptions()
            KEYBIND_STRIP:AddKeybindButtonGroup(self.settingsUI.keybinds)
            self.settingsUI.keybindsAdded = true
        elseif state == SCENE_HIDING and self.settingsUI then
            self.settingsUI.active = false
            if self.settingsUI.activeSlider then self.settingsUI.activeSlider:Deactivate(); self.settingsUI.activeSlider = nil end
            self.settingsUI.list:Deactivate()
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.settingsUI.keybinds)
            self.settingsUI.keybindsAdded = false
            GAMEPAD_TOOLTIPS:Reset(GAMEPAD_LEFT_TOOLTIP)
        end
    end)
    SLASH_COMMANDS["/momr"] = Command
    self:RegisterGamepadMenu()
    RegisterFilters()
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapSavedVarsReady", RegisterFilters)
    EVENT_MANAGER:RegisterForEvent("MOMR_Options", EVENT_PLAYER_ACTIVATED, function()
        self:RegisterGamepadMenu()
        RegisterFilters()
        EVENT_MANAGER:UnregisterForEvent("MOMR_Options", EVENT_PLAYER_ACTIVATED)
    end)
end
