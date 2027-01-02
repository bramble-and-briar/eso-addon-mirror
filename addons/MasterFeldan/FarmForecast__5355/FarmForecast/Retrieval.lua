-- Withdraw user-selected quantities of available crafting materials, independent of session history.
-- One user-confirmed batch; every move must be accepted by ESO and independently
-- verified before the next. Public/secure protected APIs only; never private.
local F,C=FarmForecast,FarmForecast.Core
local R={ bankOpen=false, lastMessage="", timeout=12 }
F.Retrieval=R
local function int(n) return C.ValidInteger(n,2147483647) end
local function clock() return GetFrameTimeMilliseconds()/1000 end
function R.BankAvailable()
    return R.bankOpen and GetInteractionType and GetInteractionType()==INTERACTION_BANK
end
function R.OnBankOpen(_,bag)
    R.bankOpen=bag==BAG_BANK or (BAG_SUBSCRIBER_BANK~=nil and bag==BAG_SUBSCRIBER_BANK)
    R.bankAuto=R.bankOpen
end
function R.OnBankClose()
    R.bankOpen=false; R.bankAuto=false
    local batch=R.Batch("bank")
    if (batch and batch.state=="running") or (R.active and R.active.record.source~=BAG_VIRTUAL) then
        R.Stop("bank","Bank Closed. Review Any Pending Move Before Resuming.",true)
    end
end
function R.OnDeactivate()
    R.suspended=true; R.OnBankClose()
    local batch=R.Batch("craft")
    if (batch and batch.state=="running") or (R.active and R.active.record.source==BAG_VIRTUAL) then
        R.Stop("craft","Loading Or Logout Interrupted The Batch. Review Before Resuming.",true)
    end
end
function R.OnActivate() R.suspended=false end
function R.Remaining(s,id)
    local q=s and s.items[id] and s.items[id].quantity or 0
    return math.max(0,q-((s and s.retrieved and s.retrieved[id]) or 0))
end
function R.Desired(snap,id,wants)
    local stock=snap and snap.stock[id] or 0
    return math.min(stock,int(wants and wants[id]) or 0)
end
function R.FindPending()
    if not F.db then return end
    local owner=F.db.retrieval
    if owner and owner.retrievalPending then return owner,owner.retrievalPending end
    -- Preserve unresolved requests made by older releases after upgrading.
    local s=F.Current()
    if s and s.retrievalPending then return s,s.retrievalPending end
    for _,old in ipairs(F.db.history or {}) do
        if old.retrievalPending then return old,old.retrievalPending end
    end
end
-- Never evaluate RequestMoveItem itself until the ESO API explicitly says
-- it is not private/protected. Merely looking up a private global can raise
-- a game UI error (including during a read-only preview).
function R.TransferMode()
    if type(IsPrivateFunction)~="function" or type(IsProtectedFunction)~="function" then return nil end
    local ok,private=pcall(IsPrivateFunction,"RequestMoveItem")
    if not ok or private~=false then return nil end
    local checked,protected=pcall(IsProtectedFunction,"RequestMoveItem")
    if not checked or type(protected)~="boolean" then return nil end
    if protected then return type(CallSecureProtected)=="function" and "protected" or nil end
    local known,fn=pcall(function() return RequestMoveItem end)
    if known and type(fn)=="function" then return "public" end
end
function R.CanWithdraw(source)
    if R.FindPending() then return false,"Resolve The Previous Withdrawal First." end
    if R.suspended then return false,"Wait Until Your Character Is Active." end
    if IsUnitInCombat and IsUnitInCombat("player") then return false,"Withdrawal Paused During Combat. Resume When Safe." end
    if source=="bank" and not R.BankAvailable() then return false,"Open Your Personal Bank First." end
    if source~="bank" and source~="craft" then return false,"Invalid Storage Source." end
    if not (GetSlotStackSize and GetItemId and GetItemLink and GetBagSize) then
        return false,"Inventory Transfer API Unavailable."
    end
    local mode=R.TransferMode()
    if not mode then return false,"ESO Blocks Direct Transfers. Withdraw Listed Materials In The Game Inventory." end
    return true,nil,mode
end

-- A bag read is not a move. Virtual slots use the item ID, not a dense slot index.
-- If the client rejects a read or supplies inconsistent data, fail closed.
local function readSlot(bag,slot)
    local ok,quantity,maxStack=pcall(GetSlotStackSize,bag,slot)
    if not ok or int(quantity)==nil then return nil end
    local okId,id=pcall(GetItemId,bag,slot)
    if not okId then return nil end
    if quantity==0 then
        if bag~=BAG_VIRTUAL then
            if id and id~=0 then return nil end
            if HasItemInSlot and HasItemInSlot(bag,slot) then return nil end
        end
        return {bag=bag,slot=slot,id=0,qty=0,max=0}
    end
    if bag==BAG_VIRTUAL then
        if id and id~=0 and id~=slot then return nil end
        id=slot
    end
    if not int(id) or id<=0 then return nil end
    local okLink,link=pcall(GetItemLink,bag,slot,LINK_STYLE_DEFAULT)
    if not okLink then link="" end
    local locked=false
    if IsItemPlayerLocked and bag~=BAG_VIRTUAL then locked=IsItemPlayerLocked(bag,slot)==true end
    return {bag=bag,slot=slot,id=id,qty=quantity,max=int(maxStack) or 0,link=link or "",locked=locked}
end
R.ReadSlot=readSlot
local function dense(bag,callback)
    if bag==nil then return end
    local ok,size=pcall(GetBagSize,bag)
    if not ok or not int(size) then return end
    for slot=0,size-1 do
        local data=readSlot(bag,slot)
        if data then callback(data) end
    end
end
function R.Snapshot(source,wants)
    local snap={backpack={},backCount={},stock={},sources={},items={},free=0,bankOpen=R.BankAvailable()}
    if not (GetBagSize and GetItemId and GetSlotStackSize and GetItemLink) then return snap end
    dense(BAG_BACKPACK,function(v)
        snap.backpack[#snap.backpack+1]=v
        if v.id==0 then snap.free=snap.free+1
        else snap.backCount[v.id]=(snap.backCount[v.id] or 0)+v.qty end
    end)
    local function add(v)
        if not v or v.qty<=0 or v.locked or (wants and not (wants[v.id] and wants[v.id]>0)) then return end
        -- Personal-bank retrieval deliberately excludes non-crafting items.
        if v.bag~=BAG_VIRTUAL then
            if not CanItemBeVirtual or not CanItemBeVirtual(v.bag,v.slot) then return end
        end
        if v.max<=0 then if v.bag==BAG_VIRTUAL then v.max=200 else return end end
        local list=snap.sources[v.id] or {}
        list[#list+1]=v
        snap.sources[v.id]=list
        snap.stock[v.id]=(snap.stock[v.id] or 0)+v.qty
        local item=snap.items[v.id]
        if not item then
            local name=F.names[v.id] or ("Item "..v.id)
            if v.link~="" and GetItemLinkName then
                local ok,n=pcall(GetItemLinkName,v.link)
                if ok and type(n)=="string" and n~="" then name=n end
            end
            item={id=v.id,name=C.TitleName(name),quantity=0,priceLink=v.link}; snap.items[v.id]=item
        end
        item.quantity=snap.stock[v.id]
    end
    if source=="craft" then
        if wants then
            -- Virtual bag slots are item IDs. A batch need only read the
            -- requested materials, not enumerate the entire crafting bag.
            for id,qty in pairs(wants) do
                if int(id) and id>0 and int(qty) and qty>0 then add(readSlot(BAG_VIRTUAL,id)) end
            end
        elseif GetNextVirtualBagSlotId then
            local seen,slot={},nil
            while true do
                local ok,nextSlot
                if slot then ok,nextSlot=pcall(GetNextVirtualBagSlotId,slot)
                else ok,nextSlot=pcall(GetNextVirtualBagSlotId) end
                if not ok or not int(nextSlot) or nextSlot<=0 or seen[nextSlot] then break end
                slot=nextSlot; seen[slot]=true
                add(readSlot(BAG_VIRTUAL,slot))
            end
        end
    elseif source=="bank" and snap.bankOpen then
        dense(BAG_BANK,add)
        if BAG_SUBSCRIBER_BANK~=BAG_BANK then dense(BAG_SUBSCRIBER_BANK,add) end
    end
    return snap
end
-- Count the requested material, not the representation of its item link.
-- The craft bag is keyed by item ID. ESO can place a received material in a
-- different backpack slot or expose a different link payload across bags.
-- Include all stacks (even locked ones) in the totals, since changing a lock
-- must not count as a transfer. An incomplete read is never treated as zero.
local function countMaterial(bag,id)
    if bag==BAG_VIRTUAL then
        local ok,qty=pcall(GetSlotStackSize,bag,id)
        return ok and int(qty) or nil
    end
    local ok,size=pcall(GetBagSize,bag)
    size=ok and int(size)
    if not size then return nil end
    local total=0
    for slot=0,size-1 do
        local read,qty=pcall(GetSlotStackSize,bag,slot)
        qty=read and int(qty)
        if not qty then return nil end
        if qty>0 then
            local identified,slotId=pcall(GetItemId,bag,slot)
            slotId=identified and int(slotId)
            if not slotId or slotId==0 then return nil end
            if slotId==id then total=total+qty end
        end
    end
    return total
end
local function inventoryTotals(source,id)
    local backpack=countMaterial(BAG_BACKPACK,id)
    if source=="craft" then return countMaterial(BAG_VIRTUAL,id),backpack end
    if source~="bank" or not R.BankAvailable() then return nil,backpack end
    local bank=countMaterial(BAG_BANK,id)
    if not bank then return nil,backpack end
    if BAG_SUBSCRIBER_BANK and BAG_SUBSCRIBER_BANK~=BAG_BANK then
        local subscriber=countMaterial(BAG_SUBSCRIBER_BANK,id)
        if not subscriber then return nil,backpack end
        bank=bank+subscriber
    end
    return bank,backpack
end
-- Prefer exact-link compatible unlocked stacks; otherwise only a genuinely empty slot.
-- Virtual bag stacks can be effectively unlimited; cap empty-slot requests conservatively.
function R.PlanOne(snap,id,wants)
    local desired=R.Desired(snap,id,wants)
    if desired<=0 then return nil end
    local sources=snap.sources[id] or {}
    local empty
    for _,dst in ipairs(snap.backpack) do if dst.id==0 then empty=dst; break end end
    local function plan(src,dst,cap)
        local qty=math.min(desired,src.qty,cap)
        if qty<=0 then return nil end
        return {id=id,source=src.bag,sourceSlot=src.slot,sourceBefore=src.qty,sourceLink=src.link,
            dest=dst.slot,destBefore=dst.qty,destLink=dst.link or "",qty=qty}
    end
    for _,src in ipairs(sources) do
        if src.link~="" then
            for _,dst in ipairs(snap.backpack) do
                if dst.id==id and not dst.locked and dst.link==src.link and dst.max>dst.qty then
                    return plan(src,dst,dst.max-dst.qty)
                end
            end
        end
    end
    if empty then
        for _,src in ipairs(sources) do
            -- Limit a craft-bag request to at most a standard 200-unit material stack.
            -- Ordinary bank slots provide their real max stack.
            local cap=src.bag==BAG_VIRTUAL and math.min(src.max,200) or src.max
            local result=plan(src,empty,cap)
            if result then return result end
        end
    end
end
function R.Next(snap,wants)
    for _,item in ipairs(C.SortedItems(snap)) do
        local plan=R.PlanOne(snap,item.id,wants)
        if plan then return plan end
    end
end
function R.SamePlan(a,b)
    return a and b and a.id==b.id and a.source==b.source and a.sourceSlot==b.sourceSlot
        and a.sourceBefore==b.sourceBefore and a.sourceLink==b.sourceLink and a.dest==b.dest
        and a.destBefore==b.destBefore and a.destLink==b.destLink and a.qty==b.qty
end
local function sourceName(bag) return bag==BAG_VIRTUAL and "Craft Bag" or "Bank" end
R.SourceName=sourceName
local function storageSource(bag) return bag==BAG_VIRTUAL and "craft" or "bank" end
local INVENTORY_NAMESPACE="FarmForecastRetrieval"
-- Listen only while a transfer is unresolved. Coalesce source/destination
-- notifications and defer to the next frame so the game has updated both.
function R.OnInventoryUpdate(_,bag,slot)
    local a=R.active
    if not a then return end
    local p=a.record
    local relevant=(bag==p.source and slot==p.sourceSlot)
        or (bag==BAG_BACKPACK and slot==p.dest)
    -- Also react to the same material arriving at a different slot (e.g.
    -- native auto-stacking). Polling remains the fallback if an event is lost.
    if not relevant and bag==BAG_BACKPACK then
        local ok,id=pcall(GetItemId,bag,slot)
        relevant=ok and id==p.id
    end
    if not relevant or a.verifyQueued then return end
    if type(zo_callLater)=="function" then
        a.verifyQueued=true
        zo_callLater(function()
            if R.active~=a then return end
            a.verifyQueued=false
            R.Poll()
            if F.Refresh then F.Refresh() end
        end,0)
    elseif not R.issuing then
        R.Poll()
        if F.Refresh then F.Refresh() end
    end
end
function R.SetActive(a)
    if R.listening then
        EVENT_MANAGER:UnregisterForEvent(INVENTORY_NAMESPACE,EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        R.listening=false
    end
    R.active=a
    if a and EVENT_MANAGER and EVENT_INVENTORY_SINGLE_SLOT_UPDATE then
        EVENT_MANAGER:RegisterForEvent(INVENTORY_NAMESPACE,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,R.OnInventoryUpdate)
        R.listening=true
    end
end
local function sum(wants)
    local total=0
    for _,qty in pairs(wants or {}) do if int(qty) then total=total+qty end end
    return total
end
function R.Armed(source)
    return F.db and F.db.retrieval and F.db.retrieval.armed and F.db.retrieval.armed[source]
end
function R.Batch(source)
    return F.db and F.db.retrieval and F.db.retrieval.batches and F.db.retrieval.batches[source]
end
local function createBatch(source,wants)
    local owner=F.db.retrieval
    owner.batches=owner.batches or {}
    local b={total=sum(wants),completed=0,stacks=0,state="stopped"}
    owner.batches[source]=b
    return b
end
function R.Stop(source,reason,abort)
    local batch=R.Batch(source)
    if batch and batch.state~="complete" then batch.state="stopped"; batch.reason=reason end
    if abort and R.active and storageSource(R.active.record.source)==source then R.SetActive(nil) end
    R.lastMessage=reason
end
function R.StopBatch(source)
    local batch=R.Batch(source)
    if not batch or batch.state~="running" then return false end
    -- The in-flight request cannot be undone. Let it reconcile, but do not
    -- issue another request after the user has asked to stop.
    R.Stop(source,"Batch Stopped. Confirmed Moves Are Kept; Resume When Ready.",false)
    return true
end
function R.Recover()
    -- Never reissue a saved in-flight operation. An old confirmed list without
    -- batch metadata must be explicitly resumed to adopt the new behavior.
    for _,source in ipairs({"bank","craft"}) do
        local batch=R.Batch(source)
        if batch and batch.state=="running" then
            R.Stop(source,"Previous Batch Interrupted. Review And Resume When Ready.",false)
        end
    end
    local _,pending=R.FindPending()
    if pending then R.Stop(storageSource(pending.source),"Previous Move Needs Reconciliation.",false) end
end
function R.Request(source,wants,preview)
    local ok,why,mode=R.CanWithdraw(source)
    if not ok then R.Stop(source,why,false); return false end
    local snap=R.Snapshot(source,wants)
    local fresh=R.Next(snap,wants)
    if not R.SamePlan(preview,fresh) then R.Stop(source,"Stock Or Backpack Changed. Review The Refreshed Preview.",false); return false end
    if not fresh or fresh.qty<=0 then R.Stop(source,"No Transferable Materials.",false); return false end
    -- Save the exact unresolved intent before invoking the game. No automatic
    -- retry, even if the API fails or the UI is interrupted.
    local p=fresh
    -- Record both complete pre-move totals before issuing anything. Do not
    -- rely on an individual destination slot or an item-link string.
    p.sourceTotalBefore,p.backpackTotalBefore=inventoryTotals(source,p.id)
    if p.sourceTotalBefore==nil or p.backpackTotalBefore==nil
        or p.sourceTotalBefore<p.qty or p.backpackTotalBefore~=(snap.backCount[p.id] or 0) then
        R.Stop(source,"Inventory Updating. Review The Refreshed Preview And Resume.",false)
        return false
    end
    p.name=snap.items[p.id].name
    p.sourceName=sourceName(p.source)
    F.db.retrieval=F.db.retrieval or {}
    local owner=F.db.retrieval
    owner.retrievalPending=p
    local a={session=owner,record=p,deadline=clock()+R.timeout}
    R.SetActive(a)
    R.lastMessage="Waiting For Inventory Confirmation..."
    R.issuing=true
    local accepted,result
    if mode=="protected" then
        -- ZOS documents a boolean acceptance return from CallSecureProtected.
        -- A rejection is final for this batch; never call a private function.
        accepted,result=pcall(CallSecureProtected,"RequestMoveItem",p.source,p.sourceSlot,BAG_BACKPACK,p.dest,p.qty)
        accepted=accepted and result==true
    elseif mode=="public" then
        accepted,result=pcall(RequestMoveItem,p.source,p.sourceSlot,BAG_BACKPACK,p.dest,p.qty)
        accepted=accepted and result~=false
    else accepted=false end
    R.issuing=false
    if not accepted then
        R.Stop(source,"Transfer Not Confirmed. Check Inventory And Record Actual Quantity Before Resuming.",true)
        return false
    end
    return true
end
function R.Resolve(s,amount,verified)
    local pending=s and s.retrievalPending
    if not pending or (R.active and R.active.record==pending) then return false end
    amount=int(amount)
    if not amount or amount>pending.qty then
        R.lastMessage="Enter The Actual Quantity Received, From 0 To "..pending.qty.."."
        return false
    end
    local source=storageSource(pending.source)
    if s~=F.db.retrieval then
        s.retrieved=s.retrieved or {}
        s.retrieved[pending.id]=(s.retrieved[pending.id] or 0)+amount
    end
    s.retrievalPending=nil
    R.lastMessage=amount.." x "..C.TitleName(pending.name).." Recorded From "..pending.sourceName.."."
    if R.OnResolved then R.OnResolved(s,pending.id,amount,pending.source) end
    if s==F.db.retrieval and s.armed then
        local wants=s.armed[source]
        if wants and wants[pending.id] then
            local actual=math.min(wants[pending.id],amount)
            wants[pending.id]=math.max(0,wants[pending.id]-amount)
            local batch=R.Batch(source)
            if batch then
                batch.completed=math.min(batch.total,(batch.completed or 0)+actual)
                if actual>0 then batch.stacks=(batch.stacks or 0)+1 end
            end
            if sum(wants)==0 then
                s.armed[source]=nil
                if batch then batch.state="complete"; batch.reason=nil end
                R.lastMessage="Withdrawal Complete."
                if R.OnBatchComplete then R.OnBatchComplete(source) end
            elseif not verified then
                R.Stop(source,"Quantity Recorded. Resume Batch When Ready.",false)
            elseif batch and batch.state=="stopped" then
                R.lastMessage=batch.reason or "Batch Stopped. Resume When Ready."
            end
        end
    end
    return true
end
function R.Poll()
    if R.issuing or R.suspended then return end
    local a=R.active
    if not a then
        if R.bankAuto and R.BankAvailable() and not R.FindPending() then
            R.bankAuto=false
            local batch=R.Batch("bank")
            if batch and batch.state=="waitingBank" then R.Process("bank",false) end
        end
        return
    end
    local s,p=a.session,a.record
    local source=storageSource(p.source)
    -- Do not interpret inaccessible bank slots as an empty source.
    if source=="bank" and not R.BankAvailable() then
        R.Stop(source,"Bank Closed. Inspect Backpack And Record Actual Received Quantity.",true)
        return
    end
    local sourceNow,backpackNow=inventoryTotals(source,p.id)
    local removed=sourceNow and p.sourceTotalBefore and (p.sourceTotalBefore-sourceNow)
    local received=backpackNow and p.backpackTotalBefore and (backpackNow-p.backpackTotalBefore)
    -- Only credit a move when the selected material decreased in storage
    -- AND increased in the backpack by exactly the requested amount. Links
    -- and individual destination slots are deliberately not identity checks.
    if removed==p.qty and received==p.qty then
        R.SetActive(nil)
        R.Resolve(s,p.qty,true)
        -- This calls the public API or ESO's secure protected entry point
        -- for the next requested stack. No new move without both exact totals.
        local batch=R.Batch(source)
        if batch and batch.state=="running" then R.Process(source,false) end
        return
    end
    if clock()>=a.deadline then
        local detail=" (Source -"..tostring(removed or "?")..", Backpack +"..tostring(received or "?")..")"
        R.Stop(source,"Move Not Confirmed."..detail.." Enter Actual Received Quantity.",true)
    end
end

-- Batch authorization is separate from the saved remaining list. Only a fresh
-- user confirmation/resume or a verified predecessor may start a move.
local function clearBatch(source)
    if F.db and F.db.retrieval then
        local owner=F.db.retrieval
        if owner.armed then owner.armed[source]=nil end
        if owner.batches then owner.batches[source]=nil end
    end
    if source=="bank" then R.bankAuto=false end
end
function R.Cancel(source)
    local _,pending=R.FindPending()
    if pending and storageSource(pending.source)==source then return false end
    clearBatch(source)
    return true
end
-- Explicitly abandon a stalled withdrawal without recording any quantity
-- or replaying its move. Only the affected storage batch is canceled.
-- An in-flight request must finish/timeout before it can be discarded.
function R.DiscardPending(source)
    if R.active or R.issuing then return false end
    local owner,pending=R.FindPending()
    if not pending or storageSource(pending.source)~=source then return false end
    owner.retrievalPending=nil
    clearBatch(source)
    R.lastMessage="Stalled Batch Discarded. Items Already Moved Are Unchanged."
    return true
end
function R.Process(source,explicit)
    local wants=R.Armed(source)
    if not wants or R.FindPending() or R.suspended then return false end
    local batch=R.Batch(source)
    if explicit then
        batch=batch or createBatch(source,wants)
        batch.reason=nil
    elseif not batch or (batch.state~="running" and batch.state~="waitingBank") then return false end
    if source=="bank" and not R.BankAvailable() then
        if explicit or batch.state=="waitingBank" then
            batch.state="waitingBank"; batch.reason="Bank Request Confirmed; Visit Your Personal Bank."
            R.lastMessage=batch.reason
        else R.Stop(source,"Bank Closed. Resume When Ready.",false) end
        return false
    end
    local ok,why=R.CanWithdraw(source)
    if not ok then R.Stop(source,why,false); return false end
    local snap=R.Snapshot(source,wants)
    local plan=R.Next(snap,wants)
    if not plan then
        local available=false
        for id,qty in pairs(wants) do if qty>0 and (snap.stock[id] or 0)>0 then available=true; break end end
        local reason=available and "Backpack Full Or No Compatible Stack. Free Space And Resume." or "Insufficient Available Stock. Remaining Requests Saved."
        R.Stop(source,reason,false)
        return false
    end
    batch.state="running"; batch.reason=nil
    -- A bank visit consumes its pending authorization once it starts.
    if source=="bank" then R.bankAuto=false end
    return R.Request(source,wants,plan)
end
function R.Confirm(source,wants)
    if source~="bank" and source~="craft" then return false end
    if R.FindPending() then R.lastMessage="Resolve The Previous Withdrawal First."; return false end
    local copy={}
    for id,qty in pairs(wants or {}) do if int(id) and id>0 and int(qty) and qty>0 then copy[id]=qty end end
    if next(copy)==nil then R.lastMessage="Select A Material And Enter A Quantity."; return false end
    F.db.retrieval=F.db.retrieval or {}
    F.db.retrieval.armed=F.db.retrieval.armed or {}
    F.db.retrieval.armed[source]=copy
    createBatch(source,copy)
    R.lastMessage="Withdrawal Confirmed."
    R.Process(source,true)
    return true
end
