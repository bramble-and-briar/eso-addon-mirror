-- Read-only worn equipment snapshot. Set counts are reconstructed per bar.
CombatCueEquipment = {}
local E = CombatCueEquipment
local cache
local slots = {
    { "HEAD" }, { "SHOULDERS" }, { "CHEST" }, { "HAND" }, { "WAIST" }, { "LEGS" }, { "FEET" },
    { "NECK" }, { "RING1" }, { "RING2" },
    { "MAIN_HAND", "main" }, { "OFF_HAND", "main" },
    { "BACKUP_MAIN", "backup" }, { "BACKUP_OFF", "backup" },
}
-- Optional API calls return nil when unavailable. The snapshot records missing links.
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f, g = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g end
end
-- Crafted alchemy items can expose their effects through three separate
-- indices. Never substitute a partial description if an index fails.
local function poisonMetadata(link)
    local hasEffect, name, description, cooldown = read(GetItemLinkOnUseAbilityInfo, link)
    local result = { effectName = hasEffect and name or nil, cooldown = hasEffect and cooldown or nil,
        description = hasEffect and description or nil }
    if type(GetItemLinkTraitOnUseAbilityInfo) ~= "function" then return result end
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
local function suppressed(kind)
    return kind ~= nil and ITEM_BONUS_SUPPRESSION_TYPE_NONE ~= nil and kind ~= ITEM_BONUS_SUPPRESSION_TYPE_NONE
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
    if cache.enchantSuppression ~= read(GetItemEnchantSuppressionInfo)
        or cache.poisonSuppression ~= read(GetItemPoisonSuppressionInfo) then return true end
    for trait, prior in pairs(cache.traitSuppressions or {}) do
        if (read(GetItemTraitSuppressionInfo, trait) or false) ~= prior then return true end
    end
    for setId, prior in pairs(cache.setSuppressions or {}) do
        if (read(GetItemSetSuppressionInfo, setId) or false) ~= prior then return true end
    end
    return false
end
function E.Get()
    if cache then CombatCuePerformance.Record("equipment cache hits", 1); return cache end
    local started = CombatCuePerformance.Now()
    local result = { items = {}, bars = {}, missing = {}, fingerprint = "equipment-unavailable" }
    cache = result
    result.traitSuppressions, result.setSuppressions = {}, {}
    result.enchantSuppression = read(GetItemEnchantSuppressionInfo)
    result.poisonSuppression = read(GetItemPoisonSuppressionInfo)
    if not BAG_WORN or not GetItemLink then
        result.missing[#result.missing + 1] = "Worn item API unavailable"
        CombatCuePerformance.Record("equipment scan ms", CombatCuePerformance.Now() - started)
        return result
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
            local link = read(GetItemLink, BAG_WORN, slot, LINK_STYLE_DEFAULT)
            if link and link ~= "" then
                local item = { slot = slot, slotName = entry[1], link = link, bar = entry[2], setBonuses = {} }
                item.id = read(GetItemLinkItemId, link)
                item.name = read(GetItemLinkName, link)
                item.itemType, item.specializedType = read(GetItemLinkItemType, link)
                item.weaponType = read(GetItemLinkWeaponType, link)
                item.armorType = read(GetItemLinkArmorType, link)
                item.equipType = read(GetItemLinkEquipType, link)
                item.trait, item.traitDescription = read(GetItemLinkTraitInfo, link)
                if item.trait then
                    if result.traitSuppressions[item.trait] == nil then
                        result.traitSuppressions[item.trait] = read(GetItemTraitSuppressionInfo, item.trait) or false
                    end
                    item.traitSuppression = result.traitSuppressions[item.trait] or nil
                end
                item.enchantHasCharges, item.enchantName, item.enchantDescription = read(GetItemLinkEnchantInfo, link)
                -- Static armor and jewelry glyphs may have a description without charges.
                item.hasEnchant = item.enchantHasCharges == true or
                    (type(item.enchantDescription) == "string" and item.enchantDescription ~= "")
                hasEnchant = hasEnchant or item.hasEnchant
                if item.hasEnchant then item.enchantSuppression = result.enchantSuppression end
                item.enchantId = read(GetItemLinkFinalEnchantId, link)
                if item.hasEnchant then
                    item.defaultEnchantId = read(GetItemLinkDefaultEnchantId, link)
                    item.appliedEnchantId = read(GetItemLinkAppliedEnchantId, link)
                    if item.enchantId and item.enchantId > 0 then
                        item.enchantSearchCategory = read(GetEnchantSearchCategoryType, item.enchantId)
                        item.enchantProcAbilityId = read(GetEnchantProcAbilityId, item.enchantId)
                    end
                    item.enchantStrength, item.enchantStrengthType = E.EnchantStrength(item.enchantDescription)
                end
                item.charges = read(GetItemLinkNumEnchantCharges, link)
                item.maxCharges = read(GetItemLinkMaxEnchantCharges, link)
                item.quality = read(GetItemLinkFunctionalQuality, link)
                item.displayQuality = read(GetItemLinkDisplayQuality, link)
                item.level = read(GetItemLinkRequiredLevel, link)
                item.cp = read(GetItemLinkRequiredChampionPoints, link)
                item.weaponPower = read(GetItemLinkWeaponPower, link)
                item.armor = read(GetItemLinkArmorRating, link, true)
                item.condition = read(GetItemCondition, BAG_WORN, slot)
                local has, name, num, _, _, setId = read(GetItemLinkSetInfo, link, false)
                item.pieces = EQUIP_TYPE_TWO_HAND and item.equipType == EQUIP_TYPE_TWO_HAND and 2 or 1
                if has and setId and setId > 0 then
                    local base = read(GetItemSetUnperfectedSetId, setId)
                    item.setId, item.baseSetId, item.setName = setId, (base and base > 0) and base or setId, name
                    if result.setSuppressions[setId] == nil then
                        result.setSuppressions[setId] = read(GetItemSetSuppressionInfo, setId) or false
                    end
                    item.setSuppression = result.setSuppressions[setId] or nil
                    item.perfected = base and base > 0 or false
                    for index = 1, math.min(num or 0, 20) do
                        local required, description, perfected = read(GetItemLinkSetBonusInfo, link, false, index)
                        if required then item.setBonuses[#item.setBonuses + 1] = {
                            required = required, description = description, perfected = perfected and true or false,
                            setId = setId } end
                    end
                end
                if entry[1] == "MAIN_HAND" or entry[1] == "BACKUP_MAIN" then
                    local hasPoison, count, name, poisonLink = read(GetItemPairedPoisonInfo, slot)
                    item.poison = { present = hasPoison, count = count, name = name, link = poisonLink,
                        suppression = result.poisonSuppression }
                    hasEquippedPoison = hasEquippedPoison or hasPoison == true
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
            elseif (read(GetItemId, BAG_WORN, slot) or 0) > 0 then
                result.missing[#result.missing + 1] = entry[1] .. " item link unavailable"
                fingerprint[#fingerprint + 1] = entry[1] .. "=?"
            end
        else
            result.missing[#result.missing + 1] = entry[1] .. " slot unavailable"
        end
    end
    for _, bar in pairs(result.bars) do
        for _, set in pairs(bar.sets) do
            for _, bonus in pairs(set.bonuses) do
                local suppressedSet = false
                for _, item in ipairs(bar.items) do
                    if item.baseSetId == set.id and suppressed(item.setSuppression) then suppressedSet = true; break end
                end
                bonus.active = not suppressedSet and (bonus.perfected and set.perfected or set.total) >= bonus.required
                set.suppressed = suppressedSet
            end
        end
    end
    fingerprint[#fingerprint + 1] = suppressionFingerprint(result, hasEnchant, hasEquippedPoison)
    result.fingerprint = table.concat(fingerprint, "|")
    CombatCuePerformance.Record("equipment scan ms", CombatCuePerformance.Now() - started)
    return result
end
function E.Suppressed(kind) return suppressed(kind) end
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
