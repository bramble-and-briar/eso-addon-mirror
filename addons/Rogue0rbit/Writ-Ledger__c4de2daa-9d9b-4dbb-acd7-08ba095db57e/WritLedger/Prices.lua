-- TSC sale averages only. Never substitute a vendor value, listing price or
-- another server's hard-coded price table. No dependency code is bundled.
local W=WritLedger
local try=pcall or function(fn,...) return true,fn(...) end
local function valid(n)
    return type(n)=="number" and n>0 and n<math.huge
end
function W.spot(id,link)
    link=link or W.material(id).link
    local api=TSCPriceDataAPI
    if api and type(api.GetItemData)=="function" then
        local ok,data=try(api.GetItemData,api,link)
        if ok and data~=nil and data==api.LOADING then return nil,"loading" end
        if ok and type(data)=="table" then
            local avg=tonumber(data.avgPrice)
            if valid(avg) then return avg end
        end
        return nil,"unpriced"
    end
    if api and type(api.GetPrice)=="function" then
        local ok,gold=try(api.GetPrice,api,link)
        if ok and gold~=nil and gold==api.LOADING then return nil,"loading" end
        if ok and valid(gold) then return gold end
        return nil,"unpriced"
    end
    if LibPrice and type(LibPrice.ItemLinkToPriceGold)=="function" then
        local ok,gold,source,field=try(LibPrice.ItemLinkToPriceGold,link,"tsc")
        if ok and source=="tsc" and (field=="avgPrice" or field=="tscPrice")
           and valid(gold) then return gold end
        return nil,"unpriced"
    end
    return nil,"unavailable"
end
-- Compare unrounded stack totals. The tiny tolerance handles a decimal
-- average stored as a binary float without admitting an extra gold piece.
function W.priceOK(cost,qty,spot)
    return valid(cost) and valid(qty) and valid(spot)
        and cost*100<=qty*spot*115+0.0000001
end
function W.roundOrder(n)
    return n>0 and math.ceil(n/10)*10 or 0
end

-- A purchase can arrive after the next kiosk opens. Keep reservations across
-- visits and UI reloads, separate from actual ingredients available to brew.
function W.updateIncoming(stock)
    for id,r in pairs(W.sv.incoming) do
        local have=stock[id] or 0
        if have>r.high then
            r.n=math.max(0,r.n-(have-r.high))
            r.high=have
        end
        if r.n<=0 then W.sv.incoming[id]=nil end
    end
end
function W.outstanding(p,id)
    local r=W.sv.incoming[id]
    return math.max(0,(p.need[id] or 0)-(p.stock[id] or 0)-(r and r.n or 0))
end
function W.reserveOrder(id,n,stock)
    local r=W.sv.incoming[id] or {n=0,high=stock}
    r.n=r.n+n
    W.sv.incoming[id]=r
end
function W.releaseOrder(id,n)
    local r=W.sv.incoming[id]
    if r then
        r.n=r.n-n
        if r.n<=0 then W.sv.incoming[id]=nil end
    end
end
-- Keep a partially filled target across kiosks. Buying 65 of a 70 target
-- leaves room for at most five more, even after those 65 arrive by mail.
function W.target(p,id)
    local n=W.outstanding(p,id)
    local cap=W.roundOrder(n)
    local prior=W.sv.goals[id]
    if prior and prior.need==p.need[id] then
        local remaining=prior.total-(p.stock[id] or 0)
        local r=W.sv.incoming[id]
        cap=math.min(cap,math.max(n,remaining-(r and r.n or 0)))
    end
    return cap
end
function W.orderBook(p)
    p=W.shopPlan(p)
    local book={ids={},items={},missing=0,unpriced={}}
    for id in pairs(p.need) do
        local n=W.outstanding(p,id)
        if n>0 then
            local spot,reason=W.spot(id)
            if spot then
                book.ids[#book.ids+1]=id
                book.items[id]={id=id,need=n,cap=W.target(p,id),spot=spot,offers={},flex=W.sv.flexStacks}
            else
                book.missing=book.missing+1
                book.unpriced[#book.unpriced+1]=id
                if reason=="loading" then book.loading=true end
                if reason=="unavailable" then book.unavailable=true end
            end
        end
    end
    table.sort(book.ids)
    return book
end
function W.printPrices()
    local p=W.refresh()
    if not p then return end
    local book=W.orderBook(p)
    d("|cEAC17CWrit Ledger|r  TSC per unit • 115% limit • targets")
    for _,v in ipairs(W.lines(p)) do
        if v.buy>0 then
            local t=book.items[v.id]
            local detail=W.outstanding(p,v.id)==0 and "awaiting delivery" or "no TSC price"
            if p.shopNeed and not p.shopNeed[v.id] then detail="shopping off or recipe unknown" end
            if t then detail=string.format("%.2fg  /  max %.2fg  /  need %d  /  target %d",t.spot,t.spot*1.15,t.need,t.cap) end
            d(v.name.."  "..detail)
        end
    end
end

-- A listing is indivisible. Search the reachable quantities for this one
-- ingredient, maximising fill up to the rounded target, then minimising the
-- entire gold cost, then preferring fewer purchases. Each UID is used once.
function W.bestStacks(item,budget)
    local cap=item.cap
    local dp={[0]={cost=0,count=0}}
    local top,larger=0,nil
    for _,o in ipairs(item.offers) do
        local eligible=o.cost<=budget and W.priceOK(o.cost,o.qty,item.spot)
        if eligible and o.qty>cap and item.flex then
            if not larger or o.qty<larger.qty or (o.qty==larger.qty and o.cost<larger.cost) then
                larger=o
            end
        elseif eligible and o.qty<=cap then
            for q=math.min(top,cap-o.qty),0,-1 do
                local prev=dp[q]
                if prev then
                    local amount,cost=q+o.qty,prev.cost+o.cost
                    local old=dp[amount]
                    if cost<=budget and (not old or cost<old.cost or
                        (cost==old.cost and prev.count+1<old.count)) then
                        dp[amount]={cost=cost,count=prev.count+1,prev=prev,offer=o}
                        top=math.max(top,amount)
                    end
                end
            end
        end
    end
    -- A larger listing is a single alternative, never an extra purchase
    -- on top of smaller stacks. Never exceed a target already met.
    if larger and (top==0 or (top<item.need and larger.qty-cap<=cap-top)) then
        return {larger},larger.qty,larger.cost
    end
    local list,node={},dp[top]
    while node and node.offer do
        list[#list+1]=node.offer
        node=node.prev
    end
    return list,top,dp[top].cost
end
