-- Ranked API - recording battlegrounds, for Battlegrounds.lua to send.
--
--   scoreboard     every player's scores and medals, read every few seconds, so players
--                  who leave early are kept
--   combat log     fight stats for everyone the game shows you: you, your group, and what
--                  enemies did to and took from your team
--   your own row   LibFights when it's installed (it knows more); the combat log otherwise
--
-- The match being played is in the saved variables, so /reloadui carries on with it. Once
-- it's over only the text that gets uploaded is kept (B:Save in Battlegrounds.lua).

local R = RankedApi
local B = R.Battlegrounds

local NS = "RankedApi_Battleground"
local READ_MS = 5000       -- how often the scoreboard is read
local ACTIVE_GAP_MS = 5000 -- longer pauses don't count as time in combat
local LOG, LOG_ENEMY = "Combat log", "Combat log, vs your team"

local current          -- the match being played (R.sv.bgCurrent), or nil
local left             -- a finished match, until you've left the battleground
local weLog = false    -- we started LibFights' logging, so we stop it
local hooked = false
local registered = {}  -- combat event registrations
local names = {}       -- raw name -> clean name (formatting is slow)
local unitNames = {}   -- unit id -> clean name
local lastActive = {}  -- clean name -> when they last did something (ms)

local function Num(v) return type(v) == "number" and v or 0 end

local function Clean(raw)
    if not raw or raw == "" then return "" end
    local name = names[raw]
    if not name then
        name = zo_strformat("<<1>>", raw)
        names[raw] = name
    end
    return name
end

---------------------------------------------------------------------------
-- the scoreboard
---------------------------------------------------------------------------
local scoreTypes -- { { key, id }, ... }: the score types this client has
local function ScoreTypes()
    if not scoreTypes then
        scoreTypes = {}
        local seen = {}
        for _, key in ipairs(B.SCORE_KEYS) do
            local id = _G["SCORE_TRACKER_TYPE_" .. key]
            if type(id) == "number" and not seen[id] then
                seen[id] = true
                scoreTypes[#scoreTypes + 1] = { key = key, id = id }
            end
        end
    end
    return scoreTypes
end

local function ReadMatch(match)
    local id = GetCurrentBattlegroundId()
    local round = GetCurrentBattlegroundRoundIndex()
    match.battlegroundId = id
    match.name = GetBattlegroundName(id)
    match.gameType = GetCurrentBattlegroundGameType(round)
    match.gameTypeName = GetString("SI_BATTLEGROUNDGAMETYPE", match.gameType)
    match.teamSize = GetBattlegroundTeamSize(id)
    match.numTeams = GetBattlegroundNumTeams(id)
    match.numRounds = GetBattlegroundNumRounds(id)
    match.localTeam = GetUnitBattlegroundTeam("player") or match.localTeam
    if GetCurrentBattlegroundState() == BATTLEGROUND_STATE_RUNNING and not match.runningSince then
        match.runningSince = GetTimeStamp()
    end
    for team = BATTLEGROUND_TEAM_ITERATION_BEGIN, BATTLEGROUND_TEAM_ITERATION_END do
        match.teams[team] = {
            name = Clean(GetBattlegroundTeamName(team)),
            color = GetBattlegroundTeamColor(team):ToHex(),
            score = GetCurrentBattlegroundScore(round or 1, team),
            roundsWon = Num(match.numRounds) > 1 and GetCurrentBattlegroundRoundsWonByTeam(team) or nil,
        }
    end
end

-- whole match, like ESO's own medal panel
local function ReadMedals(entry, round)
    local medals, total = {}, 0
    GenerateCumulativeMedalInfoForScoreboardEntry(entry, round)
    local id = GetNextBattlegroundCumulativeMedalId(nil)
    while id do
        local count = GetBattlegroundCumulativeNumEarnedMedalsById(id) or 1
        medals[#medals + 1] = { id = id, name = Clean((GetMedalInfo(id))), count = count }
        total = total + count
        id = GetNextBattlegroundCumulativeMedalId(id)
    end
    table.sort(medals, function(a, b) return a.count > b.count end)
    return medals, total
end

-- Like ESO's scoreboard: the entries of the current round, with whole-match totals in
-- modes with several rounds.
local function ReadPlayers(match)
    local round, present = GetCurrentBattlegroundRoundIndex(), {}
    local GetScore = Num(match.numRounds) > 1 and GetBattlegroundCumulativeScoreForScoreboardEntryByType or GetScoreboardEntryScoreByType
    local lives = DoesBattlegroundHaveLimitedPlayerLives(match.battlegroundId)
    for i = 1, GetNumScoreboardEntries(round) or 0 do
        local character, display, team, isLocal = GetScoreboardEntryInfo(i, round)
        local key = display and display ~= "" and display or Clean(character)
        if key ~= "" then
            present[key] = true
            local p = match.players[key] or {}
            match.players[key] = p
            p.characterName, p.displayName, p.team, p.isLocal = Clean(character), display, team, isLocal == true
            p.classId = GetScoreboardEntryClassId(i, round)
            p.className = p.classId and Clean(GetClassName(GENDER_MALE, p.classId)) or nil
            p.lives = lives and GetScoreboardEntryNumLivesRemaining(i, round) or nil
            p.scores = {}
            for _, score in ipairs(ScoreTypes()) do p.scores[score.key] = GetScore(i, score.id, round) end
            p.medals, p.medalCount = ReadMedals(i, round)
        end
    end
    for key, p in pairs(match.players) do p.left = not present[key] or nil end
end

local function Read()
    if not current then return end
    ReadMatch(current)
    ReadPlayers(current)
end

---------------------------------------------------------------------------
-- the combat log
---------------------------------------------------------------------------
local category, crit -- action result -> what it counts as; the critical ones
local function Categories()
    if category then return category end
    category, crit = {}, {}
    local function add(kind, list)
        for _, name in ipairs(list) do
            local result = _G["ACTION_RESULT_" .. name]
            if result and not category[result] then category[result] = kind end
        end
    end
    add("shield", { "DAMAGE_SHIELDED" })
    add("damage", { "DAMAGE", "CRITICAL_DAMAGE", "DOT_TICK", "DOT_TICK_CRITICAL", "BLOCKED_DAMAGE", "FALL_DAMAGE",
        "PRECISE_DAMAGE", "WRECKING_DAMAGE" })
    add("heal", { "HEAL", "CRITICAL_HEAL", "HOT_TICK", "HOT_TICK_CRITICAL" })
    add("interrupt", { "INTERRUPT" })
    add("cc", { "STUNNED", "KNOCKBACK", "FEARED", "SNARED", "ROOTED", "SILENCED", "STAGGERED", "LEVITATED",
        "DISORIENTED", "OFFBALANCE", "CHARMED" })
    add("kill", { "KILLING_BLOW" })
    add("death", { "DIED", "DIED_XP" })
    for _, name in ipairs({ "CRITICAL_DAMAGE", "DOT_TICK_CRITICAL", "CRITICAL_HEAL", "HOT_TICK_CRITICAL" }) do
        crit[_G["ACTION_RESULT_" .. name]] = true
    end
    return category
end

local function Unit(name)
    local u = current.units[name]
    if not u then
        u = { damageDone = 0, damageTaken = 0, healingDone = 0, healingTaken = 0, damageShielded = 0, damageBlocked = 0,
            hits = 0, crits = 0, healHits = 0, healCrits = 0, maxHit = 0, killingBlows = 0, deaths = 0,
            interrupts = 0, interrupted = 0, ccApplied = 0, ccTaken = 0, activeMs = 0 }
        current.units[name] = u
    end
    return u
end

local function Versus(name)
    local v = current.versus[name]
    if not v then
        v = {}
        current.versus[name] = v
    end
    return v
end

local function Add(t, key, amount) t[key] = Num(t[key]) + amount end

local function NameOf(raw, unitId, unitType)
    -- your pet's damage is yours
    if unitType == COMBAT_UNIT_TYPE_PLAYER or unitType == COMBAT_UNIT_TYPE_PLAYER_PET then return current.character end
    if raw and raw ~= "" then
        local name = Clean(raw)
        if unitId and unitId ~= 0 then unitNames[unitId] = name end
        return name
    end
    return unitId and unitNames[unitId] or ""
end

local function Active(u, name)
    local now = GetGameTimeMilliseconds()
    local last = lastActive[name]
    if last and now - last <= ACTIVE_GAP_MS then u.activeMs = u.activeMs + now - last end
    lastActive[name] = now
end

-- Runs for every hit and heal around you: keep it light.
local function OnCombatEvent(_, result, _, _, _, _, sourceName, sourceType, targetName, targetType, hitValue, _, _, _, sourceUnitId, targetUnitId)
    if not current then return end
    local kind, hit, me = category[result], Num(hitValue), current.character
    if (kind == "damage" or kind == "heal") and hit <= 0 then return end
    local from, to = NameOf(sourceName, sourceUnitId, sourceType), NameOf(targetName, targetUnitId, targetType)
    local own = from ~= "" and from == to
    local source, target = from ~= "" and Unit(from) or nil, to ~= "" and Unit(to) or nil

    if kind == "damage" then
        if source and not own then
            source.damageDone, source.hits = source.damageDone + hit, source.hits + 1
            if crit[result] then source.crits = source.crits + 1 end
            if hit > source.maxHit then source.maxHit = hit end
            Active(source, from)
        end
        if target then
            target.damageTaken = target.damageTaken + hit
            if result == ACTION_RESULT_BLOCKED_DAMAGE then target.damageBlocked = target.damageBlocked + hit end
        end
        if from == me and target and not own then Add(Versus(to), "damageFromYou", hit)
        elseif to == me and source and not own then Add(Versus(from), "damageToYou", hit) end
    elseif kind == "heal" then
        if source then
            source.healingDone, source.healHits = source.healingDone + hit, source.healHits + 1
            if crit[result] then source.healCrits = source.healCrits + 1 end
            Active(source, from)
        end
        if target then target.healingTaken = target.healingTaken + hit end
        if from == me and target and not own then Add(Versus(to), "healedByYou", hit)
        elseif to == me and source and not own then Add(Versus(from), "healedYou", hit) end
    elseif kind == "shield" then
        if target then target.damageShielded = target.damageShielded + hit end
    elseif kind == "death" then
        if target then target.deaths = target.deaths + 1 end
    elseif not own then
        if kind == "kill" then
            if source then source.killingBlows = source.killingBlows + 1 end
        elseif kind == "interrupt" then
            if source then source.interrupts = source.interrupts + 1 end
            if target then target.interrupted = target.interrupted + 1 end
        else
            if source then source.ccApplied = source.ccApplied + 1 end
            if target then target.ccTaken = target.ccTaken + 1 end
        end
    end
end

local function StartCombatLog()
    if #registered > 0 then return end
    -- one registration per result, so the game filters out the rest
    for result in pairs(Categories()) do
        local name = NS .. "_Combat" .. result
        EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result, REGISTER_FILTER_IS_ERROR, false)
        registered[#registered + 1] = name
    end
end

local function StopCombatLog()
    for _, name in ipairs(registered) do EVENT_MANAGER:UnregisterForEvent(name, EVENT_COMBAT_EVENT) end
    registered, names, unitNames, lastActive = {}, {}, {}, {}
end

-- One player's stats from the combat log. Enemies' healing isn't visible, so it's left
-- out rather than sent as 0.
local function LogStats(u, isEnemy)
    local s, seconds = {}, u.activeMs / 1000
    for k, v in pairs(u) do s[k] = v end
    s.activeMs, s.activeTime = nil, seconds
    if seconds > 0 then s.dps, s.hps = u.damageDone / seconds, u.healingDone / seconds end
    if u.hits > 0 then s.critRate = u.crits / u.hits * 100 end
    if u.healHits > 0 then s.healCritRate = u.healCrits / u.healHits * 100 end
    if u.maxHit == 0 then s.maxHit = nil end
    if isEnemy and u.healingDone == 0 then s.healingDone, s.hps = nil, nil end
    s.source = isEnemy and LOG_ENEMY or LOG
    return s
end

---------------------------------------------------------------------------
-- your own fights, from LibFights
---------------------------------------------------------------------------
-- our name -> the name in LibFights' summary
local SUMMARY = {
    damageDone = "damage", healingDone = "healing", damageTaken = "damageTaken", healingTaken = "healingTaken",
    killingBlows = "killingBlows", deaths = "deaths", interrupts = "interruptsOut", interrupted = "interruptsIn",
    ccApplied = "ccOut", ccTaken = "ccIn", damageShielded = "shield", mitigated = "mitigated", overheal = "overheal",
    hits = "hits", crits = "crits", lightAttacks = "lightAttacks", heavyAttacks = "heavyAttacks",
    skillCasts = "skillCasts", ultimates = "ultimates", weaves = "weaves", activeTime = "activeSec",
}

local function Fights()
    local LF = _G.LibFights
    return type(LF) == "table" and type(LF.Start_Logging) == "function" and type(LF.GetCurrentFight) == "function" and LF or nil
end

local function AddFight(f)
    if not current or type(f) ~= "table" then return end
    -- someone else's logging may have been running since before the match
    if type(f.startTimestamp) == "number" and f.startTimestamp < current.startedAt - 5 then return end
    local s, mine = f:GetSummary(), current.mine or { fights = 0 }
    current.mine = mine
    for ours, theirs in pairs(SUMMARY) do Add(mine, ours, Num(s[theirs])) end
    Add(mine, "damageBlocked", Num(f.totals and f.totals.blockedDamageIn))
    mine.maxHit = math.max(Num(mine.maxHit), Num(s.maxHit))
    mine.fights = mine.fights + 1
end

local function StartFights()
    local LF = Fights()
    if not LF or not current then return end
    if not hooked then
        hooked = true
        LF.RegisterCallback(LF.EVENTS.FIGHT_ENDED, AddFight)
    end
    if LF.Is_Logging() then return end -- those fights are ours too
    weLog = LF.Start_Logging({ rawEvents = false, saveFights = false, trackTargetEffects = false, trackPower = false, modelsEnabled = false }) == true
end

local function StopFights()
    local LF = Fights()
    if not LF then return end
    if weLog then
        weLog = false
        LF.Stop_Logging() -- ends the running fight, which reaches AddFight first
    else
        AddFight(LF.GetCurrentFight())
    end
end

-- Your row: LibFights, with whatever it lacks from the combat log.
local function MyStats(fromLog)
    local mine = current.mine
    if not mine then return fromLog end
    local seconds = Num(mine.activeTime)
    if seconds > 0 then mine.dps, mine.hps = mine.damageDone / seconds, mine.healingDone / seconds end
    if Num(mine.hits) > 0 then mine.critRate = mine.crits / mine.hits * 100 end
    for k, v in pairs(fromLog or {}) do
        if mine[k] == nil then mine[k] = v end
    end
    mine.source = "LibFights"
    return mine
end

---------------------------------------------------------------------------
-- the match
---------------------------------------------------------------------------
local function Track()
    StartCombatLog()
    EVENT_MANAGER:RegisterForUpdate(NS, READ_MS, Read)
    -- a moment later: another add-on that logs battlegrounds gets to use its own settings
    zo_callLater(StartFights, 1000)
end

local function Begin()
    local now = GetTimeStamp()
    current = {
        id = string.format("%d-%d", now, GetCurrentBattlegroundId()), startedAt = now,
        character = Clean(GetUnitName("player")), account = GetDisplayName(),
        teams = {}, players = {}, units = {}, versus = {},
    }
    R.sv.bgCurrent = current
    Track()
end

-- Rounds won decide modes with several rounds, the score decides the others.
local function Result(match)
    local key = "score"
    for _, t in pairs(match.teams) do
        if Num(t.roundsWon) > 0 then key = "roundsWon" end
    end
    local mine = match.teams[match.localTeam]
    if not mine then return "unknown" end
    local result = "won"
    for id, t in pairs(match.teams) do
        if id ~= match.localTeam then
            if Num(t[key]) > Num(mine[key]) then return "lost" end
            if Num(t[key]) == Num(mine[key]) then result = "tie" end
        end
    end
    return result
end

local function Drop()
    StopFights()
    StopCombatLog()
    EVENT_MANAGER:UnregisterForUpdate(NS)
    current, R.sv.bgCurrent = nil, nil
end

-- Between you and one player: 0 instead of nothing, for what was seen at all.
local function Filled(v)
    if v.damageFromYou or v.damageToYou or v.healedByYou or v.healedYou then
        for _, k in ipairs({ "damageFromYou", "damageToYou", "healedByYou", "healedYou" }) do v[k] = Num(v[k]) end
    end
    if v.killedByYou or v.killedYou then v.killedByYou, v.killedYou = Num(v.killedByYou), Num(v.killedYou) end
    return v
end

local function Finish()
    StopFights()
    Read()
    local match = current
    for _, p in pairs(match.players) do
        local u, v = match.units[p.characterName], match.versus[p.characterName]
        local fromLog = u and LogStats(u, p.team ~= match.localTeam) or nil
        if p.isLocal then
            p.fight = MyStats(fromLog)
        else
            p.fight = fromLog
            p.vs = v and Filled(v)
        end
    end
    match.endedAt = GetTimeStamp()
    match.duration = match.endedAt - (match.runningSince or match.startedAt)
    match.result = Result(match)
    left = B:Save(match)
    Drop()
end

local function OnActivated()
    current = R.sv.bgCurrent
    local here = IsActiveWorldBattleground()
    if current and not (here and current.battlegroundId == GetCurrentBattlegroundId()) then Drop() end -- left early
    if here then
        if current then
            Track() -- after /reloadui
        elseif GetCurrentBattlegroundState() ~= BATTLEGROUND_STATE_FINISHED then
            Begin()
            Read()
        end
    elseif left then
        local match = left
        left = nil
        B:OnMatchLeft(match)
    end
end

local function OnStateChanged(_, _, state)
    if not current then return end
    if state == BATTLEGROUND_STATE_FINISHED then Finish() else Read() end
end

local function OnKill(_, victim, _, _, killer)
    if not current then return end
    victim, killer = Clean(victim), Clean(killer)
    if victim == killer then return end
    if killer == current.character and victim ~= "" then Add(Versus(victim), "killedByYou", 1)
    elseif victim == current.character and killer ~= "" then Add(Versus(killer), "killedYou", 1) end
end

function B:StartRecorder()
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_PLAYER_ACTIVATED, OnActivated)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_BATTLEGROUND_STATE_CHANGED, OnStateChanged)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_BATTLEGROUND_KILL, OnKill)
end
