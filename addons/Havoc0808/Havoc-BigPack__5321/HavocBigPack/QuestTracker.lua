local HavocBigPack, GetChatterOptionCount, IsInGamepadPreferredMode, IsInteracting, IsUnderArrest, IsValidQuestIndex, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT = HavocBigPack, GetChatterOptionCount, IsInGamepadPreferredMode, IsInteracting, IsUnderArrest, IsValidQuestIndex, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT
local TRACK_TYPE_QUEST, ipairs, math, tostring, type, unpack = TRACK_TYPE_QUEST, ipairs, math, tostring, type, unpack
-- Havoc BigPack: independent, native-API quest tracker.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,root,grip,rows,drag,off= nil,nil,nil,{},nil,0
local W,H,N=344,30,12
local gold={.94,.76,.39,1}
local dirty=true
local fastButton
local function tr(de,en)return HavocBigPack.Locale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)end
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
    if FOCUSED_QUEST_TRACKER_FRAGMENT then FOCUSED_QUEST_TRACKER_FRAGMENT:SetHiddenForReason("HavocBigPack.QuestTracker",cfg.enabled,0,0) end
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
    local sw,sh=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    cfg.x=math.max(32-W*sc,math.min(cfg.x or sw-W*sc-38,sw-32))
    cfg.y=math.max(0,math.min(cfg.y or 220,sh-27*sc))
    root:ClearAnchors();HavocBigPack.StableUI.Anchor(root,TOPLEFT,GuiRoot,TOPLEFT,cfg.x,cfg.y);HavocBigPack.StableUI.SetScale(root,sc)
end
local function stop()drag=nil;grip:SetHandler("OnUpdate",nil)end
local hovered,pages={},{}
local function details(q,step,measure)
    local list={}
    local function append(s)
        if type(s)~="string" or s=="" then return end
        s=s:gsub("\194\160"," "):gsub("\226\128\175"," ")
        local line=""
        local scale=math.max(.25,GetUIGlobalScale()*math.min(1,root:GetScale()))
        for word in s:gmatch("%S+") do
            local candidate=line=="" and word or line.." "..word
            if line~="" and (#candidate>32 or measure:GetStringWidth(candidate)/scale>W-34) then
                list[#list+1]=line;line=word
            else
                line=candidate
            end
        end
        if line~="" then list[#list+1]=line end
    end
    local seen,conditions={},{}
    local stepLine=nil
    for s=QUEST_MAIN_STEP_INDEX,GetJournalQuestNumSteps(q) do
        for c=1,GetJournalQuestNumConditions(q,s) do
            local text,cur,max,failed,complete,_,visible=GetJournalQuestConditionInfo(q,s,c,false)
            if visible and not failed and text and text~="" and not seen[text] then
                local counted=type(max)=="number" and max>1
                if counted or not complete then
                    seen[text]=true
                    local counter=counted and string.format("%d/%d",math.max(0,math.min(cur or 0,max)),max) or nil
                    local shown=text
                    if counter and not text:find(counter,1,true) then shown=shown.." ("..counter..")" end
                    if text==step then stepLine=shown else conditions[#conditions+1]="- "..shown end
                end
            end
        end
    end
    if stepLine then append(stepLine) elseif #conditions==0 then append(step) end
    for _,condition in ipairs(conditions) do append(condition) end
    return list
end

-- A turn-in quest uses the native completion flag or the active final/ending step.
-- Never treat the completion of just an ordinary objective as a finished quest.
local function plainQuestText(text)
    if type(text)~="string" then return "" end
    return text:gsub("[A-Z]",string.lower):gsub("|c%x%x%x%x%x%x",""):gsub("|r",""):gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
end
local function hasAny(text,words)
    for _,word in ipairs(words) do if text:find(word,1,true) then return true end end
    return false
end
local function undauntedReturn(text)
    local giver=hasAny(text,{"bolgrul","maj al-ragath","glirion","urgarlag"})
    local complete=hasAny(text,{"herausforderung abgeschlossen","habe meine feinde","completed this challenge","defeated my enemies","defeated the enemies"})
    local finished=hasAny(text,{"besiegt","abgeschlossen","completed","defeated"})
    local returning=hasAny(text,{"zurückkehren","zurück","kehren","aufsuchen","suchen.","return to","seek out","find ","speak to","talk to"})
    return giver and complete and finished and returning and not hasAny(text,{"noch nicht","nicht besiegt","not yet"})
end
local function directUndauntedReturn(raw)
    local text=plainQuestText(raw)
    if not hasAny(text,{"bolgrul","maj al-ragath","glirion","urgarlag"}) then return false end
    -- Exact imperative return objectives from the currently active quest conditions.
    return (text:find("^kehrt zu ")~=nil and hasAny(text,{"zur"..string.char(195,188).."ck","zurueck"})) or
           text:find("^return to ")~=nil or text:find("^go back to ")~=nil
end
local function undauntedConditionReady(q,step,override,count)
    local pledge=QUEST_TYPE_UNDAUNTED_PLEDGE and GetJournalQuestType(q)==QUEST_TYPE_UNDAUNTED_PLEDGE
    local repeatable=GetJournalQuestRepeatType(q)>QUEST_REPEAT_NOT_REPEATABLE
    if not (pledge or repeatable) then return false end
    if type(count)=="number" and count>0 and GetJournalQuestConditionInfo then
        local found=false
        for i=1,count do
            local condition,_,_,failed,done,_,visible=GetJournalQuestConditionInfo(q,QUEST_MAIN_STEP_INDEX,i,false)
            if visible and not failed and not done then
                if not directUndauntedReturn(condition) then return false end
                found=true
            end
        end
        if found then return true end
    end
    return directUndauntedReturn(step) or directUndauntedReturn(override)
end
local function turnInReady(q,completed,stepType,stepText)
    if completed==true then return true end
    if QUEST_STEP_TYPE_END and stepType==QUEST_STEP_TYPE_END then return true end
    local _,_,mainType,override,count=GetJournalQuestStepInfo(q,QUEST_MAIN_STEP_INDEX)
    if QUEST_STEP_TYPE_END and mainType==QUEST_STEP_TYPE_END then return true end
    local text=plainQuestText(stepText)
    -- Undaunted quests can use an ordinary AND/OR step for returning to their giver.
    -- Match the actual finished-challenge/enemies-defeated wording, not generic "talk to".
    if undauntedReturn(text) or undauntedReturn(plainQuestText(override)) then return true end
    if undauntedConditionReady(q,stepText,override,count) then return true end
    -- For other quests, a remaining hand-in objective must match ESO's own ending goal.
    -- Do not infer completion from a partially completed or ordinary dialogue step.
    if not GetJournalQuestEnding or not GetJournalQuestConditionInfo then return false end
    local ok,goal=pcall(GetJournalQuestEnding,q)
    if not ok then return false end
    local ending=plainQuestText(goal)
    if ending=="" or type(count)~="number" or count<1 then return false end
    local matched=false
    for i=1,count do
        local condition,_,_,failed,done,_,visible,kind=GetJournalQuestConditionInfo(q,QUEST_MAIN_STEP_INDEX,i,false)
        if visible and not failed and not done then
            local handIn=(QUEST_CONDITION_TYPE_TALK_TO and kind==QUEST_CONDITION_TYPE_TALK_TO) or (QUEST_CONDITION_TYPE_GIVE_ITEM and kind==QUEST_CONDITION_TYPE_GIVE_ITEM)
            if not handIn or plainQuestText(condition)~=ending then return false end
            matched=true
        end
    end
    return matched
end
local function rebuild()
    local listing={}
    for q=1,MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(q) then
            local st=state(q)
            if st~="hidden" then
                local name,_,step,stepType,_,completed=GetJournalQuestInfo(q)
                local zone=GetJournalQuestLocationInfo(q)
                local focused=GetTrackedIsAssisted(TRACK_TYPE_QUEST,q)
                if focused and st=="paused" then untrack(q);focused=false end
                local kind=GetJournalQuestType(q)
                local repeatable=GetJournalQuestRepeatType(q)>QUEST_REPEAT_NOT_REPEATABLE
                local story=kind==QUEST_TYPE_MAIN_STORY or GetJournalQuestZoneDisplayType(q)==ZONE_DISPLAY_TYPE_ZONE_STORY
                local icon=story and "EsoUI/Art/Compass/zoneStoryQuest_icon.dds" or repeatable and "EsoUI/Art/Compass/repeatableQuest_icon.dds" or "EsoUI/Art/Compass/quest_icon.dds"
                listing[#listing+1]={index=q,name=zo_strformat("<<1>>",name),zone=zone or "",step=step or "",state=st,focused=focused,icon=icon,completed=turnInReady(q,completed,stepType,step)}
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
    local edit=HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    for i,r in ipairs(rows) do
        local e=listing[off+i]
        r.index=e and e.index
        r.frame:SetHidden(not e and not(edit and i==1))
        r.ready:SetHidden(not (e and e.completed))
        if e then
            local expanded=e.focused or hovered.index==e.index
            local lines=expanded and details(e.index,e.step,r.step) or nil
            local detailHeight=lines and math.max(30,math.min(6,#lines)*26+4) or 0
            local rh=expanded and (62+detailHeight) or 30
            rect(r.frame,root,0,y,W,rh);y=y+rh+3
            rect(r.icon,r.frame,6,3,24,24)
            rect(r.title,r.frame,36,2,e.completed and W-126 or W-44,26)
            rect(r.zone,r.frame,8,30,W-16,21)
            rect(r.step,r.frame,8,54,W-16,detailHeight)
            r.icon:SetTexture(e.icon);r.title:SetText(e.name)
            r.title:SetColor(e.focused and 1 or .94,e.focused and .86 or .76,e.focused and .46 or .39,e.state and .56 or 1)
            r.zone:SetHidden(not expanded);r.step:SetHidden(not expanded)
            r.zone:SetText(e.state=="paused" and tr("Pausiert","Paused") or zo_strformat("<<1>>",e.zone))
            if expanded then
                local page=math.max(1,math.min(pages[e.index] or 1,math.max(1,#lines-5)))
                pages[e.index]=page;r.detailPages=math.max(1,#lines-5)
                local part={}
                for j=page,math.min(page+5,#lines) do part[#part+1]=lines[j]end
                r.step:SetText(table.concat(part,"\n"))
            else r.step:SetText("");r.detailPages=nil end
            r.frame:SetCenterColor(e.focused and .24 or .11,.025,.035,e.state and .36 or .72)
        elseif edit and i==1 then
            rect(r.frame,root,0,y,W,27);y=y+30
            rect(r.title,r.frame,36,2,W-44,26);r.icon:SetTexture("EsoUI/Art/Compass/quest_icon.dds");r.title:SetText(tr("QuestTracker - Vorschau","Quest tracker - preview"));r.zone:SetHidden(true);r.step:SetHidden(true)
        end
    end
    root:SetHeight(math.max(30,y))
    local readyCount=0
    for _,e in ipairs(listing) do if e.completed then readyCount=readyCount+1 end end
    local readyCountText=readyCount>0 and ("  |c62FF75" ..readyCount.." "..tr("fertig","ready").."|r") or ""
    grip.caption:SetText(tr("QUESTS","QUESTS").."  ("..#listing..")"..(edit and "  |  "..tr("Ziehen","Drag") or readyCountText))

    dirty=false
end
local function update()
    if not root then return end
    local cursor=cfg.enabled and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    local edit=cursor and HavocBigPack.Locale.CanEditHUD()
    local visible=cfg.enabled and current()
    root:SetHidden(not visible);grip:SetHidden(not visible);grip:SetMouseEnabled(edit and true or false);root:SetAlpha(cursor and 1 or (IsUnitInCombat("player") and .12 or 1))
    if fastButton then
        fastButton:SetMouseEnabled(cursor and true or false)
        local on=cfg.fastDialogue==true
        if fastButton.lastOn~=on then
            fastButton.lastOn=on
            fastButton.caption:SetText(tr("Dialog: ","Dialogue: ")..(on and tr("AN","ON") or tr("AUS","OFF")))
            fastButton:SetCenterColor(on and .22 or .10,on and .09 or .025,.032,.95)
        end
    end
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
-- Skip ordinary NPC dialogue; preserve persuasion, intimidation, travel and services.
local function setupDialogue()
    local bookToken=0
    EM:RegisterForEvent(ADDON.."QuickBook",EVENT_SHOW_BOOK,function()
        bookToken=bookToken+1
        if not cfg.fastDialogue then return end
        local token=bookToken
        zo_callLater(function()
            if token~=bookToken or not cfg.fastDialogue then return end
            if SCENE_MANAGER:IsShowing("loreReaderDefault") then
                SCENE_MANAGER:Hide("loreReaderDefault")
            elseif SCENE_MANAGER:IsShowing("gamepad_loreReaderDefault") then
                SCENE_MANAGER:Hide("gamepad_loreReaderDefault")
            end
        end,120)
    end)
    EM:RegisterForEvent(ADDON.."QuickBookEnd",EVENT_HIDE_BOOK,function()bookToken=bookToken+1 end)
    local serial,steps=0,0
    local function cancel() serial=serial+1 end
    local questDialog=false
    -- Do not auto-select the same page twice in one conversation.
    local dialogOpen,blocked=false,false
    local seenPages,seenAnswers={},{}
    local bodyText=""
    local lastAutoKey,lastAutoTime=nil,0
    local function beginSession()
        if dialogOpen then return end
        dialogOpen=true;blocked=false;steps=0;seenPages={};seenAnswers={};bodyText=""
    end
    local function endSession()
        cancel();questDialog=false;dialogOpen=false;blocked=false;steps=0
        seenPages={};seenAnswers={};bodyText=""
    end
    local function hold()
        blocked=true;cancel()
    end
    local function recordStep(key,answer)
        if blocked or steps>=30 then hold();return false end
        key=tostring(GetUnitName("interact") or "").."\031"..key
        local now=GetFrameTimeMilliseconds()
        local count=(seenAnswers[answer] or 0)+1
        if seenPages[key] or count>3 or (lastAutoKey==key and now-lastAutoTime<1800) then
            hold();return false -- hand control back; do not close the dialog
        end
        seenPages[key]=true;seenAnswers[answer]=count
        lastAutoKey,lastAutoTime=key,now;steps=steps+1
        return true
    end
    local function pageKey(count,idx,text)
        local fields={bodyText,tostring(idx),tostring(text),tostring(count)}
        for i=1,count do
            local label,kind,arg=GetChatterOption(i)
            fields[#fields+1]=tostring(label or "")
            fields[#fields+1]=tostring(kind or "")
            fields[#fields+1]=tostring(arg or "")
        end
        return table.concat(fields,"\030")
    end
    local function isQuestNPC()
        if GetInteractionType()==INTERACTION_QUEST then return true end
        local exists,available,questInteraction,questTarget=GetGameCameraInteractableInfo()
        if questInteraction or questTarget then return true end
        local name=GetUnitName("interact")
        if not name or name=="" then return false end
        name=zo_strformat("<<1>>",name):lower()
        if name=="" then return false end
        for q=1,MAX_JOURNAL_QUESTS do
            if IsValidQuestIndex(q) then
                local _,_,step,_,override,completed=GetJournalQuestInfo(q)
                if not completed and ((step and step:lower():find(name,1,true)) or (override and override:lower():find(name,1,true))) then return true end
            end
        end
        return false
    end
    local function dialogText(text)
        return zo_strformat("<<1>>",text or ""):gsub("Ü","ü"):gsub("Ä","ä"):gsub("Ö","ö"):lower()
    end
    local function manualReply(text,kind,teleport,tone)
        if kind==CHATTER_TALK_CHOICE_INTIMIDATE_DISABLED or kind==CHATTER_TALK_CHOICE_PERSUADE_DISABLED then return true end
        if (teleport and teleport>0) or (tone and tone~=DIALOGUE_TONE_TYPE_NONE and tone~=DIALOGUE_TONE_TYPE_NEUTRAL) then return true end
        local lower=dialogText(text)
        -- Enabled persuasion/intimidation options use ordinary chatter types: their labels identify them.
        for _,word in ipairs({"einschüchter","überred","überzeug","intimidat","persuad","persuas"}) do
            if lower:find(word,1,true) then return true end
        end
        -- Keep untyped transport choices manual as well as native teleport and service types.
        for _,phrase in ipairs({"reise nach","reisen nach","reise zu","reisen zu","fahrt nach","fahrt mich","bringt mich nach","bring mich nach","mit dem schiff","mit dem boot","nach reisen","teleportier","travel to","take me to","sail to","transport me","passage to","board the ship","by boat","by ship"}) do
            if lower:find(phrase,1,true) then return true end
        end
        return false
    end
    local function candidate(count,continuation)
        if not count or count<1 or IsUnderArrest() then return end
        local explicit,ordinary={},{}
        local questContext=questDialog or isQuestNPC()
        local interactionType=GetInteractionType()
        if interactionType~=INTERACTION_CONVERSATION and interactionType~=INTERACTION_QUEST then return end
        for i=1,count do
            local text,kind,arg,important,chosen,teleport,tone=GetChatterOption(i)
            if text and text~="" then
                if manualReply(text,kind,teleport,tone) then return end
                local quest=kind==CHATTER_START_NEW_QUEST_BESTOWAL or kind==CHATTER_START_COMPLETE_QUEST or kind==CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS
                local talk=kind==CHATTER_TALK_CHOICE or kind==CHATTER_START_TALK
                if quest or (talk and important) then
                    explicit[#explicit+1]={index=i,text=text,chosen=chosen}
                elseif talk then
                    ordinary[#ordinary+1]={index=i,text=text,chosen=chosen}
                elseif kind~=CHATTER_GOODBYE then
                    return -- never automate services, costs, transport or other action types
                end
            end
        end
        -- Prefer quest progression; NPCs often send regular chatter codes even for quest objectives.
        for _,option in ipairs(explicit) do
            if not option.chosen then return option.index,option.text end
        end
        if #explicit>0 then return end -- already-chosen quest replies must stay manual
        local _,goodbye,importantGoodbye=GetChatterFarewell()
        if importantGoodbye and questContext and not manualReply(goodbye,CHATTER_GOODBYE) then return 0,goodbye or "" end
        -- The user explicitly enabled fast dialogue: ordinary NPC replies no longer require a quest NPC flag.
        for _,option in ipairs(ordinary) do
            if not option.chosen then return option.index,option.text end
        end
        if #ordinary>0 then return end -- do not reselect an exhausted reply
        if questContext then return 0,goodbye or "" end
    end

    local function farewell(count)
        if count~=0 or blocked or not questDialog or not cfg.fastDialogue or IsUnderArrest() then return end
        local token=serial
        zo_callLater(function()
            if token~=serial or blocked or not cfg.fastDialogue or not IsInteracting() or GetChatterOptionCount()~=0 or IsUnderArrest() then return end
            local interaction=SYSTEMS:GetObject(ZO_INTERACTION_SYSTEM_NAME)
            if interaction and interaction.CloseChatter then
                questDialog=false;interaction:CloseChatter()
            end
        end,1)
    end
    local function advance(count,continuation)
        cancel()
        if not cfg.fastDialogue or blocked or steps>=30 then return end
        local token=serial
        local function run(attempt)
            if token~=serial or blocked or not cfg.fastDialogue or IsUnderArrest() then return end
            if not IsInteracting() or IsInteractionPending() then
                if attempt<5 then zo_callLater(function()run(attempt+1)end,45) end
                return
            end
            local currentCount=GetChatterOptionCount()
            if currentCount==0 then farewell(currentCount);return end
            local idx,text=candidate(currentCount,continuation)
            if idx==nil then return end
            if idx==0 then
                local interaction=SYSTEMS:GetObject(ZO_INTERACTION_SYSTEM_NAME)
                if interaction and interaction.CloseChatter then questDialog=false;interaction:CloseChatter() end
                return
            end
            -- Use current options only, after ESO has actually populated the dialog.
            local now,nowText=candidate(GetChatterOptionCount(),continuation)
            if idx~=now or text~=nowText then return end
            if not recordStep(pageKey(currentCount,idx,text),dialogText(text)) then return end
            questDialog=true
            SelectChatterOption(idx)
        end
        zo_callLater(function()run(1)end,30)
    end

    EM:RegisterForEvent(ADDON.."DialogueBegin",EVENT_CHATTER_BEGIN,function(_,count)
        beginSession()
        if count~=0 then questDialog=questDialog or isQuestNPC() end
        advance(count,false)
    end)
    EM:RegisterForEvent(ADDON.."DialogueNext",EVENT_CONVERSATION_UPDATED,function(_,body,count)
        beginSession();bodyText=tostring(body or "");advance(count,true)
    end)
    EM:RegisterForEvent(ADDON.."DialogueEnd",EVENT_CHATTER_END,endSession)
    EM:RegisterForEvent(ADDON.."DialogueOffer",EVENT_QUEST_OFFERED,function()
        cancel()
        beginSession()
        if blocked or not cfg.fastDialogue or IsInGamepadPreferredMode() then return end
        local token=serial
        zo_callLater(function()
            if token~=serial or blocked or not cfg.fastDialogue or not IsInteracting() or IsInGamepadPreferredMode() then return end
            local interaction=INTERACTION
            local option=interaction and interaction.optionControls and interaction.optionControls[1]
            if option and not option:IsHidden() and option.enabled and option.optionType==CHATTER_GENERIC_ACCEPT and type(option.optionIndex)=="function" then
                if not recordStep("offer\031"..bodyText,"@offer") then return end
                questDialog=true;interaction:SelectChatterOptionByIndex(1)
            end
        end,15)
    end)
    EM:RegisterForEvent(ADDON.."DialogueConfirm",EVENT_CONFIRM_INTERACT,hold)
    EM:RegisterForEvent(ADDON.."DialogueDeactivate",EVENT_PLAYER_DEACTIVATED,endSession)
    EM:RegisterForEvent(ADDON.."DialogueReward",EVENT_QUEST_COMPLETE_DIALOG,function(_,quest)
        cancel()
        beginSession()
        if blocked or not cfg.fastDialogue or IsInGamepadPreferredMode() or not IsValidQuestIndex(quest) then return end
        local token=serial
        zo_callLater(function()
            if token~=serial or blocked or not cfg.fastDialogue or not IsInteracting() or IsInGamepadPreferredMode() or not IsValidQuestIndex(quest) then return end
            -- Use the native reward action, including its currency-limit confirmation.
            local interaction=INTERACTION
            local option=interaction and interaction.optionControls and interaction.optionControls[1]
            if option and not option:IsHidden() and option.enabled and option.optionType==CHATTER_COMPLETE_QUEST and type(option.optionIndex)=="function" then
                if not recordStep("reward\031"..tostring(quest).."\031"..bodyText,"@reward:"..tostring(quest)) then return end
                questDialog=true;interaction:SelectChatterOptionByIndex(1)
            end
        end,15)
    end)
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."QuestTracker",EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Tracker",{enabled=true,scale=100,characters={},fastDialogue=false})
    cfg.dialogTrace=nil
    root=HavocBigPack.StableUI.Create(WM,ADDON.."QuestTracker");root:SetDimensions(W,N*(H+3));root:SetDrawLayer(DL_OVERLAY);root:SetMouseEnabled(false);root:SetHidden(true)
    for i=1,N do
        local frame=box(root,0,(i-1)*(H+3),W,H,{.11,.025,.035,.72},{.52,.32,.16,.78})
        local icon=WM:CreateControl(nil,frame,CT_TEXTURE);rect(icon,frame,4,5,28,28);icon:SetMouseEnabled(false)
        local title=label(frame,36,1,W-42,26,"$(BOLD_FONT)|19|soft-shadow-thick",gold)
        local zone=label(frame,36,21,W-42,21,"$(BOLD_FONT)|16|soft-shadow-thick",{.95,.85,.67,1})
        local step=label(frame,6,36,W-12,112,"$(MEDIUM_FONT)|17|soft-shadow-thick",{1,.96,.89,1});step:SetMaxLineCount(6);step:SetVerticalAlignment(TEXT_ALIGN_TOP)
        title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        -- Completion is ESO's quest-wide turn-in state, not the current step counter.
        local ready=box(frame,W-84,3,78,24,{.035,.25,.07,.98},{.27,.95,.37,1})
        ready:SetDrawLayer(DL_OVERLAY);ready:SetDrawLevel(3);ready:SetHidden(true)
        local tick=WM:CreateControl(nil,ready,CT_TEXTURE)
        rect(tick,ready,2,2,20,20);tick:SetTexture("EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds")
        tick:SetColor(.38,1,.48,1);tick:SetDrawLayer(DL_OVERLAY);tick:SetDrawLevel(4);tick:SetMouseEnabled(false)
        local readyText=label(ready,23,1,53,22,"$(BOLD_FONT)|12|soft-shadow-thick",{.65,1,.65,1})
        readyText:SetText(tr("ABGABE","TURN IN"));readyText:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        readyText:SetDrawLayer(DL_OVERLAY);readyText:SetDrawLevel(5)
        local r={frame=frame,icon=icon,title=title,zone=zone,step=step,ready=ready}
        local hit=WM:CreateControl(nil,frame,CT_BUTTON);hit:SetAnchorFill(frame);hit:SetMouseEnabled(false);r.hit=hit
        hit:SetHandler("OnMouseUp",function(self,button,inside)if inside and r.index then if button==MOUSE_BUTTON_INDEX_RIGHT then menu(self,r.index) elseif button==MOUSE_BUTTON_INDEX_LEFT then follow(r.index) end end end)
        hit:SetHandler("OnMouseEnter",function()if r.index then hovered.index=r.index;pages[r.index]=1;dirty=true end end)
        hit:SetHandler("OnMouseExit",function()if hovered.index==r.index then hovered.index=nil;dirty=true end end)
        hit:SetHandler("OnMouseWheel",function(_,delta)if r.index and r.detailPages and r.detailPages>1 then pages[r.index]=math.max(1,math.min(r.detailPages,(pages[r.index] or 1)+(delta<0 and 2 or -2))) else off=off+(delta<0 and 1 or -1) end;dirty=true end)
        rows[i]=r
    end
    grip=box(root,0,0,W,30,{.14,.026,.032,.97})
    grip.caption=label(grip,8,0,W-128,30,"$(BOLD_FONT)|20|soft-shadow-thick",gold);grip:SetHidden(true)
    fastButton=box(grip,W-118,3,111,24,{.10,.025,.032,.95})
    fastButton:SetDrawLevel(3)
    fastButton.caption=label(fastButton,4,0,103,24,"$(BOLD_FONT)|15|soft-shadow-thick",gold)
    fastButton.caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    fastButton:SetHandler("OnMouseUp",function(_,button,inside)
        if button==MOUSE_BUTTON_INDEX_LEFT and inside then cfg.fastDialogue=not cfg.fastDialogue;dirty=true end
    end)
    fastButton:SetHandler("OnMouseEnter",function(self)
        InitializeTooltip(InformationTooltip,self,BOTTOM,0,-8,TOP)
        SetTooltipText(InformationTooltip,tr("Questdialoge beschleunigen; Ueberreden, Einschuechtern und Reisen bleiben manuell","Skip quest dialogue; persuasion, intimidation and travel remain manual"))
    end)
    fastButton:SetHandler("OnMouseExit",function() ClearTooltip(InformationTooltip) end)
    grip:SetHandler("OnMouseDown",function(_,key)if key~=MOUSE_BUTTON_INDEX_LEFT then return end;local x,y=HavocBigPack.StableUI.Mouse();drag={dx=x-HavocBigPack.StableUI.Left(root),dy=y-HavocBigPack.StableUI.Top(root)};grip:SetHandler("OnUpdate",function()if drag and not IsInGamepadPreferredMode() then local mx,my=HavocBigPack.StableUI.Mouse();cfg.x=mx-drag.dx;cfg.y=my-drag.dy;position()end end)end)
    grip:SetHandler("OnMouseUp",function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stop()end end)
    grip:SetHandler("OnMouseWheel",function(_,delta)cfg.scale=math.max(60,math.min(250,cfg.scale+(delta>0 and 5 or -5)));position()end)
    EM:RegisterForEvent(ADDON.."QuestTrackerDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stop()end end)
    for _,event in ipairs({EVENT_QUEST_ADDED,EVENT_QUEST_ADVANCED,EVENT_QUEST_CONDITION_COUNTER_CHANGED,EVENT_QUEST_LIST_UPDATED,EVENT_TRACKING_UPDATE,EVENT_QUEST_COMPLETE_DIALOG,EVENT_QUEST_COMPLETE}) do EM:RegisterForEvent(ADDON.."TrackerChange",event,function()dirty=true end)end
    EM:RegisterForEvent(ADDON.."TrackerRemove",EVENT_QUEST_REMOVED,function(_,completed,index,name,zone,poi,id)if id then profile()[tostring(id)]=nil end;dirty=true end)
    EM:RegisterForEvent(ADDON.."TrackerReady",EVENT_PLAYER_ACTIVATED,function()native();dirty=true end)
    EM:RegisterForUpdate(ADDON.."TrackerRender",125,update)
    SLASH_COMMANDS["/havocquestcheck"]=function()
        local count=0
        for q=1,MAX_JOURNAL_QUESTS do
            if IsValidQuestIndex(q) and state(q)~="hidden" then
                local name,_,step,stepType,_,completed=GetJournalQuestInfo(q)
                local _,_,mainType=GetJournalQuestStepInfo(q,QUEST_MAIN_STEP_INDEX)
                local ready=turnInReady(q,completed,stepType,step)
                if ready then count=count+1 end
                d((ready and "|c62FF75[ABGABE]|r " or "[OFFEN] ")..zo_strformat("<<1>>",name).." ("..tostring(completed).."/"..tostring(stepType).."/"..tostring(mainType)..") "..tostring(step or ""))
            end
        end
        d("Havoc QuestTracker: "..count.." "..tr("abgabebereit.","ready to turn in."))
        dirty=true;update()
    end
    SLASH_COMMANDS["/havocbigpacktracker"]=function(arg)
        if arg=="an" then cfg.enabled=true elseif arg=="aus" then cfg.enabled=false elseif arg=="reset" then cfg.x=nil;cfg.y=nil;cfg.scale=100;position()elseif tonumber(arg) then cfg.scale=math.max(60,math.min(250,tonumber(arg)));position()end
        native();dirty=true;update()
    end
    HavocBigPack.QuestTracker={IsPaused=function(q)return cfg.enabled and state(q)~=nil end}
    position();setupJournal();setupDialogue();native()
end
EM:RegisterForEvent(ADDON.."QuestTracker",EVENT_ADD_ON_LOADED,loaded)
