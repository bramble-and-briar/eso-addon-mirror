-- Events: the one place the add-on registers for anything of the game. Every handler runs through Guard, so a
-- throw is logged once and the game's own call chain and the add-on's other handlers go on. Each registration
-- returns what undoes it: a function that may be called any number of times.
--
--   Events.On(event, label, fn)           fn(...) hears each of the game's events with its arguments (not the
--                                         event's code). Each label has its own namespace with the game, so two
--                                         labels never collide; a label used twice for one event, or a
--                                         namespace another add-on holds, is an error where it is written
--   Events.Every(label, ms, fn)           fn() every ms; ms 0 is every frame. A label in use is an error
--   Events.Later(label, ms, fn)           fn() once, ms from now; the undo before then cancels it
--   Events.Timer(label, fn) -> start, stop   one timer made once: start(ms) calls fn() once, ms from now, and
--                                         a start before then begins the wait again; stop() calls it off. Made
--                                         once, so a start or a stop makes nothing (a wait begun again at each
--                                         of many moves). A label in use is an error
--   Events.Hook(target, name, label, fn)  fn(...) after the game's function target[name] with the same
--                                         arguments, through SecurePostHook: the game's function and its
--                                         results are untouched. The game has no way to take a hook away, so
--                                         the undo leaves the hook in place and silent
--   Events.Command(text, label, fn)       text is "/word sub": fn(rest) when the player types "/word sub rest".
--                                         The first command of a word puts one handler of the add-on's in
--                                         SLASH_COMMANDS[word]; a word another holds is left to it and nil is
--                                         returned. A sub with no handler does nothing
--
-- The add-on never stands where the game's own call passes: no pre-hook, no wrapper, no replaced function.
local GM = GuildMarket
local Guard = GM.Guard

local Events = {}

local PREFIX = GM.name .. "."

local updates = {}       -- label -> true while an update of that label is registered
local later = 0          -- calls after a time made so far: each has a name of its own
local commands = {}      -- word -> { subs = { sub -> guarded fn }, count, handler }

function Events.On(event, label, fn)
  local namespace = PREFIX .. label
  local guarded = Guard.Wrap(label, function(_, ...)
    return fn(...)
  end)
  if not EVENT_MANAGER:RegisterForEvent(namespace, event, guarded) then
    error("Events.On: the namespace " .. namespace .. " already has a handler for this event", 2)
  end
  local live = true
  return function()
    if live then
      live = false
      EVENT_MANAGER:UnregisterForEvent(namespace, event)
    end
  end
end

function Events.Every(label, ms, fn)
  if updates[label] then
    error("Events.Every: the label " .. tostring(label) .. " is in use", 2)
  end
  local namespace = PREFIX .. "every." .. label
  updates[label] = true
  EVENT_MANAGER:RegisterForUpdate(namespace, ms, Guard.Wrap(label, function()
    return fn()
  end))
  return function()
    if updates[label] then
      updates[label] = nil
      EVENT_MANAGER:UnregisterForUpdate(namespace)
    end
  end
end

function Events.Later(label, ms, fn)
  later = later + 1
  local namespace = PREFIX .. "later." .. label .. "." .. later
  local pending = true
  EVENT_MANAGER:RegisterForUpdate(namespace, ms, Guard.Wrap(label, function()
    pending = false
    EVENT_MANAGER:UnregisterForUpdate(namespace)
    return fn()
  end))
  return function()
    if pending then
      pending = false
      EVENT_MANAGER:UnregisterForUpdate(namespace)
    end
  end
end

function Events.Timer(label, fn)
  if updates[label] then
    error("Events.Timer: the label " .. tostring(label) .. " is in use", 2)
  end
  updates[label] = true
  local namespace = PREFIX .. "timer." .. label
  local pending = false
  local function Stop()
    if pending then
      pending = false
      EVENT_MANAGER:UnregisterForUpdate(namespace)
    end
  end
  local guarded = Guard.Wrap(label, function()
    Stop()
    return fn()
  end)
  local function Start(ms)
    Stop()
    pending = true
    EVENT_MANAGER:RegisterForUpdate(namespace, ms, guarded)
  end
  return Start, Stop
end

function Events.Hook(target, name, label, fn)
  local live = true
  SecurePostHook(target, name, Guard.Wrap(label, function(...)
    if live then
      return fn(...)
    end
  end))
  return function()
    live = false
  end
end

-- The one handler of a word: the first word of the line picks the sub, the rest goes to it.
local function Router(word, entry)
  return Guard.Wrap(GM.name .. " " .. word, function(text)
    local sub, rest = string.match(text or "", "^%s*(%S*)%s*(.-)%s*$")
    local handler = entry.subs[string.lower(sub or "")]
    if handler then
      handler(rest)
    end
  end)
end

local function Release(word, sub)
  local entry = commands[word]
  if not entry or not entry.subs[sub] then
    return
  end
  entry.subs[sub] = nil
  entry.count = entry.count - 1
  if entry.count == 0 then
    commands[word] = nil
    if SLASH_COMMANDS[word] == entry.handler then
      SLASH_COMMANDS[word] = nil
    end
  end
end

function Events.Command(text, label, fn)
  local word, sub = string.match(text, "^(%S+)%s*(%S*)$")
  local entry = commands[word]
  if not entry then
    if SLASH_COMMANDS[word] ~= nil then
      return nil
    end
    entry = { subs = {}, count = 0 }
    entry.handler = Router(word, entry)
    commands[word] = entry
    SLASH_COMMANDS[word] = entry.handler
  end
  if entry.subs[sub] then
    error("Events.Command: " .. text .. " has a handler already", 2)
  end
  entry.subs[sub] = Guard.Wrap(label, fn)
  entry.count = entry.count + 1
  return function()
    Release(word, sub)
  end
end

GM.Events = Events
