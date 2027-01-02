-- Per-item estimates for the same price basis across all participants.
-- Reads native item info and optional TTC data; never changes the inventory.
local F,C=FarmForecast,FarmForecast.Core
local V={cache={},retry={},ttl=30}
F.Value=V
local function now() return GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()/1000 or 0 end
local function valid(v) return type(v)=="number" and v==v and v>=0 and v<=1000000000 end
local function itemId(link)
    if type(link)~="string" then return nil end
    return tonumber(link:match("|H%d*:item:(%d+):"))
end
function V.Observe(id,link)
    id=tonumber(id)
    if not id or not F.db or itemId(link)~=id then return end
    local m=F.db.itemMeta[id] or {}; F.db.itemMeta[id]=m
    if m.link~=link then m.link=link; V.cache[id]=nil; V.retry[id]=nil end
end
local function readBag(bag,slot,id)
    if not GetItemId or not GetItemLink or not bag then return end
    local ok,actual=pcall(GetItemId,bag,slot)
    if not ok or actual~=id then return end
    local found,link=pcall(GetItemLink,bag,slot,LINK_STYLE_DEFAULT)
    if found and itemId(link)==id then return link end
end
function V.Resolve(id)
    if not F.db or not id then return {} end
    local m=F.db.itemMeta[id] or {}; F.db.itemMeta[id]=m
    local t=now()
    if V.retry[id] and t>=V.retry[id] and t-V.retry[id]<V.ttl then return m end
    V.retry[id]=t
    local link=m.link
    if not link then
        link=readBag(BAG_VIRTUAL,id,id)
        if not link and GetBagSize then
            local ok,size=pcall(GetBagSize,BAG_BACKPACK)
            if ok and type(size)=="number" then
                for slot=0,size-1 do link=readBag(BAG_BACKPACK,slot,id); if link then break end end
            end
        end
        if link then m.link=link end
    end
    if link and GetItemLinkInfo then
        local ok,icon=pcall(GetItemLinkInfo,link)
        if ok then
            if type(icon)=="string" and icon~="" then m.icon=icon end
        end
    end
    return m
end
function V.Icon(id)
    local m=V.Resolve(id)
    return m.icon or "FarmForecast/media/crystal.dds"
end
function V.Price(id,item)
    if item and item.priceAmbiguous then return nil,"Mixed Item Variants" end
    if item and item.priceUnverified then return nil,"Missing Exact Item Link" end
    local m=V.Resolve(id)
    local link=item and item.priceLink or m.link
    local key=tostring(id).."|"..tostring(link)
    local t=now()
    local cached=V.cache[key]
    if cached and t>=cached.time and t-cached.time<V.ttl then return cached.price,cached.source end
    local price
    if link and TamrielTradeCentrePrice and type(TamrielTradeCentrePrice.GetPriceInfo)=="function" then
        local ok,info=pcall(TamrielTradeCentrePrice.GetPriceInfo,TamrielTradeCentrePrice,link)
        if ok and type(info)=="table" and valid(info.SaleAvg) and info.SaleAvg>0 then price=info.SaleAvg end
    end
    local source=price and "TTC Sales" or "No Sale Average"
    V.cache[key]={price=price,source=source,time=t}
    return price,source
end
-- Value the actual reported quantity using only this receipt's exact item
-- link. Never substitute another variant's price or a guessed sale estimate.
function V.CollectionValue(e)
    if not e or e.priceAmbiguous or e.priceUnverified or not e.id
        or itemId(e.link)~=e.id or not C.ValidInteger(e.qty,2147483647) or e.qty<=0 then return nil end
    local price=V.Price(e.id,{priceLink=e.link})
    return price and price*e.qty or nil
end
function V.PriceMap(s)
    local map={}
    if s then for id,it in pairs(s.items) do
        local price,source=V.Price(id,it)
        map[id]={price=price,source=source}
    end end
    return map
end
function V.Estimate(bucket,prices,accept)
    local result={gold=0,known=0,unknown=0}
    if bucket then for id,it in pairs(bucket.items) do
        if not accept or accept(id,it) then
            local p=prices[id] and prices[id].price
            if valid(p) then result.gold=result.gold+it.quantity*p; result.known=result.known+it.quantity
            else result.unknown=result.unknown+it.quantity end
        end
    end end
    result.complete=result.unknown==0
    return result
end
-- Fish-only rankings share one classification rule. Generic ID lookup is
-- solely for type; price evidence still comes from real captured links.
function V.IsFish(id,it)
    return F.Activity.IsActualFish(id,it and it.priceLink)
end
function V.Rank(s,prices,mode)
    local rows={}
    local byCount=mode=="harvest" or mode=="fish"
    for _,m in ipairs(C.MemberList(s)) do
        local fishGold=mode=="fishgold"
        local v=V.Estimate(m,prices,fishGold and V.IsFish or nil)
        v.key,v.name,v.units=m.key,m.name,fishGold and (v.known+v.unknown) or m.units
        if mode=="fish" then
            v.count=0
            for id,it in pairs(m.items) do
                if V.IsFish(id,it) then v.count=v.count+it.quantity end
            end
        elseif mode=="harvest" then v.count=m.units end
        v.score=byCount and v.count or v.gold
        v.rankable=byCount and v.count>0 or (not byCount and v.known>0)
        v.rankScore=byCount and v.count or math.floor(v.gold+0.5)
        rows[#rows+1]=v
    end
    -- Equal displayed totals share a competition rank. No priced loot is
    -- unranked in Gold mode; zero qualifying units is unranked in Count mode.
    table.sort(rows,function(a,b)
        if a.rankable~=b.rankable then return a.rankable end
        if a.rankScore~=b.rankScore then return a.rankScore>b.rankScore end
        if a.name==b.name then return a.key<b.key end
        return a.name<b.name
    end)
    local previous,rank
    for i,row in ipairs(rows) do
        if row.rankable then
            if row.rankScore~=previous then rank=i; previous=row.rankScore end
            row.rank=rank
        end
    end
    return rows
end
function V.RefreshPrices() V.cache={}; V.retry={} end
function V.Format(gold)
    local n=tostring(math.floor(math.max(0,gold or 0)+0.5))
    return n:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
end

-- Craft material filter, based on ESO's item types, not English item names.
-- Unidentified item types are visible under Everything, never guessed as mats.
local resourceTypes={}
for _,name in ipairs({"ADDITIVE","ARMOR_BOOSTER","ARMOR_TRAIT","BLACKSMITHING_BOOSTER","BLACKSMITHING_MATERIAL","BLACKSMITHING_RAW_MATERIAL",
    "CLOTHIER_BOOSTER","CLOTHIER_MATERIAL","CLOTHIER_RAW_MATERIAL","ENCHANTING_RUNE_ASPECT","ENCHANTING_RUNE_ESSENCE","ENCHANTING_RUNE_POTENCY",
    "ENCHANTMENT_BOOSTER","FISH","FLAVORING","FURNISHING_MATERIAL","INGREDIENT","JEWELRYCRAFTING_BOOSTER","JEWELRYCRAFTING_MATERIAL",
    "JEWELRYCRAFTING_RAW_BOOSTER","JEWELRYCRAFTING_RAW_MATERIAL","JEWELRY_RAW_TRAIT","JEWELRY_TRAIT","POISON_BASE","POTION_BASE","RAW_MATERIAL","LURE",
    "REAGENT","SCRIBING_INK","SPICE","STYLE_MATERIAL","WEAPON_BOOSTER","WEAPON_TRAIT","WOODWORKING_BOOSTER","WOODWORKING_MATERIAL","WOODWORKING_RAW_MATERIAL"}) do
    local kind=_G["ITEMTYPE_"..name]; if kind~=nil then resourceTypes[kind]=true end
end
function V.IsResource(id,it)
    if id==F.POTENT or id==F.FORTIFIED then return true end
    local m=V.Resolve(id); local link=it and it.priceLink or m.link
    if not link or not GetItemLinkItemType then return false end
    if m.resourceLink~=link then
        local ok,kind=pcall(GetItemLinkItemType,link)
        if ok and kind~=nil and kind~=ITEMTYPE_NONE then
            local virtual=false
            if CanItemLinkBeVirtual then local yes,eligible=pcall(CanItemLinkBeVirtual,link); virtual=yes and eligible==true end
            m.resourceLink=link; m.resource=resourceTypes[kind]==true or virtual
        end
    end
    return m.resourceLink==link and m.resource==true
end
function V.ResourceView(s,only)
    if not s or not only then return s end
    local function bucket(src)
        local b={}
        for k,v in pairs(src) do b[k]=v end
        b.items={}; b.units=0; b.events=0
        for id,it in pairs(src.items) do if V.IsResource(id,it) then b.items[id]=it; b.units=b.units+it.quantity; b.events=b.events+it.events end end
        return b
    end
    local out=bucket(s); out.members={}
    for key,m in pairs(s.members or {}) do out.members[key]=bucket(m) end
    return out
end
