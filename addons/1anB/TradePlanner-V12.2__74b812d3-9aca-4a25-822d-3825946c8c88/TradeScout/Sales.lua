-- Real sales from the player's own guilds.
-- The game answers an add-on's request for guild history about once in four minutes. This asks once a minute at
-- most, never leaves a request in the game's queue (that would hold up the player's own history screen), and
-- takes what comes. It fills in while the game is played.
TradeScout = TradeScout or {}
local TS = TradeScout
local Sales = {}
TS.Sales = Sales

local ASK_EVERY, REST, DAY = 60000, 1800, 86400
local FIRST_DAYS, KEEP_DAYS = 14, 30
local MAX_SALES, MAX_OWN, TOP = 250, 120, 25
local STEP = 400 -- sales read in one go while gathering
local asks = {}  -- guild id -> { id = request, newest = time }
local rest = {}  -- guild id -> time before which it is left alone
local turn = 0

Sales.asked = 0

local function Done(guildId, ask, now)
    TS.sv.salesSince[TS.Clean(GetGuildName(guildId))] = ask.newest
    DestroyGuildHistoryRequest(ask.id)
    asks[guildId] = nil
    rest[guildId] = now + REST
end

---Ask for a little more history of one guild.
function Sales.Ask()
    if not TS.sv.askSales or not TS.MayAsk() or TS.Scan.Running() then return end
    local count, now = GetNumGuilds(), GetTimeStamp()
    for _ = 1, count do
        turn = turn % count + 1
        local guildId = GetGuildId(turn)
        if now >= (rest[guildId] or 0) then
            local ask = asks[guildId]
            if not ask then
                -- an hour of overlap with the last full answer; the first time, two weeks
                local since = TS.sv.salesSince[TS.Clean(GetGuildName(guildId))] or 0
                local id = CreateGuildHistoryRequest(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, now, math.max(now - FIRST_DAYS * DAY, since - 3600))
                if id and id ~= 0 then
                    ask = { id = id, newest = now }
                    asks[guildId] = ask
                else
                    rest[guildId] = now + REST
                end
            end
            if ask then
                if IsGuildHistoryRequestComplete(ask.id) then
                    Done(guildId, ask, now)
                else
                    local DONT_QUEUE = false
                    local state = RequestMoreGuildHistoryEvents(ask.id, DONT_QUEUE)
                    TS.Asked("guild sales")
                    if state == GUILD_HISTORY_DATA_READY_STATE_INVALID_REQUEST then
                        DestroyGuildHistoryRequest(ask.id)
                        asks[guildId], rest[guildId] = nil, now + REST
                    elseif state == GUILD_HISTORY_DATA_READY_STATE_ON_COOLDOWN then
                        turn = turn - 1 -- the same guild again next time
                        return
                    else
                        Sales.asked = Sales.asked + 1
                        return
                    end
                end
            end
        end
    end
end

-- the game writes names with and without the @
local function Bare(name) return TS.Lower((string.gsub(tostring(name or ""), "^@", ""))) end

function Sales.Start()
    EVENT_MANAGER:RegisterForUpdate("TradeScoutSales", ASK_EVERY, TS.Guard(Sales.Ask))
end

function Sales.Held()
    local n = 0
    for g = 1, GetNumGuilds() do n = n + GetNumGuildHistoryEvents(GetGuildId(g), GUILD_HISTORY_EVENT_CATEGORY_TRADER) end
    return n
end

function Sales.MarkSent(list)
    for _, s in ipairs(list) do
        local held = TS.sv.soldSent[s.guild] or {}
        TS.sv.soldSent[s.guild] = held
        held[s.key] = s.stamp
    end
end

---Queue watched sales not sent before, newest first, and each guild's best sellers of the last week.
---Works through the history in steps so the game never stutters, then calls whenDone with what was queued.
function Sales.Collect(whenDone)
    local now, watched, kept = GetTimeStamp(), {}, {}
    for _, name in ipairs(TS.sv.items) do watched[TS.Lower(name)] = name end
    -- sales lines still queued from a send that failed are made again below
    for _, line in ipairs(TS.sv.outbox) do
        local kind = string.sub(line, 1, 2)
        if kind ~= "E|" and kind ~= "T|" and kind ~= "D|" then kept[#kept + 1] = line end
    end
    TS.sv.outbox = kept
    local names, rows, own, me = {}, {}, {}, Bare(GetDisplayName())
    local gold, wanted, sold = {}, TS.Stats.Wanted(), {}
    local g, i, totals, guildId, guild, sent = 0, 0, {}, nil, nil, {}

    local function CloseGuild()
        local list = {}
        for name, t in pairs(totals) do
            list[#list + 1] = { name = name, t = t }
            gold[name] = (gold[name] or 0) + t.gold
        end
        table.sort(list, function(a, b) return a.t.gold > b.t.gold or (a.t.gold == b.t.gold and a.name < b.name) end)
        for k = 1, math.min(TOP, #list) do
            local t = list[k].t
            TS.Queue(string.format("T|%s|%d|%s|%d|%d|%.0f", guild, now, list[k].name, t.n, t.q, t.gold))
        end
    end

    local function ReadOne()
        local id, stamp, hidden, kind, seller, _, link, quantity, price = GetGuildHistoryTraderEventInfo(guildId, i)
        if hidden or kind ~= GUILD_HISTORY_TRADER_EVENT_ITEM_SOLD or not price or not quantity or quantity < 1 or link == "" or now - stamp >= KEEP_DAYS * DAY then return end
        local itemId = GetItemLinkItemId(link)
        local name = names[itemId]
        if not name then
            name = TS.ItemName(link)
            names[itemId] = name
        end
        if now - stamp < 7 * DAY then
            local t = totals[name] or { n = 0, q = 0, gold = 0 }
            totals[name] = t
            t.n, t.q, t.gold = t.n + 1, t.q + quantity, t.gold + price
        end
        local low = TS.Lower(name)
        if wanted[low] then
            sold[low] = sold[low] or {}
            table.insert(sold[low], price / quantity)
        end
        -- the player's own sales go along for every item, so a flip can be closed; nobody's name is ever sent
        if me ~= "" and Bare(seller) == me then
            local key = string.format("own%.0f", id)
            if not sent[key] then own[#own + 1] = { guild = guild, key = key, id = string.format("%.0f", id), stamp = stamp, name = name, q = quantity, price = price } end
        end
        local mine = watched[low]
        if mine then
            local key = string.format("%.0f", id)
            if not sent[key] then rows[#rows + 1] = { guild = guild, key = key, stamp = stamp, name = mine, q = quantity, price = price } end
        end
    end

    local function Step()
        for _ = 1, STEP do
            if not guildId or i >= GetNumGuildHistoryEvents(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) then
                if guildId then CloseGuild() end
                g, i, totals = g + 1, 0, {}
                if g > GetNumGuilds() then
                    EVENT_MANAGER:UnregisterForUpdate("TradeScoutCollect")
                    table.sort(rows, function(a, b) return a.stamp > b.stamp or (a.stamp == b.stamp and a.key > b.key) end)
                    -- the best sellers across all guilds, for the item screen
                    local best = {}
                    for name in pairs(gold) do best[#best + 1] = name end
                    table.sort(best, function(a, b) return gold[a] > gold[b] or (gold[a] == gold[b] and a < b) end)
                    for k = #best, TOP + 1, -1 do best[k] = nil end
                    TS.sv.best = best
                    TS.Stats.Sold(sold)
                    table.sort(own, function(a, b) return a.stamp > b.stamp or (a.stamp == b.stamp and a.key > b.key) end)
                    local queued = {}
                    for k = 1, math.min(MAX_SALES, #rows) do
                        local r = rows[k]
                        queued[#queued + 1] = r
                        TS.Queue(string.format("E|%s|%s|%d|%s|%d|%d", r.guild, r.key, r.stamp, r.name, r.q, r.price))
                    end
                    -- the player's own last, as the oldest lines leave the store for /scout resend first
                    for k = 1, math.min(MAX_OWN, #own) do
                        local r = own[k]
                        queued[#queued + 1] = r
                        TS.Queue(string.format("D|%s|%s|%d|%s|%d|%d", r.guild, r.id, r.stamp, r.name, r.q, r.price))
                    end
                    return whenDone(queued)
                end
                guildId = GetGuildId(g)
                guild = TS.Clean(GetGuildName(guildId))
                sent = TS.sv.soldSent[guild] or {}
                for key, stamp in pairs(sent) do
                    if now - stamp > (KEEP_DAYS + 1) * DAY then sent[key] = nil end
                end
            else
                i = i + 1
                ReadOne()
            end
        end
    end
    EVENT_MANAGER:RegisterForUpdate("TradeScoutCollect", 20, function()
        local ok, err = pcall(Step)
        if not ok then
            EVENT_MANAGER:UnregisterForUpdate("TradeScoutCollect")
            TS.lastError = tostring(err)
            whenDone({}) -- prices still go out
        end
    end)
end
