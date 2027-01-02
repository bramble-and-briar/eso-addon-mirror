-- Fury's Armory Toolset: loading a variation, the skills and both bars. See Load.lua.

local A = FurysArmory
local I = A.loadInner
local RESPEC_GAP_MS, COOLDOWN_TRIES, Clean, Note, Waiting = I.RESPEC_GAP_MS, I.COOLDOWN_TRIES, I.Clean, I.Note, I.Waiting
local Later, Unlisten, Listen, SinceLast, RespecFailText = I.Later, I.Unlisten, I.Listen, I.SinceLast, I.RespecFailText

-- Step 1: skills, morphs, bars
local function SlotSkill(hotbar, e, missing)
    local skill = A.SkillData(e.l, e.i)
    if skill then
        hotbar:AssignSkillToSlot(e.s, skill)
    else
        missing[#missing + 1] = e.n or "?"
    end
end

local function AssignBars(target)
    local missing = {}
    for _, cat in ipairs(A.BARS) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(cat)
        local saved = (target.bars or {})[cat]
        -- A respec takes every skill off every bar, so a variation with no werewolf bar of its own
        -- gets back the one you had
        if not saved and cat == HOTBAR_CATEGORY_WEREWOLF and I.job and I.job.before then
            saved = (I.job.before.bars or {})[cat]
        end
        for _, e in ipairs(A.BarUsable(cat) and saved or {}) do
            if e.keep then
                -- a slot the armory build holds but this addon can't read (left as it is)
            elseif e.l and I.job and I.job.offLine and I.job.offLine[e.l] then
                -- A skill of a class line that stays home (named in the notes)
            elseif e.l then
                SlotSkill(hotbar, e, missing)
            elseif cat ~= HOTBAR_CATEGORY_WEREWOLF and not hotbar:GetSlotData(e.s):IsEmpty() then
                -- Werewolf slots saved empty are left as they are, never emptied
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
    if (e.k or 0) ~= MORPH_SLOT_BASE and alloc:GetSkillProgressionKey() ~= e.k then
        return alloc:Morph(e.k)
    end
    return true
end

-- The game won't save a bar with a skill on it that isn't bought. Any such slot is emptied and named,
-- so the rest saves.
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

-- The variation's class skill lines are put back first (the same swap the Skills window offers in a
-- respec), so their skills can be bought. Lines you never trained can't be used and are named.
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
    if #missing > 0 then
        Note(zo_strformat(GetString(SI_FURYSARMORY_CLASS_SKILL_LINES_NOT_AVAILABLE_TRAIN_THEM), table.concat(missing, ", ")))
    end
end

-- Which class lines a variation needs. A full variation saved them; one made from an armory build
-- only knows its bar skills: the lines those come from, plus your other lines as far as room goes.
local function WantedLines(target)
    local want = {}
    -- A build from ESO-Hub or another character may name class lines you can't switch to: only the
    -- usable ones count, and your own lines fill the rest, by the game's subclassing rules.
    if target.hub or target.anyBase then
        return A.LineWant(target, I.job and I.job.linePicks)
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
    if not I.job or I.job.wait ~= "fill" then return end
    I.job.wait = "skillResult"
    local target = I.job.target
    local short = {}
    -- everything is cleared first, so the points are free to buy the saved skills
    SKILL_POINT_ALLOCATION_MANAGER:ClearPointsOnAllSkillLines()
    local want = WantedLines(target)
    SetClassLines(want)
    -- Skills of class lines that stay home are left off and named once
    local offNames, offLines, offSeen = {}, {}, {}
    I.job.offLine = {}
    local function LeftHome(e)
        if not (target.hub or target.anyBase) then return false end
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
        if not (line and line.IsClassSkillLine and line:IsClassSkillLine()) or want[e.l] then return false end
        I.job.offLine[e.l] = true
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
        Note(zo_strformat(GetString(SI_FURYSARMORY_LEFT_OFF_WITH), table.concat(offLines, ", "), n == 1
            and (GetString(SI_FURYSARMORY_N1_SKILL)) or (zo_strformat(GetString(SI_FURYSARMORY_SKILLS_4), tostring(n)))))
    end
    -- A respec gives exactly the variation's skills; skills you had before are no longer bought back
    -- after them ("bought ahead stay bought" is gone; a load with nothing new to buy still swaps bars
    -- only and leaves them as they are).
    if target.partial then
        local live, mine = I.job.before or A.Capture(), {}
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
                #lost == 1 and (GetString(SI_FURYSARMORY_N1_SKILL)) or (zo_strformat(GetString(SI_FURYSARMORY_SKILLS_4), tostring(#lost))),
                    table.concat(lost, ", ")))
        end
    end
    local barMissing = AssignBars(target)
    for _, n in ipairs(barMissing) do if not offNames[n] then short[#short + 1] = n end end
    local emptied = ClearUnbought()
    -- named only if they still can't be bought after the second pass (class mastery passives
    -- can only be bought once the pure class lines are saved)
    I.job.unbought = short
    I.job.emptied = emptied

    -- Saved right away, no
    -- Confirm in the Skills window. Only a respec that costs gold asks first, with the price.
    local mode = SKILLS_AND_ACTION_BAR_MANAGER:GetSkillPointAllocationMode()
    local cost = 0
    if SKILLS_AND_ACTION_BAR_MANAGER:DoPendingChangesIncurCost() then cost = GetSkillRespecCost(mode) end
    if cost > 0 then
        I.job.short = true
        local mine = I.job   -- an answer that comes after this load was let go does nothing
        A.Theme.Confirm(GetString(SI_FURYSARMORY_SKILL_RESPEC),
            zo_strformat(GetString(SI_FURYSARMORY_THIS_RESPEC_COSTS_GOLD_PAY_IT), LibFury.Num(cost)), GetString(SI_FURYSARMORY_PAY),
            function() if I.job == mine then Apply() end end, function()
            if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
        end)
    else
        Apply()
    end
end

-- After the respec is saved, whatever the variation still lacks is bought the normal way (the Skills
-- window's own purchase, saved at once, no respec), then the bars again.
local function SecondPass()
    if not I.job then return end
    local failed = {}
    if (I.job.unbought and #I.job.unbought > 0) or (I.job.emptied and #I.job.emptied > 0) then
        local have = {}
        for _, e in ipairs(A.Capture().skills) do have[e.l .. ":" .. e.i] = e.k or 0 end
        for _, e in ipairs(A.Skills(I.job.target)) do
            local now = have[e.l .. ":" .. e.i]
            local wrong = (now == nil or now ~= (e.k or 0)) and not (I.job.offLine and I.job.offLine[e.l])
            if wrong and not BuyEntry(e) then failed[#failed + 1] = A.SkillLabel(e) end
        end
        local barMissing = AssignBars(I.job.target)
        for _, n in ipairs(barMissing) do failed[#failed + 1] = n end
        if SKILLS_AND_ACTION_BAR_MANAGER:HasAnyPendingChanges() then Apply() end
        if #failed > 0 then
            Note(zo_strformat(GetString(SI_FURYSARMORY_COULD_NOT_BE_BOUGHT_2), table.concat(failed, ", ")))
        end
    end
    local again = #(I.job.unbought or {}) + #(I.job.emptied or {}) > 0
    I.job.unbought, I.job.emptied = nil, nil
    -- The settle wait only when the game doesn't show the saved skills and bars yet
    local live = not again and A.Capture()
    if live and A.SkillsMatch(I.job.target, live) and A.BarsMatch(I.job.target, live) then I.Next() return end
    Later(I.Next, 300)
end

local function OnSkillRespecStart()
    Unlisten(EVENT_START_SKILL_RESPEC)
    if not I.job or I.job.wait ~= "start" then return end
    I.job.wait = "fill"
    -- the game sets its respec mode and opens the Skills window first
    Later(FillSkills, 300)
end

local function OnSkillRespecResult(_, result)
    if not I.job then return end
    if I.job.wait ~= "start" and I.job.wait ~= "fill" and I.job.wait ~= "skillResult" then return end
    Unlisten(EVENT_START_SKILL_RESPEC)
    Unlisten(EVENT_SKILL_RESPEC_RESULT)
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        I.job.wait = nil
        I.job.did[#I.job.did + 1] = "skills"
        Later(function()
            if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
            -- The settle wait only when the second pass has something to buy
            if (I.job.unbought and #I.job.unbought > 0) or (I.job.emptied and #I.job.emptied > 0) then
                Later(SecondPass, 1000)
            else
                SecondPass()
            end
        end, 300)
    elseif result == RESPEC_RESULT_ON_COOLDOWN_SKILLS and (I.job.skillTries or 0) < COOLDOWN_TRIES then
        -- The game's cooldown wasn't over (an armory load counts as a respec), so wait it out and try
        -- again
        I.job.wait = nil
        I.job.skillTries = (I.job.skillTries or 0) + 1
        if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT), GetString(SI_FURYSARMORY_THE_GAME_S_RESPEC_COOLDOWN_ISN), RESPEC_GAP_MS)
        Later(function()
            if I.job then
                I.job.skillWaited = true
                I.DoSkills()
            end
        end, RESPEC_GAP_MS)
    else
        I.job.wait = nil
        Note(zo_strformat(GetString(SI_FURYSARMORY_SKILLS_NOT_CHANGED_2), tostring(RespecFailText(result)), tostring(SinceLast())))
        -- the bars still get every skill you have bought
        AssignBars(I.job.target)
        local unbought = ClearUnbought()
        if #unbought > 0 then
            Note(zo_strformat(GetString(SI_FURYSARMORY_LEFT_OFF_YOUR_BARS_NOT_BOUGHT_2), table.concat(unbought, ", ")))
        end
        Later(I.Next, 500)
    end
end

-- The Skills window was closed while the filled-in skills waited for Confirm.
local function WatchSkillsScene()
    if A.skillsWatch then return end
    A.skillsWatch = true
    local scene = SCENE_MANAGER:GetScene("skills")
    if not scene then return end
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDDEN and I.job and I.job.wait == "skillResult" and I.job.short then
            I.job.wait = nil
            Unlisten(EVENT_SKILL_RESPEC_RESULT)
            Note(GetString(SI_FURYSARMORY_SKILLS_NOT_CHANGED_THE_SKILLS_WINDOW))
            I.Next()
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

function I.DoSkills()
    local target, live = I.job.target, A.Capture()
    local needRespec = A.NeedsRespec(target, live)
    if target.partial and needRespec and not I.job.partialNoted then
        I.job.partialNoted = true
        I.job.notes[#I.job.notes + 1] = GetString(SI_FURYSARMORY_MADE_FROM_AN_ARMORY_BUILD_YOUR)
    end
    -- The game's respec cooldown is still running (an armory load or an earlier respec): gear that
    -- comes later goes on now, while the game makes us wait
    if needRespec and CooldownLeft() > 1000 and not I.job.gearFirst then
        I.job.gearFirst = true
        for i = I.job.step + 1, #I.job.steps do
            if I.job.steps[i] == "gear" then
                table.remove(I.job.steps, i)
                table.insert(I.job.steps, I.job.step, "gear")
                I.job.step = I.job.step - 1
                I.Next()
                return
            end
        end
    end
    -- The respec's own cast runs during the last part of the wait, so the skills are filled in and
    -- sent as the wait ends. (The game can't be asked how long its cooldown has left; this is our 10 s
    -- count. A refusal still waits and tries again by itself.)
    local early = zo_max(0, CooldownLeft() - RESPEC_CAST_TIME_MS)
    if needRespec and not I.job.skillWaited and early > 0 then
        I.job.skillWaited = true
        local wait = early
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT), GetString(SI_FURYSARMORY_YOUR_LAST_BUILD_CHANGE_WAS_A), wait)
        Later(function() if I.job then I.DoSkills() end end, wait)
        return
    end
    if needRespec then
        if not I.Settled(I.DoSkills) then return end
        WatchSkillsScene()
        I.job.wait = "start"
        Listen(EVENT_START_SKILL_RESPEC, OnSkillRespecStart)
        Listen(EVENT_SKILL_RESPEC_RESULT, OnSkillRespecResult)
        StartSkillRespecFromUI()
        -- if the respec never starts (no answer at all), go on without it
        Later(function()
            if I.job and I.job.wait == "start" then
                Unlisten(EVENT_START_SKILL_RESPEC)
                Unlisten(EVENT_SKILL_RESPEC_RESULT)
                I.job.wait = nil
                Note(zo_strformat(GetString(SI_FURYSARMORY_SKILLS_NOT_CHANGED_THE_RESPEC_DID_NOT), tostring(SinceLast())))
                I.Next()
            end
        end, 15000)
    elseif not A.BarsMatch(target, live) then
        -- bars alone: the game saves each slot as it changes, no respec
        local missing = AssignBars(target)
        if #missing > 0 then
            Note(zo_strformat(GetString(SI_FURYSARMORY_NOT_ON_YOUR_BARS_SKILL_NOT_FOUND), table.concat(missing, ", ")))
        end
        I.job.did[#I.job.did + 1] = "bars"
        I.job.barsAt, I.job.barsAgain = GetGameTimeMilliseconds(), #missing > 0
        I.Next()
    else
        I.Next()
    end
end

I.CooldownLeft, I.AssignBars = CooldownLeft, AssignBars
