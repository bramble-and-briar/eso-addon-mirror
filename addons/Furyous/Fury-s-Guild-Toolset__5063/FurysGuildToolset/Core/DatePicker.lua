-- A calendar date and time picker. ESO has no calendar control, so this is a small window of our own:
-- a month grid to click a day on, hour and minute buttons, AM / PM, and a line saying exactly what you
-- picked. All times are your local time, like the rest of the raffle. The raffle uses it for when
-- ticket sales start and end.

local GT = FurysGuildToolset
local U = GT.Util
local DP = {}
GT.DatePicker = DP

local MONTHS = { GetString(SI_FURYSGUILDTOOLSET_JANUARY), GetString(SI_FURYSGUILDTOOLSET_FEBRUARY), GetString(SI_FURYSGUILDTOOLSET_MARCH),
    GetString(SI_FURYSGUILDTOOLSET_APRIL), GetString(SI_FURYSGUILDTOOLSET_MAY), GetString(SI_FURYSGUILDTOOLSET_JUNE),
    GetString(SI_FURYSGUILDTOOLSET_JULY), GetString(SI_FURYSGUILDTOOLSET_AUGUST), GetString(SI_FURYSGUILDTOOLSET_SEPTEMBER),
    GetString(SI_FURYSGUILDTOOLSET_OCTOBER), GetString(SI_FURYSGUILDTOOLSET_NOVEMBER), GetString(SI_FURYSGUILDTOOLSET_DECEMBER) }
local WEEKDAYS = { GetString(SI_FURYSGUILDTOOLSET_SU), GetString(SI_FURYSGUILDTOOLSET_MO), GetString(SI_FURYSGUILDTOOLSET_TU),
    GetString(SI_FURYSGUILDTOOLSET_WE), GetString(SI_FURYSGUILDTOOLSET_TH), GetString(SI_FURYSGUILDTOOLSET_FR),
    GetString(SI_FURYSGUILDTOOLSET_SA) }
local WEEKDAY_NAMES = { GetString(SI_FURYSGUILDTOOLSET_SUNDAY), GetString(SI_FURYSGUILDTOOLSET_MONDAY),
    GetString(SI_FURYSGUILDTOOLSET_TUESDAY), GetString(SI_FURYSGUILDTOOLSET_WEDNESDAY), GetString(SI_FURYSGUILDTOOLSET_THURSDAY),
    GetString(SI_FURYSGUILDTOOLSET_FRIDAY), GetString(SI_FURYSGUILDTOOLSET_SATURDAY) }
local DAYS_IN = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
local CELL_W, CELL_H, GAP = 44, 32, 4
local LEFT_X = 20
local MINUTE_STEP = 5

local function IsLeap(y)
    return (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
end

local function DaysIn(y, m)
    if m == 2 and IsLeap(y) then return 29 end
    return DAYS_IN[m]
end

-- 1 = Sunday. Noon keeps daylight saving changes out of it.
local function Weekday(y, m, d)
    return os.date("*t", os.time({ year = y, month = m, day = d, hour = 12 })).wday
end

-- "Monday, December 1, 8:00 PM" (with the 24-hour clock picked in Fury's Command Center)
local function LongDate(ts)
    local text = GT.Theme.OsDate("%A, %B %d, ", ts):gsub(" 0(%d)", " %1")
    return text .. GT.Theme.Time(ts)
end

-- "1 day 4 hours", "3 hours 20 minutes", "12 minutes"
local function Span(seconds)
    seconds = math.max(0, seconds)
    local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
    -- The plural is its own text in each language (no English "s" added).
    local function Part(n, one, many) return n == 1 and string.format("%d %s", n, GetString(one)) or string.format(GetString(many), n) end
    local function Day(n) return Part(n, SI_FURYSGUILDTOOLSET_DAY, SI_FURYSGUILDTOOLSET_SPAN_DAYS) end
    local function Hour(n) return Part(n, SI_FURYSGUILDTOOLSET_HOUR, SI_FURYSGUILDTOOLSET_SPAN_HOURS) end
    local function Minute(n) return Part(n, SI_FURYSGUILDTOOLSET_MINUTE, SI_FURYSGUILDTOOLSET_SPAN_MINUTES) end
    if d > 0 then return h > 0 and (Day(d) .. " " .. Hour(h)) or Day(d) end
    if h > 0 then return m > 0 and (Hour(h) .. " " .. Minute(m)) or Hour(h) end
    return Minute(m)
end

function DP:Value()
    return os.time({ year = self.pickY, month = self.pickM, day = self.pickD, hour = self.hour, min = self.minute, sec = 0 })
end

local function AddMonthRow(self, T, win, Label, Button)
    -- Month row: < December 2026 >
    local prev = Button("Prev", "<", 44, GetString(SI_FURYSGUILDTOOLSET_THE_MONTH_BEFORE), function() self:ShiftMonth(-1) end)
    prev:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_X, 50)
    local nextMonth = Button("Next", ">", 44, GetString(SI_FURYSGUILDTOOLSET_THE_MONTH_AFTER), function() self:ShiftMonth(1) end)
    nextMonth:SetAnchor(TOPRIGHT, win, TOPLEFT, LEFT_X + 7 * CELL_W + 6 * GAP, 50)
    local month = Label("Month", "", LibFury.FONT_18_THICK, T.VIOLET)
    month:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    month:SetAnchor(LEFT, prev, RIGHT, 4, 0)
    month:SetAnchor(RIGHT, nextMonth, LEFT, -4, 0)
    self.monthLabel = month
end

local function AddWeekdays(T, win, Label)
    -- Su Mo Tu ... column headers.
    for i, name in ipairs(WEEKDAYS) do
        local head = Label("Head" .. i, name, LibFury.FONT_16, T.BLUE)
        head:SetDimensions(CELL_W, 20)
        head:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        head:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_X + (i - 1) * (CELL_W + GAP), 88)
    end
end

local function AddDayCells(self, T, win)
    -- Six weeks of day cells.
    local function CellEnter(control)
        if not control.day then return end
        control.hover = true
        self:PaintCell(control)
        local when = string.format("%s, %s %d", WEEKDAY_NAMES[Weekday(self.viewY, self.viewM, control.day)], MONTHS[self.viewM],
            control.day)
        T.ShowTip(control,
            string.format(GetString(control.usable and SI_FURYSGUILDTOOLSET_PICK_DATE
                or SI_FURYSGUILDTOOLSET_DATE_CAN_T_BE_PICKED_IT_S),
                when))
    end
    local function CellExit(control)
        control.hover = false
        self:PaintCell(control)
        T.HideTip()
    end
    local function CellUp(control, button, upInside)
        if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or not control.day or not control.usable then
            return
        end
        self.pickY, self.pickM, self.pickD = self.viewY, self.viewM, control.day
        PlaySound(SOUNDS.DEFAULT_CLICK)
        self:Refresh()
    end
    self.cells = {}
    for i = 1, 42 do
        local cell = LibFury.Make("$(parent)Day" .. i, win, "Control",
            { OnMouseEnter = CellEnter, OnMouseExit = CellExit, OnMouseUp = CellUp })
        cell:SetDimensions(CELL_W, CELL_H)
        local col, row = (i - 1) % 7, math.floor((i - 1) / 7)
        cell:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_X + col * (CELL_W + GAP), 112 + row * (CELL_H + GAP))
        cell:SetMouseEnabled(true)
        local bg = T.Rect("$(parent)Bg", cell, T.STRIPE, DL_CONTROLS, 1)
        bg:SetAnchorFill(cell)
        local label = WINDOW_MANAGER:CreateControl("$(parent)Text", cell, CT_LABEL)
        label:SetFont(GT.Theme.Font(LibFury.FONT_18))
        label:SetAnchorFill(cell)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetDrawLayer(DL_CONTROLS)
        label:SetDrawLevel(2)
        cell.bg, cell.label = bg, label
        self.cells[i] = cell
    end
end

local function AddTime(self, T, win, tip, Label, Button, timeY)
    local timeLabel = Label("TimeLabel", GetString(SI_FURYSGUILDTOOLSET_TIME), LibFury.FONT_18, T.SUB)
    timeLabel:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_X, timeY + 4)
    local function Value(name, tipText, onWheel)
        local value = Label(name, "", LibFury.FONT_18_THICK, T.TEXT)
        value:SetDimensions(36, 28)
        value:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        value:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        value:SetMouseEnabled(true)
        value:SetHandler("OnMouseWheel", function(_, delta) onWheel(delta > 0 and 1 or -1) end)
        tip(value, tipText)
        return value
    end
    local hourDown = Button("HourDown", "-", 30, GetString(SI_FURYSGUILDTOOLSET_ONE_HOUR_EARLIER), function() self:ShiftHour(-1) end)
    hourDown:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_X + 46, timeY)
    local hour = Value("Hour", GetString(SI_FURYSGUILDTOOLSET_THE_HOUR_SCROLL_THE_MOUSE_WHEEL), function(step) self:ShiftHour(step) end)
    hour:SetAnchor(LEFT, hourDown, RIGHT, 2, 0)
    local hourUp = Button("HourUp", "+", 30, GetString(SI_FURYSGUILDTOOLSET_ONE_HOUR_LATER), function() self:ShiftHour(1) end)
    hourUp:SetAnchor(LEFT, hour, RIGHT, 2, 0)
    local colon = Label("Colon", ":", LibFury.FONT_18_THICK, T.TEXT)
    colon:SetAnchor(LEFT, hourUp, RIGHT, 6, 0)
    local minuteDown = Button("MinuteDown", "-", 30, string.format(GetString(SI_FURYSGUILDTOOLSET_MINUTES_EARLIER), MINUTE_STEP),
        function() self:ShiftMinute(-1) end)
    minuteDown:SetAnchor(LEFT, colon, RIGHT, 6, 0)
    local minute = Value("Minute", string.format(GetString(SI_FURYSGUILDTOOLSET_THE_MINUTES_IN_STEPS_OF_SCROLL), MINUTE_STEP),
        function(step) self:ShiftMinute(step) end)
    minute:SetAnchor(LEFT, minuteDown, RIGHT, 2, 0)
    local minuteUp = Button("MinuteUp", "+", 30, string.format(GetString(SI_FURYSGUILDTOOLSET_MINUTES_LATER), MINUTE_STEP),
        function() self:ShiftMinute(1) end)
    minuteUp:SetAnchor(LEFT, minute, RIGHT, 2, 0)
    local ampm = Button("AmPm", "PM", 56, GetString(SI_FURYSGUILDTOOLSET_SWITCHES_BETWEEN_AM_AND_PM), function()
        self.hour = (self.hour + 12) % 24
        self:Refresh()
    end)
    ampm:SetAnchor(LEFT, minuteUp, RIGHT, 8, 0)
    self.hourLabel, self.minuteLabel, self.ampmButton = hour, minute, ampm
end

local function AddBottom(self, T, win, tip, Label, Button, timeY)
    -- What you picked, or why it can't be used.
    local summary = Label("Summary", "", LibFury.FONT_18, T.TEXT)
    summary:SetDimensions(7 * CELL_W + 6 * GAP, 50)
    summary:SetAnchor(TOPLEFT, win, TOPLEFT, LEFT_X, timeY + 40)
    self.summary = summary

    local ok = Button("Ok", GetString(SI_FURYSGUILDTOOLSET_SET), 170, "", function() self:Accept() end)
    ok:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, LEFT_X, -16)
    tip(ok, function() return self.opts and self.opts.okTip or GetString(SI_FURYSGUILDTOOLSET_USES_THE_DATE_AND_TIME_YOU) end)
    local cancel = Button("Cancel", GetString(SI_CANCEL), 130, GetString(SI_FURYSGUILDTOOLSET_CLOSES_THE_CALENDAR_NOTHING_CHANGES),
        function() self:Close() end)
    cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -LEFT_X, -16)
    self.okButton = ok
    return win
end

function DP:Build()
    if self.win then return self.win end
    local T = GT.Theme
    local win = FurysGuildToolset_DatePicker
    SCENE_MANAGER:RegisterTopLevel(win, false)
    self.win = win
    local tip = GT.Report.SetTip

    local function Label(name, text, font, color)
        local label = WINDOW_MANAGER:CreateControl("$(parent)" .. name, win, CT_LABEL)
        label:SetFont(GT.Theme.Font(font or LibFury.FONT_18))
        label:SetText(text or "")
        T.Paint(label, color or T.TEXT)
        return label
    end
    local function Button(name, text, width, tipText, fn)
        local button = GT.Theme.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("$(parent)" .. name, win, "ZO_DefaultButton"))
        button:SetDimensions(width, 28)
        button:SetText(text)
        button:SetHandler("OnClicked", fn)
        tip(button, tipText)
        return button
    end
    AddMonthRow(self, T, win, Label, Button)
    AddWeekdays(T, win, Label)
    AddDayCells(self, T, win)

    -- Time: [-] 8 [+] : [-] 00 [+] [PM]
    local timeY = 112 + 6 * (CELL_H + GAP) + 10
    AddTime(self, T, win, tip, Label, Button, timeY)
    return AddBottom(self, T, win, tip, Label, Button, timeY)
end

function DP:PaintCell(cell)
    local T = GT.Theme
    if not cell.day then
        cell.bg:SetHidden(true)
        cell.label:SetText("")
        return
    end
    cell.bg:SetHidden(false)
    local picked = self.viewY == self.pickY and self.viewM == self.pickM and cell.day == self.pickD
    if picked then
        T.Paint(cell.bg, T.SELECT)
    elseif cell.hover and cell.usable then
        T.Paint(cell.bg, T.HOVER)
    else
        T.Paint(cell.bg, T.STRIPE)
    end
    cell.label:SetText(tostring(cell.day))
    if not cell.usable then
        T.Paint(cell.label, T.MUTED)
        cell.label:SetAlpha(0.5)
    else
        cell.label:SetAlpha(1)
        T.Paint(cell.label, cell.today and T.VIOLET or T.TEXT)
    end
end

function DP:Refresh()
    local T = GT.Theme
    local y, m = self.viewY, self.viewM
    self.monthLabel:SetText(string.format("%s %d", MONTHS[m], y))
    local first = Weekday(y, m, 1)
    local count = DaysIn(y, m)
    local now = os.date("*t", GetTimeStamp())
    local minTs = self.opts.min
    for i, cell in ipairs(self.cells) do
        local day = i - first + 1
        if day >= 1 and day <= count then
            cell.day = day
            cell.today = now.year == y and now.month == m and now.day == day
            -- A day can be picked while any part of it is at or after the earliest time.
            cell.usable = not minTs or os.time({ year = y, month = m, day = day, hour = 23, min = 59, sec = 59 }) >= minTs
        else
            cell.day, cell.today, cell.usable = nil, false, false
        end
        self:PaintCell(cell)
    end

    -- With the 24-hour clock the hour runs 0 to 23 and the AM / PM button is put away.
    local clock24 = T.Clock24()
    local h12 = self.hour % 12
    if h12 == 0 then h12 = 12 end
    self.hourLabel:SetText(clock24 and string.format("%02d", self.hour) or tostring(h12))
    self.ampmButton:SetHidden(clock24)
    self.minuteLabel:SetText(string.format("%02d", self.minute))
    self.ampmButton:SetText(self.hour < 12 and "AM" or "PM")

    local ts = self:Value()
    local problem = self.opts.check and self.opts.check(ts)
    local line = string.format("%s: %s", self.opts.what or GetString(SI_FURYSGUILDTOOLSET_PICKED), LongDate(ts))
    if problem then
        self.summary:SetText(line .. "\n" .. problem)
        T.Paint(self.summary, T.BAD)
    else
        local now = GetTimeStamp()
        local when = ts >= now and string.format(GetString(SI_FURYSGUILDTOOLSET_IN_TIME), Span(ts - now))
            or string.format(GetString(SI_FURYSGUILDTOOLSET_TIME_AGO), Span(now - ts))
        self.summary:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_LOCAL_TIME), line, when))
        T.Paint(self.summary, T.TEXT)
    end
    self.okButton:SetEnabled(not problem)
end

function DP:ShiftMonth(step)
    local m = self.viewM + step
    local y = self.viewY
    if m < 1 then
        m, y = 12, y - 1
    elseif m > 12 then
        m, y = 1, y + 1
    end
    self.viewY, self.viewM = y, m
    self:Refresh()
end

function DP:ShiftHour(step)
    self.hour = (self.hour + step) % 24
    self:Refresh()
end

function DP:ShiftMinute(step)
    self.minute = (self.minute + step * MINUTE_STEP) % 60
    self:Refresh()
end

function DP:Open(opts)
    local win = self:Build()
    self.opts = opts
    win:GetNamedChild("Title"):SetText(opts.title or GetString(SI_FURYSGUILDTOOLSET_PICK_A_DATE_AND_TIME))
    self.okButton:SetText(opts.okText or GetString(SI_FURYSGUILDTOOLSET_SET))
    local t = os.date("*t", opts.value or GetTimeStamp())
    self.pickY, self.pickM, self.pickD = t.year, t.month, t.day
    self.viewY, self.viewM = t.year, t.month
    self.hour = t.hour
    self.minute = math.floor(t.min / MINUTE_STEP) * MINUTE_STEP
    self:Refresh()
    U.ShowOnTop(win)
end

function DP:Accept()
    local ts = self:Value()
    local problem = self.opts.check and self.opts.check(ts)
    if problem then
        U.Alert(problem)
        return
    end
    local onPick = self.opts.onPick
    self:Close()
    onPick(ts)
end

function DP:Close()
    if self.win then SCENE_MANAGER:HideTopLevel(self.win) end
end
