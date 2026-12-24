local A="HavocGruppen"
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
                local rowH=math.max(24,control:GetHeight())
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
        container:SetHeight(y+8)
        parent.childrenCurrentHeight=y+8
        return y+8
    end
    fit(tree.rootNode)
    if tree.scrollControl and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(tree.scrollControl) end
end
local function forTrees(p,fn)
    local tree=GROUP_MENU_KEYBOARD and GROUP_MENU_KEYBOARD.navigationTree
    if tree then fn(tree) end
end
local function syncCategory(p)
    if not p.original then return end
    local frag=GROUP_MENU_KEYBOARD and GROUP_MENU_KEYBOARD.currentCategoryFragment
    local target=frag and frag.GetControl and frag:GetControl()
    if not target or target==p.c then return end
    p.extraScales=p.extraScales or {}
    for _,v in ipairs(p.extraScales) do if v.c==target then return end end
    p.extraScales[#p.extraScales+1]={c=target,scale=target:GetScale(),tier=target:GetDrawTier(),layer=target:GetDrawLayer()}
    target:SetDrawTier(DT_MEDIUM);target:SetDrawLayer(DL_CONTROLS);target:SetScale(p.c:GetScale())
    if target==ZO_PromotionalEvents_KeyboardTL then
        local contents=target:GetNamedChild("Contents")
        local campaign=contents and contents:GetNamedChild("CampaignPanel")
        if campaign then
            p.childAnchors[campaign]=anchors(campaign)
            campaign:ClearAnchors()
            campaign:SetAnchor(TOPRIGHT,contents,TOPRIGHT)
            campaign:SetAnchor(BOTTOMLEFT,contents,TOPLEFT,0,350)
        end
    end
    local categoryControl=p.c:GetNamedChild("Categories")
    local nativeAnchors=anchors(target)
    local changed=false
    for _,a in ipairs(nativeAnchors) do
        if a[2]==categoryControl and (a[1]==BOTTOMLEFT or a[1]==BOTTOMRIGHT or a[1]==BOTTOM) then changed=true end
    end
    if changed then
        p.childAnchors[target]=nativeAnchors
        target:ClearAnchors()
        for _,a in ipairs(nativeAnchors) do
            local y=a[5]
            if a[2]==categoryControl and (a[1]==BOTTOMLEFT or a[1]==BOTTOMRIGHT or a[1]==BOTTOM) then y=(y or 0)-35 end
            target:SetAnchor(a[1],a[2],a[3],a[4],y,a[6])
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
            ZO_PostHook(tree,"ToggleNode",refresh)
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
    p.title:SetText(tr("HAVOC / GRUPPEN & AKTIVITÄTEN","HAVOC / GROUP & ACTIVITIES").."  |  "..math.floor(factor*100+.5).."%")
    if p.bar then
        local bar=p.bar.c
        bar:SetScale(scale*.72);bar:ClearAnchors();bar:SetAnchor(RIGHT,p.header,RIGHT,-7,0)
    end
    for _,extra in ipairs(p.extraScales or {}) do extra.c:SetScale(scale) end
    forTrees(p,function(tree) if treeStates[tree] then fixTree(tree) end end)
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
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-10,0)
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
    if p.id=="Group" then
        p.divider=WM:CreateControl(A.."QuestDivider",c,CT_TEXTURE)
        p.divider:SetAnchor(TOPLEFT,c,TOPLEFT,285,70);p.divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,285,-4)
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
        if b.label then b.label:SetAlpha(b.alpha) end
        p.bar=nil
    end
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
        for _,name in ipairs({"ZO_DisplayName","ZO_SearchingForGroup"}) do
            local v=_G[name]
            if v then
                p.childAnchors[v]=anchors(v)
                p.extraScales[#p.extraScales+1]={c=v,scale=v:GetScale(),tier=v:GetDrawTier(),layer=v:GetDrawLayer()}
                v:SetDrawTier(DT_MEDIUM);v:SetDrawLayer(DL_CONTROLS);v:ClearAnchors()
                if name=="ZO_DisplayName" then v:SetAnchor(TOPLEFT,p.c,TOPLEFT,8,2)
                else v:SetAnchor(BOTTOM,p.c,BOTTOMLEFT,140,-22) end
            end
        end

    end
    layout(p,false);syncCategory(p)
    initTrees(p)
    zo_callLater(function() if active==p and p.original then initTrees(p);syncCategory(p) end end,120)
    p.frame:SetHidden(false);p.header:SetHidden(false);p.grip:SetHidden(false)
    if p.divider then p.divider:SetHidden(false) end
end
local function add(id,root,frag,de,english)
    if not root or not frag then return end
    local p={id=id,c=root,de=de,en=english}
    panels[#panels+1]=p
    frag:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN then apply(p)
        elseif state==SCENE_FRAGMENT_HIDDEN then restore(p) end
    end)
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocGruppenSavedVars",1,nil,{enabled=true,scale=.90,height=780})
    add("Group",ZO_GroupMenu_Keyboard,GROUP_MENU_FRAGMENT,"","")
    HavocGruppenActive=#panels>0
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocgruppen"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;sv.height=780;sv.scale=.90;if active then layout(active,true) end
        elseif input=="off" then sv.enabled=false;restore(active)
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if not p.c:IsHidden() then apply(p);break end end
        else SCENE_MANAGER:Show("groupMenuKeyboard") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)