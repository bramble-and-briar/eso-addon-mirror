-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- SettingsGamepad.lua: Native ESO Gamepad Settings menu via LibHarvensAddonSettings.
-- Gracefully no-ops when LibHarvensAddonSettings is not installed.

local DT = DailyTracker
local Settings = DT.Settings
if not Settings then return end

local lhasPanel = nil

local TIER_ITEMS = {
    { name = "Primary",   data = "primary" },
    { name = "Alternate", data = "alternate" },
    { name = "Vanity",    data = "vanity" },
}

local TIER_LABELS = {
    primary   = "Primary",
    alternate = "Alternate",
    vanity    = "Vanity",
}

local SET_STATIONS_FILTER_ITEMS = {
    { name = "Missing Only (Default)", data = "missing" },
    { name = "Only Show Available",    data = "available" },
    { name = "Show All",               data = "all" },
}

local SET_STATIONS_FILTER_LABELS = {
    missing   = "Missing Only (Default)",
    available = "Only Show Available",
    all       = "Show All",
}

local STICKERBOOK_FILTER_ITEMS = {
    { name = "Incomplete Only (Default)", data = "incomplete" },
    { name = "Summary Only",              data = "summary" },
    { name = "Show All",                  data = "all" },
}

local STICKERBOOK_FILTER_LABELS = {
    incomplete = "Incomplete Only (Default)",
    summary    = "Summary Only",
    all        = "Show All",
}

local DATE_FORMAT_ITEMS = {
    { name = "MM/DD", data = "MM/DD" },
    { name = "DD/MM", data = "DD/MM" },
}

local function GetSettings()
    return DT.DataStore and DT.DataStore.settings or nil
end

local function RefreshGamepadPanel()
    if lhasPanel and lhasPanel.selected and lhasPanel.UpdateControls then
        lhasPanel:UpdateControls()
    end
end

function Settings.RefreshGamepadControls()
    RefreshGamepadPanel()
end

local function RemoveFromOrderList(orderList, target)
    if type(orderList) ~= "table" then return end
    for i = #orderList, 1, -1 do
        if orderList[i] == target then
            table.remove(orderList, i)
        end
    end
end

local function EnsureInOrderList(orderList, target)
    if type(orderList) ~= "table" then return end
    for i = 1, #orderList do
        if orderList[i] == target then return end
    end
    table.insert(orderList, target)
end

local function SetAccountTier(normAcct, newTier)
    local s = GetSettings()
    if not s or normAcct == "" then return end

    if type(s.primaryAccounts) ~= "table" then s.primaryAccounts = {} end
    if type(s.primaryAccountOrder) ~= "table" then s.primaryAccountOrder = {} end
    if type(s.alternateAccounts) ~= "table" then s.alternateAccounts = {} end
    if type(s.alternateAccountOrder) ~= "table" then s.alternateAccountOrder = {} end

    local wasAlternate = s.alternateAccounts[normAcct] == true

    s.primaryAccounts[normAcct] = nil
    s.alternateAccounts[normAcct] = nil
    RemoveFromOrderList(s.primaryAccountOrder, normAcct)
    RemoveFromOrderList(s.alternateAccountOrder, normAcct)

    if newTier == "primary" then
        s.primaryAccounts[normAcct] = true
        EnsureInOrderList(s.primaryAccountOrder, normAcct)
        if wasAlternate then
            s.alternateTierAutoAssigned = true
        end
    elseif newTier == "alternate" then
        s.alternateAccounts[normAcct] = true
        EnsureInOrderList(s.alternateAccountOrder, normAcct)
        s.alternateTierAutoAssigned = true
    elseif wasAlternate then
        s.alternateTierAutoAssigned = true
    end

    DT.RefreshUI()
end

local function CollectDiscoveredAccounts()
    local seen = {}
    local list = {}

    local function addAccount(rawName)
        local norm = DT.DataStore.NormalizeAccountName(rawName)
        if norm == "" then return end
        if not seen[norm] then
            seen[norm] = true
            local label = (type(rawName) == "string" and rawName ~= "") and rawName or norm
            table.insert(list, { norm = norm, label = label })
        end
    end

    if DT.account and DT.account ~= "" then
        addAccount(DT.account)
    end

    local servers = DT.DataStore.GetServers and DT.DataStore.GetServers() or nil
    if type(servers) == "table" then
        for _, srv in pairs(servers) do
            if type(srv) == "table" and type(srv.accounts) == "table" then
                for acctKey, acctRec in pairs(srv.accounts) do
                    local disp = (type(acctRec) == "table" and (acctRec.displayName or acctRec.account)) or acctKey
                    addAccount(disp)
                end
            end
        end
    end

    local s = GetSettings()
    if s then
        for acct, enabled in pairs(s.primaryAccounts or {}) do
            if enabled then addAccount(acct) end
        end
        for acct, enabled in pairs(s.alternateAccounts or {}) do
            if enabled then addAccount(acct) end
        end
    end

    table.sort(list, function(a, b)
        return a.norm < b.norm
    end)
    return list
end

local function HasHiddenInCategory(spec)
    local s = GetSettings()
    return s ~= nil and next(s[spec.settingsKey] or {}) ~= nil
end

local function BuildHiddenDropdownItems(spec)
    local choices, values = spec.buildChoices()
    if #values == 0 then
        spec.selected = ""
        return { { name = "(None hidden)", data = "" } }
    end

    local foundSelected = false
    local items = {}
    for i = 1, #values do
        local label = tostring(choices[i] or values[i])
        local val = values[i]
        if val == spec.selected then
            foundSelected = true
        end
        table.insert(items, { name = label, data = val })
    end
    if not foundSelected then
        spec.selected = values[1]
    end
    return items
end

local function GetSelectedHiddenLabel(spec)
    local choices, values = spec.buildChoices()
    if #values == 0 then
        spec.selected = ""
        return "(None hidden)"
    end
    for i = 1, #values do
        if values[i] == spec.selected then
            return tostring(choices[i] or values[i])
        end
    end
    spec.selected = values[1]
    return tostring(choices[1] or values[1])
end

function Settings.InitializeGamepad()
    local LHAS = LibHarvensAddonSettings
    if not LHAS or not LHAS.AddAddon then return end
    if lhasPanel then return end
    if not GetSettings() then return end

    local defaults = DT.DataStore.DEFAULT_SETTINGS
    local internal = Settings._internal
    local hiddenCategories = internal and internal.hiddenCategories or {}

    local panel = LHAS:AddAddon("DailyTracker", {
        allowDefaults = true,
        allowRefresh = true,
        defaultsFunction = function()
            if DT.DataStore then
                if DT.DataStore.SetDateFormat then
                    DT.DataStore.SetDateFormat(defaults.dateFormat)
                end
                if DT.DataStore.ResetDefaultOptionalJewelryTraits then
                    DT.DataStore.ResetDefaultOptionalJewelryTraits()
                end
                if DT.DataStore.SetSetStationsFilterMode then
                    DT.DataStore.SetSetStationsFilterMode(defaults.setStationsFilter)
                end
                if DT.DataStore.SetStickerbookFilterMode then
                    DT.DataStore.SetStickerbookFilterMode(defaults.stickerbookFilter)
                end
            end
            DT.RefreshUI()
            RefreshGamepadPanel()
        end,
    })
    if not panel then return end
    panel.author = "@Montedono"
    panel.version = DT.version
    lhasPanel = panel
    Settings.lhasPanel = panel

    local controls = {}

    -- Section 1: Account Tiers (Controller-friendly dropdowns per discovered account)
    table.insert(controls, {
        type = LHAS.ST_SECTION,
        label = "Account Tiers",
        tooltip = "Assign each discovered account as Primary, Alternate, or Vanity using D-Pad Left/Right.",
    })
    local discoveredAccounts = CollectDiscoveredAccounts()
    if #discoveredAccounts == 0 then
        table.insert(controls, {
            type = LHAS.ST_LABEL,
            label = "No accounts recorded yet.",
        })
    else
        for _, acct in ipairs(discoveredAccounts) do
            local normAcct = acct.norm
            table.insert(controls, {
                type = LHAS.ST_DROPDOWN,
                label = acct.label,
                tooltip = "Primary and Alternate accounts each receive their own tab per server. Vanity accounts share a combined tab per server.",
                items = TIER_ITEMS,
                ignoreDefault = true,
                getFunction = function()
                    local tier = DT.DataStore.GetAccountTier(normAcct)
                    return TIER_LABELS[tier] or "Vanity"
                end,
                setFunction = function(_, _, itemData)
                    if itemData and itemData.data then
                        SetAccountTier(normAcct, itemData.data)
                    end
                end,
            })
        end
    end

    -- Section 2: Daily Grid
    table.insert(controls, {
        type = LHAS.ST_SECTION,
        label = "Daily Grid",
        tooltip = "Configure lookback window, maxed skill row visibility, and section/tab ordering.",
    })
    table.insert(controls, {
        type = LHAS.ST_SLIDER,
        label = "Event & Zone Daily Lookback (Days)",
        tooltip = "Dynamic Event and Zone Daily rows remain visible if any character on the tab completed them within this many days (or currently holds the quest in journal).",
        min = 1,
        max = 60,
        step = 1,
        format = "%d",
        default = defaults.lookbackDays,
        getFunction = function() return GetSettings().lookbackDays end,
        setFunction = function(val)
            GetSettings().lookbackDays = val
            DT.RefreshUI()
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_CHECKBOX,
        label = "Show Completely MAXed Skill Rows",
        tooltip = "When off (default), any progression row in Crafting & Riding or Skills & Mastery where every character on the current tab displays MAX is hidden automatically (unless pinned).",
        default = defaults.showMaxedSkillRows,
        getFunction = function() return GetSettings().showMaxedSkillRows == true end,
        setFunction = function(val)
            GetSettings().showMaxedSkillRows = val == true
            DT.RefreshUI()
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_DROPDOWN,
        label = "Date Format",
        tooltip = "Choose how short dates are displayed across the grid and tooltips (MM/DD or DD/MM).",
        items = DATE_FORMAT_ITEMS,
        default = defaults.dateFormat,
        getFunction = function()
            return DT.DataStore.GetDateFormat and DT.DataStore.GetDateFormat() or defaults.dateFormat
        end,
        setFunction = function(_, _, itemData)
            if itemData and itemData.data and DT.DataStore.SetDateFormat then
                DT.DataStore.SetDateFormat(itemData.data)
                DT.RefreshUI()
            end
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_BUTTON,
        label = "Reset Default Section Order",
        buttonText = "Reset",
        tooltip = "Restore sections to their default order.",
        clickHandler = function()
            DT.DataStore.ResetSectionOrder()
            DT.RefreshUI()
            DT.Msg("Section order reset to default.")
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_BUTTON,
        label = "Reset Tab Order",
        buttonText = "Reset",
        tooltip = "Restore tabs to their default order.",
        clickHandler = function()
            DT.DataStore.ResetTabOrder()
            DT.RefreshUI()
            DT.Msg("Tab order reset to default.")
        end,
    })

    -- Section: Default Optional Jewelry Traits
    table.insert(controls, {
        type = LHAS.ST_SECTION,
        label = "Default Optional Jewelry Traits",
        tooltip = "Specify which jewelry traits are optional by default for alts and Vanity characters (main col 1 on Primary/Alternate tabs still defaults to all required; B/C/W Nirnhoned stays optional; per-character overrides still take precedence).",
    })
    for _, spec in ipairs(DT.DataStore.RESEARCH_OPTIONAL_TRAITS or {}) do
        if spec.group == "jewelry" then
            local traitKey = spec.key
            local traitLabel = spec.shortLabel or spec.label
            table.insert(controls, {
                type = LHAS.ST_CHECKBOX,
                label = spec.label or ("Jewelry: " .. traitLabel),
                tooltip = string.format("Treat Jewelry %s as optional by default for alts and Vanity characters.", traitLabel),
                default = (defaults.defaultOptionalJewelryTraits and defaults.defaultOptionalJewelryTraits[traitKey] == true) or false,
                getFunction = function()
                    return DT.DataStore.GetDefaultOptionalJewelryTrait(traitKey)
                end,
                setFunction = function(val)
                    DT.DataStore.SetDefaultOptionalJewelryTrait(traitKey, val == true)
                    DT.RefreshUI()
                end,
            })
        end
    end

    -- Section 3: Mail Expiration & Alerts
    table.insert(controls, {
        type = LHAS.ST_SECTION,
        label = "Mail Expiration & Alerts",
        tooltip = "Configure mail warning/critical day thresholds and Vanity account alerts.",
    })
    table.insert(controls, {
        type = LHAS.ST_SLIDER,
        label = "Mail Warning Threshold (Yellow, Days Left)",
        tooltip = "Highlight Clear Email in yellow when the earliest mail (or inferred hireling mail) is within this many days of expiring.",
        min = 2,
        max = 20,
        step = 1,
        format = "%d",
        default = defaults.mailWarnDays,
        getFunction = function() return GetSettings().mailWarnDays end,
        setFunction = function(val)
            local s = GetSettings()
            s.mailWarnDays = val
            if s.mailCriticalDays and s.mailCriticalDays > val then
                s.mailCriticalDays = val
            end
            DT.RefreshUI()
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_SLIDER,
        label = "Mail Critical Threshold (Red, Days Left)",
        tooltip = "Highlight Clear Email in red when the earliest mail is within this many days of expiring.",
        min = 1,
        max = 10,
        step = 1,
        format = "%d",
        default = defaults.mailCriticalDays,
        getFunction = function() return GetSettings().mailCriticalDays end,
        setFunction = function(val)
            local s = GetSettings()
            s.mailCriticalDays = val
            if s.mailWarnDays and s.mailWarnDays < val then
                s.mailWarnDays = val
            end
            DT.RefreshUI()
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_CHECKBOX,
        label = "Alert on Vanity Account Mail Expiry",
        tooltip = "Show expiring mail alerts for Vanity accounts in the top alert strip.",
        default = defaults.alertVanityMail,
        getFunction = function() return GetSettings().alertVanityMail == true end,
        setFunction = function(val)
            GetSettings().alertVanityMail = val == true
            DT.RefreshUI()
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_CHECKBOX,
        label = "Alert on Vanity Account Daily Login",
        tooltip = "Show missed daily login alerts for Vanity accounts in the top alert strip.",
        default = defaults.alertVanityLogin,
        getFunction = function() return GetSettings().alertVanityLogin == true end,
        setFunction = function(val)
            GetSettings().alertVanityLogin = val == true
            DT.RefreshUI()
        end,
    })

    -- Section 4: Set Stations & Stickerbook
    table.insert(controls, {
        type = LHAS.ST_SECTION,
        label = "Set Stations & Stickerbook",
        tooltip = "Display filters and sorting options for Set Stations and Stickerbook tabs.",
    })
    table.insert(controls, {
        type = LHAS.ST_DROPDOWN,
        label = "Set Stations Display Filter",
        tooltip = "Choose which craftable sets to display on the Set Stations tab across unhidden account columns.",
        items = SET_STATIONS_FILTER_ITEMS,
        default = SET_STATIONS_FILTER_LABELS[defaults.setStationsFilter] or "Missing Only (Default)",
        getFunction = function()
            local mode = DT.DataStore.GetSetStationsFilterMode()
            return SET_STATIONS_FILTER_LABELS[mode] or "Missing Only (Default)"
        end,
        setFunction = function(_, _, itemData)
            if itemData and itemData.data then
                DT.DataStore.SetSetStationsFilterMode(itemData.data)
                DT.RefreshUI()
            end
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_DROPDOWN,
        label = "Stickerbook Display Filter",
        tooltip = "Choose how Stickerbook categories are displayed on the Stickerbook tab across unhidden account columns.",
        items = STICKERBOOK_FILTER_ITEMS,
        default = STICKERBOOK_FILTER_LABELS[defaults.stickerbookFilter] or "Incomplete Only (Default)",
        getFunction = function()
            local mode = DT.DataStore.GetStickerbookFilterMode()
            return STICKERBOOK_FILTER_LABELS[mode] or "Incomplete Only (Default)"
        end,
        setFunction = function(_, _, itemData)
            if itemData and itemData.data then
                DT.DataStore.SetStickerbookFilterMode(itemData.data)
                DT.RefreshUI()
            end
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_CHECKBOX,
        label = "Sort Urgarlag Coffers Alphabetically",
        tooltip = "Sort Urgarlag Chief-bane's curated coffers alphabetically on the Stickerbook tab instead of chronological DLC release order.",
        default = defaults.urgarlagCoffersAlphabetical,
        getFunction = function() return GetSettings().urgarlagCoffersAlphabetical == true end,
        setFunction = function(val)
            GetSettings().urgarlagCoffersAlphabetical = val == true
            DT.RefreshUI()
        end,
    })

    -- Section 5: Restore Hidden Items (Individual & Bulk across all 6 categories)
    table.insert(controls, {
        type = LHAS.ST_SECTION,
        label = "Restore Hidden Items",
        tooltip = "Restore tabs, rows, or columns that you hid.",
    })
    for _, spec in ipairs(hiddenCategories) do
        local category = spec
        table.insert(controls, {
            type = LHAS.ST_DROPDOWN,
            label = category.dropdownName,
            tooltip = category.dropdownTooltip,
            ignoreDefault = true,
            items = function() return BuildHiddenDropdownItems(category) end,
            disable = function() return not HasHiddenInCategory(category) end,
            getFunction = function() return GetSelectedHiddenLabel(category) end,
            setFunction = function(_, _, itemData)
                category.selected = (itemData and itemData.data) or ""
            end,
        })
        table.insert(controls, {
            type = LHAS.ST_BUTTON,
            label = category.unhideOneName,
            buttonText = "Unhide",
            tooltip = category.unhideOneTooltip,
            disable = function()
                return category.selected == "" or not HasHiddenInCategory(category)
            end,
            clickHandler = function()
                if category.selected ~= "" then
                    category.unhideOne(category.selected)
                    if Settings.RefreshHiddenDropdowns then
                        Settings.RefreshHiddenDropdowns()
                    else
                        RefreshGamepadPanel()
                    end
                    DT.RefreshUI()
                end
            end,
        })
        table.insert(controls, {
            type = LHAS.ST_BUTTON,
            label = category.unhideAllName,
            buttonText = "Unhide All",
            tooltip = category.unhideAllTooltip,
            disable = function() return not HasHiddenInCategory(category) end,
            clickHandler = function()
                category.unhideAll()
                if Settings.RefreshHiddenDropdowns then
                    Settings.RefreshHiddenDropdowns()
                else
                    RefreshGamepadPanel()
                end
                DT.RefreshUI()
                DT.Msg(category.unhideAllMsg)
            end,
        })
    end

    -- Section 6: Integration, Utilities & Debugging
    table.insert(controls, {
        type = LHAS.ST_SECTION,
        label = "Integration & Utilities",
        tooltip = "LibExtendedJournal integration, snapshot refresh, window reset, and debug options.",
    })
    if LibExtendedJournal then
        table.insert(controls, {
            type = LHAS.ST_CHECKBOX,
            label = "Register LibExtendedJournal Tab",
            tooltip = "Expose DailyTracker as a tab inside LibExtendedJournal (requires /reloadui).",
            default = defaults.enableLEJTab,
            getFunction = function() return GetSettings().enableLEJTab == true end,
            setFunction = function(val)
                GetSettings().enableLEJTab = val == true
            end,
        })
    end
    table.insert(controls, {
        type = LHAS.ST_CHECKBOX,
        label = "Show All Possible Rows (Debug)",
        tooltip = "Displays every built-in row, all known canonical Event Dailies, and stored Zone/Event rows—including normally hidden or inactive rows—for debugging.",
        default = defaults.showAllRows,
        getFunction = function() return GetSettings().showAllRows == true end,
        setFunction = function(val)
            GetSettings().showAllRows = val == true
            DT.RefreshUI()
        end,
    })
    table.insert(controls, {
        type = LHAS.ST_BUTTON,
        label = "Refresh Snapshot Now",
        buttonText = "Refresh",
        tooltip = "Re-scan the current character's quests, crafting, skills, mail, and currencies immediately.",
        clickHandler = function()
            if DT.Trackers and DT.Trackers.SnapshotAll then
                DT.Trackers.SnapshotAll("manual")
            end
            if DT.RowBuilder and DT.RowBuilder.InvalidateStickerbookCache then
                DT.RowBuilder.InvalidateStickerbookCache(false)
            end
            DT.RefreshUI()
            DT.Msg("Character snapshot refreshed.")
        end,
    })
    if not (DT.IsConsoleUI and DT.IsConsoleUI()) then
        table.insert(controls, {
            type = LHAS.ST_BUTTON,
            label = "Reset Window Position & Size",
            buttonText = "Reset",
            tooltip = "Restore the standalone DailyTracker window position and dimensions to defaults.",
            clickHandler = function()
                local s = GetSettings()
                local dw = defaults.window
                if s and dw then
                    s.window = {
                        left = dw.left,
                        top = dw.top,
                        width = dw.width,
                        height = dw.height,
                    }
                    local win = _G["DailyTrackerWindow"]
                    if win and not (IsInGamepadPreferredMode and IsInGamepadPreferredMode()) then
                        win:ClearAnchors()
                        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, dw.left, dw.top)
                        win:SetDimensions(dw.width, dw.height)
                    end
                    DT.RefreshUI()
                    DT.Msg("Window position and size reset to default.")
                end
            end,
        })
    end

    panel:AddSettings(controls)
end
