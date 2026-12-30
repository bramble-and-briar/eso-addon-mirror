-- Reaction planner for ordered recorder rows. Advance only to observed times.
IntelligentESODialogue = {}
local Session = IntelligentESODialogue
Session.__index = Session
local selector, data = IntelligentESOSelector, IntelligentESORuleData
local speech, combat = data.rules.speech, data.rules.combat

function Session.new(locale, draw, talk, report)
    assert(type(draw) == "function" and talk >= 0 and talk <= 1)
    return setmetatable({
        locale = locale, draw = draw, talk = talk, report = report,
        situations = IntelligentESOSituations.new(), places = IntelligentESOPlaces.new(),
        histories = {}, world = IntelligentESOWorld.new(), pending = {}
    }, Session)
end

local function epoch(world)
    local p = world.presence[#world.presence]
    if p and p["end"] == world.seq and p.companionId > 0 then return p.start end
end

local function snapshot(self, q, now)
    local slots = self.world:snapshot(now)
    self.situations:fill(slots)
    if self.moving ~= nil and self.situations:get("ride") then
        slots[data.ids["world.moving"]] = {"known", self.moving}
    end
    for key, value in pairs(q.facts) do slots[data.ids[key]] = {"known", value} end
    return slots
end

function Session:retrieve(q, now, history)
    local slots = snapshot(self, q, now)
    local started = self.timer and self.timer()
    local choices, rejection = selector.retrieve(self.locale, q.voiceId or q.companion, q.subject, slots, now, history)
    if started then q.retrievalMs = (self.timer() - started) % 4294967296 end
    return choices, rejection
end

-- A reticle sample measures durability. Difficulty alone never promotes a
-- target. No identity, boss status or personal danger is inferred from HP.
local difficulty = combat.difficulty
local grades = {difficulty.easy, difficulty.normal, difficulty.hard, difficulty.deadly}
local function strength(target)
    if not target or target.disposition ~= "hostile" then return end
    local hp = target.maximum
    if type(hp) ~= "number" or not (hp > 0 and hp < math.huge) then return end
    local bulk = hp / (hp + combat.healthScale)
    local grade = grades[target.difficulty]
    if not grade then return bulk, data.enums.strengthSource.health end
    return combat.healthWeight * bulk + (1 - combat.healthWeight) * grade,
        data.enums.strengthSource.combined
end

local function priority(kind, facts)
    local base = data.rules.reactions[kind].priority
    if kind == "target" then
        return base + math.floor(speech.targetStrengthBonus * (facts["world.target.strength"] or 0) + 0.5)
    elseif kind == "combat" then
        local tone = facts["subject.encounter.tone"]
        if tone == data.enums.encounterTone.concern then base = speech.concernPriority
        elseif tone == data.enums.encounterTone.sustained then base = speech.sustainedPriority end
        return base + math.floor(speech.intensityBonus * facts["subject.encounter.intensity"] + 0.5)
    end
    return base
end

-- Higher priority first. Equal ranks favor the nearer deadline, then event order.
local function precedes(a, b)
    if a.priority ~= b.priority then return a.priority > b.priority end
    if a.expires ~= b.expires then return a.expires < b.expires end
    return a.seq < b.seq
end

local function bind(q, edges)
    if not edges then return end
    q.edges, q.measurements = edges, {}
    for name, edge in pairs(edges) do
        q.facts["subject.situation." .. name] = edge.level
        for key, value in pairs(edge.instance.variables) do
            q.measurements[name .. "." .. key] = value
        end
    end
end

local function opportunity(self, kind, lifetime, facts, edges, visit)
    local w = self.world
    local q = {
        priority = priority(kind, facts), category = data.rules.reactions[kind].category,
        subject = kind, seq = w.seq, created = w.now, epoch = epoch(w),
        collection = self.collection,
        companion = w.values.companionId, voiceId = self.voiceId, facts = facts or {},
        expires = w.now + (lifetime or speech.lifetimeSeconds),
        due = w.now + speech.coalesceSeconds
    }
    if not q.epoch then
        self.report(q, w.now, "no companion")
        return
    end
    bind(q, edges)
    if visit then
        q.visit = visit
        q.measurements = {placeId=visit.place.id, zoneId=visit.place.zoneId,
            visit=visit.visit, distanceMeters=visit.distance}
    end
    if self.inspect then self:inspect(q) end
    if #self.pending >= speech.pendingCapacity then
        table.sort(self.pending, precedes)
        if not precedes(q, self.pending[#self.pending]) then
            self.report(q, w.now, "queue full")
            return
        end
        self.report(table.remove(self.pending), w.now, "queue full")
    end
    -- Let callbacks in the same short burst compete on one wake. Never
    -- postpone an older entry indefinitely as new observations trickle in.
    for _, other in ipairs(self.pending) do
        if w.now - other.created <= speech.coalesceSeconds then
            other.due = math.max(other.due, q.due)
        end
    end
    self.pending[#self.pending + 1] = q
    return q
end

local function invalid(self, q)
    local w = self.world
    if q.epoch ~= epoch(w) then return "presence changed" end
    if w.values.alive == false then return "player dead" end
    if (q.subject == "mount" or q.subject == "ride") and not w.values.mounted then return "dismounted" end
    if q.edges and not self.situations:valid(q.edges) then return "situation changed" end
    if q.subject == "dismount" and w.values.mounted ~= false then return "mounted" end
    if q.subject == "target" and q.seq ~= self.target then return "target changed" end
    if q.subject == "focus" and q.questId ~= w.focus.id then return "focus changed" end
    if q.visit and not self.places:valid(q.visit, nil, q.acknowledged) then return "place changed" end
    if q.cancel then return q.cancel end
end

local function evaluate(self, q, now, winner)
    local v, history = self.world.values, self.histories[q.companion]
    local reason = invalid(self, q)
    if reason then return reason end
    if now > q.expires then return "expired" end
    -- A quest can advance just before combat exit. Give all reactions the
    -- same close-of-encounter deadline so callback order cannot win the race.
    local f = self.fight
    if f and f.exit and f.reaction then
        q.due = math.max(q.due, f.exit + combat.graceSeconds)
    end
    if now < q.due then return end
    if v.alive ~= true or v.inCombat == nil or v.interacting == nil then
        return "availability unknown"
    end
    if winner then
        q.winner = winner.seq
        return "lower priority"
    end
    if self.output then
        q.blocked = "presentation"
        return
    end
    if v.inCombat or v.interacting then
        q.blocked = v.inCombat and "combat" or "interaction"
        return
    end
    local lastCategory = history.categories[q.category]
    local categoryAt = lastCategory and lastCategory + data.rules.categoryCooldownSeconds[q.category] or 0
    local speakerAt = history.last and history.last + speech.speakerCooldownSeconds or 0
    if now < math.max(speakerAt, categoryAt) then
        q.due = math.max(speakerAt, categoryAt)
        q.blocked = categoryAt > speakerAt and "category cooldown" or "cooldown"
        return
    end
    if self.available then
        local available, why = self.available()
        if not available then
            q.blocked = why
            return
        end
    end
    local choices, rejection = self:retrieve(q, now, history)
    -- Offline replay audits exact IDs. Live diagnostics only need a count.
    if not self.live then
        q.candidates = {}
        for _, choice in ipairs(choices) do
            for _, entry in ipairs(choice.lines) do
                q.candidates[#q.candidates + 1] = entry.line.id
            end
        end
    elseif self.timer then
        q.eligible = 0
        for _, choice in ipairs(choices) do q.eligible = q.eligible + #choice.lines end
    end
    if rejection then return rejection end
    q.gate = self.draw()
    if q.gate >= self.talk then return "chose silence" end
    q.meaningDraw, q.lineDraw = self.draw(), self.draw()
    local meaning, line = selector.choose(choices, q.meaningDraw, q.lineDraw)
    q.meaning, q.intent, q.line, q.text = meaning.id, meaning.intent, line.id, line.text
    q.meaningRecord, q.lineRecord = meaning, line
    return "selected"
end

-- A pending ticket is rechecked with current facts. Do not sample again.
function Session:valid(q, now, resuming)
    if invalid(self, q) or now > q.expires or (q.acknowledged and not resuming) then return false end
    if q.visit and self.position and not self.places:valid(q.visit, self.position, q.acknowledged) then return false end
    local slots = snapshot(self, q, now)
    local m, line = q.meaningRecord, q.lineRecord
    if m.usesFocus or line.usesFocus or q.subject == "focus" then
        local r = slots[data.ids["world.focusQuest.relevance"]]
        if r[1] ~= "known" or r[2] <= 0 then return false end
    end
    return IntelligentESORules.eligible(slots, now, m, line)
end

function Session:acknowledge(q, now)
    if q.acknowledged or not q.lineRecord or (self.live and self.proposed ~= q) then return false end
    q.acknowledged = true
    selector.commit(self.histories[q.companion], now, q.subject, q.meaningRecord, q.lineRecord)
    if q.visit then self.places:mention(q.visit, self.wallStart+now) end
    if q.edges and q.meaningRecord.situation then
        self.situations:acknowledge(q.edges, now, q.meaningRecord.situation)
    end
    return true
end

-- Only a finalized encounter advances a streak. Include all late death
-- updates, even if the original speech opportunity is blocked by a cooldown.
local function finalize(self, now)
    local f = self.fight
    if not f or not f.exit or f.finalized or now < f.exit + combat.graceSeconds then return end
    f.finalized = true
    if f.witness and f.speaker then
        self.places:fight(f.speaker, f.position, self.wallStart+f.exit, f.intensity)
    end
    local q = f.reaction
    if not q or q.cancel or q.epoch ~= epoch(self.world) then return end
    local edges = self.situations:observe("encounter", f.exit + combat.graceSeconds, snapshot(self, q, now))
    bind(q, edges)
    if edges and self.reviewEdges then self:reviewEdges(q) end
end

local function pump(self, now)
    finalize(self, now)
    self.situations:tick(now)
    local waiting, winner = {}, nil
    if #self.pending > 1 then table.sort(self.pending, precedes) end
    for _, q in ipairs(self.pending) do
        local started = self.timer and self.timer()
        local ok, reason = pcall(evaluate, self, q, now, winner)
        if started then
            q.decisionMs = (q.decisionMs or 0) + (self.timer() - started) % 4294967296
        end
        if not ok then
            q.error = tostring(reason)
            reason = "selection error"
        end
        if reason then
            -- An empty pool falls through without a draw. A deliberate
            -- silence consumes the choice just like a selected line.
            if reason == "selected" or reason == "chose silence" then winner = q end
            if reason == "selected" and self.live then self.proposed = q end
            local delivered = self.report(q, now, reason)
            if reason == "selected" and delivered then self:acknowledge(q, now) end
        else
            waiting[#waiting + 1] = q
        end
    end
    self.pending = waiting
end

-- Fire intervening deadlines before the next callback. A callback at the
-- exact deadline updates facts first. Blocked work never spins or rerolls.
local function before(self, stop)
    while true do
        local wake
        for _, q in ipairs(self.pending) do
            local t = math.min(q.due, q.expires + 0.001)
            if t <= self.clock then t = q.expires + 0.001 end
            if t < stop and (not wake or t < wake) then wake = t end
        end
        if not wake then break end
        self.clock = wake
        pump(self, wake)
    end
end

local function clear(self, now, reason)
    if self.proposed and self.cancelOutput then self.cancelOutput(reason) end
    for _, q in ipairs(self.pending) do self.report(q, now, reason) end
    self.pending, self.fight, self.target, self.chat = {}, nil, nil, nil
    self.output, self.outputStart, self.outputHistory, self.proposed = nil, nil, nil, nil
    self.situations:reset()
    self.places.current = nil
    self.moving = nil
end

-- Integrate health over observed combat time, excluding gaps between
-- merged segments. Sum drops even when healing masks them at combat exit.
local function observeHealth(f, w, sampled)
    if f.checked and f.previous and f.previous < 0.5 then
        f.pressure = f.pressure + w.now - f.checked
    end
    f.checked = w.now
    if not sampled then return end
    local health = w.values.health
    if health then
        f.initial = f.initial or health
        f.low = math.min(f.low or 1, health)
        if f.previous then f.loss = f.loss + math.max(0, f.previous - health) end
    end
    f.previous = health
end

local function intensity(f)
    local drop = f.initial and (f.initial - f.low) or 0
    return 0.30 * drop
        + 0.25 * math.min(1, f.loss / combat.lossScale)
        + 0.20 * math.min(1, f.pressure / combat.pressureSeconds)
        + 0.15 * math.min(1, f.duration / combat.durationScaleSeconds)
        + 0.10 * (f.peak or 0)
end

-- Pick a compatible pool before drawing. Novelty must never turn concern
-- into casual advice, even when every concerned meaning is cooling down.
local function tone(f)
    local tones = data.enums.encounterTone
    if f.low and f.low <= combat.concernHealth then return tones.concern end
    if f.duration >= combat.sustainedSeconds or f.intensity >= combat.sustainedIntensity then
        return tones.sustained
    end
    return tones.routine
end

local function encounter(self, row)
    local w, f, event = self.world, self.fight, row.event
    if f and f.exit and (f.finalized or w.now > f.exit + combat.graceSeconds) then f = nil end
    if event == "EVENT_PLAYER_COMBAT_STATE" and row.args[1] == true then
        for _, q in ipairs(self.pending) do
            if q.subject == "combat" then q.cancel = "combat resumed" end
        end
        if not f then
            f = {first = w.seq, ids = {}, count = 0, loss = 0, pressure = 0, duration = 0}
        end
        if f.exit then f.checked, f.previous = nil, nil end
        f.start = f.start or w.now
        f.exit, f.reaction = nil, nil
    end
    self.fight = f
    if not f then return end
    local p = row.probe or {}
    if not f.exit then
        observeHealth(f, w, p.health or (event == "EVENT_POWER_UPDATE" and row.args[1] == "player"))
        local score = strength(p.target)
        if score then f.peak = math.max(f.peak or 0, score) end
    end
    if event == "EVENT_COMBAT_EVENT" and p.signal and not row.args[2] then
        local id = p.targetId
        if type(id) == "number" and id > 0 and not f.ids[id] and f.count < combat.encounterCapacity then
            f.ids[id], f.count = true, f.count + 1
            if f.reaction then
                f.reaction.facts["subject.encounter.observedDeaths"] = f.count
            end
        end
    end
    if event == "EVENT_PLAYER_COMBAT_STATE" and row.args[1] == false and not f.exit then
        f.exit = w.now
        f.duration = f.duration + (w.now - f.start)
        f.start = nil
        f.intensity = intensity(f)
        local witness = w:witnessed(w.values.companionId, f.first, w.seq)
        f.witness, f.speaker, f.position = witness, w.values.companionId, p.position
        local q = opportunity(self, "combat", speech.combatLifetimeSeconds, {
            ["subject.encounter.tone"] = tone(f),
            ["subject.encounter.intensity"] = f.intensity,
            ["subject.encounter.durationMs"] = math.floor(f.duration * 1000 + 0.5),
            ["subject.encounter.peakStrength"] = f.peak,
            ["subject.encounter.strengthKnown"] = f.peak ~= nil,
            ["subject.witness.encounter"] = witness,
            ["subject.encounter.age"] = w.now,
            ["subject.encounter.lowestHealth"] = f.low,
            ["subject.encounter.observedDeaths"] = f.count
        })
        if q then
            q.first, q.due = f.first, w.now + combat.graceSeconds
            q.combatSeconds, q.healthLoss, q.pressureSeconds = f.duration, f.loss, f.pressure
            f.reaction = q
        end
    end
end

function Session:observe(row)
    local w, event, p = self.world, row.event, row.probe or {}
    local now, previous, mounted = row.elapsedMs / 1000, w.values.companionId, w.values.mounted
    self.wallStart = self.wallStart or row.startedAt or 0
    local gap = w.seq and row.seq ~= w.seq + 1
    if gap then clear(self, now, "recording gap")
    elseif self.clock and not self.live then before(self, now)
    elseif self.fight and self.fight.exit and now > self.fight.exit + combat.graceSeconds then
        finalize(self, now)
    end
    local zone, zoneId, oldEpoch = w.zone, w.values.zoneId, epoch(w)
    w:observe(row)
    self.clock = w.now
    local speaker = w.values.companionId
    -- Legacy recordings and synthetic fixtures use the original numeric partition.
    self.voiceId = (row.state or row).voiceId or speaker
    if speaker ~= previous then
        -- Settle the old ticket against its original speaker before switching.
        if self.proposed and self.cancelOutput then self.cancelOutput("companion changed") end
        self.proposed = nil
        self.history = nil
        if speaker and speaker > 0 then
            self.history = self.histories[speaker] or selector.history()
            self.histories[speaker] = self.history
        end
    end
    if event == "EVENT_PLAYER_ACTIVATED" or (zone and w.zone ~= zone)
        or (zoneId and w.values.zoneId and zoneId~=w.values.zoneId) then
        clear(self, now, "location changed")
        -- Wayshrine loads can report zero on activation and restore the ID
        -- on any later observation, even before EVENT_COMPANION_ACTIVATED.
        -- Keep the new presence interval for witnesses, skip only greetings.
        self.arrivalUntil = now + speech.arrivalQuietSeconds
    end
    local current = epoch(w)
    self.situations:tick(now)
    if not current or current ~= oldEpoch or w.values.alive ~= true then
        self.situations:reset()
        self.places.current = nil
        self.moving = nil
    end
    if event == "EVENT_PLAYER_COMBAT_STATE" and w.values.inCombat then
        self.situations:stop("combat")
        for _, q in ipairs(self.pending) do
            if q.visit then q.cancel = "combat started" end
        end
    end
    if current and w.values.alive and p.position~=nil then
        local visit, facts = self.places:observe(speaker,p.position,self.wallStart+now)
        if visit and w.values.inCombat==false and event~="EVENT_PLAYER_COMBAT_STATE" then
            opportunity(self,"place",12,facts,nil,visit)
        end
    end
    if w.values.mounted == false then
        if mounted or self.moving ~= nil then self.situations:stop("dismount") end
        self.moving = nil
    end
    if event == "PROBE_MOTION" then
        if p.interrupted then self.situations:stop("interruption") end
        self.moving = p.moving
        if current and w.values.alive and type(p.moving) == "boolean" then
            local slots = w:snapshot()
            slots[data.ids["world.moving"]] = {"known", p.moving}
            local edges = self.situations:observe("motion", now, slots)
            if edges then opportunity(self, "ride", 12, nil, edges) end
        end
    end
    if event == "PROBE_OUTPUT" then
        local phase, id = row.args[1], row.args[2]
        -- The live recorder does not echo output to its listener. When consuming
        -- raw observations, a visible or paused ticket only occupies the panel.
        if phase == "pending" then
            self.output, self.outputStart, self.outputHistory = id, nil, nil
        elseif phase == "visible" then
            self.output, self.outputStart, self.outputHistory = id, row.elapsedMs, self.history
        elseif id and id == self.output then
            local terminal = phase == "completed" or phase == "interrupted" or phase == "cancelled"
            local start = self.outputStart
            if start and self.outputHistory and (terminal or phase == "delivered") then
                local visibleMs = p.visibleMs or (row.elapsedMs - start)
                if visibleMs >= data.rules.delivery.readMs then self.outputHistory.last = start / 1000 end
            end
            if terminal then self.output, self.outputStart, self.outputHistory = nil, nil, nil end
        end
    end
    if w.focus.changed then
        local q = opportunity(self, "focus", nil, IntelligentESOQuests.eventFacts(w.focus.quest, w.now))
        if q then q.questId = w.focus.id end
    end
    if event == "EVENT_MOUNTED_STATE_CHANGED" and type(row.args[1]) == "boolean"
        and mounted ~= row.args[1] then
        opportunity(self, row.args[1] and "mount" or "dismount", 12)
    elseif event == "EVENT_QUEST_ADDED" or event == "EVENT_QUEST_ADVANCED" then
        opportunity(self, "progress", 30, IntelligentESOQuests.eventFacts(p.eventQuest, w.now))
    elseif event == "EVENT_QUEST_REMOVED" then
        local id = p.removedId or row.args[6]
        local function cancel(q)
            if q and q.subject == "progress" and id and q.facts["subject.quest.id"] == id then
                q.cancel = "quest removed"
            end
        end
        for _, q in ipairs(self.pending) do cancel(q) end
        cancel(self.proposed)
    elseif event == "EVENT_CHATTER_BEGIN" then
        self.chat = epoch(w)
    elseif event == "EVENT_CHATTER_END" then
        if self.chat and self.chat == epoch(w) then opportunity(self, "conversation", 12) end
        self.chat = nil
    elseif event == "EVENT_RETICLE_TARGET_CHANGED" then
        self.target = nil
        if p.target and p.target.disposition == "hostile" and w.values.inCombat == false then
            self.target = w.seq
            local score, source = strength(p.target)
            local q = opportunity(self, "target", 2, {
                ["world.target.strength"] = score,
                ["world.target.source"] = source
            })
            if q then q.targetHP, q.difficulty = p.target.maximum, p.target.difficulty end
        end
    end
    if w.values.inCombat then self.target = nil end
    if not gap and previous == 0 and epoch(w)
        and (not self.arrivalUntil or now >= self.arrivalUntil) then
        opportunity(self, "return", 10)
    end
    if w.values.alive == false then self.fight = nil else encounter(self, row) end
    pump(self, now)
end

function Session:tick(now)
    self.clock = now
    if #self.pending > 0 or (self.fight and self.fight.exit and not self.fight.finalized) then
        pump(self, now)
    else
        self.situations:tick(now)
    end
end

function Session:finish(reason)
    clear(self, self.clock or 0, reason or "end of recording")
end
