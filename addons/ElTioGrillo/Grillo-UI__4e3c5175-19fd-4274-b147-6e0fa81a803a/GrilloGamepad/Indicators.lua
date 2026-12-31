local L=GrilloGamepadRuntime.L or function(text) return text end
-- Native player effects, equipment and target status use independent anchors.
local runtime=GrilloGamepadRuntime
local em=EVENT_MANAGER
local ns="GrilloGamepadIndicators"
local cfg,center,depth,root
local original,container,nativeTop,nativeX,anchorY,screenBottom
local tiles={}
local S=runtime.Sets
local rebuild=true
local targetTile
local function clock() return GetFrameTimeMilliseconds()/1000 end
local function restore()
    if container and original then
        container:ClearAnchors()
        for _,point in ipairs(original) do container:SetAnchor(unpack(point,1,5)) end
    end
    original,container,nativeTop,nativeX,anchorY,screenBottom=nil,nil,nil,nil,nil,nil
end

-- Leave ESO in charge unless its default row would sit above the lower bar edge.
local function placeEffects()
    local c=ZO_BuffDebuffTopLevelSelfContainer or
        (ZO_BuffDebuffTopLevel and ZO_BuffDebuffTopLevel:GetNamedChild("SelfContainer"))
    if not center or not c then restore() return end
    local bottom=GuiRoot:GetBottom()
    if container and (container~=c or screenBottom~=bottom) then restore() end
    if container then
        local ok,p,r,q,x,y=c:GetAnchor(0)
        if not ok or p~=TOPLEFT or r~=GuiRoot or q~=TOPLEFT or x~=nativeX or y~=anchorY then
            -- ESO replaced the anchor. Read the new layout instead of restoring stale coordinates.
            container,original=nil,nil
        end
    end
    local y=center:GetBottom()+depth+8
    local top=container and nativeTop or c:GetTop()
    if not top or top>=y or y+c:GetHeight()>bottom then
        if container then restore() end
        return
    end
    local offset=y-GuiRoot:GetTop()
    if container and anchorY==offset then return end
    if not container then
        local anchors={}
        for i=0,(c.GetNumAnchors and c:GetNumAnchors() or 1)-1 do
            local ok,p,r,q,x,v=c:GetAnchor(i)
            if ok then anchors[#anchors+1]={p,r,q,x,v} end
        end
        if #anchors==0 then return end
        container,original,nativeTop,screenBottom=c,anchors,top,bottom
        nativeX=c:GetLeft()-GuiRoot:GetLeft()
    end
    anchorY=offset
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,nativeX,offset)
end

local function makeTile(equipment)
    local wm=WINDOW_MANAGER
    local box=wm:CreateControl(nil,root,CT_BACKDROP)
    box:SetCenterColor(0,0,0,0.9)
    box:SetEdgeColor(0,0,0,0)
    box:SetMouseEnabled(false)
    local icon=wm:CreateControl(nil,box,CT_TEXTURE)
    icon:SetAnchor(TOPLEFT,box,TOPLEFT,2,2)
    icon:SetAnchor(BOTTOMRIGHT,box,BOTTOMRIGHT,-2,-2)
    local text=wm:CreateControl(nil,box,CT_LABEL)
    text:SetAnchor(CENTER,box,CENTER)
    text:SetDrawLayer(DL_OVERLAY)
    text:SetDrawLevel(7)
    local info=wm:CreateControl(nil,box,CT_LABEL)
    info:SetAnchor(TOPRIGHT,box,TOPRIGHT,-2,2)
    info:SetDrawLayer(DL_OVERLAY)
    info:SetDrawLevel(8)
    local tile={box=box,icon=icon,text=text,info=info}
    if equipment then
        local pill=wm:CreateControl(nil,box,CT_TEXTURE)
        pill:SetTexture("GrilloGamepad/textures/setPill.dds")
        pill:SetAnchor(TOP,box,BOTTOM,0,4)
        pill:SetColor(0,0,0,1)
        pill:SetMouseEnabled(false)
        pill:SetDrawLayer(DL_OVERLAY)
        pill:SetDrawLevel(5)
        pill:SetHidden(true)
        local caption=wm:CreateControl(nil,pill,CT_LABEL)
        caption:SetAnchor(CENTER,pill,CENTER)
        caption:SetDrawLayer(DL_OVERLAY)
        caption:SetDrawLevel(8)
        tile.pill,tile.cooldown=pill,caption
    end
    return tile
end
local colors={{.55,.55,.55},{1,.77,.14},{.3,1,.35},{.84,.48,1},{1,.25,.15}}
local function paint(tile,x,y,size,icon,state,caption)
    x,y=x-(runtime.barDX or 0),y-(runtime.barDY or 0)
    local b=tile.box
    local opacity=(tile.pill and cfg.setOpacity or cfg.balanceOpacity) or 100
    if tile.opacity~=opacity then b:SetAlpha(opacity/100) tile.opacity=opacity end
    if tile.x~=x or tile.y~=y or tile.size~=size then
        b:ClearAnchors()
        b:SetAnchor(BOTTOM,center,TOP,x,y)
        b:SetDimensions(size,size)
        tile.fontSize=nil
        tile.x,tile.y,tile.size=x,y,size
    end
    if not tile.fontSize or tile.font~=cfg.font then
        tile.fontSize,tile.font=math.floor(size*.35),cfg.font
        runtime.NumberFont(tile.text,cfg.font,tile.fontSize)
        runtime.NumberFont(tile.info,cfg.font,14)
        if tile.cooldown then runtime.NumberFont(tile.cooldown,cfg.font,math.max(13,math.floor(size*.27))) end
    end
    if tile.iconName~=icon then tile.icon:SetTexture(icon) tile.iconName=icon end
    if tile.state~=state then
        if not tile.pill then
            local c=colors[state]
            tile.text:SetColor(c[1],c[2],c[3],1)
            tile.icon:SetAlpha(state==1 and .42 or .88)
        end
        tile.state=state
    end
    if tile.value~=caption then runtime.NumberText(tile.text,caption) tile.value=caption end
    if b:IsHidden() then b:SetHidden(false) end
end
local function seconds(s)
    if s>=60 then return math.ceil(s/60).."m" end
    return s<3 and string.format("%.1f",s) or tostring(math.ceil(s))
end
local balanceNames={}
local activeEnd,immuneEnd,unknownStart=0,0,nil
local function resetTarget()
    activeEnd,immuneEnd,unknownStart=0,0,nil
end
local function balanceKind(id,name,icon)
    if id==134599 then return 5 end
    if id==39077 or id==62988 then return 3 end
    if name and name~="" and balanceNames[name] then return balanceNames[name] end
    if icon and icon:lower():find("ability_debuff_offbalance.dds",1,true) then return 3 end
end
local function targetEffect(_,change,_,name,tag,start,finish,_,icon,_,_,_,_,_,_,id)
    if tag~="reticleover" then return end
    local kind=balanceKind(id,name,icon)
    if not kind then return end
    local faded=change==EFFECT_RESULT_FADED
    if kind==3 then
        if faded then activeEnd=0 unknownStart=nil
        elseif finish and finish>clock() then activeEnd=finish
        elseif change==EFFECT_RESULT_GAINED then activeEnd=clock()+7 end
    else immuneEnd=faded and 0 or finish or 0 end
    runtime.Request("indicators")
end
local function balance(now)
    local active,immune=activeEnd,immuneEnd
    local untimed=false
    for i=1,GetNumBuffs("reticleover") do
        local name,start,finish,_,_,icon,_,_,_,_,id=GetUnitBuffInfo("reticleover",i)
        local kind=balanceKind(id,name,icon)
        if kind==3 then
            if finish and finish>now then active=math.max(active,finish)
            elseif not finish or finish==0 or finish==start then
                untimed=true
                unknownStart=unknownStart or (start and start>0 and start or now)
                active=math.max(active,unknownStart+7)
            end
        elseif kind==5 then immune=math.max(immune,finish or 0) end
    end
    if not untimed then unknownStart=nil end
    if active>now then return 3,seconds(active-now) end
    if immune>now then return 5,seconds(immune-now) end
    return 2,""
end
local function clearLights()
    for _,tile in ipairs(tiles) do runtime.SetLight(tile,nil) runtime.SetPulse(tile.box,false) end
end
local function update()
    placeEffects()
    local hidden=not center or ZO_ActionBar1:IsHidden() or IsUnitDead("player") or IsMounted()
    root:SetHidden(hidden)
    local now=GetFrameTimeMilliseconds()/1000
    if rebuild and cfg.showSets then S.Scan(now) rebuild=false end
    if hidden then clearLights() return end
    local concealed=cfg.setsFollowWeapons and runtime.ResourceStance and not runtime.ResourceStance()
    S.Draw(now,center,tiles,makeTile,paint,concealed)
    if cfg.showBalance and DoesUnitExist("reticleover") and not IsUnitDead("reticleover")
        and (not IsUnitAttackable or IsUnitAttackable("reticleover")) then
        local state,value=balance(now)
        targetTile=targetTile or makeTile()
        paint(targetTile,cfg.balanceX,cfg.balanceY,cfg.balanceSize,"/esoui/art/icons/ability_debuff_offbalance.dds",state,value)
        runtime.Icon(targetTile.box,0,nil,false,nil,nil,true)
    elseif targetTile then targetTile.box:SetHidden(true) end
end

local function dirty() rebuild=true runtime.Request("indicators") end
local function hide()
    clearLights()
    resetTarget()
    em:UnregisterForEvent(ns.."Target",EVENT_EFFECT_CHANGED)
    em:UnregisterForEvent(ns.."Target",EVENT_RETICLE_TARGET_CHANGED)
    root:SetHidden(true)
    restore()
    S.Unlisten()
    em:UnregisterForEvent(ns,EVENT_EFFECT_CHANGED)
    em:UnregisterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    em:UnregisterForEvent(ns,EVENT_INVENTORY_FULL_UPDATE)
    em:UnregisterForEvent(ns,EVENT_GROUP_UPDATE)
end
local function show()
    if cfg.showBalance then
        for _,id in ipairs({39077,62988,134599}) do
            local name=GetAbilityName(id)
            if name and name~="" then balanceNames[name]=id==134599 and 5 or 3 end
        end
        em:RegisterForEvent(ns.."Target",EVENT_RETICLE_TARGET_CHANGED,resetTarget)
        em:RegisterForEvent(ns.."Target",EVENT_EFFECT_CHANGED,targetEffect)
        em:AddFilterForEvent(ns.."Target",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"reticleover")
    end
    rebuild=true
    if not cfg.showSets then return end
    em:RegisterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,function(_,bag) if bag==BAG_WORN then dirty() end end)
    em:RegisterForEvent(ns,EVENT_INVENTORY_FULL_UPDATE,dirty)
    em:RegisterForEvent(ns,EVENT_GROUP_UPDATE,dirty)
end
function runtime.IndicatorAnchor(slot,offset)
    if center~=slot then
        for _,t in ipairs(tiles) do t.x=nil end
        if targetTile then targetTile.x=nil end
    end
    center,depth=slot,offset
end
function runtime.Indicators(saved,defaults,options,numberColor)
    cfg=saved
    cfg.hiddenSets=nil
    -- Seed once from the previous layout, before the two indicators can move independently.
    defaults.balanceX=defaults.setX+defaults.setSize+8
    defaults.balanceY=defaults.setY
    defaults.balanceSize=math.floor(defaults.setSize*.8)
    if cfg.balanceX==nil then cfg.balanceX=cfg.setX+cfg.setSize+8 end
    if cfg.balanceY==nil then cfg.balanceY=cfg.setY end
    if cfg.balanceSize==nil then cfg.balanceSize=math.floor(cfg.setSize*.8) end
    if type(cfg.setPositions)~="table" then cfg.setPositions={} end
    S.cfg=cfg
    local toggleKey=ns.."Zone"
    em:RegisterForEvent(toggleKey,EVENT_PLAYER_DEAD,function() S.SetSpaulder(false) end)
    local function resetZone()
        S.Reset()
        dirty()
    end
    em:RegisterForEvent(toggleKey,EVENT_PLAYER_DEACTIVATED,resetZone)
    em:RegisterForEvent(toggleKey,EVENT_PLAYER_ACTIVATED,resetZone)
    root=WINDOW_MANAGER:CreateControl(nil,ZO_ActionBar1,CT_CONTROL)
    root:SetAnchorFill(ZO_ActionBar1)
    root:SetHidden(true)
    runtime.Add("indicators",200,update,hide,show)
    local function field(key,title,lo,hi,step)
        return {type=lo and "slider" or "checkbox",name=title,default=defaults[key],
            min=lo,max=hi,step=step,
            getFunc=function() return cfg[key] end,
            setFunc=function(v)
                if v==nil then v=defaults[key] end
                cfg[key]=v
                if key~="showSets" and key~="showBalance" and key~="setGlow" then
                    runtime.Request("indicators")
                    return
                end
                if key=="setGlow" then
                    if not v then clearLights() end
                    runtime.Request("indicators")
                    return
                end
                if runtime.visible then hide() show() runtime.Request("indicators") end
            end}
    end
    local directions={L("Arriba"),L("Abajo"),L("Izquierda"),L("Derecha")}
    options[#options+1]={type="submenu",name=L("Conjuntos"),controls={
        field("showSets",L("Mostrar conjuntos con seguimiento")),
        field("setGlow",L("Borde animado de conjuntos")),
        field("setDetails",L("Mostrar datos secundarios de los conjuntos")),
        field("setsFollowWeapons",L("Ocultar conjuntos al enfundar las armas")),
        field("setX",L("Grupo automático · horizontal (X)"),-800,800,5),
        field("setY",L("Grupo automático · vertical (Y)"),-500,150,5),
        field("setSize",L("Tamaño de los iconos"),36,80,2),
        field("setGap",L("Separación del grupo automático"),0,40,1),
        field("setOpacity",L("Opacidad de los conjuntos (%)"),10,100,1),
        {type="dropdown",name=L("Dirección de los conjuntos"),choices=directions,default=directions[1],
            getFunc=function() return directions[cfg.setDirection or 1] end,
            setFunc=function(value)
                for k,title in ipairs(directions) do
                    if title==value then cfg.setDirection=k runtime.Request("indicators") break end
                end
            end},
    }}
    if numberColor then
        local controls=options[#options].controls
        controls[#controls+1]={type="header",name=L("Colores de conjuntos")}
        for _,picker in ipairs({
            numberColor("setActive",L("Activo"),true),
            numberColor("setCooldown",L("En enfriamiento"),true),
            numberColor("setReady",L("Disponible"),true),
            numberColor("setResource",L("Recursos"),true),
            numberColor("setInactive",L("Barra inactiva"),true),
        }) do controls[#controls+1]=picker end
    end
    local selected=1
    local choices={}
    for n=1,14 do choices[n]=L("Icono ")..n end
    local function current() return S.list[selected] end
    local function refresh()
        runtime.Request("indicators")
    end
    local function axis(key,title,lo,hi)
        return {type="slider",name=title,min=lo,max=hi,step=1,
            default=function()
                local x,y=S.GroupPosition(selected)
                return key=="x" and x or y
            end,
            disabled=function() return not current() end,
            getFunc=function()
                local t=current()
                if not t then return 0 end
                local x,y=S.Position(selected,t)
                return key=="x" and x or y
            end,
            setFunc=function(value)
                local t=current()
                if not t then return end
                local x,y=S.Position(selected,t)
                local ax,ay=S.GroupPosition(selected)
                local id=tostring(t.id)
                if key=="x" then x=tonumber(value) or ax else y=tonumber(value) or ay end
                if x==ax and y==ay then
                    cfg.setPositions[id]=nil
                else
                    cfg.setPositions[id]={x=x,y=y}
                end
                refresh()
            end}
    end
    options[#options+1]={type="submenu",name=L("Posición individual de conjuntos"),controls={
        {type="description",text=L("El icono 1 inicia la fila. Mover un icono lo separa del grupo y guarda su posición para ese conjunto.")},
        {type="dropdown",name=L("Icono que quieres mover"),choices=choices,default=choices[1],
            getFunc=function() return choices[selected] end,
            setFunc=function(value)
                for n,label in ipairs(choices) do
                    if value==label then selected=n break end
                end
            end},
        {type="description",text=function()
            local t=current()
            if not t then return L("No hay un conjunto en esta posición.") end
            local name=GetItemSetName and GetItemSetName(t.id)
            local mode=cfg.setPositions[tostring(t.id)] and L("Individual") or L("En grupo")
            return (name and name~="" and name or t.rule.name).." · "..mode
        end},
        axis("x",L("Horizontal (X)"),-1600,1600),
        axis("y",L("Vertical (Y)"),-1200,600),
        {type="button",name=L("Volver a unir este icono al grupo"),func=function()
            local t=current()
            if t then cfg.setPositions[tostring(t.id)]=nil refresh() end
        end},
        {type="button",name=L("Volver a unir todos los iconos al grupo"),func=function()
            cfg.setPositions={}
            refresh()
        end},
    }}
    options[#options+1]={type="submenu",name=L("Desequilibrio del objetivo"),controls={
        field("showBalance",L("Mostrar desequilibrio del objetivo")),
        field("balanceX",L("Horizontal (X)"),-1200,1200,1),
        field("balanceY",L("Vertical (Y)"),-1000,500,1),
        field("balanceSize",L("Tamaño del icono"),24,96,1),
        field("balanceOpacity",L("Opacidad del desequilibrio (%)"),10,100,1),
    }}
end
