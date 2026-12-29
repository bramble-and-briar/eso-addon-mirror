local NAME="HavocBigPackRepair"
local EM=EVENT_MANAGER
local settings,active,readyAt,pending
local retry={}
local armor={EQUIP_SLOT_HEAD,EQUIP_SLOT_CHEST,EQUIP_SLOT_SHOULDERS,EQUIP_SLOT_HAND,EQUIP_SLOT_WAIST,EQUIP_SLOT_LEGS,EQUIP_SLOT_FEET}
local weapons={EQUIP_SLOT_MAIN_HAND,EQUIP_SLOT_OFF_HAND,EQUIP_SLOT_BACKUP_MAIN,EQUIP_SLOT_BACKUP_OFF}

local function tr(de,english) return HavocBigPackLocale.IsGerman() and de or english end
local function message(s) d("|cEFD08AHavocReparatur|r: "..s) end
local function safe()
    if not active or not IsPlayerActivated() or IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") or IsUnitDead("player") then return false end
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function available(slot,kind)
    local _,count=GetItemInfo(BAG_BACKPACK,slot)
    local root=HavocBigPackSettings and HavocBigPackSettings.Default and HavocBigPackSettings.Default[GetDisplayName()]
    local marks=root and root["$AccountWide"] and root["$AccountWide"].marked
    if marks and marks[tostring(GetItemId(BAG_BACKPACK,slot))] then return false end
    return count and count>0 and not IsItemPlayerLocked(BAG_BACKPACK,slot)
        and not IsItemStolen(BAG_BACKPACK,slot)
        and (not IsItemFromCrownStore(BAG_BACKPACK,slot) or (kind=="armor" and settings.allowCrown))
        and (not IsItemFromCrownCrate(BAG_BACKPACK,slot) or (kind=="armor" and settings.allowCrown))
end
local function value(kind,slot)
    if kind=="armor" then
        if not DoesItemHaveDurability(BAG_WORN,slot) then return nil end
        return GetItemCondition(BAG_WORN,slot),100
    end
    if not IsItemChargeable(BAG_WORN,slot) then return nil end
    local current,maximum=GetChargeInfoForItem(BAG_WORN,slot)
    if not current or not maximum or maximum<=0 then return nil end
    return current,maximum
end
local function chooseConsumable(kind,worn,need)
    local best,bestAmount,bestTier,bestCrown
    for slot=0,GetBagSize(BAG_BACKPACK)-1 do
        if available(slot,kind) then
            local amount,tier
            if kind=="armor" and IsItemRepairKit(BAG_BACKPACK,slot)
                and (IsItemNonCrownRepairKit(BAG_BACKPACK,slot) or settings.allowCrown) and IsItemNonGroupRepairKit(BAG_BACKPACK,slot) then
                amount=GetAmountRepairKitWouldRepairItem(BAG_WORN,worn,BAG_BACKPACK,slot)
                tier=GetRepairKitTier(BAG_BACKPACK,slot)
            elseif kind=="weapon" and IsItemSoulGem(SOUL_GEM_TYPE_FILLED,BAG_BACKPACK,slot) then
                amount=GetAmountSoulGemWouldChargeItem(BAG_WORN,worn,BAG_BACKPACK,slot)
                tier=GetSoulGemItemInfo(BAG_BACKPACK,slot)
            end
            if type(amount)=="number" and amount>0 then
                amount=math.min(need,amount)
                tier=tonumber(tier) or 999
                local crown=kind=="armor" and not IsItemNonCrownRepairKit(BAG_BACKPACK,slot)
                if not bestAmount or (bestCrown and not crown) or (bestCrown==crown and (amount>bestAmount or (amount==bestAmount and tier<bestTier))) then
                    best,bestAmount,bestTier,bestCrown=slot,amount,tier,crown
                end
            end
        end
    end
    return best
end
local function verify(now)
    if not pending then return false end
    local current=value(pending.kind,pending.slot)
    if current and current>pending.before then
        message(pending.name..tr(" repariert / aufgeladen."," repaired / recharged."))
        retry[pending.slot]=now+4000
        pending=nil
    elseif now>=pending.deadline then
        retry[pending.slot]=now+60000
        pending=nil
    end
    return true
end
local lastWarning=0
local function attempt(kind,slots,threshold,now)
    for _,slot in ipairs(slots) do
        if (retry[slot] or 0)<=now then
            local current,maximum=value(kind,slot)
            if current and maximum and current<maximum and current*100/maximum<=threshold then
                local bagSlot=chooseConsumable(kind,slot,maximum-current)
                if bagSlot~=nil and safe() then
                    pending={kind=kind,slot=slot,before=current,deadline=now+6000,name=GetItemName(BAG_WORN,slot)}
                    if kind=="armor" then
                        RepairItemWithRepairKit(BAG_WORN,slot,BAG_BACKPACK,bagSlot)
                    else
                        ChargeItemWithSoulGem(BAG_WORN,slot,BAG_BACKPACK,bagSlot)
                    end
                    return true
                end
                retry[slot]=now+15000
                if now>lastWarning then
                    lastWarning=now+120000
                    message(tr("Kein passendes freies Reparaturkit / kein gefuellter Seelenstein vorhanden.","No suitable unlocked repair kit / filled soul gem available."))
                end
            end
        end
    end
    return false
end
local function update()
    if not settings then return end
    local now=GetFrameTimeMilliseconds()
    if verify(now) then return end
    if not safe() or now<(readyAt or 0) then return end
    if settings.repair and attempt("armor",armor,settings.repairThreshold,now) then return end
    if settings.charge then attempt("weapon",weapons,settings.chargeThreshold,now) end
end
local function delay()
    readyAt=GetFrameTimeMilliseconds()+2500
end
local function init(_,name)
    if name~="HavocBigPack" then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    settings=ZO_SavedVars:NewAccountWide("HavocBigPackSettings",1,"Repair",{repair=true,charge=true,allowCrown=false,repairThreshold=20,chargeThreshold=20})
    active=IsPlayerActivated()
    delay()
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function() active=true;delay() end)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,function() active=false;pending=nil end)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_COMBAT_STATE,function() delay() end)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ALIVE,delay)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_DEAD,delay)
    EM:RegisterForUpdate(NAME,2000,update)
    SLASH_COMMANDS["/havocbigpackrepair"]=function(input)
        local arg,num=(input or ""):lower():match("^%s*(%S*)%s*(%d*)%s*$")
        if arg=="repairon" then settings.repair=true;retry={}
        elseif arg=="repairoff" then settings.repair=false
        elseif arg=="chargeon" then settings.charge=true;retry={}
        elseif arg=="chargeoff" then settings.charge=false
        elseif arg=="crownon" then settings.allowCrown=true;retry={}
        elseif arg=="crownoff" then settings.allowCrown=false
        elseif arg=="off" or arg=="aus" then settings.repair=false;settings.charge=false
        elseif arg=="on" or arg=="an" then settings.repair=true;settings.charge=true;retry={};delay()
        elseif arg=="repair" or arg=="ruestung" then settings.repair=not settings.repair;retry={}
        elseif arg=="charge" or arg=="waffen" then settings.charge=not settings.charge;retry={}
        elseif arg=="limit" and tonumber(num) then
            settings.repairThreshold=math.max(1,math.min(50,tonumber(num)))
            settings.chargeThreshold=settings.repairThreshold;retry={}
        end
        message(tr("Ruestung: ","Armor: ")..(settings.repair and tr("AN","ON") or tr("AUS","OFF")).." ("..settings.repairThreshold.."%) | "..tr("Waffen: ","Weapons: ")..(settings.charge and tr("AN","ON") or tr("AUS","OFF")).." ("..settings.chargeThreshold.."%)")
    end
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,init)