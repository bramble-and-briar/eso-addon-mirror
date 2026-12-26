-- Fury's Tank Toolset - saved settings of older versions, brought to today's fields. Nothing you set is lost.

local TT = FurysTankTools
local Roles = LibFury.Roles

-- The cards belong to the account. Once for a character on its own settings: cards that only its copy has go into
-- the shared list, newest first; that list is the one that counts from then on.
local function JoinCards(shared, own)
    if own.cardsJoined then return end
    own.cardsJoined = true
    local function Key(card) return card.code or (tostring(card.time) .. ":" .. tostring(card.number)) end
    local list = shared.qualifyCards or {}
    local seen, before = {}, #list
    for _, card in ipairs(list) do seen[Key(card)] = true end
    for _, card in ipairs(own.qualifyCards or {}) do
        if not seen[Key(card)] then list[#list + 1] = card end
    end
    if #list > before then table.sort(list, function(a, b) return (a.time or 0) > (b.time or 0) end) end
    shared.qualifyCards = list
end

-- Before the settings of this character are picked. shared = the settings every character shares.
function TT.JoinCards(shared)
    local own = shared.charSettings and shared.charSettings[GetCurrentCharacterId()]
    if not own then return end
    JoinCards(shared, own)
    local count = math.max(shared.qualifyCount or 0, own.qualifyCount or 0)
    shared.qualifyCount, own.qualifyCount = count, count
end

-- From before one switch turned the whole meter on, and one "After a fight" for two boxes became one in each.
local function VeryOld(sv)
    if sv.meterOn == nil then
        sv.meterOn = (sv.meterResist or sv.meterExtra or sv.meterBlock or sv.meterMitigation or sv.meterRegen or sv.meterMissed) == true
    end
    if sv.meterMissed then sv.miniMissed = true end
    sv.meterMissed = nil
    if not sv.afterFight then return end
    local stay = sv.afterFight == "click"
    if sv.afterFight == "minutes" then stay = sv.afterMinutes or 3 end
    sv.meterStay, sv.miniStay = stay, stay
    sv.afterFight, sv.afterMinutes = nil, nil
end

-- The Battle Box. Its lines were on unless they were in miniHide; two groups had a switch of their own.
local MINI = { miniOn = "liveOn", miniCombatOnly = "liveCombatOnly", miniStay = "liveStay", miniBossOnly = "liveBossOnly",
    miniTankOnly = "liveTankOnly", miniX = "liveX", miniY = "liveY", miniScale = "liveScale" }
local MINI_LINES = { "taunt", "block", "health", "stamina", "magicka", "taken", "base", "healed", "shield", "blocked", "biggest" }
local MINI_DEBUFFS = { "majorBreach", "minorBreach", "minorVuln", "offBalance" }
local function BattleBox(sv)
    if sv.miniOn == nil then return end
    local hide = sv.miniHide or {}
    local lines = { time = not hide.fight, missed = sv.miniMissed == true and not hide.missed }
    for _, key in ipairs(MINI_LINES) do lines[key] = not hide[key] end
    for _, key in ipairs(MINI_DEBUFFS) do lines[key] = sv.miniDebuffs == true and not hide[key] end
    sv.liveLines = lines
    sv.miniHide, sv.miniMissed, sv.miniDebuffs = nil, nil, nil
    Roles.MoveFields(sv, MINI)
end

-- The meter: a line showed when its part was on and it was not in meterHide.
local METER_PARTS = { meterResist = { "physical", "spell" }, meterExtra = { "health", "critresist" }, meterBlock = { "mitigation", "cost" },
    meterMitigation = { "physStop", "spellStop", "physHit", "spellHit" }, meterRegen = { "stamina", "magicka" } }
local function Meter(sv)
    if sv.meterResist == nil then return end
    local hide, lines = sv.meterHide or {}, {}
    for part, keys in pairs(METER_PARTS) do
        for _, key in ipairs(keys) do lines[key] = sv[part] == true and not hide[key] end
        sv[part] = nil
    end
    sv.meterLines, sv.meterHide = lines, nil
    sv.boxBg, sv.meterBg = sv.meterBg ~= false, nil      -- it was for every box
end

local function TauntList(sv)
    if sv.listOthers ~= nil or sv.listAreaReady ~= nil then
        sv.listLines = { mobs = true, others = sv.listOthers == true, area = sv.listAreaReady == true }
        sv.listOthers, sv.listAreaReady = nil, nil
    end
    if sv.listX ~= nil and sv.listCorner == nil then sv.listCorner = true end
    local saved = Roles.Taunts.Saved()
    for old, new in pairs({ tauntIdsLearned = "ids", tauntSkillIds = "skills" }) do
        for id, value in pairs(sv[old] or {}) do saved[new][id] = value end
        sv[old] = nil
    end
end

-- The Timers box became two boxes, Enemy debuffs over Set timers; two of its parts are lines of other boxes now.
local UNDER = 300              -- from the top of the first to the top of the second, at 100% size
local function Timers(sv)
    if sv.timersOn == nil then return end
    if sv.timersOn and sv.timersArea then Roles.LineToBox(sv, "timers", "list", "area", "TankOnly") end
    if sv.timersOn and sv.timersSynergies then Roles.LineToBox(sv, "timers", "keep", "took", "TankOnly") end
    local boss, scale = sv.timersBoss ~= false, sv.timersScale or 100
    for key, on in pairs({ deb = boss, sets = sv.timersSets ~= false }) do
        sv[key .. "On"] = sv.timersOn and on
        for _, field in ipairs({ "CombatOnly", "Stay", "TankOnly", "Scale", "X", "Y" }) do sv[key .. field] = sv["timers" .. field] end
        if sv.timersX then sv[key .. "Corner"] = true end
    end
    if sv.timersY and boss then sv.setsY = zo_round(sv.timersY + UNDER * scale / 100) end
    for _, field in ipairs({ "On", "Boss", "Sets", "Area", "Synergies", "CombatOnly", "Stay", "TankOnly", "Scale", "X", "Y" }) do
        sv["timers" .. field] = nil
    end
end

-- Fights: the ones you saved are marked with Keep; the last boss fight and the last few join them, newest first.
-- How long an old fight went, in milliseconds: some kept only the text ("3:31").
local function Length(fight)
    local minutes, seconds = string.match(fight.duration or "", "(%d+):(%d+)")
    return fight.ms or (fight.seconds or (tonumber(minutes) or 0) * 60 + (tonumber(seconds) or 0)) * 1000
end

local FIGHTS = { fightOn = "fightsOn", fightTankOnly = "fightsTankOnly", autoMinSeconds = "fightsMinSeconds", autoMax = "fightsMax" }
local function Fights(sv)
    if sv.fightOn == nil then return end
    local list, seen = {}, {}
    local function Take(fight, kept)
        fight.ended = fight.ended or fight.when or 0
        if seen[fight.ended] then return end
        seen[fight.ended], fight.kept = true, kept
        fight.ms = Length(fight)
        fight.lines, fight.taunts, fight.missed, fight.moreMobs = fight.lines or {}, fight.taunts or {}, fight.missed or {},
            fight.moreMobs or 0
        list[#list + 1] = fight
    end
    for _, fight in ipairs(sv.fights or {}) do Take(fight, true) end
    if sv.lastBoss then Take(sv.lastBoss) end
    for _, fight in ipairs(sv.autoFights or {}) do Take(fight) end
    table.sort(list, function(a, b) return a.ended > b.ended end)
    -- "Which fights" once saved its label: a saved text means All fights was picked.
    sv.fightsBossOnly = sv.autoOn ~= true or sv.autoBossOnly == true
    sv.fights, sv.lastBoss, sv.autoFights, sv.autoOn, sv.autoBossOnly, sv.holdBoss = list, nil, nil, nil, nil, nil
    Roles.MoveFields(sv, FIGHTS)
end

local CROSS_SIZE = 40          -- the icon at 100%
function TT.Upgrade(sv)
    VeryOld(sv)
    BattleBox(sv)
    Meter(sv)
    TauntList(sv)
    Timers(sv)
    Fights(sv)
    if sv.crossSize then sv.crossScale, sv.crossSize = zo_round(sv.crossSize / CROSS_SIZE * 100), nil end
    if sv.warnSize then sv.warnScale, sv.warnSize = sv.warnSize, nil end
    sv.qualifyBoxPos = nil      -- where the test's own window was: the test is a tab now
    -- Compare gear is kept for each character now.
    if sv.compare and sv.compare.physical then sv.compare = { [GetCurrentCharacterId()] = sv.compare } end
end
