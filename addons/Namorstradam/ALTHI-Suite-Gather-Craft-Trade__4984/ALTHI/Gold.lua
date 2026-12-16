-- Actual currency accounting is independent of material estimates and harvest resets.
local A = ALTHarvestItems
local function L(key) return A:T(key) end
local function stamp() return GetTimeStamp and GetTimeStamp() or 0 end
local function reasonIs(reason, name) return _G['CURRENCY_CHANGE_REASON_'..name]~=nil and reason==_G['CURRENCY_CHANGE_REASON_'..name] end
local function freshLive() return {running=false,elapsed=0,expenses=0,refunds=0,counts={},fishOld={},imports={},receipts={},expenseOnly=true} end
function A:GoldState()
    self.db.gold=self.db.gold or {schema=1,characters={},bank=0,bankKnown=false,opening=0,income=0,expenses=0,adjustment=0,categories={},purchases={},nextId=0,started=stamp(),live=freshLive()}
    local g=self.db.gold; g.live=g.live or freshLive(); local live=g.live
    if not live.receipts then
        live.receipts={}
        for _,entry in ipairs(g.purchases) do if live.imports[entry.id] then live.receipts[#live.receipts+1]=self.Copy(entry) end end
    end
    if not live.expenseOnly then
        if (live.refunds or 0)>0 then live.breakEven=nil end
        live.expenseOnly=true -- Preserve old fields, but no estimated refunds in the live formula.
    end
    return g
end
function A:GoldCharacterId() return GetCurrentCharacterId and tostring(GetCurrentCharacterId()) or 'unknown' end
function A:GoldRoster()
    local roster={}
    if GetNumCharacters and GetCharacterInfo then
        for i=1,GetNumCharacters() do
            local name,_,_,_,_,_,id=GetCharacterInfo(i)
            if id then roster[tostring(id)]=zo_strformat('<<1>>',name) end
        end
    end
    if not next(roster) then roster[self:GoldCharacterId()]=GetUnitName and GetUnitName('player') or '?' end
    return roster
end
function A:GoldWealth()
    local g=self:GoldState(); local total=g.bankKnown and g.bank or 0; local known,all=0,0
    for id in pairs(self:GoldRoster()) do
        all=all+1
        if g.characters[id] then total=total+g.characters[id].balance; known=known+1 end
    end
    return total,known,all
end
function A:GoldSynchronize()
    if not GetCurrencyAmount or not CURT_MONEY then return end
    local g=self:GoldState(); local id=self:GoldCharacterId(); local roster=self:GoldRoster()
    if self.goldLoginCharacter~=id then
        self.goldLoginCharacter=id; self.db.ui.goldCharacter=id
    end
    local current=GetCurrencyAmount(CURT_MONEY,CURRENCY_LOCATION_CHARACTER)
    local bank=GetCurrencyAmount(CURT_MONEY,CURRENCY_LOCATION_BANK)
    if type(current)~='number' or type(bank)~='number' then return end
    local c=g.characters[id]
    if not c then
        c={name=roster[id] or '?',balance=current,opening=current,income=0,expenses=0,adjustment=0,categories={}}
        g.characters[id]=c; g.opening=g.opening+current
    else
        local difference=current-c.balance
        c.adjustment=c.adjustment+difference; g.adjustment=g.adjustment+difference
        c.balance=current; c.name=roster[id] or c.name
    end
    if g.bankKnown then g.adjustment=g.adjustment+bank-g.bank else g.opening=g.opening+bank end
    g.bank=bank; g.bankKnown=true; c.seen=stamp()
    -- Remove deleted characters from the scope without inventing expenditure.
    local removed=0
    for charId,char in pairs(g.characters) do if not roster[charId] and not char.retired then removed=removed+char.balance; char.retired=true end end
    g.adjustment=g.adjustment-removed
    self.goldReady=true; self:QueueRefresh()
end
function A:GoldCategory(reason,delta)
    local map={TRADINGHOUSE_LISTING='GOLD_LISTING',TRADINGHOUSE_REFUND='GOLD_REFUND',TRADINGHOUSE_PURCHASE='GOLD_GUILD_BUY',VENDOR_REPAIR='GOLD_REPAIR',TRAVEL_GRAVEYARD='GOLD_TRAVEL',MAIL='GOLD_MAIL',CASH_ON_DELIVERY='GOLD_COD',TRADE='GOLD_TRADE',QUESTREWARD='GOLD_QUEST',LOOT='GOLD_LOOT',LOOT_STOLEN='GOLD_LOOT',LOOT_CURRENCY_CONTAINER='GOLD_LOOT',VENDOR='GOLD_VENDOR',BUYBACK='GOLD_VENDOR'}
    for name,key in pairs(map) do if reasonIs(reason,name) then return key end end
    return 'GOLD_OTHER'
end
function A:GoldAccrue()
    local live=self:GoldState().live; local now=self.Now()
    if live.running and self.goldLiveAt then live.elapsed=live.elapsed+math.max(0,now-self.goldLiveAt) end
    self.goldLiveAt=live.running and now or nil
end
function A:GoldCurrency(_,currency,location,newAmount,oldAmount,reason)
    if currency~=CURT_MONEY or not self.goldReady then return end
    local g=self:GoldState(); local c=g.characters[self:GoldCharacterId()]
    if not c or type(newAmount)~='number' or type(oldAmount)~='number' then return end
    if location==CURRENCY_LOCATION_BANK then
        -- Bank movement is represented by the character-side event; never count twice.
        g.bank=newAmount; g.bankKnown=true; self:QueueRefresh(); return
    end
    if location~=CURRENCY_LOCATION_CHARACTER then return end
    local transfer=reasonIs(reason,'BANK_DEPOSIT') or reasonIs(reason,'BANK_WITHDRAWAL')
    if reasonIs(reason,'PLAYER_INIT') then self:GoldSynchronize(); return end
    if c.balance==newAmount then return end -- Repeated snapshot/event, already observed.
    -- Event old/new carry the actual movement; snapshot gaps remain explicit adjustments.
    local gap=oldAmount-c.balance
    c.adjustment=c.adjustment+gap; g.adjustment=g.adjustment+gap
    c.balance=newAmount; c.seen=stamp()
    local delta=newAmount-oldAmount
    if delta==0 then return end
    if transfer then self:QueueRefresh(); return end
    local key=self:GoldCategory(reason,delta); local amount=math.abs(delta)
    local side=delta>0 and 'income' or 'expenses'
    for _,target in ipairs({g,c}) do
        target[side]=target[side]+amount
        target.categories[key]=target.categories[key] or {income=0,expenses=0}
        target.categories[key][side]=target.categories[key][side]+amount
    end
    self:GoldAccrue()
    local live=g.live
    if live.running then
        if delta<0 then live.expenses=live.expenses+amount
        end
    end
    if delta<0 then
        g.nextId=g.nextId+1
        local purchase={id=g.nextId,charId=self:GoldCharacterId(),category=key,amount=amount,at=stamp()}
        local pending=self.goldPendingPurchase
        if key=='GOLD_GUILD_BUY' and pending and pending.price==amount and self.Now()-pending.at<=30 then
            purchase.item=pending.name; purchase.count=pending.count
        end
        if key=='GOLD_GUILD_BUY' then self.goldPendingPurchase=nil end
        -- Keep a bounded recent expense picker, not an unbounded account history.
        table.insert(g.purchases,purchase); if #g.purchases>200 then table.remove(g.purchases,1) end
        if live.running then
            live.imports[purchase.id]=true; live.receipts[#live.receipts+1]=self.Copy(purchase)
            if #live.receipts>200 then table.remove(live.receipts,1) end
        end
    end
    if delta>0 and key=='GOLD_MAIL' and self.GoldQueueMailCredit then self:GoldQueueMailCredit(amount,self:GoldCharacterId()) end
    self:GoldCheckBreakEven(); self:QueueRefresh()
end
function A:GoldValue()
    local live=self:GoldState().live; local value,missing=0,0
    for id,count in pairs(live.counts) do
        if count>0 and self.db.catalog[id] and self:IsEnabled(id) then
            local price=self:Price(id)
            if price then value=value+count*price else missing=missing+1 end
        end
    end
    return value,missing
end
function A:GoldCheckBreakEven()
    local live=self:GoldState().live; local value=self:GoldValue()
    if live.running and not live.breakEven and live.expenses>0 and value>=live.expenses then
        self:GoldAccrue(); live.breakEven=live.elapsed
    end
end
function A:GoldMaterial(id,count)
    local live=self:GoldState().live
    if not live.running or count<=0 or not self:IsEnabled(id) then return end
    if self.IsFiletableLink and self:IsFiletableLink(self.Link(id)) and live.fishOld[id]==nil then
        live.fishOld[id]=math.max(0,((self.castBackpack or {})[id] or 0)-(live.counts[id] or 0))
    end
    live.counts[id]=(live.counts[id] or 0)+count
    self:GoldCheckBreakEven()
end
function A:GoldFilleted(before,removed,meat,roe)
    local live=self:GoldState().live
    if before.goldLive~=live then return end
    local entirely=live.running
    for id,n in pairs(removed) do
        local old=math.min(live.fishOld[id] or math.max(0,(before.counts[id] or 0)-(live.counts[id] or 0)),n)
        local recent=n-old
        if old>0 or (live.counts[id] or 0)<recent then entirely=false end
        live.fishOld[id]=math.max(0,(live.fishOld[id] or math.max(0,(before.counts[id] or 0)-(live.counts[id] or 0)))-old)
        live.counts[id]=math.max(0,(live.counts[id] or 0)-recent)
    end
    if entirely then
        live.counts[33753]=(live.counts[33753] or 0)+meat
        live.counts[64222]=(live.counts[64222] or 0)+roe
    end
    self:GoldCheckBreakEven()
end
function A:GoldToggleLive()
    self:GoldAccrue(); local live=self:GoldState().live
    if not live.started then live.started=stamp(); live.startCapital=self:GoldWealth() end
    live.running=not live.running; self.goldLiveAt=live.running and self.Now() or nil
    self:QueueRefresh()
end
function A:GoldImportExpense(id)
    local g=self:GoldState(); local live=g.live
    for _,entry in ipairs(g.purchases) do
        if entry.id==id and not live.imports[id] then
            live.expenses=live.expenses+entry.amount; live.imports[id]=true
            live.receipts[#live.receipts+1]=self.Copy(entry)
            if #live.receipts>200 then table.remove(live.receipts,1) end
            -- A changed investment target needs a new first-crossing measurement.
            live.breakEven=nil; self:GoldCheckBreakEven(); self:QueueRefresh(); return true
        end
    end
    return false
end
function A:GoldResetLive() self:GoldAccrue(); self:GoldState().live=freshLive(); self.goldLiveAt=nil; self:QueueRefresh() end
function A:GoldResetAll()
    self:GoldSynchronize(); local g=self:GoldState()
    g.opening=self:GoldWealth(); g.income=0; g.expenses=0; g.adjustment=0; g.categories={}; g.started=stamp(); g.purchases={}
    for _,c in pairs(g.characters) do c.opening=c.balance; c.income=0; c.expenses=0; c.adjustment=0; c.categories={} end
    self:QueueRefresh() -- Live experiment and its imported expenses are deliberately retained.
end
local oldAccepted=A.AcceptedHarvest
function A:AcceptedHarvest(id,count)
    local accepted=oldAccepted(self,id,count)
    -- Called only after Harvest validated a real selected find. The live ledger
    -- remains independent even when the main gathering session is paused.
    self:GoldMaterial(id,count)
    return accepted
end
local oldSnapshot=A.ProcessingSnapshot
function A:ProcessingSnapshot()
    local snapshot=oldSnapshot(self); snapshot.goldLive=self:GoldState().live; return snapshot
end
local oldSelect=A.SelectActivity
function A:SelectActivity(tab)
    -- Gathering still updates both sessions while the player reads the gold panel.
    if self.db.ui.activity=='gold' and tab~='gold' and not self.goldManualSelection then return end
    oldSelect(self,tab)
end
local oldInitialize=A.Initialize
function A:Initialize()
    oldInitialize(self)
    local g=self:GoldState(); g.live.running=false; self.goldLiveAt=nil
    for _,spec in ipairs({{'ALTHI_GOLD_RESET', 'GOLD_RESET_ALL_CONFIRM',function() self:GoldResetAll() end},
        {'ALTHI_GOLD_LIVE_RESET','GOLD_RESET_LIVE_CONFIRM',function() self:GoldResetLive() end}}) do
        ZO_Dialogs_RegisterCustomDialog(spec[1],{title={text=L('GOLD_MODULE')},mainText={text=L(spec[2])},buttons={{text=L('RESET'),callback=spec[3]},{text=L('CANCEL')}}})
    end
    if not GetCurrencyAmount or not GetCurrentCharacterId then return end
    EVENT_MANAGER:RegisterForEvent('ALTHIGold',EVENT_PLAYER_ACTIVATED,function()
        self:GoldSynchronize(); self.goldLiveAt=self:GoldState().live.running and self.Now() or nil
    end)
    EVENT_MANAGER:RegisterForEvent('ALTHIGold',EVENT_PLAYER_DEACTIVATED,function() self:GoldAccrue(); self.goldLiveAt=nil; self.goldReady=false end)
    EVENT_MANAGER:RegisterForEvent('ALTHIGold',EVENT_CURRENCY_UPDATE,function(...) self:GoldCurrency(...) end)
    if EVENT_TRADING_HOUSE_CONFIRM_ITEM_PURCHASE and GetTradingHouseSearchResultItemInfo then
        EVENT_MANAGER:RegisterForEvent('ALTHIGoldPurchase',EVENT_TRADING_HOUSE_CONFIRM_ITEM_PURCHASE,function(_,index)
            self.goldPendingPurchase=nil
            if not index then return end
            local _,name,_,count,_,_,price,currency=GetTradingHouseSearchResultItemInfo(index)
            if name and name~='' and currency==CURT_MONEY then
                self.goldPendingPurchase={name=zo_strformat(SI_TOOLTIP_ITEM_NAME,name),count=count,price=price,at=self.Now()}
            end
        end)
        for _,event in ipairs({EVENT_TRADING_HOUSE_ERROR,EVENT_CLOSE_TRADING_HOUSE}) do
            EVENT_MANAGER:RegisterForEvent('ALTHIGoldPurchase',event,function() self.goldPendingPurchase=nil end)
        end
    end
    -- This event has no documented native currency-type filter. Reject other
    -- currencies/locations immediately; do not invent a filter constant.
end
