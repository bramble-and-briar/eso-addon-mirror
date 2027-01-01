local HavocBigPack, CT_CONTROL, DL_OVERLAY, DoesCurrentMapMatchMapForPlayerLocation, GetAchievementCriterion, GetFrameTimeMilliseconds, GetNormalizedPositionForSkyshardId, GetNumSkyshardsInZone = HavocBigPack, CT_CONTROL, DL_OVERLAY, DoesCurrentMapMatchMapForPlayerLocation, GetAchievementCriterion, GetFrameTimeMilliseconds, GetNormalizedPositionForSkyshardId, GetNumSkyshardsInZone
local GetSkyshardDiscoveryStatus, GetTrackedIsAssisted, GetTrackedZoneStoryActivityInfo, GetUIMousePosition, GetZoneSkyshardId, IsAchievementComplete, IsValidQuestIndex, IsZoneStoryTracked = GetSkyshardDiscoveryStatus, GetTrackedIsAssisted, GetTrackedZoneStoryActivityInfo, GetUIMousePosition, GetZoneSkyshardId, IsAchievementComplete, IsValidQuestIndex, IsZoneStoryTracked
local SKYSHARD_DISCOVERY_STATUS_UNDISCOVERED, TRACK_TYPE_QUEST, ipairs, math, pairs, pcall, string, tonumber = SKYSHARD_DISCOVERY_STATUS_UNDISCOVERED, TRACK_TYPE_QUEST, ipairs, math, pairs, pcall, string, tonumber
local tostring, type, unpack = tostring, type, unpack
local NAME="HavocBigPackMap"
local mapData=HavocBigPack.MapData -- MapData.lua is loaded first.
HavocBigPack.MapData=nil
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local sv,ui,update,drag
local GOLD={.94,.76,.41,1}
local defaults={size=410,zoom=3,zoomCity=2,zoomDungeon=1.5,language="auto",x=32,y=45,visible=true,markers=true,questMarkers=true,questFocusOnly=true,pinScale=135,explore=true,exploreSize=30,explorePlaces=true,exploreSky=true,exploreBosses=true,exploreBooks=false,exploreTreasures=false,exploreChests=false,exploreFishing=false,exploreAchievements=false,played={}}
local map={tiles={},pins={},questDots={},questAreas={},nativeAreas={},poi={},travel={},resources={},nextResources=0,id=nil,nx=0,ny=0,nextMap=0,nextPins=0,nextClock=0,nextTravel=0,travelIndex=0,lastX=nil,lastY=nil}
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function say(de,en) if d then d("|cEFD08AHavocMinimap|r: "..tr(de,en)) end end
local function pos(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function label(parent,text,color,font)
    local c=WM:CreateControl(nil,parent,CT_LABEL)
    c:SetFont(font or "ZoFontGameBold");c:SetColor(unpack(color or GOLD))
    c:SetHorizontalAlignment(TEXT_ALIGN_CENTER);c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetMouseEnabled(false);c:SetText(text or "");return c
end
local function panel(parent,r,g,b,a)
    local c=WM:CreateControl(nil,parent,CT_BACKDROP)
    c:SetCenterColor(r,g,b,a);c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(GOLD));c:SetMouseEnabled(false);return c
end
local function texture(parent,path,layer,level)
    local c=WM:CreateControl(nil,parent,CT_TEXTURE)
    c:SetMouseEnabled(false);c:SetDrawLayer(layer or DL_CONTROLS);c:SetDrawLevel(level or 1)
    if path then c:SetTexture(path) end
    c:SetHidden(true);return c
end
local function hud()
    if not SCENE_MANAGER then return false end
    if ZO_WorldMap_IsWorldMapShowing and ZO_WorldMap_IsWorldMapShowing() then return false end
    local current=SCENE_MANAGER:GetCurrentScene()
    local name=current and current:GetName()
    if name~="hud" and name~="hudui" then return false end
    return SCENE_MANAGER:IsShowing(name)
end
local function clip()
    local x,y=ui.ring:GetCenter()
    if x and y and ui.ring.SetCircularClip then ui.ring:SetCircularClip(x,y,sv.size*HavocBigPack.StableUI.Ratio()/2) end
    local ix,iy=ui.view:GetCenter()
    if ix and iy and ui.view.SetCircularClip then ui.view:SetCircularClip(ix,iy,(sv.size-6)*HavocBigPack.StableUI.Ratio()/2) end
end
local function layout()
    if not ui then return end
    local limit=math.max(180,math.min(650,(HavocBigPack.StableUI.Width()-16)/1.16,(HavocBigPack.StableUI.Height()-90)/1.16))
    sv.size=clamp(tonumber(sv.size) or 300,180,limit)
    local w=sv.size;local pad=math.max(32,math.ceil(w*.085))
    local x=sv.x<0 and HavocBigPack.StableUI.Width()-w-pad or sv.x
    x=clamp(x,pad,math.max(pad,HavocBigPack.StableUI.Width()-w-pad))
    local y=clamp(tonumber(sv.y) or 45,pad,math.max(pad,HavocBigPack.StableUI.Height()-w-pad-86))
    sv.x,sv.y=x,y
    pos(ui.win,GuiRoot,x-pad,y-pad,w+2*pad,w+2*pad+86)
    pos(ui.ringGrip,ui.win,pad-w*.05,pad-w*.05,w*1.10,w*1.10)
    pos(ui.ring,ui.win,pad,pad,w,w);pos(ui.view,ui.win,pad+3,pad+3,w-6,w-6)
    pos(ui.bg,ui.view,0,0,w-6,w-6)
    pos(ui.north,ui.win,pad+w/2-12,pad+4,24,20)
    pos(ui.footer,ui.win,pad,pad+w+3,w,79)
    pos(ui.zone,ui.footer,0,0,w,22)
    pos(ui.clock,ui.footer,0,22,w,25)
    pos(ui.played,ui.footer,0,47,w,24)
    local fs=w<230 and 14 or 17
    ui.zone:SetFont("$(BOLD_FONT)|"..fs.."|soft-shadow-thick")
    ui.clock:SetFont("$(BOLD_FONT)|"..(fs+1).."|soft-shadow-thick")
    ui.played:SetFont("$(BOLD_FONT)|"..fs.."|soft-shadow-thick")
    clip();map.lastX=nil;map.nextClock=0
end

-- Keep the existing zoom value as the open-world profile.
local function zoomKeyForMap(mapType,contentType,inDungeon)
    if contentType==MAP_CONTENT_DUNGEON or inDungeon then return "zoomDungeon" end
    if mapType==MAPTYPE_SUBZONE then return "zoomCity" end
    return "zoom"
end
local function activeZoomKey()
    return map.zoomKey or "zoom"
end
local function getZoom(key)
    key=key or activeZoomKey()
    return clamp(tonumber(sv[key]) or defaults[key],1,18)
end
local function setZoom(key,value)
    sv[key]=clamp(tonumber(value) or defaults[key],1,18)
    if activeZoomKey()==key then map.lastX=nil end
end
local function refreshZoomContext()
    local key=zoomKeyForMap(GetMapType(),GetMapContentType(),IsUnitInDungeon("player"))
    if map.zoomKey~=key then
        map.zoomKey=key
        map.lastX=nil
    end
end
local function stopDrag() drag=nil;EM:UnregisterForUpdate(NAME.."Drag") end
local function startDrag()
    if not hud() or IsInGamepadPreferredMode() or not GetUIMousePosition then return end
    stopDrag();local x,y=HavocBigPack.StableUI.Mouse()
    if not x or not y then return end
    drag={x=x,y=y,left=sv.x,top=sv.y}
    EM:RegisterForUpdate(NAME.."Drag",33,function()
        if not drag or not hud() or IsInGamepadPreferredMode() then stopDrag();return end
        local mx,my=HavocBigPack.StableUI.Mouse();if not mx or not my then return end
        sv.x=drag.left+mx-drag.x;sv.y=drag.top+my-drag.y;layout()
    end)
end
local function fmtPlayed(s)
    s=math.max(0,math.floor(s))
    local days,h,m,sec=math.floor(s/86400),math.floor(s/3600)%24,math.floor(s/60)%60,s%60
    return (days>0 and (days..tr("T ","d ")) or "")..string.format("%02dh %02dm %02ds",h,m,sec)
end
local function updateClock(now)
    if now<map.nextClock then return end
    map.nextClock=now+1000
    local seconds=GetSecondsSinceMidnight()
    local tm=string.format("%02d:%02d:%02d",math.floor(seconds/3600)%24,math.floor(seconds/60)%60,seconds%60)
    local yy,mm,dd
    local date=GetDate and tostring(GetDate()) or ""
    if #date==8 then yy,mm,dd=tonumber(date:sub(1,4)),tonumber(date:sub(5,6)),tonumber(date:sub(7,8)) end
    if not yy or not mm or not dd or mm<1 or mm>12 or dd<1 or dd>31 then yy,mm,dd=GetDateElementsFromTimestamp(GetTimeStamp()) end
    local day=tr(string.format("%02d.%02d.%04d",dd,mm,yy),string.format("%04d-%02d-%02d",yy,mm,dd))
    ui.clock:SetText(tm.."  |  "..day)
    local key=tostring(GetCurrentCharacterId())
    local t=GetSecondsPlayed and GetSecondsPlayed()
    if type(t)=="number" and t>=0 then sv.played[key]=math.max(t,tonumber(sv.played[key]) or 0) end
    ui.played:SetText(tr("Spielzeit: ","Played: ")..fmtPlayed(tonumber(sv.played[key]) or 0))
end
local function valid(x,y)
    return type(x)=="number" and type(y)=="number" and x>=0 and x<=1 and y>=0 and y<=1
end
local function add(dst,x,y,icon,color,size,edge)
    if valid(x,y) and type(icon)=="string" and icon~="" then
        dst[#dst+1]={x=x,y=y,icon=icon,color=color,size=size,edge=edge}
    end
end
-- Optional integration: read the live resource positions already exposed by NodeDetection.
-- No data is recorded, no new detection or map refresh is performed.
-- ResourceRadar/NodeDetection and private resource addons are not integrated in this public edition.
local function syncResourcePins(now)
    if now<map.nextResources then return end
    map.nextResources=now+400
    map.resources={}
end
local function addNativeSkyshards()
    if not (ZO_ExplorationUtils_GetZoneStoryZoneIdForCurrentMap and GetNumSkyshardsInZone and GetZoneSkyshardId and GetNormalizedPositionForSkyshardId and GetSkyshardDiscoveryStatus) then return end
    if ZO_WorldMap_DoesMapHideSkyshardPins and ZO_WorldMap_DoesMapHideSkyshardPins() then return end
    local zoneId=ZO_ExplorationUtils_GetZoneStoryZoneIdForCurrentMap()
    if not zoneId or zoneId<=0 then return end
    local filter=ZO_WorldMap_IsPinGroupShown
    local objectives=not filter or filter(MAP_FILTER_OBJECTIVES)
    local acquired=not filter or filter(MAP_FILTER_ACQUIRED_SKYSHARDS)
    local pinData=ZO_MapPin and ZO_MapPin.PIN_DATA
    local trackedId
    if IsZoneStoryTracked and IsZoneStoryTracked() and GetTrackedZoneStoryActivityInfo then
        local _,kind,id=GetTrackedZoneStoryActivityInfo()
        if kind==ZONE_COMPLETION_TYPE_SKYSHARDS then trackedId=id end
    end
    for i=1,GetNumSkyshardsInZone(zoneId) do
        local id=GetZoneSkyshardId(zoneId,i)
        local x,y,shown=GetNormalizedPositionForSkyshardId(id)
        if shown then
            local state=GetSkyshardDiscoveryStatus(id)
            local pinType
            if state==SKYSHARD_DISCOVERY_STATUS_ACQUIRED and acquired then pinType=MAP_PIN_TYPE_SKYSHARD_COMPLETE
            elseif objectives and id==trackedId then pinType=MAP_PIN_TYPE_SKYSHARD_SUGGESTED
            elseif state==SKYSHARD_DISCOVERY_STATUS_DISCOVERED and objectives then pinType=MAP_PIN_TYPE_SKYSHARD_SEEN
            elseif sv.explore and sv.exploreSky and state==SKYSHARD_DISCOVERY_STATUS_UNDISCOVERED then pinType=MAP_PIN_TYPE_SKYSHARD_SUGGESTED end
            local data=pinType and pinData and pinData[pinType]
            if data then add(map.poi,x,y,data.texture) end
        end
    end
end
local function explorationPins()
    local pins,seen={},{}
    if not sv or not sv.explore then return pins end
    local typ=GetMapType()
    if typ~=MAPTYPE_ZONE and typ~=MAPTYPE_SUBZONE then return pins end
    local function put(x,y,icon,name)
        if type(icon)=="string" and icon~="" and valid(x,y) and x>0 and y>0 and x<1 and y<1 then
            local key=string.format("%.3f:%.3f:%s",x,y,icon)
            if not seen[key] then seen[key]=true;pins[#pins+1]={x=x,y=y,icon=icon,name=type(name)=="string" and name or ""} end
        end
    end
    local zone=GetCurrentMapZoneIndex()
    if zone and zone>0 and sv.explorePlaces then
        for i=1,GetNumPOIs(zone) do
            local x,y,_,icon,shown,locked,discovered,nearby=GetPOIMapInfo(zone,i)
            if (shown or typ==MAPTYPE_ZONE) and not locked and not discovered and not nearby and GetPOIType(zone,i)~=POI_TYPE_HOUSE then put(x,y,icon,GetPOIInfo(zone,i)) end
        end
    end
    local skyIcon="EsoUI/Art/MapPins/skyshard_seen.dds"
    local tracked
    if IsZoneStoryTracked and IsZoneStoryTracked() and GetTrackedZoneStoryActivityInfo then
        local _,kind,id=GetTrackedZoneStoryActivityInfo()
        if kind==ZONE_COMPLETION_TYPE_SKYSHARDS then tracked=id end
    end
    local nativeZone=zone and zone>0 and GetZoneId(zone)
    if nativeZone and nativeZone>0 and sv.exploreSky then
        local ids={nativeZone}
        local parent=GetParentZoneId and GetParentZoneId(nativeZone)
        if parent and parent>0 and parent~=nativeZone then ids[#ids+1]=parent end
        for _,id in ipairs(ids) do
            for i=1,GetNumSkyshardsInZone(id) do
                local shard=GetZoneSkyshardId(id,i)
                if shard~=tracked and GetSkyshardDiscoveryStatus(shard)==SKYSHARD_DISCOVERY_STATUS_UNDISCOVERED then
                    local x,y,shown=GetNormalizedPositionForSkyshardId(shard)
                    if shown then put(x,y,skyIcon,GetSkyshardHint(shard)) end
                end
            end
        end
    end
    local tile=GetMapTileTexture(1)
    if type(tile)~="string" then return pins end
    local key=(tile:gsub("\\","/"):match("([^/]+)$") or ""):lower():gsub("%.dds$",""):gsub("_[0-9]+$","")
    local db=mapData
    local function group(name) return db[name] and db[name][key] or {} end
    if sv.exploreSky then
        for _,p in ipairs(group("SkyShards")) do
            if p[5] and p[5]~=tracked and GetSkyshardDiscoveryStatus(p[5])==SKYSHARD_DISCOVERY_STATUS_UNDISCOVERED then put(p[1],p[2],skyIcon,GetSkyshardHint(p[5])) end
        end
    end
    if sv.exploreBosses then
        for _,p in ipairs(group("Bosses")) do
            local done=false
            if p[3] and IsAchievementComplete then done=IsAchievementComplete(p[3]) end
            if p[4] and GetAchievementCriterion then
                local _,cur,req=GetAchievementCriterion(p[3],p[4])
                if tonumber(cur) and tonumber(req) then done=cur>=req end
            end
            put(p[1],p[2],done and "EsoUI/Art/Icons/poi/poi_groupboss_complete.dds" or "EsoUI/Art/Icons/poi/poi_groupboss_incomplete.dds")
        end
    end
    if sv.exploreBooks and GetNumLoreCategories()>=1 then
        local _,numCollections=GetLoreCategoryInfo(1)
        local bookCounts={}
        for _,p in ipairs(group("Lorebooks")) do
            local collection,book=p[3],p[4]
            if collection and collection>=1 and collection<=numCollections and book and book>=1 then
                if bookCounts[collection]==nil then
                    local _,_,_,totalBooks=GetLoreCollectionInfo(1,collection)
                    bookCounts[collection]=totalBooks
                end
                if book<=bookCounts[collection] then
                    local title,icon,known=GetLoreBookInfo(1,collection,book)
                    if title~="" and not known then put(p[1],p[2],icon,title) end
                end
            end
        end
    end
    if sv.exploreTreasures then
        for _,p in ipairs(group("TreasureMaps")) do
            put(p[1],p[2],p[4] and "EsoUI/Art/Icons/poi/poi_crafting_incomplete.dds" or "EsoUI/Art/Icons/poi/poi_areaofinterest_incomplete.dds")
        end
    end
    if sv.exploreChests then
        for _,list in pairs(group("ChestData")) do for _,p in ipairs(list) do
            put(p[1],p[2],"EsoUI/Art/Icons/poi/poi_areaofinterest_incomplete.dds")
        end end
    end
    if sv.exploreFishing then
        local icons={"EsoUI/Art/Icons/crafting_slaughterfish.dds","EsoUI/Art/Icons/crafting_fishing_river_betty.dds","EsoUI/Art/Icons/crafting_fishing_merringar.dds","EsoUI/Art/Icons/crafting_fishing_perch.dds"}
        for _,p in ipairs(group("FishingNodes")) do put(p[1],p[2],icons[p[3]]) end
    end
    if sv.exploreAchievements then
        for achievement,list in pairs(group("Achievements")) do
            if not IsAchievementComplete(achievement) then
                for _,p in ipairs(list) do
                    local show=true
                    if p[3] then local _,cur,req=GetAchievementCriterion(achievement,p[3]);if cur and req then show=cur<req end end
                    if show then put(p[1],p[2],"EsoUI/Art/Icons/achievement_066.dds") end
                end
            end
        end
    end
    return pins
end
local exploreManager,exploreSignature,exploreStable,exploreRefreshPins
local function setupExploration()
    if exploreManager or not ZO_WorldMap_GetPinManager then return end
    local manager=ZO_WorldMap_GetPinManager()
    if not manager then return end
    manager:AddCustomPin("HavocExplorationPin",function(pm)
        for i,p in ipairs(exploreRefreshPins or explorationPins()) do pm:CreatePin(HavocExplorationPin,{icon=p.icon,id=i,name=p.name},p.x,p.y) end
    end,nil,{level=18,size=clamp(tonumber(sv.exploreSize) or 30,16,50),texture=function(pin)
        local tag=pin.m_PinTag
        return type(tag)=="table" and tag.icon or ""
    end},{
        tooltip=ZO_MAP_TOOLTIP_MODE.INFORMATION,
        categoryId=ZO_MapPin.PIN_ORDERS.DESTINATIONS,
        entryName=function(pin)
            local _,tag=pin:GetPinTypeAndTag()
            return type(tag)=="table" and tag.name or ""
        end,
        hasTooltip=function(pin)
            local _,tag=pin:GetPinTypeAndTag()
            return not IsInGamepadPreferredMode() and type(tag)=="table" and type(tag.name)=="string" and tag.name~=""
        end,
        creator=function(pin)
            local _,tag=pin:GetPinTypeAndTag()
            if type(tag)~="table" or type(tag.name)~="string" or tag.name=="" then return end
            local tip=ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
            if tip and tip.AddLine then
                tip:AddLine(zo_strformat(SI_UNIT_NAME,tag.name),"",ZO_TOOLTIP_DEFAULT_COLOR:UnpackRGB())
            end
        end,
    })
    manager:SetCustomPinEnabled(HavocExplorationPin,true)
    exploreManager=manager
    EM:RegisterForUpdate(NAME.."Explore",1200,function()
        if not ZO_WorldMap_IsWorldMapShowing or not ZO_WorldMap_IsWorldMapShowing() then exploreStable=nil;exploreSignature=nil;return end
        local id=GetCurrentMapId()
        if exploreStable~=id then exploreStable=id;return end
        local keys={tostring(id),tostring(sv.explore)}
        local pins=explorationPins()
        for _,p in ipairs(pins) do keys[#keys+1]=string.format("%.6f:%.6f:%s:%s",p.x,p.y,p.icon,p.name or "") end
        local signature=table.concat(keys,";")
        if signature~=exploreSignature then
            exploreSignature=signature
            -- ESO's RefreshCustomPins calls the layout callback synchronously.
            -- Reuse the already computed pins rather than scanning twice.
            exploreRefreshPins=pins
            exploreManager:RefreshCustomPins(HavocExplorationPin)
            exploreRefreshPins=nil
        end
    end)
end
local function rebuildPOI()
    map.poi={}
    if not sv.markers then return end
    local zone=GetCurrentMapZoneIndex()
    if type(zone)=="number" and zone>0 then
        for i=1,GetNumPOIs(zone) do
            local x,y,_,icon,shown,_,discovered,nearby=GetPOIMapInfo(zone,i)
            if shown and (discovered or nearby or (sv.explore and sv.explorePlaces)) then add(map.poi,x,y,icon) end
        end
    end
    addNativeSkyshards()
    for _,p in ipairs(explorationPins()) do
        local duplicate=false
        for _,q in ipairs(map.poi) do
            if p.icon==q.icon and math.abs(p.x-q.x)<.003 and math.abs(p.y-q.y)<.003 then duplicate=true;break end
        end
        if not duplicate then add(map.poi,p.x,p.y,p.icon) end
    end
    for i=1,GetNumMapLocations() do
        if IsMapLocationVisible(i) then local icon,x,y=GetMapLocationIcon(i);add(map.poi,x,y,icon) end
    end
end
local function travelBatch(now)
    if not sv.markers then return end
    if map.travelIndex==0 and now>=map.nextTravel then map.travelIndex=1;map.travelBuild={} end
    if map.travelIndex==0 then return end
    local total=GetNumFastTravelNodes();local last=math.min(total,map.travelIndex+59)
    for i=map.travelIndex,last do
        local known,_,x,y,icon,_,_,shown=GetFastTravelNodeInfo(i)
        if known and shown then add(map.travelBuild,x,y,icon) end
    end
    if last>=total then
        map.travel=map.travelBuild;map.travelBuild=nil;map.travelIndex=0;map.nextTravel=now+6000
    else map.travelIndex=last+1 end
end
local function setMap(id,nx,ny)
    map.id,map.nx,map.ny=id,nx,ny;map.lastX=nil;map.nextPins=0;map.nextNative=0;map.nativeReady=false;map.nativeAreas={};map.quest={};map.nextQuest=GetFrameTimeMilliseconds()+800
    map.poi={};map.travel={};map.resources={};map.ava={};map.nextAvA=0;map.nextResources=0;map.travelIndex=0;map.nextTravel=0
    for i=1,nx*ny do
        local c=map.tiles[i]
        if not c then c=texture(ui.view,nil,DL_CONTROLS,1);map.tiles[i]=c end
        c:SetTexture(GetMapTileTexture(i))
    end
    for i=nx*ny+1,#map.tiles do map.tiles[i]:SetHidden(true) end
end
local function drawTiles(x,y,s)
    local zoom=getZoom();local n=math.min(map.nx,map.ny)
    local tile=s*zoom/n
    local mw,mh=map.nx*tile,map.ny*tile
    local left=clamp(s/2-x*mw,s-mw,0)
    local top=clamp(s/2-y*mh,s-mh,0)
    if map.lastX~=left or map.lastY~=top or map.lastTile~=tile then
        for i=1,map.nx*map.ny do
            local c=map.tiles[i];local a=left+((i-1)%map.nx)*tile;local b=top+math.floor((i-1)/map.nx)*tile
            local l,t,r,bt=math.max(0,a),math.max(0,b),math.min(s,a+tile),math.min(s,b+tile)
            if r>l and bt>t then
                pos(c,ui.view,l,t,r-l,bt-t)
                c:SetTextureCoords((l-a)/tile,(r-a)/tile,(t-b)/tile,(bt-b)/tile)
                c:SetHidden(false)
            else c:SetHidden(true) end
        end
        map.lastX,map.lastY,map.lastTile=left,top,tile
    end
    return left,top,mw,mh
end
local function rebuildQuestPins(now,px,py)
    if now<(map.nextQuest or 0) then return end
    map.nextQuest=now+600;map.quest={}
    if not sv.markers or not DoesCurrentMapMatchMapForPlayerLocation() or not ZO_WorldMap_GetPinManager then return end
    local pm=ZO_WorldMap_GetPinManager()
    if not pm or not pm.GetActiveObjects then return end
    for _,pin in pairs(pm:GetActiveObjects()) do
        if pin.IsQuest and pin:IsQuest() and pin.GetNormalizedPosition and pin.GetQuestIndex then
            local q=pin:GetQuestIndex()
            -- GetNormalizedPosition can contain the native world-map overlap offset.
            -- Prefer the original condition position, not the visually displaced pin.
            local x,y
            if pin.GetOriginalPosition then x,y=pin:GetOriginalPosition() end
            if not valid(x,y) then x,y=pin:GetNormalizedPosition() end
            if q and IsValidQuestIndex(q) and valid(x,y) then
                local paused=HavocBigPack.QuestTracker and HavocBigPack.QuestTracker.IsPaused(q)
                local tracked=not paused and pin.IsAssisted and pin:IsAssisted()
                if not paused and (not sv.questFocusOnly or GetTrackedIsAssisted(TRACK_TYPE_QUEST,q)) then
                    local tex=pin.GetQuestIcon and pin:GetQuestIcon()
                    if not tex or tex=="" then
                        tex=pin.backgroundControl and pin.backgroundControl.GetTextureFileName and pin.backgroundControl:GetTextureFileName()
                    end
                    if type(tex)=="string" and tex~="" then
                        local symbolic=pin.IsSymbolicPosition and pin:IsSymbolicPosition() or false
                        local area=not symbolic and tonumber(pin.radius) or 0
                        local _,step,condition
                        if pin.GetQuestData then _,step,condition=pin:GetQuestData() end
                        local breadcrumbs=WORLD_MAP_QUEST_BREADCRUMBS
                        if not symbolic and breadcrumbs and breadcrumbs.GetQuestConditionPosition and step and condition then
                            local data=breadcrumbs:GetQuestConditionPosition(q,step,condition)
                            if data and type(data.areaRadius)=="number" and data.areaRadius>0 then area=data.areaRadius end
                        end
                        map.quest[#map.quest+1]={x=x,y=y,icon=tex,color=paused and {.3,.3,.34,1} or nil,
                            edge=tracked or GetTrackedIsAssisted(TRACK_TYPE_QUEST,q),quest=true,symbolic=symbolic,area=math.max(0,area or 0)}
                    end
                end
            end
        end
    end
    -- ESO's own cached objective positions also work while the map controls are hidden.
    if #map.quest==0 then
        local breadcrumbs=WORLD_MAP_QUEST_BREADCRUMBS
        if breadcrumbs and breadcrumbs.GetSteps then
            for q=1,MAX_JOURNAL_QUESTS do
                if IsValidQuestIndex(q) and not (HavocBigPack.QuestTracker and HavocBigPack.QuestTracker.IsPaused(q)) and (not sv.questFocusOnly or GetTrackedIsAssisted(TRACK_TYPE_QUEST,q)) then
                    local assisted=GetTrackedIsAssisted(TRACK_TYPE_QUEST,q)
                    local stem=GetJournalQuestZoneDisplayType(q)==ZONE_DISPLAY_TYPE_ZONE_STORY and "zoneStoryQuest" or (GetJournalQuestRepeatType(q)>QUEST_REPEAT_NOT_REPEATABLE and "repeatableQuest" or "quest")
                    for _,conditions in pairs(breadcrumbs:GetSteps(q) or {}) do
                        for _,data in pairs(conditions) do
                            if data.insideCurrentMapWorld and valid(data.xLoc,data.yLoc) then
                                local symbolic=data.symbolicState==QUEST_PIN_STATE_IS_SYMBOLIC_POSITION
                                local icon="EsoUI/Art/Compass/"..stem.."_icon"..(data.isBreadcrumb and "_door" or "")..(assisted and "_assisted" or "")..".dds"
                                map.quest[#map.quest+1]={x=data.xLoc,y=data.yLoc,icon=icon,edge=assisted,quest=true,symbolic=symbolic,area=symbolic and 0 or math.max(0,tonumber(data.areaRadius) or 0)}
                            end
                        end
                    end
                end
            end
        end
    end
end
local function rebuildAvAPins(now)
    if now<(map.nextAvA or 0) then return end
    map.nextAvA=now+2000
    map.ava={}
    if not sv.markers or not DoesCurrentMapMatchMapForPlayerLocation() then return end
    if not GetMapFilterType then return end
    local filterType=GetMapFilterType()
    local imperial=filterType==MAP_FILTER_TYPE_AVA_IMPERIAL
    if not imperial and filterType~=MAP_FILTER_TYPE_AVA_CYRODIIL then return end
    local imperialOverview=imperial and GetImperialCityMapIndex and GetCurrentMapIndex and GetCurrentMapIndex()==GetImperialCityMapIndex()
    if not (ZO_MapPin and ZO_MapPin.GetStaticPinTexture) then return end
    local pins={}
    local function addPin(pinType,x,y,factor)
        if not valid(x,y) or x<=0 or x>=1 or y<=0 or y>=1 or pinType==MAP_PIN_TYPE_INVALID then return end
        local icon=ZO_MapPin.GetStaticPinTexture(pinType)
        if type(icon)=="string" and icon~="" then
            pins[#pins+1]={x=x,y=y,icon=icon,sizeFactor=factor}
        end
    end
    local function filter(kind)
        return not kind or not ZO_WorldMap_IsPinGroupShown or ZO_WorldMap_IsPinGroupShown(kind)
    end
    -- Read only the live, local campaign map data used by ESO's own world map.
    if GetNumKeeps and GetKeepKeysByIndex and GetKeepPinInfo and IsLocalBattlegroundContext then
        local keepPins,attackPins={},{}
        for i=1,GetNumKeeps() do
            local keepId,context=GetKeepKeysByIndex(i)
            if keepId and context and IsLocalBattlegroundContext(context) then
                local kind=GetKeepType and GetKeepType(keepId)
                local resource=kind==KEEPTYPE_RESOURCE
                local district=kind==KEEPTYPE_IMPERIAL_CITY_DISTRICT
                if ((imperialOverview and district) or (not imperial and not district)) and (not resource or filter(MAP_FILTER_RESOURCE_KEEPS)) then
                    local pinType,x,y=GetKeepPinInfo(keepId,context)
                    if pinType and pinType~=MAP_PIN_TYPE_INVALID and valid(x,y) and x>0 and x<1 and y>0 and y<1 then
                        local icon=ZO_MapPin.GetStaticPinTexture(pinType)
                        if icon and icon~="" then
                            keepPins[#keepPins+1]={pinType=pinType,x=x,y=y,factor=resource and 1.0 or 1.5}
                            if GetKeepUnderAttack and GetKeepUnderAttack(keepId,context) then
                                local attackType=resource and MAP_PIN_TYPE_KEEP_ATTACKED_SMALL or MAP_PIN_TYPE_KEEP_ATTACKED_LARGE
                                if district and ZO_MapPin.GetUnderAttackPinForKeepPin then attackType=ZO_MapPin.GetUnderAttackPinForKeepPin(pinType) end
                                if attackType and attackType~=MAP_PIN_TYPE_INVALID then attackPins[#attackPins+1]={pinType=attackType,x=x,y=y,factor=resource and 1.5 or 2.0} end
                            end
                        end
                    end
                end
            end
        end
        for _,p in ipairs(attackPins) do addPin(p.pinType,p.x,p.y,p.factor) end
        for _,p in ipairs(keepPins) do addPin(p.pinType,p.x,p.y,p.factor) end
    end
    if filter(MAP_FILTER_KILL_LOCATIONS) and GetNumKillLocations and GetKillLocationPinInfo then
        for i=1,GetNumKillLocations() do
            local pinType,x,y=GetKillLocationPinInfo(i)
            addPin(pinType,x,y,1.1)
        end
    end
    -- Additional public markers from the native map manager (scrolls, camps and respawn points).
    local pm=ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager()
    if pm and pm.GetActiveObjects then
        for _,pin in pairs(pm:GetActiveObjects()) do
            if pin.GetNormalizedPosition and pin.GetPinTypeAndTag and
                ((pin.IsAvAObjective and pin:IsAvAObjective()) or
                 (pin.IsForwardCamp and pin:IsForwardCamp()) or
                 (pin.IsAvARespawn and pin:IsAvARespawn())) then
                local pinType=pin:GetPinTypeAndTag()
                local x,y=pin:GetNormalizedPosition()
                addPin(pinType,x,y,1.15)
            end
        end
    end
    map.ava=pins
end
-- Prefer the actual visible pin objects from the same native map.
-- This is read-only and never requests pins for other maps.
local function syncNativePins(now)
    if now<(map.nextNative or 0) then return end
    map.nextNative=now+650
    map.native={};map.nativeAreas={};map.nativeReady=false
    if not sv.markers or not DoesCurrentMapMatchMapForPlayerLocation() then return end
    local pm=ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager()
    if not pm or not pm.GetActiveObjects then return end
    local seen={}
    for _,pin in pairs(pm:GetActiveObjects()) do
        -- Area-only pins have a hidden icon on the native map. Read their blob and normalized radius separately.
        local blob=pin.GetBlobPinControl and pin:GetBlobPinControl()
        local areaRadius=tonumber(pin.radius)
        if blob and areaRadius and areaRadius>0 and (not pin.IsHidden or not pin:IsHidden()) then
            local x,y=pin.originalNormalizedX,pin.originalNormalizedY
            if not valid(x,y) and pin.GetNormalizedPosition then x,y=pin:GetNormalizedPosition() end
            local q=pin.GetQuestIndex and pin:GetQuestIndex()
            local validQuest=q and q>0 and IsValidQuestIndex(q)
            local paused=validQuest and HavocBigPack.QuestTracker and HavocBigPack.QuestTracker.IsPaused(q)
            if valid(x,y) and not paused and (not validQuest or not sv.questFocusOnly or GetTrackedIsAssisted(TRACK_TYPE_QUEST,q)) then
                local areaColor
                if blob.GetColor then
                    local r,g,b,a=blob:GetColor()
                    if type(r)=="number" and type(a)=="number" and a>0 then areaColor={r,g,b,a} end
                end
                if not areaColor and pin.GetCenterColor then
                    local color=pin:GetCenterColor()
                    if color and color.UnpackRGBA then areaColor={color:UnpackRGBA()} end
                end
                map.nativeAreas[#map.nativeAreas+1]={x=x,y=y,area=areaRadius,areaColor=areaColor,edge=true}
            end
        end

        if pin.GetNormalizedPosition and (not pin.IsHidden or not pin:IsHidden()) and not (pin.IsQuest and pin:IsQuest()) then
            local x,y=pin:GetNormalizedPosition()
            if valid(x,y) and x>0 and x<1 and y>0 and y<1 then
                local tex=pin.backgroundControl and pin.backgroundControl.GetTextureFileName and pin.backgroundControl:GetTextureFileName()
                if not tex or tex=="" then
                    local pinType=pin.GetPinTypeAndTag and pin:GetPinTypeAndTag()
                    if pinType and ZO_MapPin and ZO_MapPin.GetStaticPinTexture then tex=ZO_MapPin.GetStaticPinTexture(pinType) end
                end
                if type(tex)=="string" and tex~="" then
                    local low=tex:lower()
                    if not low:find("worldmapplayerpip",1,true) and not low:find("customdestination",1,true) then
                        local key=low..":"..math.floor(x*10000)..":"..math.floor(y*10000)
                        if not seen[key] then
                            seen[key]=true
                            local color
                            if pin.backgroundControl and pin.backgroundControl.GetColor then
                                local r,g,b,a=pin.backgroundControl:GetColor()
                                if type(r)=="number" then color={r,g,b,a} end
                            end
                            map.native[#map.native+1]={x=x,y=y,icon=tex,color=color}
                        end
                    end
                end
            end
        end
    end
    map.nativeReady=#map.native>0
end
local function pinIdentity(p)
    return p.icon:lower()..":"..math.floor(p.x*10000+.5)..":"..math.floor(p.y*10000+.5)
end
local function pinLists()
    if not map.nativeReady then return {map.poi,map.travel,map.resources,map.quest or {},map.ava or {}} end
    -- Imperial City may expose only part of its native pin list while the world map is closed.
    -- Supplement from the existing local-map caches, retaining native colour and avoiding duplicates.
    if not (DoesCurrentZoneHaveTelvarStoneBehavior and DoesCurrentZoneHaveTelvarStoneBehavior()) then return {map.native,map.quest or {}} end
    local seen, extra={},{}
    for _,p in ipairs(map.native) do seen[pinIdentity(p)]=true end
    for _,list in ipairs({map.poi,map.travel,map.ava or {}}) do
        for _,p in ipairs(list) do
            local key=pinIdentity(p)
            if not seen[key] then seen[key]=true;extra[#extra+1]=p end
        end
    end
    return {extra,map.native,map.quest or {}}
end
local function drawPins(left,top,mw,mh,s)
    local count,dotCount,areaCount=0,0,0
    local iconSize=18*clamp(tonumber(sv.pinScale) or 135,75,300)/100;local radius=math.max(1,s/2-iconSize/2-2)
    local areaSeen={}
    local function drawArea(p)
        if not p.area or p.area<=0 then return end
        local x,y=left+p.x*mw,top+p.y*mh
        local dx,dy=x-s/2,y-s/2
        local ar=p.area*mh -- ESO normalizes radius against map height, not width.
        if dx*dx+dy*dy>(s/2+ar)^2 then return end
        local key=string.format("%.5f:%.5f:%.5f",p.x,p.y,p.area)
        if areaSeen[key] then return end
        areaSeen[key]=true
        areaCount=areaCount+1
        local area=map.questAreas[areaCount]
        if not area then
            -- Reuse ESO's own circular map-pin template, with minimap sibling layering.
            area=WM:CreateControlFromVirtual(NAME.."SearchArea"..areaCount,ui.view,"ZO_PinBlob")
            area:SetMouseEnabled(false)
            area:SetDrawTier(DT_MEDIUM);area:SetDrawLayer(DL_OVERLAY);area:SetDrawLevel(1)
            area:SetPixelRoundingEnabled(false)
            map.questAreas[areaCount]=area
        end
        local color=p.areaColor
        if not color then
            local nativeColor=p.edge and ZO_MAP_PIN_ASSISTED_COLOR or ZO_MAP_PIN_NORMAL_COLOR
            color=nativeColor and {nativeColor:UnpackRGBA()} or {0.25,0.82,0.85,0.55}
        end
        area:SetColor(unpack(color))
        pos(area,ui.view,x-ar,y-ar,ar*2,ar*2)
        area:SetHidden(false)
    end

    local function draw(p)
        local x,y=left+p.x*mw,top+p.y*mh;local drawSize=p.size or iconSize*(p.sizeFactor or 1)
        local pinRadius=math.max(1,s/2-drawSize/2-2)
        local dx,dy=x-s/2,y-s/2;local distance=math.sqrt(dx*dx+dy*dy)
        if p.quest then drawArea(p) end
        if distance>s/2 and not p.edge then return end
        local offMap=distance>s/2
        if distance>pinRadius and (not p.quest or offMap) then x=s/2+dx*pinRadius/distance;y=s/2+dy*pinRadius/distance end
        -- A visible quest uses its true center even close to the map edge.
        -- For a pinpoint objective, the small gold dot is the actual coordinate;
        -- a search radius or symbolic doorway never pretends to be a pinpoint.
        local pinpoint=p.quest and not offMap and not p.symbolic and (p.area or 0)==0
        if pinpoint then
            dotCount=dotCount+1
            local dot=map.questDots[dotCount]
            if not dot then
                dot=panel(ui.view,1,.85,.4,1);dot:SetEdgeColor(.10,.06,.02,1)
                dot:SetDrawLayer(DL_OVERLAY);dot:SetDrawLevel(3);map.questDots[dotCount]=dot
            end
            pos(dot,ui.view,x-3,y-3,6,6);dot:SetHidden(false)
        end
        count=count+1
        local c=map.pins[count]
        if not c then c=texture(ui.view,nil,DL_OVERLAY,2);map.pins[count]=c end
        if c.lastTexture~=p.icon then c:SetTexture(p.icon);c.lastTexture=p.icon end
        local color=p.color;if type(color)=="table" then c:SetColor(color[1] or 1,color[2] or 1,color[3] or 1,color[4] or 1) else c:SetColor(1,1,1,1) end
        local iconY=pinpoint and y-drawSize*.42 or y
        pos(c,ui.view,x-drawSize/2,iconY-drawSize/2,drawSize,drawSize);c:SetHidden(false)
    end
    if sv.markers then
        for _,p in ipairs(map.nativeAreas or {}) do drawArea(p) end
        local lists=pinLists()
        for _,list in ipairs(lists) do for _,p in ipairs(list) do draw(p) end end
        if not map.nativeReady and GetGroupSize and GetGroupUnitTagByIndex then
            for i=1,GetGroupSize() do
                local tag=GetGroupUnitTagByIndex(i)
                if tag and not AreUnitsEqual(tag,"player") then
                    local x,y,_,shown=GetMapPlayerPosition(tag)
                    if shown and valid(x,y) then draw({x=x,y=y,icon="EsoUI/Art/MapPins/activeCompanion_pin.dds"}) end
                end
            end
        end
    end
    for i=count+1,#map.pins do map.pins[i]:SetHidden(true) end
    for i=dotCount+1,#map.questDots do map.questDots[i]:SetHidden(true) end
    for i=areaCount+1,#map.questAreas do map.questAreas[i]:SetHidden(true) end
    local wx,wy=GetMapPlayerWaypoint()
    if valid(wx,wy) and (wx~=0 or wy~=0) then
        local x,y=left+wx*mw,top+wy*mh
        local dx,dy=x-s/2,y-s/2
        local distance=math.sqrt(dx*dx+dy*dy)
        if distance>radius then x=s/2+dx*radius/distance;y=s/2+dy*radius/distance end
        local size=iconSize*1.25;pos(ui.waypoint,ui.view,x-size/2,y-size/2,size,size);ui.waypoint:SetHidden(false)
    else ui.waypoint:SetHidden(true) end
end
-- Only the player's heading needs frame-rate updates. Map/POI work stays throttled.
local function rotatePlayer()
    if not ui or not sv.visible or ui.win:IsHidden() or ui.view:IsHidden() or ui.player:IsHidden() then return end
    local rotation=map.playerSymbolic and 0 or (GetPlayerCameraHeading and GetPlayerCameraHeading() or map.playerHeading or 0)
    if type(rotation)=="number" and rotation~=map.lastRotation then
        map.lastRotation=rotation
        ui.player:SetTextureRotation(rotation)
    end
end
update=function()
    if not ui then return end
    local visible=sv.visible and hud()
    ui.ringGrip:SetMouseEnabled(visible and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode())
    if drag and (not HavocBigPack.Locale.CanEditHUD() or IsInGamepadPreferredMode()) then stopDrag() end
    ui.win:SetHidden(not visible)
    if not visible then if drag then stopDrag() end;return end
    local now=GetFrameTimeMilliseconds()
    updateClock(now)
    if now>=map.nextMap then
        map.nextMap=now+800
        if not DoesCurrentMapMatchMapForPlayerLocation() then
            local result=SetMapToPlayerLocation()
            if result==SET_MAP_RESULT_MAP_CHANGED and CALLBACK_MANAGER then
                CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
            end
        end
    end
    local x,y,heading,shown,symbolic=GetMapPlayerPosition("player")
    if not valid(x,y) or shown==false then
        ui.view:SetHidden(true);ui.zone:SetText(tr("Karte wird geladen","Loading map"));return
    end
    local id=GetCurrentMapId();local nx,ny=GetMapNumTiles()
    if not nx or not ny or nx<1 or ny<1 or nx*ny>400 then ui.view:SetHidden(true);return end
    ui.view:SetHidden(false)
    if map.id~=id or map.nx~=nx or map.ny~=ny then
        setMap(id,nx,ny)
        refreshZoomContext()
    end
    if map.startupRefresh and now>=map.startupRefresh and DoesCurrentMapMatchMapForPlayerLocation() then
        local stage=map.startupStage or 1
        if stage==1 and CALLBACK_MANAGER then CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged") end
        map.lastX=nil;map.nextPins=0;map.nextTravel=0;map.nextQuest=now+700;map.nextResources=0;map.nextAvA=0
        clip()
        if stage<3 then map.startupStage=stage+1;map.startupRefresh=now+(stage==1 and 1500 or 2500)
        else map.startupRefresh=nil;map.startupStage=nil end
    end
    if now>=map.nextPins then
        local oldPins=map.poi
        local success=pcall(rebuildPOI)
        if not success then map.poi=oldPins;map.nextPins=now+750
        else map.nextPins=now+(#map.poi==0 and 900 or 3500) end
    end
    travelBatch(now)
    if not pcall(syncNativePins,now) then map.nativeReady=false end
    syncResourcePins(now)
    rebuildQuestPins(now,x,y)
    if not pcall(rebuildAvAPins,now) then map.ava={} end
    local s=sv.size-6;local l,t,mw,mh=drawTiles(x,y,s)
    drawPins(l,t,mw,mh,s)
    local px,py=l+x*mw,t+y*mh
    local dx,dy=px-s/2,py-s/2;local r=math.sqrt(dx*dx+dy*dy)
    if r>s/2-12 then px=s/2+dx*(s/2-12)/r;py=s/2+dy*(s/2-12)/r end
    pos(ui.player,ui.view,px-13,py-13,26,26)
    map.playerSymbolic=symbolic;map.playerHeading=tonumber(heading) or 0
    ui.player:SetHidden(false);rotatePlayer()
    local mapName=GetMapName();if zo_strformat then mapName=zo_strformat("<<1>>",mapName) end;ui.zone:SetText(mapName.."  |  "..string.format("%.1fx",getZoom()))
end
local function rememberExplore(key,value)
    sv[key]=value
end
local function initialize()
    if ui then return end
    ui={};ui.win=HavocBigPack.StableUI.Create(WM,NAME.."Window")
    ui.win:SetDrawTier(DT_MEDIUM);ui.win:SetMouseEnabled(false);ui.win:SetHidden(true)
    ui.ring=panel(ui.win,.14,.026,.032,1);ui.ring:SetEdgeColor(unpack(GOLD))
    ui.view=WM:CreateControl(nil,ui.win,CT_CONTROL);ui.view:SetMouseEnabled(false)
    ui.ringGrip=WM:CreateControl(nil,ui.win,CT_CONTROL)
    ui.ringGrip:SetDrawTier(DT_HIGH);ui.ringGrip:SetDrawLayer(DL_OVERLAY);ui.ringGrip:SetMouseEnabled(false)
    ui.ringGrip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT or not GetUIMousePosition then return end
        local x,y=HavocBigPack.StableUI.Mouse();local cx,cy=HavocBigPack.StableUI.Center(ui.ring)
        if not x or not y or not cx or not cy then return end
        local dx,dy=x-cx,y-cy;local rr=dx*dx+dy*dy
        if rr>=(sv.size*.42)^2 and rr<=(sv.size*.55)^2 then startDrag() end
    end)
    ui.ringGrip:SetHandler("OnMouseUp",stopDrag)
    ui.bg=panel(ui.view,.095,.018,.024,1);ui.bg:SetEdgeColor(.095,.018,.024,1)
    ui.waypoint=texture(ui.view,"EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination_white.dds",DL_OVERLAY,3)
    ui.waypoint:SetColor(.3,.75,1,1)
    ui.player=texture(ui.view,"EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds",DL_OVERLAY,4)
    ui.view:SetHandler("OnUpdate",rotatePlayer)
    ui.north=label(ui.win,"N",GOLD);ui.north:SetDrawLayer(DL_OVERLAY);ui.north:SetDrawLevel(6)
    ui.footer=WM:CreateControl(nil,ui.win,CT_CONTROL);ui.footer:SetMouseEnabled(false)
    ui.zone=label(ui.footer,"",GOLD,"ZoFontGameSmall")
    ui.clock=label(ui.footer,"",GOLD,"ZoFontGameBold")
    ui.played=label(ui.footer,"",{1,.88,.57,1},"ZoFontGameBold")
    EM:RegisterForEvent(NAME,EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    -- Native event notifications invalidate only the local cache; no extra map or server requests.
    for _,event in ipairs({EVENT_QUEST_POSITION_REQUEST_COMPLETE,EVENT_QUEST_ADVANCED,EVENT_QUEST_REMOVED,EVENT_QUEST_ADDED}) do
        EM:RegisterForEvent(NAME.."QuestPins",event,function()map.nextQuest=0 end)
    end
    ui.ring:SetHandler("OnRectChanged",clip);ui.view:SetHandler("OnRectChanged",clip)
    layout()
    setupExploration()
    -- BigPack centralizes all settings in its own window.
    EM:RegisterForUpdate(NAME,125,update)
    update()
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~="HavocBigPack" then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    sv=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Map",defaults)

    if type(sv.played)~="table" then sv.played={} end
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function() map.id=nil;map.nextMap=0;map.nextClock=0;map.startupStage=1;map.startupRefresh=GetFrameTimeMilliseconds()+900;initialize() end)
    SLASH_COMMANDS["/havocmap"]=function(arg)
        if not ui then return end
        arg=(arg or ""):lower()
        if arg=="de" or arg=="en" or arg=="auto" then HavocBigPack.Locale.Set(arg)
        elseif arg=="settings" then if SLASH_COMMANDS["/havocbigpacksettings"] then SLASH_COMMANDS["/havocbigpacksettings"]("") end
        elseif arg=="reset" then sv.x=-1;sv.y=45;sv.zoom=defaults.zoom;sv.zoomCity=defaults.zoomCity;sv.zoomDungeon=defaults.zoomDungeon;sv.size=300;sv.pinScale=135;layout()
        elseif arg:match("^exploresize%s+%d+$") then
            rememberExplore("exploreSize",clamp(tonumber(arg:match("%d+")) or 30,16,50))
            say("Kartensymbolgroesse gespeichert. Bitte /reloadui.","World map icon size saved. Please /reloadui.")
        elseif arg:match("^explore %a+$") then
            local opts={places="explorePlaces",sky="exploreSky",bosses="exploreBosses",books="exploreBooks",treasures="exploreTreasures",chests="exploreChests",fishing="exploreFishing",achievements="exploreAchievements"}
            local kind=arg:match("%a+$");local key=opts[kind]
            if key then rememberExplore(key,not sv[key]);map.nextPins=0;exploreSignature=nil;say(kind..": "..tostring(sv[key]),kind..": "..tostring(sv[key])) end
        elseif arg=="explore" then rememberExplore("explore",not sv.explore);map.nextPins=0;exploreSignature=nil;say(sv.explore and "Erkundungspunkte an" or "Erkundungspunkte aus",sv.explore and "Exploration markers on" or "Exploration markers off")
        elseif arg=="pins" then sv.markers=not sv.markers;map.nextPins=0;map.nextTravel=0
        elseif arg=="hide" or arg=="show" then sv.visible=arg=="show"
        elseif arg:match("^icons%s+%d+$") then sv.pinScale=clamp(tonumber(arg:match("%d+")) or 135,75,300)
        elseif arg:match("^size%s+%d+$") then sv.size=tonumber(arg:match("%d+"));layout()
        elseif arg:match("^zoom%s+[%d%.]+$") then setZoom(activeZoomKey(),tonumber(arg:match("[%d%.]+")))
        elseif arg:match("^zoomcity%s+[%d%.]+$") then setZoom("zoomCity",tonumber(arg:match("[%d%.]+")))
        elseif arg:match("^zoomdungeon%s+[%d%.]+$") then setZoom("zoomDungeon",tonumber(arg:match("[%d%.]+")))
        elseif arg:match("^zoomworld%s+[%d%.]+$") then setZoom("zoom",tonumber(arg:match("[%d%.]+")))
        else
            sv.visible=true
            SCENE_MANAGER:SetInUIMode(true)
            say("Kartenrand ziehen; Groesse, Sprache und Zoom: /havocmap settings.","Drag map edge; size, language and zoom: /havocmap settings.")
        end
        update()
    end
end)
