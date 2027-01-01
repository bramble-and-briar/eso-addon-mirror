local HavocBigPack, TOPLEFT, math, unpack = HavocBigPack, TOPLEFT, math, unpack
-- Havoc BigPack: reticle target display. All information comes from ESO.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,root,dragGrip,drag,nameLabel,classLabel,bar,fill,healthLabel,percentLabel,nativeControl,nativeAlpha
local W,H=340,79
local suppressed,parts=false,{}
local TAG="reticleover"
local gold={.94,.76,.39,1}

local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function label(p,x,y,w,h,font,tint)
    local c=WM:CreateControl(nil,p,CT_LABEL)
    rect(c,p,x,y,w,h);c:SetFont(font);c:SetColor(unpack(tint or gold))
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER);c:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    c:SetMouseEnabled(false);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(3)
    return c
end
local function box(p,x,y,w,h,tint,edge)
    local c=WM:CreateControl(nil,p,CT_BACKDROP)
    rect(c,p,x,y,w,h);c:SetCenterColor(unpack(tint))
    c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(edge or gold));c:SetMouseEnabled(false)
    return c
end
local function position()
    local scale=math.max(.6,math.min(2.5,settings.scale/100))
    local sw,sh=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    settings.x=math.max(0,math.min(settings.x or (sw-W*scale)/2,sw-W*scale))
    settings.y=math.max(25,math.min(settings.y or 90,sh-H*scale))
    root:ClearAnchors();HavocBigPack.StableUI.Anchor(root,TOPLEFT,GuiRoot,TOPLEFT,settings.x,settings.y);HavocBigPack.StableUI.SetScale(root,scale)
end
local function original(hide)
    if not nativeControl and UNIT_FRAMES and UNIT_FRAMES.GetFrame then
        local unitFrame=UNIT_FRAMES:GetFrame(TAG)
        nativeControl=unitFrame and unitFrame.frame
    end
    suppressed=hide and true or false
    if not nativeControl then return end
    if hide then
        if nativeAlpha==nil then
            nativeAlpha=nativeControl:GetAlpha()
            for i=1,nativeControl:GetNumChildren() do
                local c=nativeControl:GetChild(i)
                if c and c.SetAlpha and c.GetAlpha then parts[c]=c:GetAlpha();c:SetAlpha(0) end
            end
        end
        if nativeControl:GetAlpha()~=0 then nativeControl:SetAlpha(0) end
        for c in pairs(parts) do if c:GetAlpha()~=0 then c:SetAlpha(0) end end
    elseif nativeAlpha~=nil then
        for c,alpha in pairs(parts) do if c:GetAlpha()==0 then c:SetAlpha(alpha) end end
        parts={}
        if nativeControl:GetAlpha()==0 then nativeControl:SetAlpha(nativeAlpha) end
        nativeAlpha=nil
    end
end
local function render(name,info,current,maximum,classIcon)
    local player=info and info~=""
    local valid=type(current)=="number" and type(maximum)=="number" and maximum>0
    rect(nameLabel,root,3,0,player and W-112 or W-6,29)
    nameLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    local nameText=name
    if classIcon and classIcon~="" then nameText=nameText.." |t24:24:"..classIcon.."|t" end
    nameLabel:SetText(nameText)
    classLabel:SetText(info or "");classLabel:SetHidden(not player)
    rect(classLabel,root,W-108,0,105,29);classLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    classLabel:SetFont("$(BOLD_FONT)|19|soft-shadow-thick")
    bar:SetHidden(not valid);percentLabel:SetHidden(not valid)
    if not valid then return end
    local ratio=math.max(0,math.min(1,current/maximum))
    rect(bar,root,0,30,W,27)
    rect(percentLabel,bar,W-83,0,76,27);percentLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    rect(healthLabel,bar,8,0,W-95,27);healthLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    fill:SetWidth(math.max(1,(W-4)*ratio));fill:SetHidden(ratio<=0)
    if ratio<=.25 then fill:SetCenterColor(.92,.10,.13,.98) else fill:SetCenterColor(.60,.065,.09,.96) end
    healthLabel:SetText(string.format("%d / %d",current,maximum))
    percentLabel:SetText(string.format("%.1f%%",ratio*100))
end
local function update()
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local editing=settings.enabled and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    local visible=false
    if settings.enabled and hud and DoesUnitExist(TAG) and not IsUnitDead(TAG) then
        local current,maximum=GetUnitPower(TAG,COMBAT_MECHANIC_FLAGS_HEALTH)
        local name=GetUnitName(TAG)
        if name and name~="" then
            local info,classIcon
            if IsUnitPlayer(TAG) then
                local classId=GetUnitClassId(TAG)
                classIcon=classId and classId>0 and ZO_GetClassIcon(classId)
                local level=GetUnitLevel(TAG)
                local cp=GetUnitChampionPoints(TAG)
                local levelText=(cp and cp>0 and level>=50) and ("CP "..tostring(cp)) or ("LV "..tostring(level))
                info=levelText
            end
            render(zo_strformat("<<C:1>>",name),info,current,maximum,classIcon)
            visible=true
        end
    end
    local function activeScene(n) local sc=SCENE_MANAGER:GetScene(n);return sc and sc:GetState()~=SCENE_HIDDEN end
    original(settings.enabled and (activeScene("hud") or activeScene("hudui") or activeScene("havocBigPackInventory")))
    if not visible and editing then render(tr("Vorschau – Ziel","Preview – target"),tr("Klasse | Stufe","Class | Level"),18000,24000);bar:SetHidden(false);percentLabel:SetHidden(false);visible=true end
    root:SetHidden(not visible)
    dragGrip:SetHidden(not editing);dragGrip:SetMouseEnabled(editing and true or false)
    if not editing and drag then drag=nil;dragGrip:SetHandler("OnUpdate",nil) end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Target",EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackTargetSettings",1,nil,{enabled=true,scale=100})
    root=HavocBigPack.StableUI.Create(WM,ADDON.."Target")
    root:SetDimensions(W,H+20);root:SetMouseEnabled(false);root:SetHidden(true);root:SetDrawLayer(DL_OVERLAY)
    nameLabel=label(root,0,0,W,24,"ZoFontWinH4",gold)
    classLabel=label(root,0,24,W,20,"ZoFontGameSmall",{.92,.78,.51,1})
    bar=box(root,0,45,W,27,{.095,.018,.024,.95})
    fill=box(bar,2,2,W-4,23,{.60,.065,.09,.96},{0,0,0,0})
    healthLabel=label(bar,0,0,W,27,"ZoFontGameBold",{1,.96,.89,1})
    percentLabel=label(root,0,72,W,22,"ZoFontGameBold",gold)
    dragGrip=box(root,0,-24,W,22,{.14,.026,.032,.97})
    local tip=label(dragGrip,0,0,W,22,"ZoFontGameSmall",gold);tip:SetText(tr("Ziehen: Position  |  Mausrad: Größe","Drag: position  |  Mouse wheel: scale"))
    dragGrip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT then return end
        local x,y=HavocBigPack.StableUI.Mouse();drag={dx=x-HavocBigPack.StableUI.Left(root),dy=y-HavocBigPack.StableUI.Top(root)}
        dragGrip:SetHandler("OnUpdate",function()
            if drag and not IsInGamepadPreferredMode() then local mx,my=HavocBigPack.StableUI.Mouse();settings.x=mx-drag.dx;settings.y=my-drag.dy;position() end
        end)
    end)
    local function stop(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then drag=nil;dragGrip:SetHandler("OnUpdate",nil) end end
    dragGrip:SetHandler("OnMouseUp",stop)
    dragGrip:SetHandler("OnMouseWheel",function(_,delta) settings.scale=math.max(60,math.min(250,settings.scale+(delta>0 and 5 or -5)));position() end)
    EM:RegisterForEvent(ADDON.."TargetDrag",EVENT_GLOBAL_MOUSE_UP,stop)
    position()
    EM:RegisterForEvent(ADDON.."TargetChanged",EVENT_RETICLE_TARGET_CHANGED,update)
    EM:RegisterForEvent(ADDON.."TargetPower",EVENT_POWER_UPDATE,function(_,unitTag) if unitTag==TAG then update() end end)
    EM:AddFilterForEvent(ADDON.."TargetPower",EVENT_POWER_UPDATE,REGISTER_FILTER_UNIT_TAG,TAG)
    EM:RegisterForUpdate(ADDON.."TargetUpdate",100,update)
    EM:RegisterForUpdate(ADDON.."TargetVisibility",0,function() if suppressed then original(true) end end)
    SLASH_COMMANDS["/havocziel"]=function(arg)
        local n=tonumber(arg)
        if n then settings.scale=math.max(60,math.min(250,n));position()
        elseif arg=="aus" or arg=="off" then settings.enabled=false
        elseif arg=="an" or arg=="on" then settings.enabled=true
        elseif arg=="reset" then settings.x=nil;settings.y=nil;settings.scale=100;position()
        else SetGameCameraUIMode(true) end
        update()
    end
    update()
end
EM:RegisterForEvent(ADDON.."Target",EVENT_ADD_ON_LOADED,loaded)
