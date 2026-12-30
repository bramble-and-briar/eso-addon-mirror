-- The trace and the independent assisted quest clock are character-local.
IntelligentESORecorder = {}
local recorder = IntelligentESORecorder
local capacity, combatCapacity = 2048, 256
local saved, trace, run, probes, listener

local function reset()
    trace = {total = 0, runs = 0, rows = {}, capacity = capacity, offset = 0}
    saved.trace = trace
end

function recorder.initialize(observers)
    probes = observers
    saved = ZO_SavedVars:NewCharacterIdSettings("IntelligentESOSaved", 1, nil, {})
    if probes and probes.initialize then probes.initialize(saved) end
    trace = saved.trace
    run = nil -- recording always requires opt-in after login or reload
    if not trace then
        reset()
    elseif trace.capacity ~= capacity then
        -- The old ring may have wrapped. Keep absolute sequence numbers for
        -- joins, but start the enlarged, dense array at the oldest saved row.
        table.sort(trace.rows, function(a, b) return a.seq < b.seq end)
        trace.offset = trace.total - #trace.rows
        trace.capacity = capacity
    end
    return saved
end

local function start(mode)
    if run then return end
    trace.runs = trace.runs + 1
    run = {
        startedMs = GetGameTimeMilliseconds(),
        startedAt = GetTimeStamp(),
        api = GetAPIVersion(),
        locale = GetCVar("language.2") or "unknown",
    }
    -- A separate per-run ring keeps combat bursts out of the general timeline.
    trace.combat = {run = trace.runs, mode = mode, total = 0, signals = 0, errors = 0,
        results = {}, rows = {}}
    if probes then
        if listener then probes.stop() end
        probes.start(trace.combat)
    end
end

local function timelineSlot(sequence)
    return (sequence - trace.offset - 1) % capacity + 1
end

local function combatSlot(sequence)
    return (sequence - 1) % combatCapacity + 1
end

-- Full mode includes unrelated results and errors. Reuse
-- slots on wrap. Never retain names or sample the world on this high-rate path.
function recorder.combat(result, isError, sourceType, targetType, value,
                         sourceId, targetId, abilityId, signal)
    if not run then return end
    local c = trace.combat
    c.total = c.total + 1
    if isError then c.errors = c.errors + 1 end
    if signal and not isError then c.signals = c.signals + 1 end
    c.results[result] = (c.results[result] or 0) + 1
    local pos = combatSlot(c.total)
    local entry = c.rows[pos] or {}
    c.rows[pos] = entry
    entry.seq = c.total
    entry.elapsedMs = (GetGameTimeMilliseconds() - run.startedMs) % 4294967296
    entry.result, entry.isError, entry.signal = result, isError, signal
    entry.sourceType, entry.targetType = sourceType, targetType
    entry.sourceId, entry.targetId = sourceId, targetId
    entry.value, entry.abilityId = value, abilityId
    return entry.seq
end

local function combatSummary(say, showDeaths)
    local c = trace.combat
    if not c then return say("No combat diagnostics yet.") end
    say(string.format("run %d: %d combat events, %d death signals, %d errors, %d overwritten",
        c.run, c.total, c.signals, c.errors, c.total - #c.rows))
    local d = c.deaths
    if d then
        say(string.format("%s: %d distinct deaths, player %d, pet %d, unattributed %d",
            c.mode, d.total, d.player, d.pet, d.unattributed))
        say(string.format("Merged %d repeat signals, missing ID %d, over limit %d",
            d.duplicates, d.missingId, d.skipped))
    end
    if showDeaths then
        if not d then return say("This run predates death aggregation.") end
        for seq = math.max(1, d.total - 4), d.total do
            local entry = d.rows[combatSlot(seq)]
            local candidate = entry.candidate
            local detail = "unknown target"
            if candidate then
                detail = "possible " .. candidate.name
                if candidate.ambiguous then
                    detail = detail .. " (ambiguous)"
                else
                    detail = detail .. " (estimated difficulty " .. tostring(candidate.difficulty) .. ")"
                end
            end
            say(string.format("#%d +%dms %s, %s", seq, entry.elapsedMs, entry.source, detail))
        end
        return
    end
    for seq = math.max(1, c.total - 4), c.total do
        local e = c.rows[combatSlot(seq)]
        say(string.format("#%d +%dms result %s, types %s -> %s, ability %s",
            seq, e.elapsedMs, e.signal or tostring(e.result), tostring(e.sourceType),
            tostring(e.targetType), tostring(e.abilityId)))
    end
end

-- Preserve positional nils without sparse arrays. Never persist game objects.
local function argument(value)
    local kind = type(value)
    if kind == "string" or kind == "boolean" or kind == "number" then return value end
    return {kind = kind}
end

-- A live subscriber receives completed events, without allocating a saved trace
-- or changing the sequence or start time of an existing recording.
function recorder.watch(callback)
    listener = callback
    if run then
        if listener then recorder.capture("PROBE_SNAPSHOT", 0) end
    elseif listener then
        probes.start(nil)
    else
        probes.stop()
    end
end

function recorder.capture(eventName, eventCode, ...)
    return recorder.captureWith(nil, eventName, eventCode, ...)
end

function recorder.captureWith(extra, eventName, eventCode, ...)
    if not run and (not listener or eventName == "PROBE_OUTPUT") then return end
    local elapsed = run and (GetGameTimeMilliseconds() - run.startedMs) % 4294967296
    local args = {}
    for i = 1, select("#", ...) do
        args[i] = argument(select(i, ...))
    end
    local sequence = trace.total + 1
    local row = {
        seq = sequence, run = trace.runs, startedAt = run and run.startedAt, elapsedMs = elapsed,
        api = run and run.api, locale = run and run.locale, event = eventName, code = eventCode, args = args,
        state = {
            zone = GetUnitZone("player"),
            mounted = IsMounted(),
            companionId = GetActiveCompanionDefId() or 0,
        },
    }
    if run then
        trace.rows[timelineSlot(sequence)] = row
        trace.total = sequence
    end
    if IntelligentESOSettings then
        row.state.voiceId = IntelligentESOSettings.resolve(row.state.companionId)
    end
    if probes then probes.enrich(row) end
    if extra then
        for key, value in pairs(extra) do row.probe[key] = value end
    end
    if row.probe and row.probe.position then row.state.zoneId = row.probe.position.zoneId end
    if probes and run then probes.finalize(row) end
    if listener and eventName ~= "PROBE_OUTPUT" then listener(row) end
    return row
end

function recorder.status()
    return string.format("recording %s - %d/%d events - %d overwritten",
        run and "on" or "off", #trace.rows, capacity, trace.total - #trace.rows)
end

local function summary(p)
    if not p then return "" end
    local parts = {}
    if p.focus then
        local q = p.focus.quest
        parts[#parts+1] = "focus " .. (q and (q.category .. " #" .. q.id) or p.focus.status)
    end
    if p.eventQuest then parts[#parts+1] = "quest " .. p.eventQuest.category end
    if p.health then parts[#parts+1] = "HP " .. p.health.current .. "/" .. p.health.maximum end
    if p.target then
        parts[#parts+1] = p.target.name .. " " .. (p.target.disposition or "unclassified")
            .. " difficulty " .. tostring(p.target.difficulty)
    elseif p.lost then parts[#parts+1] = "target lost" end
    if p.signal then
        parts[#parts+1] = p.signal .. " source " .. p.source
    elseif p.source then
        parts[#parts+1] = "killing blow by " .. p.source
    end
    if #parts == 0 then return "" end
    return " - " .. table.concat(parts, ", ")
end

local function tail(count, say)
    if trace.total == 0 then return say("No recorded events.") end
    for seq = math.max(trace.total - #trace.rows + 1, trace.total - count + 1), trace.total do
        local row = trace.rows[timelineSlot(seq)]
        local args = {}
        for i, value in ipairs(row.args) do
            args[i] = type(value) == "table" and ("<" .. value.kind .. ">") or tostring(value)
        end
        say(string.format("run %d #%d +%dms %s (%s) - %s, mounted %s, companion %s",
            row.run, row.seq, row.elapsedMs, row.event, table.concat(args, ", "),
            row.state.zone or "unknown", tostring(row.state.mounted), tostring(row.state.companionId)) .. summary(row.probe))
    end
end

function recorder.command(arg, say)
    if arg == "start" or arg == "start full" then
        local mode = arg == "start full" and "full" or "selective"
        if run and mode ~= trace.combat.mode then
            return say("Use /ieso stop before changing combat capture mode.")
        end
        start(mode)
        say("Combat capture: " .. mode)
    elseif arg == "stop" then
        if run then
            if probes then probes.stop() end
            run = nil
            if listener then probes.start(nil) end
        end
    elseif arg == "sample" and probes then
        if not run then return say("Start recording with /ieso start first.") end
        recorder.capture("PROBE_SNAPSHOT", 0)
        return tail(1, say)
    elseif arg == "combat" or arg == "deaths" then
        return combatSummary(say, arg == "deaths")
    elseif arg == "clear" then
        if run then return say("Stop recording with /ieso stop before clearing.") end
        reset()
    elseif arg == "tail" or arg:match("^tail%s+%d+$") then
        local count = tonumber(arg:match("%d+$") or "5")
        if count < 1 or count > 10 then return say("Use /ieso tail 1 through 10.") end
        return tail(count, say)
    else
        say("/ieso dialogue on|off|stats|debug on|debug off")
        say("/ieso diagnostics on|off|status")
        say("/ieso preview [delay] | cancel | output")
        return say("/ieso status | start [full] | stop | sample | combat | deaths | tail [1-10] | clear | on | off")
    end
    say(recorder.status())
end
