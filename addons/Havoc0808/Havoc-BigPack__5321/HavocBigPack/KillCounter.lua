local HavocBigPack, COMBAT_UNIT_TYPE_PLAYER, math, tonumber = HavocBigPack, COMBAT_UNIT_TYPE_PLAYER, math, tonumber
-- Havoc BigPack: per-character kill counter, no decorative backdrop.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,sv,win,icon,count,grip,drag
local gold={.94,.76,.39,1}

local recent={}
local function formatted(n)
    local separator=HavocBigPack.Locale.IsGerman() and "." or ","
    return (tostring(math.floor(tonumber(n) or 0)):reverse():gsub("(%d%d%d)","%1"..separator):reverse():gsub("^%D",""))
end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function refresh() if count then count:SetText(formatted(sv.kills)) end end
local function layout()
    local size=math.max(65,math.min(200,tonumber(sv.size) or 100));sv.size=size
    local h=size*.92
    local x=sv.x or (HavocBigPack.StableUI.Width()-size)/2
    local y=sv.y or (HavocBigPack.StableUI.Height()-h)/2
    sv.x=math.max(0,math.min(x,HavocBigPack.StableUI.Width()-size))
    sv.y=math.max(0,math.min(y,HavocBigPack.StableUI.Height()-h))
    rect(win,GuiRoot,sv.x,sv.y,size,h)
    rect(icon,win,size*.26,5,size*.48,size*.48)
    rect(count,win,4,size*.5,size-8,size*.37)
    count:SetFont("$(BOLD_FONT)|"..math.floor(size*.25).."|soft-shadow-thick")
    rect(grip,win,0,0,size,h)
    refresh()
end
local function updateVisibility()
    local visible=sv.visible and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui"))
    local editing=visible and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    win:SetHidden(not visible);grip:SetMouseEnabled(editing and true or false)
    if not editing and drag then drag=nil;grip:SetHandler("OnUpdate",nil) end
end
local function create()
    win=HavocBigPack.StableUI.Create(WM,ADDON.."KillCounter")
    win:SetMouseEnabled(false);win:SetHidden(true);win:SetDrawLayer(DL_OVERLAY)
    icon=WM:CreateControl(nil,win,CT_TEXTURE)
    icon:SetTexture("EsoUI/Art/Icons/poi/poi_groupboss_incomplete.dds");icon:SetColor(unpack(gold));icon:SetMouseEnabled(false)
    count=WM:CreateControl(nil,win,CT_LABEL)
    count:SetColor(unpack(gold));count:SetHorizontalAlignment(TEXT_ALIGN_CENTER);count:SetVerticalAlignment(TEXT_ALIGN_CENTER);count:SetMouseEnabled(false)
    grip=WM:CreateControl(nil,win,CT_CONTROL);grip:SetMouseEnabled(false)
    grip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT then return end
        local x,y=HavocBigPack.StableUI.Mouse();drag={dx=x-HavocBigPack.StableUI.Left(win),dy=y-HavocBigPack.StableUI.Top(win)}
        grip:SetHandler("OnUpdate",function()
            if drag and not IsInGamepadPreferredMode() then local mx,my=HavocBigPack.StableUI.Mouse();sv.x,sv.y=mx-drag.dx,my-drag.dy;layout() end
        end)
    end)
    local function stop(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then drag=nil;grip:SetHandler("OnUpdate",nil) end end
    grip:SetHandler("OnMouseUp",stop)
    grip:SetHandler("OnMouseWheel",function(_,delta) sv.size=sv.size+(delta>0 and 5 or -5);layout() end)
    EM:RegisterForEvent(ADDON.."KillDrag",EVENT_GLOBAL_MOUSE_UP,stop)
    layout()
end
local function onCombat(_,result,isError,abilityName,abilityGraphic,slotType,sourceName,sourceType,targetName,targetType,hitValue,powerType,damageType,log,sourceId,targetId)
    if not sv or isError or sourceType~=COMBAT_UNIT_TYPE_PLAYER then return end
    if result~=ACTION_RESULT_KILLING_BLOW and result~=ACTION_RESULT_DIED and result~=ACTION_RESULT_DIED_XP then return end
    if targetType==COMBAT_UNIT_TYPE_PLAYER or targetType==COMBAT_UNIT_TYPE_GROUP or targetType==COMBAT_UNIT_TYPE_PLAYER_COMPANION or targetType==COMBAT_UNIT_TYPE_PLAYER_PET or targetType==COMBAT_UNIT_TYPE_TARGET_DUMMY then return end
    local now=GetFrameTimeMilliseconds()
    if targetId and targetId~=0 then
        if recent[targetId] and now-recent[targetId]<1200 then return end
        recent[targetId]=now
        for id,t in pairs(recent) do if now-t>10000 then recent[id]=nil end end
    end
    sv.kills=(tonumber(sv.kills) or 0)+1;refresh()
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."KillCounter",EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackKillSettings",1,nil,{profiles={},imported=false})
    local id=tostring(GetCurrentCharacterId())
    settings.profiles[id]=settings.profiles[id] or {kills=0,size=100,visible=true}
    sv=settings.profiles[id]
    create()
    EM:RegisterForEvent(ADDON.."KillCombat",EVENT_COMBAT_EVENT,onCombat)
    EM:AddFilterForEvent(ADDON.."KillCombat",EVENT_COMBAT_EVENT,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
    EM:RegisterForUpdate(ADDON.."KillVisibility",250,updateVisibility)
    SLASH_COMMANDS["/havockill"]=function(arg)
        arg=(arg or ""):lower()
        if arg=="hide" or arg=="aus" then sv.visible=false
        elseif arg=="show" or arg=="an" then sv.visible=true
        elseif arg:match("^size%s+%d+$") then sv.size=tonumber(arg:match("%d+"))
        elseif arg=="position" then sv.x,sv.y=nil,nil
        else sv.visible=true;SetGameCameraUIMode(true) end
        layout();updateVisibility()
    end
    updateVisibility()
end
EM:RegisterForEvent(ADDON.."KillCounter",EVENT_ADD_ON_LOADED,loaded)
