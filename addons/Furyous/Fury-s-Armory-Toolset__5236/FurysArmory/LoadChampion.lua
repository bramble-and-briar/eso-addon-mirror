-- Fury's Armory Toolset: loading a variation, the champion points and their bar. See Load.lua.

local A = FurysArmory
local I = A.loadInner
local Clean, Note, Later, Unlisten, Listen, ResultText = I.Clean, I.Note, I.Later, I.Unlisten, I.Listen, I.ResultText

-- Step 3: champion bar (stars you own only: swapping them is free)
function A.OwnsStar(id)
    return CanChampionSkillTypeBeSlotted(GetChampionSkillType(id))
       and WouldChampionSkillNodeBeUnlocked(id, GetNumPointsSpentOnChampionSkill(id))
end

-- Champion points: a load spends unspent points on what the variation needs, for free: every point it
-- had spent (saved star by star since this version), then any bar star still locked plus the stars on
-- the path that open it.
local function UnlockPoints(id)
    for p = 1, GetChampionSkillMaxPoints(id) do
        if WouldChampionSkillNodeBeUnlocked(id, p) then return p end
    end
    return GetChampionSkillMaxPoints(id)
end

local function PointsOn(id, pending) return pending[id] or GetNumPointsSpentOnChampionSkill(id) end
local function OpenWith(id, pending) return WouldChampionSkillNodeBeUnlocked(id, PointsOn(id, pending)) end

-- The stars from an open (or root) star to this one, each brought to the points that open it. With
-- `only` (a set of star ids) the path may use only those stars, so a build opens its stars through its
-- own stars.
local function OpenPath(id, pending, only)
    local towardTarget, queue, seen, i = {}, { id }, { [id] = true }, 1
    local start, startIncluded
    while queue[i] do
        local n = queue[i]
        i = i + 1
        if n ~= id and OpenWith(n, pending) then start, startIncluded = n, false break end
        if IsChampionSkillRootNode(n) then start, startIncluded = n, true break end
        for _, link in ipairs({ GetChampionSkillLinkIds(n) }) do
            if not seen[link] and (not only or only[link] or OpenWith(link, pending)) then
                seen[link] = true
                towardTarget[link] = n
                queue[#queue + 1] = link
            end
        end
    end
    if not start then return false end
    local n = startIncluded and start or towardTarget[start]
    while n do
        local want = UnlockPoints(n)
        if PointsOn(n, pending) < want then pending[n] = want end
        if n == id then break end
        n = towardTarget[n]
    end
    return true
end

-- When the points don't reach, the slotted stars and their paths go in first, then the other stars in
-- the build's order until each tree's unspent points run out (the last one may get part of its
-- points). Returns pending and the stars left out.
local function JumpFit(id, most)
    if not DoesChampionSkillHaveJumpPoints(id) then return most end
    local fit = 0
    for _, p in ipairs({ GetChampionSkillJumpPoints(id) }) do
        if p <= most and p > fit then fit = p end
    end
    return fit
end

-- The build's own stars: the ones it spent points on and the ones on its bar.
local function BuildStars(target)
    local set = {}
    for _, e in ipairs(A.Spent(target) or {}) do set[e.id] = true end
    for _, c in ipairs(target.cp or {}) do if c.id ~= 0 then set[c.id] = true end end
    return set
end

-- A path through the build's own stars first, any path only when there is none.
local function OwnPath(id, pending, own)
    return OpenPath(id, pending, own) or OpenPath(id, pending)
end

local function FillPending(target)
    local pending, left = {}, {}
    local own = BuildStars(target)
    local function Fits(p)
        local add = {}
        for id, want in pairs(p) do
            local tree = A.StarTree(id) or 0
            add[tree] = (add[tree] or 0) + zo_max(0, want - GetNumPointsSpentOnChampionSkill(id))
        end
        for tree, n in pairs(add) do
            if n > GetNumUnspentChampionPoints(tree) then return false end
        end
        return true
    end
    local function Copy()
        local p = {}
        for id, v in pairs(pending) do p[id] = v end
        return p
    end
    local function Try(fn)
        local p = Copy()
        if fn(p) ~= false and Fits(p) then pending = p return true end
        return false
    end
    for _, c in ipairs(target.cp or {}) do
        if c.id ~= 0 and CanChampionSkillTypeBeSlotted(GetChampionSkillType(c.id)) and not OpenWith(c.id, pending) then
            if not Try(function(p) return OwnPath(c.id, p, own) end) then left[#left + 1] = Clean(GetChampionSkillName(c.id)) end
        end
    end
    -- Slottable stars that are not on the bar do nothing, so they come last
    local onBar, first, last = {}, {}, {}
    for _, c in ipairs(target.cp or {}) do if c.id ~= 0 then onBar[c.id] = true end end
    for _, e in ipairs(A.Spent(target) or {}) do
        local idle = not onBar[e.id] and CanChampionSkillTypeBeSlotted(GetChampionSkillType(e.id))
        table.insert(idle and last or first, e)
    end
    for _, e in ipairs(last) do first[#first + 1] = e end
    -- part of a star's points: what is left in its tree once its path is paid
    local function GivePart(e)
        local p = Copy()
        local tree = A.StarTree(e.id) or 0
        if not (OpenWith(e.id, p) or IsChampionSkillRootNode(e.id) or OwnPath(e.id, p, own)) then return end
        local used = 0
        for id, want in pairs(p) do
            if (A.StarTree(id) or 0) == tree and id ~= e.id then
                used = used + zo_max(0, want - GetNumPointsSpentOnChampionSkill(id))
            end
        end
        local room = GetNumUnspentChampionPoints(tree) - used
        local now = GetNumPointsSpentOnChampionSkill(e.id)
        local give = JumpFit(e.id, zo_min(e.p, now + zo_max(0, room)))
        if give > PointsOn(e.id, pending) then
            p[e.id] = give
            if Fits(p) then pending = p end
        end
    end
    for _, e in ipairs(first) do
        local done = PointsOn(e.id, pending) >= e.p or Try(function(p)
            if not OpenWith(e.id, p) and not IsChampionSkillRootNode(e.id) and not OwnPath(e.id, p, own) then
                return false
            end
            p[e.id] = zo_max(PointsOn(e.id, p), e.p)
        end)
        if not done then
            GivePart(e)
            left[#left + 1] = Clean(GetChampionSkillName(e.id))
        end
    end
    return pending, left
end

-- Each tree only as far as its unspent points go: a tree that asks for more buys nothing, and says so.
local function TrimToFree(pending)
    local byTree = {}
    for id, p in pairs(pending) do
        local tree = A.StarTree(id) or 0
        byTree[tree] = byTree[tree] or { add = 0, ids = {} }
        byTree[tree].add = byTree[tree].add + p - GetNumPointsSpentOnChampionSkill(id)
        table.insert(byTree[tree].ids, id)
    end
    for tree, t in pairs(byTree) do
        local free = GetNumUnspentChampionPoints(tree)
        for _, id in ipairs(t.add > free and t.ids or {}) do pending[id] = nil end
        if t.add > free then
            Note(zo_strformat(GetString(SI_FURYSARMORY_NEEDS_UNSPENT_CHAMPION_POINTS_YOU_HAVE),
                zo_strformat("<<1>>", GetChampionDisciplineName(tree)), t.add, free))
        end
    end
end

local function DoChampion()
    local target = I.job.target
    local pending = {}
    if IsChampionSystemUnlocked() and target.cpFill then
        local left
        pending, left = FillPending(target)
        if #left > 0 then
            Note(zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_POINTS_RAN_OUT_NOT_FULLY),
                #left == 1 and (GetString(SI_FURYSARMORY_N1_STAR)) or (zo_strformat(GetString(SI_FURYSARMORY_STARS_2), tostring(#left))),
                    table.concat(left, ", ")))
        end
    elseif IsChampionSystemUnlocked() then
        for _, e in ipairs(A.Spent(target) or {}) do
            if GetNumPointsSpentOnChampionSkill(e.id) < e.p then pending[e.id] = e.p end
        end
        for _, c in ipairs(target.cp or {}) do
            if c.id ~= 0 and CanChampionSkillTypeBeSlotted(GetChampionSkillType(c.id)) and not OpenWith(c.id, pending) then
                OwnPath(c.id, pending, BuildStars(target))
            end
        end
        TrimToFree(pending)
    end
    local changes, missing = {}, {}
    for _, c in ipairs(target.cp or {}) do
        local now = GetSlotBoundId(c.s, HOTBAR_CATEGORY_CHAMPION)
        if now ~= c.id then
            if c.id == 0 or (CanChampionSkillTypeBeSlotted(GetChampionSkillType(c.id)) and OpenWith(c.id, pending)) then
                changes[#changes + 1] = c
            else
                missing[#missing + 1] = Clean(GetChampionSkillName(c.id))
                changes[#changes + 1] = { s = c.s, id = 0 }   -- left empty, named below
            end
        end
    end
    if #missing > 0 then
        Note(zo_strformat(GetString(SI_FURYSARMORY_STARS_MISSING_SLOT_LEFT_EMPTY_2), table.concat(missing, ", ")))
    end
    local bought = next(pending) ~= nil
    if #changes == 0 and not bought then I.Next() return end
    local function Send(withPoints)
        PrepareChampionPurchaseRequest(false)
        if withPoints then
            for id, p in pairs(pending) do AddSkillToChampionPurchaseRequest(id, p) end
        end
        for _, c in ipairs(changes) do
            local slotOk = c.id == 0 or withPoints or A.OwnsStar(c.id)
            AddHotbarSlotToChampionPurchaseRequest(c.s, slotOk and c.id or 0)
        end
        return GetExpectedResultForChampionPurchaseRequest()
    end
    local result = Send(bought)
    if result ~= CHAMPION_PURCHASE_SUCCESS and bought then
        Note(zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_POINTS_NOT_BOUGHT_STARS_YOU_OWN),
            tostring(ResultText("SI_CHAMPIONPURCHASERESULT", result))))
        bought = false
        result = Send(false)
    end
    if result == CHAMPION_PURCHASE_SUCCESS then
        -- The load goes on at once; I.Settled waits for the game's answer (2 s at most)
        local j, moved = I.job, false
        j.cpOpen = true
        local function Go()
            if moved or I.job ~= j then return end
            moved = true
            Unlisten(EVENT_CHAMPION_PURCHASE_RESULT)
            local go = j.cpThen
            j.cpOpen, j.cpThen = nil, nil
            if go then go() end
        end
        Listen(EVENT_CHAMPION_PURCHASE_RESULT, function() Go() end)
        SendChampionPurchaseRequest()
        I.job.did[#I.job.did + 1] = bought and (GetString(SI_FURYSARMORY_CHAMPION_POINTS)) or GetString(SI_FURYSARMORY_CHAMPION_BAR_2)
        Later(Go, 2000)
    else
        Note(zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_BAR_NOT_CHANGED_2), tostring(ResultText("SI_CHAMPIONPURCHASERESULT", result))))
    end
    I.Next()
end

I.DoChampion = DoChampion
