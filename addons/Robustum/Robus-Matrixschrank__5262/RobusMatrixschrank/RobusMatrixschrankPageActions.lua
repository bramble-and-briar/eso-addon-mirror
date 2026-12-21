local RMS = RobusMatrixschrank
local UI = RMS.UI
local WM = WINDOW_MANAGER

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.5.10.2
-- SETUP NAMENSVERWALTUNG
-- ========================================

RMS.PageActionSettings = {

    enabled = true,

    buttonSize = 34,
    renameButtonSize = 24,

    buttonSpacing = 6,

    plusColor = {0.15, 1, 0.15, 1},
    renameColor = {1, 0.80, 0.20, 1},

}

local OriginalInitialize =
    UI.Initialize

local OriginalRefreshPageSelector =
    UI.RefreshPageSelector

local OriginalUpdateMatrixLayout =
    UI.UpdateMatrixLayout

local OriginalRefreshMatrix =
    UI.RefreshMatrix

local OriginalToggle =
    UI.Toggle

-- ========================================
-- VERFUEGBARKEIT
-- ========================================

local function IsReady()

    return RMS.PageActionSettings.enabled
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

local function ShowStatus(message, success)

    RMS.ShowStatus(
        tostring(message),
        success == true
    )

end

-- ========================================
-- AKTUELLE SEITE
-- ========================================

local function GetCurrentPage()

    if not IsReady() then
        return nil
    end

    local raidKey =
        RMS.GetSelectedRaid()

    local page =
        RMS.GetSelectedRaidPage(raidKey)

    if not page then
        return nil
    end

    return raidKey, page

end

-- ========================================
-- MENUES SCHLIESSEN
-- ========================================

local function CloseMenus()

    UI.HideTooltip()

    if UI.CloseRaidSelector then
        UI.CloseRaidSelector()
    end

    if UI.ClosePageSelector then
        UI.ClosePageSelector()
    end

end

-- ========================================
-- GRAFISCHE ELEMENTE
-- ========================================

local function CreateGraphicPart(
    button,
    x,
    y,
    width,
    height,
    level
)

    local index =
        #button.graphicParts + 1

    local part = WM:CreateControl(

        button:GetName()
            .. "GraphicPart"
            .. index,

        button,

        CT_BACKDROP

    )

    part:SetDimensions(
        width,
        height
    )

    part:SetAnchor(

        CENTER,
        button,
        CENTER,
        x,
        y

    )

    part:SetDrawLayer(DL_OVERLAY)

    part:SetDrawLevel(
        level or 74
    )

    part:SetMouseEnabled(false)

    part:SetEdgeColor(
        0, 0, 0, 0
    )

    part:SetCenterColor(
        1, 1, 1, 1
    )

    button.graphicParts[index] =
        part

    return part

end

-- ========================================
-- SILBERNER KREISRAHMEN
-- ========================================

local function CreateSilverRing(button)

    if button.silverRing then
        return
    end

    button.silverRing = {}

    local radius =
        button:GetWidth() / 2 - 2

    local segments = 48

    for index = 0, segments - 1 do

        local angle =
            index * math.pi * 2 / segments

        local x =
            math.cos(angle) * radius

        local y =
            math.sin(angle) * radius

        local part = WM:CreateControl(

            button:GetName()
                .. "SilverRing"
                .. index,

            button,

            CT_BACKDROP

        )

        part:SetDimensions(3, 3)

        part:SetAnchor(

            CENTER,
            button,
            CENTER,
            x,
            y

        )

        part:SetDrawLayer(DL_OVERLAY)
        part:SetDrawLevel(73)
        part:SetMouseEnabled(false)

        part:SetEdgeColor(
            0, 0, 0, 0
        )

        local shade =
            0.65
            + 0.30
                * (
                    1 - math.sin(angle)
                ) / 2

        part:SetCenterColor(

            shade,
            shade,
            math.min(1, shade + 0.04),
            1

        )

        button.silverRing[
            #button.silverRing + 1
        ] = part

    end

end

-- ========================================
-- GRUENES PLUS
-- ========================================

local function CreatePlusGraphic(button)

    CreateGraphicPart(

        button,
        0, 0,
        18, 4

    )

    CreateGraphicPart(

        button,
        0, 0,
        4, 18

    )

end

-- ========================================
-- KLEINE GOLDENE FEDER
-- ========================================

local function CreateRenameGraphic(button)

    for index = 0, 10 do

        local x =
            -6 + index * 1.2

        local y =
            6 - index * 1.2

        CreateGraphicPart(

            button,
            x,
            y,
            2,
            2

        )

        if index >= 3
            and index <= 8 then

            local width =
                math.max(

                    2,

                    4 - math.abs(index - 6)
                        * 0.5

                )

            CreateGraphicPart(

                button,
                x - 1.5,
                y - 1.5,
                width,
                2

            )

            CreateGraphicPart(

                button,
                x + 1.5,
                y + 1.5,
                2,
                width

            )

        end

    end

end

-- ========================================
-- SYMBOLFARBEN
-- ========================================

local function UpdateGraphicColor(button)

    if not button
        or not button.graphicParts
        or not button.graphicColor then

        return

    end

    local color =
        button.graphicColor

    local multiplier = 1

    if not button.actionAvailable then

        multiplier = 0.35

    elseif button.isHovered then

        multiplier = 1.25

    end

    for _, part in ipairs(
        button.graphicParts
    ) do

        part:SetCenterColor(

            math.min(
                1,
                color[1] * multiplier
            ),

            math.min(
                1,
                color[2] * multiplier
            ),

            math.min(
                1,
                color[3] * multiplier
            ),

            color[4]

        )

    end

end

-- ========================================
-- PLUS SCHALTFLAECHEN GESTALTEN
-- ========================================

local function StylePlusButton(button)

    if not button
        or button.roundStyleApplied then

        return

    end

    local size =
        RMS.PageActionSettings.buttonSize

    button:SetDimensions(size, size)

    for index = 1, button:GetNumChildren() do

        local child =
            button:GetChild(index)

        if child then
            child:SetHidden(true)
        end

    end

    button.graphicParts = {}

    button.graphicColor =
        RMS.PageActionSettings.plusColor

    button.actionAvailable = true
    button.isHovered = false

    CreateSilverRing(button)
    CreatePlusGraphic(button)

    local originalEnter =
        button:GetHandler("OnMouseEnter")

    local originalExit =
        button:GetHandler("OnMouseExit")

    button:SetHandler(

        "OnMouseEnter",

        function(self, ...)

            if originalEnter then
                originalEnter(self, ...)
            end

            self.isHovered = true

            UpdateGraphicColor(self)

        end

    )

    button:SetHandler(

        "OnMouseExit",

        function(self, ...)

            if originalExit then
                originalExit(self, ...)
            end

            self.isHovered = false

            UpdateGraphicColor(self)

        end

    )

    button.roundStyleApplied = true

    UpdateGraphicColor(button)

end

-- ========================================
-- UMBENENNUNGSFENSTER SCHLIESSEN
-- ========================================

function UI.CloseSetupRenameWindow()

    local window =
        UI.setupRenameWindow

    if not window then
        return
    end

    if window.editBox then

        window.editBox:LoseFocus()

    end

    window.renameData = nil

    window:SetHidden(true)

end

-- ========================================
-- UMBENENNUNGSZIEL PRUEFEN
-- ========================================

local function ValidateRenameData(data)

    if not IsReady() then

        return false,
            "Seitenverwaltung nicht bereit."

    end

    if IsBusy() then

        return false,
            "Ein Vorgang läuft bereits."

    end

    if type(data) ~= "table" then

        return false,
            "Setup-Daten fehlen."

    end

    local raidKey, page =
        GetCurrentPage()

    if raidKey ~= data.raidKey
        or not page
        or page.id ~= data.pageId
        or page ~= data.pageReference then

        return false,
            "Die Seitenauswahl wurde geändert."

    end

    local setup =
        page.setups[data.setupIndex]

    if not setup
        or setup ~= data.setupReference then

        return false,
            "Das Setup wurde geändert."

    end

    if setup.name ~= data.oldName then

        return false,
            "Der Setup-Name wurde geändert."

    end

    if not RMS.CanRenameRaidPageSetup(

        raidKey,
        page.id,
        data.setupIndex

    ) then

        return false,
            "Dieser Raid-Name ist geschützt."

    end

    return true

end

-- ========================================
-- NAMEN SPEICHERN
-- ========================================

local function ConfirmSetupRename()

    local window =
        UI.setupRenameWindow

    if not window
        or window:IsHidden() then

        return

    end

    local data =
        window.renameData

    local valid, reason =
        ValidateRenameData(data)

    if not valid then

        UI.CloseSetupRenameWindow()

        ShowStatus(
            reason,
            false
        )

        return

    end

    -- Direkter Zugriff auf das eigene
    -- Eingabefeld statt ESO Dialog EditBox.

    local name =
        window.editBox:GetText()

    if type(name) ~= "string" then

        window.errorLabel:SetText(
            "Ungültige Namenseingabe."
        )

        return

    end

    name =
        name:match("^%s*(.-)%s*$")

    if name == "" then

        window.errorLabel:SetText(
            "Bitte einen Namen eingeben."
        )

        return

    end

    local success, result =
        RMS.RenameRaidPageSetup(

            data.raidKey,
            data.pageId,
            data.setupIndex,
            name

        )

    if not success then

        window.errorLabel:SetText(
            tostring(result)
        )

        return

    end

    UI.CloseSetupRenameWindow()

    UI.RefreshMatrix()
    UI.UpdateScrollLayout()

    ShowStatus(

        "Setup umbenannt: " .. result,

        true

    )

end

-- ========================================
-- EINGABEFENSTER BUTTONS
-- ========================================

local function CreateDialogButton(
    parent,
    name,
    text,
    color,
    callback
)

    local button = WM:CreateControl(

        name,
        parent,
        CT_BUTTON

    )

    button:SetDimensions(130, 32)

    button:SetMouseEnabled(true)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(105)

    local background = WM:CreateControl(

        name .. "Background",
        button,
        CT_BACKDROP

    )

    background:SetAnchorFill(button)

    background:SetDrawLayer(DL_OVERLAY)
    background:SetDrawLevel(106)

    background:SetCenterColor(

        color[1] * 0.15,
        color[2] * 0.15,
        color[3] * 0.15,
        1

    )

    background:SetEdgeColor(

        color[1],
        color[2],
        color[3],
        1

    )

    background:SetMouseEnabled(false)

    local label = WM:CreateControl(

        name .. "Label",
        button,
        CT_LABEL

    )

    label:SetAnchorFill(button)

    label:SetFont(
        "ZoFontGame"
    )

    label:SetHorizontalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetVerticalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetText(text)

    label:SetColor(

        color[1],
        color[2],
        color[3],
        1

    )

    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(107)

    label:SetMouseEnabled(false)

    button:SetHandler(

        "OnMouseEnter",

        function()

            background:SetCenterColor(

                color[1] * 0.30,
                color[2] * 0.30,
                color[3] * 0.30,
                1

            )

        end

    )

    button:SetHandler(

        "OnMouseExit",

        function()

            background:SetCenterColor(

                color[1] * 0.15,
                color[2] * 0.15,
                color[3] * 0.15,
                1

            )

        end

    )

    button:SetHandler(

        "OnClicked",

        function(self, mouseButton)

            if mouseButton
                and mouseButton
                    ~= MOUSE_BUTTON_INDEX_LEFT then

                return

            end

            callback()

        end

    )

    return button

end

-- ========================================
-- EIGENES UMBENENNUNGSFENSTER
-- ========================================

function UI.CreateSetupRenameWindow()

    if UI.setupRenameWindow then
        return UI.setupRenameWindow
    end

    if not UI.window then
        return nil
    end

    -- Hintergrund blockiert Mausklicks
    -- auf die darunterliegenden Setups.

    local overlay = WM:CreateControl(

        "RMSSetupRenameOverlay",
        UI.window,
        CT_CONTROL

    )

    overlay:SetAnchorFill(UI.window)

    overlay:SetMouseEnabled(true)

    overlay:SetDrawLayer(DL_OVERLAY)
    overlay:SetDrawLevel(100)

    overlay:SetHidden(true)

    local shade = WM:CreateControl(

        "RMSSetupRenameShade",
        overlay,
        CT_BACKDROP

    )

    shade:SetAnchorFill(overlay)

    shade:SetCenterColor(
        0, 0, 0, 0.75
    )

    shade:SetEdgeColor(
        0, 0, 0, 0
    )

    shade:SetDrawLayer(DL_OVERLAY)
    shade:SetDrawLevel(101)

    shade:SetMouseEnabled(false)

    -- ====================================
    -- SILBERNER FENSTERRAHMEN
    -- ====================================

    local panel = WM:CreateControl(

        "RMSSetupRenamePanel",
        overlay,
        CT_BACKDROP

    )

    panel:SetDimensions(400, 220)

    panel:SetAnchor(

        CENTER,
        overlay,
        CENTER,
        0,
        0

    )

    panel:SetCenterColor(
        0.035, 0.035, 0.045, 1
    )

    panel:SetEdgeColor(
        0.75, 0.75, 0.80, 1
    )

    panel:SetDrawLayer(DL_OVERLAY)
    panel:SetDrawLevel(102)

    panel:SetMouseEnabled(true)

    -- ====================================
    -- TITEL
    -- ====================================

    local title = WM:CreateControl(

        "RMSSetupRenameTitle",
        panel,
        CT_LABEL

    )

    title:SetAnchor(

        TOP,
        panel,
        TOP,
        0,
        15

    )

    title:SetFont(
        "ZoFontWinH2"
    )

    title:SetText(
        "Setup umbenennen"
    )

    title:SetColor(
        1, 0.80, 0.20, 1
    )

    title:SetDrawLayer(DL_OVERLAY)
    title:SetDrawLevel(104)

    -- ====================================
    -- BESCHREIBUNG
    -- ====================================

    local description = WM:CreateControl(

        "RMSSetupRenameDescription",
        panel,
        CT_LABEL

    )

    description:SetAnchor(

        TOPLEFT,
        panel,
        TOPLEFT,
        25,
        55

    )

    description:SetFont(
        "ZoFontGame"
    )

    description:SetText(
        "Neuer Setup-Name:"
    )

    description:SetColor(
        0.9, 0.9, 0.9, 1
    )

    description:SetDrawLayer(DL_OVERLAY)
    description:SetDrawLevel(104)

    -- ====================================
    -- EINGABEFELD HINTERGRUND
    -- ====================================

    local editBackground = WM:CreateControl(

        "RMSSetupRenameEditBackground",
        panel,
        CT_BACKDROP

    )

    editBackground:SetDimensions(
        350, 36
    )

    editBackground:SetAnchor(

        TOP,
        panel,
        TOP,
        0,
        80

    )

    editBackground:SetCenterColor(
        0.10, 0.10, 0.12, 1
    )

    editBackground:SetEdgeColor(
        0.65, 0.65, 0.70, 1
    )

    editBackground:SetDrawLayer(DL_OVERLAY)
    editBackground:SetDrawLevel(104)

    -- ====================================
    -- DIREKTES TEXTEINGABEFELD
    -- ====================================

    local editBox = WM:CreateControl(

        "RMSSetupRenameEditBox",
        editBackground,
        CT_EDITBOX

    )

    editBox:SetAnchor(

        TOPLEFT,
        editBackground,
        TOPLEFT,
        8,
        3

    )

    editBox:SetAnchor(

        BOTTOMRIGHT,
        editBackground,
        BOTTOMRIGHT,
        -8,
        -3

    )

    editBox:SetFont(
        "ZoFontGame"
    )

    editBox:SetColor(
        1, 1, 1, 1
    )

    editBox:SetMaxInputChars(

        RMS.RaidPageSettings.maxSetupNameLength
            or 100

    )

    editBox:SetMouseEnabled(true)

    editBox:SetDrawLayer(DL_OVERLAY)
    editBox:SetDrawLevel(105)

    -- ====================================
    -- FEHLERMELDUNG
    -- ====================================

    local errorLabel = WM:CreateControl(

        "RMSSetupRenameError",
        panel,
        CT_LABEL

    )

    errorLabel:SetAnchor(

        TOP,
        panel,
        TOP,
        0,
        125

    )

    errorLabel:SetDimensions(
        350, 35
    )

    errorLabel:SetFont(
        "ZoFontGameSmall"
    )

    errorLabel:SetHorizontalAlignment(
        TEXT_ALIGN_CENTER
    )

    errorLabel:SetColor(
        1, 0.20, 0.20, 1
    )

    errorLabel:SetText("")

    errorLabel:SetDrawLayer(DL_OVERLAY)
    errorLabel:SetDrawLevel(104)

    -- ====================================
    -- SPEICHERN
    -- ====================================

    local saveButton = CreateDialogButton(

        panel,

        "RMSSetupRenameSave",

        "Speichern",

        {0.20, 1, 0.20},

        ConfirmSetupRename

    )

    saveButton:SetAnchor(

        BOTTOMLEFT,
        panel,
        BOTTOMLEFT,
        35,
        -20

    )

    -- ====================================
    -- ABBRECHEN
    -- ====================================

    local cancelButton = CreateDialogButton(

        panel,

        "RMSSetupRenameCancel",

        "Abbrechen",

        {1, 0.25, 0.25},

        UI.CloseSetupRenameWindow

    )

    cancelButton:SetAnchor(

        BOTTOMRIGHT,
        panel,
        BOTTOMRIGHT,
        -35,
        -20

    )

    -- ====================================
    -- TASTATUR
    -- ====================================

    editBox:SetHandler(

        "OnEnter",

        function()

            ConfirmSetupRename()

        end

    )

    editBox:SetHandler(

        "OnEscape",

        function()

            UI.CloseSetupRenameWindow()

        end

    )

    editBox:SetHandler(

        "OnTextChanged",

        function()

            errorLabel:SetText("")

        end

    )

    overlay.panel = panel
    overlay.editBox = editBox
    overlay.errorLabel = errorLabel

    overlay.renameData = nil

    UI.setupRenameWindow = overlay

    return overlay

end

-- ========================================
-- UMBENENNUNGSFENSTER OEFFNEN
-- ========================================

function UI.OpenSetupRenameWindow(index)

    if not IsReady()
        or IsBusy() then

        return

    end

    local raidKey, page =
        GetCurrentPage()

    if not raidKey or not page then
        return
    end

    local setup =
        page.setups[index]

    if not setup then
        return
    end

    if not RMS.CanRenameRaidPageSetup(

        raidKey,
        page.id,
        index

    ) then

        ShowStatus(

            "Dieser Raid-Name ist geschützt.",

            false

        )

        return

    end

    local window =
        UI.CreateSetupRenameWindow()

    if not window then

        ShowStatus(

            "Namenseingabe nicht verfügbar.",

            false

        )

        return

    end

    CloseMenus()

    window.renameData = {

        raidKey = raidKey,
        pageId = page.id,
        pageReference = page,

        setupIndex = index,
        setupReference = setup,

        oldName = setup.name,

    }

    window.errorLabel:SetText("")

    window.editBox:SetText(
        setup.name or ""
    )

    window:SetHidden(false)

    window.editBox:TakeFocus()

end

-- ========================================
-- GOLDENE FEDER ERSTELLEN
-- ========================================

local function CreateSetupRenameButton(
    card,
    index
)

    if card.renameSetupButton then

        return card.renameSetupButton

    end

    local button = WM:CreateControl(

        card:GetName()
            .. "RenameSetupButton",

        card,

        CT_BUTTON

    )

    local size =
        RMS.PageActionSettings.renameButtonSize

    button:SetDimensions(size, size)

    button:SetMouseEnabled(true)

    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(70)

    button.graphicParts = {}

    button.graphicColor =
        RMS.PageActionSettings.renameColor

    button.actionAvailable = true
    button.isHovered = false

    button.setupIndex = index

    CreateSilverRing(button)
    CreateRenameGraphic(button)

    UpdateGraphicColor(button)

    button:SetHandler(

        "OnMouseEnter",

        function(self)

            self.isHovered = true

            UpdateGraphicColor(self)

            UI.ShowTooltip(

                self,

                "Setup umbenennen\n\n"
                    .. "Gespeicherte Inhalte "
                    .. "bleiben erhalten."

            )

        end

    )

    button:SetHandler(

        "OnMouseExit",

        function(self)

            self.isHovered = false

            UpdateGraphicColor(self)

            UI.HideTooltip()

        end

    )

    button:SetHandler(

        "OnClicked",

        function(self, mouseButton)

            if mouseButton
                and mouseButton
                    ~= MOUSE_BUTTON_INDEX_LEFT then

                return

            end

            if not self.actionAvailable
                or IsBusy() then

                return

            end

            UI.OpenSetupRenameWindow(
                self.setupIndex
            )

        end

    )

    card.renameSetupButton = button

    return button

end

-- ========================================
-- UMBENENNBARE LEISTEN AKTUALISIEREN
-- ========================================

function UI.RefreshSetupRenameButtons()

    if type(UI.cards) ~= "table" then
        return
    end

    local raidKey, page =
        GetCurrentPage()

    for index, card in pairs(UI.cards) do

        if type(index) == "number"
            and card then

            local setup =
                page
                and page.setups[index]

            local allowed =
                raidKey ~= nil
                and page ~= nil
                and setup ~= nil
                and not card:IsHidden()
                and RMS.CanRenameRaidPageSetup(

                    raidKey,
                    page.id,
                    index

                )

            if allowed then

                local button =
                    CreateSetupRenameButton(
                        card,
                        index
                    )

                button.setupIndex = index

                button.actionAvailable =
                    not IsBusy()

                button:ClearAnchors()

                -- Feder unten links innerhalb
                -- des Namensbereiches.
                -- Der rote Muelleimer bleibt
                -- neben dem Setup-Namen.

                button:SetAnchor(

                    BOTTOMLEFT,
                    card,
                    BOTTOMLEFT,
                    8,
                    -3

                )

                button:SetHidden(false)

                UpdateGraphicColor(button)

            elseif card.renameSetupButton then

                card.renameSetupButton:SetHidden(
                    true
                )

            end

        end

    end

end

-- ========================================
-- SEITENAKTIONEN AKTUALISIEREN
-- ========================================

function UI.RefreshPageActions()

    local raidKey, page =
        GetCurrentPage()

    local ready =
        raidKey ~= nil
        and page ~= nil

    if UI.addPageButton then

        StylePlusButton(
            UI.addPageButton
        )

        local canAddPage =
            ready
            and #RMS.GetRaidPages(raidKey)
                < RMS.RaidPageSettings.maxPagesPerRaid
            and not IsBusy()

        UI.addPageButton.actionAvailable =
            canAddPage == true

        UpdateGraphicColor(
            UI.addPageButton
        )

    end

    if UI.addSetupButton then

        StylePlusButton(
            UI.addSetupButton
        )

        local canAddSetup =
            ready
            and #page.setups
                < RMS.RaidPageSettings.maxSetupsPerPage
            and not IsBusy()

        UI.addSetupButton.actionAvailable =
            canAddSetup == true

        UpdateGraphicColor(
            UI.addSetupButton
        )

    end

    UI.RefreshSetupRenameButtons()

end

-- ========================================
-- OBERE SEITENSTEUERUNG
-- ========================================

function UI.CreatePageActions()

    if not UI.pageSelector
        or not UI.addPageButton then

        return

    end

    local settings =
        RMS.PageActionSettings

    local pageSettings =
        RMS.PageUISettings

    -- Nur das gruene Plus bleibt.

    StylePlusButton(
        UI.addPageButton
    )

    if UI.addSetupButton then

        StylePlusButton(
            UI.addSetupButton
        )

    end

    -- Seitensteuerung neu zentrieren.

    local totalWidth =
        pageSettings.selectorWidth
        + 10
        + settings.buttonSize

    UI.pageSelector:SetDimensions(

        totalWidth,

        math.max(

            pageSettings.selectorHeight,

            settings.buttonSize

        )

    )

    UI.RefreshPageActions()

end

-- ========================================
-- UI INITIALISIERUNG
-- ========================================

function UI.Initialize(...)

    local result =
        OriginalInitialize(...)

    if RMS.PageActionSettings.enabled then

        UI.CreatePageActions()

    end

    return result

end

-- ========================================
-- SEITENAUSWAHL AKTUALISIEREN
-- ========================================

function UI.RefreshPageSelector(...)

    local result =
        OriginalRefreshPageSelector(...)

    UI.CloseSetupRenameWindow()

    UI.RefreshPageActions()

    return result

end

-- ========================================
-- MATRIX AKTUALISIEREN
-- ========================================

function UI.RefreshMatrix(...)

    local result =
        OriginalRefreshMatrix(...)

    UI.RefreshSetupRenameButtons()

    return result

end

-- ========================================
-- MATRIX LAYOUT AKTUALISIEREN
-- ========================================

function UI.UpdateMatrixLayout(...)

    local result =
        OriginalUpdateMatrixLayout(...)

    UI.RefreshSetupRenameButtons()

    return result

end

-- ========================================
-- FENSTER OEFFNEN UND SCHLIESSEN
-- ========================================

function UI.Toggle(...)

    UI.CloseSetupRenameWindow()

    local result =
        OriginalToggle(...)

    return result

end

-- ========================================
-- CHARAKTERWECHSEL
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_PageActions_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_PageActions_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        "RMSSetupRenameDeactivated",

        EVENT_PLAYER_DEACTIVATED,

        function()

            UI.CloseSetupRenameWindow()

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================