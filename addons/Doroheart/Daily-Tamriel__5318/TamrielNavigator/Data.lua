-- Daily Tamriel, derived from the verified 0.2.2-alpha project source.
local TN = TamrielNavigator
local math, table, string = math, table, string
local Data = {}
TN.Data = Data

-- Keep all return values, including holes and explicit false flags.
local function read(fn, ...)
    if type(fn) == "function" then return fn(...) end
    return nil
end

local function positive(n)
    if type(n) == "number" and n > 0 and n < math.huge and n == math.floor(n) then return n end
end

local function point(x, y)
    return type(x) == "number" and x > 0 and x < 1
       and type(y) == "number" and y > 0 and y < 1
end

local function nonempty(s)
    return type(s) == "string" and s ~= "" and s
end

-- Journal location is a zone-level hint, never a substitute for a pin.
local function journalZone(slot)
    local name, _, index = read(GetJournalQuestLocationInfo, slot)
    local id = positive(index) and positive(read(GetZoneId, index))
    if id then
        local reverse = positive(read(GetZoneIndex, id))
        if reverse and reverse ~= index then return nil, nil end
        name = nonempty(read(GetZoneNameById, id)) or name
    end
    if nonempty(name) and name:find("%S") then return id, name end
    return id, nil
end

local function origin()
    local o = {}
    local index = positive(read(GetUnitZoneIndex, "player"))
    if index then o.zoneId = positive(read(GetZoneId, index)) end
    if read(DoesCurrentMapMatchMapForPlayerLocation) ~= true then return o end
    local x, y, _, shown, symbolic = read(GetMapPlayerPosition, "player")
    if shown == true and symbolic == false and point(x, y) then
        o.mapId = positive(read(GetCurrentMapId))
        if o.mapId then
            local floor, count = read(GetMapFloorInfo)
            if positive(count) and positive(floor) and floor <= count then
                o.floor = floor
            elseif positive(count) and count > 1 then
                o.mapId = nil
                return o
            end
            o.x, o.y = x, y
        end
    end
    return o
end

-- Cache only requests issued here. Never touch the map, tracking or waypoints.
local requests, pending = {}, {}
local listening, scheduled, context
local observed, canObserve, loading = {}, false, false
local compassCache,recentPins={},{}
local MAX_OBSERVATION_MS = 600000
local objective
local function reset()
    requests, pending, scheduled, context = {}, {}, nil, nil
end

local function forget(slot)
    local r = requests[slot]
    if r and r.task and pending[r.task] == r then pending[r.task] = nil end
    requests[slot] = nil
end

local function invalidate(slot)
    if positive(slot) then
        forget(slot)
        observed[slot] = nil
        compassCache[slot],recentPins[slot]=nil,nil
    else
        reset()
        observed = {}
        compassCache,recentPins={},{}
    end
end

local function lifecycle(event, first, second)
    if event == EVENT_ZONE_CHANGED then
        reset()
    elseif event == EVENT_PLAYER_DEACTIVATED then
        reset()
        loading = true
    elseif event == EVENT_PLAYER_ACTIVATED then
        reset()
        if first ~= false then observed = {} end
        loading = false
    elseif event == EVENT_LOGOUT_DEFERRED then
        invalidate()
    elseif event == EVENT_QUEST_REMOVED then
        invalidate(second)
    else
        invalidate(first)
    end
end

local function watchLifecycle()
    canObserve = true
    for _, key in ipairs({
        "EVENT_ZONE_CHANGED", "EVENT_PLAYER_DEACTIVATED", "EVENT_PLAYER_ACTIVATED",
        "EVENT_LOGOUT_DEFERRED", "EVENT_QUEST_REMOVED", "EVENT_QUEST_ADDED",
        "EVENT_QUEST_ADVANCED", "EVENT_QUEST_CONDITION_COUNTER_CHANGED",
        "EVENT_QUEST_CONDITION_OVERRIDE_TEXT_CHANGED",
    }) do
        local code = _G[key]
        if not code or read(EVENT_MANAGER.RegisterForEvent, EVENT_MANAGER,
                            "DailyTamrielData", code, lifecycle) ~= true then
            canObserve = false
        end
    end
end

local function changed()
    if scheduled or not Data.OnChange or type(zo_callLater) ~= "function" then return end
    local token = {}
    scheduled = token
    zo_callLater(function()
        if scheduled == token then
            scheduled = nil
            read(Data.OnChange)
        end
    end, 200)
end

local function remember(r, now)
    local slot = r.slot
    observed[slot] = nil
    if not canObserve or loading or r.zone ~= r.journalZone or not r.state
       or type(zo_callLater) ~= "function" then return end
    local mapZone = positive(read(GetCurrentMapZoneIndex))
    if not mapZone or read(GetZoneId, mapZone) ~= r.zone then return end
    local token = {}
    observed[slot] = { quest = r.quest, step = r.step, condition = r.condition,
        signature = r.signature, state = r.state, zone = r.zone, map = r.map,
        floor = r.floor, x = r.x, y = r.y, time = now, token = token }
    -- The timer retains only the slot and token, never the objective or coordinates.
    zo_callLater(function()
        local previous = observed[slot]
        if previous and previous.token == token then
            observed[slot] = nil
            if not loading then changed() end
        end
    end, MAX_OBSERVATION_MS + 1)
end

local function previousPoint(o, slot, quest, step, condition, signature, state, zone)
    local p = observed[slot]
    if not p then return end
    local now = read(GetGameTimeMilliseconds)
    if not (type(now) == "number" and now >= p.time and now - p.time <= MAX_OBSERVATION_MS)
       or p.quest ~= quest or p.zone ~= zone or p.step ~= step or p.condition ~= condition
       or p.signature ~= signature or p.state ~= state then
        observed[slot] = nil
        return
    end
    if not loading and o.mapId and o.zoneId and o.zoneId ~= zone and o.mapId ~= p.map then
        return p
    end
end

local function conditionPin(pin)
    if not positive(pin) then return false end
    for _, tracking in ipairs({ "", "ASSISTED_", "TRACKED_" }) do
        for _, category in ipairs({ "", "REPEATABLE_", "ZONE_STORY_" }) do
            local key = "MAP_PIN_TYPE_" .. tracking .. "QUEST_" .. category
            if pin == _G[key .. "CONDITION"] or pin == _G[key .. "OPTIONAL_CONDITION"] then
                return true
            end
        end
    end
    return false
end

local function periodOf(slot,id)
    local repeatType = slot and read(GetJournalQuestRepeatType,slot)
    if repeatType==nil then repeatType=read(GetQuestRepeatableType,id) end
    if TN.RepeatPeriod then return TN.RepeatPeriod(id,repeatType) end
    if QUEST_REPEAT_WEEKLY~=nil and repeatType==QUEST_REPEAT_WEEKLY then return "weekly" end
    if QUEST_REPEAT_DAILY~=nil and repeatType==QUEST_REPEAT_DAILY then return "daily" end
end
local function isDaily(slot,id) return periodOf(slot,id)~=nil end

local function receive(event, task, pin, x, y, radius, inside, breadcrumb, npc, waypoint, symbolic)
    if event ~= EVENT_QUEST_POSITION_REQUEST_COMPLETE or not positive(task) then return end
    local r = pending[task]
    if not r then return end
    pending[task] = nil
    local now = read(GetGameTimeMilliseconds)
    if type(now) ~= "number" or now ~= now or now < r.time or now - r.time > 5000 then return end
    radius=radius==nil and 0 or radius
    if not (conditionPin(pin) or (breadcrumb==true and positive(pin))) or type(radius)~="number"
       or not (radius>=0 and radius<math.huge) or type(inside)~="boolean" or type(breadcrumb)~="boolean"
       or (npc~=nil and not (npc==0 or positive(npc))) or (waypoint~=nil and not (waypoint==0 or positive(waypoint)))
       or (symbolic~=nil and symbolic~=QUEST_PIN_STATE_NONE) or not point(x,y) then return end
    local o = origin()
    if o.mapId ~= r.map or o.zoneId ~= r.zone or o.floor ~= r.floor
       or not read(IsValidQuestIndex, r.slot) or read(GetJournalQuestId, r.slot) ~= r.quest or not isDaily(r.slot, r.quest) then return end
    local _, _, text, _, override, complete = read(GetJournalQuestInfo, r.slot)
    local zone, name = journalZone(r.slot)
    if zone ~= r.journalZone or name ~= r.journalName then return end
    if inside==false and (zone~=o.zoneId or breadcrumb==true) then return end
    if complete ~= false or read(IsJournalQuestStepEnding, r.slot, r.step) then return end
    local signature,_,_,state,candidates=objective(r.slot,nonempty(override) or nonempty(text) or "")
    if state~=r.state or signature~=r.signature then return end
    local found=false
    for _,candidate in ipairs(candidates or {}) do
        if candidate.step==r.step and candidate.condition==r.condition then found=true;break end
    end
    if not found then return end
    r.x, r.y, r.radius = x, y, radius
    r.approximate=inside==false
    r.transition = breadcrumb or (tonumber(npc) or 0)>0 or (tonumber(waypoint) or 0)>0
    if not r.transition and not r.approximate and radius==0 then remember(r,now) end
    changed()
end

local function locate(o, slot, quest, step, condition, signature, state, zoneHint, zoneName, candidates)
    if loading or not o.mapId or not o.zoneId or not EVENT_MANAGER or not EVENT_QUEST_POSITION_REQUEST_COMPLETE
       or not RequestJournalQuestConditionAssistance then return end
    local now = read(GetGameTimeMilliseconds)
    if type(now) ~= "number" or not (now >= 0 and now < math.huge) then return end
    if not listening then
        listening = read(EVENT_MANAGER.RegisterForEvent, EVENT_MANAGER, "DailyTamrielData",
                         EVENT_QUEST_POSITION_REQUEST_COMPLETE, receive)
        if listening ~= true then listening = nil return end
        watchLifecycle()
    end
    local floor = o.floor
    local r = requests[slot]
    local same=r and r.journalZone==zoneHint and r.journalName==zoneName and r.quest==quest
       and r.signature==signature and r.state==state and r.map==o.mapId and r.zone==o.zoneId and r.floor==floor
       and now>=r.time
    if same and r.x and now-r.time<15000 then return r.x,r.y,r.radius,r.transition,r.approximate end
    -- Missing replies are retried promptly; try the remaining valid objectives
    -- before giving up, while the exact journal identity/signature stays unchanged.
    if same and now-r.time<1800 then return end
    local index=same and (r.index or 1)%math.max(1,#(candidates or {}))+1 or 1
    if candidates and candidates[index] then step,condition=candidates[index].step,candidates[index].condition end
    forget(slot)
    if o.zoneId==zoneHint then observed[slot]=nil end
    local task=read(RequestJournalQuestConditionAssistance,slot,step,condition)
    r={task=task,journalZone=zoneHint,journalName=zoneName,slot=slot,quest=quest,step=step,condition=condition,index=index,
       map=o.mapId,zone=o.zoneId,floor=floor,signature=signature,state=state,time=now}
    requests[slot]=r
    if positive(task) and not pending[task] then pending[task]=r end
end

objective = function(slot, fallback)
    local lines, firstStep, firstCondition = {}
    local candidates={}
    local fields, valid = { #fallback .. ":" .. fallback }, true
    for step = 1, read(GetJournalQuestNumSteps, slot) or 0 do
        local stepText, visibility,_,_,numConditions = read(GetJournalQuestStepInfo, slot, step)
        if GetJournalQuestStepInfo and type(stepText) ~= "string" then valid = false end
        fields[#fields + 1] = step .. ":" .. tostring(visibility) .. ":" .. tostring(stepText)
        if not visibility or visibility ~= QUEST_STEP_VISIBILITY_HIDDEN then
            for c = 1, read(GetJournalQuestNumConditions, slot, step) or numConditions or 0 do
                local text, current, total, fail, done, _, visible =
                    read(GetJournalQuestConditionInfo, slot, step, c, false)
                if type(current) ~= "number" or type(total) ~= "number" or type(text) ~= "string"
                   or type(fail) ~= "boolean" or type(done) ~= "boolean" or type(visible) ~= "boolean" then
                    valid = false
                else
                    fields[#fields + 1] = table.concat({ c, current, total, tostring(fail), tostring(done),
                        tostring(visible), #text, text }, ":")
                end
                if visible~=false and fail==false and done==false and nonempty(text) then
                    candidates[#candidates+1]={step=step,condition=c,text=text}
                    if not firstStep and read(DoesJournalQuestConditionHavePosition,slot,step,c)~=false then
                        firstStep,firstCondition=step,c
                    end
                    if positive(total) and total > 1 and type(current) == "number" then
                        local progress = current .. "/" .. total
                        if not text:find(progress, 1, true) then text = text .. " (" .. progress .. ")" end
                    end
                    lines[#lines + 1] = text
                end
            end
        end
    end
    if not firstStep and candidates[1] then firstStep,firstCondition=candidates[1].step,candidates[1].condition end
    return #lines>0 and table.concat(lines," · ") or fallback,firstStep,firstCondition,
           valid and table.concat(fields,"\n") or nil,candidates
end

-- Read the game's own already-resolved pins (avoids duplicate request cancellation).
-- A breadcrumb is an intermediate entrance, never a completed quest destination.
local cacheWatching
local function nativeLocation(o, slot, ending, zoneHint)
    local cache = WORLD_MAP_QUEST_BREADCRUMBS
    if not o.mapId or not o.zoneId or not cache or type(cache.GetSteps) ~= "function" then return end
    if not cacheWatching and type(cache.RegisterCallback) == "function" then
        cacheWatching = true
        read(cache.RegisterCallback, cache, "QuestAvailable", changed)
        read(cache.RegisterCallback, cache, "QuestRemoved", changed)
    end
    if loading then return end
    local steps=read(cache.GetSteps,cache,slot)
    if type(steps)~="table" then return end
    local best,rank,distance
    local approximate,approxDistance
    local stepCount=read(GetJournalQuestNumSteps,slot) or 0
    for step,conditions in pairs(steps) do
        if type(conditions)=="table" and positive(step) and (ending or step<=stepCount) then
            local count=not ending and read(GetJournalQuestNumConditions,slot,step) or 0
            for cond,pin in pairs(conditions) do
                if type(pin)=="table" and positive(cond) and (ending or cond<=count) then
                    local ct,fail,done,visible
                    if not ending then
                        local text,_,_,failed,completed,_,shown=read(GetJournalQuestConditionInfo,slot,step,cond,false)
                        ct,fail,done,visible=text,failed,completed,shown
                    end
                    local visibility,stepType
                    if step<=stepCount then
                        local _,vis,kind=read(GetJournalQuestStepInfo,slot,step)
                        visibility,stepType=vis,kind
                    end
                    local eligible=ending and ((step==(QUEST_MAIN_STEP_INDEX or 1) and cond==1)
                        or (QUEST_STEP_TYPE_END~=nil and stepType==QUEST_STEP_TYPE_END))
                        or (not ending and visible==true and fail==false and done==false and nonempty(ct)
                            and (visibility==nil or visibility~=QUEST_STEP_VISIBILITY_HIDDEN))
                    local radius=pin.areaRadius==nil and 0 or tonumber(pin.areaRadius)
                    if pin.insideCurrentMapWorld==true and point(pin.xLoc,pin.yLoc)
                        and (pin.symbolicState==nil or pin.symbolicState==QUEST_PIN_STATE_NONE)
                        and radius and radius>=0 and radius<math.huge then
                        local transition=pin.isBreadcrumb==true or (tonumber(pin.teleportNPCId) or 0)>0 or (tonumber(pin.waypointId) or 0)>0
                        local candidate={x=pin.xLoc,y=pin.yLoc,radius=radius,transition=transition,step=step,condition=cond}
                        if eligible then
                            local r=transition and 3 or radius>0 and 2 or 1
                            local d=(pin.xLoc-o.x)^2+(pin.yLoc-o.y)^2
                            if not best or r<rank or (r==rank and d<distance) then best,rank,distance=candidate,r,d end
                        end
                    elseif eligible and pin.insideCurrentMapWorld==false and zoneHint==o.zoneId and not pin.isBreadcrumb
                        and point(pin.xLoc,pin.yLoc) and (pin.symbolicState==nil or pin.symbolicState==QUEST_PIN_STATE_NONE) then
                        local d=(pin.xLoc-o.x)^2+(pin.yLoc-o.y)^2
                        if not approximate or d<approxDistance then
                            approximate={x=pin.xLoc,y=pin.yLoc,radius=0,transition=false,step=step,condition=cond,approximate=true}
                            approxDistance=d
                        end
                    end
                end
            end
        end
    end
    return best or approximate
end

-- Companion to native pins: the centered compass marker provides an
-- observed bearing and distance. It is an estimate, never a world-space NPC.
local function normText(v)
    if type(v)~="string" then return "" end
    v=TN.DisplayName and TN.DisplayName(v) or v
    v=v:gsub("|c%x%x%x%x%x%x",""):gsub("|r",""):gsub("^[ \t\r\n\v\f]+",""):gsub("[ \t\r\n\v\f]+$","")
    return read(zo_strlower,v) or v:lower()
end
local levelSuffix={
    ["above"]="above",["below"]="below",["выше"]="above",["ниже"]="below",
    ["oben"]="above",["unten"]="below",["au-dessus"]="above",["en dessous"]="below",
    ["arriba"]="above",["abajo"]="below",["上"]="above",["下"]="below",
    ["上方"]="above",["下方"]="below"}
local function compassLocation(o,slot,id,signature,state,candidates)
    if not o.mapId or not o.zoneId or not o.x or not state
        or read(GetTrackedIsAssisted,TRACK_TYPE_QUEST,slot)~=true then return end
    local now=read(GetGameTimeMilliseconds)
    if type(now)~="number" then return end
    local cached=compassCache[slot]
    if cached and (cached.quest~=id or cached.signature~=signature or cached.state~=state
        or cached.map~=o.mapId or cached.zone~=o.zoneId or cached.floor~=o.floor
        or now<cached.time or now-cached.time>60000) then cached=nil;compassCache[slot]=nil end
    local container=COMPASS and COMPASS.container
    local count=container and read(container.GetNumCenterOveredPins,container)
    if type(count)=="number" and count>0 and TN.Travel and TN.Travel.MetricDistance then
        local heading=read(GetPlayerCameraHeading)
        if type(heading)=="number" then
            local dx,dy=-math.sin(heading),-math.cos(heading)
            local length=.002
            local x2,y2=o.x+dx*length,o.y+dy*length
            if point(x2,y2) then
                local scale=read(TN.Travel.MetricDistance,{mapId=o.mapId,zoneId=o.zoneId,floor=o.floor,x=o.x,y=o.y},
                    {mapId=o.mapId,zoneId=o.zoneId,floor=o.floor,x=x2,y=y2})
                if type(scale)=="number" and scale>0 then
                    for i=1,math.min(count,20) do
                        local desc=normText(read(container.GetCenterOveredPinDescription,container,i))
                        local dist=read(container.GetCenterOveredPinDistance,container,i)
                        local suffix=desc:match("%s*%(([^()]*)%)%s*$")
                        local level=suffix and levelSuffix[suffix]
                        if level then desc=desc:gsub("%s*%([^()]*%)%s*$","") end
                        desc=desc:gsub("%s*%(%d+/%d+%)%s*$",""):gsub("%s+%d+/%d+%s*$","")
                        if type(dist)=="number" and dist>300 and dist<2000000 then
                            for _,c in ipairs(candidates or {}) do
                                local wanted=normText(c.text)
                                if wanted~="" and desc==wanted then
                                    local range=(dist/100)*length/scale
                                    local x,y=o.x+dx*range,o.y+dy*range
                                    if point(x,y) then
                                        cached={quest=id,signature=signature,state=state,map=o.mapId,zone=o.zoneId,floor=o.floor,
                                            time=now,x=x,y=y,level=level,step=c.step,condition=c.condition}
                                        compassCache[slot]=cached
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return cached
end
local function rememberNative(o,slot,id,signature,state,p)
    local now=read(GetGameTimeMilliseconds)
    if type(now)~="number" or not state or not p or p.transition or p.approximate or not point(p.x,p.y) then return end
    local _,floorCount=read(GetMapFloorInfo)
    recentPins[slot]={quest=id,signature=signature,state=state,map=o.mapId,zone=o.zoneId,floor=o.floor,floorCount=floorCount,x=p.x,y=p.y,radius=p.radius or 0,time=now}
end
local function recentLocation(o,slot,id,signature,state)
    local p=recentPins[slot];local now=read(GetGameTimeMilliseconds)
    if not p or not state or type(now)~="number" or now<p.time or now-p.time>600000
        or p.quest~=id or p.signature~=signature or p.state~=state or p.zone~=o.zoneId then return end
    if p.map==o.mapId and p.floor==o.floor then return p.x,p.y,nil,p.radius end
    -- Different city map, same zone: compare coordinates only using genuine
    -- contained child rects under that zone's canonical map.
    local parent=read(GetMapIdByZoneId,o.zoneId)
    local _,floorCount=read(GetMapFloorInfo)
    if not positive(parent) or not o.mapId or type(floorCount)~="number" or floorCount>1
        or type(p.floorCount)~="number" or p.floorCount>1 then return end
    local bx,by,bw,bh=read(GetUniversallyNormalizedMapInfo,parent)
    if not (type(bx)=="number" and type(by)=="number" and type(bw)=="number" and type(bh)=="number" and bw>0 and bh>0) then return end
    local function onParent(map,x,y)
        local ax,ay,aw,ah=read(GetUniversallyNormalizedMapInfo,map)
        if not (type(ax)=="number" and type(ay)=="number" and type(aw)=="number" and type(ah)=="number"
            and aw>0 and ah>0 and aw<=bw and ah<=bh and ax>=bx-1e-6 and ay>=by-1e-6
            and ax+aw<=bx+bw+1e-6 and ay+ah<=by+bh+1e-6) then return end
        local u,v=(ax+x*aw-bx)/bw,(ay+y*ah-by)/bh
        if point(u,v) then return u,v end
    end
    local px,py=onParent(o.mapId,o.x,o.y)
    local tx,ty=onParent(p.map,p.x,p.y)
    if px and tx then return nil,nil,{px=px,py=py,x=tx,y=ty,map=o.mapId} end
end

-- NewCharacterIdSettings scopes TN.saved to one character. Keep session-only
-- fallbacks separate if SavedVariables are unavailable. Day keys use UTC.
local sessions = {}
-- ESO's sandboxed Lua string.match does not support the frontier pattern
-- used by desktop Lua. Use explicit native megaserver names instead.
local function serverOf(world)
    if type(world)~="string" then return end
    if world=="EU" or world:sub(1,3)=="EU " then return "EU" end
    if world=="NA" or world:sub(1,3)=="NA " then return "NA" end
end
local function dailyLedger()
    local now, world = tonumber(read(GetTimeStamp)), read(GetWorldName)
    if now and now>0 and now<math.huge then now=math.floor(now) else now=nil end
    if not now or not nonempty(world) then return end
    local server=serverOf(world)
    local offset = server=="EU" and 10800 or server=="NA" and 36000
    if not offset then return end
    local day = math.floor((now - offset) / 86400)
    local character = nonempty(read(GetCurrentCharacterId))
    local ledger
    if type(TN.saved) == "table" then
        if type(TN.saved.completedDaily) ~= "table" then TN.saved.completedDaily = {} end
        ledger = TN.saved.completedDaily
    else
        local key = character or "session"
        sessions[key] = sessions[key] or {}
        ledger = sessions[key]
    end
    if ledger.world ~= world or ledger.day ~= day or type(ledger.ids) ~= "table" then
        ledger.world, ledger.day, ledger.ids = world, day, {}
        ledger.skippedIds,ledger.skippedGivers={},{}
    end
    -- 0.2.2 serialized numeric IDs as decimal strings. Normalize once on read.
    local ids, count = {}, 0
    for raw, done in pairs(ledger.ids) do
        local id = positive(raw) or (type(raw) == "string" and raw:match("^%d+$") and positive(tonumber(raw)))
        if done == true and id and not ids[id] then ids[id], count = true, count + 1 end
    end
    ledger.ids = ids
    if type(ledger.skippedIds)~="table" then ledger.skippedIds={} end
    if type(ledger.skippedGivers)~="table" then ledger.skippedGivers={} end
    -- UNIX day zero was Thursday; Tuesday is day five. Weekly reset uses the
    -- server's day boundary, independently of daily reset or reload.
    local week=math.floor((day-5)/7)
    if type(ledger.weekly)~="table" or ledger.weekly.week~=week or ledger.weekly.world~=world then
        ledger.weekly={week=week,world=world,ids={},skippedIds={},skippedGivers={}}
    end
    local w=ledger.weekly
    if type(w.ids)~="table" then w.ids={} end
    if type(w.skippedIds)~="table" then w.skippedIds={} end
    if type(w.skippedGivers)~="table" then w.skippedGivers={} end
    local weekly,weekCount={},0
    for raw,done in pairs(w.ids) do
        local id=positive(tonumber(raw))
        if done==true and id and not weekly[id] then weekly[id]=true;weekCount=weekCount+1 end
    end
    w.ids=weekly
    return ids,count,(day+1)*86400+offset,ledger,weekly,weekCount
end

-- Skipping is strictly local navigation state: never abandon the ESO quest.
local transientSkips={skippedIds={},skippedGivers={}}
local transientWeekly={skippedIds={},skippedGivers={}}
local function skipLedger(goal)
    local _,_,_,ledger=dailyLedger()
    if goal and (goal.period=="weekly" or periodOf(nil,goal.questId)=="weekly") then
        return ledger and ledger.weekly or transientWeekly
    end
    return ledger or transientSkips
end
function Data.MarkSkipped(goal)
    if type(goal)~="table" or goal.kind~="daily" then return false end
    local ledger=skipLedger(goal)
    if goal.dailySource=="giver" and type(goal.id)=="string" and goal.id:match("^giver:") then
        ledger.skippedGivers[goal.id]=true
        for _,id in ipairs(goal.questIds or {}) do
            if positive(id) then ledger.skippedIds[id]=true end
        end
        return true
    elseif positive(goal.questId) and goal.dailySource=="journal" then
        ledger.skippedIds[goal.questId]=true
        return true
    end
    return false
end
function Data.ClearSkipped()
    for _,ledger in ipairs({skipLedger(),skipLedger({period="weekly"})}) do
        ledger.skippedIds,ledger.skippedGivers={},{}
    end
end
function Data.IsSkipped(goal)
    if not goal then return false end
    local ledger=skipLedger(goal)
    local id=goal.questId
    if id and (ledger.skippedIds[id] or ledger.skippedIds[tostring(id)]) then return true end
    if goal.dailySource=="giver" then
        if ledger.skippedGivers[goal.id] then return true end
        for _,qid in ipairs(goal.questIds or {}) do
            if ledger.skippedIds[qid] or ledger.skippedIds[tostring(qid)] then return true end
        end
    end
    return false
end

-- Capture journal identity independently of whether the route window is open.
local completionJournal={}
-- Removal has a stable ID, completion only a localized title. A late
-- completion must not be credited to another active quest of the same name.
local recentRemovals={}
local function pruneRemovals()
    local now=read(GetGameTimeMilliseconds)
    if type(now)~="number" then return end
    for id,r in pairs(recentRemovals) do
        if not r.at or now<r.at then r.at=now
        elseif now-r.at>3000 then recentRemovals[id]=nil end
    end
    return now
end
local function completionPeriod(id)
    local p=periodOf(nil,id)
    if p then return p end
    local known=TN.saved and TN.saved.knownRepeatable
    p=type(known)=="table" and (known[id] or known[tostring(id)])
    if p=="daily" or p=="weekly" then return p end
    for _,r in ipairs(TN.CatalogRows or {}) do
        if r[1]==id then return TN.WeeklyQuestIds and TN.WeeklyQuestIds[id] and "weekly" or "daily" end
    end
end
local journalReady=false
function Data.CacheCompletionJournal()
    journalReady=false
    if not MAX_JOURNAL_QUESTS then return false end
    local live,seen={},{}
    for slot=1,MAX_JOURNAL_QUESTS do
        local occupied=read(IsValidQuestIndex,slot)
        if occupied==true then
            local id=positive(read(GetJournalQuestId,slot))
            local name=nonempty(read(GetJournalQuestInfo,slot))
            if not id or not name or seen[id] then return false end
            local period=periodOf(slot,id) or completionPeriod(id)
            live[slot]={id=id,name=name,period=period}
            seen[id]=true
        elseif occupied~=false then
            -- An incomplete scan cannot establish absence or name uniqueness.
            return false
        end
    end
    -- LIST_UPDATED can precede both COMPLETE and REMOVED. Keep a short
    -- ambiguity guard for vanished IDs, independent of slot renumbering.
    local now=pruneRemovals()
    for _,old in pairs(completionJournal) do
        if not seen[old.id] then recentRemovals[old.id]={at=now,name=old.name} end
    end
    completionJournal=live
    journalReady=true
    if TN.RememberRepeatable then
        for _,r in pairs(live) do
            if r.period then TN.RememberRepeatable(r.id,r.period) end
        end
    end
    return true
end
local function sameName(a,b)
    if not nonempty(a) or not nonempty(b) then return false end
    if TN.DisplayName then return TN.DisplayName(a)==TN.DisplayName(b) end
    return a==b
end
local function resolveName(name)
    if not journalReady or not nonempty(name) or not pruneRemovals() then return end
    local found
    for _,r in pairs(completionJournal) do
        if sameName(r.name,name) then
            if found and found.id~=r.id then return end
            found=r
        end
    end
    if not found then return end
    for id,r in pairs(recentRemovals) do
        if id~=found.id and sameName(name,r.name) then return end
    end
    return found
end
local function recordCompletion(id,period)
    if not id or not period then return false end
    local ids,_,_,_,weekly=dailyLedger()
    local target=period=="weekly" and weekly or ids
    if not target then return false end
    target[id]=true
    if TN.RememberRepeatable then TN.RememberRepeatable(id,period) end
    return true
end
function Data.MarkCompleted(completed,slot,questId,name)
    local id=positive(questId)
    local entry=slot and completionJournal[slot]
    -- An exact ID always wins, including after an incomplete refresh. A
    -- title alone cannot identify a different slot or a recently reused one.
    local cached
    if id then
        if entry and entry.id==id then cached=entry end
    elseif entry and entry==resolveName(name) then
        cached=entry
        id=entry.id
    end
    if not id then return false end
    if cached then completionJournal[slot]=nil end
    local title=nonempty(name) or (cached and cached.name)
    if title then recentRemovals[id]={at=pruneRemovals(),name=title} end
    if completed~=true then return false end
    local period=completionPeriod(id)
    if not period and cached and cached.id==id then period=cached.period end
    if not period then
        for _,g in ipairs(TN.latestSnapshot and TN.latestSnapshot.goals or {}) do
            if g.questId==id and g.journalIndex==slot and g.dailySource=="journal" and g.kind=="daily" then
                period=g.period or "daily";break
            end
        end
    end
    if not recordCompletion(id,period) then return false end
    invalidate(slot)
    return true,id
end
function Data.CompleteByName(name)
    if not Data.CacheCompletionJournal() then return false end
    local cached=resolveName(name)
    if not cached then return false end
    return recordCompletion(cached.id,cached.period or completionPeriod(cached.id))
end

-- Completion records are native, per character and reset period. Existing
-- saved records (including those migrated by older versions) remain intact.
function Data.IsCompleted(goal)
    if not goal then return false end
    local ids,_,_,_,weekly=dailyLedger()
    local period=goal.period or periodOf(nil,goal.questId)
    local target=period=="weekly" and weekly or ids
    if not target then return false end
    if goal.dailySource=="giver" or goal.source=="giver" then
        for _,id in ipairs(goal.allQuestIds or goal.questIds or {}) do if target[id] then return true end end
        return false
    end
    return target[goal.questId]==true
end

local function quests(s, completed)
    if not (MAX_JOURNAL_QUESTS and IsValidQuestIndex and GetJournalQuestInfo and GetJournalQuestId) then
        invalidate()
        s.unavailable[#s.unavailable + 1] = "journal"
        return
    end
    local seen = {}
    for i = 1, MAX_JOURNAL_QUESTS do
        local active = read(IsValidQuestIndex, i)
        local id = active and positive(read(GetJournalQuestId, i))
        if active and not id then s.unavailable[#s.unavailable + 1] = "questId" end
        if not id or seen[id] or completed[id] or not isDaily(i, id) then
            invalidate(i)
        else
            local title, _, step, _, override, complete = read(GetJournalQuestInfo, i)
            if nonempty(title) and type(complete) == "boolean" then
                seen[id] = true
                local fallback = nonempty(override) or nonempty(step) or ""
                local ending = complete or read(IsJournalQuestStepEnding, i, QUEST_MAIN_STEP_INDEX or 1) == true
                local detail, st, c, state, candidates
                if ending then
                    local goal, _, _, _, _, journal = read(GetJournalQuestEnding, i)
                    detail = nonempty(journal) or nonempty(goal) or fallback
                else
                    detail, st, c, state, candidates = objective(i, fallback)
                end
                local g = { id = "quest:" .. id .. (ending and ":turnin" or ""), questId = id,
                    turnIn = ending, kind = "daily",
                    dailySource = "journal", period=periodOf(i,id),
                    dailyStatus = ending and "turnIn" or "active",
                    title = title, detail = detail, journalIndex = i, complete = false,
                    minutes = ending and 2 or 10, value = 10, confidence = "unknown" }
                local zone, name = journalZone(i)
                if TN.RememberRepeatable then TN.RememberRepeatable(id,g.period) end
                s.preferenceJournal=s.preferenceJournal or {}
                s.preferenceJournal[#s.preferenceJournal+1]={id=id,title=title,period=g.period,zone=name}
                local prior
                local native = nativeLocation(s.origin,i,ending,zone)
                g.stepIndex, g.conditionIndex = st, c
                if native then
                    forget(i)
                    observed[i] = nil
                    g.stepIndex, g.conditionIndex = native.step, native.condition
                end
                if not ending and g.stepIndex and g.conditionIndex then
                    local _, current, total = read(GetJournalQuestConditionInfo, i, g.stepIndex, g.conditionIndex, false)
                    if positive(total) and type(current) == "number" and current >= 0 and current <= total then
                        g.progress, g.maxProgress = current, total
                    end
                end
                if native and not native.transition then
                    g.x,g.y,g.areaRadius=native.x,native.y,native.radius
                    g.approximateLocation=native.approximate and "mapHint" or nil
                    rememberNative(s.origin,i,id,detail,state,native)
                elseif native and native.transition then
                    g.nextX,g.nextY,g.nextMapId,g.nextFloor = native.x,native.y,s.origin.mapId,s.origin.floor
                    g.transition = true
                    g.nextAreaRadius = native.radius
                elseif st then
                    local parentIssued
                    if TN.ParentMap then g.crossMapHint,parentIssued=TN.ParentMap.GetHint(s.origin,g,zone,detail,state,candidates) end
                    prior = previousPoint(s.origin, i, id, st, c, detail, state, zone)
                    if not parentIssued then
                        local x,y,radius,transition,approximate=locate(s.origin,i,id,st,c,detail,state,zone,name,candidates)
                        if transition then
                            g.nextX, g.nextY, g.nextAreaRadius = x, y, radius
                            g.nextMapId, g.nextFloor, g.transition = s.origin.mapId, s.origin.floor, true
                        else
                            g.x,g.y,g.areaRadius=x,y,radius
                            g.approximateLocation=approximate and "mapHint" or nil
                            if x and not approximate then rememberNative(s.origin,i,id,detail,state,{x=x,y=y,radius=radius}) end
                        end
                    end
                else
                    invalidate(i)
                end
                if (not g.x or g.approximateLocation=="mapHint") and not g.transition and not g.crossMapHint and TN.ParentMap then
                    g.crossMapHint=TN.ParentMap.GetHint(s.origin,g,zone,detail,state,candidates)
                end
                if (not g.x or g.approximateLocation=="mapHint") and not g.transition and not g.crossMapHint then
                    local compass=compassLocation(s.origin,i,id,detail,state,candidates)
                    if compass then
                        g.x,g.y,g.areaRadius=compass.x,compass.y,0
                        g.approximateLocation="compass";g.compassLevel=compass.level
                    elseif not g.x then
                        local x,y,cross,rememberedRadius=recentLocation(s.origin,i,id,detail,state)
                        if x then g.x,g.y,g.areaRadius=x,y,rememberedRadius;g.approximateLocation="remembered" end
                        if cross then g.crossMapHint=cross end
                    end
                end
                if g.x then
                    g.mapId,g.zoneId,g.floor=s.origin.mapId,s.origin.zoneId,s.origin.floor
                    g.confidence=g.approximateLocation or "native"
                elseif prior and not g.transition then
                    g.mapId, g.zoneId, g.floor = prior.map, prior.zone, prior.floor
                    g.x, g.y = prior.x, prior.y
                    g.confidence, g.observedAtMs = "observed", prior.time
                    g.destinationZoneId, g.destinationZoneName = zone, name
                    g.destinationSource = "journal"
                else
                    if zone or name then
                        g.destinationZoneId, g.destinationZoneName = zone, name
                        g.destinationSource = "journal"
                    end
                    g.locationReason = g.transition and "nextTransition" or ending and "noTurnInPin" or "noExactPin"
                end
                g.locationKind = g.transition and "transition" or not g.x and "unknown"
                    or (g.areaRadius or 0) > 0 and "area" or "point"
                s.goals[#s.goals + 1] = g
            else
                invalidate(i)
            end
        end
    end
end

-- Only the journal provides actionable daily quests. Pending player shares
-- have stable IDs but acceptance is unconfirmed. Keep them out of the route.
local function sharedOffers(s, completed)
    if not (GetOfferedQuestShareIds and GetOfferedQuestShareInfo and HasQuest) then return end
    local seen = {}
    for _, g in ipairs(s.goals) do seen[g.questId] = true end
    for _, id in ipairs({ read(GetOfferedQuestShareIds) }) do
        if positive(id) and not completed[id] and not seen[id] and isDaily(nil, id)
           and (not TN.IsSelected or TN.IsSelected(id))
           and read(HasQuest, id) == false then
            local title = nonempty(read(GetOfferedQuestShareInfo, id))
            if title then
                seen[id] = true
                s.sharedOffers[#s.sharedOffers + 1] = {
                    id = "offer:" .. id, questId = id, title = title,
                    kind = "daily", dailySource = "shared", period=periodOf(nil,id), dailyStatus = "offered", offered = true,
                }
            end
        end
    end
end

function Data.Snapshot()
    Data.CacheCompletionJournal()
    local ledger,count,resetAt,storage,weekly,weekCount=dailyLedger()
    local done={}
    for id in pairs(ledger or {}) do done[id]=true end
    for id in pairs(weekly or {}) do done[id]=true end
    local catalogReady=TN.Catalog and type(TN.Catalog.Collect)=="function"
    local s={goals={},origin=origin(),unavailable=catalogReady and {} or {"dailyCatalog"},preferenceJournal={},
             completedToday=count or 0,completedDaily=ledger or {},completedWeekly=weekly or {},
             completedThisWeek=weekCount or 0,completedRepeatable=done,resetAtS=resetAt,sharedOffers={}}
    if not ledger then s.unavailable[#s.unavailable + 1] = "dailyReset" end
    local o = s.origin
    if context and (context.mapId ~= o.mapId or context.zoneId ~= o.zoneId or context.floor ~= o.floor) then
        reset()
    end
    context = { mapId = o.mapId, zoneId = o.zoneId, floor = o.floor }
    quests(s,done)
    sharedOffers(s,done)
    if not o.mapId then s.unavailable[#s.unavailable + 1] = "playerMap" end
    if catalogReady then
        local pickups=TN.Catalog.Collect(s)
        if type(pickups)=="table" then
            for _,g in ipairs(pickups) do
                if type(g)=="table" and g.kind=="daily" and g.dailySource=="giver" then s.goals[#s.goals+1]=g end
            end
        else
            s.unavailable[#s.unavailable+1]="dailyCatalog"
        end
    end
    local skips=storage or transientSkips
    s.skippedDaily=skips.skippedIds
    s.skippedGivers=skips.skippedGivers
    local goals,skipped={},0
    for _,g in ipairs(s.goals) do
        if Data.IsSkipped(g) then skipped=skipped+1
        elseif not TN.GoalSelected or TN.GoalSelected(g) then
            TN.Access.Attach(g)
            goals[#goals+1]=g
        end
    end
    s.goals,s.skippedToday=goals,skipped
    return s
end

-- User-initiated diagnostics. Deliberate field allowlist: never serialize
-- SavedVariables, other addons, account credentials, device information,
-- character names/IDs, chat, arbitrary quest text, or Lua error stacks.
local b64chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
function Data.EncodeReport(value)
    local blocks={}
    for i=1,#value,3 do
        local a,b,c=value:byte(i,i+2)
        b,c=b or 0,c or 0
        local n=a*65536+b*256+c
        local first=math.floor(n/262144)%64+1
        local second=math.floor(n/4096)%64+1
        local third=math.floor(n/64)%64+1
        local fourth=n%64+1
        blocks[#blocks+1]=b64chars:sub(first,first)..b64chars:sub(second,second)
            ..(i+1<=#value and b64chars:sub(third,third) or "=")
            ..(i+2<=#value and b64chars:sub(fourth,fourth) or "=")
    end
    return "DT1:"..table.concat(blocks)
end
local function reportIds(set)
    local out={}
    if type(set)=="table" then
        for raw,done in pairs(set) do
            local id=positive(tonumber(raw))
            if done==true and id and id<=10000000 then out[#out+1]=id end
        end
    end
    table.sort(out)
    return table.concat(out,",")
end
local function reportList(rows)
    local ids={}
    for _,r in ipairs(type(rows)=="table" and rows or {}) do
        local id=type(r)=="table" and positive(r.id)
        if id then ids[id]=true end
    end
    return reportIds(ids)
end
local function reportGroups(set)
    local out={}
    if type(set)=="table" then
        for key,on in pairs(set) do
            if on==true and type(key)=="string" and #key<=80 and key:match("^giver:[%w:_%-]+$") then out[#out+1]=key end
        end
    end
    table.sort(out)
    return table.concat(out,",")
end
local function enum(value,allowed)
    return type(value)=="string" and allowed[value] and value or "unknown"
end
local function reportNumber(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge and tostring(math.floor(v)) or "?"
end
local function reportPoint(v)
    if type(v)=="number" and v==v and v>=0 and v<=1 then return string.format("%.4f",v) end
    return "?"
end
function Data.BuildDiagnosticReport()
    local snapshot=read(Data.Snapshot)
    local ok=type(snapshot)=="table"
    snapshot=ok and snapshot or {}
    local o=type(snapshot.origin)=="table" and snapshot.origin or {}
    local saved=type(TN.saved)=="table" and TN.saved or {}
    local ledger=type(saved.completedDaily)=="table" and saved.completedDaily or {}
    local week=type(ledger.weekly)=="table" and ledger.weekly or {}
    local handle=read(GetDisplayName)
    -- Only the public ESO @handle. No account login, character name or ID.
    if type(handle)~="string" or #handle>64 or not handle:match("^@[%w%._%- ]+$") then handle="unknown" end
    local language=TN.language
    local server=serverOf(read(GetWorldName)) or "unknown"
    local g=TN.Guide and read(TN.Guide.Current)
    local lines={"report_format=DT1","addon_version="..TN.version,"public_eso_handle="..handle,
        "eso_api="..reportNumber(read(GetAPIVersion)),"megaserver="..server,"language="..language,
        "snapshot_ok="..tostring(ok),"server_day="..reportNumber(ledger.day),"server_week="..reportNumber(week.week),
        "player_zone_map_floor="..reportNumber(o.zoneId)..","..reportNumber(o.mapId)..","..reportNumber(o.floor),
        "player_map_xy="..reportPoint(o.x)..","..reportPoint(o.y),
        "completed_daily_ids="..reportIds(snapshot.completedDaily or ledger.ids),
        "completed_weekly_ids="..reportIds(snapshot.completedWeekly or week.ids),
        "skipped_daily_ids="..reportIds(ledger.skippedIds),"skipped_weekly_ids="..reportIds(week.skippedIds),
        "skipped_daily_givers="..reportGroups(ledger.skippedGivers),"skipped_weekly_givers="..reportGroups(week.skippedGivers),
        "excluded_quest_ids="..reportIds(saved.excludedRepeatable),
        "journal_repeatable_ids="..reportList(snapshot.preferenceJournal),
        "possible_pickups="..tostring(saved.includePossible==true),
        "ground_enabled="..tostring(not TN.Ground or read(TN.Ground.IsEnabled)~=false),
        "ground_mode="..enum(TN.Ground and read(TN.Ground.Mode),{learned=true,partial=true,bearing=true}),
        "hud_locked="..tostring(saved.hudLocked==true),
        "route_candidates="..tostring(type(snapshot.goals)=="table" and #snapshot.goals or 0)}
    local unavailable={}
    local approved={dailyCatalog=true,journal=true,questId=true,playerMap=true,dailyReset=true}
    for _,v in ipairs(snapshot.unavailable or {}) do if approved[v] then unavailable[v]=true end end
    local missing={};for v in pairs(unavailable) do missing[#missing+1]=v end;table.sort(missing)
    lines[#lines+1]="unavailable="..table.concat(missing,",")
    if type(g)=="table" then
        lines[#lines+1]="target_quest_id="..reportNumber(g.questId)
        lines[#lines+1]="target_source="..enum(g.dailySource,{journal=true,giver=true})
        lines[#lines+1]="target_period="..enum(g.period,{daily=true,weekly=true})
        lines[#lines+1]="target_status="..enum(g.dailyStatus,{pickup=true,active=true,turnIn=true})
        lines[#lines+1]="target_zone_map_floor="..reportNumber(g.destinationZoneId or g.zoneId)..","..reportNumber(g.mapId)..","..reportNumber(g.floor)
        lines[#lines+1]="target_map_xy="..reportPoint(g.x)..","..reportPoint(g.y)
        lines[#lines+1]="target_next_map="..reportNumber(g.nextMapId)
        lines[#lines+1]="target_step_condition="..reportNumber(g.stepIndex)..","..reportNumber(g.conditionIndex)
        lines[#lines+1]="target_confidence="..enum(g.confidence,{native=true,catalog=true,mapHint=true,compass=true,observed=true,unknown=true})
        lines[#lines+1]="target_transition="..tostring(g.transition==true)
    else lines[#lines+1]="target_quest_id=none" end
    local plain=table.concat(lines,"\n")
    return plain,Data.EncodeReport(plain)
end
