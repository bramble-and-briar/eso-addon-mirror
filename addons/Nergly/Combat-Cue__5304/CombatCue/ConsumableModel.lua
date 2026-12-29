CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Read-only consumable provenance. Live stats already include active effects.
CombatCue.Consumables = {}
local C = CombatCue.Consumables
local lastUse, observed = nil, {}
function C.Reset() lastUse, observed = nil, {} end
function C.Used(category, now)
    local kind, itemType
    if ITEM_SOUND_CATEGORY_FOOD and category == ITEM_SOUND_CATEGORY_FOOD then kind, itemType = "food", ITEMTYPE_FOOD
    elseif ITEM_SOUND_CATEGORY_DRINK and category == ITEM_SOUND_CATEGORY_DRINK then kind, itemType = "drink", ITEMTYPE_DRINK
    elseif ITEM_SOUND_CATEGORY_POTION and category == ITEM_SOUND_CATEGORY_POTION then kind, itemType = "potion", ITEMTYPE_POTION
    else return end
    local slot = GetCurrentQuickslot()
    local link = slot and HOTBAR_CATEGORY_QUICKSLOT_WHEEL and GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    local actual = link and link ~= "" and GetItemLinkItemType(link)
    if not itemType or actual ~= itemType then link = nil end
    local abilityId
    -- The documented ID may be unavailable on some clients. An item-use ID
    -- identifies an activation, and need not match every resulting buff ID.
    if link and type(GetItemLinkOnUseAbilityId) == "function" then
        local ok, id = pcall(GetItemLinkOnUseAbilityId, link)
        if ok and type(id) == "number" and id > 0 then abilityId = id end
    end
    lastUse = { kind = kind, time = now, name = link and GetItemLinkName(link), abilityId = abilityId }
end
function C.Effect(change, id, name, ending, now)
    if not id or id <= 0 then return end
    if EFFECT_RESULT_FADED and change == EFFECT_RESULT_FADED then observed[id] = nil; return end
    if observed[id] and EFFECT_RESULT_UPDATED and change == EFFECT_RESULT_UPDATED then
        if ending and ending > now then observed[id].expires = ending end
        return
    end
    if not EFFECT_RESULT_GAINED or change ~= EFFECT_RESULT_GAINED or not lastUse
        or now - lastUse.time < 0 or now - lastUse.time > 1.5 then return end
    local exact = lastUse.abilityId == id
    observed[id] = { name = name or tostring(id), kind = lastUse.kind, item = lastUse.name,
        exact = exact, expires = ending and ending > now and ending or now + 10, time = now }
    local count, oldestId, oldest = 0, nil, math.huge
    for key, row in pairs(observed) do
        count = count + 1
        if row.time < oldest then oldestId, oldest = key, row.time end
    end
    if count > 24 then observed[oldestId] = nil end
end
function C.Lines(now)
    local lines = {}
    local lib = LibFoodDrinkBuff or LIB_FOOD_DRINK_BUFF
    if lib and type(lib.GetFoodBuffInfos) == "function" then
        local ok, _, drink, id, name, _, ending = pcall(lib.GetFoodBuffInfos, lib, "player")
        if ok and id and name then
            lines[#lines + 1] = (drink and "Drink" or "Food") .. " · " .. name .. " · ID " .. tostring(id)
                .. (ending and ending > now and string.format(" · %.0fs", ending - now) or "")
        end
    end
    for id, row in pairs(observed) do
        if row.expires <= now then observed[id] = nil
        else
            local origin = row.exact and (row.item or row.kind) or (row.kind .. " use nearby")
            lines[#lines + 1] = string.format("%s · %s · %.0fs · %s", origin, row.name, row.expires - now,
                row.exact and "ability ID matched" or "timing association")
        end
    end
    table.sort(lines)
    if #lines == 0 then lines[1] = "No consumable effects identified. Existing stat bonuses remain in live statistics." end
    return lines
end
