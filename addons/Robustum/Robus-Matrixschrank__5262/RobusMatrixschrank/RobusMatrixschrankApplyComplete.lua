local RMS = RobusMatrixschrank
local UI = RMS.UI

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.11
-- ZENTRALE SETUP ANWENDESTEUERUNG
-- ========================================

local EVENT_NAMESPACE =
    "RobusMatrixschrankApplyComplete"

RMS.ApplyCompleteSettings = {

    enabled = true,

    debugMode = false,

    checkInterval = 100,

    categoryDelay = 100,

    categoryTimeout = 30000,

}

RMS.ApplyCompleteRuntime = {

    busy = false,

    runId = 0,

    currentCategory = nil,

    setupIndex = nil,

    setupName = nil,

    raidName = nil,

    setup = nil,

    categories = {},

    results = {},

    position = 0,

    startedAt = nil,

}

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)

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
-- DEBUG MELDUNGEN
-- ========================================

local function ShowDebug(message)

    if not RMS.ApplyCompleteSettings.debugMode then

        return

    end

    ShowChat(message, true)

end

-- ========================================
-- STATUS UND FEHLERMELDUNG
-- ========================================

local function WarnSetupFailure()
    if type(RMS.ShowSetupLoadWarning)=="function" then
        local ok, err = pcall(RMS.ShowSetupLoadWarning)
        if not ok then
            ShowChat("HD-Warnanzeige: " .. tostring(err), false)
        end
    end
end

local function ShowError(message)

    RMS.ShowStatus(message, false)

    ShowChat(message, false)
    WarnSetupFailure()

end

-- ========================================
-- KATEGORIEN
-- ========================================

local CATEGORIES = {

    {

        key = "equipment",

        name = "Ausrüstung",

        applyFunction = "ApplySetupEquipment",

        busyFlag = "isApplyingEquipment",

        resultField = "lastApplyEquipment",

    },

    {

        key = "skills",

        name = "Fähigkeiten",

        applyFunction = "ApplySetupSkills",

        busyFlag = "isApplyingSkills",

        resultField = "lastApplySkills",

    },

    {

        key = "champion",

        name = "Championpunkte",

        applyFunction = "ApplySetupChampion",

        busyFlag = "isApplyingChampion",

        resultField = "lastApplyChampion",

    },

    {

        key = "food",

        name = "Bufffood-Ziel",

        applyFunction = "SelectAppliedFoodTarget",

    },

}

-- ========================================
-- EINZELMODULE BESCHAEFTIGT
-- ========================================

local function IsModuleBusy()

    return RMS.isApplyingEquipment
        or RMS.isApplyingSkills
        or RMS.isApplyingChampion
        or (
            RMS.FoodConsumeRuntime
            and RMS.FoodConsumeRuntime.busy
        )

end

-- ========================================
-- UEBERWACHUNG BEENDEN
-- ========================================

local function StopMonitoring()

    EVENT_MANAGER:UnregisterForUpdate(
        EVENT_NAMESPACE
    )

end

-- ========================================
-- SETUP IDENTITAET PRUEFEN
-- ========================================

local function IsSameSetup()

    local runtime =
        RMS.ApplyCompleteRuntime

    if RMS.GetSelectedRaid()
        ~= runtime.raidName then

        return false

    end

    return RMS.GetSetup(runtime.setupIndex)
        == runtime.setup

end

-- ========================================
-- SICHERHEIT PRUEFEN
-- ========================================

local function CheckSafety()

    if IsUnitInCombat("player") then

        return false,
            "Setup-Wechsel im Kampf nicht möglich."

    end

    if IsUnitDead("player") then

        return false,
            "Spieler ist tot."

    end

    if not IsSameSetup() then

        return false,
            "Setup-Auswahl wurde verändert."

    end

    return true

end

-- ========================================
-- KATEGORIE ERGEBNIS SPEICHERN
-- ========================================

local function StoreResult(
    category,
    success,
    reason
)

    local runtime =
        RMS.ApplyCompleteRuntime

    runtime.results[category.key] = {

        name = category.name,

        success = success == true,

        reason = reason,
        elapsedMs = GetFrameTimeMilliseconds() - runtime.startedAt,

    }

    if success then

        ShowDebug(
            category.name .. ": OK"
        )

    else

        ShowChat(
            category.name ..
            ": " ..
            tostring(reason or "Fehlgeschlagen."),
            false
        )

    end

end

-- ========================================
-- GESAMTERGEBNIS
-- ========================================

local function FinishApply(abortReason)

    local runtime =
        RMS.ApplyCompleteRuntime

    if not runtime.busy then

        return

    end

    StopMonitoring()

    -- Ziel erst nach tatsächlicher Effektprüfung als angewendet zählen.
    local foodResult = runtime.results.food
    if foodResult and foodResult.success then
        local active, readable = RMS.GetActiveFoodBuff()
        local target = runtime.setup and runtime.setup.food
        if not readable or not RMS.IsActiveFoodItemMatching(active, target) then
            foodResult.success = false
            local consume = RMS.FoodConsumeRuntime
            foodResult.reason = (consume and (consume.blockReason or consume.lastState))
                or "Bufffood-Gegenstand nicht bestätigt."
            ShowChat("Bufffood: " .. tostring(foodResult.reason), false)
        end
    end
    runtime.waitingForFood = false

    local correct = 0
    local failed = 0
    local skipped = 0

    local total =
        #runtime.categories

    for _, category
        in ipairs(runtime.categories) do

        local result =
            runtime.results[category.key]

        if not result then

            skipped = skipped + 1

        elseif result.success then

            correct = correct + 1

        else

            failed = failed + 1

        end

    end

    local complete =
        not abortReason
        and correct == total
        and total > 0

    RMS.lastCompleteApply = {

        setupIndex = runtime.setupIndex,

        setupName = runtime.setupName,

        raidName = runtime.raidName,

        correct = correct,

        total = total,

        failed = failed,

        skipped = skipped,

        success = complete,

        abortReason = abortReason,

        results = runtime.results,
        elapsedMs = GetFrameTimeMilliseconds() - runtime.runStartedAt,

    }

    local message =
        tostring(RMS.LocalizeRaidName(runtime.setupName)) ..
        " - " ..
        tostring(correct) ..
        "/" ..
        tostring(total) ..
        " Kategorien angewendet."

    runtime.busy = false

    runtime.currentCategory = nil

    runtime.runId =
        runtime.runId + 1

    RMS.isApplyingComplete = false

    if not complete and abortReason ~= "Gebietswechsel während des Setup-Wechsels." then
        WarnSetupFailure()
    end

    -- ====================================
    -- ABBRUCHMELDUNG
    -- ====================================

    if abortReason then

        ShowChat(
            "Setup-Wechsel abgebrochen: " ..
            tostring(abortReason),
            false
        )

    end

    -- ====================================
    -- ZUSAMMENGEFASSTES ERGEBNIS
    -- ====================================

    RMS.ShowStatus(
        message,
        complete
    )

    ShowChat(
        message,
        complete
    )

    if failed > 0 or skipped > 0 then

        ShowChat(
            "Fehlgeschlagen: " ..
            tostring(failed) ..
            " | Nicht ausgeführt: " ..
            tostring(skipped),
            false
        )

    end

    if UI and type(UI.RefreshMatrix)
        == "function" then

        UI.RefreshMatrix()

    end

end

-- ========================================
-- NAECHSTE KATEGORIE
-- ========================================

local StartNextCategory

local function ScheduleNextCategory()

    local runtime =
        RMS.ApplyCompleteRuntime

    local runId =
        runtime.runId

    zo_callLater(

        function()

            if not runtime.busy
                or runtime.runId ~= runId then

                return

            end

            local success, errorMessage =
                pcall(StartNextCategory)

            if not success then

                FinishApply(
                    tostring(errorMessage)
                )

            end

        end,

        RMS.ApplyCompleteSettings.categoryDelay

    )

end

-- ========================================
-- KATEGORIE ERGEBNIS PRUEFEN
-- ========================================

local function CheckCategoryResult(category)

    local result =
        RMS[category.resultField]

    if type(result) ~= "table" then

        return false,
            "Kein bestätigtes Ergebnis."

    end

    local correct =
        tonumber(result.correct)

    local total =
        tonumber(result.total)

    if not correct
        or not total
        or total <= 0 then

        return false,
            "Ungültiges Prüfergebnis."

    end

    if correct ~= total then

        return false,

            tostring(correct) ..
            "/" ..
            tostring(total) ..
            " wiederhergestellt."

    end

    return true

end

-- ========================================
-- LAUFENDE KATEGORIE UEBERWACHEN
-- ========================================

local function MonitorCategory()

    local runtime =
        RMS.ApplyCompleteRuntime

    if not runtime.busy then

        StopMonitoring()

        return

    end

    local category =
        runtime.currentCategory

    if not category then

        StopMonitoring()

        return

    end

    -- Warten bis das Einzelmodul seine
    -- Wiederherstellung abgeschlossen hat.

    if RMS[category.busyFlag] then

        local elapsed =
            GetFrameTimeMilliseconds() -
            runtime.startedAt

        if elapsed >=
            RMS.ApplyCompleteSettings.categoryTimeout then

            StoreResult(
                category,
                false,
                "Zeitüberschreitung."
            )

            FinishApply(
                "Einzelmodul nicht abgeschlossen."
            )

        end

        return

    end

    StopMonitoring()

    local success, reason =
        CheckCategoryResult(category)

    StoreResult(
        category,
        success,
        reason
    )

    runtime.currentCategory = nil

    ScheduleNextCategory()

end

-- ========================================
-- GESCHUETZTE UEBERWACHUNG
-- ========================================

local function RunMonitor()

    local success, errorMessage =
        pcall(MonitorCategory)

    if not success then

        FinishApply(
            tostring(errorMessage)
        )

    end

end

-- ========================================
-- KATEGORIE STARTEN
-- ========================================

local WAIT_NAMESPACE = EVENT_NAMESPACE .. "CPWait"
local pending
local function ClearPending()
    pending = nil
    RMS.isWaitingChampion = false
    EVENT_MANAGER:UnregisterForUpdate(WAIT_NAMESPACE)
end

local function QueueSetup(index, setup)
    local page = RMS.GetCurrentRaidPage()
    pending = {index=index, setup=setup, raid=RMS.GetSelectedRaid(), pageId=page and page.id}
    RMS.isWaitingChampion = true
    local lastSeconds
    EVENT_MANAGER:UnregisterForUpdate(WAIT_NAMESPACE)
    local function Tick()
        local request = pending
        if not request then return end
        local currentPage = RMS.GetCurrentRaidPage()
        if RMS.GetSelectedRaid() ~= request.raid or (currentPage and currentPage.id) ~= request.pageId
            or RMS.GetSetup(request.index) ~= request.setup then
            ClearPending()
            ShowChat("Wartender Setup-Wechsel verworfen: Auswahl verändert.", false)
            return
        end
        local seconds = math.ceil(RMS.GetSetupChampionWait(request.setup) / 1000)
        if seconds > 0 then
            if seconds ~= lastSeconds then
                local message = request.setup.name .. " - CP-Wechselsperre: Noch " .. seconds .. " Sekunden."
                RMS.ShowStatus(message, true)
                if not lastSeconds or seconds % 5 == 0 or seconds <= 3 then ShowChat(message, true) end
                lastSeconds = seconds
            end
            return
        end
        if IsUnitInCombat("player") or IsUnitDead("player") or RMS.ApplyCompleteRuntime.busy or IsModuleBusy() then return end
        ClearPending()
        local runtime = RMS.ApplyCompleteRuntime
        runtime.busy = true
        RMS.isApplyingComplete = true
        runtime.position = runtime.position - 1
        local ok, err = pcall(StartNextCategory)
        if not ok then FinishApply(tostring(err)) end
    end
    EVENT_MANAGER:RegisterForUpdate(WAIT_NAMESPACE, 250, Tick)
end

StartNextCategory = function()

    local runtime =
        RMS.ApplyCompleteRuntime

    if not runtime.busy then

        return

    end

    local safe, reason =
        CheckSafety()

    if not safe then

        FinishApply(reason)

        return

    end

    runtime.position =
        runtime.position + 1

    local category =
        runtime.categories[runtime.position]

    if not category then
        local foodResult = runtime.results.food
        if foodResult and foodResult.success then
            local runId = runtime.runId
            local deadline = GetFrameTimeMilliseconds() + 15000
            runtime.waitingForFood = true
            local function CheckFoodCompletion()
                if not runtime.busy or runtime.runId ~= runId then return end
                local active, readable = RMS.GetActiveFoodBuff()
                local foodRuntime = RMS.FoodConsumeRuntime
                local target = runtime.setup and runtime.setup.food
                if (readable and RMS.IsActiveFoodItemMatching(active, target) and not (foodRuntime and foodRuntime.busy))
                    or (foodRuntime and foodRuntime.blocked) or GetFrameTimeMilliseconds() >= deadline then
                    FinishApply()
                    return
                end
                zo_callLater(CheckFoodCompletion, 500)
            end
            CheckFoodCompletion()
            return
        end

        FinishApply()

        return

    end

    if category.key == "champion" and type(RMS.GetSetupChampionWait) == "function"
        and RMS.GetSetupChampionWait(runtime.setup) > 0 then
        runtime.currentCategory = nil
        runtime.busy = false
        RMS.isApplyingComplete = false
        QueueSetup(runtime.setupIndex, runtime.setup)
            return
    end

    runtime.currentCategory = category

    runtime.startedAt =
        GetFrameTimeMilliseconds()

    local applyFunction =
        RMS[category.applyFunction]

    if type(applyFunction)
        ~= "function" then

        StoreResult(
            category,
            false,
            "Anwendefunktion fehlt."
        )

        runtime.currentCategory = nil

        ScheduleNextCategory()

        return

    end

    -- Nur frisch und eindeutig bestätigte Kategorien überspringen.
    -- Bufffood-Ziel muss immer neu gesetzt werden.
    if category.busyFlag
        and type(RMS.CaptureCategoryStatus) == "function"
        and type(RMS.IsSetupCategoryMatching) == "function" then
        local ok, matches = pcall(function()
            return RMS.IsSetupCategoryMatching(runtime.setup, category.key,
                RMS.CaptureCategoryStatus())
        end)
        if ok and matches == true then
            RMS[category.resultField] = nil
            StoreResult(category, true, "Bereits korrekt.")
            runtime.results[category.key].alreadyMatching = true
            runtime.currentCategory = nil
            ScheduleNextCategory()
            return
        end
    end

    RMS.ShowStatus(

        RMS.LocalizeRaidName(runtime.setupName) ..
        " - " ..
        category.name ..
        " wird angewendet ...",

        true

    )

    -- Alte Prüfergebnisse entfernen.
    -- Nur neue Ergebnisse akzeptieren.

    if category.resultField then

        RMS[category.resultField] = nil

    end

    local callSuccess,
          result,
          errorMessage = pcall(

        applyFunction,

        runtime.setupIndex

    )

    if not callSuccess then

        StoreResult(
            category,
            false,
            tostring(result)
        )

        FinishApply(
            "Fehler im Einzelmodul."
        )

        return

    end

    -- Bufffood-Ziel wird synchron gespeichert.

    if not category.busyFlag then

        StoreResult(

            category,

            result == true,

            errorMessage

        )

        runtime.currentCategory = nil

        ScheduleNextCategory()

        return

    end

    -- Asynchrone Einzelmodule überwachen.

    if RMS[category.busyFlag] then

        EVENT_MANAGER:RegisterForUpdate(

            EVENT_NAMESPACE,

            RMS.ApplyCompleteSettings.checkInterval,

            RunMonitor

        )

        return

    end

    -- Sofort abgeschlossene Einzelmodule.

    if result == false then

        StoreResult(
            category,
            false,
            errorMessage or
                "Anwenden nicht möglich."
        )

    else

        local verified, verifyReason =
            CheckCategoryResult(category)

        StoreResult(
            category,
            verified,
            verifyReason
        )

    end

    runtime.currentCategory = nil

    ScheduleNextCategory()

end

-- ========================================
-- BUFFFOOD WAEHREND SETUP-WECHSEL PAUSIEREN
-- ========================================

local OriginalUpdateFoodConsumption =
    RMS.UpdateFoodConsumption

function RMS.UpdateFoodConsumption()

    if RMS.ApplyCompleteRuntime.busy and not RMS.ApplyCompleteRuntime.waitingForFood then

        return

    end

    if type(OriginalUpdateFoodConsumption)
        == "function" then

        return OriginalUpdateFoodConsumption()

    end

end

-- ========================================
-- GESAMTES SETUP ANWENDEN
-- ========================================

function RMS.ApplyCompleteSetup(index)

    local runtime =
        RMS.ApplyCompleteRuntime

    if not RMS.ApplyCompleteSettings.enabled then

        return false

    end

    if runtime.busy or IsModuleBusy() then

        RMS.ShowStatus(
            "Anwenden läuft bereits.",
            false
        )

        return false

    end

    if IsUnitInCombat("player") then

        ShowError(
            "Setup-Wechsel im Kampf nicht möglich."
        )

        return false

    end

    if IsUnitDead("player") then

        ShowError(
            "Setup-Wechsel nicht möglich: Spieler ist tot."
        )

        return false

    end

    local setup =
        RMS.GetSetup(index)

    if not setup then

        ShowError(
            "Ungültiger Speicherplatz."
        )

        return false

    end

    local categories = {}

    for _, category in ipairs(CATEGORIES) do

        if UI.HasCategoryData(
            setup,
            category.key
        ) then

            categories[#categories + 1] =
                category

        end

    end

    if #categories == 0 then

        RMS.ShowStatus(
            setup.name .. " ist leer.",
            false
        )

        return false

    end

    ClearPending()
    -- CP last: other categories are applied before any cooldown wait.
    for i, category in ipairs(categories) do
        if category.key == "champion" then
            table.remove(categories, i)
            categories[#categories + 1] = category
            break
        end
    end

    runtime.busy = true
    runtime.runStartedAt = GetFrameTimeMilliseconds()

    runtime.runId =
        runtime.runId + 1

    runtime.setupIndex = index

    runtime.setupName = setup.name

    runtime.raidName =
        RMS.GetSelectedRaid()

    runtime.setup = setup
    if RMS.ActiveHUD then RMS.ActiveHUD.Track(setup, runtime.raidName, RMS.GetCurrentRaidPage()) end

    runtime.categories = categories

    runtime.results = {}

    runtime.position = 0

    runtime.currentCategory = nil

    RMS.isApplyingComplete = true

    -- Altes Bufffood-Ziel deaktivieren.
    -- Aktives Bufffood wird NICHT entfernt.

    if type(RMS.ClearAppliedFoodTarget)
        ~= "function" then

        FinishApply(
            "Bufffood-Zielverwaltung fehlt."
        )

        return false

    end

    local clearSuccess, cleared =
        pcall(RMS.ClearAppliedFoodTarget)

    if not clearSuccess
        or cleared ~= true then

        FinishApply(
            "Altes Bufffood-Ziel konnte nicht gelöscht werden."
        )

        return false

    end

    -- Startmeldung nur im Debug-Modus.

    ShowDebug(

        "Setup wird angewendet: " ..
        tostring(runtime.raidName) ..
        " / " ..
        tostring(runtime.setupName)

    )

    local success, errorMessage =
        pcall(StartNextCategory)

    if not success then

        FinishApply(
            tostring(errorMessage)
        )

        return false

    end

    return true

end

-- ========================================
-- GEBIETSWECHSEL
-- ========================================

local function OnApplyCompleteAddonLoaded(_, addonName)
    if addonName ~= RMS.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED)

    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_DEACTIVATED,

        function()

            ClearPending()
            if RMS.ApplyCompleteRuntime.busy then

                FinishApply(
                    "Gebietswechsel während des Setup-Wechsels."
                )

            end

        end

    )
end

EVENT_MANAGER:RegisterForEvent(
    EVENT_NAMESPACE,
    EVENT_ADD_ON_LOADED,
    OnApplyCompleteAddonLoaded
)

-- ========================================
-- DATEIENDE
-- ========================================