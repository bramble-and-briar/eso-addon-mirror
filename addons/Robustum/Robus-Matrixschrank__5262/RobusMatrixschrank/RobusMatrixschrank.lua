RobusMatrixschrank = {}

local RMS = RobusMatrixschrank

RMS.name = "RobusMatrixschrank"
-- Release metadata: keep manifest Version, AddOnVersion and APIVersion in sync.
RMS.version = "0.0.7"
RMS.addOnVersion = 7
RMS.supportedAPIVersions = { [101051] = true }

-- Informational only: an unknown API does not prove incompatibility.
function RMS.GetAPICompatibility()
    if type(GetAPIVersion) ~= "function" then return nil, "unknown" end
    local ok, api = pcall(GetAPIVersion)
    if not ok or type(api) ~= "number" then return nil, "unknown" end
    return api, RMS.supportedAPIVersions[api] and "listed" or "unverified"
end
RMS.author = "Robustum"

-- ========================================
-- TASTATURBELEGUNG
-- ========================================

ZO_CreateStringId(
    "SI_BINDING_NAME_RMS_TOGGLE_WINDOW",
    "Matrixschrank öffnen / schließen"
)

-- ========================================
-- RAID-LISTE
-- ========================================

RMS.raids = {
    "Sonnspitz",
    "Wolkenruh",
    "Hallen der Fertigung",
    "Schlund von Lorkhaj",
    "Ätherisches Archiv",
}

-- ========================================
-- MATRIX-EINSTELLUNGEN
-- ========================================

RMS.matrix = {
    maxSetups = 20,
    columns = 2,
    abilitySlots = 6,
}

-- ========================================
-- STANDARDEINSTELLUNGEN
-- ========================================

RMS.defaults = {
    selectedRaid = 1,
    windowWidth = 800,
    windowHeight = 800,
    raidSetups = {},
}

-- ========================================
-- AUSRUESTUNGSPLAETZE
-- ========================================

RMS.equipmentSlots = {

    { key = "head", slot = EQUIP_SLOT_HEAD, name = "Kopf" },
    { key = "shoulders", slot = EQUIP_SLOT_SHOULDERS, name = "Schultern" },
    { key = "chest", slot = EQUIP_SLOT_CHEST, name = "Brust" },
    { key = "hands", slot = EQUIP_SLOT_HAND, name = "Hände" },
    { key = "waist", slot = EQUIP_SLOT_WAIST, name = "Taille" },
    { key = "legs", slot = EQUIP_SLOT_LEGS, name = "Beine" },
    { key = "feet", slot = EQUIP_SLOT_FEET, name = "Füße" },

    { key = "neck", slot = EQUIP_SLOT_NECK, name = "Halskette" },
    { key = "ring1", slot = EQUIP_SLOT_RING1, name = "Ring 1" },
    { key = "ring2", slot = EQUIP_SLOT_RING2, name = "Ring 2" },

    { key = "mainHand", slot = EQUIP_SLOT_MAIN_HAND, name = "Hauptwaffe" },
    { key = "offHand", slot = EQUIP_SLOT_OFF_HAND, name = "Nebenhand" },

    { key = "backupMain", slot = EQUIP_SLOT_BACKUP_MAIN, name = "Zweite Hauptwaffe" },
    { key = "backupOff", slot = EQUIP_SLOT_BACKUP_OFF, name = "Zweite Nebenhand" },

}

-- ========================================
-- STATUSMELDUNGEN
-- ========================================


-- 22.8.10c3: display-only localization
local rmsEnglishText = {
    ["Setup nicht gefunden."] = "Setup not found.",
    ["Dieses Setup ist bereits leer."] = "This setup is already empty.",
    ["Dieses Setup ist geschützt."] = "This setup is protected.",
    ["Setup konnte nicht gelöscht werden."] = "Could not delete setup.",
    ["Ein Vorgang läuft bereits."] = "An operation is already in progress.",
    ["Ungültige Bufffood-Gegenstands-ID."] = "Invalid buff food item ID.",
    ["Bufffood-Sicherheitsmodul fehlt."] = "Buff food safety module unavailable.",
    ["Setup-Verwaltung nicht bereit."] = "Setup management not ready.",
    ["Setup-Daten fehlen."] = "Setup data missing.",
    ["Raidauswahl wurde geändert."] = "Raid selection changed.",
    ["Setup wurde zwischenzeitlich geändert."] = "Setup has changed in the meantime.",
    ["Setup-Löschung derzeit nicht möglich."] = "Setup deletion currently unavailable.",
    ["Bufffood abgelaufen!"] = "Buff food expired!",
    ["SETUP ENDGÜLTIG LÖSCHEN"] = "DELETE SETUP PERMANENTLY",
    ["SETUP ZURÜCKSETZEN"] = "RESET SETUP",
    ["Löschen"] = "Delete",
    ["Zurücksetzen"] = "Reset",
    ["Abbrechen"] = "Cancel",
}
local rmsEnglishFragments = {
    {"Manuelles Speichern und Anwenden bleiben möglich.", "Manual saving and applying remain available."},
    {"Automatik konnte nicht umgeschaltet werden.", "Could not toggle automation."},
    {"Vollständige CP-Erfassung fehlgeschlagen.", "Complete CP capture failed."},
    {"Fehler bei der Championpunkte-Erkennung.", "Error detecting Champion Points."},
    {"Automatische Anwendung nicht gestartet.", "Automatic application not started."},
    {"Ausrüstung fehlt. Wechsel abgebrochen.", "Equipment missing. Swap aborted."},
    {"Automatisches Bufffood freigegeben.", "Automatic buff food enabled."},
    {"Automatisches Bufffood deaktiviert.", "Automatic buff food disabled."},
    {"Alter Speicherstand – neu speichern", "Old saved data – save again"},
    {"CP-Wechsel im Kampf nicht möglich.", "Cannot change CP in combat."},
    {"AssignSkillToSlotByAbilityId fehlt", "AssignSkillToSlotByAbilityId unavailable"},
    {"Waffenleisten werden angewendet...", "Applying skill bars..."},
    {"Food-Test: Mehrere ID-Kandidaten.", "Food test: Multiple candidate IDs."},
    {"CP-Wechsel im Kampf abgebrochen.", "CP change aborted in combat."},
    {"Anwenden im Kampf nicht möglich.", "Cannot apply in combat."},
    {"Keine Waffenleisten gespeichert.", "No skill bars saved."},
    {"Automatisches Laden freigegeben.", "Automatic loading enabled."},
    {"Automatisches Laden deaktiviert.", "Automatic loading disabled."},
    {"Food-Test: Kein Namens-Treffer.", "Food test: No matching name."},
    {"Aktive CP werden angewendet...", "Applying active CP..."},
    {"Gespeicherte CP-Leiste fehlt.", "Saved CP bar missing."},
    {"Keine CP-Bestätigung von ESO.", "No CP confirmation from ESO."},
    {"Anwenden im Kampf abgebrochen", "Application aborted in combat"},
    {"Keine Ausrüstung gespeichert.", "No equipment saved."},
    {"Bufffood: Gebiets-API prüfen.", "Buff food: Check zone API."},
    {"SHIFT + Linksklick: Speichern", "SHIFT + Left click: Save"},
    {"Champion-Ergebniscode fehlt.", "Champion result code missing."},
    {"Waffenleisten-Slots korrekt.", "skill bar slots correct."},
    {"Ausrüstung wird angelegt...", "Equipping gear..."},
    {"Waffenleisten-Manager fehlt", "Skill bar manager unavailable"},
    {"ESO hat Einsetzen abgelehnt", "ESO rejected slotting"},
    {"Championpunkte gespeichert.", "Champion Points saved."},
    {"GESPEICHERTE CHAMPIONPUNKTE", "SAVED CHAMPION POINTS"},
    {"CP-Wechsel fehlgeschlagen:", "CP change failed:"},
    {"Gegenstand wird verschoben", "Moving item"},
    {"Waffenleistendaten fehlen.", "Skill bar data missing."},
    {"Food-Test: Rucksackfehler.", "Food test: Inventory error."},
    {"von 12 Plätzen gespeichert", "of 12 slots saved"},
    {"Ungültiger Speicherplatz.", "Invalid setup slot."},
    {"ESO hat Ablegen abgelehnt", "ESO rejected unequipping"},
    {"Gegenstand nicht gefunden", "Item not found"},
    {"ESO hat Anlegen abgelehnt", "ESO rejected equipping"},
    {"Food-Test: 1 ID-Kandidat.", "Food test: One candidate ID."},
    {"nicht vollständig bekannt", "not fully known"},
    {"Champion-Ereignis fehlt.", "Champion event missing."},
    {"Ausrüstungsdaten fehlen.", "Equipment data missing."},
    {"Doppelte Gegenstands-ID.", "Duplicate item ID."},
    {"Schriftlehre-ID ungültig", "Invalid scribing ID"},
    {"Anwenden läuft bereits.", "Application already in progress."},
    {"CP-Wechselsperre: Noch ", "CP change cooldown: "},
    {"Speicherdaten ungültig.", "Invalid saved data."},
    {"Bufffood-Automatik: Aus", "Automatic buff food: Off"},
    {"Linksklick: Ausschalten", "Left click: Disable"},
    {"Linksklick: Einschalten", "Left click: Enable"},
    {"Champion-Leiste fehlt.", "Champion bar missing."},
    {"Zustand nicht erreicht", "Target state not reached"},
    {"Schriftlehre-API fehlt", "Scribing API unavailable"},
    {"Bufffood-Daten fehlen.", "Buff food data missing."},
    {"Gesamtanwendung fehlt.", "Complete apply unavailable."},
    {"Noch nicht gespeichert", "Not saved yet"},
    {"Championdaten fehlen.", "Champion data missing."},
    {"Speicherdaten fehlen.", "Saved data missing."},
    {"Nicht freigeschaltet.", "Not unlocked."},
    {"Keine CP gespeichert.", "No CP saved."},
    {"Gegenstands-ID fehlt.", "Item ID missing."},
    {"UnequipItem-API fehlt", "UnequipItem API unavailable"},
    {"Gegenstände korrekt.", "items correct."},
    {"EquipItem-API fehlt", "EquipItem API unavailable"},
    {"Entfernen abgelehnt", "Removal rejected"},
    {"Bufffood-Automatik:", "Automatic buff food:"},
    {"Rucksack-API fehlt.", "Inventory API unavailable."},
    {"Unbekannter Fehler", "Unknown error"},
    {"aktive CP korrekt.", "active CP correct."},
    {"ESO-Ergebniscode:", "ESO result code:"},
    {"Ungültige CP-ID.", "Invalid CP ID."},
    {"Ungültiger Slot ", "Invalid slot "},
    {"Sonstiges Gebiet", "Other area"},
    {"Rucksackbestand:", "Inventory count:"},
    {"Bufffood-Fehler:", "Buff food error:"},
    {"Doppelte CP-ID:", "Duplicate CP ID:"},
    {"Bereits korrekt", "Already correct"},
    {"ClearSlot fehlt", "ClearSlot unavailable"},
    {"Verlies Veteran", "Veteran dungeon"},
    {"Gegenstands-ID:", "Item ID:"},
    {"Soll leer sein", "Should be empty"},
    {"Verlies Normal", "Normal dungeon"},
    {"Aktive Punkte:", "Active points:"},
    {"Rucksack voll", "Inventory full"},
    {"|cFF3333AUS|r", "|cFF3333OFF|r"},
    {"Champion-ID ", "Champion ID "},
    {"Nicht belegt", "Empty"},
    {"Nicht aktiv:", "Inactive:"},
    {"|c33FF33AN|r", "|c33FF33ON|r"},
    {"Offene Welt", "Overland"},
    {"Automatik: ", "Automation: "},
    {" Sekunden.", " seconds remaining."},
    {"API-Fehler", "API error"},
    {"Effekt-ID:", "Effect ID:"},
    {"Gesamt-CP:", "Total CP:"},
    {" erkannt.", " detected."},
    {"Verteilt:", "Spent:"},
    {"Im Kampf", "In combat"},
    {"Passiv:", "Passive:"},
    {" Leer: ", " Empty: "},
    {"Frei:", "Available:"},
    {"Ungültige Bufffood-Gegenstands-ID.", "Invalid buff food item ID."},
    {"Bufffood-Ziel", "Buff food target"},
    {" Kategorien angewendet.", " categories applied."},
    {"Fehlgeschlagen: ", "Failed: "},
    {" | Nicht ausgeführt: ", " | Not executed: "},
    {" - Setup zurückgesetzt.", " - Setup reset."},
    {" - Setup gelöscht.", " - Setup deleted."},
    {"Bufffood abgelaufen!", "Buff food expired!"},

}
-- Display names only: never use these values as storage or detection keys.
local raidDisplayNames = {
    {"Count Ryelaz and Zilyesset", "Graf Ryelaz und Zilyesset", "Count Ryelaz and Zilyesset"},
    {"Lucent Citadel", "Luminit-Zitadelle", "Lucent Citadel"},
    {"Arcane Knot", "Arkaner Knoten", "Arcane Knot"},
    {"Orphic Shattered Shard", "Orphische Splitterscherbe", "Orphic Shattered Shard"},
    {"Ossein Cage", "Gebeinkäfig", "Ossein Cage"},
    {"Red Witch Gedna Relvel", "Rothexe Gedna Relvel", "Red Witch Gedna Relvel"},
    {"Jynorah and Skorkhif", "Jynorah und Skorkhif", "Jynorah and Skorkhif"},
    {"Blood Drinker Thisa", "Bluttrinkerin Thisa", "Blood Drinker Thisa"},
    {"Overfiend Kazpian", "Oberunhold Kazpian", "Overfiend Kazpian"},
}
function RMS.LocalizeRaidName(value)
    if type(value) ~= "string" then return value end
    local prefs = RMS.savedVariables and RMS.savedVariables.hdPreferences
    local english = prefs and prefs.language == "en"
    for _, names in ipairs(raidDisplayNames) do
        if value == names[1] or value == names[2] or value == names[3] then
            return names[english and 3 or 2]
        end
    end
    return value
end

function RMS.TranslateDisplay(value)
    local prefs = RMS.savedVariables and RMS.savedVariables.hdPreferences
    if not prefs or prefs.language ~= "en" or type(value) ~= "string" then return value end
    if rmsEnglishText[value] then return rmsEnglishText[value] end
    for _, pair in ipairs(rmsEnglishFragments) do
        local pattern = pair[1]:gsub("([^%w])", "%%%1")
        value = value:gsub(pattern, function() return pair[2] end)
    end
    return value
end

function RMS.ShowStatus(text, success)

    RMS.lastStatus = {
        text = text,
        success = success,
    }

    if RMS.UI and RMS.UI.ShowStatus then

        RMS.UI.ShowStatus(text, success)

    end

end

-- ========================================
-- LEEREN SPEICHERPLATZ ERSTELLEN
-- ========================================

function RMS.CreateEmptySetup(index)

    local setup = {

        id = index,
        name = "Setup " .. index,
        occupied = false,

        frontBar = {},
        backBar = {},

        frontBarData = {},
        backBarData = {},

        skillsSaved = false,
        equipmentSaved = false,

        equipment = {},
        food = {},
        champion = {},

        additional = {},

        notes = "",

    }

    for slot = 1, RMS.matrix.abilitySlots do

        setup.frontBar[slot] = 0
        setup.backBar[slot] = 0

    end

    return setup

end

-- ========================================
-- BESTEHENDE SPEICHERDATEN ERWEITERN
-- ========================================

function RMS.UpdateSetupStructure(setup)

    local fields = {

        "frontBar",
        "backBar",
        "frontBarData",
        "backBarData",
        "equipment",
        "food",
        "champion",
        "additional",

    }

    for _, field in ipairs(fields) do

        if type(setup[field]) ~= "table" then

            setup[field] = {}

        end

    end

    if setup.skillsSaved == nil then

        setup.skillsSaved = false

        for slot = 1, RMS.matrix.abilitySlots do

            local front =
                tonumber(setup.frontBar[slot]) or 0

            local back =
                tonumber(setup.backBar[slot]) or 0

            if front > 0 or back > 0 then

                setup.skillsSaved = true

                break

            end

        end

    end

    if setup.equipmentSaved == nil then

        setup.equipmentSaved =
            next(setup.equipment) ~= nil

    end

end

-- ========================================
-- RAID-SPEICHERPLAETZE VORBEREITEN
-- ========================================

function RMS.InitializeRaidSetups()

    if type(RMS.savedVariables.raidSetups)
        ~= "table" then

        RMS.savedVariables.raidSetups = {}

    end

    for _, raidName in ipairs(RMS.raids) do

        if type(RMS.savedVariables.raidSetups[raidName])
            ~= "table" then

            RMS.savedVariables.raidSetups[raidName] = {}

        end

        local setups =
            RMS.savedVariables.raidSetups[raidName]

        for setupIndex = 1, RMS.matrix.maxSetups do

            if type(setups[setupIndex]) ~= "table" then

                setups[setupIndex] =
                    RMS.CreateEmptySetup(setupIndex)

            end

            RMS.UpdateSetupStructure(
                setups[setupIndex]
            )

        end

    end

end

-- ========================================
-- AKTUELLEN RAID ERMITTELN
-- ========================================

function RMS.GetSelectedRaid()

    local index = RMS.savedVariables.selectedRaid

    if type(index) ~= "number"
        or not RMS.raids[index] then

        index = 1

        RMS.savedVariables.selectedRaid = index

    end

    return RMS.raids[index]

end

-- ========================================
-- SETUPS DES AKTUELLEN RAIDS ABRUFEN
-- ========================================

function RMS.GetCurrentRaidSetups()

    return RMS.savedVariables.raidSetups[
        RMS.GetSelectedRaid()
    ]

end

-- ========================================
-- EINZELNEN SPEICHERPLATZ ABRUFEN
-- ========================================

function RMS.GetSetup(index)

    local setups = RMS.GetCurrentRaidSetups()

    if not setups then
        return nil
    end

    return setups[index]

end

-- ========================================
-- SETUP UMBENENNEN
-- ========================================

function RMS.RenameSetup(index, newName)

    local setup = RMS.GetSetup(index)

    if not setup then
        return false
    end

    if type(newName) ~= "string" then
        return false
    end

    newName = newName:match("^%s*(.-)%s*$")

    if newName == "" then
        return false
    end

    setup.name = newName

    return true

end

-- ========================================
-- SPEICHERPLATZ ZURUECKSETZEN
-- ========================================

function RMS.ResetSetup(index)

    local setups = RMS.GetCurrentRaidSetups()

    if not setups or not setups[index] then
        return false
    end

    setups[index] = RMS.CreateEmptySetup(index)

    if RMS.UI and RMS.UI.RefreshMatrix then

        RMS.UI.RefreshMatrix()

    end

    return true

end

-- ========================================
-- API-FUNKTION SICHER ABFRAGEN
-- ========================================

function RMS.SafeCall(callback, ...)

    if type(callback) ~= "function" then
        return nil
    end

    local success, result = pcall(
        callback,
        ...
    )

    if success then
        return result
    end

    return nil

end

-- ========================================
-- NORMALES FAEHIGKEITSSYMBOL
-- ========================================

function RMS.GetAbilityTexture(abilityId)

    if type(abilityId) ~= "number"
        or abilityId <= 0 then

        return nil

    end

    local texture = RMS.SafeCall(
        GetAbilityIcon,
        abilityId
    )

    if type(texture) ~= "string"
        or texture == "" then

        return nil

    end

    return texture

end

-- ========================================
-- NORMALER FAEHIGKEITSNAME
-- ========================================

function RMS.GetAbilityDisplayName(abilityId)

    if type(abilityId) ~= "number"
        or abilityId <= 0 then

        return "Leer"

    end

    local name = RMS.SafeCall(
        GetAbilityName,
        abilityId
    )

    if type(name) ~= "string"
        or name == "" then

        return "Unbekannte Fähigkeit"

    end

    return name

end

-- ========================================
-- EINZELNEN WAFFENLEISTEN-SLOT ERFASSEN
-- ========================================

function RMS.CaptureAbilitySlot(
    slotIndex,
    hotbarCategory
)

    local abilityId = GetSlotBoundId(
        slotIndex,
        hotbarCategory
    )

    abilityId = tonumber(abilityId) or 0

    local actionType = RMS.SafeCall(
        GetSlotType,
        slotIndex,
        hotbarCategory
    )

    local data = {

        id = abilityId,
        actionType = actionType or 0,

        name = "",
        texture = "",

        crafted = false,

    }

    if abilityId <= 0 then
        return data
    end

    local slotTexture = RMS.SafeCall(
        GetSlotTexture,
        slotIndex,
        hotbarCategory
    )

    if type(slotTexture) == "string"
        and slotTexture ~= "" then

        data.texture = slotTexture

    end

    local slotName = RMS.SafeCall(
        GetSlotName,
        slotIndex,
        hotbarCategory
    )

    if type(slotName) == "string"
        and slotName ~= "" then

        data.name = slotName

    end

    if ACTION_TYPE_CRAFTED_ABILITY ~= nil
        and actionType == ACTION_TYPE_CRAFTED_ABILITY then

        data.crafted = true

    end

    if not data.crafted then

        if data.texture == "" then

            data.texture =
                RMS.GetAbilityTexture(abilityId)
                or ""

        end

        if data.name == "" then

            data.name =
                RMS.GetAbilityDisplayName(abilityId)

        end

    end

    if data.name == "" then

        if data.crafted then

            data.name = "Schriftlehre-Fähigkeit"

        else

            data.name = "Unbekannte Fähigkeit"

        end

    end

    return data

end

-- ========================================
-- EINZELNE WAFFENLEISTE ERFASSEN
-- ========================================

function RMS.CaptureAbilityBar(hotbarCategory)

    local abilities = {}
    local abilityData = {}

    for index = 1, RMS.matrix.abilitySlots do

        local slotIndex = index + 2

        local data = RMS.CaptureAbilitySlot(
            slotIndex,
            hotbarCategory
        )

        abilities[index] = data.id
        abilityData[index] = data

    end

    return abilities, abilityData

end

-- ========================================
-- BEIDE WAFFENLEISTEN ERFASSEN
-- ========================================

function RMS.CaptureAbilities()

    local frontBar, frontBarData =
        RMS.CaptureAbilityBar(
            HOTBAR_CATEGORY_PRIMARY
        )

    local backBar, backBarData =
        RMS.CaptureAbilityBar(
            HOTBAR_CATEGORY_BACKUP
        )

    return frontBar,
           backBar,
           frontBarData,
           backBarData

end

-- ========================================
-- FAEHIGKEITEN SPEICHERN
-- ========================================

function RMS.SaveSetupAbilities(index)

    local setup = RMS.GetSetup(index)

    if not setup then

        RMS.ShowStatus(
            "Ungültiger Speicherplatz.",
            false
        )

        return false

    end

    local success,
          frontBar,
          backBar,
          frontBarData,
          backBarData = pcall(
              RMS.CaptureAbilities
          )

    if not success then

        RMS.ShowStatus(
            "Fehler beim Erfassen der Waffenleisten: " ..
            tostring(frontBar),
            false
        )

        return false

    end

    if RMS.ClearTemporarySkills then RMS.ClearTemporarySkills(setup) end
    setup.frontBar = frontBar
    setup.backBar = backBar

    setup.frontBarData = frontBarData
    setup.backBarData = backBarData

    setup.skillsSaved = true
    setup.occupied = true

    if RMS.UI and RMS.UI.RefreshMatrix then

        RMS.UI.RefreshMatrix()

    end

    RMS.ShowStatus(
        setup.name .. " - Waffenleisten gespeichert!",
        true
    )

    return true

end

-- ========================================
-- GESPEICHERTE FAEHIGKEITS-ID
-- ========================================

function RMS.GetSetupAbility(index, row, column)

    local setup = RMS.GetEffectiveSkillSetup(RMS.GetSetup(index))

    if not setup then
        return 0
    end

    if type(column) ~= "number"
        or column < 1
        or column > RMS.matrix.abilitySlots then

        return 0

    end

    if row == 1 then

        return setup.frontBar
            and setup.frontBar[column]
            or 0

    elseif row == 2 then

        return setup.backBar
            and setup.backBar[column]
            or 0

    end

    return 0

end

-- ========================================
-- GESPEICHERTE FAEHIGKEITSDATEN
-- ========================================

function RMS.GetSetupAbilityData(
    index,
    row,
    column
)

    local setup = RMS.GetEffectiveSkillSetup(RMS.GetSetup(index))

    if not setup then
        return nil
    end

    local data = nil

    if row == 1 then

        data = setup.frontBarData
            and setup.frontBarData[column]

    elseif row == 2 then

        data = setup.backBarData
            and setup.backBarData[column]

    end

    if type(data) == "table" then
        return data
    end

    local abilityId = RMS.GetSetupAbility(
        index,
        row,
        column
    )

    return {

        id = abilityId,

        name =
            RMS.GetAbilityDisplayName(abilityId),

        texture =
            RMS.GetAbilityTexture(abilityId)
            or "",

        actionType = 0,

        crafted = false,

    }

end

-- ========================================
-- GESPEICHERTES FAEHIGKEITSSYMBOL
-- ========================================

function RMS.GetSetupAbilityTexture(
    index,
    row,
    column
)

    local data = RMS.GetSetupAbilityData(
        index,
        row,
        column
    )

    if not data or data.id <= 0 then
        return nil
    end

    if type(data.texture) == "string"
        and data.texture ~= "" then

        return data.texture

    end

    return nil

end

-- ========================================
-- GESPEICHERTER FAEHIGKEITSNAME
-- ========================================

function RMS.GetSetupAbilityName(
    index,
    row,
    column
)

    local data = RMS.GetSetupAbilityData(
        index,
        row,
        column
    )

    if not data or data.id <= 0 then
        return "Leer"
    end

    return data.name or "Unbekannte Fähigkeit"

end

-- ========================================
-- AUSRUESTUNG: GEGENSTANDS-ID
-- ========================================

function RMS.GetEquipmentUniqueId(equipSlot)

    local uniqueId = RMS.SafeCall(
        GetItemUniqueId,
        BAG_WORN,
        equipSlot
    )

    if uniqueId == nil then
        return ""
    end

    local convertedId = RMS.SafeCall(
        Id64ToString,
        uniqueId
    )

    if type(convertedId) == "string" then

        return convertedId

    end

    return ""

end

-- ========================================
-- AUSRUESTUNG: SET-INFORMATIONEN
-- ========================================

function RMS.GetEquipmentSetData(itemLink)

    local data = {

        hasSet = false,
        name = "",
        setId = 0,
        bonuses = 0,
        maxEquipped = 0,

    }

    if type(GetItemLinkSetInfo) ~= "function" then

        return data

    end

    local success,
          hasSet,
          setName,
          numBonuses,
          numEquipped,
          maxEquipped,
          setId = pcall(
              GetItemLinkSetInfo,
              itemLink,
              false
          )

    if success then

        data.hasSet = hasSet == true
        data.name = setName or ""
        data.setId = setId or 0
        data.bonuses = numBonuses or 0
        data.maxEquipped = maxEquipped or 0

    end

    return data

end

-- ========================================
-- AUSRUESTUNG: VERZAUBERUNG
-- ========================================

function RMS.GetEquipmentEnchantData(itemLink)

    local data = {

        hasEnchant = false,
        header = "",
        description = "",

    }

    if type(GetItemLinkEnchantInfo) ~= "function" then

        return data

    end

    local success,
          hasEnchant,
          header,
          description = pcall(
              GetItemLinkEnchantInfo,
              itemLink
          )

    if success then

        data.hasEnchant = hasEnchant == true
        data.header = header or ""
        data.description = description or ""

    end

    return data

end

-- ========================================
-- AUSRUESTUNG: EINZELNEN SLOT ERFASSEN
-- ========================================

function RMS.CaptureEquipmentSlot(slotData)

    local equipSlot = slotData.slot

    if equipSlot == nil then

        error(
            "Unbekannter Ausrüstungsplatz: " ..
            slotData.name
        )

    end

    local itemLink = GetItemLink(
        BAG_WORN,
        equipSlot
    )

    if type(itemLink) ~= "string" then

        error(
            "Gegenstandslink konnte nicht gelesen werden."
        )

    end

    local data = {

        key = slotData.key,
        slot = equipSlot,
        slotName = slotData.name,

        empty = true,

        itemLink = "",
        itemId = 0,
        uniqueId = "",

        name = "",
        icon = "",

        quality = 0,
        trait = 0,

        armorType = 0,
        weaponType = 0,

        requiredLevel = 0,
        requiredChampionPoints = 0,

        setData = {},
        enchantData = {},

    }

    if itemLink == "" then

        return data

    end

    data.empty = false

    data.itemLink = itemLink

    data.itemId = RMS.SafeCall(
        GetItemLinkItemId,
        itemLink
    ) or 0

    data.uniqueId =
        RMS.GetEquipmentUniqueId(equipSlot)

    data.name = RMS.SafeCall(
        GetItemLinkName,
        itemLink
    ) or ""

    data.icon = RMS.SafeCall(
        GetItemLinkIcon,
        itemLink
    ) or ""

    data.quality = RMS.SafeCall(
        GetItemLinkQuality,
        itemLink
    ) or 0

    data.trait = RMS.SafeCall(
        GetItemLinkTraitInfo,
        itemLink
    ) or 0

    data.armorType = RMS.SafeCall(
        GetItemLinkArmorType,
        itemLink
    ) or 0

    data.weaponType = RMS.SafeCall(
        GetItemLinkWeaponType,
        itemLink
    ) or 0

    data.requiredLevel = RMS.SafeCall(
        GetItemLinkRequiredLevel,
        itemLink
    ) or 0

    data.requiredChampionPoints = RMS.SafeCall(
        GetItemLinkRequiredChampionPoints,
        itemLink
    ) or 0

    data.setData =
        RMS.GetEquipmentSetData(itemLink)

    data.enchantData =
        RMS.GetEquipmentEnchantData(itemLink)

    return data

end

-- ========================================
-- GESAMTE AUSRUESTUNG ERFASSEN
-- ========================================

function RMS.CaptureEquipment()

    local equipment = {}

    local itemCount = 0

    for _, slotData in ipairs(RMS.equipmentSlots) do

        local data =
            RMS.CaptureEquipmentSlot(slotData)

        equipment[slotData.key] = data

        if not data.empty then

            itemCount = itemCount + 1

        end

    end

    return equipment, itemCount

end

-- ========================================
-- AUSRUESTUNG IM SETUP SPEICHERN
-- ========================================

function RMS.SaveSetupEquipment(index)

    local setup = RMS.GetSetup(index)

    if not setup then

        RMS.ShowStatus(
            "Ungültiger Speicherplatz.",
            false
        )

        return false

    end

    local success,
          equipment,
          itemCount = pcall(
              RMS.CaptureEquipment
          )

    if not success then

        RMS.ShowStatus(
            "Fehler beim Erfassen der Ausrüstung: " ..
            tostring(equipment),
            false
        )

        return false

    end

    setup.equipment = equipment

    setup.equipmentSaved = true

    setup.equipmentItemCount = itemCount

    setup.occupied = true

    setup.equipmentCharacter =
        RMS.SafeCall(
            GetUnitName,
            "player"
        ) or ""

    setup.equipmentSavedAt =
        RMS.SafeCall(
            GetTimeStamp
        ) or 0

    if RMS.UI and RMS.UI.RefreshMatrix then

        RMS.UI.RefreshMatrix()

    end

    RMS.ShowStatus(
        setup.name ..
        " - Ausrüstung gespeichert! (" ..
        tostring(itemCount) ..
        " Gegenstände)",
        true
    )

    return true

end

-- ========================================
-- GESPEICHERTE AUSRUESTUNG ABRUFEN
-- ========================================

function RMS.GetSetupEquipment(index)

    local setup = RMS.GetSetup(index)

    if not setup then
        return nil
    end

    return setup.equipment

end

-- ========================================
-- EINZELNEN GEGENSTAND ABRUFEN
-- ========================================

function RMS.GetSetupEquipmentItem(
    index,
    key
)

    local equipment =
        RMS.GetSetupEquipment(index)

    if not equipment then
        return nil
    end

    return equipment[key]

end

-- ========================================
-- GESPEICHERTE SETS ZUSAMMENFASSEN
-- ========================================

-- Count only real equipment slots, using fresh item-link metadata.
function RMS.SummarizeEquipmentSets(equipment)
    local groups, order = {}, {}
    if type(equipment) ~= "table" then return groups, order end
    local function twoHanded(item)
        if not item or item.empty then return false end
        local w = RMS.SafeCall(GetItemLinkWeaponType, item.itemLink) or item.weaponType
        if not w or w == 0 then return false end
        return w == WEAPONTYPE_TWO_HANDED_SWORD or w == WEAPONTYPE_TWO_HANDED_AXE
            or w == WEAPONTYPE_TWO_HANDED_HAMMER or w == WEAPONTYPE_BOW
            or w == WEAPONTYPE_FIRE_STAFF or w == WEAPONTYPE_FROST_STAFF
            or w == WEAPONTYPE_LIGHTNING_STAFF or w == WEAPONTYPE_HEALING_STAFF
    end
    for _, slot in ipairs(RMS.equipmentSlots) do
        local k, item = slot.key, equipment[slot.key]
        local front = k == "mainHand" or k == "offHand"
        local back = k == "backupMain" or k == "backupOff"
        local blocked = (k == "offHand" and twoHanded(equipment.mainHand))
            or (k == "backupOff" and twoHanded(equipment.backupMain))
        if not blocked and item and not item.empty and type(item.itemLink) == "string" and item.itemLink ~= "" then
            local d = RMS.GetEquipmentSetData(item.itemLink)
            if d.hasSet and type(d.name) == "string" and d.name ~= "" then
                local key = d.setId ~= 0 and d.setId or d.name
                if not groups[key] then
                    groups[key] = {name=d.name, link=item.itemLink, bonuses=d.bonuses,
                        maxEquipped=d.maxEquipped, armorAndJewelry=0, frontWeapons=0, backWeapons=0, front=0, back=0}
                    order[#order+1] = key
                end
                local g = groups[key]
                local count = ((k == "mainHand" or k == "backupMain") and twoHanded(item)) and 2 or 1
                if front then g.frontWeapons = g.frontWeapons + count
                elseif back then g.backWeapons = g.backWeapons + count
                else g.armorAndJewelry = g.armorAndJewelry + 1 end
                g.front = g.armorAndJewelry + g.frontWeapons
                g.back = g.armorAndJewelry + g.backWeapons
            end
        end
    end
    return groups, order
end

function RMS.GetSetupEquipmentSets(index)
    local groups = RMS.SummarizeEquipmentSets(RMS.GetSetupEquipment(index))
    local sets = {}
    for _, g in pairs(groups) do sets[g.name] = g end
    return sets
end

-- ========================================
-- AUSRUESTUNGS-TOOLTIP VORBEREITEN
-- ========================================

function RMS.GetEquipmentTooltipText(index)

    local setup = RMS.GetSetup(index)

    if not setup or not setup.equipmentSaved then

        return "Ausrüstung\n" ..
               "Noch nicht gespeichert"

    end

    local lines = {

        "|cFFD700Gespeicherte Ausrüstung|r",

        tostring(
            setup.equipmentItemCount or 0
        ) .. " Gegenstände",

        "",

    }

    for _, slotData in ipairs(RMS.equipmentSlots) do

        local item =
            setup.equipment[slotData.key]

        if item and not item.empty then

            local name = item.name

            if not name or name == "" then

                name = "Unbekannter Gegenstand"

            end

            table.insert(
                lines,
                slotData.name .. ": " .. name
            )

        else

            table.insert(
                lines,
                slotData.name .. ": Leer"
            )

        end

    end

    return table.concat(lines, "\n")

end

-- ========================================
-- SPEICHERPLATZNUMMER PRUEFEN
-- ========================================

function RMS.GetValidSetupIndex(argument)

    local index = tonumber(argument)

    if not index
        or index ~= math.floor(index)
        or index < 1
        or index > RMS.matrix.maxSetups then

        return nil

    end

    return index

end

-- ========================================
-- MATRIXSCHRANK OEFFNEN UND SCHLIESSEN
-- ========================================

function RMS.ToggleWindow()

    if RMS.UI and RMS.UI.Toggle then

        RMS.UI.Toggle()

    end

end

-- ========================================
-- ADDON INITIALISIEREN
-- ========================================

function RMS.Initialize()

    local account = ZO_SavedVars:NewAccountWide(
        "RobusMatrixschrankSavedVariables",
        1,
        nil,
        RMS.defaults
    )

    -- Keep account preferences and existing character food/automation stores.
    -- Route setup data to a stable character ID, never the display name.
    local id = GetCurrentCharacterId()
    if id == nil or tostring(id) == "" or tostring(id) == "0" then
        return -- fail closed: never load another character's setups
    end
    id = tostring(id)
    local fields = {raidSetups=true, raidPages=true,
        selectedRaid=true, selectedRaidZoneId=true}
    local function Copy(value)
        if type(value) ~= "table" then return value end
        local result = {}
        for k,v in pairs(value) do result[k] = Copy(v) end
        return result
    end
    if account.characterSetupStorage == nil then
        account.characterSetupStorage = {characters={}}
    end
    local storage = account.characterSetupStorage
    if type(storage) ~= "table" or type(storage.characters) ~= "table" then return end
    if storage.legacyOwner == nil then
        -- One-time migration to the first logged-in character. Original
        -- account data remains untouched as a recovery copy.
        local migrated = {}
        for key in pairs(fields) do migrated[key] = Copy(account[key]) end
        storage.characters[id] = migrated
        storage.legacyOwner = id
    end
    if storage.characters[id] == nil then
        storage.characters[id] = {raidSetups={}, selectedRaid=1}
    end
    local character = storage.characters[id]
    if type(character) ~= "table" then return end
    RMS.savedVariables = setmetatable({}, {
        __index=function(_,key)
            if fields[key] then return character[key] end
            return account[key]
        end,
        __newindex=function(_,key,value)
            if fields[key] then character[key]=value
            else account[key]=value end
        end,
    })

    RMS.InitializeRaidSetups()

    RMS.UI.Initialize()

    -- Chat is ready after player activation, not necessarily during addon load.
    EVENT_MANAGER:RegisterForEvent("RMS_StartupMessage", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent("RMS_StartupMessage", EVENT_PLAYER_ACTIVATED)
        zo_callLater(function()
            local message = "|cFFFF00[Robu´s Matrixschrank] Robu´s Matrixschrank von |r" ..
                "|c00FF00" .. RMS.author .. "|r |cFFFFFFv" .. RMS.version .. "|r"
            if CHAT_SYSTEM and type(CHAT_SYSTEM.AddMessage) == "function" then
                CHAT_SYSTEM:AddMessage(message)
            elseif type(d) == "function" then d(message) end
        end, 1000)
    end)

end

-- ========================================
-- ADDON-LADEEREIGNIS
-- ========================================

function RMS.OnAddonLoaded(eventCode, addonName)

    if addonName ~= RMS.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(
        RMS.name,
        EVENT_ADD_ON_LOADED
    )

    RMS.Initialize()

end

EVENT_MANAGER:RegisterForEvent(
    RMS.name,
    EVENT_ADD_ON_LOADED,
    RMS.OnAddonLoaded
)

-- ========================================
-- RMS HAUPT-LUA DATEIENDE
-- ========================================