-- Bank report, its window: the four totals, the list, the drop-downs and the buttons. See BankReport.lua.

local GT = FurysGuildToolset
local U = GT.Util
local BR = GT.BankReport
local I = BR.inner
local WHAT, COVERS, T, Lower, Num, ZoneText, LocalStamp = I.WHAT, I.COVERS, I.T, I.Lower, I.Num, I.ZoneText, I.LocalStamp
local UtcStamp, GuildsOf, LogModule, LogOn, BackText, Detail = I.UtcStamp, I.GuildsOf, I.LogModule, I.LogOn, I.BackText, I.Detail
local Count, JoinText, LeftText = I.Count, I.JoinText, I.LeftText

local NAME = "FurysGuildToolset_BankReport"
local W, H = 1280, 770
local PAD = 22
local ROWS, ROW_H = 14, 26
local LIST_TOP = 300

local function Span(seconds)
    seconds = math.max(0, seconds or 0)
    local d = math.floor(seconds / 86400)
    local h = math.floor((seconds % 86400) / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if d > 0 then return string.format("%d d %d h", d, h) end
    if h > 0 then return string.format("%d h %d min", h, m) end
    return string.format("%d min", m)
end

-- The window

local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T().FONT_BODY)
    label:SetColor((color or T().TEXT):UnpackRGBA())
    return label
end

local COLS = {
    events = { { GetString(SI_FURYSGUILDTOOLSET_TIME), 190 }, { GetString(SI_FURYSGUILDTOOLSET_WHAT), 190 },
        { GetString(SI_FURYSGUILDTOOLSET_ITEM_OR_DETAIL), 0 }, { GetString(SI_LIBFURY_W_COUNT), 130, true },
        { GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), 200 } },
    items  = { { GetString(SI_LIBFURY_W_ITEM), 0 }, { GetString(SI_FURYSGUILDTOOLSET_STACKS_2), 110, true },
        { GetString(SI_FURYSGUILDTOOLSET_TAKEN), 130, true }, { GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), 130, true },
        { GetString(SI_FURYSGUILDTOOLSET_KEPT), 130, true } },
}

local function AddTotals(self, Th, win, inner)
    -- Four boxes: items taken, put back, gold taken, deposited.
    self.stats = {}
    local boxW = (inner - 3 * 12) / 4
    for i = 1, 4 do
        local left = PAD + (i - 1) * (boxW + 12)
        local edge = Th.Rect("$(parent)StatEdge" .. i, win, Th.EDGE, DL_BACKGROUND, 3)
        edge:SetAnchor(TOPLEFT, win, TOPLEFT, left, 150)
        edge:SetDimensions(boxW, 84)
        local fill = Th.Rect("$(parent)StatFill" .. i, win, Th.VOID, DL_BACKGROUND, 4)
        fill:SetAnchor(TOPLEFT, edge, TOPLEFT, 1, 1)
        fill:SetAnchor(BOTTOMRIGHT, edge, BOTTOMRIGHT, -1, -1)
        local a = Label("$(parent)StatA" .. i, win, Th.FONT_SMALL, Th.SUB)
        a:SetAnchor(TOPLEFT, edge, TOPLEFT, 12, 6)
        local b = Label("$(parent)StatB" .. i, win, Th.FONT_NUMBER, Th.TEXT)
        b:SetAnchor(TOPLEFT, a, BOTTOMLEFT, 0, 0)
        local c = Label("$(parent)StatC" .. i, win, Th.FONT_SMALL, Th.MUTED)
        c:SetAnchor(TOPLEFT, b, BOTTOMLEFT, 0, 0)
        self.stats[i] = { a = a, b = b, c = c }
    end
end

local function AddList(self, Th, win, inner, P)
    -- Column headers and rows.
    self.heads = {}
    for i = 1, 5 do
        local h = Label("$(parent)Head" .. i, win, Th.FONT_HEADER, Th.BLUE)
        self.heads[i] = h
    end
    local line = Th.Rect("$(parent)HeadLine", win, Th.EDGE, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, LIST_TOP - 2)
    line:SetDimensions(inner, 1)

    local list = WINDOW_MANAGER:CreateControl("$(parent)List", win, CT_CONTROL)
    list:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, LIST_TOP)
    list:SetDimensions(inner, ROWS * ROW_H)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(-delta * 3) end)
    self.list = list
    local function RowEnter(control)
        Th.RowHover(control, true)
        if control.tip then GT.Report.ShowTip(control, control.tip) end
    end
    local function RowExit(control)
        Th.RowHover(control, false)
        GT.Report.HideTip()
    end
    local function RowWheel(_, delta) self:Scroll(-delta * 3) end
    self.rows = {}
    for i = 1, ROWS do
        local row = LibFury.Make("$(parent)Row" .. i, list, "WheelControl",
            { OnMouseEnter = RowEnter, OnMouseExit = RowExit, OnMouseWheel = RowWheel })
        row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (i - 1) * ROW_H)
        row:SetDimensions(inner - 14, ROW_H)
        row:SetMouseEnabled(true)
        if i % 2 == 0 then
            local stripe = Th.Rect("$(parent)Stripe", row, Th.STRIPE, DL_BACKGROUND, 1)
            stripe:SetAnchorFill(row)
        end
        local hl = Th.Rect("$(parent)Highlight", row, Th.HOVER, DL_BACKGROUND, 2)
        hl:SetAnchorFill(row)
        hl:SetHidden(true)
        row.cells = {}
        for c = 1, 5 do
            local cell = Label("$(parent)Cell" .. c, row, Th.FONT_BODY, Th.TEXT)
            cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            cell:SetMaxLineCount(1)
            cell:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            row.cells[c] = cell
        end
        self.rows[i] = row
    end
    local track = Th.Rect("$(parent)Track", list, Th.STRIPE, DL_BACKGROUND, 1)
    track:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    track:SetDimensions(6, ROWS * ROW_H)
    local thumb = Th.Rect("$(parent)Thumb", list, Th.EDGE, DL_CONTROLS, 2)
    thumb:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    thumb:SetWidth(6)
    self.track, self.thumb = track, thumb

    P.list = list
end

local function AddButtons(self, Th, win)
    -- Footer buttons.
    local function Btn(key, text, onClick, tip, width)
        local b = Th.Button("$(parent)" .. key, win, text, onClick, tip)
        b:SetWidth(width or 170)
        self[key] = b
        return b
    end
    local covers = Btn("CoversBtn", GetString(SI_FURYSGUILDTOOLSET_COVERS), function(c) self:CoversMenu(c) end,
        GetString(SI_FURYSGUILDTOOLSET_WHAT_PERIOD_THE_REPORT_COVERS_IT), 210)
    covers:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -16)
    local view = Btn("ViewBtn", GetString(SI_FURYSGUILDTOOLSET_VIEW), function(c) self:ViewMenu(c) end,
        GetString(SI_FURYSGUILDTOOLSET_EVERY_EVENT_ONE_BY_ONE_OR), 170)
    view:SetAnchor(LEFT, covers, RIGHT, 10, 0)
    local guild = Btn("GuildBtn", GetString(SI_FURYSGUILDTOOLSET_GUILD_2), function(c) self:GuildMenu(c) end,
        GetString(SI_FURYSGUILDTOOLSET_THEY_HAVE_HISTORY_IN_MORE_THAN), 170)
    guild:SetAnchor(LEFT, view, RIGHT, 10, 0)
    local close = Btn("CloseBtn", GetString(SI_DIALOG_CLOSE), function() self:Close() end,
        GetString(SI_FURYSGUILDTOOLSET_CLOSES_THE_REPORT),
        100)
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -16)
    local remove = Btn("RemoveBtn", GetString(SI_FURYSGUILDTOOLSET_KICK_OR_BLACKLIST), function(c) self:RemoveMenu(c) end,
        GetString(SI_FURYSGUILDTOOLSET_KICK_THEM_OR_ADD_THEM_TO), 190)
    remove:SetAnchor(RIGHT, close, LEFT, -10, 0)
    local discord = Btn("DiscordBtn", GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), function() self:CopyDiscord() end,
        GetString(SI_FURYSGUILDTOOLSET_A_SHORT_POST_FOR_DISCORD_THE), 180)
    discord:SetAnchor(RIGHT, remove, LEFT, -10, 0)
    local copy = Btn("CopyBtn", GetString(SI_FURYSGUILDTOOLSET_COPY_REPORT), function() self:CopyReport() end,
        GetString(SI_FURYSGUILDTOOLSET_THE_WHOLE_REPORT_AS_TEXT_FOR), 150)
    copy:SetAnchor(RIGHT, discord, LEFT, -10, 0)
end

function BR:BuildWindow()
    local P = {}
    local Th = T()
    local win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetDimensions(W, H)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 8)
    Th.Window(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)   -- Esc closes it, like the other windows
    self.win, self.title = win, title

    local x = Th.Button("$(parent)X", win, "X", function() self:Close() end, GetString(SI_FURYSGUILDTOOLSET_CLOSES_THE_REPORT))
    x:SetDimensions(36, 28)
    x:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 10)

    local inner = W - 2 * PAD
    self.factsL = Label("$(parent)FactsL", win)
    self.factsL:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 62)
    self.factsL:SetWidth(inner / 2 - 10)
    self.factsR = Label("$(parent)FactsR", win)
    self.factsR:SetAnchor(TOPLEFT, win, TOPLEFT, PAD + inner / 2 + 10, 62)
    self.factsR:SetWidth(inner / 2 - 10)
    AddTotals(self, Th, win, inner)

    self.span = Label("$(parent)Span", win, Th.FONT_BODY, Th.SUB)
    self.span:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 244)
    self.span:SetWidth(inner)
    AddList(self, Th, win, inner, P)

    self.status = Label("$(parent)Status", win, Th.FONT_SMALL, Th.MUTED)
    self.status:SetAnchor(TOPLEFT, P.list, BOTTOMLEFT, 0, 8)
    self.status:SetWidth(inner)
    AddButtons(self, Th, win)
end

function BR:Close()
    if self.win and not self.win:IsHidden() then SCENE_MANAGER:HideTopLevel(self.win) end
    GT.Report.HideTip()
end

function BR:Scroll(delta)
    local total = self.data and #self:ListRows() or 0
    self.offset = zo_clamp((self.offset or 0) + delta, 0, math.max(0, total - ROWS))
    self:DrawRows()
end

function BR:ListRows()
    if self.view == "items" then return self.data.items end
    return self.data.rows
end

local function Colored(color, text) return color:Colorize(text) end

function BR:DrawHeads()
    local cols = COLS[self.view] or COLS.events
    local inner = W - 2 * PAD - 14
    local fixed = 0
    for _, c in ipairs(cols) do fixed = fixed + c[2] end
    local x = 0
    self.colX = {}
    for i, c in ipairs(cols) do
        local width = c[2] > 0 and c[2] or (inner - fixed)
        self.colX[i] = { x = x, w = width, right = c[3] }
        local h = self.heads[i]
        h:ClearAnchors()
        h:SetAnchor(BOTTOMLEFT, self.win, TOPLEFT, PAD + x + (c[3] and 0 or 6), LIST_TOP - 4)
        h:SetDimensions(width - 12, 24)
        h:SetHorizontalAlignment(c[3] and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        local text = c[1]
        if i == 1 and self.view ~= "items" then
            text = string.format(GetString(SI_FURYSGUILDTOOLSET_TIME_ZONE_HEAD), ZoneText(GetTimeStamp()))
        end
        h:SetText(text)
        h:SetHidden(false)
        x = x + width
    end
    for i = #cols + 1, 5 do self.heads[i]:SetHidden(true) end
    for _, row in ipairs(self.rows) do
        for i, cell in ipairs(row.cells) do
            local col = self.colX[i]
            cell:ClearAnchors()
            if col then
                cell:SetAnchor(TOPLEFT, row, TOPLEFT, col.x + (col.right and 0 or 6), 0)
                cell:SetDimensions(col.w - 12, ROW_H)
                cell:SetHorizontalAlignment(col.right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
                cell:SetHidden(false)
            else
                cell:SetHidden(true)
            end
        end
    end
end

local function DrawItemRow(row, item, Th)
    local c = row.cells
    c[1]:SetText(item.name)
    c[2]:SetText(Num(item.stacks))
    c[3]:SetText(Num(item.taken))
    c[4]:SetText(Num(item.back))
    c[5]:SetText(Num(item.taken - item.back))
    for k = 1, 5 do c[k]:SetColor(Th.TEXT:UnpackRGBA()) end
    c[1]:SetColor(Th.ORANGE:UnpackRGBA())
    row.tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKEN_IN_STACKS_PUT_BACK_KEPT), item.name, Num(item.taken), item.stacks,
        Num(item.back), Num(item.taken - item.back))
end

local function DrawEventRow(row, e, r, Th)
    local c = row.cells
    local what = WHAT[e.t] or e.t
    local count = Count(e)
    c[1]:SetText(Th.DateTime(e.ts))
    c[2]:SetText(what)
    c[3]:SetText(Detail(e))
    c[4]:SetText(count and ((e.t == "gold_out" or e.t == "gold_in") and (Num(count) .. "g") or Num(count)) or "")
    c[5]:SetText(e.t == "item_out" and (BackText(r, e)) or "")
    local color = Th.SUB
    if e.t == "item_out" or e.t == "gold_out" then color = Th.ORANGE
    elseif e.t == "item_in" or e.t == "gold_in" then color = Th.GOOD end
    c[1]:SetColor(Th.SUB:UnpackRGBA())
    c[2]:SetColor(color:UnpackRGBA())
    c[3]:SetColor(Th.TEXT:UnpackRGBA())
    c[4]:SetColor(Th.TEXT:UnpackRGBA())
    c[5]:SetColor(Th.SUB:UnpackRGBA())
    row.tip = string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_TIME_UTC), what, Detail(e),
        count and string.format(GetString(SI_FURYSGUILDTOOLSET_COUNT_N), Num(count)) or "", LocalStamp(e.ts), UtcStamp(e.ts))
end

function BR:DrawRows()
    local Th = T()
    local r = self.data
    local list = self:ListRows()
    local total = #list
    self.offset = zo_clamp(self.offset or 0, 0, math.max(0, total - ROWS))
    for i, row in ipairs(self.rows) do
        local item = list[self.offset + i]
        row:SetHidden(item == nil)
        row.tip = nil
        if item then
            if self.view == "items" then
                DrawItemRow(row, item, Th)
            else
                DrawEventRow(row, item, r, Th)
            end
        end
    end
    -- Scroll bar: the thumb's size and place show where the list is.
    if total > ROWS then
        local height = ROWS * ROW_H
        local size = math.max(24, math.floor(height * ROWS / total))
        local top = math.floor((height - size) * self.offset / (total - ROWS))
        self.thumb:ClearAnchors()
        self.thumb:SetAnchor(TOPRIGHT, self.list, TOPRIGHT, 0, top)
        self.thumb:SetHeight(size)
        self.thumb:SetHidden(false)
        self.track:SetHidden(false)
    else
        self.thumb:SetHidden(true)
        self.track:SetHidden(true)
    end
    local shown = total == 0 and (GetString(SI_FURYSGUILDTOOLSET_NOTHING_IN_THIS_PERIOD))
        or string.format(GetString(SI_FURYSGUILDTOOLSET_ROWS_TO_OF_SCROLL_THE_LIST),
            self.offset + 1, math.min(total, self.offset + ROWS), total)
    local source = LogOn() and (GetString(SI_FURYSGUILDTOOLSET_FROM_THE_HISTORY_LOG))
        or GetString(SI_FURYSGUILDTOOLSET_FROM_LIBHISTOIRE_THE_HISTORY_LOG_IS)
    if self.loading then source = GetString(SI_FURYSGUILDTOOLSET_READING_LIBHISTOIRE) end
    if self.notes and #self.notes > 0 then source = source .. " " .. table.concat(self.notes, " ") end
    self.status:SetText(shown .. "  " .. source)
end

function BR:Draw()
    if not self.win then return end
    local Th = T()
    local r = self:Build()
    self.data = r
    Th.SetTitle(self.win, string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_NAME_IN_GUILD), r.name, r.guild), GT.version)

    local label = function(text) return Colored(Th.BLUE, text .. ":") .. " " end
    local zone = ZoneText(GetTimeStamp())
    local function Stamp(ts) return Th.DateTime(ts) end
    local inGuild = ""
    if r.join then
        local til = r.left and r.left.ts or GetTimeStamp()
        inGuild = string.format(GetString(SI_FURYSGUILDTOOLSET_IN_THE_GUILD), Span(til - r.join.ts))
    end
    self.factsL:SetText(table.concat({
        label(GetString(SI_FURYSGUILDTOOLSET_MEMBER)) .. r.name
            .. (r.rank and string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_PAREN), r.rank) or ""),
        label(GetString(SI_FURYSGUILDTOOLSET_JOINED)) .. JoinText(r, Stamp),
        label(GetString(SI_FURYSGUILDTOOLSET_COVERS)) .. (r.coversText or ""),
    }, "\n"))
    self.factsR:SetText(table.concat({
        label(GetString(SI_FURYSGUILDTOOLSET_GUILD_2)) .. r.guild,
        label(GetString(SI_FURYSGUILDTOOLSET_LEFT_2)) .. LeftText(r, Stamp) .. inGuild,
        label(GetString(SI_FURYSGUILDTOOLSET_TIMES))
            .. string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_TIME_ZONE_COPY_REPORT_ADDS_UTC), zone),
    }, "\n"))

    local s = r.sums
    local boxes = {
        { GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN),
            string.format(GetString(s.stacks == 1 and SI_FURYSGUILDTOOLSET_N_STACK_ONE or SI_FURYSGUILDTOOLSET_N_STACKS_MANY), s.stacks),
            string.format(GetString(SI_FURYSGUILDTOOLSET_N_ITEMS_NUM), Num(s.items)) },
        { GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), (s.wholeBack + s.partBack == 0) and (GetString(SI_FURYSGUILDTOOLSET_NOTHING_2))
            or string.format(GetString(SI_FURYSGUILDTOOLSET_N_ITEMS_NUM), Num(s.itemsBack)),
            string.format(GetString((s.wholeBack + s.partBack == 1) and SI_FURYSGUILDTOOLSET_N_STACK_ONE_WHOLE_PARTLY
                    or SI_FURYSGUILDTOOLSET_N_STACKS_WHOLE_PARTLY),
                s.wholeBack + s.partBack, s.wholeBack, s.partBack) },
        { GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN), U.FormatGold(s.goldOut),
            string.format(GetString(s.goldOutCount == 1 and SI_FURYSGUILDTOOLSET_N_WITHDRAWAL_ONE
                    or SI_FURYSGUILDTOOLSET_N_WITHDRAWALS_MANY),
                s.goldOutCount) },
        { GetString(SI_FURYSGUILDTOOLSET_DEPOSITED),
            string.format(GetString(s.inStacks == 1 and SI_FURYSGUILDTOOLSET_N_STACK_ONE or SI_FURYSGUILDTOOLSET_N_STACKS_MANY),
                s.inStacks),
            string.format(GetString(SI_FURYSGUILDTOOLSET_N_ITEMS_NUM_GOLD), Num(s.inItems), U.FormatGold(s.goldIn)) },
    }
    for i, box in ipairs(boxes) do
        self.stats[i].a:SetText(box[1])
        self.stats[i].b:SetText(box[2])
        self.stats[i].c:SetText(box[3])
    end

    if s.first then
        local text = string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_TAKEN_BETWEEN_AND), Th.DateTime(s.first), Th.DateTime(s.last),
            Span(s.last - s.first))
        if r.left and r.left.ts >= s.last then
            text = text
                .. string.format(GetString(r.left.t == "kick" and SI_FURYSGUILDTOOLSET_KICKED_LATER
                        or SI_FURYSGUILDTOOLSET_LEFT_THE_GUILD_LATER),
                    Span(r.left.ts - s.last))
        end
        self.span:SetText(text)
    else
        self.span:SetText(GetString(SI_FURYSGUILDTOOLSET_THEY_TOOK_NOTHING_FROM_THE_BANK))
    end

    local coversLabel = GetString(SI_FURYSGUILDTOOLSET_COVERS_SINCE_THEY_JOINED)
    for _, c in ipairs(COVERS) do
        if c.id == r.covers then
            coversLabel = string.format(GetString(SI_FURYSGUILDTOOLSET_COVERS_WHAT), (zo_strlower(c.label):gsub("%.%.%.$", "")))
        end
    end
    if r.covers == "custom" then coversLabel = GetString(SI_FURYSGUILDTOOLSET_COVERS_YOUR_DATES) end
    self.CoversBtn:SetText(coversLabel .. "")
    self.ViewBtn:SetText(self.view == "items" and (GetString(SI_FURYSGUILDTOOLSET_VIEW_BY_ITEM))
        or GetString(SI_FURYSGUILDTOOLSET_VIEW_EVERY_EVENT))
    self.GuildBtn:SetHidden(#(self.guilds or {}) < 2)
    self.GuildBtn:SetText(r.guild .. "")
    local removable = #GT.Report.RemoveItems(r.name, { guildId = r.guildId }) > 0
    self.RemoveBtn:SetEnabled(removable)
    self.RemoveBtn:SetText(r.member and (GetString(SI_FURYSGUILDTOOLSET_KICK_OR_BLACKLIST)) or GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_2))

    self:DrawHeads()
    self:DrawRows()
end

-- Menus

local function Menu(control, entries)
    ClearMenu()
    for _, entry in ipairs(entries) do
        AddCustomMenuItem(entry.label, entry.fn)
    end
    ShowMenu(control)
end

function BR:CoversMenu(control)
    local entries = {}
    for _, c in ipairs(COVERS) do
        local id = c.id
        entries[#entries + 1] = { label = GT.Report.Pick(c.label, self.covers == id
            or (id == "joined" and self.data and self.data.covers == "all" and self.covers == "joined")),
            fn = function()
                if id == "custom" then self:PickDates() return end
                self.covers, self.offset = id, 0
                self:Draw()
            end }
    end
    Menu(control, entries)
end

function BR:PickDates()
    local now = GetTimeStamp()
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_FROM),
        what = GetString(SI_FURYSGUILDTOOLSET_FROM),
        value = self.from or (now - 7 * 86400),
        check = function(ts) if ts > now then return GetString(SI_FURYSGUILDTOOLSET_THAT_S_IN_THE_FUTURE_PICK) end end,
        okText = GetString(SI_FURYSGUILDTOOLSET_NEXT),
        okTip = GetString(SI_FURYSGUILDTOOLSET_THE_REPORT_STARTS_HERE_NEXT_YOU),
        onPick = function(from)
            GT.DatePicker:Open({
                title = GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_UNTIL),
                what = GetString(SI_FURYSGUILDTOOLSET_UNTIL),
                value = math.max(self.to or now, from + 3600),
                min = from,
                check = function(ts) if ts <= from then return GetString(SI_FURYSGUILDTOOLSET_THAT_S_BEFORE_THE_START_YOU) end end,
                okText = GetString(SI_FURYSGUILDTOOLSET_SHOW_2),
                okTip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_WHAT_THEY_DID_BETWEEN_THE),
                onPick = function(to)
                    self.from, self.to, self.covers, self.offset = from, to, "custom", 0
                    self:Draw()
                    GT.Theme.OnTop(self.win)
                end,
            })
        end,
    })
end

function BR:ViewMenu(control)
    Menu(control, {
        { label = GT.Report.Pick(GetString(SI_FURYSGUILDTOOLSET_EVERY_EVENT), self.view ~= "items"),
            fn = function() self.view, self.offset = "events", 0; self:Draw() end },
        { label = GT.Report.Pick(GetString(SI_FURYSGUILDTOOLSET_BY_ITEM_WHAT_THEY_TOOK_ADDED), self.view == "items"),
            fn = function() self.view, self.offset = "items", 0; self:Draw() end },
    })
end

function BR:GuildMenu(control)
    local entries = {}
    for _, g in ipairs(self.guilds or {}) do
        local id = g
        entries[#entries + 1] = { label = GT.Report.Pick(U.GuildName(id), self.guildId == id),
            fn = function() self:Open(self.name, id) end }
    end
    Menu(control, entries)
end

function BR:RemoveMenu(control)
    local items = GT.Report.RemoveItems(self.name,
        { guildId = self.guildId, onDone = function() if self.win and not self.win:IsHidden() then self:Draw() end end })
    if #items == 0 then return end
    local entries = {}
    for _, item in ipairs(items) do entries[#entries + 1] = { label = item.label, fn = function() item.fn(control) end } end
    Menu(control, entries)
end

-- Copies

local function StealthStop()
    if LibFury:HidesGold() then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_STEALTH_MODE_HIDES_GOLD_AMOUNTS_SO))
        return true
    end
    return false
end

function BR:CopyReport()
    if not self.data or StealthStop() then return end
    GT.Report:ShowTextParts({ table.concat(self:ReportLines(self.data), "\n") },
        string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_REPORT_NAME), self.data.name),
        GetString(SI_FURYSGUILDTOOLSET_FOR_A_ZOS_TICKET_ANOTHER_GUILD))
end

function BR:CopyDiscord()
    if not self.data or StealthStop() then return end
    GT.Report:ShowTextParts(self:DiscordParts(self.data),
        string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_FOR_DISCORD_NAME), self.data.name),
        GetString(SI_FURYSGUILDTOOLSET_ONE_PART_IS_ONE_DISCORD_MESSAGE))
end

-- Opening

-- Opens the report for displayName in guildId (nil or 0: the guild they last used the bank in).
function BR:Open(displayName, guildId)
    displayName = zo_strtrim(displayName or "")
    if displayName == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_TYPE_AN_NAME_FOR))
        return
    end
    if displayName:sub(1, 1) ~= "@" then displayName = "@" .. displayName end
    local key = Lower(displayName)

    -- Which guilds they have history in (the History log), plus the one asked for.
    local guilds = LogOn() and GuildsOf(LogModule().entries or {}, key) or {}
    if guildId and guildId ~= 0 then
        local found = false
        for _, g in ipairs(guilds) do if g == guildId then found = true end end
        if not found then table.insert(guilds, 1, guildId) end
    end
    if #guilds == 0 then
        for _, g in ipairs(U.GetGuildIds()) do
            if U.IsMember(g, displayName) and GT:IsAlertGuild(g) then guilds[#guilds + 1] = g end
        end
    end
    if #guilds == 0 then
        for _, g in ipairs(U.GetGuildIds()) do
            if GT:IsAlertGuild(g) then guilds[#guilds + 1] = g end
        end
    end
    if #guilds == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_NO_GUILD_IS_TICKED))
        return
    end
    if not guildId or guildId == 0 then guildId = guilds[1] end

    if self.name ~= displayName then
        self.covers, self.view, self.from, self.to = "joined", "events", nil, nil
    end
    self.name, self.guildId, self.guilds, self.offset = displayName, guildId, guilds, 0
    self.covers = self.covers or "joined"
    self.view = self.view or "events"
    if not self.win then self:BuildWindow() end
    self.notes, self.loading = nil, false

    if not LogOn() then
        if not GT:IsAlertGuild(guildId) then
            self.notes = { GetString(SI_FURYSGUILDTOOLSET_THIS_GUILD_ISN_T_TICKED_UNDER) }
        else
            self.loading = true
            local asked = guildId
            self:ReadLibHistoire(guildId, function()
                if self.guildId ~= asked then return end
                self.loading = false
                local cache = self.lhCache[tostring(asked)]
                self.notes = (cache and #cache.notes > 0) and cache.notes or nil
                if self.win and not self.win:IsHidden() then self:Draw() end
            end)
        end
    end
    self:Draw()
    U.ShowOnTop(self.win)
end

-- The "Bank report" line for a right-click menu.
function BR.MenuItem(displayName, guildId)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_REPORT_FOR_NAME), displayName),
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THEY_TOOK_FROM_AND_PUT),
        fn = function() BR:Open(displayName, guildId) end }
end
