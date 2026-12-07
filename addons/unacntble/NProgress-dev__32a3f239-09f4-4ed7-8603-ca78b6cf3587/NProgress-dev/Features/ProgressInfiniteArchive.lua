NProgress = NProgress or {}
NProgress.Features = NProgress.Features or {}

local ProgressInfiniteArchive = {}

local C = {
    EVENT_NAMESPACE = "NProgress_ProgressInfiniteArchive",
    DRAW_LEVEL = 245,
    FONT_SIZE_MIN = 10,
    FONT_SIZE_MAX = NProgress.ProgressLayout.FONT_SIZE_MAX,
    DEFAULT_FONT_SIZE = 21,
    BACKGROUND_OPACITY_MIN = 0,
    BACKGROUND_OPACITY_MAX = 100,
    SCREEN_MARGIN = 24,
    PADDING = 12,
    MIN_HEIGHT = 480,
    MAX_HEIGHT = 980,
    BASIC_HEIGHT_BONUS = 100,
    ROW_GAP = 2,
    RECORD_GAP = 8,
    FOOTER_TOP_GAP = 10,
    FOOTER_LINE_GAP = 2,
    FOOTER_DIVIDER_GAP = 5,
    STATUS_ICON_SIZE = 18,
    SCROLL_DEADZONE = 0.18,
    SCROLL_SPEED = 720,
    RECORD_VALUE_COLOR = "FFD64D",
    CHECKMARK_TEXTURE = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds",
    CROSS_TEXTURE = "EsoUI/Art/Buttons/decline_up.dds",
    DETAIL_BASIC = "basic",
    DETAIL_DATES = "dates",
    DETAIL_FULL = "full",
    GROUP_SOLO = "solo",
    GROUP_DUO = "duo",
}

local COLORS = {
    accent = { 0.72, 0.86, 1 },
    score = { 1, 0.84, 0.30 },
    recordText = { 1, 1, 1 },
    complete = { 0.20, 0.95, 0.35 },
    incomplete = { 1, 0.22, 0.22 },
    text = { 1, 1, 1, 0.92 },
    textMuted = { 0.72, 0.72, 0.68, 0.90 },
    divider = { 0.72, 0.86, 1 },
}

local DETAIL_LEVELS = {
    { key = C.DETAIL_BASIC, name = NProgress.L("common.detail.basic") },
    { key = C.DETAIL_DATES, name = NProgress.L("common.detail.dates") },
    { key = C.DETAIL_FULL, name = NProgress.L("common.detail.full") },
}
NProgress.Lexicon.RegisterTableField(DETAIL_LEVELS, "name", { "common.detail.basic", "common.detail.dates", "common.detail.full" })

local defaults = {
    progress = {
        infiniteArchive = {
            detailLevel = C.DETAIL_BASIC,
            showWatermark = false,
            watermarkOpacity = 10,
            horizontalPosition = 50,
            verticalPosition = 18,
            font = NProgress.Util.GetDefaultFont(),
            fontSize = C.DEFAULT_FONT_SIZE,
            backgroundOpacity = 90,
            scrollRatio = 0,
        },
    },
}

local savedVariables
local initialized = false
local displayEventsRegistered = false
local settingsPanelVisible = false
local hud
local achievementEntries = {}
local achievementIds = {}
local achievementRows = {}
local achievementsDirty = true
local pendingAchievementRefresh
local fontStringCache = {}
local Refresh
local ApplyPosition
local RefreshInputActivation
local RegisterDisplayEvents

local Clamp = NProgress.Util.Clamp
local Round = NProgress.Util.Round
local ProgressLayout = NProgress.ProgressLayout

local function ClearTable(values)
    for key in pairs(values) do
        values[key] = nil
    end
end

local function GetSettings()
    local progress = NProgress.Settings.GetSection(savedVariables, defaults, "progress")
    if type(progress.infiniteArchive) ~= "table" then
        progress.infiniteArchive = {}
    end

    local settings = progress.infiniteArchive
    local archiveDefaults = defaults.progress.infiniteArchive
    NProgress.Settings.Choice(settings, archiveDefaults, "detailLevel", {
        [C.DETAIL_BASIC] = true,
        [C.DETAIL_DATES] = true,
        [C.DETAIL_FULL] = true,
    })
    NProgress.Settings.Boolean(settings, archiveDefaults, "showWatermark")
    NProgress.Settings.ClampedNumber(settings, archiveDefaults, "watermarkOpacity", 0, 100, true)
    NProgress.Settings.ClampedNumber(settings, archiveDefaults, "horizontalPosition", 0, 100)
    NProgress.Settings.ClampedNumber(settings, archiveDefaults, "verticalPosition", 0, 100)
    NProgress.Settings.ClampedNumber(settings, archiveDefaults, "fontSize", C.FONT_SIZE_MIN, C.FONT_SIZE_MAX, true)
    NProgress.Settings.ClampedNumber(settings, archiveDefaults, "backgroundOpacity", C.BACKGROUND_OPACITY_MIN, C.BACKGROUND_OPACITY_MAX, true)
    settings.scrollRatio = Clamp(tonumber(settings.scrollRatio) or archiveDefaults.scrollRatio, 0, 1)
    if not NProgress.Util.IsFontChoice(settings.font) then
        settings.font = archiveDefaults.font
    end

    return settings
end

local function GetRecord(groupKey)
    local tracking = NProgress.Features.CombatInfiniteArchive
    if not tracking or not tracking.GetRecord then return {} end
    return tracking.GetRecord(groupKey)
end

local function GetFont(offset)
    local settings = GetSettings()
    local size = Clamp(settings.fontSize + (offset or 0), C.FONT_SIZE_MIN, C.FONT_SIZE_MAX + 8)
    local key = tostring(settings.font) .. "|" .. tostring(size)
    if not fontStringCache[key] then
        fontStringCache[key] = NProgress.Util.CreateFontString(settings.font, size, "ZoFontGamepad18")
    end
    return fontStringCache[key]
end

local function MoveAbove(control, level)
    if control.SetDrawTier and DT_HIGH then control:SetDrawTier(DT_HIGH) end
    if control.SetDrawLayer and DL_CONTROLS then control:SetDrawLayer(DL_CONTROLS) end
    if control.SetDrawLevel then control:SetDrawLevel(level or C.DRAW_LEVEL) end
end

local function SetColor(control, color, alpha)
    control:SetColor(color[1], color[2], color[3], alpha or color[4] or 1)
end

local function CreateLabel(parent, fontOffset, color, alignment)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(GetFont(fontOffset))
    SetColor(label, color or COLORS.text)
    label:SetHorizontalAlignment(alignment or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    if label.SetWrapMode and TEXT_WRAP_MODE_TRUNCATE then label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE) end
    MoveAbove(label, C.DRAW_LEVEL + 5)
    return label
end

local function NormalizeText(value)
    local text = tostring(value or "")
    if zo_strformat then
        text = zo_strformat("<<1>>", text)
    end
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    if zo_strlower then
        return zo_strlower(text)
    end
    return string.lower(text)
end

local function FormatAchievementName(value)
    if zo_strformat then
        return zo_strformat("<<1>>", value or "")
    end
    return tostring(value or "")
end

local function FormatDate(value)
    if value == nil or value == "" or value == 0 then
        return "-"
    end

    local text = tostring(value)
    local year, month, day = string.match(text, "^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$")
    if year and month and day then
        return string.format("%04d-%02d-%02d", tonumber(year), tonumber(month), tonumber(day))
    end
    month, day, year = string.match(text, "^(%d%d?)/(%d%d?)/(%d%d%d%d)$")
    if year and month and day then
        return string.format("%04d-%02d-%02d", tonumber(year), tonumber(month), tonumber(day))
    end
    return text
end

local function AddAchievementEntry(categoryName, achievementId)
    if not achievementId or achievementId <= 0 or achievementIds[achievementId] then
        return
    end

    local name, description, _, icon, completed, date = GetAchievementInfo(achievementId)
    achievementIds[achievementId] = true
    achievementEntries[#achievementEntries + 1] = {
        achievementId = achievementId,
        categoryName = categoryName,
        name = FormatAchievementName(name),
        description = tostring(description or ""),
        icon = icon,
        completed = completed == true or (IsAchievementComplete and IsAchievementComplete(achievementId) == true),
        date = date,
    }
end

local function AddAchievementGroup(topLevelIndex, subcategoryIndex, categoryName, count)
    if (tonumber(count) or 0) <= 0 then
        return
    end

    achievementEntries[#achievementEntries + 1] = {
        isHeader = true,
        name = categoryName,
    }

    for achievementIndex = 1, count do
        local achievementId = GetAchievementId(topLevelIndex, subcategoryIndex, achievementIndex)
        AddAchievementEntry(categoryName, achievementId)
    end
end

local function BuildAchievementEntries()
    ClearTable(achievementEntries)
    ClearTable(achievementIds)

    if not GetNumAchievementCategories or not GetAchievementCategoryInfo or not GetAchievementId then
        return
    end

    local targetName = GetString and SI_ENDLESS_DUNGEON_HUD_TRACKER_TITLE and GetString(SI_ENDLESS_DUNGEON_HUD_TRACKER_TITLE) or NProgress.L("features.progress_infinite_archive.infinite_archive")
    local normalizedTargetName = NormalizeText(targetName)

    for topLevelIndex = 1, GetNumAchievementCategories() do
        local categoryName, numSubcategories, numAchievements = GetAchievementCategoryInfo(topLevelIndex)
        if NormalizeText(categoryName) == normalizedTargetName then
            local generalName = GetString and SI_JOURNAL_PROGRESS_CATEGORY_GENERAL and GetString(SI_JOURNAL_PROGRESS_CATEGORY_GENERAL) or NProgress.L("common.general")
            AddAchievementGroup(topLevelIndex, nil, generalName, numAchievements)

            for subcategoryIndex = 1, numSubcategories do
                local subcategoryName, subcategoryAchievementCount = GetAchievementSubCategoryInfo(topLevelIndex, subcategoryIndex)
                AddAchievementGroup(topLevelIndex, subcategoryIndex, FormatAchievementName(subcategoryName), subcategoryAchievementCount)
            end
            break
        end
    end
end

local function BuildAchievementRows(columnCount)
    ClearTable(achievementRows)
    local pendingAchievements
    columnCount = math.max(tonumber(columnCount) or 2, 1)

    for _, entry in ipairs(achievementEntries) do
        if entry.isHeader then
            pendingAchievements = nil
            achievementRows[#achievementRows + 1] = entry
        else
            if not pendingAchievements or #pendingAchievements >= columnCount then
                pendingAchievements = {}
                achievementRows[#achievementRows + 1] = { achievements = pendingAchievements }
            end
            pendingAchievements[#pendingAchievements + 1] = entry
        end
    end
end

local function FormatRecordValue(value)
    value = tonumber(value)
    if not value or value <= 0 then
        return "-"
    end
    return tostring(value)
end

local function FormatScore(record)
    local score = tonumber(record and record.score)
    if not score or score <= 0 then
        return "-"
    end
    score = math.floor(score)
    if ZO_CommaDelimitNumber then
        return ZO_CommaDelimitNumber(score)
    end
    return tostring(score)
end

local function FormatRecordProgress(record)
    return NProgress.L(
        "features.progress_infinite_archive.best_progress",
        C.RECORD_VALUE_COLOR,
        FormatRecordValue(record.arc),
        FormatRecordValue(record.cycle),
        FormatRecordValue(record.stage)
    )
end

local function GetScreenDimensions()
    local width = GetScreenWidth and GetScreenWidth() or nil
    local height = GetScreenHeight and GetScreenHeight() or nil
    if (not width or width <= 0) and GuiRoot and GuiRoot.GetDimensions then
        width, height = GuiRoot:GetDimensions()
    end
    return tonumber(width) or 1920, tonumber(height) or 1080
end

local function CreateAchievementCell(parent)
    local cell = { parent = parent }
    cell.name = CreateLabel(parent, -3, COLORS.text)
    MoveAbove(cell.name, C.DRAW_LEVEL + 10)
    cell.icon = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    cell.icon:SetDimensions(C.STATUS_ICON_SIZE, C.STATUS_ICON_SIZE)
    MoveAbove(cell.icon, C.DRAW_LEVEL + 10)
    return cell
end

local function CreateRow(isHeader)
    local row = { isHeader = isHeader }
    row.control = WINDOW_MANAGER:CreateControl(nil, hud.content, CT_CONTROL)
    MoveAbove(row.control, C.DRAW_LEVEL + 9)
    if isHeader then
        row.header = CreateLabel(row.control, -2, COLORS.accent)
        MoveAbove(row.header, C.DRAW_LEVEL + 10)
        row.headerDivider = WINDOW_MANAGER:CreateControl(nil, row.control, CT_TEXTURE)
        SetColor(row.headerDivider, COLORS.divider, 0.30)
        MoveAbove(row.headerDivider, C.DRAW_LEVEL + 9)
    else
        row.cells = {}
    end
    return row
end

local function CreateRecordDisplay(parent)
    local display = {}
    display.control = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    MoveAbove(display.control, C.DRAW_LEVEL + 8)
    display.mode = CreateLabel(display.control, -1, COLORS.accent)
    display.score = CreateLabel(display.control, 1, COLORS.score)
    display.progress = CreateLabel(display.control, -3, COLORS.recordText)
    MoveAbove(display.mode, C.DRAW_LEVEL + 10)
    MoveAbove(display.score, C.DRAW_LEVEL + 10)
    MoveAbove(display.progress, C.DRAW_LEVEL + 10)
    display.line = WINDOW_MANAGER:CreateControl(nil, display.control, CT_TEXTURE)
    SetColor(display.line, COLORS.score, 0.55)
    MoveAbove(display.line, C.DRAW_LEVEL + 9)
    return display
end

local function EnsureHud()
    if hud or not WINDOW_MANAGER or not GuiRoot then return hud end

    hud = { visibleRows = {}, freeHeaders = {}, freeRows = {}, scrollOffset = 0, maxScrollOffset = 0 }
    hud.control = WINDOW_MANAGER:CreateTopLevelWindow("NProgressProgressInfiniteArchive")
    hud.control:SetHidden(true)
    MoveAbove(hud.control, C.DRAW_LEVEL)
    hud.UpdateDirectionalInput = function(_, elapsedSeconds)
        ProgressInfiniteArchive.UpdateDirectionalInput(elapsedSeconds or 0)
    end

    hud.background = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    hud.background:SetAnchorFill(hud.control)
    MoveAbove(hud.background, C.DRAW_LEVEL)
    hud.headerMask = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    MoveAbove(hud.headerMask, C.DRAW_LEVEL + 7)
    hud.footerMask = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_BACKDROP)
    MoveAbove(hud.footerMask, C.DRAW_LEVEL + 7)

    hud.watermarkClip = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_CONTROL)
    if hud.watermarkClip.SetAutoRectClipChildren then hud.watermarkClip:SetAutoRectClipChildren(true) end
    MoveAbove(hud.watermarkClip, C.DRAW_LEVEL + 8)
    hud.watermark = CreateLabel(hud.watermarkClip, 8, { 1, 1, 1 }, TEXT_ALIGN_CENTER)
    hud.watermark:SetVerticalAlignment(TEXT_ALIGN_TOP)
    MoveAbove(hud.watermark, C.DRAW_LEVEL + 8)

    hud.title = CreateLabel(hud.control, 5, COLORS.accent)
    MoveAbove(hud.title, C.DRAW_LEVEL + 9)
    hud.soloRecord = CreateRecordDisplay(hud.control)
    hud.duoRecord = CreateRecordDisplay(hud.control)

    hud.viewport = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_CONTROL)
    if hud.viewport.SetAutoRectClipChildren then hud.viewport:SetAutoRectClipChildren(true) end
    MoveAbove(hud.viewport, C.DRAW_LEVEL + 1)
    hud.content = WINDOW_MANAGER:CreateControl(nil, hud.viewport, CT_CONTROL)
    MoveAbove(hud.content, C.DRAW_LEVEL + 1)
    hud.empty = CreateLabel(hud.viewport, -2, COLORS.textMuted, TEXT_ALIGN_CENTER)
    hud.empty:SetText(NProgress.L("features.progress_infinite_archive.no_infinite_archive_achievement_data_is_available_6fa483f"))
    MoveAbove(hud.empty, C.DRAW_LEVEL + 10)

    hud.footerDivider = WINDOW_MANAGER:CreateControl(nil, hud.control, CT_TEXTURE)
    SetColor(hud.footerDivider, COLORS.divider, 0.38)
    MoveAbove(hud.footerDivider, C.DRAW_LEVEL + 9)
    hud.footerSummary = CreateLabel(hud.control, -5, COLORS.text, TEXT_ALIGN_CENTER)
    MoveAbove(hud.footerSummary, C.DRAW_LEVEL + 9)
    hud.footer = CreateLabel(hud.control, -5, COLORS.textMuted, TEXT_ALIGN_CENTER)
    MoveAbove(hud.footer, C.DRAW_LEVEL + 9)
    return hud
end

local function GetHeaderTimestamp()
    if GetTimeStamp and os and os.date then
        local time = os.date("*t", GetTimeStamp())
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

local function GetWatermarkText()
    local playerId = GetDisplayName and GetDisplayName() or ""
    if playerId == "" and GetUnitDisplayName then playerId = GetUnitDisplayName("player") or "" end
    if playerId ~= "" and string.sub(playerId, 1, 1) ~= "@" then playerId = "@" .. playerId end
    local platformServer = string.format("%s %s", NProgress.Util.GetConsolePlatform(), NProgress.Util.GetMegaserverName())
    if playerId == "" then return string.format("%s · %s", platformServer, GetHeaderTimestamp()) end
    return string.format("%s · %s · %s", playerId, platformServer, GetHeaderTimestamp())
end

local function GetRecordText(group)
    local record = GetRecord(group)
    return {
        mode = NProgress.Util.GetArchiveGroupName(group),
        score = NProgress.L("features.progress_infinite_archive.best_score", FormatScore(record)),
        progress = FormatRecordProgress(record),
    }
end

local function GetRecordLayout(record, width, fontSize)
    local summaryFont = GetFont(1)
    local minimumLineHeight = fontSize + 6
    record.modeHeight = ProgressLayout.TextHeight(GetFont(-1), record.mode, width, fontSize + 8)
    local scoreWidth = ProgressLayout.TextWidth(summaryFont, record.score)
    local progressWidth = ProgressLayout.TextWidth(summaryFont, record.progress)
    local inline = scoreWidth + C.RECORD_GAP + progressWidth <= width
    record.scoreWidth = inline and scoreWidth or width
    record.progressX = inline and (record.scoreWidth + C.RECORD_GAP) or 0
    record.progressWidth = width - record.progressX
    record.scoreHeight = ProgressLayout.TextHeight(summaryFont, record.score, record.scoreWidth, minimumLineHeight)
    record.progressHeight = ProgressLayout.TextHeight(summaryFont, record.progress, record.progressWidth, minimumLineHeight)
    record.progressY = record.modeHeight + (inline and 0 or record.scoreHeight)
    return math.max(record.modeHeight + record.scoreHeight, record.progressY + record.progressHeight) + 2
end

local function GetLayout(settings, achievementCount, completedCount)
    local screenWidth, screenHeight = GetScreenDimensions()
    local availableWidth = ProgressLayout.GetMaxWidth(screenWidth)
    local padding = math.min(C.PADDING, math.floor((availableWidth - 1) / 2))
    local availableInnerWidth = availableWidth - padding * 2
    local basic = settings.detailLevel == C.DETAIL_BASIC
    local full = settings.detailLevel == C.DETAIL_FULL
    local fontSize = settings.fontSize
    local titleFont, summaryFont, footerFont = GetFont(5), GetFont(1), GetFont(-5)
    local nameFont, detailFont, headerFont = GetFont(-3), GetFont(-6), GetFont(-2)
    local title = NProgress.L("features.progress_infinite_archive.infinite_archive_52c9059")
    local summary = NProgress.L("features.progress_infinite_archive.achievement_summary", completedCount, achievementCount)
    local footer = NProgress.L("features.progress_infinite_archive.footer", GetWatermarkText(),
        NProgress.L("common.version", tostring(NProgress.version or 0)))
    local desiredWidth = math.max(ProgressLayout.TextWidth(titleFont, title),
        ProgressLayout.TextWidth(footerFont, summary), ProgressLayout.TextWidth(footerFont, footer))

    local records = { GetRecordText(C.GROUP_SOLO), GetRecordText(C.GROUP_DUO) }
    local desiredRecordWidth = 0
    for _, record in ipairs(records) do
        desiredRecordWidth = math.max(desiredRecordWidth, ProgressLayout.TextWidth(GetFont(-1), record.mode),
            ProgressLayout.TextWidth(summaryFont, record.score) + C.RECORD_GAP + ProgressLayout.TextWidth(summaryFont, record.progress))
    end
    desiredWidth = math.max(desiredWidth, desiredRecordWidth * 2 + C.RECORD_GAP)

    local desiredNameWidth, desiredDetailWidth = 1, 0
    local desiredStatusWidth = basic and 0 or C.STATUS_ICON_SIZE
    for _, entry in ipairs(achievementEntries) do
        if entry.isHeader then
            entry.heading = (zo_strupper or string.upper)(entry.name)
            desiredWidth = math.max(desiredWidth, ProgressLayout.TextWidth(headerFont, entry.heading))
        else
            desiredNameWidth = math.max(desiredNameWidth, ProgressLayout.TextWidth(nameFont, entry.name))
            entry.status = not basic and entry.completed and FormatDate(entry.date) or nil
            if entry.status then
                desiredStatusWidth = math.max(desiredStatusWidth, ProgressLayout.TextWidth(detailFont, entry.status))
            end
            if full then
                desiredDetailWidth = math.max(desiredDetailWidth, ProgressLayout.TextWidth(detailFont, entry.description))
            end
        end
    end
    if achievementCount == 0 then
        desiredWidth = math.max(desiredWidth, ProgressLayout.TextWidth(headerFont, hud.empty:GetText()))
    end

    local iconSize = math.min(C.STATUS_ICON_SIZE, math.floor(availableInnerWidth / 3))
    local leadingIconWidth = basic and (iconSize + math.min(8, iconSize)) or 0
    local columnGap = ProgressLayout.COLUMN_GAP
    local groupGap = columnGap * 2
    local statusGap = basic and 0 or math.min(columnGap, math.floor(availableInnerWidth / 3))
    local desiredCellWidth = math.max(desiredDetailWidth, leadingIconWidth + desiredNameWidth + statusGap + desiredStatusWidth)
    local columns = basic and 3 or 2
    while columns > 1 and columns * desiredCellWidth + (columns - 1) * groupGap > availableInnerWidth do
        columns = columns - 1
    end
    local groupGaps = (columns - 1) * groupGap
    local contentWidth = math.min(availableInnerWidth, math.max(desiredWidth, columns * desiredCellWidth + groupGaps))
    local cellWidth = (contentWidth - groupGaps) / columns
    local statusWidth = math.min(desiredStatusWidth, math.floor(cellWidth / 3))
    local nameWidth = math.max(cellWidth - leadingIconWidth - statusGap - statusWidth, 1)

    local recordGap = math.min(C.RECORD_GAP, math.floor(contentWidth / 3))
    local recordWidth = math.max((contentWidth - recordGap) / 2, 1)
    local recordHeight = 0
    for _, record in ipairs(records) do
        recordHeight = math.max(recordHeight, GetRecordLayout(record, recordWidth, fontSize))
    end
    local titleHeight = ProgressLayout.TextHeight(titleFont, title, contentWidth, fontSize + 16)
    local footerTextHeight = ProgressLayout.TextHeight(footerFont, footer, contentWidth, fontSize + 4)
    local summaryHeight = ProgressLayout.TextHeight(footerFont, summary, contentWidth, fontSize + 4)
    local footerHeight = C.FOOTER_TOP_GAP + 1 + C.FOOTER_DIVIDER_GAP + footerTextHeight + summaryHeight + C.FOOTER_LINE_GAP
    local contentTop = padding + titleHeight + recordHeight + C.RECORD_GAP + 8
    local safeHeight = math.max(screenHeight - C.SCREEN_MARGIN * 2, 1)
    local basicHeightBonus = basic and C.BASIC_HEIGHT_BONUS or 0
    local height = Clamp(math.floor(screenHeight * 0.84) + basicHeightBonus, math.min(C.MIN_HEIGHT, safeHeight),
        math.min(C.MAX_HEIGHT + basicHeightBonus, safeHeight))
    return {
        width = contentWidth + padding * 2,
        height = height,
        padding = padding,
        contentWidth = contentWidth,
        columns = columns,
        cellWidth = cellWidth,
        groupStride = cellWidth + groupGap,
        iconSize = math.min(iconSize, math.floor(cellWidth / 3)),
        nameWidth = nameWidth,
        leadingIconWidth = leadingIconWidth,
        statusGap = statusGap,
        statusWidth = statusWidth,
        title = title,
        titleHeight = titleHeight,
        records = records,
        recordWidth = recordWidth,
        recordGap = recordGap,
        recordHeight = recordHeight,
        footer = footer,
        footerHeight = footerHeight,
        footerTextHeight = footerTextHeight,
        summary = summary,
        summaryHeight = summaryHeight,
        contentTop = contentTop,
        viewportHeight = math.max(height - contentTop - footerHeight - padding, 1),
        detailLevel = settings.detailLevel,
        fontSize = fontSize,
    }
end

local function RenderWatermark(layout)
    local settings = GetSettings()
    if settings.showWatermark ~= true then
        hud.watermarkClip:SetHidden(true)
        hud.watermark:SetHidden(true)
        return
    end

    local parts = {}
    local segment = GetWatermarkText()
    for index = 1, 160 do parts[index] = segment end
    hud.watermarkClip:ClearAnchors()
    local watermarkHeight = layout.height
    hud.watermarkClip:SetDimensions(layout.width, watermarkHeight)
    hud.watermarkClip:SetAnchor(TOPLEFT, hud.control, TOPLEFT, 0, 0)
    hud.watermarkClip:SetHidden(false)
    hud.watermark:SetFont(GetFont(8))
    hud.watermark:SetAlpha(settings.watermarkOpacity / 100)
    hud.watermark:SetText(table.concat(parts, "   "))
    hud.watermark:ClearAnchors()
    hud.watermark:SetDimensions(layout.width, watermarkHeight)
    hud.watermark:SetAnchor(TOPLEFT, hud.watermarkClip, TOPLEFT, 0, 0)
    hud.watermark:SetHidden(false)
end

local function ApplyCompletionIcon(icon, completed)
    icon:SetTexture(completed and C.CHECKMARK_TEXTURE or C.CROSS_TEXTURE)
    if icon.SetTextureCoords then icon:SetTextureCoords(0, 1, 0, 1) end
    SetColor(icon, completed and COLORS.complete or COLORS.incomplete)
    icon:SetHidden(false)
end

local function HideAchievementCell(cell)
    cell.name:SetHidden(true)
    if cell.status then cell.status:SetHidden(true) end
    cell.icon:SetHidden(true)
    if cell.description then cell.description:SetHidden(true) end
end

local function LayoutAchievementCell(cell, entry, cellIndex, primaryHeight, descriptionHeight, layout)
    local cellX = (cellIndex - 1) * layout.groupStride
    local nameX = cellX + layout.leadingIconWidth
    local statusX = nameX + layout.nameWidth + layout.statusGap

    cell.name:SetFont(GetFont(-3))
    SetColor(cell.name, COLORS.text)
    cell.name:SetText(entry.name or "")
    cell.name:ClearAnchors()
    cell.name:SetDimensions(layout.nameWidth, primaryHeight)
    cell.name:SetAnchor(TOPLEFT, cell.parent, TOPLEFT, nameX, 0)
    cell.name:SetHidden(false)

    cell.icon:ClearAnchors()
    cell.icon:SetDimensions(layout.iconSize, layout.iconSize)

    local basic = layout.detailLevel == C.DETAIL_BASIC
    if not basic and entry.completed then
        cell.icon:SetHidden(true)
        if not cell.status then
            cell.status = CreateLabel(cell.parent, -6, COLORS.complete, TEXT_ALIGN_CENTER)
            MoveAbove(cell.status, C.DRAW_LEVEL + 10)
        end
        cell.status:SetFont(GetFont(-6))
        cell.status:SetText(entry.status)
        cell.status:ClearAnchors()
        cell.status:SetDimensions(layout.statusWidth, primaryHeight)
        cell.status:SetAnchor(TOPLEFT, cell.parent, TOPLEFT, statusX, 0)
        cell.status:SetHidden(false)
    else
        if cell.status then cell.status:SetHidden(true) end
        local iconX = basic and cellX or statusX + math.max((layout.statusWidth - layout.iconSize) / 2, 0)
        cell.icon:SetAnchor(TOPLEFT, cell.parent, TOPLEFT, iconX, (primaryHeight - layout.iconSize) / 2)
        ApplyCompletionIcon(cell.icon, entry.completed)
    end

    if layout.detailLevel == C.DETAIL_FULL and entry.description ~= "" then
        if not cell.description then
            cell.description = CreateLabel(cell.parent, -6, COLORS.textMuted)
            cell.description:SetVerticalAlignment(TEXT_ALIGN_TOP)
            MoveAbove(cell.description, C.DRAW_LEVEL + 10)
        end
        cell.description:SetFont(GetFont(-6))
        SetColor(cell.description, COLORS.textMuted)
        cell.description:SetText(entry.description)
        cell.description:ClearAnchors()
        cell.description:SetDimensions(layout.cellWidth, descriptionHeight)
        cell.description:SetAnchor(TOPLEFT, cell.parent, TOPLEFT, cellX, primaryHeight)
        cell.description:SetHidden(false)
    elseif cell.description then
        cell.description:SetHidden(true)
    end
end

local function MeasureAchievementRow(rowData, y, layout)
    local primaryHeight, descriptionHeight = layout.fontSize + 10, 0
    if rowData.isHeader then
        primaryHeight = ProgressLayout.TextHeight(GetFont(-2), rowData.heading, layout.contentWidth, primaryHeight)
    else
        local nameFont, detailFont = GetFont(-3), GetFont(-6)
        for _, entry in ipairs(rowData.achievements) do
            primaryHeight = math.max(primaryHeight, ProgressLayout.TextHeight(nameFont, entry.name, layout.nameWidth, 0))
            if entry.status then
                primaryHeight = math.max(primaryHeight, ProgressLayout.TextHeight(detailFont, entry.status, layout.statusWidth, 0))
            end
            if layout.detailLevel == C.DETAIL_FULL and entry.description ~= "" then
                descriptionHeight = math.max(descriptionHeight, ProgressLayout.TextHeight(detailFont, entry.description, layout.cellWidth, 0))
            end
        end
    end
    rowData.y = y
    rowData.primaryHeight = primaryHeight
    rowData.descriptionHeight = descriptionHeight
    rowData.height = primaryHeight + descriptionHeight + 2
    return rowData.height
end

local function LayoutAchievementRow(rowControl, rowData, layout)
    local rowHeight = rowData.height
    rowControl.control:ClearAnchors()
    rowControl.control:SetDimensions(layout.contentWidth, rowHeight)
    rowControl.control:SetAnchor(TOPLEFT, hud.content, TOPLEFT, 0, rowData.y)
    rowControl.control:SetHidden(false)

    if rowData.isHeader then
        rowControl.header:SetFont(GetFont(-2))
        SetColor(rowControl.header, COLORS.accent)
        rowControl.header:SetText(rowData.heading)
        rowControl.header:ClearAnchors()
        rowControl.header:SetDimensions(layout.contentWidth, rowHeight)
        rowControl.header:SetAnchor(TOPLEFT, rowControl.control, TOPLEFT, 0, 0)
        rowControl.header:SetHidden(false)
        rowControl.headerDivider:ClearAnchors()
        rowControl.headerDivider:SetDimensions(layout.contentWidth, 1)
        rowControl.headerDivider:SetAnchor(BOTTOMLEFT, rowControl.control, BOTTOMLEFT, 0, 0)
        rowControl.headerDivider:SetHidden(false)
    else
        for cellIndex, entry in ipairs(rowData.achievements) do
            local cell = rowControl.cells[cellIndex]
            if not cell then
                cell = CreateAchievementCell(rowControl.control)
                rowControl.cells[cellIndex] = cell
            end
            LayoutAchievementCell(cell, entry, cellIndex, rowData.primaryHeight, rowData.descriptionHeight, layout)
        end
        for cellIndex = #rowData.achievements + 1, #rowControl.cells do
            HideAchievementCell(rowControl.cells[cellIndex])
        end
    end
end

local function ReleaseRow(index, row)
    row.control:SetHidden(true)
    local pool = row.isHeader and hud.freeHeaders or hud.freeRows
    pool[#pool + 1] = row
    hud.visibleRows[index] = nil
end

local function UpdateVisibleRows()
    local layout = hud.layout
    local scrollTop = hud.scrollOffset
    local scrollBottom = scrollTop + layout.viewportHeight
    local firstIndex = ProgressLayout.FirstVisibleRow(achievementRows, scrollTop)
    for index, row in pairs(hud.visibleRows) do
        if index < firstIndex or achievementRows[index].y >= scrollBottom then
            ReleaseRow(index, row)
        end
    end
    for index = firstIndex, #achievementRows do
        local rowData = achievementRows[index]
        if rowData.y >= scrollBottom then break end
        if not hud.visibleRows[index] then
            local pool = rowData.isHeader and hud.freeHeaders or hud.freeRows
            local row = table.remove(pool) or CreateRow(rowData.isHeader)
            hud.visibleRows[index] = row
            LayoutAchievementRow(row, rowData, layout)
        end
    end
end

local function ApplyScrollOffset()
    if not hud or not hud.content then return end
    hud.content:ClearAnchors()
    hud.content:SetAnchor(TOPLEFT, hud.viewport, TOPLEFT, 0, -(hud.scrollOffset or 0))
    UpdateVisibleRows()
end

local function ApplyBackgroundOpacity(opacity)
    if not hud then return end
    hud.background:SetCenterColor(0, 0, 0, opacity)
    hud.headerMask:SetCenterColor(0, 0, 0, opacity)
    hud.footerMask:SetCenterColor(0, 0, 0, opacity)
end

local function LayoutRecordDisplay(display, record, x, y, width, height)
    display.control:ClearAnchors()
    display.control:SetDimensions(width, height)
    display.control:SetAnchor(TOPLEFT, hud.control, TOPLEFT, x, y)

    display.mode:SetFont(GetFont(-1))
    SetColor(display.mode, COLORS.accent)
    display.mode:SetText(record.mode)
    display.mode:ClearAnchors()
    display.mode:SetDimensions(width, record.modeHeight)
    display.mode:SetAnchor(TOPLEFT, display.control, TOPLEFT, 0, 0)

    display.score:SetFont(GetFont(1))
    SetColor(display.score, COLORS.recordText)
    display.score:SetText(record.score)
    display.score:ClearAnchors()
    display.score:SetDimensions(record.scoreWidth, record.scoreHeight)
    display.score:SetAnchor(TOPLEFT, display.control, TOPLEFT, 0, record.modeHeight)

    display.progress:SetFont(GetFont(1))
    SetColor(display.progress, COLORS.recordText)
    display.progress:SetText(record.progress)
    display.progress:ClearAnchors()
    display.progress:SetDimensions(record.progressWidth, record.progressHeight)
    display.progress:SetAnchor(TOPLEFT, display.control, TOPLEFT, record.progressX, record.progressY)

    display.line:ClearAnchors()
    display.line:SetDimensions(width, 1)
    display.line:SetAnchor(BOTTOMLEFT, display.control, BOTTOMLEFT, 0, 0)
end

local function RenderHud()
    if not EnsureHud() then return end
    if achievementsDirty then
        BuildAchievementEntries()
        achievementsDirty = false
    end
    local settings = GetSettings()
    local completedCount = 0
    local achievementCount = 0

    for _, entry in ipairs(achievementEntries) do
        if not entry.isHeader then
            achievementCount = achievementCount + 1
            if entry.completed then completedCount = completedCount + 1 end
        end
    end
    local layout = GetLayout(settings, achievementCount, completedCount)
    for index, row in pairs(hud.visibleRows) do ReleaseRow(index, row) end
    BuildAchievementRows(layout.columns)
    hud.layout = layout
    local padding = layout.padding

    hud.control:SetDimensions(layout.width, layout.height)
    ApplyBackgroundOpacity(settings.backgroundOpacity / 100)
    hud.background:SetEdgeColor(0, 0, 0, 0)
    hud.headerMask:SetEdgeColor(0, 0, 0, 0)
    hud.headerMask:ClearAnchors()
    hud.headerMask:SetDimensions(layout.width, layout.contentTop)
    hud.headerMask:SetAnchor(TOPLEFT, hud.control, TOPLEFT, 0, 0)
    hud.headerMask:SetHidden(false)
    hud.footerMask:SetEdgeColor(0, 0, 0, 0)
    hud.footerMask:ClearAnchors()
    hud.footerMask:SetDimensions(layout.width, padding + layout.footerHeight)
    hud.footerMask:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, 0, 0)
    hud.footerMask:SetHidden(false)
    RenderWatermark(layout)

    hud.title:SetFont(GetFont(5))
    hud.title:SetText(layout.title)
    hud.title:ClearAnchors()
    hud.title:SetDimensions(layout.contentWidth, layout.titleHeight)
    hud.title:SetAnchor(TOPLEFT, hud.control, TOPLEFT, padding, padding)

    local recordTop = padding + layout.titleHeight
    LayoutRecordDisplay(hud.soloRecord, layout.records[1], padding, recordTop, layout.recordWidth, layout.recordHeight)
    LayoutRecordDisplay(hud.duoRecord, layout.records[2], padding + layout.recordWidth + layout.recordGap,
        recordTop, layout.recordWidth, layout.recordHeight)

    hud.viewport:ClearAnchors()
    hud.viewport:SetDimensions(layout.contentWidth, layout.viewportHeight)
    hud.viewport:SetAnchor(TOPLEFT, hud.control, TOPLEFT, padding, layout.contentTop)
    local contentHeight = 0
    for _, rowData in ipairs(achievementRows) do
        local rowHeight = MeasureAchievementRow(rowData, contentHeight, layout)
        contentHeight = contentHeight + rowHeight + C.ROW_GAP
    end
    contentHeight = math.max(contentHeight - C.ROW_GAP, 0)
    hud.content:SetDimensions(layout.contentWidth, math.max(contentHeight, layout.viewportHeight))
    hud.maxScrollOffset = math.max(contentHeight - layout.viewportHeight, 0)
    hud.scrollOffset = Clamp(settings.scrollRatio * hud.maxScrollOffset, 0, hud.maxScrollOffset)
    ApplyScrollOffset()

    hud.empty:ClearAnchors()
    hud.empty:SetDimensions(layout.contentWidth, layout.viewportHeight)
    hud.empty:SetAnchor(TOPLEFT, hud.viewport, TOPLEFT, 0, 0)
    hud.empty:SetHidden(achievementCount > 0)

    hud.footer:SetFont(GetFont(-5))
    hud.footer:SetText(layout.footer)
    hud.footer:ClearAnchors()
    hud.footer:SetDimensions(layout.contentWidth, layout.footerTextHeight)
    hud.footer:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, padding, -padding)
    hud.footerSummary:SetFont(GetFont(-5))
    local footerColor = completedCount >= achievementCount and COLORS.complete or COLORS.incomplete
    SetColor(hud.footerSummary, footerColor)
    hud.footerSummary:SetText(layout.summary)
    hud.footerSummary:ClearAnchors()
    hud.footerSummary:SetDimensions(layout.contentWidth, layout.summaryHeight)
    hud.footerSummary:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, padding, -(padding + layout.footerTextHeight + C.FOOTER_LINE_GAP))
    hud.footerDivider:ClearAnchors()
    hud.footerDivider:SetDimensions(layout.contentWidth, 1)
    hud.footerDivider:SetAnchor(BOTTOMLEFT, hud.control, BOTTOMLEFT, padding,
        -(padding + layout.footerTextHeight + layout.summaryHeight + C.FOOTER_LINE_GAP + C.FOOTER_DIVIDER_GAP))

    hud.control:SetHidden(false)
    ApplyPosition()
    RefreshInputActivation()
end

local function HideHud()
    if not hud then return end
    hud.control:SetHidden(true)
    for index, row in pairs(hud.visibleRows) do ReleaseRow(index, row) end
    hud.layout = nil
    if DIRECTIONAL_INPUT and DIRECTIONAL_INPUT.IsListening and DIRECTIONAL_INPUT:IsListening(hud) then
        DIRECTIONAL_INPUT:Deactivate(hud)
    end
end

ApplyPosition = function()
    if not hud or not hud.control or not GuiRoot then return end
    local screenWidth, screenHeight = GetScreenDimensions()
    local width, height = hud.control:GetDimensions()
    local settings = GetSettings()
    local maxX = math.max(screenWidth - width, 0)
    local maxY = math.max(screenHeight - height, 0)
    hud.control:ClearAnchors()
    hud.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, maxX * (settings.horizontalPosition / 100), maxY * (settings.verticalPosition / 100))
end

RefreshInputActivation = function()
    if not hud or not DIRECTIONAL_INPUT then return end
    local listening = DIRECTIONAL_INPUT.IsListening and DIRECTIONAL_INPUT:IsListening(hud)
    local shouldListen = not hud.control:IsHidden() and (hud.maxScrollOffset or 0) > 0
    if shouldListen and not listening then
        DIRECTIONAL_INPUT:Activate(hud, hud.control)
    elseif not shouldListen and listening then
        DIRECTIONAL_INPUT:Deactivate(hud)
    end
end

function ProgressInfiniteArchive.UpdateDirectionalInput(elapsedSeconds)
    if not hud or hud.control:IsHidden() or not DIRECTIONAL_INPUT or not ZO_DI_RIGHT_STICK or (hud.maxScrollOffset or 0) <= 0 then
        return
    end

    local stickY = DIRECTIONAL_INPUT:GetY(ZO_DI_RIGHT_STICK) or 0
    if math.abs(stickY) <= C.SCROLL_DEADZONE then
        return
    end

    local offset = Clamp(hud.scrollOffset - (stickY * C.SCROLL_SPEED * (elapsedSeconds or 0)), 0, hud.maxScrollOffset)
    if offset ~= hud.scrollOffset then
        hud.scrollOffset = offset
        GetSettings().scrollRatio = offset / hud.maxScrollOffset
        ApplyScrollOffset()
    end
    if DIRECTIONAL_INPUT.Consume then DIRECTIONAL_INPUT:Consume(ZO_DI_RIGHT_STICK) end
end

Refresh = function()
    if not settingsPanelVisible then
        HideHud()
        return
    end
    RenderHud()
end

local function OnAchievementChanged(_, achievementId)
    if not settingsPanelVisible or (achievementId and not achievementIds[achievementId]) or pendingAchievementRefresh then return end
    if not zo_callLater then
        achievementsDirty = true
        Refresh()
        return
    end

    local function RefreshAchievements()
        if pendingAchievementRefresh ~= RefreshAchievements then return end
        pendingAchievementRefresh = nil
        achievementsDirty = true
        Refresh()
    end
    pendingAchievementRefresh = RefreshAchievements
    zo_callLater(RefreshAchievements, 1)
end

local function OnAchievementAwarded(_, _, _, achievementId)
    OnAchievementChanged(nil, achievementId)
end

RegisterDisplayEvents = function()
    if not EVENT_MANAGER or displayEventsRegistered then return end
    displayEventsRegistered = true

    if EVENT_ACHIEVEMENT_UPDATED then
        EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE .. "_AchievementUpdated", EVENT_ACHIEVEMENT_UPDATED, OnAchievementChanged)
    end
    if EVENT_ACHIEVEMENT_AWARDED then
        EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE .. "_AchievementAwarded", EVENT_ACHIEVEMENT_AWARDED, OnAchievementAwarded)
    end
    if EVENT_ACHIEVEMENTS_UPDATED then
        EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE .. "_AchievementsUpdated", EVENT_ACHIEVEMENTS_UPDATED, OnAchievementChanged)
    end
    if EVENT_SCREEN_RESIZED then
        EVENT_MANAGER:RegisterForEvent(C.EVENT_NAMESPACE .. "_Screen", EVENT_SCREEN_RESIZED, Refresh)
    end
end

local function UnregisterDisplayEvents()
    if not EVENT_MANAGER or not displayEventsRegistered then return end
    displayEventsRegistered = false

    if EVENT_ACHIEVEMENT_UPDATED then
        EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE .. "_AchievementUpdated", EVENT_ACHIEVEMENT_UPDATED)
    end
    if EVENT_ACHIEVEMENT_AWARDED then
        EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE .. "_AchievementAwarded", EVENT_ACHIEVEMENT_AWARDED)
    end
    if EVENT_ACHIEVEMENTS_UPDATED then
        EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE .. "_AchievementsUpdated", EVENT_ACHIEVEMENTS_UPDATED)
    end
    if EVENT_SCREEN_RESIZED then
        EVENT_MANAGER:UnregisterForEvent(C.EVENT_NAMESPACE .. "_Screen", EVENT_SCREEN_RESIZED)
    end
end

function ProgressInfiniteArchive.InitializeSavedVariables()
    savedVariables = NProgress.Settings.NewAccountWide(defaults)
    GetSettings()
end

function ProgressInfiniteArchive.Initialize()
    if initialized then return end
    initialized = true
end

function ProgressInfiniteArchive.SetSettingsPanelVisible(value)
    local visible = value == true
    if settingsPanelVisible == visible then return end
    settingsPanelVisible = visible
    if visible then
        RegisterDisplayEvents()
        Refresh()
    else
        UnregisterDisplayEvents()
        HideHud()
        pendingAchievementRefresh = nil
        achievementsDirty = true
        ClearTable(achievementEntries)
        ClearTable(achievementIds)
        ClearTable(achievementRows)
    end
end

function ProgressInfiniteArchive.GetDetailLevel() return GetSettings().detailLevel end
function ProgressInfiniteArchive.SetDetailLevel(value) GetSettings().detailLevel = value; Refresh() end
function ProgressInfiniteArchive.GetDetailLevelChoices() local values = {}; for index, entry in ipairs(DETAIL_LEVELS) do values[index] = entry.key end return values end
function ProgressInfiniteArchive.GetDetailLevelChoiceNames() local values = {}; for index, entry in ipairs(DETAIL_LEVELS) do values[index] = entry.name end return values end
function ProgressInfiniteArchive.GetShowWatermark() return GetSettings().showWatermark end
function ProgressInfiniteArchive.GetShowWatermarkDefault() return defaults.progress.infiniteArchive.showWatermark end
function ProgressInfiniteArchive.SetShowWatermark(value) GetSettings().showWatermark = value == true; Refresh() end
function ProgressInfiniteArchive.GetWatermarkOpacity() return GetSettings().watermarkOpacity end
function ProgressInfiniteArchive.SetWatermarkOpacity(value)
    local opacity = Clamp(Round(value), 0, 100)
    GetSettings().watermarkOpacity = opacity
    if hud then
        hud.watermark:SetAlpha(opacity / 100)
    end
end
function ProgressInfiniteArchive.GetHorizontalPosition() return GetSettings().horizontalPosition end
function ProgressInfiniteArchive.SetHorizontalPosition(value) GetSettings().horizontalPosition = Clamp(value, 0, 100); ApplyPosition() end
function ProgressInfiniteArchive.GetVerticalPosition() return GetSettings().verticalPosition end
function ProgressInfiniteArchive.SetVerticalPosition(value) GetSettings().verticalPosition = Clamp(value, 0, 100); ApplyPosition() end
function ProgressInfiniteArchive.GetFontChoices() return NProgress.Util.GetFontChoices() end
function ProgressInfiniteArchive.GetFontChoiceNames() return NProgress.Util.GetFontChoiceNames() end
function ProgressInfiniteArchive.GetFont() return GetSettings().font end
function ProgressInfiniteArchive.SetFont(value) if not NProgress.Util.IsFontChoice(value) then value = NProgress.Util.GetDefaultFont() end; GetSettings().font = value; fontStringCache = {}; Refresh() end
function ProgressInfiniteArchive.GetFontSize() return GetSettings().fontSize end
function ProgressInfiniteArchive.SetFontSize(value) GetSettings().fontSize = Clamp(Round(value), C.FONT_SIZE_MIN, C.FONT_SIZE_MAX); fontStringCache = {}; Refresh() end
function ProgressInfiniteArchive.GetFontSizeMin() return C.FONT_SIZE_MIN end
function ProgressInfiniteArchive.GetFontSizeMax() return C.FONT_SIZE_MAX end
function ProgressInfiniteArchive.GetBackgroundOpacity() return GetSettings().backgroundOpacity end
function ProgressInfiniteArchive.GetBackgroundOpacityDefault() return defaults.progress.infiniteArchive.backgroundOpacity end
function ProgressInfiniteArchive.SetBackgroundOpacity(value)
    local opacity = Clamp(Round(value), C.BACKGROUND_OPACITY_MIN, C.BACKGROUND_OPACITY_MAX)
    GetSettings().backgroundOpacity = opacity
    ApplyBackgroundOpacity(opacity / 100)
end
function ProgressInfiniteArchive.GetBackgroundOpacityMin() return C.BACKGROUND_OPACITY_MIN end
function ProgressInfiniteArchive.GetBackgroundOpacityMax() return C.BACKGROUND_OPACITY_MAX end

function ProgressInfiniteArchive.GetDetailLevelLabel() return NProgress.L("features.progress_infinite_archive.detail_level_label") end
function ProgressInfiniteArchive.GetDetailLevelTooltip() return NProgress.L("features.progress_infinite_archive.detail_level_tooltip") end
function ProgressInfiniteArchive.GetShowWatermarkLabel() return NProgress.L("features.progress_infinite_archive.show_watermark_label") end
function ProgressInfiniteArchive.GetShowWatermarkTooltip() return NProgress.L("features.progress_infinite_archive.show_watermark_tooltip") end
function ProgressInfiniteArchive.GetHorizontalPositionLabel() return NProgress.L("features.progress_infinite_archive.horizontal_position_label") end
function ProgressInfiniteArchive.GetHorizontalPositionTooltip() return NProgress.L("features.progress_infinite_archive.horizontal_position_tooltip") end
function ProgressInfiniteArchive.GetVerticalPositionLabel() return NProgress.L("features.progress_infinite_archive.vertical_position_label") end
function ProgressInfiniteArchive.GetVerticalPositionTooltip() return NProgress.L("features.progress_infinite_archive.vertical_position_tooltip") end
function ProgressInfiniteArchive.GetFontLabel() return NProgress.L("features.progress_infinite_archive.font_label") end
function ProgressInfiniteArchive.GetFontTooltip() return NProgress.L("features.progress_infinite_archive.font_tooltip") end
function ProgressInfiniteArchive.GetFontSizeLabel() return NProgress.L("features.progress_infinite_archive.font_size_label") end
function ProgressInfiniteArchive.GetFontSizeTooltip() return NProgress.L("features.progress_infinite_archive.font_size_tooltip") end
function ProgressInfiniteArchive.GetBackgroundOpacityLabel() return NProgress.L("features.progress_infinite_archive.background_opacity_label") end
function ProgressInfiniteArchive.GetBackgroundOpacityTooltip() return NProgress.L("features.progress_infinite_archive.background_opacity_tooltip") end

NProgress.Features.ProgressInfiniteArchive = ProgressInfiniteArchive
