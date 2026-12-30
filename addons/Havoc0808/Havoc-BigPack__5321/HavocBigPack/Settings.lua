local HavocBigPack, SETTING_TYPE_UI, TEXT_ALIGN_CENTER, ipairs, math, tonumber, tostring, unpack = HavocBigPack, SETTING_TYPE_UI, TEXT_ALIGN_CENTER, ipairs, math, tonumber, tostring, unpack
-- Havoc BigPack: one self-contained settings screen, no external library.
local ADDON="HavocBigPack"
local SCENE="havocBigPackSettings"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settingsWindow,scene,views,refreshers,tabButtons

local gold={.94,.76,.39,1}
local border={.42,.25,.13,.95}
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)
end
local function box(p,x,y,w,h,body,edge)
    local c=WM:CreateControl(nil,p,CT_BACKDROP);rect(c,p,x,y,w,h)
    c:SetEdgeTexture("",1,1,1,0);c:SetCenterColor(unpack(body or {.095,.018,.024,.98}));c:SetEdgeColor(unpack(edge or border));c:SetMouseEnabled(false)
    return c
end
local function label(p,x,y,w,h,text,font,tint,align)
    local c=WM:CreateControl(nil,p,CT_LABEL);rect(c,p,x,y,w,h)
    c:SetFont(font or "ZoFontGame");c:SetColor(unpack(tint or gold));c:SetText(text or "")
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER);c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT);c:SetMouseEnabled(false)
    return c
end
local function refresh() for _,fn in ipairs(refreshers or {}) do fn() end end
local function button(p,x,y,w,h,text,fn)
    local b=box(p,x,y,w,h,{.14,.026,.032,.98})
    local caption=label(b,2,0,w-4,h,text,"ZoFontGame",gold,TEXT_ALIGN_CENTER)
    local hit=WM:CreateControl(nil,b,CT_BUTTON);hit:SetAnchorFill(b);hit:SetMouseEnabled(true)
    hit:SetHandler("OnClicked",function() fn();refresh() end)
    hit:SetHandler("OnMouseEnter",function() b:SetEdgeColor(unpack(gold)) end)
    hit:SetHandler("OnMouseExit",function() b:SetEdgeColor(unpack(border)) end)
    return b,caption
end
local function command(name,arg)
    local fn=SLASH_COMMANDS[name]
    if fn then fn(tostring(arg or "")) end
end
local function ref(var,defaults)
    return HavocBigPack.NewWorldSavedVars(var,1,nil,defaults or {})
end
local function addToggle(p,y,title,getter,setter)
    label(p,10,y,380,30,title)
    local box,labelText=button(p,424,y,146,30,"",function() setter(not getter()) end)
    refreshers[#refreshers+1]=function()
        local value=getter()
        labelText:SetText(value and tr("AN","ON") or tr("AUS","OFF"))
        box:SetCenterColor(value and .22 or .095,value and .055 or .018,.03,1)
    end
end
local function addNumber(p,y,title,getter,setter,step,min,max,suffix)
    label(p,10,y,380,30,title)
    button(p,414,y,40,30,"-",function() setter(math.max(min,(tonumber(getter()) or min)-step)) end)
    local value=label(p,459,y,125,30,"","ZoFontGame",gold,TEXT_ALIGN_CENTER)
    button(p,584,y,40,30,"+",function() setter(math.min(max,(tonumber(getter()) or min)+step)) end)
    refreshers[#refreshers+1]=function() value:SetText(tostring(getter() or min)..(suffix or "")) end
end
local function switch(index)
    for i,view in ipairs(views) do view:SetHidden(i~=index);tabButtons[i]:SetCenterColor(i==index and .31 or .14,i==index and .05 or .026,.032,1) end
    refresh()
end
local function create()
    local inv=ref("HavocBigPackSettings",{enabled=true,split=true,sort=1,marked={},hideUnsellable=true,extraSplit=false})
    local char=ref("HavocBigPackCharacterSettings",{enabled=true,positions={}})
    local bar=ref("HavocBigPackBarSettings",{enabled=true,scale=100})
    local resources=ref("HavocBigPackResourcesSettings",{enabled=true,scale=100})
    local target=ref("HavocBigPackTargetSettings",{enabled=true,scale=100})
    local group=ref("HavocBigPackGroupSettings",{enabled=true,scale=100})
    local companion=ref("HavocBigPackCompanionSettings",{enabled=true,scale=100})
    local compass=ref("HavocBigPackCompassSettings",{enabled=true,scale=100})
    local map=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Map",{visible=true,size=410,zoom=3,zoomCity=2,zoomDungeon=1.5,pinScale=135,markers=true,explore=true})
    local skin=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Skin",{enabled=true,keepChat=true,lockpick=true,opacity=40})
    local kill=ref("HavocBigPackKillSettings",{profiles={}})
    local function killProfile()
        return kill.profiles[tostring(GetCurrentCharacterId())] or {visible=true,size=100}
    end
    settingsWindow=WM:CreateTopLevelWindow(ADDON.."SettingsWindow")
    settingsWindow:SetDimensions(660,565);settingsWindow:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
    settingsWindow:SetHidden(true);settingsWindow:SetMouseEnabled(true);settingsWindow:SetDrawTier(DT_HIGH)
    box(settingsWindow,0,0,660,565,{.095,.018,.024,.98},gold)
    label(settingsWindow,14,4,595,42,tr("HAVOC BIGPACK / EINSTELLUNGEN","HAVOC BIGPACK / SETTINGS"),"ZoFontWinH4",gold)
    button(settingsWindow,610,8,38,31,"X",function() SCENE_MANAGER:Hide(SCENE) end)
    views={};refreshers={};tabButtons={}
    local titles={tr("HUD","HUD"),tr("Karte","Map"),tr("Inventar","Inventory"),tr("Quest / Design","Quest / Style"),tr("Beute","Loot"),tr("Sprache","Language"),"Timer"}
    for i,title in ipairs(titles) do
        local iCopy=i
        tabButtons[i]=button(settingsWindow,12+(i-1)*91,52,85,32,title,function() switch(iCopy) end)
        views[i]=WM:CreateControl(nil,settingsWindow,CT_CONTROL);rect(views[i],settingsWindow,12,93,636,430)
    end
    local h=views[1]
    label(h,10,0,380,24,tr("Modul","Module"),"ZoFontGameBold")
    label(h,367,0,85,24,tr("Anzeige","Display"),"ZoFontGameSmall",gold,TEXT_ALIGN_CENTER)
    label(h,454,0,125,24,tr("Größe","Size"),"ZoFontGameSmall",gold,TEXT_ALIGN_CENTER)
    local entries={
        {tr("Charakterfenster","Character screen"),char,"/havocbigpackcharakter",false},
        {tr("Doppelte Aktionsleiste","Dual action bar"),bar,"/havocbigpackbar",true},
        {tr("Lebens-/Ausdauer-/Magickabalken","Resource bars"),resources,"/havocbigpackwerte",true},
        {tr("Zielanzeige","Target frame"),target,"/havocziel",true},
        {tr("Gruppenanzeige","Group frames"),group,"/havocbigpackgruppe",true},
        {tr("Begleiteranzeige","Companion frame"),companion,"/havocbigpackbegleiter",true},
        {tr("Kompass-Skin","Compass skin"),compass,"/havocbigpackkompass",true}
    }
    for i,e in ipairs(entries) do
        local cfg,cmd=e[2],e[3]
        local y=28+(i-1)*43
        label(h,10,y,310,33,e[1])
        local toggle,txt=button(h,350,y,75,31,"",function() command(cmd,cfg.enabled and "aus" or "an") end)
        refreshers[#refreshers+1]=function() txt:SetText(cfg.enabled and tr("AN","ON") or tr("AUS","OFF"));toggle:SetCenterColor(cfg.enabled and .25 or .095,cfg.enabled and .05 or .018,.03,1) end
        if e[4] then
            local val=label(h,470,y,70,31,"","ZoFontGame",gold,TEXT_ALIGN_CENTER)
            button(h,433,y,35,31,"-",function() command(cmd,math.max(60,(tonumber(cfg.scale) or 100)-5)) end)
            button(h,541,y,35,31,"+",function() command(cmd,math.min(250,(tonumber(cfg.scale) or 100)+5)) end)
            refreshers[#refreshers+1]=function() val:SetText(tostring(cfg.scale or 100).."%") end
        end
        button(h,582,y,44,31,"R",function() command(cmd,"reset") end)
    end
    local y=28+#entries*43
    label(h,10,y,310,33,tr("Killzähler","Kill counter"))
    local toggle,txt=button(h,350,y,75,31,"",function() command("/havockill",killProfile().visible and "hide" or "show") end)
    local val=label(h,470,y,70,31,"","ZoFontGame",gold,TEXT_ALIGN_CENTER)
    button(h,433,y,35,31,"-",function() command("/havockill","size "..math.max(65,(killProfile().size or 100)-5)) end)
    button(h,541,y,35,31,"+",function() command("/havockill","size "..math.min(200,(killProfile().size or 100)+5)) end)
    button(h,582,y,44,31,"R",function() command("/havockill","position") end)
    refreshers[#refreshers+1]=function() local cfg=killProfile();txt:SetText(cfg.visible and tr("AN","ON") or tr("AUS","OFF"));toggle:SetCenterColor(cfg.visible and .25 or .095,cfg.visible and .05 or .018,.03,1);val:SetText(tostring(cfg.size or 100).."%") end
    label(h,10,y+45,620,26,tr("Punkt-Taste: verschieben  |  R: Position zurücksetzen","Period key: move  |  R: reset position"),"ZoFontGameSmall",{.78,.65,.52,1})
    addToggle(h,y+73,tr("HUD-Positionen sperren (Punkt-Taste)","Lock HUD positions (period key)"),function()return not HavocBigPack.Locale.CanEditHUD() end,function(value)command("/havocbigpackhudlock",value and "an" or "aus")end)
    local m=views[2]
    addToggle(m,0,tr("Minimap anzeigen","Show minimap"),function()return map.visible end,function(v) command("/havocmap",v and "show" or "hide") end)
    addToggle(m,34,tr("Kartenmarker anzeigen","Show map markers"),function()return map.markers end,function()command("/havocmap","pins")end)
    addNumber(m,68,tr("Kartengröße","Map size"),function() return map.size end,function(v)command("/havocmap","size "..math.floor(v))end,20,180,650,"")
    addNumber(m,102,tr("Zoom offene Welt","Open world zoom"),function()return map.zoom end,function(v)command("/havocmap","zoomworld "..v)end,.5,1,18,"x")
    addNumber(m,136,tr("Zoom Stadt","City zoom"),function()return map.zoomCity end,function(v)command("/havocmap","zoomcity "..v)end,.5,1,18,"x")
    addNumber(m,170,tr("Zoom Dungeon","Dungeon zoom"),function()return map.zoomDungeon end,function(v)command("/havocmap","zoomdungeon "..v)end,.5,1,18,"x")
    label(m,10,210,630,24,tr("Zusätzliche Erkundungspunkte","Additional exploration markers"),"ZoFontGameBold")
    local opts={{"explore",tr("Erkundung","Exploration"),"explore"},{"explorePlaces",tr("Orte","Places"),"explore places"},{"exploreSky",tr("Himmelsscherben","Skyshards"),"explore sky"},{"exploreBosses",tr("Weltbosse","World bosses"),"explore bosses"},{"exploreBooks",tr("Bücher","Books"),"explore books"},{"exploreTreasures",tr("Schatzkarten","Treasures"),"explore treasures"},{"exploreChests",tr("Truhen","Chests"),"explore chests"},{"exploreFishing",tr("Fischstellen","Fishing"),"explore fishing"},{"exploreAchievements",tr("Erfolge","Achievements"),"explore achievements"}}
    for i,e in ipairs(opts) do
        local key,caption,cmd=e[1],e[2],e[3]
        local col=(i-1)%3;local row=math.floor((i-1)/3)
        local toggle,txt=button(m,10+col*206,242+row*38,198,33,caption,function()command("/havocmap",cmd)end)
        refreshers[#refreshers+1]=function() txt:SetText((map[key] and "[x] " or "[ ] ")..caption);toggle:SetCenterColor(map[key] and .25 or .095,map[key] and .05 or .018,.03,1) end
    end
    button(m,10,370,198,32,tr("Karte zurücksetzen","Reset map"),function()command("/havocmap","reset")end)
    local v=views[3]
    addToggle(v,0,tr("Havoc-Inventar verwenden","Use Havoc inventory"),function()return inv.enabled~=false end,function(value)command("/havocbigpackinventar",value and "an" or "aus")end)
    addToggle(v,35,tr("Verbrauchsgüter getrennt anzeigen","Separate consumables"),function()return inv.split end,function()command("/havocbigpacksplit","")end)
    button(v,10,78,300,32,tr("Inventarposition zurücksetzen","Reset inventory position"),function()command("/havocbigpackreset","")end)
    label(v,10,120,615,70,tr("Der native ESO-Gegenstandsschutz bleibt bestehen. Havoc-Markierungen filtern die sichtbaren Verkaufslisten, ersetzen aber keine vollständige ESO-Sperre.","Native ESO item locks remain. Havoc marks filter visible sales lists, but do not replace a real ESO lock."),"ZoFontGameSmall",{.78,.65,.52,1})
    addToggle(v,204,tr("Unverkaeufliche Gegenstaende beim Haendler ausblenden","Hide unsellable items at merchants"),function()return inv.hideUnsellable~=false end,function(value)command("/havocbigpackverkauf",value and "an" or "aus")end)
    addToggle(v,240,tr("Einrichtungen / Unverkaeufliches getrennt anzeigen","Separate furnishings and unsellables"),function()return inv.extraSplit end,function(value)command("/havocbigpackextras",value and "an" or "aus")end)
    local repair=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Repair",{repair=true,charge=true,allowCrown=false,repairThreshold=20,chargeThreshold=20})
    addToggle(v,274,tr("Automatische Ruestungsreparatur","Automatic armor repair"),function()return repair.repair end,function(value)command("/havocbigpackrepair",value and "repairon" or "repairoff")end)
    addToggle(v,308,tr("Waffen automatisch aufladen","Automatically recharge weapons"),function()return repair.charge end,function(value)command("/havocbigpackrepair",value and "chargeon" or "chargeoff")end)
    addToggle(v,342,tr("Kronen-Reparaturkisten erlauben","Allow Crown repair kits"),function()return repair.allowCrown end,function(value)command("/havocbigpackrepair",value and "crownon" or "crownoff")end)
    addNumber(v,376,tr("Reparatur- und Ladegrenze","Repair and recharge threshold"),function()return repair.repairThreshold end,function(v)command("/havocbigpackrepair","limit "..v)end,5,5,50,"%")
    local q=views[4]
    addToggle(q,0,tr("Noch nicht angenommene Quests","Unaccepted quest markers"),function()return map.questMarkers~=false end,function(v)command("/havocbigpackquest",v and "an" or "aus")end)
    addToggle(q,38,tr("Minimap: nur aktiv verfolgte Quest","Minimap: focused quest only"),function()return map.questFocusOnly~=false end,function()command("/havocbigpackquest","focus")end)
    addToggle(q,76,tr("Aktive Quest bei Annahme behalten","Keep current quest when accepting"),function()return not GetSetting_Bool(SETTING_TYPE_UI,UI_SETTING_AUTOMATIC_QUEST_TRACKING)end,function(v)SetSetting(SETTING_TYPE_UI,UI_SETTING_AUTOMATIC_QUEST_TRACKING,v and "0" or "1")end)
    addToggle(q,130,tr("Weinrote Menues und Chat","Wine-red menus and chat"),function()return skin.enabled end,function(v)command("/havocbigpackskin",v and "an" or "aus")end)
    addToggle(q,168,tr("Chat dauerhaft sichtbar","Keep chat visible"),function()return skin.keepChat end,function(v)command("/havocbigpackchat",v and "an" or "aus")end)
    addToggle(q,206,tr("Schlossknacken: optische Hilfe","Lockpicking: visual assistance"),function()return skin.lockpick~=false end,function(v)command("/havocbigpacklockpick",v and "an" or "aus")end)
    addNumber(q,246,tr("Menü-Deckkraft","Menu opacity"),function()return skin.opacity or 40 end,function(v)command("/havocbigpackopacity",v)end,5,10,90,"%")
    addToggle(q,286,tr("Fremde Ranglistenmeldungen","Other players leaderboard notices"),function()return GetSetting_Bool(SETTING_TYPE_UI,UI_SETTING_SHOW_LEADERBOARD_NOTIFICATIONS)end,function(v)command("/havocbigpackmeldungen",v and "an" or "aus")end)
    local tracker=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Tracker",{enabled=true,scale=100,characters={},fastDialogue=false})
    addToggle(q,324,tr("Havoc QuestTracker","Havoc quest tracker"),function()return tracker.enabled end,function(value)command("/havocbigpacktracker",value and "an" or "aus")end)
    addNumber(q,362,tr("QuestTracker Groesse","Quest tracker size"),function()return tracker.scale end,function(v)command("/havocbigpacktracker",v)end,5,60,250,"%")
    addToggle(q,400,tr("Questdialoge und Buecher beschleunigen","Skip simple quest dialogue and books"),function()return tracker.fastDialogue==true end,function(v)tracker.fastDialogue=v end)
    local feed=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Loot",{enabled=true,items=true,playerXP=true,skillXP=false,companionXP=true,currency=true,scale=100,duration=7})
    local f=views[5]
    addToggle(f,0,tr("Havoc Beuteanzeige","Havoc loot feed"),function()return feed.enabled end,function(value)command("/havocbigpackbeute",value and "an" or "aus")end)
    local opts={{"items",tr("Gegenstaende und Tasche","Items and bag")},{"playerXP",tr("Eigene Erfahrung","Character XP")},{"skillXP",tr("Fertigkeitslinien-Erfahrung","Skill line XP")},{"companionXP",tr("Begleiter-Erfahrung","Companion XP")},{"currency",tr("Waehrungen","Currencies")}}
    for i,e in ipairs(opts) do local k=e[1];addToggle(f,i*34,e[2],function()return feed[k] end,function(value)command("/havocbigpackbeute",k.." "..(value and "an" or "aus"))end) end
    addNumber(f,210,tr("Groesse","Size"),function()return feed.scale end,function(v)command("/havocbigpackbeute",v)end,5,60,250,"%")
    addNumber(f,250,tr("Anzeigedauer","Display duration"),function()return feed.duration end,function(v)command("/havocbigpackbeute","duration "..v)end,1,2,15," s")
    button(f,10,295,240,32,tr("Position zuruecksetzen","Reset position"),function()command("/havocbigpackbeute","reset")end)
    label(f,10,342,615,40,tr("Punkt-Taste: Vorschau, Ziehen und Mausrad.","Period: preview, drag and mouse wheel."),"ZoFontGameSmall",{.78,.65,.52,1})
    local l=views[6]
    label(l,10,0,610,35,tr("Sprache der BigPack-Oberflaeche","BigPack interface language"),"ZoFontGameBold")
    local langs={{"auto",tr("Automatisch (ESO)","Automatic (ESO)")},{"de","Deutsch"},{"en","English"}}
    for i,entry in ipairs(langs) do
        local key,title=entry[1],entry[2]
        local shade,caption=button(l,10,(i-1)*46+48,260,38,title,function()HavocBigPack.Locale.Set(key)end)
        refreshers[#refreshers+1]=function()caption:SetText((HavocBigPack.Locale.Get()==key and "[x] " or "[ ] ")..title);shade:SetCenterColor(HavocBigPack.Locale.Get()==key and .25 or .095,.025,.032,1)end
    end
    label(l,10,210,615,45,tr("Nach der Auswahl /reloadui eingeben. Die ESO-Sprache selbst bleibt unveraendert.","After selecting a language, enter /reloadui. ESO's own language remains unchanged."),"ZoFontGameSmall",{.78,.65,.52,1})
    local timer=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"SkillTimer",{skills=true,skillScale=100,vertical=true})
    local timers=views[7]
    addToggle(timers,0,tr("Skill-Timer anzeigen","Show skill timers"),function()return timer.skills end,function(value)command("/havocbigpacktimer",value and "an" or "aus")end)
    addToggle(timers,38,tr("Senkrechte Ausrichtung","Vertical orientation"),function()return timer.vertical end,function(value)command("/havocbigpacktimer",value and "vertical" or "horizontal")end)
    addNumber(timers,78,tr("Groesse","Size"),function()return timer.skillScale end,function(v)command("/havocbigpacktimer",v)end,5,60,250,"%")
    button(timers,10,120,240,32,tr("Position zuruecksetzen","Reset position"),function()command("/havocbigpacktimer","reset")end)
    label(timers,10,164,615,78,tr("Nur laenger anhaltende Skill-Effekte. Keine Kanalisierungs- oder normalen Abklingzeiten. Punkt-Taste: verschieben / skalieren.","Only longer lasting skill effects; no channeled effects or ordinary cooldowns. Period: move / scale."),"ZoFontGameSmall",{.78,.65,.52,1})
    local buffs=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"BuffTimer",{enabled=true,mundus=true,vertical=false,scale=100})
    addToggle(timers,238,tr("Buff-Anzeige (Essen, Traenke, Effekte)","Buff display (food, drinks, effects)"),function()return buffs.enabled end,function(value)command("/havocbigpackbuffs",value and "an" or "aus")end)
    addToggle(timers,276,tr("Mundusstein anzeigen","Show Mundus stone"),function()return buffs.mundus end,function(value)command("/havocbigpackbuffs",value and "mundusan" or "mundusaus")end)
    addToggle(timers,314,tr("Buffs senkrecht","Vertical buffs"),function()return buffs.vertical end,function(value)command("/havocbigpackbuffs",value and "vertical" or "horizontal")end)
    addNumber(timers,352,tr("Buff-Groesse","Buff size"),function()return buffs.scale end,function(v)command("/havocbigpackbuffs",v)end,5,60,250,"%")
    button(timers,10,390,240,32,tr("Buff-Position zuruecksetzen","Reset buff position"),function()command("/havocbigpackbuffs","reset")end)
    label(settingsWindow,16,532,628,22,tr("Alle Einstellungen werden automatisch gespeichert.","All preferences are saved automatically."),"ZoFontGameSmall",{.78,.65,.52,1})
    scene=ZO_Scene:New(SCENE,SCENE_MANAGER)
    scene:AddFragment(ZO_SimpleSceneFragment:New(settingsWindow))
    if FRAGMENT_GROUP and FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW then scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    elseif MOUSE_UI_MODE_FRAGMENT then scene:AddFragment(MOUSE_UI_MODE_FRAGMENT) end
    scene:RegisterCallback("StateChange",function(_,state) if state==SCENE_SHOWING or state==SCENE_SHOWN then refresh() end end)
    switch(1)
end
local optionalPanel
local function optionalEntry()
    local LAM=LibAddonMenu2
    if optionalPanel or not LAM or not LAM.RegisterAddonPanel then return end
    optionalPanel=LAM:RegisterAddonPanel(ADDON.."UnifiedLAM",{type="panel",name="Havoc BigPack",displayName="|cE8BF62Havoc BigPack|r",author="Havoc",version="0.1.75",registerForRefresh=true})
    local feed=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Loot",{duration=7})
    LAM:RegisterOptionControls(ADDON.."UnifiedLAM",{
        {type="description",text=tr("Alle Module findest du in den eigenen Havoc BigPack Einstellungen.","All modules are available in the Havoc BigPack settings.")},
        {type="button",name=tr("BigPack Einstellungen oeffnen","Open BigPack settings"),func=function()command("/havocbigpacksettings","")end,width="full"},
        {type="slider",name=tr("Beute-Anzeigedauer (Sekunden)","Loot display duration (seconds)"),min=2,max=15,step=1,getFunc=function()return feed.duration end,setFunc=function(v)command("/havocbigpackbeute","duration "..v)end,default=7},
    })
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Settings",EVENT_ADD_ON_LOADED)
    create()
    EM:RegisterForEvent(ADDON.."OptionalSettings",EVENT_PLAYER_ACTIVATED,optionalEntry)
    SLASH_COMMANDS["/havocbigpacksettings"]=function()
        if SCENE_MANAGER:IsShowing(SCENE) then SCENE_MANAGER:Hide(SCENE) else SCENE_MANAGER:Show(SCENE) end
    end
end
EM:RegisterForEvent(ADDON.."Settings",EVENT_ADD_ON_LOADED,loaded)
