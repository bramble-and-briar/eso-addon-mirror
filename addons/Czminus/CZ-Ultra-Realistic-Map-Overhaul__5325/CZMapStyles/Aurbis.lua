-- Decorative Aurbis satellite theme. Native navigation/hit-testing remains
-- unchanged. Only the native mouseover texture alpha is temporarily hidden;
-- a matching custom highlight is selected from GetMapMouseoverInfo.
local A=CZMapStyles
local C={}
A.aurbis=C
local ROOT="CZMapStyles/art/"
local TAU=math.pi*2
local CROP=.68
local UPDATE="CZMapStylesAurbisMotion"
local function backgroundFile()
    return A.saved.aurbisBackground=="bright" and "aurbis_background_bright.dds" or "aurbis_background.dds"
end
function C.applyBackground()
    if not C.background then return end
    local file=backgroundFile()
    if C.backgroundFile==file then return end
    C.background:SetTexture(ROOT..file)
    C.background:SetAddressMode(TEX_MODE_WRAP)
    C.background:SetAutoAdjustWrappedCoords(false)
    local u,v=C.scrollU or .16,C.scrollV or .16
    C.background:SetTextureCoords(u,u+CROP,v,v+CROP)
    C.backgroundFile=file
end
-- The original globe and realm art stay exactly as shipped. The approved
-- neutral surface uses four aligned 2048 DDS tiles, and the former original
-- shadow is a *separate* four-tile layer. The original foreground underneath
-- is only visible outside the opaque correction (rim and seven realms)
-- or at the exact Original-light endpoint.
function C.applyForeground()
    if not C.foreground then return end
    local file=A.terrainVariant().globe
    if C.foregroundFile~=file then
        C.foreground:SetTexture(ROOT..file);C.foregroundFile=file
    end
    if C.surfaceParts and C.surfaceFile~=file then
        local stem=file:gsub("%.dds$","")
        for i=1,4 do
            C.surfaceParts[i]:SetTexture(ROOT..stem.."_surface_"..(i-1)..".dds")
            C.originalShadeParts[i]:SetTexture(ROOT..stem.."_originalshade_"..(i-1)..".dds")
        end
        C.surfaceFile=file
    end
end
function C.layoutSurface()
    if not C.surfaceParts or not C.root then return end
    local w,h=C.root:GetWidth(),C.root:GetHeight()
    if w<=1 or h<=1 or (w==C.surfaceWidth and h==C.surfaceHeight) then return end
    C.surfaceWidth,C.surfaceHeight=w,h
    for i=1,4 do
        local x=(.21875+((i-1)%2)*.28125)*w
        local y=(.21875+math.floor((i-1)/2)*.28125)*h
        for _,v in ipairs({C.surfaceParts[i],C.originalShadeParts[i]}) do
            v:SetAnchor(TOPLEFT,C.root,TOPLEFT,x,y)
            v:SetDimensions(w*.28125,h*.28125)
        end
    end
end
function C.setNeutralMix(mix)
    if not C.surfaceParts then return end
    mix=math.max(0,math.min(1,mix or 0))
    if C.neutralMix==mix then return end
    C.neutralMix=mix
    -- Keep the same neutral surface constant for all dynamic phases.
    -- Fade only the independently reconstructed original-light mask;
    -- at zero use the untouched source instead of a lossy reconstruction.
    local visible=mix>.0005
    local shadeAlpha=1-mix
    for i=1,4 do
        local b,s=C.surfaceParts[i],C.originalShadeParts[i]
        b:SetHidden(not visible)
        s:SetHidden(not visible or shadeAlpha<=.0005)
        if visible then s:SetAlpha(shadeAlpha) end
    end
end
local function clamp(v) return math.max(0,math.min(1,v)) end
local function smooth(v) v=clamp(v);return v*v*(3-2*v) end
local seed=1
local function random()
    seed=(seed*16807)%2147483647
    return seed/2147483647
end
-- Original native target centers, in normalized Aurbis map coordinates.
local centers={{.301,.206},{.693,.210},{.167,.359},{.136,.560},{.368,.825},{.723,.787},{.838,.652}}
-- Normalized highlight crop sizes are generated from the final artwork.
local hoverRects={
    -- HOVER_RECT_START
    {0.3007812500,0.2060546875,0.125000,0.125000},
    {0.6928710938,0.2099609375,0.125000,0.125000},
    {0.1669921875,0.3588867188,0.125000,0.125000},
    {0.1362304688,0.5600585938,0.125000,0.125000},
    {0.3681640625,0.8251953125,0.125000,0.125000},
    {0.7231445312,0.7871093750,0.125000,0.125000},
    {0.8378906250,0.6518554688,0.125000,0.125000},
    -- HOVER_RECT_END
}
local function layer(name,file,parent,tier,drawLayer,level)
    local c=WINDOW_MANAGER:CreateControl(name,parent,CT_TEXTURE)
    c:SetTexture(ROOT..file)
    c:SetDrawTier(tier);c:SetDrawLayer(drawLayer);c:SetDrawLevel(level)
    c:SetMouseEnabled(false);c:SetPixelRoundingEnabled(false)
    return c
end
local function place(c,cx,cy,w,h)
    local W,H=C.root:GetWidth(),C.root:GetHeight()
    local x,y=(cx-w*.5)*W,(cy-h*.5)*H
    local sw,sh=w*W,h*H
    if c.czX~=x or c.czY~=y then
        c:SetAnchor(TOPLEFT,C.root,TOPLEFT,x,y);c.czX,c.czY=x,y
    end
    if c.czW~=sw or c.czH~=sh then
        c:SetDimensions(sw,sh);c.czW,c.czH=sw,sh
    end
end
local function moveBackground(t)
    C.epoch=C.epoch or t
    local elapsed=C.starElapsed or 0
    if C.starTick then elapsed=elapsed+math.min(.25,math.max(0,t-C.starTick)) end
    C.starTick=t;C.starElapsed=elapsed
    -- Scroll in fixed screen-space, not rotation about the globe.
    -- Continuous downward translation plus a gentle lateral bow.
    local u=(.16+.075*(1-math.cos(TAU*elapsed/600)))%1
    local v=(.16-elapsed*.0010)%1
    C.background:SetTextureCoords(u,u+CROP,v,v+CROP)
    C.scrollU,C.scrollV=u,v
end
local function cancelMeteor()
    C.flight=nil
    if C.meteor then C.meteor:SetHidden(true) end
end
local function makePath()
    -- Pick an exact pre-rendered heading and a line passing outside the
    -- globe. Intersect with the map square, then extend beyond its edges.
    -- The baked sprite always points in the direction of travel.
    for _=1,20 do
        local heading=math.floor(random()*16)
        local angle=heading*TAU/16
        local dx,dy=math.cos(angle),math.sin(angle)
        local offset=(.285+random()*.055)*(random()<.5 and -1 or 1)
        local bx,by=.5-dy*offset,.5+dx*offset
        local lo,hi=-100,100
        if math.abs(dx)>1e-8 then
            local t0,t1=(0-bx)/dx,(1-bx)/dx
            lo=math.max(lo,math.min(t0,t1));hi=math.min(hi,math.max(t0,t1))
        end
        if math.abs(dy)>1e-8 then
            local t0,t1=(0-by)/dy,(1-by)/dy
            lo=math.max(lo,math.min(t0,t1));hi=math.min(hi,math.max(t0,t1))
        end
        if hi-lo>=.72 then
            local side=.077+random()*.022
            lo=lo-side*.75;hi=hi+side*.75
            return {heading=heading,x0=bx+lo*dx,y0=by+lo*dy,x1=bx+hi*dx,y1=by+hi*dy,
                duration=(hi-lo)/(.28+random()*.11),side=side,brightness=.62+random()*.29}
        end
    end
    return {heading=0,x0=-.07,y0=.13,x1=1.07,y1=.13,duration=3.7,side=.085,brightness=.8}
end
local function renderMeteor(t)
    if not C.nextAt then C.nextAt=t+3+random()*4 end
    if not C.flight and t>=C.nextAt then
        C.flight=makePath();C.flight.start=t
    end
    local f=C.flight
    if not f then return end
    local q=(t-f.start)/f.duration
    if q>=1 then cancelMeteor();C.nextAt=t+10+random()*16;return end
    local x=f.x0+(f.x1-f.x0)*q
    local y=f.y0+(f.y1-f.y0)*q
    local size=f.side
    -- Clip sprite bounds against the displayed map rectangle instead of
    -- relying on parent clipping or rotating an on-screen quad.
    local l,t0=x-size*.5,y-size*.5
    local r,b=l+size,t0+size
    local cl,ct,cr,cb=math.max(0,l),math.max(0,t0),math.min(1,r),math.min(1,b)
    if cr<=cl or cb<=ct then C.meteor:SetHidden(true);return end
    local W,H=C.root:GetWidth(),C.root:GetHeight()
    if W<=1 or H<=1 then return end
    local col,row=f.heading%4,math.floor(f.heading/4)
    local inset=.5/1024
    local cell=.25-2*inset
    local u0,v0=col*.25+inset,row*.25+inset
    C.meteor:SetTextureCoords(u0+cell*(cl-l)/size,u0+cell*(cr-l)/size,
        v0+cell*(ct-t0)/size,v0+cell*(cb-t0)/size)
    C.meteor:SetAnchor(TOPLEFT,C.root,TOPLEFT,cl*W,ct*H)
    C.meteor:SetDimensions((cr-cl)*W,(cb-ct)*H)
    C.meteor:SetAlpha(f.brightness)
    C.meteor:SetHidden(false)
end
local function cloudFrame(c,i)
    if c.czFrame==i then return end
    c:SetAlpha(0)
    local col,row=i%8,math.floor(i/8)
    local inset=.5/2048
    c:SetTextureCoords(col*.125+inset,(col+1)*.125-inset,row*.125+inset,(row+1)*.125-inset)
    c.czFrame=i
end
local function renderClouds(t)
    C.cloudEpoch=C.cloudEpoch or t
    local phase=(t-C.cloudEpoch)*(64/80)
    local step=math.floor(phase)
    local blend=phase-step
    local current=step%2+1
    local frames={}
    frames[current]=step%64;frames[3-current]=(step+1)%64
    local top=(current==2) and 1-blend or blend
    local gain=A.saved.cloudOpacity/100
    local alphaTop=top*gain
    local alphaBottom=clamp((1-top)*gain/(1-.36*alphaTop))
    local alphas={alphaBottom,alphaTop}
    for i,c in ipairs(C.clouds) do
        place(c,.505,.510,.516,.516)
        cloudFrame(c,frames[i]);c:SetAlpha(alphas[i])
        if c.czCloudHidden~=false then c:SetHidden(false);c.czCloudHidden=false end
    end
end
local function hideClouds()
    if C.clouds then for _,c in ipairs(C.clouds) do
        if c.czCloudHidden~=true then c:SetHidden(true);c.czCloudHidden=true end
    end end
end
local function restoreNative()
    if C.nativeBlob and C.nativeAlpha~=nil then
        -- Do not overwrite another add-on's intervening alpha change.
        if C.nativeBlob:GetAlpha()==0 then C.nativeBlob:SetAlpha(C.nativeAlpha) end
        C.nativeAlpha=nil
    end
end
local function suppressNative()
    if not C.nativeBlob then return end
    if C.nativeAlpha==nil then C.nativeAlpha=C.nativeBlob:GetAlpha() end
    if C.nativeBlob:GetAlpha()~=0 then C.nativeBlob:SetAlpha(0) end
end
local function nativeTarget()
    if not ZO_WorldMap_IsMouseOverMap() then return nil end
    local x,y=NormalizeMousePositionToControl(ZO_WorldMapContainer)
    if type(x)~="number" or type(y)~="number" or x<0 or x>1 or y<0 or y>1 then return nil end
    local _,file,w,h,bx,by,id=GetMapMouseoverInfo(x,y)
    if not file or file=="" then return nil end
    if id==27 then return 1 end
    -- Use native blob bounds when they identify a region. For a large
    -- texture rectangle fall back to native mouse hit location.
    local X,Y=x,y
    if type(w)=="number" and type(h)=="number" and type(bx)=="number" and type(by)=="number" and w<.32 and h<.32 then
        X,Y=bx+w*.5,by+h*.5
    end
    local best,dist=nil,math.huge
    for i,v in ipairs(centers) do
        local d=(X-v[1])^2+(Y-v[2])^2
        if d<dist then best,dist=i+1,d end
    end
    if dist<.18^2 then return best end
    if (x-.505)^2+(y-.510)^2<.27^2 then return 1 end
    return nil
end
local function renderHover(t)
    if not C.lastHoverPoll or t-C.lastHoverPoll>=.035 then
        C.lastHoverPoll=t
        -- Native auto-navigation highlight, if active, remains untouched.
        if WORLD_MAP_MANAGER:IsAutoNavigating() then
            restoreNative();C.hoverTarget=nil
        else
            suppressNative();C.hoverTarget=nativeTarget()
        end
    end
    local dt=math.min(.08,math.max(0,t-(C.lastHoverTick or t)))
    C.lastHoverTick=t
    for i,c in ipairs(C.hovers) do
        local target=C.hoverTarget==i and .86 or 0
        local a=c.czHoverAlpha or 0
        if i>1 then local box=hoverRects[i-1];place(c,box[1],box[2],box[3],box[4]) end
        if a<target then a=math.min(target,a+dt*5.0)
        elseif a>target then a=math.max(target,a-dt*5.0) end
        if c.czHoverAlpha~=a then c:SetAlpha(a);c.czHoverAlpha=a end
        local hidden=a<=.001
        if c.czHoverHidden~=hidden then c:SetHidden(hidden);c.czHoverHidden=hidden end
    end
end
local function render(t)
    C.ticks=(C.ticks or 0)+1;C.lastTick=t
    if not A.aurbisActive or A.mapKind()~="aurbis" then C.hide();return end
    C.layoutSurface()
    if A.saved.fx then
        if A.saved.stars then moveBackground(t)
        else C.starTick=nil;if not C.scrollU then moveBackground(t) end end
        if A.saved.meteors then renderMeteor(t) else cancelMeteor();C.nextAt=nil end
        if A.saved.clouds and A.saved.aurbisClouds then renderClouds(t) else hideClouds() end
    else
        cancelMeteor();hideClouds();C.nextAt=nil;C.starTick=nil
        if not C.scrollU then moveBackground(t) end
    end
    renderHover(t)
end
function C.refresh()
    if not C.root then return end
    if not A.aurbisActive or A.mapKind()~="aurbis" then C.hide();return end
    C.applyBackground()
    C.applyForeground()
    C.layoutSurface()
    if not C.running then
        C.running=true
        C.nextAt=nil;C.lastHoverTick=nil;C.lastHoverPoll=nil
        local function tick() render(GetFrameTimeMilliseconds()/1000) end
        tick()
        EVENT_MANAGER:RegisterForUpdate(UPDATE,16,tick)
    end
end
function C.prepareSurface()
    if C.surfaceParts or not C.foreground or not C.root then return end
    local root=C.root
    local tier,drawLayer,level=C.foreground:GetDrawTier(),C.foreground:GetDrawLayer(),C.foreground:GetDrawLevel()
    local stem=C.foregroundFile:gsub("%.dds$","")
    C.surfaceParts,C.originalShadeParts={},{}
    -- Draw all neutral tiles before their corresponding light masks,
    -- below the existing moving atmosphere and hover controls.
    for i=1,4 do
        C.surfaceParts[i]=layer("CZMapStylesAurbisSurface"..i,stem.."_surface_"..(i-1)..".dds",root,tier,drawLayer,level)
        C.surfaceParts[i]:SetHidden(true)
    end
    for i=1,4 do
        C.originalShadeParts[i]=layer("CZMapStylesAurbisOrigShade"..i,stem.."_originalshade_"..(i-1)..".dds",root,tier,drawLayer,level)
        C.originalShadeParts[i]:SetAlpha(0);C.originalShadeParts[i]:SetHidden(true)
    end
    C.surfaceFile=C.foregroundFile;C.neutralMix=0
    C.layoutSurface()
end
function C.show(parent,tile,style)
    local tier,drawLayer,level=tile:GetDrawTier(),tile:GetDrawLayer(),tile:GetDrawLevel()+1
    if not C.root then
        local root=WINDOW_MANAGER:CreateControl("CZMapStylesAurbis",parent,CT_CONTROL)
        C.root=root;A.aurbisRoot=root
        root:SetAnchorFill(parent)
        root:SetDrawTier(tier);root:SetDrawLayer(drawLayer);root:SetDrawLevel(level)
        root:SetMouseEnabled(false);root:SetHidden(true)
        C.backgroundFile=backgroundFile()
        C.background=layer("CZMapStylesAurbisStars",C.backgroundFile,root,tier,drawLayer,level)
        C.background:SetAnchorFill(root)
        C.background:SetAddressMode(TEX_MODE_WRAP);C.background:SetAutoAdjustWrappedCoords(false)
        C.background:SetTextureCoords(.16,.84,.16,.84)
        C.meteor=layer("CZMapStylesAurbisMeteor","fx/meteor_directions.dds",root,tier,drawLayer,level)
        C.meteor:SetHidden(true)
        C.foregroundFile=A.terrainVariant().globe
        C.foreground=layer("CZMapStylesAurbisGlobe",C.foregroundFile,root,tier,drawLayer,level)
        C.foreground:SetAnchorFill(root)
        C.clouds={}
        for i=1,2 do
            C.clouds[i]=layer("CZMapStylesAurbisCloud"..i,"fx/globe_cloud_atlas.dds",root,tier,drawLayer,level+1)
            C.clouds[i]:SetHidden(true);C.clouds[i].czCloudHidden=true
        end
        C.hovers={}
        C.hovers[1]=layer("CZMapStylesAurbisHoverTamriel","fx/hover_tamriel.dds",root,tier,drawLayer,level)
        C.hovers[1]:SetAnchorFill(root)
        for i=1,7 do C.hovers[i+1]=layer("CZMapStylesAurbisHover"..i,"fx/hover_"..(i-1)..".dds",root,tier,drawLayer,level) end
        for _,c in ipairs(C.hovers) do c:SetDrawLevel(level+2);c:SetAlpha(0);c:SetHidden(true);c.czHoverAlpha=0;c.czHoverHidden=true end
        C.nativeBlob=parent:GetNamedChild("MouseoverBlob")
        seed=((math.abs(GetTimeStamp())+math.abs(GetFrameTimeMilliseconds())*31)%2147483646)+1
    end
    C.root:SetHidden(false);C.refresh()
end
function C.hide()
    if not C.running and not C.nativeAlpha and (not C.root or C.root:IsHidden()) then A.aurbisActive=false;return end
    C.running=false;A.aurbisActive=false
    restoreNative()
    if C.root then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE)
        cancelMeteor();hideClouds()
        for _,c in ipairs(C.hovers) do c:SetAlpha(0);c.czHoverAlpha=0;c:SetHidden(true);c.czHoverHidden=true end
        C.root:SetHidden(true)
    end
    C.nextAt=nil;C.hoverTarget=nil;C.lastHoverTick=nil;C.lastHoverPoll=nil;C.starTick=nil
end
