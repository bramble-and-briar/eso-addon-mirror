local AFC = AriesFurnitureCatalog
local SavedVariables = {}
AFC.SavedVariables = SavedVariables

-- Add a migration for each new settings version before increasing it.
AFC.SettingsVersion = 3
AFC.CacheVersion = 1
AFC.SettingsName = "AriesFurnitureCatalog_SavedVariables"

AFC.savedVariables = {}
AFC.defaults = {
    settings = {
        inventory = {},
        housingEditor = { ShowHousingInfo = true },
        appearance = {
            MainWindowLeft = -666,
            MainWindowTop = -666,
            ShowListItemTooltip = true,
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

local function MigrateSettings(saved)
    local settings = saved.settings or {}
    local backup = {}
    local function Move(group, keys)
        local target = settings[group] or {}
        for _, key in ipairs(keys) do
            local value = saved[key]
            if value ~= nil then
                backup[key] = value
                if target[key] == nil then
                    target[key] = type(value) == "table" and ZO_DeepTableCopy(value) or value
                end
            end
        end
        settings[group] = target
    end

    Move("appearance", {
        "MainWindowLeft", "MainWindowTop", "MainWindowWidth", "MainWindowHeight", "ShowListItemTooltip",
    })
    Move("sources", {
        "DisplayOnlyFirstTrader", "DisplayOnlyFirstDropSrc", "DisplayShortSrcInfo", "DisplayedSourcesCount",
        "DisplayedHousesSourcesMaxCount", "DisplayedSourceAntiquityColor", "DisplayedSourceTradersColor",
        "DisplayedSourceRequirementColor", "DisplayedSourceRequirementDoneColor", "DisplayAchievementStatus",
        "DisplayedSourceCraftColor", "DisplayedSourceCraftUnknownColor", "DisplayLeadLocations",
        "DisplayRecipeStatus", "DisplayRecipeCharacters", "ShowOneTimeDrops", "DisplayedSourceDropColor",
        "DisplayedSourceTradeBarsColor", "DisplayedSourceTomesColor", "DisplayedSourceCratesColor",
        "DisplayedSourceCrownsColor", "DisplayedSourceHousesColor", "OrderedItems",
    })

    saved.settings = settings
    if next(backup) then
        saved.settingsBackup = backup
        for key in pairs(backup) do saved[key] = nil end
    end
end

local function MigrateAccountData(saved)
    local world = GetWorldName()
    local backup = saved.settingsBackup or {}
    local function Take(key)
        local value = saved[key]
        if value == nil then return end
        backup[key] = value
        if type(value) == "table" then return ZO_DeepTableCopy(value) end
        return value
    end

    local filters = {
        templates = Take("advancedFilterTemplates") or {},
        activeTemplateId = Take("activeAdvancedFilterTemplate"),
        nextTemplateId = Take("nextAdvancedFilterTemplateId"),
    }
    -- Before templates, the active filter was the only copy of the user's choices.
    if #filters.templates == 0 and saved.advancedFilter then
        filters.templates[1] = { id = 1, state = Take("advancedFilter") }
        filters.activeTemplateId = 1
    end

    saved.userData = {
        favorites = Take("favorites"),
        advancedFilters = filters,
    }
    saved.settings.inventory = { InventorySource = Take("InventorySource") }
    saved.settings.housingEditor = {
        ShowHousingInfo = Take("ShowHousingInfo"),
        housingInfoPosition = Take("housingInfoPosition"),
    }
    saved.servers = { [world] = { excludedHouses = Take("ExcludedHouseIds") } }

    -- Reuse the scan in place. It has its own version and can always be rebuilt.
    saved.cache = saved.Data or {}
    saved.cache.version = 1
    saved.Data = nil
    saved.selectedItemId = nil
    saved.advancedFilter = nil
    saved.settingsBackup = backup
    for key in pairs(backup) do saved[key] = nil end
end

local migrations = {
    [2] = MigrateSettings,
    [3] = MigrateAccountData,
}

local function Migrate(saved)
    -- Older builds stored the layout separately from ESO's version.
    local current = saved.schemaVersion
    if current == nil then
        current = saved.version
        if type(current) == "string" then current = tonumber(current) or current end
        if current == nil or (type(current) == "number" and current >= 1 and current < 2) then current = 1 end
    end
    if type(current) ~= "number" or current < 1 or current % 1 ~= 0 or current > AFC.SettingsVersion then
        error(AFC.Name .. ": unsupported SavedVariables version " .. tostring(current))
    end

    -- ESO clears outdated saves, so finish migrations before calling NewAccountWide.
    saved.version = current
    saved.schemaVersion = nil
    for version = current + 1, AFC.SettingsVersion do
        local migrate = assert(migrations[version], AFC.Name .. ": missing migration " .. version)
        migrate(saved)
        saved.version = version
    end
    return current == AFC.SettingsVersion
end

local clearSettingsBackup

function SavedVariables.Initialize()
    local profile, displayName = "Default", GetDisplayName()
    local root = rawget(_G, AFC.SettingsName)
    local account = root and root[profile] and root[profile][displayName]
    local saved = account and account["$AccountWide"]

    clearSettingsBackup = false
    if saved ~= nil then
        local alreadyCurrent = Migrate(saved)
        clearSettingsBackup = alreadyCurrent and saved.settingsBackup ~= nil
    end

    local accountData = ZO_SavedVars:NewAccountWide(
        AFC.SettingsName, AFC.SettingsVersion, nil, AFC.defaults, profile, displayName
    )
    AFC.savedVariables = accountData
    AFC.settings = accountData.settings
    AFC.userData = accountData.userData
    local world = GetWorldName()
    local serverSettings = accountData.servers[world] or {}
    serverSettings.excludedHouses = serverSettings.excludedHouses or {}
    serverSettings.craftCharacters = serverSettings.craftCharacters or {}
    accountData.servers[world] = serverSettings
    AFC.serverSettings = serverSettings

    if accountData.cache.version ~= AFC.CacheVersion then
        accountData.cache = { version = AFC.CacheVersion }
    end
    AFC.cache = accountData.cache

    local sources = AFC.settings.sources
    for key in pairs(AFC.defaults.settings.sources) do
        if key:match("^DisplayedSource.+Color$") then
            sources[key] = ZO_ColorDef:New(sources[key])
        end
    end
end

-- Keep the original values until the next successful UI initialization.
function SavedVariables.OnPlayerActivated()
    if clearSettingsBackup then AFC.savedVariables.settingsBackup = nil end
end
