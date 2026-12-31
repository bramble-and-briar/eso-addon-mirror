local MCH = MonsterCofferHelper

local GamepadSettings = {}
MCH.GamepadSettings = GamepadSettings

--------------------------------------------------------------------------------
-- The settings, for a player using a gamepad
--------------------------------------------------------------------------------
--
-- On PC, LibAddonMenu's panel only exists in the keyboard menus. In gamepad
-- mode the same options, taken from Settings.Options, get their own entry in the
-- game's Options menu, next to Add-Ons. It opens a dialog, and so does
-- /coffer settings.
--------------------------------------------------------------------------------

local DIALOG_NAME = "MONSTER_COFFER_HELPER_SETTINGS"
local ICON = "EsoUI/Art/LFG/Gamepad/gp_LFG_menuIcon_normalDungeon.dds"

local function CheckboxEntry(option)
    return {
        template = "ZO_CheckBoxTemplate_WithoutIndent_Gamepad",
        text = option.name,
        templateData = {
            checked = option.getFunc,
            setChecked = function(checkBox, checked)
                option.setFunc(checked)
                SCREEN_NARRATION_MANAGER:QueueDialog(checkBox.dialog)
            end,
            setup = function(control, data, ...)
                control.checkBox.dialog = data.dialog
                ZO_GamepadCheckBoxTemplate_Setup(control, data, ...)
            end,
            callback = function(dialog)
                ZO_GamepadCheckBoxTemplate_OnClicked(dialog.entryList:GetTargetControl())
            end,
            tooltip = option.tooltip,
            narrationText = ZO_GetDefaultParametricListToggleNarrationText,
        },
    }
end

-- A slider's values, as a dropdown.
local function DropdownEntry(option)
    local function OnSelected(_, _, entry)
        option.setFunc(entry.value)
    end

    return {
        template = "ZO_GamepadDropdownItem",
        header = option.name,
        templateData = {
            setup = function(control, data, selected)
                local dropdown = control.dropdown
                data.dialog.dropdowns[dropdown] = true

                dropdown:SetNormalColor(ZO_GAMEPAD_COMPONENT_COLORS.UNSELECTED_INACTIVE:UnpackRGB())
                dropdown:SetHighlightedColor(ZO_GAMEPAD_COMPONENT_COLORS.SELECTED_ACTIVE:UnpackRGB())
                dropdown:SetSelectedItemTextColor(selected)

                dropdown:SetSortsItems(false)
                dropdown:ClearItems()
                local current = option.getFunc()
                local currentIndex, index = 1, 0
                for value = option.min, option.max, option.step do
                    index = index + 1
                    if value == current then currentIndex = index end
                    local entry = dropdown:CreateItemEntry(tostring(value), OnSelected)
                    entry.value = value
                    dropdown:AddItem(entry)
                end
                dropdown:UpdateItems()
                SCREEN_NARRATION_MANAGER:RegisterDialogDropdown(data.dialog, dropdown)

                local IGNORE_CALLBACK = true
                dropdown:SelectItemByIndex(currentIndex, IGNORE_CALLBACK)
            end,
            callback = function(dialog)
                dialog.entryList:GetTargetControl().dropdown:Activate()
            end,
            tooltip = option.tooltip,
            narrationText = ZO_GetDefaultParametricListDropdownNarrationText,
        },
    }
end

local ENTRY_BUILDERS = {
    checkbox = CheckboxEntry,
    slider   = DropdownEntry,
}

-- Only what applies to the gamepad store: options marked keyboardOnly move or
-- lock the window, which is not used there.
local function BuildEntries(options)
    local entries = {}
    for _, option in ipairs(options) do
        local build = not option.keyboardOnly and ENTRY_BUILDERS[option.type]
        if build then entries[#entries + 1] = build(option) end
    end
    return entries
end

local function Setup(dialog)
    ZO_GenericGamepadDialog_RefreshText(dialog, GetString(SI_MCH_TITLE))
    dialog.dropdowns = {}
    dialog:setupFunc()
end

local function CloseDropdowns(dialog)
    for dropdown in pairs(dialog.dropdowns or {}) do
        dropdown:Deactivate()
    end
    dialog.dropdowns = nil
end

-- The selected option's explanation, beside the dialog.
local function ShowTooltip(dialog, _, data)
    if data and data.tooltip then
        GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_LEFT_DIALOG_TOOLTIP, data.tooltip)
        ZO_GenericGamepadDialog_ShowTooltip(dialog)
    else
        ZO_GenericGamepadDialog_HideTooltip(dialog)
    end
end

function GamepadSettings.Show()
    ZO_Dialogs_ShowGamepadDialog(DIALOG_NAME)
end

local function AddToOptionsMenu()
    local entry = ZO_GamepadEntryData:New(GetString(SI_MCH_TITLE), ICON)
    entry:SetIconTintOnSelection(true)
    -- Add-Ons is one after Account. Entries with the same order sort by name.
    entry.sortOrder = ZO_GAMEPAD_OPTIONS_CATEGORY_SORT_ORDER[SETTING_PANEL_ACCOUNT] + 2
    entry.callback = GamepadSettings.Show
    GAMEPAD_OPTIONS:RegisterCustomCategory(entry)
end

function GamepadSettings.Initialize()
    ZO_Dialogs_RegisterCustomDialog(DIALOG_NAME, {
        gamepadInfo    = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        setup          = Setup,
        parametricList = BuildEntries(MCH.Settings.Options()),
        parametricListOnSelectionChangedCallback = ShowTooltip,
        -- Pressing a button changes an option; only Back closes the dialog.
        blockDialogReleaseOnPress = true,
        buttons = {
            {
                keybind  = "DIALOG_PRIMARY",
                text     = SI_GAMEPAD_SELECT_OPTION,
                callback = function(dialog)
                    local data = dialog.entryList:GetTargetData()
                    if data and data.callback then data.callback(dialog) end
                end,
            },
            {
                keybind  = "DIALOG_NEGATIVE",
                text     = SI_GAMEPAD_BACK_OPTION,
                callback = function()
                    ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG_NAME)
                end,
            },
        },
        onHidingCallback = CloseDropdowns,
        noChoiceCallback = CloseDropdowns,
    })
    AddToOptionsMenu()
end
