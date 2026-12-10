-- Panel: the add-on's own panel over a screen, which the question box (ui/Confirm.lua) and the item card
-- (ui/Card.lua) are made of. It is the add-on's control in the add-on's fragment, added to whatever scene is on
-- show (the add-on's own, a trader's, the inventory), with its own buttons: no dialog of the game's is asked
-- for, so none of the game's shared dialog buttons is ever built on the add-on's stack. Two places, one panel up
-- at a time: the box at the centre (GuildMarket_Panel: a title, a text and up to LINES lines), and the side
-- panel at the left, where the game's own gamepad dialogs sit, the screen in sight beside it (GuildMarket_Side:
-- a title and a text).
--
--   Panel.Open({ title, text, lines, buttons, closed, side })   shows the panel. lines is a list of texts under
--                              the text (the box only); buttons a list of Input.Buttons specs (a spec may name
--                              "back"); closed(why) is called once when the panel has gone, with the why given to
--                              Panel.Close, or "dropped" where the scene went from under it; side true puts it at
--                              the side. False where it cannot be shown: a panel is up already, no screen with the
--                              game's button strip is on show, or the strip's buttons are set aside by another now
--                              (Input.Layers: one "ui:" line)
--   Panel.Close(why)           takes the panel off; nothing where none is up
--   Panel.Up()                 whether a panel is up
--
-- While the panel is up the buttons of the screen under it are set aside as a dialog of the game's sets them
-- aside (Input.Layer), and the pad's steps end at the panel, so the table under it does not move. One flow,
-- "panel", runs from the panel's showing to its hiding and holds what it took (Flow.Took): the layer, the
-- buttons, the pad. It ends at the fragment's hiding, however that comes about, and gives everything back.
--
-- In the log, "ui:" lines: the panel up, where, with the strip's layers and whether its buttons are on the strip;
-- each change of either while it is up (looked at every WATCH_MS); the panel down, with why.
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

local Panel = {}

local PLACES = {             -- by place's name: its control, its lines, its name in the log
  box = { control = "GuildMarket_Panel", lines = 14, says = "box" },
  side = { control = "GuildMarket_Side", lines = 0, says = "side panel" },
}
local HIDING = "panel hiding"
local UP_MS = 600000
local WATCH_MS = 250
local BACK = { 0, 0, 0, 0.92 }

local places = {}           -- by place's name: { name (the log's), control, title, text, lines, fragment }
local asked = nil           -- the panel being shown: the options of Panel.Open
local at = nil              -- its place
local flow = nil
local off = nil             -- takes the fragment off its scene
local why = nil             -- why the box is going, where Panel.Close said

local function Still()
  return false
end

local function Draw(place, options)
  place.title:SetText(options.title or "")
  place.text:SetText(options.text or "")
  local lines = place.lines
  for i = 1, #lines do
    local line = options.lines and options.lines[i]
    lines[i]:SetHidden(line == nil)
    if line ~= nil then
      lines[i]:SetText(line)
    end
  end
end

-- Says, while the panel is up, each change of the strip's layers and of whether its buttons are on the strip.
local function Watch(layer, on)
  local layers, there = Input.Layers(), on()
  Log.Add("ui", "the %s \"%s\" is up: the strip's layers %s (its own is %s), its buttons on the strip: %s",
    at.name, tostring(asked.title), layers, layer - 1, tostring(there))
  return Events.Every("the panel's watch", WATCH_MS, function()
    local nowLayers, nowThere = Input.Layers(), on()
    if nowLayers ~= layers or nowThere ~= there then
      layers, there = nowLayers, nowThere
      Log.Add("ui", "the %s: the strip's layers are now %s, its buttons on the strip: %s", at.name, layers, tostring(there))
    end
  end)
end

local function TakeStep(started)
  flow = started
  local layer, close = Input.Layer()
  Flow.Took(started, close)
  local off, _, on = Input.Buttons("panel", asked.buttons or {}, layer)
  Flow.Took(started, off)
  Flow.Took(started, Watch(layer, on))
  Flow.Took(started, Input.Pad(at.control, "vertical", "the panel", Still, Still))
  Flow.Took(started, Input.Pad(at.control, "horizontal", "the panel", Still, Still))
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
    local was, options, reason, name = flow, asked, why or "dropped", at.name
    flow, asked, at, why, off = nil, nil, nil, nil, nil
    if was then
      Signal.Emit(HIDING)
      if not was.ended then
        Flow.Cancel(was, "hidden")
      end
    end
    Log.Add("ui", "the %s is down (%s): the strip's layers %s", name, reason, Input.Layers())
    if options.closed then
      Guard.Call("a panel's closing", options.closed, reason)
    end
  end
end

function Panel.Open(options)
  if asked or not Input.Shown() then
    return false
  end
  if Input.Layers() > 0 then
    Log.Add("ui", "the panel \"%s\" is not put up: the strip's buttons are set aside by another (%s layer(s))",
      tostring(options.title), Input.Layers())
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

function Panel.Close(reason)
  if asked and off then
    why = reason or "closed"
    off()
  end
end

function Panel.Up()
  return asked ~= nil
end

Signal.Declare(HIDING)
Flow.Step("panel: take", TakeStep)
Flow.Step("panel: up", UpStep)
Flow.Define("panel", { "panel: take", "panel: up" }, { whileRunning = "replace" })

Signal.On(Loop.LOADED, function()
  for name, spec in pairs(PLACES) do
    local control = Controls.Named(spec.control)
    local place = { name = spec.says, control = control, lines = {},
      title = control:GetNamedChild("Title"), text = control:GetNamedChild("Text") }
    for i = 1, spec.lines do
      place.lines[i] = control:GetNamedChild("L" .. i)
    end
    control:GetNamedChild("Back"):SetColor(BACK[1], BACK[2], BACK[3], BACK[4])
    place.fragment = Scenes.Fragment(control, "the " .. place.name, OnFragment)
    places[name] = place
  end
end)

GM.Panel = Panel
