--[[
    Database of original (English) names.

    The game API returns names only in the current client language, so the
    database is built in two passes with a UI reload in between:

      1. Russian client: Russian keys and object "addresses" are collected
         (set id, item link, zone index, etc.).
      2. English client: English names are resolved from the addresses.

    The intermediate result is kept in sv.Dump.pending, and the finished
    database is written to sv.Data only when the second pass completes, so
    an interrupted update can safely be resumed or restarted.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Static = RuESO.Static
local Raw = RuESO.Raw

-- The dump formats hundreds of thousands of names once. ZO_CachedStrFormat
-- would keep all of them in the game's unbounded cache until the next reload.
local Key = Util.KeyUncached
local ItemLink = Util.ItemLink
local ItemLinkFromSpec = Util.ItemLinkFromSpec
local GetItemLinkName = GetItemLinkName

local Database = {}
RuESO.Database = Database

local STAGE_RU = "ru"
local STAGE_EN = "en"

local ITEM_ID_LIMIT = 300000
local SET_ID_LIMIT = 3000
local KEEP_ID_LIMIT = 1000
local TRAIT_TYPE_LIMIT = 100
local MAX_LANGUAGE_SWITCH_ATTEMPTS = 3
local PROGRESS_STEP = 2000

-- Base items used to extract prefixes and suffixes from names.
local GLYPH_BASE_ITEM_ID = 5364
local AFFIX_BASE_ITEM_ID = 43533

local task

local function FormatItemName(name)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

function Database:GetData()
    return RuESO.sv.Data
end

-- The database was built with the current schema for the current API version.
function Database:IsReady()
    local data = RuESO.sv.Data
    return data.SchemaVersion == RuESO.DB_SCHEMA
        and data.ApiVersion == GetAPIVersion()
end

function Database:IsUpdating()
    return RuESO.sv.Dump ~= nil
end

-- Aborts the update. If the client language has already been switched, restores
-- the original one (unless the language switch itself is what failed).
function Database:Abort(reason, keepLanguage)
    if task then
        task:Cancel()
        task = nil
    end
    local dump = RuESO.sv.Dump
    RuESO.sv.Dump = nil
    RuESO.Progress:Hide()
    RuESO.Print("Обновление базы прервано: %s", reason)

    if not keepLanguage and dump and dump.returnLanguage then
        RuESO.SetClientLanguage(dump.returnLanguage)
    end
end

local function SwitchLanguage(dump, lang)
    dump.attempts = (dump.attempts or 0) + 1
    if dump.attempts > MAX_LANGUAGE_SWITCH_ATTEMPTS then
        Database:Abort(string.format("не удалось переключить язык клиента на «%s»", lang), true)
        return
    end
    RuESO.Progress:Update(string.format("Переключение языка на «%s»…", lang))
    SetCVar("language.2", lang)
    -- The console client keeps its language: the value does not change and no
    -- UI reload follows, so waiting for one would hang the update. On PC the
    -- reload is queued; the check is limited to console so it can never abort
    -- a working PC update.
    if IsConsoleUI() and GetCVar("language.2") ~= lang then
        Database:Abort(string.format("не удалось переключить язык клиента на «%s»", lang), true)
    end
end

---------------------------------------------------------------------------
-- Pass 1: Russian client
---------------------------------------------------------------------------

local function AddFirst(target, key, value)
    if key and target[key] == nil then
        target[key] = value
    end
end

local function CollectRussianSets(pending)
    local sets = {}
    for setId = 1, SET_ID_LIMIT do
        local hasSet, setName = GetItemSetInfo(setId)
        if hasSet then
            AddFirst(sets, Key(setName), setId)
        end
    end
    pending.sets = sets
end

local function CollectRussianItemParts(pending)
    local potions = {}
    for _, spec in ipairs(Static.potionLinks) do
        AddFirst(potions, Key(GetItemLinkName(ItemLinkFromSpec(spec))), spec)
    end
    pending.potions = potions

    local parts = {}
    for _, itemId in ipairs(Static.partItemIds) do
        AddFirst(parts, Key(GetItemLinkName(ItemLink(itemId))), itemId)
    end
    pending.parts = parts

    local glyphBase = Key(GetItemLinkName(ItemLink(GLYPH_BASE_ITEM_ID)))
    local enchantPrefixes = {}
    if glyphBase then
        for _, spec in ipairs(Static.enchantPrefixLinks) do
            local name = Key(GetItemLinkName(ItemLinkFromSpec(spec)))
            if name and Util.Contains(name, " " .. glyphBase) then
                AddFirst(enchantPrefixes, Util.PlainReplace(name, " " .. glyphBase, ""), spec)
            end
        end
    end
    pending.enchantPrefixes = enchantPrefixes

    local prefixes = {}
    for _, spec in ipairs(Static.prefixLinks) do
        local itemId = spec:match("^(%d+):")
        local base = itemId and Key(GetItemLinkName(ItemLink(itemId)))
        local name = Key(GetItemLinkName(ItemLinkFromSpec(spec)))
        if base and name and Util.Contains(name, " " .. base) then
            local prefix = Util.PlainReplace(name, " " .. base, "")
            AddFirst(prefixes, Util.Stem(prefix), spec)
        end
    end
    pending.prefixes = prefixes

    local affixBase = Key(GetItemLinkName(ItemLink(AFFIX_BASE_ITEM_ID)))
    local affixes = {}
    if affixBase then
        for _, enchantId in ipairs(Static.affixEnchantIds) do
            local name = Key(GetItemLinkName(Util.ItemLinkWithEnchant(AFFIX_BASE_ITEM_ID, enchantId)))
            if name and Util.StartsWith(name, affixBase .. " ") then
                AddFirst(affixes, string.sub(name, #affixBase + 2), enchantId)
            end
        end
    end
    pending.affixes = affixes
end

local function CollectRussianLocations(pending)
    local locations = {}

    for zoneIndex = 1, GetNumZones() do
        AddFirst(locations, Key(GetZoneNameByIndex(zoneIndex)), string.format("zone:%d:0", zoneIndex))
        for poiIndex = 1, GetNumPOIs(zoneIndex) do
            AddFirst(locations, Key((Raw.GetPOIInfo(zoneIndex, poiIndex))), string.format("poi:%d:%d", zoneIndex, poiIndex))
        end
    end

    for mapIndex = 1, GetNumMaps() do
        AddFirst(locations, Key((Raw.GetMapInfoByIndex(mapIndex))), string.format("map:%d:0", mapIndex))
    end

    for nodeIndex = 1, GetNumFastTravelNodes() do
        local _, name = Raw.GetFastTravelNodeInfo(nodeIndex)
        AddFirst(locations, Key(name), string.format("ft:%d:0", nodeIndex))
    end

    for keepId = 1, KEEP_ID_LIMIT do
        AddFirst(locations, Key(Raw.GetKeepName(keepId)), string.format("keep:%d:0", keepId))
    end

    pending.locations = locations
end

local function RunRussianPass(dump)
    RuESO.Progress:Update("Обновление базы RuESO: сбор русских названий…")

    local pending = {}
    CollectRussianSets(pending)
    CollectRussianItemParts(pending)
    CollectRussianLocations(pending)

    dump.pending = pending
    dump.stage = STAGE_EN
    dump.attempts = 0
    SwitchLanguage(dump, STAGE_EN)
end

---------------------------------------------------------------------------
-- Pass 2: English client
---------------------------------------------------------------------------

local function ResolveSets(data, pending)
    for setId = 1, SET_ID_LIMIT do
        local hasSet, setName = GetItemSetInfo(setId)
        if hasSet and setName ~= "" then
            data.Sets[setId] = setName
        end
    end
    for ruKey, setId in pairs(pending.sets) do
        local name = GetItemSetName(setId)
        if name ~= "" then
            data.SetsNames[ruKey] = FormatItemName(name)
        end
    end
end

local function ResolveItemParts(data, pending)
    for ruKey, spec in pairs(pending.potions) do
        data.Potions[ruKey] = FormatItemName(GetItemLinkName(ItemLinkFromSpec(spec)))
    end

    for ruKey, itemId in pairs(pending.parts) do
        data.Parts[ruKey] = FormatItemName(GetItemLinkName(ItemLink(itemId)))
    end

    local glyphBase = GetItemLinkName(ItemLink(GLYPH_BASE_ITEM_ID))
    for ruKey, spec in pairs(pending.enchantPrefixes) do
        local name = GetItemLinkName(ItemLinkFromSpec(spec))
        data.EnchantPrefixes[ruKey] = FormatItemName(Util.PlainReplace(name, " " .. glyphBase, ""))
    end

    for ruKey, spec in pairs(pending.prefixes) do
        local itemId = spec:match("^(%d+):")
        local name = FormatItemName(GetItemLinkName(ItemLinkFromSpec(spec)))
        local base = FormatItemName(GetItemLinkName(ItemLink(itemId)))
        data.Prefixes[ruKey] = Util.PlainReplace(name, " " .. base, "")
    end

    local affixBase = FormatItemName(GetItemLinkName(ItemLink(AFFIX_BASE_ITEM_ID)))
    for ruKey, enchantId in pairs(pending.affixes) do
        local name = FormatItemName(GetItemLinkName(Util.ItemLinkWithEnchant(AFFIX_BASE_ITEM_ID, enchantId)))
        data.Affixes[ruKey] = Util.PlainReplace(name, affixBase .. " ", "")
    end
end

local LOCATION_RESOLVERS = {
    zone = function(id)
        return GetZoneNameByIndex(id)
    end,
    poi = function(id, subId)
        return (Raw.GetPOIInfo(id, subId))
    end,
    map = function(id)
        return (Raw.GetMapInfoByIndex(id))
    end,
    ft = function(id)
        return select(2, Raw.GetFastTravelNodeInfo(id))
    end,
    keep = function(id)
        return Raw.GetKeepName(id)
    end,
}

local function ResolveLocations(data, pending)
    for ruKey, address in pairs(pending.locations) do
        local kind, id, subId = address:match("^(%a+):(%d+):(%d+)$")
        local resolver = kind and LOCATION_RESOLVERS[kind]
        if resolver then
            local name = resolver(tonumber(id), tonumber(subId))
            if name ~= "" then
                data.Locations[ruKey] = zo_strformat(SI_ZONE_NAME, name)
            end
        end
    end
end

local function ResolveTraits(data)
    for traitType = 1, TRAIT_TYPE_LIMIT do
        local name = GetString("SI_ITEMTRAITTYPE", traitType)
        if name ~= "" then
            data.Traits[traitType] = name
        end
    end
end

local function AddAbility(data, abilityId)
    if abilityId and abilityId ~= 0 then
        local name = GetAbilityName(abilityId)
        if name ~= "" then
            data.Abilities[abilityId] = name
        end
    end
end

local MORPH_CHOICES = { 0, 1, 2 }

local function ResolveAbilities(data)
    for skillType = 1, GetNumSkillTypes() do
        for skillLineIndex = 1, GetNumSkillLines(skillType) do
            for skillIndex = 1, GetNumSkillAbilities(skillType, skillLineIndex) do
                local _, _, _, isPassive = GetSkillAbilityInfo(skillType, skillLineIndex, skillIndex)
                if isPassive then
                    for rank = 1, GetNumPassiveSkillRanks(skillType, skillLineIndex, skillIndex) do
                        AddAbility(data, GetSpecificSkillAbilityInfo(skillType, skillLineIndex, skillIndex, 0, rank))
                    end
                else
                    for _, morphChoice in ipairs(MORPH_CHOICES) do
                        AddAbility(data, GetSpecificSkillAbilityInfo(skillType, skillLineIndex, skillIndex, morphChoice, 1))
                    end
                end
            end
        end
    end

    for abilityId in pairs(Static.companionAbilities) do
        AddAbility(data, abilityId)
    end

    for disciplineIndex = 1, GetNumChampionDisciplines() do
        for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
            local championSkillId = GetChampionSkillId(disciplineIndex, skillIndex)
            local abilityId = GetChampionAbilityId(championSkillId)
            local name = GetChampionSkillName(championSkillId)
            if abilityId ~= 0 and name ~= "" then
                data.Abilities[abilityId] = name
            end
        end
    end
end

local function ResolveItem(data, itemId)
    local name = GetItemLinkName(ItemLink(itemId))
    -- Internal items have technical names containing underscores.
    if name ~= "" and not Util.Contains(name, "_") then
        data.Items[itemId] = FormatItemName(name)
    end
    if itemId % PROGRESS_STEP == 0 then
        RuESO.Progress:Update("Обновление базы RuESO: названия предметов", itemId, ITEM_ID_LIMIT)
    end
end

local function Commit(dump, data)
    data.SchemaVersion = RuESO.DB_SCHEMA
    data.ApiVersion = GetAPIVersion()
    data.AddonVersion = RuESO.version
    RuESO.sv.Data = data
    RuESO.sv.Dump = nil
    RuESO.sv.IsUpdateNeeded = true
    task = nil

    local returnLanguage = dump.returnLanguage or STAGE_RU
    if not RuESO.SetClientLanguage(returnLanguage) then
        RuESO.Progress:Hide()
        RuESO.Print("База названий обновлена.")
    end
end

local function RunEnglishPass(dump)
    if type(dump.pending) ~= "table" then
        Database:Abort("нет данных первого прохода")
        return
    end

    local data = RuESO.NewDataTable()
    local pending = dump.pending
    RuESO.Progress:Update("Обновление базы RuESO: сбор английских названий…")

    task = LibAsync:Create("RuESO_Database")
    task:OnError(function(failedTask)
        Database:Abort(tostring(failedTask.Error))
    end)
    task:Call(function()
        ResolveSets(data, pending)
        ResolveItemParts(data, pending)
        ResolveLocations(data, pending)
        ResolveTraits(data)
        ResolveAbilities(data)
    end):Then(function(currentTask)
        currentTask:For(1, ITEM_ID_LIMIT):Do(function(itemId)
            ResolveItem(data, itemId)
        end)
    end):Then(function()
        Commit(dump, data)
    end)
end

---------------------------------------------------------------------------
-- Public interface
---------------------------------------------------------------------------

-- Starts a database update.
function Database:Start()
    if self:IsUpdating() then
        RuESO.Print("Обновление базы уже выполняется.")
        return
    end

    local dump = {
        stage = STAGE_RU,
        returnLanguage = GetCVar("language.2"),
        attempts = 0,
    }
    RuESO.sv.Dump = dump

    if RuESO.IsRussianClient() then
        RunRussianPass(dump)
    else
        SwitchLanguage(dump, STAGE_RU)
    end
end

-- Continues the update after a UI reload.
function Database:Resume()
    local dump = RuESO.sv.Dump
    if type(dump) ~= "table" then
        RuESO.sv.Dump = nil
        return false
    end

    if GetCVar("language.2") ~= dump.stage then
        SwitchLanguage(dump, dump.stage)
        return true
    end

    if dump.stage == STAGE_RU then
        RunRussianPass(dump)
    elseif dump.stage == STAGE_EN then
        RunEnglishPass(dump)
    else
        self:Abort("неизвестный этап обновления")
    end
    return true
end
