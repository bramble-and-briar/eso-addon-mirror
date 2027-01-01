-- SettingsPage: the add-on's page in the game's Settings > Add-Ons, through game/SettingsLib.
--
--   STATUS               "Read Now": asks for the guilds' history to be read now (SettingsPage.READ); its tooltip
--                        says what is kept and when history was last read (capture/History's "history read")
--   Scan on arrival      the setting scanOnArrival
--   Scan target          the setting scanTarget (capture/ScanBar), days of listing age, 0 to RUN_DAYS: where the scan
--                        bar marks how deep he wants a scan to reach; 0, the default, is off, and the row's name says
--                        so ("Scan target: Off") as the page draws it (the library shows a slider's value as its
--                        number and unit alone, and reads a row's name as it draws the row)
--   Keep prices across reloads   the setting keepMarket (engine/IndexRecords)
--   Show background work the setting showWork, off by default (James, 2026-12-12: "there should be a setting to turn
--                        off that global notification stuff"; 2026-12-13: "When the background processing is
--                        happening, I think showing that spinner or whatever might be kind of unnecessary"): on, work under way shows at the top right while no
--                        screen of the add-on's is up; off, nothing shows there (ui/Bar.Outside, told as the facts
--                        open and as he turns it); the screens' own bar is the same either way
--   Gold frame: profit at least    the setting frameGold, gold, shown in thousands (1K to 100K)
--   Gold frame: percent at least   the setting framePercent, percent (0 to 100 by 5)
--   Gold frame: confidence at least   the setting frameConf (0 to CONF_MOST by 5)
--   Gold frame: sells within       the setting frameDays, days (DAYS_LEAST to DAYS_MOST)
--   Each gold frame row's tooltip says what it sets, then the whole rule as the four settings stand now.
--   PARTS OF GUILD MARKET   a heading, then one switch a part of game/Parts, each on by default, read once as the
--                        facts open (Parts.Decide), so a change takes effect at the next UI load, which each tooltip
--                        says: Prices on item tooltips (partTooltips), Market button on items (partLookup: its
--                        tooltip says when it is off for want of the tooltips), Market in the main menu (partMenu),
--                        Follow the game's screens (partScenes), Work in the background (partBackground)
--   (rows of other files: SettingsPage.ROWS, below)
--   SAVED DATA           a heading
--   FORGET TRADER SCANS  "Forget", pressed twice within ARM_S seconds: SettingsPage.FORGET_SCANS
--   FORGET ALL SALES     "Forget", pressed twice within ARM_S seconds: SettingsPage.FORGET_SALES
-- The two forgets drop his data for good: they are the last rows, their labels in red (base/Colours.Danger), and
-- once armed by a first press the button and the tooltip say that a second press drops it and cannot be undone.
--
-- The rows are the feature specification's section 12 (R/features/spec.md); Preview at a trader went with the
-- preview. A row's setting is read and set by its name in facts/Settings, whose owner declares it (the rules'
-- builder the gold frame's, the trader feature scanOnArrival, the index's keeper keepMarket), and a setting nobody
-- declared has no row.
--
-- The support log has no row: it follows LibConsoleLogger's own switch. As the facts open, with the parts, the page
-- has Logger read it (Logger.Decide), before any feature hears "add-on loaded", so a diagnostic that begins at the
-- load finds it set. A change is saved at once and the page reads every row back from what is saved. A button whose doing is
-- another module's emits its signal and does nothing more:
--
--   SettingsPage.READ           "read history pressed"
--   SettingsPage.FORGET_SCANS   "forget scans pressed"
--   SettingsPage.FORGET_SALES   "forget sales pressed"
--   SettingsPage.ROWS           "settings rows" (page): told as the page is made, before the two forgets, so that a
--                               file with a row of its own adds it there (SettingsLib's rows, on that page)
--
-- The page is made at "add-on loaded", once every file has declared its settings and the facts are open. Without
-- the library (a hard dependency on the console) there is no page and nothing is said.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Signal = GM.Signal
local Loop = GM.Loop
local Logger = GM.Logger
local SettingsLib = GM.SettingsLib
local ShoppingList = GM.ShoppingList
local Saved = GM.Saved
local Settings = GM.Settings
local Start = GM.Start
local Items = GM.Items
local Traders = GM.Traders
local History = GM.History
local HistoryReader = GM.HistoryReader
local Colours = GM.Colours
local Bar = GM.Bar
local Parts = GM.Parts
local Log = GM.Log
local Vars = GM.Vars
local Alert = GM.Alert

local SettingsPage = {}

SettingsPage.READ = "read history pressed"
SettingsPage.FORGET_SCANS = "forget scans pressed"
SettingsPage.FORGET_SALES = "forget sales pressed"
SettingsPage.ROWS = "settings rows"
Signal.Declare(SettingsPage.READ)
Signal.Declare(SettingsPage.FORGET_SCANS)
Signal.Declare(SettingsPage.FORGET_SALES)
Signal.Declare(SettingsPage.ROWS)

local TITLE = "Guild Market"
local ARM_S = 10
local GOLD_K_LEAST, GOLD_K_MOST = 1, 100
local PERCENT_MOST = 100
local CONF_MOST = 95                  -- a confidence runs 1 to 99 (engine/rule/Price): the last step of 5 under it
local DAYS_LEAST, DAYS_MOST = 1, 28   -- a pace is read from 28 days of sales (engine/rule/Pace)
local RUN_DAYS = 30                   -- a listing runs 30 days: the deepest a scan can reach

local floor = math.floor

local WORK = "showWork"
Settings.Default(WORK, false)

-- The parts of the add-on a player switches (game/Parts), each on by default, by its setting's name.
local PARTS = { menu = "partMenu", lookup = "partLookup", tooltips = "partTooltips", scenes = "partScenes",
  background = "partBackground", trader = "partTrader" }
for _, name in pairs(PARTS) do
  Settings.Default(name, true)
end

-- The parts of this UI load, read once as the facts open (game/Parts: a change takes effect at the next UI load).
Signal.On(Start.OPENED, function()
  local on = {}
  for part, name in pairs(PARTS) do
    on[part] = Settings.Get(name) == true
  end
  Parts.Decide(on)
end)

-- Fail fast: "saved ready" is past and the facts never opened (what opens the saved data threw, the error line
-- before this one says where), so no setting was read. Every part is off for this UI load (Parts.Fail), ahead of
-- the features that place theirs at "add-on loaded", and he is told once as he arrives.
local FAILED = "Guild Market is off: it could not read its saved data. Reload the UI; if this shows again, send the log."
Signal.On(Vars.READY, function()
  if Parts.Fail() then
    Log.Add("error E02", "the saved data did not open, so no setting was read: every part of the add-on is off for "
      .. "this UI load")
  end
end)
Signal.On(Loop.ARRIVED, function(first)
  if first and Parts.failed then
    Alert.Tell("error E02", FAILED)
  end
end)

-- The support log, read from LibConsoleLogger once as the facts open, then the bar.
Signal.On(Start.OPENED, function()
  Logger.Decide()
  Bar.Outside(Settings.Get(WORK) == true)
end)

local readAt = nil
Signal.On(History.READ, function()
  readAt = Clock.Seconds()
end)

local function Declared(name)
  return (pcall(Settings.Get, name))
end

local function Within(value, least, most)
  value = tonumber(value)
  if not value or value ~= value or value < least then
    return least
  end
  if value > most then
    return most
  end
  return floor(value + 0.5)
end

-- What is kept, for the STATUS row's tooltip.
local function Kept()
  if not Saved.World() then
    return "Nothing is kept: the saved data was not read, and nothing is collected this session."
  end
  local seen, whole, listings = Traders.Count(), 0, 0
  for trader = 1, seen do
    local wholeAt, _, standing = Traders.Info(trader)
    if wholeAt > 0 then
      whole = whole + 1
    end
    listings = listings + standing
  end
  return Text.Format("Kept: %s items; %s traders seen, %s of them read whole, %s listings standing. Your guilds' " ..
    "history: %s%s; %s. Read Now reads at once what the game holds.",
    Text.Count(Items.Count()), Text.Count(seen), Text.Count(whole), Text.Count(listings),
    History.Reading() and "being read now; " or "",
    readAt and ("last read " .. Text.Ago(Clock.Seconds() - readAt)) or "not read since the game loaded",
    HistoryReader.Status() or "you are in no guild")
end

local armed = {}

-- A forget: the first press arms it, a second within ARM_S seconds emits its signal. `what`: what it drops, as
-- words after "Drops" ("every trader scan of this megaserver").
local function Forget(page, label, signal, what)
  local function Armed()
    return armed[signal] and Clock.Seconds() - armed[signal] <= ARM_S
  end
  SettingsLib.Button(page, { label = Colours.Danger(label),
    text = function()
      return Armed() and "Press Again to Forget" or "Forget"
    end,
    tooltip = function()
      if Armed() then
        return Text.Format("Press again within %s seconds to drop %s. This cannot be undone.", ARM_S, what)
      end
      return Text.Format("Drops %s. This cannot be undone. Press twice within %s seconds: the first press only arms "
        .. "it.", what, ARM_S)
    end,
    press = function()
      if Armed() then
        armed[signal] = nil
        Signal.Emit(signal)
      else
        armed[signal] = Clock.Seconds()
      end
    end })
end

-- A switch row of a declared setting.
local function Switch(page, label, name, tooltip)
  if Declared(name) then
    SettingsLib.Switch(page, { label = label, tooltip = tooltip, get = function() return Settings.Get(name) == true end,
      set = function(on) Settings.Set(name, on) end })
  end
end

-- The gold frame's rule in words, from the four settings as they stand now.
local function FrameRule()
  local days, percent = Settings.Get("frameDays"), Settings.Get("framePercent")
  return Text.Format("A row of the Market is framed in gold, a super deal, where its listing is a deal on a price "
    .. "of confidence %s or more, of an item that sells within %s, leaving a profit of at least %s gold%s.",
    Settings.Get("frameConf"), days == 1 and "a day" or days .. " days", Text.Count(Settings.Get("frameGold")),
    percent > 0 and Text.Format(" and of at least %s%% of the listing's price", percent) or "")
end

-- A slider of the gold frame: `what` says what it sets, then the rule as it stands.
local function FrameSlider(page, name, spec, what)
  if Declared(name) then
    spec.tooltip = function() return what .. " " .. FrameRule() end
    SettingsLib.Slider(page, spec)
  end
end

local function Frame(page)
  FrameSlider(page, "frameGold", { label = "Gold frame: profit at least", min = GOLD_K_LEAST, max = GOLD_K_MOST,
    step = 1, unit = "K",
    get = function() return Within(Settings.Get("frameGold") / 1000, GOLD_K_LEAST, GOLD_K_MOST) end,
    set = function(k) Settings.Set("frameGold", Within(k, GOLD_K_LEAST, GOLD_K_MOST) * 1000) end },
    "The least profit of a gold frame, in thousands of gold.")
  FrameSlider(page, "framePercent", { label = "Gold frame: percent at least", min = 0, max = PERCENT_MOST, step = 5,
    unit = "%",
    get = function() return Within(Settings.Get("framePercent"), 0, PERCENT_MOST) end,
    set = function(percent) Settings.Set("framePercent", Within(percent, 0, PERCENT_MOST)) end },
    "The least profit of a gold frame as a share of the listing's price. 0: any share.")
  FrameSlider(page, "frameConf", { label = "Gold frame: confidence at least", min = 0, max = CONF_MOST, step = 5,
    unit = "",
    get = function() return Within(Settings.Get("frameConf"), 0, CONF_MOST) end,
    set = function(conf) Settings.Set("frameConf", Within(conf, 0, CONF_MOST)) end },
    "How well a gold frame's Fair Price is known: the confidence the Market shows, 1 to 99.")
  FrameSlider(page, "frameDays", { label = "Gold frame: sells within", min = DAYS_LEAST, max = DAYS_MOST, step = 1,
    unit = " days",
    get = function() return Within(Settings.Get("frameDays"), DAYS_LEAST, DAYS_MOST) end,
    set = function(days) Settings.Set("frameDays", Within(days, DAYS_LEAST, DAYS_MOST)) end },
    "How soon a gold frame's item is expected to sell, in days.")
end

-- The parts' rows, under their heading, in plain words. A part's row sets its setting; what this UI load placed was
-- read at the load, so each tooltip ends in AFTER.
local AFTER = " Takes effect after Reload UI."
local function PartRows(page)
  SettingsLib.Section(page, "Parts of Guild Market")
  Switch(page, "Prices on item tooltips", PARTS.tooltips, "On: Guild Market adds its price lines under the game's own "
    .. "on the tooltip of every item you look at. Off: the game's item tooltips are left as the game makes them, and "
    .. "Market button on items is off too." .. AFTER)
  Switch(page, "Market button on items", PARTS.lookup, function()
    return "On: on an item in your inventory or your bank, holding the Market button at the bottom of the screen "
      .. "shows that item in the Market, and at a vendor or a crafting station its card; in the chat, holding the Market "
      .. "button on an item someone posted shows it in the Market, and holding View Listings, where no other add-on uses "
      .. "that button, shows its listings. It needs Prices on item tooltips"
      .. (Settings.Get(PARTS.tooltips) == true and "." or ", which is off, so this is off too.") .. AFTER
  end)
  Switch(page, "Market in the main menu", PARTS.menu, "On: the main menu has a Market entry under Inventory, and "
    .. "holding the Market button at the bottom of the screen there opens the Market. Off: the main menu is left as the game makes it." .. AFTER)
  Switch(page, "Follow the game's screens", PARTS.scenes, "On: Guild Market notices which of the game's screens is "
    .. "open, so it works more lightly while you move in the world, and Show background work can show its spinner. "
    .. "Off: it listens to none of the game's screens and shows no spinner; it works as at a menu at a guild "
    .. "trader and on its own screens, and as in the world everywhere else." .. AFTER)
  Switch(page, "Work in the background", PARTS.background, "On: Guild Market keeps working while you are away from "
    .. "guild traders and its own screens (reading your guilds' sales, working out prices), a little each frame; "
    .. "what would hold a frame waits for a guild trader or one of its screens. Off: it works only while a guild "
    .. "trader or one of its screens is open; what it was doing waits there for you." .. AFTER)
  Switch(page, "Market buttons at guild traders", PARTS.trader, "On: at a guild store, Market (Triangle held) opens the "
    .. "Market: on the Browse tab as you left it, on an item of a search, of your bag to sell or of your listings at that "
    .. "item. On those items View Listings (Square held) shows the item's listings, in the place of the game's Search For "
    .. "Item. Off: the guild store's tabs keep the game's own buttons, and your Buy List there is then asked about only "
    .. "with Scan on arrival on." .. AFTER)
end

local function Make()
  local page = SettingsLib.Page(TITLE)
  if not page then
    return
  end
  SettingsLib.Button(page, { label = "STATUS", text = "Read Now", tooltip = Kept,
    press = function() Signal.Emit(SettingsPage.READ) end })
  Switch(page, "Scan on arrival", "scanOnArrival", "On: at a guild trader's stall the Market goes up over the " ..
    "trader, asks about what is on your Buy List there, and scans the store by itself. Off: the trader's own screen " ..
    "stays as it is and nothing is scanned. Your Buy List there is then asked about the first time in a visit that you " ..
    "open the Market at the trader yourself: Market (Triangle held), on the Browse tab or on an item. A scan begins only " ..
    "on Scan Trader. At a guild store opened from a banker nothing begins by itself.")
  if ShoppingList.Shorting() then
    Switch(page, ShoppingList.SEARCH_SETTING, "shortListOnArrival", "On: at a guild trader's stall everything on your " ..
      "Short List is searched live as you arrive, before anything else, each about 3 seconds, and what is for sale there is " ..
      "listed cheapest first. Off: it is searched first only when a scan begins, by itself or on Scan Trader, when you open " ..
      "the Market at the trader, or on Search Short List.")
  end
  if Declared("scanTarget") then
    SettingsLib.Slider(page, { min = 0, max = RUN_DAYS, step = 1, unit = " days",
      label = function() return Settings.Get("scanTarget") > 0 and "Scan target" or "Scan target: Off" end,
      get = function() return Within(Settings.Get("scanTarget"), 0, RUN_DAYS) end,
      set = function(days) Settings.Set("scanTarget", Within(days, 0, RUN_DAYS)) end,
      tooltip = "How deep in listing age you want a trader scan to reach: the scan bar marks it with a blue line, and "
        .. "says when a scan has gone past it. The bar runs from listings put up just now to 30 days old. At 0 it is "
        .. "off: no line and no words of it. Takes effect at the next scan." })
  end
  Switch(page, "Keep prices across reloads", "keepMarket", "On: the Market's list is saved as its last prices " ..
    "ordered it, so after a reload or a login the Market fills at once, while every price is derived again in " ..
    "the background. It adds under 1 MB to the saved data. Off: nothing of it is saved, and after a reload the " ..
    "Market fills as its prices are derived. Switching it derives every price again.")
  SettingsLib.Switch(page, { label = "Show background work", get = function() return Settings.Get(WORK) == true end,
    set = function(on)
      Settings.Set(WORK, on == true)
      Bar.Outside(on == true)
    end,
    tooltip = "On: while Guild Market works and none of its screens is up (reading your guilds' sales, working "
      .. "out prices), a small spinner at the top right of the screen says what it is doing. Off: nothing "
      .. "shows there; its screens still show their bar. It needs Follow the game's screens." })
  Frame(page)
  PartRows(page)
  Signal.Emit(SettingsPage.ROWS, page)
  SettingsLib.Section(page, "Saved data")
  Forget(page, "FORGET TRADER SCANS", SettingsPage.FORGET_SCANS, "every trader scan of this megaserver")
  Forget(page, "FORGET ALL SALES", SettingsPage.FORGET_SALES,
    "every sale and item of this megaserver, and every listing seen to go")
end

Signal.On(Loop.LOADED, Make)

GM.SettingsPage = SettingsPage
