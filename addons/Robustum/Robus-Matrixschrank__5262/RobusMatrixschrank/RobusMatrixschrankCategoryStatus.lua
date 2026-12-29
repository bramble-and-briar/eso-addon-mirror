local RMS = RobusMatrixschrank
local UI = RMS.UI

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.3.5.2
-- DYNAMISCHER KATEGORIESTATUS
-- ========================================

RMS.CategoryStatusSettings = {

    enabled = true,

    updateInterval = 500,

    green = {
        0.10, 1.00, 0.10, 1.00,
    },

    red = {
        1.00, 0.15, 0.15, 1.00,
    },

}

RMS.CategoryStatusRuntime = {

    running = false,

    playerActive = false,

    lastError = nil,

}

local EVENT_NAMESPACE =
    "RobusMatrixschrankCategoryStatus"

local OriginalUpdateFunctionColor =
    UI.UpdateFunctionColor

local OriginalToggle =
    UI.Toggle

local OriginalRefreshMatrix =
    UI.RefreshMatrix

-- ========================================
-- API SICHER LESEN
-- ========================================

local function SafeRead(functionName, ...)

    local callback = _G[functionName]

    if type(callback) ~= "function" then
        return nil
    end

    if type(IsPrivateFunction) == "function" then

        local success, private = pcall(
            IsPrivateFunction,
            functionName
        )

        if not success or private then
            return nil
        end

    end

    if type(IsProtectedFunction) == "function" then

        local success, protected = pcall(
            IsProtectedFunction,
            functionName
        )

        if not success or protected then
            return nil
        end

    end

    local success, result = pcall(
        callback,
        ...
    )

    if not success then
        return nil
    end

    return result

end

-- ========================================
-- ID VALIDIEREN
-- ========================================

local function ValidId(value)

    local id = tonumber(value)

    if id == nil
        or id < 0
        or id ~= math.floor(id) then

        return nil

    end

    return id

end

-- ========================================
-- AKTUELLE CHAMPIONPUNKTE LESEN
-- ========================================

local function CaptureCurrentChampion()

    if HOTBAR_CATEGORY_CHAMPION == nil then
        return nil
    end

    local current = {}

    for slotIndex = 1, 12 do

        local skillId = ValidId(

            SafeRead(

                "GetSlotBoundId",

                slotIndex,

                HOTBAR_CATEGORY_CHAMPION

            )

        )

        if skillId == nil then
            return nil
        end

        current[slotIndex] = skillId

    end

    return current

end

-- ========================================
-- CHAMPIONPUNKTE VERGLEICHEN
-- ========================================

local function ChampionMatches(setup, current)

    if type(setup) ~= "table"
        or setup.championSaved ~= true then

        return false

    end

    if type(setup.champion) ~= "table"
        or type(setup.champion.slots) ~= "table"
        or type(current) ~= "table" then

        return false

    end

    for slotIndex = 1, 12 do

        local savedSlot =
            setup.champion.slots[slotIndex]

        if type(savedSlot) ~= "table" then
            return false
        end

        local savedId

        if savedSlot.empty == true then

            savedId = 0

        else

            savedId = ValidId(

                savedSlot.skillId
                or savedSlot.championSkillId
                or savedSlot.id
                or savedSlot.abilityId

            )

        end

        if savedId == nil
            or current[slotIndex] ~= savedId then

            return false

        end

    end

    return true

end

-- ========================================
-- AKTUELLE AUSRUESTUNG LESEN
-- ========================================

local function CaptureCurrentEquipment()

    if BAG_WORN == nil
        or type(RMS.equipmentSlots) ~= "table"
        or #RMS.equipmentSlots == 0 then

        return nil

    end

    local current = {}

    for _, slotData in ipairs(
        RMS.equipmentSlots
    ) do

        local itemLink = SafeRead(

            "GetItemLink",

            BAG_WORN,

            slotData.slot

        )

        if type(itemLink) ~= "string" then
            return nil
        end

        if itemLink == "" then

            current[slotData.key] = {

                empty = true,

                uniqueId = "",

            }

        else

            local uniqueId = SafeRead(

                "GetItemUniqueId",

                BAG_WORN,

                slotData.slot

            )

            if uniqueId == nil then
                return nil
            end

            local idString = SafeRead(

                "Id64ToString",

                uniqueId

            )

            if type(idString) ~= "string"
                or idString == ""
                or idString == "0" then

                return nil

            end

            current[slotData.key] = {

                empty = false,

                uniqueId = idString,

            }

        end

    end

    return current

end

-- ========================================
-- AUSRUESTUNG VERGLEICHEN
-- ========================================

local function EquipmentMatches(setup, current)

    if type(setup) ~= "table"
        or setup.equipmentSaved ~= true then

        return false

    end

    if type(setup.equipment) ~= "table"
        or type(current) ~= "table"
        or type(RMS.equipmentSlots) ~= "table"
        or #RMS.equipmentSlots == 0 then

        return false

    end

    for _, slotData in ipairs(
        RMS.equipmentSlots
    ) do

        local savedItem =
            setup.equipment[slotData.key]

        local currentItem =
            current[slotData.key]

        if type(savedItem) ~= "table"
            or type(currentItem) ~= "table"
            or type(savedItem.empty) ~= "boolean" then

            return false

        end

        if savedItem.empty ~= currentItem.empty then
            return false
        end

        if not savedItem.empty then

            if type(savedItem.uniqueId) ~= "string"
                or savedItem.uniqueId == ""
                or savedItem.uniqueId == "0"
                or savedItem.uniqueId
                    ~= currentItem.uniqueId then

                return false

            end

        end

    end

    return true

end

-- ========================================
-- AKTUELLE WAFFENLEISTE LESEN
-- ========================================

local function CaptureCurrentSkillBar(category)

    if category == nil then
        return nil
    end

    local current = {}

    for column = 1, 6 do

        local slotIndex = column + 2

        local abilityId = ValidId(

            SafeRead(

                "GetSlotBoundId",

                slotIndex,

                category

            )

        )

        if abilityId == nil then
            return nil
        end

        local actionType = 0

        if abilityId > 0 then

            actionType = SafeRead(

                "GetSlotType",

                slotIndex,

                category

            )

            if type(actionType) ~= "number" then
                return nil
            end

        end

        current[column] = {

            id = abilityId,

            actionType = actionType,

        }

    end

    return current

end

-- ========================================
-- BEIDE WAFFENLEISTEN LESEN
-- ========================================

local function CaptureCurrentSkills()

    local frontBar = CaptureCurrentSkillBar(

        HOTBAR_CATEGORY_PRIMARY

    )

    local backBar = CaptureCurrentSkillBar(

        HOTBAR_CATEGORY_BACKUP

    )

    if not frontBar or not backBar then
        return nil
    end

    return {

        frontBar = frontBar,

        backBar = backBar,

    }

end

-- ========================================
-- EINZELNE WAFFENLEISTE VERGLEICHEN
-- ========================================

local function SkillBarMatches(
    savedBar,
    savedData,
    currentBar
)

    if type(savedBar) ~= "table"
        or type(currentBar) ~= "table" then

        return false

    end

    for column = 1, 6 do

        local savedId =
            ValidId(savedBar[column])

        local currentSlot =
            currentBar[column]

        if savedId == nil
            or type(currentSlot) ~= "table"
            or savedId ~= currentSlot.id then

            return false

        end

        if savedId > 0 then

            local data =
                type(savedData) == "table"
                and savedData[column]
                or nil

            if type(data) == "table" then

                local actionType =
                    tonumber(data.actionType) or 0

                if actionType > 0
                    and currentSlot.actionType
                        ~= actionType then

                    return false

                end

            end

        end

    end

    return true

end

-- ========================================
-- BEIDE WAFFENLEISTEN VERGLEICHEN
-- ========================================

local function SkillsMatch(setup, current)

    if type(setup) ~= "table"
        or setup.skillsSaved ~= true
        or type(current) ~= "table" then

        return false

    end

    local frontMatches = SkillBarMatches(

        setup.frontBar,

        setup.frontBarData,

        current.frontBar

    )

    local backMatches = SkillBarMatches(

        setup.backBar,

        setup.backBarData,

        current.backBar

    )

    return frontMatches and backMatches

end

-- ========================================
-- AKTIVES BUFFFOOD LESEN
-- ========================================

local function CaptureCurrentFood()

    if type(RMS.GetActiveFoodBuff)
        ~= "function" then

        return nil

    end

    local success, food, readable = pcall(

        RMS.GetActiveFoodBuff

    )

    if not success
        or readable ~= true
        or type(food) ~= "table" then

        return nil

    end

    local abilityId =
        ValidId(food.abilityId)

    local remaining =
        tonumber(food.remaining)

    if not abilityId
        or abilityId <= 0
        or not remaining
        or remaining <= 0 then

        return nil

    end

    local observed = RMS.GetObservedActiveFoodItem(food)
    return {

        abilityId = abilityId,
        itemId = observed and observed.itemId,

        remaining = remaining,

    }

end

-- ========================================
-- BUFFFOOD VERGLEICHEN
-- ========================================

local function FoodMatches(setup, current)

    if type(setup) ~= "table"
        or type(setup.food) ~= "table"
        or type(current) ~= "table" then

        return false

    end

    local savedId =
        ValidId(setup.food.abilityId)

    if not savedId or savedId <= 0 then
        return false
    end

    return current.abilityId == savedId
        and type(current.itemId) == "number"
        and current.itemId == setup.food.itemId
        and current.remaining > 0

end

-- ========================================
-- SICHERE ZUSTANDSERFASSUNG
-- ========================================

local function CaptureSafely(callback)

    local success, result = pcall(callback)

    if not success then
        return nil
    end

    return result

end

-- ========================================
-- GESAMTEN CHARAKTERZUSTAND ERFASSEN
-- ========================================

function RMS.CaptureCategoryStatus()

    return {

        champion = CaptureSafely(
            CaptureCurrentChampion
        ),

        equipment = CaptureSafely(
            CaptureCurrentEquipment
        ),

        skills = CaptureSafely(
            CaptureCurrentSkills
        ),

        food = CaptureSafely(
            CaptureCurrentFood
        ),

    }

end

-- ========================================
-- KATEGORIESTATUS ABRUFEN
-- ========================================

function RMS.IsSetupCategoryMatching(
    setup,
    category,
    snapshot
)

    if type(snapshot) ~= "table" then
        return false
    end

    if category == "champion" then

        return ChampionMatches(

            setup,

            snapshot.champion

        )

    elseif category == "equipment" then

        return EquipmentMatches(

            setup,

            snapshot.equipment

        )

    elseif category == "skills" then

        return SkillsMatch(

            RMS.GetEffectiveSkillSetup(setup),

            snapshot.skills

        )

    elseif category == "food" then

        return FoodMatches(

            setup,

            snapshot.food

        )

    end

    return false

end

-- ========================================
-- ORIGINAL KATEGORIEANORDNUNG
-- ========================================

local CATEGORY_LAYOUT = {

    [1] = {

        [7] = "food",

        [8] = "equipment",

    },

    [2] = {

        [7] = "skills",

        [8] = "champion",

    },

}

-- ========================================
-- ROTE UND GRUENE SYMBOLE
-- ========================================

function UI.UpdateFunctionColor(slot)

    if not slot
        or not slot.functionData then

        return

    end

    if not RMS.CategoryStatusSettings.enabled then

        return OriginalUpdateFunctionColor(slot)

    end

    local color

    if slot.categoryMatches == true then

        color =
            RMS.CategoryStatusSettings.green

    else

        color =
            RMS.CategoryStatusSettings.red

    end

    -- Originales Symbol einfaerben

    if slot.icon then

        slot.icon:SetColor(unpack(color))

    end

    -- Rahmen einfaerben

    if slot.SetEdgeColor then

        slot:SetEdgeColor(unpack(color))

    elseif slot.border
        and slot.border.SetEdgeColor then

        slot.border:SetEdgeColor(unpack(color))

    end

    -- Dezenter farbiger Hintergrund

    local background = 0.045

    if slot.hovered then

        background = 0.12

    end

    local r = color[1] * background
    local g = color[2] * background
    local b = color[3] * background

    if slot.SetCenterColor then

        slot:SetCenterColor(r, g, b, 1)

    elseif slot.border
        and slot.border.SetCenterColor then

        slot.border:SetCenterColor(r, g, b, 1)

    end

end

-- ========================================
-- SICHTBARE KATEGORIEN AKTUALISIEREN
-- ========================================

function UI.RefreshCategoryStatus()

    if not RMS.CategoryStatusSettings.enabled
        or not RMS.CategoryStatusRuntime.playerActive
        or not UI.window
        or UI.window:IsHidden()
        or type(UI.cards) ~= "table" then

        return

    end

    local snapshot =
        RMS.CaptureCategoryStatus()

    for index, card in ipairs(UI.cards) do

        if not card:IsHidden()
            and type(card.slots) == "table" then

            local setup =
                RMS.GetSetup(index)

            for row = 1, 2 do

                local slots = card.slots[row]

                if slots then

                    for column = 7, 8 do

                        local slot = slots[column]

                        if slot
                            and slot.functionData then

                            local category =
                                CATEGORY_LAYOUT[row][column]

                            local success, matches = pcall(

                                RMS.IsSetupCategoryMatching,

                                setup,

                                category,

                                snapshot

                            )

                            slot.categoryMatches =

                                success
                                and matches == true

                            UI.UpdateFunctionColor(slot)

                        end

                    end

                end

            end

        end

    end

end

-- ========================================
-- FEHLERSCHUTZ
-- ========================================

local function RunCategoryStatusUpdate()

    local success, errorMessage = pcall(

        UI.RefreshCategoryStatus

    )

    if not success then

        RMS.CategoryStatusRuntime.lastError =
            tostring(errorMessage)

        -- Bei Fehlern niemals einen alten
        -- gruenen Status stehen lassen.

        if type(UI.cards) == "table" then

            for _, card in ipairs(UI.cards) do

                if type(card.slots) == "table" then

                    for row = 1, 2 do

                        local slots = card.slots[row]

                        if slots then

                            for column = 7, 8 do

                                local slot = slots[column]

                                if slot
                                    and slot.functionData then

                                    slot.categoryMatches = false

                                    pcall(
                                        UI.UpdateFunctionColor,
                                        slot
                                    )

                                end

                            end

                        end

                    end

                end

            end

        end

    else

        RMS.CategoryStatusRuntime.lastError = nil

    end

end

-- ========================================
-- LIVE UEBERWACHUNG STOPPEN
-- ========================================

function UI.StopCategoryStatusMonitoring()

    EVENT_MANAGER:UnregisterForUpdate(

        EVENT_NAMESPACE

    )

    RMS.CategoryStatusRuntime.running = false

end

-- ========================================
-- LIVE UEBERWACHUNG STARTEN
-- ========================================

function UI.StartCategoryStatusMonitoring()

    UI.StopCategoryStatusMonitoring()

    if not RMS.CategoryStatusSettings.enabled
        or not RMS.CategoryStatusRuntime.playerActive
        or not UI.window
        or UI.window:IsHidden() then

        return

    end

    RMS.CategoryStatusRuntime.running = true

    RunCategoryStatusUpdate()

    EVENT_MANAGER:RegisterForUpdate(

        EVENT_NAMESPACE,

        RMS.CategoryStatusSettings.updateInterval,

        function()

            if not RMS.CategoryStatusRuntime.playerActive
                or not UI.window
                or UI.window:IsHidden() then

                UI.StopCategoryStatusMonitoring()

                return

            end

            RunCategoryStatusUpdate()

        end

    )

end

-- ========================================
-- MATRIX AKTUALISIERUNG ERWEITERN
-- ========================================

function UI.RefreshMatrix(...)

    local result =
        OriginalRefreshMatrix(...)

    RunCategoryStatusUpdate()

    return result

end

-- ========================================
-- FENSTER OEFFNEN UND SCHLIESSEN
-- ========================================

function UI.Toggle(...)

    local result =
        OriginalToggle(...)

    if UI.window
        and not UI.window:IsHidden() then

        UI.StartCategoryStatusMonitoring()

    else

        UI.StopCategoryStatusMonitoring()

    end

    return result

end

-- ========================================
-- SPIELER AKTIVIERT
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_CategoryStatus_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_CategoryStatus_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            RMS.CategoryStatusRuntime.playerActive = true

            if UI.window
                and not UI.window:IsHidden() then

                UI.StartCategoryStatusMonitoring()

            end

        end

    )
end)

-- ========================================
-- SPIELER DEAKTIVIERT
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_CategoryStatus_AddonLoaded_2", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_CategoryStatus_AddonLoaded_2", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_DEACTIVATED,

        function()

            RMS.CategoryStatusRuntime.playerActive = false

            UI.StopCategoryStatusMonitoring()

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================