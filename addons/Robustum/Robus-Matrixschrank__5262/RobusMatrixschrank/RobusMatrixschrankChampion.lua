local RMS = RobusMatrixschrank

-- ========================================
-- CHAMPION EINSTELLUNGEN
-- ========================================

RMS.ChampionSettings = {
    maxSlots = 12,
    iconSize = 24,
}

RMS.ChampionGroups = {
    {
        name = "GESCHICK",
        color = "55FF55",
        firstSlot = 1,
        lastSlot = 4,
        disciplineType = CHAMPION_DISCIPLINE_TYPE_WORLD,
    },
    {
        name = "KRIEGSKUNST",
        color = "5599FF",
        firstSlot = 5,
        lastSlot = 8,
        disciplineType = CHAMPION_DISCIPLINE_TYPE_COMBAT,
    },
    {
        name = "FITNESS",
        color = "FF5555",
        firstSlot = 9,
        lastSlot = 12,
        disciplineType = CHAMPION_DISCIPLINE_TYPE_CONDITIONING,
    },
}

-- ========================================
-- SICHERE API ABFRAGE
-- ========================================

local function SafeCall(callback, ...)
    if type(callback) ~= "function" then
        return nil
    end

    local success, result = pcall(callback, ...)

    if success then
        return result
    end

    return nil
end

-- ========================================
-- CHAMPION NAMEN BEREINIGEN
-- ========================================

function RMS.CleanChampionName(name)
    name = tostring(name or "")
    name = name:gsub("%^[%a]+", "")
    name = name:gsub("^%l", string.upper)

    return name
end

-- ========================================
-- INVESTIERTE PUNKTE ERMITTELN
-- ========================================

function RMS.GetChampionPoints(skillId)
    local points = SafeCall(
        GetNumPointsSpentOnChampionSkill,
        skillId
    )

    if type(points) == "number" then
        return points
    end

    return nil
end

-- ========================================
-- CHAMPION SYMBOL ERMITTELN
-- ========================================

function RMS.GetChampionIcon(skillId, slotIndex)
    local icon = SafeCall(
        GetSlotTexture,
        slotIndex,
        HOTBAR_CATEGORY_CHAMPION
    )

    if type(icon) == "string" and icon ~= "" then
        return icon
    end

    return ""
end

-- ========================================
-- CHAMPION BESCHREIBUNG ERMITTELN
-- ========================================

function RMS.GetChampionDescription(skillId, points)
    local description = SafeCall(
        GetChampionSkillDescription,
        skillId,
        points or 0
    )

    if type(description) == "string" then
        return description
    end

    return ""
end

-- ========================================
-- ALLE CHAMPIONPUNKTE ERFASSEN
-- ========================================

function RMS.CaptureAllChampionPoints(champion)

    local disciplines = {}

    local totalSpent = 0
    local totalUnspent = 0
    local totalPassive = 0
    local totalUnslotted = 0
    local totalSkills = 0

    local slottedIds = {}

    for _, skill in pairs(champion.slots) do
        slottedIds[skill.abilityId] = true
    end

    local disciplineCount =
        SafeCall(GetNumChampionDisciplines)

    if type(disciplineCount) ~= "number"
        or disciplineCount < 1 then

        return false
    end

    for disciplineIndex = 1, disciplineCount do

        local disciplineId = SafeCall(
            GetChampionDisciplineId,
            disciplineIndex
        )

        if not disciplineId then
            return false
        end

        local disciplineType = SafeCall(
            GetChampionDisciplineType,
            disciplineId
        )

        local disciplineName = SafeCall(
            GetChampionDisciplineName,
            disciplineId
        )

        local discipline = {
            id = disciplineId,
            index = disciplineIndex,
            disciplineType = disciplineType,

            name = RMS.CleanChampionName(
                disciplineName
            ),

            skills = {},

            spentPoints = 0,
            unspentPoints = 0,
            passivePoints = 0,
            slottedPoints = 0,
            unslottedPoints = 0,
            skillCount = 0,
        }

        local skillCount = SafeCall(
            GetNumChampionDisciplineSkills,
            disciplineIndex
        )

        if type(skillCount) ~= "number"
            or skillCount < 1 then

            return false
        end

        for skillIndex = 1, skillCount do

            local skillId = SafeCall(
                GetChampionSkillId,
                disciplineIndex,
                skillIndex
            )

            if not skillId or skillId <= 0 then
                return false
            end

            local points =
                RMS.GetChampionPoints(skillId)

            if type(points) ~= "number" then
                return false
            end

            if points > 0 then

                local skillName = SafeCall(
                    GetChampionSkillName,
                    skillId
                )

                local skillType = SafeCall(
                    GetChampionSkillType,
                    skillId
                )

                if skillType == nil then
                    return false
                end

                local isSlottable = SafeCall(
                    CanChampionSkillTypeBeSlotted,
                    skillType
                )

                if type(isSlottable) ~= "boolean" then
                    return false
                end

                local isSlotted =
                    slottedIds[skillId] == true

                local category

                if isSlotted then

                    category = "slotted"

                    discipline.slottedPoints =
                        discipline.slottedPoints + points

                elseif isSlottable then

                    category = "unslotted"

                    discipline.unslottedPoints =
                        discipline.unslottedPoints + points

                else

                    category = "passive"

                    discipline.passivePoints =
                        discipline.passivePoints + points

                end

                discipline.skills[skillId] = {

                    id = skillId,

                    name = RMS.CleanChampionName(
                        skillName
                    ),

                    points = points,

                    skillType = skillType,

                    isSlottable = isSlottable,

                    isSlotted = isSlotted,

                    category = category,

                    description =
                        RMS.GetChampionDescription(
                            skillId,
                            points
                        ),
                }

                discipline.spentPoints =
                    discipline.spentPoints + points

                discipline.skillCount =
                    discipline.skillCount + 1

            end
        end

        local apiSpent = SafeCall(
            GetNumSpentChampionPoints,
            disciplineId
        )

        local apiUnspent = SafeCall(
            GetNumUnspentChampionPoints,
            disciplineId
        )

        if type(apiSpent) ~= "number"
            or type(apiUnspent) ~= "number" then

            return false
        end

        -- Kontrollieren, ob wirklich alle
        -- investierten Punkte erfasst wurden.

        if discipline.spentPoints ~= apiSpent then
            return false
        end

        discipline.unspentPoints = apiUnspent

        discipline.totalPoints =
            discipline.spentPoints +
            discipline.unspentPoints

        disciplines[disciplineId] = discipline

        totalSpent =
            totalSpent + discipline.spentPoints

        totalUnspent =
            totalUnspent + discipline.unspentPoints

        totalPassive =
            totalPassive + discipline.passivePoints

        totalUnslotted =
            totalUnslotted + discipline.unslottedPoints

        totalSkills =
            totalSkills + discipline.skillCount

    end

    champion.disciplines = disciplines

    champion.totalSpentPoints = totalSpent
    champion.totalUnspentPoints = totalUnspent
    champion.totalPassivePoints = totalPassive
    champion.totalUnslottedPoints = totalUnslotted
    champion.totalInvestedSkills = totalSkills

    champion.totalChampionPoints =
        totalSpent + totalUnspent

    champion.fullCapture = true
    champion.dataVersion = 2

    return true
end

-- ========================================
-- AKTIVE CHAMPIONPUNKTE ERFASSEN
-- ========================================

function RMS.CaptureChampion()

    local champion = {
        slots = {},
        slotCount = 0,
        totalSlottedPoints = 0,
        savedAt = GetTimeStamp(),
        fullCapture = false,
    }

    local hotbarCategory =
        HOTBAR_CATEGORY_CHAMPION

    if not hotbarCategory then
        return nil
    end

    for slotIndex = 1,
        RMS.ChampionSettings.maxSlots do

        local skillId = GetSlotBoundId(
            slotIndex,
            hotbarCategory
        )

        if skillId and skillId > 0 then

            local name = SafeCall(
                GetChampionSkillName,
                skillId
            )

            if type(name) ~= "string"
                or name == "" then

                name = GetSlotName(
                    slotIndex,
                    hotbarCategory
                )
            end

            local points =
                RMS.GetChampionPoints(skillId)

            champion.slots[slotIndex] = {

                slot = slotIndex,

                abilityId = skillId,

                name = RMS.CleanChampionName(name),

                icon = RMS.GetChampionIcon(
                    skillId,
                    slotIndex
                ),

                points = points,

                description =
                    RMS.GetChampionDescription(
                        skillId,
                        points
                    ),
            }

            champion.slotCount =
                champion.slotCount + 1

            champion.totalSlottedPoints =
                champion.totalSlottedPoints +
                (points or 0)

        end
    end

    local success, result = pcall(
        RMS.CaptureAllChampionPoints,
        champion
    )

    champion.fullCapture =
        success and result == true

    return champion
end

-- ========================================
-- CHAMPIONPUNKTE SPEICHERN
-- ========================================

function RMS.SaveSetupChampion(index)

    local setup = RMS.GetSetup(index)

    if not setup then

        RMS.ShowStatus(
            "Ungültiger Speicherplatz.",
            false
        )

        return false
    end

    local success, champion = pcall(
        RMS.CaptureChampion
    )

    if not success or not champion then

        RMS.ShowStatus(
            "Fehler bei der Championpunkte-Erkennung.",
            false
        )

        return false
    end

    if not champion.fullCapture then

        RMS.ShowStatus(
            "Vollständige CP-Erfassung fehlgeschlagen.",
            false
        )

        return false
    end

    setup.champion = champion
    setup.championSaved = true
    setup.occupied = true

    if RMS.UI and RMS.UI.RefreshMatrix then
        RMS.UI.RefreshMatrix()
    end

    RMS.ShowStatus(
        tostring(champion.totalSpentPoints) ..
        " Championpunkte gespeichert.",
        true
    )

    return true
end

-- ========================================
-- CHAMPIONPUNKTE ABRUFEN
-- ========================================

function RMS.GetSetupChampion(index)

    local setup = RMS.GetSetup(index)

    if not setup then
        return nil
    end

    if type(setup.champion) ~= "table" then
        return nil
    end

    if type(setup.champion.slots) ~= "table" then
        return nil
    end

    return setup.champion
end

-- ========================================
-- CHAMPION DISZIPLIN ABRUFEN
-- ========================================

function RMS.GetSavedChampionDiscipline(
    champion,
    disciplineType
)

    if not champion
        or type(champion.disciplines) ~= "table"
        or disciplineType == nil then

        return nil
    end

    for _, discipline in pairs(
        champion.disciplines
    ) do

        if discipline.disciplineType ==
            disciplineType then

            return discipline
        end

    end

    return nil
end

-- ========================================
-- TOOLTIP ZEILEN ERSTELLEN
-- ========================================

function RMS.GetChampionTooltipRows(index)

    local rows = {}

    local champion =
        RMS.GetSetupChampion(index)

    local function AddRow(
        text,
        heading,
        spacing,
        icon
    )

        table.insert(rows, {
            text = text,
            heading = heading or false,
            spacing = spacing or 0,
            icon = icon,
        })

    end

    AddRow(
        "|cFFD700GESPEICHERTE CHAMPIONPUNKTE|r",
        true
    )

    if not champion then

        AddRow(
            "|cAAAAAANoch nicht gespeichert|r",
            false,
            8
        )

        AddRow(
            "|c33FF33SHIFT + Linksklick: Speichern|r",
            false,
            12
        )

        return rows
    end

    AddRow(
        "|c33FF33" ..
        tostring(champion.slotCount or 0) ..
        " von 12 Plätzen gespeichert|r",
        false,
        5
    )

    if champion.fullCapture then

        AddRow(
            "|cFFD700Gesamt-CP: " ..
            tostring(champion.totalChampionPoints) ..
            "|r",
            false,
            3
        )

        AddRow(
            "|cFFFFFFVerteilt: " ..
            tostring(champion.totalSpentPoints) ..
            "  |  Frei: " ..
            tostring(champion.totalUnspentPoints) ..
            "|r",
            false,
            0
        )

    else

        AddRow(
            "|cFFD700Alter Speicherstand – neu speichern|r",
            false,
            3
        )

    end

    -- ====================================
    -- CHAMPION GRUPPEN
    -- ====================================

    for _, group in ipairs(RMS.ChampionGroups) do

        AddRow(
            "|c" ..
            group.color ..
            group.name ..
            "|r",
            true,
            8
        )

        local groupPoints = 0
        local groupPointsKnown = true

        for slotIndex =
            group.firstSlot,
            group.lastSlot do

            local skill =
                champion.slots[slotIndex]

            if skill then

                local name =
                    RMS.CleanChampionName(
                        skill.name
                    )

                if name == "" then

                    name =
                        "Champion-ID " ..
                        tostring(skill.abilityId)

                end

                local pointsText

                if type(skill.points) == "number" then

                    pointsText =
                        " |cFFD700" ..
                        tostring(skill.points) ..
                        " P.|r"

                    groupPoints =
                        groupPoints + skill.points

                else

                    pointsText =
                        " |cAAAAAA(? P.)|r"

                    groupPointsKnown = false

                end

                AddRow(
                    "|cFFFFFF" ..
                    name ..
                    "|r" ..
                    pointsText,
                    false,
                    1,
                    skill.icon
                )

            else

                AddRow(
                    "|c777777Nicht belegt|r",
                    false,
                    1
                )

            end

        end

        local groupTotalText

        if groupPointsKnown then

            groupTotalText =
                tostring(groupPoints)

        else

            groupTotalText =
                "nicht vollständig bekannt"

        end

        AddRow(
            "|c" ..
            group.color ..
            "Aktive Punkte: " ..
            groupTotalText ..
            "|r",
            false,
            3
        )

        local discipline =
            RMS.GetSavedChampionDiscipline(
                champion,
                group.disciplineType
            )

        if discipline then

            AddRow(
                "|cAAAAAAPassiv: " ..
                tostring(discipline.passivePoints) ..
                "  |  Nicht aktiv: " ..
                tostring(discipline.unslottedPoints) ..
                "|r",
                false,
                0
            )

            AddRow(
                "|c" ..
                group.color ..
                "Verteilt: " ..
                tostring(discipline.spentPoints) ..
                "  |  Frei: " ..
                tostring(discipline.unspentPoints) ..
                "|r",
                false,
                0
            )

        end

    end

    AddRow(
        "|c33FF33SHIFT + Linksklick: Speichern|r",
        false,
        8
    )

    return rows
end

-- ========================================
-- STANDARD TOOLTIP
-- ========================================

function RMS.GetChampionTooltipText(index)

    local rows =
        RMS.GetChampionTooltipRows(index)

    local lines = {}

    for _, row in ipairs(rows) do
        table.insert(lines, row.text)
    end

    return table.concat(lines, "\n")
end

-- ========================================
-- CHAMPION SYMBOLE AUSBLENDEN
-- ========================================

function RMS.HideChampionTooltipIcons()

    local UI = RMS.UI

    if not UI then
        return
    end

    if not UI.championTooltipIcons then
        return
    end

    for _, icon in pairs(
        UI.championTooltipIcons
    ) do

        icon:SetHidden(true)

    end
end

-- ========================================
-- CHAMPION SYMBOL ERSTELLEN
-- ========================================

function RMS.GetChampionTooltipIcon(index)

    local UI = RMS.UI

    UI.championTooltipIcons =
        UI.championTooltipIcons or {}

    if UI.championTooltipIcons[index] then
        return UI.championTooltipIcons[index]
    end

    local icon =
        WINDOW_MANAGER:CreateControl(
            "RMSChampionTooltipIcon" ..
            tostring(index),
            UI.equipmentTooltip,
            CT_TEXTURE
        )

    icon:SetDimensions(24, 24)
    icon:SetColor(1, 1, 1, 1)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(103)
    icon:SetMouseEnabled(false)
    icon:SetHidden(true)

    UI.championTooltipIcons[index] = icon

    return icon
end

-- ========================================
-- SEITLICHES CHAMPION FENSTER
-- ========================================

function RMS.ShowChampionTooltip(control, index)

    local UI = RMS.UI

    UI.HideTooltip()

    if not UI.CreateEquipmentTooltip
        or not UI.LayoutEquipmentTooltip
        or not UI.PositionEquipmentTooltip then

        UI.ShowTooltip(
            control,
            RMS.GetChampionTooltipText(index)
        )

        return
    end

    if not UI.equipmentTooltip then
        UI.CreateEquipmentTooltip()
    end

    local tooltip =
        UI.equipmentTooltip

    local settings =
        UI.equipmentTooltipSettings

    local rows =
        RMS.GetChampionTooltipRows(index)

    local screenWidth =
        GuiRoot:GetWidth()

    local screenHeight =
        GuiRoot:GetHeight()

    local width = math.min(
        420,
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

    local fontSize =
        settings.fontSize

    local function LayoutRows()

        RMS.HideChampionTooltipIcons()

        UI.LayoutEquipmentTooltip(
            rows,
            width,
            fontSize
        )

        local y = settings.padding

        for rowIndex, row in ipairs(rows) do

            local label =
                UI.equipmentTooltipLines[rowIndex]

            y = y + row.spacing

            local hasIcon =
                type(row.icon) == "string"
                and row.icon ~= ""

            local iconOffset =
                hasIcon and 32 or 0

            label:ClearAnchors()

            label:SetAnchor(
                TOPLEFT,
                tooltip,
                TOPLEFT,
                settings.padding + iconOffset,
                y
            )

            label:SetWidth(
                width -
                settings.padding * 2 -
                iconOffset
            )

            if label.SetWrapMode then

                label:SetWrapMode(
                    TEXT_WRAP_MODE_TRUNCATE
                )

            end

            label:SetHeight(500)

            local lineHeight = math.max(
                fontSize + 4,
                label:GetTextHeight()
            )

            if hasIcon then

                lineHeight = math.max(
                    lineHeight,
                    26
                )

                local icon =
                    RMS.GetChampionTooltipIcon(
                        rowIndex
                    )

                icon:ClearAnchors()

                icon:SetAnchor(
                    TOPLEFT,
                    tooltip,
                    TOPLEFT,
                    settings.padding,
                    y
                )

                icon:SetTexture(row.icon)
                icon:SetHidden(false)

            end

            label:SetHeight(lineHeight)

            y = y +
                lineHeight +
                settings.lineSpacing

        end

        return y + settings.padding
    end

    local height = LayoutRows()

    while height > screenHeight - 20
        and fontSize > settings.minimumFontSize do

        fontSize = fontSize - 1

        height = LayoutRows()

    end

    tooltip:SetHeight(height)

    UI.PositionEquipmentTooltip(control)

    tooltip:SetHidden(false)
end

-- ========================================
-- CHAMPION UI ERWEITERUNG
-- ========================================

function RMS.InstallChampionTooltip()

    local UI = RMS.UI

    if not UI then
        return
    end

    if UI.championTooltipInstalled then
        return
    end

    local originalShowCategoryTooltip =
        UI.ShowCategoryTooltip

    local originalHideTooltip =
        UI.HideTooltip

    if type(originalShowCategoryTooltip)
        ~= "function" then

        return
    end

    function UI.ShowCategoryTooltip(slot)

        if slot.functionData
            and slot.functionData.key
                == "champion" then

            RMS.ShowChampionTooltip(
                slot,
                slot.setupIndex
            )

            return
        end

        return originalShowCategoryTooltip(slot)
    end

    function UI.HideTooltip()

        RMS.HideChampionTooltipIcons()

        return originalHideTooltip()
    end

    UI.championTooltipInstalled = true
end

-- ========================================
-- CHAMPION MODUL BEIM ADDONSTART LADEN
-- ========================================

local originalInitialize = RMS.Initialize

function RMS.Initialize(...)

    RMS.InstallChampionTooltip()

    return originalInitialize(...)
end

-- ========================================
-- DATEIENDE
-- ========================================