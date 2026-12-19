local F=FrameSpikeHUD
function F.CreateSettings()
    local L=LibHarvensAddonSettings
    local panel=L:AddAddon("Frame Spike HUD",{allowRefresh=true})
    panel.version=F.version
    panel:AddSettings({
        {type=L.ST_LABEL,label="Live-Diagramm fuer UI-Frameabstaende. 60 FPS entsprechen etwa 16,7 ms, 30 FPS etwa 33,3 ms. Rot markiert die eingestellte Spike-Schwelle. Das zeigt Stocken, aber keinen verantwortlichen Addon-Namen und keine reine GPU-Zeit."},
        {type=L.ST_SECTION,label="Live-Anzeige"},
        {type=L.ST_CHECKBOX,label="Messung und HUD aktiv",getFunction=function() return F.saved.enabled end,setFunction=F.SetEnabled},
        {type=L.ST_CHECKBOX,label="Nur im Kampf messen und anzeigen",getFunction=function() return F.saved.combatOnly end,
            setFunction=function(v) F.saved.combatOnly=v;F.Pause();F.Preview() end},
        {type=L.ST_SLIDER,label="Spike ab (ms)",min=25,max=250,step=5,
            getFunction=function() return F.saved.threshold end,setFunction=F.SetThreshold,
            tooltip="Standard 50 ms. Aufeinanderfolgende Spitzen werden zu einem Ereignis zusammengefasst."},
        {type=L.ST_SLIDER,label="Diagramm-Obergrenze (ms)",min=50,max=500,step=25,
            getFunction=function() return F.saved.graphMax end,
            setFunction=function(v) F.saved.graphMax=v;F.Preview() end,
            tooltip="Hoehere Werte werden am oberen Rand abgeschnitten. Die Warnung zeigt weiterhin den vollen Messwert."},
        {type=L.ST_CHECKBOX,label="Gesamten Addon-Speicher anzeigen",getFunction=function() return F.saved.memory end,
            setFunction=function(v) F.saved.memory=v;F.Preview() end},
        {type=L.ST_SECTION,label="Position und Groesse"},
        {type=L.ST_BUTTON,label="HUD verschieben",buttonText="Move UI: rechter Stick",clickHandler=F.StartMove},
        {type=L.ST_SLIDER,label="HUD-Groesse (%)",min=70,max=150,step=5,
            getFunction=function() return F.saved.scale end,
            setFunction=function(v) F.saved.scale=v;F.ApplyPosition();F.Preview() end},
        {type=L.ST_BUTTON,label="HUD kurz einblenden",buttonText="10 Sekunden Vorschau",clickHandler=F.Preview},
        {type=L.ST_BUTTON,label="Position zuruecksetzen",buttonText="Standardposition",
            clickHandler=function() F.StopMove(false);F.saved.x=.025;F.saved.y=.18;F.ApplyPosition();F.Preview() end},
        {type=L.ST_SECTION,label="Letzte Ereignisse dieser Sitzung"},
        {type=L.ST_LABEL,label=F.EventList},
        {type=L.ST_LABEL,label="Die Liste enthaelt maximal 40 Ereignisse und wird beim Neuladen geleert. Im HUD stehen die letzten drei. Der 30-Sekunden-Zaehler zaehlt nur noch in der Liste enthaltene Ereignisse. Kartenkoordinaten sind nur bei passender aktuell geladener Karte verfuegbar."},
        {type=L.ST_BUTTON,label="Letzte Ereignisse im Chat",buttonText="Details anzeigen",
            clickHandler=function() d("Frame Spike HUD:\n"..F.EventList()) end},
        {type=L.ST_BUTTON,label="Diagramm und Ereignisse leeren",buttonText="Messung zuruecksetzen",clickHandler=F.Clear},
    })
end
