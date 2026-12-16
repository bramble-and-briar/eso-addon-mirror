local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local SELECT_DIALOG = P.SELECT_DIALOG
local CHECKLIST_DIALOG = P.CHECKLIST_DIALOG
local TEXT_DIALOG = P.TEXT_DIALOG
local DEFAULTS_DIALOG = P.DEFAULTS_DIALOG
local CONFIRM_DIALOG = P.CONFIRM_DIALOG
local TEXT_MAX_CHARS = P.TEXT_MAX_CHARS
local CHECKED_ICON = P.CHECKED_ICON
local UNCHECKED_ICON = P.UNCHECKED_ICON
local CURRENT_ICON = P.CURRENT_ICON
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local GetValue = P.GetValue
local GetChoices = P.GetChoices
local ChoiceValue = P.ChoiceValue
local ChoiceName = P.ChoiceName
local FindChoiceIndex = P.FindChoiceIndex
local SelectedSet = P.SelectedSet
local ToggleChoices = P.ToggleChoices

--------------------------------------------------
-- Previews
--------------------------------------------------
function S.RaisePreviews(raise)
    if raise then
        S.raised = {}
        local controls = S.menu and Resolve(S.menu.previewControls)
        if type(controls) ~= "table" then return end
        for i = 1, #controls do
            local control = controls[i]
            if control and control.GetDrawTier and control.SetDrawTier then
                S.raised[#S.raised + 1] = { control = control, tier = control:GetDrawTier() }
                control:SetDrawTier(DT_MEDIUM)
            end
        end
    else
        for i = 1, #S.raised do
            local entry = S.raised[i]
            entry.control:SetDrawTier(entry.tier)
        end
        S.raised = {}
    end
end

--------------------------------------------------
-- Dialogs
--------------------------------------------------
local function ReleaseDialog(name)
    if ZO_Dialogs_ReleaseDialogOnButtonPress then
        ZO_Dialogs_ReleaseDialogOnButtonPress(name)
    else
        ZO_Dialogs_ReleaseDialog(name)
    end
end

local function DialogTitle(dialog)
    return dialog and dialog.data and dialog.data.title or ""
end

local function SelectTargetIndex(dialog, index)
    local list = dialog.entryList
    if not list then return end
    if list.SetTargetIndex then
        list:SetTargetIndex(index)
    elseif list.SetSelectedIndexWithoutAnimation then
        list:SetSelectedIndexWithoutAnimation(index)
    end
end

local function DialogPrimaryButton()
    return {
        keybind = "DIALOG_PRIMARY",
        text = SI_GAMEPAD_SELECT_OPTION,
        callback = function(dialog)
            local targetData = dialog.entryList and dialog.entryList:GetTargetData()
            if targetData and targetData.callback then
                targetData.callback(dialog)
            end
        end,
    }
end

local function SelectEntrySetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    ZO_SharedGamepadEntry_OnSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    local label = control.label or control:GetNamedChild("Label")
    if not label then return end
    local text = data.baseText or ""
    if data.isCurrent then
        text = zo_iconTextFormat(CURRENT_ICON, 24, 24, text)
    end
    label:SetText(text)
end

local function ChecklistEntrySetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    ZO_SharedGamepadEntry_OnSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    local label = control.label or control:GetNamedChild("Label")
    if not label then return end
    local checked = SelectedSet(data.libOption)[data.libValue] == true
    label:SetText(zo_iconTextFormat(checked and CHECKED_ICON or UNCHECKED_ICON, 32, 32, data.baseText or ""))
end

local function RegisterSelectDialog()
    ZO_Dialogs_RegisterCustomDialog(SELECT_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = DialogTitle },
        setup = function(dialog)
            local opt = dialog.data and dialog.data.libOption
            local isToggle = type(opt) == "table" and opt.type == "toggle"
            local choices = isToggle and ToggleChoices(opt) or GetChoices(opt)
            local currentIndex
            if isToggle then
                currentIndex = (GetValue(opt) == true) and 1 or 2
            else
                currentIndex = FindChoiceIndex(opt, GetValue(opt))
            end
            local list = {}
            for i = 1, #choices do
                local choice = choices[i]
                local name = ChoiceName(choice)
                list[#list + 1] = {
                    template = "ZO_GamepadMenuEntryTemplate",
                    templateData = {
                        text = name,
                        baseText = name,
                        isCurrent = (i == currentIndex),
                        setup = SelectEntrySetup,
                        callback = function()
                            ReleaseDialog(SELECT_DIALOG)
                            S.SetOption(opt, ChoiceValue(choice))
                        end,
                    },
                }
            end
            dialog.info.parametricList = list
            dialog:setupFunc()
            SelectTargetIndex(dialog, currentIndex or 1)
        end,
        blockDialogReleaseOnPress = true,
        buttons = {
            DialogPrimaryButton(),
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
                callback = function() ReleaseDialog(SELECT_DIALOG) end,
            },
        },
    })
end

local function RegisterChecklistDialog()
    ZO_Dialogs_RegisterCustomDialog(CHECKLIST_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = DialogTitle },
        setup = function(dialog)
            local opt = dialog.data and dialog.data.libOption
            local choices = GetChoices(opt)
            local list = {}
            for i = 1, #choices do
                local choice = choices[i]
                local name = ChoiceName(choice)
                local value = ChoiceValue(choice)
                list[#list + 1] = {
                    template = "ZO_GamepadMenuEntryTemplate",
                    templateData = {
                        text = name,
                        baseText = name,
                        libOption = opt,
                        libValue = value,
                        setup = ChecklistEntrySetup,
                        callback = function(dialogRef)
                            local set = SelectedSet(opt)
                            if set[value] then set[value] = nil else set[value] = true end
                            local values = {}
                            for j = 1, #choices do
                                local v = ChoiceValue(choices[j])
                                if set[v] then values[#values + 1] = v end
                            end
                            PlaySound(SOUNDS.DEFAULT_CLICK)
                            S.SetOption(opt, values)
                            if dialogRef and dialogRef.entryList then
                                dialogRef.entryList:RefreshVisible()
                            end
                        end,
                    },
                }
            end
            dialog.info.parametricList = list
            dialog:setupFunc()
            SelectTargetIndex(dialog, 1)
        end,
        blockDialogReleaseOnPress = true,
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_GAMEPAD_TOGGLE_OPTION,
                callback = function(dialog)
                    local targetData = dialog.entryList and dialog.entryList:GetTargetData()
                    if targetData and targetData.callback then
                        targetData.callback(dialog)
                    end
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_GAMEPAD_BACK_OPTION,
                callback = function() ReleaseDialog(CHECKLIST_DIALOG) end,
            },
        },
    })
end

local function RegisterTextDialog()
    ZO_Dialogs_RegisterCustomDialog(TEXT_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = DialogTitle },
        setup = function(dialog)
            dialog.info.parametricList = {
                {
                    template = "ZO_Gamepad_GenericDialog_Parametric_TextFieldItem",
                    templateData = {
                        nameField = true,
                        textChangedCallback = function(control)
                            if dialog.data then
                                dialog.data.text = control:GetText()
                            end
                        end,
                        setup = function(control, data, selected, reselectingDuringRebuild, enabled, active)
                            control.highlight:SetHidden(not selected)
                            control.editBoxControl.textChangedCallback = data.textChangedCallback
                            if control.editBoxControl.SetMaxInputChars then
                                control.editBoxControl:SetMaxInputChars(TEXT_MAX_CHARS)
                            end
                            if control.editBoxControl.SetDefaultText then
                                control.editBoxControl:SetDefaultText("")
                            end
                            control.editBoxControl:SetText((dialog.data and dialog.data.text) or "")
                            data.control = control
                        end,
                        callback = function(dialogRef)
                            local targetData = dialogRef.entryList:GetTargetData()
                            if targetData and targetData.control and targetData.control.editBoxControl and targetData.control.editBoxControl.TakeFocus then
                                targetData.control.editBoxControl:TakeFocus()
                            end
                        end,
                        narrationText = ZO_GetDefaultParametricListEditBoxNarrationText,
                    },
                },
                {
                    template = "ZO_GamepadTextFieldSubmitItem",
                    templateData = {
                        text = "Apply",
                        setup = function(control, data, selected, reselectingDuringRebuild, enabled, active)
                            ZO_SharedGamepadEntry_OnSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
                        end,
                        callback = function(dialogRef)
                            local opt = dialogRef.data and dialogRef.data.libOption
                            local text = (dialogRef.data and dialogRef.data.text) or ""
                            ReleaseDialog(TEXT_DIALOG)
                            S.SetOption(opt, text)
                        end,
                    },
                },
            }
            dialog:setupFunc()
        end,
        blockDialogReleaseOnPress = true,
        buttons = {
            DialogPrimaryButton(),
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
                callback = function() ReleaseDialog(TEXT_DIALOG) end,
            },
        },
    })
end

local function RegisterDefaultsDialog()
    ZO_Dialogs_RegisterCustomDialog(DEFAULTS_DIALOG, {
        mustChoose = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = SI_OPTIONS_RESET_TITLE },
        mainText = {
            text = function()
                return "Reset the settings on " .. S.PageTitle() .. " to their defaults?"
            end,
        },
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_OPTIONS_RESET,
                callback = function() S.ResetPage() end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

local function RegisterConfirmDialog()
    ZO_Dialogs_RegisterCustomDialog(CONFIRM_DIALOG, {
        mustChoose = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = SI_OPTIONS_RESET_TITLE },
        mainText = {
            text = function()
                return ResolveText(S.confirmOption and S.confirmOption.confirm)
            end,
        },
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_OPTIONS_RESET,
                callback = function()
                    local opt = S.confirmOption
                    S.confirmOption = nil
                    if opt and type(opt.func) == "function" then opt.func() end
                    PlaySound(SOUNDS.DEFAULT_CLICK)
                    S.InvalidateAll()
                    S.RefreshAll()
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
                callback = function() S.confirmOption = nil end,
            },
        },
    })
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.RegisterSelectDialog = RegisterSelectDialog
P.RegisterChecklistDialog = RegisterChecklistDialog
P.RegisterTextDialog = RegisterTextDialog
P.RegisterDefaultsDialog = RegisterDefaultsDialog
P.RegisterConfirmDialog = RegisterConfirmDialog
