local NAME="HavocMonturtisch"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,groups,drag
local GOLD={.94,.77,.39,1}
local function tr(de,en) return GetCVar("language.2")=="de" and de or en end
local function snapshot(control)
    if not control then return end
    local record={control=control,anchors={}}
    for i=0,control:GetNumAnchors()-1 do
        local valid,point,relative,relativePoint,x,y,constrains=control:GetAnchor(i)
        if valid then record.anchors[#record.anchors+1]={point,relative,relativePoint,x or 0,y or 0,constrains} end
    end
    if #record.anchors==0 then return end
    return record
end
local function setPosition(record,dx,dy)
    -- Only translate original root-relative anchors. Never alter sizes, internal
    -- data, handlers, preview actions, dialog code or native list functions.
    local c=record.control
    c:ClearAnchors()
    for _,a in ipairs(record.anchors) do
        local rootRelative=a[2]==nil or a[2]==GuiRoot
        c:SetAnchor(a[1],a[2],a[3],a[4]+(rootRelative and dx or 0),a[5]+(rootRelative and dy or 0),a[6])
    end
end
local function currentOffsets(g)
    return tonumber(sv[g.key.."DX"]) or 0,tonumber(sv[g.key.."DY"]) or 0
end
local function move(g,dx,dy)
    if not g.records then return end
    local b=g.bounds
    dx=math.max(12-b.left,math.min(GuiRoot:GetWidth()-b.right-12,dx))
    dy=math.max(45-b.top,math.min(GuiRoot:GetHeight()-b.bottom-12,dy))
    for _,record in ipairs(g.records) do setPosition(record,dx,dy) end
    if g.key=="right" then
        -- The original content panels are independently anchored to GuiRoot.
        -- Tie their native right-edge alignment to the moving station only.
        for _,record in ipairs(g.records) do
            local c=record.control
            if c==ZO_DyeingTopLevel_Keyboard or c==ZO_OutfitStylesPanelTopLevel_Keyboard then
                c:ClearAnchors()
                c:SetAnchor(RIGHT,g.base,RIGHT,-10,-2)
            end
        end
    end
    sv[g.key.."DX"],sv[g.key.."DY"]=dx,dy
end
local function stopDrag()
    drag=nil
    EM:UnregisterForUpdate(NAME.."Drag")
end
local function beginDrag(g,key)
    if key~=MOUSE_BUTTON_INDEX_LEFT or not g.records then return end
    local x,y=GetUIMousePosition()
    if not x or not y then return end
    stopDrag()
    local dx,dy=currentOffsets(g)
    drag={group=g,x=x,y=y,dx=dx,dy=dy}
    EM:RegisterForUpdate(NAME.."Drag",16,function()
        if not drag or not g.records or g.base:IsHidden() then stopDrag();return end
        local mx,my=GetUIMousePosition()
        if mx and my then move(g,drag.dx+mx-drag.x,drag.dy+my-drag.y) end
    end)
end
local function makeGroup(key,base,members,title)
    if not base then return end
    local group={key=key,base=base,members=members}
    local grip=WM:CreateTopLevelWindow(NAME..key.."Grip")
    group.grip=grip
    -- Own transparent, mouse-inert decoration; never touch native styling.
    local frame=WM:CreateTopLevelWindow(NAME..key.."Frame")
    group.frame=frame
    frame:SetDrawTier(DT_HIGH);frame:SetDrawLayer(DL_OVERLAY);frame:SetDrawLevel(1)
    frame:SetMouseEnabled(false);frame:SetHidden(true)
    local target=key=="left" and ZO_RestyleSheetWindowTopLevel_Keyboard or base
    target=target or base
    frame:SetAnchor(TOPLEFT,target,TOPLEFT,key=="right" and -28 or -20,key=="right" and -44 or -32)
    frame:SetAnchor(BOTTOMRIGHT,target,BOTTOMRIGHT,key=="right" and 6 or 38,14)
    local edge=WM:CreateControl(nil,frame,CT_BACKDROP)
    edge:SetAnchorFill(frame);edge:SetCenterColor(0,0,0,0)
    edge:SetEdgeTexture("",1,1,1,0);edge:SetEdgeColor(unpack(GOLD));edge:SetMouseEnabled(false)
    grip:SetDrawTier(DT_HIGH);grip:SetDrawLayer(DL_OVERLAY);grip:SetDrawLevel(2)
    grip:SetDimensions(165,24);grip:SetMouseEnabled(false);grip:SetHidden(true)
    grip:SetAnchor(BOTTOMLEFT,base,TOPLEFT,8,-54)
    local bg=WM:CreateControl(nil,grip,CT_BACKDROP)
    bg:SetAnchorFill(grip);bg:SetCenterColor(.045,.047,.07,.94)
    bg:SetEdgeTexture("",1,1,1,0);bg:SetEdgeColor(unpack(GOLD));bg:SetMouseEnabled(false)
    local text=WM:CreateControl(nil,grip,CT_LABEL)
    text:SetAnchorFill(grip);text:SetFont("ZoFontGameSmall");text:SetColor(unpack(GOLD))
    text:SetHorizontalAlignment(TEXT_ALIGN_CENTER);text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    text:SetText(title);text:SetMouseEnabled(false)
    grip:SetHandler("OnMouseDown",function(_,key)beginDrag(group,key)end)
    grip:SetHandler("OnMouseUp",stopDrag)
    return group
end
local function showGroup(g)
    if not g or g.records or not sv.enabled then return end
    local left,top,right,bottom=g.base:GetLeft(),g.base:GetTop(),g.base:GetRight(),g.base:GetBottom()
    if not left or not top or not right or not bottom or right<=left or bottom<=top then return end
    g.records={};g.bounds={left=left,top=top,right=right,bottom=bottom}
    for _,control in pairs(g.members) do
        local record=snapshot(control)
        if record then g.records[#g.records+1]=record end
    end
    local dx,dy=currentOffsets(g)
    move(g,dx,dy)
    if g.key=="left" then
        -- Only the native decorative fade textures, not their parent or controls.
        g.shadow={}
        for _,name in ipairs({"Left","Right"}) do
            local texture=g.base:GetNamedChild(name)
            if texture then
                g.shadow[texture]=texture:GetAlpha()
                texture:SetAlpha(0)
            end
        end
    end
    g.frame:SetHidden(false);g.grip:SetHidden(false);g.grip:SetMouseEnabled(true)
end
local function hideGroup(g)
    if not g or not g.records then return end
    if drag and drag.group==g then stopDrag() end
    for _,record in ipairs(g.records) do setPosition(record,0,0) end
    g.records=nil;g.bounds=nil
    for texture,alpha in pairs(g.shadow or {}) do texture:SetAlpha(alpha) end
    g.shadow=nil
    g.frame:SetHidden(true);g.grip:SetHidden(true);g.grip:SetMouseEnabled(false)
end
local function showAll()
    if not sv.enabled then return end
    for _,g in pairs(groups or {}) do showGroup(g) end
end
local function hideAll()
    stopDrag()
    for _,g in pairs(groups or {}) do hideGroup(g) end
end
local function initialize(_,name)
    if name~=NAME then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    sv=ZO_SavedVars:NewAccountWide("HavocMonturtischSavedVars",1,nil,{enabled=true,rightDX=0,rightDY=0,leftDX=0,leftDY=0})
    groups={}
    groups.right=makeGroup("right",ZO_RestyleStationTopLevel_Keyboard,{
        ZO_RestyleStationTopLevel_Keyboard,ZO_DyeingTopLevel_Keyboard,ZO_OutfitStylesPanelTopLevel_Keyboard,
        ZO_SharedRightBackground,ZO_SharedTreeUnderlay,ZO_SharedTitle,
    },tr("HAVOC / Ziehen","HAVOC / Move"))
    groups.left=makeGroup("left",ZO_SharedMediumLeftPanelBackground,{
        ZO_SharedMediumLeftPanelBackground,
    },tr("HAVOC / Montur ziehen","HAVOC / Move outfit"))
    if RESTYLE_FRAGMENT then
        RESTYLE_FRAGMENT:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_FRAGMENT_SHOWN then showAll()
            elseif state==SCENE_FRAGMENT_HIDING or state==SCENE_FRAGMENT_HIDDEN then hideAll() end
        end)
    end
    -- Some native panels finish their layout later than RESTYLE_FRAGMENT.
    -- Reapply geometry once after each relevant panel is shown; no polling.
    local function refreshAfterShown(fragment,key)
        if not fragment then return end
        fragment:RegisterCallback("StateChange",function(_,state)
            if state~=SCENE_FRAGMENT_SHOWN then return end
            zo_callLater(function()
                if not sv.enabled or not RESTYLE_FRAGMENT or not RESTYLE_FRAGMENT:IsShowing() then return end
                local g=groups[key]
                if not g or g.base:IsHidden() then return end
                if drag and drag.group==g then return end
                if not g.records then showGroup(g) else
                    local dx,dy=currentOffsets(g)
                    move(g,dx,dy)
                end
            end,50)
        end)
    end
    refreshAfterShown(RESTYLE_FRAGMENT,"right")
    refreshAfterShown(KEYBOARD_OUTFIT_STYLES_PANEL_FRAGMENT,"right")
    refreshAfterShown(KEYBOARD_DYEING_FRAGMENT,"right")
    refreshAfterShown(ZO_RESTYLE_SHEET_WINDOW_FRAGMENT,"left")
    -- Only own controls, scene state and global mouse release are registered. No pre/post hooks.
    EM:RegisterForEvent(NAME,EVENT_GLOBAL_MOUSE_UP,function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    HavocMonturtischActive=groups.right~=nil
    SLASH_COMMANDS["/havocmonturtisch"]=function(arg)
        arg=(arg or ""):lower()
        if arg=="reset" then
            sv.rightDX,sv.rightDY,sv.leftDX,sv.leftDY=0,0,0,0
            for _,g in pairs(groups) do if g.records then move(g,0,0) end end
        elseif arg=="off" then sv.enabled=false;hideAll()
        elseif arg=="on" then
            sv.enabled=true
            if RESTYLE_FRAGMENT and RESTYLE_FRAGMENT:IsShowing() then showAll() end
        else d(tr("Monturtisch: Original-ESO mit zwei Ziehgriffen.","Outfit station: native ESO with two move handles.")) end
    end
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,initialize)