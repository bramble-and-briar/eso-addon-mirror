-- Native asynchronous quest-position requests, scoped to the current map.
local X=XBN
local Q={map=nil,pending={},points={},nextAt=0}
function X.InvalidateQuestPins()
    Q.map=nil;Q.pending={};Q.points={};Q.nextAt=0;Q.awaiting=false
end
local ending={}
for _,key in ipairs({"MAP_PIN_TYPE_QUEST_ENDING","MAP_PIN_TYPE_QUEST_COMPLETE","MAP_PIN_TYPE_ASSISTED_QUEST_ENDING","MAP_PIN_TYPE_TRACKED_QUEST_ENDING","MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_ENDING","MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_ENDING","MAP_PIN_TYPE_QUEST_REPEATABLE_ENDING","MAP_PIN_TYPE_QUEST_ZONE_STORY_ENDING","MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_ENDING","MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_ENDING"})do
    if _G[key]~=nil then ending[_G[key]]=true end
end
function X.QuestPinResult(_,task,pin,x,y,area,inside,breadcrumb)
    if not Q.pending[task] then return end
    Q.pending[task]=nil
    if Q.awaiting then Q.points={};Q.awaiting=false end
    if Q.map~=GetCurrentMapId() or inside~=true or breadcrumb==true or not X.ValidPosition(x,y) or x==0 and y==0 then return end
    local texture="chronik_quest_objective.dds"
    if ending[pin]then texture="quest_turnin.dds"
    elseif pin and pin==MAP_PIN_TYPE_QUEST_OFFER then texture="quest_offer.dds"
    elseif pin and pin==MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE then texture="quest_daily.dds"end
    for _,p in ipairs(Q.points)do if math.abs(p.x-x)<.0005 and math.abs(p.y-y)<.0005 and p.texture==texture then return end end
    Q.points[#Q.points+1]={x=x,y=y,texture=texture,area=area}
end
function X.PollQuestPins(map)
    if not X.db.miniQuests or not RequestJournalQuestConditionAssistance or not EVENT_QUEST_POSITION_REQUEST_COMPLETE or not GetJournalQuestInfo or not GetJournalQuestStepInfo or not GetJournalQuestConditionInfo then return {} end
    if Q.map~=map then X.InvalidateQuestPins();Q.map=map end
    local now=X.Now()
    if now>=Q.nextAt then
        Q.nextAt=now+5;Q.pending={};Q.awaiting=true
        local count=0
        for i=1,MAX_JOURNAL_QUESTS or 25 do
            if (not IsValidQuestIndex or IsValidQuestIndex(i)) and count<24 then
                local name,_,_,_,_,complete,tracked=GetJournalQuestInfo(i)
                if name and name~="" and tracked then
                    if complete then
                        local ok,task=pcall(RequestJournalQuestConditionAssistance,i,QUEST_MAIN_STEP_INDEX or 1,1)
                        if ok and type(task)=="number" and task>0 then Q.pending[task]=true;count=count+1 end
                    else
                    local steps=GetJournalQuestNumSteps and GetJournalQuestNumSteps(i) or 1
                    for step=1,math.min(steps or 1,8)do
                        local _,_,_,_,n=GetJournalQuestStepInfo(i,step)
                        for c=1,math.min(n or 0,12)do
                            local _,_,_,failed,done,_,visible=GetJournalQuestConditionInfo(i,step,c,true)
                            if visible and not failed and not done and count<24 then
                                local ok,task=pcall(RequestJournalQuestConditionAssistance,i,step,c)
                                if ok and type(task)=="number" and task>0 then Q.pending[task]=true;count=count+1 end
                            end
                        end
                    end
                    end
                end
            end
        end
        if count==0 then Q.points={};Q.awaiting=false end
    end
    return Q.points
end
function X.RegisterQuestPinEvents()
    if not EVENT_MANAGER or X.questPinEventsRegistered then return end
    X.questPinEventsRegistered=true
    if EVENT_QUEST_POSITION_REQUEST_COMPLETE then EVENT_MANAGER:RegisterForEvent(X.name.."QuestPinResult",EVENT_QUEST_POSITION_REQUEST_COMPLETE,X.QuestPinResult) end
    for _,name in ipairs({"EVENT_QUEST_ADDED","EVENT_QUEST_ADVANCED","EVENT_QUEST_REMOVED","EVENT_QUEST_CONDITION_COUNTER_CHANGED","EVENT_QUEST_COMPLETE"})do
        if _G[name] then EVENT_MANAGER:RegisterForEvent(X.name.."QuestPinDirty"..name,_G[name],X.InvalidateQuestPins) end
    end
end
