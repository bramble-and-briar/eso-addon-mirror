-- Native player effects, equipment and target status use independent anchors.
local runtime=GrilloGamepadRuntime
local em=EVENT_MANAGER
local ns="GrilloGamepadIndicators"
local cfg,center,depth,root
local original,container,anchorX,anchorY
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
    original,container,anchorX,anchorY=nil,nil,nil,nil
end

local function placeEffects()
    local c=ZO_BuffDebuffTopLevelSelfContainer or
        (ZO_BuffDebuffTopLevel and ZO_BuffDebuffTopLevel:GetNamedChild("SelfContainer"))
    if (runtime.BuffTracker and runtime.BuffTracker.Enabled()) or not cfg.moveEffects or not center or not c then restore() return end
    if c~=container then
        restore()
        local anchors={}
        for i=0,(c.GetNumAnchors and c:GetNumAnchors() or 1)-1 do
            local ok,p,r,q,x,y=c:GetAnchor(i)
            if ok then anchors[#anchors+1]={p,r,q,x,y} end
        end
        if #anchors==0 then return end
        container,original=c,anchors
    end
    local ok,p,r,q,x,y=c:GetAnchor(0)
    local ours=ok and p==TOP and r==GuiRoot and q==TOPLEFT and x==anchorX and y==anchorY
    local cx=center:GetCenter()
    local height=math.max(50,c:GetHeight())
    local left=GuiRoot:GetLeft()
    local top=GuiRoot:GetTop()
    local nx=math.floor(cx-left+cfg.effectsX+0.5)
    local ny=math.floor(math.max(0,math.min(center:GetBottom()+depth+cfg.effectsY,
        GuiRoot:GetBottom()-height-4)-top)+0.5)
    if ours and nx==anchorX and ny==anchorY then return end
    c:ClearAnchors()
    c:SetAnchor(TOP,GuiRoot,TOPLEFT,nx,ny)
    anchorX,anchorY=nx,ny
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
    local b=tile.box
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
    if tile.value~=caption then tile.text:SetText(caption) tile.value=caption end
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
    local x,y,size=cfg.setX,cfg.setY,cfg.setSize
    S.Draw(now,center,tiles,makeTile,paint)
    if cfg.showBalance and DoesUnitExist("reticleover") and not IsUnitDead("reticleover")
        and (not IsUnitAttackable or IsUnitAttackable("reticleover")) then
        local state,value=balance(now)
        targetTile=targetTile or makeTile()
        runtime.Icon(targetTile.box,0)
        paint(targetTile,x+size+8,y,math.floor(size*.8),"/esoui/art/icons/ability_debuff_offbalance.dds",state,value)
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
function runtime.Indicators(saved,defaults,options)
    cfg=saved
    cfg.hiddenSets=cfg.hiddenSets or {}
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
                cfg[key]=v
                if key=="setDetails" then runtime.Request("indicators") return end
                if key=="setGlow" then
                    if not v then clearLights() end
                    runtime.Request("indicators")
                    return
                end
                if (runtime.BuffTracker and runtime.BuffTracker.Enabled()) or not cfg.moveEffects then restore() end
                if runtime.visible then hide() show() runtime.Request("indicators") end
            end}
    end
    options[#options+1]={type="submenu",name="Efectos activos y conjuntos",controls={
        field("moveEffects","Mover efectos del jugador debajo de las barras"),
        field("effectsX","Efectos Â· posiciÃ³n horizontal",-800,800,5),
        field("effectsY","Efectos Â· separaciÃ³n vertical",-200,300,2),
        field("showSets","Mostrar conjuntos con seguimiento"),
        field("setGlow","Borde animado de conjuntos"),
        field("setDetails","Mostrar datos secundarios de los conjuntos"),
        field("showBalance","Mostrar desequilibrio del objetivo"),
        field("setX","Conjuntos Â· posiciÃ³n horizontal",-800,800,5),
        field("setY","Conjuntos Â· posiciÃ³n vertical",-500,150,5),
        field("setSize","TamaÃ±o de los iconos",36,80,2),
    }}

    local choices={}
    local function toggle(id,title)
        local key=tostring(id)
        return {type="checkbox",name=title,default=true,
            getFunc=function() return not cfg.hiddenSets[key] end,
            setFunc=function(value)
                cfg.hiddenSets[key]=not value or nil
                dirty()
            end}
    end
    for id,rule in pairs(S.active) do
        local name=type(GetItemSetName)=="function" and GetItemSetName(id)
        choices[#choices+1]=toggle(id,name and name~="" and name or rule.name)
    end
    table.sort(choices,function(a,b) return a.name<b.name end)
    -- Short top-level sections work in the console settings adapter as well.
    for first=1,#choices,25 do
        local group={}
        for j=first,math.min(first+24,#choices) do group[#group+1]=choices[j] end
        local range=first.." - "..(first+#group-1)
        options[#options+1]={type="submenu",name="Conjuntos visibles ("..range..")",controls=group}
    end
end
