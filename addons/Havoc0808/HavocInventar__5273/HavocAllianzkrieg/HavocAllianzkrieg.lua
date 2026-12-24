local A="HavocAllianzkrieg"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag,frame,header,title,handle
local snapshots={}
local en=false
local function tr(de,english) return en and english or de end
local function anchors(c)
    local result={}
    for i=0,c:GetNumAnchors()-1 do
        local valid,p,other,rp,x,y,con=c:GetAnchor(i)
        if valid then result[#result+1]={p,other,rp,x,y,con} end
    end
    return result
end
local function remember(c)
    if c and not snapshots[c] then snapshots[c]={anchors=anchors(c),alpha=c:GetAlpha(),scale=c:GetScale(),tier=c:GetDrawTier(),layer=c:GetDrawLayer(),level=c:GetDrawLevel()} end
    return c
end
local function anchor(c,p,other,rp,x,y)
    if not c then return end
    remember(c);c:ClearAnchors();c:SetAnchor(p,other,rp,x or 0,y or 0)
end
local function hideParts(c)
    if not c then return end
    for _,n in ipairs({"Left","Right","Label","Divider","BG"}) do
        local v=c:GetNamedChild(n)
        if v then remember(v);v:SetAlpha(0) end
    end
end
local function stop()
    drag=nil
    if handle then handle:SetHandler("OnUpdate",nil) end
end
local function layout(x,y)
    if not active then return end
    local c=active.c
    local w,h=c:GetWidth(),c:GetHeight()
    x=math.max(34,math.min(x,math.max(34,GuiRoot:GetWidth()-w-15)))
    y=math.max(68,math.min(y,math.max(68,GuiRoot:GetHeight()-h-15)))
    anchor(c,TOPLEFT,GuiRoot,TOPLEFT,x,y)
    sv.x,sv.y=x,y
end
local function create()
    if frame then return end
    frame=WM:CreateTopLevelWindow(A.."Frame")
    frame:SetDrawTier(DT_LOW);frame:SetDrawLayer(DL_BACKGROUND);frame:SetMouseEnabled(false)
    local bg=WM:CreateControl(A.."Background",frame,CT_BACKDROP)
    bg:SetAnchorFill(frame);bg:SetCenterColor(.028,.033,.055,.94);bg:SetEdgeTexture("",1,1,1,0);bg:SetEdgeColor(.94,.77,.39,.92);bg:SetMouseEnabled(false)
    header=WM:CreateControl(A.."Header",frame,CT_BACKDROP)
    header:SetAnchor(TOPLEFT,frame,TOPLEFT);header:SetAnchor(TOPRIGHT,frame,TOPRIGHT);header:SetHeight(38)
    header:SetCenterColor(.045,.048,.075,.98);header:SetEdgeTexture("",1,1,1,0);header:SetEdgeColor(.94,.77,.39,.92)
    title=WM:CreateControl(A.."Title",header,CT_LABEL)
    title:SetAnchor(LEFT,header,LEFT,12,0);title:SetFont("ZoFontGameBold");title:SetColor(.94,.77,.39,1)
    title:SetDrawLayer(DL_OVERLAY);title:SetDrawLevel(3);title:SetMouseEnabled(false)
    handle=WM:CreateTopLevelWindow(A.."Drag")
    handle:SetDrawTier(DT_HIGH);handle:SetMouseEnabled(true)
    handle:SetAnchor(TOPLEFT,header,TOPLEFT);handle:SetAnchor(BOTTOMLEFT,header,BOTTOMLEFT);handle:SetWidth(500)
    handle:SetHandler("OnMouseDown",function(_,b)
        if b~=MOUSE_BUTTON_INDEX_LEFT or not active then return end
        local mx,my=GetUIMousePosition()
        drag={dx=mx-active.c:GetLeft(),dy=my-active.c:GetTop()}
        handle:SetHandler("OnUpdate",function()
            if not drag or not active then stop();return end
            local x,y=GetUIMousePosition();layout(x-drag.dx,y-drag.dy)
        end)
    end)
    handle:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    frame:SetHidden(true);handle:SetHidden(true)
end
local function restore()
    active=nil;stop()
    if frame then frame:SetHidden(true);handle:SetHidden(true) end
    for c,s in pairs(snapshots) do
        c:SetScale(s.scale);c:SetAlpha(s.alpha);c:SetDrawTier(s.tier);c:SetDrawLayer(s.layer);c:SetDrawLevel(s.level)
        c:ClearAnchors()
        for _,v in ipairs(s.anchors) do c:SetAnchor(v[1],v[2],v[3],v[4],v[5],v[6]) end
    end
    snapshots={}
end
local function apply(p)
    if not sv.enabled then return end
    if active and active~=p then restore() end
    if not active then
        local c=p.c
        local x,y=c:GetLeft(),c:GetTop()
        active=p;create();remember(c)
        frame:ClearAnchors()
        frame:SetAnchor(TOPLEFT,c,TOPLEFT,-28,-48);frame:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,10,12)
        layout(sv.x or x,sv.y or y)
        title:SetText(tr("HAVOC / ALLIANZKRIEG","HAVOC / ALLIANCE WAR").."  |  "..tr(p.de,p.english))
        for _,n in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedTitle"}) do hideParts(_G[n]) end
        local rank=ZO_CampaignAvARank
        local current=ZO_CurrentCampaigns
        anchor(rank,TOPLEFT,c,TOPLEFT,0,0)
        anchor(current,TOPRIGHT,c,TOPRIGHT,-25,4)
        if p.id=="Overview" then anchor(ZO_CampaignSelector,TOPRIGHT,c,TOPRIGHT,-29,72) end
        local bar=ZO_MainMenuSceneGroupBar
        if bar then
            remember(bar);bar:SetDrawTier(DT_HIGH);bar:SetDrawLayer(DL_OVERLAY);bar:SetScale(.72)
            anchor(bar,RIGHT,header,RIGHT,-7,0)
            local label=bar:GetNamedChild("Label")
            if label then remember(label);label:SetAlpha(0) end
        end
        for _,v in ipairs({rank,current,ZO_CampaignSelector}) do
            if v then remember(v);v:SetDrawTier(DT_MEDIUM);v:SetDrawLayer(DL_CONTROLS) end
        end
        frame:SetHidden(false);handle:SetHidden(false)
    else
        for _,n in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedTitle"}) do hideParts(_G[n]) end
    end
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocAllianzkriegSavedVars",1,nil,{enabled=true})
    local panels={
        {id="Overview",c=ZO_CampaignOverview,frag=CAMPAIGN_OVERVIEW_FRAGMENT,de="UEBERSICHT",english="OVERVIEW"},
        {id="Browser",c=ZO_CampaignBrowser,frag=CAMPAIGN_BROWSER_FRAGMENT,de="KAMPAGNEN",english="CAMPAIGNS"},
    }
    for _,p in ipairs(panels) do
        if p.c and p.frag then
            p.frag:RegisterCallback("StateChange",function(_,state)
                if state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN then apply(p)
                elseif state==SCENE_FRAGMENT_HIDDEN and active==p then restore() end
            end)
        end
    end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocallianzkrieg"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;if active then layout(GuiRoot:GetWidth()-active.c:GetWidth()-18,math.max(68,(GuiRoot:GetHeight()-active.c:GetHeight())/2)) end
        elseif input=="off" then sv.enabled=false;restore()
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if p.c and not p.c:IsHidden() then apply(p);break end end
        else SCENE_MANAGER:Show("campaignOverview") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)