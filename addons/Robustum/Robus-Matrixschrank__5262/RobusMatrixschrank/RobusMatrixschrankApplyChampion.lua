local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.7
-- AKTIVE CHAMPIONPUNKTE WIEDERHERSTELLEN
-- ========================================

RMS.ApplyChampionSettings = {

    slotCount = 12,

    verificationDelay = 1500,

    timeout = 10000,

    cooldown = 30000,

    debugMode = false,

}

RMS.isApplyingChampion = false

RMS.lastChampionChange = nil

local EVENT_NAMESPACE =
    "RobusMatrixschrankApplyChampion"

local requestCounter = 0

-- ========================================
-- CHAT UND STATUS
-- ========================================

local function ShowChat(message, success)

    if success
        and RMS.isApplyingComplete
        and not RMS.ApplyChampionSettings.debugMode then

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
-- CHAMPIONPUNKTE API PRUEFEN
-- ========================================

local function CheckChampionAPI()

    local functions = {

        "PrepareChampionPurchaseRequest",

        "AddHotbarSlotToChampionPurchaseRequest",

        "GetChampionPurchaseAvailability",

        "GetExpectedResultForChampionPurchaseRequest",

        "SendChampionPurchaseRequest",

        "GetSlotBoundId",

        "GetNumPointsSpentOnChampionSkill",

    }

    for _, functionName in ipairs(functions) do

        if type(_G[functionName]) ~= "function" then

            return false,

                functionName .. " fehlt."

        end

    end

    if HOTBAR_CATEGORY_CHAMPION == nil then

        return false,
            "Champion-Leiste fehlt."

    end

    if CHAMPION_PURCHASE_SUCCESS == nil then

        return false,
            "Champion-Ergebniscode fehlt."

    end

    if EVENT_CHAMPION_PURCHASE_RESULT == nil then

        return false,
            "Champion-Ereignis fehlt."

    end

    return true

end

-- ========================================
-- AKTUELLEN CP SLOT LESEN
-- ========================================

local function GetCurrentChampionId(slotIndex)

    local skillId = GetSlotBoundId(

        slotIndex,

        HOTBAR_CATEGORY_CHAMPION

    )

    return tonumber(skillId) or 0

end

-- ========================================
-- CHAMPION NAME
-- ========================================

local function GetChampionName(skillId)

    if not skillId or skillId == 0 then

        return "Leer"

    end

    if type(GetChampionSkillName) == "function" then

        local success, name = pcall(

            GetChampionSkillName,

            skillId

        )

        if success and name and name ~= "" then

            return name:gsub("%^%a+", "")

        end

    end

    return "CP-ID " .. tostring(skillId)

end

-- ========================================
-- ESO ERGEBNIS LESEN
-- ========================================

local function GetResultText(result)

    if type(GetString) == "function" then

        local success, text = pcall(

            GetString,

            "SI_CHAMPIONPURCHASERESULT",

            result

        )

        if success and text and text ~= "" then

            return text

        end

    end

    return "ESO-Ergebniscode: " ..
        tostring(result)

end

-- ========================================
-- CP WECHSELSPERRE
-- ========================================

local function GetRemainingCooldown()

    if not RMS.lastChampionChange then

        return 0

    end

    local elapsed =

        GetFrameTimeMilliseconds() -
        RMS.lastChampionChange

    local remaining =

        RMS.ApplyChampionSettings.cooldown -
        elapsed

    return math.max(0, remaining)

end

-- ========================================
-- GESPEICHERTE CP SLOTS VORBEREITEN
-- ========================================

local function BuildChampionList(setup)

    if type(setup.champion) ~= "table" then

        return nil,
            "Championdaten fehlen."

    end

    if type(setup.champion.slots) ~= "table" then

        return nil,
            "Gespeicherte CP-Leiste fehlt."

    end

    local entries = {}

    local usedIds = {}

    for slotIndex = 1,
        RMS.ApplyChampionSettings.slotCount do

        local savedSlot =
            setup.champion.slots[slotIndex]

        if type(savedSlot) ~= "table" then

            return nil,

                "CP-Slot " ..
                slotIndex ..
                " - Speicherdaten fehlen."

        end

        local rawId =

            savedSlot.skillId or
            savedSlot.championSkillId or
            savedSlot.id or
            savedSlot.abilityId

        local skillId

        if savedSlot.empty == true then

            skillId = 0

        else

            skillId = tonumber(rawId)

        end

        if skillId == nil
            or skillId < 0
            or skillId ~= math.floor(skillId) then

            return nil,

                "CP-Slot " ..
                slotIndex ..
                " - Ungültige CP-ID."

        end

        if skillId > 0 then

            if usedIds[skillId] then

                return nil,

                    "Doppelte CP-ID: " ..
                    tostring(skillId)

            end

            usedIds[skillId] = true

            local currentPoints =
                GetNumPointsSpentOnChampionSkill(
                    skillId
                )

            if not currentPoints
                or currentPoints <= 0 then

                return nil,

                    GetChampionName(skillId) ..
                    " - Nicht freigeschaltet."

            end

        end

        local entry = {

            slot = slotIndex,

            skillId = skillId,

            name = GetChampionName(skillId),

            empty = skillId == 0,

        }

        table.insert(entries, entry)

    end

    return entries

end

-- ========================================
-- CP SLOT VERGLEICHEN
-- ========================================

local function SlotMatches(entry)

    return GetCurrentChampionId(entry.slot)
        == entry.skillId

end

-- ========================================
-- ANWENDEN BEENDEN
-- ========================================

-- Only wait if the requested slots actually differ.
function RMS.GetSetupChampionWait(setup)
    local remaining = GetRemainingCooldown()
    if remaining <= 0 or not setup or not setup.championSaved then return 0 end
    local ok, entries = pcall(BuildChampionList, setup)
    if not ok or not entries then return 0 end
    for _, entry in ipairs(entries) do
        if not SlotMatches(entry) then return remaining end
    end
    return 0
end

local function FinishRequest()

    EVENT_MANAGER:UnregisterForEvent(

        EVENT_NAMESPACE,

        EVENT_CHAMPION_PURCHASE_RESULT

    )

    RMS.isApplyingChampion = false

    requestCounter = requestCounter + 1

end

-- ========================================
-- ABSCHLUSSKONTROLLE
-- ========================================

local function VerifyChampion(
    setupName,
    entries,
    purchaseResult
)

    local correct = 0

    local correctActive = 0
    local activeCount = 0

    local correctEmpty = 0
    local emptyCount = 0

    local failed = {}

    for _, entry in ipairs(entries) do

        if entry.empty then

            emptyCount = emptyCount + 1

        else

            activeCount = activeCount + 1

        end

        if SlotMatches(entry) then

            correct = correct + 1

            if entry.empty then

                correctEmpty =
                    correctEmpty + 1

            else

                correctActive =
                    correctActive + 1

            end

        else

            table.insert(

                failed,

                "CP-Slot " ..
                entry.slot ..
                ": " ..
                entry.name ..
                " - Zustand nicht erreicht."

            )

        end

    end

    FinishRequest()

    RMS.lastApplyChampion = {

        correct = correct,

        total = #entries,

        correctActive = correctActive,

        activeCount = activeCount,

        correctEmpty = correctEmpty,

        emptyCount = emptyCount,

        purchaseResult = purchaseResult,

        failed = failed,

    }

    local message =

        setupName ..
        " - " ..
        correctActive ..
        "/" ..
        activeCount ..
        " aktive CP korrekt."

    if emptyCount > 0 then

        message = message ..
            " Leer: " ..
            correctEmpty ..
            "/" ..
            emptyCount

    end

    local complete =

        correct == #entries and

        (
            purchaseResult == nil or

            purchaseResult ==
                CHAMPION_PURCHASE_SUCCESS
        )

    ShowResult(message, complete)

    if purchaseResult ~= nil
        and purchaseResult ~=
            CHAMPION_PURCHASE_SUCCESS then

        ShowChat(

            GetResultText(purchaseResult),

            false

        )

    end

    for _, message in ipairs(failed) do

        ShowChat(message, false)

    end

end

-- ========================================
-- CP ANFRAGE VORBEREITEN
-- KEINE NEUVERTEILUNG DER PUNKTE
-- ========================================

local function PrepareChampionRequest(entries)

    local availability =
        GetChampionPurchaseAvailability()

    if availability ~= CHAMPION_PURCHASE_SUCCESS then

        return false,

            GetResultText(availability)

    end

    -- FALSE = KEINE CP NEUVERTEILUNG

    PrepareChampionPurchaseRequest(false)

    for _, entry in ipairs(entries) do

        if not SlotMatches(entry) then

            if entry.empty then

                AddHotbarSlotToChampionPurchaseRequest(

                    entry.slot,

                    nil

                )

            else

                AddHotbarSlotToChampionPurchaseRequest(

                    entry.slot,

                    entry.skillId

                )

            end

        end

    end

    local expectedResult =

        GetExpectedResultForChampionPurchaseRequest()

    if expectedResult ~=
        CHAMPION_PURCHASE_SUCCESS then

        PrepareChampionPurchaseRequest(false)

        return false,

            GetResultText(expectedResult)

    end

    return true

end

-- ========================================
-- AKTIVE CHAMPIONPUNKTE ANWENDEN
-- ========================================

function RMS.ApplySetupChampion(index)

    if RMS.isApplyingChampion
        or RMS.isApplyingEquipment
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

    if not setup.championSaved then

        ShowResult(

            setup.name ..
            " - Keine CP gespeichert.",

            false

        )

        return false

    end

    if IsInCombat() then

        ShowResult(

            "CP-Wechsel im Kampf nicht möglich.",

            false

        )

        return false

    end

    local apiAvailable, apiError =
        CheckChampionAPI()

    if not apiAvailable then

        ShowResult(apiError, false)

        return false

    end

    local buildSuccess, entries, buildError =
        pcall(BuildChampionList, setup)

    if not buildSuccess then

        ShowResult(

            CleanError(entries),

            false

        )

        return false

    end

    if not entries then

        ShowResult(buildError, false)

        return false

    end

    -- ====================================
    -- BEREITS KORREKTE CP ERKENNEN
    -- ====================================

    local changes = 0

    for _, entry in ipairs(entries) do

        if not SlotMatches(entry) then

            changes = changes + 1

        end

    end

    if changes == 0 then

        VerifyChampion(

            setup.name,

            entries,

            nil

        )

        return true

    end

    -- ====================================
    -- WECHSELSPERRE PRUEFEN
    -- ====================================

    local remaining = GetRemainingCooldown()

    if remaining > 0 then

        ShowResult(

            "CP-Wechselsperre: Noch " ..

            math.ceil(remaining / 1000) ..

            " Sekunden.",

            false

        )

        return false

    end

    -- ====================================
    -- ANFRAGE VORBEREITEN
    -- ====================================

    local success, prepared, reason = pcall(

        PrepareChampionRequest,

        entries

    )

    if not success then

        pcall(
            PrepareChampionPurchaseRequest,
            false
        )

        ShowResult(

            CleanError(prepared),

            false

        )

        return false

    end

    if not prepared then

        ShowResult(

            setup.name ..
            " - " ..
            tostring(reason),

            false

        )

        return false

    end

    if IsInCombat() then

        PrepareChampionPurchaseRequest(false)

        ShowResult(

            "CP-Wechsel im Kampf abgebrochen.",

            false

        )

        return false

    end

    RMS.isApplyingChampion = true

    requestCounter = requestCounter + 1

    local currentRequest = requestCounter

    local setupName = setup.name

    local resultReceived = false

    -- ====================================
    -- ESO ANTWORT EMPFANGEN
    -- ====================================

    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_CHAMPION_PURCHASE_RESULT,

        function(_, result)

            if currentRequest ~= requestCounter
                or resultReceived then

                return

            end

            resultReceived = true

            if result == CHAMPION_PURCHASE_SUCCESS then

                RMS.lastChampionChange =
                    GetFrameTimeMilliseconds()

            end

            zo_callLater(

                function()

                    if currentRequest ==
                        requestCounter then

                        VerifyChampion(

                            setupName,

                            entries,

                            result

                        )

                    end

                end,

                RMS.ApplyChampionSettings.verificationDelay

            )

        end

    )

    RMS.ShowStatus(

        setupName ..
        " - Aktive CP werden angewendet...",

        true

    )

    -- ====================================
    -- CP ANFRAGE SENDEN
    -- ====================================

    local sendSuccess, sendResult = pcall(

        SendChampionPurchaseRequest

    )

    if not sendSuccess or sendResult == false then

        FinishRequest()

        pcall(
            PrepareChampionPurchaseRequest,
            false
        )

        ShowResult(

            "CP-Wechsel fehlgeschlagen: " ..
            CleanError(sendResult),

            false

        )

        return false

    end

    -- ====================================
    -- ZEITLIMIT
    -- ====================================

    zo_callLater(

        function()

            if currentRequest ~= requestCounter
                or resultReceived then

                return

            end

            FinishRequest()

            ShowResult(

                setupName ..
                " - Keine CP-Bestätigung von ESO.",

                false

            )

        end,

        RMS.ApplyChampionSettings.timeout

    )

    return true

end

-- ========================================
-- ANWENDEN BUTTON
-- ========================================

function RMS.ApplyCompleteSetup(index)

    return RMS.ApplySetupChampion(index)

end

-- ========================================
-- DATEIENDE
-- ========================================