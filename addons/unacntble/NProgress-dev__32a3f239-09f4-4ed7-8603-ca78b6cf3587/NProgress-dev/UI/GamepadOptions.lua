local GamepadOptions = {}
NProgress.GamepadOptions = GamepadOptions

local PanelIds = {
    ROOT = 19200,
    DUNGEONS = 19201,
    DLC_DUNGEONS = 19202,
    SOLO_DUNGEONS = 19203,
    TRIALS = 19204,
    ARENAS = 19205,
    INFINITE_ARCHIVE = 19206,
    ARCHIVE_TRACKING = 19207,
}
GamepadOptions.PanelIds = PanelIds

local OPTIONS_SCENE = "gamepad_options_panel"
local LANGUAGE_DIALOG = "NProgress_LANGUAGE_RELOAD_CONFIRM"
local parentPanels = {
    [PanelIds.DUNGEONS] = PanelIds.ROOT,
    [PanelIds.DLC_DUNGEONS] = PanelIds.ROOT,
    [PanelIds.SOLO_DUNGEONS] = PanelIds.ROOT,
    [PanelIds.TRIALS] = PanelIds.ROOT,
    [PanelIds.ARENAS] = PanelIds.ROOT,
    [PanelIds.INFINITE_ARCHIVE] = PanelIds.ROOT,
    [PanelIds.ARCHIVE_TRACKING] = PanelIds.INFINITE_ARCHIVE,
}
local parentSelections = {}
local panelsRegistered = false
local sceneWatcherInstalled = false
local settingsOpen = false
local queuedLanguage
local languageDialogRegistered = false
local backCallback

local function SetPreview(panelId)
    local features = NProgress.Features
    local dungeons = features.ProgressDungeons
    local dungeonGroup
    if panelId == PanelIds.DUNGEONS then
        dungeonGroup = dungeons.GetBaseGroupKey()
    elseif panelId == PanelIds.DLC_DUNGEONS then
        dungeonGroup = dungeons.GetDlcGroupKey()
    end
    dungeons.SetSettingsPanelVisible(dungeonGroup)
    features.ProgressSoloDungeons.SetSettingsPanelVisible(panelId == PanelIds.SOLO_DUNGEONS)
    features.ProgressTrials.SetSettingsPanelVisible(panelId == PanelIds.TRIALS)
    features.ProgressArenas.SetSettingsPanelVisible(panelId == PanelIds.ARENAS)
    features.ProgressInfiniteArchive.SetSettingsPanelVisible(panelId == PanelIds.INFINITE_ARCHIVE)
end

local function UpdateBackKeybind(panelId)
    if parentPanels[panelId] then
        GAMEPAD_OPTIONS:ReplaceBackKeybind(backCallback)
    elseif GAMEPAD_OPTIONS.overrideBackCallback == backCallback then
        GAMEPAD_OPTIONS:RevertBackKeybind()
    end
end

function GamepadOptions.OpenRootPanel()
    if not GamepadOptions.RegisterPanels() or not GamepadOptions.InstallSceneWatcher() then return end
    GAMEPAD_OPTIONS.currentCategory = PanelIds.ROOT
    settingsOpen = true
    SCENE_MANAGER:Push(OPTIONS_SCENE)
end

function GamepadOptions.ShowPanel(panelId, selectedIndex)
    if panelId ~= PanelIds.ROOT and not parentPanels[panelId] then return end

    local optionsList = GAMEPAD_OPTIONS.optionsList
    if optionsList then
        if parentPanels[panelId] == GAMEPAD_OPTIONS.currentCategory then
            parentSelections[panelId] = optionsList:GetSelectedIndex()
        end
        GAMEPAD_OPTIONS:DeactivateSelectedControl()
    end

    GAMEPAD_OPTIONS.currentCategory = panelId
    GAMEPAD_OPTIONS:RefreshHeader()
    GAMEPAD_OPTIONS:RefreshOptionsList()
    if optionsList and selectedIndex then
        optionsList:SetSelectedIndexWithoutAnimation(selectedIndex, true)
    end
    SetPreview(panelId)
    UpdateBackKeybind(panelId)
end

backCallback = function()
    local child = GAMEPAD_OPTIONS.currentCategory
    local parent = parentPanels[child]
    if parent then
        GamepadOptions.ShowPanel(parent, parentSelections[child])
    end
end

function GamepadOptions.GetPendingLanguagePreference()
    return queuedLanguage or NProgress.Lexicon.GetLanguagePreference()
end

function GamepadOptions.SetPendingLanguagePreference(language)
    if not NProgress.Lexicon.IsLanguagePreference(language) then return end
    local preference = NProgress.Lexicon.NormalizeLanguagePreference(language)
    queuedLanguage = preference ~= NProgress.Lexicon.GetLanguagePreference() and preference or nil
end

local function PromptForLanguageChange()
    local preference = queuedLanguage
    queuedLanguage = nil
    if not preference or preference == NProgress.Lexicon.GetLanguagePreference() then return end

    if not languageDialogRegistered then
        ZO_Dialogs_RegisterCustomDialog(LANGUAGE_DIALOG, {
            canQueue = true,
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = NProgress.L("dialogs.language_reload.title") },
            mainText = { text = NProgress.L("dialogs.language_reload.message") },
            buttons = {
                {
                    keybind = "DIALOG_PRIMARY",
                    text = SI_DIALOG_YES,
                    callback = function(dialog)
                        if NProgress.Lexicon.SetLanguagePreference(dialog.data.preference) then
                            ReloadUI("ingame")
                        end
                    end,
                },
                { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_NO },
            },
        })
        languageDialogRegistered = true
    end
    zo_callLater(function()
        ZO_Dialogs_ShowGamepadDialog(LANGUAGE_DIALOG, { preference = preference })
    end, 1)
end

function GamepadOptions.InstallSceneWatcher()
    if sceneWatcherInstalled then return true end
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetScene(OPTIONS_SCENE)
    if not scene then return false end

    scene:RegisterCallback("StateChange", function(_, state)
        if not settingsOpen then return end

        if state == SCENE_SHOWING then
            local panelId = GAMEPAD_OPTIONS.currentCategory
            SetPreview(panelId)
            UpdateBackKeybind(panelId)
        elseif state == SCENE_HIDING or state == SCENE_HIDDEN then
            SetPreview(nil)
            UpdateBackKeybind(nil)
            if state == SCENE_HIDDEN then
                settingsOpen = false
                PromptForLanguageChange()
            end
        end
    end)
    sceneWatcherInstalled = true
    return true
end

local function RefreshOption(control, option)
    option.nprogressUpdating = true
    ZO_Options_UpdateOption(control)
    option.nprogressUpdating = nil
end

local function NarrateSelection(control)
    local manager = control.optionsManager
    if SCREEN_NARRATION_MANAGER and manager and manager:IsShowing() then
        SCREEN_NARRATION_MANAGER:QueueParametricListEntry(manager:GetCurrentList())
    end
end

local function ApplyOption(control, value)
    local option = control.data
    if option.enabled == false or option.nprogressUpdating then return end
    option.SetSettingOverride(control, value)
    if control.data == option then
        RefreshOption(control, option)
        NarrateSelection(control)
    end
end

local function OnListSelectionChanged(selected, previous, rebuilding)
    if selected and selected.parentControl and previous and not rebuilding then
        ApplyOption(selected.parentControl, selected.value)
    end
end

local function SetOptionHandler(control)
    local option = control.data
    if option.controlType == OPTIONS_FINITE_LIST and control.horizontalListObject then
        control.horizontalListObject:SetOnSelectedDataChangedCallback(OnListSelectionChanged)
    elseif option.controlType == OPTIONS_CHECKBOX then
        local checkbox = control:GetNamedChild("Checkbox")
        ZO_CheckButton_SetToggleFunction(checkbox, function(_, value) ApplyOption(control, value) end)
    elseif option.controlType == OPTIONS_SLIDER then
        local slider = control:GetNamedChild("Slider")
        slider:SetHandler("OnValueChanged", function(_, value)
            if option.nprogressUpdating or option.enabled == false then return end
            option.SetSettingOverride(control, value)
            local nameLabel = control:GetNamedChild("Name")
            nameLabel:SetText(option.text())
            NarrateSelection(control)
        end)
    end
end

local function InitializeOption(control)
    local option = control.data
    SetOptionHandler(control)
    -- Native controls can replace their listeners during initialization.
    zo_callLater(function()
        if control.data == option then SetOptionHandler(control) end
    end, 0)
end

local function InitializeNavigation(control)
    if not control.NProgressChevron then
        local chevron = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
        chevron:SetDimensions(24, 24)
        chevron:SetTexture("EsoUI/Art/Buttons/Gamepad/gp_menu_rightArrow.dds")
        chevron:SetAnchor(RIGHT, control, RIGHT, -8, 0)
        control.NProgressChevron = chevron
    end
    control.NProgressChevron:SetHidden(false)
end

local function InitializeAction(control)
    if control.NProgressChevron then control.NProgressChevron:SetHidden(true) end
end

local function NewOption(panelId, settingId, kind, label, tooltip)
    return {
        panel = panelId,
        system = panelId,
        settingId = settingId,
        controlType = kind,
        text = label,
        gamepadTextOverride = label,
        tooltipText = tooltip,
        excludeFromResetToDefault = true,
        gamepadCustomTooltipFunction = function(control)
            GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(control, tooltip)
        end,
    }
end

local function NewValueOption(panelId, settingId, kind, label, tooltip, get, set)
    local option = NewOption(panelId, settingId, kind, label, tooltip)
    option.onInitializeFunction = InitializeOption
    option.GetSettingOverride = function() return get() end
    option.SetSettingOverride = function(_, value) set(value) end
    return option
end

function GamepadOptions.ListOption(panelId, settingId, label, tooltip, get, set, choices, choiceNames)
    local option = NewValueOption(panelId, settingId, OPTIONS_FINITE_LIST, label, tooltip, get, set)
    option.valid = choices
    option.itemText = choiceNames
    return option
end

function GamepadOptions.CheckboxOption(panelId, settingId, label, tooltip, get, set, enabled)
    local option = NewValueOption(panelId, settingId, OPTIONS_CHECKBOX, label, tooltip, get, set)
    option.gamepadIsEnabledCallback = enabled
    return option
end

function GamepadOptions.SliderOption(panelId, settingId, label, tooltip, get, set, minValue, maxValue, format)
    local function SliderLabel()
        return label .. " (" .. string.format(format, get()) .. ")"
    end
    local option = NewValueOption(panelId, settingId, OPTIONS_SLIDER, SliderLabel, tooltip, get, set)
    option.minValue = minValue
    option.maxValue = maxValue
    option.valueFormat = format
    option.showValue = true
    option.showValueMin = minValue
    option.showValueMax = maxValue
    option.gamepadValueStepPercent = 100 / (maxValue - minValue)
    return option
end

function GamepadOptions.ActionOption(panelId, settingId, label, tooltip, callback)
    local option = NewOption(panelId, settingId, OPTIONS_INVOKE_CALLBACK, label, tooltip)
    option.onInitializeFunction = InitializeAction
    option.callback = callback
    return option
end

function GamepadOptions.NavigationOption(panelId, settingId, label, tooltip, targetPanelId)
    local option = GamepadOptions.ActionOption(panelId, settingId, label, tooltip, function()
        GamepadOptions.ShowPanel(targetPanelId)
    end)
    option.onInitializeFunction = InitializeNavigation
    return option
end

function GamepadOptions.WithHeader(option, text)
    option.header = function() return text end
    return option
end

function GamepadOptions.RefreshCurrentOptionsList()
    if settingsOpen then GAMEPAD_OPTIONS:RefreshOptionsList() end
end

function GamepadOptions.RegisterPanels()
    if panelsRegistered then return true end
    if not GAMEPAD_OPTIONS or not GAMEPAD_SETTINGS_DATA or not ZO_SharedOptions then return false end

    for _, panel in ipairs(GamepadOptions.BuildPanels()) do
        local stringId = "SI_SETTINGSYSTEMPANEL" .. panel.id
        ZO_CreateStringId(stringId, panel.title)
        SafeAddVersion(stringId, 1)
        local shared = {}
        for _, option in ipairs(panel.options) do
            shared[option.settingId] = ZO_ShallowTableCopy(option)
        end
        ZO_SharedOptions.AddTableToPanel(panel.id, { [panel.id] = shared })
        GAMEPAD_SETTINGS_DATA[panel.id] = panel.options
    end
    panelsRegistered = true
    return true
end

function GamepadOptions.Initialize()
    local attempts = 0
    local function TryInitialize()
        local panelsReady = GamepadOptions.RegisterPanels()
        local sceneReady = GamepadOptions.InstallSceneWatcher()
        local menuReady = GamepadOptions.InstallMenuWatcher()
        GamepadOptions.InstallSharedAddonsMenuHook()
        if panelsReady and sceneReady and menuReady then
            GamepadOptions.EnsureMainMenuEntry(false)
            return
        end
        attempts = attempts + 1
        if attempts < 10 then zo_callLater(TryInitialize, 1000) end
    end
    TryInitialize()
end
