local X=XBN
local active=false
local function updateMapAndPins()
    if not X.db then return end
    X.RefreshPins()
    if X.HudShowing() then
        if X.pendingMark then local mark=X.pendingMark;X.pendingMark=nil;X.Record(mark.name,mark.category) end
        if X.pendingRoute then X.pendingRoute=nil;X.NavigateNearest() end
        if X.pendingLexicon then X.pendingLexicon=nil;X.NavigateLexicon() end
        if X.pendingMenu then local i=X.pendingMenu;X.pendingMenu=nil;X.MenuSelect(i)end
        if X.pendingFarm then
            local op=X.pendingFarm;X.pendingFarm=nil
            if op=="start" then X.StartFarmTour() elseif op=="next" then X.AdvanceFarmTour() elseif op=="waypoint" then X.SetFarmWaypoint() end
        end
    end
    X.UpdateMini();X.Try("Navigation-HUD",X.UpdateRouteHUD)
end
local function inventoryChanged()
    X.invDirty=true
    if X.MaintenanceWake then X.MaintenanceWake(false)end
end
function X.ConfigureUpdates()
    local eco=X.db.performance=="Sparsam"
    local function reg(name,normal,slow,fn)
        local key=X.name..name
        if EVENT_MANAGER.UnregisterForUpdate then EVENT_MANAGER:UnregisterForUpdate(key)end
        EVENT_MANAGER:RegisterForUpdate(key,eco and slow or normal,fn)
    end
    reg("Editor",100,150,function()
        local ok,err=pcall(X.PreviewTick)
        if not ok then X.Report("Layout-Live-Vorschau",err);X.EndLayoutPreview(true)end
        X.Try("HUD-Watchdog",X.HUDWatchdog);X.Try("Bildschirmformat",X.CheckResolution);X.Try("Farblook",X.UpdateGraphics)
    end)
    reg("Scenes",200,350,function()if X.layoutPreview then return end;X.Try("Dialog und Menüs",X.UpdateSceneHUD)end)
    reg("Combat",150,250,function()
        if X.layoutPreview then return end
        X.Try("Kampf-HUD",X.UpdateCombat);X.Try("Warnungen",X.UpdateAlert);X.Try("Schilde",X.UpdateShields);X.Try("Rotationshelfer",X.UpdateRotation);X.Try("Vanguard-Kampf",X.UpdateVanguardCombat)
    end)
    reg("DamageAnimation",33,66,function()if X.layoutPreview then return end;X.Try("Kampfzahlen",X.UpdateDamage);X.Try("Balken-Animation",X.UpdateBarAnimations);X.Try("Symbol-Animation",X.UpdateIconMotion)end)
    reg("Map",300,650,function()if X.layoutPreview then return end;X.Try("Mini-Map/Karte",updateMapAndPins)end)
    reg("InventorySteps",150,300,function()
        if X.invDirty and not X.inventoryScan then X.invDirty=false;X.Try("Inventar",X.BeginInventoryScan)end
        if X.inventoryScan then local finished=X.Try("Inventar-Teilscan",X.InventoryStep,eco and 45 or 80);if finished then X.Invalidate()end end
    end)
    reg("ModernHUD",400,750,function()if X.layoutPreview then return end;X.Try("Monitor-HUD",X.UpdateMeter);X.Try("Beute-HUD",X.UpdateLootFeed);X.Try("Lexikon-HUD",X.UpdateLexicon);X.Try("Bericht-HUD",X.UpdateFightReport)end)
    reg("Progress",1000,1700,function()
        if X.layoutPreview then return end
        X.Try("Gruppen-/Build-HUD",X.UpdateSlowHUD);X.Try("Inventar-HUD",X.UpdateInventory);X.Try("Ausrüstungswartung",X.MaintenanceTick);X.Try("Verzauberungen",X.UpdateEnchantBadges);X.Try("Erfahrung",X.UpdateXP);X.Try("Build-Labor",X.UpdateStatPanel);X.Try("Aufgaben",X.UpdateChecklist);X.Try("Expeditionsstatus",X.UpdateUtility);X.Try("Uhr",X.UpdateClock);X.Try("Zentrale",X.UpdateMenu);X.Try("Dungeon-Browser",X.UpdateDungeon);X.Try("Native HUD",X.SyncNativeHUD,false);X.Try("Vanguard",X.UpdateVanguard)
    end)
end
local function init(_,name)
    if name~=X.name or active then return end
    active=true
    EVENT_MANAGER:UnregisterForEvent(X.name,EVENT_ADD_ON_LOADED)
    local defaults=X.Defaults()
    local saved=X.Try("Speicher laden",function()return ZO_SavedVars:NewAccountWide("XBuildNavigatorSaved",1,nil,defaults)end)
    if type(saved)=="table"then X.db=saved else X.db=defaults;X.Say("Speicher nicht verfügbar; aktuelle Sitzung verwendet Standardwerte.")end
    X.Merge(X.db,X.Defaults())
    -- Original restoration precedes all graphical creation and migration.
    X.Try("HUD-Einstellungen",X.RecoverHUDSettings);X.Try("HUD-Migration",X.MigrateHUD);X.Try("HUD-Layout-Migration",X.RecoverHUDLayout);X.Try("Startlayout 8.2",X.MigrateStarterLayout);X.CloseStartupWindows()
    if type(X.db.profiles[X.db.active])~="table" then X.db.active="PvP" end
    X.Try("DPS-Archiv laden",X.LoadDPSRecords);X.db.preview=false;X.Try("Sitzungsstatistik",X.NewSession);X.Try("Layout-Kontext",X.UpdateContext,true)
    X.InstallHUDGuards()
    -- All independent features fail separately and log the first error.
    X.Try("Katalog",X.LoadCatalog)
    X.Try("Inventar",X.BeginInventoryScan);X.Try("Inventar",X.InventoryStep,80)
    X.Try("HUD",X.CreateHUD)
    X.Try("Karten-Pins",X.RegisterPins);X.Try("Quest-Kartenpositionen",X.RegisterQuestPinEvents)
    X.Try("Controller-Menü",X.InitSettings)
    X.Try("Questzeichen-Hook",X.ObserveFloatingMarkers)
    X.Try("Questzeichen-Initialisierung",X.QueueFloatingMarkers)
    X.Try("Native HUD",X.SyncNativeHUD)
    if SLASH_COMMANDS then SLASH_COMMANDS["/xbn"]=X.Slash end
    if EVENT_LOOT_RECEIVED then EVENT_MANAGER:RegisterForEvent(X.name.."Loot",EVENT_LOOT_RECEIVED,function(...)X.Try("Loot",X.Loot,...)end)end
    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE then EVENT_MANAGER:RegisterForEvent(X.name.."Inv",EVENT_INVENTORY_SINGLE_SLOT_UPDATE,inventoryChanged)end
    if EVENT_INVENTORY_FULL_UPDATE then EVENT_MANAGER:RegisterForEvent(X.name.."InvFull",EVENT_INVENTORY_FULL_UPDATE,inventoryChanged)end
    if EVENT_PLAYER_ACTIVATED then EVENT_MANAGER:RegisterForEvent(X.name.."Active",EVENT_PLAYER_ACTIVATED,function()
        X.bossCast={};X.MaintenanceStoreClose();X.MaintenanceWake(true);X.Try("Quest-Marker",X.PlayerActivatedMarkers)
        X.Try("HUD-Wiederherstellung",X.RecoverHUDSettings);X.Try("Layout-Editor verlassen",X.EndLayoutPreview,false)
        X.sourcesCache={};X.Invalidate();X.invDirty=true;X.Try("Layout",X.ApplyLayout)
        X.Try("Native HUD",X.SyncNativeHUD);X.Try("HUD sofort anzeigen",X.RefreshHUDNow)
        if #X.catalog==0 then X.Try("Katalog",X.LoadCatalog) end
    end)end
    if EVENT_PLAYER_DEACTIVATED then EVENT_MANAGER:RegisterForEvent(X.name.."Inactive",EVENT_PLAYER_DEACTIVATED,function()X.Try("HUD-Freigabe",X.RestoreNativeHUD);X.Try("Quest-Fenster-Freigabe",X.RestoreQuestWindow)end)end
    if EVENT_COMBAT_EVENT then EVENT_MANAGER:RegisterForEvent(X.name.."Numbers",EVENT_COMBAT_EVENT,function(...)X.Try("Kampfmonitor",X.MeasureCombat,...);X.Try("Kampfzahlen",X.CombatNumber,...);X.Try("Todesanalyse",X.ObserveCombat,...);X.Try("Boss-Beobachtung",X.ObserveBossCast,...)end);X.combatEventRegistered=true end
    if EVENT_PLAYER_COMBAT_STATE then EVENT_MANAGER:RegisterForEvent(X.name.."State",EVENT_PLAYER_COMBAT_STATE,function(...)X.Try("Kampfstatus",X.CombatState,...);X.MaintenanceWake(true);X.Try("Ausrüstungswartung",X.MaintenanceTick,true);X.Try("Layout-Kontext",X.UpdateContext);X.Try("Native HUD",X.SyncNativeHUD)end) end
    if EVENT_ACTION_SLOT_ABILITY_USED then EVENT_MANAGER:RegisterForEvent(X.name.."Rotation",EVENT_ACTION_SLOT_ABILITY_USED,X.RotationUsed) end
    if EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED then EVENT_MANAGER:RegisterForEvent(X.name.."Hotbar",EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,function()X.Try("Native HUD",X.SyncNativeHUD)end)end
    if CALLBACK_MANAGER then CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged",function()X.Invalidate()end)end
    if EVENT_EXPERIENCE_GAIN then EVENT_MANAGER:RegisterForEvent(X.name.."Experience",EVENT_EXPERIENCE_GAIN,function(...)X.Try("Sitzungs-EP",X.ExperienceGain,...)end)end
    if EVENT_PLAYER_DEAD then EVENT_MANAGER:RegisterForEvent(X.name.."Death",EVENT_PLAYER_DEAD,function()X.Try("Todesanalyse",X.PlayerDied)end)end
    if EVENT_OPEN_STORE then EVENT_MANAGER:RegisterForEvent(X.name.."MaintenanceStore",EVENT_OPEN_STORE,X.MaintenanceStoreOpen)end
    if EVENT_CLOSE_STORE then EVENT_MANAGER:RegisterForEvent(X.name.."MaintenanceStoreClose",EVENT_CLOSE_STORE,X.MaintenanceStoreClose)end
    X.Try("Szenen-Ereignisse",X.RegisterSceneEvents)
    X.ConfigureUpdates();X.Try("HUD sofort anzeigen",X.RefreshHUDNow)
    X.Say("Geladen. Einstellungen > Erweiterungen > XBuild 01–09. /xbn rescue")
end
EVENT_MANAGER:RegisterForEvent(X.name,EVENT_ADD_ON_LOADED,init)
