local F, C = FarmForecast, FarmForecast.Core
local namespace = F.name
local R,A=F.Retrieval,F.Activity
local function now() return GetFrameTimeMilliseconds() / 1000 end
local function timestamp() return GetTimeStamp() end
local function zone() return GetUnitZone("player") end
local function say(msg) d("|c94E7BDFarmForecast|r: " .. msg) end

local function updateAccount()
    F.accountName=(GetDisplayName and C.AccountName(GetDisplayName()))
        or (GetUnitDisplayName and C.AccountName(GetUnitDisplayName("player"))) or F.accountName
end
function F.Current() return F.db and F.db.current end
function F.Refresh()
    if F.UI and F.UI.root and not F.UI.root:IsHidden() then F.UI.Refresh() end
end
local function archive(s,ending,quiet)
    if not s then return end
    C.Finish(s,F.db.history,now(),ending or timestamp())
    F.db.current=nil
    F.resumeAfterActivation=false
    F.UI.historyIndex,F.UI.page=1,1
    if not quiet then say("Session Saved. "..s.units.." Items Collected.") end
end
function F.Finish()
    local s=F.Current()
    if not s then return end
    archive(s); F.db.manualStopped=true; F.Refresh()
end
function F.Tick()
    if C.Tick(F.Current(),now(),timestamp()) then F.Finish() end
end
function F.NewSession()
    if F.Current() then return false end
    local s=C.EnableTimeline(C.NewSession(timestamp(),zone(),GetUnitName("player"),0,nil,"farming",F.db.trackGroup))
    s.account=F.accountName
    F.db.current=s; F.db.manualStopped=false
    F.NoteGroup(s); C.Resume(s,now(),timestamp())
    F.UI.historyIndex,F.UI.page=0,1
    F.Refresh(); return true
end
function F.TogglePause()
    local s=F.Current()
    if not s then F.NewSession(); return end
    if s.state=="running" then
        C.Pause(s,now(),timestamp()); s.resumeOnActivation=false
        say("Session Paused.")
    elseif s.state=="paused" then
        C.Resume(s,now(),timestamp())
        say("Session Resumed.")
    end
    F.resumeAfterActivation=false; F.UI.historyIndex=0; F.Refresh()
end
-- Loot receipt is independent of inventory slot movement; do not count bank/bag deltas.
function F.OnLoot(_, receivedBy, itemName, quantity, soundCategory, lootType, isSelf, isPickpocket, questItemIcon, itemId, isStolen)
    if lootType ~= LOOT_TYPE_ITEM then return end
    local originalName=itemName
    if (not tonumber(itemId) or tonumber(itemId)<=0) and type(itemName)=="string" then itemId=tonumber(itemName:match("|H%d*:item:(%d+):")) end
    local activity
    if type(itemName)=="string" and itemName:find("|H",1,true) and GetItemLinkName then
        local ok,name=pcall(GetItemLinkName,itemName)
        if ok and type(name)=="string" and name~="" then itemName=name:gsub("%^%a+$","") end
    end
    if isSelf then
        -- Some clients report a plain name. Prefer an observed real link;
        -- do not fabricate a TTC variant from just an item ID.
        if type(originalName)~="string" or not originalName:find("|H",1,true) then
            local meta=F.Value.Resolve(tonumber(itemId)); if meta.link then originalName=meta.link end
        end
        activity=A.LocalSource(isPickpocket,isStolen,tonumber(itemId),originalName,itemName)
    end
    local s=F.Current()
    if not s or s.state~="running" then return end
    F.Tick()
    if F.Current()~=s or s.state~="running" then return end
    local recorded
    if isSelf then
        -- Everything is a display filter, not a loot receipt filter. Preserve
        -- non-fishing items without mislabeling them as nodes or fishing.
        recorded=C.Record(s,itemId,itemName,quantity,zone(),originalName,{activity=activity or "nonfishing",stamp=timestamp(),group=true})
        if not activity and recorded then s.unclassified=(s.unclassified or 0)+(tonumber(quantity) or 0) end
    elseif F.db.trackGroup and s.trackGroup then
        local key,name=C.ResolveGroupMember(receivedBy,F.GroupRoster())
        if key then recorded=C.RecordNative(s,key,name,itemId,itemName,quantity,zone(),originalName,timestamp()) end
    end
    if recorded then F.Value.Observe(itemId,originalName); F.Refresh() end
end
-- Group roster is queried only through ESO's ordinary group APIs.
function F.GroupRoster()
    local roster={}
    if not GetGroupSize or not GetGroupUnitTagByIndex or not GetUnitDisplayName then return roster end
    local own=F.accountName or GetUnitDisplayName("player")
    local ownName=GetUnitName("player")
    for i=1,GetGroupSize() do
        local tag=GetGroupUnitTagByIndex(i)
        if tag and tag~="" then
            local acct,char=GetUnitDisplayName(tag),GetUnitName(tag)
            local selfMatch=(AreUnitsEqual and AreUnitsEqual(tag,"player")) or (acct and acct~="" and acct==own) or ((not acct or acct=="") and char and char~="" and char==ownName)
            roster[#roster+1]={account=C.AccountName(acct) or "",character=char or "",isSelf=selfMatch==true,tag=tag}
        end
    end
    return roster
end
function F.NoteGroup(s)
    if not s or not F.db.trackGroup or not s.trackGroup or s.state=="finished" then return end
    for _,row in ipairs(F.GroupRoster()) do
        local key=C.GroupIdentity(row)
        if key then C.NoteMember(s,key,C.MemberDisplayName(s,key,C.AccountName(row.account) or row.character)) end
    end
end
local function deactivate()
    A.Clear()
    R.OnDeactivate(); F.UI.UpdateBankLauncher()
    local s=F.Current()
    if not s then return end
    s.lastExitWall=timestamp()
    if s.state=="running" then
        C.Pause(s,now(),timestamp()); s.resumeOnActivation=true
    end
end
local function activate(_,initial)
    R.OnActivate()
    updateAccount()
    A.Clear()
    local s=F.Current()
    if not F.activated then
        F.activated=true
        -- ESO initial activation is true on fresh login and false on reloadui.
        -- Only the first activation of this UI instance can start a new login.
        if initial~=false or (s and not s.timeline) then
            if s then archive(s,s.lastExitWall or s.lastWall or s.ended or s.started+math.floor(s.elapsed),true) end
            F.db.manualStopped=false; F.UI.historyIndex=0; F.NewSession()
        elseif not s and not F.db.manualStopped then F.NewSession()
        elseif s and s.resumeOnActivation then
            C.Resume(s,now(),timestamp()); s.resumeOnActivation=false
        end
    elseif s and s.resumeOnActivation then
        C.Resume(s,now(),timestamp()); s.resumeOnActivation=false
    end
    if F.Current() then F.Current().lastExitWall=nil; F.Current().account=F.accountName or F.Current().account end
    F.NoteGroup(F.Current()); F.Refresh()
end
function F.SetGoal(id, value)
    local n = C.ValidInteger(value, 2147483647)
    if not n then say("Enter A Whole Number From 0 To 2,147,483,647."); return false end
    local key=C.TargetKey(id)
    if not key then return false end
    F.db.goals[key] = n
    F.Refresh()
    return true
end
function F.ToggleDashboard()
    if not F.UI or not F.UI.root then return end
    F.UI.CloseDropdown()
    if F.UI.bankOverlay then F.UI.CloseBankOverlay(); F.UI.UpdateBankLauncher(); return end
    if R.BankAvailable() then F.UI.OpenBankOverlay(); F.UI.UpdateBankLauncher(); return end
    if SCENE_MANAGER:IsShowing(F.UI.sceneName) then SCENE_MANAGER:Hide(F.UI.sceneName)
    else F.UI.Refresh(); SCENE_MANAGER:Show(F.UI.sceneName) end
end
ZO_CreateStringId("SI_BINDING_NAME_FARMFORECAST_TOGGLE", "Open / Close Farming Dashboard")
local function init(_, addon)
    if addon ~= namespace then return end
    EVENT_MANAGER:UnregisterForEvent(namespace, EVENT_ADD_ON_LOADED)
    updateAccount()
    F.db = ZO_SavedVars:NewCharacterIdSettings("FarmForecastSaved", 1, nil, {
        history={},goals={},targets={},trackGroup=true,itemMeta={},retrieval={},windowMinutes=0,manualStopped=false,resourcesOnly=false,
        groupFarmRank="gold",groupFishRank="gold",

    })
    local function slots(old,isGoal)
        if type(old)=="table" and #old>=1 then
            local result={}
            for i=1,math.min(4,#old) do
                local v=old[i]; if type(v)~="table" then v={} end
                result[i]={id=C.ValidInteger(v.id or 0,2147483647) or 0,goal=C.ValidInteger(v.goal,2147483647) or 25,name=type(v.name)=="string" and v.name or nil}
            end
            return result
        end
        local result={}
        for i=1,2 do local t=F.db.targets[i]; local id=t and t.id or 0
            result[i]={id=id,goal=isGoal and F.db.goals[id] or 25}; result[i].goal=result[i].goal or 25 end
        return result
    end
    F.db.statSlots=slots(F.db.statSlots,false); F.db.goalSlots=slots(F.db.goalSlots,true)
    if F.db.windowMinutes~=0 and F.db.windowMinutes~=30 and (F.db.windowMinutes<60 or F.db.windowMinutes>1440 or F.db.windowMinutes%60~=0) then F.db.windowMinutes=0 end
    F.db.trackGroup=true
    F.db.syncGroup=nil -- Retire the setting from earlier alpha builds.
    F.db.groupFarmRank=C.FarmRankPreference(F.db.groupFarmRank,F.db.resourcesOnly)
    if F.db.groupFishRank~="count" and F.db.groupFishRank~="fishgold" then F.db.groupFishRank="gold" end
    local old=F.Current()
    if old and old.timeline then old.trackGroup=true end
    if old and old.state=="running" then old.resumeOnActivation=true end
    C.Recover(old)
    R.Recover()
    F.Catalog.Init()
    F.UI.Build()
    if F.Menu then F.Menu.Register() end
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_LOOT_RECEIVED, F.OnLoot)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_DEACTIVATED, deactivate)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_PLAYER_ACTIVATED, activate)
    if EVENT_CLIENT_INTERACT_RESULT then EVENT_MANAGER:RegisterForEvent(namespace,EVENT_CLIENT_INTERACT_RESULT,A.Sample) end
    if EVENT_LOOT_UPDATED then EVENT_MANAGER:RegisterForEvent(namespace,EVENT_LOOT_UPDATED,A.LootWindow) end
    if EVENT_LOOT_CLOSED then EVENT_MANAGER:RegisterForEvent(namespace,EVENT_LOOT_CLOSED,A.Closed) end
    EVENT_MANAGER:RegisterForUpdate(namespace.."Activity",100,A.Sample)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_OPEN_BANK, function(...) R.OnBankOpen(...); F.UI.UpdateBankLauncher() end)
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_CLOSE_BANK, function() R.OnBankClose(); F.UI.UpdateBankLauncher() end)
    local function groupChanged() F.NoteGroup(F.Current()); F.Refresh() end
    for _,event in ipairs({EVENT_GROUP_MEMBER_JOINED or false,EVENT_GROUP_MEMBER_LEFT or false,EVENT_GROUP_UPDATE or false}) do
        if event then EVENT_MANAGER:RegisterForEvent(namespace,event,groupChanged) end
    end
    EVENT_MANAGER:RegisterForUpdate(namespace.."Catalog",100,function()
        if F.UI.root and not F.UI.root:IsHidden() and F.UI.view=="retrieval" then if F.Catalog.Scan() and math.floor((F.Catalog.cursor-1)/F.Catalog.BATCH)%10==0 and F.UI.RefreshCatalogSuggestions then F.UI.RefreshCatalogSuggestions() end end
    end)
    EVENT_MANAGER:RegisterForUpdate(namespace, 1000, function() F.Tick(); F.NoteGroup(F.Current()); R.Poll(); F.UI.UpdateBankLauncher(); F.Refresh() end)
    SLASH_COMMANDS["/farmforecast"] = F.ToggleDashboard
    SLASH_COMMANDS["/ff"] = F.ToggleDashboard
    SLASH_COMMANDS["/ffpost"] = function()
        if F.UI and F.UI.root then F.UI.PostLeaderboard(true) end
    end
    SLASH_COMMANDS["/ffretrieve"] = function()
        if R.BankAvailable() then F.UI.OpenBankOverlay(); F.UI.UpdateBankLauncher()
        else F.UI.ShowView("retrieval"); if not SCENE_MANAGER:IsShowing(F.UI.sceneName) then SCENE_MANAGER:Show(F.UI.sceneName) end end
    end
end
EVENT_MANAGER:RegisterForEvent(namespace, EVENT_ADD_ON_LOADED, init)
