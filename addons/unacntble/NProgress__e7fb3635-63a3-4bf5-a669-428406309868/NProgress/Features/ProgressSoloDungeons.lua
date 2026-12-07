NProgress = NProgress or {}
NProgress.Features = NProgress.Features or {}

local ProgressSoloDungeons = {}
local ActivityLayout = NProgress.ProgressActivityLayout
local ProgressLayout = NProgress.ProgressLayout

local EVENT_NAMESPACE = "NProgress_ProgressSoloDungeons"
local ASYNC_BUILD_BATCH_SIZE = 2
local DRAW_LEVEL = 215
local FONT_SIZE_MIN = 10
local FONT_SIZE_MAX = NProgress.ProgressLayout.FONT_SIZE_MAX
local DEFAULT_FONT_SIZE = 21
local DEFAULT_BACKGROUND_OPACITY = 0
local BACKGROUND_OPACITY_MIN = 0
local BACKGROUND_OPACITY_MAX = 100
local HUD_PADDING = 12
local HEADER_HEIGHT_OFFSET = 5
local FOOTER_HEIGHT_OFFSET = -5
local FOOTER_DIVIDER_HEIGHT = 1
local FOOTER_DIVIDER_TEXT_GAP = 5
local FOOTER_LINE_GAP = 2
local FOOTER_COUNTER_SEPARATOR = "   "
local ROW_GAP = 2
local STATUS_ICON_SIZE = 18
local FULL_STATUS_ICON_OFFSET_Y = 2
local EXTRA_BULLET_SIZE = 10
local EXTRA_BULLET_GAP = 6
local SCROLL_DEADZONE = 0.18
local SCROLL_SPEED = 680
local FULL_SCROLL_SPEED_MULTIPLIER = 2.5
local FULL_SOLO_DUNGEON_GAP_ROWS = 1
local FULL_ROW_CONTENT_INSET_Y = 12
local SOLO_DUNGEONS_GROUP = "soloDungeons"
local CHECKMARK_TEXTURE = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds"
local CROSS_TEXTURE = "EsoUI/Art/Buttons/decline_up.dds"
local BULLET_TEXTURE = "EsoUI/Art/Miscellaneous/Gamepad/gp_bullet.dds"

local DETAIL_BASIC = "basic"
local DETAIL_ADVANCED = "advanced"
local DETAIL_FULL = "full"
local FULL_DETAIL_MIN_API_VERSION = 101051

local DETAIL_LEVELS = {
    { key = DETAIL_BASIC, name = NProgress.L("common.detail.basic") },
    { key = DETAIL_ADVANCED, name = NProgress.L("common.detail.dates") },
    { key = DETAIL_FULL, name = NProgress.L("common.detail.full") },
}
NProgress.Lexicon.RegisterTableField(DETAIL_LEVELS, "name", { "common.detail.basic", "common.detail.dates", "common.detail.full" })

local function IsFullDetailAvailable()
    return type(GetAPIVersion) == "function" and (tonumber(GetAPIVersion()) or 0) >= FULL_DETAIL_MIN_API_VERSION
end

local TRACKED_TYPES = {
    { key = "completion", label = NProgress.L("features.progress_solo_dungeons.completion_short"), longLabel = NProgress.L("features.progress_solo_dungeons.completion") },
    { key = "misfortune1", label = NProgress.L("features.progress_solo_dungeons.madness_short"), longLabel = NProgress.L("features.progress_solo_dungeons.madness") },
    { key = "misfortune2", label = NProgress.L("features.progress_solo_dungeons.savage_short"), longLabel = NProgress.L("features.progress_solo_dungeons.savage") },
    { key = "misfortune3", label = NProgress.L("features.progress_solo_dungeons.masochist_short"), longLabel = NProgress.L("features.progress_solo_dungeons.masochist") },
    { key = "extra", label = NProgress.L("features.progress_solo_dungeons.extra_short"), longLabel = NProgress.L("common.extra"), aggregate = true },
}
NProgress.Lexicon.RegisterTableField(TRACKED_TYPES, "label", {
    "features.progress_solo_dungeons.completion_short", "features.progress_solo_dungeons.madness_short",
    "features.progress_solo_dungeons.savage_short", "features.progress_solo_dungeons.masochist_short",
    "features.progress_solo_dungeons.extra_short",
})
NProgress.Lexicon.RegisterTableField(TRACKED_TYPES, "longLabel", {
    "features.progress_solo_dungeons.completion", "features.progress_solo_dungeons.madness",
    "features.progress_solo_dungeons.savage", "features.progress_solo_dungeons.masochist", "common.extra",
})

local function CopyAchievementList(values)
    local copied = {}
    if type(values) ~= "table" then
        return copied
    end

    for _, achievementId in ipairs(values) do
        if type(achievementId) == "number" and achievementId > 0 then
            copied[#copied + 1] = achievementId
        end
    end

    return copied
end

local function GetSoloDungeonAchievementData()
    local achievementData = NProgress.Data and NProgress.Data.DungeonAchievements
    local soloDungeons = achievementData and achievementData.soloDungeons
    if type(soloDungeons) ~= "table" then
        return {}
    end

    return soloDungeons
end

local defaults = {
    progress = {
        soloDungeons = {
            detailLevel = DETAIL_BASIC,
            showWatermark = false,
            watermarkOpacity = 10,
            horizontalPosition = 25,
            verticalPosition = 18,
            font = NProgress.Util.GetDefaultFont(),
            fontSize = DEFAULT_FONT_SIZE,
            backgroundOpacity = 90,
            fullScrollPosition = 0,
        },
    },
}

local savedVariables
local initialized = false
local eventsRegistered = false
local settingsPanelVisible = false
local huds = {}
local soloDungeonRows
local fontStringCache = {}
local refreshGeneration = 0
local BuildFooter
local GetAdvancedDateText
local GetAggregateText
local GetFullAchievementText
local RefreshScrollActivation
local ApplyHudPosition
local RenderFooter
local RenderWatermark
local StandardRows = {}
local RenderVisibleFullRows
local Refresh

local Clamp = NProgress.Util.Clamp
local Round = NProgress.Util.Round

local function ParseSoloDungeonDefinitions()
    if ProgressSoloDungeons.soloDungeonDefinitions then
        return ProgressSoloDungeons.soloDungeonDefinitions
    end

    local definitions = {}
    for zoneId, entry in pairs(GetSoloDungeonAchievementData()) do
        if type(entry) == "table" then
            local achievements = type(entry.achievements) == "table" and entry.achievements or {}
            local normalizedZoneId = tonumber(zoneId) or tonumber(entry.zoneId)
            definitions[#definitions + 1] = {
                group = SOLO_DUNGEONS_GROUP,
                soloDungeonId = normalizedZoneId,
                zoneId = normalizedZoneId,
                sourceName = entry.name,
                completion = achievements.completion,
                misfortune1 = achievements.misfortune1,
                misfortune2 = achievements.misfortune2,
                misfortune3 = achievements.misfortune3,
                extra = CopyAchievementList(achievements.extra),
            }
        end
    end

    ProgressSoloDungeons.soloDungeonDefinitions = definitions
    return definitions
end

local function GetSettings()
    local progress = NProgress.Settings.GetSection(savedVariables, defaults, "progress")
    local soloDungeonDefaults = defaults.progress.soloDungeons

    if type(progress.soloDungeons) ~= "table" then
        progress.soloDungeons = {}
    end

    local settings = progress.soloDungeons
    NProgress.Settings.Boolean(settings, soloDungeonDefaults, "showWatermark")
    NProgress.Settings.ClampedNumber(settings, soloDungeonDefaults, "watermarkOpacity", 0, 100, true)
    NProgress.Settings.ClampedNumber(settings, soloDungeonDefaults, "horizontalPosition", 0, 100)
    NProgress.Settings.ClampedNumber(settings, soloDungeonDefaults, "verticalPosition", 0, 100)
    if not NProgress.Util.IsFontChoice(settings.font) then
        settings.font = soloDungeonDefaults.font
    end
    NProgress.Settings.ClampedNumber(settings, soloDungeonDefaults, "fontSize", FONT_SIZE_MIN, FONT_SIZE_MAX, true)
    NProgress.Settings.ClampedNumber(settings, soloDungeonDefaults, "backgroundOpacity", BACKGROUND_OPACITY_MIN, BACKGROUND_OPACITY_MAX, true)

    local validDetailLevels = {}
    for _, detailLevel in ipairs(DETAIL_LEVELS) do
        validDetailLevels[detailLevel.key] = true
    end
    NProgress.Settings.Choice(settings, soloDungeonDefaults, "detailLevel", validDetailLevels)
    NProgress.Settings.ClampedNumber(settings, soloDungeonDefaults, "fullScrollPosition", 0, 1)

    return settings
end

local function GetSavedFullScrollRatio()
    return Clamp(tonumber(GetSettings().fullScrollPosition) or 0, 0, 1)
end

local function SaveFullScrollRatio(hud)
    if not hud or not hud.fullVirtualLayout then
        return
    end

    local maxScrollOffset = tonumber(hud.maxScrollOffset) or 0
    if maxScrollOffset <= 0 then
        GetSettings().fullScrollPosition = 0
        return
    end

    GetSettings().fullScrollPosition = Clamp((tonumber(hud.scrollOffset) or 0) / maxScrollOffset, 0, 1)
end

local function RestoreFullScrollOffset(hud, layout)
    if not hud or not layout then
        return
    end

    local maxScrollOffset = tonumber(layout.maxScrollOffset) or 0
    hud.scrollOffset = Clamp(GetSavedFullScrollRatio() * maxScrollOffset, 0, maxScrollOffset)
end

local function MoveControlAbove(targetControl, drawLevel)
    if not targetControl then
        return
    end

    if targetControl.SetDrawLayer and DL_OVERLAY then
        targetControl:SetDrawLayer(DL_OVERLAY)
    end

    if targetControl.SetDrawTier and DT_HIGH then
        targetControl:SetDrawTier(DT_HIGH)
    end

    if targetControl.SetDrawLevel then
        targetControl:SetDrawLevel(drawLevel or DRAW_LEVEL)
    end
end

local function ResolveFont(sizeOffset)
    local settings = GetSettings()
    local size = Clamp((tonumber(settings.fontSize) or DEFAULT_FONT_SIZE) + (sizeOffset or 0), FONT_SIZE_MIN, FONT_SIZE_MAX + 8)
    local key = tostring(settings.font) .. ":" .. tostring(size)
    if not fontStringCache[key] then
        fontStringCache[key] = NProgress.Util.CreateFontString(settings.font, size, "ZoFontGamepad18")
    end

    return fontStringCache[key]
end

local function GetFontSize(sizeOffset)
    return Clamp((tonumber(GetSettings().fontSize) or DEFAULT_FONT_SIZE) + (sizeOffset or 0), FONT_SIZE_MIN, FONT_SIZE_MAX + 8)
end

local function GetLineHeight(sizeOffset)
    return GetFontSize(sizeOffset) + 6
end

local function GetWatermarkFontSize()
    return Clamp((tonumber(GetSettings().fontSize) or DEFAULT_FONT_SIZE) + 8, FONT_SIZE_MIN, FONT_SIZE_MAX + 8)
end

local function ResolveWatermarkFont()
    local settings = GetSettings()
    local size = GetWatermarkFontSize()
    local key = tostring(settings.font) .. ":watermark:" .. tostring(size)
    if not fontStringCache[key] then
        fontStringCache[key] = NProgress.Util.CreateFontString(settings.font, size, "ZoFontGamepad18")
    end

    return fontStringCache[key]
end

local function GetScreenDimensions()
    local width = GetScreenWidth and GetScreenWidth() or nil
    local height = GetScreenHeight and GetScreenHeight() or nil
    if (not width or width <= 0) and GuiRoot and GuiRoot.GetWidth then
        width = GuiRoot:GetWidth()
    end
    if (not height or height <= 0) and GuiRoot and GuiRoot.GetHeight then
        height = GuiRoot:GetHeight()
    end

    return width or 1920, height or 1080
end

local function NormalizeName(name)
    return string.lower(tostring(name or ""))
end

local function GetAchievementData(achievementId)
    if not achievementId or not GetAchievementInfo then
        return nil
    end

    local name, description, points, icon, completed, date, time = GetAchievementInfo(achievementId)
    return {
        id = achievementId,
        name = name,
        description = description,
        points = points,
        icon = icon,
        completed = completed == true,
        date = date,
        time = time,
    }
end

local function IsAchievementIdComplete(achievementId)
    if not achievementId then
        return nil
    end

    if IsAchievementComplete then
        return IsAchievementComplete(achievementId) == true
    end

    local achievement = GetAchievementData(achievementId)
    return achievement and achievement.completed or nil
end

local function GetAchievementDate(achievementId)
    local achievement = GetAchievementData(achievementId)
    if not achievement or achievement.completed ~= true then
        return nil
    end

    local date = achievement.date
    if type(date) == "string" and date ~= "" then
        return date
    end

    if type(date) == "number" and date > 0 then
        return tostring(date)
    end

    return nil
end

local function GetAchievementName(achievementId)
    local achievement = GetAchievementData(achievementId)
    return achievement and achievement.name or ""
end

local function GetDateSortKey(date)
    if not date or date == "" or date == 0 then
        return ""
    end

    local value = tostring(date)
    local year, month, day = string.match(value, "^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$")
    if year and month and day then
        return string.format("%04d%02d%02d", tonumber(year), tonumber(month), tonumber(day))
    end

    month, day, year = string.match(value, "^(%d%d?)/(%d%d?)/(%d%d%d%d)$")
    if year and month and day then
        return string.format("%04d%02d%02d", tonumber(year), tonumber(month), tonumber(day))
    end

    year, month, day = string.match(value, "^(%d%d%d%d)(%d%d)(%d%d)$")
    if year and month and day then
        return string.format("%04d%02d%02d", tonumber(year), tonumber(month), tonumber(day))
    end

    return value
end

local function CompareExtraAchievements(left, right)
    local leftId = type(left) == "table" and left.id or left
    local rightId = type(right) == "table" and right.id or right
    local leftCompleted = IsAchievementIdComplete(leftId) == true
    local rightCompleted = IsAchievementIdComplete(rightId) == true

    if leftCompleted ~= rightCompleted then
        return leftCompleted
    end

    if leftCompleted then
        local leftDate = GetDateSortKey(GetAchievementDate(leftId))
        local rightDate = GetDateSortKey(GetAchievementDate(rightId))
        if leftDate ~= rightDate then
            return leftDate > rightDate
        end
    end

    local leftName = NormalizeName(GetAchievementName(leftId))
    local rightName = NormalizeName(GetAchievementName(rightId))
    if leftName ~= rightName then
        return leftName < rightName
    end

    return (tonumber(leftId) or 0) < (tonumber(rightId) or 0)
end

local function GetSoloDungeonName(definition)
    if GetZoneNameById then
        local zoneName = GetZoneNameById(definition.zoneId)
        if zoneName and zoneName ~= "" then
            if zo_strformat and SI_ZONE_NAME then
                return zo_strformat(SI_ZONE_NAME, zoneName)
            end
            return zoneName
        end
    end

    return definition.sourceName or GetAchievementName(definition.completion) or NProgress.L("features.progress_solo_dungeons.fallback_name", definition.soloDungeonId)
end

local function ShouldShow()
    return settingsPanelVisible
end

local function CreateLabel(parent, fontOffset, color, horizontalAlignment)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(ResolveFont(fontOffset))
    label:SetColor(color[1], color[2], color[3], color[4])
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetHorizontalAlignment(horizontalAlignment or TEXT_ALIGN_LEFT)
    if label.SetWrapMode and TEXT_WRAP_MODE_TRUNCATE then
        label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
    end
    MoveControlAbove(label, DRAW_LEVEL + 9)
    return label
end

local function CreateIcon(parent)
    local icon = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    icon:SetDimensions(STATUS_ICON_SIZE, STATUS_ICON_SIZE)
    icon:SetHidden(true)
    MoveControlAbove(icon, DRAW_LEVEL + 9)
    return icon
end

local function ApplyCompletionIcon(icon, completed)
    if not icon then
        return
    end

    if completed == nil then
        completed = false
    end

    icon:SetTexture(completed and CHECKMARK_TEXTURE or CROSS_TEXTURE)
    if completed then
        icon:SetColor(0.22, 0.95, 0.36, 1)
    else
        icon:SetColor(1, 0.22, 0.22, 1)
    end
    icon:SetHidden(false)
end

local function GetTrackedAchievementIds(definition)
    local achievementIds = {}
    local seenAchievementIds = {}
    for _, achievementId in ipairs(definition.extra or {}) do
        if not seenAchievementIds[achievementId] then
            seenAchievementIds[achievementId] = true
            achievementIds[#achievementIds + 1] = achievementId
        end
    end

    return achievementIds
end

local function GetExtraAchievementIds(definition)
    local achievementIds = {}
    local seenAchievementIds = {}
    for _, trackedType in ipairs(TRACKED_TYPES) do
        if not trackedType.aggregate and definition[trackedType.key] then
            seenAchievementIds[definition[trackedType.key]] = true
        end
    end

    for _, achievementId in ipairs(definition.extra or {}) do
        if not seenAchievementIds[achievementId] then
            seenAchievementIds[achievementId] = true
            achievementIds[#achievementIds + 1] = achievementId
        end
    end

    return achievementIds
end

local function BuildSoloDungeonRow(definition, detailLevel)
    local extraAchievementIds = GetExtraAchievementIds(definition)
    local row = {
        definition = definition,
        group = definition.group,
        name = GetSoloDungeonName(definition),
        statuses = {},
        extraAchievementIds = extraAchievementIds,
        extraComplete = nil,
        extraTotal = #extraAchievementIds,
        trackedAchievements = GetTrackedAchievementIds(definition),
        detailLevelLoaded = nil,
    }

    for _, trackedType in ipairs(TRACKED_TYPES) do
        if not trackedType.aggregate then
            local achievementId = definition[trackedType.key]
            row.statuses[trackedType.key] = {
                id = achievementId,
                unavailable = achievementId == nil,
            }
        end
    end

    row.statuses.extra = {
        aggregate = true,
        completed = false,
        complete = 0,
        total = row.extraTotal,
    }

    if detailLevel then
        row.extraComplete = 0
        for _, trackedType in ipairs(TRACKED_TYPES) do
            if not trackedType.aggregate then
                local status = row.statuses[trackedType.key]
                if status then
                    status.completed = IsAchievementIdComplete(status.id)
                end
            end
        end
        for _, achievementId in ipairs(row.extraAchievementIds or {}) do
            if IsAchievementIdComplete(achievementId) then
                row.extraComplete = row.extraComplete + 1
            end
        end
        row.statuses.extra.completed = row.extraTotal > 0 and row.extraComplete >= row.extraTotal
        row.statuses.extra.complete = row.extraComplete
        row.detailLevelLoaded = DETAIL_BASIC

        if detailLevel ~= DETAIL_BASIC then
            for _, trackedType in ipairs(TRACKED_TYPES) do
                if not trackedType.aggregate then
                    local status = row.statuses[trackedType.key]
                    if status then
                        status.date = GetAchievementDate(status.id)
                    end
                end
            end
            row.detailLevelLoaded = DETAIL_ADVANCED
        end

        if detailLevel == DETAIL_FULL then
            table.sort(row.trackedAchievements, CompareExtraAchievements)
            row.trackedAchievementsSorted = true
        end
    end

    return row
end

local function SortSoloDungeonRows(rows)
    table.sort(rows, function(left, right)
        local leftName = NormalizeName(left.name)
        local rightName = NormalizeName(right.name)
        if leftName ~= rightName then
            return leftName < rightName
        end

        return (tonumber(left.definition and left.definition.soloDungeonId) or 0) < (tonumber(right.definition and right.definition.soloDungeonId) or 0)
    end)
end

local function BuildSoloDungeonRows(detailLevel)
    local rows = {}
    local definitions = ParseSoloDungeonDefinitions()
    for _, definition in ipairs(definitions) do
        rows[#rows + 1] = BuildSoloDungeonRow(definition, detailLevel)
    end

    SortSoloDungeonRows(rows)

    return rows
end

local function BuildSoloDungeonRowsAsync(generation, callback, detailLevel)
    if not zo_callLater then
        soloDungeonRows = BuildSoloDungeonRows(detailLevel)
        callback(generation, soloDungeonRows)
        return
    end

    local rows = {}
    local index = 1
    local definitions = ParseSoloDungeonDefinitions()

    local function Continue()
        if generation ~= refreshGeneration then
            return
        end

        local stopIndex = math.min(index + ASYNC_BUILD_BATCH_SIZE - 1, #definitions)
        while index <= stopIndex do
            rows[#rows + 1] = BuildSoloDungeonRow(definitions[index], detailLevel)
            index = index + 1
        end

        if index <= #definitions then
            zo_callLater(Continue, 1)
            return
        end

        SortSoloDungeonRows(rows)
        soloDungeonRows = rows
        callback(generation, rows)
    end

    Continue()
end

local function EnsureSoloDungeonRows(detailLevel)
    if not soloDungeonRows then
        soloDungeonRows = BuildSoloDungeonRows(detailLevel)
    end

    return soloDungeonRows
end

local function GetRows()
    return EnsureSoloDungeonRows(GetSettings().detailLevel)
end

local function GetHeaderTimestamp()
    if GetTimeStamp and os and os.date then
        local time = os.date("*t", GetTimeStamp())
        if time then
            return string.format("%04d-%02d-%02d %02d:%02d", time.year or 0, time.month or 0, time.day or 0, time.hour or 0, time.min or 0)
        end
    end

    if os and os.date then
        local time = os.date("*t")
        if time then
            return string.format("%04d-%02d-%02d %02d:%02d", time.year or 0, time.month or 0, time.day or 0, time.hour or 0, time.min or 0)
        end
    end

    if GetDate and GetTimeString then
        local year, month, day = GetDate()
        local hour, minute = string.match(GetTimeString() or "", "^(%d%d?):(%d%d)")
        return string.format("%04d-%02d-%02d %02d:%02d", tonumber(year) or 0, tonumber(month) or 0, tonumber(day) or 0, tonumber(hour) or 0, tonumber(minute) or 0)
    end

    return "0000-00-00 00:00"
end

local function GetHeaderMetaText()
    local playerId = GetDisplayName and GetDisplayName() or ""
    if playerId == "" and GetUnitDisplayName then
        playerId = GetUnitDisplayName("player") or ""
    end

    local platformServer = string.format(
        "%s %s",
        NProgress.Util.GetConsolePlatform(),
        NProgress.Util.GetMegaserverName()
    )

    if playerId == "" then
        return string.format("%s · %s", platformServer, GetHeaderTimestamp())
    end

    if string.sub(playerId, 1, 1) ~= "@" then
        playerId = "@" .. playerId
    end

    return string.format(
        "%s · %s · %s",
        playerId,
        platformServer,
        GetHeaderTimestamp()
    )
end

local function GetWatermarkText()
    return GetHeaderMetaText()
end

local function GetFooterMetaText()
    return NProgress.L("common.version", tostring(NProgress.version or 0))
end

local function BuildRenderableRows(rows, detailLevel)
    local renderRows = {}
    for rowIndex, row in ipairs(rows) do
        local blockRows = detailLevel == DETAIL_FULL and (1 + #row.trackedAchievements) or 1
        renderRows[#renderRows + 1] = { kind = "soloDungeon", row = row, blockRowIndex = 1, blockRows = blockRows }
        if detailLevel == DETAIL_FULL then
            for achievementIndex, achievementId in ipairs(row.trackedAchievements) do
                renderRows[#renderRows + 1] = {
                    kind = "achievement",
                    row = row,
                    achievementId = achievementId,
                    blockRowIndex = achievementIndex + 1,
                    blockRows = blockRows,
                }
            end
            if rowIndex < #rows then
                for _ = 1, FULL_SOLO_DUNGEON_GAP_ROWS do
                    renderRows[#renderRows + 1] = { kind = "spacer" }
                end
            end
        end
    end

    return renderRows
end

local function GetVisibleTrackedTypes(rows, detailLevel)
    local visibleTypes = {}
    for _, trackedType in ipairs(TRACKED_TYPES) do
        if not (detailLevel == DETAIL_FULL and trackedType.key == "extra") then
            for _, row in ipairs(rows) do
                local status = row.statuses[trackedType.key]
                if status and (status.id or (status.aggregate and status.total and status.total > 0)) then
                    visibleTypes[#visibleTypes + 1] = trackedType
                    break
                end
            end
        end
    end

    return visibleTypes
end

local function GetLayoutMetrics(renderRows, detailLevel, rows, visibleTrackedTypes)
    local screenWidth, screenHeight = GetScreenDimensions()
    return ActivityLayout.GetMetrics(screenWidth, screenHeight, detailLevel, renderRows, visibleTrackedTypes, {
        resolveFont = ResolveFont,
        lineHeight = GetLineHeight,
        title = NProgress.L("features.progress_solo_dungeons.solo_dungeons_05bb528"),
        emptyText = NProgress.L("features.progress_solo_dungeons.no_solo_dungeon_data"),
        loadingText = NProgress.L("features.progress_solo_dungeons.loading_solo_dungeon_data"),
        footer = BuildFooter(rows),
        footerMeta = GetHeaderMetaText() .. " · " .. GetFooterMetaText(),
        getDateText = GetAdvancedDateText,
        getAggregateText = GetAggregateText,
        getAchievementText = GetFullAchievementText,
        fullHeightScale = 1,
    })
end

local function HideRowControls(rowControl)
    rowControl.container:SetHidden(true)
    rowControl.name:SetHidden(true)
    for _, icon in pairs(rowControl.icons) do icon:SetHidden(true) end
    for _, label in pairs(rowControl.dates) do label:SetHidden(true) end
end

local function ClearLabelText(label)
    if label and label.SetText then
        label:SetText("")
    end
end

local function ClearTexture(textureControl)
    if textureControl and textureControl.SetTexture then
        textureControl:SetTexture(nil)
    end
end

local function ResetFullRowControl(rowControl, clearText)
    if not rowControl then
        return
    end

    rowControl.viewportY = nil
    rowControl.logicalIndex = nil
    rowControl.renderGeneration = nil

    if rowControl.content then
        rowControl.content:SetHidden(true)
    end
    if rowControl.name then
        if clearText then
            ClearLabelText(rowControl.name)
        end
        rowControl.name:SetHidden(true)
    end
    if rowControl.text then
        if clearText then
            ClearLabelText(rowControl.text)
        end
        rowControl.text:SetHidden(true)
    end
    for _, label in ipairs(rowControl.statusLabels or {}) do
        if clearText then
            ClearLabelText(label)
        end
        label:SetHidden(true)
    end
    for _, icon in ipairs(rowControl.icons or {}) do
        icon:SetHidden(true)
    end
end

local function HideFullRowControl(rowControl)
    if not rowControl or not rowControl.logicalIndex then
        return
    end

    if rowControl.container then
        rowControl.container:SetHidden(true)
    end
    ResetFullRowControl(rowControl, true)
end

local function HideFullRows(hud, clearVirtualState)
    if not hud then
        return
    end

    if clearVirtualState ~= false then
        hud.fullVirtualRenderRows = nil
        hud.fullVirtualLayout = nil
        hud.fullVirtualVisibleTrackedTypes = nil
        hud.fullVirtualGeneration = nil
    end

    for _, rowControl in ipairs(hud.fullSummaryRows or {}) do
        HideFullRowControl(rowControl)
    end
    for _, rowControl in ipairs(hud.fullAchievementRows or {}) do
        HideFullRowControl(rowControl)
    end
end

local function HideStandardRows(hud)
    if not hud then return end
    hud.standardData = nil
    for _, rowControl in ipairs(hud.rows or {}) do HideRowControls(rowControl) end
    for _, label in ipairs(hud.standardHeaders or {}) do label:SetHidden(true) end
end

local function UpdateRowClipVisibility(hud)
    StandardRows.Render(hud)
end

local function EnsureFullSummaryRowControl(hud, index)
    hud.fullSummaryRows = hud.fullSummaryRows or {}
    if hud.fullSummaryRows[index] then
        return hud.fullSummaryRows[index]
    end

    local rowControl = {
        parent = hud.viewport,
        statusLabels = {},
        icons = {},
    }

    rowControl.container = WINDOW_MANAGER:CreateControl(nil, hud.viewport, CT_CONTROL)
    rowControl.container:SetHidden(true)
    MoveControlAbove(rowControl.container, DRAW_LEVEL + 1)

    rowControl.content = WINDOW_MANAGER:CreateControl(nil, rowControl.container, CT_CONTROL)
    rowControl.content:SetHidden(true)
    MoveControlAbove(rowControl.content, DRAW_LEVEL + 2)

    rowControl.name = CreateLabel(rowControl.content, -3, { 1, 1, 1, 0.92 })

    for statusIndex = 1, #TRACKED_TYPES do
        rowControl.statusLabels[statusIndex] = CreateLabel(rowControl.content, -7, { 1, 1, 1, 1 }, TEXT_ALIGN_LEFT)
        rowControl.icons[statusIndex] = CreateIcon(rowControl.content)
    end

    hud.fullSummaryRows[index] = rowControl
    return rowControl
end

local function EnsureFullAchievementRowControl(hud, index)
    hud.fullAchievementRows = hud.fullAchievementRows or {}
    if hud.fullAchievementRows[index] then
        return hud.fullAchievementRows[index]
    end

    local rowControl = {
        parent = hud.viewport,
        icons = {},
    }

    rowControl.container = WINDOW_MANAGER:CreateControl(nil, hud.viewport, CT_CONTROL)
    rowControl.container:SetHidden(true)
    MoveControlAbove(rowControl.container, DRAW_LEVEL + 1)

    rowControl.content = WINDOW_MANAGER:CreateControl(nil, rowControl.container, CT_CONTROL)
    rowControl.content:SetHidden(true)
    MoveControlAbove(rowControl.content, DRAW_LEVEL + 2)

    rowControl.text = CreateLabel(rowControl.content, -6, { 1, 1, 1, 0.82 })
    rowControl.icons[1] = CreateIcon(rowControl.content)
    rowControl.icons[2] = CreateIcon(rowControl.content)

    hud.fullAchievementRows[index] = rowControl
    return rowControl
end

local function EnsureRowControl(hud, index)
    if hud.rows[index] then return hud.rows[index] end
    local rowControl = {
        container = WINDOW_MANAGER:CreateControl(nil, hud.content, CT_CONTROL),
        icons = {},
        dates = {},
    }
    MoveControlAbove(rowControl.container, DRAW_LEVEL + 2)
    rowControl.name = CreateLabel(rowControl.container, -3, { 1, 1, 1, 0.92 })
    hud.rows[index] = rowControl
    return rowControl
end

local function HideHud(hud)
    if hud and hud.control then
        SaveFullScrollRatio(hud)
        HideStandardRows(hud)
        hud.control:SetHidden(true)
        hud.hasRenderedContent = false
        if DIRECTIONAL_INPUT and DIRECTIONAL_INPUT.IsListening and DIRECTIONAL_INPUT:IsListening(hud) then
            DIRECTIONAL_INPUT:Deactivate(hud)
        end
        hud.scrollOffset = 0
        hud.maxScrollOffset = 0
        if hud.content then
            hud.content:ClearAnchors()
            hud.content:SetAnchor(TOPLEFT, hud.viewport or hud.control, TOPLEFT, 0, 0)
        end
        if hud.footerDivider then
            hud.footerDivider:SetHidden(true)
        end
        if hud.footerCounterClip then
            hud.footerCounterClip:SetHidden(true)
        end
        for _, counter in ipairs(hud.footerCounters or {}) do
            counter:SetHidden(true)
        end
        if hud.headerMask then
            hud.headerMask:SetHidden(true)
        end
        if hud.footerMask then
            hud.footerMask:SetHidden(true)
        end
        if hud.watermarkClip then
            hud.watermarkClip:SetHidden(true)
        end
        if hud.loading then
            hud.loading:SetHidden(true)
        end
        if hud.watermark then
            hud.watermark:SetHidden(true)
        end
        HideFullRows(hud)
    end
end

local function ApplyScrollOffset(hud)
    if not hud or not hud.content or not hud.viewport then
        return
    end

    hud.scrollOffset = Clamp(tonumber(hud.scrollOffset) or 0, 0, tonumber(hud.maxScrollOffset) or 0)
    hud.content:ClearAnchors()
    hud.content:SetAnchor(TOPLEFT, hud.viewport, TOPLEFT, 0, -hud.scrollOffset)
    UpdateRowClipVisibility(hud)
    if RenderVisibleFullRows then
        RenderVisibleFullRows(hud)
    end
end

local function SetHudLoading(hud, isLoading, layout)
    if not hud then
        return
    end

    hud.isLoading = isLoading == true

    if hud.viewport then
        hud.viewport:SetHidden(hud.isLoading)
    end
    if hud.footer then
        hud.footer:SetHidden(hud.isLoading)
    end
    if hud.footerDivider then
        hud.footerDivider:SetHidden(hud.isLoading)
    end
    if hud.footerCounterClip then
        hud.footerCounterClip:SetHidden(hud.isLoading)
    end
    for _, counter in ipairs(hud.footerCounters or {}) do
        counter:SetHidden(hud.isLoading)
    end
    if hud.isLoading then
        HideStandardRows(hud)
        HideFullRows(hud)
    end

    if hud.loading then
        hud.loading:SetFont(ResolveFont(-3))
        hud.loading:SetText(NProgress.L("features.progress_solo_dungeons.loading_solo_dungeon_data"))
        hud.loading:ClearAnchors()
        if layout then
            hud.loading:SetDimensions(layout.contentWidth, layout.tableViewportHeight)
            hud.loading:SetAnchor(TOPLEFT, hud.control, TOPLEFT, HUD_PADDING, HUD_PADDING + layout.tableViewportTop)
        else
            hud.loading:SetAnchor(CENTER, hud.control, CENTER, 0, 0)
        end
        hud.loading:SetHidden(not hud.isLoading)
    end

    if hud.empty then
        hud.empty:SetHidden(true)
    end
end

local function FinishHudRender(hud, rows, layout)
    SetHudLoading(hud, false, layout)
    hud.hasRenderedContent = true
    hud.tableViewportHeight = layout.tableViewportHeight
    UpdateRowClipVisibility(hud)

    hud.empty:SetHidden(#rows > 0)
    hud.empty:ClearAnchors()
    hud.empty:SetDimensions(layout.contentWidth, layout.emptyHeight)
    hud.empty:SetAnchor(TOPLEFT, hud.viewport, TOPLEFT, 0, 0)

    RenderFooter(hud, layout)

    hud.control:SetHidden(false)
    RefreshScrollActivation(hud)
    ApplyHudPosition(hud)
end

RefreshScrollActivation = function(hud)
    if not hud or not hud.control or not DIRECTIONAL_INPUT then
        return
    end

    local isListening = DIRECTIONAL_INPUT.IsListening and DIRECTIONAL_INPUT:IsListening(hud)
    local shouldListen = hud.control:IsHidden() == false and (tonumber(hud.maxScrollOffset) or 0) > 0
    if shouldListen and not isListening then
        DIRECTIONAL_INPUT:Activate(hud, hud.control)
    elseif not shouldListen and isListening then
        DIRECTIONAL_INPUT:Deactivate(hud)
    end
end

local function UpdateHudScroll(hud, elapsedSeconds)
    if not hud or not hud.control or hud.control:IsHidden() or not hud.maxScrollOffset or hud.maxScrollOffset <= 0 then
        return
    end

    if not DIRECTIONAL_INPUT or not ZO_DI_RIGHT_STICK then
        return
    end

    local stickY = DIRECTIONAL_INPUT:GetY(ZO_DI_RIGHT_STICK) or 0
    if math.abs(stickY) <= SCROLL_DEADZONE then
        return
    end

    local scrollSpeed = SCROLL_SPEED
    if hud.fullVirtualLayout then
        scrollSpeed = scrollSpeed * FULL_SCROLL_SPEED_MULTIPLIER
    end

    local offset = Clamp((tonumber(hud.scrollOffset) or 0) - (stickY * scrollSpeed * elapsedSeconds), 0, hud.maxScrollOffset)
    if offset ~= hud.scrollOffset then
        hud.scrollOffset = offset
        ApplyScrollOffset(hud)
        SaveFullScrollRatio(hud)
    end
    if DIRECTIONAL_INPUT.Consume then
        DIRECTIONAL_INPUT:Consume(ZO_DI_RIGHT_STICK)
    end
end

local function ApplyHudBackground(hud)
    if not hud then
        return
    end

    local opacity = GetSettings().backgroundOpacity / 100
    if hud.background then
        hud.background:SetCenterColor(0, 0, 0, opacity)
        hud.background:SetEdgeColor(0, 0, 0, 0)
    end
    if hud.headerMask then
        hud.headerMask:SetCenterColor(0, 0, 0, opacity)
        hud.headerMask:SetEdgeColor(0, 0, 0, 0)
    end
    if hud.footerMask then
        hud.footerMask:SetCenterColor(0, 0, 0, opacity)
        hud.footerMask:SetEdgeColor(0, 0, 0, 0)
    end
end

ApplyHudPosition = function(hud)
    if not hud or not hud.control or not GuiRoot then
        return
    end

    local settings = GetSettings()
    local screenWidth, screenHeight = GetScreenDimensions()
    local x = math.max(screenWidth - hud.control:GetWidth(), 0) * ((tonumber(settings.horizontalPosition) or 0) / 100)
    local y = math.max(screenHeight - hud.control:GetHeight(), 0) * ((tonumber(settings.verticalPosition) or 0) / 100)
    hud.control:ClearAnchors()
    hud.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

local function EnsureHud(groupKey)
    local hud = huds[groupKey]
    if hud or not WINDOW_MANAGER or not GuiRoot then
        return hud
    end

    hud = { group = groupKey, rows = {}, footerCounters = {}, scrollOffset = 0, maxScrollOffset = 0 }
    hud.control = WINDOW_MANAGER:CreateTopLevelWindow("NProgressProgressSoloDungeons_" .. groupKey)
    hud.control:SetHidden(true)
    MoveControlAbove(hud.control, DRAW_LEVEL)
    hud.UpdateDirectionalInput = function(_, elapsedSeconds)
        UpdateHudScroll(hud, elapsedSeconds or 0)
    end

    hud.background = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    hud.background:SetAnchorFill(hud.control)
    MoveControlAbove(hud.background, DRAW_LEVEL)

    hud.headerMask = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    hud.headerMask:SetCenterColor(0, 0, 0, DEFAULT_BACKGROUND_OPACITY / 100)
    hud.headerMask:SetEdgeColor(0, 0, 0, 0)
    MoveControlAbove(hud.headerMask, DRAW_LEVEL + 6)

    hud.footerMask = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    hud.footerMask:SetCenterColor(0, 0, 0, DEFAULT_BACKGROUND_OPACITY / 100)
    hud.footerMask:SetEdgeColor(0, 0, 0, 0)
    MoveControlAbove(hud.footerMask, DRAW_LEVEL + 6)

    hud.watermarkClip = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_CONTROL)
    if hud.watermarkClip.SetClipsChildren then
        hud.watermarkClip:SetClipsChildren(true)
    end
    MoveControlAbove(hud.watermarkClip, DRAW_LEVEL + 7)

    hud.viewport = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_CONTROL)
    if hud.viewport.SetAutoRectClipChildren then
        hud.viewport:SetAutoRectClipChildren(true)
    end
    MoveControlAbove(hud.viewport, DRAW_LEVEL + 1)

    hud.content = WINDOW_MANAGER:CreateControl(nil, hud.viewport, CT_CONTROL)
    MoveControlAbove(hud.content, DRAW_LEVEL + 1)

    hud.header = CreateLabel(hud.control, HEADER_HEIGHT_OFFSET, { 0.72, 0.86, 1, 1 })
    MoveControlAbove(hud.header, DRAW_LEVEL + 8)
    hud.footer = CreateLabel(hud.control, FOOTER_HEIGHT_OFFSET, { 1, 1, 1, 0.88 }, TEXT_ALIGN_RIGHT)
    MoveControlAbove(hud.footer, DRAW_LEVEL + 8)
    hud.footerCounterClip = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_CONTROL)
    if hud.footerCounterClip.SetClipsChildren then
        hud.footerCounterClip:SetClipsChildren(true)
    end
    MoveControlAbove(hud.footerCounterClip, DRAW_LEVEL + 8)
    hud.footerDivider = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_TEXTURE)
    hud.footerDivider:SetColor(0.72, 0.86, 1, 0.38)
    MoveControlAbove(hud.footerDivider, DRAW_LEVEL + 8)
    hud.empty = CreateLabel(hud.control, -3, { 1, 1, 1, 0.8 }, TEXT_ALIGN_CENTER)
    hud.empty:SetText(NProgress.L("features.progress_solo_dungeons.no_solo_dungeon_data"))
    hud.empty:SetHidden(true)
    MoveControlAbove(hud.empty, DRAW_LEVEL + 8)

    hud.loading = CreateLabel(hud.control, -3, { 1, 1, 1, 0.86 }, TEXT_ALIGN_CENTER)
    hud.loading:SetText(NProgress.L("features.progress_solo_dungeons.loading_solo_dungeon_data"))
    hud.loading:SetHidden(true)
    MoveControlAbove(hud.loading, DRAW_LEVEL + 8)

    huds[groupKey] = hud
    return hud
end

local function ShowLoadingHud()
    if not ShouldShow() then
        HideHud(huds[SOLO_DUNGEONS_GROUP])
        return
    end

    local hud = EnsureHud(SOLO_DUNGEONS_GROUP)
    if not hud then
        return
    end

    local settings = GetSettings()
    local layout = GetLayoutMetrics({}, settings.detailLevel, {}, {})
    local width = layout.hudWidth
    local height = math.max(layout.hudHeight, GetLineHeight(HEADER_HEIGHT_OFFSET) + GetLineHeight(-3) + (HUD_PADDING * 4), 120)

    hud.control:SetDimensions(width, height)
    ApplyHudBackground(hud)
    RenderWatermark(hud, {
        hudWidth = width,
        hudHeight = height,
        contentWidth = layout.contentWidth,
        tableViewportTop = layout.tableViewportTop,
        footerHeight = layout.footerHeight,
    })

    hud.header:SetFont(ResolveFont(HEADER_HEIGHT_OFFSET))
    hud.header:SetText(layout.title)
    hud.header:ClearAnchors()
    hud.header:SetDimensions(layout.contentWidth, layout.headerHeight)
    hud.header:SetAnchor(TOPLEFT, hud.control, TOPLEFT, HUD_PADDING, HUD_PADDING)
    hud.header:SetHidden(false)

    if hud.headerMask then
        hud.headerMask:SetHidden(true)
    end
    if hud.footerMask then
        hud.footerMask:SetHidden(true)
    end

    SetHudLoading(hud, true, layout)
    hud.control:SetHidden(false)
    ApplyHudPosition(hud)
end

local function EnsureFooterCounterLabel(hud, index)
    hud.footerCounters = hud.footerCounters or {}
    if hud.footerCounters[index] then
        return hud.footerCounters[index]
    end

    local label = CreateLabel(hud.footerCounterClip or hud.control, FOOTER_HEIGHT_OFFSET, { 1, 1, 1, 0.88 }, TEXT_ALIGN_LEFT)
    MoveControlAbove(label, DRAW_LEVEL + 8)
    hud.footerCounters[index] = label
    return label
end

local function EnsureWatermarkLabel(hud)
    if hud.watermark then
        return hud.watermark
    end

    local label = WINDOW_MANAGER:CreateControl(nil, hud.watermarkClip or hud.control, CT_LABEL)
    label:SetFont(ResolveWatermarkFont())
    label:SetColor(1, 1, 1, 1)
    label:SetVerticalAlignment(TEXT_ALIGN_TOP)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    MoveControlAbove(label, DRAW_LEVEL + 7)

    hud.watermark = label
    return label
end

local function GetWatermarkTextWidth(text)
    local width = 1
    for line in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
        width = math.max(width, math.ceil(string.len(line) * GetWatermarkFontSize() * 0.62))
    end

    return width
end

local function BuildWatermarkTextBlock(text, targetWidth, targetHeight)
    local segment = tostring(text or "")
    if segment == "" then
        return ""
    end

    local segmentWidth = math.max(GetWatermarkTextWidth(segment), 1)
    local lineHeight = GetWatermarkFontSize() + 6
    local approximateRows = math.max(math.ceil((targetHeight or 0) / math.max(lineHeight, 1)) + 2, 1)
    local repeatsPerRow = math.max(math.ceil((targetWidth or 0) / segmentWidth) + 2, 1)
    local maxRepeats = approximateRows * repeatsPerRow
    local parts = {}

    for index = 1, maxRepeats do
        parts[index] = segment
    end

    return table.concat(parts, " ")
end

local function HideWatermark(hud)
    if hud.watermarkClip then
        hud.watermarkClip:SetHidden(true)
    end

    if hud.watermark then
        hud.watermark:SetHidden(true)
    end
end

RenderWatermark = function(hud, layout)
    if not hud or not layout then
        return
    end

    local settings = GetSettings()
    if settings.showWatermark ~= true then
        HideWatermark(hud)
        return
    end

    local contentHeight = layout.hudHeight
    if hud.watermarkClip then
        hud.watermarkClip:ClearAnchors()
        hud.watermarkClip:SetDimensions(layout.hudWidth, contentHeight)
        hud.watermarkClip:SetAnchor(TOPLEFT, hud.control, TOPLEFT, 0, 0)
        hud.watermarkClip:SetHidden(false)
    end

    local watermarkText = GetWatermarkText()
    local label = EnsureWatermarkLabel(hud)
    label:SetFont(ResolveWatermarkFont())
    label:SetAlpha(settings.watermarkOpacity / 100)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetText(BuildWatermarkTextBlock(watermarkText, layout.hudWidth, contentHeight))
    label:ClearAnchors()
    label:SetDimensions(layout.hudWidth, contentHeight)
    label:SetAnchor(TOPLEFT, hud.watermarkClip or hud.control, TOPLEFT, 0, 0)
    label:SetHidden(false)
end

local function FormatDate(date)
    if not date or date == "" or date == 0 then
        return ""
    end

    local value = tostring(date)
    local year, month, day = string.match(value, "^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$")
    if year and month and day then
        return string.format("%04d-%02d-%02d", tonumber(year), tonumber(month), tonumber(day))
    end

    month, day, year = string.match(value, "^(%d%d?)/(%d%d?)/(%d%d%d%d)$")
    if year and month and day then
        return string.format("%04d-%02d-%02d", tonumber(year), tonumber(month), tonumber(day))
    end

    year, month, day = string.match(value, "^(%d%d%d%d)(%d%d)(%d%d)$")
    if year and month and day then
        return string.format("%04d-%02d-%02d", tonumber(year), tonumber(month), tonumber(day))
    end

    return value
end

GetAdvancedDateText = function(status)
    if status and status.completed == true then
        local date = FormatDate(status.date)
        if date ~= "" then
            return date, true
        end
    end

    return "----/--/--", false
end

GetAggregateText = function(status)
    if not status or not status.aggregate then
        return ""
    end

    if (tonumber(status.total) or 0) <= 0 then
        return "-"
    end

    return string.format("%d/%d", tonumber(status.complete) or 0, tonumber(status.total) or 0)
end

local function BuildFooterCounters(rows)
    local completedByKey = {}
    local totalByKey = {}
    local extraComplete = 0
    local extraTotal = 0

    for _, trackedType in ipairs(TRACKED_TYPES) do
        if not trackedType.aggregate then
            completedByKey[trackedType.key] = 0
            totalByKey[trackedType.key] = 0
        end
    end

    for _, row in ipairs(rows) do
        for _, trackedType in ipairs(TRACKED_TYPES) do
            if not trackedType.aggregate then
                local status = row.statuses[trackedType.key]
                if status and status.id then
                    totalByKey[trackedType.key] = totalByKey[trackedType.key] + 1
                    if status.completed then
                        completedByKey[trackedType.key] = completedByKey[trackedType.key] + 1
                    end
                end
            end
        end
        extraComplete = extraComplete + (tonumber(row.extraComplete) or 0)
        extraTotal = extraTotal + (tonumber(row.extraTotal) or 0)
    end

    local function FormatCounter(label, completed, total)
        local totalValue = tonumber(total) or 0
        local complete = completed >= totalValue
        return {
            text = string.format("%s %d/%d", label, completed, totalValue),
            color = complete and { 0.2, 0.95, 0.35, 1 } or { 1, 0.22, 0.22, 1 },
            richText = string.format("%s%s %d/%d|r", complete and "|c33f05a" or "|cff3838", label, completed, totalValue),
        }
    end

    local function FormatUnavailableCounter(label)
        return {
            text = string.format("%s -", label),
            color = { 0.72, 0.72, 0.68, 0.9 },
            richText = string.format("|cb8b8ad%s -|r", label),
        }
    end

    local counters = {}
    for _, trackedType in ipairs(TRACKED_TYPES) do
        if not trackedType.aggregate then
            local total = totalByKey[trackedType.key]
            if total > 0 then
                counters[#counters + 1] = FormatCounter(trackedType.label, completedByKey[trackedType.key], total)
            end
        end
    end
    local extraLabel = TRACKED_TYPES[#TRACKED_TYPES].label
    counters[#counters + 1] = extraTotal > 0 and FormatCounter(extraLabel, extraComplete, extraTotal) or FormatUnavailableCounter(extraLabel)

    return counters
end

BuildFooter = function(rows)
    local counters = BuildFooterCounters(rows)
    local parts = {}
    for index, counter in ipairs(counters) do
        parts[index] = counter.richText or counter.text or ""
    end
    return table.concat(parts, FOOTER_COUNTER_SEPARATOR)
end

RenderFooter = function(hud, layout)
    local counterClipWidth = layout.contentWidth

    hud.footerCounterClip:ClearAnchors()
    hud.footerCounterClip:SetDimensions(counterClipWidth, layout.footerCounterHeight)
    hud.footerCounterClip:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, HUD_PADDING, -(HUD_PADDING + layout.footerMetaHeight + FOOTER_LINE_GAP))
    hud.footerCounterClip:SetHidden(false)

    local label = EnsureFooterCounterLabel(hud, 1)
    label:SetFont(ResolveFont(FOOTER_HEIGHT_OFFSET))
    label:SetColor(1, 1, 1, 0.88)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetText(layout.footerText)
    label:ClearAnchors()
    label:SetDimensions(counterClipWidth, layout.footerCounterHeight)
    label:SetAnchor(TOPLEFT, hud.footerCounterClip, TOPLEFT, 0, 0)
    label:SetHidden(false)

    hud.footer:SetFont(ResolveFont(FOOTER_HEIGHT_OFFSET))
    hud.footer:SetColor(0.72, 0.72, 0.68, 0.9)
    hud.footer:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    hud.footer:SetText(layout.footerMeta)
    hud.footer:ClearAnchors()
    hud.footer:SetDimensions(layout.contentWidth, layout.footerMetaHeight)
    hud.footer:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, HUD_PADDING, -HUD_PADDING)
    hud.footer:SetHidden(false)

    for index = 2, #(hud.footerCounters or {}) do
        hud.footerCounters[index]:SetHidden(true)
    end

    hud.footerDivider:ClearAnchors()
    hud.footerDivider:SetDimensions(layout.contentWidth, FOOTER_DIVIDER_HEIGHT)
    hud.footerDivider:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, HUD_PADDING, -(HUD_PADDING + layout.footerCounterHeight + layout.footerMetaHeight + FOOTER_LINE_GAP + FOOTER_DIVIDER_TEXT_GAP))
    hud.footerDivider:SetHidden(false)
end

local function ApplyFullRowFrame(rowControl, row, index, y, layout)
    rowControl.logicalIndex = index
    rowControl.viewportY = y
    rowControl.container:ClearAnchors()
    rowControl.container:SetDimensions(layout.columnWidth, row.height)
    rowControl.container:SetAnchor(TOPLEFT, rowControl.parent, TOPLEFT, 0, y)
    rowControl.container:SetHidden(false)
    rowControl.content:ClearAnchors()
    rowControl.content:SetDimensions(layout.columnWidth, row.height - FULL_ROW_CONTENT_INSET_Y)
    rowControl.content:SetAnchor(TOPLEFT, rowControl.container, TOPLEFT, 0, FULL_ROW_CONTENT_INSET_Y)
    rowControl.content:SetHidden(false)
end

local function ApplyFullSoloDungeonRow(rowControl, renderRow, index, y, layout, visibleTrackedTypes)
    local row = renderRow.row
    ResetFullRowControl(rowControl, false)
    ApplyFullRowFrame(rowControl, renderRow, index, y, layout)

    rowControl.name:SetFont(ResolveFont(-3))
    rowControl.name:SetColor(1, 1, 1, 0.92)
    rowControl.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    rowControl.name:SetText(row.name)
    rowControl.name:ClearAnchors()
    rowControl.name:SetDimensions(layout.nameColumnWidth, layout.nameHeight)
    rowControl.name:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, layout.nameX, 0)
    rowControl.name:SetHidden(false)

    local statusFont = ResolveFont(-7)
    for statusIndex, trackedType in ipairs(visibleTrackedTypes) do
        local status = row.statuses[trackedType.key]
        local cell = layout.statusCells[statusIndex]
        local label = rowControl.statusLabels[statusIndex]
        local icon = rowControl.icons[statusIndex]
        local statusY = layout.statusY + cell.y
        local prefix = trackedType.label .. ":"
        local text = "|cb8dbff" .. prefix .. "|r"
        local labelWidth = cell.width

        label:SetColor(1, 1, 1, 1)
        if status and status.unavailable then
            label:SetColor(0.72, 0.72, 0.68, 0.9)
            text = text .. " -"
        else
            local date, completed = GetAdvancedDateText(status)
            if completed then
                text = text .. " |c33f05a" .. date .. "|r"
            else
                labelWidth = cell.iconLabelWidth
                icon:ClearAnchors()
                icon:SetDimensions(STATUS_ICON_SIZE, STATUS_ICON_SIZE)
                local iconX = cell.x + cell.iconOffset
                local iconY = statusY + (cell.height - STATUS_ICON_SIZE) / 2 + FULL_STATUS_ICON_OFFSET_Y
                icon:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, iconX, iconY)
                ApplyCompletionIcon(icon, false)
            end
        end

        label:SetFont(statusFont)
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:SetText(text)
        label:ClearAnchors()
        label:SetDimensions(labelWidth, cell.height)
        label:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, cell.x, statusY)
        label:SetHidden(false)
    end
end

GetFullAchievementText = function(renderRow)
    local row = renderRow.row
    local id = renderRow.achievementId
    row.fullAchievementData = row.fullAchievementData or {}
    local entry = row.fullAchievementData[id]
    if not entry then
        local achievement = GetAchievementData(id) or {}
        local completed = achievement.completed
        if IsAchievementComplete then
            completed = IsAchievementComplete(id) == true
        end
        local text = (achievement.name or "") .. " - " .. (achievement.description or "")
        if completed then
            local date = FormatDate(achievement.completed and achievement.date)
            text = NProgress.L("features.progress_solo_dungeons.c33f05a_d80ad69") .. date .. "|r " .. text
        end
        entry = { text = text, completed = completed }
        row.fullAchievementData[id] = entry
    end
    return entry.text, entry.completed
end

local function ApplyFullAchievementRow(rowControl, renderRow, index, y, layout)
    ResetFullRowControl(rowControl, false)
    ApplyFullRowFrame(rowControl, renderRow, index, y, layout)

    local lineHeight = math.max(GetLineHeight(-6), STATUS_ICON_SIZE)
    rowControl.icons[1]:ClearAnchors()
    rowControl.icons[1]:SetTexture(BULLET_TEXTURE)
    rowControl.icons[1]:SetDimensions(EXTRA_BULLET_SIZE, EXTRA_BULLET_SIZE)
    rowControl.icons[1]:SetColor(0.72, 0.86, 1, 0.9)
    rowControl.icons[1]:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, renderRow.iconX - EXTRA_BULLET_SIZE - EXTRA_BULLET_GAP,
        (lineHeight - EXTRA_BULLET_SIZE) / 2)
    rowControl.icons[1]:SetHidden(false)

    if not renderRow.completed then
        rowControl.icons[2]:ClearAnchors()
        rowControl.icons[2]:SetDimensions(STATUS_ICON_SIZE, STATUS_ICON_SIZE)
        rowControl.icons[2]:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, renderRow.iconX, (lineHeight - STATUS_ICON_SIZE) / 2)
        ApplyCompletionIcon(rowControl.icons[2], false)
    end

    rowControl.text:SetFont(ResolveFont(-6))
    rowControl.text:SetColor(1, 1, 1, 0.82)
    rowControl.text:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    rowControl.text:SetVerticalAlignment(TEXT_ALIGN_TOP)
    rowControl.text:SetText(renderRow.text)
    rowControl.text:ClearAnchors()
    rowControl.text:SetDimensions(math.max(layout.columnWidth - renderRow.textX, 1), renderRow.height - FULL_ROW_CONTENT_INSET_Y)
    rowControl.text:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, renderRow.textX, 0)
    rowControl.text:SetHidden(false)
end

RenderVisibleFullRows = function(hud)
    if not hud or not hud.fullVirtualRenderRows or not hud.fullVirtualLayout then
        return
    end

    local renderRows = hud.fullVirtualRenderRows
    local layout = hud.fullVirtualLayout
    local visibleTrackedTypes = hud.fullVirtualVisibleTrackedTypes or {}
    local generation = hud.fullVirtualGeneration
    local totalRows = #renderRows
    if totalRows <= 0 then
        HideFullRows(hud, false)
        return
    end

    local scrollTop = tonumber(hud.scrollOffset) or 0
    local scrollBottom = scrollTop + layout.tableViewportHeight
    local firstIndex = ProgressLayout.FirstVisibleRow(renderRows, scrollTop)
    hud.fullSummaryRows = hud.fullSummaryRows or {}
    hud.fullAchievementRows = hud.fullAchievementRows or {}
    local summaries, achievements = hud.fullSummaryRows, hud.fullAchievementRows
    ProgressLayout.PrepareFullRowPool(summaries, renderRows, firstIndex, scrollBottom, generation, HideFullRowControl)
    ProgressLayout.PrepareFullRowPool(achievements, renderRows, firstIndex, scrollBottom, generation, HideFullRowControl)
    for renderIndex = firstIndex, totalRows do
        local renderRow = renderRows[renderIndex]
        if renderRow.y >= scrollBottom then break end
        local viewportY = renderRow.y - scrollTop
        if renderRow.kind == "achievement" then
            local slot = ProgressLayout.GetFullRowSlot(achievements, renderIndex)
            local rowControl = EnsureFullAchievementRowControl(hud, slot)
            if not ProgressLayout.RepositionBoundRow(rowControl, renderIndex, generation, viewportY) then
                ApplyFullAchievementRow(rowControl, renderRow, renderIndex, viewportY, layout)
                rowControl.renderGeneration = generation
            end
        elseif renderRow.kind ~= "spacer" then
            local slot = ProgressLayout.GetFullRowSlot(summaries, renderIndex)
            local rowControl = EnsureFullSummaryRowControl(hud, slot)
            if not ProgressLayout.RepositionBoundRow(rowControl, renderIndex, generation, viewportY) then
                ApplyFullSoloDungeonRow(rowControl, renderRow, renderIndex, viewportY, layout, visibleTrackedTypes)
                rowControl.renderGeneration = generation
            end
        end
    end
end

-- Basic/Dates use viewport-sized row slots. Full has its own row pools below.
-- Controls persist in ESO, so unused cell types and per-row headings are never
-- allocated until needed; headings are shared by the rows in each column.
function StandardRows.Render(hud)
    local state = hud and hud.standardData
    if not state then return end
    local layout = state.layout
    local stride = layout.rowHeight + ROW_GAP
    local scrollTop = tonumber(hud.scrollOffset) or 0
    local scrollBottom = scrollTop + layout.tableViewportHeight
    local firstRow = math.max(0, math.ceil((scrollTop - layout.rowAreaTop) / stride))
    local lastRow = math.min(layout.rowsPerColumn - 1, math.floor((scrollBottom - layout.rowAreaTop - layout.rowHeight) / stride))
    if layout.rowHeight > layout.tableViewportHeight then
        firstRow = math.max(0, math.floor((scrollTop - layout.rowAreaTop + ROW_GAP) / stride))
        lastRow = math.min(layout.rowsPerColumn - 1, math.ceil((scrollBottom - layout.rowAreaTop) / stride) - 1)
    end
    if state.firstRow == firstRow and state.lastRow == lastRow then return end
    state.firstRow, state.lastRow = firstRow, lastRow

    for _, rowControl in ipairs(hud.rows) do HideRowControls(rowControl) end
    for _, label in ipairs(hud.standardHeaders or {}) do label:SetHidden(true) end
    hud.standardHeaders = hud.standardHeaders or {}
    local slot = 0
    for column = 0, layout.columns - 1 do
        local x = column * layout.groupStride
        if firstRow == 0 and lastRow >= 0 and state.rows[column * layout.rowsPerColumn + 1] then
            for index, trackedType in ipairs(state.types) do
                local headerIndex = column * #state.types + index
                local label = hud.standardHeaders[headerIndex]
                if not label then
                    label = CreateLabel(hud.content, -7, { 0.72, 0.86, 1, 0.95 }, TEXT_ALIGN_CENTER)
                    hud.standardHeaders[headerIndex] = label
                end
                label:SetFont(ResolveFont(-7))
                label:SetText(trackedType.label)
                label:ClearAnchors()
                local cell = layout.statusCells[index]
                label:SetDimensions(cell.width, cell.height)
                label:SetAnchor(TOPLEFT, hud.content, TOPLEFT, x + cell.x, cell.y)
                label:SetHidden(false)
            end
        end
        for rowIndex = firstRow, lastRow do
            local renderRow = state.rows[column * layout.rowsPerColumn + rowIndex + 1]
            if renderRow then
                slot = slot + 1
                local rowControl = EnsureRowControl(hud, slot)
                local row = renderRow.row
                rowControl.container:ClearAnchors()
                rowControl.container:SetDimensions(layout.columnWidth, layout.rowHeight)
                rowControl.container:SetAnchor(TOPLEFT, hud.content, TOPLEFT, x, layout.rowAreaTop + rowIndex * stride)
                rowControl.container:SetHidden(false)
                rowControl.name:SetFont(ResolveFont(-3))
                rowControl.name:SetText(row.name)
                rowControl.name:ClearAnchors()
                rowControl.name:SetDimensions(layout.nameColumnWidth, layout.nameHeight)
                rowControl.name:SetAnchor(TOPLEFT, rowControl.container, TOPLEFT, layout.nameX, 0)
                rowControl.name:SetHidden(false)
                for index, trackedType in ipairs(state.types) do
                    local status = row.statuses[trackedType.key]
                    local text, red, green, blue
                    local completed = status and status.completed or false
                    if status and status.unavailable then
                        text, red, green, blue = "-", 0.72, 0.72, 0.68
                    elseif trackedType.aggregate then
                        text = GetAggregateText(status)
                        if (tonumber(status and status.total) or 0) <= 0 then
                            red, green, blue = 0.72, 0.72, 0.68
                        elseif completed then
                            red, green, blue = 0.33, 1, 0.43
                        else
                            red, green, blue = 1, 0.22, 0.22
                        end
                    elseif state.detailLevel == DETAIL_ADVANCED then
                        local hasDate
                        text, hasDate = GetAdvancedDateText(status)
                        if hasDate then
                            red, green, blue = 0.33, 1, 0.43
                        else
                            text, completed = nil, false
                        end
                    end
                    local cell = layout.statusCells[index]
                    local statusY = layout.statusY + cell.y
                    if text then
                        local label = rowControl.dates[index]
                        if not label then
                            label = CreateLabel(rowControl.container, -7, { 0.72, 0.86, 1, 0.85 }, TEXT_ALIGN_CENTER)
                            rowControl.dates[index] = label
                        end
                        label:SetFont(ResolveFont(-7))
                        label:SetColor(red, green, blue, 1)
                        label:SetText(text)
                        label:ClearAnchors()
                        label:SetDimensions(cell.width, cell.height)
                        label:SetAnchor(TOPLEFT, rowControl.container, TOPLEFT, cell.x, statusY)
                        label:SetHidden(false)
                    else
                        local icon = rowControl.icons[index]
                        if not icon then
                            icon = CreateIcon(rowControl.container)
                            rowControl.icons[index] = icon
                        end
                        icon:ClearAnchors()
                        icon:SetDimensions(STATUS_ICON_SIZE, STATUS_ICON_SIZE)
                        icon:SetAnchor(TOPLEFT, rowControl.container, TOPLEFT, cell.x + ((cell.width - STATUS_ICON_SIZE) / 2), statusY + (cell.height - STATUS_ICON_SIZE) / 2)
                        ApplyCompletionIcon(icon, completed)
                    end
                end
            end
        end
    end
end

local function RenderHud(generation)
    if not ShouldShow() then
        HideHud(huds[SOLO_DUNGEONS_GROUP])
        return
    end

    local hud = EnsureHud(SOLO_DUNGEONS_GROUP)
    if not hud then
        return
    end

    local settings = GetSettings()
    local detailLevel = settings.detailLevel
    local rows = GetRows()
    local renderRows = BuildRenderableRows(rows, detailLevel)
    local visibleTrackedTypes = GetVisibleTrackedTypes(rows, detailLevel)
    local layout = GetLayoutMetrics(renderRows, detailLevel, rows, visibleTrackedTypes)

    hud.control:SetDimensions(layout.hudWidth, layout.hudHeight)
    hud.maxScrollOffset = layout.maxScrollOffset
    hud.scrollOffset = Clamp(tonumber(hud.scrollOffset) or 0, 0, hud.maxScrollOffset)
    ApplyHudBackground(hud)
    RenderWatermark(hud, layout)

    hud.headerMask:ClearAnchors()
    hud.headerMask:SetDimensions(layout.hudWidth, HUD_PADDING + layout.tableViewportTop)
    hud.headerMask:SetAnchor(TOPLEFT, hud.control, TOPLEFT, 0, 0)
    hud.headerMask:SetHidden(false)

    hud.footerMask:ClearAnchors()
    hud.footerMask:SetDimensions(layout.hudWidth, HUD_PADDING + layout.footerHeight)
    hud.footerMask:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, 0, 0)
    hud.footerMask:SetHidden(false)

    hud.header:SetFont(ResolveFont(HEADER_HEIGHT_OFFSET))
    hud.header:SetText(layout.title)
    hud.header:ClearAnchors()
    hud.header:SetDimensions(layout.contentWidth, layout.headerHeight)
    hud.header:SetAnchor(TOPLEFT, hud.control, TOPLEFT, HUD_PADDING, HUD_PADDING)
    hud.header:SetHidden(false)

    hud.viewport:ClearAnchors()
    hud.viewport:SetDimensions(layout.contentWidth, layout.tableViewportHeight)
    hud.viewport:SetAnchor(TOPLEFT, hud.control, TOPLEFT, HUD_PADDING, HUD_PADDING + layout.tableViewportTop)
    hud.viewport:SetHidden(false)

    hud.content:SetDimensions(layout.contentWidth, layout.tableContentHeight)
    hud.renderGeneration = generation

    if detailLevel == DETAIL_FULL then
        HideStandardRows(hud)
        hud.fullVirtualRenderRows = renderRows
        hud.fullVirtualLayout = layout
        hud.fullVirtualVisibleTrackedTypes = visibleTrackedTypes
        hud.fullVirtualGeneration = generation
        if not hud.hasRenderedContent then
            RestoreFullScrollOffset(hud, layout)
        end
        ApplyScrollOffset(hud)
        FinishHudRender(hud, rows, layout)
        return
    end

    HideFullRows(hud)
    hud.standardData = { rows = renderRows, layout = layout, types = visibleTrackedTypes, detailLevel = detailLevel }
    SetHudLoading(hud, false, layout)
    ApplyScrollOffset(hud)

    FinishHudRender(hud, rows, layout)
end

Refresh = function()
    refreshGeneration = refreshGeneration + 1
    local generation = refreshGeneration
    if not ShouldShow() then
        if huds[SOLO_DUNGEONS_GROUP] then
            HideHud(huds[SOLO_DUNGEONS_GROUP])
        end
        return
    end

    local function RenderWithRows(renderGeneration)
        if renderGeneration ~= refreshGeneration or not ShouldShow() then
            return
        end

        RenderHud(renderGeneration)
    end

    if soloDungeonRows then
        RenderWithRows(generation)
    else
        if zo_callLater then
            if huds[SOLO_DUNGEONS_GROUP] then
                huds[SOLO_DUNGEONS_GROUP].hasRenderedContent = false
            end
            ShowLoadingHud()
            BuildSoloDungeonRowsAsync(generation, RenderWithRows, GetSettings().detailLevel)
        else
            soloDungeonRows = BuildSoloDungeonRows(GetSettings().detailLevel)
            RenderWithRows(generation)
        end
    end
end

local function RegisterEvents()
    if eventsRegistered or not EVENT_MANAGER then
        return
    end

    eventsRegistered = true
    if EVENT_SCREEN_RESIZED then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE .. "_ScreenResized", EVENT_SCREEN_RESIZED, Refresh)
    end
end

local function UnregisterEvents()
    if not eventsRegistered or not EVENT_MANAGER then
        return
    end

    eventsRegistered = false
    if EVENT_SCREEN_RESIZED then
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE .. "_ScreenResized", EVENT_SCREEN_RESIZED)
    end
end

function ProgressSoloDungeons.InitializeSavedVariables()
    savedVariables = NProgress.Settings.NewAccountWide(defaults)
    GetSettings()
end

function ProgressSoloDungeons.Initialize()
    if initialized then
        return
    end

    initialized = true
end

function ProgressSoloDungeons.SetSettingsPanelVisible(value)
    local visible = value == true
    if settingsPanelVisible == visible then
        return
    end

    settingsPanelVisible = visible
    if not ShouldShow() then
        UnregisterEvents()
        refreshGeneration = refreshGeneration + 1
        HideHud(huds[SOLO_DUNGEONS_GROUP])
        soloDungeonRows = nil
        fontStringCache = {}
    else
        RegisterEvents()
        Refresh()
    end
end

function ProgressSoloDungeons.GetSoloDungeonsDetailLevel() return GetSettings().detailLevel end
function ProgressSoloDungeons.SetSoloDungeonsDetailLevel(value) GetSettings().detailLevel = value; soloDungeonRows = nil; Refresh() end
function ProgressSoloDungeons.GetSoloDungeonsDetailLevelChoices() local choices = {}; for _, value in ipairs(DETAIL_LEVELS) do if value.key ~= DETAIL_FULL or IsFullDetailAvailable() then choices[#choices + 1] = value.key end end return choices end
function ProgressSoloDungeons.GetSoloDungeonsDetailLevelChoiceNames() local names = {}; for _, value in ipairs(DETAIL_LEVELS) do if value.key ~= DETAIL_FULL or IsFullDetailAvailable() then names[#names + 1] = value.name end end return names end
function ProgressSoloDungeons.GetSoloDungeonsShowWatermark() return GetSettings().showWatermark end
function ProgressSoloDungeons.GetSoloDungeonsShowWatermarkDefault() return defaults.progress.soloDungeons.showWatermark end
function ProgressSoloDungeons.SetSoloDungeonsShowWatermark(value) GetSettings().showWatermark = value == true; Refresh() end
function ProgressSoloDungeons.GetSoloDungeonsWatermarkOpacity() return GetSettings().watermarkOpacity end
function ProgressSoloDungeons.SetSoloDungeonsWatermarkOpacity(value)
    local opacity = Clamp(Round(value), 0, 100)
    GetSettings().watermarkOpacity = opacity
    local hud = huds[SOLO_DUNGEONS_GROUP]
    if hud and hud.watermark then
        hud.watermark:SetAlpha(opacity / 100)
    end
end
function ProgressSoloDungeons.GetSoloDungeonsHorizontalPosition() return GetSettings().horizontalPosition end
function ProgressSoloDungeons.SetSoloDungeonsHorizontalPosition(value) GetSettings().horizontalPosition = Clamp(value, 0, 100); ApplyHudPosition(huds[SOLO_DUNGEONS_GROUP]) end
function ProgressSoloDungeons.GetSoloDungeonsVerticalPosition() return GetSettings().verticalPosition end
function ProgressSoloDungeons.SetSoloDungeonsVerticalPosition(value) GetSettings().verticalPosition = Clamp(value, 0, 100); ApplyHudPosition(huds[SOLO_DUNGEONS_GROUP]) end
function ProgressSoloDungeons.GetSoloDungeonsFontChoices() return NProgress.Util.GetFontChoices() end
function ProgressSoloDungeons.GetSoloDungeonsFontChoiceNames() return NProgress.Util.GetFontChoiceNames() end
function ProgressSoloDungeons.GetSoloDungeonsFont() return GetSettings().font end
function ProgressSoloDungeons.SetSoloDungeonsFont(value) if not NProgress.Util.IsFontChoice(value) then value = NProgress.Util.GetDefaultFont() end; GetSettings().font = value; fontStringCache = {}; Refresh() end
function ProgressSoloDungeons.GetSoloDungeonsFontSize() return GetSettings().fontSize end
function ProgressSoloDungeons.SetSoloDungeonsFontSize(value) GetSettings().fontSize = Clamp(Round(value), FONT_SIZE_MIN, FONT_SIZE_MAX); fontStringCache = {}; Refresh() end
function ProgressSoloDungeons.GetSoloDungeonsFontSizeMin() return FONT_SIZE_MIN end
function ProgressSoloDungeons.GetSoloDungeonsFontSizeMax() return FONT_SIZE_MAX end
function ProgressSoloDungeons.GetSoloDungeonsBackgroundOpacity() return GetSettings().backgroundOpacity end
function ProgressSoloDungeons.GetSoloDungeonsBackgroundOpacityDefault() return defaults.progress.soloDungeons.backgroundOpacity end
function ProgressSoloDungeons.SetSoloDungeonsBackgroundOpacity(value) GetSettings().backgroundOpacity = Clamp(Round(value), BACKGROUND_OPACITY_MIN, BACKGROUND_OPACITY_MAX); ApplyHudBackground(huds[SOLO_DUNGEONS_GROUP]) end
function ProgressSoloDungeons.GetSoloDungeonsBackgroundOpacityMin() return BACKGROUND_OPACITY_MIN end
function ProgressSoloDungeons.GetSoloDungeonsBackgroundOpacityMax() return BACKGROUND_OPACITY_MAX end

function ProgressSoloDungeons.GetSoloDungeonsDetailLevelLabel() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_detail_level_label") end
function ProgressSoloDungeons.GetSoloDungeonsDetailLevelTooltip() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_detail_level_tooltip") end
function ProgressSoloDungeons.GetSoloDungeonsShowWatermarkLabel() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_show_watermark_label") end
function ProgressSoloDungeons.GetSoloDungeonsShowWatermarkTooltip() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_show_watermark_tooltip") end
function ProgressSoloDungeons.GetSoloDungeonsHorizontalPositionLabel() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_horizontal_position_label") end
function ProgressSoloDungeons.GetSoloDungeonsHorizontalPositionTooltip() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_horizontal_position_tooltip") end
function ProgressSoloDungeons.GetSoloDungeonsVerticalPositionLabel() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_vertical_position_label") end
function ProgressSoloDungeons.GetSoloDungeonsVerticalPositionTooltip() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_vertical_position_tooltip") end
function ProgressSoloDungeons.GetSoloDungeonsFontLabel() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_font_label") end
function ProgressSoloDungeons.GetSoloDungeonsFontTooltip() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_font_tooltip") end
function ProgressSoloDungeons.GetSoloDungeonsFontSizeLabel() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_font_size_label") end
function ProgressSoloDungeons.GetSoloDungeonsFontSizeTooltip() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_font_size_tooltip") end
function ProgressSoloDungeons.GetSoloDungeonsBackgroundOpacityLabel() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_background_opacity_label") end
function ProgressSoloDungeons.GetSoloDungeonsBackgroundOpacityTooltip() return NProgress.L("features.progress_solo_dungeons.solo_dungeons_background_opacity_tooltip") end

NProgress.Features.ProgressSoloDungeons = ProgressSoloDungeons
