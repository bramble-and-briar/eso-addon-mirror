-- Dialog-only adaptation of SquidMeat AutoInteract from the supplied MyUI console port.
MyUIMover.Register(function()
    local M=MyUIMover
    local defaults={enabled=false,important=false,writ=true,hardmode=true,cost=true}
    local sv=ZO_SavedVars:NewCharacterIdSettings("JHUIDialogVars",1,nil,defaults)
    local paused=false
    local allowed={}
    for _,name in ipairs({"CHATTER_START_TALK","CHATTER_TALK_CHOICE","CHATTER_START_NEW_QUEST_BESTOWAL","CHATTER_START_COMPLETE_QUEST"}) do
        if _G[name]~=nil then allowed[_G[name]]=true end
    end
    local function invoke(name,...)
        local fn=_G[name]
        if type(fn)~="function" then return end
        if IsProtectedFunction and IsProtectedFunction(name) and CallSecureProtected then pcall(CallSecureProtected,name,...)
        else pcall(fn,...) end
    end
    local function hasWrit()
        if not (GetNumJournalQuests and IsValidQuestIndex and GetJournalQuestType and GetJournalQuestIsComplete) then return false end
        for i=1,GetNumJournalQuests() do
            if IsValidQuestIndex(i) and GetJournalQuestType(i)==QUEST_TYPE_CRAFTING and not GetJournalQuestIsComplete(i) then return true end
        end
        return false
    end
    local function chatter()
        local getCount=GetChatterOptionCount or GetNumChatterOptions
        if not sv.enabled or paused or not getCount or not GetChatterOption then return end
        local count=tonumber((getCount())) or 0
        if count<=0 then return end
        if sv.writ and hasWrit() then paused=true;return end
        local getDifficulty=GetCurrentZoneDungeonDifficulty or GetCurrentDifficultySetting
        local vet=sv.hardmode and IsUnitInDungeon and getDifficulty and IsUnitInDungeon("player") and getDifficulty()==DUNGEON_DIFFICULTY_VETERAN
        local choice,special,allChosen=nil,nil,true
        for i=1,count do
            local txt,kind,_,important,chosen=GetChatterOption(i)
            if type(txt)~="string" then return end
            local lower=txt:lower()
            if vet and (lower:find("hard",1,true) or lower:find("suffer",1,true) or lower:find("prove",1,true) or lower:find("schwer",1,true) or lower:find("beweis",1,true)) then paused=true;return end
            if sv.cost and kind~=nil and (kind==CHATTER_TALK_CHOICE_MONEY or kind==CHATTER_TALK_CHOICE_PAY_BOUNTY or kind==CHATTER_START_PAY_BOUNTY) then paused=true;return end
            if sv.cost and GetChatterOptionCurrency then
                local ok,cost,_,amount=pcall(GetChatterOptionCurrency,i)
                if not ok or (cost and (tonumber(amount) or 0)>0) then paused=true;return end
            end
            if not chosen then
                allChosen=false
                if important and not sv.important then paused=true;return end
                if allowed[kind] then
                    choice=choice or i
                    if lower:find("[persuade]",1,true) or lower:find("[intimidate]",1,true) or lower:find("[überreden]",1,true) or lower:find("[einschüchtern]",1,true) then special=special or i end
                end
            end
        end
        if special or choice then invoke("SelectChatterOption",special or choice)
        elseif allChosen and INTERACTION_CONVERSATION then invoke("EndInteraction",INTERACTION_CONVERSATION) end
    end
    local function reg(event,fn) if event then EVENT_MANAGER:RegisterForEvent("JHUI_SkipDialogues",event,fn) end end
    reg(EVENT_CHATTER_BEGIN,function() paused=false;chatter() end)
    reg(EVENT_CHATTER_END,function() paused=false end)
    reg(EVENT_CONVERSATION_UPDATED,chatter)
    reg(EVENT_QUEST_OFFERED,chatter)
    reg(EVENT_QUEST_COMPLETE_DIALOG,function() if sv.enabled and not paused then invoke("CompleteQuest") end end)
    local options={}
    M.extraOptions[#M.extraOptions+1]={type="submenu",name="AutoInteract",controls=options}
    for _,v in ipairs({{"enabled","Skip Dialogues"},{"important","Skip Important Choices"},{"writ","Crafting Writ Detection"},{"hardmode","Hardmode Detection"},{"cost","Cost Detection"}}) do
        local key=v[1]
        options[#options+1]={type="checkbox",name=v[2],getFunc=function() return sv[key] end,setFunc=function(value) sv[key]=value end,default=defaults[key]}
    end
end)
