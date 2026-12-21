-- Original implementation. No game files are modified.
XBN = {name="XBuildNavigator", title="XBuild Navigator", version="8.2.0", errors={}, frames={}}
local X = XBN
X.art = "XBuildNavigator/art/"
X.themes = {"Chronik", "Eclipse", "Aether", "Nexus", "Fantasy", "Realm", "ESO"}
X.frameDefs = {
    {"player","Spieler",480,196,.025,.075}, {"target","Ziel",480,196,.36,.075},
    {"front","Fähigkeiten 1",570,115,.50,.89}, {"back","Fähigkeiten 2",570,115,.50,.765},
    {"buffs","Spieler-Effekte",430,83,.035,.26}, {"debuffs","Ziel-Effekte",430,83,.32,.29},
    {"group","Gruppe",360,385,.035,.45}, {"quest","Questtracker",420,276,.97,.40},
    {"npc","NPC-Hinweis",360,84,.50,.58}, {"mini","Mini-Map",320,420,.97,.035},
    {"plan","Build-Fortschritt",380,170,.97,.70},
    {"inventory","Ausrüstungs-Analyse",1000,620,.50,.33},
    {"damage","Kampfzahlen",600,300,.50,.40},
    {"rotation","Rotationshelfer",390,94,.50,.65},
    {"xp","Erfahrung",530,66,.50,.995}, {"weapon","Gift & Verzauberung",430,176,.035,.80},
    {"meter","Kampfmonitor",360,216,.74,.66}, {"alert","Warnung",460,68,.50,.32},
    {"quickslot","Schnellslot",182,115,.73,.89}, {"lexicon","Loot-Lexikon",640,448,.50,.31},
    {"route","Navigation",320,98,.97,.46}, {"loot","Letzte Beute",360,134,.025,.62},
    {"stats","Build-Labor",630,440,.50,.30}, {"checklist","Build-Aufgaben",500,340,.50,.28},
    {"report","Kampfbericht",570,400,.50,.25}, {"utility","Expeditionsstatus",320,150,.025,.91}, {"menu","XBuild-Zentrale",1040,560,.50,.40}, {"dungeon","Dungeon-Loot-Lexikon",1120,660,.50,.41},
    {"gear","Ausrüstungs-Labor",1080,620,.50,.36}, {"wishlist","Wunschliste",640,400,.50,.31},
    {"session","Sitzungs- und Farmstatistik",680,440,.50,.30}, {"replay","Kampfverlauf & Todesanalyse",780,470,.50,.30},
    {"boss","Boss-Leben",570,156,.72,.06}, {"cooldowns","Cooldown-Zentrale",360,234,.73,.38},
    {"dialog","Dialog-Lesefenster",820,250,.50,.025}, {"sceneinfo","Menü-Status",700,88,.50,.015},
    {"notice","Hinweise",540,94,.50,.18}
}
X.slotDefs = {
    {"head","Kopf","EQUIP_SLOT_HEAD"}, {"shoulder","Schulter","EQUIP_SLOT_SHOULDERS"},
    {"chest","Brust","EQUIP_SLOT_CHEST"}, {"hand","Hände","EQUIP_SLOT_HAND"},
    {"waist","Gürtel","EQUIP_SLOT_WAIST"}, {"legs","Beine","EQUIP_SLOT_LEGS"},
    {"feet","Füße","EQUIP_SLOT_FEET"}, {"neck","Hals","EQUIP_SLOT_NECK"},
    {"ring1","Ring 1","EQUIP_SLOT_RING1"}, {"ring2","Ring 2","EQUIP_SLOT_RING2"},
    {"main","Hauptwaffe 1","EQUIP_SLOT_MAIN_HAND"}, {"off","Nebenwaffe 1","EQUIP_SLOT_OFF_HAND"},
    {"main2","Hauptwaffe 2","EQUIP_SLOT_BACKUP_MAIN"}, {"off2","Nebenwaffe 2","EQUIP_SLOT_BACKUP_OFF"}
}
X.categories = {"Material", "Ausrüstung", "Station", "Dungeon", "Mythisch", "Händler", "Loot", "Reiseziel"}
X.icons = {Material="material.dds",["Ausrüstung"]="gear.dds",Station="station.dds",Dungeon="dungeon.dds",
    Mythisch="mythic.dds",["Händler"]="merchant.dds",Loot="loot.dds",Reiseziel="travel.dds"}
function X.Copy(t)
    if type(t)~="table" then return t end
    local out={} for k,v in pairs(t) do out[k]=X.Copy(v) end return out
end
function X.Clamp(n,a,b) return math.max(a,math.min(b,tonumber(n) or a)) end
function X.Trim(s) return (tostring(s or ""):gsub("^%s+",""):gsub("%s+$","")) end
function X.Normalize(s)
    s=X.Trim(s):gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):gsub("%^%a+","")
    if zo_strlower then s=zo_strlower(s) else s=s:lower():gsub("Ä","ä"):gsub("Ö","ö"):gsub("Ü","ü") end
    return s
end
function X.Contains(s,q) q=X.Normalize(q); return q~="" and X.Normalize(s):find(q,1,true)~=nil end
function X.Clean(s) if zo_strformat and SI_TOOLTIP_ITEM_NAME then return zo_strformat(SI_TOOLTIP_ITEM_NAME,tostring(s or "")) end return tostring(s or "") end
function X.Say(s) if d then d("|c70D7CDXBuild|r: "..tostring(s)) end end
function X.Report(key,err) if not X.errors[key] then X.errors[key]=tostring(err); X.Say(key..": "..tostring(err)) end end
function X.Try(key,fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e,f,g,h,i,j,k,l,m = pcall(fn,...)
    if not ok then X.Report(key,a); return nil end
    return a,b,c,d,e,f,g,h,i,j,k,l,m
end
function X.NewBuild(name)
    return {name=name,slots={},materials={},class="",subclasses="",attributes={},champion="",skills1={},skills2={},notes=""}
end
-- Reference composition at 1920 × 1080. All positions are independent
-- normalized anchors (not fixed physical pixels) and use the same common
-- fit scale at every aspect ratio. Reserve the top center for ESO's compass
-- and the bottom-left for ESO's native chat. Panels with no data stay hidden.
local frameById={}
for _,def in ipairs(X.frameDefs)do frameById[def[1]]=def end
X.standardHUDOrder={"player","target","buffs","debuffs","group","boss","mini","route","quest","weapon","utility","rotation","back","front","quickslot","xp","meter","plan","alert","damage"}
X.optionalHUD={plan=true,rotation=true,meter=true,utility=true,route=true}
local optionalFlags={rotation="rotationEnabled",meter="combatMeter",utility="utilityHUD",route="routeHUD"}
local standardPlacement={
    player={48,54,112},target={408,54,112},
    buffs={48,207,110},debuffs={408,207,110},
    group={48,285,110},boss={890,76,108},
    mini={1648,44,110},route={1648,354,108},quest={1578,442,108},
    weapon={48,578,110},utility={48,724,106},
    rotation={823,735,110},back={760,815,110},front={760,913,110},
    quickslot={1178,913,108},xp={774,1010,110},
    meter={1620,653,110},plan={1606,898,108},
    alert={799,277,110},damage={750,405,100},
}
local function atReference(layout,id,x,y,font)
    local def=frameById[id];local p=layout[id]
    p.x=X.Clamp(x/(1920-def[3]*p.scale),0,1)
    p.y=X.Clamp(y/(1080-def[4]*p.scale),0,1)
    p.font=font or 100
end
function X.DefaultLayout(theme)
    local l={}
    -- Large interactive sheets use centered positions; they are exclusive
    -- detail views opened only on request, never part of the default HUD.
    for _,def in ipairs(X.frameDefs)do
        l[def[1]]={x=.5,y=.48,scale=.70,opacity=100,skinOpacity=100,font=105,visibility="Immer",show=true}
    end
    for id,pos in pairs(standardPlacement)do atReference(l,id,pos[1],pos[2],pos[3])end
    for id in pairs(X.optionalHUD)do l[id].show=false end
    -- Native-only duplicates stay retired. Their geometry remains available
    -- for compatibility with old saved profiles but never appears in play.
    for _,id in ipairs({"npc","loot","cooldowns","dialog","sceneinfo","notice"})do
        local d=frameById[id];l[id].x=d[5];l[id].y=d[6]
    end
    return l
end
-- First 8.2 startup selects the arranged standard profile. Old standard
-- positions and previous profile selection are saved independently, so no
-- build, statistics, or individually adjusted layout is lost.
function X.MigrateStarterLayout()
    local d=X.db
    if not d or d.layoutPresetRevision>=1 then return end
    if not d.layoutBefore82 then
        d.layoutBefore82={layouts=X.Copy(d.layouts),profile=d.layoutProfile,automatic=d.autoLayouts}
    end
    for _,theme in ipairs(X.themes)do d.layouts[theme]=X.DefaultLayout(theme)end
    d.layoutProfile="Standard";d.autoLayouts=false;X.activeLayoutProfile="Standard"
    d.closeQuestDialog=false -- normal NPC audio and response flow by default
    d.layoutPresetRevision=1
end
function X.RestorePreviousPlacement()
    local b=X.db and X.db.layoutBefore82
    local old=b and b.layouts and b.layouts[X.db.theme]
    if type(old)~="table"then X.Say("Kein älteres Layout für dieses Design gespeichert.");return false end
    X.db.layouts[X.db.theme]=X.Merge(X.Copy(old),X.DefaultLayout(X.db.theme))
    X.db.layoutProfile="Standard";X.db.autoLayouts=false;X.activeLayoutProfile="Standard"
    if X.ApplyLayout then X.ApplyLayout()end
    if X.SyncNativeHUD then X.SyncNativeHUD()end
    if X.RefreshHUDNow then X.RefreshHUDNow()end
    X.Say("Vorherige Standardpositionen wiederhergestellt.");return true
end
function X.CloseStartupWindows()
    for _,id in ipairs({"menu","inventory","dungeon","gear","wishlist","session","replay","stats","checklist","report","lexicon"})do
        X.db[id.."Open"]=false
    end
end
function X.ArrangeStandardLayout()
    if not X.db then return end
    X.db.layoutProfile="Standard";X.db.autoLayouts=false;X.activeLayoutProfile="Standard"
    X.LayoutPreset("TV")
    if X.RefreshHUDNow then X.RefreshHUDNow()end
end
function X.Defaults()
    return {theme="Chronik",uiMode="Chronik",uiChoices={},nativeSkins={},nativePanelArt=true,nativeSkinIntensity=100,uiMotion=true,soundEnabled=true,soundBuff=true,soundMaintenance=true,soundRecord=true,maintenance={autoCharge=false,chargeInCombat=true,chargeThreshold=0,gemReserve=0,autoRepair=false,repairInCombat=false,repairThreshold=30,kitReserve=0,vendorRepair=false,vendorLimit=500,goldReserve=1000,chat=true,stats={charges=0,kits=0,vendorRepairs=0,gold=0}},hud=true,hudRecoveryRevision=0,hudLayoutRecovery=0,layoutPresetRevision=0,nativeRecoverySettings={},preview=false,miniZoom=4,pinScale=100,pins=true,
        trackedOnly=true,recordLoot=true,questIcons=true,nativeHeads=true,showAllLoot=false,
        hudRevision=0,layoutProfile="Standard",autoLayouts=false,layoutProfiles={},performance="Ausgewogen",gearOpen=false,gearSelected=1,wishlistOpen=false,wishes={},wishSelected=1,favorites={},favoriteOnly=false,showFavorites=true,materialFilter="Alle",savedTours={},sessionOpen=false,replayOpen=false,replayMode="Kampfverlauf",deathHistory={},bossJournal={},bossNotes={},bossHUD=true,cooldownHUD=false,shieldStrip=true,incomingHealing=true,clockEnabled=true,clockSeconds=false,targetResources=true,weaponFX=true,menuOpen=false,dungeonOpen=false,dungeonSearch="",dungeonType="Alle",dungeonGroup=0,dungeonSet=0,dungeonMode="Setboni",dungeonPage=1,inventoryCategory="Alle",inventoryQuality="Alle",inventorySelected=1,fontScale=100,hotbarMode="Aktiv",mapQuality=24,showShield=true,
        statsOpen=false,checklistOpen=false,reportOpen=false,utilityHUD=true,combatHistory={},buildCombatRecords={},reportAbilityPage=1,reportMetric="Schaden",bossMechanics=true,bossCombatLog={},dpsRecords={count=0,bestDPS=0,bestDamage=0,longest=0,bestHit=0},dpsLast={},reportIndex=1,tourLength=10,farmTour={map=0,index=1,points={}},barAnimation=true,barDeltas=true,lowWarning=true,warningThreshold=25,combatMeter=true,combatFocus=false,combatFilter="Alle",
        pinStyle="3D",lexiconOpen=false,lexiconMode="Eigene Funde",lexiconSearch="",lexiconCategory="Alle",lexiconPage=1,lexiconRecent=true,pinShowSelection=true,lootFeed=true,routeHUD=true,fontStyle="Klar",portraitMode="Klasse",replaceNative=true,questCustom=true,questSize=72,
        combatNumbers=true,damageSize=40,damageStyle="Runisch",inventoryOpen=false,inventoryFilter="",inventoryBag="Alle",inventorySort="Name",inventoryPage=1,
        rotationEnabled=false,rotationOrder="1,2,3,4,5,6",rotationAuto=true,rotationMode="Intelligent",rotationRefresh=3,actionCosts=true,buffExpiry=5,buffSort=true,weaponHand="Hauptwaffe",chargeWarning=20,poisonWarning=20,weaponAlerts=true,routeOptimize=true,
        dialogMode="Kompakt",dialogOptions=false,closeQuestDialog=false,compactQuestDialog=true,questWindowScale=85,sceneHUD=false,notices=true,zoneNotices=true,questNotices=true,noticeSeconds=5,questLimit=3,questMode="Übersicht",questCounters=true,questDetailPage=1,questTrackedOnly=true,compactLists=true,groupLimit=6,miniCompass=true,miniCoordinates=true,miniZone=true,miniPOI=true,miniWaypoint=true,barSpeed="Normal",damageTrail=true,resourceText="Wert + Prozent",snapLayout=false,
        miniPointerSize=48,miniPointer=true,miniQuests=true,miniHeading="Spieler",graphics={enabled=false,profile="Natural",profiles={}},previewDim=true,layouts={Chronik=X.DefaultLayout("Chronik"),Eclipse=X.DefaultLayout("Eclipse"),Aether=X.DefaultLayout("Aether"),Nexus=X.DefaultLayout("Nexus"),Fantasy=X.DefaultLayout("Fantasy"),Realm=X.DefaultLayout("Realm"),ESO=X.DefaultLayout("ESO")},
        profiles={["PvP"]=X.NewBuild("PvP"),["PvE"]=X.NewBuild("PvE")},active="PvP",
        discoveries={},search="",filters={Material=true,["Ausrüstung"]=true,Station=true,Dungeon=true,
            Mythisch=true,["Händler"]=true,Loot=true,Reiseziel=true},maxPoints=6000}
end
function X.Merge(target, defaults)
    for k,v in pairs(defaults) do
        if target[k]==nil or type(target[k])~=type(v) then target[k]=X.Copy(v)
        elseif type(v)=="table" then X.Merge(target[k],v) end
    end
    return target
end
local function migrateLegacy()
    if X.db.hudRevision>=6 then return end
    if X.db.hudRevision==5 then X.db.hudRevision=6;return end
    if X.db.hudRevision==4 then
        for theme,layout in pairs(X.db.layouts) do
            if layout.route and math.abs(layout.route.y-.405)<.001 then layout.route.y=.46 end
            if theme~="Realm" and layout.debuffs and (math.abs(layout.debuffs.y-.22)<.001 or math.abs(layout.debuffs.y-.24)<.001 or math.abs(layout.debuffs.y-.25)<.001) then layout.debuffs.y=.29 end
        end
        X.db.hudRevision=6;return
    end
    -- Per-theme layouts and earlier builds are retained.
    X.db.preAetherTheme=X.db.theme
    if not X.db.previousHUD then X.db.previousHUD={theme=X.db.theme,layouts=X.Copy(X.db.layouts)} end
    X.db.theme="Aether";X.db.hudRevision=6
end
local function migrateEclipse()
    if X.db.hudRevision>=7 then return end
    local old=X.db.theme
    migrateLegacy()
    if old~="Eclipse" and old~="ESO" then
        local source=X.db.layouts[old] and old or X.db.theme
        X.db.preEclipseTheme=old
        -- Preserve the previous design, custom positions and contextual profiles.
        X.db.layouts.Eclipse=X.Merge(X.Copy(X.db.layouts[source]),X.DefaultLayout("Eclipse"))
        if X.db.layoutProfiles[source] then X.db.layoutProfiles.Eclipse=X.Copy(X.db.layoutProfiles[source]) end
        X.db.theme="Eclipse"
    elseif old=="Eclipse" or old=="ESO" then
        X.db.theme=old
    end
    for theme,bucket in pairs(X.db.layoutProfiles) do
        for _,layout in pairs(bucket) do X.Merge(layout,X.DefaultLayout(theme)) end
    end
    X.db.hudRevision=7
end
function X.MigrateHUD()
    if X.db.hudRevision>=9 then return end
    local rev=X.db.hudRevision
    local original=X.db.theme
    if original~="Chronik" then migrateEclipse() end
    local function standardScale(layout,theme)
        X.Merge(layout,X.DefaultLayout(theme))
        for id,p in pairs(layout) do
            -- Only migrate known old defaults; preserve intentionally changed sizes.
            if p.scale==1 or (id=="boss" and p.scale==.88) or (id=="utility" and p.scale==.88) or (id=="route" and p.scale==.85) then p.scale=.70 end
        end
    end
    if rev>0 then
        for theme,layout in pairs(X.db.layouts)do standardScale(layout,theme)end
        for theme,bucket in pairs(X.db.layoutProfiles)do for _,layout in pairs(bucket)do standardScale(layout,theme)end end
    end
    if X.db.theme=="Eclipse" then
        X.db.preChronikTheme=original~="Eclipse" and original or "Eclipse"
        X.db.layouts.Chronik=X.Merge(X.Copy(X.db.layouts.Eclipse),X.DefaultLayout("Chronik"))
        if X.db.layoutProfiles.Eclipse then X.db.layoutProfiles.Chronik=X.Copy(X.db.layoutProfiles.Eclipse) end
        X.db.theme="Chronik"
    end
    if X.db.questSize==56 then X.db.questSize=72 end
    X.db.preview=false
    if X.db.theme=="ESO" then X.db.uiMode="ESO" elseif not X.db.replaceNative then X.db.uiMode="Hybrid" end
    X.db.hudRevision=9
end
function X.RestorePreviousHUD()
    local chronik=X.db.preChronikTheme
    if chronik and X.db.layouts[chronik] then X.SetTheme(chronik);return end
    local prior=X.db.preEclipseTheme
    if prior and prior~="Eclipse" and X.db.layouts[prior] then X.SetTheme(prior);return end
    local old=X.db.preAetherTheme
    if old and old~="Aether" and X.db.layouts[old] then X.SetTheme(old);return end
    local saved=X.db.previousHUD
    if saved and saved.theme and X.db.layouts[saved.theme] then X.SetTheme(saved.theme) else X.SetTheme("Fantasy") end
end
function X.LayoutPreset(name)
    local l=X.DefaultLayout(X.db.theme)
    if name=="Kompakt" then
        for id,p in pairs(l) do p.scale=.60 end
        l.plan.show=false;l.loot.show=false;l.route.show=false;l.utility.show=false
    elseif name=="Kampf" then
        l.quest.show=false;l.plan.show=false;l.loot.show=false;l.group.scale=.60
        atReference(l,"player",390,790,112);atReference(l,"target",1330,760,112)
        atReference(l,"buffs",390,715,110);atReference(l,"debuffs",1330,685,110)
    end
    X.SetLayoutTable(l)
    if X.ApplyLayout then X.ApplyLayout() end
    if X.SyncNativeHUD then X.SyncNativeHUD() end
    if X.RefreshHUDNow then X.RefreshHUDNow()end
end
function X.Build() return X.db.profiles[X.db.active] end
function X.Layout()
    local theme=X.db.theme
    if not X.db.layouts[theme] then X.db.layouts[theme]=X.DefaultLayout(theme) end
    local name=X.activeLayoutProfile or X.db.layoutProfile or "Standard"
    if name=="Standard" then return X.db.layouts[theme] end
    X.db.layoutProfiles[theme]=X.db.layoutProfiles[theme] or {}
    local bucket=X.db.layoutProfiles[theme]
    if not bucket[name] then
        local l=X.Copy(X.db.layouts[theme])
        if name=="Kampf" or name=="PvP" or name=="Dungeon" then l.quest.show=false;l.plan.show=false;l.loot.show=false end
        if name=="Dungeon" then l.group.show=true;l.boss.show=true end
        bucket[name]=l
    end
    return bucket[name]
end
function X.SetLayoutTable(l)
    local theme=X.db.theme;local name=X.activeLayoutProfile or X.db.layoutProfile or "Standard"
    if name=="Standard" then X.db.layouts[theme]=l
    else X.db.layoutProfiles[theme]=X.db.layoutProfiles[theme] or {};X.db.layoutProfiles[theme][name]=l end
end
function X.Changed() if X.Invalidate then X.Invalidate() end end
function X.Now() return GetFrameTimeSeconds and GetFrameTimeSeconds() or 0 end
function X.InCombat() if IsUnitInCombat then return IsUnitInCombat("player")==true end;return X.playerCombat==true end
function X.CreateBuild(name)
    name=X.Trim(name):sub(1,48)
    if name=="" or X.db.profiles[name] then return false end
    local n=0 for _ in pairs(X.db.profiles) do n=n+1 end
    if n>=30 then X.Say("Maximal 30 Builds."); return false end
    X.db.profiles[name]=X.NewBuild(name); X.db.active=name; X.Changed(); return true
end
function X.SelectBuild(name)
    if X.db.profiles[name] then X.db.active=name; X.Changed(); return true end
    return false
end
function X.ValidPosition(x,y)
    return type(x)=="number" and type(y)=="number" and x==x and y==y and x>=0 and x<=1 and y>=0 and y<=1
end
function X.Distance2(a,b,c,d) return (a-c)^2+(b-d)^2 end
function X.NearRoute(points,x,y,limit)
    local remain={} for _,p in ipairs(points) do remain[#remain+1]=p end
    local route={} limit=math.min(limit or 10,#remain)
    for i=1,limit do
        local best,dist
        for j,p in ipairs(remain) do
            local d=X.Distance2(x,y,p.x,p.y)
            if not dist or d<dist then best=j;dist=d end
        end
        local p=table.remove(remain,best); route[#route+1]=p; x=p.x;y=p.y
    end
    return route
end
function X.SetTheme(theme)
    if theme~="Chronik" and theme~="Eclipse" and theme~="Aether" and theme~="Nexus" and theme~="Fantasy" and theme~="Realm" and theme~="ESO" then return end
    if theme=="ESO" then X.db.uiMode="ESO" elseif X.db.uiMode=="ESO" then X.db.uiMode="Chronik" end
    X.db.theme=theme
    X.pinDirty=true
    if X.ApplyLayout then X.ApplyLayout() end
    if X.PaintTheme then X.PaintTheme() end
    if X.RefreshPreviewStyle then X.RefreshPreviewStyle() end
    if X.QueueFloatingMarkers then X.QueueFloatingMarkers() end
    if X.SyncNativeHUD then X.SyncNativeHUD() end
    if X.RefreshHUDNow then X.RefreshHUDNow()end
end
function X.SetLayout(id,key,v)
    local l=X.Layout()[id]; if not l then return end
    if key=="x" or key=="y" then v=X.Clamp(v,0,1);if X.db.snapLayout then v=math.floor(v*20+.5)/20 end
    elseif key=="scale" then v=X.Clamp(v,.4,2.4)
    elseif key=="opacity" then v=X.Clamp(v,15,100)
    elseif key=="skinOpacity" then v=X.Clamp(v,0,100)
    elseif key=="font" then v=X.Clamp(v,80,150)
    elseif key=="visibility" then if v~="Immer" and v~="Im Kampf" and v~="Außer Kampf" then return end
    elseif key=="show" then v=not not v
    else return end
    l[key]=v
    if key=="show" and v and optionalFlags[id] then X.db[optionalFlags[id]]=true end
    if key=="show" and not v and X.frames[id] then X.frames[id].root:SetHidden(true) end
    if X.ApplyElementLayout then X.ApplyElementLayout(id,key) elseif X.ApplyLayout then X.ApplyLayout() end
    if (key=="visibility" or key=="show") and X.SyncNativeHUD then X.SyncNativeHUD() end
end

-- Consistent visibility rules; preview never changes native input.
function X.FrameWanted(id)
    local p=X.Layout()[id];if not p or not p.show then return false end
    if X.db.preview and not X.HudShowing() then return true end
    if p.visibility=="Im Kampf" then return X.InCombat() end
    if p.visibility=="Außer Kampf" then return not X.InCombat() end
    return true
end

function X.FrameAllowed(id)
    return X.FrameWanted(id) and (not X.ReplacementReady or X.ReplacementReady(id))
end

function X.SetAllScales(v)
    for _,p in pairs(X.Layout()) do p.scale=X.Clamp(v,.4,2.4) end
    if X.ApplyLayout then X.ApplyLayout() end
end
