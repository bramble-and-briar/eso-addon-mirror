local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.5
-- AUSRUESTUNGSWECHSEL
-- ========================================

RMS.ApplyEquipmentSettings = {
    actionDelay = 350,
    verificationDelay = 1000,
    maxAttempts = 3,
    debugMode = false,
}

RMS.isApplyingEquipment = false

-- ========================================
-- CHAT UND STATUS
-- ========================================

local function ShowChat(message, success)

    if success
        and RMS.isApplyingComplete
        and not RMS.ApplyEquipmentSettings.debugMode then

        return

    end

    local color = success
        and "|c33FF33"
        or "|cFF5555"

    if type(d) == "function" then

        d(
            "|cFFD700[Robus´Matrixschrank]|r " ..
            color ..
            RMS.TranslateDisplay(tostring(message)) ..
            "|r"
        )

    end

end

local function ShowResult(message, success)

    RMS.ShowStatus(message, success)

    ShowChat(message, success)

end

-- ========================================
-- GEGENSTANDSNAMEN BEREINIGEN
-- ========================================

local function CleanName(name)

    name = tostring(name or "Unbekannt")

    return name:gsub("%^%a+", "")

end

-- ========================================
-- FEHLERMELDUNGEN BEREINIGEN
-- ========================================

local function CleanError(message)

    message = tostring(
        message or "Unbekannter Fehler"
    )

    message = message:match("^[^\r\n]+")
        or message

    if #message > 160 then

        message = message:sub(1, 157) .. "..."

    end

    return message

end

-- ========================================
-- KAMPFSTATUS
-- ========================================

local function IsInCombat()

    return IsUnitInCombat("player")

end

-- ========================================
-- EINDEUTIGE GEGENSTANDS-ID
-- ========================================

local function GetUniqueId(bagId, slotIndex)

    local itemLink = GetItemLink(
        bagId,
        slotIndex
    )

    if not itemLink or itemLink == "" then

        return ""

    end

    local uniqueId = GetItemUniqueId(
        bagId,
        slotIndex
    )

    if not uniqueId then

        return ""

    end

    return Id64ToString(uniqueId)

end

-- ========================================
-- FREIEN RUCKSACKPLATZ SUCHEN
-- ========================================

local function FindFreeBackpackSlot()

    local bagSize = GetBagSize(
        BAG_BACKPACK
    )

    for slotIndex = 0, bagSize - 1 do

        if GetItemLink(
            BAG_BACKPACK,
            slotIndex
        ) == "" then

            return slotIndex

        end

    end

    return nil

end

-- ========================================
-- GEGENSTAND IM RUCKSACK SUCHEN
-- ========================================

local function FindItemInBackpack(uniqueId)

    if type(uniqueId) ~= "string"
        or uniqueId == ""
        or uniqueId == "0" then

        return nil

    end

    local bagSize = GetBagSize(
        BAG_BACKPACK
    )

    for slotIndex = 0, bagSize - 1 do

        if GetUniqueId(
            BAG_BACKPACK,
            slotIndex
        ) == uniqueId then

            return slotIndex

        end

    end

    return nil

end

-- ========================================
-- ANGELEGTEN GEGENSTAND SUCHEN
-- ========================================

local function FindWornItem(uniqueId)

    for _, slotData in ipairs(
        RMS.equipmentSlots
    ) do

        if GetUniqueId(
            BAG_WORN,
            slotData.slot
        ) == uniqueId then

            return slotData.slot

        end

    end

    return nil

end

-- ========================================
-- AUSRUESTUNGSPLATZ VERGLEICHEN
-- ========================================

local function SlotMatches(entry)

    if entry.empty then

        return GetItemLink(
            BAG_WORN,
            entry.slot
        ) == ""

    end

    local currentId = GetUniqueId(
        BAG_WORN,
        entry.slot
    )

    return currentId ~= ""
        and currentId == entry.uniqueId

end

-- ========================================
-- GESPEICHERTE AUSRUESTUNG VORBEREITEN
-- ========================================

local function BuildEquipmentList(setup)

    local entries = {}
    local usedIds = {}

    if type(setup.equipment) ~= "table" then

        return nil,
            "Ausrüstungsdaten fehlen."

    end

    for _, slotData in ipairs(
        RMS.equipmentSlots
    ) do

        local item = setup.equipment[
            slotData.key
        ]

        if type(item) ~= "table"
            or type(item.empty) ~= "boolean" then

            return nil,

                slotData.name ..
                " - Speicherdaten ungültig."

        end

        local entry = {

            key = slotData.key,
            slot = slotData.slot,
            slotName = slotData.name,

            empty = item.empty,

            uniqueId = item.uniqueId or "",

            name = CleanName(item.name),

        }

        if not entry.empty then

            if type(entry.uniqueId) ~= "string"
                or entry.uniqueId == ""
                or entry.uniqueId == "0" then

                return nil,

                    entry.slotName ..
                    " - Gegenstands-ID fehlt."

            end

            if usedIds[entry.uniqueId] then

                return nil,

                    entry.slotName ..
                    " - Doppelte Gegenstands-ID."

            end

            usedIds[entry.uniqueId] = true

        end

        table.insert(entries, entry)

    end

    return entries

end

-- ========================================
-- GEGENSTAND SICHER ABLEGEN
-- ========================================

local function UnequipSlot(equipSlot)

    if IsInCombat() then

        return false, "Im Kampf"

    end

    if GetItemLink(
        BAG_WORN,
        equipSlot
    ) == "" then

        return true

    end

    if FindFreeBackpackSlot() == nil then

        return false, "Rucksack voll"

    end

    if type(UnequipItem) ~= "function" then

        return false,
            "UnequipItem-API fehlt"

    end

    local success, result = pcall(

        UnequipItem,

        equipSlot

    )

    if not success then

        return false,
            CleanError(result)

    end

    if result == false then

        return false,
            "ESO hat Ablegen abgelehnt"

    end

    return true

end

-- ========================================
-- GEGENSTAND ANLEGEN
-- ========================================

local function ApplyEquipmentItem(entry)

    if IsInCombat() then

        return false, "Im Kampf"

    end

    if SlotMatches(entry) then

        return true, "Bereits korrekt"

    end

    if entry.empty then

        return UnequipSlot(entry.slot)

    end

    local backpackSlot = FindItemInBackpack(
        entry.uniqueId
    )

    if backpackSlot == nil then

        local wornSlot = FindWornItem(
            entry.uniqueId
        )

        if wornSlot ~= nil
            and wornSlot ~= entry.slot then

            local success, reason =
                UnequipSlot(wornSlot)

            if not success then

                return false, reason

            end

            return true,
                "Gegenstand wird verschoben"

        end

        return false,
            "Gegenstand nicht gefunden"

    end

    if type(EquipItem) ~= "function" then

        return false,
            "EquipItem-API fehlt"

    end

    local success, result = pcall(

        EquipItem,

        BAG_BACKPACK,
        backpackSlot,
        entry.slot

    )

    if not success then

        return false,
            CleanError(result)

    end

    if result == false then

        return false,
            "ESO hat Anlegen abgelehnt"

    end

    return true

end

-- ========================================
-- ABSCHLUSSKONTROLLE
-- ========================================

local function VerifyEquipment(
    setupName,
    entries
)

    local correct = 0
    local failed = {}

    local itemCount = 0
    local correctItems = 0

    local emptyCount = 0
    local correctEmpty = 0

    for _, entry in ipairs(entries) do

        if entry.empty then

            emptyCount = emptyCount + 1

        else

            itemCount = itemCount + 1

        end

        local success, matches = pcall(

            SlotMatches,
            entry

        )

        if success and matches then

            correct = correct + 1

            if entry.empty then

                correctEmpty =
                    correctEmpty + 1

            else

                correctItems =
                    correctItems + 1

            end

        else

            local message =

                entry.slotName ..
                ": " ..
                (entry.empty
                    and "Soll leer sein"
                    or entry.name)

            if entry.errorMessage then

                message = message ..
                    " - " ..
                    CleanError(
                        entry.errorMessage
                    )

            else

                message = message ..
                    " - Zustand nicht erreicht"

            end

            table.insert(failed, message)

        end

    end

    RMS.isApplyingEquipment = false

    RMS.lastApplyEquipment = {

        correct = correct,
        total = #entries,

        correctItems = correctItems,
        itemCount = itemCount,

        correctEmpty = correctEmpty,
        emptyCount = emptyCount,

        failed = failed,

    }

    local message =

        setupName ..
        " - " ..
        correctItems ..
        "/" ..
        itemCount ..
        " Gegenstände korrekt."

    if emptyCount > 0 then

        message = message ..
            " Leer: " ..
            correctEmpty ..
            "/" ..
            emptyCount

    end

    ShowResult(

        message,

        correct == #entries

    )

    for _, errorMessage in ipairs(failed) do

        ShowChat(errorMessage, false)

    end

end

-- ========================================
-- AUSRUESTUNG NACHEINANDER ANWENDEN
-- ========================================

local function ProcessEquipment(
    setupName,
    entries,
    position,
    pass
)

    if IsInCombat() then

        for _, entry in ipairs(entries) do

            entry.errorMessage =
                "Anwenden im Kampf abgebrochen"

        end

        VerifyEquipment(
            setupName,
            entries
        )

        return

    end

    -- Bereits passende Slots benötigen keine Aktionswartezeit.
    -- Die abschließende Kontrolle aller Slots bleibt erhalten.
    while position <= #entries and SlotMatches(entries[position]) do
        entries[position].errorMessage = nil
        position = position + 1
    end

    if position > #entries then

        local allCorrect = true

        for _, entry in ipairs(entries) do

            if not SlotMatches(entry) then

                allCorrect = false

                break

            end

        end

        if not allCorrect
            and pass < RMS.ApplyEquipmentSettings.maxAttempts then

            zo_callLater(

                function()

                    ProcessEquipment(

                        setupName,
                        entries,
                        1,
                        pass + 1

                    )

                end,

                RMS.ApplyEquipmentSettings.actionDelay

            )

            return

        end

        zo_callLater(

            function()

                VerifyEquipment(

                    setupName,
                    entries

                )

            end,

            RMS.ApplyEquipmentSettings.verificationDelay

        )

        return

    end

    local entry = entries[position]

    entry.errorMessage = nil

    local success, applied, reason = pcall(

        ApplyEquipmentItem,

        entry

    )

    if not success then

        entry.errorMessage =
            CleanError(applied)

    elseif not applied then

        entry.errorMessage =
            CleanError(reason)

    end

    zo_callLater(

        function()

            ProcessEquipment(

                setupName,
                entries,
                position + 1,
                pass

            )

        end,

        RMS.ApplyEquipmentSettings.actionDelay

    )

end

-- ========================================
-- GESAMTE AUSRUESTUNG ANWENDEN
-- ========================================

function RMS.ApplySetupEquipment(index)

    if RMS.isApplyingEquipment
        or RMS.isApplyingSkills then

        ShowResult(

            "Anwenden läuft bereits.",

            false

        )

        return false

    end

    local setup = RMS.GetSetup(index)

    if not setup then

        ShowResult(

            "Ungültiger Speicherplatz.",

            false

        )

        return false

    end

    if not setup.equipmentSaved then

        ShowResult(

            setup.name ..
            " - Keine Ausrüstung gespeichert.",

            false

        )

        return false

    end

    if IsInCombat() then

        ShowResult(

            "Anwenden im Kampf nicht möglich.",

            false

        )

        return false

    end

    local entries, errorMessage =
        BuildEquipmentList(setup)

    if not entries then

        ShowResult(errorMessage, false)

        return false

    end

    local missing = {}

    for _, entry in ipairs(entries) do

        if not entry.empty then

            local backpackSlot =
                FindItemInBackpack(
                    entry.uniqueId
                )

            local wornSlot =
                FindWornItem(
                    entry.uniqueId
                )

            if backpackSlot == nil
                and wornSlot == nil then

                table.insert(

                    missing,

                    entry.slotName ..
                    ": " ..
                    entry.name

                )

            end

        end

    end

    if #missing > 0 then

        ShowResult(

            setup.name ..
            " - Ausrüstung fehlt. Wechsel abgebrochen.",

            false

        )

        for _, message in ipairs(missing) do

            ShowChat(message, false)

        end

        return false

    end

    RMS.isApplyingEquipment = true

    RMS.ShowStatus(

        setup.name ..
        " - Ausrüstung wird angelegt...",

        true

    )

    ProcessEquipment(

        setup.name,
        entries,
        1,
        1

    )

    return true

end

-- ========================================
-- ANWENDEN BUTTON
-- ========================================

function RMS.ApplyCompleteSetup(index)

    return RMS.ApplySetupEquipment(index)

end

-- ========================================
-- DATEIENDE
-- ========================================