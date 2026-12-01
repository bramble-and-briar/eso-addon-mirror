local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
-- The one long-running operation in progress (crafting, moving items, opening containers...),
-- shown in the window with its progress and a Stop button. Only one can run at a time.
MasterWritsCompanion.Activity = {}

local current = nil
-- How the last operation ended: a problem (red) or a note such as skipped writs (orange), until the next
-- operation or a dismiss.
local outcome = nil
-- Set by Succeed just before End: "ok" (silent) or "note" (something to say). Nil means a problem.
local ending = nil

function MasterWritsCompanion.Activity.Succeed(withNote)
  ending = withNote and "note" or "ok"
end

-- Returns false if another operation runs. crafting: the list and marks are refreshed only at the end.
function MasterWritsCompanion.Activity.Begin(label, total, onStop, crafting)
  if current then
    MasterWritsCompanion.Print(L.ALREADY_RUNNING, current.label)
    return false
  end
  current = { label = label, total = total, done = 0, detail = label .. "…", onStop = onStop, crafting = crafting }
  ending = nil
  MasterWritsCompanion.Log("Begin: %s (%s)", label, tostring(total))
  outcome = nil
  MasterWritsCompanion.UI.OnActivityChanged()
  return true
end

function MasterWritsCompanion.Activity.Progress(done, detail)
  if not current then return end
  current.done = done
  if detail then
    current.detail = detail
  end
  MasterWritsCompanion.UI.OnActivityChanged()
end

-- message: what the operation reports in chat when it ends.
function MasterWritsCompanion.Activity.End(message)
  if not current then return end
  MasterWritsCompanion.Log("End: %s%s", message or "(no message)", current.userStopped and " [stopped by the player]" or "")
  if message and not current.userStopped and ending ~= "ok" then
    outcome = { message = message, short = message:match("^(.-)%.%s") or message:gsub("%.$", ""), label = current.label,
      warning = ending == "note" }
  end
  current = nil
  MasterWritsCompanion.UI.OnActivityChanged()
  -- Operations change the bags: links, marks and the list are refreshed once here.
  MasterWritsCompanion.Plan.ForgetLinks()
  MasterWritsCompanion.Marks.Refresh()
  MasterWritsCompanion.UI.Refresh()
end

function MasterWritsCompanion.Activity.IsCrafting()
  return current ~= nil and current.crafting == true
end

-- Closing message to chat (called after End): problems always, notes only while the window is closed.
function MasterWritsCompanion.Activity.Notify(message)
  local kind = ending
  ending = nil
  if not message or kind == "ok" then return end
  if kind == "note" and MasterWritsCompanion_Window and not MasterWritsCompanion_Window:IsHidden() then return end
  MasterWritsCompanion.Print("%s", message)
end

function MasterWritsCompanion.Activity.Outcome()
  return outcome
end

-- Clears the red outcome only if that kind of operation left it ("Moving" when the bank closes).
function MasterWritsCompanion.Activity.DismissIf(label)
  if outcome and outcome.label == label then
    MasterWritsCompanion.Activity.Dismiss()
  end
end

function MasterWritsCompanion.Activity.Dismiss()
  outcome = nil
  MasterWritsCompanion.UI.OnActivityChanged()
end

function MasterWritsCompanion.Activity.Current()
  return current
end

function MasterWritsCompanion.Activity.Stop()
  if current and current.onStop then
    current.userStopped = true
    current.onStop()
  end
end
