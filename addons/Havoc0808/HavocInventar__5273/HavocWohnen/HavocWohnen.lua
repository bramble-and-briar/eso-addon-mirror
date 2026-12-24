local A="HavocWohnen"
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
local sceneKey
local browserPanels={"ZO_HousingFurniturePlacementPanel_KeyboardTopLevel","ZO_HousingFurnitureProductsPanel_KeyboardTopLevel","ZO_HousingFurnitureRetrievalPanel_KeyboardTopLevel","ZO_HousingFurnitureSettingsPanel_Keyboard_TL"}
local pathPanels={"ZO_HousingPathChangeObject_KeyboardTopLevel","ZO_HousingPathSettingsPanel_KeyboardTopLevel"}
local function syncInfo()
    if not active then return end
    local c=ZO_HouseInformation_KeyboardTopLevel
    local bg=ZO_SharedMediumShortLeftPanelBackground
    if not c or not bg or not (HOUSE_INFORMATION_FRAGMENT and HOUSE_INFORMATION_FRAGMENT:IsShowing()) then hideWindow(windows.Info);return end
    local p=makeWindow("Info")
    place(p,math.max(12,bg:GetLeft()),bg:GetTop(),370,535,tr("HAVOC / HEIMUEBERSICHT","HAVOC / HOUSE OVERVIEW"),function(root)
        hideTextures(bg)
        remember(c);c:ClearAnchors()
        c:SetAnchor(TOPLEFT,root,TOPLEFT,12,0)
        c:SetAnchor(BOTTOMLEFT,root,BOTTOMLEFT,12,0)
    end)
end
local function sync()
    if not active then return end
    local bg=ZO_SharedRightBackground
    if not bg then return end
    local p=makeWindow("Housing")
    place(p,bg:GetLeft(),bg:GetTop(),970,760,sceneKey=="Path" and tr("HAVOC / PFAD","HAVOC / PATH") or tr("HAVOC / WOHNEN","HAVOC / HOUSING"),function(root)
        for _,b in ipairs({ZO_SharedRightBackground,ZO_SharedRightPanelBackground}) do
            if b then remember(b);b:ClearAnchors();b:SetAnchor(TOPRIGHT,root,TOPRIGHT,-5,0);hideTextures(b) end
        end
        hideTextures(ZO_SharedTitle);hideTextures(ZO_SharedTreeUnderlay)
        local panelNames=sceneKey=="Path" and pathPanels or browserPanels
        for _,name in ipairs(panelNames) do
            local c=_G[name]
            if c then remember(c);c:ClearAnchors();c:SetAnchor(TOPLEFT,root,TOPLEFT,15,45);c:SetAnchor(BOTTOMRIGHT,root,BOTTOMRIGHT,-15,-15) end
        end
    end)
    syncInfo()
end
local function restore()
    active=false;sceneKey=nil;stop()
    for _,p in pairs(windows) do hideWindow(p) end
    for c,s in pairs(snapshots) do c:SetAlpha(s.alpha);setAnchors(c,s.anchors) end
    snapshots={}
end
local function show(key)
    if not sv.enabled then return end
    if active and sceneKey~=key then restore() end
    active=true;sceneKey=key
    sync()
    zo_callLater(function() if active and sceneKey==key then sync() end end,100)
    zo_callLater(function() if active and sceneKey==key then sync() end end,350)
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocWohnenSavedVars",1,nil,{enabled=true,positions={}})
    local scenes={Browser=SCENE_MANAGER:GetScene("keyboard_housing_furniture_scene"),Path=SCENE_MANAGER:GetScene("keyboard_housing_path_settings_scene")}
    for key,scene in pairs(scenes) do
        local k=key
        if scene then scene:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_SHOWING or state==SCENE_SHOWN then show(k)
            elseif state==SCENE_HIDDEN and sceneKey==k then restore() end
        end) end
    end
    if HOUSE_INFORMATION_FRAGMENT then HOUSE_INFORMATION_FRAGMENT:RegisterCallback("StateChange",function() if active then zo_callLater(syncInfo,50) end end) end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocwohnen"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.positions={};if active then sync() end
        elseif input=="off" then sv.enabled=false;restore()
        elseif input=="on" then sv.enabled=true;for key,scene in pairs(scenes) do if scene:IsShowing() then show(key);break end end
        else d(tr("Einrichtungseditor benutzen.","Open the housing editor.")) end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)