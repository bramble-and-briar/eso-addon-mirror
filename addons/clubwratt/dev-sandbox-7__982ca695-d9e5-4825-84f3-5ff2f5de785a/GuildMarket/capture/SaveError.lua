-- SaveError: whether the game itself has raised its save error in this game run, as far as the add-on can know it.
-- James, 2026-12-16, of the game's corrupt-save prompt: "We probably need to detect that message and tell users why
-- we wont proceed with scans. Idk how we can determine when its working again but think the user has to actually
-- close the game not just log out". After it, what a scan reads may never reach the disk, so no scan begins
-- (capture/Scan) and one under way stops, until the game is closed and started again. LibSalesHistory's fill is not
-- held for it (capture/HistoryHost says why).
--
-- The error. EVENT_SLD_SAVE_LOAD_ERROR (errorCode) is what the game raises its own dialog on
-- (common/zo_saveloaddialog/zo_saveloaddialog.lua:320-331, one dialog an error, 307-316). Each answer only calls
-- SaveLoadDialogResult(error, answer): what follows is the engine's, and nothing in the game's Lua says which answer
-- was given or whether saving goes on. Six dialogs say saving stops or may (STOPS: lang/en_client.lua:2108, the
-- corrupt save: "Selecting \"no\" will disable saves"; 3141, a failed save: "If not, saving will be disabled"; 9774,
-- 9012, 8822, 8823); the other two say nothing of it and stand for nothing here.
--
-- This game run. From the error to the end of the UI load it is held in memory. It is also marked in the saved tree's
-- `saveError`: the calendar second this game run began (the calendar clock less the game clock, which counts from the
-- game's start). As a later load opens the tree, a mark within SAME_S of this run's own start is this run's (a UI
-- reload, or a logout to the character list, which mend nothing by his experience): the error stands. A mark of any
-- other start reached the disk in an earlier run, so it is let go. Both ways fail safe. A fresh run's start stands
-- later than the mark's by at least the earlier run's game clock at its error, past SAME_S, so a fresh run is never
-- refused. Whether a mark set while saving is off survives a UI load of the same run is the console's (unproven):
-- where it does not, the refusal holds for the error's UI load alone, as it would without the mark. Nothing here says
-- that saving is back.
--
--   SaveError.HEARD   "save error heard" (code, name, stops): the game raised its save error; name the error's
--                     SLD_ERROR_ name (nil where not known), stops true where its dialog says saving stops or may
--   SaveError.Heard() -> words, or nothing: where this game run's save error stands, how it is known ("heard in this
--                     UI load", "kept from an earlier UI load of this game run")
-- Lines: "saved D09" a mark read as the tree opens, kept or let go.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Events = GM.Events
local Saved = GM.Saved

local SaveError = {}

SaveError.HEARD = "save error heard"
Signal.Declare(SaveError.HEARD)

-- The game's save errors by name (zo_saveloaddialog.lua:307-316), and whether each dialog says saving stops or may.
local STOPS = {
  SLD_ERROR_FILE_CORRUPT = true, SLD_ERROR_FAILED_SAVE = true, SLD_ERROR_SAVE_DEST_REMOVED = true,
  SLD_ERROR_OUT_OF_SPACE = true, SLD_ERROR_NO_SAVE_CREATED = true, SLD_ERROR_NO_SAVE_DEVICE_SELECTED = true,
  SLD_ERROR_FAILED_LOAD = false, SLD_ERROR_ALLOW_OVERWRITE = false,
}
-- How far two readings of one game run's start may differ and still be one run: the calendar clock counts whole
-- seconds, and it and the game clock may drift apart over a long run or be set by the console meanwhile, so a margin
-- of seconds beyond that; a fresh run begins later than the mark's by more than any such margin: the earlier run's
-- game clock at its error (no error is heard before the add-on's first UI load, a game's start and login apart)
-- plus the game's close and start again.
local SAME_S = 30

local heard = nil               -- how this game run's save error is known, nil where it is not
local root = nil                -- the saved tree's root, once open

local function RunStart()
  return Clock.Seconds() - Clock.Ms() / 1000
end

function SaveError.Heard()
  return heard
end

Saved.Part("saveError", function()
  return true
end, function(_, opened)
  root = opened
  local mark = opened.saveError
  if type(mark) ~= "number" then
    opened.saveError = nil
    return
  end
  local apart = RunStart() - mark
  if math.abs(apart) <= SAME_S then
    heard = heard or "kept from an earlier UI load of this game run"
    Log.Add("saved D09", "the game's save error of this game run was marked by an earlier UI load (its start %.0f s "
      .. "from this run's): no scan begins until the game is started again", apart)
  else
    opened.saveError = nil
    Log.Add("saved D09", "a save error's mark of another game run (it began %.0f s before this one) reached the disk: "
      .. "let go", apart)
  end
end)

Events.On(EVENT_SLD_SAVE_LOAD_ERROR, "the game's save error", function(code)
  local name = nil
  for each in pairs(STOPS) do
    if rawget(_G, each) == code then
      name = each
    end
  end
  local stops = name ~= nil and STOPS[name]
  if stops then
    heard = "heard in this UI load"
    if root then
      root.saveError = RunStart()
    end
  end
  Signal.Emit(SaveError.HEARD, code, name, stops)
end)

GM.SaveError = SaveError
