local this = InventoryCompanion

local definitions = {
    { id = "craftedByMe", name = "Crafting: Created by me", label = "Created by me" },
    { id = "notCraftedByMe", name = "Crafting: Not created by me", label = "Not created by me" },
    { id = "craftedByAccount", name = "Crafting: Created by my account", label = "Created by my account" },
    { id = "craftedByCharacter", name = "Crafting: Created by selected character", label = "Crafted by ...",
        characterParameter = true },
    { id = "dailyWritBlacksmithing", name = "Crafting: Daily Writ Items (Blacksmithing)", label = "Daily Writ Items (Blacksmithing)" },
    { id = "dailyWritClothing", name = "Crafting: Daily Writ Items (Clothing)", label = "Daily Writ Items (Clothing)" },
    { id = "dailyWritWoodworking", name = "Crafting: Daily Writ Items (Woodworking)", label = "Daily Writ Items (Woodworking)" },
    { id = "dailyWritJewelry", name = "Crafting: Daily Writ Items (Jewelry)", label = "Daily Writ Items (Jewelry)" },
    { id = "dailyWritEnchanting", name = "Crafting: Daily Writ Items (Enchanting)", label = "Daily Writ Items (Enchanting)" },
    { id = "dailyWritProvisioning", name = "Crafting: Daily Writ Items (Provisioning)", label = "Daily Writ Items (Provisioning)" },
    { id = "dailyWritAlchemy", name = "Crafting: Daily Writ Items (Alchemy)", label = "Daily Writ Items (Alchemy)" },
    { id = "bindOnEquip", name = "Items: Bind on equip", label = "Bind on equip" },
    { id = "junk", name = "Items: Marked as junk", label = "Marked as junk" },
    { id = "stolen", name = "Items: Stolen", label = "Stolen" },
    { id = "treasure", name = "Items: Treasures", label = "Treasures" },
    { id = "ttcTrash", name = "TTC: Trash", label = "TTC Trash" },
    { id = "ttcTreasure", name = "TTC: Valuable", label = "TTC Valuable" },
    { id = "ttcJackpot", name = "TTC: Jackpot", label = "TTC Jackpot" },
    { id = "ttcUnknown", name = "TTC: Unknown", label = "Unknown TTC" },
    { id = "myAlliance", name = "PVP (My Alliance)", label = "PVP (My Alliance)" },
    { id = "otherAlliance", name = "PVP (Not My Alliance)", label = "PVP (Not My Alliance)" },
    { id = "tradeableBindOnEquip", name = "Tradeable: Bind on equip (tradeable)", label = "Bind on equip (tradeable)" },
    { id = "tradeableBindOnPickup", name = "Tradeable: Tradeable bind on pickup", label = "Tradeable bind on pickup" },
}
local definitionsById = {}
for _, definition in ipairs(definitions) do
    assert(definitionsById[definition.id] == nil, "Duplicate item filter definition: " .. definition.id)
    definitionsById[definition.id] = definition
end

local dailyWritItems = {
    dailyWritBlacksmithing = { 43537, 43538, 43539, 43540, 43541, 43562, 43531, 43534, 43535 },
    dailyWritClothing = { 43552, 43554, 43543, 43544, 43546, 43563, 43564, 43547, 43548 },
    dailyWritWoodworking = { 43560, 43549, 43556, 43557, 43558, 43559 },
    dailyWritJewelry = { 43536, 43561 },
    dailyWritEnchanting = { 26582, 26580, 26588 },
    dailyWritProvisioning = {
        33819, 33606, 28281, 33612, 28354, 33600, 33837, 33945, 28321, 33933,
        33526, 33939, 33825, 28409, 33813, 28401, 28405, 33484, 33630, 33490,
        33672, 33478, 33624, 42814, 34005, 28338, 33957, 28342, 33963, 33552,
        28457, 28394, 28417, 28398, 28421, 33520, 33642, 33789, 33684, 33514,
        33636, 42790, 34017, 28346, 33969, 28350, 33975, 33587, 28465, 33575,
        28425, 33581, 28429, 33903, 28473, 33909, 28513, 33897, 28433, 43094,
        28444, 32160, 28402, 43088, 33602, 68235, 68263, 68239, 68257, 68236, 68260,
    },
}
local dailyWritIds = {}
for id, items in pairs(dailyWritItems) do
    local ids = {}
    for _, itemId in ipairs(items) do
        assert(not ids[itemId], "Duplicate daily writ item ID: " .. tostring(itemId))
        ids[itemId] = true
    end
    dailyWritIds[id] = ids
end

local allianceItems = {
    { 36567, 27970, 27973, 64515, 27964, 27967, 44770, 27105, 44768, 44769, 64512, 64520, 27136, 29533 },
    { 36568, 27971, 27974, 64516, 27965, 27968, 44777, 27114, 44775, 44776, 64513, 64519, 27850, 29534 },
    { 36569, 27972, 27975, 64517, 27966, 27969, 44773, 27115, 44771, 44772, 64514, 64518, 27835, 29535 },
}
local allianceByItem = {}
for alliance, items in ipairs(allianceItems) do
    for _, itemId in ipairs(items) do
        assert(allianceByItem[itemId] == nil, "Duplicate alliance item ID: " .. tostring(itemId))
        allianceByItem[itemId] = alliance
    end
end

local filters = {}
this.ItemFilters = filters

function filters.MatchesDailyWritCatalog(id, itemId)
    local catalog = dailyWritIds[id]
    assert(catalog ~= nil, "Unknown daily writ item catalog: " .. tostring(id))
    assert(type(itemId) == "number" and itemId > 0 and itemId % 1 == 0,
        "Daily writ matching requires a positive item ID")
    return catalog[itemId] == true
end

function filters.MatchesDailyWritAlchemy(itemId, level, championPoints)
    assert(type(itemId) == "number" and itemId > 0 and itemId % 1 == 0,
        "Alchemy writ matching requires a positive item ID")
    assert(type(level) == "number" and level >= 0 and level % 1 == 0
        and type(championPoints) == "number" and championPoints >= 0 and championPoints % 1 == 0,
        "Alchemy writ matching requires item level and champion points")
    if itemId == 54339 or itemId == 54340 or itemId == 54341 then
        if championPoints > 0 then return championPoints == 10 or championPoints == 50 or championPoints == 150 end
        return level == 3 or level == 20 or level == 30 or level == 40
    elseif itemId == 44809 then
        return championPoints == 0 and (level == 3 or level == 40)
    elseif itemId == 44815 then
        return championPoints == 10 or championPoints == 0 and level == 20
    elseif itemId == 44812 then
        return championPoints == 50 or championPoints == 150 or championPoints == 0 and level == 30
    elseif itemId == 76826 or itemId == 76827 or itemId == 76829 or itemId == 76831 then
        return championPoints == 150
    end
    return false
end

local unknown = {}
local reportedUnavailable = {}

function filters.RunWithIsolatedDiagnostics(callback)
    local previous = reportedUnavailable
    reportedUnavailable = {}
    local ok, result = pcall(callback)
    reportedUnavailable = previous
    if not ok then error(result, 0) end
    return result
end

local function ReportUnavailable(key, detail)
    if not reportedUnavailable[key] then
        reportedUnavailable[key] = true
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Item filter prerequisite unavailable: " .. detail
            .. ". Matching may omit items for safety.")
    end
end

function filters.NewFacts(itemLink, bagId, slotIndex)
    assert(type(itemLink) == "string" and itemLink ~= "", "Item filter facts require an item link")
    return { itemLink = itemLink, bagId = bagId, slotIndex = slotIndex, values = {} }
end

local function ReadFact(facts, key, read)
    local value = facts.values[key]
    if value == nil then
        value = read()
        if value == nil then
            ReportUnavailable(key, key)
            value = unknown
        end
        facts.values[key] = value
    end
    if value ~= unknown then return value end
end

local function ReadLinkFact(facts, key, apiName, expectedType)
    return ReadFact(facts, key, function()
        local api = _G[apiName]
        if type(api) ~= "function" then return nil end
        local value = api(facts.itemLink)
        if type(value) == expectedType then return value end
    end)
end

local function ReadSlotFact(facts, key, apiName, expectedType)
    return ReadFact(facts, key, function()
        local api = _G[apiName]
        if type(api) ~= "function" or type(facts.bagId) ~= "number"
            or type(facts.slotIndex) ~= "number" then return nil end
        local value = api(facts.bagId, facts.slotIndex)
        if type(value) == expectedType then return value end
    end)
end

function filters.GetCharacterNames()
    if type(GetNumCharacters) ~= "function" or type(GetCharacterInfo) ~= "function" then
        return nil, "Character information is unavailable for the selected filter."
    end
    local count = GetNumCharacters()
    if type(count) ~= "number" or count < 0 or count % 1 ~= 0 then
        return nil, "Character information is unavailable for the selected filter."
    end
    local names = {}
    for index = 1, count do
        local name = GetCharacterInfo(index)
        if type(name) ~= "string" or name == "" then
            return nil, "Character information is unavailable for the selected filter."
        end
        names[#names + 1] = name
    end
    return names
end

local function ReadRoster(facts)
    return ReadFact(facts, "roster", function()
        local characterNames = filters.GetCharacterNames()
        if characterNames == nil then return nil end
        local names = {}
        for _, name in ipairs(characterNames) do names[name] = true end
        return names
    end)
end

local function ReadCreator(facts)
    return ReadFact(facts, "creator", function()
        if type(GetItemCreatorName) ~= "function" or type(facts.bagId) ~= "number"
            or type(facts.slotIndex) ~= "number" then return nil end
        local creator = GetItemCreatorName(facts.bagId, facts.slotIndex)
        if creator == nil then return "" end
        if type(creator) == "string" then return creator end
    end)
end

local function ReadItemId(facts)
    return ReadFact(facts, "itemId", function()
        if type(GetItemLinkItemId) ~= "function" then return nil end
        local itemId = GetItemLinkItemId(facts.itemLink)
        if type(itemId) == "number" and itemId > 0 and itemId % 1 == 0 then return itemId end
    end)
end

local function IsTradeable(facts)
    local bound = ReadLinkFact(facts, "bound", "IsItemLinkBound", "boolean")
    local stolen = ReadSlotFact(facts, "stolen", "IsItemStolen", "boolean")
    local locked = ReadSlotFact(facts, "locked", "IsItemPlayerLocked", "boolean")
    if bound == true or stolen == true or locked == true then return false end
    if bound == nil or stolen == nil or locked == nil then return nil end
    return true
end

function filters.Evaluate(condition, facts)
    assert(type(condition) == "table" and (definitionsById[condition.id] or condition.id == "__ttcBand"),
        "Item filter evaluation requires a known condition")
    assert(type(facts) == "table" and type(facts.values) == "table",
        "Item filter evaluation requires a fact context")
    local id = condition.id
    if id == "ttcTrash" or id == "ttcTreasure" or id == "ttcJackpot"
        or id == "ttcUnknown" or id == "__ttcBand" then
        local band = ReadFact(facts, "ttcBand", function()
            return this.TamrielTradeCentre.ClassifyItem(facts.itemLink, facts.bagId, facts.slotIndex)
        end)
        if band == nil then return nil end
        if id == "__ttcBand" then
            assert(type(condition.band) == "string", "TTC band condition requires a band")
            return band == condition.band
        end
        if id == "ttcTrash" then return band == "trash" end
        if id == "ttcTreasure" then return band == "treasure" end
        if id == "ttcJackpot" then return band == "jackpot" end
        return band == "noData"
    elseif id == "craftedByMe" or id == "notCraftedByMe" then
        local creator = ReadCreator(facts)
        local player = ReadFact(facts, "player", function()
            if type(GetUnitName) ~= "function" then return nil end
            local name = GetUnitName("player")
            if type(name) == "string" and name ~= "" then return name end
        end)
        if creator == nil or player == nil then return nil end
        if id == "notCraftedByMe" then return creator ~= player end
        return creator ~= "" and creator == player
    elseif id == "craftedByAccount" or id == "craftedByCharacter" then
        local roster = ReadRoster(facts)
        if roster == nil then return nil end
        if id == "craftedByCharacter" then
            assert(type(condition.characterName) == "string" and condition.characterName ~= "",
                "Selected-character filter requires a character name")
            if not roster[condition.characterName] then
                ReportUnavailable("character:" .. condition.characterName,
                    "selected character " .. condition.characterName)
                return nil
            end
        end
        local creator = ReadCreator(facts)
        if creator == nil then return nil end
        if id == "craftedByCharacter" then return creator == condition.characterName end
        return roster[creator] == true
    elseif dailyWritIds[id] then
        local itemId = ReadItemId(facts)
        if itemId == nil then return nil end
        return filters.MatchesDailyWritCatalog(id, itemId)
    elseif id == "dailyWritAlchemy" then
        local itemId = ReadItemId(facts)
        if itemId == nil then return nil end
        local level = ReadLinkFact(facts, "level", "GetItemLinkRequiredLevel", "number")
        local championPoints = ReadLinkFact(facts, "championPoints", "GetItemLinkRequiredChampionPoints", "number")
        if level == nil or championPoints == nil then return nil end
        if level < 0 or level % 1 ~= 0 or championPoints < 0 or championPoints % 1 ~= 0 then
            ReportUnavailable("alchemy tier", "alchemy item level or champion points")
            return nil
        end
        return filters.MatchesDailyWritAlchemy(itemId, level, championPoints)
    elseif id == "junk" then
        return ReadSlotFact(facts, "junk", "IsItemJunk", "boolean")
    elseif id == "stolen" then
        return ReadSlotFact(facts, "stolen", "IsItemStolen", "boolean")
    elseif id == "treasure" then
        local itemTypes = ReadFact(facts, "itemTypes", function()
            if type(GetItemLinkItemType) ~= "function" then return nil end
            local itemType, specializedType = GetItemLinkItemType(facts.itemLink)
            if type(itemType) ~= "number" or type(specializedType) ~= "number" then return nil end
            return { itemType, specializedType }
        end)
        if itemTypes == nil then return nil end
        if ITEMTYPE_TREASURE == nil or SPECIALIZED_ITEMTYPE_TREASURE == nil then
            ReportUnavailable("treasure types", "treasure item types")
            return nil
        end
        return itemTypes[1] == ITEMTYPE_TREASURE or itemTypes[2] == SPECIALIZED_ITEMTYPE_TREASURE
    elseif id == "myAlliance" or id == "otherAlliance" then
        local itemId = ReadItemId(facts)
        if itemId == nil then return nil end
        local alliance = allianceByItem[itemId]
        if alliance == nil then return false end
        local current = ReadFact(facts, "alliance", function()
            if type(GetUnitAlliance) ~= "function" then return nil end
            local value = GetUnitAlliance("player")
            if type(value) ~= "number" then return nil end
            if value == ALLIANCE_ALDMERI_DOMINION then return 1 end
            if value == ALLIANCE_EBONHEART_PACT then return 2 end
            if value == ALLIANCE_DAGGERFALL_COVENANT then return 3 end
        end)
        if current == nil then return nil end
        if id == "myAlliance" then return alliance == current end
        return alliance ~= current
    end
    local bindType = ReadLinkFact(facts, "bindType", "GetItemLinkBindType", "number")
    if bindType == nil then return nil end
    if BIND_TYPE_ON_EQUIP == nil or BIND_TYPE_ON_PICKUP == nil then
        ReportUnavailable("bind types", "item binding types")
        return nil
    end
    if id == "bindOnEquip" then return bindType == BIND_TYPE_ON_EQUIP end
    if id == "tradeableBindOnEquip" then
        if bindType ~= BIND_TYPE_ON_EQUIP then return false end
        return IsTradeable(facts)
    end
    assert(id == "tradeableBindOnPickup", "Unhandled item filter: " .. tostring(id))
    if bindType ~= BIND_TYPE_ON_PICKUP then return false end
    local temporary = ReadSlotFact(facts, "bopTradeable", "IsItemBoPAndTradeable", "boolean")
    local stolen = ReadSlotFact(facts, "stolen", "IsItemStolen", "boolean")
    local locked = ReadSlotFact(facts, "locked", "IsItemPlayerLocked", "boolean")
    if temporary == false or stolen == true or locked == true then return false end
    if temporary == nil or stolen == nil or locked == nil then return nil end
    return true
end

function filters.GetDefinitions()
    local result = {}
    for index, definition in ipairs(definitions) do
        result[index] = {
            id = definition.id,
            name = definition.name,
            label = definition.label,
            characterParameter = definition.characterParameter == true,
        }
    end
    return result
end

function filters.Validate(conditions, context)
    assert(type(conditions) == "table", context .. " must be a table")
    for key in pairs(conditions) do
        assert(key == "include" or key == "exclude", context .. " has an unknown field: " .. tostring(key))
    end
    for _, kind in ipairs({ "include", "exclude" }) do
        local list = conditions[kind]
        assert(type(list) == "table", context .. "." .. kind .. " must be a dense array")
        local count, seen = 0, {}
        for index, entry in pairs(list) do
            assert(type(index) == "number" and index >= 1 and index < math.huge and index % 1 == 0,
                context .. "." .. kind .. " has an invalid index")
            local path = context .. "." .. kind .. "[" .. tostring(index) .. "]"
            assert(type(entry) == "table", path .. " must be a table")
            assert(type(entry.id) == "string" and definitionsById[entry.id], path .. " has an unknown filter ID")
            local definition = definitionsById[entry.id]
            for key in pairs(entry) do
                assert(key == "id" or key == "characterName" and definition.characterParameter,
                    path .. " has an unknown field: " .. tostring(key))
            end
            if definition.characterParameter then
                assert(type(entry.characterName) == "string" and entry.characterName:match("%S"),
                    path .. ".characterName must be a non-empty string")
            end
            local identity = entry.id .. "\0" .. (entry.characterName or "")
            assert(not seen[identity], path .. " repeats a filter")
            seen[identity] = true
            count = count + 1
        end
        for index = 1, count do
            assert(rawget(list, index) ~= nil, context .. "." .. kind .. " must not contain holes")
        end
    end
    assert(#conditions.include + #conditions.exclude > 0, context .. " must contain a filter")
end
