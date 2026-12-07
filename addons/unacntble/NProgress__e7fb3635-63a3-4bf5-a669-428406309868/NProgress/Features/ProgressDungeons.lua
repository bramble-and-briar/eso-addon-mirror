NProgress = NProgress or {}
NProgress.Features = NProgress.Features or {}

local ProgressDungeons = {}

local EVENT_NAMESPACE = "NProgress_ProgressDungeons"
local ASYNC_BUILD_BATCH_SIZE = 2
local DRAW_LEVEL = 215
local FONT_SIZE_MIN = 10
local FONT_SIZE_MAX = NProgress.ProgressLayout.FONT_SIZE_MAX
local DEFAULT_FONT_SIZE = 21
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
local EXTRA_BULLET_SIZE = 10
local EXTRA_BULLET_GAP = 6
local SCROLL_DEADZONE = 0.18
local SCROLL_SPEED = 680
local FULL_SCROLL_SPEED_MULTIPLIER = 2.5
local CHECKMARK_TEXTURE = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds"
local CROSS_TEXTURE = "EsoUI/Art/Buttons/decline_up.dds"
local BULLET_TEXTURE = "EsoUI/Art/Miscellaneous/Gamepad/gp_bullet.dds"

local GROUP_BASE = "base"
local GROUP_DLC = "dlc"
local DETAIL_BASIC = "basic"
local DETAIL_ADVANCED = "advanced"
local DETAIL_FULL = "full"

local DETAIL_LEVELS = {
    { key = DETAIL_BASIC, name = NProgress.L("common.detail.basic") },
    { key = DETAIL_ADVANCED, name = NProgress.L("common.detail.dates") },
    { key = DETAIL_FULL, name = NProgress.L("common.detail.full") },
}
NProgress.Lexicon.RegisterTableField(DETAIL_LEVELS, "name", { "common.detail.basic", "common.detail.dates", "common.detail.full" })

local TRACKED_TYPES = {
    { key = "normal", label = NProgress.L("features.progress_dungeons.n_b51a607"), longLabel = NProgress.L("common.normal") },
    { key = "vet", label = NProgress.L("features.progress_dungeons.v_c9ee568"), longLabel = NProgress.L("common.veteran") },
    { key = "hm", label = NProgress.L("features.progress_dungeons.hm_0bdcc8f"), longLabel = NProgress.L("common.hard_mode") },
    { key = "hm1", label = NProgress.L("features.progress_dungeons.hm1_b2c1378"), longLabel = NProgress.L("common.hard_mode_number", 1) },
    { key = "hm2", label = NProgress.L("features.progress_dungeons.hm2_ce5b4ae"), longLabel = NProgress.L("common.hard_mode_number", 2) },
    { key = "sr", label = NProgress.L("features.progress_dungeons.sr_cd7216b"), longLabel = NProgress.L("common.speed") },
    { key = "nd", label = NProgress.L("features.progress_dungeons.nd_aef4184"), longLabel = NProgress.L("common.no_death") },
    { key = "ch", label = NProgress.L("features.progress_dungeons.ch_b406102"), longLabel = NProgress.L("common.challenger") },
    { key = "tri", label = NProgress.L("features.progress_dungeons.tri_2435669"), longLabel = NProgress.L("common.trifecta") },
    { key = "extra", label = NProgress.L("features.progress_dungeons.extra_2613fc9"), longLabel = NProgress.L("common.extra"), aggregate = true },
}
NProgress.Lexicon.RegisterTableField(TRACKED_TYPES, "label", {
    "features.progress_dungeons.n_b51a607", "features.progress_dungeons.v_c9ee568",
    "features.progress_dungeons.hm_0bdcc8f", "features.progress_dungeons.hm1_b2c1378",
    "features.progress_dungeons.hm2_ce5b4ae", "features.progress_dungeons.sr_cd7216b",
    "features.progress_dungeons.nd_aef4184", "features.progress_dungeons.ch_b406102",
    "features.progress_dungeons.tri_2435669", "features.progress_dungeons.extra_2613fc9",
})
NProgress.Lexicon.RegisterTableField(TRACKED_TYPES, "longLabel", {
    "common.normal", "common.veteran", "common.hard_mode", { "common.hard_mode_number", 1 },
    { "common.hard_mode_number", 2 }, "common.speed", "common.no_death", "common.challenger",
    "common.trifecta", "common.extra",
})

local FULL_STATUS_CONTROL_COUNT = 0
for _, trackedType in ipairs(TRACKED_TYPES) do
    if not trackedType.aggregate then
        FULL_STATUS_CONTROL_COUNT = FULL_STATUS_CONTROL_COUNT + 1
    end
end

local defaults = {
    progress = {
        dungeons = {
            baseDetailLevel = DETAIL_BASIC,
            baseShowWatermark = false,
            baseWatermarkOpacity = 10,
            baseHorizontalPosition = 25,
            baseVerticalPosition = 18,
            baseFont = NProgress.Util.GetDefaultFont(),
            baseFontSize = DEFAULT_FONT_SIZE,
            baseBackgroundOpacity = 90,
            dlcDetailLevel = DETAIL_BASIC,
            dlcShowWatermark = false,
            dlcWatermarkOpacity = 10,
            dlcHorizontalPosition = 70,
            dlcVerticalPosition = 18,
            dlcFont = NProgress.Util.GetDefaultFont(),
            dlcFontSize = DEFAULT_FONT_SIZE,
            dlcBackgroundOpacity = 90,
            fullScrollPositions = {
                [GROUP_BASE] = 0,
                [GROUP_DLC] = 0,
            },
        },
    },
}

local savedVariables
local initialized = false
local eventsRegistered = false
local settingsPanelGroup
local huds = {}
local dungeonRowsByDetailLevel = {}
local fontStringCache = {}
local activeFontGroupKey = GROUP_BASE
local refreshGeneration = 0
local BuildFooter
local RefreshScrollActivation
local ApplyHudPosition
local RenderFooter
local RenderWatermark
local StandardRows = {}
local RenderVisibleFullRows
local Refresh

local Clamp = NProgress.Util.Clamp
local Round = NProgress.Util.Round

local definitionsByGroup = {}

local function GetDungeonDefinitions(groupKey)
    if definitionsByGroup[groupKey] then
        return definitionsByGroup[groupKey]
    end

    local catalogue = NProgress.Data and NProgress.Data.DungeonAchievements
    local sectionKey = groupKey == GROUP_BASE and "dungeons" or "dlcDungeons"
    local section = catalogue and catalogue[sectionKey]
    local definitions = {}
    if type(section) == "table" then
        for zoneId, entry in pairs(section) do
            if type(entry) == "table" then
                local achievements = type(entry.achievements) == "table" and entry.achievements or {}
                local extra = {}
                if type(achievements.extra) == "table" then
                    for _, achievementId in ipairs(achievements.extra) do
                        if type(achievementId) == "number" and achievementId > 0 then
                            extra[#extra + 1] = achievementId
                        end
                    end
                end
                local dataZoneId = tonumber(zoneId) or tonumber(entry.zoneId)
                definitions[#definitions + 1] = {
                    dungeonId = dataZoneId,
                    zoneId = dataZoneId,
                    sourceName = entry.name,
                    normal = achievements.normal,
                    vet = achievements.vet,
                    hm = achievements.hm,
                    hm1 = achievements.hm1,
                    hm2 = achievements.hm2,
                    sr = achievements.sr,
                    nd = achievements.nd,
                    ch = achievements.ch,
                    tri = achievements.tri,
                    extra = extra,
                }
            end
        end
    end

    definitionsByGroup[groupKey] = definitions
    return definitions
end

local function GetSettings()
    local progress = NProgress.Settings.GetSection(savedVariables, defaults, "progress")
    local dungeonDefaults = defaults.progress.dungeons

    if type(progress.dungeons) ~= "table" then
        progress.dungeons = {}
    end

    local settings = progress.dungeons
    NProgress.Settings.Boolean(settings, dungeonDefaults, "baseShowWatermark")
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "baseWatermarkOpacity", 0, 100, true)
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "baseHorizontalPosition", 0, 100)
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "baseVerticalPosition", 0, 100)
    if not NProgress.Util.IsFontChoice(settings.baseFont) then
        settings.baseFont = dungeonDefaults.baseFont
    end
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "baseFontSize", FONT_SIZE_MIN, FONT_SIZE_MAX, true)
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "baseBackgroundOpacity", BACKGROUND_OPACITY_MIN, BACKGROUND_OPACITY_MAX, true)

    NProgress.Settings.Boolean(settings, dungeonDefaults, "dlcShowWatermark")
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "dlcWatermarkOpacity", 0, 100, true)
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "dlcHorizontalPosition", 0, 100)
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "dlcVerticalPosition", 0, 100)
    if not NProgress.Util.IsFontChoice(settings.dlcFont) then
        settings.dlcFont = dungeonDefaults.dlcFont
    end
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "dlcFontSize", FONT_SIZE_MIN, FONT_SIZE_MAX, true)
    NProgress.Settings.ClampedNumber(settings, dungeonDefaults, "dlcBackgroundOpacity", BACKGROUND_OPACITY_MIN, BACKGROUND_OPACITY_MAX, true)

    local validDetailLevels = {}
    for _, detailLevel in ipairs(DETAIL_LEVELS) do
        validDetailLevels[detailLevel.key] = true
    end
    NProgress.Settings.Choice(settings, dungeonDefaults, "baseDetailLevel", validDetailLevels)
    NProgress.Settings.Choice(settings, dungeonDefaults, "dlcDetailLevel", validDetailLevels)

    local fullScrollPositions = NProgress.Settings.EnsureTable(settings, "fullScrollPositions")
    fullScrollPositions[GROUP_BASE] = Clamp(fullScrollPositions[GROUP_BASE] or dungeonDefaults.fullScrollPositions[GROUP_BASE], 0, 1)
    fullScrollPositions[GROUP_DLC] = Clamp(fullScrollPositions[GROUP_DLC] or dungeonDefaults.fullScrollPositions[GROUP_DLC], 0, 1)

    return settings
end

local function GetGroupSettings(groupKey)
    local settings = GetSettings()
    local prefix = groupKey == GROUP_BASE and "base" or "dlc"

    return {
        detailLevel = settings[prefix .. "DetailLevel"] or DETAIL_BASIC,
        showWatermark = settings[prefix .. "ShowWatermark"] == true,
        watermarkOpacity = settings[prefix .. "WatermarkOpacity"],
        horizontalPosition = settings[prefix .. "HorizontalPosition"],
        verticalPosition = settings[prefix .. "VerticalPosition"],
        font = settings[prefix .. "Font"],
        fontSize = settings[prefix .. "FontSize"],
        backgroundOpacity = settings[prefix .. "BackgroundOpacity"],
    }
end

local function GetSavedFullScrollRatio(groupKey)
    local fullScrollPositions = GetSettings().fullScrollPositions
    if type(fullScrollPositions) ~= "table" then
        return 0
    end

    return Clamp(tonumber(fullScrollPositions[groupKey]) or 0, 0, 1)
end

local function SaveFullScrollRatio(hud)
    if not hud or not hud.group or not hud.fullVirtualLayout then
        return
    end

    local settings = GetSettings()
    local fullScrollPositions = NProgress.Settings.EnsureTable(settings, "fullScrollPositions")
    local maxScrollOffset = tonumber(hud.maxScrollOffset) or 0
    if maxScrollOffset <= 0 then
        fullScrollPositions[hud.group] = 0
        return
    end

    fullScrollPositions[hud.group] = Clamp((tonumber(hud.scrollOffset) or 0) / maxScrollOffset, 0, 1)
end

local function RestoreFullScrollOffset(hud, layout)
    if not hud or not layout then
        return
    end

    local maxScrollOffset = tonumber(layout.maxScrollOffset) or 0
    hud.scrollOffset = Clamp(GetSavedFullScrollRatio(hud.group) * maxScrollOffset, 0, maxScrollOffset)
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
    local settings = GetGroupSettings(activeFontGroupKey)
    local size = Clamp((tonumber(settings.fontSize) or DEFAULT_FONT_SIZE) + (sizeOffset or 0), FONT_SIZE_MIN, FONT_SIZE_MAX + 8)
    local key = tostring(activeFontGroupKey) .. ":" .. tostring(settings.font) .. ":" .. tostring(size)
    if not fontStringCache[key] then
        fontStringCache[key] = NProgress.Util.CreateFontString(settings.font, size, "ZoFontGamepad18")
    end

    return fontStringCache[key]
end

local function GetFontSize(sizeOffset)
    return Clamp((tonumber(GetGroupSettings(activeFontGroupKey).fontSize) or DEFAULT_FONT_SIZE) + (sizeOffset or 0), FONT_SIZE_MIN, FONT_SIZE_MAX + 8)
end

local function GetLineHeight(sizeOffset)
    return GetFontSize(sizeOffset) + 6
end

local function GetWatermarkFontSize()
    return Clamp((tonumber(GetGroupSettings(activeFontGroupKey).fontSize) or DEFAULT_FONT_SIZE) + 8, FONT_SIZE_MIN, FONT_SIZE_MAX + 8)
end

local function ResolveWatermarkFont()
    local settings = GetGroupSettings(activeFontGroupKey)
    local size = GetWatermarkFontSize()
    local key = tostring(activeFontGroupKey) .. ":" .. tostring(settings.font) .. ":watermark:" .. tostring(size)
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

local function GetBuildAchievement(achievements, achievementId, includeDetails)
    if not achievementId then return nil end

    local data = achievements[achievementId]
    if not data then
        data = {
            id = achievementId,
            completed = IsAchievementComplete and IsAchievementComplete(achievementId) == true or false,
        }
        achievements[achievementId] = data
    end
    if not data.hasDetails and (includeDetails or not IsAchievementComplete) then
        data.hasDetails = true
        if GetAchievementInfo then
            local name, description, _, _, completed, date = GetAchievementInfo(achievementId)
            data.name = name
            data.description = description
            if not IsAchievementComplete then data.completed = completed == true end
            if completed and (type(date) == "string" or (type(date) == "number" and date > 0)) then
                data.date = tostring(date)
            end
        end
    end
    return data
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
    if left.completed ~= right.completed then
        return left.completed
    end
    if left.completed and left.sortDate ~= right.sortDate then
        return left.sortDate > right.sortDate
    end
    if left.sortName ~= right.sortName then
        return left.sortName < right.sortName
    end
    return left.id < right.id
end

local function GetDungeonName(definition)
    if GetZoneNameById then
        local zoneName = GetZoneNameById(definition.zoneId)
        if zoneName and zoneName ~= "" then
            if zo_strformat and SI_ZONE_NAME then
                return zo_strformat(SI_ZONE_NAME, zoneName)
            end
            return zoneName
        end
    end

    return definition.sourceName or GetAchievementName(definition.normal) or NProgress.L("features.progress_dungeons.fallback_name", definition.dungeonId)
end

local function ShouldShow()
    return settingsPanelGroup ~= nil
end

local function ShouldShowGroup(groupKey)
    return settingsPanelGroup == groupKey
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
    if icon.SetTextureCoords then
        icon:SetTextureCoords(0, 1, 0, 1)
    end
    if completed then
        icon:SetColor(0.22, 0.95, 0.36, 1)
    else
        icon:SetColor(1, 0.22, 0.22, 1)
    end
    icon:SetHidden(false)
end

local function AnchorCompletionIcon(icon, parent, x, lineHeight, completed, y)
    local size = completed and STATUS_ICON_SIZE or 14
    local xOffset = completed and 0 or 2
    local yOffset = (y or 0) + ((lineHeight - size) / 2) + (completed and 0 or 2)

    icon:ClearAnchors()
    icon:SetDimensions(size, size)
    icon:SetAnchor(TOPLEFT, parent, TOPLEFT, x + xOffset, yOffset)
    ApplyCompletionIcon(icon, completed)
end

local function BuildDungeonRow(definition, detailLevel, achievements)
    local row = {
        name = GetDungeonName(definition),
        statuses = {},
    }
    local seen = {}
    local showDates = detailLevel ~= DETAIL_BASIC
    local hasOnlyGenericHardMode = definition.hm ~= nil and definition.hm1 == nil and definition.hm2 == nil
    for _, trackedType in ipairs(TRACKED_TYPES) do
        if not trackedType.aggregate then
            local achievementId = definition[trackedType.key]
            local data = GetBuildAchievement(achievements, achievementId, showDates)
            row.statuses[trackedType.key] = {
                id = achievementId,
                unavailable = hasOnlyGenericHardMode and not achievementId and (trackedType.key == "hm1" or trackedType.key == "hm2"),
                completed = data and data.completed,
                date = showDates and data and data.date or nil,
            }
            if achievementId then seen[achievementId] = true end
        end
    end

    local complete, total = 0, 0
    local full = detailLevel == DETAIL_FULL
    local tracked, trackedIds
    if full then
        tracked, trackedIds = {}, {}
    end
    for _, achievementId in ipairs(definition.extra) do
        local data = GetBuildAchievement(achievements, achievementId, full)
        if not seen[achievementId] then
            seen[achievementId] = true
            total = total + 1
            if data.completed then complete = complete + 1 end
        end
        if full and not trackedIds[achievementId] then
            if not data.sortName then
                data.sortDate = GetDateSortKey(data.date)
                data.sortName = NormalizeName(data.name)
            end
            tracked[#tracked + 1] = data
            trackedIds[achievementId] = true
        end
    end
    row.statuses.extra = {
        aggregate = true,
        completed = total > 0 and complete >= total,
        complete = complete,
        total = total,
    }

    if full then
        table.sort(tracked, CompareExtraAchievements)
        row.trackedAchievements = tracked
    end
    return row
end

local function SortDungeonRows(rows)
    table.sort(rows, function(left, right)
        return NormalizeName(left.name) < NormalizeName(right.name)
    end)
end

local function BuildDungeonRows(groupKey, detailLevel)
    local rows, achievements = {}, {}
    for _, definition in ipairs(GetDungeonDefinitions(groupKey)) do
        rows[#rows + 1] = BuildDungeonRow(definition, detailLevel, achievements)
    end

    SortDungeonRows(rows)
    return rows
end

local function BuildDungeonRowsAsync(groupKey, detailLevel, generation, callback)
    local rows, achievements = {}, {}
    local index = 1
    local definitions = GetDungeonDefinitions(groupKey)

    local function Continue()
        if generation ~= refreshGeneration then
            return
        end

        local stopIndex = math.min(index + ASYNC_BUILD_BATCH_SIZE - 1, #definitions)
        while index <= stopIndex do
            rows[#rows + 1] = BuildDungeonRow(definitions[index], detailLevel, achievements)
            index = index + 1
        end

        if index <= #definitions then
            zo_callLater(Continue, 1)
            return
        end

        SortDungeonRows(rows)
        dungeonRowsByDetailLevel[detailLevel] = rows
        callback(generation)
    end

    Continue()
end

local function GetGroupTitle(groupKey)
    if groupKey == GROUP_BASE then
        return NProgress.L("features.progress_dungeons.base")
    end
    return NProgress.L("features.progress_dungeons.dlc")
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

local function GetAdvancedDateText(status)
    if status and status.completed == true then
        local date = FormatDate(status.date)
        if date ~= "" then
            return date, true
        end
    end

    return "----/--/--", false
end

local function GetAggregateText(status)
    if not status or not status.aggregate then
        return ""
    end

    if (tonumber(status.total) or 0) <= 0 then
        return "-"
    end

    return string.format("%d/%d", tonumber(status.complete) or 0, tonumber(status.total) or 0)
end

local function GetFullAchievementText(renderRow)
    local data = renderRow.achievement
    if not data.text then
        local text = (data.name or "") .. " - " .. (data.description or "")
        if data.completed then
            text = NProgress.L("features.progress_dungeons.c33f05a_d80ad69") .. FormatDate(data.date) .. "|r " .. text
        end
        data.text = text
    end
    return data.text, data.completed
end

local function BuildRenderableRows(rows, detailLevel)
    local renderRows = {}
    for rowIndex, row in ipairs(rows) do
        renderRows[#renderRows + 1] = { kind = "dungeon", row = row }
        if detailLevel == DETAIL_FULL then
            for _, achievement in ipairs(row.trackedAchievements) do
                renderRows[#renderRows + 1] = { kind = "achievement", achievement = achievement }
            end
            if rowIndex < #rows then
                renderRows[#renderRows + 1] = { kind = "spacer" }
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

local function GetLayoutMetrics(renderRows, detailLevel, rows, visibleTrackedTypes, groupKey)
    local screenWidth, screenHeight = GetScreenDimensions()
    return NProgress.ProgressActivityLayout.GetMetrics(screenWidth, screenHeight, detailLevel, renderRows, visibleTrackedTypes, {
        resolveFont = ResolveFont,
        lineHeight = GetLineHeight,
        title = GetGroupTitle(groupKey),
        emptyText = NProgress.L("features.progress_dungeons.no_dungeon_data_is_available_b1e357f"),
        loadingText = NProgress.L("features.progress_dungeons.loading_dungeon_data_d46aed6"),
        footer = BuildFooter(rows),
        footerMeta = GetHeaderMetaText() .. " · " .. GetFooterMetaText(),
        getDateText = GetAdvancedDateText,
        getAggregateText = GetAggregateText,
        getAchievementText = GetFullAchievementText,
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

    for statusIndex = 1, FULL_STATUS_CONTROL_COUNT do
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
        hud.loading:SetText(NProgress.L("features.progress_dungeons.loading_dungeon_data_d46aed6"))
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

    local opacity = GetGroupSettings(hud.group).backgroundOpacity / 100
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

    local settings = GetGroupSettings(hud.group)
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
    hud.control = WINDOW_MANAGER:CreateTopLevelWindow("NProgressProgressDungeons_" .. groupKey)
    hud.control:SetHidden(true)
    MoveControlAbove(hud.control, DRAW_LEVEL)
    hud.UpdateDirectionalInput = function(_, elapsedSeconds)
        UpdateHudScroll(hud, elapsedSeconds or 0)
    end

    hud.background = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    hud.background:SetAnchorFill(hud.control)
    MoveControlAbove(hud.background, DRAW_LEVEL)

    hud.headerMask = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    hud.headerMask:SetCenterColor(0, 0, 0, 0)
    hud.headerMask:SetEdgeColor(0, 0, 0, 0)
    MoveControlAbove(hud.headerMask, DRAW_LEVEL + 6)

    hud.footerMask = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    hud.footerMask:SetCenterColor(0, 0, 0, 0)
    hud.footerMask:SetEdgeColor(0, 0, 0, 0)
    MoveControlAbove(hud.footerMask, DRAW_LEVEL + 6)

    hud.watermarkClip = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_CONTROL)
    if hud.watermarkClip.SetAutoRectClipChildren then
        hud.watermarkClip:SetAutoRectClipChildren(true)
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
    if hud.footerCounterClip.SetAutoRectClipChildren then
        hud.footerCounterClip:SetAutoRectClipChildren(true)
    end
    MoveControlAbove(hud.footerCounterClip, DRAW_LEVEL + 8)
    hud.footerDivider = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_TEXTURE)
    hud.footerDivider:SetColor(0.72, 0.86, 1, 0.38)
    MoveControlAbove(hud.footerDivider, DRAW_LEVEL + 8)
    hud.empty = CreateLabel(hud.control, -3, { 1, 1, 1, 0.8 }, TEXT_ALIGN_CENTER)
    hud.empty:SetText(NProgress.L("features.progress_dungeons.no_dungeon_data_is_available_b1e357f"))
    hud.empty:SetHidden(true)
    MoveControlAbove(hud.empty, DRAW_LEVEL + 8)

    hud.loading = CreateLabel(hud.control, -3, { 1, 1, 1, 0.86 }, TEXT_ALIGN_CENTER)
    hud.loading:SetText(NProgress.L("features.progress_dungeons.loading_dungeon_data_d46aed6"))
    hud.loading:SetHidden(true)
    MoveControlAbove(hud.loading, DRAW_LEVEL + 8)

    huds[groupKey] = hud
    return hud
end

local function ShowLoadingHud(groupKey)
    if not ShouldShow() or not ShouldShowGroup(groupKey) then
        HideHud(huds[groupKey])
        return
    end

    activeFontGroupKey = groupKey

    local hud = EnsureHud(groupKey)
    if not hud then
        return
    end

    local settings = GetGroupSettings(groupKey)
    local layout = GetLayoutMetrics({}, settings.detailLevel, {}, {}, groupKey)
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

local function BuildWatermarkTextBlock(text, targetWidth, targetHeight)
    local segment = tostring(text or "")
    if segment == "" then
        return ""
    end

    local segmentWidth = math.max(NProgress.ProgressLayout.TextWidth(ResolveWatermarkFont(), segment), 1)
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

    local settings = GetGroupSettings(hud.group)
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

local function BuildFooterCounters(rows)
    local normalComplete = 0
    local vetComplete = 0
    local hardModeComplete = 0
    local hardModeCounters = {
        hm1 = { label = NProgress.L("features.progress_dungeons.hm1_b2c1378"), complete = 0, total = 0 },
        hm2 = { label = NProgress.L("features.progress_dungeons.hm2_ce5b4ae"), complete = 0, total = 0 },
    }
    local speedComplete = 0
    local noDeathComplete = 0
    local triComplete = 0
    local triTotal = 0
    local extraComplete = 0
    local extraTotal = 0

    for _, row in ipairs(rows) do
        if row.statuses.normal and row.statuses.normal.completed then
            normalComplete = normalComplete + 1
        end
        if row.statuses.vet and row.statuses.vet.completed then
            vetComplete = vetComplete + 1
        end
        if row.statuses.hm and row.statuses.hm.completed then
            hardModeComplete = hardModeComplete + 1
        end
        if row.statuses.hm1 and row.statuses.hm1.id then
            hardModeCounters.hm1.total = hardModeCounters.hm1.total + 1
            if row.statuses.hm1.completed then
                hardModeCounters.hm1.complete = hardModeCounters.hm1.complete + 1
            end
        end
        if row.statuses.hm2 and row.statuses.hm2.id then
            hardModeCounters.hm2.total = hardModeCounters.hm2.total + 1
            if row.statuses.hm2.completed then
                hardModeCounters.hm2.complete = hardModeCounters.hm2.complete + 1
            end
        end
        if row.statuses.sr and row.statuses.sr.completed then
            speedComplete = speedComplete + 1
        end
        if row.statuses.nd and row.statuses.nd.completed then
            noDeathComplete = noDeathComplete + 1
        end
        if row.statuses.tri and row.statuses.tri.id then
            triTotal = triTotal + 1
            if row.statuses.tri.completed then
                triComplete = triComplete + 1
            end
        end
        extraComplete = extraComplete + row.statuses.extra.complete
        extraTotal = extraTotal + row.statuses.extra.total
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

    local counters = {
        FormatCounter("N", normalComplete, #rows),
        FormatCounter("V", vetComplete, #rows),
        FormatCounter("HM", hardModeComplete, #rows),
    }

    if hardModeCounters.hm1.total > 0 then
        counters[#counters + 1] = FormatCounter(hardModeCounters.hm1.label, hardModeCounters.hm1.complete, hardModeCounters.hm1.total)
    end
    if hardModeCounters.hm2.total > 0 then
        counters[#counters + 1] = FormatCounter(hardModeCounters.hm2.label, hardModeCounters.hm2.complete, hardModeCounters.hm2.total)
    end

    counters[#counters + 1] = FormatCounter("SR", speedComplete, #rows)
    counters[#counters + 1] = FormatCounter("ND", noDeathComplete, #rows)
    if triTotal > 0 then
        counters[#counters + 1] = FormatCounter("TRI", triComplete, triTotal)
    end
    counters[#counters + 1] = extraTotal > 0 and FormatCounter("E", extraComplete, extraTotal) or FormatUnavailableCounter("E")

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

local function ApplyFullRowFrame(rowControl, renderRow, index, y, layout)
    ResetFullRowControl(rowControl, false)
    local height = renderRow.height
    rowControl.logicalIndex = index
    rowControl.viewportY = y
    rowControl.container:ClearAnchors()
    rowControl.container:SetDimensions(layout.columnWidth, height)
    rowControl.container:SetAnchor(TOPLEFT, rowControl.parent, TOPLEFT, 0, y)
    rowControl.container:SetHidden(false)
    rowControl.content:ClearAnchors()
    rowControl.content:SetDimensions(layout.columnWidth, height - HUD_PADDING)
    rowControl.content:SetAnchor(TOPLEFT, rowControl.container, TOPLEFT, 0, HUD_PADDING)
    rowControl.content:SetHidden(false)
end

local function ApplyFullDungeonRow(rowControl, renderRow, index, y, layout, visibleTrackedTypes)
    ApplyFullRowFrame(rowControl, renderRow, index, y, layout)
    local row = renderRow.row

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
        local prefix = "|cb8dbff" .. trackedType.label .. ":|r"

        label:SetFont(statusFont)
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:ClearAnchors()
        local statusY = layout.statusY + cell.y
        label:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, cell.x, statusY)
        local width = cell.width
        if status and status.unavailable then
            label:SetColor(0.72, 0.72, 0.68, 0.9)
            label:SetText(prefix .. " -")
        else
            local dateText, hasDate = GetAdvancedDateText(status)
            label:SetColor(1, 1, 1, 1)
            label:SetText(hasDate and (prefix .. " |c33f05a" .. dateText .. "|r") or prefix)
            if not hasDate then
                width = cell.iconLabelWidth
                AnchorCompletionIcon(icon, rowControl.content, cell.x + cell.iconOffset, cell.height, false, statusY)
            end
        end
        label:SetDimensions(width, cell.height)
        label:SetHidden(false)
    end
end

local function ApplyFullAchievementRow(rowControl, renderRow, index, y, layout)
    ApplyFullRowFrame(rowControl, renderRow, index, y, layout)
    local lineHeight = layout.rowHeight
    local iconX = renderRow.iconX
    local textX = renderRow.textX

    rowControl.icons[1]:ClearAnchors()
    rowControl.icons[1]:SetTexture(BULLET_TEXTURE)
    rowControl.icons[1]:SetDimensions(EXTRA_BULLET_SIZE, EXTRA_BULLET_SIZE)
    rowControl.icons[1]:SetColor(0.72, 0.86, 1, 0.9)
    rowControl.icons[1]:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, iconX - EXTRA_BULLET_SIZE - EXTRA_BULLET_GAP, (lineHeight - EXTRA_BULLET_SIZE) / 2)
    rowControl.icons[1]:SetHidden(false)

    if not renderRow.completed then
        AnchorCompletionIcon(rowControl.icons[2], rowControl.content, iconX, lineHeight, false)
    end

    rowControl.text:SetFont(ResolveFont(-6))
    rowControl.text:SetColor(1, 1, 1, 0.82)
    rowControl.text:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    rowControl.text:SetVerticalAlignment(TEXT_ALIGN_TOP)
    rowControl.text:SetText(renderRow.text)
    rowControl.text:ClearAnchors()
    rowControl.text:SetDimensions(math.max(layout.columnWidth - textX, 1), renderRow.height - HUD_PADDING)
    rowControl.text:SetAnchor(TOPLEFT, rowControl.content, TOPLEFT, textX, 0)
    rowControl.text:SetHidden(false)
end

RenderVisibleFullRows = function(hud)
    if not hud or not hud.fullVirtualRenderRows or not hud.fullVirtualLayout then
        return
    end

    activeFontGroupKey = hud.group or GROUP_BASE

    local ProgressLayout = NProgress.ProgressLayout
    local renderRows = hud.fullVirtualRenderRows
    local layout = hud.fullVirtualLayout
    local visibleTrackedTypes = hud.fullVirtualVisibleTrackedTypes or {}
    local generation = hud.fullVirtualGeneration
    local scrollTop = tonumber(hud.scrollOffset) or 0
    local scrollBottom = scrollTop + layout.tableViewportHeight
    local totalRows = #renderRows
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
                ApplyFullDungeonRow(rowControl, renderRow, renderIndex, viewportY, layout, visibleTrackedTypes)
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
        -- Tall wrapped rows depend on native viewport clipping to stay reachable.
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
                        AnchorCompletionIcon(icon, rowControl.container, cell.x + (cell.width - STATUS_ICON_SIZE) / 2, cell.height, completed, statusY)
                    end
                end
            end
        end
    end
end

local function RenderHud(groupKey, generation)
    if not ShouldShow() or not ShouldShowGroup(groupKey) then
        HideHud(huds[groupKey])
        return
    end

    activeFontGroupKey = groupKey

    local hud = EnsureHud(groupKey)
    if not hud then
        return
    end

    local settings = GetGroupSettings(groupKey)
    local detailLevel = settings.detailLevel
    local rows = dungeonRowsByDetailLevel[detailLevel]
    local renderRows = BuildRenderableRows(rows, detailLevel)
    local visibleTrackedTypes = GetVisibleTrackedTypes(rows, detailLevel)
    local layout = GetLayoutMetrics(renderRows, detailLevel, rows, visibleTrackedTypes, groupKey)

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

    hud.renderGeneration = generation
    hud.content:SetDimensions(layout.contentWidth, layout.tableContentHeight)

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

local function HideAllHuds()
    HideHud(huds[GROUP_BASE])
    HideHud(huds[GROUP_DLC])
end

Refresh = function()
    refreshGeneration = refreshGeneration + 1
    local generation = refreshGeneration
    if not ShouldShow() then
        if huds[GROUP_BASE] or huds[GROUP_DLC] then
            HideAllHuds()
        end
        return
    end

    local groupKey = settingsPanelGroup
    local detailLevel = GetGroupSettings(groupKey).detailLevel
    local inactiveGroupKey = groupKey == GROUP_BASE and GROUP_DLC or GROUP_BASE
    HideHud(huds[inactiveGroupKey])

    local function RenderWithRows(renderGeneration)
        if renderGeneration ~= refreshGeneration or settingsPanelGroup ~= groupKey then
            return
        end

        RenderHud(groupKey, renderGeneration)
    end

    if dungeonRowsByDetailLevel[detailLevel] then
        RenderWithRows(generation)
    else
        if zo_callLater then
            if huds[groupKey] then
                huds[groupKey].hasRenderedContent = false
            end
            ShowLoadingHud(groupKey)
            BuildDungeonRowsAsync(groupKey, detailLevel, generation, RenderWithRows)
        else
            dungeonRowsByDetailLevel[detailLevel] = BuildDungeonRows(groupKey, detailLevel)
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

function ProgressDungeons.InitializeSavedVariables()
    savedVariables = NProgress.Settings.NewAccountWide(defaults)
    GetSettings()
end

function ProgressDungeons.Initialize()
    if initialized then
        return
    end

    initialized = true
end

function ProgressDungeons.SetSettingsPanelVisible(groupKey)
    if groupKey ~= GROUP_BASE and groupKey ~= GROUP_DLC then
        groupKey = nil
    end

    if settingsPanelGroup == groupKey then
        return
    end

    settingsPanelGroup = groupKey
    dungeonRowsByDetailLevel = {}
    if not ShouldShow() then
        UnregisterEvents()
        refreshGeneration = refreshGeneration + 1
        HideAllHuds()
        fontStringCache = {}
    else
        RegisterEvents()
        Refresh()
    end
end

function ProgressDungeons.GetBaseGroupKey() return GROUP_BASE end
function ProgressDungeons.GetDlcGroupKey() return GROUP_DLC end

function ProgressDungeons.GetBaseDungeonsDetailLevel() return GetSettings().baseDetailLevel end
function ProgressDungeons.SetBaseDungeonsDetailLevel(value) GetSettings().baseDetailLevel = value; Refresh() end
function ProgressDungeons.GetDlcDungeonsDetailLevel() return GetSettings().dlcDetailLevel end
function ProgressDungeons.SetDlcDungeonsDetailLevel(value) GetSettings().dlcDetailLevel = value; Refresh() end
function ProgressDungeons.GetDungeonsDetailLevelChoices() local choices = {}; for index, value in ipairs(DETAIL_LEVELS) do choices[index] = value.key end return choices end
function ProgressDungeons.GetDungeonsDetailLevelChoiceNames() local names = {}; for index, value in ipairs(DETAIL_LEVELS) do names[index] = value.name end return names end

function ProgressDungeons.GetBaseDungeonsShowWatermark() return GetSettings().baseShowWatermark end
function ProgressDungeons.GetBaseDungeonsShowWatermarkDefault() return defaults.progress.dungeons.baseShowWatermark end
function ProgressDungeons.SetBaseDungeonsShowWatermark(value) GetSettings().baseShowWatermark = value == true; Refresh() end
function ProgressDungeons.GetDlcDungeonsShowWatermark() return GetSettings().dlcShowWatermark end
function ProgressDungeons.GetDlcDungeonsShowWatermarkDefault() return defaults.progress.dungeons.dlcShowWatermark end
function ProgressDungeons.SetDlcDungeonsShowWatermark(value) GetSettings().dlcShowWatermark = value == true; Refresh() end

local function SetWatermarkOpacity(group, value)
    local opacity = Clamp(Round(value), 0, 100)
    GetSettings()[group .. "WatermarkOpacity"] = opacity
    local hud = huds[group]
    if hud and hud.watermark then
        hud.watermark:SetAlpha(opacity / 100)
    end
end

function ProgressDungeons.GetBaseDungeonsWatermarkOpacity() return GetSettings().baseWatermarkOpacity end
function ProgressDungeons.SetBaseDungeonsWatermarkOpacity(value) SetWatermarkOpacity(GROUP_BASE, value) end
function ProgressDungeons.GetDlcDungeonsWatermarkOpacity() return GetSettings().dlcWatermarkOpacity end
function ProgressDungeons.SetDlcDungeonsWatermarkOpacity(value) SetWatermarkOpacity(GROUP_DLC, value) end

function ProgressDungeons.GetBaseDungeonsHorizontalPosition() return GetSettings().baseHorizontalPosition end
function ProgressDungeons.SetBaseDungeonsHorizontalPosition(value) GetSettings().baseHorizontalPosition = Clamp(value, 0, 100); ApplyHudPosition(huds[GROUP_BASE]) end
function ProgressDungeons.GetBaseDungeonsVerticalPosition() return GetSettings().baseVerticalPosition end
function ProgressDungeons.SetBaseDungeonsVerticalPosition(value) GetSettings().baseVerticalPosition = Clamp(value, 0, 100); ApplyHudPosition(huds[GROUP_BASE]) end
function ProgressDungeons.GetDlcDungeonsHorizontalPosition() return GetSettings().dlcHorizontalPosition end
function ProgressDungeons.SetDlcDungeonsHorizontalPosition(value) GetSettings().dlcHorizontalPosition = Clamp(value, 0, 100); ApplyHudPosition(huds[GROUP_DLC]) end
function ProgressDungeons.GetDlcDungeonsVerticalPosition() return GetSettings().dlcVerticalPosition end
function ProgressDungeons.SetDlcDungeonsVerticalPosition(value) GetSettings().dlcVerticalPosition = Clamp(value, 0, 100); ApplyHudPosition(huds[GROUP_DLC]) end

function ProgressDungeons.GetDungeonsFontChoices() return NProgress.Util.GetFontChoices() end
function ProgressDungeons.GetDungeonsFontChoiceNames() return NProgress.Util.GetFontChoiceNames() end
function ProgressDungeons.GetBaseDungeonsFont() return GetSettings().baseFont end
function ProgressDungeons.SetBaseDungeonsFont(value) if not NProgress.Util.IsFontChoice(value) then value = NProgress.Util.GetDefaultFont() end; GetSettings().baseFont = value; fontStringCache = {}; Refresh() end
function ProgressDungeons.GetDlcDungeonsFont() return GetSettings().dlcFont end
function ProgressDungeons.SetDlcDungeonsFont(value) if not NProgress.Util.IsFontChoice(value) then value = NProgress.Util.GetDefaultFont() end; GetSettings().dlcFont = value; fontStringCache = {}; Refresh() end
function ProgressDungeons.GetBaseDungeonsFontSize() return GetSettings().baseFontSize end
function ProgressDungeons.SetBaseDungeonsFontSize(value) GetSettings().baseFontSize = Clamp(Round(value), FONT_SIZE_MIN, FONT_SIZE_MAX); fontStringCache = {}; Refresh() end
function ProgressDungeons.GetDlcDungeonsFontSize() return GetSettings().dlcFontSize end
function ProgressDungeons.SetDlcDungeonsFontSize(value) GetSettings().dlcFontSize = Clamp(Round(value), FONT_SIZE_MIN, FONT_SIZE_MAX); fontStringCache = {}; Refresh() end
function ProgressDungeons.GetDungeonsFontSizeMin() return FONT_SIZE_MIN end
function ProgressDungeons.GetDungeonsFontSizeMax() return FONT_SIZE_MAX end
function ProgressDungeons.GetBaseDungeonsBackgroundOpacity() return GetSettings().baseBackgroundOpacity end
function ProgressDungeons.GetBaseDungeonsBackgroundOpacityDefault() return defaults.progress.dungeons.baseBackgroundOpacity end
function ProgressDungeons.SetBaseDungeonsBackgroundOpacity(value) GetSettings().baseBackgroundOpacity = Clamp(Round(value), BACKGROUND_OPACITY_MIN, BACKGROUND_OPACITY_MAX); ApplyHudBackground(huds[GROUP_BASE]) end
function ProgressDungeons.GetDlcDungeonsBackgroundOpacity() return GetSettings().dlcBackgroundOpacity end
function ProgressDungeons.GetDlcDungeonsBackgroundOpacityDefault() return defaults.progress.dungeons.dlcBackgroundOpacity end
function ProgressDungeons.SetDlcDungeonsBackgroundOpacity(value) GetSettings().dlcBackgroundOpacity = Clamp(Round(value), BACKGROUND_OPACITY_MIN, BACKGROUND_OPACITY_MAX); ApplyHudBackground(huds[GROUP_DLC]) end
function ProgressDungeons.GetDungeonsBackgroundOpacityMin() return BACKGROUND_OPACITY_MIN end
function ProgressDungeons.GetDungeonsBackgroundOpacityMax() return BACKGROUND_OPACITY_MAX end

function ProgressDungeons.GetDungeonsDetailLevelLabel() return NProgress.L("features.progress_dungeons.dungeons_detail_level_label") end
function ProgressDungeons.GetDungeonsDetailLevelTooltip() return NProgress.L("features.progress_dungeons.dungeons_detail_level_tooltip") end
function ProgressDungeons.GetDungeonsShowWatermarkLabel() return NProgress.L("features.progress_dungeons.dungeons_show_watermark_label") end
function ProgressDungeons.GetDungeonsShowWatermarkTooltip() return NProgress.L("features.progress_dungeons.dungeons_show_watermark_tooltip") end
function ProgressDungeons.GetDungeonsHorizontalPositionLabel() return NProgress.L("features.progress_dungeons.dungeons_horizontal_position_label") end
function ProgressDungeons.GetBaseDungeonsHorizontalPositionTooltip() return NProgress.L("features.progress_dungeons.base_dungeons_horizontal_position_tooltip") end
function ProgressDungeons.GetDlcDungeonsHorizontalPositionTooltip() return NProgress.L("features.progress_dungeons.dlc_dungeons_horizontal_position_tooltip") end
function ProgressDungeons.GetDungeonsVerticalPositionLabel() return NProgress.L("features.progress_dungeons.dungeons_vertical_position_label") end
function ProgressDungeons.GetBaseDungeonsVerticalPositionTooltip() return NProgress.L("features.progress_dungeons.base_dungeons_vertical_position_tooltip") end
function ProgressDungeons.GetDlcDungeonsVerticalPositionTooltip() return NProgress.L("features.progress_dungeons.dlc_dungeons_vertical_position_tooltip") end
function ProgressDungeons.GetDungeonsFontLabel() return NProgress.L("features.progress_dungeons.dungeons_font_label") end
function ProgressDungeons.GetDungeonsFontTooltip() return NProgress.L("features.progress_dungeons.dungeons_font_tooltip") end
function ProgressDungeons.GetDungeonsFontSizeLabel() return NProgress.L("features.progress_dungeons.dungeons_font_size_label") end
function ProgressDungeons.GetDungeonsFontSizeTooltip() return NProgress.L("features.progress_dungeons.dungeons_font_size_tooltip") end
function ProgressDungeons.GetDungeonsBackgroundOpacityLabel() return NProgress.L("features.progress_dungeons.dungeons_background_opacity_label") end
function ProgressDungeons.GetDungeonsBackgroundOpacityTooltip() return NProgress.L("features.progress_dungeons.dungeons_background_opacity_tooltip") end

NProgress.Features.ProgressDungeons = ProgressDungeons
