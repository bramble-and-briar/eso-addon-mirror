local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 22.8.2.3
-- SICHERE SETUP-LOESCHFUNKTION
-- ========================================

RMS.RaidPageSettings = {
    schemaVersion = 1,
    maxPagesPerRaid = 100,
    maxSetupsPerPage = 20,
    maxPageNameLength = 100,
    maxSetupNameLength = 100,
    deleteProtectionVersion = 1,
}

RMS.RaidPageRuntime = {
    ready = false,
    lastError = nil,
}

-- ========================================
-- TABELLEN KOPIEREN
-- ========================================

local function DeepCopy(source)
    if type(source) ~= "table" then
        return source
    end

    local result = {}

    for key, value in pairs(source) do
        result[key] = DeepCopy(value)
    end

    return result
end

-- ========================================
-- TABELLEN VERGLEICHEN
-- ========================================

local function DeepEqual(first, second)
    if type(first) ~= type(second) then
        return false
    end

    if type(first) ~= "table" then
        return first == second
    end

    for key, value in pairs(first) do
        if not DeepEqual(value, second[key]) then
            return false
        end
    end

    for key in pairs(second) do
        if first[key] == nil then
            return false
        end
    end

    return true
end

-- ========================================
-- NAMEN PRUEFEN
-- ========================================

local function CleanName(name, maxLength)
    if type(name) ~= "string" then
        return nil
    end

    name = name:match("^%s*(.-)%s*$")

    if name == ""
        or #name > maxLength
        or name:find("%c")
        or name:find("|", 1, true) then
        return nil
    end

    return name
end

-- ========================================
-- LAUFENDE VORGAENGE
-- ========================================

local function IsBusy()
    return RMS.isApplyingComplete
        or RMS.isApplyingEquipment
        or RMS.isApplyingSkills
        or RMS.isApplyingChampion
        or (
            RMS.FoodConsumeRuntime
            and RMS.FoodConsumeRuntime.busy
        )
end

-- ========================================
-- ALLGEMEIN ERKENNEN
-- ========================================

local function IsGeneralRaid(raid)
    return type(raid) == "table"
        and (
            raid.isGeneral == true
            or raid.zoneId == 0
        )
end

-- ========================================
-- RAID SPEICHER ABRUFEN
-- ========================================

local function GetRaidStorage(raidKey)
    if not RMS.RaidPageRuntime.ready then
        return nil
    end

    if type(raidKey) ~= "string"
        or not RMS.savedVariables then
        return nil
    end

    local storage =
        RMS.savedVariables.raidPages

    if type(storage) ~= "table" then
        return nil
    end

    return storage[raidKey]
end

-- ========================================
-- STANDARDNAMEN
-- ========================================

local function GetDefaultNames(raid)
    if type(raid.defaultSetups) == "table"
        and #raid.defaultSetups > 0 then
        return raid.defaultSetups
    end

    return { "Trash" }
end

-- ========================================
-- STANDARD SETUPS ERSTELLEN
-- ========================================

local function CreateDefaultSetups(raid)
    local setups = {}
    local protectedNames = {}

    local names = GetDefaultNames(raid)
    local isGeneral = IsGeneralRaid(raid)

    for index, name in ipairs(names) do
        local setup =
            RMS.CreateEmptySetup(index)

        setup.name = name
        setups[index] = setup

        if not isGeneral then
            protectedNames[index] = name
        end
    end

    return setups, protectedNames
end

-- ========================================
-- LEERE ALTE RESERVEPLAETZE ERKENNEN
-- ========================================

local function IsUnusedLegacySetup(setup, index)
    if type(setup) ~= "table" then
        return false
    end

    if setup.name ~= "Setup " .. index then
        return false
    end

    if setup.occupied
        or setup.skillsSaved
        or setup.equipmentSaved
        or setup.championSaved
        or setup.foodSaved then
        return false
    end

    local candidate = DeepCopy(setup)

    local emptySetup =
        RMS.CreateEmptySetup(index)

    RMS.UpdateSetupStructure(candidate)
    RMS.UpdateSetupStructure(emptySetup)

    for key, value in pairs(emptySetup) do
        if candidate[key] == nil then
            candidate[key] = DeepCopy(value)
        end
    end

    return DeepEqual(candidate, emptySetup)
end

-- ========================================
-- ALTE SETUPS IMPORTIEREN
-- ========================================

local function ImportLegacySetups(raid)
    local legacy =
        RMS.savedVariables.raidSetups

    if type(legacy) ~= "table" then
        return nil
    end

    local oldSetups =
        legacy[raid.storageKey]

    if type(oldSetups) ~= "table" then
        return nil
    end

    local indices = {}

    for index, setup in pairs(oldSetups) do
        if type(index) == "number"
            and index >= 1
            and index == math.floor(index)
            and type(setup) == "table" then

            indices[#indices + 1] = index
        end
    end

    table.sort(indices)

    local imported = {}

    for _, oldIndex in ipairs(indices) do
        local oldSetup = oldSetups[oldIndex]

        if not IsUnusedLegacySetup(
            oldSetup,
            oldIndex
        ) then
            local setup = DeepCopy(oldSetup)

            RMS.UpdateSetupStructure(setup)

            local newIndex = #imported + 1

            setup.id = newIndex
            imported[newIndex] = setup
        end
    end

    if #imported == 0 then
        return nil
    end

    return imported
end

-- ========================================
-- ERSTE RAID SEITE ERSTELLEN
-- ========================================

local function CreateRaidStorage(raid)
    local defaultSetups, protectedNames =
        CreateDefaultSetups(raid)

    local legacySetups =
        ImportLegacySetups(raid)

    local storage = {
        schemaVersion =
            RMS.RaidPageSettings.schemaVersion,

        zoneId = raid.zoneId,
        raidKey = raid.storageKey,

        selectedPageId = 1,
        nextPageId = 2,

        pages = {
            {
                id = 1,
                name = "Seite 1",

                setups = defaultSetups,

                protectedSetupNames =
                    protectedNames,

                nameProtectionVersion = 1,

                userAddedSetups = {},

                deleteProtectionVersion =
                    RMS.RaidPageSettings
                        .deleteProtectionVersion,
            },
        },
    }

    -- Alte Setups bleiben erhalten.

    if legacySetups then
        local limit =
            RMS.RaidPageSettings.maxSetupsPerPage

        local part = 1

        for first = 1, #legacySetups, limit do
            local pageId = storage.nextPageId
            local pageName = "Bisherige Setups"

            if part > 1 then
                pageName = pageName .. " " .. part
            end

            local pageSetups = {}

            local last = math.min(
                first + limit - 1,
                #legacySetups
            )

            for index = first, last do
                local setup = legacySetups[index]
                local newIndex = #pageSetups + 1

                setup.id = newIndex
                pageSetups[newIndex] = setup
            end

            storage.pages[#storage.pages + 1] = {
                id = pageId,
                name = pageName,

                setups = pageSetups,

                protectedSetupNames = {},
                nameProtectionVersion = 1,

                userAddedSetups = {},

                deleteProtectionVersion =
                    RMS.RaidPageSettings
                        .deleteProtectionVersion,
            }

            storage.nextPageId = pageId + 1
            part = part + 1
        end
    end

    return storage
end

-- ========================================
-- NAMENSSCHUTZ BESTEHENDER SEITEN
-- ========================================

local function InitializeNameProtection(
    raid,
    page
)
    if type(page) ~= "table"
        or type(page.setups) ~= "table" then
        return false
    end

    -- Unter Allgemein sind alle Namen frei.

    if IsGeneralRaid(raid) then
        page.protectedSetupNames = {}
        page.nameProtectionVersion = 1

        return true
    end

    -- Bereits eingerichteten Schutz behalten.

    if page.nameProtectionVersion == 1 then
        if type(page.protectedSetupNames)
            ~= "table" then
            return false
        end

        return true
    end

    local protectedNames = {}
    local defaultNames = GetDefaultNames(raid)

    local isLegacyPage =
        type(page.name) == "string"
        and page.name:match(
            "^Bisherige Setups"
        ) ~= nil

    if not isLegacyPage then
        local standardLayout = true

        for index, name in ipairs(defaultNames) do
            local setup = page.setups[index]

            if not setup
                or setup.name ~= name then
                standardLayout = false
                break
            end
        end

        if standardLayout then
            for index, name in ipairs(defaultNames) do
                protectedNames[index] = name
            end
        else
            -- Vorhandene Namen nicht ueberschreiben.
            -- Eindeutige Standardnamen schuetzen.

            for index, setup in ipairs(page.setups) do
                for _, name in ipairs(defaultNames) do
                    if setup.name == name then
                        protectedNames[index] = name
                        break
                    end
                end
            end
        end
    end

    page.protectedSetupNames = protectedNames
    page.nameProtectionVersion = 1

    return true
end

-- ========================================
-- DAUERHAFTEN LOESCHSCHUTZ INITIALISIEREN
-- ========================================

local function InitializeDeleteProtection(page)
    if type(page) ~= "table"
        or type(page.setups) ~= "table"
        or type(page.protectedSetupNames)
            ~= "table" then
        return false
    end

    local version =
        RMS.RaidPageSettings.deleteProtectionVersion

    -- Bestehende eindeutige Freigaben erhalten.

    if page.deleteProtectionVersion == version then
        if type(page.userAddedSetups)
            ~= "table" then

            -- Fehlende Herkunft niemals erraten.

            page.userAddedSetups = {}
        end

        local verified = {}

        for index, added in pairs(
            page.userAddedSetups
        ) do
            if type(index) == "number"
                and index >= 1
                and index == math.floor(index)
                and type(page.setups[index]) == "table"
                and added == true
                and page.protectedSetupNames[index]
                    == nil then

                verified[index] = true
            end
        end

        page.userAddedSetups = verified

        return true
    end

    -- Unbekannte neuere Version nicht veraendern.

    if page.deleteProtectionVersion ~= nil
        and page.deleteProtectionVersion ~= 0 then
        return false
    end

    -- Alte Setups ohne Herkunft bleiben geschuetzt.
    -- Keine Freigabe anhand von Namen oder Position.

    page.userAddedSetups = {}
    page.deleteProtectionVersion = version

    return true
end

-- ========================================
-- SEITENSPEICHER INITIALISIEREN
-- ========================================

-- Cloudrest has no standard trash encounter. Migrate only the verified
-- old default layout; preserve populated or renamed trash as a custom slot.
local function MigrateCloudrestPage(page, raidKey, targets, characterKey)
    local names = page.protectedSetupNames
    local setups = page.setups
    if names[1] ~= "Trash" or names[2] ~= "Z'Maja"
        or names[3] ~= "Schatten von Galenwe"
        or names[4] ~= "Schatten von Siroria"
        or names[5] ~= "Schatten von Relequen" then return end
    local count = #setups
    if count < 5 then return end
    for i = 1, count do if type(setups[i]) ~= "table" then return end end
    for i in pairs(setups) do
        if type(i) ~= "number" or i < 1 or i > count or i ~= math.floor(i) then return end
    end
    local candidate = DeepCopy(setups[1])
    local empty = RMS.CreateEmptySetup(1)
    empty.name = "Trash"
    RMS.UpdateSetupStructure(candidate)
    RMS.UpdateSetupStructure(empty)
    for k,v in pairs(empty) do if candidate[k] == nil then candidate[k] = DeepCopy(v) end end
    -- Explicit false save flags are equivalent to absent flags.
    for _,k in ipairs({"foodSaved", "championSaved"}) do
        if candidate[k] == false then candidate[k] = nil end
    end
    local keep = not DeepEqual(candidate, empty)
    local target = targets and targets[characterKey]
    if type(target) == "table" and target.raidName == raidKey and target.pageId == page.id then
        local i = target.setupIndex
        if type(i) ~= "number" or i < 1 or i > count or i ~= math.floor(i) then return end
        if i == 1 then
            if keep then target.setupIndex = count else targets[characterKey] = nil end
        else target.setupIndex = i - 1 end
    end
    local first = table.remove(setups, 1)
    local newNames, newAdded = {}, {}
    for i = 2, count do
        newNames[i-1] = names[i]
        if page.userAddedSetups[i] == true then newAdded[i-1] = true end
    end
    if keep then setups[count] = first; newAdded[count] = true end
    for i,setup in ipairs(setups) do setup.id = i end
    page.protectedSetupNames = newNames
    page.userAddedSetups = newAdded
end

function RMS.InitializeRaidPages()
    RMS.RaidPageRuntime.ready = false
    RMS.RaidPageRuntime.lastError = nil

    if type(RMS.savedVariables) ~= "table" then
        RMS.RaidPageRuntime.lastError =
            "Speicherdaten fehlen."

        return false
    end

    if not RMS.RaidDatabase
        or not RMS.RaidDatabase.ready then

        RMS.RaidPageRuntime.lastError =
            "Raid-Datenbank nicht bereit."

        return false
    end

    local existing =
        RMS.savedVariables.raidPages

    if existing ~= nil
        and type(existing) ~= "table" then

        RMS.RaidPageRuntime.lastError =
            "Ungueltiger Seitenspeicher."

        return false
    end

    local storage = DeepCopy(existing or {})
    local characterKey = tostring(GetCurrentCharacterId())
    local originalTargets = RMS.savedVariables.characterFoodTargets
    local targets = type(originalTargets) == "table" and DeepCopy(originalTargets) or nil
    local raids = RMS.GetRaidDatabase()

    if type(raids) ~= "table"
        or #raids == 0 then

        RMS.RaidPageRuntime.lastError =
            "Keine Raid-Daten vorhanden."

        return false
    end

    for _, raid in ipairs(raids) do
        local raidKey = raid.storageKey

        if type(raidKey) ~= "string"
            or raidKey == "" then

            RMS.RaidPageRuntime.lastError =
                "Ungueltiger Raid-Schluessel."

            return false
        end

        if storage[raidKey] == nil then
            storage[raidKey] =
                CreateRaidStorage(raid)
        end

        local entry = storage[raidKey]

        if type(entry) ~= "table"
            or type(entry.pages) ~= "table"
            or #entry.pages == 0
            or entry.schemaVersion ~=
                RMS.RaidPageSettings.schemaVersion
            or entry.zoneId ~= raid.zoneId then

            RMS.RaidPageRuntime.lastError =
                "Ungueltige Seitendaten: "
                .. raidKey

            return false
        end

        for _, page in ipairs(entry.pages) do
            if not InitializeNameProtection(
                raid,
                page
            ) then
                RMS.RaidPageRuntime.lastError =
                    "Namensschutz konnte nicht "
                    .. "initialisiert werden: "
                    .. raidKey

                return false
            end

            if not InitializeDeleteProtection(
                page
            ) then
                RMS.RaidPageRuntime.lastError =
                    "Loeschschutz konnte nicht "
                    .. "initialisiert werden: "
                    .. raidKey

                return false
            end
            if raid.zoneId == 1051 and characterKey ~= "nil" and characterKey ~= "0" then
                MigrateCloudrestPage(page, raidKey, targets, characterKey)
            end
        end
    end

    -- Erst nach erfolgreicher Pruefung
    -- den Speicher uebernehmen.

    RMS.savedVariables.raidPages = storage
    if targets then RMS.savedVariables.characterFoodTargets = targets end
    RMS.RaidPageRuntime.ready = true

    return true
end

-- ========================================
-- ALLE SEITEN ABRUFEN
-- ========================================

function RMS.GetRaidPages(raidKey)
    local storage = GetRaidStorage(raidKey)

    if not storage then
        return {}
    end

    return storage.pages
end

-- ========================================
-- EINZELNE SEITE ABRUFEN
-- ========================================

function RMS.GetRaidPage(raidKey, pageId)
    local storage = GetRaidStorage(raidKey)

    if not storage then
        return nil
    end

    for _, page in ipairs(storage.pages) do
        if page.id == pageId then
            return page
        end
    end

    return nil
end

-- ========================================
-- AUSGEWAEHLTE SEITE
-- ========================================

function RMS.GetSelectedRaidPage(raidKey)
    local storage = GetRaidStorage(raidKey)

    if not storage then
        return nil
    end

    local page = RMS.GetRaidPage(
        raidKey,
        storage.selectedPageId
    )

    if page then
        return page
    end

    return storage.pages[1]
end

-- ========================================
-- DOPPELTE SEITENNAMEN PRUEFEN
-- ========================================

local function PageNameExists(raidKey, name)
    for _, page in ipairs(
        RMS.GetRaidPages(raidKey)
    ) do
        if string.lower(page.name)
            == string.lower(name) then
            return true
        end
    end

    return false
end

-- ========================================
-- SEITE AUSWAEHLEN
-- ========================================

function RMS.SelectRaidPage(raidKey, pageId)
    if IsBusy() then
        return false, "Vorgang laeuft."
    end

    local storage = GetRaidStorage(raidKey)
    local page = RMS.GetRaidPage(raidKey, pageId)

    if not storage or not page then
        return false, "Seite fehlt."
    end

    storage.selectedPageId = page.id

    return true
end

-- ========================================
-- NEUE SEITE ERSTELLEN
-- ========================================

function RMS.CreateRaidPage(raidKey)
    if IsBusy() then
        return false, "Vorgang laeuft."
    end

    local storage = GetRaidStorage(raidKey)
    local raid = RMS.GetRaidByName(raidKey)

    if not storage or not raid then
        return false, "Raid fehlt."
    end

    if #storage.pages >=
        RMS.RaidPageSettings.maxPagesPerRaid then
        return false, "Seitenlimit erreicht."
    end

    local pageId = storage.nextPageId

    if type(pageId) ~= "number"
        or pageId < 1
        or pageId ~= math.floor(pageId)
        or RMS.GetRaidPage(raidKey, pageId) then
        return false, "Ungueltige Seiten-ID."
    end

    -- Seitennamen automatisch vergeben.

    local number = pageId
    local pageName = "Seite " .. number

    while PageNameExists(raidKey, pageName) do
        number = number + 1
        pageName = "Seite " .. number
    end

    local setups, protectedNames =
        CreateDefaultSetups(raid)

    local page = {
        id = pageId,
        name = pageName,

        setups = setups,

        protectedSetupNames = protectedNames,
        nameProtectionVersion = 1,

        userAddedSetups = {},

        deleteProtectionVersion =
            RMS.RaidPageSettings
                .deleteProtectionVersion,
    }

    storage.pages[#storage.pages + 1] = page

    storage.nextPageId = pageId + 1
    storage.selectedPageId = pageId

    return true, page
end

-- ========================================
-- ZUSAETZLICHE SETUP LEISTE ERSTELLEN
-- ========================================

function RMS.AddRaidPageSetup(
    raidKey,
    pageId,
    name
)
    if IsBusy() then
        return false, "Vorgang laeuft."
    end

    local page = RMS.GetRaidPage(
        raidKey,
        pageId
    )

    if not page then
        return false, "Seite fehlt."
    end

    if #page.setups >=
        RMS.RaidPageSettings.maxSetupsPerPage then
        return false, "Setup-Limit erreicht."
    end

    if type(page.protectedSetupNames)
        ~= "table" then
        return false, "Namensschutz fehlt."
    end

    if type(page.userAddedSetups) ~= "table"
        or page.deleteProtectionVersion ~=
            RMS.RaidPageSettings
                .deleteProtectionVersion then

        return false, "Loeschschutz fehlt."
    end

    local index = #page.setups + 1

    local setupName = CleanName(
        name or ("Setup " .. index),
        RMS.RaidPageSettings.maxSetupNameLength
    )

    if not setupName then
        return false, "Ungueltiger Setup-Name."
    end

    local setup = RMS.CreateEmptySetup(index)

    setup.name = setupName

    page.setups[index] = setup

    -- Selbst erstellte Leisten bleiben umbenennbar.

    page.protectedSetupNames[index] = nil

    -- Herkunft dauerhaft speichern.

    page.userAddedSetups[index] = true

    return true, setup
end

-- ========================================
-- NAMENSSCHUTZ ABFRAGEN
-- ========================================

function RMS.IsRaidPageSetupNameProtected(
    raidKey,
    pageId,
    setupIndex
)
    local page = RMS.GetRaidPage(
        raidKey,
        pageId
    )

    if not page
        or not page.setups[setupIndex] then
        return true
    end

    local raid = RMS.GetRaidByName(raidKey)

    if not raid then
        return true
    end

    if IsGeneralRaid(raid) then
        return false
    end

    if type(page.protectedSetupNames)
        ~= "table" then
        return true
    end

    return page.protectedSetupNames[
        setupIndex
    ] ~= nil
end

-- ========================================
-- UMBENENNUNG ERLAUBT?
-- ========================================

function RMS.CanRenameRaidPageSetup(
    raidKey,
    pageId,
    setupIndex
)
    if not RMS.RaidPageRuntime.ready then
        return false
    end

    return not RMS.IsRaidPageSetupNameProtected(
        raidKey,
        pageId,
        setupIndex
    )
end

-- ========================================
-- LOESCHSCHUTZ ABFRAGEN
-- ========================================

function RMS.IsRaidPageSetupDeleteProtected(
    raidKey,
    pageId,
    setupIndex
)
    if not RMS.RaidPageRuntime.ready then
        return true
    end

    if type(raidKey) ~= "string"
        or type(pageId) ~= "number"
        or type(setupIndex) ~= "number"
        or setupIndex < 1
        or setupIndex ~= math.floor(setupIndex) then
        return true
    end

    local page = RMS.GetRaidPage(
        raidKey,
        pageId
    )

    if not page
        or type(page.setups) ~= "table"
        or type(page.setups[setupIndex])
            ~= "table" then
        return true
    end

    if not RMS.GetRaidByName(raidKey) then
        return true
    end

    if page.deleteProtectionVersion ~=
        RMS.RaidPageSettings
            .deleteProtectionVersion then
        return true
    end

    if type(page.userAddedSetups) ~= "table"
        or type(page.protectedSetupNames)
            ~= "table" then
        return true
    end

    -- Geschuetzte Raid-Namen niemals freigeben.

    if page.protectedSetupNames[setupIndex]
        ~= nil then
        return true
    end

    -- Nur eindeutig selbst hinzugefuegte Setups
    -- erhalten eine Loeschfreigabe.
    -- Gilt auch unter Allgemein.

    return page.userAddedSetups[
        setupIndex
    ] ~= true
end

-- ========================================
-- LOESCHUNG ERLAUBT?
-- ========================================

function RMS.CanDeleteRaidPageSetup(
    raidKey,
    pageId,
    setupIndex
)
    return not RMS.IsRaidPageSetupDeleteProtected(
        raidKey,
        pageId,
        setupIndex
    )
end

-- ========================================
-- SICHERE SETUP-LOESCHFUNKTION
-- SCHRITT 22.8.2.3
-- ========================================

function RMS.DeleteRaidPageSetup(
    raidKey,
    pageId,
    setupIndex
)
    if not RMS.RaidPageRuntime.ready then
        return false,
            "Seitenverwaltung nicht bereit."
    end

    if IsBusy() then
        return false,
            "Ein Vorgang laeuft bereits."
    end

    if IsUnitInCombat("player")
        or IsUnitDead("player") then
        return false,
            "Setup-Loeschung derzeit nicht moeglich."
    end

    -- Loeschschutz immer erneut pruefen.

    if not RMS.CanDeleteRaidPageSetup(
        raidKey,
        pageId,
        setupIndex
    ) then
        return false,
            "Dieses Setup ist geschuetzt."
    end

    local page = RMS.GetRaidPage(
        raidKey,
        pageId
    )

    if not page
        or type(page.setups) ~= "table"
        or type(page.userAddedSetups) ~= "table"
        or type(page.protectedSetupNames)
            ~= "table" then
        return false,
            "Ungueltige Seitendaten."
    end

    local setups = page.setups
    local count = #setups

    if setupIndex > count then
        return false,
            "Ungueltiger Setup-Index."
    end

    if count <= 1 then
        return false,
            "Mindestens ein Setup muss erhalten bleiben."
    end

    -- Vollstaendige Setup-Struktur vorab pruefen.

    for index = 1, count do
        if type(setups[index]) ~= "table" then
            return false,
                "Setup-Struktur ist unvollstaendig."
        end
    end

    for index in pairs(setups) do
        if type(index) ~= "number"
            or index < 1
            or index > count
            or index ~= math.floor(index) then
            return false,
                "Ungueltige Setup-Struktur."
        end
    end

    if type(
        RMS.ReindexFoodTargetsAfterSetupDeletion
    ) ~= "function" then
        return false,
            "Bufffood-Sicherheitsfunktion fehlt."
    end

    local deletedSetup = setups[setupIndex]
    local deletedName = deletedSetup.name

    -- Neue Schutzzuordnungen vorbereiten.
    -- Keine bestehenden Inhalte veraendern.

    local newProtectedNames = {}
    local newUserAddedSetups = {}

    for oldIndex = 1, count do
        if oldIndex ~= setupIndex then
            local newIndex = oldIndex

            if oldIndex > setupIndex then
                newIndex = oldIndex - 1
            end

            if page.protectedSetupNames[oldIndex]
                ~= nil then

                newProtectedNames[newIndex] =
                    page.protectedSetupNames[oldIndex]
            end

            if page.userAddedSetups[oldIndex]
                == true then

                newUserAddedSetups[newIndex] = true
            end
        end
    end

    -- Bufffood-Ziele aller Charaktere korrigieren.
    -- Andere Raids und Seiten bleiben unveraendert.
    -- Bei fehlender Freigabe nichts loeschen.

    local foodSuccess, foodReason =
        RMS.ReindexFoodTargetsAfterSetupDeletion(
            raidKey,
            pageId,
            setupIndex
        )

    if foodSuccess ~= true then
        return false,
            foodReason
            or "Bufffood-Neuzuordnung fehlgeschlagen."
    end

    -- Unmittelbar nach erfolgreicher
    -- Bufffood-Neuzuordnung entfernen.
    -- Kein zeitversetzter Aufruf.

    table.remove(setups, setupIndex)

    -- Nachfolgende Setup-IDs korrigieren.
    -- Namen und gespeicherte Kategorien behalten.

    for index = setupIndex, #setups do
        setups[index].id = index
    end

    -- Namensschutz und Loeschschutz
    -- auf die neuen Indizes uebertragen.

    page.protectedSetupNames =
        newProtectedNames

    page.userAddedSetups =
        newUserAddedSetups

    -- UI-Aktualisierung erfolgt spaeter
    -- durch den aufrufenden Loeschdialog.

    return true, deletedName
end

-- ========================================
-- EINZELNE SETUP LEISTE UMBENENNEN
-- ========================================

function RMS.RenameRaidPageSetup(
    raidKey,
    pageId,
    setupIndex,
    name
)
    if IsBusy() then
        return false,
            "Ein Vorgang laeuft bereits."
    end

    local page = RMS.GetRaidPage(
        raidKey,
        pageId
    )

    if not page then
        return false, "Seite nicht gefunden."
    end

    local setup = page.setups[setupIndex]

    if not setup then
        return false, "Setup nicht gefunden."
    end

    if not RMS.CanRenameRaidPageSetup(
        raidKey,
        pageId,
        setupIndex
    ) then
        return false,
            "Dieser Raid-Name ist geschuetzt."
    end

    local newName = CleanName(
        name,
        RMS.RaidPageSettings.maxSetupNameLength
    )

    if not newName then
        return false, "Ungueltiger Setup-Name."
    end

    setup.name = newName

    -- Gespeicherte Kategorien bleiben
    -- vollstaendig unveraendert.
    -- Loeschschutz bleibt ebenfalls erhalten.

    return true, newName
end

-- ========================================
-- ALTE UMBENENNUNGSFUNKTION ABSICHERN
-- ========================================

function RMS.RenameSetup(index, name)
    if not RMS.RaidPageRuntime.ready then
        return false,
            "Seitenverwaltung nicht bereit."
    end

    local raidKey = RMS.GetSelectedRaid()

    local page = RMS.GetSelectedRaidPage(
        raidKey
    )

    if not page then
        return false, "Seite fehlt."
    end

    local success, result =
        RMS.RenameRaidPageSetup(
            raidKey,
            page.id,
            index,
            name
        )

    if success
        and RMS.UI
        and RMS.UI.RefreshMatrix then

        RMS.UI.RefreshMatrix()
    end

    return success, result
end

-- ========================================
-- SETUPS DER AUSGEWAEHLTEN SEITE
-- ========================================

function RMS.GetRaidPageSetups(raidKey)
    local page = RMS.GetSelectedRaidPage(
        raidKey
    )

    if not page then
        return nil
    end

    return page.setups
end

-- ========================================
-- SEITENVERWALTUNG STATUS
-- ========================================

function RMS.GetRaidPageStatus()
    return {
        ready =
            RMS.RaidPageRuntime.ready,

        lastError =
            RMS.RaidPageRuntime.lastError,
    }
end

-- ========================================
-- DATEIENDE
-- ========================================
-- SCHRITT 22.8.10a5: ZUSATZSEITEN LOESCHEN
function RMS.CanDeleteRaidPage(raidKey, pageId)
    local storage = GetRaidStorage(raidKey)
    if not storage or not RMS.GetRaidByName(raidKey) then return false end
    if type(pageId) ~= "number" or pageId <= 1 then return false end
    for i = 2, #storage.pages do
        local page = storage.pages[i]
        if page.id == pageId then
            -- Importierte Altseiten bleiben geschuetzt.
            return type(page.name) == "string" and page.name:match("^Seite %d+$") ~= nil
        end
    end
    return false
end

function RMS.DeleteRaidPage(raidKey, pageId, expectedPage)
    if IsBusy() or RMS.isSavingCompleteSetup or IsUnitInCombat("player") or IsUnitDead("player") then
        return false, "Loeschung derzeit nicht moeglich."
    end
    if not RMS.CanDeleteRaidPage(raidKey, pageId) then return false, "Seite geschuetzt." end
    local storage = GetRaidStorage(raidKey)
    local page = RMS.GetRaidPage(raidKey, pageId)
    if page ~= expectedPage or storage.selectedPageId ~= pageId then return false, "Seitenauswahl geaendert." end
    local index
    for i = 2, #storage.pages do if storage.pages[i] == page then index = i break end end
    if not index or type(page.setups) ~= "table" or type(RMS.ClearFoodTargetsForSetup) ~= "function" then
        return false, "Seitendaten oder Bufffood-Schutz fehlen."
    end
    for i = 1, #page.setups do
        if type(page.setups[i]) ~= "table" then return false, "Ungueltige Setup-Daten." end
    end
    for i = 1, #page.setups do
        local ok, result = pcall(RMS.ClearFoodTargetsForSetup, raidKey, pageId, i)
        if not ok or result ~= true then return false, "Bufffood-Bereinigung fehlgeschlagen." end
    end
    storage.selectedPageId = storage.pages[index-1].id
    table.remove(storage.pages, index)
    -- nextPageId bleibt unveraendert; IDs werden nicht wiederverwendet.
    return true, page.name
end
