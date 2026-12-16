-- Frame: the game's frame tick and its clock. The job runner is handed GetGameTimeMilliseconds, a clock that
-- advances within a frame (Guild Market's runner has run on it on the console: guild-market src/game/Loop.lua:67).
--
--   Frame.Run(fn)          fn(Frame.Clock) once every frame (the game's update handler)
--   Frame.Clock() -> ms    GetGameTimeMilliseconds
local AI = AllInventories
local Events = AI.Events

local Frame = {}

Frame.Clock = GetGameTimeMilliseconds

function Frame.Run(fn)
  Events.Every("frame", function()
    fn(GetGameTimeMilliseconds)
  end)
end

AI.Frame = Frame
