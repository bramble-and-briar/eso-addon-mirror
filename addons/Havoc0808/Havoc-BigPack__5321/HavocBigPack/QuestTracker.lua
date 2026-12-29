-- Havoc BigPack: independent, native-API quest tracker.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,root,grip,rows,drag,off= nil,nil,nil,{},nil,0
local W,H,N=344,30,12
local gold={.94,.76,.39,1}
local dirty=true
local function tr(de,en)return HavocBigPackLocale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)end
local function box(p,x,y,w,h,tint,edge)
    local c=WM:CreateControl(nil,p,CT_BACKDROP);rect(c,p,x,y,w,h);c:SetCenterColor(unpack(tint));c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(edge or gold));c:SetMouseEnabled(false);return c
end
local function label(p,x,y,w,h,font,tint)
    local c=WM:CreateControl(nil,p,CT_LABEL);rect(c,p,x,y,w,h);c:SetFont(font);c:SetColor(unpack(tint));c:SetVerticalAlignment(TEXT_ALIGN_CENTER);c:SetMouseEnabled(false);c:SetMaxLineCount(1);return c
end
local function profile()
    local key=tostring(GetCurrentCharacterId())
    cfg.characters[key]=cfg.characters[key] or {}
    return cfg.characters[key]
end
local function qkey(q)return tostring(GetJournalQuestId(q))end
local function state(q)return profile()[qkey(q)]end
local function current() return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") end
local function native()
    if FOCUSED_QUEST_TRACKER_FRAGMENT then FOCUSED_QUEST_TRACKER_FRAGMENT:SetHiddenForReason("HavocBigPackQuestTracker",cfg.enabled,0,0) end
end
local function untrack(q)
    if FOCUSED_QUEST_TRACKER and FOCUSED_QUEST_TRACKER:IsOnTracker(TRACK_TYPE_QUEST,q) then FOCUSED_QUEST_TRACKER:StopTracking(TRACK_TYPE_QUEST,q) end
end
local function set(q,mode,id)
    if not IsValidQuestIndex(q) or (id and qkey(q)~=id) then return end
    profile()[qkey(q)]=mode
    if mode then untrack(q) end
    dirty=true
end
local function follow(q,id)
    if not IsValidQuestIndex(q) or (id and qkey(q)~=id) then return end
    set(q,nil,id)
    if FOCUSED_QUEST_TRACKER then FOCUSED_QUEST_TRACKER:ForceAssist(q) end
    off=0;dirty=true
end
local function addActions(q)
    local id=qkey(q)
    AddMenuItem(tr("Havoc: Quest verfolgen","Havoc: Track quest"),function()follow(q,id)end)
    if state(q) then AddMenuItem(tr("Havoc: Wieder einblenden","Havoc: Show again"),function()set(q,nil,id)end)
    else
        AddMenuItem(tr("Havoc: Pausieren","Havoc: Pause"),function()set(q,"paused",id)end)
        AddMenuItem(tr("Havoc: Verbergen","Havoc: Hide"),function()set(q,"hidden",id)end)
    end
end
local function menu(owner,q)
    if not IsValidQuestIndex(q) then return end
    ClearMenu()
    addActions(q)
    local id=qkey(q)
    AddMenuItem(tr("Auf Karte zeigen","Show on map"),function()if IsValidQuestIndex(q) and qkey(q)==id then ZO_WorldMap_ShowQuestOnMap(q)end end)
    if CanAbandonJournalQuest(q) then AddMenuItem(tr("Quest abbrechen","Abandon quest"),function()if IsValidQuestIndex(q) and qkey(q)==id then QUEST_JOURNAL_MANAGER:ConfirmAbandonQuest(q)end end) end
    ShowMenu(owner)
end
local function position()
    if not root then return end
    local sc=math.max(.6,math.min(2.5,(cfg.scale or 100)/100))
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    cfg.x=math.max(32-W*sc,math.min(cfg.x or sw-W*sc-38,sw-32))
    cfg.y=math.max(0,math.min(cfg.y or 220,sh-27*sc))
    root:ClearAnchors();root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,cfg.x,cfg.y);root:SetScale(sc)
end
local function stop()drag=nil;grip:SetHandler("OnUpdate",nil)end
local hovered,pages={},{}
local function details(q,background,step)
    local list={}
    local function append(s)
        if type(s)~="string" or s=="" then return end
        local line=""
        for word in s:gmatch("%S+") do
            if #line+#word>40 and line~="" then list[#list+1]=line;line=word
            else line=line=="" and word or line.." "..word end
        end
        if line~="" then list[#list+1]=line end
    end
    append(step)
    local seen={}
    for s=QUEST_MAIN_STEP_INDEX,GetJournalQuestNumSteps(q) do
        for c=1,GetJournalQuestNumConditions(q,s) do
            local text,cur,max,failed,complete,_,visible=GetJournalQuestConditionInfo(q,s,c,false)
            if visible and not failed and not complete and text and text~="" and not seen[text] then
                seen[text]=true
                if text~=step then append("• "..text..((max or 0)>1 and " ("..(cur or 0).."/"..max..")" or "")) end
            end
        end
    end
    if background and background~="" and background~=step then list[#list+1]="";append(background) end
    return list
end

local function rebuild()
    local listing={}
    for q=1,MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(q) then
            local st=state(q)
            if st~="hidden" then
                local name,background,step=GetJournalQuestInfo(q)
                local zone=GetJournalQuestLocationInfo(q)
                local focused=GetTrackedIsAssisted(TRACK_TYPE_QUEST,q)
                if focused and st=="paused" then untrack(q);focused=false end
                local kind=GetJournalQuestType(q)
                local repeatable=GetJournalQuestRepeatType(q)>QUEST_REPEAT_NOT_REPEATABLE
                local story=kind==QUEST_TYPE_MAIN_STORY or GetJournalQuestZoneDisplayType(q)==ZONE_DISPLAY_TYPE_ZONE_STORY
                local icon=story and "EsoUI/Art/Compass/zoneStoryQuest_icon.dds" or repeatable and "EsoUI/Art/Compass/repeatableQuest_icon.dds" or "EsoUI/Art/Compass/quest_icon.dds"
                listing[#listing+1]={index=q,name=zo_strformat("<<1>>",name),zone=zone or "",step=step or "",background=background or "",state=st,focused=focused,icon=icon}
            end
        end
    end
    table.sort(listing,function(a,b)
        if a.focused~=b.focused then return a.focused end
        if (a.state=="paused")~=(b.state=="paused") then return b.state=="paused" end
        if a.zone~=b.zone then return a.zone<b.zone end
        return a.name<b.name
    end)
    off=math.max(0,math.min(off,math.max(0,#listing-N)))
    local y=33
    local edit=HavocBigPackLocale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui")
    for i,r in ipairs(rows) do
        local e=listing[off+i]
        r.index=e and e.index
        r.frame:SetHidden(not e and not(edit and i==1))
        if e then
            local expanded=e.focused or hovered.index==e.index
            local rh=expanded and 170 or 30
            rect(r.frame,root,0,y,W,rh);y=y+rh+3
            rect(r.icon,r.frame,6,3,24,24)
            rect(r.title,r.frame,36,2,W-44,26)
            rect(r.zone,r.frame,8,30,W-16,21)
            rect(r.step,r.frame,8,54,W-16,112)
            r.icon:SetTexture(e.icon);r.title:SetText(e.name)
            r.title:SetColor(e.focused and 1 or .94,e.focused and .86 or .76,e.focused and .46 or .39,e.state and .56 or 1)
            r.zone:SetHidden(not expanded);r.step:SetHidden(not expanded)
            r.zone:SetText(e.state=="paused" and tr("Pausiert","Paused") or zo_strformat("<<1>>",e.zone))
            if expanded then
                local lines=details(e.index,e.background,e.step)
                local page=math.max(1,math.min(pages[e.index] or 1,math.max(1,#lines-5)))
                pages[e.index]=page;r.detailPages=math.max(1,#lines-5)
                local part={}
                for j=page,math.min(page+5,#lines) do part[#part+1]=lines[j]end
                r.step:SetText(table.concat(part,"\n"))
            else r.step:SetText("");r.detailPages=nil end
            r.frame:SetCenterColor(e.focused and .24 or .11,.025,.035,e.state and .36 or .72)
        elseif edit and i==1 then
            rect(r.frame,root,0,y,W,27);y=y+30
            r.icon:SetTexture("EsoUI/Art/Compass/quest_icon.dds");r.title:SetText(tr("QuestTracker - Vorschau","Quest tracker - preview"));r.zone:SetHidden(true);r.step:SetHidden(true)
        end
    end
    root:SetHeight(math.max(30,y))
    grip.caption:SetText(tr("QUESTS","QUESTS").."  ("..#listing..")"..(edit and "  |  "..tr("Ziehen","Drag") or ""))

    dirty=false
end
local function update()
    if not root then return end
    local cursor=cfg.enabled and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    local edit=cursor and HavocBigPackLocale.CanEditHUD()
    local visible=cfg.enabled and current()
    root:SetHidden(not visible);grip:SetHidden(not visible);grip:SetMouseEnabled(edit and true or false);root:SetAlpha(cursor and 1 or (IsUnitInCombat("player") and .12 or 1))
    for _,r in ipairs(rows) do r.hit:SetMouseEnabled(cursor and true or false) end
    if not edit and drag then stop() end
    if not cursor and hovered.index then hovered.index=nil;dirty=true end
    if visible and (dirty or edit~=root.lastEdit) then root.lastEdit=edit;rebuild() end
end
local function setupJournal()
    if ZO_QuestJournal_Quests_Keyboard and ZO_QuestJournal_Quests_Keyboard.QuestJournalNavigationEntry_OnMouseUp then
        ZO_PostHook(ZO_QuestJournal_Quests_Keyboard,"QuestJournalNavigationEntry_OnMouseUp",function(control,button,inside)
            if not cfg.enabled or button~=MOUSE_BUTTON_INDEX_RIGHT or not inside or not control.node or not control.node.data then return end
            local q=control.node.data.questIndex
            if q and IsValidQuestIndex(q) then addActions(q);ShowMenu(control)end
        end)
    end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."QuestTracker",EVENT_ADD_ON_LOADED)
    cfg=ZO_SavedVars:NewAccountWide("HavocBigPackSettings",1,"Tracker",{enabled=true,scale=100,characters={}})
    root=WM:CreateTopLevelWindow(ADDON.."QuestTracker");root:SetDimensions(W,N*(H+3));root:SetDrawLayer(DL_OVERLAY);root:SetMouseEnabled(false);root:SetHidden(true)
    for i=1,N do
        local frame=box(root,0,(i-1)*(H+3),W,H,{.11,.025,.035,.72},{.52,.32,.16,.78})
        local icon=WM:CreateControl(nil,frame,CT_TEXTURE);rect(icon,frame,4,5,28,28);icon:SetMouseEnabled(false)
        local title=label(frame,36,1,W-42,26,"$(BOLD_FONT)|19|soft-shadow-thick",gold)
        local zone=label(frame,36,21,W-42,21,"$(BOLD_FONT)|16|soft-shadow-thick",{.95,.85,.67,1})
        local step=label(frame,6,36,W-12,112,"$(MEDIUM_FONT)|17|soft-shadow-thick",{1,.96,.89,1});step:SetMaxLineCount(6);step:SetVerticalAlignment(TEXT_ALIGN_TOP)
        local r={frame=frame,icon=icon,title=title,zone=zone,step=step}
        local hit=WM:CreateControl(nil,frame,CT_BUTTON);hit:SetAnchorFill(frame);hit:SetMouseEnabled(false);r.hit=hit
        hit:SetHandler("OnMouseUp",function(self,button,inside)if inside and r.index then if button==MOUSE_BUTTON_INDEX_RIGHT then menu(self,r.index) elseif button==MOUSE_BUTTON_INDEX_LEFT then follow(r.index) end end end)
        hit:SetHandler("OnMouseEnter",function()if r.index then hovered.index=r.index;pages[r.index]=1;dirty=true end end)
        hit:SetHandler("OnMouseExit",function()if hovered.index==r.index then hovered.index=nil;dirty=true end end)
        hit:SetHandler("OnMouseWheel",function(_,delta)if r.index and r.detailPages and r.detailPages>1 then pages[r.index]=math.max(1,math.min(r.detailPages,(pages[r.index] or 1)+(delta<0 and 2 or -2))) else off=off+(delta<0 and 1 or -1) end;dirty=true end)
        rows[i]=r
    end
    grip=box(root,0,0,W,30,{.14,.026,.032,.97})
    grip.caption=label(grip,8,0,W-16,30,"$(BOLD_FONT)|20|soft-shadow-thick",gold);grip:SetHidden(true)
    grip:SetHandler("OnMouseDown",function(_,key)if key~=MOUSE_BUTTON_INDEX_LEFT then return end;local x,y=GetUIMousePosition();drag={dx=x-root:GetLeft(),dy=y-root:GetTop()};grip:SetHandler("OnUpdate",function()if drag then local mx,my=GetUIMousePosition();cfg.x=mx-drag.dx;cfg.y=my-drag.dy;position()end end)end)
    grip:SetHandler("OnMouseUp",function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stop()end end)
    grip:SetHandler("OnMouseWheel",function(_,delta)cfg.scale=math.max(60,math.min(250,cfg.scale+(delta>0 and 5 or -5)));position()end)
    EM:RegisterForEvent(ADDON.."QuestTrackerDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stop()end end)
    for _,event in ipairs({EVENT_QUEST_ADDED,EVENT_QUEST_ADVANCED,EVENT_QUEST_CONDITION_COUNTER_CHANGED,EVENT_QUEST_LIST_UPDATED,EVENT_TRACKING_UPDATE}) do EM:RegisterForEvent(ADDON.."TrackerChange",event,function()dirty=true end)end
    EM:RegisterForEvent(ADDON.."TrackerRemove",EVENT_QUEST_REMOVED,function(_,completed,index,name,zone,poi,id)if id then profile()[tostring(id)]=nil end;dirty=true end)
    EM:RegisterForEvent(ADDON.."TrackerReady",EVENT_PLAYER_ACTIVATED,function()native();dirty=true end)
    EM:RegisterForUpdate(ADDON.."TrackerRender",125,update)
    SLASH_COMMANDS["/havocbigpacktracker"]=function(arg)
        if arg=="an" then cfg.enabled=true elseif arg=="aus" then cfg.enabled=false elseif arg=="reset" then cfg.x=nil;cfg.y=nil;cfg.scale=100;position()elseif tonumber(arg) then cfg.scale=math.max(60,math.min(250,tonumber(arg)));position()end
        native();dirty=true;update()
    end
    HavocBigPackQuestTracker={IsPaused=function(q)return cfg.enabled and state(q)~=nil end}
    position();setupJournal();native()
end
EM:RegisterForEvent(ADDON.."QuestTracker",EVENT_ADD_ON_LOADED,loaded)
