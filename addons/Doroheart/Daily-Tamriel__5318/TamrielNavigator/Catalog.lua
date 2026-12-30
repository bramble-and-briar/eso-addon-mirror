local TN=TamrielNavigator
local Catalog={}
TN.Catalog=Catalog
local verified,cacheLanguage,cacheVersion
local observedOffer
local OFFER_MS=15000
local function clearOffer()
    if not observedOffer then return end
    observedOffer=nil
    if TN.RequestRefresh then TN.RequestRefresh() end
end
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    return fn(...)
end
local function positive(v) return type(v)=="number" and v>0 and v<math.huge and v%1==0 end
local function point(x,y) return type(x)=="number" and type(y)=="number" and x>0 and x<1 and y>0 and y<1 end
local function str(v) return type(v)=="string" and v:find("%S") and v or nil end
local function normal(v)
    return type(v)=="string" and v:lower():gsub("\\","/"):gsub("^/?art/maps/",""):gsub("%.dds$","") or nil
end
local function cleanName(v)
    if not str(v) then return nil end
    return str(TN.DisplayName(v))
end
local function giverName(id)
    local names=TN.CatalogGiverNames or {}
    return cleanName(names[TN.catalogLanguage] and names[TN.catalogLanguage][id])
end
local function mapData(map,texture)
    if normal(read(GetMapTileTextureForMapId,map,1))~=texture then return end
    local zi=read(GetZoneIndexByMapId,map)
    if not positive(zi) then local _,_,_,z=read(GetMapInfoById,map);zi=z end
    local zone=positive(zi) and read(GetZoneId,zi)
    local name=read(GetMapNameById,map)
    if not positive(zone) or not str(name) then return end
    return zone,zi,name
end
local function build()
    local l,api=TN.catalogLanguage,read(GetAPIVersion)
    if verified and l==cacheLanguage and api==cacheVersion then return verified end
    verified={};cacheLanguage,cacheVersion=l,api
    local maps,qs={},{}
    for _,r in ipairs(TN.CatalogRows or {}) do
        local id,giver,texture,ids,x,y,evidence=unpack(r)
        if positive(id) and point(x,y) and QUEST_REPEAT_DAILY~=nil then
            if qs[id]==nil then
                local title=read(GetQuestName,id)
                local repeatType=read(GetQuestRepeatableType,id)
                local period=TN.RepeatPeriod and TN.RepeatPeriod(id,repeatType) or (repeatType==QUEST_REPEAT_DAILY and "daily")
                qs[id]=period and str(title) and {title=title,period=period} or false
            end
            if qs[id] then
                for _,map in ipairs(ids) do
                    local key=tostring(map)..":"..texture
                    if maps[key]==nil then
                        local zone,zi,name=mapData(map,texture)
                        maps[key]=zone and {zone=zone,zi=zi,name=name} or false
                    end
                    local m=maps[key]
                    if m then
                        verified[#verified+1]={questId=id, giverId=giver, mapId=map,texture=texture,zoneId=m.zone,zoneIndex=m.zi,
                            mapName=m.name,title=qs[id].title,period=qs[id].period,x=x,y=y,evidence=evidence}
                    end
                end
            end
        end
    end
    return verified
end
function Catalog.List()
    local items,seen={},{}
    for _,r in ipairs(TN.CatalogRows or {}) do
        local id=r[1]
        if positive(id) and not seen[id] then
            seen[id]=true
            local title=read(GetQuestName,id)
            local period=TN.RepeatPeriod and TN.RepeatPeriod(id,read(GetQuestRepeatableType,id))
                or (TN.WeeklyQuestIds and TN.WeeklyQuestIds[id] and "weekly" or "daily")
            local zone
            for _,map in ipairs(r[4]) do
                local z,_,name=mapData(map,r[3])
                if z then zone=read(GetZoneNameById,z) or name;break end
            end
            items[#items+1]={id=id,title=str(title) or ("#"..id),period=period,zone=zone}
        end
    end
    for id,trial in pairs(TN.WeeklyTrials or {}) do
        if not seen[id] then
            local title=read(GetQuestName,id)
            items[#items+1]={id=id,title=str(title) or ("#"..id),period="weekly",zone=read(GetZoneNameById,trial[1])}
        end
    end
    return items
end
local function availableZone(r,o)
    if r.zoneId==o.zoneId then return true end
    local collectible=read(GetCollectibleIdForZone,r.zoneIndex)
    if positive(collectible) and read(IsCollectibleUnlocked,collectible)==false
        and read(IsESOPlusSubscriber)~=true then return false end
    return true
end
local function transform(r,map)
    if map==r.mapId then return r.x,r.y end
    local ax,ay,aw,ah=read(GetUniversallyNormalizedMapInfo,r.mapId)
    local bx,by,bw,bh=read(GetUniversallyNormalizedMapInfo,map)
    if type(ax)~="number" or type(ay)~="number" or type(bx)~="number" or type(by)~="number"
        or type(aw)~="number" or type(ah)~="number" or type(bw)~="number" or type(bh)~="number"
        or aw<=0 or ah<=0 or bw<=0 or bh<=0 or aw>bw or ah>bh then return end
    -- Only a genuinely contained child rect is projected to a parent.
    if ax<bx-1e-6 or ay<by-1e-6 or ax+aw>bx+bw+1e-6 or ay+ah>by+bh+1e-6 then return end
    local x,y=(ax+r.x*aw-bx)/bw,(ay+r.y*ah-by)/bh
    if point(x,y) then return x,y end
end
local function key(r)
    if r.period=="weekly" then return "giver:weekly:"..r.questId end
    -- Identical generic board names refer to independent locations in Gold Coast.
    local giver = positive(r.giverId) and tostring(r.giverId) or ("q"..r.questId)
    if r.giverId==500118 then
        if r.questId==5603 or r.questId==5604 then giver=giver..":anvil"
        elseif r.questId==5605 or r.questId==5606 then giver=giver..":kvatch" end
    end
    return "giver:"..tostring(r.zoneId)..":"..giver..(r.period=="weekly" and ":weekly" or "")
end
local function bestPoint(r,o)
    if r.mapId==o.mapId and r.zoneId==o.zoneId then return 3,r.mapId,r.x,r.y end
    local canonical=read(GetMapIdByZoneId,r.zoneId)
    if positive(canonical) and canonical~=r.mapId then
        local x,y=transform(r,canonical)
        if x then return canonical==o.mapId and 2 or 1,canonical,x,y end
    end
    return 0,r.mapId,r.x,r.y
end
local function liveOffer(g,snapshot)
    if not observedOffer or observedOffer.key~=g.id or observedOffer.map~=snapshot.origin.mapId then return false end
    local now=read(GetFrameTimeMilliseconds)
    if type(now)=="number" and now>=observedOffer.at and now-observedOffer.at<OFFER_MS
        and g.selectedIds[observedOffer.questId] then return observedOffer.questId end
end
function Catalog.Collect(snapshot)
    local o=snapshot.origin or {}
    local groups,done,active={},snapshot.completedRepeatable or snapshot.completedDaily or {},{}
    for _,g in ipairs(snapshot.goals or {}) do
        if g.dailySource=="journal" and positive(g.questId) then active[g.questId]=true end
    end
    -- A giver may have multiple random variants; one active or completed variant
    -- closes the entire group until reset. No repeated visits for known completion.
    for _,r in ipairs(build()) do
        local k=key(r);local g=groups[k]
        if not g then g={id=k,ids={},selectedIds={},closed=false,rank=-1};groups[k]=g end
        g.ids[r.questId]=r.title
        if not TN.IsSelected or TN.IsSelected(r.questId) then g.selectedIds[r.questId]=r.title end
        if active[r.questId] or done[r.questId] or done[tostring(r.questId)] or read(HasQuest,r.questId)==true then g.closed=true end
        if availableZone(r,o) then
            local rank,map,x,y=bestPoint(r,o)
            if rank>g.rank then g.rank,g.r,g.map,g.x,g.y=rank,r,map,x,y end
        end
    end
    local results={}
    for _,g in pairs(groups) do
        if not g.closed and g.r and next(g.selectedIds) then
            local r=g.r;local ids,titles,allIds={},{},{}
            for id in pairs(g.selectedIds) do ids[#ids+1]=id end;table.sort(ids)
            for id in pairs(g.ids) do allIds[#allIds+1]=id end;table.sort(allIds)
            for _,id in ipairs(ids) do titles[#titles+1]=g.selectedIds[id] end
            local name=giverName(r.giverId)
            local objective=table.concat(titles," / ")
            local goal={id=g.id,questIds=ids,allQuestIds=allIds,questId=ids[1],period=r.period,kind="daily",dailySource="giver",dailyStatus="pickup",
                availability="possible",confidence="catalog",mapId=g.map,zoneId=r.zoneId,x=g.x,y=g.y,
                giverId=r.giverId,giverName=name,title=name or r.mapName,detail=objective,minutes=2,value=10,
                destinationZoneId=r.zoneId,destinationZoneName=r.mapName,actualMapId=r.mapId,
                approximatePickup=g.map~=r.mapId,coordinateEvidence=r.evidence}
            if name then goal.detail=name.."\n"..objective end
            if g.map==o.mapId and o.floor and read(GetCurrentMapId)==g.map then
                local fl,count=read(GetMapFloorInfo);if count==1 and fl==o.floor then goal.floor=fl end
            end
            local offered=liveOffer(g,snapshot)
            if offered then
                goal.availability="confirmed"
                goal.questId,goal.questIds=offered,{offered}
                goal.detail=(name and (name.."\n") or "")..g.selectedIds[offered]
            end
            results[#results+1]=goal
        end
    end
    -- Weekly trial pickup uses its exact live entrance pin on the region map,
    -- then the verified interior NPC pin once its instance loads. If the
    -- entry has no trustworthy position, retain only the destination hint.
    local byWeekly={}
    for _,g in ipairs(results) do if g.period=="weekly" then byWeekly[g.questId]=g end end
    local extras,weeklyValid={},{}
    for id,trial in pairs(TN.WeeklyTrials or {}) do
        local group=groups["giver:weekly:"..id]
        if (not TN.IsSelected or TN.IsSelected(id)) and not active[id] and not done[id] and not done[tostring(id)]
            and read(HasQuest,id)~=true and not (group and group.closed) then
            local title=read(GetQuestName,id)
            local trialName=str(read(GetZoneNameById,trial[1]))
            -- Depend only on live game names and a verified public node index.
            local known,nodeName,x,y,_,_,kind,shown,locked=read(GetFastTravelNodeInfo,trial[2])
            local nodeMatches=trialName and str(nodeName) and TN.DisplayName(nodeName)==TN.DisplayName(trialName)
                and POI_TYPE_GROUP_DUNGEON~=nil and kind==POI_TYPE_GROUP_DUNGEON
            if str(title) and trialName and (locked~=true or o.zoneId==trial[1]) then
                weeklyValid[id]=true
                local g=byWeekly[id]
                if not g then
                    g={id="giver:weekly:"..id,kind="daily",dailySource="giver",dailyStatus="pickup",availability="possible",
                       confidence="catalog",period="weekly",questId=id,questIds={id},allQuestIds={id},minutes=2,value=10}
                    extras[#extras+1]=g
                end
                g.trialZoneId,g.trialNodeId=trial[1],trial[2]
                if o.zoneId~=trial[1] then
                    local outer=str(read(GetZoneNameById,trial[3]))
                    g.title=trialName
                    g.detail=TN.L("trialEntrance").." · "..title
                    g.destinationZoneId,g.destinationZoneName=trial[3],outer and outer.." / "..trialName or trialName
                    g.weeklyEntrance=true
                    g.giverName=nil;g.actualMapId=trial[4]
                    g.zoneId,g.mapId,g.x,g.y,g.floor=trial[3],trial[4],nil,nil,nil
                    g.approximatePickup=true
                    if nodeMatches and shown==true and point(x,y) and o.zoneId==trial[3] and o.mapId==trial[4]
                        and read(GetCurrentMapId)==trial[4] and read(DoesCurrentMapMatchMapForPlayerLocation)==true then
                        g.x,g.y=x,y
                        local fl,count=read(GetMapFloorInfo)
                        if count==1 and fl==o.floor then g.floor=fl end
                    end
                elseif not byWeekly[id] or g.zoneId~=trial[1] then
                    -- Known instance, unknown exact NPC location: no false arrow.
                    g.title=trialName;g.detail=title
                    g.destinationZoneId,g.destinationZoneName=trial[1],trialName
                    g.zoneId,g.mapId,g.x,g.y,g.floor=trial[1],o.mapId,nil,nil,nil
                    g.weeklyEntrance=true;g.approximatePickup=true
                end
            end
        end
    end
    local filtered={}
    for _,g in ipairs(results) do
        if g.period~="weekly" or weeklyValid[g.questId] then filtered[#filtered+1]=g end
    end
    for _,g in ipairs(extras) do filtered[#filtered+1]=g end
    results=filtered
    table.sort(results,function(a,b)return a.id<b.id end)
    return results
end
-- Offering dialogue has no quest ID. Only mark an offer confirmed if the
-- exact localized giver and exact quest title are present, on that same map.
function Catalog.ObserveOffer()
    clearOffer()
    if not TN.Data or not TN.Data.Snapshot then return end
    local s=TN.Data.Snapshot()
    local npc=cleanName(read(GetUnitName,"interact"))
    local dialogue,response=read(GetOfferedQuestInfo)
    local now=read(GetFrameTimeMilliseconds)
    if not npc or type(now)~="number" or not str(response) then return end
    local body=(str(dialogue) or "").."\n"..response
    local current
    for _,g in ipairs(s.goals or {}) do
        if g.dailySource=="giver" and g.mapId==s.origin.mapId
            and g.giverName==npc and point(s.origin.x,s.origin.y)
            and (s.origin.x-g.x)^2+(s.origin.y-g.y)^2<=.0004 then
            for _,id in ipairs(g.allQuestIds or g.questIds) do
                local title=str(read(GetQuestName,id))
                if title and body:find(title,1,true) then
                    -- The offer event has no quest ID. Ambiguous dialogue proves nothing.
                    if current then return end
                    current={key=g.id,questId=id,map=g.mapId,at=now}
                end
            end
        end
    end
    if not current then return end
    observedOffer=current
    zo_callLater(function()
        if observedOffer==current then clearOffer() end
    end,OFFER_MS)
    if TN.RequestRefresh then TN.RequestRefresh() end
end
function Catalog.QuestAdded() clearOffer() end
function Catalog.Init()
    TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."PickupOffer",EVENT_QUEST_OFFERED,Catalog.ObserveOffer,"offer.start")
    TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."PickupOfferEnd",EVENT_INTERACTION_ENDED,function(_,kind)
        if kind==INTERACTION_QUEST or kind==INTERACTION_CONVERSATION then clearOffer() end
    end,"offer.end")
    TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."PickupChatterEnd",EVENT_CHATTER_END,clearOffer,"offer.chatter")
end
