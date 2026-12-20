-- Original Aether menu hub, read-only inventory explorer and real-world clock.
local X=XBN
local function changed(c,s)
    s=tostring(s or "");if c.lastText~=s then c:SetText(s);c.lastText=s end
end
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...);if ok then return a,b,c,d,e end
end
local function number(v) return type(v)=="number" and v==v and v>=0 end
local function visible(id,show)
    local f=X.frames[id];if not f then return false end
    local p=X.Layout()[id];local can=X.db.hud and X.db.theme~="ESO" and p and X.FrameAllowed(id) and X.HudShowing() and show
    f.root:SetHidden(not can);return can
end
local function show(c,v) c:SetHidden(not v) end
function X.ClockText()
    local t=read(GetSecondsSinceMidnight)
    if number(t) then
        t=math.floor(t)%86400
        local h,m,s=math.floor(t/3600),math.floor(t/60)%60,t%60
        return X.db.clockSeconds and string.format("%02d:%02d:%02d",h,m,s) or string.format("%02d:%02d",h,m)
    end
    local raw=read(GetTimeString)
    if type(raw)=="string" then
        local h,m,s=raw:match("^(%d%d?):(%d%d):?(%d*)$")
        if h and m and tonumber(h)<24 and tonumber(m)<60 then
            return string.format("%02d:%02d",tonumber(h),tonumber(m))..(X.db.clockSeconds and #s==2 and ":"..s or "")
        end
    end
    return "--:--"
end
function X.UpdateClock()
    local f=X.frames.mini;if not f or not f.clock then return end
    show(f.clock,X.db.clockEnabled);show(f.clockPlate,X.db.clockEnabled)
    if X.db.clockEnabled and not f.root:IsHidden() then changed(f.clock,X.ClockText()) end
end
function X.UpdateTargetResources(f,exists)
    for _,v in ipairs({{f.mp,COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA,"MAG"},{f.sp,COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA,"AUS"}}) do
        local b=v[1];local enabled=X.db.targetResources
        show(b.base,enabled);show(b.text,enabled)
        local current,maximum
        if enabled and exists and v[2]~=nil then current,maximum=read(GetUnitPower,"reticleover",v[2]) end
        local available=number(current) and number(maximum) and maximum>0
        X.overhaulBar(b,available and current or 0,available and maximum or 0)

    end
end
-- Stable exact-link inventory variants; name-aggregated build totals stay untouched.
local locations={["Alle"]=false,["Rucksack"]="BAG_BACKPACK",["Bank"]="BAG_BANK",["Handwerkstasche"]="BAG_VIRTUAL",["Ausgerüstet"]="BAG_WORN"}
X.inventoryCategories={"Alle","Waffen","Rüstung","Schmuck","Materialien","Verbrauchbar","Sonstiges"}
X.inventoryQualities={"Alle","Normal","Erlesen","Überlegen","Episch","Legendär","Mythisch","Schrott"}
local qualityNames={"Normal","Erlesen","Überlegen","Episch","Legendär","Mythisch","Schrott"}
local qualityColors={{.78,.82,.83},{.36,.86,.40},{.30,.65,1},{.76,.42,.98},{1,.76,.27},{1,.43,.20},{.48,.5,.53}}
local function enum(v,names)
    if v==nil then return false end
    for _,name in ipairs(names) do if _G[name]~=nil and v==_G[name] then return true end end
    return false
end
local function metadata(item)
    if item.meta then return item.meta end
    local link=item.link;local typ=read(GetItemLinkItemType,link)
    local cat="Sonstiges"
    local equip=read(GetItemLinkEquipType,link)
    if enum(equip,{"EQUIP_TYPE_RING","EQUIP_TYPE_NECK"}) then cat="Schmuck"
    elseif enum(typ,{"ITEMTYPE_WEAPON"}) then cat="Waffen"
    elseif enum(typ,{"ITEMTYPE_ARMOR"}) then cat="Rüstung"
    elseif enum(typ,{"ITEMTYPE_POTION","ITEMTYPE_POISON","ITEMTYPE_FOOD","ITEMTYPE_DRINK","ITEMTYPE_SCROLL","ITEMTYPE_RECIPE","ITEMTYPE_CONTAINER","ITEMTYPE_SIEGE"}) then cat="Verbrauchbar"
    elseif enum(typ,{"ITEMTYPE_BLACKSMITHING_MATERIAL","ITEMTYPE_CLOTHIER_MATERIAL","ITEMTYPE_WOODWORKING_MATERIAL","ITEMTYPE_JEWELRYCRAFTING_MATERIAL","ITEMTYPE_BLACKSMITHING_RAW_MATERIAL","ITEMTYPE_CLOTHIER_RAW_MATERIAL","ITEMTYPE_WOODWORKING_RAW_MATERIAL","ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL","ITEMTYPE_INGREDIENT","ITEMTYPE_REAGENT","ITEMTYPE_POTION_BASE","ITEMTYPE_POISON_BASE","ITEMTYPE_ENCHANTING_RUNE_ASPECT","ITEMTYPE_ENCHANTING_RUNE_ESSENCE","ITEMTYPE_ENCHANTING_RUNE_POTENCY","ITEMTYPE_STYLE_MATERIAL","ITEMTYPE_ARMOR_TRAIT","ITEMTYPE_WEAPON_TRAIT","ITEMTYPE_JEWELRY_TRAIT","ITEMTYPE_BLACKSMITHING_BOOSTER","ITEMTYPE_CLOTHIER_BOOSTER","ITEMTYPE_WOODWORKING_BOOSTER","ITEMTYPE_JEWELRYCRAFTING_BOOSTER"}) then cat="Materialien" end
    local q=read(GetItemLinkDisplayQuality,link)
    local prefix="ITEM_DISPLAY_QUALITY_"
    if q==nil then q=read(GetItemLinkFunctionalQuality,link) or read(GetItemLinkQuality,link);prefix="ITEM_QUALITY_" end
    local rank
    for i,name in ipairs({"NORMAL","MAGIC","ARCANE","ARTIFACT","LEGENDARY","MYTHIC_OVERRIDE"}) do
        if q~=nil and _G[prefix..name]~=nil and q==_G[prefix..name] then rank=i;break end
    end
    if not rank and q~=nil and _G[prefix.."TRASH"]~=nil and q==_G[prefix.."TRASH"] then rank=7 end
    local desc=typ and SI_ITEMTYPE and read(GetString,SI_ITEMTYPE,typ)
    item.meta={category=cat,rank=rank==7 and -1 or rank or 0,quality=qualityNames[rank] or "Unbekannt",color=qualityColors[rank] or {.63,.69,.74},typeName=desc or cat,setId=X.LinkSetId(link)}
    return item.meta
end
X.InventoryPageSize=16
function X.InventoryResults()
    local d=X.db
    local sig=table.concat({tostring(X.inventoryRevision or 0),d.inventoryBag,d.inventoryFilter,d.inventorySort,d.inventoryCategory,d.inventoryQuality,tostring(d.favoriteOnly)},"|")
    if X.inventoryCache and X.inventoryCache.signature==sig then return X.inventoryCache.rows end
    local out={};local bag=locations[d.inventoryBag]
    for _,item in ipairs(X.inventoryVariants or X.inventoryList or {}) do
        local count=bag and ((item.bags or {})[bag] or 0) or item.count
        if bag=="BAG_BANK" then count=count+((item.bags or {}).BAG_SUBSCRIBER_BANK or 0) end
        if count>0 and (not d.favoriteOnly or d.favorites[item.link]) and (d.inventoryFilter=="" or X.Contains(item.name,d.inventoryFilter)) then
            local meta=metadata(item)
            if (d.inventoryCategory=="Alle" or meta.category==d.inventoryCategory) and (d.inventoryQuality=="Alle" or meta.quality==d.inventoryQuality) then
                out[#out+1]={item=item,count=count,meta=meta}
            end
        end
    end
    table.sort(out,function(a,b)
        if d.inventorySort=="Menge" and a.count~=b.count then return a.count>b.count end
        if d.inventorySort=="Qualität" and a.meta.rank~=b.meta.rank then return a.meta.rank>b.meta.rank end
        local an,bn=X.Normalize(a.item.name),X.Normalize(b.item.name)
        if an==bn then return a.item.link<b.item.link end
        return an<bn
    end)
    X.inventoryCache={signature=sig,rows=out};return out
end
function X.InventorySelection()
    local a=X.InventoryResults();local n=#a
    if n==0 then X.db.inventorySelected=1;X.db.inventoryPage=1;return nil end
    local first=(math.floor(X.Clamp(X.db.inventoryPage,1,math.max(1,math.ceil(n/X.InventoryPageSize))))-1)*X.InventoryPageSize+1
    local selected=math.floor(X.Clamp(X.db.inventorySelected,first,math.min(first+X.InventoryPageSize-1,n)))
    X.db.inventorySelected=selected;X.db.inventoryPage=math.floor((selected-1)/X.InventoryPageSize)+1
    return a[selected],selected
end
function X.InventoryPage(delta)
    local size=X.InventoryPageSize;local pages=math.max(1,math.ceil(#X.InventoryResults()/size))
    X.db.inventoryPage=math.floor(X.Clamp(X.db.inventoryPage+delta,1,pages))
    X.db.inventorySelected=(X.db.inventoryPage-1)*size+1;X.UpdateInventory()
end
function X.InventoryMove(delta)
    local a=X.InventoryResults();if #a==0 then return end
    local _,index=X.InventorySelection()
    local i=math.floor(X.Clamp((index or 1)+delta,1,#a));X.db.inventorySelected=i;X.db.inventoryPage=math.floor((i-1)/X.InventoryPageSize)+1;X.UpdateInventory()
end
function X.InventoryTrack()
    local v=X.InventorySelection()
    if not v then X.Say("Keine Gegenstände ausgewählt.");return end
    X.db.search=v.item.name;X.db.pins=true;X.Changed();X.Say("Kartensuche: "..v.item.name.." (nur bekannte Fundorte).")
end
local function setClick(control,fn)
    if control.SetMouseEnabled and control.SetHandler then
        control:SetMouseEnabled(true)
        control:SetHandler("OnMouseUp",function(_,button,upInside) if upInside~=false and (not MOUSE_BUTTON_INDEX_LEFT or button==MOUSE_BUTTON_INDEX_LEFT) then fn() end end)
    end
end
local actions={
    {"Inventar","Bestand & Qualität",function()X.db.menuOpen=false;X.db.dungeonOpen=false;X.db.inventoryOpen=true;X.UpdateInventory()end},
    {"Build-Labor","Live-Charakterwerte",function()X.db.menuOpen=false;X.db.statsOpen=not X.db.statsOpen;X.UpdateStatPanel()end},
    {"Build-Aufgaben","Offene Ziele",function()X.db.menuOpen=false;X.db.checklistOpen=not X.db.checklistOpen;X.UpdateChecklist()end},
    {"Loot-Lexikon","Fundorte und Quellen",function()X.db.menuOpen=false;X.db.lexiconOpen=not X.db.lexiconOpen;X.UpdateLexicon()end},
    {"Kampfbericht","DPS, Heilung & Treffer",function()X.db.menuOpen=false;X.db.reportOpen=not X.db.reportOpen;X.UpdateFightReport()end},
    {"Farm-Tour","Bekannte Karten-Pins",function()X.db.menuOpen=false;X.StartFarmTour()end},
    {"Dungeon-Browser","Sets & Beute",function()X.db.menuOpen=false;X.db.dungeonOpen=true;X.UpdateDungeon()end},
    {"Ausrüstungs-Labor","Getragen vs. geplant",function()X.OpenVanguard("gear")end},
    {"Wunschliste","Gesuchte Gegenstände",function()X.OpenVanguard("wishlist")end},
    {"Sitzungsstatistik","Farmen, Erfahrung & Gold",function()X.OpenVanguard("session")end},
    {"Kampfverlauf","Verlauf & Tode",function()X.OpenVanguard("replay")end},
}
X.menuLabels={} for _,a in ipairs(actions)do X.menuLabels[#X.menuLabels+1]=a[1]end
function X.MenuMove(delta)
    X.menuFocus=math.floor(X.Clamp((X.menuFocus or 1)+delta,1,#actions));X.UpdateMenu()
end
function X.MenuSelect(i)
    i=math.floor(X.Clamp(i or X.menuFocus or 1,1,#actions))
    X.db.inventoryOpen=false;X.db.dungeonOpen=false;if X.CloseVanguardWindows then X.CloseVanguardWindows()end;actions[i][3]();X.UpdateMenu();X.UpdateInventory();if X.UpdateDungeon then X.UpdateDungeon()end
end
function X.ToggleMenu()
    if not X.db then return end
    X.db.menuOpen=not X.db.menuOpen;X.db.inventoryOpen=false;X.db.dungeonOpen=false;if X.CloseVanguardWindows then X.CloseVanguardWindows()end;X.UpdateInventory();X.UpdateMenu();if X.UpdateDungeon then X.UpdateDungeon()end
end
function X.CreateOverhaul(label,texture,rect,anch,bar,updateBar)
    X.overhaulBar=updateBar
    local f=X.frames.inventory
    f.meta=label(f.root,18,42,964,34,25)
    f.filter=label(f.root,18,79,964,30,22);f.filter:SetColor(.68,.87,.87,1)
    f.rows={}
    for i=1,X.InventoryPageSize do
        local col=(i-1)%4;local line=math.floor((i-1)/4)
        local x=18+col*151;local y=119+line*113
        local bg=rect(f.root,x,y,145,106,.055,.085,.115,.96)
        local border=rect(f.root,x,y,145,4,.62,.73,.77,1)
        local icon=texture(f.root,x+7,y+10,60,60)
        local count=label(f.root,x+71,y+11,67,44,25);count:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        local name=label(f.root,x+7,y+72,132,28,19)
        local marker=label(f.root,x+71,y+48,67,22,17);marker:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        f.rows[i]={bg=bg,icon=icon,name=name,count=count,border=border,marker=marker}
        local j=i
        setClick(bg,function()
            X.db.inventorySelected=(X.db.inventoryPage-1)*X.InventoryPageSize+j;X.UpdateInventory()
        end)
    end
    f.detailsBG=rect(f.root,633,118,348,454,.026,.045,.065,.96)
    f.largeIcon=texture(f.root,649,133,78,78)
    f.quality=label(f.root,738,132,232,34,25)
    f.total=label(f.root,738,170,232,30,22)
    f.itemName=label(f.root,649,222,316,52,25)
    f.description=label(f.root,649,280,316,54,22)
    f.source=label(f.root,649,340,316,113,22)
    f.hint=label(f.root,649,465,316,84,21)
    f.footer=label(f.root,18,582,964,30,22)
    local m=X.frames.menu
    m.title:SetText("XBuild Navigator  ·  Zentrale")
    m.meta=label(m.root,19,44,1002,40,25)
    m.cards={}
    for i,a in ipairs(actions) do
        local col=(i-1)%3;local row=math.floor((i-1)/3)
        local x=20+col*335;local y=94+row*98
        local bg=rect(m.root,x,y,325,88,.05,.08,.105,.95)
        local rail=rect(m.root,x,y,5,88,.56,.71,.72,1)
        local title=label(m.root,x+13,y+8,302,34,24);title:SetText(a[1])
        local sub=label(m.root,x+13,y+46,302,31,19);sub:SetText(a[2])
        m.cards[i]={bg=bg,rail=rail,title=title,sub=sub}
        local j=i;setClick(bg,function()X.MenuSelect(j)end)
    end
    m.footer=label(m.root,20,500,1000,48,21)
    if X.CreateDungeon then X.CreateDungeon(label,texture,rect,anch,bar,updateBar)end
    for _,id in ipairs({"inventory","menu","dungeon"})do local window=X.frames[id].root;if window.SetDrawTier and DT_HIGH then window:SetDrawTier(DT_HIGH)end end
end
function X.UpdateInventory()
    local f=X.frames.inventory
    if not f or not f.rows or not visible("inventory",X.db.inventoryOpen and not X.db.menuOpen and not X.db.dungeonOpen and not (X.db.combatFocus and X.InCombat())) then return end
    local a=X.InventoryResults();local selected,index=X.InventorySelection()
    local size=X.InventoryPageSize;local page=X.db.inventoryPage
    local used,bag=X.UtilityValues()
    changed(f.title,"Inventar  ·  "..X.db.inventoryBag)
    changed(f.meta,#a.." Gegenstandsvarianten  ·  Seite "..page.."/"..math.max(1,math.ceil(#a/size))..(used and bag and ("   ·   Rucksack "..used.."/"..bag) or ""))
    changed(f.filter,X.db.inventoryCategory.."  ·  "..X.db.inventoryQuality.."  ·  "..X.db.inventorySort..(X.db.inventoryFilter~="" and ("  ·  "..X.db.inventoryFilter) or ""))
    for i,row in ipairs(f.rows) do
        local pos=(page-1)*size+i;local v=a[pos]
        for _,c in pairs(row) do show(c,v~=nil) end
        if v then
            local c=v.meta.color
            row.bg:SetCenterColor(pos==index and .13 or .055,pos==index and .22 or .085,pos==index and .25 or .115,.98)
            row.border:SetCenterColor(c[1],c[2],c[3],1)
            row.name:SetColor(c[1],c[2],c[3],1)
            local icon=read(GetItemLinkIcon,v.item.link)
            X.SetTextureCached(row.icon,icon and icon~="" and icon or X.PinTexture("Ausrüstung"))
            changed(row.name,v.item.name);changed(row.count,X.Number(v.count))
            local favorite=X.db.favorites[v.item.link]
            local planned=false
            local goals=X.Build().slots
            for _,g in pairs(goals)do
                if g.id and g.id>0 and v.meta.setId==g.id or g.link and g.link~="" and g.link==v.item.link or g.name and g.name~="" and X.Normalize(g.name)==X.Normalize(v.item.name) then planned=true;break end
            end
            changed(row.marker,(favorite and "★"or "")..(planned and " +"or "")..(pos==index and " ◆"or ""))
        end
    end
    show(f.largeIcon,selected~=nil)
    if selected then
        local item=selected.item;local c=selected.meta.color
        local icon=read(GetItemLinkIcon,item.link)
        X.SetTextureCached(f.largeIcon,icon and icon~="" and icon or X.PinTexture("Ausrüstung"))
        changed(f.quality,selected.meta.quality);f.quality:SetColor(c[1],c[2],c[3],1)
        changed(f.total,X.Number(selected.count).." Stück");changed(f.itemName,item.name)
        local level=read(GetItemLinkRequiredLevel,item.link);local cp=read(GetItemLinkRequiredChampionPoints,item.link)
        local trait=read(GetItemLinkTraitInfo,item.link);local desc=trait and trait>0 and SI_ITEMTRAITTYPE and read(GetString,SI_ITEMTRAITTYPE,trait)
        changed(f.description,selected.meta.typeName..(number(cp) and cp>0 and " · CP "..cp or number(level) and level>0 and " · Stufe "..level or "")..(desc and "\n"..desc or ""))
        local b=item.bags or {}
        changed(f.source,"Rucksack  "..X.Number(b.BAG_BACKPACK or 0).."\nBank  "..X.Number((b.BAG_BANK or 0)+(b.BAG_SUBSCRIBER_BANK or 0)).."\nHandwerk  "..X.Number(b.BAG_VIRTUAL or 0).."\nAusgerüstet  "..X.Number(b.BAG_WORN or 0))
        local gold=X.WalletGold and X.WalletGold();changed(f.hint,(gold and "Gold: "..X.Number(gold).."\n"or "").."Fundorte über Kartensuche.\nAnlegen im ESO-Inventar.")
    else
        changed(f.quality,"Keine Treffer");changed(f.total,"");changed(f.itemName,"")
        changed(f.description,"Filter oder Quelle ändern.");changed(f.source,"");changed(f.hint,"")
    end
    changed(f.footer,"Erweiterungen > XBuild 02 Inventar   ·   /xbn invnext / invprev / invtrack")
end
function X.UpdateMenu()
    local f=X.frames.menu
    if not f or not f.cards or not visible("menu",X.db.menuOpen and not X.InCombat()) then return end
    local used,cap=X.UtilityValues()
    changed(f.meta,X.db.active.."  ·  "..X.ClockText().."  ·  "..(used and cap and "Rucksack "..used.."/"..cap or "Rucksack —"))
    local focus=X.menuFocus or 1
    for i,c in ipairs(f.cards)do
        c.bg:SetCenterColor(i==focus and .13 or .05,i==focus and .22 or .08,i==focus and .25 or .105,.95)
        c.rail:SetCenterColor(i==focus and .96 or .31,i==focus and .78 or .52,i==focus and .42 or .54,1)
    end
    changed(f.footer,"Tastenzuordnung oder /xbn select 1–11  ·  Einstellungen: XBuild 01–06")
end

if ZO_CreateStringId then
    for _,v in ipairs({{"MENU_TOGGLE","Zentrale öffnen"},{"MENU_PREVIOUS","Vorheriges Element"},{"MENU_NEXT","Nächstes Element"},{"MENU_SELECT","Auswahl öffnen / Fundort suchen"},{"INVENTORY_PREVIOUS","Inventar vorige Seite"}})do
        ZO_CreateStringId("SI_BINDING_NAME_XBN_"..v[1],"XBuild: "..v[2])
    end
end
