-- Player-only screen projection, using the public render-space camera.
-- Native player world coordinates are not skeleton/head-bone coordinates:
-- estimated head height in centimeters is user-adjustable, including mounts.
local A=CZDangerAlert
local P={}
A.Position=P
local function number(x) return type(x)=="number" and x==x and math.abs(x)<1e12 end
local function vec(x,y,z) if number(x) and number(y) and number(z) then return {x,y,z} end end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function sub(a,b) return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
local function unit(v)
    if not v then return nil end
    local l=math.sqrt(dot(v,v))
    if l<.001 then return nil end
    return {v[1]/l,v[2]/l,v[3]/l}
end
-- Keep pure math independently testable. No estimate if behind camera,
-- too near (first person), off screen, or nonsensical camera axes.
function P.project(origin,right,up,forward,point,w,h,fw,fh)
    if not origin or not right or not up or not forward or not point then return nil end
    if not number(w) or not number(h) or w<=0 or h<=0
        or not number(fw) or not number(fh) or fw<=0 or fh<=0 then return nil end
    if math.abs(dot(right,up))>.05 or math.abs(dot(right,forward))>.05
        or math.abs(dot(up,forward))>.05 then return nil end
    local ray=sub(point,origin)
    local depth=dot(ray,forward)
    if depth<.35 or depth>60 then return nil end
    local x=w*(.5+dot(ray,right)/fw)
    local y=h*(.5-dot(ray,up)/fh)
    if x<.025*w or x>.975*w or y<.025*h or y>.975*h then return nil end
    return x,y,depth
end
local function sample()
    if not P.probe then
        local c=WINDOW_MANAGER:CreateTopLevelWindow("CZDangerAlertCameraProbe")
        c:SetHidden(true);c:SetMouseEnabled(false);c:Create3DRenderSpace()
        P.probe=c
    end
    local c=P.probe
    Set3DRenderSpaceToCurrentCamera(c:GetName())
    return vec(c:Get3DRenderSpaceOrigin()),unit(vec(c:Get3DRenderSpaceRight())),
        unit(vec(c:Get3DRenderSpaceUp())),unit(vec(c:Get3DRenderSpaceForward()))
end
function P.sample()
    if P.unsupported then return nil,"camera-error" end
    if not IsGameCameraActive() or A.isPvP() or not DoesUnitExist("player") then return nil,"unavailable" end
    local zone,x,y,z=GetUnitRawWorldPosition("player")
    if not number(zone) or zone<=0 or not vec(x,y,z) or (x==0 and y==0 and z==0) then return nil,"no-player-position" end
    -- 3D render-space context can be unavailable during scene transitions.
    -- Isolate this optional probe; a real native error disables it for the
    -- session, and the user's fallback policy is respected.
    local ok,origin,right,up,forward=pcall(sample)
    if not ok then P.unsupported=true;return nil,"camera-error" end
    if not origin or not right or not up or not forward then return nil,"camera-unavailable" end
    local height=A.sv.headHeight+(IsMounted() and A.sv.mountExtra or 0)
    local head=vec(WorldPositionToGuiRender3DPosition(x,y+height,z))
    if not head then return nil,"no-head-position" end
    local depth=dot(sub(head,origin),forward)
    if depth<.35 or depth>60 then return nil,"first-person-or-behind" end
    local fw,fh=GetWorldDimensionsOfViewFrustumAtDepth(depth)
    local sx,sy=P.project(origin,right,up,forward,head,GuiRoot:GetWidth(),GuiRoot:GetHeight(),fw,fh)
    if not sx then return nil,"offscreen" end
    return sx,sy
end
function P.anchor()
    local sv=A.sv
    if sv.positionMode=="head" then
        local x,y=P.sample()
        if x then return TOPLEFT,x+sv.headX,y+sv.headY,"head" end
        if not sv.headFallback then return nil,nil,nil,y or "unavailable" end
        return CENTER,sv.x,sv.y,"fallback:"..tostring(y)
    end
    return CENTER,sv.x,sv.y,"fixed"
end
