-- Durable wall times live in the character's SavedVariables. Selection only
-- sees session seconds. Restored timestamps can be negative (before login).
IntelligentESOSpeechHistory = {}
local Store = IntelligentESOSpeechHistory
Store.__index = Store
local version = 1
local data, pack = IntelligentESORuleData, IntelligentESODialogueData
local speech = data.rules.speech
local windows = {
    meanings=speech.meaningCooldownSeconds, lines=speech.lineCooldownSeconds,
    intents=speech.intentWindowSeconds, subjects=speech.subjectWindowSeconds,
    modes=speech.modeWindowSeconds, categories=data.rules.categoryCooldownSeconds,
}

-- Build a temporary index for speakers with saved history only. Stable IDs
-- survive wording edits or moves between meanings within the same pack.
local function index(companions)
    local known, needed = {}, {}
    for id, entry in pairs(companions) do
        if type(entry) == "table" and entry.history then needed[entry.voiceId or id] = true end
    end
    for key, pool in pairs(pack.partitions) do
        local id, mode, subject = key:match("^[^/]+/(%d+)/([^/]+)/([^/]+)$")
        id = tonumber(id)
        if id and needed[id] then
            local ids = known[id] or IntelligentESOSelector.history()
            known[id] = ids
            ids.modes[mode], ids.subjects[subject] = true, true
            ids.categories[data.rules.reactions[subject].category] = true
            for _, meaning in ipairs(pool) do
                ids.meanings[meaning.id], ids.intents[meaning.intent] = true, true
                for _, line in ipairs(meaning.variants) do ids.lines[line.id] = true end
            end
        end
    end
    return known
end

local function translate(stamp, limit, now, offset)
    if type(stamp) ~= "number" or stamp ~= stamp or math.abs(stamp) == math.huge then return end
    stamp = math.min(now, stamp)
    if now - stamp < limit then return stamp + offset end
end

-- Copy only unexpired timestamps. Never serialize tickets, world facts,
-- episode counters, candidate pools or references to the generated pack.
local function snapshot(history, now, offset, known)
    local result = IntelligentESOSelector.history()
    result.last = translate(history.last, speech.speakerCooldownSeconds, now, offset)
    for field, limit in pairs(windows) do
        if type(history[field]) == "table" then
            for key, stamp in pairs(history[field]) do
                if not known or known[field][key] then
                    local seconds = limit
                    if field == "categories" then seconds = limit[key] end
                    if seconds then result[field][key] = translate(stamp, seconds, now, offset) end
                end
            end
        end
    end
    return result
end

function Store.open(saved, wallStart)
    if pack.version ~= data.version then return nil, "Dialogue pack schema mismatch." end
    local root = saved.dialogue
    if root == nil then
        root = {version=version, companions={}}
        saved.dialogue = root
    elseif type(root) ~= "table" or root.version ~= version then
        return nil, "Unsupported dialogue history version."
    end
    if root.companions == nil then root.companions = {} end
    if type(root.companions) ~= "table" then return nil, "Invalid companion history." end
    local store = setmetatable({companions=root.companions, histories={}, wallStart=wallStart}, Store)
    local known = index(root.companions)
    for id, entry in pairs(root.companions) do
        if type(entry) ~= "table" then
            root.companions[id] = nil
        elseif type(entry.history) ~= "table" then
            entry.history = nil
        elseif known[entry.voiceId or id] then
            local ids = known[entry.voiceId or id]
            store.histories[id] = snapshot(entry.history, wallStart, -wallStart, ids)
            store:save(id, 0)
        -- Leave an unloaded voice intact until its IDs can be checked again.
        end
    end
    return store
end

function Store:save(id, at, voiceId)
    local entry = self.companions[id] or {}
    self.companions[id] = entry
    entry.voiceId = voiceId or entry.voiceId
    entry.history = snapshot(self.histories[id], at, self.wallStart)
end
