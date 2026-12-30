local HavocBigPack, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, math = HavocBigPack, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, math
-- Havoc BigPack: cosmetic skin for ESO's original compass.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,frame,skin,grip,drag,originalAnchors,originalScale,applied
local textureAlpha={}

local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function remember()
    originalAnchors={}
    for i=0,frame:GetNumAnchors()-1 do
        local valid,point,relative,relativePoint,x,y,constrains=frame:GetAnchor(i)
        if valid then originalAnchors[#originalAnchors+1]={point,relative,relativePoint,x,y,constrains} end
    end
    originalScale=frame:GetScale()
end
local function position(save)
    frame:SetScale((originalScale or 1)*math.max(.6,math.min(2,settings.scale/100)))
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local x=settings.x or frame:GetLeft()
    local y=settings.y or frame:GetTop()
    x=math.max(18,math.min(x,sw-frame:GetWidth()-18));y=math.max(25,math.min(y,sh-frame:GetHeight()-4))
    if save or settings.x then
        frame:ClearAnchors();frame:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
        settings.x,settings.y=x,y
    end
end
local function stop()
    if drag then drag=nil;grip:SetHandler("OnUpdate",nil) end
end
local function apply()
    if not applied then
        remember()
        for _,id in ipairs({"Center","Left","Right"}) do
            local c=frame:GetNamedChild(id)
            if c then textureAlpha[c]=c:GetAlpha();c:SetAlpha(0) end
        end
        applied=true;position(false)
    end
    for c in pairs(textureAlpha) do if c:GetAlpha()~=0 then c:SetAlpha(0) end end
    skin:SetHidden(false)
end
local function restore()
    stop()
    if applied then
        for c,alpha in pairs(textureAlpha) do if c:GetAlpha()==0 then c:SetAlpha(alpha) end end
        textureAlpha={}
        frame:SetScale(originalScale or 1);frame:ClearAnchors()
        for _,a in ipairs(originalAnchors or {}) do frame:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6]) end
        applied=false
    end
    skin:SetHidden(true);grip:SetHidden(true);grip:SetMouseEnabled(false)
end
local function update()
    if not settings.enabled then if applied then restore() end;return end
    apply()
    local editing=HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    grip:SetHidden(not editing);grip:SetMouseEnabled(editing and true or false)
    if not editing then stop() end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Compass",EVENT_ADD_ON_LOADED)
    frame=ZO_CompassFrame
    if not frame then return end
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackCompassSettings",1,nil,{enabled=true,scale=100})
    skin=WM:CreateControl(ADDON.."CompassSkin",frame,CT_BACKDROP)
    skin:SetAnchor(TOPLEFT,frame,TOPLEFT,-14,-2);skin:SetAnchor(BOTTOMRIGHT,frame,BOTTOMRIGHT,14,2)
    skin:SetEdgeTexture("",1,1,1,0);skin:SetCenterColor(.095,.018,.024,.91);skin:SetEdgeColor(.94,.76,.39,1)
    skin:SetDrawLayer(DL_BACKGROUND);skin:SetDrawLevel(0);skin:SetMouseEnabled(false)
    grip=WM:CreateControl(ADDON.."CompassGrip",frame,CT_BACKDROP)
    grip:SetAnchor(TOPLEFT,frame,TOPLEFT,-14,-23);grip:SetAnchor(TOPRIGHT,frame,TOPRIGHT,14,-23)
    grip:SetHeight(20);grip:SetCenterColor(.14,.026,.032,.98);grip:SetEdgeTexture("",1,1,1,0);grip:SetEdgeColor(.94,.76,.39,1);grip:SetDrawLayer(DL_OVERLAY)
    local title=WM:CreateControl(nil,grip,CT_LABEL);title:SetAnchorFill(grip);title:SetFont("ZoFontGameSmall");title:SetText(tr("Kompass – Ziehen / Mausrad","Compass – Drag / Mouse wheel"));title:SetColor(.94,.76,.39,1);title:SetHorizontalAlignment(TEXT_ALIGN_CENTER);title:SetVerticalAlignment(TEXT_ALIGN_CENTER);title:SetMouseEnabled(false)
    grip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT or not applied then return end
        local x,y=GetUIMousePosition();drag={dx=x-frame:GetLeft(),dy=y-frame:GetTop()}
        grip:SetHandler("OnUpdate",function()
            if drag then local mx,my=GetUIMousePosition();settings.x=mx-drag.dx;settings.y=my-drag.dy;position(true) end
        end)
    end)
    grip:SetHandler("OnMouseUp",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    grip:SetHandler("OnMouseWheel",function(_,delta) settings.scale=math.max(60,math.min(200,settings.scale+(delta>0 and 5 or -5)));position(false) end)
    EM:RegisterForEvent(ADDON.."CompassDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    EM:RegisterForUpdate(ADDON.."CompassUpdate",200,update)
    SLASH_COMMANDS["/havocbigpackkompass"]=function(arg)
        local n=tonumber(arg)
        if n then settings.scale=math.max(60,math.min(200,n));if applied then position(false) end
        elseif arg=="aus" then settings.enabled=false
        elseif arg=="an" then settings.enabled=true
        elseif arg=="reset" then restore();settings.x=nil;settings.y=nil;settings.scale=100
        else SetGameCameraUIMode(true) end
        update()
    end
    update()
end
EM:RegisterForEvent(ADDON.."Compass",EVENT_ADD_ON_LOADED,loaded)
