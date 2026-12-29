-- Fury's Armory Toolset: what the buttons of the window do: save, update, rename and delete a variation.

local A = FurysArmory
local I = A.windowInner
local T, Vars, ShowPicked = I.T, I.Vars, I.ShowPicked

-- Buttons
local function TypedName()
    return zo_strtrim(I.nameBox.edit:GetText() or "")
end

local function FindByName(name)
    local low = zo_strlower(name)
    for id, var in pairs(Vars()) do
        if zo_strlower(var.name) == low then return id end
    end
    for id, var in pairs(A.SharedVars()) do
        if zo_strlower(var.name) == low then return id end
    end
end

local function SaveNew()
    local c = A.Char()
    -- With a shared build picked, a variation of it, saved under it
    if A.IsSharedId(I.picked) and A.Var(I.picked) then
        A.SharedSaveNew(I.picked, TypedName(), function(id)
            I.picked = id
            I.nameBox.edit:SetText("")
            ShowPicked()
            A.RefreshWindow()
        end)
        return
    end
    local name = TypedName()
    if name == "" then
        name = c.lastArmory or zo_strformat(GetString(SI_FURYSARMORY_VARIATION_3), c.nextId)
    end
    if FindByName(name) then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THERE_IS_ALREADY_A_VARIATION_CALLED_PICK), tostring(name)))
        return
    end
    local id = c.nextId
    c.nextId = id + 1
    c.vars[id] = { name = name, snap = A.Capture(), at = os.time(), keep = "bag" }   -- Bag unless you pick Bank
    if A.LookOn() then c.vars[id].snap.look = A.LookCapture() end
    if A.QuickOn() then c.vars[id].snap.quick = A.QuickCapture() end
    c.current = id
    I.picked = id
    I.nameBox.edit:SetText("")
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SAVED_5), tostring(name), tostring(A.BaseText(c.vars[id].snap))))
    A.LockSaved(true)
    A.RefreshMarks()
    ShowPicked()
    A.RefreshWindow()
end

-- Update (was Save over): keeps the small changes you made to a variation (new skill points, a rank, a
-- piece of gear) and lists them first. New skills and passive ranks can go to your other variations
-- too, since they come from points every variation has.
local lineData = {}
local function LineData(lineId)
    local line = lineData[lineId]
    if line == nil then
        line = SKILLS_DATA_MANAGER:GetSkillLineDataById(lineId) or false
        lineData[lineId] = line
    end
    return line or nil
end

local function ClassLine(e)
    local line = LineData(e.l)
    if line and line.IsClassSkillLine and line:IsClassSkillLine() then return line end
end

local function IsPure(snap)
    for _, lineId in ipairs(snap.lines or {}) do
        local line = LineData(lineId)
        if line and not (line.IsClassMastery and line:IsClassMastery())
           and line.IsPlayerClassSkillLine and not line:IsPlayerClassSkillLine() then
            return false
        end
    end
    return true
end

local function Fits(e, snap)
    local line = ClassLine(e)
    if not line then return true end
    if line.IsClassMastery and line:IsClassMastery() then return IsPure(snap) end
    for _, lineId in ipairs(snap.lines or {}) do
        if lineId == e.l then return true end
    end
    return false
end

-- Takes out class skills a variation can't use (Class Mastery on a subclassed one, a class line it
-- doesn't have on), once a session: old versions could add them with "Add to all".
local tidied
function I.TidyClassSkills()
    if tidied then return end
    tidied = true
    local removed = 0
    for _, var in pairs(Vars()) do
        local keep, list = {}, not var.snap.partial and A.Skills(var.snap) or {}
        for _, e in ipairs(list) do
            if Fits(e, var.snap) then keep[#keep + 1] = e end
        end
        if #keep < #list then
            removed = removed + #list - #keep
            A.SetSkills(var.snap, keep)
        end
    end
    if removed > 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TOOK_OUT_CLASS_FROM_VARIATIONS_THAT), removed, removed == 1
            and (GetString(SI_FURYSARMORY_SKILL)) or GetString(SI_FURYSARMORY_SKILLS_2)))
    end
end

-- What each other full variation would get: { [otherId] = { entries } }, and per skill how many.
-- The added skills another variation can take and lacks (or holds at a lower rank), counted per skill.
local function LackedBy(other, added, per)
    local have = {}
    for _, e in ipairs(A.Skills(other.snap)) do have[e.l .. ":" .. e.i] = e end
    local list = {}
    for _, e in ipairs(added) do
        local h = have[e.l .. ":" .. e.i]
        if Fits(e, other.snap) and (not h or (e.p and (h.k or 0) < (e.k or 0))) then
            list[#list + 1] = e
            local label = A.SkillLabel(e)
            per[label] = (per[label] or 0) + 1
        end
    end
    return list
end

local function PlanOthers(id, added)
    local plan, per, varCount = {}, {}, 0
    for otherId, other in pairs(Vars()) do
        local list = otherId ~= id and not other.snap.partial and LackedBy(other, added, per) or {}
        if #list > 0 then plan[otherId], varCount = list, varCount + 1 end
    end
    return plan, per, varCount
end

-- Adds the listed skills to a skill list, or raises the rank of a passive it holds lower.
local function MergeSkills(skills, list)
    local have = {}
    for _, e in ipairs(skills) do have[e.l .. ":" .. e.i] = e end
    for _, e in ipairs(list) do
        local h = have[e.l .. ":" .. e.i]
        if not h then
            table.insert(skills, { l = e.l, i = e.i, k = e.k, p = e.p })
        elseif e.p and (h.k or 0) < (e.k or 0) then
            h.k = e.k
        end
    end
end

local function AddToOthers(plan)
    local count = 0
    for otherId, list in pairs(plan) do
        local other = Vars()[otherId]
        if other then
            local skills = A.Skills(other.snap)
            MergeSkills(skills, list)
            A.SetSkills(other.snap, skills)   -- changed: saved as text again when the game saves
            count = count + 1
        end
    end
    return count
end

local function SaveOver()
    local id = I.picked
    -- A shared build asks first, then changes for every character
    if A.IsSharedId(id) then
        A.SharedUpdate(id, function() ShowPicked() A.RefreshWindow() end)
        return
    end
    local var = id and Vars()[id]
    if not var then return end
    local now = A.Capture()
    -- The look comes along when Look is on; otherwise the saved one stays
    if A.LookOn() then now.look = A.LookCapture() else now.look = var.snap.look end
    if A.QuickOn() then now.quick = A.QuickCapture() else now.quick = var.snap.quick end
    local changes = A.Changes(var.snap, now)
    if #changes == 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_ALREADY_MATCHES_WHAT_YOU_HAVE_ON_2), tostring(var.name)))
        return
    end
    local added = A.NewPoints(var.snap, now)
    local text = zo_strformat(GetString(SI_FURYSARMORY_UPDATE_WITH_WHAT_YOU_HAVE_ON_NOW), tostring(var.name), table.concat(changes, "\n"))
    T().Confirm(GetString(SI_FURYSARMORY_UPDATE_2), text, GetString(SI_FURYSARMORY_UPDATE_2), function()
        now.noNear = var.snap.noNear   -- its Near matches choice stays
        var.snap, var.at = now, os.time()
        A.Char().current = id
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_UPDATED_3), tostring(var.name), table.concat(changes, "; ")))
        A.LockSaved(true)
        A.RefreshMarks()
        ShowPicked()
        A.RefreshWindow()
        local plan, per, varCount = PlanOthers(id, added)
        if varCount > 0 then
            local lines = {}
            for name,
                    n in pairs(per) do lines[#lines + 1] = zo_strformat("<<1>> (<<2>> <<3>>)", name, n, n == 1
                        and (GetString(SI_FURYSARMORY_VARIATION)) or GetString(SI_FURYSARMORY_VARIATIONS)) end
            table.sort(lines)
            -- a moment later, so the first pop-up has closed before the second opens
            zo_callLater(function() T().Confirm(GetString(SI_FURYSARMORY_YOUR_OTHER_VARIATIONS),
                zo_strformat(GetString(SI_FURYSARMORY_ADD_THESE_TO_YOUR_OTHER_VARIATIONS),
                table.concat(lines, "\n")), GetString(SI_FURYSARMORY_ADD_THEM), function()
                local done = AddToOthers(plan)
                A.Msg(((done == 1) and zo_strformat(GetString(SI_FURYSARMORY_ADDED_TO_OTHER_VARIATION), done)
                    or zo_strformat(GetString(SI_FURYSARMORY_ADDED_TO_OTHER_VARIATIONS), done)))
                A.RefreshWindow()
            end) end, 200)
        end
    end)
end

local function Rename()
    local var = A.Var(I.picked)
    if not var then return end
    local name = TypedName()
    if name == "" then
        A.Msg(GetString(SI_FURYSARMORY_TYPE_THE_NEW_NAME_IN_THE))
        I.nameBox.edit:TakeFocus()
        return
    end
    local other = FindByName(name)
    if other and other ~= I.picked then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THERE_IS_ALREADY_A_VARIATION_CALLED_2), tostring(name)))
        return
    end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_RENAMED_TO), tostring(var.name), tostring(name)))
    var.name = name
    I.nameBox.edit:SetText("")
    ShowPicked()
    A.RefreshWindow()
end

local function Delete()
    if A.IsSharedId(I.picked) then
        A.SharedDelete(I.picked, function()
            I.picked = nil
            ShowPicked()
            A.RefreshWindow()
        end)
        return
    end
    local var = I.picked and Vars()[I.picked]
    if not var then return end
    local id = I.picked   -- the one the question names, whatever is picked when you answer
    T().Confirm(GetString(SI_LIBFURY_W_DELETE), zo_strformat(GetString(SI_FURYSARMORY_DELETE_THIS_CANT_BE_UNDONE), tostring(var.name)),
        GetString(SI_LIBFURY_W_DELETE), function()
        Vars()[id] = nil
        if A.Char().current == id then A.Char().current = nil end
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_DELETED_2), tostring(var.name)))
        if I.picked == id then I.picked = nil end
        ShowPicked()
        A.RefreshWindow()
    end, nil, "danger")
end

I.SaveNew, I.SaveOver, I.Rename, I.Delete = SaveNew, SaveOver, Rename, Delete
