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
local function inHud()
    local scene=SCENE_MANAGER:GetCurrentScene()
    local name=scene and scene:GetName()
    return (name=="hud" or name=="hudui") and SCENE_MANAGER:IsShowing(name)
end
local function wantedPosition()
    local scale=(originalScale or 1)*math.max(.6,math.min(2,settings.scale/100))
    local sw,sh=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    local x=settings.x or HavocBigPack.StableUI.Left(frame)
    local y=settings.y or HavocBigPack.StableUI.Top(frame)
    x=math.max(18,math.min(x,sw-frame:GetWidth()*scale-18));y=math.max(25,math.min(y,sh-frame:GetHeight()*scale-4))
    return x,y,scale
end
local function position(save)
    local x,y,scale=wantedPosition()
    if settings.x or save or settings.scale~=100 then HavocBigPack.StableUI.SetScale(frame,scale) else frame:SetScale(scale) end
    if save or settings.x then
        HavocBigPack.StableUI.Anchor(frame,TOPLEFT,GuiRoot,TOPLEFT,x,y)
        -- Only a real mouse drag changes saved position; a native platform resize never does.
        if save then settings.x,settings.y=x,y end
    end
end
local function restorePlatformPosition()
    if not settings.x and settings.scale==100 then return end
    local x,y,s=wantedPosition()
    local factor=HavocBigPack.StableUI.Ratio()
    local valid,point,relative,relativePoint,ox,oy=frame:GetAnchor(0)
    local wrongScale=math.abs(frame:GetScale()-s*factor)>.001
    -- Native CompassFrame:ApplyStyle and HUD_MANAGER:PropagateSettings both set their own mode anchor.
    if wrongScale or (settings.x and (not valid or point~=TOPLEFT or relative~=GuiRoot or relativePoint~=TOPLEFT or math.abs((ox or 0)-x*factor)>.1 or math.abs((oy or 0)-y*factor)>.1)) then position(false) end
end
local function restoreNativeVisibility()
    if not inHud() or IsUnitDead("player") then return end
    local native,fragment,compass=COMPASS_FRAME,COMPASS_FRAME_FRAGMENT,ZO_Compass
    if not native or not fragment or not compass or not native.compassReady or not native.bossBarReady then return end
    -- A boss can be momentarily hidden during the native crossfade or combat transition.
    -- Never fight the native visibility state machine during either situation.
    if IsUnitInCombat("player") or native:GetBossBarActive() or (native.crossFadeTimeline and native.crossFadeTimeline:IsPlaying()) then return end
    if native.compassHidden or compass:IsControlHidden() then native:SetCompassHidden(false) end
    -- The only contents reason owned by the native CompassFrame is now stale; do not remove other hide reasons.
    if fragment:IsHiddenForReason("contentsHidden") then fragment:SetHiddenForReason("contentsHidden",false,0,0) end
    if fragment:IsHiddenForAnyReason() or not fragment:ComputeIfFragmentShouldShow() then return end
    if not fragment:IsShowing() then fragment:Refresh(0,0) end
    if fragment:GetState()==SCENE_FRAGMENT_SHOWN then
        -- A native style change can leave its control hidden after the fragment has been marked shown.
        if frame:IsControlHidden() then fragment:Show(0) elseif frame:GetAlpha()==0 then frame:SetAlpha(1) end
        if not (native.crossFadeTimeline and native.crossFadeTimeline:IsPlaying()) and not compass:IsControlHidden() and compass:GetAlpha()==0 then compass:SetAlpha(1) end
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
        HavocBigPack.StableUI.Forget(frame);frame:SetScale(originalScale or 1);frame:ClearAnchors()
        applied=false -- the post-hook must not reapply our anchor during restore
        if COMPASS_FRAME and COMPASS_FRAME.ApplyStyle then COMPASS_FRAME:ApplyStyle() else
            for _,a in ipairs(originalAnchors or {}) do frame:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6]) end
        end
        applied=false
    end
    skin:SetHidden(true);grip:SetHidden(true);grip:SetMouseEnabled(false)
end
local function update()
    if not settings.enabled then if applied then restore() end;return end
    apply()
    if inHud() then restorePlatformPosition();restoreNativeVisibility() end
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
        local x,y=HavocBigPack.StableUI.Mouse();drag={dx=x-HavocBigPack.StableUI.Left(frame),dy=y-HavocBigPack.StableUI.Top(frame)}
        grip:SetHandler("OnUpdate",function()
            if drag and not IsInGamepadPreferredMode() then local mx,my=HavocBigPack.StableUI.Mouse();settings.x=mx-drag.dx;settings.y=my-drag.dy;position(true) end
        end)
    end)
    grip:SetHandler("OnMouseUp",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    grip:SetHandler("OnMouseWheel",function(_,delta) settings.scale=math.max(60,math.min(200,settings.scale+(delta>0 and 5 or -5)));position(false) end)
    EM:RegisterForEvent(ADDON.."CompassDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    -- ApplyStyle also runs on boss transitions and resets the anchor. Restore our
    -- cosmetic position in the same call, not on the next 200ms timer tick.
    if COMPASS_FRAME and COMPASS_FRAME.ApplyStyle then
        ZO_PostHook(COMPASS_FRAME,"ApplyStyle",function()
            if applied and settings.enabled then restorePlatformPosition() end
        end)
    end
    -- Refresh after ESO's platform/HUD-manager callbacks and once the resulting scene transition has settled.
    local function settle()
        stop();zo_callLater(function() if settings.enabled then update() end end,50)
        zo_callLater(function() if settings.enabled then update() end end,300)
    end
    EM:RegisterForEvent(ADDON.."CompassMode",EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,settle)
    EM:RegisterForEvent(ADDON.."CompassPlayer",EVENT_PLAYER_ACTIVATED,settle)
    EM:RegisterForUpdate(ADDON.."CompassUpdate",200,update)
    SLASH_COMMANDS["/havocbigpackkompass"]=function(arg)
        local n=tonumber(arg)
        if n then settings.scale=math.max(60,math.min(200,n));if applied then position(false) end
        elseif arg=="aus" then settings.enabled=false
        elseif arg=="an" then settings.enabled=true
        elseif arg=="reset" then restore();settings.x=nil;settings.y=nil;settings.scale=100
        elseif arg=="status" then d("Havoc Kompass: gamepad="..tostring(IsInGamepadPreferredMode())..", hud="..tostring(inHud())..", frameHidden="..tostring(frame:IsControlHidden())..", frameAlpha="..tostring(frame:GetAlpha())..", compassHidden="..tostring(ZO_Compass and ZO_Compass:IsControlHidden())..", fragment="..tostring(COMPASS_FRAME_FRAGMENT and COMPASS_FRAME_FRAGMENT:GetState()));return
        else SetGameCameraUIMode(true) end
        update()
    end
    update()
end
EM:RegisterForEvent(ADDON.."Compass",EVENT_ADD_ON_LOADED,loaded)
