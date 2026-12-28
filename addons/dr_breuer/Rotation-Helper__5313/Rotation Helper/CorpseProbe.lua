RotationHelper = RotationHelper or {}
local RH = RotationHelper
local Probe = {}
RH.CorpseProbe = Probe
local T = RH.T or function(text) return text end
local F = RH.F or string.format

-- Explicit, bounded diagnostics. This observer never supplies a corpse fact
-- to the engine and never changes cards, sources or their assumed lifetime.
local INTERVAL, DURATION, ROW_LIMIT, HISTORY_LIMIT = 50, 60, 300, 6
local TIMER = (RH.name or "RotationHelper") .. "CorpseProbe"
local active, previous

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
end

local function Now()
    return Call(GetFrameTimeSeconds) or (Call(GetGameTimeMilliseconds) or 0) / 1000
end

local function Print(message)
    if RH.Print then RH.Print(message) end
end

local function ActiveBar()
    return Call(GetActiveHotbarCategory) or HOTBAR_CATEGORY_PRIMARY
end

local function Siphon(bar)
    for _, skill in ipairs(RH.State and RH.State.skills or {}) do
        if skill.key == "detonating_siphon" and skill.bar == bar then return skill end
    end
end

local function Append(row)
    if not active then return end
    if #active.rows >= ROW_LIMIT then Probe.Stop("limit"); return end
    row.t = Now()
    active.rows[#active.rows + 1] = row
    if #active.rows >= ROW_LIMIT then Probe.Stop("limit") end
end

local function Sample()
    if not active then return end
    if Now() - active.start >= DURATION then Probe.Stop("timeout"); return end
    local bar = ActiveBar()
    local skill = Siphon(bar)
    local row = {e = "native", bar = bar, state = "unknown", known = false, missing = skill == nil}
    if skill then
        row.slot = skill.slot
        row.failure = Call(ActionSlotHasNonCostStateFailure, skill.slot, bar)
        row.failureApi = "noncost"
        if row.failure == nil then
            row.failure = Call(ActionSlotHasRequirementFailure, skill.slot, bar)
            row.failureApi = "requirement"
        end
        row.cost = Call(ActionSlotHasCostFailure, skill.slot, bar)
        -- Missing APIs and insufficient resources cannot prove corpse absence.
        row.known = row.cost == false and type(row.failure) == "boolean"
        if row.known then row.state = row.failure and "empty" or "available" end
    end
    if not previous or row.bar ~= previous.bar or row.slot ~= previous.slot
        or row.failure ~= previous.failure or row.cost ~= previous.cost
        or row.state ~= previous.state or row.missing ~= previous.missing
        or row.failureApi ~= previous.failureApi then
        previous = row
        Append(row)
    end
end

function Probe.Stop(reason)
    if EVENT_MANAGER and EVENT_MANAGER.UnregisterForUpdate then
        EVENT_MANAGER:UnregisterForUpdate(TIMER)
    end
    local record = active
    active, previous = nil, nil
    Probe.active = nil
    if not record then return end
    record.finish, record.stampEnd, record.reason = Now(), Call(GetTimeStamp), reason or "manual"
    record.complete = record.reason == "manual" or record.reason == "timeout"
    record.partial = not record.complete
    Print(F("Ceset testi kaydedildi: %s (%s olay). /reloadui ile diske yazılır.", record.label, tostring(#record.rows)))
    return record
end

function Probe.Start(label)
    if not RH.saved or not EVENT_MANAGER or not EVENT_MANAGER.RegisterForUpdate
        or not EVENT_MANAGER.UnregisterForUpdate then
        Print(T("Ceset testi başlatılamadı: addon veya zamanlayıcı hazır değil."))
        return false
    end
    if not Siphon(ActiveBar()) then
        Print(T("Ceset testi için Detonating Siphon bulunan aktif bara geç."))
        return false
    end
    Probe.Stop("restarted")
    label = tostring(label or "ceset"):match("^%s*(.-)%s*$"):sub(1, 64)
    if label == "" then label = "ceset" end
    local history = RH.saved.corpseTests
    if type(history) ~= "table" then history = {}; RH.saved.corpseTests = history end
    local record = {version = RH.version, label = label, start = Now(), stampStart = Call(GetTimeStamp),
        sampleInterval = INTERVAL, duration = DURATION, complete = false, partial = true, rows = {}}
    -- Save immediately, so an interrupted test remains explicitly partial.
    table.insert(history, 1, record)
    while #history > HISTORY_LIMIT do table.remove(history) end
    active, previous = record, nil
    Probe.active = record
    Sample()
    EVENT_MANAGER:RegisterForUpdate(TIMER, INTERVAL, Sample)
    Print(F("Ceset testi başladı: %s. 60 sn sonra durur; /rh corpsetest stop ile bitirebilirsin.", label))
    return true
end

local relevant = {blastbones = true, venom_skull = true, boneyard = true,
    detonating_siphon = true, skeletal_mage = true}

function Probe.OnTrace(event, row)
    if not active or type(row) ~= "table" then return end
    -- All confirmed/undone casts reveal accidental extra producers/consumers.
    -- Own source hits and relevant input/proof retain consumption timing.
    local activation = event == "combat" and (row.key == "detonating_siphon" or row.key == "boneyard" or row.key == "blastbones")
        and ((ACTION_RESULT_EFFECT_GAINED ~= nil and row.result == ACTION_RESULT_EFFECT_GAINED)
            or (ACTION_RESULT_EFFECT_GAINED_DURATION ~= nil and row.result == ACTION_RESULT_EFFECT_GAINED_DURATION)
            or (ACTION_RESULT_BEGIN ~= nil and row.result == ACTION_RESULT_BEGIN)
            or (ACTION_RESULT_BEGIN_CHANNEL ~= nil and row.result == ACTION_RESULT_BEGIN_CHANNEL))
    if not activation and event ~= "new" and event ~= "undo" and event ~= "corpse-hit" and event ~= "combat-state"
        and not ((event == "press" or event == "proof") and relevant[row.key]) then return end
    local copy = {e = event}
    for key, value in pairs(row) do
        if key ~= "t" and (type(value) == "string" or type(value) == "number" or type(value) == "boolean") then
            copy[key] = value
        end
    end
    Append(copy)
end
