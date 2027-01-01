-- Coordinate adapter for keyboard world-map background clicks only.
-- Uses the same painted mask as the hover, then delegates a verified
-- native coordinate to ESO's own mouse handler. No map pin, travel,
-- mouse drag, modifier ping, zoom-out or auto-navigation changes.
local A=CZMapStyles2
local H=A.hover
local D=A.hoverGeometry
local N={cache={}}
A.navigation=N

local rawInfo=GetMapMouseoverInfo
local rawWould=WouldProcessMapClick
local rawBlob=GetMapBlobNameInfo
local rawCount=GetNumMapBlobs

local function active()
    local kind=A.mapKind()
    if not kind or not A.saved or not A.isCustomStyle(kind) then return nil end
    if kind=="tamriel" and not A.skinActive or kind=="aurbis" and not A.aurbisActive then return nil end
    if WORLD_MAP_MANAGER:IsAutoNavigating() then return nil end
    if IsInGamepadPreferredMode and IsInGamepadPreferredMode() then return nil end
    return kind
end

-- The first and last tiles define the actual displayed ink sheet.
local function bounds(kind)
    local parent=ZO_WorldMapContainer
    local first,last
    if kind=="tamriel" and A.skinTiles then first,last=A.skinTiles[0],A.skinTiles[15]
    elseif kind=="aurbis" then first,last=A.aurbis.inkTexture,A.aurbis.inkTexture end
    if not parent or not first or not last then return end
    local pw,ph=parent:GetWidth(),parent:GetHeight()
    if pw<=1 or ph<=1 then return end
    local l,t=first:GetLeft()-parent:GetLeft(),first:GetTop()-parent:GetTop()
    local w,h=last:GetLeft()+last:GetWidth()-first:GetLeft(),last:GetTop()+last:GetHeight()-first:GetTop()
    if w<=1 or h<=1 then return end
    return l/pw,t/ph,w/pw,h/ph
end
function N.artCoordinates(kind,x,y)
    local l,t,w,h=bounds(kind)
    if not l or type(x)~="number" or type(y)~="number" then return end
    return (x-l)/w,(y-t)/h
end
local function nativeCoordinates(kind,x,y)
    local l,t,w,h=bounds(kind)
    if not l then return end
    return l+x*w,t+y*h
end
local function session(kind)
    local id=GetCurrentMapId()
    local c=N.cache[kind]
    if not c or c.id~=id then
        c={id=id,points={},misses={},scan=0,blobs={}}
        N.cache[kind]=c
        if rawCount and rawBlob then
            for i=1,rawCount() do
                local name,x,y=rawBlob(i)
                if type(x)=="number" and type(y)=="number" then
                    c.blobs[#c.blobs+1]={x,y,name}
                end
            end
        end
    end
    return c
end
-- Resolve the actual click result rather than guessing from a filename.
-- WouldProcessMapClick returns the destination MAP LIST INDEX, not zone ID.
local function byIndex(kind,index)
    if type(index)~="number" or index<=0 or not GetMapInfoByIndex then return end
    local name=GetMapInfoByIndex(index)
    local id=GetMapIdByIndex and GetMapIdByIndex(index) or nil
    local key=H.nativeKey(kind,name,"",0,0,0,0,id,index)
    if key and D[kind][key] then return key,name,id end
end
local function nativeAt(kind,x,y)
    if type(x)~="number" or type(y)~="number" or x<0 or x>1 or y<0 or y>1 then return nil end
    local yes,index=rawWould(x,y)
    if not yes then return nil end
    local name,file,w,h,bx,by,id=rawInfo(x,y)
    local key,nativeName,nativeId=byIndex(kind,index)
    if key then return {x=x,y=y,name=nativeName or name,id=nativeId or id,index=index,key=key} end
    key=H.nativeKey(kind,name,file,w,h,bx,by,id,index)
    if key and D[kind][key] then return {x=x,y=y,name=name,id=id,index=index,key=key} end
end
local function keyAt(kind,x,y)
    local p=nativeAt(kind,x,y)
    if p then return p.key,p.name,p.id end
end
local function validate(kind,x,y,key)
    local p=nativeAt(kind,x,y)
    if p and p.key==key then return p end
end
local function remember(c,p)
    if p then c.points[p.key]=p;c.misses[p.key]=nil end
    return p
end
local function mapListPoint(kind,key)
    if not GetMapIndexByZoneId or not SetMapToMapListIndex then return end
    for zoneId,zkey in pairs(H.zoneKeys) do
        if zkey==key then
            local index=GetMapIndexByZoneId(zoneId)
            local actual,name,id=byIndex(kind,index)
            if actual==key and type(index)=="number" and index>0 then
                return {key=key,name=name,id=id,index=index,direct=true}
            end
        end
    end
    -- Special islands may be absent from Locations. Do not invent an
    -- index for them; their native-coordinate probes handle click-only maps.
end
local function findPoint(kind,key)
    local c=session(kind)
    if c.points[key] then return c.points[key] end
    if c.misses[key] then return nil end
    -- Game-provided blob name centres are the most useful candidates.
    for _,b in ipairs(c.blobs) do
        if H.nativeKey(kind,b[3],"",0,0,0,0,0)==key then
            local p=validate(kind,b[1],b[2],key)
            if p then return remember(c,p) end
        end
    end
    -- Historical region probes are merely search hints, not hardcoded map IDs.
    for _,b in ipairs((D.nativeSeeds[kind] or {})[key] or {}) do
        local p=validate(kind,b[1],b[2],key)
        if p then return remember(c,p) end
    end
    -- Some small blobs don't have a label near their clickable interior.
    -- Probe around matching labels before falling back to the async grid.
    for _,b in ipairs(c.blobs) do
        if H.nativeKey(kind,b[3],"",0,0,0,0,0)==key then
            for _,r in ipairs({.005,.012,.025,.04}) do
                for i=0,7 do
                    local p=validate(kind,b[1]+math.cos(i*math.pi/4)*r,b[2]+math.sin(i*math.pi/4)*r,key)
                    if p then return remember(c,p) end
                end
            end
        end
    end
    -- Tiny quest/starter islands may have no blob name or Locations row.
    -- Search their actual native-coordinate neighborhood at sub-island
    -- resolution; every candidate still has to pass the native click test.
    local islandSearch={
        bleakrock={.668,.242,.705,.280},
        betnikh={.063,.415,.105,.455},
        strosmkai={.145,.512,.187,.572},
        stirk={.259,.550,.308,.604},
        norgtzel={.775,.790,.866,.868},
        grayhome={.232,.108,.267,.149},
        balfoyen={.785,.417,.837,.477},
    }
    local box=kind=="tamriel" and islandSearch[key]
    if box then
        for y=box[2],box[4],.004 do
            for x=box[1],box[3],.004 do
                local p=validate(kind,x,y,key)
                if p then return remember(c,p) end
            end
        end
    end
    -- Last resort for a genuine, public map-list entry when its tiny
    -- native region cannot be sampled. SetMapToMapListIndex is the same
    -- native map selection used by the Locations panel, not teleporting.
    local p=mapListPoint(kind,key)
    if p then return remember(c,p) end
    c.misses[key]=true
end
-- Bounded fallback scan runs while the ink sheet is visible, only until
-- each map has been checked once. Each successful point is native-verified.
function N.scan(kind)
    if not rawWould or active()~=kind then return end
    local c=session(kind)
    for j=1,64 do
        if c.scan>=2304 then return end
        local i=c.scan;c.scan=i+1
        local x,y=(i%48+.5)/48,(math.floor(i/48)+.5)/48
        local p=nativeAt(kind,x,y)
        if p and (not c.points[p.key] or c.points[p.key].direct) then remember(c,p) end
    end
end
function N.resolve(kind,x,y,nx,ny)
    local key=H.artAt(kind,x,y)
    if not key or not D[kind][key] then return nil,"paper" end
    local c=session(kind)
    -- The native coordinate already agrees: keep native navigation exactly.
    local p
    if not c.points[key] then p=remember(c,validate(kind,nx,ny,key)) end
    p=p or findPoint(kind,key)
    -- The painted Imperial City is part of Cyrodiil if the current
    -- continental native map only exposes Cyrodiil as a destination.
    if not p and kind=="tamriel" and key=="imperialcity" then
        key="cyrodiil";p=findPoint(kind,key)
    end
    if not p then return nil,"not_clickable" end
    return key,"painted_native",p
end
function N.pick(kind,nx,ny)
    local x,y=N.artCoordinates(kind,nx,ny)
    if not x then return end
    return N.resolve(kind,x,y,nx,ny)
end

-- Limit replacement of native API functions to the synchronous native UI
-- call using them. Restore even if another addon's handler raises an error.
-- This keeps other addons' direct API reads and native auto-navigation
-- on the actual unmodified coordinates.
local function pack(...)return {n=select("#",...),...}end
local unpackValues=unpack or table.unpack
local function withOverrides(fn,replacements,...)
    local old={}
    for k,v in pairs(replacements)do old[k]=_G[k];_G[k]=v end
    local results=pack(pcall(fn,...))
    for k,v in pairs(old)do _G[k]=v end
    if not results[1] then error(results[2],0) end
    return unpackValues(results,2,results.n)
end
local function clearInfo()return "","",0,0,0,0,0 end
local function getInfo(nx,ny)
    local kind=active()
    if not kind then return rawInfo(nx,ny) end
    local _,_,p=N.pick(kind,nx,ny)
    if not p then return clearInfo() end
    local name,id=p.name,p.id
    if (not name or name=="") and type(id)=="number" and id>0 then name=GetMapNameById(id) end
    -- Native header and mouseover map ID come from the verified destination.
    -- Only the ink overlay renders the painted shape.
    return name or "","",0,0,0,0,id
end
local function getBlob(i)
    local name,x,y,w,scale=rawBlob(i)
    local kind=active()
    if not kind then return name,x,y,w,scale end
    local key=H.nativeKey(kind,name,"",0,0,0,0,0)
    if not key and type(x)=="number" and type(y)=="number" then key=keyAt(kind,x,y) end
    local points=key and D.labelPoints[kind][key]
    if not points then return name,x,y,w,scale end
    local ax,ay=N.artCoordinates(kind,x,y)
    if ax and H.artAt(kind,ax,ay)==key then return name,x,y,w,scale end
    local p=points[1]
    local nx,ny=nativeCoordinates(kind,p[1],p[2])
    return name,nx or x,ny or y,w,scale
end
local function would(nx,ny)
    local kind=active()
    if not kind then return rawWould(nx,ny) end
    local _,_,p=N.pick(kind,nx,ny)
    if not p then return false end
    if p.direct then return true,p.index end
    return rawWould(p.x,p.y)
end
function N.install()
    if N.installed or not rawInfo or not rawWould or not ProcessMapClick
       or not ZO_WorldMap_MouseDown or not ZO_WorldMap_MouseUp
       or not WORLD_MAP_MANAGER.UpdateBlobs then return false end
    local down,up,process=ZO_WorldMap_MouseDown,ZO_WorldMap_MouseUp,ProcessMapClick
    local blobs=WORLD_MAP_MANAGER.UpdateBlobs
    local function click(nx,ny)
        local kind=active()
        if not kind then return process(nx,ny) end
        local _,_,p=N.pick(kind,nx,ny)
        if not p then return nil end
        -- Keep the actual native point when it already resolves to the same region.
        local direct=validate(kind,nx,ny,p.key)
        if direct then return process(nx,ny) end
        -- Always revalidate at the actual click; no cached stale native target.
        if p.direct then
            local actual=byIndex(kind,p.index)
            if actual==p.key then return SetMapToMapListIndex(p.index) end
            session(kind).points[p.key]=nil;session(kind).misses[p.key]=nil
            return nil
        end
        if not validate(kind,p.x,p.y,p.key) then
            session(kind).points[p.key]=nil;session(kind).misses[p.key]=nil
            return nil
        end
        return process(p.x,p.y)
    end
    ZO_WorldMap_MouseDown=function(button,ctrl,alt,shift,...)
        if button~=MOUSE_BUTTON_INDEX_LEFT or ctrl or alt or shift or not active() then return down(button,ctrl,alt,shift,...) end
        return withOverrides(down,{WouldProcessMapClick=would},button,ctrl,alt,shift,...)
    end
    ZO_WorldMap_MouseUp=function(control,button,inside,...)
        if control~=ZO_WorldMapContainer or button~=MOUSE_BUTTON_INDEX_LEFT or not active() then return up(control,button,inside,...) end
        return withOverrides(up,{WouldProcessMapClick=would,ProcessMapClick=click},control,button,inside,...)
    end
    WORLD_MAP_MANAGER.UpdateBlobs=function(self,...)
        local kind=active()
        if N.lastKind~=kind then self.blobNamesDirty=true;N.lastKind=kind end
        if not kind then return blobs(self,...) end
        local replacements={GetMapMouseoverInfo=getInfo}
        if rawBlob then replacements.GetMapBlobNameInfo=getBlob end
        return withOverrides(blobs,replacements,self,...)
    end
    N.installed=true
    return true
end
function N.probe()
    local kind=active()
    if not kind then return "custom map inactive" end
    local x,y=NormalizeMousePositionToControl(ZO_WorldMapContainer)
    if type(x)~="number" or type(y)~="number" or x<0 or x>1 or y<0 or y>1 then return "cursor outside map" end
    local ax,ay=N.artCoordinates(kind,x,y)
    local art=H.artAt(kind,ax,ay)
    local actual=keyAt(kind,x,y)
    local key,why,p=N.pick(kind,x,y)
    return string.format("%s x=%.4f y=%.4f art=%s native=%s target=%s id=%s %s",kind,x,y,tostring(art),tostring(actual),tostring(key),tostring(p and p.id),tostring(why))
end
function N.reset()
    -- Keep validated points for this UI session; reset native label anchors
    -- as soon as the player changes mode or leaves the ink sheet.
    if WORLD_MAP_MANAGER then WORLD_MAP_MANAGER.blobNamesDirty=true end
end
