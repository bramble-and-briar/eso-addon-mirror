local R=GrilloGamepadRuntime
local B={}
R.BuffTracker=B
local em,wm=EVENT_MANAGER,WINDOW_MANAGER
local cfg,running
local groups={}
local units={}
local native={}
local directions={"Derecha y abajo","Izquierda y abajo","Derecha y arriba","Izquierda y arriba"}
local function suppress(c)
    if c and c.GetAlpha and c.SetAlpha then
        if native[c]==nil then native[c]=c:GetAlpha() end
        if c:GetAlpha()~=0 then c:SetAlpha(0) end
    end
end
local function hideNative()
    local root=ZO_BuffDebuffTopLevel
    if root then suppress(root)
    else
        suppress(ZO_BuffDebuffTopLevelSelfContainer)
        suppress(ZO_BuffDebuffTopLevelTargetContainer)
        suppress(ZO_BuffDebuffContainer)
    end
end
local function tile(parent)
    local box=wm:CreateControl(nil,parent,CT_CONTROL)
    local icon=wm:CreateControl(nil,box,CT_TEXTURE)
    icon:SetAnchorFill(box)
    icon:SetDrawLayer(DL_BACKGROUND)
    local function label(point,x,y)
        local l=wm:CreateControl(nil,box,CT_LABEL)
        l:SetAnchor(point,box,point,x,y)
        l:SetDrawLayer(DL_OVERLAY)
        l:SetDrawLevel(8)
        return l
    end
    local stack=label(TOPRIGHT,-2,1)
    stack:SetColor(1,.84,.24,1)
    return {box=box,icon=icon,time=label(BOTTOM,0,-1),stack=stack}
end
local function clear(g)
    for i=1,g.used do g.pool[i].box:SetHidden(true) end
    g.used=0
end
local function position(g)
    local c=g.cfg
    g.anchor:ClearAnchors()
    g.anchor:SetAnchor(CENTER,GuiRoot,CENTER,c.x,c.y)
    g.anchor:SetDimensions(c.size,c.size)
    g.layout=g.layout+1
end
-- HUD editor contract: the anchor is the first icon, in UI units from screen center.
function B.GetAnchor(key)
    local g=groups[key]
    if g then return g.anchor,g.cfg.x,g.cfg.y end
end
function B.SetPosition(key,x,y)
    local g=groups[key]
    if not g then return end
    g.cfg.x,g.cfg.y=x,y
    position(g)
    R.Request("buffs")
end
local function timer(left)
    if not left then return "" end
    if left>=3600 then return math.ceil(left/3600).."h" end
    if left>=60 then return math.ceil(left/60).."m" end
    if left<3 then return string.format("%.1f",left) end
    return tostring(math.ceil(left))
end
local function draw(g,now)
    local c=g.cfg
    local used=0
    for i=1,g.count do
        local a=g.rows[i]
        local left=a.finish and a.finish-now
        if not left or left>0 then
            used=used+1
            local t=g.pool[used]
            if not t then t=tile(g.anchor) g.pool[used]=t end
            if t.layout~=g.layout then
                local dx,dy=(used-1)%c.columns,math.floor((used-1)/c.columns)
                local pitch=c.size+c.gap
                if c.direction==directions[2] or c.direction==directions[4] then dx=-dx end
                if c.direction==directions[3] or c.direction==directions[4] then dy=-dy end
                t.box:ClearAnchors()
                t.box:SetAnchor(CENTER,g.anchor,CENTER,dx*pitch,dy*pitch)
                t.box:SetDimensions(c.size,c.size)
                R.NumberFont(t.time,"Rajdhani Bold",math.floor(c.size*.46))
                R.NumberFont(t.stack,"Rajdhani Bold",math.floor(c.size*.38))
                t.layout=g.layout
            end
            if t.iconPath~=a.icon then t.icon:SetTexture(a.icon) t.iconPath=a.icon end
            if t.n~=a.n then t.stack:SetText(a.n>0 and tostring(a.n) or "") t.n=a.n end
            local text=timer(left)
            if t.text~=text then t.time:SetText(text) t.text=text end
            R.Icon(t.box,left,a.duration,true)
            if used>g.used then t.box:SetHidden(false) end
        end
    end
    for i=used+1,g.used do g.pool[i].box:SetHidden(true) end
    g.used=used
end
local function scan(u,now)
    u.dirty=false
    u.nextScan=now+2
    u.good.count,u.bad.count=0,0
    if not DoesUnitExist(u.tag) then return end
    for i=1,GetNumBuffs(u.tag) do
        local _,start,finish,_,n,icon,_,kind,_,_,_,_,mine=GetUnitBuffInfo(u.tag,i)
        local g
        if kind==BUFF_EFFECT_TYPE_DEBUFF then g=u.bad
        elseif kind==BUFF_EFFECT_TYPE_BUFF then g=u.good end
        if g and icon and icon~="" then
            local c=g.cfg
            local timed=finish and finish>0 and finish>(start or 0)
            local duration=timed and finish-(start or 0) or nil
            if c.enabled and (not c.mine or mine)
                and ((not timed and not c.noPermanent) or
                    (timed and finish>now and (not c.noLong or duration<=c.limit))) then
                g.count=g.count+1
                local a=g.rows[g.count] or {}
                g.rows[g.count]=a
                a.icon,a.n,a.finish,a.duration=icon,n or 0,timed and finish or nil,duration
            end
        end
    end
end
local function update(ms)
    if not running then return end
    hideNative()
    local now=ms/1000
    for _,u in ipairs(units) do
        if u.dirty or now>=u.nextScan then scan(u,now) end
        draw(u.good,now)
        draw(u.bad,now)
    end
end
local function stop()
    if not running then return end
    running=false
    for _,u in ipairs(units) do
        em:UnregisterForEvent(u.ns,EVENT_EFFECT_CHANGED)
        em:UnregisterForEvent(u.ns,EVENT_RETICLE_TARGET_CHANGED)
        clear(u.good) clear(u.bad)
    end
    for c,alpha in pairs(native) do c:SetAlpha(alpha) native[c]=nil end
end
local function listen(u)
    local function dirty()
        u.dirty=true
        R.Request("buffs")
    end
    dirty()
    em:RegisterForEvent(u.ns,EVENT_EFFECT_CHANGED,dirty)
    em:AddFilterForEvent(u.ns,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,u.tag)
    if u.tag=="reticleover" then
        em:RegisterForEvent(u.ns,EVENT_RETICLE_TARGET_CHANGED,function()
            clear(u.good) clear(u.bad)
            dirty()
        end)
    end
end
local function start()
    if not cfg.enabled or running then return end
    running=true
    hideNative()
    for _,u in ipairs(units) do listen(u) end
end
function B.Enabled() return cfg and cfg.enabled end
function B.Initialize(saved,options)
    saved.buffTracker=saved.buffTracker or {}
    cfg=saved.buffTracker
    if cfg.enabled==nil then cfg.enabled=true end
    options[#options+1]={type="checkbox",name="Efectos personalizados del jugador y del objetivo",
        default=true,getFunc=B.Enabled,setFunc=function(v)
            cfg.enabled=v
            if not v then stop() elseif R.visible then start() end
            R.Request("indicators")
        end}
    local function group(key,title,x,y,bad,direction)
        cfg[key]=cfg[key] or {}
        local c=cfg[key]
        local g={cfg=c,anchor=wm:CreateControl(nil,GuiRoot,CT_CONTROL),pool={},rows={},used=0,count=0,layout=0}
        groups[key]=g
        local controls={}
        local function option(k,name,default,lo,hi,choices)
            if c[k]==nil then c[k]=default end
            controls[#controls+1]={type=choices and "dropdown" or lo and "slider" or "checkbox",
                name=name,default=default,min=lo,max=hi,step=lo and 1 or nil,choices=choices,
                getFunc=function() return c[k] end,setFunc=function(v)
                    c[k]=v
                    position(g)
                    g.unit.dirty=true
                    R.Request("buffs")
                end}
        end
        option("enabled","Mostrar grupo",true)
        option("x","Posición horizontal",x,-1920,1920)
        option("y","Posición vertical",y,-1080,1080)
        option("size","Tamaño de iconos",38,24,80)
        option("gap","Separación",5,0,30)
        option("columns","Columnas",8,1,20)
        option("direction","Crecimiento",directions[direction],nil,nil,directions)
        option("noPermanent","Ocultar efectos permanentes",false)
        option("noLong","Ocultar efectos de larga duración",false)
        option("limit","Duración máxima al filtrar (segundos)",120,5,3600)
        if bad then option("mine","Solo perjuicios aplicados por mí",false) end
        options[#options+1]={type="submenu",name=title,controls=controls}
        position(g)
        return g
    end
    local function unit(tag,good,bad)
        local u={tag=tag,ns="GrilloBuffs"..tag,good=good,bad=bad}
        good.unit,bad.unit=u,u
        units[#units+1]=u
    end
    local a=group("selfBuffs","Jugador · Beneficios",-26,175,false,4)
    local b=group("selfDebuffs","Jugador · Perjuicios",26,175,true,3)
    unit("player",a,b)
    local c=group("targetBuffs","Objetivo · Beneficios",-26,-295,false,2)
    local d=group("targetDebuffs","Objetivo · Perjuicios",26,-295,true,1)
    unit("reticleover",c,d)
    R.Add("buffs",100,update,stop,start)
end
