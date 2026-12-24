-- Left: when a view hears that its place was left (Views: left). Not at once: he turns between an item's two pages, or comes Back
-- from one to a guild's, and what is let go as he leaves would be made anew as he returns, which is garbage the pool keeps in
-- part. So a view is told LEFT_MS after its place was left with none of its places on show since, or as soon as the room is
-- no longer open (work/Room): at the next frame where it was not as he left.
--
--   Left.Gone(view)      a place of the view is left (ui/Page)
--   Left.Back(view)      a place of it is on show
local GM = GuildMarket
local Clock = GM.Clock
local Guard = GM.Guard
local Signal = GM.Signal
local Room = GM.Room
local Events = GM.Events

local Left = {}

local LEFT_MS = 60000
local at = {}                    -- by view: when it is told
local wait

local function Tell(all)
  local now, first = Clock.Ms(), nil
  for view, due in pairs(at) do
    if all or due <= now then
      at[view] = nil
      Guard.Call("a view's place left", view.left)
    elseif not first or due < first then
      first = due
    end
  end
  if first then
    wait(first - now)
  end
end

wait = Events.Timer("the views whose places were left", function()
  Tell(false)
end)

function Left.Gone(view)
  if view.left then
    at[view] = Clock.Ms() + (Room.Look() == Room.OPEN and LEFT_MS or 1)
    Tell(false)
  end
end

function Left.Back(view)
  at[view] = nil
end

Signal.On("room changed", function(room)
  if room ~= Room.OPEN then
    Tell(true)
  end
end)

GM.Left = Left
