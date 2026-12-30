-- Trader week, the Trader tab: the View list, summary, buttons and export, and the settings.

local GT = FurysGuildToolset
local U = GT.Util
local TraderWeek = GT:GetModule("trader")
local WEEK, DETAIL_WEEKS, ShortDate = TraderWeek.WEEK, TraderWeek.DETAIL_WEEKS, TraderWeek.ShortDate
local KioskName, Revenue, GoldOut = TraderWeek.KioskName, TraderWeek.Revenue, TraderWeek.GoldOut
local NetGold, Sellers, KioskList = TraderWeek.NetGold, TraderWeek.Sellers, TraderWeek.KioskList
local WEEK_COLUMNS, Percent = TraderWeek.WEEK_COLUMNS, TraderWeek.Percent
local RESULT_LABEL, MEMBER_COLUMNS = TraderWeek.RESULT_LABEL, TraderWeek.MEMBER_COLUMNS
local TRADER_COLUMNS, PERIODS, Plain = TraderWeek.TRADER_COLUMNS, TraderWeek.PERIODS, TraderWeek.Plain
local NUM, LABEL, HISTORY_SHOW = TraderWeek.NUM, TraderWeek.LABEL, TraderWeek.HISTORY_SHOW

function TraderWeek:GetSummary()
    self:NoteTraders()
    local guildId = self:GetGuildFilter()
    local nextFlip = self:CurrentWeekStart() + WEEK
    local flip = string.format(GetString(SI_FURYSGUILDTOOLSET_NEXT_TRADER_CHANGE_IN),
        GT.Theme.OsDate("%a %b %d ", nextFlip) .. GT.Theme.Time(nextFlip),
        U.FormatDuration(nextFlip - GetTimeStamp()))
    -- Today's trader sales (since midnight on your PC's clock)
    local todaySales, todayTax, reading = 0, 0, false
    for _, id in ipairs(guildId and { guildId } or U.GetGuildIds()) do
        if guildId or GT:IsAlertGuild(id) then
            local n, tax, read = self:Today(id)
            todaySales, todayTax = todaySales + n, todayTax + tax
            if read ~= true and read ~= "failed" then reading = true end
        end
    end
    local today = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_TODAY_SINCE_MIDNIGHT_TAX), todaySales, U.FormatGold(todayTax), reading
        and (GetString(SI_FURYSGUILDTOOLSET_STILL_READING)) or "")
    local note = self:ViewNote(self.sv.filter.view)
    if note ~= "" then
        return string.format("%s.%s %s", guildId and U.GuildName(guildId) or GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS), today, note)
    end
    if not guildId then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS_TODAY_PICK_A_GUILD), today, flip)
    end
    local trader = GetGuildOwnedKioskInfo(guildId)
    local gold = self.sv.bankGold[guildId]
    local view = self.sv.filter.view == "traders" and (GetString(SI_FURYSGUILDTOOLSET_EACH_TRADER_YOU_HELD_AND_WHETHER)) or ""
    return string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_BANK_GOLD), U.GuildName(guildId),
        trader and zo_strformat("<<1>>", trader) or GetString(SI_FURYSGUILDTOOLSET_NONE_THIS_WEEK), today,
        gold and string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTED), U.FormatGold(gold.amount), U.FormatAgo(gold.ts))
            or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_UNTIL_YOU_OPEN_THIS_GUILD),
        view, flip)
end

function TraderWeek:GetMemberSummary()
    local list = self:GetMemberList()
    return string.format(GetString(#list == 1 and SI_FURYSGUILDTOOLSET_SOLD_GAVE_OR_TOOK_SOMETHING_1_MEMBER
        or SI_FURYSGUILDTOOLSET_SOLD_GAVE_OR_TOOK_SOMETHING_N_MEMBERS),
        GT.Report.GuildsText(self.sv.memberFilter.guildId), self:SelectedWeekLabel(), #list)
end

-- Export

local function Clean(value)
    return (tostring(value or ""):gsub("[\t\n]", " "))
end

function TraderWeek:GetMemberExportLines()
    local lines = {}
    do
        local start = self:SelectedWeekStart()
        local weekText = start and U.FormatDate(start) or self:SelectedWeekLabel()
        lines[1] = "Guild\tWeek start\tMember\tSales\tSold for\tTax made\tGold given\tStacks given\tItems given\tGold taken\tStacks " ..
            "taken\tItems taken"
        for _, e in ipairs(self:GetMemberList()) do
            local m = e.m
            lines[#lines + 1] = table.concat({ Clean(U.GuildName(e.g)), weekText, Clean(e.name), m.s, m.v, m.x,
                m.gi, m.si, m.qi, m.go, m.so, m.qo }, "\t")
        end
        return lines
    end
end

-- One week of one guild as a line of the export.
local function ExportLine(self, guildId, start, w)
    local sellers = {}
    for name, m in pairs(w.members) do
        if m.s > 0 then sellers[#sellers + 1] = { name = name, v = m.v } end
    end
    table.sort(sellers, function(a, b) return a.v > b.v end)
    local top = {}
    for i = 1, math.min(5, #sellers) do top[i] = sellers[i].name .. " " .. sellers[i].v end
    local o = self:GetTraderOutcome(start, w)
    local bidDetails = {}
    for _, b in ipairs(o.bids) do
        bidDetails[#bidDetails + 1] = string.format("%s %d %s", KioskName(b.k) or "?", b.a, RESULT_LABEL[b.result])
    end
    if #w.hireList > 0 then bidDetails[#bidDetails + 1] = "hired: " .. KioskList(w.hireList) end
    local known = o.costKnown and not o.pending
    return table.concat({ Clean(U.GuildName(guildId)), U.FormatDate(start), U.FormatDate(start + WEEK),
        Clean(o.won), w.sales, w.qty, Sellers(w), w.value, w.tax, w.bids, w.refunds, w.hires, o.pending and "" or o.cost,
        o.pending and "bidding open" or (o.costKnown and "yes" or "no"), Revenue(w), known and (Revenue(w) - o.cost) or "",
        known and (Percent(Revenue(w), o.cost) or "") or "",
        Clean(table.concat(bidDetails, "; ")), w.heraldry, w.goldIn, w.goldInN, w.goldOut, w.goldOutN, GoldOut(w, o), NetGold(w, o),
        w.bankGold or "", w.stacksIn, w.qtyIn, w.stacksOut, w.qtyOut, w.joined, w.left, w.kicked,
        Clean(table.concat(top, ", ")) }, "\t")
end

function TraderWeek:GetExportLines()
    local lines = {}
    if self.views[self.sv.filter.view] then return self:ViewExportLines(self.sv.filter.view) end
    if self.sv.filter.view == "traders" then
        lines[1] = "Guild\tTrader\tFirst week\tLast week ends\tWeeks\tCost\tCost complete\tSales\tSold for\tTax earned\tGold " ..
            "deposited\tRevenue (tax + deposits)\tRevenue minus cost\tRevenue covered %\tRevenue per week\tPrevious " ..
            "trader\tPrevious revenue per week"
        for _, guildId in ipairs(self:GetGuildsShown()) do
            for _, st in ipairs(self:GetStints(guildId)) do
                lines[#lines + 1] = table.concat({ Clean(U.GuildName(guildId)), Clean(st.name), U.FormatDate(st.first),
                    U.FormatDate(st.last + WEEK),
                    st.weeks, st.cost, st.costKnown and "yes" or "no", st.sales, st.value, st.tax, st.goldIn, st.rev, st.rev - st.cost,
                    Percent(st.rev, st.cost) or "", math.floor(st.rev / st.weeks), st.prev and Clean(st.prev.name) or "",
                    st.prev and math.floor(st.prev.rev / st.prev.weeks) or "" }, "\t")
            end
        end
        return lines
    end
    lines[1] = table.concat({ "Guild", "Week start", "Week end", "Trader", "Sales", "Items sold", "Sellers", "Sold for", "Tax earned",
        "All bids for this week", "Bids refunded", "Hired outright", "Trader cost (winning bid + hires)", "Cost complete",
        "Revenue (tax + deposits)", "Revenue minus trader cost", "Revenue covered %", "Bid details", "Heraldry", "Gold deposited",
        "Deposits", "Gold withdrawn by members", "Withdrawals", "Gold out in all", "Net (income minus gold out)", "Bank gold counted",
            "Stacks deposited",
        "Items deposited", "Stacks withdrawn", "Items withdrawn", "Joined", "Left", "Kicked", "Top sellers" }, "\t")
    for _, guildId in ipairs(self:GetGuildsShown()) do
        for _, start in ipairs(self:GetWeekStarts(true)) do
            local w = self:GetWeek(guildId, start)
            if w then lines[#lines + 1] = ExportLine(self, guildId, start, w) end
        end
    end
    return lines
end

-- The View button picks one of these; each is a sortable list (click a column header).
local VIEWS = {
    { id = "weeks", label = GetString(SI_FURYSGUILDTOOLSET_WEEKS),
        tip = GetString(SI_FURYSGUILDTOOLSET_TOTALS_PER_TRADER_WEEK_TRADER_SALES) },
    -- The Member sales tab is this view now (its own filter, sort and buttons).
    { id = "members", label = GetString(SI_FURYSGUILDTOOLSET_MEMBER_SALES),
        tip = GetString(SI_FURYSGUILDTOOLSET_ONE_TRADER_WEEK_PER_MEMBER_WHAT) },
    { id = "traders", label = GetString(SI_FURYSGUILDTOOLSET_TRADERS),
        tip = GetString(SI_FURYSGUILDTOOLSET_EACH_TRADER_YOU_HELD_AND_WHETHER_2) },
    { id = "days", label = GetString(SI_FURYSGUILDTOOLSET_SALES_PER_DAY),
        tip = GetString(SI_FURYSGUILDTOOLSET_SALES_AND_TAX_PER_DAY_MIDNIGHT) },
    { id = "compare", label = GetString(SI_FURYSGUILDTOOLSET_THIS_WEEK_VS_LAST),
        tip = GetString(SI_FURYSGUILDTOOLSET_THIS_TRADER_WEEK_NEXT_TO_LAST) },
    { id = "projection", label = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_WEEK),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHERE_THIS_WEEK_S_SALES_AND) },
    { id = "stats", label = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE_AND_SELLERS),
        tip = GetString(SI_FURYSGUILDTOOLSET_PER_TRADER_WEEK_SALES_ITEMS_SELLERS) },
    { id = "sellers", label = GetString(SI_FURYSGUILDTOOLSET_TOP_SELLERS),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHO_SOLD_THE_MOST_AT_YOUR) },
    { id = "items", label = GetString(SI_FURYSGUILDTOOLSET_TOP_ITEMS), tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_SELLS_AT_YOUR_TRADER_BY) },
    { id = "buyers", label = GetString(SI_FURYSGUILDTOOLSET_TOP_BUYERS), tip = GetString(SI_FURYSGUILDTOOLSET_WHO_BUYS_THE_MOST_AT_YOUR) },
    { id = "hours", label = GetString(SI_FURYSGUILDTOOLSET_SALES_BY_HOUR),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_YOUR_TRADER_SELLS_BY_HOUR) },
    -- Trader bidding. Your own list next to the game's weekly bids, and your guild's own bid history.
    -- Bids also replaces the planned "This week's bids" view.
    { id = "bids", label = GetString(SI_FURYSGUILDTOOLSET_BIDS_2), tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_OWN_LIST_OF_TRADERS_TO_2) },
    { id = "history", label = GetString(SI_FURYSGUILDTOOLSET_BID_HISTORY),
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERY_TRADER_YOUR_GUILD_BID_ON) },
}
-- fully A to Z, Weeks included.
table.sort(VIEWS, function(a, b) return a.label < b.label end)
local VIEW_BY_ID = {}
for _, v in ipairs(VIEWS) do VIEW_BY_ID[v.id] = v end

-- Views that take the Period button.
local USES_PERIOD = { days = true, stats = true, sellers = true, items = true, buyers = true, hours = true }

-- The rows of a view: built, filtered by the search box, sorted by the picked column.
function TraderWeek:ViewList(id)
    local view = self.views[id]
    local f = self.sv.filter
    local list, total = view.build(self)
    local search = zo_strlower(zo_strtrim(f.search or ""))
    if search ~= "" then
        local kept = {}
        for _, e in ipairs(list) do
            if zo_strlower(Plain(e.label or "")):find(search, 1, true)
                or (e.key and zo_strlower(tostring(e.key)):find(search, 1, true)) then
                kept[#kept + 1] = e
            end
        end
        list = kept
    end
    local sort = f.sorts[id] or { key = view.sort, desc = view.sort ~= "label" }
    local value = (view.values and view.values[sort.key]) or (sort.key == "label" and LABEL) or NUM(sort.key)
    table.sort(list, function(a, b)
        local va, vb = value(a), value(b)
        if va == vb then return LABEL(a) < LABEL(b) end
        if sort.desc then return va > vb end
        return va < vb
    end)
    return list, total
end

function TraderWeek:ViewRows(id)
    local view = self.views[id]
    local list, total = self:ViewList(id)
    local rows = {}
    for _, e in ipairs(list) do
        local row = { cells = view.cells(e, total), tooltip = view.tip(e) }
        if view.menu then row.OnRightClick = function(control) view.menu(self, control, e) end end
        rows[#rows + 1] = row
    end
    return rows
end

function TraderWeek:ViewExportLines(id)
    local view = self.views[id]
    local titles = {}
    for i, column in ipairs(view.columns) do titles[i] = column.title ~= "" and column.title or "Bar" end
    local lines = { table.concat(titles, "\t") }
    local list, total = self:ViewList(id)
    for _, e in ipairs(list) do
        local cells = {}
        for i, cell in ipairs(view.cells(e, total)) do cells[i] = Clean(Plain(cell)) end
        lines[#lines + 1] = table.concat(cells, "\t")
    end
    return lines
end

-- The words for the summary line about a view.
function TraderWeek:ViewNote(id)
    local view = self.views[id]
    local search = zo_strtrim(self.sv.filter.search or "")
    if not view then
        if search == "" then return "" end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ONLY_ROWS_MATCHING_THE_SEARCH_BOX), VIEW_BY_ID[id].tip, search)
    end
    local parts = { VIEW_BY_ID[id].tip }
    if USES_PERIOD[id] then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PERIOD_TEXT), self:PeriodText())
    end
    if view.detail then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_KEPT_FOR_THE_LAST_TRADER_WEEKS), DETAIL_WEEKS)
    elseif id == "days" or id == "hours" then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILDS_TICKED_IN_THE)
    end
    if view.note then
        local extra = view.note(self)
        if extra ~= "" then parts[#parts + 1] = extra end
    end
    if search ~= "" then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ONLY_ROWS_MATCHING_THE_SEARCH_BOX_2), search)
    end
    return table.concat(parts, " ")
end

-- Guild drop-down for a tab's footer; the choice is kept in that tab's filter.
local function GuildButton(self, f)
    return GT.Report.GuildChoiceButton(f.guildId, GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_GUILDS_TO_SHOW),
        function(value) f.guildId = value end, true)
end

function TraderWeek:TabRows()
    local view = self.sv.filter.view
    if self.views[view] then return self:ViewRows(view) end
    local rows = view == "traders" and self:GetTraderRows() or self:GetWeekRows()
    -- the search box matches the first two columns (week or trader, and guild names)
    local search = zo_strlower(zo_strtrim(self.sv.filter.search or ""))
    if search == "" then return rows end
    local kept = {}
    for _, row in ipairs(rows) do
        local text = zo_strlower(((row.cells[1] or "") .. " " .. (row.cells[2] or "")):gsub("|c%x%x%x%x%x%x", ""))
        if text:find(search, 1, true) then kept[#kept + 1] = row end
    end
    return kept
end

function TraderWeek:MemberTabSort(mf, key)
    if mf.sort == key then
        mf.desc = not mf.desc
    else
        mf.sort, mf.desc = key, key ~= "name"
    end
end

-- The When button of the Member sales view: one trader week, or all of them.
local function MemberWeekButton(self, mf)
    local selected = self:SelectedWeekStart()
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_CHOICE), selected and ShortDate(selected)
            or GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS)),
        filter = true,
      tip = function()
          return string.format(GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_TRADER_WEEK_TO_SHOW), self.sv.keepWeeks)
      end, fn = function(button)
        ClearMenu()
        local allLabel = self:SelectedWeekLabel()
        if selected then
            local oldest = self:OldestWeekStart()
            allLabel = oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS_SINCE_DATE), ShortDate(oldest))
                or GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS)
        end
        AddCustomMenuItem(GT.Report.Pick(allLabel, not selected), function()
            mf.weekOffset = -1
            GT.Report:Refresh()
        end)
        for i, start in ipairs(self:GetWeekStarts()) do
            local label = self:WeekLabel(start)
            AddCustomMenuItem(GT.Report.Pick(label, start == selected), function()
                mf.weekOffset = i - 1
                GT.Report:Refresh()
            end)
        end
        ShowMenu(button)
    end }
end

local function TopTenButton(self, mf)
    return { label = GetString(SI_FURYSGUILDTOOLSET_POST_TOP_TEN),
      tip = function()
          return string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_THE_TOP_TEN_SELLERS_IN_CHAT), self:SelectedPeriodText())
      end, fn = function(button)
        local guilds = self:GetGuildsShown(mf)
        if #guilds == 1 then
            self:PostTopTen(guilds[1])
            return
        end
        ClearMenu()
        for _, guildId in ipairs(guilds) do
            AddCustomMenuItem(U.GuildName(guildId), function() self:PostTopTen(guildId) end)
        end
        ShowMenu(button)
    end }
end

-- The buttons of the old Member sales tab: View, When, Guild, then Post top ten.
local function MemberButtons(self, mf, viewButton)
    return { viewButton, MemberWeekButton(self, mf), GuildButton(self, mf), TopTenButton(self, mf) }
end

local function ViewButton(f)
    return { label = GetString(SI_FURYSGUILDTOOLSET_VIEW_2) .. VIEW_BY_ID[f.view].label, filter = true,
      tip = GetString(SI_FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_WEEKS_MEMBER),
      fn = function(button)
        ClearMenu()
        for _, v in ipairs(VIEWS) do
            AddCustomMenuItem(GT.Report.Pick(v.label, v.id == f.view), function()
                f.view = v.id
                GT.Report:Refresh()
            end, nil, nil, nil, nil, nil, nil, nil,
            function(itemControl) GT.Report.ShowMenuTip(itemControl, v.tip) end, GT.Report.HideTip)
        end
        ShowMenu(button)
    end }
end

local function PeriodButton(f)
    local current = f.period
    local label = GetString(SI_LIBFURY_W_THIS_WEEK)
    for _, p in ipairs(PERIODS) do if p.id == current then label = p.label end end
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_CHOICE), label),
        tip = GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_TRADER_WEEKS_TO_COUNT), filter = true, fn = function(button)
        ClearMenu()
        for _, p in ipairs(PERIODS) do
            AddCustomMenuItem(GT.Report.Pick(p.label, p.id == current), function()
                f.period = p.id
                GT.Report:Refresh()
            end)
        end
        ShowMenu(button)
    end }
end

-- The Bids view's actions, after the drop-downs (A to Z)
local function AddBidButtons(self, buttons)
    buttons[#buttons + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_TRADER),
        tip = GetString(SI_FURYSGUILDTOOLSET_ADDS_A_TRADER_TO_YOUR_LIST),
        fn = function(button) self:AddTraderMenu(button) end }
    buttons[#buttons + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CHECK_BIDS),
        tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_THE_GAME_FOR_THIS_WEEK),
        fn = function()
            local guildId = self:BidGuild()
            if not guildId then
                U.Print(GetString(SI_FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_GUILD_2))
                return
            end
            GT.TraderBids:CheckNow(guildId)
        end }
    buttons[#buttons + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_NEXT_TRADER),
        tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_YOU_TO_THE_FIRST_TRADER),
        fn = function() GT.TraderBids:NextTrader(self:BidGuild()) end }
end

-- View, When, Guild (the same order as every tab), then actions.
local function TabButtons(self, f, mf)
    local buttons = {
        GuildButton(self, f),
        ViewButton(f),
    }
    if f.view == "members" then return MemberButtons(self, mf, buttons[2]) end
    if USES_PERIOD[f.view] then
        buttons[#buttons + 1] = PeriodButton(f)
    end
    -- Bid history's Show drop-down (All first, then A to Z)
    if f.view == "history" then
        buttons[#buttons + 1] = GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), HISTORY_SHOW, f.historyShow or "all",
            GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_BIDS_TO_SHOW_ALL),
            function(value) f.historyShow = value end)
    end
    -- Guild goes last of the drop-downs.
    table.insert(buttons, table.remove(buttons, 1))
    if f.view == "bids" then
        AddBidButtons(self, buttons)
    end
    return buttons
end

function TraderWeek:RegisterTab()
    local f = self.sv.filter
    if not VIEW_BY_ID[f.view] then f.view = "weeks" end
    local mf = self.sv.memberFilter
    local function Members() return f.view == "members" end
    f.weekOffset, f.sort, f.desc = nil, nil, nil
    f.period = f.period or "this"
    f.sorts = f.sorts or {}
    f.search = f.search or ""
    -- The longer handlers are named local functions, not multi-line table fields (the checker reads
    -- `UpperCaseName = function(` lines as globals).
    local function TabSort(key)
        if Members() then self:MemberTabSort(mf, key) return end
        local view = self.views[f.view]
        if not view then return end
        local sort = f.sorts[f.view] or { key = view.sort, desc = view.sort ~= "label" }
        if sort.key == key then sort.desc = not sort.desc else sort.key, sort.desc = key, key ~= "label" end
        f.sorts[f.view] = sort
    end
    local function TabRows()
        if not Members() then return self:TabRows() end
        -- the search box matches the member's name
        local rows, search = self:GetMemberRows(), zo_strlower(zo_strtrim(f.search or ""))
        if search == "" then return rows end
        local kept = {}
        for _, row in ipairs(rows) do
            if zo_strlower(Plain(row.cells[1])):find(search, 1, true) then kept[#kept + 1] = row end
        end
        return kept
    end
    local function TraderOffText()
        return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES_TRACKING))
    end
    GT.Report:RegisterTab({
        id = "trader",
        GetOffText = TraderOffText,
        title = GetString(SI_GUILDHISTORYEVENTCATEGORY3),
        about = {
            GetString(SI_FURYSGUILDTOOLSET_SHOWS_WHAT_EACH_WEEK_S_GUILD),
            GetString(SI_FURYSGUILDTOOLSET_VIEW_MEMBER_SALES_SHOWS_ONE_TRADER),
            GetString(SI_FURYSGUILDTOOLSET_TOTALS_ARE_PER_TRADER_WEEK_FROM),
        },
        emptyText = function()
            if Members() then return GetString(SI_FURYSGUILDTOOLSET_NO_SALES_OR_BANK_ACTIVITY_FOR) end
            return GetString(SI_FURYSGUILDTOOLSET_NO_TRADER_WEEKS_YET_THEY_FILL)
        end,
        tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_MANAGEMENT_WHAT_EACH_WEEK_S),
        columns = function()
            if Members() then return MEMBER_COLUMNS end
            if self.views[f.view] then return self.views[f.view].columns end
            return f.view == "traders" and TRADER_COLUMNS or WEEK_COLUMNS
        end,
        sortKey = function()
            if Members() then return mf.sort, mf.desc end
            local sort = f.sorts[f.view]
            if sort then return sort.key, sort.desc end
            local view = self.views[f.view]
            if view then return view.sort, view.sort ~= "label" end
            return nil, false
        end,
        OnSort = TabSort,
        searchable = true,
        searchText = f.search,
        OnSearchChanged = function(text) f.search = text end,
        GetSummary = function() return Members() and self:GetMemberSummary() or self:GetSummary() end,
        GetRows = TabRows,
        footer = function() return TabButtons(self, f, mf) end,
        GetExportLines = function() return Members() and self:GetMemberExportLines() or self:GetExportLines() end,
    })
end

-- Settings

function TraderWeek:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_TRADER_AND_SALES),
        state = function() return sv.enabled end, controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_WEEKLY_TRADER_AND_BANK_TOTALS),
            getFunc = function() return sv.enabled end,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_GUILD_STORE_SALES_AND_TAX_TRADER),
          setFunc = function(v) sv.enabled = v end, default = defaults.enabled, requiresReload = true },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_WEEKS_TO_KEEP), min = 4, max = 52, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TRADER_WEEKS_TO_KEEP),
          getFunc = function() return sv.keepWeeks end, setFunc = function(v) sv.keepWeeks = v; self:Prune() end,
              default = defaults.keepWeeks },
    } }
end
