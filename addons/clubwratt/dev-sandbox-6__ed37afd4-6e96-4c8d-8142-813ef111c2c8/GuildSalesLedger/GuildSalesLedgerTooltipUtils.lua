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
    if not price then
        return "Fair Price: not known"
    end
    return TooltipUtils.PriceLine("Fair Price", price, stack)
end

---The one writer of a tooltip's price lines, Fair Price, Low Price and TSC Price: the price for one, then, where the
---tooltip is of several, what that many come to in brackets, the Fair Price line's form (gsl-ux; James, 2026-12-08
---about 00:40: "In our tooltips, where we say \"fair price,\" \"low price,\" and \"TSE price,\" I want those to all use a
---similar format to the fair price, where it has the stack value in parentheses (like what that would equate to as a
---stack)."; "TSE" is TSC). Through 0.50.1 Low Price had the cheapest listing's own count in its brackets ("500 (2)")
---and TSC Price no stack figure.
---@param head string "Fair Price", "Low Price", "TSC Price"
---@param each number the price for one
---@param stack integer|nil how many the tooltip is of; nil or 1: the one
---@param note string|nil what follows the figures (TscLine's mark: " (mismatch)")
---@return string "Low Price: 20K", "Low Price: 20K (80K)"
function TooltipUtils.PriceLine(head, each, stack, note)
    local text = head .. ": " .. Gold(QueryUtils.Gold(each))
    if stack and stack > 1 then
        text = text .. " (" .. Gold(QueryUtils.Gold(each * stack)) .. ")"
    end
    return text .. (note or "")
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
---From the lean-memory plan's P3 the figure may be the Ledger's own copy's, read with TSC Price Fetcher switched off
---(TscActions). The line does not say how old that copy is (gsl-ux2; James, 2026-12-08 about 02:20: "When I look at the
---tooltip for non-stack items, it's still showing parentheses and then 1 day (I guess the last time that TSC was
---ingested), but that shouldn't be there. It's not very relevant on a tooltip." and "Just remove that parentheses for
---how old the TSC data is."). Through 0.51.0 it did from a day on: "TSC Price: 12.3K (6 d)". The copy's age is said
---where the copy itself is described: the settings' TSC row and, past a week, an alert (TscActions: "taken 6 days ago", "TSC prices are 9 days old").
---@param figure number|nil
---@param aside string|nil (2026-12-06, sales-first part 2) where TSC's figure takes no part in the price: "generic", of
---any kind TSC's key cannot tell apart, or "apart", far from the item's own evidence. Either way the line shows TSC's
---figure as TSC reports it (the owner, 2026-12-07: "we want to see what others will see as the TSC price even if we know
---its wrong.") and says "(mismatch)" (the owner, 2026-12-07, of 0.49.0, whose tooltips show TSC's figure with no Fair
---Price beside it before the Market's first opening: "When we know it's a mismatched TSE price, you need to show that
---it's a mismatch (in parentheses)."; through 0.49.0 "(any kind)" for the first and no mark for the second). Only the
---first is marked (below): "TSC Price: 1.2K (mismatch)".
---@param stack integer|nil how many the tooltip is of: what they come to at TSC's figure follows it in brackets, as on
---the Fair Price line (PriceLine; gsl-ux, 2026-12-08), before the mark: "TSC Price: 1.2K (240K) (mismatch)"
---@return string|nil "TSC Price: 12.3K", "TSC Price: 12.3K (2.46M)", "TSC Price: 1.2K (mismatch)"
---The mark is for a figure that is not a price of this item: "generic", TSC's key (id and quality) cannot tell this item
---from others of its id (FinderUtils.TscGeneric: gear levels, a made potion's effects, a master writ's asks). A figure
---of this very item far from its sales ("apart") is a disagreement, and carries none; the price rule still sets it aside
---(FinderUtils.TscPart, unchanged). (gsl-ux2; James, 2026-12-08 about 02:45: "I'm seeing a mismatch on items that
---shouldn't be mismatched, like Scrib Jelly or probably the one from my logs, like the Style page. I believe that TSC
---would have a direct price for those, so it should match up with TSC. I'm not sure why the tooltip says that there are
---mismatches there." His style page, console.log 0.51.0 run, "explain 212472:124:1:0": TSC 5,390 against the median of
---its three sales, 1,000: "apart", and through 0.51.0 marked "(mismatch)".)
TooltipUtils.MISMATCH = "generic"
function TooltipUtils.TscLine(figure, aside, stack)
    if not figure then
        return nil
    end
    return TooltipUtils.PriceLine("TSC Price", figure, stack, aside == TooltipUtils.MISMATCH and " (mismatch)" or nil)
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
---@param aside string|nil TooltipUtils.MISMATCH where TSC's figure is no price of this item (a companion's piece's Item Avg,
---Tooltip.TscShown): the line says "(mismatch)" in place of how the guilds' average stands against it (gsl-tsc)
---@return string
function TooltipUtils.ItemDetails(totals, item, now, tscAverage, aside)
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
        -- (gsl-ux review N1: by the one writer of the price lines, PriceLine; of one item, its brackets the comparison.)
        local note = aside == TooltipUtils.MISMATCH and " (mismatch)" or (" (" .. (TooltipUtils.AgainstTsc(average, tscAverage) or "") .. ")")
        lines[#lines + 1] = TooltipUtils.PriceLine("TSC Price", tscAverage, nil, note)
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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("TooltipUtils")
end
