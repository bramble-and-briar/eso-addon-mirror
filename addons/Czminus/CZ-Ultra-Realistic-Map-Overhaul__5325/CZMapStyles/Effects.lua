-- Original visual-only UI layers. No combat, weather, movement or map API writes.
local A = CZMapStyles
local E = { running = false, count = 0 }
A.effects = E
local ART = "CZMapStyles/art/fx/"
local TAU = math.pi * 2
local SIDE = 1024
local SCALE_HANDLER = "CZMapStylesFXScale"
local UPDATE = "CZMapStylesTamrielMotion"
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
    show(E.light,s.lighting and (1-day)*.15 or 0)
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
    E.running=false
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
    tick()
    EVENT_MANAGER:RegisterForUpdate(UPDATE,16,tick)
end
