-- GuildSalesLedgerTypes.lua: central type definitions (annotations only; no runtime code).

---What is saved: the settings a player has, and under `worlds` the ledger itself, one per megaserver.
---A setting that is fixed (GSL.Fixed, GuildSalesLedger.lua) has no field here: a key of one saved
---through 0.37.3 stays in the saved data and is read by nothing.
---@class GuildSalesLedgerSavedVars
---@field previewAtTrader boolean    Preview on a row of the Market table inside a trader's screen: the game's 3D preview in the trader's own scene
---@field listQuick boolean     a listing begins at the Quick Sell; off: at the Fair Price (set by the Create Listing screen's third button)
---(The seven keys of fixed settings that stood here, tooltip, tooltipDays, wideScreen, oldViews, scanMarket, log and
---debug, are read by nothing and have no field: GSL.Fixed has the values. gsl-close, 2026-12-07.)
---@field browse GuildSalesLedgerBrowseOptions|nil what the screen was last set to
---@field worlds table<string, GuildSalesLedgerWorld>|nil

---One megaserver's ledger.
---@class GuildSalesLedgerWorld
---@field items string[]  every distinct item sold, as "id:subtype:level:instance;quality;name" (the key is Item.KeyOfLink's: a set piece is one item); a sale names one by position
---@field guilds table<integer, GuildSalesLedgerGuild>
---@field keys integer|nil  what an item's key is (StoreUtils.KEYS); a ledger under another number is read again
---@field listed GuildSalesLedgerListedWorld|nil  the player's own listings (ListedActions)
---@field traders table<integer, GuildSalesLedgerTrader>|nil  the trader scans kept, by guild id
---@field fetchedAt integer|nil  when the game was last asked for the guilds' history (CaptureActions)
---@field dict string[]|nil  the one item list of scans and gone listings (the storage rework): an item as "key;quality;name" at a place a listing, a gone listing and a gone line name in three digits; a freed place is "" and given to the next new item (Store.AddPlace, the daily pass's tidying: Daily.TidyItems)
---@field scansDropped table<integer, integer>|nil  guild id -> when the scan of its trader that was dropped to make room had ended (Store.SetScanDropped; forgotten when a scan of the trader is kept again)
---@field passDay integer|nil  the day the daily pass last ended (DailyActions: Daily.Today, days since 1970 by the console's midnight), written last: a pass cut short runs again at the next load
---@field gone table|nil  the listings that went between scans, and the ones bought: { v, traders = { [guildId] = { name, blocks, bn, bo, n, cmp, v? (2: packed), old? (today's form: { blocks, bn, bo, n }) } }, days? = { [day] = blocks of lines }, weeks? = { [week] = blocks of lines } } (GoneUtils)

---One trader's listings as a scan read them (ScanUtils). Text only, in pieces under 2000 bytes.
---@class GuildSalesLedgerTrader
---@field v integer|nil      2: the packed form (the storage rework; ScanUtils.NewRecord); nil: today's form (saved before 0.34.0), read as it is and never converted
---@field t0 integer|nil     the packed form: a whole minute at or before the scan's start; a listing's end is kept in minutes after it
---@field ni integer|nil     the packed form: items named (listings name them by place in the world's one item list, `dict`)
---@field ns integer|nil     the packed form: sellers named
---@field name string       the guild's name
---@field at integer        when the scan ended (seconds since 1970)
---@field pages integer     pages read
---@field n integer         listings held
---@field ended integer|nil the packed form: listings shed by the daily pass (run out past 3 days: ScanUtils.Shed); a comparison counts them as there before and run out, a reader of the listings never counted them (ScanUtils.ReadCount: n + ended, what the scan read)
---@field done boolean      the scan ran to the search's last page
---@field by integer|nil    what the scan takes in Lua memory, roughly, worked out when it ended
---@field seams integer|nil times the scan was taken up again mid-store
---@field where string|nil  through 0.32.0, where the player stood when the scan began ("Mournhold, Deshaan"; at a banker, the banker's city): from now on neither written nor read, a trader's place being Smart Trader's, asked when shown (GSL.Place); one saved before is left as it is
---@field base GuildSalesLedgerTrader|nil  on a scan that stopped early: the scan it took the place of, kept until this one is whole and can be compared with it
---@field order string|nil   on a scan not yet whole: "newest", read newest first (ScanActions), so Resume Scan goes on in that order; nil: read in the trader's own order, not taken up
---@field since integer|nil  on a scan not yet whole: when the trader's scan kept before it began (its t0, else its at); a listing listed after it is new (nil: none was kept, every listing is)
---@field fresh integer|nil  on a scan not yet whole: the new listings read so far, the first of them
---@field seen boolean|nil   on a scan not yet whole: the first listing that is not new has been read (the bars' green stops there)
---@field foundAt table<string, integer>|nil  by item key: when a search here last showed a listing of it, after the scan (Scan.Found)
---@field foundLo table<string, number>|nil   by item key: the lowest price for one that search showed of it
---@field items string[]|nil    today's form only: every distinct item listed, as "id:subtype:level:instance;quality;name" (the key is the link's own: a set piece's every trait apart); a listing names one by position
---@field sellers string[]  every seller; a listing names one by position (the packed form: names joined by ";" in strings under 1,800 bytes, a name's ";" kept as ",")
---@field blocks string[]   listings as "item,stack,price,expiry[,seller];" one after another (the packed form: 15 bytes each, StoreUtils.EncodeListing)
---@field bn integer[]      per block, the latest expiry (seconds since 1970)
---@field bo integer[]      per block, the earliest expiry

---One guild's sales. Text only, in pieces under 2000 bytes (a longer saved string fails the console's save).
---@class GuildSalesLedgerGuild
---@field name string
---@field v integer|nil     2: every block of it in the packed form (StoreUtils.EncodePackedSale, 15 bytes, 120 a block; the storage rework, step 4); nil: blocks of today's text may be among them, read by each block's own last byte, as they are, never converted
---@field blocks string[]  single sales (3 days old or newer and among their item's newest 100), packed; beside them, where saved before 0.34.0, today's "item,quantity,price,time[,flag];" one after another, about 80 to a block
---@field days table<integer, string[]>|nil   lines of the sales folded, a day's (since StoreUtils.EPOCH): item 3, sales 2, units 3, gold 6, 128 a block in the order of the items, to 14 days (StoreActions' fold)
---@field weeks table<integer, string[]>|nil  the same a week's, past 14 days, dropped once the week is wholly past 90 days
---@field bn integer[]     per block, the time of its newest sale (seconds since 1970)
---@field bo integer[]     per block, the time of its oldest sale
---@field cov string[]     event ids already read, as pairs of lowest and highest (decimal text: an id is too long for a saved number)
---@field n integer        sales held, single or in a line

---One sale, read back from a block.
---@class GuildSalesLedgerSale
---@field [1] integer item (position in `items`)
---@field [2] integer quantity
---@field [3] integer price of the whole stack
---@field [4] integer time (seconds since 1970)
---@field [5] integer flag: 1 when the player was the seller, else 0
---@field [6] integer guild id

---Totals per item over a stretch of sales; every field is a list by item position.
---@class GuildSalesLedgerTotals
---@field count integer[]     sales
---@field units integer[]     items sold
---@field gold integer[]      gold paid
---@field lo number[]         lowest price for one
---@field hi number[]         highest price for one
---@field last integer[]      time of the newest sale read, inside the stretch or not
---@field lastUnit number[]   price for one at that sale
---@field pace number[]       how fast it sells: the packed sell rate (QueryUtils.PaceAddSale, PaceRead; DealsUtils.Tier). Through 0.37.2 packed counts of 24 hours, 3, 7, 14 and 28 days

---Units sold and gold paid per item over one of the tooltip's wider stretches (30 days; everything kept where Keep is longer).
---@class GuildSalesLedgerWide
---@field days integer        the stretch
---@field since integer       where it begins (seconds since 1970)
---@field units integer[]     items sold, by item position, filled from 1 up
---@field gold integer[]      gold paid

---One item's figures over the tooltip's stretches (QueryUtils.Figures), added up over the places the ledger holds it at.
---@class GuildSalesLedgerFigures
---@field count integer       sales in the first stretch
---@field units integer       items sold in it
---@field gold integer        gold paid in it
---@field lo number|nil       lowest price for one in it
---@field hi number|nil       highest
---@field last integer        time of the newest sale on record
---@field lastUnit number     price for one at that sale
---@field wide { days: integer, units: integer, gold: integer }[]  the wider stretches, shortest first

---What the ledger screen shows.
---@class GuildSalesLedgerBrowseOptions
---@field view string         "items" (one row per item sold), "sales" (one row per sale), "deals", "listings" or "market" (the trader scans)
---@field itemSort string     a key of BrowseUtils.ITEM_SORTS
---@field saleSort string     a key of BrowseUtils.SALE_SORTS
---@field days integer        the stretch shown, 0 for everything held
---@field guildId integer|nil one guild, or nil for all
---@field dealSort string     a member of FinderUtils.DEAL_SORTS
---@field listingSort string  a member of FinderUtils.LISTING_SORTS
---@field categories string[]  the wide screen's deals: the categories ticked; none ticked shows every one
---@field tradeKinds string[]  the Trades tab's ticks, of TableUtils.TRADE_KINDS ("bought", "sold", "flip"): all three at first; none ticked shows every kind
---@field marketSort string   a member of FinderUtils.MARKET_SORTS
---@field band string         a member of FinderUtils.BANDS: the market's price band
---@field category string     a member of FinderUtils.CATEGORIES
---@field traderId integer|nil one scanned trader, or nil for all

---A scan over the ledger's blocks, a few milliseconds a frame.
---@class GuildSalesLedgerJob
---@field label string
---@field cancelled boolean|nil
---@field tidy boolean|nil  two collections when it ends, whatever the pool did over it (QueryActions' Tidy)
---@field Tidied fun(job: GuildSalesLedgerJob, pair: table)|nil  told of a collection after it: { pool, heap, poolAfter, heapAfter, ms }
---@field Step fun(job: GuildSalesLedgerJob, deadlineMs: integer): boolean  true once finished
---@field Done fun(job: GuildSalesLedgerJob)|nil

---The player's own listings in one guild's store.
---@class GuildSalesLedgerListed
---@field name string
---@field at integer           when the game's whole list was last read; 0 where it never was
---@field rows string[]        "key;stack;price;expiry" or "key;stack;price;expiry;fair" each (ListedUtils.Row; the key is Item.KeyOfLink's; fair: the Fair Price for one as posted, in tenths)

---@class GuildSalesLedgerListedWorld
---@field keys integer|nil  what the rows' item keys are (StoreUtils.KEYS); rows under another number are keyed anew
---@field guilds table<integer, GuildSalesLedgerListed>
---@field sold table<integer, table<string, string>>  guild id -> item key -> the last own sale there, "time;quantity;price"

---A run of the journal's records of one kind, in time order, oldest first (TradesUtils).
---@class GuildSalesLedgerTradesRun
---@field blocks string[]  records of a fixed width in the 90 digits, 1,800 bytes at most a block
---@field bn integer[]      each block's newest record's minute (seconds since 1970)
---@field bo integer[]      each block's oldest record's minute
---@field n integer         records held

---The journal of the player's own purchases and own sales, one a megaserver (TradesActions; `worlds[<megaserver>].trades`).
---@class GuildSalesLedgerTrades
---@field v integer                  the form's number (TradesUtils.VERSION)
---@field keys integer               what the items' keys are (StoreUtils.KEYS); items under another number are keyed anew
---@field salvaged integer|nil       when what the ledger held of both was taken in (once)
---@field items string[]             "key;quality;name" by place ("" a free place); a record names its item by place here
---@field guilds string[]            "id;name" by place ("" a free place)
---@field bought GuildSalesLedgerTradesRun  purchases: item 3, guild 2, units 2, price 5, minute 4 (16 bytes)
---@field sold GuildSalesLedgerTradesRun    own sales: the same and the history's event id 9 (25 bytes)

---What an item is listed for by other sellers, as far as the ledger has seen (Market.For).
---@class GuildSalesLedgerMarket
---@field prices number[]      prices for one, rising, the cheapest few
---@field times integer[]      when each one's listing was put up, beside the prices (0: not known)
---@field listings integer     the listings they were taken from
---@field at integer           when they were seen: the page's time, or the scan's end
---@field source "seen"|"scan"|"elsewhere"|"everywhere"  pages seen at the store, the store's scan, other stores' pages and scans, or all of them together
---@field here boolean         they are of the store the listing goes into, and of no other

---The listing being made on the guild trader's Create Listing screen.
---@class GuildSalesLedgerListing
---@field link string
---@field piece boolean        a set piece: its averages and listings are the piece's, in whatever trait and quality
---@field stack integer
---@field tsc number|nil       TSC Price Fetcher's average for one (Tooltip.TscPrice)
---@field guild number|nil     the guilds' average for one over the tooltip's stretch
---@field guildSales integer   the sales behind it
---@field percent number       how far under its base a listing starts
---@field mode "fair"|"quick"  which of its two start prices the listing began at: `start`, `base` and `skipped` are that one's
---@field fair table           the Fair Price: { base, start, skipped }
---@field quick table          the Quick Sell: { base, start, skipped }
---@field base "listed"|"market"|"guild"|"tsc"|nil  what it starts from: the cheapest listing that is a price to beat, a crowd's price over every trader, or the lower of the two averages
---@field market GuildSalesLedgerMarket|nil  what the item is listed for by others at the store, else at the others, as far as seen
---@field everywhere GuildSalesLedgerMarket|nil  and over every store known together
---@field listed number|nil    the listing the rows compare with: the cheapest that is a price to beat, or the cheapest seen where none is
---@field start integer|nil    the stack's start price; nil without a base
---@field beganMs integer      game time the listing began
---@field tscAuto number|nil   the price TSC's Auto List Average would set, while it is still watched for

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("Types")
end
