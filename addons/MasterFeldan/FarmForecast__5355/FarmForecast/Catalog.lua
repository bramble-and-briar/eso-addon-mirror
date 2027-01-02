-- Progressive local material search using ESO's public item-link read APIs.
-- Catalog links are generic crafting-material identifiers, never TTC price evidence.
local F,C=FarmForecast,FarmForecast.Core
local K={MAX_ID=300000,BATCH=400,items={},cursor=1}
F.Catalog=K
local function baseLink(id)
    return string.format("|H1:item:%d:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h",id)
end
local function material(link)
    if type(link)~="string" or not CanItemLinkBeVirtual then return false end
    local ok,yes=pcall(CanItemLinkBeVirtual,link)
    return ok and yes==true
end
function K.Init()
    local version=GetAPIVersion and GetAPIVersion() or 0
    local lang=GetCVar and GetCVar("language.2") or "unknown"
    local db=F.db.materialCatalog
    if type(db)~="table" or db.version~=version or db.lang~=lang then
        db={version=version,lang=lang,cursor=1,items={}}; F.db.materialCatalog=db
    end
    K.items=db.items; K.cursor=db.cursor or 1; K.saved=db
end
function K.Observe(id,link,name,confirmed)
    if not C.ValidInteger(id,2147483647) or id==0 then return end
    if type(link)~="string" or not link:find("|H",1,true) then return end
    local old=K.items[id]
    if old and old.link==link then return end
    if not confirmed and not material(link) then return end
    if GetItemLinkName then
        local ok,n=pcall(GetItemLinkName,link)
        if ok and type(n)=="string" and n~="" then name=n end
    end
    if type(name)~="string" or name=="" then return end
    K.items[id]={id=id,name=C.TitleName(name),link=link}
end
function K.Seed(snap,session)
    for id,it in pairs(snap and snap.items or {}) do K.Observe(id,it.priceLink,it.name,true) end
    for id,it in pairs(session and session.items or {}) do
        local link=it.priceLink or F.Value.Resolve(id).link
        K.Observe(id,link,it.name,false)
    end
    for id,m in pairs(F.db.itemMeta or {}) do K.Observe(id,m.link,nil,false) end
end
function K.Scan()
    if not K.saved or not GetItemLinkName or not CanItemLinkBeVirtual then return false end
    if K.cursor>K.MAX_ID then return false end
    local last=math.min(K.MAX_ID,K.cursor+K.BATCH-1)
    for id=K.cursor,last do
        if not K.items[id] then
            local link=baseLink(id)
            if material(link) then
                local ok,name=pcall(GetItemLinkName,link)
                if ok and type(name)=="string" and name~="" then K.items[id]={id=id,name=C.TitleName(name),link=link} end
            end
        end
    end
    K.cursor=last+1; K.saved.cursor=K.cursor
    return true
end
-- Prefix matches rank ahead of substring and token matches. No guessed match
-- becomes a withdrawal request until the player confirms it.
-- Lightweight typo fallback only when no prefix/substring/token match exists.
-- Compare a bounded prefix with at most one insertion, deletion, swap or
-- substitution. Avoid full edit-distance matrices across the entire catalog.
local function nearPrefix(query,name)
    local n=#query
    if n<4 or name:sub(1,1)~=query:sub(1,1) then return false end
    local i=1
    while i<=n and query:sub(i,i)==name:sub(i,i) do i=i+1 end
    if i>n then return true end
    local rest=query:sub(i+1)
    return rest==name:sub(i+1,n) or rest==name:sub(i,n-1)
        or query:sub(i)==name:sub(i+1,n+1)
        or (i<n and query:sub(i,i)==name:sub(i+1,i+1) and query:sub(i+1,i+1)==name:sub(i,i) and query:sub(i+2)==name:sub(i+2,n))
end
function K.Search(query,stock,limit)
    query=tostring(query or ""):lower():match("^%s*(.-)%s*$")
    if query=="" then return {} end
    local out,words={},{}
    for word in query:gmatch("%S+") do words[#words+1]=word end
    local function append(id,it,score)
        out[#out+1]={id=id,label=it.name,item=it,qty=stock and (stock[id] or 0) or 0,score=score}
    end
    for id,it in pairs(K.items) do
        local name=it.name:lower()
        local score
        if name==query then score=100
        elseif name:sub(1,#query)==query then score=80
        elseif name:find(query,1,true) then score=60
        elseif #words>1 then
            local all=true
            for _,word in ipairs(words) do if not name:find(word,1,true) then all=false; break end end
            if all then score=40 end
        end
        if score then append(id,it,score) end
    end
    if #out==0 and #query>=4 then
        for id,it in pairs(K.items) do if nearPrefix(query,it.name:lower()) then append(id,it,20) end end
    end
    table.sort(out,function(a,b)
        if a.score~=b.score then return a.score>b.score end
        if #a.label~=#b.label then return #a.label<#b.label end
        if a.label~=b.label then return a.label<b.label end
        return a.id<b.id
    end)
    while #out>(limit or 100) do out[#out]=nil end
    return out
end
