-- Lethal PVP Insights - Siege alert
-- Tells you when a keep or outpost of your alliance is being hit by enemy siege weapons in Cyrodiil,
-- and again when clearly more siege weapons join (not more often than the time you set).
local PDI = PVPDataInsight
local SA = {}
PDI.SiegeAlert = SA

local EM = EVENT_MANAGER
local NS = "LPISiegeAlert"
local POLL_MS = 3000      -- siege weapons are counted every 3 seconds
local QUIET_RESET_SEC = 90       -- no siege on it for this long: the next one is a new attack

local state = {}                 -- [keepId] = { alerted = siege count last announced, t = when, quietSince = }

local function cfg()
    local s = PDI.sv.settings
    s.siege = s.siege or {}
    local c = s.siege
    if c.mode == nil then c.mode = "off" end         -- off | screen | chat | both
    if c.gap == nil then c.gap = 120 end             -- seconds between two alerts for the same place
    if not c.gap2 then c.gap2 = true; if c.gap == 60 then c.gap = 120 end end   -- 1.13.13: the old default 60 -> 120
    if c.whose == nil then c.whose = "friendly" end  -- friendly | enemy | both: whose keeps are watched
    return c
end

-- the places watched: keeps and outposts (not resources)
local function watched(keepType)
    return keepType == KEEPTYPE_KEEP or keepType == KEEPTYPE_OUTPOST
end

-- the attackers' siege weapons at a keep (every alliance but the owner's): total and a short "4 DC, 2 EP"
local function attackingSieges(keepId, ctx, owner)
    local total, parts = 0, {}
    for _, al in ipairs({ ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }) do
        if al ~= owner then
            local n = GetNumSieges(keepId, ctx, al) or 0
            if n > 0 then
                total = total + n
                parts[#parts + 1] = n .. " " .. PDI.FactionText(al, true)
            end
        end
    end
    return total, table.concat(parts, ", ")
end

-- Alerts are shown one at a time, a few seconds apart, so two keeps attacked at once (or all the sieges
-- already going on when you switch it on) don't cover each other. A keep already waiting in the queue
-- gets its newer text instead of a second entry, and nothing older than MAX_WAIT is shown.
local SHOW_SEC, NEXT_SEC, FIRST_DELAY_MS, MAX_WAIT = 3.5, 4.5, 1500, 40
local queue, pumping, nextAt = {}, false, 0

local function show(text)
    local m = cfg().mode
    if m == "off" then return end
    if m ~= "chat" and PDI.PvPTools and PDI.PvPTools.ShowScreenAlert then
        PDI.PvPTools.ShowScreenAlert(text, 1, 0.6, 0.2, SHOW_SEC, true)   -- normal notification size, no sound
    end
    if m == "chat" or m == "both" then PDI.Msg("|cFF9933" .. text .. "|r") end
end

local function pump()
    local t = GetFrameTimeSeconds()
    while queue[1] and t - queue[1].t > MAX_WAIT do table.remove(queue, 1) end
    local item = table.remove(queue, 1)
    if not item then pumping = false; return end
    show(item.text)
    nextAt = t + NEXT_SEC
    if queue[1] then zo_callLater(pump, NEXT_SEC * 1000) else pumping = false end
end

local function alert(key, text)
    for _, q in ipairs(queue) do
        if q.key == key then q.text = text; return end
    end
    queue[#queue + 1] = { key = key, text = text, t = GetFrameTimeSeconds() }
    if not pumping then
        pumping = true
        local wait = math.max(FIRST_DELAY_MS, (nextAt - GetFrameTimeSeconds()) * 1000)
        zo_callLater(pump, wait)
    end
end

-- worth another alert: clearly more siege weapons than last time (at least 2 more and half as many again)
local function grewEnough(now, before)
    return now >= before + 2 and now >= before * 1.5
end

function SA:CheckKeep(keepId, ctx, mine, t)
    local st = state[keepId]
    local owner = GetKeepAlliance(keepId, ctx)
    local whose = cfg().whose
    local friendly = owner == mine
    local wanted = (friendly and whose ~= "enemy") or (not friendly and whose ~= "friendly")
    if not wanted or not owner or owner == ALLIANCE_NONE or not watched(GetKeepType(keepId)) then
        state[keepId] = nil
        return
    end
    -- a keep that changed hands is a new story
    if st and st.owner ~= owner then st = nil; state[keepId] = nil end
    -- your alliance's keep: everyone's siege on it; an enemy keep: only when your alliance is sieging it
    -- the siege weapons set up at the keep, counted from the first one placed - not only once the game marks
    -- the keep "under attack" (that flag lights up much later, when walls or doors are badly damaged)
    local n, who
    if friendly then
        n, who = attackingSieges(keepId, ctx, owner)
    else
        n = GetNumSieges(keepId, ctx, mine) or 0
        who = n .. " " .. PDI.FactionText(mine, true)
    end
    if n == 0 then
        if st then
            st.quietSince = st.quietSince or t
            if t - st.quietSince >= QUIET_RESET_SEC then state[keepId] = nil end
        end
        return
    end
    local name = zo_strformat("<<1>>", GetKeepName(keepId))
    if not friendly then name = "Enemy " .. name .. " (" .. PDI.FactionText(owner, true) .. ")" end
    if not st then
        state[keepId] = { alerted = n, t = t, owner = owner }
        alert(keepId, string.format("%s under siege: %d siege weapon%s (%s)", name, n, n == 1 and "" or "s", who))
        return
    end
    st.quietSince = nil
    if grewEnough(n, st.alerted) and t - st.t >= cfg().gap then
        st.alerted, st.t = n, t
        alert(keepId, string.format("%s: more siege - now %d siege weapons (%s)", name, n, who))
    elseif n < st.alerted then
        st.alerted = n           -- fewer now: a later build-up is measured from here
    end
end

function SA:Scan()
    if cfg().mode == "off" or not IsPlayerInAvAWorld() or IsInImperialCity() then
        if next(state) then state = {} end
        return
    end
    local ctx = BGQUERY_LOCAL
    local mine = GetUnitAlliance("player")
    local t = GetFrameTimeSeconds()
    -- always ask about the campaign you are in (BGQUERY_LOCAL), like CyrHUD: the context that comes with the
    -- keep list gives no siege counts, so before this only the "under attack" event (with its own context) alerted
    for i = 1, GetNumKeeps() do
        local keepId = GetKeepKeysByIndex(i)
        if keepId and keepId > 0 then self:CheckKeep(keepId, ctx, mine, t) end
    end
end

function SA:Init()
    cfg()
    EM:RegisterForUpdate(NS, POLL_MS, function() SA:Scan() end)
    -- react at once when a keep is reported under attack (the poll catches the siege count changes)
    EM:RegisterForEvent(NS, EVENT_KEEP_UNDER_ATTACK_CHANGED, function(_, keepId, bgCtx, underAttack)
        if underAttack and cfg().mode ~= "off" and IsPlayerInAvAWorld() and not IsInImperialCity() then
            zo_callLater(function()
                SA:CheckKeep(keepId, BGQUERY_LOCAL, GetUnitAlliance("player"), GetFrameTimeSeconds())
            end, 1000)
        end
    end)
    EM:RegisterForEvent(NS .. "Zone", EVENT_PLAYER_ACTIVATED, function() state = {} end)
end

-- /lpi siege : what the game reports right now for every keep and outpost with siege weapons or the
-- "under attack" flag (to compare with the map when an alert seems late)
function SA:Diagnose()
    if not IsPlayerInAvAWorld() then PDI.Msg("Siege: only in Cyrodiil.") return end
    local mine, shown = GetUnitAlliance("player"), 0
    for i = 1, GetNumKeeps() do
        local keepId = GetKeepKeysByIndex(i)
        local ctx = BGQUERY_LOCAL
        local ty = keepId and GetKeepType(keepId)
        if ty == KEEPTYPE_KEEP or ty == KEEPTYPE_OUTPOST then
            local parts, total = {}, 0
            for _, al in ipairs({ ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }) do
                local n = GetNumSieges(keepId, ctx, al) or 0
                total = total + n
                parts[#parts + 1] = PDI.FactionText(al, true) .. " " .. n
            end
            local attacked = GetKeepUnderAttack(keepId, ctx)
            if total > 0 or attacked then
                shown = shown + 1
                local owner = GetKeepAlliance(keepId, ctx)
                PDI.Msg(string.format("%s (%s%s): under attack = %s, siege weapons: %s", zo_strformat("<<1>>", GetKeepName(keepId)),
                    PDI.FactionText(owner, true), owner == mine and ", yours" or "", attacked and "yes" or "no",
                    table.concat(parts, ", ")))
            end
        end
    end
    if shown == 0 then PDI.Msg("Siege: the game reports no siege weapons and no keep under attack right now.") end
end

function SA:GetOptions()
    return {
        { type = "header", name = "Siege Alert" },
        {
            type = "description",
            text = "Cyrodiil: tells you when a keep or outpost is hit by siege weapons (your alliance's, " ..
                "the enemy's, or both - you choose), with how many and whose. You're told again when clearly more siege weapons join " ..
                "(at least 2 more and half as many again), not more often than the time below.",
        },
        {
            type = "dropdown", name = "Show the siege alert",
            tooltip = "Off, on screen, in chat, or both.",
            choices = { "Off", "On screen", "In chat", "On screen and in chat" },
            choicesValues = { "off", "screen", "chat", "both" },
            getFunc = function() return cfg().mode end,
            setFunc = function(v) cfg().mode = v; state = {}; queue = {} end,
        },
        {
            type = "dropdown", name = "Whose keeps",
            tooltip = "Keeps and outposts of your alliance, the enemy's, or both. Enemy keeps only alert while " ..
                "your own alliance has siege weapons on them, and count only those.",
            choices = { "My alliance's", "Enemy", "Both" }, choicesValues = { "friendly", "enemy", "both" },
            getFunc = function() return cfg().whose end,
            setFunc = function(v) cfg().whose = v; state = {}; queue = {} end,
            disabled = function() return cfg().mode == "off" end,
        },
        {
            type = "slider", name = "Seconds between alerts for the same place", min = 15, max = 300, step = 15,
            tooltip = "After an alert for a keep, the next one (more siege weapons) waits at least this long.",
            getFunc = function() return cfg().gap end,
            setFunc = function(v) cfg().gap = v end,
            disabled = function() return cfg().mode == "off" end,
        },
    }
end
