local NAMESPACE = "TraderInquest"
local VERSION = "0.0.5"
local PREFIX = "[TraderInquest] "
local baseline, post, last
local buyerWatch, buyerLast
local function chat(s)
    if type(d) == "function" then d(PREFIX .. s) end
end
local function announce(s)
    if type(ZO_Alert) == "function" and UI_ALERT_CATEGORY_ALERT ~= nil then
        pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, nil, PREFIX .. s)
    end
    chat(s)
end
local function validGuild()
    local guild = GetSelectedTradingHouseGuildId()
    if type(guild) == "number" and guild > 0 then return guild end
end
local function asId(value)
    if value == nil or type(Id64ToString) ~= "function" then return nil end
    local ok, id = pcall(Id64ToString, value)
    if ok and type(id) == "string" and id ~= "" and id ~= "0" then return id end
end

-- Reads only the player's own listing cache. Never requests or posts anything.
local function snapshot(guild)
    local count = GetNumTradingHouseListings()
    if type(count) ~= "number" or count < 0 then return nil end
    local seen, rows = {}, {}
    local observed = GetTimeStamp()
    for i = 1, count do
        local _, name, _, quantity, _, remaining, total, currency, rawId =
            GetTradingHouseListingItemInfo(i)
        local link = GetTradingHouseListingItemLink(i, LINK_STYLE_DEFAULT)
        if type(name) ~= "string" or name == "" or type(link) ~= "string" or link == ""
            or type(quantity) ~= "number" or quantity <= 0 or type(total) ~= "number" or total <= 0 then
            return nil
        end
        local id = asId(rawId)
        local fingerprint = table.concat({link, tostring(quantity), tostring(total), tostring(currency)}, "|")
        local key = id and "id:" .. id or "fields:" .. fingerprint
        seen[key] = (seen[key] or 0) + 1
        rows[#rows + 1] = {
            key = key, id = id, guild = guild, name = name, link = link,
            quantity = quantity, total = total, currency = currency,
            remaining = remaining, observed = observed,
            expires = type(remaining) == "number" and remaining > 0 and observed + remaining or nil,
        }
    end
    return { guild = guild, seen = seen, rows = rows }
end

local function show(record)
    for _, line in ipairs(record) do chat(line) end
end
local function reportFailure(reason)
    last = {"Post confirmed; listing details not identified. " .. reason}
    show(last)
end

local function resolveSnapshot(current)
    if not post or not current or not baseline or current.guild ~= post.guild then return false end
    local counts, added = {}, {}
    for _, row in ipairs(current.rows) do
        counts[row.key] = (counts[row.key] or 0) + 1
        if counts[row.key] > (baseline.seen[row.key] or 0) then
            added[#added + 1] = row
        end
    end
    if #added == 0 then return false end
    if #added ~= 1 or post.count ~= 1 then
        reportFailure("More than one change; retry with one post at a time.")
    else
        local row = added[1]
        local currencyLabel = CURT_MONEY ~= nil and row.currency == CURT_MONEY and "gold"
            or "currency=" .. tostring(row.currency)
        last = {
            string.format("Posted: %s x%d | total=%d %s | each=%.2f | guild=%s",
                row.name, row.quantity, row.total, currencyLabel, row.total / row.quantity, tostring(row.guild)),
            string.format("id=%s | posted=%s | seen=%s | remaining=%s | expiry~=%s | %s",
                row.id or "unavailable", tostring(post.time), tostring(row.observed),
                tostring(row.remaining), tostring(row.expires), row.link),
        }
        show(last)
    end
    baseline, post = current, nil
    return true
end

local function captureSearch()
    local quantity, total, needle = buyerWatch.quantity, buyerWatch.total, buyerWatch.needle
    local count, page, more = GetTradingHouseSearchResultsInfo()
    if type(count) ~= "number" or count < 1 then
        chat("Buyer watch: no results; still armed.")
        return
    end
    local match
    for i = 1, count do
        local _, name, _, qty, _, remaining, price, _, rawId =
            GetTradingHouseSearchResultItemInfo(i)
        if type(name) == "string" and qty == quantity and price == total
            and name:lower():find(needle, 1, true) then
            if match then
                chat("Buyer watch: multiple matches on this page; still armed. Use a distinct test stack.")
                return
            end
            local link = GetTradingHouseSearchResultItemLink(i, LINK_STYLE_DEFAULT)
            match = { name = name, remaining = remaining, id = asId(rawId), link = link }
        end
    end
    if not match then
        chat(more and "Buyer watch: no match on this page; try the next page."
            or "Buyer watch: no match; still armed.")
        return
    end
    local seen = GetTimeStamp()
    local expiry = type(match.remaining) == "number" and match.remaining > 0
        and seen + match.remaining or nil
    buyerLast = {
        string.format("Buyer saw: %s x%s | total=%s | guild=%s | page=%s",
            match.name, tostring(quantity), tostring(total), tostring(validGuild()), tostring(page)),
        string.format("id=%s | seen=%s | remaining=%s | expiry~=%s | %s",
            match.id or "unavailable", tostring(seen), tostring(match.remaining),
            tostring(expiry), match.link or "item link unavailable"),
    }
    buyerWatch = nil
    show(buyerLast)
end


local function onTradeResponse(_, responseType, result)
    if result ~= TRADING_HOUSE_RESULT_SUCCESS then return end
    if buyerWatch and responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING then
        captureSearch()
        return
    end
    local isListings = responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING
    local isPost = responseType == TRADING_HOUSE_RESULT_POST_PENDING
    if not isListings and not isPost then return end
    local guild = validGuild()
    if not guild then return end

    if isPost then
        announce("Post confirmed.")
        last = {"Post confirmed. Listing details pending."}
        if not baseline or baseline.guild ~= guild then
            post = nil
            reportFailure("Open Listings first, then post one item.")
            return
        end
        if post then
            post.count = post.count + 1
        else
            post = { guild = guild, time = GetTimeStamp(), count = 1 }
        end
        if not resolveSnapshot(snapshot(guild)) then
            chat("If details don't appear, reopen Listings for the same guild.")
        end
        return
    end

    local current = snapshot(guild)
    if post then
        if not resolveSnapshot(current) then
            reportFailure(current and "No new row in the refreshed Listings tab."
                or "The refreshed listing rows were unreadable.")
            baseline, post = current, nil
        end
    else
        baseline = current
        if current then
            chat(string.format("Ready: %d existing listing(s) for guild %s. Post one item.", #current.rows, tostring(guild)))
        else
            chat("Could not read existing listings. Reopen Listings to try again.")
        end
    end
end

local function reset()
    baseline, post = nil, nil
end
local function status(input)
    local args = (input or ""):match("^%s*(.-)%s*$")
    if args == "off" then
        buyerWatch = nil
        chat("Buyer watch disarmed.")
        return
    end
    if args ~= "" then
        local qty, total, name = args:match("^watch%s+(%d+)%s+(%d+)%s+(.+)$")
        qty, total = tonumber(qty), tonumber(total)
        if not qty or not total or qty < 1 or total < 1 then
            chat("Use /traderinquest watch <quantity> <total> <part of item name>, or /traderinquest off.")
            return
        end
        buyerWatch = { quantity = qty, total = total, needle = name:lower() }
        buyerLast = nil
        chat("Buyer watch armed. Run a normal public trader search.")
        return
    end
    chat("Loaded v" .. VERSION)
    if last then show(last) end
    if buyerLast then show(buyerLast) end
    if buyerWatch then chat("Buyer watch is armed.") end
end
local function registerCommand()
    if type(SLASH_COMMANDS) == "table" then SLASH_COMMANDS["/traderinquest"] = status end
end
registerCommand()
EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(NAMESPACE, EVENT_PLAYER_ACTIVATED)
    registerCommand()
    local function ready() announce("Loaded v" .. VERSION) end
    if type(zo_callLater) == "function" then zo_callLater(ready, 750) else ready() end
end)
EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, onTradeResponse)
EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_OPEN_TRADING_HOUSE, reset)
EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_CLOSE_TRADING_HOUSE, reset)
EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_TRADING_HOUSE_SELECTED_GUILD_CHANGED, reset)
