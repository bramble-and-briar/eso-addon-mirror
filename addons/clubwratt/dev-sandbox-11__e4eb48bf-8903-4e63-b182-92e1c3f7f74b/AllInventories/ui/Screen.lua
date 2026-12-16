-- Screen: the tab's two views and how the buttons move between them. The views share the tab's one list (Rows):
--   categories   a row for each category that holds something under the source, a row for each guild with
--                listings, and CURRENCIES. Cross opens the row; Circle is the game's own Back, which closes the
--                Inventory
--   items        the category's items, or the guild's listings, under section headings. Circle goes back to the
--                categories. The left tooltip is the item as the game draws it; the right one says where it is
-- Square on either view moves to the next source (All, Banked, Characters, Storage, Listed), and its button names
-- the source a press goes to ("Show Banked"): a button says what it does, never what stands (James, 2026-12-15).
-- The source that stands is said in the list: the heading over its first row ("Showing: Banked" over the
-- categories, "Banked: <section>" over the items) and the text of an empty list. A list is made by a
-- job (Lists); until it stands the list reads READING. A tooltip is drawn for the row the player stops on, not for
-- each row passed.
--
-- The screen is on trial (SCAFFOLDING, with src/game/Health.lua). On 0.3.0 and 0.3.1 the Inventory came up empty
-- with no button working and the game had to be closed, twice, with nothing left in the log to say why. So the
-- tab and the tooltip counts are placed only where the saved root says so:
--   root.screen = build    kept on: an Inventory opened well under that build, and under every build since (a new
--                          build keeps what an earlier one earned, so an update asks no command of the player;
--                          the watch below still takes the screen off where an opening fails)
--   root.trial = seconds   on trial where the UI loads before that wall-clock time: `/ai screen on` sets it
--                          TRIAL_SECONDS ahead and reloads the UI. A game that hangs and is closed comes back
--                          past that time, so off
--   root.failed = build    an opening failed under this build (told on the load line)
-- While on, each frame reads the Inventory: shown with no list of the game's current and the tab not up for
-- EMPTY_MS, or still coming up after SHOWING_MS, is a failed opening: one line says what the Inventory holds, the
-- root is set off and the UI reloaded, which saves the log and leaves the Inventory as the game alone makes it.
--
--   Screen.Start(root)   where the root says on: the tab placed, the counts on every item tooltip switched on
--   Screen.Word(rest)    `/ai screen on`, `/ai screen off`, `/ai screen` (Main hands the word to the command)
--   Screen.HELP          the word's line under /ai help
local AI = AllInventories
local Categories, Lists, Where, Money = AI.Categories, AI.Lists, AI.Where, AI.Money
local Rows, Tab, Tips, Trust, Names, Frame, Currencies, Logger, Health = AI.Rows, AI.Tab, AI.Tips, AI.Trust,
  AI.Names, AI.Frame, AI.Currencies, AI.Logger, AI.Health

local Screen = {}

-- While the stick is held the list goes to a new row every few frames, and a full item tooltip is among the
-- costliest things the UI lays out: the old add-on's settle time, kept (BetterCharacterOverviewListActions.lua,
-- tooltipSettleMS).
Screen.SETTLE_MS = 60
-- A change of the data while the tab is up makes the view again, at most this often: a burst of slot events (a
-- deposit of everything) is one refresh. A named parameter.
Screen.REFRESH_MS = 1000

-- A trial is read once, at the UI load its command asks for, so its time has only to outlast that reload (well
-- under a minute on the console) and to be past by the time a hung game has been closed, started and logged in
-- again (minutes). Sixty seconds of wall clock; a named parameter, no measurement.
Screen.TRIAL_SECONDS = 60
-- The Inventory's scene comes up in well under a second (export 108: `the Inventory showing` to `shown` in 200 ms);
-- five seconds of showing is an opening that stopped half way, not a slow one.
Screen.SHOWING_MS = 5000
-- Shown, the Inventory has a list of its own current within the same frame; two seconds without is not a moment
-- between two of the game's steps.
Screen.EMPTY_MS = 2000

-- Lines a UI load that say how long a view took to make: the buffer is every add-on's (4,000 lines), and the first
-- views of a session are the ones that ask the game.
Screen.LINES_MOST = 40

local TAB, READING = "All Inventories", "Reading..."
local FAILED = "This list could not be made. /ai says why."
local MONEY_ICON = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_currencies.dds"
local TRADER_ICON = "EsoUI/Art/Guild/Gamepad/gp_ownership_icon_guildTrader.dds"

local view, showing = "categories", nil   -- the view asked for; the view the list holds now (nil while one is made)
local source = 1
local rowKind, rowRef = {}, {}            -- categories: each row's kind (category, guild, money) and what it names
local opened, openKind, openRef = 1, nil, nil   -- the categories row the items view was opened from
local settle, settleAt = nil, 0           -- the row a tooltip is owed for, and when
local stale, staleAt = false, 0
local scratch = {}
local categoriesGroup, itemsGroup = nil, nil
local began, beganPool, lines = 0, 0, 0   -- the view being made: when it was asked for, and the pool then
local root, build, onTrial = nil, 0, false  -- the saved root, this build, and whether the screen is on trial
local unwellSince, unwellAs = nil, nil    -- since when the Inventory has read showing or empty, and which

local function SourceName()
  return Categories.SOURCES[source].name
end

-- One line a view made: what it shows, how long the player waited and what the pool did meanwhile.
local function Made(what, rows, filled)
  if lines < Screen.LINES_MOST then
    lines = lines + 1
    local now = Frame.Clock()
    AI.Log("view: %s under %s: %d rows in %d ms (the rows drawn in %d ms), pool %.2f -> %.2f MB", what,
      SourceName(), rows, now - began, now - filled, beganPool, Logger.Pool())
  end
end

local function Blank()
  showing, settle = nil, nil
  Rows.Begin()
  Rows.End(1, READING)
  Tips.NoItem()
  Tips.NoText()
end

local function GuildRows(n)
  local kinds = Categories.Kinds(source)
  if kinds and not kinds[AI.KIND.LISTED] then
    return n
  end
  local header = "LISTED AT GUILD TRADERS"
  local place = AI.NextPlace()
  while place do
    local kind, guildId = AI.PlaceInfo(place)
    if kind == AI.KIND.LISTED then
      local listings = AI.Listings(guildId, scratch)
      if listings > 0 then
        n = n + 1
        rowKind[n], rowRef[n] = "guild", guildId
        Rows.Add(Names.Guild(guildId), TRADER_ICON, listings, nil, header)
        header = nil
      end
    end
    place = AI.NextPlace(place)
  end
  return n
end

local function FillCategories()
  local filled = Frame.Clock()
  Rows.Begin()
  local n = 0
  for c = 1, #Categories.LIST do
    local count = Lists.Count(c)
    if count > 0 or c == Categories.ALL then
      n = n + 1
      rowKind[n], rowRef[n] = "category", c
      Rows.Add(Categories.LIST[c].name, Categories.LIST[c].icon, count, nil, n == 1 and "Showing: " .. SourceName() or nil)
    end
  end
  n = GuildRows(n)
  n = n + 1
  rowKind[n], rowRef[n] = "money", 0
  Rows.Add("CURRENCIES", MONEY_ICON, nil, nil, "ACCOUNT")
  showing = "categories"
  Rows.End(math.min(opened, n))
  Made("categories", n, filled)
end

local function FillItems(select)
  local filled = Frame.Clock()
  Rows.Begin()
  local last = nil
  for i = 1, Lists.Size() do
    local _, count, name, icon, quality, section = Lists.Row(i)
    local heading = section ~= last and section or nil
    Rows.Add(name, icon, count, quality, i == 1 and SourceName() .. ": " .. tostring(section) or heading, true)
    last = section
  end
  showing = "items"
  Rows.End(math.min(select, math.max(1, Lists.Size())), "Nothing here under " .. SourceName())
  Made(openKind == "category" and Categories.LIST[openRef].name or "a guild's listings", Lists.Size(), filled)
end

local function Failed()
  Rows.Begin()
  Rows.End(1, FAILED)
end

-- The view asked for, made again from the data as it stands; the row `select` selected when it is items.
local function Show(select)
  stale = false
  Blank()
  began, beganPool = Frame.Clock(), Logger.Pool()
  if not AI.Ready() then
    stale = true -- the arrival pass is under way: the view is made when it has ended (Tick)
  elseif view == "categories" then
    Lists.Start(source, nil, nil, FillCategories, Failed)
  else
    Lists.Start(source, openKind == "category" and openRef or nil, openKind == "guild" and openRef or nil, function()
      FillItems(select or 1)
    end, Failed)
  end
end

local function Draw(index)
  if showing == "items" and index >= 1 and index <= Lists.Size() then
    local item, count = Lists.Row(index)
    local price = Lists.Price(index)
    Tips.Item(AI.ItemLink(item), count)
    Tips.Text("ITEM LOCATIONS", Where.Lines(item), price and ("Listed for " .. Currencies.Amount(price) .. " gold"))
  elseif showing == "categories" and rowKind[index] == "money" then
    local ofCharacters, ofAccount = Money.Text()
    Tips.NoItem()
    Tips.Text("CURRENCIES", ofCharacters, ofAccount ~= "" and ofAccount or nil)
  else
    Tips.NoItem()
    Tips.NoText()
  end
  Rows.Refresh() -- Select shows only on a row that opens
end

local function OnSelected(index)
  if showing then
    settle, settleAt = index or 0, Frame.Clock() + Screen.SETTLE_MS
  end
end

-- An opening that failed: told, the screen set off in the saved root, the UI reloaded (which saves the log).
local function Failed(why)
  AI.Log("screen: the Inventory did not open (%s): %s; the tab and the tooltip counts are switched off and the UI "
    .. "reloads", why, Health.Detail())
  root.screen, root.trial, root.failed = nil, nil, build
  Health.Reload()
end

-- The watch over the Inventory while the screen is on (the file's head).
local function Watch(now)
  local state = Health.Inventory()
  if state == "well" or (state == "empty" and Tab.Up()) then
    unwellSince = nil
    if onTrial then
      onTrial = false
      root.screen, root.trial, root.failed = build, nil, nil
      AI.Log("screen: the Inventory opened well under build %d: the screen is kept on; its scene's listeners as "
        .. "called: %s", build, Health.Listeners())
    end
  elseif state == "away" then
    unwellSince = nil
  else
    if unwellAs ~= state or not unwellSince then
      unwellSince, unwellAs = now, state
    end
    if now - unwellSince > (state == "showing" and Screen.SHOWING_MS or Screen.EMPTY_MS) then
      unwellSince = nil
      Failed(state == "showing" and "still coming up" or "shown with no list and no button group of the game's")
    end
  end
end

local function Tick()
  Tab.Frame()
  Watch(Frame.Clock())
  if not Tab.Up() then
    return
  end
  local now = Frame.Clock()
  if settle and now >= settleAt then
    local index = settle
    settle = nil
    Draw(index)
  end
  if stale and now >= staleAt then
    staleAt = now + Screen.REFRESH_MS
    Show(showing == "items" and Rows.Selected() or nil)
  end
end

local function Open()
  local index = Rows.Selected()
  if showing ~= "categories" or not index or rowKind[index] == "money" then
    return
  end
  opened, openKind, openRef = index, rowKind[index], rowRef[index]
  view = "items"
  Rows.Show(itemsGroup)
  Show(1)
end

local function Back()
  view = "categories"
  Rows.Show(categoriesGroup)
  Show()
end

local function NextSource()
  source = source % #Categories.SOURCES + 1
  Rows.Refresh()
  Show(1)
end

local function NextSourceName()
  return "Show " .. Categories.SOURCES[source % #Categories.SOURCES + 1].name
end

local function CanOpen()
  local index = Rows.Selected()
  return showing == "categories" and index ~= nil and rowKind[index] ~= "money"
end

local function ListMade(control)
  Rows.Make(control)
  Rows.OnSelected(OnSelected)
  local next = { key = "SECONDARY", name = NextSourceName, press = NextSource }
  categoriesGroup = Rows.Group({ { key = "PRIMARY", name = "Select", press = Open, visible = CanOpen }, next })
  itemsGroup = Rows.Group({ next }, Back)
  Trust.Own(categoriesGroup)
  Trust.Own(itemsGroup)
end

local function Entered()
  view, opened = "categories", 1
  Rows.Activate()
  Rows.Show(categoriesGroup)
  Show()
  Trust.Soon("the tab was entered")
end

local function Left()
  Lists.Stop()
  Rows.Deactivate()
  Rows.Show(nil)
  Rows.Trim()
  showing, settle, stale = nil, nil, false
  Trust.Soon("the tab was left")
end

local function Changed()
  if Tab.Up() then
    stale = true
  end
end

Screen.HELP = "/ai screen on, /ai screen off: the All Inventories tab and the tooltip counts"

function Screen.Word(rest)
  if rest == "on" then
    root.trial, root.failed = Health.Now() + Screen.TRIAL_SECONDS, nil
    AI.Say("screen: on trial; the UI reloads now. Then open the Inventory: it keeps the tab if it opens well")
    Health.Reload()
  elseif rest == "off" then
    root.screen, root.trial = nil, nil
    AI.Say("screen: off; the UI reloads now")
    Health.Reload()
  else
    AI.Say("screen: %s. /ai screen on tries the tab and the tooltip counts; /ai screen off takes them out",
      root.screen and "kept on" or onTrial and "on trial" or "off")
  end
end

function Screen.Start(savedRoot)
  root, build = savedRoot, Logger.Build()
  local kept = root.screen ~= nil
  onTrial = not kept and root.trial ~= nil and Health.Now() < root.trial
  if not (kept or onTrial) then
    return
  end
  AI.Log("screen: on (%s); the Inventory's scene has these listeners as this add-on loads: %s; the game's sort of "
    .. "listeners: %s", kept and "kept" or "on trial", Health.Listeners(), Health.Sort())
  Tips.Row(Where.Row)
  Tab.Start(TAB, { Made = ListMade, Entered = Entered, Left = Left })
  AI.RegisterForChange("screen", Changed)
  AI.Jobs.AfterFrame(AI.Guard("screen tick", Tick))
end

AI.Screen = Screen
