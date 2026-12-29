CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Read-only worn equipment snapshot. Set counts are reconstructed per bar.
CombatCue.Equipment = {}
local E = CombatCue.Equipment
local cache
local slots = {
    { "HEAD" }, { "SHOULDERS" }, { "CHEST" }, { "HAND" }, { "WAIST" }, { "LEGS" }, { "FEET" },
    { "NECK" }, { "RING1" }, { "RING2" },
    { "MAIN_HAND", "main" }, { "OFF_HAND", "main" },
    { "BACKUP_MAIN", "backup" }, { "BACKUP_OFF", "backup" },
}
-- Item metadata can be absent in partial snapshots. Preserve all API returns
-- and let unexpected errors surface during development.
-- Crafted alchemy items can expose their effects through three separate
-- indices. Never substitute a partial description if an index fails.
local function poisonMetadata(link)
    local hasEffect, name, description, cooldown = GetItemLinkOnUseAbilityInfo(link)
    local result = { effectName = hasEffect and name or nil, cooldown = hasEffect and cooldown or nil,
        description = hasEffect and description or nil }
    local descriptions = {}
    for index = 1, 3 do
        local ok, hasTrait, traitDescription = pcall(GetItemLinkTraitOnUseAbilityInfo, link, index)
        if not ok or (hasTrait and (type(traitDescription) ~= "string" or not traitDescription:match("%S"))) then
            result.description, result.traitsIncomplete = nil, true
            return result
        end
        if hasTrait then descriptions[#descriptions + 1] = traitDescription end
    end
    if #descriptions > 0 then
        result.traitDescriptions = descriptions
        result.description = table.concat(descriptions, "\n")
    end
    return result
end
-- Strength is only available for unambiguous tooltip forms.
function E.EnchantStrength(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local raw, damageType = text:match("^%s*deals%s+([%d,]+)%s+(%a+)%s+damage[%.!]?%s*$")
    if raw then return tonumber((raw:gsub(",", ""))), damageType end
    raw = text:match("^%s*adds%s+([%d,]+)%s+weapon and spell damage[%.!]?%s*$")
        or text:match("^%s*increases your weapon and spell damage by%s+([%d,]+)%s+for%s+[%d%.]+%s+seconds?[%.!]?%s*$")
    if raw then return tonumber((raw:gsub(",", ""))), "weapon and spell damage" end
end
-- The target API documents these queries. Some clients or test environments
-- may omit them or fail while changing equipment. False records an unknown
-- result without dropping the key from the suppression cache.
local function suppressionInfo(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, kind = pcall(fn, ...)
    if not ok or type(kind) ~= "number" then return false end
    return kind
end
-- API 101051 returns ItemBonusSuppressionType for all four queries.
-- The set-specific name is a compatibility alias in the official UI. Keep
-- category handling explicit so a missing alias cannot disable other gear.
local function noSuppression(category)
    if category == "set" then
        return ITEM_SET_SUPPRESSION_TYPE_NONE or ITEM_BONUS_SUPPRESSION_TYPE_NONE
    end
    return ITEM_BONUS_SUPPRESSION_TYPE_NONE
end
function E.SuppressionState(kind, category)
    local none = noSuppression(category)
    if type(kind) ~= "number" or type(none) ~= "number" then return "unknown" end
    return kind == none and "active" or "suppressed"
end
function E.BonusAvailable(kind, category)
    return E.SuppressionState(kind, category) == "active"
end
function E.BonusUsable(kind, category)
    return E.SuppressionState(kind, category) ~= "suppressed"
end
function E.Suppressed(kind, category)
    return E.SuppressionState(kind, category) == "suppressed"
end
function E.SetAvailable(set)
    return not set.suppressed
end
-- Links identify items, but do not change when their bonuses are suppressed.
-- Sort the observed suppression types so equivalent scans share an identity.
local function suppressionFingerprint(result, hasEnchant, hasPoison)
    local rows = {}
    local function add(kind, id, value)
        rows[#rows + 1] = kind .. ":" .. tostring(id) .. "=" .. ((value == false or value == nil) and "?" or tostring(value))
    end
    if hasEnchant then add("enchant", "global", result.enchantSuppression) end
    if hasPoison then add("poison", "global", result.poisonSuppression) end
    for id, value in pairs(result.traitSuppressions) do add("trait", id, value) end
    for id, value in pairs(result.setSuppressions) do add("set", id, value) end
    table.sort(rows)
    return "suppression[" .. table.concat(rows, ",") .. "]"
end
local function addItem(bar, item)
    if not item.setId then return end
    local set = bar.sets[item.baseSetId]
    if not set then
        set = { id = item.baseSetId, name = item.setName, normal = 0, perfected = 0, bonuses = {} }
        bar.sets[item.baseSetId] = set
    end
    local count = item.pieces
    if item.perfected then set.perfected = set.perfected + count else set.normal = set.normal + count end
    set.total = set.normal + set.perfected
    for _, bonus in ipairs(item.setBonuses) do
        local key = tostring(bonus.required) .. (bonus.perfected and ":p" or ":n")
        set.bonuses[key] = { required = bonus.required, description = bonus.description,
            perfected = bonus.perfected, setId = bonus.setId }
    end
end
function E.Invalidate() cache = nil end
function E.SuppressionChanged()
    if not cache then return false end
    if cache.enchantSuppression ~= suppressionInfo(GetItemEnchantSuppressionInfo)
        or cache.poisonSuppression ~= suppressionInfo(GetItemPoisonSuppressionInfo) then return true end
    for trait, prior in pairs(cache.traitSuppressions or {}) do
        if suppressionInfo(GetItemTraitSuppressionInfo, trait) ~= prior then return true end
    end
    for setId, prior in pairs(cache.setSuppressions or {}) do
        if suppressionInfo(GetItemSetSuppressionInfo, setId) ~= prior then return true end
    end
    return false
end
function E.Get()
    if cache then CombatCue.Performance.Record("equipment cache hits", 1); return cache end
    local started = CombatCue.Performance.Now()
    local result = { items = {}, bars = {}, missing = {}, fingerprint = "equipment-unavailable" }
    result.traitSuppressions, result.setSuppressions = {}, {}
    result.enchantSuppression = suppressionInfo(GetItemEnchantSuppressionInfo)
    result.poisonSuppression = suppressionInfo(GetItemPoisonSuppressionInfo)
    local incomplete = false
    local missingKinds = {}
    local function unknown(kind)
        if not missingKinds[kind] then
            missingKinds[kind] = true
            result.missing[#result.missing + 1] = kind .. " suppression unknown"
        end
    end
    local main, backup = { sets = {}, items = {} }, { sets = {}, items = {} }
    result.bars[HOTBAR_CATEGORY_PRIMARY or 1] = main
    result.bars[HOTBAR_CATEGORY_BACKUP or 2] = backup
    local fingerprint = { "gear51" }
    local hasEnchant, hasEquippedPoison = false, false
    local poisonLinks = {}
    for _, entry in ipairs(slots) do
        local slot = _G["EQUIP_SLOT_" .. entry[1]]
        if slot ~= nil then
            local link = GetItemLink(BAG_WORN, slot, LINK_STYLE_DEFAULT)
            if link and link ~= "" then
                local item = { slot = slot, slotName = entry[1], link = link, bar = entry[2], setBonuses = {} }
                item.id = GetItemLinkItemId(link)
                item.name = GetItemLinkName(link)
                item.itemType, item.specializedType = GetItemLinkItemType(link)
                item.weaponType = GetItemLinkWeaponType(link)
                item.armorType = GetItemLinkArmorType(link)
                item.equipType = GetItemLinkEquipType(link)
                item.trait, item.traitDescription = GetItemLinkTraitInfo(link)
                if item.trait then
                    if result.traitSuppressions[item.trait] == nil then
                        result.traitSuppressions[item.trait] = suppressionInfo(GetItemTraitSuppressionInfo, item.trait)
                    end
                    item.traitSuppression = result.traitSuppressions[item.trait]
                    if not E.BonusAvailable(item.traitSuppression, "trait") and not E.Suppressed(item.traitSuppression, "trait") then unknown("Trait") end
                end
                item.enchantHasCharges, item.enchantName, item.enchantDescription = GetItemLinkEnchantInfo(link)
                -- Static armor and jewelry glyphs may have a description without charges.
                item.hasEnchant = item.enchantHasCharges == true or
                    (type(item.enchantDescription) == "string" and item.enchantDescription ~= "")
                hasEnchant = hasEnchant or item.hasEnchant
                if item.hasEnchant then
                    item.enchantSuppression = result.enchantSuppression
                    if not E.BonusAvailable(item.enchantSuppression, "enchant") and not E.Suppressed(item.enchantSuppression, "enchant") then unknown("Enchant") end
                end
                item.enchantId = GetItemLinkFinalEnchantId(link)
                if item.hasEnchant then
                    item.defaultEnchantId = GetItemLinkDefaultEnchantId(link)
                    item.appliedEnchantId = GetItemLinkAppliedEnchantId(link)
                    if item.enchantId and item.enchantId > 0 then
                        item.enchantSearchCategory = GetEnchantSearchCategoryType(item.enchantId)
                        item.enchantProcAbilityId = GetEnchantProcAbilityId(item.enchantId)
                    end
                    item.enchantStrength, item.enchantStrengthType = E.EnchantStrength(item.enchantDescription)
                end
                item.charges = GetItemLinkNumEnchantCharges(link)
                item.maxCharges = GetItemLinkMaxEnchantCharges(link)
                item.quality = GetItemLinkFunctionalQuality(link)
                item.displayQuality = GetItemLinkDisplayQuality(link)
                item.level = GetItemLinkRequiredLevel(link)
                item.cp = GetItemLinkRequiredChampionPoints(link)
                item.weaponPower = GetItemLinkWeaponPower(link)
                item.armor = GetItemLinkArmorRating(link, true)
                item.condition = GetItemCondition(BAG_WORN, slot)
                local has, name, num, _, _, setId = GetItemLinkSetInfo(link, false)
                item.pieces = EQUIP_TYPE_TWO_HAND and item.equipType == EQUIP_TYPE_TWO_HAND and 2 or 1
                if has and setId and setId > 0 then
                    local base = GetItemSetUnperfectedSetId(setId)
                    item.setId, item.baseSetId, item.setName = setId, (base and base > 0) and base or setId, name
                    if result.setSuppressions[setId] == nil then
                        result.setSuppressions[setId] = suppressionInfo(GetItemSetSuppressionInfo, setId)
                    end
                    item.setSuppression = result.setSuppressions[setId]
                    if E.SuppressionState(item.setSuppression, "set") == "unknown" then unknown("Set") end
                    item.perfected = base and base > 0 or false
                    for index = 1, math.min(num or 0, 20) do
                        local required, description, perfected = GetItemLinkSetBonusInfo(link, false, index)
                        if required then item.setBonuses[#item.setBonuses + 1] = {
                            required = required, description = description, perfected = perfected and true or false,
                            setId = setId } end
                    end
                end
                if entry[1] == "MAIN_HAND" or entry[1] == "BACKUP_MAIN" then
                    local hasPoison, count, name, poisonLink = GetItemPairedPoisonInfo(slot)
                    item.poison = { present = hasPoison, count = count, name = name, link = poisonLink,
                        suppression = result.poisonSuppression }
                    hasEquippedPoison = hasEquippedPoison or hasPoison == true
                    if hasPoison and not E.BonusAvailable(result.poisonSuppression, "poison") and not E.Suppressed(result.poisonSuppression, "poison") then unknown("Poison") end
                    if hasPoison and poisonLink then
                        if not poisonLinks[poisonLink] then poisonLinks[poisonLink] = poisonMetadata(poisonLink) end
                        local metadata = poisonLinks[poisonLink]
                        item.poison.effectName, item.poison.description, item.poison.cooldown =
                            metadata.effectName, metadata.description, metadata.cooldown
                        item.poison.traitDescriptions, item.poison.traitsIncomplete =
                            metadata.traitDescriptions, metadata.traitsIncomplete
                        if metadata.traitsIncomplete then
                            result.missing[#result.missing + 1] = entry[1] .. " poison traits unavailable"
                        end
                    end
                    fingerprint[#fingerprint + 1] = entry[1] .. ":poison="
                        .. (hasPoison and (poisonLink or name or "?") or "none")
                        .. ((count and count <= 0) and ":empty" or "")
                end
                result.items[#result.items + 1] = item
                fingerprint[#fingerprint + 1] = entry[1] .. "=" .. link
                if entry[2] ~= "backup" then main.items[#main.items + 1] = item; addItem(main, item) end
                if entry[2] ~= "main" then backup.items[#backup.items + 1] = item; addItem(backup, item) end
            else
                local itemId = GetItemId(BAG_WORN, slot)
                if type(itemId) ~= "number" or itemId > 0 then
                    incomplete = true
                    result.missing[#result.missing + 1] = entry[1] .. " item link unavailable"
                    fingerprint[#fingerprint + 1] = entry[1] .. "=?"
                end
            end
        else
            incomplete = true
            result.missing[#result.missing + 1] = entry[1] .. " slot unavailable"
        end
    end
    for _, bar in pairs(result.bars) do
        for _, set in pairs(bar.sets) do
            local suppressedSet, unknownSet = false, false
            for _, item in ipairs(bar.items) do
                if item.baseSetId == set.id then
                    if E.Suppressed(item.setSuppression, "set") then suppressedSet = true end
                    if E.SuppressionState(item.setSuppression, "set") == "unknown" then
                        unknownSet = true
                    end
                end
            end
            set.suppressed, set.suppressionUnknown = suppressedSet, unknownSet
            for _, bonus in pairs(set.bonuses) do
                bonus.active = E.SetAvailable(set) and (bonus.perfected and set.perfected or set.total) >= bonus.required
                bonus.suppressionUncertain = unknownSet
            end
        end
    end
    fingerprint[#fingerprint + 1] = suppressionFingerprint(result, hasEnchant, hasEquippedPoison)
    result.fingerprint = table.concat(fingerprint, "|")
    CombatCue.Performance.Record("equipment scan ms", CombatCue.Performance.Now() - started)
    -- A thrown scan never publishes a partially constructed snapshot. Missing
    -- worn links are retried on the next read as the inventory may still load.
    if not incomplete then cache = result end
    return result
end
function E.Bar(bar)
    return E.Get().bars[bar]
end
-- Preserve both hands' weapon types for observed attack diagnostics.
function E.WeaponTypes(bar)
    local data = E.Bar(bar)
    local main, off
    for _, item in ipairs(data and data.items or {}) do
        if item.bar and item.weaponType and item.weaponType > 0 then
            if item.slotName == "MAIN_HAND" or item.slotName == "BACKUP_MAIN" then main = item.weaponType end
            if item.slotName == "OFF_HAND" or item.slotName == "BACKUP_OFF" then off = item.weaponType end
        end
    end
    if not main and not off then return nil end
    return tostring(main or "-") .. "/" .. tostring(off or "-")
end
function E.Lines(mode)
    local gear, lines = E.Get(), {}
    if mode == "items" or mode == "enchants" or mode == "traits" then
        for _, item in ipairs(gear.items) do
            local detail = mode == "enchants" and (item.enchantDescription or "unknown")
                or mode == "traits" and (item.traitDescription or "unknown")
                or ("ID " .. tostring(item.id or "?") .. " · quality " .. tostring(item.quality or "?"))
            if mode == "enchants" and item.hasEnchant then
                detail = detail .. " · ID " .. tostring(item.enchantId or "?")
                    .. " · strength " .. tostring(item.enchantStrength or "?")
                    .. (item.enchantStrengthType and (" " .. item.enchantStrengthType) or "")
            end
            lines[#lines + 1] = item.slotName .. " · " .. (item.name or tostring(item.id or "?")) .. " · " .. detail
        end
    else
        local front, back = E.Bar(HOTBAR_CATEGORY_PRIMARY or 1), E.Bar(HOTBAR_CATEGORY_BACKUP or 2)
        local ids = {}
        for id in pairs(front and front.sets or {}) do ids[id] = true end
        for id in pairs(back and back.sets or {}) do ids[id] = true end
        for id in pairs(ids) do
            local a, b = front and front.sets[id], back and back.sets[id]
            lines[#lines + 1] = (a or b).name .. " · front " .. tostring(a and a.total or 0)
                .. " / back " .. tostring(b and b.total or 0) .. " · ID " .. tostring(id)
        end
        table.sort(lines)
    end
    for _, reason in ipairs(gear.missing) do lines[#lines + 1] = reason end
    if #lines == 0 then lines[1] = "No equipped item data available." end
    return lines
end
