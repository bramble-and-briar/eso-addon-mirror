local NAME="HavocMinimap"
local mapData=HavocMapData -- Manifest loads HavocMapData.lua first.
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local sv,ui,update,drag
local GOLD={.94,.76,.41,1}
local defaults={size=300,zoom=3,language="auto",x=-1,y=45,visible=true,markers=true,pinScale=135,explore=true,exploreSize=30,explorePlaces=true,exploreSky=true,exploreBosses=true,exploreBooks=false,exploreTreasures=false,exploreChests=false,exploreFishing=false,exploreAchievements=false,played={}}
local map={tiles={},pins={},poi={},travel={},resources={},nextResources=0,id=nil,nx=0,ny=0,nextMap=0,nextPins=0,nextClock=0,nextTravel=0,travelIndex=0,lastX=nil,lastY=nil}
local function clamp(v,lo,hi) return math.max(lo,math.min(hi,v)) end
local function tr(de,en)
    local l=sv and sv.language or "auto"
    if l=="auto" then l=GetCVar("language.2") end
    return l=="de" and de or en
end
local function say(de,en) if d then d("|cEFD08AHavocMinimap|r: "..tr(de,en)) end end
local function pos(c,p,x,y,w,h)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)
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
local function solid(parent,r,g,b,a)
    local c=panel(parent,r,g,b,a);c:SetEdgeColor(0,0,0,0)
    return c
end
local function button(parent,title,fn)
    local c=WM:CreateControl(nil,parent,CT_CONTROL)
    c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(8)
    c.outer={};c.inner={}
    for i=1,3 do c.outer[i]=solid(c,unpack(GOLD));c.inner[i]=solid(c,.045,.055,.075,.94);c.outer[i]:SetDrawLevel(1);c.inner[i]:SetDrawLevel(2) end
    local l=label(c,title,GOLD,"ZoFontGameBold");l:SetAnchorFill(c);l:SetDrawLevel(3)
    c:SetMouseEnabled(true)
    c:SetHandler("OnMouseUp",function(_,key,up) if key==MOUSE_BUTTON_INDEX_LEFT and up~=false then fn() end end)
    local function shade(r,g,b,a) for _,v in ipairs(c.inner) do v:SetCenterColor(r,g,b,a) end end
    c:SetHandler("OnMouseEnter",function() shade(.23,.18,.09,.98) end)
    c:SetHandler("OnMouseExit",function() shade(.045,.055,.075,.94) end)
    c.text=l;return c
end
local function pill(c,parent,x,y,w,h)
    pos(c,parent,x,y,w,h)
    local function shape(parts,inset)
        local d=h-2*inset
        pos(parts[1],c,inset,inset,d,d)
        pos(parts[2],c,h/2,inset,math.max(1,w-h),d)
        pos(parts[3],c,w-h+inset,inset,d,d)
        for _,i in ipairs({1,3}) do
            local piece=parts[i];local cx,cy=piece:GetCenter()
            if cx and cy and piece.SetCircularClip then piece:SetCircularClip(cx,cy,d/2) end
        end
    end
    shape(c.outer,0);shape(c.inner,1.5)
end
local function arcTab(c,parent,pad,w,path,x1,y1,x2,y2,angle)
    if not c.art then
        for _,list in ipairs({c.inner,c.outer}) do for _,part in ipairs(list) do part:SetHidden(true) end end
        c.art=texture(c,path,DL_OVERLAY,1);c.art:SetHidden(false)
        c:SetHandler("OnMouseEnter",function() c.art:SetColor(1,1,.85,1);c.text:SetColor(1,1,.9,1) end)
        c:SetHandler("OnMouseExit",function() c.art:SetColor(1,1,1,1);c.text:SetColor(unpack(GOLD)) end)
    end
    pos(c,parent,pad+(.5+x1)*w,pad+(.5+y1)*w,(x2-x1)*w,(y2-y1)*w)
    pos(c.art,c,0,0,(x2-x1)*w,(y2-y1)*w)
    local a=math.rad(angle)
    local tx=(.535*math.cos(a)-x1)*w
    local ty=(.535*math.sin(a)-y1)*w
    local font=clamp(math.floor(w*.05),11,20)
    c.text:SetFont("$(BOLD_FONT)|"..font.."|soft-shadow-thick")
    c.text:SetDrawLayer(DL_OVERLAY);c.text:SetDrawLevel(3)
    pos(c.text,c,tx-48,ty-13,96,26)
    if c.text.SetTransformNormalizedOriginPoint and c.text.SetTransformRotationZ then
        c.text:SetTransformNormalizedOriginPoint(.5,.5)
        c.text:SetTransformRotationZ(-math.rad(angle+90))
    end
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
    if x and y and ui.ring.SetCircularClip then ui.ring:SetCircularClip(x,y,sv.size/2) end
    local ix,iy=ui.view:GetCenter()
    if ix and iy and ui.view.SetCircularClip then ui.view:SetCircularClip(ix,iy,(sv.size-6)/2) end
end
local function layout()
    if not ui then return end
    local pad=60
    local limit=math.max(180,math.min(650,GuiRoot:GetWidth()-2*pad,GuiRoot:GetHeight()-120))
    sv.size=clamp(tonumber(sv.size) or 300,180,limit)
    local w=sv.size;pad=math.max(32,math.ceil(w*.085))
    local x=sv.x<0 and GuiRoot:GetWidth()-w-pad or sv.x
    x=clamp(x,pad,math.max(pad,GuiRoot:GetWidth()-w-pad))
    local y=clamp(tonumber(sv.y) or 45,pad,math.max(pad,GuiRoot:GetHeight()-w-86))
    sv.x,sv.y=x,y
    pos(ui.win,GuiRoot,x-pad,y-pad,w+2*pad,w+pad+86)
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
    local h=26
    arcTab(ui.buttons[3],ui.win,pad,w,"HavocMinimap/TabLanguage.dds",-.22,-.58,.22,-.47,-90)
    arcTab(ui.buttons[4],ui.win,pad,w,"HavocMinimap/TabMove.dds",.17,-.57,.56,-.19,-48)
    local r=w/2+11
    local function arc(c,angle)
        local a=math.rad(angle)
        pill(c,ui.win,pad+w/2+math.cos(a)*r-14,pad+w/2+math.sin(a)*r-14,28,28)
    end
    arc(ui.buttons[1],151)
    arc(ui.buttons[2],133)
    ui.buttons[3].text:SetText(tr("DE / EN","EN / DE"))
    ui.buttons[4].text:SetText(tr("Ziehen","Move"))
    clip();map.lastX=nil;map.nextClock=0
end
local function resize(delta) sv.size=(tonumber(sv.size) or 300)+delta;layout();if update then update() end end
local function zoom(delta)
    sv.zoom=clamp((tonumber(sv.zoom) or 3)*((delta>0) and 1.18 or (1/1.18)),1,18)
    map.lastX=nil;if update then update() end
end
local function stopDrag() drag=nil;EM:UnregisterForUpdate(NAME.."Drag") end
local function startDrag()
    if not hud() or not GetUIMousePosition then return end
    stopDrag();local x,y=GetUIMousePosition()
    if not x or not y then return end
    drag={x=x,y=y,left=sv.x,top=sv.y}
    EM:RegisterForUpdate(NAME.."Drag",33,function()
        if not drag or not hud() then stopDrag();return end
        local mx,my=GetUIMousePosition();if not mx or not my then return end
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
local function syncResourcePins(now)
    if now<map.nextResources then return end
    map.nextResources=now+400
    map.resources={}
    if not sv.markers then return end
    if HavocRessourcen and HavocRessourcen.ready and HavocRessourcen.GetPins then
        for _,pin in ipairs(HavocRessourcen:GetPins()) do add(map.resources,pin.x,pin.y,pin.icon,nil,pin.size) end
        return
    end
    local rr=ResourceRadar and ResourceRadar.settings
    local detector=LibNodeDetection and LibNodeDetection.detection
    if not rr or not rr.displayNodesOnMap or not rr.pinTextures or not detector or not detector.knownPositionCompassPins then return end
    if not DoesCurrentMapMatchMapForPlayerLocation() then return end
    local zoneId=GetZoneId(GetUnitZoneIndex("player"))
    for _,node in pairs(detector.knownPositionCompassPins) do
        local kind=node.pinTypeId
        if kind and type(node.worldX)=="number" and type(node.worldY)=="number" and not (rr.removeOnDetection and rr.removeOnDetection[kind]) then
            local x,y=GetNormalizedWorldPosition(zoneId,node.worldX*100,0,node.worldY*100)
            add(map.resources,x,y,rr.pinTextures[kind],rr.pinColors and rr.pinColors[kind],12)
        end
    end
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
    local function put(x,y,icon)
        if type(icon)=="string" and icon~="" and valid(x,y) and x>0 and y>0 and x<1 and y<1 then
            local key=string.format("%.3f:%.3f:%s",x,y,icon)
            if not seen[key] then seen[key]=true;pins[#pins+1]={x=x,y=y,icon=icon} end
        end
    end
    local zone=GetCurrentMapZoneIndex()
    if zone and zone>0 and sv.explorePlaces then
        for i=1,GetNumPOIs(zone) do
            local x,y,_,icon,shown,locked,discovered,nearby=GetPOIMapInfo(zone,i)
            if (shown or typ==MAPTYPE_ZONE) and not locked and not discovered and not nearby and GetPOIType(zone,i)~=POI_TYPE_HOUSE then put(x,y,icon) end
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
                    if shown then put(x,y,skyIcon) end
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
            if p[5] and p[5]~=tracked and GetSkyshardDiscoveryStatus(p[5])==SKYSHARD_DISCOVERY_STATUS_UNDISCOVERED then put(p[1],p[2],skyIcon) end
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
                    if title~="" and not known then put(p[1],p[2],icon) end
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
        for i,p in ipairs(exploreRefreshPins or explorationPins()) do pm:CreatePin(HavocExplorationPin,{icon=p.icon,id=i},p.x,p.y) end
    end,nil,{level=18,size=clamp(tonumber(sv.exploreSize) or 30,16,50),texture=function(pin)
        local tag=pin.m_PinTag
        return type(tag)=="table" and tag.icon or ""
    end})
    manager:SetCustomPinEnabled(HavocExplorationPin,true)
    exploreManager=manager
    EM:RegisterForUpdate(NAME.."Explore",1200,function()
        if not ZO_WorldMap_IsWorldMapShowing or not ZO_WorldMap_IsWorldMapShowing() then exploreStable=nil;exploreSignature=nil;return end
        local id=GetCurrentMapId()
        if exploreStable~=id then exploreStable=id;return end
        local keys={tostring(id),tostring(sv.explore)}
        local pins=explorationPins()
        for _,p in ipairs(pins) do keys[#keys+1]=string.format("%.6f:%.6f:%s",p.x,p.y,p.icon) end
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
    map.id,map.nx,map.ny=id,nx,ny;map.lastX=nil;map.nextPins=0;map.quest={};map.nextQuest=GetFrameTimeMilliseconds()+800
    map.poi={};map.travel={};map.resources={};map.nextResources=0;map.travelIndex=0;map.nextTravel=0
    for i=1,nx*ny do
        local c=map.tiles[i]
        if not c then c=texture(ui.view,nil,DL_CONTROLS,1);map.tiles[i]=c end
        c:SetTexture(GetMapTileTexture(i))
    end
    for i=nx*ny+1,#map.tiles do map.tiles[i]:SetHidden(true) end
end
local function drawTiles(x,y,s)
    local zoom=clamp(tonumber(sv.zoom) or 3,1,18);local n=math.min(map.nx,map.ny)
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
            local q=pin:GetQuestIndex();local x,y=pin:GetNormalizedPosition()
            if q and IsValidQuestIndex(q) and valid(x,y) then
                local paused=HavocQuest and HavocQuest.IsQuestPaused and HavocQuest.IsQuestPaused(q)
                local tracked=not paused and pin.IsAssisted and pin:IsAssisted()
                if tracked or (x-px)^2+(y-py)^2<=.14^2 then
                    local tex=pin.GetQuestIcon and pin:GetQuestIcon()
                    if not tex or tex=="" then
                        tex=pin.backgroundControl and pin.backgroundControl.GetTextureFileName and pin.backgroundControl:GetTextureFileName()
                    end
                    add(map.quest,x,y,tex,paused and {.3,.3,.34,1} or nil,nil,tracked)
                end
            end
        end
    end
end
local function drawPins(left,top,mw,mh,s)
    local count=0;local iconSize=18*clamp(tonumber(sv.pinScale) or 135,75,300)/100;local radius=math.max(1,s/2-iconSize/2-2)
    local function draw(p)
        local x,y=left+p.x*mw,top+p.y*mh;local drawSize=p.size or iconSize
        local pinRadius=math.max(1,s/2-drawSize/2-2)
        local dx,dy=x-s/2,y-s/2;local distance=math.sqrt(dx*dx+dy*dy)
        if distance>s/2 and not p.edge then return end
        if distance>pinRadius then x=s/2+dx*pinRadius/distance;y=s/2+dy*pinRadius/distance end
        count=count+1
        local c=map.pins[count]
        if not c then c=texture(ui.view,nil,DL_OVERLAY,2);map.pins[count]=c end
        if c.lastTexture~=p.icon then c:SetTexture(p.icon);c.lastTexture=p.icon end
        local color=p.color;if type(color)=="table" then c:SetColor(color[1] or 1,color[2] or 1,color[3] or 1,color[4] or 1) else c:SetColor(1,1,1,1) end
        pos(c,ui.view,x-drawSize/2,y-drawSize/2,drawSize,drawSize);c:SetHidden(false)
    end
    if sv.markers then
        for _,list in ipairs({map.poi,map.travel,map.resources,map.quest or {}}) do for _,p in ipairs(list) do draw(p) end end
        if GetGroupSize and GetGroupUnitTagByIndex then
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
    local wx,wy=GetMapPlayerWaypoint()
    if valid(wx,wy) and (wx~=0 or wy~=0) then
        local x,y=left+wx*mw,top+wy*mh
        local dx,dy=x-s/2,y-s/2
        local distance=math.sqrt(dx*dx+dy*dy)
        if distance>radius then x=s/2+dx*radius/distance;y=s/2+dy*radius/distance end
        local size=iconSize*1.25;pos(ui.waypoint,ui.view,x-size/2,y-size/2,size,size);ui.waypoint:SetHidden(false)
    else ui.waypoint:SetHidden(true) end
end
update=function()
    if not ui then return end
    local visible=sv.visible and hud()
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
    if map.id~=id or map.nx~=nx or map.ny~=ny then setMap(id,nx,ny) end
    if map.startupRefresh and now>=map.startupRefresh and DoesCurrentMapMatchMapForPlayerLocation() then
        local stage=map.startupStage or 1
        if stage==1 and CALLBACK_MANAGER then CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged") end
        map.lastX=nil;map.nextPins=0;map.nextTravel=0;map.nextQuest=now+700;map.nextResources=0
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
    syncResourcePins(now)
    rebuildQuestPins(now,x,y)
    local s=sv.size-6;local l,t,mw,mh=drawTiles(x,y,s)
    drawPins(l,t,mw,mh,s)
    local px,py=l+x*mw,t+y*mh
    local dx,dy=px-s/2,py-s/2;local r=math.sqrt(dx*dx+dy*dy)
    if r>s/2-12 then px=s/2+dx*(s/2-12)/r;py=s/2+dy*(s/2-12)/r end
    pos(ui.player,ui.view,px-13,py-13,26,26)
    local rotation=symbolic and 0 or (GetPlayerCameraHeading and GetPlayerCameraHeading() or tonumber(heading) or 0)
    ui.player:SetTextureRotation(rotation);ui.player:SetHidden(false)
    local mapName=GetMapName();if zo_strformat then mapName=zo_strformat("<<1>>",mapName) end;ui.zone:SetText(mapName.."  |  "..string.format("%.1fx",sv.zoom))
end
local function rememberExplore(key,value)
    sv[key]=value
end
local function loadExplorePrefs()
    if sv.ownPreferencesV1 then return end
    local legacy=HavocMinimapSettings
    local account=GetDisplayName()
    local oldRoot=type(legacy)=="table" and legacy.Default
    local oldAccount=type(oldRoot)=="table" and oldRoot[account]
    local old=type(oldAccount)=="table" and oldAccount["$AccountWide"]
    if type(old)=="table" then
        for key in pairs(defaults) do
            if old[key]~=nil then sv[key]=type(old[key])=="table" and ZO_DeepTableCopy(old[key]) or old[key] end
        end
    end
    local profiles=type(legacy)=="table" and legacy.HavocExploreProfiles
    local explore=type(profiles)=="table" and profiles[account]
    if type(explore)=="table" then
        for key in pairs(defaults) do
            if key:match("^explore") then
                local v=explore[key]
                if v=="on" then sv[key]=true elseif v=="off" then sv[key]=false elseif type(v)=="number" then sv[key]=v end
            end
        end
    end
    sv.ownPreferencesV1=true
end
local explorePanel
local function initExploreSettings()
    if explorePanel then return end
    local LAM=LibAddonMenu2
    if not LAM then return end
    explorePanel=LAM:RegisterAddonPanel(NAME.."Settings",{type="panel",name="HavocMinimap",displayName="|cEFD08AHavocMinimap|r",author="Havoc",version="0.1.17",registerForRefresh=true,registerForDefaults=true})
    local options={{type="header",name=tr("Erkundungsmarker","Exploration markers")}}
    local function checkbox(key,de,en)
        options[#options+1]={type="checkbox",name=tr(de,en),getFunc=function()return sv[key] end,setFunc=function(v)rememberExplore(key,v);map.nextPins=0;exploreSignature=nil end,default=defaults[key]}
    end
    checkbox("explore","Erkundungsmarker aktiv","Enable exploration markers")
    checkbox("explorePlaces","Unentdeckte Orte","Undiscovered locations")
    checkbox("exploreSky","Himmelsscherben","Skyshards")
    checkbox("exploreBosses","Bosse","Bosses")
    checkbox("exploreBooks","Buecher","Lore books")
    checkbox("exploreTreasures","Schatzkarten und Fundberichte","Treasure maps and surveys")
    checkbox("exploreChests","Moegliche Truhenfundorte","Possible chest locations")
    checkbox("exploreFishing","Angelstellen","Fishing locations")
    checkbox("exploreAchievements","Erfolge","Achievements")
    options[#options+1]={type="slider",name=tr("Weltkarte - Symbolgroesse","World map icon size"),min=16,max=50,step=1,getFunc=function()return sv.exploreSize or 30 end,setFunc=function(v)rememberExplore("exploreSize",v) end,default=30,warning=tr("Nach /reloadui wirksam.","Takes effect after /reloadui.")}
    LAM:RegisterOptionControls(NAME.."Settings",options)
end
local function initialize()
    if ui then return end
    ui={};ui.win=WM:CreateTopLevelWindow(NAME.."Window")
    ui.win:SetDrawTier(DT_MEDIUM);ui.win:SetMouseEnabled(false);ui.win:SetHidden(true)
    ui.ring=panel(ui.win,unpack(GOLD))
    ui.view=WM:CreateControl(nil,ui.win,CT_CONTROL);ui.view:SetMouseEnabled(true)
    ui.view:SetHandler("OnMouseWheel",function(_,delta) if delta==0 then return end;if IsShiftKeyDown and IsShiftKeyDown() then sv.pinScale=clamp((tonumber(sv.pinScale) or 135)+(delta>0 and 15 or -15),75,300);update() else zoom(delta) end end)
    ui.bg=panel(ui.view,.045,.05,.065,1);ui.bg:SetEdgeColor(.045,.05,.065,1)
    ui.waypoint=texture(ui.view,"EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination_white.dds",DL_OVERLAY,3)
    ui.waypoint:SetColor(.3,.75,1,1)
    ui.player=texture(ui.view,"EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds",DL_OVERLAY,4)
    ui.north=label(ui.win,"N",GOLD);ui.north:SetDrawLayer(DL_OVERLAY);ui.north:SetDrawLevel(6)
    ui.footer=WM:CreateControl(nil,ui.win,CT_CONTROL);ui.footer:SetMouseEnabled(false)
    ui.zone=label(ui.footer,"",GOLD,"ZoFontGameSmall")
    ui.clock=label(ui.footer,"",{.43,.78,1,1},"ZoFontGameBold")
    ui.played=label(ui.footer,"",{1,.88,.57,1},"ZoFontGameBold")
    ui.buttons={
        button(ui.win,"-",function() resize(-20) end),
        button(ui.win,"+",function() resize(20) end),
        button(ui.win,"",function() sv.language=tr("en","de");layout();update() end),
        button(ui.win,"",function() end)
    }
    ui.buttons[4]:SetHandler("OnMouseDown",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then startDrag() end end)
    ui.buttons[4]:SetHandler("OnMouseUp",stopDrag)
    EM:RegisterForEvent(NAME,EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    ui.ring:SetHandler("OnRectChanged",clip);ui.view:SetHandler("OnRectChanged",clip)
    layout()
    setupExploration()
    initExploreSettings()
    EM:RegisterForUpdate(NAME,125,update)
    update()
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~=NAME then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    sv=ZO_SavedVars:NewAccountWide("HavocMinimapSavedVars",1,nil,defaults)
    loadExplorePrefs()
    if type(sv.played)~="table" then sv.played={} end
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function() map.id=nil;map.nextMap=0;map.nextClock=0;map.startupStage=1;map.startupRefresh=GetFrameTimeMilliseconds()+900;initialize() end)
    SLASH_COMMANDS["/havocmap"]=function(arg)
        if not ui then return end
        arg=(arg or ""):lower()
        if arg=="de" or arg=="en" or arg=="auto" then sv.language=arg;layout()
        elseif arg=="settings" and explorePanel then local LAM=LibAddonMenu2;if LAM then LAM:OpenToPanel(explorePanel) end
        elseif arg=="reset" then sv.x=-1;sv.y=45;sv.zoom=3;sv.size=300;sv.pinScale=135;layout()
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
        elseif arg:match("^zoom%s+[%d%.]+$") then sv.zoom=clamp(tonumber(arg:match("[%d%.]+")) or 3,1,18);map.lastX=nil
        else
            sv.visible=true
            SCENE_MANAGER:SetInUIMode(true)
            say("Mausrad: Zoom; Umschalt+Mausrad: Symbolgroesse; +/- Größe; Ziehen: Position; DE/EN: Sprache.",
                "Wheel over map: zoom; Shift+wheel: icon size; +/- size; Move: position; EN/DE: language.")
        end
        update()
    end
end)
