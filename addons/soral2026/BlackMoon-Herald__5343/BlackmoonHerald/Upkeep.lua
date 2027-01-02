-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Upkeep of what you wear: soul gems for weapons that ran low, repair kits or a merchant for worn
-- armour, one warning when the poison on a weapon is nearly used up, and more poison from the bag.
--
-- One look a second. A thing has to be low at two looks in a row, so that the game, you or another
-- addon can be first. After each step the next one waits until the game shows its result.
local HUD = BlackmoonHerald
local EM = EVENT_MANAGER
local NAME = "BlackmoonHeraldUpkeep"

local LOW_CHARGE, LOW_CONDITION, FEW_POISONS = 0.1, 10, 5
local WAIT, TRIES = 3, 3 -- seconds for the game's answer, and how often something is tried
local CALM = 3 -- seconds after a fight, and of standing still, before a question comes
local SETTLE = 0.8 -- seconds before the buttons of a question work: E and the like were meant for the game
local NORMAL_GEM = 33271 -- the filled soul gem of the game world. Every other filled gem needs a yes.

local WEAPONS = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
local POISON_OF = { [EQUIP_SLOT_MAIN_HAND] = EQUIP_SLOT_POISON, [EQUIP_SLOT_OFF_HAND] = EQUIP_SLOT_POISON, [EQUIP_SLOT_BACKUP_MAIN] = EQUIP_SLOT_BACKUP_POISON, [EQUIP_SLOT_BACKUP_OFF] = EQUIP_SLOT_BACKUP_POISON }
local ARMOUR = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_OFF }

local things = {} -- what is low, by the item's own number: looks, at (last step), tries, failed, declined, agreed
local store -- while a merchant is open: { at, asked }
local restless = 0 -- when you last fought or moved

local function Now() return GetGameTimeSeconds() end
local function Id(slot) return Id64ToString(GetItemUniqueId(BAG_WORN, slot)) end
local function Name(bag, slot) return zo_strformat("<<C:1>>", GetItemName(bag, slot)) end

local function Low(kind, slot)
    if kind == "charge" then
        if not IsItemChargeable(BAG_WORN, slot) then return false end
        local charge, full = GetChargeInfoForItem(BAG_WORN, slot)
        return full ~= nil and full > 0 and charge / full < LOW_CHARGE
    end
    return DoesItemHaveDurability(BAG_WORN, slot) and GetItemCondition(BAG_WORN, slot) < LOW_CONDITION
end

-- The low things of one kind, each with its note. A shield can be on both lists.
local function Lows(kind, slots, look)
    local list = {}
    for _, slot in ipairs(slots) do
        if HasItemInSlot(BAG_WORN, slot) then
            local id = kind .. Id(slot)
            if Low(kind, slot) then
                local note = things[id] or { looks = 0, tries = 0 }
                things[id] = note
                if look then note.looks = note.looks + 1 end
                note.slot = slot
                list[#list + 1] = note
            else
                things[id] = nil
            end
        end
    end
    return list
end

local function Ready(note) return note.looks >= 2 and not note.failed and not (note.at and Now() - note.at < WAIT) end
local function Step(note)
    note.at, note.tries = Now(), note.tries + 1
end
-- The game had its time and the thing is still low: a few more tries, then no more until after a fight.
local function GiveUp(note)
    if note.tries >= TRIES and Now() - note.at >= WAIT then note.failed = true end
    return note.failed
end

-- What is in the bag -------------------------------------------------------------------------

local function IsNormalGem(slot)
    return IsItemSoulGem(SOUL_GEM_TYPE_FILLED, BAG_BACKPACK, slot) and GetItemId(BAG_BACKPACK, slot) == NORMAL_GEM
        and not IsItemFromCrownStore(BAG_BACKPACK, slot) and not IsItemFromCrownCrate(BAG_BACKPACK, slot)
end

-- A normal gem, a crown gem, and how many crown gems there are.
local function Gems()
    local normal, crown, count = nil, nil, 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsItemSoulGem(SOUL_GEM_TYPE_FILLED, BAG_BACKPACK, slot) then
            if IsNormalGem(slot) then
                normal = normal or slot
            else
                crown, count = crown or slot, count + GetSlotStackSize(BAG_BACKPACK, slot)
            end
        end
    end
    return normal, crown, count
end

-- For one piece: the smallest ordinary kit that repairs it fully, or else the one that repairs most.
-- Crown kits and group kits can't be put on one piece. They are used like a potion and repair all of it.
local function Kits(piece)
    local best, most, crown, group
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local kind = GetItemType(BAG_BACKPACK, slot)
        if kind == ITEMTYPE_CROWN_REPAIR then
            crown = crown or IsItemUsable(BAG_BACKPACK, slot) and slot or nil
        elseif kind == ITEMTYPE_GROUP_REPAIR then
            group = group or IsItemUsable(BAG_BACKPACK, slot) and slot or nil
        elseif kind ~= ITEMTYPE_AVA_REPAIR and IsItemNonCrownRepairKit(BAG_BACKPACK, slot) then
            local missing = 100 - GetItemCondition(BAG_WORN, piece)
            local amount = zo_min(GetAmountRepairKitWouldRepairItem(BAG_WORN, piece, BAG_BACKPACK, slot), missing)
            local tier = GetRepairKitTier(BAG_BACKPACK, slot)
            if amount > 0 and (not best or amount > most.amount or amount == most.amount and tier < most.tier) then
                best, most = slot, { amount = amount, tier = tier }
            end
        end
    end
    return best, crown or group
end

-- Questions ----------------------------------------------------------------------------------
-- The game's own small question window, in the look of keyboard or gamepad mode.

local DIALOG = "BLACKMOONHERALD_UPKEEP"
local question -- { yes, no, holds, at, pad }
local words = { "", "" } -- title and text, still there while the window fades

local function Settled() return question ~= nil and Now() - question.at >= SETTLE end

local function Close()
    question = nil
    ZO_Dialogs_ReleaseDialog(DIALOG)
end

-- choice: true, false, or nil when it went away without a button (Escape counts as a no).
local function Answer(choice)
    local asked = question
    if not asked then return end
    local settled = Settled()
    question = nil
    if not settled then return end -- too soon to have been read, so it comes again later
    if choice then
        asked.yes()
    elseif choice == false or not IsUnitInCombat("player") and not IsUnitDead("player") and asked.pad == HUD.IsPad() then
        asked.no()
    end
end

local registered
local function RegisterQuestion()
    registered = true
    ZO_Dialogs_RegisterCustomDialog(DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = function() return words[1] end },
        mainText = { text = function() return words[2] end },
        buttons = {
            { text = SI_DIALOG_YES, enabled = Settled, callback = HUD.Guarded("upkeepError", nil, function() Answer(true) end) },
            { text = SI_DIALOG_NO, enabled = Settled, callback = HUD.Guarded("upkeepError", nil, function() Answer(false) end) },
        },
        noChoiceCallback = HUD.Guarded("upkeepError", nil, function() Answer(nil) end),
    })
end

local function Wake()
    if not question then return end
    local dialog = ZO_Dialogs_FindDialog(DIALOG)
    if not dialog then return end
    if dialog.isGamepad then ZO_GenericGamepadDialog_RefreshKeybinds(dialog) else ZO_Dialogs_UpdateButtonVisibilityAndEnabledState(dialog) end
end

-- holds: false as soon as there is nothing left to ask. Returns whether the question is on the screen.
local function Ask(title, text, holds, yes, no)
    if not registered then RegisterQuestion() end
    words = { title, text }
    question = { holds = holds, yes = yes, no = no, at = Now(), pad = HUD.IsPad() }
    ZO_Dialogs_ShowPlatformDialog(DIALOG)
    if not ZO_Dialogs_IsShowing(DIALOG) then
        question = nil
        return false
    end
    zo_callLater(HUD.Guarded("upkeepError", nil, Wake), SETTLE * 1000 + 100)
    return true
end

-- In the game itself, not in a window, and with nothing going on.
local function IsCalm()
    return Now() - restless >= CALM and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")) and not IsInteracting() and not IsMounted()
end

-- Weapons --------------------------------------------------------------------------------------

-- The only place that uses a gem. A crown gem goes only into a weapon whose note carries the yes,
-- and that yes is gone before the gem is used.
local function Recharge(note, normal, crown)
    local gem = normal
    if not gem then
        if not crown or not note.agreed or Now() - note.agreed > 30 then return false end
        gem = crown
        note.tries = TRIES -- one yes, one gem: a crown gem is never tried a second time
    end
    note.agreed = nil
    Step(note)
    PlaySound(SOUNDS.INVENTORY_ITEM_APPLY_CHARGE)
    ChargeItemWithSoulGem(BAG_WORN, note.slot, BAG_BACKPACK, gem)
    return true
end

local function AskForCrown(notes, crown, count)
    while #notes > count do table.remove(notes) end
    local names = {}
    for i, note in ipairs(notes) do names[i] = Name(BAG_WORN, note.slot) end
    local one = #notes == 1
    local text = string.format("%s\n\n%s %s nearly without charge, and you have no normal soul gem left. You have %d crown soul gem%s.",
        one and "Do you want to use that crown soul gem?" or string.format("Do you want to use %d crown soul gems, one for each weapon?", #notes),
        table.concat(names, ", ", 1, zo_max(#names - 1, 1)) .. (one and "" or " and " .. names[#names]), one and "is" or "are", count, count == 1 and "" or "s")
    Ask("Crown soul gem", text, function()
        if not HUD.sv.recharge or Gems() then return false end
        for _, note in ipairs(notes) do if Low("charge", note.slot) then return true end end
        return false
    end, function()
        for _, note in ipairs(notes) do note.agreed = Now() end
        local normal, gem = Gems()
        if Low("charge", notes[1].slot) and things["charge" .. Id(notes[1].slot)] == notes[1] then Recharge(notes[1], normal, gem) end
    end, function()
        for _, note in ipairs(notes) do note.declined = true end
    end)
end

local function CheckWeapons(fighting)
    if not HUD.sv.recharge then return end
    local list = Lows("charge", WEAPONS, true)
    if #list == 0 then return end
    local normal, crown, count = Gems()
    local open = {}
    for _, note in ipairs(list) do
        if Ready(note) and not GiveUp(note) then
            if Recharge(note, normal, crown) then return end -- the next weapon at the next look
            -- While poison is on a weapon its enchantment sleeps and uses no charge.
            if not note.declined and not HasItemInSlot(BAG_WORN, POISON_OF[note.slot]) then open[#open + 1] = note end
        end
    end
    if crown and #open > 0 and not fighting and IsCalm() then AskForCrown(open, crown, count) end
end

-- Armour ---------------------------------------------------------------------------------------

-- One of the kits that repair everything. The game lets an addon use them only outside of a fight.
local function UseBigKit(slot, notes)
    if GetItemCooldownInfo(BAG_BACKPACK, slot) > 0 then return end
    for _, note in ipairs(notes) do Step(note) end
    CallSecureProtected("UseItem", BAG_BACKPACK, slot)
end

local function Costs()
    local sum = 0
    for _, slot in ipairs(ARMOUR) do
        if DoesItemHaveDurability(BAG_WORN, slot) then sum = sum + GetItemRepairCost(BAG_WORN, slot) end
    end
    return sum
end

local function AskMerchant()
    local cost, gold = Costs(), GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)
    if cost <= 0 then return end
    if cost > gold then
        store.asked = true
        HUD.Situation("repairGold", true, "Not enough gold to repair", string.format("Your armour needs %s gold", ZO_CommaDelimitNumber(cost)), "EsoUI/Art/Inventory/inventory_tabIcon_armor_up.dds")
        return
    end
    HUD.Situation("repairGold", false)
    local shown = Ask("Repair your armour", string.format("Do you want to repair everything you wear for %s gold?\n\nSomething you wear is below %d%%, and you have no repair kit for it.", ZO_CommaDelimitNumber(cost), LOW_CONDITION), function()
        return HUD.sv.repair and store ~= nil and #Lows("gear", ARMOUR) > 0
    end, function()
        if not store or not CanStoreRepair() or Costs() > cost then return end
        for _, slot in ipairs(ARMOUR) do
            if DoesItemHaveDurability(BAG_WORN, slot) and GetItemRepairCost(BAG_WORN, slot) > 0 then RepairItem(BAG_WORN, slot) end
        end
        PlaySound(SOUNDS.INVENTORY_ITEM_REPAIR)
    end, function() end)
    if shown then store.asked = true end
end

local function CheckArmour(fighting)
    if not HUD.sv.repair then return end
    local list = Lows("gear", ARMOUR, true)
    if #list == 0 then return end
    local waits, big = false, nil
    for _, note in ipairs(list) do
        if Ready(note) and not GiveUp(note) then
            local kit, large = Kits(note.slot)
            if kit then
                Step(note)
                PlaySound(SOUNDS.INVENTORY_ITEM_REPAIR)
                RepairItemWithRepairKit(BAG_WORN, note.slot, BAG_BACKPACK, kit)
                return
            end
            big = big or large
        elseif not note.failed then
            waits = true
        end
    end
    if waits then return end
    if big and not fighting then
        UseBigKit(big, list)
    elseif not big and store and not store.asked and Now() - store.at >= 1 and CanStoreRepair() then
        AskMerchant()
    end
end

-- Poison ---------------------------------------------------------------------------------------
-- The number is what is on the weapon. The game never refills from the bag by itself.

local POISONS = { { EQUIP_SLOT_POISON, "first" }, { EQUIP_SLOT_BACKUP_POISON, "second" } }
local seen = {} -- the poison last on each bar: link, name, count, and how much of it was in the bag
local empty = {} -- bars that ran out: at (last step), tries
local refused -- the game did not take a poison during a fight, so it waits for the end of the next ones

local function EachPoison(run)
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemEquipType(BAG_BACKPACK, slot) == EQUIP_TYPE_POISON then run(slot) end
    end
end

local function InBag(link)
    local sum = 0
    EachPoison(function(slot)
        if not link or GetItemLink(BAG_BACKPACK, slot) == link then sum = sum + GetSlotStackSize(BAG_BACKPACK, slot) end
    end)
    return sum
end

-- The same poison first, then one of the same name, then the strongest other one, those from the
-- crown store last. Never what is marked as junk, and nothing that would be bound by it.
local function NextPoison(last)
    local best, most
    EachPoison(function(slot)
        if IsItemJunk(BAG_BACKPACK, slot) or not IsEquipable(BAG_BACKPACK, slot) or ZO_InventorySlot_WillItemBecomeBoundOnEquip(BAG_BACKPACK, slot) then return end
        local rank = GetItemLink(BAG_BACKPACK, slot) == last.link and 3 or GetItemName(BAG_BACKPACK, slot) == last.name and 2
            or (IsItemFromCrownStore(BAG_BACKPACK, slot) or IsItemFromCrownCrate(BAG_BACKPACK, slot)) and 0 or 1
        local value = { rank, GetItemRequiredLevel(BAG_BACKPACK, slot) + GetItemRequiredChampionPoints(BAG_BACKPACK, slot), GetSlotStackSize(BAG_BACKPACK, slot) }
        for i = 1, 3 do
            if not best or value[i] > most[i] then
                best, most = slot, value
                return
            elseif value[i] < most[i] then
                return
            end
        end
    end)
    return best
end

local function Refill(slot, fighting)
    local note = empty[slot]
    if note.at and Now() - note.at < WAIT then return end
    if note.fought then -- tried in a fight, and the bar is still empty
        refused, note.fought = true, nil
        HUD.sv.poisonInFight = "refused"
    end
    if fighting and refused or IsLockedWeaponSlot(slot) then return end
    local poison = note.tries < TRIES and NextPoison(note.last)
    if not poison then
        if not fighting then empty[slot] = nil end
        return
    end
    note.at, note.fought = Now(), fighting
    if not fighting then note.tries = note.tries + 1 end
    RequestEquipItem(BAG_BACKPACK, poison, BAG_WORN, slot)
    return true
end

local function Warn(slot, bar, count)
    if count > FEW_POISONS then
        HUD.Situation("poison" .. slot, false)
    elseif count > 0 then
        local more = InBag() == 0 and ", and none in your bag" or HUD.sv.poisonRefill and ". More from your bag follows" or ""
        HUD.Situation("poison" .. slot, true, "Your poison is nearly used up", string.format("%d left on your %s bar%s", count, bar, more), "EsoUI/Art/CharacterWindow/gearSlot_poison.dds")
    end
end

local function CheckPoison(fighting)
    local busy = false -- one bar at a time, or both would reach for the same pile
    for _, entry in ipairs(POISONS) do
        local slot, bar = entry[1], entry[2]
        if HasItemInSlot(BAG_WORN, slot) then
            if empty[slot] and empty[slot].fought then HUD.sv.poisonInFight = "works" end
            empty[slot] = nil
            local count = GetSlotStackSize(BAG_WORN, slot)
            local link = GetItemLink(BAG_WORN, slot)
            seen[slot] = { link = link, name = GetItemName(BAG_WORN, slot), bag = count <= FEW_POISONS and InBag(link) or nil }
            if HUD.sv.poison then Warn(slot, bar, count) end
        else
            -- Used up, or taken off by hand? Then it lies in the bag now, and the bar stays empty.
            local last = seen[slot]
            seen[slot] = nil
            if last and last.bag and InBag(last.link) <= last.bag then empty[slot] = { tries = 0, last = last } end
            if not HUD.sv.poisonRefill then empty[slot] = nil end
            if empty[slot] and not busy then busy = Refill(slot, fighting) end
        end
    end
end

-- For the reminders in Info.lua: true when this is taken care of here, so nothing has to be said.
function HUD.UpkeepHandles(kind, slot)
    if not HUD.sv[kind == "charge" and "recharge" or "repair"] then return false end
    local note = things[kind .. Id(slot)]
    if note and note.failed then return false end
    local first, second
    if kind == "charge" then first, second = Gems() else first, second = Kits(slot) end
    return (first or second) ~= nil
end

local wasFighting
local function Look()
    if IsUnitDead("player") then
        if question then Close() end
        return
    end
    local fighting = IsUnitInCombat("player")
    if fighting or IsPlayerMoving() then restless = Now() end
    if wasFighting and not fighting then -- what the game refused in the fight gets another chance
        for _, note in pairs(things) do if note.failed then note.failed, note.tries = nil, 0 end end
    end
    wasFighting = fighting
    CheckPoison(fighting)
    if question and not ZO_Dialogs_IsShowing(DIALOG) then question = nil end
    if question then
        if fighting or not question.holds() then Close() end
        return
    end
    -- You may be choosing a gem or a kit yourself.
    if ZO_Dialogs_IsShowingDialog() or SCENE_MANAGER:IsShowing("soulGemItemChargerGamepad") or SCENE_MANAGER:IsShowing("repairGamepad") then return end
    CheckWeapons(fighting)
    if not question then CheckArmour(fighting) end
end

function HUD.InitUpkeep()
    HUD.sv.upkeepError = nil
    EM:RegisterForEvent(NAME, EVENT_OPEN_STORE, function() store = { at = Now() } end)
    EM:RegisterForEvent(NAME, EVENT_CLOSE_STORE, function() store = nil end)
    -- Some seconds after a loading screen, when the bag and the gear are known.
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        EM:UnregisterForUpdate(NAME)
        zo_callLater(function()
            EM:UnregisterForUpdate(NAME)
            EM:RegisterForUpdate(NAME, 1000, HUD.Guarded("upkeepError", NAME, Look))
        end, 4000)
    end)
end

local function Turn(key, text)
    HUD.sv[key] = not HUD.sv[key]
    HUD.Print(string.format("Blackmoon Herald: %s is %s.", text, HUD.sv[key] and "on" or "off"))
end
function HUD.OnRechargeCommand() Turn("recharge", "recharging your weapons") end
function HUD.OnRepairCommand() Turn("repair", "repairing your armour") end
function HUD.OnPoisonCommand() Turn("poison", "the poison warning") end
function HUD.OnPoisonRefillCommand() Turn("poisonRefill", "refilling poison") end
