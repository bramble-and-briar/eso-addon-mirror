-- Flow: the runner of procedures that take several steps and wait on the game (a purchase, a scan, a lookup).
-- A step is a small function registered once under a name; a flow is data, a list of step names. So the same
-- steps are composed into different flows, and a flow is changed by editing its list.
--
--   Flow.Step(name, fn)                  registers a step: fn(flow, context, signal, ...)
--   Flow.Define(name, { step names }, options)   defines a flow. options.whileRunning says what Flow.Start
--                                        does while a flow of this name runs: "refuse" (as with no option)
--                                        or "replace", which ends the old one first, as "replaced"
--   Flow.Check()                         throws where a flow names a step nobody registered; for the add-on's
--                                        start and the suite, once every file has loaded
--   Flow.Start(name, context)            starts a flow: steps run until one waits. Returns the flow, or nil
--                                        where it was refused. flow.ended is its reason once it has ended
--   Flow.Cancel(flow, reason)            ends a flow that has not ended; the reason is "cancelled" unless given.
--                                        From inside the flow's own step, the flow ends as that step returns
--   Flow.Took(flow, undo, value)         records something a step took from the game (a lock, a hidden control,
--                                        a pause): undo(value) gives it back when the flow ends. Returns a handle
--   Flow.Give(flow, handle)              gives that one thing back now: its undo runs here and not at the end
--   Flow.Hold(name), Flow.Release(name)  a held flow finishes the step it is in (its wait is still heard) and
--                                        starts no other step until released. Holds are counted: two holders
--                                        need two releases. A holder writes
--                                          Flow.Hold("scan"); Flow.Took(flow, Flow.Release, "scan")
--                                        so that the scan is released however the holder ends
--   Flow.Held(name), Flow.Running(name)  whether the name is held; the flow of that name that has not ended
--   Flow.Frame()                         called once a frame by the game's adapter: looks for waits that ran out
--
-- A step returns one of four answers:
--   return Flow.NEXT                              go on to the next step of the list; after the last, end as "done"
--   return Flow.To(stepName)                      go on to the named step of this flow (a loop, as pages need)
--   return Flow.Wait(timeoutMs, signalName, ...)  wait for one of the signals, at most timeoutMs. The same step is
--                                                 then called again with what woke it: fn(flow, context, signalName,
--                                                 the signal's values), or fn(flow, context, Flow.TIMEOUT)
--   return Flow.End(reason)                       end the flow now
-- When a step is reached its signal is nil. An answer is one value (Flow.NEXT, or a small table the call makes),
-- so it may be chosen in an expression before it is returned.
--
-- Accepting only one's own answer: a step woken by a signal that is not its answer (one game event can answer
-- two different asks) returns Flow.Wait again. That is the same wait going on: its time-out still counts from
-- when the step first waited, so signals that are not accepted neither move the flow nor keep it waiting longer.
-- A wait has a clock of its own only when the step is reached, or after its time-out.
--
-- Every way a flow ends goes through Finish below: the last step returned Flow.NEXT ("done"), a step returned
-- Flow.End(reason), a step threw or gave no answer ("failed"), Flow.Cancel, or a Start that replaces it. Finish
-- runs every undo not yet given, once, newest first, each guarded, and then emits "flow ended" (name, reason,
-- context) once. "flow began" (name, context) is emitted as a flow starts, before its first step, and "flow step"
-- (name, step name) as each step is reached, so a hearer can mark where a flow stood (features/diag/Steps).
--
-- Flow.Frame makes no garbage while no wait has run out. Nothing here asks the game for a timer.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal

local Flow = {}

Flow.NEXT = "next"
Flow.TIMEOUT = "timed out"

-- Steps called one after another with no wait between them, at most: a loop of steps that never waits fails here
-- instead of freezing the game.
local STEPS_MOST = 1000

Signal.Declare("flow ended")
Signal.Declare("flow began")
Signal.Declare("flow step")

local steps = {}                -- by step name: its function
local flows = {}                -- by flow name: { name, count, steps = names, place = by name, labels = by place, replace }
local flowNames = {}            -- the flow names in the order they were defined
local holds = {}                -- by flow name: how many hold it
local current = {}              -- by flow name: the flow that has not ended
local running, runningCount = {}, 0     -- every flow that has not ended
local listeners = {}            -- by signal name: the function that hears it for every waiting flow
-- A count that moves on at every wait and every waking. A wait is woken only by a signal or a frame that began
-- after it, so a step that waits again is not woken a second time by the signal that just woke it.
local turn = 0

function Flow.Step(name, fn)
  if type(name) ~= "string" or type(fn) ~= "function" then
    error("Flow.Step takes a name and a function", 2)
  end
  if steps[name] then
    error("Flow.Step: \"" .. name .. "\" is registered already", 2)
  end
  steps[name] = fn
end

function Flow.Define(name, stepNames, options)
  if type(name) ~= "string" or type(stepNames) ~= "table" or not stepNames[1] then
    error("Flow.Define takes a name and a list of step names", 2)
  end
  if flows[name] then
    error("Flow.Define: \"" .. name .. "\" is defined already", 2)
  end
  local way = options and options.whileRunning or "refuse"
  if way ~= "refuse" and way ~= "replace" then
    error("Flow.Define: whileRunning is \"refuse\" or \"replace\"", 2)
  end
  local made = { name = name, count = #stepNames, steps = stepNames, place = {}, labels = {}, replace = way == "replace" }
  for i = 1, made.count do
    made.place[stepNames[i]] = made.place[stepNames[i]] or i
    made.labels[i] = "flow \"" .. name .. "\", step \"" .. tostring(stepNames[i]) .. "\""
  end
  flows[name] = made
  flowNames[#flowNames + 1] = name
end

function Flow.Check()
  local missing = ""
  for i = 1, #flowNames do
    local made = flows[flowNames[i]]
    for at = 1, made.count do
      if not steps[made.steps[at]] then
        missing = missing .. " " .. made.labels[at] .. ";"
      end
    end
  end
  if missing ~= "" then
    error("Flow.Check: nobody registered" .. missing, 2)
  end
end

function Flow.To(stepName)
  return { kind = "to", step = stepName }
end

function Flow.Wait(timeoutMs, ...)
  return { kind = "wait", timeoutMs = timeoutMs, count = select("#", ...), ... }
end

function Flow.End(reason)
  return { kind = "end", reason = reason or "done" }
end

-- Runs the undo recorded at `handle`, unless it has run.
local function GiveBack(flow, handle)
  local undo = flow.took[handle * 2 - 1]
  if undo then
    flow.took[handle * 2 - 1] = false
    Guard.Call(flow.made.labels[flow.at], undo, flow.took[handle * 2])
  end
end

-- The one place a flow ends.
local function Finish(flow, reason)
  if flow.ended then
    return
  end
  flow.ended = reason
  flow.waitingSince, flow.parked = nil, false
  for i = 1, runningCount do
    if running[i] == flow then
      table.remove(running, i)
      runningCount = runningCount - 1
      break
    end
  end
  if current[flow.name] == flow then
    current[flow.name] = nil
  end
  for handle = flow.tookCount, 1, -1 do
    GiveBack(flow, handle)
  end
  if reason ~= "done" then
    Log.Add("flow F01", "%s: ended as \"%s\"", flow.made.labels[flow.at], tostring(reason))
  end
  Signal.Emit("flow ended", flow.name, reason, flow.context)
end

-- A fault of the flow's own making: written as a throw is, and the flow ends as failed.
local function Fail(flow, fault)
  Guard.Call(flow.made.labels[flow.at], error, fault, 0)
  Finish(flow, "failed")
end

function Flow.Took(flow, undo, value)
  if flow.ended then
    Guard.Call(flow.made.labels[flow.at], undo, value)
    return nil
  end
  local handle = flow.tookCount + 1
  flow.took[handle * 2 - 1], flow.took[handle * 2] = undo, value
  flow.tookCount = handle
  return handle
end

function Flow.Give(flow, handle)
  if type(handle) == "number" and handle >= 1 and handle <= flow.tookCount then
    GiveBack(flow, handle)
  end
end

function Flow.Cancel(flow, reason)
  reason = reason or "cancelled"
  if flow.stepping then
    flow.cancelling = flow.cancelling or reason
  else
    Finish(flow, reason)
  end
end

function Flow.Running(name)
  return current[name]
end

function Flow.Held(name)
  return (holds[name] or 0) > 0
end

-- Moves the flow to the step at `place`. True where that step is to be called now: false where the flow ended
-- (past its last step) or is held, in which case it is parked until its release.
local function Enter(flow, place)
  if place > flow.made.count then
    Finish(flow, "done")
    return false
  end
  flow.at = place
  Signal.Emit("flow step", flow.name, flow.made.labels[place])
  flow.parked = Flow.Held(flow.name)
  return not flow.parked
end

local Heard

-- The step asked to wait. Each signal it names is listened for from now on. The time-out's clock starts here,
-- unless the step was woken by a signal and waits on: then the wait it was in goes on.
local function Await(flow, answer)
  if type(answer.timeoutMs) ~= "number" or answer.timeoutMs <= 0 then
    return Fail(flow, "Flow.Wait needs a time-out in milliseconds: every wait has a bound")
  end
  for i = 1, answer.count do
    local name = answer[i]
    if not listeners[name] then
      local listener = function(...)
        Heard(name, ...)
      end
      if not Guard.Call(flow.made.labels[flow.at], Signal.On, name, listener) then
        return Finish(flow, "failed")
      end
      listeners[name] = listener
    end
    flow.waits[i] = name
  end
  flow.waitCount = answer.count
  if not flow.wokenBySignal then
    flow.deadline = Clock.Ms() + answer.timeoutMs
  end
  turn = turn + 1
  flow.waitingSince = turn
end

-- A step has returned: acts on its answer. True where the flow's next step is to be called now.
local function Settle(flow, ran, answer)
  flow.stepping = false
  local kind = type(answer) == "table" and answer.kind
  if not ran then
    Finish(flow, "failed")
  elseif flow.cancelling then
    Finish(flow, flow.cancelling)
  elseif answer == Flow.NEXT then
    return Enter(flow, flow.at + 1)
  elseif kind == "end" then
    Finish(flow, answer.reason)
  elseif kind == "wait" then
    Await(flow, answer)
  elseif kind == "to" and flow.made.place[answer.step] then
    return Enter(flow, flow.made.place[answer.step])
  elseif kind == "to" then
    Fail(flow, "Flow.To: this flow has no step \"" .. tostring(answer.step) .. "\"")
  else
    Fail(flow, "the step returned none of Flow.NEXT, Flow.To, Flow.Wait, Flow.End")
  end
  return false
end

local function Call(flow, signal, ...)
  flow.stepping = true
  flow.waitingSince = nil
  flow.wokenBySignal = signal ~= nil and signal ~= Flow.TIMEOUT
  local made = flow.made
  return Settle(flow, Guard.Call(made.labels[flow.at], steps[made.steps[flow.at]], flow, flow.context, signal, ...))
end

-- Calls the flow's step, then each next one, until a step waits, the flow is held or it ends.
local function Run(flow, signal, ...)
  local more = Call(flow, signal, ...)
  local calls = 1
  while more do
    if calls >= STEPS_MOST then
      return Fail(flow, "its steps ran " .. calls .. " times without a wait")
    end
    more = Call(flow)
    calls = calls + 1
  end
end

function Flow.Hold(name)
  if not flows[name] then
    error("Flow.Hold: no flow \"" .. tostring(name) .. "\" is defined", 2)
  end
  holds[name] = (holds[name] or 0) + 1
end

function Flow.Release(name)
  local count = holds[name] or 0
  if count == 0 then
    error("Flow.Release: \"" .. tostring(name) .. "\" is not held", 2)
  end
  holds[name] = count - 1
  local flow = current[name]
  if count == 1 and flow and flow.parked then
    flow.parked = false
    Run(flow)
  end
end

local function Awaits(flow, name)
  for i = 1, flow.waitCount do
    if flow.waits[i] == name then
      return true
    end
  end
  return false
end

-- Wakes every flow whose wait began before this call and fits: on `name` where a signal came, past its deadline
-- where `now` is given. A waking can start, end or wake other flows, so the list is looked through from its
-- start after each one; a flow woken here waits anew, if at all, with a later turn and is not woken twice.
local function Wake(name, now, ...)
  turn = turn + 1
  local before = turn
  local i = 1
  while i <= runningCount do
    local flow = running[i]
    local since = flow.waitingSince
    if since and since < before and ((now and now >= flow.deadline) or (not now and Awaits(flow, name))) then
      Run(flow, name, ...)
      i = 1
    else
      i = i + 1
    end
  end
end

function Heard(name, ...)
  Wake(name, nil, ...)
end

function Flow.Frame()
  if runningCount > 0 then
    Wake(Flow.TIMEOUT, Clock.Ms())
  end
end

function Flow.Start(name, context)
  local made = flows[name]
  if not made then
    error("Flow.Start: no flow \"" .. tostring(name) .. "\" is defined", 2)
  end
  if current[name] and made.replace then
    Flow.Cancel(current[name], "replaced")
  end
  if current[name] then
    return nil
  end
  local flow = {
    name = name, made = made, context = context, at = 1, ended = nil, stepping = false, cancelling = nil,
    parked = false, wokenBySignal = false, waits = {}, waitCount = 0, waitingSince = nil, deadline = 0,
    took = {}, tookCount = 0,
  }
  current[name] = flow
  runningCount = runningCount + 1
  running[runningCount] = flow
  Signal.Emit("flow began", name, context)
  if Enter(flow, 1) then
    Run(flow)
  end
  return flow
end

GM.Flow = Flow
