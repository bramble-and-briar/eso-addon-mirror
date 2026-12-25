-----------------------------------------------------------------------------------
-- GoA UA Patch for AwesomeGuildStore - Search.lua: пошук українськими назвами
--
-- Підказки дає рушій гри з файлів gamedata/lang/ua_itemnames.dat (їх збирає ESO_UA_GoA:
-- англійські назви + українські). Знайдене на сервері AGS ще раз фільтрує за назвою речі. Тут:
--  1. регістр: Lua-функція lower не знає кирилиці, тому «похвальби» не знаходило «Похвальби»;
--  2. англійська назва знаходить річ з українською. Хеш назви = ID предмета * 1024 (+ матеріал чи якість),
--     тож зі знайдених англійських назв отримуємо ID, а з них українські назви речей;
--  3. хеші українських назв надсилаємо серверу лише тоді, коли вони збігаються з англійськими
--     (перевіряємо щоразу в грі; 2026-12-24 збігалися). Інакше AGS перебирає сторінки сам.
-----------------------------------------------------------------------------------
local M = GoA_AGS_UA
if not M.enabled then return end

local AGS = AwesomeGuildStore
local EVENT_NAMESPACE = "GoA_AwesomeGuildStoreUAPatch"
local logger = LibDebugLogger and LibDebugLogger(EVENT_NAMESPACE)

local LOWER = {}
do
    local upper = "АБВГҐДЕЄЁЖЗИІЇЙКЛМНОПРСТУФХЦЧШЩЬЮЯЪЫЭ"
    local lower = "абвгґдеєёжзиіїйклмнопрстуфхцчшщьюяъыэ"
    for i = 1, #upper, 2 do LOWER[upper:sub(i, i + 1)] = lower:sub(i, i + 1) end
end

local function LowerCyrillic(text)
    text = text:gsub("[\208\210][\128-\191]", LOWER)
    return (text:gsub("\226\128\153", "'"):gsub("\202\188", "'")) -- ’ ʼ -> ' (так у назвах речей)
end

local function HasCyrillic(text)
    return text:find("[\208-\210][\128-\191]") ~= nil
end

local function Normalize(text)
    return LowerCyrillic(text:lower())
end

local HASH_ITEM_ID = 1024

local function ItemName(itemId)
    local link = ("|H1:item:%d:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"):format(itemId)
    return (GetItemLinkName(link):gsub("%^.*$", ""))
end

-- англійський текст пошуку -> { [українська назва речі] = true }
local namesByEnglishText = {}

local function RememberNames(text, result, searchManager)
    if M.hashIsItemId == false then return end
    local key = Normalize(text)
    local names = namesByEnglishText[key] or {}
    namesByEnglishText[key] = names
    local changed = false
    for _, hash in ipairs(result.hashes) do
        if hash % HASH_ITEM_ID == 0 then
            local name = Normalize(ItemName(hash / HASH_ITEM_ID))
            if name ~= "" and not names[name] then
                names[name] = true
                changed = true
            end
        end
    end
    -- результати вже могли відфільтруватися без цих назв: оновити
    local guildId = GetSelectedTradingHouseGuildId()
    if changed and guildId then
        searchManager.itemDatabase:GetItemView(guildId):MarkDirty()
        searchManager:RequestResultUpdate()
    end
end

M.Guard("name matcher", function()
    local ItemNameMatcher = AGS.class.ItemNameMatcher
    local originalMatchText = ItemNameMatcher.MatchText
    function ItemNameMatcher:MatchText(text)
        text = LowerCyrillic(text)
        local previous = self.pendingMatch
        local promise = originalMatchText(self, text)
        if promise ~= previous and not HasCyrillic(text) then
            promise:Then(function(result) RememberNames(text, result, self.searchManager) end, function() end)
        end
        return promise
    end
end)

-- Кілька англійських назв можуть мати одну українську (пояс, кушак, пасок): у списку показуємо її раз
M.Guard("suggestions", function()
    ZO_PostHook(ZO_TradingHouseNameSearchAutoComplete, "ShowListForNameSearch", function(self)
        if not self:IsMenuOpen() then return end
        local entries = ZO_ScrollList_GetDataList(self.menuList)
        local seen, count = {}, 0
        for i = 1, #entries do
            local entry = entries[i]
            entries[i] = nil
            if not seen[entry.data.name] then
                seen[entry.data.name] = true
                count = count + 1
                entries[count] = entry
            end
        end
        ZO_ScrollList_SetHeight(self.menuList, zo_min(ZO_TRADING_HOUSE_NAME_SEARCH_AUTOCOMPLETE_MAX_HEIGHT,
            count * ZO_TRADING_HOUSE_NAME_SEARCH_AUTOCOMPLETE_ENTRY_HEIGHT))
        ZO_ScrollList_Commit(self.menuList)
    end)
end)

M.Guard("text filter", function()
    local TextFilter = AGS.class.TextFilter
    local originalApplyToSearch = TextFilter.ApplyToSearch
    local cache = {}

    function TextFilter:ApplyToSearch(request)
        if self.result and HasCyrillic(self:GetText()) and M.hashesMatch ~= true then return end
        return originalApplyToSearch(self, request)
    end

    function TextFilter:SetUpLocalFilter(searchTerm)
        if searchTerm == "" then return false end
        self.searchTerm = Normalize(searchTerm)
        self.namesOfEnglishText = namesByEnglishText[self.searchTerm]
        return true
    end

    function TextFilter:FilterLocalResult(itemData)
        local itemLink = itemData.itemLink
        local haystack = cache[itemLink]
        if not haystack then
            local _, setName = GetItemLinkSetInfo(itemLink)
            haystack = Normalize(table.concat({ itemData.name, itemLink, setName or "" }, "\n"))
            cache[itemLink] = haystack
        end
        if LibTextFilter:Filter(haystack, self.searchTerm) then return true end
        local names = self.namesOfEnglishText
        return names ~= nil and names[Normalize((itemData.name:gsub("%^.*$", "")))] == true
    end
end)

-----------------------------------------------------------------------------------
-- Перевірка хешів: та сама річ, знайдена за англійською й за українською назвою
-----------------------------------------------------------------------------------
local PROBES = { -- ID предмета, його англійська назва
    { 54177, "Dreugh Wax" },
    { 54173, "Tempering Alloy" },
    -- одна українська назва («Пасок Асасина») на три англійські: лише для журналу (українська дає перший хеш)
    { 121585, "Assassin's Belt", true },
    { 121570, "Assassin's Girdle", true },
    { 121578, "Assassin's Sash", true },
}

local queue, results, taskId
M.probes = {}

local function FinishProbes()
    local same, different = 0, 0
    M.probes = {}
    for i, probe in ipairs(PROBES) do
        local en, ua = results[i * 2 - 1], results[i * 2]
        M.probes[i] = ("%s = %s / %s = %s"):format(probe[2], en or "-", ItemName(probe[1]), ua or "-")
        if logger then logger:Info("name hash: %s", M.probes[i]) end
        if en and ua and not probe[3] then
            if en == ua then same = same + 1 else different = different + 1 end
            M.hashIsItemId = (en == probe[1] * HASH_ITEM_ID)
        end
    end
    if same + different > 0 then M.hashesMatch = (different == 0) end
    if logger then logger:Info("name hashes match: %s", tostring(M.hashesMatch)) end
end

local function NextProbe()
    local text = queue[#results + 1]
    if text == nil then
        queue, taskId = nil, nil
        FinishProbes()
    else
        taskId = MatchTradingHouseItemNames(LowerCyrillic(text))
    end
end

local function StartProbes()
    if M.hashesMatch ~= nil then return end
    queue, results = {}, {}
    for _, probe in ipairs(PROBES) do
        queue[#queue + 1] = probe[2]
        queue[#queue + 1] = ItemName(probe[1])
    end
    NextProbe()
end
M.StartProbes = StartProbes

EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_MATCH_TRADING_HOUSE_ITEM_NAMES_COMPLETE, function(_, id, numResults)
    if not queue or id ~= taskId then return end
    local hash = false
    local wanted = Normalize(queue[#results + 1])
    for i = 1, numResults do -- серед знайдених є й довші назви, потрібна рівно ця
        local name, itemNameHash = GetMatchTradingHouseItemNamesResult(id, i)
        if Normalize(name) == wanted then
            hash = itemNameHash
            break
        end
    end
    results[#results + 1] = hash
    NextProbe()
end)

-- Після входу у світ; якщо поза крамницею гра не відповідає, ще раз біля торговця
EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED)
    zo_callLater(StartProbes, 5000)
end)
EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_OPEN_TRADING_HOUSE, function()
    zo_callLater(StartProbes, 1500)
end)

SLASH_COMMANDS["/goaags"] = function()
    d(("GoA UA Patch %s: рядків %d, підписів замінено %d"):format(M.version, M.stats.strings, M.stats.labels))
    d("Хеші українських назв збігаються з англійськими: " .. (M.hashesMatch == nil and "ще невідомо" or M.hashesMatch and "так" or "ні"))
    for _, line in ipairs(M.probes) do d(line) end
    for _, line in ipairs(M.log) do d("|cFF6666Помилка:|r " .. line) end
end
