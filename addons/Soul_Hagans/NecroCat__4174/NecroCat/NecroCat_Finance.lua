local NC = NecroCat

NC.Finance = {}

local GetTimeStamp = GetTimeStamp
local table_insert = table.insert
local table_remove = table.remove
local os_date = os.date

local THIRTY_FIVE_DAYS = 35 * 86400
local currentTab = 1

local mainWindow = nil ---@type any
local bankLabel = nil ---@type any
local tabViews = {}
local tabButtons = {}

local todayUI = nil
local weekUI = nil
local monthUI = nil

-- Форматирование золота
local function FormatGold(amount, showSign)
    if not amount or amount == 0 then return "|cAAAAAA0|r" end
    local isNeg = (amount < 0)
    local raw = tostring(math.abs(amount))
    local formatted = raw:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")

    if isNeg then
        return "|cFF4444-" .. formatted .. "|r"
    elseif showSign and amount > 0 then
        return "|c00FF00+" .. formatted .. "|r"
    else
        return formatted
    end
end

-- Безопасный доступ к суточным данным
local function GetTodayData()
    local sv = NC.savedVars
    if not sv then return nil end

    sv.financeToday = sv.financeToday or {}
    local t = sv.financeToday

    t.income = t.income or { loot = 0, quest = 0, trade = 0, other = 0 }
    t.expense = t.expense or { vendor = 0, repair = 0, travel = 0, mail = 0, guild = 0, other = 0 }

    return t
end
NC.Finance.GetTodayData = GetTodayData

-- Проверка сброса суток (06:00 МСК)
local function CheckDailyRollover()
    local sv = NC.savedVars
    if not sv or not sv.financeTrackerEnabled then return end

    local todayDate = math.floor((GetTimeStamp() - 10800) / 86400)
    sv.financeDailyDate = sv.financeDailyDate or todayDate
    sv.financeHistory = sv.financeHistory or {}

    if sv.financeDailyDate ~= todayDate then
        local t = sv.financeToday
        if t and t.income and t.expense then
            local totalInc = (t.income.loot or 0) + (t.income.quest or 0) + (t.income.trade or 0) + (t.income.other or 0)
            local totalExp = (t.expense.vendor or 0) + (t.expense.repair or 0) + (t.expense.travel or 0) + (t.expense.mail or 0) + (t.expense.guild or 0) + (t.expense.other or 0)

            table_insert(sv.financeHistory, {
                date = sv.financeDailyDate,
                income = totalInc,
                expense = totalExp,
                net = totalInc - totalExp,
            })
        end

        local now = GetTimeStamp()
        for i = #sv.financeHistory, 1, -1 do
            local entryTime = sv.financeHistory[i].date * 86400 + 10800
            if (now - entryTime) > THIRTY_FIVE_DAYS then
                table_remove(sv.financeHistory, i)
            end
        end

        sv.financeDailyDate = todayDate
        sv.financeToday = {
            income = { loot = 0, quest = 0, trade = 0, other = 0 },
            expense = { vendor = 0, repair = 0, travel = 0, mail = 0, guild = 0, other = 0 },
        }
    end
end
NC.Finance.CheckDailyRollover = CheckDailyRollover

-- Поиск дня в архивной истории по dateKey
local function FindHistoryDay(targetDateKey)
    local sv = NC.savedVars
    if not sv or not sv.financeHistory then return nil end
    for _, d in ipairs(sv.financeHistory) do
        if d.date == targetDateKey then
            return d
        end
    end
    return nil
end

-- ---------------------------------------------------------
-- 1. ВКЛАДКА: СЕГОДНЯ
-- ---------------------------------------------------------
local function CreateTodayTab(parent)
    local ui = {}

    local leftH = WINDOW_MANAGER:CreateControl("$(parent)IncH", parent, CT_LABEL)
    leftH:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, 10)
    leftH:SetFont("ZoFontWinH4")
    leftH:SetText("|c00FF00" .. GetString(SI_NC_FINANCE_INC_HEADER) .. "|r")

    local incomeKeys = {
        { id = "loot",  str = SI_NC_FINANCE_INC_LOOT },
        { id = "quest", str = SI_NC_FINANCE_INC_QUEST },
        { id = "trade", str = SI_NC_FINANCE_INC_TRADE },
        { id = "other", str = SI_NC_FINANCE_INC_OTHER },
    }

    ui.incomeLabels = {}
    local y = 40
    for _, k in ipairs(incomeKeys) do
        local l = WINDOW_MANAGER:CreateControl("$(parent)Lbl_" .. k.id, parent, CT_LABEL)
        l:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, y)
        l:SetDimensions(170, 24)
        l:SetFont("ZoFontGame")
        l:SetText(GetString(k.str))

        local v = WINDOW_MANAGER:CreateControl("$(parent)Val_" .. k.id, parent, CT_LABEL)
        v:SetAnchor(TOPLEFT, parent, TOPLEFT, 190, y)
        v:SetDimensions(125, 24)
        v:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        v:SetMaxLineCount(1)
        v:SetFont("ZoFontGameBold")

        ui.incomeLabels[k.id] = v
        y = y + 26
    end

    ui.incTotal = WINDOW_MANAGER:CreateControl("$(parent)IncTotal", parent, CT_LABEL)
    ui.incTotal:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, y + 10)
    ui.incTotal:SetFont("ZoFontWinH5")

    -- Правая колонка: Расходы
    local rightH = WINDOW_MANAGER:CreateControl("$(parent)ExpH", parent, CT_LABEL)
    rightH:SetAnchor(TOPLEFT, parent, TOPLEFT, 345, 10)
    rightH:SetFont("ZoFontWinH4")
    rightH:SetText("|cFF4444" .. GetString(SI_NC_FINANCE_EXP_HEADER) .. "|r")

    local expenseKeys = {
        { id = "vendor", str = SI_NC_FINANCE_EXP_VENDOR },
        { id = "repair", str = SI_NC_FINANCE_EXP_REPAIR },
        { id = "travel", str = SI_NC_FINANCE_EXP_TRAVEL },
        { id = "mail",   str = SI_NC_FINANCE_EXP_MAIL },
        { id = "guild",  str = SI_NC_FINANCE_EXP_GUILD },
        { id = "other",  str = SI_NC_FINANCE_EXP_OTHER },
    }

    ui.expenseLabels = {}
    local yR = 40
    for _, k in ipairs(expenseKeys) do
        local l = WINDOW_MANAGER:CreateControl("$(parent)ExpLbl_" .. k.id, parent, CT_LABEL)
        l:SetAnchor(TOPLEFT, parent, TOPLEFT, 345, yR)
        l:SetDimensions(190, 24)
        l:SetFont("ZoFontGame")
        l:SetText(GetString(k.str))

        local v = WINDOW_MANAGER:CreateControl("$(parent)ExpVal_" .. k.id, parent, CT_LABEL)
        v:SetAnchor(TOPLEFT, parent, TOPLEFT, 535, yR)
        v:SetDimensions(125, 24)
        v:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        v:SetMaxLineCount(1)
        v:SetFont("ZoFontGameBold")

        ui.expenseLabels[k.id] = v
        yR = yR + 26
    end

    ui.expTotal = WINDOW_MANAGER:CreateControl("$(parent)ExpTotal", parent, CT_LABEL)
    ui.expTotal:SetAnchor(TOPLEFT, parent, TOPLEFT, 345, yR + 10)
    ui.expTotal:SetFont("ZoFontWinH5")

    -- Нижняя линия и итог
    local botLine = WINDOW_MANAGER:CreateControl("$(parent)BotLine", parent, CT_BACKDROP)
    botLine:SetDimensions(640, 2)
    botLine:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, 260)
    botLine:SetCenterColor(0.3, 0.3, 0.3, 0.8)
    botLine:SetEdgeColor(0, 0, 0, 0)

    ui.netLbl = WINDOW_MANAGER:CreateControl("$(parent)NetLbl", parent, CT_LABEL)
    ui.netLbl:SetAnchor(CENTER, parent, TOPLEFT, 340, 290)
    ui.netLbl:SetFont("ZoFontWinH3")

    todayUI = ui
end

local function UpdateTodayTab()
    if not todayUI then return end
    local today = GetTodayData()
    if not today then return end

    local inc = today.income
    local exp = today.expense

    local totalInc = (inc.loot or 0) + (inc.quest or 0) + (inc.trade or 0) + (inc.other or 0)
    local totalExp = (exp.vendor or 0) + (exp.repair or 0) + (exp.travel or 0) + (exp.mail or 0) + (exp.guild or 0) + (exp.other or 0)
    local net = totalInc - totalExp

    for id, lbl in pairs(todayUI.incomeLabels) do
        lbl:SetText(FormatGold(inc[id] or 0, true))
    end
    todayUI.incTotal:SetText("|c00FF00" .. GetString(SI_NC_FINANCE_INC_TOTAL) .. "|r " .. FormatGold(totalInc, true))

    for id, lbl in pairs(todayUI.expenseLabels) do
        lbl:SetText(FormatGold(-(exp[id] or 0), false))
    end
    todayUI.expTotal:SetText("|cFF4444" .. GetString(SI_NC_FINANCE_EXP_TOTAL) .. "|r " .. FormatGold(-totalExp, false))

    todayUI.netLbl:SetText(GetString(SI_NC_FINANCE_NET_TODAY) .. " " .. FormatGold(net, true))
end

-- ---------------------------------------------------------
-- 2. ВКЛАДКА: ТЕКУЩАЯ НЕДЕЛЯ (СТРОГО ПН — ВС)
-- ---------------------------------------------------------
local function CreateWeekTab(parent)
    local ui = { rows = {} }

    local header = WINDOW_MANAGER:CreateControl("$(parent)Hdr", parent, CT_LABEL)
    header:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, 10)
    header:SetFont("ZoFontWinH4")
    header:SetText("|c66F2FF" .. GetString(SI_NC_FINANCE_WEEK_HEADER) .. "|r")

    local hRow = WINDOW_MANAGER:CreateControl("$(parent)HeaderRow", parent, CT_CONTROL)
    hRow:SetDimensions(590, 24)
    hRow:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, 38)

    local hDay = WINDOW_MANAGER:CreateControl("$(parent)HDay", hRow, CT_LABEL)
    hDay:SetAnchor(LEFT, hRow, LEFT, 0, 0)
    hDay:SetDimensions(40, 24)
    hDay:SetFont("ZoFontGameBold")
    hDay:SetText("|cAAAAAA" .. GetString(SI_NC_FINANCE_COL_DAY) .. "|r")

    local hDate = WINDOW_MANAGER:CreateControl("$(parent)HDate", hRow, CT_LABEL)
    hDate:SetAnchor(LEFT, hDay, RIGHT, 6, 0)
    hDate:SetDimensions(130, 24)
    hDate:SetFont("ZoFontGameBold")
    hDate:SetText("|cAAAAAA" .. GetString(SI_NC_FINANCE_COL_DATE) .. "|r")

    local hInc = WINDOW_MANAGER:CreateControl("$(parent)HInc", hRow, CT_LABEL)
    hInc:SetAnchor(LEFT, hDate, RIGHT, 10, 0)
    hInc:SetDimensions(120, 24)
    hInc:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    hInc:SetFont("ZoFontGameBold")
    hInc:SetText("|cAAAAAA" .. GetString(SI_NC_FINANCE_COL_INC) .. "|r")

    local hExp = WINDOW_MANAGER:CreateControl("$(parent)HExp", hRow, CT_LABEL)
    hExp:SetAnchor(LEFT, hInc, RIGHT, 20, 0)
    hExp:SetDimensions(120, 24)
    hExp:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    hExp:SetFont("ZoFontGameBold")
    hExp:SetText("|cAAAAAA" .. GetString(SI_NC_FINANCE_COL_EXP) .. "|r")

    local hNet = WINDOW_MANAGER:CreateControl("$(parent)HNet", hRow, CT_LABEL)
    hNet:SetAnchor(LEFT, hExp, RIGHT, 20, 0)
    hNet:SetDimensions(120, 24)
    hNet:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    hNet:SetFont("ZoFontGameBold")
    hNet:SetText("|cAAAAAA" .. GetString(SI_NC_FINANCE_COL_NET) .. "|r")

    local y = 64
    for i = 1, 7 do
        local row = WINDOW_MANAGER:CreateControl("$(parent)WRow" .. i, parent, CT_CONTROL)
        row:SetDimensions(590, 24)
        row:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, y)

        local lDay = WINDOW_MANAGER:CreateControl("$(parent)Day", row, CT_LABEL)
        lDay:SetAnchor(LEFT, row, LEFT, 0, 0)
        lDay:SetDimensions(40, 24)
        lDay:SetFont("ZoFontGameBold")

        local lDate = WINDOW_MANAGER:CreateControl("$(parent)Date", row, CT_LABEL)
        lDate:SetAnchor(LEFT, lDay, RIGHT, 6, 0)
        lDate:SetDimensions(130, 24)
        lDate:SetFont("ZoFontGame")

        local lInc = WINDOW_MANAGER:CreateControl("$(parent)Inc", row, CT_LABEL)
        lInc:SetAnchor(LEFT, lDate, RIGHT, 10, 0)
        lInc:SetDimensions(120, 24)
        lInc:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        lInc:SetFont("ZoFontGame")

        local lExp = WINDOW_MANAGER:CreateControl("$(parent)Exp", row, CT_LABEL)
        lExp:SetAnchor(LEFT, lInc, RIGHT, 20, 0)
        lExp:SetDimensions(120, 24)
        lExp:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        lExp:SetFont("ZoFontGame")

        local lNet = WINDOW_MANAGER:CreateControl("$(parent)Net", row, CT_LABEL)
        lNet:SetAnchor(LEFT, lExp, RIGHT, 20, 0)
        lNet:SetDimensions(120, 24)
        lNet:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        lNet:SetFont("ZoFontGameBold")

        ui.rows[i] = { row = row, day = lDay, date = lDate, inc = lInc, exp = lExp, net = lNet }
        y = y + 26
    end

    local botLine = WINDOW_MANAGER:CreateControl("$(parent)BotLine", parent, CT_BACKDROP)
    botLine:SetDimensions(590, 2)
    botLine:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, y + 8)
    botLine:SetCenterColor(0.3, 0.3, 0.3, 0.8)
    botLine:SetEdgeColor(0, 0, 0, 0)

    ui.totalLbl = WINDOW_MANAGER:CreateControl("$(parent)Tot", parent, CT_LABEL)
    ui.totalLbl:SetAnchor(CENTER, parent, TOPLEFT, 315, y + 32)
    ui.totalLbl:SetFont("ZoFontWinH3")

    weekUI = ui
end

local function UpdateWeekTab()
    if not weekUI then return end
    local sv = NC.savedVars
    local currentDailyKey = sv and sv.financeDailyDate or math.floor((GetTimeStamp() - 10800) / 86400)

    -- Вычисляем Понедельник текущей недели
    local now = GetTimeStamp()
    local tNow = os_date("*t", now)
    -- В os.date wday: 1 = Вс, 2 = Пн ... 7 = Сб
    local daysSinceMonday = (tNow.wday == 1 and 6 or (tNow.wday - 2))
    local mondayTs = now - (daysSinceMonday * 86400)

    local weekNet = 0

    local dayStringIds = {
        SI_NC_DAY_1, SI_NC_DAY_2, SI_NC_DAY_3, SI_NC_DAY_4, SI_NC_DAY_5, SI_NC_DAY_6, SI_NC_DAY_7
    }

    for i = 1, 7 do
        local r = weekUI.rows[i]
        local dayTs = mondayTs + (i - 1) * 86400
        local dayDateKey = math.floor((dayTs - 10800) / 86400)
        local tInfo = os_date("*t", dayTs)

        r.day:SetText(GetString(dayStringIds[i]))

        if dayDateKey == currentDailyKey then
            -- СЕГОДНЯ: берем живые данные
            local tInc, tExp = 0, 0
            local today = GetTodayData()
            if today then
                tInc = (today.income.loot or 0) + (today.income.quest or 0) + (today.income.trade or 0) + (today.income.other or 0)
                tExp = (today.expense.vendor or 0) + (today.expense.repair or 0) + (today.expense.travel or 0) + (today.expense.mail or 0) + (today.expense.guild or 0) + (today.expense.other or 0)
            end
            local tNet = tInc - tExp
            weekNet = weekNet + tNet

            r.date:SetText(string.format("%02d.%02d |c00FF00%s|r", tInfo.day, tInfo.month, GetString(SI_NC_FINANCE_TAG_TODAY)))
            r.inc:SetText(FormatGold(tInc, true))
            r.exp:SetText(FormatGold(-tExp, false))
            r.net:SetText(FormatGold(tNet, true))
        elseif dayDateKey < currentDailyKey then
            -- ПРОШЛЫЙ ДЕНЬ НЕДЕЛИ: ищем в архиве
            local h = FindHistoryDay(dayDateKey)
            if h then
                weekNet = weekNet + h.net
                r.date:SetText(string.format("%02d.%02d", tInfo.day, tInfo.month))
                r.inc:SetText(FormatGold(h.income, true))
                r.exp:SetText(FormatGold(-h.expense, false))
                r.net:SetText(FormatGold(h.net, true))
            else
                r.date:SetText(string.format("%02d.%02d", tInfo.day, tInfo.month))
                r.inc:SetText("|c555555-|r")
                r.exp:SetText("|c555555-|r")
                r.net:SetText("|c5555550|r")
            end
        else
            -- БУДУЩИЙ ДЕНЬ ЭТОЙ НЕДЕЛИ (еще не наступил)
            r.date:SetText(string.format("%02d.%02d", tInfo.day, tInfo.month))
            r.inc:SetText("|c555555-|r")
            r.exp:SetText("|c555555-|r")
            r.net:SetText("|c555555-|r")
        end
    end

    weekUI.totalLbl:SetText(GetString(SI_NC_FINANCE_WEEK_TOTAL) .. " " .. FormatGold(weekNet, true))
end

-- ---------------------------------------------------------
-- 3. ВКЛАДКА: КАЛЕНДАРНЫЙ МЕСЯЦ (С 1 ЧИСЛА)
-- ---------------------------------------------------------
local function CreateMonthTab(parent)
    local ui = { rows = {} }

    local header = WINDOW_MANAGER:CreateControl("$(parent)Hdr", parent, CT_LABEL)
    header:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, 10)
    header:SetFont("ZoFontWinH4")
    header:SetText("|c66F2FF" .. GetString(SI_NC_FINANCE_MONTH_HEADER) .. "|r")

    local y = 46
    for b = 1, 5 do
        local lbl = WINDOW_MANAGER:CreateControl("$(parent)B" .. b, parent, CT_LABEL)
        lbl:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, y)
        lbl:SetFont("ZoFontWinH5")
        ui.rows[b] = lbl
        y = y + 36
    end

    local botLine = WINDOW_MANAGER:CreateControl("$(parent)BotLine", parent, CT_BACKDROP)
    botLine:SetDimensions(590, 2)
    botLine:SetAnchor(TOPLEFT, parent, TOPLEFT, 20, y + 15)
    botLine:SetCenterColor(0.3, 0.3, 0.3, 0.8)
    botLine:SetEdgeColor(0, 0, 0, 0)

    ui.totalLbl = WINDOW_MANAGER:CreateControl("$(parent)Tot", parent, CT_LABEL)
    ui.totalLbl:SetAnchor(CENTER, parent, TOPLEFT, 315, y + 42)
    ui.totalLbl:SetFont("ZoFontWinH3")

    monthUI = ui
end

local function UpdateMonthTab()
    if not monthUI then return end
    local sv = NC.savedVars

    local now = GetTimeStamp()
    local tNow = os_date("*t", now)
    local currentMonth = tNow.month
    local currentYear = tNow.year
    local currentDailyKey = sv and sv.financeDailyDate or math.floor((now - 10800) / 86400)

    local brackets = {
        { startDay = 1,  endDay = 7 },
        { startDay = 8,  endDay = 14 },
        { startDay = 15, endDay = 21 },
        { startDay = 22, endDay = 28 },
        { startDay = 29, endDay = 31 },
    }

    local monthNet = 0

    for bIndex, brk in ipairs(brackets) do
        local bInc, bExp, bNet = 0, 0, 0

        for dayNum = brk.startDay, brk.endDay do
            -- Проверяем каждый день диапазона
            local tsCandidate = os.time({ year = currentYear, month = currentMonth, day = dayNum, hour = 12 })
            if tsCandidate then
                local candidateInfo = os_date("*t", tsCandidate)
                -- Убедимся, что день принадлежит этому месяцу (например, 31 число в апреле не существует)
                if candidateInfo.month == currentMonth then
                    local dKey = math.floor((tsCandidate - 10800) / 86400)

                    if dKey == currentDailyKey then
                        local tI, tE = 0, 0
                        local today = GetTodayData()
                        if today then
                            tI = (today.income.loot or 0) + (today.income.quest or 0) + (today.income.trade or 0) + (today.income.other or 0)
                            tE = (today.expense.vendor or 0) + (today.expense.repair or 0) + (today.expense.travel or 0) + (today.expense.mail or 0) + (today.expense.guild or 0) + (today.expense.other or 0)
                        end
                        bInc = bInc + tI
                        bExp = bExp + tE
                        bNet = bNet + (tI - tE)
                    elseif dKey < currentDailyKey then
                        local h = FindHistoryDay(dKey)
                        if h then
                            bInc = bInc + h.income
                            bExp = bExp + h.expense
                            bNet = bNet + h.net
                        end
                    end
                end
            end
        end

        monthNet = monthNet + bNet

        local strFormat = GetString(SI_NC_FINANCE_MONTH_WEEK_FMT)
        local formattedLine = string.format(strFormat, brk.startDay, brk.endDay, FormatGold(bNet, true), FormatGold(bInc, false), FormatGold(-bExp, false))
        monthUI.rows[bIndex]:SetText(formattedLine)
    end

    monthUI.totalLbl:SetText(GetString(SI_NC_FINANCE_MONTH_TOTAL) .. " " .. FormatGold(monthNet, true))
end

-- Переключение вкладок
local function SelectTab(tabIndex)
    currentTab = tabIndex
    for i = 1, 3 do
        tabButtons[i]:SetState((i == tabIndex) and BSTATE_PRESSED or BSTATE_NORMAL)
        tabViews[i]:SetHidden(i ~= tabIndex)
    end

    if tabIndex == 1 then
        if not todayUI then CreateTodayTab(tabViews[1]) end
        UpdateTodayTab()
    elseif tabIndex == 2 then
        if not weekUI then CreateWeekTab(tabViews[2]) end
        UpdateWeekTab()
    elseif tabIndex == 3 then
        if not monthUI then CreateMonthTab(tabViews[3]) end
        UpdateMonthTab()
    end
end

local function UpdateBankDisplay()
    if not bankLabel then return end
    local bankGold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_BANK) or 0
    bankLabel:SetText(string.format("|cAAAAAA%s|r |cFFD700%s|r", GetString(SI_NC_FINANCE_BANK_GOLD), FormatGold(bankGold, false)))
end

-- Создание главного окна
local function CreateFinanceWindow()
    if mainWindow then return end

    local frame = WINDOW_MANAGER:CreateTopLevelWindow("NecroCat_FinanceWindow")
    frame:SetDimensions(680, 420)
    frame:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    frame:SetMovable(true)
    frame:SetMouseEnabled(true)
    frame:SetClampedToScreen(true)
    frame:SetDrawTier(DT_HIGH)
    frame:SetHidden(true)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)BG", frame, CT_BACKDROP)
    bg:SetAnchorFill(frame)
    bg:SetCenterColor(0.03, 0.03, 0.03, 0.96)
    bg:SetEdgeColor(0.2, 0.8, 1, 0.6)

    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", frame, CT_LABEL)
    title:SetAnchor(TOPLEFT, frame, TOPLEFT, 20, 12)
    title:SetFont("ZoFontWinH3")
    title:SetText("|c66F2FF" .. GetString(SI_NC_FINANCE_TITLE) .. "|r")

    bankLabel = WINDOW_MANAGER:CreateControl("$(parent)BankGold", frame, CT_LABEL)
    bankLabel:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -42, 16)
    bankLabel:SetFont("ZoFontWinH4")

    local closeBtn = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Close", frame, "ZO_CloseButton")
    closeBtn:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -6, 6)
    closeBtn:SetHandler("OnClicked", function() frame:SetHidden(true) end)

    local tabStrings = { SI_NC_FINANCE_TAB_TODAY, SI_NC_FINANCE_TAB_WEEK, SI_NC_FINANCE_TAB_MONTH }
    local tabX = 20
    for i = 1, 3 do
        local btn = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Tab" .. i, frame, "ZO_DefaultButton")
        btn:SetDimensions(150, 28)
        btn:SetAnchor(TOPLEFT, frame, TOPLEFT, tabX, 44)
        btn:SetText(GetString(tabStrings[i]))
        btn:SetHandler("OnClicked", function() SelectTab(i) end)
        tabButtons[i] = btn
        tabX = tabX + 160

        local view = WINDOW_MANAGER:CreateControl("$(parent)View" .. i, frame, CT_CONTROL)
        view:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, 80)
        view:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, 0, 0)
        view:SetHidden(true)
        tabViews[i] = view
    end

    mainWindow = frame
end

function NC.Finance.ToggleWindow()
    if not mainWindow then
        CreateFinanceWindow()
    end
    if not mainWindow then return end

    local willShow = mainWindow:IsHidden()
    mainWindow:SetHidden(not willShow)
    if willShow then
        UpdateBankDisplay()
        SelectTab(currentTab or 1)
    end
end

-- Перехват изменения золота
local function OnMoneyUpdate(_, newMoney, oldMoney, reason)
    local sv = NC.savedVars
    if not sv or not sv.financeTrackerEnabled then return end

    if reason == CURRENCY_CHANGE_REASON_BANK_DEPOSIT or reason == CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL then
        UpdateBankDisplay()
        return
    end

    CheckDailyRollover()
    local today = GetTodayData()
    if not today then return end

    local diff = newMoney - oldMoney
    if diff == 0 then return end

    if diff > 0 then
        if reason == CURRENCY_CHANGE_REASON_LOOT
            or reason == CURRENCY_CHANGE_REASON_LOOT_CURRENCY_CONTAINER
            or reason == CURRENCY_CHANGE_REASON_LOOT_STOLEN
            or reason == CURRENCY_CHANGE_REASON_PICKPOCKET
            or reason == CURRENCY_CHANGE_REASON_KILL then
            today.income.loot = today.income.loot + diff
        elseif reason == CURRENCY_CHANGE_REASON_QUESTREWARD
            or reason == CURRENCY_CHANGE_REASON_ACHIEVEMENT
            or reason == CURRENCY_CHANGE_REASON_REWARD
            or reason == CURRENCY_CHANGE_REASON_ANTIQUITY_REWARD
            or reason == CURRENCY_CHANGE_REASON_BATTLEGROUND
            or reason == CURRENCY_CHANGE_REASON_MEDAL
            or reason == CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD
            or reason == CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD then
            today.income.quest = today.income.quest + diff
        elseif reason == CURRENCY_CHANGE_REASON_VENDOR
            or reason == CURRENCY_CHANGE_REASON_SELL_STOLEN
            or reason == CURRENCY_CHANGE_REASON_TRADE
            or reason == CURRENCY_CHANGE_REASON_MAIL
            or reason == CURRENCY_CHANGE_REASON_CASH_ON_DELIVERY
            or reason == CURRENCY_CHANGE_REASON_TRADINGHOUSE_REFUND then
            today.income.trade = today.income.trade + diff
        else
            today.income.other = today.income.other + diff
        end
    else
        local spent = math.abs(diff)
        if reason == CURRENCY_CHANGE_REASON_VENDOR_REPAIR then
            today.expense.repair = today.expense.repair + spent
        elseif reason == CURRENCY_CHANGE_REASON_TRAVEL_GRAVEYARD
            or reason == CURRENCY_CHANGE_REASON_STUCK then
            today.expense.travel = today.expense.travel + spent
        elseif reason == CURRENCY_CHANGE_REASON_VENDOR
            or reason == CURRENCY_CHANGE_REASON_BUYBACK
            or reason == CURRENCY_CHANGE_REASON_VENDOR_LAUNDER
            or reason == CURRENCY_CHANGE_REASON_TRADINGHOUSE_PURCHASE
            or reason == CURRENCY_CHANGE_REASON_TRADE then
            today.expense.vendor = today.expense.vendor + spent
        elseif reason == CURRENCY_CHANGE_REASON_MAIL
            or reason == CURRENCY_CHANGE_REASON_TRADINGHOUSE_LISTING
            or reason == CURRENCY_CHANGE_REASON_CASH_ON_DELIVERY then
            today.expense.mail = today.expense.mail + spent
        elseif reason == CURRENCY_CHANGE_REASON_GUILD_BANK_DEPOSIT
            or reason == CURRENCY_CHANGE_REASON_EDIT_GUILD_HERALDRY
            or reason == CURRENCY_CHANGE_REASON_GUILD_TABARD
            or reason == CURRENCY_CHANGE_REASON_GUILD_FORWARD_CAMP then
            today.expense.guild = today.expense.guild + spent
        else
            today.expense.other = today.expense.other + spent
        end
    end

    UpdateBankDisplay()
    if mainWindow and not mainWindow:IsHidden() and currentTab == 1 then
        UpdateTodayTab()
    end
end

function NC.InitFinance()
    local sv = NC.savedVars
    if not sv or not sv.financeTrackerEnabled then
        return
    end

    CheckDailyRollover()
    EVENT_MANAGER:RegisterForEvent("NecroCat_Finance_Money", EVENT_MONEY_UPDATE, OnMoneyUpdate)
    EVENT_MANAGER:RegisterForEvent("NecroCat_Finance_Load", EVENT_PLAYER_ACTIVATED, CheckDailyRollover)
end