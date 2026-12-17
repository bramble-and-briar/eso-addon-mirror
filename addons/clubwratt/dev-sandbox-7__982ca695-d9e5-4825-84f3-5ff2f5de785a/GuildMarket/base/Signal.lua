-- Signal: how a lower layer tells a higher one that something happened, without knowing who listens.
--
--   Signal.Declare(name)       made once, by the module that emits the signal
--   Signal.On(name, fn)        fn(...) hears every emit from the next one on; adding it twice changes nothing
--   Signal.Off(name, fn)       fn hears no emit after the one under way
--   Signal.Emit(name, ...)     calls every listener with the values, in the order they were added
--   Signal.Has(name)           whether the signal is declared: a listener of a part that may be left out
--                              (features/diag, removable whole) asks before it listens
--
-- A name that was not declared is an error at the call, so a misspelt name is found where it is written.
-- Each listener runs guarded: one that throws is written to the log once and the rest still hear.
-- An emit makes no garbage: the values go to each listener as they are, never in a table.
--
-- How On and Off stay out of an emit's way: a signal's listeners are a list that is never changed once made.
-- On and Off make a new list and put it in the old one's place; an emit under way keeps walking the list it
-- began with.
local GM = GuildMarket
local Guard = GM.Guard

local Signal = {}

-- By name: the listeners (`count` of them at 1..count) and `label`, the guard's label for a throw in one.
local signals = {}

local function Declared(name)
  local signal = signals[name]
  if not signal then
    error("signal \"" .. tostring(name) .. "\" was not declared", 3)
  end
  return signal
end

function Signal.Has(name)
  return signals[name] ~= nil
end

function Signal.Declare(name)
  if type(name) ~= "string" then
    error("Signal.Declare takes the signal's name as text", 2)
  end
  if signals[name] then
    error("signal \"" .. name .. "\" is declared already: one module emits a signal and declares it", 2)
  end
  signals[name] = { count = 0, label = "a listener of \"" .. name .. "\"" }
end

-- A copy of the signal's list without `fn`, and whether fn was in it.
local function Without(signal, fn)
  local list, found = { count = 0, label = signal.label }, false
  for i = 1, signal.count do
    if signal[i] == fn then
      found = true
    else
      list.count = list.count + 1
      list[list.count] = signal[i]
    end
  end
  return list, found
end

function Signal.On(name, fn)
  local signal = Declared(name)
  if type(fn) ~= "function" then
    error("Signal.On takes a function to call", 2)
  end
  local list, found = Without(signal, fn)
  if not found then
    list.count = list.count + 1
    list[list.count] = fn
    signals[name] = list
  end
end

function Signal.Off(name, fn)
  local list, found = Without(Declared(name), fn)
  if found then
    signals[name] = list
  end
end

function Signal.Emit(name, ...)
  local signal = Declared(name)
  for i = 1, signal.count do
    Guard.Call(signal.label, signal[i], ...)
  end
end

GM.Signal = Signal
