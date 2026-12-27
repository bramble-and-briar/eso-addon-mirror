-- KelaPadUI (the table, with name and displayName) is created in kpui_core/kpui_constants.lua.

local KelaPadUI = KelaPadUI

-- Optional diagnostics channel.  LibDebugLogger writes to the saved variables
-- file, which is the only way to read add-on output on a gamepad UI where chat
-- text cannot be copied out.  Nil when the library is not installed.
KelaPadUI.log = LibDebugLogger and LibDebugLogger:Create(KelaPadUI.name)

-- The abandoned original add-on installs as the folder "KelaPadUI" and shares
-- the KelaPadUI global (and, before 3.0.2, the kpuiSavedVariables saved
-- variables). Running the two together corrupts settings, so this build stays
-- inert while it is present.
local KELA_LEGACY_ADDON_NAME = "KelaPadUI"
-- The original also assigns the KelaPadUI global. When it loads after this
-- add-on it replaces the table, so the conflict notice below keeps its own
-- references to this add-on's name, log and dialog helper.
local ownName = KelaPadUI.name
local ownLog = KelaPadUI.log
local RegisterGamepadDialog = KelaPadUI.RegisterGamepadDialog

local function KelaLegacyAddonLoaded()
	local manager = GetAddOnManager()
	for i = 1, manager:GetNumAddOns() do
		local name, _, _, _, enabled, state = manager:GetAddOnInfo(i)
		if name == KELA_LEGACY_ADDON_NAME then
			return enabled and state == ADDON_STATE_ENABLED
		end
	end
	return false
end

local function KelaShowLegacyConflictDialog()
	RegisterGamepadDialog("KELA_LEGACY_ADDON_CONFLICT",
	{
		gamepadInfo =
		{
			dialogType = GAMEPAD_DIALOGS.BASIC,
		},
		title =
		{
			text = KELA_LEGACY_CONFLICT_TITLE,
		},
		mainText =
		{
			text = KELA_LEGACY_CONFLICT_MESSAGE,
		},
		buttons =
		{
			[1] =
			{
				text = SI_DIALOG_EXIT,
			},
		},
	})
	-- A failure here must not break the rest of the UI, but it must not vanish either.
	local ok, err = pcall(ZO_Dialogs_ShowGamepadDialog, "KELA_LEGACY_ADDON_CONFLICT")
	if not ok and ownLog then
		ownLog:Error("Could not show the original-add-on notice: %s", tostring(err))
	end
end

local function KelaWarnLegacyAddon()
	if ownLog then
		ownLog:Error(
			"The original KelaPadUI add-on is still installed, so KelaPadUI Enhanced did not start. "
			.. "Delete the KelaPadUI, KelaPadUIBuyingData and KelaPadUIListingData folders, then reload the UI."
		)
	end
	-- Dialogs are unreliable before the gamepad UI exists, so show the notice
	-- once the player is in game.
	EVENT_MANAGER:RegisterForEvent(ownName, EVENT_PLAYER_ACTIVATED, function()
		EVENT_MANAGER:UnregisterForEvent(ownName, EVENT_PLAYER_ACTIVATED)
		zo_callLater(KelaShowLegacyConflictDialog, 2000)
	end)
end

--KelaPadUI scenes
local kelaSetsScene = SCENE_MANAGER:GetScene("kelaSets")
local kelaSetsListFragment = ZO_FadeSceneFragment:New(Kela_Sets_List_Gamepad)
kelaSetsScene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
kelaSetsScene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_RIGHT)
kelaSetsScene:AddFragment(kelaSetsListFragment)
kelaSetsScene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
kelaSetsScene:AddFragment(GAMEPAD_NAV_QUADRANT_2_3_4_BACKGROUND_FRAGMENT)
kelaSetsScene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
kelaSetsScene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
GAMEPAD_TOOLTIPS:AddTooltipInstantScene(GAMEPAD_RIGHT_TOOLTIP, kelaSetsScene)

-----------------------
--Options Root Scene
-----------------------
KelaPadUI.OptionsRootScene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
KelaPadUI.OptionsRootScene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_OPTIONS)
KelaPadUI.OptionsRootScene:AddFragment(FRAME_EMOTE_FRAGMENT_SYSTEM)
KelaPadUI.OptionsRootScene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
KelaPadUI.OptionsRootScene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
KelaPadUI.OptionsRootScene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
KelaPadUI.OptionsRootScene:AddFragment(KelaPadUI.OptionsFragment)
KelaPadUI.OptionsRootScene:AddFragment(KelaPadUI.Options:GetHeaderFragment())

function KelaPadUI.SetupTooltips()
	local tooltipLeft = GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_LEFT_TOOLTIP)
	local tooltipRight = GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_RIGHT_TOOLTIP)	

	KelaPadUI.RedefineTooltipStyles()

	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_LEFT_TOOLTIP.control:ClearAnchors()
	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_LEFT_TOOLTIP.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 535, 53) 
	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_LEFT_TOOLTIP.control:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, 535, -125) 
	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_LEFT_TOOLTIP.control:SetWidth(KelaPadUI.TooltipSize.WIDTH)

	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_RIGHT_TOOLTIP.control:ClearAnchors()
	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_RIGHT_TOOLTIP.control:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -10, 53) 
	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_RIGHT_TOOLTIP.control:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -10, -125) 
	GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_RIGHT_TOOLTIP.control:SetWidth(KelaPadUI.TooltipSize.WIDTH)
	
	KelaPadUI.GamepadTooltips.tooltips.KPUI_GAMEPAD_RIGHT_TOOLTIP.control:ClearAnchors()
	KelaPadUI.GamepadTooltips.tooltips.KPUI_GAMEPAD_RIGHT_TOOLTIP.control:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -10, 53) 
	KelaPadUI.GamepadTooltips.tooltips.KPUI_GAMEPAD_RIGHT_TOOLTIP.control:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -10, -125) 		
	KelaPadUI.GamepadTooltips.tooltips.KPUI_GAMEPAD_RIGHT_TOOLTIP.control:SetWidth(KelaPadUI.TooltipSize.WIDTH)		
	
	LOOT_WINDOW_GAMEPAD.control:ClearAnchors()
	LOOT_WINDOW_GAMEPAD.control:SetAnchor(TOPRIGHT, GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_RIGHT_TOOLTIP.control, TOPLEFT, -5, 0) 
	LOOT_WINDOW_GAMEPAD.control:SetAnchor(BOTTOMRIGHT, GAMEPAD_TOOLTIPS.tooltips.GAMEPAD_RIGHT_TOOLTIP.control, BOTTOMLEFT, -5, 0) 
	LOOT_WINDOW_GAMEPAD.control:SetWidth(520)		
	


	KelaPadUI.ReplaceTooltips (tooltipLeft)
	KelaPadUI.ReplaceTooltips (tooltipRight)


	-- Core builds this table before add-ons change ZO_TOOLTIP_STYLES, so rebuild it
	-- here for the core crafting tooltip consumer.
	ZO_CRAFTING_TOOLTIP_STYLES = ZO_DeepTableCopy(ZO_TOOLTIP_STYLES)
	for key,value in pairs(ZO_CRAFTING_TOOLTIP_STYLES) do
		value["horizontalAlignment"] = TEXT_ALIGN_CENTER

		if key ~= "topSection" then
			value["layoutPrimaryDirectionCentered"] = true
		end
	end

end



-- Saved variables moved in 3.0.2 from kpuiSavedVariables, the original
-- add-on's name, to KelaPadUIEnhanced_SV, a name only this add-on uses (ESOUI's
-- rules ask for one). The manifest still declares the old name so an upgrade
-- loads it. The table itself moves, so nothing is copied or lost, and clearing
-- the old name means the next save writes the data once, under the new name.
-- A new table that already holds data wins (an upgrade, a downgrade and an
-- upgrade again).
local function MigrateSavedVariables()
	if type(kpuiSavedVariables) ~= "table" then
		return
	end
	if type(KelaPadUIEnhanced_SV) ~= "table" or next(KelaPadUIEnhanced_SV) == nil then
		KelaPadUIEnhanced_SV = kpuiSavedVariables
	end
	kpuiSavedVariables = nil
end

local function KelaPadUI_OnLoaded(eventType, addonName)
	if addonName ~= ownName then return end
	EVENT_MANAGER:UnregisterForEvent(ownName, EVENT_ADD_ON_LOADED)

	if KelaLegacyAddonLoaded() then
		KelaWarnLegacyAddon()
		return
	end

	-- Registered first so an error in a later setup call cannot leave /pledges and /pledge dead.
	-- The legacy-conflict return above skips them on purpose: the add-on does not initialize then.
	KelaPadUI.RegisterPledgeCommands()

	MigrateSavedVariables()
	KelaPadUI.InitializeSettings()

	KelaPadUI.SetupMainMenuHeader()

	local function IsFeatureEnabled(settingId)
		return KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, settingId)
	end

	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_ANTIQUITY_LEADS) then
		KelaPadUI.SetupAntiquityLeadInfo()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_TRAIT_RESEARCH_ENABLED) then
		KelaPadUI.SetupTraitResearch()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_GAMEPAD_FILTERS) then
		KelaPadUI.SetupAntiquityFilters()
		KelaPadUI.SetupMenuFilters()
		KelaPadUI.SetupRecipeFilters()
		KelaPadUI.SetupAchievementFilters()
	end
	-- Alchemy and enchanting favorites and the Products screen; they do not need the filters.
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_CRAFT_FAVORITES) then
		KelaPadUI.SetupAlchemyFavorites()
		KelaPadUI.SetupEnchantingFavorites()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FIXES_BG_U51) then
		KelaPadUI.SetupBaseGameFixes()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FIXES_GROUP_MENU) then
		KelaPadUI.SetupGroupMenuFix()
	end

	KelaPadUI.SetsList:SetMasterSetsList()

	local hasTradingProvider = TamrielTradeCentre ~= nil or ArkadiusTradeTools ~= nil or MasterMerchant ~= nil
	if hasTradingProvider and IsFeatureEnabled(KelaPadUI.Setting.PANEL_TRADE_ENABLED) then
		KelaPadUI.InitializeTradingHistory()
		KelaPadUI.SetupTradingHouse()
		KelaPadUI.SetupCraftingStation()
	end

	-- Extra functions added
	KelaPadUI.SetupTooltips()
	KelaPadUI.SetupPS5ButtonMap()
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_COMPANION) then
		KelaPadUI.SetupCompanionInfo()
		KelaPadUI.SetupCompanionCollections()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_DUNGEON_FINDER) then
		KelaPadUI.SetupDungeonFinder()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_TOME_CLAIM) then
		KelaPadUI.SetupTomeClaim()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_CHAT_TOOLS) then
		KelaPadUI.SetupChatTools()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_MAP_RALLY) then
		KelaPadUI.SetupMapRally()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_MAIN_MENU_SHORTCUTS) then
		KelaPadUI.SetupMainMenuShortcuts()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_MAIN_MENU_DASHBOARD) then
		KelaPadUI.SetupMainMenuDashboard()
	end
	-- Always set up: each menu entry checks its setting whenever the menu is built.
	KelaPadUI.SetupCharacterKnowledge()
	KelaPadUI.SetupCollectiblesTracker()
	KelaPadUI.SetupRaidificator()
	KelaPadUI.SetupFightStats()
	-- Always set up: each category checks its setting, so the toggle needs no reload.
	KelaPadUI.SetupAccountSettings()
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_ACTIONBAR_ENABLED) then
		KelaPadUI.SetupActionBar()
	end
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_ACTIONBAR_GCD_ENABLED) then
		KelaPadUI.SetupGCDBar()
	end
	-- Always set up: it does nothing while the shift is 0.
	KelaPadUI.SetupResourceBars()
	KelaPadUI.SetupHudPreview()
	if IsFeatureEnabled(KelaPadUI.Setting.PANEL_FEATURES_PA_JUNK) then
		KelaPadUI.SetupPAJunk()
	end
	-- /keladiag exists only when kpui_diag.lua is enabled (/pledges and /pledge are registered at the top).
	if KelaPadUI.RegisterDiagnosticsCommand then
		KelaPadUI.RegisterDiagnosticsCommand()
	end
end

EVENT_MANAGER:RegisterForEvent(ownName, EVENT_ADD_ON_LOADED, KelaPadUI_OnLoaded)
