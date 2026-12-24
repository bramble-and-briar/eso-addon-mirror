local A="HavocHilfe"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag,ready
local panels={}
local bands={}
local gR,gG,gB=.94,.77,.39
local en=false
local function tr(de,english) return en and english or de end
local function anchors(c)
    local result={}
    for i=0,c:GetNumAnchors()-1 do
        local valid,p,other,rp,x,y,con=c:GetAnchor(i)
        if valid then result[#result+1]={p,other,rp,x,y,con} end
    end
    return result
end
local function setAnchors(c,a)
    c:ClearAnchors()
    for _,v in ipairs(a) do c:SetAnchor(v[1],v[2],v[3],v[4],v[5],v[6]) end
end
local treeStates,hookedTrees = {},{}
local function restoreTree(tree)
    local state=treeStates[tree]
    if not state then return end
    for control,a in pairs(state.anchors) do setAnchors(control,a) end
    for _,band in pairs(state.bands or {}) do band:SetHidden(true) end
    treeStates[tree]=nil
    if tree.rootNode then tree.rootNode:UpdateAllChildrenHeightsAndCurrentHeights() end
    tree:SetSuspendAnimations(false)
end
local function fixTree(tree)
    if not tree or not tree.rootNode or not tree.rootNode:GetChildContainer() then return end
    local state=treeStates[tree]
    if not state then state={anchors={},owner=active,bands={}};treeStates[tree]=state end
    -- Reflow native controls without losing their original selection behavior.
    tree:SetSuspendAnimations(true)
    local function place(control,parent,x,y)
        if not state.anchors[control] then state.anchors[control]=anchors(control) end
        control:ClearAnchors();control:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
    end
    local function fit(parent)
        local container=parent:GetChildContainer()
        if not container then return 0 end
        local y=0
        local indent=parent:GetChildIndent()
        for _,node in ipairs(parent:GetChildren() or {}) do
            local control=node:GetControl()
            if control then
                place(control,container,indent,y)
                local rowH=math.max(24,control:GetHeight()/math.max(.5,active and active.c:GetScale() or 1))
                local textLabel=parent==tree.rootNode and control:GetNamedChild("Text")
                if textLabel then
                    local band=bands[control]
                    if not band then
                        band=WM:CreateControl(A.."Band"..control:GetName(),control,CT_TEXTURE)
                        band:SetAnchor(LEFT,textLabel,LEFT,-62,0);band:SetDimensions(280,26)
                        band:SetDrawLayer(DL_BACKGROUND);band:SetMouseEnabled(false)
                        bands[control]=band
                    end
                    if band.SetGradientColors then band:SetGradientColors(ORIENTATION_HORIZONTAL,.68,.49,.21,.28,.68,.49,.21,.025) else band:SetColor(.68,.49,.21,.16) end
                    band:SetAlpha(.35);band:SetHidden(false);state.bands[control]=band
                end
                y=y+rowH+2
            end
            local group=node:GetChildContainer()
            if group then
                place(group,container,0,y)
                local h=fit(node)
                if not node:IsOpen() then h=0 end
                group:SetHeight(h)
                node.childrenCurrentHeight=h
                if h>0 then y=y+h+2 end
            end
        end
        container:SetHeight(y+(parent==tree.rootNode and 38 or 8))
        parent.childrenCurrentHeight=y+(parent==tree.rootNode and 38 or 8)
        return y+8
    end
    fit(tree.rootNode)
    if tree.scrollControl and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(tree.scrollControl) end
end
local function forTrees(p,fn)
    local owner=p.c.owner
    local tree=owner and (owner.navigationTree or owner.tree or owner.categoryTree)
    if tree then fn(tree) end
end
local function syncCategory(p)
    if not p.original then return end
    if p.id=="Support" then
        for _,name in ipairs({"ZO_Help_Ask_For_Help_Keyboard_Control","ZO_HelpCharacterStuck_Keyboard_Control","ZO_HelpItemAssistance_Keyboard_Control","ZO_HelpOverview_Keyboard_Control","ZO_HelpQuestAssistance_Keyboard_Control","ZO_Help_Submit_Feedback_Keyboard_Control"}) do
            local v=_G[name]
            if v then
                local found=false
                for _,extra in ipairs(p.extraScales) do if extra.c==v then found=true;break end end
                if not found then
                    p.extraScales[#p.extraScales+1]={c=v,scale=v:GetScale(),tier=v:GetDrawTier(),layer=v:GetDrawLayer()}
                    v:SetDrawTier(DT_HIGH);v:SetDrawLayer(DL_CONTROLS)
                end
                v:SetScale(p.c:GetScale())
            end
        end
    elseif p.id=="Emotes" then
        local wheel=p.c:GetNamedChild("EmoteWheel")
        if wheel then
            if not p.childAnchors[wheel] then p.childAnchors[wheel]=anchors(wheel);p.wheelOriginalScale=wheel:GetScale();p.wheelControl=wheel end
            local scale=p.c:GetScale()
            local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
            local x,y=p.c:GetLeft(),p.c:GetTop()
            local width,height=p.c:GetWidth(),p.c:GetHeight()
            local left=math.max(1,x-28*scale-36)
            local right=math.max(1,sw-p.c:GetRight()-36)
            local onLeft=left>=right
            local space=onLeft and left or right
            local localScale=math.max(.25,math.min(p.wheelOriginalScale,space/(512*scale)))
            local rendered=512*scale*localScale
            local cx=onLeft and (x-28*scale-30-rendered/2) or (p.c:GetRight()+30+rendered/2)
            local cy=math.max(rendered/2+20,math.min(y+height/2-25,sh-rendered/2-55))
            wheel:SetScale(localScale);wheel:ClearAnchors();wheel:SetAnchor(CENTER,GuiRoot,TOPLEFT,cx,cy)
        end
    end
end
local function initTrees(p)
    forTrees(p,function(tree)
        if not hookedTrees[tree] and ZO_PreHook and ZO_PostHook then
            hookedTrees[tree]=true
            local function refresh()
                if active==p and p.original then
                    zo_callLater(function() if active==p and p.original then fixTree(tree);syncCategory(p) end end,35)
                end
            end
            ZO_PreHook(tree,"Reset",function() if treeStates[tree] then restoreTree(tree) end end)
            ZO_PostHook(tree,"Commit",refresh)
            ZO_PostHook(tree,"SelectNode",refresh)
            if p.id=="Tutorials" then
                ZO_PreHook(tree,"SetScrollToTargetNode",function()
                    return active==p and p.original~=nil
                end)
                local clicked,clickedTop,ticket
                ticket=0
                ZO_PreHook(tree,"ToggleNode",function(_,node)
                    if active==p and p.original and node and tree.scrollControl then
                        clicked=node:GetControl()
                        clickedTop=clicked and clicked:GetTop()
                        ticket=ticket+1
                    end
                end)
                ZO_PostHook(tree,"ToggleNode",function()
                    if active~=p or not p.original then return end
                    local c,top,token=clicked,clickedTop,ticket
                    fixTree(tree)
                    local function keepPosition()
                        if active~=p or not p.original or token~=ticket or not c or not top or not tree.scrollControl then return end
                        local scroll=tree.scrollControl.scroll
                        if not scroll then return end
                        local _,offset=scroll:GetScrollOffsets()
                        local _,extents=scroll:GetScrollExtents()
                        local delta=(c:GetTop()-top)/math.max(.5,p.c:GetScale())
                        scroll:SetVerticalScroll(math.max(0,math.min(extents,offset+delta)))
                        ZO_Scroll_UpdateScrollBar(tree.scrollControl,true)
                    end
                    zo_callLater(keepPosition,35)
                    zo_callLater(keepPosition,90)
                end)
            else ZO_PostHook(tree,"ToggleNode",refresh) end
        end
        fixTree(tree)
    end)
end
local function box(name,parent,r,g,b,a)
    local v=WM:CreateControl(A..name,parent,CT_BACKDROP)
    v:SetCenterColor(r,g,b,a);v:SetEdgeTexture("",1,1,1,0);v:SetEdgeColor(gR,gG,gB,.9);v:SetMouseEnabled(false)
    return v
end
local function layout(p,save)
    local c,o=p.c,p.original
    if not o then return end
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local base=o.scale or 1
    local factor=math.max(.5,math.min(1.7,(sw-36)/(o.width*base),(sh-125)/(530*base),tonumber(sv.scale) or .90))
    local scale=factor*base
    local h=math.max(math.min(530,(sh-120)/scale),math.min(tonumber(sv.height) or 780,(sh-120)/scale))
    c:SetHeight(h);c:SetScale(scale)
    local x=math.max(18,math.min(tonumber(sv.x) or sw-(o.width+20)*scale-16,math.max(18,sw-(o.width+20)*scale)))
    local y=math.max(55*scale+25,math.min(tonumber(sv.y) or math.max(115,(sh-h*scale)/2),math.max(55*scale+25,sh-(h+15)*scale)))
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    p.title:SetText(tr("HAVOC / HILFE","HAVOC / HELP").."  |  "..tr(p.de,p.en).."  "..math.floor(factor*100+.5).."%")
    if p.bar then
        local bar=p.bar.c
        bar:SetScale(scale*.72);bar:ClearAnchors();bar:SetAnchor(RIGHT,p.header,RIGHT,-7,0)
    end
    for _,extra in ipairs(p.extraScales or {}) do extra.c:SetScale(scale) end
    forTrees(p,function(tree) if treeStates[tree] then fixTree(tree) end end)
    syncCategory(p)
    if save then sv.x,sv.y,sv.scale,sv.height=x,y,factor,h end
    return x,y,scale,h
end
local function stop()
    if not drag then return end
    local p=drag.p;drag=nil
    p.header:SetHandler("OnUpdate",nil);p.grip:SetHandler("OnUpdate",nil)
    if p.original then layout(p,true) end
end
local function makeFrame(p)
    if p.frame then return end
    local c,id=p.c,p.id
    p.frame=box(id.."Frame",c,.028,.033,.055,.94)
    p.frame:SetAnchor(TOPLEFT,c,TOPLEFT,-28,-48);p.frame:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,10,12);p.frame:SetDrawLayer(DL_BACKGROUND)
    p.header=box(id.."Header",c,.045,.048,.075,.98)
    p.header:SetAnchor(TOPLEFT,c,TOPLEFT,-27,-47);p.header:SetAnchor(TOPRIGHT,c,TOPRIGHT,9,-47);p.header:SetHeight(41)
    p.header:SetDrawLayer(DL_OVERLAY);p.header:SetMouseEnabled(true)
    p.title=WM:CreateControl(A..id.."Title",p.header,CT_LABEL)
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-160,0)
    p.title:SetFont("ZoFontGameBold");p.title:SetColor(gR,gG,gB,1);p.title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    p.title:SetDrawLayer(DL_OVERLAY);p.title:SetDrawLevel(3);p.title:SetMouseEnabled(false)
    p.grip=box(id.."Grip",c,.14,.11,.06,.98)
    p.grip:SetAnchor(TOPLEFT,c,BOTTOMLEFT,-20,1);p.grip:SetAnchor(TOPRIGHT,c,BOTTOMRIGHT,3,1)
    p.grip:SetHeight(10);p.grip:SetDrawLayer(DL_OVERLAY);p.grip:SetMouseEnabled(true)
    p.header:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
        stop()
        local x,y=layout(p,false);local mx,my=GetUIMousePosition()
        drag={p=p,kind="move",dx=mx-x,dy=my-y}
        p.header:SetHandler("OnUpdate",function()
            if not drag or drag.p~=p then return end
            local mx,my=GetUIMousePosition();sv.x,sv.y=mx-drag.dx,my-drag.dy;layout(p,false)
        end)
    end)
    p.header:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    p.header:SetHandler("OnMouseWheel",function(_,d)
        if p.original and not drag and d~=0 then sv.scale=(tonumber(sv.scale) or .90)+(d>0 and .05 or -.05);layout(p,true) end
    end)
    p.grip:SetHandler("OnMouseDown",function(_,b)
        if b~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
        stop()
        local _,_,scale,h=layout(p,false);local _,y=GetUIMousePosition()
        drag={p=p,kind="height",y=y,h=h,scale=scale}
        p.grip:SetHandler("OnUpdate",function()
            if not drag or drag.p~=p then return end
            local _,my=GetUIMousePosition();sv.height=drag.h+(my-drag.y)/drag.scale;layout(p,false)
        end)
    end)
    p.grip:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    if p.id=="Tutorials" then
        p.divider=WM:CreateControl(A.."QuestDivider",c,CT_TEXTURE)
        p.divider:SetAnchor(TOPLEFT,c,TOPLEFT,380,70);p.divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,380,-4)
        p.divider:SetWidth(1);p.divider:SetColor(gR,gG,gB,.44);p.divider:SetDrawLayer(DL_BACKGROUND);p.divider:SetMouseEnabled(false)
    end
end
local function hideNative(p)
    p.hidden={}
    for _,name in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedTitle"}) do
        local v=_G[name]
        if v then for _,n in ipairs({"Left","Right","Label","Divider"}) do
            local child=v:GetNamedChild(n)
            if child then p.hidden[child]=child:GetAlpha();child:SetAlpha(0) end
        end end
    end
end
local function restore(p)
    if not p or not p.original then return end
    if drag and drag.p==p then stop() end
    forTrees(p,restoreTree)
    if p.bar then
        local b=p.bar;b.c:SetScale(b.scale);setAnchors(b.c,b.anchors)
        b.c:SetDrawTier(b.tier);b.c:SetDrawLayer(b.layer)
        if b.label then b.label:SetAlpha(b.alpha) end
        p.bar=nil
    end
    if p.wheelControl then p.wheelControl:SetScale(p.wheelOriginalScale);p.wheelControl=nil;p.wheelOriginalScale=nil end
    for c,a in pairs(p.childAnchors or {}) do setAnchors(c,a) end
    p.childAnchors=nil
    for _,v in ipairs(p.extraScales or {}) do
        v.c:SetScale(v.scale)
        if v.tier~=nil then v.c:SetDrawTier(v.tier) end
        if v.layer~=nil then v.c:SetDrawLayer(v.layer) end
    end
    p.extraScales=nil
    for c,alpha in pairs(p.hidden or {}) do c:SetAlpha(alpha) end
    p.hidden=nil
    p.c:SetHeight(p.original.height);p.c:SetScale(p.original.scale);setAnchors(p.c,p.original.anchors)
    p.frame:SetHidden(true);p.header:SetHidden(true);p.grip:SetHidden(true)
    if p.divider then p.divider:SetHidden(true) end
    p.original=nil
    if active==p then active=nil end
end
local function apply(p)
    if not sv.enabled then return end
    if active and active~=p then restore(active) end
    if not p.original then
        local a=anchors(p.c)
        if #a==0 then return end
        p.original={anchors=a,scale=p.c:GetScale(),width=p.c:GetWidth(),height=p.c:GetHeight()}
        active=p;makeFrame(p);hideNative(p)
        p.childAnchors={}
        p.extraScales={}
        local bar=ZO_MainMenuSceneGroupBar
        if bar then
            local label=bar:GetNamedChild("Label")
            p.bar={c=bar,anchors=anchors(bar),scale=bar:GetScale(),label=label,alpha=label and label:GetAlpha(),tier=bar:GetDrawTier(),layer=bar:GetDrawLayer()}
            bar:SetDrawTier(DT_HIGH);bar:SetDrawLayer(DL_OVERLAY)
            if label then label:SetAlpha(0) end
        end
    end
    layout(p,false);syncCategory(p)
    initTrees(p)
    zo_callLater(function() if active==p and p.original then initTrees(p);syncCategory(p) end end,120)
    p.frame:SetHidden(false);p.header:SetHidden(false);p.grip:SetHidden(false)
    if p.divider then p.divider:SetHidden(false) end
end
local function add(id,root,scene,de,english)
    if not root or not scene then return end
    local p={id=id,c=root,de=de,en=english}
    panels[#panels+1]=p
    scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING or state==SCENE_SHOWN then apply(p)
        elseif state==SCENE_HIDDEN then restore(p) end
    end)
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocHilfeSavedVars",1,nil,{enabled=true,scale=.90,height=780})
    add("Tutorials",ZO_Help,SCENE_MANAGER:GetScene("helpTutorials"),"TUTORIEN","TUTORIALS")
    add("Support",ZO_HelpCustomerService_Keyboard,HELP_CUSTOMER_SUPPORT_SCENE,"KUNDENDIENST","SUPPORT")
    add("Emotes",ZO_PlayerEmote_Keyboard_TopLevel,HELP_EMOTES_SCENE,"EMOTES","EMOTES")
    HavocHilfeActive=#panels>0
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havochilfe"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;sv.height=780;sv.scale=.90;if active then layout(active,true) end
        elseif input=="off" then sv.enabled=false;restore(active)
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if not p.c:IsHidden() then apply(p);break end end
        else SCENE_MANAGER:Show("helpTutorials") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)