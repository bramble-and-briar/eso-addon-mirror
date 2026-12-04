-- Strendant's Runes - compass lights (waypoint, rally point, group leader, quest objectives,
-- battleground flags) and the player's movement (speed for the compass and the ring offsets)

local R = StrendantsRunes
local I = R.I
local Clamp, Approach = I.Clamp, I.Approach
local IN_SPEED, OUT_SPEED = I.IN_SPEED, I.OUT_SPEED
local V, Vis, New3D, Face, WHITE, HeadingDir = I.V, I.Vis, I.New3D, I.Face, I.WHITE, I.HeadingDir
local TargetHeading = I.TargetHeading

-- compass lights: waypoint, rally point, group leader, the active quest's objectives and
-- battleground flags. Targets are gathered 10x a second (Poll), drawn every frame.
local COMPASS_COLOR = {
    waypoint = { 0.35, 0.60, 1.00 },    -- blue
    rally    = { 1.00, 0.25, 0.25 },    -- red
    leader   = { 0.75, 0.40, 1.00 },    -- purple
    quest    = { 1.00, 1.00, 1.00 },    -- white
    flag     = { 1.00, 0.80, 0.30 },    -- gold
}
local MAX_MULTI = 8                     -- at most this many quest objectives / flags
R.COMPASS_COLOR = COMPASS_COLOR
local compassCtl = {}                   -- by target key
local compassTargets = {}               -- { key, x, y (map), kind, size, alpha }

-- the active quest's objective positions come back from the game asynchronously
local quest = { list = {}, next = nil, tasks = {}, askedAt = -1e9, gen = 0 }
local function ActiveQuest()
    if type(FOCUSED_QUEST_TRACKER) == "table" and FOCUSED_QUEST_TRACKER.GetFocusedQuestIndex then
        local ok, qi = pcall(FOCUSED_QUEST_TRACKER.GetFocusedQuestIndex, FOCUSED_QUEST_TRACKER)
        if ok and qi then return qi end
    end
    if GetTrackedIsAssisted and TRACK_TYPE_QUEST then
        for qi = 1, (MAX_JOURNAL_QUESTS or 25) do
            local ok, on = pcall(GetTrackedIsAssisted, TRACK_TYPE_QUEST, qi)
            if ok and on then return qi end
        end
    end
end
local function AskQuestPositions()
    quest.askedAt = GetGameTimeMilliseconds()
    quest.gen = quest.gen + 1
    quest.next = {}
    quest.tasks = {}
    local qi = ActiveQuest()
    if not qi or not RequestJournalQuestConditionAssistance then quest.list = {} return end
    local okS, steps = pcall(GetJournalQuestNumSteps, qi)
    for step = 1, (okS and steps or 0) do
        local okC, conds = pcall(GetJournalQuestNumConditions, qi, step)
        for cond = 1, (okC and conds or 0) do
            local ok, _, _, _, isFail, isDone, _, isVisible = pcall(GetJournalQuestConditionInfo, qi, step, cond)
            if ok and not isFail and not isDone and isVisible ~= false then
                local okT, task = pcall(RequestJournalQuestConditionAssistance, qi, step, cond, true)
                if okT and task then quest.tasks[task] = quest.gen end
            end
        end
    end
end
R.AskQuestPositions = AskQuestPositions
R.QuestList = function() return quest.list or {} end
local function OnQuestPosition(_, task, _, x, y, _, inside)
    if quest.tasks[task] ~= quest.gen or not x or not y then return end
    if inside == false or (x == 0 and y == 0) then return end
    local n = quest.next
    if #n < MAX_MULTI then n[#n + 1] = { x, y } end
    quest.list = n                      -- adopt the new set as soon as anything arrives
end

local function Rank(list, mx, my, kind, out)
    -- nearest = biggest and brightest, farthest = small and faded
    local dmin, dmax = 1e9, -1
    for _, e in ipairs(list) do
        local dx, dy = e[1] - mx, e[2] - my
        e.d = math.sqrt(dx * dx + dy * dy)
        if e.d < dmin then dmin = e.d end
        if e.d > dmax then dmax = e.d end
    end
    for i, e in ipairs(list) do
        local f = (dmax - dmin) > 1e-6 and (e.d - dmin) / (dmax - dmin) or 0
        out[#out + 1] = { key = kind .. i, x = e[1], y = e[2], kind = kind, size = 1 - 0.55 * f, alpha = 1 - 0.6 * f }
    end
end

local function GatherCompass()
    for i = #compassTargets, 1, -1 do compassTargets[i] = nil end
    local P = R.P
    if not (P and P.compass and not P.off) then return end
    local on = P.compassShow or {}
    local okP, mx, my = pcall(GetMapPlayerPosition, "player")
    if not okP or not mx then return end
    local function add(key, kind, x, y)
        if x and y and (x ~= 0 or y ~= 0) then
            compassTargets[#compassTargets + 1] = { key = key, x = x, y = y, kind = kind, size = 1, alpha = 1 }
        end
    end
    if on.waypoint ~= false then local ok, x, y = pcall(GetMapPlayerWaypoint); if ok then add("waypoint", "waypoint", x, y) end end
    if on.rally ~= false then local ok, x, y = pcall(GetMapRallyPoint); if ok then add("rally", "rally", x, y) end end
    if on.leader ~= false and IsUnitGrouped and IsUnitGrouped("player") then
        local okL, tag = pcall(GetGroupLeaderUnitTag)
        if okL and tag and tag ~= "" and not (AreUnitsEqual and AreUnitsEqual(tag, "player")) then
            local ok, x, y = pcall(GetMapPlayerPosition, tag)
            if ok then add("leader", "leader", x, y) end
        end
    end
    if on.quest ~= false then
        if GetGameTimeMilliseconds() - quest.askedAt > 3000 then AskQuestPositions() end
        Rank(quest.list, mx, my, "quest", compassTargets)
    end
    if on.flags ~= false and IsActiveWorldBattleground and IsActiveWorldBattleground() then
        local flags = {}
        local okN, n = pcall(GetNumObjectives)
        for i = 1, (okN and n or 0) do
            local ok, keepId, objId, ctx = pcall(GetObjectiveIdsForIndex, i)
            if ok and objId then
                local okP2, _, x, y = pcall(GetObjectivePinInfo, keepId, objId, ctx)
                if okP2 and x and y and (x ~= 0 or y ~= 0) and #flags < MAX_MULTI then flags[#flags + 1] = { x, y } end
            end
        end
        Rank(flags, mx, my, "flag", compassTargets)
    end
end
R.GatherCompass = GatherCompass
I.GatherCompass = GatherCompass
local COMPASS_FOLLOW = 3.0      -- how quickly the lights catch up with their spot (higher = stiffer)
local COMPASS_SPEED_FOLLOW = 1.5    -- extra stiffness per m/s of your speed: on a horse they keep up easily
local COMPASS_LEAD = 0.35       -- seconds of your movement the lights run ahead
-- player speed in render space (m/s), smoothed; the compass uses it to keep up and lead
local mv = {}
local JOG_SPEED, SPRINT_SPEED = 5.0, 8.5    -- m/s, roughly; /runes debug shows your speed
local MOVE_SMOOTH = 0.2                     -- seconds: the ring eases into its movement offset

-- forward offset for a forward speed v: grows from 0 to "run" up to jog speed, then blends
-- to "sprint" up to sprint speed; walking backwards uses "back" (positive = the way you go)
local function MoveOffset(v, run, sprint, back)
    if v >= 0 then
        if v <= JOG_SPEED then return run * v / JOG_SPEED end
        return run + (sprint - run) * Clamp((v - JOG_SPEED) / (SPRINT_SPEED - JOG_SPEED), 0, 1)
    end
    return -back * Clamp(-v / JOG_SPEED, 0, 1)
end
local function TrackMovement(dt, px, pz)
    if mv.x and dt > 0 then
        local dx, dz = px - mv.x, pz - mv.z
        if dx * dx + dz * dz > 400 then dx, dz = 0, 0 end      -- teleport: ignore
        local k = 1 - math.exp(-dt / 0.25)
        mv.vx = (mv.vx or 0) + (dx / dt - (mv.vx or 0)) * k
        mv.vz = (mv.vz or 0) + (dz / dt - (mv.vz or 0)) * k
    end
    mv.x, mv.z = px, pz
end
R.mv = mv

local function UpdateCompass(dt, now, px, py, pz, fp)
    local vx, vz = mv.vx or 0, mv.vz or 0
    local speed = math.sqrt(vx * vx + vz * vz)
    -- lead: the light runs ahead in the direction you move (up to 4 m), the faster, the more
    local lead = math.min(COMPASS_LEAD * speed, 4)
    local lx, lz = 0, 0
    if speed > 0.5 then lx, lz = vx / speed * lead, vz / speed * lead end
    local follow = COMPASS_FOLLOW + speed * COMPASS_SPEED_FOLLOW
    local P = R.P
    local height = P.compassHeight or 1.0
    local rad = (P.compassDiameter or 7.0) / 2
    local okP, mx, my = pcall(GetMapPlayerPosition, "player")
    local seen = {}
    local cdepth = P.compassDepth == true
    for idx, tg in ipairs(compassTargets) do
        local ctl = compassCtl[tg.key]
        if not ctl then
            local n = "StrendantsRunesCompass" .. tg.key
            ctl = { glow = New3D(n .. "Glow", "glow.dds", true, 5), core = New3D(n .. "Core", "spark.dds", true, 6), alpha = 0, seed = idx * 1.7, depth_ = false }
            compassCtl[tg.key] = ctl
        end
        -- walls and the character cover the light (set only on change)
        if ctl.depth_ ~= cdepth then
            ctl.depth_ = cdepth
            ctl.glow:Set3DRenderSpaceUsesDepthBuffer(cdepth)
            ctl.core:Set3DRenderSpaceUsesDepthBuffer(cdepth)
        end
        seen[tg.key] = true
        local tx, ty
        if not fp and okP and mx then
            tx, ty = tg.x - mx, tg.y - my
            if tx * tx + ty * ty <= 1e-8 then tx = nil end
        end
        ctl.alpha = Approach(ctl.alpha, tx and tg.alpha or 0, dt, IN_SPEED, OUT_SPEED)
        if ctl.alpha > 0.01 and tx then
            local dx, dz = HeadingDir(TargetHeading(tx, ty), V.map)
            local t = now / 1000 + ctl.seed
            -- firefly: drifts up and down, wanders a little sideways and in/out, with small hops
            local bob = 0.10 * math.sin(t * 1.9) + 0.05 * math.sin(t * 4.3 + 0.7)
            local hop = math.max(0, math.sin(t * 0.8 + ctl.seed)) ^ 8 * 0.12
            local side = 0.10 * math.sin(t * 1.1 + 2.1) + 0.04 * math.sin(t * 3.7)
            local out = 0.08 * math.sin(t * 0.9 + 4.0)
            -- inertia: the light follows its spot smoothly instead of jerking with the character
            local bx, by, bz = px + dx * rad + lx, py + height, pz + dz * rad + lz
            local k = 1 - math.exp(-follow * dt)
            if not ctl.sx or math.abs(bx - ctl.sx) + math.abs(by - ctl.sy) + math.abs(bz - ctl.sz) > 15 then
                ctl.sx, ctl.sy, ctl.sz = bx, by, bz
            else
                ctl.sx, ctl.sy, ctl.sz = ctl.sx + (bx - ctl.sx) * k, ctl.sy + (by - ctl.sy) * k, ctl.sz + (bz - ctl.sz) * k
            end
            local x = ctl.sx + dx * out - dz * side
            local y = ctl.sy + bob + hop
            local z = ctl.sz + dz * out + dx * side
            local flick = 0.62 + 0.22 * math.sin(t * 13.1) + 0.16 * math.sin(t * 31.7 + 1.3)
            local size = 0.12 * (0.9 + 0.2 * math.sin(t * 7.3)) * (tg.size or 1)
            local col = COMPASS_COLOR[tg.kind] or WHITE
            ctl.glow:Set3DLocalDimensions(size * 4, size * 4)
            ctl.glow:Set3DRenderSpaceOrigin(x, y, z)
            Face(ctl.glow)
            ctl.glow:SetColor(col[1], col[2], col[3], 0.55 * flick * ctl.alpha)
            ctl.core:Set3DLocalDimensions(size, size)
            ctl.core:Set3DRenderSpaceOrigin(x, y, z)
            Face(ctl.core)
            ctl.core:SetColor(1, 1, 1, flick * ctl.alpha)
            Vis(ctl.glow, true)
            Vis(ctl.core, true)
        else
            Vis(ctl.glow, false)
            Vis(ctl.core, false)
        end
    end
    -- lights whose target is gone fade out where they are
    for key, ctl in pairs(compassCtl) do
        if not seen[key] then
            ctl.alpha = Approach(ctl.alpha, 0, dt, IN_SPEED, OUT_SPEED)
            if ctl.alpha <= 0.01 or not ctl.sx then
                Vis(ctl.glow, false); Vis(ctl.core, false)
            else
                ctl.glow:SetColor(1, 1, 1, 0.3 * ctl.alpha)
                ctl.core:SetColor(1, 1, 1, ctl.alpha)
            end
        end
    end
end

I.compassCtl, I.compassTargets, I.quest = compassCtl, compassTargets, quest
I.ActiveQuest, I.AskQuestPositions, I.OnQuestPosition = ActiveQuest, AskQuestPositions, OnQuestPosition
I.mv, I.JOG_SPEED, I.SPRINT_SPEED, I.MOVE_SMOOTH = mv, JOG_SPEED, SPRINT_SPEED, MOVE_SMOOTH
I.MoveOffset, I.TrackMovement, I.UpdateCompass = MoveOffset, TrackMovement, UpdateCompass
