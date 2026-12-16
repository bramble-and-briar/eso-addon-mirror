-- Confirm: the add-on's own question. A question with two answers, shown as the side panel (ui/Panel.lua) at the
-- left of whatever screen is up, where the game's own gamepad dialogs ask theirs, the screen in sight beside it,
-- with its own two buttons. No dialog of the game's is asked for.
--
--   Confirm.Ask({ name, title, text, yes, no, answer, holdMs })   asks. yes and no are the two buttons' words
--                        ("Buy", "Cancel"; no is on the game's Back key); answer(result) is called exactly once,
--                        with "yes", "no" (the Back button), or "dropped" where the screen went from under the question. Returns true where
--                        it was asked; false where it could not be (another box is up, or no screen is on show):
--                        then answer is never called. holdMs: a box the add-on raises by itself, not at a press
--                        of his, takes its yes only that long after it was asked: a press before then does
--                        nothing and the box stays up, so a press meant for the screen before it answers
--                        nothing. Meanwhile its yes is greyed and counts the seconds left, "Buy (1)" (James,
--                        2026-12-12: "show the timer on the buy button, grayed out until it's ready"; the wait is
--                        this hold, the add-on's own: console.log 75380-75398, "the box's Buy was pressed 113 ms
--                        before it takes one", the purchase then answered in 180 ms). Back works at once
--   Confirm.ANSWERED     "confirm answered" (name, result): the same answer as a signal, for a flow's step
--                        that waits on it. name is the question's, so a step takes only its own answer:
--                          return Flow.Wait(60000, Confirm.ANSWERED)   -- and, woken: if name == "buy" then ...
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Panel = GM.Panel
local Events = GM.Events

local Confirm = {}

Confirm.ANSWERED = "confirm answered"
Signal.Declare(Confirm.ANSWERED)

function Confirm.Ask(question)
  local takesYesAt = Clock.Ms() + (question.holdMs or 0)
  local yes = question.yes or "Confirm"
  local function Left()
    return math.ceil((takesYesAt - Clock.Ms()) / 1000)
  end
  local function Named()
    local left = Left()
    return left > 0 and (yes .. " (" .. left .. ")") or yes
  end
  local function Ready()
    return Clock.Ms() >= takesYesAt
  end
  -- The button asks its words and whether it takes a press again at each second of the hold, and as it ends; the
  -- next ask is let go as the box closes.
  local stop = nil
  local function Tick()
    stop = nil
    Panel.Refresh()
    if Left() > 0 then
      stop = Events.Later("the box's hold", (takesYesAt - Clock.Ms() - 1) % 1000 + 1, Tick)
    end
  end
  local function Yes()
    if Clock.Ms() >= takesYesAt then
      Panel.Close("yes")
    else
      Log.Add("ui U11", "the box's %s was pressed %.0f ms before it takes one", yes, takesYesAt - Clock.Ms())
    end
  end
  local function No()
    Panel.Close("no")
  end
  local up = Panel.Open({
    side = true, title = question.title, text = question.text,
    buttons = {
      { button = "primary", name = Named, enabled = Ready, run = Yes },
      { button = "back", name = question.no or "Cancel", run = No },
    },
    closed = function(why)
      if stop then
        stop()
      end
      local result = (why == "yes" or why == "no") and why or "dropped"
      if question.answer then
        Guard.Call("a question's answer", question.answer, result)
      end
      Signal.Emit(Confirm.ANSWERED, question.name, result)
    end,
  })
  if up and Left() > 0 then
    stop = Events.Later("the box's hold", (takesYesAt - Clock.Ms() - 1) % 1000 + 1, Tick)
  end
  return up
end

GM.Confirm = Confirm
