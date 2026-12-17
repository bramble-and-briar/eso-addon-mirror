local EBC=ESOBulkCOD
local T=EBC.TTCAdapter
local P={}
EBC.Pricing=P
local LIMIT=EBC.maxPricingGold
local function gold(v) return type(v)=="number" and v>=0 and v<=LIMIT and v==math.floor(v) end
local function bounded(v) return type(v)=="number" and v>0 and v<=LIMIT end
local function round(v) return math.floor(v+0.5) end
local function options(o)
    if o==nil then o={} end
    if type(o)~="table" then return nil,"INVALID_OPTIONS" end
    for k in pairs(o) do
        if k~="mode" and k~="percentage" and k~="manual" and k~="fixedPrice" then return nil,"UNKNOWN_PRICE_OPTION" end
    end
    local mode=o.mode
    if mode==nil then mode=EBC.storage.settings.valuation end
    if mode~="MANUAL" and not T.IsMode(mode) then return nil,"INVALID_PRICE_MODE" end
    local pct=o.percentage
    if pct==nil then pct=EBC.storage.settings.marketPercentage end
    if not gold(pct) or pct<1 or pct>1000 then return nil,"INVALID_PERCENTAGE" end
    if o.fixedPrice~=nil and (not gold(o.fixedPrice) or o.fixedPrice==0) then return nil,"INVALID_FIXED_PRICE" end
    if o.fixedPrice~=nil and o.percentage~=nil then return nil,"CONFLICTING_PRICE_OPTIONS" end
    local manual=o.manual
    if manual==nil then manual={} end
    if type(manual)~="table" then return nil,"INVALID_MANUAL_PRICES" end
    for id,value in pairs(manual) do
        if type(id)~="string" or not T.IsPrice(value) then return nil,"INVALID_MANUAL_PRICE" end
    end
    return {mode=mode,percentage=pct,manual=manual,fixedPrice=o.fixedPrice}
end
local function quote(row,o,cache)
    local market,reason
    if o.mode~="MANUAL" and type(row.link)=="string" and row.link~="" then
        local entry=cache[row.link]
        if not entry then
            local q,err=T.Read(row.link,o.mode); entry={quote=q,reason=err}; cache[row.link]=entry
        end
        market,reason=entry.quote,entry.reason
    else reason=o.mode=="MANUAL" and "MANUAL_MODE" or "INVALID_ITEM_LINK" end
    local manual=row.uniqueId and o.manual[row.uniqueId]
    local unit=manual or (market and market.unitPrice)
    local marketValue=market and market.unitPrice*row.quantity or nil
    local value=unit and unit*row.quantity or nil
    if (marketValue and not bounded(marketValue)) or (value and not bounded(value)) then return nil,"PRICE_RANGE_EXCEEDED" end
    return {item=row,marketUnitPrice=market and market.unitPrice or nil,marketValue=marketValue,
        marketStatus=market and "AVAILABLE" or reason,entryCount=market and market.entryCount or nil,
        observedAt=market and market.observedAt or nil,unitPrice=unit,referenceValue=value,
        source=manual and "MANUAL" or (market and market.source or nil),status=unit and "PRICED" or "MISSING_PRICE"}
end
-- Only fresh, revalidated whole-stack references from Inventory.GetSelected are used.
-- Manual quotes are keyed by exact string uniqueId, never by slot/name.
function P.EvaluateSelected(o)
    if not EBC.initialized then return nil,"NOT_INITIALIZED" end
    local opts,err=options(o); if not opts then return nil,err end
    local rows,why=EBC.Inventory.GetSelected(); if not rows then return nil,why end
    if #rows==0 then return nil,"EMPTY_SELECTION" end
    local ids={}; for _,r in ipairs(rows) do ids[r.uniqueId]=true end
    for id in pairs(opts.manual) do if not ids[id] then return nil,"STALE_MANUAL_PRICE" end end
    local r={mode=opts.mode,percentage=opts.percentage, fixedPrice=opts.fixedPrice,
        rows={},stackCount=#rows,quantity=0,pricedStacks=0,missingStacks=0,marketPricedStacks=0,
        knownReferenceSubtotal=0,knownMarketSubtotal=0,ready=false,postageIncluded=false}
    if opts.fixedPrice then r.percentage=nil end
    local cache={}
    for _,row in ipairs(rows) do
        local q,e=quote(row,opts,cache); if not q then return nil,e end
        r.rows[#r.rows+1]=q; r.quantity=r.quantity+row.quantity
        if q.marketValue then r.marketPricedStacks=r.marketPricedStacks+1; r.knownMarketSubtotal=r.knownMarketSubtotal+q.marketValue end
        if q.referenceValue then r.pricedStacks=r.pricedStacks+1; r.knownReferenceSubtotal=r.knownReferenceSubtotal+q.referenceValue
        else r.missingStacks=r.missingStacks+1 end
        if r.knownMarketSubtotal>LIMIT or r.knownReferenceSubtotal>LIMIT or r.quantity>LIMIT then return nil,"PRICE_RANGE_EXCEEDED" end
    end
    if r.marketPricedStacks==r.stackCount then r.marketValue=r.knownMarketSubtotal end
    if r.missingStacks>0 then r.status="MISSING_PRICE"; return r end
    r.referenceValue=r.knownReferenceSubtotal
    local proposed=opts.fixedPrice or round(r.referenceValue*(opts.percentage/100))
    if not gold(proposed) or proposed==0 then return nil,"INVALID_PROPOSED_PRICE" end
    r.proposedPrice=proposed; r.ready=true; r.status="VALUED"
    return r
end
-- Display-only price view over the inventory snapshot. Never changes selection.
-- Price filters use per-unit values; missing prices sort last in both directions.
function P.FilterInventory(filters, priceFilters, o)
    if not EBC.initialized then return nil,"NOT_INITIALIZED" end
    local opts,err=options(o); if not opts then return nil,err end
    if next(opts.manual)~=nil or opts.fixedPrice~=nil then return nil,"SNAPSHOT_TTC_ONLY" end
    if priceFilters==nil then priceFilters={} end
    if type(priceFilters)~="table" then return nil,"INVALID_PRICE_FILTER" end
    for k in pairs(priceFilters) do if k~="minUnit" and k~="maxUnit" and k~="hasPrice" and k~="sort" and k~="descending" then return nil,"INVALID_PRICE_FILTER" end end
    local f=priceFilters
    for _,v in ipairs({"minUnit","maxUnit"}) do if f[v]~=nil and not T.IsPrice(f[v]) then return nil,"INVALID_PRICE_FILTER" end end
    if f.minUnit and f.maxUnit and f.minUnit>f.maxUnit then return nil,"INVALID_PRICE_FILTER" end
    if f.hasPrice~=nil and type(f.hasPrice)~="boolean" then return nil,"INVALID_PRICE_FILTER" end
    if f.descending~=nil and type(f.descending)~="boolean" then return nil,"INVALID_PRICE_FILTER" end
    if f.sort~=nil and f.sort~="unit" and f.sort~="value" then return nil,"INVALID_PRICE_FILTER" end
    local rows,why=EBC.Inventory.Filter(filters); if not rows then return nil,why end
    local out,cache={},{}
    for _,row in ipairs(rows) do
        local q,e=quote(row,opts,cache); if not q then return nil,e end
        local v=q.unitPrice
        if (f.hasPrice==nil or f.hasPrice==(v~=nil)) and (not f.minUnit or (v and v>=f.minUnit)) and (not f.maxUnit or (v and v<=f.maxUnit)) then out[#out+1]=q end
    end
    if f.sort then
        local k=f.sort=="unit" and "unitPrice" or "referenceValue"
        table.sort(out,function(a,b)
            local x,y=a[k],b[k]
            if x==y then return a.item.slot<b.item.slot end
            if x==nil then return false elseif y==nil then return true end
            if f.descending then return x>y end
            return x<y
        end)
    end
    return out
end
function P.Command(cmd)
    if cmd=="pricing status" then EBC.Print(T.Available() and "TTC interface available; price coverage not guaranteed." or "TTC unavailable; manual pricing remains available."); return end
    if cmd=="pricing list" then
        local rows,err=P.FilterInventory(); if not rows then EBC.Print(err); return end
        EBC.Print("Snapshot prices (first 20); no postage included.")
        for i=1,math.min(20,#rows) do
            local q=rows[i]; EBC.Print(EBC.Text.ItemName(q.item.name).." x"..q.item.quantity.." | "..(q.unitPrice and EBC.Text.Number(q.unitPrice,2).." g/unit" or "Missing price"))
        end
    end
end
