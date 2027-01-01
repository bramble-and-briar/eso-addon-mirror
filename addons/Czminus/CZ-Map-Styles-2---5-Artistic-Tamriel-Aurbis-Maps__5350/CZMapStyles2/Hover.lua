-- Original painted-region highlights share their geometry with the
-- keyboard map-background coordinate adapter. Native pins are unchanged.
local A=CZMapStyles2
local D=A.hoverGeometry
local H={running=false}
A.hover=H
local UPDATE=A.name.."InkHover"

local byCode,byKey,aliases,localAliases={},{},{},{}
-- Stable zone identifiers, never map-list indexes. In the running
-- client the actual map index is resolved using native map metadata.
-- The exact zone ID wins over a generic/translated texture path.
local zoneKeys={
 [3]="glenumbra",[19]="stormhaven",[20]="rivenspire",[104]="alikr",[92]="bangkorai",
 [41]="stonefalls",[57]="deshaan",[117]="shadowfen",[101]="eastmarch",[103]="rift",
 [280]="bleakrock",[281]="balfoyen",[534]="strosmkai",[535]="betnikh",[537]="khenarthi",
 [381]="auridon",[383]="grahtwood",[108]="greenshade",[58]="malabaltor",[382]="reapersmarch",
 [888]="craglorn",[684]="wrothgar",[816]="hewsbane",[823]="goldcoast",[849]="vvardenfell",
 [1011]="summerset",[726]="murkmire",[1086]="northernelsweyr",[1133]="southernelsweyr",
 [1160]="westernskyrim",[1207]="reach",[1261]="blackwood",[1318]="highisle",[1383]="galen",
 [1414]="telvanni",[1443]="westweald",[1502]="solstice",
 [347]="coldharbour",[267]="eyevea",[980]="clockworkcity",[1282]="fargrave",[1286]="deadlands",
}
H.zoneKeys=zoneKeys
-- Exact client-localized zone name dictionary, populated lazily.
local clientNames
local function localNameKey(name)
    if type(name)~="string" or name=="" then return nil end
    if not clientNames then
        clientNames={}
        if GetZoneNameById then
            for id,key in pairs(zoneKeys)do
                local n=GetZoneNameById(id)
                if type(n)=="string" and n~="" then
                    clientNames[n]=key
                    if zo_strformat and SI_ZONE_NAME then clientNames[zo_strformat(SI_ZONE_NAME,n)]=key end
                end
            end
        end
    end
    return clientNames[name]
end
local function canon(s)
    if type(s)~="string" then return "" end
    return s:lower():gsub("[^a-z0-9]","")
end
for i,r in ipairs(D.regions) do
    byCode[D.codes:sub(i+1,i+1)]=r[1];byKey[r[1]]=r
    for _,q in ipairs(r[2])do
        local k=canon(q)
        if k~="" and k~="apocrypha" then aliases[#aliases+1]={k,r[1]}end
    end
    for _,q in ipairs(r[3])do localAliases[#localAliases+1]={q,r[1]}end
end
aliases[#aliases+1]={"betnihk","betnikh"};aliases[#aliases+1]={"arteum","artaeum"}
table.sort(aliases,function(a,b)return #a[1]>#b[1]end)
table.sort(localAliases,function(a,b)return #a[1]>#b[1]end)
local realmAlias={
    {"apocrypha",{"apocrypha","apocryphabase","hermaeusmora"},{"异典","异界","异典之地","阿波克利法"}},
    {"artaeum",{"artaeum","psijic"},{"阿尔泰姆","阿塔尤姆","阿泰乌姆","阿尔泰乌姆"}},
    {"coldharbour",{"coldharbour","coldharbor","hollowcity"},{"冷港","冷港之地"}},
    {"eyevea",{"eyevea","magesguild"},{"艾维亚","艾维娅","艾维雅"}},
    {"clockworkcity",{"clockworkcity","clockwork","sothasil"},{"发条城","机械城","钟表城"}},
    {"fargrave",{"fargrave","fargravecity"},{"远坟","法格雷夫","法格雷弗"}},
    {"deadlands",{"deadlands","mehrunesdagon"},{"死地","死亡之地","死域","死亡疆域"}},
    {"tamriel",{"tamriel"},{"泰姆瑞尔"}},
}
local function matchRealm(s)
    if type(s)~="string" or s=="" then return nil end
    local v=canon(s)
    for _,r in ipairs(realmAlias) do
        for _,name in ipairs(r[2])do if v==name or v:find(name,1,true) then return r[1]end end
        for _,name in ipairs(r[3])do if s:find(name,1,true) then return r[1]end end
    end
end
local function matchZone(s,path)
    if type(s)~="string" or s=="" then return nil end
    local v=canon(s)
    for _,q in ipairs(localAliases)do if s==q[1] then return q[2]end end
    for _,q in ipairs(aliases)do if v==q[1] then return q[2]end end
    if not v:find("blackreach",1,true) then
        for _,q in ipairs(aliases)do
            local k=q[1]
            if #k>=6 and (k~="rift" or not v:find("rivenspire",1,true)) and v:find(k,1,true) then return q[2]end
        end
    end
    for _,q in ipairs(localAliases)do if s:find(q[1],1,true) then return q[2]end end
    -- Exact native path components also recognize short zone aliases.
    if path then
        local p=s:lower():gsub("\\","/")
        if not p:find("blackreach",1,true) then
            for part in p:gmatch("[^/]+") do
                local segment=canon(part:gsub("_base.*$",""):gsub("_%d+%.dds$",""))
                for _,q in ipairs(aliases)do if segment==q[1] then return q[2] end end
            end
        end
    end
end
function H.artAt(kind,x,y)
    if type(x)~="number" or type(y)~="number" or x<0 or y<0 or x>1 or y>1 then return nil end
    local rows=kind=="aurbis" and D.aurbisRows or D.tamrielRows
    local n=D.gridSize or 256
    local ix,iy=math.min(n,math.floor(x*n)+1),math.min(n,math.floor(y*n)+1)
    local code=rows[iy]:sub(ix,ix)
    if kind=="aurbis" then
        local index=D.codes:find(code,1,true)
        return index and D.realmKeys[index-1] or nil
    end
    return byCode[code]
end
-- Native identity is resolved from the game's own localized target name
-- and map/tile metadata, not inferred from the art beneath the pointer.
function H.nativeKey(kind,name,file,w,h,bx,by,id,index)
    local mapName,tilePath,zoneIndex
    if type(index)=="number" and index>0 and GetMapInfoByIndex then
        local n,_,_,zi=GetMapInfoByIndex(index)
        mapName=n;zoneIndex=zi
    end
    if type(id)=="number" and id>0 then
        if kind=="aurbis" and id==27 then return "tamriel" end
        if not zoneIndex and GetMapInfoById then
            local n,_,_,zi=GetMapInfoById(id)
            mapName=mapName or n;zoneIndex=zi
        end
        mapName=mapName or GetMapNameById(id)
        tilePath=GetMapTileTextureForMapId(id,1)
    end
    if GetZoneId and type(zoneIndex)=="number" and zoneIndex>0 then
        local zid=GetZoneId(zoneIndex)
        local key=zoneKeys[zid]
        if key then
            if D[kind][key] then return key end
            return nil
        end
    end
    local confirmed=localNameKey(mapName) or localNameKey(name)
    if confirmed then return D[kind][confirmed] and confirmed or nil end
    if kind=="aurbis" then
        return matchRealm(mapName) or matchRealm(name) or matchRealm(tilePath) or matchRealm(file)
    end
    local total=canon((mapName or "")..(tilePath or "")..(name or "")..(file or ""))
    if total:find("blackreach",1,true) or total:find("unreleased",1,true) then return nil end
    -- Native destination name is stronger than a broad parent folder.
    return matchZone(mapName) or matchZone(name) or matchZone(tilePath,true) or matchZone(file,true)
end
local function restore()
    if H.native and H.nativeAlpha~=nil then
        if H.native:GetAlpha()==0 then H.native:SetAlpha(H.nativeAlpha) end
        H.nativeAlpha=nil
    end
end
local function suppress()
    if not H.native then return end
    if H.nativeAlpha==nil then H.nativeAlpha=H.native:GetAlpha() end
    if H.native:GetAlpha()~=0 then H.native:SetAlpha(0)end
end
local function eligible(kind)
    if not A.saved.hover or A.mapKind()~=kind or not A.isCustomStyle(kind) then return false end
    if kind=="tamriel" then return A.skinActive end
    if kind=="aurbis" then return A.aurbisActive end
    return false
end
-- Each tile overlay is a full texture bound to the exact displayed art tile.
-- Never calculate a cropped texture's dimensions from screen/UI coordinates:
-- the map may scale controls and anchor offsets in different coordinate spaces.
local function conceal(slot)
    slot.key=nil;slot.alpha=0
    for _,c in pairs(slot.controls) do c:SetAlpha(0);c:SetHidden(true) end
    slot.active={}
end
local function init()
    if H.root then return true end
    local parent=ZO_WorldMapContainer
    if not parent then return false end
    H.root=WINDOW_MANAGER:CreateControl(A.name.."HoverRoot",parent,CT_CONTROL)
    H.root:SetAnchorFill(parent);H.root:SetMouseEnabled(false);H.root:SetHidden(true)
    H.native=parent:GetNamedChild("MouseoverBlob")
    H.slots={}
    for i=1,2 do H.slots[i]={index=i,controls={},active={},alpha=0} end
    return true
end
local function artwork(kind,i)
    if kind=="tamriel" then return A.skinTiles and A.skinTiles[i] end
    return A.aurbis and A.aurbis.inkTexture
end
local function bind(kind)
    local first=artwork(kind,0)
    if not first then return false end
    if kind=="tamriel" and not artwork(kind,15) then return false end
    if H.boundKind~=kind or H.first~=first then
        for _,s in ipairs(H.slots) do conceal(s) end
        H.target=nil;H.boundKind=kind;H.first=first
    end
    local tier,layer,level=first:GetDrawTier(),first:GetDrawLayer(),first:GetDrawLevel()+(A.getStyle(kind)=="pixel" and 4 or 3)
    if H.tier~=tier or H.layer~=layer or H.level~=level then
        H.root:SetDrawTier(tier);H.root:SetDrawLayer(layer);H.root:SetDrawLevel(level)
        for _,s in ipairs(H.slots) do
            for _,c in pairs(s.controls) do c:SetDrawTier(tier);c:SetDrawLayer(layer);c:SetDrawLevel(level) end
        end
        H.tier,H.layer,H.level=tier,layer,level
    end
    return true
end
local function clear()
    H.target=nil
    if H.slots then for _,s in ipairs(H.slots)do conceal(s) end end
end
local function attachPiece(slot,kind,key,i)
    local tile=artwork(kind,i)
    if not tile then return false end
    local c=slot.controls[i]
    if not c then
        c=WINDOW_MANAGER:CreateControl(A.name.."HoverTexture"..slot.index.."Tile"..i,H.root,CT_TEXTURE)
        c:SetMouseEnabled(false);c:SetPixelRoundingEnabled(false)
        c:SetDrawTier(H.tier);c:SetDrawLayer(H.layer);c:SetDrawLevel(H.level)
        slot.controls[i]=c
    end
    c:SetHidden(true);c:SetAlpha(0)
    if c.czInkTile~=tile then
        c:ClearAnchors();c:SetAnchorFill(tile);c.czInkTile=tile
    end
    c:SetTexture(A.hoverArtPath(kind,key,i))
    slot.active[#slot.active+1]=c
    return true
end
local function poll(kind)
    if WORLD_MAP_MANAGER:IsAutoNavigating() or not ZO_WorldMap_IsMouseOverMap() then
        restore();clear();H.source="native_navigation";return
    end
    local nx,ny=NormalizeMousePositionToControl(ZO_WorldMapContainer)
    if type(nx)~="number" or type(ny)~="number" or nx<0 or ny<0 or nx>1 or ny>1 then
        restore();clear();H.source="off_map";return
    end
    local target,source
    if A.navigation and A.navigation.installed then
        target,source=A.navigation.pick(kind,nx,ny)
    else
        -- If keyboard hooks are unavailable, use native rendering; never
        -- show a custom contour that claims a different click destination.
        restore();clear();H.source="native_only";return
    end
    -- Never leave a previous region glowing over the new click target.
    -- The incoming contour still fades in smoothly.
    if H.target~=target then
        for _,slot in ipairs(H.slots) do
            if slot.key and slot.key~=target then
                conceal(slot)
            end
        end
    end
    H.source=source;H.target=target
    -- On painted or blank areas of the current ink sheet, the default
    -- underlying satellite-shaped blob is not shown. Restore it immediately
    -- when navigating automatically, leaving the map, or disabling ink.
    suppress()
    if not target then return end
    for _,s in ipairs(H.slots)do if s.key==target then return end end
    local slot=H.slots[1].alpha<=H.slots[2].alpha and H.slots[1] or H.slots[2]
    local pieces=A.currentHoverTiles()
    local region=pieces and pieces[kind] and pieces[kind][target]
    if not region then H.target=nil;return end
    conceal(slot)
    slot.key=target
    for _,i in ipairs(region) do
        if not attachPiece(slot,kind,target,i) then conceal(slot);H.target=nil;return end
    end
end
local function draw(s,dt)
    if not s.key then return end
    local goal=s.key==H.target and 1 or 0
    local alpha=s.alpha
    if alpha<goal then alpha=math.min(goal,alpha+dt*8)
    else alpha=math.max(goal,alpha-dt*8) end
    if alpha<=0 and goal==0 then conceal(s);return end
    if alpha~=s.alpha then
        for _,c in ipairs(s.active) do c:SetAlpha(alpha);c:SetHidden(alpha<=0) end
        s.alpha=alpha
    end
end
function H.stop()
    if H.running then EVENT_MANAGER:UnregisterForUpdate(UPDATE)end
    H.running=false;H.lastPoll=nil;H.lastTick=nil;restore();clear()
    if H.root then H.root:SetHidden(true)end
end
function H.refresh(kind)
    if not eligible(kind) or not init() or not bind(kind) then H.stop();return end
    if H.running and H.kind==kind then return end
    H.stop();H.running=true;H.kind=kind;H.root:SetHidden(false)
    local function tick()
        if not eligible(kind) or not bind(kind) then H.stop();return end
        local now=GetFrameTimeMilliseconds()
        if not H.lastPoll or now-H.lastPoll>=30 then H.lastPoll=now;poll(kind)end
        local dt=math.min(.08,math.max(0,(now-(H.lastTick or now-16))/1000));H.lastTick=now
        for _,s in ipairs(H.slots)do draw(s,dt)end
    end
    tick()
    if H.running then EVENT_MANAGER:RegisterForUpdate(UPDATE,16,tick)end
end
