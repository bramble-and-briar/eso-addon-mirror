local ZA = ZoneAchievements
local L = ZA.L
local WM = WINDOW_MANAGER

local string_format = string.format
local string_lower = string.lower
local string_find = string.find
local table_insert = table.insert
local table_sort = table.sort
local math_floor = math.floor
local math_max = math.max

local DEFAULT_WIDTH = 560
local DEFAULT_HEIGHT = 600

local win
local zoneLabel
local progressLabel
local tabZoneBtn
local tabHistoryBtn
local filterButtons = {}
local searchBox
local searchPlaceholder
local searchClearBtn
local scroll
local scrollChild
local emptyLabel

local rowPool = {}
local divPool = {}
local activeItems = {}
local expandedState = {}

-- ================= Вспомогательные кнопки =================
local function StyleButton(btn, isActive, activeCenter, activeEdge)
    if isActive then
        btn.defaultCenter = activeCenter or { 0.12, 0.34, 0.46, 0.95 }
        btn.defaultEdge = activeEdge or { 0.25, 0.78, 0.96, 0.95 }
        btn.label:SetColor(0.95, 0.99, 1, 1)
    else
        btn.defaultCenter = { 0.08, 0.09, 0.12, 0.95 }
        btn.defaultEdge = { 0.18, 0.28, 0.38, 0.85 }
        btn.label:SetColor(0.68, 0.75, 0.82, 1)
    end
    btn.bg:SetCenterColor(unpack(btn.defaultCenter))
    btn.bg:SetEdgeColor(unpack(btn.defaultEdge))
end

local function CreateSimpleButton(name, parent, width, height, text, onClick)
    local btn = WM:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(width, height)
    btn:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)
    bg:SetEdgeTexture("", 2, 2, 2, 0)

    local label = WM:CreateControl("$(parent)Label", btn, CT_LABEL)
    label:SetAnchorFill(btn)
    label:SetFont("ZoFontWinH4")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetText(text)

    btn.bg = bg
    btn.label = label
    StyleButton(btn, false)

    btn:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.14, 0.24, 0.34, 0.98)
        self.bg:SetEdgeColor(0.3, 0.85, 1, 0.95)
    end)

    btn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
    end)

    btn:SetHandler("OnClicked", onClick)
    return btn
end

-- ================= Пересчет высоты и ширин =================
local function RecalculateLayout()
    if not win or win:IsHidden() then return end

    local scrollWidth = scroll:GetWidth() - 18
    if scrollWidth < 260 then scrollWidth = 260 end
    scrollChild:SetWidth(scrollWidth)

    local yOffset = 4
    for _, item in ipairs(activeItems) do
        if item.isDivider then
            item:SetWidth(scrollWidth - 4)
            item:ClearAnchors()
            item:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 2, yOffset)
            yOffset = yOffset + 28 + 6
        else
            local cardWidth = scrollWidth - 4
            item:SetWidth(cardWidth)

            local textWidth = cardWidth - 78
            item.nameLabel:SetWidth(textWidth)
            item.nameLabel:SetText(item.nameLabel:GetText())

            local barWidth = math_max(textWidth - 4, 120)
            item.barFrame:SetWidth(barWidth + 4)

            item.desc:SetWidth(cardWidth - 20)
            item.desc:SetText(item.desc:GetText())

            local critWidth = cardWidth - 24
            item.criteriaContainer:SetWidth(critWidth)
            for _, critRow in ipairs(item.activeCrits) do
                critRow:SetWidth(critWidth)
                critRow.label:SetWidth(critWidth - 26)
                critRow.label:SetText(critRow.label:GetText())
            end

            item:ClearAnchors()
            item:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 2, yOffset)

            local top = item:GetTop()
            local bottom = item.criteriaContainer:IsHidden() and item.desc:GetBottom() or item.criteriaContainer:GetBottom()
            local rowHeight = 78
            if top and bottom and bottom > top then
                rowHeight = math_max(bottom - top + 10, 78)
            end
            item:SetHeight(rowHeight)

            yOffset = yOffset + rowHeight + 8
        end
    end

    scrollChild:SetHeight(math_max(yOffset + 8, scroll:GetHeight() + 1))
    ZO_Scroll_UpdateScrollBar(scroll)
end

-- ================= Пулы контролов =================
local function GetOrCreateDivider(index)
    local div = divPool[index]
    if div then return div end

    div = WM:CreateControl("$(parent)Div" .. index, scrollChild, CT_CONTROL)
    div:SetHeight(28)

    local lineLeft = WM:CreateControl("$(parent)LineL", div, CT_TEXTURE)
    lineLeft:SetHeight(1)
    lineLeft:SetColor(0.2, 0.58, 0.78, 0.45)

    local label = WM:CreateControl("$(parent)Label", div, CT_LABEL)
    label:SetFont("ZoFontHeader2")
    label:SetAnchor(CENTER, div, CENTER, 0, 0)
    label:SetColor(0.35, 0.85, 0.95, 0.95)

    local lineRight = WM:CreateControl("$(parent)LineR", div, CT_TEXTURE)
    lineRight:SetHeight(1)
    lineRight:SetColor(0.2, 0.58, 0.78, 0.45)

    lineLeft:SetAnchor(LEFT, div, LEFT, 4, 0)
    lineLeft:SetAnchor(RIGHT, label, LEFT, -10, 0)
    lineRight:SetAnchor(LEFT, label, RIGHT, 10, 0)
    lineRight:SetAnchor(RIGHT, div, RIGHT, -4, 0)

    div.isDivider = true
    div.label = label
    divPool[index] = div
    return div
end

local function GetOrCreateCritRow(row, index)
    local critRow = row.critPool[index]
    if critRow then return critRow end

    critRow = WM:CreateControl("$(parent)Crit" .. index, row.criteriaContainer, CT_CONTROL)
    critRow:SetHeight(22)

    local critIcon = WM:CreateControl("$(parent)Icon", critRow, CT_TEXTURE)
    critIcon:SetDimensions(16, 16)
    critIcon:SetAnchor(LEFT, critRow, LEFT, 0, 0)

    local critLabel = WM:CreateControl("$(parent)Label", critRow, CT_LABEL)
    critLabel:SetFont("ZoFontGame")
    critLabel:SetAnchor(LEFT, critIcon, RIGHT, 8, 0)
    critLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    critLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    critLabel:SetColor(0.9, 0.94, 0.98, 1)

    critRow.icon = critIcon
    critRow.label = critLabel
    row.critPool[index] = critRow
    return critRow
end

local function GetOrCreateRow(index)
    local row = rowPool[index]
    if row then return row end

    row = WM:CreateControl("$(parent)Row" .. index, scrollChild, CT_CONTROL)
    row:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", row, CT_BACKDROP)
    bg:SetAnchorFill(row)
    bg:SetEdgeTexture("", 2, 2, 2, 0)

    local icon = WM:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(48, 48)
    icon:SetAnchor(TOPLEFT, row, TOPLEFT, 10, 10)

    local toggleBtn = WM:CreateControl("$(parent)Toggle", row, CT_BUTTON)
    toggleBtn:SetDimensions(22, 22)
    toggleBtn:SetAnchor(TOPLEFT, icon, TOPLEFT, -4, -4)
    toggleBtn:SetNormalTexture("/esoui/art/buttons/plus_up.dds")
    toggleBtn:SetPressedTexture("/esoui/art/buttons/plus_down.dds")
    toggleBtn:SetMouseOverTexture("/esoui/art/buttons/plus_over.dds")

    local nameLabel = WM:CreateControl("$(parent)Name", row, CT_LABEL)
    nameLabel:SetFont("ZoFontWinH4")
    nameLabel:SetAnchor(TOPLEFT, icon, TOPRIGHT, 10, 0)
    nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    nameLabel:SetMaxLineCount(2)
    nameLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)

    local barFrame = WM:CreateControl("$(parent)BarFrame", row, CT_BACKDROP)
    barFrame:SetHeight(20)
    barFrame:SetAnchor(TOPLEFT, nameLabel, BOTTOMLEFT, 0, 5)
    barFrame:SetCenterColor(0.02, 0.02, 0.03, 0.95)
    barFrame:SetEdgeTexture("", 2, 2, 2, 0)
    barFrame:SetEdgeColor(0.22, 0.52, 0.72, 0.85)

    local bar = WM:CreateControl("$(parent)Bar", barFrame, CT_STATUSBAR)
    bar:SetAnchor(TOPLEFT, barFrame, TOPLEFT, 2, 2)
    bar:SetAnchor(BOTTOMRIGHT, barFrame, BOTTOMRIGHT, -2, -2)

    local progLabel = WM:CreateControl("$(parent)Prog", bar, CT_LABEL)
    progLabel:SetFont("ZoFontGameSmall")
    progLabel:SetAnchor(CENTER, bar, CENTER, 0, 0)
    progLabel:SetColor(1, 1, 1, 1)

    local desc = WM:CreateControl("$(parent)Desc", row, CT_LABEL)
    desc:SetFont("ZoFontGame")
    desc:SetAnchor(TOPLEFT, icon, BOTTOMLEFT, 0, 8)
    desc:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    desc:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    desc:SetColor(0.76, 0.81, 0.86, 1)

    local criteriaContainer = WM:CreateControl("$(parent)Criteria", row, CT_CONTROL)
    criteriaContainer:SetAnchor(TOPLEFT, desc, BOTTOMLEFT, 4, 8)
    criteriaContainer:SetResizeToFitDescendents(true)

    row.bg = bg
    row.icon = icon
    row.toggleBtn = toggleBtn
    row.nameLabel = nameLabel
    row.barFrame = barFrame
    row.bar = bar
    row.progLabel = progLabel
    row.desc = desc
    row.criteriaContainer = criteriaContainer
    row.critPool = {}
    row.activeCrits = {}

    row:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.1, 0.14, 0.2, 0.98)
        self.bg:SetEdgeColor(0.25, 0.75, 0.95, 0.95)
    end)

    row:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
    end)

    row:SetHandler("OnMouseUp", function(self, button, upInside)
        if not upInside or not self.achId then return end

        if button == MOUSE_BUTTON_INDEX_LEFT then
            ACHIEVEMENTS:ShowAchievement(self.achId)
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            local isDev = ZA.SavedVars.devMode == true
            local isShift = IsShiftKeyDown()

            if isDev and not isShift then
                ClearMenu()
                AddMenuItem(L.menuSetVet, function() ZA:SetAchievementSpecialType(self.achId, "VET") end)
                AddMenuItem(L.menuSetSpeed, function() ZA:SetAchievementSpecialType(self.achId, "SPEED") end)
                AddMenuItem(L.menuSetNoDeath, function() ZA:SetAchievementSpecialType(self.achId, "NODEATH") end)
                AddMenuItem(L.menuSetHM, function() ZA:SetAchievementSpecialType(self.achId, "HM") end)
                AddMenuItem(L.menuSetTrifecta, function() ZA:SetAchievementSpecialType(self.achId, "TRIFECTA") end)
                AddMenuItem(L.menuSetMisfortune1, function() ZA:SetAchievementSpecialType(self.achId, "MISFORTUNE_1") end)
                AddMenuItem(L.menuSetMisfortune2, function() ZA:SetAchievementSpecialType(self.achId, "MISFORTUNE_2") end)
                AddMenuItem(L.menuSetMisfortune3, function() ZA:SetAchievementSpecialType(self.achId, "MISFORTUNE_3") end)
                AddMenuItem(L.menuClearTag, function() ZA:SetAchievementSpecialType(self.achId, nil) end)
                ShowMenu(self)
            else
                local link = GetAchievementLink(self.achId)
                if link and link ~= "" then
                    ZO_LinkHandler_InsertLink(link)
                end
            end
        end
    end)

    toggleBtn:SetHandler("OnClicked", function(self)
        local card = self:GetParent()
        if not card.achId then return end
        local isExpanded = not card.criteriaContainer:IsHidden()
        expandedState[card.achId] = not isExpanded
        card.criteriaContainer:SetHidden(isExpanded)
        self:SetNormalTexture(isExpanded and "/esoui/art/buttons/plus_up.dds" or "/esoui/art/buttons/minus_up.dds")
        zo_callLater(RecalculateLayout, 20)
    end)

    rowPool[index] = row
    return row
end

-- ================= Заполнение карточки =================
local TAG_MAP = {
    VET = "tagVet",
    SPEED = "tagSpeed",
    NODEATH = "tagNoDeath",
    HM = "tagHM",
    TRIFECTA = "tagTrifecta",
    MISFORTUNE_1 = "tagMisfortune1",
    MISFORTUNE_2 = "tagMisfortune2",
    MISFORTUNE_3 = "tagMisfortune3",
}

local function PopulateRow(row, entry)
    local achInfo = entry.info
    local done, total = entry.done, entry.total
    local percent = total > 0 and math_floor((done / total) * 100) or 0
    local isCompleted = achInfo.completed

    row.achId = achInfo.id
    row.icon:SetTexture(achInfo.icon)
    row.icon:SetColor(isCompleted and 1 or 0.45, isCompleted and 1 or 0.45, isCompleted and 1 or 0.45, 1)

    if isCompleted then
        row.defaultCenter = { 0.06, 0.09, 0.08, 0.92 }
        row.defaultEdge = { 0.16, 0.52, 0.34, 0.7 }
    else
        row.defaultCenter = { 0.065, 0.075, 0.105, 0.92 }
        row.defaultEdge = { 0.15, 0.28, 0.42, 0.7 }
    end
    row.bg:SetCenterColor(unpack(row.defaultCenter))
    row.bg:SetEdgeColor(unpack(row.defaultEdge))

    local specialTag = ""
    local sType = ZA:GetAchievementSpecialType(achInfo.id)
    if sType and TAG_MAP[sType] then
        specialTag = L[TAG_MAP[sType]] or ""
    end

    local statusColor = isCompleted and "4CE88A" or "FF5C5C"
    local nameText = specialTag .. "|c" .. statusColor .. achInfo.name .. "|r"

    if entry.isHistoryEntry then
        local timeStr = ZA:FormatTimeElapsed(entry.timestamp)
        local zoneStr = entry.zoneName or L.unknown
        nameText = string_format("%s  |c8FA2B2(%s - %s)|r", nameText, timeStr, zoneStr)
    else
        local earnedDate = ""
        if isCompleted and achInfo.earned and achInfo.earned ~= "" then
            earnedDate = " |c8FA2B2" .. achInfo.earned .. "|r"
        end
        local lastUpdate = ZA.RecentUpdates[achInfo.id]
        local isRecent = lastUpdate and (GetFrameTimeSeconds() - lastUpdate <= (ZA.SavedVars.recentDuration or 300))
        local recentTag = isRecent and L.recentTag or ""
        nameText = nameText .. recentTag .. "  (" .. percent .. "%)" .. earnedDate
    end

    row.nameLabel:SetText(nameText)

    row.bar:SetMinMax(0, total > 0 and total or 1)
    row.bar:SetValue(done)
    if isCompleted then
        row.bar:SetColor(0.12, 0.65, 0.38, 1)
    else
        row.bar:SetColor(0.16, 0.48, 0.72, 1)
    end
    row.progLabel:SetText(string_format("%d / %d", done, total))

    row.desc:SetText(achInfo.desc)

    for i = 1, #row.critPool do
        row.critPool[i]:SetHidden(true)
    end
    row.activeCrits = {}

    local prevCrit = nil
    local critCount = 0
    local numCriteria = GetAchievementNumCriteria(achInfo.id) or 0
    for i = 1, numCriteria do
        local critDesc, cur, max, flag = GetAchievementCriterion(achInfo.id, i)
        if critDesc and critDesc ~= "" then
            critCount = critCount + 1
            local critRow = GetOrCreateCritRow(row, critCount)
            local isDone = (max and max > 0 and cur >= max) or flag

            critRow.icon:SetTexture(isDone and "/esoui/art/buttons/accept_up.dds" or "/esoui/art/buttons/decline_up.dds")
            critRow.icon:SetColor(isDone and 0.2 or 0.9, isDone and 0.9 or 0.25, isDone and 0.4 or 0.25, 1)

            local displayText = max and max > 1 and string_format("%s (%d/%d)", critDesc, cur or 0, max) or critDesc
            critRow.label:SetText(displayText)

            critRow:ClearAnchors()
            if prevCrit then
                critRow:SetAnchor(TOPLEFT, prevCrit, BOTTOMLEFT, 0, 4)
            else
                critRow:SetAnchor(TOPLEFT, row.criteriaContainer, TOPLEFT, 0, 0)
            end
            critRow:SetHidden(false)

            prevCrit = critRow
            table_insert(row.activeCrits, critRow)
        end
    end

    if critCount == 0 then
        row.toggleBtn:SetHidden(true)
        row.criteriaContainer:SetHidden(true)
    else
        row.toggleBtn:SetHidden(false)
        local isExpanded = expandedState[achInfo.id] == true
        row.criteriaContainer:SetHidden(not isExpanded)
        row.toggleBtn:SetNormalTexture(isExpanded and "/esoui/art/buttons/minus_up.dds" or "/esoui/art/buttons/plus_up.dds")
    end
end

-- ================= Обновление вкладок и фильтров =================
local function UpdateHeaderControls()
    StyleButton(tabZoneBtn, ZA.CurrentTab == "zone")
    StyleButton(tabHistoryBtn, ZA.CurrentTab == "history")

    for filterKey, btn in pairs(filterButtons) do
        StyleButton(btn, ZA.CurrentFilter == filterKey)
    end
end

local function MatchesSearchAndFilter(entry, query)
    local isCompleted = entry.info and entry.info.completed
    if ZA.CurrentFilter == "incomplete" and isCompleted then
        return false
    elseif ZA.CurrentFilter == "completed" and not isCompleted then
        return false
    end

    if query ~= "" then
        local name = zo_strlower(entry.info.name or "")
        local desc = zo_strlower(entry.info.desc or "")
        if not string_find(name, query, 1, true) and not string_find(desc, query, 1, true) then
            return false
        end
    end

    return true
end

-- ================= Главная отрисовка =================
local function PopulateMainList(resetScroll)
    if not win then return end

    UpdateHeaderControls()

    if ZA.CurrentTab == "history" then
        ZA:CleanupHistory()
    end

    local zoneId, zoneName = ZA:GetCurrentZoneInfo()
    local cache

    if ZA.CurrentTab == "history" then
        zoneLabel:SetText("|c66F2FF" .. L.historyTitle .. "|r")
        progressLabel:SetText("")
        cache = {}
        local historyList = ZA.SavedVars.History or {}
        for _, entry in ipairs(historyList) do
            local achInfo = ZA:GetAchievementInfo(entry.achievementId)
            table_insert(cache, {
                info = achInfo,
                done = entry.done,
                total = entry.total,
                isHistoryEntry = true,
                timestamp = entry.timestamp,
                zoneName = entry.zoneName,
            })
        end
    else
        zoneLabel:SetText(string_format("|c66F2FF%s|r |c7A8C99(ID: %d)|r", zoneName, zoneId))
        cache = ZA:BuildZoneCache(zoneId)

        local totalCount = #cache
        local completedCount = 0
        for _, entry in ipairs(cache) do
            if entry.info.completed then
                completedCount = completedCount + 1
            end
        end
        local pct = totalCount > 0 and math_floor((completedCount / totalCount) * 100) or 0
        progressLabel:SetText(string_format(L.zoneProgressFmt, completedCount, totalCount, pct))
    end

    local query = zo_strlower(searchBox:GetText() or "")
    local ordered = {}

    if ZA.CurrentTab == "history" then
        for _, entry in ipairs(cache) do
            if MatchesSearchAndFilter(entry, query) then
                table_insert(ordered, entry)
            end
        end
    else
        local specialList, vetList, recentList, completedList, incompleteList = {}, {}, {}, {}, {}

        for _, entry in ipairs(cache) do
            if MatchesSearchAndFilter(entry, query) then
                local sType = ZA:GetAchievementSpecialType(entry.info.id)
                local lastUpdate = ZA.RecentUpdates[entry.info.id]
                local isRecent = lastUpdate and (GetFrameTimeSeconds() - lastUpdate <= (ZA.SavedVars.recentDuration or 300))

                if sType then
                    table_insert(specialList, entry)
                elseif ZA:IsVeteranAchievement(entry.info) then
                    table_insert(vetList, entry)
                elseif isRecent then
                    table_insert(recentList, entry)
                elseif entry.info.completed then
                    table_insert(completedList, entry)
                else
                    table_insert(incompleteList, entry)
                end
            end
        end

        table_sort(vetList, function(a, b)
            if a.info.completed ~= b.info.completed then
                return not a.info.completed
            end
            return a.info.id < b.info.id
        end)

        local typeWeight = {
            VET = 1, SPEED = 2, NODEATH = 3, HM = 4, TRIFECTA = 5,
            MISFORTUNE_1 = 6, MISFORTUNE_2 = 7, MISFORTUNE_3 = 8,
        }
        table_sort(specialList, function(a, b)
            local wA = typeWeight[ZA:GetAchievementSpecialType(a.info.id)] or 99
            local wB = typeWeight[ZA:GetAchievementSpecialType(b.info.id)] or 99
            if wA ~= wB then
                return wA < wB
            end
            return a.info.id < b.info.id
        end)

        if #specialList > 0 then
            table_insert(ordered, { isDivider = true, text = L.specialHeader })
            for _, e in ipairs(specialList) do table_insert(ordered, e) end
        end

        if #vetList > 0 then
            table_insert(ordered, { isDivider = true, text = L.vetHeader })
            for _, e in ipairs(vetList) do table_insert(ordered, e) end
        end

        local hasRegulars = (#recentList > 0) or (#completedList > 0) or (#incompleteList > 0)
        if (#specialList > 0 or #vetList > 0) and hasRegulars then
            table_insert(ordered, { isDivider = true, text = L.otherHeader })
        end

        for _, e in ipairs(recentList) do table_insert(ordered, e) end
        for _, e in ipairs(completedList) do table_insert(ordered, e) end
        for _, e in ipairs(incompleteList) do table_insert(ordered, e) end
    end

    for i = 1, #divPool do divPool[i]:SetHidden(true) end
    for i = 1, #rowPool do rowPool[i]:SetHidden(true) end
    activeItems = {}

    local divIdx = 0
    local rowIdx = 0
    for _, entry in ipairs(ordered) do
        if entry.isDivider then
            divIdx = divIdx + 1
            local div = GetOrCreateDivider(divIdx)
            div.label:SetText(entry.text or L.otherHeader)
            div:SetHidden(false)
            table_insert(activeItems, div)
        else
            rowIdx = rowIdx + 1
            local row = GetOrCreateRow(rowIdx)
            PopulateRow(row, entry)
            row:SetHidden(false)
            table_insert(activeItems, row)
        end
    end

    if rowIdx == 0 then
        emptyLabel:SetText(ZA.CurrentTab == "history" and L.emptyHistory or L.emptyZone)
        emptyLabel:SetHidden(false)
    else
        emptyLabel:SetHidden(true)
    end

    win:SetHidden(false)

    if resetScroll then
        ZO_Scroll_ResetToTop(scroll)
    end

    RecalculateLayout()
    zo_callLater(RecalculateLayout, 40)
end

-- ================= Создание окна =================
local function CreateMainWindow()
    local w = ZA.SavedVars.width or DEFAULT_WIDTH
    local h = ZA.SavedVars.height or DEFAULT_HEIGHT

    win = WM:CreateTopLevelWindow("ZoneAchievements_Window")
    win:SetDimensions(w, h)
    if ZA.SavedVars.left and ZA.SavedVars.top then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ZA.SavedVars.left, ZA.SavedVars.top)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetResizeHandleSize(8)
    win:SetDimensionConstraints(480, 440, 900, 950)
    win:SetHidden(true)

    local bg = WM:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.03, 0.035, 0.05, 0.96)
    bg:SetEdgeColor(0.16, 0.55, 0.72, 0.85)
    bg:SetEdgeTexture("", 2, 2, 2, 0)

    local title = WM:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 10)
    title:SetFont("ZoFontWinH2")
    title:SetText("|c39DB92Zone Achievements|r")

    local closeBtn = CreateSimpleButton("$(parent)Close", win, 28, 28, "X", function()
        win:SetHidden(true)
    end)
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -10, 10)

    local optionsBtn = CreateSimpleButton("$(parent)OptionsBtn", win, 84, 28, L.btnOptions, function()
        ZA:ToggleOptionsUI()
    end)
    optionsBtn:SetAnchor(RIGHT, closeBtn, LEFT, -8, 0)

    zoneLabel = WM:CreateControl("$(parent)ZoneLabel", win, CT_LABEL)
    zoneLabel:SetFont("ZoFontWinH4")
    zoneLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 40)

    progressLabel = WM:CreateControl("$(parent)ProgressLabel", win, CT_LABEL)
    progressLabel:SetFont("ZoFontGameSmall")
    progressLabel:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 42)
    progressLabel:SetColor(0.75, 0.85, 0.9, 1)

    local headerLine = WM:CreateControl("$(parent)HeaderLine", win, CT_TEXTURE)
    headerLine:SetHeight(1)
    headerLine:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 64)
    headerLine:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 64)
    headerLine:SetColor(0.16, 0.55, 0.72, 0.45)

    -- Вкладки
    tabZoneBtn = CreateSimpleButton("$(parent)TabZone", win, 88, 26, L.tabZone, function()
        ZA.CurrentTab = "zone"
        PopulateMainList(true)
    end)
    tabZoneBtn:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 72)

    tabHistoryBtn = CreateSimpleButton("$(parent)TabHistory", win, 94, 26, L.tabHistory, function()
        ZA.CurrentTab = "history"
        PopulateMainList(true)
    end)
    tabHistoryBtn:SetAnchor(LEFT, tabZoneBtn, RIGHT, 6, 0)

    -- Фильтры справа
    local filterCompletedBtn = CreateSimpleButton("$(parent)FilterDone", win, 76, 26, L.filterCompleted, function()
        ZA.CurrentFilter = "completed"
        PopulateMainList(true)
    end)
    filterCompletedBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 72)

    local filterIncompleteBtn = CreateSimpleButton("$(parent)FilterActive", win, 92, 26, L.filterIncomplete, function()
        ZA.CurrentFilter = "incomplete"
        PopulateMainList(true)
    end)
    filterIncompleteBtn:SetAnchor(RIGHT, filterCompletedBtn, LEFT, -4, 0)

    local filterAllBtn = CreateSimpleButton("$(parent)FilterAll", win, 64, 26, L.filterAll, function()
        ZA.CurrentFilter = "all"
        PopulateMainList(true)
    end)
    filterAllBtn:SetAnchor(RIGHT, filterIncompleteBtn, LEFT, -4, 0)

    filterButtons = {
        all = filterAllBtn,
        incomplete = filterIncompleteBtn,
        completed = filterCompletedBtn,
    }

    -- Строка поиска
    local searchBg = WM:CreateControl("$(parent)SearchBg", win, CT_BACKDROP)
    searchBg:SetHeight(28)
    searchBg:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 106)
    searchBg:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 106)
    searchBg:SetCenterColor(0.015, 0.02, 0.03, 0.96)
    searchBg:SetEdgeColor(0.18, 0.32, 0.44, 0.9)
    searchBg:SetEdgeTexture("", 2, 2, 2, 0)
    searchBg:SetMouseEnabled(true)

    searchClearBtn = CreateSimpleButton("$(parent)SearchClear", searchBg, 22, 22, "x", function()
        searchBox:SetText("")
    end)
    searchClearBtn:SetAnchor(RIGHT, searchBg, RIGHT, -4, 0)
    searchClearBtn:SetHidden(true)

    searchBox = WM:CreateControl("$(parent)SearchBox", searchBg, CT_EDITBOX)
    searchBox:SetAnchor(TOPLEFT, searchBg, TOPLEFT, 8, 4)
    searchBox:SetAnchor(BOTTOMRIGHT, searchBg, BOTTOMRIGHT, -30, -4)
    searchBox:SetFont("ZoFontWinH4")
    searchBox:SetColor(1, 1, 1, 1)
    searchBox:SetMaxInputChars(64)
    searchBox:SetMouseEnabled(true)
    searchBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            self:TakeFocus()
        end
    end)

    searchBg:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            searchBox:TakeFocus()
        end
    end)

    searchPlaceholder = WM:CreateControl("$(parent)SearchPlaceholder", searchBg, CT_LABEL)
    searchPlaceholder:SetAnchor(LEFT, searchBg, LEFT, 8, 0)
    searchPlaceholder:SetFont("ZoFontWinH4")
    searchPlaceholder:SetColor(0.5, 0.56, 0.62, 1)
    searchPlaceholder:SetText(L.searchPlaceholder)

    searchBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        local isEmpty = text == ""
        searchPlaceholder:SetHidden(not isEmpty)
        searchClearBtn:SetHidden(isEmpty)
        PopulateMainList(true)
    end)
    searchBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    searchBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)

    -- Скролл
    scroll = WM:CreateControlFromVirtual("$(parent)Scroll", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 142)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -14, -14)
    scrollChild = scroll:GetNamedChild("ScrollChild")

    emptyLabel = WM:CreateControl("$(parent)Empty", win, CT_LABEL)
    emptyLabel:SetAnchor(CENTER, scroll, CENTER, 0, 0)
    emptyLabel:SetFont("ZoFontWinH3")
    emptyLabel:SetColor(0.6, 0.66, 0.72, 1)
    emptyLabel:SetHidden(true)

    -- Обработчики окна
    win:SetHandler("OnShow", function()
        SCENE_MANAGER:SetInUIMode(true)
    end)

    win:SetHandler("OnHide", function()
        if not ZA:IsOptionsWindowVisible() then
            SCENE_MANAGER:SetInUIMode(false)
        end
    end)

    win:SetHandler("OnMoveStop", function(self)
        ZA.SavedVars.left = self:GetLeft()
        ZA.SavedVars.top = self:GetTop()
    end)

    win:SetHandler("OnResizeStop", function(self)
        ZA.SavedVars.width = self:GetWidth()
        ZA.SavedVars.height = self:GetHeight()
        zo_callLater(RecalculateLayout, 20)
    end)
end

-- ================= Публичные методы =================
function ZA:InitMainUI()
    -- Ленивое создание при первом открытии
end

function ZA:IsMainWindowVisible()
    return win ~= nil and not win:IsHidden()
end

function ZA:RefreshMainUI()
    if self:IsMainWindowVisible() then
        PopulateMainList(false)
    end
end

function ZA:ToggleMainUI()
    if not win then
        CreateMainWindow()
    end
    if win:IsHidden() then
        PopulateMainList(true)
    else
        win:SetHidden(true)
    end
end