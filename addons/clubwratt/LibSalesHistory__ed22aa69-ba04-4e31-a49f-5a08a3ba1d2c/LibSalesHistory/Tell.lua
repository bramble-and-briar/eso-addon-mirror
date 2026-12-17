-- Tell: what the hosts are to be told, noted as it happens and told once the library's own step is over, so a host's
-- callback never runs in the middle of a step: whatever it calls back (Hold, a reading) finds the fill whole.
--
--   Tell.To(guildFn, stateFn)   who is told: guildFn(guildId) and stateFn() (Api's, which call the hosts)
--   Tell.Guild(guildId)     a guild's sales or state may have moved: noted, once a guild
--   Tell.State()            the library's state may have moved: noted
--   Tell.Flush()            what is noted is told. A callback that changes things again is told again, TELLS_MOST
--                           times a flush at the most; the rest waits for the next
--   Tell.Entry(step) -> fn  an entry of the library's: the step with up to three arguments, then the flush
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end

local Tell = {}

local TELLS_MOST = 32

local tellGuild, tellState = nil, nil
local dirty, dirtyCount, dirtyState, flushing = {}, 0, false, false

function Tell.To(guildFn, stateFn)
  tellGuild, tellState = guildFn, stateFn
end

function Tell.Guild(guildId)
  for k = 1, dirtyCount do
    if dirty[k] == guildId then
      return
    end
  end
  dirtyCount = dirtyCount + 1
  dirty[dirtyCount] = guildId
end

function Tell.State()
  dirtyState = true
end

function Tell.Flush()
  if flushing then
    return
  end
  flushing = true
  local told = 0
  while (dirtyCount > 0 or dirtyState) and told < TELLS_MOST do
    told = told + 1
    if dirtyCount > 0 then
      local guildId = dirty[dirtyCount]
      dirty[dirtyCount], dirtyCount = nil, dirtyCount - 1
      if tellGuild then
        pcall(tellGuild, guildId)
      end
    else
      dirtyState = false
      if tellState then
        pcall(tellState)
      end
    end
  end
  flushing = false
end

function Tell.Entry(step)
  return function(a, b, c)
    step(a, b, c)
    Tell.Flush()
  end
end

I.Tell = Tell
