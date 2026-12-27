-- What the player buys and puts up for sale at guild traders, for the home server's list of flips.
-- It only listens: the game announces each purchase and each new listing by itself, and nothing here asks the game's
-- server for anything, buys, sells or withdraws. Lines wait in the queue for the next send.
TradeScout = TradeScout or {}
local TS = TradeScout
local Trades = {}
TS.Trades = Trades

local buying, posting -- picked by the player, waiting for the game's answer
Trades.bought, Trades.listed, Trades.unread = 0, 0, 0

local function Selected()
    local _, guild = GetCurrentTradingHouseGuildDetails()
    return TS.Clean(guild)
end

local function Keep(index, link, stack, price)
    if link and link ~= "" and stack and stack > 0 and price and price > 0 then
        buying = { index = index, name = TS.ItemName(link), q = stack, price = price, guild = Selected() }
    -- a second word about the same listing, once it is sold and empty, leaves what was read before
    elseif not buying or buying.index ~= index then
        buying = nil
    end
end

---The player picked a listing to buy: read it now, as it leaves the results once it is bought.
local function OnPick(index)
    -- the game also says "nothing picked" once a purchase is under way, so that changes nothing here
    if not index then return end
    local _, _, _, stack, _, _, price = GetTradingHouseSearchResultItemInfo(index)
    Keep(index, GetTradingHouseSearchResultItemLink(index), stack, price)
end

---The same from the console's own "buy this?" question, which knows what it asks about.
local function OnQuestion(data)
    if not data or data.isGuildSpecificItem then buying = nil return end
    Keep(data.slotIndex, data.itemLink, data.stackCount, data.purchasePrice)
end

---The player confirmed a listing of their own: the item is still in the bag at this moment.
local function OnPost(bag, slot, quantity, price)
    posting = nil
    local link = GetItemLink(bag, slot)
    if link and link ~= "" and quantity and quantity > 0 and price and price > 0 then
        posting = { name = TS.ItemName(link), q = quantity, price = price, guild = Selected() }
    end
end

local function Row(q, price, minutes, name) return string.format("%d:%.0f:%d:%s", q, price, minutes, name) end

---The whole of the player's own listings at the selected guild, whenever the game has shown them.
local function OnListings()
    local guild, now = Selected(), GetTimeStamp()
    if guild == "" then return end
    local parts, size = { {} }, 0
    for i = 1, GetNumTradingHouseListings() do
        local link = GetTradingHouseListingItemLink(i)
        local _, _, _, stack, _, left, price = GetTradingHouseListingItemInfo(i)
        if link and link ~= "" and stack and stack > 0 and price and price > 0 then
            local row = Row(stack, price, math.floor((left or 0) / 60), TS.ItemName(link))
            if size + #row + 1 > TS.MAX_LINE - 200 then parts[#parts + 1], size = {}, 0 end
            table.insert(parts[#parts], row)
            size = size + #row + 1
        end
    end
    -- a newer look at the same guild takes the place of one still waiting, and of single listings made before it
    local kept = {}
    for _, line in ipairs(TS.sv.outbox) do
        local kind, whose = string.match(line, "^([OQ])|%d+|([^|]*)|")
        if not kind or whose ~= guild then kept[#kept + 1] = line end
    end
    TS.sv.outbox = kept
    for n, rows in ipairs(parts) do TS.Queue(string.format("O|%d|%s|%d|%d|%s", now, guild, n, #parts, table.concat(rows, ";"))) end
end

local function OnAnswer(kind, result)
    local ok = result == TRADING_HOUSE_RESULT_SUCCESS
    if kind == TRADING_HOUSE_RESULT_PURCHASE_PENDING then
        local b = buying
        buying = nil
        if not ok then return end
        if not b then
            Trades.unread = Trades.unread + 1
            return TS.Show("You bought something, but Trade Scout could not read what. Log it in the app under Flips.", 8)
        end
        Trades.bought = Trades.bought + 1
        TS.Queue(string.format("B|%d|%s|%s|%d|%.0f", GetTimeStamp(), b.guild, b.name, b.q, b.price))
        TS.Show(string.format("Noted: %d %s for %s. %s", b.q, b.name, TS.Gold(b.price), Trades.Sends() and "It is sent when you leave this trader." or "It goes along with the next send."), 5)
    elseif kind == TRADING_HOUSE_RESULT_POST_PENDING then
        local p = posting
        posting = nil
        if not ok or not p then return end
        Trades.listed = Trades.listed + 1
        TS.Queue(string.format("Q|%d|%s|%s|%d|%.0f", GetTimeStamp(), p.guild, p.name, p.q, p.price))
    elseif kind == TRADING_HOUSE_RESULT_LISTINGS_PENDING and ok then
        OnListings()
    end
end

function Trades.Sends() return TS.sv.autoSend and TS.sv.url ~= "" and TS.sv.key ~= "" end

---A scan is sent before the player buys anything, so purchases would wait for the next one: send them on leaving.
local function OnLeave()
    buying, posting = nil, nil
    zo_callLater(TS.Guard(function()
        if not Trades.Sends() or GetInteractionType() == INTERACTION_TRADINGHOUSE or IsUnitInCombat("player") or TS.Send.Running() or TS.Send.Busy() then return end
        for _, line in ipairs(TS.sv.outbox) do
            if string.sub(line, 1, 2) == "B|" then return TS.Send.Start() end
        end
    end), 1000)
end

function Trades.Register()
    EVENT_MANAGER:RegisterForEvent(TS.name .. "Pick", EVENT_TRADING_HOUSE_CONFIRM_ITEM_PURCHASE, TS.Guard(function(_, index) OnPick(index) end))
    EVENT_MANAGER:RegisterForEvent(TS.name .. "Trade", EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, TS.Guard(function(_, kind, result) OnAnswer(kind, result) end))
    EVENT_MANAGER:RegisterForEvent(TS.name .. "TradeLeave", EVENT_CLOSE_TRADING_HOUSE, TS.Guard(OnLeave))
    if GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS and GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS.ShowPurchaseItemConfirmation then
        SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "ShowPurchaseItemConfirmation", TS.Guard(function(_, data) OnQuestion(data) end))
    end
    -- without this the player's own listings still come in when they open the listings page
    if RequestPostItemOnTradingHouse then
        pcall(SecurePostHook, _G, "RequestPostItemOnTradingHouse", TS.Guard(OnPost))
    end
end
