local A="HavocSammlungen"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag,ready
local panels={}
local bands={}
local gridState,gridHooks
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
                local headingLabel=parent==tree.rootNode and control:GetNamedChild("Text")
                if headingLabel then
                    local band=bands[control]
                    if not band then
                        band=WM:CreateControl(A.."Band"..control:GetName(),control,CT_TEXTURE)
                        band:SetAnchor(LEFT,headingLabel,LEFT,-62,0);band:SetDimensions(300,26)
                        band:SetDrawLayer(DL_BACKGROUND);band:SetMouseEnabled(false)
                        bands[control]=band
                    end
                    if band.SetGradientColors then band:SetGradientColors(ORIENTATION_HORIZONTAL,.68,.49,.21,.28,.68,.49,.21,.025) else band:SetColor(.68,.49,.21,.16) end
                    band:SetAlpha(.35)
                    band:SetHidden(false);state.bands[control]=band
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
    local function use(manager,key)
        local tree=manager and manager[key]
        if tree then fn(tree) end
    end
    if p.id=="Collections" then use(COLLECTIONS_BOOK,"categoryTree")
    elseif p.id=="DLC" then use(DLC_BOOK_KEYBOARD,"navigationTree")
    elseif p.id=="Housing" then use(HOUSING_BOOK_KEYBOARD,"navigationTree")
    elseif p.id=="Outfits" then use(ZO_OUTFIT_STYLES_BOOK_KEYBOARD,"categoryTree")
    elseif p.id=="Sets" then use(ITEM_SET_COLLECTIONS_BOOK_KEYBOARD,"categoryTree")
    elseif p.id=="Tribute" then use(TRIBUTE_PATRON_BOOK_KEYBOARD,"categoryTree") end
end
local function initTrees(p)
    if p.id=="Outfits" then return end
    forTrees(p,function(tree)
        if not hookedTrees[tree] and ZO_PreHook and ZO_PostHook then
            hookedTrees[tree]=true
            local function refresh()
                if active==p and p.original then
                    zo_callLater(function() if active==p and p.original then fixTree(tree) end end,35)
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
local function resizeTile(control)
    if not gridState or not control or not control.GetNamedChild then return end
    local icon=control:GetNamedChild("Icon")
    if not icon then return end
    if not gridState.tiles[control] then
        gridState.tiles[control]={w=control:GetWidth(),h=control:GetHeight(),iw=icon:GetWidth(),ih=icon:GetHeight(),anchors=anchors(icon)}
    end
    if gridState.kind=="Outfits" then
        control:SetDimensions(90,90);icon:SetDimensions(76,76)
        icon:ClearAnchors();icon:SetAnchor(CENTER,control,CENTER,0,0)
    else
        control:SetHeight(155);icon:SetDimensions(76,76)
        icon:ClearAnchors();icon:SetAnchor(CENTER,control,TOP,0,47)
    end
end
local function restoreGrid()
    if not gridState then return end
    local state=gridState;gridState=nil
    for op,h in pairs(state.operations) do
        op.controlHeight=h
        if state.widths[op] then op.controlWidth=state.widths[op] end
    end
    for control,o in pairs(state.tiles) do
        local icon=control:GetNamedChild("Icon")
        control:SetDimensions(o.w,o.h)
        if icon then icon:SetDimensions(o.iw,o.ih);setAnchors(icon,o.anchors) end
    end
    state.grid.numCellsPerRow=state.cols
    state.grid.autoFillRows=state.autoFill
end
local function updateGrid(p)
    if p then return end
    if p.id~="Collections" and p.id~="Outfits" then return end
    local manager=p.id=="Outfits" and ZO_OUTFIT_STYLES_PANEL_KEYBOARD or COLLECTIONS_BOOK
    local grid=manager and manager.gridListPanelList
    if not grid or not grid.list then return end
    if not gridState then
        gridState={grid=grid,kind=p.id,operations={},widths={},tiles={},cols=grid.numCellsPerRow,autoFill=grid.autoFillRows}
        grid.autoFillRows=false
        local templates=p.id=="Outfits" and {"ZO_OutfitStyle_GridEntry_Template_Keyboard"} or {"ZO_CollectibleTile_Keyboard_Control","ZO_CollectibleImitationTile_Keyboard_Control"}
        for _,name in ipairs(templates) do
            local id=grid.templateOperationIds[name]
            local op=id and ZO_ScrollList_GetDataTypeTable(grid.list,id)
            if op and type(op.controlHeight)=="number" then
                gridState.operations[op]=op.controlHeight
                if p.id=="Outfits" then
                    gridState.widths[op]=op.controlWidth
                    op.controlHeight=90;op.controlWidth=90
                else op.controlHeight=155 end
                gridHooks=gridHooks or {}
                if not gridHooks[op] and ZO_PostHook and op.setupCallback then
                    gridHooks[op]=true
                    ZO_PostHook(op,"setupCallback",function(control) if gridState then resizeTile(control) end end)
                end
            end
        end
    end
    for op in pairs(gridState.operations) do
        if op.pool then for _,control in pairs(op.pool:GetActiveObjects()) do resizeTile(control) end end
    end
    -- Empty cells are only decorative autofill placeholders, not collectibles.
    local data=ZO_ScrollList_GetDataList(grid.list)
    if data then
        for i=#data,1,-1 do
            local entry=data[i]
            if entry and entry.data and entry.data.isEmptyCell then table.remove(data,i) end
        end
    end
    if grid.RecalculateVisibleEntries then grid:RecalculateVisibleEntries() end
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
    local wheelVisible=p.wheel and not p.wheel.container:IsHidden()
    local maxWidth=(sw-(wheelVisible and 260 or 36))/scale
    local width=math.max(o.width,math.min(tonumber(sv.width) or o.width,maxWidth))
    c:SetWidth(width);c:SetHeight(h);c:SetScale(scale)
    local x=math.max(18,math.min(tonumber(sv.x) or sw-(width+20)*scale-16,math.max(18,sw-(width+20)*scale)))
    local y=math.max(55*scale+25,math.min(tonumber(sv.y) or math.max(115,(sh-h*scale)/2),math.max(55*scale+25,sh-(h+15)*scale)))
    if wheelVisible then
        local left=x-28*scale-12
        local right=sw-x-width*scale-22
        if math.max(left,right)<175 then
            if left>=right then x=math.max(18,sw-(width+20)*scale)
            else x=18 end
        end
    end
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    if p.wheel then
        local w=p.wheel.c
        local left=math.max(1,x-28*scale-14)
        local right=math.max(1,sw-x-width*scale-24)
        local onLeft=left>=right
        local space=onLeft and left or right
        local localScale=math.max(.25,math.min(p.wheel.scale,space/(512*scale)))
        local rendered=512*scale*localScale
        local cx=onLeft and (x-28*scale-12-rendered/2) or (x+width*scale+14+rendered/2)
        local cy=math.max(rendered/2+20,math.min(y+h*scale/2-25,sh-rendered/2-55))
        w:SetScale(localScale);w:ClearAnchors();w:SetAnchor(CENTER,GuiRoot,TOPLEFT,cx,cy)
    end
    p.title:SetText(tr("HAVOC / SAMMLUNGEN","HAVOC / COLLECTIONS").."  |  "..tr(p.de,p.en).."  "..math.floor(factor*100+.5).."%")
    if p.bar then
        local bar=p.bar.c
        bar:SetScale(scale*.72);bar:ClearAnchors();bar:SetAnchor(RIGHT,p.header,RIGHT,-7,0)
    end
    for _,extra in ipairs(p.extraScales or {}) do extra.c:SetScale(scale) end
    forTrees(p,function(tree) if treeStates[tree] then fixTree(tree) end end)
    if save then sv.x,sv.y,sv.scale,sv.height,sv.width=x,y,factor,h,width end
    return x,y,scale,h,width
end
local function stop()
    if not drag then return end
    local p=drag.p;drag=nil
    p.header:SetHandler("OnUpdate",nil);p.grip:SetHandler("OnUpdate",nil);if p.widthGrip then p.widthGrip:SetHandler("OnUpdate",nil) end
    if p.original then layout(p,true);updateGrid(p) end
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
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-320,0)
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
    p.widthGrip=box(id.."WidthGrip",c,.14,.11,.06,.98)
    p.widthGrip:SetAnchor(TOPLEFT,c,TOPRIGHT,0,0);p.widthGrip:SetAnchor(BOTTOMLEFT,c,BOTTOMRIGHT,0,-12)
    p.widthGrip:SetWidth(10);p.widthGrip:SetDrawLayer(DL_OVERLAY);p.widthGrip:SetMouseEnabled(true)
    p.widthGrip:SetHandler("OnMouseDown",function(_,b)
        if b~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
        stop()
        local _,_,scale,_,width=layout(p,false);local x=GetUIMousePosition()
        drag={p=p,kind="width",x=x,w=width,scale=scale}
        p.widthGrip:SetHandler("OnUpdate",function()
            if not drag or drag.p~=p then return end
            local mx=GetUIMousePosition();sv.width=drag.w+(mx-drag.x)/drag.scale;layout(p,false)
        end)
    end)
    p.widthGrip:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    if p.id=="Collections" then
        p.divider=WM:CreateControl(A.."QuestDivider",c,CT_TEXTURE)
        p.divider:SetAnchor(TOPLEFT,c,TOPLEFT,345,4);p.divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,345,-4)
        p.divider:SetWidth(1);p.divider:SetColor(gR,gG,gB,.44);p.divider:SetDrawLayer(DL_BACKGROUND);p.divider:SetMouseEnabled(false)
    end
end
local outfitLeft
local function applyOutfitLeft()
    local bg=ZO_SharedMediumLeftPanelBackground
    if not bg or bg:IsHidden() then return end
    if not outfitLeft then outfitLeft={bg=bg} end
    local p=outfitLeft
    if p.original then return end
    p.original={anchors=anchors(bg),hidden={}}
    for _,n in ipairs({"Left","Right"}) do
        local c=bg:GetNamedChild(n)
        if c then p.original.hidden[c]=c:GetAlpha();c:SetAlpha(0) end
    end
    local function move(x,y)
        x=math.max(10,math.min(x,GuiRoot:GetWidth()-bg:GetWidth()-10))
        y=math.max(60,math.min(y,GuiRoot:GetHeight()-bg:GetHeight()-12))
        bg:ClearAnchors();bg:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
        sv.outfitX,sv.outfitY=x,y
    end
    if not p.frame then
        p.frame=box("OutfitSheetFrame",bg,.028,.033,.055,.94)
        p.frame:SetAnchor(TOPLEFT,bg,TOPLEFT,-4,-58);p.frame:SetAnchor(BOTTOMRIGHT,bg,BOTTOMRIGHT,4,8)
        p.frame:SetDrawLayer(DL_BACKGROUND)
        p.header=box("OutfitSheetHeader",bg,.045,.048,.075,.98)
        p.header:SetAnchor(TOPLEFT,bg,TOPLEFT,-3,-57);p.header:SetAnchor(TOPRIGHT,bg,TOPRIGHT,3,-57)
        p.header:SetHeight(31);p.header:SetDrawLayer(DL_OVERLAY)
        local title=WM:CreateControl(A.."OutfitSheetTitle",p.header,CT_LABEL)
        title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-9,0)
        title:SetFont("ZoFontGameBold");title:SetColor(gR,gG,gB,1);title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        title:SetDrawLayer(DL_OVERLAY);title:SetDrawLevel(3);title:SetText(tr("MONTUR","OUTFIT"))
        p.handle=WM:CreateTopLevelWindow(A.."OutfitSheetDrag")
        p.handle:SetAnchorFill(p.header);p.handle:SetDrawTier(DT_HIGH);p.handle:SetMouseEnabled(true)
        p.handle:SetHandler("OnMouseDown",function(_,button)
            if button~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
            local mx,my=GetUIMousePosition();local dx,dy=mx-bg:GetLeft(),my-bg:GetTop()
            p.handle:SetHandler("OnUpdate",function()
                if not p.original then return end
                local x,y=GetUIMousePosition();move(x-dx,y-dy)
            end)
        end)
        p.handle:SetHandler("OnMouseUp",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then p.handle:SetHandler("OnUpdate",nil) end end)
    end
    move(tonumber(sv.outfitX) or bg:GetLeft(),tonumber(sv.outfitY) or bg:GetTop())
    p.frame:SetHidden(false);p.header:SetHidden(false);p.handle:SetHidden(false)
end
local function restoreOutfitLeft()
    local p=outfitLeft
    if not p or not p.original then return end
    p.handle:SetHandler("OnUpdate",nil);p.handle:SetHidden(true);p.frame:SetHidden(true);p.header:SetHidden(true)
    setAnchors(p.bg,p.original.anchors)
    for c,alpha in pairs(p.original.hidden) do c:SetAlpha(alpha) end
    p.original=nil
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
    if p.id=="Collections" or p.id=="Outfits" then restoreGrid() end
    if p.wheel then
        p.wheel.c:SetScale(p.wheel.scale);setAnchors(p.wheel.c,p.wheel.anchors);p.wheel=nil
    end
    if p.id=="Outfits" then restoreOutfitLeft() end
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
    p.c:SetWidth(p.original.width);p.c:SetHeight(p.original.height);p.c:SetScale(p.original.scale);setAnchors(p.c,p.original.anchors)
    p.frame:SetHidden(true);p.header:SetHidden(true);p.grip:SetHidden(true);p.widthGrip:SetHidden(true)
    if p.divider then p.divider:SetHidden(true) end
    p.original=nil
    if active==p then active=nil end
end
local function apply(p)
    if not sv.enabled then return end
    if p.id=="Sets" and KEYBOARD_RETRAIT_ROOT_SCENE and (KEYBOARD_RETRAIT_ROOT_SCENE:IsShowing() or SCENE_MANAGER:GetCurrentScene()==KEYBOARD_RETRAIT_ROOT_SCENE) then
        if p.original then restore(p) end
        return
    end
    if active and active~=p then restore(active) end
    if not p.original then
        local a=anchors(p.c)
        if #a==0 then return end
        p.original={anchors=a,scale=p.c:GetScale(),width=p.c:GetWidth(),height=p.c:GetHeight()}
        active=p;makeFrame(p);hideNative(p)
        local bar=ZO_MainMenuSceneGroupBar
        if bar then
            local label=bar:GetNamedChild("Label")
            p.bar={c=bar,anchors=anchors(bar),scale=bar:GetScale(),label=label,alpha=label and label:GetAlpha()}
            if label then label:SetAlpha(0) end
        end

    end
    if p.id=="Collections" and not p.wheel then
        local container=p.c:GetNamedChild("WheelContainer")
        local wheel=container and container:GetNamedChild("UtilityWheel")
        if wheel then
            p.wheel={c=wheel,container=container,anchors=anchors(wheel),scale=wheel:GetScale()}
            if not p.wheelHooked and ZO_PostHookHandler then
                p.wheelHooked=true
                local function refreshed()
                    zo_callLater(function() if active==p and p.original then layout(p,false) end end,1)
                end
                ZO_PostHookHandler(container,"OnEffectivelyShown",refreshed)
                ZO_PostHookHandler(container,"OnEffectivelyHidden",refreshed)
            end
        end
    end
    if p.id=="Outfits" and not p.extraScales then
        local v=ZO_OutfitStylesPanelTopLevel_Keyboard
        if v then
            p.childAnchors={[v]=anchors(v)}
            p.extraScales={{c=v,scale=v:GetScale(),tier=v:GetDrawTier(),layer=v:GetDrawLayer()}}
            v:SetDrawTier(DT_MEDIUM);v:SetDrawLayer(DL_CONTROLS)
            v:ClearAnchors();v:SetAnchor(TOPLEFT,p.c,TOPLEFT,337,75);v:SetAnchor(BOTTOMRIGHT,p.c,BOTTOMRIGHT,-12,-12)
        end
    end
    layout(p,false)
    if p.id=="Outfits" then applyOutfitLeft() end
    initTrees(p);updateGrid(p)
    zo_callLater(function()
        if active==p and p.original then initTrees(p);updateGrid(p);if p.id=="Outfits" then applyOutfitLeft() end end
    end,120)
    p.frame:SetHidden(false);p.header:SetHidden(false);p.grip:SetHidden(false);p.widthGrip:SetHidden(false)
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
    sv=ZO_SavedVars:NewAccountWide("HavocSammlungenSavedVars",1,nil,{enabled=true,scale=.90,height=780})
    -- Collectible previews use protected native actions. Leave this specific scene untouched.
    -- Other collections panels remain skinned independently.
    add("DLC",ZO_DLCBook_Keyboard,DLC_BOOK_FRAGMENT,"ERWEITERUNGEN","DLC")
    add("Housing",ZO_HousingBook_Keyboard,HOUSING_BOOK_FRAGMENT,"HEIME","HOUSING")
    add("Outfits",ZO_OutfitStylesBook_Keyboard_TopLevel,ZO_OUTFIT_STYLES_BOOK_FRAGMENT,"MONTURSTILE","OUTFIT STYLES")
    add("Sets",ZO_ItemSetsBook_Keyboard_TopLevel,ITEM_SETS_BOOK_FRAGMENT,"SET-SAMMLUNG","ITEM SETS")
    add("Tribute",ZO_TributePatronBook_Keyboard_TopLevel,TRIBUTE_PATRON_BOOK_FRAGMENT,"RUHMESGESCHICHTEN","TRIBUTE")
    HavocSammlungenActive=#panels>0
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b)
        if b==MOUSE_BUTTON_INDEX_LEFT then stop();if outfitLeft and outfitLeft.handle then outfitLeft.handle:SetHandler("OnUpdate",nil) end end
    end) end
    SLASH_COMMANDS["/havocsammlungen"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;sv.width=nil;sv.height=780;sv.scale=.90;if active then layout(active,true) end
        elseif input=="off" then sv.enabled=false;restore(active)
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if not p.c:IsHidden() then apply(p);break end end
        else SCENE_MANAGER:Show("collectionsBook") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)