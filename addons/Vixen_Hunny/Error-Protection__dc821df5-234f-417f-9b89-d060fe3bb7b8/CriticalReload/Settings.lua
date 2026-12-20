-- Settings as a gamepad menu screen: the same scene setup, list, header, tooltips and
-- button bar as the game's own menus. Opened from the main menu or /critreload settings.

local Addon = CriticalReload
local DEFAULTS = Addon.DEFAULTS

local SCENE_NAME = "criticalReloadGamepad"
local TEMPLATE = "ZO_GamepadMenuEntryTemplate"
local HEADER_TEMPLATE = "ZO_GamepadMenuEntryHeaderTemplate"
local TEXT_DIALOG = "CRITICAL_RELOAD_TEXT_INPUT"
local ICON = "/esoui/art/options/gamepad/gp_options_addons.dds"

local screen
local failed = false -- the screen could not be built: never try to show it
local Rebuild

local function Print(text)
    d("|cFF5555[Critical Reload]|r " .. text)
end

-------------------------------------------------------------------------------
-- Text entry for "Ignored addons" (uses the game's dialog and virtual keyboard)
-------------------------------------------------------------------------------

local typedText = ""

local function RegisterTextDialog()
    ZO_Dialogs_RegisterCustomDialog(TEXT_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        blockDialogReleaseOnPress = true,
        setup = function(dialog) dialog:setupFunc() end,
        title = { text = "Ignored addons" },
        mainText = { text = "Addon folder names or parts of them, separated by commas." },
        parametricList = {
            {
                template = "ZO_Gamepad_GenericDialog_Parametric_TextFieldItem",
                templateData = {
                    textChangedCallback = function(control) typedText = control:GetText() end,
                    setup = function(control, data, selected)
                        control.highlight:SetHidden(not selected)
                        local edit = control.editBoxControl
                        local text = typedText -- SetMaxInputChars and SetText can trigger the callback
                        edit.textChangedCallback = data.textChangedCallback
                        edit:SetMaxInputChars(300)
                        if edit:GetText() ~= text then edit:SetText(text) end
                    end,
                    callback = function(dialog)
                        local control = dialog.entryList:GetTargetControl()
                        if control and control.editBoxControl then control.editBoxControl:TakeFocus() end
                    end,
                },
            },
            {
                template = TEMPLATE,
                templateData = {
                    text = "Save",
                    setup = ZO_SharedGamepadEntry_OnSetup,
                    callback = function()
                        Addon.sv.ignored = typedText
                        ZO_Dialogs_ReleaseDialogOnButtonPress(TEXT_DIALOG)
                        Rebuild()
                    end,
                },
            },
        },
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_GAMEPAD_SELECT_OPTION,
                callback = function(dialog)
                    local data = dialog.entryList:GetTargetData()
                    if data and data.callback then data.callback(dialog) end
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
                callback = function() ZO_Dialogs_ReleaseDialogOnButtonPress(TEXT_DIALOG) end,
            },
        },
    })
end

-------------------------------------------------------------------------------
-- Menu entries
-- Row: { text, help, header, enabled, action, actionText, alt, altText }
--   action is the primary button (A / Cross), alt the secondary (X / Square)
-------------------------------------------------------------------------------

local function OnOff(value) return value and "|c55FF55On|r" or "|cAAAAAAOff|r" end

local function Toggle(name, help, get, set, enabled)
    return {
        text = name .. ": " .. OnOff(get()),
        help = help,
        enabled = enabled,
        actionText = get() and "Turn off" or "Turn on",
        action = function() set(not get()) end,
    }
end

local function Setting(key, name, help, enabled)
    return Toggle(name, help, function() return Addon.sv[key] end, function(value) Addon.sv[key] = value end, enabled)
end

local function Number(key, name, help, min, max, enabled)
    local function Change(delta)
        Addon.sv[key] = math.max(min, math.min(max, Addon.sv[key] + delta))
    end
    return {
        text = string.format("%s: |cFFFFFF%d|r", name, Addon.sv[key]),
        help = string.format("%s\n\nFrom %d to %d.", help, min, max),
        enabled = enabled,
        actionText = "Increase",
        action = function() Change(1) end,
        altText = "Decrease",
        alt = function() Change(-1) end,
    }
end

local function Button(name, help, action, enabled)
    return { text = name, help = help, action = action, enabled = enabled }
end

local function Test(key, name, help, enabled)
    return Button("Test: " .. name, help .. "\n\nResults are printed in chat.", function() Addon.RunTest(key) end, enabled)
end

local function WithHeader(header, row)
    row.header = header
    return row
end

local function BuildRows()
    local sv = Addon.sv
    local on = sv.enabled
    return {
        Toggle("Automatic reload", "Reload the UI after UI errors, or when the chat can't open or the UI disappears.",
            function() return sv.enabled end, Addon.SetEnabled, true),
        Setting("waitForCombat", "Wait until combat ends",
            "Hold the reload while you are in combat. When off, the UI reloads even in the middle of a fight.", on),
        Number("countdown", "Countdown seconds",
            "Time before the UI reloads. A broken chat or missing UI always reloads immediately.", 1, 15, on),

        WithHeader("What causes a reload", Setting("anyError", "Every UI error",
            "Reload after any UI error, except out-of-memory warnings and errors from ignored addons. When off, only serious problems cause a reload.", on)),
        Setting("blockedEnabled", "Blocked game functions",
            "React to 'private function ... from insecure code' errors, which can stop game functions from working. Broken chat and missing UI always count.", on),
        Setting("floodEnabled", "Repeating errors", "Treat an otherwise harmless error as critical when it keeps repeating.", on),
        Number("floodCount", "Repeats within 10 seconds",
            "How often the same error must occur within 10 seconds to count as critical.", 3, 50, on and sv.floodEnabled),
        {
            text = "Ignored addons",
            help = "Errors from these addons only cause a reload if the chat or UI is really broken, and they are never disabled.\n\nNow ignored: "
                .. (sv.ignored ~= "" and sv.ignored or "none"),
            actionText = "Edit",
            action = function()
                typedText = sv.ignored
                ZO_Dialogs_ShowGamepadDialog(TEXT_DIALOG)
            end,
        },

        WithHeader("Reload loop protection", Number("maxReloads", "Reloads in 10 minutes",
            "After this many automatic reloads, no more happen until some of them are over 10 minutes old.", 1, 10, on)),
        Setting("disableCulprit", "Disable looping addons",
            "When the same error comes back after a reload, disable the addon that seems to cause it, reload once more and tell you. Libraries are never disabled.", on),
        Button("Re-enable addons", "Turn every addon that was disabled because of an error loop back on and reload the UI.",
            Addon.RestoreAddOns, #sv.disabledAddOns > 0),

        WithHeader("Testing", Toggle("Dry run", "Show the countdown but don't reload. Turns itself off at the next reload or login.",
            Addon.IsDryRun, Addon.SetDryRun, true)),
        Test("minor", "Ordinary error", "Expected with 'Every UI error' on: countdown, then reload. Otherwise the error window only.", on),
        Test("memory", "Out of memory", "Expected: the error window only, NO reload.", on),
        Test("actionbar", "Action bar error", "Expected: the error window only, NO reload.", on),
        Test("chat", "Broken chat", "Expected: immediate reload.", on),
        Test("ui", "Missing UI", "Expected: reload after about 3 seconds, without a countdown.", on),
        Test("private", "Blocked function", "Expected: countdown, then reload.", on and sv.blockedEnabled),
        Test("flood", "Repeating error", "Needs 'Repeating errors'. Expected: countdown within a few seconds, then reload.", on and sv.floodEnabled),
        Test("loop", "Reload loop", "Expected: ONE reload, then a 'not reloading' message in chat.", on),
        Test("disable", "Disable an addon",
            "Needs 'Disable looping addons'. Expected: a reload, then a second reload that disables 'Critical Reload - Test Addon'.", on and sv.disableCulprit),

        WithHeader("Tools", Button("Print reload log", "Print the latest automatic reloads and their errors to chat.", Addon.PrintLog, #sv.log > 0)),
        Button("Clear reload log", "Delete the reload log.", function() sv.log = {} end, #sv.log > 0),
        Button("Forget known errors", "Errors that a reload could not fix are skipped from then on. This makes them count again.",
            function() sv.knownErrors = {} end, next(sv.knownErrors or {}) ~= nil),
        Button("Reset to defaults", "Set every option back to its default.", function()
            for key, value in pairs(DEFAULTS) do sv[key] = value end
            Addon.SetDryRun(false)
        end),
    }
end

-------------------------------------------------------------------------------
-- Screen
-------------------------------------------------------------------------------

local function IsShowing()
    return screen ~= nil and SCENE_MANAGER:IsShowing(SCENE_NAME)
end

local function SelectedRow()
    local data = screen and screen:GetMainList():GetTargetData()
    return data and data.criticalReloadRow
end

local function OnSelectionChanged(row)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    if row then GAMEPAD_TOOLTIPS:LayoutSettingTooltip(GAMEPAD_LEFT_TOOLTIP, row.help, "") end
    KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.keybindStripDescriptor)
end

-- Fills the list again, so that every entry shows its current value.
function Rebuild()
    if not IsShowing() then return end
    local list = screen:GetMainList()
    local selected = list:GetSelectedIndex()

    list:Clear()
    for _, row in ipairs(BuildRows()) do
        local data = ZO_GamepadEntryData:New(row.text)
        data.criticalReloadRow = row
        data:SetEnabled(row.enabled ~= false)
        if row.header then
            data:SetHeader(row.header)
            list:AddEntryWithHeader(TEMPLATE, data)
        else
            list:AddEntry(TEMPLATE, data)
        end
    end
    list:Commit()
    if selected and selected > 0 then
        list:SetSelectedIndexWithoutAnimation(math.min(selected, list:GetNumItems()), true, false)
    end

    ZO_GamepadGenericHeader_RefreshData(screen.header, {
        titleText = Addon.GetTitle(),
        data1HeaderText = "Version",
        data1Text = Addon.VERSION,
    })
    OnSelectionChanged(SelectedRow())
end

local function RunSelected(which)
    local row = SelectedRow()
    if not row or row.enabled == false or not row[which] then return end
    -- An error here must not leave the game's menu half-updated.
    local ok, err = pcall(row[which])
    if not ok then Print(tostring(err)) end
    Rebuild()
end

local function CreateScreen()
    local Screen = ZO_Gamepad_ParametricList_Screen:Subclass()

    function Screen:Initialize(control, scene)
        ZO_Gamepad_ParametricList_Screen.Initialize(self, control, false, true, scene)
    end

    function Screen:SetupList(list)
        list:AddDataTemplate(TEMPLATE, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
        list:AddDataTemplateWithHeader(TEMPLATE, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction, nil, HEADER_TEMPLATE)
        list:SetOnSelectedDataChangedCallback(function(_, data)
            if IsShowing() then OnSelectionChanged(data and data.criticalReloadRow) end
        end)
    end

    function Screen:PerformUpdate()
        self.dirty = false
        Rebuild()
    end

    function Screen:InitializeKeybindStripDescriptors()
        self.keybindStripDescriptor = {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = function()
                    local row = SelectedRow()
                    return row and row.actionText or GetString(SI_GAMEPAD_SELECT_OPTION)
                end,
                keybind = "UI_SHORTCUT_PRIMARY",
                enabled = function()
                    local row = SelectedRow()
                    return row ~= nil and row.enabled ~= false
                end,
                callback = function() RunSelected("action") end,
            },
            {
                name = function()
                    local row = SelectedRow()
                    return row and row.altText or ""
                end,
                keybind = "UI_SHORTCUT_SECONDARY",
                visible = function()
                    local row = SelectedRow()
                    return row ~= nil and row.alt ~= nil and row.enabled ~= false
                end,
                callback = function() RunSelected("alt") end,
            },
        }
        ZO_Gamepad_AddBackNavigationKeybindDescriptors(self.keybindStripDescriptor, GAME_NAVIGATION_TYPE_BUTTON)
    end

    function Screen:OnHide()
        ZO_Gamepad_ParametricList_Screen.OnHide(self)
        GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    end

    RegisterTextDialog()

    local control = WINDOW_MANAGER:CreateControlFromVirtual("CriticalReloadGamepad", GuiRoot, "CriticalReloadGamepadTemplate")
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_OPTIONS)
    scene:AddFragment(FRAME_EMOTE_FRAGMENT_SYSTEM)
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    scene:AddFragment(ZO_FadeSceneFragment:New(control))
    return Screen:New(control, scene)
end

function Addon.ShowSettings()
    if not IsInGamepadPreferredMode() then
        Print("The settings menu needs gamepad mode. Type /critreload for the chat commands.")
        return
    end
    if not screen and not failed then
        local ok, result = pcall(CreateScreen)
        if ok then
            screen = result
        else
            failed = true
            Print("Could not create the settings menu: " .. tostring(result))
        end
    end
    -- Only ever show a complete screen: an empty scene would hide the HUD and take the controls.
    if screen and not IsShowing() then SCENE_MANAGER:Push(SCENE_NAME) end
end

-- Adds an entry to the gamepad main menu, above Options. The menu is built from
-- ZO_MENU_ENTRIES.
function Addon.AddMenuEntry()
    if type(ZO_MENU_ENTRIES) ~= "table" or not ZO_GamepadEntryData then return end

    local title = Addon.GetTitle()
    local entry = ZO_GamepadEntryData:New(title, ICON)
    entry:SetIconTintOnSelection(true)
    entry:SetIconDisabledTintOnSelection(true)
    entry.data = { name = title, icon = ICON, activatedCallback = Addon.ShowSettings }
    entry.id = "CriticalReload"

    local position = #ZO_MENU_ENTRIES + 1
    for i, existing in ipairs(ZO_MENU_ENTRIES) do
        if ZO_MENU_MAIN_ENTRIES and existing.id == ZO_MENU_MAIN_ENTRIES.OPTIONS then
            position = i
            break
        end
    end
    table.insert(ZO_MENU_ENTRIES, position, entry)
    if MAIN_MENU_GAMEPAD and MAIN_MENU_GAMEPAD.mainList then MAIN_MENU_GAMEPAD:RefreshMainList() end
end
