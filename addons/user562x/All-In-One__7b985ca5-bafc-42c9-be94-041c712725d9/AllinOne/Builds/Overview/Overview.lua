local ME = AllinOne
local Builds = ME.Builds
local Shared = Builds.share

--------------------------------------------------
-- Overview
--------------------------------------------------
Shared.OVERVIEW_SCENE  = ME.name .. "_BuildOverview"
Shared.OVERVIEW_NAME   = ME.name .. "_BuildOverview"
local FRAME_W         = 1856
local BODY_H          = 1078
local INFO_GAP        = 10
local INFO_W          = 464
local INFO_PAD        = 24
local MAIN_W          = FRAME_W - INFO_GAP - INFO_W
local FRAME_TOP       = 16
local HEADER_H        = 84
local BODY_TOP        = 94
local FRAME_H         = BODY_TOP + BODY_H
local ICON_SIZE       = 60
local SLOT_W          = 112
local ULT_GAP         = 20
local BAR_LABEL_W     = 150
local SKILL_NAME_W    = 108
Shared.ROW_ICON        = 30
Shared.ROW_H           = 34
local TITLE_H         = 42
local ROW_FONT        = 26
local TITLE_FONT      = 32
local GROUP_GAP       = 14
local GRID_GAP        = 40
local COLUMN_TOP      = 490
local LABEL_COLOR     = "BFC7D6"
local COLUMN_MAX      = { 500, 320, 320, 320 }
local COLUMN_GAP_MIN  = 30
local COLUMN_GAP_MAX  = 140
local SIDE_MARGIN     = 40
local SIDE_EDGE       = 80
local BARS_TOP        = 22
local BARS_BOTTOM     = 294
local WHEEL_BAR_GAP   = 30
local WHEEL_BOX       = 44
local WHEEL_ICON      = 38
local WHEEL_RADIUS    = 170
local WHEEL_TEXT      = { w = SKILL_NAME_W, h = 66, font = 18, lines = 3, drop = 54 }
local WHEEL_BASE      = 2 * (WHEEL_RADIUS + zo_max(WHEEL_BOX, WHEEL_TEXT.w) / 2)
local GEAR_TEXT       = {
    width = zo_floor((500 - 30 - 10) * 0.88),
    short = {
        { "Maximum ", "Max " },
        { "Magicka", "Mag" },
        { "Stamina", "Stam" },
        { "Health", "HP" },
    },
}
local WEIGHT_STYLE    = {
    [ARMORTYPE_LIGHT]  = { letter = "L", color = "5A8CE6" },
    [ARMORTYPE_MEDIUM] = { letter = "M", color = "5AB45A" },
    [ARMORTYPE_HEAVY]  = { letter = "H", color = "E05A5A" },
}
Shared.NOTE_COLOR      = "A0A0A0"
local PAGE_TOP        = 36
local PAGE_COLUMN_W   = 410
local PAGE_COLUMN_GAP = 50
local DISCIPLINE_STYLE = {
    [CHAMPION_DISCIPLINE_TYPE_WORLD]        = { color = "5AB45A", icon = "EsoUI/Art/Champion/Gamepad/gp_quickmenu_world.dds" },
    [CHAMPION_DISCIPLINE_TYPE_COMBAT]       = { color = "5A8CE6", icon = "EsoUI/Art/Champion/Gamepad/gp_quickmenu_combat.dds" },
    [CHAMPION_DISCIPLINE_TYPE_CONDITIONING] = { color = "E05A5A", icon = "EsoUI/Art/Champion/Gamepad/gp_quickmenu_conditioning.dds" },
}
local ATTRIBUTE_COLORS = {
    [ATTRIBUTE_HEALTH]  = "E05A5A",
    [ATTRIBUTE_MAGICKA] = "5A8CE6",
    [ATTRIBUTE_STAMINA] = "5AB45A",
}

Shared.overview = {}

local function Font(size)
    local sv = ME.savedVariables
    local face = sv and sv.settingsFont or "EsoUI/Common/Fonts/FTN57.otf"
    return string.format("%s|%d|soft-shadow-thick", face, size)
end

local function NewLabel(name, parent, size, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(Font(size))
    label:SetColor(ZO_ColorDef:New(color or "FFFFFF"):UnpackRGBA())
    label:SetDrawLevel(5)
    return label
end

local function NewIcon(name, parent, size)
    local icon = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    icon:SetDimensions(size, size)
    icon:SetDrawLevel(5)
    return icon
end

local function NewBox(name, parent)
    local box = ME:CreateRoundBox(name, parent, 1)
    local opacity = (ME.savedVariables and ME.savedVariables.settingsOpacity or 100) / 100
    box:SetFillColor(0, 0, 0, 0.85 * opacity)
    box:SetCorner(18)
    return box
end

local function CreateInfoTip(parent)
    if not (ZO_ScrollTooltip_Gamepad and ZO_TOOLTIP_STYLES) then return nil end
    local ok, control = pcall(function()
        return WINDOW_MANAGER:CreateControlFromVirtual(Shared.OVERVIEW_NAME .. "InfoTip", parent, "ZO_ScrollTooltip_Gamepad")
    end)
    if not (ok and control) then return nil end
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, INFO_PAD, INFO_PAD)
    control:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -INFO_PAD - 30, -INFO_PAD)

    local style = {}
    local base = ZO_TOOLTIP_STYLES.tooltip
    if type(base) == "table" then
        for k, v in pairs(base) do style[k] = v end
    end
    style.width = INFO_W - INFO_PAD * 2 - 30
    local styles = setmetatable({ myExtrasOverviewTip = style }, { __index = ZO_TOOLTIP_STYLES })
    local initOk = pcall(function() ZO_ScrollTooltip_Gamepad:Initialize(control, styles, "myExtrasOverviewTip") end)
    if not initOk then
        control:SetHidden(true)
        return nil
    end
    control.useFadeGradient = false
    local indicator = control.scrollIndicator or control:GetNamedChild("ScrollIndicator")
    if indicator then
        indicator:ClearAnchors()
        indicator:SetAnchor(CENTER, parent, RIGHT, -INFO_PAD - 4, 0)
    end
    return control
end

function Shared.CreateOverview()
    if Shared.overview.root then return end
    local root = WINDOW_MANAGER:CreateTopLevelWindow(Shared.OVERVIEW_NAME)
    root:SetAnchorFill(GuiRoot)
    root:SetDrawTier(DT_HIGH)
    root:SetHidden(true)
    Shared.overview.root = root

    local frame = WINDOW_MANAGER:CreateControl(Shared.OVERVIEW_NAME .. "Frame", root, CT_CONTROL)
    frame:SetDimensions(FRAME_W, FRAME_H)
    frame:SetAnchor(TOP, root, TOP, 0, FRAME_TOP)
    Shared.overview.frame = frame

    local header = NewBox(Shared.OVERVIEW_NAME .. "Header", frame)
    header.control:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, 0)
    header.control:SetDimensions(FRAME_W, HEADER_H)
    Shared.overview.header = header

    Shared.overview.title = NewLabel(Shared.OVERVIEW_NAME .. "Title", frame, 40)
    Shared.overview.title:SetAnchor(TOP, frame, TOP, 0, 6)
    Shared.overview.saved = NewLabel(Shared.OVERVIEW_NAME .. "Saved", frame, 22, "BFC7D6")
    Shared.overview.saved:SetAnchor(TOP, Shared.overview.title, BOTTOM, 0, 2)

    local body = NewBox(Shared.OVERVIEW_NAME .. "Body", frame)
    body.control:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, BODY_TOP)
    body.control:SetDimensions(MAIN_W, BODY_H)
    Shared.overview.body = body

    local infoBox = ME:CreateRoundBox(Shared.OVERVIEW_NAME .. "InfoBox", frame, 0)
    infoBox:SetFillColor(0, 0, 0, 0.85 * ((ME.savedVariables and ME.savedVariables.settingsOpacity or 100) / 100))
    infoBox:SetCorner(18)
    infoBox.control:SetAnchor(TOPLEFT, frame, TOPLEFT, MAIN_W + INFO_GAP, BODY_TOP)
    infoBox.control:SetDimensions(INFO_W, BODY_H)
    Shared.overview.infoBox = infoBox
    Shared.overview.info = CreateInfoTip(infoBox.control)
    local area = body.control

    local first, last = Shared.SlotRange()
    local barW = (last - first + 1) * SLOT_W + ULT_GAP
    local barsGroup = WINDOW_MANAGER:CreateControl(Shared.OVERVIEW_NAME .. "BarsGroup", area, CT_CONTROL)
    barsGroup:SetDimensions(barW, BARS_BOTTOM - BARS_TOP)
    Shared.overview.barsGroup = barsGroup
    Shared.overview.barW = barW

    Shared.overview.bars = {}
    Shared.overview.barLabels = {}
    for barIndex, category in ipairs(Shared.BAR_CATEGORIES) do
        local bar = { slots = {} }
        local top = (barIndex - 1) * 138
        bar.label = NewLabel(Shared.OVERVIEW_NAME .. "BarLabel" .. barIndex, barsGroup, 28, LABEL_COLOR)
        bar.label:SetText(Shared.BAR_NAMES[category])
        bar.label:SetDimensions(BAR_LABEL_W, 40)
        bar.label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        bar.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        bar.label:SetAnchor(TOPRIGHT, barsGroup, TOPLEFT, -24, top + (ICON_SIZE + 8 - 40) / 2)
        Shared.overview.barLabels[#Shared.overview.barLabels + 1] = bar.label
        local x = 0
        for slot = first, last do
            if slot == last then x = x + ULT_GAP end
            local slotName = Shared.OVERVIEW_NAME .. "Bar" .. barIndex .. "Slot" .. slot
            local frameBox = ME:CreateRoundBox(slotName .. "Box", barsGroup, 3)
            frameBox:SetFillColor(0.12, 0.12, 0.12, 1)
            frameBox:SetCorner(8)
            frameBox.control:SetDimensions(ICON_SIZE + 8, ICON_SIZE + 8)
            frameBox.control:SetAnchor(TOPLEFT, barsGroup, TOPLEFT, x + (SLOT_W - ICON_SIZE) / 2 - 4, top)
            local icon = NewIcon(slotName .. "Icon", barsGroup, ICON_SIZE)
            icon:SetAnchor(CENTER, frameBox.control, CENTER, 0, 0)
            local name = NewLabel(slotName .. "Name", barsGroup, 22)
            name:SetDimensions(SKILL_NAME_W, 60)
            name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            name:SetVerticalAlignment(TEXT_ALIGN_TOP)
            name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            name:SetMaxLineCount(2)
            name:SetAnchor(TOP, frameBox.control, BOTTOM, 0, 6)
            bar.slots[slot] = { box = frameBox, icon = icon, name = name }
            x = x + SLOT_W
        end
        Shared.overview.bars[category] = bar
    end

    local wheelSize = WHEEL_BASE
    local wheel = WINDOW_MANAGER:CreateControl(Shared.OVERVIEW_NAME .. "Wheel", area, CT_CONTROL)
    wheel:SetDimensions(wheelSize, wheelSize)
    Shared.overview.wheel = wheel
    Shared.overview.wheelSize = wheelSize
    local wheelTitle = NewLabel(Shared.OVERVIEW_NAME .. "WheelTitle", wheel, 28, LABEL_COLOR)
    wheelTitle:SetText("Quickslots")
    wheelTitle:SetAnchor(CENTER, wheel, CENTER, 0, 0)
    Shared.overview.quickslots = {}
    for index, slot in ipairs(Shared.QUICKSLOT_ORDER) do
        local slotName = Shared.OVERVIEW_NAME .. "Quick" .. slot
        local box = ME:CreateRoundBox(slotName .. "Box", wheel, 3)
        box:SetCorner(8)
        local icon = NewIcon(slotName .. "Icon", wheel, WHEEL_ICON)
        icon:SetAnchor(CENTER, box.control, CENTER, 0, 0)
        local name = NewLabel(slotName .. "Name", wheel, WHEEL_TEXT.font)
        name:SetDimensions(WHEEL_TEXT.w, WHEEL_TEXT.h)
        name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        name:SetVerticalAlignment(TEXT_ALIGN_TOP)
        name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        name:SetMaxLineCount(WHEEL_TEXT.lines)
        name:SetAnchor(TOP, box.control, BOTTOM, 0, 6)
        Shared.overview.quickslots[slot] = { box = box, icon = icon, name = name, index = index }
    end

    local count = 0
    local cursor = {}
    Shared.overview.columns = {}
    for i = 1, #COLUMN_MAX do
        local column = WINDOW_MANAGER:CreateControl(Shared.OVERVIEW_NAME .. "Column" .. i, area, CT_CONTROL)
        column:SetDimensions(COLUMN_MAX[i], 10)
        column:SetAnchor(TOPLEFT, area, TOPLEFT, 0, COLUMN_TOP)
        Shared.overview.columns[i] = { control = column, labels = {} }
    end

    local function Track(column, label, x)
        local list = Shared.overview.columns[column].labels
        list[#list + 1] = { label = label, x = x }
    end

    local shifted = nil

    local function Remember(control, parent, x, y)
        if shifted then shifted[#shifted + 1] = { control = control, parent = parent, x = x, y = y } end
    end

    local function Title(column, text, color)
        count = count + 1
        local parent = Shared.overview.columns[column].control
        local y = cursor[column] or 0
        local label = NewLabel(Shared.OVERVIEW_NAME .. "Title" .. count, parent, TITLE_FONT, color or LABEL_COLOR)
        label:SetText(text or "")
        label:SetDimensions(COLUMN_MAX[column], TITLE_H)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        label:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
        Remember(label, parent, 0, y)
        Track(column, label, 0)
        cursor[column] = y + TITLE_H
        return label
    end

    local function Row(column)
        count = count + 1
        local parent = Shared.overview.columns[column].control
        local y = cursor[column] or 0
        local row = {}
        row.icon = NewIcon(Shared.OVERVIEW_NAME .. "RowIcon" .. count, parent, Shared.ROW_ICON)
        row.icon:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y + (Shared.ROW_H - Shared.ROW_ICON) / 2)
        row.name = NewLabel(Shared.OVERVIEW_NAME .. "RowName" .. count, parent, ROW_FONT)
        row.name:SetDimensions(COLUMN_MAX[column] - Shared.ROW_ICON - 10, Shared.ROW_H)
        row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        row.name:SetMaxLineCount(1)
        row.name:SetAnchor(TOPLEFT, parent, TOPLEFT, Shared.ROW_ICON + 10, y)
        Remember(row.icon, parent, 0, y + (Shared.ROW_H - Shared.ROW_ICON) / 2)
        Remember(row.name, parent, Shared.ROW_ICON + 10, y)
        Track(column, row.name, Shared.ROW_ICON + 10)
        cursor[column] = y + Shared.ROW_H
        return row
    end

    local function Gap(column, size)
        cursor[column] = (cursor[column] or 0) + size
    end

    Shared.overview.gear = {}
    Title(1, "Weapons")
    for i, slot in ipairs(Shared.WEAPON_SLOTS) do
        if i == 4 then Gap(1, 8) end
        Shared.overview.gear[slot] = Row(1)
    end
    Gap(1, GROUP_GAP)
    Title(1, "Armor")
    for _, slot in ipairs(Shared.ARMOR_SLOTS) do Shared.overview.gear[slot] = Row(1) end
    Gap(1, GROUP_GAP)
    Title(1, "Jewelry")
    for _, slot in ipairs(Shared.JEWELRY_SLOTS) do Shared.overview.gear[slot] = Row(1) end

    Title(2, "Class Skills")
    Shared.overview.lines = {}
    for i = 1, 3 do Shared.overview.lines[i] = Row(2) end
    Gap(2, GROUP_GAP)
    Title(2, "Class Mastery")
    local masteryCount = 0
    local classType = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if classType then
        for _, lineData in classType:SkillLineIterator() do
            local isMastery = lineData.IsClassMastery and lineData:IsClassMastery()
            if isMastery and lineData.GetClassId and lineData:GetClassId() == GetUnitClassId("player") then
                for _, skillData in lineData:SkillIterator() do
                    if skillData:IsPassive() then masteryCount = masteryCount + 1 end
                end
            end
        end
    end
    Shared.overview.masteryBase = cursor[2] or 0
    Shared.overview.mastery = {}
    for i = 1, zo_max(1, masteryCount) do Shared.overview.mastery[i] = Row(2) end

    Title(3, "Attributes")
    Shared.overview.attributes = {}
    for _, attribute in ipairs(Shared.ATTRIBUTES) do
        local row = Row(3)
        row.icon:SetHidden(true)
        row.name:ClearAnchors()
        row.name:SetAnchor(TOPLEFT, row.icon, TOPLEFT, 0, -(Shared.ROW_H - Shared.ROW_ICON) / 2)
        local list = Shared.overview.columns[3].labels
        list[#list].x = 0
        Shared.overview.attributes[attribute] = row.name
    end

    Title(4, "Mundus")
    Shared.overview.mundus = {}
    for i = 1, 2 do Shared.overview.mundus[i] = Row(4) end

    Shared.overview.sideTop = zo_max(cursor[3] or 0, cursor[4] or 0)
    local gridTop = zo_max(cursor[2] or 0, Shared.overview.sideTop) + GRID_GAP
    Shared.overview.gridTop = gridTop
    for i = 2, 4 do cursor[i] = gridTop end
    shifted = {}
    Shared.overview.shifted = shifted

    Shared.overview.champion = {}
    local cpFirst, cpLast = GetAssignableChampionBarStartAndEndSlots()
    local lastDiscipline
    for slot = cpFirst or 1, cpLast or 0 do
        local disciplineId = GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION)
        if disciplineId ~= lastDiscipline then
            local column = zo_min(4, 2 + #Shared.overview.champion)
            local style = DISCIPLINE_STYLE[GetChampionDisciplineType(disciplineId)] or {}
            Shared.overview.champion[#Shared.overview.champion + 1] = {
                disciplineId = disciplineId,
                column = column,
                title = Title(column, "", style.color),
                name = ZO_CachedStrFormat("<<C:1>>", GetChampionDisciplineName(disciplineId)),
                icon = style.icon,
                rows = {},
            }
            lastDiscipline = disciplineId
        end
        local group = Shared.overview.champion[#Shared.overview.champion]
        group.rows[slot] = Row(group.column)
    end
    for disciplineIndex = 1, GetNumChampionDisciplines() do
        local disciplineId = GetChampionDisciplineId(disciplineIndex)
        for _, group in ipairs(Shared.overview.champion) do
            if group.disciplineId == disciplineId then
                local count = 0
                for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
                    local skillId = GetChampionSkillId(disciplineIndex, skillIndex)
                    if skillId and not CanChampionSkillTypeBeSlotted(GetChampionSkillType(skillId)) then
                        count = count + 1
                    end
                end
                group.passiveMax = count
            end
        end
    end
    local cpBottom = 0
    for i = 2, 4 do cpBottom = zo_max(cpBottom, cursor[i] or 0) end
    Shared.overview.lowerTop = cpBottom + GROUP_GAP
    local lower = WINDOW_MANAGER:CreateControl(Shared.OVERVIEW_NAME .. "Lower", area, CT_CONTROL)
    Shared.overview.lower = lower
    Shared.overview.lowerH = Shared.ROW_H + 8 + TITLE_H + 26 + 4 * Shared.ROW_H
    local function CenterLabel(name, size, color)
        local label = NewLabel(Shared.OVERVIEW_NAME .. name, lower, size, color)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        return label
    end
    Shared.overview.lowerPassives = CenterLabel("LowerPassives", ROW_FONT)
    Shared.overview.statsTitle = CenterLabel("StatsTitle", TITLE_FONT, LABEL_COLOR)
    Shared.overview.statsTitle:SetText("Stats")
    Shared.overview.statsNote = CenterLabel("StatsNote", 20, Shared.NOTE_COLOR)
    Shared.overview.statCells = {}
    local grid = {
        { STAT_HEALTH_MAX, STAT_POWER, STAT_PHYSICAL_PENETRATION },
        { STAT_MAGICKA_MAX, STAT_SPELL_POWER, STAT_SPELL_PENETRATION },
        { STAT_STAMINA_MAX, STAT_CRITICAL_STRIKE, STAT_PHYSICAL_RESIST },
        { false, STAT_SPELL_CRITICAL, STAT_SPELL_RESIST },
    }
    for rowIndex, list in ipairs(grid) do
        for columnIndex, stat in ipairs(list) do
            count = count + 1
            local cell = { label = CenterLabel("StatCell" .. count, 22), row = rowIndex, column = columnIndex }
            if stat then cell.stat = stat else cell.effects = true end
            Shared.overview.statCells[#Shared.overview.statCells + 1] = cell
        end
    end

    local pageView = WINDOW_MANAGER:CreateControl(Shared.OVERVIEW_NAME .. "Passives", area, CT_CONTROL)
    pageView:SetAnchorFill(area)
    pageView:SetHidden(true)
    Shared.overview.passiveView = pageView
    local groups = #Shared.overview.champion
    local pageLeft = (MAIN_W - (groups * PAGE_COLUMN_W + (groups - 1) * PAGE_COLUMN_GAP)) / 2
    local pageRowH, pageIcon, pageFont, pageGap = 48, 40, 36, 12
    local pageTitleFont, pageTitleH = 44, 56
    Shared.overview.page = { rowH = pageRowH, icon = pageIcon, gap = pageGap, titleH = pageTitleH }
    for index, group in ipairs(Shared.overview.champion) do
        local x = pageLeft + (index - 1) * (PAGE_COLUMN_W + PAGE_COLUMN_GAP)
        local style = DISCIPLINE_STYLE[GetChampionDisciplineType(group.disciplineId)] or {}
        count = count + 1
        local title = NewLabel(Shared.OVERVIEW_NAME .. "PageTitle" .. count, pageView, pageTitleFont, style.color or LABEL_COLOR)
        title:SetDimensions(PAGE_COLUMN_W, pageTitleH)
        title:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, PAGE_TOP)
        title:SetText(group.name .. " Passives")
        group.pageTitle = title
        group.pageRows = {}
        for i = 1, zo_max(1, group.passiveMax or 0) do
            count = count + 1
            local top = PAGE_TOP + pageTitleH + 8 + (i - 1) * pageRowH
            local row = { rowH = pageRowH, iconSize = pageIcon, gap = pageGap }
            row.icon = NewIcon(Shared.OVERVIEW_NAME .. "PageIcon" .. count, pageView, pageIcon)
            row.icon:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, top + (pageRowH - pageIcon) / 2)
            row.name = NewLabel(Shared.OVERVIEW_NAME .. "PageName" .. count, pageView, pageFont)
            row.name:SetDimensions(PAGE_COLUMN_W - pageIcon - pageGap, pageRowH)
            row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            row.name:SetMaxLineCount(1)
            row.name:SetAnchor(TOPLEFT, pageView, TOPLEFT, x + pageIcon + pageGap, top)
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
            group.pageRows[i] = row
        end
    end

    shifted = nil
    local contentBottom = cursor[1] or 0
    local fewest = (Shared.overview.gridTop or 0) - (#Shared.overview.mastery - 1) * Shared.ROW_H
    for i = 2, #COLUMN_MAX do
        contentBottom = zo_max(contentBottom, (cursor[i] or 0) - (Shared.overview.gridTop or 0) + zo_max(fewest, Shared.overview.sideTop + GRID_GAP))
    end
    local bodyH = zo_max(BODY_H, COLUMN_TOP + contentBottom + 32)
    body.control:SetDimensions(MAIN_W, bodyH)
    infoBox.control:SetDimensions(INFO_W, bodyH)
    frame:SetDimensions(FRAME_W, BODY_TOP + bodyH)
    Shared.overview.frameH = BODY_TOP + bodyH
    Shared.overview.bodyH = bodyH
    Shared.overview.baseBodyH = bodyH

    local fragment = ZO_SimpleSceneFragment:New(root)
    local scene = ZO_Scene:New(Shared.OVERVIEW_SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(fragment)
    Shared.overview.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name     = "View Passives",
            keybind  = "UI_SHORTCUT_PRIMARY",
            visible  = function() return Shared.overview.SelectedGroup ~= nil and Shared.overview.SelectedGroup() ~= nil end,
            callback = function() if Shared.overview.OpenPassives then Shared.overview.OpenPassives() end end,
        },
        {
            name     = "Share",
            keybind  = "UI_SHORTCUT_TERTIARY",
            visible  = function()
                local build = Shared.overview.build
                return build ~= nil and not build.clean and not build.shared and ME.SharedBuilds ~= nil and Shared.overview.view ~= "passives"
            end,
            callback = function()
                if ME.SharedBuilds and Shared.overview.build then ME.SharedBuilds:ShareBuild(Shared.overview.build) end
            end,
        },
        {
            name     = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind  = "UI_SHORTCUT_NEGATIVE",
            callback = function()
                if Shared.overview.view == "passives" and Shared.overview.ClosePassives then
                    Shared.overview.ClosePassives()
                else
                    SCENE_MANAGER:HideCurrentScene()
                end
            end,
        },
    }
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(Shared.overview.keybinds)
        elseif newState == SCENE_SHOWN then
            if Shared.overview.OnShown then Shared.overview.OnShown() end
        elseif newState == SCENE_HIDING then
            if Shared.overview.OnHiding then Shared.overview.OnHiding() end
        elseif newState == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(Shared.overview.keybinds)
        end
    end)
    Shared.overview.scene = scene
end

function Shared.SlotAbility(entry)
    if type(entry) ~= "table" then return nil end
    local abilityId = (entry.s and entry.s ~= 0 and entry.s) or entry.a
    local skillData = Shared.FindSkill(entry)
    if skillData and Shared.IsCrafted(skillData) then
        local craftedId = skillData:GetCraftedAbilityId()
        if abilityId == craftedId or not abilityId or abilityId == 0 then
            abilityId = GetAbilityIdForCraftedAbilityId(craftedId)
        end
    end
    return abilityId
end

function Shared.TextWidth(label, text)
    local width = label:GetStringWidth(text) or 0
    local scale = GetUIGlobalScale and GetUIGlobalScale() or 1
    if scale > 0 then width = width / scale end
    if width <= 0 then return label:GetWidth() end
    return width
end

function GEAR_TEXT.Enchant(link)
    local _, header = GetItemLinkEnchantInfo(link)
    if type(header) ~= "string" or header == "" then return nil end
    local name = zo_strformat("<<1>>", header)
    name = name:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    name = name:gsub("%s+[Ee][Nn][Cc][Hh][Aa][Nn][Tt][Mm][Ee][Nn][Tt]$", "")
    if name == "" then return nil end
    return name
end

function GEAR_TEXT.Short(name, level)
    for i = 1, level do
        local pair = GEAR_TEXT.short[i]
        if pair then name = name:gsub(pair[1], pair[2]) end
    end
    return name
end

local function GearNote(link, enchant)
    local parts = {}
    local weight = WEIGHT_STYLE[GetItemLinkArmorType(link)]
    if weight then parts[#parts + 1] = "|c" .. weight.color .. weight.letter .. "|r" end
    local trait = GetItemLinkTraitInfo(link)
    if trait and trait ~= ITEM_TRAIT_TYPE_NONE then
        parts[#parts + 1] = "|c" .. Shared.NOTE_COLOR .. GetString("SI_ITEMTRAITTYPE", trait) .. "|r"
    end
    if enchant then parts[#parts + 1] = "|c" .. Shared.NOTE_COLOR .. enchant .. "|r" end
    if #parts == 0 then return "" end
    return "  |c" .. Shared.NOTE_COLOR .. "(|r" .. table.concat(parts, "|c" .. Shared.NOTE_COLOR .. ", |r") .. "|c" .. Shared.NOTE_COLOR .. ")|r"
end

function GEAR_TEXT.Build(label, link)
    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    local color = GetItemQualityColor(GetItemLinkDisplayQuality(link))
    local enchant = GEAR_TEXT.Enchant(link)
    local note = GearNote(link, enchant)
    if enchant then
        for level = 0, #GEAR_TEXT.short do
            note = GearNote(link, GEAR_TEXT.Short(enchant, level))
            if Shared.TextWidth(label, color:Colorize(name) .. note) <= GEAR_TEXT.width then
                return color:Colorize(name) .. note
            end
        end
    elseif Shared.TextWidth(label, color:Colorize(name) .. note) <= GEAR_TEXT.width then
        return color:Colorize(name) .. note
    end
    local cut = name
    while #cut > 4 do
        cut = cut:sub(1, -2):gsub("%s+$", "")
        local text = color:Colorize(cut .. "...") .. note
        if Shared.TextWidth(label, text) <= GEAR_TEXT.width then return text end
    end
    return color:Colorize(cut .. "...") .. note
end

local function EmptyRow(row, text, icon)
    row.icon:SetTexture(icon or "")
    row.icon:SetColor(1, 1, 1, 0.35)
    row.icon:SetHidden(icon == nil or icon == "")
    row.name:SetText(text or "")
    row.name:SetColor(ZO_ColorDef:New(Shared.EMPTY_COLOR):UnpackRGBA())
end

local function FitOverview()
    local rootW, rootH = GuiRoot:GetDimensions()
    local scale = math.min(1, (rootW - 40) / FRAME_W, (rootH - FRAME_TOP - 90) / (Shared.overview.frameH or FRAME_H))
    Shared.overview.frame:SetScale(scale)
end

function Shared.FillOverview(build)
    FitOverview()
    Shared.overview.build = build
    local accent = ZO_ColorDef:New(ME:AccentHex())
    Shared.overview.title:SetText(build.name)
    Shared.overview.title:SetColor(accent:UnpackRGBA())
    if build.shared then
        local when = build.saved and ("  |c" .. Shared.NOTE_COLOR .. GetDateStringFromTimestamp(build.saved) .. "|r") or ""
        Shared.overview.saved:SetText("Shared by " .. ME:Accent(build.from or "") .. when)
    elseif build.saved then
        Shared.overview.saved:SetText("Saved: " .. GetDateStringFromTimestamp(build.saved))
    else
        Shared.overview.saved:SetText("")
    end

    local first, last = Shared.SlotRange()
    for _, category in ipairs(Shared.BAR_CATEGORIES) do
        local saved = build.bars and build.bars[category] or {}
        local bar = Shared.overview.bars[category]
        for slot = first, last do
            local entry = saved[slot]
            local abilityId = Shared.SlotAbility(entry)
            local view = bar.slots[slot]
            if abilityId and abilityId ~= 0 then
                view.icon:SetTexture(GetAbilityIcon(abilityId))
                view.icon:SetHidden(false)
                view.name:SetText(Shared.SkillName(abilityId) or "")
                view.name:SetColor(1, 1, 1, 1)
            else
                view.icon:SetHidden(true)
                view.name:SetText("Empty")
                view.name:SetColor(ZO_ColorDef:New(Shared.EMPTY_COLOR):UnpackRGBA())
            end
        end
    end

    local lines = build.lines or {}
    if build.clean then lines = Shared.ClassLines() end
    for i = 1, 3 do
        local row = Shared.overview.lines[i]
        local lineData = lines[i] and SKILLS_DATA_MANAGER:GetSkillLineDataById(lines[i])
        if lineData then
            local icon = lineData.GetPlatformClassIcon and lineData:GetPlatformClassIcon()
            row.icon:SetTexture(icon or "")
            local r, g, b = ME:ClassColor(lineData.GetClassId and lineData:GetClassId())
            row.icon:SetColor(r, g, b, 1)
            row.icon:SetHidden(icon == nil)
            row.name:SetText(Shared.LineName(lineData))
            row.name:SetHidden(false)
        else
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
        end
    end

    local mastery, masteryIcon, masteryClass = {}, nil, nil
    if build.shared then
        for _, abilityId in ipairs(build.mastery or {}) do mastery[#mastery + 1] = abilityId end
        local lineData = build.masteryLine and SKILLS_DATA_MANAGER:GetSkillLineDataById(build.masteryLine)
        masteryIcon = lineData and lineData.GetPlatformClassIcon and lineData:GetPlatformClassIcon() or nil
        masteryClass = lineData and lineData.GetClassId and lineData:GetClassId() or nil
    elseif not build.clean then
        for _, entry in ipairs(Shared.Skills(build)) do
            local lineData = entry.l and SKILLS_DATA_MANAGER:GetSkillLineDataById(entry.l)
            local isMastery = lineData and lineData.IsClassMastery and lineData:IsClassMastery()
            local skillData = isMastery and lineData:GetSkillDataByIndex(entry.i)
            if skillData and skillData:IsPassive() then
                local progression = skillData:GetProgressionData(entry.r or 1)
                local abilityId = progression and progression:GetAbilityId() or entry.a
                if abilityId and abilityId ~= 0 then
                    mastery[#mastery + 1] = abilityId
                    masteryIcon = masteryIcon or (lineData.GetPlatformClassIcon and lineData:GetPlatformClassIcon())
                    masteryClass = masteryClass or (lineData.GetClassId and lineData:GetClassId())
                end
            end
        end
    end
    Shared.overview.masteryList = mastery
    local masteryRows = zo_max(1, #mastery)
    local newGrid = zo_max((Shared.overview.masteryBase or 0) + masteryRows * Shared.ROW_H, Shared.overview.sideTop or 0) + GRID_GAP
    local shift = newGrid - (Shared.overview.gridTop or newGrid)
    Shared.overview.gridShift = shift
    for _, anchor in ipairs(Shared.overview.shifted or {}) do
        anchor.control:ClearAnchors()
        anchor.control:SetAnchor(TOPLEFT, anchor.parent, TOPLEFT, anchor.x, anchor.y + shift)
    end
    for i, row in ipairs(Shared.overview.mastery) do
        local abilityId = mastery[i]
        if abilityId then
            row.icon:SetTexture(masteryIcon or "")
            local r, g, b = ME:ClassColor(masteryClass)
            row.icon:SetColor(r, g, b, 1)
            row.icon:SetHidden(masteryIcon == nil)
            row.name:SetText(Shared.SkillName(abilityId) or "")
            row.name:SetColor(1, 1, 1, 1)
            row.name:SetHidden(false)
        elseif i == 1 then
            EmptyRow(row, "None")
            row.name:SetHidden(false)
        else
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
        end
    end

    for _, attribute in ipairs(Shared.ATTRIBUTES) do
        local points = build.attributes and build.attributes[attribute] or 0
        Shared.overview.attributes[attribute]:SetText("|c" .. ATTRIBUTE_COLORS[attribute] .. Shared.ATTRIBUTE_NAMES[attribute] .. "|r  " .. points)
    end

    local stones = build.mundus or {}
    for i = 1, 2 do
        local row = Shared.overview.mundus[i]
        local stone = stones[i]
        if stone then
            row.icon:SetTexture(ZO_STAT_MUNDUS_ICONS and ZO_STAT_MUNDUS_ICONS[stone] or "")
            row.icon:SetHidden(false)
            row.name:SetText(Shared.MundusName(stone))
            row.name:SetColor(1, 1, 1, 1)
            row.name:SetHidden(false)
        elseif i == 1 then
            row.icon:SetHidden(true)
            row.name:SetText(build.clean and "Stays as it is" or "None")
            row.name:SetColor(ZO_ColorDef:New(Shared.EMPTY_COLOR):UnpackRGBA())
            row.name:SetHidden(false)
        else
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
        end
    end

    local gear = build.gear or {}
    for slot, row in pairs(Shared.overview.gear) do
        local item = gear[slot]
        if item and item.link and item.link ~= "" then
            row.icon:SetTexture(GetItemLinkIcon(item.link))
            row.icon:SetColor(1, 1, 1, 1)
            row.name:SetText(GEAR_TEXT.Build(row.name, item.link))
        else
            EmptyRow(row, GetString("SI_EQUIPSLOT", slot),
                ZO_Character_GetEmptyEquipSlotTexture and ZO_Character_GetEmptyEquipSlotTexture(slot))
        end
    end

    local quickslots = build.quickslots or {}
    for slot, view in pairs(Shared.overview.quickslots) do
        local entry = quickslots[slot]
        if entry and (entry.icon or "") ~= "" then
            view.icon:SetTexture(entry.icon)
            view.icon:SetHidden(false)
            view.box:SetFillColor(0.12, 0.12, 0.12, 1)
            view.box:SetEdgeColor(0.55, 0.55, 0.55, 1)
            local name = entry.n or ""
            if (entry.link or "") ~= "" then name = GetItemLinkName(entry.link) end
            view.name:SetText(name ~= "" and zo_strformat(SI_TOOLTIP_ITEM_NAME, name) or "")
            view.name:SetHidden(false)
        else
            view.name:SetText("")
            view.name:SetHidden(true)
            view.icon:SetHidden(true)
            view.box:SetFillColor(0.12, 0.12, 0.12, 0.45)
            view.box:SetEdgeColor(0.55, 0.55, 0.55, 0.35)
        end
    end

    local champion = build.champion or {}
    local stars = champion.stars or {}
    for _, group in ipairs(Shared.overview.champion) do
        local spent = champion.spent and champion.spent[group.disciplineId] or 0
        group.title:SetText(group.name .. "  |cFFFFFF" .. spent .. "|r")
        for slot, row in pairs(group.rows) do
            local skillId = stars[slot]
            if skillId and skillId ~= 0 then
                row.icon:SetTexture(group.icon or "")
                row.icon:SetColor(1, 1, 1, 1)
                row.icon:SetHidden(group.icon == nil)
                row.name:SetText(ZO_CachedStrFormat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(skillId)))
                row.name:SetColor(1, 1, 1, 1)
            else
                EmptyRow(row, "Empty")
            end
        end
    end

    local slotted = {}
    for _, skillId in pairs(stars) do slotted[skillId] = true end
    local points = champion.points or {}
    local passives = {}
    for disciplineIndex = 1, GetNumChampionDisciplines() do
        local disciplineId = GetChampionDisciplineId(disciplineIndex)
        local list = {}
        for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
            local skillId = GetChampionSkillId(disciplineIndex, skillIndex)
            local spent = skillId and points[skillId] or 0
            if spent > 0 and not slotted[skillId] and not CanChampionSkillTypeBeSlotted(GetChampionSkillType(skillId)) then
                list[#list + 1] = { id = skillId, points = spent }
            end
        end
        passives[disciplineId] = list
    end
    local totalPassives = 0
    for _, group in ipairs(Shared.overview.champion) do
        local list = passives[group.disciplineId] or {}
        group.passiveList = list
        totalPassives = totalPassives + #list
        for i, pageRow in ipairs(group.pageRows) do
            local star = list[i]
            pageRow.star = star
            if star then
                local name = ZO_CachedStrFormat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(star.id))
                local maxPoints = GetChampionSkillMaxPoints(star.id) or star.points
                pageRow.icon:SetTexture(group.icon or "")
                pageRow.icon:SetColor(1, 1, 1, 1)
                pageRow.icon:SetHidden(group.icon == nil)
                pageRow.name:SetText(name .. "  |c" .. Shared.NOTE_COLOR .. star.points .. "/" .. maxPoints .. "|r")
                pageRow.name:SetColor(1, 1, 1, 1)
                pageRow.name:SetHidden(false)
            elseif i == 1 then
                EmptyRow(pageRow, "None")
                pageRow.name:SetHidden(false)
            else
                pageRow.icon:SetHidden(true)
                pageRow.name:SetHidden(true)
            end
        end
    end

    local button = ZO_Keybindings_GetHighestPriorityBindingStringFromAction
        and ZO_Keybindings_GetHighestPriorityBindingStringFromAction("UI_SHORTCUT_PRIMARY", KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP)
    Shared.overview.primaryButton = button
    Shared.overview.lowerPassives:SetText((button and (button .. " ") or "") .. "View Passives (" .. totalPassives .. ")")
    if totalPassives > 0 then
        Shared.overview.lowerPassives:SetColor(1, 1, 1, 1)
    else
        Shared.overview.lowerPassives:SetColor(ZO_ColorDef:New(Shared.EMPTY_COLOR):UnpackRGBA())
    end

    local stats = build.stats
    local note
    if build.clean then
        note = "Clean doesn't have stats."
    elseif type(stats) ~= "table" then
        note = "Save over this build to see its stats."
    else
        note = "As of when this build was saved, including any buffs, debuffs and food you had."
    end
    Shared.overview.statsNote:SetText(note)
    local showStats = type(stats) == "table" and not build.clean
    for _, cell in ipairs(Shared.overview.statCells) do
        local label = cell.label
        label:SetHidden(not showStats)
        if showStats and cell.effects then
            local effects = build.effects or {}
            label:SetText("|c" .. LABEL_COLOR .. "Active Effects|r  " .. #effects)
            label:SetColor(1, 1, 1, 1)
        elseif showStats then
            local value = stats[cell.stat] or 0
            local text = ZO_CommaDelimitNumber(value)
            if cell.stat == STAT_CRITICAL_STRIKE or cell.stat == STAT_SPELL_CRITICAL then
                text = zo_strformat(SI_STAT_VALUE_PERCENT, GetCriticalStrikeChance(value))
            end
            label:SetText("|c" .. LABEL_COLOR .. GetString("SI_DERIVEDSTATS", cell.stat) .. "|r  " .. text)
            label:SetColor(1, 1, 1, 1)
        end
    end

    Shared.overview.lowerY = Shared.overview.lowerTop + (Shared.overview.gridShift or 0)
    local needed = COLUMN_TOP + Shared.overview.lowerY + Shared.overview.lowerH + 24
    local bodyH = zo_max(Shared.overview.baseBodyH or BODY_H, needed)
    if bodyH ~= Shared.overview.bodyH then
        Shared.overview.bodyH = bodyH
        Shared.overview.body.control:SetDimensions(MAIN_W, bodyH)
        Shared.overview.infoBox.control:SetDimensions(INFO_W, bodyH)
        Shared.overview.frame:SetDimensions(FRAME_W, BODY_TOP + bodyH)
        Shared.overview.frameH = BODY_TOP + bodyH
        FitOverview()
    end
end

local function SizeWheel(size)
    local scale = size / WHEEL_BASE
    local radius = WHEEL_RADIUS * scale
    local boxSize = zo_round(WHEEL_BOX * scale)
    local iconSize = zo_round(WHEEL_ICON * scale)
    Shared.overview.wheel:SetDimensions(size, size)
    for _, view in pairs(Shared.overview.quickslots) do
        local angle = math.rad(-90 + (view.index - 1) * 45)
        view.box.control:ClearAnchors()
        view.box.control:SetDimensions(boxSize, boxSize)
        view.box.control:SetAnchor(CENTER, Shared.overview.wheel, CENTER, math.cos(angle) * radius, math.sin(angle) * radius)
        view.icon:SetDimensions(iconSize, iconSize)
        if view.name then view.name:SetDimensions(zo_round(WHEEL_TEXT.w * scale), zo_round(WHEEL_TEXT.h * scale)) end
    end
end

local function LayoutTop()
    local labelW = 0
    for _, label in ipairs(Shared.overview.barLabels) do
        labelW = zo_max(labelW, Shared.TextWidth(label, label:GetText() or ""))
    end
    labelW = zo_min(zo_ceil(labelW), BAR_LABEL_W)
    local size = Shared.overview.wheelSize
    local group = size + WHEEL_BAR_GAP + labelW + 24 + Shared.overview.barW
    local left = (MAIN_W - group) / 2
    local middle = (BARS_TOP + BARS_BOTTOM) / 2 + WHEEL_TEXT.drop
    SizeWheel(size)
    Shared.overview.wheel:ClearAnchors()
    Shared.overview.wheel:SetAnchor(CENTER, Shared.overview.body.control, TOPLEFT, left + size / 2, middle)
    Shared.overview.barsGroup:ClearAnchors()
    local barsTop = middle + (WHEEL_TEXT.h + 6) / 2 - (BARS_BOTTOM - BARS_TOP) / 2
    Shared.overview.barsGroup:SetAnchor(TOPLEFT, Shared.overview.body.control, TOPLEFT, left + size + WHEEL_BAR_GAP + labelW + 24, barsTop)
end

function Shared.LayoutColumns()
    local widths, total = {}, 0
    for i, column in ipairs(Shared.overview.columns) do
        local width = 0
        for _, entry in ipairs(column.labels) do
            local label = entry.label
            local text = label:GetText() or ""
            if not label:IsControlHidden() and text ~= "" then
                width = zo_max(width, entry.x + Shared.TextWidth(label, text))
            end
        end
        widths[i] = zo_min(zo_ceil(width), COLUMN_MAX[i])
        total = total + widths[i]
    end

    local spaces = #widths - 1
    local edge = SIDE_EDGE
    local gap = (MAIN_W - 2 * edge - total) / spaces
    if gap > COLUMN_GAP_MAX then
        gap = COLUMN_GAP_MAX
        edge = (MAIN_W - total - gap * spaces) / 2
    elseif gap < COLUMN_GAP_MIN then
        gap = COLUMN_GAP_MIN
        edge = zo_max(SIDE_MARGIN, (MAIN_W - total - gap * spaces) / 2)
    end

    local x = edge
    local starts = {}
    for i, column in ipairs(Shared.overview.columns) do
        column.control:ClearAnchors()
        column.control:SetAnchor(TOPLEFT, Shared.overview.body.control, TOPLEFT, x, COLUMN_TOP)
        column.control:SetWidth(widths[i])
        starts[i] = x
        x = x + widths[i] + gap
    end
    LayoutTop()

    local lower = Shared.overview.lower
    if lower and starts[2] and starts[4] then
        local left = starts[2]
        local width = zo_max(starts[4] + widths[4], MAIN_W - starts[1]) - left
        lower:ClearAnchors()
        lower:SetAnchor(TOPLEFT, Shared.overview.body.control, TOPLEFT, left, COLUMN_TOP + (Shared.overview.lowerY or Shared.overview.lowerTop or 0))
        lower:SetDimensions(width, Shared.overview.lowerH)
        local function Place(label, x0, y0, w, h)
            label:ClearAnchors()
            label:SetDimensions(w, h)
            label:SetAnchor(TOPLEFT, lower, TOPLEFT, x0, y0)
        end
        Place(Shared.overview.lowerPassives, 0, 0, width, Shared.ROW_H)
        Place(Shared.overview.statsTitle, 0, Shared.ROW_H + 8, width, TITLE_H)
        Place(Shared.overview.statsNote, 0, Shared.ROW_H + 8 + TITLE_H, width, 26)
        local cellW = width / 3
        local gridTop = Shared.ROW_H + 8 + TITLE_H + 26
        for _, cell in ipairs(Shared.overview.statCells) do
            Place(cell.label, (cell.column - 1) * cellW, gridTop + (cell.row - 1) * Shared.ROW_H, cellW, Shared.ROW_H)
        end
    end

    local page, pageView = Shared.overview.page, Shared.overview.passiveView
    if page and pageView then
        local widths, total, tallest = {}, 0, 1
        for index, group in ipairs(Shared.overview.champion) do
            local title = group.pageTitle
            local width = Shared.TextWidth(title, title:GetText() or "")
            local shown = 0
            for _, row in ipairs(group.pageRows) do
                if not row.name:IsControlHidden() then
                    shown = shown + 1
                    width = zo_max(width, page.icon + page.gap + Shared.TextWidth(row.name, row.name:GetText() or ""))
                end
            end
            tallest = zo_max(tallest, shown)
            widths[index] = zo_min(zo_ceil(width) + 4, PAGE_COLUMN_W)
            total = total + widths[index]
        end
        local spaceBetween = PAGE_COLUMN_GAP + 30
        total = total + spaceBetween * zo_max(0, #widths - 1)
        local bodyH = Shared.overview.bodyH or BODY_H
        local blockH = page.titleH + 8 + tallest * page.rowH
        local top = zo_max(PAGE_TOP, (bodyH - blockH) / 2)
        local x = zo_max(SIDE_MARGIN, (MAIN_W - total) / 2)
        for index, group in ipairs(Shared.overview.champion) do
            local columnW = widths[index]
            local title = group.pageTitle
            title:ClearAnchors()
            title:SetDimensions(columnW, page.titleH)
            title:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, top)
            for i, row in ipairs(group.pageRows) do
                local rowTop = top + page.titleH + 8 + (i - 1) * page.rowH
                row.icon:ClearAnchors()
                row.icon:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, rowTop + (page.rowH - page.icon) / 2)
                row.name:ClearAnchors()
                row.name:SetDimensions(columnW - page.icon - page.gap, page.rowH)
                row.name:SetAnchor(TOPLEFT, pageView, TOPLEFT, x + page.icon + page.gap, rowTop)
            end
            x = x + columnW + spaceBetween
        end
    end
end
