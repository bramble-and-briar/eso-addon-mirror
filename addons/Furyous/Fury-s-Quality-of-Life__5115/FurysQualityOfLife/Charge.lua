-- Fury's Quality of Life - auto charge weapons with soul gems. Idea from Auto Recharge (and repair) by
-- XanDDemoX and Baertram (credited in the README and ESOUI page). Our own code. When an enchanted
-- weapon you have on (front bar or back bar) drops to the charge you pick (20% unless you change it),
-- it is charged with a filled soul gem from your bag.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Charge"
local LATER_NAME = QOL.name .. "ChargeLater"
local SETTING_MS = 3000         -- after a setting change, wait this long after the last one (slider drags)
local BUSY_MS = 2000           -- after a charge, let the game catch up before looking again
local ANSWER_MS = 1000         -- the server has answered by then: chat says what was really charged

local WEAPON_SLOTS = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

local busyUntil = 0
local warnedOut = false

local function WhereOk()
    return QOL.SV().chargeWhere == "always" or QOL.InInstance()
end

-- Crown soul gems come from the Crown Store, crown crates and rewards. The name check is a
-- fallback for the English game in case a reward gem is not marked as a Crown Store item.
local function IsCrown(slot)
    if IsItemFromCrownStore(BAG_BACKPACK, slot) or IsItemFromCrownCrate(BAG_BACKPACK, slot) then
        return true
    end
    return zo_strfind(zo_strlower(GetItemName(BAG_BACKPACK, slot)), "crown", 1, true) ~= nil
end

-- The filled soul gems in the bag: Crown ones, and the ordinary ones with their tier and count.
local function Gems()
    local crown, plain = {}, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsItemSoulGem(SOUL_GEM_TYPE_FILLED, BAG_BACKPACK, slot) then
            local _, stack = GetItemInfo(BAG_BACKPACK, slot)
            local gem = { slot = slot, count = stack, tier = GetSoulGemItemInfo(BAG_BACKPACK, slot) }
            if IsCrown(slot) then
                gem.crown = true
                crown[#crown + 1] = gem
            else
                plain[#plain + 1] = gem
            end
        end
    end
    table.sort(plain, function(a, b) return a.tier < b.tier end)
    return crown, plain
end

local function CountGems(list)
    local n = 0
    for _, gem in ipairs(list) do n = n + gem.count end
    return n
end

-- Worn weapons at or below the chosen charge: list of slots, and the lowest charge in %.
local function ToCharge()
    local limit = QOL.SV().chargeAt
    local list, lowest = {}, 100
    for _, slot in ipairs(WEAPON_SLOTS) do
        local charges, maxCharges = 0, 0
        if IsItemChargeable(BAG_WORN, slot) then
            charges, maxCharges = GetChargeInfoForItem(BAG_WORN, slot)
        end
        local percent = maxCharges > 0 and zo_floor(charges * 100 / maxCharges)
        if percent and percent <= limit then
            list[#list + 1] = slot
            lowest = math.min(lowest, percent)
        end
    end
    return list, lowest
end

-- From one list of gems: the smallest one that fills this weapon, or else the best one there is.
local function PickFrom(list, slot)
    local charges, maxCharges = GetChargeInfoForItem(BAG_WORN, slot)
    local missing = maxCharges - charges
    local best
    for _, gem in ipairs(list) do
        if gem.count > 0 then
            best = gem
            if GetAmountSoulGemWouldChargeItem(BAG_WORN, slot, BAG_BACKPACK, gem.slot) >= missing then
                return gem
            end
        end
    end
    return best
end

local function PickGem(crown, plain, slot)
    if QOL.SV().chargeCrownFirst then
        return PickFrom(crown, slot) or PickFrom(plain, slot)
    end
    return PickFrom(plain, slot) or PickFrom(crown, slot)
end

function QOL.OutOfGemsAlert()
    QOL.Alert(GetString(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS), QOL.SV().chargeSound, 1000, "bad")
end

local function WarnOut(lowest)
    if warnedOut or not QOL.SV().chargeWarn then return end
    warnedOut = true
    QOL.OutOfGemsAlert()
    QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_A_WEAPON_IS_DOWN_TO_NO_FILLED_SOUL_GEMS), tostring(lowest)), "charge", "imp")
end

local function WornId(slot) return Id64ToString(GetItemUniqueId(BAG_WORN, slot)) end

-- Says which of the weapons a gem was used on have more charge now. done = list of { slot, uid, before, crown }.
local function SayCharged(done)
    local charged, usedCrown = 0, 0
    for _, weapon in ipairs(done) do
        if WornId(weapon.slot) == weapon.uid and (GetChargeInfoForItem(BAG_WORN, weapon.slot)) > weapon.before then
            charged = charged + 1
            if weapon.crown then usedCrown = usedCrown + 1 end
        end
    end
    if charged == 0 then return end
    local ids = usedCrown == charged
        and { SI_FURYSQUALITYOFLIFE_CHARGED_1_WEAPON_WITH_CROWN_SOUL_GEMS,
            SI_FURYSQUALITYOFLIFE_CHARGED_N_WEAPONS_WITH_CROWN_SOUL_GEMS }
        or usedCrown > 0
            and { SI_FURYSQUALITYOFLIFE_CHARGED_1_WEAPON_WITH_SOUL_GEMS_CROWN_TOO,
                SI_FURYSQUALITYOFLIFE_CHARGED_N_WEAPONS_WITH_SOUL_GEMS_CROWN_TOO }
        or { SI_FURYSQUALITYOFLIFE_CHARGED_1_WEAPON_WITH_SOUL_GEMS, SI_FURYSQUALITYOFLIFE_CHARGED_N_WEAPONS_WITH_SOUL_GEMS }
    local crown, plain = Gems()
    local plainLeft, crownLeft = tostring(CountGems(plain)), tostring(CountGems(crown))
    if charged == 1 then
        QOL.Msg(zo_strformat(GetString(ids[1]), plainLeft, crownLeft), "charge", "minor")
    else
        QOL.Msg(zo_strformat(GetString(ids[2]), tostring(charged), plainLeft, crownLeft), "charge", "minor")
    end
end

local function Run()
    local sv = QOL.SV()
    if not sv.chargeWeapons or not WhereOk() then return end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return end
    if GetGameTimeMilliseconds() < busyUntil then return end
    local weapons, lowest = ToCharge()
    if #weapons == 0 then return end
    local crown, plain = Gems()
    if #crown == 0 and #plain == 0 then
        WarnOut(lowest)
        return
    end
    warnedOut = false
    local done = {}
    for _, slot in ipairs(weapons) do
        local gem = PickGem(crown, plain, slot)
        if not gem then break end
        local before = GetChargeInfoForItem(BAG_WORN, slot)
        done[#done + 1] = { slot = slot, uid = WornId(slot), before = before, crown = gem.crown }
        ChargeItemWithSoulGem(BAG_WORN, slot, BAG_BACKPACK, gem.slot)
        gem.count = gem.count - 1
    end
    busyUntil = GetGameTimeMilliseconds() + BUSY_MS
    if #done > 0 then zo_callLater(function() SayCharged(done) end, ANSWER_MS) end
    if #done < #weapons then WarnOut(lowest) end
end

-- Turned on in the settings: say once in chat when "Instances only" means nothing happens here.
function QOL.ChargeSwitched()
    QOL.RefreshCharge()
    local sv = QOL.SV()
    if sv.chargeWeapons and not WhereOk() then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_IS_ON_FOR_INSTANCES))
    end
end

-- /qol chargedebug: each weapon's charge, the soul gems found, and what Auto charge does now.
function QOL.ChargeDebug()
    local sv = QOL.SV()
    local names = {
        [EQUIP_SLOT_MAIN_HAND] = "Front bar main hand", [EQUIP_SLOT_OFF_HAND] = "Front bar off hand",
        [EQUIP_SLOT_BACKUP_MAIN] = "Back bar main hand", [EQUIP_SLOT_BACKUP_OFF] = "Back bar off hand",
    }
    QOL.Msg("Auto charge: " .. (sv.chargeWeapons and "on" or "off") .. ", where: " ..
        (sv.chargeWhere == "always" and "everywhere" or "instances only") .. " (you are " ..
        (QOL.InInstance() and "in" or "not in") .. " an instance), charge at " .. sv.chargeAt .. "% or less, Crown soul gems first: " ..
        (sv.chargeCrownFirst and "on" or "off") .. ".")
    for _, slot in ipairs(WEAPON_SLOTS) do
        if HasItemInSlot(BAG_WORN, slot) then
            local charges, maxCharges = GetChargeInfoForItem(BAG_WORN, slot)
            local state
            if not IsItemChargeable(BAG_WORN, slot) or maxCharges == 0 then
                state = "has no enchantment to charge"
            else
                state = charges .. " of " .. maxCharges .. " charges (" .. zo_floor(charges * 100 / maxCharges) .. "%)"
            end
            QOL.Msg(names[slot] .. ": " .. GetItemName(BAG_WORN, slot) .. ", " .. state .. ".")
        end
    end
    local crown, plain = Gems()
    QOL.Msg("Filled soul gems in your bag: " .. CountGems(plain) .. " ordinary, " .. CountGems(crown) .. " Crown.")
    for _, gem in ipairs(plain) do
        QOL.Msg("  " .. GetItemName(BAG_BACKPACK, gem.slot) .. " x" .. gem.count .. " (tier " .. gem.tier .. ")")
    end
    for _, gem in ipairs(crown) do
        QOL.Msg("  " .. GetItemName(BAG_BACKPACK, gem.slot) .. " x" .. gem.count .. " (Crown)")
    end
    local weapons = ToCharge()
    local reason
    if not sv.chargeWeapons then
        reason = "Auto charge is turned off."
    elseif not WhereOk() then
        reason = "Auto charge is set to instances only and you are not in one. Pick Everywhere under Where to charge to charge here."
    elseif IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then
        reason = "You are in combat or dead: it charges once that is over."
    elseif #weapons == 0 then
        reason = "No weapon is at " .. sv.chargeAt .. "% or less."
    elseif #crown == 0 and #plain == 0 then
        reason = "A weapon needs a charge, but you have no filled soul gems in your bag."
    else
        reason = #weapons .. " weapon(s) need a charge: charging now."
        busyUntil = 0
        Run()
    end
    QOL.Msg(reason)
end

-- Several events can come at once (every hit can use a charge): look once, shortly after.
-- In a fight nothing can happen anyway; the end of the fight looks again.
local function RunSoon()
    if IsUnitInCombat("player") then return end
    EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
    EVENT_MANAGER:RegisterForUpdate(LATER_NAME, 500, function()
        EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
        Run()
    end)
end

-- The charge level or "Where to charge" changed: look once, 3 seconds after the last change, so a
-- weapon already at 0% (it uses no charges, so no event comes) is charged without firing mid-drag.
function QOL.ChargeSettingChanged()
    if not QOL.SV().chargeWeapons then return end
    EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
    EVENT_MANAGER:RegisterForUpdate(LATER_NAME, SETTING_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
        Run()
    end)
end

local function OnCombatState(_, inCombat)
    if not inCombat then RunSoon() end
end

local function OnActivated()
    warnedOut = false
    local sv = QOL.SV()
    -- arriving in a dungeon, trial, arena, the Endless Archive or a battleground with enchanted
    -- weapons and no filled soul gems at all
    if sv.chargeWarn and QOL.InInstance() then
        local hasEnchant = false
        for _, slot in ipairs(WEAPON_SLOTS) do
            if IsItemChargeable(BAG_WORN, slot) then hasEnchant = true end
        end
        local crown, plain = Gems()
        if hasEnchant and #crown == 0 and #plain == 0 then
            zo_callLater(function()
                QOL.OutOfGemsAlert()
                QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_YOU_HAVE_NO_FILLED_SOUL_GEMS))
            end, 6500)   -- after the out of kits warning, so the two don't overlap
        end
    end
    RunSoon()
end

function QOL.RefreshCharge()
    EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ALIVE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_REINCARNATED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    if not QOL.SV().chargeWeapons then return end
    -- anything that changes what you have on: a charge used up, a weapon swapped in
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, RunSoon)
    EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ALIVE, RunSoon)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_REINCARNATED, RunSoon)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnActivated)
    RunSoon()
end

function QOL.InitCharge()
    QOL.RefreshCharge()
end
