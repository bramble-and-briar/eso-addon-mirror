-- One terminal observation per opportunity. Durations are in milliseconds.
IntelligentESOStats = {}
local stats = IntelligentESOStats
local limit = 256

local function counters()
    return {attempts=0, successes=0, failures=0, rejections=0, retrievals=0,
        totalMs=0, decisionMs=0, retrievalMs=0}
end

function stats.new()
    local result = counters()
    result.subjects, result.reasons, result.samples = {}, {}, {}
    return result
end

local function count(t, event)
    t.attempts = t.attempts + 1
    t[event.outcome] = t[event.outcome] + 1
    if event.reason == "delivered" or event.reason == "unread" then
        t[event.reason] = (t[event.reason] or 0) + 1
    end
    t.totalMs = t.totalMs + event.totalMs
    t.decisionMs = t.decisionMs + event.decisionMs
    if event.retrievalMs ~= nil then
        t.retrievals = t.retrievals + 1
        t.retrievalMs = t.retrievalMs + event.retrievalMs
    end
end

function stats.record(t, q, now, outcome, reason)
    if q.terminal then return end
    q.terminal = true
    local event = {
        seq=t and t.attempts+1, trigger=q.seq, subject=q.subject, companionId=q.companion, voiceId=q.voiceId,
        sourceRun=q.sourceRun, sourceSeq=q.sourceSeq, ticket=q.ticket,
        visibleMs=q.display and q.display.visibleMs, pausedMs=q.display and q.display.pausedMs,
        phase=q.phase, endReason=q.endReason, interactionType=q.display and q.display.interactionType,
        pauseReason=q.display and q.display.pauseReason, combatGrace=q.display and q.display.combatGrace,
        loot=q.display and q.display.loot,
        outcome=outcome, reason=reason, blocked=q.blocked,
        priority=q.priority, category=q.category, winner=q.winner,
        targetHP=q.targetHP, difficulty=q.difficulty, combatSeconds=q.combatSeconds,
        healthLoss=q.healthLoss, pressureSeconds=q.pressureSeconds,
        line=q.line, meaning=q.meaning, eligible=q.eligible or (q.candidates and #q.candidates) or 0,
        totalMs=math.max(0, (now-q.created)*1000), decisionMs=q.decisionMs or 0,
        retrievalMs=q.retrievalMs, gate=q.gate, facts=q.facts, measurements=q.measurements, error=q.error,
        focusId=q.focusId, relevance=q.relevance, time=q.wall
    }
    if not t then return event end -- debug chat only, no history or counters
    local part = t.subjects[q.subject] or counters()
    t.subjects[q.subject] = part
    count(t, event)
    count(part, event)
    if event.category and (reason == "delivered" or reason == "unread") then
        t.categories = t.categories or {}
        local group = t.categories[event.category] or {}
        t.categories[event.category] = group
        group[reason] = (group[reason] or 0) + 1
    end
    t.reasons[reason] = (t.reasons[reason] or 0) + 1
    t.samples[(event.seq-1) % limit+1] = event
    return event
end

function stats.percentiles(t, field, subject)
    local values = {}
    for _, e in pairs(t.samples) do
        if e[field] ~= nil and (not subject or e.subject == subject) then
            values[#values + 1] = e[field]
        end
    end
    table.sort(values)
    local n = #values
    return values[math.ceil(0.5*n)], values[math.ceil(0.95*n)], n
end

function stats.print(t, say)
    say(string.format("%d outcomes: %d successes, %d failures, %d rejections. %d retrievals.",
        t.attempts, t.successes, t.failures, t.rejections, t.retrievals))
    local read, unread = t.delivered or 0, t.unread or 0
    if read + unread > 0 then
        say(string.format("Delivery: %d read, %d unread (%.1f%% read)", read, unread, 100*read/(read+unread)))
    end
    for _, field in ipairs({"totalMs", "decisionMs", "retrievalMs"}) do
        local median, p95, n = stats.percentiles(t, field)
        if n > 0 then
            local count = field == "retrievalMs" and t.retrievals or t.attempts
            say(string.format("%s: sum %.1f, mean %.3f, recent p50 %.1f, p95 %.1f (n=%d)",
                field, t[field], t[field]/count, median, p95, n))
        end
    end
    for reason, n in pairs(t.reasons) do say(string.format("%s: %d", reason, n)) end
end
