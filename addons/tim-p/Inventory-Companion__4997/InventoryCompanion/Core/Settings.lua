InventoryCompanion = InventoryCompanion or {}
local this = InventoryCompanion

function this.GetAutoCategoryInfoText()
    if this.AutoCategoryIntegration.NeedsRecovery() then
        return this.AutoCategoryIntegration.GetRecoveryMessage()
    end
    local _, message = this.AutoCategoryIntegration.GetStatus()
    return message
end

local function GetProfileControls()
    local names, keys = {}, {}
    local function RefreshSources()
        ZO_ClearTable(names)
        ZO_ClearTable(keys)
        for key, profile in pairs(this.GetSavedAccountProfiles()) do
            if key == "$AccountWide" or profile.itemListInitialized == true then
                keys[#keys + 1] = key
            end
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            local profile = this.GetSavedAccountProfiles()[key]
            names[#names + 1] = key == "$AccountWide" and "Account-wide"
                or profile["$LastCharacterName"] or ("Character " .. key)
        end
    end
    RefreshSources()
    local selected
    return {
        { type = "checkbox", name = "Use Character Settings",
            tooltip = "Off uses the shared account profile. On resumes your character profile, or copies account settings on first use.",
            getFunc = function() return this.character.useCharacterItemList end,
            setFunc = function(value)
                this.SetUseCharacterItemList(value)
                RefreshSources()
                InventoryCompanion_ProfileCopySource:UpdateChoices(names, keys)
                this.RefreshProfileSettings()
            end },
        { type = "description",
            text = "You can copy all the settings from another profile, replacing your current settings." },
        { type = "dropdown", name = "Copy From", choices = names, choicesValues = keys,
            reference = "InventoryCompanion_ProfileCopySource",
            getFunc = function() return selected end,
            setFunc = function(value) selected = value end },
        { type = "button", name = "Copy Full Profile", disabled = function() return selected == nil end,
            func = function()
                local destination = this.GetSettingsProfile()
                local source = this.GetSavedAccountProfiles()[selected]
                if source == nil then
                    this.Utils.UserError("The selected source profile is no longer available.", "Profile Copy")
                    return
                end
                if source.trackedRules == destination.trackedRules then
                    this.Utils.UserError("Choose a different source profile.", "Profile Copy")
                    return
                end
                ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_PROFILE_COPY",
                    { source = selected, destination = destination })
            end, width = "full" },
    }
end

local function CreatePanelNavigation(control)
    local entries = {
        { "Tracking", function() this.OpenEditItemsPanel() end },
        { "Summary", function() this.OpenCurrenciesPanel() end },
        { "Groups", function() this.OpenEditGroupsPanel() end },
        { "AutoCategory", function() this.OpenAutoCategoryPanel() end },
    }
    local width = (control:GetWidth() - 24) / 4
    control.panelButtons = {}
    for index, entry in ipairs(entries) do
        local button = WINDOW_MANAGER:CreateControlFromVirtual(nil, control, "ZO_DefaultButton")
        button:SetText(entry[1])
        button:SetDimensions(width, 28)
        button:SetAnchor(TOPLEFT, control, TOPLEFT, (index - 1) * (width + 8), 0)
        button:SetHandler("OnClicked", entry[2])
        control.panelButtons[index] = button
    end
    control.panelButtons[4]:SetEnabled(this.AutoCategoryIntegration.IsPanelAvailable())
end

local fcoActions = {
    Enable = { "Enable", "Enable marker-linked matching without creating groups. Requires FCO ItemSaver to be ready." },
    Suspend = { "Suspend", "Suspend matching while preserving configuration. Does not require FCO ItemSaver to be available." },
    Resume = { "Resume", "Resume matching. Requires FCO ItemSaver to be ready." },
    TurnOff = { "Turn Off", "Delete FCO-dependent custom groups and reset affected built-in groups in all profiles." },
}

local function RefreshFCOActions(control)
    local state = this.accountWide.fcoIntegrationState
    assert(state == "off" or state == "enabled" or state == "suspended", "Invalid FCO integration state")
    local reason = state ~= "enabled" and this.FCOItemSaver.GetReadinessReason() or nil
    local actions = {}
    if state == "off" and not reason then actions[#actions + 1] = "Enable" end
    if state == "enabled" then actions[#actions + 1] = "Suspend" end
    if state == "suspended" and not reason then actions[#actions + 1] = "Resume" end
    if state ~= "off" then actions[#actions + 1] = "TurnOff" end

    local width = (control:GetWidth() - 8) / 2
    for index, button in ipairs(control.fcoButtons) do
        local action = actions[index]
        button:ClearAnchors()
        button:SetDimensions(width, 28)
        button:SetAnchor(TOPLEFT, control, TOPLEFT, (index - 1) * (width + 8), 0)
        button:SetHidden(action == nil)
        button:SetText(action and fcoActions[action][1] or "")
        button.data.tooltipText = action and fcoActions[action][2] or nil
        button:SetHandler("OnClicked", action and function()
            local dialogAction = action == "TurnOff" and "TURN_OFF" or string.upper(action)
            ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_FCO_" .. dialogAction)
        end or nil)
    end
    control.fcoReason:SetText(reason or "")
    control.fcoReason:SetHidden(reason == nil)
end

local function CreateFCOActions(control)
    control.fcoButtons = {}
    for index = 1, 2 do
        local button = WINDOW_MANAGER:CreateControlFromVirtual(nil, control, "ZO_DefaultButton")
        button.data = {}
        button:SetHandler("OnMouseEnter", ZO_Options_OnMouseEnter)
        button:SetHandler("OnMouseExit", ZO_Options_OnMouseExit)
        control.fcoButtons[index] = button
    end
    control.fcoReason = WINDOW_MANAGER:CreateControl(nil, control, CT_LABEL)
    control.fcoReason:SetFont("ZoFontGameSmall")
    control.fcoReason:SetDimensions(control:GetWidth(), 36)
    control.fcoReason:SetAnchor(TOPLEFT, control, TOPLEFT, 0, 32)
    RefreshFCOActions(control)
end

local function RegisterTTCDialogs()
    local dialogs = {
        Enable = { "Enable TTC Integration", "Enable TTC price filters?", "Enable" },
        Suspend = { "Suspend TTC Integration", "Suspend TTC matching while keeping groups and settings?", "Suspend" },
        Resume = { "Resume TTC Integration", "Resume TTC matching?", "Resume" },
        TurnOff = { "Turn Off TTC Integration",
            "Delete TTC-dependent custom groups from all saved profiles and reset affected built-in groups? "
                .. "External backup files are not changed. Suspend instead to keep these groups.", "TurnOff" },
    }
    for action, dialog in pairs(dialogs) do
        local selected = dialog
        ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_TTC_" .. string.upper(action), {
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = selected[1] },
            mainText = { text = selected[2] },
            buttons = {
                { text = "Yes", callback = function()
                    this.TamrielTradeCentre[selected[3]]()
                    this.RefreshProfileSettings()
                end },
                { text = "No" },
            },
        })
    end
end

local function RegisterProfileCopyDialog()
    ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_PROFILE_COPY", {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Replace Full Profile" },
        mainText = { text = function(dialog)
            return "Replace the "
                .. (this.character.useCharacterItemList and "current character" or "shared account")
                .. " profile with " .. dialog.data.source
                .. "?\nAll destination settings, items and groups will be replaced. This cannot be undone."
        end },
        buttons = {
            { text = "Replace", callback = function(dialog)
                assert(dialog.data.destination == this.GetSettingsProfile(), "Profile copy destination changed")
                if this.CopyProfile(dialog.data.source) then
                    this.RefreshProfileSettings()
                    this.Utils.UserMessage("Full profile replaced.", "Profile Copy")
                else
                    this.Utils.UserError("Source profile is unavailable or invalid.", "Profile Copy")
                end
            end },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

local function RegisterFCOTestGroupDialogs()
    ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_ADD_FCO_TEST_GROUPS", {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Add FCO Test Groups" },
        mainText = { text = "This will add the Deconstruct, Sell to vendor and Sell at guild store test FCO groups to the current profile. They will be non-hidden, shown in the tracker for the backpack only, grouped, with notifications off, and included at the top of AutoCategory Priority and Display in every container. Existing group edits will be preserved. AutoCategory will not be enabled globally. Continue?" },
        buttons = {
            { text = "Yes", callback = function()
                this.FCOItemSaver.AddTestGroups()
                this.RefreshProfileSettings()
            end },
            { text = "No" },
        },
    })
    ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_ADD_FCO_OVERLAP_GROUPS", {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Add Overlapping FCO Test Groups" },
        mainText = { text = "This adds real custom groups for each enabled FCO marker, plus mixed name/marker, multiple-marker and negative-marker tests where the required markers are available. Existing groups and edits are preserved. Continue?" },
        buttons = {
            { text = "Yes", callback = function()
                this.FCOItemSaver.AddOverlappingTestGroups()
                this.RefreshProfileSettings()
            end },
            { text = "No" },
        },
    })
    ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_FCO_TURN_OFF", {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Turn Off FCO Integration" },
        mainText = { text = "This turns off FCO ItemSaver integration. Custom groups containing FCO marker matches will be deleted from all profiles. Affected built-in groups will be restored to their defaults, including display and participation settings; their AutoCategory positions will be kept. Re-enabling requires rebuilding deleted groups.\n\nYou could suspend the integration instead, which marks the groups inactive without deleting them. Do you want to proceed?" },
        buttons = {
            { text = "Yes, delete my groups", callback = function()
                this.FCOItemSaver.TurnOff()
                this.RefreshProfileSettings()
            end },
            { text = "No" },
        },
    })
    for action, dialog in pairs({
        Enable = { "Enable FCO Integration", "This will turn on FCO ItemSaver integration. Once this is on, you will be able to add marker conditions to your groups. You can then:\n\n- Show them in the item tracker\n- Have them notified in chat or on the HUD\n- Organise your inventory using your FCO markers (if you also use AutoCategory)", "Enable" },
        Suspend = { "Suspend FCO Integration", "Suspend FCO ItemSaver matching while preserving all profile groups and AutoCategory settings?", "Suspend" },
        Resume = { "Resume FCO Integration", "Resume FCO ItemSaver matching? FCO ItemSaver must be loaded and ready.", "Resume" },
    }) do
        local actionDialog = dialog
        ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_FCO_" .. string.upper(action), {
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = actionDialog[1] },
            mainText = { text = actionDialog[2] },
            buttons = {
                { text = "Yes", callback = function()
                    this.FCOItemSaver[actionDialog[3]]()
                    this.RefreshProfileSettings()
                end },
                { text = "No" },
            },
        })
    end
    ZO_Dialogs_RegisterCustomDialog("InventoryCompanion_CONFIRM_CLEAR_DIAGNOSTICS", {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Clear Diagnostic Log" },
        mainText = { text = "Clear all saved diagnostic events, samples, test reports, release-suite result, session history, and protected tracker evidence? Archive any evidence you need first. This cannot be undone." },
        buttons = {
            { text = "Clear", callback = function()
                this.DiagnosticLog.Clear()
            end },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

local function RefreshProgressBarSettings()
    this.RefreshResourceProgressBars()
    this.UpdateEventRegistry()
    if type(LibAddonMenu2.RefreshAddonPanel) == "function" then
        LibAddonMenu2:RefreshAddonPanel("InventoryCompanionPanel")
    end
end

local function MakeProgressBarColorPicker(name, getColor, setColor, defaultColor)
    return {
        type = "colorpicker",
        name = name,
        getFunc = function()
            local color = getColor()
            return color.r, color.g, color.b, color.a
        end,
        setFunc = function(r, g, b, a)
            setColor({ r = r, g = g, b = b, a = a })
            RefreshProgressBarSettings()
        end,
        default = defaultColor,
    }
end

local function GetStandaloneProgressBarControls()
    local controls = {}
    for _, resource in ipairs(this.GetProgressBarResources()) do
        local resourceKey = resource.key
        local settings = this.GetProgressBarSettings(resourceKey)
        table.insert(controls, {
            type = "checkbox",
            name = "Show " .. resource.name .. " Bar",
            tooltip = "Show this resource in its own movable progress bar. This is independent of the Summary Panel.",
            getFunc = function()
                return this.GetProgressBarSettings(resourceKey).showBar
            end,
            setFunc = function(value)
                this.SetProgressBarSetting(resourceKey, "showBar", value)
                RefreshProgressBarSettings()
            end,
            default = settings.showBar,
        })

        table.insert(controls, {
            type = "submenu",
            name = resource.name .. " Bar Advanced Settings",
            controls = {
                {
                    type = "slider",
                    name = "Warning Threshold (%)",
                    min = 0,
                    max = 100,
                    step = 1,
                    getFunc = function()
                        return this.GetProgressBarSettings(resourceKey).warningThreshold * 100
                    end,
                    setFunc = function(value)
                        this.SetProgressBarSetting(resourceKey, "warningThreshold", value / 100)
                        RefreshProgressBarSettings()
                    end,
                    default = settings.warningThreshold * 100,
                },
                {
                    type = "slider",
                    name = "Danger Threshold (%)",
                    min = 0,
                    max = 100,
                    step = 1,
                    getFunc = function()
                        return this.GetProgressBarSettings(resourceKey).dangerThreshold * 100
                    end,
                    setFunc = function(value)
                        this.SetProgressBarSetting(resourceKey, "dangerThreshold", value / 100)
                        RefreshProgressBarSettings()
                    end,
                    default = settings.dangerThreshold * 100,
                },
                MakeProgressBarColorPicker(
                    "Normal Bar Color",
                    function() return this.GetProgressBarNormalColor(resourceKey) end,
                    function(color) this.SetProgressBarSetting(resourceKey, "normalColor", color) end,
                    this.GetProgressBarNormalColor(resourceKey)
                ),
            },
        })
    end

    table.insert(controls, {
        type = "header",
        name = "Shared Alert Colors",
    })
    table.insert(controls, MakeProgressBarColorPicker(
        "Warning Color",
        function() return this.GetProgressBarAlertColor("warning") end,
        function(color) this.SetProgressBarAlertColor("warning", color) end,
        { r = 0.95, g = 0.55, b = 0.08, a = 1 }
    ))
    table.insert(controls, MakeProgressBarColorPicker(
        "Danger Color",
        function() return this.GetProgressBarAlertColor("danger") end,
        function(color) this.SetProgressBarAlertColor("danger", color) end,
        { r = 0.85, g = 0.18, b = 0.18, a = 1 }
    ))
    return controls
end

function this.CreateSettingsPanel()
    RegisterProfileCopyDialog()
    RegisterTTCDialogs()
    RegisterFCOTestGroupDialogs()
    local LAM = LibAddonMenu2
    local panelName = this.Utils.DisplayName()

    local panelData = {
        type = "panel",
        name = panelName,
        displayName = panelName,
        author = this.Author,
        version = tostring(this.Version),
        registerForRefresh = true,
        registerForDefaults = true,
    }

    local settingsPanel = LAM:RegisterAddonPanel("InventoryCompanionPanel", panelData)
    this.OpenSettingsPanel = function()
        LAM:OpenToPanel(settingsPanel)
    end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if panel == settingsPanel then
            this.state.isCurrencySettingsOpen = true
            this.PanelLayout.UpdateContext()
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
        if panel == settingsPanel then
            this.state.isCurrencySettingsOpen = false
            this.PanelLayout.UpdateContext()
        end
    end)
    this.RefreshSettingsPanel = function()
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", settingsPanel)
    end
    this.RefreshAutoCategoryUI = function()
        this.RefreshSettingsPanel()
        this.RefreshCurrenciesEditor()
        if this.RefreshAutoCategoryEditor then this.RefreshAutoCategoryEditor() end
        if this.RefreshTrackedItemsEditor then this.RefreshTrackedItemsEditor() end
        if this.RefreshGroupsEditor then this.RefreshGroupsEditor() end
    end

    local optionsData = {
        {
            type = "header",
            name = "Account-wide Settings",
        },
        {
            type = "checkbox",
            name = "Hide All Panels",
            tooltip = "Hide the item tracker, Summary Panel, and standalone progress bars without changing their individual settings.",
            getFunc = function() return this.accountWide.hideAllPanels end,
            setFunc = this.SetAllPanelsHidden,
            default = false,
        },
        {
            type = "slider",
            name = "Item Transfer Delay (ms)",
            tooltip = "Delay between item transfers. Lower values speed up transfers, but setting it too low may cause ESO to disconnect you.",
            min = 1,
            max = 2000,
            step = 10,
            getFunc = function() return this.accountWide.bankItemDelay end,
            setFunc = function(v) this.accountWide.bankItemDelay = v end,
            default = this.defaultsAccount.bankItemDelay,
        },
        {
            type = "checkbox",
            name = "Enable Partial Guild Bank Withdrawals",
            tooltip = "Guild banks are a bit different. To withdraw just one item, you actually have to withdraw the stack, split it and put the rest back. InventoryCompanion will do that for you but you may not want it to.",
            getFunc = function() return this.accountWide.guildBankPartialWithdrawEnabled end,
            setFunc = function(value) this.accountWide.guildBankPartialWithdrawEnabled = value end,
            default = this.defaultsAccount.guildBankPartialWithdrawEnabled,
        },
        {
            type = "checkbox",
            name = "Auto-Merge Chest Stacks",
            tooltip = "Automatically merge matching backpack items onto existing stacks when opening house storage chests.",
            getFunc = function() return this.accountWide.autoMergeChests end,
            setFunc = function(v) 
                this.accountWide.autoMergeChests = v 
                this.UpdateEventRegistry()
            end,
            default = this.defaultsAccount.autoMergeChests,
        },
        {
            type = "header",
            name = "Manage",
        },
        {
            type = "custom",
            reference = "InventoryCompanion_PanelNavigation",
            minHeight = 32,
            maxHeight = 32,
            createFunc = CreatePanelNavigation,
            refreshFunc = function(control)
                control.panelButtons[4]:SetEnabled(this.AutoCategoryIntegration.IsPanelAvailable())
            end,
        },
        {
            type = "header",
            name = "Panels",
        },
        {
            type = "submenu",
            name = "Item Tracker Panel",
            tooltip = "Configure the movable tracked items HUD window.",
            controls = {
                {
                    type = "checkbox",
                    name = "Show Tracked Items Panel",
                    tooltip = "Master switch to show or hide the Item Tracker window.",
                    getFunc = function() return this.GetPanelSettings("Tracker").showTrackedItemsPanel ~= false end,
                    setFunc = this.SetItemTrackerPanelVisible,
                    default = this.defaultsAccount.PanelSettings.Tracker.showTrackedItemsPanel,
                },
                {
                    type = "slider",
                    name = "Tracker Group Threshold",
                    tooltip = "Minimum number of visible items required before group headers are rendered. Below this, items render as a flat, alphabetized list.",
                    min = 1,
                    max = 30,
                    step = 1,
                    getFunc = function() return this.GetPanelSettings("Tracker").trackerGroupThreshold or 8 end,
                    setFunc = function(v) 
                        this.GetPanelSettings("Tracker").trackerGroupThreshold = v
                        if this.RefreshItemTrackerPanel then this.RefreshItemTrackerPanel() end
                    end,
                    default = this.defaultsAccount.PanelSettings.Tracker.trackerGroupThreshold,
                },
                {
                    type = "slider",
                    name = "Tracker Title Size",
                    tooltip = "Set the regular-weight tracker title font size. The edit icon scales to match; item rows are unchanged.",
                    min = 16,
                    max = 28,
                    step = 1,
                    getFunc = function() return this.GetPanelSettings("Tracker").trackerTitleSize end,
                    setFunc = function(value)
                        this.GetPanelSettings("Tracker").trackerTitleSize = value
                        this.RefreshItemTrackerPanel()
                    end,
                    default = this.defaultsAccount.PanelSettings.Tracker.trackerTitleSize,
                },
                {
                    type = "slider",
                    name = "Maximum Visible Rows",
                    tooltip = "Limit the tracker item area. Wrapped lines use additional rows. When needed, names become single-line, categories collapse, and remaining overflow scrolls. The title is not counted.",
                    min = 5,
                    max = 50,
                    step = 1,
                    getFunc = function() return this.GetPanelSettings("Tracker").trackerMaxRows end,
                    setFunc = function(value)
                        this.GetPanelSettings("Tracker").trackerMaxRows = value
                        this.RefreshItemTrackerPanel("settings")
                    end,
                    default = this.defaultsAccount.PanelSettings.Tracker.trackerMaxRows,
                },
				{
                    type = "checkbox",
                    name = "Multiline Item Names",
                    tooltip = "If enabled, long item names will wrap onto multiple lines instead of truncating with ellipses.",
                    getFunc = function() return this.GetPanelSettings("Tracker").wrapTrackedItemNames == true end,
                    setFunc = function(v) 
                        this.GetPanelSettings("Tracker").wrapTrackedItemNames = v
                        if this.RefreshItemTrackerPanel then this.RefreshItemTrackerPanel() end
                    end,
                    default = this.defaultsAccount.PanelSettings.Tracker.wrapTrackedItemNames,
                },
				{
                    type = "checkbox",
                    name = "Show Empty Tracked Items",
                    tooltip = "If enabled, tracked items with a count of 0 will still be shown.",
                    getFunc = function() return this.GetPanelSettings("Tracker").showEmptyTrackedItems ~= false end,
                    setFunc = function(v) 
                        this.GetPanelSettings("Tracker").showEmptyTrackedItems = v
                        if this.RefreshItemTrackerPanel then this.RefreshItemTrackerPanel() end
                    end,
                    default = this.defaultsAccount.PanelSettings.Tracker.showEmptyTrackedItems,
                },
            },
        },
        {
            type = "submenu",
            name = "Summary Panel",
            tooltip = "Choose which currencies, capacity indicators and groups appear in the Summary Panel.",
            controls = this.GetCurrencyPanelSettingsControls(),
        },
        {
            type = "submenu",
            name = "Standalone Progress Bars",
            tooltip = "Choose which capped resources have independent movable progress bars.",
            controls = GetStandaloneProgressBarControls(),
        },
        {
            type = "header",
            name = "Integrations",
        },
        {
            type = "description",
            text = "You can extend the capabilities of IC by linking it to these other addons.",
        },
        {
            type = "submenu",
            name = "AutoCategory",
            controls = {
                { type = "description",
                    text = "You can manage your AutoCategory category and priority orders in IC's easy-to-use interface."
                        .. " You can also include your IC groups as AutoCategory categories to apply them to your"
                        .. " backpack, bank and other inventory areas." },
                { type = "description", text = this.GetAutoCategoryInfoText },
                { type = "checkbox", name = "Enable",
                    tooltip = "Enable integration for the whole account. Category orders and inclusion follow the selected settings profile.",
                    getFunc = function() return this.GetAutoCategoryState().configuredEnabled end,
                    setFunc = function(enabled)
                        this.SetAutoCategoryIntegrationEnabled(enabled)
                        this.RefreshAutoCategoryUI()
                    end,
                    disabled = function() return not this.AutoCategoryIntegration.IsAvailable() end },
                { type = "button", name = "Settings",
                    func = function() this.OpenAutoCategoryPanel() end,
                    disabled = function() return not this.AutoCategoryIntegration.IsPanelAvailable() end,
                    width = "half" },
            },
        },
    }

    table.insert(optionsData, 4, { type = "header", name = "Profile Settings" })
    local profileControls = GetProfileControls()
    for index = #profileControls, 1, -1 do table.insert(optionsData, 5, profileControls[index]) end
    for _, integration in ipairs({ "TTC", "FCO ItemSaver" }) do
        local controls = {
            { type = "description", text = "Planned future development; not yet implemented." },
            { type = "checkbox", name = "Enable " .. integration, getFunc = function() return false end,
                setFunc = function() error("Planned integration controls are disabled") end,
                disabled = true },
        }
        if integration == "FCO ItemSaver" then
            controls = {
                { type = "description", text = "FCO ItemSaver integration controls. Add and edit marker rules in Manage Groups." },
                { type = "custom", reference = "InventoryCompanion_FCOActions",
                    minHeight = 68, maxHeight = 68,
                    createFunc = CreateFCOActions, refreshFunc = RefreshFCOActions },
            }
        else
            controls = {
                { type = "description", text = "TTC values use the price of the quantity currently in each slot, capped at the item's maximum stack size." },
            }
            for _, action in ipairs({ "Enable", "Suspend", "Resume", "TurnOff" }) do
                local selected = action
                controls[#controls + 1] = {
                    type = "button", name = selected == "TurnOff" and "Turn Off" or selected,
                    func = function() ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_TTC_" .. string.upper(selected)) end,
                    disabled = function()
                        local state = this.accountWide.ttcIntegration.state
                        if selected == "Enable" then return state ~= "off" or not this.TamrielTradeCentre.IsReady() end
                        if selected == "Suspend" then return state ~= "enabled" end
                        if selected == "Resume" then return state ~= "suspended" or not this.TamrielTradeCentre.IsReady() end
                        return state == "off"
                    end,
                    width = "half",
                }
            end
            controls[#controls + 1] = { type = "description",
                text = function() return this.TamrielTradeCentre.GetReadinessReason() or "" end }
            controls[#controls + 1] = {
                type = "dropdown", name = "TTC price",
                choices = { "Prefer Suggested", "Prefer Suggested (Upper)", "Minimum", "Maximum", "Average", "Sale Average" },
                choicesValues = { "suggested", "suggestedUpper", "minimum", "maximum", "average", "saleAverage" },
                getFunc = function() return this.accountWide.ttcIntegration.priceChoice end,
                setFunc = this.TamrielTradeCentre.SetPriceChoice,
                default = "suggested",
            }
            for _, threshold in ipairs({
                { "trashMaximum", "Trash maximum (gold per slot)" },
                { "treasureMinimum", "Valuable minimum (gold per slot)" },
                { "jackpotMinimum", "Jackpot minimum (gold per slot)" },
            }) do
                local key, label = threshold[1], threshold[2]
                controls[#controls + 1] = {
                    type = "editbox", name = label,
                    getFunc = function() return tostring(this.accountWide.ttcIntegration[key]) end,
                    setFunc = function(value)
                        if not this.TamrielTradeCentre.SetThreshold(key, tonumber(value)) then
                            this.Utils.UserWarning("Invalid TTC threshold; the previous value was retained.")
                        end
                        this.RefreshSettingsPanel()
                    end,
                }
            end
        end
        optionsData[#optionsData + 1] = { type = "submenu", name = integration, disabled = false, controls = controls }
    end
    optionsData[#optionsData + 1] = { type = "submenu", name = "Debugging", controls = {
        { type = "checkbox", name = "Enable Diagnostic Logging",
            tooltip = "Save bounded diagnostic events, performance samples, and test reports in SavedVariables.",
            getFunc = function() return this.accountWide.diagnosticLoggingEnabled end,
            setFunc = function(value) this.DiagnosticLog.SetEnabled(value) end },
        { type = "button", name = "Clear Diagnostic Log",
            func = function() ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_CLEAR_DIAGNOSTICS") end,
            width = "full" },
        { type = "button", name = "Add test FCO groups",
            tooltip = "Add three visible backpack-only test groups and place them first in this profile's AutoCategory lists. No change occurs until you confirm.",
            func = function()
                ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_ADD_FCO_TEST_GROUPS")
            end,
            disabled = function()
                return this.accountWide.fcoIntegrationState ~= "enabled" or not this.FCOItemSaver.IsReady()
            end,
            width = "full" },
        { type = "button", name = "Add overlapping FCO test groups",
            tooltip = "Add groups for enabled markers and mixed, multiple and negative conditions. No change occurs until you confirm.",
            func = function()
                ZO_Dialogs_ShowDialog("InventoryCompanion_CONFIRM_ADD_FCO_OVERLAP_GROUPS")
            end,
            disabled = function()
                return this.accountWide.fcoIntegrationState ~= "enabled" or not this.FCOItemSaver.IsReady()
            end,
            width = "full" },
        { type = "checkbox", name = "Enable Debug Mode",
            tooltip = "Output verbose debug logs to the chat window.",
            getFunc = function() return this.accountWide.debugEnabled end,
            setFunc = function(value) this.accountWide.debugEnabled = value end,
            default = this.defaultsAccount.debugEnabled },
        { type = "slider", name = "AutoCategory Editor Slow-Action Limit (ms)",
            tooltip = "With Debug Mode on, AutoCategory editor actions that take longer than this print a timing report to chat.",
            min = 50, max = 5000, step = 50,
            getFunc = function() return this.accountWide.autoCategoryTimingThresholdMs end,
            setFunc = function(value) this.accountWide.autoCategoryTimingThresholdMs = value end,
            disabled = function() return not this.accountWide.debugEnabled end,
            default = this.defaultsAccount.autoCategoryTimingThresholdMs },
    } }
    LAM:RegisterOptionControls("InventoryCompanionPanel", optionsData)
end
