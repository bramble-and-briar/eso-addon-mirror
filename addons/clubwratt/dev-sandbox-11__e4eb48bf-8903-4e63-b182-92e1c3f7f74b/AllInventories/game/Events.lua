-- Events: the one place the add-on registers with the game's event manager, hooks a game function or takes a
-- command. Every function the game calls into goes through AI.Guard, so a throw is logged and the game's own call
-- chain goes on (console-facts, Events). Each label is its own namespace with the game: one handler per event
-- and namespace (a second registration under one name replaces nothing on the console; it is refused).
--
--   Events.On(label, event, fn)          fn(...) hears the event's arguments (not its code)
--   Events.OnBag(label, event, bag, fn)  the same, with the engine's bag filter (REGISTER_FILTER_BAG_ID)
--   Events.Off(label, event)
--   Events.Every(label, fn)              fn() every frame
--   Events.Never(label)                  that frame handler let go
--   Events.Hook(target, name, label, fn) fn(...) after the game's target[name], with its arguments, by
--                                        SecurePostHook: the game's function and its results are untouched
--   Events.Command(word, label, fn)      fn(rest) when the player types `word rest`; a word another add-on holds
--                                        is left to it (returns false)
local AI = AllInventories

local Events = {}

local PREFIX = AI.name .. "."

local function Namespace(label)
  return PREFIX .. label
end

function Events.On(label, event, fn)
  local ok = EVENT_MANAGER:RegisterForEvent(Namespace(label), event, AI.Guard(label, function(_, ...)
    return fn(...)
  end))
  if ok == false then
    AI.Log("events: %s holds a handler already: refused", Namespace(label))
  end
end

function Events.OnBag(label, event, bag, fn)
  Events.On(label, event, fn)
  EVENT_MANAGER:AddFilterForEvent(Namespace(label), event, REGISTER_FILTER_BAG_ID, bag)
end

function Events.Off(label, event)
  EVENT_MANAGER:UnregisterForEvent(Namespace(label), event)
end

function Events.Every(label, fn)
  EVENT_MANAGER:RegisterForUpdate(Namespace(label), 0, AI.Guard(label, fn))
end

function Events.Never(label)
  EVENT_MANAGER:UnregisterForUpdate(Namespace(label))
end

function Events.Hook(target, name, label, fn)
  SecurePostHook(target, name, AI.Guard(label, fn))
end

function Events.Command(word, label, fn)
  if SLASH_COMMANDS[word] ~= nil then
    return false
  end
  SLASH_COMMANDS[word] = AI.Guard(label, fn)
  return true
end

AI.Events = Events
