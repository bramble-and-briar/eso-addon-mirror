-- Daily Tamriel: stand-alone, animated, depth-tested ground arrows.
-- Follow the local graph of recently observed traversed roads when possible.
-- Else show only a short straight bearing at the player's measured height;
-- the client provides no terrain/collision query ahead. Never claim that
-- fallback is a route or verified height beyond the player's ground contact.
local TN = TamrielNavigator
local math = math
local Ground = {}
TN.Ground = Ground

local root, controls = nil, {}
local state, routeCache, mode, scheduled, lastMotion=nil,nil,nil,false,nil
local movement,lastSearchAt=0,nil
local history,nextHistory={},{}
local UPDATE="DailyTamrielGroundFrame"
local updateTicket
local alphas, sessionColor = {}, nil
local sessionEnabled = true
local DEFAULT_R, DEFAULT_G, DEFAULT_B = 1, .77, .25
local MAX_MARKERS, FRAME_MS = 16, 16
local SPACING, FLOW = 150, .105 -- centimeters; 1.05m/s forward flow
local LOOKAHEAD, BEARING = 2400, 800
local REPLAN_MS, STALE_MS = 500, 450
Ground.Limits={markers=MAX_MARKERS,frameMs=FRAME_MS,replanMs=REPLAN_MS}

-- API reads are protected because map and 3D-control state can disappear
-- between frames; report failures without writing per-frame chat.
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    return fn(...)
end
local function finite(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge
end
local function validColor(r,g,b)
    return finite(r) and finite(g) and finite(b)
        and r>=0 and r<=1 and g>=0 and g<=1 and b>=0 and b<=1
end
function Ground.GetColor()
    local c=sessionColor
    if type(TN.saved)=="table" then c=TN.saved.groundColor end
    if type(c)=="table" then
        local r,g,b=c.r or c[1],c.g or c[2],c.b or c[3]
        if validColor(r,g,b) then return r,g,b end
    end
    return DEFAULT_R,DEFAULT_G,DEFAULT_B
end
function Ground.SetColor(r,g,b)
    if not validColor(r,g,b) then return false end
    local c={r=r,g=g,b=b}
    sessionColor=c
    if type(TN.saved)=="table" then TN.saved.groundColor=c end
    -- Recolor an already visible arrow immediately, retaining per-arrow
    -- transparency (the close arrow is stronger, distant arrows fade).
    for i,control in ipairs(controls) do
        if alphas[i] then read(control.SetColor,control,r,g,b,alphas[i]) end
    end
    return true
end
local function point(x,y)
    return finite(x) and finite(y) and x>0 and x<1 and y>0 and y<1
end
local function delta(ax,az,bx,bz)
    local x,z=ax-bx,az-bz
    return math.sqrt(x*x+z*z)
end
local function hideMarkers()
    if root then read(root.SetHidden,root,true) end
    for _,c in ipairs(controls) do read(c.SetHidden,c,true) end
end
function Ground.Hide()
    hideMarkers()
    local hadRoute=state~=nil
    state,routeCache,mode,lastMotion=nil,nil,nil,nil
    movement=0
    history,nextHistory={},{}
    if scheduled or updateTicket then
        scheduled,updateTicket=false,nil
        read(EVENT_MANAGER.UnregisterForUpdate,EVENT_MANAGER,UPDATE)
    end
    if hadRoute and TN.RoadGraph then TN.RoadGraph.Break() end
end
function Ground.Mode() return mode end

function Ground.IsEnabled()
    if type(TN.saved)=="table" then
        local v=TN.saved.groundEnabled
        if type(v)=="boolean" then return v end
        -- Allow older or developmental settings without changing them.
        if type(TN.saved.groundArrows)=="boolean" then return TN.saved.groundArrows end
        return true
    end
    return sessionEnabled
end
function Ground.SetEnabled(enabled)
    if type(enabled)~="boolean" then return false end
    sessionEnabled=enabled
    if type(TN.saved)=="table" then TN.saved.groundEnabled=enabled end
    -- Do not affect the separate on-screen arrow or automatic route.
    if not enabled then
        Ground.Hide()
        if Ground.StopRecording then Ground.StopRecording() end
    elseif Ground.StartRecording then Ground.StartRecording() end
    return true
end

-- No other add-on controls visibility. The user's own ground-arrow
-- switch is the only explicit override.
local function grounded()
    -- IsUnitInAir / IsUnitFalling are documented ESO APIs (introduced in U25).
    -- Never infer a ground height from a falling, swimming or airborne avatar.
    return read(IsUnitDead,"player")==false
        and read(IsUnitSwimming,"player")==false
        and read(IsUnitInAir,"player")==false
        and read(IsUnitFalling,"player")==false
end

-- Both ESO coordinate API pairs can represent the same map with different
-- offsets. Calibrate only when the projected player position agrees with the
-- native map pin, verify both axes and the round-trip to the target.
local function projectDelta(fn,zone,x,y,z,px,py,target)
    local function proj(X,Y,Z)
        local U,V = read(fn,zone,X,Y,Z)
        if finite(U) and finite(V) then return U,V end
    end
    local u,v=proj(x,y,z)
    if not point(u,v) then return end
    local offset=500 -- centimeter units, a 5 m local calibration
    local ax,ay=proj(x+offset,y,z)
    local bx,by=proj(x-offset,y,z)
    local cx,cy=proj(x,y,z+offset)
    local dx,dy=proj(x,y,z-offset)
    if not (ax and bx and cx and dx) then return end
    local j11,j21=(ax-bx)/(2*offset),(ay-by)/(2*offset)
    local j12,j22=(cx-dx)/(2*offset),(cy-dy)/(2*offset)
    local det = j11*j22-j12*j21
    local norm = j11*j11+j12*j12+j21*j21+j22*j22
    if not finite(det) or not finite(norm) or norm<=0 or math.abs(det)<norm*0.025 then return end
    local function inv(U,V)
        return ( j22*U-j12*V)/det,(-j21*U+j11*V)/det
    end
    -- Reject asymmetric/clamped samples (not an affine projection locally).
    local axerr,azerr=inv((ax+bx)/2-u,(ay+by)/2-v)
    local cxerr,czerr=inv((cx+dx)/2-u,(cy+dy)/2-v)
    if not finite(axerr) or not finite(azerr) or not finite(cxerr) or not finite(czerr)
        or delta(axerr,azerr,0,0)>40 or delta(cxerr,czerr,0,0)>40 then return end
    local maperrX,maperrZ=inv(px-u,py-v)
    if not finite(maperrX) or not finite(maperrZ) or delta(maperrX,maperrZ,0,0)>180 then return end
    local wx,wz=inv(target.x-u,target.y-v)
    if not finite(wx) or not finite(wz) then return end
    local distance=delta(wx,wz,0,0)
    if distance<125 or distance>3000000 then return end
    local checkX,checkY=proj(x+wx,y,z+wz)
    if not point(checkX,checkY) then return end
    local errX,errZ=inv(checkX-target.x,checkY-target.y)
    if not finite(errX) or not finite(errZ) or delta(errX,errZ,0,0)>180 then return end
    return wx,wz,distance
end

local function direction(target)
    if type(target)~="table" or not point(target.x,target.y)
        or read(DoesCurrentMapMatchMapForPlayerLocation)~=true
        or read(GetCurrentMapId)~=target.mapId then return end
    local floor,count = read(GetMapFloorInfo)
    if not finite(count) or count<0 then return end
    if count>1 and (target.floor==nil or target.floor~=floor) then return end
    if target.floor~=nil and floor~=target.floor then return end
    local zone,x,y,z = read(GetUnitRawWorldPosition,"player")
    if not finite(zone) or zone<=0 or zone~=target.zoneId
        or not finite(x) or not finite(y) or not finite(z)
        or (x==0 and z==0) then return end
    local px,py,_,shown,symbolic = read(GetMapPlayerPosition,"player")
    if shown~=true or symbolic~=false or not point(px,py) then return end
    local wx,wz,distance=projectDelta(GetRawNormalizedWorldPosition,zone,x,y,z,px,py,target)
    if not wx then
        -- Some city submaps (e.g. Vastyr) return a raw normalized point
        -- outside the map, while the paired ordinary world API agrees with
        -- GetMapPlayerPosition. Project the horizontal displacement only;
        -- retain the raw player origin used by rendering and the road graph.
        local wzid,worldX,worldY,worldZ=read(GetUnitWorldPosition,"player")
        if wzid~=zone or not finite(worldX) or not finite(worldY) or not finite(worldZ) then return end
        wx,wz,distance=projectDelta(GetNormalizedWorldPosition,zone,worldX,worldY,worldZ,px,py,target)
        if not wx then return end
    end
    return {map=target.mapId,zone=zone,floor=floor,x=x,y=y,z=z,
        ux=wx/distance,uz=wz/distance,distance=distance,tx=x+wx,tz=z+wz}
end

-- Estimated marker altitude: only a local verified map projection within 50m.
-- The horizontal position is the game's pin, not a reconstructed objective.
-- This visual estimate is labelled separately and never used to learn a door.
function Ground.ProjectTarget(target)
    if not TN.CanDrawWorldMarkers() or not grounded() then return end
    local s=direction(target)
    if s and s.distance<=5000 then return {x=s.tx,y=s.y,z=s.tz} end
end

-- atan2 is in ESO's Lua. Fallback works on Lua builds without math.atan2.
local function atan2(y,x)
    if math.atan2 then return math.atan2(y,x) end
    if x>0 then return math.atan(y/x) end
    if x<0 then return math.atan(y/x)+(y>=0 and math.pi or -math.pi) end
    if y>0 then return math.pi/2 end
    if y<0 then return -math.pi/2 end
    return 0
end
local function create()
    if not WINDOW_MANAGER or not GuiRoot or not CT_TEXTURE
        or type(WorldPositionToGuiRender3DPosition)~="function" then return false end
    if root then return true end
    root=WINDOW_MANAGER:CreateTopLevelWindow("DailyTamrielGround")
    root:SetHidden(true)
    root:SetAnchorFill(GuiRoot)
    root:SetMouseEnabled(false)
    return true
end
local function marker(i)
    if controls[i] then return controls[i] end
    local c=WINDOW_MANAGER:CreateControl(nil,root,CT_TEXTURE)
    c:SetHidden(true)
    c:SetMouseEnabled(false)
    c:SetTexture("TamrielNavigator/GroundArrow.dds")
    c:Create3DRenderSpace()
    -- Occlusion is intentional; never shine through walls or below terrain.
    c:Set3DRenderSpaceUsesDepthBuffer(true)
    controls[i]=c
    return c
end
-- Keep a stable identity across the moving chain's modulo wrap. Filter
-- only tiny changes to the same marker on the same straight road segment;
-- sharp corners, teleports and map boundaries must snap, not cut walls.
local function smoothPoint(key,p,yaw,t,kind,ux,uz)
    local prior=history[key]
    local q={x=p.x,y=p.y,z=p.z,yaw=yaw,t=t,kind=kind,ux=ux,uz=uz}
    if prior and prior.kind==kind and t>=prior.t and t-prior.t<=100 then
        local dt=t-prior.t
        local dx,dz=p.x-prior.x,p.z-prior.z
        local travel=math.sqrt(dx*dx+dz*dz)
        local dot=prior.ux*ux+prior.uz*uz
        local weight=1-math.exp(-dt/35)
        -- Bound delay to 18 cm at sprint/mount speeds; no lag on sharp turns.
        if travel<85 and dot>.985 then
            local tail=math.min(1-weight,18/math.max(travel,.001))
            q.x=p.x-dx*tail;q.z=p.z-dz*tail
            local turn=(yaw-prior.yaw+math.pi)%(2*math.pi)-math.pi
            q.yaw=prior.yaw+turn*weight
        end
        -- Ground height follows measured samples. Damp small vertical
        -- oscillations without sinking into terrain or bridging cliffs.
        if math.abs(p.y-prior.y)<35 and travel<85 then
            q.y=p.y+math.max(-4,math.min(4,(prior.y-p.y)*(1-weight)))
        end
    end
    nextHistory[key]=q
    return q
end
local function renderPoint(i,p,yaw,size,alpha,key,t,kind,ux,uz)
    -- Bounded temporal smoothing uses the same measured route, never
    -- extrapolates terrain. The extra lift avoids near-ground z-fighting.
    local q=smoothPoint(key,p,yaw,t,kind,ux,uz)
    local x,y,z=read(WorldPositionToGuiRender3DPosition,q.x,q.y+9,q.z)
    if not finite(x) or not finite(y) or not finite(z) then return false end
    local c=marker(i)
    c:Set3DRenderSpaceOrigin(x,y,z)
    c:Set3DRenderSpaceOrientation(-math.pi/2,q.yaw,0)
    c:Set3DLocalDimensions(size,size)
    local red,green,blue=Ground.GetColor()
    alphas[i]=alpha
    c:SetColor(red,green,blue,alpha)
    c:SetHidden(false)
    return true
end

local function sceneAllowed()
    if not TN.CanDrawWorldMarkers() then return false end
    if SCENE_MANAGER and SCENE_MANAGER.IsShowing and
        (read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"worldMap")==true
         or read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"gamepad_worldMap")==true
         or (read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hud")~=true
             and read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,"hudui")~=true)) then return false end
    return read(ZO_WorldMap_IsWorldMapShowing)~=true
end
local function livePosition(s)
    if not s or read(DoesCurrentMapMatchMapForPlayerLocation)~=true
        or read(GetCurrentMapId)~=s.map then return end
    local floor,count=read(GetMapFloorInfo)
    if not finite(count) or count<0 or floor~=s.floor then return end
    local zone,x,y,z=read(GetUnitRawWorldPosition,"player")
    if zone~=s.zone or not finite(x) or not finite(y) or not finite(z) or (x==0 and z==0) then return end
    return {map=s.map,zone=zone,floor=floor,x=x,y=y,z=z}
end
-- Learn routes while freely walking, even with no active quest. This runs
-- only in the same allowed overland HUD/grounded state as ground arrows.
-- No automated movement, no network transmission and no data from other addons.
local RECORD_NAME="DailyTamrielRoadRecorder"
local recording=false
local recordTicket
local function sampleRoad()
    if not TN.RoadGraph then return end
    if not Ground.IsEnabled() or not sceneAllowed() or not grounded() then
        TN.RoadGraph.Break();return
    end
    if state and scheduled then return end -- active renderer already samples
    local map=read(GetCurrentMapId)
    local floor,count=read(GetMapFloorInfo)
    local zone,x,y,z=read(GetUnitRawWorldPosition,"player")
    local t=read(GetFrameTimeMilliseconds)
    if not finite(map) or map<=0 or not finite(floor) or floor<0
        or not finite(count) or count<0 or not finite(zone) or zone<=0
        or not finite(x) or not finite(y) or not finite(z) or (x==0 and z==0) or not finite(t) then
        TN.RoadGraph.Break();return
    end
    TN.RoadGraph.Record({map=map,zone=zone,floor=floor,x=x,y=y,z=z},t)
end
function Ground.StopRecording()
    if recording or recordTicket then
        recording,recordTicket=false,nil
        EVENT_MANAGER:UnregisterForUpdate(RECORD_NAME)
    end
    if TN.RoadGraph then TN.RoadGraph.Break() end
end
function Ground.StartRecording()
    if not Ground.IsEnabled() or recording or recordTicket then return false end
    local ticket={}
    recordTicket=ticket
    -- Arm recovery before calling the engine: a thrown registration error
    -- must be visible, but cannot leave a pending ticket permanently.
    zo_callLater(function()
        if recordTicket==ticket and not recording then Ground.StopRecording() end
    end,350)
    recording=TN.TryRegister(EVENT_MANAGER.RegisterForUpdate,RECORD_NAME,100,function()
        if recordTicket~=ticket then return end
        recording=true
        sampleRoad()
    end,"roads.update")
    -- The event manager can defer nested registration; the first real
    -- sample confirms it. Bound retry and never multiply recorder timers.
    return recording
end
local function copy(p) return {x=p.x,y=p.y,z=p.z} end
local function length(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function project(p,a,b)
    local x,y,z=b.x-a.x,b.y-a.y,b.z-a.z
    local sq=x*x+y*y+z*z
    local u=sq>0 and ((p.x-a.x)*x+(p.y-a.y)*y+(p.z-a.z)*z)/sq or 0
    u=math.max(0,math.min(1,u))
    return {x=a.x+x*u,y=a.y+y*u,z=a.z+z*u}
end
-- Trim only onto an almost coincident point on an existing edge. It avoids
-- drawing stale arrows after moving off the learned route and never shortcuts
-- a turn from the current avatar to a far road vertex.
local function trimmed(cache,p)
    local points=cache and cache.points
    if type(points)~="table" or #points<2 then return end
    local from=cache.cursor or 1
    local best,index,projection
    for i=from,math.min(#points-1,from+10) do
        local q=project(p,points[i],points[i+1])
        local d=length(p,q)
        if d<=34 and math.abs(p.y-q.y)<=25 and (not best or d<best-3) then
            best,index,projection=d,i,q
        end
    end
    if not index then return end
    cache.cursor=index
    local out={copy(p)}
    if length(p,projection)>2 then out[2]=projection end
    local total=0
    for i=index+1,#points do
        local d=length(out[#out],points[i])
        if d>2 then out[#out+1]=points[i];total=total+d end
        if total>LOOKAHEAD+250 or #out>=64 then break end
    end
    if #out>=2 and total>=120 then return out end
end
local function getRoute(p,t)
    if not TN.RoadGraph then return end
    TN.RoadGraph.Record(p,t)
    -- Bounded A* at most twice a second, even if the player leaves
    -- a route. Frame updates between searches only trim the cached edges.
    if not lastSearchAt or t<lastSearchAt or t-lastSearchAt>=REPLAN_MS then
        lastSearchAt=t
        local points,kind=TN.RoadGraph.Route(p,state.tx,state.tz)
        routeCache={at=t,points=points,kind=kind,cursor=1}
    end
    local short=trimmed(routeCache,p)
    if short then return short,routeCache.kind end
end
local function bearing(p)
    local dx,dz=state.tx-p.x,state.tz-p.z
    local distance=math.sqrt(dx*dx+dz*dz)
    if not finite(distance) or distance<125 then return end
    -- Intentional fallback: a direction, not a measured trail. A short
    -- plane follows the avatar, depth-buffered so terrain/walls can occlude
    -- it. The HUD explicitly marks this approximate.
    local limit=math.min(BEARING,distance)
    return {copy(p),{x=p.x+dx/distance*limit,y=p.y,z=p.z+dz/distance*limit}},"bearing"
end
local function lineLength(points,limit)
    local total=0
    for i=1,#points-1 do
        total=total+length(points[i],points[i+1])
        if total>=limit then return limit end
    end
    return total
end
local function at(points,d,start,passed)
    local i=start or 1
    local previous=passed or 0
    while i<#points do
        local a,b=points[i],points[i+1]
        local n=length(a,b)
        if n>1 and previous+n>=d then
            local u=math.max(0,math.min(1,(d-previous)/n))
            local dx,dz=b.x-a.x,b.z-a.z
            local h=math.sqrt(dx*dx+dz*dz)
            if h>1 then
                return {x=a.x+u*(b.x-a.x),y=a.y+u*(b.y-a.y),z=a.z+u*(b.z-a.z)},
                    dx/h,dz/h,i,previous
            end
        end
        previous=previous+n;i=i+1
    end
end
local function renderFrame(t)
    if not state or not finite(t) or t<state.stamp or t-state.stamp>STALE_MS
        or not Ground.IsEnabled() or not sceneAllowed() or not grounded() then
        Ground.Hide();return false
    end
    local p=livePosition(state)
    if not p then Ground.Hide();return false end
    local points,kind
    if state.forceBearing then
        if TN.RoadGraph then TN.RoadGraph.Record(p,t) end
    else points,kind=getRoute(p,t) end
    if not points then points,kind=bearing(p) end
    if not points or #points<2 or not create() then Ground.Hide();return false end
    local limit=lineLength(points,kind=="bearing" and BEARING or LOOKAHEAD)
    if limit<110 then Ground.Hide();return false end
    -- Keep arrow flow continuous while walking. Track displacement projected
    -- onto the first actual edge, instead of changing the phase on each
    -- 150ms native-target refresh.
    local dx,dz=points[2].x-points[1].x,points[2].z-points[1].z
    local horizontal=math.sqrt(dx*dx+dz*dz)
    if lastMotion and horizontal>1 then
        local vx,vz=p.x-lastMotion.x,p.z-lastMotion.z
        if vx*vx+vz*vz<500*500 then
            movement=movement+(vx*dx+vz*dz)/horizontal
        else
            movement=0
            history={}
        end
    end
    lastMotion={x=p.x,z=p.z}
    local flowDistance=t*FLOW-movement
    local cycle=math.floor(flowDistance/SPACING)
    local phase=flowDistance-cycle*SPACING
    nextHistory={}
    -- A near arrow starts fading as it leaves the player; a far one fades
    -- before the known segment ends. Markers cross corners only by following
    -- the segment list — no spline or interpolation through the inside turn.
    local d,n,start,passed=45+phase,0,1,0
    local lattice=0
    while d<=limit and n<MAX_MARKERS do
        local pos,ux,uz,ii,offset=at(points,d,start,passed)
        if not pos then break end
        local enter=math.min(1,d/155)
        local exit=math.min(1,math.max(0,(limit-d)/165))
        local alpha=(kind=="bearing" and .92 or .96)*enter*exit
        if alpha>.015 then
            local yaw=atan2(-ux,-uz)
            if not renderPoint(n+1,pos,yaw,kind=="bearing" and 1.12 or 1.20,alpha,lattice-cycle,t,kind,ux,uz) then
                Ground.Hide();return false
            end
            n=n+1
        end
        start,passed=ii,offset
        lattice=lattice+1
        d=d+SPACING
    end
    -- A very short final approach still has a visible arrow at half of its
    -- segment even when the flow phase contains a gap.
    if n==0 and limit>=110 then
        local pos,ux,uz=at(points,limit*.5)
        if pos and renderPoint(1,pos,atan2(-ux,-uz),.95,.5,"final",t,kind,ux,uz) then n=1 end
    end
    for i=n+1,#controls do controls[i]:SetHidden(true) end
    root:SetHidden(n==0)
    history=nextHistory
    mode=n>0 and kind or nil
    return n>0
end
local function frame()
    local t=read(GetFrameTimeMilliseconds) or read(GetGameTimeMilliseconds)
    renderFrame(t)
end
local function draw(g,r,t)
    if not Ground.IsEnabled() or not sceneAllowed()
        or not r or r.external or r.otherFloor or r.inside
        or (r.level and not (r.approximate=="compass" and r.forceBearing and (r.level=="above" or r.level=="below")))
        or not finite(t) or not grounded() then Ground.Hide();return false end
    local p=direction(r.target)
    if not p then Ground.Hide();return false end
    if not state or state.map~=p.map or state.zone~=p.zone or state.floor~=p.floor then
        routeCache,lastMotion=nil,nil;movement=0;history={}
        if TN.RoadGraph then TN.RoadGraph.Break() end
    elseif delta(state.tx,state.tz,p.tx,p.tz)>100 then
        -- A different target invalidates the search cache but does not erase
        -- learned roads or force an unnecessary break in walking samples.
        routeCache=nil
    end
    state={map=p.map,zone=p.zone,floor=p.floor,tx=p.tx,tz=p.tz,stamp=t,forceBearing=r.forceBearing==true}
    local visible=renderFrame(t)
    if visible and not scheduled and not updateTicket then
        -- The guide itself normally invokes Draw from an update callback.
        -- ESO can queue a nested registration until the end of the frame,
        -- reporting false/nil even though the next frame will run.
        local ticket={}
        updateTicket=ticket
        zo_callLater(function()
            if updateTicket==ticket and not scheduled then
                TN.NoteFailure("ground.update")
                Ground.Hide()
            end
        end,300)
        local accepted=EVENT_MANAGER:RegisterForUpdate(UPDATE,FRAME_MS,function()
            if updateTicket~=ticket then return end
            scheduled=true
            frame()
        end)
        if accepted==true then scheduled=true end
    end
    return visible
end
-- Surface unexpected rendering failures to the native ESO error handler.
function Ground.Draw(g,r,t)
    return draw(g,r,t)==true
end
