-- Calendar tab, its panel: the month with its day boxes and the details of an event. See Calendar.lua.

local GT = FurysGuildToolset
local Cal = GT.Calendar
local I = Cal.inner
local KINDS, OTHER, DayKey, ClockText, Relative = I.KINDS, I.OTHER, I.DayKey, I.ClockText, I.Relative

local HELPER_URL = "https://toolset.furyous.me/windows-tools/"
local DETAIL_W = 330
local GAP = 3
local HEAD_H = 34          -- month name row
local DOW_H = 22           -- weekday names row
local SLOT_H = 19          -- one event line in a day box
local MAX_SLOTS = 4
local DESC_LINES = 10      -- lines of the hint shown when no event is picked
local DESC_LINES_MIN = 3   -- event text: at least this many, more when there is room
local DETAIL_GAPS = 38     -- all the gaps between the texts of the details box
local DETAIL_BUTTONS = 86  -- its two rows of buttons with the room around them

local MONTH_DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
local function DaysIn(y, m)
    if m == 2 and ((y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0) then return 29 end
    return MONTH_DAYS[m]
end

-- The panel (Month view)

-- own: mouse handlers for LibFury.Make, for labels made in a loop.
local function Label(name, parent, font, color, own)
    local T = GT.Theme
    local label = own and LibFury.Make(name, parent, "Label", own) or WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T.FONT_BODY)
    T.Paint(label, color or T.TEXT)
    return label
end

local function Box(name, parent)
    local back = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    back:SetEdgeTexture("", 1, 1, 1, 0)
    back:SetCenterColor(0, 0, 0, 0)   -- a game backdrop starts solid white
    return back
end

local function HexColor(hex, a)
    local c = ZO_ColorDef:New(hex)
    local r, g, b = c:UnpackRGB()
    return r, g, b, a or 1
end

local function AddMonthRow(self, T, root, ui)
    -- Month row: < December 2026 > Today ... legend
    ui.prev = T.Button("$(parent)Prev", root, "<", function() self:StepMonth(-1) end, GetString(SI_FURYSGUILDTOOLSET_CAL_PREV_TIP))
    ui.prev:SetDimensions(36, 28)
    ui.prev:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 2)
    ui.title = Label("$(parent)Month", root, T.FONT_SECTION, T.VIOLET)
    ui.title:SetDimensions(220, 30)
    ui.title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    ui.title:SetAnchor(LEFT, ui.prev, RIGHT, 6, 0)
    ui.next = T.Button("$(parent)Next", root, ">", function() self:StepMonth(1) end, GetString(SI_FURYSGUILDTOOLSET_CAL_NEXT_TIP))
    ui.next:SetDimensions(36, 28)
    ui.next:SetAnchor(LEFT, ui.title, RIGHT, 6, 0)
    ui.today = T.Button("$(parent)Today", root, GetString(SI_FURYSGUILDTOOLSET_CAL_TODAY), function() self:GoToday() end,
        GetString(SI_FURYSGUILDTOOLSET_CAL_TODAY_TIP))
    ui.today:SetDimensions(90, 28)
    ui.today:SetAnchor(LEFT, ui.next, RIGHT, 10, 0)
    -- Legend, right to left so it ends at the grid's right edge.
    ui.legend = Label("$(parent)Legend", root, T.FONT_SMALL, T.SUB)
    local parts = {}
    for _, k in ipairs(KINDS) do parts[#parts + 1] = "|c" .. k.hex .. k.label .. "|r" end
    parts[#parts + 1] = "|c" .. OTHER.hex .. OTHER.label .. "|r"
    ui.legend:SetText(table.concat(parts, "   "))
end

local function AddWeekdays(T, root, ui)
    -- Weekday names, starting on Sunday like sesh. (The game's own weekday names exist only at
    -- character select, so they come from GT's language files.)
    local dowNames = { GetString(SI_FURYSGUILDTOOLSET_SUNDAY), GetString(SI_FURYSGUILDTOOLSET_MONDAY),
        GetString(SI_FURYSGUILDTOOLSET_TUESDAY),
        GetString(SI_FURYSGUILDTOOLSET_WEDNESDAY), GetString(SI_FURYSGUILDTOOLSET_THURSDAY), GetString(SI_FURYSGUILDTOOLSET_FRIDAY),
            GetString(SI_FURYSGUILDTOOLSET_SATURDAY) }
    for i = 1, 7 do
        local d = Label("$(parent)Dow" .. i, root, T.FONT_SMALL, T.BLUE)
        d:SetText(dowNames[i])
        ui.dows[i] = d
    end
end

local function AddDayBoxes(self, T, root, ui)
    -- 42 day boxes (6 weeks), each with a day number and up to MAX_SLOTS event lines.
    ui.mark = T.Rect("$(parent)Mark", root, T.SELECT, DL_CONTROLS, 2)   -- under the chosen event line
    ui.mark:SetHidden(true)
    local function SlotEnter(control)
        local ev = control.furySlot.ev
        if not ev then return end
        self.hover = ev
        self:UpdateDetails()
    end
    local function SlotExit()
        self.hover = nil
        self:UpdateDetails()
    end
    local function SlotUp(control, button, upInside)
        local ev = control.furySlot.ev
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT and ev then
            self.selected = ev.key
            self:UpdatePanel()
        end
    end
    for i = 1, 42 do
        local cell = { slots = {} }
        cell.back = Box("$(parent)Cell" .. i, root)
        cell.num = Label("$(parent)Cell" .. i .. "Num", cell.back, T.FONT_SMALL, T.SUB)
        cell.num:SetAnchor(TOPLEFT, cell.back, TOPLEFT, 5, 2)
        cell.more = Label("$(parent)Cell" .. i .. "More", cell.back, T.FONT_SMALL, T.MUTED)
        cell.more:SetAnchor(TOPRIGHT, cell.back, TOPRIGHT, -5, 2)
        for s = 1, MAX_SLOTS do
            local slot = {}
            slot.bar = T.Rect("$(parent)Cell" .. i .. "Bar" .. s, cell.back, T.VIOLET, DL_CONTROLS, 3)
            slot.label = Label("$(parent)Cell" .. i .. "Ev" .. s, cell.back, T.FONT_SMALL, T.TEXT,
                { OnMouseEnter = SlotEnter, OnMouseExit = SlotExit, OnMouseUp = SlotUp })
            slot.label.furySlot = slot
            slot.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            slot.label:SetMaxLineCount(1)
            slot.label:SetMouseEnabled(true)
            cell.slots[s] = slot
        end
        ui.cells[i] = cell
    end
end

local function AddDetails(T, root, ui, P)
    -- Details on the right.
    local d = Box("$(parent)Details", root)
    ui.details = d
    d:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 2)
    d:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, 0)
    d:SetWidth(DETAIL_W)
    d:SetCenterColor(0, 0, 0, 0.35)   -- a dark shade over the window's worn texture, like the day boxes
    ui.dTitle = Label("$(parent)Title", d, T.FONT_HEADER, T.VIOLET)
    ui.dTitle:SetAnchor(TOPLEFT, d, TOPLEFT, 12, 10)
    ui.dTitle:SetWidth(DETAIL_W - 24)
    ui.dWhen = Label("$(parent)When", d, T.FONT_BODY, T.TEXT)
    ui.dWhen:SetAnchor(TOPLEFT, ui.dTitle, BOTTOMLEFT, 0, 6)
    ui.dWhen:SetWidth(DETAIL_W - 24)
    ui.dWhere = Label("$(parent)Where", d, T.FONT_SMALL, T.MUTED)
    ui.dWhere:SetAnchor(TOPLEFT, ui.dWhen, BOTTOMLEFT, 0, 4)
    ui.dWhere:SetWidth(DETAIL_W - 24)
    ui.dDesc = Label("$(parent)Desc", d, T.FONT_SMALL, T.SUB)
    ui.dDesc:SetAnchor(TOPLEFT, ui.dWhere, BOTTOMLEFT, 0, 8)
    ui.dDesc:SetWidth(DETAIL_W - 24)
    ui.dDesc:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    ui.dDesc:SetMaxLineCount(DESC_LINES)
    ui.dSign = Label("$(parent)Sign", d, T.FONT_SMALL, T.SUB)
    ui.dSign:SetAnchor(TOPLEFT, ui.dDesc, BOTTOMLEFT, 0, 10)
    ui.dSign:SetWidth(DETAIL_W - 24)

    P.d = d
end

-- The buttons under the details.
local function AddDetailButtons(self, T, ui, P)
    local d = P.d

    local function Btn(id, text, tip, fn, kind)
        local b = T.Button("$(parent)" .. id, d, text, fn, tip, kind)
        b:SetDimensions((DETAIL_W - 30) / 2, 30)
        return b
    end
    ui.bOpen = Btn("Open", GetString(SI_FURYSGUILDTOOLSET_CAL_OPEN_IN_EVENTS), GetString(SI_FURYSGUILDTOOLSET_CAL_OPEN_IN_EVENTS_TIP),
        function() self:OpenInEvents() end, "main")
    ui.bChat = Btn("Chat", GetString(SI_FURYSGUILDTOOLSET_CAL_POST_IN_GUILD_CHAT),
        GetString(SI_FURYSGUILDTOOLSET_CAL_POST_IN_GUILD_CHAT_TIP), function() self:PostEvent() end)
    ui.bDiscord = Btn("Discord", GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), GetString(SI_FURYSGUILDTOOLSET_CAL_COPY_FOR_DISCORD_TIP),
        function() self:CopyEventForDiscord() end)
    ui.bInvite = Btn("Invite", GetString(SI_FURYSGUILDTOOLSET_CAL_INVITE_SIGNED_UP),
        GetString(SI_FURYSGUILDTOOLSET_CAL_INVITE_SIGNED_UP_TIP), function() self:InviteSignedUp() end)
    ui.bDiscord:SetAnchor(BOTTOMLEFT, d, BOTTOMLEFT, 10, -10)
    ui.bInvite:SetAnchor(LEFT, ui.bDiscord, RIGHT, 10, 0)
    ui.bOpen:SetAnchor(BOTTOMLEFT, ui.bDiscord, TOPLEFT, 0, -8)
    ui.bChat:SetAnchor(LEFT, ui.bOpen, RIGHT, 10, 0)
    -- With no events yet: how to set it up.
    ui.bLink = Btn("Link", GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK), GetString(SI_FURYSGUILDTOOLSET_CAL_SESH_LINK_TIP),
        function() self:AskLink() end, "main")
    ui.bHelper = Btn("Helper", GetString(SI_FURYSGUILDTOOLSET_CAL_GET_HELPER), GetString(SI_FURYSGUILDTOOLSET_CAL_GET_HELPER_TIP),
        function() RequestOpenUnsafeURL(HELPER_URL) end)
    ui.bLink:SetAnchor(BOTTOMLEFT, d, BOTTOMLEFT, 10, -10)
    ui.bHelper:SetAnchor(LEFT, ui.bLink, RIGHT, 10, 0)
end

function Cal:BuildPanel(parent)
    local P = {}
    local T = GT.Theme
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_CalendarPanel", parent, CT_CONTROL)
    local ui = { root = root, cells = {}, dows = {} }
    self.ui = ui
    AddMonthRow(self, T, root, ui)
    AddWeekdays(T, root, ui)
    AddDayBoxes(self, T, root, ui)
    AddDetails(T, root, ui, P)
    AddDetailButtons(self, T, ui, P)

    root:SetHandler("OnRectChanged", function() if not root:IsHidden() then self:Layout() end end)
    ui.done = true
end

-- Places the day boxes for the panel's size: 5 or 6 weeks, as many event lines as fit.
function Cal:Layout()
    local ui = self.ui
    if not (ui and ui.done) then return end
    local w, h = ui.root:GetWidth(), ui.root:GetHeight()
    if w < 200 or h < 200 then return end
    local gridW = w - DETAIL_W - 14
    local cellW = math.floor((gridW - 6 * GAP) / 7)
    local weeks = self.weeks or 5
    local top = HEAD_H + DOW_H
    local cellH = math.floor((h - top - (weeks - 1) * GAP) / weeks)
    ui.legend:ClearAnchors()
    ui.legend:SetAnchor(RIGHT, ui.root, TOPLEFT, cellW * 7 + 6 * GAP, 17)
    for i = 1, 7 do
        local dow = ui.dows[i]
        dow:ClearAnchors()
        dow:SetAnchor(TOPLEFT, ui.root, TOPLEFT, (i - 1) * (cellW + GAP) + 5, HEAD_H)
        dow:SetDimensions(cellW - 8, DOW_H)
        dow:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    local slots = zo_clamp(math.floor((cellH - 22) / SLOT_H), 0, MAX_SLOTS)
    self.slotsShown = slots
    for i, cell in ipairs(ui.cells) do
        local row, col = math.floor((i - 1) / 7), (i - 1) % 7
        cell.back:ClearAnchors()
        cell.back:SetAnchor(TOPLEFT, ui.root, TOPLEFT, col * (cellW + GAP), top + row * (cellH + GAP))
        cell.back:SetDimensions(cellW, cellH)
        cell.back:SetHidden(row >= weeks)
        for s, slot in ipairs(cell.slots) do
            slot.bar:ClearAnchors()
            slot.bar:SetAnchor(TOPLEFT, cell.back, TOPLEFT, 4, 21 + (s - 1) * SLOT_H)
            slot.bar:SetDimensions(3, SLOT_H - 3)
            slot.label:ClearAnchors()
            slot.label:SetAnchor(TOPLEFT, cell.back, TOPLEFT, 10, 20 + (s - 1) * SLOT_H)
            slot.label:SetDimensions(cellW - 14, SLOT_H)
        end
    end
    self:FillGrid()
end

function Cal:FillGrid()
    local ui = self.ui
    local T = GT.Theme
    local guildId = self:Guild()
    local mo = self:Month()
    local first = os.date("*t", os.time({ year = mo.y, month = mo.m, day = 1, hour = 12 })).wday   -- 1 = Sunday
    local days = DaysIn(mo.y, mo.m)
    local weeks = math.ceil((first - 1 + days) / 7)
    if weeks ~= self.weeks then self.weeks = weeks; self:Layout(); return end
    ui.title:SetText(GT.Theme.OsDate("%B %Y", os.time({ year = mo.y, month = mo.m, day = 1, hour = 12 })))
    local todayKey = DayKey(GetTimeStamp())
    local byDay = {}
    for _, ev in ipairs(self:EventsFor(guildId)) do
        if self:Shown(ev) then
            local k = DayKey(ev.s)
            byDay[k] = byDay[k] or {}
            table.insert(byDay[k], ev)
        end
    end
    local chosen = self.selected
    ui.mark:SetHidden(true)
    local slotsShown = self.slotsShown or 0
    for i, cell in ipairs(ui.cells) do
        local n = i - first + 1
        local inMonth = n >= 1 and n <= days
        local key = inMonth and string.format("%04d%02d%02d", mo.y, mo.m, n) or nil
        local isToday = key == todayKey
        local past = key and key < todayKey
        if inMonth then
            local cr, cg, cb = T.SELECT:UnpackRGB()
            cell.back:SetCenterColor(cr, cg, cb, past and 0.35 or 0.6)
            local er, eg, eb = (isToday and T.VIOLET or T.EDGE):UnpackRGB()
            cell.back:SetEdgeColor(er, eg, eb, isToday and 1 or 0.5)
            cell.back:SetEdgeTexture("", 1, 1, isToday and 2 or 1, 0)
        else
            cell.back:SetCenterColor(0, 0, 0, 0)
            cell.back:SetEdgeColor(0, 0, 0, 0)
        end
        cell.num:SetText(inMonth and tostring(n) or "")
        T.Paint(cell.num, isToday and T.VIOLET or (past and T.MUTED or T.SUB))
        local list = key and byDay[key] or {}
        for s, slot in ipairs(cell.slots) do
            local ev = s <= slotsShown and list[s] or nil
            -- The last line says "+N more" when more events than lines.
            if ev and s == slotsShown and #list > slotsShown then ev = nil end
            slot.ev = ev
            slot.bar:SetHidden(ev == nil)
            slot.label:SetHidden(ev == nil)
            if ev then
                slot.bar:SetColor(HexColor(ev.kind.hex))
                local time = ev.allDay and "" or (ClockText(ev.s) .. " ")
                slot.label:SetText(time .. ev.t)
                T.Paint(slot.label, past and T.MUTED or T.TEXT)
            end
            if ev and ev.key == chosen then
                ui.mark:ClearAnchors()
                ui.mark:SetAnchor(TOPLEFT, slot.label, TOPLEFT, -8, 0)
                ui.mark:SetAnchor(BOTTOMRIGHT, slot.label, BOTTOMRIGHT, 2, 0)
                ui.mark:SetParent(cell.back)
                ui.mark:SetHidden(false)
            end
        end
        local more = #list - (slotsShown > 0 and (#list > slotsShown and slotsShown - 1 or #list) or 0)
        cell.more:SetText(more > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_MORE), more) or "")
        if more > 0 then
            -- Hover on the day number shows the whole day.
            cell.more:SetMouseEnabled(true)
            local dayList = list
            GT.Report.SetTip(cell.more, function()
                local lines = {}
                for _, ev in ipairs(dayList) do lines[#lines + 1] = (ev.allDay and "" or (ClockText(ev.s) .. "  ")) .. ev.t end
                return table.concat(lines, "\n")
            end)
        end
    end
    self:UpdateDetails()
end

-- A text too long for its label, cut at the end of a line. The game's own cut drops the line breaks
-- around it ("Where: Frostvault DungeonWhen: Monday...").
local function SetCutText(label, text)
    label:SetText(text)
    if not label:WasTruncated() then return end
    local kept
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local longer = kept and (kept .. "\n" .. line) or line
        label:SetText(longer)
        if label:WasTruncated() then
            if not kept then return end
            label:SetText(kept .. "\nX")
            if label:WasTruncated() then   -- no room for one more line
                label:SetText((kept:gsub("%s+$", "")) .. " ...")
            else   -- the long line starts in view: the game cuts it
                label:SetText(longer)
            end
            return
        end
        kept = longer
    end
end

-- How many lines of event text fit between the lines above it and the sign-ups, clear of the buttons.
local function DescriptionLines(ui)
    local used = DETAIL_GAPS + DETAIL_BUTTONS
    for _, label in ipairs({ ui.dTitle, ui.dWhen, ui.dWhere, ui.dSign }) do used = used + label:GetTextHeight() end
    return zo_max(DESC_LINES_MIN, zo_floor((ui.details:GetHeight() - used) / ui.dDesc:GetFontHeight()))
end

function Cal:UpdateDetails()
    local ui = self.ui
    if not (ui and ui.done) then return end
    local T = GT.Theme
    local guildId = self:Guild()
    local ev = self.hover or self:Find(guildId, self.selected)
    local hasAny = #self:EventsFor(guildId) > 0
    local link = guildId and self.sv.seshLinks[guildId]
    for _, b in ipairs({ ui.bOpen, ui.bChat, ui.bDiscord, ui.bInvite }) do b:SetHidden(not ev) end
    ui.bLink:SetHidden(ev ~= nil)
    ui.bHelper:SetHidden(ev ~= nil)
    if not ev then
        ui.dTitle:SetText(GetString(hasAny and SI_FURYSGUILDTOOLSET_CAL_PICK_AN_EVENT or SI_FURYSGUILDTOOLSET_CAL_NO_EVENTS_YET))
        ui.dWhen:SetText("")
        ui.dWhere:SetText("")
        ui.dDesc:SetMaxLineCount(DESC_LINES)
        ui.dDesc:SetText(hasAny and GetString(SI_FURYSGUILDTOOLSET_CAL_PICK_AN_EVENT_HINT)
            or GetString(link and SI_FURYSGUILDTOOLSET_CAL_SETUP_WAITING or SI_FURYSGUILDTOOLSET_CAL_SETUP_STEPS))
        ui.dSign:SetText("")
        return
    end
    ui.dTitle:SetText(ev.t)
    local when = self:WhenText(ev, guildId, false)
    if ev.e and not ev.allDay and ev.e > ev.s then
        when = when .. " - " .. ClockText(ev.e)
    end
    ui.dWhen:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_WHEN_YOUR_TIME), when, Relative(ev.s, GetTimeStamp())))
    local where = {}
    where[#where + 1] = "|c" .. ev.kind.hex .. ev.kind.label .. "|r"
    if ev.w and ev.w ~= "" then where[#where + 1] = ev.w end
    where[#where + 1] = GetString(ev.pasted and SI_FURYSGUILDTOOLSET_CAL_FROM_PASTE or SI_FURYSGUILDTOOLSET_CAL_FROM_SESH)
    ui.dWhere:SetText(table.concat(where, "  ·  "))
    local sign = {}
    for _, role in ipairs(type(ev.r) == "table" and ev.r or {}) do
        local roleName = GT.Events.ShownName(role.n or "")
        local names = GT.Events.Shown(table.concat(role.p or {}, ", "))
        if (role.l or 0) > 0 then
            sign[#sign + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS_ROLE), roleName, #(role.p or {}), role.l, names)
        else
            sign[#sign + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS_ROLE_NO_LIMIT), roleName, #(role.p or {}),
                names)
        end
    end
    if #sign == 0 then sign[1] = GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS_HOW) end
    ui.dSign:SetText("|c" .. T.HEX.VIOLET .. GetString(SI_FURYSGUILDTOOLSET_CAL_SIGN_UPS) .. "|r\n" .. table.concat(sign, "\n"))
    ui.dDesc:SetMaxLineCount(DescriptionLines(ui))
    SetCutText(ui.dDesc, ev.d or "")
end

-- A click redraws the window at once (the panel is filled again from PanelShown).
function Cal:UpdatePanel()
    GT.Report:Refresh()
end

function Cal:PanelShown(shown, area)
    if not shown or not self:On() or self.sv.view == "list" then
        if self.ui then self.ui.root:SetHidden(true) end
        self.hover = nil
        return false
    end
    if not self.ui then self:BuildPanel(area:GetParent()) end
    local root = self.ui.root
    root:ClearAnchors()
    root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    root:SetHidden(false)
    if not self.selected then
        local nextEv = self:NextEvent(self:Guild())
        self.selected = nextEv and nextEv.key
    end
    self:Layout()
    return true
end
