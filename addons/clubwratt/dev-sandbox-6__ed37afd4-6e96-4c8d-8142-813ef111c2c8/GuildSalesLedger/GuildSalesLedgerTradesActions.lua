-- GuildSalesLedgerTradesActions.lua: the journal of the player's own purchases and own sales (gsl-trades, card 1).
--
-- The owner, 2026-12-07: "it would be really nice to see my own past purchases and my own sales (so that I could
-- browse and see, overall, ... profit made)"; "It would just be good to start tracking our data and to have a trade
-- screen so we can see the stuff that we've sold in the past." One journal a megaserver, shared by every character
-- (`worlds[<megaserver>].trades`; TradesUtils says its form). Written at two places:
--   a purchase   at Scan.Bought, beside Gone.Bought and under its conditions (no guild-specific item): the game has
--                no purchase history, so the moment of the purchase is the one chance to keep it;
--   an own sale  where the history capture finds the seller is the player (CaptureActions), with the history's
--                event id: read again (the ledger drops and reads its sales again when its key form changes), it is
--                taken once; two sales alike in every figure within one minute are two, for their ids differ.
-- At the first load with no journal, what the ledger still holds of both is salvaged: the gone store's purchases
-- (kind 1) and the single sales flagged 1 (synchronously, before anything folds them: a fold drops the flag).
-- Kept 180 days and 12,000 records a kind; the daily pass drops the rest, oldest first (Trades.Prune).
-- An item's key is Item.KeyOfLink's for both kinds (a set piece's piece key whatever its trait), so a purchase and a
-- sale of one thing match. Its name and quality are read from the link once, when it first enters the journal; a
-- reading asks the game nothing (a first lookup of an item id costs pool memory the game never gives back).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local TradesUtils = GSL.TradesUtils
local Item = GSL.Item
local Store = GSL.Store

local Trades = {}

local SIZE = TradesUtils.SIZE

---@type table|nil the journal (Store.Trades), once Initialize has run
local store = nil
local stamp = 0         -- changes whenever a record is added or dropped (Trades.Stamp)
local state = "not set up yet"

-- No lookup table is held: an item's place is found by a walk of the journal's own list, its texts compared from their
-- first byte with the key and its ";" (a few thousand short texts at his scale, a write at a time; the review measured
-- a key index at 213 KB for 3,000 items, held all session). A guild's likewise, by "<id>;".

---@param list string[]
---@param head string what a text of the one looked for begins with
---@return integer|nil place the first that begins so
---@return integer|nil free the first free place ("")
local function Find(list, head)
    local free = nil
    for place = 1, #list do
        local text = list[place]
        if text == "" then
            free = free or place
        elseif string.find(text, head, 1, true) == 1 then
            return place, free
        end
    end
    return nil, free
end

---@param key string
---@return integer|nil place the item's first place in the journal's list
local function ItemFind(key)
    return (Find(store.items, key .. ";"))
end

---The item's place, given one where it is new: its name and quality read from `link` then, unless handed in.
---@param key string Item.KeyOfLink's
---@param link string|nil
---@param quality integer|nil
---@param name string|nil
---@return integer place
local function ItemPlace(key, link, quality, name)
    local place, free = Find(store.items, key .. ";")
    if place then
        return place
    end
    if name == nil then
        name = link and Item.NameOfLink(link) or key
        quality = link and GetItemLinkDisplayQuality(link) or 0
    end
    place = free or #store.items + 1
    store.items[place] = StoreUtils.ItemText(key, quality or 0, name)
    return place
end

---@param guildId integer
---@return string its name as the ledger or the game knows it
local function GuildName(guildId)
    local record = Store.Record(guildId)
    if record and record.name and record.name ~= "" then
        return record.name
    end
    local getName = rawget(_G, "GetGuildName")
    local name = type(getName) == "function" and getName(guildId) or nil
    return type(name) == "string" and name or ""
end

---@param guildId integer
---@return integer|nil place
local function GuildFind(guildId)
    return (Find(store.guilds, string.format("%d", guildId) .. ";"))
end

---@param guildId integer
---@param name string|nil
---@return integer place
local function GuildPlace(guildId, name)
    local place, free = Find(store.guilds, string.format("%d", guildId) .. ";")
    if place then
        -- (A guild first kept with no name takes the one given later.)
        if name and name ~= "" and select(2, TradesUtils.ReadGuild(store.guilds[place])) == "" then
            store.guilds[place] = TradesUtils.GuildText(guildId, name)
        end
        return place
    end
    if not name or name == "" then
        name = GuildName(guildId)
    end
    place = free or #store.guilds + 1
    store.guilds[place] = TradesUtils.GuildText(guildId, name)
    return place
end

local function Changed()
    stamp = stamp + 1
end

---A purchase into the journal: the general writer (Scan.Bought's, the salvage's).
---@param guildId integer the trader's guild
---@param guildName string|nil
---@param key string Item.KeyOfLink's
---@param quality integer|nil with `name`: the item's, where it is new (nil: read from `link`)
---@param name string|nil
---@param units integer
---@param price integer gold paid for the stack
---@param time integer seconds since 1970
---@param link string|nil the item's link, for its name where it is new to the journal
---@param fair number|nil the Fair Price for one when it was bought; nil: none in hand
---@return boolean written
function Trades.WriteBought(guildId, guildName, key, quality, name, units, price, time, link, fair)
    if not store or not key then
        return false
    end
    local record, said = TradesUtils.Encode("bought", ItemPlace(key, link, quality, name), GuildPlace(guildId, guildName), units, price, time, 0, fair)
    if said then
        GSL.Log("trades: a purchase of %s: its %s is past what a record holds: %s", key, said, record and "kept at the limit" or "refused")
    end
    if not record then
        return false
    end
    TradesUtils.Insert(store.bought, SIZE.bought, record, TradesUtils.Minute(time))
    Changed()
    return true
end

---An own sale into the journal, taken once: one the journal holds with this event id in this guild is not written
---again; one it holds with no id (salvaged) and the same item, units, price and minute is that sale, and takes its
---id (one held record to one event). With no id (the salvage) it is written. The Fair Price its listing was posted with
---and when that listing was put up (Listed.OnOwnSale's, where the sale was matched to a listing kept) go with it, and to
---a record held that has none (a sale the backfill took before the capture matched its listing).
---@param guildId integer
---@param guildName string|nil
---@param eventId number the history's event id; 0: none known
---@param key string Item.KeyOfLink's
---@param quality integer|nil with `name`: the item's, where it is new (nil: read from `link`)
---@param name string|nil
---@param units integer
---@param price integer gold the listing went for
---@param time integer seconds since 1970
---@param link string|nil
---@param fair number|nil the Fair Price for one its listing was posted with; nil: none known
---@param listedAt integer|nil when its listing was put up; nil: no listing matched
---@return string what was done: "written", "again" (held already), "matched" (an id-less record took the id) or "refused"
function Trades.WriteSold(guildId, guildName, eventId, key, quality, name, units, price, time, link, fair, listedAt)
    if not store or not key then
        return "refused"
    end
    eventId = tonumber(eventId) or 0
    local minute = TradesUtils.Minute(time)
    local guild = GuildFind(guildId)
    if guild and eventId > 0 then
        local item = ItemFind(key)
        local head = key .. ";"
        local again, alikeK, alikeP = false, nil, nil
        TradesUtils.EachAt(store.sold, SIZE.sold, minute, function(i, g, u, p, _t, e, k, at)
            if g == guild then
                if e == eventId then
                    again = true
                    alikeK, alikeP = k, at
                    return true
                end
                -- (By the key, not the place alone: an item list keyed anew may hold one key at two places.)
                if e == 0 and not alikeK and u == math.floor(units) and p == math.floor(price)
                    and (i == item or string.find(store.items[i] or "", head, 1, true) == 1) then
                    alikeK, alikeP = k, at
                end
            end
        end)
        if alikeK and (fair or listedAt) and TradesUtils.SetFigures(store.sold, SIZE.sold, alikeK, alikeP, fair, listedAt) then
            Changed()
        end
        if again then
            return "again"
        end
        if alikeK then
            TradesUtils.SetEvent(store.sold, alikeK, alikeP, eventId)
            Changed()
            return "matched"
        end
    end
    local record, said = TradesUtils.Encode("sold", ItemPlace(key, link, quality, name), GuildPlace(guildId, guildName), units, price, time, eventId, fair, listedAt)
    if said then
        GSL.Log("trades: an own sale of %s: its %s is past what a record holds: %s", key, said, record and "kept at the limit" or "refused")
    end
    if not record then
        return "refused"
    end
    TradesUtils.Insert(store.sold, SIZE.sold, record, minute)
    Changed()
    return "written"
end

-- ---------------------------------------------------------------- the history's events of his own (card 4)

local MATCH_S = 600         -- a purchase caught live and its history event: within ten minutes (plan, section 7)
local HOUR_S = 3600         -- a salvaged purchase's time is the hour it lies in, counted from StoreUtils.EPOCH (GoneUtils' packed form)

-- The purchases the history gave this UI load, within ten minutes of when they were read, that no purchase caught live
-- has claimed yet, oldest first: { guildId, eventId, minute }. A purchase caught live after its own history event was
-- journaled (the server's history reaching the client before the purchase's answer) claims one of these rather than be
-- written twice (Trades.Bought; PLAN-2.md section 3, card C). Held for this load only, nothing saved: a record held
-- from a load before is never merged, and a record that took a live capture's place (matched) is never offered again.
local unclaimed = {}

---Keep a purchase the history gave just now as one a live capture may still claim; let go of those past ten minutes.
---@param guildId integer
---@param eventId number
---@param minute integer the event's
local function Unclaimed(guildId, eventId, minute)
    local since = TradesUtils.Minute(GetTimeStamp()) - MATCH_S
    local kept = {}
    for _, held in ipairs(unclaimed) do
        if held.minute >= since then
            kept[#kept + 1] = held
        end
    end
    if minute >= since then
        kept[#kept + 1] = { guildId = guildId, eventId = eventId, minute = minute }
    end
    unclaimed = kept
end

---A purchase caught live that the history gave first: the oldest unclaimed one in the same guild, of the same item,
---units and price, within ten minutes of it (compared by minute, as HistoryPurchase compares), is that purchase. It is
---claimed (offered no more) and given the Fair Price the live capture read where it has none.
---@param guildId integer
---@param key string
---@param units integer
---@param price integer
---@param time integer when it was caught
---@param fair number|nil
---@return boolean claimed
local function Claim(guildId, key, units, price, time, fair)
    if #unclaimed == 0 then
        return false
    end
    local guild = GuildFind(guildId)
    if not guild then
        return false
    end
    local minute = TradesUtils.Minute(time)
    local item, head = ItemFind(key), key .. ";"
    units, price = math.floor(units), math.floor(price)
    for index, held in ipairs(unclaimed) do
        if held.guildId == guildId and math.abs(held.minute - minute) <= MATCH_S then
            local foundK, foundP = nil, nil
            TradesUtils.EachAt(store.bought, SIZE.bought, held.minute, function(i, g, u, p, _t, e, k, at)
                if g == guild and e == held.eventId and u == units and p == price and (i == item or string.find(store.items[i] or "", head, 1, true) == 1) then
                    foundK, foundP = k, at
                    return true
                end
            end)
            if foundK then
                table.remove(unclaimed, index)
                if fair and TradesUtils.SetFigures(store.bought, SIZE.bought, foundK, foundP, fair) then
                    Changed()
                end
                return true
            end
        end
    end
    return false
end

---Whether the journal holds a record of a kind with this event id in this guild. Asks the game nothing. An own sale
---holding it is at the event's minute; a purchase may be at the minute it was caught live or salvaged at, which took the
---id (HistoryPurchase): within ten minutes of the event, or the hour before that.
---@param kind string "bought" or "sold"
---@param guildId integer
---@param eventId number
---@param time integer the event's
---@return boolean
function Trades.HoldsEvent(kind, guildId, eventId, time)
    local guild = store and GuildFind(guildId)
    if not guild or not eventId or eventId <= 0 then
        return false
    end
    local minute = TradesUtils.Minute(time)
    local since, upTo = minute, minute
    if kind == "bought" then
        since, upTo = minute - MATCH_S - HOUR_S, minute + MATCH_S
    end
    local held = false
    TradesUtils.EachWithin(store[kind], SIZE[kind], since, upTo, function(_i, g, _u, _p, _t, e)
        if g == guild and e == eventId then
            held = true
            return true
        end
    end)
    return held
end

---The history says the player sold this (the backfill): taken once, as WriteSold takes it. The item is keyed, and named
---from its link where it is new to the journal, only when no record holds the event.
---@param guildId integer
---@param eventId number
---@param link string
---@param units integer
---@param price integer
---@param time integer
---@return string WriteSold's answer: "written", "again", "matched" or "refused"
function Trades.HistorySale(guildId, eventId, link, units, price, time)
    if not store then
        return "refused"
    end
    if Trades.HoldsEvent("sold", guildId, eventId, time) then
        return "again"
    end
    local key = Item.KeyOfLink(link)
    if not key then
        return "refused"
    end
    return Trades.WriteSold(guildId, nil, eventId, key, nil, nil, units, price, time, link)
end

---The history says the player bought this at his guild's trader (the backfill, and the capture as it reads): taken
---once. One the journal holds with this event id is that event. One it holds with no id (caught live at Scan.Bought, or
---salvaged, in the same guild, of the same item, units and price, within ten minutes of it, is that purchase and takes
---the event's id; a salvaged one's time is the hour it lies in, so it is within ten minutes of that hour. Salvaged is
---told by its time: on such an hour and no later than the salvage (every live purchase is written after it). Of several,
---the nearest in time; each held record is one event's at most. Else the event is written as a purchase of its own.
---@param guildId integer
---@param eventId number
---@param link string
---@param units integer
---@param price integer
---@param time integer
---@return string what was done: "written", "again", "matched" or "refused"
function Trades.HistoryPurchase(guildId, eventId, link, units, price, time)
    if not store then
        return "refused"
    end
    eventId = tonumber(eventId) or 0
    if Trades.HoldsEvent("bought", guildId, eventId, time) then
        return "again"
    end
    local key = Item.KeyOfLink(link)
    if not key then
        return "refused"
    end
    local minute = TradesUtils.Minute(time)
    local guild = GuildFind(guildId)
    if guild and eventId > 0 then
        local item, head = ItemFind(key), key .. ";"
        local bestK, bestP, bestGap = nil, nil, nil
        local salvagedAt = tonumber(store.salvaged) or 0
        units, price = math.floor(units), math.floor(price)
        TradesUtils.EachWithin(store.bought, SIZE.bought, minute - MATCH_S - HOUR_S, minute + MATCH_S, function(i, g, u, p, t, e, k, at)
            if g == guild and e == 0 and u == units and p == price and (i == item or string.find(store.items[i] or "", head, 1, true) == 1) then
                local gap = math.abs(t - minute)
                local salvaged = t <= salvagedAt and (t - StoreUtils.EPOCH) % HOUR_S == 0
                local near = gap <= MATCH_S or (salvaged and minute >= t - MATCH_S and minute <= t + HOUR_S + MATCH_S)
                if near and (not bestGap or gap < bestGap) then
                    bestK, bestP, bestGap = k, at, gap
                end
            end
        end)
        if bestK then
            TradesUtils.SetEvent(store.bought, bestK, bestP, eventId)
            Changed()
            return "matched"
        end
    end
    local record, said = TradesUtils.Encode("bought", ItemPlace(key, link), GuildPlace(guildId, nil), units, price, time, eventId)
    if said then
        GSL.Log("trades: a purchase of %s from the history: its %s is past what a record holds: %s", key, said, record and "kept at the limit" or "refused")
    end
    if not record then
        return "refused"
    end
    TradesUtils.Insert(store.bought, SIZE.bought, record, minute)
    Changed()
    if eventId > 0 then
        Unclaimed(guildId, eventId, minute)
    end
    return "written"
end

---@return integer|nil when the backfill from the game's history finished on this megaserver; nil: not yet
function Trades.Backfilled()
    local at = store and tonumber(store.backfilled) or nil
    return at and at > 0 and at or nil
end

---The backfill has walked every guild's history: it is not walked again on this megaserver.
---@param time integer
function Trades.MarkBackfilled(time)
    if store then
        store.backfilled = time
    end
end

---@return integer the backfill's walks begun on this megaserver (BackfillActions: at most five)
function Trades.BackfillWalks()
    return store and tonumber(store.backfillWalks) or 0
end

---A walk of the backfill begins: counted in the journal, so a walk cut short by a reload counts too.
---@return integer its place among the walks begun
function Trades.CountBackfillWalk()
    if not store then
        return 0
    end
    store.backfillWalks = Trades.BackfillWalks() + 1
    return store.backfillWalks
end

---@return boolean the journal is set up (Initialize has run)
function Trades.Ready()
    return store ~= nil
end

---The player bought a listing (Scan.Bought, beside Gone.Bought): kept now, at the price paid, in the trader's guild,
---with the Fair Price for one the ledger has for it now (the tooltip's, Tooltip.FairPrice: the Market's index where it is
---in hand, else one item's read of the scans kept; the plan's E6). A figure that cannot be read leaves the purchase
---kept with none: the purchase is the one record the game will not give again. One whose history event was journaled
---first is that record (Claim), and takes the figure there.
---@param guildId integer
---@param guildName string|nil
---@param link string the listing's item link
---@param units integer
---@param price integer
function Trades.Bought(guildId, guildName, link, units, price)
    local key = Item.KeyOfLink(link)
    if not key then
        return
    end
    local fair = nil
    local Tooltip = GSL.Tooltip
    if Tooltip and Tooltip.FairPrice then
        local ok, figure = pcall(Tooltip.FairPrice, link)
        fair = ok and tonumber(figure) or nil
        if not ok then
            GSL.Log("trades: a purchase of %s: its Fair Price could not be read, kept with none: %s", key, tostring(figure))
        end
    end
    local now = GetTimeStamp()
    if Claim(guildId, key, units, price, now, fair) then
        GSL.Count("purchasesCaughtAfterTheirEvent")
        return
    end
    Trades.WriteBought(guildId, guildName, key, nil, nil, units, price, now, link, fair)
end

---The history says the player sold this (CaptureActions, where the seller is his account).
---@param guildId integer
---@param eventId number
---@param key string the capture's key (Item.KeyOfLink's, A1)
---@param units integer
---@param price integer
---@param time integer
---@param quality integer the item's, as the ledger's item list holds it (no lookup)
---@param name string
---@param fair number|nil the Fair Price for one its listing was posted with (Listed.OnOwnSale's); nil: none known
---@param listedAt integer|nil when that listing was put up; nil: no listing matched
function Trades.OwnSale(guildId, eventId, key, units, price, time, quality, name, fair, listedAt)
    Trades.WriteSold(guildId, nil, eventId, key, quality, name, units, price, time, nil, fair, listedAt)
end

-- ---------------------------------------------------------------- the salvage

---What the ledger still holds of the player's purchases and own sales, taken in once (A8): the gone store's records
---of kind 1, and the guilds' single sales flagged 1. Synchronous, at Initialize, before anything folds a single sale.
local function Salvage()
    local startedMs = GetGameTimeMilliseconds()
    store.salvaged = GetTimeStamp()      -- marked first: whatever happens below, it is not run again
    local GoneUtils = GSL.GoneUtils
    local bought, goneRecords, sold, flagged = 0, 0, 0, 0
    local ok, err = pcall(function()
        local dict = Store.Dict()
        for guildId, record in pairs(Store.Gone().traders) do
            if GoneUtils.Valid(record) then
                GoneUtils.EachBlockDo(record, nil, function(block, keyOf)
                    GoneUtils.Each(block, function(goneKey, stack, price, goneAt, kind, _windowHours, _leftHours, place)
                        if kind == GoneUtils.KIND_BOUGHT then
                            goneRecords = goneRecords + 1
                            local link = StoreUtils.LinkOfKey(goneKey)
                            local key = link and Item.KeyOfLink(link) or goneKey
                            local quality, name = nil, nil
                            -- Named from the one item list where it holds a name (a place Gone.Bought gave an item no
                            -- scan held has none); else from the link, once, as the item enters the journal.
                            if place and type(dict[place]) == "string" and dict[place] ~= "" then
                                local _k, q, n = StoreUtils.ReadItem(dict[place])
                                if n ~= "" then
                                    quality, name = q, n
                                end
                            end
                            if Trades.WriteBought(guildId, record.name, key, quality, name, stack, price, goneAt, link) then
                                bought = bought + 1
                            end
                        end
                    end, keyOf)
                end)
            end
        end
        for _, guildId in ipairs(Store.GuildIds()) do
            local record = Store.Record(guildId)
            if type(record) == "table" and type(record.blocks) == "table" then
                for _, block in ipairs(record.blocks) do
                    StoreUtils.EachSale(block, function(item, quantity, price, time, flag)
                        if flag == 1 then
                            flagged = flagged + 1
                            local key, quality, name = Store.Item(item)
                            if key and Trades.WriteSold(guildId, record.name, 0, key, quality, name, quantity, price, time) == "written" then
                                sold = sold + 1
                            end
                        end
                    end)
                end
            end
        end
    end)
    GSL.Log("trades: salvaged %d purchase(s) of %d gone record(s) of the player's, %d own sale(s) of %d flagged single sale(s), %d ms%s", bought, goneRecords, sold, flagged,
        GetGameTimeMilliseconds() - startedMs, ok and "" or ("; stopped: " .. tostring(err)))
end

---Items kept while their keys were of another form are keyed anew, once (as ListedActions' Rekey): each item of the
---journal's list is asked about, at the load after StoreUtils.KEYS changes (a change of the ledger's own form, rare,
---and the ledger then reads its whole history again too). Records name places, so nothing else changes; two items
---that become one keep their two places, and the once-only rule compares keys (WriteSold).
local function Rekey()
    if store.keys == StoreUtils.KEYS then
        return
    end
    store.keys = StoreUtils.KEYS
    local changed = 0
    for place, text in ipairs(store.items) do
        local key, quality, name = StoreUtils.ReadItem(text)
        local link = key and key ~= "" and StoreUtils.LinkOfKey(key)
        local keyNow = link and Item.KeyOfLink(link)
        if keyNow and keyNow ~= key then
            store.items[place] = StoreUtils.ItemText(keyNow, quality, name)
            changed = changed + 1
        end
    end
    GSL.Log("trades: the journal's items keyed anew: %d of them", changed)
end

---Point at this megaserver's journal, begun (and salvaged into) where there is none. After Store.Initialize, before
---Capture.Initialize (A8: nothing has folded a single sale yet).
function Trades.Initialize()
    local held = Store.Trades()
    if type(held) == "table" and type(held.items) == "table" and type(held.guilds) == "table" then
        -- A form before this one (TradesUtils.SIZES_OF: card 1's purchases of 16 bytes with no event id; 0.41.x's records
        -- of 25 with no Fair Price of their time and no time put up): widened, once, before anything reads it. Every
        -- record is kept; its new fields are none known (gsl-trades round 2, the plan's E6: widened once for both kinds).
        local sizes = TradesUtils.SIZES_OF[held.v]
        if sizes then
            local widened = {}
            for _, kind in ipairs(TradesUtils.KINDS) do
                widened[kind] = 0
                if type(held[kind]) == "table" and type(held[kind].blocks) == "table" then
                    widened[kind] = TradesUtils.Widen(held[kind], sizes[kind], SIZE[kind])
                end
            end
            GSL.Log("trades: the journal's purchases widened to hold an event id and the Fair Price of their time, its sales the Fair Price and when their listing was put up (form %d to %d): %d purchase(s), %d sale(s)",
                held.v, TradesUtils.VERSION, widened.bought, widened.sold)
            held.v = TradesUtils.VERSION
        end
        -- Saved short of its form (a count, a block's times out of step): mended from its blocks, and said.
        local mended = {}
        for _, kind in ipairs(TradesUtils.KINDS) do
            local run, wasMended = TradesUtils.Repair(held[kind], SIZE[kind])
            held[kind] = run
            if wasMended then
                mended[#mended + 1] = GSL.Fmt("%s mended to %d record(s)", kind, run.n)
            end
        end
        if #mended > 0 then
            GSL.Log("trades: the journal saved was not whole: %s", table.concat(mended, ", "))
        end
    elseif held ~= nil then
        GSL.Log("trades: the journal saved was not a journal (%s): begun anew", type(held))
    end
    if not TradesUtils.Valid(held) then
        held = TradesUtils.NewStore(StoreUtils.KEYS)
        Store.SetTrades(held)
    end
    store = held
    unclaimed = {}
    if not store.salvaged then
        Salvage()
    end
    Rekey()
    Changed()
    state = "ready"
end

-- ---------------------------------------------------------------- reading (R8)

---@param kind string "bought" or "sold"
---@return integer records held
function Trades.Count(kind)
    return store and store[kind] and store[kind].n or 0
end

---@return integer a number that changes whenever a record is added or dropped, or the journal is pointed at anew
function Trades.Stamp()
    return stamp
end

---@return integer|nil when this megaserver's journal began (its salvage ran: Initialize); nil where none is held (gsl-trades,
---card 3: the Trades tab's empty page says since when purchases and sales are kept)
function Trades.Began()
    local began = store and tonumber(store.salvaged) or nil
    return began and began > 0 and began or nil
end

---@param place integer
---@return string|nil key
---@return integer quality
---@return string name
function Trades.ItemAt(place)
    return StoreUtils.ReadItem(store and store.items[place])
end

---How many units of an item he holds now, all the stores the game counts together (GetItemLinkStacks: backpack, bank,
---craft bag, house banks, furniture vault, vengeance bag; ESOUIDocumentation's signature, as the game's own tooltip
---reads it, itemtooltips.lua:219), for MatchUtils.Match's `held` (gsl-trades2). Only for a stackable item
---(IsItemLinkStackable) whose key names it whole (the link made from it gives the key back): a set piece's key stands
---for every trait and level, so its count would be some of them; nil there and wherever the game cannot say, and the
---matching then writes nothing off. Asked only for an item with units bought and not sold, once a reading.
---@param key string
---@return integer|nil
function Trades.HeldOf(key)
    if type(key) ~= "string" or type(GetItemLinkStacks) ~= "function" or type(IsItemLinkStackable) ~= "function" then
        return nil
    end
    local link = StoreUtils.LinkOfKey(key)
    if not link or StoreUtils.KeyOfLink(link) ~= key or not IsItemLinkStackable(link) then
        return nil
    end
    local backpack, bank, craftBag, houseBanks, vault, vengeance = GetItemLinkStacks(link)
    if tonumber(backpack) == nil then
        return nil
    end
    return (tonumber(backpack) or 0) + (tonumber(bank) or 0) + (tonumber(craftBag) or 0) + (tonumber(houseBanks) or 0)
        + (tonumber(vault) or 0) + (tonumber(vengeance) or 0)
end

---@param place integer
---@return integer|nil guildId
---@return string name
function Trades.GuildAt(place)
    return TradesUtils.ReadGuild(store and store.guilds[place])
end

---Call `each(itemPlace, guildPlace, units, price, time, eventId, fair, listedAt)` for every record of a kind from `since`
---to `upTo` (nil: no bound), newest first; `each` returning true stops. No table a record; places are read by ItemAt /
---GuildAt. `fair` is the Fair Price for one at the time, `listedAt` a sale's time put up; nil where none is known.
---@param kind string "bought" or "sold"
---@param since integer|nil
---@param upTo integer|nil
---@param each fun(item: integer, guild: integer, units: integer, price: integer, time: integer, eventId: number, fair: number|nil, listedAt: integer|nil): boolean|nil
function Trades.EachRecord(kind, since, upTo, each)
    if not store or not store[kind] then
        return
    end
    TradesUtils.EachNewest(store[kind], SIZE[kind], since, upTo, each)
end

---The records of a kind from `since` to `upTo` as rows, newest first, `limit` at most: { key, quality, name, units,
---price, time, guildId, guild, eventId, fairThen (the Fair Price for one at the time; nil: none known), listedAt (a sale's:
---when its listing was put up; nil: none known) }. Each item's and guild's text is read once a call. A table a row: 12,000 rows
---took 5.98 MB of heap in the review's probe, so a page passes its row cap as `limit`, and a sum or a count walks
---EachRecord instead.
---@param kind string
---@param since integer|nil
---@param upTo integer|nil
---@param limit integer|nil
---@return table[]
function Trades.List(kind, since, upTo, limit)
    local rows, items, guilds = {}, {}, {}
    Trades.EachRecord(kind, since, upTo, function(item, guild, units, price, time, eventId, fair, listedAt)
        local i = items[item]
        if not i then
            local key, quality, name = Trades.ItemAt(item)
            i = { key = key or "", quality = quality, name = name }
            items[item] = i
        end
        local g = guilds[guild]
        if not g then
            local id, name = Trades.GuildAt(guild)
            g = { id = id or 0, name = name }
            guilds[guild] = g
        end
        rows[#rows + 1] = { key = i.key, quality = i.quality, name = i.name, units = units, price = price, time = time, guildId = g.id, guild = g.name, eventId = eventId,
            fairThen = fair, listedAt = listedAt }
        return limit ~= nil and #rows >= limit
    end)
    return rows
end

---The records of one item, both kinds, oldest first (an item's account in the log: ExplainActions, gsl-tradesdbg): { bought
---= rows, sold = rows }, a row { units, price, time, guildId, guild, eventId, fair, listedAt }. Every place the key is
---held at (two after a keying anew, Rekey) is read, and only their records are decoded (TradesUtils.EachOfItems: the
---blocks searched for the places; the tradesdbg review's S1, a walk decoding every record took 31 ms at the cap). Asked
---of the player only (the account is written when he opens the item), nothing asked of the game.
---@param key string
---@return table
function Trades.RecordsOf(key)
    local out = { bought = {}, sold = {} }
    if not store or type(key) ~= "string" then
        return out
    end
    local places, codes, head = {}, {}, key .. ";"
    for place, text in ipairs(store.items) do
        if string.find(text, head, 1, true) == 1 then
            places[place] = true
            codes[#codes + 1] = StoreUtils.Digits(place, 3)
        end
    end
    if #codes == 0 then
        return out
    end
    for _, kind in ipairs(TradesUtils.KINDS) do
        local newest = {}
        TradesUtils.EachOfItems(store[kind] or { blocks = {} }, SIZE[kind], codes, function(item, guild, units, price, time, eventId, fair, listedAt)
            if places[item] then
                local guildId, name = Trades.GuildAt(guild)
                newest[#newest + 1] = { units = units, price = price, time = time, guildId = guildId or 0, guild = name, eventId = eventId, fair = fair, listedAt = listedAt }
            end
        end)
        local rows = out[kind]
        for index = #newest, 1, -1 do
            rows[#rows + 1] = newest[index]
        end
    end
    return out
end

-- ---------------------------------------------------------------- the daily pass's slice

---Drop what is past 180 days, then the oldest past 12,000 a kind; free the item and guild places no record names
---(as "", for the next new one). One slice of the daily pass (DailyActions, its phase "trades"); logged.
---@param now integer
---@return table { bought, sold } dropped of each kind
function Trades.Prune(now)
    if not store then
        return { bought = 0, sold = 0 }
    end
    local cutoff = now - TradesUtils.KEEP_DAYS * StoreUtils.DAY
    local aged, capped, packed = {}, {}, 0
    for _, kind in ipairs(TradesUtils.KINDS) do
        aged[kind] = TradesUtils.DropBefore(store[kind], SIZE[kind], cutoff)
        capped[kind] = TradesUtils.DropToCount(store[kind], SIZE[kind], TradesUtils.MAX_RECORDS)
        packed = packed + TradesUtils.Compact(store[kind], SIZE[kind])
    end
    local namedItems, namedGuilds = {}, {}
    for _, kind in ipairs(TradesUtils.KINDS) do
        TradesUtils.EachPlace(store[kind], SIZE[kind], function(item, guild)
            namedItems[item], namedGuilds[guild] = true, true
        end)
    end
    local itemsFreed, guildsFreed = 0, 0
    for place, text in ipairs(store.items) do
        if text ~= "" and not namedItems[place] then
            store.items[place], itemsFreed = "", itemsFreed + 1
        end
    end
    for place, text in ipairs(store.guilds) do
        if text ~= "" and not namedGuilds[place] then
            store.guilds[place], guildsFreed = "", guildsFreed + 1
        end
    end
    local dropped = { bought = aged.bought + capped.bought, sold = aged.sold + capped.sold }
    if dropped.bought + dropped.sold > 0 then
        Changed()
    end
    GSL.Log("trades: daily pass: %d purchase(s) and %d own sale(s) past %s, %d purchase(s) and %d own sale(s) past the %d kept a kind dropped; %d item place(s) and %d guild place(s) freed; %d block(s) packed anew; %d purchase(s) and %d own sale(s) kept",
        aged.bought, aged.sold, GSL.QueryUtils.Span(TradesUtils.KEEP_DAYS * 86400), capped.bought, capped.sold, TradesUtils.MAX_RECORDS, itemsFreed, guildsFreed, packed, store.bought.n, store.sold.n)
    return dropped
end

---@return string
function Trades.StateText()
    if not store then
        return state
    end
    return GSL.Fmt("%d purchase(s), %d own sale(s) kept", store.bought.n, store.sold.n)
end

GSL.Trades = Trades

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("TradesActions")
end
