local A="HavocTransmutation"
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
    {"Costume",EQUIP_SLOT_COSTUME,"Verkleidung","Disguise",1,4},
    {"Foot",EQUIP_SLOT_FEET,"Fuesse","Feet",2,4},
    {"MainHand",EQUIP_SLOT_MAIN_HAND,"Waffe","Weapon",1,5},
    {"OffHand",EQUIP_SLOT_OFF_HAND,"Nebenhand","Off hand",2,5},
    {"Poison",EQUIP_SLOT_POISON,"Gift","Poison",3,5},
    {"BackupMain",EQUIP_SLOT_BACKUP_MAIN,"Reserve 1","Backup 1",1,6},
    {"BackupOff",EQUIP_SLOT_BACKUP_OFF,"Reserve 2","Backup 2",2,6},
    {"BackupPoison",EQUIP_SLOT_BACKUP_POISON,"Gift","Poison",3,6},
}
local brightIcons={}
local function brightenGear()
    local p=windows.Advisor
    if not active or not p or not p.gear or p.gear:IsHidden() or p.root:IsHidden() or not ZO_Character then return end
    for _,v in ipairs(gearSlots) do
        local slot=ZO_Character:GetNamedChild("EquipmentSlots"..v[1])
        local icon=slot and slot:GetNamedChild("Icon")
        local hasItem,_,_,_,locked=GetWornItemInfo(BAG_WORN,v[2])
        if icon and hasItem and not locked then
            local r,g,b,a=icon:GetColor()
            if r>.9 and g>.9 and b>.9 and a<.99 then
                brightIcons[icon]={r,g,b,a}
                icon:SetColor(r,g,b,1)
            end
        end
    end
end
local function layoutGear(p,c)
    local root=p.root
    for _,name in ipairs({"PaperDoll","ApparelSectionText","AccessoriesSection","WeaponsSection"}) do
        local v=c:GetNamedChild(name)
        if v then remember(v);v:SetAlpha(0) end
    end
    if not p.gear then
        local overlay=WM:CreateControl(A.."EquipmentDesign",root,CT_CONTROL)
        overlay:SetAnchorFill(root);overlay:SetMouseEnabled(false);overlay:SetDrawLayer(DL_CONTROLS)
        p.gear=overlay;p.gearCells={}
        local line=WM:CreateControl(A.."EquipmentWeaponDivider",overlay,CT_TEXTURE)
        line:SetColor(goldR,goldG,goldB,.8);line:SetHeight(1)
        line:SetAnchor(TOPLEFT,overlay,TOPLEFT,12,394);line:SetAnchor(TOPRIGHT,overlay,TOPRIGHT,-12,394)
        local title=WM:CreateControl(A.."EquipmentWeaponTitle",overlay,CT_LABEL)
        title:SetAnchor(TOP,overlay,TOP,0,395);title:SetFont("ZoFontGameSmall");title:SetColor(goldR,goldG,goldB,1);title:SetText(tr("Waffen","Weapons"))
    end
    p.gear:SetHidden(false)
    for i,v in ipairs(gearSlots) do
        local slot=c:GetNamedChild("EquipmentSlots"..v[1])
        if slot then
            local x=(v[5]-2)*80
            local y=70+v[6]*64+(v[6]>=5 and 26 or 0)
            remember(slot);slot:ClearAnchors();slot:SetAnchor(TOP,root,TOP,x,y)
            local cell=p.gearCells[i]
            if not cell then
                local edge=box("EquipmentSlot"..i,p.gear,.045,.048,.075,.92)
                edge:SetAnchor(CENTER,slot,CENTER,0,0);edge:SetDimensions(50,50)
                local label=WM:CreateControl(A.."EquipmentCaption"..i,p.gear,CT_LABEL)
                label:SetAnchor(TOP,edge,BOTTOM,0,1);label:SetFont("ZoFontGameSmall");label:SetColor(.82,.80,.72,1);label:SetText(tr(v[3],v[4]));label:SetMouseEnabled(false)
                cell={edge=edge,label=label};p.gearCells[i]=cell
            end
            if GetItemLink(BAG_WORN,v[2])~="" and GetItemQualityColor then
                local quality=GetItemQuality(BAG_WORN,v[2])
                local color=GetItemQualityColor(quality)
                if color then local r,g,b=color:UnpackRGB();cell.edge:SetEdgeColor(r,g,b,.95) end
            else cell.edge:SetEdgeColor(goldR,goldG,goldB,.62) end
        end
    end
    local swap=c:GetNamedChild("WeaponSwap")
    if swap then remember(swap);swap:ClearAnchors();swap:SetAnchor(TOP,root,TOP,0,555) end
    zo_callLater(brightenGear,25)
end
local function centerPanel(id,c,title)
    local p=windows[id]
    if not c or c:IsHidden() then hideWindow(p);return end
    local w,h=c:GetWidth(),c:GetHeight()
    if w<50 or h<16 then return end
    p=makeWindow(id)
    place(p,c:GetLeft(),c:GetTop(),w,h,title,function(root)
        attach(c,p,0,0)
        local bg=c:GetNamedChild("Bg") or c:GetNamedChild("BG")
        if bg then remember(bg);bg:SetAlpha(0) end
    end)
end
local function syncCenter()
    if not active then return end
    local station=ZO_RetraitStation_KeyboardTopLevel
    local panel=station and station:GetNamedChild("RetraitPanel")
    if panel and not panel:IsHidden() then
        centerPanel("Cost",panel:GetNamedChild("SlotContainer"),tr("HAVOC / TRANSMUTATION","HAVOC / TRANSMUTE"))
        centerPanel("Traits",panel:GetNamedChild("TraitContainer"),tr("HAVOC / EIGENSCHAFTEN","HAVOC / TRAITS"))
    else hideWindow(windows.Cost);hideWindow(windows.Traits) end
end
local function sync()
    if not active then return end
    local wide=ZO_RETRAIT_STATION_KEYBOARD and ZO_RETRAIT_STATION_KEYBOARD.mode==ZO_RETRAIT_MODE_RECONSTRUCT
    local bg=wide and ZO_SharedRightBackground or ZO_SharedRightPanelBackground
    if bg then
        local p=makeWindow("Station")
        local w,h=wide and 960 or 575,750
        place(p,bg:GetLeft(),bg:GetTop(),w,h,wide and tr("HAVOC / REKONSTRUKTION","HAVOC / RECONSTRUCTION") or tr("HAVOC / TRANSMUTATION","HAVOC / TRANSMUTATION"),function(root)
            for _,b in ipairs({ZO_SharedRightBackground,ZO_SharedRightPanelBackground}) do
                if b then remember(b);b:ClearAnchors();b:SetAnchor(TOPRIGHT,root,TOPRIGHT,0,0);hideTextures(b) end
            end
            if wide then
                hideTextures(ZO_SharedTreeUnderlay)
                local sets=ZO_ItemSetsBook_Keyboard_TopLevel
                if sets then
                    remember(sets);sets:ClearAnchors()
                    sets:SetAnchor(TOPLEFT,root,TOPLEFT,12,48)
                    sets:SetAnchor(BOTTOMRIGHT,root,BOTTOMRIGHT,-12,-15)
                end
            end
        end)
    end
    local c=ZO_Character
    local left=ZO_SharedThinLeftPanelBackground
    if not wide and c and left then
        local p=makeWindow("Advisor")
        place(p,math.max(12,left:GetLeft()),left:GetTop(),270,610,tr("HAVOC / AUSRUESTUNG","HAVOC / EQUIPMENT"),function(root)
            hideTextures(left)
            remember(c);c:ClearAnchors()
            c:SetAnchor(TOPLEFT,root,TOPLEFT,14,-10)
            c:SetAnchor(BOTTOMLEFT,root,BOTTOMLEFT,14,-8)
            local header=c:GetNamedChild("HeaderSection")
            if header then remember(header);header:SetAlpha(0) end
            layoutGear(p,c)
        end)
    else hideWindow(windows.Advisor) end
    syncCenter()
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
    if ZO_Character_IsReadOnly and ZO_Character_IsReadOnly() then
        for icon,color in pairs(brightIcons) do
            local r,g,b,a=icon:GetColor()
            if r>.9 and g>.9 and b>.9 and a>.99 then icon:SetColor(unpack(color)) end
        end
    end
    brightIcons={}
    for _,p in pairs(windows) do hideWindow(p) end
    for c,s in pairs(snapshots) do c:SetAlpha(s.alpha);setAnchors(c,s.anchors) end
    snapshots={}
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocTransmutationSavedVars",1,nil,{enabled=true,positions={}})
    if KEYBOARD_RETRAIT_ROOT_SCENE then
        KEYBOARD_RETRAIT_ROOT_SCENE:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_SHOWING or state==SCENE_SHOWN then show()
            elseif state==SCENE_HIDDEN then restore() end
        end)
    end
    if ZO_PostHook then
        if ZO_RETRAIT_STATION_KEYBOARD then ZO_PostHook(ZO_RETRAIT_STATION_KEYBOARD,"SetMode",function() if active then zo_callLater(sync,50) end end) end
        if ZO_RETRAIT_KEYBOARD then ZO_PostHook(ZO_RETRAIT_KEYBOARD,"UpdateResultTooltip",function() if active then zo_callLater(syncCenter,30) end end) end
        ZO_PostHook("ZO_Character_UpdateReadOnly",function() if active then zo_callLater(brightenGear,25) end end)
    end
    for _,event in ipairs({EVENT_INVENTORY_SINGLE_SLOT_UPDATE,EVENT_INVENTORY_FULL_UPDATE,EVENT_INVENTORY_SLOT_LOCKED,EVENT_INVENTORY_SLOT_UNLOCKED,EVENT_ACTIVE_WEAPON_PAIR_CHANGED}) do
        EM:RegisterForEvent(A.."GearBrightness"..event,event,function() if active then zo_callLater(brightenGear,25) end end)
    end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havoctransmutation"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.positions={};if active then sync() end
        elseif input=="off" then sv.enabled=false;restore()
        elseif input=="on" then sv.enabled=true;if KEYBOARD_RETRAIT_ROOT_SCENE and KEYBOARD_RETRAIT_ROOT_SCENE:IsShowing() then show() end
        else d(tr("Transmutationsstation benutzen.","Interact with a transmutation station.")) end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)