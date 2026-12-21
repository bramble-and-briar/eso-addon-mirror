-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- Settings.lua: LibAddonMenu-2.0 configuration panel.

local DT = DailyTracker

local Settings = {}
DT.Settings = Settings

function Settings.Initialize()
    if not DT.DataStore.GetSettings() then return end
    local LAM = LibAddonMenu2
    local defaults = DT.DataStore.DEFAULT_SETTINGS

    local function GetSettings()
        return DT.DataStore.settings
    end

    local function RefreshSettingsPanel()
        if Settings.panel and CALLBACK_MANAGER then
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", Settings.panel)
        end
    end

    local function BuildHiddenEntryChoices(getter, settingsKey)
        local entries = getter and getter() or {}
        local choices, values, seen = {}, {}, {}
        for _, e in ipairs(entries) do
            seen[e.id] = true
            table.insert(choices, e.label or e.id)
            table.insert(values, e.id)
        end
        if settingsKey then
            local s = GetSettings()
            for id, isHid in pairs((s and s[settingsKey]) or {}) do
                if isHid and not seen[id] then
                    table.insert(choices, tostring(id))
                    table.insert(values, id)
                end
            end
        end
        return choices, values
    end

    local function BuildHiddenColumnChoices(getter, settingsKey)
        local cols = getter and getter(true) or {}
        local choices, values, seen = {}, {}, {}
        for _, col in ipairs(cols) do
            if col.isHidden then
                seen[col.colId] = true
                table.insert(choices, col.name or col.colId)
                table.insert(values, col.colId)
            end
        end
        local s = GetSettings()
        for colId, isHid in pairs((s and s[settingsKey]) or {}) do
            if isHid and not seen[colId] then
                table.insert(choices, tostring(colId))
                table.insert(values, colId)
            end
        end
        return choices, values
    end

    local function BuildHiddenCharColChoices()
        local entries = DT.DataStore.GetHiddenCharCols and DT.DataStore.GetHiddenCharCols() or {}
        local choices, values = {}, {}
        for _, e in ipairs(entries) do
            local shortAcct = (e.account or ""):gsub("^@", "")
            table.insert(choices, string.format("%s (%s - %s)", e.name or e.charId, shortAcct, e.server or ""))
            table.insert(values, e.key)
        end
        return choices, values
    end

    local hiddenCategories = {
        {
            settingsKey = "hiddenTabs",
            refName = "DailyTrackerHiddenTabDropdown",
            dropdownName = "Hidden Tabs",
            dropdownTooltip = "Select a hidden tab to restore individually.",
            unhideOneName = "Unhide Selected Tab",
            unhideOneTooltip = "Restore the selected hidden tab.",
            unhideAllName = "Unhide All Hidden Tabs",
            unhideAllTooltip = "Restore any tabs you hid via the right-click tab menu.",
            unhideAllMsg = "All hidden tabs restored.",
            buildChoices = function() return BuildHiddenEntryChoices(DT.DataStore.GetHiddenTabs, "hiddenTabs") end,
            unhideOne = function(id) DT.DataStore.SetTabHidden(id, false) end,
            unhideAll = function() DT.DataStore.UnhideAllTabs() end,
            selected = "",
        },
        {
            settingsKey = "hiddenRows",
            refName = "DailyTrackerHiddenRowDropdown",
            dropdownName = "Hidden Rows",
            dropdownTooltip = "Select a hidden row to restore individually.",
            unhideOneName = "Unhide Selected Row",
            unhideOneTooltip = "Restore the selected hidden row.",
            unhideAllName = "Unhide All Hidden Rows",
            unhideAllTooltip = "Restore any rows you hid via the right-click row header menu.",
            unhideAllMsg = "All hidden rows restored.",
            buildChoices = function() return BuildHiddenEntryChoices(DT.DataStore.GetHiddenRowEntries) end,
            unhideOne = function(id) DT.DataStore.SetRowHidden(id, false) end,
            unhideAll = function() DT.DataStore.UnhideAllRows() end,
            selected = "",
        },
        {
            settingsKey = "hiddenTodoRows",
            refName = "DailyTrackerSettings_HiddenTodoRowsDropdown",
            dropdownName = "Hidden TO DO Rows",
            dropdownTooltip = "Select a row hidden from the TO DO section to restore individually.",
            unhideOneName = "Unhide Selected TO DO Row",
            unhideOneTooltip = "Restore the selected row to the TO DO section.",
            unhideAllName = "Unhide All Hidden TO DO Rows",
            unhideAllTooltip = "Restore any rows you hid from the TO DO section via the right-click menu.",
            unhideAllMsg = "All hidden TO DO rows restored.",
            buildChoices = function() return BuildHiddenEntryChoices(DT.DataStore.GetHiddenTodoRows) end,
            unhideOne = function(id) DT.DataStore.SetTodoRowHidden(id, false) end,
            unhideAll = function() DT.DataStore.UnhideAllTodoRows() end,
            selected = "",
        },
        {
            settingsKey = "hiddenCharCols",
            refName = "DailyTrackerHiddenCharColDropdown",
            dropdownName = "Hidden Character Columns",
            dropdownTooltip = "Select a hidden character column to restore individually.",
            unhideOneName = "Unhide Selected Character Column",
            unhideOneTooltip = "Restore the selected character column.",
            unhideAllName = "Unhide All Character Columns",
            unhideAllTooltip = "Restore all character columns you hid across account tabs.",
            unhideAllMsg = "All hidden character columns restored.",
            buildChoices = BuildHiddenCharColChoices,
            unhideOne = function(id) DT.DataStore.SetCharColHiddenByKey(id, false) end,
            unhideAll = function() DT.DataStore.UnhideAllCharCols() end,
            selected = "",
        },
        {
            settingsKey = "hiddenSetStationCols",
            refName = "DailyTrackerHiddenSetStationColDropdown",
            dropdownName = "Hidden Set Station Columns",
            dropdownTooltip = "Select a hidden Set Station column to restore individually.",
            unhideOneName = "Unhide Selected Set Station Column",
            unhideOneTooltip = "Restore the selected Set Station column.",
            unhideAllName = "Unhide All Set Station Columns",
            unhideAllTooltip = "Restore any account columns you hid on the Set Stations tab.",
            unhideAllMsg = "All hidden Set Station columns restored.",
            buildChoices = function() return BuildHiddenColumnChoices(DT.DataStore.GetSetStationColumns, "hiddenSetStationCols") end,
            unhideOne = function(id) DT.DataStore.SetSetStationColHidden(id, false) end,
            unhideAll = function() DT.DataStore.UnhideAllSetStationCols() end,
            selected = "",
        },
        {
            settingsKey = "hiddenStickerbookCols",
            refName = "DailyTrackerHiddenStickerbookColDropdown",
            dropdownName = "Hidden Stickerbook Columns",
            dropdownTooltip = "Select a hidden Stickerbook column to restore individually.",
            unhideOneName = "Unhide Selected Stickerbook Column",
            unhideOneTooltip = "Restore the selected Stickerbook column.",
            unhideAllName = "Unhide All Stickerbook Columns",
            unhideAllTooltip = "Restore any account columns you hid on the Stickerbook tab.",
            unhideAllMsg = "All hidden Stickerbook columns restored.",
            buildChoices = function() return BuildHiddenColumnChoices(DT.DataStore.GetStickerbookColumns, "hiddenStickerbookCols") end,
            unhideOne = function(id) DT.DataStore.SetStickerbookColHidden(id, false) end,
            unhideAll = function() DT.DataStore.UnhideAllStickerbookCols() end,
            selected = "",
        },
    }

    local function SyncHiddenDropdown(spec, choices, values)
        local nextVal = ""
        if #values > 0 then
            local found = false
            for _, v in ipairs(values) do
                if v == spec.selected then
                    found = true
                    break
                end
            end
            nextVal = found and spec.selected or values[1]
        end
        spec.selected = nextVal

        local ctrl = _G[spec.refName]
        if ctrl and ctrl.UpdateChoices then
            local dispChoices = (#choices > 0) and choices or { "(None hidden)" }
            local dispValues = (#values > 0) and values or { "" }
            ctrl:UpdateChoices(dispChoices, dispValues)
            if ctrl.UpdateValue then ctrl:UpdateValue() end
            if ctrl.UpdateDisabled then ctrl:UpdateDisabled() end
        end
    end

    function Settings.RefreshHiddenDropdowns(skipPanelRefresh)
        for _, spec in ipairs(hiddenCategories) do
            local choices, values = spec.buildChoices()
            SyncHiddenDropdown(spec, choices, values)
        end
        if not skipPanelRefresh then
            RefreshSettingsPanel()
        end
        if Settings.RefreshGamepadControls then
            Settings.RefreshGamepadControls()
        end
    end

    local function BuildRestoreHiddenControls()
        local controls = {
            {
                type = "description",
                text = "Select a hidden tab, row, or column below to restore it individually, or use Unhide All to restore an entire category.",
            },
        }
        for _, spec in ipairs(hiddenCategories) do
            local function hasHidden()
                local s = GetSettings()
                return s ~= nil and next(s[spec.settingsKey] or {}) ~= nil
            end
            table.insert(controls, {
                type = "dropdown",
                name = spec.dropdownName,
                tooltip = spec.dropdownTooltip,
                choices = { "(None hidden)" },
                choicesValues = { "" },
                sort = "name-up",
                scrollable = true,
                reference = spec.refName,
                disabled = function() return not hasHidden() end,
                getFunc = function() return spec.selected end,
                setFunc = function(val) spec.selected = val or "" end,
            })
            table.insert(controls, {
                type = "button",
                name = spec.unhideOneName,
                tooltip = spec.unhideOneTooltip,
                width = "half",
                disabled = function() return spec.selected == "" or not hasHidden() end,
                func = function()
                    if spec.selected ~= "" then
                        spec.unhideOne(spec.selected)
                        Settings.RefreshHiddenDropdowns()
                        DT.RefreshUI()
                    end
                end,
            })
            table.insert(controls, {
                type = "button",
                name = spec.unhideAllName,
                tooltip = spec.unhideAllTooltip,
                width = "half",
                disabled = function() return not hasHidden() end,
                func = function()
                    spec.unhideAll()
                    Settings.RefreshHiddenDropdowns()
                    DT.RefreshUI()
                    DT.Msg(spec.unhideAllMsg)
                end,
            })
        end
        return controls
    end

    local function StripFromOrder(orderList, removeMap)
        if type(orderList) ~= "table" or type(removeMap) ~= "table" then return end
        for i = #orderList, 1, -1 do
            if removeMap[orderList[i]] then
                table.remove(orderList, i)
            end
        end
    end

    Settings._internal = {
        GetSettings = GetSettings,
        StripFromOrder = StripFromOrder,
        hiddenCategories = hiddenCategories,
    }

    if LAM then
        local panelData = {
        type = "panel",
        name = "DailyTracker",
        displayName = string.format("|cE8D49E%s|r", DT.displayName or "DailyTracker"),
        author = "@Montedono",
        version = DT.version,
        registerForRefresh = true,
        registerForDefaults = true,
    }

    local optionalJewelrySubmenuControls = {
        {
            type = "description",
            text = "Main character (col 1) on Primary and Alternate tabs still defaults to all traits required. B/C/W Nirnhoned remains optional by default for alts and Vanity accounts. Per-character right-click overrides on Trait Research cells always take precedence.",
        },
    }
    for _, spec in ipairs(DT.DataStore.RESEARCH_OPTIONAL_TRAITS or {}) do
        if spec.group == "jewelry" then
            local traitKey = spec.key
            local traitLabel = spec.shortLabel or spec.label
            table.insert(optionalJewelrySubmenuControls, {
                type = "checkbox",
                name = traitLabel,
                tooltip = string.format("Treat Jewelry %s as optional by default for alts and Vanity characters.", traitLabel),
                getFunc = function()
                    return DT.DataStore.GetDefaultOptionalJewelryTrait(traitKey)
                end,
                setFunc = function(val)
                    DT.DataStore.SetDefaultOptionalJewelryTrait(traitKey, val == true)
                    DT.RefreshUI()
                end,
                default = (defaults.defaultOptionalJewelryTraits and defaults.defaultOptionalJewelryTraits[traitKey] == true) or false,
            })
        end
    end

    local options = {
        {
            type = "header",
            name = "Account Tiers",
        },
        {
            type = "description",
            text = "Primary and Alternate accounts each receive their own tab per server. All other accounts are treated as Vanity and combined into a single Vanity tab per server.",
        },
        {
            type = "editbox",
            name = "Primary Accounts",
            tooltip = "Comma-separated list of @account names treated as Primary, in default tab display order (if empty at login, the current account is added automatically).",
            getFunc = function()
                local s = GetSettings()
                return DT.DataStore.FormatAccountList(s.primaryAccounts, s.primaryAccountOrder)
            end,
            setFunc = function(val)
                local s = GetSettings()
                local parsed, order = DT.DataStore.ParseAccountList(val)
                s.primaryAccounts = parsed
                s.primaryAccountOrder = order
                if type(s.alternateAccounts) == "table" then
                    for acct in pairs(parsed) do
                        if s.alternateAccounts[acct] then
                            s.alternateAccounts[acct] = nil
                            s.alternateTierAutoAssigned = true
                        end
                    end
                end
                StripFromOrder(s.alternateAccountOrder, parsed)
                DT.RefreshUI()
            end,
            isMultiline = false,
            isExtraWide = true,
            width = "full",
            default = "",
        },
        {
            type = "editbox",
            name = "Alternate Accounts",
            tooltip = "Comma-separated list of @account names treated as Alternate, in default tab display order (if empty at login and Primary Accounts is set, a non-Primary account is added automatically).",
            getFunc = function()
                local s = GetSettings()
                return DT.DataStore.FormatAccountList(s.alternateAccounts, s.alternateAccountOrder)
            end,
            setFunc = function(val)
                local s = GetSettings()
                local hadAlternates = type(s.alternateAccounts) == "table" and next(s.alternateAccounts) ~= nil
                local parsed, order = DT.DataStore.ParseAccountList(val)
                s.alternateAccounts = parsed
                s.alternateAccountOrder = order
                if next(parsed) ~= nil or hadAlternates then
                    s.alternateTierAutoAssigned = true
                end
                if type(s.primaryAccounts) == "table" then
                    for acct in pairs(parsed) do
                        s.primaryAccounts[acct] = nil
                    end
                end
                StripFromOrder(s.primaryAccountOrder, parsed)
                DT.RefreshUI()
            end,
            isMultiline = false,
            isExtraWide = true,
            width = "full",
            default = "",
        },
        {
            type = "header",
            name = "Daily Grid",
        },
        {
            type = "slider",
            name = "Event & Zone Daily Lookback (Days)",
            tooltip = "Dynamic Event and Zone Daily rows remain visible if any character on the tab completed them within this many days (or currently holds the quest in journal).",
            min = 1,
            max = 60,
            step = 1,
            decimals = 0,
            getFunc = function() return GetSettings().lookbackDays end,
            setFunc = function(val)
                GetSettings().lookbackDays = val
                DT.RefreshUI()
            end,
            default = defaults.lookbackDays,
        },
        {
            type = "checkbox",
            name = "Show Completely MAXed Skill Rows",
            tooltip = "When off (default), any progression row in Crafting & Riding or Skills & Mastery where every character on the current tab displays MAX is hidden automatically (unless pinned).",
            getFunc = function() return GetSettings().showMaxedSkillRows == true end,
            setFunc = function(val)
                GetSettings().showMaxedSkillRows = val == true
                DT.RefreshUI()
            end,
            default = defaults.showMaxedSkillRows,
        },
        {
            type = "dropdown",
            name = "Date Format",
            tooltip = "Choose how short dates are displayed across the grid and tooltips (MM/DD or DD/MM).",
            choices = { "MM/DD", "DD/MM" },
            getFunc = function()
                return DT.DataStore.GetDateFormat and DT.DataStore.GetDateFormat() or defaults.dateFormat
            end,
            setFunc = function(val)
                if DT.DataStore.SetDateFormat then
                    DT.DataStore.SetDateFormat(val)
                end
                DT.RefreshUI()
            end,
            default = defaults.dateFormat,
        },
        {
            type = "submenu",
            name = "Default Optional Jewelry Traits",
            tooltip = "Specify which jewelry traits are optional by default for all characters other than the first (main) character on Primary and Alternate accounts, unless overridden per character.",
            controls = optionalJewelrySubmenuControls,
        },
        {
            type = "button",
            name = "Reset Default Section Order",
            tooltip = "Restore sections to their default order (Crafting & Riding, Daily Activities, Event Dailies, Zone Dailies, Skills & Mastery, Account). You can also right-click any section header in the grid to reorder sections.",
            width = "half",
            func = function()
                DT.DataStore.ResetSectionOrder()
                DT.RefreshUI()
                DT.Msg("Section order reset to default.")
            end,
        },
        {
            type = "button",
            name = "Reset Tab Order",
            tooltip = "Restore tabs to their default order. You can also drag tabs or right-click any tab in the grid to reorder or reset.",
            width = "half",
            func = function()
                DT.DataStore.ResetTabOrder()
                DT.RefreshUI()
                DT.Msg("Tab order reset to default.")
            end,
        },
        {
            type = "header",
            name = "Mail Expiration & Alerts",
        },
        {
            type = "slider",
            name = "Mail Warning Threshold (Yellow, Days Left)",
            tooltip = "Highlight Clear Email in yellow when the earliest mail (or inferred hireling mail) is within this many days of expiring.",
            min = 2,
            max = 20,
            step = 1,
            decimals = 0,
            getFunc = function() return GetSettings().mailWarnDays end,
            setFunc = function(val)
                local s = GetSettings()
                s.mailWarnDays = val
                local clamped = false
                if s.mailCriticalDays and s.mailCriticalDays > val then
                    s.mailCriticalDays = val
                    clamped = true
                end
                if clamped then
                    RefreshSettingsPanel()
                end
                DT.RefreshUI()
            end,
            default = defaults.mailWarnDays,
        },
        {
            type = "slider",
            name = "Mail Critical Threshold (Red, Days Left)",
            tooltip = "Highlight Clear Email in red when the earliest mail is within this many days of expiring.",
            min = 1,
            max = 10,
            step = 1,
            decimals = 0,
            getFunc = function() return GetSettings().mailCriticalDays end,
            setFunc = function(val)
                local s = GetSettings()
                s.mailCriticalDays = val
                local clamped = false
                if s.mailWarnDays and s.mailWarnDays < val then
                    s.mailWarnDays = val
                    clamped = true
                end
                if clamped then
                    RefreshSettingsPanel()
                end
                DT.RefreshUI()
            end,
            default = defaults.mailCriticalDays,
        },
        {
            type = "checkbox",
            name = "Alert on Vanity Account Mail Expiry",
            tooltip = "Show expiring mail alerts for Vanity accounts in the top alert strip.",
            getFunc = function() return GetSettings().alertVanityMail end,
            setFunc = function(val)
                GetSettings().alertVanityMail = val
                DT.RefreshUI()
            end,
            default = defaults.alertVanityMail,
        },
        {
            type = "checkbox",
            name = "Alert on Vanity Account Daily Login",
            tooltip = "Show missed daily login alerts for Vanity accounts in the top alert strip.",
            getFunc = function() return GetSettings().alertVanityLogin end,
            setFunc = function(val)
                GetSettings().alertVanityLogin = val
                DT.RefreshUI()
            end,
            default = defaults.alertVanityLogin,
        },
        {
            type = "header",
            name = "Set Stations",
        },
        {
            type = "dropdown",
            name = "Set Stations Display Filter",
            tooltip = "Choose which craftable sets to display on the Set Stations tab across unhidden account columns (also changeable via right-click on the Set Stations tab).",
            choices = { "Missing Only (Default)", "Only Show Available", "Show All" },
            choicesValues = { "missing", "available", "all" },
            getFunc = function() return DT.DataStore.GetSetStationsFilterMode() end,
            setFunc = function(val)
                DT.DataStore.SetSetStationsFilterMode(val)
                DT.RefreshUI()
            end,
            default = defaults.setStationsFilter,
        },
        {
            type = "header",
            name = "Stickerbook",
        },
        {
            type = "dropdown",
            name = "Stickerbook Display Filter",
            tooltip = "Choose how Stickerbook categories are displayed on the Stickerbook tab across unhidden account columns (also changeable via right-click on the Stickerbook tab).",
            choices = { "Incomplete Only (Default)", "Summary Only", "Show All" },
            choicesValues = { "incomplete", "summary", "all" },
            getFunc = function() return DT.DataStore.GetStickerbookFilterMode() end,
            setFunc = function(val)
                DT.DataStore.SetStickerbookFilterMode(val)
                DT.RefreshUI()
            end,
            default = defaults.stickerbookFilter,
        },
        {
            type = "checkbox",
            name = "Sort Urgarlag Coffers Alphabetically",
            tooltip = "Sort Urgarlag Chief-bane's curated coffers alphabetically on the Stickerbook tab instead of chronological DLC release order.",
            getFunc = function() return GetSettings().urgarlagCoffersAlphabetical == true end,
            setFunc = function(val)
                GetSettings().urgarlagCoffersAlphabetical = val == true
                DT.RefreshUI()
            end,
            default = defaults.urgarlagCoffersAlphabetical,
        },
        {
            type = "submenu",
            name = "Restore Hidden Items",
            tooltip = "Restore tabs, rows, or columns that you hid via right-click context menus.",
            reference = "DailyTrackerRestoreHiddenSubmenu",
            controls = BuildRestoreHiddenControls(),
        },
        {
            type = "header",
            name = "Integration & Debugging",
        },
        {
            type = "checkbox",
            name = "Register LibExtendedJournal Tab (if installed)",
            tooltip = "Expose DailyTracker as a tab inside LibExtendedJournal using its public RegisterTab API (requires /reloadui). Note: LibExtendedJournal.Used must be set at load time before SavedVariables load, so disabling this toggle hides the DailyTracker tab but still leaves LibExtendedJournal's menu bar icon and an empty LEJ frame initialized when no other LEJ addon is active (disable LibExtendedJournal itself in Add-Ons if unused).",
            getFunc = function() return GetSettings().enableLEJTab end,
            setFunc = function(val) GetSettings().enableLEJTab = val end,
            disabled = function() return not LibExtendedJournal end,
            requiresReload = true,
            default = function() return LibExtendedJournal and defaults.enableLEJTab or GetSettings().enableLEJTab end,
        },
        {
            type = "checkbox",
            name = "Show All Possible Rows (Debug)",
            tooltip = "Displays every built-in row, all known canonical Event Dailies, and stored Zone/Event rows—including normally hidden or inactive rows—for debugging. Note: this will not show Zone Dailies that no character has recorded.",
            getFunc = function() return GetSettings().showAllRows == true end,
            setFunc = function(val)
                GetSettings().showAllRows = val == true
                DT.RefreshUI()
            end,
            default = defaults.showAllRows,
        },
    }

        Settings.panel = LAM:RegisterAddonPanel("DailyTrackerSettingsPanel", panelData)
        LAM:RegisterOptionControls("DailyTrackerSettingsPanel", options)

        -- Populate dynamic hidden-item dropdowns whenever the LAM Settings panel is created or opened (UI-only; zero gameplay overhead)
        if CALLBACK_MANAGER and CALLBACK_MANAGER.RegisterCallback then
            CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
                if panel == Settings.panel then
                    Settings.RefreshHiddenDropdowns()
                end
            end)
            CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
                if panel == Settings.panel then
                    Settings.RefreshHiddenDropdowns(true)
                end
            end)
        end
    end

    if Settings.InitializeGamepad then
        Settings.InitializeGamepad()
    end
end

-- Mode-aware settings router: opens LibHarvensAddonSettings in Gamepad/Console mode
-- (or when LAM2 is absent) and LibAddonMenu-2.0 in PC Keyboard mode.
function Settings.OpenPanel()
    if Settings.RefreshHiddenDropdowns then
        Settings.RefreshHiddenDropdowns()
    end

    local isGamepad = (DT.IsGamepadMode and DT.IsGamepadMode()) == true
    local preferGamepad = isGamepad or (not LibAddonMenu2)
    if preferGamepad then
        local LHAS = LibHarvensAddonSettings
        local panel = Settings.lhasPanel
        if LHAS and panel then
            if not LHAS.initialized and type(LHAS.Initialize) == "function" then
                LHAS:Initialize()
            end
            if type(panel.Select) == "function" then
                panel:Select()
            end
            if ZO_GamepadGenericHeader_RefreshData and LHAS.scrollList and LHAS.scrollList.header then
                local authorLine = nil
                if panel.author and SI_ADD_ON_AUTHOR_LINE and GetString and zo_strformat then
                    authorLine = zo_strformat(GetString(SI_ADD_ON_AUTHOR_LINE), panel.author)
                end
                ZO_GamepadGenericHeader_RefreshData(LHAS.scrollList.header, {
                    titleText = DT.displayName or "DailyTracker",
                    subtitleText = panel.version or DT.version,
                    messageText = authorLine,
                })
            end
            if SCENE_MANAGER and SCENE_MANAGER.GetScene then
                if SCENE_MANAGER:GetScene("LibHarvensAddonSettingsScene") then
                    SCENE_MANAGER:Push("LibHarvensAddonSettingsScene")
                    return true
                elseif isGamepad and SCENE_MANAGER:GetScene("gamepad_options_root") then
                    SCENE_MANAGER:Push("gamepad_options_root")
                    return true
                elseif isGamepad and SCENE_MANAGER:GetScene("gamepad_options_panel") then
                    SCENE_MANAGER:Push("gamepad_options_panel")
                    return true
                end
            end
        elseif isGamepad and SCENE_MANAGER and SCENE_MANAGER.GetScene then
            if SCENE_MANAGER:GetScene("gamepad_options_root") then
                SCENE_MANAGER:Push("gamepad_options_root")
                return true
            elseif SCENE_MANAGER:GetScene("gamepad_options_panel") then
                SCENE_MANAGER:Push("gamepad_options_panel")
                return true
            end
        end
    end

    if LibAddonMenu2 and Settings.panel then
        LibAddonMenu2:OpenToPanel(Settings.panel)
        return true
    end
    return false
end
