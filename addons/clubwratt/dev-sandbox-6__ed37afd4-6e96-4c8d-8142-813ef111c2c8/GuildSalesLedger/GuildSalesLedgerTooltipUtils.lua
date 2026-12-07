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
---Its figures by the one formatter of gold (QueryUtils.Gold; 2026-12-06, part D; the user,
---2026-12-06: "All the numbers should use the K symbol or the M symbol rather than having comma
---000 or whatever"). Through part C: "Fair Price: 867 (173,400)".
---@return string "Fair Price: 867", "Fair Price: 867 (173K)"
function TooltipUtils.FairLine(price, stack)
    if price and stack and stack > 1 then
        return string.format("Fair Price: %s (%s)", Gold(QueryUtils.Gold(price)), Gold(QueryUtils.Gold(price * stack)))
    end
    return "Fair Price: " .. (price and Gold(QueryUtils.Gold(price)) or "not known")
end

---How sure the Fair Price is, as a mark to put right after it: the confidence figure in the Market's
---Confidence column's form and colour (extras, 2026-12-07; the owner, 2026-12-07, of the offer "a short mark
---beside Fair Price when its confidence is low, since the confidence column leaves the Listings page": "Yeah,
---that's a good idea: to put the confidence score near the fair price. You should color-code it too." And the
---same night: "I think that confidence score could help a little bit on the tooltips. It just matters when
---you're looking for a deal."). So the figure always, not only where low: the column's check mark (its
---header, TableUtils.CONF_HEADER) then the whole figure with no "%", in the colour the column paints that
---figure (TableUtils.CONF_ACCENT by FinderUtils.ConfidenceBand: under 40 white, 40 to 69 green, 70 to 89
---blue, 90 and over purple; the owner, 2026-12-06: "White is a good default"). Read off the table's own
---constants, so the two never part ways; no red (the owner: "don't overuse red").
---@param figure integer|nil the confidence figure (Tooltip.Confidence); nil: none
---@return string " <check mark>36" (the mark as texture markup), " |c2EC40D<check mark>52|r"; "" where there is no figure
function TooltipUtils.ConfMark(figure)
    if not figure then
        return ""
    end
    local TableUtils = GSL.TableUtils
    local mark = TableUtils.CONF_HEADER .. string.format("%d", figure)
    local accent = TableUtils.CONF_ACCENT[GSL.FinderUtils.ConfidenceBand(figure)]
    return " " .. (accent and TableUtils.Paint(mark, TableUtils.ACCENT_COLOR[accent]) or mark)
end

---A listing at a trader against the item's Fair Price, as a line of its tooltip (extras, 2026-12-07; the
---owner, 2026-12-07, of the offer "on a listing at a trader only, how far its price stands under or over Fair
---Price": "Feel free to also show how far its price is under or over the fair price."): the listing's price
---(the stack's, as the Price line beside a row of Listings has it) and how far its price for one stands from
---the Fair Price for one, a whole percent (the Market's % column's form: QueryUtils.Number and "%"). Under in
---the deals' gold, as every gold figure of a tooltip; over plain, in no colour (the owner, 2026-12-06: "feel
---free to use red if something is probably not a good idea, but don't overuse red. White is a good default.").
---@param price number|nil the listing's price, its whole stack
---@param stack integer|nil how many it is of
---@param fair number|nil the Fair Price for one
---@return string|nil "Price: 3.84K, 20% under Fair Price", "Price: 3K, 25% over Fair Price", "Price: 2.4K, at Fair Price"; nil without both figures
function TooltipUtils.AgainstFairLine(price, stack, fair)
    if not (price and price > 0 and fair and fair > 0) then
        return nil
    end
    local each = price / math.max(1, stack or 1)
    local percent = math.floor(math.abs(each - fair) / fair * 100 + 0.5)
    local head = "Price: " .. Gold(QueryUtils.Gold(price))
    if percent == 0 then
        return head .. ", at Fair Price"
    elseif each < fair then
        return string.format("%s, %s under Fair Price", head, Gold(QueryUtils.Number(percent) .. "%"))
    end
    return string.format("%s, %s%% over Fair Price", head, QueryUtils.Number(percent))
end

---The line of TSC Price Fetcher's figure for an item, right under the Price line of the ledger's
---lines (2026-12-06, part H; the user, 2026-12-06: "I think we will want to display the TSE price on
---items, just so that we know what other players are likely seeing when they view an item. I don't
---know if that's part of our price calculations. It probably is, if it exists. I think we do want to
---display it, probably right below price, so it's like fair price, low price, and then TSC price."
---"TSE" is TSC). The figure is the one TSC's own tooltip leads with (Tooltip.TscShown), its gold by
---the one formatter like its neighbours. None where there is no figure: never "TSC Price: none".
---Headed "TSC Price:" (2026-12-06, part E; the user, 2026-12-06: "yea I know we removed their
---tooltips but do want to say TSC price"), as Fair Price and Price beside it are. Through part H it
---read "TSC: 12.3K".
---From the lean-memory plan's P3 the figure may be the Ledger's own copy's, read with TSC Price
---Fetcher switched off (TscActions), so the line says how old the data is from a day on: "TSC
---Price: 12.3K (6 d)". The age is the days since the copy was taken, with TSC off; with TSC on there is
---none (the owner, 2026-12-07 01:34: "All the TSC price tooltips say (348 d) btw": TSC's referenceDate,
---read through 0.37.1 as the date of its data, is a number its author does not change: TscActions, LiveDate).
---@param figure number|nil
---@param ageDays integer|nil days since the Ledger's copy of TSC's figures was taken; nil with TSC on
---@param aside string|nil (2026-12-06, sales-first part 2) where TSC's figure takes no part in the price: "generic", of
---any kind TSC's key cannot tell apart, says "any kind"; "apart", far from the item's own evidence, "differs".
---Both in one pair of brackets after the figure, the age first (the merge of 0.35.0 into sales-first):
---"TSC Price: 13K (6 d)", "TSC Price: 1.2K (any kind)", "TSC Price: 1.2K (6 d, any kind)", "TSC Price: 54K (6 d, differs)".
---@return string|nil "TSC Price: 12.3K", "TSC Price: 12.3K (6 d)"
function TooltipUtils.TscLine(figure, ageDays, aside)
    if not figure then
        return nil
    end
    local age = GSL.TscUtils and GSL.TscUtils.AgeText(ageDays) or nil
    local mark = aside == "generic" and "any kind" or aside == "apart" and "differs" or nil
    local note = (age and mark) and (" (" .. age .. ", " .. mark .. ")") or (age or mark) and (" (" .. (age or mark) .. ")") or ""
    return "TSC Price: " .. Gold(QueryUtils.Gold(figure)) .. note
end

---@param average number the ledger's average for one
---@param tscAverage number|nil TSC Price Fetcher's
---@return string|nil "4% over TSC", "level with TSC"; nil without a TSC price
function TooltipUtils.AgainstTsc(average, tscAverage)
    if type(tscAverage) ~= "number" or tscAverage <= 0 or average <= 0 then
        return nil
    end
    local percent = math.floor((average - tscAverage) / tscAverage * 100 + 0.5)
    if percent == 0 then
        return "level with TSC"
    end
    return string.format("%d%% %s TSC", math.abs(percent), percent > 0 and "over" or "under")      -- (gsl-close, 2026-12-07: the one pair of words, QueryUtils.Against's; "above", "below" through 0.40.0)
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
            -- (Its average by the one formatter of gold, 2026-12-06, part D; the count as it was.)
            lines[#lines + 1] = string.format("%s: %s sold, %s avg", SalesLabel(stretch), Gold(QueryUtils.Number(units)), Gold(QueryUtils.Gold(gold / units)))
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

---How often an item sells, as the one line of its tooltip that took the place of the guilds' three
---(2026-12-06, part D; the user, 2026-12-06: "It would also be nice if the tooltip has that sells
---data. Instead of "sales latest," "sales 7-day," "sales 30-day," just say how often it sells in one
---line."): the Market's Sells column's word for the same pace (DealsUtils.PaceWord), in the deals' gold
---only where the pace is a day or faster (DealsUtils.PaceText; the user, 2026-12-06 19:00: "The pace
---cadence should be only highlighted if it's day, hour, or minute."; until then plain whatever the pace).
---@param tier integer|nil DealsUtils.Tier's
---@return string "Sells: week", "Sells: not known", "Sells: |cFFD640day|r"
function TooltipUtils.SellsLine(tier)
    return "Sells: " .. GSL.DealsUtils.PaceText(tier, GSL.DealsUtils.PaceWord(tier))
end

TooltipUtils.CARD_LISTINGS = 8      -- listings an item's card names, the cheapest first

---One listing as a row of an item's card: what one costs, where, and how old the scan is.
---@param listing table { price, stack, where: string, at: integer, own: boolean|nil, deal: boolean|nil, margin: integer|nil }
---@param now integer
---@return string
function TooltipUtils.CardRow(listing, now)
    local each = listing.price / math.max(1, listing.stack)
    return string.format("%s%s  %s  %s%s", Gold(QueryUtils.Gold(each)), listing.stack > 1 and (" x" .. QueryUtils.Number(listing.stack)) or "", tostring(listing.where),
        (string.gsub(QueryUtils.Ago(math.max(0, now - (listing.at or now))), " ago$", "")),
        listing.own and "  (yours)" or (listing.deal and listing.margin) and ("  " .. QueryUtils.SignedGold(listing.margin)) or "")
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
            item.lo and string.format(", from %s", Gold(QueryUtils.Gold(item.lo))) or "")   -- no median: the card reads the cheapest few only
        for index, listing in ipairs(info.listings or {}) do
            if index > TooltipUtils.CARD_LISTINGS then
                break
            end
            local each = listing.price / math.max(1, listing.stack)
            lines[#lines + 1] = string.format("%s%s at %s, %s%s", Gold(QueryUtils.Gold(each)), listing.stack > 1 and (" x" .. QueryUtils.Number(listing.stack)) or "", tostring(listing.where),
                QueryUtils.Ago(math.max(0, info.now - (listing.at or info.now))),
                listing.own and " (yours)" or (listing.deal and listing.margin) and string.format(" (deal, %s)", QueryUtils.SignedGold(listing.margin)) or "")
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
        "Gold paid: " .. Gold(QueryUtils.Gold(gold)),
        "Average for one: " .. Gold(QueryUtils.Gold(average)),
        "Lowest for one: " .. Gold(QueryUtils.Gold(totals.lo[item] or 0)),
        "Highest for one: " .. Gold(QueryUtils.Gold(totals.hi[item] or 0)),
    }
    if units > 0 and count > 0 then
        lines[#lines + 1] = "Average stack: " .. Gold(QueryUtils.Each(units / count))
    end
    local last = totals.last[item]
    if last then
        lines[#lines + 1] = string.format("Last sold: %s at %s", QueryUtils.Ago(now - last), Gold(QueryUtils.Gold(totals.lastUnit[item] or 0)))
    end
    if type(tscAverage) == "number" and tscAverage > 0 then
        -- (Headed "TSC Price" like every line of TSC's figure: flowmkt, 2026-12-07, the values audit's V4; "TSC average" through 0.39.0.)
        lines[#lines + 1] = string.format("TSC Price: %s (%s)", Gold(QueryUtils.Gold(tscAverage)), TooltipUtils.AgainstTsc(average, tscAverage) or "")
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
        "Price: " .. Gold(QueryUtils.Gold(price)),
        "For one: " .. Gold(QueryUtils.Gold(price / math.max(1, quantity))),
        "Sold: " .. QueryUtils.Ago(now - time),
        "Guild: " .. tostring(guildName),
    }
    if sale[5] == 1 then
        lines[#lines + 1] = "Your sale"
    end
    return table.concat(lines, "\n")
end

GSL.TooltipUtils = TooltipUtils
