-- Actions: where a feature declares an action on a row, and the part that shows the actions of a place as
-- buttons for the row under the cursor. To add an action, write one file under features/<name>/ that calls
-- Actions.Declare once, and name its id in the `actions` list of each place of ui/Nav.lua where it belongs.
--
--   Actions.Declare({
--     id     = "buy",
--     label  = "Buy",                                 -- or function(row, place) return text end
--     button = "tertiary",                            -- one of Actions.BUTTONS
--     shows  = function(row, place) return IsHere(row) end,   -- left out: wherever there is a row
--     run    = function(row, place) Flow.Start("buy", row) end,
--     rowless = false,                                -- true: it shows and runs with no row under the cursor
--   })
--
-- An action with no button (button left out) sits in no place: it is run by its id alone,
-- Actions.Get(id).run(row, place), by whatever feature hands it a row; no place of Nav names it.
--
-- An ENTRY of a row's Actions list is an action declared with menu = true in place of a button (label, shows and
-- run as above). A place lists its entries, in the order shown, in its `menu` beside its `actions`; D-pad Left on
-- one of its rows opens the list (ui/Page.lua), as the game's own gamepad screens offer a row's actions in a list
-- titled "Actions" (SI_GAMEPAD_INVENTORY_ACTION_LIST_KEYBIND, its parametric list: A Select, B Cancel). A later
-- entry is one Actions.Declare and one word in a place's `menu`.
--
-- row is the row under the cursor, as the view's reading handed it over. place tells where the player is:
-- place.name (the place of Nav), place.view, place.given (what the place was opened with), place.host (the game
-- scene the screen sits inside, nil for the add-on's own scene). run starts a flow, or opens a place with
-- Shell.Open(name, given). A press of the primary button on a row is not an action: it is the place's `press`
-- in Nav.
--
--   Actions.Get(id)                   the action, or nil
--   Actions.Fault(id)                 nil where the action of that id may stand in a place's list; else the
--                                     fault in words, for Nav.Check: an action nobody declared, one with no
--                                     button (it is run by its id alone, and sits in no place), or an entry of
--                                     the Actions list (it goes in a place's menu)
--   Actions.Show(ids, place, rowOf, seenOf)   puts the buttons of these actions on the strip and returns what
--                                     takes them off. rowOf() gives the row under the cursor that a press acts on,
--                                     nil with none. seenOf(), where given, gives the row drawn under the cursor,
--                                     which may be one rowOf does not give yet (Held, below); left out, it is
--                                     rowOf's. A button is in sight and named for the row drawn: while its
--                                     action's shows(row, place) is true
--   Actions.Refresh()                 the row under the cursor changed, or its facts: every button asks shows and
--                                     label again, and a press held is settled at the next frame (Held)
--   Actions.Press(label, applies, run)   a press of the place's own on the row under the cursor, for the place whose
--                                     actions are on the strip (ui/Page.lua: the primary button, the row's Actions
--                                     list), as a press of its actions: run(row) where rowOf gives a row that
--                                     applies(row) holds true for, held where only the row drawn is (Held). False
--                                     where nothing was done, or run returned false
--   Actions.Rested()                  the cursor has come to rest on a row, its tooltip laid (ui/Page.lua): one
--                                     `ui U30` line for each button whose state on the strip is at odds with its
--                                     action's shows for that row (a press of it would be lost or refused)
--   Actions.Offers(ids, place, row)   whether the row's Actions list would hold an entry (the strip's hint asks)
--   Actions.Menu(ids, place, row)     opens the Actions list of the row: the entries of these ids that show for it,
--                                     each by its label, in the side panel (ui/Panel.lua), the cursor on the first;
--                                     A runs the one under the cursor once the panel has gone, B closes it. False
--                                     where no entry shows or the panel cannot be shown
--
-- Held. A press of a button in sight for the row drawn under the cursor that rowOf does not give yet (the Market's
-- kept list, put back at once and read again behind it: ui/Page.lua's Kept), an action's or the place's own
-- (Actions.Press), is held, one at most, and acted on once rowOf gives that row: at the next frame after an
-- Actions.Refresh (Page's at the landing), asked again whether it applies to the row as the fresh list has it, so
-- nothing costs gold or changes his lists on a row the reading has not confirmed. Where the row is no longer under the
-- cursor by then, or the press no longer applies to it, the press is let go and he is told why; a later press takes
-- its place and he is told so, the same press by its other door or again is held once; the place left lets it go
-- with no word. One `ui U28` line as a press is held, one as it is done or let go. His console lands the Market's
-- kept list 1.1 to 2.2 s after his return (console.log 123154-126080, ui U20), the row's tooltip beside it all the
-- while; with the buttons hidden until then, the game dropped a press before any of the add-on's code (James,
-- 2026-12-20: "sometimes, with a highlighted row, I see the tooltip for it. It doesn't execute like when I hold Square
-- to view the listings"; "I think the same issue happens with holding square or pressing X too"). A press that
-- reaches a button whose action does not show for the row now does nothing and writes one `ui U29` line.
--
-- shows and run are entered from the game's strip through Guard (Input.Buttons guards each).
local GM = GuildMarket
local Guard = GM.Guard
local Log = GM.Log
local Alert = GM.Alert
local Events = GM.Events
local Input = GM.Input
local Panel = GM.Panel

local Actions = {}

Actions.MENU = "Actions"        -- the list's title, the game's own word for it

-- The buttons an action may sit on, as plain words: X or A is "primary" (free only where the place has no
-- press), Square "secondary", Triangle "tertiary", Square held "quaternary", Triangle held "quinary", and a
-- click of the left stick. Back, the shoulders and the triggers belong to the shell, and the right stick's click
-- to the page's filter row (Clear Filters, as at the game's own trader).
Actions.BUTTONS = { "primary", "secondary", "tertiary", "quaternary", "quinary", "left stick" }

local buttons = {}
for i = 1, #Actions.BUTTONS do
  buttons[Actions.BUTTONS[i]] = true
end

local actions = {}
local refresh = nil     -- refreshes the group on the strip now, nil with none
local group = nil       -- the group on the strip now, for Actions.Rested and Press: { place, specs, ids, on, drawn, rowOf, seenOf }
local held = nil        -- the press held for a row drawn but not confirmed (Held): { label, place, row, rowOf, seenOf, applies, run }

function Actions.Declare(action)
  if type(action) ~= "table" or type(action.id) ~= "string" then
    error("Actions.Declare takes a table with an id", 2)
  end
  if actions[action.id] then
    error("Actions.Declare: the action \"" .. action.id .. "\" is declared already", 2)
  end
  if action.button ~= nil and not buttons[action.button] then
    error("Actions.Declare: the action \"" .. action.id .. "\" sits on no button of Actions.BUTTONS", 2)
  end
  if action.menu ~= nil and (action.menu ~= true or action.button ~= nil) then
    error("Actions.Declare: the action \"" .. action.id .. "\" is an entry of the Actions list (menu = true) and has no button", 2)
  end
  if type(action.run) ~= "function" or (type(action.label) ~= "string" and type(action.label) ~= "function") then
    error("Actions.Declare: the action \"" .. action.id .. "\" needs a label and a run function", 2)
  end
  actions[action.id] = action
end

function Actions.Get(id)
  return actions[id]
end

function Actions.Fault(id)
  local action = actions[id]
  if not action then
    return "names the action \"" .. tostring(id) .. "\", which nobody declared"
  elseif action.menu then
    return "names the action \"" .. id .. "\" among its actions, which is an entry of the Actions list: it goes in the place's menu"
  elseif not action.button then
    return "names the action \"" .. id .. "\", which has no button: it is run by its id alone, and sits in no place"
  end
  return nil
end

-- The ids of every action declared, in order by id: for Nav.Check, which finds an action that sits in no place. An
-- entry of the Actions list is left out: it sits in a place's menu, which a feature fills as it loads.
function Actions.Ids()
  local ids = {}
  for id, action in pairs(actions) do
    if not action.menu then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids)
  return ids
end

local function Label(action, row, place)
  if type(action.label) == "function" then
    return action.label(row, place)
  end
  return action.label
end

local function Shows(action, row, place)
  return (row ~= nil or action.rowless == true) and (action.shows == nil or action.shows(row, place) == true)
end

local function Let(why)
  local h = held
  held = nil
  Alert.Tell("ui U28", h.label .. " was not done: " .. why .. ".")
end

-- The press held, at the next frame after a refresh: done where rowOf gives its row now, waiting while that row is
-- still drawn and not confirmed, else let go (Held).
local settle, unsettle = Events.Timer("a press held for its row", function()
  local h = held
  local row = h and h.rowOf()
  if not h or (row == nil and h.seenOf() == h.row) then
    return
  elseif row ~= h.row then
    Let("the row it was held on is no longer under the cursor")
  elseif not h.applies(row) then
    Let("it no longer applies to that row")
  else
    held = nil
    Log.Add("ui U28", "%s held at %s on the row %s: done, its list read again has landed", h.label,
      tostring(h.place.name), tostring(row))
    h.run(row)
  end
end)

-- A press on the row under the cursor: run where rowOf gives a row it applies to, held where only the row drawn is
-- one it applies to (Held). False where nothing was done, or run returned false.
local function Take(place, rowOf, seenOf, label, applies, run)
  local row, seen = rowOf(), seenOf()
  if applies(row) then
    return run(row) ~= false
  elseif row ~= nil or seen == nil or not applies(seen) then
    return false
  elseif held and held.label == label and held.row == seen then
    return true                 -- (the same press by its other door, or again: held once)
  elseif held then
    Let(label .. " was pressed after it")
  end
  held = { label = label, place = place, row = seen, rowOf = rowOf, seenOf = seenOf, applies = applies, run = run }
  Log.Add("ui U28", "%s pressed at %s on the row %s before its list read again landed: held for it", label,
    tostring(place.name), tostring(seen))
  return true
end

-- One button of the strip for one action at one place.
local function Spec(action, place, rowOf, seenOf)
  local Seen = seenOf or rowOf
  return {
    button = action.button,
    name = function()
      return Label(action, Seen(), place)
    end,
    shown = function()
      return Shows(action, Seen(), place)
    end,
    run = function()
      local seen = Seen()
      if not Take(place, rowOf, Seen, Label(action, seen, place), function(r) return Shows(action, r, place) end,
        function(r) action.run(r, place) end) then
        Log.Add("ui U29", "%s pressed at %s on the row %s: it does not show for that row now, nothing done",
          tostring(Label(action, seen, place)), tostring(place.name), tostring(seen))
      end
    end,
  }
end

function Actions.Show(ids, place, rowOf, seenOf)
  local specs, shown = {}, {}
  for i = 1, #(ids or {}) do
    local action = actions[ids[i]]
    if action then
      specs[#specs + 1] = Spec(action, place, rowOf, seenOf)
      shown[#specs] = action.id
    end
  end
  local undo, again, on, drawn = Input.Buttons("action", specs)
  local mine = { place = place, specs = specs, ids = shown, on = on, drawn = drawn, rowOf = rowOf, seenOf = seenOf or rowOf }
  refresh, group, held = again, mine, nil
  return function()
    if refresh == again then
      refresh, group, held = nil, nil, nil
      unsettle()
    end
    undo()
  end
end

function Actions.Press(label, applies, run)
  local g = group
  return g ~= nil and Take(g.place, g.rowOf, g.seenOf, label, applies, run)
end

function Actions.Refresh()
  if refresh then
    refresh()
  end
  if held then
    settle(0)
  end
end

function Actions.Rested(row)
  local g = group
  if not (g and g.on()) then
    return
  end
  for i = 1, #g.specs do
    local wants, drawn = g.specs[i].shown() == true, g.drawn(i) == true
    if wants ~= drawn then
      Log.Add("ui U30", "the cursor rests on the row %s at %s: the button %s (%s) is %s, but its action %s for the row",
        tostring(row), tostring(g.place.name), g.specs[i].button, g.ids[i], drawn and "in sight" or "hidden",
        wants and "shows" or "does not show")
    end
  end
end

-- Whether a row's Actions list would hold an entry: what the strip's hint for it asks (no table made).
function Actions.Offers(ids, place, row)
  for i = 1, #(ids or {}) do
    local action = actions[ids[i]]
    if action and action.menu and (action.shows == nil or action.shows(row, place) == true) then
      return true
    end
  end
  return false
end

function Actions.Menu(ids, place, row)
  if Panel.Up() then
    return true                 -- (the press came by its other door too, the list already up: taken, nothing more)
  end
  local entries, lines = {}, {}
  for i = 1, #(ids or {}) do
    local action = actions[ids[i]]
    if action and action.menu and #entries < Panel.PICK_MOST and (action.shows == nil or action.shows(row, place) == true) then
      entries[#entries + 1] = action
      lines[#entries] = Label(action, row, place)
    end
  end
  if not entries[1] then
    return false
  end
  local chosen = nil
  return Panel.Open({ side = true, title = Actions.MENU, text = "", lines = lines, pick = true,
    buttons = {
      { button = "primary", name = "Select", run = function()
        chosen = entries[Panel.Picked()]
        Panel.Close("chosen")
      end },
      { button = "back", name = "Cancel", run = function() Panel.Close("cancelled") end },
    },
    -- The entry runs once the panel has gone and the screen's buttons are back, as the game's own list runs its
    -- choice after its dialog has closed.
    closed = function(why)
      if why == "chosen" and chosen then
        Guard.Call("the Actions list's " .. chosen.id, chosen.run, row, place)
      end
    end,
  })
end

GM.Actions = Actions
