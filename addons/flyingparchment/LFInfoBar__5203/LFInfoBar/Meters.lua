--[[
Copyright (C) 2026 flyingparchment

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
--]]

local white = { 0.92, 0.94, 0.96 }
local green = { 0.52, 0.89, 0.69 }
local amber = { 1.00, 0.79, 0.39 }
local red = { 1.00, 0.46, 0.42 }
local grey = { 0.48, 0.51, 0.55 }

local function conditionColour(percent, low, warning)
    if percent < low then
        return red
    elseif percent < warning then
        return amber
    end
    return green
end

local function server()
    local world = GetWorldName()
    if world == "PTS" then
        return "PTS", red
    elseif world == "EU Megaserver" then
        return "Live EU", green
    elseif world == "NA Megaserver" then
        return "Live NA", green
    end
    return "—", grey
end

-- These are the three signal-bar textures used by ESO's latency meter.
local latencyWeakIcon = "/esoui/art/campaign/campaignbrowser_lowpop.dds"
local latencyMediumIcon = "/esoui/art/campaign/campaignbrowser_medpop.dds"
local latencyStrongIcon = "/esoui/art/campaign/campaignbrowser_hipop.dds"

local function latency()
    local ping = GetLatency()
    if ping <= 0 then
        return "— ms", grey, latencyWeakIcon
    end
    local colour, icon = green, latencyStrongIcon
    if ping >= 250 then
        colour, icon = red, latencyWeakIcon
    elseif ping >= 120 then
        colour, icon = amber, latencyMediumIcon
    end
    return ("%d ms"):format(ping), colour, icon
end

local function fps()
    local rate = GetFramerate()
    if rate <= 0 then
        return "— fps", grey
    end
    return ("%.0f fps"):format(rate), conditionColour(rate, 25, 40)
end

local function memory()
    return ("%.0f MiB"):format(collectgarbage("count") / 1024), white
end

local clockSecond, clockSecondStart

local function clock(settings)
    local seconds = GetSecondsSinceMidnight()
    local hour = math.floor(seconds / 3600)
    local hour12 = (hour + 11) % 12 + 1
    local values = {
        HH = ("%02d"):format(hour),
        H = tostring(hour),
        hh = ("%02d"):format(hour12),
        h = tostring(hour12),
        m = ("%02d"):format(math.floor(seconds / 60) % 60),
        s = ("%02d"):format(seconds % 60),
        A = hour < 12 and "AM" or "PM",
        a = hour < 12 and "am" or "pm",
    }
    local pattern = settings.clockFormat
    if pattern:find("xy", 1, true) then
        local now = GetFrameTimeMilliseconds()
        if clockSecond ~= seconds then
            clockSecond, clockSecondStart = seconds, now
        end
        values.xy = ("%03d"):format(math.min(999, now - clockSecondStart))
    end

    local result = {}
    local index = 1
    while index <= #pattern do
        local pair = values[pattern:sub(index, index + 1)]
        if pair and index < #pattern then
            result[#result + 1] = pair
            index = index + 2
        else
            local character = pattern:sub(index, index)
            result[#result + 1] = values[character] or character
            index = index + 1
        end
    end
    return table.concat(result), white
end

local function riding()
    local capacity, maxCapacity, stamina, maxStamina, speed, maxSpeed = GetRidingStats()
    if capacity >= maxCapacity and stamina >= maxStamina and speed >= maxSpeed then
        return
    end
    local milliseconds = GetTimeUntilCanBeTrained()
    if milliseconds <= 0 then
        return "Train now", green
    end
    local remainingMinutes = math.ceil(milliseconds / 60000)
    return ("%02d:%02d"):format(math.floor(remainingMinutes / 60), remainingMinutes % 60), white
end

local function armour()
    local total, count = 0, 0
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            total = total + GetItemCondition(BAG_WORN, slot)
            count = count + 1
        end
    end
    if count == 0 then
        return "—", grey
    end
    local percent = total / count
    return ("%d%%"):format(math.floor(percent)), conditionColour(percent, 15, 40)
end

local genericWeapon = "/esoui/art/progression/icon_1handplusrune.dds"
local weaponSlots = {
    [ACTIVE_WEAPON_PAIR_MAIN] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_POISON },
    [ACTIVE_WEAPON_PAIR_BACKUP] = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF, EQUIP_SLOT_BACKUP_POISON },
}

local function readWeapon(hand)
    return function(settings)
        local slots = weaponSlots[GetActiveWeaponPairInfo()]
        if not slots then
            return
        end
        local slot = slots[hand]
        if not HasItemInSlot(BAG_WORN, slot) then
            return
        end
        local charges, maximum = GetChargeInfoForItem(BAG_WORN, slot)
        local percent = maximum > 0 and 100 * charges / maximum
        local colour = percent and conditionColour(percent, 10, 25) or grey
        if settings.poisonTint then
            local count, capacity = GetSlotStackSize(BAG_WORN, slots[3])
            if count > 0 and capacity > 0 then
                colour = conditionColour(100 * count / capacity, 10, 25)
            end
        end
        local text = settings.weaponChargePercent and percent and ("%d%%"):format(math.floor(percent)) or ""
        return text, colour
    end
end

local function bags()
    local used, capacity = GetNumBagUsedSlots(BAG_BACKPACK), GetBagSize(BAG_BACKPACK)
    if capacity <= 0 then
        return "—/—", grey
    end
    local colour = white
    if used >= capacity then
        colour = red
    elseif capacity - used <= 10 or used / capacity >= 0.80 then
        colour = amber
    end
    return ("%d/%d"):format(used, capacity), colour
end

local function gems()
    local level = GetUnitEffectiveLevel("player")
    local _, filledIcon, filled = GetSoulGemInfo(SOUL_GEM_TYPE_FILLED, level, true)
    local _, _, empty = GetSoulGemInfo(SOUL_GEM_TYPE_EMPTY, level, true)
    if filledIcon == "" or filledIcon == "/esoui/art/icons/icon_missing.dds" then
        filledIcon = nil
    end
    return ("%d/%d"):format(filled, empty), filled > 0 and white or red, filledIcon
end

local function gold()
    local carried = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)
    return ZO_CommaDelimitNumber(carried), amber
end

LFInfoBar.meters = {
    { id = "server", group = "server", row = 1, read = server },
    {
        id = "latency", group = "performance", row = 1, minWidth = 46, read = latency,
        icon = latencyWeakIcon, tintIcon = true, tintLabel = true,
    },
    { id = "fps", group = "performance", row = 1, minWidth = 42, read = fps },
    {
        id = "clock", group = "clock", row = 1, minWidth = 38, read = clock,
        icon = "/esoui/art/miscellaneous/gamepad/gp_icon_timer32.dds",
    },
    { id = "memory", group = "performance", row = 1, minWidth = 56, read = memory },
    {
        id = "riding", group = "riding", row = 2, read = riding,
        icon = "/esoui/art/mounts/tabicon_mounts_up.dds",
    },
    {
        id = "armour", group = "equipment", row = 2, read = armour,
        icon = "/esoui/art/progression/progression_indexicon_armor_up.dds",
    },
    {
        id = "mainHand", setting = "weapons", group = "equipment", row = 2,
        icon = genericWeapon, tintIcon = true, read = readWeapon(1),
    },
    {
        id = "offHand", setting = "weapons", group = "equipment", row = 2,
        icon = genericWeapon, tintIcon = true, read = readWeapon(2),
    },
    {
        id = "bags", group = "backpack", row = 2, read = bags,
        icon = "/esoui/art/inventory/inventory_tabicon_misc_up.dds",
    },
    {
        id = "gems", group = "backpack", row = 2, read = gems,
        icon = "/esoui/art/icons/soulgem_001_empty.dds",
    },
    {
        id = "gold", group = "gold", row = 2, read = gold,
        icon = "/esoui/art/currency/currency_gold.dds", iconSize = 16,
    },
}
