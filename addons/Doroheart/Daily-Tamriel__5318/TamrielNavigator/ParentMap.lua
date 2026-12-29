-- Independently obtain a quest's regional position without leaving the
-- user's map open or changing their waypoint or character position.
local TN=TamrielNavigator
local P={}
TN.ParentMap=P
local cached,pending,attempt={},nil,nil
local listener=false
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g,h=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h end
    TN.NoteFailure("parent.read")
end
local function finite(n)return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function id(n)return finite(n) and n>0 and n%1==0 end
local function point(x,y)return finite(x) and finite(y) and x>0 and x<1 and y>0 and y<1 end
local function rect(map)
    local x,y,w,h=read(GetUniversallyNormalizedMapInfo,map)
    if finite(x) and finite(y) and finite(w) and finite(h) and w>0 and h>0 then return {x=x,y=y,w=w,h=h} end
end
local function child(parent,map)
    local a,b=rect(map),rect(parent)
    if not a or not b or a.w>b.w+1e-6 or a.h>b.h+1e-6
        or a.x<b.x-1e-6 or a.y<b.y-1e-6 or a.x+a.w>b.x+b.w+1e-6 or a.y+a.h>b.y+b.h+1e-6 then return end
    return a,b
end
local function onParent(map,parent,x,y)
    if not point(x,y) then return end
    if map==parent then return x,y end
    local a,b=child(parent,map)
    if not a then return end
    local u,v=(a.x+x*a.w-b.x)/b.w,(a.y+y*a.h-b.y)/b.h
    if point(u,v) then return u,v end
end
function P.Bearing(origin,target)
    if not origin or not target or not id(origin.zoneId) or target.zoneId~=origin.zoneId
        or not id(origin.mapId) or not id(target.mapId) or origin.mapId==target.mapId then return end
    local _,count=read(GetMapFloorInfo)
    if not finite(count) or count>1 then return end
    local parent=read(GetMapIdByZoneId,origin.zoneId)
    if not id(parent) then return end
    local px,py=onParent(origin.mapId,parent,origin.x,origin.y)
    local x,y=onParent(target.mapId,parent,target.x,target.y)
    if px and x then
        local h={px=px,py=py,x=x,y=y,map=origin.mapId}
        -- Construct a short bearing INSIDE the actual local map, not a
        -- fabricated destination coordinate outside its bounds.
        local a,b=child(parent,origin.mapId)
        if a and b then
            local dx,dy=(x-px)*b.w/a.w,(y-py)*b.h/a.h
            local mag=math.sqrt(dx*dx+dy*dy)
            if mag>0 then
                dx,dy=dx/mag,dy/mag
                local limit=.08
                if dx>0 then limit=math.min(limit,(1-origin.x)/dx*.85) elseif dx<0 then limit=math.min(limit,-origin.x/dx*.85) end
                if dy>0 then limit=math.min(limit,(1-origin.y)/dy*.85) elseif dy<0 then limit=math.min(limit,-origin.y/dy*.85) end
                local u,v=origin.x+dx*limit,origin.y+dy*limit
                if limit>0 and point(u,v) then h.proxyX,h.proxyY=u,v end
            end
        end
        return h
    end
end
local function gameplay()
    if not SCENE_MANAGER or type(SCENE_MANAGER.IsShowing)~="function" then return false end
    if read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hud")~=true
        and read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hudui")~=true then return false end
    if read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"worldMap")==true
        or read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"gamepad_worldMap")==true
        or read(ZO_WorldMap_IsWorldMapShowing)==true
        or (WORLD_MAP_SCENE and read(WORLD_MAP_SCENE.IsShowing,WORLD_MAP_SCENE)==true)
        or (GAMEPAD_WORLD_MAP_SCENE and read(GAMEPAD_WORLD_MAP_SCENE.IsShowing,GAMEPAD_WORLD_MAP_SCENE)==true) then return false end
    return true
end
local function validQuest(q)
    return read(IsValidQuestIndex,q.slot)==true and read(GetJournalQuestId,q.slot)==q.questId
        and read(GetTrackedIsAssisted,TRACK_TYPE_QUEST,q.slot)==true
end
local function receive(_,task,pin,x,y,radius,inside,breadcrumb,npc,waypoint,symbolic)
    local q=pending
    if not q or q.task~=task then return end
    pending=nil
    local t=read(GetGameTimeMilliseconds)
    if not finite(t) or t<q.time or t-q.time>5000 or not validQuest(q)
        or not id(pin) or not point(x,y) or type(inside)~="boolean"
        or (symbolic~=nil and symbolic~=QUEST_PIN_STATE_NONE) then return end
    local zoneIndex=read(GetUnitZoneIndex,"player")
    if read(GetZoneId,zoneIndex)~=q.zoneId then return end
    cached[q.slot]={questId=q.questId,state=q.state,mapId=q.parent,zoneId=q.zoneId,x=x,y=y,time=t}
    if TN.RequestRefresh then read(TN.RequestRefresh) end
end
local function register()
    if listener then return true end
    if not EVENT_MANAGER or type(EVENT_MANAGER.RegisterForEvent)~="function" or not EVENT_QUEST_POSITION_REQUEST_COMPLETE then return false end
    listener=TN.TryRegister(EVENT_MANAGER.RegisterForEvent,"DailyTamrielParent",
        EVENT_QUEST_POSITION_REQUEST_COMPLETE,receive,"parent.event")
    return listener
end
local function probe(o,g,parent,candidates,state,time)
    if not gameplay() or read(DoesCurrentMapMatchMapForPlayerLocation)~=true
        or read(GetCurrentMapId)~=o.mapId
        or type(SetMapToMapId)~="function" or type(SetMapToPlayerLocation)~="function"
        or not register() then return false end
    local q={slot=g.journalIndex,questId=g.questId,state=state,zoneId=o.zoneId,parent=parent,time=time}
    if not validQuest(q) then return false end
    if pending and time>=pending.time and time-pending.time<5000 then return true end
    pending=nil
    if attempt and time>=attempt.time and time-attempt.time<2500 then return false end
    local same=attempt and attempt.questId==q.questId and attempt.state==state and attempt.parent==parent
    q.index=same and (attempt.index or 1)%math.max(1,#candidates)+1 or 1
    attempt=q
    local candidate=candidates[q.index]
    local start=o.mapId
    local task,poiX,poiY
    -- World map is hidden. Always restore the actual player map in the same
    -- call, even if a game function errors. No manually fired map callbacks.
    local ok=pcall(function()
        SetMapToMapId(parent)
        if GetCurrentMapId()~=parent then return end
        local _,_,zoneIndex,poi=read(GetJournalQuestLocationInfo,q.slot)
        if id(zoneIndex) and id(poi) and read(GetZoneId,zoneIndex)==q.zoneId then
            local x,y,_,_,shown,locked=read(GetPOIMapInfo,zoneIndex,poi)
            if shown==true and locked~=true and point(x,y) then poiX,poiY=x,y end
        end
        if candidate and type(RequestJournalQuestConditionAssistance)=="function" then
            task=read(RequestJournalQuestConditionAssistance,q.slot,candidate.step,candidate.condition)
        end
    end)
    if read(GetCurrentMapId)~=start then
        read(SetMapToPlayerLocation)
        if read(GetCurrentMapId)~=start then read(SetMapToMapId,start) end
    end
    if not ok then TN.NoteFailure("parent.probe") end
    if read(GetCurrentMapId)~=start or read(DoesCurrentMapMatchMapForPlayerLocation)~=true then
        TN.NoteFailure("parent.restore")
        return false
    end
    if not ok then return false end
    if poiX then cached[q.slot]={questId=q.questId,state=state,mapId=parent,zoneId=q.zoneId,x=poiX,y=poiY,time=time} end
    if id(task) then q.task=task;pending=q end
    return pending~=nil or poiX~=nil
end
function P.GetHint(o,g,zoneHint,signature,state,candidates)
    if not o or not o.mapId or not o.x or not g or g.dailySource~="journal" or zoneHint~=o.zoneId then return end
    if not state then
        if not g.turnIn then return end
        state="turnin:"..tostring(signature)
        candidates={{step=QUEST_MAIN_STEP_INDEX or 1,condition=1}}
    end
    local q={slot=g.journalIndex,questId=g.questId}
    if not validQuest(q) then return end
    if TN.Guide and TN.Guide.Current then
        local active=TN.Guide.Current()
        if not active or active.dailySource~="journal" or active.questId~=g.questId then return end
    end
    local parent=read(GetMapIdByZoneId,o.zoneId)
    local _,floors=read(GetMapFloorInfo)
    if not id(parent) or parent==o.mapId or not finite(floors) or floors>1 or not child(parent,o.mapId) then return end
    local now=read(GetGameTimeMilliseconds)
    if not finite(now) then return end
    local c=cached[q.slot]
    if c and (c.questId~=q.questId or c.state~=state or c.zoneId~=o.zoneId or c.mapId~=parent or now<c.time or now-c.time>300000) then
        cached[q.slot]=nil;c=nil
    end
    if c then return P.Bearing(o,c),true end
    local issued=probe(o,g,parent,candidates or {},state,now)
    c=cached[q.slot]
    if c then return P.Bearing(o,c),true end
    return nil,issued
end
