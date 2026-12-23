-- HavocNodeFinder: independent live compass measurements.
-- No stored spawn positions, resource data sets or third-party library code.
local NAME="HavocNodeFinder"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
HavocNodeFinder={ready=false,positions={}}
local H=HavocNodeFinder
local tracked={}
local camera,ratio= nil,1
local closeScale,farScale,maxRange=1.8,.2,200
local function length(x,y)return math.sqrt(x*x+y*y)end
local function good(n)return type(n)=="number" and n==n and math.abs(n)<10000000 end
function H.Begin(control)
    if control then tracked[control]={observations={},last=nil,estimate=nil,serial=0} end
end
function H.End(control)
    if control then tracked[control]=nil;H.positions[control]=nil end
end
function HavocNodeFinderPinStart(anim)
    local step=anim:GetFirstAnimation()
    if step then H.Begin(step:GetAnimatedControl()) end
end
function HavocNodeFinderPinStop(anim)
    local step=anim:GetFirstAnimation()
    if step then H.End(step:GetAnimatedControl()) end
end
-- Convert the compass' distance units to this zone's coordinate scale.
local function calibration()
    ratio=1
    if not (GetUnitWorldPosition and GetUnitRawWorldPosition and GetNormalizedWorldPosition and GetRawNormalizedWorldPosition) then return end
    local iz,ix,iy,iz2=GetUnitWorldPosition("player")
    local rz,rx,ry,rz2=GetUnitRawWorldPosition("player")
    if not (iz and rz and rx and ix) then return end
    local ax,ay=GetRawNormalizedWorldPosition(iz,ix,iy,iz2)
    local bx,by=GetRawNormalizedWorldPosition(iz,ix+1000,iy,iz2)
    local cx,cy=GetNormalizedWorldPosition(rz,rx,ry,rz2)
    local dx,dy=GetNormalizedWorldPosition(rz,rx+1000,ry,rz2)
    if not (good(ax) and good(ay) and good(bx) and good(by) and good(cx) and good(cy) and good(dx) and good(dy)) then return end
    local raw=length(dx-cx,dy-cy)
    local transformed=length(bx-ax,by-ay)
    if raw>0.0000001 and transformed/raw>.1 and transformed/raw<10 then ratio=transformed/raw end
end
-- Intersection of distance circles; use several live bearings to choose the correct side.
local function solve(history)
    if #history<2 then return end
    local o=history[#history]
    local first
    local far=0
    for i=1,#history-1 do
        local h=history[i];local separation=length(o.x-h.x,o.y-h.y)
        if separation>far then far=separation;first=h end
    end
    if not first or far<1.6 then return end
    local ux,uy=(o.x-first.x)/far,(o.y-first.y)/far
    local along=(first.r*first.r-o.r*o.r+far*far)/(2*far)
    local d2=first.r*first.r-along*along
    if d2<0 then return end
    local h=math.sqrt(d2);local cx,cy=first.x+along*ux,first.y+along*uy
    local function score(x,y)
        local cost=0
        for _,q in ipairs(history) do
            local dx,dy=x-q.x,y-q.y
            local r=length(dx,dy)
            if r>.1 then
                local alignment=(dx*q.bx+dy*q.by)/r
                if alignment<.55 then return math.huge end
                cost=cost+math.abs(r-q.r)+math.max(0,1-alignment)*math.min(25,r)
            end
        end
        return cost/#history
    end
    local ax,ay=cx-h*uy,cy+h*ux
    local bx,by=cx+h*uy,cy-h*ux
    local sa,sb=score(ax,ay),score(bx,by)
    if math.min(sa,sb)>5 or math.abs(sa-sb)<.8 then return end
    if sa<sb then return ax,ay else return bx,by end
end
local function sample()
    if not camera or not ZO_CompassContainer or ZO_CompassContainer:IsHidden() then return end
    local width=ZO_CompassContainer:GetWidth()
    if not width or width<10 then return end
    local center=ZO_CompassContainer:GetLeft()+width/2
    Set3DRenderSpaceToCurrentCamera(camera:GetName())
    local cx,cy,cz=camera:Get3DRenderSpaceOrigin()
    local wx,wy,wz=GuiRender3DPositionToWorldPosition(cx,cy,cz)
    if not (good(wx) and good(wz)) then return end
    local x,y=wx/100,wz/100
    local fx,_,fz=camera:Get3DRenderSpaceForward()
    local rx,_,rz=camera:Get3DRenderSpaceRight()
    local fl,rl=length(fx,fz),length(rx,rz)
    if fl<.01 or rl<.01 then return end
    fx,fz,rx,rz=fx/fl,fz/fl,rx/rl,rz/rl
    for control,state in pairs(tracked) do
        if not control:IsHidden() then
            local px=control:GetCenter()
            local scale=control:GetScale()
            if good(px) and good(scale) and scale>farScale+.08 and scale<=closeScale+.08 then
                local u=(px-center)/(width*.5)
                local r=math.max(0,(closeScale-scale)/(closeScale-farScale)*maxRange*ratio)
                if math.abs(u)<.92 and r>0.4 and r<195*ratio then
                    -- Compass bearing estimate. Circle intersections refine the result when walking.
                    local angle=u*math.pi/2
                    local bx,by=fx*math.cos(angle)+rx*math.sin(angle),fz*math.cos(angle)+rz*math.sin(angle)
                    local last=state.last
                    local entry={x=x,y=y,r=r,bx=bx,by=by,u=u}
                    if not last or length(x-last.x,y-last.y)>1.3 then
                        state.observations[#state.observations+1]=entry
                        if #state.observations>9 then table.remove(state.observations,1)end
                        state.last=entry
                    end
                    local nx,ny=solve(state.observations)
                    local confidence=nx and 3 or 0
                    -- Seed a live rough position from two consistent bearing/distance observations.
                    -- Measurements closer to the centre and triangulated results supersede rough ones.
                    local tx,ty=x+bx*r,y+by*r
                    local old=state.direct
                    if not nx and old and length(tx-old.x,ty-old.y)<math.max(3,math.min(8,r*.08)) then
                        nx,ny=(tx+old.x)/2,(ty+old.y)/2
                        confidence=math.abs(u)<.20 and 2 or 1
                    end
                    state.direct={x=tx,y=ty}
                    if nx and good(nx) and good(ny) then
                        local prior=state.estimate
                        if not prior or confidence>prior.confidence or (confidence==prior.confidence and length(nx-prior.x,ny-prior.y)<10) then
                            if prior and confidence==prior.confidence then nx,ny=prior.x*.65+nx*.35,prior.y*.65+ny*.35 end
                            state.estimate={x=nx,y=ny,confidence=confidence}
                            H.positions[control]={worldX=nx,worldY=ny,confidence=confidence}
                        end
                    end
                end
            end
        end
    end
end
function H:GetNodes()return self.positions end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~=NAME then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    camera=WM:CreateControl(NAME.."Camera",GuiRoot,CT_CONTROL)
    camera:Create3DRenderSpace();H.ready=true
    EM:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function()
        calibration()
        EM:UnregisterForUpdate(NAME);EM:RegisterForUpdate(NAME,180,sample)
    end)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,function()
        EM:UnregisterForUpdate(NAME);tracked={};H.positions={}
    end)
    SLASH_COMMANDS["/havocnodes"]=function()
        local a,b=0,0;for _ in pairs(tracked)do a=a+1 end;for _ in pairs(H.positions)do b=b+1 end
        if d then d(string.format("HavocNodeFinder: %d / %d",b,a))end
    end
end)
