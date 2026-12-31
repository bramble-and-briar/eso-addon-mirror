local TT = TrophyTracker

local ROW_ACHIEVEMENT = 1
local ROW_TROPHY = 2
local MAX_TOOLTIP_ZONES = 8

local TrophyList = ZO_SortFilterList:Subclass()
local window, list
local refreshPending = false
local colors = {}
local layout = { version = 0 }

---------------------------------------------------------------------------
-- Layout: everything is sized from the chosen font
---------------------------------------------------------------------------
local MARGIN = 15          -- window edge to list
local INDENT = 10          -- list edge to first column
local COLUMN_GAP = 24
local SORT_ARROW = 18
local SCROLL_BAR = 20
local VISIBLE_ROWS = 20
local MAX_SCREEN_SHARE = 0.92

-- `samples` are the widest values a column is expected to show.
-- Trophy and enemy names are added to their columns in InitializeWindow.
local COLUMNS = {
    { id = "Name",      header = "TROPHY",    samples = {}, arrowSpace = SORT_ARROW },
    { id = "Enemy",     header = "ENEMY",     samples = {}, arrowSpace = SORT_ARROW },
    { id = "Kills",     header = "KILLS",     samples = { "100,000" }, arrowSpace = 0 },
    { id = "Drops",     header = "DROPS",     samples = { "100,000" }, arrowSpace = 0 },
    { id = "Rate",      header = "DROP RATE", samples = { "100.00%" }, arrowSpace = 0 },
    { id = "Collected", header = "COLLECTED", samples = { "12 / 12" }, arrowSpace = SORT_ARROW * 2 },
}

-- Returns column widths by id, their total, and the total without "Collected".
local function MeasureColumns(font)
    local measure = window:GetNamedChild("Measure")
    measure:SetFont(font)
    local function TextWidth(text) return measure:GetStringWidth(text) / GetUIGlobalScale() end

    local widths, total = {}, 0
    for _, column in ipairs(COLUMNS) do
        local width = TextWidth(column.header) + column.arrowSpace
        for _, sample in ipairs(column.samples) do width = math.max(width, TextWidth(sample)) end
        widths[column.id] = math.ceil(width) + COLUMN_GAP
        total = total + widths[column.id]
    end
    return widths, total, total - widths.Collected
end

local function UpdateLayout()
    local size = zo_clamp(TT.sv.settings.fontSize, TT.MIN_FONT_SIZE, TT.MAX_FONT_SIZE)
    local maxWidth = GuiRoot:GetWidth() * MAX_SCREEN_SHARE
    local widths, total, collectedOffset, windowWidth
    repeat
        widths, total, collectedOffset = MeasureColumns(TT.GetFont(size))
        windowWidth = MARGIN * 2 + INDENT + total + SCROLL_BAR
        local fits = windowWidth <= maxWidth or size <= TT.MIN_FONT_SIZE
        if not fits then size = size - 1 end
    until fits

    layout = {
        version = layout.version + 1,
        size = size,
        font = TT.GetFont(size),
        widths = widths,
        collectedOffset = INDENT + collectedOffset,
        trophyHeight = zo_round(size * 5 / 3),
        achievementHeight = zo_round(size * 20 / 9),
    }

    local titleSize = zo_round(size * 5 / 3)
    window:GetNamedChild("Title"):SetFont(TT.GetFont(titleSize))
    window:GetNamedChild("Summary"):SetFont(layout.font)

    local headers = window:GetNamedChild("Headers")
    local headersTop, headerHeight = titleSize + 30, size + 14
    headers:ClearAnchors()
    headers:SetAnchor(TOPLEFT, window, TOPLEFT, MARGIN, headersTop)
    headers:SetAnchor(TOPRIGHT, window, TOPRIGHT, -MARGIN, headersTop)
    headers:SetHeight(headerHeight)
    for _, column in ipairs(COLUMNS) do
        local header = headers:GetNamedChild(column.id)
        header:SetDimensions(widths[column.id], headerHeight)
        header:GetNamedChild("Name"):SetFont(layout.font)
    end

    local height = headersTop + headerHeight + VISIBLE_ROWS * layout.trophyHeight + MARGIN * 2
    window:SetDimensions(windowWidth, math.min(height, GuiRoot:GetHeight() * MAX_SCREEN_SHARE))
    ZO_ScrollList_UpdateDataTypeHeight(list.list, ROW_ACHIEVEMENT, layout.achievementHeight)
    ZO_ScrollList_UpdateDataTypeHeight(list.list, ROW_TROPHY, layout.trophyHeight)
end

local function LayoutAchievementRow(row)
    if row.layoutVersion == layout.version then return end
    row.layoutVersion = layout.version
    local height = layout.achievementHeight
    row:SetHeight(height)

    local iconSize = height - 8
    row:GetNamedChild("Icon"):SetDimensions(iconSize, iconSize)

    local nameOffset = INDENT + iconSize + 8
    local name = row:GetNamedChild("Name")
    name:SetFont(TT.GetFont(layout.size + 2))
    name:SetDimensions(layout.collectedOffset - nameOffset, height)
    name:ClearAnchors()
    name:SetAnchor(LEFT, row, LEFT, nameOffset, 0)

    local collected = row:GetNamedChild("Collected")
    collected:SetFont(layout.font)
    collected:SetDimensions(layout.widths.Collected, height)
    collected:ClearAnchors()
    collected:SetAnchor(LEFT, row, LEFT, layout.collectedOffset, 0)
end

local function LayoutTrophyRow(row)
    if row.layoutVersion == layout.version then return end
    row.layoutVersion = layout.version
    row:SetHeight(layout.trophyHeight)
    for _, column in ipairs(COLUMNS) do
        if column.id ~= "Collected" then
            local label = row:GetNamedChild(column.id)
            label:SetFont(layout.font)
            label:SetDimensions(layout.widths[column.id], layout.trophyHeight)
        end
    end
    local check, dash = row:GetNamedChild("Check"), row:GetNamedChild("Dash")
    check:SetDimensions(layout.size + 4, layout.size + 4)
    dash:SetFont(layout.font)
    for _, symbol in ipairs({ check, dash }) do
        symbol:ClearAnchors()
        symbol:SetAnchor(CENTER, row, LEFT, layout.collectedOffset + layout.widths.Collected / 2, 0)
    end
end

---------------------------------------------------------------------------
-- List
---------------------------------------------------------------------------
function TrophyList:Initialize(control)
    ZO_SortFilterList.Initialize(self, control)
    self.groups = {}
    self.currentSortKey = "name"
    self.currentSortOrder = ZO_SORT_ORDER_UP

    ZO_ScrollList_AddDataType(self.list, ROW_ACHIEVEMENT, "TrophyTrackerAchievementRow", 40,
        function(row, data) self:SetupAchievementRow(row, data) end)
    ZO_ScrollList_AddDataType(self.list, ROW_TROPHY, "TrophyTrackerTrophyRow", 30,
        function(row, data) self:SetupTrophyRow(row, data) end)
    ZO_ScrollList_EnableHighlight(self.list, "ZO_ThinListHighlight")
    self:SetAlternateRowBackgrounds(true)
    self.sortHeaderGroup:SelectHeaderByKey("name", ZO_SortHeaderGroup.SUPPRESS_CALLBACKS)
end

function TrophyList:BuildMasterList()
    self.groups = {}
    local totalCollected, totalTrophies = 0, 0
    for _, achievement in ipairs(TT.ACHIEVEMENTS) do
        local icon, collected, unlocked = TT.GetProgress(achievement)
        local group = { name = achievement.name, icon = icon, unlocked = unlocked, numCollected = 0, rows = {} }
        for _, trophy in ipairs(achievement.trophies) do
            local stats = TT.GetStats(trophy)
            group.rows[#group.rows + 1] = {
                trophy = trophy,
                name = trophy.name,
                enemy = trophy.enemy,
                kills = stats.kills,
                drops = stats.drops,
                rate = TT.GetRate(stats.kills, stats.drops),
                collected = collected[trophy],
            }
            if collected[trophy] then group.numCollected = group.numCollected + 1 end
        end
        totalCollected = totalCollected + group.numCollected
        totalTrophies = totalTrophies + #group.rows
        self.groups[#self.groups + 1] = group
    end
    window:GetNamedChild("Summary"):SetText(string.format("%d / %d collected", totalCollected, totalTrophies))
end

local function SortValue(row, key)
    local value = row[key]
    if key == "collected" then return value and 1 or 0 end
    if value == nil then return -1 end  -- no rate yet
    return value
end

-- Achievements keep their order; sorting applies to the trophies inside each one.
-- The Trophy column sorts by needed/collected, with names always A-Z in each group.
function TrophyList:SortScrollList()
    local key, ascending = self.currentSortKey, self.currentSortOrder == ZO_SORT_ORDER_UP
    if key == "name" then key = "collected" end
    local function Compare(a, b)
        local valueA, valueB = SortValue(a, key), SortValue(b, key)
        if valueA == valueB then return a.name < b.name end
        if ascending then return valueA < valueB end
        return valueA > valueB
    end

    ZO_ScrollList_Clear(self.list)
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    for _, group in ipairs(self.groups) do
        scrollData[#scrollData + 1] = ZO_ScrollList_CreateDataEntry(ROW_ACHIEVEMENT, group)
        if not TT.sv.collapsed[group.name] then
            table.sort(group.rows, Compare)
            for _, row in ipairs(group.rows) do
                scrollData[#scrollData + 1] = ZO_ScrollList_CreateDataEntry(ROW_TROPHY, row)
            end
        end
    end
end

function TrophyList:GetRowColors(data)
    local color
    if data.trophy then
        color = data.collected and colors.collected or colors.missing
    else
        color = data.unlocked and colors.unlocked or colors.achievement
    end
    return color, color
end

function TrophyList:SetupAchievementRow(row, data)
    LayoutAchievementRow(row)
    local icon = row:GetNamedChild("Icon")
    icon:SetHidden(data.icon == nil)
    if data.icon then icon:SetTexture(data.icon) end

    local marker = TT.sv.collapsed[data.name] and "+ " or "- "
    row:GetNamedChild("Name"):SetText(marker .. data.name)
    row:GetNamedChild("Collected"):SetText(string.format("%d / %d", data.numCollected, #data.rows))
    self:SetupRow(row, data)
end

function TrophyList:SetupTrophyRow(row, data)
    LayoutTrophyRow(row)
    row:GetNamedChild("Name"):SetText(data.name)
    row:GetNamedChild("Enemy"):SetText(data.enemy)
    row:GetNamedChild("Kills"):SetText(ZO_CommaDelimitNumber(data.kills))
    row:GetNamedChild("Drops"):SetText(ZO_CommaDelimitNumber(data.drops))
    row:GetNamedChild("Rate"):SetText(TT.FormatRate(data.rate))
    -- Neither is shown if the achievement couldn't be read (collected == nil).
    row:GetNamedChild("Check"):SetHidden(data.collected ~= true)
    row:GetNamedChild("Dash"):SetHidden(data.collected ~= false)
    self:SetupRow(row, data)
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function AddTooltipHeading(text)
    InformationTooltip:AddLine(text, "ZoFontWinH4", ZO_NORMAL_TEXT:UnpackRGB())
end

local function AddTooltipText(text)
    InformationTooltip:AddLine(text, "ZoFontGame", ZO_SELECTED_TEXT:UnpackRGB())
end

local function ShowTrophyTooltip(row, data)
    InitializeTooltip(InformationTooltip, row, RIGHT, -10, 0, LEFT)
    InformationTooltip:AddLine(data.name, "ZoFontWinH2", ZO_SELECTED_TEXT:UnpackRGB())
    AddTooltipText("Dropped by: " .. data.enemy)
    if data.drops > 0 and data.kills > 0 then
        AddTooltipText(string.format("About 1 in every %d kills", zo_round(data.kills / data.drops)))
    end

    ZO_Tooltip_AddDivider(InformationTooltip)
    AddTooltipHeading("Where to find them")
    AddTooltipText(table.concat(data.trophy.locations, ", "))

    local zones = {}
    for zoneId, zone in pairs(TT.GetStats(data.trophy).zones) do
        zones[#zones + 1] = { id = zoneId, kills = zone.kills, drops = zone.drops }
    end
    if #zones == 0 then return end
    table.sort(zones, function(a, b)
        if a.kills ~= b.kills then return a.kills > b.kills end
        return a.id < b.id
    end)

    ZO_Tooltip_AddDivider(InformationTooltip)
    AddTooltipHeading("Your results by zone")
    for i = 1, math.min(#zones, MAX_TOOLTIP_ZONES) do
        local zone = zones[i]
        AddTooltipText(string.format("%s: %d kills, %d drops (%s)",
            zo_strformat("<<C:1>>", GetZoneNameById(zone.id)), zone.kills, zone.drops,
            TT.FormatRate(TT.GetRate(zone.kills, zone.drops))))
    end
end

---------------------------------------------------------------------------
-- XML handlers
---------------------------------------------------------------------------
-- Keep the row colouring code away from artwork (the check mark is meant to be tinted).
function TT.OnRowInitialized(row)
    for _, childName in ipairs({ "BG", "Icon" }) do
        local child = row:GetNamedChild(childName)
        if child then child.nonRecolorable = true end
    end
end

function TT.OnRowMouseEnter(row)
    list:Row_OnMouseEnter(row)
    local data = ZO_ScrollList_GetData(row)
    if data and data.trophy then ShowTrophyTooltip(row, data) end
end

function TT.OnRowMouseExit(row)
    ClearTooltip(InformationTooltip)
    list:Row_OnMouseExit(row)
end

function TT.OnAchievementRowClicked(row)
    local data = ZO_ScrollList_GetData(row)
    if not data then return end
    TT.sv.collapsed[data.name] = not TT.sv.collapsed[data.name] or nil
    list:RefreshSort()
end

function TT.OnWindowMoved()
    TT.sv.left, TT.sv.top = window:GetLeft(), window:GetTop()
end

function TT.OnWindowShown()
    if list then list:RefreshData() end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
function TT.ToggleWindow()
    SCENE_MANAGER:ToggleTopLevel(window)
end

-- An area attack can kill many enemies at once, so batch the redraws.
function TT.RequestRefresh()
    if refreshPending or not window or window:IsHidden() then return end
    refreshPending = true
    zo_callLater(function()
        refreshPending = false
        if not window:IsHidden() then list:RefreshData() end
    end, 250)
end

function TT.ApplySettings()
    for key in pairs(TT.DEFAULT_SETTINGS.colors) do colors[key] = TT.GetColor(key) end
    UpdateLayout()
    if not window:IsHidden() then
        list:RefreshData()
        TT.RequestRefresh()  -- again once the new window size has taken effect
    end
end

function TT.InitializeWindow()
    window = TrophyTrackerWindow
    if TT.sv.left and TT.sv.top then
        window:ClearAnchors()
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, TT.sv.left, TT.sv.top)
    end
    list = TrophyList:New(window)
    SCENE_MANAGER:RegisterTopLevel(window, false)
    -- Skills don't work while the window is open, so close it when the player moves.
    EVENT_MANAGER:RegisterForEvent(TT.name .. "Window", EVENT_NEW_MOVEMENT_IN_UI_MODE, function()
        SCENE_MANAGER:HideTopLevel(window)
    end)

    for _, achievement in ipairs(TT.ACHIEVEMENTS) do
        for _, trophy in ipairs(achievement.trophies) do
            table.insert(COLUMNS[1].samples, trophy.name)
            table.insert(COLUMNS[2].samples, trophy.enemy)
        end
    end
    TT.ApplySettings()
end
