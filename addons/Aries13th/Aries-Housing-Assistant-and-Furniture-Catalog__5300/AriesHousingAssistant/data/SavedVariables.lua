local AHA = AriesHousingAssistant
local SavedVariables = {}
AHA.SavedVariables = SavedVariables

-- Add a migration for each new settings version before increasing it.
AHA.SettingsVersion = 1
AHA.CacheVersion = 1
AHA.SettingsName = "AriesHousingAssistant_SavedVariables"

AHA.savedVariables = {}
AHA.defaults = {
    settings = {
        inventory = {},
        housingEditor = { ShowHousingInfo = true },
        appearance = {
            MainWindowLeft = -666,
            MainWindowTop = -666,
            ShowListItemTooltip = true,
            ListTemplate = "standard",
            ItemCardBindingMode = "filtered",
        },
        sources = {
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
        },
    },

    userData = {
        favorites = {},
        lists = {},
        advancedFilters = {
            templates = {},
            activeTemplateId = 1,
            nextTemplateId = 2,
        },
    },
    servers = {},
    cache = {},
}

function SavedVariables.Initialize()
    local profile, displayName = "Default", GetDisplayName()
    local root = rawget(_G, AHA.SettingsName)
    local account = root and root[profile] and root[profile][displayName]
    local saved = account and account["$AccountWide"]

    if saved and saved.version and saved.version > AHA.SettingsVersion then
        error(AHA.Name .. ": unsupported SavedVariables version " .. tostring(saved.version))
    end

    local accountData = ZO_SavedVars:NewAccountWide(
        AHA.SettingsName, AHA.SettingsVersion, nil, AHA.defaults, profile, displayName
    )
    AHA.savedVariables = accountData
    AHA.settings = accountData.settings
    AHA.userData = accountData.userData
    local world = GetWorldName()
    local serverSettings = accountData.servers[world] or {}
    serverSettings.excludedHouses = serverSettings.excludedHouses or {}
    serverSettings.craftCharacters = serverSettings.craftCharacters or {}
    accountData.servers[world] = serverSettings
    AHA.serverSettings = serverSettings

    if accountData.cache.version ~= AHA.CacheVersion then
        accountData.cache = { version = AHA.CacheVersion }
    end
    AHA.cache = accountData.cache

    local sources = AHA.settings.sources
    for key in pairs(AHA.defaults.settings.sources) do
        if key:match("^DisplayedSource.+Color$") then
            sources[key] = ZO_ColorDef:New(sources[key])
        end
    end
end
