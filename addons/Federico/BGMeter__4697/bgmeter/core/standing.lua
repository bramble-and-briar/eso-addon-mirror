
BGMeter = BGMeter or {}
local BGMeter = BGMeter

local Standing = {}

local pending = nil
local deferred = nil
local ANNOUNCE_DELAY_MS = 1500
local PERIODS_KEEP = 120
local PERIOD_GRAIN_S = 3600

Standing.TIERS = {
    { max = 1,    word = "Champion!", col = { 1.00, 0.78, 0.38 }, glow = 0.90, sheen = true, art = "bgmeter/assets/trophies/cup_war.dds", recipe = "war", zoom = 1.30, snug = 1.12 },
    { max = 2,    word = "Champion!", col = { 1.00, 0.93, 0.72 }, glow = 0.85, sheen = true, art = "bgmeter/assets/trophies/cup_celestial.dds", recipe = "celestial" },
    { max = 3,    word = "Champion!", col = { 0.62, 0.56, 1.00 }, glow = 0.80, sheen = true, art = "bgmeter/assets/trophies/cup_night.dds", recipe = "night" },
    { max = 4,    word = "Champion!", col = { 1.00, 0.36, 0.10 }, glow = 0.80, sheen = true, art = "bgmeter/assets/trophies/cup_dragon.dds", recipe = "dragon", zoom = 1.40, snug = 1.40 },
    { max = 5,    word = "Champion!", col = { 0.74, 0.46, 1.00 }, glow = 0.75, sheen = true, art = "bgmeter/assets/trophies/cup_soul.dds", recipe = "soul" },
    { max = 6,    word = "Champion!", col = { 0.95, 0.16, 0.18 }, glow = 0.75, sheen = true, art = "bgmeter/assets/trophies/cup_blood.dds", recipe = "blood" },
    { max = 7,    word = "Champion!", col = { 0.25, 0.85, 0.80 }, glow = 0.70, sheen = true, art = "bgmeter/assets/trophies/cup_abyss.dds", recipe = "abyss" },
    { max = 8,    word = "Champion!", col = { 0.30, 0.95, 0.50 }, glow = 0.70, sheen = true, art = "bgmeter/assets/trophies/cup_wild.dds", recipe = "wild" },
    { max = 9,    word = "Champion!", col = { 0.45, 0.72, 1.00 }, glow = 0.70, sheen = true, art = "bgmeter/assets/trophies/cup_storm.dds", recipe = "storm" },
    { max = 10,   word = "Champion!", col = { 0.72, 0.90, 1.00 }, glow = 0.70, sheen = true, art = "bgmeter/assets/trophies/cup_frost.dds", recipe = "frost" },
    { max = 25,   word = "Mythic!",   col = { 1.00, 0.55, 0.15 }, glow = 0.60, sheen = true, art = "bgmeter/assets/trophies/cup_mythic.dds", recipe = "mythic" },
    { max = 50,   word = "Legendary", col = { 1.00, 0.84, 0.30 }, glow = 0.50, sheen = true, fx = "glitter" },
    { max = 100,  word = "Epic",      col = { 0.72, 0.53, 0.98 }, glow = 0.42, sheen = true },
    { max = 250,  word = "Superior",  col = { 0.40, 0.68, 0.98 }, glow = 0.36, sheen = true },
    { max = 500,  word = "Fine",      col = { 0.45, 0.82, 0.35 }, glow = 0.30 },
}

function Standing.tier_of(rank)
    if not rank or rank <= 0 then return nil end
    for _, tier in ipairs(Standing.TIERS) do
        if rank <= tier.max then return tier end
    end
    return nil
end

local function read_mmr()
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    for _, act in ipairs({ C.LFG_ACTIVITY_BG_CHAMPION, C.LFG_ACTIVITY_BG_NON_CHAMPION, C.LFG_ACTIVITY_BG_LOW_LEVEL }) do
        if act ~= nil then
            local mmr = A.get_player_mmr(act)
            if mmr and mmr > 0 then return mmr end
        end
    end
    return nil
end

function Standing.read()
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local rank, score = A.get_bg_leaderboard_local(C.BATTLEGROUND_LEADERBOARD_TYPE_COMPETITIVE)
    return {
        rank    = rank or 0,
        score   = score or 0,
        mmr     = read_mmr(),
        impacts = A.does_bg_impact_mmr() and true or false,
    }
end

local function diff_and_store(cur)
    local sv = BGMeter.zenimax.savedvars.get()
    local prev = (sv and sv.standing) or { rank = 0, score = 0 }

    cur.prevRank   = prev.rank or 0
    cur.prevScore  = prev.score or 0
    cur.rankDelta  = (cur.prevRank > 0 and cur.rank > 0) and (cur.prevRank - cur.rank) or 0
    cur.scoreDelta = (cur.prevScore > 0) and (cur.score - cur.prevScore) or 0
    cur.improved   = cur.rankDelta > 0 or (cur.rankDelta == 0 and cur.scoreDelta > 0)

    if sv then
        sv.standing = { rank = cur.rank, score = cur.score }
    end
    return cur
end

function Standing.celebrate(rank)
    if not (CENTER_SCREEN_ANNOUNCE and CSA_CATEGORY_LARGE_TEXT) then return end
    local sound = BGMeter.Prefs and BGMeter.Prefs.get("sounds") and SOUNDS and SOUNDS.ACHIEVEMENT_AWARDED or nil
    local mp = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, sound)
    mp:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_SYSTEM_BROADCAST)
    mp:SetText("|cF2CC59TOP 100|r", string.format("competitive leaderboard  ·  rank #%d", rank))
    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(mp)
end

local function period_end()
    local A = BGMeter.zenimax.api
    local left = A.get_bg_leaderboard_schedule(BGMeter.zenimax.constants.BATTLEGROUND_LEADERBOARD_TYPE_COMPETITIVE)
    local now = A.get_timestamp()
    if not (left and left > 0 and now) then return nil end
    return math.floor((now + left) / PERIOD_GRAIN_S + 0.5) * PERIOD_GRAIN_S, now
end

local function settle(match, cur)
    local st = match.standing
    if type(st) ~= "table" or not st.base then return false end
    if cur.rank == 0 and cur.score == 0 then return false end
    local ends = period_end()
    if st.e and ends and math.abs(ends - st.e) > PERIOD_GRAIN_S then return false end
    if cur.score < st.prevScore then st.prevRank, st.prevScore = 0, 0 end
    st.rank, st.score, st.mmr = cur.rank, cur.score, cur.mmr
    st.rankDelta  = (st.prevRank > 0 and st.rank > 0) and (st.prevRank - st.rank) or 0
    st.scoreDelta = (st.prevScore > 0) and (st.score - st.prevScore) or 0
    st.improved   = st.rankDelta > 0 or (st.rankDelta == 0 and st.scoreDelta > 0)
    return true
end

local function note_period(cur)
    local sv = BGMeter.zenimax.savedvars.get()
    if not sv or cur.rank <= 0 then return end
    local ends, now = period_end()
    if not ends then return end
    local list = sv.standingPeriods
    if type(list) ~= "table" then
        list = {}
        sv.standingPeriods = list
    end
    local e = list[#list]
    if not e or math.abs(e.e - ends) > PERIOD_GRAIN_S then
        e = { e = ends, r = cur.rank, s = cur.score, t = now }
        list[#list + 1] = e
        while #list > PERIODS_KEEP do table.remove(list, 1) end
    elseif cur.rank < e.r then
        e.r, e.s, e.t = cur.rank, cur.score, now
    end
    e.l = cur.rank
end

function Standing.periods()
    local sv = BGMeter.zenimax.savedvars.get()
    return sv and sv.standingPeriods or nil
end

local function announce(a)
    if a.csa then Standing.celebrate(a.csa) end
    local banner = BGMeter.UI and BGMeter.UI.tierup
    if banner and a.tier then banner.show(a.tier, a.rank) end
end

function Standing.on_outside()
    local a = deferred
    if not a then return end
    deferred = nil
    if type(zo_callLater) == "function" then
        zo_callLater(function() announce(a) end, ANNOUNCE_DELAY_MS)
    else
        announce(a)
    end
end

function Standing.waiting() return deferred ~= nil end

function Standing.apply()
    local cur = diff_and_store(Standing.read())
    note_period(cur)
    local match = pending or BGMeter.History.most_recent()
    if match and settle(match, cur) then
        BGMeter.Records.note_rank(match, cur.rank)
        if match.records and match.records.rank then BGMeter.Sound.play("pb") end
    end
    pending = nil

    local a = nil
    if cur.rank > 0 and cur.rank <= 100 and (cur.prevRank == 0 or cur.prevRank > 100) then
        a = { csa = cur.rank }
    end
    if cur.rank > 0 then
        local newTier, prevTier = Standing.tier_of(cur.rank), Standing.tier_of(cur.prevRank)
        if newTier and (not prevTier or newTier.max < prevTier.max) then
            a = a or {}
            a.tier, a.rank = newTier, cur.rank
        end
    end
    if a then
        if BGMeter.zenimax.api.is_active_bg() then deferred = a else announce(a) end
    end

    BGMeter.Log.debug("standing: rank=%d (Δ%d) score=%d (Δ%d)",
        cur.rank, cur.rankDelta, cur.score, cur.scoreDelta)

    if BGMeter.UI and BGMeter.UI.window and BGMeter.UI.window.refresh_if_visible then
        BGMeter.UI.window.refresh_if_visible()
    end
    if BGMeter.UI and BGMeter.UI.menu and BGMeter.UI.menu.refresh_if_visible then
        BGMeter.UI.menu.refresh_if_visible()
    end
    return cur
end

function Standing.request(match)
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    if not (type(match.standing) == "table" and match.standing.base) then
        local sv = BGMeter.zenimax.savedvars.get()
        local last = (sv and sv.standing) or {}
        local rank, score = last.rank or 0, last.score or 0
        match.standing = {
            base = true, e = period_end(),
            rank = rank, prevRank = rank, rankDelta = 0,
            score = score, prevScore = score, scoreDelta = 0,
            improved = false, mmr = read_mmr(),
            impacts = A.does_bg_impact_mmr() and true or false,
        }
    end
    pending = match
    local ready = A.query_bg_leaderboard(C.BATTLEGROUND_LEADERBOARD_TYPE_COMPETITIVE)
    if ready == C.LEADERBOARD_DATA_READY then
        Standing.apply()
    end
end

function Standing.on_data(_, leaderboardType)
    local C = BGMeter.zenimax.constants
    if leaderboardType ~= nil and leaderboardType ~= C.BATTLEGROUND_LEADERBOARD_TYPE_COMPETITIVE then
        return
    end
    Standing.apply()
end

BGMeter.Standing = Standing
