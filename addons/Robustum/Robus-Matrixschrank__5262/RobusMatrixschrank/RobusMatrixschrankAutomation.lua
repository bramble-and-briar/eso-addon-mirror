local RMS = RobusMatrixschrank
local UI = RMS.UI
local WM = WINDOW_MANAGER

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 22.8.5
-- AUTOMATISCHER SETUP WECHSEL
-- ========================================

RMS.AutomationSettings = {
    defaultEnabled = true,

    buttonSize = 42,
    buttonSpacing = 10,

    textureOn =
        "RobusMatrixschrank/Textures/PowerOn.dds",

    textureOff =
        "RobusMatrixschrank/Textures/PowerOff.dds",

    raidEntryDelay = 1500,
    raidEntrySetupIndex = 1,
}

RMS.AutomationRuntime = {
    activationId = 0,
    playerActive = false,
    lastZoneId = nil,
    lastError = nil,
}

local OriginalInitialize = UI.Initialize
local OriginalUpdateRaid = UI.UpdateRaid

-- ========================================
-- AKTUELLEN CHARAKTER ERMITTELN
-- ========================================

local function GetCharacterKey()

    if type(GetCurrentCharacterId) ~= "function" then
        return nil
    end

    local success, characterId =
        pcall(GetCurrentCharacterId)

    if not success or characterId == nil then
        return nil
    end

    local key = tostring(characterId)

    if key == "" or key == "0" then
        return nil
    end

    return key

end

-- ========================================
-- CHARAKTERBEZOGENER SPEICHER
-- ========================================

local function GetAutomationStorage()

    if type(RMS.savedVariables) ~= "table" then
        return nil
    end

    local characterKey = GetCharacterKey()

    if not characterKey then
        return nil
    end

    if type(
        RMS.savedVariables.characterAutomation
    ) ~= "table" then

        RMS.savedVariables.characterAutomation = {}

    end

    local storage =
        RMS.savedVariables.characterAutomation

    if type(storage[characterKey]) ~= "table" then

        storage[characterKey] = {
            enabled =
                RMS.AutomationSettings.defaultEnabled,
        }

    end

    local characterStorage = storage[characterKey]

    if type(characterStorage.enabled) ~= "boolean" then
        characterStorage.enabled = false
    end

    return characterStorage

end

-- ========================================
-- AUTOMATIKSTATUS ABFRAGEN
-- ========================================

function RMS.IsAutomationEnabled()

    local storage = GetAutomationStorage()

    if not storage then
        return false
    end

    return storage.enabled == true

end

-- ========================================
-- AUTOMATIKSTATUS SPEICHERN
-- ========================================

function RMS.SetAutomationEnabled(enabled)

    if type(enabled) ~= "boolean" then
        return false
    end

    local storage = GetAutomationStorage()

    if not storage then
        return false
    end

    storage.enabled = enabled

    if not enabled then

        RMS.AutomationRuntime.activationId =
            RMS.AutomationRuntime.activationId + 1

        if RMS.FoodSecuritySettings then

            RMS.FoodSecuritySettings.consumptionEnabled =
                false

        end

    end

    if UI.RefreshAutomationButton then
        UI.RefreshAutomationButton()
    end

    return true

end

-- ========================================
-- AUTOMATIK UMSCHALTEN
-- ========================================

function RMS.ToggleAutomation()

    return RMS.SetAutomationEnabled(
        not RMS.IsAutomationEnabled()
    )

end

-- ========================================
-- LAUFENDE VORGAENGE PRUEFEN
-- ========================================

local function IsBusy()

    return RMS.isApplyingComplete
        or RMS.isApplyingEquipment
        or RMS.isApplyingSkills
        or RMS.isApplyingChampion
        or RMS.isSavingCompleteSetup
        or (
            RMS.ApplyCompleteRuntime
            and RMS.ApplyCompleteRuntime.busy
        )
        or (
            RMS.FoodConsumeRuntime
            and RMS.FoodConsumeRuntime.busy
        )

end

-- ========================================
-- AUTOMATIK SICHERHEIT
-- ========================================

local function CanAutomaticallyApply()

    if not RMS.AutomationRuntime.playerActive then
        return false
    end

    if not RMS.IsAutomationEnabled() then
        return false
    end

    if type(RMS.IsRaidIntegrationReady)
        ~= "function" then

        return false

    end

    if not RMS.IsRaidIntegrationReady() then
        return false
    end

    if not RMS.RaidIntegrationSettings
        or not RMS.RaidIntegrationSettings.autoSelectRaid then

        return false

    end

    if IsBusy() then
        return false
    end

    if IsUnitInCombat("player") then
        return false
    end

    if IsUnitDead("player") then
        return false
    end

    return true

end

-- ========================================
-- GESPEICHERTE KATEGORIEN PRUEFEN
-- ========================================

local function HasSetupData(setup)

    if type(setup) ~= "table" then
        return false
    end

    if type(UI.HasCategoryData) ~= "function" then
        return false
    end

    local categories = {
        "equipment",
        "skills",
        "champion",
        "food",
    }

    for _, category in ipairs(categories) do

        local success, hasData = pcall(
            UI.HasCategoryData,
            setup,
            category
        )

        if success and hasData == true then
            return true
        end

    end

    return false

end

-- ========================================
-- AKTUELLEN RAID SICHER ERKENNEN
-- ========================================

local function DetectRaid()

    if type(RMS.DetectCurrentRaid) ~= "function" then
        return nil
    end

    local success, raid =
        pcall(RMS.DetectCurrentRaid)

    if not success or type(raid) ~= "table" then
        return nil
    end

    if type(raid.zoneId) ~= "number"
        or raid.zoneId <= 0
        or type(raid.storageKey) ~= "string" then

        return nil

    end

    return raid

end

-- ========================================
-- AUTOMATISCHES RAID SETUP ANWENDEN
-- ========================================

local function ApplyRaidEntrySetup(
    activationId,
    expectedZoneId,
    expectedRaidKey,
    expectedPage,
    expectedSetup
)

    local runtime = RMS.AutomationRuntime

    if runtime.activationId ~= activationId then
        return false
    end

    if not CanAutomaticallyApply() then
        return false
    end

    local raid = DetectRaid()

    if not raid
        or raid.zoneId ~= expectedZoneId
        or raid.storageKey ~= expectedRaidKey then

        return false

    end

    if RMS.GetSelectedRaid() ~= expectedRaidKey then
        return false
    end

    local page = RMS.GetCurrentRaidPage()

    if not page or page ~= expectedPage then
        return false
    end

    local index =
        RMS.AutomationSettings.raidEntrySetupIndex

    local setup = RMS.GetSetup(index)

    if not setup
        or setup ~= expectedSetup
        or not HasSetupData(setup) then

        return false

    end

    if type(RMS.ApplyCompleteSetup) ~= "function" then

        runtime.lastError =
            "Gesamtanwendung fehlt."

        return false

    end

    local success, result = pcall(
        RMS.ApplyCompleteSetup,
        index
    )

    if not success then

        runtime.lastError = tostring(result)

        return false

    end

    if result ~= true then

        runtime.lastError =
            "Automatische Anwendung nicht gestartet."

        return false

    end

    runtime.lastError = nil

    return true

end

-- ========================================
-- RAID EINTRITT VORBEREITEN
-- ========================================

local function ScheduleRaidEntrySetup()

    local runtime = RMS.AutomationRuntime

    runtime.activationId =
        runtime.activationId + 1

    runtime.lastError = nil

    local activationId = runtime.activationId

    -- Retry only readiness checks, never a started setup application.
    local function TryEntry(attempt)
        if runtime.activationId ~= activationId or not runtime.playerActive then return end
        local function Retry()
            if attempt < 30 then
                zo_callLater(function() TryEntry(attempt + 1) end, 1000)
            end
        end
        local success, errorMessage = pcall(function()
            local raid = DetectRaid()
            if not raid then
                runtime.lastZoneId = nil
                -- Zone information may not yet be available after activation.
                if RMS.IsAutomationEnabled() then Retry() end
                return
            end
            if runtime.lastZoneId == raid.zoneId then return end
            if not RMS.IsAutomationEnabled() then return end
            if not CanAutomaticallyApply() then Retry(); return end
            if RMS.GetSelectedRaid() ~= raid.storageKey then
                -- The integration's activation handler may have run while busy.
                if type(RMS.AutoSelectCurrentRaid) == "function" then
                    RMS.AutoSelectCurrentRaid()
                end
                if RMS.GetSelectedRaid() ~= raid.storageKey then Retry(); return end
            end
            local page = RMS.GetCurrentRaidPage()
            if not page then Retry(); return end
            local index = RMS.AutomationSettings.raidEntrySetupIndex
            local setup = RMS.GetSetup(index)
            if not HasSetupData(setup) then return end
            if ApplyRaidEntrySetup(activationId, raid.zoneId, raid.storageKey, page, setup) then
                runtime.lastZoneId = raid.zoneId
            end
        end)
        if not success then
            runtime.lastError = tostring(errorMessage)
            if type(d) == "function" then d("[Robus Matrixschrank] Automatik: " .. runtime.lastError) end
        end
    end
    zo_callLater(function() TryEntry(0) end, RMS.AutomationSettings.raidEntryDelay)

end

-- ========================================
-- AUTOMATIK TOOLTIP
-- ========================================

local function GetAutomationTooltip()

    if RMS.IsAutomationEnabled() then

        return
            "Automatik: |c33FF33AN|r\n\n" ..
            "Automatisches Laden freigegeben.\n" ..
            "Automatisches Bufffood freigegeben.\n\n" ..
            "Linksklick: Ausschalten"

    end

    return
        "Automatik: |cFF3333AUS|r\n\n" ..
        "Automatisches Laden deaktiviert.\n" ..
        "Automatisches Bufffood deaktiviert.\n\n" ..
        "Manuelles Speichern und Anwenden " ..
        "bleiben möglich.\n\n" ..
        "Linksklick: Einschalten"

end

-- ========================================
-- TOOLTIP ANZEIGEN
-- ========================================

local function ShowAutomationTooltip(control)

    UI.ShowTooltip(
        control,
        GetAutomationTooltip()
    )

end

local function HideAutomationTooltip()

    UI.HideTooltip()

end

-- ========================================
-- SILBERNEN KREIS ERSTELLEN
-- ========================================

local function CreateStatusRing(button)

    button.statusRing = {}

    local radius = button:GetWidth() / 2 - 2
    local segments = 48

    for index = 0, segments - 1 do

        local angle =
            index * math.pi * 2 / segments

        local part = WM:CreateControl(
            button:GetName()
                .. "StatusRing"
                .. index,
            button,
            CT_BACKDROP
        )

        part:SetDimensions(3, 3)

        part:SetAnchor(
            CENTER,
            button,
            CENTER,
            math.cos(angle) * radius,
            math.sin(angle) * radius
        )

        part:SetDrawLayer(DL_OVERLAY)
        part:SetDrawLevel(78)
        part:SetMouseEnabled(false)
        part:SetEdgeColor(0, 0, 0, 0)
        part:SetCenterColor(0.7, 0.7, 0.75, 1)

        button.statusRing[
            #button.statusRing + 1
        ] = part

    end

end

-- ========================================
-- STATUSRAHMEN AKTUALISIEREN
-- ========================================

local function UpdateStatusRing(button, enabled)

    local red
    local green
    local blue

    if enabled then

        red = 0.15
        green = 0.90
        blue = 0.20

    else

        red = 0.95
        green = 0.15
        blue = 0.15

    end

    local multiplier = 0.85

    if button.isHovered then
        multiplier = 1.15
    end

    for _, part in ipairs(button.statusRing) do

        part:SetCenterColor(
            math.min(1, red * multiplier),
            math.min(1, green * multiplier),
            math.min(1, blue * multiplier),
            1
        )

    end

end

-- ========================================
-- DRACHENBUTTON AKTUALISIEREN
-- ========================================

function UI.RefreshAutomationButton()

    local button = UI.automationButton

    if not button then
        return
    end

    local ready =
        RMS.RaidIntegrationRuntime
        and RMS.RaidIntegrationRuntime.ready

    button:SetHidden(not ready)

    if not ready then
        return
    end

    local enabled = RMS.IsAutomationEnabled()
    local settings = RMS.AutomationSettings
    local texturePath

    if enabled then
        texturePath = settings.textureOn
    else
        texturePath = settings.textureOff
    end

    if button.currentTexture ~= texturePath then

        button.powerTexture:SetTexture(texturePath)

        button.currentTexture = texturePath

    end

    button.powerTexture:SetColor(1, 1, 1, 1)

    if button.isHovered then
        button.powerTexture:SetAlpha(1)
    else
        button.powerTexture:SetAlpha(0.95)
    end

    UpdateStatusRing(button, enabled)

end

-- ========================================
-- DRACHENBUTTON ERSTELLEN
-- ========================================

function UI.CreateAutomationButton()

    if UI.automationButton then
        return
    end

    if not UI.window or not UI.raidDropdown then
        return
    end

    local settings = RMS.AutomationSettings

    local button = WM:CreateControl(
        "RMSAutomationButton",
        UI.window,
        CT_BUTTON
    )

    button:SetDimensions(
        settings.buttonSize,
        settings.buttonSize
    )

    button:SetAnchor(
        LEFT,
        UI.raidDropdown,
        RIGHT,
        settings.buttonSpacing,
        0
    )

    button:SetMouseEnabled(true)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(75)

    button.isHovered = false

    -- ====================================
    -- DRACHENTEXTUR
    -- ====================================

    local texture = WM:CreateControl(
        "RMSAutomationPowerTexture",
        button,
        CT_TEXTURE
    )

    texture:SetAnchor(
        TOPLEFT,
        button,
        TOPLEFT,
        4,
        4
    )

    texture:SetAnchor(
        BOTTOMRIGHT,
        button,
        BOTTOMRIGHT,
        -4,
        -4
    )

    texture:SetDrawLayer(DL_OVERLAY)
    texture:SetDrawLevel(77)
    texture:SetMouseEnabled(false)
    texture:SetTextureCoords(0, 1, 0, 1)
    texture:SetColor(1, 1, 1, 1)

    button.powerTexture = texture
    button.currentTexture = nil

    -- ====================================
    -- SICHTBARER STATUSRAHMEN
    -- ====================================

    CreateStatusRing(button)

    UI.automationButton = button

    -- ====================================
    -- MAUSBERUEHRUNG
    -- ====================================

    button:SetHandler(
        "OnMouseEnter",
        function(self)

            self.isHovered = true

            UI.RefreshAutomationButton()

            ShowAutomationTooltip(self)

        end
    )

    button:SetHandler(
        "OnMouseExit",
        function(self)

            self.isHovered = false

            UI.RefreshAutomationButton()

            HideAutomationTooltip()

        end
    )

    -- ====================================
    -- LINKSKLICK
    -- ====================================

    button:SetHandler(
        "OnClicked",
        function(self, mouseButton)

            if mouseButton
                and mouseButton
                    ~= MOUSE_BUTTON_INDEX_LEFT then

                return

            end

            local success = RMS.ToggleAutomation()

            if not success then

                RMS.ShowStatus(
                    "Automatik konnte nicht umgeschaltet werden.",
                    false
                )

                return

            end

            UI.RefreshAutomationButton()

            HideAutomationTooltip()

            if self.isHovered then
                ShowAutomationTooltip(self)
            end

        end
    )

    UI.RefreshAutomationButton()

end

-- ========================================
-- UI INITIALISIERUNG
-- ========================================

function UI.Initialize(...)

    local result = OriginalInitialize(...)

    UI.CreateAutomationButton()

    return result

end

-- ========================================
-- RAID AUSWAHL AKTUALISIEREN
-- ========================================

function UI.UpdateRaid(...)

    local result = OriginalUpdateRaid(...)

    if not UI.automationButton then
        UI.CreateAutomationButton()
    end

    UI.RefreshAutomationButton()

    return result

end

-- ========================================
-- CHARAKTER AKTIVIERT
-- ========================================

local AUTOMATION_LOAD_NAMESPACE = "RMS_Automation_AddonLoaded"

local function OnAutomationAddonLoaded(_, addonName)
    if addonName ~= RMS.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(AUTOMATION_LOAD_NAMESPACE, EVENT_ADD_ON_LOADED)

    EVENT_MANAGER:RegisterForEvent(
        "RMS_Automation_PlayerActivated",
        EVENT_PLAYER_ACTIVATED,
        function()

            RMS.AutomationRuntime.playerActive = true

            UI.CreateAutomationButton()
            UI.RefreshAutomationButton()

            ScheduleRaidEntrySetup()

        end
    )

    -- ========================================
    -- CHARAKTER DEAKTIVIERT
    -- ========================================

    EVENT_MANAGER:RegisterForEvent(
        "RMS_Automation_PlayerDeactivated",
        EVENT_PLAYER_DEACTIVATED,
        function()

            local runtime = RMS.AutomationRuntime

            runtime.playerActive = false
            -- A new activation is a new entry, including travel back into the same raid.
            runtime.lastZoneId = nil

            runtime.activationId =
                runtime.activationId + 1

            HideAutomationTooltip()

        end
    )
end

EVENT_MANAGER:RegisterForEvent(
    AUTOMATION_LOAD_NAMESPACE,
    EVENT_ADD_ON_LOADED,
    OnAutomationAddonLoaded
)

-- ========================================
-- DATEIENDE
-- ========================================