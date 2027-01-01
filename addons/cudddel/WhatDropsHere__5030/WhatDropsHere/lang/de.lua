-- lang/de.lua
-- German strings (override the English ones from lang/en.lua)

local WDH            = WhatDropsHere
local WDH_STRINGS    = WDH.L
local WDH_SLOT_NAMES = WDH.SLOT_NAMES
local WDH_CAT_NAMES  = WDH.CAT_NAMES

local function Override(target, source)
    for key, value in pairs(source) do target[key] = value end
end

Override(WDH_STRINGS, {
    -- General
    PREFIX              = "|c66CCFF[WDH]|r ",
    DEBUG_PREFIX        = "|c888888[WDH-Debug]|r ",

    -- Debug
    DEBUG_ON            = "|c88FF88[WDH]|r Debug-Modus AN.",
    DEBUG_OFF           = "|c88FF88[WDH]|r Debug-Modus AUS.",
    -- %s = source, %s = zone, %s = targetType, %s = AoE setting, %d = gold, %s = type
    DEBUG_SESSION       = "%s |cAAAAAA(Zone: %s, targetType=%s, AoE-Einstellung=%s, Gold=%d, Art=%s)|r",
    -- %s = item, %d = count, %s = category
    DEBUG_PREV          = "Reste von %s? Abstand %.1f m",
    DEBUG_ITEM          = "  %s x%d |cAAAAAA-> %s|r",
    -- %s = item link, %d = count
    DEBUG_NO_WINDOW     = "Beute ohne Lootfenster: %s x%d",
    DEBUG_NEW_TARGET    = "Neues Ziel ohne LOOT_CLOSED dazwischen, vorherige Sitzung abgeschlossen.",
    -- %s = source
    DEBUG_REOPEN        = "%s erneut geöffnet, nur bekannte Reste - nicht erneut gezählt.",
    DEBUG_FROM_CONTAINER = "  |cAAAAAAName der Quelle vom benutzten Behälter im Inventar: %s|r",
    -- %s = source, %s = name of the game setting
    DEBUG_AOE_SKIPPED   = "%s: „%s“ ist an, nicht gezählt:",
    DEBUG_NO_NAME       = "Plünderung ohne Namen der Quelle verworfen:",
    -- %s = action, %s = target
    DEBUG_INTERACT_DIALOG = "%s öffnet einen Dialog: keine Beutequelle",
    DEBUG_HARVEST       = "Geerntet in %.1f Sek. (vom Tastendruck bis zur Beute)",
    DEBUG_INTERACT      = "Interaktion: %s - %s |cAAAAAA(Info=%s, Kontext=%s, Einheit=%s)|r",
    -- %s = item link, %d = count, %s = source of the open loot window
    DEBUG_DURING_WINDOW = "Beute während Lootfenster, aber nicht in dessen Liste (nicht gezählt): %s x%d (Fenster: %s)",
    DEBUG_AFTER_WINDOW  = "Beute kurz nach Lootfenster, aber nicht in dessen Liste (nicht gezählt): %s x%d",
    DEBUG_TIMEOUT       = "Kein LOOT_CLOSED nach 5 Sek., Sitzung trotzdem gespeichert.",
    DEBUG_LATE          = "|cFFAA00Lootfenster war schon leer (Auto-Loot war schneller), Beute aus dem Eingang gezählt:|r",

    -- Statistics (/wdh)
    -- %s = source, %s = zone, %d = loots, %d = gold
    RECORD_HEADER       = "|cFFFFFF%s|r |cAAAAAA(%s)|r - %dx geplündert, %d Gold",
    RECORD_ALL_ZONES    = "alle %d Zonen",
    RECORD_PICKPOCKET   = " |cFFAA00[Taschendiebstahl]|r",
    RECORD_THEFT        = " |cFF6666[Diebstahl]|r",
    RECORD_LOOSE        = "Einzelne Gegenstände",
    DEBUG_LOOSE_IGNORED = "|cFFAA00Herumliegender Gegenstand (%s), nicht gespeichert:|r",
    -- %s = name, %d = count, %d = hits, %d = loots, %s = qualities
    RECORD_LINE         = "  %s: %d gesamt, in %d von %d (%s)",
    RECORD_ITEM         = "      %s: %d gesamt, in %d von %d (%s)",
    -- %s = set name, %s = slots, %d = count, %d = hits, %d = loots, %s = qualities
    RECORD_SET          = "  Set %s [%s]: %d gesamt, in %d von %d (%s)",
    RECORD_NONE         = "|cAAAAAA[WDH]|r Keine Daten gefunden.",
    RECORD_NO_LAST      = "|cAAAAAA[WDH]|r Keine letzte Quelle bekannt. Verwendung: /wdh [Name der Quelle], Übersicht: /wdh_zones",

    -- Zone list (/wdh_zone)
    ZONE_HEADER         = "|cFFFFFF[WDH] Quellen in %s:|r",
    ZONE_ENTRY          = "  %s: %dx",

    -- Zone overview (/wdh_zones)
    ZONES_HEADER        = "|cFFFFFF[WDH] Gespeicherte Daten:|r",
    -- %s = zone, %d = sources, %d = loots
    ZONES_ENTRY         = "  %s: %d Quellen, %d Plünderungen",

    -- Crosshair display
    -- %d = loots
    HUD_HEADER          = "|cAAAAAA%dx geplündert|r",
    -- %s = name of the game setting
    HUD_AOE_HINT        = "|cFFAA00„%s“ ist an: wird nicht gezählt|r",
    HUD_ZONES           = "|cAAAAAA · %d Zonen|r",
    -- %d = gold per loot
    HUD_GOLD            = "|cAAAAAA · Ø %d Gold|r",
    -- %s = name (colored), %d = count, %d = percent
    HUD_ITEM            = "%s  |cAAAAAA%dx · %d %%|r",
    -- %s = set name (colored), %s = slots, %d = count, %d = percent
    HUD_SET             = "%s [%s]  |cAAAAAA%dx · %d %%|r",
    -- %d = number of further entries, %s = name for /wdh
    HUD_MORE            = "|cAAAAAA+%d weitere (/wdh %s)|r",

    -- Settings
    NAMES_SET           = "|c88FF88[WDH]|r Am Fadenkreuz mit Namen ab: %s",
    NAMES_USAGE         = "|cFFFF00[WDH]|r Verwendung: /wdh_names 0-5 (0 = alles mit Namen, 2 = ab grün, 3 = ab blau)",
    SHOW_SET            = "|c88FF88[WDH]|r Anzeige-Schwelle für alle eingeschalteten Arten von Quellen: %s",
    SHOW_USAGE          = "|cFFFF00[WDH]|r Verwendung: /wdh_show 0-5 (0 = alles, 1 = ab weiß, 3 = ab blau)",
    HUD_ON              = "|c88FF88[WDH]|r Anzeige am Fadenkreuz AN.",
    HUD_OFF             = "|c88FF88[WDH]|r Anzeige am Fadenkreuz AUS.",
    HUD_UNITS_ON        = "|c88FF88[WDH]|r Anzeige für lebende Ziele AN.",
    HUD_UNITS_OFF       = "|c88FF88[WDH]|r Anzeige für lebende Ziele AUS.",
    SETS_ON             = "|c88FF88[WDH]|r Fenster mit den Sets der Zone AN.",
    SETS_OFF            = "|c88FF88[WDH]|r Fenster mit den Sets der Zone AUS.",

    -- Zone sets window
    SETS_SUBTITLE       = "Sets",
    SETS_SEEN           = "%dx gefunden",
    SETS_MORE           = "+%d weitere",
    SETS_NONE           = "Noch keine Sets für diese Zone bekannt.",
    SETS_NO_LIBSETS     = "Nur selbst gefundene Sets. Alle Sets der Zone mit LibSets.",
    SETS_GROUP_OVERLAND = "Beute",
    SETS_GROUP_ANTIQUITY = "Antiquitäten",
    SETS_GROUP_CRAFTED  = "Herstellbar",
    SETS_GROUP_DUNGEON  = "Verlies",
    SETS_GROUP_TRIAL    = "Prüfung",
    SETS_NORMAL         = "Normal",
    SETS_VETERAN        = "Veteran",

    -- Reset
    RESET_CONFIRM       = "ja",
    RESET_USAGE         = "|cFFFF00[WDH]|r Alle Daten löschen: /wdh_reset ja",
    RESET_DONE          = "|c88FF88[WDH]|r Alle Daten gelöscht.",

    -- Misc
    PICKPOCKET_UNKNOWN  = "Unbekanntes Opfer",
    LEAD_NAME           = "Spur: %s",
    DIG_SITE            = "Ausgrabungsstätte",
    DEBUG_DIG_START     = "Ausgrabung: %s (%s)",
    DEBUG_DIG_FAILED    = "Ausgrabung misslungen (%s), nicht gezählt.",
    DEBUG_DIG_REWARD    = "  %s: Belohnung der Antiquität, nicht gezählt",
    ZONE_ANYWHERE       = "überall",
    SET_UNKNOWN         = "Set #%d",
})

-- Settings menu (LibAddonMenu)
WDH_STRINGS.MENU_INTRO            = "Merkt sich, was dir jede Beutequelle bisher gegeben hat, und zeigt es am Fadenkreuz an.\n" ..
                                    "|cFFFF88Alle Plünderungen werden gespeichert (Leichen siehe unten).|r Die Anzeige-Einstellungen bestimmen nur, was am Fadenkreuz erscheint."
WDH_STRINGS.MENU_AOE_HEADER       = "Leichen genau zählen"
WDH_STRINGS.MENU_AOE_ON           = "|cFFAA00Die Spieleinstellung „%s“ ist an: Leichen werden nicht gezählt.|r\n" ..
                                    "Das Spiel legt die Beute mehrerer Leichen in ein Fenster und nennt nur einen Namen. Alle anderen Quellen zählen weiter."
WDH_STRINGS.MENU_AOE_OFF          = "|c88FF88Die Spieleinstellung „%s“ ist aus: Leichen werden gezählt.|r"
WDH_STRINGS.MENU_AOE_BUTTON       = "Ausschalten"
WDH_STRINGS.MENU_AOE_BUTTON_TT    = "Schaltet die Spieleinstellung „%s“ aus. Danach musst du jede Leiche einzeln plündern."
WDH_STRINGS.MENU_AOE_HINT         = "Hinweis am Fadenkreuz"
WDH_STRINGS.MENU_AOE_HINT_TT      = "Zeigt an Leichen einen Hinweis, solange „%s“ an ist und sie deshalb nicht gezählt werden."
WDH_STRINGS.MENU_HUD_HEADER       = "Anzeige am Fadenkreuz"
WDH_STRINGS.MENU_HUD              = "Anzeige einschalten"
WDH_STRINGS.MENU_HUD_TT           = "Zeigt neben dem Fadenkreuz, was die anvisierte Quelle dir bisher gegeben hat. Im Kampf ausgeblendet."
WDH_STRINGS.MENU_MAX_LINES        = "Einträge höchstens"
WDH_STRINGS.MENU_MAX_LINES_TT     = "Weitere Einträge erscheinen als \"+N weitere\". Vollständige Liste mit /wdh <Name>."
WDH_STRINGS.MENU_TYPES_HEADER     = "Anzeige nach Art der Quelle"
WDH_STRINGS.MENU_TYPES_INFO       = "Je Art der Quelle: ab welcher Qualität Einträge am Fadenkreuz erscheinen, oder \"Aus\". Darunter liegende Einträge werden nur ausgeblendet, gespeichert wird immer alles."
WDH_STRINGS.MENU_ENEMIES          = "Feinde"
WDH_STRINGS.MENU_ENEMIES_TT       = "Leichen von Gegnern, Tieren und NPCs."
WDH_STRINGS.MENU_UNITS            = "   auch lebende Feinde"
WDH_STRINGS.MENU_SETS_HEADER      = "Sets der Zone"
WDH_STRINGS.MENU_SETS             = "Fenster anzeigen"
WDH_STRINGS.MENU_SETS_TT          = "Fenster auf dem HUD mit den Sets, die in der aktuellen Zone droppen (mit LibSets alle), " ..
                                    "wie viele Teile du davon gesammelt und wie viele du hier gefunden hast. " ..
                                    "Mit dem Mauszeiger verschiebbar. Im Kampf ausgeblendet. Auch /wdh_sets oder per Tastenbelegung."
WDH_STRINGS.MENU_SETS_OVERLAND    = "Beute in der offenen Welt"
WDH_STRINGS.MENU_SETS_OVERLAND_TT = "Sets von Gegnern, Bossen, Gewölben, öffentlichen Verliesen und Truhen der Zone " ..
                                    "(auch Cyrodiil, Kaiserstadt, Schlachtfelder)."
WDH_STRINGS.MENU_SETS_ANTIQUITY   = "Antiquitäten"
WDH_STRINGS.MENU_SETS_ANTIQUITY_TT = "Mythische Gegenstände der Zone: Sets aus einem Teil, die man ausgräbt und aus Fragmenten zusammensetzt."
WDH_STRINGS.MENU_SETS_CRAFTED     = "Herstellbare Sets"
WDH_STRINGS.MENU_SETS_CRAFTED_TT  = "Sets, die an den Set-Handwerksstationen der Zone hergestellt werden. Sie droppen nie."
WDH_STRINGS.MENU_SETS_DUNGEON     = "Sets aus Verliesen"
WDH_STRINGS.MENU_SETS_DUNGEON_TT  = "Sets aus Verliesen und Arenen, auch Monstersets. Nur im jeweiligen Verlies bzw. in der Arena."
WDH_STRINGS.MENU_SETS_TRIAL       = "Sets aus Prüfungen"
WDH_STRINGS.MENU_SETS_TRIAL_TT    = "Sets aus Prüfungen. Nur in der jeweiligen Prüfung."
WDH_STRINGS.MENU_UNITS_TT         = "Zeigt die Statistik schon beim Anvisieren eines lebenden Ziels (außerhalb des Kampfes)."
WDH_STRINGS.MENU_CONTAINERS       = "Truhen und Behälter"
WDH_STRINGS.MENU_CONTAINERS_TT    = "Truhen, Säcke, Fässer, Kisten, Rucksäcke und andere Behälter mit Lootfenster."
WDH_STRINGS.MENU_RESOURCES        = "Rohstoffe"
WDH_STRINGS.MENU_RESOURCES_TT     = "Erz, Holz, Pflanzen, Fasern, Runensteine, Lösungsmittel."
WDH_STRINGS.MENU_ALL_ZONES        = "Rohstoffe aller Zonen zusammenfassen"
WDH_STRINGS.MENU_ALL_ZONES_TT     = "Zeigt die Statistik eines Rohstoffvorkommens oder eingesammelten Kleintiers (z. B. Schmetterling) aus allen Zonen zusammen, am Fadenkreuz und mit /wdh. Spuren erscheinen nur für die aktuelle Zone. Fischgründe, Truhen, Psijik-Portale und Diebesgut bleiben je Zone getrennt. Gespeichert wird weiterhin je Zone."
WDH_STRINGS.MENU_OTHER            = "Kleintiere und Sonstiges"
WDH_STRINGS.MENU_OTHER_TT         = "Mit \"Nehmen\" eingesammelte Kleintiere und Gegenstände ohne Lootfenster."
WDH_STRINGS.MENU_THEFT            = "Diebstahl"
WDH_STRINGS.MENU_THEFT_TT         = "Fremde Behälter, Tresore und Gegenstände, die jemandem gehören. Werden getrennt von gleichnamigen freien Behältern gespeichert."
WDH_STRINGS.MENU_EXCAVATION       = "Ausgrabungsstätten"
WDH_STRINGS.MENU_EXCAVATION_TT    = "Beifang gelungener Ausgrabungen. Die Antiquität selbst wird nicht gezählt."
WDH_STRINGS.MENU_DATA_HEADER      = "Datenbank"
WDH_STRINGS.MENU_DATA_INFO        = "Jede Plünderung wird vollständig gespeichert: jedes Item mit Item-ID und Kategorie. Alle Einstellungen oben betreffen nur die Anzeige und lassen sich jederzeit ändern, auch rückwirkend."
WDH_STRINGS.MENU_NAME_QUALITY     = "Mit Namen anzeigen ab Qualität"
WDH_STRINGS.MENU_NAME_QUALITY_TT  = "Darunter erscheinen Items zusammengefasst in ihrer Kategorie (z. B. \"Schmiedematerial\"). Set-Gegenstände, Einrichtung, Stilseiten, Schatzkarten und Spuren immer mit Namen; Trash, Schätze und Ausrüstung ohne Set immer als Kategorie. Vollständige Liste mit /wdh <Name>."
-- %d = zones, %d = sources, %d = loots
WDH_STRINGS.MENU_DATA_SUMMARY     = "Gespeichert: %d Zonen, %d Quellen, %d Plünderungen."
WDH_STRINGS.MENU_ZONES            = "Zonen im Chat"
WDH_STRINGS.MENU_ZONES_TT         = "Listet alle Zonen mit gespeicherten Daten im Chat auf (wie /wdh_zones)."
WDH_STRINGS.MENU_RESET            = "Alle Daten löschen"
WDH_STRINGS.MENU_RESET_TT         = "Löscht alle gesammelten Plünderungen. Die Einstellungen bleiben erhalten."
WDH_STRINGS.MENU_RESET_WARNING    = "Alle gesammelten Plünderungen werden unwiderruflich gelöscht."
WDH_STRINGS.MENU_DEV_HEADER       = "Entwicklung"
WDH_STRINGS.MENU_DEBUG            = "Debug-Ausgabe im Chat"
WDH_STRINGS.MENU_DEBUG_TT         = "Zeigt jede Plünderung mit Quelle, Art und Kategorien im Chat. Gilt für alle Charaktere."

-- Per-character settings
-- %s = character name
WDH_STRINGS.MENU_CHAR_INFO        = "Die Anzeige-Einstellungen gelten nur für |cFFFFFF%s|r. Jeder Charakter hat seine eigenen."
WDH_STRINGS.MENU_SHOW_OFF         = "Aus"
WDH_STRINGS.MENU_COPY_HEADER      = "Einstellungen anderer Charaktere"
WDH_STRINGS.MENU_COPY_INFO        = "Übernimmt alle Anzeige-Einstellungen eines anderen Charakters für diesen Charakter."
WDH_STRINGS.MENU_COPY_FROM        = "Kopieren von"
WDH_STRINGS.MENU_COPY_FROM_TT     = "Ein Charakter erscheint hier, sobald er einmal mit What Drops Here? eingeloggt war."
WDH_STRINGS.MENU_COPY_NONE        = "(keine anderen Charaktere)"
WDH_STRINGS.MENU_COPY             = "Übernehmen"
WDH_STRINGS.MENU_COPY_TT          = "Ersetzt die Anzeige-Einstellungen dieses Charakters durch die des gewählten Charakters."
WDH_STRINGS.MENU_COPY_WARNING     = "Die Anzeige-Einstellungen dieses Charakters werden überschrieben."
-- %s = character name
WDH_STRINGS.COPY_DONE             = "|c88FF88[WDH]|r Anzeige-Einstellungen von %s übernommen."

-- Gear slots
Override(WDH_SLOT_NAMES, {
    armor   = "Rüstung",
    weapon  = "Waffe",
    jewelry = "Schmuck",
    -- New slot since API 101052; name from the game, the German term is not settled yet
    trinket = ITEMTYPE_TRINKET and GetString("SI_ITEMTYPE", ITEMTYPE_TRINKET) or "Trinket",
})

-- Category display names (keys from WDH_Categories.lua)
Override(WDH_CAT_NAMES, {
    SET             = "Set-Ausrüstung",
    GEAR_ARMOR      = "Rüstung ohne Set",
    GEAR_WEAPON     = "Waffe ohne Set",
    GEAR_JEWELRY    = "Schmuck ohne Set",
    GEAR_COMPANION  = "Gefährten-Ausrüstung",
    TREASURE        = "Schätze",
    TRASH           = "Trash",
    FURNISHING      = "Einrichtung",
    FURNISHING_PLAN = "Bauplan",
    MOTIF           = "Stilbuch",
    STYLE_PAGE      = "Stilseite",
    RECIPE          = "Rezept",
    COLLECTIBLE     = "Sammlungsstück",
    TREASURE_MAP    = "Schatzkarte",
    SURVEY          = "Fundbericht",
    SCRIBING_INK    = "Leuchtende Tinte",
    TROPHY          = "Trophäe",
    CONTAINER       = "Behälter",
    MAT_SMITH       = "Schmiedematerial",
    MAT_CLOTH       = "Schneidermaterial (Stoff)",
    MAT_LEATHER     = "Schneidermaterial (Leder)",
    MAT_WOOD        = "Schreinermaterial",
    MAT_JEWELRY     = "Schmuckmaterial",
    MAT_STYLE       = "Stilmaterial",
    MAT_TRAIT       = "Eigenschaftsmaterial",
    MAT_FURNISHING  = "Einrichtungsmaterial",
    TEMPER          = "Härtungsmittel",
    REAGENT         = "Reagenz",
    SOLVENT         = "Lösungsmittel",
    INGREDIENT      = "Zutat",
    FISH            = "Fisch",
    RUNE_ASPECT     = "Aspektrune",
    RUNE_ESSENCE    = "Essenzrune",
    RUNE_POTENCY    = "Machtrune",
    LURE            = "Köder",
    CONSUMABLE      = "Verbrauchsgut",
    GLYPH           = "Glyphe",
    SOUL_GEM        = "Seelenstein",
    TOOL            = "Werkzeug",
    LEAD            = "Spur",
    TRINKET         = ITEMTYPE_TRINKET and GetString("SI_ITEMTYPE", ITEMTYPE_TRINKET) or "Trinket",
    NO_ITEM         = "Sonstiges (kein Item)",
    MISC            = "Sonstiges",
})

-- Keybind (bindings.xml)
SafeAddString(SI_BINDING_NAME_WHATDROPSHERE_TOGGLE_ZONE_SETS, "Sets der Zone ein-/ausblenden", 1)
