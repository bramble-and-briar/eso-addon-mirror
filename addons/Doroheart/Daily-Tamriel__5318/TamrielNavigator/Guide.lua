local TN = TamrielNavigator
local math, table = math, table
local Guide = {}
TN.Guide = Guide
local active, panel, arrow, labels, lastRead, origin, marker
local fresh, rebindPending, restoring, accepting
local nativeFocusId, nativeFocusPending, missingSince, lastFocusCheck
local updateName = "DailyTamrielGuide"
local revision = 0
local dragHeader,lockLabel,finishDrag

-- Preserve the journal/API return values, including nil holes and false.
-- The active quest or map can change while a guide update is queued.
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    return fn(...)
end
local function nativeFocus()
    for slot=1,MAX_JOURNAL_QUESTS or 25 do
        if read(GetTrackedIsAssisted,TRACK_TYPE_QUEST,slot)==true then
            return read(GetJournalQuestId,slot),slot
        end
    end
end
local function finite(x)
    return type(x) == "number" and x == x and math.abs(x) < math.huge
end
local function point(x,y)
    return finite(x) and finite(y) and x > 0 and x < 1 and y > 0 and y < 1
end
local function text(s)
    if type(s) == "string" and s:find("%S") then return TN.DisplayText(s) end
end
local function locationText(s)
    if type(s)~="string" then return nil end
    local formatted=TN.DisplayLocation(s)
    if formatted:find("%S") then return formatted end
end
local function valid(g)
    return TN.Travel.IsPickup(g) or TN.Travel.IsDaily(g) == true
end
local function now()
    return read(GetFrameTimeMilliseconds) or read(GetGameTimeMilliseconds)
end

function Guide.Angle(px,py,x,y,heading)
    if not point(px,py) or not point(x,y) or not finite(heading) then return nil end
    local dx,dy = x-px,y-py
    if dx == 0 and dy == 0 then return nil end
    return ((math.atan2 or math.atan)(-dx,-dy)-heading+math.pi)%(2*math.pi)-math.pi
end

-- Nine slices preserve the corner radius as the journal text changes height.
local function background()
    local uv = {0,.25,.75,1}
    local anchors = {TOPLEFT,TOP,TOPRIGHT,LEFT,CENTER,RIGHT,BOTTOMLEFT,BOTTOM,BOTTOMRIGHT}
    for j=1,3 do
        for i=1,3 do
            local tile = WINDOW_MANAGER:CreateControl(nil,panel,CT_TEXTURE)
            tile:SetTexture("TamrielNavigator/GuidePanel.dds")
            tile:SetTextureCoords(uv[i],uv[i+1],uv[j],uv[j+1])
            local anchor = anchors[(j-1)*3+i]
            tile:SetAnchor(anchor,panel,anchor,0,0)
            if i==2 or j==2 then
                local left,top = i==1 and 0 or 14, j==1 and 0 or 14
                local right,bottom = i==3 and 0 or -14, j==3 and 0 or -14
                tile:ClearAnchors()
                if i==2 and j==2 then
                    tile:SetAnchor(TOPLEFT,panel,TOPLEFT,left,top)
                    tile:SetAnchor(BOTTOMRIGHT,panel,BOTTOMRIGHT,right,bottom)
                elseif i==2 then
                    tile:SetHeight(14)
                    tile:SetAnchor(LEFT,panel,j==1 and TOPLEFT or BOTTOMLEFT,14,j==1 and 7 or -7)
                    tile:SetAnchor(RIGHT,panel,j==1 and TOPRIGHT or BOTTOMRIGHT,-14,j==1 and 7 or -7)
                else
                    tile:SetWidth(14)
                    tile:SetAnchor(TOP,panel,i==1 and TOPLEFT or TOPRIGHT,i==1 and 7 or -7,14)
                    tile:SetAnchor(BOTTOM,panel,i==1 and BOTTOMLEFT or BOTTOMRIGHT,i==1 and 7 or -7,-14)
                end
            else
                tile:SetDimensions(14,14)
            end
        end
    end
end
local function hudLocked()
    return TN.saved and TN.saved.hudLocked==true
end
local function updateHudLock()
    if not lockLabel then return end
    lockLabel:SetText(TN.L(hudLocked() and "guideUnlock" or "guideLock"))
    if hudLocked() then lockLabel:SetColor(1,.83,.44,1) else lockLabel:SetColor(.75,.85,.86,1) end
end
function Guide.ToggleLock()
    if not TN.saved then return false end
    if finishDrag then finishDrag() end
    TN.saved.hudLocked=not hudLocked()
    updateHudLock()
    return TN.saved.hudLocked
end
local function init()
    if panel then return true end
    if not (WINDOW_MANAGER and EVENT_MANAGER and GuiRoot and CT_TEXTURE and CT_LABEL) then return false end
    panel = WINDOW_MANAGER:CreateTopLevelWindow("DailyTamrielGuideHUD")
    panel:SetHidden(true)
    panel:SetMouseEnabled(false)
    panel:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,24,135)
    panel:SetClampedToScreen(true)
    if TN.WindowDrag then TN.WindowDrag.Restore(panel,"hudPosition") end
    background()
    arrow = WINDOW_MANAGER:CreateControl(nil,panel,CT_TEXTURE)
    arrow:SetTexture("TamrielNavigator/GuideArrow.dds")
    arrow:SetAnchor(TOPLEFT,panel,TOPLEFT,9,10)
    arrow:SetDimensions(32,32)
    labels = {}
    for i=1,5 do
        local line = WINDOW_MANAGER:CreateControl(nil,panel,CT_LABEL)
        line:SetFont(i==1 and "ZoFontGameBold" or "ZoFontGame")
        if i==1 then line:SetColor(1,.85,.56,1)
        elseif i==3 then line:SetColor(.76,.86,.91,1)
        elseif i==4 then line:SetColor(.64,.97,.88,1)
        elseif i==5 then line:SetColor(1,.85,.56,1) end
        labels[i] = line
    end
    -- Header drag surface is separate from the lock control and the content.
    dragHeader=WINDOW_MANAGER:CreateControl("DailyTamrielHudDrag",panel,CT_CONTROL or CT_LABEL)
    dragHeader:SetAnchor(TOPLEFT,panel,TOPLEFT,0,0)
    dragHeader:SetAnchor(BOTTOMRIGHT,panel,TOPRIGHT,-92,40)
    if dragHeader.SetDrawLevel then dragHeader:SetDrawLevel(6) end
    if TN.WindowDrag then finishDrag=TN.WindowDrag.Attach(panel,dragHeader,"hudPosition",hudLocked) end
    lockLabel=WINDOW_MANAGER:CreateControl("DailyTamrielHudLock",panel,CT_LABEL)
    lockLabel:SetFont("ZoFontGame")
    lockLabel:SetDimensions(82,23)
    lockLabel:SetAnchor(TOPRIGHT,panel,TOPRIGHT,-8,7)
    if lockLabel.SetHorizontalAlignment and TEXT_ALIGN_CENTER then lockLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER) end
    if lockLabel.SetDrawLevel then lockLabel:SetDrawLevel(7) end
    lockLabel:SetMouseEnabled(true)
    lockLabel:SetHandler("OnMouseUp",function(_,button)
        if button==(MOUSE_BUTTON_INDEX_LEFT or 1) then Guide.ToggleLock() end
    end)
    updateHudLock()
    if panel.SetHandler then panel:SetHandler("OnHide",function() if finishDrag then finishDrag() end end) end
    return true
end

local previous = {}
local function layout(values)
    local screen = read(GuiRoot.GetWidth,GuiRoot) or 1280
    if previous.screen == screen and previous[1]==values[1] and previous[2]==values[2]
        and previous[3]==values[3] and previous[4]==values[4] and previous[5]==values[5] and previous[6]==values[6] and previous.height==GuiRoot:GetHeight() then return end
    local maxWidth=math.max(200,math.min(520,screen-48))
    local width=math.min(388,maxWidth)
    for i,line in ipairs(labels) do
        if line.GetTextWidth then
            line:SetDimensions(0,0)
            line:SetText(TN.DisplayText(values[i==5 and 6 or i]))
            local measured=read(line.GetTextWidth,line)
            if finite(measured) and measured>0 then
                width=math.max(width,math.min(maxWidth,math.ceil(measured)+(i==1 and 152 or i==2 and 60 or 28)))
            end
        end
    end
    previous = values
    previous.screen,previous.height = screen,GuiRoot:GetHeight()
    local y = 9
    for i,line in ipairs(labels) do
        local x = i<=2 and 46 or 14
        line:ClearAnchors()
        line:SetAnchor(TOPLEFT,panel,TOPLEFT,x,y)
        local value=TN.DisplayText(values[i==5 and 6 or i])
        line:SetHidden(i==5 and value=="")
        if i~=5 or value~="" then
            local height = TN.FitText(line,value,width-x-14-(i==1 and 88 or 0))
            line:SetHeight(height)
            y = y + height + (i==2 and 6 or 3)
            if i==2 then y=math.max(48,y) end
        end
    end
    y=y+TN.Access.Hud(panel,width,y,values[5])
    panel:SetDimensions(width,y+7)
end

local function place(g)
    local function joinParts(...)
        local parts,seen={},{}
        for i=1,select("#",...) do
            local value=locationText(select(i,...))
            if value then
                -- Some weekly catalogue entries already contain two levels.
                for part in (value.." / "):gmatch("(.-) / ") do
                    if part~="" and not seen[part] then seen[part]=true;parts[#parts+1]=part end
                end
            end
        end
        return #parts>0 and table.concat(parts," / ") or nil
    end
    local subzone=locationText(read(GetPlayerActiveSubzoneName))
    local currentMap=read(DoesCurrentMapMatchMapForPlayerLocation)==true and locationText(read(GetMapName)) or nil
    local zoneIndex=read(GetUnitZoneIndex,"player")
    local zoneId=finite(zoneIndex) and zoneIndex>0 and read(GetZoneId,zoneIndex)
    local zone=locationText(read(GetZoneNameById,zoneId)) or locationText(read(GetPlayerActiveZoneName)) or locationText(read(GetPlayerLocationName)) or locationText(read(GetUnitZone,"player"))
    local current=joinParts(zone,currentMap,subzone)
    local journal,objective,destination
    local region=locationText(read(GetZoneNameById,g.destinationZoneId or g.zoneId))
    if g.dailySource=="giver" then
        local localMap=locationText(read(GetMapNameById,g.actualMapId or g.mapId))
        destination=joinParts(region,g.destinationZoneName,localMap)
    else
        journal,objective=read(GetJournalQuestLocationInfo,g.journalIndex)
        destination=joinParts(region,g.destinationZoneName or journal,objective)
    end
    local lines = {}
    if current or zone then lines[1] = TN.L("guideCurrentPlace").." · "..(current or zone) end
    if destination then lines[#lines+1] = TN.L("guideDestination").." · "..destination end
    if g.dailySource=="giver" and read(GetCurrentMapId)~=g.mapId then
        local arrival=read(TN.Travel.GetNearestArrival,g)
        if arrival and locationText(arrival.name) then
            lines[#lines+1]=TN.L("nearestWayshrine")..": "..locationText(arrival.name)
        end
    end
    return table.concat(lines,"\n")
end

local function objective(g,extra)
    if g.dailySource=="giver" then
        local state = g.availability=="confirmed" and "confirmedPickup" or "possiblePickup"
        local label, stage = TN.L(state), TN.L("pickup")
        if not label or label==state then
            label = TN.L(g.availability=="confirmed" and "pickupConfirmed" or "pickupPossible")
        elseif stage and stage~="pickup" then
            label = stage.." · "..label
        end
        return text(g.detail) and (label.."\n"..g.detail) or label
    end
    local _,_,step,_,override = read(GetJournalQuestInfo,g.journalIndex)
    local stage = g.turnIn and TN.L("turnIn") or text(override) or text(step)
    local body = text(g.detail) or ""
    if not g.turnIn and finite(g.progress) and finite(g.maxProgress) and g.maxProgress>0
        and g.progress>=0 and g.progress<=g.maxProgress then
        local counter = tostring(g.progress).."/"..tostring(g.maxProgress)
        if not body:gsub("%s+",""):find(counter,1,true) then
            body = body=="" and counter or (body.." ("..counter..")")
        end
    end
    if text(extra) and not body:find(extra,1,true) and extra~=stage then
        body = body=="" and extra or (extra.."\n"..body)
    end
    if stage and not body:find(stage,1,true) then
        body = body=="" and stage or (stage.."\n"..body)
    end
    return text(body) or TN.L("tracking")
end

local function native(g,map,fl,count)
    if not origin or not map or origin.mapId~=map or not finite(count) then return end
    local x,y,m,f=g.x,g.y,g.mapId,g.floor
    local cross=g.crossMapHint
    if not cross and g.dailySource=="giver" and TN.ParentMap then
        cross=TN.ParentMap.Bearing(origin,g)
    end
    if cross and cross.map==map then
        local h=cross
        local r={angle=Guide.Angle(h.px,h.py,h.x,h.y,read(GetPlayerCameraHeading)),approximate="crossMap"}
        if point(h.proxyX,h.proxyY) then
            r.target={x=h.proxyX,y=h.proxyY,mapId=map,zoneId=origin.zoneId,floor=origin.floor}
            r.forceBearing=true
        end
        return r
    end
    if g.dailySource=="giver" then
        if g.zoneId~=origin.zoneId or count<0 or count%1~=0 then return end
        if count>1 and (not f or f~=fl or f~=origin.floor) then return end
        if f and f~=fl then return end
        if count==1 and not f then f=origin.floor end
    elseif g.transition then
        x,y,m,f = g.nextX,g.nextY,g.nextMapId,g.nextFloor
    elseif (g.confidence~="native" and g.confidence~="mapHint" and g.confidence~="compass" and g.confidence~="remembered")
        or g.zoneId~=origin.zoneId then return end
    if m~=map or not point(x,y) then return end
    if count>1 then
        if not finite(fl) or not finite(f) or f<1 or fl<1 or f>count or fl>count then return end
        if fl~=f then return {level=f>fl and "above" or "below", otherFloor=true} end
    end
    if f~=origin.floor or (f and f~=fl) then return end
    local px,py,_,shown,symbolic = read(GetMapPlayerPosition,"player")
    if not point(px,py) or shown~=true or symbolic~=false then return end
    local dx,dy = x-px,y-py
    local d = math.sqrt(dx*dx+dy*dy)
    local radius = g.dailySource=="giver" and 0 or (g.transition and g.nextAreaRadius or not g.transition and g.areaRadius) or 0
    if not finite(radius) or radius<0 or radius>1 then return end
    local start = {mapId=m,zoneId=origin.zoneId,floor=f,x=px,y=py}
    local target = {mapId=m,zoneId=origin.zoneId,floor=f,x=x,y=y}
    local meters = read(TN.Travel.MetricDistance,start,target)
    if finite(meters) and d>0 then meters = meters*math.max(0,1-radius/d) end
    local approximate=g.approximateLocation
    if approximate=="mapHint" then meters=nil end
    return {angle=Guide.Angle(px,py,x,y,read(GetPlayerCameraHeading)),meters=meters,
        transition=g.transition,inside=radius>0 and d<=radius,target=target,area=radius>0,
        approximate=approximate,level=g.compassLevel,
        forceBearing=approximate=="compass" and (g.compassLevel=="above" or g.compassLevel=="below") or nil}
end
-- Only player position and native quest map pins are used. Never query NPC,
-- target or enemy coordinates, and never reconstruct a dungeon world marker.
local function createMarker()
    local world = WINDOW_MANAGER:CreateTopLevelWindow("DailyTamrielWorld")
    world:SetHidden(true)
    world:SetAnchorFill(GuiRoot)
    world:SetMouseEnabled(false)
    local function layer(file)
        local c=WINDOW_MANAGER:CreateControl(nil,world,CT_TEXTURE)
        c:SetTexture("TamrielNavigator/"..file..".dds")
        c:Create3DRenderSpace()
        c:Set3DRenderSpaceUsesDepthBuffer(true)
        return c
    end
    return {root=world,ring=layer("GuideHalo"),triangle=layer("GuideCrest")}
end
local function draw(g,r,t)
    if not TN.CanDrawWorldMarkers() or not r or r.approximate or not WorldPositionToGuiRender3DPosition then return false end
    if g.dailySource=="giver" then
        if not text(g.giverName) or g.approximatePickup or g.actualMapId~=g.mapId then return false end
    elseif read(GetTrackedIsAssisted,TRACK_TYPE_QUEST,g.journalIndex)~=true then return false end
    local pos
    if not r.area and not r.otherFloor and r.target and TN.Ground and TN.Ground.ProjectTarget then
        pos=read(TN.Ground.ProjectTarget,r.target)
    end
    if not pos then return false end
    local heading = read(GetPlayerCameraHeading)
    if not finite(heading) then return false end
    local x,y,z = WorldPositionToGuiRender3DPosition(pos.x,pos.y,pos.z)
    if not finite(x) or not finite(y) or not finite(z) then return false end
    marker = marker or createMarker()
    marker.ring:Set3DRenderSpaceOrigin(x,y+.04,z)
    marker.ring:Set3DRenderSpaceOrientation(math.pi/2,0,0)
    marker.ring:Set3DLocalDimensions(2.4,2.4)
    marker.triangle:Set3DRenderSpaceOrigin(x,y+2.45,z)
    marker.triangle:Set3DRenderSpaceOrientation(0,heading,0)
    marker.triangle:Set3DLocalDimensions(.68,.68)
    marker.root:SetHidden(false)
    return true,true
end
local function hide()
    if TN.Ground then TN.Ground.Hide() end
    if panel then panel:SetHidden(true) end
    if marker then marker.root:SetHidden(true) end
end
local function status(r)
    if not r then return TN.L("guideNoPosition") end
    local level = r.level=="above" and TN.L("guideAbove") or r.level=="below" and TN.L("guideBelow")
    local far = finite(r.meters) and r.meters>=1
    local d = far and TN.L("guideMeters",math.floor(r.meters+.5))
    if level then return d and not r.otherFloor and (level.." · "..d) or level end
    if r.transition then return TN.L("guideTransition").." · "..(d or (finite(r.meters) and TN.L("guideNearby") or TN.L("distancePending"))) end
    if r.inside then return TN.L("guideInArea") end
    if d then return d end
    if finite(r.meters) then return TN.L("guideNearby") end
    return TN.L("distancePending")
end

local running,activated,waiting=false,false,false
local updateToken
local function releaseUpdate()
    local registered=running or updateToken
    running,updateToken=false,nil
    if registered then EVENT_MANAGER:UnregisterForUpdate(updateName) end
end
local function ensureUpdate()
    if running then return true end
    if updateToken then return false end
    if not restoring then
        running=TN.TryRegister(EVENT_MANAGER.RegisterForUpdate,updateName,150,Guide.Tick,"guide.update")
        return running
    end
    -- ESO may queue registrations made inside zo_callLater until the end of
    -- the frame. A false/nil return in that context is not conclusive.
    -- Confirm the actual callback instead, without resetting its timer.
    local ticket={}
    updateToken=ticket
    zo_callLater(function()
        if updateToken==ticket and not running then
            releaseUpdate()
            TN.NoteFailure("guide.update")
        end
    end,400)
    local accepted=EVENT_MANAGER:RegisterForUpdate(updateName,150,function()
        if updateToken~=ticket then return end
        running=true
        Guide.Tick()
    end)
    if accepted==true then running=true;return true end
    return false
end
-- Teardown during loading is not a user stop. Only Stop clears the route.
local function clearGuide()
    revision=revision+1
    missingSince=nil
    active,origin,lastRead,restoring,accepting=nil,nil,nil,nil,nil
    nativeFocusId,nativeFocusPending,lastFocusCheck=nil,nil,nil
    fresh,rebindPending,waiting=false,nil,false
    hide()
end
-- Keep the user's session intent even when the current quest is finished.
-- Idle has no coordinate target and never draws an arrow.
local function enterWaiting()
    clearGuide()
    waiting=true
    nativeFocusId=nativeFocus()
    if TN.saved then
        TN.saved.routeHudActive=true
        TN.saved.routeTarget=nil
    end
    Guide.Tick()
end
-- An individual quest is not the whole route: skip or deselection leaves
-- the session armed just like a completed or abandoned journal quest.
function Guide.WaitForNext()
    if not active and not waiting then return false end
    enterWaiting()
    return true
end
function Guide.OnPlayerDeactivated()
    activated=false
    clearGuide()
    releaseUpdate()
end
function Guide.Stop()
    if TN.saved then
        TN.saved.routeHudActive=false
        TN.saved.routeTarget=nil
    end
    clearGuide()
    releaseUpdate()
end

-- Only reconcile the hidden game map when gameplay is visible. Never alter
-- an open world map, a loading screen, a waypoint, or the selected quest.
local function syncPlayerMap()
    if not (SCENE_MANAGER and SCENE_MANAGER.IsShowing) then return end
    if not (read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hud")==true
        or read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hudui")==true) then return end
    if read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"worldMap")==true
        or read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"gamepad_worldMap")==true
        or read(ZO_WorldMap_IsWorldMapShowing)==true
        or (WORLD_MAP_SCENE and read(WORLD_MAP_SCENE.IsShowing,WORLD_MAP_SCENE)==true)
        or (GAMEPAD_WORLD_MAP_SCENE and read(GAMEPAD_WORLD_MAP_SCENE.IsShowing,GAMEPAD_WORLD_MAP_SCENE)==true) then return end
    if read(DoesCurrentMapMatchMapForPlayerLocation)==false then
        read(SetMapToPlayerLocation)
    end
end

local function refresh()
    syncPlayerMap()
    local s = read(TN.Data.Snapshot)
    origin=nil
    if not s or type(s.goals)~="table" then missingSince=nil;return false end
    local pickup = active.dailySource=="giver"
    for _,g in ipairs(s.goals) do
        -- A representative quest can belong to several boards. Match the giver itself.
        local same = pickup and g.dailySource=="giver" and g.id==active.id
        if not pickup then same=g.dailySource=="journal" and g.questId==active.questId end
        if same and valid(g) then
            missingSince=nil
            local moved=not pickup and active.journalIndex~=g.journalIndex
            active,origin=g,s.origin
            active.rewardText=TN.Rewards.Describe(active)
            if not pickup and (moved or rebindPending) then
                -- Recover missing focus after activation/slot changes, but never
                -- overwrite a different valid native selection. The tracking
                -- event will adopt eligible daily quests independently.
                local focused=nativeFocus()
                if finite(focused) and focused>0 and focused~=g.questId
                    and (not moved or focused==nativeFocusId or nativeFocusPending) then
                    rebindPending=false
                    Guide.NativeTrackingChanged()
                else
                    rebindPending=not read(TN.Travel.Navigate,g)
                end
            end
            return true
        end
    end
    -- Count only complete, playable journal reads. A loading screen, a
    -- failed API call or a still-present ID is not proof of removal.
    if not pickup and not accepting and read(IsPlayerActivated)==true then
        local absent=true
        for slot=1,MAX_JOURNAL_QUESTS do
            local occupied=read(IsValidQuestIndex,slot)
            if occupied~=false then
                local id=occupied and read(GetJournalQuestId,slot)
                if not finite(id) or id<=0 or id==active.questId then absent=false;break end
            end
        end
        local t=now()
        if not absent or not t then missingSince=nil
        elseif not missingSince or t<missingSince then missingSince=t
        elseif t-missingSince>=4000 then
            Guide.Completed(false,active.journalIndex,active.questId)
        end
    else missingSince=nil end
    return false
end
function Guide.JournalUpdated()
    if active and active.dailySource=="journal" then
        lastRead,origin,fresh=nil,nil,false
    end
end
function Guide.OnPlayerActivated()
    activated=true
    if waiting then Guide.Tick();return true end
    if not active then return Guide.Restore() end
    lastRead,origin=nil,nil
    fresh=false
    rebindPending=active.dailySource~="giver"
    if TN.Ground then TN.Ground.Hide() end
    if marker then marker.root:SetHidden(true) end
    if arrow then arrow:SetHidden(true) end
    Guide.Tick()
end

function Guide.Tick()
    -- EVENT_TRACKING_UPDATE can precede the engine's final assisted state.
    -- Observe the actual native focus at a bounded interval, including while
    -- the map is open. Do not treat a temporarily invalid/reused slot as a
    -- manual selection and never restore the old focus over a known one.
    if (waiting or active and valid(active)) and not rebindPending and not accepting and not restoring then
        local t=now()
        if t and (not lastFocusCheck or t<lastFocusCheck or t-lastFocusCheck>=300) then
            lastFocusCheck=t
            local id=nativeFocus()
            if id~=nativeFocusId then Guide.NativeTrackingChanged() end
        end
    end
    if not active then
        if not waiting then return end
        if SCENE_MANAGER and SCENE_MANAGER.IsShowing and not SCENE_MANAGER:IsShowing("hud")
            and not SCENE_MANAGER:IsShowing("hudui") then hide();return end
        if init() then
            arrow:SetHidden(true)
            layout({"Daily Tamriel",TN.L("guideWaitingNext"),"","",""})
            panel:SetHidden(false)
        end
        return
    end
    -- Loading screens and interactions may hide the HUD for several seconds.
    -- Do not expire the selected ID: removal/abandon events handle true deletion.
    if SCENE_MANAGER and SCENE_MANAGER.IsShowing and not SCENE_MANAGER:IsShowing("hud")
        and not SCENE_MANAGER:IsShowing("hudui") then
        hide();lastRead=nil;fresh=false;missingSince=nil
        -- Showing a menu/map is not a lost journal slot or player activation.
        -- The player may explicitly select a different quest on the map.
        return
    end
    local t = now()
    if not valid(active) then
        fresh=false
        if active.dailySource~="giver" then rebindPending=true end
    end
    if not lastRead or not t or t<lastRead or t-lastRead>=800 then
        lastRead=t
        fresh=refresh()
        if not active then return end
    end
    if TN.Access.Blocked(active) then
        arrow:SetHidden(true)
        TN.Ground.Hide()
        if marker then marker.root:SetHidden(true) end
        layout({text(active.title) or "Daily Tamriel",TN.L("accessBlocked"),"", "",TN.Access.Text(active.access)})
        panel:SetHidden(false)
        return
    end
    if not valid(active) then
        -- Journal slot is temporarily unavailable (or was renumbered).
        -- Keep the previous display text without querying a potentially unrelated slot.
        arrow:SetHidden(true)
        if TN.Ground then TN.Ground.Hide() end
        if marker then marker.root:SetHidden(true) end
        layout({text(active.title) or "Daily Tamriel",text(active.detail) or "",
            locationText(read(GetPlayerLocationName)) or locationText(read(GetPlayerActiveZoneName)) or "",
            TN.L("guidePending")})
        panel:SetHidden(false)
        return
    end
    local g = active
    local r
    if fresh and read(DoesCurrentMapMatchMapForPlayerLocation)==true then
        local map = read(GetCurrentMapId)
        local fl,count = read(GetMapFloorInfo)
        if finite(map) and map>0 then
            r=native(g,map,fl,count)
        end
    end
    local shown = r and not r.inside and not r.otherFloor and finite(r.angle)
        and (not finite(r.meters) or r.meters>=1)
    arrow:SetHidden(not shown)
    if shown then arrow:SetTextureRotation(r.angle) end
    -- A 2D catalog record never supplies an NPC height, even at zero distance.
    local safeGround=r and (not r.approximate or (r.approximate=="compass" and not r.level) or r.forceBearing) and r or nil
    local groundDrawn=TN.Ground.Draw(g,safeGround,t)
    local drawn,approximate=draw(g,r,t)
    if not drawn then
        if marker then marker.root:SetHidden(true) end
    end
    local remote = not r and g.dailySource=="giver" and g.mapId and read(GetCurrentMapId)~=g.mapId
    local info = remote and TN.L("guideOtherMap") or (not fresh and TN.L("guidePending")) or status(r)
    if groundDrawn then
        local groundMode=TN.Ground.Mode and TN.Ground.Mode()
        local key=groundMode=="learned" and "guideGroundLearned"
            or groundMode=="partial" and "guideGroundPartial" or "guideGroundApproximate"
        info=info.." · "..TN.L(key)
    elseif not remote and not drawn and not (r and r.approximate) then
        info=info.." · "..TN.L(TN.CanDrawWorldMarkers() and "guideWorldMarkerUnavailable" or "guideScreenOnly")
    end
    if r and r.approximate then
        local key=r.approximate=="compass" and "guideCompassHint" or r.approximate=="crossMap" and "guideBetweenMaps" or "guideMapHint"
        info=info.." · "..TN.L(key)
    end
    if approximate then info=info.." · "..TN.L("guideApproxMarker") end
    layout({text(g.title) or "Daily Tamriel",objective(g,r and r.extra),place(g),info,TN.Access.Text(g.access),g.rewardText or TN.L("guideRewardUnknown")})
    panel:SetHidden(false)
end

function Guide.Start(goal)
    if TN.Access.Blocked(goal) or not valid(goal) or not init() then return false end
    if not ensureUpdate() then return false end
    clearGuide()
    active,rebindPending=goal,nil
    nativeFocusId=nativeFocus()
    if TN.saved then
        local target={source=goal.dailySource,id=goal.id,questId=goal.questId,period=goal.period}
        if goal.dailySource=="giver" then
            target.questIds={}
            for _,id in ipairs(goal.questIds or {}) do target.questIds[#target.questIds+1]=id end
            target.allQuestIds={}
            for _,id in ipairs(goal.allQuestIds or goal.questIds or {}) do target.allQuestIds[#target.allQuestIds+1]=id end
        end
        TN.saved.routeTarget=target
        TN.saved.routeHudActive=true
    end
    Guide.Tick()
    return true
end
function Guide.Current() return active end
function Guide.ApplySelection(goal)
    if not active or not valid(goal) then return end
    active=goal
    if TN.saved and TN.saved.routeTarget then
        local target=TN.saved.routeTarget
        target.questId,target.period=goal.questId,goal.period
        if goal.dailySource=="giver" then
            target.questIds={};target.allQuestIds={}
            for _,id in ipairs(goal.questIds or {}) do target.questIds[#target.questIds+1]=id end
            for _,id in ipairs(goal.allQuestIds or goal.questIds or {}) do target.allQuestIds[#target.allQuestIds+1]=id end
        end
    end
    lastRead=nil
    Guide.Tick()
end

-- Rebind only a per-character stable ID, never a saved slot, point or title.
-- Old saves used the presence of routeTarget to represent an active HUD.
function Guide.Restore()
    local saved=TN.saved
    if active or waiting or restoring or not saved or saved.routeHudActive==false then return false end
    if not activated and read(IsPlayerActivated)~=true then return false end
    local target=saved.routeTarget
    local resumeWaiting=target==nil and saved.routeHudActive==true
    if not resumeWaiting and type(target)~="table" then return false end
    if not resumeWaiting and ((target.source~="journal" and target.source~="giver")
        or not finite(target.questId) or target.questId<=0 or target.questId%1~=0
        or (target.source=="giver" and (type(target.id)~="string" or not target.id:match("^giver:")))
        or (target.questIds~=nil and type(target.questIds)~="table")
        or (target.allQuestIds~=nil and type(target.allQuestIds)~="table")) then
        Guide.Stop()
        return false
    end
    local ticket={}
    restoring=ticket
    local function attempt(n)
        if restoring~=ticket then return end
        if active or saved~=TN.saved or saved.routeTarget~=target or saved.routeHudActive==false then
            restoring=nil
            return
        end
        -- Cutscenes, loading screens and menus must not consume journal retries.
        if not (read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hud")
            or read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hudui")) then
            zo_callLater(function() attempt(n) end,800)
            return
        end
        syncPlayerMap()
        if resumeWaiting then
            if init() and ensureUpdate() then
                TN.lastOptions=TN.lastOptions or {unlimited=true,includePossible=saved.includePossible==true}
                enterWaiting()
                if TN.Advance then TN.Advance() end
            elseif n<12 then zo_callLater(function() attempt(n+1) end,500)
            else clearGuide();releaseUpdate() end
            return
        end
        local snapshot=read(TN.Data.Snapshot)
        local chosen,accepted,count,migrated,matched
        for _,g in ipairs(snapshot and snapshot.goals or {}) do
            if target.source=="journal" and g.dailySource=="journal" and g.questId==target.questId then chosen=g;break end
            if target.source=="giver" then
                if g.dailySource=="giver" then
                    if g.id==target.id then chosen=g end
                    local matches=false
                    for _,oldId in ipairs(target.questIds or {}) do
                        for _,id in ipairs(g.questIds or {}) do
                            if id==oldId then matches=true;break end
                        end
                        if matches then break end
                    end
                    if matches then migrated=g;matched=(matched or 0)+1 end
                end
                if g.dailySource=="journal" then
                    for _,id in ipairs(target.questIds or {}) do
                        if g.questId==id then accepted=g;count=(count or 0)+1;break end
                    end
                end
            end
        end
        if not chosen and matched==1 then chosen=migrated end
        if count==1 then chosen=accepted end
        -- A focus set in the native quest journal before reload must be
        -- respected. If the saved goal was only a pickup, already accepted
        -- selected quests take priority even before a fresh acceptance event.
        local preferred=TN.PreferredJournal(snapshot,nil,target.source~="giver")
        if preferred then chosen=preferred end
        TN.lastOptions=TN.lastOptions or {unlimited=true,includePossible=saved.includePossible==true}
        local blocked=TN.Access.Blocked(chosen)
        if chosen and not blocked and valid(chosen) and TN.Navigate(chosen) then return end
        if restoring~=ticket then return end
        local ids=target.allQuestIds or target.questIds or {target.questId}
        local selected=TN.GoalSelected({kind="daily",dailySource=target.source,questIds=ids,questId=target.questId})
        local skipped=TN.Data.IsSkipped({dailySource=target.source,questId=target.questId,
            questIds=ids,id=target.id,period=target.period})
        local unavailable=blocked or not selected or skipped or TN.Data.IsCompleted(target)
        if not unavailable and n<12 then
            zo_callLater(function() attempt(n+1) end,500)
            return
        end
        -- If the snapshot failed or the same valid target could not start,
        -- stop cleanly rather than focusing an unrelated quest after an API fault.
        if chosen and not unavailable then
            -- A temporary updater/API failure is not an explicit user stop.
            -- Leave the selected stable target saved for the next activation.
            clearGuide()
            releaseUpdate()
        elseif snapshot then
            -- Acquire the updater while the deferred restore ticket is alive;
            -- advancing from this timer otherwise hits the same queued API.
            if not ensureUpdate() then
                if n<12 then zo_callLater(function() attempt(n+1) end,500)
                else clearGuide();releaseUpdate() end
                return
            end
            if TN.Data.IsCompleted(target) then
                enterWaiting()
                TN.Advance(target.questId)
            else
                clearGuide()
                if not TN.Advance(target.questId) then Guide.Stop() end
            end
        else
            Guide.Stop()
        end
    end
    -- Let all activation listeners finish before reading journal and map data.
    zo_callLater(function() attempt(1) end,100)
    return true
end

-- Follow explicit changes in the game's assisted journal focus while a
-- route is active. Ignore our own focus calls, unchanged events, non-daily
-- quests, stale slots and disabled navigation.
function Guide.NativeTrackingChanged()
    if (not active and not waiting) or restoring or nativeFocusPending then return end
    local ticket,epoch={},revision
    nativeFocusPending=ticket
    zo_callLater(function()
        if nativeFocusPending~=ticket or revision~=epoch then return end
        nativeFocusPending=nil
        if (not active and not waiting) or accepting or restoring then return end
        local id,slot=nativeFocus()
        if id==nativeFocusId then return end
        nativeFocusId=id
        if not finite(id) or id<=0 or not slot then return end
        local snapshot=read(TN.Data.Snapshot)
        local g=TN.PreferredJournal(snapshot,nil,true)
        if g and g.questId==id and g.journalIndex==slot
            and (not active or active.dailySource~="journal" or active.questId~=id) then TN.Navigate(g) end
    end,200)
end
local function offeredBy(g,id)
    for _,candidate in ipairs(g.questIds) do
        if candidate==id then return true end
    end
    return false
end

-- EVENT_QUEST_ADDED supplies a journal index. Resolve its numeric ID via the
-- journal and never match a localized title or just the representative quest.
function Guide.QuestAdded(slot,id)
    if not finite(slot) or slot<=0 or slot%1~=0 or (not active and not waiting) then return false end
    -- An explicitly accepted repeatable has priority over the automatic
    -- plan, even if a different journal quest or pickup is already tracked.
    local ticket, epoch = {}, revision
    accepting=ticket
    local function finish()
        if accepting==ticket then accepting=nil end
        return false
    end
    local function resolve(attempt)
        if accepting~=ticket or revision~=epoch or (not active and not waiting) then return finish() end
        local live=read(GetJournalQuestId,slot)
        if finite(live) and live>0 then
            if id and id>0 and id~=live then return finish() end
            id=live
            if active and active.dailySource=="journal" and active.questId==live and active.journalIndex==slot then
                finish();return true
            end
            local s=read(TN.Data.Snapshot)
            for _,goal in ipairs(s and s.goals or {}) do
                if goal.journalIndex==slot and goal.questId==live and TN.Travel.IsDaily(goal) then
                    if TN.Navigate(goal) then finish();return true end
                end
            end
            -- Preserve intentional exclusions; do not route an unselected
            -- variant just because the user accepted it at the same board.
            if TN.Travel.IsPickup(active) and TN.IsSelected and not TN.IsSelected(live) then
                for _,qid in ipairs(active.allQuestIds or {}) do
                    if live==qid then
                        enterWaiting()
                        local nextEpoch=revision
                        zo_callLater(function()
                            if revision==nextEpoch and waiting and not active then TN.Advance(live) end
                        end,500)
                        return true
                    end
                end
            end
            if TN.IsSelected and not TN.IsSelected(live) then return finish() end
        end
        -- The journal may be populated after EVENT_QUEST_ADDED.
        if attempt<6 then zo_callLater(function() resolve(attempt+1) end,300)
        else return finish() end
        return false
    end
    return resolve(1)
end

function Guide.Completed(completed,slot,id)
    if not active or not active.journalIndex then return end
    if finite(id) and id>0 then
        if id~=active.questId then return end
    elseif slot~=active.journalIndex then return end
    local previous = active.questId
    -- A removed quest (turned in OR abandoned) ends only its own target,
    -- never the route. Data.MarkCompleted already validates completion.
    -- Do not unregister a healthy updater before advancing from zo_callLater.
    -- Stay armed if no other eligible quest is available.
    enterWaiting()
    local ticket = revision
    local function nextDaily()
        if revision~=ticket or active then return end
        if accepting then zo_callLater(nextDaily,300);return end
        if TN.Advance then TN.Advance(previous);return end
        local plan,snapshot = TN.Refresh(TN.lastOptions or TN.defaults)
        local function eligible(g)
            if TN.Travel.IsPickup(g) then
                return (g.availability=="confirmed" or (TN.lastOptions and TN.lastOptions.includePossible==true)) and not offeredBy(g,previous)
            end
            return g and g.questId~=previous and TN.Travel.IsDaily(g)
        end
        for _,step in ipairs(plan.steps or {}) do
            if eligible(step.goal) and TN.Navigate(step.goal) then return end
        end
        for _,g in ipairs(snapshot.goals or {}) do
            if g.dailySource~="giver" and eligible(g) and TN.Navigate(g) then return end
        end
    end
    if type(zo_callLater)=="function" then zo_callLater(nextDaily,500) else nextDaily() end
end
