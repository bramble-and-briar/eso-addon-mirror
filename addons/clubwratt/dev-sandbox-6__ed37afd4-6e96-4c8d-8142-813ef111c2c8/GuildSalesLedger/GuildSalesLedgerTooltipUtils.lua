-- GuildSalesLedgerTooltipUtils.lua: the ledger's words about an item or a sale (pure).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils

local TooltipUtils = {}

local GOLD = "|cDBC14D"   -- the gold TSC Price Fetcher writes its prices in
local OFF = "|r"

local function Gold(text)
    return GOLD .. text .. OFF
end

---How many a tooltip is of, read off the title the game hands its title's writer: the game puts
---the count after the name as " (200)" where it is more than one (SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY,
---"<<t:1>><<2[// ($d)]>>" in every language of the client; itemtooltips.lua:1859-1863), and the
---bare name for one alone.
---@param title string|nil
---@return integer|nil count nil where the title says none
function TooltipUtils.TitleCount(title)
    if type(title) ~= "string" then
        return nil
    end
    local digits = string.match(title, " %(([%d%.,' ]+)%)$")
    local count = digits and tonumber((string.gsub(digits, "%D", ""))) or nil
    return count and count > 1 and count or nil
end

---What an item goes for, as a tooltip's line: the one figure deals are judged by and a listing
---falls back on, the lower of TSC's average and the guilds'.
---Where the tooltip is of several (a stack in a bag, a listing of 200), what that many go for
---follows in brackets (0.30.0; the user, 2026-12-06: "The fair price should be at the very top and
---should show the corresponding stack price for whatever the quantity of the item is (in
---parenthesis)").
---@param price number|nil
---@param stack integer|nil how many the tooltip is of; nil or 1: the one
---@return string "Fair Price: 867", "Fair Price: 867 (173,400)"
function TooltipUtils.FairLine(price, stack)
    if price and stack and stack > 1 then
        return string.format("Fair Price: %s (%s)", Gold(QueryUtils.Each(price)), Gold(QueryUtils.Number(math.floor(price * stack + 0.5))))
    end
    return "Fair Price: " .. (price and Gold(QueryUtils.Each(price)) or "not known")
end

---@param average number the ledger's average for one
---@param tscAverage number|nil TSC Price Fetcher's
---@return string|nil "4% above TSC", "level with TSC"; nil without a TSC price
function TooltipUtils.AgainstTsc(average, tscAverage)
    if type(tscAverage) ~= "number" or tscAverage <= 0 or average <= 0 then
        return nil
    end
    local percent = math.floor((average - tscAverage) / tscAverage * 100 + 0.5)
    if percent == 0 then
        return "level with TSC"
    end
    return string.format("%d%% %s TSC", math.abs(percent), percent > 0 and "above" or "below")
end

---@param days integer 0 for everything held
---@return string "Sales 24h", "Sales 7d", "Sales all kept"
local function SalesLabel(days)
    if days <= 0 then
        return "Sales all kept"
    elseif days == 1 then
        return "Sales 24h"
    end
    return string.format("Sales %dd", days)
end

---The guilds' sales of an item, as the lines of its tooltip (the user's layout, 2026-12-05):
---  Sales Latest: 3 h ago
---  Sales 7d: 2,340 sold, 571 avg
---  Sales 30d: 9,800 sold, 590 avg
---The first stretch (the Days counted) and the next (30 days) always have their line, "none"
---where they hold no sale, so the lines stand in the same place on every item; a stretch wider
---than that has one only where it holds more than the line above. (While the totals are read
---again the wider stretches are not in hand, and the first line stands alone for those seconds.)
---@param figures GuildSalesLedgerFigures|nil the item's (QueryUtils.Figures)
---@param now integer seconds since 1970
---@param days integer the first stretch (the Days counted)
---@return string[]|nil lines nil where the ledger never saw the item sold
function TooltipUtils.Lines(figures, now, days)
    if not figures or not figures.last then
        return nil
    end
    local lines = { "Sales Latest: " .. QueryUtils.Ago(now - figures.last) }
    local shown = 0
    local function Row(stretch, units, gold, always)
        if units <= shown and not always then
            return
        end
        if units > 0 then
            lines[#lines + 1] = string.format("%s: %s sold, %s avg", SalesLabel(stretch), Gold(QueryUtils.Number(units)), Gold(QueryUtils.Each(gold / units)))
        else
            lines[#lines + 1] = SalesLabel(stretch) .. ": none"
        end
        shown = math.max(shown, units)
    end
    Row(days, figures.units or 0, figures.gold or 0, true)
    for index, window in ipairs(figures.wide or {}) do
        Row(window.days, window.units, window.gold, index == 1)
    end
    return lines
end

TooltipUtils.CARD_LISTINGS = 8      -- listings an item's card names, the cheapest first

---One listing as a row of an item's card: what one costs, where, and how old the scan is.
---@param listing table { price, stack, where: string, at: integer, own: boolean|nil, deal: boolean|nil, margin: integer|nil }
---@param now integer
---@return string
function TooltipUtils.CardRow(listing, now)
    local each = listing.price / math.max(1, listing.stack)
    return string.format("%s%s  %s  %s%s", Gold(QueryUtils.Each(each)), listing.stack > 1 and (" x" .. QueryUtils.Number(listing.stack)) or "", tostring(listing.where),
        (string.gsub(QueryUtils.Ago(math.max(0, now - (listing.at or now))), " ago$", "")),
        listing.own and "  (yours)" or (listing.deal and listing.margin) and ("  " .. GSL.DealsUtils.Signed(listing.margin)) or "")
end

---An item's card: all the add-on knows of one item, as the lines of a dialog. The same card
---wherever it is asked for (a trader's row, a row of the ledger's own tables).
---@param info table { here: string[]|nil (the trader's row it was asked from), goesFor: string|nil, tier: integer, scans: integer (scans kept),
---  item: { traders, lo, median, deals }|nil (FinderUtils.JudgeListed's), total: integer (its listings over every scan),
---  listings: { price, stack, where: string, at: integer (when its scan was made), own: boolean|nil, deal: boolean|nil, margin: integer|nil }[],
---  sales: string[]|nil (the ledger's lines), now: integer }
---@return string[]
function TooltipUtils.CardLines(info)
    local lines = {}
    for _, line in ipairs(info.here or {}) do
        lines[#lines + 1] = line
    end
    lines[#lines + 1] = info.goesFor or "Fair Price: not known (no TSC average, and your guilds sold it fewer than 3 times)"
    lines[#lines + 1] = "Sells: " .. GSL.DealsUtils.TIER_WORDS[info.tier or 0]
    lines[#lines + 1] = ""
    if (info.scans or 0) == 0 then
        lines[#lines + 1] = "In your scans: no trader scan is kept"
    elseif (info.total or 0) == 0 or not info.item then
        lines[#lines + 1] = string.format("In your scans: none listed at the %d trader(s) scanned", info.scans)
    else
        local item = info.item
        lines[#lines + 1] = string.format("In your scans: %s listed at %d of %d trader(s)%s", QueryUtils.Number(info.total), item.traders, info.scans,
            item.lo and string.format(", from %s", Gold(QueryUtils.Each(item.lo))) or "")   -- no median: the card reads the cheapest few only
        for index, listing in ipairs(info.listings or {}) do
            if index > TooltipUtils.CARD_LISTINGS then
                break
            end
            local each = listing.price / math.max(1, listing.stack)
            lines[#lines + 1] = string.format("%s%s at %s, %s%s", Gold(QueryUtils.Each(each)), listing.stack > 1 and (" x" .. QueryUtils.Number(listing.stack)) or "", tostring(listing.where),
                QueryUtils.Ago(math.max(0, info.now - (listing.at or info.now))),
                listing.own and " (yours)" or (listing.deal and listing.margin) and string.format(" (deal, %s)", GSL.DealsUtils.Signed(listing.margin)) or "")
        end
        if info.total > math.min(#(info.listings or {}), TooltipUtils.CARD_LISTINGS) then
            lines[#lines + 1] = string.format("and %s more, dearer", QueryUtils.Number(info.total - math.min(#(info.listings or {}), TooltipUtils.CARD_LISTINGS)))
        end
    end
    lines[#lines + 1] = ""
    if info.sales and #info.sales > 0 then
        for _, line in ipairs(info.sales) do
            lines[#lines + 1] = line
        end
    else
        lines[#lines + 1] = "Sales: none on record"
    end
    return lines
end

---What the ledger screen says beside an item row.
---@param totals GuildSalesLedgerTotals over the screen's stretch
---@param item integer
---@param now integer
---@param tscAverage number|nil
---@return string
function TooltipUtils.ItemDetails(totals, item, now, tscAverage)
    local count, units, gold = totals.count[item] or 0, totals.units[item] or 0, totals.gold[item] or 0
    local average = QueryUtils.Average(totals, item)
    local lines = {
        "Sales: " .. Gold(QueryUtils.Number(count)),
        "Units sold: " .. Gold(QueryUtils.Number(units)),
        "Gold paid: " .. Gold(QueryUtils.Number(gold)),
        "Average for one: " .. Gold(QueryUtils.Each(average)),
        "Lowest for one: " .. Gold(QueryUtils.Each(totals.lo[item] or 0)),
        "Highest for one: " .. Gold(QueryUtils.Each(totals.hi[item] or 0)),
    }
    if units > 0 and count > 0 then
        lines[#lines + 1] = "Average stack: " .. Gold(QueryUtils.Each(units / count))
    end
    local last = totals.last[item]
    if last then
        lines[#lines + 1] = string.format("Last sold: %s at %s", QueryUtils.Ago(now - last), Gold(QueryUtils.Each(totals.lastUnit[item] or 0)))
    end
    if type(tscAverage) == "number" and tscAverage > 0 then
        lines[#lines + 1] = string.format("TSC average: %s (%s)", Gold(QueryUtils.Each(tscAverage)), TooltipUtils.AgainstTsc(average, tscAverage) or "")
    end
    return table.concat(lines, "\n")
end

---What the ledger screen says beside a sale row.
---@param sale GuildSalesLedgerSale
---@param guildName string
---@param now integer
---@return string
function TooltipUtils.SaleDetails(sale, guildName, now)
    local quantity, price, time = sale[2], sale[3], sale[4]
    local lines = {
        "Quantity: " .. Gold(QueryUtils.Number(quantity)),
        "Price: " .. Gold(QueryUtils.Number(price)),
        "For one: " .. Gold(QueryUtils.Each(price / math.max(1, quantity))),
        "Sold: " .. QueryUtils.Ago(now - time),
        "Guild: " .. tostring(guildName),
    }
    if sale[5] == 1 then
        lines[#lines + 1] = "Your sale"
    end
    return table.concat(lines, "\n")
end

GSL.TooltipUtils = TooltipUtils
