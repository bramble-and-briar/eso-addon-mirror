-- Log: the one writer of the library's log lines. They go to LibConsoleLogger where it is installed and switched
-- on, under the library's own scope; otherwise no line is made at all (Log.Add returns before its text is
-- formatted), so the log costs a player nothing.
--
--   Log.Decide()             asks LibConsoleLogger once whether lines go anywhere (Main calls it as the add-on loads)
--   Log.On()                 lines go somewhere: a caller whose values cost something to make asks first
--   Log.Add(text, ...)       one line, the values filling the text as string.format fills a format
--
-- A whole number is written with "%.0f": "%d" stops at 31 bits on the console.
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end

local Log = {}

local format = string.format
local scoped = nil            -- LibConsoleLogger's logger for the library's scope; nil: lines go nowhere

function Log.Decide()
  scoped = nil
  local lib = rawget(_G, "LibConsoleLogger")
  if type(lib) ~= "table" or type(lib.For) ~= "function" or type(lib.IsEnabled) ~= "function" then
    return
  end
  local ran, enabled = pcall(lib.IsEnabled, lib)
  if not ran or enabled ~= true then
    return
  end
  local made
  ran, made = pcall(lib.For, lib, L.name)
  if ran and type(made) == "table" and type(made.Buffer) == "function" then
    scoped = made
  end
end

function Log.On()
  return scoped ~= nil
end

function Log.Add(text, ...)
  if not scoped then
    return
  end
  local ran, line = pcall(format, text, ...)
  pcall(scoped.Buffer, scoped, ran and line or text)        -- (a logger that throws loses its line and nothing else)
end

I.Log = Log
