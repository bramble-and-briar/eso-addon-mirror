local W = WritLedger
local pack=BAG_BACKPACK
local function itemLink(id)
    return "|H1:item:"..id..":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
end
local info={}
function W.material(id)
    if not info[id] then
        local link=itemLink(id)
        local name=zo_strformat("<<t:1>>",GetItemLinkName(link))
        local icon=GetItemLinkInfo(link)
        info[id]={name=name~="" and name or ("#"..id),icon=icon,link=link}
    end
    return info[id]
end

local function uid(bag,slot)
    local id=GetItemUniqueId(bag,slot)
    return id and Id64ToString(id)
end
local function held(bag,slot)
    return IsItemPlayerLocked(bag,slot) or IsItemJunk(bag,slot)
end
function W.contract(slot,cache)
    if GetItemType(pack,slot)~=ITEMTYPE_MASTER_WRIT then return end
    local link=GetItemLink(pack,slot,LINK_STYLE_DEFAULT)
    local craft=W.sealType(link)
    if not W.tracks(craft) then return end
    local id=uid(pack,slot)
    local w={slot=slot,uid=id,link=link,craft=craft,units=W.crafts[craft].units,
        protected=not id or held(pack,slot) or IsItemStolen(pack,slot)}
    if not w.protected then W.resolveSeal(w,cache or {}) end
    return w
end
function W.sameContract(w)
    local now=W.contract(w.slot)
    return now and not now.protected and now.uid==w.uid and now.craft==w.craft and now.link==w.link and w.key and now.key==w.key
end
local types={[ITEMTYPE_POTION]=199,[ITEMTYPE_POISON]=239}
function W.productKey(link)
    if not link or link=="" then return end
    local t=GetItemLinkItemType(link)
    local kind=types[t]
    if not kind then return W.otherProduct(link,t) end
    if not kind or GetItemLinkRequiredChampionPoints(link)~=150 then return end
    return W.key(kind,W.decode(tonumber(link:match(":(%d+)|h"))))
end
local function clean(s)
    return string.lower((s or ""):gsub("%^.*",""))
end
local function slotRef(bag,slot,n)
    return {bag=bag,slot=slot,n=n}
end
-- The game normally reports the crafter's character name. If a client
-- hides it, only credit a verified increase from one of our own crafts,
-- tied to the actual output stack ID and capped at its current size.
function W.credit(before,after,key,units)
    local remaining=units
    for id,item in pairs(after.anonymous) do
        if item.key==key and remaining>0 then
            local old=before.anonymous[id]
            local base=old and old.key==key and old.n or 0
            local gain=math.min(remaining,item.n-base)
            if gain>0 then
                local prev=W.sv.receipts[id]
                local credit=prev and prev.key==key and math.min(prev.n,base) or 0
                W.sv.receipts[id]={n=credit+gain,key=key}
                remaining=remaining-gain
            end
        end
    end
end
function W.scan()
    local s={stock={},locations={},products={},writs={},anonymous={},all={},excluded={}}
    local wanted,cache={},{}
    s.gear,s.uids={},{}
    for id in pairs(W.traits) do wanted[id]=true end
    for _,id in pairs(W.solvent) do wanted[id]=true end
    for id in pairs(W.sv.incoming) do wanted[id]=true end
    for slot=0,GetBagSize(pack)-1 do
        local w=W.contract(slot,cache)
        if w then
            s.writs[#s.writs+1]=w
            if w.spec then
                if w.spec.gear then s.needsGear=true end
                for _,part in ipairs(w.spec.parts) do wanted[part.id]=true end
            end
        end
    end
    local player=clean(GetUnitName("player"))
    local function add(bag,slot,id)
        if bag~=BAG_VIRTUAL and (held(bag,slot) or IsItemStolen(bag,slot)) then
            s.excluded[id]=true
            return
        end
        local n=GetSlotStackSize(bag,slot)
        if n and n>0 then
            s.stock[id]=(s.stock[id] or 0)+n
            if not s.locations[id] or n>s.locations[id].n then s.locations[id]=slotRef(bag,slot,n) end
        end
    end
    local function virtual(id)
        if GetItemId(BAG_VIRTUAL,id)==id then add(BAG_VIRTUAL,id,id) end
    end
    for id in pairs(wanted) do virtual(id) end
    for _,bag in ipairs({pack,BAG_BANK,BAG_SUBSCRIBER_BANK}) do
        for slot=0,GetBagSize(bag)-1 do
            local id=GetItemId(bag,slot)
            if wanted[id] then add(bag,slot,id) end
            if bag==pack and id and id~=0 then
                local t=GetItemType(pack,slot)
                if (s.needsGear or (W.inFlight and W.inFlight.gear)) and (t==ITEMTYPE_ARMOR or t==ITEMTYPE_WEAPON) then
                    W.scanGear(s,slot,player,held(pack,slot) or IsItemStolen(pack,slot) or IsItemBound(pack,slot))
                elseif (types[t] or W.isProduct(t)) and not held(pack,slot) and not IsItemStolen(pack,slot) then
                    local k=W.productKey(GetItemLink(pack,slot,LINK_STYLE_DEFAULT))
                    if k then
                        local n=GetSlotStackSize(pack,slot)
                        local maker=clean(GetItemCreatorName(pack,slot))
                        s.all[k]=(s.all[k] or 0)+n
                        if maker==player and maker~="" then
                            s.products[k]=(s.products[k] or 0)+n
                        elseif maker=="" then
                            local u=uid(pack,slot)
                            if u then s.anonymous[u]={key=k,n=n} end
                        end
                    end
                end
            end
        end
    end
    W.assignGear(s)
    for id,rec in pairs(W.sv.receipts) do
        local a=s.anonymous[id]
        if a and a.key==rec.key then
            rec.n=math.min(a.n,rec.n)
            s.products[a.key]=(s.products[a.key] or 0)+rec.n
        else W.sv.receipts[id]=nil end
    end
    local factor=1+math.max(0,math.min(3,GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_CREATE_EXTRA)))
    s.yields={[199]=factor,[239]=4*factor}
    for kind,id in pairs(W.solvent) do
        local loc=s.locations[id]
        if loc then
            local n=GetAlchemyResultQuantity(loc.bag,loc.slot,1)
            if n and n>0 then s.yields[kind]=n end
        end
    end
    return s
end
function W.makePlan(s)
    W.updateIncoming(s.stock)
    local plan=W.plan(s.writs,s.stock,s.products,s.yields)
    for id,g in pairs(W.sv.goals) do
        if plan.shopNeed[id]~=g.need or (s.stock[id] or 0)>=g.need then W.sv.goals[id]=nil end
    end
    plan.active,plan.activeCraft=W.writQuest()
    plan.skillOK=GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_THIRD_SLOT)>0
    local requirement=GetItemLinkRequiredCraftingSkillRank(W.material(64501).link)
    local water=s.locations[64501] or s.locations[75365]
    if water then
        local _,_,rank=GetItemCraftingInfo(water.bag,water.slot)
        if rank and rank>0 then requirement=rank end
    end
    if not requirement or requirement<1 then requirement=8 end
    plan.skillOK=plan.skillOK and GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL)>=requirement
    return plan
end
function W.refresh()
    if not W.online or not W.indexed then return end
    local s=W.scan()
    W.current=W.makePlan(s)
    W.render()
    return W.current,s
end
function W.changed()
    if W.queued or not W.online then return end
    W.queued=true
    zo_callLater(function()
        W.queued=false
        if not W.inFlight then W.refresh() end
    end,240)
end
