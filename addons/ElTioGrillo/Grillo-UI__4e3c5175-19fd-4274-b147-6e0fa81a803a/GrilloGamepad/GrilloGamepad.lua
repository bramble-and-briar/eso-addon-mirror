local L=GrilloGamepadRuntime.L or function(text) return text end
local addon = "GrilloGamepad"
local events = EVENT_MANAGER
local saved
local active = false
local originalWidth
local spacing = 10
local mover, unlocked, dragging
local function positionBar(x,y)
    local bar=ZO_ActionBar1
    local ok,point,relative,relativePoint,oldX,oldY=bar:GetAnchor(0)
    if ok and point==BOTTOM and relative==GuiRoot and relativePoint==BOTTOM
        and oldX==x and oldY==y then return end
    bar:ClearAnchors()
    bar:SetAnchor(BOTTOM,GuiRoot,BOTTOM,x,y)
end
local function raiseBar(height)
    if not ZO_ActionBar1 or dragging or FancyActionBar or not saved.enabled then return end
    local base=IsInGamepadPreferredMode() and -25 or 0
    positionBar(saved.barX or 0,saved.barY or (base-height))
end
local sizes = {}
local function playing(timeline)
    return timeline and timeline:IsPlaying()
end

local function fit(control, w, h)
    if not control then return end
    if math.abs(control:GetWidth()-w)>0.5 or math.abs(control:GetHeight()-h)>0.5 then
        control:SetDimensions(w,h)
        return true
    end
end

local function stabilize(index, button)
    local size = sizes[index]
    if not active or not size or not button or button.slot~=size.slot then return end
    if playing(button.hotbarSwapAnimation) or playing(button.bounceAnimation)
        or playing(button.iconBounceAnimation) then return end
    fit(button.slot,size.w,size.h)
    local changed = fit(button.flipCard,size.face,size.face)
    fit(button.icon,size.face,size.face)
    if changed and button.ApplySwapAnimationStyle then button:ApplySwapAnimationStyle() end
end
local first = (ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2) + 1
local last = first + 4
local pending = 0
local function message(text)
    d("|c99DB72Grillo UI|r  " .. text)
end

local function status()
    if not saved.enabled then return L("Desactivado.") end
    if FancyActionBar then
        return L("En pausa. Desactiva FancyActionBar+ y Grillo HUD Plus+ para probar esta barra.")
    end
    if IsInGamepadPreferredMode() or active then return L("Interfaz de combate activa.") end
    return L("Esperando la barra de habilidades de ESO.")
end

local gamepadTemplate = "ZO_ActionButton_Gamepad_Template"
local fontNames = GrilloGamepadRuntime.NumberFonts
local styled = {}
local watched = {}
local function finishStyle(b)
    b.button:SetNormalTexture("")
    b.button:SetPressedTexture("")
    local trim = b.slot:GetNamedChild("Decoration")
    if trim then trim:SetHidden(true) end
    local frame = b.slot:GetNamedChild("Backdrop")
    if frame then frame:SetHidden(true) end
    if b.SetShowBindingText then b:SetShowBindingText(true) end
end

local function watchStyle(b)
    if watched[b] then return end
    -- Slot refreshes can apply the keyboard template between row updates.
    -- Restore the visual template in the same call without re-entering ApplyStyle.
    SecurePostHook(b, "ApplyStyle", function(_, template)
        if not active or not saved.enabled or FancyActionBar or IsInGamepadPreferredMode() then return end
        if template ~= "ZO_ActionButton_Keyboard_Template" then return end
        ApplyTemplateToControl(b.slot, gamepadTemplate)
        finishStyle(b)
        if b.ApplySwapAnimationStyle then b:ApplySwapAnimationStyle() end
    end)
    watched[b] = true
end

local function style()
    if not saved.enabled or FancyActionBar or not ZO_ActionBar1 then return end
    if IsInGamepadPreferredMode() then
        active, originalWidth = false, nil
        styled={}
        return
    end
    local slots = {}
    for index = first, last do
        local b = ZO_ActionBar_GetButton(index)
        if not (b and b.ApplyStyle and b.slot and b.button) then return end
        slots[index] = b
    end
    if not originalWidth then originalWidth = ZO_ActionBar1:GetWidth() end
    local delta = 0
    for index = first, last do
        local b = slots[index]
        if not active then delta = delta - b.slot:GetWidth() end
        b:ApplyStyle(gamepadTemplate)
        local face = ZO_GAMEPAD_ACTION_BUTTON_SIZE or (b.flipCard and b.flipCard:GetWidth())
        if face and face>0 then
            sizes[index]={slot=b.slot,w=b.slot:GetWidth(),h=b.slot:GetHeight(),face=face}
        end
        if not active then delta = delta + b.slot:GetWidth() end
        finishStyle(b)
        watchStyle(b)
    end
    if not active then ZO_ActionBar1:SetWidth(originalWidth + delta + (last-first)*(spacing-2)) end
    active = true
end

local function schedule()
    pending = pending + 1
    local ticket = pending
    zo_callLater(function()
        if ticket == pending then style() end
    end, 120)
end

local function used(_,index)
    if index and index>=first and index<=last and not FancyActionBar then
        GrilloGamepadRuntime.Cast(index,ZO_ActionBar_GetButton(index))
    end
end

local initialX,initialY = 1.3430175781,-170.3992919922
local defaults = {enabled=true, second=true, size=85, opacity=49, gap=4, timers=true,
    moveEffects=true, effectsX=0, effectsY=8, showSets=true, setGlow=true,
    showBalance=true, setGap=9,setDirection=1,setOpacity=100,balanceOpacity=100,
    setsFollowWeapons=true, setX=-265, setY=-20, setSize=58,
    readyWave=true, expiryFlash=true, durationFill=true, castFlash=true, pressSink=true, setFlash=true,
    setActive={r=.22,g=.94,b=.36},setCooldown={r=.77,g=.44,b=1},
    setReady={r=1,g=.77,b=.15},setResource={r=.26,g=.83,b=1},
    setInactive={r=.63,g=.65,b=.69},setDetails=true,
    waveExpansion=65, waveIntensity=90, waveDuration=500,
    beamColor={r=1,g=1,b=1},
    fxColor={r=1,g=0.78,b=0.24},
    padSize=32, timerOpacity=92, font=fontNames[1],
    activeColor={r=220/255,g=216/255,b=34/255},
    stackColor={r=220/255,g=216/255,b=34/255},
    inactiveColor={r=1,g=0.87,b=0.28}}
-- Console defaults are unpacked as an array. PC defaults use named channels.
local function normalizeColor(key,value)
    local fallback=defaults[key]
    local v=type(value)=="table" and value or {}
    local function channel(name,index)
        return math.max(0,math.min(1,tonumber(v[name]) or tonumber(v[index]) or fallback[name]))
    end
    return {r=channel("r",1),g=channel("g",2),b=channel("b",3)}
end
local cells, suppressed = {}, {}
local wm = WINDOW_MANAGER
local pointer, pointerAnchor
local function updatePointer(slot, single)
    local swap = ZO_ActionBar1:GetNamedChild("WeaponSwap")
    if swap then
        if suppressed[swap]==nil then suppressed[swap]=swap:GetAlpha() end
        if swap:GetAlpha()~=0 then swap:SetAlpha(0) end
    end
    if single or not slot then
        if pointer then pointer:SetHidden(true) end
        return
    end
    if not pointer then
        pointer=wm:CreateControl(nil,ZO_ActionBar1,CT_TEXTURE)
        pointer:SetTexture("GrilloGamepad/textures/activeBar.dds")
        pointer:SetDimensions(16,20)
        pointer:SetDrawLayer(DL_OVERLAY)
        pointer:SetMouseEnabled(false)
    end
    if pointerAnchor~=slot then
        pointer:ClearAnchors()
        pointer:SetAnchor(RIGHT,slot,LEFT,-5,0)
        pointerAnchor=slot
    end
    pointer:SetHidden(false)
end

local function followHandle()
    local x,y=mover:GetCenter()
    saved.barX=mover.startX+x-mover.originX
    saved.barY=mover.startY+y-mover.originY
    positionBar(saved.barX,saved.barY)
end

local function createMover()
    mover=wm:CreateTopLevelWindow("GrilloGamepadBarMover")
    mover:SetHidden(true)
    mover:SetDrawTier(DT_HIGH)
    mover:SetClampedToScreen(true)
    mover:SetMovable(true)
    mover:SetMouseEnabled(true)
    local background=wm:CreateControl(nil,mover,CT_BACKDROP)
    background:SetAnchorFill(mover)
    background:SetCenterColor(0.04,0.18,0.12,0.42)
    background:SetEdgeTexture("",1,1,2)
    background:SetEdgeColor(0.65,1,0.56,1)
    background:SetMouseEnabled(false)
    local title=wm:CreateControl(nil,mover,CT_LABEL)
    GrilloGamepadRuntime.NumberFont(title,"Univers 67",18)
    title:SetText(L("Arrastra las barras"))
    title:SetAnchor(CENTER,mover,CENTER)
    title:SetMouseEnabled(false)
    mover:SetHandler("OnMoveStart",function(self)
        local _,_,_,_,x,y=ZO_ActionBar1:GetAnchor(0)
        self.startX,self.startY=x or 0,y or 0
        self.originX,self.originY=self:GetCenter()
        dragging=true
        self:SetHandler("OnUpdate",followHandle)
    end)
    mover:SetHandler("OnMoveStop",function(self)
        if not dragging then return end
        followHandle()
        self:SetHandler("OnUpdate",nil)
        dragging=false
        self.attached=nil
    end)
end

local function updateMover(center,size,extra)
    if not unlocked then return end
    if not mover then createMover() end
    if dragging then return end
    -- The drag handle must not inherit movement from the bar it drives.
    local cx,cy=center:GetCenter()
    local x,y=cx-GuiRoot:GetLeft(),cy-GuiRoot:GetTop()+extra/2
    if mover.attached~=center or mover.extra~=extra or mover.width~=size
        or mover.x~=x or mover.y~=y then
        mover:ClearAnchors()
        mover:SetDimensions(size*5+spacing*4,size+extra)
        mover:SetAnchor(CENTER,GuiRoot,TOPLEFT,x,y)
        mover.x,mover.y=x,y
        mover.attached,mover.extra,mover.width=center,extra,size
    end
    mover:SetHidden(ZO_ActionBar1:IsHidden())
end

local function makeCell()
    local box = wm:CreateControl(nil, ZO_ActionBar1, CT_BACKDROP)
    box:SetMouseEnabled(false)
    box:SetCenterColor(0.035,0.03,0.025,0.92)
    box:SetEdgeColor(0,0,0,0)
    local icon = wm:CreateControl(nil,box,CT_TEXTURE)
    icon:SetAnchor(TOPLEFT,box,TOPLEFT,2,2)
    icon:SetAnchor(BOTTOMRIGHT,box,BOTTOMRIGHT,-2,-2)
    return {box=box,icon=icon}
end

local resetEffects=GrilloGamepadRuntime.ResetEffects
local trackEffect=GrilloGamepadRuntime.TrackEffect
local stopIdle=GrilloGamepadRuntime.StopIdle

-- Let ESO own the binding and its visibility. Only resize its control.
local padLabels={}
local function restorePadLabel(i)
    local entry=padLabels[i]
    if not entry then return end
    if entry.label:GetScale()==entry.applied then entry.label:SetScale(entry.original) end
    padLabels[i]=nil
end
local function clearPadLabels()
    for i in pairs(padLabels) do restorePadLabel(i) end
end
local function updatePadLabel(i,button)
    local label=button and button.buttonText
    local entry=padLabels[i]
    if entry and entry.label~=label then restorePadLabel(i) entry=nil end
    if not label then return end
    if not entry then
        entry={label=label,original=label:GetScale()}
        padLabels[i]=entry
    end
    -- Native gamepad key textures use a 32-unit reference size.
    local scale=entry.original*saved.padSize/32
    if math.abs(label:GetScale()-scale)>0.001 then label:SetScale(scale) end
    entry.applied=label:GetScale()
end

local function hideCells()
    if GrilloGamepadRuntime.AnchorChannel then GrilloGamepadRuntime.AnchorChannel(nil) end
    GrilloGamepadRuntime.IndicatorAnchor(nil,0)
    clearPadLabels()
    resetEffects()
    if pointer then pointer:SetHidden(true) end
    if mover then mover:SetHidden(true) end
    GrilloGamepadHUD.hasSecond=false
    raiseBar(0)
    for _,cell in pairs(cells) do cell.box:SetHidden(true) end
end

local function releaseNative()
    for control,alpha in pairs(suppressed) do
        control:SetAlpha(alpha)
        suppressed[control]=nil
    end
end

-- ESO can briefly lock weapon swapping and return incomplete slot data.
-- Keep one snapshot per weapon pair, including intentionally empty slots.
local snapshots = {}
local previous, lockSince, missingSince
local visible, changingUntil = false, 0
local function remember(category)
    local row = snapshots[category] or {}
    for i=first,last do
        local texture = IsSlotUsed(i,category) and GetSlotTexture(i,category)
        row[i] = texture and texture~="" and texture or false
    end
    snapshots[category] = row
end

local runtime=GrilloGamepadRuntime
local nextSnapshot=0
local function invalidateSlots() nextSnapshot=0 runtime.Request("row") end
local function updateRow()
    if not runtime.visible then return end
    if not ZO_ActionBar1 or (not active and not IsInGamepadPreferredMode()) or not saved.enabled or FancyActionBar then
        visible = false
        hideCells()
        releaseNative()
        return
    end
    local now = GetFrameTimeMilliseconds()
    local current = GetActiveHotbarCategory()
    local other
    if current == HOTBAR_CATEGORY_PRIMARY then other = HOTBAR_CATEGORY_BACKUP
    elseif current == HOTBAR_CATEGORY_BACKUP then other = HOTBAR_CATEGORY_PRIMARY end
    if not other then
        missingSince = missingSince or now
        if visible and saved.second and now-missingSince<450 then return end
        visible,previous = false,nil
        hideCells()
        releaseNative()
        return
    end
    missingSince = nil
    if previous and previous~=current then changingUntil=now+450 invalidateSlots() end
    previous=current
    local _,locked = GetActiveWeaponPairInfo()
    if locked then lockSince=lockSince or now else lockSince=nil end
    local persistentLock = locked and (not visible or now-lockSince>=1000)
    local single = not saved.second or persistentLock or GetUnitLevel("player") < GetWeaponSwapUnlockedLevel()
    if not single then
        if now>=changingUntil and not locked and now>=nextSnapshot then
            remember(current)
            remember(other)
            nextSnapshot=now+1000
        elseif not snapshots[other] then
            remember(other)
        end
    end
    visible = not single
    GrilloGamepadHUD.hasSecond=visible
    local middle=ZO_ActionBar_GetButton(first+2)
    local center=middle and middle.slot
    if not center then return end
    local size=math.floor(center:GetWidth()*saved.size/100+0.5)
    -- Leave room for the native key labels below the active icons.
    local pad=runtime.GamepadKeys()
    if not pad then clearPadLabels() end
    if GrilloGamepadHUD.SyncKeys then GrilloGamepadHUD.SyncKeys(pad) end
    local gap=saved.gap+(pad and saved.padSize+4 or 19)
    if runtime.AnchorChannel then runtime.AnchorChannel(center) end
    runtime.IndicatorAnchor(center,single and (pad and saved.padSize+4 or 19) or size+gap)
    raiseBar(single and 0 or size+gap)
    updateMover(center,center:GetWidth(),single and 0 or size+gap)
    local previousSlot
    for i=first,last do
        local back = ZO_ActionBar_GetButton(i,other)
        local front = ZO_ActionBar_GetButton(i)
        local slot=front and front.slot
        local ms,phase,final=runtime.SkillTimer(i,current,now,slot~=nil)
        trackEffect(current,i,slot,ms,now,front and front.stackCountText,phase,final,front and front.timerText,now<changingUntil,front and front.countText,false)
        if single or not slot then trackEffect(other,i,nil,0,now) end
        if i==first then updatePointer(front and front.slot,single) end
        if pad then updatePadLabel(i,front) end
        if slot then
            local backdrop=slot:GetNamedChild("Backdrop")
            local decoration=slot:GetNamedChild("Decoration")
            if backdrop and not backdrop:IsHidden() then backdrop:SetHidden(true) end
            if decoration and not decoration:IsHidden() then decoration:SetHidden(true) end
            if front.button and not styled[front.button] then
                front.button:SetNormalTexture("")
                front.button:SetPressedTexture("")
                styled[front.button]=true
            end
        end
        if not IsInGamepadPreferredMode() then stabilize(i,front) end
        if previousSlot and front and front.slot then
            local _,point,relative,relativePoint,x,y=front.slot:GetAnchor(0)
            if point~=LEFT or relative~=previousSlot or relativePoint~=RIGHT or x~=spacing or y~=0 then
                front.slot:ClearAnchors()
                front.slot:SetAnchor(LEFT,previousSlot,RIGHT,spacing,0)
            end
        end
        previousSlot=front and front.slot
        local native = back and (back.slot or back.control)
        if native and front and native~=front.slot and native.GetAlpha and native.SetAlpha then
            if suppressed[native]==nil then suppressed[native]=native:GetAlpha() end
            if native:GetAlpha()~=0 then native:SetAlpha(0) end
        end
        local cell=cells[i]
        if single then
            if cell then cell.box:SetHidden(true) end
        elseif front and front.slot then
            if not cell then cell=makeCell() cells[i]=cell end
            if cell.size~=size or cell.gap~=gap or cell.parent~=center then
                cell.box:ClearAnchors()
                cell.box:SetAnchor(TOP,center,BOTTOM,(i-first-2)*(size+spacing),gap)
                cell.box:SetDimensions(size,size)
                cell.font=nil
                cell.size,cell.gap,cell.parent=size,gap,center
            end
            cell.box:SetHidden(false)
            -- Keep the parent opaque so the label never inherits the icon opacity.
            if cell.opacity~=saved.opacity then
                local alpha=saved.opacity/100
                cell.box:SetCenterColor(0.035,0.03,0.025,0.92*alpha)
                cell.icon:SetAlpha(alpha)
                cell.opacity=saved.opacity
            end
            local texture=snapshots[other][i]
            if cell.texture~=texture or not cell.initialized then
                if texture then cell.icon:SetTexture(texture) end
                cell.icon:SetHidden(not texture)
                cell.texture,cell.initialized=texture,true
            end
            local ms,phase,final=runtime.SkillTimer(i,other,now,texture~=nil)
            trackEffect(other,i,texture and cell.box,ms,now,nil,phase,final,nil,now<changingUntil,back and back~=front and back.countText or nil,true)
            if not texture then runtime.Icon(cell.box,0) end
        end
    end
    stopIdle()
end

local function settingsMenu()
    local menu=LibAddonMenu2
    local id=addon.."Panel"
    menu:RegisterAddonPanel(id,{
        type="panel", name="Grillo UI", displayName="Grillo UI", author="@ElTioGrillo",
        version="0.7.5", registerForRefresh=true, registerForDefaults=true,
    })
    local function option(key,title,lo,hi,reload)
        return {
            type=lo and "slider" or "checkbox", name=title, default=defaults[key],
            min=lo,max=hi,step=1,requiresReload=reload,
            getFunc=function() return saved[key] end,
            setFunc=function(v) saved[key]=v updateRow() end,
            disabled=function()
                if key=="enabled" then return false end
                return not saved.enabled or (key~="second" and key~="timers" and not saved.second)
            end,
        }
    end
    local function refreshNumbers()
        styled={}
        for _,cell in pairs(cells) do cell.font=nil end
        updateRow()
    end
    local function numberColor(key,title,isSet)
        local d=defaults[key]
        return {type="colorpicker",name=title,default={d.r,d.g,d.b,1,r=d.r,g=d.g,b=d.b,a=1},
            getFunc=function()
                local c=saved[key]
                return c.r,c.g,c.b
            end,
            setFunc=function(r,g,b)
                saved[key]=normalizeColor(key,type(r)=="table" and r or {r=r,g=g,b=b})
                if isSet then runtime.Request("indicators")
                elseif key~="beamColor" then refreshNumbers() end
            end}
    end
    local function fxOption(key,title)
        return {type="checkbox",name=title,default=defaults[key],
            getFunc=function() return saved[key] end,
            setFunc=function(v) saved[key]=v runtime.Request("row") runtime.Request("indicators") end}
    end
    local function waveSlider(key,title,minimum,maximum,step)
        return {type="slider",name=title,default=defaults[key],
            min=minimum,max=maximum,step=step,
            getFunc=function() return saved[key] end,
            setFunc=function(value) saved[key]=value end}
    end
    local languages={L("Automático (ESO)"),"Español","English"}
    local options={
        {type="dropdown",name=L("Idioma de Grillo UI"),choices=languages,
         default=languages[1],requiresReload=true,
         tooltip=L("Recarga la interfaz para aplicar el idioma."),
         getFunc=function() return languages[saved.language=="es" and 2 or saved.language=="en" and 3 or 1] end,
         setFunc=function(v) saved.language=v==languages[2] and "es" or v==languages[3] and "en" or "auto" end},
        option("enabled",L("Activar Grillo UI"),nil,nil,true),
        {type="description",text=function() return status() end},
        {type="header",name=L("Barra secundaria")},
        option("second",L("Mostrar las cinco habilidades de la otra barra")),
        {type="description",text=L("La barra activa permanece arriba. La fila inferior se oculta cuando el cambio de armas está bloqueado, por ejemplo con Oakensoul.")},
        option("size",L("Tamaño de la fila inferior (%)"),55,100),
        option("opacity",L("Opacidad de iconos (%)"),20,100),
        option("gap",L("Separación entre filas"),0,45),
        option("timers",L("Mostrar duración de efectos en segundos")),
        option("timerOpacity",L("Opacidad del contador inferior (%)"),20,100),
        {type="submenu",name=L("Efectos de habilidades"),controls={
            {type="description",text=L("El borde aparece cuando termina el efecto de una habilidad usada y vuelve a estar disponible. El aviso dura 2 segundos, aparece una vez por ciclo y se desvanece al final.")},
            fxOption("durationFill",L("Relleno de duración activa en habilidades y conjuntos")),
            fxOption("castFlash",L("Onda al lanzar una habilidad")),
            fxOption("pressSink",L("Comprimir el icono al pulsar")),
            fxOption("setFlash",L("Destello al activar un conjunto")),
            fxOption("readyWave",L("Onda al terminar el efecto")),
            fxOption("expiryFlash",L("Borde animado de habilidades")),
            waveSlider("waveExpansion",L("Expansión de la onda (%)"),0,150,5),
            waveSlider("waveIntensity",L("Intensidad de la onda (%)"),5,100,5),
            waveSlider("waveDuration",L("Duración de la onda (ms)"),200,1500,50),
            numberColor("fxColor",L("Color de la onda expansiva")),
            numberColor("beamColor",L("Tinte del borde dorado")),
        }},
        {type="header",name=L("Números de ambas barras")},
        {type="dropdown",name=L("Fuente de Grillo UI"),choices=fontNames,default=fontNames[1],
            getFunc=function() return saved.font end,
            setFunc=function(v) saved.font=v end,requiresReload=true,
            tooltip=L("Se aplica a todos los números al recargar la interfaz.")},
        numberColor("stackColor",L("Color de las acumulaciones")),
    }
    local function lockBars()
        unlocked,dragging=false,false
        if mover then
            mover:SetHandler("OnUpdate",nil)
            mover:SetHidden(true)
            mover.attached=nil
        end
    end
    table.insert(options,{type="header",name=L("Posición de las barras de habilidades")})
    local function axis(key,title,base,lo,hi)
        table.insert(options,{type="slider",name=title,min=lo,max=hi,step=2,default=base,
            getFunc=function() return saved[key] or base end,
            setFunc=function(v) saved[key]=v updateRow() end})
    end
    axis("barX",L("Horizontal (X)"),0,-800,800)
    axis("barY",L("Vertical (Y)"),-170,-800,0)
    table.insert(options,{type="slider",name=L("Tamaño de los botones"),min=20,max=40,step=2,default=32,
        getFunc=function() return saved.padSize end,
        setFunc=function(v)
            saved.padSize=v
            GrilloGamepadHUD.padSize=v
            if GrilloGamepadHUD.RefreshKeys then GrilloGamepadHUD.RefreshKeys() end
            updateRow()
        end})
    if IsKeyboardUISupported() then
    table.insert(options,{type="description",text=L("Desbloquea las barras, vuelve al juego y activa el cursor para arrastrar el marco verde. La posición se guarda al soltarlo. Vuelve aquí para bloquearlas.")})
    table.insert(options,{type="button",name=L("Desbloquear posición"),width="half",
        disabled=function() return not saved.enabled or FancyActionBar~=nil end,
        func=function() unlocked=true updateRow() end})
    table.insert(options,{type="button",name=L("Bloquear posición"),width="half",
        func=lockBars})
    end
    table.insert(options,{type="button",name=L("Restaurar posición de las barras"),
        func=function()
            lockBars()
            saved.barX,saved.barY=initialX,initialY
            updateRow()
        end})
    if saved.enabled and not FancyActionBar and not GrilloHUDResourceArcsSolidHUD then
        runtime.Indicators(saved,defaults,options)
        options[#options+1]={type="submenu",name=L("Colores de conjuntos"),controls={
            numberColor("setActive",L("Activo"),true),
            numberColor("setCooldown",L("En enfriamiento"),true),
            numberColor("setReady",L("Disponible"),true),
            numberColor("setResource",L("Recursos"),true),
            numberColor("setInactive",L("Barra inactiva"),true),
        }}
        local hudOptions=GrilloGamepadHUD.Initialize()
        for _,item in ipairs(hudOptions) do table.insert(options,item) end
    end
    table.insert(options,{type="button",name=L("Recargar interfaz"),func=function() ReloadUI() end})
    menu:RegisterOptionControls(id,options)
end

events:RegisterForEvent(addon, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= addon then return end
    events:UnregisterForEvent(addon, EVENT_ADD_ON_LOADED)
    -- A missing position in an older profile means automatic placement.
    local accounts = GrilloGamepadSV and GrilloGamepadSV.Default
    local account = accounts and accounts[GetDisplayName()]
    local fresh = not (account and account["$AccountWide"])
    saved = ZO_SavedVars:NewAccountWide("GrilloGamepadSV", 1, nil, defaults)
    runtime.SetLanguage(saved.language)
    runtime.MigrateNumbers(saved)
    saved.hiddenSets=nil
    saved.buffTracker=nil
    saved.hudLayout=nil
    -- Restore pre-editor geometry once, then respect all manual changes.
    if not saved.classicLayout072 then
        saved.barX,saved.barY=initialX,initialY
        saved.size,saved.gap,saved.opacity=defaults.size,defaults.gap,defaults.opacity
        saved.setX,saved.setY,saved.setSize=defaults.setX,defaults.setY,defaults.setSize
        saved.effectsX,saved.effectsY=defaults.effectsX,defaults.effectsY
        saved.moveEffects=defaults.moveEffects
        saved.classicLayout072=true
    end
    runtime.font=saved.font or fontNames[1]
    for _,key in ipairs({"beamColor","fxColor","activeColor","stackColor","inactiveColor",
        "setActive","setCooldown","setReady","setResource","setInactive"}) do
        saved[key]=normalizeColor(key,saved[key])
    end
    if fresh and saved.barX==nil and saved.barY==nil then
        saved.barX,saved.barY=initialX,initialY
    end
    if saved.enabled then
        runtime.Add("row",150,updateRow,function()
            resetEffects()
            if mover then
                mover:SetHandler("OnUpdate",nil)
                mover:SetHidden(true)
                dragging,mover.attached=false,nil
            end
        end,invalidateSlots)
    end
    GrilloGamepadRuntime.ConfigureEffects(saved)
    GrilloGamepadHUD.padSize=saved.padSize
    settingsMenu()
    if not saved.enabled then return end
    if EVENT_HOTBAR_SLOT_UPDATED then events:RegisterForEvent(addon,EVENT_HOTBAR_SLOT_UPDATED,invalidateSlots) end
    if EVENT_ACTION_SLOTS_FULL_UPDATE then events:RegisterForEvent(addon,EVENT_ACTION_SLOTS_FULL_UPDATE,invalidateSlots) end
    local function refreshAvailability() runtime.Request("row") end
    if EVENT_ACTION_UPDATE_COOLDOWNS then events:RegisterForEvent(addon,EVENT_ACTION_UPDATE_COOLDOWNS,refreshAvailability) end
    if EVENT_ACTION_SLOT_STATE_UPDATED then events:RegisterForEvent(addon,EVENT_ACTION_SLOT_STATE_UPDATED,refreshAvailability) end
    local function onSwap()
        changingUntil=GetFrameTimeMilliseconds()+450
        invalidateSlots()
        runtime.Request("row")
        runtime.Request("rings")
    end
    events:RegisterForEvent(addon, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, onSwap)
    events:RegisterForEvent(addon, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, onSwap)
    local warned = false
    events:RegisterForEvent(addon, EVENT_PLAYER_ACTIVATED, function()
        if FancyActionBar and not warned then
            warned = true
            message(status())
        end
        schedule()
    end)
    local function inputChanged()
        if runtime.ChatOpen() then return end
        if not runtime.GamepadKeys() then clearPadLabels() end
        if GrilloGamepadHUD.RefreshKeys then GrilloGamepadHUD.RefreshKeys() end
        runtime.Request("row")
    end
    events:RegisterForEvent(addon, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() if not runtime.ChatOpen() then inputChanged() schedule() end end)
    for _,event in pairs({EVENT_INPUT_TYPE_CHANGED,EVENT_KEYBIND_DISPLAY_MODE_CHANGED,
        EVENT_MOST_RECENT_GAMEPAD_TYPE_CHANGED,EVENT_KEYBINDING_SET,EVENT_KEYBINDING_CLEARED,EVENT_KEYBINDINGS_LOADED}) do
        events:RegisterForEvent(addon,event,inputChanged)
    end
    events:RegisterForEvent(addon, EVENT_ACTION_SLOT_ABILITY_USED, used)
    runtime.Start()
end)
