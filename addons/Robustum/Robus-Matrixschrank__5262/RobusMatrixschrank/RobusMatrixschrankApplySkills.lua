local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.6
-- WAFFENLEISTEN WIEDERHERSTELLEN
-- ========================================

RMS.ApplySkillsSettings = {

    slotCount = 6,
    firstSlot = 3,
    verificationDelay = 1500,
    debugMode = false,

}

RMS.isApplyingSkills = false

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)

    if success
        and RMS.isApplyingComplete
        and not RMS.ApplySkillsSettings.debugMode then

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

-- ========================================
-- STATUS
-- ========================================

local function ShowResult(message, success)

    RMS.ShowStatus(message, success)

    ShowChat(message, success)

end

-- ========================================
-- NAMEN BEREINIGEN
-- ========================================

local function CleanName(name)

    name = tostring(name or "Unbekannt")

    name = name:gsub("%^%a+", "")

    return name

end

-- ========================================
-- KAMPFSTATUS
-- ========================================

local function IsInCombat()

    return IsUnitInCombat("player")

end

-- ========================================
-- SLOT VERGLEICHEN
-- ========================================

local function SlotMatches(entry)

    local currentId = GetSlotBoundId(
        entry.slot,
        entry.category
    )

    currentId = tonumber(currentId) or 0

    if currentId ~= entry.id then

        return false

    end

    if entry.id == 0 then

        return true

    end

    if entry.actionType
        and entry.actionType > 0 then

        local currentType = GetSlotType(
            entry.slot,
            entry.category
        )

        return currentType == entry.actionType

    end

    return true

end

-- ========================================
-- WAFFENLEISTEN VORBEREITEN
-- ========================================

local function BuildSkillList(setup)

    local entries = {}

    local bars = {

        {
            category = HOTBAR_CATEGORY_PRIMARY,
            abilities = setup.frontBar,
            data = setup.frontBarData,
            name = "Hauptleiste",
        },

        {
            category = HOTBAR_CATEGORY_BACKUP,
            abilities = setup.backBar,
            data = setup.backBarData,
            name = "Zweitleiste",
        },

    }

    for row, bar in ipairs(bars) do

        if type(bar.abilities) ~= "table" then

            return nil, "Waffenleistendaten fehlen."

        end

        for column = 1, 6 do

            local id = tonumber(
                bar.abilities[column]
            )

            if not id or id < 0 then

                return nil,
                    bar.name ..
                    " - Ungültiger Slot " ..
                    column

            end

            local data = bar.data
                and bar.data[column]
                or {}

            local entry = {

                row = row,
                column = column,

                slot = column + 2,

                category = bar.category,

                barName = bar.name,

                id = id,

                name = CleanName(data.name),

                crafted = data.crafted == true,

                actionType = data.actionType or 0,

            }

            table.insert(entries, entry)

        end

    end

    return entries

end

-- ========================================
-- ESO WAFFENLEISTEN MANAGER
-- ========================================

local function GetHotbar(category)

    if not ACTION_BAR_ASSIGNMENT_MANAGER then

        return nil

    end

    if type(
        ACTION_BAR_ASSIGNMENT_MANAGER.GetHotbar
    ) ~= "function" then

        return nil

    end

    return ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(
        category
    )

end

-- ========================================
-- EINEN SLOT WIEDERHERSTELLEN
-- ========================================

local function ApplySkill(entry)

    if IsInCombat() then

        return false, "Im Kampf"

    end

    if SlotMatches(entry) then

        return true, "Bereits korrekt"

    end

    local hotbar = GetHotbar(
        entry.category
    )

    if not hotbar then

        return false,
            "Waffenleisten-Manager fehlt"

    end

    -- ====================================
    -- LEEREN SLOT WIEDERHERSTELLEN
    -- ====================================

    if entry.id == 0 then

        if type(hotbar.ClearSlot) ~= "function" then

            return false, "ClearSlot fehlt"

        end

        local success, result = pcall(

            hotbar.ClearSlot,

            hotbar,
            entry.slot

        )

        if not success then

            return false, tostring(result)

        end

        if result == false then

            return false, "Entfernen abgelehnt"

        end

        return true

    end

    local abilityId = entry.id

    -- ====================================
    -- SCHRIFTLEHRE UMWANDELN
    -- ====================================

    if entry.crafted then

        if type(
            GetAbilityIdForCraftedAbilityId
        ) ~= "function" then

            return false, "Schriftlehre-API fehlt"

        end

        local success, convertedId = pcall(

            GetAbilityIdForCraftedAbilityId,

            entry.id

        )

        if not success
            or not convertedId
            or convertedId <= 0 then

            return false,
                "Schriftlehre-ID ungültig"

        end

        abilityId = convertedId

    end

    -- ====================================
    -- FAEHIGKEIT EINSETZEN
    -- ====================================

    if type(
        hotbar.AssignSkillToSlotByAbilityId
    ) ~= "function" then

        return false,
            "AssignSkillToSlotByAbilityId fehlt"

    end

    local success, result = pcall(

        hotbar.AssignSkillToSlotByAbilityId,

        hotbar,
        entry.slot,
        abilityId

    )

    if not success then

        return false, tostring(result)

    end

    if result == false then

        return false, "ESO hat Einsetzen abgelehnt"

    end

    return true

end

-- ========================================
-- ERGEBNIS UEBERPRUEFEN
-- ========================================

local function VerifySkills(setupName, entries)

    local correct = 0

    local failed = {}

    for _, entry in ipairs(entries) do

        local success, matches = pcall(

            SlotMatches,

            entry

        )

        if success and matches then

            correct = correct + 1

        else

            local message =

                entry.barName ..
                " Slot " ..
                entry.column ..
                ": " ..
                entry.name

            if entry.errorMessage then

                message = message ..
                    " - " ..
                    entry.errorMessage

            end

            table.insert(failed, message)

        end

    end

    RMS.isApplyingSkills = false

    RMS.lastApplySkills = {

        correct = correct,
        total = #entries,
        failed = failed,

    }

    local message =

        setupName ..
        " - " ..
        correct ..
        "/" ..
        #entries ..
        " Waffenleisten-Slots korrekt."

    ShowResult(

        message,

        correct == #entries

    )

    for _, errorMessage in ipairs(failed) do

        ShowChat(errorMessage, false)

    end

end

-- ========================================
-- BEIDE WAFFENLEISTEN ANWENDEN
-- ========================================

function RMS.ApplySetupSkills(index)

    if RMS.isApplyingSkills then

        ShowResult(

            "Anwenden läuft bereits.",

            false

        )

        return false

    end

    local setup = RMS.GetEffectiveSkillSetup(RMS.GetSetup(index))

    if not setup then

        ShowResult(

            "Ungültiger Speicherplatz.",

            false

        )

        return false

    end

    if not setup.skillsSaved then

        ShowResult(

            setup.name ..
            " - Keine Waffenleisten gespeichert.",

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

    local entries, errorMessage = BuildSkillList(
        setup
    )

    if not entries then

        ShowResult(errorMessage, false)

        return false

    end

    if not ACTION_BAR_ASSIGNMENT_MANAGER then

        ShowResult(

            "ESO Waffenleisten-Manager fehlt.",

            false

        )

        return false

    end

    RMS.isApplyingSkills = true

    local setupName = setup.name

    RMS.ShowStatus(

        setupName ..
        " - Waffenleisten werden angewendet...",

        true

    )

    -- ====================================
    -- ALLE ZWOELF SLOTS ANWENDEN
    -- ====================================

    for _, entry in ipairs(entries) do

        local success, applied, reason = pcall(

            ApplySkill,

            entry

        )

        if not success then

            entry.errorMessage = tostring(applied)

        elseif not applied then

            entry.errorMessage =
                reason or "Unbekannter Fehler"

        end

    end

    -- ====================================
    -- ABSCHLUSSKONTROLLE
    -- ====================================

    zo_callLater(

        function()

            VerifySkills(setupName, entries)

        end,

        RMS.ApplySkillsSettings.verificationDelay

    )

    return true

end

-- ========================================
-- ANWENDEN BUTTON
-- ========================================

function RMS.ApplyCompleteSetup(index)

    return RMS.ApplySetupSkills(index)

end

-- ========================================
-- DATEIENDE
-- ========================================