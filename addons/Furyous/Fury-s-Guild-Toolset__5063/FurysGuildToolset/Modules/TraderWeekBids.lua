-- Trader week, trader bidding. Bids: your list (Modules/TraderBids.lua) next to the game's weekly bids. Bid
-- history: what your guild's own bids did, from the bids and refunds the Weeks view already reads. Plain
-- facts only.

local GT = FurysGuildToolset
local U = GT.Util
local TraderWeek = GT:GetModule("trader")
local V = TraderWeek.views
local ShortDate, GoldCell, WithGuild = TraderWeek.ShortDate, TraderWeek.GoldCell, TraderWeek.WithGuild

local NOTE_COLOR = { ok = "|c" .. GT.Theme.HEX.GOOD, warn = "|c" .. GT.Theme.HEX.WARN, wait = "|c" .. GT.Theme.HEX.SUB }

-- The one guild the Bids buttons act on: the one picked, else the only guild shown where you may bid.
function TraderWeek:BidGuild()
    local picked = self:GetGuildFilter()
    if picked then return picked end
    local found
    for _, guildId in ipairs(self:GetGuildsShown()) do
        if GT.TraderBids.CanBid(guildId) then
            if found then return nil end
            found = guildId
        end
    end
    return found
end

local function BidMenu(self, control, e)
    local TB = GT.TraderBids
    ClearMenu()
    local items = {}
    if e.rank then
        items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_EDIT_PLANNED_AMOUNT), function() TB:AskAmount(e.g, e.name) end }
        if e.rank < #TB:Plan(e.g) then items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_MOVE_DOWN),
                function() TB:MovePlan(e.g, e.name, 1) end } end
        if e.rank > 1 then items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_MOVE_UP), function() TB:MovePlan(e.g, e.name, -1) end } end
    else
        items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_ADD_TO_MY_LIST), function() TB:AddToPlan(e.g, e.name, e.placed) end }
    end
    items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_PORT_TO_TRADER), function() TB:Port(e.name) end }
    if e.rank then items[#items + 1] = { GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_MY_LIST),
            function() TB:RemoveFromPlan(e.g, e.name) end } end
    for _, item in ipairs(items) do AddCustomMenuItem(item[1], item[2]) end
    ShowMenu(control)
end

local function TraderTip(name, lines)
    local TB = GT.TraderBids
    local info = TB:Info(name)
    local head
    if info then
        head = string.format("%s: %s, %s.", name, info.spot, info.zone)
        if info.meters then
            head = head .. string.format(GetString(SI_FURYSGUILDTOOLSET_ABOUT_M_FROM_THE_WAYSHRINE_YOU), info.meters)
        end
    else
        head = string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_WHERE_IT_STANDS_ISN_T_KNOWN), name)
    end
    table.insert(lines, 1, head)
    return table.concat(lines, "\n")
end

V.bids = {
    sort = "rank",
    columns = {
        { title = "#", width = 40, sort = "rank", tip = GetString(SI_FURYSGUILDTOOLSET_ITS_PLACE_ON_YOUR_LIST_YOUR) },
        { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 210, sort = "label" },
        { title = GetString(SI_LIBFURY_W_ZONE), width = 150, sort = "zone" },
        { title = GetString(SI_FURYSGUILDTOOLSET_PLANNED), width = 120, sort = "planned",
            tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_OWN_AMOUNT_RIGHT_CLICK_A) },
        { title = GetString(SI_FURYSGUILDTOOLSET_PLACED), width = 120, sort = "placed",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_BID_THAT_IS_IN_FROM) },
        { title = GetString(SI_FURYSGUILDTOOLSET_PLACED_BY), width = 150, sort = "who" },
        { title = GetString(SI_FURYSGUILDTOOLSET_WHEN), width = 110, sort = "at" },
        { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 220, sort = "state",
            tip = GetString(SI_FURYSGUILDTOOLSET_CHECKS_ONLY_THAT_THE_BIDS_WENT) },
    },
    values = {
        rank = function(e) return -(e.rank or 999) end,
        zone = function(e) return zo_strlower(e.key) end,
        planned = function(e) return e.planned end,
        placed = function(e) return e.placed or 0 end,
        who = function(e) return zo_strlower(e.who or "") end,
        at = function(e) return e.at or 0 end,
        state = function(e) return e.state end,
    },
    build = function(self)
        local TB = GT.TraderBids
        local list = {}
        local guilds = self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            if TB.CanBid(guildId) then
                TB:AskBids(guildId)
                for _, row in ipairs(not TB:IsAsking(guildId) and (TB:Compare(guildId)) or {}) do
                    row.g = guildId
                    row.label = WithGuild(row.name, row, showGuild)
                    row.key = TB:Place(row.name)
                    list[#list + 1] = row
                end
            elseif #TB:Plan(guildId) > 0 then
                for i, p in ipairs(TB:Plan(guildId)) do
                    list[#list + 1] = { g = guildId, rank = i, name = p.n, label = WithGuild(p.n, { g = guildId }, showGuild),
                        key = TB:Place(p.n), planned = p.a, note = GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEE_BIDS),
                            state = "wait" }
                end
            end
        end
        return list
    end,
    cells = function(e)
        return { e.rank and tostring(e.rank) or "", e.label, e.key ~= "" and e.key or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_2),
            e.planned > 0 and GoldCell(e.planned) or "|c" .. GT.Theme.HEX.MUTED .. "-|r", e.placed and GoldCell(e.placed) or "|c"
                .. GT.Theme.HEX.MUTED .. "-|r",
            e.who or "", e.at and GT.Theme.OsDate("%a ", e.at) .. GT.Theme.Time(e.at) or "", (NOTE_COLOR[e.state] or "") .. e.note .. "|r" }
    end,
    tip = function(e)
        local lines = {}
        if e.rank then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ON_YOUR_LIST), e.rank, U.GuildName(e.g))
        end
        if e.placed then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BID_IN_BY), U.FormatGold(e.placed), e.who or "?",
                U.ShownDate(e.at))
        end
        local h = TraderWeek:TraderHistory(e.g, e.name)
        if h then lines[#lines + 1] = h.summary end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_FOR_OPTIONS)
        return TraderTip(e.name, lines)
    end,
    menu = BidMenu,
    note = function(self)
        local TB = GT.TraderBids
        local parts = {}
        for _, guildId in ipairs(self:GetGuildsShown()) do
            if TB.CanBid(guildId) or #TB:Plan(guildId) > 0 then parts[#parts + 1] = TB:StatusText(guildId) end
        end
        if #parts == 0 then return GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEE_TRADER) end
        return table.concat(parts, " ")
    end,
}

-- Bid history
-- Per trader week, a refunded bid either lost (it went for more) or was never opened: the game
-- opens the highest bid first, so every refunded bid under the one that won was never in play.

local HISTORY_SHOW = {
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL) },
    { id = "lost", label = GetString(SI_FURYSGUILDTOOLSET_LOST) },
    { id = "notopened", label = GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED) },
    { id = "won", label = GetString(SI_FURYSGUILDTOOLSET_WON_3) },
}
local RESULT_WORD_SHORT = { unknown = GetString(SI_FURYSGUILDTOOLSET_UNKNOWN) }
local RESULT_WORD = { won = GetString(SI_FURYSGUILDTOOLSET_WON_2), lost = GetString(SI_FURYSGUILDTOOLSET_LOST_IT_WENT_FOR_MORE),
    notopened = GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED_A_HIGHER_BID_OF), pending = GetString(SI_FURYSGUILDTOOLSET_BIDDING_OPEN),
    unknown = GetString(SI_FURYSGUILDTOOLSET_UNKNOWN) }

-- One week's bids added to each trader's history in a guild.
local function AddWeekBids(self, out, guildId, start, w)
    local o = self:GetTraderOutcome(start, w)
    local top = 0
    for _, b in ipairs(o.bids) do
        if b.result == "won" and b.a > top then top = b.a end
    end
    for _, b in ipairs(o.bids) do
        local result = b.result
        if result == "lost" and top > 0 and b.a < top then result = "notopened" end
        local name = GT.TraderBids.Name(b.k) or "?"
        local key = zo_strlower(name)
        local h = out[key]
        if not h then
            h = { name = name, g = guildId, bids = 0, won = 0, lost = 0, notopened = 0, pending = 0, unknown = 0, weeks = {} }
            out[key] = h
        end
        h.bids = h.bids + 1
        h[result] = h[result] + 1
        if result == "won" and not h.wonAt then h.wonAt, h.wonWhen = b.a, start end
        if result == "lost" and (not h.lostAt or b.a > h.lostAt) then h.lostAt, h.lostWhen = b.a, start end
        h.last = h.last or { start = start, result = result }
        h.weeks[#h.weeks + 1] = string.format("%s: %s, %s.", ShortDate(start), U.FormatGold(b.a), RESULT_WORD[result])
    end
end

-- { [trader key] = { name, g, bids, won, lost, notopened, wonAt, wonWhen, lostAt, last = { start, result }, weeks = { lines } } }
function TraderWeek:BidHistory(guildId)
    local out = {}
    local starts = {}
    for start in pairs(self.data.weeks[guildId] or {}) do starts[#starts + 1] = start end
    table.sort(starts, function(a, b) return a > b end)
    for _, start in ipairs(starts) do
        local w = self.data.weeks[guildId][start]
        if w.bidList and #w.bidList > 0 then AddWeekBids(self, out, guildId, start, w) end
    end
    return out
end

-- A trader's history in one guild, with a one-line summary, or nil when the guild never bid there.
function TraderWeek:TraderHistory(guildId, name)
    if not guildId then return nil end
    local h = self:BidHistory(guildId)[zo_strlower(name or "")]
    if not h then return nil end
    local parts = {}
    if h.wonAt then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_WON_HERE_AT), U.FormatGold(h.wonAt), ShortDate(h.wonWhen))
    end
    if h.lostAt then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_LOST_HERE_AT), U.FormatGold(h.lostAt), ShortDate(h.lostWhen))
    end
    h.summary = #parts > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD_S_BIDS_LIST), table.concat(parts, ", "))
        or GetString(SI_FURYSGUILDTOOLSET_YOUR_GUILD_S_BIDS_HERE_WERE)
    return h
end

V.history = {
    sort = "label",
    columns = {
        { title = GetString(SI_GUILDHISTORYEVENTCATEGORY3), width = 210, sort = "label" },
        { title = GetString(SI_LIBFURY_W_ZONE), width = 150, sort = "zone" },
        { title = GetString(SI_FURYSGUILDTOOLSET_BIDS_2), width = 60, sort = "bids",
            tip = GetString(SI_FURYSGUILDTOOLSET_BIDS_YOUR_GUILD_PLACED_THERE_IN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_WON_3), width = 60, sort = "won" },
        { title = GetString(SI_FURYSGUILDTOOLSET_LOST), width = 60, sort = "lost",
            tip = GetString(SI_FURYSGUILDTOOLSET_OPENED_AND_LOST_THAT_TRADER_WENT) },
        { title = GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED), width = 100, sort = "notopened",
            tip = GetString(SI_FURYSGUILDTOOLSET_REFUNDED_WITHOUT_BEING_OPENED_A_HIGHER) },
        { title = GetString(SI_FURYSGUILDTOOLSET_WON_HERE_AT_2), width = 130, sort = "wonAt",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_LATEST_AMOUNT_THAT_WON_THERE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LOST_HERE_AT_2), width = 130, sort = "lostAt",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_HIGHEST_AMOUNT_THAT_LOST_THERE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_BID), width = 200, sort = "lastAt" },
    },
    values = {
        zone = function(e) return zo_strlower(e.key) end,
        wonAt = function(e) return e.wonAt or 0 end,
        lostAt = function(e) return e.lostAt or 0 end,
        lastAt = function(e) return e.last and e.last.start or 0 end,
    },
    build = function(self)
        local TB = GT.TraderBids
        local show = self.sv.filter.historyShow or "all"
        local list = {}
        local guilds = self:GetGuildsShown()
        local showGuild = #guilds > 1
        for _, guildId in ipairs(guilds) do
            for _, h in pairs(self:BidHistory(guildId)) do
                if show == "all" or h[show] > 0 then
                    h.label = WithGuild(h.name, h, showGuild)
                    h.key = TB:Place(h.name)
                    list[#list + 1] = h
                end
            end
        end
        return list
    end,
    cells = function(e)
        local function Dim(n) return n > 0 and tostring(n) or "|c" .. GT.Theme.HEX.MUTED .. "0|r" end
        return { e.label, e.key ~= "" and e.key or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_2), tostring(e.bids), Dim(e.won), Dim(e.lost),
            Dim(e.notopened),
            e.wonAt and GoldCell(e.wonAt) or GetString(SI_FURYSGUILDTOOLSET_NEVER_2), e.lostAt and GoldCell(e.lostAt) or "|c"
                .. GT.Theme.HEX.MUTED .. "-|r",
            e.last
                and string.format("%s, %s", ShortDate(e.last.start), e.last.result == "notopened"
                    and (GetString(SI_FURYSGUILDTOOLSET_NOT_OPENED_2)) or RESULT_WORD_SHORT[e.last.result] or e.last.result)
                or "" }
    end,
    tip = function(e)
        local lines = {}
        for i = 1, math.min(#e.weeks, 12) do lines[#lines + 1] = e.weeks[i] end
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_FOR_OPTIONS)
        return TraderTip(e.name, lines)
    end,
    menu = function(self, control, e)
        local TB = GT.TraderBids
        ClearMenu()
        if not TB:PlanIndex(e.g, e.name) then AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_MY_LIST),
                function() TB:AddToPlan(e.g, e.name) end) end
        AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_PORT_TO_TRADER), function() TB:Port(e.name) end)
        ShowMenu(control)
    end,
}

-- Add trader: every trader the addon knows, in a menu per zone.
function TraderWeek:AddTraderMenu(button)
    local TB = GT.TraderBids
    local guildId = self:BidGuild()
    if not guildId then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_GUILD))
        return
    end
    local zones, names = TB:ByZone()
    ClearMenu()
    for _, zone in ipairs(names) do
        local entries = {}
        for _, info in ipairs(zones[zone]) do
            local name = info.name
            local onList = TB:PlanIndex(guildId, name) ~= nil
            local text = string.format("%s, %s%s", name, info.spot, info.meters
                and string.format(GetString(SI_FURYSGUILDTOOLSET_M), info.meters) or "")
            entries[#entries + 1] = { label = onList and string.format(GetString(SI_FURYSGUILDTOOLSET_TRADER_ON_YOUR_LIST), text) or text,
                disabled = onList,
                callback = function() TB:AddToPlan(guildId, name) end }
        end
        AddCustomSubMenuItem(zone, entries)
    end
    ShowMenu(button)
end

-- For the other trader week files.
TraderWeek.HISTORY_SHOW = HISTORY_SHOW
