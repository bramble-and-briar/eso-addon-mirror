local X=XBN
X.pinTypes={}; X.mapCache={}; X.sourcesCache={}
function X.HudShowing()
    if not SCENE_MANAGER then return false end
    if type(IsPlayerActivated)=="function" then local ok,v=pcall(IsPlayerActivated);if ok and v==false then return false end end
    local function read(fn,...)
        if type(fn)~="function"then return nil end
        local ok,v=pcall(fn,...);if ok then return v end
    end
    local sm=SCENE_MANAGER
    if read(sm.IsShowing,sm,"hud")==true or read(sm.IsShowing,sm,"hudui")==true then return true end
    -- On scene transitions the scene manager can report false while the
    -- current gameplay scene already has the correct identity.
    local scene=read(sm.GetCurrentScene,sm);local name=scene and read(scene.GetName,scene)
    if name~="hud" and name~="hudui" then return false end
    local state=scene and read(scene.GetState,scene)
    if state=="hiding" or state=="hidden" then return false end
    return true
end
function X.Position()
    if not GetCurrentMapId or not GetMapPlayerPosition then return nil end
    if DoesCurrentMapMatchMapForPlayerLocation and not DoesCurrentMapMatchMapForPlayerLocation() then
        if not X.HudShowing() then return nil end
        if SetMapToPlayerLocation then
            local result=SetMapToPlayerLocation()
            if SET_MAP_RESULT_MAP_CHANGED and result==SET_MAP_RESULT_MAP_CHANGED and CALLBACK_MANAGER then
                CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
            end
        end
        if not DoesCurrentMapMatchMapForPlayerLocation() then return nil end
    end
    local x,y,heading,shown,symbolic=GetMapPlayerPosition("player")
    if not X.ValidPosition(x,y) or shown==false or symbolic==true or (x==0 and y==0) then return nil end
    return GetCurrentMapId(),x,y,heading or 0
end
function X.Record(name,category,itemId,quantity,link)
    name=X.Clean(name)
    if name=="" or not X.icons[category] then return false end
    local map,x,y=X.Position()
    if not map then X.Say("Keine gültige Spielerposition."); return false end
    local all=X.db.discoveries
    local stamp=GetTimeStamp and GetTimeStamp() or 0
    X.discoveryRevision=(X.discoveryRevision or 0)+1
    local points=all[map] or {};all[map]=points
    for _,p in ipairs(points) do
        local sameId=(p.itemId or 0)==(itemId or 0)
        if sameId and X.Normalize(p.name)==X.Normalize(name) and p.category==category and X.Distance2(p.x,p.y,x,y)<.00000225 then
            p.count=(p.count or 1)+1
            if quantity and quantity>0 then p.quantity=(p.quantity or 0)+quantity end
            if link then p.link=link end
            p.last=stamp; X.Changed();return true
        end
    end
    local total=0 for _,list in pairs(all) do total=total+#list end
    if total>=X.db.maxPoints then return false end
    points[#points+1]={name=name,category=category,x=x,y=y,itemId=itemId or 0,source=itemId and itemId>0 and "Beobachteter Loot, kein garantierter Spawn" or "Eigene Aufzeichnung",count=1,quantity=quantity,link=link,last=stamp}
    X.Changed();return true
end
function X.Loot(event,receivedBy,name,quantity,soundCategory,lootType,self,isPickpocket,questIcon,itemId,isStolen)
    if not self or isPickpocket or isStolen or type(itemId)~="number" or itemId<=0 then return end
    if type(name)~="string" or name=="" then return end
    -- Loot observations are not proof of a fixed material node.
    local category="Loot";local itemLink
    if name:find("|H",1,true) and GetItemLinkName then
        itemLink=name;name=X.LinkName(itemLink)
    elseif X.inventoryById and X.inventoryById[itemId] then
        -- A link from an earlier scan identifies the same base item, not an exact new variant.
        itemLink=X.inventoryById[itemId]
    end
    if itemLink and X.MaterialKind and X.MaterialKind(itemLink)~="Unbekannt"then category="Material"end
    if X.TrackSessionLoot then X.TrackSessionLoot(name,category,quantity or 1,itemLink)end
    if X.PushLoot then X.PushLoot(name,category,quantity or 1,itemLink) end
    if X.db.recordLoot then X.Record(name,category,itemId,quantity,itemLink)end
end
local function gatherStrings(value,out,depth)
    depth=depth or 0; if depth>3 then return end
    if type(value)=="string" and X.Trim(value)~="" then out[#out+1]=value
    elseif type(value)=="table" then for _,v in pairs(value) do gatherStrings(v,out,depth+1) end end
end
local function gatherIds(value,out)
    if type(value)=="table" then for k,v in pairs(value) do
        if type(v)=="number" and v>0 then out[v]=true
        elseif v==true and type(k)=="number" and k>0 then out[k]=true end
    end end
end
function X.SetSources(id)
    if X.sourcesCache[id] then return X.sourcesCache[id] end
    local src={zones={},names={},ways={}}
    if LibSets then
        gatherIds(X.Try("LibSets Gebiete",LibSets.GetZoneIds,id),src.zones)
        gatherIds(X.Try("LibSets Reiseziele",LibSets.GetWayshrineIds,id),src.ways)
        local a,b,c=X.Try("LibSets Fundorte",LibSets.GetDropLocationNamesBySetId,id,GetCVar and GetCVar("language.2") or "de")
        gatherStrings(a,src.names);gatherStrings(b,src.names);gatherStrings(c,src.names)
    end
    if GetItemSetCollectionCategoryId and GetItemSetCollectionCategoryName then
        local cat=GetItemSetCollectionCategoryId(id)
        if cat and cat>0 then
            local name=GetItemSetCollectionCategoryName(cat)
            if name and name~="" then src.names[#src.names+1]=X.Clean(name) end
        end
    end
    X.sourcesCache[id]=src; return src
end
function X.ActiveSets()
    local t={}
    for slot,g in pairs(X.Build().slots) do
        if g.id and g.id>0 and (not X.db.trackedOnly or not X.MatchesSlot(slot,g)) then t[g.id]=true end
    end
    if X.db.search~="" then for _,s in ipairs(X.SearchSets(X.db.search,30)) do t[s.id]=true end end
    return t
end
function X.PinTexture(category)
    local filename=X.icons[category] or "loot.dds"
    return X.art..(X.db.pinStyle=="3D" and "pin_" or "")..filename
end
function X.PointFilter()
    local f={names={},ids={},all=not X.db.trackedOnly or X.db.showAllLoot,query=X.Normalize(X.db.search)}
    if f.all then return f end
    for _,g in pairs(X.Build().materials) do if X.MaterialMissing(g)>0 then f.names[X.Normalize(g.name)]=true end end
    for slot,g in pairs(X.Build().slots) do
        if not X.MatchesSlot(slot,g) then f.names[X.Normalize(X.GoalName(g))]=true end
    end
    return f
end
function X.MatchPoint(p,f)
    if not X.db.filters[p.category] then return false end
    if p.category=="Material" and X.db.materialFilter~="Alle" and X.MaterialKind and X.MaterialKind(p.link)~=X.db.materialFilter then return false end
    if X.db.showFavorites and p.favorite then return true end
    f=f or X.PointFilter()
    if f.all then return true end
    if X.db.pinShowSelection and X.db.lexiconSelected and X.LexiconKey and X.LexiconKey(p)==X.db.lexiconSelected then return true end
    local n=X.Normalize(p.name)
    if f.query~="" and n:find(f.query,1,true) then return true end
    return f.names[n]==true
end
local function nameMatch(a,b)
    a=X.Normalize(a);b=X.Normalize(b)
    if a=="" or b=="" then return false end
    if a==b then return true end
    -- Only exact localized labels count as direct matches; zone hints are separate.
    return false
end
function X.GetPoints(map)
    if not X.db.pins or not map then return {} end
    if X.mapCache[map] then return X.mapCache[map] end
    local list,seen={},{}
    local function add(p)
        if not X.ValidPosition(p.x,p.y) or not X.db.filters[p.category] then return end
        local key=p.category..":"..math.floor(p.x*10000)..":"..math.floor(p.y*10000)..":"..p.name
        if seen[key] then return end;seen[key]=true;list[#list+1]=p
    end
    local filter=X.PointFilter()
    for _,p in ipairs(X.db.discoveries[map] or {}) do if X.MatchPoint(p,filter) then add(p) end end
    if GetCurrentMapId and GetCurrentMapId()==map and GetCurrentMapZoneIndex then
        local zi=GetCurrentMapZoneIndex()
        local zoneId=zi and GetZoneId and GetZoneId(zi)
        local zoneName=zi and GetZoneNameByIndex and GetZoneNameByIndex(zi) or ""
        local mapName=GetMapName and GetMapName() or ""
        local sets=X.ActiveSets()
        local sources={}
        for id in pairs(sets) do
            local src=X.SetSources(id)
            local inZone=zoneId and src.zones[zoneId]
            for _,name in ipairs(src.names) do
                if X.Normalize(name)==X.Normalize(zoneName) or X.Normalize(name)==X.Normalize(mapName) then inZone=true end
            end
            sources[#sources+1]={id=id,name=X.SetName(id),src=src,inZone=inZone}
        end
        -- POI names and positions come from the game, only named matches are marked as sources.
        if zi and zi>0 and GetNumPOIs and GetPOIMapInfo and GetPOIInfo then
            for i=1,GetNumPOIs(zi) do
                local x,y,_,icon,shown=GetPOIMapInfo(zi,i)
                if shown and X.ValidPosition(x,y) then
                    local name=X.Clean(GetPOIInfo(zi,i))
                    local poiType=GetPOIType and GetPOIType(zi,i)
                    local isCraft=type(icon)=="string" and icon:lower():find("craft",1,true)
                    local isDungeon=poiType==POI_TYPE_GROUP_DUNGEON or poiType==POI_TYPE_PUBLIC_DUNGEON
                    for _,s in ipairs(sources) do
                        local match=false for _,n in ipairs(s.src.names) do if nameMatch(name,n) then match=true;break end end
                        if match and name~="" then
                            add({x=x,y=y,name=name.." · "..s.name,category=isCraft and "Station" or isDungeon and "Dungeon" or "Ausrüstung",source="Namensabgleich: ESO/LibSets"})
                        end
                    end
                    -- General station/dungeon POIs only when the user explicitly enables unfiltered display.
                    if not X.db.trackedOnly and (isCraft or isDungeon) then
                        add({x=x,y=y,name=name,category=isCraft and "Station" or "Dungeon",source="ESO Kartenort"})
                    end
                    if X.db.search~="" and X.Contains(name,X.db.search) then
                        add({x=x,y=y,name=name,category=isCraft and "Station" or isDungeon and "Dungeon" or "Ausrüstung",source="ESO Ortsnamensuche"})
                    end
                end
            end
        end
        if GetNumFastTravelNodes and GetFastTravelNodeInfo and #sources>0 then
            local zoneCandidates={}
            for i=1,GetNumFastTravelNodes() do
                local _,name,x,y,_,_,poiType,shown=GetFastTravelNodeInfo(i)
                if shown and X.ValidPosition(x,y) and name and name~="" then
                    for _,s in ipairs(sources) do
                        local match=false
                        for _,n in ipairs(s.src.names) do if nameMatch(name,n) then match=true;break end end
                        if match then
                            add({x=x,y=y,name=X.Clean(name).." · "..s.name,
                                category=poiType==POI_TYPE_GROUP_DUNGEON and "Dungeon" or "Reiseziel",source="ESO/LibSets Ortsname, Reisehinweis"})
                        elseif s.src.ways[i] then
                            add({x=x,y=y,name=X.Clean(name).." · "..s.name,category="Reiseziel",source="LibSets: nahe Reiseoption, kein exakter Drop"})
                        elseif s.inZone and poiType==POI_TYPE_WAYSHRINE and not zoneCandidates[s.id] then
                            zoneCandidates[s.id]={x=x,y=y,name=X.Clean(name).." · Gebiet für "..s.name,category="Reiseziel",source="Set-Gebiet; kein exakter Drop"}
                        end
                    end
                end
            end
            for _,p in pairs(zoneCandidates) do add(p) end
        end
    end
    X.mapCache[map]=list;return list
end
function X.SourceText()
    local lines={}
    for id in pairs(X.ActiveSets()) do
        local src=X.SetSources(id); local names={}
        for _,n in ipairs(src.names) do if #names<7 then names[#names+1]=n end end
        for zid in pairs(src.zones) do
            local n=GetZoneNameById and GetZoneNameById(zid)
            if n and n~="" and #names<12 then names[#names+1]=X.Clean(n) end
        end
        lines[#lines+1]=X.SetName(id)..": "..(#names>0 and table.concat(names,", ") or "Keine Ortsdaten")
    end
    if #lines==0 then return "Kein fehlendes Set ausgewählt." end
    return table.concat(lines,"\n")
end
function X.Invalidate()
    X.mapCache={}; X.pinDirty=true
end
function X.RegisterPins()
    if not ZO_WorldMap_AddCustomPin then X.Report("Karten-Pins","API nicht verfügbar");return end
    for i,category in ipairs(X.categories) do
        local kind=category
        local name="XBN_MapPin"..i
        X.pinTypes[#X.pinTypes+1]=name
        local tooltip=nil
        if InformationTooltip then
            tooltip={tooltip=InformationTooltip,creator=function(pin)
                local _,p=pin:GetPinTypeAndTag()
                if type(p)=="table" then
                    InformationTooltip:AddLine(p.name)
                    InformationTooltip:AddLine(p.source or kind)
                    if p.count then InformationTooltip:AddLine("Beobachtungen: "..p.count..(p.quantity and (" · Menge: "..p.quantity) or "")) end
                end
            end}
        end
        ZO_WorldMap_AddCustomPin(name,function(manager)
            local pinType=_G[name]; if not pinType or not GetCurrentMapId or X.db.uiMode=="ESO" or not X.db.hud then return end
            for _,p in ipairs(X.GetPoints(GetCurrentMapId())) do
                if p.category==kind then manager:CreatePin(pinType,p,p.x,p.y) end
            end
        end,nil,{level=72+i,texture=X.PinTexture(kind),size=34,minSize=24},tooltip)
        if _G[name] and ZO_WorldMap_SetCustomPinEnabled then ZO_WorldMap_SetCustomPinEnabled(_G[name],true) end
    end
    -- Additional, map-specific focus marker for the manually selected tour waypoint.
    local focusKind="XBN_FarmFocus"
    X.pinTypes[#X.pinTypes+1]=focusKind
    ZO_WorldMap_AddCustomPin(focusKind,function(manager)
        local map=GetCurrentMapId and GetCurrentMapId()
        local p=map and X.db.uiMode~="ESO" and X.db.hud and X.db.pins and X.FarmTarget and X.FarmTarget(map)
        if p and _G[focusKind] then manager:CreatePin(_G[focusKind],p,p.x,p.y) end
    end,nil,{level=91,texture=X.art.."pin_focus.dds",size=46,minSize=30},nil)
    if _G[focusKind] and ZO_WorldMap_SetCustomPinEnabled then ZO_WorldMap_SetCustomPinEnabled(_G[focusKind],true) end
    X.pinDirty=true
end
function X.RefreshPins()
    if not X.pinDirty then return end
    X.pinDirty=false
    if ZO_WorldMap_RefreshCustomPinsOfType then
        for _,name in ipairs(X.pinTypes) do if _G[name] then ZO_WorldMap_RefreshCustomPinsOfType(_G[name]) end end
    end
end
function X.CurrentRoute()
    local map,x,y=X.Position()
    if not map then return {},nil end
    return X.NearRoute(X.GetPoints(map),x,y,12),map
end
function X.NavigateNearest()
    local route,map=X.CurrentRoute(); local p=route[1]
    if not p then X.Say("Keine passende Markierung auf dieser Karte."); return false end
    if GetCurrentMapId()~=map or not PingMap or not MAP_PIN_TYPE_PLAYER_WAYPOINT or not MAP_TYPE_LOCATION_CENTERED then
        X.Say("Wegpunkt-API nicht verfügbar. Ziel: "..p.name);return false
    end
    PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT,MAP_TYPE_LOCATION_CENTERED,p.x,p.y)
    X.Say("Wegpunkt: "..p.name);return true
end
