local RMS = RobusMatrixschrank
RMS.UI = {}

local UI = RMS.UI
local Theme = RMS.Theme
local WM = WINDOW_MANAGER

-- ========================================
-- MATRIX-EINSTELLUNGEN
-- ========================================

UI.matrix = {
    columns = 2,
    slotsPerRow = 8,
    slotRows = 2,
    cardSpacing = 16,
    slotSpacing = 3,
    groupSpacing = 7,
    headerHeight = 32,
    padding = 5,
}

UI.cards = {}
UI.scrollOffset = 0
UI.statusDuration = 5000

UI.equipmentTooltipSettings = {
    width = 380,
    padding = 10,
    gap = 8,
    lineSpacing = 2,
    fontSize = 16,
    minimumFontSize = 12,
}

UI.equipmentTooltipLines = {}

-- ========================================
-- FUNKTIONSSYMBOLE
-- ========================================

local texturePath = Theme.texturePath

UI.functions = {
    [1] = {
        [7] = {
            key = "food",
            name = "Bufffood",
            texture = texturePath .. "Food.dds",
        },
        [8] = {
            key = "equipment",
            name = "Ausrüstung",
            texture = texturePath .. "Equipment.dds",
        },
    },
    [2] = {
        [7] = {
            key = "skills",
            name = "Waffenleisten",
            texture = texturePath .. "Skills.dds",
        },
        [8] = {
            key = "champion",
            name = "Championpunkte",
            texture = texturePath .. "Champion.dds",
        },
    },
}

-- ========================================
-- STATUSMELDUNGEN
-- ========================================

function UI.HideStatus()

    EVENT_MANAGER:UnregisterForUpdate("RMSStatusUpdate")

    if UI.statusLabel then
        UI.statusLabel:SetHidden(true)
    end

end

function UI.ShowStatus(text, success)

    if not UI.statusLabel then
        return
    end

    EVENT_MANAGER:UnregisterForUpdate("RMSStatusUpdate")

    UI.statusLabel:SetText(RMS.TranslateDisplay(tostring(text)))

    if success then
        UI.statusLabel:SetColor(0.2, 1, 0.2, 1)
    else
        UI.statusLabel:SetColor(1, 0.2, 0.2, 1)
    end

    UI.statusLabel:SetHidden(false)

    EVENT_MANAGER:RegisterForUpdate(
        "RMSStatusUpdate",
        UI.statusDuration,
        function()
            UI.HideStatus()
        end
    )

end

function UI.CreateStatusLabel(window)

    local label = WM:CreateControl(
        "RMSStatusLabel", window, CT_LABEL
    )

    label:SetAnchor(
        BOTTOMLEFT, window, BOTTOMLEFT, 85, -170
    )

    label:SetAnchor(
        BOTTOMRIGHT, window, BOTTOMRIGHT, -125, -150
    )

    label:SetFont("$(BOLD_FONT)|15|soft-shadow-thick")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(40)
    label:SetMouseEnabled(false)
    label:SetText("")
    label:SetHidden(true)

    UI.statusLabel = label

end

-- ========================================
-- RAID-VERWALTUNG
-- ========================================

function UI.UpdateRaid()

    UI.raidLabel:SetText(RMS.GetSelectedRaid())
    UI.RefreshMatrix()

end

function UI.ChangeRaid(direction)

    local index = RMS.savedVariables.selectedRaid + direction

    if index < 1 then
        index = #RMS.raids
    elseif index > #RMS.raids then
        index = 1
    end

    RMS.savedVariables.selectedRaid = index

    UI.HideTooltip()
    UI.HideStatus()
    UI.UpdateRaid()

    if UI.scrollContent then
        UI.SetScroll(0)
    end

end

-- ========================================
-- ORIGINALER FANTASY-RAHMEN
-- ========================================

function UI.CreateFrameTexture(name, parent, texture)

    local control = WM:CreateControl(
        name, parent, CT_TEXTURE
    )

    control:SetTexture(texture)
    control:SetColor(1, 1, 1, 1)
    control:SetDrawLayer(DL_OVERLAY)
    control:SetDrawLevel(5)
    control:SetMouseEnabled(false)

    return control

end

function UI.UpdateFrameLayout()

    if not UI.window or not UI.frame then
        return
    end

    local scale = UI.window:GetWidth() / Theme.window.width
    local sideWidth = Theme.frame.sideWidth * scale

    UI.frame.left:SetWidth(sideWidth)
    UI.frame.right:SetWidth(sideWidth)

end

function UI.CreateDynamicFrame(window)

    local top = UI.CreateFrameTexture(
        "RMSFrameTop", window, Theme.textures.frameTop
    )

    top:SetHeight(Theme.frame.topHeight)
    top:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    top:SetAnchor(TOPRIGHT, window, TOPRIGHT, 0, 0)

    local bottom = UI.CreateFrameTexture(
        "RMSFrameBottom", window, Theme.textures.frameBottom
    )

    bottom:SetHeight(Theme.frame.bottomHeight)
    bottom:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 0, 0)
    bottom:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, 0, 0)

    local left = UI.CreateFrameTexture(
        "RMSFrameLeft", window, Theme.textures.frameLeft
    )

    left:SetWidth(Theme.frame.sideWidth)
    left:SetAnchor(TOPLEFT, top, BOTTOMLEFT, 0, 0)
    left:SetAnchor(BOTTOMLEFT, bottom, TOPLEFT, 0, 0)

    local right = UI.CreateFrameTexture(
        "RMSFrameRight", window, Theme.textures.frameRight
    )

    right:SetWidth(Theme.frame.sideWidth)
    right:SetAnchor(TOPRIGHT, top, BOTTOMRIGHT, 0, 0)
    right:SetAnchor(BOTTOMRIGHT, bottom, TOPRIGHT, 0, 0)

    UI.frame = {
        top = top,
        bottom = bottom,
        left = left,
        right = right,
    }

    UI.UpdateFrameLayout()

end

-- ========================================
-- TOOLTIPS AUSBLENDEN
-- ========================================

function UI.HideTooltip()

    ClearTooltip(InformationTooltip)

    if UI.equipmentTooltip then
        UI.equipmentTooltip:SetHidden(true)
    end

end

function UI.ShowTooltip(control, text)

    UI.HideTooltip()

    InitializeTooltip(
        InformationTooltip,
        control,
        TOP,
        0,
        5,
        BOTTOM
    )

    SetTooltipText(InformationTooltip, RMS.TranslateDisplay(text))

end

-- ========================================
-- ESO-NAMENSZUSAETZE ENTFERNEN
-- ========================================

function UI.CleanItemName(name)

    if type(name) ~= "string" then
        return ""
    end

    name = name:gsub("%^[%a]+", "")

    return name

end

-- ========================================
-- AUSRUESTUNGSQUALITAET
-- ========================================

function UI.GetEquipmentQualityColor(quality)

    local colors = {
        [0] = "999999",
        [1] = "FFFFFF",
        [2] = "2DC50E",
        [3] = "3A92FF",
        [4] = "A02EF7",
        [5] = "E6C600",
    }

    return colors[quality] or "FFFFFF"

end

-- ========================================
-- EIGENES AUSRUESTUNGSFENSTER
-- ========================================

function UI.CreateEquipmentTooltip()

    local settings = UI.equipmentTooltipSettings

    local tooltip = WM:CreateTopLevelWindow(
        "RMSEquipmentTooltip"
    )

    tooltip:SetDimensions(settings.width, 500)
    tooltip:SetDrawTier(DT_HIGH)
    tooltip:SetDrawLayer(DL_OVERLAY)
    tooltip:SetDrawLevel(100)
    tooltip:SetMouseEnabled(false)
    tooltip:SetClampedToScreen(true)
    tooltip:SetHidden(true)

    local background = WM:CreateControl(
        "RMSEquipmentTooltipBackground",
        tooltip,
        CT_BACKDROP
    )

    background:SetAnchorFill(tooltip)
    background:SetCenterColor(0.015, 0.015, 0.015, 0.98)
    background:SetEdgeColor(0.75, 0.75, 0.75, 1)
    background:SetEdgeTexture(nil, 1, 1, 1)
    background:SetDrawLayer(DL_OVERLAY)
    background:SetDrawLevel(101)
    background:SetMouseEnabled(false)

    UI.equipmentTooltip = tooltip
    UI.equipmentTooltipBackground = background

end

-- ========================================
-- EINZELNE TOOLTIP-TEXTFELDER
-- ========================================

function UI.GetEquipmentTooltipLine(index)

    local label = UI.equipmentTooltipLines[index]

    if label then
        return label
    end

    label = WM:CreateControl(
        "RMSEquipmentTooltipLine" .. index,
        UI.equipmentTooltip,
        CT_LABEL
    )

    label:SetColor(1, 1, 1, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_TOP)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(102)
    label:SetMouseEnabled(false)
    label:SetHidden(true)

    UI.equipmentTooltipLines[index] = label

    return label

end

function UI.ClearEquipmentTooltipLines()

    for _, label in ipairs(UI.equipmentTooltipLines) do

        label:SetText("")
        label:SetHidden(true)
        label:ClearAnchors()

    end

end

-- ========================================
-- AUSRUESTUNGSDATEN AUFBEREITEN
-- ========================================

function UI.GetEquipmentTooltipRows(index)

    local rows = {}
    local setup = RMS.GetSetup(index)

    local function AddRow(text, heading, spacing)

        table.insert(rows, {
            text = text,
            heading = heading or false,
            spacing = spacing or 0,
        })

    end

    AddRow(
        "|cFFD700GESPEICHERTE AUSRÜSTUNG|r",
        true
    )

    if not setup or not UI.HasCategoryData(
        setup, "equipment"
    ) then

        AddRow("|cAAAAAANoch nicht gespeichert|r")

        AddRow(
            "|c33FF33SHIFT + Linksklick: Speichern|r",
            false,
            5
        )

        return rows

    end

    local equipment = setup.equipment or {}

    AddRow(
        "|c33FF33" ..
        tostring(setup.equipmentItemCount or 0) ..
        " Gegenstände gespeichert|r"
    )

    local function AddItem(key, slotName)

        local item = equipment[key]

        if not item or item.empty then

            AddRow(
                "|c777777" .. slotName .. ": Leer|r"
            )

            return

        end

        local name = UI.CleanItemName(item.name)

        if name == "" then
            name = "Unbekannter Gegenstand"
        end

        local color = UI.GetEquipmentQualityColor(
            item.quality
        )

        AddRow(
            "|cBBBBBB" .. slotName .. ":|r " ..
            "|c" .. color .. name .. "|r"
        )

    end

    -- Ruestung

    AddRow("|cFFD700Rüstung|r", true, 5)

    AddItem("head", "Kopf")
    AddItem("shoulders", "Schulter")
    AddItem("chest", "Brust")
    AddItem("hands", "Hände")
    AddItem("waist", "Taille")
    AddItem("legs", "Beine")
    AddItem("feet", "Füße")

    -- Schmuck

    AddRow("|cFFD700Schmuck|r", true, 5)

    AddItem("neck", "Hals")
    AddItem("ring1", "Ring 1")
    AddItem("ring2", "Ring 2")

    -- Vordere Waffenleiste

    AddRow(
        "|cFFD700Vordere Waffenleiste|r",
        true,
        5
    )

    AddItem("mainHand", "Waffe 1")
    AddItem("offHand", "Waffe 2")

    -- Hintere Waffenleiste

    AddRow(
        "|cFFD700Hintere Waffenleiste|r",
        true,
        5
    )

    AddItem("backupMain", "Waffe 1")
    AddItem("backupOff", "Waffe 2")

    -- Setnamen sammeln

    local sets = {}

    for _, item in pairs(equipment) do

        if type(item) == "table"
            and not item.empty
            and item.setData
            and item.setData.hasSet then

            local setName = UI.CleanItemName(
                item.setData.name
            )

            if setName ~= "" then
                sets[setName] = true
            end

        end

    end

    local setNames = {}

    for setName in pairs(sets) do
        table.insert(setNames, setName)
    end

    table.sort(setNames)

    if #setNames > 0 then

        AddRow(
            "|cFFD700Gespeicherte Sets|r",
            true,
            5
        )

        for _, setName in ipairs(setNames) do

            AddRow(
                "|cFFFFFF" .. setName .. "|r"
            )

        end

    end

    AddRow(
        "|c33FF33SHIFT + Linksklick: Speichern|r",
        false,
        5
    )

    return rows

end

-- ========================================
-- TEXTZEILEN ANORDNEN
-- ========================================

function UI.LayoutEquipmentTooltip(rows, width, fontSize)

    local settings = UI.equipmentTooltipSettings

    UI.ClearEquipmentTooltipLines()

    local y = settings.padding

    local textWidth = width - settings.padding * 2

    for index, row in ipairs(rows) do

        local label = UI.GetEquipmentTooltipLine(index)

        y = y + row.spacing

        label:ClearAnchors()

        label:SetAnchor(
            TOPLEFT,
            UI.equipmentTooltip,
            TOPLEFT,
            settings.padding,
            y
        )

        label:SetWidth(textWidth)

        local font

        if row.heading then

            font =
                "$(BOLD_FONT)|" ..
                fontSize ..
                "|soft-shadow-thick"

        else

            font =
                "$(MEDIUM_FONT)|" ..
                fontSize ..
                "|soft-shadow-thick"

        end

        label:SetFont(font)

        -- Genug Platz fuer mehrzeilige Gegenstandsnamen

        label:SetHeight(150)

        if label.SetWrapMode then
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end

        label:SetText(row.text)
        label:SetHidden(false)

        local textHeight = label:GetTextHeight()

        local textPixelWidth = label:GetTextWidth()

        local minimumHeight = fontSize + 4

        local estimatedLines = math.max(
            1,
            math.ceil(
                textPixelWidth / math.max(1, textWidth)
            )
        )

        local lineHeight = math.max(
            minimumHeight,
            textHeight,
            estimatedLines * minimumHeight
        )

        label:SetHeight(lineHeight)

        y = y + lineHeight + settings.lineSpacing

    end

    return y + settings.padding

end

-- ========================================
-- TOOLTIP SEITLICH POSITIONIEREN
-- ========================================

function UI.PositionEquipmentTooltip(control)

    local tooltip = UI.equipmentTooltip
    local settings = UI.equipmentTooltipSettings

    if not tooltip or not UI.window then
        return
    end

    local screenLeft = GuiRoot:GetLeft()
    local screenRight = GuiRoot:GetRight()
    local screenTop = GuiRoot:GetTop()
    local screenBottom = GuiRoot:GetBottom()

    local windowLeft = UI.window:GetLeft()
    local windowRight = UI.window:GetRight()

    local rightSpace = screenRight - windowRight
    local leftSpace = windowLeft - screenLeft

    local width = tooltip:GetWidth()
    local height = tooltip:GetHeight()

    local x
    local y = control:GetTop()

    if rightSpace >= width + settings.gap then

        x = windowRight + settings.gap

    elseif leftSpace >= width + settings.gap then

        x = windowLeft - width - settings.gap

    elseif rightSpace >= leftSpace then

        x = screenRight - width - 5

    else

        x = screenLeft + 5

    end

    y = math.max(
        screenTop + 5,
        math.min(screenBottom - height - 5, y)
    )

    local mouseX, mouseY = GetUIMousePosition()

    -- Mauszeiger freihalten

    if mouseX >= x
        and mouseX <= x + width
        and mouseY >= y
        and mouseY <= y + height then

        if mouseX + width + settings.gap <= screenRight then

            x = mouseX + settings.gap

        elseif mouseX - width - settings.gap >= screenLeft then

            x = mouseX - width - settings.gap

        end

    end

    x = math.max(
        screenLeft + 5,
        math.min(screenRight - width - 5, x)
    )

    tooltip:ClearAnchors()

    tooltip:SetAnchor(
        TOPLEFT,
        GuiRoot,
        TOPLEFT,
        x - screenLeft,
        y - screenTop
    )

end

-- ========================================
-- AUSRUESTUNGSFENSTER ANZEIGEN
-- ========================================

function UI.ShowEquipmentTooltip(control, index)

    UI.HideTooltip()

    if not UI.equipmentTooltip then
        UI.CreateEquipmentTooltip()
    end

    local tooltip = UI.equipmentTooltip
    local settings = UI.equipmentTooltipSettings

    local rows = UI.GetEquipmentTooltipRows(index)

    local screenWidth = GuiRoot:GetWidth()
    local screenHeight = GuiRoot:GetHeight()

    local width = math.min(
        settings.width,
        screenWidth - 20
    )

    local rightSpace =
        GuiRoot:GetRight() - UI.window:GetRight()

    local leftSpace =
        UI.window:GetLeft() - GuiRoot:GetLeft()

    local sideSpace = math.max(
        rightSpace,
        leftSpace
    )

    -- Wenn moeglich komplett neben dem Hauptfenster

    if sideSpace >= 300 then

        width = math.min(
            width,
            sideSpace - settings.gap - 5
        )

    end

    tooltip:SetWidth(width)

    local fontSize = settings.fontSize
    local maxHeight = screenHeight - 20

    local height = UI.LayoutEquipmentTooltip(
        rows,
        width,
        fontSize
    )

    -- Schrift nur bei Platzmangel verkleinern

    while height > maxHeight
        and fontSize > settings.minimumFontSize do

        fontSize = fontSize - 1

        height = UI.LayoutEquipmentTooltip(
            rows,
            width,
            fontSize
        )

    end

    tooltip:SetHeight(height)

    UI.PositionEquipmentTooltip(control)

    tooltip:SetHidden(false)

end

-- ========================================
-- NORMALE SCHALTFLAECHEN
-- ========================================

function UI.CreateButton(
    name,
    parent,
    text,
    width,
    height,
    hoverColor,
    callback
)

    local button = WM:CreateControl(
        name, parent, CT_BUTTON
    )

    button:SetDimensions(width, height)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(20)
    button:SetMouseEnabled(true)

    local label = WM:CreateControl(
        name .. "Label", button, CT_LABEL
    )

    label:SetAnchor(CENTER, button, CENTER, 0, 0)
    label:SetFont(Theme.fonts.title)
    label:SetText(text)
    label:SetColor(0.9, 0.9, 0.9, 1)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(21)
    label:SetMouseEnabled(false)

    button:SetHandler("OnMouseEnter", function()
        label:SetColor(unpack(hoverColor))
    end)

    button:SetHandler("OnMouseExit", function()
        label:SetColor(0.9, 0.9, 0.9, 1)
    end)

    button:SetHandler("OnClicked", function()
        callback()
    end)

    return button

end

-- ========================================
-- SPEICHERFUNKTIONEN
-- ========================================

function UI.SaveCategory(index, category)

    local callback
    local categoryName

    if category == "skills" then

        callback = RMS.SaveSetupAbilities
        categoryName = "Waffenleisten"

    elseif category == "food" then

        callback = RMS.SaveSetupFood
        categoryName = "Bufffood"

    elseif category == "equipment" then

        callback = RMS.SaveSetupEquipment
        categoryName = "Ausrüstung"

    elseif category == "champion" then

        callback = RMS.SaveSetupChampion
        categoryName = "Championpunkte"

    end

    if type(callback) ~= "function" then

        UI.ShowStatus(
            "Diese Speicherfunktion wird noch entwickelt.",
            false
        )

        return false

    end

    local success, result = pcall(callback, index)

    if not success then

        UI.ShowStatus(
            "Fehler beim Speichern: " .. tostring(result),
            false
        )

        return false

    end

    if result then

        UI.ShowStatus(
            categoryName .. " erfolgreich gespeichert.",
            true
        )

        return true

    end

    UI.ShowStatus(
        categoryName .. " konnte nicht gespeichert werden.",
        false
    )

    return false

end

function UI.SaveCompleteSetup(index)

    if not RMS.GetSetup(index) then

        UI.ShowStatus("Ungültiger Speicherplatz.", false)

        return

    end

    if type(RMS.SaveCompleteSetup) == "function" then

        local success, result = pcall(
            RMS.SaveCompleteSetup, index
        )

        if success and result then

            UI.ShowStatus(
                "Setup erfolgreich gespeichert.",
                true
            )

        else

            UI.ShowStatus(
                "Setup konnte nicht gespeichert werden.",
                false
            )

        end

    else

        local success = UI.SaveCategory(index, "skills")

        if success then

            UI.ShowStatus(
                "Waffenleisten gespeichert. Weitere Bereiche folgen.",
                true
            )

        end

    end

    UI.RefreshMatrix()

end

-- ========================================
-- SPEICHERSTATUS
-- ========================================

function UI.HasCategoryData(setup, category)

    if not setup then
        return false
    end

    if category == "skills" then

        if setup.skillsSaved then
            return true
        end

        for i = 1, RMS.matrix.abilitySlots do

            local front = setup.frontBar
                and setup.frontBar[i] or 0

            local back = setup.backBar
                and setup.backBar[i] or 0

            if front > 0 or back > 0 then
                return true
            end

        end

        return false

    end

    if category == "equipment" and setup.equipmentSaved then
        return true
    end

    local data = setup[category]

    return type(data) == "table" and next(data) ~= nil

end

-- ========================================
-- FUNKTIONSBUTTON-FARBEN
-- ========================================

function UI.UpdateFunctionColor(slot)

    if not slot.functionData then
        return
    end

    if slot.hovered then

        slot.icon:SetColor(0.1, 1, 0.1, 1)
        slot:SetEdgeColor(0.1, 1, 0.1, 1)

    elseif slot.hasData then

        slot.icon:SetColor(1, 1, 1, 1)
        slot:SetEdgeColor(0.85, 0.75, 0.48, 1)

    else

        slot.icon:SetColor(0.55, 0.55, 0.55, 1)
        slot:SetEdgeColor(0.65, 0.65, 0.65, 1)

    end

end

-- ========================================
-- FUNKTIONSBUTTON-TOOLTIP
-- ========================================

function UI.ShowCategoryTooltip(slot)

    local data = slot.functionData

    if not data then
        return
    end

    if data.key == "equipment" then

        UI.ShowEquipmentTooltip(
            slot,
            slot.setupIndex
        )

        return

    end

    local status = "Noch nicht gespeichert"

    if slot.hasData then
        status = "|c33FF33Gespeichert|r"
    end

    local text = data.name ..
        "\n" .. status ..
        "\n\nSHIFT + Linksklick: Speichern"

    if data.key ~= "skills" then

        local callbacks = {
            food = RMS.SaveSetupFood,
            equipment = RMS.SaveSetupEquipment,
            champion = RMS.SaveSetupChampion,
        }

        if not callbacks[data.key] then

            text = text ..
                "\n|cFFD700Funktion in Entwicklung|r"

        end

    end

    UI.ShowTooltip(slot, text)

end

-- ========================================
-- FAEHIGKEITS-TOOLTIP
-- ========================================

function UI.ShowAbilityTooltip(slot)

    local data

    if RMS.GetSetupAbilityData then

        data = RMS.GetSetupAbilityData(
            slot.setupIndex,
            slot.row,
            slot.column
        )

    end

    local barName = "Vordere Waffenleiste"

    if slot.row == 2 then
        barName = "Hintere Waffenleiste"
    end

    if not data or not data.id or data.id <= 0 then

        UI.ShowTooltip(
            slot,
            "Leerer Fähigkeitsplatz\n" .. barName
        )

        return

    end

    local name = UI.CleanItemName(data.name)

    if name == "" then
        name = "Unbekannte Fähigkeit"
    end

    local text = name .. "\n" .. barName

    if data.crafted then
        text = text .. "\n|cFFD700Schriftlehre|r"
    end

    if slot.column == 6 then
        text = text .. "\nUltimative Fähigkeit"
    end

    UI.ShowTooltip(slot, text)

end

-- ========================================
-- MATRIX-SYMBOLFELDER
-- ========================================

function UI.CreateMatrixSlot(name, parent, row, column)

    local slot = WM:CreateControl(
        name, parent, CT_BACKDROP
    )

    slot:SetCenterColor(0.025, 0.025, 0.025, 1)
    slot:SetEdgeColor(0.85, 0.75, 0.48, 1)
    slot:SetEdgeTexture(nil, 1, 1, 1)
    slot:SetDrawLayer(DL_OVERLAY)
    slot:SetDrawLevel(12)
    slot:SetMouseEnabled(true)

    local icon = WM:CreateControl(
        name .. "Icon", slot, CT_TEXTURE
    )

    icon:SetAnchor(TOPLEFT, slot, TOPLEFT, 2, 2)
    icon:SetAnchor(BOTTOMRIGHT, slot, BOTTOMRIGHT, -2, -2)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(13)
    icon:SetMouseEnabled(false)
    icon:SetHidden(true)

    slot.icon = icon
    slot.row = row
    slot.column = column
    slot.setupIndex = parent.index

    if column <= 6 then

        slot:SetHandler("OnMouseEnter", function()

            slot:SetEdgeColor(0.1, 1, 0.1, 1)
            UI.ShowAbilityTooltip(slot)

        end)

        slot:SetHandler("OnMouseExit", function()

            slot:SetEdgeColor(0.85, 0.75, 0.48, 1)
            UI.HideTooltip()

        end)

    else

        local data = UI.functions[row][column]

        slot.functionData = data
        slot.hasData = false
        slot.hovered = false

        slot:SetCenterColor(0.035, 0.035, 0.035, 1)

        icon:SetTexture(data.texture)
        icon:SetHidden(false)

        UI.UpdateFunctionColor(slot)

        slot:SetHandler("OnMouseEnter", function()

            slot.hovered = true
            UI.UpdateFunctionColor(slot)
            UI.ShowCategoryTooltip(slot)

        end)

        slot:SetHandler("OnMouseExit", function()

            slot.hovered = false
            UI.UpdateFunctionColor(slot)
            UI.HideTooltip()

        end)

        slot:SetHandler(
            "OnMouseUp",
            function(self, button, upInside)

                if button ~= MOUSE_BUTTON_INDEX_LEFT then
                    return
                end

                if upInside == false then
                    return
                end

                if not IsShiftKeyDown() then

                    UI.ShowStatus(
                        "SHIFT + Linksklick zum Speichern verwenden.",
                        false
                    )

                    return

                end

                UI.SaveCategory(parent.index, data.key)
                UI.RefreshMatrix()
                UI.ShowCategoryTooltip(slot)

            end
        )

    end

    slot:SetHandler("OnMouseWheel", function(self, delta)

        UI.HideTooltip()
        UI.ScrollBy(-delta * UI.GetScrollStep())

    end)

    return slot

end

-- ========================================
-- SPEICHERN-BUTTON
-- ========================================

function UI.CreateSaveButton(name, parent, index)

    local button = WM:CreateControl(
        name, parent, CT_BUTTON
    )

    button:SetDimensions(88, 24)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(20)
    button:SetMouseEnabled(true)

    local background = WM:CreateControl(
        name .. "Background", button, CT_BACKDROP
    )

    background:SetAnchorFill(button)
    background:SetCenterColor(0.025, 0.12, 0.025, 1)
    background:SetEdgeColor(0.65, 0.75, 0.65, 1)
    background:SetEdgeTexture(nil, 1, 1, 1)
    background:SetDrawLayer(DL_OVERLAY)
    background:SetDrawLevel(20)
    background:SetMouseEnabled(false)

    local label = WM:CreateControl(
        name .. "Label", button, CT_LABEL
    )

    label:SetAnchorFill(button)
    label:SetFont("$(BOLD_FONT)|15|soft-shadow-thick")
    label:SetText("Speichern")
    label:SetColor(0.95, 0.95, 0.95, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(21)
    label:SetMouseEnabled(false)

    button:SetHandler("OnMouseEnter", function()

        background:SetCenterColor(0.05, 0.25, 0.05, 1)
        background:SetEdgeColor(0.1, 1, 0.1, 1)

        label:SetColor(0.1, 1, 0.1, 1)

        UI.ShowTooltip(
            button,
            "Setup speichern\n" ..
            "Aktuell: Beide Waffenleisten\n" ..
            "Vorhandene Fähigkeiten werden ersetzt."
        )

    end)

    button:SetHandler("OnMouseExit", function()

        background:SetCenterColor(0.025, 0.12, 0.025, 1)
        background:SetEdgeColor(0.65, 0.75, 0.65, 1)

        label:SetColor(0.95, 0.95, 0.95, 1)

        UI.HideTooltip()

    end)

    button:SetHandler("OnClicked", function()

        UI.SaveCompleteSetup(index)

    end)

    button:SetHandler("OnMouseWheel", function(self, delta)

        UI.HideTooltip()
        UI.ScrollBy(-delta * UI.GetScrollStep())

    end)

    return button

end

-- ========================================
-- MATRIX-SPEICHERPLATZ
-- ========================================

function UI.CreateMatrixCard(parent, index)

    local name = "RMSMatrixCard" .. index

    local card = WM:CreateControl(
        name, parent, CT_CONTROL
    )

    card:SetDrawLayer(DL_OVERLAY)
    card:SetDrawLevel(11)
    card:SetMouseEnabled(false)

    card.index = index
    card.slots = {}

    local title = WM:CreateControl(
        name .. "Title", card, CT_LABEL
    )

    title:SetAnchor(TOPLEFT, card, TOPLEFT, 0, 0)
    title:SetHeight(UI.matrix.headerHeight)
    title:SetFont("$(BOLD_FONT)|18|soft-shadow-thick")
    title:SetColor(0.98, 0.98, 0.98, 1)
    title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    title:SetDrawLayer(DL_OVERLAY)
    title:SetDrawLevel(15)
    title:SetMouseEnabled(false)

    card.title = title

    card.saveButton = UI.CreateSaveButton(
        name .. "SaveButton", card, index
    )

    card.saveButton:SetAnchor(
        TOPRIGHT, card, TOPRIGHT, 0, 4
    )

    for row = 1, UI.matrix.slotRows do

        card.slots[row] = {}

        for column = 1, UI.matrix.slotsPerRow do

            card.slots[row][column] = UI.CreateMatrixSlot(
                name .. "Slot" .. row .. "_" .. column,
                card,
                row,
                column
            )

        end

    end

    UI.cards[index] = card

    return card

end

-- ========================================
-- MATRIX AKTUALISIEREN
-- ========================================

function UI.RefreshMatrix()

    for index, card in ipairs(UI.cards) do

        local setup = RMS.GetSetup(index)

        if setup then
            card.title:SetText(index .. "  " .. setup.name)
        else
            card.title:SetText(index .. "  Setup " .. index)
        end

        for row = 1, UI.matrix.slotRows do

            for column = 1, UI.matrix.slotsPerRow do

                local slot = card.slots[row][column]

                if column <= 6 then

                    local texture

                    if RMS.GetSetupAbilityTexture then

                        texture = RMS.GetSetupAbilityTexture(
                            index, row, column
                        )

                    end

                    if type(texture) == "string"
                        and texture ~= "" then

                        slot.icon:SetTexture(texture)
                        slot.icon:SetColor(1, 1, 1, 1)
                        slot.icon:SetHidden(false)

                    else

                        slot.icon:SetHidden(true)

                    end

                else

                    local data = slot.functionData

                    if data then

                        slot.hasData = UI.HasCategoryData(
                            setup, data.key
                        )

                        slot.icon:SetTexture(data.texture)
                        slot.icon:SetHidden(false)

                        UI.UpdateFunctionColor(slot)

                    end

                end

            end

        end

    end

end

-- ========================================
-- DYNAMISCHES MATRIX-LAYOUT
-- ========================================

function UI.UpdateMatrixLayout()

    if not UI.scrollArea or not UI.scrollContent then
        return
    end

    local settings = UI.matrix

    local availableWidth = math.max(
        1, UI.scrollArea:GetWidth()
    )

    local cardWidth = math.max(
        1,
        math.floor(
            (
                availableWidth -
                settings.padding * 2 -
                settings.cardSpacing
            ) / settings.columns
        )
    )

    local slotSize = math.max(
        1,
        math.floor(
            (
                cardWidth -
                (settings.slotsPerRow - 1) *
                settings.slotSpacing -
                settings.groupSpacing
            ) / settings.slotsPerRow
        )
    )

    local cardHeight =
        settings.headerHeight +
        slotSize * settings.slotRows +
        settings.slotSpacing

    local rowCount = math.ceil(
        RMS.matrix.maxSetups / settings.columns
    )

    local contentHeight =
        settings.padding * 2 +
        rowCount * cardHeight +
        (rowCount - 1) * settings.cardSpacing

    UI.scrollContent:SetDimensions(
        availableWidth, contentHeight
    )

    for index, card in ipairs(UI.cards) do

        local row = math.floor(
            (index - 1) / settings.columns
        )

        local column = (index - 1) % settings.columns

        local x = settings.padding +
            column * (cardWidth + settings.cardSpacing)

        local y = settings.padding +
            row * (cardHeight + settings.cardSpacing)

        card:ClearAnchors()

        card:SetAnchor(
            TOPLEFT, UI.scrollContent, TOPLEFT, x, y
        )

        card:SetDimensions(cardWidth, cardHeight)

        card.title:SetWidth(
            math.max(1, cardWidth - 96)
        )

        for slotRow = 1, settings.slotRows do

            for slotColumn = 1, settings.slotsPerRow do

                local slot = card.slots[slotRow][slotColumn]

                local slotX =
                    (slotColumn - 1) *
                    (slotSize + settings.slotSpacing)

                if slotColumn > 6 then
                    slotX = slotX + settings.groupSpacing
                end

                local slotY =
                    settings.headerHeight +
                    (slotRow - 1) *
                    (slotSize + settings.slotSpacing)

                slot:ClearAnchors()

                slot:SetAnchor(
                    TOPLEFT, card, TOPLEFT, slotX, slotY
                )

                slot:SetDimensions(slotSize, slotSize)

            end

        end

    end

    UI.matrixScrollStep =
        cardHeight + settings.cardSpacing

end

-- ========================================
-- SCROLL-VERWALTUNG
-- ========================================

function UI.GetMaxScroll()

    if not UI.scrollArea or not UI.scrollContent then
        return 0
    end

    return math.max(
        0,
        UI.scrollContent:GetHeight() -
        UI.scrollArea:GetHeight()
    )

end

function UI.UpdateScrollThumb()

    if not UI.scrollBar or not UI.scrollThumb then
        return
    end

    local maximum = UI.GetMaxScroll()

    if maximum <= 0 then

        UI.scrollThumb:SetHidden(true)

        return

    end

    local trackHeight = UI.scrollBar:GetHeight()
    local contentHeight = UI.scrollContent:GetHeight()
    local visibleHeight = UI.scrollArea:GetHeight()

    local thumbHeight = math.min(
        trackHeight,
        math.max(
            24,
            trackHeight *
            visibleHeight /
            math.max(1, contentHeight)
        )
    )

    local travel = math.max(
        0, trackHeight - thumbHeight
    )

    local position =
        travel * UI.scrollOffset / maximum

    UI.scrollThumb:SetHeight(thumbHeight)
    UI.scrollThumb:ClearAnchors()

    UI.scrollThumb:SetAnchor(
        TOP, UI.scrollBar, TOP, 0, position
    )

    UI.scrollThumb:SetHidden(false)

end

function UI.SetScroll(value)

    if not UI.scrollArea then
        return
    end

    UI.HideTooltip()

    local maximum = UI.GetMaxScroll()

    UI.scrollOffset = math.max(
        0, math.min(maximum, value)
    )

    UI.scrollArea:SetVerticalScroll(UI.scrollOffset)

    if UI.scrollBar then
        UI.scrollBar:SetHidden(maximum <= 0)
    end

    UI.UpdateScrollThumb()

end

function UI.ScrollBy(amount)

    UI.SetScroll(UI.scrollOffset + amount)

end

function UI.GetScrollStep()

    return UI.matrixScrollStep or 85

end

function UI.UpdateScrollLayout()

    if not UI.scrollArea then
        return
    end

    UI.UpdateMatrixLayout()
    UI.SetScroll(UI.scrollOffset)

end

-- ========================================
-- SCROLLREGLER BEWEGEN
-- ========================================

function UI.StopScrollDrag()

    UI.scrollDragging = false

    EVENT_MANAGER:UnregisterForUpdate(
        "RMSScrollDragUpdate"
    )

end

function UI.UpdateScrollDrag()

    if not UI.scrollDragging then
        return
    end

    local _, mouseY = GetUIMousePosition()

    local travel =
        UI.scrollBar:GetHeight() -
        UI.scrollThumb:GetHeight()

    if travel <= 0 then
        return
    end

    local delta = mouseY - UI.scrollDragStartY

    UI.SetScroll(
        UI.scrollDragStartValue +
        delta / travel * UI.GetMaxScroll()
    )

end

-- ========================================
-- SCROLLBEREICH
-- ========================================

function UI.CreateScrollArea(window)

    local scroll = WM:CreateControl(
        "RMSScrollArea", window, CT_SCROLL
    )

    scroll:SetAnchor(
        TOPLEFT, window, TOPLEFT, 85, 285
    )

    scroll:SetAnchor(
        BOTTOMRIGHT, window, BOTTOMRIGHT, -125, -170
    )

    scroll:SetDrawLayer(DL_OVERLAY)
    scroll:SetDrawLevel(10)
    scroll:SetMouseEnabled(true)

    UI.scrollArea = scroll

    local content = WM:CreateControl(
        "RMSScrollContent", scroll, CT_CONTROL
    )

    content:SetAnchor(
        TOPLEFT, scroll, TOPLEFT, 0, 0
    )

    content:SetDimensions(
        math.max(1, scroll:GetWidth()), 1000
    )

    content:SetMouseEnabled(false)

    UI.scrollContent = content

    scroll:SetHandler("OnMouseWheel", function(self, delta)

        UI.HideTooltip()
        UI.ScrollBy(-delta * UI.GetScrollStep())

    end)

    local plus = UI.CreateButton(
        "RMSScrollPlus",
        window,
        "+",
        30,
        30,
        Theme.colors.green,
        function()
            UI.ScrollBy(-UI.GetScrollStep())
        end
    )

    plus:SetAnchor(
        TOPLEFT, scroll, TOPRIGHT, 10, 0
    )

    local minus = UI.CreateButton(
        "RMSScrollMinus",
        window,
        "-",
        30,
        30,
        Theme.colors.green,
        function()
            UI.ScrollBy(UI.GetScrollStep())
        end
    )

    minus:SetAnchor(
        BOTTOMLEFT, scroll, BOTTOMRIGHT, 10, 0
    )

    local bar = WM:CreateControl(
        "RMSScrollBar", window, CT_BACKDROP
    )

    bar:SetWidth(14)
    bar:SetAnchor(TOP, plus, BOTTOM, 0, 5)
    bar:SetAnchor(BOTTOM, minus, TOP, 0, -5)
    bar:SetCenterColor(0.08, 0.08, 0.08, 1)
    bar:SetEdgeColor(0.65, 0.65, 0.65, 1)
    bar:SetEdgeTexture(nil, 1, 1, 1)
    bar:SetDrawLayer(DL_OVERLAY)
    bar:SetDrawLevel(30)
    bar:SetMouseEnabled(true)

    UI.scrollBar = bar

    local thumb = WM:CreateControl(
        "RMSScrollThumb", bar, CT_BACKDROP
    )

    thumb:SetDimensions(12, 40)
    thumb:SetAnchor(TOP, bar, TOP, 0, 0)
    thumb:SetCenterColor(0.18, 0.55, 0.18, 1)
    thumb:SetEdgeColor(0.75, 0.9, 0.75, 1)
    thumb:SetEdgeTexture(nil, 1, 1, 1)
    thumb:SetDrawLayer(DL_OVERLAY)
    thumb:SetDrawLevel(31)
    thumb:SetMouseEnabled(true)

    UI.scrollThumb = thumb

    thumb:SetHandler("OnMouseEnter", function()

        thumb:SetCenterColor(0.1, 0.85, 0.1, 1)

    end)

    thumb:SetHandler("OnMouseExit", function()

        thumb:SetCenterColor(0.18, 0.55, 0.18, 1)

    end)

    thumb:SetHandler("OnMouseDown", function(self, button)

        if button ~= MOUSE_BUTTON_INDEX_LEFT then
            return
        end

        UI.HideTooltip()
        UI.StopScrollDrag()

        local _, mouseY = GetUIMousePosition()

        UI.scrollDragStartY = mouseY
        UI.scrollDragStartValue = UI.scrollOffset
        UI.scrollDragging = true

        EVENT_MANAGER:RegisterForUpdate(
            "RMSScrollDragUpdate",
            16,
            function()
                UI.UpdateScrollDrag()
            end
        )

    end)

    thumb:SetHandler("OnMouseUp", function()

        UI.StopScrollDrag()

    end)

    bar:SetHandler("OnMouseUp", function(self, button)

        if button ~= MOUSE_BUTTON_INDEX_LEFT then
            return
        end

        UI.StopScrollDrag()

        local _, mouseY = GetUIMousePosition()

        local travel =
            bar:GetHeight() - thumb:GetHeight()

        if travel <= 0 then
            return
        end

        local position =
            mouseY -
            bar:GetTop() -
            thumb:GetHeight() / 2

        UI.SetScroll(
            position / travel * UI.GetMaxScroll()
        )

    end)

    local function ScrollWheel(self, delta)

        UI.ScrollBy(-delta * UI.GetScrollStep())

    end

    bar:SetHandler("OnMouseWheel", ScrollWheel)
    thumb:SetHandler("OnMouseWheel", ScrollWheel)

    for index = 1, RMS.matrix.maxSetups do

        UI.CreateMatrixCard(content, index)

    end

    UI.RefreshMatrix()
    UI.UpdateScrollLayout()

end

-- ========================================
-- FENSTERGROESSE
-- ========================================

function UI.GetMinimumHeight()

    return math.max(
        600,
        Theme.frame.topHeight +
        Theme.frame.bottomHeight + 100
    )

end

function UI.StopResize()

    if not UI.isResizing then
        return
    end

    UI.isResizing = false

    EVENT_MANAGER:UnregisterForUpdate(
        "RMSResizeUpdate"
    )

    RMS.savedVariables.windowWidth =
        UI.window:GetWidth()

    RMS.savedVariables.windowHeight =
        UI.window:GetHeight()

    UI.window:SetMovable(true)

    if UI.resizeLabel then

        UI.resizeLabel:SetColor(
            0.85, 0.85, 0.85, 1
        )

    end

    UI.UpdateFrameLayout()
    UI.UpdateScrollLayout()

end

function UI.UpdateResize()

    if not UI.isResizing then
        return
    end

    local mouseX, mouseY = GetUIMousePosition()

    local newWidth =
        UI.resizeStartWidth +
        mouseX - UI.resizeStartX

    local newHeight =
        UI.resizeStartHeight +
        mouseY - UI.resizeStartY

    local maxWidth = math.max(
        1,
        GuiRoot:GetRight() -
        UI.window:GetLeft() - 10
    )

    local maxHeight = math.max(
        1,
        GuiRoot:GetBottom() -
        UI.window:GetTop() - 10
    )

    local minWidth = math.min(800, maxWidth)

    local minHeight = math.min(
        UI.GetMinimumHeight(),
        maxHeight
    )

    newWidth = math.max(
        minWidth, math.min(maxWidth, newWidth)
    )

    newHeight = math.max(
        minHeight, math.min(maxHeight, newHeight)
    )

    UI.window:SetDimensions(newWidth, newHeight)

    UI.UpdateFrameLayout()
    UI.UpdateScrollLayout()

end

-- ========================================
-- ZIEHGRIFF
-- ========================================

function UI.CreateResizeHandle(window)

    local handle = WM:CreateControl(
        "RMSResizeHandle", window, CT_CONTROL
    )

    handle:SetDimensions(48, 48)

    handle:SetAnchor(
        BOTTOMRIGHT, window, BOTTOMRIGHT, -90, -120
    )

    handle:SetDrawLayer(DL_OVERLAY)
    handle:SetDrawLevel(100)
    handle:SetMouseEnabled(true)

    local label = WM:CreateControl(
        "RMSResizeHandleLabel", handle, CT_LABEL
    )

    label:SetAnchor(CENTER, handle, CENTER, 0, 0)
    label:SetFont(Theme.fonts.title)
    label:SetText("///")
    label:SetColor(0.85, 0.85, 0.85, 1)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(101)
    label:SetMouseEnabled(false)

    UI.resizeLabel = label

    handle:SetHandler("OnMouseEnter", function()

        label:SetColor(0, 1, 0, 1)

    end)

    handle:SetHandler("OnMouseExit", function()

        if not UI.isResizing then

            label:SetColor(0.85, 0.85, 0.85, 1)

        end

    end)

    handle:SetHandler("OnMouseDown", function(self, button)

        if button ~= MOUSE_BUTTON_INDEX_LEFT then
            return
        end

        UI.HideTooltip()

        if UI.isResizing then
            UI.StopResize()
        end

        UI.StopScrollDrag()

        local mouseX, mouseY = GetUIMousePosition()

        UI.resizeStartX = mouseX
        UI.resizeStartY = mouseY

        UI.resizeStartWidth = window:GetWidth()
        UI.resizeStartHeight = window:GetHeight()

        local left = window:GetLeft() - GuiRoot:GetLeft()
        local top = window:GetTop() - GuiRoot:GetTop()

        window:SetMovable(false)
        window:ClearAnchors()

        window:SetAnchor(
            TOPLEFT, GuiRoot, TOPLEFT, left, top
        )

        UI.isResizing = true

        label:SetColor(0, 1, 0, 1)

        EVENT_MANAGER:RegisterForUpdate(
            "RMSResizeUpdate",
            16,
            function()
                UI.UpdateResize()
            end
        )

    end)

    handle:SetHandler("OnMouseUp", function()

        UI.StopResize()

    end)

    UI.resizeHandle = handle

end

-- ========================================
-- HAUPTFENSTER
-- ========================================

function UI.Initialize()

    local window = WM:CreateTopLevelWindow(
        "RMSMainWindow"
    )

    local maxWidth = math.max(
        1, GuiRoot:GetWidth() - 40
    )

    local maxHeight = math.max(
        1, GuiRoot:GetHeight() - 40
    )

    local minWidth = math.min(800, maxWidth)

    local minHeight = math.min(
        UI.GetMinimumHeight(),
        maxHeight
    )

    local savedWidth =
        tonumber(RMS.savedVariables.windowWidth)
        or Theme.window.width

    local savedHeight =
        tonumber(RMS.savedVariables.windowHeight)
        or Theme.window.height

    window:SetDimensions(
        math.max(minWidth, math.min(maxWidth, savedWidth)),
        math.max(minHeight, math.min(maxHeight, savedHeight))
    )

    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    window:SetMovable(true)
    window:SetMouseEnabled(true)
    window:SetClampedToScreen(true)
    window:SetDrawLayer(DL_OVERLAY)
    window:SetHidden(true)

    UI.window = window

    window:SetHandler("OnMouseUp", function()

        UI.StopResize()
        UI.StopScrollDrag()

    end)

    -- Schwarzer Hintergrund

    for i = 1, 4 do

        local bg = WM:CreateControl(
            "RMSBackground" .. i, window, CT_TEXTURE
        )

        bg:SetAnchor(
            TOPLEFT, window, TOPLEFT, 40, 65
        )

        bg:SetAnchor(
            BOTTOMRIGHT, window, BOTTOMRIGHT, -40, -65
        )

        bg:SetTexture(Theme.textures.background)
        bg:SetColor(0, 0, 0, 1)
        bg:SetAlpha(1)
        bg:SetDrawLayer(DL_OVERLAY)
        bg:SetDrawLevel(i)
        bg:SetMouseEnabled(false)

    end

    -- Drachen- und Totenkopfrahmen

    UI.CreateDynamicFrame(window)

    -- Titel

    local title = WM:CreateControl(
        "RMSTitle", window, CT_LABEL
    )

    title:SetAnchor(TOP, window, TOP, 0, 85)
    title:SetFont(Theme.fonts.title)
    title:SetColor(0.9, 0.9, 0.9, 1)
    title:SetText("Robus´Matrixschrank")
    title:SetDrawLayer(DL_OVERLAY)
    title:SetDrawLevel(10)
    title:SetMouseEnabled(false)

    -- Schliessen

    local close = UI.CreateButton(
        "RMSCloseButton",
        window,
        "X",
        35,
        35,
        Theme.colors.red,
        function()
            UI.Toggle()
        end
    )

    close:SetAnchor(
        TOPRIGHT, window, TOPRIGHT, -65, 205
    )

    -- Raid-Auswahl

    local raidLabel = WM:CreateControl(
        "RMSRaidLabel", window, CT_LABEL
    )

    raidLabel:SetDimensions(340, 35)
    raidLabel:SetAnchor(TOP, window, TOP, 0, 230)
    raidLabel:SetFont(Theme.fonts.heading)
    raidLabel:SetColor(0.9, 0.9, 0.9, 1)
    raidLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    raidLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    raidLabel:SetDrawLayer(DL_OVERLAY)
    raidLabel:SetDrawLevel(20)
    raidLabel:SetMouseEnabled(false)

    UI.raidLabel = raidLabel

    UI.raidLeft = UI.CreateButton(
        "RMSRaidLeft",
        window,
        "<",
        45,
        40,
        Theme.colors.red,
        function()
            UI.ChangeRaid(-1)
        end
    )

    UI.raidLeft:SetAnchor(
        TOP, window, TOP, -195, 228
    )

    UI.raidRight = UI.CreateButton(
        "RMSRaidRight",
        window,
        ">",
        45,
        40,
        Theme.colors.green,
        function()
            UI.ChangeRaid(1)
        end
    )

    UI.raidRight:SetAnchor(
        TOP, window, TOP, 195, 228
    )

    UI.UpdateRaid()

    -- Matrix und Scrollbereich

    UI.CreateScrollArea(window)

    -- Statusmeldungen

    UI.CreateStatusLabel(window)

    -- Bedienungshinweis

    local hint = WM:CreateControl(
        "RMSControlHint", window, CT_LABEL
    )

    hint:SetAnchor(
        BOTTOM, window, BOTTOM, 0, -145
    )

    hint:SetFont(
        "$(MEDIUM_FONT)|14|soft-shadow-thick"
    )

    hint:SetColor(0.75, 0.75, 0.75, 1)

    hint:SetText(
        "SHIFT + Linksklick: Einzelnen Bereich speichern"
    )

    hint:SetDrawLayer(DL_OVERLAY)
    hint:SetDrawLevel(20)
    hint:SetMouseEnabled(false)

    -- Versionsanzeige

    local version = WM:CreateControl(
        "RMSVersion", window, CT_LABEL
    )

    version:SetAnchor(
        BOTTOMRIGHT, window, BOTTOMRIGHT, -75, -100
    )

    version:SetFont(Theme.fonts.small)
    version:SetColor(0.9, 0.9, 0.9, 1)
    version:SetText("v" .. RMS.version)
    version:SetDrawLayer(DL_OVERLAY)
    version:SetDrawLevel(10)
    version:SetMouseEnabled(false)

    UI.CreateResizeHandle(window)

    UI.CreateEquipmentTooltip()

    UI.UpdateFrameLayout()
    UI.UpdateScrollLayout()

end

-- ========================================
-- FENSTER OEFFNEN UND SCHLIESSEN
-- ========================================

function UI.Toggle()

    if not UI.window then
        return
    end

    local show = UI.window:IsHidden()

    if not show then

        UI.StopResize()
        UI.StopScrollDrag()
        UI.HideTooltip()
        UI.HideStatus()

    end

    UI.window:SetHidden(not show)

    SetGameCameraUIMode(show)

    if show then

        UI.RefreshMatrix()
        UI.UpdateFrameLayout()
        UI.UpdateScrollLayout()

    end

end

-- ========================================
-- RMS UI-LUA DATEIENDE
-- ========================================