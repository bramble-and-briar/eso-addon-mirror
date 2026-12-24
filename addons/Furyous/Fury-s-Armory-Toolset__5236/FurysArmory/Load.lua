-- Fury's Armory Toolset: loading a variation, one step after the other.
--   1. Skills, morphs and both bars. If any bought skill differs, the game's free respec starts
--      (its short cast), the skills are filled in and saved. Bars alone need no respec.
--   2. Attributes, with the game's attribute respec, only when they differ.
--   3. Champion bar: only stars you already own, so it costs nothing.
--   4. Gear from your bag, a few pieces a second. With Gear storage on, from your open bank or
--      storage chest too, and the last variation's gear goes back in (Storage.lua).
--   Before anything changes, what you had on is kept as "Before last load" (Undo).
--   At the end one chat line says what was loaded and what could not be.
local A = FurysArmory
local EVENTS = A.name .. "Load"
-- 2026.12.15.19: champion bar first (free, instant), then skills, then gear while the game's respec
-- cooldown runs, then attributes once it is over
local STEPS = { "champion", "skills", "gear", "attributes", "role" }
local job
local RESPEC_GAP_MS = 7000    -- the game's respec cooldown: real length unknown. 10 s until .14; 6 s got "on cooldown" (Albert); 7 s from .17.17
local COOLDOWN_TRIES = 3     -- 2026.12.15.21: a respec turned down for cooldown is tried again this many times
local DoSkills

local function Clean(text) return zo_strformat("<<1>>", text or "") end
local function Note(text)
    job.notes[#job.notes + 1] = text
    local step = job.steps[job.step] or "skills"
    job.stepNotes[step] = job.stepNotes[step] or {}
    table.insert(job.stepNotes[step], text)
end

-- A wait the checklist shows on the running step (or, without the checklist, the pop-up).
local function Waiting(title, why, ms)
    job.waitText, job.waitUntil = why, GetGameTimeMilliseconds() + ms
    job.touched = GetFrameTimeSeconds() + ms / 1000   -- a wait it announced is not a hang
    if A.ChecklistShowing and A.ChecklistShowing(job.id) then A.RefreshChecklist(true) else A.WaitShow(title, why, ms) end
end

local function WaitOver()
    if job then job.waitText, job.waitUntil = nil, nil end
    A.WaitHide()
end

-- What the checklist needs to show a running load.
function A.LoadState()
    if not job then return nil end
    return { id = job.id, step = job.steps[job.step], notes = job.stepNotes, waitText = job.waitText, waitUntil = job.waitUntil,
             progress = job.progress, progressAt = job.progressAt }
end

local Next

-- 2026.12.15.47: every timer and every answer a load waits for belongs to that one load. When the
-- load is gone by then (finished, or let go because it hung), the timer does nothing, so it can
-- never push a later load forward. Mine(fn) = fn, but only while the load that asked is running.
local function Touch() if job then job.touched = GetFrameTimeSeconds() end end

local function Mine(fn)
    local j = job
    return function(...)
        if j and job == j then
            Touch()
            fn(...)
        end
    end
end

local function Later(fn, ms)
    local mine = Mine(fn)
    zo_callLater(function() mine() end, ms)   -- a timer hands over its id: never pass that on
end

local function Unlisten(event) EVENT_MANAGER:UnregisterForEvent(EVENTS, event) end
local function Listen(event, fn) EVENT_MANAGER:RegisterForEvent(EVENTS, event, fn) end

-- Respec cooldown measuring (alpha): the time since the last respec that went through.
local function SinceLast()
    local last = A.SV().lastRespecMs
    if not last then return "" end
    local secs = zo_round((GetGameTimeMilliseconds() - last) / 1000)
    -- 2026.12.15.21 (Albert: "off by over 1000 seconds"): only respecs this addon saw are timed,
    -- so an old number says nothing; it shows only when it is recent
    if secs < 0 or secs > 120 then return "" end
    return zo_strformat(GetString(SI_FURYSARMORY_LAST_RESPEC_SECONDS_AGO), secs)
end

-- The game's own words for a result, or its number when it has none.
local function ResultText(prefix, result)
    local text = GetString(prefix, result)
    if text == nil or text == "" then text = zo_strformat(GetString(SI_FURYSARMORY_RESULT_2), tostring(result)) end
    return Clean(text)
end
local function RespecFailText(result) return ResultText("SI_RESPECRESULT", result) end

------------------------------------------------------------------------------
-- Step 1: skills, morphs, bars
------------------------------------------------------------------------------
local function AssignBars(target)
    local missing = {}
    for _, cat in ipairs(A.BARS) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(cat)
        local saved = (target.bars or {})[cat]
        -- 2026.12.15.22 (Albert: "now the WW skill bar gets emptied"): a respec takes every skill
        -- off every bar, so a variation with no werewolf bar of its own gets back the one you had
        if not saved and cat == HOTBAR_CATEGORY_WEREWOLF and job and job.before then
            saved = (job.before.bars or {})[cat]
        end
        for _, e in ipairs(A.BarUsable(cat) and saved or {}) do
            if e.keep then
                -- a slot the armory build holds but this addon can't read (left as it is)
            elseif e.l and job and job.offLine and job.offLine[e.l] then
                -- 2026.12.16.08: a skill of a class line that stays home (named in the notes)
            elseif e.l then
                local skill = A.SkillData(e.l, e.i)
                if skill then
                    hotbar:AssignSkillToSlot(e.s, skill)
                else
                    missing[#missing + 1] = e.n or "?"
                end
            elseif cat ~= HOTBAR_CATEGORY_WEREWOLF and not hotbar:GetSlotData(e.s):IsEmpty() then
                -- 2026.12.15.22 (Albert: "now the WW skill bar gets emptied"): werewolf slots
                -- saved empty are left as they are, never emptied
                hotbar:ClearSlot(e.s)
            end
        end
    end
    return missing
end

-- Buys one saved skill entry (rank or morph as saved). True when it is bought as saved.
local function BuyEntry(e)
    local skill = A.SkillData(e.l, e.i)
    if not skill then return false end
    local alloc = skill:GetPointAllocator()
    if not alloc:IsPurchased() then alloc:Purchase() end
    if not alloc:IsPurchased() then return false end
    if skill:IsCraftedAbility() then return true end
    if skill:IsPassive() then
        while alloc:GetSkillProgressionKey() < (e.k or 0) and alloc:IncreaseRank() do end
        return alloc:GetSkillProgressionKey() >= (e.k or 0)
    end
    if (e.k or 0) ~= MORPH_SLOT_BASE and alloc:GetSkillProgressionKey() ~= e.k then return alloc:Morph(e.k) end
    return true
end

-- 2026.12.15.07 (Albert: "A hotbar ability has not been purchased"): the game won't save a bar
-- with a skill on it that isn't bought. Any such slot is emptied and named, so the rest saves.
local function ClearUnbought()
    local names = {}
    for _, cat in ipairs(A.BARS) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(cat)
        for slot = A.FIRST_SLOT, A.BarUsable(cat) and A.LAST_SLOT or 0 do
            local skill = hotbar:GetSlotData(slot):GetPlayerSkillData()
            if skill and not skill:GetPointAllocator():IsPurchased() then
                local data = skill:GetCurrentProgressionData()
                names[#names + 1] = data and Clean(data:GetName()) or "?"
                hotbar:ClearSlot(slot)
            end
        end
    end
    return names
end

local function Apply()
    SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges()
end

-- 2026.12.15.08 (Albert: Pure Class would not load from a subclassed build): the variation's
-- class skill lines are put back first (the same swap the Skills window offers in a respec), so
-- their skills can be bought. Lines you never trained can't be used and are named.
local function ClassLines()
    local list = {}
    local typeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if not typeData then return list end
    for _, line in typeData:SkillLineIterator() do
        if line.IsClassSkillLine and line:IsClassSkillLine() then list[#list + 1] = line end
    end
    return list
end

local function SetClassLines(want)
    if not next(want) then return end
    local missing = {}
    -- out first, so there is room for the lines that come in
    for _, line in ipairs(ClassLines()) do
        if line:IsActive() and not want[line:GetId()] and line.CanDeactivateForRespec and line:CanDeactivateForRespec() then
            line:DeactivateForRespec(true)
        end
    end
    for id in pairs(want) do
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
        if line and not line:IsActive() then
            if line.CanActivateForRespec and line:CanActivateForRespec() then
                line:ActivateForRespec(true)
            end
            if not line:IsActive() then missing[#missing + 1] = Clean(line:GetName()) end
        end
    end
    if #missing > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_CLASS_SKILL_LINES_NOT_AVAILABLE_TRAIN_THEM), table.concat(missing, ", "))) end
end

-- Which class lines a variation needs. A full variation saved them; one made from an armory build
-- only knows its bar skills: the lines those come from, plus your other lines as far as room goes.
local function WantedLines(target)
    local want = {}
    -- 2026.12.16.02: a build from ESO-Hub or another character may name class lines you can't
    -- switch to: only the usable ones count, and your own lines fill the rest
    -- 2026.12.16.08: the game's subclassing rules (one of your own lines, one per other class)
    -- and the lines picked in the pop-up (Lines.lua)
    if target.hub or target.anyBase then
        return A.LineWant(target, job and job.linePicks)
    end
    if not target.partial then
        for _, id in ipairs(target.lines or {}) do want[id] = true end
        return want
    end
    local active, count = {}, 0
    for _, line in ipairs(ClassLines()) do
        if line:IsActive() then active[#active + 1] = line:GetId() end
    end
    for _, e in ipairs(A.Skills(target)) do
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
        if line and line.IsClassSkillLine and line:IsClassSkillLine() and not want[e.l] then
            want[e.l], count = true, count + 1
        end
    end
    for _, id in ipairs(active) do
        if count < #active and not want[id] then want[id], count = true, count + 1 end
    end
    return want
end

-- Runs once the game's respec has started: everything is cleared and bought again as saved.
local function FillSkills()
    if not job or job.wait ~= "fill" then return end
    job.wait = "skillResult"
    local target = job.target
    local short = {}
    -- everything is cleared first, so the points are free to buy the saved skills
    SKILL_POINT_ALLOCATION_MANAGER:ClearPointsOnAllSkillLines()
    local want = WantedLines(target)
    SetClassLines(want)
    -- 2026.12.16.08: skills of class lines that stay home are left off and named once
    local offNames, offLines, offSeen = {}, {}, {}
    job.offLine = {}
    local function LeftHome(e)
        if not (target.hub or target.anyBase) then return false end
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
        if not (line and line.IsClassSkillLine and line:IsClassSkillLine()) or want[e.l] then return false end
        job.offLine[e.l] = true
        local label = A.SkillLabel(e)
        offNames[label] = true
        local name = Clean(line:GetName())
        if not offSeen[name] then offSeen[name] = true offLines[#offLines + 1] = name end
        return true
    end
    -- the variation's skills, with their morphs
    for _, e in ipairs(A.Skills(target)) do
        if not LeftHome(e) and not BuyEntry(e) then short[#short + 1] = A.SkillLabel(e) end
    end
    if #offLines > 0 then
        local n = 0
        for _ in pairs(offNames) do n = n + 1 end
        table.sort(offLines)
        Note(zo_strformat(GetString(SI_FURYSARMORY_LEFT_OFF_WITH), table.concat(offLines, ", "), n == 1 and (GetString(SI_FURYSARMORY_N1_SKILL)) or (zo_strformat(GetString(SI_FURYSARMORY_SKILLS_4), tostring(n)))))
    end
    -- 2026.12.17.16 (Albert, I3): a respec gives exactly the variation's skills; skills you had
    -- before are no longer bought back after them ("bought ahead stay bought" is gone; a load
    -- with nothing new to buy still swaps bars only and leaves them as they are). Only a
    -- variation made from an armory build, which knows just its bar skills, still gets your
    -- other skills back (passives first) as far as the points go.
    if target.partial then
        local live, mine = job.before or A.Capture(), {}
        for _, e in ipairs(A.Skills(target)) do mine[e.l .. ":" .. e.i] = true end
        local rest = {}
        for _, e in ipairs(A.Skills(live)) do
            local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
            if not mine[e.l .. ":" .. e.i] and line and line:IsActive() then rest[#rest + 1] = e end
        end
        table.sort(rest, function(a, b) return (a.p and 0 or 1) < (b.p and 0 or 1) end)   -- passives first
        local lost = {}
        for _, e in ipairs(rest) do
            if not BuyEntry(e) then lost[#lost + 1] = A.SkillLabel(e) end
        end
        if #lost > 0 then
            Note(zo_strformat(GetString(SI_FURYSARMORY_YOU_HAD_BEFORE_DIDN_T_FIT),
                #lost == 1 and (GetString(SI_FURYSARMORY_N1_SKILL)) or (zo_strformat(GetString(SI_FURYSARMORY_SKILLS_4), tostring(#lost))), table.concat(lost, ", ")))
        end
    end
    local barMissing = AssignBars(target)
    for _, n in ipairs(barMissing) do if not offNames[n] then short[#short + 1] = n end end
    local emptied = ClearUnbought()
    -- named only if they still can't be bought after the second pass (class mastery passives
    -- can only be bought once the pure class lines are saved)
    job.unbought = short
    job.emptied = emptied

    -- 2026.12.15.07 (Albert: "the addon should do that when respecing"): saved right away, no
    -- Confirm in the Skills window. Only a respec that costs gold asks first, with the price.
    local mode = SKILLS_AND_ACTION_BAR_MANAGER:GetSkillPointAllocationMode()
    local cost = 0
    if SKILLS_AND_ACTION_BAR_MANAGER:DoPendingChangesIncurCost() then cost = GetSkillRespecCost(mode) end
    if cost > 0 then
        job.short = true
        local mine = job   -- 2026.12.21.48: an answer that comes after this load was let go does nothing
        A.Theme.Confirm(GetString(SI_FURYSARMORY_SKILL_RESPEC), zo_strformat(GetString(SI_FURYSARMORY_THIS_RESPEC_COSTS_GOLD_PAY_IT), LibFury.Num(cost)), GetString(SI_FURYSARMORY_PAY), function() if job == mine then Apply() end end, function()
            if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
        end)
    else
        Apply()
    end
end

-- 2026.12.15.09 (Albert: "you have to buy the Class mastery points after all the classes have
-- been changed to pure"): after the respec is saved, whatever the variation still lacks is bought
-- the normal way (the Skills window's own purchase, saved at once, no respec), then the bars again.
local function SecondPass()
    if not job then return end
    local failed = {}
    if (job.unbought and #job.unbought > 0) or (job.emptied and #job.emptied > 0) then
        local have = {}
        for _, e in ipairs(A.Capture().skills) do have[e.l .. ":" .. e.i] = e.k or 0 end
        for _, e in ipairs(A.Skills(job.target)) do
            local now = have[e.l .. ":" .. e.i]
            if (now == nil or now ~= (e.k or 0)) and not (job.offLine and job.offLine[e.l]) then
                if not BuyEntry(e) then failed[#failed + 1] = A.SkillLabel(e) end
            end
        end
        local barMissing = AssignBars(job.target)
        for _, n in ipairs(barMissing) do failed[#failed + 1] = n end
        if SKILLS_AND_ACTION_BAR_MANAGER:HasAnyPendingChanges() then Apply() end
        if #failed > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_COULD_NOT_BE_BOUGHT_2), table.concat(failed, ", "))) end
    end
    job.unbought, job.emptied = nil, nil
    Later(Next, 300)
end

local function OnSkillRespecStart()
    Unlisten(EVENT_START_SKILL_RESPEC)
    if not job or job.wait ~= "start" then return end
    job.wait = "fill"
    -- the game sets its respec mode and opens the Skills window first
    Later(FillSkills, 300)
end

local function OnSkillRespecResult(_, result)
    if not job or (job.wait ~= "start" and job.wait ~= "fill" and job.wait ~= "skillResult") then return end
    Unlisten(EVENT_START_SKILL_RESPEC)
    Unlisten(EVENT_SKILL_RESPEC_RESULT)
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        job.wait = nil
        job.did[#job.did + 1] = "skills"
        Later(function()
            if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
            -- 2026.12.17.07 (Albert: "tighten up all the waits"): the settle wait only when the
            -- second pass has something to buy
            if (job.unbought and #job.unbought > 0) or (job.emptied and #job.emptied > 0) then
                Later(SecondPass, 1000)
            else
                SecondPass()
            end
        end, 300)
    elseif result == RESPEC_RESULT_ON_COOLDOWN_SKILLS and (job.skillTries or 0) < COOLDOWN_TRIES then
        -- 2026.12.15.21 (Albert: armory load, then this was refused with no countdown): the game's
        -- cooldown wasn't over (an armory load counts as a respec), so wait it out and try again
        job.wait = nil
        job.skillTries = (job.skillTries or 0) + 1
        if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT), GetString(SI_FURYSARMORY_THE_GAME_S_RESPEC_COOLDOWN_ISN), RESPEC_GAP_MS)
        Later(function()
            if job then
                job.skillWaited = true
                DoSkills()
            end
        end, RESPEC_GAP_MS)
    else
        job.wait = nil
        Note(zo_strformat(GetString(SI_FURYSARMORY_SKILLS_NOT_CHANGED_2), tostring(RespecFailText(result)), tostring(SinceLast())))
        -- the bars still get every skill you have bought (2026.12.15.21)
        AssignBars(job.target)
        local unbought = ClearUnbought()
        if #unbought > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_LEFT_OFF_YOUR_BARS_NOT_BOUGHT_2), table.concat(unbought, ", "))) end
        Later(Next, 500)
    end
end

-- The Skills window was closed while the filled-in skills waited for Confirm.
local function WatchSkillsScene()
    if A.skillsWatch then return end
    A.skillsWatch = true
    local scene = SCENE_MANAGER:GetScene("skills")
    if not scene then return end
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDDEN and job and job.wait == "skillResult" and job.short then
            job.wait = nil
            Unlisten(EVENT_SKILL_RESPEC_RESULT)
            Note(GetString(SI_FURYSARMORY_SKILLS_NOT_CHANGED_THE_SKILLS_WINDOW))
            Next()
        end
    end)
end


-- ms left of the respec cooldown (0 when none)
local function CooldownLeft()
    local last = A.SV().lastRespecMs
    if not last then return 0 end
    local since = GetGameTimeMilliseconds() - last
    if since < 0 then return 0 end   -- the game was restarted since: its clock began again
    return zo_max(0, RESPEC_GAP_MS - since)
end

DoSkills = function()
    local target, live = job.target, A.Capture()
    local needRespec = A.NeedsRespec(target, live)
    if target.partial and needRespec and not job.partialNoted then
        job.partialNoted = true
        job.notes[#job.notes + 1] = GetString(SI_FURYSARMORY_MADE_FROM_AN_ARMORY_BUILD_YOUR)
    end
    -- 2026.12.17.07: the game's respec cooldown is still running (an armory load or an earlier
    -- respec): gear that comes later goes on now, while the game makes us wait
    if needRespec and CooldownLeft() > 1000 and not job.gearFirst then
        job.gearFirst = true
        for i = job.step + 1, #job.steps do
            if job.steps[i] == "gear" then
                table.remove(job.steps, i)
                table.insert(job.steps, job.step, "gear")
                job.step = job.step - 1
                Next()
                return
            end
        end
    end
    -- 2026.12.17.13 (Albert: "loading the skills and bars while waiting to commit them until the
    -- timer is done"): the respec's own cast runs during the last part of the wait, so the skills
    -- are filled in and sent as the wait ends. (The game can't be asked how long its cooldown has
    -- left; this is our 10 s count. A refusal still waits and tries again by itself.)
    local early = zo_max(0, CooldownLeft() - RESPEC_CAST_TIME_MS)
    if needRespec and not job.skillWaited and early > 0 then
        -- 2026.12.15.17 (Albert: "you need to put a cooldown check between build swaps")
        job.skillWaited = true
        local wait = early
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT), GetString(SI_FURYSARMORY_YOUR_LAST_BUILD_CHANGE_WAS_A), wait)
        Later(function() if job then DoSkills() end end, wait)
        return
    end
    if needRespec then
        WatchSkillsScene()
        job.wait = "start"
        Listen(EVENT_START_SKILL_RESPEC, OnSkillRespecStart)
        Listen(EVENT_SKILL_RESPEC_RESULT, OnSkillRespecResult)
        StartSkillRespecFromUI()
        -- if the respec never starts (no answer at all), go on without it
        Later(function()
            if job and job.wait == "start" then
                Unlisten(EVENT_START_SKILL_RESPEC)
                Unlisten(EVENT_SKILL_RESPEC_RESULT)
                job.wait = nil
                Note(zo_strformat(GetString(SI_FURYSARMORY_SKILLS_NOT_CHANGED_THE_RESPEC_DID_NOT), tostring(SinceLast())))
                Next()
            end
        end, 15000)
    elseif not A.BarsMatch(target, live) then
        -- bars alone: the game saves each slot as it changes, no respec
        local missing = AssignBars(target)
        if #missing > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_NOT_ON_YOUR_BARS_SKILL_NOT_FOUND), table.concat(missing, ", "))) end
        job.did[#job.did + 1] = "bars"
        Later(Next, 200)
    else
        Next()
    end
end

------------------------------------------------------------------------------
-- Step 2: attributes
------------------------------------------------------------------------------
local function Deltas(target)
    local d, any = {}, false
    for i, attr in ipairs(A.ATTRS) do
        d[i] = ((target.attr or {})[i] or 0) - GetAttributeSpentPoints(attr)
        if d[i] ~= 0 then any = true end
    end
    return d, any
end

-- 2026.12.15.12 (Albert: "Discard changes" pop-up after loading Healer): when an attribute respec
-- doesn't go through, the Character window stayed in respec mode, so closing it asked to discard.
-- It is put back to normal first, the way the game does it after a respec that worked.
local function EndAttributeRespec()
    -- 2026.12.23.01 (full review A8): the Character window makes its attribute rows the first
    -- time it shows. Never shown this session, it is still in its normal mode and there is
    -- nothing to put back; touching it then threw a Lua error and left the load stuck.
    if not STATS.initialized then return end
    STATS.resetAddedPoints = true
    STATS:SetAttributePointAllocationMode(ATTRIBUTE_POINT_ALLOCATION_MODE_PURCHASE_ONLY)
    STATS:UpdateSpendablePoints()
    if SCENE_MANAGER:IsShowing("stats") then SCENE_MANAGER:Hide("stats") end
end

local DoAttributes

local function OnAttributeRespecStart(_, _, paymentType)
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    if not job or job.wait ~= "attrStart" then return end
    job.wait = "attrResult"
    Later(function()
        local d = Deltas(job.target)
        local mine = job   -- 2026.12.21.48: an answer that comes after this load was let go does nothing
        local function Send() if job == mine then SendAttributePointAllocationRequest(paymentType, d[1], d[2], d[3]) end end
        local cost = GetAttributeRespecGoldCost()
        if paymentType == RESPEC_PAYMENT_TYPE_GOLD and cost > 0 then
            A.Theme.Confirm(GetString(SI_FURYSARMORY_CHANGE_ATTRIBUTES), zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_ASKS_GOLD_TO_MOVE), LibFury.Num(cost)),
                GetString(SI_FURYSARMORY_PAY), Send, function()
                    if job ~= mine then return end
                    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
                    job.wait = nil
                    Note(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_YOU_KEPT_YOUR))
                    EndAttributeRespec()
                    Next()
                end)
        else
            Send()
        end
    end, 300)
end

local function OnAttributeRespecResult(_, result)
    if not job or (job.wait ~= "attrStart" and job.wait ~= "attrResult") then return end
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
    job.wait = nil
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        job.did[#job.did + 1] = "attributes"
    elseif (job.attrTries or 0) < (result == RESPEC_RESULT_ON_COOLDOWN_ATTRIBUTES and COOLDOWN_TRIES or 1) then
        -- again after a wait: a cooldown refusal up to three times, anything else once
        job.attrTries = (job.attrTries or 0) + 1
        EndAttributeRespec()
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT), zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_TURNED_DOWN_THE_ATTRIBUTE_CHANGE), tostring(RespecFailText(result))), RESPEC_GAP_MS)
        Later(function() if job then DoAttributes() end end, RESPEC_GAP_MS)
        return
    else
        Note(zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_2), tostring(RespecFailText(result)), tostring(SinceLast())))
    end
    Later(function()
        EndAttributeRespec()
        Next()
    end, 300)
end


DoAttributes = function()
    local target = job.target
    local d, any = Deltas(target)
    if not any then Next() return end
    -- 2026.12.17.12 (Albert: "I think there is only a pause between changes and none when
    -- spending"): when it only adds unspent points, they are simply spent (the game's own
    -- PurchaseAttributes, like the Character window's Confirm): no respec, so no cooldown wait
    if d[1] >= 0 and d[2] >= 0 and d[3] >= 0 and d[1] + d[2] + d[3] <= GetAttributeUnspentPoints() then
        PurchaseAttributes(d[1], d[2], d[3])
        job.did[#job.did + 1] = "attributes"
        Later(Next, 200)
        return
    end
    -- 2026.12.15.13: right after the skill respec the game refuses an attribute respec for a few
    -- seconds, so the load waits out the gap first
    local wait = CooldownLeft()
    if wait > 0 and not job.attrWaited then
        job.attrWaited = true
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT), GetString(SI_FURYSARMORY_ATTRIBUTES_COME_NEXT_THE_GAME_ALLOWS), wait)
        Later(function() if job then DoAttributes() end end, wait)
        return
    end
    local want = 0
    for i = 1, 3 do want = want + ((target.attr or {})[i] or 0) end
    local have = GetAttributeUnspentPoints()
    for _, attr in ipairs(A.ATTRS) do have = have + GetAttributeSpentPoints(attr) end
    if want > have then
        Note(zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_THIS_VARIATION_HAS), want, have))
        Next()
        return
    end
    job.wait = "attrStart"
    Listen(EVENT_START_ATTRIBUTE_RESPEC, OnAttributeRespecStart)
    Listen(EVENT_ATTRIBUTE_RESPEC_RESULT, OnAttributeRespecResult)
    StartAttributeRespecFromUI()
    Later(function()
        if job and job.wait == "attrStart" then
            Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
            Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
            job.wait = nil
            Note(zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_THE_RESPEC_DID_NOT), tostring(SinceLast())))
            EndAttributeRespec()
            Next()
        end
    end, 15000)
end

------------------------------------------------------------------------------
-- Step 3: champion bar (stars you own only: swapping them is free)
------------------------------------------------------------------------------
function A.OwnsStar(id)
    return CanChampionSkillTypeBeSlotted(GetChampionSkillType(id))
       and WouldChampionSkillNodeBeUnlocked(id, GetNumPointsSpentOnChampionSkill(id))
end

-- Champion points (2026.12.15.27, Albert's idea): a load spends unspent points on what the
-- variation needs, for free: every point it had spent (saved star by star since this version),
-- then any bar star still locked plus the stars on the path that open it. Points are never taken
-- off (that costs gold); a tree without enough unspent points is left as it is, with a note.
local function UnlockPoints(id)
    for p = 1, GetChampionSkillMaxPoints(id) do
        if WouldChampionSkillNodeBeUnlocked(id, p) then return p end
    end
    return GetChampionSkillMaxPoints(id)
end

local function PointsOn(id, pending) return pending[id] or GetNumPointsSpentOnChampionSkill(id) end
local function OpenWith(id, pending) return WouldChampionSkillNodeBeUnlocked(id, PointsOn(id, pending)) end

-- The stars from an open (or root) star to this one, each brought to the points that open it.
-- 2026.12.16.11 (Albert: a build saved on the same character came up short after an armory clear):
-- with `only` (a set of star ids) the path may use only those stars, so a build opens its stars
-- through its own stars. The shortest path could go through stars the build doesn't have, and
-- the points spent there were missing at the end of the tree.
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

-- 2026.12.16.01 (EH5, ESO-Hub imports): when the points don't reach, the slotted stars and their
-- paths go in first, then the other stars in the build's order until each tree's unspent points
-- run out (the last one may get part of its points). Returns pending and the stars left out.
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
    -- 2026.12.16.05 (Albert: "I don't want them to be bought if someone doesn't have the cp"):
    -- slottable stars that are not on the bar do nothing, so they come last
    local onBar, first, last = {}, {}, {}
    for _, c in ipairs(target.cp or {}) do if c.id ~= 0 then onBar[c.id] = true end end
    for _, e in ipairs(A.Spent(target) or {}) do
        local idle = not onBar[e.id] and CanChampionSkillTypeBeSlotted(GetChampionSkillType(e.id))
        table.insert(idle and last or first, e)
    end
    for _, e in ipairs(last) do first[#first + 1] = e end
    for _, e in ipairs(first) do
        if PointsOn(e.id, pending) < e.p then
            local done = Try(function(p)
                if not OpenWith(e.id, p) and not IsChampionSkillRootNode(e.id) and not OwnPath(e.id, p, own) then return false end
                p[e.id] = zo_max(PointsOn(e.id, p), e.p)
            end)
            if not done then
                -- part of its points: what is left in its tree once its path is paid
                local p = Copy()
                local tree = A.StarTree(e.id) or 0
                if OpenWith(e.id, p) or IsChampionSkillRootNode(e.id) or OwnPath(e.id, p, own) then
                    local used = 0
                    for id, want in pairs(p) do
                        if (A.StarTree(id) or 0) == tree and id ~= e.id then used = used + zo_max(0, want - GetNumPointsSpentOnChampionSkill(id)) end
                    end
                    local room = GetNumUnspentChampionPoints(tree) - used
                    local now = GetNumPointsSpentOnChampionSkill(e.id)
                    local give = JumpFit(e.id, zo_min(e.p, now + zo_max(0, room)))
                    if give > PointsOn(e.id, pending) then
                        p[e.id] = give
                        if Fits(p) then pending = p end
                    end
                end
                left[#left + 1] = Clean(GetChampionSkillName(e.id))
            end
        end
    end
    return pending, left
end

local function DoChampion()
    local target = job.target
    local pending = {}
    if IsChampionSystemUnlocked() and target.cpFill then
        local left
        pending, left = FillPending(target)
        if #left > 0 then
            Note(zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_POINTS_RAN_OUT_NOT_FULLY),
                #left == 1 and (GetString(SI_FURYSARMORY_N1_STAR)) or (zo_strformat(GetString(SI_FURYSARMORY_STARS_2), tostring(#left))), table.concat(left, ", ")))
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
        -- each tree only as far as its unspent points go
        local byTree = {}
        for id, p in pairs(pending) do
            local tree = A.StarTree(id) or 0
            byTree[tree] = byTree[tree] or { add = 0, ids = {} }
            byTree[tree].add = byTree[tree].add + p - GetNumPointsSpentOnChampionSkill(id)
            table.insert(byTree[tree].ids, id)
        end
        for tree, t in pairs(byTree) do
            local free = GetNumUnspentChampionPoints(tree)
            if t.add > free then
                for _, id in ipairs(t.ids) do pending[id] = nil end
                Note(zo_strformat(GetString(SI_FURYSARMORY_NEEDS_UNSPENT_CHAMPION_POINTS_YOU_HAVE),
                    zo_strformat("<<1>>", GetChampionDisciplineName(tree)), t.add, free))
            end
        end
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
    if #missing > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_STARS_MISSING_SLOT_LEFT_EMPTY_2), table.concat(missing, ", "))) end
    local bought = next(pending) ~= nil
    if #changes == 0 and not bought then Next() return end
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
        Note(zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_POINTS_NOT_BOUGHT_STARS_YOU_OWN), tostring(ResultText("SI_CHAMPIONPURCHASERESULT", result))))
        bought = false
        result = Send(false)
    end
    if result == CHAMPION_PURCHASE_SUCCESS then
        -- 2026.12.17.07: on to the next step as soon as the game answers (2 s at most)
        local j, moved = job, false
        local function Go()
            if moved or job ~= j then return end
            moved = true
            Unlisten(EVENT_CHAMPION_PURCHASE_RESULT)
            Next()
        end
        Listen(EVENT_CHAMPION_PURCHASE_RESULT, function() Go() end)
        SendChampionPurchaseRequest()
        job.did[#job.did + 1] = bought and (GetString(SI_FURYSARMORY_CHAMPION_POINTS)) or GetString(SI_FURYSARMORY_CHAMPION_BAR_2)
        Later(Go, 2000)
    else
        Note(zo_strformat(GetString(SI_FURYSARMORY_CHAMPION_BAR_NOT_CHANGED_2), tostring(ResultText("SI_CHAMPIONPURCHASERESULT", result))))
        Next()
    end
end

------------------------------------------------------------------------------
-- Step 4: gear. From your bag, and with Gear storage on (2026.12.15.35) from the open bank or
-- storage chest too: out of the bank first, then on, then the last variation's gear goes back in.
------------------------------------------------------------------------------
local function Pieces(n) return n == 1 and (GetString(SI_FURYSARMORY_N1_PIECE)) or (zo_strformat(GetString(SI_FURYSARMORY_PIECES_5), tostring(n))) end
local function ItemName(link) return Clean(GetItemLinkName(link)) end

-- 2026.12.17.10 (Albert: "adding gear seems to take MUCH longer than other addons"; .11: "why
-- does the wizard's wardrobe swaps seem to be almost instant?"): one piece is sent each frame,
-- without waiting for the game to answer (the way the fast gear addons do it), then the load
-- waits until every piece shows as worn (1.5 s at most). Anything the game dropped is picked up
-- by the second pass.
local LOOK_MS, EQUIP_MAX_MS = 50, 1500
local function EquipEach(moves, onDone)
    local at, j = 0, job
    local name = A.name .. "Equip"
    local function AllWorn()
        for _, m in ipairs(moves) do
            local worn = GetItemUniqueId(BAG_WORN, m.e)
            if not (worn and Id64ToString(worn) == m.u) then return false end
        end
        return true
    end
    local waited = 0
    local function Look()
        if job ~= j then return end
        if AllWorn() or waited >= EQUIP_MAX_MS then onDone() return end
        waited = waited + LOOK_MS
        zo_callLater(Look, LOOK_MS)
    end
    EVENT_MANAGER:RegisterForUpdate(name, 0, function()
        if job ~= j then EVENT_MANAGER:UnregisterForUpdate(name) return end
        at = at + 1
        local m = moves[at]
        if not m then
            EVENT_MANAGER:UnregisterForUpdate(name)
            Look()
            return
        end
        local id = GetItemUniqueId(BAG_BACKPACK, m.bag)
        if id and Id64ToString(id) == m.u then RequestEquipItem(BAG_BACKPACK, m.bag, BAG_WORN, m.e) end
    end)
end

-- 2026.12.15.16 (Albert: "is it because it just took it off the last build?" Yes): a piece you
-- wear in another slot (the sword on your front bar that Healer wants on the back bar) is not in
-- the bag yet. It goes to the bag when the new piece takes its slot, so a second pass a moment
-- later picks it up from there.
local function GearPass(second)
    local moves, later = {}, 0
    for _, p in ipairs(A.GearPlan(job.target)) do
        if p.src == "bag" then
            moves[#moves + 1] = { bag = p.item.slot, e = p.g.e, u = p.item.u }
        elseif p.src == "later" and not second then
            later = later + 1
        end
    end
    return moves, later
end

local function Progress(at, count)
    job.progress, job.progressAt = zo_strformat(GetString(SI_FURYSARMORY_OF_4), tostring(at), tostring(count)), at / count
end

-- The gear step is over: say what is still missing and where it is, and remember what waits for
-- the bank (the pieces still to come out, the pieces still to go back in).
local function SettleGear(backLeft)
    job.progress, job.progressAt = nil, nil
    local storage = A.StorageOn()
    local inBank, stuck, missing, elsewhere, near, chest = {}, {}, {}, {}, {}, {}
    for _, p in ipairs(A.GearPlan(job.target)) do
        local name = ItemName(p.g.link)
        if p.src == "bank" then inBank[#inBank + 1] = name
        elseif p.src == "chest" then
            chest[p.item.where] = chest[p.item.where] or {}
            table.insert(chest[p.item.where], name)
        elseif p.src == "open" then stuck[#stuck + 1] = name
        elseif p.src == "later" then elsewhere[#elsewhere + 1] = name
        elseif p.src == "missing" then missing[#missing + 1] = name
        elseif p.near then near[#near + 1] = name end
    end
    -- what still goes back: taken-off pieces in your bag while no bank is open
    local bankOpen = #A.OpenBags() > 0
    local wait, waitCount = {}, 0
    if storage and A.Storage().putBack and (job.id or job.wear) then
        if not bankOpen then
            for _, m in ipairs(A.BackMoves(job.back, job.target, job.id)) do
                wait[m.u], waitCount = job.back[m.u], waitCount + 1
            end
        end
    end
    local waiting = #inBank + #missing + #stuck
    for _ in pairs(chest) do waiting = waiting + 1 end
    if #inBank > 0 then
        Note(((#inBank == 1) and zo_strformat(GetString(SI_FURYSARMORY_1_PIECE_IS_IN_YOUR_BANK_OPEN), table.concat(inBank, ", "), A.Storage().putBack and (GetString(SI_FURYSARMORY_AND_PUT_THE_GEAR_YOU_TAKE)) or "") or zo_strformat(GetString(SI_FURYSARMORY_IN_YOUR_BANK_OPEN_YOUR_BANK_A), (zo_strformat(GetString(SI_FURYSARMORY_PIECES_ARE_2), tostring(#inBank))), table.concat(inBank, ", "), A.Storage().putBack and (GetString(SI_FURYSARMORY_AND_PUT_THE_GEAR_YOU_TAKE)) or "")))
    end
    for where, names in pairs(chest) do
        Note(((#names == 1) and zo_strformat(GetString(SI_FURYSARMORY_IN_OPEN_THAT_CHEST_AND_FURYS_ARMORY), where, table.concat(names, ", ")) or zo_strformat(GetString(SI_FURYSARMORY_IN_OPEN_THAT_CHEST_AND_FURYS_ARMORY_2), where, table.concat(names, ", "))))
    end
    if #stuck > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_STAYED_IN_THE_BANK_IS_YOUR_BAG), table.concat(stuck, ", "))) end
    if #missing > 0 then
        if storage then
            Note(((#missing == 1) and zo_strformat(GetString(SI_FURYSARMORY_NOT_FOUND_IN_YOUR_BAG_OR_BANK_2), table.concat(missing, ", ")) or zo_strformat(GetString(SI_FURYSARMORY_NOT_FOUND_IN_YOUR_BAG_OR_BANK_3), table.concat(missing, ", "))))
        else
            Note(zo_strformat(GetString(SI_FURYSARMORY_GEAR_NOT_IN_YOUR_BAG_2), table.concat(missing, ", ")))
        end
    end
    if #elsewhere > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_WORN_IN_ANOTHER_SLOT_THAT_DIDNT_COME), table.concat(elsewhere, ", "))) end
    if #near > 0 then Note(zo_strformat(GetString(SI_FURYSARMORY_NO_EXACT_COPY_FOUND_SO_A_NEAR), table.concat(near, ", "))) end
    if backLeft and #backLeft > 0 then Note(GetString(SI_FURYSARMORY_STAYED_IN_YOUR_BAG_BANK_FULL) .. table.concat(backLeft, ", ") .. ".") end
    if waitCount > 0 and #inBank == 0 then
        -- only said, never a lit step: nothing is wrong
        job.notes[#job.notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_YOU_TOOK_OFF_CAN_GO_BACK), Pieces(waitCount))
    end
    local c = A.Char()
    if storage and (job.id or job.wear) and (waiting > 0 or waitCount > 0) then
        -- old pieces still worn (their replacement waits in the bank) go back once they come off
        if A.Storage().putBack and waiting > 0 then
            for _, e in ipairs(A.GEAR) do
                local id = GetItemUniqueId(BAG_WORN, e)
                local u = id and Id64ToString(id)
                if u and job.back[u] then wait[u] = job.back[u] end
            end
        end
        if job.wear then
            c.pending = { gear = job.wear.gear, name = job.wear.name, back = wait }
        else
            c.pending = { id = job.id, back = wait }
        end
    else
        c.pending = nil
    end
    A.RememberOpenChest()
    WaitOver()
    Next()
end

local DoGear

-- Is the load that started a run of bank moves still the one running?
local function Alive()
    local j = job
    return function() return j ~= nil and job == j end
end

-- A run of bank moves stopped early: say why, once.
local function Stopped(stopped)
    if stopped == "closed" then
        Note(GetString(SI_FURYSARMORY_THE_BANK_WAS_CLOSED_BEFORE_THE))
    elseif stopped == "slow" then
        Note(GetString(SI_FURYSARMORY_THE_BANK_DID_NOT_ANSWER_IN))
    end
end

-- How many pieces of the gear are still in the open bank or chest?
local function OpenLeft()
    local n = 0
    for _, p in ipairs(A.GearPlan(job.target)) do
        if p.src == "open" then n = n + 1 end
    end
    return n
end

-- Last: the gear of the variation you left goes back into the open bank or chest.
local function PutBack()
    if not job then return end
    local moves = {}
    if A.StorageOn() and A.Storage().putBack and #A.OpenBags() > 0 then
        moves = A.BackMoves(job.back, job.target, job.id)
    end
    if #moves == 0 then SettleGear(job.backLeft) return end
    job.did[#job.did + 1] = GetString(SI_FURYSARMORY_GEAR_PUT_BACK)
    Progress(0, #moves)
    Waiting(GetString(SI_FURYSARMORY_PUTTING_GEAR_BACK), zo_strformat(GetString(SI_FURYSARMORY_PUTTING_BACK_THE_LAST_VARIATION_USED), Pieces(#moves)), A.MoveTime(#moves))
    A.RunMoves(moves, A.DepositSlot, Mine(function(at) Progress(at, #moves) end), Mine(function(stopped)
        Stopped(stopped)
        Later(function()
            local left = {}
            for _, m in ipairs(moves) do
                local id = GetItemUniqueId(m.bag, m.slot)
                if id and Id64ToString(id) == m.u then left[#left + 1] = m.name end
            end
            -- 2026.12.15.47: a full bag kept some pieces in the bank; the put back made room
            if not stopped and not job.tookAgain and OpenLeft() > 0 and A.BagSlot() then
                job.tookAgain, job.backLeft = true, left
                DoGear()
                return
            end
            SettleGear(left)
        end, 800)
    end), Alive())
end

-- Second: what is in your bag goes on.
local function EquipGear()
    if not job then return end
    job.progress, job.progressAt = nil, nil
    local moves, later = GearPass(false)
    local function Second()
        if not job then return end
        local moves2 = GearPass(true)
        if #moves2 == 0 then PutBack() return end
        Waiting(GetString(SI_FURYSARMORY_CHANGING_GEAR), ((#moves2 == 1) and zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_MORE_GOES_ON), Pieces(#moves2)) or zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_MORE_GO_ON), Pieces(#moves2))), #moves2 * 150 + 400)
        EquipEach(moves2, Mine(function() Later(PutBack, 100) end))
    end
    if #moves == 0 then
        if later > 0 then Second() else PutBack() end
        return
    end
    job.did[#job.did + 1] = "gear"
    Waiting(GetString(SI_FURYSARMORY_CHANGING_GEAR), ((#moves + later == 1) and zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_GOES_ON_THE_GAME), Pieces(#moves + later)) or zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_GO_ON_THE_GAME), Pieces(#moves + later))), (#moves + later) * 150 + 500)
    EquipEach(moves, Mine(function()
        -- the pieces that came off are in the bag as soon as the new ones are worn
        Later(Second, 100)   -- picks up pieces worn elsewhere and any the game dropped
    end))
end

-- First: out of the open bank or chest.
DoGear = function()
    local take = {}
    for _, p in ipairs(A.GearPlan(job.target)) do
        if p.src == "open" then take[#take + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u } end
    end
    if #take == 0 then EquipGear() return end
    job.did[#job.did + 1] = GetString(SI_FURYSARMORY_GEAR_FROM_THE_BANK)
    Progress(0, #take)
    Waiting(GetString(SI_FURYSARMORY_GEAR_FROM_THE_BANK_2), ((#take == 1) and zo_strformat(GetString(SI_FURYSARMORY_TAKING_OUT_OF_THE_BANK_THEN_IT), Pieces(#take)) or zo_strformat(GetString(SI_FURYSARMORY_TAKING_OUT_OF_THE_BANK_THEN_THEY), Pieces(#take))), A.MoveTime(#take))
    A.RunMoves(take, A.BagSlot, Mine(function(at) Progress(at, #take) end), Mine(function(stopped)
        Stopped(stopped)
        Later(EquipGear, 200)   -- 2026.12.17.10: each move already waited for the game's answer
    end), Alive())
end

------------------------------------------------------------------------------
-- Running the steps
------------------------------------------------------------------------------
-- 2026.12.15.58: the group finder role last. The game won't change it while you are queued.
local function DoRole()
    local role = job.target.role
    if role and GetSelectedLFGRole() ~= role then
        if CanUpdateSelectedLFGRole() then
            UpdateSelectedLFGRole(role)
            job.did[#job.did + 1] = "role"
        else
            Note(zo_strformat(GetString(SI_FURYSARMORY_ROLE_THE_GAME_WONT_CHANGE_IT_RIGHT), tostring(A.RoleName(role))))
        end
    end
    Next()
end

local DO = { skills = DoSkills, attributes = DoAttributes, champion = DoChampion, gear = DoGear, role = DoRole }

local function Finish()
    local j = job
    job = nil
    WaitOver()
    local live = A.Capture()
    local c = A.Char()
    -- a gear-only run (the bank was opened later) finishes the load that came before it
    if not j.gearOnly then c.current, c.loadedAt = j.id, os.time() end
    -- 2026.12.15.23 (Albert changed his werewolf skills and the load didn't put them back): a
    -- Werewolf variation saved before werewolf bars were kept has none, so say how to add it
    if not j.gearOnly and j.id and j.target.curse == CURSE_TYPE_WEREWOLF and not (j.target.bars or {})[HOTBAR_CATEGORY_WEREWOLF] and A.WerewolfOn() then
        local text = GetString(SI_FURYSARMORY_NO_WEREWOLF_BAR_SAVED_IN_THIS)
        j.notes[#j.notes + 1] = text
        j.stepNotes.skills = j.stepNotes.skills or {}
        table.insert(j.stepNotes.skills, text)
    end
    -- 2026.12.15.59: the look goes back last, one piece at a time, after the load is done
    if not j.gearOnly and j.target.look then A.LookPut(j.target.look, j.name) end
    if not j.gearOnly and j.target.quick then A.QuickPut(j.target.quick, j.name) end
    -- 2026.12.16.06 (A3): scribed skills whose scripts differ are named (only an altar changes them)
    -- 2026.12.17.19 (Albert: "I got stuck here", Skills unticked with no note): when the skills or
    -- bars still differ after the load, say which, so nothing is left unexplained
    if not j.gearOnly and not A.SkillsMatch(j.target, live) then
        local missing = A.SkillsMissing(j.target, live)
        local text = zo_strformat(GetString(SI_FURYSARMORY_STILL_DIFFERENT_AFTER_THE_LOAD_2), tostring((#missing > 0 and table.concat(missing, ", ") or GetString(SI_FURYSARMORY_SKILLS_2))))
        j.notes[#j.notes + 1] = text
        j.stepNotes.skills = j.stepNotes.skills or {}
        table.insert(j.stepNotes.skills, text)
    elseif not j.gearOnly and not A.BarsMatch(j.target, live) then
        local text = GetString(SI_FURYSARMORY_YOUR_BARS_STILL_DIFFER_FROM_THE)
        j.notes[#j.notes + 1] = text
        j.stepNotes.skills = j.stepNotes.skills or {}
        table.insert(j.stepNotes.skills, text)
    end
    local scriptNote = not j.gearOnly and A.ScriptNotes(j.target)
    if scriptNote then j.notes[#j.notes + 1] = scriptNote end
    local nothing = #j.did == 0 and #j.notes == 0
    local first = nothing and (zo_strformat(GetString(SI_FURYSARMORY_IS_ALREADY_ON_2), tostring(j.name))) or (zo_strformat(GetString(SI_FURYSARMORY_LOADED_3), tostring(j.name)))
    if j.gearOnly then first = j.wear and (zo_strformat(GetString(SI_FURYSARMORY_DONE_3), tostring(j.name))) or (zo_strformat(GetString(SI_FURYSARMORY_GEAR_FOR_IS_DONE), tostring(j.name))) end
    if not j.gearOnly and not A.SameBase(j.target, live) then
        j.notes[#j.notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_BASE_THIS_VARIATION_WAS_SAVED_ON_YOU), tostring(A.BaseText(j.target)), tostring(A.BaseText(live)), tostring(A.BaseHint(j.target)))
    end
    local text = first
    if #j.notes > 0 then text = text .. " " .. table.concat(j.notes, " ") end
    A.Msg(text)
    -- 2026.12.21.34 (Command Center A1): a load without the checklist keeps what is left from its
    -- notes and skipped steps (with the checklist, the checklist keeps it)
    if j.id and not A.ChecklistShowing(j.id) then
        local gaps, c2 = {}, A.Char()
        if j.gearOnly then
            for _, g in ipairs((c2.gaps and c2.gaps.id == j.id and c2.gaps.steps) or {}) do
                if g.key ~= "gear" then gaps[#gaps + 1] = g end
            end
        else
            for key in pairs(j.skip or {}) do
                -- a build saved with no attributes keeps yours: not something you skipped
                if not (key == "attributes" and j.target.noAttr) then
                    local step = key == "base" and "armory" or key
                    gaps[#gaps + 1] = { key = step, name = A.StepName(step), how = GetString(SI_FURYSARMORY_SKIPPED_LEFT_AS_YOU_HAVE_IT), skipped = true }
                end
            end
            if not (j.skip or {}).base and not A.SameBase(j.target, live) then
                gaps[#gaps + 1] = { key = "armory", name = A.StepName("armory"), how = zo_strformat(GetString(SI_FURYSARMORY_BASE_THIS_VARIATION_WAS_SAVED_ON_YOU),
                    tostring(A.BaseText(j.target)), tostring(A.BaseText(live)), tostring(A.BaseHint(j.target))) }
            end
        end
        for key, list in pairs(j.stepNotes) do
            if #list > 0 then gaps[#gaps + 1] = { key = key, name = A.StepName(key), how = table.concat(list, " ") } end
        end
        if j.gearOnly and not (c2.gaps and c2.gaps.id == j.id) then gaps = {} end
        A.SetGaps(j.id, j.name, gaps)
    end
    if A.ChecklistShowing(j.id) then
        A.ChecklistFinished(j)
    else
        A.DoneShow(nothing and (GetString(SI_FURYSARMORY_ALREADY_ON)) or GetString(SI_FURYSARMORY_DONE_2), first .. (#j.notes > 0 and ("\n\n" .. table.concat(j.notes, "\n")) or ""))
    end
    A.RefreshWindow()
    A.RefreshChecklist()
    A.RefreshPicked()
    A.RefreshSets()
    A.RefreshBankSide()
end

Next = function()
    if not job then return end
    Touch()
    job.step = job.step + 1
    local name = job.steps[job.step]
    -- 2026.12.17.20 (Albert: "if the skills don't match, redo them"): once, after the respec wait
    if not name and not job.gearOnly and not job.redone and not A.SkillsMatch(job.target, A.Capture()) then
        job.redone = true
        job.skillWaited, job.skillTries = nil, nil
        job.steps[#job.steps + 1] = "skills"
        name = "skills"
    end
    if not name then Finish() return end
    DO[name]()
end

function A.IsLoading() return job ~= nil end
-- 2026.12.21.48: how many loads have started this session (A.KeepArmoryFull asks)
local loadCount = 0
function A.LoadCount() return loadCount end

-- A load that stopped half way (an error, a closed window) is let go a minute after its last
-- step (2026.12.15.47: it used to count from the start, which could drop a slow load that was
-- still working through the game's respec waits).
local function DropStale()
    if job and GetFrameTimeSeconds() - (job.touched or job.started or 0) > 60 then
        for _, event in ipairs({ EVENT_START_SKILL_RESPEC, EVENT_SKILL_RESPEC_RESULT, EVENT_START_ATTRIBUTE_RESPEC, EVENT_ATTRIBUTE_RESPEC_RESULT }) do
            Unlisten(event)
        end
        job = nil
        A.WaitHide()
    end
end

-- The gear you have on now: { { e, u, link } } (2026.12.18.07).
function A.WornGear()
    local out = {}
    for _, slot in ipairs(A.GEAR) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then out[#out + 1] = { e = slot, u = Id64ToString(GetItemUniqueId(BAG_WORN, slot)), link = link } end
    end
    return out
end

-- Loads a saved variation (or the "Before last load" copy when id is "undo").
-- skip (2026.12.17.04, from the checklist): { champion, gear, attributes, role = true } steps left out
-- startGear (2026.12.18.07, from the checklist): the gear you had on before the base was loaded
function A.Load(id, skip, startGear)
    DropStale()
    if job then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STILL_LOADING_2), tostring(job.name))) return end
    if IsUnitInCombat("player") then A.Msg(GetString(SI_FURYSARMORY_LOAD_AFTER_THE_FIGHT)) return end
    local c = A.Char()
    local target, name
    if id == "undo" then
        if not c.undo then A.Msg(GetString(SI_FURYSARMORY_NOTHING_TO_UNDO_YET)) return end
        target, name = c.undo.snap, GetString(SI_FURYSARMORY_BEFORE_LAST_LOAD)
    else
        local var = A.Var(id)
        if not var then return end
        target, name = var.snap, var.name
    end
    -- 2026.12.16.01 (EH6): an ESO-Hub variation picks its pieces again from what you have now
    local hubNote = A.HubResolve(target)
    -- 2026.12.18.18: a variation's gear sets go on over its saved gear
    if id ~= "undo" then target = A.VarSnap(A.Var(id)) end
    c.undo = { snap = A.Capture(), at = os.time(), from = c.current }
    -- 2026.12.15.47: at an open bank or chest the gear goes first. The skill respec opens the Skills
    -- window, which closes the bank, and the pieces in it would have been left waiting.
    local steps = {}   -- a copy: a load reorders its own list, never the shared one
    for i, step in ipairs(STEPS) do steps[i] = step end
    if A.StorageOn() and #A.OpenBags() > 0 then steps = { "gear", "champion", "skills", "attributes", "role" } end
    -- 2026.12.17.22: a build from Account Sync saved no attributes: yours stay as they are
    if target.noAttr then
        skip = skip or {}
        skip.attributes = true
    end
    if skip then
        local kept = {}
        for _, step in ipairs(steps) do
            if not skip[step] then kept[#kept + 1] = step end
        end
        steps = kept
    end
    loadCount = loadCount + 1
    job = { steps = steps, stepNotes = {}, before = c.undo.snap, id = id ~= "undo" and id or nil, name = name, target = target, step = 0, notes = {}, did = {}, started = GetFrameTimeSeconds(), skip = skip,
            linePicks = id ~= "undo" and A.linePicks and A.linePicks[id] or nil }
    -- Gear storage (2026.12.15.35): what may go back into the bank is the gear of the variation
    -- you are leaving, plus what an earlier load left waiting. Nothing else is ever put back.
    if hubNote then job.notes[#job.notes + 1] = hubNote end
    job.back = {}
    if A.StorageOn() and A.Storage().putBack then
        for u, link in pairs((c.pending and c.pending.back) or {}) do job.back[u] = link end
        for u, link in pairs(A.LeaveList(c.current, job.before)) do job.back[u] = link end
        -- 2026.12.18.07: the armory restore for a new base may have taken that gear off already
        if startGear then
            for u, link in pairs(A.LeaveList(c.current, { gear = startGear })) do job.back[u] = link end
        end
    end
    Next()
end

-- Gear only, for the variation you are on: runs when you open your bank or a storage chest after
-- a load that left gear waiting there (2026.12.15.35). Nothing else is touched, and Undo keeps
-- the copy from the load itself.
function A.LoadGear(id)
    DropStale()
    if job then return end
    local c = A.Char()
    local var = A.Var(id)
    if not var then return end
    -- an imported variation picks its pieces again first, so a piece just made or crafted is found
    if var.snap and var.snap.hubGear then A.HubResolve(var.snap) end
    loadCount = loadCount + 1
    job = { gearOnly = true, steps = { "gear" }, stepNotes = {}, before = A.Capture(), id = id, name = var.name, target = A.VarSnap(var), step = 0,
            notes = {}, did = {}, started = GetFrameTimeSeconds(), back = (c.pending and c.pending.back) or {} }
    Next()
end

-- Puts on a list of pieces ({ e, u, link } each) and nothing else: a gear set, or a mythic
-- (2026.12.15.36). back = { [item id] = link }: the pieces this replaces, which may go back
-- into the bank. Runs the same Gear step as a load.
function A.WearGear(gear, name, back)
    DropStale()
    if job then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STILL_LOADING_2), tostring(job.name))) return end
    if IsUnitInCombat("player") then A.Msg(GetString(SI_FURYSARMORY_CHANGE_GEAR_AFTER_THE_FIGHT)) return end
    loadCount = loadCount + 1
    job = { gearOnly = true, steps = { "gear" }, stepNotes = {}, before = A.Capture(), name = name, target = { gear = gear }, step = 0,
            wear = { gear = gear, name = name }, notes = {}, did = {}, started = GetFrameTimeSeconds(), back = back or {} }
    Next()
end

-- Load with a check of the base first: a variation saved on another base opens the switch
-- checklist (2026.12.15.01), which walks you through the base and then loads the rest.
-- 2026.12.15.19 (Albert: "you choose your variation and a check list pops up with the steps"):
-- every load opens the checklist. With the right base it runs at once; otherwise it starts by
-- itself as soon as the base ticks.
function A.TryLoad(id)
    local var = A.Var(id)
    if not var then return end
    A.HubResolve(var.snap)
    DropStale()
    if job then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STILL_LOADING_2), tostring(job.name))) return end
    -- 2026.12.16.02 (SB5): a shared build made on another class says first what comes along
    A.SharedCheck(id, function() A.ShowChecklist(id) end)
end

function A.Undo()
    local c = A.Char()
    if not c.undo then A.Msg(GetString(SI_FURYSARMORY_NOTHING_TO_UNDO_YET)) return end
    A.Theme.Confirm(GetString(SI_FURYSARMORY_UNDO), zo_strformat(GetString(SI_FURYSARMORY_PUT_BACK_WHAT_YOU_HAD_ON_BEFORE), tostring(A.Theme.Ago(c.undo.at))), GetString(SI_FURYSARMORY_UNDO), function() A.Load("undo") end)
end
