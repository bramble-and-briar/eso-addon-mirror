-- One verified sealed writ per interaction. The client owns the Talk action.
local W=WritLedger
local epoch,stage,offer,paid,opening=0,nil,nil,nil,nil
local sequence=0
local rewardDialog,finishing,acceptingWeapon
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
    rewardDialog,finishing,acceptingWeapon=nil,nil,nil
end
W.cancelDelivery=reset

-- Repeated Talk presses can bring Rolis back while the reward UI is closing.
-- Only dismiss his interaction during the short transition to the map.
local function closeRolis()
    if not finishing or not W.sv.finishMap or not enabled() then return false end
    local t=GetInteractionType()
    if t~=INTERACTION_CONVERSATION and t~=INTERACTION_QUEST
        and t~=INTERACTION_STORE and t~=INTERACTION_VENDOR then return false end
    if not isRolis(GetUnitName("interact")) then return false end
    EndInteraction(t)
    return true
end
function W.storeOpened()
    if finishing and not closeRolis() then finishing=nil end
end
local function finishBatch()
    W.message("Writ hand-ins complete.")
    if not W.sv.finishMap then return end
    local token={}
    finishing=token
    local scene=(IsConsoleUI() or IsInGamepadPreferredMode()) and "gamepad_worldMap" or "worldMap"
    local function showMap(tries)
        if finishing~=token then return end
        if not enabled() or not W.sv.finishMap then finishing=nil return end
        -- Give the quest callback a frame to unwind. A late CHATTER_END
        -- must not dismiss the map or invalidate this request.
        if tries==0 then closeRolis() end
        if finishing~=token then return end
        if SCENE_MANAGER:IsShowing(scene) then finishing=nil return end
        if not IsInteracting() and not W.writQuest() and SCENE_MANAGER:IsShowingBaseScene() then
            finishing=nil
            SCENE_MANAGER:Show(scene)
        elseif tries<20 then
            zo_callLater(function() showMap(tries+1) end,50)
        else
            finishing=nil
        end
    end
    zo_callLater(function() showMap(0) end,0)
end
local function fallback(msg)
    local w=offer or opening
    reset()
    W.message(msg or "Open a ready master writ in your backpack.")
    if w and W.sv.chat and W.sameContract(w) then d(w.link) end
end
local function usable(w)
    if not enabled() or not W.sv.open or not W.handles(w.craft) or W.writQuest(true) or
       GetNumJournalQuests()>=MAX_JOURNAL_QUESTS or not W.sameContract(w) then return false end
    local items=W.scan().products
    return (items[w.key] or 0)>=w.units
end
local function requestNext()
    if not enabled() or not W.sv.open or opening or offer or W.writQuest() then return end
    local p=W.refresh()
    local w=W.nextReady(p)
    if not w then return end
    if GetNumJournalQuests()>=MAX_JOURNAL_QUESTS then
        return fallback("Journal full. Free a quest slot.")
    end
    if not usable(w) then return end
    opening=w
    if atRolis() then EndInteraction(GetInteractionType()) end
    local function use(tries)
        if opening~=w then return end
        if not enabled() or not W.sv.open or W.writQuest() then return reset() end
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

local function contractOffer(w)
    local text,response=GetOfferedQuestInfo()
    local name=lower(GetUnitName("interact"))
    if name:find("writ",1,true) and not name:find(W.crafts[w.craft].word,1,true) then return false end
    return lower(text):find("rolis hlaalu",1,true) and lower(response):find("accept the contract",1,true)
end
function W.offered()
    local w=offer
    if not w or w.accepting then return end
    if not W.sv.accept then
        offer=nil
        W.message("Review and accept the writ on screen.")
        return
    end
    if not contractOffer(w) then return fallback("Check the offer and accept it manually.") end
    -- Recheck immediately before accepting in case the player backed out.
    w.accepting=true
    zo_callLater(function()
        if offer~=w then return end
        if not W.sv.accept or not contractOffer(w) or not usable(w) then
            return fallback("Confirm the writ contract on screen.")
        end
        offer=nil
        -- A pre-crafted weapon can skip straight to the delivery step.
        -- Keep the verified seal briefly for the shared weapon quest title.
        if w.craft=="woodworking" or w.craft=="blacksmithing" then
            acceptingWeapon=w
            zo_callLater(function() if acceptingWeapon==w then acceptingWeapon=nil end end,4000)
        end
        AcceptOfferedQuest()
        W.message("Confirm if prompted, then talk to Rolis.")
    end,180)
end

local function turnOption(quest,followup,craft)
    local c=W.crafts[craft]
    local count,single,exact=0,nil,nil
    local title=lower(GetJournalQuestName(quest))
    local job=title=="a masterful weapon" and "weapon" or title=="masterful leatherwear" and "leather" or c.job
    for i=1,GetChatterOptionCount() do
        local text,t=GetChatterOption(i)
        if t==CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS or t==CHATTER_START_COMPLETE_QUEST then
            count=count+1
            local option=lower(text)
            if option:find(c.word,1,true) or option:find(job,1,true) then
                exact=i
            elseif option:find("finish the job",1,true) and followup then
                single=i
            elseif option:find("i've finished the job",1,true) and GetJournalQuestIsComplete(quest) then
                single=i
            end
        end
    end
    -- Never guess between simultaneous equipment hand-ins.
    if c.gear and count>1 then return nil,count end
    return exact or (count==1 and single or nil),count
end
local function examine(first)
    if not enabled() or not atRolis() or opening or offer or paid then return end
    local q,k=W.writQuest()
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
    if not W.sv.deliver or not W.handles(k) or W.titleMatch(GetJournalQuestName(q),q)~=k then return end
    local choice=turnOption(q,stage and stage.quest==q,k)
    if choice then
        local line=GetChatterOption(choice)
        if stage and stage.last==line then return end
        stage={quest=q,last=line}
        SelectChatterOption(choice)
    elseif first then
        W.message("Select the "..W.crafts[k].name.." job at Rolis.")
    end
end
function W.chatter(_,count)
    if not enabled() then return end
    if closeRolis() then return end
    finishing,rewardDialog=nil,nil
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
    if not enabled() or not atRolis() or not q or not IsValidQuestIndex(q) then return end
    local k=W.titleMatch(GetJournalQuestName(q),q)
    if not W.handles(k) then return end
    -- A player can confirm the reward before the automatic 200 ms callback.
    -- Remember the verified dialog without treating it as a payment.
    local dialog={idx=q,id=GetJournalQuestId(q),craft=k}
    rewardDialog=dialog
    if not W.sv.deliver then return end
    epoch=epoch+1
    local ticket=epoch
    zo_callLater(function()
        if epoch~=ticket or paid or rewardDialog~=dialog or not enabled() or not W.sv.deliver or not atRolis()
           or not W.handles(k) or not IsValidQuestIndex(q) or W.titleMatch(GetJournalQuestName(q),q)~=k
           or GetJournalQuestId(q)~=dialog.id or not GetJournalQuestIsComplete(q) then return end
        paid=dialog
        CompleteQuest()
        zo_callLater(function()
            if paid==dialog then fallback("Finish the job on screen, then talk again.") end
        end,4000)
    end,200)
end
function W.questRemoved(_,done,idx,name,zone,poi,id)
    W.changed()
    local k=W.titleMatch(name,nil,id)
    if not k and rewardDialog and rewardDialog.idx==idx and lower(name)=="a masterful weapon" then
        k=rewardDialog.craft
    end
    if finishing or not W.handles(k) then return end
    local automatic=paid~=nil
    local reward=paid or rewardDialog
    local verified=reward and reward.craft==k and reward.idx==idx and (not id or id==0 or reward.id==id)
    reset()
    if not done or not verified or not enabled() then return end
    -- Do not leave the store exposed for the normal next-writ delay.
    if W.sv.finishMap then
        local p=W.refresh()
        if p and not W.nextReady(p) and not W.writQuest() then return finishBatch() end
    end
    if not automatic then return end
    -- CHATTER_END can follow QUEST_REMOVED. Only a new interaction,
    -- cancellation, or new quest should invalidate the next contract.
    local ticket=sequence
    zo_callLater(function()
        if sequence~=ticket or not enabled() then return end
        local p=W.refresh()
        if not p then return end
        if W.writQuest() then return end
        if not W.nextReady(p) then return finishBatch() end
        W.message("Next writ ready. Talk to Rolis.")
        if W.sv.open then
            local _,target,blocked=GetGameCameraInteractableActionInfo()
            if atRolis() or (not IsInteracting() and not blocked and isRolis(target)) then requestNext() end
        end
    end,500)
end
function W.questAdded(_,idx,name)
    local k=W.titleMatch(name,idx)
    if not k and acceptingWeapon and lower(name)=="a masterful weapon" then
        k=acceptingWeapon.craft
        local id=GetJournalQuestId(idx)
        if id and id>0 then W.sv.weaponQuests[id]=k end
    end
    if k then
        reset()
        if W.handles(k) then W.message(W.crafts[k].name.." writ accepted. Talk to Rolis.") end
    end
    W.changed()
end
