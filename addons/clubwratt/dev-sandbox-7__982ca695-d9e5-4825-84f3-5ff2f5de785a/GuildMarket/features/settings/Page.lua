-- SettingsPage: the add-on's page in the game's Settings > Add-Ons, through game/SettingsLib.
--
--   STATUS               "Read Now": asks for the guilds' history to be read now (SettingsPage.READ); its tooltip
--                        says what is kept and when history was last read (capture/History's "history read")
--   TSC PRICES           "Latest Version": asks for the outside price table's page (SettingsPage.OUTSIDE); its
--                        tooltip says the table's state (game/Tsc, facts/Outside, capture/Outside)
--   Scan on arrival      the setting scanOnArrival
--   Gold frame: profit at least    the setting frameGold, gold, shown in thousands (1K to 100K)
--   Gold frame: percent at least   the setting framePercent, percent (0 to 100 by 5)
--   FORGET TRADER SCANS  "Forget", pressed twice within ARM_S seconds: SettingsPage.FORGET_SCANS
--   EXPORT LOG           "Export": game/Logger ships the log, as /gm export does
--   FORGET ALL SALES     "Forget", pressed twice within ARM_S seconds: SettingsPage.FORGET_SALES
--
-- The rows are the feature specification's section 12 (R/features/spec.md); Preview at a trader went with the
-- preview. A row's setting is read and set by its name in facts/Settings, whose owner declares it (the rules'
-- builder the gold frame's, the trader feature scanOnArrival): the page declares none, and a setting nobody
-- declared has no row. A change is saved at once and the page reads every row back from what is saved. A button whose doing is
-- another module's emits its signal and does nothing more:
--
--   SettingsPage.READ           "read history pressed"
--   SettingsPage.OUTSIDE        "outside page pressed"
--   SettingsPage.FORGET_SCANS   "forget scans pressed"
--   SettingsPage.FORGET_SALES   "forget sales pressed"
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
local Saved = GM.Saved
local Settings = GM.Settings
local Items = GM.Items
local Traders = GM.Traders
local Outside = GM.Outside
local Tsc = GM.Tsc
local History = GM.History
local HistoryReader = GM.HistoryReader
local Copying = GM.Copying

local SettingsPage = {}

SettingsPage.READ = "read history pressed"
SettingsPage.OUTSIDE = "outside page pressed"
SettingsPage.FORGET_SCANS = "forget scans pressed"
SettingsPage.FORGET_SALES = "forget sales pressed"
Signal.Declare(SettingsPage.READ)
Signal.Declare(SettingsPage.OUTSIDE)
Signal.Declare(SettingsPage.FORGET_SCANS)
Signal.Declare(SettingsPage.FORGET_SALES)

local TITLE = "Guild Market"
local ARM_S = 10
local GOLD_K_LEAST, GOLD_K_MOST = 1, 100
local PERCENT_MOST = 100

local floor = math.floor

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
    "history: %s%s; %s. Read Now reads at once what the game holds, and asks the game again for a guild set aside.",
    Text.Count(Items.Count()), Text.Count(seen), Text.Count(whole), Text.Count(listings),
    History.Reading() and "being read now; " or "",
    readAt and ("last read " .. Text.Ago(Clock.Seconds() - readAt)) or "not read since the game loaded",
    HistoryReader.Status() or "you are in no guild")
end

-- The outside table's state, for the TSC PRICES row's tooltip.
local function OutsideState()
  local state = Tsc.State()
  local items, _, at = Outside.Copy()
  return Text.Format("TSC Price Fetcher is %s%s. %s%s Latest Version opens the page of its latest published " ..
    "version, so you can tell whether yours is it.", state == "absent" and "not loaded" or state,
    Outside.Live() and ", its table read live" or "",
    items and Text.Format("A copy of %s items is kept, taken %s.", Text.Count(items),
      at and Text.Ago(Clock.Seconds() - at) or "at a time not kept") or "No copy is kept.",
    Copying.Walking() and " A new copy is being taken." or "")
end

local armed = {}

-- A forget: the first press arms it, a second within ARM_S seconds emits its signal.
local function Forget(signal)
  return {
    press = function()
      local now = Clock.Seconds()
      if armed[signal] and now - armed[signal] <= ARM_S then
        armed[signal] = nil
        Signal.Emit(signal)
      else
        armed[signal] = now
      end
    end,
    text = function()
      if armed[signal] and Clock.Seconds() - armed[signal] <= ARM_S then
        return "Press Again"
      end
      return "Forget"
    end,
  }
end

local function Switch(page, label, name, tooltip)
  if Declared(name) then
    SettingsLib.Switch(page, { label = label, tooltip = tooltip, get = function() return Settings.Get(name) == true end,
      set = function(on) Settings.Set(name, on) end })
  end
end

local function Frame(page)
  local frame = "A row of the Market is framed in gold, a super deal, where its listing is a deal of confidence 70 " ..
    "or more on an item that sells within a week, and"
  if Declared("frameGold") then
    SettingsLib.Slider(page, { label = "Gold frame: profit at least", min = GOLD_K_LEAST, max = GOLD_K_MOST, step = 1,
      unit = "K", tooltip = frame .. " its profit is at least this, in thousands of gold.",
      get = function() return Within(Settings.Get("frameGold") / 1000, GOLD_K_LEAST, GOLD_K_MOST) end,
      set = function(k) Settings.Set("frameGold", Within(k, GOLD_K_LEAST, GOLD_K_MOST) * 1000) end })
  end
  if Declared("framePercent") then
    SettingsLib.Slider(page, { label = "Gold frame: percent at least", min = 0, max = PERCENT_MOST, step = 5,
      unit = "%", tooltip = frame .. " its profit is at least this share of the listing's price. 0: any share.",
      get = function() return Within(Settings.Get("framePercent"), 0, PERCENT_MOST) end,
      set = function(percent) Settings.Set("framePercent", Within(percent, 0, PERCENT_MOST)) end })
  end
end

local function Make()
  local page = SettingsLib.Page(TITLE)
  if not page then
    return
  end
  SettingsLib.Button(page, { label = "STATUS", text = "Read Now", tooltip = Kept,
    press = function() Signal.Emit(SettingsPage.READ) end })
  SettingsLib.Button(page, { label = "TSC PRICES", text = "Latest Version", tooltip = OutsideState,
    press = function() Signal.Emit(SettingsPage.OUTSIDE) end })
  Switch(page, "Scan on arrival", "scanOnArrival", "On: at a guild trader's stall the Market goes up over the " ..
    "trader and scans the store by itself. Off: the Market still goes up; a scan begins only on Scan Trader. At a " ..
    "guild store opened from a banker nothing begins by itself.")
  Frame(page)
  local scans, sales = Forget(SettingsPage.FORGET_SCANS), Forget(SettingsPage.FORGET_SALES)
  SettingsLib.Button(page, { label = "FORGET TRADER SCANS", text = scans.text, press = scans.press,
    tooltip = "Drop every trader scan of this megaserver. Press twice within ten seconds." })
  SettingsLib.Button(page, { label = "EXPORT LOG", text = "Export", press = Logger.Export,
    tooltip = "Send the buffered log to the LibConsoleLogger receiver." })
  SettingsLib.Button(page, { label = "FORGET ALL SALES", text = sales.text, press = sales.press,
    tooltip = "Drop every sale and item of this megaserver, and every listing seen to go. Press twice within ten " ..
      "seconds." })
end

Signal.On(Loop.LOADED, Make)

GM.SettingsPage = SettingsPage
