-- Steps: at each step that begins or ends something of the add-on's, the step is put on the trail
-- (features/diag/Trail), and one line is written where no other says it, so that a crash, or the game closed from
-- the console's home screen, leaves the next UI load a `start:` line ending at the last step the game's own last
-- write held. James, 2026-12-12: "pretty much at every important transition, you should log something". Nothing
-- here asks the game to write: the game writes the saved data itself at every loading screen and as certain menus
-- close (the main menu, a trader's screen), and that write carries the trail as it stands.
--
-- Each step is heard at the earliest signal of what it begins, before that work:
--
--   main menu scene (state)    the game's main menu showing (before the menu walks its entries), shown, hiding,
--                              hidden (James, 2026-12-12: "make sure to track when we open the main menu (we add
--                              the market button and hotkey holy triangle)")
--   menu market added          the Market's entry added to the main menu (once a UI load, at the load)
--   menu market held put       the Market's held button put among the menu's own buttons (once a UI load, at the
--                              load: the menu's screen shows it and takes it off with its own)
--   menu market asked          the Market asked for from the main menu (before the screen is asked for)
--   flow began: screen, panel  the Market's screen asked up; the add-on's panel asked up (a question, a card, the
--                              Actions list)
--   place shown (name)         a place (a page, an item's overlay) shown, before its page is entered
--   screen hiding              the Market down
--   trader opening, trader left   the game opened a trader; the trader left
--   flow began/ended: scan     a scan began; a scan ended (whole or stopped: the scan's own lines say which)
--   buy list round, flow step  the Buy List's round begun; ended where its flow reaches a step of another part, or
--                              ends
--   flow began/ended: history fill   the sales fill begun and ended (the flow's name: no file of the fill is read)
--   index begun, index settled the index's making begun (a round of its sweep asked) and ended
--   flow began: buy; purchase pending; purchase booked   a purchase begun, set pending, booked
--   own listing posted, own listing cancelled   a listing made, cancelled
--   flow began: preview, lookup   an item's preview asked; the Market asked for on an item
--
-- The question its lines answer, while the support log is on (base/Log.On): where did the add-on stand when the
-- game last wrote, before it went down?
--   step J01: the Market asked for from the main menu
-- one line a step that no other line tells, never one a row or a frame. The trail is kept either way.
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Loop = GM.Loop
local Trail = GM.Trail

local Steps = {}

local find = string.find

local BUYLIST = "^buylist:"     -- the Buy List's round's steps (features/buylist's BuyRound.STEPS)

local inBuyList = nil           -- the flow whose last step reached was one of the Buy List's round's
local buyFlow = nil             -- the flow the Buy List's round runs in, from its signal to its end
local indexing = false          -- a round of the index's sweep was begun and has not settled

local MENU = { showing = "the main menu showing", shown = "the main menu shown", hiding = "the main menu hiding",
  hidden = "the main menu hidden" }

-- A step: marked where `mark`, said where `say` while the support log is on. `step` is the trail's number of it.
local function Step(step, mark, say)
  if mark then
    Trail.Mark(step)
  end
  if say and Log.On() then
    Log.Add("step J01", "%s", Trail.Words(step))
  end
end

local steps = nil               -- the trail's numbers by its words, made at the load

-- The trail's number of a step, by its words; the table made at the first ask, once every file has run.
local function Number(words)
  if not steps then
    steps = {}
    local n = 1
    while Trail.Words(n) do
      steps[Trail.Words(n)] = n
      n = n + 1
    end
  end
  local n = steps[words]
  if not n then
    error("Steps: the trail has no step \"" .. words .. "\"", 2)
  end
  return n
end

-- A signal heard as a step.
local function Hear(signal, words, mark, say)
  local step = Number(words)
  Signal.On(signal, function()
    Step(step, mark, say)
  end)
end

-- The flows heard: by name, the step as it begins and as it ends (false: none), and whether each is marked and
-- said here.
local FLOWS = {
  screen = { "the Market's screen asked up", false, true, true },
  panel = { "the add-on's panel asked up", false, true, true },
  scan = { "a scan began", "a scan ended", false, false },
  ["history fill"] = { "the sales fill begun", "the sales fill ended", true, false },
  buy = { "a purchase begun", false, true, true },
  preview = { "an item's preview asked", false, true, false },
  lookup = { "the Market asked for on an item", false, true, false },
}
local began, ended = {}, {}     -- the flows' numbers, by name

local function FlowBegan(name)
  local spec = FLOWS[name]
  if spec then
    Step(began[name], spec[3], spec[4])
  end
end

local function FlowStep(name, label)
  if find(label, BUYLIST) then
    inBuyList = name
  elseif buyFlow == name then
    buyFlow = nil
    Step(Number("the Buy List's round ended"), true, false)
  end
end

local function FlowEnded(name)
  if inBuyList == name then
    inBuyList = nil
  end
  if buyFlow == name then
    buyFlow = nil
    Step(Number("the Buy List's round ended"), true, false)
  end
  local spec = FLOWS[name]
  if spec and ended[name] then
    Step(ended[name], spec[3], false)
  end
end

local heard = false
Signal.On(Loop.LOADED, function()
  if heard then
    return
  end
  heard = true
  for name, spec in pairs(FLOWS) do
    began[name], ended[name] = Number(spec[1]), spec[2] and Number(spec[2]) or nil
  end
  -- (features/menu's entry is made by a hearer of the load placed after this one.)
  Hear("menu market added", "the Market's entry added to the main menu", true, true)
  Hear("menu market held put", "the Market's held button put on the main menu", true, true)
  Hear("menu market asked", "the Market asked for from the main menu", false, true)
  Signal.On("main menu scene", function(state)
    local words = MENU[state]
    if words then
      Step(Number(words), true, true)
    end
  end)
  Hear("trader opening", "the game opened a trader", false, true)
  Hear("trader left", "the trader left", false, false)
  Hear("screen hiding", "the Market down", false, false)
  local round = Number("the Buy List's round begun")
  Signal.On("buy list round", function()
    buyFlow = inBuyList           -- (the round's first step was reached just before: its flow)
    Step(round, false, true)
  end)
  Hear("purchase pending", "the purchase set pending", false, true)
  Hear("purchase booked", "the game's answer to the purchase", false, false)
  Hear("own listing posted", "a listing made", true, false)
  Hear("own listing cancelled", "a listing cancelled", true, false)
  local place = Number("a place shown")
  Signal.On("place shown", function(name)
    Trail.Place(name)
    Step(place, true, false)
  end)
  Signal.On("index begun", function(sweep)
    if sweep then
      indexing = true
      Step(Number("the index's making begun"), true, true)
    end
  end)
  Signal.On("index settled", function()
    if indexing then
      indexing = false
      Step(Number("the index's making ended"), true, true)
    end
  end)
  Signal.On("flow began", FlowBegan)
  Signal.On("flow step", FlowStep)
  Signal.On("flow ended", FlowEnded)
end)

GM.Steps = Steps
