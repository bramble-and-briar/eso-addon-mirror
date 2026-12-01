-- ErrorCatcherStoreUtils.lua: the calls made at a merchant, counted and worded (pure)
local StoreUtils = {}

-- The calls that sell: two add-ons making them in one visit sell the same things twice over.
local SELL_CALLS = { SellInventoryItem = true, SellAllJunk = true, LaunderItem = true }
local GAME = "the game"
StoreUtils.GAME = GAME
-- What a call past the cap of callers read is counted under.
StoreUtils.NOT_READ = "(caller not read)"

---@class ErrorCatcherStoreCall One call and who made it, counted
---@field name string
---@field caller string An add-on, or "the game"
---@field count number

---Count one call.
---@param calls ErrorCatcherStoreCall[] In the order first made
---@param name string
---@param caller string
function StoreUtils.Add(calls, name, caller)
    for _, call in ipairs(calls) do
        if call.name == name and call.caller == caller then
            call.count = call.count + 1
            return
        end
    end
    calls[#calls + 1] = { name = name, caller = caller, count = 1 }
end

---The calls as words.
---@param calls ErrorCatcherStoreCall[]
---@return string
function StoreUtils.Words(calls)
    if #calls == 0 then
        return "no sell, buy or repair call"
    end
    local parts = {}
    for index, call in ipairs(calls) do
        parts[index] = string.format("%s x%d by %s", call.name, call.count, call.caller)
    end
    return table.concat(parts, ", ")
end

---The add-ons that made a selling call, in the order first seen.
---@param calls ErrorCatcherStoreCall[]
---@return string[]
function StoreUtils.Sellers(calls)
    local sellers, seen = {}, {}
    for _, call in ipairs(calls) do
        if SELL_CALLS[call.name] and call.caller ~= GAME and call.caller ~= StoreUtils.NOT_READ and not seen[call.caller] then
            seen[call.caller] = true
            sellers[#sellers + 1] = call.caller
        end
    end
    return sellers
end

---What a line about a visit ends in when more than one add-on sold; "" otherwise.
---@param calls ErrorCatcherStoreCall[]
---@return string
function StoreUtils.SellersNote(calls)
    local sellers = StoreUtils.Sellers(calls)
    if #sellers < 2 then
        return ""
    end
    return " | SOLD BY MORE THAN ONE ADD-ON: " .. table.concat(sellers, ", ")
end

ErrorCatcher.StoreUtils = StoreUtils
