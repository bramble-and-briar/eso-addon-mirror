local Travel = {}
local TN = TamrielNavigator
local math = math
TN.Travel = Travel

-- Planning weights only. Normalized map units do not measure world distance.
local WALK_MINUTES_PER_WIDTH, TRANSFER_MINUTES = 12, 1

local function validId(n)
    return type(n) == "number" and n > 0 and n < math.huge and n % 1 == 0
end

local function position(x, y)
    return type(x) == "number" and type(y) == "number"
        and x >= 0 and x <= 1 and y >= 0 and y <= 1 and (x ~= 0 or y ~= 0)
end

local function currentProjection(point)
    if not validId(point.mapId) or GetCurrentMapId() ~= point.mapId
        or DoesCurrentMapMatchMapForPlayerLocation() ~= true then return false end
    local floor, count = GetMapFloorInfo()
    if type(count) ~= "number" or count < 0 or count % 1 ~= 0 then return false end
    if point.floor == nil then return count <= 1 end
    return point.floor == floor and (count == 0 or (validId(floor) and floor <= count))
end

-- Project 10 m offsets on each horizontal world axis, then invert the local
-- transform. Reject clipped, asymmetric and nearly singular projections.
local METERS_PER_MINUTE = 300
local scaleCache
local function metricScale(point)
    if not GetUnitWorldPosition or not GetNormalizedWorldPosition
        or not validId(point.zoneId) or not currentProjection(point) then return end
    local frame = GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()
    local c = scaleCache
    if frame and c and c.frame == frame and c.map == point.mapId and c.zone == point.zoneId
        and c.floor == point.floor then return c end
    local zone, x, y, z = GetUnitWorldPosition("player")
    if zone ~= point.zoneId then return end
    local u, v, _, shown, symbolic = GetMapPlayerPosition("player")
    if shown ~= true or symbolic ~= false or not position(u, v) then return end
    local function axis(dx, dz)
        local ax, ay = GetNormalizedWorldPosition(zone, x + dx, y, z + dz)
        local bx, by = GetNormalizedWorldPosition(zone, x - dx, y, z - dz)
        if not position(ax, ay) or not position(bx, by)
            or math.abs(ax + bx - 2*u) > 0.00002 or math.abs(ay + by - 2*v) > 0.00002 then return end
        return (ax - bx) / 20, (ay - by) / 20
    end
    local a, b = axis(1000, 0)
    local d, e = axis(0, 1000)
    if not a or not d then return end
    local det = a*e - b*d
    if math.abs(det) <= 1e-12 or math.abs(det) < 0.1 * (a*a + b*b + d*d + e*e) then return end
    c = { frame = frame, map = point.mapId, zone = zone, floor = point.floor,
        xx = e/det, xy = -d/det, yx = -b/det, yy = a/det }
    scaleCache = c
    return c
end

function Travel.MetricDistance(a,b)
    if type(a)~="table" or type(b)~="table" or a.mapId~=b.mapId or a.zoneId~=b.zoneId or a.floor~=b.floor
        or not position(a.x,a.y) or not position(b.x,b.y) then return nil end
    local ok,scale=pcall(metricScale,a)
    if not ok or not scale then return nil end
    local dx,dy=a.x-b.x,a.y-b.y
    local x,z=scale.xx*dx+scale.xy*dy,scale.yx*dx+scale.yy*dy
    return math.sqrt(x*x+z*z)
end

local function walk(a, b, scale)
    local dx, dy = a.x - b.x, a.y - b.y
    if scale then
        local x, z = scale.xx * dx + scale.xy * dy, scale.yx * dx + scale.yy * dy
        return math.sqrt(x*x + z*z) / METERS_PER_MINUTE
    end
    return WALK_MINUTES_PER_WIDTH * math.sqrt(dx * dx + dy * dy)
end

-- Off-map node coordinates have no usable destination projection. Keep only
-- positions actually observed on the player's zone map during this UI session.
local visited, cache = {}, nil
local function network()
    if not (GetCurrentMapId and GetMapFloorInfo and GetNumFastTravelNodes
        and GetFastTravelNodeInfo and GetFastTravelNodePOIIndicies
        and GetFastTravelNodeOutboundOnlyInfo and GetZoneId and POI_TYPE_WAYSHRINE) then return end
    local map = GetCurrentMapId()
    local floor, floors = GetMapFloorInfo()
    local frame = GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()
    if frame and cache and cache.frame == frame and cache.map == map
        and cache.floor == floor and cache.floors == floors then return cache end
    local net = { frame = frame, map = map, floor = floor, floors = floors, byId = {}, byZone = {}, visible = {} }
    for i = 1, GetNumFastTravelNodes() do
        local known, name, x, y, _, _, kind, shown, locked = GetFastTravelNodeInfo(i)
        if known == true and locked == false and kind == POI_TYPE_WAYSHRINE
            and GetFastTravelNodeOutboundOnlyInfo(i) == false and type(name) == "string" and name ~= "" then
            local zoneIndex, poi = GetFastTravelNodePOIIndicies(i)
            local zone = validId(zoneIndex) and GetZoneId(zoneIndex)
            if validId(zone) and validId(poi) then
                local node = { id = i, poi = poi, zone = zone, name = name }
                net.byId[i] = node
                local list = net.byZone[zone] or {}
                net.byZone[zone] = list
                list[#list + 1] = node
                if shown == true and position(x, y) and (floors == 0 or floors == 1) then
                    node.x, node.y = x, y
                    local visible = net.visible[zone] or {}
                    net.visible[zone] = visible
                    visible[#visible + 1] = node
                end
            end
        end
    end
    cache = net
    return net
end

local function observe(net)
    if not net or not validId(net.map) or (net.floors ~= 0 and net.floors ~= 1)
        or not (GetUnitZoneIndex and GetCurrentMapZoneIndex and GetMapIdByZoneId)
        or DoesCurrentMapMatchMapForPlayerLocation() ~= true then return false end
    local index = GetCurrentMapZoneIndex()
    if not validId(index) or GetUnitZoneIndex("player") ~= index then return false end
    local zone = GetZoneId(index)
    if not validId(zone) or GetMapIdByZoneId(zone) ~= net.map then return false end
    local floor = net.floors == 1 and net.floor or nil
    if net.floors == 1 and floor ~= 1 then return false end
    if net.observed == zone then return #visited[zone].nodes > 0 end
    local snapshot = { mapId = net.map, zoneId = zone, floor = floor, nodes = net.visible[zone] or {} }
    local ok, scale = pcall(metricScale, snapshot)
    if ok then snapshot.scale = scale end
    visited[zone], net.observed = snapshot, zone
    return #snapshot.nodes > 0
end

function Travel.ObserveCurrentMap()
    local ok, result = pcall(function() return observe(network()) end)
    return ok and result == true
end

-- Map changes made by other UI components never trigger a map switch here.
local pending = false
local function scheduleObservation()
    if pending then return end
    if type(zo_callLater) ~= "function" then Travel.ObserveCurrentMap() return end
    pending = true
    zo_callLater(function()
        pending = false
        Travel.ObserveCurrentMap()
    end, 500)
end
local watching={}
function Travel.Init()
    local ready=true
    for _, key in ipairs({ "EVENT_PLAYER_ACTIVATED", "EVENT_ZONE_CHANGED" }) do
        local event=_G[key]
        if type(event)~="number" then
            TN.NoteFailure("travel.event")
            ready=false
        elseif not watching[event] then
            watching[event]=TN.TryRegister(EVENT_MANAGER.RegisterForEvent,"DailyTamrielTravel"..event,event,scheduleObservation,"travel.event")
            if not watching[event] then ready=false end
        end
    end
    return ready
end

-- Zone-only hints contain no arbitrary travel examples.
function Travel.GetZoneRecommendation(goal)
    if type(goal) ~= "table" or (goal.kind and goal.kind ~= "daily") then return nil end
    local zone, name = goal.destinationZoneId, goal.destinationZoneName
    if not validId(zone) then
        if type(name) == "string" and name ~= "" then
            return {zoneName=name,confidence="zoneOnly",wayshrines={}}
        end
        return nil
    end
    if type(name) ~= "string" or name == "" then
        local ok, localized = pcall(GetZoneNameById,zone)
        name = ok and type(localized)=="string" and localized~="" and localized or nil
    end
    return {zoneId=zone,zoneName=name,confidence="zoneOnly",wayshrines={}}
end

local function nearest(point, nodes, scale, net)
    local best, cost = nil, math.huge
    for _, node in ipairs(nodes) do
        local live = net.byId[node.id]
        if live and live.zone == node.zone and live.poi == node.poi then
            local minutes = walk(point, node, scale)
            if minutes < cost then best, cost = live, minutes end
        end
    end
    return best, cost
end

-- Availability is separate from coordinate confidence. Neither status implies
-- a journal entry, a native marker or permission to accept a quest.
function Travel.IsPickup(g)
    if type(g) ~= "table" or g.kind ~= "daily" or g.dailySource ~= "giver"
        or g.dailyStatus ~= "pickup" or g.confidence ~= "catalog"
        or (g.availability ~= "confirmed" and g.availability ~= "possible")
        or g.journalIndex ~= nil or g.complete or g.turnIn or g.offered
        or type(g.id) ~= "string" or not g.id:match("^giver:%S")
        or not validId(g.zoneId)
        or (g.floor ~= nil and not validId(g.floor))
        or (not (g.period=="weekly" and g.weeklyEntrance==true and TN.WeeklyTrials and TN.WeeklyTrials[g.questId]
                 and g.x==nil and g.y==nil)
            and (not validId(g.mapId) or not position(g.x,g.y) or g.x<=0 or g.y<=0 or g.x>=1 or g.y>=1))
        or type(g.questIds) ~= "table" or #g.questIds == 0 then return false end
    for i = 1, #g.questIds do
        if not validId(g.questIds[i]) then return false end
    end
    return true
end

local function catalogLeg(point)
    if point.confidence ~= "catalog" and point.dailySource ~= "giver" then return true end
    if not Travel.IsPickup(point) then return false end
    local ok, current = pcall(GetCurrentMapId)
    if not ok or not validId(current) then return false end
    if current ~= point.mapId then return true end -- remote zoneLeg still needs an observed matching map
    local projected, matches = pcall(currentProjection, point)
    return projected and matches == true
end

local function reliablePosition(point)
    if point.confidence == "catalog" then return Travel.IsPickup(point) end
    if point.confidence == "native" then return true end
    if point.confidence == nil then return point.id == nil end
    if point.confidence ~= "observed" or not validId(point.questId)
        or not validId(point.journalIndex) or point.destinationZoneId ~= point.zoneId
        or type(point.observedAtMs) ~= "number" or point.observedAtMs < 0
        or point.observedAtMs ~= point.observedAtMs then return false end
    local ok, now = pcall(GetGameTimeMilliseconds)
    if not ok or type(now) ~= "number" or now < point.observedAtMs
        or now - point.observedAtMs > 600000 then return false end
    local valid, active = pcall(IsValidQuestIndex, point.journalIndex)
    local matches, id = pcall(GetJournalQuestId, point.journalIndex)
    return valid and active == true and matches and id == point.questId
end

-- Project a verified child-map pickup into its zone's parent map. Never
-- compare raw local coordinates of different cities or instances.
local function parentPoint(goal, parent)
    if not position(goal.x,goal.y) then return end
    if goal.mapId==parent then return {x=goal.x,y=goal.y} end
    if not GetUniversallyNormalizedMapInfo then return end
    local ax,ay,aw,ah=GetUniversallyNormalizedMapInfo(goal.mapId)
    local bx,by,bw,bh=GetUniversallyNormalizedMapInfo(parent)
    for _,v in ipairs({ax,ay,aw,ah,bx,by,bw,bh}) do
        if type(v)~="number" or v~=v or math.abs(v)==math.huge then return end
    end
    if not (ax and ay and aw and ah and bx and by and bw and bh
        and aw>0 and ah>0 and bw>0 and bh>0 and aw<=bw and ah<=bh
        and ax>=bx-1e-6 and ay>=by-1e-6 and ax+aw<=bx+bw+1e-6 and ay+ah<=by+bh+1e-6) then return end
    local x,y=(ax+goal.x*aw-bx)/bw,(ay+goal.y*ah-by)/bh
    if position(x,y) then return {x=x,y=y} end
end

function Travel.GetNearestArrival(goal)
    if not Travel.IsPickup(goal) or not validId(goal.zoneId)
        or goal.destinationZoneId~=goal.zoneId or not GetMapIdByZoneId then return nil end
    local ok,result=pcall(function()
        local parent=GetMapIdByZoneId(goal.zoneId)
        if not validId(parent) then return end
        local point=parentPoint(goal,parent)
        if not point then return end
        local net=network()
        if not net then return end
        local nodes,scale
        if net.map==parent and (net.floors==0 or net.floors==1) then
            nodes=net.visible[goal.zoneId]
            if observe(net) then scale=visited[goal.zoneId] and visited[goal.zoneId].scale end
        else
            local seen=visited[goal.zoneId]
            if seen and seen.mapId==parent then nodes,scale=seen.nodes,seen.scale end
        end
        local best=nodes and nearest(point,nodes,scale,net)
        if best then return {nodeIndex=best.id,name=best.name} end
    end)
    if ok then return result end
end

local function zoneLeg(point, net)
    local snapshot = visited[point.zoneId]
    if not snapshot or snapshot.mapId ~= point.mapId or snapshot.floor ~= point.floor
        or GetMapIdByZoneId(point.zoneId) ~= point.mapId
        or not reliablePosition(point)
        or (point.destinationZoneId and point.destinationZoneId ~= point.zoneId) then return end
    return nearest(point, snapshot.nodes, snapshot.scale, net)
end

local function crossZone(a, b)
    local net = network()
    if not net then return end
    local observed = observe(net)
    if not observed and (net.map == a.mapId or net.map == b.mapId) then return end
    local first, approach = zoneLeg(a, net)
    local last, exit = zoneLeg(b, net)
    if first and last and first.id ~= last.id then
        return approach + TRANSFER_MINUTES + exit, first.name, last.name
    end
end

local function route(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or not validId(a.mapId) or not validId(b.mapId)
        or not position(a.x, a.y) or not position(b.x, b.y) then return nil end
    if (a.kind and a.kind ~= "daily") or (b.kind and b.kind ~= "daily") then return nil end
    if not catalogLeg(a) or not catalogLeg(b) then return nil end
    if a.confidence == "observed" and not reliablePosition(a) or b.confidence == "observed" and not reliablePosition(b)
        or a.confidence == "zoneOnly" or b.confidence == "zoneOnly"
        or a.confidence == "unknown" or b.confidence == "unknown" then return nil end
    if a.mapId ~= b.mapId then
        if validId(a.zoneId) and validId(b.zoneId) and a.zoneId ~= b.zoneId then
            local ok, total, from, to = pcall(crossZone, a, b)
            if ok and total then return total, "wayshrine", "approximate", from, to end
        end
        return nil
    end
    if (a.zoneId and b.zoneId and a.zoneId ~= b.zoneId) or a.floor ~= b.floor then return nil end
    local okScale, scale = pcall(metricScale, a)
    if not okScale or a.zoneId ~= b.zoneId then scale = nil end
    local direct = walk(a, b, scale)
    if direct > TRANSFER_MINUTES and validId(a.zoneId) and a.zoneId == b.zoneId then
        local ok, net = pcall(network)
        local nodes = ok and net and net.map == a.mapId and net.visible[a.zoneId]
        if nodes and #nodes >= 2 and (a.floor == nil or net.floor == a.floor) then
            local first, approach = nearest(a, nodes, scale, net)
            local last, exit = nearest(b, nodes, scale, net)
            local total = approach + TRANSFER_MINUTES + exit
            if first ~= last and total < direct then
                return total, "wayshrine", "approximate", first.name, last.name
            end
        end
    end
    return direct, "walk", "approximate"
end

function Travel.Estimate(origin, goal)
    local minutes, mode, confidence = route(origin, goal)
    return minutes, mode, confidence
end

function Travel.GetWayshrines(origin, goal)
    local _, _, _, departure, arrival = route(origin, goal)
    return departure, arrival
end

-- Only a live, repeatable daily can change focus. Never touch the player's waypoint.
function Travel.IsDaily(goal)
    if type(goal) ~= "table" or goal.kind ~= "daily" or goal.offered or goal.complete
        or not validId(goal.journalIndex) or not validId(goal.questId)
        or (goal.dailySource and goal.dailySource ~= "journal") then return false end
    local slot = goal.journalIndex
    local ok, active = pcall(IsValidQuestIndex, slot)
    if not ok or active ~= true then return false, "questChanged" end
    local read, id = pcall(GetJournalQuestId, slot)
    if not read or id ~= goal.questId then return false, "questChanged" end
    if type(goal.id) == "string" then
        local expected = goal.id:match("^quest:(%d+)$") or goal.id:match("^quest:(%d+):turnin$")
        if expected and tonumber(expected) ~= id then return false, "questChanged" end
    end
    local available, repeatType = pcall(GetJournalQuestRepeatType, slot)
    if not available or repeatType == nil then available, repeatType = pcall(GetQuestRepeatableType, id) end
    return available and ((TN.RepeatPeriod and TN.RepeatPeriod(goal.questId,repeatType)~=nil) or (QUEST_REPEAT_DAILY~=nil and repeatType==QUEST_REPEAT_DAILY) or (QUEST_REPEAT_WEEKLY~=nil and repeatType==QUEST_REPEAT_WEEKLY))
end

local function focus(slot)
    if not GetTrackedIsAssisted(TRACK_TYPE_QUEST, slot) then
        FOCUSED_QUEST_TRACKER:ForceAssist(slot)
    end
    return GetTrackedIsAssisted(TRACK_TYPE_QUEST, slot) == true
end

function Travel.Navigate(goal)
    if Travel.IsPickup(goal) then
        -- Main 0.3.0 starts the guide itself only for journal slots.
        if TN.Guide and TN.Guide.Start and TN.Guide.Start(goal) then return true end
        return false, "navigationUnavailable"
    end
    local valid, reason = Travel.IsDaily(goal)
    if not valid then return false, reason or "navigationUnavailable" end
    local ok, assisted = pcall(focus, goal.journalIndex)
    if not ok then TN.NoteFailure("travel.focus") end
    if ok and assisted then return true end
    return false, "navigationUnavailable"
end
