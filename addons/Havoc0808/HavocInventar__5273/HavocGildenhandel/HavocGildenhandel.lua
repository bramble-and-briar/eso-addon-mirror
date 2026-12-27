local A="HavocGildenhandel"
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
local function sellInventoryStatus()
    if not TRADING_HOUSE or not TRADING_HOUSE:IsInSellMode() or not INVENTORY_FRAGMENT or not INVENTORY_FRAGMENT:IsShowing() then return end
    local inv=PLAYER_INVENTORY and PLAYER_INVENTORY.inventories and PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK]
    local list=inv and inv.listView
    if not list or not IsItemSellableOnTradingHouse then return end
    local eligible=0
    for slot=0,GetBagSize(BAG_BACKPACK)-1 do
        if GetItemLink(BAG_BACKPACK,slot)~="" and IsItemSellableOnTradingHouse(BAG_BACKPACK,slot) then eligible=eligible+1 end
    end
    return eligible,#ZO_ScrollList_GetDataList(list)
end
local function refreshSellInventory()
    local eligible,shown=sellInventoryStatus()
    if eligible and eligible>0 and shown==0 and PLAYER_INVENTORY.UpdateList then
        PLAYER_INVENTORY:UpdateList(INVENTORY_BACKPACK,true)
    end
end
local function syncSecondary()
    if not active then return end
    local mode=TRADING_HOUSE and TRADING_HOUSE:GetCurrentMode()
    local history=ZO_TradingHouseSearchHistoryTopLevel_Keyboard
    local bg=ZO_SharedMediumLeftPanelBackground
    if mode==ZO_TRADING_HOUSE_MODE_BROWSE and history and bg then
        local p=makeWindow("History")
        place(p,math.max(12,bg:GetLeft()),bg:GetTop(),380,515,tr("HAVOC / SUCHVERLAUF","HAVOC / SEARCH HISTORY"),function(root)
            attach(bg,p,0,20);hideTextures(bg)
            local divider=history:GetNamedChild("TitleDivider")
            if divider then remember(divider);divider:SetAlpha(0) end
        end)
    else
        hideWindow(windows.History)
        local function restoreOne(c)
            local saved=c and snapshots[c]
            if saved then c:SetAlpha(saved.alpha);setAnchors(c,saved.anchors);snapshots[c]=nil end
        end
        if bg then
            restoreOne(bg)
            for _,name in ipairs({"Left","Right","Top","Bottom","Center","Label","Divider","BG"}) do restoreOne(bg:GetNamedChild(name)) end
        end
        if history then restoreOne(history:GetNamedChild("TitleDivider")) end
    end
    -- Keep the shared backpack and its search, category and sell controls native.
    hideWindow(windows.Inventory)
end
local function sync()
    if not active then return end
    local c=ZO_TradingHouse
    if c then
        local p=makeWindow("Station")
        local w,h=970,790
        place(p,c:GetLeft()-20,c:GetTop()-50,w,h,tr("HAVOC / GILDENHANDEL","HAVOC / GUILD TRADER"),function(root)
            attach(c,p,20,50)
            hideTextures(ZO_SharedRightBackground)
            hideTextures(ZO_SharedTreeUnderlay)
            local title=c:GetNamedChild("Title")
            if title then
                remember(title);title:ClearAnchors();title:SetAnchor(TOPLEFT,root,TOPLEFT,-30,0)
                local divider=title:GetNamedChild("Divider");if divider then remember(divider);divider:SetAlpha(0) end
            end
        end)
    end
    syncSecondary()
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
    for _,p in pairs(windows) do hideWindow(p) end
    for c,s in pairs(snapshots) do c:SetAlpha(s.alpha);setAnchors(c,s.anchors) end
    snapshots={}
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocGildenhandelSavedVars",1,nil,{enabled=true,positions={}})
    if TRADING_HOUSE_SCENE then
        TRADING_HOUSE_SCENE:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_SHOWING or state==SCENE_SHOWN then show()
            elseif state==SCENE_HIDDEN then restore() end
        end)
    end
    for _,name in ipairs({"TRADING_HOUSE_SEARCH_HISTORY_KEYBOARD_FRAGMENT","INVENTORY_FRAGMENT"}) do
        local fragment=_G[name]
        if fragment then fragment:RegisterCallback("StateChange",function(_,state)
            if active then
                zo_callLater(syncSecondary,60)
                if fragment==INVENTORY_FRAGMENT and state==SCENE_FRAGMENT_SHOWN then
                    zo_callLater(function() if active then refreshSellInventory() end end,180)
                end
            end
        end) end
    end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocgildenhandel"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.positions={};if active then sync() end
        elseif input=="check" then
            local eligible,shown=sellInventoryStatus()
            if eligible then d("Havoc: "..eligible.." / "..shown.." (handelbar / Liste)");refreshSellInventory() else d(tr("Verkauf öffnen.","Open selling tab.")) end
        elseif input=="off" then sv.enabled=false;restore()
        elseif input=="on" then sv.enabled=true;if TRADING_HOUSE_SCENE and TRADING_HOUSE_SCENE:IsShowing() then show() end
        else d(tr("Gildenhaendler benutzen.","Interact with a guild trader.")) end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)