-- =============================================================================
-- Kwibus Random Things — ISI Equipment Analysis (Pure Logic)
-- =============================================================================
-- Pure, ESO-independent equipment analysis module for ISI:
--   - Unified armor & jewelry trait color coding, localization, and formatting
--   - Multi-language set name cleaning (EN / RU / DE / FR)
--   - Armor weight aggregation, 6-tier set categorization & sorting,
--     location tags, viability coloring, missing gear & invalid ability warnings
--
-- Designed to run both inside ESO (using zo_* APIs when available) and
-- standalone in Lua 5.1.5 with zero ESO globals required.
-- =============================================================================

KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

KRT.ISI_Analyzer = KRT.ISI_Analyzer or {}
local A = KRT.ISI_Analyzer

-- =========================================================
-- Constants
-- =========================================================

-- Sets with special viable piece thresholds where wearing fewer than the
-- maximum pieces is a valid build choice.
A.SPECIAL_SET_MIN_PIECES = {
    [163] = 1, -- Armor of the Trainee (1pc Max Health bonus)
    [548] = 1, -- Druid's Braid (1pc Max Health bonus)
    [153] = 2, -- Blessing of the Potentates (2pc Ultimate Cost Reduction)
    [181] = 2, -- Willpower (2pc Max Magicka)
    [216] = 2, -- Eyes of Mara (2pc Max Magicka)
}

-- Unified trait hex colors (all 11 armor traits + all 11 jewelry traits).
-- ESO armor trait IDs (11..20, 25..26) and jewelry trait IDs (21..24, 27..33)
-- are completely disjoint. Resilient enum fallbacks ensure standalone support.
A.TRAIT_HEX_COLORS = {
    -- Armor: Core Meta Traits (High Visibility)
    [ITEM_TRAIT_TYPE_ARMOR_DIVINES or ITEM_TRAIT_TYPE_DIVINES or 18]             = "FFD700", -- Radiant Gold
    [ITEM_TRAIT_TYPE_ARMOR_INFUSED or ITEM_TRAIT_TYPE_INFUSED or 16]             = "00E5FF", -- Arcane Cyan
    [ITEM_TRAIT_TYPE_ARMOR_STURDY or ITEM_TRAIT_TYPE_STURDY or 11]               = "FF9900", -- Amber Orange
    [ITEM_TRAIT_TYPE_ARMOR_REINFORCED or ITEM_TRAIT_TYPE_REINFORCED or 13]       = "80C8FF", -- Steel Ice Blue
    [ITEM_TRAIT_TYPE_ARMOR_WELL_FITTED or ITEM_TRAIT_TYPE_WELL_FITTED or 14]     = "00FF66", -- Neon Green

    -- Armor: Niche Combat
    [ITEM_TRAIT_TYPE_ARMOR_IMPENETRABLE or ITEM_TRAIT_TYPE_IMPENETRABLE or 12]   = "FF3344", -- Crimson Red
    [ITEM_TRAIT_TYPE_ARMOR_INVIGORATING or ITEM_TRAIT_TYPE_INVIGORATING or 25]   = "C678DD", -- Soft Orchid Purple
    [ITEM_TRAIT_TYPE_ARMOR_NIRNHONED or ITEM_TRAIT_TYPE_NIRNHONED or 26]         = "C85A32", -- Copper Maroon

    -- Armor: Progression / Economy (Muted)
    [ITEM_TRAIT_TYPE_ARMOR_TRAINING or ITEM_TRAIT_TYPE_TRAINING or 15]           = "98C379", -- Muted Olive
    [ITEM_TRAIT_TYPE_ARMOR_INTRICATE or ITEM_TRAIT_TYPE_INTRICATE or 20]         = "828997", -- Slate Gray
    [ITEM_TRAIT_TYPE_ARMOR_ORNATE or ITEM_TRAIT_TYPE_ORNATE or 19]               = "A07A48", -- Muted Bronze

    -- Jewelry: Core Meta / Combat (High Visibility)
    [ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY or 31] = "FF3344", -- Crimson Red
    [ITEM_TRAIT_TYPE_JEWELRY_INFUSED or 33]      = "00E5FF", -- Arcane Cyan
    [ITEM_TRAIT_TYPE_JEWELRY_HARMONY or 29]      = "C678DD", -- Soft Orchid Purple
    [ITEM_TRAIT_TYPE_JEWELRY_TRIUNE or 30]       = "FFD700", -- Radiant Gold
    [ITEM_TRAIT_TYPE_JEWELRY_SWIFT or 28]        = "00FF66", -- Neon Green

    -- Jewelry: Resources
    [ITEM_TRAIT_TYPE_JEWELRY_ARCANE or 22]       = "4FC3F7", -- Magicka Blue
    [ITEM_TRAIT_TYPE_JEWELRY_ROBUST or 23]       = "FF9900", -- Stamina Amber
    [ITEM_TRAIT_TYPE_JEWELRY_HEALTHY or 21]      = "98C379", -- Health Green

    -- Jewelry: Non-useful / Progression / Economy (Muted)
    [ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE or 32]   = "828997", -- Slate Gray (Off-meta)
    [ITEM_TRAIT_TYPE_JEWELRY_INTRICATE or 27]    = "828997", -- Slate Gray
    [ITEM_TRAIT_TYPE_JEWELRY_ORNATE or 24]       = "A07A48", -- Muted Bronze
}

-- Unified fallback English names (all 11 armor traits + all 11 jewelry traits)
-- used when SI_ITEMTRAITTYPE lookup is unavailable.
A.TRAIT_FALLBACK_NAMES = {
    -- Armor
    [ITEM_TRAIT_TYPE_ARMOR_DIVINES or ITEM_TRAIT_TYPE_DIVINES or 18]             = "Divines",
    [ITEM_TRAIT_TYPE_ARMOR_INFUSED or ITEM_TRAIT_TYPE_INFUSED or 16]             = "Infused",
    [ITEM_TRAIT_TYPE_ARMOR_STURDY or ITEM_TRAIT_TYPE_STURDY or 11]               = "Sturdy",
    [ITEM_TRAIT_TYPE_ARMOR_REINFORCED or ITEM_TRAIT_TYPE_REINFORCED or 13]       = "Reinforced",
    [ITEM_TRAIT_TYPE_ARMOR_WELL_FITTED or ITEM_TRAIT_TYPE_WELL_FITTED or 14]     = "Well-fitted",
    [ITEM_TRAIT_TYPE_ARMOR_IMPENETRABLE or ITEM_TRAIT_TYPE_IMPENETRABLE or 12]   = "Impenetrable",
    [ITEM_TRAIT_TYPE_ARMOR_INVIGORATING or ITEM_TRAIT_TYPE_INVIGORATING or 25]   = "Invigorating",
    [ITEM_TRAIT_TYPE_ARMOR_NIRNHONED or ITEM_TRAIT_TYPE_NIRNHONED or 26]         = "Nirnhoned",
    [ITEM_TRAIT_TYPE_ARMOR_TRAINING or ITEM_TRAIT_TYPE_TRAINING or 15]           = "Training",
    [ITEM_TRAIT_TYPE_ARMOR_INTRICATE or ITEM_TRAIT_TYPE_INTRICATE or 20]         = "Intricate",
    [ITEM_TRAIT_TYPE_ARMOR_ORNATE or ITEM_TRAIT_TYPE_ORNATE or 19]               = "Ornate",

    -- Jewelry
    [ITEM_TRAIT_TYPE_JEWELRY_ARCANE or 22]       = "Arcane",
    [ITEM_TRAIT_TYPE_JEWELRY_ROBUST or 23]       = "Robust",
    [ITEM_TRAIT_TYPE_JEWELRY_HEALTHY or 21]      = "Healthy",
    [ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY or 31] = "Bloodthirsty",
    [ITEM_TRAIT_TYPE_JEWELRY_HARMONY or 29]      = "Harmony",
    [ITEM_TRAIT_TYPE_JEWELRY_INFUSED or 33]      = "Infused",
    [ITEM_TRAIT_TYPE_JEWELRY_TRIUNE or 30]       = "Triune",
    [ITEM_TRAIT_TYPE_JEWELRY_SWIFT or 28]        = "Swift",
    [ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE or 32]   = "Protective",
    [ITEM_TRAIT_TYPE_JEWELRY_INTRICATE or 27]    = "Intricate",
    [ITEM_TRAIT_TYPE_JEWELRY_ORNATE or 24]       = "Ornate",
}

-- Multi-language cleaning patterns for "Perfected" prefix/suffix (EN / RU / DE / FR).
A.PERFECTED_PATTERNS = {
    -- English
    "^Perfected%s+",
    "%s+Perfected$",
    -- Russian (Совершенный, Совершенная, Совершенное, Совершенные)
    "^Совершенный%s+",
    "^Совершенная%s+",
    "^Совершенное%s+",
    "^Совершенные%s+",
    "%s+Совершенный$",
    "%s+Совершенная$",
    "%s+Совершенное$",
    "%s+Совершенные$",
    -- German
    "^Perfektioniertes%s+",
    "^Perfektionierte%s+",
    "^Perfektionierter%s+",
    -- French
    "^Parfait%s+",
    "^Parfaite%s+",
    "%s+parfait$",
    "%s+parfaite$",
}

-- =========================================================
-- Internal Pure Lua Utilities (UTF-8, Trimming, Table Clear)
-- =========================================================

local function clearTable(t)
    if not t then return end
    for k in pairs(t) do
        t[k] = nil
    end
end

local function clearArray(arr)
    if not arr then return end
    for i = #arr, 1, -1 do
        arr[i] = nil
    end
end

local function drainArrayToPool(arr, pool)
    if not arr then return end
    for i = #arr, 1, -1 do
        local item = arr[i]
        arr[i] = nil
        if type(item) == "table" then
            pool[#pool + 1] = item
        end
    end
end

local function trimString(s)
    if not s or s == "" then return "" end
    if zo_strtrim then
        return zo_strtrim(s)
    end
    return (s:gsub("^%s*(.-)%s*$", "%1"))
end

local function utf8CharSize(b)
    if not b then return 0 end
    if b < 0x80 then
        return 1
    elseif b >= 0xC0 and b < 0xE0 then
        return 2
    elseif b >= 0xE0 and b < 0xF0 then
        return 3
    elseif b >= 0xF0 and b < 0xF8 then
        return 4
    end
    return 1
end

local function utf8Len(s)
    if not s or s == "" then return 0 end
    if zo_strlen then
        return zo_strlen(s)
    end
    local len = 0
    local i = 1
    local n = #s
    while i <= n do
        len = len + 1
        i = i + utf8CharSize(string.byte(s, i))
    end
    return len
end

local function utf8Sub(s, startChar, endChar)
    if not s or s == "" then return "" end
    if zo_strsub then
        return zo_strsub(s, startChar, endChar)
    end
    startChar = startChar or 1
    if startChar < 0 or (endChar and endChar < 0) then
        local total = utf8Len(s)
        if startChar < 0 then startChar = total + startChar + 1 end
        if endChar and endChar < 0 then endChar = total + endChar + 1 end
    end
    if startChar < 1 then startChar = 1 end
    if endChar and endChar < startChar then return "" end

    local n = #s
    local i = 1
    local charIdx = 0
    local startByte = nil
    local endByte = n

    while i <= n do
        charIdx = charIdx + 1
        local step = utf8CharSize(string.byte(s, i))
        if charIdx == startChar then
            startByte = i
        end
        if endChar and charIdx == endChar then
            endByte = math.min(i + step - 1, n)
            break
        end
        i = i + step
    end

    if not startByte then return "" end
    return string.sub(s, startByte, endByte)
end

-- =========================================================
-- Caches
-- =========================================================

local _cleanedSetNameCache = {}
local _traitFullCache = {}
local _traitShortCache = {}

function A.ClearCaches()
    clearTable(_cleanedSetNameCache)
    clearTable(_traitFullCache)
    clearTable(_traitShortCache)
end

-- =========================================================
-- Localization & String Formatting Helpers
-- =========================================================

-- Formats localized ESO strings (removes ^m, ^f, ^p, and grammar suffixes).
function A.FormatLocalizedString(rawName, formatFn)
    if not rawName or rawName == "" then return "" end
    if type(formatFn) == "function" then
        return formatFn(rawName) or ""
    end
    if zo_strformat then
        return zo_strformat("<<1>>", rawName)
    end
    return (rawName:gsub("%^%a+", ""))
end

-- Capitalizes the first letter using capFn, ESO <<C:1>>, or ASCII fallback.
function A.CapitalizeFirstLetter(str, capFn)
    if not str or str == "" then return "" end
    if type(capFn) == "function" then
        return capFn(str) or ""
    end
    if zo_strformat then
        return zo_strformat("<<C:1>>", str)
    end
    local b = string.byte(str, 1)
    if b and b >= 97 and b <= 122 then
        return string.char(b - 32) .. string.sub(str, 2)
    end
    return str
end

-- Strips localized grammar tags, bracketed tags ([Perfected] / [Совершенный]),
-- EN/RU/DE/FR Perfected prefixes/suffixes, trims whitespace, and capitalizes.
function A.CleanSetName(rawName, formatFn, capFn)
    if not rawName or rawName == "" then return "" end

    local useCache = (formatFn == nil and capFn == nil)
    if useCache then
        local cached = _cleanedSetNameCache[rawName]
        if cached ~= nil then return cached end
    end

    local clean = A.FormatLocalizedString(rawName, formatFn)

    -- Strip bracketed tags if present: [Perfected] / [Совершенный]
    clean = clean:gsub("%[%s*.-%s*%]", "")
    clean = trimString(clean)

    -- Strip localized "Perfected" prefix/suffix patterns
    local patterns = A.PERFECTED_PATTERNS
    for i = 1, #patterns do
        clean = clean:gsub(patterns[i], "")
    end

    clean = trimString(clean)
    local result = A.CapitalizeFirstLetter(clean, capFn)

    if useCache then
        _cleanedSetNameCache[rawName] = result
    end
    return result
end

-- =========================================================
-- Unified Trait Naming, Colorization & Summary Formatting
-- =========================================================

-- Retrieves (and caches when using default lookup) the full localized trait name.
function A.GetTraitNameFull(traitType, lookupFn, formatFn)
    local noneTrait = ITEM_TRAIT_TYPE_NONE or 0
    if not traitType or traitType == 0 or traitType == noneTrait then
        return ""
    end

    local useCache = (lookupFn == nil and formatFn == nil)
    if useCache then
        local cached = _traitFullCache[traitType]
        if cached ~= nil then return cached end
    end

    local rawName = nil
    if type(lookupFn) == "function" then
        local ok, str = pcall(lookupFn, traitType)
        if ok and type(str) == "string" and str ~= "" then
            rawName = str
        end
    elseif GetString then
        local ok, str = pcall(GetString, "SI_ITEMTRAITTYPE", traitType)
        if ok and type(str) == "string" and str ~= "" then
            rawName = str
        end
    end

    if not rawName or rawName == "" then
        rawName = A.TRAIT_FALLBACK_NAMES[traitType]
    end

    local result = rawName and A.FormatLocalizedString(rawName, formatFn) or ""
    if useCache then
        _traitFullCache[traitType] = result
    end
    return result
end

-- Retrieves a short abbreviation (first word; first 4 UTF-8 chars if > 5 chars).
function A.GetTraitShort(traitType, lookupFn, formatFn)
    local noneTrait = ITEM_TRAIT_TYPE_NONE or 0
    if not traitType or traitType == 0 or traitType == noneTrait then
        return ""
    end

    local useCache = (lookupFn == nil and formatFn == nil)
    if useCache then
        local cached = _traitShortCache[traitType]
        if cached ~= nil then return cached end
    end

    local full = A.GetTraitNameFull(traitType, lookupFn, formatFn)
    if full == "" then
        if useCache then _traitShortCache[traitType] = "" end
        return ""
    end

    local firstWord = full:match("^(%S+)") or full
    local result = (utf8Len(firstWord) > 5) and utf8Sub(firstWord, 1, 4) or firstWord

    if useCache then
        _traitShortCache[traitType] = result
    end
    return result
end

-- Wraps trait text in its ESO hex color tag when defined in TRAIT_HEX_COLORS.
function A.ColorizeTrait(traitType, text)
    if not traitType or not text or text == "" then
        return text or ""
    end
    local hex = A.TRAIT_HEX_COLORS[traitType]
    if hex then
        return string.format("|c%s%s|r", hex, text)
    end
    return text
end

local _scratchFormatParts = {}

-- Unified summary formatter for both armor and jewelry trait lists.
-- opts = { colorCoded = true, maxShownWhenMany = nil, lookupFn = nil, formatFn = nil }
function A.FormatTraitSummary(traitsList, opts)
    if not traitsList or #traitsList == 0 then
        return ""
    end

    local distinct = 0
    for i = 1, #traitsList do
        local t = traitsList[i]
        if t and t.count and t.count > 0 then
            distinct = distinct + 1
        end
    end
    if distinct == 0 then
        return ""
    end

    local colorCoded = (not opts) or (opts.colorCoded ~= false)
    local maxShownWhenMany = opts and opts.maxShownWhenMany or nil
    local lookupFn = opts and opts.lookupFn or nil
    local formatFn = opts and opts.formatFn or nil

    local useShort = (distinct > 2)
    local parts = (lookupFn == nil and formatFn == nil) and _scratchFormatParts or {}
    clearArray(parts)

    local shown = 0
    for i = 1, #traitsList do
        local t = traitsList[i]
        if t and t.count and t.count > 0 then
            local label = useShort
                and A.GetTraitShort(t.traitType, lookupFn, formatFn)
                or A.GetTraitNameFull(t.traitType, lookupFn, formatFn)
            if colorCoded then
                label = A.ColorizeTrait(t.traitType, label)
            end
            shown = shown + 1
            parts[shown] = string.format("%dx %s", t.count, label)
            if useShort and maxShownWhenMany and shown >= maxShownWhenMany then
                break
            end
        end
    end

    local text = table.concat(parts, ", ")
    if parts == _scratchFormatParts then
        clearArray(_scratchFormatParts)
    end
    return text
end

-- =========================================================
-- Core Pure Equipment Analysis Engine
-- =========================================================

local _scratchArmorTraitsMap = {}
local _scratchJewelryTraitsMap = {}
local _scratchSetsById = {}
local _recycleArmorTraits = {}
local _recycleJewelryTraits = {}
local _recycleSets = {}
local _scratchFormatOpts = {}

local _activeSortLookupFn = nil
local _activeSortFormatFn = nil

local function sortTraitsComparator(a, b)
    if a.count ~= b.count then
        return a.count > b.count
    end
    local an = A.GetTraitShort(a.traitType, _activeSortLookupFn, _activeSortFormatFn)
    local bn = A.GetTraitShort(b.traitType, _activeSortLookupFn, _activeSortFormatFn)
    if an ~= bn then
        return an < bn
    end
    return (a.traitType or 0) < (b.traitType or 0)
end

local function sortTraitList(list, lookupFn, formatFn)
    if #list <= 1 then return end
    _activeSortLookupFn = lookupFn
    _activeSortFormatFn = formatFn
    local ok, err = pcall(table.sort, list, sortTraitsComparator)
    _activeSortLookupFn = nil
    _activeSortFormatFn = nil
    if not ok then
        error(err)
    end
end

local function sortSetsComparator(a, b)
    local catA = a.sortCategory or 99
    local catB = b.sortCategory or 99
    if catA ~= catB then
        return catA < catB
    end
    if catA == 1 then
        local subA = a.sortSub or 9
        local subB = b.sortSub or 9
        if subA ~= subB then
            return subA < subB
        end
    end
    local nameA = a.name or ""
    local nameB = b.name or ""
    if nameA ~= nameB then
        return nameA < nameB
    end
    return (a.id or 0) < (b.id or 0)
end

local function getOrCreateSetEntry(setId, rawSetName, setMax, formatFn, capFn)
    local entry = _scratchSetsById[setId]
    if not entry then
        entry = table.remove(_recycleSets) or {}
        entry.id = setId
        entry.name = A.CleanSetName(rawSetName, formatFn, capFn)
        entry.max = setMax or 0
        entry.num = 0
        entry.bodyNum = 0
        entry.frontWeaponNum = 0
        entry.backWeaponNum = 0
        entry.frontBarNum = 0
        entry.backBarNum = 0
        entry.hasHead = false
        entry.hasShoulder = false
        entry.hasFrontWeapon = false
        entry.hasBackWeapon = false
        entry.sortCategory = 99
        entry.sortSub = 9
        entry.locationTag = ""
        entry.formattedTag = ""
        entry.isGreen = false
        entry.countText = "0/0"
        _scratchSetsById[setId] = entry
    else
        if entry.name == "" and rawSetName and rawSetName ~= "" then
            entry.name = A.CleanSetName(rawSetName, formatFn, capFn)
        end
        if (entry.max or 0) == 0 and setMax and setMax > 0 then
            entry.max = setMax
        end
    end
    return entry
end

local function processWeaponSlot(slot, isBack, formatFn, capFn)
    if not slot or not slot.hasItem then return end
    local setId = slot.setId
    if not setId or setId == 0 then return end

    local entry = getOrCreateSetEntry(setId, slot.setName, slot.setMax, formatFn, capFn)
    local pieces = slot.isTwoHanded and 2 or 1
    if isBack then
        entry.backWeaponNum = entry.backWeaponNum + pieces
    else
        entry.frontWeaponNum = entry.frontWeaponNum + pieces
    end
end

-- Analyzes a pure equipment snapshot and returns structured weights, traits,
-- categorized/sorted sets, missing slots, and formatted warning text.
-- Optionally reuses `resultOut` (and its sub-tables/entries) to minimize GC.
function A.AnalyzeEquipment(snapshot, options, resultOut)
    snapshot = snapshot or {}
    options = options or {}

    local showArmorTraits         = (options.showArmorTraits ~= false)
    local colorCodedTraits        = (options.colorCodedTraits ~= false)
    local showJewelryTraits       = (options.showJewelryTraits ~= false)
    local colorCodedJewelryTraits = (options.colorCodedJewelryTraits ~= false)
    local showLocationTags        = (options.showLocationTags ~= false)
    local showMissingGearWarning  = (options.showMissingGearWarning ~= false)
    local showAbilityWarning      = (options.showAbilityWarning ~= false)
    local traitLookupFn           = options.traitLookupFn
    local formatLocalizedFn       = options.formatLocalizedFn
    local capitalizeFn            = options.capitalizeFn
    local noneTrait               = ITEM_TRAIT_TYPE_NONE or 0

    -- Reset scratch state
    clearTable(_scratchArmorTraitsMap)
    clearTable(_scratchJewelryTraitsMap)
    clearTable(_scratchSetsById)
    clearArray(_recycleArmorTraits)
    clearArray(_recycleJewelryTraits)
    clearArray(_recycleSets)

    -- Prepare output container (reuse in place when resultOut is provided)
    local reuse = (type(resultOut) == "table")
    local res = reuse and resultOut or {}

    local weights = (reuse and type(res.weights) == "table") and res.weights or {}
    weights.light = 0
    weights.medium = 0
    weights.heavy = 0
    res.weights = weights

    local armorTraits
    if reuse and type(res.armorTraits) == "table" then
        armorTraits = res.armorTraits
        drainArrayToPool(armorTraits, _recycleArmorTraits)
    else
        armorTraits = {}
        res.armorTraits = armorTraits
    end

    local jewelryTraits
    if reuse and type(res.jewelryTraits) == "table" then
        jewelryTraits = res.jewelryTraits
        drainArrayToPool(jewelryTraits, _recycleJewelryTraits)
    else
        jewelryTraits = {}
        res.jewelryTraits = jewelryTraits
    end

    local sets
    if reuse and type(res.sets) == "table" then
        sets = res.sets
        drainArrayToPool(sets, _recycleSets)
    else
        sets = {}
        res.sets = sets
    end

    local missingSlots
    if reuse and type(res.missingSlots) == "table" then
        missingSlots = res.missingSlots
        clearArray(missingSlots)
    else
        missingSlots = {}
        res.missingSlots = missingSlots
    end

    local warnings
    if reuse and type(res.warnings) == "table" then
        warnings = res.warnings
        clearArray(warnings)
    else
        warnings = {}
        res.warnings = warnings
    end

    -- 1. Armor slots: weights, traits, body set pieces, missing slots
    local armor = snapshot.armor
    if armor then
        for i = 1, #armor do
            local slot = armor[i]
            if slot then
                if slot.hasItem then
                    local at = slot.armorType
                    if at == "light" then
                        weights.light = weights.light + 1
                    elseif at == "medium" then
                        weights.medium = weights.medium + 1
                    elseif at == "heavy" then
                        weights.heavy = weights.heavy + 1
                    end

                    local traitType = slot.traitType
                    if traitType and traitType ~= 0 and traitType ~= noneTrait then
                        _scratchArmorTraitsMap[traitType] = (_scratchArmorTraitsMap[traitType] or 0) + 1
                    end

                    local setId = slot.setId
                    if setId and setId ~= 0 then
                        local entry = getOrCreateSetEntry(setId, slot.setName, slot.setMax, formatLocalizedFn, capitalizeFn)
                        entry.bodyNum = entry.bodyNum + 1
                        if slot.isHead then entry.hasHead = true end
                        if slot.isShoulder then entry.hasShoulder = true end
                    end
                else
                    missingSlots[#missingSlots + 1] = slot.slotLabel or "Armor"
                end
            end
        end
    end

    -- 2. Jewelry slots: traits, body set pieces, missing slots
    local jewelry = snapshot.jewelry
    if jewelry then
        for i = 1, #jewelry do
            local slot = jewelry[i]
            if slot then
                if slot.hasItem then
                    local traitType = slot.traitType
                    if traitType and traitType ~= 0 and traitType ~= noneTrait then
                        _scratchJewelryTraitsMap[traitType] = (_scratchJewelryTraitsMap[traitType] or 0) + 1
                    end

                    local setId = slot.setId
                    if setId and setId ~= 0 then
                        local entry = getOrCreateSetEntry(setId, slot.setName, slot.setMax, formatLocalizedFn, capitalizeFn)
                        entry.bodyNum = entry.bodyNum + 1
                    end
                else
                    missingSlots[#missingSlots + 1] = slot.slotLabel or "Jewelry"
                end
            end
        end
    end

    -- 3. Weapon slots: front/back bar set pieces & missing weapon checks
    local weapons   = snapshot.weapons
    local frontMain = weapons and weapons.frontMain
    local frontOff  = weapons and weapons.frontOff
    local backMain  = weapons and weapons.backMain
    local backOff   = weapons and weapons.backOff

    processWeaponSlot(frontMain, false, formatLocalizedFn, capitalizeFn)
    processWeaponSlot(frontOff, false, formatLocalizedFn, capitalizeFn)
    processWeaponSlot(backMain, true, formatLocalizedFn, capitalizeFn)
    processWeaponSlot(backOff, true, formatLocalizedFn, capitalizeFn)

    local fbMainHas = frontMain and frontMain.hasItem
    local fbMain2H  = fbMainHas and frontMain.isTwoHanded
    local fbOffHas  = frontOff and frontOff.hasItem
    if not fbMainHas or (not fbMain2H and not fbOffHas) then
        missingSlots[#missingSlots + 1] = "FB weapon"
    end

    local bbMainHas = backMain and backMain.hasItem
    local bbMain2H  = bbMainHas and backMain.isTwoHanded
    local bbOffHas  = backOff and backOff.hasItem
    if not bbMainHas or (not bbMain2H and not bbOffHas) then
        missingSlots[#missingSlots + 1] = "BB weapon"
    end

    -- 4. Aggregate, sort & format traits
    for traitType, count in pairs(_scratchArmorTraitsMap) do
        local entry = table.remove(_recycleArmorTraits) or {}
        entry.traitType = traitType
        entry.count = count
        armorTraits[#armorTraits + 1] = entry
    end
    sortTraitList(armorTraits, traitLookupFn, formatLocalizedFn)

    for traitType, count in pairs(_scratchJewelryTraitsMap) do
        local entry = table.remove(_recycleJewelryTraits) or {}
        entry.traitType = traitType
        entry.count = count
        jewelryTraits[#jewelryTraits + 1] = entry
    end
    sortTraitList(jewelryTraits, traitLookupFn, formatLocalizedFn)

    if showArmorTraits then
        _scratchFormatOpts.colorCoded = colorCodedTraits
        _scratchFormatOpts.maxShownWhenMany = 4
        _scratchFormatOpts.lookupFn = traitLookupFn
        _scratchFormatOpts.formatFn = formatLocalizedFn
        res.armorTraitsText = A.FormatTraitSummary(armorTraits, _scratchFormatOpts)
    else
        res.armorTraitsText = ""
    end

    if showJewelryTraits then
        _scratchFormatOpts.colorCoded = colorCodedJewelryTraits
        _scratchFormatOpts.maxShownWhenMany = nil
        _scratchFormatOpts.lookupFn = traitLookupFn
        _scratchFormatOpts.formatFn = formatLocalizedFn
        res.jewelryTraitsText = A.FormatTraitSummary(jewelryTraits, _scratchFormatOpts)
    else
        res.jewelryTraitsText = ""
    end
    _scratchFormatOpts.lookupFn = nil
    _scratchFormatOpts.formatFn = nil

    -- 5. Categorize, tag, color-check & sort sets
    local specialMin = A.SPECIAL_SET_MIN_PIECES
    for _, entry in pairs(_scratchSetsById) do
        local bodyNum        = entry.bodyNum
        local frontWeaponNum = entry.frontWeaponNum
        local backWeaponNum  = entry.backWeaponNum

        local frontBarNum    = bodyNum + frontWeaponNum
        local backBarNum     = bodyNum + backWeaponNum
        local num            = (frontBarNum >= backBarNum) and frontBarNum or backBarNum
        local max            = entry.max or 0

        local hasFrontWeapon = (frontWeaponNum > 0)
        local hasBackWeapon  = (backWeaponNum > 0)

        entry.frontBarNum    = frontBarNum
        entry.backBarNum     = backBarNum
        entry.num            = num
        entry.hasFrontWeapon = hasFrontWeapon
        entry.hasBackWeapon  = hasBackWeapon

        -- 6-tier categorization
        if max == 2 and (entry.hasHead or entry.hasShoulder) then
            entry.sortCategory = 1 -- Monster Set
            entry.sortSub      = entry.hasHead and 1 or 2
        elseif max == 1 then
            entry.sortCategory = 2 -- Mythic
            entry.sortSub      = 9
        elseif hasFrontWeapon and hasBackWeapon then
            entry.sortCategory = 6 -- Both Weapon Bars Set
            entry.sortSub      = 9
        elseif hasFrontWeapon then
            entry.sortCategory = 4 -- Front Bar Set
            entry.sortSub      = 9
        elseif hasBackWeapon then
            entry.sortCategory = 5 -- Back Bar Set
            entry.sortSub      = 9
        else
            entry.sortCategory = 3 -- Body Set
            entry.sortSub      = 9
        end

        -- Location tag
        local locationTag
        if hasFrontWeapon and hasBackWeapon then
            locationTag = "(wp)"
        elseif hasFrontWeapon then
            locationTag = "(fb)"
        elseif hasBackWeapon then
            locationTag = "(bb)"
        elseif bodyNum > 0 then
            locationTag = "(b)"
        else
            locationTag = ""
        end
        entry.locationTag  = locationTag
        entry.formattedTag = (showLocationTags and locationTag ~= "")
            and ("|c00FFFF" .. locationTag .. "|r")
            or ""

        -- Viable / active piece threshold coloring
        local minPieces         = specialMin[entry.id]
        local isComplete        = (max > 0 and num >= max)
        local isSpecialGreen    = (minPieces ~= nil and num >= minPieces)
        local isMonsterOneOfTwo = (max == 2 and num == 1 and (entry.hasHead or entry.hasShoulder))
        entry.isGreen           = isComplete or isSpecialGreen or isMonsterOneOfTwo

        entry.countText = string.format("%d/%d", num, max)

        sets[#sets + 1] = entry
    end

    table.sort(sets, sortSetsComparator)

    -- 6. Warnings (invalid abilities & missing gear)
    if showAbilityWarning and (snapshot.invalidFrontAbility or snapshot.invalidBackAbility) then
        if snapshot.invalidFrontAbility and snapshot.invalidBackAbility then
            warnings[#warnings + 1] = "Invalid ability! (FB, BB)"
        elseif snapshot.invalidFrontAbility then
            warnings[#warnings + 1] = "Invalid ability! (FB)"
        else
            warnings[#warnings + 1] = "Invalid ability! (BB)"
        end
    end

    if showMissingGearWarning and #missingSlots > 0 then
        if #missingSlots > 3 then
            warnings[#warnings + 1] = string.format(
                "Missing: %s, %s, %s (+%d)",
                missingSlots[1], missingSlots[2], missingSlots[3], #missingSlots - 3
            )
        else
            warnings[#warnings + 1] = "Missing: " .. table.concat(missingSlots, ", ")
        end
    end

    res.warningText = (#warnings > 0) and table.concat(warnings, "\n") or ""

    -- Release scratch references
    clearTable(_scratchArmorTraitsMap)
    clearTable(_scratchJewelryTraitsMap)
    clearTable(_scratchSetsById)
    clearArray(_recycleArmorTraits)
    clearArray(_recycleJewelryTraits)
    clearArray(_recycleSets)

    return res
end
