local A="HavocSpielerhandel"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag
local windows,snapshots={},{}
local goldR,goldG,goldB=.94,.77,.39
local en=false
local function tr(de,enText) return en and enText or de end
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
local function remember(c)
    if c and not snapshots[c] then snapshots[c]={anchors=anchors(c),alpha=c:GetAlpha()} end
    return c
end
local function hideTextures(bg)
    if not bg then return end
    for _,name in ipairs({"Left","Right","Top","Bottom","Center","Label","Divider","BG"}) do
        local c=bg:GetNamedChild(name)
        if c then remember(c);c:SetAlpha(0) end
    end
end
local function box(name,parent,r,g,b,a)
    local c=WM:CreateControl(A..name,parent,CT_BACKDROP)
    c:SetCenterColor(r,g,b,a);c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(goldR,goldG,goldB,.92);c:SetMouseEnabled(false)
    return c
end
local function stop()
    if drag then drag.handle:SetHandler("OnUpdate",nil);drag=nil end
end
local function makeWindow(id)
    local p=windows[id]
    if p then return p end
    p={id=id};windows[id]=p
    local root=WM:CreateTopLevelWindow(A..id.."Root")
    root:SetDrawTier(DT_LOW);root:SetDrawLayer(DL_BACKGROUND);root:SetMouseEnabled(false)
    p.root=root
    p.frame=box(id.."Frame",root,.028,.033,.055,.94)
    p.frame:SetAnchor(TOPLEFT,root,TOPLEFT,-4,-38);p.frame:SetAnchor(BOTTOMRIGHT,root,BOTTOMRIGHT,4,8)
    p.frame:SetDrawLayer(DL_BACKGROUND)
    p.header=box(id.."Header",root,.045,.048,.075,.98)
    p.header:SetAnchor(TOPLEFT,root,TOPLEFT,-4,-38);p.header:SetAnchor(TOPRIGHT,root,TOPRIGHT,4,-38)
    p.header:SetHeight(31);p.header:SetDrawLayer(DL_OVERLAY)
    p.title=WM:CreateControl(A..id.."Title",p.header,CT_LABEL)
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,8,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-8,0)
    p.title:SetFont("ZoFontGameBold");p.title:SetColor(goldR,goldG,goldB,1);p.title:SetVerticalAlignment(TEXT_ALIGN_CENTER);p.title:SetDrawLayer(DL_OVERLAY);p.title:SetDrawLevel(3)
    p.title:SetMouseEnabled(false)
    p.handle=WM:CreateTopLevelWindow(A..id.."Handle");p.handle:SetAnchorFill(p.header);p.handle:SetDrawTier(DT_HIGH);p.handle:SetMouseEnabled(true)
    p.handle:SetHandler("OnMouseDown",function(_,button)
        if not active or button~=MOUSE_BUTTON_INDEX_LEFT or not p.move then return end
        stop()
        local mx,my=GetUIMousePosition();local dx,dy=mx-root:GetLeft(),my-root:GetTop()
        drag={handle=p.handle}
        p.handle:SetHandler("OnUpdate",function()
            if not active then stop();return end
            local x,y=GetUIMousePosition();p.move(x-dx,y-dy)
        end)
    end)
    p.handle:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    root:SetHidden(true);p.handle:SetHidden(true)
    return p
end
local function hideWindow(p)
    if not p then return end
    p.root:SetHidden(true);p.handle:SetHidden(true)
end
local function place(p,x,y,w,h,title,move)
    local root=p.root
    p.title:SetText(title)
    root:SetDimensions(w,h)
    local function set(x,y)
        x=math.max(8,math.min(x,math.max(8,GuiRoot:GetWidth()-w-8)))
        y=math.max(43,math.min(y,math.max(43,GuiRoot:GetHeight()-h-18)))
        root:ClearAnchors();root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
        local pos=sv.positions[p.id] or {};sv.positions[p.id]=pos;pos.x,pos.y=x,y
        if move then move(root) end
    end
    p.move=set
    local pos=sv.positions[p.id] or {}
    set(pos.x or x,pos.y or y)
    root:SetHidden(false);p.handle:SetHidden(false)
end
local function attach(c,p,offsetX,offsetY,point)
    if not c then return end
    remember(c);c:ClearAnchors();c:SetAnchor(point or TOPLEFT,p.root,point or TOPLEFT,offsetX or 0,offsetY or 0)
end
local function attachGrid(p) end
local function hideGrid(p)
    if not p.grid then return end
    p.grid:SetHidden(true);p.grid:SetHandler("OnUpdate",nil)
    if p.nativeList and p.nativeListHidden~=nil then
        p.nativeList:SetHidden(p.nativeListHidden)
        p.nativeList:SetAlpha(p.nativeListAlpha or 1)
    end
    p.nativeList=nil;p.nativeListHidden=nil;p.nativeListAlpha=nil
    for _,cell in ipairs(p.gridCells or {}) do
        cell.slot:SetHidden(true);cell.slot:SetMouseEnabled(false);cell.key=nil
    end
end
local refreshGrid
local function showGrid(p)
    if not active then return end
    local inv=ZO_PlayerInventory
    local list=inv and inv:GetNamedChild("List")
    if not list or not list.data or not list.contents or inv:IsHidden() then return end
    attachGrid(p)
    if not p.grid then
        p.grid=WM:CreateControl(A.."AttachmentGrid",inv,CT_CONTROL)
        p.grid:SetDrawTier(DT_HIGH);p.grid:SetDrawLayer(DL_CONTROLS);p.grid:SetMouseEnabled(true)
        p.grid:SetAnchorFill(list)
        p.gridCells={};p.page=0
        local background=box("AttachmentGridBackground",p.grid,.025,.028,.049,.99)
        background:SetAnchorFill(p.grid);background:SetDrawLayer(DL_BACKGROUND);p.gridBackground=background
        p.pageLabel=WM:CreateControl(A.."AttachmentGridCount",p.grid,CT_LABEL)
        p.pageLabel:SetFont("ZoFontGameSmall");p.pageLabel:SetColor(goldR,goldG,goldB,1)
        p.pageLabel:SetAnchor(BOTTOM,p.grid,BOTTOM,0,-6)
        local function wheel(_,d)
            if d~=0 and GetCursorContentType()==MOUSE_CONTENT_EMPTY then
                p.page=math.max(0,(p.page or 0)+(d<0 and 1 or -1));refreshGrid(p)
            end
        end
        p.grid:SetHandler("OnMouseWheel",wheel)
        p.gridWheel=wheel
    end
    if p.nativeList~=list then
        p.nativeList=list;p.nativeListHidden=list:IsHidden();p.nativeListAlpha=list:GetAlpha()
    end
    p.grid:SetHidden(false)
    local last=0
    p.grid:SetHandler("OnUpdate",function(_,now)
        if now-last>=.20 then last=now;refreshGrid(p) end
    end)
    refreshGrid(p)
end
refreshGrid=function(p)
    if not active or not p.grid or not p.nativeList then return end
    if GetCursorContentType()~=MOUSE_CONTENT_EMPTY then return end
    attachGrid(p)
    local grid,list=p.grid,p.nativeList
    local w,h=grid:GetWidth(),grid:GetHeight()
    if w<200 or h<100 then return end
    local entries={}
    for _,raw in ipairs(ZO_ScrollList_GetDataList(list) or {}) do
        local d=raw.data
        if d and type(d.bagId)=="number" and type(d.slotIndex)=="number" then entries[#entries+1]=raw end
    end
    -- GetWidth/Height reflect scaled screen geometry; child offsets use local units.
    local scale=math.max(.1,ZO_PlayerInventory:GetScale())
    w,h=w/scale,h/scale
    local cols=8;local gap=4;local size=math.min(76,math.floor((w-16-(cols-1)*gap)/cols))
    local step=size+gap;local rows=math.max(1,math.floor((h-72)/step))
    local used=cols*size+(cols-1)*gap
    local left=math.max(8,math.floor((w-used)/2))
    p.page=math.max(0,math.min(p.page or 0,math.max(0,math.ceil(#entries/cols)-rows)))
    for i=1,rows*cols do
        local cell=p.gridCells[i]
        if not cell then
            local tile=WM:CreateControl(A.."AttachmentTile"..i,grid,CT_CONTROL)
            tile:SetMouseEnabled(false)
            local bg=box("AttachmentTileBox"..i,tile,.055,.062,.083,.9);bg:SetAnchorFill(tile);bg:SetDrawLayer(DL_BACKGROUND);bg:SetEdgeTexture("",2,2,2,0)
            local slot=WM:CreateControlFromVirtual(A.."AttachmentSlot"..i,tile,"ZO_InventorySlot")
            slot:SetAnchorFill(tile);slot:SetHandler("OnMouseWheel",p.gridWheel)
            cell={tile=tile,bg=bg,slot=slot};p.gridCells[i]=cell
        end
        cell.tile:ClearAnchors()
        cell.tile:SetAnchor(TOPLEFT,grid,TOPLEFT,left+((i-1)%cols)*step,8+math.floor((i-1)/cols)*step)
        cell.tile:SetDimensions(size,size);cell.tile:SetHidden(false)
        local raw=entries[p.page*cols+i];local d=raw and raw.data
        local icon,num,usable,locked,link
        if d then
            local unused
            icon,num,unused,usable,locked=GetItemInfo(d.bagId,d.slotIndex)
            link=GetItemLink(d.bagId,d.slotIndex,LINK_STYLE_DEFAULT)
        end
        if d and icon and num and num>0 and link and link~="" then
            local q=d.displayQuality or d.quality or 0
            local key=table.concat({d.bagId,d.slotIndex,link,num,tostring(locked),tostring(usable),tostring(q)},"|")
            cell.tile.dataEntry=raw
            if key~=cell.key then
                if cell.key and MouseIsOver(cell.slot) then ZO_InventorySlot_OnMouseExit(cell.slot) end
                ZO_Inventory_BindSlot(cell.slot,SLOT_TYPE_ITEM,d.slotIndex,d.bagId)
                ZO_Inventory_SetupSlot(cell.slot,num,icon,usable,locked)
                cell.key=key
            end
            local r,g,b=GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS,q)
            if r then cell.bg:SetEdgeColor(r,g,b,1) else cell.bg:SetEdgeColor(goldR,goldG,goldB,.8) end
            cell.slot:SetHidden(false);cell.slot:SetMouseEnabled(true)
        else
            if cell.key and MouseIsOver(cell.slot) then ZO_InventorySlot_OnMouseExit(cell.slot) end
            cell.slot:SetHidden(true);cell.slot:SetMouseEnabled(false);cell.key=nil;cell.tile.dataEntry=nil
            cell.bg:SetEdgeColor(goldR,goldG,goldB,.36)
        end
    end
    for i=rows*cols+1,#p.gridCells do
        local c=p.gridCells[i];c.tile:SetHidden(true);c.slot:SetHidden(true);c.slot:SetMouseEnabled(false);c.key=nil
    end
    local first,last=p.gridCells[1],p.gridCells[rows*cols]
    if first and last and p.gridBackground then
        local bg=p.gridBackground
        bg:SetDrawLevel(0)
        bg:ClearAnchors();bg:SetAnchor(TOPLEFT,first.tile,TOPLEFT,-6,-6)
        bg:SetAnchor(BOTTOMRIGHT,last.tile,BOTTOMRIGHT,6,28)
        p.pageLabel:ClearAnchors();p.pageLabel:SetAnchor(BOTTOM,bg,BOTTOM,0,-5)
    end
    p.pageLabel:SetText(#entries==0 and tr("Keine handelbaren Gegenstaende","No tradeable items") or string.format("%d-%d / %d",p.page*cols+1,math.min(#entries,(p.page+rows)*cols),#entries))
    -- Keep the native list logically visible; ESO skips sorting/filtering hidden lists.
    list:SetAlpha(0)
end
local function sync()
    if not active then return end
    local c=ZO_Trade
    local bg=ZO_SharedRightPanelBackground
    if not c or not bg then return end
    local p=makeWindow("Trade")
    place(p,c:GetLeft()-15,c:GetTop()-10,970,750,tr("HAVOC / HANDEL","HAVOC / TRADE"),function(root)
        attach(c,p,15,10)
        remember(bg);bg:ClearAnchors();bg:SetAnchor(TOPRIGHT,root,TOPRIGHT,-12,0);hideTextures(bg)
        hideTextures(ZO_SharedRightBackground);hideTextures(ZO_SharedTitle)
    end)
    showGrid(p)
end
local function show()
    if not sv.enabled then return end
    active=true
    sync()
    zo_callLater(function() if active then sync() end end,100)
    zo_callLater(function() if active then sync() end end,350)
end
local function restore()
    active=false;stop()
    for _,p in pairs(windows) do hideGrid(p);hideWindow(p) end
    for c,s in pairs(snapshots) do c:SetAlpha(s.alpha);setAnchors(c,s.anchors) end
    snapshots={}
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocSpielerhandelSavedVars",1,nil,{enabled=true,positions={}})
    local scene=SCENE_MANAGER:GetScene("trade")
    if scene then scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING or state==SCENE_SHOWN then show()
        elseif state==SCENE_HIDDEN then restore() end
    end) end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocspielerhandel"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.positions={};if active then sync() end
        elseif input=="off" then sv.enabled=false;restore()
        elseif input=="on" then sv.enabled=true;if scene and scene:IsShowing() then show() end
        else d(tr("Spielerhandel oeffnen.","Open player trade.")) end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)