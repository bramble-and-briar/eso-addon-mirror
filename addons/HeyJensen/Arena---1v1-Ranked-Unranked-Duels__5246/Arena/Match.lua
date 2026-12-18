--[[
    Arena - Match

    A match starts when the two queued players end up in the same group.
      1. Gather: the joiner ("seeker") travels to the host. Both players see each other
         on the compass and map because they're grouped.
      2. When they're close, out of combat and at full health, the host challenges and
         the seeker's client accepts (both automatic by default).
      3. Each duel is one round. Both clients read the game's own duel result, so both
         keep the same score. Ranked is first to 2 wins, unranked is first to 1.
      4. The result updates the rating (ranked), the history and the ladder, then both
         players leave the group.

    Leaving: before the first duel starts, a match is simply cancelled (no rating change).
    After that, leaving the group or staying offline for 90 seconds counts as a forfeit.
]]

local A = ArenaAddon
local Match = {}
A.Match = Match

local EM = EVENT_MANAGER
local NS = "ArenaAddon_Match"

local GATHER, CHALLENGING, DUELING, INTERMISSION, DONE = "gather", "challenging", "dueling", "intermission", "done"
Match.GATHER, Match.CHALLENGING, Match.DUELING, Match.INTERMISSION, Match.DONE = GATHER, CHALLENGING, DUELING, INTERMISSION, DONE

local CHALLENGE_RANGE = 18          -- meters; the game refuses duels between players much further apart
local CHALLENGE_RETRY = 6           -- seconds between automatic challenges
local CHALLENGE_TIMEOUT = 25        -- a challenge nobody answered
local BETWEEN_ROUNDS = 6
local NO_DUEL_TIMEOUT = 300         -- cancel if the first duel never starts
local OFFLINE_FORFEIT = 90
local MISSING_GRACE = 10           -- group data can blink out during a loading screen
local HEALTH_WAIT_LIMIT = 20        -- after this long "not at full health", let the game decide
local LEAVE_GROUP_DELAY = 10
local TRAVEL_DELAY = 4
local CLOSE_ENOUGH_TO_WALK = 150    -- meters; closer than this we don't teleport
local RESULT_SHOW_TIME = 30

Match.m = nil           -- the active match (also kept in saved variables to survive /reloadui)
Match.t = {}            -- per-session timers and measurements
Match.lastResult = nil  -- shown on the HUD for a while after a match

local function Now()
    return GetGameTimeMilliseconds() / 1000
end

local function Settings()
    return A.sv.settings
end

function Match.IsActive()
    return Match.m ~= nil and Match.m.phase ~= DONE
end

function Match.ResetTransient()
    local now = Now()
    Match.t = {
        startedClock = now,
        nextChallengeAt = now + 2,
        lastChallenge = nil,
        offlineSince = nil,
        missingSince = nil,
        travelAt = nil,
        distance = nil,
        waitReason = nil,
        lastFailText = nil,
        lastFailAt = 0,
    }
end

function Match.SetPhase(phase)
    local m = Match.m
    if not m or m.phase == phase then
        return
    end
    m.phase = phase
    A.UI.OnMatchChanged()
end

---------------------------------------------------------------------------
-- Opponent lookups
---------------------------------------------------------------------------

function Match.OpponentTag()
    local m = Match.m
    if not m then
        return nil
    end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetUnitDisplayName(tag) == m.opponent.displayName then
            return tag
        end
    end
    return nil
end

-- Distance in meters, or nil when we're not in the same zone.
function Match.Distance(tag)
    local zone1, x1, y1, z1 = GetUnitWorldPosition("player")
    local zone2, x2, y2, z2 = GetUnitWorldPosition(tag)
    if not zone1 or not zone2 or zone1 == 0 or zone1 ~= zone2 then
        return nil
    end
    local dx, dy, dz = x1 - x2, y1 - y2, z1 - z2
    return math.sqrt(dx * dx + dy * dy + dz * dz) / 100
end

local function IsFullHealth(tag)
    local current, maximum, effectiveMax = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    if effectiveMax and effectiveMax > 0 then
        maximum = effectiveMax      -- effects can lower the cap below the base maximum
    end
    return current ~= nil and maximum ~= nil and maximum > 0 and current >= maximum
end

-- Duel events name the other player by character name and/or @name.
local function IsOpponent(characterName, displayName1, displayName2)
    local opponent = Match.m and Match.m.opponent
    if not opponent then
        return false
    end
    if displayName1 and displayName1 ~= "" and displayName1 == opponent.displayName then
        return true
    end
    if displayName2 and displayName2 ~= "" and displayName2 == opponent.displayName then
        return true
    end
    if characterName and characterName ~= "" and opponent.characterName and opponent.characterName ~= "" then
        return A.CleanName(characterName) == opponent.characterName
    end
    return false
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function Match.Start(data)
    local opponent = data.opponent
    local m = {
        -- Same id on both players' clients; the website pairs their two reports with it.
        id = A.Protocol.MatchId(GetDisplayName(), data.queuedAt, opponent.displayName, opponent.queuedAt),
        mode = data.mode,
        role = data.role,                   -- "host": opponent travels to us; "seeker": we travel
        opponent = opponent,
        firstTo = A.MODES[data.mode].firstTo,
        myScore = 0,
        oppScore = 0,
        round = 1,
        phase = GATHER,
        startedAt = GetTimeStamp(),
        zoneId = 0,                         -- filled in below; part of the signed sync payload
        dueled = false,                     -- true once the first duel has started
        ratingBefore = A.sv.rating,
    }
    -- The zone the match started in, read from the game here so both clients sign
    -- the same zone id into their sync payload at the end of the match.
    if type(GetUnitWorldPosition) == "function" then
        local zoneId = GetUnitWorldPosition("player")
        m.zoneId = tonumber(zoneId) or 0
    end
    Match.m = m
    Match.lastResult = nil
    A.sv.activeMatch = m
    Match.ResetTransient()

    local tier = A.Rating.Tier(opponent.rating, (opponent.wins or 0) + (opponent.losses or 0))
    A.Announce("MATCH FOUND",
        string.format("vs %s  \194\183  %s  \194\183  %d %s", opponent.displayName, A.MODES[m.mode].format, opponent.rating, tier),
        SOUNDS.DUEL_INVITE_RECEIVED)
    A.Print(string.format("%s match vs %s (%d %s). %s",
        A.ModeName(m.mode), opponent.displayName, opponent.rating, tier,
        m.role == "seeker" and "Travelling to your opponent." or "Your opponent is travelling to you."))

    if m.role == "seeker" and Settings().autoTravel then
        Match.t.travelAt = Now() + TRAVEL_DELAY
    end
    A.UI.OnMatchChanged()
end

---------------------------------------------------------------------------
-- Travel and challenge
---------------------------------------------------------------------------

function Match.TravelToOpponent(automatic)
    local m = Match.m
    if not Match.IsActive() then
        A.Print("You're not in an Arena match.")
        return
    end
    local tag = Match.OpponentTag()
    if not tag then
        A.Print("Your opponent isn't in your group.")
        return
    end
    local distance = Match.Distance(tag)
    if distance and distance < CLOSE_ENOUGH_TO_WALK then
        if not automatic then
            A.Print(string.format("Your opponent is only %d m away.", math.floor(distance)))
        end
        return
    end
    local canJump, result = CanJumpToGroupMember(tag)
    if not canJump then
        local reason = result and GetString("SI_JUMPTOPLAYERRESULT", result) or ""
        A.Print("Can't travel to your opponent right now" .. (reason ~= "" and (": " .. reason) or ".")
            .. " Use Travel to Player from the Group list or meet them on the map.")
        return
    end
    A.Print("Travelling to " .. m.opponent.displayName .. "...")
    JumpToGroupMember(m.opponent.displayName)
end

function Match.ChallengeNow()
    local m = Match.m
    if not Match.IsActive() then
        A.Print("You're not in an Arena match.")
        return
    end
    if not Match.OpponentTag() then
        A.Print("Your opponent isn't in your group.")
        return
    end
    Match.t.lastChallenge = Now()
    Match.t.nextChallengeAt = Now() + CHALLENGE_RETRY
    ChallengeTargetToDuel(m.opponent.displayName)
    Match.SetPhase(CHALLENGING)
end

local function TryAutoChallenge(tag, now)
    local m, t = Match.m, Match.t
    if now < t.nextChallengeAt or GetDuelInfo() ~= DUEL_STATE_IDLE then
        return
    end
    if t.distance == nil then
        t.waitReason = "zone"
    elseif t.distance > (t.rangeLimit or CHALLENGE_RANGE) then
        t.waitReason = "far"
    elseif IsUnitDead("player") or IsUnitDead(tag) then
        t.waitReason = "dead"
    elseif IsUnitInCombat("player") or IsUnitInCombat(tag) then
        t.waitReason = "combat"
    elseif (not IsFullHealth("player") or not IsFullHealth(tag))
        and now - (t.healthWaitSince or now) < HEALTH_WAIT_LIMIT then
        t.waitReason = "health"
        t.healthWaitSince = t.healthWaitSince or now
    else
        t.waitReason = nil
        t.healthWaitSince = nil
        t.lastChallenge = now
        t.nextChallengeAt = now + CHALLENGE_RETRY
        A.Debug("Challenging " .. m.opponent.displayName)
        ChallengeTargetToDuel(m.opponent.displayName)
        Match.SetPhase(CHALLENGING)
    end
end

---------------------------------------------------------------------------
-- Tick
---------------------------------------------------------------------------

function Match.OnTick()
    local m = Match.m
    if not m or m.phase == DONE then
        return
    end
    local t = Match.t
    local now = Now()
    local tag = Match.OpponentTag()

    if not tag then
        t.missingSince = t.missingSince or now
        if now - t.missingSince > MISSING_GRACE then
            Match.OnOpponentGone("left the group")
        end
        return
    end
    t.missingSince = nil

    if not IsUnitOnline(tag) then
        t.offlineSince = t.offlineSince or now
        if now - t.offlineSince > OFFLINE_FORFEIT then
            Match.OnOpponentGone("disconnected")
        end
        return
    end
    t.offlineSince = nil

    if not m.dueled and now - t.startedClock > NO_DUEL_TIMEOUT then
        Match.Cancel("No duel started within 5 minutes, so the match was cancelled (no rating change).")
        return
    end

    if t.travelAt and now >= t.travelAt then
        t.travelAt = nil
        Match.TravelToOpponent(true)
    end

    t.distance = Match.Distance(tag)

    -- A challenge nobody answered: go back to waiting.
    if m.phase == CHALLENGING and t.lastChallenge and now - t.lastChallenge > CHALLENGE_TIMEOUT
        and GetDuelInfo() == DUEL_STATE_IDLE then
        Match.SetPhase(m.dueled and INTERMISSION or GATHER)
    end

    if m.role == "host" and Settings().autoChallenge and (m.phase == GATHER or m.phase == INTERMISSION) then
        TryAutoChallenge(tag, now)
    end
end

function Match.StatusText()
    local m, t = Match.m, Match.t
    if not m then
        return ""
    end
    local now = Now()
    if t.offlineSince then
        return string.format("Opponent disconnected - forfeit in %ds", math.max(0, math.ceil(OFFLINE_FORFEIT - (now - t.offlineSince))))
    end
    if m.phase == DUELING then
        return "Round " .. m.round .. " - fight!"
    end
    if m.phase == CHALLENGING then
        return m.role == "host" and "Challenge sent..." or "Accept the duel to start the round"
    end
    if m.phase == INTERMISSION and t.nextChallengeAt > now then
        return string.format("Next round in %d...", math.ceil(t.nextChallengeAt - now))
    end
    if t.travelAt then
        return string.format("Travelling to your opponent in %d...", math.max(0, math.ceil(t.travelAt - now)))
    end
    if t.distance == nil then
        local tag = Match.OpponentTag()
        local zone = tag and A.CleanName(GetUnitZone(tag)) or ""
        if m.role == "seeker" then
            return "Opponent is in " .. (zone ~= "" and zone or "another zone") .. " - press Travel"
        end
        return "Waiting for your opponent to arrive"
    end
    if t.distance > (t.rangeLimit or CHALLENGE_RANGE) then
        return string.format("Opponent is %d m away - meet up", math.floor(t.distance))
    end
    if t.waitReason == "combat" then
        return "Waiting until you're both out of combat"
    elseif t.waitReason == "health" then
        return "Waiting for full health"
    elseif t.waitReason == "dead" then
        return "Waiting for both players to be alive"
    end
    if m.role == "host" then
        return Settings().autoChallenge and "Challenging..." or "Challenge your opponent to start"
    end
    return "Waiting for the challenge..."
end

---------------------------------------------------------------------------
-- Duel events
---------------------------------------------------------------------------

local FAIL_INFO = {}
local function AddFail(name, text, retry)
    local value = _G[name]
    if value ~= nil then
        FAIL_INFO[value] = { text = text, retry = retry }
    end
end
AddFail("DUEL_INVITE_FAIL_REASON_TOO_FAR", nil, 3)
AddFail("DUEL_INVITE_FAIL_REASON_NOT_FULL_HEALTH", nil, 4)
AddFail("DUEL_INVITE_FAIL_REASON_SELF_IN_COMBAT", nil, 4)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_IN_COMBAT", nil, 4)
AddFail("DUEL_INVITE_FAIL_REASON_SELF_DEAD", nil, 5)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_DEAD", nil, 5)
AddFail("DUEL_INVITE_FAIL_REASON_SELF_PENDING_REQUEST", nil, 6)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_PENDING_REQUEST", nil, 6)
AddFail("DUEL_INVITE_FAIL_REASON_SELF_CONSIDERING_INVITE", nil, 6)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_CONSIDERING_INVITE", nil, 6)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_INVALID", nil, 6)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_UNAVAILABLE", nil, 8)
AddFail("DUEL_INVITE_FAIL_REASON_INELIGIBLE_AREA", "You can't duel here. Move to open ground in an overland zone.", 15)
AddFail("DUEL_INVITE_FAIL_REASON_TOO_MANY_NEARBY", "Too many duels nearby. Move a little further away.", 15)
AddFail("DUEL_INVITE_FAIL_REASON_RECENTLY_DECLINED", "Your opponent declined recently. Trying again shortly.", 30)
AddFail("DUEL_INVITE_FAIL_REASON_SELF_SWIMMING", "You can't duel while swimming.", 5)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_SWIMMING", "Your opponent is swimming.", 5)
AddFail("DUEL_INVITE_FAIL_REASON_SELF_CRAFTING", "Close the crafting station to duel.", 5)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_CRAFTING", "Your opponent is at a crafting station.", 5)
AddFail("DUEL_INVITE_FAIL_REASON_SELF_ACTIVE_DUEL", "Finish your other duel first.", 10)
AddFail("DUEL_INVITE_FAIL_REASON_TARGET_ACTIVE_DUEL", "Your opponent is in another duel.", 10)

local function OnDuelInviteReceived(_, inviterCharacterName, inviterCrossplayDisplayName, timeRemainingMS, inviterPlatformDisplayName)
    local m = Match.m
    if not Match.IsActive() or not IsOpponent(inviterCharacterName, inviterCrossplayDisplayName, inviterPlatformDisplayName) then
        return
    end
    Match.t.lastChallenge = Now()
    Match.SetPhase(CHALLENGING)
    if Settings().autoAcceptDuel then
        zo_callLater(function()
            if Match.IsActive() and GetDuelInfo() == DUEL_STATE_INVITE_CONSIDERING then
                AcceptDuel()
            end
        end, 600)
    else
        A.Print("Your opponent challenged you. Accept the duel to start round " .. m.round .. ".")
    end
end

local function OnDuelInviteFailed(_, reason, targetCharacterName, targetCrossplayDisplayName, targetPlatformDisplayName)
    local m = Match.m
    if not Match.IsActive() then
        return
    end
    local named = (targetCharacterName and targetCharacterName ~= "")
        or (targetCrossplayDisplayName and targetCrossplayDisplayName ~= "")
        or (targetPlatformDisplayName and targetPlatformDisplayName ~= "")
    if named and not IsOpponent(targetCharacterName, targetCrossplayDisplayName, targetPlatformDisplayName) then
        return
    end
    local t = Match.t
    local info = FAIL_INFO[reason] or { retry = 8 }
    t.nextChallengeAt = Now() + info.retry
    if reason == DUEL_INVITE_FAIL_REASON_TOO_FAR and t.distance then
        -- The game's challenge range is shorter than we guessed: wait until we're closer than this.
        t.rangeLimit = math.max(5, math.min(t.rangeLimit or CHALLENGE_RANGE, t.distance - 2))
    end
    Match.SetPhase(m.dueled and INTERMISSION or GATHER)
    if info.text and (info.text ~= t.lastFailText or Now() - t.lastFailAt > 20) then
        t.lastFailText = info.text
        t.lastFailAt = Now()
        A.Print(info.text)
    end
    A.Debug("Duel challenge failed: " .. tostring(reason))
end

local function OnDuelInviteAnswered()
    local m = Match.m
    if Match.IsActive() and m.phase == CHALLENGING and GetDuelInfo() == DUEL_STATE_IDLE then
        Match.t.nextChallengeAt = Now() + CHALLENGE_RETRY * 2
        Match.SetPhase(m.dueled and INTERMISSION or GATHER)
    end
end

local function OnDuelCountdown()
    if Match.IsActive() then
        Match.SetPhase(DUELING)
    end
end

local function OnDuelStarted()
    local m = Match.m
    if not Match.IsActive() then
        return
    end
    m.dueled = true
    Match.SetPhase(DUELING)
end

local function OnDuelFinished(_, result, wasLocalPlayersResult, opponentCharacterName, opponentCrossplayDisplayName,
                              opponentAlliance, opponentGender, opponentClassId, opponentRaceId, opponentPlatformDisplayName)
    local m = Match.m
    if not Match.IsActive() or not IsOpponent(opponentCharacterName, opponentCrossplayDisplayName, opponentPlatformDisplayName) then
        return
    end
    -- Same rule the game uses for its own "you won / you lost" announcement.
    local won = (result == DUEL_RESULT_WON and wasLocalPlayersResult) or (result == DUEL_RESULT_FORFEIT and not wasLocalPlayersResult)
    m.dueled = true
    if opponentClassId and opponentClassId ~= 0 then
        m.opponent.classId = opponentClassId
    end
    if won then
        m.myScore = m.myScore + 1
    else
        m.oppScore = m.oppScore + 1
    end
    local how = (result == DUEL_RESULT_FORFEIT) and "forfeit" or nil

    if m.myScore >= m.firstTo or m.oppScore >= m.firstTo then
        Match.Finish(m.myScore > m.oppScore, how)
        return
    end

    m.round = m.round + 1
    Match.t.nextChallengeAt = Now() + BETWEEN_ROUNDS
    Match.t.lastChallenge = nil
    m.phase = INTERMISSION
    A.Announce(won and "ROUND WON" or "ROUND LOST",
        string.format("%d - %d  \194\183  round %d starts soon", m.myScore, m.oppScore, m.round),
        won and SOUNDS.DUEL_WON or SOUNDS.DUEL_FORFEIT)
    A.UI.OnMatchChanged()
end

---------------------------------------------------------------------------
-- Leaving, forfeits, results
---------------------------------------------------------------------------

-- Leave the group only if it's just us and the opponent.
local function LeaveArenaGroup(opponentName)
    local size = GetGroupSize()
    if size == 0 or size > 2 then
        return
    end
    local me = GetDisplayName()
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        local name = tag and GetUnitDisplayName(tag)
        if name and name ~= "" and name ~= me and name ~= opponentName then
            return
        end
    end
    GroupLeave()
end

local function ScheduleLeaveGroup(opponentName, delaySeconds)
    if not Settings().autoLeaveGroup then
        return
    end
    zo_callLater(function()
        if not Match.IsActive() then
            LeaveArenaGroup(opponentName)
        end
    end, delaySeconds * 1000)
end

function Match.Finish(won, how)
    local m = Match.m
    if not Match.IsActive() then
        return
    end
    m.phase = DONE
    local sv = A.sv
    local opponent = m.opponent
    local delta = 0

    if m.mode == A.MODE_RANKED then
        delta = A.Rating.Delta(sv.rating, opponent.rating, won, sv.wins + sv.losses)
        sv.rating = math.max(A.Rating.FLOOR, sv.rating + delta)
        if sv.rating > sv.peak then
            sv.peak = sv.rating
        end
        if won then
            sv.wins = sv.wins + 1
        else
            sv.losses = sv.losses + 1
        end
        -- Our best guess at the opponent's new rating, for the ladder.
        local oppWins, oppLosses = opponent.wins or 0, opponent.losses or 0
        local oppDelta = A.Rating.Delta(opponent.rating, m.ratingBefore, not won, oppWins + oppLosses)
        A.Ladder.Observe(opponent.displayName, {
            rating = math.max(A.Rating.FLOOR, opponent.rating + oppDelta),
            wins = oppWins + (won and 0 or 1),
            losses = oppLosses + (won and 1 or 0),
            characterName = opponent.characterName,
        }, "match")
    else
        if won then
            sv.unrankedWins = sv.unrankedWins + 1
        else
            sv.unrankedLosses = sv.unrankedLosses + 1
        end
        A.Ladder.Observe(opponent.displayName, { characterName = opponent.characterName }, "match")
    end

    if won then
        sv.streak = (sv.streak > 0) and (sv.streak + 1) or 1
    else
        sv.streak = (sv.streak < 0) and (sv.streak - 1) or -1
    end
    sv.roundsWon = sv.roundsWon + m.myScore
    sv.roundsLost = sv.roundsLost + m.oppScore

    table.insert(sv.history, 1, {
        id = m.id,                  -- uploaded by Arena Companion for the official ladder
        started = m.startedAt,
        t = GetTimeStamp(),
        opp = opponent.displayName,
        char = opponent.characterName,
        oppRating = opponent.rating,
        mode = m.mode,
        won = won,
        my = m.myScore,
        their = m.oppScore,
        delta = delta,
        rating = sv.rating,
        how = how,
    })
    while #sv.history > 200 do
        table.remove(sv.history)
    end

    -- Sync (optional, see Sync.lua): sign this result in game and queue it for the
    -- companion. This runs for ranked and unranked matches alike, and it is wrapped
    -- so a sync problem can never break or delay the match flow: the result above
    -- already counts locally exactly as it always has.
    if A.Sync then
        local ok, payload, code = pcall(A.Sync.RecordMatch, m, won, how)
        if ok and payload then
            sv.history[1].syncPayload = payload
            sv.history[1].syncCode = code
        elseif not ok then
            A.Debug("Sync RecordMatch failed: " .. tostring(payload))
        end
    end

    sv.activeMatch = nil
    Match.lastResult = {
        won = won,
        mode = m.mode,
        delta = delta,
        rating = sv.rating,
        opponent = opponent.displayName,
        my = m.myScore,
        their = m.oppScore,
        how = how,
        at = Now(),
    }
    Match.m = nil

    local score = string.format("%d - %d vs %s", m.myScore, m.oppScore, opponent.displayName)
    local detail
    if m.mode == A.MODE_RANKED then
        detail = string.format("%s  \194\183  %+d rating (%d)", score, delta, sv.rating)
    else
        detail = score
    end
    if how then
        detail = detail .. "  \194\183  " .. how
    end
    A.Announce(won and "VICTORY" or "DEFEAT", detail, won and SOUNDS.BATTLEGROUND_MATCH_WON or SOUNDS.BATTLEGROUND_MATCH_LOST)
    A.Print((won and "Victory! " or "Defeat. ") .. detail)

    ScheduleLeaveGroup(opponent.displayName, LEAVE_GROUP_DELAY)
    A.UI.OnMatchChanged()
end

function Match.Cancel(message)
    local m = Match.m
    if not Match.IsActive() then
        return
    end
    m.phase = DONE
    A.sv.activeMatch = nil
    Match.lastResult = { cancelled = true, mode = m.mode, opponent = m.opponent.displayName, message = message, at = Now() }
    Match.m = nil
    A.Print(message)
    A.PlaySound(SOUNDS.NEGATIVE_CLICK)
    ScheduleLeaveGroup(m.opponent.displayName, 2)
    A.UI.OnMatchChanged()
end

function Match.OnOpponentGone(why)
    local m = Match.m
    if not Match.IsActive() then
        return
    end
    if m.dueled then
        Match.Finish(true, "opponent " .. why)
    else
        Match.Cancel("Your opponent " .. why .. " before the first duel. Match cancelled (no rating change).")
    end
end

function Match.Forfeit()
    local m = Match.m
    if not Match.IsActive() then
        return
    end
    local opponentName = m.opponent.displayName
    if m.dueled then
        Match.Finish(false, "forfeit")
    else
        Match.Cancel("Match cancelled.")
    end
    LeaveArenaGroup(opponentName)
end

local function OnGroupMemberLeft(_, memberCharacterName, reason, isLocalPlayer, isLeader, memberDisplayName)
    local m = Match.m
    if not Match.IsActive() then
        return
    end
    if not isLocalPlayer then
        if memberDisplayName == m.opponent.displayName then
            Match.OnOpponentGone("left the group")
        end
        return
    end
    -- We're out of the group. Only count it against us if we left (or disbanded it) ourselves;
    -- a 2-player group also ends for us when the opponent leaves or kicks us.
    local weLeft = reason == GROUP_LEAVE_REASON_VOLUNTARY or (reason == GROUP_LEAVE_REASON_DISBAND and isLeader)
    if weLeft then
        if m.dueled then
            Match.Finish(false, "left the group")
        else
            Match.Cancel("You left the group, so the match was cancelled.")
        end
    elseif reason == GROUP_LEAVE_REASON_KICKED then
        Match.OnOpponentGone("removed you from the group")
    else
        Match.OnOpponentGone("left the group")
    end
end

local function OnJumpFailed(_, reason)
    if Match.IsActive() then
        local text = GetString("SI_JUMPRESULT", reason)
        A.Print("Travel failed" .. ((text and text ~= "") and (": " .. text) or ".") .. " Try /arena travel again.")
    end
end

function Match.OnZoneChanged()
    if Match.IsActive() then
        Match.t.nextChallengeAt = Now() + 3
        A.UI.OnMatchChanged()
    end
end

---------------------------------------------------------------------------
-- After /reloadui
---------------------------------------------------------------------------

function Match.ResumeAfterReload()
    local saved = A.sv.activeMatch
    if type(saved) ~= "table" or saved.phase == DONE or type(saved.opponent) ~= "table" then
        A.sv.activeMatch = nil
        return
    end
    Match.m = saved
    Match.ResetTransient()
    if not Match.OpponentTag() then
        Match.m = nil
        A.sv.activeMatch = nil
        A.Print("Your last Arena match ended while you were away. No result was recorded.")
        return
    end
    local duelState = GetDuelInfo()
    if duelState == DUEL_STATE_DUELING or duelState == DUEL_STATE_DUEL_PENDING then
        saved.phase = DUELING
    elseif saved.dueled then
        saved.phase = INTERMISSION
    else
        saved.phase = GATHER
    end
    A.Print(string.format("Resumed your Arena match vs %s (%d - %d).", saved.opponent.displayName, saved.myScore, saved.oppScore))
    A.UI.OnMatchChanged()
end

function Match.ResultVisible()
    local r = Match.lastResult
    return r ~= nil and Now() - r.at < RESULT_SHOW_TIME
end

function Match.DismissResult()
    Match.lastResult = nil
    A.UI.OnMatchChanged()
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function Match.Init()
    EM:RegisterForEvent(NS, EVENT_DUEL_INVITE_RECEIVED, OnDuelInviteReceived)
    EM:RegisterForEvent(NS, EVENT_DUEL_INVITE_FAILED, OnDuelInviteFailed)
    EM:RegisterForEvent(NS, EVENT_DUEL_INVITE_DECLINED, OnDuelInviteAnswered)
    EM:RegisterForEvent(NS, EVENT_DUEL_INVITE_CANCELED, OnDuelInviteAnswered)
    EM:RegisterForEvent(NS, EVENT_DUEL_INVITE_REMOVED, OnDuelInviteAnswered)
    EM:RegisterForEvent(NS, EVENT_DUEL_COUNTDOWN, OnDuelCountdown)
    EM:RegisterForEvent(NS, EVENT_DUEL_STARTED, OnDuelStarted)
    EM:RegisterForEvent(NS, EVENT_DUEL_FINISHED, OnDuelFinished)
    EM:RegisterForEvent(NS, EVENT_GROUP_MEMBER_LEFT, OnGroupMemberLeft)
    EM:RegisterForEvent(NS, EVENT_JUMP_FAILED, OnJumpFailed)
    EM:RegisterForUpdate(NS .. "Tick", 500, Match.OnTick)
end
