-- Inventory maintenance. Only documented charge/repair APIs are used.
-- Automatic resource consumption requires explicit opt-in in the settings.
local X=XBN
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c=pcall(fn,...);if ok then return a,b,c end
end
local function number(v)return type(v)=="number" and v==v and math.abs(v)<1e10 end
local function slots(names)
    local out,seen={},{}
    for _,n in ipairs(names)do local v=_G[n];if v~=nil and not seen[v]then out[#out+1]=v;seen[v]=true end end
    return out
end
local weapons={"EQUIP_SLOT_MAIN_HAND","EQUIP_SLOT_OFF_HAND","EQUIP_SLOT_BACKUP_MAIN","EQUIP_SLOT_BACKUP_OFF"}
local armor={"EQUIP_SLOT_HEAD","EQUIP_SLOT_SHOULDERS","EQUIP_SLOT_CHEST","EQUIP_SLOT_HAND","EQUIP_SLOT_WAIST","EQUIP_SLOT_LEGS","EQUIP_SLOT_FEET","EQUIP_SLOT_OFF_HAND","EQUIP_SLOT_BACKUP_OFF"}
local function gearKey(slot)
    local link=read(GetItemLink,BAG_WORN,slot,LINK_STYLE_DEFAULT)
    if type(link)~="string" or link==""then return nil end
    local id=read(GetItemUniqueId,BAG_WORN,slot)
    if id and Id64ToString then local key=read(Id64ToString,id);if type(key)=="string" and key~=""then return key end end
    return link
end
local function charge(slot)
    local a,b=read(GetChargeInfoForItem,BAG_WORN,slot)
    if not number(a) or not number(b) or a<0 or b<=0 then return nil end
    return a,b
end
local function condition(slot)
    if read(DoesItemHaveDurability,BAG_WORN,slot)~=true then return nil end
    local a=read(GetItemCondition,BAG_WORN,slot)
    if number(a) and a>=0 and a<=100 then return a,100 end
end
local function safeResource(slot,kind)
    if read(IsItemPlayerLocked,BAG_BACKPACK,slot)~=false then return false end
    if read(IsItemFromCrownStore,BAG_BACKPACK,slot)~=false or read(IsItemFromCrownCrate,BAG_BACKPACK,slot)~=false then return false end
    if kind=="charge" then return SOUL_GEM_TYPE_FILLED~=nil and read(IsItemSoulGem,SOUL_GEM_TYPE_FILLED,BAG_BACKPACK,slot)==true end
    return read(IsItemRepairKit,BAG_BACKPACK,slot)==true and read(IsItemNonCrownRepairKit,BAG_BACKPACK,slot)==true and read(IsItemNonGroupRepairKit,BAG_BACKPACK,slot)==true
end
local function candidate(slot,kind,deficit,reserve)
    local count=read(GetBagSize,BAG_BACKPACK)
    if not number(count) or count<=0 then return nil end
    local total,best=0,nil
    for i=0,math.min(count,500)-1 do
        if safeResource(i,kind)then
            local stack=read(GetSlotStackSize,BAG_BACKPACK,i)
            if number(stack) and stack>0 then
                total=total+stack
                local fn;if kind=="charge" then fn=GetAmountSoulGemWouldChargeItem else fn=GetAmountRepairKitWouldRepairItem end
                local amount=read(fn,BAG_WORN,slot,BAG_BACKPACK,i)
                if number(amount) and amount>0 then
                    local tier=kind=="charge" and read(GetSoulGemItemInfo,BAG_BACKPACK,i) or read(GetRepairKitTier,BAG_BACKPACK,i)
                    tier=number(tier) and tier or 999
                    local v={index=i,amount=amount,full=amount>=deficit,tier=tier}
                    if not best or (v.full and not best.full) or v.full==best.full and
                        ((v.full and (v.tier<best.tier or v.tier==best.tier and v.amount<best.amount)) or (not v.full and v.amount>best.amount))then best=v end
                end
            end
        end
    end
    if total<=reserve then return nil end
    return best
end
local M={blocked={},nextAt=0,dirty=true,store=false,spent=0}
X.maintenance=M
local function sayStatus(message,slot,success)
    if success and X.PlayCue then X.PlayCue("maintenance") end
    M.last={text=message,slot=slot,at=X.Now(),success=success==true}
    if X.db.maintenance.chat and (not M.lastChat or M.lastChat.text~=message or X.Now()-M.lastChat.at>12)then
        X.Say(message);M.lastChat={text=message,at=X.Now()}
    end
end
function X.MaintenanceWake(reset)
    M.dirty=true;M.nextAt=math.min(M.nextAt or 0,X.Now())
    if reset then M.blocked={}end
end
function X.MaintenanceStoreOpen()
    M.store=true;M.spent=0;M.storeFailed=false;X.MaintenanceWake(true)
end
function X.MaintenanceStoreClose()
    M.store=false
end
local function observePending()
    local p=M.pending;if not p then return true end
    local now=X.Now();local same=gearKey(p.slot)==p.key
    local value
    if same then if p.kind=="charge" then value=charge(p.slot) else value=condition(p.slot) end end
    if number(value) and value>p.before then
        local stats=X.db.maintenance.stats
        if p.kind=="charge" then stats.charges=stats.charges+1
        elseif p.kind=="repair" then stats.kits=stats.kits+1
        else
            stats.vendorRepairs=stats.vendorRepairs+1;stats.gold=stats.gold+p.cost;M.spent=M.spent+p.cost
        end
        sayStatus(p.kind=="charge" and "Waffe aufgeladen"or p.kind=="repair"and "Ausrüstung repariert"or "Händlerreparatur bestätigt",p.slot,true)
        M.pending=nil;M.dirty=true;return true
    end
    if now-p.at<3 then return false end
    -- Never repeatedly consume further items when the client refuses or fails
    -- to confirm a request. Manual retry / next combat transition clears latch.
    M.blocked[p.kind..":"..p.slot]=p.key
    if p.kind=="vendor"then M.storeFailed=true end
    M.pending=nil;sayStatus("Wartung nicht vom Spiel bestätigt · pausiert",p.slot,false)
    return true
end
local function submit(kind,slot,key,before,index,cost)
    local fn;if kind=="charge" then fn=ChargeItemWithSoulGem elseif kind=="repair" then fn=RepairItemWithRepairKit else fn=RepairItem end
    if type(fn)~="function"then M.blocked[kind..":"..slot]=key;return false end
    -- Verify slot identity and consumable immediately before issuing the action.
    if gearKey(slot)~=key then return false end
    if kind~="vendor" and not safeResource(index,kind)then return false end
    local ok,result
    if kind=="vendor" then ok,result=pcall(fn,BAG_WORN,slot)else ok,result=pcall(fn,BAG_WORN,slot,BAG_BACKPACK,index)end
    if not ok or result==false then
        M.blocked[kind..":"..slot]=key;if kind=="vendor"then M.storeFailed=true end;sayStatus("Wartungs-API verweigert Aktion",slot,false);return false
    end
    M.pending={kind=kind,slot=slot,key=key,before=before,at=X.Now(),cost=cost}
    return true
end
function X.MaintenanceTick(force)
    if not X.db or BAG_WORN==nil or BAG_BACKPACK==nil then return end
    local cfg=X.db.maintenance;local now=X.Now()
    if not observePending() then return end
    if not (cfg.autoCharge or cfg.autoRepair or cfg.vendorRepair) then return end
    if X.layoutPreview or read(IsUnitDead,"player")==true then return end
    if not force and now<(M.nextAt or 0)then return end
    M.nextAt=now+1.25
    local combat=X.InCombat()
    if M.store and cfg.vendorRepair and not M.storeFailed and not combat and read(CanStoreRepair)==true then
        local gold=X.WalletGold and X.WalletGold()
        if not number(gold) then return end
        local limit=math.max(0,cfg.vendorLimit-M.spent)
        for _,slot in ipairs(slots(armor))do
            local value=condition(slot);local key=gearKey(slot)
            if key and number(value) and value<100 and value<=cfg.repairThreshold and M.blocked["vendor:"..slot]~=key then
                local cost=read(GetItemRepairCost,BAG_WORN,slot)
                if number(cost) and cost>0 and cost<=limit and cost<=gold-cfg.goldReserve then
                    if submit("vendor",slot,key,value,nil,cost)then return end
                end
            end
        end
        return
    end
    if not X.HudShowing() or M.store then return end
    if cfg.autoCharge and (not combat or cfg.chargeInCombat) then
        for _,slot in ipairs(slots(weapons))do
            local a,b=charge(slot);local key=gearKey(slot)
            if key and a and a<b and 100*a/b<=cfg.chargeThreshold and M.blocked["charge:"..slot]~=key and read(IsItemChargeable,BAG_WORN,slot)==true then
                local gem=candidate(slot,"charge",b-a,cfg.gemReserve)
                if gem then if submit("charge",slot,key,a,gem.index,nil)then return end
                else sayStatus("Kein geeigneter freier Seelenstein",slot,false)end
            end
        end
    end
    if cfg.autoRepair and (not combat or cfg.repairInCombat) then
        for _,slot in ipairs(slots(armor))do
            local value=condition(slot);local key=gearKey(slot)
            if key and number(value) and value<100 and value<=cfg.repairThreshold and M.blocked["repair:"..slot]~=key then
                local kit=candidate(slot,"repair",100-value,cfg.kitReserve)
                if kit then if submit("repair",slot,key,value,kit.index,nil)then return end
                else sayStatus("Kein geeignetes freies Reparaturset",slot,false)end
            end
        end
    end
end
function X.MaintenanceStatus(slot)
    local last=M.last
    if last and last.slot==slot and X.Now()-last.at<8 then return last.text,last.success end
end
function X.ShowMaintenanceStats()
    local s=X.db.maintenance.stats
    X.Say("Bestätigte Wartung · Waffen "..X.Number(s.charges).." · Reparatursets "..X.Number(s.kits).." · Händler "..X.Number(s.vendorRepairs).." · Gold "..X.Number(s.gold))
end
