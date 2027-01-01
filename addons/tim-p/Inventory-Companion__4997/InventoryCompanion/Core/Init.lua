InventoryCompanion = {
    Name = "InventoryCompanion",
	DisplayName = "Inventory Companion",
    Author = "@Tim-P",
    Version = "1.11.2",
    SettingsVersion = 17,
    SettingsName = "InventoryCompanion_SavedVariables",
}
local this = InventoryCompanion
-- The library asks for the debug setting whenever it needs it. It gets a yes or no, never the settings.
this.LibraryRegistration = LibTimsUtilities.RegisterAddon(this.DisplayName, function()
    return this.accountWide.debugEnabled == true
end)
this.state = {
    isLoaded = false, -- Set to true when it has finished loading so that we can check if it is safe to rely on our defined structures. Note that this is NOT breaking the guarding against our own code - if something has not loaded YET but we don't necessarily expect it to, then that is fine. We mitigated it. If it still fails after the addon is loaded, then we have something we need to fix and that is what the fail hard, fail fast mantra is for
	
    lastActiveEditTab = "InventoryCompanion_TrackedItemsScene", -- Tracks the last viewed edit panel tab
}

------------------------------------------------------------------
-- Core Initialization
------------------------------------------------------------------
function this.ValidateTrackerSettings()
    local value = this.GetPanelSettings("Tracker").trackerMaxRows
    if value == nil then
        value = this.defaultsAccount.PanelSettings.Tracker.trackerMaxRows
    end
    assert(type(value) == "number" and value == value and value >= 5 and value <= 50
        and value == math.floor(value), "Saved trackerMaxRows must be an integer from 5 to 50")
    this.GetPanelSettings("Tracker").trackerMaxRows = value
    local titleSize = this.GetPanelSettings("Tracker").trackerTitleSize
    if titleSize == nil then titleSize = this.defaultsAccount.PanelSettings.Tracker.trackerTitleSize end
    assert(type(titleSize) == "number" and titleSize == titleSize and titleSize >= 16
        and titleSize <= 28 and titleSize == math.floor(titleSize),
        "Saved trackerTitleSize must be an integer from 16 to 28")
    this.GetPanelSettings("Tracker").trackerTitleSize = titleSize
end

function this.ValidateDebugSettings()
    local threshold = this.accountWide.autoCategoryTimingThresholdMs
    if threshold == nil then threshold = this.defaultsAccount.autoCategoryTimingThresholdMs end
    assert(type(threshold) == "number" and threshold == threshold and threshold >= 50 and threshold <= 5000
        and threshold == math.floor(threshold), "Saved autoCategoryTimingThresholdMs must be an integer from 50 to 5000")
    this.accountWide.autoCategoryTimingThresholdMs = threshold
    if this.accountWide.debug == nil then this.accountWide.debug = {} end
    assert(type(this.accountWide.debug) == "table", "Saved debug data must be a table")
    for key in pairs(this.accountWide.debug) do
        assert(key == "autoCategoryRemovedLines", "Saved debug data has an unknown field: " .. tostring(key))
    end
    if this.accountWide.debug.autoCategoryRemovedLines == nil then
        this.accountWide.debug.autoCategoryRemovedLines = {}
    end
    assert(type(this.accountWide.debug.autoCategoryRemovedLines) == "table",
        "Saved AutoCategory removed-line log must be a table")
end

function this.ValidateGuildBankPartialWithdrawSetting()
    local enabled = this.accountWide.guildBankPartialWithdrawEnabled
    if enabled == nil then enabled = this.defaultsAccount.guildBankPartialWithdrawEnabled end
    assert(type(enabled) == "boolean", "Saved guildBankPartialWithdrawEnabled must be a boolean")
    this.accountWide.guildBankPartialWithdrawEnabled = enabled
end

function this.ValidateDiagnosticLoggingSetting()
    local enabled = this.accountWide.diagnosticLoggingEnabled
    if enabled == nil then enabled = this.defaultsAccount.diagnosticLoggingEnabled end
    assert(type(enabled) == "boolean", "Saved diagnosticLoggingEnabled must be a boolean")
    this.accountWide.diagnosticLoggingEnabled = enabled
end

local function Initialize()
    local firstRun = _G[this.SettingsName] == nil
    this.DiagnosticLog.Initialize()
    this.FCOItemSaver.RegisterBuiltInGroups()
    this.PrepareSavedVariables()

    -- Register keybind display names in ESO controls menu
    ZO_CreateStringId("SI_BINDING_NAME_InventoryCompanion_Deposit_Crafted_Items", "Open Quick Transfers (former Deposit key)")
    ZO_CreateStringId("SI_BINDING_NAME_InventoryCompanion_Withdraw_Crafted_Items", "Open Quick Transfers (former Withdraw key)")
	ZO_CreateStringId("SI_BINDING_NAME_InventoryCompanion_Toggle_EditPanel", "Show/Hide Tracking Settings")
    ZO_CreateStringId("SI_BINDING_NAME_InventoryCompanion_Debug_Key", "Debug Key")
    ZO_CreateStringId("SI_BINDING_NAME_InventoryCompanion_Toggle_ItemTracker", "Show/Hide Item Tracking Panel")
    ZO_CreateStringId("SI_BINDING_NAME_InventoryCompanion_Toggle_AllPanels", "Show/Hide All Panels")
    ZO_CreateStringId("SI_BINDING_NAME_InventoryCompanion_Toggle_TTCView", "Toggle TTC View")
	
    -- Load Saved Variables
    this.accountWide = ZO_SavedVars:NewAccountWide(this.SettingsName, this.SettingsVersion, nil, this.defaultsAccount)
    this.character   = ZO_SavedVars:NewCharacterIdSettings(this.SettingsName, this.SettingsVersion, nil, this.defaultsCharacter)
    this.ValidateTrackerSettings()
    this.ValidateDebugSettings()
    this.ValidateGuildBankPartialWithdrawSetting()
    this.ValidateDiagnosticLoggingSetting()
    this.DiagnosticLog.Start()
    this.ValidateSavedRuleProfiles()
    this.PanelLayout.Initialize()
    this.AutoCategoryIntegration.Initialize()
    this.TTCViewKeybind.Initialize()
    this.state.isCurrencySettingsOpen = false

    -- Initialize modules
    this.InitContextMenus()
    this.InitializeCurrencyHelper()
    if firstRun then this.ApplyFirstRunDefaults() end
    this.InitializeProgressBarResources()
    this.InitializeCurrencyGridColumns()
    this.InitResourceProgressBars()
    this.InitItemTrackerPanel()
    this.StartTrackerMarkerPolling()
    this.InitCurrencyPanel()
    this.InitializeItemTransfersPanel()
    this.CreateSettingsPanel()
    this.PanelLayout.CompleteInitialization()
    if this.SettingsVersion >= 17 then this.TrackingSnapshot.UpdateConsumers() end
    this.UpdateEventRegistry()

    this.state.isLoaded = true
    this.TamrielTradeCentre.UpdateAvailabilityPolling()
end

local function OnAddOnLoaded(eventCode, name)
    if name == this.Name then
        EVENT_MANAGER:UnregisterForEvent(this.Name, eventCode)
        Initialize()
    end
end

EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
-- Register the slash commands to clear corrupt rule overrides

------------------------------------------------------------------
-- Keybind Endpoints
------------------------------------------------------------------
function this.ToggleEditPanel()
    this.ToggleTrackedItemsEditor()
end

function this.SetAllPanelsHidden(hidden)
    assert(type(hidden) == "boolean", "Global panel visibility must be boolean")
    this.accountWide.hideAllPanels = hidden
    this.PanelLayout.UpdateVisibility()
end

function this.ToggleAllPanels()
    this.SetAllPanelsHidden(not this.accountWide.hideAllPanels)
    this.RefreshSettingsPanel()
end

------------------------------------------------------------------
-- Debug Routines
------------------------------------------------------------------
SLASH_COMMANDS["/icclearoverrides"] = function()
    local modeText = ""
    local profile, customGroups = this.GetAutoCategoryProfile(), {}
    for ruleName in pairs(profile.trackedRules) do
        if not this.preLoadedRulesets[ruleName] then customGroups[ruleName] = true end
    end
    -- Also removes them from the AutoCategory and Summary orders, even if the AutoCategory order is damaged.
    this.FCOItemSaver.RemoveProfileGroupData(profile, customGroups, false)
    if this.character.useCharacterItemList then
        this.character.trackedRules = {}
        modeText = "Character-specific"
    else
        this.accountWide.trackedRules = {}
        modeText = "Account-wide"
    end
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("delete")
    
    d(string.format("[InventoryCompanion] Cleared all rule overrides for current mode (%s). All rules restored to baseline defaults.", modeText))
    
    this.RefreshTrackedItemsEditor()
    this.RefreshGroupsEditor()
    this.RefreshAutoCategoryEditor()
    this.RefreshItemTrackerPanel()
end

SLASH_COMMANDS["/iccleanautocategory"] = function()
    assert(type(GetDisplayName) == "function", "ESO account-name API is unavailable; no cleanup was performed")
    local accountName = GetDisplayName()
    assert(type(accountName) == "string" and accountName ~= "",
        "ESO account-name API returned an invalid name; no cleanup was performed")
    if accountName:lower():gsub("^@", "") ~= "tim-p" then
        d("[InventoryCompanion] AutoCategory saved-data cleanup is restricted to the @Tim-P account; no data was changed.")
        return
    end

    local profiles, assignments = this.CleanAutoCategorySavedData(accountName)
    d(string.format("[InventoryCompanion] Cleared AutoCategory integration data from %d @Tim-P IC profile(s) and removed %d IC-owned AutoCategory assignment(s). Other accounts and unrelated settings were preserved. Run /reloadui to finish.", profiles, assignments))
end

SLASH_COMMANDS["/icactest"] = function(arguments)
    local action = arguments:lower():match("^%s*(.-)%s*$")
    if action == "inject" then
        this.AutoCategoryIntegration.ShowTestMutation("inject")
    elseif action:match("^inject[1-4]$") then
        this.AutoCategoryIntegration.ShowTestMutation("inject", tonumber(action:sub(-1)))
    elseif action == "remove" then
        this.AutoCategoryIntegration.ShowTestMutation("remove")
    elseif action == "verify" then
        this.AutoCategoryIntegration.ShowTestVerification()
    else
        d("Usage: /icactest inject1 | inject2 | inject3 | inject4 | remove | verify"
            .. " (inject/remove require confirmation; verify is read-only)")
    end
end

------------------------------------------------------------------
-- Debug Key
------------------------------------------------------------------
function this.RunWritInvestigation()
    local context = this.GetItemTransferContext()
    local lines = {
        "[InventoryCompanion investigation] Master writ candidates; API=" .. tostring(GetAPIVersion()),
        context and ("[InventoryCompanion investigation] Open storage: " .. context.key .. ", bag=" .. tostring(context.bagId))
            or "[InventoryCompanion investigation] No supported bank or chest open.",
    }
    local bags = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
    if context and context.key == "houseBank" then
        bags[#bags + 1] = context.bagId
    end
    local contents = this.InventoryScanner.GetBagContents(bags)
    local byItemId, writs = {}, {}
    for _, item in ipairs(contents) do
        if GetItemLinkItemType(item.link) == ITEMTYPE_MASTER_WRIT then
            writs[#writs + 1] = item
        else
            if not byItemId[item.itemId] then byItemId[item.itemId] = {} end
            local matches = byItemId[item.itemId]
            matches[#matches + 1] = item
        end
    end
    lines[#lines + 1] = string.format("[InventoryCompanion investigation] Sealed writs found: %d", #writs)
    for _, writ in ipairs(writs) do
        local icon = writ.icon and writ.icon:lower()
        local kind = icon == "/esoui/art/icons/master_writ_provisioning.dds" and "provisioning"
            or icon == "/esoui/art/icons/master_writ_enchanting.dds" and "enchanting" or nil
        lines[#lines + 1] = string.format("[InventoryCompanion investigation] Writ: bag=%s slot=%s kind=%s link=%s",
            tostring(writ.bagId), tostring(writ.slotIndex), kind or "other/unidentified", writ.link)
        lines[#lines + 1] = "[InventoryCompanion investigation] Requirement: " .. tostring(GenerateMasterWritBaseText(writ.link))
        if kind then
            local fields = { ZO_LinkHandler_ParseLink(writ.link) }
            local resultId = tonumber(fields[10])
            if resultId and resultId > 0 then
                local candidates = byItemId[resultId] or {}
                lines[#lines + 1] = string.format("[InventoryCompanion investigation] Same-ID candidates: id=%d slots=%d writLevel=%s writQuality=%s",
                    resultId, #candidates, tostring(fields[11]), tostring(fields[12]))
                for _, item in ipairs(candidates) do
                    lines[#lines + 1] = string.format("[InventoryCompanion investigation] Candidate: bag=%s slot=%s count=%s quality=%s level=%s cp=%s link=%s",
                        tostring(item.bagId), tostring(item.slotIndex), tostring(item.count),
                        tostring(GetItemLinkQuality(item.link)), tostring(GetItemLinkRequiredLevel(item.link)),
                        tostring(GetItemLinkRequiredChampionPoints(item.link)), item.link)
                end
            else
                lines[#lines + 1] = "[InventoryCompanion investigation] Result item ID unavailable; no candidate comparison."
            end
        end
    end
    lines[#lines + 1] = "[InventoryCompanion investigation] Same-ID candidates are not proof of a match or readiness."
    local report, reason = this.DiagnosticLog.RecordTestReport(lines)
    if not report then
        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "Writ investigation report could not be saved: " .. tostring(reason), "Writ investigation")
        return
    end
    d(string.format("[InventoryCompanion investigation] Report #%d recorded. /reloadui or log out to save it to disk.",
        report.sequence))
end

function this.Debug()
    this.RunTests("copy autocategory")
end
