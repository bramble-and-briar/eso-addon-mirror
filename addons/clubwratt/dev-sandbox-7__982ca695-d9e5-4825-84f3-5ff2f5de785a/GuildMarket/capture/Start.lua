-- Start: opens the saved tree when the game hands the saved variable over. The tree is kept for each account
-- under the root, and within it for each megaserver.
--
--   Start.OPENED   "facts opened" (opened): emitted once as the add-on loads, with true where the saved tree was
--                  read or made new, false where this build could not read it (it is then left as it is and
--                  nothing is collected). It comes before "add-on loaded", so a module that starts on
--                  "add-on loaded" finds the facts open.
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Vars = GM.Vars
local Saved = GM.Saved

local Start = {}

Start.OPENED = "facts opened"
Signal.Declare(Start.OPENED)

Signal.On(Vars.READY, function(root, account, megaserver)
  if type(root[account]) ~= "table" then
    root[account] = {}
  end
  local opened = Saved.Open(root[account], megaserver)
  if not opened then
    Log.Add("start O01", "the saved data of %s on %s was not read: nothing is collected this session", account, megaserver)
  end
  Signal.Emit(Start.OPENED, opened)
end)

GM.Start = Start
