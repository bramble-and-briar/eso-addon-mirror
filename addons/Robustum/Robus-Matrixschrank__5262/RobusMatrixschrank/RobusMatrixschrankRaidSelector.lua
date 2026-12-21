local RMS = RobusMatrixschrank
local UI = RMS.UI
local WM = WINDOW_MANAGER

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.4.8.4
-- RAID AUSWAHLMENUE
-- RAID NAMENSFORMATIERUNG
-- ========================================

RMS.RaidSelectorSettings = {

    enabled = true,

    width = 300,

    height = 34,

    entryHeight = 28,

}

local OriginalInitialize =
    UI.Initialize

local OriginalUpdateRaid =
    UI.UpdateRaid

-- ========================================
-- INTEGRATION PRUEFEN
-- ========================================

local function IsReady()

    return RMS.RaidSelectorSettings.enabled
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

-- ========================================
-- RAID NAMEN FORMATIEREN
-- NUR SICHTBARE ANZEIGE
-- ========================================

local function FormatRaidDisplayName(name)

    if type(name) ~= "string" then

        return "Unbekannter Raid"

    end

    local formatted = name

    -- ESO Grammatikformatierung anwenden.

    if type(zo_strformat) == "function" then

        local success, result =
            pcall(

                zo_strformat,

                "<<C:1>>",

                name

            )

        if success
            and type(result) == "string"
            and result ~= "" then

            formatted = result

        end

    end

    -- Verbliebene Grammatikmarkierungen
    -- am Ende des Namens entfernen.

    formatted = formatted:gsub(
        "%^.*$",
        ""
    )

    formatted = formatted:gsub(
        ",%s*in%s*$",
        ""
    )

    formatted = formatted:gsub(
        ",%s*an%s*$",
        ""
    )

    formatted = formatted:gsub(
        ",%s*auf%s*$",
        ""
    )

    formatted = formatted:gsub(
        ",%s*im%s*$",
        ""
    )

    formatted = formatted:gsub(
        ",%s*am%s*$",
        ""
    )

    formatted = formatted:gsub(
        "^%s+",
        ""
    )

    formatted = formatted:gsub(
        "%s+$",
        ""
    )

    -- Deutsche Umlaute beruecksichtigen.

    local uppercaseCharacters = {

        ["ä"] = "Ä",

        ["ö"] = "Ö",

        ["ü"] = "Ü",

    }

    local firstCharacter =
        formatted:sub(1, 2)

    if uppercaseCharacters[firstCharacter] then

        formatted =

            uppercaseCharacters[firstCharacter]
            .. formatted:sub(3)

    else

        formatted = formatted:gsub(

            "^%l",

            string.upper

        )

    end

    if formatted == "" then

        return "Unbekannter Raid"

    end

    return formatted

end

-- ========================================
-- AUSWAHLMENUE SCHLIESSEN
-- ========================================

function UI.CloseRaidSelector()

    if UI.raidSelectorMenu then

        UI.raidSelectorMenu:SetHidden(true)

    end

end

-- ========================================
-- RAID AUSWAEHLEN
-- ========================================

function UI.SelectRaidFromDropdown(zoneId)

    UI.CloseRaidSelector()

    if not IsReady() or IsBusy() then

        return false

    end

    local success =
        RMS.SelectRaidByZoneId(zoneId)

    if not success then

        UI.RefreshRaidSelector()

        return false

    end

    UI.HideTooltip()

    UI.HideStatus()

    UI.UpdateRaid()

    UI.UpdateScrollLayout()

    UI.SetScroll(0)

    return true

end

-- ========================================
-- HINTERGRUND ERSTELLEN
-- ========================================

local function CreateBackground(
    name,
    parent,
    level
)

    local background =
        WM:CreateControl(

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

    background:SetEdgeColor(

        0.65, 0.65, 0.65, 1

    )

    background:SetEdgeTexture(

        nil, 1, 1, 1

    )

    background:SetMouseEnabled(false)

    return background

end

-- ========================================
-- RAID EINTRAG ERSTELLEN
-- ========================================

local function CreateRaidEntry(index)

    local settings =
        RMS.RaidSelectorSettings

    local menu =
        UI.raidSelectorMenu

    local button =
        WM:CreateControl(

            "RMSRaidSelectorEntry" .. index,

            menu,

            CT_BUTTON

        )

    button:SetDimensions(

        settings.width - 4,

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

    button:SetDrawLevel(82)

    button:SetMouseEnabled(true)

    local background =
        CreateBackground(

            "RMSRaidEntryBackground" .. index,

            button,

            82

        )

    background:SetEdgeColor(0, 0, 0, 0)

    local label =
        WM:CreateControl(

            "RMSRaidEntryLabel" .. index,

            button,

            CT_LABEL

        )

    label:SetAnchor(

        TOPLEFT,

        button,

        TOPLEFT,

        10,

        0

    )

    label:SetAnchor(

        BOTTOMRIGHT,

        button,

        BOTTOMRIGHT,

        -5,

        0

    )

    label:SetFont(

        "$(BOLD_FONT)|18|soft-shadow-thick"

    )

    label:SetHorizontalAlignment(

        TEXT_ALIGN_LEFT

    )

    label:SetVerticalAlignment(

        TEXT_ALIGN_CENTER

    )

    label:SetDrawLayer(DL_OVERLAY)

    label:SetDrawLevel(83)

    label:SetMouseEnabled(false)

    button.label = label

    button.background = background

    -- ====================================
    -- MAUSBERUEHRUNG
    -- ====================================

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

    -- ====================================
    -- RAID AUSWAEHLEN
    -- ====================================

    button:SetHandler(

        "OnClicked",

        function(self)

            if self.zoneId ~= nil then

                UI.SelectRaidFromDropdown(

                    self.zoneId

                )

            end

        end

    )

    return button

end

-- ========================================
-- AUSWAHLMENUE AKTUALISIEREN
-- ========================================

function UI.RefreshRaidSelector()

    if not UI.raidDropdown then

        return

    end

    local ready =
        IsReady()

    UI.raidDropdown:SetHidden(not ready)

    if UI.raidLabel then

        UI.raidLabel:SetHidden(ready)

    end

    if not ready then

        UI.CloseRaidSelector()

        return

    end

    local selectedKey =
        RMS.GetSelectedRaid()

    local entries =
        RMS.GetRaidDatabase()

    local selectedName =
        "Raid auswählen"

    for index, raid in ipairs(entries) do

        local button =
            UI.raidSelectorEntries[index]

        if not button then

            button =
                CreateRaidEntry(index)

            UI.raidSelectorEntries[index] =
                button

        end

        -- Zonen-ID unveraendert uebernehmen.

        button.zoneId = raid.zoneId

        -- Ausschliesslich den sichtbaren
        -- Namen formatieren.

        local displayName =
            FormatRaidDisplayName(raid.name)

        button.label:SetText(displayName)

        button:SetHidden(false)

        -- Originalen Speicherschluessel
        -- fuer die Auswahl verwenden.

        if raid.storageKey == selectedKey then

            selectedName = displayName

            button.label:SetColor(

                0.2, 1, 0.2, 1

            )

        else

            button.label:SetColor(

                1, 1, 1, 1

            )

        end

    end

    for index = #entries + 1,
        #UI.raidSelectorEntries do

        UI.raidSelectorEntries[index]
            :SetHidden(true)

    end

    UI.raidSelectorText:SetText(

        selectedName

    )

    UI.raidSelectorMenu:SetDimensions(

        RMS.RaidSelectorSettings.width,

        4 + (
            #entries
            * RMS.RaidSelectorSettings.entryHeight
        )

    )

end

-- ========================================
-- RAID AUSWAHLMENUE ERSTELLEN
-- ========================================

function UI.CreateRaidSelector()

    if UI.raidDropdown then

        return

    end

    if not UI.window
        or not UI.raidLabel then

        return

    end

    local settings =
        RMS.RaidSelectorSettings

    local dropdown =
        WM:CreateControl(

            "RMSRaidDropdown",

            UI.window,

            CT_BUTTON

        )

    dropdown:SetDimensions(

        settings.width,

        settings.height

    )

    dropdown:SetAnchor(

        TOP,

        UI.window,

        TOP,

        0,

        230

    )

    dropdown:SetDrawLayer(DL_OVERLAY)

    dropdown:SetDrawLevel(60)

    dropdown:SetMouseEnabled(true)

    local background =
        CreateBackground(

            "RMSRaidDropdownBackground",

            dropdown,

            60

        )

    -- ====================================
    -- SICHTBARER RAIDNAME
    -- ====================================

    local label =
        WM:CreateControl(

            "RMSRaidSelectorText",

            dropdown,

            CT_LABEL

        )

    label:SetAnchor(

        TOPLEFT,

        dropdown,

        TOPLEFT,

        8,

        0

    )

    label:SetAnchor(

        BOTTOMRIGHT,

        dropdown,

        BOTTOMRIGHT,

        -28,

        0

    )

    label:SetFont(

        "$(BOLD_FONT)|20|soft-shadow-thick"

    )

    label:SetColor(1, 1, 1, 1)

    label:SetHorizontalAlignment(

        TEXT_ALIGN_CENTER

    )

    label:SetVerticalAlignment(

        TEXT_ALIGN_CENTER

    )

    label:SetDrawLayer(DL_OVERLAY)

    label:SetDrawLevel(61)

    label:SetMouseEnabled(false)

    -- ====================================
    -- DROPDOWN PFEIL
    -- ====================================

    local arrow =
        WM:CreateControl(

            "RMSRaidSelectorArrow",

            dropdown,

            CT_LABEL

        )

    arrow:SetDimensions(24, 30)

    arrow:SetAnchor(

        RIGHT,

        dropdown,

        RIGHT,

        -3,

        0

    )

    arrow:SetFont(

        "$(BOLD_FONT)|20|soft-shadow-thick"

    )

    arrow:SetText("v")

    arrow:SetColor(

        0.8, 0.8, 0.8, 1

    )

    arrow:SetHorizontalAlignment(

        TEXT_ALIGN_CENTER

    )

    arrow:SetVerticalAlignment(

        TEXT_ALIGN_CENTER

    )

    arrow:SetDrawLayer(DL_OVERLAY)

    arrow:SetDrawLevel(62)

    arrow:SetMouseEnabled(false)

    -- ====================================
    -- AUSKLAPPBARE RAID LISTE
    -- ====================================

    local menu =
        WM:CreateControl(

            "RMSRaidSelectorMenu",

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

    menu:SetDrawLevel(80)

    menu:SetMouseEnabled(true)

    CreateBackground(

        "RMSRaidSelectorMenuBackground",

        menu,

        81

    )

    menu:SetHidden(true)

    UI.raidDropdown = dropdown

    UI.raidSelectorText = label

    UI.raidSelectorMenu = menu

    UI.raidSelectorEntries = {}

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

                -- Seitenauswahl schliessen,
                -- damit sich Menues nicht
                -- gegenseitig ueberlagern.

                if type(UI.ClosePageSelector)
                    == "function" then

                    UI.ClosePageSelector()

                end

                UI.RefreshRaidSelector()

                menu:SetHidden(false)

            else

                menu:SetHidden(true)

            end

        end

    )

    UI.RefreshRaidSelector()

end

-- ========================================
-- ORIGINAL UI ERWEITERN
-- ========================================

function UI.Initialize(...)

    local result =
        OriginalInitialize(...)

    if RMS.RaidSelectorSettings.enabled then

        UI.CreateRaidSelector()

    end

    return result

end

-- ========================================
-- RAID WECHSEL AKTUALISIEREN
-- ========================================

function UI.UpdateRaid(...)

    UI.CloseRaidSelector()

    local result =
        OriginalUpdateRaid(...)

    UI.RefreshRaidSelector()

    return result

end

-- ========================================
-- MENUE BEIM SCHLIESSEN ZURUECKSETZEN
-- ========================================

local OriginalToggle =
    UI.Toggle

function UI.Toggle(...)

    UI.CloseRaidSelector()

    return OriginalToggle(...)

end

-- ========================================
-- DATEIENDE
-- ========================================