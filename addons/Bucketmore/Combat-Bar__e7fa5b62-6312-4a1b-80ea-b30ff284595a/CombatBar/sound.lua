-- 警告音の鳴り方(リズム)と、同時に鳴る時の順番待ち
local CombatBar = CombatBar

local PATTERNS = {
    ["1回"] = { 0 },
    ["速く2回"] = { 0, 130 },
    ["速く3回"] = { 0, 130, 260 },
    ["ゆっくり2回"] = { 0, 400 },
    ["1回+速く2回"] = { 0, 400, 530 },
    ["速く2回+1回"] = { 0, 130, 530 },
}
local CHOICES = { "1回", "速く2回", "速く3回", "ゆっくり2回", "1回+速く2回", "速く2回+1回" }
-- key = { 初期の鳴り方, 優先度(小さいほど先) }
local INFO = {
    warnSoundHealth = { "速く3回", 1 },
    warnSoundMagicka = { "速く2回", 2 },
    warnSoundStamina = { "ゆっくり2回", 2 },
    poisonHit = { "1回+速く2回", 3 },
    poisonCd = { "速く2回+1回", 4 },
    skillSoundName = { "1回", 4 },
    setSoundName = { "1回", 4 },
    ultMax = { "1回", 4 },
    swapSoundFront = { "1回", 5 },
    swapSoundBack = { "1回", 5 },
}
local SV
local queue, busy = {}, false
local playRaw = CombatBar.PlayResourceWarning

local function Rhythm(key)
    return (SV and SV.rhythm[key]) or (INFO[key] and INFO[key][1]) or "1回"
end

local function Next()
    local now = GetGameTimeMilliseconds()
    local item = table.remove(queue, 1)
    while item and now - item.time > 3000 do item = table.remove(queue, 1) end
    if not item then busy = false return end
    local offsets = PATTERNS[item.rhythm] or PATTERNS["1回"]
    for _, ms in ipairs(offsets) do
        zo_callLater(function() playRaw(item.label) end, ms)
    end
    zo_callLater(Next, offsets[#offsets] + 350)
end

function CombatBar.PlayResourceWarning(label, key)
    local priority = INFO[key] and INFO[key][2] or 5
    for i = #queue, 1, -1 do
        if queue[i].key == key then table.remove(queue, i) end
    end
    local pos = #queue + 1
    while pos > 1 and queue[pos - 1].priority > priority do pos = pos - 1 end
    table.insert(queue, pos, { label = label, key = key, priority = priority, rhythm = Rhythm(key), time = GetGameTimeMilliseconds() })
    if not busy then
        busy = true
        zo_callLater(Next, 30)
    end
end

function CombatBar.RhythmOption(key)
    return {
        type = "dropdown", name = "鳴り方", choices = CHOICES, width = "full",
        getFunc = function() return Rhythm(key) end,
        setFunc = function(v) if SV then SV.rhythm[key] = v end end,
    }
end

local build = CombatBar.BuildMenu
CombatBar.BuildMenu = function(sv, ...)
    sv.rhythm = sv.rhythm or {}
    SV = sv
    return build(sv, ...)
end
