local HavocBigPack, DL_OVERLAY, TOPLEFT, math, unpack = HavocBigPack, DL_OVERLAY, TOPLEFT, math, unpack
-- Havoc BigPack: local companion health display.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,root,dragGrip,drag,nameLabel,levelLabel,bar,fill,shield,life,pct
local nativeControl,nativeAlpha
local W,H=278,52
local gold={.94,.76,.39,1}

local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function box(p,x,y,w,h,tint,edge)
    local c=WM:CreateControl(nil,p,CT_BACKDROP);rect(c,p,x,y,w,h)
    c:SetEdgeTexture("",1,1,1,0);c:SetCenterColor(unpack(tint));c:SetEdgeColor(unpack(edge or gold));c:SetMouseEnabled(false)
    return c
end
local function label(p,x,y,w,h,font,tint,align)
    local c=WM:CreateControl(nil,p,CT_LABEL);rect(c,p,x,y,w,h)
    c:SetFont(font);c:SetColor(unpack(tint or gold));c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(3);c:SetMouseEnabled(false)
    return c
end
local function position()
    local scale=math.max(.6,math.min(2.5,settings.scale/100))
    local sw,sh=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    settings.x=math.max(0,math.min(settings.x or 34,sw-W*scale))
    settings.y=math.max(25,math.min(settings.y or 420,sh-H*scale))
    root:ClearAnchors();HavocBigPack.StableUI.Anchor(root,TOPLEFT,GuiRoot,TOPLEFT,settings.x,settings.y);HavocBigPack.StableUI.SetScale(root,scale)
end
local function native(hide)
    local member=UNIT_FRAMES and UNIT_FRAMES.GetFrame and UNIT_FRAMES:GetFrame("companion")
    local c=member and member.frame
    if nativeControl~=c and nativeControl and nativeAlpha~=nil then
        if nativeControl:GetAlpha()==0 then nativeControl:SetAlpha(nativeAlpha) end
        nativeAlpha=nil
    end
    nativeControl=c
    if not c then return end
    if hide then
        if nativeAlpha==nil then nativeAlpha=c:GetAlpha() end
        if c:GetAlpha()~=0 then c:SetAlpha(0) end
    elseif nativeAlpha~=nil then
        if c:GetAlpha()==0 then c:SetAlpha(nativeAlpha) end
        nativeAlpha=nil
    end
end
local function update()
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local actual=settings.enabled and hud and DoesUnitExist("companion") and HasActiveCompanion()
    local editing=settings.enabled and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    local preview=editing and not actual
    local visible=actual or preview
    root:SetHidden(not visible);dragGrip:SetHidden(not editing);dragGrip:SetMouseEnabled(editing and true or false)
    if not editing and drag then drag=nil;dragGrip:SetHandler("OnUpdate",nil) end
    native(actual)
    if not visible then return end
    local name,level,current,maxHealth,classId
    if preview then name=tr("Begleiter – Vorschau","Companion – preview");level=20;current=19000;maxHealth=25000
    else
        name=GetUnitName("companion")
        level=GetActiveCompanionLevelInfo()
        current,maxHealth=GetUnitPower("companion",COMBAT_MECHANIC_FLAGS_HEALTH)
        classId=GetUnitClassId("companion")
    end
    local texture=classId and classId>0 and ZO_GetClassIcon(classId)
    name=zo_strformat("<<C:1>>",name or "")
    if texture and texture~="" then name=name.." |t20:20:"..texture.."|t" end
    nameLabel:SetText(name);levelLabel:SetText("LV "..tostring(level or "-"))
    local valid=current and maxHealth and maxHealth>0
    local ratio=valid and math.max(0,math.min(1,current/maxHealth)) or 0
    fill:SetHidden(not valid or ratio<=0);fill:SetWidth(math.max(1,(W-4)*ratio));fill:SetCenterColor(ratio<=.25 and .92 or .62,ratio<=.25 and .10 or .075,.09,.96)
    life:SetText(valid and string.format("%d / %d",current,maxHealth) or "-")
    pct:SetText(valid and string.format("%.0f%%",ratio*100) or "-")
    local shieldValue=actual and valid and GetUnitAttributeVisualizerEffectInfo("companion",ATTRIBUTE_VISUAL_POWER_SHIELDING,STAT_MITIGATION,ATTRIBUTE_HEALTH,COMBAT_MECHANIC_FLAGS_HEALTH) or 0
    shield:SetHidden(not shieldValue or shieldValue<=0)
    if shieldValue and shieldValue>0 then local width=(W-4)*math.min(1,shieldValue/maxHealth);rect(shield,bar,W-2-width,2,math.max(1,width),21) end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Companion",EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackCompanionSettings",1,nil,{enabled=true,scale=100})
    root=HavocBigPack.StableUI.Create(WM,ADDON.."Companion")
    root:SetDimensions(W,H);root:SetMouseEnabled(false);root:SetHidden(true);root:SetDrawLayer(DL_OVERLAY)
    nameLabel=label(root,3,0,W-100,24,"ZoFontGameBold",gold)
    levelLabel=label(root,W-98,0,95,24,"ZoFontGameBold",gold,TEXT_ALIGN_RIGHT)
    bar=box(root,0,25,W,25,{.095,.018,.024,.95})
    fill=box(bar,2,2,W-4,21,{.62,.075,.09,.96},{0,0,0,0})
    shield=box(bar,2,2,W-4,21,{1,.76,.21,.40},{0,0,0,0});shield:SetHidden(true);shield:SetDrawLayer(DL_OVERLAY)
    life=label(bar,6,0,W-83,25,"ZoFontGameSmall",{1,.96,.89,1})
    pct=label(bar,W-76,0,69,25,"ZoFontGameSmall",{1,.96,.89,1},TEXT_ALIGN_RIGHT)
    dragGrip=box(root,0,-24,W,22,{.14,.026,.032,.97})
    local tip=label(dragGrip,0,0,W,22,"ZoFontGameSmall",gold,TEXT_ALIGN_CENTER)
    tip:SetText(tr("Begleiter – Ziehen / Mausrad","Companion – Drag / Mouse wheel"))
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
    EM:RegisterForEvent(ADDON.."CompanionDrag",EVENT_GLOBAL_MOUSE_UP,stop)
    position()
    EM:RegisterForUpdate(ADDON.."CompanionUpdate",120,update)
    EM:RegisterForEvent(ADDON.."CompanionPower",EVENT_POWER_UPDATE,function(_,unitTag) if unitTag=="companion" then update() end end)
    EM:AddFilterForEvent(ADDON.."CompanionPower",EVENT_POWER_UPDATE,REGISTER_FILTER_UNIT_TAG,"companion")
    SLASH_COMMANDS["/havocbigpackbegleiter"]=function(arg)
        local n=tonumber(arg)
        if n then settings.scale=math.max(60,math.min(250,n));position()
        elseif arg=="aus" then settings.enabled=false
        elseif arg=="an" then settings.enabled=true
        elseif arg=="reset" then settings.x=nil;settings.y=nil;settings.scale=100;position()
        else SetGameCameraUIMode(true) end
        update()
    end
    update()
end
EM:RegisterForEvent(ADDON.."Companion",EVENT_ADD_ON_LOADED,loaded)
