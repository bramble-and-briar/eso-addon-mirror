local RMS = RobusMatrixschrank
local UI = RMS.UI
local WM = WINDOW_MANAGER

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.4.6.2
-- SEITENAUSWAHL
-- ========================================

RMS.PageUISettings = {

    enabled = true,

    buttonSize = 30,

    selectorWidth = 190,

    selectorHeight = 30,

    positionY = 268,

    entryHeight = 28,

    maxVisibleEntries = 8,

}

local OriginalInitialize = UI.Initialize
local OriginalUpdateRaid = UI.UpdateRaid
local OriginalRefreshMatrix = UI.RefreshMatrix
local OriginalToggle = UI.Toggle

-- ========================================
-- VERFUEGBARKEIT
-- ========================================

local function IsReady()

    return RMS.PageUISettings.enabled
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

-- ========================================
-- HINTERGRUND
-- ========================================

local function CreateBackground(name, parent, level)

    local background = WM:CreateControl(
        name,
        parent,
        CT_BACKDROP
    )

    background:SetAnchorFill(parent)

    background:SetDrawLayer(DL_OVERLAY)

    background:SetDrawLevel(level)

    background:SetCenterColor(
        0.025, 0.025, 0.025, 1
    )

    background:SetEdgeTexture(
        nil, 1, 1, 1
    )

    background:SetEdgeColor(
        0.65, 0.65, 0.65, 1
    )

    background:SetMouseEnabled(false)

    return background

end

-- ========================================
-- BESCHRIFTUNG
-- ========================================

local function CreateLabel(name, parent, size, level)

    local label = WM:CreateControl(
        name,
        parent,
        CT_LABEL
    )

    label:SetFont(
        "$(BOLD_FONT)|" ..
        tostring(size) ..
        "|soft-shadow-thick"
    )

    label:SetColor(1, 1, 1, 1)

    label:SetHorizontalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetVerticalAlignment(
        TEXT_ALIGN_CENTER
    )

    label:SetDrawLayer(DL_OVERLAY)

    label:SetDrawLevel(level)

    label:SetMouseEnabled(false)

    return label

end

-- ========================================
-- AUSWAHLMENUE SCHLIESSEN
-- ========================================

function UI.ClosePageSelector()

    if UI.pageSelectorMenu then

        UI.pageSelectorMenu:SetHidden(true)

    end

end

-- ========================================
-- SEITE AUSWAEHLEN
-- ========================================

local function SelectPage(pageId, raidKey)

    UI.ClosePageSelector()

    if not IsReady() or IsBusy() then

        return false

    end

    if RMS.GetSelectedRaid() ~= raidKey then

        return false

    end

    local success =
        RMS.ChangeCurrentRaidPage(pageId)

    if success then

        UI.HideTooltip()

        UI.HideStatus()

        UI.UpdateScrollLayout()

        UI.SetScroll(0)

    end

    UI.RefreshPageSelector()

    return success

end

-- ========================================
-- EINTRAG ERSTELLEN
-- ========================================

local function CreatePageEntry(index)

    local settings = RMS.PageUISettings

    local menu = UI.pageSelectorMenu

    local button = WM:CreateControl(

        "RMSPageSelectorEntry" .. index,

        menu,

        CT_BUTTON

    )

    button:SetDimensions(

        settings.selectorWidth - 4,

        settings.entryHeight

    )

    button:SetAnchor(

        TOPLEFT,

        menu,

        TOPLEFT,

        2,

        2 + (
            (index - 1)
            * settings.entryHeight
        )

    )

    button:SetDrawLayer(DL_OVERLAY)

    button:SetDrawLevel(92)

    button:SetMouseEnabled(true)

    local background = CreateBackground(

        "RMSPageEntryBackground" .. index,

        button,

        92

    )

    background:SetEdgeColor(0, 0, 0, 0)

    local label = CreateLabel(

        "RMSPageEntryLabel" .. index,

        button,

        17,

        93

    )

    label:SetAnchor(

        TOPLEFT,

        button,

        TOPLEFT,

        8,

        0

    )

    label:SetAnchor(

        BOTTOMRIGHT,

        button,

        BOTTOMRIGHT,

        -5,

        0

    )

    label:SetHorizontalAlignment(
        TEXT_ALIGN_LEFT
    )

    button.label = label

    button.background = background

    button:SetHandler(

        "OnMouseEnter",

        function(self)

            self.background:SetCenterColor(
                0.12, 0.18, 0.12, 1
            )

        end

    )

    button:SetHandler(

        "OnMouseExit",

        function(self)

            self.background:SetCenterColor(
                0.025, 0.025, 0.025, 1
            )

        end

    )

    button:SetHandler(

        "OnClicked",

        function(self)

            if self.pageId ~= nil then

                SelectPage(

                    self.pageId,

                    self.raidKey

                )

            end

        end

    )

    button:SetHandler(

        "OnMouseWheel",

        function(_, delta)

            UI.ScrollPageSelector(delta)

        end

    )

    return button

end

-- ========================================
-- SEITENLISTE AKTUALISIEREN
-- ========================================

local function RefreshPageEntries()

    if not IsReady()
        or not UI.pageSelectorMenu then

        return

    end

    local settings = RMS.PageUISettings

    local raidKey = RMS.GetSelectedRaid()

    local pages = RMS.GetRaidPages(raidKey)

    local selectedPage =
        RMS.GetSelectedRaidPage(raidKey)

    local maxOffset = math.max(

        0,

        #pages - settings.maxVisibleEntries

    )

    local offset = math.max(

        0,

        math.min(

            UI.pageSelectorOffset or 0,

            maxOffset

        )

    )

    UI.pageSelectorOffset = offset

    local visibleCount = math.min(

        #pages,

        settings.maxVisibleEntries

    )

    for index = 1, visibleCount do

        local page = pages[index + offset]

        local button =
            UI.pageSelectorEntries[index]

        if not button then

            button = CreatePageEntry(index)

            UI.pageSelectorEntries[index] =
                button

        end

        button.pageId = page.id

        button.raidKey = raidKey

        button.label:SetText(page.name)

        button:SetHidden(false)

        if selectedPage
            and page.id == selectedPage.id then

            button.label:SetColor(
                0.2, 1, 0.2, 1
            )

        else

            button.label:SetColor(
                1, 1, 1, 1
            )

        end

    end

    for index = visibleCount + 1,
        #UI.pageSelectorEntries do

        UI.pageSelectorEntries[index]
            :SetHidden(true)

    end

    UI.pageSelectorMenu:SetDimensions(

        settings.selectorWidth,

        4 + (
            visibleCount
            * settings.entryHeight
        )

    )

end

-- ========================================
-- SEITENLISTE SCROLLEN
-- ========================================

function UI.ScrollPageSelector(delta)

    if not IsReady() then

        return

    end

    if not UI.pageSelectorMenu
        or UI.pageSelectorMenu:IsHidden() then

        return

    end

    UI.pageSelectorOffset =

        (UI.pageSelectorOffset or 0)
        - delta

    RefreshPageEntries()

end

-- ========================================
-- SEITENAUSWAHL AKTUALISIEREN
-- ========================================

function UI.RefreshPageSelector()

    if not UI.pageSelector then

        return

    end

    local ready = IsReady()

    UI.pageSelector:SetHidden(not ready)

    if not ready then

        UI.ClosePageSelector()

        return

    end

    local raidKey = RMS.GetSelectedRaid()

    local pages = RMS.GetRaidPages(raidKey)

    local selectedPage =
        RMS.GetSelectedRaidPage(raidKey)

    if selectedPage then

        UI.pageSelectorText:SetText(

            selectedPage.name

        )

    else

        UI.pageSelectorText:SetText(

            "Seite auswählen"

        )

    end

    if UI.addPageButton then

        UI.addPageButton:SetHidden(

            #pages >=
            RMS.RaidPageSettings.maxPagesPerRaid

        )

    end

    RefreshPageEntries()

end

-- ========================================
-- OBERES PLUS SYMBOL
-- ========================================

function UI.CreateAddPageButton(parent)

    local size =
        RMS.PageUISettings.buttonSize

    local button = WM:CreateControl(

        "RMSAddPageButton",

        parent,

        CT_BUTTON

    )

    button:SetDimensions(size, size)

    button:SetMouseEnabled(true)

    button:SetDrawLayer(DL_OVERLAY)

    button:SetDrawLevel(65)

    local label = CreateLabel(

        "RMSAddPageButtonLabel",

        button,

        30,

        66

    )

    label:SetAnchorFill(button)

    label:SetText("+")

    label:SetColor(
        0.1, 0.85, 0.1, 1
    )

    button:SetHandler(

        "OnMouseEnter",

        function()

            label:SetColor(
                0.3, 1, 0.3, 1
            )

            UI.ShowTooltip(

                button,

                "Neue Seite erstellen"

            )

        end

    )

    button:SetHandler(

        "OnMouseExit",

        function()

            label:SetColor(
                0.1, 0.85, 0.1, 1
            )

            UI.HideTooltip()

        end

    )

    button:SetHandler(

        "OnClicked",

        function()

            if not IsReady()
                or IsBusy() then

                return

            end

            UI.ClosePageSelector()

            local success =
                RMS.AddCurrentRaidPage()

            if success then

                UI.RefreshPageSelector()

                UI.UpdateScrollLayout()

                UI.SetScroll(0)

            end

        end

    )

    UI.addPageButton = button

    return button

end

-- ========================================
-- SEITENAUSWAHL ERSTELLEN
-- ========================================

function UI.CreatePageSelector()

    if UI.pageSelector
        or not UI.window then

        return

    end

    local settings = RMS.PageUISettings

    local selector = WM:CreateControl(

        "RMSPageSelector",

        UI.window,

        CT_CONTROL

    )

    selector:SetDimensions(

        settings.selectorWidth
            + settings.buttonSize
            + 10,

        settings.selectorHeight

    )

    selector:SetAnchor(

        TOP,

        UI.window,

        TOP,

        0,

        settings.positionY

    )

    selector:SetDrawLayer(DL_OVERLAY)

    selector:SetDrawLevel(60)

    -- ====================================
    -- SICHTBARER AUSWAHLBUTTON
    -- ====================================

    local dropdown = WM:CreateControl(

        "RMSPageDropdown",

        selector,

        CT_BUTTON

    )

    dropdown:SetDimensions(

        settings.selectorWidth,

        settings.selectorHeight

    )

    dropdown:SetAnchor(

        LEFT,

        selector,

        LEFT,

        0,

        0

    )

    dropdown:SetDrawLayer(DL_OVERLAY)

    dropdown:SetDrawLevel(61)

    dropdown:SetMouseEnabled(true)

    local background = CreateBackground(

        "RMSPageDropdownBackground",

        dropdown,

        61

    )

    -- ====================================
    -- SEITENNAME
    -- ====================================

    local label = CreateLabel(

        "RMSPageSelectorText",

        dropdown,

        18,

        62

    )

    label:SetAnchor(

        TOPLEFT,

        dropdown,

        TOPLEFT,

        6,

        0

    )

    label:SetAnchor(

        BOTTOMRIGHT,

        dropdown,

        BOTTOMRIGHT,

        -26,

        0

    )

    -- ====================================
    -- AUSWAHLPFEIL
    -- ====================================

    local arrow = CreateLabel(

        "RMSPageSelectorArrow",

        dropdown,

        18,

        63

    )

    arrow:SetDimensions(24, 28)

    arrow:SetAnchor(

        RIGHT,

        dropdown,

        RIGHT,

        -2,

        0

    )

    arrow:SetText("v")

    arrow:SetColor(
        0.8, 0.8, 0.8, 1
    )

    -- ====================================
    -- AUSKLAPPBARE SEITENLISTE
    -- ====================================

    local menu = WM:CreateControl(

        "RMSPageSelectorMenu",

        UI.window,

        CT_CONTROL

    )

    menu:SetAnchor(

        TOP,

        dropdown,

        BOTTOM,

        0,

        3

    )

    menu:SetDrawLayer(DL_OVERLAY)

    menu:SetDrawLevel(90)

    menu:SetMouseEnabled(true)

    CreateBackground(

        "RMSPageSelectorMenuBackground",

        menu,

        91

    )

    menu:SetHidden(true)

    UI.pageSelector = selector

    UI.pageDropdown = dropdown

    UI.pageSelectorText = label

    UI.pageSelectorMenu = menu

    UI.pageSelectorEntries = {}

    UI.pageSelectorOffset = 0

    -- ====================================
    -- MAUSSTEUERUNG
    -- ====================================

    dropdown:SetHandler(

        "OnMouseEnter",

        function()

            background:SetEdgeColor(
                0.2, 1, 0.2, 1
            )

        end

    )

    dropdown:SetHandler(

        "OnMouseExit",

        function()

            background:SetEdgeColor(
                0.65, 0.65, 0.65, 1
            )

        end

    )

    dropdown:SetHandler(

        "OnClicked",

        function()

            if not IsReady()
                or IsBusy() then

                return

            end

            if menu:IsHidden() then

                if UI.CloseRaidSelector then

                    UI.CloseRaidSelector()

                end

                UI.pageSelectorOffset = 0

                UI.RefreshPageSelector()

                menu:SetHidden(false)

            else

                menu:SetHidden(true)

            end

        end

    )

    menu:SetHandler(

        "OnMouseWheel",

        function(_, delta)

            UI.ScrollPageSelector(delta)

        end

    )

    -- ====================================
    -- PLUS NEBEN SEITENAUSWAHL
    -- ====================================

    local plus =
        UI.CreateAddPageButton(selector)

    plus:SetAnchor(

        LEFT,

        dropdown,

        RIGHT,

        10,

        0

    )

    -- ====================================
    -- PLATZ FUER SETUP LEISTEN
    -- ====================================

    if UI.scrollArea then

        UI.scrollArea:ClearAnchors()

        UI.scrollArea:SetAnchor(

            TOPLEFT,

            UI.window,

            TOPLEFT,

            85,

            310

        )

        UI.scrollArea:SetAnchor(

            BOTTOMRIGHT,

            UI.window,

            BOTTOMRIGHT,

            -125,

            -170

        )

    end

    UI.RefreshPageSelector()

    UI.UpdateScrollLayout()

end

-- ========================================
-- ORIGINAL UI ERWEITERN
-- ========================================

function UI.Initialize(...)

    local result =
        OriginalInitialize(...)

    if RMS.PageUISettings.enabled then

        UI.CreatePageSelector()

    end

    return result

end

-- ========================================
-- RAID WECHSEL
-- ========================================

function UI.UpdateRaid(...)

    UI.ClosePageSelector()

    UI.pageSelectorOffset = 0

    local result =
        OriginalUpdateRaid(...)

    UI.RefreshPageSelector()

    return result

end

-- ========================================
-- MATRIX AKTUALISIEREN
-- ========================================

function UI.RefreshMatrix(...)

    local result =
        OriginalRefreshMatrix(...)

    UI.RefreshPageSelector()

    return result

end

-- ========================================
-- FENSTER SCHLIESSEN
-- ========================================

function UI.Toggle(...)

    UI.ClosePageSelector()

    return OriginalToggle(...)

end

-- ========================================
-- DATEIENDE
-- ========================================