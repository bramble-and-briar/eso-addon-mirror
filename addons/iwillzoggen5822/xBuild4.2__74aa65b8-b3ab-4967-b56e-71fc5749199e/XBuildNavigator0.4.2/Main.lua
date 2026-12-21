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
end
local function init(_,name)
    if name~=X.name or active then return end
    active=true
    EVENT_MANAGER:UnregisterForEvent(X.name,EVENT_ADD_ON_LOADED)
    X.db=ZO_SavedVars:NewAccountWide("XBuildNavigatorSaved",1,nil,X.Defaults())
    X.Merge(X.db,X.Defaults());X.MigrateHUD()
    if not X.db.profiles[X.db.active] then X.db.active="PvP" end
    -- All independent features fail separately and log the first error.
    X.Try("Katalog",X.LoadCatalog)
    X.Try("Inventar",X.BeginInventoryScan);X.Try("Inventar",X.InventoryStep,80)
    X.Try("HUD",X.CreateHUD)
    X.Try("Karten-Pins",X.RegisterPins)
    X.Try("Controller-Menü",X.InitSettings)
    if X.db.questIcons then X.Try("Questgeber-Zeichen",X.ApplyQuestIndicators,true) end
    X.Try("Native HUD",X.SyncNativeHUD)
    if SLASH_COMMANDS then SLASH_COMMANDS["/xbn"]=X.Slash end
    if EVENT_LOOT_RECEIVED then EVENT_MANAGER:RegisterForEvent(X.name.."Loot",EVENT_LOOT_RECEIVED,function(...)X.Try("Loot",X.Loot,...)end)end
    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE then EVENT_MANAGER:RegisterForEvent(X.name.."Inv",EVENT_INVENTORY_SINGLE_SLOT_UPDATE,inventoryChanged)end
    if EVENT_INVENTORY_FULL_UPDATE then EVENT_MANAGER:RegisterForEvent(X.name.."InvFull",EVENT_INVENTORY_FULL_UPDATE,inventoryChanged)end
    if EVENT_PLAYER_ACTIVATED then EVENT_MANAGER:RegisterForEvent(X.name.."Active",EVENT_PLAYER_ACTIVATED,function()
        X.QueueFloatingMarkers();X.Try("Native HUD",X.SyncNativeHUD);X.sourcesCache={};X.Invalidate();X.invDirty=true;X.Try("Layout",X.ApplyLayout)
        if #X.catalog==0 then X.Try("Katalog",X.LoadCatalog) end
    end)end
    if EVENT_COMBAT_EVENT then EVENT_MANAGER:RegisterForEvent(X.name.."Numbers",EVENT_COMBAT_EVENT,function(...)X.Try("Kampfmonitor",X.MeasureCombat,...);X.Try("Kampfzahlen",X.CombatNumber,...)end) end
    if EVENT_PLAYER_COMBAT_STATE then EVENT_MANAGER:RegisterForEvent(X.name.."State",EVENT_PLAYER_COMBAT_STATE,X.CombatState) end
    if EVENT_ACTION_SLOT_ABILITY_USED then EVENT_MANAGER:RegisterForEvent(X.name.."Rotation",EVENT_ACTION_SLOT_ABILITY_USED,X.RotationUsed) end
    if EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED then EVENT_MANAGER:RegisterForEvent(X.name.."Hotbar",EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,function()X.Try("Native HUD",X.SyncNativeHUD)end)end
    if CALLBACK_MANAGER then CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged",function()X.Invalidate()end)end
    EVENT_MANAGER:RegisterForUpdate(X.name.."Combat",150,function()X.Try("Kampf-HUD",X.UpdateCombat); X.Try("Schnellslot",X.UpdateQuickslot);X.Try("Warnungen",X.UpdateAlert);X.Try("Schilde",X.UpdateShields);X.Try("Rotationshelfer",X.UpdateRotation)end)
    EVENT_MANAGER:RegisterForUpdate(X.name.."DamageAnimation",50,function()X.Try("Kampfzahlen",X.UpdateDamage);X.Try("Balken-Animation",X.UpdateBarAnimations)end)
    EVENT_MANAGER:RegisterForUpdate(X.name.."Map",300,function()X.Try("Mini-Map/Karte",updateMapAndPins)end)
    EVENT_MANAGER:RegisterForUpdate(X.name.."InventorySteps",150,function()
        if X.invDirty and not X.inventoryScan then X.invDirty=false;X.Try("Inventar",X.BeginInventoryScan) end
        if X.inventoryScan then local finished=X.Try("Inventar-Teilscan",X.InventoryStep,80);if finished then X.Invalidate() end end
    end)
    EVENT_MANAGER:RegisterForUpdate(X.name.."ModernHUD",400,function()
        X.Try("Monitor-HUD",X.UpdateMeter);X.Try("Beute-HUD",X.UpdateLootFeed);X.Try("Lexikon-HUD",X.UpdateLexicon);X.Try("Bericht-HUD",X.UpdateFightReport)
    end)
    EVENT_MANAGER:RegisterForUpdate(X.name.."Progress",1000,function()
        X.Try("Gruppen-/Build-HUD",X.UpdateSlowHUD); X.Try("Inventar-HUD",X.UpdateInventory); X.Try("Verzauberungen",X.UpdateEnchantBadges);X.Try("Erfahrung",X.UpdateXP);X.Try("Build-Labor",X.UpdateStatPanel);X.Try("Aufgaben",X.UpdateChecklist);X.Try("Expeditionsstatus",X.UpdateUtility);X.Try("Uhr",X.UpdateClock);X.Try("Zentrale",X.UpdateMenu); X.Try("Dungeon-Browser",X.UpdateDungeon);X.Try("Native HUD",X.SyncNativeHUD)
    end)
    X.Say("Geladen. Einstellungen > Erweiterungen > XBuild 01–06. /xbn menu")
end
EVENT_MANAGER:RegisterForEvent(X.name,EVENT_ADD_ON_LOADED,init)
