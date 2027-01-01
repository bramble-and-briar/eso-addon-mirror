-- Remp Furniture Stock 1.0.0 -- gamepad / console release
-- Read-only: no inventory moves, purchases, crafting or external dependencies.
local NAME, VERSION = "RempFurnitureStock", "1.0.0"
local PREFIX = "[" .. NAME .. "] "
local RFS = { debug = false, enabled = true, context = "none", status = "idle" }
local ROOT, slots
local DEFAULT_LAYOUT = {size=100, side="right", x=100, y=10}
local layout = {size=100, side="right", x=100, y=10}
local previewSelected, previewScene, previewShown = false, nil, false
local settingsPanel, settingsLib, settingsAttempted
local positionSettings, repeatState = {}, nil
local repeatTimer, writingSlider = false, false
local rowWidth = 1
local craftClosed, craftReadyAt = false, 0
local function stopRepeat()
    repeatState = nil
    if repeatTimer then
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "PositionRepeat")
        repeatTimer = false
    end
end
local function boundedNumber(value, default, min, max)
    local n = tonumber(value)
    if not n or n ~= n then return default end
    return math.floor(math.max(min, math.min(max, n)) + 0.5)
end
-- All four native tooltip paths confirmed by PS5 runtime diagnostic.
local ICONS = {
    "EsoUI/Art/Tooltips/icon_bag.dds",
    "EsoUI/Art/Tooltips/icon_bank.dds",
    "ESOUI/ART/TOOLTIPS/ICON_HOUSE_BANK.DDS",
    "ESOUI/ART/TOOLTIPS/ICON_FURNITURE_VAULT.DDS",
}

local function log(message)
    if type(d) == "function" then d(PREFIX .. tostring(message)) end
end

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, e, f = pcall(fn, ...)
    if ok then return a, b, c, e, f end
    return nil
end

local function isJapanese()
    local lang = call(GetCVar, "language.2")
    return lang == nil or lang == "jp" or lang == "ja"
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
local chest = { dirty = true }
local chestReadyAt, chestHome, chestOpen, emptySignature = 0, nil, nil, nil
local homeId, openedVault, playerActive = nil, false, true
local readyAt, emptyObservedAt = 0, nil
local vaultRetries, chestRetries, stockRevision = 0, 0, 0
local function now()
    return call(GetFrameTimeMilliseconds) or call(GetGameTimeMilliseconds) or 0
end
local function invalidateVault(delay, retry)
    if not retry then vaultRetries = 0 end
    stockRevision = stockRevision + 1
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
    -- Layout is account-wide, stock snapshots remain world-specific.
    if type(a.layout) ~= "table" then a.layout = {} end
    layout = a.layout
    if layout.revision ~= 501 then
        for k,v in pairs(DEFAULT_LAYOUT) do layout[k]=v end
        layout.revision=501
    end
    layout.size = boundedNumber(layout.size, 100, 50, 200)
    layout.side = layout.side == "left" and "left" or "right"
    layout.x = boundedNumber(layout.x, 100, 0, 4096)
    layout.y = boundedNumber(layout.y, DEFAULT_LAYOUT.y, 0, 2160)
    -- Remove only the retired add-on-owned fields; preserve shared stock.
    saved.characters, saved.characterAttempts = nil, nil
    local cc = saved.chests
    if type(cc) == "table" and cc.schema == 1 and cc.complete == true
        and (type(cc.counts) == "table" or cc.empty == true) then
        cc.counts = type(cc.counts) == "table" and cc.counts or {}; chestSnapshot = cc
    end
    local candidate = saved.vault
    if type(candidate) == "table" and candidate.schema == 1 and candidate.complete == true
        and (type(candidate.counts) == "table" or candidate.empty == true) then
        candidate.counts = type(candidate.counts) == "table" and candidate.counts or {}; snapshot = candidate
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
        slots = data.steps, empty = next(data.counts) == nil, timestamp = call(GetTimeStamp) or 0 }
    stockRevision = stockRevision + 1
    if saved then saved.vault = snapshot end
    if RFS.debug then log("vault snapshot saved: slots=" .. tostring(data.steps)) end
end
local function refreshVault(context, id)
    local open = id ~= nil and isVaultOpen(context)
    if id ~= homeId or (open and not openedVault) then invalidateVault(2000) end
    homeId, openedVault = id, open
    if not id then return end
    if BAG_FURNITURE_VAULT == nil or type(GetNextFurnitureVaultSlotId) ~= "function"
        or (type(GetSlotStackSize) ~= "function" and type(GetItemInfo) ~= "function") then
        vault = { finished = now(), failed = true }; vaultRetries = 2; return
    end
    local t = now()
    if vault.finished then
        -- After success, sleep until a real inventory/house/open event.
        -- Retry a failed read at most twice; never indefinitely.
        if vault.complete or vaultRetries >= 2 or t - vault.finished < 5000 then return end
        vaultRetries = vaultRetries + 1
        invalidateVault(0, true)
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
local chestSet
local function isChest(bag)
    if not chestSet then
        chestSet = {}
        for _, b in ipairs(chestBags()) do chestSet[b] = true end
    end
    return bag ~= nil and chestSet[bag] == true
end
local function invalidateChests(delay, retry)
    if not retry then chestRetries = 0 end
    stockRevision = stockRevision + 1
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
local function refreshChests(context, id)
    local open = id and context:find("^bank/") and call(GetBankingBag) or nil
    if not isChest(open) then open = nil end
    if id ~= chestHome or (open and open ~= chestOpen) then invalidateChests(2000) end
    chestHome, chestOpen = id, open
    if not id then return end
    local t = now()
    if chest.finished then
        if chest.complete or chestRetries >= 2 or t - chest.finished < 5000 then return end
        chestRetries = chestRetries + 1
        invalidateChests(0, true)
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
                slots = chest.steps, bags = #chest.plan, empty = next(chest.counts) == nil, timestamp = call(GetTimeStamp) or 0 }
            stockRevision = stockRevision + 1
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
    RFS.chestCached = sources[3] == "saved-chests"
    RFS.vaultCached = sources[4] == "saved-vault"
    return result, table.concat(sources, "/") .. " (vault native=" .. tostring(nativeVault) ..
        ", legacy=" .. tostring(legacy[4]) .. ", chest native=" .. tostring(nativeChest) .. ")"
end

local function hide()
    stopRepeat()
    previewShown = false
    if ROOT then ROOT:SetHidden(true) end
    RFS.renderKey = nil
end

local ICON_SIZES, ICON_GAP, GROUP_GAP = {28, 30, 30, 30}, 4, 31
local ICON_Y = {-2, 0, 0, 0}
local function makeOverlay()
    ROOT = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Overlay")
    ROOT:SetDimensions(1, 42)
    ROOT:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -DEFAULT_LAYOUT.x, DEFAULT_LAYOUT.y)
    ROOT:SetMouseEnabled(false)
    ROOT:SetMovable(false)
    ROOT:SetDrawTier(DT_HIGH)
    ROOT:SetHidden(true)
    slots = {}
    for i = 1, 4 do
        local icon = WINDOW_MANAGER:CreateControl(NAME .. "Icon" .. i, ROOT, CT_TEXTURE)
        icon:SetDimensions(ICON_SIZES[i], ICON_SIZES[i])
        icon:SetTexture(ICONS[i])
        icon:SetColor(0.90, 0.87, 0.78, 1)
        icon:SetMouseEnabled(false)
        icon:SetHidden(true)
        local label = WINDOW_MANAGER:CreateControl(NAME .. "Count" .. i, ROOT, CT_LABEL)
        label:SetFont("ZoFontGamepad34")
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
    for i = 1, 4 do
        result[i] = data[i] == nil and "?" or tostring(data[i])
    end
    return table.concat(result, "/")
end

local function render(data, sample)
    local jp = isJapanese()
    local unknownText = jp and "未取得" or "Unknown"
    local key = unknownText .. ":" .. tostring(sample == true) .. ":" .. countString(data) .. ":" .. tostring(RFS.vaultCached) .. ":" .. tostring(RFS.chestCached) .. ":" .. tostring(homeId ~= nil)
    if RFS.renderKey == key then return end
    -- Measure in unscaled UI units, then scale the complete row.
    if type(field(ROOT, "SetScale")) == "function" then ROOT:SetScale(1) end
    local offset, groups = 0, 0
    local right = layout.side ~= "left"
    -- Traverse outwards from the fixed edge, preserving left-to-right order.
    for i = right and 4 or 1, right and 1 or 4, right and -1 or 1 do
        local slot, n = slots[i], data[i]
        local unknown = i >= 3 and n == nil and not homeId
        local visible = sample or unknown or (n ~= nil and n > 0)
        slot.icon:SetHidden(not visible)
        slot.label:SetHidden(not visible)
        if visible then
            local value = sample and "00" or (unknown and unknownText or tostring(n))
            if unknown then slot.label:SetColor(0.72, 0.72, 0.72, 1)
            elseif (sample and i >= 3) or (not sample and ((i == 4 and RFS.vaultCached) or (i == 3 and RFS.chestCached))) then
                slot.label:SetColor(1, 0.85, 0.30, 1)
            else slot.label:SetColor(1, 1, 1, 1) end
            slot.label:ClearAnchors()
            slot.icon:ClearAnchors()
            -- Measure unconstrained text rather than reusing the previous
            -- count width (which might have been only one digit).
            slot.label:SetDimensions(math.max(512, #value * 34), 42)
            slot.label:SetFont(not sample and unknown and jp and "ZoFontGamepad27" or "ZoFontGamepad34")
            slot.label:SetText(value)
            local measured = slot.label:GetTextWidth()
            -- Use the actual text width: a fixed minimum/per-digit
            -- allowance creates a visually wide internal gap in a narrow font.
            local width
            if type(measured) == "number" and measured > 0 then
                width = math.ceil(measured) + 2
            else
                width = (unknown and jp and 3 * 27 or #value * 22) + 2
            end
            if groups > 0 then offset = offset + GROUP_GAP end
            slot.label:SetDimensions(width, 42)
            if right then
                slot.label:SetAnchor(RIGHT, ROOT, RIGHT, -offset, 0)
                slot.icon:SetAnchor(RIGHT, ROOT, RIGHT, -(offset + width + ICON_GAP), ICON_Y[i])
            else
                slot.icon:SetAnchor(LEFT, ROOT, LEFT, offset, ICON_Y[i])
                slot.label:SetAnchor(LEFT, ROOT, LEFT, offset + ICON_SIZES[i] + ICON_GAP, 0)
            end
            offset = offset + width + ICON_GAP + ICON_SIZES[i]
            groups = groups + 1
        end
    end
    rowWidth = math.max(1, offset)
    ROOT:SetDimensions(rowWidth, 42)
    ROOT:SetDrawTier(sample and (DT_HIGH or 2) or DT_HIGH)
    if type(field(ROOT,"SetDrawLayer")) == "function" then ROOT:SetDrawLayer(sample and (DL_OVERLAY or DL_CONTROLS) or DL_CONTROLS) end
    if type(field(ROOT,"SetDrawLevel")) == "function" then ROOT:SetDrawLevel(sample and 10000 or 0) end
    local scale = layout.size / 100
    if type(field(ROOT, "SetScale")) == "function" then ROOT:SetScale(scale) else scale = 1 end
    -- Keep the current visible row inside the screen whenever it fits.
    local screenWidth = method(GuiRoot, "GetWidth")
    local screenHeight = method(GuiRoot, "GetHeight")
    local x, y = layout.x, layout.y
    if type(screenWidth) == "number" and screenWidth > 0 then
        x = math.min(x, math.max(0, screenWidth - offset * scale))
    end
    if type(screenHeight) == "number" and screenHeight > 0 then
        y = math.min(y, math.max(0, screenHeight - 42 * scale))
    end
    local corner = right and TOPRIGHT or TOPLEFT
    ROOT:ClearAnchors()
    ROOT:SetAnchor(corner, GuiRoot, corner, right and -x or x, y)
    previewShown = sample == true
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
    if name:find("market", 1, true) or name:find("crown", 1, true) then
        return "none", nil, "market unsupported"
    end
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
        -- The shared provisioning list may still contain the previous station's
        -- selection while its scene is opening or closing.
        local state = method(scene, "GetState")
        if craftClosed or now() < craftReadyAt
            or (state ~= nil and SCENE_SHOWN ~= nil and state ~= SCENE_SHOWN) then
            return "craft", nil, "craft transition"
        end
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
        return "housing-target", nil, "no editor target"
    end
    return "none", nil, "outside supported screen"
end

local lastKey, lastRaw, resolved, lastCountAt, lastRevision, lastContext
local function clearStockDisplay()
    hide()
    RFS.stock, RFS.api, RFS.link, RFS.lastCountedLink = nil, nil, nil, nil
    lastRaw, resolved, lastCountAt, lastRevision, lastContext, lastKey = nil, nil, nil, nil, nil, nil
end
local function cachePending()
    return (homeId ~= nil and not vault.complete and not (vault.finished and vaultRetries >= 2))
        or (chestHome ~= nil and not chest.complete and not (chest.finished and chestRetries >= 2))
end
local SAMPLE = {0, 0, 0, 0}
local function previewVisible()
    if not previewSelected or not previewScene or not playerActive then return false end
    local scene = sceneInfo()
    if scene ~= previewScene then return false end
    local state = method(previewScene, "GetState")
    if state ~= nil then return state == SCENE_SHOWING or state == SCENE_SHOWN end
    return method(previewScene, "IsShowing") == true
end
local function refreshPreview()
    if previewVisible() then
        render(SAMPLE, true)
    elseif previewShown then
        hide()
    end
end
local function changeLayout(key, value)
    local wasStock = RFS.renderKey ~= nil and not previewShown
    if key == "size" then layout.size = boundedNumber(value, layout.size, 50, 200)
    elseif key == "x" then layout.x = boundedNumber(value, layout.x, 0, 4096)
    elseif key == "y" then layout.y = boundedNumber(value, layout.y, 0, 2160)
    elseif key == "side" then
        if value == "left" or value == "right" then layout.side = value end
    elseif key == "reset" then
        for k,v in pairs(DEFAULT_LAYOUT) do layout[k] = v end
    end
    RFS.renderKey = nil
    if previewVisible() then refreshPreview()
    elseif RFS.enabled and RFS.stock and wasStock then render(RFS.stock)
    elseif previewShown then hide() end
end
local function update()
    if not playerActive then hide(); return false end
    local context, raw, why = selectedLink()
    local house = ownHouse()
    refreshVault(context, house)
    refreshChests(context, house)
    local pending = cachePending()
    if previewVisible() then refreshPreview(); return pending end
    if previewShown then hide() end
    if not RFS.enabled then hide(); RFS.stock = nil; return pending end
    RFS.context, RFS.status = context, why
    if raw ~= lastRaw then
        lastRaw, resolved = raw, furnishing(raw)
    end
    local link = resolved
    RFS.link = link
    if not link then
        RFS.stock, RFS.api = nil, nil
        if RFS.renderKey then hide() end
        if RFS.debug then
            local key = context .. ":" .. why .. ":" .. tostring(raw)
            if key ~= lastKey then log(tostring(RFS.scene) .. " / " .. context .. " / " .. why .. " / no furnishing") end
            lastKey = key
        end
        return context ~= "none" or pending
    end
    -- Keep selection response immediate; do not re-query unchanged stocks
    -- every tick. Inventory events invalidate the stored result immediately.
    local t = now()
    if not RFS.stock or not RFS.renderKey or RFS.lastCountedLink ~= link or lastContext ~= context
        or lastRevision ~= stockRevision or not lastCountAt or t - lastCountAt >= 1000 then
        local data, api = counts(link)
        RFS.stock, RFS.api, RFS.lastCountedLink = data, api, link
        lastCountAt, lastRevision, lastContext = t, stockRevision, context
        render(data)
        if RFS.debug then
            local key = context .. ":" .. link .. ":" .. countString(data) .. ":" .. api
            if key ~= lastKey then log(tostring(RFS.scene) .. " / " .. context .. " / " .. tostring(call(GetItemLinkName, link)) .. " / " .. countString(data) .. " / " .. api) end
            lastKey = key
        end
    end
    return true
end

local lastError
local function safeUpdate()
    local ok, active = pcall(update)
    if not ok then
        hide()
        RFS.status = "error"
        if active ~= lastError then
            lastError = active
            log("update error: " .. tostring(active))
        end
        return false
    end
    return active
end

-- Scene/event driven: no periodic callback in ordinary play, once pending
-- scans finish. Keep a slow fallback only if the scene callback is unavailable.
local pollInterval, settleUntil, sceneWatch = nil, 0, false
local heartbeat
local function setPolling(interval)
    if pollInterval == interval then return end
    if pollInterval then EVENT_MANAGER:UnregisterForUpdate(NAME) end
    pollInterval = interval
    if interval then EVENT_MANAGER:RegisterForUpdate(NAME, interval, heartbeat) end
end
heartbeat = function()
    local active = safeUpdate()
    if not playerActive then setPolling(nil)
    elseif active or now() < settleUntil then setPolling(200)
    elseif sceneWatch then setPolling(nil)
    else setPolling(1000) end
end
local function wake()
    if not playerActive then return end
    settleUntil = math.max(settleUntil, now() + 1000)
    setPolling(200)
end
local function craftOpen()
    craftClosed, craftReadyAt = false, now() + 400
    clearStockDisplay()
    wake()
end
local function craftClose()
    craftClosed = true
    clearStockDisplay()
    wake()
end
local function sceneChanged(changedScene, oldState, newState)
    local name = type(changedScene) == "string" and changedScene or method(changedScene, "GetName") or field(changedScene, "name")
    if type(name) == "string" and name:lower():find("provisioner", 1, true) then
        if (SCENE_SHOWING ~= nil and newState == SCENE_SHOWING)
            or (SCENE_HIDING ~= nil and newState == SCENE_HIDING)
            or (SCENE_HIDDEN ~= nil and newState == SCENE_HIDDEN) then
            clearStockDisplay()
        elseif SCENE_SHOWN ~= nil and newState == SCENE_SHOWN then
            -- A further tick after SHOWN lets the new list finish selecting.
            craftReadyAt = math.max(craftReadyAt, now() + 200)
            clearStockDisplay()
        end
    end
    wake()
end
local function invalidateHome()
    local id = ownHouse()
    if id then
        invalidateVault(800)
        invalidateChests(800)
        wake()
    end
end

local function refreshSettingsList()
    if not previewVisible() then return end
    local updateControls = field(settingsPanel,"UpdateControls")
    if type(updateControls) == "function" then
        local ok = pcall(updateControls,settingsPanel)
        if ok then return end
    end
    local list = settingsLib and field(settingsLib, "list")
    if list then method(list, "RefreshVisible") end
end
local function syncPositionLimits()
    -- Measure the 00 sample, not the last selected furniture.
    if not previewVisible() then return end
    local scale = layout.size / 100
    for key, setting in pairs(positionSettings) do
        local extent = key == "x" and (method(GuiRoot,"GetWidth") or 2560) or (method(GuiRoot,"GetHeight") or 1440)
        local used = key == "x" and rowWidth or 42
        setting.max = math.max(0, math.floor(extent - used * scale))
        layout[key] = math.min(layout[key], setting.max)
    end
end
local function refreshPreviewLimits()
    if not previewVisible() then return end
    refreshPreview()
    syncPositionLimits()
    RFS.renderKey = nil
    refreshPreview()
    refreshSettingsList()
end
-- LHAS wraps the stock gamepad header. Widen just its title while our
-- panel is open; the divider, other addons, and list geometry are untouched.
-- Ask the native label for the font of the Emote Wheel title at its stock
-- width. Use it only if the full Furniture Stock title fits at the new width.
local savedSettingsTitle, titleMeasure
local function headerAnchor(control, index)
    local fn = field(control,"GetAnchor")
    if type(fn) ~= "function" then return nil end
    local ok, valid, point, relative, relativePoint, x, y = pcall(fn,control,index)
    if not ok or not valid or type(x)~="number" or type(y)~="number" then return nil end
    return {point,relative,relativePoint,x,y}
end
local function setHeaderAnchor(control, anchor, offset)
    control:SetAnchor(anchor[1],anchor[2],anchor[3],anchor[4]+(offset or 0),anchor[5])
end
local function isOwnHeading(text)
    return type(text)=="string" and text:lower()==("Remp Furniture Stock " .. VERSION):lower()
end
local function restoreSettingsTitle()
    local saved = savedSettingsTitle
    savedSettingsTitle = nil
    if not saved then return end
    pcall(function()
        local title = saved.title
        local text = title:GetText()
        title:ClearAnchors()
        setHeaderAnchor(title,saved.left)
        setHeaderAnchor(title,saved.right)
        -- Never overwrite the title of another panel.
        if isOwnHeading(text) and saved.font then title:SetFont(saved.font) end
        if type(text)=="string" then title:SetText(text) end
    end)
end
local function adjustSettingsTitle()
    if not previewSelected then return end
    local header = field(field(settingsLib,"scrollList"),"header")
    local container = method(header,"GetNamedChild","TitleContainer")
    local title = method(container,"GetNamedChild","Title")
    local text = method(title,"GetText")
    if not isOwnHeading(text) then return end
    -- Already applied for this opening.
    if savedSettingsTitle and savedSettingsTitle.title==title then
        local target = savedSettingsTitle.targetFont
        if target and method(title,"GetFont")~=target then method(title,"SetFont",target) end
        return
    end
    if savedSettingsTitle then restoreSettingsTitle() end
    local a,b = headerAnchor(title,0),headerAnchor(title,1)
    if not a or not b then return end
    local function leftAnchor(p) return p==TOPLEFT or p==BOTTOMLEFT or p==LEFT end
    local function rightAnchor(p) return p==TOPRIGHT or p==BOTTOMRIGHT or p==RIGHT end
    if rightAnchor(a[1]) and leftAnchor(b[1]) then a,b=b,a end
    if not leftAnchor(a[1]) or not rightAnchor(b[1])
        or (a[2]~=nil and a[2]~=container) or (b[2]~=nil and b[2]~=container)
        or a[1]~=a[3] or b[1]~=b[3] then return end
    local font = method(title,"GetFont")
    if type(font)~="string" or font=="" then font=nil end
    local width = method(title,"GetWidth")
    if type(width)~="number" or width<=0 then return end
    savedSettingsTitle = {title=title,left=a,right=b,font=font}
    local ok = pcall(function()
        local referenceFont
        if font then
            -- Both strings are rendered through the same native label.
            -- Synchronous, only on our panel, before the scene is drawn.
            title:SetText("REMP EMOTE WHEEL 1.0.1")
            referenceFont = method(title,"GetFont")
            title:SetText(text)
        end
        -- Retain the centre point and vertical position; extend into the
        -- normal side margins by at most 30 UI units on each side.
        title:ClearAnchors()
        setHeaderAnchor(title,a,-30)
        setHeaderAnchor(title,b,30)
        title:SetText(text)
        if type(referenceFont)=="string" and referenceFont~=""
            and referenceFont~=method(title,"GetFont") then
            if not titleMeasure then
                titleMeasure = WINDOW_MANAGER:CreateControl(NAME .. "HeaderMeasure",GuiRoot,CT_LABEL)
                titleMeasure:SetHidden(true)
                titleMeasure:SetDimensions(2048,200)
            end
            titleMeasure:SetFont(referenceFont)
            titleMeasure:SetText(text:upper())
            local needed = titleMeasure:GetTextWidth()
            if type(needed)=="number" and needed>0 and needed<=width+60 then
                title:SetFont(referenceFont)
                savedSettingsTitle.targetFont=referenceFont
            end
        end
    end)
    if not ok then
        -- A client without these title-control APIs keeps its native header.
        -- Restore text even if the reference-font probe did not finish.
        pcall(function() title:SetText(text) end)
        restoreSettingsTitle()
    end
end
-- The native parametric list does not reliably reserve the actual height
-- of a custom nonselectable label row on console. Keep the tips outside
-- that list. They follow the first real setting, never overlay a slider.
local tipsRoot, tipsHeading, tipsLabels, tipsFirst, tipsText, tipsShort, tipsTitle
local tipsTimer, tipsGeometry, tipsAnchor = false, nil, nil
local tipsShown, tipsAlphas = false, {}
local function hideTips()
    if tipsRoot and tipsShown then tipsRoot:SetHidden(true) end
    tipsShown=false
end
local function stopTips()
    hideTips()
    tipsAnchor = nil
    if tipsTimer then
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "SettingsTips")
        tipsTimer = false
    end
end
local function createTips()
    if tipsRoot then return end
    tipsRoot = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "SettingsHelp")
    tipsRoot:SetHidden(true)
    tipsRoot:SetMouseEnabled(false)
    tipsRoot:SetMovable(false)
    tipsRoot:SetDrawTier(DT_HIGH)
    local r,g,b = method(ZO_NORMAL_TEXT,"UnpackRGB")
    if type(r)~="number" or type(g)~="number" or type(b)~="number" then r,g,b=0.77,0.76,0.66 end
    local function newLabel(suffix, align)
        local c = WINDOW_MANAGER:CreateControl(NAME .. suffix,tipsRoot,CT_LABEL)
        c:SetFont("ZoFontGamepad34")
        c:SetColor(r,g,b,1)
        c:SetHorizontalAlignment(align)
        c:SetVerticalAlignment(TEXT_ALIGN_TOP)
        c:SetMouseEnabled(false)
        -- Measure at full width first. Restrict to one line if that API is
        -- exported on this client; the explicit fit check is the main guard.
        method(c,"SetMaxLineCount",1)
        return c
    end
    tipsHeading = newLabel("HelpHeading",TEXT_ALIGN_CENTER)
    tipsLabels = {}
    for i=1,#tipsText do
        tipsLabels[i] = newLabel("HelpLine"..i,TEXT_ALIGN_LEFT)
        if i>=4 then tipsLabels[i]:SetFont("ZoFontGamepad27") end
    end
end
local function measureTip(label,text)
    label:SetDimensions(2048,128)
    label:SetText(text)
    local w,h=method(label,"GetTextWidth"),method(label,"GetTextHeight")
    if type(w)~="number" or w<=0 or type(h)~="number" or h<=0 then return nil end
    return math.ceil(w),math.ceil(h)
end
local function arrangeTips(available)
    if tipsGeometry and tipsGeometry.available==available then return tipsGeometry.height end
    tipsGeometry = nil
    local widest, heights = 0, {}
    -- Heading and the colour legend retain their confirmed large font.
    -- The four prose lines use a single smaller native font and explicit
    -- line breaks. Keep the approved wording; if required, reduce the
    -- prose font uniformly so none of those lines wraps.
    local headWidth,hh=measureTip(tipsHeading,tipsTitle)
    if not headWidth or headWidth+4>available then return nil end
    for i=1,3 do
        local label=tipsLabels[i]
        local w,h=measureTip(label,tipsText[i])
        if not w then return nil end
        if w+6>available and tipsShort[i] then w,h=measureTip(label,tipsShort[i]) end
        if not w or w+6>available then return nil end
        widest=math.max(widest,w)
        heights[i]=math.max(38,h+4)
    end
    local fitted=false
    for _,size in ipairs({27,25,22}) do
        local font="ZoFontGamepad"..size
        local trialWidth, trialHeights, fits=0,{},true
        for i=4,#tipsLabels do
            local label=tipsLabels[i]
            label:SetFont(font)
            local w,h=measureTip(label,tipsText[i])
            if not w or w+6>available then fits=false; break end
            trialWidth=math.max(trialWidth,w)
            trialHeights[i]=math.max(size+4,h+4)
        end
        if fits then
            widest=math.max(widest,trialWidth)
            for i=4,#tipsLabels do heights[i]=trialHeights[i] end
            fitted=true
            break
        end
    end
    if not fitted then return nil end
    local width=widest+6
    local indent=math.min(16,math.max(0,(available-width)/2))
    tipsHeading:ClearAnchors()
    tipsHeading:SetAnchor(TOP,tipsRoot,TOP,0,0)
    hh=math.max(38,hh+4)
    tipsHeading:SetDimensions(available,hh)
    local y=hh+14
    local offsets={}
    -- Swap the two paragraph gaps. Move the entire block up by the
    -- extra upper gap so the three main prose lines keep their position.
    local upperGap, lowerGap=heights[7],12
    local rowGap=40+upperGap-lowerGap
    for i,label in ipairs(tipsLabels) do
        if i==4 then y=y+upperGap end
        if i==7 then y=y+lowerGap end
        label:ClearAnchors()
        label:SetAnchor(TOPLEFT,tipsRoot,TOP,-width/2+indent,y)
        label:SetDimensions(width,heights[i])
        offsets[i]=y
        y=y+heights[i]
    end
    tipsRoot:SetDimensions(available,y)
    tipsGeometry={available=available,height=y,offsets=offsets,rowGap=rowGap}
    return y
end
-- The native list scrolls the size row; our independent tips are anchored
-- to that row. Fade each line by its actual moving position, not by which
-- item is selected. This reproduces an edge fade without modifying the
-- shared scroll list or clipping the settings text.
local function tipFade(y,cutoff)
    local t=math.max(0,math.min(1,(y-cutoff)/100))
    return t*t*(3-2*t)
end
local function applyTipAlpha(label,alpha)
    -- Avoid redundant alpha writes while the list is stationary.
    local previous=tipsAlphas[label]
    if previous==nil or math.abs(previous-alpha)>=0.005
        or ((alpha==0 or alpha==1) and previous~=alpha) then
        label:SetAlpha(alpha)
        tipsAlphas[label]=alpha
    end
end
local function refreshTips()
    if not previewVisible() or not tipsFirst then hideTips(); return end
    local first=field(tipsFirst,"control")
    local header=field(field(settingsLib,"scrollList"),"header")
    local container=method(header,"GetNamedChild","TitleContainer")
    local title=method(container,"GetNamedChild","Title")
    if not first or not isOwnHeading(method(title,"GetText")) or method(first,"IsHidden")==true
        or (field(first,"data") and field(first,"data")~=tipsFirst) then hideTips(); return end
    local top, left, fw=method(first,"GetTop"),method(first,"GetLeft"),method(first,"GetWidth")
    local bottom, tl, tw=method(title,"GetBottom"),method(title,"GetLeft"),method(title,"GetWidth")
    if type(top)~="number" or type(left)~="number" or type(fw)~="number" or fw<=0
        or type(bottom)~="number" or type(tl)~="number" or type(tw)~="number" or tw<=0
        or top<=bottom then hideTips(); return end
    createTips()
    -- Align to the confirmed expanded header width; avoid allocating
    -- outside the panel even on another UI resolution.
    local available=math.floor(math.min(tw-12,fw+48,460))
    if available<=0 then hideTips(); return end
    local height=arrangeTips(available)
    if not height then hideTips(); return end
    local gap=tipsGeometry.rowGap
    local blockTop=top-gap-height
    local cutoff=bottom+48
    -- Lines fade in order as they approach the upper boundary; no line
    -- remains visible when its top crosses it. The last line fades before
    -- the size row itself reaches the header, so recycling is safe.
    local alpha=tipFade(blockTop,cutoff)
    applyTipAlpha(tipsHeading,alpha)
    local visible=alpha>0
    for i,label in ipairs(tipsLabels) do
        alpha=tipFade(blockTop+tipsGeometry.offsets[i],cutoff)
        applyTipAlpha(label,alpha)
        visible=visible or alpha>0
    end
    if not visible then hideTips(); return end
    local dx=tl+tw/2-(left+fw/2)
    if not tipsAnchor or tipsAnchor.row~=first or tipsAnchor.gap~=gap or math.abs(tipsAnchor.dx-dx)>0.5 then
        tipsRoot:ClearAnchors()
        tipsRoot:SetAnchor(BOTTOM,first,TOP,dx,-gap)
        tipsAnchor={row=first,dx=dx,gap=gap}
    end
    if not tipsShown then tipsRoot:SetHidden(false); tipsShown=true end
end
local function safeRefreshTips()
    local ok=pcall(refreshTips)
    if not ok then hideTips() end
end
local function startTips()
    if not previewVisible() or not tipsFirst then return end
    safeRefreshTips()
    if not tipsTimer then
        -- Settings-only refresh at roughly display-frame cadence. Follow
        -- native row animation and fade line-by-line. No normal-play timer.
        EVENT_MANAGER:RegisterForUpdate(NAME .. "SettingsTips",16,safeRefreshTips)
        tipsTimer=true
    end
end
local function attachSettingsScene()
    local scene = settingsLib and field(settingsLib, "scene")
        or method(SCENE_MANAGER, "GetScene", "LibHarvensAddonSettingsScene")
    if not scene or scene == previewScene then return end
    if type(field(scene, "RegisterCallback")) ~= "function" then return end
    previewScene = scene
    scene:RegisterCallback("StateChange", function(oldState, newState)
        local state = newState or oldState
        if previewScene ~= scene then return end
        if state == SCENE_HIDING or state == SCENE_HIDDEN then
            restoreSettingsTitle()
            stopTips()
            stopRepeat()
            if previewShown then hide() end
        elseif state == SCENE_SHOWING or state == SCENE_SHOWN then
            adjustSettingsTitle()
            refreshPreviewLimits()
            startTips()
        end
    end)
end

-- Leave the native step permanently at 1. Changing its step while the
-- gamepad slider is active can snap the value to a different grid.
-- The library calls our setter after its native value/label change.
-- Only a real one-unit change on our currently selected position row can
-- advance a repeat session. Supplement it synchronously, never on a timer.
local function selectedPosition(setting)
    if not setting or not previewVisible() then return nil end
    local list = settingsLib and field(settingsLib,"list")
    if method(list,"GetSelectedData") ~= setting then return nil end
    local control = field(setting,"control")
    if not control then return nil end
    local selected = method(list,"GetSelectedControl")
    if selected and selected ~= control then return nil end
    return field(control,"slider")
end
local function stickDirection()
    -- Read only the physical left analog stick. Never infer a hold from
    -- D-pad cadence. Missing/neutral input must leave the native step at 1.
    local x = call(GetGamepadLeftStickX, false)
    if type(x) ~= "number" then return nil end
    if x > 0.25 then return 1 elseif x < -0.25 then return -1 end
    return 0
end
local function repeatWatch()
    local r = repeatState
    if not r or selectedPosition(r.setting) ~= r.slider then stopRepeat(); return end
    if stickDirection() ~= r.dir then stopRepeat(); return end
    -- No displacement is generated here; release can only stop acceleration.
    if now() - r.last > 550 then stopRepeat() end
end
local function positionChanged(key, value)
    if writingSlider then return end
    local old = layout[key]
    local setting = positionSettings[key]
    local maximum = setting and setting.max or (key == "x" and 4096 or 2160)
    value = boundedNumber(value, old, 0, maximum)
    local slider = selectedPosition(setting)
    local delta = value - old
    if delta == 0 then return end
    if not slider or math.abs(delta) ~= 1 then
        stopRepeat()
        if value ~= old then changeLayout(key,value) end
        return
    end
    local t, dir = now(), delta > 0 and 1 or -1
    if stickDirection() ~= dir then
        stopRepeat()
        changeLayout(key,value)
        return
    end
    local r = repeatState
    if not r or r.slider ~= slider or r.setting ~= setting or r.dir ~= dir
        or t - r.last > 550 then
        stopRepeat()
        r = {slider=slider, setting=setting, dir=dir, start=t, last=t, count=0}
        repeatState = r
        EVENT_MANAGER:RegisterForUpdate(NAME .. "PositionRepeat", 40, repeatWatch)
        repeatTimer = true
    end
    r.last, r.count = t, r.count + 1
    local elapsed = t - r.start
    -- require several sequential native repeats, not one delayed press.
    local step = 1
    if r.count >= 8 and elapsed >= 1500 then step = 20
    elseif r.count >= 4 and elapsed >= 700 then step = 5 end
    local target = math.max(0, math.min(maximum, old + dir * step))
    if target ~= value and type(field(slider,"SetValue")) == "function"
        and type(field(slider,"GetValue")) == "function" then
        writingSlider = true
        local ok = pcall(slider.SetValue, slider, target)
        writingSlider = false
        local actual = method(slider,"GetValue")
        if ok and type(actual) == "number" and actual == target then
            value = target
            method(field(slider,"label"),"SetText",tostring(value))
        else
            -- Fail closed to the vanilla value. Do not accelerate unsupported controls.
            writingSlider = true
            pcall(slider.SetValue, slider, value)
            writingSlider = false
            method(field(slider,"label"),"SetText",tostring(value))
            stopRepeat()
        end
    end
    changeLayout(key,value)
end

local function installSettings()
    if settingsAttempted then return end
    local lib = LibHarvensAddonSettings
    if not lib or type(lib.AddAddon) ~= "function" or not lib.ST_SLIDER
        or not lib.ST_DROPDOWN or not lib.ST_BUTTON then return end
    settingsAttempted = true
    -- LHAS allowRefresh broadcasts every value change to all other rows.
    -- These independent controls are refreshed explicitly after size/reset.
    local panel = lib:AddAddon("Remp Furniture Stock " .. VERSION, {allowRefresh=false})
    if not panel or type(panel.AddSettings) ~= "function" then return end
    settingsLib, settingsPanel = lib, panel
    local jp = isJapanese()
    local function L(ja,en) return jp and ja or en end
    local right, left = L("右寄せ","Right"), L("左寄せ","Left")
    local function slider(label, tip, key, lo, hi, step)
        return {type=lib.ST_SLIDER, label=label, tooltip=tip,
            min=lo, max=hi, step=step, default=DEFAULT_LAYOUT[key],
            getFunction=function() return layout[key] end,
            setFunction=function(value)
                if key == "x" or key == "y" then positionChanged(key,value)
                else stopRepeat(); changeLayout(key,value); refreshPreviewLimits() end
            end}
    end
    local w = method(GuiRoot,"GetWidth"); local h = method(GuiRoot,"GetHeight")
    w = boundedNumber(w, 2560, 102, 4096); h = boundedNumber(h,1440,6,2160)
    local heading = L("【在庫数の表示について】","Stock display")
    local lines = jp and {
        "|cFFFFFF白色|r：現在の在庫数",
        "|cFFD94D黄色|r：最後に取得した在庫数",
        "|cAAAAAA未取得|r：在庫情報なし",
        "収納箱と家具の宝物庫は自宅外では",
        "前回取得した在庫数を表示します。",
        "0個の保管場所は表示しません。",
        "プレビューの00はサンプルです。",
    } or {
        "|cFFFFFFWhite|r: live stock count",
        "|cFFD94DYellow|r: last saved stock count",
        "|cAAAAAAUnknown|r: no data yet",
        "Outside home, chests and vault",
        "show the last known stock counts.",
        "Zero counts are hidden.",
        "00 in preview is a sample.",
    }
    tipsTitle,tipsText=heading,lines
    tipsShort=jp and {
        "|cFFFFFF白色|r：現在の在庫数",
        "|cFFD94D黄色|r：最後に取得した数",
        "|cAAAAAA未取得|r：在庫情報なし",
    } or {
        "|cFFFFFFWhite|r: live count",
        "|cFFD94DYellow|r: last saved count",
        "|cAAAAAAUnknown|r: no data yet",
    }
    local adjustTip = L("\n\n十字キー：1ずつ調整\n左スティック：長押しで加速",
        "\n\nD-pad: one unit at a time\nLeft stick: hold to accelerate")
    local entries = panel:AddSettings({
        slider(L("表示サイズ","Display size"),L("100%は標準サイズです。","100% is the original size."),"size",50,200,5),
        {type=lib.ST_DROPDOWN,label=L("表示位置","Display alignment"),
            tooltip=L("右端または左端を基準に表示します。","Choose the fixed right or left edge."),
            default=right, items={{name=right,data="right"},{name=left,data="left"}},
            getFunction=function() return layout.side=="left" and left or right end,
            setFunction=function(combo, name, item)
                if type(combo)=="string" and name==nil then name=combo end
                local value = type(item)=="table" and item.data or nil
                if value~="left" and value~="right" then
                    if name==left then value="left" elseif name==right then value="right" end
                end
                stopRepeat(); changeLayout("side",value)
            end},
        slider(L("横位置","Horizontal position"),L("選んだ側の画面端からの距離です。","Distance from the selected screen edge.") .. adjustTip,"x",0,w,1),
        slider(L("縦位置","Vertical position"),L("画面上端からの距離です。","Distance from the top of the screen.") .. adjustTip,"y",0,h,1),
        {type=lib.ST_BUTTON,label=L("初期設定に戻す","Reset to defaults"),
            buttonText=L("リセット","Reset"),
            clickHandler=function() stopRepeat(); changeLayout("reset"); refreshPreviewLimits() end},
    })
    if type(entries) == "table" then
        tipsFirst=entries[1]
        positionSettings.x, positionSettings.y = entries[3], entries[4]
    end
    -- Library builds the list when selecting a panel; do not clear other panels here.
    if CALLBACK_MANAGER and type(CALLBACK_MANAGER.RegisterCallback)=="function" then
        CALLBACK_MANAGER:RegisterCallback("LibHarvensAddonSettings_AddonSelected", function(first, selectedPanel)
            previewSelected = (selectedPanel or first) == settingsPanel
            if previewSelected then attachSettingsScene(); adjustSettingsTitle(); refreshPreviewLimits(); startTips()
            else restoreSettingsTitle(); stopTips(); stopRepeat(); if previewShown then hide() end end
        end)
    end
end
local function tryInstallSettings()
    local ok, err = pcall(installSettings)
    if not ok then log("settings unavailable: " .. tostring(err)) end
end

local function command(args)
    args = (args or ""):lower()
    local setting, value = args:match("^(%S+)%s+(%S+)$")
    if setting == "size" or setting == "x" or setting == "y" then
        stopRepeat(); changeLayout(setting,value); refreshPreviewLimits(); refreshSettingsList()
    elseif setting == "position" then
        stopRepeat(); changeLayout("side",value); refreshSettingsList()
    elseif args == "reset" then
        stopRepeat(); changeLayout("reset"); refreshPreviewLimits(); refreshSettingsList()
    elseif args == "layout" then
        log("size=" .. layout.size .. " position=" .. layout.side .. " x=" .. layout.x .. " y=" .. layout.y)
        log("/rfs size 100 | /rfs position right | /rfs x 100 | /rfs y 10 | /rfs reset")
    elseif args == "scan" then
        invalidateHome()
        stockRevision = stockRevision + 1
        wake()
        log("home stock refresh requested")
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
        stockRevision = stockRevision + 1
        wake()
        log("display enabled")
    else
        stockRevision = stockRevision + 1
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
        log("poll=" .. tostring(pollInterval) .. " scene callback=" .. tostring(sceneWatch))
        log("/rfs scan | /rfs debug | /rfs on | /rfs off | /rfs layout")
    end
end

local function initialize(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    local ok, err = pcall(makeOverlay)
    if not ok then log("initialization error: " .. tostring(err)); return end
    initCache()
    SLASH_COMMANDS["/rfs"] = command
    tryInstallSettings()
    if EVENT_PLAYER_ACTIVATED ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "PlayerActive", EVENT_PLAYER_ACTIVATED, function()
            playerActive = true; homeId, chestHome = nil, nil
            craftClosed, craftReadyAt = false, 0
            tryInstallSettings()
            invalidateVault(2000); invalidateChests(2000); wake()
        end)
    end
    if EVENT_PLAYER_DEACTIVATED ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "PlayerInactive", EVENT_PLAYER_DEACTIVATED, function()
            playerActive = false; homeId, chestHome = nil, nil
            previewSelected = false
            restoreSettingsTitle()
            stopTips()
            invalidateVault(2000); invalidateChests(2000)
            hide(); RFS.stock = nil; lastRaw, resolved = nil, nil
            setPolling(nil)
        end)
    end
    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Slot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag)
            stockRevision = stockRevision + 1
            -- Actual storage mutations (or related backing-bag events while
            -- interacting) trigger a scan; normal combat loot does not.
            if (homeId or chestHome) and ownHouse() then
                local vaultChange = bag == BAG_FURNITURE_VAULT
                local chestChange = isChest(bag)
                if bag == BAG_BACKPACK or bag == BAG_BANK or bag == BAG_SUBSCRIBER_BANK then
                    vaultChange = openedVault
                    chestChange = chestOpen ~= nil
                end
                if vaultChange then invalidateVault(800) end
                if chestChange then invalidateChests(800) end
                if vaultChange or chestChange then wake() end
            end
        end)
    end
    if EVENT_INVENTORY_FULL_UPDATE ~= nil then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Full", EVENT_INVENTORY_FULL_UPDATE, function()
            stockRevision = stockRevision + 1
            -- A full inventory update can be emitted on ordinary menu close.
            -- The specific slot, bank and housing events handle storage changes.
            if openedVault or chestOpen then invalidateHome() end
        end)
    end
    local function register(suffix, event, callback)
        if event ~= nil then EVENT_MANAGER:RegisterForEvent(NAME .. suffix, event, callback) end
    end
    register("BankOpen", EVENT_OPEN_BANK, function(_, bag)
        if bag == BAG_FURNITURE_VAULT or isChest(bag) then invalidateHome() end
        wake()
    end)
    register("BankClose", EVENT_CLOSE_BANK, function() wake() end)
    register("StoreOpen", EVENT_OPEN_STORE, wake)
    register("GuildBankOpen", EVENT_OPEN_GUILD_BANK, wake)
    register("GuildStoreOpen", EVENT_OPEN_TRADING_HOUSE, wake)
    register("CraftOpen", EVENT_CRAFTING_STATION_INTERACT, craftOpen)
    register("CraftClose", EVENT_END_CRAFTING_STATION_INTERACT, craftClose)
    register("Place", EVENT_HOUSING_FURNITURE_PLACED, invalidateHome)
    register("Retrieve", EVENT_HOUSING_FURNITURE_REMOVED, invalidateHome)
    register("Editor", EVENT_HOUSING_EDITOR_MODE_CHANGED, wake)
    register("Mode", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, wake)
    -- On every scene transition allow time for its active list to initialize.
    -- The manager callback is a public Lua callback used by vanilla UI.
    local fn = field(SCENE_MANAGER, "RegisterCallback")
    if type(fn) == "function" then sceneWatch = pcall(fn, SCENE_MANAGER, "SceneStateChanged", sceneChanged) end
    wake()
    log("v" .. VERSION .. " loaded (test)")
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, initialize)
