-- StatusParts: the parts of the status, each asked of the module that knows it, in the order written.
--
--   add-on    the version and the megaserver whose facts are open, or that none are
--   memory    the add-on pool and the Lua heap now, and the throws caught since the add-on loaded
--   items     how many items are kept (facts/Items)
--   traders   how many traders were seen and read whole, the listings believed to stand at them, and the newest
--             read (facts/Traders)
--   sellers   how many sellers' names are kept (facts/Sellers)
--   history   the guilds' history: being read now, and the last guild read this UI load with what it kept
--             (capture/History and its signal "history read")
--   outside   the outside price table: TSC Price Fetcher's state (game/Tsc), whether its table is read live, the
--             copy kept (facts/Outside) and whether a copy is being taken (capture/Outside)
--   work      the jobs under way
--
-- The count of sales kept has no line: facts/Sales gives no count without walking every item's sales.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Signal = GM.Signal
local Guard = GM.Guard
local Work = GM.Work
local Memory = GM.Memory
local Vars = GM.Vars
local Start = GM.Start
local Items = GM.Items
local Traders = GM.Traders
local Sellers = GM.Sellers
local Outside = GM.Outside
local Tsc = GM.Tsc
local History = GM.History
local Copying = GM.Copying
local Status = GM.Status

local StatusParts = {}

local megaserver, opened = nil, false
local readAt, readGuild, readEvents, readKept = nil, nil, 0, 0

Signal.On(History.READ, function(guildId, events, kept)
  readAt, readGuild, readEvents, readKept = Clock.Seconds(), guildId, events or 0, kept or 0
end)

Signal.On(Vars.READY, function(_, _, name)
  megaserver = name
end)
Signal.On(Start.OPENED, function(open)
  opened = open
end)

Status.Part("add-on", function()
  return Text.Format("Guild Market %s on %s; %s", tostring(GM.version), tostring(megaserver or "no megaserver yet"),
    opened and "its facts are open" or "its facts are not open: nothing is collected")
end)

Status.Part("memory", function()
  local pool, heap = Memory.Pool(), Memory.Heap()
  return Text.Format("the add-on pool %s, the Lua heap %s; %s throws caught since the add-on loaded",
    pool and Text.Format("%.2f MB", pool) or "not read", heap and Text.Format("%.1f MB", heap) or "not read",
    Text.Count(Guard.Thrown()))
end)

Status.Part("items", function()
  if opened then
    return Text.Format("%s items kept", Text.Count(Items.Count()))
  end
end)

Status.Part("traders", function()
  if not opened then
    return nil
  end
  local seen, whole, listings, newest = Traders.Count(), 0, 0, 0
  for trader = 1, seen do
    local wholeAt, readAt, standing = Traders.Info(trader)
    if wholeAt > 0 then
      whole = whole + 1
    end
    listings = listings + standing
    if readAt > newest then
      newest = readAt
    end
  end
  return Text.Format("%s traders seen, %s read whole, %s listings standing; %s", Text.Count(seen), Text.Count(whole),
    Text.Count(listings), newest > 0 and ("the last read " .. Text.Ago(Clock.Seconds() - newest)) or "none read yet")
end)

Status.Part("sellers", function()
  if opened then
    return Text.Format("%s sellers' names kept", Text.Count(Sellers.Count()))
  end
end)

Status.Part("history", function()
  local last = readAt and Text.Format("the last guild read %s (guild %s): %s events, %s sales kept",
    Text.Ago(Clock.Seconds() - readAt), tostring(readGuild), Text.Count(readEvents), Text.Count(readKept))
    or "no guild read this UI load"
  return (History.Reading() and "reading now; " or "") .. last
end)

Status.Part("outside", function()
  local items, _, at = Outside.Copy()
  local copy = items and Text.Format("a copy of %s items taken %s", Text.Count(items),
    at and Text.Ago(Clock.Seconds() - at) or "at a time not kept") or "no copy kept"
  return Text.Format("TSC Price Fetcher %s; %s; %s%s", tostring(Tsc.State()),
    Outside.Live() and "its table read live" or "its table not read live", copy,
    Copying.Walking() and "; a copy being taken" or "")
end)

Status.Part("work", function()
  local job = Work.Shown()
  return Text.Format("%s jobs under way%s", Text.Count(Work.Count()),
    job and (", \"" .. tostring(job.name) .. "\" shown") or "")
end)

GM.StatusParts = StatusParts
