local A="HavocGefaehrten"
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
local gearSlots={
    {"Head",EQUIP_SLOT_HEAD,"Kopf","Head",2,0},
    {"Shoulder",EQUIP_SLOT_SHOULDERS,"Schulter","Shoulder",1,1},
    {"Neck",EQUIP_SLOT_NECK,"Hals","Neck",3,1},
    {"Chest",EQUIP_SLOT_CHEST,"Brust","Chest",2,1},
    {"Belt",EQUIP_SLOT_WAIST,"Taille","Waist",2,2},
    {"Glove",EQUIP_SLOT_HAND,"Handschuh","Hands",1,2},
    {"Ring1",EQUIP_SLOT_RING1,"Ring 1","Ring 1",3,2},
    {"Leg",EQUIP_SLOT_LEGS,"Beine","Legs",2,3},
    {"Ring2",EQUIP_SLOT_RING2,"Ring 2","Ring 2",3,3},
    {"Foot",EQUIP_SLOT_FEET,"Fuesse","Feet",2,4},
    {"MainHand",EQUIP_SLOT_MAIN_HAND,"Waffe","Weapon",1,5},
    {"OffHand",EQUIP_SLOT_OFF_HAND,"Nebenhand","Off hand",3,5},
}
local function layoutGear(p,c)
    for _,name in ipairs({"Title","HeaderDivider","ApparelSectionText","PaperDoll","AccessoriesSection","WeaponsSection"}) do
        local v=c:GetNamedChild(name);if v then remember(v);v:SetAlpha(0) end
    end
    if not p.gear then
        local overlay=WM:CreateControl(A.."EquipmentDesign",p.root,CT_CONTROL)
        overlay:SetAnchorFill(p.root);overlay:SetMouseEnabled(false);overlay:SetDrawLayer(DL_CONTROLS)
        p.gear=overlay;p.cells={}
        local line=WM:CreateControl(A.."WeaponDivider",overlay,CT_TEXTURE)
        line:SetColor(goldR,goldG,goldB,.8);line:SetHeight(1)
        line:SetAnchor(TOPLEFT,overlay,TOPLEFT,12,339);line:SetAnchor(TOPRIGHT,overlay,TOPRIGHT,-12,339)
        local title=WM:CreateControl(A.."WeaponTitle",overlay,CT_LABEL)
        title:SetAnchor(TOP,overlay,TOP,0,341);title:SetFont("ZoFontGameSmall");title:SetColor(goldR,goldG,goldB,1);title:SetText(tr("Waffen","Weapons"))
    end
    for i,v in ipairs(gearSlots) do
        local slot=c:GetNamedChild("EquipmentSlots"..v[1])
        if slot then
            local x=(v[5]-2)*80
            local y=12+v[6]*64+(v[6]>=5 and 28 or 0)
            remember(slot);slot:ClearAnchors();slot:SetAnchor(TOP,p.root,TOP,x,y)
            local cell=p.cells[i]
            if not cell then
                local edge=box("EquipmentSlot"..i,p.gear,.045,.048,.075,.92)
                edge:SetAnchor(CENTER,slot,CENTER,0,0);edge:SetDimensions(50,50)
                local label=WM:CreateControl(A.."EquipmentCaption"..i,p.gear,CT_LABEL)
                label:SetAnchor(TOP,edge,BOTTOM,0,1);label:SetFont("ZoFontGameSmall");label:SetColor(.82,.80,.72,1);label:SetText(tr(v[3],v[4]));label:SetMouseEnabled(false)
                cell={edge=edge};p.cells[i]=cell
            end
            if BAG_COMPANION_WORN and GetItemLink(BAG_COMPANION_WORN,v[2])~="" and GetItemQualityColor then
                local col=GetItemQualityColor(GetItemQuality(BAG_COMPANION_WORN,v[2]))
                if col then local r,g,b=col:UnpackRGB();cell.edge:SetEdgeColor(r,g,b,.95) end
            else cell.edge:SetEdgeColor(goldR,goldG,goldB,.62) end
        end
    end
end
local keys={
    Character={scene="COMPANION_CHARACTER_KEYBOARD_SCENE",root="ZO_CompanionCharacter_Keyboard_TopLevel",de="CHARAKTER",en="CHARACTER"},
    Skills={scene="COMPANION_SKILLS_KEYBOARD_SCENE",root="ZO_CompanionSkills_Panel_Keyboard",de="FERTIGKEITEN",en="SKILLS"},
    Collections={scene="COMPANION_COLLECTION_BOOK_KEYBOARD_SCENE",root="ZO_CompanionCollectionBook_Panel_Keyboard",de="SAMMLUNGEN",en="COLLECTIONS"},
}
local sceneKey
local function sync()
    if not active or not sceneKey then return end
    local entry=keys[sceneKey]
    local c=_G[entry.root]
    if c then
        local p=makeWindow("Companion")
        local w,h=1000,770
        place(p,c:GetLeft()-30,c:GetTop()-40,w,h,tr("HAVOC / GEFAEHRTEN ","HAVOC / COMPANION ")..tr(entry.de,entry.en),function(root)
            attach(c,p,30,40)
            for _,bg in ipairs({ZO_SharedRightBackground,ZO_SharedRightPanelBackground}) do
                if bg then remember(bg);bg:ClearAnchors();bg:SetAnchor(TOPRIGHT,root,TOPRIGHT,-10,0);hideTextures(bg) end
            end
            hideTextures(ZO_SharedTitle);hideTextures(ZO_SharedTreeUnderlay)
            if sceneKey=="Character" then
                for _,v in ipairs({ZO_CompanionOverview_Panel_Keyboard,ZO_CompanionEquipment_Panel_Keyboard}) do
                    if v then remember(v);v:ClearAnchors();v:SetAnchor(TOPRIGHT,root,TOPRIGHT,-20,40) end
                end
            end
        end)
    end
    local gear=ZO_CompanionCharacterWindow_Keyboard_TopLevel
    local left=ZO_SharedThinLeftPanelBackground
    if sceneKey=="Character" and gear and left then
        local p=makeWindow("Equipment")
        place(p,math.max(12,left:GetLeft()),left:GetTop(),270,435,tr("HAVOC / AUSRUESTUNG","HAVOC / EQUIPMENT"),function(root)
            hideTextures(left)
            remember(gear);gear:ClearAnchors();gear:SetAnchor(TOPLEFT,root,TOPLEFT,10,0)
            gear:SetAnchor(BOTTOMLEFT,root,BOTTOMLEFT,10,0)
            layoutGear(p,gear)
        end)
    else hideWindow(windows.Equipment) end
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
    sv=ZO_SavedVars:NewAccountWide("HavocGefaehrtenSavedVars",1,nil,{enabled=true,positions={}})
    for key,entry in pairs(keys) do
        local k=key
        local scene=_G[entry.scene]
        if scene then scene:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_SHOWING or state==SCENE_SHOWN then show(k)
            elseif state==SCENE_HIDDEN and sceneKey==k then restore() end
        end) end
    end
    for _,name in ipairs({"COMPANION_OVERVIEW_KEYBOARD_FRAGMENT","COMPANION_EQUIPMENT_KEYBOARD_FRAGMENT"}) do
        local f=_G[name];if f then f:RegisterCallback("StateChange",function() if active then zo_callLater(sync,70) end end) end
    end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocgefaehrten"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.positions={};if active then sync() end
        elseif input=="off" then sv.enabled=false;restore()
        elseif input=="on" then sv.enabled=true;for key,entry in pairs(keys) do local scene=_G[entry.scene];if scene and scene:IsShowing() then show(key);break end end
        else d(tr("Gefaehrtenmenue benutzen.","Open the companion menu.")) end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)