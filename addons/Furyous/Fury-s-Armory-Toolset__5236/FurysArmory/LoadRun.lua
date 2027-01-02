-- Fury's Armory Toolset: loading a variation, from the first step to the last, and undoing it. See Load.lua.

local A = FurysArmory
local I = A.loadInner
local Note, WaitOver, Touch, Unlisten, DoChampion = I.Note, I.WaitOver, I.Touch, I.Unlisten, I.DoChampion

-- Champion bar first (free, the load does not wait for it), then skills, then gear while the game's
-- respec cooldown runs, then attributes once it is over
local STEPS = { "champion", "skills", "gear", "attributes", "role" }

-- Running the steps
-- The group finder role last. The game won't change it while you are queued.
local function DoRole()
    local role = I.job.target.role
    if role and GetSelectedLFGRole() ~= role then
        if CanUpdateSelectedLFGRole() then
            UpdateSelectedLFGRole(role)
            I.job.did[#I.job.did + 1] = "role"
        else
            Note(zo_strformat(GetString(SI_FURYSARMORY_ROLE_THE_GAME_WONT_CHANGE_IT_RIGHT), tostring(A.RoleName(role))))
        end
    end
    I.Next()
end

local DO = { skills = I.DoSkills, attributes = I.DoAttributes, champion = DoChampion, gear = I.DoGear, role = DoRole }

local function Finish()
    local j = I.job
    I.job = nil
    WaitOver()
    local live = A.Capture()
    local c = A.Char()
    -- a gear-only run (the bank was opened later) finishes the load that came before it
    if not j.gearOnly then c.current, c.loadedAt = j.id, os.time() end
    -- A
    -- Werewolf variation saved before werewolf bars were kept has none, so say how to add it
    if not j.gearOnly and j.id and j.target.curse == CURSE_TYPE_WEREWOLF and not (j.target.bars or {})[HOTBAR_CATEGORY_WEREWOLF]
            and A.WerewolfOn() then
        local text = GetString(SI_FURYSARMORY_NO_WEREWOLF_BAR_SAVED_IN_THIS)
        j.notes[#j.notes + 1] = text
        j.stepNotes.skills = j.stepNotes.skills or {}
        table.insert(j.stepNotes.skills, text)
    end
    -- The look goes back last, one piece at a time, after the load is done
    if not j.gearOnly then A.LookPut(j.target.look, j.name) end   -- without a look it stops the last one
    if not j.gearOnly then A.QuickPut(j.target.quick, j.name) end
    -- Scribed skills whose scripts differ are named (only an altar changes them) When the skills or
    -- bars still differ after the load, say which, so nothing is left unexplained
    if not j.gearOnly and not A.SkillsMatch(j.target, live) then
        local missing = A.SkillsMissing(j.target, live)
        local text = zo_strformat(GetString(SI_FURYSARMORY_STILL_DIFFERENT_AFTER_THE_LOAD_2),
            tostring((#missing > 0 and table.concat(missing, ", ") or GetString(SI_FURYSARMORY_SKILLS_2))))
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
    local first = nothing and (zo_strformat(GetString(SI_FURYSARMORY_IS_ALREADY_ON_2), tostring(j.name)))
        or (zo_strformat(GetString(SI_FURYSARMORY_LOADED_3), tostring(j.name)))
    if j.gearOnly then
        first = j.wear and (zo_strformat(GetString(SI_FURYSARMORY_DONE_3), tostring(j.name)))
            or (zo_strformat(GetString(SI_FURYSARMORY_GEAR_FOR_IS_DONE), tostring(j.name)))
    end
    if not j.gearOnly and not A.SameBase(j.target, live) then
        j.notes[#j.notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_BASE_THIS_VARIATION_WAS_SAVED_ON_YOU), tostring(A.BaseText(j.target)),
            tostring(A.BaseText(live)), tostring(A.BaseHint(j.target)))
    end
    local text = first
    if #j.notes > 0 then text = text .. " " .. table.concat(j.notes, " ") end
    A.Msg(text)
    -- A load without the checklist keeps what is left from its notes and skipped steps (with the
    -- checklist, the checklist keeps it)
    if j.id and not A.ChecklistShowing(j.id) then
        local gaps, c2 = {}, A.Char()
        for _, g in ipairs(j.gearOnly and c2.gaps and c2.gaps.id == j.id and c2.gaps.steps or {}) do
            if g.key ~= "gear" then gaps[#gaps + 1] = g end
        end
        for key in pairs(not j.gearOnly and j.skip or {}) do
            local step = key == "base" and "armory" or key
            -- a build saved with no attributes keeps yours: not something you skipped
            if not (key == "attributes" and j.target.noAttr) then
                gaps[#gaps + 1] = { key = step, name = A.StepName(step), how = GetString(SI_FURYSARMORY_SKIPPED_LEFT_AS_YOU_HAVE_IT),
                    skipped = true }
            end
        end
        if not j.gearOnly and not (j.skip or {}).base and not A.SameBase(j.target, live) then
            gaps[#gaps + 1] = { key = "armory", name = A.StepName("armory"),
                how = zo_strformat(GetString(SI_FURYSARMORY_BASE_THIS_VARIATION_WAS_SAVED_ON_YOU),
                tostring(A.BaseText(j.target)), tostring(A.BaseText(live)), tostring(A.BaseHint(j.target))) }
        end
        for key, list in pairs(j.stepNotes) do
            if #list > 0 then
                gaps[#gaps + 1] = { key = key, name = A.StepName(key), how = table.concat(list, " ") }
            end
        end
        if j.gearOnly and not (c2.gaps and c2.gaps.id == j.id) then gaps = {} end
        A.SetGaps(j.id, j.name, gaps)
    end
    if A.ChecklistShowing(j.id) then
        A.ChecklistFinished(j)
    else
        A.DoneShow(nothing and (GetString(SI_FURYSARMORY_ALREADY_ON)) or GetString(SI_FURYSARMORY_DONE_2), first
            .. (#j.notes > 0 and ("\n\n" .. table.concat(j.notes, "\n")) or ""))
    end
    A.RefreshWindow()
    A.RefreshChecklist()
    A.RefreshPicked()
    A.RefreshSets()
    A.RefreshBankSide()
end

-- After the last step: once the game answered everything, slots it did not take are set once more
-- (the ultimate slot is locked until Cryptcanon Vestments are off).
local function Last()
    if not I.Settled(Last) then return end
    local j = I.job
    if j.barsAt and not j.barsAgain and not A.BarsMatch(j.target, A.Capture()) then
        j.barsAgain = true
        I.AssignBars(j.target)
        j.barsAt = GetGameTimeMilliseconds()
        I.Settled(Last)
        return
    end
    Finish()
end

function I.Next()
    if not I.job then return end
    Touch()
    I.job.step = I.job.step + 1
    local name = I.job.steps[I.job.step]
    -- Once, after the respec wait
    if not name and not I.job.gearOnly and not I.job.redone and not A.SkillsMatch(I.job.target, A.Capture()) then
        I.job.redone = true
        I.job.skillWaited, I.job.skillTries = nil, nil
        I.job.steps[#I.job.steps + 1] = "skills"
        name = "skills"
    end
    if name then DO[name]() else Last() end
end

function A.IsLoading() return I.job ~= nil end
-- How many loads have started this session (A.KeepArmoryFull asks)
local loadCount = 0
function A.LoadCount() return loadCount end

-- A load that stopped half way (an error, a closed window) is let go a minute after its last step (it
-- used to count from the start, which could drop a slow load that was still working through the game's
-- respec waits).
local function DropStale()
    if I.job and GetFrameTimeSeconds() - (I.job.touched or I.job.started or 0) > 60 then
        for _,
                event in ipairs({ EVENT_START_SKILL_RESPEC, EVENT_SKILL_RESPEC_RESULT, EVENT_START_ATTRIBUTE_RESPEC,
                    EVENT_ATTRIBUTE_RESPEC_RESULT }) do
            Unlisten(event)
        end
        I.job = nil
        A.WaitHide()
    end
end

-- The gear you have on now: { { e, u, link } }.
function A.WornGear()
    local out = {}
    for _, slot in ipairs(A.GEAR) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            out[#out + 1] = { e = slot, u = Id64ToString(GetItemUniqueId(BAG_WORN, slot)), link = link }
        end
    end
    return out
end

-- Loads a saved variation (or the "Before last load" copy when id is "undo"). skip (from the
-- checklist): { champion, gear, attributes, role = true } steps left out startGear (from the
-- checklist): the gear you had on before the base was loaded
function A.Load(id, skip, startGear)
    DropStale()
    if I.job then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STILL_LOADING_2), tostring(I.job.name)))
        return
    end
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
    -- An ESO-Hub variation picks its pieces again from what you have now
    local hubNote = A.HubResolve(target)
    -- A variation's gear sets go on over its saved gear
    if id ~= "undo" then target = A.VarSnap(A.Var(id)) end
    c.undo = { snap = A.Capture(), at = os.time(), from = c.current }
    -- At an open bank or chest the gear goes before the skills. The skill respec opens the Skills
    -- window, which closes the bank, and the pieces in it would have been left waiting.
    local steps = {}   -- a copy: a load reorders its own list, never the shared one
    for i, step in ipairs(STEPS) do steps[i] = step end
    if A.StorageOn() and #A.OpenBags() > 0 then
        steps = { "champion", "gear", "skills", "attributes", "role" }
    end
    -- A build from Account Sync saved no attributes: yours stay as they are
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
    I.job = { steps = steps, stepNotes = {}, before = c.undo.snap, id = id ~= "undo" and id or nil, name = name, target = target, step = 0,
        notes = {}, did = {}, started = GetFrameTimeSeconds(), skip = skip,
            linePicks = id ~= "undo" and A.linePicks and A.linePicks[id] or nil }
    -- Gear storage: what may go back into the bank is the gear of the variation you are leaving, plus
    -- what an earlier load left waiting. Nothing else is ever put back.
    if hubNote then I.job.notes[#I.job.notes + 1] = hubNote end
    I.job.back = {}
    if A.StorageOn() and A.Storage().putBack then
        for u, link in pairs((c.pending and c.pending.back) or {}) do I.job.back[u] = link end
        for u, link in pairs(A.LeaveList(c.current, I.job.before)) do I.job.back[u] = link end
        -- The armory restore for a new base may have taken that gear off already
        if startGear then
            for u, link in pairs(A.LeaveList(c.current, { gear = startGear })) do I.job.back[u] = link end
        end
    end
    I.Next()
end

-- Gear only, for the variation you are on: runs when you open your bank or a storage chest after a
-- load that left gear waiting there. Nothing else is touched, and Undo keeps the copy from the load
-- itself.
function A.LoadGear(id)
    DropStale()
    if I.job then return end
    local c = A.Char()
    local var = A.Var(id)
    if not var then return end
    -- an imported variation picks its pieces again first, so a piece just made or crafted is found
    if var.snap and var.snap.hubGear then A.HubResolve(var.snap) end
    loadCount = loadCount + 1
    I.job = { gearOnly = true, steps = { "gear" }, stepNotes = {}, before = A.Capture(), id = id, name = var.name, target = A.VarSnap(var),
        step = 0,
            notes = {}, did = {}, started = GetFrameTimeSeconds(), back = (c.pending and c.pending.back) or {} }
    I.Next()
end

-- Puts on a list of pieces ({ e, u, link } each) and nothing else: a gear set, or a mythic.
--  back = { [item id] = link }: the pieces this replaces, which may go back
-- into the bank. Runs the same Gear step as a load.
function A.WearGear(gear, name, back)
    DropStale()
    if I.job then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STILL_LOADING_2), tostring(I.job.name)))
        return
    end
    if IsUnitInCombat("player") then A.Msg(GetString(SI_FURYSARMORY_CHANGE_GEAR_AFTER_THE_FIGHT)) return end
    loadCount = loadCount + 1
    I.job = { gearOnly = true, steps = { "gear" }, stepNotes = {}, before = A.Capture(), name = name, target = { gear = gear }, step = 0,
            wear = { gear = gear, name = name }, notes = {}, did = {}, started = GetFrameTimeSeconds(), back = back or {} }
    I.Next()
end

-- Load with a check of the base first: a variation saved on another base opens the switch checklist,
-- which walks you through the base and then loads the rest. Every load opens the checklist.
function A.TryLoad(id)
    local var = A.Var(id)
    if not var then return end
    A.HubResolve(var.snap)
    DropStale()
    if I.job then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STILL_LOADING_2), tostring(I.job.name)))
        return
    end
    -- A shared build made on another class says first what comes along
    A.SharedCheck(id, function() A.ShowChecklist(id) end)
end

function A.Undo()
    local c = A.Char()
    if not c.undo then A.Msg(GetString(SI_FURYSARMORY_NOTHING_TO_UNDO_YET)) return end
    A.Theme.Confirm(GetString(SI_FURYSARMORY_UNDO),
        zo_strformat(GetString(SI_FURYSARMORY_PUT_BACK_WHAT_YOU_HAD_ON_BEFORE), tostring(A.Theme.Ago(c.undo.at))),
        GetString(SI_FURYSARMORY_UNDO), function() A.Load("undo") end)
end
