-- SaveWatch: tells him when the game itself has raised its save error, and then, where the asks show that no save has
-- begun since, that the game is not saving. James, 2026-12-16: the game's corrupt-save prompt ("If I choose no, then
-- nothing will be saved") switched saving off, four hours of scans and trades were lost, and nothing told him. It
-- speaks to him only in a UI load in which the game raised that error: the one sign known to be real. Every other
-- sign is a log line alone, for his exports to show whether it ever meets a game that saves.
--
-- What it reads, each sign's meaning from the game's source or his console's log:
--   The game's save error, as capture/SaveError hears it (EVENT_SLD_SAVE_LOAD_ERROR, the event the game raises its
--     own dialog on), with whether its dialog says saving stops or may; one that says nothing of it has its line
--     alone. Nothing in the game's Lua says which answer was given or whether saving goes on. Told once the game's
--     dialog is gone (game/Dialogs), and again as he next opens the screen while no save has begun since; the words
--     say too that no scan begins until the game is started again (capture/SaveError holds that, for the rest of the
--     game run). A save begun after it says saving goes on: nothing more is told.
--   The asks with no save. The game's own code asks for a save as some of its scenes finish hiding (ASKS); on his
--     console a save start has followed every such ask the log shows but one, and never two in a row, while in the
--     session whose saving was off none followed 25 in a row (RUN). Nothing tells Lua that saving is off
--     (zo_saveloaddialog.lua holds no state; the game's other save code, common/console/autosaving_console.lua, keeps
--     none either), so the asks are the sign: past RUN asks with no save start since the last, a line says so. Where
--     the game's error was heard and no save has begun since, he is told once and the screen's tabs' line says so
--     while it stands (Shell.Warn); the next save start ends it. The tabs' line waits for the asks, not the error:
--     at the error, whether saving is off is not known (the answer is the engine's).
--   The next load. Where the trail says the session before ended with no write of its end (features/diag/Trail's
--     \"unclean end\"), a line gives the stretch from the last save on disk to this game's start (the game clock counts
--     from it) beside the longest stretch between two save starts the trail has seen in his play. Nothing is told:
--     the stretch holds whatever break he took before starting again, and the disk cannot say whether anything was
--     done after its last save.
-- Lines: \"saved D06\" the game's save error and what it carried; \"saved D07\" saving seen stopped or begun again
-- by the asks, and every telling (Alert.Tell); \"saved D08\" the next load's stretch. It holds a few plain values
-- (the asks since the last save start, the error since, whether to tell again, whether the asks were told) and runs
-- nothing each frame: each change is an event's.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Events = GM.Events
local Loop = GM.Loop
local Scenes = GM.Scenes
local Shell = GM.Shell
local Alert = GM.Alert
local Colours = GM.Colours
local Dialogs = GM.Dialogs
local SaveError = GM.SaveError

local SaveWatch = {}

-- The scenes whose own code asks the game for a save as they finish hiding (ZO_SavePlayerConsoleProfile at
-- SCENE_HIDDEN): the trader's screen (ingame/tradinghouse/gamepad/tradinghouse_gamepad.lua:553), the Inventory
-- (ingame/inventory/gamepad/gamepadinventory.lua:214), the world map (ingame/map/worldmap.lua:4071).
local ASKS = { "gamepad_trading_house", "gamepad_inventory_root", "gamepad_worldMap" }
-- How many asks in a row may pass with no save start while the game saves: measured on his console's log, every
-- day to 2026-12-16 (the trader's screen hiding, GuildMarket's \"trader T01\", and the Inventory closing,
-- AllInventories' \"close:\"): of 126 asks one had no save start within 3 s (console.log:101365, its start came
-- later) and none two in a row; in the session whose saving was off (99882-100984) 25 in a row had none.
local RUN = 2

-- At the error nothing is known yet of whether saving goes on (that is the answer's, and the engine's): the words
-- say the one thing its dialog leaves out, that saving switched off stays off until the game is restarted, and that
-- no scan begins until then (capture/SaveError). Whether it is off, the asks say (STOPPED). The words name no answer
-- to the game's dialog as the right one: what Yes does is the engine's, not in the game's Lua
-- (zo_saveloaddialog.lua:66-67 only hands it on), and he remembers Yes once clearing his saved data. What his
-- console showed of No (2026-12-16, lostsave.md): the save on disk stays whole and loads at the next start, and
-- nothing is saved until the game is restarted.
local FAILED = "The game had a problem with its save file. If saving is now off, nothing is saved until you restart "
  .. "the game. Guild Market will not scan until you close the game and start it again."
local STOPPED = "The game is not saving: nothing is being saved now. Restart the game to save again; what you do "
  .. "until then will be lost."
local WARN = "Not saving: restart the game"

local asks = 0          -- asks since the last save start
local raised = false    -- a save error raised since the last save start
local again = false     -- its words told once, to be told again at the next opening of the screen
local stopped = false   -- since the last save start, told that the game is not saving (the tabs' line stands)
local down = true       -- the screen is not up
local watched = {}      -- by scene name: its watch placed

local function Tell(text)
  Dialogs.Clear("the save watch's telling", function()
    Alert.Tell("saved D07", text)
  end)
end

local function Began()
  if asks > RUN then
    Log.Add("saved D07", "the game began a save again, %s asks since its last: saving goes on", Text.Count(asks))
  end
  if stopped then
    Shell.Warn(nil)
  end
  asks, raised, again, stopped = 0, false, false, false
end

-- Past RUN asks with no save start, a line; told only where the game's own error was heard since that save start.
local function Asked(name)
  asks = asks + 1
  if asks == RUN + 1 then
    Log.Add("saved D07", "the game began no save at %s asks in a row, the last as %s hid: nothing is being saved",
      Text.Count(asks), name)
  end
  if raised and asks > RUN and not stopped then
    stopped, again = true, false  -- (the error's words, softer, are not told again after these)
    Shell.Warn(Colours.Danger(WARN))
    Tell(STOPPED)
  end
end

local function Watch()
  for i = 1, #ASKS do
    local name = ASKS[i]
    if not watched[name] then
      watched[name] = Scenes.Watch(name, "a scene that asks a save, for the save watch", function(state)
        if state == "hidden" then
          Asked(name)
        end
      end) ~= nil
    end
  end
end

-- The game's save error, as capture/SaveError hears it: told only where its dialog says saving stops or may.
local function Raised(code, name, stops)
  Log.Add("saved D06", "the game raised its save error %s (code %s)%s", name or "not known", tostring(code),
    stops and "" or ": its dialog says nothing of saving, nothing is told")
  if stops then
    raised = true
    Dialogs.Clear("the save watch's telling", function()
      if raised then
        again = true
        Alert.Tell("saved D07", FAILED)
      end
    end)
  end
end

local function Unclean(stamp, gap)
  Log.Add("saved D08", "the UI load before ended with no write of its end: its last save on disk began %.0f s before "
    .. "this game started; the longest stretch between two save starts seen in his play %s: nothing told",
    Clock.Seconds() - Clock.Ms() / 1000 - stamp, gap and Text.Format("%.0f s", gap) or "none kept")
end

local function Opened()
  if not down then
    return
  end
  down = false
  if raised and again then
    again = false
    Alert.Tell("saved D07", FAILED)
  end
end

Events.On(EVENT_SAVE_DATA_START, "save data start, for the save watch", Began)
Signal.On(SaveError.HEARD, Raised)
Signal.On(Loop.LOADED, Watch)
Signal.On("trader opening", Watch)          -- (the trader's scene is made as the game opens its first trader)
if Signal.Has("unclean end") then              -- (features/diag's trail: without it, nothing at the next load)
  Signal.On("unclean end", Unclean)
end
Signal.On("place shown", Opened)
Signal.On("screen hiding", function()
  down = true
end)

GM.SaveWatch = SaveWatch
