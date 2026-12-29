-- Trader week, more views (sales per day, top sellers and so on). Each view: columns (with sort keys), a
-- default sort, build() -> entries, and per entry cells / tip / sort values. All sorting and the search box
-- are handled in ViewRows (TraderWeekTab.lua).

local GT = FurysGuildToolset
local U = GT.Util
local TraderWeek = GT:GetModule("trader")
local WEEK, Revenue, Sellers = TraderWeek.WEEK, TraderWeek.Revenue, TraderWeek.Sellers
local GoldCell, Percent, BalanceCell = TraderWeek.GoldCell, TraderWeek.Percent, TraderWeek.BalanceCell

-- The choices of the Period button.
local PERIODS = {
    { id = "this", label = GetString(SI_LIBFURY_W_THIS_WEEK) },
    { id = "last", label = GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_2) },
    { id = "4", label = GetString(SI_FURYSGUILDTOOLSET_LAST_4_WEEKS) },
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_KEPT_WEEKS) },
}
local DIM = "|c" .. GT.Theme.HEX.SUB
local GOOD, BAD = "|c" .. GT.Theme.HEX.GOOD, "|c" .. GT.Theme.HEX.BAD

local function Plain(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Avg(total, n)
    if n <= 0 then return 0 end
    return math.floor(total / n + 0.5)
end

local function Share(part, whole)
    local pct = Percent(part, whole)
    return pct and (pct .. "%") or "-"
end

-- Trader week starts the Period button covers, newest first.
function TraderWeek:PeriodStarts()
    local cur = self:CurrentWeekStart()
    local period = self.sv.filter.period
    if period == "last" then return { cur - WEEK } end
    if period == "4" then return { cur, cur - WEEK, cur - 2 * WEEK, cur - 3 * WEEK } end
    if period == "all" then return self:GetWeekStarts() end
    return { cur }
end

function TraderWeek:PeriodText()
    local period = self.sv.filter.period
    for _, p in ipairs(PERIODS) do if p.id == period then return zo_strlower(p.label) end end
    return GetString(SI_FURYSGUILDTOOLSET_THIS_WEEK_3)
end

-- Adds the { n, q, v, x } tables under field of every week in the period, per key.
-- Returns { key = { key, g, n, q, v, x, weeks, l } }.
local function AddSeller(out, guildId, name, m)
    if not (m.s > 0) then return end
    local id = guildId .. "\t" .. name
    local t = out[id] or { name = name, g = guildId, n = 0, v = 0, x = 0, weeks = 0 }
    t.n, t.v, t.x, t.weeks = t.n + m.s, t.v + m.v, t.x + m.x, t.weeks + 1
    out[id] = t
end

function TraderWeek:SumDetails(field)
    local out = {}
    local showGuild = #self:GetGuildsShown() > 1
    for _, guildId in ipairs(self:GetGuildsShown()) do
        for _, start in ipairs(self:PeriodStarts()) do
            local w = self:GetWeek(guildId, start)
            for key, e in pairs(w and w[field] or {}) do
                local id = showGuild and (guildId .. "\t" .. key) or key
                out[id] = out[id] or { key = key, g = guildId, n = 0, q = 0, v = 0, x = 0, weeks = 0 }
                local t = out[id]
                t.n, t.q, t.v, t.x, t.weeks = t.n + e.n, t.q + (e.q or 0), t.v + e.v, t.x + e.x, t.weeks + 1
                t.l = t.l or e.l
            end
        end
    end
    return out, showGuild
end

local function WithGuild(text, e, showGuild)
    if showGuild then return text .. "  " .. DIM .. U.GuildName(e.g) .. "|r" end
    return text
end

local function ToList(map)
    local list = {}
    for _, e in pairs(map) do list[#list + 1] = e end
    return list
end

local function Total(list, field)
    local total = 0
    for _, e in ipairs(list) do total = total + e[field] end
    return total
end

local NUM = function(field) return function(e) return e[field] end end
local LABEL = function(e) return zo_strlower(Plain(e.label)) end

TraderWeek.views = {}
local V = TraderWeek.views

-- 1: sales per day
V.days = {
    sort = "label",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_DAY_2), width = 200, sort = "label",
            tip = GetString(SI_FURYSGUILDTOOLSET_MIDNIGHT_TO_MIDNIGHT_ON_YOUR_PC) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 80, sort = "q",
            tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD_A_SALE_CAN_BE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 125, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 110, sort = "x",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_THE_2) },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 120, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE), width = 80, sort = "x",
            tip = GetString(SI_FURYSGUILDTOOLSET_THIS_DAY_S_SHARE_OF_THE) },
    },
    values = { label = function(e) return e.day end, avg = function(e) return Avg(e.v, e.n) end },
    build = function(self)
        local starts = self:PeriodStarts()
        local from, to = starts[#starts], starts[1] + WEEK
        local list, guilds = {}, self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            for day, e in pairs(self.data.days[guildId] or {}) do
                if day + 86400 > from and day < to then
                    list[#list + 1] = { day = day, g = guildId, n = e.n, q = e.q, v = e.v, x = e.x,
                        label = WithGuild(GT.Theme.OsDate("%a %b %d", day), { g = guildId }, showGuild) }
                end
            end
        end
        local best
        for _, e in ipairs(list) do if not best or e.x > best.x then best = e end end
        if best and best.x > 0 then best.best = true end
        return list, Total(list, "x")
    end,
    cells = function(e, total)
        return { e.best and (GOOD .. string.format(GetString(SI_FURYSGUILDTOOLSET_DAY_BEST_DAY), e.label)) or e.label, tostring(e.n),
            tostring(e.q), GoldCell(e.v),
            GoldCell(e.x), GoldCell(Avg(e.v, e.n)), Share(e.x, total) }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_ITEMS_FOR_TAX), Plain(e.label), e.n, e.q, U.FormatGold(e.v),
        U.FormatGold(e.x)) end,
}

-- 2: this week against last week
local COMPARE = {
    { GetString(SI_FURYSGUILDTOOLSET_SALES), function(w) return w.sales end },
    { GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD), function(w) return w.qty end },
    { GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), function(w) return w.value end, true },
    { GetString(SI_FURYSGUILDTOOLSET_TAX_2), function(w) return w.tax end, true },
    { GetString(SI_FURYSGUILDTOOLSET_SELLERS_2), function(w) return Sellers(w) end },
    { GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), function(w) return Avg(w.value, w.sales) end, true },
    { GetString(SI_FURYSGUILDTOOLSET_MEMBER_DEPOSITS), function(w) return w.goldIn end, true },
    { GetString(SI_FURYSGUILDTOOLSET_REVENUE_TAX_DEPOSITS), function(w) return Revenue(w) end, true },
}
V.compare = {
    sort = "order",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_WHAT), width = 260, sort = "label" },
        { title = GetString(SI_LIBFURY_W_THIS_WEEK), width = 140, sort = "now",
            tip = GetString(SI_FURYSGUILDTOOLSET_STILL_RUNNING_IT_IS_NOT_A) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_2), width = 140, sort = "before" },
        { title = GetString(SI_FURYSGUILDTOOLSET_CHANGE), width = 140, sort = "change" },
        { title = GetString(SI_FURYSGUILDTOOLSET_CHANGE_2), width = 100, sort = "pct" },
    },
    values = { order = function(e) return -e.order end, pct = function(e) return e.pct or -math.huge end },
    build = function(self)
        local list, guilds = {}, self:GetGuildsShown()
        local showGuild = #guilds > 1
        local cur = self:CurrentWeekStart()
        local empty = { members = {}, sales = 0, qty = 0, value = 0, tax = 0, goldIn = 0 }
        for gi, guildId in ipairs(guilds) do
            local now = self:GetWeek(guildId, cur) or empty
            local before = self:GetWeek(guildId, cur - WEEK) or empty
            for i, m in ipairs(COMPARE) do
                local a, b = m[2](now), m[2](before)
                list[#list + 1] = { label = WithGuild(m[1], { g = guildId }, showGuild), now = a, before = b, change = a - b,
                    pct = Percent(a - b, b), gold = m[3], order = gi * 100 + i }
            end
        end
        return list
    end,
    cells = function(e)
        local fmt = e.gold and GoldCell or tostring
        local color = e.change >= 0 and GOOD or BAD
        local change = (e.change >= 0 and "+" or "-") .. (e.gold and U.FormatGold(math.abs(e.change)) or tostring(math.abs(e.change)))
        -- A hidden gold line shows no sign, color or percent either
        if e.gold and LibFury:HidesGold() then
            return { e.label, fmt(e.now), fmt(e.before), LibFury.MASK_TEXT, LibFury.MASK_TEXT }
        end
        return { e.label, fmt(e.now), fmt(e.before), color .. change .. "|r", e.pct and string.format("%s%+d%%|r", color, e.pct) or "-" }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_LABEL_THIS_TRADER_WEEK_SO_FAR), Plain(e.label)) end,
}

-- 3: projected week
V.projection = {
    sort = "label",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 160, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_WEEK_DONE), width = 90, sort = "done",
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_MUCH_OF_THIS_TRADER_WEEK) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES_SO_FAR), width = 100, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_SO_FAR), width = 115, sort = "x" },
        -- Deposits get their own column and the tax-only result sits next to the result with deposits,
        -- so the row adds up on screen. Projected sales moved to the hover. Narrower first columns so
        -- "With deposits" fits inside the window.
        { title = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_TAX), width = 120, sort = "px",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_TAX_SO_FAR_CARRIED_ON) },
        { title = GetString(SI_FURYSGUILDTOOLSET_DEPOSITS_SO_FAR), width = 130, sort = "deposits",
            tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_MEMBERS_DEPOSITED_THIS_WEEK_SO) },
        { title = GetString(SI_FURYSGUILDTOOLSET_TRADER_COST), width = 110, sort = "cost" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_COST), width = 140, sort = "taxleft",
            tip = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_TAX_MINUS_WHAT_THE_TRADER) },
        { title = GetString(SI_FURYSGUILDTOOLSET_WITH_DEPOSITS), width = 160, sort = "left",
            tip = GetString(SI_FURYSGUILDTOOLSET_PROJECTED_TAX_PLUS_THE_DEPOSITS_SO) },
    },
    values = { left = function(e) return e.left or -math.huge end, taxleft = function(e) return e.cost and (e.px - e.cost)
        or -math.huge end,
        cost = function(e) return e.cost or -1 end },
    build = function(self)
        local list = {}
        local cur = self:CurrentWeekStart()
        local elapsed = math.max(GetTimeStamp() - cur, 3600)
        local scale = WEEK / elapsed
        for _, guildId in ipairs(self:GetGuildsShown()) do
            local w = self:GetWeek(guildId, cur)
            if w then
                local o = self:GetTraderOutcome(cur, w)
                local e = { label = U.GuildName(guildId), g = guildId, done = math.floor(elapsed * 100 / WEEK), n = w.sales, x = w.tax,
                    pn = math.floor(w.sales * scale + 0.5), px = math.floor(w.tax * scale + 0.5), deposits = w.goldIn }
                if o.costKnown and not o.pending then
                    e.cost = o.cost
                    e.left = e.px + w.goldIn - o.cost
                end
                list[#list + 1] = e
            end
        end
        return list
    end,
    cells = function(e)
        return { e.label, e.done .. "%", tostring(e.n), GoldCell(e.x), GoldCell(e.px), GoldCell(e.deposits),
            e.cost and GoldCell(e.cost) or (DIM .. "?|r"), e.cost and BalanceCell(e.px, e.cost) or "",
            e.left and BalanceCell(e.px + e.deposits, e.cost) or "" }
    end,
    tip = function(e)
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OF_THE_TRADER_WEEK_HAS_PASSED),
            e.label, e.done, e.pn, U.FormatGold(e.px), e.cost
                and string.format(GetString(SI_FURYSGUILDTOOLSET_WITH_IN_MEMBER_DEPOSITS_SO_FAR),
                U.FormatGold(e.deposits), U.FormatGold(e.px + e.deposits), U.FormatGold(e.cost))
                    or GetString(SI_FURYSGUILDTOOLSET_THE_TRADER_COST_ISN_T_KNOWN))
    end,
}

-- 4: average sale and sellers per week
V.stats = {
    sort = "start",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_WEEK), width = 230, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 80, sort = "q" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SELLERS_2), width = 80, sort = "sellers",
            tip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_SOLD_AT_LEAST_ONCE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 115, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_PER_SALE), width = 105, sort = "avgx" },
    },
    values = { start = function(e) return e.start end, avg = function(e) return Avg(e.v, e.n) end,
        avgx = function(e) return Avg(e.x, e.n) end },
    build = function(self)
        local list, guilds = {}, self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            for _, start in ipairs(self:PeriodStarts()) do
                local w = self:GetWeek(guildId, start)
                if w and w.sales > 0 then
                    list[#list + 1] = { start = start, g = guildId, label = WithGuild(self:WeekLabel(start), { g = guildId }, showGuild),
                        n = w.sales, q = w.qty, v = w.value, x = w.tax, sellers = Sellers(w) }
                end
            end
        end
        return list
    end,
    cells = function(e)
        return { e.label, tostring(e.n), tostring(e.q), tostring(e.sellers), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.n)),
            GoldCell(Avg(e.x, e.n)) }
    end,
    tip = function(e)
        return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_BY_SELLERS_ON_AVERAGE_TAX), Plain(e.label), e.n, e.sellers,
            U.FormatGold(Avg(e.v, e.n)), U.FormatGold(Avg(e.x, e.n)))
    end,
}

-- 5: top sellers
V.sellers = {
    sort = "x",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_SELLER), width = 230, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_MADE), width = 115, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_TAX), width = 110, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_WEEKS_SOLD), width = 100, sort = "weeks",
            tip = GetString(SI_FURYSGUILDTOOLSET_TRADER_WEEKS_IN_THE_PERIOD_THEY) },
    },
    values = { avg = function(e) return Avg(e.v, e.n) end },
    build = function(self)
        local out = {}
        local showGuild = #self:GetGuildsShown() > 1
        for _, guildId in ipairs(self:GetGuildsShown()) do
            for _, start in ipairs(self:PeriodStarts()) do
                local w = self:GetWeek(guildId, start)
                for name, m in pairs(w and w.members or {}) do AddSeller(out, guildId, name, m) end
            end
        end
        local list = ToList(out)
        for _, e in ipairs(list) do e.label = WithGuild(e.name, e, showGuild) end
        return list, Total(list, "x")
    end,
    cells = function(e, total)
        return { e.label, tostring(e.n), GoldCell(e.v), GoldCell(e.x), Share(e.x, total), GoldCell(Avg(e.v, e.n)), tostring(e.weeks) }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_FOR_TAX_RIGHT_CLICK_TO), e.name, U.GuildName(e.g), e.n,
        U.FormatGold(e.v), U.FormatGold(e.x)) end,
    menu = function(self, control, e) self:ContactMenu(control, { name = e.name, g = e.g }) end,
}

-- 6: top items
V.items = {
    sort = "v",
    detail = true,
    columns = {
        { title = GetString(SI_LIBFURY_W_ITEM), width = 290, sort = "label" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 75, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 75, sort = "q" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 105, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_PRICE_EACH), width = 110, sort = "each",
            tip = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_PRICE_PER_SINGLE_ITEM) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE), width = 80, sort = "v",
            tip = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_EVERYTHING_SOLD_IN_THE) },
    },
    values = { each = function(e) return Avg(e.v, e.q) end },
    build = function(self)
        local map, showGuild = self:SumDetails("items")
        local list = ToList(map)
        for _, e in ipairs(list) do
            local name = e.key
            if e.l then
                local quality = GetItemLinkDisplayQuality(e.l)
                local color = GetItemQualityColor(quality)
                name = color:Colorize(name)
            end
            e.label = WithGuild(name, e, showGuild)
        end
        return list, Total(list, "v")
    end,
    cells = function(e, total)
        return { e.label, tostring(e.n), tostring(e.q), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.q)), Share(e.v, total) }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_TIMES_ITEMS_FOR_EACH_ON), e.key, e.n, e.q, U.FormatGold(e.v),
        U.FormatGold(Avg(e.v, e.q))) end,
}

-- 7: top buyers
V.buyers = {
    sort = "v",
    detail = true,
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_BUYER), width = 250, sort = "label" },
        { title = GetString(SI_GUILDHISTORYEVENTSUBCATEGORY4), width = 100, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_4), width = 80, sort = "q" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SPENT), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_IT_MADE), width = 115, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_BUY), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 90, sort = "member",
            tip = GetString(SI_FURYSGUILDTOOLSET_WHETHER_THEY_ARE_IN_THAT_GUILD) },
    },
    values = { avg = function(e) return Avg(e.v, e.n) end, member = function(e) return e.member and 1 or 0 end },
    build = function(self)
        local map, showGuild = self:SumDetails("buyers")
        local list = ToList(map)
        for _, e in ipairs(list) do
            e.member = U.IsMember(e.g, e.key)
            e.label = WithGuild(e.key, e, showGuild)
        end
        return list
    end,
    cells = function(e)
        return { e.label, tostring(e.n), tostring(e.q), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.n)), e.member and "yes"
            or (DIM .. "no|r") }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_BOUGHT_TIMES_AT_S_TRADER_FOR), e.key, e.n, U.GuildName(e.g),
        U.FormatGold(e.v)) end,
    menu = function(self, control, e)
        ClearMenu()
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), e.key),
            function() GT.Actions.Warn(e.key, "", "", "whisper") end)
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), e.key),
            function() GT.Actions.Warn(e.key, "", "", "mail") end)
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_TEXT), e.key), function() GT.Report:ShowCopy(e.key) end)
        ShowMenu(control)
    end,
}

-- 8: sales by hour
V.hours = {
    sort = "hour",
    columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_HOUR_2), width = 200, sort = "hour",
            tip = GetString(SI_FURYSGUILDTOOLSET_ON_YOUR_PC_S_CLOCK) },
        { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 80, sort = "n" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SOLD_FOR), width = 130, sort = "v" },
        { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 110, sort = "x" },
        { title = GetString(SI_FURYSGUILDTOOLSET_AVERAGE_SALE), width = 115, sort = "avg" },
        { title = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_SALES), width = 120, sort = "n" },
        { title = "", width = 140, sort = "n", tip = GetString(SI_FURYSGUILDTOOLSET_BUSIER_HOURS_HAVE_LONGER_BARS) },
    },
    values = { hour = function(e) return -e.hour end, avg = function(e) return Avg(e.v, e.n) end },
    build = function(self)
        local map = self:SumDetails("hours")
        local byHour = {}
        for _, e in pairs(map) do
            local h = tonumber(e.key)
            local t = byHour[h] or { hour = h, n = 0, q = 0, v = 0, x = 0 }
            t.n, t.q, t.v, t.x = t.n + e.n, t.q + e.q, t.v + e.v, t.x + e.x
            byHour[h] = t
        end
        local list = {}
        for h = 0, 23 do
            local e = byHour[h] or { hour = h, n = 0, q = 0, v = 0, x = 0 }
            e.label = string.format("%02d:00 - %02d:00", h, (h + 1) % 24)
            list[#list + 1] = e
        end
        local most = 0
        for _, e in ipairs(list) do most = math.max(most, e.n) end
        for _, e in ipairs(list) do e.most = most end
        return list, Total(list, "n")
    end,
    cells = function(e, total)
        local bar = e.most > 0 and string.rep("||", math.floor(e.n * 30 / e.most + 0.5))
            or ""   -- no sales in the period: no bar. "||" shows one bar or ""
        return { e.label, tostring(e.n), GoldCell(e.v), GoldCell(e.x), GoldCell(Avg(e.v, e.n)), Share(e.n, total), "|c"
            .. GT.Theme.HEX.VIOLET .. bar .. "|r" }
    end,
    tip = function(e) return string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_FOR), e.label, e.n, U.FormatGold(e.v)) end,
}

-- For the other trader week files.
TraderWeek.PERIODS, TraderWeek.Plain, TraderWeek.WithGuild, TraderWeek.NUM = PERIODS, Plain, WithGuild, NUM
TraderWeek.LABEL = LABEL
