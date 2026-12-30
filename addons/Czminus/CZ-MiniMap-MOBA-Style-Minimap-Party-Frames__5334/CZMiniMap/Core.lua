CZMiniMap={}
local A=CZMiniMap
local N="CZMiniMap"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local ART=N.."/Textures/"
local M,PAD,CARDH=320,10,91
local SIDE=M-2*PAD
local ZOOM_MIN,ZOOM_MAX=1,9
local PIN_MIN,PIN_MAX=80,280
local MAP_TIER=DT_LOW
A.defaults={enable=true,showMap=true,showTeam=true,showPOI=true,showQuest=true,showGroupPins=true,showWaypoint=true,showResource=true,showLevel=true,showZone=false,zoom=5,scale=100,x=4,y=4,portrait="art",shareUltimate=false,locked=true,avoidLoot=true,pinScale=180,showAddonPins=true,showQuestAreas=true,showDigAreas=true}
local classes={[1]="dragonknight",[2]="sorcerer",[3]="nightblade",[4]="warden",[5]="necromancer",[6]="templar",[117]="arcanist"}
local races={[1]="breton",[2]="redguard",[3]="orc",[4]="dunmer",[5]="nord",[6]="argonian",[7]="altmer",[8]="bosmer",[9]="khajiit",[10]="imperial"}
local function finite(n)return type(n)=="number" and n==n and n>-math.huge and n<math.huge end
local function clamp(v,lo,hi)return math.max(lo,math.min(hi,v))end
local function textok(v)return type(v)=="string" and v~=""end
local function posok(x,y)return finite(x) and finite(y) and x>=0 and x<=1 and y>=0 and y<=1 end
function A.tr(a,b)return A.zh and b or a end
local function place(c,p,x,y,w,h)
    w,h=math.max(.01,w),math.max(.01,h)
    local g=c.czGeometry
    if g and g[1]==p and g[2]==x and g[3]==y and g[4]==w and g[5]==h then return end
    c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)
    c.czGeometry={p,x,y,w,h}
end
local function backdrop(p,x,y,w,h,col,edge,level)
    local c=WM:CreateControl(nil,p,CT_BACKDROP);place(c,p,x,y,w,h)
    c:SetDrawTier(MAP_TIER);c:SetDrawLayer(DL_CONTROLS);c:SetDrawLevel(level or 1)
    c:SetCenterColor(unpack(col));c:SetEdgeColor(unpack(edge or {0,0,0,0}));c:SetEdgeTexture("",1,1,1,0)
    c:SetMouseEnabled(false);return c
end
local function texture(p,x,y,w,h,path,level)
    local c=WM:CreateControl(nil,p,CT_TEXTURE);place(c,p,x,y,w,h)
    c:SetDrawTier(MAP_TIER);c:SetDrawLayer(DL_CONTROLS);c:SetDrawLevel(level or 1)
    c:SetMouseEnabled(false);c:SetColor(1,1,1,1);if textok(path) then c:SetTexture(path)end;return c
end
local function label(p,x,y,w,h,font,level)
    local c=WM:CreateControl(nil,p,CT_LABEL);place(c,p,x,y,w,h)
    c:SetFont(font or "ZoFontGameSmall");c:SetHorizontalAlignment(TEXT_ALIGN_CENTER);c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetColor(.96,.91,.76,1);c:SetDrawTier(MAP_TIER);c:SetDrawLayer(DL_CONTROLS);c:SetDrawLevel(level or 10);c:SetMouseEnabled(false);return c
end
local function setTex(c,path)
    if c.czPath~=path then c.czPath=path;c:SetTexture(path or "") end
end
local function setText(c,v)
    if c.czText~=v then c.czText=v;c:SetText(v)end
end
local function solid(p,x,y,w,h,col,level)
    local c=backdrop(p,x,y,w,h,col,nil,level);c:SetEdgeColor(0,0,0,0);return c
end
local function makeButton(p,x,y,w,h,caption,cb)
    local c=backdrop(p,x,y,w,h,{.035,.090,.085,.96},{.66,.52,.28,1},16)
    local l=label(c,0,0,w,h,"ZoFontGameBold",17);setText(l,caption)
    c:SetMouseEnabled(true);c:SetHandler("OnMouseEnter",function()c:SetCenterColor(.12,.25,.21,1)end)
    c:SetHandler("OnMouseExit",function()c:SetCenterColor(.035,.090,.085,.96)end)
    c:SetHandler("OnMouseUp",function(_,button,upInside)if button==MOUSE_BUTTON_INDEX_LEFT and upInside~=false then cb()end end)
    return c
end
function A.changeZoom(delta)
    A.sv.zoom=clamp(A.sv.zoom+delta,ZOOM_MIN,ZOOM_MAX)
    A.dirty=true
end
local function getView(px,py,zoom)
    local width=1/clamp(zoom,ZOOM_MIN,ZOOM_MAX)
    return clamp(px-width/2,0,1-width),clamp(py-width/2,0,1-width),width
end
A.getView=getView
local function project(view,x,y)
    if not posok(x,y) then return nil end
    local vx=(x-view.x)/view.w;local vy=(y-view.y)/view.w
    if vx<-.00000001 or vx>1.00000001 or vy<-.00000001 or vy>1.00000001 then return nil end
    return clamp(vx,0,1)*SIDE,clamp(vy,0,1)*SIDE
end
A.project=project
local function sceneOK()
    if not A.active or not A.sv.enable or IsInGamepadPreferredMode() or IsUnitDeadOrReincarnating("player") then return false end
    if ZO_WorldMap_IsWorldMapShowing() then return false end
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") or SCENE_MANAGER:IsShowing("loot")
end
local function applyAnchor()
    local p=A.root
    p:ClearAnchors();p:SetAnchor(BOTTOMRIGHT,GuiRoot,BOTTOMRIGHT,-A.sv.x,-A.sv.y)
    p:SetScale(A.sv.scale/100)
    p:SetMovable(not A.sv.locked)
    A.drag:SetHidden(A.sv.locked);A.drag:SetMouseEnabled(not A.sv.locked)
end
local function savePosition()
    A.sv.x=math.max(0,GuiRoot:GetRight()-A.root:GetRight())
    A.sv.y=math.max(0,GuiRoot:GetBottom()-A.root:GetBottom())
end
function A.apply()
    if not A.root then return end
    applyAnchor();A.dirty=true
    if A.update then A.update(true)end
end
-- All bar textures are siblings on the same explicit tier/layer as their
-- outline, so the parent backdrop cannot obscure the actual filled pixels.
local function bar(p,x,y,w,h,path)
    local trough=texture(p,x,y,w,h,ART.."BarTrough.dds",11)
    local fill=texture(p,x,y,w,h,ART..path,12)
    return {outer=trough,fill=fill,w=w,h=h}
end
local function setBar(b,current,maxv,show)
    b.outer:SetHidden(not show)
    local f=show and finite(current) and finite(maxv) and maxv>0 and clamp(current/maxv,0,1) or 0
    b.fill:SetHidden(f<=0)
    if f>0 then b.fill:SetDimensions(b.w*f,b.h)end
end
local function makeCard(p)
    local c=WM:CreateControl(nil,p,CT_CONTROL);c:SetDimensions(76,CARDH);c:SetDrawTier(MAP_TIER);c:SetDrawLayer(DL_CONTROLS)
    c.back=texture(c,6,8,64,64,ART.."PortraitBase.dds",5)
    local t=texture(c,11.5,13.5,53,53,nil,6)
    t:SetMaskTexture(ART.."PortraitMask.dds");t:SetMaskMode(CONTROL_MASK_MODE_BASIC)
    c.portrait=t;c.ring=texture(c,6,8,64,64,ART.."PortraitRing.dds",9)
    c.orb=texture(c,25,-1,26,26,ART.."OrbUnknown.dds",14)
    c.question=label(c,25,0,26,23,"ZoFontGameBold",15)
    c.barFrame=texture(c,6,66,64,21,ART.."PartyBarsFrame.dds",10)
    c.hp=bar(c,9,68,58,9,"HealthFill.dds")
    c.resource=bar(c,9,78,58,6,"MagickaFill.dds")
    c.hpUnknown=label(c,9,67,58,10,"ZoFontGameSmall",15)
    c.hpUnknown:SetColor(.8,.75,.62,1)
    c.level=label(c,42,49,26,16,"ZoFontGameSmall",15)
    c.status=label(c,9,29,58,18,"ZoFontGameBold",13);c.status:SetColor(.97,.92,.8,1)
    c:SetMouseEnabled(true)
    c:SetHandler("OnMouseEnter",function()
        if c.tip then InitializeTooltip(InformationTooltip,c,TOPRIGHT,-3,0,TOPLEFT);SetTooltipText(InformationTooltip,c.tip)end
    end)
    c:SetHandler("OnMouseExit",function()ClearTooltip(InformationTooltip)end)
    return c
end
function A.portraitPath(tag,mode)
    local class=GetUnitClassId(tag)
    if mode=="role" then
        local role=GetGroupMemberSelectedRole(tag)
        local icon=ZO_GetRoleIcon(role)
        if textok(icon) then return icon,false end
        return nil,false
    elseif mode=="art" then
        local race=GetUnitRaceId(tag);local sex=GetUnitGender(tag)
        local g=sex==GENDER_MALE and "male" or sex==GENDER_FEMALE and "female" or nil
        if classes[class] and races[race] and g then return ART.."Portraits/"..classes[class].."_"..races[race].."_"..g..".dds",true end
    end
    local path=ZO_GetClassIcon(class)
    if textok(path) then return path,false end
end
-- LibGroupCombatStats documents the shared, quantized values for both bars.
-- LGCS only sends value changes; the last reported unchanged value is valid
-- for the current online group member. Compare reported (quantized) values.
function A.getUltState(ult,now)
    if type(ult)~="table" or not finite(ult._lastUpdated) or ult._lastUpdated<=0 or now<ult._lastUpdated then return "unknown" end
    local cost
    for _,k in ipairs({"ult1Cost","ult2Cost"})do
        local v=ult[k];if finite(v) and v>0 then cost=cost and math.min(cost,v) or v end
    end
    local v=ult.ultValue
    if not cost or not finite(v) or v<0 or v>500 then return "unknown" end
    return v>=cost and "ready" or "charging"
end
local function groupList()
    local list={}
    for i=1,GetGroupSize()do
        local tag=GetGroupUnitTagByIndex(i)
        if textok(tag) and DoesUnitExist(tag) and not AreUnitsEqual(tag,"player") then list[#list+1]=tag end
    end
    return list
end
local function cardStatus(tag)
    if not IsUnitOnline(tag) then return "unknown"end
    if IsUnitDead(tag) then return "charging" end
    if not A.lgcs or type(A.lgcs.GetUnitULT)~="function" then return "unknown" end
    return A.getUltState(A.lgcs:GetUnitULT(tag),GetGameTimeMilliseconds())
end
local statusStr={ready={"Reported ultimate points ready (one bar)","共享数值显示至少一栏终极点已就绪"},charging={"Reported charging / unavailable","共享终极点未满／无法施放"},unknown={"No shared ultimate data","暂无终极点共享数据"}}
A.powerCache={}
local function unitIdentity(tag)
    local name=GetUnitName(tag)
    if not textok(name) then return nil end
    return name..":"..tostring(GetUnitDisplayName and GetUnitDisplayName(tag) or "")
end
local function validPower(v,m) return finite(v) and finite(m) and v>=0 and m>0 end
local function getGroupPower(tag,kind)
    local identity=unitIdentity(tag)
    local v,m=GetUnitPower(tag,kind)
    if validPower(v,m) then return v,m end
    if kind==COMBAT_MECHANIC_FLAGS_HEALTH and GetUnitPowerInfo then
        for i=1,COMBAT_MECHANIC_FLAGS_MAX_INDEX or 12 do
            local typ,value,maxv=GetUnitPowerInfo(tag,i)
            if typ==kind and validPower(value,maxv) then return value,maxv end
        end
    end
    local entry=identity and A.powerCache[identity]
    local e=entry and entry[kind]
    if e and GetGameTimeMilliseconds()-e.at<=15000 then return e.v,e.m end
    return nil,nil
end
local function capturePower(_,tag,_,kind,v,m)
    if type(tag)~="string" or not tag:match("^group%d+$") or not IsUnitOnline(tag) or not validPower(v,m) then return end
    if kind~=COMBAT_MECHANIC_FLAGS_HEALTH and kind~=COMBAT_MECHANIC_FLAGS_MAGICKA and kind~=COMBAT_MECHANIC_FLAGS_STAMINA then return end
    local key=unitIdentity(tag);if not key then return end
    A.powerCache[key]=A.powerCache[key] or {}
    A.powerCache[key][kind]={v=v,m=m,at=GetGameTimeMilliseconds()}
end
local function updateCard(c,tag)
    local online=IsUnitOnline(tag);local dead=IsUnitDead(tag)
    local path,art=A.portraitPath(tag,A.sv.portrait);c.portrait:SetHidden(not path);setTex(c.portrait,path)
    c.portrait:SetDesaturation((not online or dead) and 1 or 0)
    c.portrait:SetAlpha(art and 1 or .9)
    local hp,maxhp=getGroupPower(tag,COMBAT_MECHANIC_FLAGS_HEALTH)
    if dead then hp=0 end
    local hpk=online and finite(hp) and finite(maxhp) and maxhp>0
    -- Always retain the health frame and dark trough when health is not
    -- exposed; unknown is not rendered as full or fabricated green health.
    setBar(c.hp,hpk and hp or nil,hpk and maxhp or nil,true)
    setText(c.hpUnknown,not hpk and not dead and "?" or "")
    c.barFrame:SetDimensions(64,A.sv.showResource and 21 or 13)
    local mag,mmax=getGroupPower(tag,COMBAT_MECHANIC_FLAGS_MAGICKA)
    local sta,smax=getGroupPower(tag,COMBAT_MECHANIC_FLAGS_STAMINA)
    local haveMag=finite(mmax) and mmax>0;local haveSta=finite(smax) and smax>0
    local useSta=haveSta and not haveMag
    local res,rm=mag,mmax
    if useSta then res,rm=sta,smax end
    setTex(c.resource.fill,ART..(useSta and "StaminaFill.dds" or "MagickaFill.dds"))
    setBar(c.resource,online and res or nil,online and rm or nil,A.sv.showResource)
    c.healthDebug=tostring(hp).."/"..tostring(maxhp)
    local s=cardStatus(tag);c.ultDebug=s;setTex(c.orb,ART.."Orb"..s:sub(1,1):upper()..s:sub(2)..".dds")
    setText(c.question,s=="unknown" and "?" or "")
    local level=GetUnitLevel(tag);local cp=GetUnitChampionPoints(tag)
    setText(c.level,A.sv.showLevel and tostring(cp and cp>0 and cp or level or "") or "")
    setText(c.status,not online and A.tr("OFF","离线") or dead and A.tr("DEAD","死亡") or not path and "?" or "")
    local hpText=hpk and finite(hp) and string.format("%d / %d",math.floor(hp),math.floor(maxhp)) or A.tr("Unavailable","未知")
    c.tip=(GetUnitName(tag) or tag).."\n"..A.tr("Health: ","生命: ")..hpText.."\n"..A.tr(statusStr[s][1],statusStr[s][2])
end
local function layoutGroup(list)
    local present={}
    for _,tag in ipairs(list)do local id=unitIdentity(tag);if id and IsUnitOnline(tag) then present[id]=true end end
    for id in pairs(A.powerCache)do if not present[id] then A.powerCache[id]=nil end end
    local n=A.sv.showTeam and #list or 0
    local rows=math.ceil(n/4);local mh=A.sv.showMap and M or 0
    local totalH=math.max(1,mh+rows*CARDH)
    if A.layoutH~=totalH then
        A.layoutH=totalH;A.root:SetDimensions(M,totalH)
        place(A.map,A.root,0,totalH-mh,M,M)
    end
    for i=1,n do
        local c=A.cards[i]
        if not c then c=makeCard(A.root);A.cards[i]=c end
        -- First four form the row nearest the map; remaining rows grow up.
        local row=math.floor((i-1)/4);local col=(i-1)%4
        local count=math.min(4,n-row*4)
        local x=(n<4 and M-count*80 or 0)+col*80+2
        local y=totalH-mh-(row+1)*CARDH
        place(c,A.root,x,y,76,CARDH);c:SetHidden(false);updateCard(c,list[i])
    end
    for i=n+1,#A.cards do A.cards[i]:SetHidden(true);A.cards[i].tip=nil end
    A.map:SetHidden(not A.sv.showMap)
end
-- Map identity includes interior floors, not only a numeric map ID.
local function currentMapKey()
    local floor=GetMapFloorInfo and GetMapFloorInfo() or 0
    return tostring(GetCurrentMapId())..":"..tostring(GetCurrentMapZoneIndex())..":"..tostring(floor)
end
local function hidePool(pool,start)
    for i=start or 1,#pool do pool[i]:SetHidden(true)end
end
local function invalidateMap()
    A.view=nil;A.mapId=nil;A.mapKey=nil;A.nativeMapKey=nil;A.playerZone=nil
    A.staticPins={};A.addonPins={};A.addonBuckets={};A.areas={}
    A.pinAt=nil;A.customAt=nil;A.customWarmMap=nil
    A.fullMapSnapshot=nil;A.captureAt=nil
    A.harvestCount=0;A.harvestUnknown=0;A.harvestVisible=0
    A.customVisible=0;A.areaVisible=0;A.harvestState="waiting for map"
    A.lastNativeRefresh=nil;A.dirty=true;A.mapNeedsSync=true
    hidePool(A.tiles);hidePool(A.pois);hidePool(A.custom);hidePool(A.moving)
    hidePool(A.circles);hidePool(A.polygons)
    A.player:SetHidden(true);A.tileCount=0;A.loadedTiles=0
end
local function ensureMap()
    local now=GetGameTimeMilliseconds()
    local matches=DoesCurrentMapMatchMapForPlayerLocation()
    if not matches and not A.mapNeedsSync then invalidateMap()end
    if (A.mapNeedsSync or not matches) and (not A.lastMapTry or now-A.lastMapTry>=700) then
        A.lastMapTry=now
        local result=SetMapToPlayerLocation()
        if result==SET_MAP_RESULT_MAP_CHANGED then
            -- The map may already have changed before this call; updateMap
            -- must refresh native markers in either case.
            A.mapNeedsSync=true
        end
    end
    return DoesCurrentMapMatchMapForPlayerLocation()
end
local function refreshNativeMap(key,now)
    if A.nativeMapKey==key and not A.mapNeedsSync then return true end
    if A.lastNativeRefresh and now-A.lastNativeRefresh<1000 then return false end
    A.lastNativeRefresh=now
    -- Native map callbacks rebuild quest breadcrumbs, location/POI,
    -- antiquity and enabled custom layouts. They are necessary even when
    -- SetMapToPlayerLocation returns MAP_UNCHANGED after a teleport.
    local ok,err=pcall(function()CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")end)
    if not ok then A.callbackError=tostring(err);return false end
    if currentMapKey()~=key or not DoesCurrentMapMatchMapForPlayerLocation() then return false end
    A.callbackError=nil;A.nativeMapKey=key;A.mapNeedsSync=false
    A.pinAt=nil;A.customAt=nil
    return true
end
local function tileControls(view)
    A.tileCount=0
    local nx,ny=GetMapNumTiles()
    if (not finite(nx) or not finite(ny) or nx<1 or ny<1) and GetMapNumTilesForMapId then
        nx,ny=GetMapNumTilesForMapId(GetCurrentMapId())
    end
    A.debugTiles=tostring(nx).."x"..tostring(ny)
    if not finite(nx) or not finite(ny) or nx<1 or ny<1 or nx*ny>256 then hidePool(A.tiles);return false end
    local ix0=clamp(math.floor(view.x*nx),0,nx-1);local ix1=clamp(math.ceil((view.x+view.w)*nx)-1,0,nx-1)
    local iy0=clamp(math.floor(view.y*ny),0,ny-1);local iy1=clamp(math.ceil((view.y+view.w)*ny)-1,0,ny-1)
    local used=0
    for iy=iy0,iy1 do for ix=ix0,ix1 do
        local l,r=math.max(ix/nx,view.x),math.min((ix+1)/nx,view.x+view.w)
        local t,b=math.max(iy/ny,view.y),math.min((iy+1)/ny,view.y+view.w)
        if r>l and b>t then
            local index=iy*nx+ix+1
            local path=GetMapTileTexture(index)
            if not textok(path) and GetMapTileTextureForMapId then path=GetMapTileTextureForMapId(GetCurrentMapId(),index) end
            if textok(path)then
                used=used+1;local c=A.tiles[used]
                if not c then c=texture(A.map,PAD,PAD,1,1,nil,3);c:SetPixelRoundingEnabled(false);A.tiles[used]=c end
                place(c,A.map,PAD+(l-view.x)/view.w*SIDE,PAD+(t-view.y)/view.w*SIDE,(r-l)/view.w*SIDE,(b-t)/view.w*SIDE)
                setTex(c,path)
                c:SetTextureCoords(clamp(l*nx-ix,0,1),clamp(r*nx-ix,0,1),clamp(t*ny-iy,0,1),clamp(b*ny-iy,0,1));c:SetHidden(false)
                if used==1 then A.debugTexture=path end
            end
        end
    end end
    hidePool(A.tiles,used+1);A.tileCount=used;return used>0
end
local function mark(pool,i,x,y,path,size,level,r,g,b,alpha,uv)
    size=math.floor(size*A.sv.pinScale/100+.5)
    local sub=pool[i]
    if not sub then
        sub=texture(A.map,PAD,PAD,size,size,path,level)
        sub:SetPixelRoundingEnabled(false)
        pool[i]=sub
    end
    if not x or not y then sub:SetHidden(true);return end
    -- Clip the actual icon against the viewport rather than shifting its
    -- center toward the frame. All tiles/pins use the same subpixel view.
    local x0,y0=x-size/2,y-size/2
    local l0,t0,r0,b0=math.max(0,x0),math.max(0,y0),math.min(SIDE,x0+size),math.min(SIDE,y0+size)
    if r0<=l0 or b0<=t0 then sub:SetHidden(true);return end
    place(sub,A.map,PAD+l0,PAD+t0,r0-l0,b0-t0)
    setTex(sub,path)
    local cc=sub.czColor;local cr,cg,cb,ca=r or 1,g or 1,b or 1,alpha or 1
    if not cc or cc[1]~=cr or cc[2]~=cg or cc[3]~=cb or cc[4]~=ca then
        sub:SetColor(cr,cg,cb,ca);sub.czColor={cr,cg,cb,ca}
    end
    local l,rr,t,bb=0,1,0,1
    if uv then l,rr,t,bb=unpack(uv)end
    local du,dv=rr-l,bb-t
    l,rr,t,bb=l+du*(l0-x0)/size,l+du*(r0-x0)/size,t+dv*(t0-y0)/size,t+dv*(b0-y0)/size
    l,rr,t,bb=clamp(l,0,1),clamp(rr,0,1),clamp(t,0,1),clamp(bb,0,1)
    local u=sub.czUV
    if not u or u[1]~=l or u[2]~=rr or u[3]~=t or u[4]~=bb then
        sub:SetTextureCoords(l,rr,t,bb);sub.czUV={l,rr,t,bb}
    end
    sub:SetHidden(false)
    return sub
end
local function isLocallyHidden(control)
    if not control then return true end
    if control.IsControlHidden then return control:IsControlHidden() end
    return control:IsHidden()
end
local function addonPinsAllowed()
    local content=GetMapContentType and GetMapContentType()
    return A.sv.showAddonPins and not (content and (content==MAP_CONTENT_AVA or content==MAP_CONTENT_BATTLEGROUND))
        and not (IsInAvAZone and IsInAvAZone())
        and not (IsInImperialCity and IsInImperialCity())
        and not (IsActiveWorldBattleground and IsActiveWorldBattleground())
end
local function snapshotPin(pin)
    local c=pin:GetControl()
    local bg=pin.backgroundControl or (c and c:GetNamedChild("Background"))
    if isLocallyHidden(c) or isLocallyHidden(bg) then return end
    if pin.IsSymbolicPosition and pin:IsSymbolicPosition() then return end
    if pin.IsLocationValid and not pin:IsLocationValid() then return end
    if pin.ShouldShowPin and not pin:ShouldShowPin() then return end
    local x,y
    if pin.GetOriginalPosition then x,y=pin:GetOriginalPosition()end
    if not posok(x,y) then x,y=pin:GetNormalizedPosition()end
    local path=bg:GetTextureFileName()
    if not posok(x,y) or not textok(path) then return end
    local r,g,b,alpha=bg:GetColor()
    if not finite(alpha) or alpha<=0 then return end
    local l,rr,t,bb=bg:GetTextureCoords()
    local uv
    if posok(l,t) and posok(rr,bb) and rr>=l and bb>=t then uv={l,rr,t,bb}end
    return {x,y,path,r or 1,g or 1,b or 1,alpha,uv}
end
-- Cache only the currently displayed native map while it is actually open.
-- Some addons create their pins in the worldMap scene and release them after
-- closing it. Do not invent markers, change filters or spoof map visibility.
local function captureVisibleMap()
    if not A.sv.enable or not A.sv.showMap or not ZO_WorldMap_IsWorldMapShowing() then return end
    local now=GetGameTimeMilliseconds()
    if A.captureAt and now-A.captureAt<350 then return end
    A.captureAt=now
    local id=GetCurrentMapId()
    local mgr=ZO_WorldMap_GetPinManager()
    if not mgr then return end
    local data={id=id,key=currentMapKey(),at=now,custom={},native={}}
    for _,pin in pairs(mgr:GetActiveObjects())do
        pcall(function()
            local typ=pin.GetPinType and pin:GetPinType()
            if typ and mgr.customPins and mgr.customPins[typ] then
                if addonPinsAllowed() and mgr:IsCustomPinEnabled(typ) then
                    local p=snapshotPin(pin)
                    if p then p[9]=typ;data.custom[#data.custom+1]=p end
                end
            elseif (A.sv.showQuest and pin:IsQuest()) or (A.sv.showPOI and
                ((pin.IsLocation and pin:IsLocation()) or (pin.IsPOI and pin:IsPOI()) or
                (pin.IsFastTravelWayShrine and pin:IsFastTravelWayShrine()) or
                (pin.IsSkyshard and pin:IsSkyshard()) or (pin.IsAntiquityDigSitePin and pin:IsAntiquityDigSitePin()))) then
                local p=snapshotPin(pin)
                if p then p[9]=pin:IsQuest() and "quest" or "poi";data.native[#data.native+1]=p end
            end
        end)
    end
    A.fullMapSnapshot=data
end
-- HarvestMap 3.16.13 uses CT_TEXTURECOMPOSITE, not ZO_MapPin objects.
-- Inspect the addon’s existing public-in-Lua map profile, cache and layout
-- (no filesystem, network, node generation or changes to its settings).
local function readHarvestPins(id,seen)
    A.harvestCount=0;A.harvestUnknown=0;A.harvestState="not installed"
    local H=Harvest
    if type(H)~="table" or not addonPinsAllowed() then A.harvestState="disabled/unavailable";return end
    if not H.AreMapPinsVisible or not H.AreMapPinsVisible() or (H.IsHeatmapActive and H.IsHeatmapActive()) then
        A.harvestState="map pins disabled / heatmap";return
    end
    if not H.mapPins or not H.filterProfiles or not H.filterProfiles.GetMapProfile or not H.GetMapPinLayout then
        A.harvestState="unsupported HarvestMap build";return
    end
    local profile=H.filterProfiles:GetMapProfile()
    local cache=H.mapPins.mapCache
    local function matches(c)
        if not c or not c.mapMetaData or not c.GetLocal or not c.nodesOfPinType or c.mapMetaData.isBlacklisted then return false end
        -- HarvestMap keys caches by texture-derived map and zone as well as
        -- map ID. Do not accept a reused ID on a different floor/zone.
        local map=H.mapTools and H.mapTools.GetMap and H.mapTools:GetMap()
        local zone=GetUnitZoneIndex and GetUnitZoneIndex("player")
        if map and c.map and c.map~=map then return false end
        if zone and c.mapMetaData.zoneIndex and c.mapMetaData.zoneIndex~=zone then return false end
        if c.mapMetaData.mapId==id then return true end
        return not c.mapMetaData.mapId and map and c.map==map
    end
    if not matches(cache) and H.mapTools and H.mapTools.GetViewedMapMetaData and H.Data and H.Data.GetMapCache then
        -- This is HarvestMap's normal in-memory cache getter for the actual
        -- current map. Do not move the world map or request hidden locations.
        local meta=H.mapTools:GetViewedMapMetaData()
        if meta and meta.mapId==id and not meta.isBlacklisted then cache=H.Data:GetMapCache(meta)end
    end
    if not matches(cache) or not profile then A.harvestState="no matching map cache";return end
    local radius=0
    if H.HasPinVisibleDistance and H.HasPinVisibleDistance() and H.GetPinVisibleDistance then
        radius=tonumber(H.GetPinVisibleDistance()) or 0
    end
    local worldX,worldY
    if radius>0 and H.GetPlayer3DPosition then worldX,worldY=H.GetPlayer3DPosition()end
    local spawn=H.IsMapSpawnFilterEnabled and H.IsMapSpawnFilterEnabled()
    local cfg=H.settings and H.settings.savedVars and H.settings.savedVars.settings
    local spawnTypes=cfg and cfg.isSpawnFilterUsedForPinType or {}
    for _,typ in ipairs(H.PINTYPES or {})do
        if profile[typ] and not (H.HIDDEN_PINTYPES and H.HIDDEN_PINTYPES[typ]) then
            local layout=H.GetMapPinLayout(typ)
            local path=layout and layout.texture
            if textok(path) then
                local r,g,b=1,1,1
                if layout.tint and layout.tint.UnpackRGB then r,g,b=layout.tint:UnpackRGB()end
                local requiresSpawn=spawn and spawnTypes[typ] and H.HARVEST_NODES and H.HARVEST_NODES[typ]
                for _,node in pairs(cache.nodesOfPinType[typ] or {})do
                    local allowed=not requiresSpawn or (cache.hasCompassPin and cache.hasCompassPin[node])
                    if allowed and radius>0 and not requiresSpawn then
                        local nx=cache.worldX and cache.worldX[node]
                        local ny=cache.worldY and cache.worldY[node]
                        allowed=finite(worldX) and finite(worldY) and finite(nx) and finite(ny)
                            and (worldX-nx)^2+(worldY-ny)^2<=radius^2
                    end
                    if allowed then
                        local ok,x,y=pcall(cache.GetLocal,cache,node)
                        if ok and posok(x,y) then
                            local key=string.format("%.5f:%.5f:%s",x,y,path)
                            if not seen[key] then
                                seen[key]=true
                                A.addonPins[#A.addonPins+1]={x,y,path,r,g,b,1,nil,nil,"HarvestMap"}
                                A.harvestCount=A.harvestCount+1
                                if typ==H.UNKNOWN then A.harvestUnknown=A.harvestUnknown+1 end
                            end
                        end
                    end
                end
            end
        end
    end
    A.harvestState="matching cache"
end
local function orderPins(a,b)
    if a[1]~=b[1] then return a[1]<b[1] end
    if a[2]~=b[2] then return a[2]<b[2] end
    return a[3]<b[3]
end
local function nativeColor(color,r,g,b,a)
    if color and color.UnpackRGBA then
        local rr,gg,bb,aa=color:UnpackRGBA()
        return {rr,gg,bb,aa}
    end
    return {r,g,b,a}
end
local function mapFilterShown(group)
    return not group or not ZO_WorldMap_IsPinGroupShown or ZO_WorldMap_IsPinGroupShown(group)
end
local function collectMapAreas()
    A.areas={}
    local seen={}
    local function circle(x,y,r,color)
        if not posok(x,y) or not finite(r) or r<=0 or r>2 then return end
        local key=string.format("%.6f:%.6f:%.6f",x,y,r)
        if not seen[key] then
            seen[key]=true;A.areas[#A.areas+1]={kind="circle",x=x,y=y,radius=r,color=color}
        end
    end
    if A.sv.showQuest and A.sv.showQuestAreas and mapFilterShown(MAP_FILTER_QUESTS) then
        local mgr=A.nativeMapKey==currentMapKey() and ZO_WorldMap_GetPinManager()
        if mgr then
            for _,pin in pairs(mgr:GetActiveObjects())do
                pcall(function()
                    -- Area-only quest pins intentionally hide their small icon.
                    -- Test the actual native blob/parent, not ShouldShowPin().
                    if pin:IsQuest() and finite(pin.radius) and pin.radius>0 and pin.GetControl
                        and not isLocallyHidden(pin:GetControl()) then
                        local x,y
                        if pin.GetOriginalPosition then x,y=pin:GetOriginalPosition()end
                        if not posok(x,y) then x,y=pin:GetNormalizedPosition()end
                        local color=pin.GetCenterColor and pin:GetCenterColor()
                        circle(x,y,pin.radius,nativeColor(color,.27,.83,.82,.8))
                    end
                end)
            end
        end
        -- Native quest breadcrumbs own the server-exposed search radii.
        -- If the map releases area controls while hidden, use the same
        -- tracked condition positions (never infer a precise quest target).
        if #A.areas==0 and A.nativeMapKey==currentMapKey() and WORLD_MAP_QUEST_BREADCRUMBS and IsValidQuestIndex then
            for q=1,MAX_JOURNAL_QUESTS or 25 do
                if IsValidQuestIndex(q) then
                    local tracking=GetTrackingLevel and GetTrackingLevel(TRACK_TYPE_QUEST,q)
                    if tracking==TRACKING_LEVEL_ASSISTED or tracking==TRACKING_LEVEL_TRACKED then
                        local steps=WORLD_MAP_QUEST_BREADCRUMBS:GetSteps(q) or {}
                        local color=nativeColor(tracking==TRACKING_LEVEL_ASSISTED and ZO_MAP_PIN_ASSISTED_COLOR or ZO_MAP_PIN_NORMAL_COLOR,.27,.83,.82,.8)
                        for _,conditions in pairs(steps)do for _,c in pairs(conditions)do
                            if c.insideCurrentMapWorld then circle(c.xLoc,c.yLoc,c.areaRadius,color)end
                        end end
                    end
                end
            end
        end
    end
    -- Antiquities' search polygons are public, not the hidden dig location.
    if A.sv.showDigAreas and mapFilterShown(MAP_FILTER_DIG_SITES) and GetNumInProgressAntiquities and GetDigSiteNormalizedBorderPoints then
        local tracked=GetTrackedAntiquityId and GetTrackedAntiquityId()
        local digSeen={}
        for i=1,GetNumInProgressAntiquities()do
            local aid=GetInProgressAntiquityId(i)
            for j=1,GetNumDigSitesForInProgressAntiquity(i)do
                local dig=GetInProgressAntiquityDigSiteId(i,j)
                digSeen[dig]=digSeen[dig] or (aid==tracked)
            end
        end
        for dig,isTracked in pairs(digSeen)do
            local _,_,shown=GetDigSiteNormalizedCenterPosition(dig)
            if shown then
                local v={GetDigSiteNormalizedBorderPoints(dig)}
                local points={}
                for i=1,#v,2 do
                    if finite(v[i]) and finite(v[i+1]) then points[#points+1]={v[i],v[i+1]}end
                end
                if #points>=3 then
                    local color=nativeColor(isTracked and ZO_MAP_PIN_TRACKED_DIG_SITE_COLOR or ZO_MAP_PIN_DIG_SITE_COLOR,.18,.69,.62,.8)
                    local border=nativeColor(ZO_MAP_PIN_DIG_SITE_BORDER_COLOR,.2,.88,.73,.95)
                    A.areas[#A.areas+1]={kind="polygon",points=points,color=color,border=border}
                end
            end
        end
    end
end
-- Sutherland-Hodgman clipping in normalized viewport coordinates.
local function clipPolygon(poly)
    for _,edge in ipairs({{1,0,true},{1,1,false},{2,0,true},{2,1,false}})do
        local axis,bound,greater=edge[1],edge[2],edge[3]
        local function inside(p)return greater and p[axis]>=bound or not greater and p[axis]<=bound end
        local out={}
        if #poly==0 then return out end
        local last=poly[#poly]
        for _,cur in ipairs(poly)do
            local lin,cin=inside(last),inside(cur)
            if lin~=cin then
                local f=(bound-last[axis])/(cur[axis]-last[axis])
                out[#out+1]={last[1]+(cur[1]-last[1])*f,last[2]+(cur[2]-last[2])*f}
            end
            if cin then out[#out+1]=cur end
            last=cur
        end
        poly=out
    end
    return poly
end
A.clipPolygon=clipPolygon
local function renderMapAreas(view)
    local nc,np=0,0
    for _,a in ipairs(A.areas or {})do
        if a.kind=="circle" then
            local cx,cy=(a.x-view.x)/view.w*SIDE,(a.y-view.y)/view.w*SIDE
            local diam=a.radius*2/view.w*SIDE
            local x0,y0=cx-diam/2,cy-diam/2
            local l,t,r,b=math.max(0,x0),math.max(0,y0),math.min(SIDE,x0+diam),math.min(SIDE,y0+diam)
            if r>l and b>t then
                nc=nc+1
                local c=A.circles[nc]
                if not c then c=texture(A.map,PAD,PAD,1,1,ART.."AreaCircle.dds",4);c:SetPixelRoundingEnabled(false);A.circles[nc]=c end
                place(c,A.map,PAD+l,PAD+t,r-l,b-t)
                c:SetTextureCoords(clamp((l-x0)/diam,0,1),clamp((r-x0)/diam,0,1),clamp((t-y0)/diam,0,1),clamp((b-y0)/diam,0,1))
                c:SetColor(a.color[1],a.color[2],a.color[3],.85);c:SetHidden(false)
            end
        elseif a.kind=="polygon" then
            local points={}
            for _,v in ipairs(a.points)do points[#points+1]={(v[1]-view.x)/view.w,(v[2]-view.y)/view.w}end
            points=clipPolygon(points)
            if #points>=3 and CT_POLYGON then
                np=np+1;local c=A.polygons[np]
                if not c then
                    c=WM:CreateControl(nil,A.map,CT_POLYGON)
                    place(c,A.map,PAD,PAD,SIDE,SIDE)
                    c:SetDrawTier(MAP_TIER);c:SetDrawLayer(DL_CONTROLS);c:SetDrawLevel(4);c:SetMouseEnabled(false)
                    c:SetPointLayout(POLYGON_POINT_LAYOUT_COUNTER_CLOCKWISE)
                    c:SetSmoothingEnabled(true);c:SetBorderThickness(1.5,1.5,0)
                    c:SetBorderTexture("EsoUI/Art/MapPins/PolygonPinBorder.dds")
                    A.polygons[np]=c
                end
                -- Preserve native order, clipped strictly inside the minimap.
                c:ClearPoints()
                for _,v in ipairs(points)do c:AddPoint(clamp(v[1],0,1),clamp(v[2],0,1))end
                c:SetCenterColor(a.color[1],a.color[2],a.color[3],.30)
                c:SetBorderColor(a.border[1],a.border[2],a.border[3],.92)
                c:SetHidden(false)
            end
        end
    end
    hidePool(A.circles,nc+1);hidePool(A.polygons,np+1)
    A.areaVisible=nc+np
end
local BUCKETS=16
local function indexAddonPins()
    A.addonBuckets={}
    for _,p in ipairs(A.addonPins)do
        local x=clamp(math.floor(p[1]*BUCKETS),0,BUCKETS-1)
        local y=clamp(math.floor(p[2]*BUCKETS),0,BUCKETS-1)
        local key=y*BUCKETS+x
        local bucket=A.addonBuckets[key] or {};A.addonBuckets[key]=bucket
        bucket[#bucket+1]=p
    end
end
local function updateStaticPins()
    A.staticPins={};A.addonPins={};A.addonBuckets={};local seen={}
    local function add(x,y,path)
        if posok(x,y) and textok(path) then
            local key=string.format("%.5f:%.5f:%s",x,y,path)
            if not seen[key] then seen[key]=true;A.staticPins[#A.staticPins+1]={x,y,path}end
        end
    end
    if A.sv.showPOI then
        if GetNumMapLocations and GetMapLocationIcon and IsMapLocationVisible then
            local ok,err=pcall(function()
                for i=1,GetNumMapLocations()do
                    if IsMapLocationVisible(i) then
                        local icon,x,y=GetMapLocationIcon(i)
                        add(x,y,icon)
                    end
                end
            end)
            if not ok then A.locationError=tostring(err)else A.locationError=nil end
        end
        local z=GetCurrentMapZoneIndex()
        if finite(z) and z>0 then
            for i=1,GetNumPOIs(z)do
                local x,y,_,icon,shown,locked,discovered,near=GetPOIMapInfo(z,i)
                if shown and not locked and (discovered or near)then add(x,y,icon)end
            end
        end
        for i=1,GetNumFastTravelNodes()do
            local known,_,x,y,icon,_,_,shown,locked=GetFastTravelNodeInfo(i)
            if known and shown and not locked then add(x,y,icon)end
        end
    end

    local pins=A.nativeMapKey==currentMapKey() and ZO_WorldMap_GetPinManager()
    if not pins then
        local ok,err=pcall(readHarvestPins,GetCurrentMapId(),seen)
        if not ok then A.harvestError=tostring(err)end
        indexAddonPins();return
    end
    local allowCustom=addonPinsAllowed()
    local id=GetCurrentMapId()
    local objects=pins:GetActiveObjects()
    -- Standard native custom-pin API. Once per map, ask enabled
    -- types missing from the active pool for their normal layout.
    -- Never enable an unchecked filter or impersonate an open world map.
    if allowCustom and A.customWarmMap~=A.mapKey and pins.customPins and pins.RefreshCustomPins then
        A.customWarmMap=A.mapKey
        local present={}
        for _,pin in pairs(objects)do if pin.GetPinType then present[pin:GetPinType() or -1]=true end end
        for typ in pairs(pins.customPins)do
            if not present[typ] and pins:IsCustomPinEnabled(typ) then
                local ok,err=pcall(function()pins:RefreshCustomPins(typ)end)
                if not ok then A.customError=tostring(err)end
            end
        end
        objects=pins:GetActiveObjects()
    end
    local visibleTypes={}
    for _,pin in pairs(objects)do
        -- Isolate third-party errors from other pins and map tiles.
        local ok,err=pcall(function()
            local typ=pin.GetPinType and pin:GetPinType()
            local custom=typ and pins.customPins and pins.customPins[typ]
            if custom then
                if allowCustom and pins:IsCustomPinEnabled(typ) then
                    local p=snapshotPin(pin)
                    if p then
                        visibleTypes[typ]=true
                        local k=string.format("%.5f:%.5f:%s",p[1],p[2],p[3])
                        if not seen[k] then seen[k]=true;A.addonPins[#A.addonPins+1]=p end
                    end
                end
            elseif A.sv.showQuest and pin:IsQuest() then
                if pin.GetControl then
                    local p=snapshotPin(pin)
                    if p then add(p[1],p[2],p[3])end
                elseif not pin:IsHidden() then
                    local x,y=pin:GetNormalizedPosition();add(x,y,pin:GetQuestIcon())
                end
            elseif A.sv.showPOI and ((pin.IsLocation and pin:IsLocation()) or (pin.IsPOI and pin:IsPOI()) or
                (pin.IsFastTravelWayShrine and pin:IsFastTravelWayShrine()) or (pin.IsSkyshard and pin:IsSkyshard()) or (pin.IsAntiquityDigSitePin and pin:IsAntiquityDigSitePin())) then
                local p=snapshotPin(pin)
                if p then add(p[1],p[2],p[3])end
            end
        end)
        if not ok then A.customError=tostring(err)end
    end
    local cache=A.fullMapSnapshot
    local now=GetGameTimeMilliseconds()
    if cache and cache.id==id and cache.key==A.mapKey and now-cache.at<=120000 then
        if allowCustom then
            for _,p in ipairs(cache.custom)do
                if not visibleTypes[p[9]] and pins:IsCustomPinEnabled(p[9]) then
                    local k=string.format("%.5f:%.5f:%s",p[1],p[2],p[3])
                    if not seen[k] then seen[k]=true;A.addonPins[#A.addonPins+1]=p end
                end
            end
        end
        -- Direct map location/POI APIs are authoritative. Use display-scene
        -- fallback only if no native POI source supplied any data.
        if A.sv.showPOI and #A.staticPins==0 then
            for _,p in ipairs(cache.native)do
                if (p[9]=="poi" and A.sv.showPOI) or (p[9]=="quest" and A.sv.showQuest) then add(p[1],p[2],p[3])end
            end
        end
    end
    local ok,err=pcall(readHarvestPins,id,seen)
    if not ok then A.harvestError=tostring(err) else A.harvestError=nil end
    table.sort(A.staticPins,orderPins);table.sort(A.addonPins,orderPins);indexAddonPins()
end
local function renderAddonPins(view,now,changed)
    if not addonPinsAllowed() then hidePool(A.custom);A.customVisible=0;A.harvestVisible=0;A.customAt=nil;return end
    if not changed and A.customAt and now-A.customAt<150 then return end
    A.customAt=now
    local visible={}
    local x0,x1=clamp(math.floor(view.x*BUCKETS),0,BUCKETS-1),clamp(math.floor((view.x+view.w)*BUCKETS),0,BUCKETS-1)
    local y0,y1=clamp(math.floor(view.y*BUCKETS),0,BUCKETS-1),clamp(math.floor((view.y+view.w)*BUCKETS),0,BUCKETS-1)
    for by=y0,y1 do for bx=x0,x1 do
        for _,p in ipairs(A.addonBuckets[by*BUCKETS+bx] or {})do
            local x,y=project(view,p[1],p[2])
            if x and y then visible[#visible+1]={x,y,p} end
        end
    end end
    -- Cap dense HarvestMap scenes; keep markers nearest the map center.
    if #visible>450 then
        table.sort(visible,function(a,b)
            return (a[1]-SIDE/2)^2+(a[2]-SIDE/2)^2<(b[1]-SIDE/2)^2+(b[2]-SIDE/2)^2
        end)
    end
    local n=math.min(450,#visible);A.harvestVisible=0
    for i=1,n do local v=visible[i];local p=v[3]
        if p[10]=="HarvestMap" then A.harvestVisible=A.harvestVisible+1 end
        mark(A.custom,i,v[1],v[2],p[3],16,5,p[4],p[5],p[6],p[7],p[8])
    end
    hidePool(A.custom,n+1);A.customVisible=n
end
local function mapUnavailable(reason)
    hidePool(A.tiles);hidePool(A.pois);hidePool(A.moving);hidePool(A.custom);hidePool(A.circles);hidePool(A.polygons)
    A.player:SetHidden(true);A.status:SetHidden(false);A.view=nil;A.mapStatus=reason or "unavailable"
    setText(A.status,A.tr("Map unavailable","地图暂不可用").."\n"..A.mapStatus)
    A.zone:SetHidden(true);A.tileCount=0
end
local function updateMap(list)
    if not A.sv.showMap then return end
    local playerZone=GetUnitZoneIndex and GetUnitZoneIndex("player")
    if A.playerZone and playerZone and A.playerZone~=playerZone then
        A.lastMapTry=nil;invalidateMap()
    end
    if not ensureMap() then mapUnavailable("map sync");return end
    local key=currentMapKey()
    if A.mapKey~=key then
        invalidateMap()
        A.mapKey=key
    end
    A.playerZone=playerZone
    local now=GetGameTimeMilliseconds()
    -- Refresh before reading active pin objects even if the native map ID
    -- is already correct. No opening the world map or spoofing its visibility.
    refreshNativeMap(key,now)
    if currentMapKey()~=key or not DoesCurrentMapMatchMapForPlayerLocation() then
        invalidateMap();mapUnavailable("map sync");return
    end
    local px,py,heading,shown,symbolic=GetMapPlayerPosition("player")
    A.debugPosition=string.format("%s,%s shown=%s symbolic=%s",tostring(px),tostring(py),tostring(shown),tostring(symbolic))
    local precise=shown and not symbolic and posok(px,py)
    local vx,vy,vw
    if precise then vx,vy,vw=getView(px,py,A.sv.zoom)
    else vx,vy,vw=0,0,1 end
    local id=GetCurrentMapId()
    local changed=A.dirty or A.mapId~=id
    local view={x=vx,y=vy,w=vw}
    local viewChanged=changed or not A.view or A.view.x~=vx or A.view.y~=vy or A.view.w~=vw
    if viewChanged then
        if not tileControls(view)then mapUnavailable("no map tiles");return end
        A.view=view;A.mapId=id
    else view=A.view end
    A.dirty=false
    -- Tile rendering must not depend on native quest/POI enumeration.
    -- Some maps and other addons can expose incomplete pin data.
    local forcePinRefresh=changed or not A.pinAt or now-A.pinAt>=2500
    if forcePinRefresh then
        A.pinAt=now
        local ok,err=pcall(updateStaticPins)
        if not ok then A.pinError=tostring(err) else A.pinError=nil end
        local areaOK,areaErr=pcall(collectMapAreas)
        if not areaOK then A.areaError=tostring(areaErr) else A.areaError=nil end
    end
    if viewChanged or forcePinRefresh then
        local areaOK,areaErr=pcall(renderMapAreas,view)
        if not areaOK then A.areaError=tostring(areaErr);hidePool(A.circles);hidePool(A.polygons)end
    end
    local used=0
    for _,pin in ipairs(A.staticPins)do
        local x,y=project(view,pin[1],pin[2])
        if x and y then used=used+1;mark(A.pois,used,x,y,pin[3],18,6)end
    end
    hidePool(A.pois,used+1)
    renderAddonPins(view,now,viewChanged or forcePinRefresh)
    used=0
    if A.sv.showGroupPins then
        for _,tag in ipairs(list)do
            local gx,gy,_,gshown,gsymbolic=GetMapPlayerPosition(tag)
            local x,y=project(view,gx,gy)
            if gshown and not gsymbolic and x and y and IsUnitOnline(tag)then
                local icon=A.portraitPath(tag,A.sv.portrait)
                if icon then
                    used=used+1;mark(A.moving,used,x,y,icon,20,7,.8,.95,1)
                    used=used+1;mark(A.moving,used,x,y,ART.."TeamRing.dds",22,8)
                end
            end
        end
    end
    if A.sv.showWaypoint then
        local x,y=GetMapPlayerWaypoint()
        if x~=0 or y~=0 then
            local mx,my=project(view,x,y)
            if mx and my then used=used+1;mark(A.moving,used,mx,my,ART.."Waypoint.dds",23,7)end
        end
    end
    hidePool(A.moving,used+1)
    local x,y
    if precise then x,y=project(view,px,py)end
    if x and y then
        local size=math.floor(22*(1+(A.sv.pinScale/100-1)*.35)+.5)
        place(A.player,A.map,PAD+clamp(x-size/2,0,SIDE-size),PAD+clamp(y-size/2,0,SIDE-size),size,size)
        A.player:SetTextureRotation(GetPlayerCameraHeading(),.5,.5);A.player:SetHidden(false)
    else A.player:SetHidden(true)end
    local loaded=0
    for i=1,A.tileCount or 0 do
        local t=A.tiles[i]
        if not t.IsTextureLoaded or t:IsTextureLoaded() then loaded=loaded+1 end
    end
    A.loadedTiles=loaded
    A.mapStatus=loaded>0 and (precise and "ready" or "map only; no precise player position") or "loading textures"
    A.status:SetHidden(loaded>0)
    if loaded==0 then setText(A.status,A.tr("Loading map textures…","正在加载地图贴图…")) end
    A.zone:SetHidden(not A.sv.showZone);if A.sv.showZone then setText(A.zone,GetMapName())end
end
local function mapMouseUp(_,button,upInside)
    if upInside==false or not sceneOK() or not A.view then return end
    if button==MOUSE_BUTTON_INDEX_LEFT then ZO_WorldMap_ShowWorldMap()
    elseif button==MOUSE_BUTTON_INDEX_RIGHT then
        local mx,my=GetUIMousePosition()
        local l,t,r,b=A.canvas:GetLeft(),A.canvas:GetTop(),A.canvas:GetRight(),A.canvas:GetBottom()
        if r>l and b>t then
            local xx,yy=(mx-l)/(r-l),(my-t)/(b-t)
            if posok(xx,yy) and DoesCurrentMapMatchMapForPlayerLocation() then
                PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT,MAP_TYPE_LOCATION_CENTERED,A.view.x+xx*A.view.w,A.view.y+yy*A.view.w)
            end
        end
    end
end
local function build()
    local root=WM:CreateTopLevelWindow(N.."Window");A.root=root
    root:SetDimensions(M,M);root:SetDrawTier(MAP_TIER);root:SetDrawLayer(DL_CONTROLS);root:SetClampedToScreen(true);root:SetMouseEnabled(false)
    root:SetHandler("OnMoveStop",savePosition)
    local map=WM:CreateControl(nil,root,CT_CONTROL);A.map=map;map:SetDrawTier(MAP_TIER);map:SetDrawLayer(DL_CONTROLS);place(map,root,0,0,M,M)
    solid(map,PAD,PAD,SIDE,SIDE,{.015,.045,.044,1},1)
    local canvas=WM:CreateControl(nil,map,CT_CONTROL);A.canvas=canvas;canvas:SetDrawTier(MAP_TIER);canvas:SetDrawLayer(DL_CONTROLS);place(canvas,map,PAD,PAD,SIDE,SIDE)
    canvas:SetMouseEnabled(true)
    canvas:SetHandler("OnMouseUp",mapMouseUp)
    canvas:SetHandler("OnMouseWheel",function(_,delta)A.changeZoom(delta*.25)end)
    A.tiles={};A.pois={};A.moving={};A.custom={};A.cards={};A.staticPins={};A.addonPins={};A.addonBuckets={};A.circles={};A.polygons={};A.areas={}
    A.player=texture(map,PAD,PAD,22,22,ART.."PlayerArrow.dds",9);A.player:SetPixelRoundingEnabled(false)
    A.status=label(map,PAD+20,PAD+SIDE/2-24,SIDE-40,48,"ZoFontGameBold",11);setText(A.status,A.tr("Map unavailable","地图暂不可用"))
    A.zone=label(map,PAD,PAD+SIDE-21,SIDE,19,"ZoFontGameSmall",12);A.zone:SetHidden(true)
    texture(map,0,0,M,M,ART.."MapFrame.dds",13)
    makeButton(map,-70,M-22,22,22,"-",function()A.changeZoom(-.25)end)
    makeButton(map,-47,M-22,22,22,"+",function()A.changeZoom(.25)end)
    makeButton(map,-24,M-22,24,22,"M",function()ZO_WorldMap_ShowWorldMap()end)
    A.drag=backdrop(root,0,0,M,20,{.13,.28,.23,.95},{.8,.67,.37,1},30)
    local dragLabel=label(A.drag,0,0,M,20,"ZoFontGameBold",31);setText(dragLabel,A.tr("Drag to move minimap","拖动移动小地图"))
    A.drag:SetHandler("OnMouseDown",function(_,button)if button==MOUSE_BUTTON_INDEX_LEFT and not A.sv.locked then root:StartMoving()end end)
    A.drag:SetHandler("OnMouseUp",function()root:StopMovingOrResizing()end)
    applyAnchor()
end
-- Temporary native loot-history avoidance. Respect the player's HUD anchor:
-- move only while the plugin occupies its footprint, restore on hide/disable.
local function lootAnchor(c)
    if not c or not c.GetAnchor then return nil end
    local valid,p,r,rp,x,y,con=c:GetAnchor(0)
    if not valid or c:GetAnchor(1) then return nil end
    if not finite(x) or not finite(y) then return nil end
    return {p=p,r=r,rp=rp,x=x,y=y,con=con}
end
local function sameAnchor(a,b)
    return a and b and a.p==b.p and a.r==b.r and a.rp==b.rp and math.abs(a.x-b.x)<.1 and math.abs(a.y-b.y)<.1
end
local function placeLoot(c,a)
    c:ClearAnchors();c:SetAnchor(a.p,a.r,a.rp,a.x,a.y,a.con)
end
local function restoreLoot()
    local state=A.lootState
    if state then
        if sameAnchor(lootAnchor(state.c),state.applied) then placeLoot(state.c,state.original) end
        A.lootState=nil
    end
end
local function avoidLoot(show)
    local c=ZO_LootHistoryControl_Keyboard
    if not show or not A.sv.avoidLoot or not c then restoreLoot();return end
    local a=lootAnchor(c)
    if not a or a.r~=GuiRoot then restoreLoot();return end
    local state=A.lootState
    if state and not sameAnchor(a,state.applied) then A.lootState=nil;state=nil end
    local ref=c.hudElementRef or c:GetNamedChild("HUDElementRef")
    if not ref then return end
    local l,t,r,b=ref:GetLeft(),ref:GetTop(),ref:GetRight(),ref:GetBottom()
    local ml,mt,mr,mb=A.root:GetLeft(),A.root:GetTop(),A.root:GetRight(),A.root:GetBottom()
    if not finite(l) or not finite(t) or not finite(r) or not finite(b) or r<=l or b<=t then return end
    local original=state and state.original or a
    -- Recover original rectangle while currently offset. Include native fade
    -- backdrop overhang and the three map buttons at the bottom left.
    local dx,dy=a.x-original.x,a.y-original.y
    l=l-dx;r=r-dx;t=t-dy;b=b-dy
    if r<=ml or l>=mr or b<=mt or t>=mb then restoreLoot();return end
    local gap=24
    local leftShift=(ml-(A.sv.showMap and 72*A.sv.scale/100 or 0)-gap)-r
    local nx,ny=original.x+leftShift,original.y
    if l+leftShift<GuiRoot:GetLeft()+10 then
        local upShift=mt-gap-b
        if t+upShift>=GuiRoot:GetTop()+10 then nx,ny=original.x,original.y+upShift
        else restoreLoot();return end
    end
    local target={p=original.p,r=original.r,rp=original.rp,x=nx,y=ny,con=original.con}
    if not sameAnchor(a,target) then placeLoot(c,target) end
    A.lootState={c=c,original=original,applied=target}
end

function A.update(force)
    if not A.root then return end
    local show=sceneOK() and (A.sv.showMap or (A.sv.showTeam and GetGroupSize()>1)) 
    A.root:SetHidden(not show)
    if not show then
        if ZO_WorldMap_IsWorldMapShowing() and A.active then
            local ok,err=pcall(captureVisibleMap);if not ok then A.captureError=tostring(err)end
        end
        restoreLoot();A.view=nil;A.dirty=true;A.groupAt=nil;return
    end
    local now=GetGameTimeMilliseconds()
    if force or not A.groupAt or now-A.groupAt>=150 then
        A.groupAt=now;A.groupCache=groupList();layoutGroup(A.groupCache)
    end
    if force or not A.lootAt or now-A.lootAt>=250 then
        A.lootAt=now;avoidLoot(show)
    end
    -- Report an actual API failure rather than leaving the previous blank
    -- frame. Keep party/loot layout alive even if map data temporarily fails.
    local ok,err=pcall(updateMap,A.groupCache or {})
    if not ok then
        A.mapError=tostring(err)
        if A.tileCount and A.tileCount>0 and A.view then
            -- Optional marker APIs must not erase a successfully rendered map.
            hidePool(A.pois);hidePool(A.moving);hidePool(A.custom);hidePool(A.circles);hidePool(A.polygons);A.player:SetHidden(true)
            A.mapStatus="map rendered; marker API error"
        else mapUnavailable("API error: /czminimap debug") end
    else A.mapError=nil end
end
local function loaded(_,name)
    if name~=N then return end
    EM:UnregisterForEvent(N,EVENT_ADD_ON_LOADED)
    A.zh=string.sub(GetCVar("language.2") or "en",1,2)=="zh"
    A.sv=ZO_SavedVars:NewAccountWide("CZMiniMap_Saved",1,nil,A.defaults,GetWorldName())
    A.sv.zoom=clamp(tonumber(A.sv.zoom) or A.defaults.zoom,ZOOM_MIN,ZOOM_MAX)
    A.sv.scale=clamp(tonumber(A.sv.scale) or 100,60,150)
    A.sv.pinScale=clamp(tonumber(A.sv.pinScale) or A.defaults.pinScale,PIN_MIN,PIN_MAX)
    if LibGroupCombatStats and LibGroupCombatStats.RegisterAddon then
        -- Empty request is receive-only. Explicit opt-in shares ULT using the
        -- library's normal documented protocol, never map pings or new IDs.
        A.lgcs=LibGroupCombatStats.RegisterAddon(N,A.sv.shareUltimate and {"ULT"} or {})
    end
    build();A.root:SetHidden(true)
    if A.settings then A.settings()end
    SLASH_COMMANDS["/czminimap"]=function(arg)
        if arg=="unlock" then A.sv.locked=false;A.apply()
        elseif arg=="lock" then A.sv.locked=true;A.apply()
        elseif arg=="reset" then A.sv.x=4;A.sv.y=4;A.sv.scale=100;A.sv.zoom=A.defaults.zoom;A.sv.pinScale=A.defaults.pinScale;A.apply()
        elseif arg=="toggle" then A.sv.enable=not A.sv.enable;A.apply()
        elseif arg=="debug" then
            d("CZ MiniMap 1.0.0: "..tostring(A.mapStatus).." | map="..tostring(GetCurrentMapId()).." | "..tostring(A.debugPosition))
            d("Map context: "..tostring(A.mapKey).." | native="..tostring(A.nativeMapKey).." | pending="..tostring(A.mapNeedsSync))
            d("Tiles: "..tostring(A.debugTiles).." | "..tostring(A.loadedTiles).."/"..tostring(A.tileCount).." | "..tostring(A.debugTexture))
            if A.mapError then d("Map error: "..A.mapError) end
            if A.pinError then d("Pin error: "..A.pinError) end
            d("Addon pins: "..tostring(#(A.addonPins or {})).." | visible="..tostring(A.customVisible))
            if A.customError then d("Addon pin error: "..A.customError) end
            d("HarvestMap: "..tostring(A.harvestState).." | "..tostring(A.harvestCount).." total | unknown="..tostring(A.harvestUnknown).." | visible="..tostring(A.harvestVisible))
            if A.harvestError then d("HarvestMap error: "..A.harvestError) end
            d("Search areas: "..tostring(#(A.areas or {})).." | visible="..tostring(A.areaVisible))
            if A.areaError then d("Search area error: "..A.areaError)end
            if A.locationError then d("Location error: "..A.locationError) end
            if A.captureError then d("Capture error: "..A.captureError) end
            d("Native markers: "..tostring(#(A.staticPins or {})).." | captured="..tostring(A.fullMapSnapshot and #A.fullMapSnapshot.custom or 0))
            for i,c in ipairs(A.cards)do
                if i<=#(A.groupCache or {}) then d("Group "..i.." health="..tostring(c.healthDebug).." ultimate="..tostring(c.ultDebug))end
            end
            if A.callbackError then d("Map callback error: "..A.callbackError) end
            A.dirty=true

        else d(A.tr("CZ MiniMap: /czminimap unlock | lock | reset | toggle","CZ 小地图：/czminimap unlock 解锁 | lock 锁定 | reset 重置 | toggle 开关"))end
    end
    EM:RegisterForUpdate(N,16,function()A.update(false)end)
    if EVENT_POWER_UPDATE then EM:RegisterForEvent(N.."GroupPower",EVENT_POWER_UPDATE,capturePower)end
    EM:RegisterForEvent(N,EVENT_PLAYER_ACTIVATED,function()
        A.active=true;A.lastMapTry=nil;invalidateMap();A.update(true)
    end)
    EM:RegisterForEvent(N,EVENT_PLAYER_DEACTIVATED,function()
        A.active=false;A.powerCache={};invalidateMap();restoreLoot();A.root:SetHidden(true)
    end)
    if EVENT_ZONE_CHANGED then
        EM:RegisterForEvent(N,EVENT_ZONE_CHANGED,function()
            -- Ordinary named subzones on the same map need no forced refresh.
            -- The next HUD update also detects actual floor/map ID changes.
            if A.active and not ZO_WorldMap_IsWorldMapShowing()
                and (A.mapKey~=currentMapKey() or not DoesCurrentMapMatchMapForPlayerLocation()
                    or (GetUnitZoneIndex and A.playerZone and A.playerZone~=GetUnitZoneIndex("player"))) then
                A.lastMapTry=nil;invalidateMap()
            end
        end)
    end
end
EM:RegisterForEvent(N,EVENT_ADD_ON_LOADED,loaded)
