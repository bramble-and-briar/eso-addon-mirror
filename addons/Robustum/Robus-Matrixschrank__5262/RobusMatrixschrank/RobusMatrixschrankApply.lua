local RMS = RobusMatrixschrank
local UI = RMS.UI
local WM = WINDOW_MANAGER

-- ========================================
-- ROBUS MATRIXSCHRANK
-- SETUP ANWENDEN
-- VERSION 0.0.3
-- SCHRITT 20.1
-- ========================================

RMS.ApplySettings = {

    buttonWidth = 88,
    buttonHeight = 24,
    buttonSpacing = 5,

    colors = {

        normal = {0.025, 0.05, 0.18, 1},
        hover = {0.05, 0.15, 0.40, 1},
        edge = {0.55, 0.65, 0.85, 1},
        highlight = {0.25, 0.55, 1, 1},
        disabled = {0.08, 0.08, 0.08, 1},

    },

}

-- ========================================
-- GESPEICHERTES SETUP PRUEFEN
-- ========================================

function RMS.CanApplySetup(index)

    local setup = RMS.GetSetup(index)

    if not setup then
        return false
    end

    local categories = {

        "food",
        "equipment",
        "skills",
        "champion",

    }

    for _, category in ipairs(categories) do

        if UI.HasCategoryData(setup, category) then
            return true
        end

    end

    return false

end

-- ========================================
-- SETUP ANWENDEN
-- VORBEREITUNG FUER SCHRITT 20.2
-- ========================================

function RMS.ApplyCompleteSetup(index)

    local setup = RMS.GetSetup(index)

    if not setup then

        RMS.ShowStatus(
            "Ungültiger Speicherplatz.",
            false
        )

        return false

    end

    if not RMS.CanApplySetup(index) then

        RMS.ShowStatus(
            setup.name .. " ist leer.",
            false
        )

        return false

    end

    -- Die eigentliche Wiederherstellung
    -- folgt in den naechsten Schritten.

    local message =
        setup.name ..
        " - Anwenden-Button funktioniert."

    RMS.ShowStatus(message, true)

    if type(d) == "function" then

        d(
            "|cFFD700[Robus´Matrixschrank]|r " ..
            "|c5599FF" ..
            message ..
            "|r"
        )

    end

    return true

end

-- ========================================
-- BUTTON-FARBEN AKTUALISIEREN
-- ========================================

function UI.UpdateApplyButton(button)

    if not button then
        return
    end

    local colors = RMS.ApplySettings.colors

    local available =
        RMS.CanApplySetup(button.setupIndex)

    button.available = available

    if not available then

        button.background:SetCenterColor(
            unpack(colors.disabled)
        )

        button.background:SetEdgeColor(
            0.35, 0.35, 0.35, 1
        )

        button.label:SetColor(
            0.45, 0.45, 0.45, 1
        )

    elseif button.hovered then

        button.background:SetCenterColor(
            unpack(colors.hover)
        )

        button.background:SetEdgeColor(
            unpack(colors.highlight)
        )

        button.label:SetColor(
            unpack(colors.highlight)
        )

    else

        button.background:SetCenterColor(
            unpack(colors.normal)
        )

        button.background:SetEdgeColor(
            unpack(colors.edge)
        )

        button.label:SetColor(
            0.95, 0.95, 0.95, 1
        )

    end

end

-- ========================================
-- ANWENDEN-BUTTON ERSTELLEN
-- ========================================

function UI.CreateApplyButton(name, parent, index)

    local settings = RMS.ApplySettings

    local button = WM:CreateControl(
        name,
        parent,
        CT_BUTTON
    )

    button:SetDimensions(
        settings.buttonWidth,
        settings.buttonHeight
    )

    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(20)
    button:SetMouseEnabled(true)

    button.setupIndex = index
    button.hovered = false

    -- Hintergrund

    local background = WM:CreateControl(
        name .. "Background",
        button,
        CT_BACKDROP
    )

    background:SetAnchorFill(button)

    background:SetEdgeTexture(
        nil, 1, 1, 1
    )

    background:SetDrawLayer(DL_OVERLAY)
    background:SetDrawLevel(20)
    background:SetMouseEnabled(false)

    button.background = background

    -- Beschriftung

    local label = WM:CreateControl(
        name .. "Label",
        button,
        CT_LABEL
    )

    label:SetAnchorFill(button)

    label:SetFont(
        "$(BOLD_FONT)|15|soft-shadow-thick"
    )

    label:SetText("Anwenden")

    label:SetHorizontalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetVerticalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(21)
    label:SetMouseEnabled(false)

    button.label = label

    -- Maus betritt Button

    button:SetHandler(

        "OnMouseEnter",

        function()

            button.hovered = true

            UI.UpdateApplyButton(button)

            if not button.available then

                UI.ShowTooltip(
                    button,
                    "|cAAAAAAKein Setup gespeichert.|r"
                )

                return

            end

            UI.ShowTooltip(

                button,

                "|c5599FFGespeichertes Setup anwenden|r\n\n" ..

                "Bufffood\n" ..
                "Ausrüstung\n" ..
                "Beide Waffenleisten\n" ..
                "Championpunkte\n\n" ..

                "|cFFD700Funktion in Entwicklung|r"

            )

        end

    )

    -- Maus verlaesst Button

    button:SetHandler(

        "OnMouseExit",

        function()

            button.hovered = false

            UI.UpdateApplyButton(button)

            UI.HideTooltip()

        end

    )

    -- Button anklicken

    button:SetHandler(

        "OnClicked",

        function()

            UI.HideTooltip()

            RMS.ApplyCompleteSetup(index)

        end

    )

    -- Scrollen weiterhin erlauben

    button:SetHandler(

        "OnMouseWheel",

        function(self, delta)

            UI.HideTooltip()

            UI.ScrollBy(
                -delta * UI.GetScrollStep()
            )

        end

    )

    UI.UpdateApplyButton(button)

    return button

end

-- ========================================
-- MATRIXKARTEN ERWEITERN
-- ========================================

local OriginalCreateMatrixCard =
    UI.CreateMatrixCard

function UI.CreateMatrixCard(parent, index)

    local card = OriginalCreateMatrixCard(
        parent,
        index
    )

    local settings = RMS.ApplySettings

    local name =
        "RMSMatrixCard" ..
        index ..
        "ApplyButton"

    card.applyButton = UI.CreateApplyButton(
        name,
        card,
        index
    )

    -- Anwenden rechts positionieren

    card.applyButton:SetAnchor(

        TOPRIGHT,
        card,
        TOPRIGHT,
        0,
        4

    )

    -- Speichern links daneben positionieren

    card.saveButton:ClearAnchors()

    card.saveButton:SetAnchor(

        RIGHT,
        card.applyButton,
        LEFT,
        -settings.buttonSpacing,
        0

    )

    return card

end

-- ========================================
-- DYNAMISCHES LAYOUT ERWEITERN
-- ========================================

local OriginalUpdateMatrixLayout =
    UI.UpdateMatrixLayout

function UI.UpdateMatrixLayout()

    OriginalUpdateMatrixLayout()

    local settings = RMS.ApplySettings

    for _, card in ipairs(UI.cards) do

        if card.applyButton and card.saveButton then

            local cardWidth = card:GetWidth()

            local buttonWidth = math.min(

                settings.buttonWidth,

                math.max(
                    1,
                    math.floor(
                        (
                            cardWidth -
                            90 -
                            settings.buttonSpacing -
                            5
                        ) / 2
                    )
                )

            )

            card.saveButton:SetWidth(buttonWidth)

            card.applyButton:SetWidth(buttonWidth)

            card.title:SetWidth(

                math.max(

                    1,

                    cardWidth -
                    buttonWidth * 2 -
                    settings.buttonSpacing -
                    5

                )

            )

        end

    end

end

-- ========================================
-- MATRIX-AKTUALISIERUNG ERWEITERN
-- ========================================

local OriginalRefreshMatrix =
    UI.RefreshMatrix

function UI.RefreshMatrix()

    OriginalRefreshMatrix()

    for _, card in ipairs(UI.cards) do

        if card.applyButton then

            UI.UpdateApplyButton(
                card.applyButton
            )

        end

    end

end

-- ========================================
-- RMS ANWENDEN DATEIENDE
-- ========================================