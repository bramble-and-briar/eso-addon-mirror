-- Built-in tiles: things worth knowing that need no other addon. They sit on the Command Center's own
-- card and all start turned off: pick the ones you want in Settings > Addons > Fury's Command Center.
-- Each reads the game directly, for the character you are on, and is cheap to count.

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
    return function() MAIN_MENU_KEYBOARD:ShowScene(name) end
end

-- What each tile reads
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

-- The same two answers as plain numbers, for the tile's count and line (asked every few seconds). The
-- lists with names above and below are only built for the hover text. How many worn pieces need
-- repair, and the lowest condition among them.
local function RepairCount()
    local n, lowest = 0, 100
    for i = 1, #WORN_ARMOR do
        local slot = WORN_ARMOR[i]
        local condition = DoesItemHaveDurability(BAG_WORN, slot) and GetItemCondition(BAG_WORN, slot)
        if condition and condition <= LOW_REPAIR then
            n = n + 1
            if condition < lowest then lowest = condition end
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
            local percent = most and most > 0 and math.floor(charges * 100 / most)
            if percent and percent <= LOW_CHARGE then
                list[#list + 1] = { name = zo_strformat("<<1>>", GetItemName(BAG_WORN, slot)), percent = percent }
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

-- Currencies with a cap. Past the cap new ones are lost, so the tile lights at NEAR_CAP of what you
-- can hold (red at the cap). Event tickets became trade bars.
local CAPPED = { CURT_TRANSMUTE_CRYSTALS, CURT_TRADE_BARS }
local NEAR_CAP = 0.9

-- { { name, have, most, full } } for each capped currency at or past NEAR_CAP.
local function NearCap()
    local list = {}
    for _, currency in ipairs(CAPPED) do
        local where = GetCurrencyPlayerStoredLocation(currency)
        local most = GetMaxPossibleCurrency(currency, where)
        local have = GetCurrencyAmount(currency, where)
        if most > 0 and have >= most * NEAR_CAP then
            list[#list + 1] = { name = zo_strformat("<<C:1>>", GetCurrencyName(currency, false, false)), have = have, most = most,
                full = have >= most }
        end
    end
    return list
end

local function CapLine(item)
    return zo_strformat(GetString(SI_FURYSCOMMANDCENTER_CAP_LINE), item.name, LibFury.Num(item.have), LibFury.Num(item.most))
end

local function BagTile(list)
    if not FurysInventoryLedger then
        list[#list + 1] = {
            id = "FurysCommandCenter.bag", name = GetString(SI_FURYSCOMMANDCENTER_BAG_ALMOST_FULL), order = 10,
            glyph = "EsoUI/Art/MainMenu/menuBar_inventory_up.dds",
            count = function()
                local free = BagFree()
                if free > LOW_BAG then return 0 end
                return 1, free == 0 and "bad" or "warn"   -- a light; the line and hover give the slots
            end,
            line = function()
                local free, size = BagFree()
                return string.format(GetString(SI_FURYSCOMMANDCENTER_OF_BAG_SLOTS_FREE), free, size)
            end,
            tip = function()
                local free = BagFree()
                return string.format(GetString(SI_FURYSCOMMANDCENTER_LIGHTS_UP_AT_FREE_BAG_SLOTS), LOW_BAG, free)
            end,
            open = OpenScene("inventory"),
        }
    end
end

local function RepairTile(list)
    list[#list + 1] = {
        id = "FurysCommandCenter.repair", name = GetString(SI_FURYSCOMMANDCENTER_GEAR_NEEDS_REPAIR), order = 20,
        glyph = "EsoUI/Art/Vendor/vendor_tabIcon_repair_up.dds",
        count = function()
            local n, lowest = RepairCount()
            if n == 0 then return 0 end
            return n, lowest == 0 and "bad" or "warn"
        end,
        line = function()
            local n = RepairCount()
            if n == 0 then return GetString(SI_FURYSCOMMANDCENTER_GEAR_IN_GOOD_REPAIR) end
            return string.format(Plural(n, GetString(SI_FURYSCOMMANDCENTER_N_PIECE_AT_OR_LESS),
                    GetString(SI_FURYSCOMMANDCENTER_N_PIECES_AT_OR_LESS)),
                n, LOW_REPAIR)
        end,
        tip = function()
            local worn = NeedRepair()
            if #worn == 0 then
                return string.format(GetString(SI_FURYSCOMMANDCENTER_WORN_ARMOR_AT_CONDITION_OR_LESS), LOW_REPAIR)
            end
            local lines = { GetString(SI_FURYSCOMMANDCENTER_NEEDS_REPAIR) }
            for _, item in ipairs(worn) do lines[#lines + 1] = string.format("%s: %d%%", item.name, item.condition) end
            return table.concat(lines, "\n")
        end,
        open = OpenScene("inventory"),
    }
end

local function ChargeTile(list)
    list[#list + 1] = {
        id = "FurysCommandCenter.charge", name = GetString(SI_FURYSCOMMANDCENTER_WEAPON_CHARGE_LOW), order = 30,
        glyph = "EsoUI/Art/Inventory/inventory_tabIcon_weapons_up.dds",
        count = function()
            local n, empty = ChargeCount()
            if n == 0 then return 0 end
            return n, empty and "bad" or "warn"
        end,
        line = function()
            local n = ChargeCount()
            if n == 0 then return GetString(SI_FURYSCOMMANDCENTER_WEAPONS_CHARGED) end
            return string.format(Plural(n, GetString(SI_FURYSCOMMANDCENTER_N_WEAPON_AT_CHARGE_OR_LESS),
                    GetString(SI_FURYSCOMMANDCENTER_N_WEAPONS_AT_CHARGE_OR_LESS)),
                n, LOW_CHARGE)
        end,
        tip = function()
            local low = LowCharge()
            if #low == 0 then
                return string.format(GetString(SI_FURYSCOMMANDCENTER_WEAPON_ENCHANTMENTS_AT_CHARGE_OR_LESS), LOW_CHARGE)
            end
            local lines = { GetString(SI_FURYSCOMMANDCENTER_CHARGE_LOW) }
            for _, item in ipairs(low) do lines[#lines + 1] = string.format("%s: %d%%", item.name, item.percent) end
            lines[#lines + 1] = GetString(SI_FURYSCOMMANDCENTER_RECHARGE_WITH_A_SOUL_GEM_FROM)
            return table.concat(lines, "\n")
        end,
        open = OpenScene("inventory"),
    }
end

local function MailTile(list)
    list[#list + 1] = {
        id = "FurysCommandCenter.mail", name = GetString(SI_FURYSCOMMANDCENTER_UNREAD_MAIL), order = 40,
        glyph = "EsoUI/Art/MainMenu/menuBar_mail_up.dds",
        count = function() return GetNumUnreadMail(), "good" end,
        line = function()
            local n = GetNumUnreadMail()
            if n == 0 then return GetString(SI_FURYSCOMMANDCENTER_NO_UNREAD_MAIL) end
            return string.format(Plural(n, GetString(SI_FURYSCOMMANDCENTER_N_UNREAD_MAIL), GetString(SI_FURYSCOMMANDCENTER_N_UNREAD_MAILS)),
                n)
        end,
        tip = GetString(SI_FURYSCOMMANDCENTER_MAIL_YOU_HAVEN_T_OPENED_YET),
        open = OpenScene("mailInbox"),
    }
end

-- A currency close to the most you can hold.
local function CapTile(list)
    list[#list + 1] = {
        id = "FurysCommandCenter.currencyCap", name = GetString(SI_FURYSCOMMANDCENTER_CAP_NAME), order = 50,
        glyph = GetCurrencyKeyboardIcon(CURT_TRANSMUTE_CRYSTALS),
        count = function()
            local list = NearCap()
            if #list == 0 then return 0 end
            local full = false
            for _, item in ipairs(list) do if item.full then full = true end end
            return #list, full and "bad" or "warn"
        end,
        line = function()
            local list = NearCap()
            if #list == 0 then return GetString(SI_FURYSCOMMANDCENTER_CAP_NONE) end
            local parts = {}
            for _, item in ipairs(list) do parts[#parts + 1] = CapLine(item) end
            return table.concat(parts, "; ")
        end,
        tip = function()
            return zo_strformat(GetString(SI_FURYSCOMMANDCENTER_CAP_TIP), GetCurrencyName(CAPPED[1], false, true),
                GetCurrencyName(CAPPED[2], false, true))
        end,
        open = OpenScene("inventory"),
    }
end

-- Riding and skill points; the Character Toolset has tiles of its own for these.
local function CharacterTiles(list)
    if not FurysCharacterTracker then
        list[#list + 1] = {
            id = "FurysCommandCenter.riding", name = GetString(SI_FURYSCOMMANDCENTER_RIDING_LESSON_READY), order = 60,
            glyph = "EsoUI/Art/Collections/Random_AnyMount.dds",
            count = function() return RidingReady() and 1 or 0, "warn" end,
            line = function() return RidingReady() and (GetString(SI_FURYSCOMMANDCENTER_RIDING_LESSON_READY))
                or GetString(SI_FURYSCOMMANDCENTER_NO_RIDING_LESSON_YET) end,
            tip = GetString(SI_FURYSCOMMANDCENTER_THIS_CHARACTER_CAN_TAKE_ITS_NEXT),
        }
        list[#list + 1] = {
            id = "FurysCommandCenter.skillPoints", name = GetString(SI_FURYSCOMMANDCENTER_SKILL_POINTS_TO_SPEND), order = 70,
            glyph = "EsoUI/Art/MainMenu/menuBar_skills_up.dds",
            count = function() return GetAvailableSkillPoints(), "warn" end,
            line = function()
                local n = GetAvailableSkillPoints()
                if n == 0 then return GetString(SI_FURYSCOMMANDCENTER_EVERY_SKILL_POINT_SPENT) end
                return string.format(Plural(n, GetString(SI_FURYSCOMMANDCENTER_N_SKILL_POINT_TO_SPEND),
                        GetString(SI_FURYSCOMMANDCENTER_N_SKILL_POINTS_TO_SPEND)),
                    n)
            end,
            tip = GetString(SI_FURYSCOMMANDCENTER_SKILL_POINTS_THIS_CHARACTER_HASN_T),
            open = OpenScene("skills"),
        }
    end
end

-- The tiles
local function Tiles()
    local list = {}
    BagTile(list)
    RepairTile(list)
    ChargeTile(list)
    MailTile(list)
    CapTile(list)
    CharacterTiles(list)
    return list
end

-- Registers the Command Center's own card and its tiles, once every addon has loaded (so the
-- "already covered by another Fury addon" check sees them all).
function CC.RegisterBuiltin()
    if CC.addons[NAME] then return end
    CC:RegisterAddon({
        name = NAME, glyph = CC.Theme.GLYPH, builtin = true,
        about = GetString(SI_FURYSCOMMANDCENTER_BUILT_IN_TILES_THAT_NEED_NO),
        -- "open" is the Command Center window (the Bridge), as every other addon's open is its window;
        -- the settings stay behind the gear and right-click
        open = function() CC.OpenView("bridge") end,
        settings = function() CC.OpenSettings() end,
    })
    for _, tile in ipairs(Tiles()) do
        tile.addon = NAME
        tile.builtin = true
        CC:RegisterTile(tile)
    end
end
