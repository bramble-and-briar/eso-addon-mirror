local EBC=ESOBulkCOD
local P={}
EBC.Packages=P
local A=EBC.InventoryAdapter
local LIMIT=EBC.maxPricingGold
local MAX_PACKAGES=200 -- local storage guard; not an ESO limit
local function text(v,max) return type(v)=="string" and #v>0 and #v<=max and not v:find("%c") end
local function positive(v) return type(v)=="number" and v>0 and v<=LIMIT end
local function integer(v,min) return A.IsInteger(v,min) and v<=LIMIT end
local function clone(t)
    if type(t)~="table" then return t end
    local r={}; for k,v in pairs(t) do r[k]=clone(v) end; return r
end
local function owner(a,b) return a.account==b.account and a.world==b.world and a.character==b.character end
local function context()
    if not EBC.initialized then return nil,"NOT_INITIALIZED" end
    local c,err=A.Context(); if not c then return nil,err end
    if c.account~=EBC.storageAccount or c.world~=EBC.storageWorld then return nil,"CONTEXT_CHANGED" end
    return c
end
local function stamp()
    local t=GetTimeStamp(); if integer(t,0) then return t end
end
local function normalizeName(n)
    if type(n)~="string" then return nil end
    n=n:match("^%s*(.-)%s*$"); if text(n,80) then return n end
end
local function arraySize(t)
    if type(t)~="table" then return nil end
    local n=0; for k in pairs(t) do if not integer(k,1) or k>10000 then return nil end; n=n+1 end
    for i=1,n do if t[i]==nil then return nil end end
    return n
end
-- Strict scalar whitelist: no external tables, cyclic data or derived totals trusted.
local function cleanItem(i,c)
    if type(i)~="table" or not owner(i,c) or i.bag~=BAG_BACKPACK or not integer(i.slot,0)
        or not integer(i.quantity,1) or not text(i.uniqueId,32) or not i.uniqueId:match("^%d+$") or not i.uniqueId:find("[1-9]")
        or not text(i.name,512) or not text(i.link,4096) or not text(i.category,64) then return nil end
    for _,k in ipairs({"quality","displayQuality","itemType","specializedType"}) do if not integer(i[k],0) then return nil end end
    if i.instanceId~=nil and not A.IsInteger(i.instanceId,0) then return nil end
    local r={}; for _,k in ipairs({"account","world","character","bag","slot","quantity","uniqueId","instanceId","name","link","category","quality","displayQuality","itemType","specializedType"}) do r[k]=i[k] end
    if text(i.icon,1024) then r.icon=i.icon end
    return r
end
local function cleanValuation(v,c)
    if type(v)~="table" or (v.mode~="MANUAL" and not EBC.TTCAdapter.IsMode(v.mode)) then return nil end
    if v.fixedPrice~=nil then if not integer(v.fixedPrice,1) or v.percentage~=nil then return nil end
    elseif not integer(v.percentage,1) or v.percentage>1000 then return nil end
    local n=arraySize(v.rows); if not n or n==0 then return nil end
    local r={mode=v.mode,percentage=v.percentage,fixedPrice=v.fixedPrice,rows={},stackCount=n,quantity=0,pricedStacks=0,missingStacks=0,marketPricedStacks=0,knownReferenceSubtotal=0,knownMarketSubtotal=0,ready=false,postageIncluded=false}
    local ids,slots={},{}
    for _,q in ipairs(v.rows) do
        if type(q)~="table" then return nil end
        local i=cleanItem(q.item,c); if not i or ids[i.uniqueId] or slots[i.slot] then return nil end
        ids[i.uniqueId]=true; slots[i.slot]=true
        local u,m=q.unitPrice,q.marketUnitPrice
        if u~=nil and not positive(u) or m~=nil and not positive(m) then return nil end
        if m~=nil and (v.mode=="MANUAL" or q.marketStatus~="AVAILABLE") then return nil end
        if m==nil and q.marketStatus=="AVAILABLE" then return nil end
        if not text(q.marketStatus,64) then return nil end
        if u~=nil then
            if q.source~="MANUAL" and (q.source~="TTC_"..v.mode or u~=m) then return nil end
        elseif q.source~=nil or m~=nil then return nil end
        if q.entryCount~=nil and (not A.IsInteger(q.entryCount,1) or m==nil) then return nil end
        if q.observedAt~=nil and (not integer(q.observedAt,0) or m==nil) then return nil end
        local w=u and u*i.quantity or nil; local mv=m and m*i.quantity or nil
        if w and not positive(w) or mv and not positive(mv) then return nil end
        r.rows[#r.rows+1]={item=i,unitPrice=u,marketUnitPrice=m,source=q.source,marketStatus=q.marketStatus,entryCount=q.entryCount,observedAt=q.observedAt,referenceValue=w,marketValue=mv,status=u and "PRICED" or "MISSING_PRICE"}
        r.quantity=r.quantity+i.quantity
        if w then r.pricedStacks=r.pricedStacks+1; r.knownReferenceSubtotal=r.knownReferenceSubtotal+w else r.missingStacks=r.missingStacks+1 end
        if mv then r.marketPricedStacks=r.marketPricedStacks+1; r.knownMarketSubtotal=r.knownMarketSubtotal+mv end
        if r.quantity>LIMIT or r.knownReferenceSubtotal>LIMIT or r.knownMarketSubtotal>LIMIT then return nil end
    end
    if r.marketPricedStacks==n then r.marketValue=r.knownMarketSubtotal end
    if r.missingStacks>0 then r.status="MISSING_PRICE"; return r end
    r.referenceValue=r.knownReferenceSubtotal
    r.proposedPrice=r.fixedPrice or math.floor(r.referenceValue*(r.percentage/100)+0.5)
    if not integer(r.proposedPrice,1) then return nil end
    r.ready=true; r.status="VALUED"; return r
end
local function cleanRecord(p,id,c)
    if type(p)~="table" or p.id~=id or not text(p.account,256) or not text(p.world,256) or not text(p.character,256)
        or p.account~=c.account or p.world~=c.world or not normalizeName(p.name) or p.name~=normalizeName(p.name)
        or not integer(p.revision,1) or not integer(p.createdAt,0) or not integer(p.updatedAt,0) or p.updatedAt<p.createdAt then return nil end
    if p.recipient~=nil and (not text(p.recipient,80) or not p.recipient:match("^@%S+$")) then return nil end
    local v=cleanValuation(p.valuation,p); if not v then return nil end
    if p.status~="DRAFT" then return nil end -- later transaction states require explicit design
    return {id=id,account=p.account,world=p.world,character=p.character,name=p.name,revision=p.revision,createdAt=p.createdAt,updatedAt=p.updatedAt,recipient=p.recipient,status=p.status,valuation=v}
end
local function registry(c)
    local map=EBC.storage.packages
    if type(map)~="table" then return nil,"INVALID_PACKAGES" end
    local count,max=0,0
    for id,p in pairs(map) do
        if type(id)~="string" or not id:match("^P%d+$") then return nil,"INVALID_PACKAGES" end
        local num=tonumber(id:sub(2)); if not integer(num,1) or id~="P"..string.format("%.0f",num) or not cleanRecord(p,id,c) then return nil,"INVALID_PACKAGES" end
        count=count+1; if num>max then max=num end
    end
    local seq=EBC.storage.packageSequence
    if seq==nil then if count~=0 then return nil,"INVALID_PACKAGE_SEQUENCE" end; seq=0 end
    if not integer(seq,0) or seq<max or count>MAX_PACKAGES then return nil,"INVALID_PACKAGE_SEQUENCE" end
    return map,seq,count
end
local function existing(id)
    local c,e=context(); if not c then return nil,e end
    local m,err=registry(c); if not m then return nil,err end
    local p=cleanRecord(m[id],id,c); if not p then return nil,"PACKAGE_NOT_FOUND" end
    if not owner(p,c) then return nil,"PACKAGE_OWNER_MISMATCH" end
    return p,m,c
end
local function evaluate(opts,c)
    local v,e=EBC.Pricing.EvaluateSelected(opts); if not v then return nil,e end
    local cleaned=cleanValuation(v,c); if not cleaned then return nil,"INVALID_VALUATION" end
    local refs={}; for _,q in ipairs(cleaned.rows) do refs[#refs+1]=q.item end
    local current,err=EBC.Inventory.RestoreReferences(refs,false); if not current then return nil,err end
    return cleaned
end
function P.Create(name,opts)
    local c,e=context(); if not c then return nil,e end
    name=normalizeName(name); if not name then return nil,"INVALID_PACKAGE_NAME" end
    local m,seq,count=registry(c); if not m then return nil,seq end
    if count>=MAX_PACKAGES or seq>=LIMIT then return nil,"PACKAGE_LIMIT" end
    local v,err=evaluate(opts,c); if not v then return nil,err end
    local t=stamp(); if not t then return nil,"TIME_UNAVAILABLE" end
    local id="P"..string.format("%.0f",seq+1)
    local p={id=id,name=name,account=c.account,world=c.world,character=c.character,revision=1,createdAt=t,updatedAt=t,status="DRAFT",valuation=v}
    m[id]=p; EBC.storage.packageSequence=seq+1; return clone(p)
end
function P.Get(id) local p,e=existing(id); if not p then return nil,e end; return p end
function P.List()
    local c,e=context(); if not c then return nil,e end
    local m,err=registry(c); if not m then return nil,err end
    local out={}; for id,p in pairs(m) do if owner(p,c) then out[#out+1]=cleanRecord(p,id,c) end end
    table.sort(out,function(a,b) return tonumber(a.id:sub(2))<tonumber(b.id:sub(2)) end); return out
end
local function update(p,m,expected)
    if not integer(expected,1) or p.revision~=expected then return nil,"REVISION_CONFLICT" end
    local t=stamp(); if not t or t<p.updatedAt or p.revision>=LIMIT then return nil,"UPDATE_UNAVAILABLE" end
    p.revision=p.revision+1; p.updatedAt=t; m[p.id]=p; return clone(p)
end
function P.Rename(id,revision,name)
    local p,m=existing(id); if not p then return nil,m end
    name=normalizeName(name); if not name then return nil,"INVALID_PACKAGE_NAME" end
    p.name=name; return update(p,m,revision)
end
function P.SetRecipient(id,revision,recipient)
    local p,m=existing(id); if not p then return nil,m end
    if recipient~=nil and (not text(recipient,80) or not recipient:match("^@%S+$")) then return nil,"INVALID_RECIPIENT" end
    p.recipient=recipient; return update(p,m,revision)
end
-- Explicit replacement/repricing; never silently refresh accepted estimates.
function P.ReplaceSelection(id,revision,opts)
    local p,m,c=existing(id); if not p then return nil,m end
    if p.revision~=revision then return nil,"REVISION_CONFLICT" end
    local v,e=evaluate(opts,c); if not v then return nil,e end
    p.valuation=v; p.recipient=nil -- changed offer requires reconfirmation
    return update(p,m,revision)
end
function P.Delete(id,revision)
    local p,m=existing(id); if not p then return nil,m end
    if p.revision~=revision then return nil,"REVISION_CONFLICT" end
    m[id]=nil; return true
end
function P.Revalidate(id,revision,restoreSelection)
    local p,e=existing(id); if not p then return nil,e end
    if p.revision~=revision then return nil,"REVISION_CONFLICT" end
    local refs={}; for _,q in ipairs(p.valuation.rows) do refs[#refs+1]=q.item end
    local rows,err=EBC.Inventory.RestoreReferences(refs,restoreSelection==true); if not rows then return nil,err end
    return p -- validated snapshot, not an authorization to send
end
function P.Command()
    local rows,err=P.List(); if not rows then EBC.Print(err); return end
    EBC.Print("Saved drafts: "..#rows.." (first 20)")
    for i=1,math.min(20,#rows) do local p=rows[i]; EBC.Print(p.id.." | "..p.name.." | "..EBC.Text.Message(p.valuation.status)) end
end
