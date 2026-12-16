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
--   Actions.Show(ids, place, rowOf)   puts the buttons of these actions on the strip and returns what takes
--                                     them off. rowOf() gives the row under the cursor, nil with none. A button
--                                     is in sight while its action's shows(row, place) is true
--   Actions.Refresh()                 the row under the cursor changed: every button asks shows and label again
--   Actions.Offers(ids, place, row)   whether the row's Actions list would hold an entry (the strip's hint asks)
--   Actions.Menu(ids, place, row)     opens the Actions list of the row: the entries of these ids that show for it,
--                                     each by its label, in the side panel (ui/Panel.lua), the cursor on the first;
--                                     A runs the one under the cursor once the panel has gone, B closes it. False
--                                     where no entry shows or the panel cannot be shown
--
-- shows and run are entered from the game's strip through Guard (Input.Buttons guards each).
local GM = GuildMarket
local Guard = GM.Guard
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

-- One button of the strip for one action at one place.
local function Spec(action, place, rowOf)
  local function Row()
    local row = rowOf()
    return row, row ~= nil or action.rowless == true
  end
  return {
    button = action.button,
    name = function()
      if type(action.label) == "function" then
        return action.label(rowOf(), place)
      end
      return action.label
    end,
    shown = function()
      local row, fits = Row()
      return fits and (action.shows == nil or action.shows(row, place) == true)
    end,
    run = function()
      local row, fits = Row()
      if fits and (action.shows == nil or action.shows(row, place) == true) then
        action.run(row, place)
      end
    end,
  }
end

function Actions.Show(ids, place, rowOf)
  local specs = {}
  for i = 1, #(ids or {}) do
    local action = actions[ids[i]]
    if action then
      specs[#specs + 1] = Spec(action, place, rowOf)
    end
  end
  local undo, again = Input.Buttons("action", specs)
  refresh = again
  return function()
    if refresh == again then
      refresh = nil
    end
    undo()
  end
end

function Actions.Refresh()
  if refresh then
    refresh()
  end
end

local function Label(action, row, place)
  if type(action.label) == "function" then
    return action.label(row, place)
  end
  return action.label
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
