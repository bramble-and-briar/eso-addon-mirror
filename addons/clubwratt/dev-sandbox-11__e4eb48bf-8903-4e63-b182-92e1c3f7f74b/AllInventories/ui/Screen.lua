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
-- The search is the tab's own box over its rows (src/game/SearchBox.lua), reached as the game's own is on its tabs
-- (zo_gamepadparametricscrolllistscreen.lua:421-514): Up from the first row enters it, with no text entry, as the
-- game's Up. D-pad Right is Jump to Search's, where it is installed: the tab's search is registered with it
-- (src/game/JumpToSearch.lua), and from any row, with one row or none, it enters the search here as on the game's
-- screens and opens the text entry. The tab binds no Right of its own. Cross opens the keyboard (the game's Select);
-- Down or Back returns to the rows, Down only where there are rows to return to (the game's CanLeaveHeader). Up and
-- Down are the d-pad's and the left stick's, polled once for the rows and the search together (Rows.Steer), so a
-- Down held on the search leaves it and goes on down the rows, as on the game's own. Its text is the box's: each
-- view is made again under it, the categories counting the items whose names hold it (a guild's row its listings
-- so), the items those whose names hold it, in their order
-- and sections (Lists). One line as the search is entered, one as Jump to Search asks for the text entry, one as a
-- text is applied.
--
-- The tab and the tooltip counts are on unless switched off, by the player (`/ai screen off`: there is no settings
-- page) or by the fail-safe below. The saved root's one field says which; nothing there is on, the default:
--   root.screen = nil        on
--   root.screen = "off"      switched off by the player; `/ai screen on` puts it back
--   root.screen = "failed"   switched off by the fail-safe, the player not yet told: told once in chat at the first
--                            arrival of the next UI load, then "off"
-- Saved data of 0.3.16 and before kept the screen's state in three fields of the same root (screen = a build: on;
-- trial = a time: the player asked for it on; failed = a build: the fail-safe switched it off). Read() turns them
-- into the one field at the load and removes them. Their "off" after `/ai screen off` was the same empty root as a
-- player who never asked, so it reads on.
-- The fail-safe (with src/game/Health.lua). On 0.3.0 and 0.3.1 the Inventory came up empty with no button working
-- and the game had to be closed, twice. While on, each frame reads the Inventory: shown with no list of the game's
-- current and the tab not up for EMPTY_MS, or still coming up after SHOWING_MS, is a failed opening: one line says
-- what the Inventory holds, the root is set "failed" and the UI reloaded, which saves the log and leaves the
-- Inventory as the game alone makes it.
--
-- Another add-on's screen may sit over the tab, inside the Inventory's scene (Guild Market's Market, opened on the
-- item under the tab's cursor): it puts the Inventory's control out of sight, the tab's list and box with it, and
-- takes every group of buttons off the strip, the tab's among them, and puts each back as it goes. What only the
-- tab can take is the tab's: AllInventories.StepAside() takes the rows and the search off the pad (the d-pad and
-- the stick would move the rows under the other screen) and stops the tab's tooltips and refreshes, and returns
-- what gives them back: the cursor where it was, on the rows or the search, and the row's tooltips drawn again.
--
--   Screen.Start(root)   where the root says on: the tab placed, the counts on every item tooltip switched on
--   AllInventories.TabUp() -> true while the tab is the one shown
--   AllInventories.StepAside() -> back | nil   (above); nil where the tab is not up, or stands aside already.
--                        back() is safe to call once the Inventory has closed: the tab's leaving ended the standing
--                        aside, and it does nothing
--   Screen.Word(rest)    `/ai screen off`, `/ai screen on`, `/ai screen` (Main hands the word to the command)
--   Screen.HELP          the word's line under /ai help
local AI = AllInventories
local Categories, Lists, Where, Money = AI.Categories, AI.Lists, AI.Where, AI.Money
local Rows, Tab, Tips, Trust, Names, Frame, Currencies, Logger, Health = AI.Rows, AI.Tab, AI.Tips, AI.Trust,
  AI.Names, AI.Frame, AI.Currencies, AI.Logger, AI.Health
local Characters = AI.Characters
local SearchBox = AI.SearchBox

local Screen = {}

-- While the stick is held the list goes to a new row every few frames, and a full item tooltip is among the
-- costliest things the UI lays out: the old add-on's settle time, kept (BetterCharacterOverviewListActions.lua,
-- tooltipSettleMS).
Screen.SETTLE_MS = 60
-- A change of the data while the tab is up makes the view again, at most this often: a burst of slot events (a
-- deposit of everything) is one refresh. A named parameter.
Screen.REFRESH_MS = 1000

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
local categoriesGroup, itemsGroup, searchGroup = nil, nil, nil
local searching = false                   -- the cursor on the search box, the rows let go
local applying, applyingRows = nil, 0     -- a text applied: when, and the rows before it
local searchLines = 0
local began, beganPool, lines = 0, 0, 0   -- the view being made: when it was asked for, and the pool then
local root, on = nil, false               -- the saved root, and whether the screen is on in this UI load
local unwellSince, unwellAs = nil, nil    -- since when the Inventory has read showing or empty, and which
local aside = false                       -- another add-on's screen sits over the tab (AllInventories.StepAside)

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

-- The line of a text applied, once its view stands.
local function Applied(rows)
  if applying and searchLines < Screen.LINES_MOST then
    searchLines = searchLines + 1
    AI.Log("search: applied a text of %d characters to the %s: %d rows before, %d after, in %d ms",
      Lists.Chars(SearchBox.Text()), showing, applyingRows, rows, Frame.Clock() - applying)
  end
  applying = nil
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
      local listings, held = AI.Listings(guildId, scratch), 0
      for k = 1, listings do
        if Lists.Holds(scratch[5 * k - 4]) then
          held = held + 1
        end
      end
      if held > 0 then
        n = n + 1
        rowKind[n], rowRef[n] = "guild", guildId
        Rows.Add(Names.Guild(guildId), TRADER_ICON, held, nil, header)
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
  Applied(n)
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
  local words = SearchBox.Text()
  Rows.End(math.min(select, math.max(1, Lists.Size())), Lists.Chars(words) >= Lists.WORDS_LEAST
    and ("No item's name here holds \"" .. words .. "\"") or ("Nothing here under " .. SourceName()))
  Made(openKind == "category" and Categories.LIST[openRef].name or "a guild's listings", Lists.Size(), filled)
  Applied(Lists.Size())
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
    Lists.Start(source, nil, nil, FillCategories, Failed, SearchBox.Text())
  else
    Lists.Start(source, openKind == "category" and openRef or nil, openKind == "guild" and openRef or nil, function()
      FillItems(select or 1)
    end, Failed, SearchBox.Text())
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

-- An opening that failed: logged, the screen set off by the fail-safe in the saved root, the UI reloaded (which
-- saves the log); the player is told at the next UI load (Told).
local function Failed(why)
  AI.Log("screen: the Inventory did not open (%s): %s; the tab and the tooltip counts are switched off and the UI "
    .. "reloads", why, Health.Detail())
  root.screen = "failed"
  Health.Reload()
end

-- The watch over the Inventory while the screen is on (the file's head).
local function Watch(now)
  local state = Health.Inventory()
  if state == "away" or state == "well" or (state == "empty" and Tab.Up()) then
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
  if not Tab.Up() or aside then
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

-- Up on the first row, or Jump to Search's Right on any row: the cursor to the search box. `way` names it for the log.
local function Enter(way)
  if searching or not Tab.Up() then
    return
  end
  searching = true
  Rows.Deactivate()
  SearchBox.Focus(true)
  Rows.Show(searchGroup)
  if searchLines < Screen.LINES_MOST then
    searchLines = searchLines + 1
    AI.Log("search: entered by %s from the %s (%d rows)", way, showing or "list being made", Rows.Count())
  end
end

local function EnterByUp()
  Enter("Up")
end

local function EnterByJump()
  Enter("Jump to Search")
end

-- Jump to Search asks for the text entry on the box, as it opens it on the game's own (`/jts keyboard on`).
local function TypeByJump()
  SearchBox.Type()
  if searchLines < Screen.LINES_MOST then
    searchLines = searchLines + 1
    AI.Log("search: the text entry asked for by Jump to Search: %s", SearchBox.Typing() and "open" or "not open")
  end
end

-- The cursor back to the rows, their buttons back on the strip.
local function Leave()
  searching = false
  SearchBox.Focus(false)
  Rows.Activate()
  Rows.Show(view == "items" and itemsGroup or categoriesGroup)
end

-- Down on the search, the first move of a press or a hold (the rest of a hold moves the rows): where there are rows
-- to go to, or a view still being made.
local function SearchDown()
  if searching and (Rows.Count() > 0 or not showing) then
    Leave()
  end
end

-- Back: to the rows; from items no text left a row of, on to the categories, as Back on those items goes.
local function SearchBack()
  local none = showing == "items" and Rows.Count() == 0
  Leave()
  if none then
    Back()
  end
end

local function TextChanged()
  if Tab.Up() then
    applying, applyingRows = Frame.Clock(), Rows.Count()
    Show(view == "items" and 1 or nil)
  end
end

local function ListMade(control, box)
  Rows.Make(control)
  Rows.OnSelected(OnSelected)
  SearchBox.Make(box, TextChanged)
  Rows.Search(SearchBox.Header(), SearchDown, EnterByUp)
  local next = { key = "SECONDARY", name = NextSourceName, press = NextSource }
  categoriesGroup = Rows.Group({ { key = "PRIMARY", name = "Select", press = Open, visible = CanOpen }, next })
  itemsGroup = Rows.Group({ next }, Back)
  searchGroup = Rows.Group({ { key = "PRIMARY", name = "Select", press = SearchBox.Type } }, SearchBack, true)
  Trust.Own(categoriesGroup)
  Trust.Own(itemsGroup)
  Trust.Own(searchGroup)
end

local function Entered()
  view, opened, searching = "categories", 1, false
  SearchBox.Show(true)
  Rows.Activate()
  Rows.Steer(true)
  Rows.Show(categoriesGroup)
  Show()
  Trust.Soon("the tab was entered")
end

local function Left()
  Lists.Stop()
  SearchBox.Focus(false)
  SearchBox.Show(false)
  Rows.Deactivate()
  Rows.Steer(false)
  Rows.Show(nil)
  Rows.Trim()
  showing, settle, stale, searching, applying, aside = nil, nil, false, false, nil, false
  Trust.Soon("the tab was left")
end

function AI.TabUp()
  return Tab.Up()
end

local function BackFromAside()
  if not aside then
    return
  end
  aside = false
  Rows.Steer(true)
  if searching then
    SearchBox.Focus(true)
  else
    Rows.Activate()
  end
  settle, settleAt = Rows.Selected() or 0, Frame.Clock()
end

function AI.StepAside()
  if not Tab.Up() or aside then
    return nil
  end
  aside = true
  if searching then
    SearchBox.Focus(false)
  else
    Rows.Deactivate()
  end
  Rows.Steer(false)
  settle = nil
  return AI.Guard("back from aside", BackFromAside)
end

local function Changed()
  if Tab.Up() then
    stale = true
  end
end

Screen.HELP = "/ai screen off, /ai screen on: the All Inventories tab and the tooltip counts out, or back in"

function Screen.Word(rest)
  if rest == "on" or rest == "off" then
    root.screen = rest == "off" and "off" or nil
    if on == (rest == "on") then
      AI.Say("screen: %s already", rest)
    else
      AI.Say("screen: %s; the UI reloads now", rest)
      Health.Reload()
    end
  else
    AI.Say("screen: %s. /ai screen off takes the tab and the tooltip counts out; /ai screen on puts them back",
      on and "on" or "off")
  end
end

-- Saved data of 0.3.16 and before, read into the one field (the file's head). SCAFFOLDING for the update from
-- those builds: it goes once no saved data of theirs can remain.
local function Read(saved)
  if type(saved.screen) == "number" or saved.trial ~= nil then
    saved.screen = nil
  elseif saved.failed ~= nil and saved.screen == nil then
    saved.screen = "failed"
  end
  saved.trial, saved.failed = nil, nil
end

-- The fail-safe's word to the player, once, as the world is entered after the reload it asked for.
local function Told()
  if root.screen == "failed" then
    root.screen = "off"
    AI.Say("the Inventory did not open well with the All Inventories tab, so the tab and the tooltip counts are "
      .. "switched off. /ai screen on puts them back")
  end
end

function Screen.Start(savedRoot)
  root = savedRoot
  Read(root)
  if root.screen == "failed" then
    Characters.OnArrived(Told, "screen told")
  end
  on = root.screen == nil
  if not on then
    return
  end
  local jump = AI.JumpToSearch.Offer(EnterByJump, TypeByJump)
  AI.Log("screen: on; the Inventory's scene has these listeners as this add-on loads: %s; the game's sort of "
    .. "listeners: %s; jump to search: %s", Health.Listeners(), Health.Sort(), jump)
  Tips.Row(Where.Row)
  Tab.Start(TAB, { Made = ListMade, Entered = Entered, Left = Left })
  AI.RegisterForChange("screen", Changed)
  AI.Jobs.AfterFrame(AI.Guard("screen tick", Tick))
end

AI.Screen = Screen
