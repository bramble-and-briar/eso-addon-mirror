local A = "HavocFertigkeiten"
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local sv, active, original, drag, header, title, grip, frame, divider
local nativeBackground, bgAlpha, pending
local c, list, treeContainer
local fonts, compactHeaders, bands = {}, {}, {}
local originalTreeAnchors
local hiddenBackgrounds, originalGroupBar, advisorState, advisorHeader, advisorFrame = {},nil,nil,nil,nil
local nativeTreeExclusive, nativeRootSpacing
local function reflowRoot(tree,spacing)
    local root=tree.rootNode
    if not root then return end
    root.childSpacing=spacing
    local prev
    for _,node in ipairs(root:GetChildren() or {}) do
        local group=node:GetChildContainer()
        if group then
            group:ClearAnchors();group:SetAnchor(TOPLEFT,node:GetControl(),BOTTOMLEFT,0,spacing*.5)
        end
        if prev then prev:AttachNext(node) end
        prev=node
    end
    root:UpdateAllChildrenHeightsAndCurrentHeights()
end
local function shrinkHeaderIcon(control)
    if not compactHeaders[control] then return end
    local icon=control:GetNamedChild("Icon")
    if icon then
        if icon.animation then icon.animation:Stop() end
        control.allowIconScaling=false
        icon:SetScale(.35)
    end
end
local goldR,goldG,goldB=.94,.77,.39
local en=false
local function tr(de,english) return en and english or de end
local function readAnchors(control)
    local result={}
    for i=0,control:GetNumAnchors()-1 do
        local ok,p,relative,rp,x,y,constrains=control:GetAnchor(i)
        if ok then result[#result+1]={p,relative,rp,x,y,constrains} end
    end
    return result
end
local function restoreAnchors(control,anchors)
    control:ClearAnchors()
    for _,a in ipairs(anchors) do control:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6]) end
end
local flatAnchors={}
local function anchorFlat(control,parent,x,y)
    if not flatAnchors[control] then flatAnchors[control]=readAnchors(control) end
    control:ClearAnchors();control:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
end
local function fitOpenList(tree)
    local root=tree and tree.rootNode
    local container=root and root:GetChildContainer()
    if not container then return end
    local y=0
    for _,node in ipairs(root:GetChildren() or {}) do
        local heading=node:GetControl()
        if heading then
            anchorFlat(heading,container,0,y)
            y=y+28
        end
        local group=node:GetChildContainer()
        if group then
            anchorFlat(group,container,0,y)
            local gy=0
            for _,child in ipairs(node:GetChildren() or {}) do
                local line=child:GetControl()
                if line then
                    anchorFlat(line,group,74,gy)
                    gy=gy+math.max(24,line:GetHeight())+1
                end
            end
            -- The native collapsible tree can clip the last line even when every
            -- node is open. Size each clipping container from every actual row.
            group:SetHeight(gy+5)
            node.childrenCurrentHeight=gy+5
            node.childrenHeight=gy+5
            y=y+gy+5
        end
        y=y+3
    end
    container:SetHeight(y+10)
    root.childrenCurrentHeight=y+10
    root.childrenHeight=y+10
end
local function updateScroll()
    -- Never rebuild the native protected ability slot list from add-on code.
    if treeContainer and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(treeContainer) end
end
local function styleHeadings()
    if not active or not original then return end
    local tree=SKILLS_WINDOW and SKILLS_WINDOW.skillLinesTree
    if not tree or not tree.rootNode then return end
    if nativeTreeExclusive==nil then
        nativeTreeExclusive=tree.exclusive
        nativeRootSpacing=tree.rootNode.childSpacing
    end
    tree:SetExclusive(false)
    tree:SetSuspendAnimations(true)
    for _,node in ipairs(tree.rootNode:GetChildren() or {}) do
        local control=node:GetControl()
        local label=control and control:GetNamedChild("Text")
        if label then
            if not fonts[label] then fonts[label]=label:GetFont() end
            label:SetFont("ZoFontGameBold")
            local status=control:GetNamedChild("StatusIcon")
            local icon=control:GetNamedChild("Icon")
            if status and icon and not compactHeaders[control] then
                compactHeaders[control]={height=control:GetHeight(),text=readAnchors(label),status=readAnchors(status),iconScale=icon:GetScale()}
                label:ClearAnchors();label:SetAnchor(TOPLEFT,control,TOPLEFT,56,1)
                status:ClearAnchors();status:SetAnchor(LEFT,control,TOPLEFT,0,13)
                icon:SetScale(.35)
                control:SetHeight(26)
            end
            if not bands[control] then
                local band=WM:CreateControl(A.."Band"..control:GetName(),control,CT_TEXTURE)
                band:SetAnchor(TOPLEFT,control,TOPLEFT,0,1)
                band:SetDimensions(285,24)
                band:SetDrawLayer(DL_BACKGROUND);band:SetDrawLevel(0);band:SetMouseEnabled(false)
                if band.SetGradientColors then
                    band:SetGradientColors(ORIENTATION_HORIZONTAL,.68,.49,.21,.30,.68,.49,.21,.025)
                else band:SetColor(.68,.49,.21,.16) end
                bands[control]=band
            end
            local band=bands[control]
            band:SetAlpha(.30)
            if band.SetGradientColors then band:SetGradientColors(ORIENTATION_HORIZONTAL,.68,.49,.21,1,.68,.49,.21,.08)
            else band:SetColor(.68,.49,.21,.55) end
            band:SetHidden(false)
        end
        if not node:IsLeaf() then
            node:SetOpen(true,false)
            node:SetOpenPercentage(1)
        end
        if control then shrinkHeaderIcon(control) end
    end
    reflowRoot(tree,4)
    fitOpenList(tree)
    tree:SetSuspendAnimations(false)
    if treeContainer and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(treeContainer) end
end
local function restoreTree()
    local tree=SKILLS_WINDOW and SKILLS_WINDOW.skillLinesTree
    for control,o in pairs(compactHeaders) do
        local label,status,icon=control:GetNamedChild("Text"),control:GetNamedChild("StatusIcon"),control:GetNamedChild("Icon")
        if label then restoreAnchors(label,o.text) end
        if status then restoreAnchors(status,o.status) end
        if icon then icon:SetScale(o.iconScale);control.allowIconScaling=true end
        control:SetHeight(o.height)
    end
    compactHeaders={}
    for control,anchors in pairs(flatAnchors) do restoreAnchors(control,anchors) end
    flatAnchors={}
    for _,band in pairs(bands) do band:SetHidden(true) end
    for label,font in pairs(fonts) do label:SetFont(font) end
    fonts={}
    if tree and nativeTreeExclusive~=nil then
        tree:SetExclusive(nativeTreeExclusive)
        if tree.rootNode then
            tree:SetSuspendAnimations(true)
            local selected=tree:GetSelectedNode()
            local parent=selected and selected:GetParent()
            for _,node in ipairs(tree.rootNode:GetChildren() or {}) do
                if not node:IsLeaf() then node:SetOpen(node==parent,false);node:SetOpenPercentage(node==parent and 1 or 0) end
            end
            reflowRoot(tree,nativeRootSpacing or -10)
            tree:SetSuspendAnimations(false)
        end
        nativeTreeExclusive=nil;nativeRootSpacing=nil
    end
end
local function frameBox(name,parent,r,g,b,a)
    local box=WM:CreateControl(A..name,parent,CT_BACKDROP)
    box:SetCenterColor(r,g,b,a);box:SetEdgeTexture("",1,1,1,0)
    box:SetEdgeColor(goldR,goldG,goldB,.9);box:SetMouseEnabled(false)
    return box
end
local function layout(save)
    if not original then return end
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local base=original.scale or 1
    local wantedScale=tonumber(sv.scale) or .90
    local maxScale=math.max(.45,math.min(1.7,(sw-90)/(original.width*base),(sh-150)/(580*base)))
    local factor=math.max(.45,math.min(maxScale,wantedScale))
    local scale=factor*base
    local maxHeight=math.max(420,(sh-155)/scale)
    local height=math.max(math.min(580,maxHeight),math.min(tonumber(sv.height) or 860,maxHeight))
    if math.abs(c:GetHeight()-height)>.1 then c:SetHeight(height) end
    c:SetScale(scale)
    local defaultX=sw-(original.width+45)*scale-22
    local defaultY=math.max(110,(sh-(height+45)*scale)/2)
    local left=math.max(40*scale+8,math.min(tonumber(sv.x) or defaultX,math.max(40*scale+8,sw-(original.width+16)*scale)))
    local top=math.max(95*scale+25,math.min(tonumber(sv.y) or defaultY,math.max(95*scale+25,sh-(height+55)*scale)))
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,left,top)
    title:SetText(tr("HAVOC / FERTIGKEITEN","HAVOC / SKILLS").."  |  "..math.floor(factor*100+.5).."%")
    if originalGroupBar then
        local bar=originalGroupBar.control
        bar:SetScale(scale)
        bar:ClearAnchors();bar:SetAnchor(BOTTOMRIGHT,header,TOPRIGHT,-3,-4)
    end
    if save then sv.x,sv.y,sv.scale,sv.height=left,top,factor,height end
    return left,top,scale,height
end
local function stopDrag()
    if not drag then return end
    drag=nil;header:SetHandler("OnUpdate",nil);grip:SetHandler("OnUpdate",nil)
    layout(true);updateScroll()
end
local function makeFrame()
    if frame then return end
    frame=frameBox("Frame",c,.028,.033,.055,.94)
    frame:SetAnchor(TOPLEFT,c,TOPLEFT,-34,-38)
    frame:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,10,45)
    frame:SetDrawLayer(DL_BACKGROUND)
    header=frameBox("Header",c,.045,.048,.075,.98)
    header:SetAnchor(TOPLEFT,c,TOPLEFT,-33,-37)
    header:SetAnchor(TOPRIGHT,c,TOPRIGHT,9,-37)
    header:SetHeight(31);header:SetMouseEnabled(true);header:SetDrawLayer(DL_OVERLAY)
    title=WM:CreateControl(A.."Title",header,CT_LABEL)
    title:SetAnchor(TOPLEFT,header,TOPLEFT,12,0);title:SetAnchor(BOTTOMRIGHT,header,BOTTOMRIGHT,-10,0)
    title:SetFont("ZoFontGameBold");title:SetColor(goldR,goldG,goldB,1);title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    title:SetDrawLayer(DL_OVERLAY);title:SetDrawLevel(3);title:SetMouseEnabled(false)
    divider=WM:CreateControl(A.."Divider",c,CT_TEXTURE)
    divider:SetAnchor(TOPLEFT,c,TOPLEFT,312,0);divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,312,-58)
    divider:SetWidth(1);divider:SetColor(goldR,goldG,goldB,.65);divider:SetDrawLayer(DL_BACKGROUND);divider:SetDrawLevel(2)
    grip=frameBox("HeightGrip",c,.14,.11,.06,.98)
    grip:SetAnchor(TOPLEFT,c,BOTTOMLEFT,-22,35);grip:SetAnchor(TOPRIGHT,c,BOTTOMRIGHT,0,35)
    grip:SetHeight(9);grip:SetDrawLayer(DL_OVERLAY);grip:SetMouseEnabled(true)
    header:SetHandler("OnMouseDown",function(_,button)
        if not active or button~=MOUSE_BUTTON_INDEX_LEFT or not original then return end
        stopDrag()
        local left,top=layout(false);local mx,my=GetUIMousePosition()
        drag={kind="move",dx=mx-left,dy=my-top}
        header:SetHandler("OnUpdate",function()
            if not drag or drag.kind~="move" then return end
            local x,y=GetUIMousePosition();sv.x,sv.y=x-drag.dx,y-drag.dy;layout(false)
        end)
    end)
    header:SetHandler("OnMouseUp",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    header:SetHandler("OnMouseWheel",function(_,delta)
        if not active or not original or drag or delta==0 then return end
        sv.scale=(tonumber(sv.scale) or .90)+(delta>0 and .05 or -.05)
        layout(true);updateScroll()
    end)
    grip:SetHandler("OnMouseDown",function(_,button)
        if not active or button~=MOUSE_BUTTON_INDEX_LEFT or not original then return end
        stopDrag()
        local _,_,scale,height=layout(false); local _,y=GetUIMousePosition()
        drag={kind="height",y=y,height=height,scale=scale}
        grip:SetHandler("OnUpdate",function()
            if not drag or drag.kind~="height" then return end
            local _,my=GetUIMousePosition();sv.height=drag.height+(my-drag.y)/drag.scale;layout(false)
        end)
    end)
    grip:SetHandler("OnMouseUp",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
end
local function restoreAdvisor()
    if not advisorState then return end
    advisorHeader:SetHandler("OnUpdate",nil)
    local bg=advisorState.bg
    restoreAnchors(bg,advisorState.anchors)
    bg:SetAlpha(advisorState.alpha)
    for control,alpha in pairs(advisorState.hidden) do control:SetAlpha(alpha) end
    advisorHeader:SetHidden(true);advisorFrame:SetHidden(true)
    advisorState=nil
end
local function applyAdvisor()
    if not active or not sv.enabled or advisorState then return end
    local bg=ZO_SharedMediumLeftPanelBackground
    local a=ZO_SkillsAdvisor_Keyboard_TopLevel
    if not bg or not a or a:IsHidden() then return end
    advisorState={bg=bg,anchors=readAnchors(bg),alpha=bg:GetAlpha(),hidden={}}
    for _,control in ipairs({bg:GetNamedChild("Left"),bg:GetNamedChild("Right"),a:GetNamedChild("Title")}) do
        if control then advisorState.hidden[control]=control:GetAlpha();control:SetAlpha(0) end
    end
    local function move(x,y)
        local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
        x=math.max(10,math.min(x,sw-bg:GetWidth()-10))
        y=math.max(55,math.min(y,sh-bg:GetHeight()-10))
        bg:ClearAnchors();bg:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
        sv.advisorX,sv.advisorY=x,y
    end
    if not advisorHeader then
        advisorFrame=frameBox("AdvisorFrame",bg,.028,.033,.055,.94)
        advisorFrame:SetAnchor(TOPLEFT,bg,TOPLEFT,-8,-56);advisorFrame:SetAnchor(BOTTOMRIGHT,bg,BOTTOMRIGHT,-12,-7)
        advisorFrame:SetDrawLayer(DL_BACKGROUND)
        advisorHeader=frameBox("AdvisorHeader",a,.045,.048,.075,.98)
        advisorHeader:SetAnchor(TOPLEFT,a,TOPLEFT,-7,-55);advisorHeader:SetAnchor(TOPRIGHT,a,TOPRIGHT,7,-55)
        advisorHeader:SetHeight(31);advisorHeader:SetMouseEnabled(true);advisorHeader:SetDrawLayer(DL_OVERLAY)
        local t=WM:CreateControl(A.."AdvisorLabel",advisorHeader,CT_LABEL)
        t:SetAnchor(TOPLEFT,advisorHeader,TOPLEFT,12,0);t:SetAnchor(BOTTOMRIGHT,advisorHeader,BOTTOMRIGHT,-10,0)
        t:SetFont("ZoFontGameBold");t:SetColor(goldR,goldG,goldB,1);t:SetVerticalAlignment(TEXT_ALIGN_CENTER);t:SetDrawLayer(DL_OVERLAY);t:SetDrawLevel(3)
        t:SetText(tr("FERTIGKEITSRATGEBER","SKILLS ADVISOR"))
        advisorHeader:SetHandler("OnMouseDown",function(_,button)
            if not advisorState or button~=MOUSE_BUTTON_INDEX_LEFT then return end
            local mx,my=GetUIMousePosition();local dx,dy=mx-bg:GetLeft(),my-bg:GetTop()
            advisorHeader:SetHandler("OnUpdate",function()
                if not advisorState then return end
                local x,y=GetUIMousePosition();move(x-dx,y-dy)
            end)
        end)
        advisorHeader:SetHandler("OnMouseUp",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then advisorHeader:SetHandler("OnUpdate",nil) end end)
    end
    move(tonumber(sv.advisorX) or bg:GetLeft(),tonumber(sv.advisorY) or bg:GetTop())
    advisorFrame:SetHidden(false);advisorHeader:SetHidden(false)
end
local function restore()
    restoreAdvisor()
    if not original then return end
    stopDrag()
    restoreTree()
    if originalTreeAnchors and treeContainer then restoreAnchors(treeContainer,originalTreeAnchors);originalTreeAnchors=nil end
    if originalGroupBar then
        local bar=originalGroupBar.control
        bar:SetScale(originalGroupBar.scale);restoreAnchors(bar,originalGroupBar.anchors)
        originalGroupBar=nil
    end
    for control,alpha in pairs(hiddenBackgrounds) do control:SetAlpha(alpha) end
    hiddenBackgrounds={}
    c:SetScale(original.scale);c:SetHeight(original.height);restoreAnchors(c,original.anchors)
    if nativeBackground and bgAlpha~=nil then nativeBackground:SetAlpha(bgAlpha);bgAlpha=nil end
    frame:SetHidden(true);header:SetHidden(true);grip:SetHidden(true);divider:SetHidden(true)
    original=nil
end
local function apply(force)
    if not active or not sv.enabled or (c:IsHidden() and not force) then return end
    if not original then
        local anchors=readAnchors(c)
        if #anchors==0 then return end
        original={scale=c:GetScale(),width=c:GetWidth(),height=c:GetHeight(),anchors=anchors}
        makeFrame()
        local sky=c:GetNamedChild("SkyShards")
        if sky and treeContainer then
            originalTreeAnchors=readAnchors(treeContainer)
            treeContainer:ClearAnchors()
            treeContainer:SetAnchor(TOPLEFT,sky,BOTTOMLEFT,-28,8)
            treeContainer:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,-28,-55)
        end
        for _,name in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedTitle"}) do
            local bg=_G[name]
            if bg then
                for _,childName in ipairs({"Left","Right","Label","Divider"}) do
                    local child=bg:GetNamedChild(childName)
                    if child then hiddenBackgrounds[child]=child:GetAlpha();child:SetAlpha(0) end
                end
            end
        end
        local bar=ZO_MainMenuSceneGroupBar
        if bar then originalGroupBar={control=bar,scale=bar:GetScale(),anchors=readAnchors(bar)} end
    end
    layout(false);styleHeadings();updateScroll()
    zo_callLater(function()
        if active and original then
            local tree=SKILLS_WINDOW and SKILLS_WINDOW.skillLinesTree
            if tree and tree.rootNode then fitOpenList(tree);updateScroll() end
        end
    end,100)
    frame:SetHidden(false);header:SetHidden(false);grip:SetHidden(false);divider:SetHidden(false)
    applyAdvisor()
end
local function queue()
    if pending then return end
    pending=true
    zo_callLater(function() pending=false;if active then apply() end end,70)
end
local scribingPanels, scribingBar, scribingTitle, scribingLayout = {},nil,nil,nil
local scribingActive=false
local function moveScribing(p,x,y)
    local bg=p.bg
    local maxX=math.max(10,GuiRoot:GetWidth()-bg:GetWidth()-10)
    local maxY=math.max(95,GuiRoot:GetHeight()-bg:GetHeight()-10)
    x=math.max(10,math.min(x,maxX));y=math.max(95,math.min(y,maxY))
    bg:ClearAnchors();bg:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    sv[p.id.."X"],sv[p.id.."Y"]=x,y
end
local function skinScribingPanel(p,force)
    local bg=p.bg
    if not bg or p.original or (bg:IsHidden() and not force) then return end
    p.original={anchors=readAnchors(bg),hidden={},height=bg:GetHeight()}
    for _,name in ipairs({"Left","Right","Top","Bottom"}) do
        local child=bg:GetNamedChild(name)
        if child then p.original.hidden[child]=child:GetAlpha();child:SetAlpha(0) end
    end
    if not p.frame then
        p.frame=frameBox(p.id.."Frame",bg,.028,.033,.055,.94)
        p.frame:SetAnchor(TOPLEFT,bg,TOPLEFT,-6,-37);p.frame:SetAnchor(BOTTOMRIGHT,bg,BOTTOMRIGHT,6,6)
        p.frame:SetDrawLayer(DL_BACKGROUND)
        p.header=frameBox(p.id.."Header",bg,.045,.048,.075,.98)
        p.header:SetAnchor(TOPLEFT,bg,TOPLEFT,-5,-36);p.header:SetAnchor(TOPRIGHT,bg,TOPRIGHT,5,-36)
        p.header:SetHeight(31);p.header:SetDrawLayer(DL_OVERLAY);p.header:SetDrawLevel(2);p.header:SetMouseEnabled(true)
        local titleLabel=WM:CreateControl(A..p.id.."Title",p.header,CT_LABEL)
        titleLabel:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);titleLabel:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-10,0)
        titleLabel:SetFont("ZoFontGameBold");titleLabel:SetColor(goldR,goldG,goldB,1);titleLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        titleLabel:SetDrawLayer(DL_OVERLAY);titleLabel:SetDrawLevel(3);titleLabel:SetMouseEnabled(false)
        titleLabel:SetText(p.label)
        p.dragHandle=WM:CreateTopLevelWindow(A..p.id.."DragHandle")
        p.dragHandle:SetAnchor(TOPLEFT,p.header,TOPLEFT,0,0)
        p.dragHandle:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,p.id=="ScribingRight" and -150 or 0,0)
        p.dragHandle:SetDrawTier(DT_HIGH);p.dragHandle:SetMouseEnabled(true)
        p.dragHandle:SetHandler("OnMouseDown",function(_,button)
            if button~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
            local mx,my=GetUIMousePosition();local dx,dy=mx-bg:GetLeft(),my-bg:GetTop()
            p.dragHandle:SetHandler("OnUpdate",function()
                if not p.original then return end
                local x,y=GetUIMousePosition();moveScribing(p,x-dx,y-dy)
            end)
        end)
        p.dragHandle:SetHandler("OnMouseUp",function(_,button)
            if button==MOUSE_BUTTON_INDEX_LEFT then p.dragHandle:SetHandler("OnUpdate",nil) end
        end)
        p.heightGrip=WM:CreateTopLevelWindow(A..p.id.."HeightGrip")
        p.heightGrip:SetAnchor(TOPLEFT,bg,BOTTOMLEFT,5,-2);p.heightGrip:SetAnchor(TOPRIGHT,bg,BOTTOMRIGHT,-5,-2)
        p.heightGrip:SetHeight(9);p.heightGrip:SetDrawTier(DT_HIGH);p.heightGrip:SetMouseEnabled(true)
        local gripVisual=frameBox(p.id.."GripVisual",p.heightGrip,.14,.11,.06,.98)
        gripVisual:SetAnchorFill(p.heightGrip)
        p.heightGrip:SetHandler("OnMouseDown",function(_,button)
            if button~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
            local _,my=GetUIMousePosition();local h=bg:GetHeight()
            p.heightGrip:SetHandler("OnUpdate",function()
                if not p.original then return end
                local _,y=GetUIMousePosition()
                local maxH=math.max(300,GuiRoot:GetHeight()-bg:GetTop()-12)
                local newH=math.max(300,math.min(maxH,h+y-my))
                bg:SetHeight(newH);sv[p.id.."Height"]=newH
            end)
        end)
        p.heightGrip:SetHandler("OnMouseUp",function(_,button)
            if button==MOUSE_BUTTON_INDEX_LEFT then p.heightGrip:SetHandler("OnUpdate",nil) end
        end)
    end
    local savedHeight=tonumber(sv[p.id.."Height"])
    if savedHeight then bg:SetHeight(math.max(300,math.min(savedHeight,GuiRoot:GetHeight()-120))) end
    moveScribing(p,tonumber(sv[p.id.."X"]) or bg:GetLeft(),tonumber(sv[p.id.."Y"]) or bg:GetTop())
    p.frame:SetHidden(false);p.header:SetHidden(false);p.dragHandle:SetHidden(false);p.heightGrip:SetHidden(false)
end
local function restoreScribing()
    if scribingBar then
        local bar=scribingBar.control
        bar:SetScale(scribingBar.scale);restoreAnchors(bar,scribingBar.anchors)
        if scribingBar.label then scribingBar.label:SetAlpha(scribingBar.labelAlpha) end
        scribingBar=nil
    end
    if scribingTitle then
        for control,alpha in pairs(scribingTitle) do control:SetAlpha(alpha) end
        scribingTitle=nil
    end
    if scribingLayout then
        restoreAnchors(scribingLayout.library,scribingLayout.libraryAnchors)
        restoreAnchors(scribingLayout.divider,scribingLayout.dividerAnchors)
        restoreAnchors(scribingLayout.search,scribingLayout.searchAnchors)
        scribingLayout=nil
    end
    for _,p in ipairs(scribingPanels) do
        if p.original then
            p.bg:SetHeight(p.original.height)
            restoreAnchors(p.bg,p.original.anchors)
            for child,alpha in pairs(p.original.hidden) do child:SetAlpha(alpha) end
            p.dragHandle:SetHandler("OnUpdate",nil);p.heightGrip:SetHandler("OnUpdate",nil)
            p.dragHandle:SetHidden(true);p.heightGrip:SetHidden(true)
            p.header:SetHidden(true);p.frame:SetHidden(true);p.original=nil
        end
    end
end
local function applyScribing(force)
    if not scribingActive or not sv.enabled then return end
    for i,p in ipairs(scribingPanels) do skinScribingPanel(p,force and i==1) end
    local right=scribingPanels[1]
    if right and right.original and right.header then
        local titleControl=ZO_SharedRightPanelTitle
        if titleControl and not scribingTitle then
            scribingTitle={}
            for _,name in ipairs({"Label","Divider"}) do
                local child=titleControl:GetNamedChild(name)
                if child then scribingTitle[child]=child:GetAlpha();child:SetAlpha(0) end
            end
        end
        local bar=ZO_MainMenuSceneGroupBar
        if bar and not scribingBar then
            local label=bar:GetNamedChild("Label")
            scribingBar={control=bar,anchors=readAnchors(bar),scale=bar:GetScale(),label=label,labelAlpha=label and label:GetAlpha()}
            if label then label:SetAlpha(0) end
            bar:SetScale(.65)
            bar:ClearAnchors();bar:SetAnchor(RIGHT,right.header,RIGHT,-10,0)
        end
        local library=ZO_ScribingLibrary_Keyboard_TL and ZO_ScribingLibrary_Keyboard_TL:GetNamedChild("Library")
        local search=library and library:GetNamedChild("Search")
        local div=library and library:GetNamedChild("FilterDivider")
        if library and search and div and not scribingLayout then
            scribingLayout={library=library,divider=div,search=search,libraryAnchors=readAnchors(library),dividerAnchors=readAnchors(div),searchAnchors=readAnchors(search)}
            library:ClearAnchors();library:SetAnchor(TOPLEFT,right.bg,TOPLEFT,0,8);library:SetAnchor(BOTTOMLEFT,right.bg,BOTTOMLEFT,0,-22)
            div:ClearAnchors();div:SetAnchor(TOPLEFT,library,TOPLEFT,8,42)
            search:ClearAnchors();search:SetAnchor(TOPLEFT,library,TOPLEFT,15,4)
        end
    end
end
local function initialize(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocFertigkeitenSavedVars",1,nil,{enabled=true,scale=.90,height=860})
    c=ZO_Skills
    if not c or not SKILLS_FRAGMENT then return end
    list=c:GetNamedChild("SkillList")
    treeContainer=c:GetNamedChild("SkillLinesContainer")
    nativeBackground=ZO_SharedRightPanelBackground
    -- A mouse-transparent decoration only. No native skill rows, tree, callbacks or
    -- protected ability data are created, moved, rescaled or refreshed by this code.
    local skillDecoration=WM:CreateTopLevelWindow(A.."NativeDecoration")
    skillDecoration:SetAnchor(TOPLEFT,c,TOPLEFT,-6,-4)
    skillDecoration:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,6,46)
    skillDecoration:SetMouseEnabled(false)
    skillDecoration:SetDrawTier(DT_HIGH)
    skillDecoration:SetHidden(true)
    local outline=frameBox("NativeOutline",skillDecoration,0,0,0,0)
    outline:SetAnchorFill(skillDecoration)
    outline:SetDrawLayer(DL_OVERLAY)
    outline:SetMouseEnabled(false)
    -- Independent background behind the native skills, not their rows or handlers.
    local movingBackground=WM:CreateTopLevelWindow(A.."NativeMovingBackground")
    movingBackground:SetAnchor(TOPLEFT,skillDecoration,TOPLEFT,0,0)
    movingBackground:SetAnchor(BOTTOMRIGHT,skillDecoration,BOTTOMRIGHT,0,0)
    movingBackground:SetDrawTier(DT_LOW)
    movingBackground:SetDrawLayer(DL_BACKGROUND)
    movingBackground:SetMouseEnabled(false)
    movingBackground:SetHidden(true)
    local fill=WM:CreateControl(A.."NativeMovingFill",movingBackground,CT_TEXTURE)
    fill:SetAnchorFill(movingBackground)
    fill:SetColor(.028,.033,.055,.86)
    fill:SetMouseEnabled(false)
    local nativeBgAlphas={}
    local function hideStationaryBackground(hide)
        if hide then
            for _,name in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedRightPanelBackground"}) do
                local bg=_G[name]
                if bg and not bg:IsHidden() then
                    for i=1,bg:GetNumChildren() do
                        local child=bg:GetChild(i)
                        if child and child.GetAlpha and child.SetAlpha then
                            if nativeBgAlphas[child]==nil then nativeBgAlphas[child]=child:GetAlpha() end
                            child:SetAlpha(0)
                        end
                    end
                end
            end
        else
            for child,alpha in pairs(nativeBgAlphas) do child:SetAlpha(alpha) end
            nativeBgAlphas={}
        end
        movingBackground:SetHidden(not hide)
    end
    -- Isolated movement experiment: translate the native top-level anchors only.
    -- No skill data, list refresh, native handlers, tree or scale modifications.
    local moveHandle=WM:CreateTopLevelWindow(A.."NativeMoveHandle")
    moveHandle:SetAnchor(BOTTOMLEFT,c,TOPLEFT,0,-5)
    moveHandle:SetDimensions(186,25)
    moveHandle:SetDrawTier(DT_HIGH)
    moveHandle:SetMouseEnabled(true)
    moveHandle:SetHidden(true)
    local moveBox=frameBox("NativeMoveBox",moveHandle,.045,.048,.075,.98)
    moveBox:SetAnchorFill(moveHandle)
    local moveText=WM:CreateControl(A.."NativeMoveText",moveHandle,CT_LABEL)
    moveText:SetAnchorFill(moveHandle)
    moveText:SetFont("ZoFontGameBold")
    moveText:SetColor(goldR,goldG,goldB,1)
    moveText:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    moveText:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    moveText:SetText(tr("HAVOC / VERSCHIEBEN","HAVOC / MOVE"))
    moveText:SetMouseEnabled(false)
    local nativeAnchors,baseLeft,baseTop
    local skillBarOriginal,skillTitleOriginal
    local function attachNativeSkillBar()
        local bar=ZO_MainMenuSceneGroupBar
        if not bar then return end
        if not skillBarOriginal then
            local anchors=readAnchors(bar)
            if #anchors==0 then return end
            skillBarOriginal={control=bar,anchors=anchors}
        end
        -- Keep the original label, tabs and handlers; move the header with ZO_Skills.
        bar:ClearAnchors()
        bar:SetAnchor(BOTTOMRIGHT,c,TOPRIGHT,0,-34)
        local sharedTitle=ZO_SharedTitle
        if sharedTitle then
            if not skillTitleOriginal then
                local anchors=readAnchors(sharedTitle)
                if #anchors>0 then
                    skillTitleOriginal={control=sharedTitle,anchors=anchors,width=sharedTitle:GetWidth()}
                end
            end
            if skillTitleOriginal then
                -- Native window title has 50 px label padding and 60 px divider inset.
                sharedTitle:ClearAnchors()
                sharedTitle:SetWidth(c:GetWidth()+110)
                sharedTitle:SetAnchor(BOTTOMLEFT,c,TOPLEFT,-50,-34)
            end
        end
    end
    local function restoreNativeSkillBar()
        if skillTitleOriginal then
            skillTitleOriginal.control:SetWidth(skillTitleOriginal.width)
            restoreAnchors(skillTitleOriginal.control,skillTitleOriginal.anchors)
            skillTitleOriginal=nil
        end
        if skillBarOriginal then
            restoreAnchors(skillBarOriginal.control,skillBarOriginal.anchors)
            skillBarOriginal=nil
        end
    end
    local offsetX,offsetY=0,0
    local function stopNativeMove()
        moveHandle:SetHandler("OnUpdate",nil)
    end
    local function restoreNativeMove()
        stopNativeMove()
        if nativeAnchors then
            restoreAnchors(c,nativeAnchors)
            nativeAnchors=nil
        end
        offsetX,offsetY=0,0
    end
    moveHandle:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not sv.enabled or c:IsHidden() then return end
        if not nativeAnchors then
            nativeAnchors=readAnchors(c)
            if #nativeAnchors==0 then nativeAnchors=nil;return end
            baseLeft,baseTop=c:GetLeft(),c:GetTop()
        end
        local mx,my=GetUIMousePosition()
        local startX,startY=offsetX,offsetY
        moveHandle:SetHandler("OnUpdate",function()
            if not nativeAnchors or c:IsHidden() then stopNativeMove();return end
            local x,y=GetUIMousePosition()
            local minX,maxX=10-baseLeft,math.max(10,GuiRoot:GetWidth()-c:GetWidth()-10)-baseLeft
            local minY,maxY=math.min(100,baseTop)-baseTop,math.max(100,GuiRoot:GetHeight()-c:GetHeight()-50)-baseTop
            offsetX=math.max(minX,math.min(maxX,startX+x-mx))
            offsetY=math.max(minY,math.min(maxY,startY+y-my))
            c:ClearAnchors()
            for _,a in ipairs(nativeAnchors) do
                c:SetAnchor(a[1],a[2],a[3],(a[4] or 0)+offsetX,(a[5] or 0)+offsetY,a[6])
            end
        end)
    end)
    moveHandle:SetHandler("OnMouseUp",function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then stopNativeMove() end
    end)
    local function refreshDecoration()
        local hidden=not sv.enabled or c:IsHidden() or not SKILLS_FRAGMENT:IsShowing()
        skillDecoration:SetHidden(hidden)
        moveHandle:SetHidden(hidden)
        hideStationaryBackground(not hidden);if hidden then restoreNativeMove();restoreNativeSkillBar() else attachNativeSkillBar() end
    end
    SKILLS_FRAGMENT:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_FRAGMENT_SHOWN then refreshDecoration()
        elseif state==SCENE_FRAGMENT_HIDING or state==SCENE_FRAGMENT_HIDDEN then
            moveHandle:SetHidden(true);skillDecoration:SetHidden(true);hideStationaryBackground(false);restoreNativeMove();restoreNativeSkillBar()
        end
    end)
    local scribing=SCENE_MANAGER:GetScene("scribingLibraryKeyboard")
    if scribing then
        scribingPanels={
            {id="ScribingRight",bg=ZO_SharedRightPanelBackground,label=tr("HAVOC / SCHRIFTLEHRE","HAVOC / SCRIBING")},
            {id="ScribingLeft",bg=ZO_SharedMediumLeftPanelBackground,label=tr("SCHRIFTLEHRE / INFO","SCRIBING / INFO")}
        }
        scribing:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_SHOWING then
                scribingActive=true;applyScribing(true)
            elseif state==SCENE_SHOWN then
                scribingActive=true;applyScribing()
            elseif state==SCENE_HIDING then scribingActive=false
            elseif state==SCENE_HIDDEN then scribingActive=false;restoreScribing() end
        end)
    end
    if MEDIUM_LEFT_PANEL_BG_FRAGMENT then
        MEDIUM_LEFT_PANEL_BG_FRAGMENT:RegisterCallback("StateChange",function(_,state)
            if scribingActive and sv.enabled and (state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN) and scribingPanels[2] then
                skinScribingPanel(scribingPanels[2],true)
            end
        end)
    end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then
            stopNativeMove();stopDrag();if advisorHeader then advisorHeader:SetHandler("OnUpdate",nil) end
            for _,p in ipairs(scribingPanels) do
                if p.dragHandle then p.dragHandle:SetHandler("OnUpdate",nil) end
                if p.heightGrip then p.heightGrip:SetHandler("OnUpdate",nil) end
            end
        end
    end) end
    SLASH_COMMANDS["/havocfertigkeiten"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then restoreNativeMove();refreshDecoration()
        elseif input=="off" then sv.enabled=false;refreshDecoration();restore();restoreScribing()
        elseif input=="on" then sv.enabled=true;refreshDecoration();applyScribing()
        else SCENE_MANAGER:Show("skills") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,initialize)