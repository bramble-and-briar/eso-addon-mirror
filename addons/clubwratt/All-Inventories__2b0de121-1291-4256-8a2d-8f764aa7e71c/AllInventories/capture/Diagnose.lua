-- Diagnose: the one diagnostic command, /ai. SCAFFOLDING: it serves the console runs of a dev build and goes (or
-- shrinks) once their questions are answered. Every answer goes to chat, and to the log where LibConsoleLogger is
-- installed; without it `/ai export` and `/ai log` say they need it and do nothing else.
--   /ai             a status line: ready, items, postings, places by kind, the last arrival job's steps and longest
--                   step, pool and heap; then the faults of this UI load, counted (AI.Faults)
--   /ai check       a job, a place a step: every item's count at every place made from the places from nothing and
--                   compared with the index (design section 6's one property, on the console's own data); one line
--                   `check: N items, M postings, D differ` with the first few that differ. A record whose item was
--                   never numbered is numbered by the check (its total 0 in the index), and counted as differing
--   /ai export      LibConsoleLogger's export
--   /ai log on|off  the lines a slot at a time (Logger.Detail): bounded, off at every load
--   /ai help        what each of these does, a line each
--
--   Diagnose.Also(word, help, fn)   a word of a later layer's: `/ai <word> <rest>` calls fn(rest), and help is its
--                                   line under /ai help
--
--   Diagnose.Start()
local AI = AllInventories
local Store, Items, Postings, Forms, Kinds = AI.Store, AI.Items, AI.Postings, AI.Forms, AI.Kinds
local Events, Logger = AI.Events, AI.Logger
local Jobs, Session = AI.Jobs, AI.Session

local Diagnose = {}

-- The differences the check's line names, at most: the line stays one line of the buffer.
Diagnose.FIRST_DIFFERENCES = 5

local byKind = {}

local function Status()
  if not Session.Character() then
    return AI.Say("status: no arrival yet")
  end
  for k = 1, #Kinds.NAME do
    byKind[k] = 0
  end
  local p = Store.NextPlace()
  while p do
    local kind = Store.Info(p)
    byKind[kind] = byKind[kind] + 1
    p = Store.NextPlace(p)
  end
  local places = ""
  for k = 1, #Kinds.NAME do
    if byKind[k] > 0 then
      places = places .. (places == "" and "" or ", ") .. Kinds.NAME[k] .. " " .. byKind[k]
    end
  end
  local number, steps, longest, why = Session.Last()
  AI.Say("status: ready %s, %d items, %d postings, places: %s; last arrival %d (%s): %d steps, longest %.1f ms; "
    .. "pool %.1f MB, heap %.0f KB", tostring(Store.Ready()), Items.Count(), (Postings.Live()), places, number, why,
    steps, longest, Logger.Pool(), Logger.Heap())
end

local counts, cursor = {}, {}

local function Count(p)
  local m = Store.Visit(p)
  if m then
    for _, item in pairs(m) do
      counts[item] = (counts[item] or 0) + 1
    end
    return
  end
  local t = Store.Table(p)
  if t then
    Forms.ReadBegin(cursor)
    local slot, a, b, count, link = Forms.ReadNext(t, cursor)
    while slot do
      local item = Items.Of(a, b, link)
      counts[item] = (counts[item] or 0) + count
      slot, a, b, count, link = Forms.ReadNext(t, cursor)
    end
  end
end

local function Step(state)
  local p = Store.NextPlace(state.p)
  if not p then
    return true
  end
  state.p, state.pairs, state.differ = p, state.pairs or 0, state.differ or 0
  state.first = state.first or {}
  Count(p)
  for item, count in pairs(counts) do
    state.pairs = state.pairs + 1
    local indexed = Postings.At(item, p)
    if indexed ~= count then
      state.differ = state.differ + 1
      if #state.first < Diagnose.FIRST_DIFFERENCES then
        local kind, owner = Store.Info(p)
        state.first[#state.first + 1] = ("item %d at %s %s: index %d, place %d"):format(item, Kinds.NAME[kind],
          tostring(owner), indexed, count)
      end
    end
    counts[item] = nil
  end
  return false
end

local function Checked(_, outcome, state)
  local live = Postings.Live()
  local extra = live - (state.pairs or 0)
  local differ = (state.differ or 0) + (extra > 0 and extra or -extra)
  AI.Say("check: %d items, %d postings, %d differ%s%s%s", Items.Count(), live, differ,
    extra ~= 0 and (" (" .. extra .. " postings beyond the places' records)") or "",
    state.first and #state.first > 0 and ": " .. table.concat(state.first, "; ") or "",
    outcome == "done" and "" or (" (the check ended " .. outcome .. ")"))
end

local also, alsoHelp = {}, {}

function Diagnose.Also(word, help, fn)
  also[word] = fn
  alsoHelp[#alsoHelp + 1] = help
end

local function Command(text)
  local word, rest = string.match(text or "", "^%s*(%S*)%s*(.-)%s*$")
  word = string.lower(word or "")
  if word == "" then
    Status()
    AI.Say(AI.Faults())
  elseif word == "check" then
    if not Store.Ready() then
      AI.Say("check: not yet, the arrival pass is under way")
    elseif Jobs.Start("check", { Step }, Checked) then
      AI.Say("check: counting every item again; its line follows in a moment and should end in 0 differ")
    else
      AI.Say("check: one is under way")
    end
  elseif (word == "export" or word == "log") and not AI.Logging() then
    AI.Say("%s: needs LibConsoleLogger, which is not installed: the log is written there", word)
  elseif word == "export" then
    AI.Say("export: the log is on its way to the receiver")
    Logger.Export()
  elseif also[word] then
    also[word](rest)
  elseif word == "log" then
    Logger.SetDetail(rest == "on")
    AI.Say("log: lines a slot at a time %s", rest == "on" and ("on, " .. Logger.DETAIL_MOST .. " at most") or "off")
  else
    AI.Say("/ai: what All Inventories holds now, and any fault of this session")
    AI.Say("/ai check: counts every item again and compares; should end in 0 differ")
    AI.Say("/ai export: sends the log to the receiver (needs LibConsoleLogger)")
    AI.Say("/ai log on, /ai log off: a line for every slot change, for a debugging session (needs LibConsoleLogger)")
    for i = 1, #alsoHelp do
      AI.Say(alsoHelp[i])
    end
  end
end

function Diagnose.Start()
  if not Events.Command("/ai", "command", Command) then
    AI.Log("command: /ai is another add-on's; the status line and the check are not offered")
  end
end

AI.Diagnose = Diagnose
