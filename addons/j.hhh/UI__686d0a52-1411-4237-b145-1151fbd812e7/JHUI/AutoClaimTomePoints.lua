-- Auto-Claim or Hide Tome Challenges 2.0.1 by @code65536, embedded in JH UI.
local NAME = "JHUI_AutoClaimTomePoints"
local SV
local pending = {}
local originalPrompt, originalManager
local function nop() end
local function canClaim()
    return type(IsTimedActivitySystemAvailable)=="function" and type(GetNumTimedActivities)=="function"
        and type(GetTimedActivityCurrencyRewardInfo)=="function" and type(GetTimedActivityNumTimesClaimed)=="function"
        and type(GetTimedActivityTotalNumTimesClaimable)=="function" and type(GetTimedActivityProgress)=="function"
        and type(GetTimedActivityMaxProgress)=="function" and type(ClaimTimedActivityReward)=="function"
        and CURT_TOME_POINTS~=nil
end
local function CheckForAndClaimTomePoints()
    if not SV or SV.hideOnly or not canClaim() or not IsTimedActivitySystemAvailable() then return end
    for i=1,(tonumber(GetNumTimedActivities()) or 0) do
        if GetTimedActivityCurrencyRewardInfo(i)==CURT_TOME_POINTS then
            local claimed=tonumber(GetTimedActivityNumTimesClaimed(i)) or 0
            local total=tonumber(GetTimedActivityTotalNumTimesClaimable(i)) or 0
            local progress=tonumber(GetTimedActivityProgress(i)) or 0
            local goal=tonumber(GetTimedActivityMaxProgress(i)) or 0
            local name=type(GetTimedActivityName)=="function" and GetTimedActivityName(i) or tostring(i)
            local previous=pending[i]
            if previous and (previous.name~=name or claimed<previous.count) then pending[i]=nil; previous=nil end
            if previous and claimed>previous.count then
                pending[i]=nil
                if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage and SI_TIMED_ACTIVITY_CLAIMED_PROGRESS then
                    CHAT_ROUTER:AddSystemMessage(string.format("%s – %s",zo_strformat(SI_TIMED_ACTIVITY_CLAIMED_PROGRESS,claimed,total),name))
                end
            end
            if not pending[i] and total>claimed and goal>0 and progress>=goal then
                pending[i]={count=claimed,name=name}
                ClaimTimedActivityReward(i)
            end
        else pending[i]=nil end
    end
end
local function restorePrompt()
    if originalManager and originalManager.GetFirstClaimableTimedActivityForHUDPrompt==nop then
        originalManager.GetFirstClaimableTimedActivityForHUDPrompt=originalPrompt
    end
    originalPrompt,originalManager=nil,nil
end
local function CheckOperationMode()
    for _,eventName in ipairs({"EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED","EVENT_TIMED_ACTIVITY_SYSTEM_STATUS_UPDATED"}) do
        local event=_G[eventName]
        if event then
            EVENT_MANAGER:UnregisterForEvent(NAME,event)
            if not SV.hideOnly then EVENT_MANAGER:RegisterForEvent(NAME,event,CheckForAndClaimTomePoints) end
        end
    end
    if SV.hideOnly then
        if TIMED_ACTIVITIES_MANAGER and type(TIMED_ACTIVITIES_MANAGER.GetFirstClaimableTimedActivityForHUDPrompt)=="function" and TIMED_ACTIVITIES_MANAGER.GetFirstClaimableTimedActivityForHUDPrompt~=nop then
            restorePrompt()
            originalManager=TIMED_ACTIVITIES_MANAGER
            originalPrompt=originalManager.GetFirstClaimableTimedActivityForHUDPrompt
            originalManager.GetFirstClaimableTimedActivityForHUDPrompt=nop
        end
        if PLAYER_TO_PLAYER and PLAYER_TO_PLAYER.RemoveFromIncomingQueue and ZO_INTERACT_TYPE and ZO_INTERACT_TYPE.TIMED_ACTIVITY_REWARD then
            PLAYER_TO_PLAYER:RemoveFromIncomingQueue(ZO_INTERACT_TYPE.TIMED_ACTIVITY_REWARD)
        end
    else
        restorePrompt()
        CheckForAndClaimTomePoints()
    end
end
MyUIMover.Register(function()
    AutoClaimTomePointsSavedVariables=type(AutoClaimTomePointsSavedVariables)=="table" and AutoClaimTomePointsSavedVariables or {}
    SV=AutoClaimTomePointsSavedVariables
    if SV.hideOnly==nil then SV.hideOnly=false end
    local options={}
    MyUIMover.extraOptions[#MyUIMover.extraOptions+1]={type="submenu",name="Auto-Claim / Hide Tome Points",controls=options}
    options[#options+1]={type="checkbox",name="Hide instead of auto-claim",default=false,
        getFunc=function() return SV.hideOnly==true end,
        setFunc=function(value) SV.hideOnly=value==true; CheckOperationMode() end}
    CheckOperationMode()
    if EVENT_PLAYER_ACTIVATED then EVENT_MANAGER:RegisterForEvent(NAME.."_Activated",EVENT_PLAYER_ACTIVATED,CheckOperationMode) end
end)
