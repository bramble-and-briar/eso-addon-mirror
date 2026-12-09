-- Panel: the add-on's own box over a screen, which the question box (ui/Confirm.lua) and the item card
-- (ui/Card.lua) are made of. It is the add-on's control in the add-on's fragment, added to whatever scene is on
-- show (the add-on's own, a trader's, the inventory), with its own buttons: no dialog of the game's is asked
-- for, so none of the game's shared dialog buttons is ever built on the add-on's stack.
--
--   Panel.Open({ title, text, lines, buttons, closed })   shows the box. lines is a list of texts under the
--                              text; buttons a list of Input.Buttons specs (a spec may name "back"); closed(why)
--                              is called once when the box has gone, with the why given to Panel.Close, or
--                              "dropped" where the scene went from under it. False where it cannot be shown:
--                              a box is up already, or no screen with the game's button strip is on show
--   Panel.Close(why)           takes the box off; nothing where none is up
--   Panel.Up()                 whether a box is up
--
-- While the box is up the buttons of the screen under it are set aside as a dialog of the game's sets them
-- aside (Input.Layer), and the pad's steps end at the box, so the table under it does not move. One flow,
-- "panel", runs from the box's showing to its hiding and holds what it took (Flow.Took): the layer, the buttons,
-- the pad. It ends at the fragment's hiding, however that comes about, and gives everything back.
local GM = GuildMarket
local Guard = GM.Guard
local Signal = GM.Signal
local Flow = GM.Flow
local Loop = GM.Loop
local Controls = GM.Controls
local Scenes = GM.Scenes
local Input = GM.Input

local Panel = {}

local PANEL = "GuildMarket_Panel"
local HIDING = "panel hiding"
local UP_MS = 600000
local LINES = 14
local BACK = { 0, 0, 0, 0.92 }

local control, title, text, lines = nil, nil, nil, {}
local fragment = nil
local asked = nil           -- the box being shown: the options of Panel.Open
local flow = nil
local off = nil             -- takes the fragment off its scene
local why = nil             -- why the box is going, where Panel.Close said

local function Still()
  return false
end

local function Draw(options)
  title:SetText(options.title or "")
  text:SetText(options.text or "")
  for i = 1, LINES do
    local line = options.lines and options.lines[i]
    lines[i]:SetHidden(line == nil)
    if line ~= nil then
      lines[i]:SetText(line)
    end
  end
end

local function TakeStep(started)
  flow = started
  local layer, close = Input.Layer()
  Flow.Took(started, close)
  Flow.Took(started, (Input.Buttons("panel", asked.buttons or {}, layer)))
  Flow.Took(started, Input.Pad(control, "vertical", "the panel", Still, Still))
  Flow.Took(started, Input.Pad(control, "horizontal", "the panel", Still, Still))
  Draw(asked)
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
    local was, options, reason = flow, asked, why or "dropped"
    flow, asked, why, off = nil, nil, nil, nil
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
  if asked or not Input.Shown() then
    return false
  end
  asked, why = options, nil
  local remove = Scenes.Over(fragment)
  if not flow then
    -- The scene took no fragment, or the showing threw: nothing is up and nothing is held.
    asked = nil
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
  control = Controls.Named(PANEL)
  title, text = control:GetNamedChild("Title"), control:GetNamedChild("Text")
  for i = 1, LINES do
    lines[i] = control:GetNamedChild("L" .. i)
  end
  control:GetNamedChild("Back"):SetColor(BACK[1], BACK[2], BACK[3], BACK[4])
  fragment = Scenes.Fragment(control, "the panel", OnFragment)
end)

GM.Panel = Panel
