local RMS = RobusMatrixschrank
local UI = RMS.UI
local WM = WINDOW_MANAGER

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.5.6
-- HORIZONTALE SETUP LEISTEN
-- ========================================

RMS.RaidUISettings = {
    enabled = true,
    columns = 1,

    maxSlotSize = 30,
    slotSpacing = 3,
    groupSpacing = 12,

    cardWidth = 680,
    cardSpacing = 8,
    cardPadding = 8,

    titleWidth = 155,
    titleFontSize = 17,

    resetButtonSpace = 34,

    buttonWidth = 88,
    buttonHeight = 26,
    buttonGap = 5,

    sectionSpacing = 10,

    plusSize = 34,
    plusSpacing = 10,
}

local OriginalRefreshMatrix =
    UI.RefreshMatrix

local OriginalUpdateMatrixLayout =
    UI.UpdateMatrixLayout

local OriginalCreateScrollArea =
    UI.CreateScrollArea

local OriginalUpdateRaid =
    UI.UpdateRaid

local OriginalChangeRaid =
    UI.ChangeRaid

local OriginalToggle =
    UI.Toggle

-- ========================================
-- INTEGRATION PRUEFEN
-- ========================================

local function IsReady()

    return RMS.RaidUISettings.enabled
        and RMS.RaidIntegrationRuntime
        and RMS.RaidIntegrationRuntime.ready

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

local function GetVisibleCount()

    if not IsReady() then
        return RMS.matrix.maxSetups
    end

    return RMS.GetVisibleSetupCount()

end

-- ========================================
-- ALTE RAID PFEILE AUSBLENDEN
-- ========================================

function UI.UpdateRaidNavigation()

    local ready = IsReady()

    if UI.raidLeft then
        UI.raidLeft:SetHidden(ready)
    end

    if UI.raidRight then
        UI.raidRight:SetHidden(ready)
    end

end

-- ========================================
-- SCROLLBALKEN
-- ========================================

function UI.UpdateRaidScrollControls()

    if not UI.scrollArea
        or not UI.scrollBar then

        return

    end

    local ready = IsReady()

    local plus = _G["RMSScrollPlus"]
    local minus = _G["RMSScrollMinus"]

    if plus then
        plus:SetHidden(ready)
    end

    if minus then
        minus:SetHidden(ready)
    end

    UI.scrollBar:ClearAnchors()

    if ready then

        UI.scrollBar:SetAnchor(
            TOPLEFT,
            UI.scrollArea,
            TOPRIGHT,
            12,
            0
        )

        UI.scrollBar:SetAnchor(
            BOTTOMLEFT,
            UI.scrollArea,
            BOTTOMRIGHT,
            12,
            0
        )

    elseif plus and minus then

        UI.scrollBar:SetAnchor(
            TOP,
            plus,
            BOTTOM,
            0,
            5
        )

        UI.scrollBar:SetAnchor(
            BOTTOM,
            minus,
            TOP,
            0,
            -5
        )

    end

end

-- ========================================
-- SILBERNER SETUP RAHMEN
-- ========================================

local function CreateCardBackground(card)

    if card.raidBackground then
        return
    end

    local background = WM:CreateControl(
        card:GetName() .. "RaidBackground",
        card,
        CT_BACKDROP
    )

    background:SetAnchorFill(card)

    background:SetCenterColor(
        0.025, 0.025, 0.025, 0.96
    )

    background:SetEdgeTexture(
        nil, 1, 1, 1
    )

    background:SetEdgeColor(
        0.65, 0.67, 0.70, 1
    )

    background:SetDrawLayer(DL_BACKGROUND)
    background:SetDrawLevel(1)
    background:SetMouseEnabled(false)

    card.raidBackground = background

    -- Zweiter innerer Silberrahmen.

    local inner = WM:CreateControl(
        card:GetName() .. "RaidInnerFrame",
        card,
        CT_BACKDROP
    )

    inner:SetAnchor(
        TOPLEFT,
        card,
        TOPLEFT,
        3,
        3
    )

    inner:SetAnchor(
        BOTTOMRIGHT,
        card,
        BOTTOMRIGHT,
        -3,
        -3
    )

    inner:SetCenterColor(
        0, 0, 0, 0
    )

    inner:SetEdgeTexture(
        nil, 1, 1, 1
    )

    inner:SetEdgeColor(
        0.25, 0.27, 0.30, 1
    )

    inner:SetDrawLayer(DL_BACKGROUND)
    inner:SetDrawLevel(2)
    inner:SetMouseEnabled(false)

    card.raidInnerFrame = inner

end

-- ========================================
-- GRUENES PLUS
-- NEUES SETUP HINZUFUEGEN
-- ========================================

function UI.CreateAddSetupButton()

    if UI.addSetupButton
        or not UI.scrollContent then

        return

    end

    local size =
        RMS.RaidUISettings.plusSize

    local button = WM:CreateControl(
        "RMSAddSetupButton",
        UI.scrollContent,
        CT_BUTTON
    )

    button:SetDimensions(size, size)
    button:SetMouseEnabled(true)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(25)

    local background = WM:CreateControl(
        "RMSAddSetupButtonBackground",
        button,
        CT_BACKDROP
    )

    background:SetAnchorFill(button)

    background:SetCenterColor(
        0.025, 0.08, 0.025, 1
    )

    background:SetEdgeTexture(
        nil, 1, 1, 1
    )

    background:SetEdgeColor(
        0.55, 0.60, 0.55, 1
    )

    background:SetDrawLayer(DL_OVERLAY)
    background:SetDrawLevel(25)
    background:SetMouseEnabled(false)

    local label = WM:CreateControl(
        "RMSAddSetupButtonLabel",
        button,
        CT_LABEL
    )

    label:SetAnchorFill(button)

    label:SetFont(
        "$(BOLD_FONT)|26|soft-shadow-thick"
    )

    label:SetText("+")

    label:SetColor(
        0.1, 0.85, 0.1, 1
    )

    label:SetHorizontalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetVerticalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(26)

    button:SetHandler(
        "OnMouseEnter",
        function()

            label:SetColor(
                0.3, 1, 0.3, 1
            )

            background:SetEdgeColor(
                0.2, 1, 0.2, 1
            )

            UI.ShowTooltip(
                button,
                "Neue Setup-Leiste hinzufügen"
            )

        end
    )

    button:SetHandler(
        "OnMouseExit",
        function()

            label:SetColor(
                0.1, 0.85, 0.1, 1
            )

            background:SetEdgeColor(
                0.55, 0.60, 0.55, 1
            )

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

            if not IsReady()
                or IsBusy() then

                return

            end

            local success =
                RMS.AddCurrentRaidSetup()

            if success then

                UI.RefreshMatrix()
                UI.UpdateScrollLayout()

                UI.SetScroll(
                    UI.GetMaxScroll()
                )

            end

        end
    )

    button:SetHandler(
        "OnMouseWheel",
        function(self, delta)

            UI.ScrollBy(
                -delta * UI.GetScrollStep()
            )

        end
    )

    button:SetHidden(true)

    UI.addSetupButton = button

end

-- ========================================
-- SICHTBARE SETUP LEISTEN
-- ========================================

function UI.UpdateVisibleRaidCards()

    if not UI.scrollContent
        or not UI.cards then

        return

    end

    local count = GetVisibleCount()

    for index = #UI.cards + 1, count do

        UI.CreateMatrixCard(
            UI.scrollContent,
            index
        )

    end

    for index, card in ipairs(UI.cards) do

        card:SetHidden(index > count)

    end

end

-- ========================================
-- MATRIX AKTUALISIEREN
-- ========================================

function UI.RefreshMatrix()

    UI.UpdateVisibleRaidCards()

    OriginalRefreshMatrix()

    if UI.scrollContent then
        UI.UpdateScrollLayout()
    end

end

-- ========================================
-- LAYOUT ABMESSUNGEN BERECHNEN
-- ========================================

local function CalculateLayout()

    local settings =
        RMS.RaidUISettings

    local matrix =
        UI.matrix

    local availableWidth = math.max(
        1,
        UI.scrollArea:GetWidth()
    )

    local cardWidth = math.max(
        1,
        math.min(
            settings.cardWidth,
            availableWidth
                - matrix.padding * 2
        )
    )

    local padding =
        settings.cardPadding

    local sectionSpacing =
        settings.sectionSpacing

    local titleWidth =
        settings.titleWidth

    local buttonWidth =
        settings.buttonWidth

    local resetSpace =
        settings.resetButtonSpace

    local totalSpacing =
        (matrix.slotsPerRow - 1)
        * settings.slotSpacing
        + settings.groupSpacing

    -- Bei kleineren Fenstern zuerst
    -- den Namensbereich verkleinern.

    local desiredWidth =
        padding * 2
        + titleWidth
        + resetSpace
        + sectionSpacing * 2
        + buttonWidth
        + matrix.slotsPerRow
            * settings.maxSlotSize
        + totalSpacing

    if desiredWidth > cardWidth then

        titleWidth = math.max(
            90,
            titleWidth
                - (desiredWidth - cardWidth)
        )

    end

    -- Bei Bedarf auch die Buttons
    -- etwas schmaler darstellen.

    if cardWidth < 480 then

        buttonWidth = 76

        sectionSpacing = 6

    end

    local symbolAreaWidth =
        cardWidth
        - padding * 2
        - titleWidth
        - resetSpace
        - sectionSpacing * 2
        - buttonWidth

    local slotSize = math.min(
        settings.maxSlotSize,
        math.floor(
            (
                symbolAreaWidth
                - totalSpacing
            ) / matrix.slotsPerRow
        )
    )

    -- Bei sehr kleinen Fenstern wird
    -- auf ein zweizeiliges Layout gewechselt.

    local compactMode =
        slotSize < 20

    if compactMode then

        symbolAreaWidth =
            cardWidth
            - padding * 2
            - buttonWidth
            - sectionSpacing

        slotSize = math.max(
            1,
            math.min(
                settings.maxSlotSize,
                math.floor(
                    (
                        symbolAreaWidth
                        - totalSpacing
                    ) / matrix.slotsPerRow
                )
            )
        )

        titleWidth = math.max(
            1,
            cardWidth
                - padding * 2
                - resetSpace
        )

    end

    local symbolWidth =
        slotSize * matrix.slotsPerRow
        + totalSpacing

    local symbolHeight =
        slotSize * matrix.slotRows
        + (matrix.slotRows - 1)
            * settings.slotSpacing

    local buttonHeight =
        settings.buttonHeight

    local buttonGap =
        settings.buttonGap

    local bodyHeight = math.max(
        symbolHeight,
        buttonHeight * 2 + buttonGap
    )

    local headerHeight = 0

    if compactMode then
        headerHeight = 28
    end

    local cardHeight =
        padding * 2
        + bodyHeight
        + headerHeight

    local symbolX

    if compactMode then

        symbolX = padding
            + math.max(
                0,
                math.floor(
                    (
                        symbolAreaWidth
                        - symbolWidth
                    ) / 2
                )
            )

    else

        symbolX =
            padding
            + titleWidth
            + resetSpace
            + sectionSpacing
            + math.max(
                0,
                math.floor(
                    (
                        symbolAreaWidth
                        - symbolWidth
                    ) / 2
                )
            )

    end

    local symbolY =
        padding
        + headerHeight
        + math.floor(
            (bodyHeight - symbolHeight) / 2
        )

    local buttonY =
        padding
        + headerHeight
        + math.floor(
            (
                bodyHeight
                - buttonHeight * 2
                - buttonGap
            ) / 2
        )

    return {
        availableWidth = availableWidth,

        cardWidth = cardWidth,
        cardHeight = cardHeight,

        titleWidth = titleWidth,

        buttonWidth = buttonWidth,
        buttonHeight = buttonHeight,
        buttonGap = buttonGap,
        buttonY = buttonY,

        slotSize = slotSize,
        symbolX = symbolX,
        symbolY = symbolY,

        padding = padding,

        compactMode = compactMode,
    }

end

-- ========================================
-- BOSSNAME POSITIONIEREN
-- ========================================

local function PositionTitle(card, layout)

    local settings =
        RMS.RaidUISettings

    card.title:ClearAnchors()

    card.title:SetFont(
        "$(BOLD_FONT)|"
        .. settings.titleFontSize
        .. "|soft-shadow-thick"
    )

    card.title:SetWidth(
        layout.titleWidth
    )

    card.title:SetVerticalAlignment(
        TEXT_ALIGN_CENTER
    )

    card.title:SetHorizontalAlignment(
        TEXT_ALIGN_LEFT
    )

    if layout.compactMode then

        card.title:SetHeight(26)

        card.title:SetAnchor(
            TOPLEFT,
            card,
            TOPLEFT,
            layout.padding,
            2
        )

    else

        card.title:SetHeight(
            layout.cardHeight
                - layout.padding * 2
        )

        card.title:SetAnchor(
            LEFT,
            card,
            LEFT,
            layout.padding,
            0
        )

    end

    -- Fuer das Reset-Modul:
    -- Der Muellereimer darf nicht
    -- in die Skillfelder hineinragen.

    card.raidTitleMaxWidth =
        layout.titleWidth

end

-- ========================================
-- SPEICHERN UND ANWENDEN
-- ========================================

local function PositionActionButtons(
    card,
    layout
)

    local saveButton =
        card.saveButton

    local applyButton =
        card.applyButton
        or _G[
            card:GetName()
            .. "ApplyButton"
        ]

    if saveButton then

        saveButton:ClearAnchors()

        saveButton:SetDimensions(
            layout.buttonWidth,
            layout.buttonHeight
        )

        saveButton:SetAnchor(
            TOPRIGHT,
            card,
            TOPRIGHT,
            -layout.padding,
            layout.buttonY
        )

    end

    if applyButton then

        applyButton:ClearAnchors()

        applyButton:SetDimensions(
            layout.buttonWidth,
            layout.buttonHeight
        )

        applyButton:SetAnchor(
            TOPRIGHT,
            card,
            TOPRIGHT,
            -layout.padding,
            layout.buttonY
                + layout.buttonHeight
                + layout.buttonGap
        )

    end

end

-- ========================================
-- ORIGINAL ESO SKILLFELDER
-- UND KATEGORIESYMBOLE
-- ========================================

local function PositionSlots(card, layout)

    local settings =
        RMS.RaidUISettings

    local matrix =
        UI.matrix

    for row = 1, matrix.slotRows do

        for column = 1,
            matrix.slotsPerRow do

            local slot =
                card.slots[row][column]

            local slotX =
                layout.symbolX
                + (column - 1)
                    * (
                        layout.slotSize
                        + settings.slotSpacing
                    )

            -- Abstand zwischen den sechs
            -- Skills und den Kategorien.

            if column > 6 then

                slotX =
                    slotX
                    + settings.groupSpacing

            end

            local slotY =
                layout.symbolY
                + (row - 1)
                    * (
                        layout.slotSize
                        + settings.slotSpacing
                    )

            slot:ClearAnchors()

            slot:SetAnchor(
                TOPLEFT,
                card,
                TOPLEFT,
                slotX,
                slotY
            )

            slot:SetDimensions(
                layout.slotSize,
                layout.slotSize
            )

        end

    end

end

-- ========================================
-- HORIZONTALES MATRIX LAYOUT
-- ========================================

function UI.UpdateMatrixLayout()

    if not IsReady() then

        for _, card in ipairs(
            UI.cards or {}
        ) do

            if card.raidBackground then

                card.raidBackground:SetHidden(
                    true
                )

            end

            if card.raidInnerFrame then

                card.raidInnerFrame:SetHidden(
                    true
                )

            end

        end

        OriginalUpdateMatrixLayout()

        if UI.addSetupButton then

            UI.addSetupButton:SetHidden(
                true
            )

        end

        UI.UpdateRaidScrollControls()

        return

    end

    if not UI.scrollArea
        or not UI.scrollContent
        or not UI.cards then

        return

    end

    local settings =
        RMS.RaidUISettings

    local matrix =
        UI.matrix

    local layout =
        CalculateLayout()

    local count =
        GetVisibleCount()

    local x = math.max(
        0,
        math.floor(
            (
                layout.availableWidth
                - layout.cardWidth
            ) / 2
        )
    )

    -- ====================================
    -- EINZELNE SETUP LEISTEN
    -- ====================================

    for index, card in ipairs(UI.cards) do

        if index <= count then

            card:SetHidden(false)

            CreateCardBackground(card)

            card.raidBackground:SetHidden(
                false
            )

            card.raidInnerFrame:SetHidden(
                false
            )

            local y =
                matrix.padding
                + (index - 1)
                    * (
                        layout.cardHeight
                        + settings.cardSpacing
                    )

            card:ClearAnchors()

            card:SetAnchor(
                TOPLEFT,
                UI.scrollContent,
                TOPLEFT,
                x,
                y
            )

            card:SetDimensions(
                layout.cardWidth,
                layout.cardHeight
            )

            PositionTitle(
                card,
                layout
            )

            PositionActionButtons(
                card,
                layout
            )

            PositionSlots(
                card,
                layout
            )

        else

            card:SetHidden(true)

        end

    end

    -- ====================================
    -- PLUS UNTER LETZTER SETUP LEISTE
    -- ====================================

    UI.CreateAddSetupButton()

    local plusY =
        matrix.padding
        + count * layout.cardHeight
        + math.max(0, count - 1)
            * settings.cardSpacing
        + settings.plusSpacing

    local showPlus =
        count <
        RMS.RaidPageSettings.maxSetupsPerPage

    UI.addSetupButton:ClearAnchors()

    UI.addSetupButton:SetAnchor(
        TOP,
        UI.scrollContent,
        TOP,
        0,
        plusY
    )

    UI.addSetupButton:SetHidden(
        not showPlus
    )

    -- ====================================
    -- SCROLLHOEHE
    -- ====================================

    local contentHeight =
        plusY + matrix.padding

    if showPlus then

        contentHeight =
            contentHeight
            + settings.plusSize

    end

    UI.scrollContent:SetDimensions(
        layout.availableWidth,
        contentHeight
    )

    UI.matrixScrollStep =
        layout.cardHeight
        + settings.cardSpacing

    UI.UpdateRaidScrollControls()

end

-- ========================================
-- SCROLLBEREICH ERWEITERN
-- ========================================

function UI.CreateScrollArea(window)

    OriginalCreateScrollArea(window)

    UI.CreateAddSetupButton()
    UI.UpdateVisibleRaidCards()
    UI.UpdateRaidScrollControls()
    UI.UpdateScrollLayout()

end

-- ========================================
-- RAID NAMEN AKTUALISIEREN
-- ========================================

function UI.UpdateRaid()

    UI.UpdateRaidNavigation()

    if not IsReady() then

        OriginalUpdateRaid()

        return

    end

    if UI.raidLabel then

        UI.raidLabel:SetText(
            RMS.GetCurrentRaidDisplayName()
        )

    end

    UI.RefreshMatrix()

end

-- ========================================
-- RAID MANUELL WECHSELN
-- ========================================

function UI.ChangeRaid(direction)

    if not IsReady() then

        OriginalChangeRaid(direction)

        return

    end

    if IsBusy() then
        return
    end

    local index =
        RMS.savedVariables.selectedRaid
        + direction

    if index < 1 then

        index = #RMS.raids

    elseif index > #RMS.raids then

        index = 1

    end

    local raid =
        RMS.GetRaidByName(
            RMS.raids[index]
        )

    if not raid then
        return
    end

    local success =
        RMS.SelectRaidByZoneId(
            raid.zoneId
        )

    if not success then
        return
    end

    UI.HideTooltip()
    UI.HideStatus()
    UI.UpdateRaid()
    UI.SetScroll(0)

end

-- ========================================
-- AUTOMATISCHE RAID AUSWAHL
-- ========================================

function UI.Toggle(...)

    if IsReady()
        and UI.window
        and UI.window:IsHidden()
        and not IsBusy() then

        RMS.AutoSelectCurrentRaid()

        UI.UpdateRaid()
        UI.SetScroll(0)

    end

    return OriginalToggle(...)

end

-- ========================================
-- DATEIENDE
-- ========================================