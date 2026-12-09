-- GuildSalesLedgerHandoffUtils.lua: pure parts of the handoff from a row of the Market to a
-- trader's own listing (HandoffActions): which listing of a page is the one looked for, and the
-- words said of it.
local GSL = GuildSalesLedger

local HandoffUtils = {}

-- A price for one is a stack's price over its count: two that differ by less than this are one price.
HandoffUtils.EACH_SLACK = 0.005

---Whether a listing of a trader's page is the one looked for: the same item, the same stack, the
---same price for one, and the same seller where the one looked for names one.
---@param key string|nil the page's listing: its item's key
---@param price number|nil its price for the stack
---@param stack number|nil
---@param seller string|nil
---@param wantKey string the one looked for
---@param wantEach number its price for one
---@param wantStack number
---@param wantSeller string|nil nil or "": not known
---@return boolean
function HandoffUtils.Same(key, price, stack, seller, wantKey, wantEach, wantStack, wantSeller)
    price, stack = tonumber(price), tonumber(stack)
    if key == nil or key ~= wantKey or not price or not stack or stack < 1 or stack ~= wantStack then
        return false
    end
    if math.abs(price / stack - wantEach) >= HandoffUtils.EACH_SLACK then
        return false
    end
    return wantSeller == nil or wantSeller == "" or seller == wantSeller
end

---A listing in words, for an alert, a line of the shortlist's dialog and the log: its stack by the one notation, the
---price for one then the count in brackets (QueryUtils.Stack), its gold by the one formatter (QueryUtils.Gold).
---(gsl-same, 2026-12-07; the owner, 2026-12-07: "there should be a focus on consistency: pretty much looking for where
---values surface in different places, making sure all the values are correct and the same everywhere." Through 0.39.0
---"Rosin x200 at 450 each", "Vase x2 at 4,000 each": a third way to write a stack, and commas where the tables have K.)
---@param name string the item
---@param stack number
---@param each number its price for one
---@return string "Rosin at 450 (200)", "Bed at 12.3K"
function HandoffUtils.ListingWords(name, stack, each)
    local QueryUtils = GSL.QueryUtils
    return tostring(name) .. " at " .. QueryUtils.Stack(QueryUtils.Gold(each), stack)
end

GSL.HandoffUtils = HandoffUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("HandoffUtils")
end
