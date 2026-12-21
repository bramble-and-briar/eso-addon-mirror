local RMS = RobusMatrixschrank

-- ========================================
-- BUFFFOOD ERKENNUNG
-- ========================================

function RMS.IsFoodAbility(abilityId)

    if type(RMS.IsKnownFood) == "function" then

        if RMS.IsKnownFood(abilityId) then
            return true
        end

    end

    -- Sicherheit fuer bereits getestetes Bufffood

    return abilityId == 89957

end

-- ========================================
-- BUFFFOOD WIRKUNG
-- ========================================

function RMS.GetFoodDescription(abilityId)

    if type(GetAbilityDescription) == "function"
        and abilityId then

        local success, description = pcall(
            GetAbilityDescription,
            abilityId
        )

        if success
            and type(description) == "string"
            and description:match("%S") then

            return description

        end

    end

    if abilityId == 89957 then

        return
            "Erhöht das maximale Leben,\n" ..
            "die maximale Ausdauer und\n" ..
            "die Ausdauerregeneration."

    end

    return "Keine Wirkungsbeschreibung verfügbar."

end

-- ========================================
-- AKTIVES BUFFFOOD ERKENNEN
-- ========================================

function RMS.CaptureFood()

    local buffCount = GetNumBuffs("player")
    local currentTime = GetFrameTimeSeconds()

    for index = 1, buffCount do

        local buffName,
              timeStarted,
              timeEnding,
              buffSlot,
              stackCount,
              iconFilename,
              buffType,
              effectType,
              abilityType,
              statusEffectType,
              abilityId = GetUnitBuffInfo(
                  "player",
                  index
              )

        if RMS.IsFoodAbility(abilityId)
            and timeEnding
            and timeEnding > currentTime then

            local cleanName = tostring(
                buffName or ""
            ):gsub("%^[%a]+", "")

            cleanName = cleanName:gsub(
                "^%l",
                string.upper
            )

            return {

                name = cleanName,

                icon = iconFilename or "",

                abilityId = abilityId,

                description =
                    RMS.GetFoodDescription(abilityId),

                duration = math.max(
                    0,
                    timeEnding - timeStarted
                ),

                remaining = math.max(
                    0,
                    timeEnding - currentTime
                ),

                savedAt = GetTimeStamp(),

            }

        end

    end

    return nil

end

-- ========================================
-- BUFFFOOD SPEICHERN
-- ========================================

function RMS.SaveSetupFood(index)

    local setup = RMS.GetSetup(index)

    if not setup then

        RMS.ShowStatus(
            "Ungültiger Speicherplatz.",
            false
        )

        return false

    end

    local success, food = pcall(
        RMS.CaptureFood
    )

    if not success then

        RMS.ShowStatus(
            "Fehler bei der Bufffood-Erkennung.",
            false
        )

        return false

    end

    if not food then

        RMS.ShowStatus(
            "Kein bekanntes Bufffood aktiv.",
            false
        )

        return false

    end

    setup.food = food
    setup.foodSaved = true
    setup.occupied = true

    if RMS.UI and RMS.UI.RefreshMatrix then

        RMS.UI.RefreshMatrix()

    end

    RMS.ShowStatus(
        setup.name ..
        " - " ..
        food.name ..
        " gespeichert!",
        true
    )

    return true

end

-- ========================================
-- GESPEICHERTES BUFFFOOD ABRUFEN
-- ========================================

function RMS.GetSetupFood(index)

    local setup = RMS.GetSetup(index)

    if not setup then
        return nil
    end

    if type(setup.food) ~= "table" then
        return nil
    end

    if not setup.food.name then
        return nil
    end

    return setup.food

end

-- ========================================
-- ZEIT FORMATIEREN
-- ========================================

function RMS.FormatFoodDuration(seconds)

    seconds = math.max(
        0,
        math.floor(tonumber(seconds) or 0)
    )

    local hours = math.floor(
        seconds / 3600
    )

    local minutes = math.floor(
        (seconds % 3600) / 60
    )

    local remainingSeconds = seconds % 60

    return string.format(
        "%02d:%02d:%02d",
        hours,
        minutes,
        remainingSeconds
    )

end

-- ========================================
-- WIRKUNGSBESCHREIBUNG ABRUFEN
-- ========================================

function RMS.GetSetupFoodDescription(index)

    local food = RMS.GetSetupFood(index)

    if not food then
        return ""
    end

    if type(food.description) == "string"
        and food.description:match("%S") then

        return food.description

    end

    return RMS.GetFoodDescription(
        food.abilityId
    )

end

-- ========================================
-- STANDARD TOOLTIP ALS ERSATZ
-- ========================================

function RMS.GetFoodTooltipText(index)

    local food = RMS.GetSetupFood(index)

    if not food then

        return
            "Bufffood\n" ..
            "Noch nicht gespeichert\n\n" ..
            "|c33FF33SHIFT + Linksklick: Speichern|r"

    end

    return table.concat({

        "|cFFD700GESPEICHERTES BUFFFOOD|r",

        "",

        "|cFFFFFF" .. food.name .. "|r",

        "",

        "|cFFD700WIRKUNG|r",

        "|c33FF33" ..
        RMS.GetSetupFoodDescription(index) ..
        "|r",

        "",

        "Gesamtdauer: " ..
        RMS.FormatFoodDuration(food.duration),

        "Restlaufzeit beim Speichern: " ..
        RMS.FormatFoodDuration(food.remaining),

        "",

        "|c33FF33SHIFT + Linksklick: Speichern|r",

    }, "\n")

end

-- ========================================
-- BUFFFOOD TOOLTIP ZEILEN
-- ========================================

function RMS.GetFoodTooltipRows(index)

    local rows = {}
    local food = RMS.GetSetupFood(index)

    local function AddRow(text, heading, spacing)

        table.insert(rows, {

            text = text,

            heading = heading or false,

            spacing = spacing or 0,

        })

    end

    AddRow(
        "|cFFD700GESPEICHERTES BUFFFOOD|r",
        true
    )

    if not food then

        AddRow(
            "|cAAAAAANoch nicht gespeichert|r",
            false,
            8
        )

        AddRow(
            "|c33FF33SHIFT + Linksklick: Speichern|r",
            false,
            10
        )

        return rows

    end

    local hasIcon =
        type(food.icon) == "string"
        and food.icon ~= ""

    AddRow(
        "|cFFFFFF" .. food.name .. "|r",
        true,
        hasIcon and 52 or 8
    )

    AddRow(
        "|cFFD700WIRKUNG|r",
        true,
        12
    )

    local description =
        RMS.GetSetupFoodDescription(index)

    for line in description:gmatch("[^\r\n]+") do

        AddRow(
            "|c33FF33" .. line .. "|r"
        )

    end

    AddRow(
        "|cFFD700DAUER|r",
        true,
        12
    )

    AddRow(
        "|cCCCCCCGesamtdauer:|r " ..
        RMS.FormatFoodDuration(food.duration)
    )

    AddRow(
        "|cCCCCCCRestlaufzeit beim Speichern:|r"
    )

    AddRow(
        "|cFFFFFF" ..
        RMS.FormatFoodDuration(food.remaining) ..
        "|r"
    )

    AddRow(
        "|c33FF33SHIFT + Linksklick: Speichern|r",
        false,
        12
    )

    return rows

end

-- ========================================
-- ORIGINALES BUFFFOOD SYMBOL
-- ========================================

function RMS.CreateFoodTooltipIcon()

    local UI = RMS.UI

    if UI.foodTooltipIcon then
        return UI.foodTooltipIcon
    end

    local icon = WINDOW_MANAGER:CreateControl(
        "RMSFoodTooltipIcon",
        UI.equipmentTooltip,
        CT_TEXTURE
    )

    icon:SetDimensions(44, 44)
    icon:SetColor(1, 1, 1, 1)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(103)
    icon:SetMouseEnabled(false)
    icon:SetHidden(true)

    UI.foodTooltipIcon = icon

    return icon

end

-- ========================================
-- SEITLICHES BUFFFOOD FENSTER
-- ========================================

function RMS.ShowFoodTooltip(control, index)

    local UI = RMS.UI

    UI.HideTooltip()

    if not UI.CreateEquipmentTooltip
        or not UI.LayoutEquipmentTooltip
        or not UI.PositionEquipmentTooltip then

        UI.ShowTooltip(
            control,
            RMS.GetFoodTooltipText(index)
        )

        return

    end

    if not UI.equipmentTooltip then

        UI.CreateEquipmentTooltip()

    end

    local tooltip = UI.equipmentTooltip
    local settings = UI.equipmentTooltipSettings
    local food = RMS.GetSetupFood(index)
    local rows = RMS.GetFoodTooltipRows(index)

    local screenWidth = GuiRoot:GetWidth()
    local screenHeight = GuiRoot:GetHeight()

    local width = math.min(
        settings.width,
        screenWidth - 20
    )

    local rightSpace =
        GuiRoot:GetRight() -
        UI.window:GetRight()

    local leftSpace =
        UI.window:GetLeft() -
        GuiRoot:GetLeft()

    local sideSpace = math.max(
        rightSpace,
        leftSpace
    )

    if sideSpace >= 300 then

        width = math.min(
            width,
            sideSpace - settings.gap - 5
        )

    end

    tooltip:SetWidth(width)

    local fontSize = settings.fontSize

    local height = UI.LayoutEquipmentTooltip(
        rows,
        width,
        fontSize
    )

    while height > screenHeight - 20
        and fontSize > settings.minimumFontSize do

        fontSize = fontSize - 1

        height = UI.LayoutEquipmentTooltip(
            rows,
            width,
            fontSize
        )

    end

    -- Wirkungsbeschreibung vollstaendig anzeigen

    local y = settings.padding

    for rowIndex, row in ipairs(rows) do

        local label =
            UI.equipmentTooltipLines[rowIndex]

        y = y + row.spacing

        label:ClearAnchors()

        label:SetAnchor(
            TOPLEFT,
            tooltip,
            TOPLEFT,
            settings.padding,
            y
        )

        if label.SetWrapMode then

            label:SetWrapMode(
                TEXT_WRAP_MODE_TRUNCATE
            )

        end

        label:SetHeight(500)

        local textHeight = label:GetTextHeight()

        local lineHeight = math.max(
            fontSize + 4,
            textHeight
        )

        label:SetHeight(lineHeight)

        y = y +
            lineHeight +
            settings.lineSpacing

    end

    height = y + settings.padding

    -- Originales Bufffood Symbol anzeigen

    if food
        and type(food.icon) == "string"
        and food.icon ~= "" then

        local icon = RMS.CreateFoodTooltipIcon()

        icon:ClearAnchors()

        icon:SetAnchor(
            TOPLEFT,
            UI.equipmentTooltipLines[1],
            BOTTOMLEFT,
            0,
            5
        )

        icon:SetTexture(food.icon)
        icon:SetHidden(false)

    end

    tooltip:SetHeight(height)

    UI.PositionEquipmentTooltip(control)

    tooltip:SetHidden(false)

end

-- ========================================
-- UI ERWEITERUNG INSTALLIEREN
-- ========================================

function RMS.InstallFoodTooltip()

    local UI = RMS.UI

    if not UI then
        return
    end

    if UI.foodTooltipInstalled then
        return
    end

    local originalShowCategoryTooltip =
        UI.ShowCategoryTooltip

    local originalHideTooltip =
        UI.HideTooltip

    local originalCreateStatusLabel =
        UI.CreateStatusLabel

    -- Bufffood Tooltip umleiten

    function UI.ShowCategoryTooltip(slot)

        if slot.functionData
            and slot.functionData.key == "food" then

            RMS.ShowFoodTooltip(
                slot,
                slot.setupIndex
            )

            return

        end

        return originalShowCategoryTooltip(slot)

    end

    -- Bufffood Symbol wieder ausblenden

    function UI.HideTooltip()

        if UI.foodTooltipIcon then

            UI.foodTooltipIcon:SetHidden(true)

        end

        originalHideTooltip()

    end

    -- Statusmeldung weiter nach unten verschieben

    function UI.CreateStatusLabel(window)

        originalCreateStatusLabel(window)

        local label = UI.statusLabel

        if not label then
            return
        end

        label:ClearAnchors()

        label:SetAnchor(
            BOTTOMLEFT,
            window,
            BOTTOMLEFT,
            85,
            -145
        )

        label:SetAnchor(
            BOTTOMRIGHT,
            window,
            BOTTOMRIGHT,
            -125,
            -125
        )

    end

    UI.foodTooltipInstalled = true

end

-- ========================================
-- ERWEITERUNG BEIM ADDONSTART LADEN
-- ========================================

local originalInitialize = RMS.Initialize

function RMS.Initialize(...)

    RMS.InstallFoodTooltip()

    return originalInitialize(...)

end

-- ========================================
-- DATEIENDE
-- ========================================