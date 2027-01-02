InventoryCompanion = {
    Name = "InventoryCompanion",
	DisplayName = "Inventory Companion",
    Author = "@Tim-P",
    Version = "1.11.3",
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
    this.TrackingSnapshot.UpdateConsumers()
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
    this.Changes.Announce("AllPanelsHidden")
end

------------------------------------------------------------------
-- Debug Routines
------------------------------------------------------------------
SLASH_COMMANDS["/icclearoverrides"] = function()
    local modeText = ""
    local profile, customGroups = this.GetSettingsProfile(), {}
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
    
    this.Changes.Announce("Groups")
    this.Changes.Announce("TrackedList")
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
function this.Debug()
    this.RunTests("copy autocategory")
end
