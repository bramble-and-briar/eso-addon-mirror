local A="HavocBenachrichtigungen"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag,ready
local panels={}
local gR,gG,gB=.94,.77,.39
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
local function setAnchors(c,a)
    c:ClearAnchors()
    for _,v in ipairs(a) do c:SetAnchor(v[1],v[2],v[3],v[4],v[5],v[6]) end
end
local function box(name,parent,r,g,b,a)
    local v=WM:CreateControl(A..name,parent,CT_BACKDROP)
    v:SetCenterColor(r,g,b,a);v:SetEdgeTexture("",1,1,1,0);v:SetEdgeColor(gR,gG,gB,.9);v:SetMouseEnabled(false)
    return v
end
local function scoreNoticesEnabled()
    return GetSetting_Bool(SETTING_TYPE_UI,UI_SETTING_SHOW_LEADERBOARD_NOTIFICATIONS)
end
local function syncButtons(p)
    if not p or not p.scoreToggle then return end
    local show=scoreNoticesEnabled()
    p.scoreToggle.text:SetText(show and tr("RANGLISTEN: AN","SCORES: ON") or tr("RANGLISTEN: AUS / STUMM","SCORES: MUTED"))
    p.cleanToggle.text:SetText(sv.autoClearScores and tr("AUTO-LOESCHEN: AN","AUTO-CLEAR: ON") or tr("AUTO-LOESCHEN: AUS","AUTO-CLEAR: OFF"))
    p.scoreToggle:SetCenterColor(show and .12 or .035,show and .095 or .09,.045,.98)
    p.cleanToggle:SetCenterColor(sv.autoClearScores and .12 or .045,sv.autoClearScores and .095 or .048,.045,.98)
end
local function setScores(show)
    SetSetting(SETTING_TYPE_UI,UI_SETTING_SHOW_LEADERBOARD_NOTIFICATIONS,tostring(show))
    CALLBACK_MANAGER:FireCallbacks(show and "LeaderboardNotifications_On" or "LeaderboardNotifications_Off")
    if NOTIFICATIONS and NOTIFICATIONS.RefreshNotificationList then NOTIFICATIONS:RefreshNotificationList() end
    syncButtons(active)
end
local cleaning=false
local function clearScoreNotices()
    if not sv or not sv.autoClearScores or cleaning then return end
    cleaning=true
    local ids,seen={},{}
    local id=GetNextLeaderboardScoreNotificationId()
    while id and not seen[id] do
        seen[id]=true
        local _,_,_,_,_,count=GetLeaderboardScoreNotificationInfo(id)
        local own=false
        for i=1,(count or 0) do
            local _,_,_,_,isPlayer=GetLeaderboardScoreNotificationMemberInfo(id,i)
            if isPlayer then own=true;break end
        end
        if not own then ids[#ids+1]=id end
        id=GetNextLeaderboardScoreNotificationId(id)
    end
    for _,notificationId in ipairs(ids) do RemoveLeaderboardScoreNotification(notificationId) end
    cleaning=false
end
local function layout(p,save)
    local c,o=p.c,p.original
    if not o then return end
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local base=o.scale or 1
    local factor=math.max(.5,math.min(1.7,(sw-36)/(o.width*base),(sh-125)/(220*base),tonumber(sv.scale) or .90))
    local scale=factor*base
    local h=math.max(math.min(220,(sh-120)/scale),math.min(tonumber(sv.height) or 350,(sh-120)/scale))
    c:SetHeight(h);c:SetScale(scale)
    local x=math.max(18,math.min(tonumber(sv.x) or sw-(o.width+20)*scale-16,math.max(18,sw-(o.width+20)*scale)))
    local y=math.max(55*scale+25,math.min(tonumber(sv.y) or math.max(115,(sh-h*scale)/2),math.max(55*scale+25,sh-(h+15)*scale)))
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    p.title:SetText(tr("HAVOC / BENACHRICHTIGUNGEN","HAVOC / NOTIFICATIONS").."  "..math.floor(factor*100+.5).."%")
    if p.bar then
        local bar=p.bar.c
        bar:SetScale(scale*.72);bar:ClearAnchors();bar:SetAnchor(RIGHT,p.header,RIGHT,-7,0)
    end
    for _,extra in ipairs(p.extraScales or {}) do extra.c:SetScale(scale) end
    if save then sv.x,sv.y,sv.scale,sv.height=x,y,factor,h end
    return x,y,scale,h
end
local function stop()
    if not drag then return end
    local p=drag.p;drag=nil
    p.header:SetHandler("OnUpdate",nil);p.grip:SetHandler("OnUpdate",nil)
    if p.original then layout(p,true) end
end
local function makeFrame(p)
    if p.frame then return end
    local c,id=p.c,p.id
    p.frame=box(id.."Frame",c,.028,.033,.055,.94)
    p.frame:SetAnchor(TOPLEFT,c,TOPLEFT,-28,-48);p.frame:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,10,12);p.frame:SetDrawLayer(DL_BACKGROUND)
    p.header=box(id.."Header",c,.045,.048,.075,.98)
    p.header:SetAnchor(TOPLEFT,c,TOPLEFT,-27,-47);p.header:SetAnchor(TOPRIGHT,c,TOPRIGHT,9,-47);p.header:SetHeight(41)
    p.header:SetDrawLayer(DL_OVERLAY);p.header:SetMouseEnabled(true)
    p.title=WM:CreateControl(A..id.."Title",p.header,CT_LABEL)
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-475,0)
    p.title:SetFont("ZoFontGameBold");p.title:SetColor(gR,gG,gB,1);p.title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    p.title:SetDrawLayer(DL_OVERLAY);p.title:SetDrawLevel(3);p.title:SetMouseEnabled(false)
    local function toggle(name,offset,width,action)
        local v=box(name,p.header,.045,.048,.075,.98)
        v:SetAnchor(RIGHT,p.header,RIGHT,offset,0);v:SetDimensions(width,33);v:SetDrawLayer(DL_OVERLAY);v:SetDrawLevel(7);v:SetMouseEnabled(true)
        v.text=WM:CreateControl(A..name.."Text",v,CT_LABEL)
        v.text:SetAnchorFill(v);v.text:SetFont("ZoFontGameBold");v.text:SetColor(gR,gG,gB,1);v.text:SetHorizontalAlignment(TEXT_ALIGN_CENTER);v.text:SetVerticalAlignment(TEXT_ALIGN_CENTER);v.text:SetMouseEnabled(false)
        v.text:SetDrawTier(DT_HIGH);v.text:SetDrawLayer(DL_OVERLAY);v.text:SetDrawLevel(12)
        v:SetHandler("OnMouseUp",function(_,button,inside)
            if button==MOUSE_BUTTON_INDEX_LEFT and inside and active==p then action() end
        end)
        return v
    end
    p.scoreToggle=toggle(id.."ScoreToggle",-245,220,function()
        local show=not scoreNoticesEnabled()
        if show then sv.autoClearScores=false end
        setScores(show)
    end)
    p.cleanToggle=toggle(id.."AutoClearToggle",-8,228,function()
        sv.autoClearScores=not sv.autoClearScores
        if sv.autoClearScores then setScores(false);clearScoreNotices() end
        syncButtons(p)
    end)
    syncButtons(p)
    p.grip=box(id.."Grip",c,.14,.11,.06,.98)
    p.grip:SetAnchor(TOPLEFT,c,BOTTOMLEFT,-20,1);p.grip:SetAnchor(TOPRIGHT,c,BOTTOMRIGHT,3,1)
    p.grip:SetHeight(10);p.grip:SetDrawLayer(DL_OVERLAY);p.grip:SetMouseEnabled(true)
    p.header:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
        stop()
        local x,y=layout(p,false);local mx,my=GetUIMousePosition()
        drag={p=p,kind="move",dx=mx-x,dy=my-y}
        p.header:SetHandler("OnUpdate",function()
            if not drag or drag.p~=p then return end
            local mx,my=GetUIMousePosition();sv.x,sv.y=mx-drag.dx,my-drag.dy;layout(p,false)
        end)
    end)
    p.header:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    p.header:SetHandler("OnMouseWheel",function(_,d)
        if p.original and not drag and d~=0 then sv.scale=(tonumber(sv.scale) or .90)+(d>0 and .05 or -.05);layout(p,true) end
    end)
    p.grip:SetHandler("OnMouseDown",function(_,b)
        if b~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
        stop()
        local _,_,scale,h=layout(p,false);local _,y=GetUIMousePosition()
        drag={p=p,kind="height",y=y,h=h,scale=scale}
        p.grip:SetHandler("OnUpdate",function()
            if not drag or drag.p~=p then return end
            local _,my=GetUIMousePosition();sv.height=drag.h+(my-drag.y)/drag.scale;layout(p,false)
        end)
    end)
    p.grip:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    if p.id=="Quests" then
        p.divider=WM:CreateControl(A.."QuestDivider",c,CT_TEXTURE)
        p.divider:SetAnchor(TOPLEFT,c,TOPLEFT,345,4);p.divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,345,-4)
        p.divider:SetWidth(1);p.divider:SetColor(gR,gG,gB,.44);p.divider:SetDrawLayer(DL_BACKGROUND);p.divider:SetMouseEnabled(false)
    end
end
local function hideNative(p)
    p.hidden={}
    for _,name in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedTitle","ZO_SharedRightPanelTitle"}) do
        local v=_G[name]
        if v then for _,n in ipairs({"Left","Right","Label","Divider"}) do
            local child=v:GetNamedChild(n)
            if child then p.hidden[child]=child:GetAlpha();child:SetAlpha(0) end
        end end
    end
end
local function restore(p)
    if not p or not p.original then return end
    if drag and drag.p==p then stop() end
    if p.bar then
        local b=p.bar;b.c:SetScale(b.scale);setAnchors(b.c,b.anchors)
        if b.label then b.label:SetAlpha(b.alpha) end
        p.bar=nil
    end
    for c,a in pairs(p.childAnchors or {}) do setAnchors(c,a) end
    p.childAnchors=nil
    for _,v in ipairs(p.extraScales or {}) do
        v.c:SetScale(v.scale)
        if v.tier~=nil then v.c:SetDrawTier(v.tier) end
        if v.layer~=nil then v.c:SetDrawLayer(v.layer) end
    end
    p.extraScales=nil
    for c,alpha in pairs(p.hidden or {}) do c:SetAlpha(alpha) end
    p.hidden=nil
    p.c:SetHeight(p.original.height);p.c:SetScale(p.original.scale);setAnchors(p.c,p.original.anchors)
    p.frame:SetHidden(true);p.header:SetHidden(true);p.grip:SetHidden(true)
    if p.divider then p.divider:SetHidden(true) end
    p.original=nil
    if active==p then active=nil end
end
local function apply(p)
    if not sv.enabled then return end
    if active and active~=p then restore(active) end
    if not p.original then
        local a=anchors(p.c)
        if #a==0 then return end
        p.original={anchors=a,scale=p.c:GetScale(),width=p.c:GetWidth(),height=p.c:GetHeight()}
        active=p;makeFrame(p);hideNative(p)
        p.childAnchors={}
        p.extraScales={}
    end
    layout(p,false)
    zo_callLater(function()
        if active~=p or not p.original then return end
        local list=p.c:GetNamedChild("List")
        if list and list.activeControls and list.visibleData and list.contents then ZO_ScrollList_Commit(list) end
    end,100)
    p.frame:SetHidden(false);p.header:SetHidden(false);p.grip:SetHidden(false)
    syncButtons(p)
    if p.divider then p.divider:SetHidden(false) end
end
local function add(id,root,frag,de,english)
    if not root or not frag then return end
    local p={id=id,c=root,de=de,en=english}
    panels[#panels+1]=p
    frag:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN then apply(p)
        elseif state==SCENE_FRAGMENT_HIDDEN then restore(p) end
    end)
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocBenachrichtigungenSavedVars",1,nil,{enabled=true,scale=.90,height=350,autoClearScores=false})
    EM:RegisterForEvent(A.."ScoreCleanup",EVENT_LEADERBOARD_SCORE_NOTIFICATION_ADDED,function()
        if sv.autoClearScores then zo_callLater(clearScoreNotices,100) end
    end)
    EM:RegisterForEvent(A.."InitialCleanup",EVENT_PLAYER_ACTIVATED,function()
        if sv.autoClearScores then setScores(false);clearScoreNotices() end
    end)
    add("Notifications",ZO_Notifications,NOTIFICATIONS_FRAGMENT,"BENACHRICHTIGUNGEN","NOTIFICATIONS")
    HavocBenachrichtigungenActive=#panels>0
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocbenachrichtigungen"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;sv.height=350;sv.scale=.90;if active then layout(active,true) end
        elseif input=="off" then sv.enabled=false;restore(active)
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if not p.c:IsHidden() then apply(p);break end end
        else SCENE_MANAGER:Show("notifications") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)