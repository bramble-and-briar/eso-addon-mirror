-- History tab: its lists (every event, taken items, sellers, members, days), their columns and rows. See HistoryTab.lua.

local GT = FurysGuildToolset
local U = GT.Util
local HT = GT.HistoryTab
local I = HT.inner
local MAX_ROWS_SHOWN, COLOR_OUT, COLOR_DIM, DEFAULT_SORT = I.MAX_ROWS_SHOWN, I.COLOR_OUT, I.COLOR_DIM, I.DEFAULT_SORT
local ItemName, Plain, DayStart = I.ItemName, I.Plain, I.DayStart

local COLOR_IN = "|c" .. GT.Theme.HEX.GOOD
local COLOR_BAD = "|c" .. GT.Theme.HEX.BAD
local COLOR_SUB = "|c" .. GT.Theme.HEX.SUB

local function ShortDate(ts)
    return os.date("%m-%d %H:%M", ts)
end

-- The item name in its quality color, like the game shows it.
local function ColoredItem(link)
    local name = ItemName(link)
    if not link or link == "" then return name end
    local quality = GetItemLinkFunctionalQuality(link)
    if not quality then return name end
    return GetItemQualityColor(quality):Colorize(name)
end

-- Describing one event

local function TypeLabel(e)
    local info = I.EventLog.TYPES[e.t]
    return info and info.label or e.t
end

local function ColoredWhat(e)
    local label = TypeLabel(e)
    if e.t == "item_out" or e.t == "gold_out" or e.t == "kiosk_bid" or e.t == "kiosk_buy" or e.t == "heraldry" then
        return COLOR_OUT .. label .. "|r"
    elseif e.t == "item_in" or e.t == "gold_in" or e.t == "kiosk_refund" or e.t == "join" or e.t == "app_ok" or e.t == "sale" then
        return COLOR_IN .. label .. "|r"
    elseif e.t == "kick" or e.t == "leave" or e.t == "bl_add" or e.t == "demote" or e.t == "app_no" then
        return COLOR_BAD .. label .. "|r"
    end
    return label
end

local function Details(e)
    local t = e.t
    if t == "item_out" or t == "item_in" then
        return string.format("%dx %s", e.qty or 1, ColoredItem(e.link))
    elseif t == "gold_out" or t == "gold_in" or t == "heraldry" then
        return U.FormatGold(e.amount)
    elseif t == "kiosk_bid" or t == "kiosk_buy" or t == "kiosk_refund" then
        if e.kiosk and e.kiosk ~= "" then return string.format("%s, %s", U.FormatGold(e.amount), e.kiosk) end
        return U.FormatGold(e.amount)
    elseif t == "sale" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_X_TO_FOR), e.qty or 1, ColoredItem(e.link), e.target or "?",
            U.FormatGold(e.amount))
    elseif t == "promote" or t == "demote" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_TO_5), e.target or "?", e.rank or "?")
    elseif e.text then
        return e.text
    elseif e.target and e.target ~= e.who then
        return e.target
    end
    return ""
end

-- Full sentence, for the hover text.
local function Sentence(e)
    local who = (e.who and e.who ~= "") and e.who or GetString(SI_FURYSGUILDTOOLSET_THE_GUILD)
    if e.text then return Plain(e.text) end
    local details = Plain(Details(e))
    if e.t == "sale" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_2), who, details)
    end
    if details ~= "" then return string.format("%s: %s %s", who, zo_strlower(TypeLabel(e)), details) end
    return string.format("%s: %s", who, zo_strlower(TypeLabel(e)))
end

-- The Put back / notes column.
function HT:Notes(e, returns)
    local parts = {}
    local r = returns.byEntry[e]
    if e.t == "item_out" then
        local note = I.EventLog.ReturnNote(r, e.ts, self.filter.cat == "items")
        if note then parts[#parts + 1] = note end
    elseif e.t == "item_in" and r then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_4), COLOR_SUB, r.returnQty)
    elseif e.t == "sale" and e.tax then
        parts[#parts + 1] = COLOR_SUB .. string.format(GetString(SI_FURYSGUILDTOOLSET_TAX_AMOUNT), U.FormatGold(e.tax)) .. "|r"
    end
    return table.concat(parts, "  ")
end

function HT:Tooltip(e, returns)
    local lines = { Sentence(e), U.GuildName(e.g), U.ShownDate(e.ts) }
    local r = returns.byEntry[e]
    if e.t == "item_out" then
        local state = I.EventLog.ReturnState(r)
        if state == "whole" then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_WHOLE_BY), COLOR_IN, r.returned,
                U.ShownDate(r.lastTs))
        elseif state == "partial" then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_OF_BY_USED_OR), COLOR_OUT, r.returned, r.taken,
                U.ShownDate(r.lastTs), r.taken - r.returned)
        else
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_PUT_BACK_WITHIN_H),
                GT:GuildSettings(self.log, e.g).returnHours)
        end
    elseif e.t == "item_in" and r then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_OF_AN_EARLIER_WITHDRAWAL), r.returnQty)
    elseif e.t == "sale" then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SELLER_BUYER_TAX), e.who ~= "" and e.who or "?", e.target or "?",
            U.FormatGold(e.tax))
    end
    if e.live then
        lines[#lines + 1] = COLOR_DIM .. GetString(SI_FURYSGUILDTOOLSET_READ_FROM_LIBHISTOIRE_S_SAVED_HISTORY)
    end
    return table.concat(lines, "\n")
end

-- Right-click menu: contact them, see all their history, watchlist, bank alerts.
function HT:MenuItems(e)
    local items = {}
    local names = {}
    if e.who and e.who ~= "" then names[#names + 1] = e.who end
    if e.target and e.target ~= "" and e.target ~= e.who then names[#names + 1] = e.target end
    for _, name in ipairs(names) do
        for _, item in ipairs(GT.Report.ContactItems(name, { guildId = e.g })) do items[#items + 1] = item end
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SHOW_ALL_HISTORY_OF_NAME), name),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SETS_THIS_TAB_TO_ALL_SEARCHING_FOR), name),
            fn = function() self:ShowMember(name) end }
        local hoppers = GT:GetModule("hoppers")
        if not hoppers:GetWatch(name) then
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_NAME_TO_THE_WATCHLIST), name),
                tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THEM_ON_YOUR_WATCHLIST_SHOWN),
                fn = function()
                    hoppers:AddWatch(name, e.ts and (Plain(Sentence(e)) .. " (" .. U.FormatDate(e.ts) .. ")")
                        or "")   -- summary rows have no single event to quote
                    U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ON_THE_WATCHLIST_NOW), name)
                end }
        end
    end
    if e.t == "item_out" or e.t == "item_in" or e.t == "gold_out" or e.t == "gold_in" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_OPEN_BANK_TAB),
            tip = GetString(SI_FURYSGUILDTOOLSET_SWITCHES_TO_THE_BANK_TAB),
            fn = function() GT.Report:SelectTab("bank") end }
    end
    return items
end

-- Views

local EVENT_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DATE), width = 112, sort = "date",
        tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_LOCAL_TIME_HOVER_A_ROW) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member",
        tip = GetString(SI_FURYSGUILDTOOLSET_WHO_DID_IT_THE_SELLER_FOR) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHAT), width = 150, sort = "what" },
    { title = GetString(SI_FURYSGUILDTOOLSET_DETAILS), width = 380, sort = "item",
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_ITEM_THE_GOLD_THE_MEMBER) },
    { title = GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_NOTES), width = 170,
        tip = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_WHETHER_A_WITHDRAWAL_WAS) },
}

local TAKEN_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_LIBFURY_W_ITEM), width = 290, sort = "item" },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAKEN), width = 90, sort = "taken",
        tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_WITHDRAWN_STACKS_IN_BRACKETS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), width = 90, sort = "back",
        tip = GetString(SI_FURYSGUILDTOOLSET_OF_THOSE_HOW_MANY_THE_SAME) },
    { title = GetString(SI_FURYSGUILDTOOLSET_KEPT), width = 90, sort = "kept",
        tip = GetString(SI_FURYSGUILDTOOLSET_TAKEN_MINUS_PUT_BACK_WHAT_THEY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_GAVE), width = 90, sort = "gave",
        tip = GetString(SI_FURYSGUILDTOOLSET_OTHER_DEPOSITS_OF_THIS_ITEM_BY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_LAST), width = 112, sort = "date" },
}

local MEMBER_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_STACKS_TAKEN), width = 100, sort = "stacks" },
    { title = GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_3), width = 130, sort = "back",
        tip = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_PUT_BACK_WHOLE_AND_PARTLY) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN_GIVEN), width = 150, sort = "items" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT), width = 120, sort = "goldOut" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN), width = 120, sort = "goldIn" },
    { title = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), width = 80, sort = "count",
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_THEY_DID_THAT_THE_FILTERS) },
}

local DAY_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DAY_2), width = 112, sort = "day" },
    { title = GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), width = 80, sort = "count" },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN), width = 110, sort = "itemsOut" },
    { title = GetString(SI_FURYSGUILDTOOLSET_KEPT), width = 90, sort = "kept",
        tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN_THAT_DAY_AND_NOT) },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_GIVEN), width = 110, sort = "itemsIn" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN), width = 120, sort = "goldIn" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GOLD_OUT), width = 120, sort = "goldOut" },
    { title = GetString(SI_FURYSGUILDTOOLSET_JOINED_LEFT), width = 130, sort = "joined",
        tip = GetString(SI_FURYSGUILDTOOLSET_JOINS_AND_ACCEPTED_APPLICATIONS_LEAVES_AND) },
}

-- Trader sales and the text-only categories get columns of their own, like the game shows them.
local TEXT_CATS = { milestone = true, activity = true, ava = true }

local TRADER_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DATE), width = 112, sort = "date" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_SELLER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_BUYER), width = 150, sort = "buyer" },
    { title = GetString(SI_LIBFURY_W_ITEM), width = 340, sort = "item" },
    { title = GetString(SI_FURYSGUILDTOOLSET_PRICE), width = 110, sort = "price" },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 90, sort = "tax",
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE_OF_THE) },
}

local TEXT_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_DATE), width = 112, sort = "date" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHAT_HAPPENED), width = 700, sort = "item",
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_S_OWN_WORDS_FOR) },
}

local SELLER_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_SELLER), width = 150, sort = "member" },
    { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 128, sort = "guild" },
    { title = GetString(SI_FURYSGUILDTOOLSET_SALES), width = 90, sort = "count" },
    { title = GetString(SI_FURYSGUILDTOOLSET_ITEMS_SOLD), width = 100, sort = "items" },
    { title = GetString(SI_LIBFURY_W_GOLD), width = 140, sort = "gold", tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_BUYERS_PAID_IN_TOTAL) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TAX_2), width = 110, sort = "tax", tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_SHARE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_LAST_SALE), width = 112, sort = "date" },
}

function HT:Columns()
    local view = self:View()
    if view == "sellers" then return SELLER_COLUMNS end
    if view == "events" and self.filter.cat == "trader" then return TRADER_COLUMNS end
    if view == "events" and TEXT_CATS[self.filter.cat] then return TEXT_COLUMNS end
    if view == "taken" then return TAKEN_COLUMNS end
    if view == "members" then return MEMBER_COLUMNS end
    if view == "days" then return DAY_COLUMNS end
    return EVENT_COLUMNS
end

local function Compare(a, b, desc)
    if desc then return a > b end
    return a < b
end

function HT:SortList(list, values)
    local f = self.filter
    local key = f.sortKey or DEFAULT_SORT[self:View()]
    local desc = f.sortDesc ~= false
    local get = values[key] or values[DEFAULT_SORT[self:View()]]
    -- Once per entry now; the list is dropped after.
    local keyOf = {}
    for _, entry in ipairs(list) do keyOf[entry] = get(entry) end
    table.sort(list, function(a, b)
        local va, vb = keyOf[a], keyOf[b]
        if va ~= vb then return Compare(va, vb, desc) end
        return (a.ts or a.last or a.day or 0) > (b.ts or b.last or b.day or 0)
    end)
end

-- Events view.
function HT:EventList()
    return GT.Report:Cached("log:events", function()
        local list = {}
        for i, e in ipairs(self:Filtered()) do list[i] = e end
        local f = self.filter
        if (f.sortKey or "date") ~= "date" or f.sortDesc == false then
            self:SortList(list, {
                date = function(e) return e.ts end,
                guild = function(e) return zo_strlower(U.GuildName(e.g)) end,
                member = function(e) return zo_strlower(e.who or "") end,
                what = function(e) return TypeLabel(e) end,
                item = function(e)
                    if e.t == "sale" then return zo_strlower(ItemName(e.link)) end
                    return zo_strlower(Plain(Details(e)))
                end,
                buyer = function(e) return zo_strlower(e.target or "") end,
                price = function(e) return e.amount or 0 end,
                tax = function(e) return e.tax or 0 end,
            })
        end
        return list
    end)
end

-- Taken / put back: bank items per member and item.
function HT:TakenList()
    return GT.Report:Cached("log:taken", function()
        local returns = self.log:GetReturns()
        local byKey, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            if (e.t == "item_out" or e.t == "item_in") and e.link and e.who and e.who ~= "" then
                local key = tostring(e.g) .. "\t" .. e.who .. "\t" .. U.ItemKey(e.link)
                local m = byKey[key]
                if not m then
                    m = { g = e.g, who = e.who, link = e.link, taken = 0, stacks = 0, back = 0, gave = 0, last = 0 }
                    byKey[key] = m
                    out[#out + 1] = m
                end
                local r = returns.byEntry[e]
                if e.t == "item_out" then
                    m.taken = m.taken + (e.qty or 1)
                    m.stacks = m.stacks + 1
                    m.back = m.back + (r and r.returned or 0)
                else
                    m.gave = m.gave + (e.qty or 1) - (r and r.returnQty or 0)
                end
                m.last = math.max(m.last, e.ts)
            end
        end
        for _, m in ipairs(out) do m.kept = m.taken - m.back end
        self:SortList(out, {
            member = function(m) return zo_strlower(m.who) end,
            guild = function(m) return zo_strlower(U.GuildName(m.g)) end,
            item = function(m) return zo_strlower(ItemName(m.link)) end,
            taken = function(m) return m.taken end,
            back = function(m) return m.back end,
            kept = function(m) return m.kept end,
            gave = function(m) return m.gave end,
            date = function(m) return m.last end,
        })
        return out
    end)
end

function HT:SellerList()
    return GT.Report:Cached("log:sellers", function()
        local byKey, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            if e.t == "sale" then
                local key = tostring(e.g) .. "\t" .. (e.who or "")
                local m = byKey[key]
                if not m then
                    m = { g = e.g, who = e.who or "", count = 0, items = 0, gold = 0, tax = 0, last = 0 }
                    byKey[key] = m
                    out[#out + 1] = m
                end
                m.count = m.count + 1
                m.items = m.items + (e.qty or 1)
                m.gold = m.gold + (e.amount or 0)
                m.tax = m.tax + (e.tax or 0)
                m.last = math.max(m.last, e.ts)
            end
        end
        self:SortList(out, {
            member = function(m) return zo_strlower(m.who) end,
            guild = function(m) return zo_strlower(U.GuildName(m.g)) end,
            count = function(m) return m.count end,
            items = function(m) return m.items end,
            gold = function(m) return m.gold end,
            tax = function(m) return m.tax end,
            date = function(m) return m.last end,
        })
        return out
    end)
end

function HT:MemberList()
    return GT.Report:Cached("log:members", function()
        local returns = self.log:GetReturns()
        local byKey, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            if e.who and e.who ~= "" then
                local key = tostring(e.g) .. "\t" .. e.who
                local m = byKey[key]
                if not m then
                    m = { g = e.g, who = e.who, stacks = 0, itemsOut = 0, itemsIn = 0, goldOut = 0, goldIn = 0, whole = 0, part = 0,
                        count = 0, last = 0 }
                    byKey[key] = m
                    out[#out + 1] = m
                end
                local state = e.t == "item_out" and I.EventLog.ReturnState(returns.byEntry[e])
                if e.t == "item_out" then
                    m.stacks = m.stacks + 1
                    m.itemsOut = m.itemsOut + (e.qty or 1)
                elseif e.t == "item_in" then m.itemsIn = m.itemsIn + (e.qty or 1)
                elseif e.t == "gold_out" then m.goldOut = m.goldOut + (e.amount or 0)
                elseif e.t == "gold_in" then m.goldIn = m.goldIn + (e.amount or 0)
                end
                if state == "whole" then
                    m.whole = m.whole + 1
                elseif state == "partial" then
                    m.part = m.part + 1
                end
                m.count = m.count + 1
                m.last = math.max(m.last, e.ts)
            end
        end
        self:SortList(out, {
            member = function(m) return zo_strlower(m.who) end,
            guild = function(m) return zo_strlower(U.GuildName(m.g)) end,
            stacks = function(m) return m.stacks end,
            back = function(m) return m.whole + m.part end,
            items = function(m) return m.itemsOut end,
            goldOut = function(m) return m.goldOut end,
            goldIn = function(m) return m.goldIn end,
            count = function(m) return m.count end,
        })
        return out
    end)
end

function HT:DayList()
    return GT.Report:Cached("log:days", function()
        local returns = self.log:GetReturns()
        local byDay, out = {}, {}
        for _, e in ipairs(self:Filtered()) do
            local day = DayStart(e.ts)
            local d = byDay[day]
            if not d then
                d = { day = day, count = 0, itemsOut = 0, kept = 0, itemsIn = 0, goldIn = 0, goldOut = 0, joined = 0, left = 0 }
                byDay[day] = d
                out[#out + 1] = d
            end
            d.count = d.count + 1
            if e.t == "item_out" then
                local r = returns.byEntry[e]
                d.itemsOut = d.itemsOut + (e.qty or 1)
                d.kept = d.kept + (e.qty or 1) - (r and r.returned or 0)
            elseif e.t == "item_in" then d.itemsIn = d.itemsIn + (e.qty or 1)
            elseif e.t == "gold_in" then d.goldIn = d.goldIn + (e.amount or 0)
            elseif e.t == "gold_out" then d.goldOut = d.goldOut + (e.amount or 0)
            elseif e.t == "join" or e.t == "app_ok" then d.joined = d.joined + 1
            elseif e.t == "leave" or e.t == "kick" then d.left = d.left + 1
            end
        end
        self:SortList(out, {
            day = function(d) return d.day end,
            count = function(d) return d.count end,
            itemsOut = function(d) return d.itemsOut end,
            kept = function(d) return d.kept end,
            itemsIn = function(d) return d.itemsIn end,
            goldIn = function(d) return d.goldIn end,
            goldOut = function(d) return d.goldOut end,
            joined = function(d) return d.joined end,
        })
        return out
    end)
end

local function Number(n)
    return LibFury.Num(n or 0)
end

-- Whether MenuItems(e) has anything, without building it. The menus (and the events' tooltips) are
-- worked out when you right-click or hover a row, not for all 2,000 rows on every redraw.
local function HasMenu(e)
    return (e.who and e.who ~= "") or (e.target and e.target ~= "")
        or e.t == "item_out" or e.t == "item_in" or e.t == "gold_out" or e.t == "gold_in"
end

function HT:Rows()
    local view = self:View()
    local cat = self.filter.cat
    local rows = {}
    if view == "taken" then
        for _, m in ipairs(self:TakenList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            local keptColor = m.kept > 0 and COLOR_OUT or COLOR_IN
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", ColoredItem(m.link),
                    string.format("%s (%d)", Number(m.taken), m.stacks), Number(m.back), keptColor .. Number(m.kept) .. "|r",
                    Number(m.gave), COLOR_SUB .. ShortDate(m.last) .. "|r" },
                tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_TOOK_IN_STACKS_PUT_BACK_KEPT),
                    m.who, U.GuildName(m.g), ItemName(m.link), Number(m.taken),
                        string.format(GetString(m.stacks == 1 and SI_FURYSGUILDTOOLSET_N_STACK_ONE or SI_FURYSGUILDTOOLSET_N_STACKS_MANY),
                            m.stacks),
                    Number(m.back), Number(m.kept), Number(m.gave), U.ShownDate(m.last), GT:GuildSettings(self.log, m.g).returnHours),
            }, function() return self:MenuItems({ who = m.who, g = m.g, t = "item_out" }) end, HasMenu({ who = m.who, t = "item_out" }))
        end
    elseif view == "members" then
        for _, m in ipairs(self:MemberList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", Number(m.stacks),
                    (m.whole + m.part > 0) and string.format(GetString(SI_FURYSGUILDTOOLSET_WHOLE_PARTLY_2), COLOR_IN, m.whole, m.part)
                        or "",
                    string.format("%s / %s", Number(m.itemsOut), Number(m.itemsIn)),
                    U.FormatGold(m.goldOut), U.FormatGold(m.goldIn), Number(m.count) },
                tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_STACKS_PUT_BACK_WHOLE_STACKS_PUT),
                    m.who, U.GuildName(m.g), m.whole, m.part, U.ShownDate(m.last)),
            }, function() return self:MenuItems({ who = m.who, g = m.g, t = "member" }) end, HasMenu({ who = m.who, t = "member" }))
        end
    elseif view == "days" then
        for _, d in ipairs(self:DayList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = {
                cells = { GT.Theme.OsDate("%Y-%m-%d %a", d.day), Number(d.count), Number(d.itemsOut),
                    (d.kept > 0 and COLOR_OUT or "") .. Number(d.kept) .. (d.kept > 0 and "|r" or ""),
                    Number(d.itemsIn), U.FormatGold(d.goldIn), U.FormatGold(d.goldOut),
                    string.format("%d / %d", d.joined, d.left) },
                tooltip = GT.Theme.OsDate("%A %Y-%m-%d", d.day),
            }
        end
    elseif view == "sellers" then
        for _, m in ipairs(self:SellerList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = { m.who, COLOR_SUB .. U.GuildName(m.g) .. "|r", Number(m.count), Number(m.items),
                    U.FormatGold(m.gold), U.FormatGold(m.tax), COLOR_SUB .. ShortDate(m.last) .. "|r" },
                tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_ITEMS_PAID_TAX_LAST_SALE), m.who, U.GuildName(m.g),
                    m.count, Number(m.items), U.FormatGold(m.gold), U.FormatGold(m.tax), U.ShownDate(m.last)),
            }, function() return self:MenuItems({ who = m.who, g = m.g, t = "sale" }) end, HasMenu({ who = m.who, t = "sale" }))
        end
    else
        local returns = self.log:GetReturns()
        for _, e in ipairs(self:EventList()) do
            if #rows >= MAX_ROWS_SHOWN then break end
            local date, guild = COLOR_SUB .. ShortDate(e.ts) .. "|r", COLOR_SUB .. U.GuildName(e.g) .. "|r"
            local who = (e.who and e.who ~= "") and e.who or (COLOR_DIM .. GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_2))
            local cells
            if cat == "trader" then
                cells = { date, guild, who, e.target or "", string.format("%dx %s", e.qty or 1, ColoredItem(e.link)),
                    U.FormatGold(e.amount), COLOR_SUB .. U.FormatGold(e.tax) .. "|r" }
            elseif TEXT_CATS[cat] then
                cells = { date, guild, who, e.text or Details(e) }
            else
                cells = { date, guild, who, ColoredWhat(e), Details(e), self:Notes(e, returns) }
            end
            rows[#rows + 1] = GT.Report.AddLazyMenu({
                cells = cells,
                tooltip = function() return self:Tooltip(e, returns) end,
            }, function() return self:MenuItems(e) end, HasMenu(e))
        end
    end
    return rows
end

I.TypeLabel, I.Details, I.TEXT_CATS, I.Number = TypeLabel, Details, TEXT_CATS, Number
