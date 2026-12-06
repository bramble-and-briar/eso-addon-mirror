-- ShoppingListSearchUtils.lua: what one entry's search found, and the summary of a whole list's
-- search, as plain data and text. No game calls here but item names and number formatting.
local SL = ShoppingList
local SearchUtils = {}

---A fresh tally for one entry's search.
---@param entry table the list's entry: itemLink, key, maxPrice, note
---@return table tally
function SearchUtils.NewTally(entry)
    return { entry = entry, wanted = 0, pages = 0, listings = 0, cheapest = nil, cheapestSeller = nil, cheapestStack = nil, tries = 0, asks = 0, askedMs = nil }
end

---The name an item is listed under at a trader, in lower case: every listing a name search
---finds carries the name searched for.
---@param itemLink string
---@return string
function SearchUtils.TraderName(itemLink)
    return string.lower(GetItemLinkTradingHouseItemSearchName(itemLink) or "")
end

---Count one listing of a page into the tally, when it is the entry's item. A name search also
---finds other items of the same name (another quality, another furnishing): those are skipped.
---@param tally table
---@param listingKey string|nil the listing's entry key (StoreUtils.KeyOf of its link)
---@param price integer the listing's whole price
---@param stack integer how many the listing holds
---@param seller string
function SearchUtils.Count(tally, listingKey, price, stack, seller)
    if listingKey ~= tally.entry.key or not stack or stack <= 0 or not price then
        return
    end
    tally.listings = tally.listings + 1
    local each = price / stack
    if not tally.cheapest or each < tally.cheapest then
        tally.cheapest, tally.cheapestSeller, tally.cheapestStack = each, seller, stack
    end
end

---What EntrySearched carries for one entry (README.md, "Callbacks").
---@param tally table
---@param status string "searched", "no name" or "failed"
---@param allPagesSeen boolean
---@param context table { listId, guildId, guildName }
---@return table info
function SearchUtils.EntryInfo(tally, status, allPagesSeen, context)
    local maxPrice = tally.entry.maxPrice
    return {
        listId = context.listId,
        guildId = context.guildId,
        guildName = context.guildName,
        itemLink = tally.entry.itemLink,
        note = tally.entry.note,
        status = status,
        allPagesSeen = allPagesSeen == true,
        -- Always true in 0.1: every filter but the item's name is cleared before each search.
        nameOnly = true,
        pages = tally.pages,
        listings = tally.listings,
        cheapest = tally.cheapest,
        cheapestSeller = tally.cheapestSeller,
        cheapestStack = tally.cheapestStack,
        maxPrice = maxPrice,
        atOrUnderMax = maxPrice ~= nil and tally.cheapest ~= nil and tally.cheapest <= maxPrice,
    }
end

---Gold for one, as the summary writes it: whole numbers with thousands separators, else two places.
---@param amount number
---@return string
function SearchUtils.Gold(amount)
    if amount == math.floor(amount) then
        return ZO_CommaDelimitNumber(amount)
    end
    return (string.format("%.2f", amount):gsub("0$", ""))
end

---The item's name for the player.
---@param itemLink string
---@return string
local function NameOf(itemLink)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))
end

---One line of the summary for one entry.
---@param info table EntryInfo
---@return string
function SearchUtils.EntryLine(info)
    local name = NameOf(info.itemLink)
    if info.status == "no name" then
        return SL.Fmt("%s: cannot be searched by name", name)
    end
    local partial = info.allPagesSeen and "" or " (not every page was read)"
    if info.listings == 0 then
        if info.status == "failed" then
            return SL.Fmt("%s: the trader did not answer", name)
        end
        return SL.Fmt("%s: none here%s", name, partial)
    end
    local priceNote = ""
    if info.maxPrice then
        priceNote = info.atOrUnderMax and SL.Fmt(", at or under your %s", SearchUtils.Gold(info.maxPrice)) or SL.Fmt(", over your %s", SearchUtils.Gold(info.maxPrice))
    end
    return SL.Fmt("%s: %d listed, cheapest %s for one%s%s", name, info.listings, SearchUtils.Gold(info.cheapest), priceNote, partial)
end

---The summary SearchFinished carries and the dialog shows (README.md, "Callbacks").
---@param results table[] EntryInfo of each entry searched, in order
---@param context table { listId, guildId, guildName, total }
---@param stopReason string|nil why the search stopped early; nil when it ran to the end
---@return table summary
function SearchUtils.Summarize(results, context, stopReason)
    local found, atOrUnder = 0, 0
    local lines = {}
    for _, info in ipairs(results) do
        if info.listings > 0 then
            found = found + 1
        end
        if info.atOrUnderMax then
            atOrUnder = atOrUnder + 1
        end
        lines[#lines + 1] = SearchUtils.EntryLine(info)
    end
    local head = SL.Fmt("%s: %d of %d found", tostring(context.guildName or "this trader"), found, context.total or #results)
    if atOrUnder > 0 then
        head = head .. SL.Fmt(", %d at or under your price", atOrUnder)
    end
    if stopReason then
        head = head .. SL.Fmt(" (stopped: %s)", stopReason)
    end
    table.insert(lines, 1, head .. ".")
    return {
        listId = context.listId,
        guildId = context.guildId,
        guildName = context.guildName,
        entries = results,
        found = found,
        atOrUnderMax = atOrUnder,
        stopped = stopReason ~= nil,
        stopReason = stopReason,
        lines = lines,
        text = table.concat(lines, "\n"),
    }
end

SL.SearchUtils = SearchUtils
