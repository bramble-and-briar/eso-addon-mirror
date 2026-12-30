-- Opt-in live adapter. No raw events are saved unless recording is also on.
IntelligentESOLive = {}
local live = IntelligentESOLive
local recorder, output = IntelligentESORecorder, IntelligentESOOutput
local stats = IntelligentESOStats
local namespace = "IntelligentESO.Dialogue"
local session, character, say, ticket, debugMode, preferences
local startedAt, collection
local origin, sequence, suspended, store, sourceRun, sourceSeq
local function clock()
    return ((GetGameTimeMilliseconds() - origin) % 4294967296) / 1000
end

local function inspect(self, q)
    q.wall = GetTimeStamp()
    q.sourceRun, q.sourceSeq = sourceRun, sourceSeq
    q.focusId = self.world.focus.id
    q.relevance = self.world.focus:relevance(q.wall)
end

local function refreshMonitoring()
    if not session then return end
    session.collection = collection
    session.inspect = collection and inspect or nil
    session.timer = (collection or debugMode) and GetGameTimeMilliseconds or nil
end

local function setDiagnostics(on)
    preferences.diagnostics = on
    if on then
        -- Keep the original key for existing saves and offline tools.
        character.bastian = character.bastian or {}
        local state = character.bastian
        state.startedAt = startedAt
        state.stats = state.stats or stats.new()
        -- Each enable or reset starts a new interval, even when resuming old totals.
        collection = {stats=state.stats}
    else
        collection = nil
    end
    refreshMonitoring()
end

local function record(q, outcome, reason)
    local counters = collection and q.collection == collection and collection.stats or nil
    if not counters and not debugMode then return end
    local e = stats.record(counters, q, q.visibleAt or clock(), outcome, reason)
    if debugMode and e then
        say(string.format("%s #%d priority %d: %s (%s), %d eligible, line %s, total %.0f ms, search %s ms",
            e.subject, e.trigger, e.priority, outcome, reason, e.eligible, tostring(e.line or "-"),
            e.totalMs, tostring(e.retrievalMs or "-")))
        if q.error then say(q.error) end
    end
end

local function report(q, _, reason)
    if reason ~= "selected" then
        local failed = reason == "selection error" or reason == "schema mismatch"
        record(q, failed and "failures" or "rejections", reason)
        return
    end

    local owner = session
    local id, why = output.present({
        companionId = q.companion, text = q.text, subject = q.subject, intent = q.intent,
        isValid = function(resuming)
            return owner == session and not suspended and owner:valid(q, clock(), resuming)
        end,
        onVisible = function(shown)
            q.visibleAt, q.ticket = clock(), shown
        end,
        onDelivered = function()
            -- Only now spend history. Anchor the gaps to the first display,
            -- preserving the cadence of successfully read subtitles.
            if owner == session and owner:acknowledge(q, q.visibleAt) then
                store:save(q.companion, q.visibleAt, q.voiceId)
            end
        end,
        onFinish = function(finished, phase, cause, display)
            if ticket == finished then ticket = nil end
            if owner.proposed == q then owner.proposed = nil end
            q.display, q.phase, q.endReason = display, phase, cause
            if q.acknowledged then
                record(q, "successes", "delivered")
            elseif q.visibleAt then
                record(q, "rejections", "unread")
            else
                record(q, cause == "display unavailable" and "failures" or "rejections",
                    cause or phase)
            end
        end
    })
    if id then
        ticket = id
    else
        owner.proposed = nil
        record(q, "failures", why or "presentation refused")
    end
end

local function observe(row)
    if suspended and row.event ~= "EVENT_PLAYER_ACTIVATED" then return end
    suspended = false
    sequence = sequence + 1
    sourceRun = row.startedAt and row.run
    sourceSeq = sourceRun and row.seq
    -- Recorder sequence and elapsed time may reset while the planner stays on.
    session:observe({seq=sequence, elapsedMs=math.floor(clock()*1000+0.5),
        startedAt=startedAt, event=row.event, state=row.state, probe=row.probe, args=row.args})
end

local function tick()
    if session and not suspended then session:tick(clock()) end
end

local function start()
    if session or not store then return end
    local locale = GetCVar("language.2")
    if locale ~= "en" then return say("Companion dialogue requires English.") end
    sequence, suspended = 0, false
    session = IntelligentESODialogue.new(locale, math.random, IntelligentESORuleData.rules.speech.reactionProbability, report)
    session.histories, session.live = store.histories, true
    session.cancelOutput = output.cancel
    session.places = IntelligentESOPlaces.new(store.companions)
    session.position = IntelligentESOProbes.position
    session.available = output.canPresent
    refreshMonitoring()
    EVENT_MANAGER:RegisterForUpdate(namespace, 100, tick)
    recorder.watch(observe)
end

local function stop()
    if not session then return end
    EVENT_MANAGER:UnregisterForUpdate(namespace)
    if ticket then output.cancel("dialogue disabled") end
    session:finish("dialogue disabled")
    recorder.watch(nil)
    session = nil
end

function live.suspend()
    if not session then return end
    suspended = true
    if ticket then output.cancel("loading") end
    session:finish("loading")
end

function live.initialize(saved, log)
    say, origin = log, GetGameTimeMilliseconds()
    saved.preferences = saved.preferences or {}
    character, preferences, startedAt = saved, saved.preferences, GetTimeStamp()
    setDiagnostics(preferences.diagnostics == true)
    local problem
    store, problem = IntelligentESOSpeechHistory.open(saved, startedAt)
    if problem then say(problem .. " Automatic dialogue disabled.") end
end

function live.activate()
    if preferences.enabled then start() end
end

function live.command(arg)
    if arg == "places" then
        local id = GetActiveCompanionDefId() or 0
        if id==0 or not store then return say("No active companion or dialogue store.") end
        return say(IntelligentESOPlaces.describe(store.companions[id], IntelligentESOProbes.position()))
    elseif arg == "dialogue on" or arg == "dialogue off" then
        preferences.enabled = arg == "dialogue on"
        if preferences.enabled then start() else stop() end
    elseif arg == "diagnostics" or arg:match("^diagnostics ") then
        if arg == "diagnostics on" or arg == "diagnostics off" then
            local on = arg == "diagnostics on"
            if preferences.diagnostics ~= on then setDiagnostics(on) end
        elseif arg ~= "diagnostics" and arg ~= "diagnostics status" then
            return say("/ieso diagnostics on|off|status")
        end
        return say("Collect diagnostics " .. (collection and "on" or "off") .. " for this character.")
    elseif arg == "dialogue debug on" or arg == "dialogue debug off" then
        debugMode = arg == "dialogue debug on"
        refreshMonitoring()
    elseif arg == "dialogue stats" or arg == "stats" then
        if not collection then say("Collection off. Use /ieso diagnostics on to collect new data.") end
        local counters = character.bastian and character.bastian.stats
        if not counters then return say("No saved dialogue statistics.") end
        return stats.print(counters, say)
    elseif arg == "dialogue stats reset" then
        if character.bastian then character.bastian.stats = nil end
        if collection then setDiagnostics(true) end
        return say("Dialogue timing and outcome counters reset.")
    elseif arg ~= "dialogue" and arg ~= "dialogue status" then
        return say("/ieso dialogue on|off|status|stats|debug on|debug off")
    end
    if IntelligentESOSettings and (arg == "dialogue status" or arg == "dialogue on") then
        say(IntelligentESOSettings.activeStatus())
    end
    say(string.format("Companion dialogue %s, debug %s",
        session and "on" or "off", debugMode and "on" or "off"))
end
