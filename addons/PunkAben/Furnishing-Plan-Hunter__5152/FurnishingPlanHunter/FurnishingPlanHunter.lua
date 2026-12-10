local ADDON_NAME = "FurnishingPlanHunter"
local PANEL_ID = "FurnishingPlanHunterOptions"
local defaults = {
    crafterKey = nil,
    typeFilter = "ALL",
    sourceFilter = "ALL",
    routeFilter = "ALL",
    coverageAudit = false,
    uncoveredOnly = false,
    windowLeft = nil,
    windowTop = nil,
    toggleLeft = nil,
    toggleTop = nil,
}

local typeOrder = { "ALL", "BLUEPRINT", "DIAGRAM", "PATTERN", "FORMULA", "PRAXIS", "DESIGN", "SKETCH", "OTHER" }
local typeLabels = {
    ALL = "All",
    BLUEPRINT = "Blueprint",
    DIAGRAM = "Diagram",
    PATTERN = "Pattern",
    FORMULA = "Formula",
    PRAXIS = "Praxis",
    DESIGN = "Design",
    SKETCH = "Sketch",
    OTHER = "Other",
}

local sourceFilterOrder = { "ALL", "VENDOR", "AREA", "EVENT", "ANTIQUITY", "DUNGEON", "OTHER", "UNVERIFIED" }
local sourceFilterLabels = {
    ALL = "All",
    VENDOR = "Vendor",
    AREA = "Areas",
    EVENT = "Events",
    ANTIQUITY = "Antiq.",
    DUNGEON = "Dungeons",
    OTHER = "Other",
    UNVERIFIED = "No source",
}
local routeFilterOrder = { "ALL", "CONTAINER", "PICKPOCKET", "WORLD_BOSS", "DELVE_DAILY", "DUNGEON_DELVE", "MONSTER", "SPECIAL" }
local routeFilterLabels = {
    ALL = "All routes",
    CONTAINER = "Containers",
    PICKPOCKET = "Pickpocket",
    WORLD_BOSS = "World Boss",
    DELVE_DAILY = "Delve Daily",
    DUNGEON_DELVE = "Dungeon/Delve",
    MONSTER = "Monsters",
    SPECIAL = "Other methods",
}
local sourceZoneNames = {
    "auridon", "grahtwood", "greenshade", "malabal tor", "reaper's march",
    "glenumbra", "stormhaven", "rivenspire", "alik'r desert", "bangkorai",
    "stonefalls", "deshaan", "shadowfen", "eastmarch", "the rift", "coldharbour",
    "craglorn", "wrothgar", "hew's bane", "gold coast", "vvardenfell", "clockwork city",
    "summerset", "murkmire", "northern elsweyr", "southern elsweyr", "blackreach",
    "western skyrim", "blackwood", "the reach", "markarth", "deadlands", "fargrave",
    "high isle", "amenos", "galen", "telvanni peninsula", "apocrypha", "necrom",
    "west weald", "solstice", "artaeum", "cyrodiil", "imperial city", "malabal tor",
}

local skillTypeToPlanType = {}
if CRAFTING_TYPE_WOODWORKING then skillTypeToPlanType[CRAFTING_TYPE_WOODWORKING] = "BLUEPRINT" end
if CRAFTING_TYPE_BLACKSMITHING then skillTypeToPlanType[CRAFTING_TYPE_BLACKSMITHING] = "DIAGRAM" end
if CRAFTING_TYPE_CLOTHIER then skillTypeToPlanType[CRAFTING_TYPE_CLOTHIER] = "PATTERN" end
if CRAFTING_TYPE_ALCHEMY then skillTypeToPlanType[CRAFTING_TYPE_ALCHEMY] = "FORMULA" end
if CRAFTING_TYPE_ENCHANTING then skillTypeToPlanType[CRAFTING_TYPE_ENCHANTING] = "PRAXIS" end
if CRAFTING_TYPE_PROVISIONING then skillTypeToPlanType[CRAFTING_TYPE_PROVISIONING] = "DESIGN" end
if CRAFTING_TYPE_JEWELRYCRAFTING then skillTypeToPlanType[CRAFTING_TYPE_JEWELRYCRAFTING] = "SKETCH" end

local typePrefixToPlanType = {
    ["blueprint"] = "BLUEPRINT",
    ["diagram"] = "DIAGRAM",
    ["pattern"] = "PATTERN",
    ["formula"] = "FORMULA",
    ["praxis"] = "PRAXIS",
    ["design"] = "DESIGN",
    ["sketch"] = "SKETCH",
}

local saved
local lck = LibCharacterKnowledge
local lfc = LibFurnitureCatalogue and LibFurnitureCatalogue.API
local lam = LibAddonMenu2
local lckReady = false
local lfcReady = false
local optionsRegistered = false
local crafterChoices = {}
local crafterValues = {}
local folioSources = {}
local rowsByType = {}
local allMissingRows = {}
local allPlanRows = {}
local allRowsByType = {}
local uncoveredRowsByType = {}
local uncoveredPlanRows = {}
local totals = { known = 0, missing = 0, noData = 0, total = 0, covered = 0, uncovered = 0 }
local window
local toggleButtonWindow
local statusLabel
local infoLabel
local refreshScrollRows
local auditButton
local noSourceButton
local typeDropdown
local sourceDropdown
local routeDropdown
local scrollList
local expandedPlanId
local DETAIL_LINE_COUNT = 24
local DETAIL_LINE_HEIGHT = 20

local function wrapTextLines(text, maxLength)
    local lines = {}
    for paragraph in string.gmatch((text or "") .. "\n", "(.-)\n") do
        local line = ""
        for word in string.gmatch(paragraph, "%S+") do
            if line == "" then
                line = word
            elseif #line + #word + 1 <= maxLength then
                line = line .. " " .. word
            else
                lines[#lines + 1] = line
                line = word
            end
        end
        if line ~= "" then lines[#lines + 1] = line end
    end
    return lines
end

local function addUnique(list, value)
    if not value or value == "" then return end
    for _, current in ipairs(list) do
        if current == value then return end
    end
    list[#list + 1] = value
end

local function resolveString(value)
    if value == nil then return nil end
    if type(value) == "number" then
        local text = GetString(value)
        return text ~= "" and text or nil
    end
    if type(value) == "string" then
        local globalValue = _G[value]
        if type(globalValue) == "number" then
            local text = GetString(globalValue)
            if text ~= "" then return text end
        end
        return value
    end
    return nil
end

local function formatFolioSourceRecords(records)
    local descriptions = {}
    for _, record in ipairs(records or {}) do
        local source = record.source or {}
        local parts = {}
        local vendor = resolveString(source.vendor)
        if vendor then addUnique(parts, vendor) end
        for _, placement in ipairs(source.locations or {}) do
            if placement.location then
                local zoneName = GetZoneNameById(placement.location)
                if zoneName and zoneName ~= "" then addUnique(parts, zoneName) end
            end
            local placeName = resolveString(placement.place)
            if placeName then addUnique(parts, placeName) end
            local note = resolveString(placement.note)
            if note then addUnique(parts, note) end
        end
        local eventName = resolveString(source.event)
        if eventName then addUnique(parts, eventName) end
        local note = resolveString(source.note)
        if note then addUnique(parts, note) end
        if record.cost and record.cost.amount then
            local currency = GetCurrencyName(record.cost.currency, false, false)
            if currency and currency ~= "" then
                addUnique(parts, tostring(record.cost.amount) .. " " .. currency)
            end
        end
        if #parts > 0 then addUnique(descriptions, table.concat(parts, ", ")) end
    end
    return #descriptions > 0 and table.concat(descriptions, " / ") or nil
end

local function buildFolioSources()
    if not lfc or not lfc.IsReady or not lfc.IsReady() or not lckReady then return end
    ZO_ClearTable(folioSources)

    for _, containerId in ipairs(lfc.GetItemIds()) do
        local container = lfc.GetContainer(containerId)
        if container and container.kind == "folio" then
            local itemLink = lfc.GetItemLink(containerId)
            local folioName = itemLink and GetItemLinkName(itemLink) or "Furnishing Folio"
            local sourceText = formatFolioSourceRecords(lfc.GetSourceDetails(containerId))
            if sourceText then
                local description = folioName .. " — " .. sourceText
                for _, planId in ipairs(container.contents or {}) do
                    if lck.GetItemCategory(planId) == lck.ITEM_CATEGORY_PLAN then
                        folioSources[planId] = folioSources[planId] or {}
                        addUnique(folioSources[planId], description)
                    end
                end
            end
        end
    end
end

local function sourceForPlan(planId)
    local curated = FurnishingPlanHunterSources and FurnishingPlanHunterSources[planId]
    if curated and curated.text then return curated.text, curated.reference, curated.url, "plan-specific" end

    local itemName = lck.GetItemName(planId)
    local itemLink = lck.GetItemLinkFromItemId(planId)
    itemName = itemName or (itemLink and GetItemLinkName(itemLink)) or ""
    local exact = FurnishingPlanHunterNameSources and FurnishingPlanHunterNameSources[itemName]
    if exact and exact.text then return exact.text, exact.reference, exact.url, "plan-specific" end

    local recipeName = itemName
    -- Some library records can carry a plan-type prefix more than once;
    -- strip wrappers until the actual recipe name is reached.
    for _ = 1, 3 do
        local unwrapped = string.match(recipeName, "^[^:]+:%s*(.+)")
        if not unwrapped or unwrapped == recipeName then break end
        recipeName = unwrapped
    end
    local uespExact = FurnishingPlanHunterUESPNameSources and FurnishingPlanHunterUESPNameSources[recipeName]
    if uespExact then
        local sourceParts = {}
        for source in string.gmatch(uespExact .. ";", "(.-);") do
            source = string.match(source, "^%s*(.-)%s*$") or source
            local purchase = FurnishingPlanHunterUESPContainerDetails and FurnishingPlanHunterUESPContainerDetails[string.lower(source)]
            if purchase then source = source .. " — " .. purchase end
            addUnique(sourceParts, source)
        end
        return "UESP lists: " .. table.concat(sourceParts, "; ") .. ".",
            "UESP Furnishing Plans list + Furnisher Documents (Update 51.2)",
            "https://en.uesp.net/wiki/Online:Furnishing_Plans/all", "uesp-plan"
    end
    local styleSource
    -- Style-level source rules apply only to plan records in LibCharacterKnowledge.
    -- Finished furnishings are not in this list and are never given a source here.
    for _, rule in ipairs(FurnishingPlanHunterStyleRules or {}) do
        if string.match(recipeName, rule.pattern) then
            styleSource = FurnishingPlanHunterStyleSources and FurnishingPlanHunterStyleSources[rule.key]
            break
        end
    end
    if string.match(recipeName, "^Alinor Pew%s") then
        styleSource = FurnishingPlanHunterStyleSources and FurnishingPlanHunterStyleSources.AlinorPew or styleSource
    end

    local combined = {}
    local reference, url
    if styleSource and styleSource.text then
        combined[#combined + 1] = styleSource.text
        reference, url = styleSource.reference, styleSource.url
    end
    local sources = folioSources[planId]
    if sources then
        for _, source in ipairs(sources) do addUnique(combined, source) end
        if #sources > 0 and not reference then reference = "LibFurnitureCatalogue" end
    end
    if #combined > 0 then
        return table.concat(combined, " | "), reference, url, styleSource and "style-group" or "folio"
    end
    return nil, nil, nil
end

local function getPlanType(planId)
    local itemLink = lck.GetItemLinkFromItemId(planId)
    if itemLink and GetItemLinkRecipeCraftingSkillType then
        local skillType = GetItemLinkRecipeCraftingSkillType(itemLink)
        local category = skillTypeToPlanType[skillType]
        if category then return category end
    end

    local itemName = lck.GetItemName(planId) or (itemLink and GetItemLinkName(itemLink)) or ""
    local prefix = string.match(itemName, "^([^:]+):")
    if prefix then
        local category = typePrefixToPlanType[string.lower(prefix)]
        if category then return category end
    end
    return "OTHER"
end

local function splitCrafterKey(key)
    if not key then return nil, nil end
    local server, charId = string.match(key, "^([^|]+)|(.+)$")
    return server, charId
end

local function getAllCharacters()
    local characters = {}
    if not lck or not lck.GetServerList or not lck.GetCharacterList then return characters end
    for _, server in ipairs(lck.GetServerList()) do
        for _, character in ipairs(lck.GetCharacterList(server) or {}) do
            local key = server .. "|" .. character.id
            characters[#characters + 1] = {
                key = key,
                server = server,
                id = character.id,
                name = character.name,
                account = character.account,
            }
        end
    end
    table.sort(characters, function(a, b)
        if a.name == b.name then return a.server < b.server end
        return string.lower(a.name) < string.lower(b.name)
    end)
    return characters
end

local function ensureCrafterSelection()
    local characters = getAllCharacters()
    if #characters == 0 then
        saved.crafterKey = nil
        return
    end
    for _, character in ipairs(characters) do
        if character.key == saved.crafterKey then return end
    end

    local currentName = GetUnitName and GetUnitName("player")
    local currentServer = lck.GetServerList and lck.GetServerList()[1]
    if currentName then
        for _, character in ipairs(characters) do
            if character.name == currentName and character.server == currentServer then
                saved.crafterKey = character.key
                return
            end
        end
    end
    saved.crafterKey = characters[1].key
end

local function refreshCrafterChoices()
    ZO_ClearNumericallyIndexedTable(crafterChoices)
    ZO_ClearNumericallyIndexedTable(crafterValues)
    local characters = getAllCharacters()
    for _, character in ipairs(characters) do
        crafterChoices[#crafterChoices + 1] = character.name .. " (" .. character.server .. ")"
        crafterValues[#crafterValues + 1] = character.key
    end
    if #crafterChoices == 0 then
        crafterChoices[1] = "No character data found"
        crafterValues[1] = "NONE"
    end
end

local function getSelectedCharacter()
    local server, charId = splitCrafterKey(saved and saved.crafterKey)
    if not server or not charId then return nil, nil, nil end
    for _, character in ipairs(lck.GetCharacterList(server) or {}) do
        if character.id == charId then return character, server, charId end
    end
    return nil, server, charId
end

local function sortRows(rows)
    table.sort(rows, function(a, b)
        local aOrder, bOrder = 99, 99
        for index, key in ipairs(typeOrder) do
            if key == a.type then aOrder = index end
            if key == b.type then bOrder = index end
        end
        if aOrder ~= bOrder then return aOrder < bOrder end
        return string.lower(a.name) < string.lower(b.name)
    end)
end

local function sourceGroupsForRow(row)
    local groups = {}
    if not row.source then
        groups.UNVERIFIED = true
        return groups
    end

    local function contains(text, terms)
        for _, term in ipairs(terms) do
            if string.find(text, term, 1, true) then return true end
        end
        return false
    end
    local anyRoute = false
    for route in string.gmatch(row.source .. ";", "(.-);") do
        route = string.lower(route)
        anyRoute = true
        local vendor = contains(route, { "rolis hlaalu", "faustina curio", "nalirsewen", "vendor", "merchant", "furnisher", "writ voucher", "folio", "document", "purchase", "buy from", "crowns" })
        local event = contains(route, { "event", "festival", "reward coffer", "reward box", "undersea treasure", "writhing wall", "jester" })
        local antiquity = contains(route, { "antiquit", "excavat" })
        local dungeon = contains(route, { "dungeon", "delve", "world boss", "final boss", "trial", "moon hunter keep", "march of sacrifices" })
        local area = contains(route, { "stolen", "pickpocket", "looted", "container", "monster", "legerdemain", "all tamriel", "zone", "ruins" })
        for _, zoneName in ipairs(sourceZoneNames) do
            if string.find(route, zoneName, 1, true) then area = true; break end
        end
        if vendor then groups.VENDOR = true end
        if event then groups.EVENT = true end
        if antiquity then groups.ANTIQUITY = true end
        if dungeon then groups.DUNGEON = true end
        -- A zone in a vendor listing is the document's regional name, not a farm location.
        if area and not vendor then groups.AREA = true end
    end

    if anyRoute and not groups.VENDOR and not groups.EVENT and not groups.ANTIQUITY and not groups.DUNGEON and not groups.AREA then
        groups.OTHER = true
    end
    return groups
end

local function routeGroupsForRow(row)
    local groups = {}
    local source = string.lower(row.source or "")
    if source == "" then return groups end

    local function contains(terms)
        for _, term in ipairs(terms) do
            if string.find(source, term, 1, true) then return true end
        end
        return false
    end

    if contains({ "container", "urn", "backpack", "wardrobe", "cabinet", "cupboard", "crate", "barrel", "lockbox", "lock box", "lootable", "chest" }) then
        groups.CONTAINER = true
    end
    if contains({ "pickpocket" }) then groups.PICKPOCKET = true end
    if contains({ "world boss", "world-boss" }) then groups.WORLD_BOSS = true end
    if contains({ "delve daily", "delve dailies", "daily delve" })
        or (contains({ "delve" }) and contains({ "daily", "dailies" })) then
        groups.DELVE_DAILY = true
    end
    if contains({ "dungeon", "delve", "trial", "public dungeon" }) then groups.DUNGEON_DELVE = true end
    if contains({ "monster", "monsters", "enemy drops", "enemies", "factotum" }) then groups.MONSTER = true end
    if contains({ "antiquit", "excavat", "fishing", "fished", "reward coffer", "reward box", "treasure map", "daedric portal", "event", "daily crafting quest", "resource node" }) then
        groups.SPECIAL = true
    end
    return groups
end

local function rowMatchesSource(row, filter)
    if not filter or filter == "ALL" then return true end
    return row.sourceGroups and row.sourceGroups[filter] == true
end

local function baseRowsForType(filter)
    filter = filter or "ALL"
    if saved.uncoveredOnly then
        if filter == "ALL" then return uncoveredPlanRows end
        return uncoveredRowsByType[filter] or {}
    end
    if saved.coverageAudit then
        if filter == "ALL" then return allPlanRows end
        return allRowsByType[filter] or {}
    end
    if filter == "ALL" then return allMissingRows end
    return rowsByType[filter] or {}
end

local function countRowsForTypeAndFilters(typeFilter, sourceFilter, routeFilter)
    local count = 0
    for _, row in ipairs(baseRowsForType(typeFilter)) do
        local matchesSource = rowMatchesSource(row, sourceFilter)
        local matchesRoute = not routeFilter or routeFilter == "ALL" or (row.routeGroups and row.routeGroups[routeFilter] == true)
        if matchesSource and matchesRoute then count = count + 1 end
    end
    return count
end

local function rebuildRows()
    if not lckReady or not saved then return end
    ZO_ClearTable(rowsByType)
    ZO_ClearTable(allRowsByType)
    ZO_ClearTable(uncoveredRowsByType)
    allMissingRows = {}
    allPlanRows = {}
    uncoveredPlanRows = {}
    totals = { known = 0, missing = 0, noData = 0, total = 0, covered = 0, uncovered = 0 }
    for _, category in ipairs(typeOrder) do
        rowsByType[category] = {}
        allRowsByType[category] = {}
        uncoveredRowsByType[category] = {}
    end

    local character, server, charId = getSelectedCharacter()
    if not character then return end

    local itemIds = lck.GetItemIdsForCategory(lck.ITEM_CATEGORY_PLAN) or {}
    totals.total = #itemIds
    for _, planId in ipairs(itemIds) do
        local knowledge = lck.GetItemKnowledgeForCharacter(planId, server, charId)
        local known = knowledge == lck.KNOWLEDGE_KNOWN
        local unknown = knowledge == lck.KNOWLEDGE_UNKNOWN
        if known then totals.known = totals.known + 1 end
        if unknown then totals.missing = totals.missing + 1 end
        if not known and not unknown then totals.noData = totals.noData + 1 end
        local itemLink = lck.GetItemLinkFromItemId(planId)
        local name = lck.GetItemName(planId) or (itemLink and GetItemLinkName(itemLink)) or ("Plan " .. tostring(planId))
        local category = getPlanType(planId)
        local source, reference, url, sourceLevel = sourceForPlan(planId)
        local row = { id = planId, name = name, type = category, source = source, reference = reference, sourceUrl = url, sourceLevel = sourceLevel, known = known }
        row.sourceGroups = sourceGroupsForRow(row)
        row.routeGroups = routeGroupsForRow(row)
        allRowsByType[category][#allRowsByType[category] + 1] = row
        allPlanRows[#allPlanRows + 1] = row
        if source then
            totals.covered = totals.covered + 1
        else
            totals.uncovered = totals.uncovered + 1
            uncoveredRowsByType[category][#uncoveredRowsByType[category] + 1] = row
            uncoveredPlanRows[#uncoveredPlanRows + 1] = row
        end
        if unknown then
            rowsByType[category][#rowsByType[category] + 1] = row
            allMissingRows[#allMissingRows + 1] = row
        end
    end

    for _, category in ipairs(typeOrder) do
        sortRows(rowsByType[category])
        sortRows(allRowsByType[category])
    end
    sortRows(allMissingRows)
    sortRows(allPlanRows)
    sortRows(uncoveredPlanRows)
end

local function createLabel(parent, name, text, font)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    label:SetText(text or "")
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    return label
end

local function createButton(parent, name, text, width, height, onClick)
    local button = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    button:SetDimensions(width, height)
    button:SetText(text)
    button:SetFont("ZoFontGame")
    button:SetNormalFontColor(0.92, 0.9, 0.82, 1)
    button:SetHandler("OnClicked", onClick)
    return button
end

local function rowsForFilter(filter)
    local rows = baseRowsForType(filter)
    local sourceFilter = saved.sourceFilter or "ALL"
    local routeFilter = saved.routeFilter or "ALL"
    if sourceFilter == "ALL" and routeFilter == "ALL" then return rows end
    local filtered = {}
    for _, row in ipairs(rows) do
        local matchesSource = rowMatchesSource(row, sourceFilter)
        local matchesRoute = routeFilter == "ALL" or (row.routeGroups and row.routeGroups[routeFilter] == true)
        if matchesSource and matchesRoute then filtered[#filtered + 1] = row end
    end
    return filtered
end

local function encodeUrl(text)
    return (text:gsub("([^%w%-_%.~])", function(char)
        return string.format("%%%02X", string.byte(char))
    end))
end

local function searchTextForRow(row)
    return '"' .. row.name .. '" ESO furnishing plan source'
end

local function openGoogleSearch(row)
    if not RequestOpenUnsafeURL then return end
    local url = "https://www.google.com/search?q=" .. encodeUrl(searchTextForRow(row))
    RequestOpenUnsafeURL(url)
end

local function openSourcePage(row)
    if row.sourceUrl and RequestOpenUnsafeURL then RequestOpenUnsafeURL(row.sourceUrl) end
end

local function detailLinesForRow(row)
    local detailText
    if row.source then
        local sourceLabel = row.sourceLevel == "style-group" and "Style-group source: " or "Plan source: "
        detailText = sourceLabel .. row.source
        if row.reference then detailText = detailText .. "\nEvidence: " .. row.reference end
    else
        detailText = "No verified plan source is recorded yet.\nUse Google to research this plan."
    end
    return wrapTextLines(detailText, 76)
end

local function setupListRow(control, row)
    local name = control:GetNamedChild("Name")
    local source = control:GetNamedChild("Source")
    local expand = control:GetNamedChild("Expand")
    local search = control:GetNamedChild("Search")
    local expanded = expandedPlanId == row.id
    local shortSource = row.source and string.match(row.source, "^([^;%.]+)") or "not covered yet"
    if row.source and row.sourceLevel == "uesp-plan" then
        shortSource = string.match(row.source, "^UESP lists: ([^;]+)") or shortSource
        shortSource = string.match(shortSource, "^(.-) — ") or shortSource
        if #shortSource > 56 then shortSource = string.sub(shortSource, 1, 53) .. "..." end
    end
    name:SetText((expanded and "[-] " or "[+] ") .. row.name .. (row.known and "  [Known]" or ""))
    source:SetText(row.source and ("Source: " .. shortSource .. " | click name for details") or "Source: not covered yet | click Google")
    local function toggleExpanded()
        expandedPlanId = expandedPlanId == row.id and nil or row.id
        if zo_callLater then
            zo_callLater(refreshScrollRows, 0)
        else
            refreshScrollRows()
        end
    end
    if expand then
        expand:SetHandler("OnClicked", toggleExpanded)
        expand:SetHidden(false)
    else
        name:SetMouseEnabled(true)
        name:SetHandler("OnMouseUp", toggleExpanded)
        source:SetMouseEnabled(true)
        source:SetHandler("OnMouseUp", toggleExpanded)
    end

    local detailLines = detailLinesForRow(row)
    for index = 1, DETAIL_LINE_COUNT do
        local detail = control:GetNamedChild("Detail" .. index)
        if detail then
            detail:SetText(detailLines[index] or "")
            detail:SetHidden(not expanded or detailLines[index] == nil)
        end
    end

    local needsSource = row.source == nil
    search:SetHidden(not needsSource and not row.sourceUrl)
    search:SetText(needsSource and "Google" or "Source")
    search:SetHandler("OnClicked", function()
        if needsSource then openGoogleSearch(row) else openSourcePage(row) end
    end)
end

refreshScrollRows = function()
    if not scrollList then return end
    local rows = rowsForFilter(saved.typeFilter or "ALL")
    ZO_ScrollList_Clear(scrollList)
    local entries = ZO_ScrollList_GetDataList(scrollList)
    for _, row in ipairs(rows) do
        local dataType = 1
        if expandedPlanId == row.id then
            local lineCount = math.min(#detailLinesForRow(row), DETAIL_LINE_COUNT)
            dataType = lineCount + 1
        end
        entries[#entries + 1] = ZO_ScrollList_CreateDataEntry(dataType, row)
    end
    ZO_ScrollList_Commit(scrollList)
end

local renderWindow
local function selectType(category)
    saved.typeFilter = category
    renderWindow()
end

local function selectSource(filter)
    saved.sourceFilter = filter
    expandedPlanId = nil
    renderWindow()
end

local function selectRoute(filter)
    saved.routeFilter = filter
    expandedPlanId = nil
    renderWindow()
end

local function populateFilterDropdown(control, title, keys, selectedKey, getCount, onSelect)
    if not control or not control.m_comboBox then return end
    local combo = control.m_comboBox
    combo:ClearItems()
    for _, key in ipairs(keys) do
        local itemKey = key
        local itemText = (typeLabels[itemKey] or sourceFilterLabels[itemKey] or routeFilterLabels[itemKey]) .. " (" .. getCount(itemKey) .. ")"
        combo:AddItem(ZO_ComboBox:CreateItemEntry(itemText, function()
            onSelect(itemKey)
        end))
    end
    local selectedLabel = typeLabels[selectedKey] or sourceFilterLabels[selectedKey] or routeFilterLabels[selectedKey]
    local selectedCount = getCount(selectedKey)
    combo:SetSelectedItemText(title .. ": " .. selectedLabel .. " (" .. selectedCount .. ")")
end

renderWindow = function()
    if not window or not saved then return end
    local character, server = getSelectedCharacter()
    if character then
        statusLabel:SetText(string.format("Crafter: %s (%s)   |   %d known   |   %d missing", character.name, server, totals.known, totals.missing))
        if saved.uncoveredOnly then
            infoLabel:SetText("Only plans without a verified source are shown.")
        elseif saved.coverageAudit then
            infoLabel:SetText(string.format("Coverage audit: %d sourced; %d need a source.", totals.covered, totals.uncovered))
        elseif totals.noData > 0 then
            infoLabel:SetText(totals.noData .. " plans lack knowledge data and are excluded.")
        else
            infoLabel:SetText("Showing unlearned plans. Expand a row for source details.")
        end
    else
        statusLabel:SetText("Choose a crafter in Settings > Add-ons > Furnishing Plan Hunter")
        infoLabel:SetText("No character data is available yet.")
    end
    auditButton:SetText(saved.coverageAudit and "Show my missing plans" or "Coverage audit: all plans")
    noSourceButton:SetText(saved.uncoveredOnly and "Full coverage audit" or ("Only plans without source (" .. totals.uncovered .. ")"))
    noSourceButton:SetNormalFontColor(saved.uncoveredOnly and 0.45 or 0.92, saved.uncoveredOnly and 1 or 0.9, saved.uncoveredOnly and 0.45 or 0.82, 1)
    populateFilterDropdown(typeDropdown, "Plan type", typeOrder, saved.typeFilter or "ALL", function(key)
        return countRowsForTypeAndFilters(key, saved.sourceFilter or "ALL", saved.routeFilter or "ALL")
    end, selectType)
    populateFilterDropdown(sourceDropdown, "Source", sourceFilterOrder, saved.sourceFilter or "ALL", function(key)
        return countRowsForTypeAndFilters(saved.typeFilter or "ALL", key, saved.routeFilter or "ALL")
    end, selectSource)
    populateFilterDropdown(routeDropdown, "Farm method", routeFilterOrder, saved.routeFilter or "ALL", function(key)
        return countRowsForTypeAndFilters(saved.typeFilter or "ALL", saved.sourceFilter or "ALL", key)
    end, selectRoute)
    refreshScrollRows()
end

local function createWindow()
    if window then return end
    window = WINDOW_MANAGER:CreateTopLevelWindow("FurnishingPlanHunterWindow")
    window:SetDimensions(820, 690)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    if saved.windowLeft and saved.windowTop then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.windowLeft, saved.windowTop)
    else
        window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    window:SetHandler("OnMoveStop", function(control)
        saved.windowLeft = control:GetLeft()
        saved.windowTop = control:GetTop()
    end)
    local background = WINDOW_MANAGER:CreateControl("FurnishingPlanHunterWindowBackground", window, CT_BACKDROP)
    background:SetAnchorFill()
    background:SetCenterColor(0.035, 0.045, 0.055, 0.97)
    background:SetEdgeColor(0.25, 0.3, 0.32, 1)
    local title = createLabel(window, "FurnishingPlanHunterTitle", "Furnishing Plan Hunter v0.9.14-alpha", "ZoFontWinH2")
    title:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 14)
    title:SetDimensions(700, 30)
    local closeButton = createButton(window, "FurnishingPlanHunterClose", "X", 30, 30, function() window:SetHidden(true) end)
    closeButton:SetAnchor(TOPRIGHT, window, TOPRIGHT, -10, 10)
    statusLabel = createLabel(window, "FurnishingPlanHunterStatus", "Loading character data...", "ZoFontGameLarge")
    statusLabel:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 52)
    statusLabel:SetDimensions(780, 24)
    infoLabel = createLabel(window, "FurnishingPlanHunterInfo", "", "ZoFontGame")
    infoLabel:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 75)
    infoLabel:SetDimensions(350, 26)
    auditButton = createButton(window, "FurnishingPlanHunterAudit", "Coverage audit: all plans", 190, 28, function()
        saved.coverageAudit = not saved.coverageAudit
        if not saved.coverageAudit then saved.uncoveredOnly = false end
        renderWindow()
    end)
    auditButton:SetAnchor(TOPRIGHT, window, TOPRIGHT, -52, 75)
    noSourceButton = createButton(window, "FurnishingPlanHunterUncovered", "Only plans without source", 190, 28, function()
        saved.uncoveredOnly = not saved.uncoveredOnly
        if saved.uncoveredOnly then
            saved.coverageAudit = true
            saved.sourceFilter = "ALL"
        end
        expandedPlanId = nil
        renderWindow()
    end)
    noSourceButton:SetAnchor(TOPRIGHT, window, TOPRIGHT, -250, 75)
    local dropdownTitles = { "Plan type", "Source", "Farm method" }
    local dropdownNames = { "FurnishingPlanHunterTypeDropdown", "FurnishingPlanHunterSourceDropdown", "FurnishingPlanHunterRouteDropdown" }
    local dropdownRefs = {}
    for index = 1, 3 do
        local x = 18 + ((index - 1) * 267)
        local label = createLabel(window, dropdownNames[index] .. "Label", dropdownTitles[index], "ZoFontGame")
        label:SetAnchor(TOPLEFT, window, TOPLEFT, x + 3, 104)
        label:SetDimensions(250, 22)
        local dropdown = WINDOW_MANAGER:CreateControlFromVirtual(dropdownNames[index], window, "ZO_ComboBox")
        dropdown:SetDimensions(250, 34)
        dropdown:ClearAnchors()
        dropdown:SetAnchor(TOPLEFT, window, TOPLEFT, x, 126)
        dropdown.m_comboBox:SetSortsItems(false)
        dropdown.m_comboBox:SetFont("ZoFontGame")
        dropdown.m_comboBox:SetSpacing(2)
        dropdownRefs[index] = dropdown
    end
    typeDropdown, sourceDropdown, routeDropdown = dropdownRefs[1], dropdownRefs[2], dropdownRefs[3]
    scrollList = WINDOW_MANAGER:CreateControlFromVirtual("FurnishingPlanHunterScrollList", window, "ZO_ScrollList")
    scrollList:SetAnchor(TOPLEFT, window, TOPLEFT, 18, 168)
    scrollList:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -18, -18)
    for dataType = 1, DETAIL_LINE_COUNT + 1 do
        local height = 52
        if dataType > 1 then height = 52 + ((dataType - 1) * DETAIL_LINE_HEIGHT) end
        ZO_ScrollList_AddDataType(scrollList, dataType, "FurnishingPlanHunterRowTemplate", height, setupListRow)
    end
    ZO_ScrollList_EnableHighlight(scrollList, "ZO_ThinListHighlight")
    renderWindow()
end

local function toggleWindow()
    if not window then createWindow() end
    window:SetHidden(not window:IsHidden())
    if not window:IsHidden() then renderWindow() end
end

local function createToggleButton()
    if toggleButtonWindow then return end
    toggleButtonWindow = WINDOW_MANAGER:CreateTopLevelWindow("FurnishingPlanHunterToggleButtonWindow")
    toggleButtonWindow:SetDimensions(80, 80)
    if saved.toggleLeft and saved.toggleTop then
        toggleButtonWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.toggleLeft, saved.toggleTop)
    else
        toggleButtonWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 16, 200)
    end
    toggleButtonWindow:SetMouseEnabled(true)
    toggleButtonWindow:SetMovable(true)
    toggleButtonWindow:SetClampedToScreen(true)
    toggleButtonWindow:SetDrawTier(DT_HIGH)
    toggleButtonWindow:SetDrawLayer(DL_OVERLAY)
    toggleButtonWindow:SetHidden(false)
    toggleButtonWindow:SetHandler("OnMoveStop", function(control)
        saved.toggleLeft = control:GetLeft()
        saved.toggleTop = control:GetTop()
    end)

    local wreath = WINDOW_MANAGER:CreateControl("FurnishingPlanHunterToggleWreath", toggleButtonWindow, CT_TEXTURE)
    wreath:SetDimensions(80, 80)
    wreath:SetAnchor(CENTER, toggleButtonWindow, CENTER, 0, 0)
    wreath:SetTexture("FurnishingPlanHunter/assets/fph_medallion.dds")
    wreath:SetMouseEnabled(false)

    local document = WINDOW_MANAGER:CreateControl("FurnishingPlanHunterToggleDocument", toggleButtonWindow, CT_TEXTURE)
    document:SetDimensions(20, 27)
    document:SetAnchor(CENTER, toggleButtonWindow, CENTER, 0, 0)
    document:SetTexture("/esoui/art/icons/store_experiencescroll_001.dds")
    document:SetMouseEnabled(false)

    local dragStartLeft, dragStartTop
    toggleButtonWindow:SetHandler("OnMouseDown", function(control, mouseButton)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            dragStartLeft = control:GetLeft()
            dragStartTop = control:GetTop()
            control:StartMovingOrResizing()
        end
    end)
    toggleButtonWindow:SetHandler("OnMouseUp", function(control, mouseButton)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            control:StopMovingOrResizing()
            local left = control:GetLeft()
            local top = control:GetTop()
            local moved = math.abs((dragStartLeft or left) - left) > 2 or math.abs((dragStartTop or top) - top) > 2
            saved.toggleLeft = left
            saved.toggleTop = top
            if not moved then toggleWindow() end
        end
    end)
    toggleButtonWindow:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, BOTTOM, 0, 8)
        InformationTooltip:AddLine("Furnishing Plan Hunter — show/hide", "ZoFontGame")
        InformationTooltip:AddLine("Drag to move the button", "ZoFontGameSmall")
    end)
    toggleButtonWindow:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
end

local function registerSettings()
    if optionsRegistered or not lam or not lckReady then return end
    optionsRegistered = true
    refreshCrafterChoices()
    lam:RegisterAddonPanel(PANEL_ID, {
        type = "panel",
        name = "Furnishing Plan Hunter",
        displayName = "Furnishing Plan Hunter",
        author = "Punk",
        version = "0.9.14-alpha",
        registerForRefresh = true,
        registerForDefaults = true,
    })
    lam:RegisterOptionControls(PANEL_ID, {
        {
            type = "description",
            text = "Choose one crafter. Learned plans are hidden from the goal list.",
        },
        {
            type = "dropdown",
            name = "Crafter",
            tooltip = "The missing-plan list is calculated only for this character.",
            choices = crafterChoices,
            choicesValues = crafterValues,
            getFunc = function() return saved.crafterKey or "NONE" end,
            setFunc = function(value)
                if value ~= "NONE" then
                    saved.crafterKey = value
                    rebuildRows()
                    renderWindow()
                end
            end,
            width = "full",
            default = nil,
        },
        {
            type = "button",
            name = "Toggle plan list",
            func = toggleWindow,
            width = "full",
        },
    })
end

local function onLCKReady()
    if not lck then return end
    lckReady = true
    ensureCrafterSelection()
    refreshCrafterChoices()
    registerSettings()
    if lfcReady then buildFolioSources() end
    rebuildRows()
    if window then renderWindow() end
end

local function onKnowledgeUpdate()
    if not lckReady then return end
    ensureCrafterSelection()
    refreshCrafterChoices()
    rebuildRows()
    if window then renderWindow() end
end

local function onPlayerActivated()
    if not lckReady and lck and lck.GetServerList and #lck.GetServerList() > 0 then
        onLCKReady()
    end
end

local function onAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    saved = ZO_SavedVars:NewAccountWide("FurnishingPlanHunterSaved", 1, nil, defaults)
    saved.sourceFilter = saved.sourceFilter or "ALL"
    saved.routeFilter = saved.routeFilter or "ALL"
    createWindow()
    createToggleButton()
    SLASH_COMMANDS["/fph"] = toggleWindow
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "PlayerActivated", EVENT_PLAYER_ACTIVATED, onPlayerActivated)

    if lck and lck.RegisterForCallback then
        lck.RegisterForCallback(ADDON_NAME, lck.EVENT_INITIALIZED, onLCKReady)
        lck.RegisterForCallback(ADDON_NAME, lck.EVENT_UPDATE_REFRESH, onKnowledgeUpdate)
        if lck.GetServerList and #lck.GetServerList() > 0 then onLCKReady() end
    end

    if lfc and lfc.OnReady then
        lfc.OnReady(function()
            lfcReady = true
            if lckReady then
                buildFolioSources()
                rebuildRows()
                if window then renderWindow() end
            end
        end)
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, onAddonLoaded)
