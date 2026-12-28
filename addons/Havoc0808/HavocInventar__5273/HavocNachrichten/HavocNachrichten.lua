local A="HavocNachrichten"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag,ready
local panels={}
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
local function box(name,parent,r,g,b,a)
    local v=WM:CreateControl(A..name,parent,CT_BACKDROP)
    v:SetCenterColor(r,g,b,a);v:SetEdgeTexture("",1,1,1,0);v:SetEdgeColor(gR,gG,gB,.9);v:SetMouseEnabled(false)
    return v
end
local function attachGrid(p)
    local inv=ZO_PlayerInventory
    if not inv or not p.original then return end
    local _,_,relative=inv:GetAnchor(0)
    if relative~=p.c then
        inv:ClearAnchors()
        inv:SetAnchor(TOPRIGHT,p.c,TOPRIGHT,-12,0)
        inv:SetAnchor(BOTTOMRIGHT,p.c,BOTTOMRIGHT,-12,-54)
    end
    local divider=inv:GetNamedChild("FilterDivider")
    if divider then
        if not p.childAnchors[divider] then p.childAnchors[divider]=anchors(divider) end
        local _,_,target=divider:GetAnchor(0)
        if target~=inv then divider:ClearAnchors();divider:SetAnchor(TOP,inv,TOP,0,66) end
    end
end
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
    if not p.original or p.id~="Send" then return end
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
        p.pageLabel:SetFont("ZoFontGameSmall");p.pageLabel:SetColor(gR,gG,gB,1)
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
    if active~=p or not p.original or not p.grid or not p.nativeList then return end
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
            if r then cell.bg:SetEdgeColor(r,g,b,1) else cell.bg:SetEdgeColor(gR,gG,gB,.8) end
            cell.slot:SetHidden(false);cell.slot:SetMouseEnabled(true)
        else
            if cell.key and MouseIsOver(cell.slot) then ZO_InventorySlot_OnMouseExit(cell.slot) end
            cell.slot:SetHidden(true);cell.slot:SetMouseEnabled(false);cell.key=nil;cell.tile.dataEntry=nil
            cell.bg:SetEdgeColor(gR,gG,gB,.36)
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
    p.pageLabel:SetText(#entries==0 and tr("Keine versendbaren Gegenstaende","No mailable items") or string.format("%d-%d / %d",p.page*cols+1,math.min(#entries,(p.page+rows)*cols),#entries))
    -- Keep the native list logically visible; ESO skips sorting/filtering hidden lists.
    list:SetAlpha(0)
end
local function reflowInbox(p)
    if not p or p.id~="Inbox" or not p.original then return end
    local tree=MAIL_INBOX and MAIL_INBOX.navigationTree
    if tree and tree.OnScreenResized then tree:OnScreenResized() end
end
local function layout(p,save)
    local c,o=p.c,p.original
    if not o then return end
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local base=o.scale or 1
    local maxFactor=math.min(1.7,(sw-36)/(o.width*base),(sh-125)/(660*base))
    -- Nested native Scroll controls can clip their children after root scaling.
    -- Keep Inbox at native scale whenever the display can accommodate it.
    local factor=math.max(.5,math.min(maxFactor,p.id=="Inbox" and 1 or (tonumber(sv.scale) or .90)))
    local scale=factor*base
    local h=math.max(math.min(660,(sh-120)/scale),math.min(tonumber(sv.height) or 760,(sh-120)/scale))
    local resized=c:GetHeight()~=h or c:GetScale()~=scale
    c:SetHeight(h);c:SetScale(scale)
    if resized and p.id=="Inbox" then
        reflowInbox(p)
        zo_callLater(function() if active==p and p.original then reflowInbox(p) end end,0)
    end
    local x=math.max(18,math.min(tonumber(sv.x) or sw-(o.width+20)*scale-16,math.max(18,sw-(o.width+20)*scale)))
    local y=math.max(55*scale+25,math.min(tonumber(sv.y) or math.max(115,(sh-h*scale)/2),math.max(55*scale+25,sh-(h+15)*scale)))
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    p.title:SetText(tr("HAVOC / NACHRICHTEN","HAVOC / MAIL").."  |  "..tr(p.de,p.en).."  "..math.floor(factor*100+.5).."%")
    if p.bar then
        local bar=p.bar.c
        bar:SetScale(scale*.72);bar:ClearAnchors();bar:SetAnchor(RIGHT,p.header,RIGHT,-7,0)
    end
    for _,extra in ipairs(p.extraScales or {}) do extra.c:SetScale(scale) end
    if p.id=="Send" then attachGrid(p) end
    if save then sv.x,sv.y,sv.height=x,y,h;if p.id~="Inbox" then sv.scale=factor end end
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
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-130,0)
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
        if p.original and p.id~="Inbox" and not drag and d~=0 then sv.scale=(tonumber(sv.scale) or .90)+(d>0 and .05 or -.05);layout(p,true) end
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
    if p.id=="Inbox" then
        p.divider=WM:CreateControl(A.."InboxDivider",c,CT_TEXTURE)
        p.divider:SetAnchor(TOPLEFT,c,TOPLEFT,390,4);p.divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,390,-4)
        p.divider:SetWidth(1);p.divider:SetColor(gR,gG,gB,.44);p.divider:SetDrawLayer(DL_BACKGROUND);p.divider:SetMouseEnabled(false)
    end
end
local function hideNative(p)
    p.hidden={}
    for _,name in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedTitle","ZO_SharedRightPanelTitle"}) do
        local v=_G[name]
        if v then for _,n in ipairs({"Left","Right","Label","Divider"}) do
            local child=v:GetNamedChild(n)
            if child then p.hidden[child]=child:GetAlpha();child:SetAlpha(0) end
        end end
    end
end
-- ESO creates the alternating list stripes after its mail rows.
-- On the scaled Havoc window their native draw order can cover subject text.
-- Suppress only these decorative textures, including newly recycled stripes.
local function hideInboxStripes(p)
    if not p or p.id~="Inbox" or not p.original then return end
    local pool=MAIL_INBOX and MAIL_INBOX.nodeBGControlPool
    if not pool or not pool.GetActiveObjects then return end
    p.stripes=p.stripes or {}
    for _,stripe in pairs(pool:GetActiveObjects()) do
        if p.stripes[stripe]==nil then p.stripes[stripe]=stripe:GetAlpha() end
        stripe:SetAlpha(0)
    end
end
local function restoreInboxStripes(p)
    for stripe,alpha in pairs(p.stripes or {}) do stripe:SetAlpha(alpha) end
    p.stripes=nil
end
local function restore(p)
    if not p or not p.original then return end
    if drag and drag.p==p then stop() end
    hideGrid(p);restoreInboxStripes(p)
    if p.bar then
        local b=p.bar;b.c:SetScale(b.scale);setAnchors(b.c,b.anchors)
        b.c:SetDrawTier(b.tier);b.c:SetDrawLayer(b.layer)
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
        local bar=ZO_MainMenuSceneGroupBar
        if bar then
            local label=bar:GetNamedChild("Label")
            p.bar={c=bar,anchors=anchors(bar),scale=bar:GetScale(),label=label,alpha=label and label:GetAlpha(),tier=bar:GetDrawTier(),layer=bar:GetDrawLayer()}
            bar:SetDrawTier(DT_HIGH);bar:SetDrawLayer(DL_OVERLAY)
            if label then label:SetAlpha(0) end
        end
        p.childAnchors={}
        p.extraScales={}
        if p.id=="Send" then
            local inv=ZO_PlayerInventory
            if inv then
                p.extraScales[#p.extraScales+1]={c=inv,scale=inv:GetScale(),tier=inv:GetDrawTier(),layer=inv:GetDrawLayer()}
                inv:SetDrawTier(DT_MEDIUM);inv:SetDrawLayer(DL_CONTROLS)
                p.childAnchors[inv]=anchors(inv);inv:ClearAnchors()
                inv:SetAnchor(TOPRIGHT,p.c,TOPRIGHT,-12,0)
                inv:SetAnchor(BOTTOMRIGHT,p.c,BOTTOMRIGHT,-12,-54)
            end
        else
            local msg=p.c:GetNamedChild("Message")
            if msg then
                for _,n in ipairs({"BGLeft","BGRight"}) do
                    local child=msg:GetNamedChild(n)
                    if child then p.hidden[child]=child:GetAlpha();child:SetAlpha(0) end
                end
                local pane=msg:GetNamedChild("Pane")
                local subject=msg:GetNamedChild("Subject")
                if pane and subject then
                    p.childAnchors[pane]=anchors(pane);pane:ClearAnchors()
                    pane:SetAnchor(TOPLEFT,subject,BOTTOMLEFT,0,24)
                    pane:SetAnchor(BOTTOMRIGHT,msg,BOTTOMRIGHT,-10,-180)
                end
            end
        end
    end
    layout(p,false)
    hideInboxStripes(p)
    reflowInbox(p)
    p.frame:SetHidden(false);p.header:SetHidden(false);p.grip:SetHidden(false)
    if p.divider then p.divider:SetHidden(false) end
    if p.id=="Send" then
        showGrid(p)
        zo_callLater(function() if active==p and p.original then showGrid(p) end end,100)
        zo_callLater(function() if active==p and p.original then showGrid(p) end end,400)
    end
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
    sv=ZO_SavedVars:NewAccountWide("HavocNachrichtenSavedVars",1,nil,{enabled=true,scale=.90,height=760})
    add("Inbox",ZO_MailInbox,MAIL_INBOX_FRAGMENT,"POSTEINGANG","INBOX")
    if MAIL_INBOX and MAIL_INBOX.RefreshData then
        ZO_PostHook(MAIL_INBOX,"RefreshData",function()
            hideInboxStripes(active);reflowInbox(active)
        end)
    end
    add("Send",ZO_MailSend,MAIL_SEND_FRAGMENT,"VERFASSEN","SEND")
    HavocNachrichtenActive=#panels>0
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocnachrichten"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;sv.height=760;sv.scale=.90;if active then layout(active,true) end
        elseif input=="off" then sv.enabled=false;restore(active)
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if not p.c:IsHidden() then apply(p);break end end
        else SCENE_MANAGER:Show("mailInbox") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)