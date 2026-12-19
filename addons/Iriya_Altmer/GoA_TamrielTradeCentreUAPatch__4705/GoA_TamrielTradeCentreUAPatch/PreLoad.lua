-- GoA Tamriel Trade Centre UA Patch
-- Compatibility shim for ESO clients using the unofficial "ua" language code.
-- No TTC version number is hard-coded: the patch only waits for the public
-- TamrielTradeCentre table and wraps its Init method when available.
--
-- v1.5.3: ESOUI review fixes (manifest line length, event/slash registration, local globals).
-- v1.5.2: ItemIds_ua.lua rebuilt from the 2026-12-05 game data.
-- v1.5.1: item-ID based price lookup for items whose names are translated.
-- v1.5.0: besides the language shim, the patch now also makes TTC's
-- "item name -> item ID" lookup tolerant (see TOLERANT ITEM LOOKUP below), so a
-- price is still found when the game renumbers specialized item types, when a name
-- differs only by invisible/typographic characters, or after TTC adds new items.

local PATCH_NAME = "GoA_TamrielTradeCentreUAPatch"
local TTC_NAME = "TamrielTradeCentre"
local RETRY_NAME = PATCH_NAME .. "_Retry"
local DISMISS_NAME = PATCH_NAME .. "_DismissTTCError"

-- Local references to the ESO globals this file uses.
-- (GetCVar is intentionally NOT cached: WithEnglishLanguage temporarily replaces the global.)
local EVENT_MANAGER = EVENT_MANAGER
local EVENT_ADD_ON_LOADED = EVENT_ADD_ON_LOADED
local EVENT_PLAYER_ACTIVATED = EVENT_PLAYER_ACTIVATED
local SLASH_COMMANDS = SLASH_COMMANDS
local ITEMTYPE_MASTER_WRIT = ITEMTYPE_MASTER_WRIT
local ZO_Dialogs_ReleaseAllDialogs = ZO_Dialogs_ReleaseAllDialogs
local GetItemLinkName = GetItemLinkName
local GetItemLinkItemType = GetItemLinkItemType
local GetItemLinkItemId = GetItemLinkItemId
local zo_strlower = zo_strlower
local d = d
-- Defined by ItemIds_ua.lua, which the manifest loads before this file.
local GoA_TTC_UA_ItemIds = GoA_TTC_UA_ItemIds

-- TTC shows its unsupported-language message before this compatibility patch
-- gets a chance to re-run TTC under the English compatibility context.
-- Once TTC has initialized successfully, close that stale startup dialog.
local function DismissStaleTTCStartupDialog()
    EVENT_MANAGER:UnregisterForUpdate(DISMISS_NAME)
    EVENT_MANAGER:RegisterForUpdate(DISMISS_NAME, 150, function()
        EVENT_MANAGER:UnregisterForUpdate(DISMISS_NAME)
        if type(ZO_Dialogs_ReleaseAllDialogs) == "function" then
            ZO_Dialogs_ReleaseAllDialogs()
        end
    end)
end

local function WithEnglishLanguage(func, self, ...)
    local originalGetCVar = GetCVar
    GetCVar = function(name)
        if name == "language.2" then
            return "en"
        end
        return originalGetCVar(name)
    end

    -- pcall is required here: GetCVar must be restored even if TTC's Init raises an error.
    local results = { pcall(func, self, ...) }
    GetCVar = originalGetCVar

    local ok = table.remove(results, 1)
    if not ok then
        d("|cFF3333GoA TTC UA Patch:|r " .. tostring(results[1]))
        return nil
    end
    return unpack(results)
end

------------------------------------------------------------------------------
-- TOLERANT ITEM LOOKUP
--
-- TTC finds an item's price in two steps:
--   1. item name (lower case) + specialized item type  ->  TTC item ID
--      (TamrielTradeCentre.ItemLookUpTable, built from ItemLookUpTable_ua.lua)
--   2. TTC item ID -> price data (PriceTable*.lua)
-- Whenever step 1 fails the item simply has no price. TTC's own lookup is an
-- exact match, so it fails on:
--   * a specialized item type that the game renumbered after the table was made;
--   * names that differ only by a no-break space, a curly apostrophe/quote, a
--     dash variant or doubled/trailing spaces;
--   * upper-case non-ASCII letters (string.lower only handles ASCII).
-- The wrapper below runs only AFTER TTC's own lookup returned nothing, so every
-- item that already worked behaves exactly as before.
------------------------------------------------------------------------------
local function NormalizeName(name)
    name = string.gsub(name, "\194\160", " ")              -- no-break space
    name = string.gsub(name, "\226\128[\152\153]", "'")    -- left/right single quote
    name = string.gsub(name, "\226\128[\156\157]", "\"")   -- left/right double quote
    name = string.gsub(name, "\226\128[\147\148]", "-")    -- en dash / em dash
    name = string.gsub(name, "%s+", " ")
    name = string.gsub(name, "^ ", "")
    name = string.gsub(name, " $", "")
    return name
end

-- Maps normalized name -> original table key, but only for keys that normalization
-- actually changes (a few dozen), so it is tiny and cheap to build.
local altIndexFor, altIndex
local function GetAltIndex(tbl)
    if altIndexFor == tbl and altIndex ~= nil then
        return altIndex
    end
    altIndexFor = tbl
    altIndex = {}
    for key in pairs(tbl) do
        if type(key) == "string"
            and (string.find(key, "[\128-\255]") or string.find(key, "  ", 1, true)
                or string.find(key, "^ ") or string.find(key, " $")) then
            local normalized = NormalizeName(key)
            if normalized ~= key and tbl[normalized] == nil then
                altIndex[normalized] = key
            end
        end
    end
    return altIndex
end

-- entry = { [specializedItemType] = itemID, ... } for one item name.
local function PickItemID(entry, specializedItemType)
    if type(entry) ~= "table" then
        return nil
    end
    if specializedItemType ~= nil and entry[specializedItemType] ~= nil then
        return entry[specializedItemType]
    end
    -- Known name, but not under this specialized type: the game most likely
    -- renumbered the types. When every entry of the name points to the same item
    -- ID, the answer is unambiguous. Otherwise give up rather than guess a price.
    local firstID
    for _, id in pairs(entry) do
        if firstID == nil then
            firstID = id
        elseif firstID ~= id then
            return nil
        end
    end
    return firstID
end

local cacheFor, cache
local function FallbackLookup(itemName, specializedItemType)
    local ttc = _G[TTC_NAME]
    local tbl = type(ttc) == "table" and ttc.ItemLookUpTable or nil
    if type(tbl) ~= "table" then
        return nil
    end

    if cacheFor ~= tbl or cache == nil then
        cacheFor = tbl
        cache = {}
    end
    local cacheKey = itemName .. "|" .. tostring(specializedItemType)
    local cached = cache[cacheKey]
    if cached ~= nil then
        return cached or nil -- false = known miss
    end

    local variants = { string.lower(itemName) }
    if zo_strlower then
        local lowered = zo_strlower(itemName)
        if lowered ~= variants[1] then
            variants[#variants + 1] = lowered
        end
    end

    local result
    for i = 1, #variants do
        local name = variants[i]
        local entry = tbl[name]
        if entry == nil then
            local normalized = NormalizeName(name)
            entry = tbl[normalized]
            if entry == nil then
                local key = GetAltIndex(tbl)[normalized]
                if key ~= nil then
                    entry = tbl[key]
                end
            end
        end
        result = PickItemID(entry, specializedItemType)
        if result ~= nil then
            break
        end
    end

    cache[cacheKey] = result or false
    return result
end

-- Many item names are TRANSLATED in the Ukrainian client, but TTC's tables are keyed by
-- the English name, so a name lookup can never succeed for them. The link still carries
-- the item ID, and ItemIds_ua.lua (built from the ua_itemnames/ua_itemids .dat files of
-- ESO_UA_GoA) maps item ID -> English name, which is what TTC understands.
local idToName
local function BuildIdIndex()
    idToName = {}
    if type(GoA_TTC_UA_ItemIds) ~= "table" then
        return
    end
    for name, ids in pairs(GoA_TTC_UA_ItemIds) do
        for i = 1, #ids do
            idToName[ids[i]] = name
        end
    end
end

local function LookupByItemId(itemLink)
    local ttc = _G[TTC_NAME]
    local tbl = type(ttc) == "table" and ttc.ItemLookUpTable or nil
    if type(tbl) ~= "table" or GetItemLinkItemId == nil then
        return nil
    end
    if idToName == nil then
        BuildIdIndex()
    end
    local name = idToName[GetItemLinkItemId(itemLink)]
    if name == nil then
        return nil
    end
    local _, specializedItemType = GetItemLinkItemType(itemLink)
    return PickItemID(tbl[name], specializedItemType)
end

local function InstallLookupFallback()
    local info = _G.TamrielTradeCentre_ItemInfo
    if type(info) ~= "table" or type(info.NameSpecializedItemTypeToItemID) ~= "function" then
        return false
    end
    if info.__GoA_UA_OriginalLookup == nil then
        local original = info.NameSpecializedItemTypeToItemID
        info.__GoA_UA_OriginalLookup = original
        info.NameSpecializedItemTypeToItemID = function(self, itemName, specializedItemType)
            local id = original(self, itemName, specializedItemType)
            if id ~= nil or type(itemName) ~= "string" or itemName == "" then
                return id
            end
            -- pcall: this runs inside TTC's tooltip code, so a bug here must never break TTC.
            local ok, fallbackID = pcall(FallbackLookup, itemName, specializedItemType)
            if ok then
                return fallbackID
            end
            return nil
        end
    end
    return true
end

local function InstallItemInfoFallback()
    local info = _G.TamrielTradeCentre_ItemInfo
    if type(info) ~= "table" or type(info.New) ~= "function" then
        return false
    end
    if info.__GoA_UA_OriginalNew == nil then
        local original = info.New
        info.__GoA_UA_OriginalNew = original
        info.New = function(self, itemLink, ...)
            local itemInfo = original(self, itemLink, ...)
            if type(itemInfo) == "table" and itemInfo.ID == nil and type(itemLink) == "string"
                and itemInfo.ItemType ~= ITEMTYPE_MASTER_WRIT then
                -- pcall: see NameSpecializedItemTypeToItemID above.
                local ok, id = pcall(LookupByItemId, itemLink)
                if ok and id ~= nil then
                    itemInfo.ID = id
                end
            end
            return itemInfo
        end
    end
    return true
end

------------------------------------------------------------------------------
-- /goattc <item link>  -  explains why a given item has (or has no) price.
-- Type the command, then shift+click an item (inventory, chat, store) to insert
-- its link, and press Enter.
------------------------------------------------------------------------------
local function Say(text)
    d("|c66CCFFGoA TTC UA:|r " .. text)
end

local function DiagnoseItem(arg)
    local link = type(arg) == "string" and string.match(arg, "|H[^|]*|h[^|]*|h") or nil
    if link == nil then
        Say("/goattc <посилання на предмет> - введіть команду, потім Shift+клік по предмету")
        return
    end

    local ok, err = pcall(function()
        local info = _G.TamrielTradeCentre_ItemInfo
        local price = _G.TamrielTradeCentrePrice
        if type(info) ~= "table" or type(info.New) ~= "function" then
            Say("TTC ще не завантажився")
            return
        end

        local rawName = GetItemLinkName(link)
        local itemType, specializedItemType = GetItemLinkItemType(link)
        local itemInfo = info:New(link)
        Say("назва: " .. tostring(rawName) .. " | тип: " .. tostring(itemType)
            .. " | спец. тип: " .. tostring(specializedItemType))

        if itemInfo == nil or itemInfo.ID == nil then
            Say("|cFF3333ID у таблиці пошуку НЕ знайдено|r - TTC не знає такої назви/типу, ціни не буде")
            return
        end

        Say("ID у TTC: " .. tostring(itemInfo.ID) .. " (якість " .. tostring(itemInfo.QualityID)
            .. ", рівень " .. tostring(itemInfo.Level) .. ")")
        local priceInfo = type(price) == "table" and price:GetPriceInfo(itemInfo) or nil
        if priceInfo == nil then
            Say("|cFFCC33ID знайдено, але в таблиці цін немає даних для цієї якості/рівня/властивості|r")
        else
            Say("|c33FF33ціна в TTC є|r")
        end
    end)
    if not ok then
        Say("|cFF3333помилка:|r " .. tostring(err))
    end
end

------------------------------------------------------------------------------

local function PatchTTC()
    InstallLookupFallback()
    InstallItemInfoFallback()

    local ttc = _G[TTC_NAME]
    if type(ttc) ~= "table" or type(ttc.Init) ~= "function" then
        return false
    end

    if not ttc.__GoA_UA_OriginalInit then
        ttc.__GoA_UA_OriginalInit = ttc.Init
        ttc.Init = function(self, ...)
            return WithEnglishLanguage(self.__GoA_UA_OriginalInit, self, ...)
        end
    end

    -- TTC may already have attempted to initialize before this patch loaded.
    -- Retry only when its main Data table is still absent.
    if ttc.Data == nil then
        ttc:Init()
    end

    -- If TTC is now functional, the old language error is only a stale dialog.
    if ttc.Data ~= nil then
        DismissStaleTTCStartupDialog()
    end
    return true
end

local function StopRetry()
    EVENT_MANAGER:UnregisterForUpdate(RETRY_NAME)
end

local function StartRetry()
    EVENT_MANAGER:RegisterForUpdate(RETRY_NAME, 250, function()
        if PatchTTC() then
            StopRetry()
        end
    end)
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(PATCH_NAME .. "_PlayerActivated", EVENT_PLAYER_ACTIVATED)
    PatchTTC()
    Say("патч 1.5.3 завантажено (пошук цін за ID предмета)")
end

local function OnAddOnLoaded(_, addonName)
    if addonName == PATCH_NAME then
        SLASH_COMMANDS["/goattc"] = DiagnoseItem
        EVENT_MANAGER:RegisterForEvent(PATCH_NAME .. "_PlayerActivated", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
        if not PatchTTC() then
            StartRetry()
        end
    elseif addonName == TTC_NAME then
        PatchTTC()
    end
end

EVENT_MANAGER:RegisterForEvent(PATCH_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
