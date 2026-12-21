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
        map="XBuild 04 · Karte & Loot",combat="XBuild 05 · Kampf",layout="XBuild 06 · Layout & Diagnose"
    }
    local groups={
        ["HUD & Mini-Map"]="hud",["Layout-Editor"]="layout",["Rotationshelfer"]="combat",
        ["Inventar-Übersicht"]="inventory",["Build-Profile"]="build",["Build-Labor / Aufgaben"]="build",
        ["Kampfbericht"]="combat",["Ausrüstung planen"]="build",["Fähigkeiten planen"]="build",
        ["Materialien und Rezepte"]="build",["Loot-Lexikon"]="map",["Karten-Navigator"]="map",
        ["Farm-Tour"]="map",["Dungeon-Browser"]="map",["Diagnose"]="layout"
    }
    for _,key in ipairs({"hud","inventory","build","map","combat","layout"}) do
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
    pick("Zentrale: Schnellaktion","Öffnet den gewählten Bereich nach Rückkehr ins Spiel.",choices({"Inventar","Build-Labor","Build-Aufgaben","Loot-Lexikon","Kampfbericht","Farm-Tour","Dungeon-Browser"}),function()return X.editor.menuAction or "Inventar" end,function(v)X.editor.menuAction=v end)
    button("Schnellaktion öffnen","Wird bei Rückkehr zum Spiel geöffnet.",function()
        local a={"Inventar","Build-Labor","Build-Aufgaben","Loot-Lexikon","Kampfbericht","Farm-Tour","Dungeon-Browser"}
        for i,v in ipairs(a)do if v==(X.editor.menuAction or "Inventar")then X.pendingMenu=i;break end end
    end)
    toggle("Echtzeit-Uhr","Lokale Systemzeit unter der Minikarte, keine Tamriel-Spielzeit.",function()return X.db.clockEnabled end,function(v)X.db.clockEnabled=v;X.UpdateClock()end)
    toggle("Uhr mit Sekunden","Stunden, Minuten und Sekunden.",function()return X.db.clockSeconds end,function(v)X.db.clockSeconds=v;X.UpdateClock()end)
    toggle("Ziel-Ressourcen","Blau und Grün unter dem roten Lebensbalken. Nicht gelieferte Werte erscheinen als Strich.",function()return X.db.targetResources end,function(v)X.db.targetResources=v end)
    toggle("Gift- und Verzauberungs-Leuchtsymbole","Dauerhafte HUD-Symbole beim Tragen entsprechender Gegenstände; keine Änderung von 3D-Waffeneffekten.",function()return X.db.weaponFX end,function(v)X.db.weaponFX=v;X.UpdateEnchantBadges()end)
    pick("UI-Design","Aether = neues dunkles Gold-/Jade-HUD. Nexus = modernes dunkles HUD. Fantasy = Bronze/Jade. Realm = Silber/Schiefer. ESO = natives HUD.",choices(X.themes),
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
    section("Layout-Editor")
    local function frameList() local a={} for _,d in ipairs(X.frameDefs) do a[#a+1]={name=d[2],data=d[1]} end return a end
    local function frameName() for _,d in ipairs(X.frameDefs) do if d[1]==X.editor.layout then return d[2] end end return "Spieler" end
    pick("Element bearbeiten","Alle eigenen HUD-Elemente können unabhängig verschoben, skaliert und ausgeblendet werden.",frameList,frameName,function(_,id)if id then X.editor.layout=id end end)
    local function LP()return X.Layout()[X.editor.layout] end
    slider("Position X","0 = links, 100 = rechts.",0,100,1,function()return math.floor(LP().x*100+.5) end,function(v)X.SetLayout(X.editor.layout,"x",v/100)end,"%")
    slider("Position Y","0 = oben, 100 = unten.",0,100,1,function()return math.floor(LP().y*100+.5) end,function(v)X.SetLayout(X.editor.layout,"y",v/100)end,"%")
    slider("Skalierung","Größe dieses Elements. Am Bildschirmrand wird begrenzt.",40,240,5,function()return math.floor(LP().scale*100+.5)end,function(v)X.SetLayout(X.editor.layout,"scale",v/100)end,"%")
    slider("Deckkraft","Transparenz des Elements.",15,100,5,function()return LP().opacity end,function(v)X.SetLayout(X.editor.layout,"opacity",v)end,"%")
    toggle("Element sichtbar","Nur dieses Element ein-/ausblenden.",function()return LP().show end,function(v)X.SetLayout(X.editor.layout,"show",v)end)
    button("Element zurücksetzen","Nur aktuell ausgewähltes Element auf Standard setzen.",function() X.Layout()[X.editor.layout]=X.DefaultLayout(X.db.theme)[X.editor.layout];X.ApplyLayout() end)
    button("Gesamtes Design zurücksetzen","Alle Positionen des aktuellen Designs auf Standard setzen.",function()X.db.layouts[X.db.theme]=X.DefaultLayout(X.db.theme);X.ApplyLayout()end)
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
    pick("Detailansicht","Setboni oder mögliche Sammlungsteile mit Freischaltstatus.",choices({"Setboni","Beute"}),function()return X.db.dungeonMode end,function(v)X.db.dungeonMode=v;X.db.dungeonPage=1 end)
    button("Nächste Detailseite","Weitere Boni oder Teile.",function()X.DungeonPage(1)end)
    button("Vorige Detailseite","Vorige Boni oder Teile.",function()X.DungeonPage(-1)end)
    button("Komplette Setboni im Chat","Alle vom Spiel gelieferten Setboni und Fundhinweise.",X.DungeonChat)
    button("Set-Fundort auf Karte suchen","Bekannte Reise-/Fundhinweise zum gewählten Set.",X.DungeonTrack)
    pick("Build-Zielplatz","Wählt Ausrüstungsplatz für das Dungeon-Set.",slotList,slotLabel,function(_,id)if id then X.editor.slot=id end end)
    button("Set als Build-Ziel speichern","Ersetzt die Planung für den gewählten Platz im aktiven Build, nicht die echte Ausrüstung.",function()X.DungeonAddGoal(X.editor.slot)end)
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
        local names={aether="Aether",nexus="Nexus",fantasy="Fantasy",realm="Realm",eso="ESO"};X.SetTheme(names[rest:lower()] or rest)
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
    else X.Say("menu; select 1–7; dungeon; dungeonsearch TEXT; dungeonloot; dungeonnext; dungeonprev; dungeoninfo; dungeontrack; inventory; invnext; invprev; invselect NUMMER; invtrack; theme aether|nexus|fantasy|realm|eso; stats; snapshot; tasks; report; tour start|next|waypoint|clear; lexicon; loot NAME; lexpage 1; meter; preset tv|compact|combat; move ID X Y; scale ID %; show/hide ID; build NAME; import; list; search TEXT; sets TEXT; set SLOT ID; material ANZAHL NAME; mark NAME; route; sources; status")
        X.Say("HUD-IDs: player target front back buffs debuffs group quest npc mini plan inventory damage rotation xp weapon meter alert quickslot lexicon route loot stats checklist report utility menu dungeon. Menü: Einstellungen > Erweiterungen.")
    end
end
