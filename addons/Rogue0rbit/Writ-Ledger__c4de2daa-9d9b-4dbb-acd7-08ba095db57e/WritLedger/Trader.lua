-- One visit, one immutable basket. ESO owns the search and purchase slots.
-- Abort on user intervention, unexpected responses or a change of trader.
local W=WritLedger
local SEARCH=TRADING_HOUSE_RESULT_SEARCH_PENDING
local BUY=TRADING_HOUSE_RESULT_PURCHASE_PENDING
local DIALOG="WRIT_LEDGER_BASKET"
local visit,registered
local search,planNext,buyNext,accept
local function later(v,ms,fn)
    zo_callLater(function() if visit==v then fn(v) end end,ms)
end
local function status(msg)
    W.shopStatus=msg
    W.render()
end
local function stop(msg)
    local v=visit
    if not v then return end
    visit=nil
    if v.task then CancelMatchTradingHouseItemNames(v.task) end
    W.shopStatus=nil
    if v.dialog and ZO_Dialogs_IsShowing(DIALOG) then ZO_Dialogs_ReleaseDialog(DIALOG) end
    if v.sent then
        -- A missing response is ambiguous. Keep the reservation until delivery
        -- or explicit reconciliation by the player. Never retry the purchase.
        msg="Unconfirmed order. Check mail before resetting."
    end
    if not v.reported then W.resetScanReport(msg or "No completed scan this visit.") end
    if msg then W.message(msg) else W.render() end
end
function W.stopTrading() stop() end
local function active(v)
    if v~=visit then return false end
    if not W.online or not W.sv.trade or W.brewing or W.inFlight
        or IsUnitInCombat("player") or IsUnitDead("player")
        or GetInteractionType()~=INTERACTION_TRADINGHOUSE
        or v.guild~=GetSelectedTradingHouseGuildId() or not CanBuyFromTradingHouse(v.guild) then
        stop() return false
    end
    return true
end
local function money()
    return GetCurrencyAmount(CURT_MONEY,CURRENCY_LOCATION_CHARACTER)
end
local function busy()
    return TRADING_HOUSE_SEARCH and (TRADING_HOUSE_SEARCH:IsAwaitingResponse()
        or TRADING_HOUSE_SEARCH.waitingToSearch)
end
local function interrupt()
    stop("Trader changed or busy. Shopping stopped.")
end
local function waiting(v,kind)
    local req={kind=kind}
    v.wait=req
    later(v,15000,function()
        if v.wait==req then stop("Trader timed out. Reopen to scan again.") end
    end)
end
-- Resolve the client's own localised trading names, then group their hashes
-- into searches. If name matching is unavailable or comes back empty, search
-- only the needed categories individually. Always verify the actual item ID.
local function category(id)
    if id==W.solvent[199] then return ITEMTYPE_POTION_BASE end
    if id==W.solvent[239] then return ITEMTYPE_POISON_BASE end
    if W.traits[id] then return ITEMTYPE_REAGENT end
    local t=GetItemLinkItemType(W.material(id).link)
    return t and t>0 and t or ITEMTYPE_INGREDIENT
end
local function addCategory(v,id)
    local kind=category(id)
    if not v.categories[kind] then
        v.categories[kind]=true
        v.queries[#v.queries+1]={filter=TRADING_HOUSE_FILTER_TYPE_ITEM,values={kind}}
    end
end
local function fallbackQueries(v)
    for _,id in ipairs(v.book.ids) do addCategory(v,id) end
end
local function nextQuery(v)
    if v.query==#v.queries and v.report.matched==0 then fallbackQueries(v) end
    if v.query<#v.queries then
        v.query=v.query+1
        v.page=0
        later(v,100,search)
    else
        v.wallet=money()
        v.balance=math.min(v.wallet,W.sv.tradeLimit)
        v.lines,v.basket,v.total,v.cursor={},{},0,1
        later(v,30,planNext)
    end
end
local function finishNames(v)
    if not active(v) then return end
    v.matching=false
    for i=1,#v.hashes,v.maxHashes do
        local values={}
        for k=i,math.min(i+v.maxHashes-1,#v.hashes) do values[#values+1]=v.hashes[k] end
        v.queries[#v.queries+1]={filter=TRADING_HOUSE_FILTER_TYPE_NAME_HASH,values=values}
    end
    for _,id in ipairs(v.book.ids) do
        if not v.resolved[id] then addCategory(v,id) end
    end
    v.query=1
    search(v)
end
local function matchNext(v)
    if not active(v) then return end
    local id=v.book.ids[v.matchIndex]
    if not id then return finishNames(v) end
    if busy() or ZO_Dialogs_IsShowingDialog() then return interrupt() end
    local term=GetItemLinkTradingHouseItemSearchName(W.material(id).link)
    if not term or term=="" then term=W.material(id).name end
    local helper=ZO_TradingHouseNameSearchFeature_Shared
    if helper and helper.MakeExactSearchText then term=helper.MakeExactSearchText(term) end
    local task=MatchTradingHouseItemNames(term)
    if not task then return finishNames(v) end
    v.task=task
    later(v,1800,function()
        if v.task~=task then return end
        v.task=nil
        CancelMatchTradingHouseItemNames(task)
        finishNames(v)
    end)
end
local function matched(_,task,count)
    local v=visit
    if not v or not v.matching or task~=v.task then return end
    v.task=nil
    local id=v.book.ids[v.matchIndex]
    if count and count>0 and count<=v.maxHashes then
        for k=1,count do
            local _,hash=GetMatchTradingHouseItemNamesResult(task,k)
            if hash and hash~=0 then
                if not v.usedHash[hash] then
                    v.usedHash[hash]=true
                    v.hashes[#v.hashes+1]=hash
                end
                v.resolved[id]=true
            end
        end
    end
    v.matchIndex=v.matchIndex+1
    later(v,16,matchNext)
end
local function startQueries(v)
    v.queries,v.categories,v.hashes,v.usedHash,v.resolved={},{},{},{},{}
    v.report=W.newScan(v.book)
    local max=GetMaxTradingHouseFilterExactTerms(TRADING_HOUSE_FILTER_TYPE_NAME_HASH)
    v.maxHashes=math.max(1,math.min(40,max or 0))
    if not max or max<=0 then return finishNames(v) end
    if ZO_Dialogs_IsShowingDialog() then return interrupt() end
    v.matching,v.matchIndex=true,1
    status("Looking up missing ingredients...")
    ClearAllTradingHouseSearchTerms()
    matchNext(v)
end
local function readPage(v)
    local n,page,more=GetTradingHouseSearchResultsInfo()
    if page~=v.page or not n or n<0 then return interrupt() end
    if v.buying then return buyNext(v) end
    v.report.pages=v.report.pages+1
    for i=1,n do W.collect(v,i,page) end
    if more and n>0 then
        v.page=page+1
        later(v,140,search)
    else
        nextQuery(v)
    end
end
search=function(v)
    if not active(v) then return end
    if busy() or ZO_Dialogs_IsShowingDialog() then return interrupt() end
    local delay=GetTradingHouseCooldownRemaining()
    if delay>0 then return later(v,math.min(delay+60,3500),search) end
    local reuse=v.applied==v.query
    if not reuse then
        local q=v.queries[v.query]
        ClearAllTradingHouseSearchTerms()
        if not SetTradingHouseFilter(q.filter,unpack(q.values)) then
            if not v.buying and q.filter==TRADING_HOUSE_FILTER_TYPE_NAME_HASH then
                fallbackQueries(v)
                return nextQuery(v)
            end
            return stop("Could not apply the material filter.")
        end
    end
    status((v.buying and "Rechecking" or "Scanning").." trader page "..(v.page+1).."...")
    waiting(v,SEARCH)
    v.applied=v.query
    ExecuteTradingHouseSearch(v.page,TRADING_HOUSE_SORT_SALE_PRICE_PER_UNIT,true,reuse)
end
local function ensureDialog()
    if registered then return end
    ZO_Dialogs_RegisterCustomDialog(DIALOG,{
        canQueue=false,gamepadInfo={dialogType=GAMEPAD_DIALOGS.BASIC},
        title={text="Writ Ledger"},
        mainText={text=function(dialog) return dialog.data.summary end},
        buttons={
            {keybind="DIALOG_PRIMARY",text="Buy basket",callback=function(dialog)
                local v=dialog.data
                if v==visit and v.dialog then
                    v.dialog=false
                    later(v,320,accept)
                end
            end},
            {keybind="DIALOG_NEGATIVE",text="Cancel",callback=function(dialog)
                if dialog.data==visit then visit.dialog=false stop("No gold spent.") end
            end}
        },
        finishedCallback=function(dialog)
            if dialog.data==visit and visit and visit.dialog then
                visit.dialog=false stop("No gold spent.")
            end
        end
    })
    registered=true
end
local function review(v)
    local reason=W.reportScan(v)
    v.reported=true
    if #v.basket==0 then return stop(reason) end
    -- Buy later pages first. Removing a row from a later page does not
    -- normally shift earlier rows. Each UID is checked again regardless.
    table.sort(v.basket,function(a,b)
        if a.query~=b.query then return a.query>b.query end
        if a.page~=b.page then return a.page>b.page end
        return a.index>b.index
    end)
    local header=string.format("%d stacks   /   %d gold",#v.basket,v.total)
    if W.sv.chat then
        d("|cEAC17CWrit Ledger|r  "..header)
        for _,s in ipairs(v.lines) do d(s) end
        if v.book.missing>0 then d("Skipped "..v.book.missing.." materials without TSC prices.") end
    end
    if W.sv.autoBuy and not v.manual then return accept(v) end
    if ZO_Dialogs_IsShowingDialog() then return interrupt() end
    ensureDialog()
    local lines={header,"Max 115% of TSC per unit."}
    if v.manual then lines[#lines+1]="Some listing details are hidden." end
    if v.larger then lines[#lines+1]="Includes larger stacks. Check quantities." end
    for i=1,math.min(#v.lines,5) do lines[#lines+1]=v.lines[i] end
    if #v.lines>5 then
        lines[#lines+1]="Plus "..(#v.lines-5).." more materials."
        if not W.sv.chat then for _,s in ipairs(v.lines) do d(s) end end
        lines[#lines+1]="Full list in chat."
    end
    v.summary=table.concat(lines,"\n")
    v.dialog=true
    status("Review the trader basket.")
    ZO_Dialogs_ShowGamepadDialog(DIALOG,v)
    later(v,800,function()
        if v.dialog and not ZO_Dialogs_IsShowing(DIALOG) then stop("No confirmation. Nothing bought.") end
    end)
end
planNext=function(v)
    if not active(v) then return end
    local id=v.book.ids[v.cursor]
    if not id then return review(v) end
    local item=v.book.items[id]
    local list,n,cost=W.bestStacks(item,v.balance-v.total)
    if n>0 then
        for _,o in ipairs(list) do
            v.basket[#v.basket+1]=o
            if o.manual then v.manual=true end
        end
        item.sent=0
        item.stats.selected=n
        v.total=v.total+cost
        local extra=""
        if n>item.cap then
            v.larger=true
            extra=" (need "..item.need..")"
        end
        v.lines[#v.lines+1]=string.format("%s  x%d%s   %dg",W.material(id).name,n,extra,cost)
    end
    v.cursor=v.cursor+1
    later(v,16,planNext)
end
accept=function(v)
    if not active(v) or v.buying then return end
    if v.total>money() or v.total>W.sv.tradeLimit then return stop("Budget changed. Reopen the trader.") end
    v.buying,v.next,v.spent=true,1,0
    buyNext(v)
end
buyNext=function(v)
    if not active(v) or v.wait then return end
    local order=v.basket[v.next]
    if not order then
        return stop("Spent "..v.spent.." gold. Check deliveries.")
    end
    if busy() or ZO_Dialogs_IsShowingDialog() then return interrupt() end
    local n,page=GetTradingHouseSearchResultsInfo()
    if v.applied~=order.query or page~=order.page then
        v.query=order.query
        v.page=order.page
        return search(v)
    end
    local actual
    for i=1,n do
        local a=W.listing(i,page,v.query)
        if a and a.uid==order.uid then actual=a break end
    end
    if not actual or actual.id~=order.id or actual.qty~=order.qty
        or actual.cost~=order.cost or actual.seller~=order.seller or actual.link~=order.link then
        return stop("Listing changed. Reopen to rescan.")
    end
    local id=order.id
    local item=v.book.items[id]
    local p=W.refresh()
    if not p or p.active then return stop("Writ list changed. Shopping stopped.") end
    p=W.shopPlan(p)
    local incoming=W.sv.incoming[id]
    local left=(p.need[id] or 0)-(p.stock[id] or 0)-(incoming and incoming.n or 0)
    local allowed=item.stats.selected
    if not p.need[id] or left~=item.need-item.sent or item.sent+order.qty>allowed
        or (allowed>item.cap and not W.sv.flexStacks) then
        return stop("Ingredient count changed. Reopen to rescan.")
    end
    local ref=W.spot(id,actual.link)
    if not ref or not W.priceOK(actual.cost,actual.qty,math.min(ref,item.spot))
        or v.spent+actual.cost>math.min(W.sv.tradeLimit,v.total) or actual.cost>money() then
        return stop("Price or balance changed. Shopping stopped.")
    end
    if IsProtectedFunction("SetPendingItemPurchase") or IsProtectedFunction("ConfirmPendingItemPurchase") then
        return stop("ESO requires manual purchases on this client.")
    end
    status("Buying "..v.next.." / "..#v.basket.."   "..W.material(id).name)
    -- No yield between reading this exact listing, selecting its index
    -- and confirming it. Never confirm a player-created purchase dialog.
    W.sv.goals[id]={need=p.need[id],total=p.need[id]+item.cap-item.need}
    W.reserveOrder(id,order.qty,p.stock[id] or 0)
    v.sent=order
    waiting(v,BUY)
    ClearPendingItemPurchase()
    SetPendingItemPurchase(actual.index)
    if visit~=v or v.sent~=order then return end
    if ZO_Dialogs_IsShowingDialog() then
        stop("Confirm this purchase manually.") return
    end
    ConfirmPendingItemPurchase()
end

local function response(_,kind,result)
    local v=visit
    if not v or not v.wait or kind==TRADING_HOUSE_RESULT_NAME_MATCH_PENDING then return end
    if kind~=v.wait.kind then return interrupt() end
    v.wait=nil
    if result~=TRADING_HOUSE_RESULT_SUCCESS then
        if v.sent then W.releaseOrder(v.sent.id,v.sent.qty) v.sent=nil end
        return stop("Trader request failed. Reopen to rescan.")
    end
    if kind==BUY then
        local o=v.sent
        if not o then return interrupt() end
        v.sent=nil
        local t=v.book.items[o.id]
        t.sent=t.sent+o.qty
        v.spent=v.spent+o.cost
        v.next=v.next+1
        W.changed()
        later(v,350,buyNext)
    elseif kind==SEARCH then
        later(v,80,function(s) if active(s) then readPage(s) end end)
    end
end
local function awaiting(_,kind)
    local v=visit
    if not v or not v.guild or (v.matching and kind==TRADING_HOUSE_RESULT_NAME_MATCH_PENDING) then return end
    if not v.wait or v.wait.kind~=kind or v.wait.started then return interrupt() end
    v.wait.started=true
end
local function begin(v)
    v.tries=v.tries+1
    if v.tries>30 then return stop("Trader or TSC unavailable. No gold spent.") end
    if not W.online or not W.sv.trade or IsUnitInCombat("player") or IsUnitDead("player") then return stop() end
    local guild=GetSelectedTradingHouseGuildId()
    if not W.indexed or not guild or guild==0 or busy() or not CanBuyFromTradingHouse(guild)
        or GetInteractionType()~=INTERACTION_TRADINGHOUSE then return later(v,300,begin) end
    local p=W.refresh()
    if W.readingRecipes() then return later(v,300,begin) end
    if not p or p.active or p.missing==0 then return stop() end
    local book=W.orderBook(p)
    if book.loading and v.tries<24 then return later(v,300,begin) end
    if #book.ids==0 then
        if book.unavailable then return stop("Install TSC Price Fetcher to shop.") end
        if book.missing>0 then return stop("TSC prices unavailable. Nothing bought.") end
        for id in pairs(p.need) do
            if W.outstanding(p,id)>0 and not p.shopNeed[id] then
                return stop("Check craft shopping switches and recipes.")
            end
        end
        return stop("Waiting for purchased ingredients.")
    end
    v.book,v.guild,v.page,v.seen=book,guild,0,{}
    startQueries(v)
end
function W.traderEvents(listen)
    listen(EVENT_MATCH_TRADING_HOUSE_ITEM_NAMES_COMPLETE,matched)
    listen(EVENT_OPEN_TRADING_HOUSE,function()
        if visit or not W.online or not W.sv.trade then return end
        W.resetScanReport("Waiting for the trader.")
        visit={tries=0}
        later(visit,650,begin)
    end)
    listen(EVENT_CLOSE_TRADING_HOUSE,W.stopTrading)
    listen(EVENT_TRADING_HOUSE_SELECTED_GUILD_CHANGED,function(_,id)
        if visit and visit.guild and visit.guild~=id then interrupt() end
    end)
    listen(EVENT_TRADING_HOUSE_AWAITING_RESPONSE,awaiting)
    listen(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED,response)
    local function failed()
        if visit and visit.guild then stop("Trader unavailable. Shopping stopped.") end
    end
    listen(EVENT_TRADING_HOUSE_ERROR,failed)
    listen(EVENT_TRADING_HOUSE_RESPONSE_TIMEOUT,failed)
    listen(EVENT_TRADING_HOUSE_OPERATION_TIME_OUT,failed)
end
function W.resetOrders()
    if visit or GetInteractionType()==INTERACTION_TRADINGHOUSE then
        return W.message("Close the trader before resetting.")
    end
    W.sv.incoming={}
    W.sv.goals={}
    W.refresh()
    W.message("Delivery reservations cleared.")
end
