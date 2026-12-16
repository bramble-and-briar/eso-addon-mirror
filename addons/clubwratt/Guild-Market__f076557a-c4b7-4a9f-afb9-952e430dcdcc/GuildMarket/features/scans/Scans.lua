-- Scans: the Scans tab (the specification's section 2) and Your Guilds. A row is a trader (TraderRows), or a guild
-- never scanned; a press opens the guild's Sales and Square held its Listings (Nav's `press` and `hold` on the places
-- `scans` and `guilds`: the two pages of the guild's overlay); the action `yourGuilds` opens Your Guilds.
--
--   view   "scans"       columns name, listings, where, items, sellers, full, updated, soldPerDay; first sorted by
--                        Full, newest first; no filters. Its reading reads no listing. The rows: every trader on
--                        record, and every guild on record this week whose trader was never read, in three groups
--                        with a line between two (TraderRows.Read), the sort inside each
--   view   "guilds"      Your Guilds: the same view, its rows those of his guilds alone (James, 2026-12-12: "the
--                        'your guilds' page needs to show guilds the same way with the stars and the samr data as
--                        any other guild on the scan page"); the figures of his guild's sales are in the words
--                        beside its row, on both pages (YourGuilds.Words)
--   action "yourGuilds"  left stick (L3; James, 2026-12-11 21:35: "L3 your guilds"), "Your Guilds", rowless: Shell.Open("guilds")
--   action "reloadUI"    quinary (Triangle held; James, 2026-12-11 21:35: "I want holding Triangle to be Reload UI
--                        rather than just a press"), "Reload UI", rowless, on the Scans and on Your Guilds: the game's own reload,
--                        ReloadUI("ingame"), at once and with no question, as the game's add-on manager reloads
--                        (zo_addonmanager_gamepad.lua:609); one ui: line first, which the log library keeps across it
--   status               two lines above the table, where other pages have their filter row (capture/Standing), on
--                        both views: where his guilds' sales history stands; TSC Price Fetcher's prices with what he
--                        can do next. Beside them the add-ons' memory as a gauge (ui/Gauge; James, 2026-12-12: "Show
--                        the addon memory like green yellow and red on bar, anything below 60 is green. Make it look
--                        cool, like a gradient"; and of 0.1.94's: "Make the addon memory bar thinner, lets just use
--                        green for the low tiers ... make it half as thin and round the corners"; its ends stay square:
--                        0.1.96's canvas drew nothing on his console, console.log:76546): "Add-on memory: 54
--                        of 100 MB" over a bar as long as the pool is of 100 MB, coloured by MEMORY below; the pool
--                        read and the gauge drawn as the lines are made
--
-- The Scans open on their first row however he comes to them, as every place does (ui/Shell.lua); Back from a
-- guild's pages returns to the row pressed. While the Scans or Your Guilds is on show, a scan's beginning, each of its pages, its end, a trader opened, a
-- guild's history read, its days read come whole (HistoryHeld.WHOLE: the timer after its name becomes the star),
-- his guilds' sums made whole anew (GuildSales.MADE) and a move of TSC's prices (Standing.MOVED) ask the reading and
-- the status lines again, so the trader
-- being scanned stays first, its cells follow the scan, and his guilds' sales a day show as soon as they are read.
-- Asked again, the reading copies his guilds' kept sums (GuildSales) and walks no item. Once the add-on has
-- settled the sums are made in the background (GuildSales.Prepare), so the first showing finds them made.
--
-- "Here" (Here, through TraderRows.Here) is learned as a store opens at a guild trader's stall he walked up to, by the
-- place TradingHouse.Where reads: a guild store opened from a banker says nothing of where he stands, and leaves it as
-- it was. It is learned too from the game's names as he arrives or walks into another place (Here.MOVED), which reads
-- the Scans and Your Guilds again with the cursor where it was.
local GM = GuildMarket
local Signal = GM.Signal
local Loop = GM.Loop
local GuildSales = GM.GuildSales
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell
local History = GM.History
local HistoryHeld = GM.HistoryHeld
local Clock = GM.Clock
local TraderRows = GM.TraderRows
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

-- The Scans' view, and Your Guilds as the same view narrowed to his guilds (`mine`): one declaration, so a guild of
-- his shows on both with the same columns, cells, marks, words beside and status lines.
local function Declare(name, mine)
  Views.Declare({
    name = name,
    columns = {
      Column("name", "Trader", "up", "name",
        "The guild that holds this trader; after yours, a gold star once its last 28 days of sales are held, a timer while fewer are, a grey Leave Guild icon once you left it. Its colour is how long ago its store was scanned whole: green within 6 hours, white today, orange in 3 days, red older, grey never."),
      Column("listings", "Listings", "down", "figure",
        "How many listings its store held at its last full scan."),
      Column("where", "Where", "up", "words",
        "Where the trader stands this week."),
      Column("items", "Items", "down", "figure",
        "How many different items its store held at its last full scan."),
      Column("sellers", "Sellers", "down", "figure",
        "How many different sellers had listings there at its last full scan."),
      Column("full", "Full", "down", "figure",
        "How long ago its whole store was last scanned, every page to the end; \"never\" if it never has been."),
      Column("updated", "Updated", "down", "figure",
        "How long ago new listings were last read there, by a full scan or one that stopped early."),
      Column("soldPerDay", "Sold/Day", "down", "figure",
        "About how many listings sell there a day. \"~\" marks an estimate from two full scans of this trader week more than 2 hours apart; on your own guild, its real figure from its sales history follows in parentheses, or stands alone where there is no estimate yet. Gold where the trader is busy."),
    },
    sort = { column = "full", order = "down" },
    read = function(ask, rows) return TraderRows.Read(CALLER, ask, rows, mine) end,
    group = function(row) return TraderRows.Group(row) end,
    empty = mine and "No guild of yours is on record yet." or "No trader matches.",
    beside = function(row) return TraderRows.Beside(row) end,
    get = function(row, name) return TraderRows.Get(row, name) end,
    status = Status,
  })
end

Declare("scans", false)
Declare("guilds", true)

Actions.Declare({ id = "yourGuilds", label = "Your Guilds", button = "left stick", rowless = true,
  run = function() Shell.Open("guilds") end })

Actions.Declare({ id = "reloadUI", label = "Reload UI", button = "quinary", rowless = true,
  run = function(_, place)
    Log.Add("ui U09", "Reload UI pressed at %s", tostring(place and place.name))
    ReloadUI("ingame")
  end })

local function AgainAt(cursor)
  local place = Shell.Place()
  if place and (place.view == "scans" or place.view == "guilds") then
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
Signal.On(Standing.MOVED, Again)
Signal.On(Here.MOVED, Again)
Loop.Needed("the guilds' sales", GuildSales.Prepare)
-- Where "here" moves, the Scans show their top with the cursor on the first row, as a table opened anew (James:
-- "I think it should just open like a regular table where the first item is selected"); else it holds still.
Signal.On("trader opened", function(guildId)
  local moved = TradingHouse.Where() == TradingHouse.STALL and TraderRows.Here(guildId, Clock.Seconds())
  AgainAt(moved and "top" or nil)
end)

GM.Scans = Scans
