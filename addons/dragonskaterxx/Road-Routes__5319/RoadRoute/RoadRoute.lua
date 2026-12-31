-- Draws the way along the roads on the world map (and so on minimaps that use the game's map)
local RR = RoadRoute
local Router = RR.Router
local NAME = "RoadRoute"

local UPDATE_MS = 250
-- in pixels of the zone map
local MIN_MOVE = 1.2        -- the player has to move this far before the way is worked out again
local MIN_MOVE_TOWN = .25
local ON_ROUTE = 6          -- this close to the line still counts as following it
local ON_ROUTE_TOWN = 1.5
local STRAY = 2             -- after this much riding that did not follow the line, look for a better way
local STRAY_TOWN = .5
local BETTER = 3            -- a new way replaces the line when it is cheaper by this much, so equal ways do not flicker
local BETTER_TOWN = .8
local ARRIVED = 9           -- about where you can see the target
local ARRIVED_TOWN = 5
local CURVE = 1.6           -- see Router.Smooth: the curves are about as long as the roads are wide
local KEEP_TARGET_MS = 3000 -- the game forgets quest positions for a moment when it reloads them
local DOT = "RoadRoute/textures/dot.dds"
local MAX_DOTS = 60        -- per off-road piece

RR.defaults = {
    enabled = true,
    marker = true,
    quest = true,
    minimap = true,
    shortcuts = false,
    width = 100,
    markerColor = { .72, .25, 1 },
    questColor = { .15, .6, 1 },
}

local wm = WINDOW_MANAGER
local sv
local overlay
local route = Router.NewResult() -- the way as found
local spare = Router.NewResult() -- room for another way to compare it with
local path = Router.NewResult()  -- the same with smooth curves, this one is drawn
local hasRoute = false
local lines, dots = { used = 0, visible = 0 }, { used = 0, visible = 0 }

-- The displayed map as a window into the zone map: zone = offset + map * scale (both 0 to 1)
local view = { x = 0, y = 0, w = 1 }
local activeData, activeNet, activeShortcuts -- keep only one unpacked road network
local target = { kind = nil, x = 0, y = 0, seen = 0 }
local doneZone, doneX, doneY = nil, -1, -1            -- marker that was reached
local lastKind
local lastX, lastY, lastTX, lastTY

-----------------------------------------------------------------------------
-- Drawing
-----------------------------------------------------------------------------
-- Pool controls in pairs. Reuse the outline and inner stroke together and
-- avoid touching the UI for unchanged geometry, colors and dimensions.
local function NewControl(kind, level)
    local c = wm:CreateControl(nil, overlay, kind)
    if kind == CT_TEXTURE then c:SetTexture(DOT) end
    c:SetPixelRoundingEnabled(false)
    c:SetDrawLevel(level)
    return c
end

local function Stroke(pool, outer, inner, color, x, y, x2, y2)
    local i = pool.used + 1
    pool.used = i
    local item = pool[i]
    if not item then
        local kind = x2 and CT_LINE or CT_TEXTURE
        item = { NewControl(kind, 1), NewControl(kind, 2) }
        item[1]:SetColor(0, 0, 0, 1)
        pool[i] = item
    end
    if i > pool.visible then
        item[1]:SetHidden(false)
        item[2]:SetHidden(false)
    end
    if item.r ~= color[1] or item.g ~= color[2] or item.b ~= color[3] then
        item.r, item.g, item.b = color[1], color[2], color[3]
        item[2]:SetColor(item.r, item.g, item.b, 1)
    end
    if item.size ~= inner then
        item.size = inner
        if x2 then
            item[1]:SetThickness(outer)
            item[2]:SetThickness(inner)
        else
            item[1]:SetDimensions(outer, outer)
            item[2]:SetDimensions(inner, inner)
        end
    end
    if item.x == x and item.y == y and item.x2 == x2 and item.y2 == y2 then return end
    item.x, item.y, item.x2, item.y2 = x, y, x2, y2
    for k = 1, 2 do
        local c = item[k]
        c:ClearAnchors()
        if x2 then
            c:SetAnchor(TOPLEFT, overlay, TOPLEFT, x, y)
            c:SetAnchor(BOTTOMRIGHT, overlay, TOPLEFT, x2, y2)
        else
            c:SetAnchor(CENTER, overlay, TOPLEFT, x, y)
        end
    end
end

local function HideRest(pool)
    for i = pool.used + 1, pool.visible do
        pool[i][1]:SetHidden(true)
        pool[i][2]:SetHidden(true)
    end
    pool.visible = pool.used
end

local function Clear()
    if not hasRoute then return end
    hasRoute = false
    lines.used, dots.used = 0, 0
    HideRest(lines)
    HideRest(dots)
end

-- A destination can be outside the town window while still in this zone.
-- Clip before spacing dots, so a distant destination cannot empty the screen.
local function Axis(a, delta, extent, lo, hi)
    if delta == 0 then
        if a < 0 or a > extent then return 1, 0 end
        return lo, hi
    end
    local p, q = -a / delta, (extent - a) / delta
    return zo_max(lo, zo_min(p, q)), zo_min(hi, zo_max(p, q))
end

-- Work back from the destination so a new starting point leaves most
-- control indices stable. Merge short runs only within 0.35 screen units.
local function NextPoint(i, tolerance)
    local j = i - 1
    local ax, ay = path.x[i], path.y[i]
    while j > 1 and j > i - 8 and path.kind[j - 1] ~= Router.OFF_ROAD do
        local dx, dy = path.x[j - 1] - ax, path.y[j - 1] - ay
        local square = dx * dx + dy * dy
        if square == 0 then break end
        for k = j, i - 1 do
            local u, v = path.x[k] - ax, path.y[k] - ay
            local along, cross = u * dx + v * dy, u * dy - v * dx
            if along < 0 or along > square or cross * cross > tolerance * square then return j end
        end
        j = j - 1
    end
    return j
end

local function Draw()
    if not hasRoute then return end
    lines.used, dots.used = 0, 0
    local width, height = ZO_WorldMapContainer:GetDimensions()
    if width <= 0 or height <= 0 then
        HideRest(lines)
        HideRest(dots)
        return
    end
    local fx, fy = width / (Router.SIZE * view.w), height / (Router.SIZE * view.w)
    local ox, oy = -view.x * Router.SIZE * fx, -view.y * Router.SIZE * fy
    local tolerance = (.35 / zo_max(fx, fy)) ^ 2
    local color = target.kind == "quest" and sv.questColor or sv.markerColor
    local core = zo_clamp(width * (view.isTown and .006 or .0033), 3.2, 9) * sv.width / 100
    local edge = core + zo_max(1.5, core * .4)
    local dotCore, dotEdge = core * .85, edge * .85
    local i, wasSolid = path.n, false
    while i > 0 do
        local x, y = ox + path.x[i] * fx, oy + path.y[i] * fy
        local solid = i > 1 and path.kind[i - 1] ~= Router.OFF_ROAD
        if (solid or wasSolid) and x >= 0 and y >= 0 and x <= width and y <= height then
            Stroke(dots, edge, core, color, x, y)
        end
        if i == 1 then break end
        local j = solid and NextPoint(i, tolerance) or i - 1
        local dx, dy = (path.x[j] - path.x[i]) * fx, (path.y[j] - path.y[i]) * fy
        local lo, hi = Axis(x, dx, width, 0, 1)
        lo, hi = Axis(y, dy, height, lo, hi)
        if hi > lo then
            x, y = x + dx * lo, y + dy * lo
            dx, dy = dx * (hi - lo), dy * (hi - lo)
            if solid then
                Stroke(lines, edge, core, color, x, y, x + dx, y + dy)
            else
                local length = zo_sqrt(dx * dx + dy * dy)
                local count = zo_clamp(zo_floor(length / (core * 2.4)), 1, MAX_DOTS)
                for k = 1, count do
                    local t = (k - .5) / count
                    Stroke(dots, dotEdge, dotCore, color, x + dx * t, y + dy * t)
                end
            end
        end
        i, wasSolid = j, solid
    end
    HideRest(lines)
    HideRest(dots)
end

-----------------------------------------------------------------------------
-- Which map is open, where is the player, where is the target
-----------------------------------------------------------------------------
local function UpdateView()
    local mapId = GetCurrentMapId()
    if mapId == view.mapId then return end
    Clear()
    local spec = RR.maps[mapId]
    view.mapId, view.spec, target.kind = mapId, spec, nil
    if not spec then return end
    view.zoneId = spec.localOnly and mapId or spec.zoneId
    -- Invert the same transform used to insert the city streets.
    view.x, view.y, view.w = spec.x or 0, spec.y or 0, spec.w or 1
    view.isTown = spec.w ~= nil or spec.localOnly
end

local function ToZone(x, y)
    if not x or not y or (x == 0 and y == 0) then return end
    x, y = view.x + x * view.w, view.y + y * view.w
    if x <= 0 or y <= 0 or x >= 1 or y >= 1 then return end
    return x * Router.SIZE, y * Router.SIZE
end

local function GetMarker()
    if not sv.marker then return end
    local x, y = GetMapPlayerWaypoint()
    if not x or not y or x == 0 or y == 0 then
        doneZone = nil
        return
    end
    x, y = ToZone(x, y)
    if not x or (doneZone == view.zoneId and zo_abs(x - doneX) < 1 and zo_abs(y - doneY) < 1) then return end
    doneZone = nil
    return x, y
end

-- The nearest goal of the tracked quest. The game already keeps their places for its own map pins.
local function GetQuestGoal(playerX, playerY)
    if not sv.quest or not QUEST_JOURNAL_MANAGER or not WORLD_MAP_QUEST_BREADCRUMBS then return end
    local questIndex = QUEST_JOURNAL_MANAGER:GetFocusedQuestIndex()
    if target.questIndex ~= questIndex then
        target.kind, target.questIndex = nil, questIndex
    end
    if not questIndex or questIndex == 0 then return end
    local steps = WORLD_MAP_QUEST_BREADCRUMBS:GetSteps(questIndex)
    if not steps then return end
    local bestX, bestY, best
    for _, conditions in pairs(steps) do
        for _, position in pairs(conditions) do
            if position.insideCurrentMapWorld and position.xLoc and position.yLoc then
                local x, y = ToZone(position.xLoc, position.yLoc)
                if x then
                    local d = (x - playerX) ^ 2 + (y - playerY) ^ 2
                    -- stay with the goal we already lead to unless another one is clearly closer
                    if target.kind == "quest" and zo_abs(x - target.x) < 1 and zo_abs(y - target.y) < 1 then d = d * .6 end
                    if not best or d < best then best, bestX, bestY = d, x, y end
                end
            end
        end
    end
    return bestX, bestY
end

local function FindTarget(playerX, playerY)
    local now = GetFrameTimeMilliseconds()
    local x, y = GetMarker()
    if x then
        target.kind, target.x, target.y, target.seen = "marker", x, y, now
        return true
    end
    x, y = GetQuestGoal(playerX, playerY)
    if x then
        target.kind, target.x, target.y, target.seen = "quest", x, y, now
        return true
    end
    if sv.quest and target.kind == "quest" and now - target.seen < KEEP_TARGET_MS
        and WORLD_MAP_QUEST_BREADCRUMBS and WORLD_MAP_QUEST_BREADCRUMBS:DoesQuestHavePendingTasks(target.questIndex) then
        return true
    end
    target.kind = nil
    return false
end

local function Update(force)
    if not sv.enabled or ZO_WorldMapContainer:IsHidden() or (not sv.minimap and not ZO_WorldMap_IsWorldMapShowing()) then
        return Clear()
    end
    UpdateView()
    if not view.spec then return Clear() end
    local x, y, _, isShown, symbolic = GetMapPlayerPosition("player")
    if not isShown or symbolic then return Clear() end
    x, y = ToZone(x, y)
    if not x or not FindTarget(x, y) then return Clear() end

    local arrived = view.isTown and zo_min(ARRIVED_TOWN, view.w * 38) or ARRIVED
    local minMove = view.isTown and MIN_MOVE_TOWN or MIN_MOVE
    if zo_abs(x - target.x) < arrived and zo_abs(y - target.y) < arrived then
        if target.kind == "marker" then doneZone, doneX, doneY = view.zoneId, target.x, target.y end
        return Clear()
    end
    local sameTarget = hasRoute and lastKind == target.kind and force ~= true and lastTX == target.x and lastTY == target.y
    if sameTarget and zo_abs(x - lastX) < minMove and zo_abs(y - lastY) < minMove then return end
    lastKind = target.kind
    lastX, lastY, lastTX, lastTY = x, y, target.x, target.y
    -- a single building seen from inside has no open ground to cut across
    local shortcuts = sv.shortcuts and not view.spec.localOnly
    if activeData ~= view.spec.data or activeShortcuts ~= shortcuts then
        activeNet = Router.Build(view.spec.data, shortcuts)
        activeData, activeShortcuts = view.spec.data, shortcuts
    end
    -- Keep the line while the player follows it, but let go as soon as there is a better way from here.
    if sameTarget then
        local town = view.isTown
        route, spare = Router.Track(activeNet, route, spare, x, y, target.x, target.y, town and ON_ROUTE_TOWN or ON_ROUTE,
            town and STRAY_TOWN or STRAY, town and BETTER_TOWN or BETTER)
    else
        Router.Find(activeNet, x, y, target.x, target.y, route)
        route.stray = 0
    end
    local size = Router.SIZE
    local step = view.isTown and zo_clamp(view.w * 2.5, .16, CURVE) or CURVE
    Router.Smooth(route, step, view.x * size, view.y * size, (view.x + view.w) * size, (view.y + view.w) * size, path)
    hasRoute = true
    Draw()
end

function RR.Refresh()
    if sv then Update(true) end
end

-----------------------------------------------------------------------------
-- Start
-----------------------------------------------------------------------------
local function PrintInfo()
    UpdateView()
    local mapId = view.mapId
    local x, y, _, isShown = GetMapPlayerPosition("player")
    local wx, wy = GetMapPlayerWaypoint()
    local summary = hasRoute and string.format("%d points, %.0f map units", route.n, route.length) or "none"
    d(string.format("[Road Route] map %d, %s", mapId, tostring(GetMapTileTexture(1))))
    d(string.format("roads here: %s, you: %.4f %.4f (%s), marker: %.4f %.4f",
        view.spec and "yes" or "no", x or 0, y or 0, isShown and "on this map" or "not on this map", wx or 0, wy or 0))
    d(string.format("target: %s, route: %s, shortcuts: %s", hasRoute and target.kind or "none", summary, sv.shortcuts and "on" or "off"))
end

local function OnCommand(text)
    text = zo_strlower(text or "")
    if text == "info" then
        Update(true)
        return PrintInfo()
    elseif text == "shortcuts" then
        sv.shortcuts = not sv.shortcuts
        d("[Road Route] off-road shortcuts " .. (sv.shortcuts and "on" or "off"))
        return Update(true)
    end
    sv.enabled = not sv.enabled
    d("[Road Route] " .. (sv.enabled and "on" or "off"))
    Update(true)
end

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("RoadRoute_SavedVariables", 1, nil, RR.defaults)
    RR.sv = sv

    overlay = wm:CreateControl("RoadRouteOverlay", ZO_WorldMapContainer, CT_CONTROL)
    overlay:SetAnchorFill(ZO_WorldMapContainer)
    overlay:SetHandler("OnRectWidthChanged", Draw) -- zooming

    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function() Update(false) end)
    EVENT_MANAGER:RegisterForUpdate(NAME, UPDATE_MS, Update)
    SLASH_COMMANDS["/roadroute"] = OnCommand
    if RR.CreateSettings then RR.CreateSettings() end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
