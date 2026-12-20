-- Shell: shows a place of Nav on the add-on's one screen, either as the add-on's own scene (from the main menu,
-- the inventory, anywhere a scene may be shown) or as a fragment inside a scene of the game's that must stay on
-- show (a guild trader's: any scene shown over it ends the visit on the console). It holds the places open now
-- (a press opens one more, Back returns; a place of the overlay on show takes its place: Nav's `overlay`), the
-- tabs, where he was, and everything the screen takes from the game. Each place shown writes "the place <name>
-- is shown at depth <n>": the same depth for a swap within an overlay, one more for a place opened over another.
-- The line above the table is the tabs at the first place; in an overlay whose pages Nav lists (Nav.Lenses) it is
-- those pages as tabs, each by its place's `lens`, the one on show lit, and the place's note at the line's right
-- end (Nav.Note: the guild a guild's pages are of); there the shoulders move one page along the list and stop at its ends, the page moved to
-- given what this one was given and shown on its first row. Any other place shows its title.
--
--   Shell.Home(host)               an ordinary opening: the tab he left, the cursor on its first row
--   Shell.Open(name, given, options)   opens the place of that name with what it is given (its reading finds it
--                                  in ask.given; given.words fills the search box). With no screen up it
--                                  shows the screen on that place: a tab place becomes the tab he is on, the
--                                  cursor on its first row unless options.cursor says where it lands; any other
--                                  is a detour, and the tab he left is kept for the next Home. With the screen up
--                                  it opens over the place on show, and Back returns to the row he pressed.
--                                  options.host names a host (below): the screen opens inside it, or not at
--                                  all where its scene is not on show. With no host named it opens inside
--                                  whichever declared host's scene is on show, else as the add-on's own scene.
--                                  options.cursor is a word for the reading (ask.cursor).
--                                  False where it could not open
--   Shell.Host(name, { scene = sceneName, cover = function(take) end, first = true })   declares a game scene
--                                  the screen may sit inside. cover puts the scene's own controls out of sight
--                                  and records what puts each back with take(undo, value), of the shared
--                                  pieces (ui/Cover) and the screen's own; the shell runs those as the screen
--                                  goes, before the scene's own fragments begin to hide. While the screen is up
--                                  inside, the host's scene is watched for its hiding: with `first`, ahead of
--                                  the game's own listeners (Scenes.Watch's `first`, at a cost to every other
--                                  listener of that scene), so the host's screen is given back before the game
--                                  hears the hiding; without it after them, and the cover's pieces of input
--                                  find the scene hiding and leave them to the game
--   Shell.Back()                   one place back; from the first place inside a host, closes the screen
--   Shell.Close()                  inside a host: takes the screen off, and the host's own screen is back
--   Shell.Place()                  the opening on show ({ name, view, given, host }); nil with no screen up
--   Shell.Row()                    the row under the cursor; nil with none
--   Shell.Again(cursor)            asks the reading of the place on show again: the cursor and the window hold
--                                  still, or with cursor "top" the table shows its top, the cursor on its first row
--   Shell.Down() -> words or nil   how the screen went down as its host's scene began to hide, once, for the line
--                                  the host's hiding writes (features/diag/Trail): "given back" or "still held:
--                                  ..."; nil where it was not up inside the host then. That way down writes no
--                                  line of its own
--   Shell.Beside()                 lays again, at once, what the place on show last laid in the tooltip beside the
--                                  screen (a header's sentence, a row's tooltip), after a host's own screen laid
--                                  its own there; clears it where the place laid none
--   Shell.Aside(ended) -> layer, back   puts the screen out of sight for what the add-on shows in its place inside
--                                  the same scene (an item's preview). No scene and no fragment changes, so the
--                                  screen is not down: the place on show, its rows and cursor, the host's cover
--                                  and the flow stay as they are, and no "screen hiding" is told. The control and
--                                  the backdrop go out of sight (Scenes.Aside), the strip's buttons are set aside
--                                  under a layer (Input.Layer) and the pad's steps move nothing. Returns the layer,
--                                  for the buttons of what stands in the screen's place, and back(), which brings
--                                  the screen back as it was. Where the shell itself must bring it back (the screen
--                                  goes down, a place is opened, Back or a tab is pressed by code) it first calls
--                                  ended(why) once, so the owner gives back what it put on the layer, and then
--                                  brings it back. Nil and why where it cannot: no screen up, the screen aside
--                                  already, or the strip's buttons set aside by another now (Input.Layers: its pop
--                                  would take the layer)
--   Shell.Warn(text)               a standing warning (markup, or nil for none) at the right end of the tabs' line
--                                  on the tabs (the Market, the Scans, the Trades), where a place's note stands on
--                                  its own pages; drawn at once where a tab is on show, and at each tab shown
--
-- Where the cursor stands as a place comes (James, 2026-12-09: "As far as the cursor rule, just do whatever you think
-- is reasonable"; the rule recommended to him): Back from a place he opened returns him to the row he pressed (the
-- stack keeps it); every other arrival, a tab by L1/R1, the screen opened, arriving at a trader, a UI reload,
-- starts on the first row with the table at its top; an opening that names an item lands on it (options.cursor).
--
-- Giving back. From the screen's showing to its hiding one flow, "screen", is running, and everything taken is
-- recorded on it with Flow.Took: the bar, the pad, the host's cover, in its own scene the scene manager's answer on
-- a mount (Scenes.KeepOnMount: a preview dismounts him, and the dismount or a remount may come after the preview is
-- gone, so the answer holds for as long as the scene shows; inside a host the game's own answer stands), and for
-- the place on show its buttons, its filters' handlers and its reading. A change of place gives the place's things back early (Flow.Give) and takes
-- the next place's. The flow ends at the HIDING of the scene on show (the add-on's own scene, the host's, or the
-- fragment's own when the screen is closed inside a host), and Flow runs every undo still held, newest first,
-- each guarded. So no path out, and no throw, leaves anything held. As it goes down one line says by which path
-- and reads the game's own tables (Input.Held) for anything taken since the showing that is still there:
--   "ui: the screen is down (<path>): input, strip and layer given back" (or "still held: <what>")
-- but for the way down at its host's scene hiding, whose words go into that hiding's own line (Shell.Down).
-- and a press that reaches the screen while it is not in sight writes one line a UI load ("a press reached the
-- screen out of sight ...").
--
-- Leaving. Where Back leaves the scene (the first place, in the add-on's own scene) the button on the strip is
-- the game's own default Back, and the game's code shows the scene under. The shell shows only its own scene
-- (the Push in Shell.Open) and never hides one. Inside a host, Back at the first place takes the fragment off: no scene
-- changes. Where the showing itself throws, everything is given back and the game's Back is left on the strip.
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Flow = GM.Flow
local Loop = GM.Loop
local Controls = GM.Controls
local Scenes = GM.Scenes
local Input = GM.Input
local Choices = GM.Choices
local Nav = GM.Nav
local Views = GM.Views
local Actions = GM.Actions
local Bar = GM.Bar
local Page = GM.Page

local Shell = {}

local SCREEN = "GuildMarket_Screen"
local SCENE = "GuildMarketScreen"
local HIDING = "screen hiding"
local PLACE = "place shown"     -- (name): a place is shown, before its page is entered (features/diag/Steps)
local UP_MS = 600000            -- the wait of the flow's last step; it waits again each time this runs out
local ON, OFF = "|cFFFFFF", "|c8A8A8A"

local hosts = {}                -- by name: { name, scene, cover }
local stack, depth = {}, 0      -- the openings, the first place first
local host = nil                -- the host the screen sits inside now; nil in the add-on's own scene
local flow = nil                -- the flow of the showing under way
local handles, held = {}, 0     -- what the place on show took, as handles of the flow
local fragment, tabsLabel, noteLabel, barWords = nil, nil, nil, nil
local offInside = nil           -- takes the fragment off the host's scene
local rescue = nil              -- takes the game's Back off again, after a showing that threw
local going = nil               -- the words of the way out the add-on asked for (Back, Shell.Close), until down
local mark = nil                -- Input's mark as the showing began: what was taken since is the screen's
local told = false              -- a press that reached the screen out of sight was written, this UI load
local down = nil                -- how it went down at its host's scene hiding, until Shell.Down reads it
local aside = nil               -- the screen out of sight for what stands in its place: { undo, ended }
local warning = nil             -- Shell.Warn's text, nil with none

local EnterPlace

local function TakeForPlace(undo, value)
  if undo then
    held = held + 1
    handles[held] = Flow.Took(flow, undo, value)
  end
end

-- The shell brings an aside screen back itself: its owner hears why first and gives back what it put on the
-- layer (its own way back runs then), and whatever is still aside is brought back after.
local function Return(why)
  local was = aside
  if not was then
    return
  end
  if was.ended then
    Guard.Call("what stood in the screen's place", was.ended, why)
  end
  if aside == was then
    aside = nil
    was.undo()
  end
end

local function LeavePlace()
  Return("another place")
  stack[depth].seek = Page.Under()
  Page.Passing()
  for i = held, 1, -1 do
    Flow.Give(flow, handles[i])
    handles[i] = nil
  end
  held = 0
end

-- Opens a place over the one on show; a place of the same overlay as the one on show takes its place instead
-- (Nav's `overlay`), so Back from it returns to the place the overlay was opened over.
local function Push(entry)
  LeavePlace()
  local overlay = Nav.Place(entry.name).overlay
  if not (overlay and overlay == Nav.Place(stack[depth].name).overlay) then
    depth = depth + 1
  end
  stack[depth] = entry
  EnterPlace()
end

local function Pressed(row)
  local from = stack[depth]
  local place = Nav.Place(from.name)
  local press = Nav.Press(place, row, Views.Get(place.view))
  if press.run then
    Actions.Get(press.run).run(row, from)     -- (a press that runs an action opens no place: Nav)
    return
  end
  local opened = Nav.Place(press.open)
  local landOnRow = press.cursor == "row"
  Push({ name = opened.name, view = opened.view, host = from.host,
    given = Nav.Filter(press, row, Views.Get(place.view), from.given),
    cursor = not landOnRow and press.cursor or nil, seek = landOnRow and row or nil })
end

local function Tab(n)
  local tabs = Nav.Tabs()
  local at = 1
  for i = 1, #tabs do
    if tabs[i] == stack[1].name then
      at = i
    end
  end
  local name = tabs[(at - 1 + n) % #tabs + 1]
  LeavePlace()
  stack[1] = { name = name, view = Nav.Place(name).view, host = stack[1].host }
  Choices.Set("shell", "tab", name)
  EnterPlace()
end

-- A press that reaches the screen while it is not in sight: one line a UI load, the place and what stood up.
local function Reached(what)
  local control = Controls.Named(SCREEN)
  if told or (flow and fragment:IsShowing() and not control:IsHidden()) then
    return
  end
  told = true
  Log.Add("ui U17", "a press reached the screen out of sight (%s): the place %s, its flow %s, the fragment %s, the control %s",
    what, flow and tostring(stack[depth].name) or "none", flow and "up" or "down",
    fragment:IsShowing() and "showing" or "hidden", control:IsHidden() and "hidden" or "in sight")
end

-- The page n along the list of the overlay on show (Nav.Lenses), in the place of the one on show: the same
-- subject (what this page was given), on its first row. Nothing at an end of the list.
local function Lens(n)
  local from = stack[depth]
  local lenses = Nav.Lenses(Nav.Place(from.name).overlay)
  for i = 1, #lenses do
    local to = lenses[i] == from.name and Nav.Place(lenses[i + n])
    if to then
      Push({ name = to.name, view = to.view, host = from.host, given = from.given })
      return
    end
  end
end

local BACK = { { button = "back", run = function() Reached("Back") Shell.Back() end } }
local TABS = {
  { button = "left shoulder", silent = true, run = function() Reached("a tab") Tab(-1) end },
  { button = "right shoulder", silent = true, run = function() Reached("a tab") Tab(1) end },
}
local LENSES = {
  { button = "left shoulder", silent = true, run = function() Reached("a lens") Lens(-1) end },
  { button = "right shoulder", silent = true, run = function() Reached("a lens") Lens(1) end },
}

-- The words of a row of tabs: each name's place by its word under `word`, the one on show lit.
local function TabWords(names, word, place)
  local text = ""
  for i = 1, #names do
    local tab = Nav.Place(names[i])
    text = text .. (i > 1 and "    " or "") .. (tab == place and ON or OFF) .. tostring(tab[word]) .. "|r"
  end
  return text
end

-- The line above the table: the tabs with the one he is on lit, and Shell.Warn's warning at its right end; in an overlay, its pages as tabs, and the place's
-- note at the line's right end (James, 2026-12-11: "the guild name in the title is on the right side"); else the
-- title of a place that is no tab, with its note where it has one (the district a Stalls page is of). The bar's words, which stand at that end too, move left of the note by its width
-- and a gap, and back to the end where there is none.
local NOTE_GAP = 40
local function DrawTabs(place, entry)
  local text, note = place.title or "", nil
  local lenses = place.overlay and Nav.Lenses(place.overlay)
  if depth == 1 and place.tab then
    text, note = TabWords(Nav.Tabs(), "tab", place), warning
  elseif lenses then
    text, note = TabWords(lenses, "lens", place), Nav.Note(place, entry.given)
  else
    note = Nav.Note(place, entry.given)
  end
  tabsLabel:SetText(text)
  noteLabel:SetText(note or "")
  barWords:ClearAnchors()
  barWords:SetAnchor(BOTTOMRIGHT, barWords:GetParent(), TOPRIGHT, note and -(noteLabel:GetTextWidth() + NOTE_GAP) or 0,
    -4)
end

function EnterPlace()
  local entry = stack[depth]
  local place = Nav.Place(entry.name)
  DrawTabs(place, entry)
  if depth > 1 or host then
    TakeForPlace((Input.Buttons("shell", BACK)))
  else
    TakeForPlace(Input.BackLeaves())
  end
  if depth == 1 and place.tab and #Nav.Tabs() > 1 then
    TakeForPlace((Input.Buttons("shell tabs", TABS)))
  elseif place.overlay and Nav.Lenses(place.overlay) then
    TakeForPlace((Input.Buttons("shell lenses", LENSES)))
  end
  Signal.Emit(PLACE, entry.name)
  Log.Add("ui U17", "the place %s is shown at depth %s%s", entry.name, depth,
    type(host) == "table" and " inside " .. tostring(host.name) or "")
  Guard.Call("the place " .. entry.name, Page.Enter, place, entry, TakeForPlace, Pressed)
end

-- The one way down, whichever path took it: the flow ends and gives back all it took, newest first, and one line
-- says by which path and whether the game's own tables still hold anything the screen took.
local function OnHiding(path, quiet)
  if rescue then
    rescue()
    rescue = nil
  end
  local was = flow
  if not was then
    return
  end
  Return("the screen went down (" .. path .. ")")
  stack[depth].seek = Page.Under()      -- for the screen shown again over the same stack (another scene went)
  flow, held = nil, 0
  Signal.Emit(HIDING)
  if not was.ended then
    Flow.Cancel(was, "hidden")
  end
  host = nil
  if offInside then
    local off = offInside
    offInside = nil
    off()
  end
  local left = Input.Held(mark)
  local words = #left == 0 and "input, strip and layer given back" or "still held: " .. table.concat(left, ", ")
  if quiet then
    down = words
  else
    Log.Add("ui U17", "the screen is down (%s): %s", path, words)
  end
  going = nil
end

-- A scene's hiding, in words: whose, and the scene that follows where the game has one.
local function SceneHiding(whose)
  local next = Scenes.Next()
  return whose .. " scene hiding" .. (next and " for " .. next or "")
end

-- A step of the pad: none while the screen is aside, so the rows under what stands in its place hold still.
local function Step(move, n)
  if aside then
    return false
  end
  Reached("a step")
  return move(n)
end

-- The first step of the flow: everything the screen takes as it comes up.
local function TakeStep(started)
  flow = started
  Bar.Screen(SCREEN .. "Bar")
  Flow.Took(started, Bar.Screen, nil)
  local screen = Controls.Named(SCREEN)
  Flow.Took(started, Input.Pad(screen, "vertical", "the screen",
    function() return Step(Page.Vertical, 1) end, function() return Step(Page.Vertical, -1) end))
  Flow.Took(started, Input.Pad(screen, "horizontal", "the screen",
    function() return Step(Page.Side, 1) end, function() return Step(Page.Side, -1) end))
  if host then
    local whose = "the " .. tostring(host.name) .. "'s"
    local unwatch = Scenes.Watch(host.scene, "the host's scene", function(state)
      if state == "hiding" then
        OnHiding(SceneHiding(whose), true)
      end
    end, host.first)
    if unwatch then
      Flow.Took(started, unwatch)
    end
    host.cover(function(undo, value)
      Flow.Took(started, undo, value)
    end)
  else
    Flow.Took(started, Scenes.KeepOnMount(SCENE))
  end
  EnterPlace()
  return Flow.NEXT
end

-- The last step: up until the hiding is told.
local function UpStep(_, _, signal)
  if signal == HIDING then
    return Flow.NEXT
  end
  return Flow.Wait(UP_MS, HIDING)
end

local function OnShowing()
  if flow or depth == 0 then
    return
  end
  held, mark = 0, Input.Mark()
  local started = Flow.Start("screen", stack)
  if started and not started.ended then
    return
  end
  -- The showing threw: Flow has given everything back. The player still needs a way out.
  flow, held = nil, 0
  if host then
    host = nil
  else
    rescue = Input.BackLeaves()
  end
end

local function OnFragment(state)
  if state == "showing" then
    OnShowing()
  elseif state == "hiding" then
    OnHiding(going or "taken off by the game")
  end
end

local function OnScene(state)
  if state == "hiding" then
    OnHiding(SceneHiding("its own"))
  end
end

-- The host whose scene is on show: the one named, or with none named any that was declared. So a place opened
-- while a host's scene is up goes inside it whoever asked, and never over it as a scene.
local function HostOnShow(name)
  if name then
    local named = hosts[name]
    return named and Scenes.Showing(named.scene) and named or nil
  end
  for _, declared in pairs(hosts) do
    if Scenes.Showing(declared.scene) then
      return declared
    end
  end
  return nil
end

function Shell.Host(name, description)
  if type(description) ~= "table" or type(description.scene) ~= "string" or type(description.cover) ~= "function" then
    error("Shell.Host takes a name and { scene = text, cover = function(take) }", 2)
  end
  hosts[name] = { name = name, scene = description.scene, cover = description.cover, first = description.first == true }
end

function Shell.Open(name, given, options)
  local place = Nav.Place(name)
  if not place then
    error("Shell.Open: \"" .. tostring(name) .. "\" is no place of Nav", 2)
  end
  Loop.Need()                 -- (he has turned to the add-on: what waited for that begins)
  local entry = { name = name, view = place.view, given = given, cursor = options and options.cursor or nil }
  if flow then
    entry.host = stack[depth].host
    Push(entry)
    return true
  end
  local wanted = HostOnShow(options and options.host)
  if options and options.host and not wanted then
    return false
  end
  for i = depth, 2, -1 do
    stack[i] = nil
  end
  stack[1], depth, host = entry, 1, wanted
  entry.host = wanted and wanted.name or nil
  if place.tab then
    Choices.Set("shell", "tab", name)
  end
  if not host then
    -- Pushed, so the game's Back returns to the menu it was opened over; over the world the game's manager
    -- keeps nothing under it.
    SCENE_MANAGER:Push(SCENE)
    return true
  end
  -- Inside a host the fragment shows at once, within this call; a showing that threw has given everything back.
  local off = Scenes.Inside(fragment)
  if flow then
    offInside = off
    return true
  end
  off()
  return false
end

function Shell.Home(hostName)
  local tabs = Nav.Tabs()
  local tab = Choices.Get("shell", "tab", tabs[1])
  local place = Nav.Place(tab)
  if not (place and place.tab) then
    tab = tabs[1]
  end
  if not tab then
    return false
  end
  return Shell.Open(tab, nil, { host = hostName })
end

function Shell.Back()
  if not flow then
    return
  end
  Return("Back")
  if depth > 1 then
    LeavePlace()
    stack[depth] = nil
    depth = depth - 1
    EnterPlace()
  elseif host then
    going = "Back at the first place"
    Shell.Close()
  end
end

function Shell.Close()
  if flow and host and offInside then
    going = going or "closed by the add-on"
    local off = offInside
    offInside = nil
    off()
  end
end

function Shell.Place()
  return flow and stack[depth] or nil
end

function Shell.Row()
  return flow and Page.Row() or nil
end

function Shell.Again(cursor)
  if flow then
    Page.Again(cursor)
  end
end

function Shell.Aside(ended)
  if not flow then
    return nil, "no screen up"
  elseif aside then
    return nil, "the screen is aside already"
  elseif Input.Layers() > 0 then
    return nil, "the strip's buttons are set aside by another"
  end
  local unhide = Scenes.Aside(fragment, Controls.Named(SCREEN))
  local layer, pop = Input.Layer()
  local entry = { ended = ended }
  entry.undo = function()
    pop()
    unhide()
  end
  aside = entry
  return layer, function()
    if aside == entry then
      aside = nil
      entry.undo()
    end
  end
end

function Shell.Down()
  local words = down
  down = nil
  return words
end

function Shell.Beside()
  Page.Relay()
end

function Shell.Warn(text)
  warning = text
  local entry = flow and stack[depth]
  if entry and tabsLabel then
    DrawTabs(Nav.Place(entry.name), entry)
  end
end

Signal.Declare(HIDING)
Signal.Declare(PLACE)
Flow.Step("screen: take", TakeStep)
Flow.Step("screen: up", UpStep)
Flow.Define("screen", { "screen: take", "screen: up" }, { whileRunning = "replace" })

Signal.On(Loop.LOADED, function()
  Page.Start(SCREEN)
  tabsLabel, noteLabel = Controls.Named(SCREEN .. "Tabs"), Controls.Named(SCREEN .. "Note")
  barWords = Controls.Named(SCREEN .. "BarLabel")
  fragment = Scenes.Fragment(Controls.Named(SCREEN), "the screen", OnFragment)
  Scenes.Scene(SCENE, fragment, "the screen's scene", OnScene)
end)

GM.Shell = Shell
