-- Ink clouds are decorative and anchored to the same artwork as the map.
-- No independent screen-space overlay, texture swaps, or native map writes.
local A=CZMapStyles2
local I={running=false}
A.inkEffects=I
local NAME="CZMapStyles2InkMotion"
local ART="CZMapStyles2/art/fx/ink_mist.dds"
local TAU=math.pi*2
local function enabled(kind)
    if not (A.saved.fx and A.saved.inkClouds and A.saved.clouds) then return false end
    if kind=="tamriel" then return A.skinActive and A.getStyle("tamriel")=="ink" end
    if kind=="aurbis" then return A.aurbisActive and A.getStyle("aurbis")=="ink" end
    return false
end
local function smooth(p) return p*p*(3-2*p) end
local function envelope(p)
    if p<.2 then return smooth(p/.2) end
    if p>.8 then return smooth((1-p)/.2) end
    return 1
end
local function control(key)
    local c=WINDOW_MANAGER:CreateControl("CZMapStyles2InkFX"..key,I.root,CT_TEXTURE)
    c:SetTexture(ART)
    c:SetMouseEnabled(false);c:SetPixelRoundingEnabled(false);c:SetAlpha(0)
    I.controls[key]=c
end
local function init()
    if I.root then return true end
    local parent=ZO_WorldMapContainer
    if not parent then return false end
    local root=WINDOW_MANAGER:CreateControl("CZMapStyles2InkFXRoot",parent,CT_CONTROL)
    root:SetMouseEnabled(false);root:SetHidden(true)
    I.root=root;I.controls={}
    for i=1,4 do control("Cloud"..i) end
    for i=1,3 do control("Mist"..i) end
    return true
end
local function artwork(kind)
    if kind=="tamriel" then
        local tiles=A.skinTiles
        if tiles then return tiles[0],tiles[15] end
    elseif kind=="aurbis" then
        local texture=A.aurbis and A.aurbis.inkTexture
        return texture,texture
    end
end
local function bind(kind)
    local first,last=artwork(kind)
    if not first or not last then return false end
    if first~=I.boundFirst or last~=I.boundLast then
        -- Native tiles may be resized/repositioned independently of the
        -- nominal container. Match the actual upper-left and lower-right
        -- of the painted surface, so both translation and size track zoom
        -- and map dragging automatically, including during a zoom animation.
        I.root:ClearAnchors()
        I.root:SetAnchor(TOPLEFT,first,TOPLEFT,0,0)
        I.root:SetAnchor(BOTTOMRIGHT,last,BOTTOMRIGHT,0,0)
        I.boundFirst,I.boundLast=first,last
        for _,c in pairs(I.controls) do c.ix,c.iy,c.iw,c.ih=nil,nil,nil,nil end
    end
    local tier,layer,level=first:GetDrawTier(),first:GetDrawLayer(),first:GetDrawLevel()+1
    if I.tier~=tier or I.layer~=layer or I.level~=level then
        I.root:SetDrawTier(tier);I.root:SetDrawLayer(layer);I.root:SetDrawLevel(level)
        for _,c in pairs(I.controls) do c:SetDrawTier(tier);c:SetDrawLayer(layer);c:SetDrawLevel(level) end
        I.tier,I.layer,I.level=tier,layer,level
    end
    return true
end
local function draw(c,x,y,w,h,a,sw,sh)
    local px,py=(x-w*.5)*sw,(y-h*.5)*sh
    local dw,dh=w*sw,h*sh
    if c.ix~=px or c.iy~=py then
        c:ClearAnchors();c:SetAnchor(TOPLEFT,I.root,TOPLEFT,px,py);c.ix,c.iy=px,py
    end
    if c.iw~=dw or c.ih~=dh then c:SetDimensions(dw,dh);c.iw,c.ih=dw,dh end
    if not c.ia or math.abs(c.ia-a)>.003 or a==0 then c:SetAlpha(a);c.ia=a end
end
local function zero(c)
    if c.ia~=0 then c:SetAlpha(0);c.ia=0 end
end
local tamrielClouds={
    {.18,.13,.17,.085,46,.03},{.47,.13,.19,.095,58,.33},
    {.74,.16,.14,.070,51,.64},{.54,.86,.18,.090,64,.83},
}
local aurbisClouds={
    {.10,.095,.14,.070,47,.10},{.49,.12,.16,.080,64,.44},
    {.88,.31,.12,.060,57,.66},{.49,.90,.17,.085,66,.81},
}
local tamrielMist={
    {.16,.10,.27,.135,74,.12},{.77,.085,.27,.135,88,.49},{.51,.885,.27,.135,82,.77},
}
local aurbisMist={
    {.18,.075,.27,.135,76,.16},{.83,.44,.24,.120,90,.48},{.50,.895,.29,.145,86,.78},
}
local function clouds(group,t,strength,broad,sw,sh)
    for i,d in ipairs(group) do
        local c=I.controls[(broad and "Mist" or "Cloud")..i]
        local p=(t/d[5]+d[6])%1
        local x=d[1]+(broad and .065 or .095)*(p-.5)
        local y=d[2]+.006*math.sin(TAU*p)
        local breathe=1+.055*math.sin(TAU*p)
        draw(c,x,y,d[3]*breathe,d[4]*breathe,(broad and .47 or .70)*strength*envelope(p),sw,sh)
    end
end
local function render(kind,t)
    local sw,sh=I.root:GetWidth(),I.root:GetHeight()
    if sw<=1 or sh<=1 then I.root:SetHidden(true);return end
    I.root:SetHidden(false)
    local strength=math.max(.10,math.min(.80,(A.saved.cloudOpacity or 38)/100))
    clouds(kind=="aurbis" and aurbisClouds or tamrielClouds,t,strength,false,sw,sh)
    clouds(kind=="aurbis" and aurbisMist or tamrielMist,t,strength,true,sw,sh)
end
function I.stop()
    if I.running then EVENT_MANAGER:UnregisterForUpdate(NAME) end
    I.running=false;I.last=nil
    if I.root then
        I.root:SetHidden(true)
        for _,c in pairs(I.controls) do zero(c) end
    end
end
function I.refresh(kind)
    if not enabled(kind) then I.stop();return end
    if not init() or not bind(kind) then I.stop();return end
    if I.running and I.kind==kind then return end
    I.stop()
    I.kind=kind;I.running=true
    local function tick()
        if not enabled(kind) or A.mapKind()~=kind or not bind(kind) then I.stop();return end
        local now=GetFrameTimeMilliseconds()
        if I.last and now-I.last<8 then return end
        I.elapsed=(I.elapsed or 0)+(I.last and math.min(.10,math.max(0,(now-I.last)/1000)) or 0)
        I.last=now
        render(kind,I.elapsed)
    end
    tick()
    if I.running then EVENT_MANAGER:RegisterForUpdate(NAME,0,tick) end
end
