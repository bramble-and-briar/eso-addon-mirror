-- Pure retrieval over the generated pack. The caller owns time, draws and display.
IntelligentESOSelector = {}
local selector = IntelligentESOSelector
local data, rules, pack = IntelligentESORuleData, IntelligentESORules, IntelligentESODialogueData
local tuning = data.rules.speech

function selector.history()
    return {meanings = {}, lines = {}, intents = {}, subjects = {}, categories = {}, modes = {}}
end

local function recent(last, now, window)
    return last ~= nil and now - last < window
end

local function weight(meaning, line, slots, now, history, subject)
    local cost, total = 0, 0
    for _, pref in ipairs(meaning.preferences or {}) do
        local fact = slots[pref[1]]
        if fact[1] == "known" then
            local delta = math.max(0, math.abs(fact[2] - pref[2]) - pref[4])
            cost = cost + pref[3] * delta * delta
            total = total + pref[3]
        end
    end
    local distance = total > 0 and cost / total or 0.25
    local value = line.quality * math.exp(-4 * distance)
    -- Apply once even if both the meaning and the wording depend on focus.
    if meaning.usesFocus or line.usesFocus or subject == "focus" then
        local relevance = slots[data.ids["world.focusQuest.relevance"]]
        if relevance[1] ~= "known" or relevance[2] <= 0 then return 0 end
        value = value * relevance[2]
    end
    if recent(history.intents[meaning.intent], now, tuning.intentWindowSeconds) then
        value = value * tuning.noveltyFactor
    end
    if recent(history.subjects[subject], now, tuning.subjectWindowSeconds) then
        value = value * tuning.noveltyFactor
    end
    if recent(history.modes.reaction, now, tuning.modeWindowSeconds) then
        value = value * tuning.noveltyFactor
    end
    return value
end

-- Inspect every meaning in one exact partition, including wording restrictions.
function selector.retrieve(locale, companion, subject, slots, now, history)
    local key = locale .. "/" .. companion .. "/reaction/" .. subject
    if pack.version ~= data.version then return {}, "schema mismatch" end
    local pool = pack.partitions[key]
    if not pool then return {}, "no partition" end
    local choices = {}
    for _, meaning in ipairs(pool) do
        if not recent(history.meanings[meaning.id], now, tuning.meaningCooldownSeconds)
            and rules.eligible(slots, now, meaning) then
            local choice = {meaning = meaning, weight = 0, lines = {}}
            for _, line in ipairs(meaning.variants) do
                if not recent(history.lines[line.id], now, tuning.lineCooldownSeconds)
                    and rules.eligible(slots, now, line) then
                    local w = weight(meaning, line, slots, now, history, subject)
                    if w > 0 then
                        choice.lines[#choice.lines + 1] = {line = line, weight = w}
                        choice.weight = math.max(choice.weight, w)
                    end
                end
            end
            if choice.weight > 0 then choices[#choices + 1] = choice end
        end
    end
    if #choices == 0 then return choices, "no eligible wording" end
    return choices
end

local function pick(pool, draw)
    assert(draw >= 0 and draw < 1, "Draw must be in [0,1)")
    local total, sum = 0, 0
    for _, candidate in ipairs(pool) do total = total + candidate.weight end
    for _, candidate in ipairs(pool) do
        sum = sum + candidate.weight
        if sum > total * draw then return candidate end
    end
    return pool[#pool]
end

function selector.choose(choices, meaningDraw, lineDraw)
    if #choices == 0 then return nil end
    -- Keep all eligible meanings in the audit log. Only compete within
    -- the most specific tier still available after rules and cooldowns.
    local best, pool = 0, choices
    for _, option in ipairs(choices) do
        local tier = option.meaning.specificity or 0
        if tier > best then best, pool = tier, {} end
        if best > 0 and tier == best then pool[#pool + 1] = option end
    end
    local choice = pick(pool, meaningDraw)
    return choice.meaning, pick(choice.lines, lineDraw).line
end

-- Live commits only after sufficient exposure. Simulated replay assumes full delivery.
function selector.commit(history, now, subject, meaning, line)
    history.last = now
    history.meanings[meaning.id], history.lines[line.id] = now, now
    history.intents[meaning.intent], history.subjects[subject] = now, now
    history.categories[data.rules.reactions[subject].category] = now
    history.modes.reaction = now
end
