-- Panel: the add-on's own panel over a screen, which the question box (ui/Confirm.lua) and the item card
-- (ui/Card.lua) are made of, the Actions list of a row (ui/Actions.lua's Menu) and the Market's Filters panel
-- (features/market/Panel.lua). It is the add-on's control in
-- the add-on's fragment, added to whatever scene is on show (the add-on's own, a trader's, the inventory), with its
-- own buttons: no dialog of the game's is asked for, so none of the game's shared dialog buttons is ever built on
-- the add-on's stack. Two places, one panel up at a time: the box at the centre (GuildMarket_Panel: a title, a text
-- and up to 14 lines), and the side panel at the left, where the game's own gamepad dialogs sit, the screen in
-- sight beside it (GuildMarket_Side: a title, a text and Panel.PICK_MOST lines in sight, each with a value at its
-- right where one is given; a longer list scrolls with its cursor).
--
--   Panel.Open({ title, text, lines, values, dim, buttons, closed, side, pick, at, left, right })
--                              shows the panel. lines is a list of texts
--                              under the text; buttons a list of Input.Buttons specs (a spec may name "back");
--                              closed(why) is called once when the panel has gone, with the why given to
--                              Panel.Close, or "dropped" where the scene went from under it; side true puts it at
--                              the side. pick true (the side only): the lines are a list to choose from, the
--                              cursor on the first, the pad's up and down moving it and the game's box round the
--                              line under it (ui/FocusBox.lua), as the game's own gamepad lists mark theirs; at:
--                              the line the cursor starts on. values (the side only): a text at the right of each
--                              line, as a dropdown of the game's shows its choice, drawn dim where dim[i] is true.
--                              left, right: what the pad's step left and right does on a list to choose from
--                              (each returns true where something changed), else nothing.
--                              False where it cannot be shown: a panel is up already, no screen with the
--                              game's button strip is on show, or the strip's buttons are set aside by another now
--                              (Input.Layers); one ui U27 line says which, with the panel's title
--   Panel.Relist(options)      the panel up now shows these title, text, lines, values, dim, at, left and right in
--                              place of its own (its buttons and closed stay), the cursor on `at` (else the first),
--                              and its buttons ask their names again: one panel goes from a list to another with
--                              no hiding between. False where none is up
--   Panel.Type(line, text, done)   the keyboard on a line of the side panel's list: an edit box over the line's
--                              value holding text, focused (on a console the game's keyboard opens on it); as it
--                              loses focus (the keyboard closed, Enter, the panel going) done(text) is called
--                              once with what it holds. False where no list is up
--   Panel.Close(why)           takes the panel off; nothing where none is up
--   Panel.Refresh()            the panel's buttons ask their names, shown and enabled again
--   Panel.Up()                 whether a panel is up
--   Panel.Picked()             the line under the cursor of a list to choose from (its place in the whole list);
--                              nil with none up
--   Panel.PICK_MOST            the lines of the side panel in sight, 12
--
-- While the panel is up the buttons of the screen under it are set aside as a dialog of the game's sets them
-- aside (Input.Layer), and the pad's steps end at the panel, so the table under it does not move. One flow,
-- "panel", runs from the panel's showing to its hiding and holds what it took (Flow.Took): the layer, the
-- buttons, the pad. It ends at the fragment's hiding, however that comes about, and gives everything back.
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Flow = GM.Flow
local Loop = GM.Loop
local Events = GM.Events
local Controls = GM.Controls
local Scenes = GM.Scenes
local Input = GM.Input
local FocusBox = GM.FocusBox

local Panel = {}

Panel.PICK_MOST = 12
local PICK_HEIGHT = 44       -- the box round a line to choose from: its 40 high and the 4 to the next (Screen.xml)
local TYPE_WIDTH = 250      -- the edit box over a line's value: the value's own width (Screen.xml)

local PLACES = {             -- by place's name: its control, its lines, its name in the log
  box = { control = "GuildMarket_Panel", lines = 14, says = "box" },
  side = { control = "GuildMarket_Side", lines = Panel.PICK_MOST, says = "side panel", box = true },
}
local HIDING = "panel hiding"
local UP_MS = 600000
local BACK = { 0, 0, 0, 0.92 }

local places = {}           -- by place's name: { name (the log's), control, title, text, lines, fragment }
local asked = nil           -- the panel being shown: the options of Panel.Open
local at = nil              -- its place
local flow = nil
local buttons = nil         -- what refreshes the panel's buttons on the strip (Input.Buttons), while it is up
local off = nil             -- takes the fragment off its scene
local why = nil             -- why the box is going, where Panel.Close said
local picked = nil          -- the line under the cursor of a list to choose from
local top = 1               -- the list's line drawn first, where the list is longer than the panel's lines
local typing = nil          -- while the keyboard is on a line: what takes the edit box's handlers off

local function Still()
  return false
end

-- The list's first line in sight: the window follows the cursor, a list no longer than the lines from the top.
local function Window(place)
  local shown, count = #place.lines, #(asked.lines or {})
  if picked and picked < top then
    top = picked
  elseif picked and picked > top + shown - 1 then
    top = picked - shown + 1
  end
  top = math.max(1, math.min(top, count - shown + 1))
end

-- The box round the line under the cursor of a list to choose from; none on a panel that is no such list.
local function DrawPick(place)
  if not place.box then
    return
  end
  local line = picked and place.lines[picked - top + 1]
  if line then
    FocusBox.Round(place.box, line, line, PICK_HEIGHT)
  else
    place.box:SetHidden(true)
  end
end

local function Draw(place, options)
  place.title:SetText(options.title or "")
  place.text:SetText(options.text or "")
  Window(place)
  local lines, values = place.lines, place.values
  for i = 1, #lines do
    local n = top + i - 1
    local line = options.lines and options.lines[n]
    lines[i]:SetHidden(line == nil)
    if line ~= nil then
      lines[i]:SetText(line)
    end
    local value = line ~= nil and options.values and options.values[n] or nil
    if values then
      values[i]:SetHidden(value == nil)
      if value ~= nil then
        values[i]:SetText(value)
        Controls.Color(values[i], options.dim and options.dim[n] and "dim" or "selected")
      end
    end
  end
  DrawPick(place)
end

-- The cursor of a list to choose from, a line down (n 1) or up (n -1); false at either end.
local function Pick(n)
  local to = picked and picked + n
  if not to or to < 1 or to > #asked.lines then
    return false
  end
  picked = to
  Draw(at, asked)
  if buttons then
    buttons()                   -- (a button may show for one line and not another)
  end
  return true
end

local function Side(way)
  return function()
    local fn = asked and asked[way]
    return fn ~= nil and fn() == true
  end
end

local function TakeStep(started)
  flow = started
  local layer, close = Input.Layer()
  Flow.Took(started, close)
  local off, refresh = Input.Buttons("panel", asked.buttons or {}, layer)
  Flow.Took(started, off)
  buttons = refresh
  local pick = asked.pick and #asked.lines > 0
  Flow.Took(started, Input.Pad(at.control, "vertical", "the panel", pick and function() return Pick(1) end or Still,
    pick and function() return Pick(-1) end or Still))
  Flow.Took(started, Input.Pad(at.control, "horizontal", "the panel", pick and Side("right") or Still,
    pick and Side("left") or Still))
  picked, top = pick and math.max(1, math.min(asked.at or 1, #asked.lines)) or nil, 1
  Draw(at, asked)
  return Flow.NEXT
end

local function UpStep(_, _, signal)
  if signal == HIDING then
    return Flow.NEXT
  end
  return Flow.Wait(UP_MS, HIDING)
end

local function OnFragment(state)
  if state == "showing" and asked and not flow then
    local started = Flow.Start("panel", asked)
    if not started or started.ended then
      flow = nil
    end
  elseif state == "hiding" and asked then
    if typing then
      typing()
    end
    local was, options, reason = flow, asked, why or "dropped"
    flow, asked, at, why, off, picked, buttons = nil, nil, nil, nil, nil, nil, nil
    if was then
      Signal.Emit(HIDING)
      if not was.ended then
        Flow.Cancel(was, "hidden")
      end
    end
    if options.closed then
      Guard.Call("a panel's closing", options.closed, reason)
    end
  end
end

function Panel.Open(options)
  local refused = asked and "a panel is up already" or not Input.Shown() and "no screen with the button strip is on show"
    or Input.Layers() > 0 and ("the strip's buttons are set aside by another (" .. Input.Layers() .. " layers)") or nil
  if refused then
    Log.Add("ui U27", "the panel \"%s\" was not shown: %s", tostring(options.title), refused)
    return false
  end
  asked, at, why = options, places[options.side and "side" or "box"], nil
  local remove = Scenes.Over(at.fragment)
  if not flow then
    -- The scene took no fragment, or the showing threw: nothing is up and nothing is held.
    asked, at = nil, nil
    remove()
    return false
  end
  off = remove
  return true
end

function Panel.Relist(options)
  if not asked or not flow then
    return false
  end
  for _, name in ipairs({ "title", "text", "lines", "values", "dim", "at", "left", "right" }) do
    asked[name] = options[name]
  end
  local pick = asked.pick and #(asked.lines or {}) > 0
  picked, top = pick and math.max(1, math.min(asked.at or 1, #asked.lines)) or nil, 1
  Draw(at, asked)
  Panel.Refresh()
  return true
end

function Panel.Type(line, text, done)
  local edit = at and at.edit
  local shown = edit and picked and line - top + 1
  if not shown or shown < 1 or shown > #at.lines or typing then
    return false
  end
  edit:ClearAnchors()
  edit:SetAnchor(RIGHT, at.lines[shown], RIGHT, 0, 0)
  edit:SetWidth(TYPE_WIDTH)
  edit:SetText(text or "")
  edit:SetHidden(false)
  if at.values then
    at.values[shown]:SetHidden(true)
  end
  local offEnter, offLost
  typing = function()
    typing = nil
    offEnter()
    offLost()
    if edit:HasFocus() then
      edit:LoseFocus()          -- (the panel going while the keyboard is up: the keyboard goes with it)
    end
    local typed = edit:GetText()
    edit:SetHidden(true)
    Guard.Call("the panel's typed line", done, typed)
  end
  offEnter = Controls.On(edit, "OnEnter", "the panel's keyboard", function() edit:LoseFocus() end)
  offLost = Controls.On(edit, "OnFocusLost", "the panel's keyboard", function()
    if typing then
      typing()
    end
  end)
  edit:TakeFocus()
  return true
end

function Panel.Close(reason)
  if asked and off then
    why = reason or "closed"
    off()
  end
end

-- The panel's buttons ask their names, shown and enabled again (a box's hold that has run out); nothing with none up.
function Panel.Refresh()
  if asked and buttons then
    buttons()
  end
end

function Panel.Up()
  return asked ~= nil
end

function Panel.Picked()
  return picked
end

Signal.Declare(HIDING)
Flow.Step("panel: take", TakeStep)
Flow.Step("panel: up", UpStep)
Flow.Define("panel", { "panel: take", "panel: up" }, { whileRunning = "replace" })

Signal.On(Loop.LOADED, function()
  for name, spec in pairs(PLACES) do
    local control = Controls.Named(spec.control)
    local place = { name = spec.says, control = control, lines = {},
      title = control:GetNamedChild("Title"), text = control:GetNamedChild("Text"),
      box = spec.box and control:GetNamedChild("Box") or nil, edit = control:GetNamedChild("Edit") }
    place.values = control:GetNamedChild("V1") and {} or nil
    for i = 1, spec.lines do
      place.lines[i] = control:GetNamedChild("L" .. i)
      if place.values then
        place.values[i] = control:GetNamedChild("V" .. i)
      end
    end
    control:GetNamedChild("Back"):SetColor(BACK[1], BACK[2], BACK[3], BACK[4])
    place.fragment = Scenes.Fragment(control, "the " .. place.name, OnFragment)
    places[name] = place
  end
end)

GM.Panel = Panel
