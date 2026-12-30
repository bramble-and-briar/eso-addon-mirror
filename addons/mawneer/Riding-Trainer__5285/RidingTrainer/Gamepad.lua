-- The same settings in gamepad mode: Options > Riding Trainer. LibAddonMenu draws its panel in the
-- keyboard menu only, so this adds an entry to the gamepad Options menu, opening a dialog with the
-- dropdowns, checkboxes and sliders of Panel.Controls(). Such a dialog has no slider: a slider becomes a
-- dropdown in steps of 10.

local NS = RidingTrainer
NS.Gamepad = {}
local Gamepad = NS.Gamepad

local DIALOG = NS.name .. "Settings"
local IGNORE_CALLBACK = true
local SLIDER_STEP = 10

local function onClosing(dialog)
    NS.Banner.SetPreview(false)
    local control = dialog.entryList and dialog.entryList:GetTargetControl() -- no list if it could not open
    if control and control.dropdown then control.dropdown:Deactivate() end
end

-- The values and their names; for a slider, its steps and the current value.
local function choicesOf(setting)
    if setting.choices then return setting.choicesValues, setting.choices end
    local values, names, current = {}, {}, setting.getFunc()
    for v = setting.min, setting.max, SLIDER_STEP do
        if current > v - SLIDER_STEP and current < v then values[#values + 1] = current end
        values[#values + 1] = v
    end
    for i, v in ipairs(values) do names[i] = tostring(v) end
    return values, names
end

local function setupDropdown(dropdown, setting, selected, dialog)
    dropdown:SetNormalColor(ZO_GAMEPAD_COMPONENT_COLORS.UNSELECTED_INACTIVE:UnpackRGB())
    dropdown:SetHighlightedColor(ZO_GAMEPAD_COMPONENT_COLORS.SELECTED_ACTIVE:UnpackRGB())
    dropdown:SetSelectedItemTextColor(selected)
    dropdown:SetSortsItems(false)
    dropdown:ClearItems()
    local current
    local values, names = choicesOf(setting)
    for i, value in ipairs(values) do
        dropdown:AddItem(dropdown:CreateItemEntry(names[i], function() setting.setFunc(value) end))
        if value == setting.getFunc() then current = i end
    end
    dropdown:UpdateItems()
    dropdown:SelectItemByIndex(current or 1, IGNORE_CALLBACK)
    SCREEN_NARRATION_MANAGER:RegisterDialogDropdown(dialog, dropdown)
end

local rowOf = {} -- by LibAddonMenu control type

function rowOf.dropdown(setting)
    return {
        template = "ZO_GamepadDropdownItem",
        header = setting.name,
        templateData = {
            setup = function(control, data, selected) setupDropdown(control.dropdown, setting, selected, data.dialog) end,
            callback = function(dialog) dialog.entryList:GetTargetControl().dropdown:Activate() end,
            tooltip = setting.tooltip,
            narrationText = ZO_GetDefaultParametricListDropdownNarrationText,
        },
    }
end

rowOf.slider = rowOf.dropdown

function rowOf.checkbox(setting)
    return {
        template = "ZO_CheckBoxTemplate_WithoutIndent_Gamepad",
        text = setting.name,
        templateData = {
            setup = function(control, data, ...)
                control.checkBox.dialog = data.dialog
                ZO_GamepadCheckBoxTemplate_Setup(control, data, ...)
            end,
            checked = function() return setting.getFunc() end,
            setChecked = function(checkBox, checked)
                setting.setFunc(checked)
                SCREEN_NARRATION_MANAGER:QueueDialog(checkBox.dialog)
            end,
            callback = function(dialog) ZO_GamepadCheckBoxTemplate_OnClicked(dialog.entryList:GetTargetControl()) end,
            tooltip = setting.tooltip,
            narrationText = ZO_GetDefaultParametricListToggleNarrationText,
        },
    }
end

function Gamepad.Init()
    if not GAMEPAD_OPTIONS then return end
    local rows = {}
    for i, setting in ipairs(NS.Panel.Controls()) do rows[i] = rowOf[setting.type](setting) end

    ZO_Dialogs_RegisterCustomDialog(DIALOG, {
        blockDialogReleaseOnPress = true, -- choosing a value keeps the dialog open
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = NS.title },
        setup = function(dialog)
            dialog:setupFunc()
            NS.Banner.SetPreview(true)
        end,
        parametricList = rows,
        parametricListOnSelectionChangedCallback = function(dialog, _, data)
            if data and data.tooltip then
                GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_LEFT_DIALOG_TOOLTIP, data.tooltip)
                ZO_GenericGamepadDialog_ShowTooltip(dialog)
            else
                ZO_GenericGamepadDialog_HideTooltip(dialog)
            end
        end,
        buttons = {
            { keybind = "DIALOG_PRIMARY", text = SI_GAMEPAD_SELECT_OPTION,
              callback = function(dialog)
                  local data = dialog.entryList:GetTargetData()
                  if data then data.callback(dialog) end
              end },
            { keybind = "DIALOG_NEGATIVE", text = SI_GAMEPAD_BACK_OPTION,
              callback = function() ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG) end },
        },
        onHidingCallback = onClosing,
        noChoiceCallback = onClosing,
    })

    local entry = ZO_GamepadEntryData:New(NS.title, "EsoUI/Art/Mounts/Gamepad/gp_ridingSkill_speed.dds")
    entry:SetIconTintOnSelection(true)
    entry.sortOrder = ZO_GAMEPAD_OPTIONS_CATEGORY_SORT_ORDER[SETTING_PANEL_ACCOUNT] + 2 -- after Add-Ons
    entry.callback = function() ZO_Dialogs_ShowGamepadDialog(DIALOG) end
    GAMEPAD_OPTIONS:RegisterCustomCategory(entry)
end
