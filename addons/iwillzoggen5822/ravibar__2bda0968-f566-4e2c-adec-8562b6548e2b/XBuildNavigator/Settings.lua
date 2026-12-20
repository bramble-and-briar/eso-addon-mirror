local X=XBN
local function currentGoal() return X.Build().slots[X.editor.slot] end
function X.ApplyQuestIndicators(value)
    X.db.questIcons=value==true
    if SetSetting and SETTING_TYPE_UI and UI_SETTING_SHOW_QUEST_BESTOWER_INDICATORS then
        SetSetting(SETTING_TYPE_UI,UI_SETTING_SHOW_QUEST_BESTOWER_INDICATORS,value and "1" or "0")
    end
end
function X.InitSettings()
    X.editor={slot="head",setSearch="",materialName="",materialQty=1,materialSelect="",newBuild="",recipeSearch="",recipe=nil,recipeRuns=1,
        mapName="",mapCategory="Material",layout="player"}
    local h=LibHarvensAddonSettings or LibVotans
    if not h or not h.AddAddon then X.Say("Für das Controller-Menü LibVotans installieren. /xbn help bleibt verfügbar.");return end
    local panel
    local panels={}
    X.settingsPanels=panels
    local groupNames={
        hud="XBuild 01 · HUD & Zentrale",inventory="XBuild 02 · Inventar",build="XBuild 03 · Build-Planer",
        map="XBuild 04 · Karte & Loot",combat="XBuild 05 · Kampf",layout="XBuild 06 · Layout & Diagnose",scenes="XBuild 07 · Dialog, Quests & Szenen"
    }
    local groups={
        ["HUD & Mini-Map"]="hud",["Dialog & Szenen"]="scenes",["Quest- und Gruppen-HUD"]="scenes",["Hinweise und Erkundung"]="scenes",["Layout-Editor"]="layout",["Rotationshelfer"]="combat",
        ["Inventar-Übersicht"]="inventory",["Build-Profile"]="build",["Build-Labor / Aufgaben"]="build",
        ["Kampfbericht"]="combat",["Ausrüstung planen"]="build",["Fähigkeiten planen"]="build",
        ["Materialien und Rezepte"]="build",["Loot-Lexikon"]="map",["Karten-Navigator"]="map",
        ["Farm-Tour"]="map",["Dungeon-Browser"]="map",["Diagnose"]="layout",["HUD-Profile"]="layout",["Visueller Editor"]="build",["Wunschliste"]="inventory",["Sitzungsstatistik"]="inventory",["Kampfverlauf"]="combat",["Karten-Favoriten"]="map"
    }
    for _,key in ipairs({"hud","inventory","build","map","combat","layout","scenes"}) do
        local created=h:AddAddon(groupNames[key],{allowDefaults=false,allowRefresh=true})
        if not created then error("Menübereich nicht verfügbar: "..key)end
        panels[key]=created
    end
    X.settings=panels.hud
    local function section(title)
        panel=panels[groups[title] or "hud"]
        panel:AddSetting({type=h.ST_SECTION or h.ST_LABEL,label=title})
    end
    local function textField(label,tip,get,set)
        panel:AddSetting({type=h.ST_EDIT,label=label,tooltip=tip,getFunction=get,setFunction=set})
    end
    local function toggle(label,tip,get,set)
        panel:AddSetting({type=h.ST_CHECKBOX,label=label,tooltip=tip,getFunction=get,setFunction=set})
    end
    local function slider(label,tip,min,max,step,get,set,unit)
        panel:AddSetting({type=h.ST_SLIDER,label=label,tooltip=tip,min=min,max=max,step=step,getFunction=get,setFunction=set,format="%d",unit=unit or ""})
    end
    local function button(label,tip,fn)
        panel:AddSetting({type=h.ST_BUTTON,label=label,buttonText="Ausführen",tooltip=tip,clickHandler=fn})
    end
    local function pick(label,tip,items,get,set)
        panel:AddSetting({type=h.ST_DROPDOWN,label=label,tooltip=tip,items=items,getFunction=get,
            setFunction=function(_,name,item) set(name,item and item.data) end})
    end
    local function choices(names)
        local list={} for _,v in ipairs(names) do list[#list+1]={name=v,data=v} end return list
    end
    local function slotList()
        local a={} for _,d in ipairs(X.slotDefs) do a[#a+1]={name=d[2],data=d[1]} end return a
    end
    local function slotLabel()
        for _,d in ipairs(X.slotDefs) do if d[1]==X.editor.slot then return d[2] end end return "Kopf"
    end
    local function setGoalField(key,value)
        local g=currentGoal() or {id=0,name="",link="",trait="",enchant=""}
        g[key]=value;X.Build().slots[X.editor.slot]=g;X.Changed()
    end
    section("HUD & Mini-Map")
    toggle("Zentrale im Spiel","Neues Schnellmenü für Inventar, Build, Kampfbericht, Loot und Farm-Tour.",function()return X.db.menuOpen end,function(v)X.db.menuOpen=v;if v then X.db.inventoryOpen=false;X.db.dungeonOpen=false end end)
    pick("Zentrale: Schnellaktion","Öffnet den gewählten Bereich nach Rückkehr ins Spiel.",choices(X.menuLabels),function()return X.editor.menuAction or "Inventar" end,function(v)X.editor.menuAction=v end)
    button("Schnellaktion öffnen","Wird bei Rückkehr zum Spiel geöffnet.",function()
        local a=X.menuLabels
        for i,v in ipairs(a)do if v==(X.editor.menuAction or "Inventar")then X.pendingMenu=i;break end end
    end)
    toggle("Echtzeit-Uhr","Lokale Systemzeit unter der Minikarte, keine Tamriel-Spielzeit.",function()return X.db.clockEnabled end,function(v)X.db.clockEnabled=v;X.UpdateClock()end)
    toggle("Uhr mit Sekunden","Stunden, Minuten und Sekunden.",function()return X.db.clockSeconds end,function(v)X.db.clockSeconds=v;X.UpdateClock()end)
    toggle("Ziel-Ressourcen","Blau und Grün unter dem roten Lebensbalken. Nicht gelieferte Werte erscheinen als Strich.",function()return X.db.targetResources end,function(v)X.db.targetResources=v end)
    toggle("Gift- und Verzauberungs-Leuchtsymbole","Dauerhafte HUD-Symbole beim Tragen entsprechender Gegenstände; keine Änderung von 3D-Waffeneffekten.",function()return X.db.weaponFX end,function(v)X.db.weaponFX=v;X.UpdateEnchantBadges()end)
    pick("UI-Design","Eclipse = dunkle Kupfer-/Jade-Oberfläche. Aether = Gold-/Jade-HUD. Nexus = modernes dunkles HUD. Fantasy = Bronze/Jade. Realm = Silber/Schiefer. ESO = natives HUD.",choices(X.themes),
        function() return X.db.theme end,function(name) X.SetTheme(name) end)
    toggle("HUD aktiv","Schaltet eigene HUD-Elemente zusammen um.",function()return X.db.hud end,function(v)X.db.hud=v;X.SyncNativeHUD() end)
    toggle("Questzeichen über NPCs","Aktiviert ESO-Questgeberzeichen.",function()return X.db.questIcons end,X.ApplyQuestIndicators)
    toggle("Goldene ! / ? Questzeichen","Eigene schwebende Texturen, soweit auf der Plattform unterstützt. Änderung nach /reloadui oder Zonenwechsel.",function()return X.db.questCustom end,function(v)X.db.questCustom=v;X.Say("Questzeichen werden beim nächsten UI-Neuladen bzw. Zonenwechsel gesetzt.")end)
    slider("Questzeichen-Größe","Schwebende Zeichen bei nächstem Zonenwechsel / UI-Neuladen.",32,80,4,function()return X.db.questSize end,function(v)X.db.questSize=v end)
    toggle("Original-Aktionsleiste ausblenden","Blendet native Fähigkeiten und Ressourcen nur in dieser Sitzung aus. Sonderleisten z. B. Werwolf bleiben nativ. Ausschalten stellt die alten Einstellungen wieder her.",function()return X.db.replaceNative end,function(v)X.db.replaceNative=v;X.SyncNativeHUD()end)
    pick("Aktionsleisten","Aktiv zeigt nur die aktuell verwendete Leiste. Beide zeigt auch die zweite Waffenleiste.",choices({"Aktiv","Beide"}),function()return X.db.hotbarMode end,function(v)X.db.hotbarMode=v;X.UpdateCombat();X.SyncNativeHUD()end)
    toggle("Schadensschild","Zeigt den Schildwert, wenn ESO ihn liefert.",function()return X.db.showShield end,function(v)X.db.showShield=v end)
    toggle("Ausrüstungs- und Statusanzeige","Belegte Rucksackplätze, niedrigste Rüstungshaltbarkeit und Latenz.",function()return X.db.utilityHUD end,function(v)X.db.utilityHUD=v end)
    pick("Minikarten-Qualität","Anzahl der Kartenstreifen. Mehr bedeutet weichere Rundung, aber mehr Aufwand.",choices({"16","24","32"}),function()return tostring(X.db.mapQuality)end,function(v)X.db.mapQuality=tonumber(v) or 24;X.Changed()end)
    slider("Schriftgröße","Gemeinsame Textskalierung für alle eigenen HUD-Elemente. Bei sehr hoher Schriftgröße auch die Frame-Größe erhöhen.",80,150,5,function()return X.db.fontScale end,function(v)X.db.fontScale=v;X.RefreshFonts()end,"%")
    pick("Schriftstil","Klar oder klassisch. Zahlen behalten die lesbare Fettschrift.",choices({"Klar","Klassisch"}),function()return X.db.fontStyle end,function(v)X.db.fontStyle=v;X.RefreshFonts()end)
    pick("Porträt","Klassenwappen oder ESO-Silhouette, keine 3D-Gesichtsrenderung.",choices({"Klasse","Silhouette"}),function()return X.db.portraitMode end,function(v)X.db.portraitMode=v end)
    toggle("Eigene Schadenszahlen","Eigener animierter, farbiger Bildschirm-Kampftext aus echten ESO-Kampfereignissen.",function()return X.db.combatNumbers end,function(v)X.db.combatNumbers=v end)
    slider("Kampfzahlen-Größe","Kritische Treffer werden größer dargestellt.",24,64,2,function()return X.db.damageSize end,function(v)X.db.damageSize=v end)
    pick("Kampfzahlen-Schrift","Runischer oder klarer Stil.",choices({"Runisch","Klar"}),function()return X.db.damageStyle end,function(v)X.db.damageStyle=v end)
    button("Altes Layout wiederherstellen","Wechselt zum vorherigen Design mit seinen gespeicherten Positionen.",X.RestorePreviousHUD)
    toggle("Flüssige Balken","Kurze Animation der Füllung mit goldener Schadensspur. Zahlen zeigen stets den echten aktuellen Wert.",function()return X.db.barAnimation end,function(v)X.db.barAnimation=v end)
    toggle("Wertänderungen hervorheben","Farbige Zahlen und Lebensänderung unter dem Porträt.",function()return X.db.barDeltas end,function(v)X.db.barDeltas=v end)
    toggle("Ressourcenwarnung","Warnmeldung bei niedrigem Leben, Magicka oder Ausdauer.",function()return X.db.lowWarning end,function(v)X.db.lowWarning=v end)
    slider("Warnschwelle","Prozent des aktuellen Ressourcenmaximums.",10,50,5,function()return X.db.warningThreshold end,function(v)X.db.warningThreshold=v end,"%")
    toggle("Kampfmonitor","Schaden, Heilung, Krit-Anteil, erlittenen Schaden und DPS aus gelieferten Kampfereignissen anzeigen.",function()return X.db.combatMeter end,function(v)X.db.combatMeter=v;if not v then X.ResetMeter()end end)
    toggle("Kampffokus","Quest-, Build-, Inventar-, Lexikon- und Loot-Panel im Kampf ausblenden.",function()return X.db.combatFocus end,function(v)X.db.combatFocus=v end)
    pick("Kampfzahlen-Filter","Alle eigenen/erlittenen Ereignisse oder nur eine Richtung.",choices({"Alle","Nur ausgehend","Nur erlitten"}),function()return X.db.combatFilter end,function(v)X.db.combatFilter=v end)
    button("Kampfmonitor zurücksetzen","Beginnt eine neue Messung ab dem nächsten Ereignis.",X.ResetMeter)
    button("TV-Layout","Setzt die Positionen dieses Designs auf das gut lesbare Standardlayout.",function()X.LayoutPreset("TV")end)
    button("Kompaktes Layout","Kleinere Rahmen und weniger Nebenpanels.",function()X.LayoutPreset("Kompakt")end)
    button("Kampf-Layout","Ressourcen und Fähigkeiten näher zueinander, Nebenpanels reduziert.",function()X.LayoutPreset("Kampf")end)
    toggle("Vorschau","Zeigt Layout-Rahmen auch außerhalb des HUD, bis die Vorschau abgeschaltet wird.",function()return X.db.preview end,function(v)X.db.preview=v end)
    slider("Mini-Map Zoom","Lokale vergrößerte echte ESO-Karte.",1,12,1,function()return X.db.miniZoom end,function(v)X.db.miniZoom=v end,"×")
    slider("Mini-Map Pin-Größe","Größe der eigenen Pins auf der Mini-Map.",50,175,5,function()return X.db.pinScale end,function(v)X.db.pinScale=v end,"%")
    pick("Balken-Animationstempo","Flüssige Animation, Werte bleiben dabei live.",choices({"Schnell","Normal","Ruhig"}),function()return X.db.barSpeed end,function(v)X.db.barSpeed=v end)
    toggle("Goldene Schadensspur","Zeigt den vorherigen Balkenstand kurz als Spur.",function()return X.db.damageTrail end,function(v)X.db.damageTrail=v end)
    pick("Ressourcenzahlen","Standard: aktuelle Werte, Maximum und Prozent.",choices({"Wert + Prozent","Nur Zahlen","Nur Prozent"}),function()return X.db.resourceText end,function(v)X.db.resourceText=v end)
    toggle("Mini-Map Kompass","N/O/S/W anzeigen.",function()return X.db.miniCompass end,function(v)X.db.miniCompass=v end)
    toggle("Mini-Map Koordinaten","Position und Pin-Anzahl anzeigen.",function()return X.db.miniCoordinates end,function(v)X.db.miniCoordinates=v end)
    toggle("Mini-Map Gebietsname","Kartenname anzeigen.",function()return X.db.miniZone end,function(v)X.db.miniZone=v end)
    toggle("Mini-Map entdeckte Orte","Vom Spiel gemeldete entdeckte Orte.",function()return X.db.miniPOI end,function(v)X.db.miniPOI=v end)
    toggle("Mini-Map Wegpunkt","Den eigenen ESO-Wegpunkt anzeigen.",function()return X.db.miniWaypoint end,function(v)X.db.miniWaypoint=v end)
    section("Dialog & Szenen")
    pick("Dialogfenster","Zusätzliches Lesefenster über dem nativen Dialog. Originale Interaktion bleibt aktiv.",choices({"Kompakt","Nur Quests","Aus"}),function()return X.db.dialogMode end,function(v)X.db.dialogMode=v end)
    toggle("Antworten im Lesefenster","Zeigt gelieferte Antworten als Text, Auswahl bleibt in ESO.",function()return X.db.dialogOptions end,function(v)X.db.dialogOptions=v end)
    toggle("Nach Questannahme Gespräch schließen","Nur nach einem echten NPC-Questangebot und bestätigter Annahme. Keine automatische Annahme. Falls ESO das Schließen nicht erlaubt, bleibt der Originaldialog offen.",function()return X.db.closeQuestDialog end,function(v)X.db.closeQuestDialog=v end)
    toggle("Statusleiste in nativen Menüs","Zusatzzeile in unterstützten Inventar-, Bank-, Händler- und Kartenszenen.",function()return X.db.sceneHUD end,function(v)X.db.sceneHUD=v end)
    section("Quest- und Gruppen-HUD")
    pick("Quest-Ansicht","Übersicht oder Detailansicht einer Quest mit bis zu drei einzelnen Objektiven.",choices({"Übersicht","Details"}),function()return X.db.questMode end,function(v)X.db.questMode=v;X.questFocus=1 end)
    button("Nächste Quest-Details","Wählt die nächste Quest im Add-on, ohne ESO-Tracking zu ändern.",function()X.QuestFocus(1)end)
    button("Vorige Quest-Details","Wählt die vorherige Quest.",function()X.QuestFocus(-1)end)
    slider("Verfolgte Quests","Zeigt bis zu drei tatsächlich verfolgte Quests.",1,3,1,function()return X.db.questLimit end,function(v)X.db.questLimit=v end)
    toggle("Nur verfolgte Quests","Aus = aktive Quests, Hauptquest zuerst, wenn ESO sie meldet.",function()return X.db.questTrackedOnly end,function(v)X.db.questTrackedOnly=v end)
    toggle("Quest-Zielzähler","Tatsächliche sichtbare Ziele mit aktuellen Zahlen und Prozent.",function()return X.db.questCounters end,function(v)X.db.questCounters=v end)
    toggle("Listen dynamisch verkleinern","Quest- und Gruppenrahmen wachsen mit der Anzahl sichtbarer Zeilen.",function()return X.db.compactLists end,function(v)X.db.compactLists=v end)
    slider("Gruppenmitglieder","Maximal sechs sichtbare Mitglieder; originale Gruppensteuerung bleibt unverändert.",1,6,1,function()return X.db.groupLimit end,function(v)X.db.groupLimit=v end)
    section("Hinweise und Erkundung")
    toggle("Hinweiskarten","Eigene kleine, nicht modale Meldungen.",function()return X.db.notices end,function(v)X.db.notices=v end)
    toggle("Quest-Meldungen","Annahme, neue Hauptziele und Abschluss.",function()return X.db.questNotices end,function(v)X.db.questNotices=v end)
    toggle("Gebietswechsel","Meldung bei echtem Gebietswechsel.",function()return X.db.zoneNotices end,function(v)X.db.zoneNotices=v end)
    slider("Anzeigedauer der Hinweise","Sekunden pro Meldekarte.",2,12,1,function()return X.db.noticeSeconds end,function(v)X.db.noticeSeconds=v end,"s")
    section("Layout-Editor")
    local function frameList() local a={} for _,d in ipairs(X.frameDefs) do a[#a+1]={name=d[2],data=d[1]} end return a end
    local function frameName() for _,d in ipairs(X.frameDefs) do if d[1]==X.editor.layout then return d[2] end end return "Spieler" end
    pick("Element bearbeiten","Alle eigenen HUD-Elemente können unabhängig verschoben, skaliert und ausgeblendet werden.",frameList,frameName,function(_,id)if id then X.editor.layout=id end end)
    local function LP()return X.Layout()[X.editor.layout] end
    slider("Position X","0 = links, 100 = rechts.",0,100,1,function()return math.floor(LP().x*100+.5) end,function(v)X.SetLayout(X.editor.layout,"x",v/100)end,"%")
    slider("Position Y","0 = oben, 100 = unten.",0,100,1,function()return math.floor(LP().y*100+.5) end,function(v)X.SetLayout(X.editor.layout,"y",v/100)end,"%")
    slider("Skalierung","Größe dieses Elements. Am Bildschirmrand wird begrenzt.",40,240,5,function()return math.floor(LP().scale*100+.5)end,function(v)X.SetLayout(X.editor.layout,"scale",v/100)end,"%")
    slider("Deckkraft","Transparenz des Elements.",15,100,5,function()return LP().opacity end,function(v)X.SetLayout(X.editor.layout,"opacity",v)end,"%")
    slider("Schrift je Element","Unabhängig von der Rahmengröße. Schrift bleibt auf die Höhe der Felder begrenzt.",80,150,5,function()return LP().font end,function(v)X.SetLayout(X.editor.layout,"font",v)end,"%")
    slider("Rahmen-Deckkraft","Nur Hintergrund und Rahmen, Zahlen bleiben lesbar.",0,100,5,function()return LP().skinOpacity end,function(v)X.SetLayout(X.editor.layout,"skinOpacity",v)end,"%")
    pick("Sichtbarkeit im Kampf","Element immer oder nur im/außerhalb des Kampfes zeigen.",choices({"Immer","Im Kampf","Außer Kampf"}),function()return LP().visibility end,function(v)X.SetLayout(X.editor.layout,"visibility",v)end)
    toggle("Position am Raster ausrichten","5-Prozent-Raster beim Verschieben.",function()return X.db.snapLayout end,function(v)X.db.snapLayout=v end)
    toggle("Element sichtbar","Nur dieses Element ein-/ausblenden.",function()return LP().show end,function(v)X.SetLayout(X.editor.layout,"show",v)end)
    button("Element zurücksetzen","Nur aktuell ausgewähltes Element auf Standard setzen.",function() X.Layout()[X.editor.layout]=X.DefaultLayout(X.db.theme)[X.editor.layout];X.ApplyLayout() end)
    button("Gesamtes Design zurücksetzen","Alle Positionen des aktuellen Designs auf Standard setzen.",function()X.SetLayoutTable(X.DefaultLayout(X.db.theme));X.ApplyLayout()end)
    section("HUD-Profile")
    pick("HUD-Profil","Standard bewahrt die bisherigen Positionen; jede andere Spielsituation hat ein eigenes Layout.",choices(X.profileNames),function()return X.activeLayoutProfile or X.db.layoutProfile end,function(v)X.ChooseLayoutProfile(v)end)
    toggle("Automatische HUD-Profile","PvP, Dungeon, Kampf oder Erkundung über die Spiel-API erkennen.",function()return X.db.autoLayouts end,function(v)X.db.autoLayouts=v;X.UpdateContext(true)end)
    pick("Layout kopieren nach","Kopiert das derzeit aktive Layout in ein anderes Profil, ohne Standard zu überschreiben.",choices({"Erkundung","Kampf","PvE","PvP","Dungeon"}),function()return X.editor.copyLayout or "Kampf"end,function(v)X.editor.copyLayout=v end)
    button("Layout in Zielprofil kopieren","Überschreibt nur das bewusst gewählte Zielprofil.",function()if X.CopyLayoutTo(X.editor.copyLayout or "Kampf")then X.Say("Layout kopiert.")else X.Say("Anderes Zielprofil wählen.")end end)
    pick("Performance-Modus","Sparsam verringert Update-Frequenzen und Inventar-Scanlast.",choices({"Ausgewogen","Sparsam"}),function()return X.db.performance end,function(v)X.db.performance=v;X.ConfigureUpdates()end)
    toggle("Boss-Leben","Zeigt höchstens zwei vom Spiel gemeldete Boss-Einheiten.",function()return X.db.bossHUD end,function(v)X.db.bossHUD=v end)
    toggle("Schadensschild-Streifen","Blauer Schildwert über dem Lebensbalken, skaliert auf Maximalleben.",function()return X.db.shieldStrip end,function(v)X.db.shieldStrip=v end)
    toggle("Erhaltene Heilung","Kurzzeitige echte erhaltene Heilwerte am Spieler-HUD.",function()return X.db.incomingHealing end,function(v)X.db.incomingHealing=v end)
    toggle("Cooldown-Zentrale","Separate Live-Liste der aktiven Waffenleiste.",function()return X.db.cooldownHUD end,function(v)X.db.cooldownHUD=v end)
    section("Rotationshelfer")
    toggle("Rotation anzeigen","Nur Empfehlung. Keine automatisierte Eingabe. Die nächste Empfehlung wird nach deinem tatsächlichen Einsatz angezeigt.",function()return X.db.rotationEnabled end,function(v)X.db.rotationEnabled=v end)
    textField("Rotation (Slots 1 bis 6)","Beispiel: 1,2,3,4,5,6. Reihenfolge der aktuellen Waffenleiste.",function()return X.db.rotationOrder end,function(v)X.db.rotationOrder=v;X.rotationIndex=1 end)
    toggle("Nach manueller Fähigkeit weiter","Beim Benutzen des empfohlenen Slots springt die Anzeige zum nächsten Schritt.",function()return X.db.rotationAuto end,function(v)X.db.rotationAuto=v end)
    button("Nächste Empfehlung","Zeigt nur die nächste Fähigkeit.",X.RotationNext)
    button("Rotation zurücksetzen","Beginnt wieder beim ersten Schritt.",function()X.rotationIndex=1 end)
    section("Inventar-Übersicht")
    toggle("Inventar-HUD sichtbar","Lesbare, filterbare Übersicht nach Rückkehr ins Spiel; Native Inventaraktionen bleiben im ESO-Menü.",function()return X.db.inventoryOpen end,function(v)X.db.inventoryOpen=v;if v then X.db.menuOpen=false;X.db.dungeonOpen=false end end)
    textField("Inventar-Suchbegriff","Name oder Teilname. Leer = alle.",function()return X.db.inventoryFilter end,function(v)X.db.inventoryFilter=X.Trim(v);X.db.inventoryPage=1;X.db.inventorySelected=1 end)
    pick("Bestand aus", "Rucksack, Bank, Handwerkstasche oder ausgerüstete Gegenstände.",choices({"Alle","Rucksack","Bank","Handwerkstasche","Ausgerüstet"}),function()return X.db.inventoryBag end,function(v)X.db.inventoryBag=v;X.db.inventoryPage=1;X.db.inventorySelected=1 end)
    pick("Sortierung","Alphabetisch, nach Bestand oder Qualität.",choices({"Name","Menge","Qualität"}),function()return X.db.inventorySort end,function(v)X.db.inventorySort=v;X.db.inventoryPage=1;X.db.inventorySelected=1 end)
    pick("Inventar-Kategorie","Filtert Gegenstandsarten anhand der ESO-API.",choices(X.inventoryCategories),function()return X.db.inventoryCategory end,function(v)X.db.inventoryCategory=v;X.db.inventoryPage=1;X.db.inventorySelected=1 end)
    pick("Qualität","Seltenheit des Gegenstands.",choices(X.inventoryQualities),function()return X.db.inventoryQuality end,function(v)X.db.inventoryQuality=v;X.db.inventoryPage=1;X.db.inventorySelected=1 end)
    pick("Gegenstand auswählen","Auswahl der Gegenstände auf der aktuellen Rasterseite für die Detailansicht.",function()
        local out={};local results=X.InventoryResults();X.InventorySelection();local first=(X.db.inventoryPage-1)*X.InventoryPageSize+1
        for i=first,math.min(first+X.InventoryPageSize-1,#results)do local v=results[i];out[#out+1]={name=v.item.name.." · "..v.meta.quality.." ["..i.."]",data=i}end
        if #out==0 then out[1]={name="(Keine Treffer)",data=0}end;return out
    end,function()local v,i=X.InventorySelection();return v and v.item.name.." · "..v.meta.quality.." ["..i.."]" or "(Keine Treffer)"end,function(_,i)if i and i>0 then X.db.inventorySelected=i end end)
    button("Ausgewählten Gegenstand auf Karte suchen","Verfolgt bekannte Fundstellen für die Auswahl.",X.InventoryTrack)
    button("Inventar-Filter zurücksetzen","Zeigt wieder alle Gegenstände.",function()X.db.inventoryCategory="Alle";X.db.inventoryQuality="Alle";X.db.inventoryBag="Alle";X.db.inventoryFilter="";X.db.inventoryPage=1;X.db.inventorySelected=1 end)
    button("Bestand aktualisieren","Startet einen schonenden Hintergrundscan.",function()X.invDirty=true end)
    button("Nächste Inventarseite","Nächste 16 Gegenstandsvarianten.",function()X.InventoryPage(1)end)
    button("Vorige Inventarseite","Vorige 16 Gegenstandsvarianten.",function()X.InventoryPage(-1)end)
    section("Wunschliste")
    toggle("Nur Inventar-Favoriten","Filter für die eigene Gegenstandsübersicht.",function()return X.db.favoriteOnly end,function(v)X.db.favoriteOnly=v;X.db.inventoryPage=1;X.db.inventorySelected=1 end)
    button("Inventar-Auswahl favorisieren","Wechselt den Favoritenstatus des ausgewählten Itemlinks.",X.ToggleItemFavorite)
    button("Inventar-Auswahl merken","Gegenstandsname als Wunsch speichern.",X.WishInventory)
    toggle("Wunschliste öffnen","Fortschritt seit Markierung und Kartensuche.",function()return X.db.wishlistOpen end,function(v)if v~=X.db.wishlistOpen then X.OpenVanguard("wishlist")end end)
    textField("Wunsch-Gegenstand","Exakter lokalisierter Itemname.",function()return X.editor.wishName or ""end,function(v)X.editor.wishName=v end)
    slider("Wunschmenge","Menge, die du nach Markierung erhalten möchtest.",1,100,1,function()return X.editor.wishQty or 1 end,function(v)X.editor.wishQty=v end)
    button("Wunsch speichern","Fügt einen Namenswunsch hinzu oder ändert dessen Zielmenge.",function()X.AddWish(X.editor.wishName,0,X.editor.wishQty or 1)end)
    pick("Wunsch auswählen","Wunsch zum Verfolgen oder Entfernen.",function()
        local a={};for i,v in ipairs(X.WishRows())do a[#a+1]={name=v.w.name.." ["..i.."]",data=i}end
        if #a==0 then a[1]={name="(Keine Wünsche)",data=0}end;return a end,
        function()local v,i=X.WishSelected();return v and v.w.name.." ["..i.."]"or "(Keine Wünsche)"end,function(_,i)if i and i>0 then X.db.wishSelected=i end end)
    button("Wunsch auf Karte verfolgen","Setzt die Suche auf diesen Wunsch.",X.WishTrack)
    button("Ausgewählten Wunsch entfernen","Entfernt nur den ausgewählten Wunsch.",X.WishRemove)
    section("Sitzungsstatistik")
    toggle("Sitzungsstatistik anzeigen","Erfasste Beute, Materialien, XP, Gold, Kämpfe und Spielzeit.",function()return X.db.sessionOpen end,function(v)if v~=X.db.sessionOpen then X.OpenVanguard("session")end end)
    button("Neue Sitzungsstatistik","Setzt ausschließlich die temporären Zähler zurück.",X.NewSession)
    section("Build-Profile")
    pick("Aktiver Build","PvE, PvP oder eigener Build.",function()
        local names={}for n in pairs(X.db.profiles) do names[#names+1]=n end table.sort(names);return choices(names)
    end,function()return X.db.active end,function(name)X.SelectBuild(name)end)
    textField("Neuer Build-Name","Name eingeben, dann unten erstellen.",function()return X.editor.newBuild end,function(v)X.editor.newBuild=X.Trim(v)end)
    button("Build erstellen","Legt leeres Profil an und wechselt darauf.",function()if not X.CreateBuild(X.editor.newBuild) then X.Say("Name leer, bereits vorhanden oder Limit erreicht.")end end)
    button("Aktuelle Ausrüstung übernehmen","Überschreibt die Ausrüstung und Fähigkeiten im aktiven Build mit dem getragenen Setup.",X.ImportEquipped)
    button("Build anzeigen","Ausrüstung und Materialfortschritt im Spielchat.",function()X.ScanInventory();X.Say(X.BuildText())end)
    textField("Klasse","Planung, keine automatische Änderung im Spiel.",function()return X.Build().class end,function(v)X.Build().class=v end)
    textField("Unterklassen / Skill-Linien","Freie Planungsnotiz.",function()return X.Build().subclasses end,function(v)X.Build().subclasses=v end)
    for _,a in ipairs({"Leben","Magicka","Ausdauer"}) do
        local key=a
        slider("Attribute: "..key,"Geplante Attributpunkte, keine automatische Verteilung.",0,64,1,function()return X.Build().attributes[key] or 0 end,function(v)X.Build().attributes[key]=v end,"")
    end
    textField("Championpunkte","Geplante Sterne und Punkte (Notiz).",function()return X.Build().champion end,function(v)X.Build().champion=v end)
    textField("Build-Notiz","Rotation, Mundus, Essen oder andere Planziele.",function()return X.Build().notes end,function(v)X.Build().notes=v end)
    button("Build kopieren","Kopiert den aktiven Build unter dem oben eingegebenen neuen Namen.",function()if not X.DuplicateBuild(X.editor.newBuild)then X.Say("Neuer, eindeutiger Name erforderlich.")end end)
    button("Build umbenennen","Benennt das aktive Profil mit dem oben eingegebenen Namen um.",function()if not X.RenameBuild(X.editor.newBuild)then X.Say("Neuer, eindeutiger Name erforderlich.")end end)
    section("Build-Labor / Aufgaben")
    toggle("Charakterwerte vergleichen","Zeigt aktuelle Spielwerte neben dem gespeicherten Vergleichsprofil.",function()return X.db.statsOpen end,function(v)X.db.statsOpen=v end)
    pick("Vergleichsprofil","Referenz für den Vergleich der live gemeldeten Charakterwerte.",
        function()local names={}for n in pairs(X.db.profiles)do names[#names+1]=n end;table.sort(names);return choices(names)end,
        function()return X.db.compareBuild or X.db.active end,function(v)X.db.compareBuild=v end)
    button("Charakterwerte speichern","Speichert die aktuell gemeldeten Werte im aktiven Build.",X.SaveBuildSnapshot)
    toggle("Offene Build-Aufgaben","Zeigt fehlende Ausrüstung und Materialien nach Inventarbestand.",function()return X.db.checklistOpen end,function(v)X.db.checklistOpen=v end)
    pick("Aufgabe auf Karte suchen","Verfolgt das gewählte Ziel. Nur verfügbare und bekannte Fundorte erscheinen.",
        function()local out={{name="(Keine Auswahl)",data=false}};for i,t in ipairs(X.MissingTasks())do if i>80 then break end;out[#out+1]={name=t.detail.." · "..t.name,data=t.key}end;return out end,
        function()return "(Keine Auswahl)" end,function(_,k)if k then X.TrackTask(k)end end)
    button("Nächste Aufgabenseite","Weitere fehlende Build-Ziele.",function()X.ChecklistStep(1)end)
    button("Vorige Aufgabenseite","Vorige Build-Ziele.",function()X.ChecklistStep(-1)end)
    section("Kampfbericht")
    toggle("Kampfbericht anzeigen","Archiv der letzten 12 abgeschlossenen gemessenen Kämpfe.",function()return X.db.reportOpen end,function(v)X.db.reportOpen=v end)
    button("Älterer Kampf","Blättert zum älteren gespeicherten Kampf.",function()X.ReportStep(1)end)
    button("Neuerer Kampf","Blättert zum neueren gespeicherten Kampf.",function()X.ReportStep(-1)end)
    section("Visueller Editor")
    toggle("Ausrüstungs-Labor öffnen","14 Plätze, Vergleich echter Itemwerte, Status und Setanzeige.",function()return X.db.gearOpen end,function(v)if v~=X.db.gearOpen then X.OpenVanguard("gear")end end)
    pick("Visueller Ausrüstungsplatz","Wählt die Ausrüstung im visuellen Editor.",function()local a={}for i,d in ipairs(X.slotDefs)do a[#a+1]={name=d[2],data=i}end;return a end,function()local d=X.GearSlot();return d[2]end,function(_,i)if i then X.SelectGear(i)end end)
    button("Platz zur Bearbeitung übernehmen","Wählt diesen Platz für die Einstellungen Ausrüstung planen.",X.GearSelectGoal)
    button("Getragenes Item als Ziel speichern","Überschreibt das geplante Ziel an diesem einen Platz, nicht die echte Ausrüstung.",X.GearPlanWorn)
    button("Ziel auf Karte verfolgen","Setzt die Kartensuche auf den geplanten Gegenstand.",X.GearTrack)
    button("Setboni des gewählten Platzes","Alle Spiel-Boni im Chat.",X.GearBonuses)
    pick("Rollen-Vorlage","Leere Planungsvorlage mit Rollenfokus.",choices({"Tank","Heiler","Schaden"}),function()return X.editor.roleTemplate or "Schaden"end,function(v)X.editor.roleTemplate=v end)
    button("Rollenprofil erstellen","Erstellt neues Profil, ohne konkrete Ausrüstung vorzutäuschen.",function()X.RoleTemplate(X.editor.roleTemplate or "Schaden")end)
    section("Kampfverlauf")
    toggle("Kampfverlauf / Todesanalyse öffnen","Zeitverlauf aus beobachteten Ereignissen.",function()return X.db.replayOpen end,function(v)if v~=X.db.replayOpen then X.OpenVanguard("replay")end end)
    pick("Analyse-Modus","5-Sekunden-Zeitabschnitte oder jüngste eingehende Treffer vor dem Tod.",choices({"Kampfverlauf","Todesanalyse"}),function()return X.db.replayMode end,function(v)X.db.replayMode=v end)
    button("Älteren Bericht anzeigen","Blättert zur älteren Analyse.",function()X.ReplayStep(1)end)
    button("Neueren Bericht anzeigen","Blättert zur neueren Analyse.",function()X.ReplayStep(-1)end)
    button("Komplette Analyse im Chat","Alle aufbewahrten Intervalle oder Treffer.",X.ReplayChat)
    section("Ausrüstung planen")
    pick("Ausrüstungsplatz","Den zu bearbeitenden Rüstungs-, Schmuck- oder Waffenplatz auswählen.",slotList,slotLabel,function(_,id)if id then X.editor.slot=id end end)
    textField("Set-Suche","Teil des lokalen Set-Namens eingeben; Treffer im Menü darunter.",function()return X.editor.setSearch end,function(v)X.editor.setSearch=X.Trim(v)end)
    pick("Set für diesen Platz","ESO-Sammlung plus LibSets, wenn installiert. Max. 80 Treffer je Suche.",
        function()
            local out={{name="(Kein Set)",data=0}};local g=currentGoal();local seen={}
            if g and g.id>0 then out[#out+1]={name=X.SetName(g.id),data=g.id};seen[g.id]=true end
            for _,s in ipairs(X.SearchSets(X.editor.setSearch,80)) do if not seen[s.id] then out[#out+1]={name=s.name,data=s.id};seen[s.id]=true end end
            return out
        end,function()local g=currentGoal();return g and g.id>0 and X.SetName(g.id) or "(Kein Set)" end,
        function(_,id)if id and id>0 then X.SetGoal(X.editor.slot,id,"",X.SetName(id),"","") else X.SetGoal(X.editor.slot,0,"","","","") end end)
    pick("Konkretes Setteil","Verfügbare Sammlungsteile für dieses Set. Hergestellte Teile ohne Sammlung: Name manuell planen.",
        function()
            local out={{name="(Nur Set planen)",data=false}}
            local g=currentGoal()
            if g then for _,piece in ipairs(X.PieceOptions(g.id,X.editor.slot)) do out[#out+1]={name=piece.name,data=piece} end end
            return out
        end,
        function()
            local g=currentGoal()
            if g and g.link~="" then for _,p in ipairs(X.PieceOptions(g.id,X.editor.slot)) do if p.link==g.link then return p.name end end end
            return "(Nur Set planen)"
        end,function(_,p) local g=currentGoal();if g then
            if type(p)=="table" then X.SetGoal(X.editor.slot,g.id,p.link,p.itemName,g.trait,g.enchant)
            else X.SetGoal(X.editor.slot,g.id,"",X.SetName(g.id),g.trait,g.enchant) end
        end end)
    textField("Item-Name / Sondergegenstand","Auch Gegenstände ohne Set sind möglich. Exakten lokalisierten Namen eintragen.",
        function()return X.GoalName(currentGoal())=="Nicht geplant" and "" or X.GoalName(currentGoal())end,function(v)setGoalField("name",X.Trim(v));setGoalField("link","")end)
    textField("Eigenschaft","Optional, exakt wie im Spiel (z. B. Göttlich).",function()return currentGoal() and currentGoal().trait or ""end,function(v)setGoalField("trait",X.Trim(v))end)
    textField("Verzauberung","Optional als Stichwort im Beschreibungstext.",function()return currentGoal() and currentGoal().enchant or ""end,function(v)setGoalField("enchant",X.Trim(v))end)
    button("Setboni anzeigen","Zeigt die aktuellen offiziellen Setboni im Chat.",function()local g=currentGoal();X.Say(g and X.BonusText(g.id) or "Kein Set gewählt.")end)
    button("Platz entfernen","Entfernt nur den gewählten Ausrüstungsplatz aus dem Plan.",function()X.Build().slots[X.editor.slot]=nil;X.Changed()end)
    section("Fähigkeiten planen")
    for bar=1,2 do for i=1,6 do
        local b,k=bar,i
        textField("Leiste "..b.." / "..(k==6 and "Ultimate" or k),"Freie Fähigkeitsplanung. Aktionsleiste selbst bleibt ESO-gesteuert.",
            function()return X.Build()["skills"..b][k] or ""end,function(v)X.Build()["skills"..b][k]=v end)
    end end
    section("Materialien und Rezepte")
    textField("Material / Gegenstand","Name oder Teilname für Inventar-Suche.",function()return X.editor.materialName end,function(v)X.editor.materialName=X.Trim(v)end)
    pick("Inventartreffer","Inventar, Bank und Handwerkstasche durchsuchen.",
        function()
            local out={{name="(Manuell)",data=false}};local n=0
            for _,item in ipairs(X.inventoryList) do
                if X.editor.materialName=="" or X.Contains(item.name,X.editor.materialName) then
                    out[#out+1]={name=item.name.." ("..item.count..")",data=item};n=n+1;if n>=80 then break end
                end
            end
            return out
        end,function()return X.editor.materialSelect~="" and X.editor.materialSelect or "(Manuell)"end,
        function(name,item)X.editor.materialSelect=name;X.editor.materialLink=item and item.link or "";if item then X.editor.materialName=item.name end end)
    slider("Benötigte Anzahl","Für Material- oder Gegenstandsziele.",1,1000,1,function()return X.editor.materialQty end,function(v)X.editor.materialQty=v end)
    button("Materialziel speichern","Erstellt/ändert das Ziel. Bestand wird automatisch gegengerechnet.",function()
        local link=X.editor.materialLink or ""
        if X.LinkName(link)~=X.editor.materialName then link="" end
        if X.AddMaterial(X.editor.materialName,X.editor.materialQty,link) then X.Say("Materialziel gespeichert.") end
    end)
    button("Materialziel entfernen","Entfernt Materialziel mit exakt diesem Namen.",function()X.Build().materials[X.Normalize(X.editor.materialName)]=nil;X.Changed()end)
    button("Inventar neu einlesen","Aktualisiert lokale Bestandszahlen.",function()X.ScanInventory();X.Changed()end)
    textField("Rezept-Suche","Nur bereits bekannte Rezepte werden geladen.",function()return X.editor.recipeSearch end,function(v)X.editor.recipeSearch=X.Trim(v);X.editor.recipe=nil end)
    pick("Rezept", "Wähle ein bekanntes Rezept, dessen Zutaten in die Liste übernommen werden.",
        function()local out={{name="(Keines)",data=false}};for _,r in ipairs(X.FindRecipes(X.editor.recipeSearch,60)) do out[#out+1]={name=r.name,data=r}end return out end,
        function()return X.editor.recipe and X.editor.recipe.name or "(Keines)"end,function(_,r)X.editor.recipe=r or nil end)
    slider("Herstellungen","Anzahl der Rezept-Herstellungen, nicht automatisch ausgeführt.",1,100,1,function()return X.editor.recipeRuns end,function(v)X.editor.recipeRuns=v end)
    button("Rezeptzutaten hinzufügen","Berechnet die benötigten Zutaten des Rezeptes.",function()if X.AddRecipe(X.editor.recipe,X.editor.recipeRuns) then X.Say("Zutaten hinzugefügt.") else X.Say("Rezept auswählen.") end end)
    section("Loot-Lexikon")
    toggle("Loot-Lexikon anzeigen","Eigene dokumentierte Fundstellen mit Ort, Beobachtungen und bekannten Mengen. Keine garantierten Spawns.",function()return X.db.lexiconOpen end,function(v)X.db.lexiconOpen=v end)
    pick("Lexikon-Datenquelle","Eigene Funde oder lokal verfügbarer ESO-/LibSets-Set-Katalog.",choices({"Eigene Funde","Sets"}),function()return X.db.lexiconMode end,function(v)X.db.lexiconMode=v;X.db.lexiconPage=1;X.db.lexiconSelected=nil end)
    textField("Loot-Suche","Gegenstandsname oder Gebiet eingeben.",function()return X.db.lexiconSearch end,function(v)X.db.lexiconSearch=X.Trim(v);X.db.lexiconPage=1 end)
    pick("Loot-Kategorie","Filter für das Lexikon.",function()local a={"Alle"};for _,v in ipairs(X.categories)do a[#a+1]=v end;return choices(a)end,function()return X.db.lexiconCategory end,function(v)X.db.lexiconCategory=v;X.db.lexiconPage=1 end)
    toggle("Neueste Funde zuerst","Sonst alphabetisch.",function()return X.db.lexiconRecent end,function(v)X.db.lexiconRecent=v;X.db.lexiconPage=1 end)
    pick("Lexikon-Eintrag auswählen","Wählt einen eigenen Fund und zeigt ihn zusätzlich in der Kartensuche an.",
        function()
            local out={{name="(Kein Eintrag)",data=""}}
            for i,g in ipairs(X.LexiconResults()) do
                if i>80 then break end
                out[#out+1]={name=g.name.." · "..g.category.." ("..#g.locations.." Orte)",data=g.key}
            end
            return out
        end,function()local g=X.LexiconSelected();return g and (g.name.." · "..g.category.." ("..#g.locations.." Orte)") or "(Kein Eintrag)" end,
        function(_,key) if key and key~="" then X.SelectLexicon(key)else X.db.lexiconSelected=nil;X.db.search="";X.Changed() end end)
    button("Nächste Lexikonseite","Zeigt die nächsten sechs Einträge.",function()X.LexiconPage(1)end)
    button("Vorige Lexikonseite","Zeigt die vorigen sechs Einträge.",function()X.LexiconPage(-1)end)
    pick("Fundstelle auswählen","Zeigt die tatsächlich aufgezeichneten Kartenkoordinaten der Auswahl.",function()
        local a={{name="(Keine Fundstelle)",data=0}};local g=X.LexiconSelected()
        if g then for i,v in ipairs(g.locations)do if i>80 then break end;a[#a+1]={name=X.MapLabel(v.map)..string.format(" · %.1f / %.1f",v.p.x*100,v.p.y*100),data=i}end end
        return a
    end,function()local g=X.LexiconSelected();local v=g and g.locations[X.db.lexiconLocation or 1];return v and (X.MapLabel(v.map)..string.format(" · %.1f / %.1f",v.p.x*100,v.p.y*100)) or "(Keine Fundstelle)" end,
        function(_,i)if i and i>0 then X.db.lexiconLocation=i end end)
    button("Fundgebiete und Quellen anzeigen","Dokumentierte Fundorte oder verfügbare ESO-/LibSets-Gebietshinweise im Chat.",X.ShowLexiconSources)
    button("Fundstelle als Wegpunkt","Setzt nach Menüverlassen einen Wegpunkt, wenn die Fundstelle auf der aktuellen Spielerkarte ist.",function()X.pendingLexicon=true;X.Say("Fundstelle wird nach Rückkehr ins Spiel geprüft.")end)
    toggle("Beute-Meldungen","Zeigt die zuletzt selbst erhaltene Beute zeitlich begrenzt an.",function()return X.db.lootFeed end,function(v)X.db.lootFeed=v end)
    section("Dungeon-Browser")
    toggle("Dungeon-Browser öffnen","Set-Sammlung und verfügbare Loot-Informationen. Keine erfundenen Boss-Drops.",function()return X.db.dungeonOpen end,function(v)X.db.dungeonOpen=v;if v then X.db.menuOpen=false;X.db.inventoryOpen=false end end)
    textField("Dungeon oder Set suchen","Durchsucht die lokalisierten Sammlungsgebiete und Set-Namen.",function()return X.db.dungeonSearch end,function(v)X.db.dungeonSearch=X.Trim(v);X.db.dungeonGroup=0;X.db.dungeonSet=0;X.db.dungeonPage=1 end)
    pick("Set-Typ","Dungeon-Sets und Monster-Sets, soweit vom Spiel kategorisiert.",choices({"Alle","Dungeon-Sets","Monster-Sets"}),function()return X.db.dungeonType end,function(v)X.db.dungeonType=v;X.db.dungeonGroup=0;X.db.dungeonSet=0;X.db.dungeonPage=1 end)
    pick("Sammlungsgebiet","Offizielle Kategorie aus der ESO-Sammlung. Suchfeld für weitere Ergebnisse verwenden.",function()
        local a={};for i,g in ipairs(X.DungeonGroups())do if i>80 then break end;a[#a+1]={name=g.name.." ["..g.id.."]",data=g.id}end
        if #a==0 then a[1]={name="(Keine Daten)",data=0}end;return a
    end,function()local g=X.DungeonSelection();return g and g.name.." ["..g.id.."]" or "(Keine Daten)" end,function(_,id)if id and id~=0 then X.SelectDungeonGroup(id)end end)
    pick("Set auswählen","Wählt Set aus dem aktuellen Sammlungsgebiet.",function()
        local a={};local g=X.DungeonSelection();if g then for i,v in ipairs(g.sets)do if i>80 then break end;a[#a+1]={name=v.name.." ["..v.id.."]",data=v.id}end end
        if #a==0 then a[1]={name="(Keine Daten)",data=0}end;return a
    end,function()local _,v=X.DungeonSelection();return v and v.name.." ["..v.id.."]" or "(Keine Daten)" end,function(_,id)if id and id>0 then X.SelectDungeonSet(id)end end)
    pick("Detailansicht","Setboni oder mögliche Sammlungsteile mit Freischaltstatus.",choices({"Setboni","Beute","Boss-Notizen"}),function()return X.db.dungeonMode end,function(v)X.db.dungeonMode=v;X.db.dungeonPage=1 end)
    button("Nächste Detailseite","Weitere Boni oder Teile.",function()X.DungeonPage(1)end)
    button("Vorige Detailseite","Vorige Boni oder Teile.",function()X.DungeonPage(-1)end)
    button("Komplette Setboni im Chat","Alle vom Spiel gelieferten Setboni und Fundhinweise.",X.DungeonChat)
    button("Set-Fundort auf Karte suchen","Bekannte Reise-/Fundhinweise zum gewählten Set.",X.DungeonTrack)
    pick("Build-Zielplatz","Wählt Ausrüstungsplatz für das Dungeon-Set.",slotList,slotLabel,function(_,id)if id then X.editor.slot=id end end)
    button("Set als Build-Ziel speichern","Ersetzt die Planung für den gewählten Platz im aktiven Build, nicht die echte Ausrüstung.",function()X.DungeonAddGoal(X.editor.slot)end)
    textField("Eigene Boss- und Mechanik-Notiz","Pro gewähltem Sammlungsgebiet. Keine erfundenen Boss-Drops; beobachtete Bosse sind separat erkennbar.",X.DungeonNote,X.SaveDungeonNote)
    button("Dungeon-Set zur Wunschliste hinzufügen","Verfolgt erhaltene Sets anhand tatsächlicher Itemlinks.",X.WishDungeon)
    section("Karten-Favoriten")
    pick("Material-Kategorie","Filter für bekannte Materialfundstellen nach Handwerksart. Unbekannte Typen bleiben gekennzeichnet.",choices(X.materialKinds),function()return X.db.materialFilter end,function(v)X.db.materialFilter=v;X.Changed()end)
    toggle("Favoriten auf Karte zeigen","Eigene favorisierte Fundstellen zusätzlich anzeigen.",function()return X.db.showFavorites end,function(v)X.db.showFavorites=v;X.Changed()end)
    button("Lexikon-Fundstelle favorisieren","Wechselt Favorit für den gewählten eigenen Fundort.",X.ToggleLocationFavorite)
    textField("Name der Farm-Tour","Name für eine gespeicherte Route.",function()return X.editor.tourName or ""end,function(v)X.editor.tourName=v end)
    button("Aktive Tour speichern","Speichert die Punkte der Tour auf der ursprünglichen Karte.",function()if X.SaveTour(X.editor.tourName)then X.Say("Tour gespeichert.")else X.Say("Aktive Tour und eindeutiger Name erforderlich.")end end)
    pick("Gespeicherte Tour auswählen","Lokal gespeicherte Routen.",function()
        local a={};for n in pairs(X.db.savedTours)do a[#a+1]=n end;table.sort(a);if #a==0 then a[1]="(Keine Tour)"end;return choices(a)end,function()return X.editor.savedTour or "(Keine Tour)"end,function(v)X.editor.savedTour=v end)
    button("Gespeicherte Tour laden","Aktiviert Route, Wegpunkt nur auf passender Karte.",function()X.LoadTour(X.editor.savedTour)end)
    section("Karten-Navigator")
    pick("Pin-Design","Räumlich gezeichnete 3D-Optik oder klassische Pins. Weltkarte nach UI-Neuladen, Minikarte sofort.",choices({"3D","Klassisch"}),function()return X.db.pinStyle end,function(v)X.db.pinStyle=v;X.Changed();X.Say("Weltkarten-Design nach UI-Neuladen.")end)
    toggle("Navigationsanzeige","Nächstes Ziel auf der aktuellen Karte mit echten Kartenkoordinaten.",function()return X.db.routeHUD end,function(v)X.db.routeHUD=v end)
    toggle("Lexikon-Auswahl auf Karte","Ausgewählter Lexikonfund bleibt zusätzlich zu Build-Zielen sichtbar.",function()return X.db.pinShowSelection end,function(v)X.db.pinShowSelection=v;X.Changed()end)
    toggle("Karten-Pins","Aktiviert eigene Marker.",function()return X.db.pins end,function(v)X.db.pins=v;X.Changed()end)
    toggle("Nur offene Ziele","Nur fehlende Ausrüstung und Materialziele; sonst alle eigenen Aufzeichnungen und allgemeine Orte.",function()return X.db.trackedOnly end,function(v)X.db.trackedOnly=v;X.Changed()end)
    toggle("Loot beobachten","Speichert Ort erhaltenen Loots lokal. Kein garantierter Spawn.",function()return X.db.recordLoot end,function(v)X.db.recordLoot=v end)
    toggle("Alle eigenen Funde","Zusätzlich alle lokal aufgezeichneten Pins.",function()return X.db.showAllLoot end,function(v)X.db.showAllLoot=v;X.Changed()end)
    textField("Freie Gegenstands-/Orts-Suche","Set-Namen, eigene Loot-Namen und bekannte ESO-Ortsnamen.",function()return X.db.search end,function(v)X.db.search=X.Trim(v);X.Changed()end)
    button("Fundgebiete anzeigen","ESO-Sammlungsinfos und ggf. LibSets-Quellen für offene Sets.",function()X.Say(X.SourceText())end)
    button("Wegpunkt zum nächsten Ziel","Setzt nach Rückkehr ins Spiel ggf. per /xbn route einen ESO-Wegpunkt.",function()if not X.NavigateNearest() then X.pendingRoute=true;X.Say("Versuche Wegpunkt bei Rückkehr zum HUD.")end end)
    textField("Eigenen Fund benennen","Name eingeben und bei deinem Fundort speichern.",function()return X.editor.mapName end,function(v)X.editor.mapName=X.Trim(v)end)
    pick("Eigener Pin-Typ","Kategorie deiner manuellen Fundortmarkierung.",choices(X.categories),function()return X.editor.mapCategory end,function(v)X.editor.mapCategory=v end)
    button("Position markieren","Speichert deine aktuelle Spielposition nach Rückkehr ins HUD.",function()
        if X.editor.mapName~="" then X.pendingMark={name=X.editor.mapName,category=X.editor.mapCategory};X.Say("Markierung wird bei Rückkehr ins HUD gespeichert.")end
    end)
    button("Nächste Farmziele anzeigen","Luftlinien-Reihenfolge auf der aktuellen Karte.",function()local r=X.CurrentRoute();for i,p in ipairs(r)do X.Say(i..". "..p.name)end end)
    for _,cat in ipairs(X.categories)do local k=cat
        toggle("Filter: "..k,"Diese Kategorie auf Weltkarte und Mini-Map anzeigen.",function()return X.db.filters[k]end,function(v)X.db.filters[k]=v;X.Changed()end)
    end
    section("Farm-Tour")
    slider("Maximale Tour-Ziele","Luftlinien-Reihenfolge aus verfügbaren Pins der aktuellen Spielerkarte.",2,20,1,function()return X.db.tourLength end,function(v)X.db.tourLength=v end)
    button("Farm-Tour starten","Plant eine Tour bei Rückkehr zum Spiel.",function()X.pendingFarm="start";X.Say("Tour wird nach Rückkehr zum Spiel geplant.")end)
    button("Nächstes Tour-Ziel","Gehe nach Rückkehr zum Spiel manuell zum nächsten Wegpunkt weiter.",function()X.pendingFarm="next"end)
    button("Tour-Wegpunkt erneut setzen","Setzt den aktuell gewählten Tour-Pin bei Rückkehr ins Spiel.",function()X.pendingFarm="waypoint"end)
    button("Farm-Tour beenden","Löscht nur die gespeicherte Add-on-Tour.",X.ClearFarmTour)
    section("Diagnose")
    button("Status anzeigen","Version, Bibliotheken und protokollierte Fehler.",function()X.Status()end)
end
function X.Status()
    X.Say(X.version.." · Sets: "..#X.catalog.." · LibSets: "..(LibSets and "ja" or "nein").." · Menübibliothek: "..(X.settings and "ja" or "nein"))
    X.Say("Questzeichen: "..(X.markerStatus or "Noch nicht geladen"));X.Say("Native Aktionsleiste: "..(X.nativeOriginal and UI_SETTING_SHOW_ACTION_BAR and X.nativeOriginal[UI_SETTING_SHOW_ACTION_BAR] and "ausgeblendet" or "unverändert"))
    local n=0 for k,v in pairs(X.errors) do n=n+1;X.Say(k..": "..v) end
    if n==0 then X.Say("Keine abgefangenen Laufzeitfehler.") end
end
function X.Slash(args)
    local command,rest=X.Trim(args):match("^(%S*)%s*(.*)$")
    command=command:lower()
    if command=="theme" then
        local names={eclipse="Eclipse",aether="Aether",nexus="Nexus",fantasy="Fantasy",realm="Realm",eso="ESO"};X.SetTheme(names[rest:lower()] or rest)
    elseif command=="questnext" then X.QuestFocus(1)
    elseif command=="questprev" then X.QuestFocus(-1)
    elseif command=="dialognext" then X.DialogPage(1)
    elseif command=="dialogprev" then X.DialogPage(-1)
    elseif command=="questaccept" then X.AcceptQuestOffer()
    elseif command=="move" then
        local id,a,b=rest:match("^(%S+)%s+(%S+)%s+(%S+)$")
        if id and tonumber(a) and tonumber(b) then X.SetLayout(id,"x",tonumber(a)/100);X.SetLayout(id,"y",tonumber(b)/100) end
    elseif command=="scale" then
        local id,n=rest:match("^(%S+)%s+(%S+)$");if id and tonumber(n) then X.SetLayout(id,"scale",tonumber(n)/100)end
    elseif command=="hide" or command=="show" then X.SetLayout(rest,"show",command=="show")
    elseif command=="hud" then X.db.hud=not X.db.hud;X.SyncNativeHUD()
    elseif command=="stats" then X.db.statsOpen=not X.db.statsOpen;X.UpdateStatPanel()
    elseif command=="snapshot" then X.SaveBuildSnapshot()
    elseif command=="tasks" then X.db.checklistOpen=not X.db.checklistOpen;X.UpdateChecklist()
    elseif command=="report" then X.db.reportOpen=not X.db.reportOpen;X.UpdateFightReport()
    elseif command=="tour" then
        local op=rest:lower()
        if op=="clear" then X.ClearFarmTour()
        elseif op=="next" then X.AdvanceFarmTour()
        elseif op=="waypoint" then X.SetFarmWaypoint()
        else X.StartFarmTour()end
    elseif command=="menu" then X.ToggleMenu()
    elseif command=="select" then if tonumber(rest) then X.MenuSelect(tonumber(rest))end
    elseif command=="invnext" then X.InventoryPage(1)
    elseif command=="invprev" then X.InventoryPage(-1)
    elseif command=="invtrack" then X.InventoryTrack()
    elseif command=="invfilter" then X.db.inventoryFilter=rest;X.db.inventoryPage=1;X.db.inventorySelected=1;X.UpdateInventory()
    elseif command=="invbag" or command=="invquality" or command=="invcategory" or command=="invsort" then
        local key,options
        if command=="invbag"then key="inventoryBag";options={"Alle","Rucksack","Bank","Handwerkstasche","Ausgerüstet"}
        elseif command=="invquality"then key="inventoryQuality";options=X.inventoryQualities
        elseif command=="invcategory"then key="inventoryCategory";options=X.inventoryCategories
        else key="inventorySort";options={"Name","Menge","Qualität"}end
        for _,v in ipairs(options)do if X.Normalize(v)==X.Normalize(rest)then X.db[key]=v;X.db.inventoryPage=1;X.db.inventorySelected=1;X.UpdateInventory();break end end
    elseif command=="invselect" then local n=tonumber(rest);if n then X.InventoryMove(n-(X.db.inventorySelected or 1))end
    elseif command=="dungeon" then X.ToggleDungeon()
    elseif command=="dungeoninfo" then X.DungeonChat()
    elseif command=="dungeonnext" then X.DungeonPage(1)
    elseif command=="dungeonprev" then X.DungeonPage(-1)
    elseif command=="dungeonloot" then X.db.dungeonMode=X.db.dungeonMode=="Beute" and "Setboni" or "Beute";X.db.dungeonPage=1;X.UpdateDungeon()
    elseif command=="dungeontrack" then X.DungeonTrack()
    elseif command=="dungeongroup" then X.DungeonMove(tonumber(rest) or 1,true)
    elseif command=="dungeonset" then X.DungeonMove(tonumber(rest) or 1,false)
    elseif command=="dungeonsearch" then X.db.dungeonSearch=rest;X.db.dungeonGroup=0;X.db.dungeonSet=0;X.db.dungeonPage=1;X.UpdateDungeon()
    elseif command=="gear" then X.OpenVanguard("gear")
    elseif command=="wish" then X.OpenVanguard("wishlist")
    elseif command=="session" then X.OpenVanguard("session")
    elseif command=="replay" then X.OpenVanguard("replay")
    elseif command=="vnext" then X.VanguardMove(1)
    elseif command=="vprev" then X.VanguardMove(-1)
    elseif command=="wishadd" then X.AddWish(rest,0,1)
    elseif command=="wishtrack" then X.WishTrack()
    elseif command=="wishset" then X.WishDungeon()
    elseif command=="hudprofile" then for _,v in ipairs(X.profileNames)do if X.Normalize(v)==X.Normalize(rest)then X.ChooseLayoutProfile(v)end end
    elseif command=="death" then X.db.replayMode="Todesanalyse";if not X.db.replayOpen then X.OpenVanguard("replay")else X.UpdateReplay()end
    elseif command=="replayinfo" then X.ReplayChat()
    elseif command=="inventory" then X.ToggleInventory()
    elseif command=="lexicon" then X.db.lexiconOpen=not X.db.lexiconOpen;X.UpdateLexicon()
    elseif command=="loot" then X.db.lexiconSearch=rest;X.db.lexiconOpen=true;X.db.lexiconPage=1;X.UpdateLexicon()
    elseif command=="lexpage" then X.LexiconPage(tonumber(rest) or 1)
    elseif command=="meter" then X.db.combatMeter=not X.db.combatMeter;X.ResetMeter()
    elseif command=="preset" then X.LayoutPreset(rest=="compact" and "Kompakt" or rest=="combat" and "Kampf" or "TV")
    elseif command=="page" then X.InventoryPage(tonumber(rest) or 1)
    elseif command=="next" then X.RotationNext()
    elseif command=="build" then if not X.SelectBuild(rest) then X.CreateBuild(rest)end
    elseif command=="import" then X.ImportEquipped()
    elseif command=="list" then X.ScanInventory();X.Say(X.BuildText())
    elseif command=="search" then X.db.search=rest;X.Changed()
    elseif command=="sets" then for _,s in ipairs(X.SearchSets(rest,25)) do X.Say(s.id.." · "..s.name)end
    elseif command=="set" then
        local slot,id=rest:match("^(%S+)%s+(%d+)$");id=tonumber(id)
        if slot and id then X.SetGoal(slot,id,"",X.SetName(id),"","") end
    elseif command=="material" then
        local n,name=rest:match("^(%d+)%s+(.+)$");if n and name then X.ScanInventory();X.AddMaterial(name,tonumber(n),"")end
    elseif command=="mark" then
        if rest~="" then X.Record(rest,"Material")end
    elseif command=="route" then X.NavigateNearest()
    elseif command=="sources" then X.Say(X.SourceText())
    elseif command=="status" then X.Status()
    else X.Say("menu; select 1–11; gear; wish; session; replay; death; vnext; vprev; hudprofile NAME; dungeon; dungeonsearch TEXT; dungeonloot; dungeonnext; dungeonprev; dungeoninfo; dungeontrack; inventory; invnext; invprev; invselect NUMMER; invtrack; theme aether|nexus|fantasy|realm|eso; stats; snapshot; tasks; report; tour start|next|waypoint|clear; lexicon; loot NAME; lexpage 1; meter; preset tv|compact|combat; move ID X Y; scale ID %; show/hide ID; build NAME; import; list; search TEXT; sets TEXT; set SLOT ID; material ANZAHL NAME; mark NAME; route; sources; status")
        X.Say("HUD-IDs: player target front back buffs debuffs group quest npc mini plan inventory damage rotation xp weapon meter alert quickslot lexicon route loot stats checklist report utility menu dungeon gear wishlist session replay boss cooldowns. Menü: Einstellungen > Erweiterungen.")
    end
end
