local HavocBigPack, DL_OVERLAY, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, math, string, tostring, type = HavocBigPack, DL_OVERLAY, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, math, string, tostring, type
local unpack = unpack
-- Havoc BigPack: health, magicka, stamina display and real health shield.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,root,grip,drag,xpFrame,xpFill,xpText,levelText
local nextXP=0
local mountFrame,mountFill,mountText,mountNativeAlpha
local bars,nativeAlpha={},{}
local WIDTH,HEIGHT,STEP=286,28,31
local gold={.94,.76,.39,1}

local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function box(p,tint,edge)
    local c=WM:CreateControl(nil,p,CT_BACKDROP)
    c:SetEdgeTexture("",1,1,1,0);c:SetCenterColor(unpack(tint))
    c:SetEdgeColor(unpack(edge or gold));c:SetMouseEnabled(false)
    return c
end
local function label(p,name,font,tint,align)
    local c=WM:CreateControl(nil,p,CT_LABEL)
    c:SetFont(font or "ZoFontGameBold")
    c:SetText(name or "");c:SetColor(unpack(tint or gold))
    c:SetHorizontalAlignment(align or TEXT_ALIGN_CENTER);c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(4);c:SetMouseEnabled(false)
    return c
end
local function position()
    local scale=clamp(settings.scale,70,250)/100
    local x=settings.x or 38
    local y=settings.y or (HavocBigPack.StableUI.Height()*.62)
    x=clamp(x,4,math.max(4,HavocBigPack.StableUI.Width()-WIDTH*scale-4))
    y=clamp(y,math.ceil(60*scale),math.max(25,HavocBigPack.StableUI.Height()-(STEP*3+14)*scale-4))
    root:ClearAnchors();HavocBigPack.StableUI.Anchor(root,TOPLEFT,GuiRoot,TOPLEFT,x,y)
    HavocBigPack.StableUI.SetScale(root,scale);root:SetDimensions(WIDTH,STEP*3-3)
    settings.x,settings.y=x,y
end
local function native(hide)
    local controls={ZO_PlayerAttributeHealth,ZO_PlayerAttributeMagicka,ZO_PlayerAttributeStamina}
    if hide then
        for _,c in pairs(controls) do
            if c and c.SetAlpha and c.GetAlpha then
                if nativeAlpha[c]==nil then nativeAlpha[c]=c:GetAlpha() end
                if c:GetAlpha()~=0 then c:SetAlpha(0) end
            end
        end
    else
        for c,alpha in pairs(nativeAlpha) do if c:GetAlpha()==0 then c:SetAlpha(alpha) end end
        nativeAlpha={}
    end
end
local function sceneActive(name)
    local s=SCENE_MANAGER:GetScene(name)
    return s and s:GetState()~=SCENE_HIDDEN
end
local function readShield()
    local v=GetUnitAttributeVisualizerEffectInfo("player",ATTRIBUTE_VISUAL_POWER_SHIELDING,STAT_MITIGATION,ATTRIBUTE_HEALTH,COMBAT_MECHANIC_FLAGS_HEALTH)
    return math.max(0,tonumber(v) or 0)
end
local function makeBar(index,power,name,fillColor)
    local main=box(root,{.095,.018,.024,.95})
    rect(main,root,0,(index-1)*STEP,WIDTH,HEIGHT)
    local fill=box(main,fillColor,{0,0,0,0})
    rect(fill,main,2,2,WIDTH-4,HEIGHT-4)
    local shield=box(main,{1,.76,.21,.42},{1,.82,.39,.7})
    shield:SetDrawLayer(DL_OVERLAY);shield:SetHidden(true)
    local title=label(main,name,"ZoFontGameSmall",gold,TEXT_ALIGN_LEFT)
    rect(title,main,7,0,86,HEIGHT)
    local val=label(main,"","ZoFontGameBold",{1,.96,.89,1},TEXT_ALIGN_RIGHT)
    rect(val,main,88,0,WIDTH-97,HEIGHT)
    local shieldText=label(main,"","ZoFontGameSmall",{1,.84,.37,1},TEXT_ALIGN_RIGHT)
    rect(shieldText,main,WIDTH-81,0,74,HEIGHT);shieldText:SetHidden(true)
    return {frame=main,fill=fill,title=title,value=val,shield=shield,shieldText=shieldText,power=power,index=index}
end
local function updateXP()
    local now=GetFrameTimeMilliseconds()
    if now<nextXP then return end
    nextXP=now+350
    local level=GetUnitLevel("player")
    local current,maximum,title
    if level>=50 then
        local cp=GetPlayerChampionPointsEarned()
        title="CP "..tostring(cp)
        current=GetPlayerChampionXP()
        maximum=GetNumChampionXPInChampionPoint(cp)
    else
        title=tr("Stufe ","Level ")..tostring(level)
        current=GetUnitXP("player")
        maximum=GetNumExperiencePointsInLevel(level)
    end
    levelText:SetText(title)
    if type(current)=="number" and type(maximum)=="number" and maximum>0 then
        local ratio=clamp(current/maximum,0,1)
        xpFill:SetWidth(math.max(1,220*ratio));xpFill:SetHidden(ratio<=0)
        xpText:SetText(string.format("%.1f%%",ratio*100))
    else xpFill:SetHidden(true);xpText:SetText("-") end
end
local function stopDrag() if drag then drag=nil;grip:SetHandler("OnUpdate",nil) end end
local function update()
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local managed=sceneActive("hud") or sceneActive("hudui") or sceneActive("havocBigPackInventory")
    local valid=settings.enabled and not IsUnitDead("player")
    local visible=valid and hud
    local editing=visible and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    if visible then
        for _,bar in ipairs(bars) do
            local current,maximum=GetUnitPower("player",bar.power)
            if not current or not maximum or maximum<=0 then visible=false;valid=false;break end
            local ratio=clamp(current/maximum,0,1)
            bar.fill:SetHidden(ratio<=0)
            bar.fill:SetWidth(math.max(1,(WIDTH-4)*ratio))
            bar.value:SetText(string.format("%d / %d",current,maximum))
            if bar.index==1 then
                local shield=readShield()
                bar.shield:SetHidden(shield<=0);bar.shieldText:SetHidden(shield<=0)
                if shield>0 then
                    local sw=(WIDTH-4)*clamp(shield/maximum,0,1)
                    rect(bar.shield,bar.frame,WIDTH-2-sw,2,math.max(1,sw),HEIGHT-4)
                    bar.shieldText:SetText("+"..tostring(math.floor(shield)))
                    rect(bar.value,bar.frame,65,0,WIDTH-152,HEIGHT)
                else rect(bar.value,bar.frame,88,0,WIDTH-97,HEIGHT) end
            end
        end
    end
    if visible then updateXP() end
    local mounted=visible and IsMounted()
    local amount,total
    if mounted then amount,total=GetUnitPower("player",COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA) end
    local mountValid=mounted and type(amount)=="number" and type(total)=="number" and total>0
    mountFrame:SetHidden(not mountValid)
    if mountValid then
        local ratio=clamp(amount/total,0,1)
        mountFill:SetWidth(math.max(1,220*ratio));mountFill:SetHidden(ratio<=0)
        mountText:SetText(string.format("%d / %d",amount,total))
    end
    if ZO_PlayerAttributeMountStamina then
        local c=ZO_PlayerAttributeMountStamina
        if mountValid then
            if mountNativeAlpha==nil then mountNativeAlpha=c:GetAlpha() end
            if c:GetAlpha()~=0 then c:SetAlpha(0) end
        elseif mountNativeAlpha~=nil then
            if c:GetAlpha()==0 then c:SetAlpha(mountNativeAlpha) end
            mountNativeAlpha=nil
        end
    end
    root:SetHidden(not visible)
    grip:SetHidden(not editing);grip:SetMouseEnabled(editing and true or false)
    if not editing then stopDrag() end
    native(valid and managed)
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Resources",EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackResourcesSettings",1,nil,{enabled=true,scale=100})
    root=HavocBigPack.StableUI.Create(WM,ADDON.."Resources")
    root:SetMouseEnabled(false);root:SetHidden(true);root:SetDrawLayer(DL_OVERLAY)
    bars[1]=makeBar(1,COMBAT_MECHANIC_FLAGS_HEALTH,tr("Leben","Health"),{.62,.075,.09,.96})
    bars[2]=makeBar(2,COMBAT_MECHANIC_FLAGS_MAGICKA,tr("Magicka","Magicka"),{.10,.28,.66,.97})
    bars[3]=makeBar(3,COMBAT_MECHANIC_FLAGS_STAMINA,tr("Ausdauer","Stamina"),{.12,.51,.22,.97})
    xpFrame=box(root,{.095,.018,.024,.95})
    rect(xpFrame,root,(WIDTH-224)/2,-18,224,14)
    xpFill=box(xpFrame,{.80,.55,.13,.98},{0,0,0,0});rect(xpFill,xpFrame,2,2,220,10)
    xpText=label(xpFrame,"","$(BOLD_FONT)|12|soft-shadow-thick",{1,.96,.89,1});xpText:SetAnchorFill(xpFrame)
    levelText=label(root,"","ZoFontGameBold",gold);rect(levelText,root,0,-40,WIDTH,20)
    mountFrame=box(root,{.095,.018,.024,.95});rect(mountFrame,root,(WIDTH-224)/2,STEP*3,224,14)
    mountFill=box(mountFrame,{.66,.47,.21,.98},{0,0,0,0});rect(mountFill,mountFrame,2,2,220,10)
    mountText=label(mountFrame,"","$(BOLD_FONT)|12|soft-shadow-thick",{1,.96,.89,1});mountText:SetAnchorFill(mountFrame);mountFrame:SetHidden(true)
    grip=box(root,{.14,.026,.032,.97});rect(grip,root,0,-65,WIDTH,23)
    local title=label(grip,tr("Ziehen: Position  |  Mausrad: Größe","Drag: position  |  Mouse wheel: scale"),"ZoFontGameSmall",gold)
    title:SetAnchorFill(grip)
    grip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT then return end
        local x,y=HavocBigPack.StableUI.Mouse();drag={dx=x-HavocBigPack.StableUI.Left(root),dy=y-HavocBigPack.StableUI.Top(root)}
        grip:SetHandler("OnUpdate",function()
            if not drag or IsInGamepadPreferredMode() then return end
            local mx,my=HavocBigPack.StableUI.Mouse();settings.x=mx-drag.dx;settings.y=my-drag.dy;position()
        end)
    end)
    grip:SetHandler("OnMouseUp",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    grip:SetHandler("OnMouseWheel",function(_,delta) settings.scale=clamp(settings.scale+(delta>0 and 5 or -5),70,250);position() end)
    EM:RegisterForEvent(ADDON.."ResourceDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    position()
    SLASH_COMMANDS["/havocbigpackwerte"]=function(arg)
        local n=tonumber(arg)
        if n then settings.scale=clamp(n,70,250);position()
        elseif arg=="reset" then settings.x=nil;settings.y=nil;settings.scale=100;position()
        elseif arg=="aus" then settings.enabled=false
        elseif arg=="an" then settings.enabled=true
        else SetGameCameraUIMode(true) end
        update()
    end
    for _,sceneName in ipairs({"hud","hudui","havocBigPackInventory"}) do
        local scene=SCENE_MANAGER:GetScene(sceneName)
        if scene then scene:RegisterCallback("StateChange",function() update() end) end
    end
    EM:RegisterForUpdate(ADDON.."ResourcesUpdate",100,update)
    EM:RegisterForEvent(ADDON.."ResourcePower",EVENT_POWER_UPDATE,function(_,unitTag) if unitTag=="player" then update() end end)
    EM:AddFilterForEvent(ADDON.."ResourcePower",EVENT_POWER_UPDATE,REGISTER_FILTER_UNIT_TAG,"player")
    update()
end
EM:RegisterForEvent(ADDON.."Resources",EVENT_ADD_ON_LOADED,loaded)
