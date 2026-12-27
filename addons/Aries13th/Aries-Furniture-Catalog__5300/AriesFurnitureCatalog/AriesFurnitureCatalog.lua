AriesFurnitureCatalog = AriesFurnitureCatalog or {}
local AriesFurnitureCatalog = AriesFurnitureCatalog

AriesFurnitureCatalog.Name = "AriesFurnitureCatalog"
AriesFurnitureCatalog.Author = "Aries13th"
AriesFurnitureCatalog.Version = '0.8.1'
-- Settings schema, independent of the add-on release. New defaults need no version bump.
AriesFurnitureCatalog.SettingsVersion = 1.105
AriesFurnitureCatalog.SettingsName = "AriesFurnitureCatalog_SavedVariables"

AriesFurnitureCatalog.savedVariables = {}
AriesFurnitureCatalog.defaults = {
    -- UI
	MainWindowLeft = -666,
	MainWindowTop = -666,
	ShowListItemTooltip = true,
	ShowHousingInfo = true,
	ExcludedHouseIds = {},

	-- Data
	favorites = {},
	selectedItemId = nil,
	advancedFilter = nil,
	advancedFilterTemplates = {},
	activeAdvancedFilterTemplate = 1,
	nextAdvancedFilterTemplateId = 2,

	DisplayOnlyFirstTrader = false,
	DisplayOnlyFirstDropSrc = false,
	DisplayShortSrcInfo = true,
	DisplayedSourcesCount = 2,
	DisplayedHousesSourcesMaxCount = 3,
	DisplayedSourceAntiquityColor = ZO_ColorDef:New("42aaff"),
	DisplayedSourceTradersColor = ZO_ColorDef:New("ffa51f"),
	DisplayedSourceRequirementColor = ZO_ColorDef:New("dcd822"),
	DisplayedSourceRequirementDoneColor = ZO_ColorDef:New("50ab59"),
	DisplayAchievementStatus = true,
	DisplayedSourceCraftColor = ZO_ColorDef:New("ffffff"),
	DisplayedSourceCraftUnknownColor = ZO_ColorDef:New("bb4444"),
	DisplayLeadLocations = true,
	DisplayRecipeStatus = true,
	DisplayRecipeCharacters = true,
	ShowOneTimeDrops = false,
	DisplayedSourceDropColor = ZO_ColorDef:New("b15124"),
	DisplayedSourceTradeBarsColor = ZO_ColorDef:New("c98114"),
	DisplayedSourceTomesColor = ZO_ColorDef:New("dea2ca"),
	DisplayedSourceCratesColor = ZO_ColorDef:New("8738ca"),
	DisplayedSourceCrownsColor = ZO_ColorDef:New("aaaaaa"),
	DisplayedSourceHousesColor = ZO_ColorDef:New("6df207"),

	-- Order
	OrderedItems = {
		"antiquity",
		"traders",
		"craft",
		"drop",
		"drop_bundles",
		"trade_bars_tomes_crates",
		"crowns",
		"houses",
	},
}
AriesFurnitureCatalog.globals = {
}


function AriesFurnitureCatalog.OnPlayerActivated(eventCode)
    EVENT_MANAGER:UnregisterForEvent(AriesFurnitureCatalog.Name, eventCode)

    AriesFurnitureCatalog.Inventory.Init()
    AriesFurnitureCatalog.Data.Init()
    AriesFurnitureCatalog.Menu.Init()
    AriesFurnitureCatalog.GUI.Init()
    AriesFurnitureCatalog.GUI.HousingInfo.Init()
end

local function LoadAccountSettings()
    local addon = AriesFurnitureCatalog
    local profile, displayName = "Default", GetDisplayName()
    local root = _G[addon.SettingsName]
    local account = root and root[profile] and root[profile][displayName]
    local saved = account and account["$AccountWide"]
    local version = addon.SettingsVersion

    -- ESO clears older tables before applying defaults. All existing schemas are
    -- compatible. Migrate future renamed or restructured fields here before stamping.
    if type(saved) == "table" then
        version = math.max(tonumber(saved.version) or 0, version)
        saved.version = version
    end
    return ZO_SavedVars:NewAccountWide(addon.SettingsName, version, nil, addon.defaults, profile, displayName)
end

function AriesFurnitureCatalog.Init()
	AriesFurnitureCatalog.savedVariables = LoadAccountSettings()
	AriesFurnitureCatalog.savedVariables.DisplayedSourceAntiquityColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceAntiquityColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceTradersColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceTradersColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementDoneColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementDoneColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftUnknownColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftUnknownColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceDropColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceDropColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceTradeBarsColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceTradeBarsColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceTomesColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceTomesColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceCratesColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceCratesColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceCrownsColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceCrownsColor)
	AriesFurnitureCatalog.savedVariables.DisplayedSourceHousesColor = ZO_ColorDef:New(AriesFurnitureCatalog.savedVariables.DisplayedSourceHousesColor)

    -- init modules
    EVENT_MANAGER:RegisterForEvent(AriesFurnitureCatalog.Name, EVENT_ACHIEVEMENT_AWARDED, AriesFurnitureCatalog.Data.OnAchievementAwarded)
    EVENT_MANAGER:RegisterForEvent(AriesFurnitureCatalog.Name, EVENT_PLAYER_ACTIVATED, AriesFurnitureCatalog.OnPlayerActivated)

    -- init slash commands
    SLASH_COMMANDS["/afc"] = AriesFurnitureCatalog.GUI.ToggleMainWindow
end

local function OnAddOnLoaded(eventCode, name)
    if (name == AriesFurnitureCatalog.Name) then
		EVENT_MANAGER:UnregisterForEvent(AriesFurnitureCatalog.Name, eventCode)
	    AriesFurnitureCatalog.Init()
    end
end

EVENT_MANAGER:RegisterForEvent(AriesFurnitureCatalog.Name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
