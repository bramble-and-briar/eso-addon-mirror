-- Original visual-only UI layers. No combat, weather, movement or map API writes.
local A = CZMapStyles
local E = { running = false, count = 0 }
A.effects = E
local ART = "CZMapStyles/art/fx/"
local TAU = math.pi * 2
local SIDE = 1024
local SCALE_HANDLER = "CZMapStylesFXScale"
local UPDATE = "CZMapStylesTamrielMotion"
local DRAGON_UPDATE = "CZMapStylesDragonMotion"
local function clamp(x) return math.max(0, math.min(1, x)) end
local function smooth(x) x = clamp(x); return x*x*(3-2*x) end
local function pulse(x) return .5 + .5*math.sin(x) end
local function show(c,a)
    a=clamp(a)
    local hidden=a<=.002
    if c.czHidden~=hidden then
        c:SetHidden(hidden)
        c.czHidden=hidden
    end
    if not hidden and (not c.czAlpha or math.abs(a-c.czAlpha)>.001) then
        c:SetAlpha(a)
        c.czAlpha=a
    end
end
local function texture(name)
    E.count = E.count + 1
    local c = WINDOW_MANAGER:CreateControl("CZMapStylesFX"..E.count, E.root, CT_TEXTURE)
    c:SetTexture(ART..name..".dds")
    c:SetDrawTier(E.tier)
    c:SetDrawLayer(E.layer)
    c:SetDrawLevel(E.level)
    c:SetMouseEnabled(false)
    c:SetPixelRoundingEnabled(false)
    c:SetHidden(true)
    c.czHidden=true
    return c
end
local function place(c,x,y,w,h)
    -- All child geometry is in a fixed 1024x1024 map-space canvas.
    -- Native pan moves the canvas center, native zoom scales it once.
    -- Updating an existing anchor avoids ClearAnchors/relayout flicker.
    local lx,ly=(x-w/2)*SIDE,(y-h/2)*SIDE
    local sw,sh=w*SIDE,h*SIDE
    if lx<-.001 or ly<-.001 or lx+sw>SIDE+.001 or ly+sh>SIDE+.001 then
        show(c,0);return false
    end
    lx,ly=math.max(0,lx),math.max(0,ly)
    sw,sh=math.min(sw,SIDE-lx),math.min(sh,SIDE-ly)
    if c.czX~=lx or c.czY~=ly then
        c:SetAnchor(TOPLEFT,E.root,TOPLEFT,lx,ly)
        c.czX,c.czY=lx,ly
    end
    if c.czW~=sw or c.czH~=sh then
        c:SetDimensions(sw,sh)
        c.czW,c.czH=sw,sh
    end
    return true
end
local function atlasFrame(c,i,atlasSize,grid)
    if c.czFrame==i then return end
    grid=grid or 4
    local x,y=i%grid,math.floor(i/grid)
    local inset=.5/(atlasSize or 2048)
    c:SetTextureCoords(x/grid+inset,(x+1)/grid-inset,y/grid+inset,(y+1)/grid-inset)
    c.czFrame=i
end
-- For the ash filament controls keep alpha zero (not hidden) at the
-- endpoints. No per-tick visibility toggles or frame/texture changes.
local function continuous(c,a,enabled)
    if not enabled then show(c,0);return end
    a=clamp(a)
    if not c.czAlpha or math.abs(a-c.czAlpha)>.001 or a==0 then
        c:SetAlpha(a);c.czAlpha=a
    end
    if c.czHidden then c:SetHidden(false);c.czHidden=false end
end
local function syncGeometry()
    if not E.running then return end
    -- ESO's world-map container is square; its width changes continuously
    -- during zoom. The named rect-width handler runs as layout changes.
    local w=ZO_WorldMapContainer:GetWidth()
    if w>1 then
        local scale=w/SIDE
        if E.scale~=scale then E.root:SetScale(scale);E.scale=scale end
    end
end
local function full(c)
    c:ClearAnchors()
    c:SetAnchorFill(E.root)
end
-- Two wrapped spans per axis, expressed entirely in legal 0..1 UVs.
-- Avoids relying on texture wrap behavior in the live client.
local function cloudSpans(offset)
    return {{0,1-offset,offset,1},{1-offset,offset,0,offset}}
end
local function renderClouds(t)
    local s=A.saved
    if not s.clouds or not s.tamrielClouds then
        for _,bank in ipairs(E.cloudBanks) do
            for _,c in ipairs(bank) do show(c,0) end
        end
        return
    end
    -- The same east-southeast wind and map-space geometry as 1.2.4.
    -- Weather formations grow, shear and dissipate across 16 coherent
    -- pre-rendered keyframes. Alpha crossfades continuously; frame
    -- slots are reassigned only after clearing opacity.
    local u=(.23-t*.0024)%1
    local v=(.37-t*.0008)%1
    local xs,ys=cloudSpans(u),cloudSpans(v)
    local phase=t*16/72
    local step=math.floor(phase)
    local blend=smooth(phase-step)
    local current=step%2+1
    local frames,alphas={},{}
    frames[current]=step%16
    frames[3-current]=(step+1)%16
    local top=current==2 and 1-blend or blend
    local gain=s.cloudOpacity/100
    alphas[2]=top*gain
    alphas[1]=clamp((1-top)*gain/(1-.28*alphas[2]))
    for j,bank in ipairs(E.cloudBanks) do
        local f=frames[j]
        local col,row=f%4,math.floor(f/4)
        local inset=.5/2048
        local cell=.25-2*inset
        local left,upper=col*.25+inset,row*.25+inset
        local i=0
        for _,y in ipairs(ys) do for _,x in ipairs(xs) do
            i=i+1
            local c=bank[i]
            if c.czWeatherFrame~=f then
                c:SetAlpha(0);c.czAlpha=0;c.czWeatherFrame=f
            end
            if x[2]>.0001 and y[2]>.0001 and place(c,x[1]+x[2]/2,y[1]+y[2]/2,x[2],y[2]) then
                c:SetTextureCoords(left+x[3]*cell,left+x[4]*cell,upper+y[3]*cell,upper+y[4]*cell)
                continuous(c,alphas[j],true)
            else show(c,0) end
        end end
    end
    E.cloudU,E.cloudV,E.cloudMorph=u,v,phase%16
end
-- Single bronze dragon. Restore the original rendered silhouette and
-- avoid the exaggerated asymmetric deformation in the experimental build.
-- Three broad patrol paths share the same endpoint tangent and curvature.
local BASE_SPEED=.0066
local LEGACY_POSES=120 -- 40 original poses, 2 new complete in-betweens each
local CALM_POSES=192 -- 48 original poses, 3 new complete in-betweens each
local routes={
    {{0.525,0.604},{0.559,0.614},{0.580,0.638},{0.578,0.669},{0.559,0.696},{0.570,0.727},{0.580,0.765},{0.556,0.792},{0.528,0.775},{0.510,0.748},{0.499,0.711},{0.470,0.683},{0.458,0.653},{0.478,0.626}},
    {{0.525,0.604},{0.559,0.614},{0.580,0.638},{0.584,0.670},{0.576,0.704},{0.589,0.737},{0.593,0.769},{0.569,0.799},{0.538,0.782},{0.516,0.752},{0.508,0.713},{0.485,0.686},{0.462,0.655},{0.478,0.626}},
    {{0.525,0.604},{0.559,0.614},{0.580,0.638},{0.570,0.667},{0.547,0.694},{0.554,0.727},{0.565,0.765},{0.543,0.785},{0.515,0.767},{0.500,0.737},{0.489,0.708},{0.462,0.684},{0.451,0.653},{0.478,0.626}},
}
local routeSequence={1,2,1,3,2,3}

local function spline(points,u)
    local n=#points
    u=u%n
    local k=math.floor(u)
    local t=u-k
    local tt,ttt=t*t,t*t*t
    local p0,p1,p2,p3=points[(k-1)%n+1],points[k+1],points[(k+1)%n+1],points[(k+2)%n+1]
    local function axis(i)
        local v0,v1,v2,v3=p0[i],p1[i],p2[i],p3[i]
        local x=((1-t)^3*v0+(3*ttt-6*tt+4)*v1+(-3*ttt+3*tt+3*t+1)*v2+ttt*v3)/6
        local dx=(-3*(1-t)^2*v0+(9*tt-12*t)*v1+(-9*tt+6*t+3)*v2+3*tt*v3)/6
        local ddx=(6*(1-t)*v0+(18*t-12)*v1+(-18*t+6)*v2+6*t*v3)/6
        return x,dx,ddx
    end
    local x,dx,ddx=axis(1)
    local y,dy,ddy=axis(2)
    return x,y,dx,dy,ddx,ddy
end
local function buildTrack(points)
    local n=#points*48
    local arc={0}
    local prevX,prevY=spline(points,0)
    local length=0
    for i=1,n do
        local x,y=spline(points,i/48)
        length=length+math.sqrt((x-prevX)^2+(y-prevY)^2)
        arc[i+1]=length
        prevX,prevY=x,y
    end
    return {points=points,arc=arc,length=length,n=n}
end
local function initTracks(d)
    d.tracks={}
    for i,route in ipairs(routes) do d.tracks[i]=buildTrack(route) end
    d.totalLength=0
    for _,i in ipairs(routeSequence) do d.totalLength=d.totalLength+d.tracks[i].length end
    d.offset=0
end
local function distanceAt(t)
    return BASE_SPEED*(t+.05*(1-math.cos(t*.16))/.16)
end
local function sampleTrack(d,s)
    local target=(s+d.offset)%d.totalLength
    local routeId,track
    for _,i in ipairs(routeSequence) do
        track=d.tracks[i];routeId=i
        if target<track.length then break end
        target=target-track.length
    end
    local lo,hi=1,track.n+1
    while hi-lo>1 do
        local mid=math.floor((lo+hi)/2)
        if track.arc[mid]<=target then lo=mid else hi=mid end
    end
    local mix=(target-track.arc[lo])/math.max(1e-9,track.arc[hi]-track.arc[lo])
    local x,y,dx,dy,ddx,ddy=spline(track.points,(lo-1+mix)/48)
    return x,y,dx,dy,ddx,ddy,routeId
end
-- Keep the exact individual 256px textures from the accepted 1.3.8.
-- The 1.3.9 full-size atlas may select an excessively coarse mip in ESO.
-- Instead, all pose controls are resident with zero alpha when inactive.
-- Never hide/show or swap a DDS for a wingbeat; update opacity only.
local function showDragonFrame(c,alpha)
    alpha=clamp(alpha)
    if c.czAlpha~=alpha then c:SetAlpha(alpha);c.czAlpha=alpha end
end
local function hideDragon()
    if E.dragon then
        local d=E.dragon
        for i in pairs(d.active) do
            local pair=d.pairs[i];showDragonFrame(pair[1],0);showDragonFrame(pair[2],0)
        end
        d.active={};d.activeNow=false;d.heading=nil
    end
    E.dragonActiveIndices={};E.dragonActive=false
end
local function orientDragon(c,cs,sn,width,shear)
    local a=.64/width
    local b=.64
    local function vertex(id,px,py)
        local right=cs*px+sn*py
        local down=-sn*px+cs*py
        c:SetVertexUV(id,.5+a*right,.5+b*(down+shear*right))
    end
    vertex(VERTEX_POINTS_TOPLEFT,-.5,-.5)
    vertex(VERTEX_POINTS_TOPRIGHT,.5,-.5)
    vertex(VERTEX_POINTS_BOTTOMLEFT,-.5,.5)
    vertex(VERTEX_POINTS_BOTTOMRIGHT,.5,.5)
end
local function ensureDragonBank(d,legacy)
    local prefix=legacy and "dragon" or "calm"
    if d.banks[prefix] then return end
    local count=legacy and LEGACY_POSES or CALM_POSES
    local factor=legacy and 3 or 4
    local base=legacy and 0 or LEGACY_POSES
    local function name(kind,i)
        local original=math.floor(i/factor)
        local mid=i%factor
        local stem=string.format("%s_%s_%02d",prefix,kind,original)
        return mid==0 and stem or (stem.."_mid"..mid)
    end
    for i=1,count do
        local c=texture(name("shadow",i-1))
        c:SetAddressMode(TEX_MODE_CLAMP);c:SetColor(.24,.24,.24,1)
        c:SetAlpha(0);c.czAlpha=0;c:SetHidden(false);c.czHidden=false
        d.pairs[base+i]={c}
    end
    for i=1,count do
        local c=texture(name("pose",i-1))
        c:SetAddressMode(TEX_MODE_CLAMP);c:SetColor(1,.77,.60,1)
        c:SetAlpha(0);c.czAlpha=0;c:SetHidden(false);c.czHidden=false
        d.pairs[base+i][2]=c
    end
    d.banks[prefix]=true
end
local function renderDragon(t)
    if not A.saved.dragon then hideDragon();return end
    local d=E.dragon
    local x,y,dx,dy,ddx,ddy,routeId=sampleTrack(d,distanceAt(t))
    local h=math.atan2(dx,-dy)
    if d.heading then h=d.heading+((h-d.heading+math.pi)%TAU-math.pi) end
    d.heading=h
    local cs,sn=math.cos(h),math.sin(h)
    local legacy=A.saved.dragonMotion~="calm"
    ensureDragonBank(d,legacy)
    local count=legacy and LEGACY_POSES or CALM_POSES
    local base=legacy and 0 or LEGACY_POSES
    -- Heavy, even wingbeats; small natural trim but no erratic speed
    -- oscillation, rapid folding, abrupt bank switching or frozen pose.
    local phase
    if legacy then phase=(t/1.61+.035*math.sin(t*.71))%1
    else phase=(t/2.75+.013*math.sin(t*.31))%1 end
    local f=phase*count
    local i=base+math.floor(f)%count+1
    local curvature=(dx*ddy-dy*ddx)/math.max(1e-9,(dx*dx+dy*dy)^1.5)
    local signed=curvature/math.sqrt(curvature*curvature+32*32)
    local altitude=clamp(.5+.30*math.sin(t*TAU/33)+.025*math.cos(phase*TAU))
    local side=.0425+.004*altitude
    local width=math.max(.96,.995-.030*math.abs(signed))
    local shear=.045*signed
    local gain=.98
    local shadowGain=.11+.035*(1-altitude)
    -- One complete original dragon pose at a time. Blending translucent
    -- wings from two differently shaped adjacent poses causes ghosting and
    -- periodic opacity pumping, even if opaque core pixels are normalized.
    -- Position, heading and altitude still update at the full UI tick rate.
    local current={[i]=true}
    for old in pairs(d.active) do
        if not current[old] then
            local pair=d.pairs[old];showDragonFrame(pair[1],0);showDragonFrame(pair[2],0)
        end
    end
    local function draw(index,bodyAlpha,shadowAlpha)
        local pair=d.pairs[index];local shadow,body=pair[1],pair[2]
        local offset=.002+.0017*altitude
        local shadowSide=side*(1.10+.06*altitude)
        if place(shadow,x+offset,y+.003+offset*.45,shadowSide,shadowSide) then
            orientDragon(shadow,cs,sn,width,shear);showDragonFrame(shadow,shadowAlpha)
        end
        if place(body,x,y,side,side) then
            orientDragon(body,cs,sn,width,shear);showDragonFrame(body,bodyAlpha)
        end
    end
    draw(i,gain,shadowGain)
    d.active=current;d.activeNow=true
    d.x,d.y,d.route,d.pose,d.phase,d.side,d.bank=x,y,routeId,i-base-1,phase,side,signed
    E.dragonActiveIndices=current;E.dragonActive=true
    E.dragonPhase,E.dragonPose=d.phase,d.pose
    E.dragonX,E.dragonY,E.dragonHeading=d.x,d.y,d.heading
    E.dragonGliding,E.dragonScale,E.dragonBank=false,side,math.abs(signed)
    E.dragonRoute=routeId
end
local function init()
    if E.root then return true end
    local parent = ZO_WorldMapContainer
    local tile = ZO_WorldMapContainer1
    -- Do not assume an unfamiliar map implementation: defer to next update.
    if not parent or not tile then E.reason = "waiting for native map tiles"; return false end
    E.tier,E.layer = tile:GetDrawTier(),tile:GetDrawLayer()
    E.level = tile:GetDrawLevel()+2
    local root = WINDOW_MANAGER:CreateControl("CZMapStylesFXRoot",parent,CT_CONTROL)
    E.root = root
    root:SetAnchor(CENTER,parent,CENTER,0,0)
    root:SetDimensions(SIDE,SIDE)
    root:SetMouseEnabled(false)
    root:SetDrawTier(E.tier)
    root:SetDrawLayer(E.layer)
    root:SetDrawLevel(E.level)
    root:SetHidden(true)
    E.ocean={}
    for i=1,2 do local c=texture("ocean_atlas");full(c);E.ocean[i]=c end
    E.light=texture("solid"); full(E.light);E.light:SetColor(.06,.14,.28,1)
    E.glow=texture("lava_glow"); E.core=texture("lava_core")
    -- Build only the selected pose bank on entry. The other style is
    -- initialized once if selected, avoiding unnecessary texture residency.
    local d={pairs={},active={},banks={}}
    E.dragon=d
    initTracks(d)
    ensureDragonBank(d,A.saved.dragonMotion~="calm")
    E.dragonPairs=d.pairs;E.dragonActiveIndices={}
    -- Realistic, seamless cloud field. One coherent east-southeast flow,
    -- not separate sprites that reverse or oscillate across the continent.
    E.cloudBanks={{},{}}
    for j=1,2 do for i=1,4 do E.cloudBanks[j][i]=texture("cloud_weather_atlas") end end
    -- Low-opacity vent plume and seven advecting wisps.
    -- All ash DDS are assigned once; no animation atlas or frame swaps.
    E.ashShadow=texture("ash_plume");E.ashShadow:SetColor(.17,.15,.13,1)
    place(E.ashShadow,.877,.2935,.190,.131)
    E.ashPlume=texture("ash_plume")
    place(E.ashPlume,.865,.2835,.190,.131)
    E.ashWisps={}
    for i=1,7 do E.ashWisps[i]=texture("ash_wisp_"..((i-1)%3)) end
    return true
end

local function render(t)
    local s=A.saved
    local wave=t*2.35
    local step=math.floor(wave)
    local frame=step%16
    local following=(frame+1)%16
    local mix=smooth(wave-step)
    atlasFrame(E.ocean[1],frame);atlasFrame(E.ocean[2],following)
    local seaGain=1+.13*4*mix*(1-mix)
    show(E.ocean[1],s.ocean and (1-mix)*seaGain or 0)
    show(E.ocean[2],s.ocean and mix*seaGain or 0)
    -- An extremely subtle fictional day/night cycle, independent of ESO time.
    local day=pulse(t*TAU/180)
    show(E.light,s.lighting and not A.daynight.isOverride() and (1-day)*.15 or 0)
    local lavaPulse=.46+.22*pulse(t*.63)
    if s.volcano then
        if place(E.glow,.7875,.3255,.075,.095) then show(E.glow,lavaPulse*.52) end
        if place(E.core,.7875,.3255,.075,.095) then show(E.core,.22+lavaPulse*.26) end
    else show(E.glow,0);show(E.core,0) end
    renderClouds(t)
    -- Smoke source remains visible, but most smoke is advected, not a
    -- static image. All wisps share prevailing wind and fade to zero
    -- before their anchor resets. No atlas, texture swaps or re-show.
    if s.volcano then
        local breathe=math.sin(t*.47)
        place(E.ashPlume,.859+.004*breathe,.286-.003*breathe,.177+.010*breathe,.115+.008*breathe)
        show(E.ashShadow,.12)
        show(E.ashPlume,.37+.09*pulse(t*.61))
    else show(E.ashShadow,0);show(E.ashPlume,0) end
    for i,c in ipairs(E.ashWisps) do
        if s.volcano then
            local p=(t/15+(i-1)/7)%1
            if c.czPhase and p<c.czPhase then c:SetAlpha(0);c.czAlpha=0 end
            c.czPhase=p
            local x=.784+.147*p
            local y=.303-.061*p+.003*math.sin(p*math.pi*2+i)
            local w=.030+.084*p
            local h=.018+.039*p
            if place(c,x,y,w,h) then
                local a=.95*smooth(p/.13)*smooth((1-p)/.25)
                continuous(c,a,true)
            end
        else continuous(c,0,false) end
    end

end

local function eligible()
    return A.saved.fx and A.hasMapTextures()
        and SCENE_MANAGER:IsShowing("worldMap") and GetCurrentMapId()==27
        and ZO_WorldMapContainer and not ZO_WorldMapContainer:IsControlHidden()
end
function E.stop()
    if E.running then
        ZO_WorldMapContainer:SetHandler("OnRectWidthChanged",nil,SCALE_HANDLER)
    end
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    EVENT_MANAGER:UnregisterForUpdate(DRAGON_UPDATE)
    E.lastDragonTick=nil
    E.running=false
    if E.dragonPairs then hideDragon() end
    E.dragonAngle=nil
    E.reason="idle"
    if E.root then E.root:SetHidden(true) end
end
function E.refresh()
    if not eligible() then E.stop();return end
    if not init() then return end
    if E.running then return end
    E.running=true
    E.reason="active"
    E.scale=nil
    ZO_WorldMapContainer:SetHandler("OnRectWidthChanged",syncGeometry,SCALE_HANDLER)
    syncGeometry()
    E.root:SetHidden(false)
    local function tick()
        -- Target ~60 updates/sec, limited by client frame rate. The geometry
        -- check handles addons which resize the map outside native zoom.
        if not eligible() then E.stop();return end
        syncGeometry()
        local t=GetFrameTimeMilliseconds()/1000
        E.ticks=(E.ticks or 0)+1
        E.lastTick=t
        E.epoch=E.epoch or t
        render(t-E.epoch)
    end
    -- Independent event-manager clock: does not depend on a UI control
    -- receiving OnUpdate inside ESO's native map container.
    local function tickDragon()
        if not eligible() then E.stop();return end
        local now=GetFrameTimeMilliseconds()
        -- A zero-interval update follows client frames rather than a 16 ms
        -- scheduled timer rounding up to every other frame at some FPS.
        -- Cap overhead above 125 Hz, never skip a normal 60 Hz tick.
        if E.lastDragonTick and now-E.lastDragonTick<8 then return end
        E.lastDragonTick=now
        E.epoch=E.epoch or now/1000
        renderDragon(now/1000-E.epoch)
    end
    tick()
    tickDragon()
    EVENT_MANAGER:RegisterForUpdate(UPDATE,16,tick)
    EVENT_MANAGER:RegisterForUpdate(DRAGON_UPDATE,0,tickDragon)
end
