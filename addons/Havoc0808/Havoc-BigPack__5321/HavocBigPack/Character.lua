local HavocBigPack, BOTTOMRIGHT, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, ipairs, math = HavocBigPack, BOTTOMRIGHT, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, ipairs, math
-- Havoc BigPack: cosmetic character window module.
-- Only decorates and repositions the original ESO controls.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,active,drag,sharedBG,sharedAlpha
local panels={}

local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function rememberAnchors(c)
    local anchors={}
    for i=0,c:GetNumAnchors()-1 do
        local valid,point,relative,relativePoint,x,y,constrains=c:GetAnchor(i)
        if valid then anchors[#anchors+1]={point,relative,relativePoint,x,y,constrains} end
    end
    return anchors
end
local function saved(p)
    settings.positions[p.key]=settings.positions[p.key] or {}
    return settings.positions[p.key]
end
local function move(p,x,y)
    local c=p.control
    local maxX=math.max(10,GuiRoot:GetWidth()-c:GetWidth()*c:GetScale()-10)
    local maxY=math.max(55,GuiRoot:GetHeight()-c:GetHeight()*c:GetScale()-10)
    x=math.max(10,math.min(x,maxX));y=math.max(55,math.min(y,maxY))
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    p.x,p.y=x,y
end
local function stop()
    if not drag then return end
    local p=drag.panel
    drag=nil
    p.header:SetHandler("OnUpdate",nil)
    if p.applied then
        local s=saved(p);s.x=p.x;s.y=p.y
    end
end
local function makeFrame(p)
    if p.header then return end
    local c=p.control
    local frame=WM:CreateControl(ADDON..p.id.."Frame",c,CT_BACKDROP)
    frame:SetAnchor(TOPLEFT,c,TOPLEFT,-8,-34)
    frame:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,8,8)
    frame:SetCenterColor(.095,.018,.024,.97)
    frame:SetEdgeTexture("",1,1,1,0);frame:SetEdgeColor(.91,.73,.36,1)
    frame:SetDrawLayer(DL_BACKGROUND);frame:SetDrawLevel(0);frame:SetMouseEnabled(false)
    local header=WM:CreateControl(ADDON..p.id.."Handle",c,CT_BACKDROP)
    header:SetAnchor(TOPLEFT,c,TOPLEFT,-7,-33)
    header:SetAnchor(TOPRIGHT,c,TOPRIGHT,7,-33)
    header:SetHeight(31);header:SetCenterColor(.14,.026,.032,.97)
    header:SetEdgeTexture("",1,1,1,0);header:SetEdgeColor(.91,.73,.36,1)
    header:SetDrawLayer(DL_OVERLAY);header:SetMouseEnabled(true)
    local title=WM:CreateControl(ADDON..p.id.."Caption",header,CT_LABEL)
    title:SetAnchor(TOPLEFT,header,TOPLEFT,12,0)
    title:SetAnchor(BOTTOMRIGHT,header,BOTTOMRIGHT,-9,0)
    title:SetFont("ZoFontGameBold");title:SetColor(.91,.73,.36,1)
    title:SetVerticalAlignment(TEXT_ALIGN_CENTER);title:SetText(p.title);title:SetMouseEnabled(false)
    title:SetDrawLayer(DL_OVERLAY);title:SetDrawLevel(3)
    p.frame,p.header=frame,header
    header:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT or not active or not p.applied then return end
        stop()
        local mx,my=GetUIMousePosition()
        drag={panel=p,dx=mx-p.x,dy=my-p.y}
        header:SetHandler("OnUpdate",function()
            if not drag or drag.panel~=p then return end
            local x,y=GetUIMousePosition()
            move(p,x-drag.dx,y-drag.dy)
        end)
    end)
    header:SetHandler("OnMouseUp",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    header:SetHandler("OnMouseEnter",function(self) ZO_Tooltips_ShowTextTooltip(self,TOP,tr("Fenster verschieben","Move window")) end)
    header:SetHandler("OnMouseExit",function() ZO_Tooltips_HideTextTooltip() end)
end
local function restore(p)
    if not p.applied then return end
    if drag and drag.panel==p then stop() end
    p.control:ClearAnchors()
    for _,a in ipairs(p.anchors) do p.control:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6]) end
    if p.nativeBG then p.nativeBG:SetHidden(p.bgHidden);p.nativeBG=nil end
    p.frame:SetHidden(true);p.header:SetHidden(true)
    p.applied=false
end
local function apply(p,force)
    if not active or not settings.enabled or (p.control:IsHidden() and not force) then return end
    if not p.applied then
        p.anchors=rememberAnchors(p.control)
        if not p.anchors[1] then return end
        local x,y=p.control:GetLeft(),p.control:GetTop()
        makeFrame(p)
        p.applied=true
        p.nativeBG=p.control:GetNamedChild("BG")
        if p.nativeBG then p.bgHidden=p.nativeBG:IsHidden();p.nativeBG:SetHidden(true) end
        local s=saved(p);move(p,s.x or x,s.y or y)
        p.frame:SetHidden(false);p.header:SetHidden(false)
    end
end
local function add(id,key,c,fragment,title)
    if not c or not fragment then return end
    local p={id=id,key=key,control=c,title=title}
    panels[#panels+1]=p
    fragment:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN then apply(p,true)
        elseif state==SCENE_FRAGMENT_HIDDEN then restore(p) end
    end)
end
local function restoreAll()
    stop()
    for _,p in ipairs(panels) do restore(p) end
    if sharedBG and sharedAlpha~=nil then sharedBG:SetAlpha(sharedAlpha);sharedAlpha=nil end
end
local function show()
    if not settings.enabled then return end
    if sharedBG and sharedAlpha==nil then sharedAlpha=sharedBG:GetAlpha();sharedBG:SetAlpha(0) end
    for _,p in ipairs(panels) do apply(p,false) end
end
local function initialize(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Character",EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackCharacterSettings",1,nil,{enabled=true,positions={}})
    if not STATS_SCENE then return end
    sharedBG=ZO_SharedStatsBackground and ZO_SharedStatsBackground:GetNamedChild("BG")
    add("Stats","right",ZO_StatsPanel,STATS_FRAGMENT,tr("CHARAKTER","CHARACTER"))
    add("Advanced","advanced",ZO_AdvancedStatsPanel,ADVANCED_STATS_FRAGMENT,tr("ERWEITERTE WERTE","ADVANCED STATS"))
    add("Claim","left",ZO_ClaimLevelUpRewardsScreen_Keyboard,ZO_KEYBOARD_CLAIM_LEVEL_UP_REWARDS_FRAGMENT,tr("BELOHNUNGEN","REWARDS"))
    add("Upcoming","left",ZO_UpcomingLevelUpRewards_Keyboard,ZO_KEYBOARD_UPCOMING_LEVEL_UP_REWARDS_FRAGMENT,tr("BELOHNUNGEN","REWARDS"))
    add("Difficulty","left",ZO_ChallengeDifficultyScreen_KeyboardTL,ZO_CHALLENGE_DIFFICULTY_KEYBOARD_FRAGMENT,tr("SCHWIERIGKEIT","DIFFICULTY"))
    STATS_SCENE:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING or state==SCENE_SHOWN then active=true;show()
        elseif state==SCENE_HIDING or state==SCENE_HIDDEN then active=false;restoreAll() end
    end)
    EM:RegisterForEvent(ADDON.."CharacterDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    SLASH_COMMANDS["/havocbigpackcharakter"]=function(arg)
        if arg=="reset" then restoreAll();settings.positions={};show()
        elseif arg=="aus" then settings.enabled=false;restoreAll()
        elseif arg=="an" then settings.enabled=true;if active then show() end
        else SCENE_MANAGER:Show("stats") end
    end
end
EM:RegisterForEvent(ADDON.."Character",EVENT_ADD_ON_LOADED,initialize)
