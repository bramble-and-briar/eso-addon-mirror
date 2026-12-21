local RMS = RobusMatrixschrank
local UI = RMS.UI
local WM = WINDOW_MANAGER

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 22.8.2.4
-- RESET UND SETUP-LOESCHUNG MIT HD DIALOG
-- ========================================

RMS.ResetSettings = {
    enabled = true,
    buttonSize = 24,
    buttonSpacing = 8,
}

local OriginalUpdateMatrixLayout = UI.UpdateMatrixLayout
local resetDialog
local resetDialogData

-- ========================================
-- SICHERHEITSPRUEFUNG
-- ========================================

local function IsReady()
    return RMS.ResetSettings.enabled
        and RMS.RaidIntegrationRuntime
        and RMS.RaidIntegrationRuntime.ready
        and RMS.RaidPageRuntime
        and RMS.RaidPageRuntime.ready
end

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

local function ShowStatus(text, success)
    if type(UI.ShowStatus) == "function" then
        UI.ShowStatus(text, success)
    elseif type(RMS.ShowStatus) == "function" then
        RMS.ShowStatus(text, success)
    end
end

-- ========================================
-- GESPEICHERTE INHALTE PRUEFEN
-- ========================================

local function HasSetupData(setup)
    if type(setup) ~= "table" then
        return false
    end

    if setup.occupied
        or setup.skillsSaved
        or setup.equipmentSaved
        or setup.championSaved
        or setup.foodSaved then
        return true
    end

    if type(setup.notes) == "string"
        and setup.notes ~= "" then
        return true
    end

    local fields = {
        "equipment",
        "champion",
        "food",
        "frontBarData",
        "backBarData",
        "additional",
    }

    for _, field in ipairs(fields) do
        if type(setup[field]) == "table"
            and next(setup[field]) ~= nil then
            return true
        end
    end

    for index = 1, 6 do
        if (tonumber(
            setup.frontBar
            and setup.frontBar[index]
        ) or 0) > 0 then
            return true
        end

        if (tonumber(
            setup.backBar
            and setup.backBar[index]
        ) or 0) > 0 then
            return true
        end
    end

    return false
end

-- ========================================
-- SETUP EINDEUTIG IDENTIFIZIEREN
-- ========================================

local function GetResetData(index)
    if not IsReady() then
        return nil
    end

    local raidKey = RMS.GetSelectedRaid()
    local page = RMS.GetSelectedRaidPage(raidKey)
    local setup = RMS.GetSetup(index)

    if not page
        or not setup
        or not page.setups
        or page.setups[index] ~= setup then
        return nil
    end

    return {
        raidKey = raidKey,
        pageId = page.id,
        pageName = page.name,
        pageReference = page,
        setupIndex = index,
        setupName = setup.name,
        setupReference = setup,
    }
end

-- ========================================
-- DIALOGZIEL ERNEUT PRUEFEN
-- ========================================

local function ValidateResetData(data)
    if not IsReady() then
        return false, "Setup-Verwaltung nicht bereit."
    end

    if IsBusy() then
        return false, "Ein Vorgang läuft bereits."
    end

    if type(data) ~= "table" then
        return false, "Setup-Daten fehlen."
    end

    if RMS.GetSelectedRaid() ~= data.raidKey then
        return false, "Raidauswahl wurde geändert."
    end

    local page = RMS.GetSelectedRaidPage(data.raidKey)

    if not page
        or page.id ~= data.pageId
        or page ~= data.pageReference
        or page.name ~= data.pageName then
        return false, "Seitenauswahl wurde geändert."
    end

    local setup = RMS.GetSetup(data.setupIndex)

    if not setup
        or setup ~= data.setupReference
        or setup.name ~= data.setupName
        or not page.setups
        or page.setups[data.setupIndex] ~= setup then
        return false, "Setup wurde zwischenzeitlich geändert."
    end

    return true
end

-- ========================================
-- LOESCHFREIGABE PRUEFEN
-- ========================================

local function CanDeleteSetup(data)
    if type(data) ~= "table" then
        return false
    end

    if type(RMS.CanDeleteRaidPageSetup) ~= "function"
        or type(RMS.DeleteRaidPageSetup) ~= "function" then
        return false
    end

    return RMS.CanDeleteRaidPageSetup(
        data.raidKey,
        data.pageId,
        data.setupIndex
    ) == true
end

-- ========================================
-- EINZELNES SETUP ZURUECKSETZEN
-- ========================================

local function ResetSingleSetup(data)
    local valid, reason = ValidateResetData(data)

    if not valid then
        ShowStatus(reason, false)
        return false
    end

    local setups = RMS.GetCurrentRaidSetups()
    local oldSetup = setups and setups[data.setupIndex]

    if not oldSetup
        or oldSetup ~= data.setupReference then
        ShowStatus("Setup nicht gefunden.", false)
        return false
    end

    if not HasSetupData(oldSetup) then
        ShowStatus("Dieses Setup ist bereits leer.", false)
        return false
    end

    local emptySetup = RMS.CreateEmptySetup(data.setupIndex)

    emptySetup.name = oldSetup.name
    emptySetup.id = oldSetup.id

    emptySetup.occupied = false
    emptySetup.skillsSaved = false
    emptySetup.equipmentSaved = false
    emptySetup.championSaved = false
    emptySetup.foodSaved = false

    RMS.UpdateSetupStructure(emptySetup)

    if type(RMS.ClearFoodTargetsForSetup) ~= "function" then
        ShowStatus("Bufffood-Sicherheitsmodul fehlt.", false)
        return false
    end

    local foodSuccess, foodResult = pcall(
        RMS.ClearFoodTargetsForSetup,
        data.raidKey,
        data.pageId,
        data.setupIndex
    )

    if not foodSuccess or foodResult ~= true then
        ShowStatus(
            "Bufffood-Ziel konnte nicht sicher entfernt werden.",
            false
        )
        return false
    end

    setups[data.setupIndex] = emptySetup

    UI.HideTooltip()
    UI.RefreshMatrix()

    if UI.RefreshCategoryStatus then
        UI.RefreshCategoryStatus()
    end

    if UI.RefreshSetupResetButtons then
        UI.RefreshSetupResetButtons()
    end

    ShowStatus(
        emptySetup.name .. " - Setup zurückgesetzt.",
        true
    )

    return true
end

-- ========================================
-- EINZELNE SETUP LEISTE LOESCHEN
-- ========================================

local function DeleteSingleSetup(data)
    local valid, reason = ValidateResetData(data)

    if not valid then
        ShowStatus(reason, false)
        return false
    end

    if not CanDeleteSetup(data) then
        ShowStatus("Dieses Setup ist geschützt.", false)
        return false
    end

    local success, result = RMS.DeleteRaidPageSetup(
        data.raidKey,
        data.pageId,
        data.setupIndex
    )

    if success ~= true then
        ShowStatus(
            result or "Setup konnte nicht gelöscht werden.",
            false
        )
        return false
    end

    UI.HideTooltip()
    UI.RefreshMatrix()

    if UI.RefreshCategoryStatus then
        UI.RefreshCategoryStatus()
    end

    if UI.RefreshSetupResetButtons then
        UI.RefreshSetupResetButtons()
    end

    ShowStatus(
        tostring(data.setupName) .. " - Setup gelöscht.",
        true
    )

    return true
end

-- ========================================
-- BESTAETIGUNGSDIALOG SCHLIESSEN
-- ========================================

local function CloseResetDialog()
    resetDialogData = nil

    if resetDialog then
        resetDialog:SetHidden(true)
    end
end

-- ========================================
-- HD DIALOG SCHALTFLAECHE
-- ========================================

local function CreateDialogButton(
    parent, suffix, text,
    red, green, blue, callback
)
    local button = WM:CreateControl(
        parent:GetName() .. suffix,
        parent,
        CT_BUTTON
    )

    button:SetDimensions(174, 40)
    button:SetMouseEnabled(true)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(20)

    local background = WM:CreateControl(
        button:GetName() .. "Background",
        button,
        CT_BACKDROP
    )

    background:SetAnchorFill(button)
    background:SetDrawLayer(DL_CONTROLS)
    background:SetDrawLevel(1)
    background:SetCenterColor(red, green, blue, 0.95)
    background:SetEdgeColor(0.95, 0.75, 0.30, 1)
    background:SetEdgeTexture(nil, 1, 1, 2)
    background:SetMouseEnabled(false)

    local label = WM:CreateControl(
        button:GetName() .. "Label",
        button,
        CT_LABEL
    )

    label:SetAnchorFill(button)
    label:SetFont("ZoFontGameBold")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(1, 0.95, 0.80, 1)
    label:SetText(text)
    label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(21)

    button.textLabel = label

    button:SetHandler("OnMouseEnter", function()
        background:SetCenterColor(
            math.min(1, red + 0.15),
            math.min(1, green + 0.15),
            math.min(1, blue + 0.15),
            1
        )
    end)

    button:SetHandler("OnMouseExit", function()
        background:SetCenterColor(red, green, blue, 0.95)
    end)

    button:SetHandler("OnClicked", function(self, mouseButton)
        if mouseButton
            and mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then
            return
        end

        callback()
    end)

    return button
end

-- ========================================
-- DIALOG TEXTFELD ERSTELLEN
-- ========================================

local function CreateDialogLabel(
    dialog, suffix, font, red, green, blue
)
    local label = WM:CreateControl(
        dialog:GetName() .. suffix,
        dialog,
        CT_LABEL
    )

    label:SetWidth(376)
    label:SetFont(font)
    label:SetColor(red, green, blue, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_TOP)
    label:SetMouseEnabled(false)

    return label
end

-- ========================================
-- EIGENEN HD DIALOG ERSTELLEN
-- ========================================

local function CreateResetDialog()
    if resetDialog then
        return resetDialog
    end

    local dialog = WM:CreateTopLevelWindow(
        "RobusMatrixschrankResetConfirmation"
    )

    dialog:SetDimensions(420, 480)
    dialog:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    dialog:SetClampedToScreen(true)
    dialog:SetMouseEnabled(true)
    dialog:SetMovable(false)
    dialog:SetDrawTier(DT_HIGH)
    dialog:SetDrawLayer(DL_OVERLAY)
    dialog:SetDrawLevel(200)
    dialog:SetHidden(true)

    local background = WM:CreateControl(
        dialog:GetName() .. "Background",
        dialog,
        CT_BACKDROP
    )

    background:SetAnchorFill(dialog)
    background:SetCenterColor(0.025, 0.035, 0.075, 1)
    background:SetEdgeColor(1, 0.76, 0.25, 1)
    background:SetEdgeTexture(nil, 1, 1, 3)
    background:SetDrawLayer(DL_BACKGROUND)
    background:SetMouseEnabled(false)

    local innerFrame = WM:CreateControl(
        dialog:GetName() .. "InnerFrame",
        dialog,
        CT_BACKDROP
    )

    innerFrame:SetAnchor(
        TOPLEFT, dialog, TOPLEFT, 5, 5
    )

    innerFrame:SetAnchor(
        BOTTOMRIGHT, dialog, BOTTOMRIGHT, -5, -5
    )

    innerFrame:SetCenterColor(0, 0, 0, 0)
    innerFrame:SetEdgeColor(0.65, 0.38, 0.85, 1)
    innerFrame:SetEdgeTexture(nil, 1, 1, 2)
    innerFrame:SetMouseEnabled(false)

    local title = WM:CreateControl(
        dialog:GetName() .. "Title",
        dialog,
        CT_LABEL
    )

    title:SetAnchor(
        TOPLEFT, dialog, TOPLEFT, 15, 15
    )

    title:SetAnchor(
        TOPRIGHT, dialog, TOPRIGHT, -15, 15
    )

    title:SetHeight(32)
    title:SetFont("ZoFontWinH2")
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetColor(1, 0.82, 0.35, 1)
    title:SetText("SETUP ZURÜCKSETZEN")
    title:SetMouseEnabled(false)

    dialog.titleLabel = title

    local separator = WM:CreateControl(
        dialog:GetName() .. "Separator",
        dialog,
        CT_TEXTURE
    )

    separator:SetAnchor(
        TOPLEFT, dialog, TOPLEFT, 18, 54
    )

    separator:SetAnchor(
        TOPRIGHT, dialog, TOPRIGHT, -18, 54
    )

    separator:SetHeight(2)
    separator:SetColor(0.95, 0.70, 0.25, 1)
    separator:SetMouseEnabled(false)

    dialog.message = CreateDialogLabel(
        dialog, "Message", "ZoFontGame",
        1, 1, 1
    )

    dialog.warning = CreateDialogLabel(
        dialog, "Warning", "ZoFontGameBold",
        1, 0.25, 0.25
    )

    dialog.details = CreateDialogLabel(
        dialog, "Details", "ZoFontGame",
        0.90, 0.90, 0.90
    )

    dialog.cancelButton = CreateDialogButton(
        dialog,
        "CancelButton",
        "Abbrechen",
        0.08, 0.12, 0.20,
        function()
            CloseResetDialog()
        end
    )

    dialog.cancelButton:SetAnchor(
        BOTTOMLEFT, dialog, BOTTOMLEFT, 22, -18
    )

    dialog.confirmButton = CreateDialogButton(
        dialog,
        "ConfirmButton",
        "Zurücksetzen",
        0.40, 0.05, 0.07,
        function()
            local data = resetDialogData

            CloseResetDialog()

            if not data then
                return
            end

            if data.action == "delete" then
                DeleteSingleSetup(data)

            elseif data.action == "reset" then
                ResetSingleSetup(data)
            end
        end
    )

    dialog.confirmButton:SetAnchor(
        BOTTOMRIGHT, dialog, BOTTOMRIGHT, -22, -18
    )

    dialog:SetHandler("OnHide", function()
        resetDialogData = nil
    end)

    resetDialog = dialog

    return dialog
end

-- ========================================
-- AUTOMATISCHE TEXTHOEHE
-- ========================================

local function LayoutDialogLabel(dialog, label, y)
    label:ClearAnchors()

    label:SetAnchor(
        TOPLEFT, dialog, TOPLEFT, 22, y
    )

    label:SetWidth(376)
    label:SetHeight(1000)

    local height = math.max(
        24,
        math.ceil(label:GetTextHeight()) + 6
    )

    label:SetHeight(height)

    return y + height
end

-- ========================================
-- DIALOGINHALT AUTOMATISCH ANORDNEN
-- ========================================

local function LayoutResetDialog(dialog)
    local y = 74

    y = LayoutDialogLabel(dialog, dialog.message, y)
    y = y + 18

    y = LayoutDialogLabel(dialog, dialog.warning, y)
    y = y + 18

    y = LayoutDialogLabel(dialog, dialog.details, y)

    local height = y + 24 + 40 + 18

    dialog:SetHeight(math.max(440, height))
end

-- ========================================
-- KORRIGIERTE DIALOGPOSITION
-- ========================================

local function PositionResetDialog(dialog)
    local window = UI.window
    local gap = 12

    dialog:ClearAnchors()

    if not window then
        dialog:SetAnchor(
            CENTER, GuiRoot, CENTER, 0, 0
        )
        return
    end

    dialog:SetAnchor(
        TOPLEFT,
        window,
        TOPRIGHT,
        gap,
        0
    )

    dialog:SetClampedToScreen(true)
end

-- ========================================
-- RESET UND LOESCHDIALOG OEFFNEN
-- ========================================

local function OpenSetupDialog(index, action)
    if not IsReady() or IsBusy() then
        return false
    end

    if resetDialog and not resetDialog:IsHidden() then
        return false
    end

    if action ~= "reset" and action ~= "delete" then
        return false
    end

    local data = GetResetData(index)

    if not data then
        return false
    end

    if action == "delete" then
        if not CanDeleteSetup(data) then
            ShowStatus("Dieses Setup ist geschützt.", false)
            return false
        end

        if IsUnitInCombat("player")
            or IsUnitDead("player") then
            ShowStatus(
                "Setup-Löschung derzeit nicht möglich.",
                false
            )
            return false
        end

    elseif not HasSetupData(data.setupReference) then
        ShowStatus("Dieses Setup ist bereits leer.", false)
        return false
    end

    UI.HideTooltip()

    if UI.CloseRaidSelector then
        UI.CloseRaidSelector()
    end

    if UI.ClosePageSelector then
        UI.ClosePageSelector()
    end

    local dialog = CreateResetDialog()

    data.action = action
    resetDialogData = data

    local english = RMS.savedVariables and RMS.savedVariables.hdPreferences and RMS.savedVariables.hdPreferences.language == "en"
    dialog.cancelButton.textLabel:SetText(english and "Cancel" or "Abbrechen")
    if action == "delete" then
        dialog.titleLabel:SetText(
            (english and "DELETE SETUP PERMANENTLY" or "SETUP ENDGÜLTIG LÖSCHEN")
        )

        dialog.confirmButton.textLabel:SetText(
            (english and "Delete" or "Löschen")
        )

        dialog.message:SetText(
            (english and "Do you want to permanently delete setup " or "Möchtest du das Setup ")
            .. "|cFFD700"
            .. tostring(data.setupName)
            .. (english and "|r?\n\n" or "|r endgültig löschen?\n\n")
            .. (english and "Page: " or "Seite: ")
            .. tostring(data.pageName)
        )

        dialog.warning:SetText(
            (english and "The entire setup bar and all " or "Die gesamte Setup-Leiste und alle ")
            .. (english and "saved contents will be " or "gespeicherten Inhalte werden ")
            .. (english and "permanently deleted." or "unwiderruflich gelöscht.")
        )

        dialog.details:SetText(
            (english and "Equipment, both skill bars, " or "Ausrüstung, beide Waffenleisten, ")
            .. (english and "champion points, buff food, " or "Championpunkte, Bufffood, ")
            .. (english and "notes and additional data.\n\n" or "Notizen und Zusatzdaten.\n\n")
            .. (english and "|cFFD700All other setups " or "|cFFD700Alle anderen Setups ")
            .. (english and "and pages remain intact.|r\n\n" or "und Seiten bleiben erhalten.|r\n\n")
            .. (english and "Your currently equipped " or "Dein aktuell ausgerüsteter ")
            .. (english and "character remains unchanged." or "Charakter bleibt unverändert.")
        )

    else
        dialog.titleLabel:SetText(
            (english and "RESET SETUP" or "SETUP ZURÜCKSETZEN")
        )

        dialog.confirmButton.textLabel:SetText(
            (english and "Reset" or "Zurücksetzen")
        )

        dialog.message:SetText(
            (english and "Do you want to reset setup " or "Möchtest du das Setup ")
            .. "|cFFD700"
            .. tostring(data.setupName)
            .. (english and "|r?\n\n" or "|r wirklich zurücksetzen?\n\n")
            .. (english and "Page: " or "Seite: ")
            .. tostring(data.pageName)
        )

        dialog.warning:SetText(
            (english and "All saved contents of this " or "Alle gespeicherten Inhalte dieser ")
            .. (english and "bar will be deleted." or "Leiste werden gelöscht.")
        )

        dialog.details:SetText(
            (english and "Equipment, both skill bars, " or "Ausrüstung, beide Waffenleisten, ")
            .. (english and "champion points, buff food, " or "Championpunkte, Bufffood, ")
            .. (english and "notes and additional data.\n\n" or "Notizen und Zusatzdaten.\n\n")
            .. (english and "|cFFD700Name, bar and page " or "|cFFD700Name, Leiste und Seite ")
            .. (english and "remain intact.|r\n\n" or "bleiben erhalten.|r\n\n")
            .. (english and "Your currently equipped " or "Dein aktuell ausgerüsteter ")
            .. (english and "character remains unchanged." or "Charakter bleibt unverändert.")
        )
    end

    LayoutResetDialog(dialog)
    PositionResetDialog(dialog)

    dialog:SetHidden(false)
    dialog:SetDrawTier(DT_HIGH)
    dialog:SetDrawLayer(DL_OVERLAY)
    dialog:SetDrawLevel(200)

    if type(dialog.BringWindowToTop) == "function" then
        dialog:BringWindowToTop()
    end

    return true
end

local function OpenResetDialog(index)
    return OpenSetupDialog(index, "reset")
end

local function OpenDeleteDialog(index)
    return OpenSetupDialog(index, "delete")
end

-- ========================================
-- RESET FUNKTION
-- ========================================

function RMS.ResetSetup(index)
    return OpenResetDialog(index)
end

-- ========================================
-- GRAFISCHE ELEMENTE
-- ========================================

local function CreateGraphicPart(
    button, x, y, width, height
)
    local index = #button.graphicParts + 1

    local part = WM:CreateControl(
        button:GetName() .. "Part" .. index,
        button,
        CT_BACKDROP
    )

    part:SetDimensions(width, height)
    part:SetAnchor(CENTER, button, CENTER, x, y)
    part:SetDrawLayer(DL_OVERLAY)
    part:SetDrawLevel(77)
    part:SetMouseEnabled(false)
    part:SetEdgeColor(0, 0, 0, 0)
    part:SetCenterColor(0.9, 0.15, 0.15, 1)

    button.graphicParts[index] = part

    return part
end

-- ========================================
-- ROTEN MUELLEIMER ZEICHNEN
-- ========================================

local function CreateTrashGraphic(button)
    CreateGraphicPart(button, 0, -6, 14, 2)
    CreateGraphicPart(button, 0, -9, 6, 2)
    CreateGraphicPart(button, -5, 2, 2, 12)
    CreateGraphicPart(button, 5, 2, 2, 12)
    CreateGraphicPart(button, 0, 8, 12, 2)
    CreateGraphicPart(button, -1.5, 2, 1, 7)
    CreateGraphicPart(button, 1.5, 2, 1, 7)
end

-- ========================================
-- MUELLEIMERFARBE
-- ========================================

local function UpdateButtonColor(button)
    local setup = RMS.GetSetup(button.setupIndex)
    local available = HasSetupData(setup) and not IsBusy()

    local red = 0.9
    local green = 0.15
    local blue = 0.15

    if not available then
        red = 0.35
        green = 0.07
        blue = 0.07

    elseif button.isHovered then
        red = 1
        green = 0.35
        blue = 0.35
    end

    for _, part in ipairs(button.graphicParts) do
        part:SetCenterColor(red, green, blue, 1)
    end
end

-- ========================================
-- MUELLEIMER PRO SETUP
-- ========================================

local function CreateResetButton(card, index)
    if card.resetButton then
        return card.resetButton
    end

    local button = WM:CreateControl(
        card:GetName() .. "ResetButton",
        card,
        CT_BUTTON
    )

    local size = RMS.ResetSettings.buttonSize

    button:SetDimensions(size, size)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(76)
    button:SetMouseEnabled(true)

    button.setupIndex = index
    button.graphicParts = {}
    button.isHovered = false

    CreateTrashGraphic(button)

    button:SetHandler("OnMouseEnter", function(self)
        self.isHovered = true

        UpdateButtonColor(self)

        local setup = RMS.GetSetup(self.setupIndex)

        local text =
            "Setup zurücksetzen\n\n"
            .. "Nur die gespeicherten Inhalte "
            .. "dieser Leiste löschen.\n\n"
            .. "Name und Seite bleiben erhalten."

        if not HasSetupData(setup) then
            text = "Dieses Setup ist bereits leer."

        elseif IsBusy() then
            text = "Ein Vorgang läuft bereits."
        end

        UI.ShowTooltip(self, text)
    end)

    button:SetHandler("OnMouseExit", function(self)
        self.isHovered = false

        UpdateButtonColor(self)
        UI.HideTooltip()
    end)

    button:SetHandler("OnClicked", function(self, mouseButton)
        if mouseButton
            and mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then
            return
        end

        OpenResetDialog(self.setupIndex)
    end)

    button:SetHandler("OnMouseWheel", function(self, delta)
        UI.ScrollBy(-delta * UI.GetScrollStep())
    end)

    card.resetButton = button

    return button
end

-- ========================================
-- ROTES X FARBE
-- ========================================

local function UpdateDeleteButtonColor(button)
    local data = GetResetData(button.setupIndex)

    local available =
        CanDeleteSetup(data)
        and not IsBusy()
        and not IsUnitInCombat("player")
        and not IsUnitDead("player")

    if not available then
        button.icon:SetColor(0.35, 0.07, 0.07, 1)

    elseif button.isHovered then
        button.icon:SetColor(1, 0.35, 0.35, 1)

    else
        button.icon:SetColor(0.9, 0.15, 0.15, 1)
    end
end

-- ========================================
-- ROTES X PRO SETUP
-- ========================================

local function CreateDeleteButton(card, index)
    if card.deleteButton then
        return card.deleteButton
    end

    local button = WM:CreateControl(
        card:GetName() .. "DeleteButton",
        card,
        CT_BUTTON
    )

    local size = RMS.ResetSettings.buttonSize

    button:SetDimensions(size, size)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(76)
    button:SetMouseEnabled(true)
    button:SetHidden(true)

    button.setupIndex = index
    button.isHovered = false

    local icon = WM:CreateControl(
        button:GetName() .. "Icon",
        button,
        CT_LABEL
    )

    icon:SetAnchorFill(button)
    icon:SetFont("ZoFontWinH2")
    icon:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    icon:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    icon:SetText("X")
    icon:SetColor(0.9, 0.15, 0.15, 1)
    icon:SetMouseEnabled(false)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(77)

    button.icon = icon

    button:SetHandler("OnMouseEnter", function(self)
        self.isHovered = true

        UpdateDeleteButtonColor(self)

        UI.ShowTooltip(
            self,
            "Setup endgültig löschen\n\n"
            .. "Die gesamte Setup-Leiste und alle "
            .. "gespeicherten Inhalte entfernen.\n\n"
            .. "Nur selbst hinzugefügte Setups "
            .. "können gelöscht werden."
        )
    end)

    button:SetHandler("OnMouseExit", function(self)
        self.isHovered = false

        UpdateDeleteButtonColor(self)
        UI.HideTooltip()
    end)

    button:SetHandler("OnClicked", function(self, mouseButton)
        if mouseButton
            and mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then
            return
        end

        OpenDeleteDialog(self.setupIndex)
    end)

    button:SetHandler("OnMouseWheel", function(self, delta)
        UI.ScrollBy(-delta * UI.GetScrollStep())
    end)

    card.deleteButton = button

    return button
end

-- ========================================
-- MUELLEIMER UND X NEBEN SETUPNAMEN
-- ========================================

function UI.RefreshSetupResetButtons()
    if not UI.cards then
        return
    end

    local ready = IsReady()
    local count = 0

    if ready then
        count = RMS.GetVisibleSetupCount()
    end

    for index, card in ipairs(UI.cards) do
        if ready and index <= count then
            local button = CreateResetButton(card, index)
            local setup = RMS.GetSetup(index)

            button.setupIndex = index

            local data = GetResetData(index)
            local canDelete = CanDeleteSetup(data)

            local maxTitleWidth = card.raidTitleMaxWidth

            if type(maxTitleWidth) ~= "number" then
                maxTitleWidth = card:GetWidth() - 65
            end

            -- Platz fuer das zusaetzliche X reservieren.

            if canDelete then
                maxTitleWidth = maxTitleWidth
                    - RMS.ResetSettings.buttonSize
                    - RMS.ResetSettings.buttonSpacing
            end

            maxTitleWidth = math.max(1, maxTitleWidth)

            card.title:SetWidth(maxTitleWidth)

            local textWidth = card.title:GetTextWidth()

            local titleWidth = math.max(
                1,
                math.min(
                    math.ceil(textWidth) + 2,
                    maxTitleWidth
                )
            )

            card.title:SetWidth(titleWidth)

            button:ClearAnchors()

            button:SetAnchor(
                LEFT,
                card.title,
                RIGHT,
                RMS.ResetSettings.buttonSpacing,
                0
            )

            button:SetHidden(setup == nil)

            UpdateButtonColor(button)

            -- Rotes X nur bei Loeschfreigabe anzeigen.

            if canDelete and setup then
                local deleteButton =
                    CreateDeleteButton(card, index)

                deleteButton.setupIndex = index

                deleteButton:ClearAnchors()

                deleteButton:SetAnchor(
                    LEFT,
                    button,
                    RIGHT,
                    RMS.ResetSettings.buttonSpacing,
                    0
                )

                deleteButton:SetHidden(false)

                UpdateDeleteButtonColor(deleteButton)

            elseif card.deleteButton then
                card.deleteButton:SetHidden(true)
            end

        else
            if card.resetButton then
                card.resetButton:SetHidden(true)
            end

            if card.deleteButton then
                card.deleteButton:SetHidden(true)
            end
        end
    end
end

-- ========================================
-- MATRIX LAYOUT ERWEITERN
-- ========================================

function UI.UpdateMatrixLayout(...)
    local result = OriginalUpdateMatrixLayout(...)

    UI.RefreshSetupResetButtons()

    return result
end

-- ========================================
-- DATEIENDE
-- ========================================
function RMS.OpenSetupDeleteDialog(index)
    return OpenDeleteDialog(index)
end