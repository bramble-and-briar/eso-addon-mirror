-- GuildSalesLedgerListedUtils.lua: the player's own listings, guild by guild (pure).
--
-- A listing is kept as "key;stack;price;expiry" or "key;stack;price;expiry;fair": the item's key
-- (Item.KeyOfLink), the stack size, the gold asked for the stack, when it runs out in seconds since
-- StoreUtils.EPOCH, and the Fair Price for one in tenths of gold when it was posted, where one was in
-- hand (gsl-trades round 2, the plan's E6: its sale takes it into the journal). A row with no fifth
-- field (one read off the game's list with no posting of it seen, or kept before the field) has none.
-- A guild holds 30 of them at most, so they are a short list of short strings.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local QueryUtils = GSL.QueryUtils

local ListedUtils = {}

ListedUtils.DURATION_S = 30 * 86400     -- a listing runs 30 days
local SOLD_SLACK_S = 120                -- a sale may be stamped a little before the listing's reckoned start
-- A listing read off the game's list is the one posted when its expiry lies within this of the posted one's (the
-- game says the time left in seconds at the moment it is read; a post's expiry is reckoned at the trader's answer).
ListedUtils.SAME_POST_S = 600
local MAX_NAME_LENGTH = 60

local EPOCH = StoreUtils.EPOCH

---@param key string
---@param stack integer
---@param price integer gold for the stack
---@param expiry integer seconds since 1970
---@param fair number|nil the Fair Price for one when it was posted; nil: none in hand
---@return string
function ListedUtils.Row(key, stack, price, expiry, fair)
    local row = string.format("%s;%d;%d;%d", key, stack, price, expiry - EPOCH)
    local tenths = fair and math.floor(fair * 10 + 0.5) or 0
    if tenths > 0 then
        row = row .. ";" .. string.format("%d", tenths)
    end
    return row
end

---@param row any
---@return string|nil key
---@return integer|nil stack
---@return integer|nil price
---@return integer|nil expiry seconds since 1970
---@return number|nil fair the Fair Price for one it was posted with; nil where none is kept
function ListedUtils.ReadRow(row)
    if type(row) ~= "string" then
        return nil
    end
    local key, stack, price, expiry, tenths = string.match(row, "^([%-%d:]+);(%d+);(%d+);(%-?%d+);?(%d*)$")
    if not key then
        return nil
    end
    tenths = tonumber(tenths)
    return key, tonumber(stack), tonumber(price), tonumber(expiry) + EPOCH, tenths and tenths > 0 and tenths / 10 or nil
end

---The rows read off the game's list, each given the Fair Price of the row kept before for the same posting (the same
---item, stack and price, its expiry within SAME_POST_S): the game's list says nothing of it, and it was taken as the
---listing was posted. Each row kept gives its figure to one row read at most, the nearest by expiry.
---@param kept string[] the rows held before the read
---@param read string[] the rows read off the game's list: changed in place
---@return integer carried
function ListedUtils.CarryFair(kept, read)
    local used, carried = {}, 0
    for index, row in ipairs(read) do
        local key, stack, price, expiry, fair = ListedUtils.ReadRow(row)
        if key and not fair then
            local best, bestGap, bestFair = nil, nil, nil
            for at, old in ipairs(kept) do
                local oldKey, oldStack, oldPrice, oldExpiry, oldFair = ListedUtils.ReadRow(old)
                local gap = oldExpiry and math.abs(oldExpiry - expiry)
                if oldFair and not used[at] and oldKey == key and oldStack == stack and oldPrice == price and gap <= ListedUtils.SAME_POST_S and (not bestGap or gap < bestGap) then
                    best, bestGap, bestFair = at, gap, oldFair
                end
            end
            if best then
                used[best] = true
                read[index] = ListedUtils.Row(key, stack, price, expiry, bestFair)
                carried = carried + 1
            end
        end
    end
    return carried
end

---@param name any
---@return GuildSalesLedgerListed an empty record: nothing read yet
function ListedUtils.NewRecord(name)
    name = tostring(name or "")
    if #name > MAX_NAME_LENGTH then
        name = string.sub(name, 1, MAX_NAME_LENGTH)
    end
    return { name = name, at = 0, rows = {} }
end

---@param record any
---@return boolean
function ListedUtils.Valid(record)
    return type(record) == "table" and type(record.rows) == "table" and type(record.at) == "number"
end

---An item's standing in one guild's listings.
---@param record GuildSalesLedgerListed
---@param key string
---@param now integer
---@return integer count listings of it still running
---@return number|nil each the cheapest of them, for one
function ListedUtils.Of(record, key, now)
    local count, cheapest = 0, nil
    for _, row in ipairs(record.rows) do
        local rowKey, stack, price, expiry = ListedUtils.ReadRow(row)
        if rowKey == key and expiry >= now and stack > 0 then
            count = count + 1
            local each = price / stack
            if not cheapest or each < cheapest then
                cheapest = each
            end
        end
    end
    return count, cheapest
end

---Take the listing a sale was out of the rows: the same item, stack and price, listed before the sale.
---@param rows string[]
---@param key string
---@param quantity integer
---@param price integer
---@param time integer when it sold
---@return boolean removed
---@return integer|nil expiry the listing's, where one was taken out
---@return number|nil fair the Fair Price for one it was posted with; nil where none was kept
function ListedUtils.RemoveSold(rows, key, quantity, price, time)
    for index, row in ipairs(rows) do
        local rowKey, stack, rowPrice, expiry, fair = ListedUtils.ReadRow(row)
        if rowKey == key and stack == quantity and rowPrice == price and time >= expiry - ListedUtils.DURATION_S - SOLD_SLACK_S then
            table.remove(rows, index)
            return true, expiry, fair
        end
    end
    return false
end

---@param rows string[]
---@param now integer
---@return integer dropped listings that have run out, or are no listing
function ListedUtils.DropExpired(rows, now)
    local dropped = 0
    for index = #rows, 1, -1 do
        local key, _stack, _price, expiry = ListedUtils.ReadRow(rows[index])
        if not key or expiry < now then
            table.remove(rows, index)
            dropped = dropped + 1
        end
    end
    return dropped
end

---@param time integer
---@param quantity integer
---@param price integer
---@return string the last own sale of an item in a guild, as it is kept
function ListedUtils.SoldText(time, quantity, price)
    return string.format("%d;%d;%d", time - EPOCH, quantity, price)
end

---@param text any
---@return integer|nil time seconds since 1970
---@return integer|nil quantity
---@return integer|nil price
function ListedUtils.ReadSold(text)
    if type(text) ~= "string" then
        return nil
    end
    local time, quantity, price = string.match(text, "^(%-?%d+);(%d+);(%d+)$")
    if not time then
        return nil
    end
    return tonumber(time) + EPOCH, tonumber(quantity), tonumber(price)
end

---The tooltip's lines for an item: where it is listed, and where it is not.
---@param guilds table[] in guild order: { name, read (the guild's listings were read whole), count, each, soldAt }
---@param now integer
---@return string[]|nil lines nil where the item is listed nowhere and no sale of it is known
function ListedUtils.Lines(guilds, now)
    local listed, missing, worthSaying = {}, {}, false
    for _, guild in ipairs(guilds) do
        if (guild.count or 0) > 0 then
            worthSaying = true
            -- (The one formatter of gold, 2026-12-06, part D. gsl-same, 2026-12-07: how many LISTINGS the guild holds of it is said
            -- in words, after the price for one: "x2" and brackets after a price mean a stack's count everywhere else, and here "x2"
            -- was a number of listings. Through 0.39.0 "Trade Winds x2 (342)". The owner, 2026-12-07: "making sure all the values
            -- are correct and the same everywhere.")
            listed[#listed + 1] = guild.count > 1 and string.format("%s (%s, %d listings)", guild.name, QueryUtils.Gold(guild.each), guild.count)
                or string.format("%s (%s)", guild.name, QueryUtils.Gold(guild.each))
        else
            local why = ""
            if guild.soldAt then
                worthSaying = true
                why = " (sold " .. QueryUtils.Ago(now - guild.soldAt) .. ")"
            elseif not guild.read then
                why = " (not read)"
            end
            missing[#missing + 1] = guild.name .. why
        end
    end
    if not worthSaying then
        return nil
    end
    local lines = {}
    if #listed > 0 then
        -- ("Listed:" is the scans' count of it, FinderUtils.ItemWords.)
        lines[#lines + 1] = "Your listings: " .. table.concat(listed, ", ")
    end
    if #missing > 0 then
        lines[#lines + 1] = "Not listed: " .. table.concat(missing, ", ")
    end
    return lines
end

GSL.ListedUtils = ListedUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ListedUtils")
end
