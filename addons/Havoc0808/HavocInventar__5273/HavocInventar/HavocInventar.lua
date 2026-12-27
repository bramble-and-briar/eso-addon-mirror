
local A = "HavocInventar"
HavocInventar = {} -- One public namespace for the XML keybinding.
local addon = HavocInventar
ZO_CreateStringId("SI_BINDING_NAME_HAVOC_INVENTORY","Havoc-Inventar öffnen")
local SCENE = "havocInventory"
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
local defaults = { hidden = false, combat = false, sort = 1, savedIds={}, savedLinks={}, openWithI=true, panelPositions={}, bagScale=1, walletScale=1, bankStyle=true, language="auto" }
local sv, hud, win, scene, hudRows
local language="de"
local english={
    ["Mausrad: Taschengröße ändern"]="Mouse wheel: resize bag",
    ["Taschengröße: "]="Bag scale: ",
    ["Währungsgröße: "]="Currency scale: ",
    ["Mausrad: Währungsgröße ändern"]="Mouse wheel: resize currency panel",
    ["Gold pro Stapel · E / Rechtsklick verkauft · Geschützte ausgeblendet"]="Gold per stack · E / right-click sells · Protected items hidden",
    ["Gold pro Stapel · Anklicken für Rückkauf"]="Gold per stack · Select to buy back",
    ["Rückkauf"]="Buyback",
    ["RÜCKKAUF"]="BUYBACK",
    ["Zurückkaufen"]="Buy back",
    ["Anklicken für Details · Zurückkaufen zum angezeigten Preis"]="Select for details · Buy back at the listed price",
    ["Nicht genug Gold"]="Not enough gold",
    ["Keine verkauften Gegenstände zum Rückkauf"]="No sold items available for buyback",
    ["Havoc: Gegenstand sichern"]="Havoc: Save item",
    ["Havoc: Sicherung entfernen"]="Havoc: Remove protection",
    ["Havoc: Alle Stapel sichern"]="Havoc: Save all stacks",
    ["Havoc-Sicherung aktiv"]="Havoc protection active",
    ["  ·  Mausrad"]="  ·  Mouse wheel",
    ["  ·  Menge "]="  ·  Qty ",
    ["  ·  Stufe "]="  ·  Level ",
    ["  |  Mausrad"]="  |  Mouse wheel",
    ["  Lad. "]="  Chg. ",
    [" geschützt"]=" protected",
    [" Markierungen aus ItemSaverLite übernommen."]=" marks imported from ItemSaverLite.",
    [" Plätze · "]=" slots · ",
    [" pro Stück"]=" each",
    [" Teile: "]=" pieces: ",
    [" Treffer"]=" results",
    [" von "]=" of ",
    ["◇  EIGENSCHAFT"]="◇  TRAIT",
    ["✦  VERZAUBERUNG"]="✦  ENCHANTMENT",
    ["Ablegen"]="Unequip",
    ["Aktiv"]="Active",
    ["Alle"]="All",
    ["Alle Stapel dieses Gegenstands markieren"]="Mark all stacks of this item",
    ["Allianzpunkte"]="Alliance Points",
    ["Anklicken für Details · Kaufen öffnet die ESO-Bestätigung"]="Click for details · Buy opens ESO confirmation",
    ["Anlegen bitte im ESO-Standardinventar, damit die Bindung bestätigt werden kann."]="Equip in the original ESO inventory to confirm binding.",
    ["Anlegen bitte im ESO-Standardinventar, damit die Bindung geprüft wird."]="Equip in the original ESO inventory to check binding.",
    ["Ausrüsten"]="Equip",
    ["AUSRÜSTUNG"]="EQUIPMENT",
    ["Ausrüstung kann im Kampf hier nicht gewechselt werden."]="Equipment cannot be changed here during combat.",
    ["Beim Verkauf ausgeblendet · keine ESO-Sperre"]="Hidden when selling · not locked by ESO",
    ["Beine"]="Legs",
    ["Benutzen"]="Use",
    ["BESCHREIBUNG"]="DESCRIPTION",
    ["Brust"]="Chest",
    ["DEINE TASCHE"]="YOUR BAG",
    ["Der Gegenstand ist noch in Abklingzeit."]="This item is still on cooldown.",
    ["Der Gegenstand wurde verschoben. Bitte erneut auswählen."]="The item has moved. Select it again.",
    ["Der Platz oder die zweite Hand ist geschützt."]="The slot or off hand is protected.",
    ["EIGENSCHAFT BEI BENUTZUNG"]="TRAIT ON USE",
    ["Episch"]="Epic",
    ["Erlesen"]="Fine",
    ["ESO erlaubt diese Aktion hier nicht. Nutze das normale ESO-Inventar."]="ESO does not allow this action here. Use the original inventory.",
    ["ESO erlaubt nicht, diesen Gegenstand anzulegen."]="ESO does not allow this item to be equipped.",
    ["ESO hat die Aktion nicht erlaubt. Nutze dafür das ESO-Standardinventar."]="ESO did not allow this action. Use the original inventory.",
    ["ESO-Inventar"]="ESO Inventory",
    ["ESO-Liste"]="ESO List",
    ["ESO-Sperre aktiv"]="ESO lock active",
    ["ESO-Sperre entfernen"]="Remove ESO lock",
    ["ESO-Standard"]="ESO Default",
    ["Fachreihenfolge"]="Slot order",
    ["Fenster verschieben: Linke Maustaste halten"]="Move window: hold left mouse button",
    ["Fensterpositionen zurueckgesetzt."]="Window positions reset.",
    ["FIXIERT  ·  Erneut klicken zum Lösen"]="PINNED  ·  Click again to unpin",
    ["Füße"]="Feet",
    ["Gefährtenausrüstung bitte im ESO-Standardmenü wechseln."]="Change companion gear in the original ESO menu.",
    ["Gegenstand mit ESO sperren"]="Lock item in ESO",
    ["Gegenstand schützen"]="Protect item",
    ["GEGENSTANDSDETAILS"]="ITEM DETAILS",
    ["Geschützt"]="Protected",
    ["GILDEN"]="GUILDS",
    ["GRUPPE & SUCHE"]="GROUP & FINDER",
    ["Hals"]="Neck",
    ["Haltbarkeit  "]="Durability  ",
    ["Hände"]="Hands",
    ["HÄNDLER"]="MERCHANT",
    ["HÄNDLERWAREN"]="MERCHANT GOODS",
    ["Händlerwert: "]="Vendor value: ",
    ["Händlerwert: nicht verfügbar"]="Vendor value: unavailable",
    ["Handschuh"]="Hands",
    ["HAVOC / INVENTAR"]="HAVOC / INVENTORY",
    ["HAVOC / BANK - ABHEBEN"]="HAVOC / BANK - WITHDRAW",
    ["HAVOC / BANK - EINLAGERN"]="HAVOC / BANK - DEPOSIT",
    ["Havoc-Bankraster an."]="Havoc bank grid enabled.",
    ["Havoc-Bankraster aus."]="Havoc bank grid disabled.",
    ["Havoc-Bankraster nicht verfügbar. Normale Bank bleibt aktiv. "]="Havoc bank grid unavailable. Original bank remains active. ",
    ["Havoc-Inventar öffnen"]="Open Havoc Inventory",
    ["Havoc-Raster"]="Havoc Grid",
    ["HUD verschieben"]="Move HUD",
    ["Im ESO-Inventar öffnen"]="Open in ESO inventory",
    ["Im Kampf ausblenden"]="Hide in combat",
    ["Im Kampf bitte den ESO-Schnellplatz benutzen."]="Use the ESO quickslot during combat.",
    ["Im Kampf zeigen"]="Show in combat",
    ["Inventartaste: ESO-Standard"]="Inventory key: ESO default",
    ["Inventartaste: HavocInventar"]="Inventory key: HavocInventar",
    ["Kaufen"]="Buy",
    ["Kaufen …"]="Buy …",
    ["Kein Item gewählt"]="No item selected",
    ["Keine Gegenstände"]="No items",
    ["Keine Items für diesen Filter"]="No items match this filter",
    ["KONTAKTE"]="CONTACTS",
    ["Kopf"]="Head",
    ["Verkleidung"]="Disguise",
    ["Gift"]="Poison",
    ["Gestohlen"]="Stolen",
    ["Vergleich"]="Compare",
    ["Aktionen"]="Actions",
    ["Stapeln"]="Stack",
    ["Questobjekte"]="Quest items",
    ["Stapeln ist hier nicht verfuegbar."]="Stacking is unavailable here.",
    ["Kronen"]="Crowns",
    ["Kronen-Edelsteine"]="Crown Gems",
    ["Legendär"]="Legendary",
    ["Markieren und beim Verkauf ausblenden"]="Mark and hide when selling",
    ["Markiert und aus Verkaufsliste gefiltert, soweit unterstützt. Keine ESO-Sperre."]="Marked and filtered from sales where supported. Not locked by ESO.",
    ["Markierung entfernen"]="Remove mark",
    ["Material"]="Materials",
    ["Mythisch"]="Mythic",
    ["NACHRICHTEN"]="MAIL",
    ["Nebenhand"]="Off hand",
    ["Normal"]="Normal",
    ["Normale Bank. /havocbankstil öffnet Havoc wieder."]="Original bank. /havocbankstil reopens Havoc.",
    ["Öffnen"]="Open",
    ["Plunder"]="Trash",
    ["Position gespeichert."]="Position saved.",
    ["Preis in der ESO-Bestätigung"]="Price in ESO confirmation",
    ["Qualität"]="Quality",
    ["Qualität ↑"]="Quality ↑",
    ["Qualität ↓"]="Quality ↓",
    ["Qualität: Alle"]="Quality: All",
    ["Rechtsklick: verkaufen · Geschützte Gegenstände ausgeblendet"]="Right-click to sell · Protected items hidden",
    ["REPARATUR"]="REPAIR",
    ["Reparieren"]="Repair",
    ["Reserve 1"]="Backup 1",
    ["Reserve 2"]="Backup 2",
    ["Rüstung"]="Armor",
    ["Rüstung "]="Armor ",
    ["SAMMLUNGEN"]="COLLECTIONS",
    ["Schaden "]="Damage ",
    ["Schulter"]="Shoulders",
    ["Schutz ändern"]="Change protection",
    ["Sonstiges"]="Other",
    ["STUFE"]="LEVEL",
    ["Suchen ..."]="Search ...",
    ["Suchen …"]="Search …",
    ["TAGEBUCH"]="JOURNAL",
    ["Taille"]="Waist",
    ["TASCHE"]="BAG",
    ["Taschenreihenfolge"]="Bag order",
    ["Selbstverteilung"]="Manual layout",
    ["Typ > Qualität"]="Type > Quality",
    ["Überlegen"]="Superior",
    ["Unbekannt"]="Unknown",
    ["Verbrauch"]="Consumables",
    ["Verkaufen"]="Sell",
    ["Verzauberungsladung"]="Enchant charge",
    ["VORSCHAU"]="PREVIEW",
    ["Waffe"]="Weapon",
    ["Waffen"]="Weapons",
    ["WÄHRUNGEN"]="CURRENCIES",
    ["Währungen mit der Maus ziehen. Zum Sperren erneut klicken."]="Drag currencies with the mouse. Click again to lock.",
    ["WIRKUNG"]="EFFECT",
    ["Zeig auf einen Gegenstand. Ein Klick hält die Infos zum Lesen fest."]="Hover an item. Click to pin its details for reading.",
}
local function L(value)
    if language=="en" and type(value)=="string" then return english[value] or value end
    return value
end
local function chooseLanguage(value)
    if value=="de" or value=="en" then return value end
    local game=GetCVar and GetCVar("language.2") or "de"
    return game=="de" and "de" or "en"
end
local function changeLanguage(value)
    if not sv then return end
    if value~="de" and value~="en" and value~="auto" then
        if d then d("HavocInventar: /havoclang de | en | auto") end
        return
    end
    sv.language=value
    if d then d("HavocInventar: "..(chooseLanguage(value)=="en" and "English" or "Deutsch").." — /reloadui") end
    if ReloadUI then ReloadUI("ingame") end
end

local cells, equipped, tabs = {}, {}, {}
local current, pinned, hovered = {}, nil, nil
local filter, query, page, lastAmounts, gains = "Alle", "", 0, {}, {}
local render, detail, updateHud, toggle, rebuild, protectMenu, nativeActions, primaryAction, useSlot, picked, itemUseLabel, useInventoryItem
local cols, rows, step = 12, 18, 37
local MAX_BAG_DISPLAY=215
local bagCapacity=0
local manualGrid={}
local pendingUnequip
local manualMatches=0
local PAGE = cols*rows
local color = {
    bg={.035,.04,.07,.96}, tile={.07,.08,.115,.98},
    line={.26,.24,.31,.9}, gold={.94,.76,.41,1},
    text={.94,.92,.89,1}, dim={.75,.76,.82,1},
    active={.20,.17,.29,1}, empty={.07,.08,.10,.9}
}
local categories = { "Alle", "Waffen", "Rüstung", "Material", "Verbrauch", "Sonstiges", "Geschützt" }
local function say(s) if d then d("|cEFD08AHavocInventar|r: "..s) end end
local function rgba(v) return unpack(v) end
local function place(c,parent,x,y,w,h)
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
    c:SetDimensions(w,h)
    return c
end
local function control(ty,parent,x,y,w,h)
    return place(WM:CreateControl(nil,parent,ty),parent,x,y,w,h)
end
local function box(parent,x,y,w,h,body,edge)
    local c=control(CT_BACKDROP,parent,x,y,w,h)
    c:SetCenterColor(rgba(body or color.tile)); c:SetEdgeColor(rgba(edge or color.line))
    c:SetEdgeTexture("",1,1,1,0)
    return c
end
local function label(parent,x,y,w,h,value,font,tint,align)
    local l=control(CT_LABEL,parent,x,y,w,h)
    l:SetFont(font or "ZoFontGame")
    l:SetColor(rgba(tint or color.text))
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetText(L(value or ""))
    return l
end
local function button(parent,x,y,w,h,title,fn)
    local b=box(parent,x,y,w,h)
    b.text=label(b,2,0,w-4,h,title,"ZoFontGame",color.text,TEXT_ALIGN_CENTER)
    b:SetMouseEnabled(true)
    b:SetHandler("OnMouseEnter",function(self) self:SetEdgeColor(rgba(color.gold)) end)
    b:SetHandler("OnMouseExit",function(self) self:SetEdgeColor(rgba(color.line)) end)
    b:SetMouseEnabled(false)
    b.text:SetMouseEnabled(false)
    local hit=control(CT_BUTTON,b,0,0,w,h)
    hit:SetMouseEnabled(true); hit:SetHandler("OnClicked",fn)
    hit:SetHandler("OnMouseEnter",function() b:SetEdgeColor(rgba(color.gold)) end)
    hit:SetHandler("OnMouseExit",function() b:SetEdgeColor(rgba(color.line)) end)
    b.hit=hit
    return b
end
local function low(s) return (zo_strlower or string.lower)(s or "") end
local function grouped(n)
    if n==nil then return "–" end
    local rev=tostring(math.floor(math.abs(n))):reverse():gsub("(%d%d%d)","%1."):reverse():gsub("^%.","")
    return (n<0 and "-" or "")..rev
end
local function typed(t,...)
    for i=1,select("#",...) do local v=select(i,...); if v~=nil and t==v then return true end end
    return false
end
local function category(t)
    if typed(t,ITEMTYPE_WEAPON) then return "Waffen" end
    if typed(t,ITEMTYPE_ARMOR,ITEMTYPE_JEWELRY) then return "Rüstung" end
    if typed(t,ITEMTYPE_BLACKSMITHING_MATERIAL,ITEMTYPE_BLACKSMITHING_RAW_MATERIAL,ITEMTYPE_CLOTHIER_MATERIAL,ITEMTYPE_CLOTHIER_RAW_MATERIAL,
        ITEMTYPE_WOODWORKING_MATERIAL,ITEMTYPE_WOODWORKING_RAW_MATERIAL,ITEMTYPE_JEWELRYCRAFTING_MATERIAL,ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL,
        ITEMTYPE_INGREDIENT,ITEMTYPE_REAGENT,ITEMTYPE_SOLVENT,ITEMTYPE_ENCHANTING_RUNE_POTENCY,ITEMTYPE_ENCHANTING_RUNE_ASPECT,
        ITEMTYPE_ENCHANTING_RUNE_ESSENCE,ITEMTYPE_STYLE_MATERIAL,ITEMTYPE_ARMOR_TRAIT,ITEMTYPE_WEAPON_TRAIT,ITEMTYPE_JEWELRYCRAFTING_TRAIT,
        ITEMTYPE_BLACKSMITHING_BOOSTER,ITEMTYPE_CLOTHIER_BOOSTER,ITEMTYPE_WOODWORKING_BOOSTER,ITEMTYPE_JEWELRYCRAFTING_BOOSTER) then return "Material" end
    if typed(t,ITEMTYPE_FOOD,ITEMTYPE_DRINK,ITEMTYPE_POTION,ITEMTYPE_POISON,ITEMTYPE_RECIPE,ITEMTYPE_CONTAINER,ITEMTYPE_SIEGE) then return "Verbrauch" end
    return "Sonstiges"
end
local saleFilters={}
local function itemKeys(bag,slot,link)
    local id = GetItemId and GetItemId(bag,slot) or (GetItemLinkItemId and GetItemLinkItemId(link))
    if type(id)~="number" or id<=0 then id=nil else id=tostring(id) end
    return id,link
end
local function havocMarked(bag,slot,link)
    if not sv or not link or link=="" then return false end
    local id,savedLink=itemKeys(bag,slot,link)
    return sv.savedLinks[savedLink] or (id and sv.savedIds[id]) or false
end
local function protection(bag,slot,link)
    if IsItemPlayerLocked and IsItemPlayerLocked(bag,slot) then return "native" end
    if havocMarked(bag,slot,link) then return "marked" end
end
local function equipmentLockable(bag,slot)
    if not (CanItemBePlayerLocked and SetItemIsPlayerLocked and IsItemPlayerLocked) then return false end
    local itemType=GetItemType(bag,slot)
    return typed(itemType,ITEMTYPE_WEAPON,ITEMTYPE_ARMOR,ITEMTYPE_JEWELRY) and CanItemBePlayerLocked(bag,slot)
end
local function forgetMark(bag,slot,link)
    local id,ln=itemKeys(bag,slot,link)
    if id then sv.savedIds[id]=nil end
    sv.savedLinks[ln]=nil
end
local function savedOrNative(item)
    return havocMarked(item.bag,item.slot,item.link) or item.protection=="native"
end
-- Upgrade existing Havoc marks to the server's real lock, without touching
-- consumables. Never remove an existing native lock in this migration.
local function syncMarkedEquipment(bag)
    if not sv or not GetBagSize then return end
    local queue={}
    for slot=0,GetBagSize(bag)-1 do
        local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
        if link and link~="" and havocMarked(bag,slot,link) and equipmentLockable(bag,slot) and not IsItemPlayerLocked(bag,slot) then
            queue[#queue+1]={slot=slot,link=link}
        end
    end
    local i=0
    local function step()
        i=i+1
        local e=queue[i]
        if not e then return end
        local link=GetItemLink(bag,e.slot,LINK_STYLE_DEFAULT)
        if link==e.link and havocMarked(bag,e.slot,link) and equipmentLockable(bag,e.slot) and not IsItemPlayerLocked(bag,e.slot) then
            SetItemIsPlayerLocked(bag,e.slot,true)
        end
        zo_callLater(step,150)
    end
    if #queue>0 then step() end
end
local function refreshSales()
    if LibFilters3 and LibFilters3.RequestUpdate then
        for _,id in ipairs(saleFilters) do pcall(LibFilters3.RequestUpdate,LibFilters3,id) end
    end
end
local function visibleForSale(row,slot)
    local bag
    if type(row)=="number" then bag=row
    elseif type(row)=="table" or type(row)=="userdata" then
        local v=row.data or row
        bag,slot=v.bagId,v.slotIndex
    end
    if bag==nil or slot==nil then return true end
    local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
    return not protection(bag,slot,link)
end
-- Filter the data provider only on the two native gamepad selling lists.
-- Leave buying, repairing, actions, inventory slots and the global data cache alone.
local gamepadSaleProviders={}
local function setupGamepadSales()
    local components=STORE_WINDOW_GAMEPAD and STORE_WINDOW_GAMEPAD.components
    if not components then return end
    for _,mode in ipairs({ZO_MODE_STORE_SELL,ZO_MODE_STORE_SELL_STOLEN}) do
        local component=components[mode]
        local list=component and component.list
        if list and type(list.updateFunc)=="function" and not gamepadSaleProviders[list] then
            local originalProvider=list.updateFunc
            local function filteredProvider(context)
                local data=originalProvider(context)
                if type(data)~="table" then return data end
                local output={}
                for _,entry in ipairs(data) do
                    if type(entry)~="table" or visibleForSale(entry) then output[#output+1]=entry end
                end
                return output
            end
            gamepadSaleProviders[list]=filteredProvider
            list.updateFunc=filteredProvider
        end
    end
end
local function setupSales()
    setupGamepadSales()
    EM:RegisterForEvent(A.."GamepadSaleInit",EVENT_PLAYER_ACTIVATED,setupGamepadSales)
    EM:RegisterForEvent(A.."GamepadSaleStore",EVENT_OPEN_STORE,setupGamepadSales)
    if EVENT_OPEN_FENCE then EM:RegisterForEvent(A.."GamepadSaleFence",EVENT_OPEN_FENCE,setupGamepadSales) end
    if LibFilters3 and LibFilters3.InitializeLibFilters and LibFilters3.RegisterFilter then
        local ready=pcall(LibFilters3.InitializeLibFilters,LibFilters3)
        if ready then
            local kinds={LF_VENDOR_SELL,LF_FENCE_SELL}
            for i=1,2 do
                local id=kinds[i]
                if id then
                    local ok,accepted=pcall(LibFilters3.RegisterFilter,LibFilters3,A.."Sale",id,visibleForSale,true)
                    if ok and accepted then saleFilters[#saleFilters+1]=id end
                end
            end
        end
    end
    if #saleFilters==0 and BACKPACK_STORE_LAYOUT_FRAGMENT and BACKPACK_STORE_LAYOUT_FRAGMENT.layoutData then
        local layout=BACKPACK_STORE_LAYOUT_FRAGMENT.layoutData
        local older=layout.additionalFilter
        layout.additionalFilter=function(row)
            return (not older or older(row)) and visibleForSale(row)
        end
    end
end
local function migrate()
    if sv.importedItemSaver then return end
    local legacy=ItemSaverLite and ItemSaverLite.SV
    if not legacy or (type(legacy.savedItems)~="table" and type(legacy.savedUniqueItems)~="table") then return end
    local count=0
    for id,v in pairs(legacy.savedItems or {}) do
        if v==true and tostring(id):match("^%d+$") then if not sv.savedIds[tostring(id)] then count=count+1 end;sv.savedIds[tostring(id)]=true end
    end
    for l,v in pairs(legacy.savedUniqueItems or {}) do
        if v==true and type(l)=="string" and l:find("|H",1,true) then if not sv.savedLinks[l] then count=count+1 end;sv.savedLinks[l]=true end
    end
    sv.importedItemSaver=true
    if count>0 then say(count..L(" Markierungen aus ItemSaverLite übernommen.")) end
end
local function readSlot(bag,slot)
    if bag==nil or slot==nil then return nil end
    local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
    if not link or link=="" then return nil end
    local icon,count,price,usable,locked,eq,sty,q=GetItemInfo(bag,slot)
    local raw=GetItemLinkName(link)
    if not raw or raw=="" then raw=GetItemName(bag,slot) end
    local name=zo_strformat and zo_strformat("<<C:1>>",raw or "") or raw
    local quality=(GetItemLinkDisplayQuality and GetItemLinkDisplayQuality(link)) or
                  (GetItemLinkQuality and GetItemLinkQuality(link)) or q or 0
    return {bag=bag,slot=slot,link=link,icon=icon or "",count=count or 1,quality=quality,
        name=name or L("Unbekannt"),nameKey=low(name),cat=category(GetItemType(bag,slot)),
        stolen=IsItemStolen and IsItemStolen(bag,slot) or false,
        protection=protection(bag,slot,link)}
end
local function same(a,b) return a and b and a.bag==b.bag and a.slot==b.slot and a.link==b.link end
local function toggleHavocMark(item,wholeType)
    local actual=readSlot(item.bag,item.slot)
    if not same(item,actual) then say(L("Der Gegenstand wurde verschoben. Bitte erneut auswählen."));rebuild();return end
    local b,s=actual.bag,actual.slot
    local id,ln=itemKeys(b,s,actual.link)
    if equipmentLockable(b,s) then
        if IsItemPlayerLocked(b,s) then
            forgetMark(b,s,ln)
            SetItemIsPlayerLocked(b,s,false)
        else
            -- Mark as before as well, so Havoc's own selling safeguard stays active.
            sv.savedLinks[ln]=true
            SetItemIsPlayerLocked(b,s,true)
        end
    elseif havocMarked(b,s,ln) then
        forgetMark(b,s,ln)
    else
        if id and (wholeType or actual.cat=="Material" or actual.count>1) then sv.savedIds[id]=true else sv.savedLinks[ln]=true end
    end
    pinned=actual;rebuild();refreshSales()
end
local function setupHavocContextMenu()
    if not LibCustomMenu or not LibCustomMenu.RegisterContextMenu or not ZO_Inventory_GetBagAndIndex or not ZO_CreateStringId then return end
    ZO_CreateStringId("SI_HAVOC_SAVE_ITEM",L("Havoc: Gegenstand sichern"))
    ZO_CreateStringId("SI_HAVOC_UNSAVE_ITEM",L("Havoc: Sicherung entfernen"))
    ZO_CreateStringId("SI_HAVOC_SAVE_STACKS",L("Havoc: Alle Stapel sichern"))
    LibCustomMenu:RegisterContextMenu(function(inventorySlot,slotActions)
        if not (SCENE_MANAGER and SCENE_MANAGER:IsShowing(SCENE)) or not slotActions or not slotActions.AddCustomSlotAction then return end
        local bag,slot=ZO_Inventory_GetBagAndIndex(inventorySlot)
        if bag~=BAG_BACKPACK and bag~=BAG_WORN then return end
        local item=readSlot(bag,slot);if not item then return end
        local marked=savedOrNative(item)
        local caption=marked and SI_HAVOC_UNSAVE_ITEM or SI_HAVOC_SAVE_ITEM
        slotActions:AddCustomSlotAction(caption,function() toggleHavocMark(item) end,"")
        if not marked and not equipmentLockable(bag,slot) then slotActions:AddCustomSlotAction(SI_HAVOC_SAVE_STACKS,function() toggleHavocMark(item,true) end,"") end
    end,LibCustomMenu.CATEGORY_LATE)
end
local function changeProtection(item,wholeType)
    local actual=readSlot(item.bag,item.slot)
    if not same(item,actual) then say(L("Der Gegenstand wurde verschoben. Bitte erneut auswählen."));rebuild();return end
    local b,s=actual.bag,actual.slot
    local id,ln=itemKeys(b,s,actual.link)
    if actual.protection=="native" then
        if SetItemIsPlayerLocked then forgetMark(b,s,ln);SetItemIsPlayerLocked(b,s,false) end
    elseif actual.protection=="marked" then
        if id then sv.savedIds[id]=nil end
        sv.savedLinks[ln]=nil
    elseif CanItemBePlayerLocked and SetItemIsPlayerLocked and CanItemBePlayerLocked(b,s) then
        SetItemIsPlayerLocked(b,s,true)
    else
        if id and (wholeType or actual.cat=="Material" or actual.count>1) then sv.savedIds[id]=true else sv.savedLinks[ln]=true end
        say(L("Markiert und aus Verkaufsliste gefiltert, soweit unterstützt. Keine ESO-Sperre."))
    end
    rebuild();refreshSales()
end
protectMenu=function(item,anchor)
    if not item then return end
    if not (ClearMenu and AddMenuItem and ShowMenu) then toggleHavocMark(item);return end
    ClearMenu()
    if item.bag==BAG_WORN then
        AddMenuItem(L("Ablegen"),function() primaryAction(item,anchor) end)
    elseif item.bag==BAG_BACKPACK and GetItemEquipType and GetItemEquipType(item.bag,item.slot)~=EQUIP_TYPE_INVALID and (item.cat=="Waffen" or item.cat=="Rüstung" or GetItemEquipType(item.bag,item.slot)==EQUIP_TYPE_COSTUME or GetItemEquipType(item.bag,item.slot)==EQUIP_TYPE_POISON) then
        AddMenuItem(L("Ausrüsten"),function() primaryAction(item,anchor) end)
    end
    local marked=savedOrNative(item)
    AddMenuItem(marked and L("Havoc: Sicherung entfernen") or L("Havoc: Gegenstand sichern"),function() toggleHavocMark(item) end)
    if not marked and not equipmentLockable(item.bag,item.slot) then AddMenuItem(L("Havoc: Alle Stapel sichern"),function() toggleHavocMark(item,true) end) end
    if item.protection=="native" then AddMenuItem(L("ESO-Sperre entfernen"),function() changeProtection(item) end)
    elseif not marked and CanItemBePlayerLocked and CanItemBePlayerLocked(item.bag,item.slot) then
        AddMenuItem(L("Gegenstand mit ESO sperren"),function() changeProtection(item) end)
    end
    if ZO_LinkHandler_InsertLink and SI_ITEM_ACTION_LINK_TO_CHAT then
        AddMenuItem(GetString(SI_ITEM_ACTION_LINK_TO_CHAT),function()
            local fresh=readSlot(item.bag,item.slot)
            if same(item,fresh) then ZO_LinkHandler_InsertLink(fresh.link) end
        end)
    end
    local useLabel=itemUseLabel(item)
    if useLabel then AddMenuItem(useLabel,function() useInventoryItem(item) end) end
    if not item.protection then AddMenuItem(L("Im ESO-Inventar öffnen"),function() nativeActions(item,anchor) end) end
    ShowMenu(anchor)
end
useSlot=function(item,anchor)
    if not item or not ZO_Inventory_BindSlot or not anchor then return false end
    local kind=item.bag==BAG_WORN and SLOT_TYPE_EQUIPMENT or SLOT_TYPE_ITEM
    if not kind then return false end
    ZO_Inventory_BindSlot(anchor,kind,item.slot,item.bag)
    anchor.stackCount=item.count or 0
    return true
end
local function requestEquipAction(name,...)
    -- Only ESO's documented add-on interface; never call a private entry point.
    if IsPrivateFunction and IsPrivateFunction(name) then return false end
    if IsProtectedFunction and IsProtectedFunction(name) then
        if not CallSecureProtected then return false end
        local ok,allowed,result=pcall(CallSecureProtected,name,...)
        return ok and allowed==true and result~=false
    end
    if not IsProtectedFunction then return false end
    local action=_G[name]
    if type(action)~="function" then return false end
    local ok,result=pcall(action,...)
    return ok and result~=false
end
itemUseLabel=function(item)
    if not item or item.bag~=BAG_BACKPACK then return end
    if not IsItemUsable or not CanInteractWithItem or not GetItemUseType then return end
    local usable,quickslotOnly=IsItemUsable(item.bag,item.slot)
    if not usable or quickslotOnly or not CanInteractWithItem(item.bag,item.slot) then return end
    local kind=GetItemUseType(item.bag,item.slot)
    if kind==nil or kind==ITEM_USE_TYPE_COMBINATION
        or kind==ITEM_USE_TYPE_ITEM_DYE_STAMP or kind==ITEM_USE_TYPE_COSTUME_DYE_STAMP
        or kind==ITEM_USE_TYPE_KEEP_RECALL_STONE or kind==ITEM_USE_TYPE_SKILL_RESPEC
        or kind==ITEM_USE_TYPE_MORPH_RESPEC or kind==ITEM_USE_TYPE_ATTRIBUTE_RESPEC then return end
    local t=GetItemType(item.bag,item.slot)
    if typed(t,ITEMTYPE_CONTAINER,ITEMTYPE_CONTAINER_CURRENCY,ITEMTYPE_CONTAINER_EVENT) then return L("Öffnen") end
    return L("Benutzen")
end
useInventoryItem=function(item)
    if not item or not SCENE_MANAGER:IsShowing(SCENE) then return false end
    local actual=readSlot(item.bag,item.slot)
    if not same(item,actual) or not itemUseLabel(actual) then return false end
    if IsUnitInCombat and IsUnitInCombat("player") then
        say(L("Im Kampf bitte den ESO-Schnellplatz benutzen."))
        return false
    end
    if GetItemCooldownInfo then
        local remaining=GetItemCooldownInfo(actual.bag,actual.slot)
        if type(remaining)=="number" and remaining>0 then
            say(L("Der Gegenstand ist noch in Abklingzeit."))
            return false
        end
    end
    local ok=requestEquipAction("UseItem",actual.bag,actual.slot)
    if not ok then say(L("ESO erlaubt diese Aktion hier nicht. Nutze das normale ESO-Inventar.")) end
    return ok
end
local function blockedEquipmentSlot(slot)
    if slot==nil then return false end
    local entry=readSlot(BAG_WORN,slot)
    if entry and entry.protection then return true end
    local pair
    if slot==EQUIP_SLOT_MAIN_HAND then pair=EQUIP_SLOT_OFF_HAND
    elseif slot==EQUIP_SLOT_OFF_HAND then pair=EQUIP_SLOT_MAIN_HAND
    elseif slot==EQUIP_SLOT_BACKUP_MAIN then pair=EQUIP_SLOT_BACKUP_OFF
    elseif slot==EQUIP_SLOT_BACKUP_OFF then pair=EQUIP_SLOT_BACKUP_MAIN end
    if pair~=nil then local other=readSlot(BAG_WORN,pair);return other and other.protection~=nil end
    return false
end
primaryAction=function(item,_,targetSlot)
    if not item then return end
    local info=readSlot(item.bag,item.slot)
    if not same(item,info) then return end
    local t=GetItemEquipType and GetItemEquipType(info.bag,info.slot)
    if not t or t==EQUIP_TYPE_INVALID or (info.cat~="Waffen" and info.cat~="Rüstung" and t~=EQUIP_TYPE_COSTUME and t~=EQUIP_TYPE_POISON) then
        if targetSlot==nil then useInventoryItem(item) end
        return
    end
    if targetSlot~=nil then
        if ((targetSlot==EQUIP_SLOT_COSTUME)~=(t==EQUIP_TYPE_COSTUME)) then return end
        if ((targetSlot==EQUIP_SLOT_POISON or targetSlot==EQUIP_SLOT_BACKUP_POISON)~=(t==EQUIP_TYPE_POISON)) then return end
    end
    local function perform()
        local fresh=readSlot(info.bag,info.slot)
        if not same(info,fresh) then return end
        if IsUnitInCombat and IsUnitInCombat("player") then
            say(L("Ausrüstung kann im Kampf hier nicht gewechselt werden."));return
        end
        local ok
        if info.bag==BAG_WORN then
            ok=requestEquipAction("RequestUnequipItem",info.bag,info.slot)
        else
            if IsEquipable and not IsEquipable(info.bag,info.slot) then
                say(L("ESO erlaubt nicht, diesen Gegenstand anzulegen."));return
            end
            if targetSlot~=nil then
                ok=requestEquipAction("RequestEquipItem",info.bag,info.slot,BAG_WORN,targetSlot)
            else
                ok=requestEquipAction("RequestEquipItem",info.bag,info.slot,BAG_WORN)
            end
        end
        if not ok then say(L("ESO hat die Aktion nicht erlaubt. Nutze dafür das ESO-Standardinventar.")) end
    end
    if info.bag==BAG_WORN then perform();return end
    if GetItemActorCategory and GAMEPLAY_ACTOR_CATEGORY_PLAYER and GetItemActorCategory(info.bag,info.slot)~=GAMEPLAY_ACTOR_CATEGORY_PLAYER then
        say(L("Gefährtenausrüstung bitte im ESO-Standardmenü wechseln."));return
    end
    if not ZO_InventorySlot_WillItemBecomeBoundOnEquip then
        say(L("Anlegen bitte im ESO-Standardinventar, damit die Bindung geprüft wird."));return
    end
    if ZO_InventorySlot_WillItemBecomeBoundOnEquip(info.bag,info.slot) then
        if ZO_Dialogs_ShowPlatformDialog then
            ZO_Dialogs_ShowPlatformDialog("CONFIRM_EQUIP_ITEM",{onAcceptCallback=perform},{mainTextParams={info.name}})
        else say(L("Anlegen bitte im ESO-Standardinventar, damit die Bindung bestätigt werden kann.")) end
    else perform() end
end
nativeActions=function(item,anchor)
    if not item then return end
    local actual=readSlot(item.bag,item.slot)
    if not same(item,actual) or actual.protection then return end
    if ClearMenu then ClearMenu() end
    -- Reuse the live native slot context menu: the game checks which actions are legal.
    if ZO_InventorySlot_ShowContextMenu then
        for _,cell in ipairs(cells) do
            if same(actual,cell.item) and cell.nativeHit and not cell.nativeHit:IsHidden() then
                ZO_InventorySlot_ShowContextMenu(cell.nativeHit); return
            end
        end
        for _,entry in ipairs(equipped) do
            local cell=entry.cell
            if same(actual,cell.item) and cell.nativeHit and not cell.nativeHit:IsHidden() then
                ZO_InventorySlot_ShowContextMenu(cell.nativeHit); return
            end
        end
    end
    SCENE_MANAGER:Show("inventory")
end
local function currencyFromClient(kind)
    if kind==nil or not IsCurrencyValid(kind) then return end
    local loc=GetCurrencyPlayerStoredLocation(kind)
    return GetCurrencyAmount(kind,loc)
end
local function readWallet()
    local data,seen={},{}
    local function add(kind,fallback)
        if kind==nil or seen[kind] then return end
        local name=GetCurrencyName and GetCurrencyName(kind,false,false) or fallback
        if not name or name=="" then name=fallback end
        local n=currencyFromClient(kind)
        if not name or name=="" or n==nil then return end
        if zo_strformat then name=zo_strformat("<<C:1>>",name) end
        seen[kind]=true;data[#data+1]={kind=kind,name=name,n=n}
    end
    add(CURT_MONEY,"Gold");add(CURT_ALLIANCE_POINTS,L("Allianzpunkte"))
    add(CURT_CROWNS,L("Kronen"));add(CURT_CROWN_GEMS,L("Kronen-Edelsteine"))
    for kind=CURT_ITERATION_BEGIN,CURT_ITERATION_END do add(kind) end
    return data
end
local function drawWallet(rescan)
    if not win or not win.wallet then return end
    local w=win.wallet
    if rescan or not w.data then w.data=readWallet() end
    local count=#w.data
    local pageCount=math.max(1,math.ceil(count/#w.rows))
    w.page=math.max(1,math.min(w.page,pageCount))
    for i,r in ipairs(w.rows) do
        local item=w.data[(w.page-1)*#w.rows+i]
        local value=item and currencyFromClient(item.kind)
        r.name:SetText(item and item.name or "")
        r.value:SetText(item and grouped(value) or "")
        if item then
            local icon=ZO_Currency_GetPlatformCurrencyIcon(item.kind)
            r.icon:SetHidden(not icon or icon=="")
            if icon and icon~="" then r.icon:SetTexture(icon) end
        else r.icon:SetHidden(true) end
    end
    w.count:SetText(pageCount>1 and (w.page.." / "..pageCount) or "")
    w.prev:SetHidden(pageCount<=1);w.next:SetHidden(pageCount<=1)
end
local function amount(kind)
    if GetCurrencyAmount and kind and CURRENCY_LOCATION_CHARACTER then
        local v=GetCurrencyAmount(kind,CURRENCY_LOCATION_CHARACTER)
        if type(v)=="number" then return v end
    end
    if kind==CURT_MONEY and GetCurrentMoney then return GetCurrentMoney() end
    if kind==CURT_ALLIANCE_POINTS and GetAlliancePoints then return GetAlliancePoints() end
end
local function moneyTick(withDelta, skipWallet)
    for i,r in ipairs(hudRows) do
        local n=amount(r.kind)
        local old=lastAmounts[i]
        if withDelta and n and old and n>old then
            gains[i]={ n=n-old, untilTime=GetFrameTimeMilliseconds()+2200 }
        end
        lastAmounts[i]=n
        r.val:SetText(grouped(n))
        local g=gains[i]
        r.delta:SetText(g and g.untilTime>GetFrameTimeMilliseconds() and ("+"..grouped(g.n)) or "")
    end
    if not skipWallet and win and win.wallet and SCENE_MANAGER:IsShowing(SCENE) then drawWallet(not withDelta) end
end
local function drawQuality(item)
    if item and GetItemQualityColor and item.quality then
        local c,g,b=GetItemQualityColor(item.quality)
        if type(c)=="number" and type(g)=="number" and type(b)=="number" then return c,g,b end
        if (type(c)=="table" or type(c)=="userdata") and c.UnpackRGB then return c:UnpackRGB() end
    end
    return .78,.73,.60
end
local function clearDrag()
    picked=nil
    if win and win.dragIcon then win.dragIcon:SetHidden(true) end
end
local function moveDragIcon()
    if not picked or not win or not win.dragIcon or not GetUIMousePosition then return end
    local x,y=GetUIMousePosition()
    if not x or not y then return end
    win.dragIcon:ClearAnchors()
    win.dragIcon:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x+12,y+13)
end
local function manualKey(item)
    if GetItemUniqueId and Id64ToString then
        local uid=Id64ToString(GetItemUniqueId(item.bag,item.slot))
        if uid and uid~="0" then return uid end
    end
    return tostring(item.slot)..":"..item.link
end
local function manualPositions()
    sv.manualLayouts=type(sv.manualLayouts)=="table" and sv.manualLayouts or {}
    local character=tostring(GetCurrentCharacterId())
    local world=GetWorldName and GetWorldName() or ""
    local key=world..":"..character
    sv.manualLayouts[key]=type(sv.manualLayouts[key])=="table" and sv.manualLayouts[key] or {}
    return sv.manualLayouts[key]
end
local function completeDrag(_,mouse)
    if not picked then return end
    if mouse~=MOUSE_BUTTON_INDEX_LEFT and mouse~=MOUSE_BUTTON_INDEX_RIGHT then return end
    local item=picked
    clearDrag()
    if mouse~=MOUSE_BUTTON_INDEX_LEFT or not MouseIsOver or not SCENE_MANAGER:IsShowing(SCENE) then return end
    local currentItem=readSlot(item.bag,item.slot)
    if not same(item,currentItem) then return end
    local droppedPosition,droppedItem
    for i,cell in ipairs(cells) do
        if (not win.craftBag or not win.craftBag.showing or not win.craftBag.showing()) and (not win.questBag or not win.questBag.showing()) and cell.hit and MouseIsOver(cell.hit) then droppedPosition=page*cols+i;droppedItem=cell.item;break end
    end
    if droppedPosition and droppedPosition>math.max(0,GetBagSize(BAG_BACKPACK)) then return end
    if droppedPosition and currentItem.bag==BAG_WORN then
        if sv.sort==5 and filter=="Alle" and query=="" then
            local before={}
            for slot=0,(GetBagSize(BAG_BACKPACK))-1 do
                local entry=readSlot(BAG_BACKPACK,slot)
                if entry then before[manualKey(entry)]=true end
            end
            pendingUnequip={key=manualKey(currentItem),link=currentItem.link,slot=currentItem.slot,position=droppedPosition,before=before,expires=GetFrameTimeMilliseconds()+5000}
        end
        primaryAction(currentItem)
        return
    end
    -- A real stack merge uses the same item-instance identity as ESO's own inventory.
    if droppedPosition and currentItem.bag==BAG_BACKPACK and droppedItem and droppedItem.bag==BAG_BACKPACK and droppedItem.slot~=currentItem.slot and GetSlotStackSize then
        local fresh=readSlot(BAG_BACKPACK,droppedItem.slot)
        if same(droppedItem,fresh) then
            local sourceCount,sourceMax=GetSlotStackSize(BAG_BACKPACK,currentItem.slot)
            local destCount,maxStack=GetSlotStackSize(BAG_BACKPACK,fresh.slot)
            local sourceId=GetItemInstanceId and GetItemInstanceId(BAG_BACKPACK,currentItem.slot)
            local destId=GetItemInstanceId and GetItemInstanceId(BAG_BACKPACK,fresh.slot)
            local identical=(sourceId~=nil and sourceId~=0 and sourceId==destId) or currentItem.link==fresh.link
            if identical and type(sourceMax)=="number" and sourceMax>1 and type(maxStack)=="number" and maxStack>1
                and currentItem.stolen==fresh.stolen
                and (not IsItemBound or IsItemBound(BAG_BACKPACK,currentItem.slot)==IsItemBound(BAG_BACKPACK,fresh.slot)) then
                if currentItem.protection or fresh.protection then say(L("Gegenstand ist geschuetzt."));return end
                local amount=math.min(sourceCount,math.max(0,maxStack-destCount))
                if amount>0 and (not IsUnitInCombat or not IsUnitInCombat("player")) then
                    if not requestEquipAction("RequestMoveItem",BAG_BACKPACK,currentItem.slot,BAG_BACKPACK,fresh.slot,amount) then say(L("Stapeln ist hier nicht verfuegbar.")) end
                end
                return
            end
        end
    end
    if droppedPosition and currentItem.bag==BAG_BACKPACK and sv.sort==5 and filter=="Alle" and query=="" then
        if droppedPosition>bagCapacity then return end
        local positions=manualPositions()
        local key=manualKey(currentItem)
        local oldPosition=positions[key]
        local target=manualGrid[droppedPosition]

        if oldPosition and droppedPosition~=oldPosition then
            if target and manualKey(target)~=key then positions[manualKey(target)]=oldPosition end
            positions[key]=droppedPosition
            rebuild()
        end
        return
    end
    if currentItem.bag==BAG_WORN then
        local source=currentItem.slot
        local target
        for _,entry in ipairs(equipped) do
            if entry.cell.hit and MouseIsOver(entry.cell.hit) then target=entry.slot;break end
        end
        local mainPair=(source==EQUIP_SLOT_MAIN_HAND and target==EQUIP_SLOT_OFF_HAND) or
            (source==EQUIP_SLOT_OFF_HAND and target==EQUIP_SLOT_MAIN_HAND)
        local backupPair=(source==EQUIP_SLOT_BACKUP_MAIN and target==EQUIP_SLOT_BACKUP_OFF) or
            (source==EQUIP_SLOT_BACKUP_OFF and target==EQUIP_SLOT_BACKUP_MAIN)
        if (mainPair or backupPair) and GetItemEquipType and
            GetItemEquipType(BAG_WORN,source)==EQUIP_TYPE_ONE_HAND and
            (not IsUnitInCombat or not IsUnitInCombat("player")) then
            local dest=readSlot(BAG_WORN,target)
            if dest and GetItemEquipType(BAG_WORN,target)==EQUIP_TYPE_ONE_HAND then
                -- One native move request; the game swaps the equipped weapons atomically.
                requestEquipAction("RequestMoveItem",BAG_WORN,source,BAG_WORN,target,1)
            end
        end
        return
    end
    if currentItem.bag~=BAG_BACKPACK then return end
    for _,v in ipairs(equipped) do
        if v.slot~=nil and MouseIsOver(v.cell.hit) then
            primaryAction(currentItem,nil,v.slot)
            return
        end
    end
end
local function inventoryItemIsNew(item)
    if not item or item.bag~=BAG_BACKPACK or not SHARED_INVENTORY or not SHARED_INVENTORY.IsItemNew then return false end
    return SHARED_INVENTORY:IsItemNew(item.bag,item.slot) and true or false
end

local function clearInventoryNewStatus(cell)
    local item=cell.item
    if not inventoryItemIsNew(item) or not SHARED_INVENTORY.ClearNewStatus then return end
    if GetItemLink(item.bag,item.slot,LINK_STYLE_DEFAULT)~=item.link then return end
    SHARED_INVENTORY:ClearNewStatus(item.bag,item.slot)
    if cell.newBadge then cell.newBadge:SetHidden(not inventoryItemIsNew(item)) end
    if MAIN_MENU_KEYBOARD and MAIN_MENU_KEYBOARD.RefreshCategoryBar then MAIN_MENU_KEYBOARD:RefreshCategoryBar() end
end

local nativeItemSlotCount=0
local function makeCell(parent,x,y,w,h,fn)
    local b=box(parent,x,y,w,h)
    b.icon=control(CT_TEXTURE,b,1.5,1.5,w-3,h-3)
    b.stack=label(b,2,h-17,w-7,16,"","ZoFontGameSmall",color.text,TEXT_ALIGN_RIGHT)
    local lockSize=math.min(28,math.min(w,h)*.60); b.lock=control(CT_TEXTURE,b,(w-lockSize)/2,(h-lockSize)/2,lockSize,lockSize); b.lock:SetDrawLayer(DL_OVERLAY)
    b.lock:SetTexture(ZO_KEYBOARD_LOCKED_ICON or "EsoUI/Art/Inventory/inventory_locked_icon.dds")
    b.lock:SetHidden(true)
    local badgeSize=math.min(27,w*.70)
    b.newBadge=box(b,w-badgeSize,0,badgeSize,badgeSize,{.025,.025,.025,.92},{.8,.63,.24,.85})
    b.newBadge:SetDrawLayer(DL_OVERLAY)
    b.newBadge:SetMouseEnabled(false)
    b.newBadge:SetHidden(true)
    b.stolenIcon=control(CT_TEXTURE,b,1,1,badgeSize-2,badgeSize-2)
    b.stolenIcon:SetTexture("EsoUI/Art/Inventory/inventory_stolenItem_icon.dds")
    b.stolenIcon:SetDrawLayer(DL_OVERLAY)
    b.stolenIcon:SetMouseEnabled(false)
    b.stolenIcon:SetHidden(true)
    b.newIcon=control(CT_TEXTURE,b.newBadge,1,1,badgeSize-2,badgeSize-2)
    b.newIcon:SetTexture("EsoUI/Art/Inventory/newItem_icon.dds")
    b.newIcon:SetDrawLayer(DL_OVERLAY)
    b.newIcon:SetMouseEnabled(false)
    b.newIcon:SetHidden(false)
    b:SetMouseEnabled(false)
    b.icon:SetMouseEnabled(false);b.stack:SetMouseEnabled(false);b.lock:SetMouseEnabled(false)
    local function onEnter()
        hovered=b.item
        if hovered then clearInventoryNewStatus(b) end
        if hovered then b:SetEdgeColor(rgba(color.gold)) end
        if not pinned then detail(hovered) end
    end
    local function onExit()
        hovered=nil
        if b.item then local r,g,bb=drawQuality(b.item);b:SetEdgeColor(r,g,bb,.95)
        else b:SetEdgeColor(rgba(color.line)) end
        if not pinned then detail(nil) end
    end
    local function onDrag(_,key)
        if key and key~=MOUSE_BUTTON_INDEX_LEFT or not EVENT_GLOBAL_MOUSE_UP or not MouseIsOver or not GetUIMousePosition then return end
        local item=b.item
        if not item then return end
        local equipType=GetItemEquipType and GetItemEquipType(item.bag,item.slot)
        local gear=item.cat=="Waffen" or item.cat=="Rüstung" or equipType==EQUIP_TYPE_COSTUME or equipType==EQUIP_TYPE_POISON
        local manual=item.bag==BAG_BACKPACK and sv.sort==5 and filter=="Alle" and query==""
        local stackable=false
        if item.bag==BAG_BACKPACK and GetSlotStackSize then
            local _,maxStack=GetSlotStackSize(item.bag,item.slot)
            stackable=type(maxStack)=="number" and maxStack>1
        end
        if not manual and not stackable and not (gear and (item.bag==BAG_WORN or item.bag==BAG_BACKPACK)) then return end
        if GetCursorContentType and GetCursorContentType()~=MOUSE_CONTENT_EMPTY then return end
        picked=item
        if win.dragIcon then
            win.dragIcon:SetTexture(item.icon)
            moveDragIcon()
            win.dragIcon:SetHidden(false)
        end
    end
    local function leftSelect(key)
        if picked or (key and key~=MOUSE_BUTTON_INDEX_LEFT) or not b.item then return end
        if GetCursorContentType and GetCursorContentType()~=MOUSE_CONTENT_EMPTY then return end
        if same(pinned,b.item) then pinned=nil else pinned=b.item end
        detail(pinned or b.item)
    end
    -- Native ZO_InventorySlot has the original, game-owned OnClicked handler.
    -- Do not wrap that handler or implement destructive actions ourselves.
    if ZO_Inventory_BindSlot and ZO_Inventory_SetupSlot then
        nativeItemSlotCount=nativeItemSlotCount+1
        local ok,slot=pcall(function()
            return WM:CreateControlFromVirtual(A.."NativeItem"..nativeItemSlotCount,b,"ZO_InventorySlot")
        end)
        if ok and slot then
            place(slot,b,0,0,w,h)
            slot.tooltipAnchor=b
            slot:SetMouseEnabled(false);slot:SetHidden(true)
            slot:SetHandler("OnMouseEnter",onEnter)
            slot:SetHandler("OnMouseExit",onExit)
            slot:SetHandler("OnDragStart",onDrag)
            -- Pin details on left release, while OnClicked and the native double-click
            -- and context menu remain inherited from ESO.
            slot:SetHandler("OnMouseUp",function(_,key,up)
                if up~=false and key==MOUSE_BUTTON_INDEX_LEFT then leftSelect(key) end
            end)
            if fn then slot:SetHandler("OnMouseWheel",function(_,delta) fn(delta) end) end
            b.nativeHit=slot
        end
    end
    -- Original protection overlay: marked/locked items never expose destructive
    -- native right-click actions until the user deliberately removes protection.
    local hit=control(CT_BUTTON,b,0,0,w,h)
    hit:SetMouseEnabled(true)
    b.customHit=hit;b.hit=hit
    hit:SetHandler("OnMouseEnter",onEnter)
    hit:SetHandler("OnMouseExit",onExit)
    hit:SetHandler("OnDragStart",onDrag)
    hit:SetHandler("OnClicked",function(_,key) leftSelect(key) end)
    hit:SetHandler("OnMouseUp",function(_,key,up)
        if picked or up==false or key~=MOUSE_BUTTON_INDEX_RIGHT or not b.item then return end
        if GetCursorContentType and GetCursorContentType()~=MOUSE_CONTENT_EMPTY then return end
        pinned=b.item;detail(b.item);protectMenu(b.item,hit)
    end)
    if fn then hit:SetHandler("OnMouseWheel",function(_,delta) fn(delta) end) end
    return b
end
local function activateNativeCell(cell,item)
    local slot=cell.nativeHit
    if not slot then return end
    local ready=false
    if item and not item.protection and type(item.bag)=="number" and type(item.slot)=="number" then
        local key=table.concat({item.bag,item.slot,item.link or "",item.count or 0},"|")
        if cell.nativeKey==key then ready=true
        else
            local ok,result=pcall(function()
                if not useSlot(item,slot) then return false end
                local icon,count,_,usable,locked=GetItemInfo(item.bag,item.slot)
                if type(count)~="number" or count<1 or locked then return false end
                ZO_Inventory_SetupSlot(slot,count,icon or item.icon,usable,locked)
                return true
            end)
            ready=ok and result==true
            if ready then
                cell.nativeKey=key
                -- Retain the Havoc tile's icon, quantity, and condition display.
                for _,name in ipairs({"Icon","StackCount","Cooldown"}) do
                    local child=slot:GetNamedChild(name)
                    if child then child:SetHidden(true) end
                end
            end
        end
    end
    if not ready then cell.nativeKey=nil end
    slot:SetHidden(not ready);slot:SetMouseEnabled(ready)
    cell.customHit:SetHidden(ready);cell.customHit:SetMouseEnabled(not ready)
    cell.hit=ready and slot or cell.customHit
end

local function itemPercent(item)
    if not item then return end
    local link=item.link
    if DoesItemLinkHaveArmorDecay and DoesItemLinkHaveArmorDecay(link) then
        local condition=GetItemCondition and GetItemCondition(item.bag,item.slot) or (GetItemLinkCondition and GetItemLinkCondition(link))
        if type(condition)=="number" then return math.max(0,math.min(100,math.floor(condition+.5))),false end
    end
    if item.cat=="Waffen" and GetItemLinkMaxEnchantCharges and GetItemLinkNumEnchantCharges then
        local max=GetItemLinkMaxEnchantCharges(link)
        local charge=GetItemLinkNumEnchantCharges(link)
        if type(max)=="number" and max>0 and type(charge)=="number" then
            return math.max(0,math.min(100,math.floor(100*charge/max+.5))),true
        end
    end
end
local function updateCellPercent(cell,item)
    local percent,isCharge=itemPercent(item)
    local value=percent~=nil and (percent.." %") or nil
    if cell.slotLabel then
        if cell.chargeOnly then
            cell.slotLabel:SetText(value or "")
        else
            local suffix=value and (isCharge and (L("  Lad. ")..value) or ("  "..value)) or ""
            cell.slotLabel:SetText(L(cell.slotName)..suffix)
        end
    end
    local stackText=item and item.count>1 and tostring(item.count) or ""
    if not cell.slotLabel and stackText=="" and value then stackText=(isCharge and "✦ " or "")..percent.."%" end
    cell.stack:SetText(stackText)
end
local function populate(cell,item)
    cell.item=item
    activateNativeCell(cell,item)
    cell.icon:SetHidden(not item)
    if cell.emptyEquipIcon then cell.emptyEquipIcon:SetHidden(item~=nil) end
    cell.lock:SetHidden(not (item and item.protection))
    cell.newBadge:SetHidden(not inventoryItemIsNew(item))
    if cell.stolenIcon then cell.stolenIcon:SetHidden(not (item and item.stolen)) end
    if item and item.protection then

        cell.lock:SetColor(item.protection=="native" and .48 or .18,1,item.protection=="native" and .65 or .32,1)
    end
    updateCellPercent(cell,item)
    if item then
        cell.icon:SetTexture(item.icon)
        local r,g,b=drawQuality(item); cell:SetEdgeColor(r,g,b,.92)
        cell:SetCenterColor(rgba(color.tile))
    else
        cell:SetEdgeColor(rgba(color.line)); cell:SetCenterColor(rgba(color.empty))
    end
end
local function detailNumber(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...)
    if ok and type(value)=="number" then return value end
end
local function detailText(v)
    return type(v)=="string" and v~="" and v or nil
end
local function itemDescription(item)
    local link=item.link
    local t={}
    local function add(title,text)
        if detailText(text) then t[#t+1]={title=title,text=text} end
    end
    if GetItemLinkEnchantInfo then
        local _,name,body=GetItemLinkEnchantInfo(link)
        if detailText(body) or detailText(name) then
            add(L("✦  VERZAUBERUNG")..(detailText(name) and ("  ·  "..name) or ""),detailText(body) or L("Aktiv"))
        end
    end
    if GetItemLinkTraitInfo then
        local kind,body=GetItemLinkTraitInfo(link)
        if kind and kind~=0 and kind~=ITEM_TRAIT_TYPE_NONE then
            local name=GetString and GetString("SI_ITEMTRAITTYPE",kind) or ""
            add(L("◇  EIGENSCHAFT")..(detailText(name) and ("  ·  "..name) or ""),detailText(body) or L("Aktiv"))
        end
    end
    local effects={}
    local effectTitle=L("WIRKUNG")
    local cooldown=0
    local hasAbility=false
    if GetItemLinkOnUseAbilityInfo then
        local has,title,body,cd=GetItemLinkOnUseAbilityInfo(link)
        hasAbility=has and true or false
        if hasAbility and detailText(body) then
            effectTitle=detailText(title) or effectTitle
            effects[#effects+1]=body
            cooldown=tonumber(cd) or 0
        end
    end
    if not hasAbility and GetItemLinkTraitOnUseAbilityInfo and GetMaxTraits then
        for i=1,GetMaxTraits() do
            local has,body,cd=GetItemLinkTraitOnUseAbilityInfo(link,i)
            if has and detailText(body) then
                effects[#effects+1]=body
                cooldown=math.max(cooldown,tonumber(cd) or 0)
            end
        end
    end
    if #effects>0 then
        if cooldown>0 and ZO_FormatTimeMilliseconds and zo_strformat and SI_ITEM_FORMAT_STR_ON_USE_COOLDOWN then
            local cd=ZO_FormatTimeMilliseconds(cooldown,TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL_HIDE_ZEROES,TIME_FORMAT_PRECISION_SECONDS)
            effects[#effects]=zo_strformat(SI_ITEM_FORMAT_STR_ON_USE_COOLDOWN,effects[#effects],cd)
        end
        t[#t+1]={title=effectTitle,lines=effects}
    end
    if GetItemLinkSetInfo and GetItemLinkSetBonusInfo then
        local has,name,count,n,max,setId,perfectedCount=GetItemLinkSetInfo(link)
        if has and count then
            local lines={}
            local total=(n or 0)+(perfectedCount or 0)
            if type(max)=="number" and max>0 then total=math.min(total,max) end
            local allowed=true
            if setId and GetItemSetSuppressionInfo and ITEM_SET_SUPPRESSION_TYPE_NONE then
                local suppression,reference=GetItemSetSuppressionInfo(setId)
                if suppression~=ITEM_SET_SUPPRESSION_TYPE_NONE and setId~=reference then allowed=false end
            end
            if setId and GetItemSetClassRestrictions then
                local restricted,passes=GetItemSetClassRestrictions(setId)
                if restricted and not passes then allowed=false end
            end
            for i=1,count do
                local need,body,isPerfected=GetItemLinkSetBonusInfo(link,item.bag==BAG_WORN,i)
                if detailText(body) then
                    local equipped=isPerfected and (perfectedCount or 0) or total
                    local active=allowed and type(need)=="number" and equipped>=need
                    local dot=active and "|c62E879●|r " or "|c888888●|r "
                    lines[#lines+1]=dot..tostring(need)..L(" Teile: ")..body
                end
            end
            if #lines>0 then
                local equippedCount=type(n)=="number" and type(max)=="number" and max>0 and ("  ·  "..total.."/"..max) or ""
                t[#t+1]={title="SET  ·  "..(name or "")..equippedCount,lines=lines}
            end
        end
    end
    if GetItemLinkFlavorText then add(L("BESCHREIBUNG"),GetItemLinkFlavorText(link)) end
    if GetItemLinkRequiredLevel==nil and GetItemLevel then
        local level=detailNumber(GetItemLevel,item.bag,item.slot)
        if level and level>0 then add(L("STUFE"),grouped(level)) end
    end
    return t
end
local weaponDetailNames={
    [WEAPONTYPE_AXE]={"Einhandaxt","One-handed Axe"},
    [WEAPONTYPE_HAMMER]={"Einhandstreitkolben","One-handed Mace"},
    [WEAPONTYPE_SWORD]={"Einhandschwert","One-handed Sword"},
    [WEAPONTYPE_DAGGER]={"Dolch","Dagger"},
    [WEAPONTYPE_TWO_HANDED_AXE]={"Zweihandaxt","Two-handed Axe"},
    [WEAPONTYPE_TWO_HANDED_HAMMER]={"Zweihandstreitkolben","Two-handed Maul"},
    [WEAPONTYPE_TWO_HANDED_SWORD]={"Zweihandschwert","Two-handed Sword"},
    [WEAPONTYPE_BOW]={"Bogen","Bow"},
    [WEAPONTYPE_FIRE_STAFF]={"Flammenstab","Inferno Staff"},
    [WEAPONTYPE_FROST_STAFF]={"Froststab","Ice Staff"},
    [WEAPONTYPE_LIGHTNING_STAFF]={"Blitzstab","Lightning Staff"},
    [WEAPONTYPE_HEALING_STAFF]={"Heilungsstab","Restoration Staff"},
    [WEAPONTYPE_SHIELD]={"Schild","Shield"},
}
local function drawFullDetails(item,customView)
    local view=customView or win.description
    if not view then return end
    for _,nodes in pairs(view.nodes) do for _,row in ipairs(nodes) do row:SetHidden(true) end end
    local changed=(not same(view.item,item)) or (item and view.item and view.item.protection~=item.protection)
    view.item=item
    local y,used=0,{}
    local function row(ty,x,h,w)
        used[ty]=(used[ty] or 0)+1
        local nodes=view.nodes[ty] or {}
        view.nodes[ty]=nodes
        local i=used[ty]
        local c=nodes[i]
        if not c then c=control(ty,view.child,x,y,w,h);nodes[i]=c end
        place(c,view.child,x,y,w,h)
        c:SetMouseEnabled(false);c:SetHidden(false)
        return c
    end
    local function text(text,font,tint,center)
        local c=row(CT_LABEL,8,4096,view.width-16)
        c:SetFont(font);c:SetColor(rgba(tint));c:SetHorizontalAlignment(center and TEXT_ALIGN_CENTER or TEXT_ALIGN_LEFT)
        if TEXT_ALIGN_TOP then c:SetVerticalAlignment(TEXT_ALIGN_TOP) end
        c:SetText(text)
        local measured=c.GetTextHeight and c:GetTextHeight()
        local h=(measured and measured>0) and math.max(22,math.ceil(measured)+5) or (22+19*select(2,text:gsub("\n","")))
        c:SetDimensions(view.width-16,h)
        y=y+h
    end
    local function line()
        local c=row(CT_BACKDROP,8,1,view.width-16)
        c:SetCenterColor(rgba(color.line));c:SetEdgeColor(0,0,0,0)
        y=y+11
    end
    local function bar(title,ratio,display,tint)
        ratio=math.max(0,math.min(1,ratio))
        text(title.."  "..display,"ZoFontGameSmall",color.dim,false)
        local rail=row(CT_BACKDROP,8,6,view.width-16)
        rail:SetCenterColor(rgba(color.empty));rail:SetEdgeColor(0,0,0,0)
        local fill=row(CT_BACKDROP,8,6,math.max(1,(view.width-16)*ratio))
        fill:SetCenterColor(rgba(tint));fill:SetEdgeColor(0,0,0,0);fill:SetHidden(ratio==0)
        y=y+15
    end
    if not item then
        view.price:SetText("")
        text(L("Kein Item gewählt"),"ZoFontGameBold",color.dim,true)
        text(L("Zeig auf einen Gegenstand. Ein Klick hält die Infos zum Lesen fest."),"ZoFontGame",color.dim,true)
        if view.scroll and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(view.scroll) end
        if changed and view.scroll and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(view.scroll) end
        return
    end
    local icon=row(CT_TEXTURE,(view.width-50)/2,50,50)
    icon:SetTexture(item.icon)
    local location=row(CT_TEXTURE,(view.width+50)/2+12,26,26)
    if item.bag==BAG_WORN then
        location:SetTexture("EsoUI/Art/CharacterWindow/gearSlot_chest.dds")
        location:SetColor(.42,1,.50,1)
    else
        location:SetTexture("EsoUI/Art/Inventory/inventory_tabIcon_items_up.dds")
        location:SetColor(1,.83,.45,1)
    end
    y=y+56
    local r,g,b=drawQuality(item)
    text(item.name,"ZoFontGameBold",{r,g,b,1},true)
    local link=item.link
    local cp=detailNumber(GetItemLinkRequiredChampionPoints,link)
    local level=detailNumber(GetItemLinkRequiredLevel,link)
    local stats=L(item.cat)
    if item.cat=="R\195\188stung" and GetItemLinkArmorType then
        local armorType=GetItemLinkArmorType(link)
        if armorType==ARMORTYPE_LIGHT then
            stats=language=="en" and "Light Armor" or "Leichte R\195\188stung"
        elseif armorType==ARMORTYPE_MEDIUM then
            stats=language=="en" and "Medium Armor" or "Mittlere R\195\188stung"
        elseif armorType==ARMORTYPE_HEAVY then
            stats=language=="en" and "Heavy Armor" or "Schwere R\195\188stung"
        end
    end
    if GetItemLinkWeaponType then
        local weaponType=GetItemLinkWeaponType(link)
        local names=weaponDetailNames[weaponType]
        if names then stats=names[language=="en" and 2 or 1] end
    end
    if cp and cp>0 then stats=stats.."  ·  CP "..grouped(cp)
    elseif level and level>0 then stats=stats..L("  ·  Stufe ")..grouped(level) end
    local rating=item.cat=="Waffen" and detailNumber(GetItemLinkWeaponPower,link) or
        (item.cat=="Rüstung" and detailNumber(GetItemLinkArmorRating,link,true))
    if rating and rating>0 then stats=stats.."  ·  "..(item.cat=="Waffen" and L("Schaden ") or L("Rüstung "))..grouped(rating) end
    if item.count>1 then stats=stats..L("  ·  Menge ")..grouped(item.count) end
    text(stats,"ZoFontGame",color.text,true)
    if item.stolen then text(L("Gestohlen"),"ZoFontGameBold",{1,.32,.24,1},true) end
    if DoesItemLinkHaveArmorDecay and DoesItemLinkHaveArmorDecay(link) then
        local condition=detailNumber(GetItemCondition,item.bag,item.slot) or detailNumber(GetItemLinkCondition,link)
        if condition then text(L("Haltbarkeit  ")..grouped(condition).." %","ZoFontGame",color.dim,true) end
    end
    local max=detailNumber(GetItemLinkMaxEnchantCharges,link)
    local charge=detailNumber(GetItemLinkNumEnchantCharges,link)
    if max and max>0 and charge then bar(L("Verzauberungsladung"),charge/max,grouped(charge).." / "..grouped(max),{.54,.70,1,1}) end
    for _,section in ipairs(itemDescription(item)) do
        line()
        text(section.title,"ZoFontGameSmall",color.gold,false)
        if section.lines then
            for _,bonus in ipairs(section.lines) do
                text(bonus,"ZoFontGame",color.text,false)
                y=y+3
            end
        else
            text(section.text,"ZoFontGame",color.text,false)
        end
        y=y+4
    end
    if item.protection then
        line()
        text(item.protection=="native" and L("ESO-Sperre aktiv") or L("Beim Verkauf ausgeblendet · keine ESO-Sperre"),"ZoFontGameSmall",color.dim,false)
    end
    local value=detailNumber(GetItemSellValueWithBonuses,item.bag,item.slot)
    if value==nil and GetItemInfo then local _,_,sell=GetItemInfo(item.bag,item.slot);value=sell end
    view.price:SetText(type(value)=="number" and (L("Händlerwert: ")..grouped(value).." Gold"..(item.count>1 and L(" pro Stück") or "")) or L("Händlerwert: nicht verfügbar"))
    if view.scroll and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(view.scroll) end
    if changed and view.scroll and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(view.scroll) end
end
detail=function(item)
    if win and win.detailFrame then
        if item then
            local r,g,b=drawQuality(item)
            win.detailFrame:SetEdgeColor(r,g,b,1)
        else
            win.detailFrame:SetEdgeColor(rgba(color.gold))
        end
    end
    if not win or not win.description then return end
    win.detailMode:SetText(pinned and L("FIXIERT  ·  Erneut klicken zum Lösen") or L("VORSCHAU"))
    drawFullDetails(item)
    win.guard:SetHidden(not item)
    win.action:SetHidden(not item or item.protection~=nil)
    if win.refreshComparison then win.refreshComparison(item) end
    local equipType=item and GetItemEquipType and GetItemEquipType(item.bag,item.slot)
    local gear=item and (item.cat=="Waffen" or item.cat=="Rüstung" or equipType==EQUIP_TYPE_COSTUME or equipType==EQUIP_TYPE_POISON) and equipType and equipType~=EQUIP_TYPE_INVALID
    local useLabel=itemUseLabel(item)
    win.primary:SetHidden(not gear and not useLabel)
    if item then
        win.primary.text:SetText(gear and (item.bag==BAG_WORN and L("Ablegen") or L("Ausrüsten")) or useLabel or "")
        win.guard.text:SetText(item.protection and L("Schutz ändern") or L("Gegenstand schützen"))
    end
end
local order={ "Taschenreihenfolge", "Name", "Qualität", "Typ > Qualität", "Selbstverteilung" }
local function itemGroupSortKey(item)
    local kind=tonumber((GetItemType(item.bag,item.slot))) or 0
    local sub=0
    if kind==ITEMTYPE_WEAPON and GetItemLinkWeaponType then
        sub=tonumber((GetItemLinkWeaponType(item.link))) or 0
    elseif kind==ITEMTYPE_ARMOR and GetItemLinkEquipType then
        sub=tonumber((GetItemLinkEquipType(item.link))) or 0
    end
    return kind*1000+sub
end
rebuild=function()
    current={}
    local listSize=GetBagSize(BAG_BACKPACK)
    bagCapacity=listSize
    local used, protected=0,0
    local allItems={}
    for i=0,listSize-1 do
        local item=readSlot(BAG_BACKPACK,i)
        if item then
            used=used+1
            if sv.sort==5 then allItems[#allItems+1]=item end
            if item.protection then protected=protected+1 end
            local matches=filter=="Alle" or (filter=="Geschützt" and item.protection) or (filter==item.cat and not item.protection)
            if matches and (query=="" or item.nameKey:find(query,1,true)) then
                if sv.sort==4 then item.groupSort=itemGroupSortKey(item) end
                current[#current+1]=item
            end
        end
    end
    if sv.sort==5 then
        local capacity=listSize
        local positions=manualPositions()
        if pendingUnequip then
            local request=pendingUnequip
            if GetFrameTimeMilliseconds()>request.expires or request.position>capacity then
                pendingUnequip=nil
            else
                local worn=readSlot(BAG_WORN,request.slot)
                if not worn or manualKey(worn)~=request.key or worn.link~=request.link then
                    local match,fallback,ambiguous
                    for _,entry in ipairs(allItems) do
                        local key=manualKey(entry)
                        if entry.link==request.link and not request.before[key] then
                            if key==request.key then match=entry;break end
                            if fallback then ambiguous=true else fallback=entry end
                        end
                    end
                    match=match or (not ambiguous and fallback)
                    if match then
                        local key=manualKey(match)
                        for other,pos in pairs(positions) do
                            if other~=key and pos==request.position then positions[other]=nil end
                        end
                        positions[key]=request.position
                        pendingUnequip=nil
                    end
                end
            end
        end
        local visible={}
        for _,item in ipairs(current) do visible[manualKey(item)]=true end
        manualMatches=#current
        manualGrid={}
        local live={}
        local pending={}
        for _,item in ipairs(allItems) do
            local key=manualKey(item)
            live[key]=true
            local pos=positions[key]
            if type(pos)=="number" and pos==math.floor(pos) and pos>=1 and pos<=capacity and not manualGrid[pos] then
                manualGrid[pos]=item
            else
                pending[#pending+1]=item
            end
        end
        for key in pairs(positions) do if not live[key] then positions[key]=nil end end
        local pos=1
        for _,item in ipairs(pending) do
            while manualGrid[pos] do pos=pos+1 end
            if pos<=capacity then positions[manualKey(item)]=pos;manualGrid[pos]=item end
        end
        current={}
        for i=1,capacity do
            local item=manualGrid[i]
            current[i]=(item and visible[manualKey(item)] and item) or false
        end
    else
    table.sort(current,function(a,b)
        if (a.protection~=nil) ~= (b.protection~=nil) then return a.protection==nil end
        if sv.sort==4 and a.groupSort~=b.groupSort then return a.groupSort<b.groupSort end
        if (sv.sort==3 or sv.sort==4) and a.quality~=b.quality then return a.quality>b.quality end
        if sv.sort~=1 and a.nameKey~=b.nameKey then return a.nameKey<b.nameKey end
        return a.slot<b.slot
    end)
    end
    win.used:SetText(used.."/"..listSize..L(" Plätze · ")..protected..L(" geschützt"))
    if pinned then
        local again=readSlot(pinned.bag,pinned.slot)
        pinned=same(pinned,again) and again or nil
    end
    render()
end
render=function()
    local displayCapacity=math.max(MAX_BAG_DISPLAY,bagCapacity)
    local maxOffset=math.max(0,math.ceil(displayCapacity/cols)-rows)
    page=math.max(0,math.min(page,maxOffset))
    local first=page*cols
    for k=1,PAGE do
        local cell=cells[k]
        local idx=first+k
        local outside=idx>displayCapacity
        local locked=idx>bagCapacity and not outside
        cell:SetHidden(outside)
        populate(cell,not locked and not outside and current[idx] or nil)
        cell.capacityLock:SetHidden(not locked)
        if locked then
            cell:SetCenterColor(.025,.025,.035,.92)
            cell:SetEdgeColor(.20,.20,.23,.70)
        end
        if outside then
            cell.customHit:SetMouseEnabled(false)
            if cell.nativeHit then cell.nativeHit:SetMouseEnabled(false) end
        end
    end
    for _,v in ipairs(equipped) do populate(v.cell,readSlot(BAG_WORN,v.slot)) end
    for k,v in ipairs(tabs) do v:SetCenterColor(rgba(filter==categories[k] and color.active or color.tile)) end
    if maxOffset>0 then
        win.page:SetText((first+1).."–"..math.min(first+PAGE,displayCapacity)..L(" von ")..displayCapacity..L("  ·  Mausrad"))
    else
        win.page:SetText((sv.sort==5 and manualMatches or #current)..L(" Treffer"))
    end
    win.noItems:SetHidden((sv.sort==5 and manualMatches or #current)>0)
    detail(pinned)
end
local function scroll(delta) page=page+(delta<0 and 1 or -1);render() end
local function tooltipText(c,text)
    ZO_Tooltips_ShowTextTooltip(c,TOP,text)
end
-- Always use ESO's category and scene-group navigation. Havoc only decorates
-- the content below it, and does not hide or reposition the native menu.
local function nativeMenuBottom()
    local main=MAIN_MENU_KEYBOARD or (SYSTEMS and SYSTEMS.GetObject and SYSTEMS:GetObject("mainMenu"))
    local bottom=0
    if main then
        for _,c in pairs({main.categoryBar,main.sceneGroupBar,main.sceneGroupBarLabel}) do
            if c and c.GetBottom and (not c.IsHidden or not c:IsHidden()) then
                local y=c:GetBottom()
                if type(y)=="number" and y>0 and y<250 then bottom=math.max(bottom,y) end
            end
        end
    end
    return bottom
end
local function createDockedTheme(config)
    if not win or not SCENE_MANAGER.GetScene then return end
    local collection=SCENE_MANAGER:GetScene(config.home) or config.fallback
    if not collection or not collection.RegisterCallback then return end
    local layer=WM:CreateTopLevelWindow(A..config.tag)
    local w=GuiRoot.GetWidth and GuiRoot:GetWidth() or 1920
    local h=GuiRoot.GetHeight and GuiRoot:GetHeight() or 1080
    layer:SetDimensions(w,h);layer:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,0,0)
    layer:SetDrawLayer(DL_OVERLAY);layer:SetMouseEnabled(false);layer:SetHidden(true)
    local sz=win.havocScale
    local y=(win.GetTop and win:GetTop() or 36)+34*sz
    local contentFrame
    if config.contentFrame then
        contentFrame={}
        for i=1,4 do
            local edge=box(layer,0,0,1,1,color.gold,color.gold)
            edge:SetMouseEnabled(false);edge:SetHidden(true)
            contentFrame[i]=edge
        end
    end
    local function drawOutline(x0,y0,x1,y1)
        if not contentFrame then return end
        local valid=x0 and y0 and x1 and y1 and x1>x0 and y1>y0
        for i,c in ipairs(contentFrame) do
            c:SetHidden(not valid)
            if valid then
                if i==1 then place(c,layer,x0,y0,x1-x0,1)
                elseif i==2 then place(c,layer,x0,y1,x1-x0,1)
                elseif i==3 then place(c,layer,x0,y0,1,y1-y0)
                else place(c,layer,x1,y0,1,y1-y0) end
            end
        end
    end
    local names=config.names
    local group=SCENE_MANAGER.GetSceneGroup and SCENE_MANAGER:GetSceneGroup(config.group)
    if group and group.GetSceneNames then
        local actual=group:GetSceneNames()
        if type(actual)=="table" then for _,n in ipairs(actual) do if not config.exclude or not config.exclude[n] then names[#names+1]=n end end end
    end
    local nativeRoot,rootScale
    local offsetRoot,originalAnchors,originalTop,lastShift
    local pending=false
    local docked={}
    local function dockControl(c,axis,offset,keepBottom,bottomOffset)
        if not c or not c.GetNumAnchors or not c.GetAnchor then return end
        local state=docked[c]
        if not state then
            local anchors={}
            for i=0,c:GetNumAnchors()-1 do
                local valid,pt,other,rel,x,yy=c:GetAnchor(i)
                if valid and pt then anchors[#anchors+1]={pt,other,rel,x or 0,yy or 0} end
            end
            if #anchors==0 then return end
            state={anchors=anchors,axis=axis,offset=0,bottomOffset=0,hasLower=false}
            for _,a in ipairs(anchors) do
                if #anchors>1 and (a[1]==BOTTOM or a[1]==BOTTOMLEFT or a[1]==BOTTOMRIGHT) then state.hasLower=true end
            end
            docked[c]=state
        end
        bottomOffset=bottomOffset or 0
        if math.abs(offset-state.offset)<1 and math.abs(bottomOffset-state.bottomOffset)<1 then return end
        state.offset=offset;state.bottomOffset=bottomOffset
        c:ClearAnchors()
        for _,a in ipairs(state.anchors) do
            local lower=#state.anchors>1 and (a[1]==BOTTOM or a[1]==BOTTOMLEFT or a[1]==BOTTOMRIGHT)
            local dx=axis=="x" and offset or 0
            local dy=axis=="y" and ((keepBottom and lower) and bottomOffset or offset) or 0
            c:SetAnchor(a[1],a[2],a[3],a[4]+dx,a[5]+dy)
        end
    end
    local function undockUnused(used)
        for c,state in pairs(docked) do
            if not used[c] then
                c:ClearAnchors()
                for _,a in ipairs(state.anchors) do c:SetAnchor(a[1],a[2],a[3],a[4],a[5]) end
                docked[c]=nil
            end
        end
    end
    local function geometry(c)
        if not c or not c.GetLeft or not c.GetTop or not c.GetRight or not c.GetBottom then return end
        local l,t,r,b=c:GetLeft(),c:GetTop(),c:GetRight(),c:GetBottom()
        if l and t and r and b and r>l and b>t then return l,t,r,b end
    end
    local function applyAnchors(c,anchors,dy)
        c:ClearAnchors()
        for _,v in ipairs(anchors) do
            local holdBottom=(#anchors>1 and (v[1]==BOTTOM or v[1]==BOTTOMLEFT or v[1]==BOTTOMRIGHT))
            c:SetAnchor(v[1],v[2],v[3],v[4],v[5]+(holdBottom and 0 or dy))
        end
    end
    local function setContentTop(root,wantedTop)
        if offsetRoot and offsetRoot~=root then
            applyAnchors(offsetRoot,originalAnchors,0)
            offsetRoot=nil;originalAnchors=nil;originalTop=nil;lastShift=nil
        end
        if not root or not root.GetNumAnchors or not root.GetAnchor or not root.GetTop then return end
        if not offsetRoot then
            local anchors={}
            for i=0,root:GetNumAnchors()-1 do
                local valid,pt,other,rel,x,y=root:GetAnchor(i)
                if valid and pt then anchors[#anchors+1]={pt,other,rel,x or 0,y or 0} end
            end
            if #anchors==0 then return end
            offsetRoot=root;originalAnchors=anchors;originalTop=root:GetTop();lastShift=0
        end
        if originalTop and wantedTop then
            local shift=math.max(0,math.min(100,math.ceil(wantedTop-originalTop)))
            if shift~=lastShift then applyAnchors(root,originalAnchors,shift);lastShift=shift end
        end
    end
    local function refresh()
        pending=false
        local keyboard=not IsInGamepadPreferredMode or not IsInGamepadPreferredMode()
        local active=false
        if keyboard then for _,n in ipairs(names) do if SCENE_MANAGER:IsShowing(n) then active=true;break end end end
        layer:SetHidden(not active)
        if active and config.groupCategories then config.groupCategories() end
        local navY=math.max(y,nativeMenuBottom()+8)
        local used={}
        local bg
        local footer=h-50
        if active and config.contentFrame then
            local strip=ZO_KeybindStripMungeBackgroundTexture
            local stripTop=strip and strip.GetTop and strip:GetTop()
            if stripTop and stripTop>h*.55 and stripTop<=h then footer=stripTop end
            local choices={[1]=ZO_SharedRightBackground,[2]=ZO_SharedRightPanelBackground,[3]=ZO_SharedWideRightBackground}
            for i=1,3 do
                local c=choices[i]
                if c and c.IsHidden and not c:IsHidden() and geometry(c) then bg=c;break end
            end
        end
        local root
        if active then
            for name,controlName in pairs(config.roots) do
                if SCENE_MANAGER:IsShowing(name) then root=_G[controlName];if root then break end end
            end
        end
        if root~=nativeRoot and nativeRoot then nativeRoot:SetScale(rootScale);nativeRoot=nil;rootScale=nil end
        if root and (config.compactAll or config.compact and root==_G[config.compact]) and root~=nativeRoot and root.GetScale and root.SetScale then
            nativeRoot=root;rootScale=root:GetScale()
            if type(rootScale)=="number" and rootScale>0 then root:SetScale(rootScale*(config.compactAll or .94))
            else nativeRoot=nil;rootScale=nil end
        end
        if config.contentFrame then
            local want=navY+3
            local selector=config.selector and active and _G[config.selector]
            if selector and selector.IsHidden and not selector:IsHidden() then
                local _,top,_,bottom=geometry(selector)
                if top and bottom then
                    local prior=docked[selector] and docked[selector].offset or 0
                    dockControl(selector,"y",prior+want+3-top,false)
                    if docked[selector] then used[selector]=true;want=want+(bottom-top)+7 end
                end
            end
            local endY=math.max(want+80,math.min(h-3,footer-2))
            if active then
                if SCENE_MANAGER.IsInUIMode and SCENE_MANAGER.SetInUIMode and not SCENE_MANAGER:IsInUIMode() then
                    SCENE_MANAGER:SetInUIMode(true)
                end
                local function lower(c,top)
                    if not c or not c.GetTop then return end
                    local now=c:GetTop()
                    if not now then return end
                    local state=docked[c]
                    local before=state and state.offset or 0
                    local oldBottom=state and state.bottomOffset or 0
                    local bottom=c.GetBottom and c:GetBottom()
                    local adjust=((not state or state.hasLower) and bottom and bottom>top+80) and math.max(-120,math.min(260,oldBottom+endY-bottom)) or 0
                    dockControl(c,"y",math.max(0,math.min(config.selector and 220 or 135,before+top-now)),true,adjust)
                    if docked[c] then used[c]=true end
                end
                lower(bg,want)
                lower(root,want+8)
                if root==ZO_QuestJournal and root.GetNamedChild then
                    lower(root:GetNamedChild("QuestsPanel"),want+8)
                    lower(root:GetNamedChild("RumorsPanel"),want+8)
                end
            end
            undockUnused(used)
            local x0,_,x1,y1=geometry(bg or root)
            if active and x0 then drawOutline(math.max(5,x0),want,math.min(w-6,x1),endY)
            else drawOutline() end
        else
            setContentTop(root,active and (navY+9) or nil)
        end
    end
    local function schedule()
        if pending then return end
        if zo_callLater then pending=true;zo_callLater(refresh,0) else refresh() end
    end
    local seen={}
    for _,n in ipairs(names) do
        local nativeScene=SCENE_MANAGER:GetScene(n)
        if nativeScene and nativeScene.RegisterCallback and not seen[nativeScene] then
            seen[nativeScene]=true
            nativeScene:RegisterCallback("StateChange",schedule)
        end
    end
    if EVENT_GAMEPAD_PREFERRED_MODE_CHANGED then EM:RegisterForEvent(A..config.tag,EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,schedule) end
    schedule()
end
local function createCollectionsTheme()
    createDockedTheme({home="collectionsBook",fallback=COLLECTIONS_BOOK_SCENE,tag="CollectionsTheme",active="collections",title=L("SAMMLUNGEN"),group="collectionsSceneGroup",
        compact="ZO_CollectionsBook_TopLevel",names={"collectionsBook","outfitStylesBook","dlcBook","itemSetsBook","housingBook","tributePatronBook"},
        roots={collectionsBook="ZO_CollectionsBook_TopLevel",outfitStylesBook="ZO_OutfitStylesBook_Keyboard_TopLevel",housingBook="ZO_HousingBook_Keyboard",itemSetsBook="ZO_ItemSetsBook_Keyboard_TopLevel",dlcBook="ZO_DLCBook_Keyboard",tributePatronBook="ZO_TributePatronBook_Keyboard_TopLevel"}})
end
local function createJournalTheme()
    createDockedTheme({home="questJournal",tag="JournalTheme",active="journal",title=L("TAGEBUCH"),group="journalSceneGroup",contentFrame=true,
        names={"questJournal","antiquityJournalKeyboard","loreLibrary","achievements","leaderboards"},
        roots={questJournal="ZO_QuestJournal",antiquityJournalKeyboard="ZO_AntiquityJournal_Keyboard_TopLevel",loreLibrary="ZO_LoreLibrary",achievements="ZO_Achievements",leaderboards="ZO_Leaderboards"}})
end
local function createContactsTheme()
    createDockedTheme({home="friendsList",fallback=FRIENDS_LIST_SCENE,tag="ContactsTheme",active="social",title=L("KONTAKTE"),
        group="contactsSceneGroup",contentFrame=true,names={"friendsList","ignoreList"},
        roots={friendsList="ZO_KeyboardFriendsList",ignoreList="ZO_KeyboardIgnoreList"}})
end
local function createGuildsTheme()
    createDockedTheme({home="guildHome",fallback=GUILD_HOME_SCENE,tag="GuildsTheme",active="guilds",title=L("GILDEN"),
        group="guildsSceneGroup",contentFrame=true,compactAll=.96,selector="ZO_GuildSelector",exclude={linkGuildInfoKeyboard=true},
        names={"guildHome","guildRoster","guildRanks","guildHeraldry","guildHistory","guildCreate","guildRecruitmentKeyboard","guildBrowserKeyboard"},
        roots={guildHome="ZO_GuildHome",guildRoster="ZO_GuildRoster",guildRanks="ZO_GuildRanks",guildHeraldry="ZO_GuildHeraldry",
            guildHistory="ZO_GuildHistory_Keyboard_TL",guildCreate="ZO_GuildCreate",guildRecruitmentKeyboard="ZO_GuildRecruitment_Keyboard_TopLevel",
            guildBrowserKeyboard="ZO_GuildBrowser_Keyboard_TopLevel"}})
end
local function createMailTheme()
    createDockedTheme({home="mailInbox",fallback=MAIL_INBOX_SCENE,tag="MailTheme",active="mail",title=L("NACHRICHTEN"),
        group="mailSceneGroup",contentFrame=true,names={"mailInbox","mailSend"},
        roots={mailInbox="ZO_MailInbox",mailSend="ZO_MailSend"}})
end
local function createGroupTheme()
    local ordered=false
    local function arrangeCategories()
        local menu=GROUP_MENU_KEYBOARD
        if ordered or not menu or not menu.nodeList or not menu.RebuildCategories then return end
        local keys={
            {GROUP_LIST_FRAGMENT}, {GROUP_FINDER_KEYBOARD_FRAGMENT}, {ZONE_STORIES_FRAGMENT},
            {nil,SI_ACTIVITY_FINDER_CATEGORY_HOUSE_TOURS},
            {nil,SI_ACTIVITY_FINDER_CATEGORY_DUNGEON_FINDER},
            {nil,SI_ACTIVITY_FINDER_CATEGORY_BATTLEGROUNDS},
            {nil,SI_ACTIVITY_FINDER_CATEGORY_TRIBUTE},
        }
        local rank=0
        for _,data in ipairs(menu.nodeList) do
            for i,key in ipairs(keys) do
                local name=key[2] and GetString and GetString(key[2])
                if (key[1] and data.categoryFragment==key[1]) or (name and name~="" and data.name==name) then
                    data.priority=-1000+i;rank=rank+1;break
                end
            end
        end
        if rank==0 then return end
        ordered=true
        local tree=menu.GetTree and menu:GetTree()
        local selected=tree and tree:GetSelectedNode()
        local data=selected and selected:GetData()
        menu:RebuildCategories()
        if data and menu.SetCurrentCategoryByData and menu.GetTreeNodeByCategoryData then
            local node=menu:GetTreeNodeByCategoryData(data)
            if node and node.enabled~=false and tree:GetSelectedNode()~=node and (not node.control or node.control.enabled~=false) then
                menu:SetCurrentCategoryByData(data)
            end
        end
    end
    createDockedTheme({home="groupMenuKeyboard",fallback=KEYBOARD_GROUP_MENU_SCENE,tag="GroupTheme",active="group",title=L("GRUPPE & SUCHE"),
        group="groupMenuKeyboard",contentFrame=true,names={"groupMenuKeyboard"},roots={groupMenuKeyboard="ZO_GroupMenu_Keyboard"},
        groupCategories=arrangeCategories})
end
local function ensureMouse()
    if SCENE_MANAGER.IsInUIMode and SCENE_MANAGER:IsInUIMode() then return end
    if SCENE_MANAGER.SetInUIMode then SCENE_MANAGER:SetInUIMode(true)
    elseif SetGameCameraUIMode then SetGameCameraUIMode(true) end
end
local function createCraftBagView(parent,w,h,s,normal,normalGrip,openNative,onClose)
    local frame=control(CT_CONTROL,parent,0,0,w,h)
    local background=box(frame,0,0,w,h,{.035,.04,.07,1},color.gold)
    background:SetDrawLayer(DL_BACKGROUND);background:SetMouseEnabled(false)
    frame:SetMouseEnabled(true);frame:SetHidden(true)
    local icon=control(CT_TEXTURE,frame,10*s,6*s,26*s,26*s)
    icon:SetTexture("EsoUI/Art/Inventory/inventory_tabIcon_Craftbag_up.dds")
    icon:SetMouseEnabled(false)
    local title=language=="en" and "CRAFT BAG  |  ESO PLUS" or "HANDWERKSTASCHE  |  ESO PLUS"
    label(frame,40*s,6*s,w-140*s,28*s,title,"ZoFontGameBold",color.gold)
    local function hideBag()
        normal:SetHidden(true)
        if normalGrip then normalGrip:SetHidden(true) end
    end
    local function showBag()
        normal:SetHidden(false)
        if normalGrip then normalGrip:SetHidden(false) end
    end
    local close=button(frame,w-94*s,6*s,84*s,28*s,language=="en" and "Bag" or "Tasche",function() frame:SetHidden(true);showBag();if ClearTooltip and ItemTooltip then ClearTooltip(ItemTooltip) end;onClose() end)
    local native=button(frame,w-88*s,39*s,78*s,23*s,"ESO",openNative)
    native.text:SetFont("ZoFontGameSmall")
    local status=label(frame,12*s,39*s,w-106*s,23*s,"","ZoFontGameSmall",color.dim)
    local scroll=WM:CreateControlFromVirtual(A.."CraftScroll",frame,"ZO_ScrollContainer")
    place(scroll,frame,10*s,67*s,w-20*s,h-76*s)
    local inner=scroll.scroll or (scroll.GetNamedChild and scroll:GetNamedChild("Scroll"))
    local body=inner and inner.GetNamedChild and inner:GetNamedChild("Child")
    if not body and scroll.GetNamedChild then body=scroll:GetNamedChild("ScrollChild") end
    if not body then
        frame:SetHidden(true)
        return {open=function() openNative() end,close=function() end,refresh=function() end}
    end
    local groups={
        {ITEM_TYPE_DISPLAY_CATEGORY_BLACKSMITHING,"Schmiedekunst","Blacksmithing"},
        {ITEM_TYPE_DISPLAY_CATEGORY_CLOTHING,"Schneiderei","Clothing"},
        {ITEM_TYPE_DISPLAY_CATEGORY_WOODWORKING,"Schreinerei","Woodworking"},
        {ITEM_TYPE_DISPLAY_CATEGORY_JEWELRYCRAFTING,"Schmuckhandwerk","Jewelry crafting"},
        {ITEM_TYPE_DISPLAY_CATEGORY_ALCHEMY,"Alchemie","Alchemy"},
        {ITEM_TYPE_DISPLAY_CATEGORY_ENCHANTING,"Verzaubern","Enchanting"},
        {ITEM_TYPE_DISPLAY_CATEGORY_PROVISIONING,"Versorgen","Provisioning"},
        {ITEM_TYPE_DISPLAY_CATEGORY_STYLE_MATERIAL,"Stilmaterialien","Style materials"},
        {ITEM_TYPE_DISPLAY_CATEGORY_TRAIT_ITEM,"Eigenschaftsmaterialien","Trait materials"},
        {ITEM_TYPE_DISPLAY_CATEGORY_MISCELLANEOUS,"Sonstiges","Miscellaneous"},
    }
    local headings,tiles={},{}
    local columns=10
    local stride=math.floor((w-43*s)/columns)
    local side=stride-3*s
    local tileHeight=side+15*s
    local function getTile(i)
        if tiles[i] then return tiles[i] end
        local c=box(body,0,0,side,tileHeight,color.tile,color.line)
        c.icon=control(CT_TEXTURE,c,2,2,side-4,side-4)
        c.qty=label(c,1,side-1,side-2,15*s,"","ZoFontGameSmall",color.text,TEXT_ALIGN_CENTER)
        c.icon:SetMouseEnabled(false);c.qty:SetMouseEnabled(false)
        local ok,slot=pcall(function() return WM:CreateControlFromVirtual(A.."CraftSlot"..i,c,"ZO_InventorySlot") end)
        if ok and slot then
            place(slot,c,0,0,side,tileHeight)
            c.slot=slot
            slot:SetHandler("OnMouseEnter",function(self)
                if c.entry then
                    c:SetEdgeColor(rgba(color.gold))
                    if InitializeTooltip and ItemTooltip then InitializeTooltip(ItemTooltip,self,LEFT,-8,0,RIGHT);ItemTooltip:SetBagItem(BAG_VIRTUAL,c.entry.id) end
                end
            end)
            slot:SetHandler("OnMouseExit",function()
                c:SetEdgeColor(rgba(color.line))
                if ClearTooltip and ItemTooltip then ClearTooltip(ItemTooltip) end
            end)
        end
        tiles[i]=c
        return c
    end
    local function refresh(reset)
        if frame:IsHidden() then return end
        local sets={}
        for i=1,#groups do sets[i]={items={},total=0} end
        local types,total=0,0
        if GetNextVirtualBagSlotId and BAG_VIRTUAL then
            local id=GetNextVirtualBagSlotId()
            local seen={}
            while id and not seen[id] do
                seen[id]=true
                local link=GetItemLink(BAG_VIRTUAL,id,LINK_STYLE_DEFAULT)
                local icon,count,_,usable,locked=GetItemInfo(BAG_VIRTUAL,id)
                if link and link~="" and type(count)=="number" and count>0 then
                    local name=GetItemLinkName(link)
                    name=zo_strformat and zo_strformat("<<C:1>>",name) or name
                    local index=#groups
                    if ZO_ItemFilterUtils and ZO_ItemFilterUtils.IsItemLinkFilterDataInItemTypeDisplayCategory then
                        for i=1,#groups-1 do
                            if groups[i][1] and ZO_ItemFilterUtils.IsItemLinkFilterDataInItemTypeDisplayCategory(link,groups[i][1]) then index=i;break end
                        end
                    end
                    local quality=GetItemLinkDisplayQuality and GetItemLinkDisplayQuality(link) or (GetItemLinkQuality and GetItemLinkQuality(link)) or 0
                    local group=sets[index]
                    group.items[#group.items+1]={id=id,link=link,name=name or "",icon=icon or "",count=count,usable=usable,locked=locked,quality=quality}
                    group.total=group.total+count
                    types=types+1;total=total+count
                end
                id=GetNextVirtualBagSlotId(id)
            end
        end
        for _,c in ipairs(tiles) do c:SetHidden(true);c.entry=nil end
        for _,head in ipairs(headings) do head:SetHidden(true) end
        status:SetText(grouped(types)..(language=="en" and " materials  |  " or " Materialien  |  ")..grouped(total)..(language=="en" and " total" or " gesamt"))
        local y,n=0,0
        for index,group in ipairs(sets) do
            local title=language=="en" and groups[index][3] or groups[index][2]
            local hrow=headings[index]
            if not hrow then hrow=label(body,0,0,w-45*s,29*s,"","ZoFontGameBold",color.gold);headings[index]=hrow end
            place(hrow,body,0,y,w-45*s,29*s)
            hrow:SetText(title.."  |  "..grouped(group.total))
            hrow:SetHidden(false)
            y=y+29*s
            table.sort(group.items,function(a,b)
                local an,bn=low(a.name),low(b.name)
                if an~=bn then return an<bn end
                return a.id<b.id
            end)
            for i,entry in ipairs(group.items) do
                n=n+1
                local c=getTile(n)
                local col=(i-1)%columns
                local row=math.floor((i-1)/columns)
                place(c,body,col*stride,y+row*(tileHeight+4*s),side,tileHeight)
                c.entry=entry;c:SetHidden(false);c.icon:SetTexture(entry.icon)
                c.qty:SetText(grouped(entry.count))
                local r,g,b=drawQuality(entry);c:SetEdgeColor(r,g,b,.95)
                if c.slot then
                    local ok=pcall(function()
                        ZO_Inventory_BindSlot(c.slot,SLOT_TYPE_CRAFT_BAG_ITEM,entry.id,BAG_VIRTUAL)
                        ZO_Inventory_SetupSlot(c.slot,entry.count,entry.icon,entry.usable,entry.locked)
                        for _,name in ipairs({"Icon","StackCount","Cooldown"}) do local child=c.slot:GetNamedChild(name);if child then child:SetHidden(true) end end
                    end)
                    c.slot:SetHidden(not ok);c.slot:SetMouseEnabled(ok)
                end
            end
            if #group.items==0 then
                y=y+10*s
            else
                y=y+math.ceil(#group.items/columns)*(tileHeight+4*s)+12*s
            end
        end
        if types==0 then
            status:SetText(language=="en" and "No crafting materials stored" or "Keine Materialien in der Handwerkstasche")
        end
        body:SetDimensions(w-43*s,math.max(1,y))
        if ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(scroll) end
        if reset and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(scroll) end
    end
    return {
        open=function()
            hideBag();frame:SetHidden(false)
            local ok,err=pcall(refresh,true)
            if not ok then status:SetText(language=="en" and "Error loading materials" or "Fehler beim Laden der Materialien");say(tostring(err)) end
        end,
        close=function() frame:SetHidden(true);showBag();if ClearTooltip and ItemTooltip then ClearTooltip(ItemTooltip) end end,
        refresh=function() if not frame:IsHidden() then hideBag();local ok,err=pcall(refresh,false);if not ok then status:SetText(tostring(err)) end end end,
        showing=function() return not frame:IsHidden() end,
    }
end
local function createQuestBagView(parent,w,h,s,normal,normalGrip,openNative,onClose)
    local frame=control(CT_CONTROL,parent,0,0,w,h)
    local bg=box(frame,0,0,w,h,{.035,.04,.07,1},color.gold)
    bg:SetDrawLayer(DL_BACKGROUND);bg:SetMouseEnabled(false)
    frame:SetMouseEnabled(true);frame:SetHidden(true)
    label(frame,12*s,6*s,w-120*s,28*s,language=="en" and "QUEST ITEMS" or "QUESTGEGENSTANDE","ZoFontGameBold",color.gold)
    local function clearTip() if ClearTooltip and ItemTooltip then ClearTooltip(ItemTooltip) end end
    local function close()
        local wasOpen=not frame:IsHidden()
        frame:SetHidden(true)
        if wasOpen then
            normal:SetHidden(false)
            if normalGrip then normalGrip:SetHidden(false) end
            clearTip()
        end
    end
    button(frame,w-94*s,6*s,84*s,28*s,language=="en" and "Bag" or "Tasche",function() close();onClose() end)
    local native=button(frame,w-88*s,39*s,78*s,23*s,"ESO",function() close();openNative() end)
    native.text:SetFont("ZoFontGameSmall")
    local status=label(frame,12*s,39*s,w-106*s,23*s,"","ZoFontGameSmall",color.dim)
    local scroll=WM:CreateControlFromVirtual(A.."QuestBagScroll",frame,"ZO_ScrollContainer")
    place(scroll,frame,10*s,67*s,w-20*s,h-76*s)
    local inner=scroll.scroll or (scroll.GetNamedChild and scroll:GetNamedChild("Scroll"))
    local body=inner and inner.GetNamedChild and inner:GetNamedChild("Child")
    if not body and scroll.GetNamedChild then body=scroll:GetNamedChild("ScrollChild") end
    if not body or not SHARED_INVENTORY or not SHARED_INVENTORY.GenerateFullQuestCache then
        return {open=openNative,close=close,showing=function() return false end}
    end
    local tiles,headings={},{}
    local cols=10
    local stride=math.floor((w-43*s)/cols)
    local side=stride-3*s
    local tileHeight=side+15*s
    local function getTile(i)
        if tiles[i] then return tiles[i] end
        local c=box(body,0,0,side,tileHeight,color.tile,color.line)
        c.icon=control(CT_TEXTURE,c,2,2,side-4,side-4)
        c.qty=label(c,1,side-1,side-2,15*s,"","ZoFontGameSmall",color.text,TEXT_ALIGN_CENTER)
        c.icon:SetMouseEnabled(false);c.qty:SetMouseEnabled(false)
        local slot=WM:CreateControlFromVirtual(A.."QuestBagSlot"..i,c,"ZO_InventorySlot")
        place(slot,c,0,0,side,tileHeight);c.slot=slot
        slot:SetHandler("OnMouseEnter",function(self)
            local e=c.entry
            if not e then return end
            c:SetEdgeColor(rgba(color.gold))
            if ItemTooltip and InitializeTooltip then
                InitializeTooltip(ItemTooltip,self,LEFT,-8,0,RIGHT)
                if e.toolIndex then ItemTooltip:SetQuestTool(e.questIndex,e.toolIndex)
                else ItemTooltip:SetQuestItem(e.questIndex,e.stepIndex,e.conditionIndex) end
            end
        end)
        slot:SetHandler("OnMouseExit",function() c:SetEdgeColor(rgba(color.line));clearTip() end)
        tiles[i]=c
        return c
    end
    local refreshing=false
    local function refresh(reset)
        if frame:IsHidden() or refreshing then return end
        refreshing=true
        local ok,err=pcall(function()
            local cache=SHARED_INVENTORY:GenerateFullQuestCache() or {}
            for _,c in ipairs(tiles) do c:SetHidden(true);c.entry=nil;c.slot:SetMouseEnabled(false) end
            for _,heading in ipairs(headings) do heading:SetHidden(true) end
            local y,n,groupIndex=0,0,0
            for q=1,MAX_JOURNAL_QUESTS do
                local entries={}
                for _,entry in pairs(cache[q] or {}) do
                    if entry.stackCount and entry.stackCount>0 and entry.iconFile then entries[#entries+1]=entry end
                end
                if #entries>0 then
                    groupIndex=groupIndex+1
                    local heading=headings[groupIndex]
                    if not heading then heading=label(body,0,0,w-45*s,29*s,"","ZoFontGameBold",color.gold);headings[groupIndex]=heading end
                    place(heading,body,0,y,w-45*s,29*s)
                    heading:SetText(GetJournalQuestName(q) or L("Questobjekte"));heading:SetHidden(false)
                    y=y+29*s
                    table.sort(entries,function(a,b) return (a.name or "")<(b.name or "") end)
                    for i,e in ipairs(entries) do
                        n=n+1
                        local c=getTile(n)
                        place(c,body,((i-1)%cols)*stride,y+math.floor((i-1)/cols)*(tileHeight+4*s),side,tileHeight)
                        c.entry=e;c.icon:SetTexture(e.iconFile);c.qty:SetText(grouped(e.stackCount))
                        ZO_InventorySlot_SetType(c.slot,SLOT_TYPE_QUEST_ITEM)
                        ZO_Inventory_SetupSlot(c.slot,e.stackCount,e.iconFile)
                        ZO_Inventory_SetupQuestSlot(c.slot,e.questIndex,e.toolIndex,e.stepIndex,e.conditionIndex)
                        for _,name in ipairs({"Icon","StackCount","Cooldown"}) do local child=c.slot:GetNamedChild(name);if child then child:SetHidden(true) end end
                        c.slot:SetMouseEnabled(true);c:SetHidden(false)
                    end
                    y=y+math.ceil(#entries/cols)*(tileHeight+4*s)+12*s
                end
            end
            status:SetText(n==0 and (language=="en" and "No quest items" or "Keine Questgegenstaende") or grouped(n).."  |  "..L("Questobjekte"))
            body:SetDimensions(w-43*s,math.max(1,y))
            if ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(scroll) end
            if reset and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(scroll) end
        end)
        refreshing=false
        if not ok then close();say(tostring(err));openNative() end
    end
    local pending=false
    local function queueRefresh()
        if frame:IsHidden() or refreshing or pending then return end
        pending=true
        zo_callLater(function() pending=false;refresh(false) end,50)
    end
    if SHARED_INVENTORY.RegisterCallback then
        SHARED_INVENTORY:RegisterCallback("FullQuestUpdate",queueRefresh)
        SHARED_INVENTORY:RegisterCallback("SingleQuestUpdate",queueRefresh)
    end
    return {
        open=function() normal:SetHidden(true);if normalGrip then normalGrip:SetHidden(true) end;frame:SetHidden(false);refresh(true) end,
        close=close,showing=function() return not frame:IsHidden() end
    }
end

local function createWindow()
    win=WM:CreateTopLevelWindow(A.."Window")
    local width=GuiRoot.GetWidth and GuiRoot:GetWidth() or 1920
    local height=GuiRoot.GetHeight and GuiRoot:GetHeight() or 1080
    local sz=math.min(1.24,math.max(1,height/850),math.max(1,width/1340))
    local usable=height/sz
    local previousRows=math.max(5,math.min(10,math.floor((usable-610)/44)+4))
    local gearExtra=(previousRows-6)*44
    local gearStep=math.min(57,math.max(43,math.floor((usable-220)/7)))
    local gearCell=math.min(46,gearStep-16)
    local gearBottom=122+6*gearStep+19+gearCell+18+7
    local gearControlsY=gearBottom+6
    rows=18;cols=12;step=37
    PAGE=cols*rows
    local gridStep=math.min(44,math.max(20,math.floor((usable-170)/rows)))
    local gridCell=math.min(36,gridStep-1)
    local extra=rows*gridStep-6*44
    local walletRows=math.min(10,math.max(3,math.floor((usable-580-gearExtra)/23)))
    local windowHeight=math.min(height,(544+gearExtra+walletRows*23)*sz)
    win:SetMovable(false);win:SetClampedToScreen(true)
    win:SetDrawLayer(DL_OVERLAY);win:SetMouseEnabled(false);win:SetHidden(true)
    local mid=width/2
    local margin=math.max(16,math.floor(width*.032))
    local bagX=math.min(width-margin-458*sz,math.floor(mid+93*sz))
    local equipX,detailX
    if bagX+(458+322)*sz+margin<=width then
        equipX=math.max(16,math.floor(mid-325*sz))
        detailX=bagX+468*sz
    elseif width/sz>=1360 then
        equipX=math.floor(mid-290*sz)
        detailX=equipX-322*sz
    else
        equipX=16
        detailX=equipX+206*sz
    end
    local rightBag=width-margin-458*sz
    local rightDock=usable>=805 and rightBag-326*sz>=mid+18*sz
    if rightDock then
        bagX=rightBag;equipX=bagX-326*sz;detailX=math.max(16,equipX-326*sz)
        windowHeight=math.max(windowHeight,802*sz)
    end
    win:SetDimensions(width,windowHeight)
    win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,0,math.max(8,math.min(46,math.floor((height-windowHeight)/3))))
    local equipWidth=rightDock and 312 or 196
    win.bagX=bagX;win.havocScale=sz;win.rightDock=rightDock
    local rawBox,rawLabel,rawButton,rawCell,rawControl=box,label,button,makeCell,control
    local pane=WM:CreateControl(A.."DetailPane",win,CT_CONTROL)
    local detailW=450
    local detailH=math.max(425,math.min(height-103,tonumber(sv.detailHeight) or height-103))
    pane:SetDimensions(detailW,detailH);pane:SetMouseEnabled(false)
    win.detailPane=pane
    local infoEdge=equipX-12*sz
    win.infoEdge=(TOPRIGHT and infoEdge>detailW+16) and infoEdge or nil
    local function map(x)
        if x>=690 then return detailX+(x-690)*sz
        elseif x>=222 then return bagX+(x-222)*sz end
        return equipX+(x-16)*sz
    end
    local function py(x,y)
        if rightDock and x>=690 and y>=82 then y=y-48
        elseif x<222 and y>=477 then y=gearControlsY+y-477
        elseif x>=222 and x<690 and y>=441 and y<473 then y=y+extra
        elseif x>=222 and x<690 and y>=473 then y=y+gearExtra end
        return y*sz
    end
    local windowTop=math.max(8,math.min(46,math.floor((height-windowHeight)/3)))
    local function panel(key,x,y,w,h,existing)
        local c=existing or WM:CreateControl(A.."Move"..key,win,CT_CONTROL)
        c:SetDimensions(w,h);c:SetMouseEnabled(false)
        local p={key=key,control=c,x=x,y=y,w=w,h=h}
        return p
    end
    if type(sv.panelPositions)~="table" then sv.panelPositions={} end
    local panels={}
    local function position(p,x,y,save,clamp)
        if clamp then
            local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
            local maxX=math.max(0,sw-p.w*(p.scale or 1))
            local minX=p.compareReserve and math.min(p.compareReserve,maxX) or 0
            x=math.max(minX,math.min(x,maxX))
            y=math.max(0,math.min(y,math.max(0,sh-p.h*(p.scale or 1))))
        end
        local anchor=p.anchor or p.control
        anchor:ClearAnchors()
        anchor:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
        p.currentX,p.currentY=x,y
        if save then sv.panelPositions[p.key]={x=x,y=y} end
    end
    local function restore(p)
        local saved=sv.panelPositions[p.key]
        if type(saved)=="table" and type(saved.x)=="number" and type(saved.y)=="number" then
            position(p,saved.x,saved.y,false,true)
        else
            if p.key=="Wallet" then position(p,math.max(16,p.x-470*sz),p.y,false,true)
            else position(p,p.x,p.y,false,true) end
        end
    end
    local dragging
    local function stopWindowDrag()
        if not dragging then return end
        local p=dragging.panel
        dragging=nil
        win:SetHandler("OnUpdate",nil)
        position(p,p.currentX,p.currentY,true,true)
    end
    local function tickWindowDrag()
        if not dragging then return end
        local mx,my=GetUIMousePosition()
        if mx and my then
            position(dragging.panel,mx-dragging.dx,my-dragging.dy,false,true)
        end
    end
    local function handle(p,x,y,w,h)
        local grip=rawControl(CT_CONTROL,p.control,x,y,w,h)
        grip:SetMouseEnabled(true)
        grip:SetHandler("OnMouseDown",function(_,key)
            if key~=MOUSE_BUTTON_INDEX_LEFT or not GetUIMousePosition or not EVENT_GLOBAL_MOUSE_UP or picked then return end
            if GetCursorContentType and GetCursorContentType()~=MOUSE_CONTENT_EMPTY then return end
            local mx,my=GetUIMousePosition()
            if not mx or not my then return end
            stopWindowDrag()
            dragging={panel=p,dx=mx-p.currentX,dy=my-p.currentY}
            win:SetHandler("OnUpdate",tickWindowDrag)
        end)
        grip:SetHandler("OnMouseUp",function(_,key)
            if key==MOUSE_BUTTON_INDEX_LEFT then stopWindowDrag() end
        end)
        grip:SetHandler("OnMouseEnter",function(self) tooltipText(self,L("Fenster verschieben: Linke Maustaste halten")) end)
        grip:SetHandler("OnMouseExit",function() ZO_Tooltips_HideTextTooltip() end)
        return grip
    end
    if EVENT_GLOBAL_MOUSE_UP then
        EM:RegisterForEvent(A.."MoveWindows",EVENT_GLOBAL_MOUSE_UP,function(_,key)
            if key==MOUSE_BUTTON_INDEX_LEFT then stopWindowDrag() end
        end)
    end
    local gear=panel("Gear",equipX,windowTop+34*sz,equipWidth*sz,py(16,547)+29*sz-34*sz)
    -- The old bag group included the custom menu bar, 48 logical pixels above the bag.
    -- Keep saved bag positions visually unchanged when removing that unused space.
    if not sv.standardInventoryMenuLayout then
        local saved=sv.panelPositions.Bag
        if type(saved)=="table" and type(saved.y)=="number" then saved.y=saved.y+48*sz end
        sv.standardInventoryMenuLayout=true
    end
    local bag=panel("Bag",bagX,windowTop+82*sz,458*sz,(385+extra)*sz)
    bag.anchor=bag.control
    bag.control=WM:CreateControl(A.."BagScaledContent",bag.anchor,CT_CONTROL)
    place(bag.control,bag.anchor,0,0,bag.w,bag.h)
    bag.control:SetMouseEnabled(false)
    local function resizePanel(p,value,save,setting,maximum)
        local limit=math.max(.5,math.min(maximum,(GuiRoot:GetWidth()-20)/p.w,(GuiRoot:GetHeight()-30)/p.h))
        local chosen=math.max(.75,math.min(maximum,tonumber(value) or 1))
        p.scale=math.min(chosen,limit)
        p.control:SetScale(p.scale)
        p.anchor:SetDimensions(p.w*p.scale,p.h*p.scale)
        if save then
            sv[setting]=chosen
            position(p,p.currentX or p.x,p.currentY or p.y,true,true)
        end
        return p.scale
    end
    local function resizeBag(value,save) return resizePanel(bag,value,save,"bagScale",1.35) end
    resizeBag(sv.bagScale,false)
    win.resizeBag=resizeBag
    local bagNormal=WM:CreateControl(A.."BagNormal",bag.control,CT_CONTROL)
    place(bagNormal,bag.control,0,0,bag.w,bag.h)
    bagNormal:SetMouseEnabled(false)
    local cash=panel("Wallet",bagX,windowTop+py(222,473),458*sz,(61+walletRows*23)*sz)
    cash.anchor=cash.control
    cash.control=WM:CreateControl(A.."WalletScaledContent",cash.anchor,CT_CONTROL)
    place(cash.control,cash.anchor,0,0,cash.w,cash.h)
    cash.control:SetMouseEnabled(false)
    local function resizeWallet(value,save) return resizePanel(cash,value,save,"walletScale",2) end
    resizeWallet(sv.walletScale,false)
    win.resizeWallet=resizeWallet
    local detailPanel=panel("Details",win.infoEdge and (win.infoEdge-detailW) or 42,math.max(62,math.min(68,math.max(62,height-detailH-14))),detailW,detailH,pane)
    panels={gear,bag,cash,detailPanel}
    for _,p in ipairs(panels) do restore(p) end
    win.positionDetailPane=function() restore(detailPanel) end
    win.resetPanelPositions=function()
        stopWindowDrag()
        sv.panelPositions={}
        for _,p in ipairs(panels) do restore(p) end
    end
    local function at(parent,x,y)
        if parent~=win then return parent,map(x),py(x,y) end
        if x>=690 and y>=82 then return pane,(x-690)*sz,(y-82)*sz end
        local p=x<222 and gear or (y>=473 and cash or bag)
        return (p==bag and bagNormal or p.control),map(x)-p.x,py(x,y)-(p.y-windowTop)
    end
    local function box(parent,x,y,w,h,...) local c,xx,yy=at(parent,x,y);return rawBox(c,xx,yy,w*sz,h*sz,...) end
    local function label(parent,x,y,w,h,...) local c,xx,yy=at(parent,x,y);return rawLabel(c,xx,yy,w*sz,h*sz,...) end
    local function button(parent,x,y,w,h,...) local c,xx,yy=at(parent,x,y);return rawButton(c,xx,yy,w*sz,h*sz,...) end
    local function makeCell(parent,x,y,w,h,...)
        local p=x<222 and gear or bag
        return rawCell(p==bag and bagNormal or p.control,map(x)-p.x,y*sz-(p.y-windowTop),w*sz,h*sz,...)
    end
    local function control(ty,parent,x,y,w,h,...) local c,xx,yy=at(parent,x,y);return rawControl(ty,c,xx,yy,w*sz,h*sz,...) end
    box(win,16,34,equipWidth,41,color.bg,color.gold):SetMouseEnabled(false)
    -- The inventory uses ESO's original main menu, not a duplicate navigation bar.
    local standard
    local returnFromQuickslots=false
    local nativeInventory=SCENE_MANAGER:GetScene("inventory")
    if INVENTORY_MENU_BAR and INVENTORY_MENU_BAR.ToggleQuickslotsTab and ZO_PreHook then
        ZO_PreHook(INVENTORY_MENU_BAR,"ToggleQuickslotsTab",function()
            if returnFromQuickslots and SCENE_MANAGER:IsShowing("inventory") and KEYBOARD_QUICKSLOT_FRAGMENT and KEYBOARD_QUICKSLOT_FRAGMENT:IsShowing() then
                returnFromQuickslots=false
                SCENE_MANAGER:Show(SCENE)
                return true
            end
        end)
    end
    if nativeInventory then
        nativeInventory:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_HIDING or state==SCENE_HIDDEN then
                if returnFromQuickslots then
                    returnFromQuickslots=false
                    local main=MAIN_MENU_KEYBOARD
                    local category=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
                    if sv.openWithI and category and main.SetLastSceneName then main:SetLastSceneName(category,SCENE) end
                end
            end
        end)
    end
    local function standardInventory() SCENE_MANAGER:Show("inventory") end
    local function openQuickslots()
        if not SCENE_MANAGER:IsShowing(SCENE) then return end
        local native=SCENE_MANAGER:GetScene("inventory")
        local bar=INVENTORY_MENU_BAR
        if not native or not bar or not bar.ToggleQuickslotsTab then standardInventory();return end
        local function openTab(_,state)
            if state~=SCENE_SHOWN then return end
            native:UnregisterCallback("StateChange",openTab)
            if not (KEYBOARD_QUICKSLOT_FRAGMENT and KEYBOARD_QUICKSLOT_FRAGMENT:IsShowing()) then
                bar:ToggleQuickslotsTab()
            end
            returnFromQuickslots=true
        end
        native:RegisterCallback("StateChange",openTab)
        standardInventory()
    end
    local quickslotKeys={
        alignment=KEYBIND_STRIP_ALIGN_CENTER,
        {name="Havoc Quickslots",keybind="UI_SHORTCUT_QUICK_SLOTS",ethereal=true,callback=openQuickslots}
    }
    local quickslotRegistered=false
    rawButton(gear.control,(equipWidth-38)*sz,5*sz,31*sz,29*sz,"X",toggle)
    win.equipPanel=box(win,16,82,equipWidth,gearBottom-82)
    local bagPanel=box(win,222,82,458,385+extra)
    bagPanel:SetMouseEnabled(true)
    bagPanel:SetHandler("OnMouseWheel",function(_,delta) scroll(delta) end)
    label(win,26,41,rightDock and 130 or 170,28,L("HAVOC / INVENTAR"),rightDock and "ZoFontGameSmall" or "ZoFontGameBold",color.gold)
    label(win,26,89,170,26,L("AUSRÜSTUNG"),"ZoFontGameBold",color.gold)
    label(win,232,89,98,26,L("TASCHE"),"ZoFontGameBold",color.gold)
    standard=button(win,333,88,35,28,"ESO",standardInventory)
    local quick=button(win,371,88,26,28,"Q",openQuickslots)
    local craftButton=button(win,400,88,66,28,language=="en" and "Craft" or "Handwerk",function() if win.questBag and win.questBag.showing() then win.questBag.close() end;if win.craftBag then win.craftBag.open() end end)
    craftButton.text:SetFont("ZoFontGameSmall")
    quick.hit:SetHandler("OnMouseEnter",function(self) tooltipText(self,GetString(SI_INVENTORY_MODE_QUICKSLOTS)) end)
    quick.hit:SetHandler("OnMouseExit",function() ZO_Tooltips_HideTextTooltip() end)
    local questButton=button(win,468,88,44,28,"Quest",function() if win.openQuestItems then win.openQuestItems() end end)
    questButton.text:SetFont("ZoFontGameSmall")
    questButton.hit:SetHandler("OnMouseEnter",function(self) tooltipText(self,L("Questobjekte")) end)
    questButton.hit:SetHandler("OnMouseExit",function() ZO_Tooltips_HideTextTooltip() end)
    standard.hit.havocBagNative=true
    standard.text:SetFont("ZoFontGameSmall")
    win.used=label(win,514,89,156,26,"","ZoFontGameSmall",color.dim,TEXT_ALIGN_RIGHT)
    -- Havoc's paper-doll layout, based on the user's own sketch. Each native slot appears once.
    local e={
        {EQUIP_SLOT_HEAD,L("Kopf"),.5,0},
        {EQUIP_SLOT_SHOULDERS,L("Schulter"),.18,1},{EQUIP_SLOT_NECK,L("Hals"),.82,1},
        {EQUIP_SLOT_CHEST,L("Brust"),.5,1},{EQUIP_SLOT_WAIST,L("Taille"),.5,2},{EQUIP_SLOT_HAND,L("Handschuh"),.18,2},
        {EQUIP_SLOT_RING1,"Ring 1",.82,2},{EQUIP_SLOT_LEGS,L("Beine"),.5,3},{EQUIP_SLOT_RING2,"Ring 2",.82,3},
        {EQUIP_SLOT_COSTUME,L("Verkleidung"),.18,4},{EQUIP_SLOT_FEET,L("Füße"),.5,4},
        {EQUIP_SLOT_MAIN_HAND,L("Waffe"),.18,5},{EQUIP_SLOT_OFF_HAND,L("Nebenhand"),.5,5},{EQUIP_SLOT_POISON,L("Gift"),.82,5},
        {EQUIP_SLOT_BACKUP_MAIN,L("Reserve 1"),.18,6},{EQUIP_SLOT_BACKUP_OFF,L("Reserve 2"),.5,6},{EQUIP_SLOT_BACKUP_POISON,L("Gift"),.82,6}
    }
    local dividerY=122+5*gearStep-34
    rawBox(gear.control,10*sz,(dividerY-1)*sz,(equipWidth-20)*sz,1*sz,color.gold,color.gold):SetMouseEnabled(false)
    rawLabel(gear.control,10*sz,(dividerY+1)*sz,(equipWidth-20)*sz,17*sz,L("Waffen"),"ZoFontGameSmall",color.gold,TEXT_ALIGN_CENTER):SetMouseEnabled(false)
    local captionW=math.min(91,equipWidth*.31)
    for _,v in ipairs(e) do
        local cx=equipWidth*.5+(v[3]-.5)*math.min(equipWidth,218)
        local y=122+v[4]*gearStep+(v[4]>=5 and 19 or 0)-34
        local cell=rawCell(gear.control,(cx-gearCell/2)*sz,y*sz,gearCell*sz,gearCell*sz)
        cell.wornSlot=v[1]
        cell.emptyEquipIcon=rawControl(CT_TEXTURE,cell,2,2,gearCell*sz-4,gearCell*sz-4)
        cell.emptyEquipIcon:SetTexture(ZO_Character_GetEmptyEquipSlotTexture(v[1]))
        cell.emptyEquipIcon:SetColor(.75,.75,.75,.77)
        cell.emptyEquipIcon:SetMouseEnabled(false)
        cell.emptyEquipIcon:SetHidden(true)
        cell.slotName=v[2]
        cell.chargeOnly=v[1]==EQUIP_SLOT_MAIN_HAND or v[1]==EQUIP_SLOT_OFF_HAND or v[1]==EQUIP_SLOT_BACKUP_MAIN or v[1]==EQUIP_SLOT_BACKUP_OFF
        cell.slotLabel=rawLabel(gear.control,(cx-captionW/2)*sz,(y+gearCell)*sz,captionW*sz,16*sz,cell.chargeOnly and "" or cell.slotName,"ZoFontGameSmall",color.dim,TEXT_ALIGN_CENTER)
        cell.slotLabel:SetMouseEnabled(false)
        equipped[#equipped+1]={cell=cell,slot=v[1]}
    end
    local editBack=box(win,232,120,184,26,color.bg,color.line)
    local stackAll=button(win,420,120,68,26,L("Stapeln"),function()
        if not SCENE_MANAGER:IsShowing(SCENE) or (IsUnitInCombat and IsUnitInCombat("player")) then return end
        if not requestEquipAction("StackBag",BAG_BACKPACK) then say(L("Stapeln ist hier nicht verfuegbar.")) end
    end)
    stackAll.text:SetFont("ZoFontGameSmall")
    stackAll.hit:SetHandler("OnMouseEnter",function(self) tooltipText(self,GetString(SI_ITEM_ACTION_STACK_ALL)) end)
    stackAll.hit:SetHandler("OnMouseExit",function() ZO_Tooltips_HideTextTooltip() end)
    local ed=WM:CreateControlFromVirtual(A.."Search",editBack,"ZO_DefaultEditForBackdrop")
    ed:SetAnchor(TOPLEFT,editBack,TOPLEFT,8,2);ed:SetAnchor(BOTTOMRIGHT,editBack,BOTTOMRIGHT,-8,-2)
    if ed.SetDefaultText then ed:SetDefaultText(L("Suchen …")) end
    ed:SetHandler("OnTextChanged",function(self)
        query=low((self:GetText() or ""):match("^%s*(.-)%s*$"));page=0;rebuild()
    end)
    ed:SetHandler("OnEscape",function(self) self:LoseFocus() end)
    local sort
    sort=button(win,494,120,176,26,order[sv.sort],function()
        sv.sort=sv.sort%#order+1;sort.text:SetText(L(order[sv.sort]));page=0;rebuild()
    end)
    local tabX=232
    local tabW={39,57,63,70,69,65,66}
    for i,v in ipairs(categories) do
        local idx=i
        tabs[i]=button(win,tabX,151,tabW[i],24,v,function() filter=categories[idx];page=0;rebuild() end)
        tabs[i].text:SetFont("ZoFontGameSmall")
        tabX=tabX+tabW[i]+1
    end
    for j=0,rows-1 do for i=0,cols-1 do
        local cell=makeCell(win,232+i*step+(step-gridCell)/2,180+j*gridStep,gridCell,gridCell,scroll)
        local d=math.min(23,cell:GetWidth()*.65)
        cell.capacityLock=rawControl(CT_TEXTURE,cell,(cell:GetWidth()-d)/2,(cell:GetHeight()-d)/2,d,d)
        cell.capacityLock:SetTexture(ZO_KEYBOARD_LOCKED_ICON or "EsoUI/Art/Inventory/inventory_locked_icon.dds")
        cell.capacityLock:SetColor(.54,.54,.58,.9)
        cell.capacityLock:SetMouseEnabled(false)
        cell.capacityLock:SetHidden(true)
        cells[#cells+1]=cell
    end end
    win.noItems=label(win,244,260,410,50,L("Keine Items für diesen Filter"),"ZoFontGameBold",color.dim,TEXT_ALIGN_CENTER)
    win.page=label(win,284,441,336,23,"","ZoFontGameSmall",color.dim,TEXT_ALIGN_CENTER)
    win.detailFrame=rawBox(pane,0,0,detailW,detailH,color.bg,color.gold)
    win.detailFrame:SetEdgeTexture("",1,1,math.max(2,math.floor(3*sz+.5)),0)
    win.detailFrame:SetMouseEnabled(false)
    rawLabel(pane,16,7,detailW-32,25,L("GEGENSTANDSDETAILS"),"ZoFontGameBold",color.gold)
    win.detailMode=rawLabel(pane,16,33,detailW-32,22,"","ZoFontGameSmall",color.dim)
    win.compare=rawButton(pane,detailW-136,30,120,24,L("Vergleich"),function() end)
    win.compare.text:SetFont("ZoFontGameSmall")
    win.compare:SetHidden(true)
    do
        -- Comparison layout is read-only and uses ESO's actual equipped slots.
        local columnW=math.min(detailW,math.max(210,math.floor((GuiRoot:GetWidth()-detailW-40)/2)))
        local compareH=math.min(detailH,GuiRoot:GetHeight()-62)
        local comparisonPanel=panel("Comparison",0,detailPanel.currentY,columnW,compareH)
        local container=comparisonPanel.control
        container:SetDrawLayer(DL_OVERLAY);container:SetHidden(true)
        local views={}
        local close
        local closeButton
        for i=1,2 do
            local frame=rawControl(CT_CONTROL,container,(i-1)*(columnW+8),0,columnW,compareH)
            local border=rawBox(frame,0,0,columnW,compareH,color.bg,color.gold)
            border:SetMouseEnabled(false)
            rawLabel(frame,14,7,columnW-50,25,language=="en" and "EQUIPPED" or "AUSGERÜSTET","ZoFontGameBold",{.52,1,.55,1})
            local slotLabel=rawLabel(frame,14,32,columnW-28,22,"","ZoFontGameSmall",color.gold)
            local scroll=WM:CreateControlFromVirtual(A.."ComparisonScroll"..i,frame,"ZO_ScrollContainer")
            place(scroll,frame,10,57,columnW-20,compareH-101)
            local inner=scroll.scroll or (scroll.GetNamedChild and scroll:GetNamedChild("Scroll"))
            local child=inner and inner.GetNamedChild and inner:GetNamedChild("Child")
            if not child and scroll.GetNamedChild then child=scroll:GetNamedChild("ScrollChild") end
            if not child then child=rawControl(CT_CONTROL,frame,10,57,columnW-20,compareH-101) end
            local price=rawLabel(frame,14,compareH-37,columnW-28,24,"","ZoFontGameSmall",color.gold)
            views[i]={frame=frame,border=border,slotLabel=slotLabel,scroll=scroll,child=child,width=columnW-42,nodes={},price=price}
        end
        -- The comparison is anchored to the main details window rather than independently moved.
        -- Selecting the same item again closes its comparison.
        -- Only the main details panel stores a position.
        local comparisonActive=false
        local function clear()
            comparisonActive=false;container:SetHidden(true)
            detailPanel.compareReserve=nil
        end
        close=clear;win.clearComparison=clear
        local function slotsFor(item)
            if not item or item.bag~=BAG_BACKPACK or not GetItemEquipType then return end
            if GetItemActorCategory and GAMEPLAY_ACTOR_CATEGORY_PLAYER and GetItemActorCategory(item.bag,item.slot)~=GAMEPLAY_ACTOR_CATEGORY_PLAYER then return end
            local a,b
            local t=GetItemEquipType(item.bag,item.slot)
            if t==EQUIP_TYPE_ONE_HAND then
                local pair=GetActiveWeaponPairInfo and GetActiveWeaponPairInfo()
                if pair==ACTIVE_WEAPON_PAIR_BACKUP then a,b=EQUIP_SLOT_BACKUP_MAIN,EQUIP_SLOT_BACKUP_OFF
                else a,b=EQUIP_SLOT_MAIN_HAND,EQUIP_SLOT_OFF_HAND end
            elseif t==EQUIP_TYPE_RING then a,b=EQUIP_SLOT_RING1,EQUIP_SLOT_RING2
            elseif GetItemLinkComparisonEquipSlots then a,b=GetItemLinkComparisonEquipSlots(item.link) end
            if a==EQUIP_SLOT_NONE then a=nil end
            if b==EQUIP_SLOT_NONE or b==a then b=nil end
            return a,b
        end
        local function refreshComparison(item)
            if not item or not pinned or not same(item,pinned) then clear();return end
            comparisonActive=true
            local a,b=slotsFor(item)
            if a==nil then clear();return end
            local wanted=b and 2 or 1
            local totalW=columnW*wanted+8*(wanted-1)
            local resized=comparisonPanel.w~=totalW
            comparisonPanel.w=totalW;container:SetWidth(totalW)
            detailPanel.compareReserve=totalW+8
            if (detailPanel.currentX or 0)<detailPanel.compareReserve then
                position(detailPanel,detailPanel.compareReserve,detailPanel.currentY or 62,false,true)
            end
            container:ClearAnchors()
            container:SetAnchor(TOPRIGHT,pane,TOPLEFT,-8,0)
            container:SetHidden(false)
            for i=1,2 do
                local v=views[i];local slot=i==1 and a or b
                if slot==nil then v.frame:SetHidden(true) else
                    v.frame:SetHidden(false)
                    local slotName=""
                    for _,e in ipairs(equipped) do if e.slot==slot then slotName=L(e.cell.slotName);break end end
                    local worn=readSlot(BAG_WORN,slot)
                    v.slotLabel:SetText(slotName..(not worn and (language=="en" and " | Empty" or " | Nicht belegt") or ""))
                    if worn then
                        local r,g,b=drawQuality(worn);v.border:SetEdgeColor(r,g,b,1)
                        drawFullDetails(worn,v)
                    else
                        v.border:SetEdgeColor(rgba(color.gold))
                        drawFullDetails(nil,v)
                    end
                end
            end
        end
        win.refreshComparison=refreshComparison
        win.resizeComparison=function(h)
            compareH=h;comparisonPanel.h=h;container:SetHeight(h)
            for _,v in ipairs(views) do
                v.frame:SetHeight(h);v.border:SetHeight(h)
                place(v.scroll,v.frame,10,57,columnW-20,h-101)
                if v.child:GetParent()==v.frame then place(v.child,v.frame,10,57,columnW-20,h-101) end
                place(v.price,v.frame,14,h-37,columnW-28,24)
                if ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(v.scroll) end
            end
        end
    end
    local scroller=WM:CreateControlFromVirtual(A.."ItemDetailsScroll",pane,"ZO_ScrollContainer")
    place(scroller,pane,10,57,detailW-20,detailH-154)
    local scrollControl=scroller.scroll or (scroller.GetNamedChild and scroller:GetNamedChild("Scroll"))
    local body=scrollControl and scrollControl.GetNamedChild and scrollControl:GetNamedChild("Child")
    if not body and scroller.GetNamedChild then body=scroller:GetNamedChild("ScrollChild") end
    if not body then body=rawControl(CT_CONTROL,pane,10,57,detailW-20,detailH-154) end
    local price=rawLabel(pane,16,detailH-38,detailW-32,27,"","ZoFontGameBold",color.gold)
    local detailSeparator=rawBox(pane,16,detailH-49,detailW-32,1,color.line,color.line)
    detailSeparator:SetMouseEnabled(false)
    win.description={scroll=scroller,child=body,width=detailW-42,nodes={},price=price}
    win.guard=rawButton(pane,16,detailH-89,169,32,L("Gegenstand schützen"),function() protectMenu(pinned or hovered,win.guard) end)
    win.primary=rawButton(pane,192,detailH-89,106,32,L("Ausrüsten"),function() if pinned then primaryAction(pinned,win.primary) end end)
    win.action=rawButton(pane,305,detailH-89,129,32,L("Aktionen"),function() if pinned then nativeActions(pinned,win.action) end end)
    do
        local grip=rawBox(pane,8,detailH-12,detailW-16,9,{.15,.12,.08,.8},color.gold)
        grip:SetMouseEnabled(true)
        local resizeStart
        local function resizeDetail(newHeight)
            local maxH=math.max(425,GuiRoot:GetHeight()-(pane:GetTop() or 0)-8)
            local h=math.floor(math.max(425,math.min(maxH,newHeight))+.5)
            if h==detailH then return end
            detailH=h;detailPanel.h=h
            if win.resizeComparison then win.resizeComparison(h) end
            pane:SetHeight(h);win.detailFrame:SetHeight(h)
            place(scroller,pane,10,57,detailW-20,h-154)
            if body:GetParent()==pane then place(body,pane,10,57,detailW-20,h-154) end
            place(price,pane,16,h-41,detailW-32,27)
            place(detailSeparator,pane,16,h-49,detailW-32,1)
            place(win.guard,pane,16,h-89,169,32)
            place(win.primary,pane,192,h-89,106,32)
            place(win.action,pane,305,h-89,129,32)
            place(grip,pane,8,h-12,detailW-16,9)
            if ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(scroller) end
        end
        local function stopResize()
            if not resizeStart then return end
            resizeStart=nil
            grip:SetHandler("OnUpdate",nil)
            sv.detailHeight=detailH
        end
        win.stopDetailResize=stopResize
        grip:SetHandler("OnMouseDown",function(_,key)
            if key~=MOUSE_BUTTON_INDEX_LEFT or not GetUIMousePosition then return end
            stopWindowDrag()
            local _,my=GetUIMousePosition()
            resizeStart={y=my,h=detailH}
            grip:SetHandler("OnUpdate",function()
                local _,y=GetUIMousePosition()
                if resizeStart and y then resizeDetail(resizeStart.h+y-resizeStart.y) end
            end)
        end)
        grip:SetHandler("OnMouseUp",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopResize() end end)
        if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A.."DetailResize",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopResize() end end) end
        grip:SetHandler("OnMouseEnter",function(self) tooltipText(self,language=="en" and "Drag to resize item details" or "Ziehen: Höhe der Gegenstandsdetails ändern") end)
        grip:SetHandler("OnMouseExit",function() ZO_Tooltips_HideTextTooltip() end)
    end
    local wallet={rows={},page=1}
    win.wallet=wallet
    box(win,222,473,458,61+walletRows*23,color.bg,color.line):SetMouseEnabled(false)
    label(win,232,480,220,24,L("WÄHRUNGEN"),"ZoFontGameBold",color.gold)
    wallet.prev=button(win,533,480,33,23,"<",function() wallet.page=wallet.page-1;drawWallet() end)
    wallet.count=label(win,571,480,55,23,"","ZoFontGameSmall",color.dim,TEXT_ALIGN_CENTER)
    wallet.next=button(win,633,480,33,23,">",function() wallet.page=wallet.page+1;drawWallet() end)
    for i=1,walletRows do
        local y=509+(i-1)*23
        local line=box(win,230,y,442,22,color.tile,color.line)
        line:SetMouseEnabled(true)
        line:SetHandler("OnMouseWheel",function(_,delta) wallet.page=wallet.page+(delta<0 and 1 or -1);drawWallet() end)
        local icon=control(CT_TEXTURE,win,239,y+3,16,16)
        local name=label(win,261,y,285,22,"","ZoFontGameSmall",color.text)
        local value=label(win,552,y,106,22,"","ZoFontGameSmall",color.gold,TEXT_ALIGN_RIGHT)
        icon:SetMouseEnabled(false);name:SetMouseEnabled(false);value:SetMouseEnabled(false)
        wallet.rows[i]={icon=icon,name=name,value=value}
    end
    button(win,16,477,equipWidth,29,L("HUD verschieben"),function()
        sv.hidden=false;hud.moving=not hud.moving;updateHud()
        say(hud.moving and L("Währungen mit der Maus ziehen. Zum Sperren erneut klicken.") or L("Position gespeichert."))
    end)
    local combat
    combat=button(win,16,512,equipWidth,29,sv.combat and L("Im Kampf zeigen") or L("Im Kampf ausblenden"),function()
        sv.combat=not sv.combat;combat.text:SetText(sv.combat and L("Im Kampf zeigen") or L("Im Kampf ausblenden"));updateHud()
    end)
    button(win,16,547,equipWidth,29,language=="en" and "Language: English / DE" or "Sprache: Deutsch / EN",function()
        changeLanguage(language=="en" and "de" or "en")
    end)
    -- Separate title-only drag handles. Item cells keep their existing controls.
    handle(gear,10*sz,6*sz,(equipWidth-56)*sz,29*sz)
    handle(gear,10*sz,55*sz,170*sz,26*sz)
    local bagGrip=handle(bag,10*sz,7*sz,98*sz,26*sz)
    bagGrip:SetHandler("OnMouseWheel",function(_,delta)
        if delta==0 or dragging or picked or GetCursorContentType()~=MOUSE_CONTENT_EMPTY then return end
        local nextScale=math.floor(bag.scale*20+.5)/20+(delta>0 and .05 or -.05)
        local applied=resizeBag(nextScale,true)
        tooltipText(bagGrip,L("Taschengröße: ")..math.floor(applied*100+.5).."% · "..L("Mausrad: Taschengröße ändern"))
    end)
    bagGrip:SetHandler("OnMouseEnter",function(self) tooltipText(self,L("Fenster verschieben: Linke Maustaste halten").." · "..L("Mausrad: Taschengröße ändern")) end)
    local cashGrip=handle(cash,10*sz,7*sz,220*sz,24*sz)
    cashGrip:SetHandler("OnMouseWheel",function(_,delta)
        if delta==0 or dragging or picked or GetCursorContentType()~=MOUSE_CONTENT_EMPTY then return end
        local nextScale=math.floor(cash.scale*20+.5)/20+(delta>0 and .05 or -.05)
        local applied=resizeWallet(nextScale,true)
        tooltipText(cashGrip,L("Währungsgröße: ")..math.floor(applied*100+.5).."% · "..L("Mausrad: Währungsgröße ändern"))
    end)
    cashGrip:SetHandler("OnMouseEnter",function(self) tooltipText(self,L("Fenster verschieben: Linke Maustaste halten").." · "..L("Mausrad: Währungsgröße ändern")) end)
    handle(detailPanel,12,5,detailW-24,28)
    local craftReturn=WM:CreateTopLevelWindow(A.."NativeCraftReturn")
    craftReturn:SetDimensions(162*sz,34*sz)
    craftReturn:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,24,105)
    craftReturn:SetDrawLayer(DL_OVERLAY);craftReturn:SetMouseEnabled(false);craftReturn:SetHidden(true)
    rawButton(craftReturn,0,0,162*sz,34*sz,language=="en" and "Back to Havoc" or "Zurück zu Havoc",function() SCENE_MANAGER:Show(SCENE) end)
    local returnScene=SCENE_MANAGER:GetScene("inventory")
    if returnScene then
        returnScene:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_HIDING or state==SCENE_HIDDEN then
                if not craftReturn:IsHidden() then
                    craftReturn:SetHidden(true)
                    local main=MAIN_MENU_KEYBOARD
                    local category=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
                    if category and sv.openWithI and main.SetLastSceneName then main:SetLastSceneName(category,SCENE) end
                end
            end
        end)
    end
    local function openNativeInventoryMode(mode)
        local native=SCENE_MANAGER:GetScene("inventory")
        local bar=INVENTORY_MENU_BAR
        if native and bar and bar.modeBar and mode then
            local function selectCraft(_,state)
                if state~=SCENE_SHOWN then return end
                native:UnregisterCallback("StateChange",selectCraft)
                bar.modeBar:SelectFragment(mode)
                craftReturn:SetHidden(false)
            end
            native:RegisterCallback("StateChange",selectCraft)
        end
        standardInventory()
    end
    win.questBag=createQuestBagView(bag.control,bag.w,bag.h,sz,bagNormal,bagGrip,function() openNativeInventoryMode(SI_INVENTORY_MODE_QUEST_ITEMS) end,function() rebuild() end)
    win.openQuestItems=function()
        if win.craftBag and win.craftBag.showing() then win.craftBag.close() end
        win.questBag.open()
    end
    win.craftBag=createCraftBagView(bag.control,bag.w,bag.h,sz,bagNormal,bagGrip,function() openNativeInventoryMode(SI_INVENTORY_MODE_CRAFT_BAG) end,function() rebuild() end)
    if EVENT_GLOBAL_MOUSE_UP and MouseIsOver and GetUIMousePosition then
        local ghost=WM:CreateControl(A.."DragIcon",win,CT_TEXTURE)
        ghost:SetDimensions(38,38);ghost:SetMouseEnabled(false);ghost:SetDrawLayer(DL_OVERLAY)
        if ghost.SetDrawTier and DT_HIGH then ghost:SetDrawTier(DT_HIGH) end
        ghost:SetHandler("OnUpdate",moveDragIcon)
        ghost:SetHidden(true);win.dragIcon=ghost
        EM:RegisterForEvent(A.."Drag",EVENT_GLOBAL_MOUSE_UP,completeDrag)
    end
    scene=ZO_Scene:New(SCENE,SCENE_MANAGER)
    local frag=ZO_SimpleSceneFragment:New(win)
    scene:AddFragment(frag)
    if FRAGMENT_GROUP and FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW and scene.AddFragmentGroup then
        scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    elseif MOUSE_UI_MODE_FRAGMENT then scene:AddFragment(MOUSE_UI_MODE_FRAGMENT) end
    -- Associate this custom inventory scene with the normal keyboard main menu.
    local main=MAIN_MENU_KEYBOARD or (SYSTEMS and SYSTEMS.GetObject and SYSTEMS:GetObject("mainMenu"))
    local category=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
    if main and category and type(main.AddRawScene)=="function" then
        main:AddRawScene(SCENE,MENU_CATEGORY_INVENTORY,category)
    elseif main and main.categoryBarFragment then
        scene:AddFragment(main.categoryBarFragment)
    end
    if KEYBIND_STRIP_FRAGMENT and (not scene.HasFragment or not scene:HasFragment(KEYBIND_STRIP_FRAGMENT)) then scene:AddFragment(KEYBIND_STRIP_FRAGMENT) end
    scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING then
            if KEYBIND_STRIP and not quickslotRegistered then KEYBIND_STRIP:AddKeybindButtonGroup(quickslotKeys);quickslotRegistered=true end
            if sv.openWithI and main and category and main.SetLastSceneName then main:SetLastSceneName(category,SCENE) end
            ensureMouse();page=0;pinned=nil;hovered=nil;win.positionDetailPane();rebuild();moneyTick(false)
        elseif state==SCENE_HIDING or state==SCENE_HIDDEN then
            if KEYBIND_STRIP and quickslotRegistered then KEYBIND_STRIP:RemoveKeybindButtonGroup(quickslotKeys);quickslotRegistered=false end
            if win.clearComparison then win.clearComparison() end
            if win.questBag then win.questBag.close() end
            if win.craftBag then win.craftBag.close() end
            stopWindowDrag();if win.stopDetailResize then win.stopDetailResize() end;hud.moving=false;clearDrag()
            ed:LoseFocus(); updateHud()
        end
    end)
end
local function anchorHud()
    hud:ClearAnchors()
    if sv.x and sv.y then hud:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,sv.x,sv.y)
    else hud:SetAnchor(BOTTOMRIGHT,GuiRoot,BOTTOMRIGHT,-38,-180) end
end
updateHud=function()
    local inv=SCENE_MANAGER:IsShowing(SCENE)
    local normal=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local fight=sv.combat and IsUnitInCombat and IsUnitInCombat("player")
    local move=hud.moving and inv
    hud:SetMouseEnabled(move and true or false);hud:SetMovable(move and true or false)
    hud:SetHidden(not (move or (normal and not sv.hidden and not fight)))
    moneyTick(true, true)
    if inv then
        for _,entry in ipairs(equipped) do updateCellPercent(entry.cell,entry.cell.item) end
    end
end
local function createHud()
    hud=WM:CreateTopLevelWindow(A.."GoldHUD")
    hud:SetDimensions(275,56); hud:SetDrawLayer(DL_OVERLAY);hud:SetClampedToScreen(true)
    anchorHud()
    hudRows={}
    local names={ "Gold", L("Allianzpunkte") }
    local glyph={ "●", "◆" }
    local types={ CURT_MONEY, CURT_ALLIANCE_POINTS }
    local tints={ color.gold, {.68,.81,1,1} }
    for i=1,2 do
        local y=(i-1)*25
        label(hud,1,y,18,24,glyph[i],"ZoFontGameBold",tints[i])
        label(hud,21,y,120,24,names[i],"ZoFontGameBold",tints[i])
        local val=label(hud,138,y,77,24,"","ZoFontGameBold",color.text,TEXT_ALIGN_RIGHT)
        local delta=label(hud,220,y,55,24,"","ZoFontGameSmall",{.67,.96,.63,1})
        hudRows[i]={kind=types[i],val=val,delta=delta}
        if TEXT_STYLE_SHADOW and val.SetStyle then
            val:SetStyle(TEXT_STYLE_SHADOW)
            delta:SetStyle(TEXT_STYLE_SHADOW)
        end
    end
    hud:SetHandler("OnMoveStop",function(self) sv.x=self:GetLeft();sv.y=self:GetTop() end)
    hud:SetMouseEnabled(false); hud:SetMovable(false); hud:SetHidden(true)
end
toggle=function()
    if SCENE_MANAGER:IsShowing(SCENE) then SCENE_MANAGER:Hide(SCENE)
    else ensureMouse();SCENE_MANAGER:Show(SCENE) end
end
function addon.Toggle() if scene then toggle() end end
local function refreshIfOpen()
    if not SCENE_MANAGER:IsShowing(SCENE) then return end
    EM:UnregisterForUpdate(A.."Refresh")
    EM:RegisterForUpdate(A.."Refresh",85,function()
        EM:UnregisterForUpdate(A.."Refresh")
        if SCENE_MANAGER:IsShowing(SCENE) then rebuild() end
    end)
end

local function refreshCraftBagIfOpen()
    if not SCENE_MANAGER:IsShowing(SCENE) or not win.craftBag or not win.craftBag.showing() then return end
    EM:UnregisterForUpdate(A.."CraftBagRefresh")
    EM:RegisterForUpdate(A.."CraftBagRefresh",85,function()
        EM:UnregisterForUpdate(A.."CraftBagRefresh")
        if SCENE_MANAGER:IsShowing(SCENE) and win.craftBag.showing() then win.craftBag.refresh() end
    end)
end

local function createVendorGrid()
    local store=SCENE_MANAGER:GetScene("store")
    if not store or not store.RegisterCallback or not ZO_ScrollList_GetDataList then return end
    local W,H=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    if W<800 or H<560 then return end
    local w=math.min(598,math.floor(W*.55))
    local goldIcon=zo_iconFormat(ZO_Currency_GetPlatformCurrencyIcon(CURT_MONEY),11,11); local rowStep=90
    local rows=math.max(2,math.min(9,math.floor((H*.73-236)/rowStep)))
    local footer=38+rows*rowStep
    local h=footer+188
    local panel=WM:CreateTopLevelWindow(A.."VendorGrid")
    panel:SetDimensions(w,h);panel:SetDrawLayer(DL_OVERLAY);panel:SetMouseEnabled(false);panel:SetHidden(true)
    local mode,folded,page,selected=nil,false,0,nil
    local hiddenList,originalHidden,hiddenBackdrop,originalAlpha,hadVendorAnchor
    local cells,visible={},{}
    local section=box(panel,0,0,w,h,color.bg,color.gold)
    section:SetMouseEnabled(false)
    local title=label(section,13,6,w-150,30,L("HÄNDLER"),"ZoFontGameBold",color.gold)
    local body=box(section,11,77,w-22,h-91,color.bg,color.line)
    body:SetMouseEnabled(false)
    local help=label(body,9,2,w-40,25,"","ZoFontGameSmall",color.dim)
    local pageLabel=label(body,79,footer,w-186,31,"","ZoFontGameSmall",color.dim,TEXT_ALIGN_CENTER)
    local itemLabel=label(body,9,footer+42,w-43,27,"","ZoFontGameBold",color.text)
    local hint=label(body,9,footer+69,w-173,27,"","ZoFontGameSmall",color.dim)
    local refresh,act
    local fold=button(section,w-125,7,112,29,L("ESO-Liste"),function() folded=not folded;selected=nil;refresh() end)
    local sellTab,buyTab,repairTab,buybackTab
    local function switch(desired)
        if not SCENE_MANAGER:IsShowing("store") or not STORE_WINDOW or not STORE_WINDOW.modeBar then return end
        local bar=STORE_WINDOW.modeBar
        if not bar.SelectFragment or not ZO_Store_IsShopping or not ZO_Store_IsShopping() then return end
        if desired=="buy" and IsStoreEmpty and IsStoreEmpty() then return end
        if desired=="repair" and (not CanStoreRepair or not CanStoreRepair()) then return end
        local descriptor=desired=="repair" and SI_STORE_MODE_REPAIR or desired=="buy" and SI_STORE_MODE_BUY or desired=="buyback" and SI_STORE_MODE_BUY_BACK or SI_STORE_MODE_SELL
        if not descriptor or mode==desired then return end
        bar:SelectFragment(descriptor)
        refresh()
    end
    local tabWidth=math.floor((w-34)/4)
    buyTab=button(section,11,39,tabWidth,29,L("Kaufen"),function() switch("buy") end)
    sellTab=button(section,15+tabWidth,39,tabWidth,29,L("Verkaufen"),function() switch("sell") end)
    buybackTab=button(section,19+tabWidth*2,39,tabWidth,29,L("Rückkauf"),function() switch("buyback") end)
    repairTab=button(section,23+tabWidth*3,39,tabWidth,29,L("Reparieren"),function() switch("repair") end)
    buybackTab.hit.havocVendorTab="buyback"
    repairTab.hit.havocVendorTab="repair"
    buyTab.hit.havocVendorTab="buy";sellTab.hit.havocVendorTab="sell";fold.hit.havocVendorFold=true
    local prev=button(body,8,footer+1,54,30,"<",function() page=page-1;refresh() end)
    local nextPage=button(body,w-84,footer+1,54,30,">",function() page=page+1;refresh() end)
    local buy=button(body,w-161,footer+66,127,30,L("Kaufen …"),function() if selected then act(selected,nil) end end)
    local columns=math.floor((w-34)/68)
    local perPage=columns*rows
    local function phase()
        if not SCENE_MANAGER:IsShowing("store") or not STORE_WINDOW or not ZO_Store_IsShopping or not ZO_Store_IsShopping() then return end
        if not STORE_WINDOW.GetWindowMode or STORE_WINDOW:GetWindowMode()~=ZO_STORE_WINDOW_MODE_NORMAL then return end
        if REPAIR_FRAGMENT and REPAIR_FRAGMENT.IsShowing and REPAIR_FRAGMENT:IsShowing() then return "repair" end
        if BUY_BACK_FRAGMENT and BUY_BACK_FRAGMENT:IsShowing() and BUY_BACK_WINDOW and BUY_BACK_WINDOW.list then return "buyback" end
        if STORE_FRAGMENT and STORE_FRAGMENT.IsShowing and STORE_FRAGMENT:IsShowing() then return "buy" end
        if BACKPACK_STORE_LAYOUT_FRAGMENT and BACKPACK_STORE_LAYOUT_FRAGMENT.IsShowing and BACKPACK_STORE_LAYOUT_FRAGMENT:IsShowing()
                and INVENTORY_FRAGMENT and INVENTORY_FRAGMENT.IsShowing and INVENTORY_FRAGMENT:IsShowing() then return "sell" end
    end
    local function listFor(kind)
        if kind=="repair" then return nil end
        if kind=="buy" then return STORE_WINDOW and STORE_WINDOW.list end
        if kind=="buyback" then return BUY_BACK_WINDOW and BUY_BACK_WINDOW.list end
        local inv=PLAYER_INVENTORY and PLAYER_INVENTORY.inventories and PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK]
        return inv and inv.listView
    end
    local function showNativeList(list)
        if hiddenList==list then return end
        if hiddenList then hiddenList:SetHidden(originalHidden) end
        hiddenList=nil;originalHidden=nil
        if list and list.IsHidden and list.SetHidden then
            originalHidden=list:IsHidden()
            list:SetHidden(true)
            hiddenList=list
        end
    end
    local function showBackdrop(hide)
        local bg=hide and ZO_SharedRightPanelBackground
        if hiddenBackdrop and hiddenBackdrop~=bg then
            hiddenBackdrop:SetAlpha(originalAlpha)
            hiddenBackdrop=nil;originalAlpha=nil
        end
        if not hiddenBackdrop and bg and bg.GetAlpha and bg.SetAlpha then
            hiddenBackdrop=bg;originalAlpha=bg:GetAlpha()
        end
        if hiddenBackdrop and hiddenBackdrop:GetAlpha()~=0 then hiddenBackdrop:SetAlpha(0) end
    end
    local function dataList(kind)
        local list=listFor(kind)
        return list and ZO_ScrollList_GetDataList(list) or {}
    end
    local function unique(bag,slot)
        if GetItemUniqueId and Id64ToString then return Id64ToString(GetItemUniqueId(bag,slot)) end
    end
    local function saleItem(d)
        if not d or d.bagId~=BAG_BACKPACK or type(d.slotIndex)~="number" or not IsItemPlayerLocked then return end
        local s=d.slotIndex
        if IsItemPlayerLocked(BAG_BACKPACK,s) or (IsItemStolen and IsItemStolen(BAG_BACKPACK,s)) then return end
        local item=readSlot(BAG_BACKPACK,s)
        if not item or item.protection or item.count<=0 then return end
        local _,_,price,_,locked=GetItemInfo(BAG_BACKPACK,s)
        if locked or type(price)~="number" or price<=0 then return end
        item.id=unique(BAG_BACKPACK,s);item.price=price
        return item
    end
    local function buyItem(d)
        if not d or type(d.slotIndex)~="number" or not d.stack or d.stack<=0 or type(d.name)~="string" then return end
        return {slot=d.slotIndex,name=d.name,icon=d.icon or "",quality=d.displayQuality or d.quality,count=d.stack,price=d.stackBuyPrice,
            available=d.meetsRequirementsToBuy==true,other=(d.currencyQuantity1 or 0)>0 or (d.currencyQuantity2 or 0)>0,
            signature=table.concat({d.name,d.stack,d.stackBuyPrice or "",d.currencyType1 or "",d.currencyQuantity1 or "",d.currencyType2 or "",d.currencyQuantity2 or ""},"|")}
    end
    local function buybackItem(slot)
        if type(slot)~="number" or slot<1 or slot>GetNumBuybackItems() then return end
        local icon,name,count,price,quality,_,displayQuality=GetBuybackItemInfo(slot)
        if not count or count<=0 or type(price)~="number" or type(name)~="string" then return end
        local link=GetBuybackItemLink(slot,LINK_STYLE_DEFAULT)
        if not link or link=="" then return end
        local total=count*price
        return {slot=slot,name=name,icon=icon or "",quality=displayQuality or quality,count=count,price=total,link=link,
            available=GetCurrencyAmount(CURT_MONEY,CURRENCY_LOCATION_CHARACTER)>=total,
            signature=table.concat({link,name,count,total},"|")}
    end
    local function findCurrent(item,kind)
        if kind=="buyback" then
            local actual=buybackItem(item.slot)
            if actual and actual.signature==item.signature and actual.available then return actual end
            return
        end
        for _,raw in ipairs(dataList(kind)) do
            local d=raw.data or raw
            if d.slotIndex==item.slot then
                local actual
                if kind=="sell" then
                    actual=saleItem(d)
                    if actual and actual.id==item.id and actual.link==item.link and actual.count==item.count and actual.price==item.price then return actual end
                else
                    actual=buyItem(d)
                    if actual and actual.signature==item.signature and actual.available then return actual end
                end
            end
        end
    end
    act=function(item,hit)
        local kind=phase()
        if kind~=mode or not kind or panel:IsHidden() or folded then return end
        local actual=findCurrent(item,kind)
        if not actual then selected=nil; refresh(); return end
        if kind=="sell" and hit and ZO_Inventory_BindSlot and ZO_InventorySlot_DoPrimaryAction and SLOT_TYPE_ITEM then
            ZO_Inventory_BindSlot(hit,SLOT_TYPE_ITEM,actual.slot,actual.bag)
            hit.stackCount=actual.count
            ZO_InventorySlot_DoPrimaryAction(hit)
            selected=nil
        elseif kind=="buy" and not hit and STORE_WINDOW.OpenBuyMultiple then
            STORE_WINDOW:OpenBuyMultiple(actual.slot)
        elseif kind=="buyback" and not hit then
            selected=nil
            BuybackItem(actual.slot)
            refresh()
        end
    end
    local hoveredCell,shownTooltip,shownKey
    -- Use ESO's normal primary shortcut (E by default), only while hovering a
    -- sellable item in our visible keyboard vendor grid. The same act() path
    -- revalidates the live item identity, protection, price and stack.
    local function vendorKeyboardCell()
        if mode~="sell" or phase()~="sell" or folded or panel:IsHidden() then return end
        if IsInGamepadPreferredMode and IsInGamepadPreferredMode() then return end
        if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return end
        local cell=hoveredCell
        if cell and cell.item and not cell.hit:IsHidden() and MouseIsOver and MouseIsOver(cell.hit) then return cell end
    end
    local vendorSellKeys={
        alignment=KEYBIND_STRIP_ALIGN_CENTER,
        {
            name=function() return GetString(SI_ITEM_ACTION_SELL) end,
            keybind="UI_SHORTCUT_PRIMARY",
            order=500,
            callback=function()
                local cell=vendorKeyboardCell()
                if cell then act(cell.item,cell.hit) end
            end,
        },
    }
    local function syncVendorSellKey()
        if not KEYBIND_STRIP or not KEYBIND_STRIP.HasKeybindButtonGroup then return end
        local registered=KEYBIND_STRIP:HasKeybindButtonGroup(vendorSellKeys)
        if vendorKeyboardCell() then
            if not registered then KEYBIND_STRIP:AddKeybindButtonGroup(vendorSellKeys) end
        elseif registered then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(vendorSellKeys)
        end
    end
    local function clearVendorTooltip()
        if shownTooltip=="item" and ItemTooltip and ClearTooltip then ClearTooltip(ItemTooltip)
        elseif shownTooltip=="text" and ZO_Tooltips_HideTextTooltip then ZO_Tooltips_HideTextTooltip() end
        shownTooltip=nil;shownKey=nil
    end
    local function vendorTooltipKey(item)
        if not item then return nil end
        return table.concat({tostring(mode),tostring(item.slot),tostring(item.bag),tostring(item.id),
            tostring(item.link),tostring(item.signature),tostring(item.count),tostring(item.price)},"|")
    end
    local function showVendorTooltip(cell)
        local item=cell and cell.item
        clearVendorTooltip()
        if not item or (mode~="sell" and mode~="buy" and mode~="buyback") or folded or panel:IsHidden() then return end
        if ItemTooltip and InitializeTooltip and ClearTooltip then
            local ok,displayed=pcall(function()
                -- Anchor outside the grid so it does not cover the items.
                local left=panel:GetLeft() or 0
                if left>=W-left-w then
                    InitializeTooltip(ItemTooltip,panel,TOPRIGHT,-12,0,TOPLEFT)
                else
                    InitializeTooltip(ItemTooltip,panel,TOPLEFT,12,0,TOPRIGHT)
                end
                -- The same tooltip APIs used by ESO's original inventory/store.
                if mode=="sell" and ItemTooltip.SetBagItem and item.bag~=nil then
                    ItemTooltip:SetBagItem(item.bag,item.slot)
                    return true
                elseif mode=="buyback" and ItemTooltip.SetBuybackItem then
                    ItemTooltip:SetBuybackItem(item.slot)
                    return true
                elseif mode=="buy" and ItemTooltip.SetStoreItem then
                    ItemTooltip:SetStoreItem(item.slot)
                    return true
                end
                local link=item.link
                if mode=="buy" and GetStoreItemLink then link=GetStoreItemLink(item.slot) end
                if type(link)=="string" and link~="" and ItemTooltip.SetLink then
                    ItemTooltip:SetLink(link)
                    return true
                end
            end)
            if ok and displayed then
                shownTooltip="item";shownKey=vendorTooltipKey(item)
                return
            end
            ClearTooltip(ItemTooltip)
            -- Some entries are not regular inventory items. Use their real link if available.
            local okLink,link=pcall(function()
                return mode=="buy" and GetStoreItemLink and GetStoreItemLink(item.slot) or item.link
            end)
            if okLink and type(link)=="string" and link~="" and ItemTooltip.SetLink then
                local okFallback=pcall(function()
                    local left=panel:GetLeft() or 0
                    if left>=W-left-w then InitializeTooltip(ItemTooltip,panel,TOPRIGHT,-12,0,TOPLEFT)
                    else InitializeTooltip(ItemTooltip,panel,TOPLEFT,12,0,TOPRIGHT) end
                    ItemTooltip:SetLink(link)
                end)
                if okFallback then shownTooltip="item";shownKey=vendorTooltipKey(item);return end
                ClearTooltip(ItemTooltip)
            end
        end
        tooltipText(cell.hit,item.name)
        shownTooltip="text";shownKey=vendorTooltipKey(item)
    end
    local function stopVendorHover()
        hoveredCell=nil;clearVendorTooltip();syncVendorSellKey()
    end

    local function wheel(_,delta)
        if delta==0 or not mode or folded then return end
        page=page+(delta<0 and 1 or -1)
        refresh()
    end
    body:SetMouseEnabled(true)
    body:SetHandler("OnMouseWheel",wheel)
    for i=1,perPage do
        local tile=box(body,8+((i-1)%columns)*68,33+math.floor((i-1)/columns)*rowStep,64,84,color.tile,color.line)
        tile:SetMouseEnabled(false)
        local cell={box=tile}
        cell.icon=control(CT_TEXTURE,tile,4,4,56,56);cell.icon:SetMouseEnabled(false)
        cell.count=label(tile,3,44,55,20,"","ZoFontGameSmall",color.text,TEXT_ALIGN_RIGHT);cell.count:SetMouseEnabled(false)
        cell.price=label(tile,1,64,62,18,"","ZoFontGameSmall",color.gold,TEXT_ALIGN_CENTER);cell.price:SetMouseEnabled(false)
        cell.hit=control(CT_BUTTON,tile,0,0,64,84);cell.hit:SetMouseEnabled(true)
        cell.hit.havocVendorCell=i
        cell.hit:SetHandler("OnMouseWheel",wheel)
        cell.hit:SetHandler("OnMouseUp",function(self,which,inside)
            if inside==false or not cell.item or self:IsHidden() then return end
            if which==MOUSE_BUTTON_INDEX_RIGHT and mode=="sell" then act(cell.item,self)
            elseif which==MOUSE_BUTTON_INDEX_LEFT then selected=cell.item;refresh() end
        end)
        cell.hit:SetHandler("OnMouseEnter",function()
            hoveredCell=cell;showVendorTooltip(cell);syncVendorSellKey()
        end)
        cell.hit:SetHandler("OnMouseExit",function()
            if hoveredCell==cell then stopVendorHover() end
        end)
        cells[i]=cell
    end
    local function anchor(kind)
        local native=listFor(kind)
        local left=native and native.GetLeft and native:GetLeft()
        local top=native and native.GetTop and native:GetTop()
        local x=type(left)=="number" and left or math.floor(W*.50)
        x=math.max(12,math.min(W-w-20,x))
        local y=type(top)=="number" and top-46 or math.floor(H*.19)
        y=math.max(18,math.min(H-h-50,y))
        panel:ClearAnchors();panel:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y);hadVendorAnchor=true
    end
    refresh=function()
        local kind=phase()
        if kind~=mode then
            stopVendorHover()
            mode=kind;page=0;selected=nil
            if kind and kind~="repair" then anchor(kind) elseif kind and not hadVendorAnchor then anchor(kind) end
        end
        showNativeList(kind and not folded and listFor(kind) or nil)
        showBackdrop(kind and kind~="repair" and not folded)
        panel:SetHidden(not kind or kind=="repair")
        if not kind then stopVendorHover();return end
        local nativeRepair=kind=="repair"
        body:SetHidden(folded or nativeRepair)
        section:SetDimensions(w,(folded or nativeRepair) and 75 or h)
        fold.text:SetText(folded and L("Havoc-Raster") or L("ESO-Liste"))
        title:SetText(nativeRepair and L("REPARATUR") or kind=="sell" and L("DEINE TASCHE") or kind=="buyback" and L("RÜCKKAUF") or L("HÄNDLERWAREN"))
        sellTab:SetCenterColor(rgba(kind=="sell" and color.active or color.tile))
        buyTab:SetCenterColor(rgba(kind=="buy" and color.active or color.tile))
        buybackTab:SetCenterColor(rgba(kind=="buyback" and color.active or color.tile))
        local canBuy=not IsStoreEmpty or not IsStoreEmpty()
        buyTab.text:SetColor(rgba(canBuy and color.text or color.dim))
        buyTab.hit:SetMouseEnabled(canBuy)
        local canRepair=CanStoreRepair and CanStoreRepair()
        repairTab.hit:SetMouseEnabled(canRepair and true or false)
        repairTab.text:SetColor(rgba(canRepair and color.text or color.dim))
        repairTab:SetCenterColor(rgba(nativeRepair and color.active or color.tile))
        fold:SetHidden(nativeRepair)
        if folded or nativeRepair then stopVendorHover();return end
        visible={}
        for _,raw in ipairs(dataList(kind)) do
            local d=raw.data or raw
            local item
            if kind=="sell" then item=saleItem(d) elseif kind=="buyback" then item=buybackItem(d.slotIndex) else item=buyItem(d) end
            if item then visible[#visible+1]=item end
        end
        if kind=="sell" and sv and sv.sort==3 then
            table.sort(visible,function(a,b) if a.quality~=b.quality then return a.quality>b.quality end return a.nameKey<b.nameKey end)
        end
        local maxPage=math.max(0,math.ceil(#visible/columns)-rows)
        page=math.max(0,math.min(maxPage,page))
        for index,cell in ipairs(cells) do
            local item=visible[page*columns+index]
            cell.item=item;cell.box:SetHidden(not item)
            if item then
                cell.icon:SetTexture(item.icon)
                cell.count:SetText(item.count>1 and tostring(item.count) or "")
                local total=kind=="sell" and item.price*item.count or item.price
                local special=kind=="buy" and item.other
                cell.price:SetText(special and "Details" or total and (goldIcon..grouped(total)) or "")
                cell.price:SetHidden(not total and not special)
                cell.price:SetColor(rgba(special and color.dim or kind=="buyback" and not item.available and color.dim or color.gold))
                local r,g,b=drawQuality(item)
                cell.box:SetEdgeColor(r,g,b,1)
            end
        end
        if hoveredCell then
            if MouseIsOver and not MouseIsOver(hoveredCell.hit) then stopVendorHover()
            elseif vendorTooltipKey(hoveredCell.item)~=shownKey then showVendorTooltip(hoveredCell) end
        end
        syncVendorSellKey()
        if selected then
            local current
            for _,item in ipairs(visible) do
                if item.slot==selected.slot and item.id==selected.id and item.link==selected.link and item.signature==selected.signature and item.count==selected.count then current=item;break end
            end
            selected=current
        end
        help:SetText(kind=="sell" and L("Gold pro Stapel · E / Rechtsklick verkauft · Geschützte ausgeblendet") or kind=="buyback" and L("Gold pro Stapel · Anklicken für Rückkauf") or L("Anklicken für Details · Kaufen öffnet die ESO-Bestätigung"))
        pageLabel:SetText(#visible==0 and L(kind=="buyback" and "Keine verkauften Gegenstände zum Rückkauf" or "Keine Gegenstände") or (page*columns+1).."–"..math.min(#visible,page*columns+perPage)..L(" von ")..#visible..(maxPage>0 and L("  ·  Mausrad") or ""))
        prev:SetHidden(maxPage==0);nextPage:SetHidden(maxPage==0)
        itemLabel:SetText(selected and selected.name or "")
        hint:SetText(selected and (selected.other and L("Preis in der ESO-Bestätigung") or (selected.price and (grouped(kind=="sell" and selected.price*selected.count or selected.price).." Gold") or "")) or "")
        buy.text:SetText(kind=="buyback" and L("Zurückkaufen") or L("Kaufen ."))
        if kind=="buyback" and selected and not selected.available then hint:SetText(tostring(selected.price).." Gold - "..L("Nicht genug Gold")) end
        buy:SetHidden((kind~="buy" and kind~="buyback") or not selected or not selected.available)
    end
    store:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING or state==SCENE_SHOWN then
            EM:RegisterForUpdate(A.."VendorGrid",350,refresh)
            refresh()
        elseif state==SCENE_HIDING or state==SCENE_HIDDEN then
            stopVendorHover()
            showNativeList(nil)
            showBackdrop(false)
            EM:UnregisterForUpdate(A.."VendorGrid")
            panel:SetHidden(true);mode=nil;selected=nil
        end
    end)
end
local function createBankTheme()
    local bank=SCENE_MANAGER:GetScene("bank")
    if not bank or not bank.RegisterCallback or not ZO_ScrollList_GetDataList
        or not ZO_Inventory_BindSlot or not ZO_Inventory_SetupSlot then return end
    local function active(f) return f and f.IsShowing and f:IsShowing() end
    local function inventoryList(kind)
        local entry=PLAYER_INVENTORY and PLAYER_INVENTORY.inventories and PLAYER_INVENTORY.inventories[kind]
        return entry and entry.listView
    end
    local function currentList()
        if not SCENE_MANAGER:IsShowing("bank") then return end
        if active(BACKPACK_BANK_LAYOUT_FRAGMENT) and active(INVENTORY_FRAGMENT) then
            return inventoryList(INVENTORY_BACKPACK),"deposit",INVENTORY_BACKPACK
        elseif active(BANK_FRAGMENT) then
            return inventoryList(INVENTORY_BANK),"withdraw",INVENTORY_BANK
        end
    end
    local function clampIndex(v,max)
        return math.max(1,math.min(max,math.floor(tonumber(v) or 1)))
    end
    local qualityNames={[0]=L("Plunder"),[1]="Normal",[2]=L("Erlesen"),[3]=L("Überlegen"),[4]=L("Episch"),[5]=L("Legendär"),[6]=L("Mythisch")}
    local sortNames={L("ESO-Standard"),"Name A-Z","Name Z-A",L("Qualität ↓"),L("Qualität ↑"),L("Fachreihenfolge")}
    sv.bankCategory=clampIndex(sv.bankCategory,#categories)
    sv.bankQuality=math.max(-1,math.min(6,math.floor(tonumber(sv.bankQuality) or -1)))
    sv.bankSort=clampIndex(sv.bankSort,#sortNames)
    if type(sv.bankSearch)~="string" then sv.bankSearch="" end
    local search=low(sv.bankSearch)
    local mode,hiddenList,originalHidden
    local page,maxPage,rows,columns=0,0,1,9
    local square,gap,headerH,footerH=50,4,91,40
    local cells,visible={},{}
    local refresh, safeRefresh, hideGrid
    local failed=false
    local geometryKey
    local panel=WM:CreateTopLevelWindow(A.."BankControls")
    panel:SetDrawLayer(DL_OVERLAY);panel:SetMouseEnabled(false);panel:SetHidden(true)
    local background=box(panel,0,0,520,600,color.bg,color.gold)
    background:SetMouseEnabled(false)
    local title=label(panel,9,3,300,25,"HAVOC / BANK","ZoFontGameBold",color.gold)
    local count=label(panel,315,3,110,25,"","ZoFontGameSmall",color.dim,TEXT_ALIGN_RIGHT)
    local fold=button(panel,433,3,80,24,L("ESO-Liste"),function()
        sv.bankStyle=false
        if hideGrid then hideGrid() end
        say(L("Normale Bank. /havocbankstil öffnet Havoc wieder."))
    end)
    fold.text:SetFont("ZoFontGameSmall")
    local searchBack=box(panel,8,31,235,26,color.bg,color.line)
    local edit=WM:CreateControlFromVirtual(A.."BankSearch",searchBack,"ZO_DefaultEditForBackdrop")
    edit:SetAnchor(TOPLEFT,searchBack,TOPLEFT,8,2);edit:SetAnchor(BOTTOMRIGHT,searchBack,BOTTOMRIGHT,-8,-2)
    if edit.SetDefaultText then edit:SetDefaultText(L("Suchen ...")) end
    edit:SetText(sv.bankSearch)
    local body=control(CT_CONTROL,panel,8,headerH,500,450)
    body:SetMouseEnabled(true)
    local prev=button(panel,8,560,40,26,"<",function() page=page-rows;if safeRefresh then safeRefresh() end end)
    local nextPage=button(panel,472,560,40,26,">",function() page=page+rows;if safeRefresh then safeRefresh() end end)
    local pageLabel=label(panel,52,560,416,26,"","ZoFontGameSmall",color.dim,TEXT_ALIGN_CENTER)
    local sortButton,qualityButton
    local filterButtons={}
    local function changed() page=0;if safeRefresh then safeRefresh() end end
    local function captions()
        sortButton.text:SetText(sortNames[sv.bankSort])
        qualityButton.text:SetText(sv.bankQuality<0 and L("Qualität: Alle") or qualityNames[sv.bankQuality] or tostring(sv.bankQuality))
        for i,b in ipairs(filterButtons) do b:SetCenterColor(rgba(i==sv.bankCategory and color.active or color.tile)) end
    end
    sortButton=button(panel,250,31,132,26,"",function()
        sv.bankSort=sv.bankSort%#sortNames+1;captions();changed()
    end)
    qualityButton=button(panel,388,31,124,26,"",function()
        sv.bankQuality=sv.bankQuality>=6 and -1 or sv.bankQuality+1
        captions();changed()
    end)
    sortButton.text:SetFont("ZoFontGameSmall");qualityButton.text:SetFont("ZoFontGameSmall")
    for i,name in ipairs(categories) do
        local idx=i
        local b=button(panel,8+(i-1)*70,63,68,25,name,function()
            sv.bankCategory=idx;captions();changed()
        end)
        b.text:SetFont("ZoFontGameSmall");filterButtons[i]=b
    end
    edit:SetHandler("OnTextChanged",function(self)
        sv.bankSearch=self:GetText() or "";search=low(sv.bankSearch);changed()
    end)
    edit:SetHandler("OnEscape",function(self) self:LoseFocus() end)
    captions()
    local function wheel(_,delta)
        if delta==0 or (GetCursorContentType and GetCursorContentType()~=MOUSE_CONTENT_EMPTY) then return end
        page=page+(delta<0 and 1 or -1);if safeRefresh then safeRefresh() end
    end
    body:SetHandler("OnMouseWheel",wheel)
    local function makeBankCell(i)
        local base=A.."BankCell"..i
        local tile=WM:CreateControl(base,body,CT_CONTROL)
        tile:SetMouseEnabled(false);tile:SetDimensions(square,square)
        local back=box(tile,0,0,square,square,color.empty,color.line)
        back:SetMouseEnabled(false)
        -- This is ESO's own inventory slot template, not an emulated deposit/withdraw action.
        -- Its inherited hover, double-click, right-click, drag and keybinding handlers stay intact.
        local slot=WM:CreateControlFromVirtual(base.."Button",tile,"ZO_InventorySlot")
        slot:SetAnchorFill(tile);slot:SetMouseEnabled(false);slot:SetHidden(true)
        slot.tooltipAnchor=tile
        slot:SetHandler("OnMouseWheel",wheel)
        local lockSize=math.min(28,square*.60); local lock=control(CT_TEXTURE,tile,(square-lockSize)/2,(square-lockSize)/2,lockSize,lockSize); lock:SetDrawLayer(DL_OVERLAY); lock:ClearAnchors(); lock:SetAnchor(CENTER,tile,CENTER,0,0)
        lock:SetTexture(ZO_KEYBOARD_LOCKED_ICON or "EsoUI/Art/Inventory/inventory_locked_icon.dds")
        lock:SetMouseEnabled(false);lock:SetHidden(true)
        local cell={tile=tile,back=back,button=slot,lock=lock};cells[i]=cell
        return cell
    end
    local function clearHovered(cell)
        if cell and cell.key and MouseIsOver and MouseIsOver(cell.button)
                and ZO_InventorySlot_OnMouseExit then
            pcall(ZO_InventorySlot_OnMouseExit,cell.button)
        end
    end
    local function restoreNative()
        if hiddenList then hiddenList:SetHidden(originalHidden) end
        hiddenList=nil;originalHidden=nil
    end
    hideGrid=function()
        if not hiddenList and panel:IsHidden() then geometryKey=nil;return end
        geometryKey=nil
        for _,cell in ipairs(cells) do
            clearHovered(cell)
            cell.button:SetMouseEnabled(false);cell.button:SetHidden(true);cell.key=nil
        end
        edit:LoseFocus();panel:SetHidden(true);restoreNative();mode=nil
    end
    local function useNativeList(list)
        if hiddenList~=list then
            restoreNative()
            originalHidden=list:IsHidden()
            hiddenList=list
        end
        if not list:IsHidden() then list:SetHidden(true) end
    end
    local function fitButton(b,x,y,w,h)
        place(b,panel,x,y,w,h);place(b.text,b,2,0,w-4,h);place(b.hit,b,0,0,w,h)
    end
    local function layout(list,kind)
        local x,y,w,h=list:GetLeft(),list:GetTop(),list:GetWidth(),list:GetHeight()
        if not x or not y or not w or not h or w<340 or h<205 then return false end
        local key=table.concat({x,y,w,h,kind},"|")
        if key==geometryKey then return true end
        geometryKey=key
        panel:ClearAnchors();panel:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
        panel:SetDimensions(w,h);background:SetDimensions(w,h)
        title:SetDimensions(w-178,25)
        title:SetText(kind=="deposit" and L("HAVOC / BANK - EINLAGERN") or L("HAVOC / BANK - ABHEBEN"))
        place(count,panel,w-172,3,83,25)
        fitButton(fold,w-84,3,76,24)
        local space=w-16;local searchW=math.floor(space*.43);local sortW=math.floor(space*.28)
        place(searchBack,panel,8,31,searchW,26)
        fitButton(sortButton,12+searchW,31,sortW-4,26)
        fitButton(qualityButton,12+searchW+sortW,31,space-searchW-sortW-4,26)
        local weights={39,57,63,70,69,65,66};local sum=0
        for _,n in ipairs(weights) do sum=sum+n end
        local cursor=8
        for i,b in ipairs(filterButtons) do
            local bw=math.floor((space-12)*weights[i]/sum)
            fitButton(b,cursor,63,bw,25);cursor=cursor+bw+2
        end
        columns=w>=480 and 9 or 7
        square=math.min(60,math.floor((space-(columns-1)*gap)/columns))
        local step=square+gap
        rows=math.max(1,math.min(14,math.floor((h-headerH-footerH+gap)/step)))
        place(body,panel,8,headerH,space,rows*step-gap)
        for i=1,rows*columns do
            local cell=cells[i] or makeBankCell(i)
            place(cell.tile,body,((i-1)%columns)*step,math.floor((i-1)/columns)*step,square,square)
            cell.back:SetDimensions(square,square); local lockSize=math.min(28,square*.60); cell.lock:SetDimensions(lockSize,lockSize)
            cell.tile:SetHidden(false)
        end
        for i=rows*columns+1,#cells do
            clearHovered(cells[i]);cells[i].button:SetMouseEnabled(false);cells[i].button:SetHidden(true)
            cells[i].key=nil;cells[i].tile:SetHidden(true)
        end
        fitButton(prev,8,h-34,40,26);fitButton(nextPage,w-48,h-34,40,26)
        place(pageLabel,panel,52,h-34,w-104,26)
        return true
    end
    local function collect(list)
        local result={}
        local seen={}
        for _,raw in ipairs(ZO_ScrollList_GetDataList(list) or {}) do
            local d=type(raw)=="table" and (raw.data or raw)
            if type(d)=="table" and type(d.bagId)=="number" and type(d.slotIndex)=="number" then
                local bag,slot=d.bagId,d.slotIndex
                local id=bag..":"..slot
                if not seen[id] then
                    seen[id]=true
                    local name=d.name or GetItemName(bag,slot) or ""
                    local cat=category(d.itemType or GetItemType(bag,slot))
                    local q=tonumber(d.displayQuality or d.quality) or 0
                    local matches=sv.bankCategory==1 or (sv.bankCategory<#categories and cat==categories[sv.bankCategory])
                    if sv.bankCategory==#categories then
                        local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
                        matches=link and protection(bag,slot,link)~=nil
                    end
                    if matches and (sv.bankQuality<0 or sv.bankQuality==q) and (search=="" or low(name):find(search,1,true)) then
                        result[#result+1]={data=d,raw=raw,bag=bag,slot=slot,name=name,nameKey=low(name),quality=q}
                    end
                end
            end
        end
        local sort=sv.bankSort
        if sort>1 then table.sort(result,function(a,b)
            if (sort==4 or sort==5) and a.quality~=b.quality then
                if sort==4 then return a.quality>b.quality else return a.quality<b.quality end
            end
            if sort~=6 and a.nameKey~=b.nameKey then
                if sort==3 then return a.nameKey>b.nameKey else return a.nameKey<b.nameKey end
            end
            if a.bag~=b.bag then return a.bag<b.bag end
            return a.slot<b.slot
        end) end
        return result
    end
    local function bindCell(cell,entry,kind)
        local d=entry and entry.data
        local link=d and GetItemLink(entry.bag,entry.slot,LINK_STYLE_DEFAULT)
        if not d or not link or link=="" then
            clearHovered(cell)
            cell.button:SetMouseEnabled(false);cell.button:SetHidden(true);cell.lock:SetHidden(true)
            cell.tile.dataEntry=nil;cell.key=nil;cell.back:SetEdgeColor(rgba(color.line))
            return
        end
        local icon,num,_,usable,locked=GetItemInfo(entry.bag,entry.slot)
        if not icon or not num or num<1 then
            clearHovered(cell)
            cell.button:SetMouseEnabled(false);cell.button:SetHidden(true);cell.lock:SetHidden(true)
            cell.tile.dataEntry=nil;cell.key=nil;cell.back:SetEdgeColor(rgba(color.line))
            return
        end
        local uid=GetItemUniqueId and Id64ToString and Id64ToString(GetItemUniqueId(entry.bag,entry.slot)) or ""
        local marked=protection(entry.bag,entry.slot,link)
        local key=table.concat({kind,entry.bag,entry.slot,link,tostring(uid),num,entry.quality,tostring(locked),tostring(usable),tostring(marked)},"|")
        cell.tile.dataEntry=entry.raw.data and entry.raw or {data=d}
        if cell.key~=key then
            clearHovered(cell)
            local slotType=kind=="deposit" and SLOT_TYPE_ITEM or SLOT_TYPE_BANK_ITEM
            ZO_Inventory_BindSlot(cell.button,slotType,entry.slot,entry.bag)
            ZO_Inventory_SetupSlot(cell.button,num,icon,usable,locked)
            cell.key=key
        end
        cell.button:SetHidden(false);cell.button:SetMouseEnabled(true)
        cell.lock:SetHidden(not marked); cell.lock:SetColor(marked=="native" and .48 or .18,1,marked=="native" and .65 or .32,1)
        local r,g,b=drawQuality(entry);cell.back:SetEdgeColor(r,g,b,1)
    end
    refresh=function()
        local list,kind=currentList()
        if failed or sv.bankStyle==false or not list then hideGrid();return end
        if GetCursorContentType and GetCursorContentType()~=MOUSE_CONTENT_EMPTY and hiddenList==list then return end
        if not layout(list,kind) then hideGrid();return end
        if mode~=kind then
            for _,cell in ipairs(cells) do clearHovered(cell);cell.key=nil end
            mode=kind;page=0
        end
        visible=collect(list)
        maxPage=math.max(0,math.ceil(#visible/columns)-rows)
        page=math.max(0,math.min(maxPage,page))
        for i=1,rows*columns do bindCell(cells[i],visible[page*columns+i],kind) end
        count:SetText(tostring(#visible)..L(" Treffer"))
        pageLabel:SetText(#visible==0 and L("Keine Gegenstände") or (page*columns+1).."-"..math.min(#visible,(page+rows)*columns)..L(" von ")..#visible..L("  |  Mausrad"))
        prev:SetHidden(maxPage==0);nextPage:SetHidden(maxPage==0)
        useNativeList(list);panel:SetHidden(false)
    end
    safeRefresh=function()
        if failed then return end
        local ok,err=pcall(refresh)
        if not ok then
            failed=true;hideGrid();say(L("Havoc-Bankraster nicht verfügbar. Normale Bank bleibt aktiv. ")..tostring(err))
        end
    end
    bank:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING or state==SCENE_SHOWN then
            EM:UnregisterForUpdate(A.."BankStyle")
            EM:RegisterForUpdate(A.."BankStyle",300,safeRefresh)
            safeRefresh()
        elseif state==SCENE_HIDING or state==SCENE_HIDDEN then
            EM:UnregisterForUpdate(A.."BankStyle");hideGrid()
        end
    end)
    local pending=false
    local function bankUpdated()
        if not hiddenList or pending or not zo_callLater then return end
        pending=true
        zo_callLater(function()
            pending=false
            local list,_,kind=currentList()
            if list and hiddenList==list and kind and PLAYER_INVENTORY and PLAYER_INVENTORY.UpdateList then
                PLAYER_INVENTORY:UpdateList(kind)
                safeRefresh()
            end
        end,90)
    end
    -- ESO inventory.lua: the bank uses BAG_BANK and BAG_SUBSCRIBER_BANK;
    -- its deposit tab is backed by BAG_BACKPACK.
    for _,bag in ipairs({BAG_BACKPACK,BAG_BANK,BAG_SUBSCRIBER_BANK}) do
        local namespace=A.."BankRows"..bag
        EM:RegisterForEvent(namespace,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,bankUpdated)
        EM:AddFilterForEvent(namespace,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,bag)
    end
    EM:RegisterForEvent(A.."BankRowsAll",EVENT_INVENTORY_FULL_UPDATE,bankUpdated)
    SLASH_COMMANDS["/havocbankreset"]=function()
        sv.bankCategory=1;sv.bankQuality=-1;sv.bankSort=1;sv.bankSearch="";search=""
        edit:SetText("");captions();changed()
    end
    SLASH_COMMANDS["/havocbankstil"]=function()
        failed=false;sv.bankStyle=sv.bankStyle==false
        safeRefresh()
        say(sv.bankStyle and L("Havoc-Bankraster an.") or L("Havoc-Bankraster aus."))
    end
end


local function opened(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    sv=ZO_SavedVars:NewAccountWide(A.."Settings",1,nil,defaults)
    language=chooseLanguage(sv.language)
    if SafeAddString and SI_BINDING_NAME_HAVOC_INVENTORY then SafeAddString(SI_BINDING_NAME_HAVOC_INVENTORY,L("Havoc-Inventar öffnen"),1) end
    if not order[sv.sort] then sv.sort=1 end
    migrate();setupSales();setupHavocContextMenu();createHud();createWindow();createVendorGrid();createBankTheme()
    EM:RegisterForEvent(A.."MarkedGearProtection",EVENT_PLAYER_ACTIVATED,function()
        zo_callLater(function() syncMarkedEquipment(BAG_BACKPACK);syncMarkedEquipment(BAG_WORN) end,800)
    end)
    if EVENT_OPEN_BANK then
        EM:RegisterForEvent(A.."MarkedBankProtection",EVENT_OPEN_BANK,function()
            zo_callLater(function()
                syncMarkedEquipment(BAG_BANK)
                if BAG_SUBSCRIBER_BANK then syncMarkedEquipment(BAG_SUBSCRIBER_BANK) end
            end,500)
        end)
    end
    SLASH_COMMANDS["/havocschutz"]=function()
        syncMarkedEquipment(BAG_BACKPACK);syncMarkedEquipment(BAG_WORN)
        say("Havoc: ESO equipment lock sync")
    end
    -- The standalone journal owns these scenes when installed. Retain the old theme as fallback.
    EM:RegisterForEvent(A.."JournalFallback",EVENT_PLAYER_ACTIVATED,function()
        EM:UnregisterForEvent(A.."JournalFallback",EVENT_PLAYER_ACTIVATED)
        if not HavocTagebuchActive then createJournalTheme() end
        if not HavocSammlungenActive then createCollectionsTheme() end
        if not HavocGruppenActive then createGroupTheme() end
        if not HavocFreundeActive then createContactsTheme() end
        if not HavocGildenActive then createGuildsTheme() end
        if not HavocNachrichtenActive then createMailTheme() end
    end)

    -- Do not hook ToggleCategory: protected ESO screens such as Tamriel Tomes
    -- must be opened through the original keyboard menu without an addon call wrapper.
    local main=MAIN_MENU_KEYBOARD or (SYSTEMS and SYSTEMS.GetObject and SYSTEMS:GetObject("mainMenu"))
    local function setPreferredInventory()
        local info=main and main.categoryInfo and main.categoryInfo[MENU_CATEGORY_INVENTORY]
        if info and main.sceneInfo and main.sceneInfo[SCENE] and type(main.SetLastSceneName)=="function" then
            main:SetLastSceneName(info,sv.openWithI and SCENE or "inventory")
        end
    end
    setPreferredInventory()
    SLASH_COMMANDS["/havoclang"]=function(arg) changeLanguage(low(arg or ""):match("^%s*(.-)%s*$")) end
    SLASH_COMMANDS["/havocinv"]=toggle
    SLASH_COMMANDS["/havoctasche"]=function(arg)
        local n=tonumber(arg)
        if not n or not win or not win.resizeBag then say("/havoctasche 100 (75-135%)");return end
        local actual=win.resizeBag(n/100,true)
        say(L("Taschengröße: ")..math.floor(actual*100+.5).."%")
    end
    SLASH_COMMANDS["/havocgeld"]=function(arg)
        local n=tonumber(arg)
        if not n or not win or not win.resizeWallet then say("/havocgeld 100 (75-200%)");return end
        local actual=win.resizeWallet(n/100,true)
        say(L("Währungsgröße: ")..math.floor(actual*100+.5).."%")
    end
    SLASH_COMMANDS["/havocfensterreset"]=function() if win and win.resetPanelPositions then win.resetPanelPositions();say(L("Fensterpositionen zurueckgesetzt.")) end end
    SLASH_COMMANDS["/havocstandard"]=function() SCENE_MANAGER:Show("inventory") end
    SLASH_COMMANDS["/havocitaste"]=function() sv.openWithI=not sv.openWithI;setPreferredInventory();say(sv.openWithI and L("Inventartaste: HavocInventar") or L("Inventartaste: ESO-Standard")) end
    SLASH_COMMANDS["/havochud"]=function(arg)
        if low(arg)=="reset" then sv.x=nil;sv.y=nil;anchorHud();sv.hidden=false
        elseif low(arg)=="move" then if not SCENE_MANAGER:IsShowing(SCENE) then SCENE_MANAGER:Show(SCENE) end;hud.moving=true
        else sv.hidden=not sv.hidden end
        updateHud()
    end
    for _,bag in ipairs({BAG_BACKPACK,BAG_WORN}) do
        local namespace=A.."InventoryRows"..bag
        EM:RegisterForEvent(namespace,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,refreshIfOpen)
        EM:AddFilterForEvent(namespace,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,bag)
    end
    EM:RegisterForEvent(A.."CraftBagRows",EVENT_INVENTORY_SINGLE_SLOT_UPDATE,refreshCraftBagIfOpen)
    EM:AddFilterForEvent(A.."CraftBagRows",EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,BAG_VIRTUAL)
    EM:RegisterForEvent(A.."InventoryAll",EVENT_INVENTORY_FULL_UPDATE,function()
        refreshIfOpen()
        refreshCraftBagIfOpen()
    end)
    EM:RegisterForEvent(A.."BagUpgrade",EVENT_INVENTORY_BOUGHT_BAG_SPACE,refreshIfOpen)
    EM:RegisterForEvent(A.."MountUpgrade",EVENT_RIDING_SKILL_IMPROVEMENT,refreshIfOpen)
    EM:RegisterForUpdate(A.."BagCapacity",1000,function()
        if SCENE_MANAGER:IsShowing(SCENE) and GetBagSize(BAG_BACKPACK)~=bagCapacity then rebuild() end
    end)
    EM:RegisterForEvent(A,EVENT_CURRENCY_UPDATE,function() moneyTick(true) end)
    EM:RegisterForUpdate(A.."HUD",350,updateHud)
    updateHud()
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,opened)

