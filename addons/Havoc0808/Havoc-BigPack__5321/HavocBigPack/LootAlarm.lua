local HavocBigPack=HavocBigPack
-- Independent alert for newly acquired items; the regular BigPack loot feed is untouched.
local ADDON,NAME="HavocBigPack","HavocBigPackLootAlarm"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,root,grip,drag,registered
local rows,entries={},{}
local WIDTH,ROW,MAX,DURATION=440,58,3,6500
local GOLD={.94,.76,.39,1}
local lastSound=-10000
local defaults={
    enabled=true,screen=true,sound=true,chat=false,
    qTrash=false,qWhite=false,qGreen=false,qBlue=false,qPurple=true,qGold=true,qMythic=true,
    cCompanion=true,cWeapons=false,cArmor=false,cJewelry=false,cMaterials=false,cConsumables=false,
    cFurnishing=false,cRecipes=false,cContainers=false,cOther=false,
    cCompanionArmor=true,cCompanionWeapons=true,cCompanionJewelry=true,
    tQuickened=true,tAggressive=true,tAugmented=true,tBolstered=true,tFocused=true,
    tProlific=true,tShattering=true,tSoothing=true,tVigorous=true,tUnknown=true
}
local qualities={
    [ITEM_DISPLAY_QUALITY_TRASH]="qTrash",[ITEM_DISPLAY_QUALITY_NORMAL]="qWhite",
    [ITEM_DISPLAY_QUALITY_MAGIC]="qGreen",[ITEM_DISPLAY_QUALITY_ARCANE]="qBlue",
    [ITEM_DISPLAY_QUALITY_ARTIFACT]="qPurple",[ITEM_DISPLAY_QUALITY_LEGENDARY]="qGold",
    [ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE]="qMythic"
}
local tmap={}
local function addTrait(key,...)
    for _,v in ipairs({...}) do tmap[v]=key end
end
addTrait("tQuickened",ITEM_TRAIT_TYPE_ARMOR_QUICKENED,ITEM_TRAIT_TYPE_WEAPON_QUICKENED,ITEM_TRAIT_TYPE_JEWELRY_QUICKENED)
addTrait("tAggressive",ITEM_TRAIT_TYPE_ARMOR_AGGRESSIVE,ITEM_TRAIT_TYPE_WEAPON_AGGRESSIVE,ITEM_TRAIT_TYPE_JEWELRY_AGGRESSIVE)
addTrait("tAugmented",ITEM_TRAIT_TYPE_ARMOR_AUGMENTED,ITEM_TRAIT_TYPE_WEAPON_AUGMENTED,ITEM_TRAIT_TYPE_JEWELRY_AUGMENTED)
addTrait("tBolstered",ITEM_TRAIT_TYPE_ARMOR_BOLSTERED,ITEM_TRAIT_TYPE_WEAPON_BOLSTERED,ITEM_TRAIT_TYPE_JEWELRY_BOLSTERED)
addTrait("tFocused",ITEM_TRAIT_TYPE_ARMOR_FOCUSED,ITEM_TRAIT_TYPE_WEAPON_FOCUSED,ITEM_TRAIT_TYPE_JEWELRY_FOCUSED)
addTrait("tProlific",ITEM_TRAIT_TYPE_ARMOR_PROLIFIC,ITEM_TRAIT_TYPE_WEAPON_PROLIFIC,ITEM_TRAIT_TYPE_JEWELRY_PROLIFIC)
addTrait("tShattering",ITEM_TRAIT_TYPE_ARMOR_SHATTERING,ITEM_TRAIT_TYPE_WEAPON_SHATTERING,ITEM_TRAIT_TYPE_JEWELRY_SHATTERING)
addTrait("tSoothing",ITEM_TRAIT_TYPE_ARMOR_SOOTHING,ITEM_TRAIT_TYPE_WEAPON_SOOTHING,ITEM_TRAIT_TYPE_JEWELRY_SOOTHING)
addTrait("tVigorous",ITEM_TRAIT_TYPE_ARMOR_VIGOROUS,ITEM_TRAIT_TYPE_WEAPON_VIGOROUS,ITEM_TRAIT_TYPE_JEWELRY_VIGOROUS)
local traitNames={
    tQuickened={"Beflügelt","Quickened"},tAggressive={"Aggressiv","Aggressive"},
    tAugmented={"Erweitert","Augmented"},tBolstered={"Gepolstert","Bolstered"},
    tFocused={"Fokussiert","Focused"},tProlific={"Fruchtbar","Prolific"},
    tShattering={"Erschütternd","Shattering"},tSoothing={"Besänftigend","Soothing"},
    tVigorous={"Lebhaft","Vigorous"},tUnknown={"Ohne / sonstige Eigenschaft","No / other trait"}
}
local categoryNames={
    cCompanion={"Gefährtenausrüstung","Companion equipment"},cWeapons={"Waffen","Weapons"},
    cArmor={"Rüstung","Armor"},cJewelry={"Schmuck","Jewelry"},cMaterials={"Materialien","Materials"},
    cConsumables={"Verbrauchsgüter","Consumables"},cFurnishing={"Einrichtung","Furnishing"},
    cRecipes={"Rezepte / Stile","Recipes / motifs"},cContainers={"Behälter","Containers"},cOther={"Sonstiges","Other"}
}
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function category(link)
    local kind=GetItemLinkItemType(link)
    local equip=GetItemLinkEquipType(link)
    local jewelry=equip==EQUIP_TYPE_RING or equip==EQUIP_TYPE_NECK
    if GetItemLinkActorCategory(link)==GAMEPLAY_ACTOR_CATEGORY_COMPANION then
        local sub=jewelry and "cCompanionJewelry" or kind==ITEMTYPE_WEAPON and "cCompanionWeapons" or kind==ITEMTYPE_ARMOR and "cCompanionArmor"
        return "cCompanion",sub,tmap[GetItemLinkTraitInfo(link)] or "tUnknown"
    end
    if jewelry then return "cJewelry" end
    if kind==ITEMTYPE_WEAPON then return "cWeapons" end
    if kind==ITEMTYPE_ARMOR then return "cArmor" end
    if kind==ITEMTYPE_FURNISHING then return "cFurnishing" end
    if kind==ITEMTYPE_CONTAINER or kind==ITEMTYPE_CONTAINER_CURRENCY then return "cContainers" end
    if kind==ITEMTYPE_RECIPE or kind==ITEMTYPE_RACIAL_STYLE_MOTIF or kind==ITEMTYPE_MASTER_WRIT then return "cRecipes" end
    if ZO_ItemFilterUtils.IsItemLinkFilterDataInItemTypeDisplayCategory(link,ITEM_TYPE_DISPLAY_CATEGORY_CRAFTING) then return "cMaterials" end
    if kind==ITEMTYPE_LOCKPICK or kind==ITEMTYPE_SOUL_GEM or ZO_ItemFilterUtils.IsItemLinkFilterDataInItemTypeDisplayCategory(link,ITEM_TYPE_DISPLAY_CATEGORY_CONSUMABLE) then return "cConsumables" end
    return "cOther"
end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors()
    if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y)
    else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end
    c:SetDimensions(w,h)
end
local function box(p,x,y,w,h,c)
    local control=WM:CreateControl(nil,p,CT_BACKDROP);rect(control,p,x,y,w,h)
    control:SetEdgeTexture("",1,1,1,0);control:SetCenterColor(unpack(c));control:SetEdgeColor(unpack(GOLD));control:SetMouseEnabled(false)
    return control
end
local function label(p,x,y,w,h,font,tint,align)
    local c=WM:CreateControl(nil,p,CT_LABEL);rect(c,p,x,y,w,h);c:SetFont(font);c:SetColor(unpack(tint))
    c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT);c:SetVerticalAlignment(TEXT_ALIGN_CENTER);c:SetMouseEnabled(false)
    c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(3);c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return c
end
local function position()
    local w,h=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    cfg.x=math.max(0,math.min(tonumber(cfg.x) or (w-WIDTH)/2,math.max(0,w-WIDTH)))
    cfg.y=math.max(28,math.min(tonumber(cfg.y) or h*.18,math.max(28,h-ROW*MAX)))
    rect(root,GuiRoot,cfg.x,cfg.y,WIDTH,ROW*MAX)
end
local function hud()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") or SCENE_MANAGER:IsShowing("loot")
end
local function editing()
    return HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
end
local function stopDrag() drag=nil;EM:UnregisterForUpdate(NAME.."Drag") end
local function render()
    if not root then return end
    if not cfg.enabled or not cfg.screen then
        root:SetHidden(true);stopDrag();EM:UnregisterForUpdate(NAME.."Render");return
    end
    local now=GetFrameTimeMilliseconds()
    for i=#entries,1,-1 do if now>=entries[i].expires then table.remove(entries,i) end end
    local edit=editing()
    if not edit then stopDrag() end
    root:SetHidden(#entries==0 or (not hud() and not (entries[1] and entries[1].preview)))
    grip:SetHidden(not edit);grip:SetMouseEnabled(edit and #entries>0)
    for i,r in ipairs(rows) do
        local e=entries[i]; r.frame:SetHidden(e==nil)
        if e then
            r.frame:SetEdgeColor(unpack(e.color));r.icon:SetTexture(e.icon)
            r.title:SetText(e.name);r.title:SetColor(unpack(e.color));r.detail:SetText(e.detail)
        end
    end
    if #entries==0 then EM:UnregisterForUpdate(NAME.."Render") end
end
local function clear()
    entries={};EM:UnregisterForUpdate(NAME.."Render");stopDrag()
    if root then root:SetHidden(true) end
end
local function show(name,detail,icon,color,link,n,preview)
    local now=GetFrameTimeMilliseconds()
    if cfg.screen then
        if link then
            for i,e in ipairs(entries) do
                if e.link==link then n=n+e.amount;table.remove(entries,i);break end
            end
        end
        table.insert(entries,1,{name=(n and n>1 and tostring(n).."x  " or "")..name,detail=detail,icon=icon,color=color,link=link,amount=n or 1,expires=now+(preview and 10000 or DURATION),preview=preview})
        while #entries>MAX do table.remove(entries) end
        EM:RegisterForUpdate(NAME.."Render",150,render);render()
    end
    if cfg.sound and now-lastSound>=1200 then
        lastSound=now;PlaySound(SOUNDS.ACHIEVEMENT_AWARDED)
    end
    if cfg.chat then d("|cE8BF62"..tr("BEUTE-ALARM","LOOT ALERT").."|r: "..(link or name).."  "..detail) end
end
local function received(_,bag,slot,isNew,_,_,delta)
    if not cfg.enabled or not (cfg.screen or cfg.sound or cfg.chat) or not isNew or type(delta)~="number" or delta<=0 or (bag~=BAG_BACKPACK and bag~=BAG_VIRTUAL) then return end
    local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT);if not link or link=="" then return end
    local quality=GetItemLinkDisplayQuality(link)
    local q=qualities[quality]
    if not q or not cfg[q] then return end
    local cat,sub,trait=category(link)
    if not cfg[cat] or (sub and not cfg[sub]) or (trait and not cfg[trait]) then return end
    local catName=categoryNames[cat]
    local detail=tr(catName[1],catName[2])
    if trait then local t=traitNames[trait];detail=detail.." | "..tr(t[1],t[2]) end
    local qualityColor=GetItemQualityColor(quality)
    local r,g,b=qualityColor:UnpackRGB()
    show(zo_strformat("<<C:1>>",GetItemLinkName(link)),detail,GetItemLinkIcon(link),{r,g,b,1},link,delta,false)
end
local function configure(enabled)
    cfg.enabled=enabled
    if enabled and not registered then
        registered=true
        for _,bag in ipairs({BAG_BACKPACK,BAG_VIRTUAL}) do
            local ns=NAME.."Bag"..bag
            EM:RegisterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,received)
            EM:AddFilterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,bag,REGISTER_FILTER_IS_NEW_ITEM,true)
        end
        EM:RegisterForEvent(NAME.."Mouse",EVENT_GLOBAL_MOUSE_UP,function(_,button)if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag()end end)
    elseif not enabled and registered then
        registered=false
        for _,bag in ipairs({BAG_BACKPACK,BAG_VIRTUAL})do EM:UnregisterForEvent(NAME.."Bag"..bag,EVENT_INVENTORY_SINGLE_SLOT_UPDATE)end
        EM:UnregisterForEvent(NAME.."Mouse",EVENT_GLOBAL_MOUSE_UP)
    end
    if not enabled then clear() end
end
local alarm={}
HavocBigPack.LootAlarm=alarm
function alarm.Get(key) if not cfg then return defaults[key] end;return cfg[key] end
function alarm.Set(key,value)
    if not cfg or type(defaults[key])~="boolean" then return end
    if key=="enabled" then configure(value==true);return end
    cfg[key]=value==true
    if key~="sound" and key~="chat" then clear() end
end
function alarm.ResetPosition()
    if cfg then cfg.x,cfg.y=nil,nil;position() end
end
function alarm.Test()
    if not cfg or not cfg.enabled then return end
    show(tr("BEUTE-ALARM: Test","LOOT ALERT: test"),tr("Beispielmeldung – keine echte Beute","Example notification – no actual loot"),"EsoUI/Art/Inventory/inventory_tabIcon_companion_up.dds",{.79,.42,1,1},nil,1,true)
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"LootAlarm",defaults)
    root=HavocBigPack.StableUI.Create(WM,NAME)
    root:SetDrawLayer(DL_OVERLAY);root:SetMouseEnabled(false);root:SetHidden(true)
    for i=1,MAX do
        local frame=box(root,0,(i-1)*ROW,WIDTH,ROW-3,{.085,.018,.026,.96})
        local icon=WM:CreateControl(nil,frame,CT_TEXTURE);rect(icon,frame,5,4,47,47);icon:SetMouseEnabled(false)
        local title=label(frame,60,0,WIDTH-68,30,"ZoFontWinH4",GOLD)
        local detail=label(frame,60,28,WIDTH-68,23,"ZoFontGameSmall",{.92,.86,.75,1})
        frame:SetHidden(true);rows[i]={frame=frame,icon=icon,title=title,detail=detail}
    end
    grip=box(root,0,-26,WIDTH,23,{.14,.026,.032,.97})
    local tip=label(grip,0,0,WIDTH,23,"ZoFontGameSmall",GOLD,TEXT_ALIGN_CENTER)
    tip:SetText(tr("Beute-Alarm verschieben","Move loot alert"));grip:SetHidden(true)
    grip:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not editing() then return end
        local x,y=HavocBigPack.StableUI.Mouse()
        drag={dx=x-HavocBigPack.StableUI.Left(root),dy=y-HavocBigPack.StableUI.Top(root)}
        EM:RegisterForUpdate(NAME.."Drag",16,function()
            if not drag or not editing() then stopDrag();return end
            local mx,my=HavocBigPack.StableUI.Mouse();cfg.x,cfg.y=mx-drag.dx,my-drag.dy;position()
        end)
    end)
    grip:SetHandler("OnMouseUp",function(_,button)if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag()end end)
    position();configure(cfg.enabled~=false)
    SLASH_COMMANDS["/havocbeutealarm"]=function(arg)
        arg=(arg or ""):lower()
        if arg=="aus" or arg=="off" then alarm.Set("enabled",false)
        elseif arg=="an" or arg=="on" then alarm.Set("enabled",true)
        elseif arg=="reset" then alarm.ResetPosition()
        elseif arg=="test" then alarm.Test()
        else if cfg.enabled then SetGameCameraUIMode(true);alarm.Test() end end
    end
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,loaded)
