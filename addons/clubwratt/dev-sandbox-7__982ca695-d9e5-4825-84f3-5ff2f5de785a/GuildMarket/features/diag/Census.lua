-- Census: what the saved data weighs, by part, counted once a UI load in memory by walking the saved global
-- itself (GuildMarketSavedVars as the game loaded it: never a copy, never an interface over it).
--
-- The question its lines answer: which part of the saved tree holds the bytes the game loads at every login and
-- writes at every menu's closing? (T6: the saved data's bytes by part.)
--
--   saved D04: the saved data in memory, counted 20 s after arriving by walking GuildMarketSavedVars itself: about
--          4.52 MB in 31 parts (12,345 strings holding 3.90 MB of text, 220 tables of 13,000 entries); on disk,
--          as the game gives it: every add-on 10.95 MB, this one 4.10 MB; the longest saved string 1,782 bytes (in
--          index; the console fails a save that holds one of 2,000); counted in 35 ms over 6 steps, the longest 9 ms
--   saved D04: by part, largest first (1 of 2): listings 1.20 MB (712 strings, 1.18 MB of text, 3 tables), sales ...
--
-- A part is a key of the world open (its listings, sales, items ...), every other key of the account's tree
-- (settings, choices, answers ...), each other world as one, and each other account as one. "About": a part's
-- bytes in memory are estimated from its counts as Lua 5.1 holds them on a 64-bit console (a string 24 bytes and
-- its text, a table 56 bytes, 16 bytes an array slot and 40 a keyed one, slots in powers of two).
--
-- It runs where the game gives a pool reading as this file runs, as a BACKGROUND job begun at "settled": a step
-- counts whole parts until its deadline, a part whole inside one step, so no table is left half walked across
-- frames while the add-on writes to it. Nothing of the tree is changed. It is begun only where the support log is
-- on as the add-on settles (base/Log.On: LibConsoleLogger loaded and enabled as the add-on loaded, game/Logger).
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local Memory = GM.Memory
local Saved = GM.Saved

local Census = {}

local DEPTH = 12            -- levels walked below a part; the saved tree has five
local LINE_BYTES = 1000     -- a line of parts ends before this many bytes
local FAILS_AT = 2000       -- a saved string this long fails the console's whole save (console-facts, Saved variables)
local MB = 1048576

local function Size(bytes)
  if bytes >= 0.1 * MB then
    return Text.Format("%.2f MB", bytes / MB)
  end
  return Text.Format("%.1f KB", bytes / 1024)
end

local function Slots(n)
  local size = 0
  if n > 0 then
    size = 1
    while size < n do
      size = size * 2
    end
  end
  return size
end

-- Counts one value into `part`: its strings and their text, its tables and their entries and slots.
local function Count(value, part, depth)
  local kind = type(value)
  if kind == "string" then
    part.strings, part.text = part.strings + 1, part.text + #value
    if #value > part.longest then
      part.longest = #value
    end
  elseif kind == "table" and depth <= DEPTH then
    local whole, highest, keyed = 0, 0, 0
    for key, inner in pairs(value) do
      if type(key) == "number" and key >= 1 and key % 1 == 0 then
        whole = whole + 1
        if key > highest then
          highest = key
        end
      else
        keyed = keyed + 1
        if type(key) == "string" then
          part.strings, part.text = part.strings + 1, part.text + #key
          if #key > part.longest then
            part.longest = #key
          end
        end
      end
      Count(inner, part, depth + 1)
    end
    local array = 0
    if highest == whole then
      array = whole
    else
      keyed = keyed + whole
    end
    part.tables, part.entries = part.tables + 1, part.entries + array + keyed
    part.slots = part.slots + Slots(array) * 16 + Slots(keyed) * 40
  end
end

local function Bytes(part)
  return part.strings * 24 + part.text + part.tables * 56 + part.slots
end

local function Part(list, name, value)
  list[#list + 1] = { name = tostring(name), value = value, strings = 0, text = 0, tables = 0, entries = 0, slots = 0,
    longest = 0 }
end

-- The parts of the saved global, the open account's and world's by key.
local function Parts()
  local list = {}
  local global = rawget(_G, GM.savedName)
  local root, world = Saved.Root(), Saved.World()
  if type(global) ~= "table" then
    return list
  end
  for account, tree in pairs(global) do
    if tree == root then
      for key, value in pairs(tree) do
        if key == "worlds" and type(value) == "table" then
          for name, other in pairs(value) do
            if other == world then
              for part, inner in pairs(other) do
                Part(list, part, inner)
              end
            else
              Part(list, "world " .. tostring(name), other)
            end
          end
        else
          Part(list, key, value)
        end
      end
    else
      Part(list, "account " .. tostring(account), tree)
    end
  end
  return list
end

-- The game's figures of the saved data on disk, as text; "not read" where it gives none.
local function Disk()
  local ran, manager = pcall(GetAddOnManager)
  if not ran or manager == nil then
    return "on disk: not read (the game gave no add-on manager)"
  end
  local readTotal, total = pcall(manager.GetTotalUserAddOnSavedVariablesDiskUsageMB, manager)
  local readCount, count = pcall(manager.GetNumAddOns, manager)
  local own = nil
  for index = 1, readCount and tonumber(count) or 0 do
    local readName, name = pcall(manager.GetAddOnInfo, manager, index)
    if readName and name == GM.name then
      local readOwn, mb = pcall(manager.GetUserAddOnSavedVariablesDiskUsageMB, manager, index)
      own = readOwn and tonumber(mb) or nil
      break
    end
  end
  return Text.Format("on disk, as the game gives it: every add-on %s, this one %s",
    readTotal and type(total) == "number" and Text.Format("%.2f MB", total) or "not read",
    own and Text.Format("%.2f MB", own) or "not read")
end

local function Larger(a, b)
  local ba, bb = Bytes(a), Bytes(b)
  if ba ~= bb then
    return ba > bb
  end
  return a.name < b.name
end

local function Say(job)
  local parts = job.parts
  table.sort(parts, Larger)
  local strings, text, tables, entries, bytes = 0, 0, 0, 0, 0
  local texts, line, longest, where = {}, "", 0, "none"
  for i = 1, #parts do
    local part = parts[i]
    strings, text, tables, entries = strings + part.strings, text + part.text, tables + part.tables, entries + part.entries
    if part.longest > longest then
      longest, where = part.longest, part.name
    end
    bytes = bytes + Bytes(part)
    local said = Text.Format("%s %s (%s strings, %s of text, %s tables)", part.name, Size(Bytes(part)),
      Text.Count(part.strings), Size(part.text), Text.Count(part.tables))
    if #line > 0 and #line + #said > LINE_BYTES then
      texts[#texts + 1], line = line, ""
    end
    line = line .. (#line > 0 and ", " or "") .. said
  end
  if #line > 0 then
    texts[#texts + 1] = line
  end
  Log.Add("saved D04", "the saved data in memory, counted %.0f s after arriving by walking %s itself: about %s in %s " ..
    "parts (%s strings holding %s of text, %s tables of %s entries); %s; the longest saved string %s bytes (in %s; " ..
    "the console fails a save that holds one of %s); counted in %.0f ms over %s steps, the longest %.0f ms",
    (Clock.Ms() - job.arrivedMs) / 1000, GM.savedName, Size(bytes), Text.Count(#parts), Text.Count(strings),
    Size(text), Text.Count(tables), Text.Count(entries), Disk(), Text.Count(longest), where, Text.Count(FAILS_AT),
    job.ms, Text.Count(job.steps), job.longest)
  for i = 1, #texts do
    Log.Add("saved D04", "by part, largest first (%s of %s): %s", Text.Count(i), Text.Count(#texts), texts[i])
  end
end

local function Step(job, deadline)
  local began = Clock.Ms()
  if not job.parts then
    job.parts, job.at = Parts(), 0
  end
  local parts = job.parts
  repeat
    local at = job.at + 1
    local part = parts[at]
    if not part then
      break
    end
    Count(part.value, part, 1)
    part.value = nil
    job.at = at
  until Clock.Ms() >= deadline
  local took = Clock.Ms() - began
  job.ms, job.steps = job.ms + took, job.steps + 1
  if took > job.longest then
    job.longest = took
  end
  if job.at >= #parts then
    Say(job)
    return true
  end
  return false
end

local arrivedMs = nil
local counted = false

local function Arrived(first)
  if first then
    arrivedMs = Clock.Ms()
  end
end

local function Settled()
  if counted or not Saved.Root() or not Log.On() then
    return
  end
  counted = true
  Work.Add({ name = "the saved data's census", rank = Work.BACKGROUND, step = Step, arrivedMs = arrivedMs or 0,
    ms = 0, steps = 0, longest = 0 })
end

if Memory.Pool() then
  Signal.On(Loop.ARRIVED, Arrived)
  Loop.Settled("the census", Settled)
end

GM.Census = Census
