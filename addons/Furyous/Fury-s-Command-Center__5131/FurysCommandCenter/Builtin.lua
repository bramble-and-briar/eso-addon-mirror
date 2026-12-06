-- Built-in tiles (1.0.8): things worth knowing that need no other addon. They sit on the
-- Command Center's own card and all start turned off: pick the ones you want in Settings >
-- Addons > Fury's Command Center. Each reads the game directly, for the character you are on, and is cheap to count.
--
-- A built-in tile that another Fury addon already covers is left out while that addon is
-- installed (bag space: Inventory Ledger; riding and skill points: Character Tracker), so the
-- same thing never shows twice.

local CC = FurysCommandCenter
local NAME = CC.title

local LOW_BAG = 10        -- free bag slots at or below this
local LOW_REPAIR = 25     -- worn pieces at or below this condition (percent)
local LOW_CHARGE = 20     -- weapon enchantment charge at or below this (percent)

local WORN_ARMOR = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND,
                     EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_OFF }
local WEAPONS = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

local function Plural(n, one, many) return n == 1 and one or many end

local function OpenScene(name)
    return function()
        if MAIN_MENU_KEYBOARD and MAIN_MENU_KEYBOARD.ShowScene then
            MAIN_MENU_KEYBOARD:ShowScene(name)
        else
            SCENE_MANAGER:Show(name)
        end
    end
end

------------------------------------------------------------------------------
-- What each tile reads
------------------------------------------------------------------------------
local function BagFree()
    return GetNumBagFreeSlots(BAG_BACKPACK), GetBagSize(BAG_BACKPACK)
end

-- Worn pieces at or below LOW_REPAIR: { { name, condition } }, lowest first.
local function NeedRepair()
    local list = {}
    for _, slot in ipairs(WORN_ARMOR) do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            local condition = GetItemCondition(BAG_WORN, slot)
            if condition <= LOW_REPAIR then
                list[#list + 1] = { name = zo_strformat("<<1>>", GetItemName(BAG_WORN, slot)), condition = condition }
            end
        end
    end
    table.sort(list, function(a, b) return a.condition < b.condition end)
    return list
end

-- 1.0.11: the same two answers as plain numbers, for the tile's count and line (asked every few
-- seconds). The lists with names above and below are only built for the hover text.
-- How many worn pieces need repair, and the lowest condition among them.
local function RepairCount()
    local n, lowest = 0, 100
    for i = 1, #WORN_ARMOR do
        local slot = WORN_ARMOR[i]
        if DoesItemHaveDurability(BAG_WORN, slot) then
            local condition = GetItemCondition(BAG_WORN, slot)
            if condition <= LOW_REPAIR then
                n = n + 1
                if condition < lowest then lowest = condition end
            end
        end
    end
    return n, lowest
end

local function ChargePercent(slot)
    if not IsItemChargeable(BAG_WORN, slot) then return nil end
    local charges, most = GetChargeInfoForItem(BAG_WORN, slot)
    if not most or most <= 0 then return nil end
    return math.floor(charges * 100 / most)
end

-- How many weapons are low on charge, and whether one of them is empty.
local function ChargeCount()
    local n, empty = 0, false
    for i = 1, #WEAPONS do
        local percent = ChargePercent(WEAPONS[i])
        if percent and percent <= LOW_CHARGE then
            n = n + 1
            if percent == 0 then empty = true end
        end
    end
    return n, empty
end

-- Weapons whose enchantment charge is at or below LOW_CHARGE: { { name, percent } }.
local function LowCharge()
    local list = {}
    for _, slot in ipairs(WEAPONS) do
        if IsItemChargeable(BAG_WORN, slot) then
            local charges, most = GetChargeInfoForItem(BAG_WORN, slot)
            if most and most > 0 then
                local percent = math.floor(charges * 100 / most)
                if percent <= LOW_CHARGE then
                    list[#list + 1] = { name = zo_strformat("<<1>>", GetItemName(BAG_WORN, slot)), percent = percent }
                end
            end
        end
    end
    return list
end

-- True when the next riding lesson can be bought now (and riding isn't maxed).
local function RidingReady()
    local inv, invMax, stamina, staminaMax, speed, speedMax = GetRidingStats()
    if inv >= invMax and stamina >= staminaMax and speed >= speedMax then return false end
    return GetTimeUntilCanBeTrained() == 0
end

------------------------------------------------------------------------------
-- The tiles
------------------------------------------------------------------------------
local function Tiles()
    local list = {}

    if not FurysInventoryLedger then
        list[#list + 1] = {
            id = "FurysCommandCenter.bag", name = "Bag almost full", order = 10,
            glyph = "EsoUI/Art/MainMenu/menuBar_inventory_up.dds",
            count = function()
                local free = BagFree()
                if free > LOW_BAG then return 0 end
                return 1, free == 0 and "bad" or "warn"   -- a light; the line and hover give the slots
            end,
            line = function()
                local free, size = BagFree()
                return string.format("%d of %d bag slots free", free, size)
            end,
            tip = function()
                local free = BagFree()
                return string.format("Lights up at %d free bag slots or fewer. Now: %d free. Click to open your inventory.", LOW_BAG, free)
            end,
            open = OpenScene("inventory"),
        }
    end

    list[#list + 1] = {
        id = "FurysCommandCenter.repair", name = "Gear needs repair", order = 20,
        glyph = "EsoUI/Art/Vendor/vendor_tabIcon_repair_up.dds",
        count = function()
            local n, lowest = RepairCount()
            if n == 0 then return 0 end
            return n, lowest == 0 and "bad" or "warn"
        end,
        line = function()
            local n = RepairCount()
            if n == 0 then return "Gear in good repair" end
            return string.format("%d %s at %d%% or less", n, Plural(n, "piece", "pieces"), LOW_REPAIR)
        end,
        tip = function()
            local worn = NeedRepair()
            if #worn == 0 then return string.format("Worn armor at %d%% condition or less. None right now.", LOW_REPAIR) end
            local lines = { "Needs repair:" }
            for _, item in ipairs(worn) do lines[#lines + 1] = string.format("%s: %d%%", item.name, item.condition) end
            return table.concat(lines, "\n")
        end,
        open = OpenScene("inventory"),
    }

    list[#list + 1] = {
        id = "FurysCommandCenter.charge", name = "Weapon charge low", order = 30,
        glyph = "EsoUI/Art/Inventory/inventory_tabIcon_weapons_up.dds",
        count = function()
            local n, empty = ChargeCount()
            if n == 0 then return 0 end
            return n, empty and "bad" or "warn"
        end,
        line = function()
            local n = ChargeCount()
            if n == 0 then return "Weapons charged" end
            return string.format("%d %s at %d%% charge or less", n, Plural(n, "weapon", "weapons"), LOW_CHARGE)
        end,
        tip = function()
            local low = LowCharge()
            if #low == 0 then return string.format("Weapon enchantments at %d%% charge or less, on both bars. None right now.", LOW_CHARGE) end
            local lines = { "Charge low:" }
            for _, item in ipairs(low) do lines[#lines + 1] = string.format("%s: %d%%", item.name, item.percent) end
            lines[#lines + 1] = "Recharge with a soul gem from your inventory."
            return table.concat(lines, "\n")
        end,
        open = OpenScene("inventory"),
    }

    list[#list + 1] = {
        id = "FurysCommandCenter.mail", name = "Unread mail", order = 40,
        glyph = "EsoUI/Art/MainMenu/menuBar_mail_up.dds",
        count = function() return GetNumUnreadMail(), "good" end,
        line = function()
            local n = GetNumUnreadMail()
            if n == 0 then return "No unread mail" end
            return string.format("%d unread %s", n, Plural(n, "mail", "mails"))
        end,
        tip = "Mail you haven't opened yet. Click to open your mail.",
        open = OpenScene("mailInbox"),
    }

    if not FurysCharacterTracker then
        list[#list + 1] = {
            id = "FurysCommandCenter.riding", name = "Riding lesson ready", order = 60,
            glyph = "EsoUI/Art/Collections/Random_AnyMount.dds",
            count = function() return RidingReady() and 1 or 0, "warn" end,
            line = function() return RidingReady() and "Riding lesson ready" or "No riding lesson yet" end,
            tip = "This character can take its next riding lesson at a stablemaster.",
        }
        list[#list + 1] = {
            id = "FurysCommandCenter.skillPoints", name = "Skill points to spend", order = 70,
            glyph = "EsoUI/Art/MainMenu/menuBar_skills_up.dds",
            count = function() return GetAvailableSkillPoints(), "warn" end,
            line = function()
                local n = GetAvailableSkillPoints()
                if n == 0 then return "Every skill point spent" end
                return string.format("%d skill %s to spend", n, Plural(n, "point", "points"))
            end,
            tip = "Skill points this character hasn't spent yet. Click to open Skills.",
            open = OpenScene("skills"),
        }
    end
    return list
end

-- Registers the Command Center's own card and its tiles, once every addon has loaded (so the
-- "already covered by another Fury addon" check sees them all).
function CC.RegisterBuiltin()
    if CC.addons[NAME] then return end
    CC:RegisterAddon({
        name = NAME, glyph = CC.Theme.GLYPH, builtin = true,
        about = "Built-in tiles that need no other addon. Pick them in Settings > Addons > Fury's Command Center.",
        -- 1.0.27: "open" is the Command Center window (the Bridge), as every other addon's open is
        -- its window; the settings stay behind the gear and right-click
        open = function() CC.OpenView("bridge") end,
        settings = function() CC.OpenSettings() end,
    })
    for _, tile in ipairs(Tiles()) do
        tile.addon = NAME
        tile.builtin = true
        CC:RegisterTile(tile)
    end
end
