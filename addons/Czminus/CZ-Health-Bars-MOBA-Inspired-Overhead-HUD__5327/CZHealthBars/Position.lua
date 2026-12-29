-- Player-only estimated overhead projection, adapted from @CZminus's
-- own CZ Danger Alert. Only a hidden camera sampling control is created.
local A=CZHealthBars
local P={}
A.Position=P
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<1e12 end
local function vec(x,y,z) if finite(x) and finite(y) and finite(z) then return {x,y,z} end end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function sub(a,b) return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
local function unit(v)
    if not v then return nil end
    local l=math.sqrt(dot(v,v))
    if l<.001 then return nil end
    return {v[1]/l,v[2]/l,v[3]/l}
end
function P.project(origin,right,up,forward,point,w,h,fw,fh)
    if not origin or not right or not up or not forward or not point then return nil end
    if not finite(w) or not finite(h) or w<=0 or h<=0 or not finite(fw) or not finite(fh) or fw<=0 or fh<=0 then return nil end
    if math.abs(dot(right,up))>.05 or math.abs(dot(right,forward))>.05 or math.abs(dot(up,forward))>.05 then return nil end
    local ray=sub(point,origin)
    local depth=dot(ray,forward)
    if depth<.35 or depth>60 then return nil end
    local x=w*(.5+dot(ray,right)/fw)
    local y=h*(.5-dot(ray,up)/fh)
    if x<0 or x>w or y<0 or y>h then return nil end
    return x,y,depth
end
local function camera()
    if not P.probe then
        local c=WINDOW_MANAGER:CreateTopLevelWindow("CZHealthBarsCameraProbe")
        c:SetHidden(true);c:SetMouseEnabled(false);c:Create3DRenderSpace()
        P.probe=c
    end
    local c=P.probe
    Set3DRenderSpaceToCurrentCamera(c:GetName())
    return vec(c:Get3DRenderSpaceOrigin()),unit(vec(c:Get3DRenderSpaceRight())),
        unit(vec(c:Get3DRenderSpaceUp())),unit(vec(c:Get3DRenderSpaceForward()))
end
function P.capture()
    if P.unsupported then return nil,"camera probe unavailable" end
    if not IsGameCameraActive() or not DoesUnitExist("player") then return nil,"camera unavailable" end
    local zone,x,y,z=GetUnitRawWorldPosition("player")
    if not finite(zone) or zone<=0 or not vec(x,y,z) or (x==0 and y==0 and z==0) then return nil,"no player position" end
    -- Isolate a transient native render-context error, then fail closed.
    local ok,origin,right,up,forward=pcall(camera)
    if not ok then P.unsupported=true;return nil,"camera probe error" end
    if not origin or not right or not up or not forward then return nil,"camera unavailable" end
    return {zone=zone,x=x,y=y,z=z,origin=origin,right=right,up=up,forward=forward,w=GuiRoot:GetWidth(),h=GuiRoot:GetHeight()}
end
function P.projectPosition(frame,x,y,z,height)
    if not frame or not vec(x,y,z) or (x==0 and y==0 and z==0) then return nil,nil,"no unit position" end
    local head=vec(WorldPositionToGuiRender3DPosition(x,y+height,z))
    if not head then return nil,nil,"no head position" end
    local ray=sub(head,frame.origin);local depth=dot(ray,frame.forward)
    if depth<.35 or depth>60 or dot(ray,ray)<.65^2 then return nil,nil,"first person / behind camera" end
    local fw,fh=GetWorldDimensionsOfViewFrustumAtDepth(depth)
    local sx,sy=P.project(frame.origin,frame.right,frame.up,frame.forward,head,frame.w,frame.h,fw,fh)
    if not sx then return nil,nil,"offscreen" end
    return sx,sy,"head"
end
function P.sample(frame)
    local reason
    if not frame then frame,reason=P.capture() end
    if not frame then return nil,nil,reason end
    return P.projectPosition(frame,frame.x,frame.y,frame.z,A.sv.headHeight+(IsMounted() and A.sv.mountExtra or 0))
end
