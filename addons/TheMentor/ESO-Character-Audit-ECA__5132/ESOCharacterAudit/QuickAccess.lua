-- ECA Quick Access: UI only, no scanning or gameplay calls on initialization.
ESOCharacterAudit_QuickAccess = {}
local Q=ESOCharacterAudit_QuickAccess
local win,menu,face,settings,actions,allowed,logger,active,dragging
local moving=false
local function trace(k,v) if logger then pcall(logger,k,tostring(v)) end end
local function guarded(fn,...) local ok,err=pcall(fn,...); if not ok then trace('launcher_error',err); d('[ECA] Quick Access: '..tostring(err)) end; return ok end
local function combatFree() return allowed and allowed()==true end
local function hudVisible()
    if SCENE_MANAGER and SCENE_MANAGER.IsShowing then return SCENE_MANAGER:IsShowing('hud') or SCENE_MANAGER:IsShowing('hudui') end
    return true
end
local function closeMenu() if menu then menu:SetHidden(true) end end
local function savePosition()
    local x,y=win:GetLeft(),win:GetTop()
    if type(x)=='number' and type(y)=='number' and x==x and y==y then settings.x=x;settings.y=y end
end
local function stopDrag() if dragging then dragging=false;win:StopMoving();savePosition() end end
local function lock() stopDrag();moving=false;win:SetMovable(false);face:SetText('ECA');closeMenu() end
local function visibility()
    if not win then return end
    local visible=active and settings.enabled~=false and combatFree() and hudVisible()
    if not visible then lock() end
    win:SetHidden(not visible)
end
local function anchor()
    local x=type(settings.x)=='number' and settings.x or GuiRoot:GetWidth()-90
    local y=type(settings.y)=='number' and settings.y or 100
    x=math.max(0,math.min(x,math.max(0,GuiRoot:GetWidth()-38)))
    y=math.max(0,math.min(y,math.max(0,GuiRoot:GetHeight()-32)))
    win:ClearAnchors();win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
end
local function run(action)
    if not actions or not actions[action] then return end
    if not combatFree() then d('[ECA] Quick Access unavailable in combat or when API access cannot be verified.');return end
    closeMenu();trace('launcher_action',action);guarded(actions[action])
end
function Q.Invoke(action) guarded(run,action) end
function Q.SetEnabled(value)
    if not settings then return end
    settings.enabled=value==true;guarded(visibility)
end
function Q.Reset() if not win then return end;lock();settings.x=nil;settings.y=nil;anchor();visibility() end
local function place(control,parent,x,y,w,h)
    control:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);control:SetDimensions(w,h);return control
end
local function backdrop(parent,name,w,h)
    local c=place(WINDOW_MANAGER:CreateControl(name,parent,CT_BACKDROP),parent,0,0,w,h)
    c:SetMouseEnabled(false);c:SetCenterColor(.055,.078,.11,.97);c:SetEdgeColor(.72,.58,.31,1);return c
end
local function showMenu(isSettings)
    if not win or win:IsHidden() then return end
    if moving then lock();return end
    menu:ClearAnchors();local x=win:GetLeft();local y=win:GetTop()
    menu:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,math.max(0,math.min(x+42+232<=GuiRoot:GetWidth() and x+42 or x-236,GuiRoot:GetWidth()-232)),math.max(0,math.min(y,GuiRoot:GetHeight()-300)))
    local rows=isSettings and {
        {'Unlock / move button',function() closeMenu();moving=true;win:SetMovable(true);face:SetText('MOVE') end},
        {'Reset position',Q.Reset}, {'Hide launcher',function() Q.SetEnabled(false);d('[ECA] Launcher hidden. Restore: /eca launcher on') end},
        {'Back',function() showMenu(false) end}, {'Close',closeMenu}
    } or {
        {'Open Dashboard',function() run('dashboard') end}, {'Goals Center',function() run('goals') end},
        {'Quest Navigator',function() run('quests') end}, {'Current Zone',function() run('zone') end},
        {'My Goals',function() run('saved') end}, {'Refresh Data',function() run('scan') end},
        {'Settings',function() showMenu(true) end}, {'Close',closeMenu}
    }
    for i,b in ipairs(Q.buttons) do local r=rows[i];b:SetHidden(not r);if r then b:SetText(r[1]);b:SetHandler('OnClicked',function() guarded(r[2]) end) end end
    menu:SetHidden(false)
end
function Q.Init(prefs,callbacks,canUse,log)
    if win then return end
    settings=prefs;actions=callbacks;allowed=canUse;logger=log;active=true
    win=WINDOW_MANAGER:CreateTopLevelWindow('ECAQuickLauncher');win:SetDimensions(38,32);win:SetHidden(true);win:SetMouseEnabled(true);win:SetMovable(false);win:SetClampedToScreen(true);anchor()
    if DT_HIGH then win:SetDrawTier(DT_HIGH) end
    backdrop(win,'ECAQuickBackdrop',38,32)
    face=place(WINDOW_MANAGER:CreateControl('ECAQuickFace',win,CT_LABEL),win,0,0,38,32)
    face:SetMouseEnabled(false);face:SetFont('ZoFontGameSmall');face:SetColor(.94,.80,.49,1);face:SetHorizontalAlignment(TEXT_ALIGN_CENTER);face:SetVerticalAlignment(TEXT_ALIGN_CENTER);face:SetText('ECA')
    menu=WINDOW_MANAGER:CreateTopLevelWindow('ECAQuickMenu');menu:SetDimensions(232,300);menu:SetHidden(true);menu:SetMouseEnabled(true);menu:SetClampedToScreen(true);if DT_HIGH then menu:SetDrawTier(DT_HIGH) end
    backdrop(menu,'ECAQuickMenuBackdrop',232,300)
    Q.buttons={};for i=1,8 do local b=place(WINDOW_MANAGER:CreateControlFromVirtual('ECAQuickMenuButton'..i,menu,'ZO_DefaultButton'),menu,8,7+(i-1)*36,216,32);b:SetMouseEnabled(true);b:SetEnabled(true);Q.buttons[i]=b end
    win:SetHandler('OnMouseDown',function(_,button) if moving and button==MOUSE_BUTTON_INDEX_LEFT then guarded(function() dragging=true;win:StartMoving() end) end end)
    win:SetHandler('OnMoveStop',function() guarded(savePosition) end)
    win:SetHandler('OnMouseUp',function(_,button,inside) guarded(function()
        if dragging then stopDrag();return end
        if not inside or not combatFree() then return end
        if button==MOUSE_BUTTON_INDEX_RIGHT then if moving then lock() elseif not menu:IsHidden() then closeMenu() else showMenu(false) end
        elseif button==MOUSE_BUTTON_INDEX_LEFT and not moving then run('dashboard') end
    end) end)
    if EVENT_PLAYER_COMBAT_STATE then EVENT_MANAGER:RegisterForEvent('ECAQuickAccessCombat',EVENT_PLAYER_COMBAT_STATE,function(_,inCombat) if inCombat then lock();win:SetHidden(true) else guarded(visibility) end end) end
    if EVENT_PLAYER_ACTIVATED then EVENT_MANAGER:RegisterForEvent('ECAQuickAccessActivated',EVENT_PLAYER_ACTIVATED,function() active=true;guarded(visibility) end) end
    if EVENT_PLAYER_DEACTIVATED then EVENT_MANAGER:RegisterForEvent('ECAQuickAccessDeactivated',EVENT_PLAYER_DEACTIVATED,function() active=false;guarded(visibility) end) end
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then SCENE_MANAGER:RegisterCallback('SceneStateChanged',function() guarded(visibility) end) end
    visibility();trace('launcher','ready')
end
if type(ZO_CreateStringId)=='function' then
    ZO_CreateStringId('SI_BINDING_CATEGORY_ECA','ESO Character Audit')
    ZO_CreateStringId('SI_BINDING_NAME_ECA_TOGGLE_DASHBOARD','Open / Close Dashboard')
    ZO_CreateStringId('SI_BINDING_NAME_ECA_OPEN_GOALS','Goals Center')
    ZO_CreateStringId('SI_BINDING_NAME_ECA_OPEN_QUESTS','Quest Navigator')
end
