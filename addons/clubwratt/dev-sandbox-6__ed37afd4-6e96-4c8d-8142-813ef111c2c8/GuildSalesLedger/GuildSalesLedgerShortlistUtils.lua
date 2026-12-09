-- GuildSalesLedgerShortlistUtils.lua: pure parts of the shortlist (ShortlistActions): the list of
-- listings marked to buy later, as plain small tables in the saved variables, and its words.
--
-- One marked listing: { key (the item), name, trader (the guild's id whose trader holds it),
-- guild (that guild's name, as the scan had it), each (its price for one), stack, at (when
-- marked) }. One a item: marking another listing of an item takes the place of the one marked.
local GSL = GuildSalesLedger

local ShortlistUtils = {}

-- How many listings the shortlist holds: generous for a list read by a person, small in the saved
-- variables (about a hundred bytes each). One more marked, and the oldest goes.
ShortlistUtils.MAX = 50
-- Before a marked row's name in the Market, in the deals' gold.
ShortlistUtils.MARK = "|cFFD24A*|r "

---@param list table[] the marked listings
---@param key string the item
---@return integer|nil index of the item's marked listing
function ShortlistUtils.IndexOf(list, key)
    for index = 1, #list do
        if list[index].key == key then
            return index
        end
    end
    return nil
end

---@param entry table a marked listing
---@param traderId integer|nil
---@param each number|nil
---@param stack integer|nil
---@return boolean it is that listing: of that trader, at that price for one and that stack
function ShortlistUtils.IsListing(entry, traderId, each, stack)
    return entry.trader == traderId and entry.stack == stack and type(each) == "number" and math.abs(entry.each - each) < 0.005
end

---Mark a listing: the item's earlier mark goes, and the oldest where the list is full.
---@param list table[]
---@param entry table
---@param max integer
---@return integer dropped how many were let go to make room (not the item's own earlier mark)
function ShortlistUtils.Add(list, entry, max)
    local had = ShortlistUtils.IndexOf(list, entry.key)
    if had then
        table.remove(list, had)
    end
    local dropped = 0
    while #list >= max do
        table.remove(list, 1)
        dropped = dropped + 1
    end
    list[#list + 1] = entry
    return dropped
end

---@param list table[]
---@param traderId integer
---@param tried table|nil entries to pass over
---@return integer count of the listings marked at that trader (not passed over)
---@return table|nil first of them
function ShortlistUtils.At(list, traderId, tried)
    local count, first = 0, nil
    for index = 1, #list do
        local entry = list[index]
        if entry.trader == traderId and not (tried and tried[entry]) then
            count = count + 1
            first = first or entry
        end
    end
    return count, first
end

---@param entry table
---@return string "Rosin at 450 (200)" (HandoffUtils.ListingWords)
function ShortlistUtils.Words(entry)
    return GSL.HandoffUtils.ListingWords(entry.name, entry.stack, entry.each)
end

---A marked listing as a line of the shortlist's dialog.
---@param entry table
---@param place string the trader as the add-on names it now: "Mournhold - Kiosk Kings", or the guild's name alone
---@param now integer
---@return string
function ShortlistUtils.Line(entry, place, now)
    -- (QueryUtils.Ago says "ago" itself: through 0.39.0 this line added a second, "marked 2 h ago ago", "marked just now ago". gsl-same, 2026-12-07.)
    return string.format("%s; at %s; marked %s", ShortlistUtils.Words(entry), tostring(place), GSL.QueryUtils.Ago(math.max(0, now - (tonumber(entry.at) or now))))
end

GSL.ShortlistUtils = ShortlistUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ShortlistUtils")
end
