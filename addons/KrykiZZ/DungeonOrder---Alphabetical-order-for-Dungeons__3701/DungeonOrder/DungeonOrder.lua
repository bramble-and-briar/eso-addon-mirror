local ADDON_NAME = "DungeonOrder"

local DUNGEON_ACTIVITY_TYPES =
{
    LFG_ACTIVITY_DUNGEON,
    LFG_ACTIVITY_MASTER_DUNGEON,
}

local DLC_NAME_COLOR = ZO_ColorDef:New("D9A441")
local originalNames = setmetatable({}, { __mode = "k" })
local searchText = ""
local settings
local dlcHighlightEnabled
local defaults =
{
    searchEnabled = true,
    dlcHighlightEnabled = true,
}

local function CompareLocationsByName(left, right)
    local leftName = left:GetRawName()
    local rightName = right:GetRawName()
    local leftSortName = zo_strlower(leftName)
    local rightSortName = zo_strlower(rightName)

    if leftSortName == rightSortName then
        return leftName < rightName
    end

    return leftSortName < rightSortName
end

local function IsDlcDungeon(location)
    if not location:IsSpecificEntryType() then
        return false
    end

    local requiredCollectibleId = GetRequiredActivityCollectibleId(location:GetId())
    return requiredCollectibleId ~= 0
        and GetCollectibleCategoryType(requiredCollectibleId) == COLLECTIBLE_CATEGORY_TYPE_DLC
end

local function ApplyDlcNameColor(location)
    if not IsDlcDungeon(location) then
        return
    end

    local names = originalNames[location]
    if not names then
        names =
        {
            keyboard = location:GetNameKeyboard(),
            gamepad = location:GetNameGamepad(),
        }
        originalNames[location] = names
    end

    location:SetNameKeyboard(DLC_NAME_COLOR:Colorize(names.keyboard))
    location:SetNameGamepad(DLC_NAME_COLOR:Colorize(names.gamepad))
end

local function RefreshDungeonLocations()
    for _, activityType in ipairs(DUNGEON_ACTIVITY_TYPES) do
        local locations = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activityType)
        if locations then
            table.sort(locations, CompareLocationsByName)

            if dlcHighlightEnabled then
                for _, location in ipairs(locations) do
                    ApplyDlcNameColor(location)
                end
            end
        end
    end
end

local function DoesLocationMatchSearch(location)
    local locationName = zo_strlower(location:GetRawName())
    return string.find(locationName, searchText, 1, true) ~= nil
end

local function GetFilteredLocations(locations)
    local filteredLocations = {}

    for _, location in ipairs(locations) do
        if DoesLocationMatchSearch(location) then
            table.insert(filteredLocations, location)
        end
    end

    return filteredLocations
end

local function InitializeKeyboardSearch()
    local dungeonFinder = DUNGEON_FINDER_KEYBOARD
    if not dungeonFinder then
        return
    end
    local listSection = dungeonFinder.listSection

    local searchBackdrop = WINDOW_MANAGER:CreateControlFromVirtual(
        "DungeonOrderSearch",
        dungeonFinder.control,
        "ZO_SingleLineEditBackdrop_Keyboard"
    )
    searchBackdrop:SetDimensions(580, 32)
    searchBackdrop:SetAnchor(TOPLEFT, dungeonFinder.control, TOPLEFT, 10, 0)

    local searchEdit = WINDOW_MANAGER:CreateControlFromVirtual(
        "DungeonOrderSearchEdit",
        searchBackdrop,
        "ZO_DefaultEditForBackdrop"
    )
    searchEdit:SetDefaultText(GetString(SI_ENTER_KEYWORD_SEARCH_EDIT_DEFAULT))

    listSection:ClearAnchors()
    listSection:SetAnchor(TOPLEFT, dungeonFinder.control, TOPLEFT, 0, 40)
    listSection:SetAnchor(BOTTOMRIGHT, dungeonFinder.control, BOTTOMRIGHT, 0, -100)

    local originalRefreshView = dungeonFinder.RefreshView
    dungeonFinder.RefreshView = function(self, ...)
        if searchText == "" then
            return originalRefreshView(self, ...)
        end

        local originalLocations = {}
        for _, activityType in ipairs(DUNGEON_ACTIVITY_TYPES) do
            local locations = ZO_ACTIVITY_FINDER_ROOT_MANAGER.sortedLocationsData[activityType]
            originalLocations[activityType] = locations
            ZO_ACTIVITY_FINDER_ROOT_MANAGER.sortedLocationsData[activityType] = GetFilteredLocations(locations)
        end

        local success, errorMessage = pcall(originalRefreshView, self, ...)

        for _, activityType in ipairs(DUNGEON_ACTIVITY_TYPES) do
            ZO_ACTIVITY_FINDER_ROOT_MANAGER.sortedLocationsData[activityType] = originalLocations[activityType]
        end

        if not success then
            error(errorMessage)
        end
    end

    searchEdit:SetHandler("OnTextChanged", function(editBox)
        searchText = zo_strlower(editBox:GetText())
        dungeonFinder:RefreshView()
    end)

    searchBackdrop:SetHidden(listSection:IsHidden())
    ZO_PreHookHandler(listSection, "OnShow", function()
        searchBackdrop:SetHidden(false)
    end)
    ZO_PreHookHandler(listSection, "OnHide", function()
        searchBackdrop:SetHidden(true)
    end)
end

local function HandleSettingsCommand(arguments)
    local option, value = arguments:lower():match("^%s*(%S+)%s+(%S+)%s*$")
    local key
    if option == "search" then
        key = "searchEnabled"
    elseif option == "dlc" then
        key = "dlcHighlightEnabled"
    end

    if key and (value == "on" or value == "off") then
        settings[key] = value == "on"
        d("DungeonOrder: " .. option .. " = " .. value .. ". Use /reloadui to apply.")
        return
    end

    local searchStatus = settings.searchEnabled and "on" or "off"
    local dlcStatus = settings.dlcHighlightEnabled and "on" or "off"
    d("DungeonOrder saved settings: search = " .. searchStatus .. ", dlc = " .. dlcStatus)
    d("Commands: /dungeonorder search on|off, /dungeonorder dlc on|off")
end

local function InitializeSettingsPanel()
    local menu = LibAddonMenu2
    if not menu then
        return
    end

    local isRussian = GetCVar("language.2") == "ru"
    local panelName = "DungeonOrderSettings"
    menu:RegisterAddonPanel(panelName, {
        type = "panel",
        name = ADDON_NAME,
        registerForDefaults = true,
        registerForRefresh = true,
    })
    menu:RegisterOptionControls(panelName, {
        {
            type = "checkbox",
            name = isRussian and "Поиск по названию" or "Search by dungeon name",
            default = defaults.searchEnabled,
            getFunc = function() return settings.searchEnabled end,
            setFunc = function(enabled) settings.searchEnabled = enabled end,
            requiresReload = true,
        },
        {
            type = "checkbox",
            name = isRussian and "Подсветка DLC-подземелий" or "Highlight DLC dungeons",
            default = defaults.dlcHighlightEnabled,
            getFunc = function() return settings.dlcHighlightEnabled end,
            setFunc = function(enabled) settings.dlcHighlightEnabled = enabled end,
            requiresReload = true,
        },
    })
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    settings = ZO_SavedVars:NewAccountWide("DungeonOrderSavedVariables", 1, nil, defaults)
    dlcHighlightEnabled = settings.dlcHighlightEnabled
    SLASH_COMMANDS["/dungeonorder"] = HandleSettingsCommand
    InitializeSettingsPanel()

    RefreshDungeonLocations()
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnUpdateLocationData", RefreshDungeonLocations)
    if settings.searchEnabled then
        InitializeKeyboardSearch()
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
