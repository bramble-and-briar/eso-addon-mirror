local A="HavocMonturtisch"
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
    local tree=ZO_RESTYLE_STATION_KEYBOARD and ZO_RESTYLE_STATION_KEYBOARD.categoryTree
    if tree then fn(tree) end
end
local gridState,gridHooks
local function resizeTile(control)
    if not gridState or not control or not control.GetNamedChild then return end
    local icon=control:GetNamedChild("Icon")
    if not icon then return end
    if not gridState.tiles[control] then
        gridState.tiles[control]={w=control:GetWidth(),h=control:GetHeight(),iw=icon:GetWidth(),ih=icon:GetHeight(),anchors=anchors(icon)}
    end
    if gridState.kind=="Outfits" then
        local size=gridState.tileSize or 67
        control:SetDimensions(size,size);icon:SetDimensions(math.max(32,size-10),math.max(32,size-10))
        icon:ClearAnchors();icon:SetAnchor(CENTER,control,CENTER,0,0)
    else
        control:SetHeight(155);icon:SetDimensions(86,86)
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
    -- Keep native style list setup and drag actions unchanged.
    if p then return end
    if p.id~="Station" or not ZO_OutfitStylesPanelTopLevel_Keyboard or ZO_OutfitStylesPanelTopLevel_Keyboard:IsHidden() then return end
    local manager=ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    local grid=manager and manager.gridListPanelList
    if not grid or not grid.list then return end
    if not gridState then
        gridState={grid=grid,kind="Outfits",operations={},widths={},tiles={},cols=grid.numCellsPerRow,autoFill=grid.autoFillRows}
        grid.autoFillRows=false
        local templates=p.id=="Station" and {"ZO_OutfitStyle_GridEntry_Template_Keyboard"} or {"ZO_CollectibleTile_Keyboard_Control","ZO_CollectibleImitationTile_Keyboard_Control"}
        for _,name in ipairs(templates) do
            local id=grid.templateOperationIds[name]
            local op=id and ZO_ScrollList_GetDataTypeTable(grid.list,id)
            if op and type(op.controlHeight)=="number" then
                gridState.operations[op]=op.controlHeight
                if p.id=="Station" then
                    gridState.widths[op]=op.controlWidth
                    op.controlHeight=67;op.controlWidth=67
                else op.controlHeight=155 end
                gridHooks=gridHooks or {}
                if not gridHooks[op] and ZO_PostHook and op.setupCallback then
                    gridHooks[op]=true
                    ZO_PostHook(op,"setupCallback",function(control) if gridState then resizeTile(control) end end)
                end
            end
        end
    end
    local space=grid.list.contents and grid.list.contents:GetWidth() or grid.list:GetWidth()
    for op in pairs(gridState.operations) do
        local spacing=op.spacingX or 6
        local size=math.max(40,math.floor((space-6*spacing-2)/7))
        gridState.tileSize=size;op.controlWidth=size;op.controlHeight=size
        grid.numCellsPerRow=7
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

local dyeState={};local savedSetState={}
local function applySwatch(swatch)
    local c=swatch.control
    if not c then return end
    if not dyeState[c] then dyeState[c]={object=swatch,highlight=swatch.highlightControl,inherited=c:GetInheritsScale()} end
    if swatch.swatchInterpolator then swatch.swatchInterpolator:ResetToMin(c) end
    c:SetInheritScale(false);c:SetScale(1);c:SetDimensions(36,36)
    if not dyeState[c].hooked then
        dyeState[c].hooked=true
        if not c.havocMonturHoverHook and ZO_PostHookHandler then
            c.havocMonturHoverHook=true
            local function settle(control)
                if active and active.original and control.object and control.object.owner==ZO_DYEING_KEYBOARD then applySwatch(control.object) end
            end
            ZO_PostHookHandler(c,"OnMouseEnter",settle)
            ZO_PostHookHandler(c,"OnMouseExit",settle)
        end
    end
    if swatch.highlightControl then
        swatch.highlightControl:SetDimensions(44,44)
        swatch.highlightControl:SetHidden(not swatch.selected)
    end
end
local function restoreDyes()
    local state=dyeState;dyeState={}
    for c,v in pairs(state) do
        c:SetInheritScale(v.inherited);c:SetDimensions(24,24);c:SetScale(1)
        if v.highlight then v.highlight:SetDimensions(32,32) end
        if v.object and v.object.swatchInterpolator then v.object.swatchInterpolator:ResetToMin(c) end
    end
    local saved=savedSetState;savedSetState={}
    for c,v in pairs(saved) do
        c.UpdateSelectedState=v.update
        c:SetInheritScale(v.inherited);c:SetScale(v.scale)
    end
    if ZO_DYEING_KEYBOARD then ZO_DYEING_KEYBOARD.dyeLayoutDirty=true end
end
local function reflowDyes(p)
    local m=ZO_DYEING_KEYBOARD
    if not m or not m.dyeIdToSwatch or not m.pane or not m.paneScrollChild or m.control:IsHidden() then return end
    local groups={}
    local mode=ZO_DYEING_MANAGER:GetSortStyle()
    local source=mode==ZO_DYEING_SORT_STYLE_RARITY and ZO_DYEING_MANAGER:GetPlayerDyesByRarity() or ZO_DYEING_MANAGER:GetPlayerDyesByHueCategory()
    local keys={}
    for category in pairs(source) do keys[#keys+1]=category end
    table.sort(keys)
    for _,category in ipairs(keys) do
        local group={}
        for _,info in ipairs(source[category]) do
            local obj=m.dyeIdToSwatch[info.dyeId]
            if obj and obj.control and not obj.control:IsHidden() then
                if not group.header then
                    local _,_,rel=obj.control:GetAnchor(0)
                    group.header=rel
                end
                group[#group+1]=obj
            end
        end
        if #group>0 and group.header then groups[#groups+1]=group end
    end
    local step=43/math.max(.5,p.c:GetScale())
    local w=m.pane:GetWidth()/math.max(.5,p.c:GetScale())
    local cols=math.max(1,math.floor((w-48)/step))
    local y=0
    for _,group in ipairs(groups) do
        local header=group.header
        header:ClearAnchors();header:SetAnchor(TOPLEFT,m.paneScrollChild,TOPLEFT,0,y)
        local headerHeight=math.max(32,header:GetHeight()/math.max(.5,p.c:GetScale()))
        for i,obj in ipairs(group) do
            applySwatch(obj)
            local c=obj.control
            c:ClearAnchors()
            local row=math.floor((i-1)/cols)
            c:SetAnchor(TOPLEFT,header,BOTTOMLEFT,20+((i-1)%cols)*step,8+row*step)
            obj.effectiveTop=y+headerHeight+8+row*step
            obj.effectiveBottom=obj.effectiveTop+36
        end
        y=y+headerHeight+12+math.ceil(#group/cols)*step
    end
    if ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(m.pane,true) end
end
local function settleSavedSets(manager)
    for _,c in ipairs(manager.savedSets or {}) do
        if not savedSetState[c] then
            savedSetState[c]={update=c.UpdateSelectedState,inherited=c:GetInheritsScale(),scale=c:GetScale()}
            c.UpdateSelectedState=function(self)
                if manager.savedSetInterpolator then manager.savedSetInterpolator:ResetToMin(self) end
                self:SetInheritScale(false);self:SetScale(1)
            end
        end
        c:UpdateSelectedState()
    end
end
local function updateDyes(p)
    local manager=ZO_DYEING_KEYBOARD
    if not manager or not manager.swatchPool or manager.control:IsHidden() then return end
    settleSavedSets(manager)
    local key=tostring(manager.control:GetWidth())..":"..tostring(manager.control:GetHeight())
    if p.dyeKey~=key then
        p.dyeKey=key
        manager:LayoutDyes()
        reflowDyes(p)
    end
end
local dyeSlotBorders={}
local function showDyeSlotBorders()
    local function walk(c)
        if not c then return end
        if c.swatchTexture and c.frameTexture then
            local edge=dyeSlotBorders[c]
            if not edge then
                edge=WM:CreateControl(A.."DyeSlotEdge"..c:GetName(),c,CT_BACKDROP)
                edge:SetAnchorFill(c);edge:SetCenterColor(.15,.11,.06,0)
                edge:SetEdgeTexture("",1,1,1,0);edge:SetEdgeColor(.86,.70,.38,.82)
                edge:SetDrawTier(DT_HIGH);edge:SetDrawLayer(DL_OVERLAY);edge:SetDrawLevel(6);edge:SetMouseEnabled(false)
                dyeSlotBorders[c]=edge
            end
            edge:SetHidden(false)
        end
        for i=1,c:GetNumChildren() do walk(c:GetChild(i)) end
    end
    walk(ZO_RestyleSheetWindowTopLevel_Keyboard)
    local mgr=ZO_DYEING_KEYBOARD
    if mgr and mgr.savedSets then for _,c in ipairs(mgr.savedSets) do walk(c) end end
end
local function syncCategory(p)
    if not p.original then return end
    for _,name in ipairs({"ZO_DyeingTopLevel_Keyboard","ZO_OutfitStylesPanelTopLevel_Keyboard"}) do
        local v=_G[name]
        if v then
            local record
            for _,extra in ipairs(p.extraScales or {}) do if extra.c==v then record=extra;break end end
            if not record then
                record={c=v,scale=v:GetScale(),tier=v:GetDrawTier(),layer=v:GetDrawLayer(),width=v:GetWidth(),height=v:GetHeight()}
                p.extraScales[#p.extraScales+1]=record
                p.childAnchors[v]=anchors(v)
                v:SetDrawTier(DT_MEDIUM);v:SetDrawLayer(DL_CONTROLS)
            end
            v:SetScale(p.c:GetScale())
            v:ClearAnchors();v:SetAnchor(TOPLEFT,p.c,TOPLEFT,337,60);v:SetAnchor(BOTTOMRIGHT,p.c,BOTTOMRIGHT,-12,-56)
        end
    end
end
local function initTrees(p)
    -- Avoid tainting native category selection and style grid creation.
    if p then return end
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
    local width=math.max(o.width,math.min(tonumber(sv.width) or o.width,(sw-36)/scale))
    c:SetWidth(width);c:SetHeight(h);c:SetScale(scale)
    local x=math.max(18,math.min(tonumber(sv.x) or sw-(width+20)*scale-16,math.max(18,sw-(width+20)*scale)))
    local y=math.max(55*scale+25,math.min(tonumber(sv.y) or math.max(115,(sh-h*scale)/2),math.max(55*scale+25,sh-(h+15)*scale)))
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    p.title:SetText(tr("HAVOC / MONTURTISCH","HAVOC / OUTFIT STATION").."  "..math.floor(factor*100+.5).."%")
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
    if p.original then layout(p,true);syncCategory(p);updateDyes(p);updateGrid(p) end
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
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-280,0)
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
            local mx=GetUIMousePosition();sv.width=drag.w+(mx-drag.x)/drag.scale;layout(p,false);syncCategory(p)
        end)
    end)
    p.widthGrip:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    if p.id=="Station" then
        p.divider=WM:CreateControl(A.."QuestDivider",c,CT_TEXTURE)
        p.divider:SetAnchor(TOPLEFT,c,TOPLEFT,330,70);p.divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,330,-4)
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
        title:SetDrawLayer(DL_OVERLAY);title:SetDrawLevel(3);title:SetText(tr("HAVOC / MONTUR","HAVOC / OUTFIT"))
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
    restoreOutfitLeft()
    restoreGrid()
    restoreDyes()
    for _,edge in pairs(dyeSlotBorders) do edge:SetHidden(true) end
    p.dyeKey=nil
    if p.bar then
        local b=p.bar;b.c:SetScale(b.scale);setAnchors(b.c,b.anchors)
        if b.label then b.label:SetAlpha(b.alpha) end
        p.bar=nil
    end
    for _,v in ipairs(p.extraScales or {}) do if v.width and v.height then v.c:SetDimensions(v.width,v.height) end end
    if p.tabsScale then p.tabsScale.c:SetScale(p.tabsScale.scale);p.tabsScale=nil end
    for c,l in pairs(p.headerLayers or {}) do c:SetDrawTier(l[1]);c:SetDrawLayer(l[2]);c:SetDrawLevel(l[3]) end
    p.headerLayers=nil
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
    if active and active~=p then restore(active) end
    if not p.original then
        local a=anchors(p.c)
        if #a==0 then return end
        p.original={anchors=a,scale=p.c:GetScale(),width=p.c:GetWidth(),height=p.c:GetHeight()}
        active=p;makeFrame(p);hideNative(p)
        p.childAnchors={}
        p.extraScales={}
        p.headerLayers={}
        for _,n in ipairs({"Tabs","TabsLabel","SubTabs","SubTabsLabel"}) do
            local c=p.c:GetNamedChild(n)
            if c then
                p.headerLayers[c]={c:GetDrawTier(),c:GetDrawLayer(),c:GetDrawLevel()}
                c:SetDrawTier(DT_HIGH);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(8)
            end
        end
        local tabs=p.c:GetNamedChild("Tabs")
        if tabs then
            p.childAnchors[tabs]=anchors(tabs)
            p.tabsScale={c=tabs,scale=tabs:GetScale()}
            tabs:ClearAnchors();tabs:SetAnchor(RIGHT,p.header,RIGHT,-10,0);tabs:SetScale(.80)
        end
        local info=p.c:GetNamedChild("InfoBar")
        if info then
            p.childAnchors[info]=anchors(info)
            info:ClearAnchors();info:SetAnchor(BOTTOMRIGHT,p.c,BOTTOMRIGHT,-8,-10)
            info:SetAnchor(LEFT,p.c:GetNamedChild("Categories"),RIGHT,0,0,ANCHOR_CONSTRAINS_X)
        end
    end
    layout(p,false);syncCategory(p);applyOutfitLeft();updateDyes(p);updateGrid(p)
    initTrees(p)
    zo_callLater(function() if active==p and p.original then initTrees(p);syncCategory(p);applyOutfitLeft();updateDyes(p);updateGrid(p);showDyeSlotBorders() end end,120)
    p.frame:SetHidden(false);p.header:SetHidden(false);p.grip:SetHidden(false);p.widthGrip:SetHidden(false);showDyeSlotBorders()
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
    sv=ZO_SavedVars:NewAccountWide("HavocMonturtischSavedVars",1,nil,{enabled=true,scale=.90,height=780})
    add("Station",ZO_RestyleStationTopLevel_Keyboard,RESTYLE_FRAGMENT,"","")
    if ZO_DYEING_KEYBOARD and ZO_PostHook then
        ZO_PostHook(ZO_DYEING_KEYBOARD,"LayoutDyes",function()
            if active and active.original then reflowDyes(active) end
        end)
    end
    if ZO_DyeingSwatch_Shared and ZO_PreHook then
        ZO_PreHook(ZO_DyeingSwatch_Shared,"UpdateSelectedState",function(swatch)
            if active and active.original and swatch.owner==ZO_DYEING_KEYBOARD then
                applySwatch(swatch);return true
            end
        end)
    end
    if false and ZO_RESTYLE_STATION_KEYBOARD and ZO_PostHook then
        ZO_PostHook(ZO_RESTYLE_STATION_KEYBOARD,"RefreshCategoryContent",function()
            if active and active.original then
                local p=active;syncCategory(p)
                zo_callLater(function() if active==p and p.original then updateDyes(p);updateGrid(p);showDyeSlotBorders() end end,50)
            end
        end)
    end
    if KEYBOARD_DYEING_FRAGMENT then
        KEYBOARD_DYEING_FRAGMENT:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_FRAGMENT_SHOWN and active and active.original then
                local p=active;p.dyeKey=nil
                zo_callLater(function() if active==p and p.original then updateDyes(p);reflowDyes(p);showDyeSlotBorders() end end,100)
            end
        end)
    end
    -- Repair only layout anchors after ESO switches panels; do not hook its category or tile callbacks.
    EM:RegisterForUpdate(A.."StableCategoryAnchor",200,function()
        local p=active
        if not p or not p.original then return end
        for _,name in ipairs({"ZO_DyeingTopLevel_Keyboard","ZO_OutfitStylesPanelTopLevel_Keyboard"}) do
            local v=_G[name]
            if v and not v:IsHidden() then
                local ok1,point1,parent1,rel1,x1,y1=v:GetAnchor(0)
                local ok2,point2,parent2,rel2,x2,y2=v:GetAnchor(1)
                if v:GetNumAnchors()~=2 or not ok1 or point1~=TOPLEFT or parent1~=p.c or rel1~=TOPLEFT or x1~=337 or y1~=60
                    or not ok2 or point2~=BOTTOMRIGHT or parent2~=p.c or rel2~=BOTTOMRIGHT or x2~=-12 or y2~=-56
                    or math.abs(v:GetScale()-p.c:GetScale())>.001 then
                    syncCategory(p)
                    break
                end
            end
        end
    end)
    -- Allow a little extra visual room for the bottom row in open native tree sections.
    -- Do not hook, alter tree data, or invoke category-selection callbacks.
    EM:RegisterForUpdate(A.."CategoryBottomPadding",250,function()
        local p=active
        local manager=ZO_RESTYLE_STATION_KEYBOARD
        local tree=manager and manager.categoryTree
        if not p or not p.original or not tree or not tree.rootNode then return end
        local changed=false
        local function pad(node,isRoot)
            if not node then return 0 end
            local children=node:GetChildren() or {}
            local container=node:GetChildContainer()
            local added=0
            if node:IsOpen() then
                for _,child in ipairs(children) do added=added+pad(child,false) end
            end
            if container and #children>0 and node:IsOpen() and (node.openPercentage or 1)>=.999 then
                local base=node:GetCurrentChildrenHeight()
                if base>0 then
                    local padding=isRoot and added+12 or added+18
                    local height=base+padding
                    if math.abs(container:GetHeight()-height)>.5 then
                        container:SetHeight(height)
                        changed=true
                    end
                    return padding
                end
            end
            return 0
        end
        pad(tree.rootNode,true)
        if changed and tree.scrollControl and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(tree.scrollControl) end
    end)
    EM:RegisterForUpdate(A.."StableDyeSizes",250,function()
        local p=active
        local m=ZO_DYEING_KEYBOARD
        if not p or not p.original or not m or not m.dyeIdToSwatch or m.control:IsHidden() then return end
        local changed=false
        for _,object in pairs(m.dyeIdToSwatch) do
            local c=object.control
            if c and not c:IsHidden() and (not dyeState[c] or c:GetWidth()<34 or c:GetWidth()>38) then
                applySwatch(object);changed=true
            end
        end
        settleSavedSets(m)
        if changed then reflowDyes(p) end
    end)
    HavocMonturtischActive=#panels>0
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop();if outfitLeft and outfitLeft.handle then outfitLeft.handle:SetHandler("OnUpdate",nil) end end end) end
    SLASH_COMMANDS["/havocmonturtisch"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;sv.height=780;sv.scale=.90;if active then layout(active,true) end
        elseif input=="off" then sv.enabled=false;restore(active)
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if not p.c:IsHidden() then apply(p);break end end
        else d(tr("Monturtisch im Spiel benutzen.","Interact with an outfit station.")) end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)