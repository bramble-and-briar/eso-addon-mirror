local TN = TamrielNavigator
function TN.Refresh(options)
    options = options or TN.defaults
    TN.lastOptions = options
    local snapshot = TN.Data.Snapshot()
    local settings = {
        unlimited = true,
        weights = TN.defaults.weights,
        includePossible = options.includePossible == true,
        travel = TN.Travel.Estimate,
    }
    local plan = TN.Optimizer.Plan(snapshot, settings)
    TN.latestPlan, TN.latestSnapshot = plan, snapshot
    return plan, snapshot
end

function TN.Navigate(goal)
    if goal and goal.dailySource=="giver" then
        TN.Access.Attach(goal)
        if TN.Access.Blocked(goal) then return false,"accessBlocked" end
    end
    if not goal or goal.kind ~= "daily" or (TN.Data.IsSkipped and TN.Data.IsSkipped(goal)) or (TN.Data.IsCompleted and TN.Data.IsCompleted(goal)) or (TN.GoalSelected and not TN.GoalSelected(goal)) then return false,"navigationUnavailable" end
    local ok,reason = TN.Travel.Navigate(goal)
    if TN.Guide and goal and goal.journalIndex and (ok or reason=="navigationUnavailable") then
        if TN.Guide.Start(goal) then return true end
        return false,"navigationUnavailable"
    end
    return ok,reason
end

function TN.Skip(goal)
    local current=TN.Guide and TN.Guide.Current and TN.Guide.Current()
    goal=goal or current
    if not goal or not TN.Data.MarkSkipped or not TN.Data.MarkSkipped(goal) then return false end
    local matching=current and (goal.id==current.id or (goal.dailySource=="journal" and goal.questId==current.questId))
    if matching then TN.Guide.WaitForNext() end
    local options=TN.lastOptions or {unlimited=true,includePossible=TN.saved and TN.saved.includePossible==true}
    local plan,snapshot=TN.Refresh(options)
    if matching then
        local function eligible(g)
            return g and not TN.Access.Blocked(g) and g.kind=="daily" and (not TN.Data.IsSkipped or not TN.Data.IsSkipped(g))
                and (g.dailySource=="giver" and (g.availability=="confirmed" or options.includePossible==true)
                    or g.dailySource=="journal" and (g.mapId and g.x and g.y or g.transition))
        end
        for _,step in ipairs(plan.steps or {}) do if eligible(step.goal) and TN.Navigate(step.goal) then return true end end
        for _,g in ipairs(snapshot.goals or {}) do if eligible(g) and TN.Navigate(g) then return true end end
    end
    return true
end

-- An accepted selected repeatable takes precedence over a possible pickup.
-- The native assisted quest wins among accepted candidates, not an ordinary story quest.
function TN.PreferredJournal(snapshot,previous,focusedOnly)
    local first
    for _,g in ipairs(snapshot and snapshot.goals or {}) do
        if g.dailySource=="journal" and g.questId~=previous and TN.Travel.IsDaily(g)
            and TN.GoalSelected(g) and not TN.Data.IsSkipped(g) and not TN.Data.IsCompleted(g) then
            first=first or g
            if type(GetTrackedIsAssisted)=="function" then
                local focused=GetTrackedIsAssisted(TRACK_TYPE_QUEST,g.journalIndex)
                if focused==true then return g end
            end
        end
    end
    if not focusedOnly then return first end
end
function TN.Advance(previous)
    local plan,snapshot=TN.Refresh(TN.lastOptions or TN.defaults)
    local function eligible(g)
        if not g or TN.Access.Blocked(g) or g.questId==previous then return false end
        for _,id in ipairs(g.allQuestIds or g.questIds or {}) do if id==previous then return false end end
        if g.dailySource=="journal" then return TN.Travel.IsDaily(g) end
        return g.dailySource=="giver" and (g.availability=="confirmed" or (TN.lastOptions and TN.lastOptions.includePossible))
    end
    local focused=TN.PreferredJournal(snapshot,previous,true)
    if focused and TN.Navigate(focused) then return true end
    for _,step in ipairs(plan.steps or {}) do
        if step.goal.dailySource=="journal" and eligible(step.goal) and TN.Navigate(step.goal) then return true end
    end
    for _,g in ipairs(snapshot.goals or {}) do
        if g.dailySource=="journal" and eligible(g) and TN.Navigate(g) then return true end
    end
    for _,step in ipairs(plan.steps or {}) do if eligible(step.goal) and TN.Navigate(step.goal) then return true end end
    for _,g in ipairs(snapshot.goals or {}) do
        if eligible(g) and TN.Navigate(g) then return true end
    end
    return false
end

function TN.SelectionChanged()
    local current=TN.Guide and TN.Guide.Current and TN.Guide.Current()
    if not current then return end
    local _,snapshot=TN.Refresh(TN.lastOptions or TN.defaults)
    for _,g in ipairs(snapshot.goals or {}) do
        if g.id==current.id or (g.dailySource=="journal" and current.dailySource=="journal" and g.questId==current.questId) then
            -- Refresh selected variants and saved numeric IDs even for same giver.
            if TN.Guide.ApplySelection then TN.Guide.ApplySelection(g) end
            return
        end
    end
    TN.Guide.WaitForNext()
    TN.Advance()
end

-- Coalesce quest updates and asynchronous pin replies. Never open the UI from an event.
local scheduled = false
local function refreshVisible()
    scheduled = false
    if TN.UI.RefreshIfVisible then TN.UI.RefreshIfVisible() end
end
function TN.RequestRefresh()
    if scheduled then return end
    if type(zo_callLater) == "function" then
        scheduled = true
        zo_callLater(refreshVisible, 350)
    else
        refreshVisible()
    end
end

local function loaded(_, addon)
    if addon ~= TN.name then return end
    EVENT_MANAGER:UnregisterForEvent(TN.name, EVENT_ADD_ON_LOADED)
    if ZO_SavedVars and type(ZO_SavedVars.NewCharacterIdSettings) == "function" then
        local saved = ZO_SavedVars:NewCharacterIdSettings( "TamrielNavigatorSaved", 1, nil,
            {unlimited=true,includePossible=false,hideBlocked=false,weights={quest=0,daily=1,skyshard=0,treasure=0,other=0},completedDaily={},excludedRepeatable={},knownRepeatable={}})
        if type(saved)=="table" then
            saved.unlimited=true
            saved.budgetMinutes=nil
            saved.weights={quest=0,daily=1,skyshard=0,treasure=0,other=0}
            if type(saved.completedDaily)~="table" then saved.completedDaily={} end
            TN.saved=saved
        else TN.NoteFailure("route.settings") end
    end
    -- Share only the road geometry between characters on this megaserver.
    -- Never move or reset the existing per-character quest settings.
    if ZO_SavedVars and type(ZO_SavedVars.NewAccountWide)=="function" then
        local world=GetWorldName()
        if type(world)=="string" and world~="" then
            local shared=ZO_SavedVars:NewAccountWide("TamrielNavigatorRoadsSaved",1,world,{})
            if type(shared)=="table" then
                TN.roadSaved=shared
                TN.RoadGraph.ImportLocal()
            else TN.NoteFailure("roads.settings") end
        end
    end
    TN.Ground.StartRecording()
    if not TN.Travel.Init() then zo_callLater(TN.Travel.Init,1000) end
    if TN.Catalog and type(TN.Catalog.Init)=="function" then TN.Catalog.Init() end
    TN.Access.Init()
    TN.UI.Init()
    if TN.UI.RegisterSettings then TN.UI.RegisterSettings() end
    TN.Data.OnChange = TN.RequestRefresh
    local function open() TN.UI.Show() end
    for _, alias in ipairs({"/dtam","/dailytamriel","/tamrielnavigator"}) do
        if not SLASH_COMMANDS[alias] then SLASH_COMMANDS[alias]=open end
    end
    local stop = function() if TN.Guide then TN.Guide.Stop() end end
    if not SLASH_COMMANDS["/tnstop"] then SLASH_COMMANDS["/tnstop"]=stop end
    if not SLASH_COMMANDS["/tn"] then SLASH_COMMANDS["/tn"] = open end
    if not SLASH_COMMANDS["/dtamstop"] then SLASH_COMMANDS["/dtamstop"]=stop end
    if not SLASH_COMMANDS["/dtamdiag"] then
        SLASH_COMMANDS["/dtamdiag"]=function(arg)
            d("Daily Tamriel "..TN.version.." | "..TN.Diagnostics())
            if type(arg)=="string" and arg:match("^%s*roads%s*$") then
                local s=TN.RoadGraph.Stats()
                d("Daily Tamriel roads: "..s.maps.." maps / "..s.totalNodes.." points ("..s.nodes.." current)")
                return
            end
            local requested=type(arg)=="string" and arg:match("^%s*text%s+(%d+)%s*$")
            local current=type(arg)=="string" and arg:match("^%s*text%s*$")
            if not requested and not current then return end
            local function hex(s)
                if type(s)~="string" then return "n/a" end
                local bytes={}
                for i=1,math.min(#s,64) do bytes[#bytes+1]=string.format("%02X",s:byte(i)) end
                return table.concat(bytes," ")
            end
            local function inspect(label,fn,...)
                if type(fn)~="function" then return end
                local raw=fn(...)
                if type(raw)=="string" then
                    local display=TN.DisplayLocation(raw)
                    d(label.." | raw: "..hex(raw))
                    d(label.." | display: "..hex(display).." | "..display)
                end
            end
            if requested then
                local id=tonumber(requested)
                if id and id>0 and id<1000000 then inspect("map "..id,GetMapNameById,id) end
            else
                inspect("map",GetMapName)
                inspect("subzone",GetPlayerActiveSubzoneName)
            end
        end
    end
    SLASH_COMMANDS["/dtamskip"]=function()
        if TN.Skip() then
            TN.RequestRefresh()
            if d then d("Daily Tamriel: "..TN.L("skippedMessage")) end
        end
    end
    SLASH_COMMANDS["/dtamlock"]=function()
        if TN.Guide and TN.Guide.ToggleLock then TN.Guide.ToggleLock() end
    end
    SLASH_COMMANDS["/dtamdone"]=function()
        local snapshot=TN.Data.Snapshot()
        if d then d("Daily Tamriel "..TN.version.." | daily="..tostring(snapshot.completedToday).." | weekly="..tostring(snapshot.completedThisWeek)) end
    end
    SLASH_COMMANDS["/dtamreset"]=function()
        if TN.Data.ClearSkipped then TN.Data.ClearSkipped();TN.RequestRefresh() end
    end
    -- Normally activation starts the guide. Handle a late add-on load too.
    zo_callLater(TN.Guide.Restore,800)
    TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."Suspend",EVENT_PLAYER_DEACTIVATED,
        function(...)
            TN.Ground.StopRecording()
            TN.Guide.OnPlayerDeactivated(...)
        end,"guide.suspend")
    if TN.Data.CacheCompletionJournal then TN.Data.CacheCompletionJournal() end
    if type(EVENT_QUEST_COMPLETE)=="number" then
        EVENT_MANAGER:RegisterForEvent(TN.name.."QuestComplete",EVENT_QUEST_COMPLETE,function(_,name)
            if TN.Data.CompleteByName then TN.Data.CompleteByName(name) end
            TN.RequestRefresh()
        end)
    end
    if type(EVENT_QUEST_REMOVED)=="number" then
        EVENT_MANAGER:RegisterForEvent(TN.name.."Completion",EVENT_QUEST_REMOVED,function(_,completed,slot,name,zone,poi,questId)
            if TN.Data.MarkCompleted then TN.Data.MarkCompleted(completed,slot,questId,name) end
            if TN.Guide then TN.Guide.Completed(completed,slot,questId) end
            TN.RequestRefresh()
        end)
    end
    if type(EVENT_QUEST_ADDED)=="number" then
        EVENT_MANAGER:RegisterForEvent(TN.name.."QuestAdded",EVENT_QUEST_ADDED,function(_,slot)
            if TN.Data.CacheCompletionJournal then TN.Data.CacheCompletionJournal() end
            local id=type(GetJournalQuestId)=="function" and GetJournalQuestId(slot)
            if TN.Catalog and TN.Catalog.QuestAdded then TN.Catalog.QuestAdded(slot,id) end
            if TN.Guide and TN.Guide.QuestAdded then TN.Guide.QuestAdded(slot,id) end
            TN.RequestRefresh()
        end)
    end
    if type(EVENT_TRACKING_UPDATE)=="number" then
        TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."NativeTracking",EVENT_TRACKING_UPDATE,
            TN.Guide.NativeTrackingChanged,"guide.tracking")
    end
    for _, name in ipairs({"EVENT_ZONE_CHANGED","EVENT_PLAYER_ACTIVATED"}) do
        local code=_G[name]
        if type(code)=="number" then
            TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name..name,code,function(event)
                if TN.Data.CacheCompletionJournal then TN.Data.CacheCompletionJournal() end
                if event==EVENT_PLAYER_ACTIVATED then TN.Ground.StartRecording() end
                if event==EVENT_PLAYER_ACTIVATED or TN.Guide.Current() then TN.Guide.OnPlayerActivated() end
                TN.RequestRefresh()
            end,"guide.activate")
        end
    end
    TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."Journal",EVENT_QUEST_LIST_UPDATED,function()
        TN.Data.CacheCompletionJournal()
        TN.Guide.JournalUpdated()
        TN.RequestRefresh()
    end,"guide.journal")
    local eventNames = {
        "EVENT_QUEST_ADVANCED",
        "EVENT_QUEST_CONDITION_COUNTER_CHANGED",
    }
    for _, name in ipairs(eventNames) do
        local code = _G[name]
        if type(code) == "number" then
            EVENT_MANAGER:RegisterForEvent(TN.name .. name, code, TN.RequestRefresh)
        end
    end
end
EVENT_MANAGER:RegisterForEvent(TN.name, EVENT_ADD_ON_LOADED, loaded)
