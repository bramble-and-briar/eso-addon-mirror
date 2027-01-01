-- Pixel art effects: three scrolling, seamless dash textures below a fixed
-- alpha-cut coastline and the approved small sprite animations above it.
-- All controls fill exact native artwork anchors; no screen-space sizing.
local A=CZMapStyles2
local P={running=false,groups={},elapsed=0}
A.pixelEffects=P
local UPDATE=A.name.."PixelMotion"
local ART=A.name.."/art/pixel/fx/"
local TAU=math.pi*2
-- Exact continent art placement in the pixel Aurbis master (1254-square).
-- Tamriel is the same 677-square continent enlarged to the full sheet.
local TAMRIEL_SCALE=677/1254
local TAMRIEL_X=295/1254
local TAMRIEL_Y=257/1254
local streams={
    {file="dash_shadow.dds",vx=.010,vy=.0009,u=.03,v=.15,alpha=.68},
    {file="dash_light_a.dds",vx=.014,vy=.0010,u=.11,v=.02,alpha=.80,pulse=1.40,phase=.5},
    {file="dash_light_b.dds",vx=.019,vy=.0014,u=.31,v=.22,alpha=.78,pulse=1.73,phase=3.6},
}
local function eligible(kind)
    if not (kind and A.saved and A.saved.pixelFx and (A.saved.pixelOcean or A.saved.pixelLandFx)) then return false end
    if A.mapKind()~=kind or A.getStyle(kind)~="pixel" then return false end
    return kind=="tamriel" and A.skinActive or kind=="aurbis" and A.aurbisActive or false
end
local function artwork(kind,i)
    if kind=="tamriel" then return A.skinTiles and A.skinTiles[i] end
    return A.aurbis and A.aurbis.inkTexture
end
local function root()
    if P.root then return true end
    local parent=ZO_WorldMapContainer
    if not parent then return false end
    P.root=WINDOW_MANAGER:CreateControl(A.name.."PixelFXRoot",parent,CT_CONTROL)
    P.root:SetAnchorFill(parent);P.root:SetMouseEnabled(false);P.root:SetHidden(true)
    return true
end
local function texture(name,parent,file)
    local c=WINDOW_MANAGER:CreateControl(A.name.."PixelFX"..name,parent,CT_TEXTURE)
    c:SetMouseEnabled(false);c:SetPixelRoundingEnabled(false);c:SetHidden(true)
    c:SetTexture(ART..file)
    return c
end
local function creation(kind)
    if P.groups[kind] then return P.groups[kind] end
    local g={wave={},land={},localFrames={},kind=kind}
    P.groups[kind]=g
    for i,d in ipairs(streams) do g.wave[i]=texture(kind.."Water"..i,P.root,d.file) end
    if kind=="tamriel" then
        for i=0,15 do g.land[i]=texture(kind.."Land"..i,P.root,"land_tamriel_"..i..".dds") end
        for _,i in ipairs(A.pixelEffectTiles) do g.localFrames[i]=texture(kind.."Local"..i,P.root,"local_tamriel_"..i..".dds") end
    else
        g.land[0]=texture(kind.."Land",P.root,"land_aurbis.dds")
        -- Three banks stay loaded; only the appropriate bank is drawn.
        for i=0,2 do g.localFrames[i]=texture(kind.."Local"..i,P.root,"local_aurbis_"..i..".dds") end
    end
    return g
end
local function drawTier(c,first,delta)
    c:SetDrawTier(first:GetDrawTier());c:SetDrawLayer(first:GetDrawLayer());c:SetDrawLevel(first:GetDrawLevel()+delta)
end
local function bind(g)
    local first=artwork(g.kind,0);local last=artwork(g.kind,g.kind=="tamriel" and 15 or 0)
    if not first or not last then return false end
    if g.first~=first or g.last~=last then
        -- Full sheet waves are anchored top-left/bottom-right. The land
        -- cutouts and local sprite cells fill actual individual map tiles.
        for _,c in ipairs(g.wave) do
            c:ClearAnchors();c:SetAnchor(TOPLEFT,first,TOPLEFT,0,0);c:SetAnchor(BOTTOMRIGHT,last,BOTTOMRIGHT,0,0)
        end
        for i,c in pairs(g.land) do c:ClearAnchors();c:SetAnchorFill(artwork(g.kind,i)) end
        for i,c in pairs(g.localFrames) do c:ClearAnchors();c:SetAnchorFill(artwork(g.kind,g.kind=="tamriel" and i or 0)) end
        g.first,g.last=first,last
    end
    local tier,layer,level=first:GetDrawTier(),first:GetDrawLayer(),first:GetDrawLevel()
    if g.tier~=tier or g.layer~=layer or g.level~=level then
        drawTier(P.root,first,1)
        for _,c in ipairs(g.wave) do drawTier(c,first,1) end
        for _,c in pairs(g.land) do drawTier(c,first,2) end
        for _,c in pairs(g.localFrames) do drawTier(c,first,3) end
        g.tier,g.layer,g.level=tier,layer,level
    end
    return true
end
local function hideGroup(g)
    for _,c in ipairs(g.wave) do c:SetHidden(true) end
    for _,c in pairs(g.land) do c:SetHidden(true) end
    for _,c in pairs(g.localFrames) do c:SetHidden(true) end
    g.ocean=nil;g.locals=nil;g.phase=nil;g.bank=nil
end
local function applyVisibility(g)
    local ocean=A.saved.pixelOcean
    local locals=A.saved.pixelLandFx
    if g.ocean~=ocean then
        for _,c in ipairs(g.wave) do c:SetHidden(not ocean) end
        for _,c in pairs(g.land) do c:SetHidden(not ocean) end
        g.ocean=ocean
    end
    if g.locals~=locals then
        for _,c in pairs(g.localFrames) do c:SetHidden(true) end
        g.locals=locals;g.phase=nil;g.bank=nil
    end
end
local function animate(g,t)
    if g.ocean then
        for i,d in ipairs(streams) do
            local c=g.wave[i]
            -- Each texture contains a seamless 2-by-2 repetition; coordinates
            -- never exceed 0..1, even at wrap. Continuous scroll each frame.
            local u=((d.u+t*d.vx)%1)*.5;local v=((d.v+t*d.vy)%1)*.5
            local crop=.5
            if g.kind=="tamriel" then
                -- Sample exactly the Aurbis continent subsection. Both axes
                -- enlarge equally, preserving dash lengths, thickness,
                -- spacing, direction and motion as the layer zooms in.
                u=u+.5*TAMRIEL_X;v=v+.5*TAMRIEL_Y;crop=.5*TAMRIEL_SCALE
            end
            c:SetTextureCoords(u,u+crop,v,v+crop)
            local alpha=d.alpha
            if d.pulse then alpha=alpha*(.84+.16*math.sin(t*d.pulse+d.phase)) end
            if not c.czPixelAlpha or math.abs(c.czPixelAlpha-alpha)>.002 then c:SetAlpha(alpha);c.czPixelAlpha=alpha end
        end
    end
    if g.locals then
        local phase=math.floor(t*7)%12
        if phase~=g.phase then
            if g.kind=="tamriel" then
                local u,v=(phase%4)/4,math.floor(phase/4)/4
                for _,c in pairs(g.localFrames) do
                    c:SetTextureCoords(u,u+.25,v,v+.25);c:SetHidden(false)
                end
            else
                local bank=math.floor(phase/4);local cell=phase%4
                if g.bank~=bank then
                    if g.bank~=nil then g.localFrames[g.bank]:SetHidden(true) end
                    g.localFrames[bank]:SetHidden(false);g.bank=bank
                end
                local c=g.localFrames[bank];local u,v=(cell%2)/2,math.floor(cell/2)/2
                c:SetTextureCoords(u,u+.5,v,v+.5)
            end
            g.phase=phase
        end
    end
end
function P.stop()
    if not P.running and not P.kind then return end
    if P.running then EVENT_MANAGER:UnregisterForUpdate(UPDATE) end
    P.running=false;P.last=nil;P.kind=nil
    if P.root then P.root:SetHidden(true) end
    for _,g in pairs(P.groups) do hideGroup(g) end
end
function P.refresh(kind)
    if not eligible(kind) or not root() then
        if P.running or P.kind then P.stop() end
        return
    end
    local g=creation(kind)
    if not bind(g) then P.stop();return end
    if P.running and P.kind==kind then applyVisibility(g);return end
    P.stop();P.kind=kind;P.running=true;P.root:SetHidden(false)
    applyVisibility(g)
    local function tick()
        if not eligible(kind) then P.stop();return end
        local now=GetFrameTimeMilliseconds()
        if P.last and now-P.last<8 then return end
        P.elapsed=P.elapsed+(P.last and math.min(.1,math.max(0,(now-P.last)/1000)) or 0)
        P.last=now;animate(g,P.elapsed)
    end
    tick()
    if P.running then EVENT_MANAGER:RegisterForUpdate(UPDATE,0,tick) end
end
