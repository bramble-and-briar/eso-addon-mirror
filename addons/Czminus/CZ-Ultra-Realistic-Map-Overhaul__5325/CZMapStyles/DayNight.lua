-- Decorative local-clock lighting. Uses only internal registered DDS atlases.
-- Native map pins, click geometry, hover and movement are not changed.
local A=CZMapStyles
local D={ roots={}, phases={
 {id="dawn",h=6,en="Dawn (05–07)",zh="黎明（05–07）"},
 {id="morning",h=9,en="Morning (07–11)",zh="上午（07–11）"},
 {id="noon",h=12,en="Noon (11–14)",zh="正午（11–14）"},
 {id="afternoon",h=15,en="Afternoon (14–17)",zh="下午（14–17）"},
 {id="dusk",h=18,en="Dusk (17–20)",zh="黄昏（17–20）"},
 {id="midnight",h=0,en="Night (20–05)",zh="午夜（20–05）"},
}}
A.daynight=D
local ART="CZMapStyles/art/time/"
local UPDATE="CZMapStylesTimeMotion"
local GEOM="CZMapStylesTimeGeometry"
local byId={}
for i,p in ipairs(D.phases) do byId[p.id]=p;p.index=i end
local function clamp(v) return math.max(0,math.min(1,v)) end
local function smooth(v) v=clamp(v);return v*v*(3-2*v) end
local function now() return GetFrameTimeMilliseconds()/1000 end
function D.validate()
    if not byId[A.saved.timePhase] then A.saved.timePhase="noon" end
    if type(A.saved.daynightEnabled)~="boolean" then A.saved.daynightEnabled=false end
    if type(A.saved.timeSync)~="boolean" then A.saved.timeSync=false end
    if not A.saved.daynightEnabled then A.saved.timeSync=false end
    if type(A.saved.smoothSolar)~="boolean" then A.saved.smoothSolar=true end
    if type(A.saved.cityLights)~="boolean" then A.saved.cityLights=true end
end
function D.phaseForHour(h)
    h=h%24
    if h>=5 and h<7 then return "dawn"
    elseif h>=7 and h<11 then return "morning"
    elseif h>=11 and h<14 then return "noon"
    elseif h>=14 and h<17 then return "afternoon"
    elseif h>=17 and h<20 then return "dusk"
    else return "midnight" end
end
local function realHour()
    if type(GetSecondsSinceMidnight)=="function" then
        local n=GetSecondsSinceMidnight()
        if type(n)=="number" then return (n%86400)/3600 end
    end
    return (byId[A.saved.timePhase] or byId.noon).h
end
local function desired()
    if not A.saved.daynightEnabled then return 12,true end
    if A.saved.timeSync then return realHour(),false end
    return (byId[A.saved.timePhase] or byId.noon).h,false
end
local function animate() return A.saved.fx and A.saved.smoothSolar end
function D.isOverride()
    return A.saved.daynightEnabled or D.transition~=nil or D.neutralFade~=nil
end
local function eligible(kind)
    return kind and A.mapKind()==kind and
        ((kind=="tamriel" and A.skinActive and A.saved.style=="satellite") or
         (kind=="aurbis" and A.aurbisActive and A.saved.aurbisStyle=="celestial")) and
        ZO_WorldMapContainer and not ZO_WorldMapContainer:IsControlHidden()
end
local function show(c,alpha)
    alpha=clamp(alpha)
    local hide=alpha<.002
    if c.czHidden~=hide then c:SetHidden(hide);c.czHidden=hide end
    if not hide and (c.czAlpha==nil or math.abs(c.czAlpha-alpha)>.001) then
        c:SetAlpha(alpha);c.czAlpha=alpha
    end
end
local function setFile(c,name)
    if c.czFile~=name then c:SetTexture(ART..name..".dds");c.czFile=name;c.czFrame=nil end
end
-- One resident, padded 2048 DDS atlas per map layer. Every solar
-- phase is a UV update on the same texture, with no file or bank switch.
local function shadeUV(r,h)
    if r.kind=="aurbis" then
        local index=math.floor((h%24)*60+.5)%1440
        local bank=math.floor(index/64)+1
        local frame=index%64
        local c=r.shadeBanks[bank]
        if c.czFrame~=frame then
            local x,y=frame%8,math.floor(frame/8)
            local side,cell,pad=2048,256,2.5
            c:SetTextureCoords((x*cell+pad)/side,((x+1)*cell-pad)/side,
                (y*cell+pad)/side,((y+1)*cell-pad)/side)
            c.czFrame=frame
        end
        if r.activeShadeBank~=bank then
            if r.activeShadeBank then r.shadeBanks[r.activeShadeBank]:SetAlpha(0) end
            c:SetAlpha(1);r.activeShadeBank=bank
        end
    else
        local c=r.shade
        -- Continuous UV lookup: phase is fractional local time, while U is
        -- diagonal geographic longitude. No stepping through a texture atlas.
        local v=((h%24)/24*2047+.5)/2048
        if c.czHour~=h then
            local function vertex(id,x,y)
                local lon=(.78*(x-.5)+.626*(y-.5))*2.30
                local u=((lon/1.62+1)*.5*2047+.5)/2048
                c:SetVertexUV(id,u,v)
            end
            vertex(VERTEX_POINTS_TOPLEFT,0,0)
            vertex(VERTEX_POINTS_TOPRIGHT,1,0)
            vertex(VERTEX_POINTS_BOTTOMLEFT,0,1)
            vertex(VERTEX_POINTS_BOTTOMRIGHT,1,1)
            c.czHour=h
        end
        show(c,1)
    end
end
local function geometry(r)
    if not r then return end
    local parent=r.parent
    local w,h=parent:GetWidth(),parent:GetHeight()
    if w<=1 or h<=1 then return end
    if r.w==w and r.h==h then return end
    r.w,r.h=w,h
    if r.kind=="aurbis" then
        r.root:SetAnchor(TOPLEFT,parent,TOPLEFT,w*.21875,h*.21875)
        r.root:SetDimensions(w*.5625,h*.5625)
        w,h=w*.5625,h*.5625
    end
    -- Static light crops stay exactly in normalized map coordinates during
    -- native zoom and pan. Randomized spatial group membership means
    -- soft activation thresholds cannot reveal a rectangular tile seam.
    for _,v in ipairs(r.points or {}) do
        local c,m=v.control,v.meta
        c:SetAnchor(TOPLEFT,r.root,TOPLEFT,m[2]*w,m[3]*h)
        c:SetDimensions(m[4]*w,m[5]*h)
    end
end
local function build(kind)
    if D.roots[kind] then return D.roots[kind] end
    local parent=ZO_WorldMapContainer
    local tile=ZO_WorldMapContainer1
    if not parent or not tile then return nil end
    if kind=="aurbis" and A.aurbis.prepareSurface then A.aurbis.prepareSurface() end
    local key=kind=="tamriel" and "t" or "a"
    local tier,layer,level=tile:GetDrawTier(),tile:GetDrawLayer(),tile:GetDrawLevel()+3
    if kind=="aurbis" then level=tile:GetDrawLevel()+2 end
    local root=WINDOW_MANAGER:CreateControl("CZMapStylesTimeRoot"..key,parent,CT_CONTROL)
    root:SetDrawTier(tier);root:SetDrawLayer(layer);root:SetDrawLevel(level)
    root:SetMouseEnabled(false);root:SetHidden(true)
    local r={kind=kind,key=key,root=root,parent=parent,points={}}
    if kind=="tamriel" then root:SetAnchorFill(parent) end
    local function tex(suffix,full,file)
        local c=WINDOW_MANAGER:CreateControl("CZMapStylesTime"..key..suffix,root,CT_TEXTURE)
        if full then c:SetAnchorFill(root) end
        c:SetDrawTier(tier);c:SetDrawLayer(layer);c:SetDrawLevel(level)
        c:SetMouseEnabled(false);c:SetPixelRoundingEnabled(false);c:SetHidden(true)
        c.czHidden=true
        setFile(c,file)
        if suffix~="Shade" then c:SetTextureCoords(0,1,0,1) end
        return c
    end
    if kind=="aurbis" then
        r.shadeBanks={}
        for i=1,23 do
            local c=tex("ShadeBank"..i,true,"solar_a_clock_"..(i-1))
            c:SetAlpha(0);c:SetHidden(false)
            r.shadeBanks[i]=c
        end
    else
        r.shade=tex("Shade",true,"solar_t_clock")
    end
    for i,m in ipairs(A.timeLightGroups[key]) do
        local c=tex("Point"..i,false,m[1])
        r.points[i]={control=c,meta=m}
    end
    r.lava=tex("Lava",true,"lava_"..key)
    D.roots[kind]=r
    geometry(r)
    return r
end
local function solarDot(kind,x,y,cosA,sinA)
    if kind=="tamriel" then
        local lon=(.78*(x-.5)+.626*(y-.5))*2.30
        return cosA*math.cos(lon)-sinA*math.sin(lon)
    end
    local sx,sy=(x-.505)/.257,(y-.510)/.257
    -- Signed rotation around a fixed diagonal axis: sunset on the
    -- upper-left side, sunrise from the opposite lower-right side.
    return -sinA*(.78*sx+.626*sy)-.08*sy+cosA*math.sqrt(math.max(0,1-sx*sx-sy*sy))+.28*math.max(0,cosA)
end
local function draw(r,h,settled)
    h=h%24
    geometry(r)
    local angle=(h-12)*math.pi/12
    local cosA,sinA=math.cos(angle),math.sin(angle)
    if r.root:IsHidden() then r.root:SetHidden(false) end
    shadeUV(r,h)
    local night=1-smooth((cosA+1)/.19)
    local gate=smooth(math.abs(h-12)/.9)
    local lights=A.saved.cityLights and gate>.001
    -- Constant source textures. Only alpha changes during the time switch;
    -- spatially interleaved grouping and a broad twilight ramp avoid both
    -- bank-loading flicker and a region-wide opacity jump.
    for _,v in ipairs(r.points) do
        local a=0
        if lights then
            local m=v.meta
            local dot=solarDot(r.kind,m[6],m[7],cosA,sinA)
            a=math.max(1-smooth((dot-m[8]+.12)/.25),night)*gate
        end
        show(v.control,a)
    end
    -- Volcanic emissivity remains a separately controlled, resident DDS.
    local dot
    if r.kind=="tamriel" then dot=solarDot(r.kind,.7875,.3255,cosA,sinA)
    else dot=solarDot(r.kind,.663,.414,cosA,sinA) end
    local q=r.kind=="tamriel" and smooth((dot+.67)/1.60) or smooth((dot+.34)/1.12)
    local dark=1-q*smooth((cosA+1)/.23)
    show(r.lava,A.saved.volcano and dark*gate or 0)
end
local function unregister()
    if D.running then EVENT_MANAGER:UnregisterForUpdate(UPDATE);D.running=false end
end
function D.hide()
    unregister()
    if A.aurbis.setNeutralMix then A.aurbis.setNeutralMix(0) end
    D.neutralMix=0;D.neutralFade=nil
    if D.parent then D.parent:SetHandler("OnRectWidthChanged",nil,GEOM) end
    for _,r in pairs(D.roots) do r.root:SetHidden(true) end
    D.parent=nil;D.kind=nil;D.hour=nil;D.target=nil;D.targetOriginal=nil;D.transition=nil;D.lastClock=nil;D.pendingStart=nil;D.lastSync=nil
end
local function sample(t)
    local m=D.transition
    if not m then return D.hour,true end
    local z=clamp((t-m.start)/m.duration)
    D.hour=(m.from+m.delta*smooth(z))%24
    if z>=1 then D.hour=m.target;D.transition=nil;return D.hour,true end
    return D.hour,false
end
-- Crossfade the original and correction texture independently of the
-- moving sun. Interruptions sample the current mix so rapid changes
-- never jump to either endpoint. In Original mode the correction is zero.
local function sampleNeutral(t)
    local f=D.neutralFade
    if not f then return D.neutralMix or 0,true end
    local z=clamp((t-f.start)/f.duration)
    D.neutralMix=f.from+(f.to-f.from)*smooth(z)
    if z>=1 then D.neutralMix=f.to;D.neutralFade=nil;return D.neutralMix,true end
    return D.neutralMix,false
end
local function setNeutral(target,delay,animate)
    local t=now()
    local current=sampleNeutral(t)
    if D.kind~="aurbis" or not animate or math.abs(current-target)<.0001 then
        D.neutralMix=target;D.neutralFade=nil
    else
        D.neutralFade={from=current,to=target,start=t+(delay or 0),duration=.65}
    end
end
local function tick()
    if not eligible(D.kind) then D.hide();return end
    local r=D.roots[D.kind]
    local t=now()
    local h,settled=sample(t)
    local mix,baseSettled=sampleNeutral(t)
    if D.kind=="aurbis" then A.aurbis.setNeutralMix(mix) end
    if settled and D.targetOriginal then
        if not r.root:IsHidden() then r.root:SetHidden(true) end
        r.lastHour=nil
    elseif r.lastHour~=h or r.lastSettled~=settled or r.lastCity~=A.saved.cityLights or r.lastVolcano~=A.saved.volcano or r.root:IsHidden() then
        draw(r,h,settled);r.lastHour=h;r.lastSettled=settled;r.lastCity=A.saved.cityLights;r.lastVolcano=A.saved.volcano
    end
    if settled and baseSettled then unregister() end
end
local function startTick()
    if D.running then return end
    D.running=true
    EVENT_MANAGER:RegisterForUpdate(UPDATE,0,tick)
end
function D.refresh(kind)
    if not eligible(kind) then D.hide();return end
    local target,original=desired()
    local syncing=A.saved.daynightEnabled and A.saved.timeSync
    -- Disabled is the exact original release: no time texture allocation,
    -- no clock update, no reconstructed neutral artwork required.
    if original and not D.kind then return end
    local r=build(kind);if not r then D.hide();return end
    if D.kind~=kind then
        local fromOriginal=D.pendingStart
        D.hide();D.kind=kind;D.parent=r.parent
        D.hour=target;D.target=target;D.targetOriginal=original;D.lastSync=syncing
        if fromOriginal and not original and animate() then
            local delta=(target-12)%24
            if math.abs(delta)>.002 then
                D.hour=12;D.transition={from=12,delta=delta,target=target,start=now(),duration=math.min(4.3,math.max(1.15,delta*.21))}
            end
        end
        setNeutral(original and 0 or 1,0,fromOriginal and animate())
        D.parent:SetHandler("OnRectWidthChanged",function() geometry(D.roots[D.kind]) end,GEOM)
        geometry(r)
    else
        local originalChanged=original~=D.targetOriginal
        local modeChanged=syncing~=D.lastSync
        local diff=((target-(D.target or target)+12)%24)-12
        -- Once in live-clock mode, never launch repeated selection
        -- animations. The existing visible-map refresh samples actual
        -- local seconds, and the light follows that time directly.
        if syncing and not modeChanged and not originalChanged then
            if not D.transition or not animate() then
                D.hour=target;D.target=target;D.transition=nil
                if not animate() and D.neutralFade then setNeutral(1,0,false) end
            end
        elseif originalChanged or modeChanged or math.abs(diff)>.00001 then
            local current=sample(now())
            local delta=(target-current)%24
            if syncing and delta>23.98 then delta=0 end
            D.target=target;D.targetOriginal=original
            if animate() and math.abs(delta)>.002 then
                D.transition={from=current,delta=delta,target=target,start=now(),duration=math.min(4.3,math.max(1.15,delta*.21))}
            else D.hour=target;D.transition=nil end
            if originalChanged then
                local delay=original and D.transition and math.max(0,D.transition.duration-.65) or 0
                setNeutral(original and 0 or 1,delay,animate())
            end
        elseif not animate() and (D.transition or D.neutralFade) then
            D.hour=D.target;D.transition=nil
            setNeutral(D.targetOriginal and 0 or 1,0,false)
        end
        D.lastSync=syncing
    end
    tick()
    if D.transition or D.neutralFade then startTick() end
end
function D.setEnabled(v)
    local enable=v==true
    if A.saved.daynightEnabled==enable then return end
    if enable and not D.kind and eligible(A.mapKind()) then D.pendingStart=true end
    A.saved.daynightEnabled=enable
    A.saved.timeSync=enable
    A.refresh()
end
function D.setSync(v)
    if not A.saved.daynightEnabled then return end
    A.saved.timeSync=v==true
    A.refresh()
end
function D.setPhase(id)
    if not A.saved.daynightEnabled or A.saved.timeSync or not byId[id] then return end
    A.saved.timePhase=id;A.refresh()
end
-- UI host may be the standalone realistic selector or Map Styles 2's
-- coordinated selector. No new top-level window or overlapping dropdowns.
local function makeControls(host)
    if host.czTimeUI then return host.czTimeUI end
    local panel=host.panel
    if not panel then return nil end
    local prefix=host.name.."Time"
    local c={}
    c.master=WINDOW_MANAGER:CreateControlFromVirtual(prefix.."Master",panel,"ZO_CheckButton")
    c.master:SetAnchor(TOPLEFT,panel,TOPLEFT,0,130)
    c.master:SetDimensions(24,24);c.master:SetDrawTier(DT_HIGH)
    ZO_CheckButton_SetToggleFunction(c.master,function(_,state) D.setEnabled(state) end)
    c.masterText=WINDOW_MANAGER:CreateControl(prefix.."MasterText",panel,CT_LABEL)
    c.masterText:SetAnchor(TOPLEFT,panel,TOPLEFT,29,133)
    c.masterText:SetFont("ZoFontGame");c.masterText:SetColor(.88,.84,.69,1)
    c.masterText:SetText(A.tr("Enable day/night cycle","开启昼夜循环"))
    c.check=WINDOW_MANAGER:CreateControlFromVirtual(prefix.."Sync",panel,"ZO_CheckButton")
    c.check:SetAnchor(TOPLEFT,panel,TOPLEFT,0,160)
    c.check:SetDimensions(24,24);c.check:SetDrawTier(DT_HIGH)
    ZO_CheckButton_SetToggleFunction(c.check,function(_,state) D.setSync(state) end)
    c.syncText=WINDOW_MANAGER:CreateControl(prefix.."SyncText",panel,CT_LABEL)
    c.syncText:SetAnchor(TOPLEFT,panel,TOPLEFT,29,163)
    c.syncText:SetFont("ZoFontGame");c.syncText:SetColor(.88,.84,.69,1)
    c.syncText:SetText(A.tr("Follow local time","随现实时间变化"))
    c.caption=WINDOW_MANAGER:CreateControl(prefix.."Caption",panel,CT_LABEL)
    c.caption:SetAnchor(TOPLEFT,panel,TOPLEFT,0,194)
    c.caption:SetFont("ZoFontGame");c.caption:SetColor(.88,.84,.69,1)
    c.caption:SetText(A.tr("Lighting time","光照时段"))
    c.control=WINDOW_MANAGER:CreateControlFromVirtual(prefix.."Combo",panel,"ZO_ComboBox")
    c.control:SetAnchor(TOPLEFT,panel,TOPLEFT,0,218);c.control:SetDimensions(224,30)
    c.control:SetDrawTier(DT_HIGH)
    c.combo=ZO_ComboBox_ObjectFromContainer(c.control);c.combo:SetSortsItems(false)
    for _,p in ipairs(D.phases) do
        local id=p.id
        c.combo:AddItem(c.combo:CreateItemEntry(A.tr(p.en,p.zh),function() D.setPhase(id) end))
    end
    c.controls={c.master,c.masterText,c.check,c.syncText,c.caption,c.control}
    host.czTimeUI=c;return c
end
function D.hideControls(host)
    local c=host.czTimeUI
    if not c then return end
    if c.combo:IsDropdownVisible() then c.combo:HideDropdown() end
    if c.visible~=false then for _,v in ipairs(c.controls) do v:SetHidden(true) end;c.visible=false end
end
function D.updateControls(host,kind,available)
    if not host.panel then return end
    local c=host.czTimeUI
    if not available then
        D.hideControls(host);if c then c.expanded=false end;return
    end
    c=c or makeControls(host);if not c then return end
    if not c.expanded then host.panel:SetDimensions(224,254);c.expanded=true end
    if host.combo:IsDropdownVisible() or host.variantCombo:IsDropdownVisible() then
        D.hideControls(host);return
    end
    if c.visible~=true then for _,v in ipairs(c.controls) do v:SetHidden(false) end;c.visible=true end
    local enabled=A.saved.daynightEnabled
    local sync=enabled and A.saved.timeSync
    if c.enabled~=enabled then
        ZO_CheckButton_SetCheckState(c.master,enabled)
        c.check:SetEnabled(enabled)
        c.syncText:SetColor(enabled and .88 or .49,enabled and .84 or .49,enabled and .69 or .49,1)
        c.enabled=enabled
    end
    if c.sync~=sync or c.manualEnabled~=(enabled and not sync) then
        ZO_CheckButton_SetCheckState(c.check,sync)
        local manual=enabled and not sync
        if not manual and c.combo:IsDropdownVisible() then c.combo:HideDropdown() end
        c.combo:SetEnabled(manual);c.sync=sync;c.manualEnabled=manual
    end
    local hour=sync and realHour() or nil
    local id=sync and D.phaseForHour(hour) or A.saved.timePhase
    if c.id~=id then c.id=id;c.combo:SelectItemByIndex((byId[id] or byId.noon).index,true) end
    local label=A.tr("Lighting time","光照时段")
    if hour then
        local mins=math.floor(hour*60)%1440
        label=label.." · "..string.format("%02d:%02d",math.floor(mins/60),mins%60)
    end
    if c.captionText~=label then c.caption:SetText(label);c.captionText=label end
end
