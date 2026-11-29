-- Optional read-only enrichment. Invoked only inside the existing manually started scan.
ESOCharacterAudit_Integrations={}
local I=ESOCharacterAudit_Integrations
local function validLink(v) return type(v)=='string' and v:match('^|H%d*:item:%d+:')~=nil end
local function text(v) return type(v)=='string' and v:gsub('%^%a+',''):sub(1,800) or nil end
local function num(v) if type(v)=='number' and v>0 and v<1e12 then return v end end
local function addUnique(a,v) if v and v~='' then for _,x in ipairs(a) do if x==v then return end end; a[#a+1]=v end end
local function priceInfo(link,lib)
    if not validLink(link) then return nil end
    local p=lib('TTC.Price',link); if type(p)~='table' then return nil end
    local out={suggested=num(p.SuggestedPrice),average=num(p.Avg),saleAverage=num(p.SaleAvg),min=num(p.Min),max=num(p.Max),listings=num(p.EntryCount),sales=num(p.SaleEntryCount)}
    if not (out.suggested or out.average or out.saleAverage) then return nil end
    return out
end
function I.PriceText(p)
    if not p then return 'TTC: no quote' end
    local v=p.suggested or p.average or p.saleAverage
    if not v then return 'TTC: no quote' end
    return ('TTC %s %.0fg/unit'):format(p.suggested and 'suggested' or p.average and 'listing avg' or 'sale avg',v)
end
local function strings(v,out,seen,depth,budget)
    if #out>=80 or depth>6 or budget.n>=600 then return end
    budget.n=budget.n+1
    if type(v)=='string' then addUnique(out,text(v))
    elseif type(v)=='table' and not seen[v] then
        seen[v]=true
        for k,x in pairs(v) do
            -- LibSets returns a name-keyed membership map; older fixtures use lists.
            if type(k)=='string' and x==true then
                strings(k,out,seen,depth+1,budget)
            else
                strings(x,out,seen,depth+1,budget)
            end
            if budget.n>=600 or #out>=80 then break end
        end
    end
end
function I.Enrich(r,api,lib,tick,has)
    local out={sources={available=has('LibSets.Zones') or has('LibSets.Drops'),sets=0,zones=0,dropDetails=0},prices={available=has('TTC.Price'),quotes=0,missingSets={priced=0,unpriced=0,totalSuggested=0,suggestedCount=0},missingMotifs={priced=0,unpriced=0,totalSuggested=0,suggestedCount=0},missingRecipes={priced=0,unpriced=0,totalSuggested=0,suggestedCount=0}},storage={available=false,entries=0},goals={},setSlots={},itemLocations={}}
    local cache,zoneCache={},{}
    local function price(link)
        if not out.prices.available or not validLink(link) then return nil end
        if cache[link]==nil then local p=priceInfo(link,lib); cache[link]=p or false; if p then out.prices.quotes=out.prices.quotes+1 end end
        return cache[link] or nil
    end
    local function location(map,key,place)
        if key then map[key]=map[key] or {}; addUnique(map[key],place) end
    end
    local function index(link,place,id)
        if validLink(link) then id=tonumber(link:match('item:(%d+)')) or id end
        if type(id)=='number' then location(out.itemLocations,tostring(id),place) end
    end
    for kind,b in pairs(r.bags or {}) do for _,x in ipairs(b.items or {}) do
        index(x.link,kind,x.id)
        if x.canTrade==true then x.ttc=price(x.link) end
        tick()
    end end
    for _,server in pairs(r.iifa or {}) do if type(server)=='table' and type(server.DBv3)=='table' then
        out.storage.available=true
        for key,e in pairs(server.DBv3) do if type(e)=='table' then
            local link=e.itemLink or (type(key)=='string' and key or nil); local id=tonumber(key) or (validLink(link) and tonumber(link:match('item:(%d+)')) or nil)
            local names=server.CharIdToName or {}
            for place,l in pairs(e.locations or {}) do if type(l)=='table' and type(l.bagSlot)=='table' and next(l.bagSlot) then
                local label='Cache: '..tostring(names[place] or place)..' (bag '..tostring(l.bagID or '?')..')'
                if id then location(out.itemLocations,tostring(id),label) end
            end end
            out.storage.entries=out.storage.entries+1; tick()
        end end
    end end
    local Storage=ESOCharacterAudit_Storage
    local costSeen={}
    local function accountCost(bucket,p,key)
        costSeen[bucket]=costSeen[bucket] or {}; if key and costSeen[bucket][key] then return end; if key then costSeen[bucket][key]=true end
        if p then bucket.priced=bucket.priced+1; if p.suggested then bucket.totalSuggested=bucket.totalSuggested+p.suggested; bucket.suggestedCount=bucket.suggestedCount+1 end else bucket.unpriced=bucket.unpriced+1 end
    end
    local function goal(priority,name,detail) out.goals[#out.goals+1]={priority=priority,name=name,detail=detail} end
    for _,s in ipairs((r.stickerBook or {}).sets or {}) do
        local zones,drop,zoneRefs,seenIds={},{},{},{}
        if has('LibSets.Zones') then local ids=lib('LibSets.Zones',s.id); if type(ids)=='table' then local count=0; for _,id in pairs(ids) do if type(id)=='number' and id>0 and id%1==0 then
            if zoneCache[id]==nil then zoneCache[id]=text(api('GetZoneNameById',id)) or false end
            if id%1==0 and zoneCache[id] and not seenIds[id] then seenIds[id]=true; zoneRefs[#zoneRefs+1]={id=id,name=zoneCache[id]}; addUnique(zones,zoneCache[id]) end; count=count+1; if count>=64 then break end
        end end end end
        if has('LibSets.Drops') then local data=lib('LibSets.Drops',s.id); strings(data,drop,{},0,{n=0}) end
        local dlcId,dlcName
        if has('LibSets.DLCId') then local id=lib('LibSets.DLCId',s.id);if type(id)=='number' and id>=0 and id%1==0 then dlcId=id;if has('LibSets.DLCName') then dlcName=text(lib('LibSets.DLCName',id)) end end end
        table.sort(zones); table.sort(drop)
        if #zones>0 or #drop>0 or dlcId~=nil then s.libSource={zones=zones,zoneRefs=zoneRefs,details=drop,dlcId=dlcId,dlcName=dlcName,provider='LibSets (set-level locations)'}; out.sources.sets=out.sources.sets+1; if #zones>0 then out.sources.zones=out.sources.zones+1 end; if #drop>0 then out.sources.dropDetails=out.sources.dropDetails+1 end end
        local kind=ESOCharacterAudit_Guide.SetSource(s).kind
        local ownedMissing=0
        for _,p in ipairs(s.pieces or {}) do
            local loc=Storage.PieceLocations(r,s,p); p.cachedLocations=#loc>0 and loc or nil
            local iid=Storage.ItemId(p.link) or p.id
            local costKey=iid and tostring(s.id)..':id:'..tostring(iid) or nil
            if p.unlocked==false then
                if p.cachedLocations then ownedMissing=ownedMissing+1; goal(1,p.name or s.name,table.concat(p.cachedLocations,', ')..' | Verify before binding') end
                if kind=='Overland' then p.ttc=price(p.link); if not p.cachedLocations then accountCost(out.prices.missingSets,p.ttc,costKey) end end
            end
            tick()
        end
        if s.unlocked>0 and s.missing>0 and s.missing<=3 and (s.unknown or 0)==0 then goal(2,s.name,s.missing..' missing | '..ownedMissing..' cache matches | '..table.concat(ESOCharacterAudit_Guide.SetSource(s).zones,', ')) end
    end
    for _,s in ipairs((r.motifs or {}).styles or {}) do
        local full={}; for _,id in ipairs(s.books or {}) do for _,loc in ipairs(Storage.Locations(r,id)) do addUnique(full,loc) end end
        for _,p in ipairs(s.chapters or {}) do if p.known==false then
            local loc=Storage.Locations(r,p.id);p.cachedLocations=#loc>0 and loc or nil; p.fullBookLocations=#full>0 and full or nil
            if p.cachedLocations or p.fullBookLocations then goal(1,(s.name or 'Motif')..': '..p.name,table.concat(p.cachedLocations or p.fullBookLocations,', ')..' | Verify before learning')
            end; if not s.crown then p.ttc=price(lib('LCK.Link',p.id)); if not p.cachedLocations and not p.fullBookLocations then accountCost(out.prices.missingMotifs,p.ttc,p.id) end end
        end; tick() end
        if s.known>0 and s.missing>0 and s.missing<=3 and (s.unknown or 0)==0 then goal(2,s.name,s.missing..' motif chapters missing | '..ESOCharacterAudit_Guide.MotifSource(s)) end
    end
    -- Map actual craftable result IDs to the recipe item IDs via LCK; skip unknown mappings.
    if has('LCK.RecipeId') then for _,l in ipairs((r.recipes or {}).lists or {}) do for _,p in ipairs(l.recipes or {}) do if p.known==false and type(p.resultId)=='number' and p.resultId>0 then
        local id=lib('LCK.RecipeId',p.resultId)
        if type(id)=='number' and id>0 then p.sourceItemId=id; local loc=Storage.Locations(r,id);p.cachedLocations=#loc>0 and loc or nil; p.ttc=price(lib('LCK.Link',id)); if p.cachedLocations then goal(1,p.name,table.concat(p.cachedLocations,', ')..' | Recipe in cache') else accountCost(out.prices.missingRecipes,p.ttc,id) end
        else accountCost(out.prices.missingRecipes,nil,'result:'..tostring(p.resultId)) end
        tick()
    end end end end
    out.prices.recipeMappingAvailable=has('LCK.RecipeId') and has('LCK.Link')
    table.sort(out.goals,function(a,b) if a.priority~=b.priority then return a.priority<b.priority end; return (a.name or '')<(b.name or '') end)
    out.goalCount=#out.goals
    return out
end
