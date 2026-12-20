-- Original implementation. No game files are modified.
XBN = {name="XBuildNavigator", title="XBuild Navigator", version="6.0.0", errors={}, frames={}}
local X = XBN
X.art = "XBuildNavigator/art/"
X.themes = {"Eclipse", "Aether", "Nexus", "Fantasy", "Realm", "ESO"}
X.frameDefs = {
    {"player","Spieler",480,196,.025,.075}, {"target","Ziel",480,196,.36,.075},
    {"front","Fähigkeiten 1",570,115,.50,.89}, {"back","Fähigkeiten 2",570,115,.50,.765},
    {"buffs","Spieler-Effekte",430,83,.035,.26}, {"debuffs","Ziel-Effekte",430,83,.32,.29},
    {"group","Gruppe",360,385,.035,.45}, {"quest","Questtracker",420,276,.97,.40},
    {"npc","NPC-Hinweis",360,84,.50,.58}, {"mini","Mini-Map",320,420,.97,.035},
    {"plan","Build-Fortschritt",380,170,.97,.70},
    {"inventory","Inventar",1000,620,.50,.33},
    {"damage","Kampfzahlen",600,300,.50,.40},
    {"rotation","Rotationshelfer",390,94,.50,.65},
    {"xp","Erfahrung",530,66,.50,.995}, {"weapon","Gift & Verzauberung",430,176,.035,.80},
    {"meter","Kampfmonitor",360,216,.74,.66}, {"alert","Warnung",460,68,.50,.32},
    {"quickslot","Schnellslot",182,115,.73,.89}, {"lexicon","Loot-Lexikon",640,448,.50,.31},
    {"route","Navigation",320,98,.97,.46}, {"loot","Letzte Beute",360,134,.025,.62},
    {"stats","Build-Labor",630,440,.50,.30}, {"checklist","Build-Aufgaben",500,340,.50,.28},
    {"report","Kampfbericht",570,400,.50,.25}, {"utility","Expeditionsstatus",320,150,.025,.91}, {"menu","Zentrale",1040,560,.50,.40}, {"dungeon","Dungeon-Browser",1120,660,.50,.41},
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
function X.DefaultLayout(theme)
    local l={}
    for _,def in ipairs(X.frameDefs) do
        l[def[1]]={x=def[5],y=def[6],scale=1,opacity=100,skinOpacity=100,font=100,visibility="Immer",show=true}
    end
    if theme=="Realm" then
        l.player.x=.035; l.player.y=.60; l.target.x=.32; l.target.y=.60
        l.buffs.x=.035; l.buffs.y=.45; l.debuffs.x=.32; l.debuffs.y=.45
        l.group.y=.20
    end
    l.inventory.show=true; l.rotation.show=true; l.damage.show=true;l.boss.scale=.88
    if theme=="Nexus" or theme=="Aether" or theme=="Eclipse" then
        l.player.x=.025;l.target.x=.36;l.buffs.y=.29;l.debuffs.x=.36;l.debuffs.y=.29
        l.group.y=.42;l.weapon.y=.82;l.plan.y=.77;l.quest.y=.57
        l.loot.y=.66;l.loot.show=true
    end
    if theme=="Aether" or theme=="Eclipse" then
        l.player.x=.035;l.player.y=.07;l.target.x=.37;l.target.y=.07
        l.buffs.x=.035;l.buffs.y=.28;l.debuffs.x=.37;l.debuffs.y=.29
        l.front.y=.89;l.back.y=.765;l.weapon.y=.78
        l.utility.x=.035;l.utility.y=.975;l.utility.scale=.88
        -- Optional detail windows stay closed until requested.
    else l.utility.show=false end
    if theme=="Eclipse" then
        l.player.y=.035;l.target.y=.035;l.buffs.y=.215;l.debuffs.y=.215
        l.group.y=.49;l.quest.y=.57;l.plan.y=.96
        l.weapon.y=.85;l.route.y=.39;l.route.scale=.85
        l.loot.y=.74;l.utility.show=false
    end
    return l
end
function X.Defaults()
    return {theme="Eclipse",hud=true,preview=false,miniZoom=4,pinScale=100,pins=true,
        trackedOnly=true,recordLoot=true,questIcons=true,nativeHeads=true,showAllLoot=false,
        hudRevision=0,layoutProfile="Standard",autoLayouts=false,layoutProfiles={},performance="Ausgewogen",gearOpen=false,gearSelected=1,wishlistOpen=false,wishes={},wishSelected=1,favorites={},favoriteOnly=false,showFavorites=true,materialFilter="Alle",savedTours={},sessionOpen=false,replayOpen=false,replayMode="Kampfverlauf",deathHistory={},bossJournal={},bossNotes={},bossHUD=true,cooldownHUD=false,shieldStrip=true,incomingHealing=true,clockEnabled=true,clockSeconds=false,targetResources=true,weaponFX=true,menuOpen=false,dungeonOpen=false,dungeonSearch="",dungeonType="Alle",dungeonGroup=0,dungeonSet=0,dungeonMode="Setboni",dungeonPage=1,inventoryCategory="Alle",inventoryQuality="Alle",inventorySelected=1,fontScale=100,hotbarMode="Aktiv",mapQuality=24,showShield=true,
        statsOpen=false,checklistOpen=false,reportOpen=false,utilityHUD=true,combatHistory={},reportIndex=1,tourLength=10,farmTour={map=0,index=1,points={}},barAnimation=true,barDeltas=true,lowWarning=true,warningThreshold=25,combatMeter=true,combatFocus=false,combatFilter="Alle",
        pinStyle="3D",lexiconOpen=false,lexiconMode="Eigene Funde",lexiconSearch="",lexiconCategory="Alle",lexiconPage=1,lexiconRecent=true,pinShowSelection=true,lootFeed=true,routeHUD=true,fontStyle="Klar",portraitMode="Klasse",replaceNative=true,questCustom=true,questSize=56,
        combatNumbers=true,damageSize=40,damageStyle="Runisch",inventoryOpen=false,inventoryFilter="",inventoryBag="Alle",inventorySort="Name",inventoryPage=1,
        rotationEnabled=false,rotationOrder="1,2,3,4,5,6",rotationAuto=true,
        dialogMode="Kompakt",dialogOptions=false,closeQuestDialog=true,sceneHUD=false,notices=true,zoneNotices=true,questNotices=true,noticeSeconds=5,questLimit=3,questMode="Übersicht",questCounters=true,questTrackedOnly=true,compactLists=true,groupLimit=6,miniCompass=true,miniCoordinates=true,miniZone=true,miniPOI=true,miniWaypoint=true,barSpeed="Normal",damageTrail=true,resourceText="Wert + Prozent",snapLayout=false,
        layouts={Eclipse=X.DefaultLayout("Eclipse"),Aether=X.DefaultLayout("Aether"),Nexus=X.DefaultLayout("Nexus"),Fantasy=X.DefaultLayout("Fantasy"),Realm=X.DefaultLayout("Realm"),ESO=X.DefaultLayout("ESO")},
        profiles={["PvP"]=X.NewBuild("PvP"),["PvE"]=X.NewBuild("PvE")},active="PvP",
        discoveries={},search="",filters={Material=true,["Ausrüstung"]=true,Station=true,Dungeon=true,
            Mythisch=true,["Händler"]=true,Loot=true,Reiseziel=true},maxPoints=6000}
end
function X.Merge(target, defaults)
    for k,v in pairs(defaults) do
        if target[k]==nil then target[k]=X.Copy(v)
        elseif type(v)=="table" and type(target[k])=="table" then X.Merge(target[k],v) end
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
function X.MigrateHUD()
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
function X.RestorePreviousHUD()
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
        for id,p in pairs(l) do p.scale=.86 end
        l.plan.show=false;l.loot.show=false;l.route.show=false;l.utility.show=false
    elseif name=="Kampf" then
        l.quest.show=false;l.plan.show=false;l.loot.show=false;l.group.scale=.85
        l.player.x=.19;l.player.y=.60;l.target.x=.55;l.target.y=.60
        l.buffs.x=.19;l.buffs.y=.44;l.debuffs.x=.55;l.debuffs.y=.44
    end
    X.SetLayoutTable(l)
    if X.ApplyLayout then X.ApplyLayout() end
    if X.SyncNativeHUD then X.SyncNativeHUD() end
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
    if theme~="Eclipse" and theme~="Aether" and theme~="Nexus" and theme~="Fantasy" and theme~="Realm" and theme~="ESO" then return end
    X.db.theme=theme
    if X.ApplyLayout then X.ApplyLayout() end
    if X.PaintTheme then X.PaintTheme() end
    if X.SyncNativeHUD then X.SyncNativeHUD() end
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
    l[key]=v; if X.ApplyLayout then X.ApplyLayout() end
    if (key=="visibility" or key=="show") and X.SyncNativeHUD then X.SyncNativeHUD() end
end

-- Consistent visibility rules; preview never changes native input.
function X.FrameAllowed(id)
    local p=X.Layout()[id];if not p or not p.show then return false end
    if X.db.preview and not X.HudShowing() then return true end
    if p.visibility=="Im Kampf" then return X.InCombat() end
    if p.visibility=="Außer Kampf" then return not X.InCombat() end
    return true
end
