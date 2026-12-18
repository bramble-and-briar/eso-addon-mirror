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
local example="|H1:item:119705:5:1:0:0:0:199:19:3:15:0:0:0:0:0:0:0:0:0:0:50000|h|h"
local alchemyName
function W.contract(slot)
    if GetItemType(pack,slot)~=ITEMTYPE_MASTER_WRIT then return end
    local link=GetItemLink(pack,slot,LINK_STYLE_DEFAULT)
    alchemyName=alchemyName or GetItemLinkName(example)
    if not alchemyName or alchemyName=="" or GetItemLinkName(link)~=alchemyName then return end
    local key,kind,fx=W.readWrit(link)
    local id=uid(pack,slot)
    return {slot=slot,uid=id,key=key,kind=kind,fx=fx,link=link,
            protected=not id or held(pack,slot)}
end
function W.sameContract(w)
    local now=W.contract(w.slot)
    return now and not now.protected and now.uid==w.uid and now.key==w.key
end
local types={[ITEMTYPE_POTION]=199,[ITEMTYPE_POISON]=239}
function W.productKey(link)
    if not link or link=="" then return end
    local kind=types[GetItemLinkItemType(link)]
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
    local s={stock={},locations={},products={},writs={},anonymous={},all={}}
    local player=clean(GetUnitName("player"))
    local function add(bag,slot,id)
        if bag~=BAG_VIRTUAL and (held(bag,slot) or IsItemStolen(bag,slot)) then return end
        local n=GetSlotStackSize(bag,slot)
        if n and n>0 then
            s.stock[id]=(s.stock[id] or 0)+n
            if not s.locations[id] or n>s.locations[id].n then s.locations[id]=slotRef(bag,slot,n) end
        end
    end
    local function virtual(id)
        if GetItemId(BAG_VIRTUAL,id)==id then add(BAG_VIRTUAL,id,id) end
    end
    for id in pairs(W.traits) do virtual(id) end
    for _,id in pairs(W.solvent) do virtual(id) end
    for _,bag in ipairs({pack,BAG_BANK,BAG_SUBSCRIBER_BANK}) do
        for slot=0,GetBagSize(bag)-1 do
            local id=GetItemId(bag,slot)
            if W.traits[id] or id==64501 or id==75365 then
                add(bag,slot,id)
            elseif bag==pack and id and id~=0 then
                local t=GetItemType(pack,slot)
                if t==ITEMTYPE_MASTER_WRIT then
                    local w=W.contract(slot)
                    if w then s.writs[#s.writs+1]=w end
                elseif types[t] and not held(pack,slot) then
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
local function titleMatch(name)
    return clean(name)=="a masterful concoction"
end
W.titleMatch=titleMatch
function W.alchemyQuest()
    for idx=1,MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(idx) then
            if titleMatch(GetJournalQuestName(idx)) then return idx end
            if GetJournalQuestType(idx)==QUEST_TYPE_CRAFTING then
                local item,_,station=GetQuestConditionMasterWritInfo(idx,1,1)
                if item and item>0 and station==CRAFTING_TYPE_ALCHEMY then return idx end
            end
        end
    end
end
function W.makePlan(s)
    W.updateIncoming(s.stock)
    local plan=W.plan(s.writs,s.stock,s.products,s.yields)
    for id,g in pairs(W.sv.goals) do
        if plan.need[id]~=g.need or (s.stock[id] or 0)>=g.need then W.sv.goals[id]=nil end
    end
    plan.active=W.alchemyQuest()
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
