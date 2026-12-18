-- One verified sealed writ per interaction. The client owns the Talk action.
local W=WritLedger
local epoch,stage,offer,paid,opening=0,nil,nil,nil,nil
local sequence=0
local function lower(text)
    return string.lower((text or ""):gsub("%^.*",""):gsub("|c%x%x%x%x%x%x",""):gsub("|r",""))
end
local function isRolis(name) return lower(name)=="rolis hlaalu" end
local function atRolis()
    local t=GetInteractionType()
    return (t==INTERACTION_CONVERSATION or t==INTERACTION_QUEST) and isRolis(GetUnitName("interact"))
end
local function enabled()
    return W.online and not W.brewing and not W.inFlight and not IsUnitInCombat("player")
        and not IsUnitDead("player") and GetCVar("language.2")=="en"
end
local function reset()
    epoch=epoch+1
    sequence=sequence+1
    stage,offer,paid,opening=nil,nil,nil,nil
end
W.cancelDelivery=reset
local function fallback(msg)
    local w=offer or opening
    reset()
    W.message(msg or "Open a ready Alchemy writ in your backpack.")
    if w and W.sv.chat and W.sameContract(w) then d(w.link) end
end
local function usable(w)
    if not enabled() or not W.sv.open or W.alchemyQuest() or
       GetNumJournalQuests()>=MAX_JOURNAL_QUESTS or not W.sameContract(w) then return false end
    local items=W.scan().products
    return (items[w.key] or 0)>=16
end
local function requestNext()
    if not enabled() or not W.sv.open or opening or offer or W.alchemyQuest() then return end
    local p=W.refresh()
    local w=p and p.ready[1]
    if not w then return end
    if GetNumJournalQuests()>=MAX_JOURNAL_QUESTS then
        return fallback("Journal full. Free a quest slot.")
    end
    if not usable(w) then return end
    opening=w
    if atRolis() then EndInteraction(GetInteractionType()) end
    local function use(tries)
        if opening~=w then return end
        if not enabled() or not W.sv.open or W.alchemyQuest() then return reset() end
        if IsInteracting() then
            if atRolis() and tries<5 then zo_callLater(function() use(tries+1) end,150) return end
            return fallback()
        end
        if not usable(w) then return fallback("Batch changed. Speak to Rolis again.") end
        opening=nil
        offer=w
        zo_callLater(function()
            if offer==w then fallback("Confirm the writ, or open it from your bag.") end
        end,3800)
        if IsProtectedFunction("UseItem") then
            local ok=CallSecureProtected("UseItem",BAG_BACKPACK,w.slot)
            if not ok and offer==w then return fallback() end
        else
            UseItem(BAG_BACKPACK,w.slot)
        end
    end
    zo_callLater(function() use(0) end,410)
end

local function contractOffer()
    local text,response=GetOfferedQuestInfo()
    local name=lower(GetUnitName("interact"))
    if name:find("writ",1,true) and not name:find("alchem",1,true) then return false end
    return lower(text):find("rolis hlaalu",1,true) and lower(response):find("accept the contract",1,true)
end
function W.offered()
    local w=offer
    if not w or w.accepting then return end
    if not contractOffer() then return fallback("Check the offer and accept it manually.") end
    -- Recheck immediately before accepting in case the player backed out.
    w.accepting=true
    zo_callLater(function()
        if offer~=w then return end
        if not contractOffer() or not usable(w) then
            return fallback("Confirm the Alchemy contract on screen.")
        end
        offer=nil
        AcceptOfferedQuest()
        W.message("Confirm if prompted, then talk to Rolis.")
    end,180)
end

local function turnOption(quest,followup)
    local count,single,exact=0,nil,nil
    for i=1,GetChatterOptionCount() do
        local text,t=GetChatterOption(i)
        if t==CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS or t==CHATTER_START_COMPLETE_QUEST then
            count=count+1
            local option=lower(text)
            if option:find("alchem",1,true) or option:find("concoction",1,true) then
                exact=i
            elseif option:find("finish the job",1,true) and followup then
                single=i
            elseif option:find("i've finished the job",1,true) and GetJournalQuestIsComplete(quest) then
                single=i
            end
        end
    end
    return exact or (count==1 and single or nil),count
end
local function examine(first)
    if not enabled() or not atRolis() or opening or offer or paid then return end
    local q=W.alchemyQuest()
    if not q then
        if first and W.sv.open and not stage then
            -- Do not interrupt other jobs, a shop selection or an unrelated NPC.
            for i=1,GetChatterOptionCount() do
                local _,t=GetChatterOption(i)
                if t==CHATTER_START_COMPLETE_QUEST or t==CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS then return end
            end
            requestNext()
        end
        return
    end
    if not W.sv.deliver or not W.titleMatch(GetJournalQuestName(q)) then return end
    local choice=turnOption(q,stage and stage.quest==q)
    if choice then
        local line=GetChatterOption(choice)
        if stage and stage.last==line then return end
        stage={quest=q,last=line}
        SelectChatterOption(choice)
    elseif first then
        W.message("Select the Alchemy job at Rolis.")
    end
end
function W.chatter(_,count)
    if not enabled() then return end
    sequence=sequence+1
    if not isRolis(GetUnitName("interact")) then
        stage=nil
        epoch=epoch+1
        return
    end
    epoch=epoch+1
    local ticket=epoch
    zo_callLater(function() if epoch==ticket then examine(true) end end,220)
end
function W.updated()
    if not stage then return end
    local ticket=epoch
    zo_callLater(function() if epoch==ticket then examine(false) end end,160)
end
function W.chatterEnd()
    epoch=epoch+1
    stage=nil
    -- EndInteraction also fires before our own delayed UseItem request.
    if offer then offer=nil end
end
function W.completeDialog(_,q)
    if not enabled() or not W.sv.deliver or not atRolis() or q~=W.alchemyQuest()
        or not W.titleMatch(GetJournalQuestName(q)) then return end
    epoch=epoch+1
    local ticket=epoch
    zo_callLater(function()
        if epoch~=ticket or paid or not enabled() or not W.sv.deliver or not atRolis()
           or W.alchemyQuest()~=q or not W.titleMatch(GetJournalQuestName(q))
           or not GetJournalQuestIsComplete(q) then return end
        paid={idx=q,id=GetJournalQuestId(q)}
        local token=paid
        CompleteQuest()
        zo_callLater(function()
            if paid==token then fallback("Finish the job on screen, then talk again.") end
        end,4000)
    end,200)
end
function W.questRemoved(_,done,idx,name,zone,poi,id)
    W.changed()
    if not W.titleMatch(name) then return end
    local verified=paid and paid.idx==idx and (not id or id==0 or paid.id==id)
    reset()
    if not done or not verified or not enabled() then return end
    -- CHATTER_END can follow QUEST_REMOVED. Only a new interaction,
    -- cancellation, or new quest should invalidate the next contract.
    local ticket=sequence
    zo_callLater(function()
        if sequence~=ticket or not enabled() then return end
        local p=W.refresh()
        if not p or #p.ready==0 then W.message("Alchemy hand-in complete.") return end
        W.message("Next writ ready. Talk to Rolis.")
        if W.sv.open then
            local _,target,blocked=GetGameCameraInteractableActionInfo()
            if atRolis() or (not IsInteracting() and not blocked and isRolis(target)) then requestNext() end
        end
    end,500)
end
function W.questAdded(_,idx,name)
    if W.titleMatch(name) then
        reset()
        W.message("Alchemy writ accepted. Talk to Rolis.")
    end
    W.changed()
end
