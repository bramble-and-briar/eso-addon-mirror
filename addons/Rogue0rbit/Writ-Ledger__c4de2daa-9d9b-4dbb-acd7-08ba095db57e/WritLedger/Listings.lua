-- Read ESO result rows and keep the reason each wanted listing was skipped.
local W=WritLedger
local last
function W.printScan()
    if not last then d("|cEAC17CWrit Ledger|r  No scan yet this session.") return end
    for _,line in ipairs(last) do d(line) end
end
function W.resetScanReport(reason)
    last={"|cEAC17CWrit Ledger|r  "..reason}
end
function W.newScan(book)
    last=nil
    local report={rows=0,pages=0,invalid=0,other=0,duplicates=0,matched=0,
        high=0,large=0,usable=0,unreadable=0}
    for _,id in ipairs(book.ids) do
        book.items[id].stats={matched=0,high=0,large=0}
    end
    return report
end

-- A real link and a positive stack price and quantity are mandatory. ESO's
-- trading house UI defaults missing currency to gold. Reject other currencies.
-- Rows lacking seller/UID details must be confirmed manually and revalidated.
function W.listing(i,page,query)
    local _,_,_,qty,seller,seconds,cost,currency,uid=GetTradingHouseSearchResultItemInfo(i)
    if (currency or CURT_MONEY)~=CURT_MONEY or not seconds or seconds<=0
        or not qty or qty<1 or not cost or cost<=0 then return nil,"invalid" end
    if seller and seller~="" and seller==GetDisplayName() then return nil,"other" end
    local link=GetTradingHouseSearchResultItemLink(i,LINK_STYLE_DEFAULT)
    if not link or link=="" then return nil,"unreadable" end
    local id=GetItemLinkItemId(link)
    local raw=tonumber(link:match("|H%d+:item:(%d+):"))
    if not id or id==0 then id=raw end
    if not id or id<=0 or (raw and id~=raw) then return nil,"unreadable" end
    local key=uid and Id64ToString(uid)
    local anonymous=not key or key=="0" or key==""
    if anonymous then key=string.format("slot/%d/%d/%d",query,page,i) end
    return {id=id,qty=qty,cost=cost,uid=key,link=link,seller=seller or "",
        manual=anonymous or not seller or seller=="",page=page,index=i,query=query}
end
function W.collect(v,index,page)
    local r=v.report
    r.rows=r.rows+1
    local o,reason=W.listing(index,page,v.query)
    if not o then r[reason]=r[reason]+1 return end
    local t=v.book.items[o.id]
    if not t then return end
    if v.seen[o.uid] then r.duplicates=r.duplicates+1 return end
    v.seen[o.uid]=true
    local s=t.stats
    r.matched=r.matched+1
    s.matched=s.matched+1
    local each=o.cost/o.qty
    s.low=math.min(s.low or each,each)
    if not W.priceOK(o.cost,o.qty,t.spot) then
        s.high=s.high+1
        r.high=r.high+1
        return
    end
    s.smallest=math.min(s.smallest or o.qty,o.qty)
    if o.qty>t.cap then
        s.large=s.large+1
        r.large=r.large+1
        if not t.flex then return end
    end
    r.usable=r.usable+1
    t.offers[#t.offers+1]=o
end

function W.reportScan(v)
    local r,book=v.report,v.book
    local summary={}
    local function note(line) summary[#summary+1]=line end
    note(string.format("|cEAC17CWrit Ledger|r  %d pages, %d listings, %d matches",r.pages,r.rows,r.matched))
    note(string.format("Over 115%% of TSC  %d   /   above target  %d   /   missing quotes  %d",
        r.high,r.large,book.missing))
    note(string.format("Gold on hand  %dg   /   visit limit  %dg",v.wallet,W.sv.tradeLimit))
    if r.invalid+r.unreadable+r.other>0 then
        note(string.format("Invalid or expired  %d   /   unreadable  %d   /   own  %d",
            r.invalid,r.unreadable,r.other))
    end
    for _,id in ipairs(book.ids) do
        local t=book.items[id]
        local s=t.stats
        local name=W.material(id).name
        local reason
        if s.matched==0 then reason="none listed"
        elseif s.high==s.matched then reason=string.format("lowest %.2fg each",s.low)
        elseif #t.offers==0 then reason="smallest in price range x"..s.smallest
        elseif s.selected then reason="basket x"..s.selected
        else reason="over remaining budget" end
        note(string.format("%s  |  need %d, target %d, max %.2fg  |  %s",
            name,t.need,t.cap,t.spot*1.15,reason))
    end
    for _,id in ipairs(book.unpriced) do note(W.material(id).name.."  |  no TSC quote") end
    last=summary
    if #v.basket>0 then return end
    if W.sv.chat then
        for i=1,math.min(6,#summary) do d(summary[i]) end
        if #summary>6 then d("Full scan in Writ Ledger settings > Report.") end
    end
    if r.rows==0 then return "No listings returned for these materials." end
    if r.matched==0 then
        if r.invalid+r.unreadable==r.rows then return "No readable listings. See scan report." end
        return "This trader has no usable listings for your list."
    end
    if r.high==r.matched then return "All matching stacks exceed 115% of TSC." end
    if r.usable==0 then return "Only larger stacks. Enable Allow larger stacks." end
    if v.wallet<W.sv.tradeLimit then return "Not enough gold carried. Check scan report." end
    return "No stack fits the per-visit gold limit."
end
