-- 8.3 World explorer. All positions are read from the currently displayed ESO map.
-- No guessed coordinates, no external database, no changes to native travel actions.
local X=XBN
X.worldCategories={
    {"shard","Himmelsscherben","world_shard.dds","SKYSHARDS"},
    {"quest","Gebietsgeschichten","quest_offer.dds","PRIORITY_QUESTS"},
    {"boss","Weltbosse","world_boss.dds","GROUP_BOSSES"},
    {"dungeon","Verliese und offene Verliese","world_dungeon.dds","PUBLIC_DUNGEONS"},
    {"delve","Gewölbe","world_delve.dds","DELVES"},
    {"trial","Prüfungen","world_trial.dds"},
    {"arena","Arenen","world_arena.dds"},
    {"event","Weltereignisse","world_event.dds","WORLD_EVENTS"},
    {"wayshrine","Wegschreine","world_wayshrine.dds","WAYSHRINES"},
    {"craft","Set-Handwerksstationen","world_craft.dds","SET_STATIONS"},
    {"mundus","Mundussteine","world_mundus.dds","MUNDUS_STONES"},
    {"book","Magiergilden-Bücher","world_book.dds","MAGES_GUILD_BOOKS"},
    {"locale","Sehenswürdigkeiten","world_locale.dds","STRIKING_LOCALES"},
}
local art,labels,completion={}, {}, {}
for _,row in ipairs(X.worldCategories)do
    art[row[1]]=row[3];labels[row[1]]=row[2]
    if row[4]then completion[#completion+1]={row[1],"ZONE_COMPLETION_TYPE_"..row[4]}end
end
completion[#completion+1]={"delve","ZONE_COMPLETION_TYPE_GROUP_DELVES"}
local function api(fn,...)
    if type(fn)~="function"then return end
    local ok,a,b,c,d,e,f,g,h,i=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i end
end
local function method(obj,key,...)
    if obj then return api(obj[key],obj,...)end
end
local function pos(x,y)return X.ValidPosition(x,y) and not (x==0 and y==0)end
local function eq(v,key)return v~=nil and _G[key]~=nil and v==_G[key]end
local function count(n,max)
    return type(n)=="number" and n==n and math.max(0,math.min(math.floor(n),max)) or 0
end
local function enabled()
    return X.db and X.db.worldPins and X.NativeEnabled() and X.WantsNativeSkin("map")
end
X.WorldExplorerEnabled=enabled
local function categoryFromIcon(icon)
    if type(icon)~="string"then return end
    local s=icon:lower()
    -- ESO asset names, never character or translated place names.
    local patterns={{"arena","arena"},{"trial","trial"},{"groupboss","boss"},{"worldboss","boss"},{"skyshard","shard"},
        {"publicdungeon","dungeon"},{"groupdungeon","dungeon"},{"delve","delve"},{"worldevent","event"},{"darkanchor","event"},
        {"craft","craft"},{"mundus","mundus"},{"wayshrine","wayshrine"},{"magesguildbook","book"}}
    for _,p in ipairs(patterns)do if s:find(p[1],1,true)then return p[2]end end
end
local function classify(zi,pi,icon,typ)
    local byIcon=categoryFromIcon(icon)
    if byIcon=="arena" or byIcon=="trial" then return byIcon end
    if type(zi)=="number" and zi>0 and type(pi)=="number" and pi>0 then
        local instance=api(GetPOIInstanceType,zi,pi)
        if eq(instance,"INSTANCE_TYPE_RAID")then return "trial"end
        local ct=api(GetPOIZoneCompletionType,zi,pi)
        for _,p in ipairs(completion)do
            if p[1]~="quest" and eq(ct,p[2])then return p[1]end
        end
        typ=typ or api(GetPOIType,zi,pi)
    end
    if eq(typ,"POI_TYPE_GROUP_DUNGEON") or eq(typ,"POI_TYPE_PUBLIC_DUNGEON")then return "dungeon"end
    if eq(typ,"POI_TYPE_WAYSHRINE")then return "wayshrine"end
    return byIcon
end
X.WorldPOICategory=classify
local function questEligible(id)
    -- Activity ID must actually resolve as an ESO quest ID, and ESO must confirm
    -- it is neither accepted nor completed. This is a story lead, NOT proof
    -- that a specific NPC will offer the quest before its prerequisites.
    local name=api(GetQuestName,id)
    if type(name)~="string" or name=="" or api(HasQuest,id)~=false or api(HasCompletedQuest,id)~=false then return end
    return name
end
local cache,questCache,travelCache
function X.InvalidateWorldPoints()
    cache=nil;questCache=nil;travelCache=nil
    X.pinDirty=true
end
-- 0.0007 normalized map units: suppress identical positions without rounding
-- visual markers to arbitrary locations. Grid neighborhood lookup O(n).
local cell=.0007
local function key(x,y)return math.floor(x/cell)..":"..math.floor(y/cell)end
local function near(grid,x,y)
    local ix,iy=math.floor(x/cell),math.floor(y/cell)
    for dx=-1,1 do for dy=-1,1 do
        for _,p in ipairs(grid[(ix+dx)..":"..(iy+dy)] or {})do
            if (x-p.x)^2+(y-p.y)^2<=cell^2 then return true end
        end
    end end
    return false
end
local function insert(grid,x,y)
    local k=key(x,y);local bucket=grid[k] or {};grid[k]=bucket
    bucket[#bucket+1]={x=x,y=y}
end
function X.WorldPoints(map)
    if not enabled() or not map or api(GetCurrentMapId)~=map then return {} end
    local zi=api(GetCurrentMapZoneIndex)
    if type(zi)~="number" or zi<=0 then return {}end
    local zid=api(GetZoneId,zi)
    local story=type(zid)=="number" and api(GetZoneStoryZoneIdForZoneId,zid)
    if type(story)=="number"and story>0 then zid=story end
    local now=X.Now()
    if cache and cache.map==map and cache.zone==zi and now<cache.untilAt then return cache.points end
    local points,grid={},{}
    local function add(p)
        if not pos(p.x,p.y) or (p.category~="native" and not X.db.worldFilters[p.category]) or near(grid,p.x,p.y)then return end
        if not p.known and not X.db.worldUndiscovered and p.category~="quest"then return end
        if p.category=="quest" and not X.db.worldQuestMarkers then return end
        if #points>=1800 then return end
        p.texture=p.category=="native"and p.nativeTexture or art[p.category];p.name=X.Clean(p.name or "")
        if p.name==""then return end
        insert(grid,p.x,p.y);points[#points+1]=p
    end
    for i=1,count(api(GetNumPOIs,zi),1500)do
        local x,y,_,icon,shown,locked,discovered,nearby=api(GetPOIMapInfo,zi,i)
        if shown==true and locked~=true and pos(x,y) and type(discovered)=="boolean" then
            local cat=classify(zi,i,icon)
            if cat then
                -- Zone story below is the authoritative source for uncollected shards.
                if cat~="shard" and cat~="book" then
                    add({x=x,y=y,category=cat,name=api(GetPOIInfo,zi,i),zone=zi,poi=i,known=discovered,
                        nativeTexture=icon,extra=discovered==false and nearby==false,source="ESO-Ort · "..(discovered and "entdeckt" or "unentdeckt")})
                end
            elseif discovered and type(icon)=="string"and icon~=""then
                add({x=x,y=y,category="native",name=api(GetPOIInfo,zi,i),known=true,nativeTexture=icon,extra=false,source="ESO-Ort"})
            end
        end
    end
    -- Fast travel metadata supplies trials, arenas and wayshrines which may
    -- have a different native pin type than the ordinary POI.
    if not travelCache or travelCache.map~=map or now>=travelCache.untilAt then
        local travel={}
        for i=1,count(api(GetNumFastTravelNodes),4000)do
            local known,name,x,y,icon,_,typ,shown,locked=api(GetFastTravelNodeInfo,i)
            if shown==true and locked~=true and type(known)=="boolean"and pos(x,y)then
                local pz,pi=api(GetFastTravelNodePOIIndicies,i)
                local cat=classify(pz,pi,icon,typ)
                if cat then travel[#travel+1]={x=x,y=y,category=cat,name=name,zone=pz,poi=pi,known=known,nativeTexture=icon,extra=not known,source="ESO-Reiseziel · "..(known and "entdeckt" or "unentdeckt")}end
            end
        end
        travelCache={map=map,untilAt=now+60,points=travel}
    end
    for _,p in ipairs(travelCache.points)do add(X.Copy(p))end
    if type(zid)=="number" and zid>0 then
        for _,def in ipairs(completion)do
            local cat,ct=def[1],_G[def[2]]
            if ct~=nil and X.db.worldFilters[cat] and (cat~="quest" or X.db.worldQuestMarkers)then
                for i=1,count(api(GetNumZoneActivitiesForZoneCompletionType,zid,ct),500)do
                    local done=api(IsZoneStoryActivityComplete,zid,ct,i)
                    if done==false then
                        local id=api(GetZoneActivityIdForZoneCompletionType,zid,ct,i)
                        if type(id)=="number"and id>0 then
                            local x,y,radius,inside=api(GetNormalizedPositionForZoneStoryActivityId,zid,ct,id)
                            if inside==true and pos(x,y)then
                                local name
                                if cat=="quest" then name=questEligible(id)
                                else name=api(GetZoneStoryActivityNameByActivityId,zid,ct,id)
                                    if cat=="shard" and (not name or name=="")then name=api(GetSkyshardHint,id)end
                                end
                                if type(name)=="string"and name~="" then
                                    local approx=type(radius)=="number"and radius>0
                                    local source=cat=="quest" and "ESO-Gebietsgeschichte · noch nicht begonnen; Voraussetzungen möglich" or "ESO-Gebietsführer · offen"
                                    if approx then source=source.." · Suchgebiet, kein exakter Standort"end
                                    add({x=x,y=y,category=cat,name=name,known=false,extra=true,source=source,area=approx and radius or nil})
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    cache={map=map,zone=zi,untilAt=now+(X.db.performance=="Sparsam" and 20 or 10),points=points}
    return points
end
-- Native textures are reused/replaced in place; no additional quest-giver
-- pin over a native quest marker. Preserve original texture functions.
local questArt={}
for _,prefix in ipairs({"","ASSISTED_","TRACKED_"})do
    for _,def in ipairs({{"QUEST_OFFER","quest_offer.dds"},{"QUEST_OFFER_ZONE_STORY","quest_offer.dds"},{"QUEST_OFFER_REPEATABLE","quest_daily.dds"},
        {"QUEST_ENDING","quest_turnin.dds"},{"QUEST_ZONE_STORY_ENDING","quest_turnin.dds"},{"QUEST_REPEATABLE_ENDING","quest_turnin_daily.dds"},
        {"QUEST_COMPLETE","quest_turnin.dds"}})do
        questArt["MAP_PIN_TYPE_"..prefix..def[1]]=def[2]
    end
end
function X.WorldQuestArt(pinType)
    if pinType==nil then return end
    for k,v in pairs(questArt)do if _G[k]==pinType then return v end end
end
local owned={}
local lastData,lastQuest,lastPOI
function X.SyncWorldPinStyle(force)
    local data=ZO_MapPin and ZO_MapPin.PIN_DATA
    local qOn=enabled() and X.db.worldQuestMarkers and X.db.questCustom
    local pOn=enabled() and X.db.worldPinStyle
    if not force and data==lastData and qOn==lastQuest and pOn==lastPOI then return end
    lastData,lastQuest,lastPOI=data,qOn,pOn
    for id,old in pairs(owned)do
        if not (old.quest and qOn or not old.quest and pOn) or not data or data[id]~=old.entry then
            if old.entry.texture==old.wrapper then old.entry.texture=old.original end
            owned[id]=nil
        end
    end
    if type(data)~="table"then return end
    local function wrap(id,filename)
        if id==nil or owned[id]then return end
        local entry=data[id]
        if type(entry)~="table"then return end
        local original=entry.texture
        if type(original)~="string"and type(original)~="function"then return end
        local function wrapper(pin,...)
            local a,b,c,d
            if type(original)=="function"then a,b,c,d=original(pin,...)else a=original end
            if filename and enabled() and X.db.worldQuestMarkers and X.db.questCustom then
                return X.art..filename,b,c,d
            elseif not filename and enabled()and X.db.worldPinStyle then
                local cat=categoryFromIcon(a)
                if not cat then
                    local pi=method(pin,"GetPOIIndex")
                    cat=classify(api(GetCurrentMapZoneIndex),pi,a)
                end
                if cat and X.db.worldFilters[cat]then return X.art..art[cat],b,c,d end
            end
            return a,b,c,d
        end
        owned[id]={entry=entry,original=original,wrapper=wrapper,quest=filename~=nil}
        entry.texture=wrapper
    end
    if qOn then for k,v in pairs(questArt)do wrap(_G[k],v)end end
    if pOn then
        for _,k in ipairs({"POI_SEEN","POI_COMPLETE","POI_SUGGESTED","WORLD_EVENT_POI_ACTIVE","FAST_TRAVEL_WAYSHRINE","FAST_TRAVEL_WAYSHRINE_CURRENT_LOC","FAST_TRAVEL_WAYSHRINE_INACCESSIBLE","FAST_TRAVEL_KEEP","FAST_TRAVEL_DUNGEON","FAST_TRAVEL_DUNGEON_COMPLETE"})do
            wrap(_G["MAP_PIN_TYPE_"..k])
        end
    end
end
local pinName="XBN_WorldExplorer83"
local function activePins(manager)
    if not manager then return end
    local active=method(manager,"GetActiveObjects") or manager.m_active
    if type(active)=="table"then return active end
end
-- Current native quest offers/turn-ins, copied only into the mini-map
-- (never creates an extra world-map quest marker).
function X.NativeQuestMapPoints(map)
    if not enabled() or not X.db.miniQuests or not X.db.worldQuestMarkers or api(GetCurrentMapId)~=map then return {}end
    local now=X.Now()
    if questCache and questCache.map==map and now<questCache.untilAt then return questCache.points end
    local active=activePins(api(ZO_WorldMap_GetPinManager))
    local points={}
    if active then for _,pin in pairs(active)do
        local typ=method(pin,"GetPinTypeAndTag")
        local filename=X.WorldQuestArt(typ)
        if filename then
            local x,y=method(pin,"GetNormalizedPosition")
            if pos(x,y)then points[#points+1]={x=x,y=y,texture=filename}end
        end
    end end
    questCache={map=map,untilAt=now+1.5,points=points}
    return points
end
-- One low-frequency world-map refresh when the data ages, only in the map.
local nextMapRefresh=0
function X.TickWorldExplorer()
    if not enabled() or not X.db.pins or X.Now()<nextMapRefresh then return end
    local scene=method(SCENE_MANAGER,"GetCurrentScene")
    local name=method(scene,"GetName")
    if type(name)~="string"or not name:lower():find("worldmap",1,true) and not name:lower():find("world_map",1,true)then return end
    local map=api(GetCurrentMapId)
    if (not cache or cache.map~=map or X.Now()>=cache.untilAt) and _G[pinName] and ZO_WorldMap_RefreshCustomPinsOfType then
        nextMapRefresh=X.Now()+10;X.WorldPoints(map);ZO_WorldMap_RefreshCustomPinsOfType(_G[pinName])
    end
end
function X.CreateWorldExplorerPins(manager)
    if not enabled() or not X.db.pins or not _G[pinName] or not manager then return end
    local map=api(GetCurrentMapId)
    local points=X.WorldPoints(map)
    if #points==0 then return end
    -- Inspect the actual active objects, not a fictional list of native pins.
    -- When this client does not expose its pool, safely omit additional pins.
    local active=activePins(manager)
    if type(active)~="table"then return end
    local grid={};local inspected,positions=0,0
    for _,pin in pairs(active)do
        local typ=method(pin,"GetPinTypeAndTag")
        if typ~=_G[pinName]then
            inspected=inspected+1
            local x,y=method(pin,"GetNormalizedPosition")
            if pos(x,y)then insert(grid,x,y);positions=positions+1 end
        end
    end
    if inspected>0 and positions==0 then return end
    -- Also avoid overlapping the build/loot pins, even if ESO creates
    -- the custom categories in a different order.
    for _,p in ipairs(X.GetPoints(map))do if pos(p.x,p.y)then insert(grid,p.x,p.y)end end
    for _,p in ipairs(points)do
        if p.extra and not near(grid,p.x,p.y)then
            local native=p.poi and p.zone and method(manager,"FindPin","poi",p.zone,p.poi)
            if not native then
                -- Without a readable native pool this routine never gets here.
                manager:CreatePin(_G[pinName],p,p.x,p.y)
                insert(grid,p.x,p.y)
            end
        end
    end
end
function X.RegisterWorldPins()
    if X.worldPinsRegistered then return end
    X.worldPinsRegistered=true
    X.SyncWorldPinStyle()
    if ZO_WorldMap_AddCustomPin then
        local tooltip
        if InformationTooltip then tooltip={tooltip=InformationTooltip,creator=function(pin)
            local _,p=pin:GetPinTypeAndTag()
            if type(p)=="table"then InformationTooltip:AddLine(p.name);InformationTooltip:AddLine(p.source)end
        end}end
        ZO_WorldMap_AddCustomPin(pinName,function(manager)X.Try("Gebiets-Pins",X.CreateWorldExplorerPins,manager)end,nil,
            {level=63,size=36,minSize=25,texture=function(pin)
                local _,p=pin:GetPinTypeAndTag()
                return X.art..(type(p)=="table"and p.texture or "world_locale.dds")
            end},tooltip)
        X.pinTypes[#X.pinTypes+1]=pinName
        if _G[pinName] and ZO_WorldMap_SetCustomPinEnabled then ZO_WorldMap_SetCustomPinEnabled(_G[pinName],true)end
    end
    for _,key in ipairs({"EVENT_POI_DISCOVERED","EVENT_POI_UPDATED","EVENT_POIS_INITIALIZED","EVENT_SKILL_POINTS_CHANGED","EVENT_ZONE_STORY_ACTIVITY_TRACKED","EVENT_ZONE_STORY_ACTIVITY_UNTRACKED","EVENT_QUEST_ADDED","EVENT_QUEST_REMOVED","EVENT_QUEST_COMPLETE"})do
        if _G[key] and EVENT_MANAGER then
            EVENT_MANAGER:RegisterForEvent(X.name.."WorldDirty"..key,_G[key],X.InvalidateWorldPoints)
        end
    end
    X.pinDirty=true
end
