AriesFurnitureCatalog = AriesFurnitureCatalog or {}
AriesFurnitureCatalog.Data = AriesFurnitureCatalog.Data or {}
local AFC = AriesFurnitureCatalog
local Data = AriesFurnitureCatalog.Data
local LCK = LibCharacterKnowledge

Data.vars = {}

function Data.IsAchievementComplete(achievementId)
    if type(achievementId) ~= "number" or achievementId <= 0 then
        return false
    end

    local lmaa = LibMultiAccountAchievements
    if lmaa and type(lmaa.IsAchievementComplete) == "function" then
        if type(lmaa.GetCharacters) == "function" then
            local success, characters = pcall(lmaa.GetCharacters, true, true)
            if success and type(characters) == "table" then
                for _, character in ipairs(characters) do
                    local characterId = character[1]
                    if characterId then
                        local checked, completed = pcall(lmaa.IsAchievementComplete, characterId, achievementId)
                        if checked and completed == true then
                            return true
                        end
                    end
                end
            end
        end
    end

    if type(IsAchievementComplete) == "function" then
        local success, completed = pcall(IsAchievementComplete, achievementId)
        return success and completed == true
    end
    return false
end

Data.MainLabels = {
    CRAFT = 0,
    REQUIREMENT = 1,
    DROP = 2,
    ANTIQUITY = 3,
    TRADERS = 4,
    CROWNS = 5,
    CRATES = 6,
    HOUSES = 7,
}


local getItemTag = GetItemLinkItemTagInfo or GetItemLinkItemTagDescription

local function ReadFurnitureTags(link)
    local tags = {}
    for i = 1, GetItemLinkNumItemTags(link) do
        local description = getItemTag(link, i)
        if description then
            local tag = description:match("^%s*(.-)%s*$")
            if tag ~= "" then
                tag = zo_strformat("<<C:1>>", tag)
                if tag:find("%S") then tags[tag] = true end
            end
        end
    end
    return tags
end

-- Theme 0 is the housing editor's "All styles" option.
local ALL_STYLES_THEME = 0

local function BaseStyleName(theme)
    if not theme or theme == ALL_STYLES_THEME then return end
    local name = GetString("SI_FURNITURETHEMETYPE", theme)
    if not name or name == "" then
        name = GetString(SI_NAME__AFC__STYLE_UNSPECIFIED)
    end
    return "[" .. GetString(SI_NAME__AFC__STYLE_BASE) .. "] " .. zo_strformat("<<C:1>>", name)
end

local function CollectFurnitureStyles(item, names)
    if not item.styles then
        -- Source-only entries did not go through the furniture scan.
        local _, _, theme = GetFurnitureDataInfo(GetItemLinkFurnitureDataId(item.link))
        item.styles = { theme }
    end
    local theme = item.styles[1]
    if theme == ALL_STYLES_THEME then
        item.styles[1] = nil
    elseif theme and not names[theme] then
        names[theme] = BaseStyleName(theme)
    end

    local additional = Data.ItemAdditionalStyles[item.id]
    if not additional then return end
    for _, styleId in ipairs(additional) do
        local style = Data.Consts.AdditionalStyles[styleId]
        if style then
            local id = style.group_id * 1000 + styleId
            item.styles[#item.styles + 1] = id
            if not names[id] then
                names[id] = "[" .. GetString(_G[style.group_name]) .. "] " .. GetString(_G[style.name])
            end
        end
    end
end

function Data.InitFinish()
    for itemId, v in pairs(Data.Craft) do
        if ((itemId ~= 189498)) then
            if Data.vars.AllItems[itemId] == nil then
                local link = Data.GetItemLink(itemId)
                Data.vars.AllItems[itemId] = {
                    link = link,
                    name = GetItemLinkName(link),
                    labels = {},
                }
            end
            Data.vars.AllItems[itemId].bp = v
            Data.vars.AllItems[itemId].labels[Data.MainLabels.CRAFT] = true
            Data.vars.AllItems[itemId].unknown = false
        else
            Data.Craft[itemId] = nil
        end
    end
    for itemId, v in pairs(Data.Req) do
        if Data.vars.AllItems[itemId] == nil then
            local link = Data.GetItemLink(itemId)
            Data.vars.AllItems[itemId] = {
                link = link,
                name = GetItemLinkName(link),
                labels = {},
            }
        end
        Data.vars.AllItems[itemId].req_a = v[1]
        Data.vars.AllItems[itemId].req_q = v[2]
        Data.vars.AllItems[itemId].unknown = false
        Data.vars.AllItems[itemId].labels[Data.MainLabels.REQUIREMENT] = true
    end
    for dt, dt_v in pairs(Data.Drop) do
        for itemId, v in pairs(dt_v) do
            if Data.vars.AllItems[itemId] == nil then
                local link = Data.GetItemLink(itemId)
                Data.vars.AllItems[itemId] = {
                    link = link,
                    name = GetItemLinkName(link),
                    labels = {},
                }
            end
            if Data.vars.AllItems[itemId].drop == nil then
                Data.vars.AllItems[itemId].drop = {}
            end
            Data.vars.AllItems[itemId].drop[dt] = v
            Data.vars.AllItems[itemId].labels[Data.MainLabels.DROP] = true
            Data.vars.AllItems[itemId].unknown = false
        end
    end
    for i, itemId in pairs(Data.Ant) do
        if Data.vars.AllItems[itemId] == nil then
            local link = Data.GetItemLink(itemId)
            Data.vars.AllItems[itemId] = {
                link = link,
                name = GetItemLinkName(link),
                labels = {},
            }
        end
        Data.vars.AllItems[itemId].ant = true
        Data.vars.AllItems[itemId].labels[Data.MainLabels.ANTIQUITY] = true
        Data.vars.AllItems[itemId].unknown = false
    end
    for st, st_v in pairs(Data.Sell) do
        for itemId, v in pairs(st_v) do
            if Data.vars.AllItems[itemId] == nil then
                local link = Data.GetItemLink(itemId)
                Data.vars.AllItems[itemId] = {
                    link = link,
                    name = GetItemLinkName(link),
                    labels = {},
                }
            end
            if Data.vars.AllItems[itemId].sell == nil then
                Data.vars.AllItems[itemId].sell = {}
            end
            Data.vars.AllItems[itemId].sell[st] = v
            if st == "crowns" then
                Data.vars.AllItems[itemId].labels[Data.MainLabels.CROWNS] = true
            elseif st == "trade_bars" then
                Data.vars.AllItems[itemId].labels[Data.MainLabels.CRATES] = true
            else
                Data.vars.AllItems[itemId].labels[Data.MainLabels.TRADERS] = true
            end
            Data.vars.AllItems[itemId].unknown = false
        end
    end
    for itemId, v in pairs(Data.Crates) do
        if Data.vars.AllItems[itemId] == nil then
            local link = Data.GetItemLink(itemId)
            Data.vars.AllItems[itemId] = {
                link = link,
                name = GetItemLinkName(link),
                labels = {},
            }
        end
        Data.vars.AllItems[itemId].crates = v
        Data.vars.AllItems[itemId].labels[Data.MainLabels.CRATES] = true
        Data.vars.AllItems[itemId].unknown = false
    end
    for itemId, v in pairs(Data.Houses) do
        if Data.vars.AllItems[itemId] == nil then
            local link = Data.GetItemLink(itemId)
            Data.vars.AllItems[itemId] = {
                link = link,
                name = GetItemLinkName(link),
                labels = {},
            }
        end
        Data.vars.AllItems[itemId].houses = v
        Data.vars.AllItems[itemId].labels[Data.MainLabels.HOUSES] = true
        Data.vars.AllItems[itemId].unknown = false
    end
    local bundles = {}
    for itemId, v in pairs(Data.Bundles) do
        if Data.vars.AllItems[itemId] == nil then
            local link = Data.GetItemLink(itemId)
            Data.vars.AllItems[itemId] = {
                link = link,
                name = GetItemLinkName(link),
                labels = {},
            }
        end
        Data.vars.AllItems[itemId].bundles = {}
        Data.vars.AllItems[itemId].unknown = false
        for i, bundle_id in pairs(v) do
            local b = Data.Consts.Bundles[bundle_id]
            if b.src_type == "crowns" then
                Data.vars.AllItems[itemId].labels[Data.MainLabels.CROWNS] = true
            elseif b.src_type == "gold" then
                Data.vars.AllItems[itemId].labels[Data.MainLabels.TRADERS] = true
            elseif b.src_type == "tomes" then
                Data.vars.AllItems[itemId].labels[Data.MainLabels.CRATES] = true
            else
                Data.vars.AllItems[itemId].labels[Data.MainLabels.DROP] = true
            end
            if bundles[b.src_type] == nil then
                bundles[b.src_type] = {}
            end
            if bundles[b.src_type][itemId] == nil then
                bundles[b.src_type][itemId] = {}
            end
            table.insert(bundles[b.src_type][itemId], bundle_id)
            if Data.vars.AllItems[itemId].bundles[b.src_type] == nil then
                Data.vars.AllItems[itemId].bundles[b.src_type] = {}
            end
            table.insert(Data.vars.AllItems[itemId].bundles[b.src_type], bundle_id)
        end
    end
    Data.Bundles = bundles

    for i, itemId in pairs(Data.Skip) do
        Data.vars.AllItems[itemId] = nil
    end

    Data.vars.ItemsByAchievementId = {}
    local examples = {}
    local tagNames = {}
    local styleNames = {}
    for itemId, item in pairs(Data.vars.AllItems) do
        -- Some source records were added after the initial furniture scan.
        item.id = itemId
        -- Pick a stable example for each subcategory during the existing catalog pass.
        local sub = item.subcategoryId
        if sub and sub > 0 and not item.unknown and (not examples[sub] or itemId < examples[sub].id) then
            examples[sub] = item
        end
        CollectFurnitureStyles(item, styleNames)
        item.tags = item.tags or ReadFurnitureTags(item.link)
        for tag in pairs(item.tags) do tagNames[tag] = true end

        -- req_a == 1 is the ESO Plus sentinel, not an achievement ID.
        if item.req_a and item.req_a > 1 then
            item.req_a_completed = Data.IsAchievementComplete(item.req_a)
            Data.vars.ItemsByAchievementId[item.req_a] = Data.vars.ItemsByAchievementId[item.req_a] or {}
            table.insert(Data.vars.ItemsByAchievementId[item.req_a], itemId)
        end
    end

    Data.vars.SubcategoryIcons = {}
    for sub, item in pairs(examples) do
        Data.vars.SubcategoryIcons[sub] = GetItemLinkIcon(item.link)
    end
    Data.vars.FurnitureStyles = styleNames
    Data.vars.FurnitureTags = {}
    for tag in pairs(tagNames) do table.insert(Data.vars.FurnitureTags, tag) end
    table.sort(Data.vars.FurnitureTags)

    -- presort
    local sortedItems = {}
    for key, item in pairs(Data.vars.AllItems) do
        table.insert(sortedItems, item)
    end
    table.sort(sortedItems, function(a, b)
        return string.lower(a.name) < string.lower(b.name)
    end)
    Data.vars.ItemsNameSort = {}
    for sortIndex, item in pairs(sortedItems) do
        Data.vars.ItemsNameSort[item.id] = sortIndex
    end
    Data.InitRecipeKnowledge()
    CALLBACK_MANAGER:FireCallbacks("AriesFurnitureCatalog_DataReady")
end


function Data.InitStep()
    local max = math.min(Data.vars.InitScannedItems + 1000, Data.vars.InitMaxScannedItems)
    for itemId = Data.vars.InitScannedItems + 1, max do
        local itemLink = Data.GetItemLink(itemId)
        local name = GetItemLinkName(itemLink)
        if name ~= "" then
            if IsItemLinkPlaceableFurniture(itemLink) then
                local info = Data.GetFurnitureDetails(GetItemLinkFurnitureDataId(itemLink), itemLink)
                local itemPrice = Data.GetTTCPrice(itemLink) or -1
                Data.vars.AllItems[itemId] = {
                    name = name,
                    link = itemLink,
                    id = itemId,
                    labels = {},
                    unknown = true,
                    limitType = info['limitType'],
                    categoryId = info['categoryId'],
                    subcategoryId = info['subcategoryId'],
                    category = info['category'],
                    subcategory = info['subcategory'],
                    tags = info.tags,
                    styles = { info.theme },
                    ttcPrice = itemPrice,
                }
            end
        end
    end
    Data.vars.InitScannedItems = max
    if max == Data.vars.InitMaxScannedItems then
        AriesFurnitureCatalog.savedVariables.Data.LastUpdateVersion = GetAPIVersion()
        AriesFurnitureCatalog.savedVariables.Data.ItemsScanResult = {}
        for itemId, item in pairs(Data.vars.AllItems) do
            AriesFurnitureCatalog.savedVariables.Data.ItemsScanResult[itemId] = {
                name = item.name,
                link = item.link,
                id = item.id,
                labels = {},
                unknown = item.unknown,
                categoryId = item.categoryId,
                subcategoryId = item.subcategoryId,
                category = item.category,
                subcategory = item.subcategory,
            }
        end
        zo_callLater(Data.InitFinish, 10)
    else
        zo_callLater(Data.InitStep, 10)
    end
end


function Data.Init()
    Data.vars.FurnitureTags = nil
    Data.vars.FurnitureStyles = nil
    Data.vars.InitScannedItems = 0
    Data.vars.InitMaxScannedItems = 350000
    AriesFurnitureCatalog.savedVariables.Data = AriesFurnitureCatalog.savedVariables.Data or {}
    local apiVersion = GetAPIVersion()
    if (AriesFurnitureCatalog.savedVariables.Data.LastUpdateVersion and (AriesFurnitureCatalog.savedVariables.Data.LastUpdateVersion == apiVersion)) then
        Data.vars.AllItems = {}
        for itemId, item in pairs(AriesFurnitureCatalog.savedVariables.Data.ItemsScanResult) do
            local link = item.link or Data.GetItemLink(itemId)
            local info = Data.GetFurnitureDetails(GetItemLinkFurnitureDataId(link), link)
            local itemPrice = Data.GetTTCPrice(link) or -1
            Data.vars.AllItems[itemId] = {
                name = item.name,
                link = link,
                id = item.id,
                labels = {},
                unknown = item.unknown,
                limitType = info['limitType'],
                categoryId = info['categoryId'],
                subcategoryId = info['subcategoryId'],
                category = info['category'],
                subcategory = info['subcategory'],
                tags = info.tags,
                styles = { info.theme },
                ttcPrice = itemPrice,
            }
        end
        Data.vars.InitScannedItems = Data.vars.InitMaxScannedItems
        zo_callLater(Data.InitFinish, 10)
    else
        Data.vars.AllItems = {}
        zo_callLater(Data.InitStep, 10)
    end
end

function Data.GetAllItems()
    if Data.IsDataReady() then
        local t = {}
        for itemId, item in pairs(Data.vars.AllItems) do
            if (item.unknown == false) then
                item['id'] = itemId
                table.insert(t, item)
            end
        end
        return t
    end
    return {}
end

function Data.CheckItemUnderFilter(item, filters)
    if not item then return false end
    if filters.Search and not string.find(string.lower(item.name), filters.searchLower, 1, true) then
        return false
    end
    return not filters.basicMatch or filters.basicMatch(item)
end

function Data.GetFavorites()
    AriesFurnitureCatalog.savedVariables.favorites = AriesFurnitureCatalog.savedVariables.favorites or {}
    return AriesFurnitureCatalog.savedVariables.favorites
end

function Data.IsFavorite(itemId)
    if itemId == nil then
        return false
    end
    local favorites = Data.GetFavorites()
    return favorites[itemId] == true
end

function Data.ToggleFavorite(itemId)
    if itemId == nil then
        return false
    end
    local favorites = Data.GetFavorites()
    if favorites[itemId] then
        favorites[itemId] = nil
        return false
    end
    favorites[itemId] = true
    return true
end

Data.CraftProfessionLabels = {
    SI_NAME__AFC__ADVANCED_FILTER__CRAFT__ALCHEMY,
    SI_NAME__AFC__ADVANCED_FILTER__CRAFT__ENCHANTING,
    SI_NAME__AFC__ADVANCED_FILTER__CRAFT__PROVISIONING,
    SI_NAME__AFC__ADVANCED_FILTER__CRAFT__BLACKSMITHING,
    SI_NAME__AFC__ADVANCED_FILTER__CRAFT__CLOTHIER,
    SI_NAME__AFC__ADVANCED_FILTER__CRAFT__WOODWORKING,
    SI_NAME__AFC__ADVANCED_FILTER__CRAFT__JEWELRY,
}

local craftingTypeIndexes = {
    [CRAFTING_TYPE_ALCHEMY] = 1,
    [CRAFTING_TYPE_ENCHANTING] = 2,
    [CRAFTING_TYPE_PROVISIONING] = 3,
    [CRAFTING_TYPE_BLACKSMITHING] = 4,
    [CRAFTING_TYPE_CLOTHIER] = 5,
    [CRAFTING_TYPE_WOODWORKING] = 6,
    [CRAFTING_TYPE_JEWELRYCRAFTING] = 7,
}

local craftProfessions = {}
function Data.GetFurnitureCraftProfession(itemId)
    local cached = craftProfessions[itemId]
    if cached ~= nil then return cached or nil end
    local station = GetRecipeInfoFromItemId(itemId)
    craftProfessions[itemId] = craftingTypeIndexes[station] or false
    return craftingTypeIndexes[station]
end

function Data.GetItemLinkRecipeKnown(bpId)
    local names = {}
    local currentId = GetCurrentCharacterId()
    local currentKnows = false
    for _, character in ipairs(LCK.GetItemKnowledgeList(bpId)) do
        if character.knowledge == LCK.KNOWLEDGE_KNOWN then
            names[#names + 1] = character.name
            if character.id == currentId then currentKnows = true end
        end
    end
    if #names > 0 then return names, currentKnows end
    return nil
end

local knownRecipes = {}
function Data.IsRecipeKnown(bpId, characterId)
    if characterId == "all" then
        if knownRecipes[bpId] ~= nil then return knownRecipes[bpId] end
        -- Filtering needs no character names. Stop at the first known recipe.
        for _, character in ipairs(LCK.GetItemKnowledgeList(bpId)) do
            if character.knowledge == LCK.KNOWLEDGE_KNOWN then
                knownRecipes[bpId] = true
                return true
            end
        end
        knownRecipes[bpId] = false
        return false
    end

    local knowledge = LCK.GetItemKnowledgeForCharacter(bpId, nil, characterId)
    if knowledge == LCK.KNOWLEDGE_KNOWN then return true end
    if knowledge == LCK.KNOWLEDGE_UNKNOWN then return false end
    -- Missing character data does not establish that the recipe is unlearned.
    return nil
end

function Data.InitRecipeKnowledge()
    local function Rebuild()
        knownRecipes = {}
        local cache, cursor = knownRecipes, nil
        local function Step()
            -- A newer LCK refresh supersedes any queued work for the old cache.
            if cache ~= knownRecipes then return end
            local start = GetGameTimeMilliseconds()
            for i = 1, 100 do
                local bpId
                cursor, bpId = next(Data.Craft, cursor)
                if not cursor then
                    if not AriesFurnitureCatalogGuiMainWindow:IsHidden() and AFC.GUI.List.Holder then
                        AFC.GUI.RefreshMainWindow()
                    end
                    return
                end
                Data.IsRecipeKnown(bpId, "all")
                if GetGameTimeMilliseconds() - start >= 2 then break end
            end
            zo_callLater(Step, 10)
        end
        zo_callLater(Step, 10)
    end
    LCK.RegisterForCallback(AFC.Name, LCK.EVENT_INITIALIZED, Rebuild)
    LCK.RegisterForCallback(AFC.Name, LCK.EVENT_UPDATE_REFRESH, Rebuild)
    Rebuild()
end

function Data.GetFilteredItems(filters)
    local result = {}
    if not Data.IsDataReady() then return result end
    filters.searchLower = filters.Search and string.lower(filters.Search)
    local advanced = filters.advancedFilters
    local controls = advanced and (advanced.appliedControls or advanced.controls)
    local sourceMatch = not advanced and filters.sourceMatch
    -- Visit each item once even if it has several of the selected sources.
    local candidates = sourceMatch and filters.craftOnly and Data.Craft or Data.vars.AllItems
    for itemId in pairs(candidates) do
        local item = Data.vars.AllItems[itemId]
        if item and (sourceMatch or item.unknown == false)
            and Data.CheckItemUnderFilter(item, filters)
            and (not sourceMatch or sourceMatch(item))
            and (not advanced or AFC.GUI.AdvancedFilters.MatchesAdvancedFilters(item, controls)) then
            result[#result + 1] = item
        end
    end
    return result
end

function Data.IsDataReady()
    return (Data.vars.InitScannedItems >= Data.vars.InitMaxScannedItems)
end

function Data.OnAchievementAwarded(eventCode, achievementName, points, achievementId, achievementLink)
    local itemIds = Data.vars.ItemsByAchievementId and Data.vars.ItemsByAchievementId[achievementId]
    if not itemIds then
        return
    end

    for _, itemId in ipairs(itemIds) do
        local item = Data.vars.AllItems[itemId]
        if item then
            -- The event itself confirms this achievement was just awarded.
            item.req_a_completed = true
        end
    end

    if Data.IsDataReady() then
        if AFC.GUI and AFC.GUI.RefreshMainWindow then
            AFC.GUI.RefreshMainWindow()
        end
        if AFC.GUI and AFC.GUI.UpdateRightPanelVisibility then
            AFC.GUI.UpdateRightPanelVisibility()
        end
    end
end


-- UTILS

function Data.GenTextWithColor(text, color, fakeAction)
    if fakeAction then
        return text
    end
    return "|c" .. color:ToHex() .. text .. "|r"
end

function Data.GenRequirementLabel(item, printable)
    local labelId
    if item.req_a == 1 then
        labelId = SI_NAME__AFC__SOURCES_TEXT__LABEL_ESO_PLUS
    elseif item.req_a then
        labelId = SI_NAME__AFC__SOURCES_TEXT__LABEL_ACHIEVEMENT
    else
        labelId = SI_NAME__AFC__SOURCES_TEXT__LABEL_QUEST
    end
    local text = GetString(labelId)
    local color = AFC.savedVariables.DisplayedSourceRequirementColor
    if item.req_a and item.req_a > 1 and item.req_a_completed and AFC.savedVariables.DisplayAchievementStatus then
        text = text .. " " .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_DONE) .. " "
        color = AFC.savedVariables.DisplayedSourceRequirementDoneColor
    end
    return Data.GenTextWithColor(text, color, printable)
end

local CURRENCY_NAMES = {
    [CURT_MONEY] = SI_NAME__AFC__CURRENCY__GOLD,
    [CURT_WRIT_VOUCHERS] = SI_NAME__AFC__CURRENCY__VOUCHERS,
    [CURT_ARCHIVAL_FORTUNES] = SI_NAME__AFC__CURRENCY__FORTUNES,
    [CURT_ALLIANCE_POINTS] = SI_NAME__AFC__CURRENCY__AP,
    [CURT_TELVAR_STONES] = SI_NAME__AFC__CURRENCY__TELVAR,
    [CURT_TRADE_BARS] = SI_NAME__AFC__CURRENCY__TRADE_BARS,
    [CURT_TOME_POINTS] = SI_NAME__AFC__CURRENCY__TOME_POINTS,
    [CURT_CROWN_GEMS] = SI_NAME__AFC__CURRENCY__CROWN_GEMS,
    [CURT_CROWNS] = SI_NAME__AFC__CURRENCY__CROWNS,
}

function Data.GenPrice(currency, value, fakeAction)
    if fakeAction then
        local cur = ""
        local nameId = CURRENCY_NAMES[currency]
        if nameId then
            cur = GetString(nameId)
        end
        return tostring(value) .. " " .. cur
    end
    return ZO_Currency_FormatKeyboard(currency, value, ZO_CURRENCY_FORMAT_AMOUNT_ICON)
end

function Data.GetItemLink(itemId, headed)
    if headed ~= nil and headed == true then
        return "|H1:item:" .. tostring(itemId) .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
    else
        return "|H0:item:" .. tostring(itemId) .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
    end
end

function Data.GetFurnitureDetails(itemDataId, itemLink)
    local result = {}
    if itemLink then result.tags = ReadFurnitureTags(itemLink) end
    local categoryId, subcategoryId, furnitureTheme, placementLimitType = GetFurnitureDataInfo(itemDataId)
    result['categoryId'] = categoryId
    result['subcategoryId'] = subcategoryId
    result['category'] = GetFurnitureCategoryName(categoryId)
    result['subcategory'] = GetFurnitureCategoryName(subcategoryId)
    result['limitType'] = placementLimitType
    result['limitTypeName'] = GetString("SI_HOUSINGFURNISHINGLIMITTYPE", placementLimitType)
    result['theme'] = furnitureTheme
    return result
end

function Data.GetStyleText(item, theme)
    local names = Data.vars.FurnitureStyles
    local cacheable = item and item.styles and names
    if cacheable and item.styleText then return item.styleText end

    local styles = {}
    local function addStyle(name)
        if name then styles[#styles + 1] = name:gsub("^%b[]%s*", "") end
    end
    if cacheable then
        for _, id in ipairs(item.styles) do
            addStyle(names[id])
        end
    else
        addStyle((names and names[theme]) or BaseStyleName(theme))
    end
    local text = #styles > 0 and zo_strformat(GetString(SI_NAME__AFC__STYLE_LIST), table.concat(styles, ", ")) or ""
    if cacheable then item.styleText = text end
    return text
end

function Data.GenIngameFurnitureInfo(itemId)
    local link = Data.GetItemLink(itemId)
    local result = Data.GetFurnitureDetails(GetItemLinkFurnitureDataId(link))
    result.id = itemId
    result.link = link
    local item = Data.vars.AllItems and Data.vars.AllItems[itemId]
    result.styleText = Data.GetStyleText(item, result.theme)
    result.tags = item and item.tags
    if item and item.tags then
        if not item.tagText then
            local tags = {}
            for tag in pairs(item.tags) do tags[#tags + 1] = tag end
            table.sort(tags)
            item.tagText = table.concat(tags, ", ")
        end
        result.tagText = item.tagText
    end
    return result
end

function Data.GetTTCPriceInfo(itemLink)
    if TamrielTradeCentrePrice == nil then
        return nil
    end
    local priceInfo = TamrielTradeCentrePrice:GetPriceInfo(itemLink)
    if priceInfo == nil then
        return nil
    end
    return priceInfo
end

function Data.GetTTCPrice(itemLink)
    local priceInfo = Data.GetTTCPriceInfo(itemLink)
    if priceInfo == nil then
        return nil
    end
    if priceInfo.SuggestedPrice ~= nil and priceInfo.SuggestedPrice > 0 then
        return math.floor(priceInfo.SuggestedPrice * 1.125 + 0.5)
    end
    return math.floor(priceInfo.Avg + 0.5)
end

function Data.GenTTCTooltipText(itemLink)
    local priceInfo = Data.GetTTCPriceInfo(itemLink)
    if priceInfo == nil then
        return nil
    end

    local function fmt(value)
        value = math.floor(value + 0.5)
        if TamrielTradeCentre ~= nil and type(TamrielTradeCentre.FormatNumber) == "function" then
            return TamrielTradeCentre:FormatNumber(value, 0)
        end
        return tostring(value)
    end

    local lines = {}
    if priceInfo.SuggestedPrice ~= nil and priceInfo.SuggestedPrice > 0 then
        table.insert(lines, zo_strformat(GetString(SI_NAME__AFC__GUI__TTC_SUGGESTED), fmt(priceInfo.SuggestedPrice), fmt(priceInfo.SuggestedPrice * 1.25)))
    end
    if priceInfo.Avg ~= nil then
        table.insert(lines, zo_strformat(GetString(SI_NAME__AFC__GUI__TTC_AGGREGATE), fmt(priceInfo.Avg), fmt(priceInfo.Min), fmt(priceInfo.Max)))
    end
    if priceInfo.EntryCount ~= nil then
        if priceInfo.AmountCount ~= nil and priceInfo.EntryCount ~= priceInfo.AmountCount then
            table.insert(lines, zo_strformat(GetString(SI_NAME__AFC__GUI__TTC_LISTINGS_ITEMS), fmt(priceInfo.EntryCount), fmt(priceInfo.AmountCount)))
        else
            table.insert(lines, zo_strformat(GetString(SI_NAME__AFC__GUI__TTC_LISTINGS), fmt(priceInfo.EntryCount)))
        end
    end

    return table.concat(lines, "\n")
end

function Data.FurnitureId(itemIdOrLink)
    if type(itemIdOrLink) == "string" then
        itemIdOrLink = GetItemLinkItemId(itemIdOrLink)
    end
    if type(itemIdOrLink) == "number" then
        if Data.vars.AllItems[itemIdOrLink] ~= nil then
            return itemIdOrLink
        end
    end
    return nil
end

function Data.GenItemSrcInfo_InGame(item, printable, view)
    local text = ""
    local trader_prefix = Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__TRADERS), AFC.savedVariables.DisplayedSourceTradersColor, printable)
    local req_prefix = ""

    if (item.req_a or item.req_q) then
        req_prefix = req_prefix .. "["
        if item.req_a then
            if item.req_a == 1 then
                req_prefix = req_prefix .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_ESO_PLUS)
            else
                req_prefix = req_prefix .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_ACHIEVEMENT) .. ": " .. GetAchievementLink(item.req_a)
            end
        else
            req_prefix = req_prefix .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_QUEST) .. ": \"" .. GetString(_G[Data.Consts.Quests[item.req_q].name]) .. "\""
        end
        req_prefix = req_prefix .. "] "
        local requirementColor = AFC.savedVariables.DisplayedSourceRequirementColor
        if view ~= "chat" and item.req_a and item.req_a > 1 and item.req_a_completed and AFC.savedVariables.DisplayAchievementStatus then
            req_prefix = req_prefix .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_DONE) .. " "
            requirementColor = AFC.savedVariables.DisplayedSourceRequirementDoneColor
        end
        req_prefix = Data.GenTextWithColor(req_prefix, requirementColor, printable)
    end

    if item.sell then
        if item.sell.gold then
            for i, v in pairs(item.sell.gold) do
                if i > 1 then
                    text = text .. " + "
                end
                local price = Data.GenPrice(CURT_MONEY, v[1], printable)
                text = text .. GetString(_G[Data.Consts.Sellers[v[2]].name]) .. " (" .. price .. ")"
                if AFC.savedVariables.DisplayOnlyFirstTrader then
                    return trader_prefix .. req_prefix .. text
                end
            end
            text = text .. " + "
        end
        if item.sell.vouchers then
            local price = Data.GenPrice(CURT_WRIT_VOUCHERS, item.sell.vouchers, printable)
            text = text .. GetString(SI_NAME__AFC__SOURCES_TEXT__TRADERS_VOUCHERS) .. " (" .. price .. ")"
            if AFC.savedVariables.DisplayOnlyFirstTrader then
                return trader_prefix .. req_prefix .. text
            end
            text = text .. " + "
        end
        if item.sell.fortunes then
            local price = Data.GenPrice(CURT_ARCHIVAL_FORTUNES, item.sell.fortunes, printable)
            text = text .. GetString(SI_NAME__AFC__SOURCES_TEXT__TRADERS_IA) .. " (" .. price .. ")"
            if AFC.savedVariables.DisplayOnlyFirstTrader then
                return trader_prefix .. req_prefix .. text
            end
            text = text .. " + "
        end
        if item.sell.ap then
            local price = Data.GenPrice(CURT_ALLIANCE_POINTS, item.sell.ap, printable)
            text = text .. GetString(SI_NAME__AFC__SOURCES_TEXT__TRADERS_CYRODIIL) .. " (" .. price .. ")"
            if AFC.savedVariables.DisplayOnlyFirstTrader then
                return trader_prefix .. req_prefix .. text
            end
            text = text .. " + "
        end
        if item.sell.telvars then
            local price = Data.GenPrice(CURT_TELVAR_STONES, item.sell.telvars, printable)
            text = text .. GetString(SI_NAME__AFC__SOURCES_TEXT__TRADERS_TELVAR) .. " (" .. price .. ")"
            if AFC.savedVariables.DisplayOnlyFirstTrader then
                return trader_prefix .. req_prefix .. text
            end
            text = text .. " + "
        end
    end
    if item.bundles then
        if item.bundles.gold then
            for i, b_id in pairs(item.bundles.gold) do
                local price = Data.GenPrice(CURT_MONEY, Data.Consts.Bundles[b_id].price, printable)
                text = text .. GetString(SI_NAME__AFC__SOURCES_TEXT__BUNDLE) .. " \"" .. GetString(_G[Data.Consts.Bundles[b_id].name]) .. "\" (" .. price .. " - " .. GetString(_G[Data.Consts.Bundles[b_id].src]) .. ") + "
            end
        end
    end

    if text ~= "" then
        text = trader_prefix .. req_prefix .. string.sub(text, 1, -3)
    elseif req_prefix ~= "" then
        text = req_prefix
    end
    return text
end

function Data.GenItemSrcInfo_Craft(item, printable, view)
    if item.bp == nil then
        return ""
    end
    local settings = AFC.savedVariables
    local text = Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__CRAFT), settings.DisplayedSourceCraftColor, printable)
    local names, currentKnows
    if view ~= "chat" and settings.DisplayRecipeStatus then
        names, currentKnows = Data.GetItemLinkRecipeKnown(item.bp)
        if not names then
            text = text .. Data.GenTextWithColor("[" .. GetString(SI_NAME__AFC__SOURCES_TEXT__CRAFT_UNKNOWN) .. "] ", settings.DisplayedSourceCraftUnknownColor, printable)
        elseif settings.DisplayRecipeCharacters and view == "tooltip" and not currentKnows then
            text = text .. "[" .. names[1] .. "] "
        end
    end
    text = text .. Data.GetItemLink(item.bp)
    if view == "tooltip" then
        local profession = Data.GetFurnitureCraftProfession(item.id)
        if profession then
            text = text .. " (" .. GetString(Data.CraftProfessionLabels[profession]) .. ")"
        end
    end
    local recipe = Data.Recipes and Data.Recipes[item.bp]
    if recipe ~= nil then
        if recipe.price_type == "gold" then
            text = text .. " (" .. Data.GenPrice(CURT_MONEY, recipe.price, printable) .. ", " .. tostring(recipe.seller[GetString(SI_NAME__AFC__LOCALE)]) .. ")"
        elseif recipe.price_type == "voucher" then
            text = text .. " (" .. Data.GenPrice(CURT_WRIT_VOUCHERS, recipe.price, printable) .. ", " .. tostring(recipe.seller[GetString(SI_NAME__AFC__LOCALE)]) .. ")"
        elseif recipe.price_type == "voucher_bundle" then
            text = text .. " (" .. Data.GenPrice(CURT_WRIT_VOUCHERS, recipe.price, printable) .. ", " .. tostring(recipe.seller[GetString(SI_NAME__AFC__LOCALE)]) .. " " .. GetString(SI_NAME__AFC__SOURCES_TEXT__FAUSTINA) .. ")"
        end
    end
    if settings.DisplayRecipeCharacters and view == "card" and names then
        text = text .. " [" .. table.concat(names, ", ") .. "]"
    end
    return text
end

function Data.GenItemSrcInfo_Drop(item, printable)
    if item.drop == nil then
        return ""
    end
    local text = ""
    local drop_mentioned = false
    for i, drops in pairs(item.drop) do
        for j, drop in pairs(drops) do
            if drop_mentioned == true then
                text = text .. " + "
            else
                text = text .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__DROP), AFC.savedVariables.DisplayedSourceDropColor, printable)
            end
            drop_mentioned = true
            text = text .. GetString(_G[Data.Consts.Drops[drop].name])
            if AFC.savedVariables.DisplayOnlyFirstDropSrc then
                return text
            end
        end
    end
    return text
end

function Data.GenItemSrcInfo_DropBundles(item, printable)
    if (item.bundles == nil) or (item.bundles.drop == nil) then
        return ""
    end
    local text = ""
    for i, b_id in pairs(item.bundles.drop) do
        if i > 1 then
            text = text .. " + "
        end
        text = text .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__BUNDLES), AFC.savedVariables.DisplayedSourceDropColor, printable)
        text = text .. GetString(_G[Data.Consts.Bundles[b_id].name]) .. " (" .. GetString(_G[Data.Consts.Bundles[b_id].src]) .. ")"
        if AFC.savedVariables.DisplayOnlyFirstDropSrc then
            return text
        end
    end
    return text
end

function Data.GenItemSrcInfo_TradeBars_Tomes_Crates(item, printable)
    local res = {}
    if item.sell then
        if item.sell.trade_bars then
            local text = Data.GenPrice(CURT_TRADE_BARS, item.sell.trade_bars[1], printable)
            if item.sell.trade_bars[2] == true then
                text = Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__IMPRESARIO), AFC.savedVariables.DisplayedSourceTradeBarsColor, printable) .. text
            else
                text = Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__BAZAR), AFC.savedVariables.DisplayedSourceTradeBarsColor, printable) .. text
            end
            table.insert(res, text)
        end
    end
    if item.bundles then
        local bundle_mentioned = false
        local text = ""
        if item.bundles.tomes then
            for i, b_id in pairs(item.bundles.tomes) do
                if bundle_mentioned == true then
                    text = text .. " + "
                else
                    text = text .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__BUNDLES), AFC.savedVariables.DisplayedSourceTomesColor, printable)
                end
                bundle_mentioned = true
                local price = Data.GenPrice(CURT_TOME_POINTS, Data.Consts.Bundles[b_id].price, printable)
                text = text .. GetString(_G[Data.Consts.Bundles[b_id].name]) .. " (" .. price .. ")"
                if onlyFirst then
                    return {text}
                end
            end
        end
        if text ~= "" then
            table.insert(res, text)
        end
    end
    if item.crates then
        local text = ""
        for i, crate in pairs(item.crates) do
            if i > 1 then
                text = text .. " + "
            end
            local price = Data.GenPrice(CURT_CROWN_GEMS, crate[1], printable)
            text = text .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__CRATES), AFC.savedVariables.DisplayedSourceCratesColor, printable) .. GetString(_G[Data.Consts.Crates[crate[2]].name]) .. " (" .. price .. ")"
        end
        table.insert(res, text)
    end
    return res
end

function Data.GenItemSrcInfo_Crowns(item, printable)
    local res = {}
    if item.sell then
        if item.sell.crowns then
            local text = Data.GenPrice(CURT_CROWNS, item.sell.crowns, printable)
            text = Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__CROWN_STORE), AFC.savedVariables.DisplayedSourceCrownsColor, printable) .. text
            table.insert(res, text)
        end
    end

    if item.bundles then
        local bundle_mentioned = false
        local text = ""
        if item.bundles.crowns then
            for i, b_id in pairs(item.bundles.crowns) do
                if bundle_mentioned == true then
                    text = text .. " + "
                else
                    text = text .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__BUNDLES), AFC.savedVariables.DisplayedSourceCrownsColor, printable)
                end
                bundle_mentioned = true
                local price = Data.GenPrice(CURT_CROWNS, Data.Consts.Bundles[b_id].price, printable)
                text = text .. GetString(_G[Data.Consts.Bundles[b_id].name]) .. " (" .. price .. ")"
            end
        end
        if text ~= "" then
            table.insert(res, text)
        end
    end
    return res
end

function Data.GenItemSrcInfo_Houses(item, printable)
    if item.houses == nil then
        return ""
    end
    local text = ""
    local displayed = 0
    for i, house_info in pairs(item.houses) do
        if i > 1 then
            text = text .. " + "
        else
            text = text .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__HOUSES), AFC.savedVariables.DisplayedSourceHousesColor, printable)
        end
        local collectibleId = GetCollectibleIdForHouse(house_info[1])
        local name = GetCollectibleName(collectibleId)
        text = text .. name
        if house_info[2] == 1 then
            text = text .. GetString(SI_NAME__AFC__SOURCES_TEXT__HOUSES_FURNISHED)
        end
        displayed = displayed + 1
        if displayed == AFC.savedVariables.DisplayedHousesSourcesMaxCount then
            return text
        end
    end
    return text
end

function Data.GenItemSrcInfo(itemId, displayedSourcesCount, printable, view)
    local item = Data.vars.AllItems[itemId]
    local res = {}
    local displayed = 0
    if displayedSourcesCount == nil then
        displayedSourcesCount = AFC.savedVariables.DisplayedSourcesCount
    end

    if item == nil then
        return res
    end
    if item.unknown then
        if printable then
            return {GetString(SI_NAME__AFC__SOURCES_TEXT__UNKNOWN)}
        else
            return {"|cff4444" .. GetString(SI_NAME__AFC__SOURCES_TEXT__UNKNOWN) .. "|r"}
        end
    end

    local sourceFunctions = {
        antiquity = function()
            if item.ant then
                local text = Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__ANTIQUITY), AFC.savedVariables.DisplayedSourceAntiquityColor, printable)
                if (view == "tooltip" or view == "card") and AFC.savedVariables.DisplayLeadLocations then
                    local locations = Data.GetLeadLocations(itemId)
                    if locations then return text .. "\n" .. locations end
                end
                return text
            end
            return nil
        end,
        traders = function()
            return Data.GenItemSrcInfo_InGame(item, printable, view)
        end,
        craft = function()
            return Data.GenItemSrcInfo_Craft(item, printable, view)
        end,
        drop = function()
            return Data.GenItemSrcInfo_Drop(item, printable)
        end,
        drop_bundles = function()
            return Data.GenItemSrcInfo_DropBundles(item, printable)
        end,
        trade_bars_tomes_crates = function()
            return Data.GenItemSrcInfo_TradeBars_Tomes_Crates(item, printable)
        end,
        crowns = function()
            return Data.GenItemSrcInfo_Crowns(item, printable)
        end,
        houses = function()
            return Data.GenItemSrcInfo_Houses(item, printable)
        end,
    }

    local orderedItems = AFC.savedVariables.OrderedItems or AFC.defaults.OrderedItems

    for _, sourceId in ipairs(orderedItems) do
        local func = sourceFunctions[sourceId]
        if func then
            local result = func()
            if result then
                if type(result) == "table" then
                    for _, v in ipairs(result) do
                        table.insert(res, v)
                        displayed = displayed + 1
                        if displayedSourcesCount <= displayed then
                            return res
                        end
                    end
                elseif result ~= "" then
                    table.insert(res, result)
                    displayed = displayed + 1
                    if displayedSourcesCount <= displayed then
                        return res
                    end
                end
            end
        end
    end

    return res
end

function Data.GenStringifiedItemSrcInfo(itemId, displayedSourcesCount, printable, view)
    local data = Data.GenItemSrcInfo(itemId, displayedSourcesCount, printable, view)
    local res = ""
    local divider = ",  "
    for i, v in pairs(data) do
        if i > 1 then
            res = res .. divider
        end
        res = res .. v
    end
    return res
end

function Data.GenItemLabelsInfo(itemId)
    local item = Data.vars.AllItems[itemId]
    local res = ""
    local divider = ",  "
    local printable = false

    if item == nil then
        return ""
    end

    local sourceFunctions = {
        antiquity = function()
            if item.labels[Data.MainLabels.ANTIQUITY] then
                return Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__LABEL_ANTIQUITY), AFC.savedVariables.DisplayedSourceAntiquityColor, printable)
            end
            return nil
        end,
        traders = function()
            local res = ""
            if item.labels[Data.MainLabels.REQUIREMENT] then
                res = res .. Data.GenRequirementLabel(item, printable)
            end
            if item.labels[Data.MainLabels.TRADERS] then
                return res .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__LABEL_TRADERS), AFC.savedVariables.DisplayedSourceTradersColor, printable)
            end
            return nil
        end,
        craft = function()
            if item.labels[Data.MainLabels.CRAFT] then
                return Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__LABEL_CRAFT), AFC.savedVariables.DisplayedSourceCraftColor, printable)
            end
            return nil
        end,
        drop = function()
            local res = ""
            if item.labels[Data.MainLabels.REQUIREMENT] and item.drop then
                local is_ach = false
                for i, drops in pairs(item.drop) do
                    for j, drop in pairs(drops) do
                        if drop == 161 then
                            is_ach = true
                        end
                    end
                end
                if is_ach then
                    res = res .. Data.GenRequirementLabel(item, printable)
                end
            end
            if item.labels[Data.MainLabels.DROP] then
                return res .. Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__LABEL_DROP), AFC.savedVariables.DisplayedSourceDropColor, printable)
            end
            return nil
        end,
        trade_bars_tomes_crates = function()
            if item.labels[Data.MainLabels.CRATES] then
                return Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__LABEL_CRATES), AFC.savedVariables.DisplayedSourceTradeBarsColor, printable)
            end
            return nil
        end,
        crowns = function()
            if item.labels[Data.MainLabels.CROWNS] then
                return Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__LABEL_CROWNS), AFC.savedVariables.DisplayedSourceCrownsColor, printable)
            end
            return nil
        end,
        houses = function()
            if item.labels[Data.MainLabels.HOUSES] then
                return Data.GenTextWithColor(GetString(SI_NAME__AFC__SOURCES_TEXT__LABEL_HOUSES), AFC.savedVariables.DisplayedSourceHousesColor, printable)
            end
            return nil
        end,
    }

    local orderedItems = AFC.savedVariables.OrderedItems or AFC.defaults.OrderedItems

    for _, sourceId in ipairs(orderedItems) do
        local func = sourceFunctions[sourceId]
        if func then
            local f_res = func()
            if f_res then
                if res ~= "" then
                    res = res .. divider
                end
                res = res .. f_res
            end
        end
    end
    return res
end
