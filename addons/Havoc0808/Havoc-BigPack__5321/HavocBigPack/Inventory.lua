local HavocBigPack, BAG_BACKPACK, BAG_WORN, CT_TEXTURE, DL_OVERLAY, GetItemLink, GetItemLinkItemType, GetUIMousePosition = HavocBigPack, BAG_BACKPACK, BAG_WORN, CT_TEXTURE, DL_OVERLAY, GetItemLink, GetItemLinkItemType, GetUIMousePosition
local IsItemPlayerLocked, LINK_STYLE_DEFAULT, MOUSE_BUTTON_INDEX_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT, TOPLEFT, ipairs, math = IsItemPlayerLocked, LINK_STYLE_DEFAULT, MOUSE_BUTTON_INDEX_LEFT, TEXT_ALIGN_CENTER, TEXT_ALIGN_RIGHT, TOPLEFT, ipairs, math
local string, table, tostring = string, table, tostring
-- Havoc BigPack: independent inventory module, no external libraries.
local ADDON = "HavocBigPack"
local SCENE = "havocBigPackInventory"
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
local settings, win, scene, search, capacity, purse
local cells, gear, tabs = {}, {}, {}
local consumables, currencyRows = {}, {}
local companionPanel={cells={},offset=0}
local extras,extraWin,extraCount,extraButton,extraOffset={},nil,nil,nil,0
local consumableWin, currencyWin, consumableCount, sortButton, splitButton
local nativeReturn, returnMode
local statsWin, statsValues, mundusLabel, slideStats, updateStats
local statsOpen=false
local consumableOffset, currencyOffset = 0, 0
local sortNames
local current, startRow, dirty = 1, 0, false
local rows, cols, cellSize, step = 18, 12, 34, 38
local SIDE_ROWS = 6
local serial = 0
local seenNew = {}
local COLOR = {
    bg={.095,.018,.024,.97}, panel={.14,.026,.032,.97},
    cell={.045,.025,.026,.94}, gold={.91,.73,.36,1},
    border={.42,.25,.13,.95}, red={.39,.065,.075,.98}, muted={.78,.65,.52,1},
}

local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local filters = {
    {ITEM_TYPE_DISPLAY_CATEGORY_ALL,"all",tr("Ausrüstung / alle Gegenstände","Equipment / all items")},
    {ITEM_TYPE_DISPLAY_CATEGORY_ALL,"misc",tr("Alle Gegenstände","All items")},
    {ITEM_TYPE_DISPLAY_CATEGORY_WEAPONS,"weapons",tr("Waffen","Weapons")},
    {ITEM_TYPE_DISPLAY_CATEGORY_ARMOR,"armor",tr("Rüstung","Armor")},
    {ITEM_TYPE_DISPLAY_CATEGORY_JEWELRY,"jewelry",tr("Schmuck","Jewelry")},
    {ITEM_TYPE_DISPLAY_CATEGORY_CONSUMABLE,"consumables",tr("Verbrauch","Consumables")},
    {ITEM_TYPE_DISPLAY_CATEGORY_CRAFTING,"crafting",tr("Materialien","Materials")},
    {ITEM_TYPE_DISPLAY_CATEGORY_MISCELLANEOUS,"misc",tr("Sonstiges","Miscellaneous")},
}
local function color(c,value,method) c[method](c,unpack(value)) end
local function place(c,parent,x,y,w,h)
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
    c:SetDimensions(w,h)
    return c
end
local function control(parent,kind,x,y,w,h)
    return place(WM:CreateControl(nil,parent,kind),parent,x,y,w,h)
end
local function box(parent,x,y,w,h,body,edge)
    local c=control(parent,CT_BACKDROP,x,y,w,h)
    c:SetEdgeTexture("",1,1,1,0)
    color(c,body or COLOR.cell,"SetCenterColor")
    color(c,edge or COLOR.border,"SetEdgeColor")
    c:SetMouseEnabled(false)
    return c
end
local function label(parent,x,y,w,h,txt,font,tint,align)
    local c=control(parent,CT_LABEL,x,y,w,h)
    c:SetFont(font or "ZoFontGame")
    c:SetText(txt or "")
    color(c,tint or COLOR.gold,"SetColor")
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    c:SetMouseEnabled(false)
    return c
end
local function tip(owner,txt)
    InitializeTooltip(InformationTooltip,owner,RIGHT,-8,0,LEFT)
    SetTooltipText(InformationTooltip,txt)
end
local function clearTip() ClearTooltip(InformationTooltip) end
local function iconPath(cat)
    if cat=="jewelry" then return "EsoUI/Art/Crafting/jewelry_tabIcon_icon_up.dds" end
    return "EsoUI/Art/Inventory/inventory_tabIcon_"..cat.."_up.dds"
end
local function button(parent,x,y,w,h,txt,fn,texture)
    local frame=box(parent,x,y,w,h,COLOR.panel)
    if texture then
        local size=math.min(w,h)-8
        local icon=control(frame,CT_TEXTURE,(w-size)/2,(h-size)/2,size,size)
        icon:SetTexture(texture)
        icon:SetColor(1,.86,.54,1)
        icon:SetMouseEnabled(false)
    else label(frame,1,0,w-2,h,txt,"ZoFontGame",COLOR.gold,TEXT_ALIGN_CENTER) end
    local hit=control(frame,CT_BUTTON,0,0,w,h)
    hit:SetMouseEnabled(true)
    hit:SetHandler("OnClicked",fn)
    hit:SetHandler("OnMouseEnter",function(self) color(frame,COLOR.gold,"SetEdgeColor");tip(self,txt) end)
    hit:SetHandler("OnMouseExit",function() color(frame,COLOR.border,"SetEdgeColor");clearTip() end)
    return frame
end
local function nativeTab(mode,quick)
    local native=SCENE_MANAGER:GetScene("inventory")
    local bar=INVENTORY_MENU_BAR
    if not native or not bar then SCENE_MANAGER:Show("inventory");return end
    returnMode=quick and "quick" or "craft"
    local function opened(_,state)
        if state==SCENE_HIDING or state==SCENE_HIDDEN then native:UnregisterCallback("StateChange",opened);return end
        if state~=SCENE_SHOWN then return end
        native:UnregisterCallback("StateChange",opened)
        if quick then
            if bar.ToggleQuickslotsTab and not (KEYBOARD_QUICKSLOT_FRAGMENT and KEYBOARD_QUICKSLOT_FRAGMENT:IsShowing()) then bar:ToggleQuickslotsTab() end
        elseif mode and bar.modeBar then bar.modeBar:SelectFragment(mode) end
        if nativeReturn then nativeReturn:SetHidden(false) end
    end
    native:RegisterCallback("StateChange",opened)
    SCENE_MANAGER:Show("inventory")
end
-- ESO supplies the same new-item flag used by its keyboard inventory.
local function clearSeenNew()
    if SHARED_INVENTORY and SHARED_INVENTORY.IsItemNew and SHARED_INVENTORY.ClearNewStatus then
        for slot,info in pairs(seenNew) do
            -- Do not acknowledge an item that replaced the displayed one, nor a newly increased stack.
            if GetItemUniqueId(BAG_BACKPACK,slot)==info.id
                and GetSlotStackSize(BAG_BACKPACK,slot)==info.count
                and GetItemLink(BAG_BACKPACK,slot,LINK_STYLE_DEFAULT)==info.link
                and SHARED_INVENTORY:IsItemNew(BAG_BACKPACK,slot) then
                SHARED_INVENTORY:ClearNewStatus(BAG_BACKPACK,slot)
            end
        end
    end
    seenNew={}
end
local function read(bag,slot)
    local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
    if not link or link=="" then return nil end
    local icon,n,_,usable,locked,_,_,quality=GetItemInfo(bag,slot)
    local name=zo_strformat("<<C:1>>",GetItemLinkName(link))
    local itemId=GetItemId(bag,slot)
    local key=tostring(itemId)
    return {bag=bag,slot=slot,link=link,icon=icon,n=n or 1,usable=usable,locked=locked,
        unsellable=GetItemSellInformation(bag,slot)==ITEM_SELL_INFORMATION_CANNOT_SELL,learnable=CanItemBeUsedToLearn(bag,slot),researchable=GetItemTraitInformation(bag,slot)==ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED,
        realLock=IsItemPlayerLocked(bag,slot),marked=settings.marked[key] == true,key=key,
        isNew=bag==BAG_BACKPACK and SHARED_INVENTORY and SHARED_INVENTORY.IsItemNew and SHARED_INVENTORY:IsItemNew(bag,slot) or false,
        quality=(GetItemLinkDisplayQuality and GetItemLinkDisplayQuality(link)) or quality or 0,name=name,
        companionEquipment=GetItemLinkActorCategory(link)==GAMEPLAY_ACTOR_CATEGORY_COMPANION}
end
-- Fail closed until inventory settings are ready; shares the existing Havoc marks.
function HavocBigPack.InventoryIsProtected(bag,slot)
    return not settings or not settings.marked or IsItemPlayerLocked(bag,slot)
        or settings.marked[tostring(GetItemId(bag,slot))]==true
end
local saleGuardInstalled=false
local function setupSaleGuard()
    -- Use ESO's scene-specific list predicates. Preserve the native filter;
    -- never replace selling actions, cursor handling, or general inventory rows.
    for _,fragment in ipairs({BACKPACK_STORE_LAYOUT_FRAGMENT,BACKPACK_FENCE_LAYOUT_FRAGMENT,BACKPACK_TRADING_HOUSE_LAYOUT_FRAGMENT}) do
        if fragment and fragment.layoutData and fragment.SetLayoutValue then
            local original=fragment.layoutData.additionalFilter
            local isStore=fragment==BACKPACK_STORE_LAYOUT_FRAGMENT
            fragment:SetLayoutValue("additionalFilter",function(slot)
                if original and not original(slot) then return false end
                if slot and slot.bagId and slot.slotIndex then
                    local key=tostring(GetItemId(slot.bagId,slot.slotIndex))
                    if settings.marked[key] or IsItemPlayerLocked(slot.bagId,slot.slotIndex) then return false end
                    if isStore and settings.hideUnsellable~=false and GetItemSellInformation(slot.bagId,slot.slotIndex)==ITEM_SELL_INFORMATION_CANNOT_SELL then return false end
                end
                return true
            end)
            if fragment==BACKPACK_STORE_LAYOUT_FRAGMENT then saleGuardInstalled=true end
        end
    end
end
local function toggleProtect(item)
    if not item or GetItemLink(item.bag,item.slot,LINK_STYLE_DEFAULT)~=item.link then return end
    if CanItemBePlayerLocked(item.bag,item.slot) or IsItemPlayerLocked(item.bag,item.slot) then
        local newStatus=not IsItemPlayerLocked(item.bag,item.slot)
        SetItemIsPlayerLocked(item.bag,item.slot,newStatus)
        if not newStatus then settings.marked[item.key]=nil end
    else
        local marked=not settings.marked[item.key]
        settings.marked[item.key]=marked or nil
        if marked and IsItemJunk(item.bag,item.slot) then SetItemIsJunk(item.bag,item.slot,false) end
        d("|cE8BF62Havoc|r: "..(marked and (saleGuardInstalled and tr("Markiert: im Tastatur-Händler ausgeblendet. Keine echte ESO-Sperre.","Marked: hidden in keyboard merchant. Not a real ESO lock.") or tr("Nur markiert; Verkaufsfilter nicht verfügbar.","Marked only; sales filter unavailable.")) or tr("Markierung entfernt.","Mark removed.")))
    end
    dirty=true
end
sortNames={tr("Fachreihenfolge","Slot order"),tr("Ausrüstungsplatz / Stufe","Equipment slot / level"),tr("Setname","Set name"),tr("Qualität","Quality"),tr("Name","Name")}
local function sortItems(items)
    local mode=settings.sort or 1
    if mode==1 then return end
    for _,item in ipairs(items) do
        item.equip=GetItemLinkEquipType(item.link)
        item.level=GetItemLinkRequiredLevel(item.link)
        item.cp=GetItemLinkRequiredChampionPoints(item.link)
        local hasSet,setName=GetItemLinkSetInfo(item.link,false)
        item.set=hasSet and zo_strlower(setName or "") or "~~~~"
        item.keyName=zo_strlower(item.name)
    end
    table.sort(items,function(a,b)
        if mode==2 then
            if a.equip~=b.equip then return a.equip<b.equip end
            if a.cp~=b.cp then return a.cp>b.cp end
            if a.level~=b.level then return a.level>b.level end
            if a.quality~=b.quality then return a.quality>b.quality end
        elseif mode==3 then
            if a.set~=b.set then return a.set<b.set end
            if a.equip~=b.equip then return a.equip<b.equip end
            if a.cp~=b.cp then return a.cp>b.cp end
            if a.level~=b.level then return a.level>b.level end
        elseif mode==4 then
            if a.quality~=b.quality then return a.quality>b.quality end
            if a.cp~=b.cp then return a.cp>b.cp end
            if a.level~=b.level then return a.level>b.level end
        end
        if a.keyName~=b.keyName then return a.keyName<b.keyName end
        return a.slot<b.slot
    end)
end
local function selectTab(idx)
    current=idx
    startRow=0
    dirty=true
end
local function makeSlot(parent,x,y,size,description,equipSlot,scrollFn)
    local frame=box(parent,x,y,size,size,COLOR.cell)
    if equipSlot~=nil then
        frame.placeholder=control(frame,CT_TEXTURE,5,5,size-10,size-10)
        local texture=ZO_Character_GetEmptyEquipSlotTexture(equipSlot)
        if texture then frame.placeholder:SetTexture(texture) end
        frame.placeholder:SetColor(.9,.71,.38,.65)
        frame.placeholder:SetMouseEnabled(false)
    end
    serial=serial+1
    local hit=WM:CreateControlFromVirtual(ADDON.."Slot"..serial,frame,"ZO_InventorySlot")
    place(hit,frame,2,2,size-4,size-4)
    hit.tooltipAnchor=frame
    hit:SetHidden(true)
    hit:SetMouseEnabled(false)
    frame.hit=hit
    frame.desc=description
    local lockSize=math.floor(size*.68)
    frame.badge=control(frame,CT_TEXTURE,(size-lockSize)/2,(size-lockSize)/2,lockSize,lockSize)
    frame.badge:SetTexture(ZO_KEYBOARD_LOCKED_ICON or "EsoUI/Art/Miscellaneous/status_locked.dds")
    frame.badge:SetDrawLayer(DL_OVERLAY)
    frame.badge:SetColor(.98,.77,.30,1)
    frame.badge:SetMouseEnabled(false);frame.badge:SetHidden(true)
    frame.mark=label(frame,0,size-16,12,16,"•","ZoFontGameBold",{1,.55,.18,1},TEXT_ALIGN_CENTER)
    frame.mark:SetDrawLayer(DL_OVERLAY);frame.mark:SetHidden(true)
    local symbolSize=math.max(15,math.floor(size*.44))
    frame.knowledgeBG=box(frame,1,1,symbolSize+2,symbolSize+2,{.09,.025,.025,.9})
    frame.knowledgeBG:SetDrawLayer(DL_OVERLAY);frame.knowledgeBG:SetDrawLevel(6);frame.knowledgeBG:SetMouseEnabled(false);frame.knowledgeBG:SetHidden(true)
    frame.knowledge=control(frame.knowledgeBG,CT_TEXTURE,1,1,symbolSize,symbolSize)
    frame.knowledge:SetDrawLayer(DL_OVERLAY);frame.knowledge:SetDrawLevel(7);frame.knowledge:SetMouseEnabled(false)
    frame.knowledge:SetColor(1,.83,.40,1)
    -- Use the native new-item status, but render the requested green exclamation mark.
    local newSize=math.max(12,math.min(15,math.floor(size*.4)))
    frame.newIcon=label(frame,size-newSize-1,0,newSize,newSize+1,"!","ZoFontKeyboard18ThickOutline",{1,.91,.20,1},TEXT_ALIGN_CENTER)
    frame.newIcon:SetDrawTier(DT_HIGH);frame.newIcon:SetDrawLayer(DL_OVERLAY);frame.newIcon:SetDrawLevel(14);frame.newIcon:SetHidden(true)
    frame.percent=label(frame,0,size-16,size,16,"","ZoFontGameSmall",COLOR.gold,TEXT_ALIGN_CENTER)
    frame.percent:SetDrawTier(DT_HIGH);frame.percent:SetDrawLayer(DL_OVERLAY);frame.percent:SetDrawLevel(12);frame.percent:SetHidden(true)
    -- Keep the original XML OnClicked/OnDragStart/OnReceiveDrag handlers untouched.
    -- Calling the ESO click function from an addon Lua closure taints PlaceInInventory.
    hit:SetHandler("OnMouseUp",function(self,key,inside)
        if inside==false or key~=MOUSE_BUTTON_INDEX_RIGHT or not frame.item then return end
        local item=frame.item
        if GetItemLink(item.bag,item.slot,LINK_STYLE_DEFAULT)~=item.link then return end
        zo_callLater(function()
            if not SCENE_MANAGER:IsShowing(SCENE) or not frame.item or frame.item.link~=item.link or frame.item.slot~=item.slot then return end
            if IsMenuVisible() and GetMenuOwner()~=self then return end
            if not IsMenuVisible() then ClearMenu() end
            local title
            if IsItemPlayerLocked(item.bag,item.slot) then title=tr("Havoc: Sperre entfernen","Havoc: Unlock")
            elseif CanItemBePlayerLocked(item.bag,item.slot) then title=tr("Havoc: Gegenstand sichern","Havoc: Lock item")
            elseif settings.marked[item.key] then title=tr("Havoc: Markierung entfernen","Havoc: Remove mark")
            else title=tr("Havoc: Verkaufsliste schützen (keine ESO-Sperre)","Havoc: Hide from sales (not an ESO lock)") end
            AddMenuItem(title,function() toggleProtect(item) end)
            ShowMenu(self,1)
        end,10)
    end)
    if scrollFn then
        local function wheel(_,delta) scrollFn(delta) end
        hit:SetHandler("OnMouseWheel",wheel)
        frame:SetMouseEnabled(true);frame:SetHandler("OnMouseWheel",wheel)
    end
    if description then
        frame:SetMouseEnabled(true)
        frame:SetHandler("OnMouseEnter",function(self) if self.empty then tip(self,description) end end)
        frame:SetHandler("OnMouseExit",clearTip)
    end
    return frame
end
local function fill(frame,item,emptyBag,emptyIndex,enabled)
    local hit=frame.hit
    frame.empty=not item
    frame.item=item
    if frame.placeholder then frame.placeholder:SetHidden(item~=nil) end
    frame.badge:SetHidden(not (item and (item.realLock or (item.marked and saleGuardInstalled))))
    frame.mark:SetHidden(not (item and item.marked and not item.realLock and not saleGuardInstalled))
    local knowledge=item and (item.learnable or item.researchable)
    frame.knowledgeBG:SetHidden(not knowledge)
    if knowledge then
        frame.knowledge:SetTexture(item.researchable and "EsoUI/Art/Inventory/inventory_trait_not_researched_icon.dds" or "EsoUI/Art/HUD/Keyboard/lootHistory_icon_can_learn.dds")
    end
    local isNew=item and item.isNew
    frame.newIcon:SetHidden(not isNew)
    if isNew then
        local id=GetItemUniqueId(item.bag,item.slot)
        if id~=nil then seenNew[item.slot]={id=id,count=item.n,link=item.link} end
    end
    if frame.percent then
        local pct
        if item and DoesItemHaveDurability(item.bag,item.slot) then pct=GetItemCondition(item.bag,item.slot)
        elseif item and IsItemChargeable(item.bag,item.slot) then
            local charges,max=GetChargeInfoForItem(item.bag,item.slot)
            if charges and max and max>0 then pct=100*charges/max end
        end
        frame.percent:SetHidden(type(pct)~="number")
        if type(pct)=="number" then
            pct=math.max(0,math.min(100,math.floor(pct+.5)))
            frame.percent:SetText(pct.."%")
            if pct<=20 then frame.percent:SetColor(1,.26,.23,1)
            elseif pct<=50 then frame.percent:SetColor(1,.6,.22,1)
            else frame.percent:SetColor(1,.85,.46,1) end
        end
    end
    if item then
        ZO_Inventory_BindSlot(hit,item.bag==BAG_WORN and SLOT_TYPE_EQUIPMENT or SLOT_TYPE_ITEM,item.slot,item.bag)
        ZO_Inventory_SetupSlot(hit,item.n,item.icon,item.usable,item.locked)
        hit:SetHidden(false)
        hit:SetMouseEnabled(true)
        local qualityColor=GetItemQualityColor(item.quality)
        if qualityColor and qualityColor.UnpackRGBA then frame:SetEdgeColor(qualityColor:UnpackRGBA())
        else color(frame,COLOR.border,"SetEdgeColor") end
        color(frame,COLOR.cell,"SetCenterColor")
    elseif enabled and emptyIndex~=nil then
        ZO_Inventory_BindSlot(hit,emptyBag==BAG_WORN and SLOT_TYPE_EQUIPMENT or SLOT_TYPE_ITEM,emptyIndex,emptyBag)
        ZO_Inventory_SetupSlot(hit,0,"",true,false)
        hit:SetHidden(false);hit:SetMouseEnabled(true)
        color(frame,COLOR.border,"SetEdgeColor")
        color(frame,COLOR.cell,"SetCenterColor")
    else
        hit:SetMouseEnabled(false);hit:SetHidden(true)
        color(frame,{.19,.10,.10,.75},"SetEdgeColor")
        color(frame,{.045,.025,.026,.4},"SetCenterColor")
    end
end
local function isConsumable(item)
    if not item or item.companionEquipment then return false end
    local kind,special=GetItemLinkItemType(item.link)
    if kind==ITEMTYPE_LOCKPICK or kind==ITEMTYPE_SOUL_GEM or kind==ITEMTYPE_TOOL or kind==ITEMTYPE_CROWN_REPAIR or kind==ITEMTYPE_GROUP_REPAIR or kind==ITEMTYPE_AVA_REPAIR or special==SPECIALIZED_ITEMTYPE_TROPHY_SCROLL or special==SPECIALIZED_ITEMTYPE_TROPHY_KEY then return true end
    local name=zo_strlower(item.name or "")
    if name:find("begnadigung",1,true) or name:find("pardon",1,true) or name:find("reparaturkiste",1,true) or name:find("repair kit",1,true) then return true end
    return ZO_ItemFilterUtils.IsItemLinkInItemTypeDisplayCategory(item.link,ITEM_TYPE_DISPLAY_CATEGORY_CONSUMABLE)
end
local function isGear(item)
    if not item then return false end
    local t=GetItemLinkItemType(item.link)
    return t==ITEMTYPE_ARMOR or t==ITEMTYPE_WEAPON or t==ITEMTYPE_JEWELRY
end
local function isExtra(item)
    if not item or item.companionEquipment or (settings.split and isConsumable(item)) then return false end
    local kind=GetItemLinkItemType(item.link)
    if item.unsellable or kind==ITEMTYPE_FURNISHING or kind==ITEMTYPE_FURNISHING_MATERIAL then return true end
    if kind==ITEMTYPE_ARMOR or kind==ITEMTYPE_WEAPON or kind==ITEMTYPE_JEWELRY then return false end
    if kind==ITEMTYPE_TRASH or kind==ITEMTYPE_TROPHY or kind==ITEMTYPE_TREASURE then return true end
    -- ESO filter data resolves the parent crafting category (which contains nested categories).
    for _,category in ipairs({GetItemLinkFilterTypeInfo(item.link)}) do
        if category==ITEMFILTERTYPE_CRAFTING or category==ITEMFILTERTYPE_MISCELLANEOUS then return true end
    end
    return false
end
local function filterSlot(item,query)
    if not item then return false end
    local category=filters[current][1]
    if settings.companionSplit and item.companionEquipment then return false end
    if settings.split and isConsumable(item) then return false end
    if settings.extraSplit and isExtra(item) then return false end
    -- The unfiltered main grid shows every non-consumable, including furnishings and miscellaneous items.
    if current>2 and not ZO_ItemFilterUtils.IsItemLinkInItemTypeDisplayCategory(item.link,category) then return false end
    return query=="" or zo_strlower(item.name):find(query,1,true)~=nil
end
local function refreshCurrencies()
    if not currencyWin then return end
    local entries,seen={},{}
    local function add(kind)
        if kind==nil or seen[kind] or not IsCurrencyValid(kind) then return end
        local name=GetCurrencyName(kind,false,false)
        if not name or name=="" then return end
        local loc=GetCurrencyPlayerStoredLocation(kind)
        local n=GetCurrencyAmount(kind,loc)
        if n==nil then return end
        seen[kind]=true
        entries[#entries+1]={name=zo_strformat("<<C:1>>",name),amount=n,icon=GetCurrencyKeyboardIcon(kind)}
    end
    add(CURT_MONEY);add(CURT_ALLIANCE_POINTS);add(CURT_TELVAR_STONES);add(CURT_CROWNS);add(CURT_CROWN_GEMS)
    for k=CURT_ITERATION_BEGIN,CURT_ITERATION_END do add(k) end
    currencyOffset=math.max(0,math.min(currencyOffset,math.max(0,#entries-#currencyRows)))
    for i,row in ipairs(currencyRows) do
        local e=entries[i+currencyOffset]
        row.control:SetHidden(e==nil)
        if e then row.icon:SetTexture(e.icon or "");row.name:SetText(e.name);row.amount:SetText(tostring(e.amount)) end
    end
end
local function refreshCompanionItems(items)
    local p=companionPanel
    if not p.win then return end
    p.win:SetHidden(not settings.companionSplit)
    sortItems(items)
    p.offset=math.max(0,math.min(p.offset,math.max(0,math.ceil(#items/5)-SIDE_ROWS)))
    for i,c in ipairs(p.cells) do fill(c,items[p.offset*5+i],nil,nil,false) end
    p.count:SetText(#items.." "..tr("Stapel","stacks"))
    if p.button then color(p.button,settings.companionSplit and COLOR.red or COLOR.panel,"SetCenterColor") end
end
local function render()
    if not win or not scene or not SCENE_MANAGER:IsShowing(SCENE) then return end
    dirty=false
    local total=GetBagSize(BAG_BACKPACK)
    local used=0
    local query=zo_strlower(search:GetText() or "")
    local filtered,consumableItems,rawItems,extraItems,companionItems={},{},{},{},{}
    local raw=settings.gearFirst==false and not settings.split and not settings.extraSplit and not settings.companionSplit and (current==1 or current==2) and query=="" and settings.sort==1
    for i=0,total-1 do
        local item=read(BAG_BACKPACK,i)
        if item then
            used=used+1
            if settings.companionSplit and item.companionEquipment and (query=="" or zo_strlower(item.name):find(query,1,true)) then companionItems[#companionItems+1]=item end
            if settings.split and isConsumable(item) and (query=="" or zo_strlower(item.name):find(query,1,true)) then consumableItems[#consumableItems+1]=item end
            if settings.extraSplit and isExtra(item) and (query=="" or zo_strlower(item.name):find(query,1,true)) then extraItems[#extraItems+1]=item end
            if not raw and filterSlot(item,query) then filtered[#filtered+1]=item end
        end
        if raw then rawItems[i+1]=item end
    end
    if raw then
        startRow=math.max(0,math.min(startRow,math.max(0,math.ceil(total/cols)-rows)))
        for i,c in ipairs(cells) do
            local slot=startRow*cols+i-1
            if slot<total then fill(c,rawItems[slot+1],BAG_BACKPACK,slot,true)
            else fill(c,nil,nil,nil,false) end
        end
    else
        sortItems(filtered)
        if settings.gearFirst~=false and (current==1 or current==2) then
            local equipment,other={},{};for _,it in ipairs(filtered) do local list=isGear(it) and equipment or other;list[#list+1]=it end
            for _,it in ipairs(other) do equipment[#equipment+1]=it end;filtered=equipment
        end
        local maxRow=math.max(0,math.ceil(#filtered/cols)-rows)
        startRow=math.max(0,math.min(maxRow,startRow))
        for i,c in ipairs(cells) do fill(c,filtered[startRow*cols+i],nil,nil,false) end
    end
    if consumableWin then
        consumableWin:SetHidden(not settings.split)
        sortItems(consumableItems)
        consumableOffset=math.max(0,math.min(consumableOffset,math.max(0,math.ceil(#consumableItems/5)-8)))
        for i,c in ipairs(consumables) do fill(c,consumableItems[consumableOffset*5+i],nil,nil,false) end
        consumableCount:SetText(#consumableItems.." "..tr("Stapel","stacks"))
    end
    if extraWin then
        extraWin:SetHidden(not settings.extraSplit)
        sortItems(extraItems)
        extraOffset=math.max(0,math.min(extraOffset,math.max(0,math.ceil(#extraItems/5)-SIDE_ROWS)))
        for i,c in ipairs(extras) do fill(c,extraItems[extraOffset*5+i],nil,nil,false) end
        extraCount:SetText(#extraItems.." "..tr("Stapel","stacks"))
    end
    if extraButton then color(extraButton,settings.extraSplit and COLOR.red or COLOR.panel,"SetCenterColor") end
    refreshCompanionItems(companionItems)
    refreshCurrencies()
    if splitButton then color(splitButton,settings.split and COLOR.red or COLOR.panel,"SetCenterColor") end
    if sortButton then color(sortButton,settings.sort~=1 and COLOR.red or COLOR.panel,"SetCenterColor") end
    for _,g in ipairs(gear) do fill(g.cell,read(BAG_WORN,g.slot),BAG_WORN,g.slot,true) end
    for i,tab in ipairs(tabs) do
        color(tab,i==current and COLOR.red or COLOR.panel,"SetCenterColor")
        color(tab,i==current and COLOR.gold or COLOR.border,"SetEdgeColor")
    end
    capacity:SetText(used.." / "..total..(raw and "" or ("  ·  "..#filtered.." "..tr("Treffer","results"))))
    purse:SetText(zo_strformat("<<1>>",GetCurrentMoney()).." |t20:20:EsoUI/Art/currency/currency_gold.dds|t")
end
local function queue()
    if dirty or not scene or not SCENE_MANAGER:IsShowing(SCENE) then return end
    dirty=true
end
local function floatingPanel(name,title,width,height,x,y)
    local p=HavocBigPack.StableUI.Create(WM,ADDON..name)
    p:SetDimensions(width,height);p:SetMouseEnabled(true);p:SetClampedToScreen(true);p:SetHidden(true)
    local sx=settings[name.."X"] or x
    local sy=settings[name.."Y"] or y
    HavocBigPack.StableUI.Anchor(p,TOPLEFT,GuiRoot,TOPLEFT,math.max(0,math.min(sx,HavocBigPack.StableUI.Width()-width)),math.max(0,math.min(sy,HavocBigPack.StableUI.Height()-height)))
    box(p,0,0,width,height,COLOR.bg,COLOR.gold)
    local top=box(p,3,3,width-6,29,COLOR.panel)
    label(top,4,0,width-14,29,title,"ZoFontGame",COLOR.gold,TEXT_ALIGN_CENTER)
    local grab=control(top,CT_CONTROL,0,0,width-6,29)
    grab:SetMouseEnabled(true)
    local moving,dx,dy
    grab:SetHandler("OnMouseDown",function(_,key)
        if key==MOUSE_BUTTON_INDEX_LEFT then local mx,my=HavocBigPack.StableUI.Mouse();dx=mx-HavocBigPack.StableUI.Left(p);dy=my-HavocBigPack.StableUI.Top(p);moving=true end
    end)
    grab:SetHandler("OnMouseUp",function() moving=false end)
    EM:RegisterForEvent(ADDON..name.."Move",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then moving=false end end)
    grab:SetHandler("OnUpdate",function()
        if not moving then return end
        if p:IsHidden() or IsInGamepadPreferredMode() then moving=false;return end
        local mx,my=HavocBigPack.StableUI.Mouse()
        local nx=math.max(0,math.min(mx-dx,HavocBigPack.StableUI.Width()-width))
        local ny=math.max(0,math.min(my-dy,HavocBigPack.StableUI.Height()-height))
        p:ClearAnchors();HavocBigPack.StableUI.Anchor(p,TOPLEFT,GuiRoot,TOPLEFT,nx,ny)
        settings[name.."X"],settings[name.."Y"]=nx,ny
    end)
    return p
end
local function makeStats(equipmentPanel)
    local stats={
        {STAT_MAGICKA_MAX,tr("Max. Magicka","Max Magicka")},
        {STAT_MAGICKA_REGEN_COMBAT,tr("Magickaregeneration","Magicka recovery")},
        {STAT_HEALTH_MAX,tr("Max. Leben","Max Health")},
        {STAT_HEALTH_REGEN_COMBAT,tr("Lebensregeneration","Health recovery")},
        {STAT_STAMINA_MAX,tr("Max. Ausdauer","Max Stamina")},
        {STAT_STAMINA_REGEN_COMBAT,tr("Ausdauerregeneration","Stamina recovery")},
        {STAT_SPELL_POWER,tr("Magiekraft","Spell damage")},
        {STAT_SPELL_CRITICAL,tr("Krit. Magietreffer","Spell critical"),true},
        {STAT_SPELL_PENETRATION,tr("Magiedurchdringung","Spell penetration")},
        {STAT_POWER,tr("Waffenkraft","Weapon damage")},
        {STAT_CRITICAL_STRIKE,tr("Krit. Waffentreffer","Weapon critical"),true},
        {STAT_PHYSICAL_PENETRATION,tr("Rüstungsdurchstoß","Physical penetration")},
        {STAT_SPELL_RESIST,tr("Magieresistenz","Spell resistance")},
        {STAT_PHYSICAL_RESIST,tr("Physische Resistenz","Physical resistance")},
        {STAT_CRITICAL_RESISTANCE,tr("Kritische Resistenz","Critical resistance")},
    }
    local sw,sh=334,478
    statsWin=HavocBigPack.StableUI.Create(WM,ADDON.."Stats")
    statsWin:SetDimensions(sw,sh);statsWin:SetHidden(true);statsWin:SetMouseEnabled(true)
    statsWin:SetClampedToScreen(true)
    box(statsWin,0,0,sw,sh,COLOR.bg,COLOR.gold)
    box(statsWin,3,3,sw-6,32,COLOR.panel)
    label(statsWin,13,3,sw-48,32,tr("CHARAKTERWERTE","CHARACTER STATS"),"ZoFontGameBold",COLOR.gold)
    button(statsWin,sw-35,5,28,27,"X",function() slideStats(false) end)
    statsValues={}
    for i,entry in ipairs(stats) do
        local gy=44+(i-1)*25+(i>6 and 7 or 0)+(i>12 and 7 or 0)
        if i==7 or i==13 then box(statsWin,9,gy-5,sw-18,1,COLOR.border,COLOR.border) end
        label(statsWin,12,gy,sw-100,25,entry[2],"ZoFontGame",COLOR.muted)
        statsValues[i]={stat=entry[1],percent=entry[3],text=label(statsWin,sw-91,gy,77,25,"","ZoFontGame",COLOR.gold,TEXT_ALIGN_RIGHT)}
    end
    box(statsWin,9,438,sw-18,1,COLOR.border,COLOR.border)
    label(statsWin,12,442,90,30,"Mundus","ZoFontGame",COLOR.gold)
    mundusLabel=label(statsWin,98,442,sw-112,30,"","ZoFontGameSmall",COLOR.gold,TEXT_ALIGN_RIGHT)
    updateStats=function()
        if not statsOpen then return end
        for _,entry in ipairs(statsValues) do
            local value=GetPlayerStat(entry.stat,STAT_BONUS_OPTION_APPLY_BONUS)
            if entry.percent then entry.text:SetText(string.format("%.1f%%",GetCriticalStrikeChance(value)))
            else entry.text:SetText(tostring(value)) end
        end
        local names={}
        for _,idx in ipairs({GetUnitActiveMundusStoneBuffIndices("player")}) do
            local name,_,_,_,_,icon=GetUnitBuffInfo("player",idx)
            if name then names[#names+1]=(icon and "|t24:24:"..icon.."|t " or "")..name end
        end
        mundusLabel:SetText(#names>0 and table.concat(names," / ") or tr("Kein Mundus","No Mundus"))
    end
    local progress=0
    local function anchor(p)
        statsWin:ClearAnchors()
        statsWin:SetAnchor(TOPRIGHT,equipmentPanel,TOPLEFT,sw*(1-p)-8,0)
        statsWin:SetAlpha(p)
    end
    slideStats=function(open)
        statsOpen=open
        EM:UnregisterForUpdate(ADDON.."StatsSlide")
        local from=progress
        local to=open and 1 or 0
        local started=GetFrameTimeMilliseconds()
        if open then statsWin:SetHidden(false);updateStats() end
        anchor(from)
        EM:RegisterForUpdate(ADDON.."StatsSlide",16,function()
            local t=math.min(1,(GetFrameTimeMilliseconds()-started)/180)
            t=1-(1-t)^3
            progress=from+(to-from)*t
            anchor(progress)
            if t>=1 then
                EM:UnregisterForUpdate(ADDON.."StatsSlide")
                if not open then statsWin:SetHidden(true) end
            end
        end)
    end
    EM:RegisterForEvent(ADDON.."Stats",EVENT_STATS_UPDATED,function(_,unit)
        if unit=="player" and statsOpen then updateStats() end
    end)
    EM:AddFilterForEvent(ADDON.."Stats",EVENT_STATS_UPDATED,REGISTER_FILTER_UNIT_TAG,"player")
end
-- Compact, read-only overview of the currently researching traits below the equipment panel.
local researchPanel,researchTitle,researchEmpty
local researchRows,researchEntries={},{}
local researchOffset,researchScanAt,researchDirty=0,0,true
local function researchTime(seconds)
    local s=math.max(0,math.ceil(seconds))
    local days=math.floor(s/86400)
    local hours=math.floor(s/3600)%24
    local minutes=math.floor(s/60)%60
    if days>0 then return string.format("%d%s %02dh",days,tr("T","d"),hours) end
    if hours>0 then return string.format("%dh %02dm",hours,minutes) end
    return string.format("%dm %02ds",minutes,s%60)
end
local function scanResearch(now)
    local out={}
    for _,craft in ipairs({CRAFTING_TYPE_BLACKSMITHING,CRAFTING_TYPE_CLOTHIER,CRAFTING_TYPE_WOODWORKING,CRAFTING_TYPE_JEWELRYCRAFTING}) do
        for line=1,GetNumSmithingResearchLines(craft) do
            local name,icon,numTraits=GetSmithingResearchLineInfo(craft,line)
            for trait=1,numTraits or 0 do
                local duration,left=GetSmithingResearchLineTraitTimes(craft,line,trait)
                if duration and left and left>0 then
                    local traitType=GetSmithingResearchLineTraitInfo(craft,line,trait)
                    local traitName=GetString("SI_ITEMTRAITTYPE",traitType)
                    out[#out+1]={name=zo_strformat("<<C:1>>",name),icon=icon,trait=traitName,craft=GetCraftingSkillName(craft),ends=now+left,craftType=craft,line=line}
                    break
                end
            end
        end
    end
    table.sort(out,function(a,b)
        if a.ends~=b.ends then return a.ends<b.ends end
        if a.craftType~=b.craftType then return a.craftType<b.craftType end
        return a.line<b.line
    end)
    researchEntries=out
    researchScanAt=now
    researchDirty=false
end
local function updateResearch()
    if not researchPanel or not SCENE_MANAGER:IsShowing(SCENE) then return end
    local now=GetFrameTimeSeconds()
    if researchDirty or now-researchScanAt>=15 or (researchEntries[1] and researchEntries[1].ends<=now) then scanResearch(now) end
    local total=#researchEntries
    local maxOffset=math.max(0,math.ceil(total/2)*2-#researchRows)
    researchOffset=math.max(0,math.min(researchOffset,maxOffset))
    researchTitle:SetText(tr("Analysen","Research").." ("..total..")"..(maxOffset>0 and "  + " or ""))
    researchEmpty:SetHidden(total>0)
    for i,row in ipairs(researchRows) do
        local entry=researchEntries[i+researchOffset]
        row.entry=entry
        row.control:SetHidden(not entry)
        if entry then
            local remaining=entry.ends-now
            row.icon:SetTexture(entry.icon or "")
            row.time:SetText(researchTime(remaining))
            row.time:SetColor(remaining<3600 and .6 or .91,remaining<3600 and .94 or .73,remaining<3600 and .57 or .36,1)
        end
    end
end
local function makeResearch(parent,width,height,y)
    local available=height-y-8
    if available<54 then return end
    local panelW=width-12
    researchPanel=box(parent,6,y,panelW,available,COLOR.bg,COLOR.border)
    researchTitle=label(researchPanel,4,0,panelW-8,24,"","ZoFontGameBold",COLOR.gold,TEXT_ALIGN_CENTER)
    researchEmpty=label(researchPanel,3,26,panelW-6,25,tr("Keine laufenden Analysen","No active research"),"ZoFontGameSmall",COLOR.muted,TEXT_ALIGN_CENTER)
    local rowH=30
    local colW=math.floor((panelW-12)/2)
    local visibleRows=math.min(6,math.floor((available-30)/rowH))
    local function scroll(_,delta)
        researchOffset=researchOffset+(delta<0 and 2 or -2)
        updateResearch()
    end
    researchPanel:SetMouseEnabled(true)
    researchPanel:SetHandler("OnMouseWheel",scroll)
    for i=1,visibleRows*2 do
        local row=box(researchPanel,4+((i-1)%2)*(colW+4),26+math.floor((i-1)/2)*rowH,colW,rowH-3,COLOR.panel,COLOR.border)
        local entry={control=row,icon=control(row,CT_TEXTURE,2,2,22,22),time=label(row,26,0,colW-27,rowH-3,"","ZoFontGameSmall",COLOR.gold,TEXT_ALIGN_CENTER)}
        entry.icon:SetMouseEnabled(false)
        row:SetMouseEnabled(true)
        row:SetHandler("OnMouseEnter",function(self)
            local e=entry.entry
            if e then tip(self,e.craft.."\n"..e.name.." - "..e.trait.."\n"..tr("Restzeit: ","Remaining: ")..researchTime(e.ends-GetFrameTimeSeconds())) end
        end)
        row:SetHandler("OnMouseExit",clearTip)
        row:SetHandler("OnMouseWheel",scroll)
        researchRows[i]=entry
        row:SetHidden(true)
    end
end

local function toggleCompanion(arg)
    settings.companionSplit=arg=="an" or (arg~="aus" and not settings.companionSplit)
    companionPanel.offset=0;current=1;startRow=0;dirty=true
end
local function makeCompanionToggle(parent,x,y)
    companionPanel.button=button(parent,x,y,44,27,tr("Gefährtenausrüstung trennen / zusammenführen","Split / merge companion equipment"),function() toggleCompanion("") end,"EsoUI/Art/Inventory/inventory_tabIcon_companion_up.dds")
end
local function makeCompanionPanel(inventoryX,y,sw,cw)
    local p=companionPanel
    local width=math.max(sw,220)
    local height=SIDE_ROWS*step+58
    p.win=floatingPanel("CompanionEquipment",tr("Gefährtenausrüstung","Companion equipment"),width,height,math.max(0,inventoryX-cw-width-24),y)
    local function scroll(delta) p.offset=math.max(0,p.offset+(delta<0 and 1 or -1));dirty=true end
    p.win:SetHandler("OnMouseWheel",function(_,delta)scroll(delta)end)
    local inset=math.floor((width-5*step)/2)+2
    for i=1,5*SIDE_ROWS do p.cells[i]=makeSlot(p.win,inset+((i-1)%5)*step,36+math.floor((i-1)/5)*step,cellSize,nil,nil,scroll) end
    p.count=label(p.win,6,36+SIDE_ROWS*step,width-70,20,"","ZoFontGameSmall",COLOR.muted)
    button(p.win,width-64,36+SIDE_ROWS*step,28,20,tr("Nach oben","Up"),function() p.offset=math.max(0,p.offset-1);dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_upArrow.dds")
    button(p.win,width-34,36+SIDE_ROWS*step,28,20,tr("Nach unten","Down"),function() p.offset=p.offset+1;dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds")
end
-- Preserve existing custom anchors, but give these two enlarged panels room when stacked.
local function separateTallPanels(sw)
    local a,b=companionPanel.win,extraWin
    local stable=HavocBigPack.StableUI
    local ax,ay=stable.Left(a),stable.Top(a)
    local bx,by=stable.Left(b),stable.Top(b)
    local aw=math.max(sw,220)
    local height=SIDE_ROWS*step+58
    local gap=10
    if ax+aw<=bx or bx+sw<=ax then return end
    if ay+height+gap<=by or by+height+gap<=ay then return end
    local screenH=stable.Height()
    if 2*height+gap>screenH then return end
    local function move(panel,name,x,y)
        panel:ClearAnchors();stable.Anchor(panel,TOPLEFT,GuiRoot,TOPLEFT,x,y)
        settings[name.."X"],settings[name.."Y"]=x,y
    end
    if ay<=by then
        local y=math.max(0,math.min(ay,screenH-2*height-gap))
        if y~=ay then move(a,"CompanionEquipment",ax,y) end
        move(b,"Extras",bx,y+height+gap)
    else
        local y=math.max(0,math.min(by,screenH-2*height-gap))
        if y~=by then move(b,"Extras",bx,y) end
        move(a,"CompanionEquipment",ax,y+height+gap)
    end
end
local function create()
    local h=HavocBigPack.StableUI.Height()
    step=math.max(30,math.min(51,math.floor((h-126)/16)))
    rows=math.max(10,math.min(18,math.floor((h-126)/step)))
    cellSize=step-4
    local gearW=step*4+10
    local w=gearW+step*13+40
    local height=rows*step+112
    win=HavocBigPack.StableUI.Create(WM,ADDON.."Inventory")
    win:SetDimensions(w,height)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetHidden(true)
    local x=settings.x or math.max(0,HavocBigPack.StableUI.Width()-w-36)
    local y=settings.y or math.max(0,(h-height)/2)
    HavocBigPack.StableUI.Anchor(win,TOPLEFT,GuiRoot,TOPLEFT,math.max(0,math.min(x,HavocBigPack.StableUI.Width()-w)),math.max(0,math.min(y,h-height)))
    box(win,0,0,w,height,COLOR.bg,COLOR.gold)
    local header=box(win,3,3,w-6,43,COLOR.panel,COLOR.border)
    label(header,12,0,w-246,43,"HAVOC  /  "..tr("INVENTAR","INVENTORY"),"ZoFontWinH4",COLOR.gold)
    local dragging,dx,dy
    local grip=control(header,CT_CONTROL,0,0,w-234,43)
    grip:SetMouseEnabled(true)
    grip:SetHandler("OnMouseDown",function(_,key)
        if key==MOUSE_BUTTON_INDEX_LEFT then local mx,my=HavocBigPack.StableUI.Mouse();dx=mx-HavocBigPack.StableUI.Left(win);dy=my-HavocBigPack.StableUI.Top(win);dragging=true end
    end)
    grip:SetHandler("OnMouseUp",function() dragging=false end)
    EM:RegisterForEvent(ADDON.."Move",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then dragging=false end end)
    grip:SetHandler("OnUpdate",function()
        if not dragging then return end
        if IsInGamepadPreferredMode() then dragging=false;return end
        -- The global mouse-up event below ends a drag even outside the title bar.
        local mx,my=HavocBigPack.StableUI.Mouse()
        local nx=math.max(0,math.min(mx-dx,HavocBigPack.StableUI.Width()-w))
        local ny=math.max(0,math.min(my-dy,HavocBigPack.StableUI.Height()-height))
        win:ClearAnchors();HavocBigPack.StableUI.Anchor(win,TOPLEFT,GuiRoot,TOPLEFT,nx,ny)
        settings.x,settings.y=nx,ny
    end)
    button(header,w-230,5,80,33,"Alarm",function() local fn=SLASH_COMMANDS["/havocalarmsettings"];if fn then fn("inventory") end end)
    button(header,w-146,5,41,33,tr("BigPack Einstellungen","BigPack settings"),function() if SLASH_COMMANDS["/havocbigpacksettings"] then SLASH_COMMANDS["/havocbigpacksettings"]("") end end,"EsoUI/Art/ChatWindow/chat_options_up.dds")
    button(header,w-100,5,45,33,"ESO",function()
        local main=MAIN_MENU_KEYBOARD
        local info=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
        if info and main.SetLastSceneName then main:SetLastSceneName(info,"inventory") end
        SCENE_MANAGER:Show("inventory")
    end)
    button(header,w-50,5,38,33,"×",function() SCENE_MANAGER:Hide(SCENE) end)
    local gridX=gearW+step+16
    local gridY=82
    local gPanel=box(win,8,52,gearW-6,height-64,COLOR.panel)
    label(gPanel,6,3,gearW-18,24,tr("Ausrüstung","Equipment"),"ZoFontGame",COLOR.gold,TEXT_ALIGN_CENTER)
    local slots={
        {EQUIP_SLOT_HEAD,1,0,tr("Kopf","Head")},{EQUIP_SLOT_SHOULDERS,0,1,tr("Schulter","Shoulders")},
        {EQUIP_SLOT_CHEST,1,1,tr("Brust","Chest")},{EQUIP_SLOT_NECK,2,1,tr("Hals","Neck")},
        {EQUIP_SLOT_HAND,0,2,tr("Hände","Hands")},{EQUIP_SLOT_WAIST,1,2,tr("Taille","Waist")},
        {EQUIP_SLOT_RING1,2,2,tr("Ring 1","Ring 1")},{EQUIP_SLOT_LEGS,1,3,tr("Beine","Legs")},
        {EQUIP_SLOT_RING2,2,3,tr("Ring 2","Ring 2")},{EQUIP_SLOT_COSTUME,0,4,tr("Verkleidung","Disguise")},
        {EQUIP_SLOT_FEET,1,4,tr("Füße","Feet")},
        {EQUIP_SLOT_MAIN_HAND,0,6,tr("Waffe","Main hand")},{EQUIP_SLOT_OFF_HAND,1,6,tr("Nebenhand","Off hand")},
        {EQUIP_SLOT_POISON,2,6,tr("Gift","Poison")},
        {EQUIP_SLOT_BACKUP_MAIN,0,8,tr("Reserve","Backup main")},{EQUIP_SLOT_BACKUP_OFF,1,8,tr("Reserve","Backup off")},
        {EQUIP_SLOT_BACKUP_POISON,2,8,tr("Gift","Poison")},
    }
    for _,s in ipairs(slots) do
        if s[1]~=nil then gear[#gear+1]={slot=s[1],cell=makeSlot(gPanel,math.floor((gearW-6-step*3)/2)+s[2]*step,35+s[3]*step,cellSize,s[4],s[1])} end
    end
    local equipmentFooter=35+10*step
    label(gPanel,8,equipmentFooter,gearW-22,24,tr("Gold","Gold"),"ZoFontGameSmall",COLOR.muted,TEXT_ALIGN_CENTER)
    purse=label(gPanel,6,equipmentFooter+24,gearW-18,32,"","ZoFontGame",COLOR.gold,TEXT_ALIGN_CENTER)
    local searchBox=box(win,gridX,49,cols*step-198,27,COLOR.cell)
    makeCompanionToggle(win,gridX+cols*step-192,49)
    sortButton=button(win,gridX+cols*step-144,49,43,27,tr("Sortierung auswählen","Choose sorting"),function(self)
        ClearMenu()
        for i,name in ipairs(sortNames) do
            local index=i
            AddMenuItem((settings.sort==i and "[x] " or "")..name,function() settings.sort=index;startRow=0;dirty=true end)
        end
        ShowMenu(self)
    end,"EsoUI/Art/Miscellaneous/list_sortHeader_icon_neutral.dds")
    splitButton=button(win,gridX+cols*step-96,49,44,27,tr("Verbrauchsgüter trennen / zusammenführen","Split / merge consumables"),function()
        settings.split=not settings.split;current=1;startRow=0;dirty=true
    end,"EsoUI/Art/Inventory/inventory_tabIcon_consumables_up.dds")
    extraButton=button(win,gridX+cols*step-48,49,44,27,tr("Einrichtungen / Materialien / Sonstiges trennen","Separate furnishings, materials and extras"),function()
        settings.extraSplit=not settings.extraSplit;current=1;startRow=0;dirty=true
    end,"EsoUI/Art/Inventory/inventory_sell_forbidden_icon.dds")
    local searchWidth=cols*step-214
    search=control(searchBox,CT_EDITBOX,8,0,searchWidth,27)
    search:SetFont("ZoFontGame")
    search:SetColor(1,.91,.8,1)
    search:SetMaxInputChars(100)
    search:SetHandler("OnTextChanged",function() startRow=0;queue() end)
    search:SetHandler("OnEnter",function(self) self:LoseFocus() end)
    search:SetHandler("OnEscape",function(self) self:LoseFocus() end)
    if search.SetDefaultText then search:SetDefaultText(tr("Suchen…","Search…")) end
    for i,entry in ipairs(filters) do
        local idx=i
        tabs[i]=button(win,gearW+10,gridY+(i-1)*step,cellSize,cellSize,entry[3],function() selectTab(idx) end,iconPath(entry[2]))
    end
    local tabY=gridY+#filters*step
    button(win,gearW+10,tabY,cellSize,cellSize,tr("Handwerksbeutel","Craft bag"),function() nativeTab(SI_INVENTORY_MODE_CRAFT_BAG,false) end,"EsoUI/Art/Inventory/inventory_tabIcon_Craftbag_up.dds")
    button(win,gearW+10,tabY+step,cellSize,cellSize,"Q",function() nativeTab(nil,true) end)
    local function mainScroll(delta) startRow=math.max(0,startRow+(delta<0 and 1 or -1));dirty=true end
    win:SetHandler("OnMouseWheel",function(_,delta) mainScroll(delta) end)
    for i=1,rows*cols do
        local c=makeSlot(win,gridX+((i-1)%cols)*step,gridY+math.floor((i-1)/cols)*step,cellSize,nil,nil,mainScroll)
        cells[i]=c
    end
    capacity=label(win,gridX,gridY+rows*step-1,cols*step,25,"","ZoFontGameSmall",COLOR.muted,TEXT_ALIGN_RIGHT)
    local sw=5*step+16
    local sh=8*step+58
    local sx=math.max(0,x-sw-12)
    consumableWin=floatingPanel("Consumables",tr("Verbrauchsgüter","Consumables"),sw,sh,sx,y)
    local function consumeScroll(delta) consumableOffset=math.max(0,consumableOffset+(delta<0 and 1 or -1));dirty=true end
    consumableWin:SetHandler("OnMouseWheel",function(_,delta) consumeScroll(delta) end)
    for i=1,40 do consumables[i]=makeSlot(consumableWin,8+((i-1)%5)*step,36+math.floor((i-1)/5)*step,cellSize,nil,nil,consumeScroll) end
    consumableCount=label(consumableWin,6,36+8*step,sw-70,20,"","ZoFontGameSmall",COLOR.muted)
    button(consumableWin,sw-64,36+8*step,28,20,tr("Nach oben","Up"),function() consumableOffset=math.max(0,consumableOffset-1);dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_upArrow.dds")
    button(consumableWin,sw-34,36+8*step,28,20,tr("Nach unten","Down"),function() consumableOffset=consumableOffset+1;dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds")
    local eh=SIDE_ROWS*step+58
    extraWin=floatingPanel("Extras",tr("Einrichtungen / Sonstiges","Furnishings / extras"),sw,eh,sx,y+sh+10)
    local function extraScroll(delta) extraOffset=math.max(0,extraOffset+(delta<0 and 1 or -1));dirty=true end
    extraWin:SetHandler("OnMouseWheel",function(_,delta)extraScroll(delta)end)
    for i=1,5*SIDE_ROWS do extras[i]=makeSlot(extraWin,8+((i-1)%5)*step,36+math.floor((i-1)/5)*step,cellSize,nil,nil,extraScroll) end
    extraCount=label(extraWin,6,36+SIDE_ROWS*step,sw-70,20,"","ZoFontGameSmall",COLOR.muted)
    button(extraWin,sw-64,36+SIDE_ROWS*step,28,20,tr("Nach oben","Up"),function()extraOffset=math.max(0,extraOffset-1);dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_upArrow.dds")
    button(extraWin,sw-34,36+SIDE_ROWS*step,28,20,tr("Nach unten","Down"),function()extraOffset=extraOffset+1;dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds")
    local ch=math.min(426,math.max(265,h-sh-25))
    local cw=math.max(330,sw+70)
    currencyWin=floatingPanel("Currencies",tr("Währungen","Currencies"),cw,ch,math.max(0,x-cw-12),math.min(y+sh+10,h-ch))
    currencyWin:SetHandler("OnMouseWheel",function(_,delta) currencyOffset=math.max(0,currencyOffset+(delta<0 and 1 or -1));dirty=true end)
    local count=math.floor((ch-64)/30)
    for i=1,count do
        local row=box(currencyWin,7,34+(i-1)*30,cw-14,28,COLOR.panel)
        local icon=control(row,CT_TEXTURE,4,3,22,22);icon:SetMouseEnabled(false)
        currencyRows[i]={control=row,icon=icon,name=label(row,31,0,cw-139,28,"","ZoFontGame",COLOR.muted),amount=label(row,cw-109,0,90,28,"","ZoFontGame",COLOR.gold,TEXT_ALIGN_RIGHT)}
    end
    button(currencyWin,cw-64,ch-26,28,22,tr("Nach oben","Up"),function() currencyOffset=math.max(0,currencyOffset-1);dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_upArrow.dds")
    button(currencyWin,cw-34,ch-26,28,22,tr("Nach unten","Down"),function() currencyOffset=currencyOffset+1;dirty=true end,"EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds")
    makeCompanionPanel(x,y,sw,cw)
    separateTallPanels(sw)
    makeStats(gPanel)
    button(gPanel,math.floor((gearW-6-94)/2),equipmentFooter+60,94,34,tr("Charakterwerte","Character stats"),function() slideStats(not statsOpen) end,"EsoUI/Art/MainMenu/menuBar_character_up.dds")
    makeResearch(gPanel,gearW-6,height-64,equipmentFooter+120)
    scene=ZO_Scene:New(SCENE,SCENE_MANAGER)
    scene:AddFragment(ZO_SimpleSceneFragment:New(win))
    if FRAGMENT_GROUP and FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW then scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    elseif MOUSE_UI_MODE_FRAGMENT then scene:AddFragment(MOUSE_UI_MODE_FRAGMENT) end
    local main=MAIN_MENU_KEYBOARD
    local cat=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
    if cat and main.AddRawScene then main:AddRawScene(SCENE,MENU_CATEGORY_INVENTORY,cat) end
    if settings.enabled~=false and cat and main.SetLastSceneName then main:SetLastSceneName(cat,SCENE) end
    local native=SCENE_MANAGER:GetScene("inventory")
    if native then
        nativeReturn=HavocBigPack.StableUI.Create(WM,ADDON.."NativeReturn")
        nativeReturn:SetDimensions(174,35);HavocBigPack.StableUI.Anchor(nativeReturn,TOPLEFT,GuiRoot,TOPLEFT,24,105)
        nativeReturn:SetHidden(true)
        button(nativeReturn,0,0,174,35,tr("Zurück zu Havoc","Back to Havoc"),function()
            returnMode=nil;nativeReturn:SetHidden(true);SCENE_MANAGER:Show(SCENE)
        end)
        native:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_HIDING or state==SCENE_HIDDEN then
                nativeReturn:SetHidden(true)
                if returnMode then
                    returnMode=nil
                    if settings.enabled~=false and cat and main.SetLastSceneName then main:SetLastSceneName(cat,SCENE) end
                end
            end
        end)
        if INVENTORY_MENU_BAR and INVENTORY_MENU_BAR.ToggleQuickslotsTab then
            ZO_PreHook(INVENTORY_MENU_BAR,"ToggleQuickslotsTab",function()
                if returnMode=="quick" and SCENE_MANAGER:IsShowing("inventory") and KEYBOARD_QUICKSLOT_FRAGMENT and KEYBOARD_QUICKSLOT_FRAGMENT:IsShowing() then
                    returnMode=nil;nativeReturn:SetHidden(true);SCENE_MANAGER:Show(SCENE);return true
                end
            end)
        end
    end
    local quickKeys={alignment=KEYBIND_STRIP_ALIGN_CENTER,{name=tr("Schnellplätze","Quickslots"),keybind="UI_SHORTCUT_QUICK_SLOTS",ethereal=true,callback=function() nativeTab(nil,true) end}}
    local quickRegistered=false
    scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING or state==SCENE_SHOWN then
            -- Native character fragments set this flag when shown; our custom inventory has no such fragment.
            -- Reset only the fragment flag, leaving ESO death and other item restrictions intact.
            if ZO_Character_SetIsShowingReadOnlyFragment then ZO_Character_SetIsShowingReadOnlyFragment(false) end
            dirty=true
            researchDirty=true;researchOffset=0;updateResearch()
            currencyWin:SetHidden(false)
            consumableWin:SetHidden(not settings.split);extraWin:SetHidden(not settings.extraSplit);companionPanel.win:SetHidden(not settings.companionSplit)
            if not quickRegistered and KEYBIND_STRIP then KEYBIND_STRIP:AddKeybindButtonGroup(quickKeys);quickRegistered=true end
            if settings.enabled~=false and cat and main.SetLastSceneName then main:SetLastSceneName(cat,SCENE) end
        elseif state==SCENE_HIDING or state==SCENE_HIDDEN then
            if state==SCENE_HIDDEN then clearSeenNew() end
            dragging=false;dirty=false;search:LoseFocus();clearTip()
            consumableWin:SetHidden(true);currencyWin:SetHidden(true);extraWin:SetHidden(true);companionPanel.win:SetHidden(true)
            if statsWin then slideStats(false);statsWin:SetHidden(true) end
            if quickRegistered and KEYBIND_STRIP then KEYBIND_STRIP:RemoveKeybindButtonGroup(quickKeys);quickRegistered=false end
        end
    end)
    EM:RegisterForUpdate(ADDON.."ResearchClock",1000,updateResearch)
    EM:RegisterForUpdate(ADDON.."VisibleRefresh",100,function()
        if dirty then render();if statsOpen and updateStats then updateStats() end end
    end)
end
local function toggle()
    if not scene then return end
    if SCENE_MANAGER:IsShowing(SCENE) then SCENE_MANAGER:Hide(SCENE)
    else SCENE_MANAGER:Show(SCENE) end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON,EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,nil,{enabled=true,split=true,sort=1,marked={},hideUnsellable=true,extraSplit=false,companionSplit=true})
    if settings.split==nil then settings.split=true end
    if settings.companionSplit==nil then settings.companionSplit=true end
    settings.sort=settings.sort or 1;settings.marked=settings.marked or {}
    setupSaleGuard()
    create()
    SLASH_COMMANDS["/havocbigpack"]=toggle
    SLASH_COMMANDS["/havocbigpacksplit"]=function() settings.split=not settings.split;current=1;startRow=0;dirty=true end
    SLASH_COMMANDS["/havocbigpackextras"]=function(arg)settings.extraSplit=arg=="an" or (arg~="aus" and not settings.extraSplit);current=1;startRow=0;dirty=true end
    SLASH_COMMANDS["/havocbigpackgefaehrteneq"]=toggleCompanion
    SLASH_COMMANDS["/havocbigpackverkauf"]=function(arg)settings.hideUnsellable=arg~="aus" end
    SLASH_COMMANDS["/havocbigpackinventar"]=function(arg)
        settings.enabled=arg~="aus"
        local main=MAIN_MENU_KEYBOARD
        local cat=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
        if cat and main.SetLastSceneName then main:SetLastSceneName(cat,settings.enabled and SCENE or "inventory") end
    end
    SLASH_COMMANDS["/havocbigpackreset"]=function()
        settings.x=nil;settings.y=nil
        win:ClearAnchors()
        HavocBigPack.StableUI.Anchor(win,TOPLEFT,GuiRoot,TOPLEFT,math.max(0,HavocBigPack.StableUI.Width()-win:GetWidth()-36),math.max(0,(HavocBigPack.StableUI.Height()-win:GetHeight())/2))
    end
    SLASH_COMMANDS["/havocbigpackoriginal"]=function()
        local main=MAIN_MENU_KEYBOARD
        local cat=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
        if cat and main.SetLastSceneName then main:SetLastSceneName(cat,"inventory") end
        SCENE_MANAGER:Show("inventory")
    end
    for _,bag in ipairs({BAG_BACKPACK,BAG_WORN}) do
        local ns=ADDON.."Slot"..bag
        EM:RegisterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,queue)
        EM:AddFilterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,bag)
    end
    EM:RegisterForEvent(ADDON.."Full",EVENT_INVENTORY_FULL_UPDATE,queue)
    for _,event in ipairs({EVENT_RECIPE_LEARNED,EVENT_STYLE_LEARNED,EVENT_COLLECTIBLE_UPDATED,EVENT_SMITHING_TRAIT_RESEARCH_STARTED,EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED,EVENT_SMITHING_TRAIT_RESEARCH_CANCELED}) do EM:RegisterForEvent(ADDON.."Knowledge",event,queue) end
    for _,event in ipairs({EVENT_SMITHING_TRAIT_RESEARCH_STARTED,EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED,EVENT_SMITHING_TRAIT_RESEARCH_CANCELED,EVENT_SMITHING_TRAIT_RESEARCH_TIMES_UPDATED}) do EM:RegisterForEvent(ADDON.."Research",event,function()researchDirty=true end) end
    EM:RegisterForEvent(ADDON.."Money",EVENT_CURRENCY_UPDATE,queue)
    EM:RegisterForEvent(ADDON.."Space",EVENT_INVENTORY_BOUGHT_BAG_SPACE,queue)
    EM:RegisterForEvent(ADDON.."Mount",EVENT_RIDING_SKILL_IMPROVEMENT,queue)
end
EM:RegisterForEvent(ADDON,EVENT_ADD_ON_LOADED,loaded)
