-- Gold Standard | User-initiated surplus staging. No posting, sale, or destruction.
local GS=GoldStandard
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return a,b end
end
local function clock() return read(GetFrameTimeMilliseconds) or 0 end
local function reserve(n,default) return math.max(0,math.floor(tonumber(n) or default)) end
-- Categories mirror the Craft Bag. Boosters retain a separate per-item reserve.
GS.materialCategories={
    {key="wealthAlchemyKeep",name="Alchemy",types={"REAGENT","POTION_BASE","POISON_BASE"}},
    {key="wealthBaitKeep",name="Bait",types={"LURE"}},
    {key="wealthBlacksmithKeep",name="Blacksmith",basic=true,types={"BLACKSMITHING_MATERIAL","BLACKSMITHING_RAW_MATERIAL"}},
    {key="wealthClothierKeep",name="Clothier",basic=true,types={"CLOTHIER_MATERIAL","CLOTHIER_RAW_MATERIAL"}},
    {key="wealthEnchantingKeep",name="Enchanting",types={"ENCHANTING_RUNE_POTENCY","ENCHANTING_RUNE_ASPECT","ENCHANTING_RUNE_ESSENCE"}},
    {key="wealthFurnishingMatKeep",name="Furnishing Material",types={"FURNISHING_MATERIAL"}},
    {key="wealthInkKeep",name="Ink",types={"SCRIBING_INK"}},
    {key="wealthJewelryKeep",name="Jewelry Crafting",basic=true,types={"JEWELRYCRAFTING_MATERIAL","JEWELRYCRAFTING_RAW_MATERIAL"}},
    {key="wealthStyleKeep",name="Style Material",types={"STYLE_MATERIAL","RAW_MATERIAL"}},
    {key="wealthProvisioningKeep",name="Provisioning",types={"INGREDIENT","SPICE","FLAVORING"}},
    {key="wealthTraitKeep",name="Trait Item",types={"ARMOR_TRAIT","WEAPON_TRAIT","JEWELRY_RAW_TRAIT","JEWELRY_TRAIT"}},
    {key="wealthWoodworkingKeep",name="Woodworking",basic=true,types={"WOODWORKING_MATERIAL","WOODWORKING_RAW_MATERIAL"}},
}
local upgrades={"BLACKSMITHING_BOOSTER","CLOTHIER_BOOSTER","WOODWORKING_BOOSTER","JEWELRYCRAFTING_BOOSTER","JEWELRYCRAFTING_RAW_BOOSTER"}
local function isType(t,types)
    if type(t)~="number" or t==0 then return false end
    for _,name in ipairs(types) do if _G["ITEMTYPE_"..name]==t then return true end end
    return false
end
function GS:MaterialCategory(link)
    local t=read(GetItemLinkItemType,link)
    if isType(t,upgrades) then return "wealthUpgradeKeep","Upgrade materials" end
    for _,c in ipairs(self.materialCategories) do
        if isType(t,c.types) then return c.key,c.name,c.basic end
    end
    return nil,"Unclassified"
end
function GS:InitializeMaterialReserves()
    if self.saved.categoryReservesV1 then return end
    for _,c in ipairs(self.materialCategories) do
        if self.saved[c.key]==nil then
            self.saved[c.key]=reserve(self.saved[c.basic and "wealthMaterialKeep" or "wealthOtherKeep"],100)
        end
    end
    self.saved.categoryReservesV1=true
end
function GS:MaterialReserve(link)
    local key,name,basic=self:MaterialCategory(link)
    local s=self.saved
    if not key then return nil,name end -- unknown types never staged automatically
    if key=="wealthUpgradeKeep" then return reserve(s[key],10),name end
    return reserve(s[key],reserve(s[basic and "wealthMaterialKeep" or "wealthOtherKeep"],100)),name
end
local function sameItem(a,b,bag,slot)
    if a==b and type(a)=="string" and a~="" then return true end
    if bag==BAG_FURNITURE_VAULT then return false end
    local aid=read(GetItemLinkItemId,a)
    local bid=read(GetItemLinkItemId,b)
    return type(aid)=="number" and aid>0 and aid==bid
end
local function sourceSlot(bag,slot,link)
    local l=read(GetItemLink,bag,slot,LINK_STYLE_DEFAULT)
    if l~=link then return 0 end
    if GS:IsSlotMarketable(bag,slot,l)~=true then return 0 end
    if read(IsItemPlayerLocked,bag,slot)==true then return 0 end
    return math.max(0,math.floor(tonumber((read(GetSlotStackSize,bag,slot))) or 0))
end
local function freeSlot()
    local i=read(FindFirstEmptySlotInBag,BAG_BACKPACK)
    local size=read(GetBagSize,BAG_BACKPACK)
    if type(i)=="number" and type(size)=="number" and i>=0 and i<size and read(GetItemLink,BAG_BACKPACK,i,LINK_STYLE_DEFAULT)=="" then return i end
end
local function safe()
    return read(IsUnitInCombat,"player")==false and read(IsUnitDead,"player")~=true
end
-- Suppress only expected inventory deltas on the exact source/destination slots,
-- not general loot acquisition. This prevents a stock transfer becoming income.
function GS:ConsumeSurplusTransferEvent(bag,slot,link,delta)
    local events=self.surplusEvents
    if not events or delta==0 then return false end
    for i=#events,1,-1 do if clock()>events[i].expires then table.remove(events,i) end end
    for _,e in ipairs(events) do
        if bag==e.bag and slot==e.slot and delta<0 and -delta<=e.sourceLeft and (not link or link=="" or sameItem(link,e.link,e.bag,slot)) then
            e.sourceLeft=e.sourceLeft+delta;return true
        end
        if bag==(e.destBag or BAG_BACKPACK) and slot==e.dest and delta>0 and delta<=e.destLeft and sameItem(link,e.link) then
            e.destLeft=e.destLeft-delta;return true
        end
    end
    return false
end
function GS:SurplusRender()
    if self.panel and not self.panel:IsHidden() then self:RenderPanel() end
    if self.bindsShown and KEYBIND_STRIP and KEYBIND_STRIP.UpdateKeybindButtonGroup then KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds) end
end
function GS:FinishSurplus(reason)
    local r=self.surplusRun
    if not r then return end
    self.surplusRun=nil
    self.wealthSnapshot=nil;self.empireCache=nil
    self.surplusStatus=(r.mode=="return" and "Returned " or "Staged ")..self:Money(r.moved).." units / "..r.stacks.." stacks. "..reason
    self:Print(self.surplusStatus)
    self:Refresh();self:SurplusRender()
end
function GS:StopSurplusWithdrawal()
    if self.surplusRun then
        self.surplusRun.cancel=true
        self.surplusStatus="Stopping after current transfer..."
        self:SurplusRender()
    else self.wealthSnapshot=nil;self.empireCache=nil;self:Refresh() end
end
function GS:SurplusLimit()
    return math.max(1,math.min(150,math.floor(tonumber(self.saved.surplusSlots) or 6)))
end
function GS:SurplusPriorityName()
    return self.saved.surplusPriority==2 and "Most excess" or "Highest stack value"
end
function GS:AdjustSurplusSlots(delta)
    if self.surplusRun then return end
    self.saved.surplusSlots=math.max(1,math.min(150,self:SurplusLimit()+delta));self:SurplusRender()
end
function GS:CycleSurplusPriority()
    if self.surplusRun then return end
    self.saved.surplusPriority=self.saved.surplusPriority==2 and 1 or 2;self.advisorPage=1;self:SurplusRender()
end
function GS:RankSurplus(items,priority)
    table.sort(items,function(a,b)
        local av,bv=(a.unit or -1)*math.min(200,a.excess),(b.unit or -1)*math.min(200,b.excess)
        if a.excess<=0 then av=-math.huge end;if b.excess<=0 then bv=-math.huge end
        if priority==2 and a.excess~=b.excess then return a.excess>b.excess end
        if av~=bv then return av>bv end
        if a.excess~=b.excess then return a.excess>b.excess end
        return a.link<b.link
    end)
    return items
end
function GS:ToggleSurplusWithdrawal()
    if self.surplusRun then self:StopSurplusWithdrawal();return end
    if not self.saved or not safe() then self:Print("Withdraw surplus outside combat while alive.");return end
    if type(zo_callLater)~="function" or type(CallSecureProtected)~="function" or read(IsProtectedFunction,"RequestMoveItem")~=true then
        self:Print("Secure inventory transfer is unavailable on this client.");return
    end
    local w=self:ScanWealth(true)
    local items={}
    local groups={w.materials};if self.saved.surplusIncludeVault then groups[#groups+1]=w.furnishings end
    for _,group in ipairs(groups) do
        for _,e in ipairs(group) do if e.excess>0 and e.slots and #e.slots>0 and (self.saved.surplusPriority==2 or (type(e.unit)=="number" and e.unit>0)) then local copy={};for k,v in pairs(e) do copy[k]=v end;items[#items+1]=copy end end
    end
    self:RankSurplus(items,self.saved.surplusPriority)
    if #items==0 then self.surplusStatus="No readable, saleable surplus.";self:Print(self.surplusStatus);self:SurplusRender();return end
    local r={items=items,index=1,moved=0,stacks=0,cancel=false,limit=self:SurplusLimit(),priority=self.saved.surplusPriority}
    self.surplusRun=r;self.surplusStatus="Staging surplus..."
    local advance
    advance=function()
        if self.surplusRun~=r then return end
        if r.cancel then self:FinishSurplus("Stopped.");return end
        if not safe() then self:FinishSurplus("Stopped: combat or player unavailable.");return end
        if r.stacks>=r.limit then self:FinishSurplus("Requested trader slots filled.");return end
        self:RankSurplus(r.items,r.priority);r.index=1
        local e,slot,qty,amount
        while r.index<=#r.items do
            e=r.items[r.index]
            local total=0;slot=nil;qty=0
            for _,i in ipairs(e.slots) do
                local n=sourceSlot(e.bag,i,e.link)
                total=total+n
                if n>qty then slot=i;qty=n end
            end
            local keep=e.bag==BAG_FURNITURE_VAULT and reserve(self.saved.wealthFurnitureKeep,1) or self:MaterialReserve(e.link)
            amount=keep and math.min(200,qty,math.max(0,total-keep),e.excess) or 0
            if slot and amount>0 then break end
            e.excess=0;r.index=r.index+1;slot=nil
        end
        if not slot then self:FinishSurplus("Queue finished; refresh for anything skipped.");return end
        local dest=freeSlot()
        if dest==nil then self:FinishSurplus("Backpack full; remaining surplus stays stored.");return end
        -- Recheck the chosen slot immediately before issuing one protected request.
        if sourceSlot(e.bag,slot,e.link)~=qty then self:FinishSurplus("Source changed; remaining items untouched.");return end
        self.surplusEvents=self.surplusEvents or {}
        for i=#self.surplusEvents,1,-1 do
            local v=self.surplusEvents[i]
            if clock()>v.expires or (v.sourceLeft==0 and v.destLeft==0) then table.remove(self.surplusEvents,i) end
        end
        self.surplusEvents[#self.surplusEvents+1]={bag=e.bag,slot=slot,dest=dest,link=e.link,sourceLeft=amount,destLeft=amount,expires=clock()+7000}
        local ok,result=pcall(CallSecureProtected,"RequestMoveItem",e.bag,slot,BAG_BACKPACK,dest,amount)
        if not ok or result==false then table.remove(self.surplusEvents);self:FinishSurplus("Transfer rejected; remaining items untouched.");return end
        local checks=0
        local function verify()
            if self.surplusRun~=r then return end
            checks=checks+1
            local source=read(GetSlotStackSize,e.bag,slot)
            local sourceLink=read(GetItemLink,e.bag,slot,LINK_STYLE_DEFAULT)
            local target=read(GetItemLink,BAG_BACKPACK,dest,LINK_STYLE_DEFAULT)
            local targetCount=read(GetSlotStackSize,BAG_BACKPACK,dest)
            local sourceOK=(sourceLink==e.link and source==qty-amount) or (qty==amount and (sourceLink=="" or sourceLink==nil) and (source==nil or source==0))
            if sourceOK and sameItem(e.link,target) and targetCount==amount then
                e.excess=e.excess-amount;r.moved=r.moved+amount;r.stacks=r.stacks+1
                self.surplusStatus="Staging: "..self:Money(r.moved).." units in "..r.stacks.." / "..r.limit.." stacks..."
                if self.currentTab=="advisor" and self.rows and self.rows[11] then self.rows[11]:SetText(self.surplusStatus) end
                -- Leave a short observation window for late inventory events before issuing another move.
                zo_callLater(advance,450)
            elseif checks<12 then zo_callLater(verify,250)
            else self:FinishSurplus("Transfer not confirmed; check backpack before continuing.") end
        end
        zo_callLater(verify,250)
    end
    self:SurplusRender();advance()
end

-- Return only the backpack stacks present when the user starts the operation.
-- Virtual slot IDs are item IDs, not sequential backpack slots.
local function returnCandidate(slot)
    if read(CanItemBeVirtual,BAG_BACKPACK,slot)~=true or read(IsItemStolen,BAG_BACKPACK,slot)~=false or read(IsItemPlayerLocked,BAG_BACKPACK,slot)==true then return end
    local gem=CROWN_GEMIFICATION_MANAGER
    if read(IsItemGemmable,BAG_BACKPACK,slot)==true or (gem and read(gem.IsItemGemmable,BAG_BACKPACK,slot)==true) then return end
    local shared=SHARED_INVENTORY
    local data=shared and read(shared.GenerateSingleSlotData,shared,BAG_BACKPACK,slot)
    if data and data.isGemmable then return end
    local link=read(GetItemLink,BAG_BACKPACK,slot,LINK_STYLE_DEFAULT)
    local qty=read(GetSlotStackSize,BAG_BACKPACK,slot)
    local id=read(GetItemId,BAG_BACKPACK,slot)
    if type(id)~="number" or id<=0 then id=read(GetItemLinkItemId,link) end
    if type(link)~="string" or link=="" or type(qty)~="number" or qty<1 or qty~=math.floor(qty) or type(id)~="number" or id<=0 then return end
    local uid=read(GetItemUniqueId,BAG_BACKPACK,slot)
    return {slot=slot,link=link,qty=qty,id=id,uid=uid and read(Id64ToString,uid)}
end
function GS:ToggleReturnMaterials()
    if self.surplusRun then self:StopSurplusWithdrawal();return end
    if not self.saved or not safe() then self:Print("Return materials outside combat while alive.");return end
    if read(HasCraftBagAccess)~=true then self:Print("Craft Bag deposit access is required.");return end
    if type(zo_callLater)~="function" or type(CallSecureProtected)~="function" or read(IsProtectedFunction,"RequestMoveItem")~=true then self:Print("Secure inventory transfer unavailable.");return end
    local size=read(GetBagSize,BAG_BACKPACK)
    if type(size)~="number" then self:Print("Backpack unavailable.");return end
    local items={}
    for slot=0,size-1 do local e=returnCandidate(slot);if e then items[#items+1]=e end end
    if #items==0 then self.surplusStatus="No eligible materials in backpack.";self:Print(self.surplusStatus);self:SurplusRender();return end
    local r={mode="return",items=items,index=1,moved=0,stacks=0,cancel=false,skipped=0}
    self.surplusRun=r;self.surplusStatus="Returning materials..."
    local advance
    advance=function()
        if self.surplusRun~=r then return end
        if r.cancel then self:FinishSurplus("Stopped.");return end
        if not safe() or read(HasCraftBagAccess)~=true then self:FinishSurplus("Stopped: combat or Craft Bag unavailable.");return end
        local e
        while r.index<=#r.items do
            local original=r.items[r.index];r.index=r.index+1
            local now=returnCandidate(original.slot)
            if now and now.link==original.link and now.qty==original.qty and now.id==original.id and (not original.uid or original.uid==now.uid) then e=now;break end
            r.skipped=r.skipped+1
        end
        if not e then self:FinishSurplus("Return complete."..(r.skipped>0 and (" Changed stacks skipped: "..r.skipped..".") or ""));return end
        local before=read(GetSlotStackSize,BAG_VIRTUAL,e.id)
        local beforeLink=read(GetItemLink,BAG_VIRTUAL,e.id,LINK_STYLE_DEFAULT)
        if before==nil and beforeLink=="" then before=0 end
        if type(before)~="number" or before<0 or (before>0 and not sameItem(e.link,beforeLink)) then self:FinishSurplus("Craft Bag destination unavailable; remaining items untouched.");return end
        self.surplusEvents=self.surplusEvents or {}
        for i=#self.surplusEvents,1,-1 do local v=self.surplusEvents[i];if clock()>v.expires or (v.sourceLeft==0 and v.destLeft==0) then table.remove(self.surplusEvents,i) end end
        local event={bag=BAG_BACKPACK,slot=e.slot,destBag=BAG_VIRTUAL,dest=e.id,link=e.link,sourceLeft=e.qty,destLeft=e.qty,expires=clock()+7000}
        self.surplusEvents[#self.surplusEvents+1]=event
        local ok,result=pcall(CallSecureProtected,"RequestMoveItem",BAG_BACKPACK,e.slot,BAG_VIRTUAL,e.id,e.qty)
        if not ok or result==false then
            for i=#self.surplusEvents,1,-1 do if self.surplusEvents[i]==event then table.remove(self.surplusEvents,i);break end end
            self:FinishSurplus("Return rejected; remaining items untouched.");return
        end
        local checks=0
        local function verify()
            if self.surplusRun~=r then return end
            checks=checks+1
            local sourceLink=read(GetItemLink,BAG_BACKPACK,e.slot,LINK_STYLE_DEFAULT)
            local sourceCount=read(GetSlotStackSize,BAG_BACKPACK,e.slot)
            local target=read(GetItemLink,BAG_VIRTUAL,e.id,LINK_STYLE_DEFAULT)
            local targetCount=read(GetSlotStackSize,BAG_VIRTUAL,e.id)
            if sourceLink=="" and (sourceCount==0 or sourceCount==nil) and sameItem(e.link,target) and targetCount==before+e.qty then
                r.moved=r.moved+e.qty;r.stacks=r.stacks+1
                self.surplusStatus="Returning: "..self:Money(r.moved).." units in "..r.stacks.." stacks..."
                if self.currentTab=="advisor" and self.rows and self.rows[11] then self.rows[11]:SetText(self.surplusStatus) end
                zo_callLater(advance,450)
            elseif checks<12 then zo_callLater(verify,250)
            else self:FinishSurplus("Return not confirmed; check Craft Bag before continuing.") end
        end
        zo_callLater(verify,250)
    end
    self:SurplusRender();advance()
end
