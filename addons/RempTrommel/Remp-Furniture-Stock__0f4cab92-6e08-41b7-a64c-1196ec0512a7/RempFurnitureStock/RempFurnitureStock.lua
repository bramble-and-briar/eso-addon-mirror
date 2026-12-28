-- Remp Furniture Stock 0.3.1 -- gamepad / console test build
-- Read-only: no inventory moves, purchases, crafting or external dependencies.
local NAME, VERSION = "RempFurnitureStock", "0.3.1"
local PREFIX = "[" .. NAME .. "] "
local RFS = { debug = false, enabled = true, context = "none", status = "idle" }
local ROOT, slots
local ICON_PATH = "RempFurnitureStock/textures/"
local ICONS = { "backpack.dds", "bank.dds", "chest.dds", "vault.dds", "characters.dds" }

local function log(message)
    if type(d) == "function" then d(PREFIX .. tostring(message)) end
end

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, e, f = pcall(fn, ...)
    if ok then return a, b, c, e, f end
    return nil
end

local function field(obj, key)
    if type(obj) == "table" or type(obj) == "userdata" then
        local ok, value = pcall(function() return obj[key] end)
        if ok then return value end
    end
end

local function method(obj, key, ...)
    return call(field(obj, key), obj, ...)
end

local function validLink(link)
    return type(link) == "string" and link:find("|H%d+:item:") ~= nil
end

local function furnishing(link)
    if not validLink(link) then return nil end
    local itemType = call(GetItemLinkItemType, link)
    if ITEMTYPE_FURNISHING ~= nil and itemType == ITEMTYPE_FURNISHING then
        return link
    end
    if ITEMTYPE_RECIPE ~= nil and itemType == ITEMTYPE_RECIPE then
        -- Works with an item link rather than the known recipe list; this is
        -- important for plans that have not been learned by the player.
        local result = call(GetItemLinkRecipeResultItemLink, link, LINK_STYLE_DEFAULT)
        if validLink(result) and call(GetItemLinkItemType, result) == ITEMTYPE_FURNISHING then
            return result
        end
    end
end

local function countValue(value)
    if type(value) == "number" and value >= 0 and value == math.floor(value) then
        return value
    end
end

-- Furnishing vault data is only reliably available in the player's own home.
-- Persist only completed, corroborated scans, not zeroes from inaccessible bags.
local vault = { dirty = true }
local saved, snapshot, chestSnapshot
local characters, characterRoster, currentCharacter, characterAttempts
local backpack = { dirty = true }
local backpackReadyAt, rosterAt = 0, nil
local chest = { dirty = true }
local chestReadyAt, chestHome, chestOpen, emptySignature = 0, nil, nil, nil
local homeId, openedVault, playerActive = nil, false, true
local readyAt, emptyObservedAt = 0, nil
local function now()
    return call(GetFrameTimeMilliseconds) or call(GetGameTimeMilliseconds) or 0
end
local function invalidateVault(delay)
    vault = { dirty = true }
    emptyObservedAt = nil
    readyAt = now() + (delay or 800)
end
local function itemId(link)
    local id = call(GetItemLinkItemId, link)
    if type(id) == "number" and id > 0 then return id end
    return tonumber(link:match("|H%d+:item:(%d+):"))
end
local function initCache()
    local account, world = call(GetDisplayName), call(GetWorldName)
    if type(account) ~= "string" or account == "" or type(world) ~= "string" or world == "" then
        return
    end
    if type(RempFurnitureStockSaved) ~= "table" then RempFurnitureStockSaved = {} end
    if type(RempFurnitureStockSaved[account]) ~= "table" then RempFurnitureStockSaved[account] = {} end
    local a = RempFurnitureStockSaved[account]
    if type(a[world]) ~= "table" then a[world] = {} end
    saved = a[world]
    if type(saved.characters) ~= "table" then saved.characters = {} end
    characters = saved.characters
    if type(saved.characterAttempts) ~= "table" then saved.characterAttempts = {} end
    characterAttempts = saved.characterAttempts
    local cc = saved.chests
    if type(cc) == "table" and cc.schema == 1 and cc.complete == true
        and type(cc.counts) == "table" then chestSnapshot = cc end
    local candidate = saved.vault
    if type(candidate) == "table" and candidate.schema == 1 and candidate.complete == true
        and type(candidate.counts) == "table" then
        snapshot = candidate
    end
end
local function ownHouse()
    local id = call(GetCurrentZoneHouseId)
    if playerActive and type(id) == "number" and id > 0
        and call(IsOwnerOfCurrentHouse) == true then return id end
end
local function isVaultOpen(context)
    return context == "bank/vault" and BAG_FURNITURE_VAULT ~= nil
        and call(GetBankingBag) == BAG_FURNITURE_VAULT
end
local function saveVault(data)
    snapshot = { schema = 1, complete = true, counts = data.counts,
        slots = data.steps, timestamp = call(GetTimeStamp) or 0 }
    if saved then saved.vault = snapshot end
    if RFS.debug then log("vault snapshot saved: slots=" .. tostring(data.steps)) end
end
local function refreshVault(context)
    local id = ownHouse()
    local open = id ~= nil and isVaultOpen(context)
    if id ~= homeId or open ~= openedVault then
        homeId, openedVault = id, open
        invalidateVault(2000)
    end
    if not id then return end
    if BAG_FURNITURE_VAULT == nil or type(GetNextFurnitureVaultSlotId) ~= "function"
        or (type(GetSlotStackSize) ~= "function" and type(GetItemInfo) ~= "function") then return end
    local t = now()
    if vault.finished then
        -- Successful snapshots refresh periodically as a safety net for missed
        -- events, failed attempts retry sooner. Never scan outside the home.
        local interval = vault.complete and 30000 or 5000
        if t - vault.finished < interval then return end
        invalidateVault(0)
    end
    if t < readyAt then return end
    if vault.dirty then
        vault = { counts = {}, seen = {}, steps = 0, expected = countValue(call(GetNumBagUsedSlots, BAG_FURNITURE_VAULT)),
            house = id, open = open }
    end
    -- 40 slots per tick; no partial results saved or used as full totals.
    for _ = 1, 40 do
        local ok, slot = pcall(GetNextFurnitureVaultSlotId, vault.last)
        if not ok then vault.failed = true; break end
        if slot == nil then
            local expected = countValue(call(GetNumBagUsedSlots, BAG_FURNITURE_VAULT))
            -- Require equal slot counts at both ends of the iteration.
            -- An empty iterator is trusted only while the actual vault is open.
            if not vault.incomplete and vault.expected ~= nil and expected == vault.expected
                and vault.steps == expected and (expected > 0 or (open and vault.open))
                and ownHouse() == vault.house then
                -- A second empty read after a delay avoids replacing a prior
                -- nonempty snapshot during vault loading.
                if expected == 0 and not emptyObservedAt then
                    emptyObservedAt = t
                    vault = { dirty = true }
                    readyAt = t + 1000
                    return
                end
                emptyObservedAt = nil
                vault.complete = true
                saveVault(vault)
            else
                vault.failed = true
            end
            break
        end
        if type(slot) ~= "number" or slot < 0 or slot ~= math.floor(slot)
            or vault.seen[slot] or vault.steps >= 10000 then vault.failed = true; break end
        vault.seen[slot], vault.last = true, slot
        vault.steps = vault.steps + 1
        local idAt = call(GetItemId, BAG_FURNITURE_VAULT, slot)
        if type(idAt) ~= "number" or idAt <= 0 then
            local l = call(GetItemLink, BAG_FURNITURE_VAULT, slot, LINK_STYLE_DEFAULT)
            idAt = validLink(l) and itemId(l) or nil
        end
        local n = countValue(call(GetSlotStackSize, BAG_FURNITURE_VAULT, slot))
        if n == nil then
            local _, stack = call(GetItemInfo, BAG_FURNITURE_VAULT, slot)
            n = countValue(stack)
        end
        if type(idAt) ~= "number" or idAt <= 0 or not n or n == 0 then
            vault.incomplete = true
        else
            local key = tostring(idAt)
            vault.counts[key] = (vault.counts[key] or 0) + n
        end
    end
    if vault.complete or vault.failed then
        emptyObservedAt = nil
        vault.finished, vault.seen = t, nil
        vault.counts = nil -- snapshot owns the only surviving complete map
    end
end
-- Storage chests have separate bag IDs; do not include the furnishing vault.
local CHEST_NAMES = { "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN" }
local function chestBags()
    local bags = {}
    for _, suffix in ipairs(CHEST_NAMES) do
        local bag = _G["BAG_HOUSE_BANK_" .. suffix]
        if bag ~= nil and bag ~= BAG_FURNITURE_VAULT then bags[#bags + 1] = bag end
    end
    return bags
end
local function isChest(bag)
    for _, b in ipairs(chestBags()) do if b == bag then return true end end
    return false
end
local function invalidateChests(delay)
    chest = { dirty = true }
    chestReadyAt = now() + (delay or 800)
    emptySignature = nil
end
local function chestPlan()
    local list, signature = {}, {}
    local bags = chestBags()
    if #bags == 0 then return nil end
    for _, bag in ipairs(bags) do
        -- Current API uses GetCollectibleForBag; old alias is only a fallback.
        local collectible = call(GetCollectibleForBag, bag)
        if collectible == nil then collectible = call(GetCollectibleForHouseBankBag, bag) end
        if type(collectible) ~= "number" or collectible < 0 then return nil end
        local unlocked = collectible > 0 and call(IsCollectibleUnlocked, collectible)
        if collectible > 0 and unlocked == nil then return nil end
        if unlocked then
            local size = countValue(call(GetBagSize, bag))
            local used = countValue(call(GetNumBagUsedSlots, bag))
            if not size or size == 0 or size > 1000 or not used or used > size then return nil end
            list[#list + 1] = { bag = bag, size = size, used = used }
            signature[#signature + 1] = bag .. ":" .. size .. ":" .. used
        elseif collectible == 0 and (call(GetBagSize, bag) or 0) > 0 then
            -- An unexplained usable bag must not be silently excluded.
            return nil
        end
    end
    return list, table.concat(signature, "/")
end
local function refreshChests(context)
    local id = ownHouse()
    local open = id and context:find("^bank/") and call(GetBankingBag) or nil
    if not isChest(open) then open = nil end
    if id ~= chestHome or open ~= chestOpen then
        chestHome, chestOpen = id, open
        invalidateChests(2000)
    end
    if not id then return end
    local t = now()
    if chest.finished then
        if t - chest.finished < (chest.complete and 30000 or 5000) then return end
        invalidateChests(0)
    end
    if t < chestReadyAt then return end
    if chest.dirty then
        local plan, sig = chestPlan()
        if not plan then chest = { finished = t }; return end
        chest = { plan = plan, signature = sig, index = 1, slot = 0, used = 0,
            counts = {}, steps = 0, house = id, empty = false }
    end
    -- Scan at most 40 physical slots per 200ms. Validate every unlocked bag.
    for _ = 1, 40 do
        local b = chest.plan[chest.index]
        if not b then
            local current, sig = chestPlan()
            if not current or sig ~= chest.signature or ownHouse() ~= chest.house then
                chest = { finished = t }; emptySignature = nil; return
            end
            -- Require a second stable observation of empty bags before saving.
            if chest.empty and emptySignature ~= chest.signature then
                emptySignature = chest.signature
                chest = { dirty = true }; chestReadyAt = t + 1000; return
            end
            chestSnapshot = { schema = 1, complete = true, counts = chest.counts,
                slots = chest.steps, bags = #chest.plan, timestamp = call(GetTimeStamp) or 0 }
            if saved then saved.chests = chestSnapshot end
            chest = { complete = true, finished = t, steps = chestSnapshot.slots }
            emptySignature = nil
            return
        end
        if chest.slot >= b.size then
            if chest.used ~= b.used then chest = { finished = t }; emptySignature = nil; return end
            if b.used == 0 and b.bag ~= open then chest.empty = true end
            chest.index, chest.slot, chest.used = chest.index + 1, 0, 0
        else
            local n = countValue(call(GetSlotStackSize, b.bag, chest.slot))
            local link = call(GetItemLink, b.bag, chest.slot, LINK_STYLE_DEFAULT)
            if validLink(link) then
                if n == nil then local _, stack = call(GetItemInfo, b.bag, chest.slot); n = countValue(stack) end
                local item = itemId(link)
                if not n or n == 0 or not item then chest = { finished = t }; emptySignature = nil; return end
                chest.used = chest.used + 1
                if call(GetItemLinkItemType, link) == ITEMTYPE_FURNISHING then
                    local key = tostring(item)
                    chest.counts[key] = (chest.counts[key] or 0) + n
                end
            elseif n and n > 0 then
                chest = { finished = t }; emptySignature = nil; return
            end
            chest.steps = chest.steps + 1
            chest.slot = chest.slot + 1
        end
    end
end
-- Other-character bags cannot be queried live. Use stable character IDs,
-- verify the current roster, and save only complete current-backpack scans.
local function characterId(value)
    -- The game returns a string; do not convert 64-bit identifiers to doubles.
    if type(value) == "string" and value:match("^%d+$") and value:match("[1-9]") then
        return value
    end
end
local function invalidateBackpack(delay)
    backpack = { dirty = true }
    backpackReadyAt = now() + (delay or 300)
end
local function refreshRoster(id)
    characterRoster, rosterAt = nil, now()
    local n = countValue(call(GetNumCharacters))
    if not id or not n or n < 1 or n > 100 or type(GetCharacterInfo) ~= "function" then return end
    local roster = {}
    for i = 1, n do
        -- In-game API returns id in position 7; pregame/legacy may use 8.
        local ok, name, _, _, _, _, _, seventh, eighth = pcall(GetCharacterInfo, i)
        local key = ok and (characterId(seventh) or characterId(eighth))
        if not key or roster[key] or type(name) ~= "string" or name == "" then return end
        roster[key] = call(zo_strformat, "<<1>>", name) or name
    end
    if not roster[id] or countValue(call(GetNumCharacters)) ~= n then return end
    characterRoster = roster
end
local function recordAttempt(id, status)
    if characterAttempts and id then characterAttempts[id] = status end
end
local function failBackpack(t, reason)
    recordAttempt(currentCharacter, reason)
    backpack = { finished = t, reason = reason }
end
local function validCharacterSnapshot(snap)
    return type(snap) == "table" and snap.schema == 1 and snap.complete == true
        and (type(snap.counts) == "table" or snap.empty == true)
end
local function backpackSlot(slot)
    -- The physical slot type is sufficient for all non-furnishing items.
    -- Some non-furniture entries can have unusual/empty item links or stack data;
    -- they must not abort a whole backpack scan.
    local kind = call(GetItemType, BAG_BACKPACK, slot)
    local none = ITEMTYPE_NONE or 0
    if type(kind) == "number" and kind ~= none and kind ~= ITEMTYPE_FURNISHING then
        return true, true
    end
    local n = countValue(call(GetSlotStackSize, BAG_BACKPACK, slot))
    if kind == none and (n == nil or n == 0) then return true, false end
    local link
    if kind ~= ITEMTYPE_FURNISHING then
        link = call(GetItemLink, BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
        if link == "" and (n == nil or n == 0) and kind == nil then return true, false end
        if not validLink(link) then return false, "slot link/type unavailable" end
        kind = call(GetItemLinkItemType, link)
        if type(kind) ~= "number" or kind == none then return false, "slot type unavailable" end
        if kind ~= ITEMTYPE_FURNISHING then return true, true end
    end
    -- Read a furnishing's ID and positive amount from its physical bag slot.
    if n == nil then
        local _, stack = call(GetItemInfo, BAG_BACKPACK, slot)
        n = countValue(stack)
    end
    if not n or n == 0 then return false, "furniture stack unavailable" end
    local id
    -- In legacy fallback mode use the link itself (consistent item identity).
    if validLink(link) then id = itemId(link)
    else
        id = call(GetItemId, BAG_BACKPACK, slot)
        if type(id) ~= "number" or id <= 0 then
            link = call(GetItemLink, BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
            id = validLink(link) and itemId(link) or nil
        end
    end
    if type(id) ~= "number" or id <= 0 then return false, "furniture ID unavailable" end
    return true, true, tostring(id), n
end
local function refreshBackpack()
    if not playerActive or not characters or BAG_BACKPACK == nil then return end
    local id, t = characterId(call(GetCurrentCharacterId)), now()
    if id ~= currentCharacter then
        currentCharacter = id
        characterRoster, rosterAt = nil, nil
        invalidateBackpack(1500)
    end
    if not id then return end
    if not rosterAt or t - rosterAt >= (characterRoster and 60000 or 5000) then refreshRoster(id) end
    if backpack.finished then
        if t - backpack.finished < (backpack.complete and 60000 or 5000) then return end
        invalidateBackpack(0)
    end
    if t < backpackReadyAt then return end
    if backpack.dirty then
        local size = countValue(call(GetBagSize, BAG_BACKPACK))
        local used = countValue(call(GetNumBagUsedSlots, BAG_BACKPACK))
        if not size or size == 0 or size > 1000 or not used or used > size or ITEMTYPE_FURNISHING == nil then
            failBackpack(t, "bag unavailable: size=" .. tostring(size) .. " used=" .. tostring(used)); return
        end
        backpack = { id = id, size = size, expected = used, slot = 0, used = 0, counts = {}, liveSlots = {} }
        recordAttempt(id, "started size=" .. size .. " used=" .. used)
    end
    -- 20 physical slots/tick even if home scans are pending. Native item type
    -- avoids unnecessary link calls for empty slots and non-furniture items.
    for _ = 1, 20 do
        if backpack.slot >= backpack.size then
            if backpack.used ~= backpack.expected or countValue(call(GetNumBagUsedSlots, BAG_BACKPACK)) ~= backpack.expected
                or countValue(call(GetBagSize, BAG_BACKPACK)) ~= backpack.size
                or characterId(call(GetCurrentCharacterId)) ~= id then
                failBackpack(t, "bag changed: seen=" .. backpack.used .. " expected=" .. backpack.expected .. " current=" .. tostring(call(GetNumBagUsedSlots, BAG_BACKPACK))); return
            end
            -- An empty loaded bag is allowed; require another independent read.
            if backpack.expected == 0 and not backpack.emptyConfirmed then
                backpack.emptyConfirmed = true
                backpack.slot, backpack.used = 0, 0
                backpackReadyAt = t + 600
                return
            end
            characters[id] = { schema = 1, complete = true, counts = backpack.counts,
                empty = next(backpack.counts) == nil, timestamp = call(GetTimeStamp) or 0 }
            recordAttempt(id, "ok used=" .. backpack.used .. (characters[id].empty and " furniture=0" or " furniture=present"))
            backpack.complete, backpack.finished = true, t
            return
        end
        local ok, occupied, key, n = backpackSlot(backpack.slot)
        if not ok then failBackpack(t, "slot " .. backpack.slot .. ": " .. tostring(occupied)); return end
        if occupied then backpack.used = backpack.used + 1 end
        if key then
            backpack.counts[key] = (backpack.counts[key] or 0) + n
            backpack.liveSlots[backpack.slot] = { key = key, n = n }
        end
        backpack.slot = backpack.slot + 1
    end
end
local function backpackChanged(slot)
    -- Once a full baseline exists, update just the changed slot immediately,
    -- so a quick character switch does not normally lose a furniture move.
    if not playerActive or not characters then return end
    local id = characterId(call(GetCurrentCharacterId))
    if not id or id ~= currentCharacter or not backpack.complete
        or backpack.id ~= id or characters[id] == nil
        or countValue(slot) == nil or slot >= backpack.size
        or countValue(call(GetBagSize, BAG_BACKPACK)) ~= backpack.size then
        invalidateBackpack(300); return
    end
    local ok, _, key, n = backpackSlot(slot)
    if not ok then invalidateBackpack(300); return end
    local old = backpack.liveSlots[slot]
    if old and old.key == key and old.n == n then return end
    if not old and not key then return end
    local counts = backpack.counts
    if old then
        local remaining = (counts[old.key] or 0) - old.n
        if remaining < 0 then invalidateBackpack(300); return end
        counts[old.key] = remaining > 0 and remaining or nil
    end
    if key then
        counts[key] = (counts[key] or 0) + n
        backpack.liveSlots[slot] = { key = key, n = n }
    else backpack.liveSlots[slot] = nil end
    characters[id].empty = next(counts) == nil
    characters[id].timestamp = call(GetTimeStamp) or 0
end
local function otherCharacterCount(id)
    local total, known, expected = 0, 0, 0
    if not playerActive or not characters or not currentCharacter or not characterRoster or not id then
        return nil, false, 0, nil
    end
    for key in pairs(characterRoster) do
        if key ~= currentCharacter then
            expected = expected + 1
            local snap = characters[key]
            if validCharacterSnapshot(snap) then
                local value = countValue((type(snap.counts) == "table" and snap.counts[tostring(id)]) or 0)
                if value ~= nil then total, known = total + value, known + 1 end
            end
        end
    end
    if known < expected and total == 0 then return nil, false, known, expected end
    return total, known < expected, known, expected
end

local function characterCoverage()
    if not characters or not characterRoster or not currentCharacter then return nil, nil end
    local known, expected = 0, 0
    for key in pairs(characterRoster) do
        if key ~= currentCharacter then
            expected = expected + 1
            if validCharacterSnapshot(characters[key]) then known = known + 1 end
        end
    end
    return known, expected
end
local function characterReport()
    local known, expected = characterCoverage()
    log("characters registered=" .. tostring(known) .. "/" .. tostring(expected)
        .. " current snapshot=" .. tostring(backpack.complete) .. " roster=" .. tostring(characterRoster ~= nil))
    if not characterRoster or not characters then return end
    local keys = {}
    for key in pairs(characterRoster) do keys[#keys + 1] = key end
    table.sort(keys, function(a,b) return characterRoster[a] < characterRoster[b] end)
    for _, key in ipairs(keys) do
        local snap = characters[key]
        local status = validCharacterSnapshot(snap) and "saved" or "missing"
        if status == "saved" and (snap.empty == true or (type(snap.counts) == "table" and next(snap.counts) == nil)) then status = "saved, furniture=0" end
        log(characterRoster[key] .. (key == currentCharacter and " (current)" or "") .. ": " .. status
            .. " / " .. tostring(characterAttempts and characterAttempts[key] or "no attempt"))
    end
end

local function savedCount(id)
    if not id or not snapshot then return nil end
    local n = snapshot.counts[tostring(id)]
    if n == nil then return 0 end  -- completed snapshot proves absence at scan time
    return countValue(n)
end
local function counts(link)
    local options = {
        INVENTORY_COUNT_BAG_OPTION_BACKPACK,
        INVENTORY_COUNT_BAG_OPTION_BANK,
        INVENTORY_COUNT_BAG_OPTION_HOUSE_BANKS,
        INVENTORY_COUNT_BAG_OPTION_FURNITURE,
    }
    local result, sources = {}, {}
    local a, b, _, h, v = call(GetItemLinkStacks, link)
    local legacy = { countValue(a), countValue(b), countValue(h), countValue(v) }
    for i = 1, 4 do
        if options[i] ~= nil then
            result[i] = countValue(call(GetItemLinkInventoryCount, link, options[i]))
        end
        sources[i] = result[i] ~= nil and "native" or "?"
        if result[i] == nil and legacy[i] ~= nil then
            result[i], sources[i] = legacy[i], "stacks"
        end
    end
    local nativeChest = result[3]
    if (result[3] or 0) == 0 and (legacy[3] or 0) > 0 then
        result[3], sources[3] = legacy[3], "stacks"
    end
    local nativeVault = result[4]
    if (result[4] or 0) == 0 and (legacy[4] or 0) > 0 then
        result[4], sources[4] = legacy[4], "stacks"
    end
    local id = itemId(link)
    -- Only use a canonical link for a verified furnishing with matching ID.
    if (result[4] or 0) == 0 and id and options[4] ~= nil then
        local canonical = "|H0:item:" .. id .. string.rep(":0", 20) .. "|h|h"
        if ITEMTYPE_FURNISHING ~= nil and call(GetItemLinkItemType, canonical) == ITEMTYPE_FURNISHING
            and itemId(canonical) == id then
            local n = countValue(call(GetItemLinkInventoryCount, canonical, options[4]))
            if n and n > 0 then result[4], sources[4] = n, "canonical" end
        end
    end
    -- Prefer a live positive query, as in 0.2.1. When direct APIs return
    -- zero, a completed local scan or saved snapshot resolves the ambiguity.
    if (result[4] or 0) == 0 then
        local n = savedCount(id)
        if homeId and vault.complete and n ~= nil then
            result[4], sources[4] = n, "item-id-scan"
        elseif not homeId and n ~= nil then
            result[4], sources[4] = n, "saved-vault"
        else
            result[4], sources[4] = nil, "vault-unknown"
        end
    end
    if (result[3] or 0) == 0 then
        local n = id and chestSnapshot and countValue(chestSnapshot.counts[tostring(id)] or 0)
        if chestHome and chest.complete and n ~= nil then
            result[3], sources[3] = n, "chest-scan"
        elseif not chestHome and n ~= nil then
            result[3], sources[3] = n, "saved-chests"
        else
            result[3], sources[3] = nil, "chest-unknown"
        end
    end
    local partial, known, expected
    result[5], partial, known, expected = otherCharacterCount(id)
    RFS.otherPartial, RFS.otherKnown, RFS.otherExpected = partial, known, expected
    sources[5] = result[5] == nil and "characters-unknown" or (partial and "characters-partial" or "saved-characters")
    RFS.chestCached = sources[3] == "saved-chests"
    RFS.vaultCached = sources[4] == "saved-vault"
    return result, table.concat(sources, "/") .. " (vault native=" .. tostring(nativeVault) ..
        ", legacy=" .. tostring(legacy[4]) .. ", chest native=" .. tostring(nativeChest) .. ")"
end

local function hide()
    if ROOT then ROOT:SetHidden(true) end
    RFS.renderKey = nil
end

local ICON_SIZE, ICON_GAP, GROUP_GAP = 30, 5, 18
local function makeOverlay()
    ROOT = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Overlay")
    ROOT:SetDimensions(1, 42)
    ROOT:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -76, 42)
    ROOT:SetMouseEnabled(false)
    ROOT:SetMovable(false)
    ROOT:SetDrawTier(DT_HIGH)
    ROOT:SetHidden(true)
    slots = {}
    for i = 1, 5 do
        local icon = WINDOW_MANAGER:CreateControl(NAME .. "Icon" .. i, ROOT, CT_TEXTURE)
        icon:SetDimensions(ICON_SIZE, ICON_SIZE)
        icon:SetTexture(ICON_PATH .. ICONS[i])
        icon:SetColor(0.90, 0.87, 0.78, 1)
        icon:SetMouseEnabled(false)
        icon:SetHidden(true)
        local label = WINDOW_MANAGER:CreateControl(NAME .. "Count" .. i, ROOT, CT_LABEL)
        label:SetFont("ZoFontGamepad27")
        label:SetColor(1, 1, 1, 1)
        label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetMouseEnabled(false)
        label:SetHidden(true)
        slots[i] = { icon = icon, label = label }
    end
end

local function countString(data)
    local result = {}
    for i = 1, 5 do
        result[i] = data[i] == nil and "?" or tostring(data[i])
    end
    return table.concat(result, "/")
end

local function render(data)
    local key = countString(data) .. ":" .. tostring(RFS.vaultCached) .. ":" .. tostring(RFS.chestCached) .. ":" .. tostring(homeId ~= nil) .. ":" .. tostring(RFS.otherPartial)
    if RFS.renderKey == key then return end
    local offset, groups = 0, 0
    -- All positions refer to the same fixed right edge. Do not anchor
    -- one icon to another label or rely on inline texture rendering.
    for _, i in ipairs({ 4, 3, 2, 5, 1 }) do
        local slot, n = slots[i], data[i]
        local unknown = n == nil and (i == 5 or (i >= 3 and not homeId))
        local visible = unknown or (n ~= nil and n > 0)
        slot.icon:SetHidden(not visible)
        slot.label:SetHidden(not visible)
        if visible then
            local value = unknown and "未取得" or (tostring(n) .. (i == 5 and RFS.otherPartial and "+" or ""))
            if unknown then slot.label:SetColor(0.72, 0.72, 0.72, 1)
            elseif i == 5 or (i == 4 and RFS.vaultCached) or (i == 3 and RFS.chestCached) then
                slot.label:SetColor(1, 0.85, 0.30, 1)
            else slot.label:SetColor(1, 1, 1, 1) end
            slot.label:ClearAnchors()
            slot.icon:ClearAnchors()
            -- Measure unconstrained text rather than reusing the previous
            -- count width (which might have been only one digit).
            slot.label:SetDimensions(math.max(512, #value * 27), 42)
            slot.label:SetText(value)
            local measured = slot.label:GetTextWidth()
            local width = math.max(24, (unknown and 3 or #value) * 18 + 4,
                type(measured) == "number" and math.ceil(measured) + 4 or 0)
            if groups > 0 then offset = offset + GROUP_GAP end
            slot.label:SetDimensions(width, 42)
            slot.label:SetAnchor(RIGHT, ROOT, RIGHT, -offset, 0)
            slot.icon:SetAnchor(RIGHT, ROOT, RIGHT, -(offset + width + ICON_GAP), 0)
            offset = offset + width + ICON_GAP + ICON_SIZE
            groups = groups + 1
        end
    end
    ROOT:SetDimensions(math.max(1, offset), 42)
    ROOT:SetHidden(groups == 0)
    RFS.renderKey = key
end

local function shown(obj)
    local result = method(obj, "IsShowing")
    return result == true
end

local function sceneInfo()
    local scene = method(SCENE_MANAGER, "GetCurrentScene")
    local name = method(scene, "GetName") or field(scene, "name") or ""
    if type(name) ~= "string" then name = "" end
    return scene, name:lower()
end

local function target(list)
    return method(list, "GetTargetData") or method(list, "GetSelectedData")
end

local function sourceData(data)
    return method(data, "GetDataSource") or field(data, "dataSource") or data
end

local function indexOf(data)
    if data == nil then return nil end
    local idx = field(data, "slotIndex") or field(sourceData(data), "slotIndex")
    if type(idx) ~= "number" then
        idx = call(ZO_Inventory_GetSlotIndex, data)
    end
    if type(idx) == "number" and idx >= 1 and idx == math.floor(idx) then return idx end
end

-- Entry data can be a wrapper around a shared inventory slot.
local function entryField(data, key)
    local value = field(data, key)
    if value ~= nil then return value end
    local source = sourceData(data)
    value = field(source, key)
    if value ~= nil then return value end
    return field(field(field(data, "dataEntry"), "data"), key)
end

local function bagLink(data)
    if not data then return nil end
    local bag = entryField(data, "bagId") or method(data, "GetBagId") or call(ZO_Inventory_GetBagId, data)
    local slot = entryField(data, "slotIndex") or method(data, "GetSlotIndex") or call(ZO_Inventory_GetSlotIndex, data)
    if type(bag) == "number" and type(slot) == "number" and slot >= 0 then
        local link = call(GetItemLink, bag, slot, LINK_STYLE_DEFAULT)
        if validLink(link) then return link end
    end
    local link = entryField(data, "itemLink") or method(data, "GetItemLink", LINK_STYLE_DEFAULT)
    if validLink(link) then return link end
end

local function ownerTarget(owner)
    local list = method(owner, "GetCurrentList") or method(owner, "GetActiveList")
        or field(owner, "currentList") or field(owner, "itemList") or field(owner, "list")
    if type(field(owner, "GetTargetData")) == "function" then
        return method(owner, "GetTargetData")
    end
    if list then return target(list) end
    return target(owner)
end

local function craftLink()
    local owner = GAMEPAD_PROVISIONER or PROVISIONER_GAMEPAD
    local data = target(field(owner, "recipeList"))
    if not data then return nil, "no recipe target" end
    local source = sourceData(data)
    local li = field(data, "recipeListIndex") or field(source, "recipeListIndex") or field(source, "listIndex")
    local ri = field(data, "recipeIndex") or field(source, "recipeIndex")
    if type(li) == "number" and type(ri) == "number" then
        local link = call(GetRecipeResultItemLink, li, ri, LINK_STYLE_DEFAULT)
        if validLink(link) then return link, "recipe indices" end
    end
    local link = field(data, "resultItemLink") or field(source, "resultItemLink")
    if validLink(link) then return link, "recipe result link" end
    return nil, "recipe result unresolved"
end

-- Read the active gamepad store component instead of hooking a tooltip or
-- overwriting a selection callback. The standard manager sets activeComponent
-- and its current list together when changing store mode.
local function storeLink()
    local manager = STORE_WINDOW_GAMEPAD
    local component = field(manager, "activeComponent")
    local list = field(component, "list") or method(manager, "GetCurrentList")
    local mode = method(manager, "GetCurrentMode") or method(component, "GetStoreMode")
        or field(component, "mode") or field(component, "storeMode") or field(list, "storeMode")
    if mode ~= nil and mode ~= ZO_MODE_STORE_BUY then
        return bagLink(target(list)), "sell/buyback slot"
    end
    if mode == nil then
        local link = bagLink(target(list))
        if validLink(link) then return link, "store inventory slot" end
        return nil, "store mode unresolved"
    end
    if not list then return nil, "buy list unresolved" end
    local data = target(list)
    local entryType = field(data, "entryType") or field(sourceData(data), "entryType")
    if entryType ~= nil and STORE_ENTRY_TYPE_ITEM ~= nil and entryType ~= STORE_ENTRY_TYPE_ITEM then
        return nil, "not item entry"
    end
    local ix = indexOf(data)
    if ix then return call(GetStoreItemLink, ix, LINK_STYLE_DEFAULT), "store slot " .. ix end
    return nil, "no store slot"
end

local function guildLink(preview)
    local owner = GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS
    local data
    if preview then
        -- Native preview callback updates this field as L2/R2 changes listing.
        data = field(owner, "previewItemData")
    else
        local list = field(owner, "list") or field(owner, "itemList")
        data = method(owner, "GetSelectedData") or method(owner, "GetSelectedItemData")
            or ownerTarget(owner) or call(ZO_ScrollList_GetSelectedData, list)
    end
    local direct = entryField(data, "itemLink")
    if validLink(direct) then return direct, "guild result link" end
    local ix = indexOf(data) or entryField(data, "searchResultIndex")
    if type(ix) == "number" and ix >= 1 then
        return call(GetTradingHouseSearchResultItemLink, ix, LINK_STYLE_DEFAULT), "guild slot " .. ix
    end
    return nil, "no guild slot"
end

local function isVisible(owner)
    return method(owner, "IsActive") == true or shown(method(owner, "GetFragment"))
        or shown(field(owner, "fragment"))
end

local function housingLink()
    local manager = GAMEPAD_HOUSING_FURNITURE_BROWSER or HOUSING_FURNITURE_GAMEPAD or GAMEPAD_HOUSING_FURNITURE
    local owner = field(manager, "currentPanel") or field(manager, "currentListObject") or field(manager, "activeList")
        or field(manager, "currentList") or manager
    local placement = GAMEPAD_HOUSING_FURNITURE_PLACEMENT or HOUSING_FURNITURE_PLACEMENT_GAMEPAD
    local retrieval = GAMEPAD_HOUSING_FURNITURE_RETRIEVAL or HOUSING_FURNITURE_RETRIEVAL_GAMEPAD
    if isVisible(placement) then owner = placement
    elseif isVisible(retrieval) then owner = retrieval end
    local list = field(owner, "furnitureList")
    local data = target(field(list, "list")) or ownerTarget(list) or ownerTarget(owner)
    local object = entryField(data, "furnitureObject") or data
    local link = bagLink(object) or bagLink(data)
        or method(object, "GetItemLink", LINK_STYLE_DEFAULT)
        or method(object, "GetLink", LINK_STYLE_DEFAULT)
    if validLink(link) then return link, "housing furniture entry" end
    local id = method(object, "GetItemId") or field(object, "itemId")
    if type(id) == "number" and id > 0 then
        local canonical = "|H0:item:" .. id .. string.rep(":0", 20) .. "|h|h"
        if ITEMTYPE_FURNISHING ~= nil and call(GetItemLinkItemType, canonical) == ITEMTYPE_FURNISHING then
            return canonical, "housing item id"
        end
    end
    local placedId = method(object, "GetFurnitureId") or field(object, "furnitureId")
    if placedId ~= nil and owner == field(manager, "retrievalPanel") then
        local placedLink = call(GetPlacedFurnitureLink, placedId, LINK_STYLE_DEFAULT)
        if validLink(placedLink) then return placedLink, "housing retrieval item" end
    end
    return nil, "housing entry unresolved"
end

local function bankLink(owner)
    local data = ownerTarget(owner)
    return bagLink(data), data and "bank target" or "bank target unavailable"
end

local function inventoryLink()
    local owner = GAMEPAD_INVENTORY
    local active = method(owner, "GetActiveItemList")
    local current = method(owner, "GetCurrentList")
    local category = method(owner, "GetActiveCategoryList") or field(owner, "categoryList")
    if current and current == category then return nil, "inventory category" end
    if active then
        local isActive = method(active, "IsActive")
        local parametric = method(active, "GetParametricList") or field(active, "list")
        if isActive == false or method(parametric, "IsActive") == false then
            return nil, "inventory item list inactive"
        end
        if current and current ~= active and current ~= parametric and isActive ~= true
            and method(parametric, "IsActive") ~= true then
            return nil, "inventory list mismatch"
        end
        local data = target(active) or target(parametric)
        return bagLink(data), "inventory active item list"
    end
    -- Older gamepad UI: use current list only, never a hidden item-list field.
    local data = target(current) or (not current and ownerTarget(owner))
    return bagLink(data), "inventory current list"
end

local function selectedLink()
    local scene, name = sceneInfo()
    RFS.scene = name
    if type(IsInGamepadPreferredMode) == "function" and not IsInGamepadPreferredMode() then
        return "none", nil, "not gamepad"
    end
    if (TRADING_HOUSE_PREVIEW_GAMEPAD_SCENE ~= nil and scene == TRADING_HOUSE_PREVIEW_GAMEPAD_SCENE)
        or (name:find("trading", 1, true) and name:find("preview", 1, true)) then
        local link, why = guildLink(true)
        return "guild-preview", link, why
    end
    if name:find("trading", 1, true) and name:find("house", 1, true) then
        local owner = GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS
        local active = field(TRADING_HOUSE_GAMEPAD, "currentListObject")
        local seller = GAMEPAD_TRADING_HOUSE_SELL or GAMEPAD_TRADING_HOUSE_SELLING or GAMEPAD_TRADING_HOUSE_LISTINGS
        local mode = method(active, "GetTradingHouseMode")
        if active and active ~= owner and (active == seller or isVisible(seller)
            or (ZO_TRADING_HOUSE_MODE_SELL ~= nil and mode == ZO_TRADING_HOUSE_MODE_SELL)) then
            return "guild-sell", bagLink(ownerTarget(active)), "guild sell target"
        end
        if (active ~= nil and active == owner) or name:find("result", 1, true) or (active == nil and isVisible(owner)) or method(owner, "IsActive") == true then
            local link, why = guildLink(false)
            return "guild", link, why
        end
        if active and active ~= owner and name:find("sell", 1, true) then
            return "guild-sell", bagLink(ownerTarget(active)), "guild sell target"
        end
        return "guild", nil, "results not active"
    end
    if (GAMEPAD_BANKING_SCENE ~= nil and scene == GAMEPAD_BANKING_SCENE)
        or (name:find("bank", 1, true) and name:find("gamepad", 1, true))
        or name:find("furniture_vault", 1, true) then
        local guild = name:find("guild", 1, true) ~= nil
        local owner
        if guild then owner = GAMEPAD_GUILD_BANK or GAMEPAD_GUILD_BANKING or GUILD_BANK_GAMEPAD
        else owner = GAMEPAD_BANKING end
        local link, why = bankLink(owner)
        return guild and "guild-bank" or "bank/vault", link, why
    end
    if name:find("housing", 1, true) and name:find("furniture", 1, true) then
        local link, why = housingLink()
        return "housing", link, why
    end
    if name == "gamepad_inventory_root" or name == "gamepad_inventory" or name == "gamepadinventory"
        or (GAMEPAD_INVENTORY_ROOT_SCENE ~= nil and scene == GAMEPAD_INVENTORY_ROOT_SCENE)
        or (GAMEPAD_INVENTORY_SCENE ~= nil and scene == GAMEPAD_INVENTORY_SCENE) then
        local link, why = inventoryLink()
        return "inventory", link, why
    end
    if name == "gamepad_store" then
        local link, why = storeLink()
        return (method(ITEM_PREVIEW_GAMEPAD, "IsInteractionCameraPreviewEnabled") and "npc-preview" or "npc"), link, why
    end
    if name:find("provisioner", 1, true) and not name:find("fillet", 1, true) then
        local owner = GAMEPAD_PROVISIONER or PROVISIONER_GAMEPAD
        if PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING ~= nil
            and field(owner, "filterType") ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then
            return "craft", nil, "not furnishing filter"
        end
        local link, why = craftLink()
        return (method(ITEM_PREVIEW_GAMEPAD, "IsInteractionCameraPreviewEnabled") and "craft-preview" or "craft"), link, why
    end
    if call(IsInHousingEditorPlacementMode) == true then
        local id = call(HousingEditorGetTargetInfo)
        if id ~= nil then
            local link = call(GetPlacedFurnitureLink, id, LINK_STYLE_DEFAULT)
            if validLink(link) then return "housing-target", link, "editor target" end
        end
    end
    return "none", nil, "outside supported screen"
end

local lastKey
local function update()
    local context, raw, why = selectedLink()
    refreshVault(context)
    refreshChests(context)
    refreshBackpack()
    if not RFS.enabled then hide(); return end
    RFS.context, RFS.status = context, why
    local link = furnishing(raw)
    RFS.link = link
    if not link then
        RFS.stock, RFS.api = nil, nil
        hide()
        local key = context .. ":" .. why .. ":" .. tostring(raw)
        if RFS.debug and key ~= lastKey then log(tostring(RFS.scene) .. " / " .. context .. " / " .. why .. " / no furnishing") end
        lastKey = key
        return
    end
    local data, api = counts(link)
    RFS.stock, RFS.api = data, api
    render(data)
    local key = context .. ":" .. link .. ":" .. countString(data) .. ":" .. api
    if RFS.debug and key ~= lastKey then log(tostring(RFS.scene) .. " / " .. context .. " / " .. tostring(call(GetItemLinkName, link)) .. " / " .. countString(data) .. " / " .. api) end
    lastKey = key
end

local lastError
local function safeUpdate()
    local ok, err = pcall(update)
    if not ok then
        hide()
        RFS.status = "error"
        if err ~= lastError then
            lastError = err
            log("update error: " .. tostring(err))
        end
    end
end

-- Optional diagnostic: inspect visible vanilla tooltip controls for texture
-- references; never change them. Bounded and only executed by command.
local function inspectIcons()
    local visited, paths, remaining = {}, {}, 160
    local function record(path)
        if type(path) ~= "string" then return end
        local lower = path:lower()
        if lower:find("esoui/art/", 1, true) and
            (lower:find("inventory", 1, true) or lower:find("bank", 1, true)
             or lower:find("housing", 1, true) or lower:find("vault", 1, true)
             or lower:find("bag", 1, true)) then paths[path] = true end
    end
    local function visit(control)
        if not control or visited[control] or remaining <= 0 then return end
        if method(control, "IsHidden") == true then return end
        visited[control] = true
        remaining = remaining - 1
        record(method(control, "GetTextureFileName"))
        local str = method(control, "GetText")
        if type(str) == "string" then
            for path in str:gmatch("|t[%d]+:[%d]+:([^|]+)|t") do record(path) end
        end
        local n = method(control, "GetNumChildren")
        if type(n) == "number" then
            for i = 1, math.min(n, remaining) do visit(method(control, "GetChild", i)) end
        end
    end
    if GAMEPAD_LEFT_TOOLTIP ~= nil then visit(method(GAMEPAD_TOOLTIPS, "GetTooltip", GAMEPAD_LEFT_TOOLTIP)) end
    if GAMEPAD_RIGHT_TOOLTIP ~= nil then visit(method(GAMEPAD_TOOLTIPS, "GetTooltip", GAMEPAD_RIGHT_TOOLTIP)) end
    if GAMEPAD_QUAD_2_3_TOOLTIP ~= nil then visit(method(GAMEPAD_TOOLTIPS, "GetTooltip", GAMEPAD_QUAD_2_3_TOOLTIP)) end
    local ordered = {}
    for path in pairs(paths) do ordered[#ordered + 1] = path end
    table.sort(ordered)
    log("native icon candidates=" .. tostring(#ordered))
    for i = 1, math.min(#ordered, 12) do log(ordered[i]) end
end

local function command(args)
    args = (args or ""):lower()
    if args == "chars" then
        safeUpdate()
        characterReport()
    elseif args == "scan" then
        invalidateBackpack(0)
        safeUpdate()
        log("current backpack scan requested; /rfs chars to check")
    elseif args == "icons" then
        inspectIcons()
    elseif args == "debug" then
        RFS.debug = not RFS.debug
        lastKey = nil
        log("debug=" .. tostring(RFS.debug))
    elseif args == "off" then
        RFS.enabled = false
        hide()
        log("display disabled")
    elseif args == "on" then
        RFS.enabled = true
        log("display enabled")
    else
        safeUpdate()
        log("v" .. VERSION .. " scene=" .. tostring(RFS.scene) .. " context=" .. RFS.context .. " / " .. RFS.status)
        log("stock=" .. (RFS.stock and countString(RFS.stock) or "n/a") .. " / api=" .. tostring(RFS.api))
        if RFS.link then log("item=" .. tostring(call(GetItemLinkName, RFS.link))) end
        log("guildActive=" .. tostring(field(TRADING_HOUSE_GAMEPAD, "currentListObject") == GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS and GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS ~= nil)
            .. " / vault scan=" .. tostring(vault.steps or 0))
        log("vault home=" .. tostring(homeId) .. " open=" .. tostring(openedVault)
            .. " expected=" .. tostring(vault.expected) .. " complete=" .. tostring(vault.complete)
            .. " snapshot=" .. tostring(snapshot and snapshot.slots)
            .. " timestamp=" .. tostring(snapshot and snapshot.timestamp)
            .. " persistent=" .. tostring(saved ~= nil))
        log("chests home=" .. tostring(chestHome) .. " complete=" .. tostring(chest.complete)
            .. " snapshot bags=" .. tostring(chestSnapshot and chestSnapshot.bags)
            .. " slots=" .. tostring(chestSnapshot and chestSnapshot.slots)
            .. " timestamp=" .. tostring(chestSnapshot and chestSnapshot.timestamp))
        local known, expected = characterCoverage()
        log("characters registered=" .. tostring(known) .. "/" .. tostring(expected)
            .. " current snapshot=" .. tostring(backpack.complete) .. " roster=" .. tostring(characterRoster ~= nil))
        log("/rfs chars | /rfs scan | /rfs debug | /rfs icons | /rfs on | /rfs off")
    end
end

local function initialize(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    local ok, err = pcall(makeOverlay)
    if not ok then log("initialization error: " .. tostring(err)); return end
    initCache()
    SLASH_COMMANDS["/rfs"] = command
    if EVENT_PLAYER_ACTIVATED ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "PlayerActive", EVENT_PLAYER_ACTIVATED, function()
            playerActive = true; homeId = nil; chestHome = nil; invalidateVault(2000); invalidateChests(2000)
            currentCharacter, characterRoster, rosterAt = nil, nil, nil; invalidateBackpack(1500)
        end)
    end
    if EVENT_PLAYER_DEACTIVATED ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "PlayerInactive", EVENT_PLAYER_DEACTIVATED, function()
            if currentCharacter and backpack.id == currentCharacter and not backpack.complete and not backpack.finished then
                recordAttempt(currentCharacter, "interrupted slot=" .. tostring(backpack.slot) .. "/" .. tostring(backpack.size))
            end
            playerActive = false; homeId = nil; chestHome = nil; invalidateVault(2000); invalidateChests(2000)
            currentCharacter, characterRoster, rosterAt = nil, nil, nil; invalidateBackpack(1500)
        end)
    end
    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "VaultSlot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            function(_, bag, slot) if bag == BAG_BACKPACK then backpackChanged(slot) end; if ownHouse() and (bag == BAG_FURNITURE_VAULT or bag == BAG_BACKPACK
                or bag == BAG_BANK or bag == BAG_SUBSCRIBER_BANK) then invalidateVault(800) end
                if ownHouse() and (isChest(bag) or bag == BAG_BACKPACK) then invalidateChests(800) end end)
    end
    if EVENT_INVENTORY_FULL_UPDATE ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "VaultFull", EVENT_INVENTORY_FULL_UPDATE,
            function() invalidateBackpack(300); if ownHouse() then invalidateVault(800); invalidateChests(800) end end)
    end
    -- At most 5 selection checks/sec. Vault fallback is chunked and cached.
    EVENT_MANAGER:RegisterForUpdate(NAME, 200, safeUpdate)
    log("v" .. VERSION .. " loaded (test)")
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, initialize)
