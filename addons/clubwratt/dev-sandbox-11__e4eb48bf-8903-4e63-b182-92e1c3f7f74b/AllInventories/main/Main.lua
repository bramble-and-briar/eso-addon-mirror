-- Main: the one file that starts the add-on at its load: the interface's game adapter injected, the frame tick
-- running the job runner on the game's clock (and the visit's idle check), the capture's procedures handed
-- their events, and the screen placed as a tab of the game's Inventory.
local AI = AllInventories

local Jobs, Visit = AI.Jobs, AI.Visit

local function Tick(clock)
  Jobs.Frame(clock)
  Visit.Idle()
end

local function Start()
  AI.UseGame(AI.Bags)
  AI.Live.Start()
  AI.Trade.Start()
  AI.Sold.Start()
  AI.Session.Start(AI.Vars.Root())
  AI.Diagnose.Start()
  AI.Screen.Start(AI.Vars.Root())
  AI.Diagnose.Also("screen", AI.Screen.HELP, AI.Screen.Word)
  AI.Close.Start()
  AI.Frame.Run(Tick)
end

AI.OnLoaded(AI.Guard("start", Start))
