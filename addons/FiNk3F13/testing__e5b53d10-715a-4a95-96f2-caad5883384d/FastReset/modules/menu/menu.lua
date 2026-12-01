FastReset.menu={}
function FastReset.menu.createAddonMenu()
    local F,lib=FastReset,LibHarvensAddonSettings
    local sv=F.savedVariables
    local options={
        {type=lib.ST_LABEL,label='Controller-Testfassung nach m00nyONE. Alle Gruppenmitglieder brauchen aktiviertes FastReset. GroupReset nicht gleichzeitig fuer Resets einschalten.'},
        {type=lib.ST_CHECKBOX,label='FastReset aktivieren (Todesautomatik)',default=false,
            tooltip='Aktiviert die Original-Automatik: ab Todesgrenze verlassen Teilnehmer die Pruefung, Lead setzt zurueck, danach Rueckreise.',
            getFunction=function() return sv.enabled end,
            setFunction=function(value) if value then F.enable() else F.disable() end end},
        {type=lib.ST_CHECKBOX,label='Hinweise im Chat',default=true,
            getFunction=function() return sv.verboseModeEnabled end,setFunction=function(v) sv.verboseModeEnabled=v end},
        {type=lib.ST_CHECKBOX,label='Schnelle Rueckreise',default=false,
            tooltip='Nach der Ulti-Vorbereitung automatisch zu einem verfuegbaren Reiseziel im Raid reisen. AUS: vorher Bestaetigung anzeigen.',
            getFunction=function() return sv.speedyMode end,setFunction=function(v) sv.speedyMode=v end},
        {type=lib.ST_CHECKBOX,label='Empfang: Verlassen bestaetigen',default=false,
            getFunction=function() return sv.confirmExit end,setFunction=function(v) sv.confirmExit=v end},
        {type=lib.ST_SLIDER,label='Lead: Todesgrenze',min=1,max=48,step=1,default=1,
            getFunction=function() return F.Share.MAXDEATHCOUNT.VALUE end,
            setFunction=function(v)
                if not IsUnitGroupLeader('player') then d('[FastReset] Nur der Lead setzt die Todesgrenze.'); return end
                v=math.max(1,math.min(48,math.floor(tonumber(v) or 1)))
                F.Share.MAXDEATHCOUNT.VALUE=v; sv.maxDeathCount=v
            end},
        {type=lib.ST_SLIDER,label='Reset-Verzoegerung (ms)',min=250,max=5000,step=250,default=250,
            getFunction=function() return sv.autoResetDelay end,setFunction=function(v) sv.autoResetDelay=v end},
        {type=lib.ST_SECTION,label='Ulti-Haus'},
        {type=lib.ST_LABEL,label=function() return 'Haus: '..tostring(sv.ultiHouse.playerName)..' / '..F.util.getHouseNameById(sv.ultiHouse.id) end},
        {type=lib.ST_CHECKBOX,label='Automatisch zum Ulti-Haus',default=false,
            getFunction=function() return sv.autoPortToUltiHouseEnabled end,setFunction=function(v) sv.autoPortToUltiHouseEnabled=v end},
        {type=lib.ST_CHECKBOX,label='Direkt vom Raid ins Ulti-Haus',default=true,
            tooltip='Wenn Ulti fehlt, direkt ins gespeicherte Haus reisen. Ist das eingestellte Ulti-Ziel erreicht, wird das Haus immer uebersprungen. Bei Tod/Kampf oder blockierter Reise zuerst normal verlassen.',
            getFunction=function() return sv.directUltiHouse~=false end,setFunction=function(v) sv.directUltiHouse=v end},
        {type=lib.ST_CHECKBOX,label='Ulti bis 400 auffuellen',default=false,
            tooltip='Wartet auf 400 Ulti statt auf das volle Maximum. AUS: genug Ulti fuer die ausgeruesteten Faehigkeiten.',
            getFunction=function() return sv.autoPortToUltiHouseWithMaxUltimate end,setFunction=function(v) sv.autoPortToUltiHouseWithMaxUltimate=v end},
        {type=lib.ST_CHECKBOX,label='Letzten Raid merken',default=true,
            getFunction=function() return sv.saveLastPosition end,setFunction=function(v) sv.saveLastPosition=v; F.trackLastZone(v) end},
    }
    local function button(label,callback)
        options[#options+1]={type=lib.ST_BUTTON,label=label,buttonText='Ausfuehren',clickHandler=callback}
    end
    button('Aktuelles Haus als Ulti-Haus speichern',F.SetUltiHome)
    button('Zum Ulti-Haus reisen',F.Shared.PortToUltiHouse)
    button('Gemeinsamen Reset starten (Lead)',function() F.cmd.run('') end)
    button('Instanz verlassen (nur ich)',function() F.cmd.run('leave') end)
    button('Instanz zuruecksetzen (Lead)',F.Leader.ResetInstance)
    button('Zum Gruppenleiter reisen',JumpToGroupLeader)
    button('Zum letzten Raid reisen',F.portToLastValidZone)
    button('Status anzeigen',F.platform.Status)
    local panel=lib:AddAddon('FastReset',{allowDefaults=true,allowRefresh=true})
    panel.version=F.version
    panel:AddSettings(options)
end
