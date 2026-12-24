-- Scans: the Scans tab (the specification's section 2), the Districts and a district's Stalls. A row of the Scans is
-- a trader (TraderRows), or a guild never scanned; a press opens the guild's Sales and Square held its Listings (Nav's
-- `press` and `hold` on the places `scans` and `stalls`: the two pages of the guild's overlay); the action
-- `districts` opens the Districts, where a press on a district opens its Stalls.
--
--   view   "scans"       columns name, listings, where, items, sellers, full, updated, soldPerDay; first sorted by
--                        Full, newest first; no filters. Its reading reads no listing. The rows: every trader on
--                        record, and every guild on record this week whose trader was never read, in three groups
--                        with a line between two (TraderRows.Read), the sort inside each
--                        The figures of his guild's sales are in the words beside its row (YourGuilds.Words)
--   view   "districts"   the Scans by place (features/scans/Districts): columns district, traders, listings, sellers,
--                        updated, soldPerDay, sellRate; first sorted by Sell Rate, the highest first (James,
--                        2026-12-16: "strip out the L3 (your guilds view) and change that view on pressing L3 into
--                        this district view, which should still be sortable and everything")
--   view   "stalls"      a district's Stalls: the Scans' rows of the traders standing at ask.given.place, made by the
--                        one row maker, so a guild shows there as on the Scans; columns stall (the trader it hired),
--                        name (headed Guild), listings, sellers, updated, soldPerDay, sellRate; first sorted by Sell
--                        Rate (his: "it shows specific stall information rather than guild information. It can show
--                        you who owns that stall for the current week")
--   action "districts"   left stick (L3; it was Your Guilds'), "Districts", rowless: Shell.Open("districts")
--   action "reloadUI"    quinary (Triangle held; James, 2026-12-11 21:35: "I want holding Triangle to be Reload UI
--                        rather than just a press"), "Reload UI", rowless, on these three pages: the game's own reload,
--                        ReloadUI("ingame"), at once and with no question, as the game's add-on manager reloads
--                        (zo_addonmanager_gamepad.lua:609); one ui: line first, which the log library keeps across it
--   status               two lines above the table, where other pages have their filter row (capture/Standing), on
--                        the three views: where his guilds' sales history stands; TSC Price Fetcher's prices with what he
--                        can do next. Beside them the add-ons' memory as a gauge (ui/Gauge; James, 2026-12-12: "Show
--                        the addon memory like green yellow and red on bar, anything below 60 is green. Make it look
--                        cool, like a gradient"; and of 0.1.94's: "Make the addon memory bar thinner, lets just use
--                        green for the low tiers ... make it half as thin and round the corners"; its ends stay square:
--                        0.1.96's canvas drew nothing on his console, console.log:76546): "Add-on memory: 54
--                        of 100 MB" over a bar as long as the pool is of 100 MB, coloured by MEMORY below; the pool
--                        read and the gauge drawn as the lines are made
--
-- The Scans open on their first row however he comes to them, as every place does (ui/Shell.lua); Back from a
-- guild's pages returns to the row pressed. While the Scans, the Districts or the Stalls are on show, a scan's beginning, each of its pages, its end, a trader opened, a
-- guild's history read, its days read come whole (HistoryHeld.WHOLE: the timer after its name becomes the star),
-- his guilds' sums made whole anew (GuildSales.MADE), a merge of the sales ended (Sales.MERGED: its sums are due) and a move of TSC's prices (Standing.MOVED) ask the reading and
-- the status lines again, so the trader
-- being scanned stays first, its cells follow the scan, and his guilds' sales a day show as soon as they are read.
-- Asked again, the reading copies his guilds' kept sums (GuildSales) and walks no item. Once the add-on has
-- settled the sums are made in the background (GuildSales.Prepare), so the first showing finds them made.
--
-- "Here" (Here, through TraderRows.Here) is learned as a store opens at a guild trader's stall he walked up to, by the
-- place TradingHouse.Where reads: a guild store opened from a banker says nothing of where he stands, and leaves it as
-- it was. It is learned too from the game's names as he arrives or walks into another place (Here.MOVED), which reads
-- the page on show again with the cursor where it was.
local GM = GuildMarket
local Signal = GM.Signal
local Loop = GM.Loop
local GuildSales = GM.GuildSales
local Sales = GM.Sales
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell
local History = GM.History
local HistoryHeld = GM.HistoryHeld
local Housekeeping = GM.Housekeeping
local Clock = GM.Clock
local TraderRows = GM.TraderRows
local Districts = GM.Districts
local Here = GM.Here
local TradingHouse = GM.TradingHouse
local Standing = GM.Standing
local Memory = GM.Memory
local Room = GM.Room
local Gauge = GM.Gauge
local Colours = GM.Colours
local Text = GM.Text
local Log = GM.Log

local Scans = {}

local CALLER = "scans"
-- The add-ons' memory pool on the console: one pool holds every enabled add-on (eso-addon-memory, The pool; the
-- game's own /addonmemdisplay says ".. MB/100 MB", hudwarnings.lua:47); its size as Room has it from the game
-- (game/Memory), 100 MB on his PlayStation.
local POOL_MB = Room.SIZE_MB
local OF_POOL = " of " .. Text.Whole(POOL_MB) .. " MB"
-- The gauge's colour by how full the pool is, the one place that says it: blended between these stops along the bar
-- (ui/Gauge). Green alone up to GREEN_MB, 0.6 of the pool, and only from there shading toward yellow (James, of
-- 0.1.94's light blue: "lets just use green for the low tiers not blue/white/frost"; of 0.1.96's: "I expected to
-- still see a bar there that was thinner and goes from a gradient, like green to yellow to red"; of 0.1.99's, which
-- blended from empty: "it's supposed to be entirely green up to 60%. That's when it should start transitioning"),
-- yellow at the game's own low-memory warning
-- (WARNED_MB: "Low Add-On memory: 70 MB/100 MB", eso-addon-memory's field figures), orange where the add-on's own
-- work rests (Room.TIGHT_MB), red where it halts (Room.LIMIT_MB) and on to the end. The colours are the add-on's own
-- (Colours), read once here.
local WARNED_MB = 0.7 * POOL_MB      -- (the game's 70 of a 100 MB pool)
local GREEN_MB = 0.6 * POOL_MB       -- (his figure: "anything below 60 is green", of a 100 MB pool)
local function Stop(mb, markup)
  return { mb, tonumber(markup:sub(3, 4), 16) / 255, tonumber(markup:sub(5, 6), 16) / 255,
    tonumber(markup:sub(7, 8), 16) / 255 }
end
local RED = Colours.Danger("")
local GREEN = Colours.Quality("", 2)
local MEMORY = { Stop(0, GREEN), Stop(GREEN_MB, GREEN), Stop(WARNED_MB, Colours.DEAL),
  Stop(Room.TIGHT_MB, Colours.Warning("")), Stop(Room.LIMIT_MB, RED), Stop(POOL_MB, RED) }

-- The two status lines, made as the page shows and at each ask again (Page: never a frame), and the gauge of the
-- add-ons' memory drawn with them from the pool as the game gives it (Memory.Pool), in whole MB; no gauge where the
-- game gives none. One ui: line an opening says what the band showed.
local told = nil
local function Status(entry)
  local one, two, pool = Standing.Sales(), Standing.Prices(), Memory.Pool()
  local words = pool and ("Add-on memory: " .. Text.Whole(Text.Round(pool)) .. OF_POOL)
  Gauge.Draw(pool, POOL_MB, MEMORY, words)
  if entry ~= told then
    told = entry
    local place = Shell.Place()
    Log.Add("ui U08", "scans: the band on %s: %s | %s | %s%s", place and place.name or "none", one, two,
      words or "no memory figure", Text.Format(" (its bar: textures, %.0f by %.0f, %s, %.0f part(s) of the fill shown)",
      Gauge.Drawn()))
  end
  return one, two
end

local function Column(id, header, first, kind, about)
  return { id = id, header = header, sorts = true, first = first, kind = kind, cell = TraderRows.Cell(id),
    about = about }
end

-- The columns of a trader's row, each declared once: the Scans show eight of them, a district's Stalls six with the
-- stall before them and the sell rate after, so a guild shows on both with the same cells, marks and words.
local NAME = "The guild that holds this trader; after yours, a gold star once its last 28 days of sales are held, a timer while fewer are, a grey Leave Guild icon once you left it. Its colour is how long ago its store was scanned whole: green within 6 hours, orange in 3 days, red older, grey never."
local LISTINGS = Column("listings", "Listings", "down", "figure", "How many listings its store held at its last full scan.")
local SELLERS = Column("sellers", "Sellers", "down", "figure",
  "How many different sellers have listings there: set at its last full scan, then raised by a new seller any later scan "
    .. "meets.")
local UPDATED = Column("updated", "Updated", "down", "figure",
  "How long ago new listings were last read there, by a full scan or one that stopped early.")
local SOLD = Column("soldPerDay", "Sold/Day", "down", "figure",
  "About how many listings sell there a day. \"~\" marks an estimate from two full scans of this trader week more than 2 hours apart; on your own guild, its real figure from its sales history follows in parentheses, or stands alone where there is no estimate yet. Teal where the trader is busy.")
-- What every sell rate's sentence begins with: the one place that says what the figure is.
local RATE = "Of every 100 listings standing there, about how many sell a day. "

Views.Declare({
  name = "scans",
  columns = {
    Column("name", "Trader", "up", "name", NAME),
    LISTINGS,
    Column("where", "Where", "up", "words", "Where the trader stands this week."),
    Column("items", "Items", "down", "figure", "How many different items its store held at its last full scan."),
    SELLERS,
    Column("full", "Full", "down", "figure",
      "How long ago its whole store was last scanned, every page to the end; \"never\" if it never has been."),
    UPDATED,
    SOLD,
  },
  sort = { column = "full", order = "down" },
  read = function(ask, rows) return TraderRows.Read(CALLER, ask, rows) end,
  group = function(row) return TraderRows.Group(row) end,
  empty = "No trader matches.",
  beside = function(row) return TraderRows.Beside(row) end,
  get = function(row, name) return TraderRows.Get(row, name) end,
  status = Status,
})

Views.Declare({
  name = "stalls",
  columns = {
    { id = "stall", header = "Stall", sorts = true, first = "up", kind = "name", cell = Districts.Stall,
      about = "The trader this guild hired this week: the stall it sells from. Smart Trader names it; \"not known\" where it names none." },
    Column("name", "Guild", "up", "words", NAME),
    LISTINGS,
    SELLERS,
    UPDATED,
    SOLD,
    { id = "sellRate", header = "Sell Rate", sorts = true, first = "down", kind = "figure", cell = Districts.Rate,
      about = RATE .. "The stall's own, over every guild scanned there in 28 days, once a guild other than its holder has been; until then its holder's Sold/Day over its listings." },
  },
  sort = { column = "sellRate", order = "down" },
  read = function(ask, rows) return TraderRows.Read(CALLER, ask, rows, ask.given and ask.given.place or "") end,
  group = function(row) return TraderRows.Group(row) end,
  empty = "No trader is on record there this week.",
  beside = function(row) return Districts.StallBeside(row) end,
  get = function(row, name) return TraderRows.Get(row, name) end,
  status = Status,
})

local function Of(id, header, first, kind, about)
  return { id = id, header = header, sorts = true, first = first, kind = kind, cell = Districts.Cell(id), about = about }
end

Views.Declare({
  name = "districts",
  columns = {
    Of("district", "District", "up", "name",
      "A place where guild traders stand this week, as Smart Trader names it; your own district first. A city's outlaws' refuge is a district of its own."),
    Of("traders", "Traders", "down", "figure", "How many guilds' traders stand there this week on record."),
    Of("listings", "Listings", "down", "figure", "The listings of the stores there, summed over those scanned whole."),
    Of("sellers", "Sellers", "down", "figure", "The sellers of the stores there, summed over those scanned whole."),
    Of("updated", "Updated", "down", "figure", "How long ago new listings were last read at any trader there."),
    Of("soldPerDay", "Sold/Day", "down", "figure",
      "About how many listings sell a day at all its traders together. \"~\" where every trader there is measured; \"?\" where a part is a guess; \"+\" where a trader there has no figure yet, so the district sells at least this."),
    Of("sellRate", "Sell Rate", "down", "figure",
      RATE .. "The middle one of the stores measured there, so one very large guild does not speak for the district."),
  },
  sort = { column = "sellRate", order = "down" },
  read = function(ask, rows) return Districts.Read(CALLER, ask, rows) end,
  group = function(row) return Districts.Group(row) end,
  empty = "No trader is on record yet.",
  beside = function(row) return Districts.Beside(row) end,
  get = function(row, name) return Districts.Get(row, name) end,
  status = Status,
})

Actions.Declare({ id = "districts", label = "Districts", button = "left stick", rowless = true,
  run = function() Shell.Open("districts") end })

Actions.Declare({ id = "reloadUI", label = "Reload UI", button = "quinary", rowless = true,
  run = function(_, place)
    Log.Add("ui U09", "Reload UI pressed at %s", tostring(place and place.name))
    ReloadUI("ingame")
  end })

local function AgainAt(cursor)
  local place = Shell.Place()
  if place and (place.view == "scans" or place.view == "districts" or place.view == "stalls") then
    Shell.Again(cursor)
  end
end

local function Again()
  AgainAt(nil)
end

Signal.On("scan began", Again)
Signal.On("scan page", Again)
Signal.On("scan ended", Again)
Signal.On(History.READ, Again)
Signal.On(HistoryHeld.WHOLE, Again)
Signal.On(GuildSales.MADE, Again)
Signal.On(Sales.MERGED, Again)
Signal.On(Standing.MOVED, Again)
Signal.On(Housekeeping.FORGOT, Again)
Signal.On(Here.MOVED, Again)
Loop.Needed("the guilds' sales", GuildSales.Prepare)
-- Where "here" moves, the Scans show their top with the cursor on the first row, as a table opened anew (James:
-- "I think it should just open like a regular table where the first item is selected"); else it holds still.
Signal.On("trader opened", function(guildId)
  local moved = TradingHouse.Where() == TradingHouse.STALL and TraderRows.Here(guildId, Clock.Seconds())
  AgainAt(moved and "top" or nil)
end)

GM.Scans = Scans
