-- Trader week, the Weeks, Member sales and Traders lists: guild and week filters, columns and lines.

local GT = FurysGuildToolset
local U = GT.Util
local TraderWeek = GT:GetModule("trader")
local WEEK, ShortDate, KioskName = TraderWeek.WEEK, TraderWeek.ShortDate, TraderWeek.KioskName
local Revenue, GoldOut, NetGold = TraderWeek.Revenue, TraderWeek.GoldOut, TraderWeek.NetGold
local Sellers, KioskList = TraderWeek.Sellers, TraderWeek.KioskList

-- The Guild drop-down takes several ticks. This is the one guild picked, or nil for All guilds and for
-- several; GetGuildsShown lists them.
function TraderWeek:GetGuildFilter(filter)
    return GT.Report.OneGuild((filter or self.sv.filter).guildId)
end

-- "All guilds" means the guilds ticked in the guild settings (every guild while none is).
function TraderWeek:GetGuildsShown(filter)
    local value = (filter or self.sv.filter).guildId
    -- one or several picked
    if GT.Report.GuildsText(value, "") ~= "" then
        return GT.Report.GuildsShown(value)
    end
    if not GT:AnyAlertGuild() then return U.GetGuildIds() end
    local list = {}
    for _, id in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(id) then list[#list + 1] = id end
    end
    return list
end

-- Newest first. withNext adds next week, which only holds bids placed for it so far.
function TraderWeek:GetWeekStarts(withNext)
    local current = self:CurrentWeekStart()
    local list = {}
    if withNext then list[1] = current + WEEK end
    for i = 0, self.sv.keepWeeks - 1 do list[#list + 1] = current - i * WEEK end
    return list
end

-- Member sales week: nil means all stored weeks (weekOffset -1).
function TraderWeek:SelectedWeekStart()
    if self.sv.memberFilter.weekOffset < 0 then return nil end
    local offset = zo_clamp(self.sv.memberFilter.weekOffset, 0, self.sv.keepWeeks - 1)
    return self:CurrentWeekStart() - offset * WEEK
end

-- Start of the oldest stored week with any data, for the guilds shown on Member sales.
function TraderWeek:OldestWeekStart()
    local oldest
    for _, guildId in ipairs(self:GetGuildsShown(self.sv.memberFilter)) do
        for start in pairs(self.data.weeks[guildId] or {}) do
            if not oldest or start < oldest then oldest = start end
        end
    end
    return oldest
end

-- "All weeks (since Oct 06)": everything the addon has stored, which is at most the
-- "Weeks to keep" setting and never earlier than the first-run look-back.
function TraderWeek:SelectedWeekLabel()
    local start = self:SelectedWeekStart()
    if start then return self:WeekLabel(start) end
    local oldest = self:OldestWeekStart()
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS_SINCE_DATE), ShortDate(oldest))
        or GetString(SI_FURYSGUILDTOOLSET_ALL_WEEKS)
end

-- Rows: weeks view

local WEEK_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_WEEK), width = 215,
        tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_WEEKS_START_WHEN_TRADERS_CHANGE) },
    { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_YOU_WON_OR_HIRED) },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 70, tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD_IN_THE_GUILD_STORE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_EARNED), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_EACH) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN), width = 115,
        tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_MEMBERS_DEPOSITED_COUNTS_AS_GUILD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST), width = 120,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THIS_WEEK_S_TRADER_REALLY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE_COST), width = 130,
        tip = GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_EARNED_PLUS_GOLD_MEMBERS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT), width = 115,
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THAT_LEFT_THE_BANK_FOR) },
}

local function GoldCell(amount)
    -- In Stealth mode every gold cell reads the same, zeros included, so a column does not show who
    -- has an amount and who has none
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end
    if amount == 0 then return "|c" .. GT.Theme.HEX.MUTED .. "0|r" end
    return U.FormatGold(amount)
end

local function Percent(part, whole)
    if whole <= 0 then return nil end
    return math.floor(part * 100 / whole + 0.5)
end

-- Green when the tax covered the cost, red when it fell short.
local function BalanceCell(tax, cost)
    local diff = tax - cost
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end   -- no sign, color or percent either
    if cost == 0 and tax == 0 then return "|c" .. GT.Theme.HEX.MUTED .. "0|r" end
    local pct = Percent(tax, cost)
    local text = (diff >= 0 and "+" or "-") .. U.FormatGold(math.abs(diff)) .. (pct and string.format(" (%d%%)", pct) or "")
    return (diff >= 0 and "|c" .. GT.Theme.HEX.GOOD or "|c" .. GT.Theme.HEX.BAD) .. text .. "|r"
end

local RESULT_LABEL = { won = GetString(SI_FURYSGUILDTOOLSET_WON_2), lost = GetString(SI_FURYSGUILDTOOLSET_LOST_REFUNDED),
    pending = GetString(SI_FURYSGUILDTOOLSET_BIDDING_OPEN),
    unknown = GetString(SI_FURYSGUILDTOOLSET_UNKNOWN) }

local function BidLines(o)
    local parts = {}
    for _, b in ipairs(o.bids) do
        parts[#parts + 1] = string.format("  %s %s (%s%s)", KioskName(b.k) or "?", U.FormatGold(b.a), RESULT_LABEL[b.result],
            (b.who and b.who ~= "") and (", " .. b.who) or "")
    end
    return parts
end

function TraderWeek:WeekTooltip(guildId, start, w, o, prev)
    local lines = { U.GuildName(guildId) .. ", " .. self:WeekLabel(start) }
    lines[#lines + 1] = string.format(GetString(o.pending and SI_FURYSGUILDTOOLSET_TRADER_NAME_BIDDING_STILL_OPEN
            or SI_FURYSGUILDTOOLSET_TRADER_NAME),
        o.won or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN))
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_ITEMS_BY_SELLERS_SOLD_FOR), w.sales, w.qty, Sellers(w),
        U.FormatGold(w.value), U.FormatGold(w.tax))
    if #o.bids > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BIDS_FOR_THIS_WEEK_S_TRADER), U.FormatGold(o.all))
        for _, line in ipairs(BidLines(o)) do lines[#lines + 1] = line end
    end
    if #w.hireList > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HIRED_OUTRIGHT_LIST), KioskList(w.hireList))
    end
    if o.pending then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST_KNOWN_AFTER_THE_TRADER)
    elseif o.costKnown then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_COST_REVENUE_COVERED_OF_IT), U.FormatGold(o.cost),
            Percent(Revenue(w), o.cost) and (Percent(Revenue(w), o.cost) .. "%") or "all")
    else
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST_UNKNOWN_THE_BID_WAS)
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_MEMBER_DEPOSITS), U.FormatGold(Revenue(w)),
        U.FormatGold(w.tax),
        U.FormatGold(w.goldIn))
    if prev and not o.pending then
        local now, before = Revenue(w), Revenue(prev)
        local change = Percent(now - before, before)
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_REVENUE_VS_THE_WEEK_BEFORE), (now >= before) and "+" or "-",
            U.FormatGold(math.abs(now - before))) .. (change and string.format(" (%+d%%)", change) or "")
    end
    if w.heraldry > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HERALDRY_GOLD), U.FormatGold(w.heraldry))
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GOLD_IN_DEPOSITS_WITHDRAWN_BY_MEMBERS), U.FormatGold(w.goldIn),
        w.goldInN,
        U.FormatGold(w.goldOut), w.goldOutN)
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT_IN_ALL_TRADER_HERALDRY), U.FormatGold(GoldOut(w, o)))
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ITEMS_STACKS_IN_ITEMS_STACKS_OUT), w.stacksIn, w.qtyIn, w.stacksOut,
        w.qtyOut)
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_NET_TAX_AND_DEPOSITS_MINUS_GOLD), U.FormatGold(NetGold(w, o)))
    if w.bankGold then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BANK_GOLD_COUNTED), U.FormatGold(w.bankGold),
            U.ShownDate(w.bankGoldTs))
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ROSTER_JOINED_LEFT_KICKED), w.joined, w.left, w.kicked)
    return table.concat(lines, "\n")
end

local function CostCells(o, w)
    if o.pending then return GetString(SI_FURYSGUILDTOOLSET_BIDDING), "" end
    if not o.costKnown then return "|c" .. GT.Theme.HEX.SUB .. "?|r", "" end
    return GoldCell(o.cost), BalanceCell(Revenue(w), o.cost)
end

function TraderWeek:GetWeekRows()
    local rows = {}
    local guilds = self:GetGuildsShown()
    local showGuild = #guilds > 1
    for _, guildId in ipairs(guilds) do
        for _, start in ipairs(self:GetWeekStarts(true)) do
            local w = self:GetWeek(guildId, start)
            if w then
                local o = self:GetTraderOutcome(start, w)
                local label = (showGuild and (U.GuildName(guildId) .. ": ") or "") .. self:WeekLabel(start)
                local costCell, balanceCell = CostCells(o, w)
                rows[#rows + 1] = {
                    cells = { label, o.won or "|c" .. GT.Theme.HEX.SUB .. "-|r", tostring(w.sales), GoldCell(w.tax), GoldCell(w.goldIn),
                        costCell,
                              balanceCell, GoldCell(GoldOut(w, o)) },
                    tooltip = self:WeekTooltip(guildId, start, w, o, self:GetWeek(guildId, start - WEEK)),
                }
            end
        end
    end
    return rows
end

-- Rows: members view

local MEMBER_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 236, sort = "name" },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 110, sort = "sales",
        tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_THIS_MEMBER_SOLD_IN_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 125, sort = "value",
        tip = GetString(SI_FURYSGUILDTOOLSET_TOTAL_PRICE_OF_WHAT_THEY_SOLD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_MADE), width = 115, sort = "tax",
        tip = GetString(SI_FURYSGUILDTOOLSET_TAX_THE_GUILD_EARNED_FROM_THEIR) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_GIVEN), width = 120, sort = "goldIn",
        tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_THEY_DEPOSITED_IN_THE_GUILD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_GIVEN), width = 115, sort = "stacksIn",
        tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_THEY_DEPOSITED_ITEMS_IN_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_TAKEN), width = 115, sort = "goldOut",
        tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_THEY_WITHDREW) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN), width = 110, sort = "stacksOut",
        tip = GetString(SI_FURYSGUILDTOOLSET_STACKS_THEY_WITHDREW) },
}

local SORT_VALUE = {
    sales = function(m) return m.s end,
    value = function(m) return m.v end,
    tax = function(m) return m.x end,
    goldIn = function(m) return m.gi end,
    stacksIn = function(m) return m.si end,
    goldOut = function(m) return m.go end,
    stacksOut = function(m) return m.so end,
}

local MEMBER_FIELDS = { "s", "v", "x", "gi", "go", "si", "qi", "so", "qo" }

local function ZeroTotals()
    local total = {}
    for _, field in ipairs(MEMBER_FIELDS) do total[field] = 0 end
    return total
end

-- All weeks: each member's totals over every stored week of a guild, added to the list.
local function AddAllWeeks(list, guildId, weeks)
    local byName = {}
    for _, w in pairs(weeks) do
        for name, m in pairs(w.members) do
            local total = byName[name]
            if not total then
                total = ZeroTotals()
                byName[name] = total
                list[#list + 1] = { g = guildId, name = name, m = total }
            end
            for _, field in ipairs(MEMBER_FIELDS) do total[field] = total[field] + m[field] end
        end
    end
end

function TraderWeek:GetMemberList()
    local start = self:SelectedWeekStart()
    local list = {}
    local guilds = self:GetGuildsShown(self.sv.memberFilter)
    for _, guildId in ipairs(guilds) do
        local w = start and self:GetWeek(guildId, start)
        for name, m in pairs(w and w.members or {}) do
            list[#list + 1] = { g = guildId, name = name, m = m }
        end
        if not start then AddAllWeeks(list, guildId, self.data.weeks[guildId] or {}) end
    end
    local f = self.sv.memberFilter
    local get = SORT_VALUE[f.sort]
    table.sort(list, function(a, b)
        if get then
            local va, vb = get(a.m), get(b.m)
            if va ~= vb then
                if f.desc then return va > vb end
                return va < vb
            end
        elseif a.name ~= b.name then
            if f.desc then return zo_strlower(a.name) > zo_strlower(b.name) end
            return zo_strlower(a.name) < zo_strlower(b.name)
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.g < b.g
    end)
    return list, #guilds > 1
end

-- Sales rank by Sold for within each guild, counting only members who sold something.
local function RankSellers(list)
    local byGuild = {}
    for _, e in ipairs(list) do
        if e.m.v > 0 then
            local g = byGuild[e.g]
            if not g then g = {}; byGuild[e.g] = g end
            g[#g + 1] = e
        end
    end
    for _, g in pairs(byGuild) do
        table.sort(g, function(a, b) return a.m.v > b.m.v end)
        for i, e in ipairs(g) do
            e.rank = (i > 1 and g[i - 1].m.v == e.m.v) and g[i - 1].rank or i
            e.sellers = #g
        end
    end
end

function TraderWeek:GetMemberRows()
    local rows = {}
    local list, showGuild = self:GetMemberList()
    RankSellers(list)
    for _, e in ipairs(list) do
        local m = e.m
        rows[#rows + 1] = {
            cells = { showGuild and (e.name .. "  |c" .. GT.Theme.HEX.SUB .. U.GuildName(e.g) .. "|r") or e.name, tostring(m.s),
                GoldCell(m.v),
                      GoldCell(m.x), GoldCell(m.gi), tostring(m.si), GoldCell(m.go), tostring(m.so) },
            tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_LISTINGS_FOR_TAX_GAVE_AND),
                e.name, U.GuildName(e.g), m.s, U.FormatGold(m.v), U.FormatGold(m.x), U.FormatGold(m.gi), m.si, m.qi,
                U.FormatGold(m.go), m.so, m.qo,
                e.rank and string.format(GetString(SI_FURYSGUILDTOOLSET_SELLER_N_RIGHT_CLICK_TO_WHISPER_MAIL), e.rank, e.name)
                    or string.format(GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_TO_WHISPER_OR_MAIL_NAME), e.name)),
            OnRightClick = function(control) self:ContactMenu(control, e) end,
        }
    end
    return rows
end

-- Rows of the traders view: one row per trader you held, for as many weeks in a row as you held it.

local TRADER_COLUMNS = {
    { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 200, tip = GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_YOU_WON_OR_HIRED_2) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WEEKS), width = 175, tip = GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_WEEKS_YOU_HELD_IT) },
    { title = GetString(SI_FURYSGUILDTOOLSET_COST), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THOSE_WEEKS_COST_THE_WINNING) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE), width = 120,
        tip = GetString(SI_FURYSGUILDTOOLSET_SALES_TAX_PLUS_GOLD_MEMBERS_DEPOSITED) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE_COST), width = 140,
        tip = GetString(SI_FURYSGUILDTOOLSET_REVENUE_MINUS_COST_AND_HOW_MUCH) },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES_WEEK), width = 95, tip = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_ITEMS_SOLD_PER_WEEK) },
    { title = GetString(SI_FURYSGUILDTOOLSET_REVENUE_WK), width = 110,
        tip = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_REVENUE_TAX_PLUS_MEMBER_DEPOSITS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_VS_BEFORE), width = 100,
        tip = GetString(SI_FURYSGUILDTOOLSET_REVENUE_PER_WEEK_COMPARED_WITH_THE) },
}

function TraderWeek:GetStints(guildId)
    local stints = {}
    local starts = self:GetWeekStarts()
    for i = #starts, 1, -1 do   -- oldest first
        local start = starts[i]
        local w = self:GetWeek(guildId, start)
        if w then
            local o = self:GetTraderOutcome(start, w)
            local last = stints[#stints]
            local name = o.won or GetString(SI_FURYSGUILDTOOLSET_NO_TRADER)
            if not last or last.name ~= name or last.last ~= start - WEEK then
                last = { g = guildId, name = name, first = start, last = start, weeks = 0, cost = 0, tax = 0, goldIn = 0, sales = 0,
                    value = 0, costKnown = true }
                stints[#stints + 1] = last
            end
            last.last = start
            last.weeks = last.weeks + 1
            last.cost = last.cost + o.cost
            last.tax = last.tax + w.tax
            last.goldIn = last.goldIn + w.goldIn
            last.rev = last.tax + last.goldIn
            last.sales = last.sales + w.sales
            last.value = last.value + w.value
            if not o.costKnown then last.costKnown = false end
        end
    end
    for i, st in ipairs(stints) do st.prev = stints[i - 1] end
    return stints
end

function TraderWeek:GetTraderRows()
    local rows = {}
    local guilds = self:GetGuildsShown()
    local showGuild = #guilds > 1
    for _, guildId in ipairs(guilds) do
        local stints = self:GetStints(guildId)
        for i = #stints, 1, -1 do   -- newest first
            local st = stints[i]
            local perWeek = math.floor(st.rev / st.weeks)
            local vs = ""
            if st.prev then
                local prevPerWeek = st.prev.rev / st.prev.weeks
                local pct = Percent(perWeek - prevPerWeek, prevPerWeek)
                vs = pct and string.format("%s%+d%%|r", pct >= 0 and "|c" .. GT.Theme.HEX.GOOD or "|c" .. GT.Theme.HEX.BAD, pct) or ""
            end
            local range = ShortDate(st.first) .. " - " .. ShortDate(st.last + WEEK)
            local tip = { string.format(GetString(st.weeks == 1 and SI_FURYSGUILDTOOLSET_GUILD_TRADER_1_WEEK
                    or SI_FURYSGUILDTOOLSET_GUILD_TRADER_N_WEEKS),
                U.GuildName(guildId), st.name, st.weeks),
                string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_ITEMS_FOR_TAX), st.sales, U.FormatGold(st.value), U.FormatGold(st.tax)),
                string.format(GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_MEMBER_DEPOSITS_2), U.FormatGold(st.rev), U.FormatGold(st.tax),
                    U.FormatGold(st.goldIn)),
                st.costKnown and string.format(GetString(SI_FURYSGUILDTOOLSET_COST_2), U.FormatGold(st.cost))
                    or GetString(SI_FURYSGUILDTOOLSET_COST_SOME_WEEKS_BIDS_WERE_PLACED) }
            if st.prev then
                tip[#tip + 1] = string.format(GetString(st.prev.weeks == 1 and SI_FURYSGUILDTOOLSET_BEFORE_REVENUE_PER_WEEK_OVER_1_WEEK
                        or SI_FURYSGUILDTOOLSET_BEFORE_REVENUE_PER_WEEK_OVER_N_WEEKS),
                    st.prev.name,
                    U.FormatGold(math.floor(st.prev.rev / st.prev.weeks)), st.prev.weeks)
            end
            rows[#rows + 1] = {
                cells = { showGuild and (st.name .. "  |c" .. GT.Theme.HEX.SUB .. U.GuildName(guildId) .. "|r") or st.name,
                          string.format("%s (%d)", range, st.weeks), st.costKnown and GoldCell(st.cost) or "|c" .. GT.Theme.HEX.SUB
                              .. "?|r",
                          GoldCell(st.rev), st.costKnown and BalanceCell(st.rev, st.cost) or "",
                          tostring(math.floor(st.sales / st.weeks)), GoldCell(perWeek), vs },
                tooltip = table.concat(tip, "\n"),
            }
        end
    end
    return rows
end

-- For the other trader week files.
TraderWeek.WEEK_COLUMNS, TraderWeek.GoldCell, TraderWeek.Percent = WEEK_COLUMNS, GoldCell, Percent
TraderWeek.BalanceCell, TraderWeek.RESULT_LABEL = BalanceCell, RESULT_LABEL
TraderWeek.MEMBER_COLUMNS, TraderWeek.RankSellers = MEMBER_COLUMNS, RankSellers
TraderWeek.TRADER_COLUMNS = TRADER_COLUMNS
