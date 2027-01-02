-- The rotation bar's window, two of its pages: "My skills", one row for each skill with its job, and "My opener".

local L = LibFury
local RoleBox, Rot = L.RoleBox, L.Roles.Rotation
local W = Rot.Window
local Say = W.Say

local ROW_H, ICON = 48, 38
local JOB_X, JOB_W, CHOICE_W, MORE_W = 340, 180, 190, 90
local GAP = 8

local function Icon(name, parent, T)
    local icon = T.Rect(name, parent, T.TEXT, DL_CONTROLS, 2)
    icon:SetDimensions(ICON, ICON)
    icon:SetAnchor(LEFT, parent, LEFT, 0, 0)
    return icon
end

local function Row(name, parent, T, i)
    local row = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    row:SetDimensions(W.WIDTH, ROW_H)
    row:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, (i - 1) * ROW_H)
    row.icon = Icon(name .. "Icon", row, T)
    row.label = RoleBox.Label(T, name .. "Name", row, 18, T.TEXT)
    row.label:SetAnchor(TOPLEFT, row.icon, TOPRIGHT, 10, -2)
    row.sub = RoleBox.Label(T, name .. "Sub", row, 15, T.SUB)
    row.sub:SetAnchor(TOPLEFT, row.label, BOTTOMLEFT, 0, -2)
    for _, label in ipairs({ row.label, row.sub }) do
        label:SetWidth(JOB_X - ICON - 20)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    return row
end

-- My skills

local function MoreTip(skill)
    local tip = GetString(SI_LIBFURY_ROT_MORE_TIP)
    if not Rot.MayWait(W.Saved(), skill) then return tip end
    return tip .. "\n" .. GetString(SI_LIBFURY_ROT_CORPSE_TIP)
end

local rows = {}
local function SkillRow(parent, i)
    if rows[i] then return rows[i] end
    local T, name = W.T, W.NAME .. "Skill" .. i
    local row = Row(name, parent, T, i)
    row.job = T.DropDown(name .. "Job", row)
    row.job:SetAnchor(LEFT, row, LEFT, JOB_X, 0)
    row.choice = T.DropDown(name .. "Choice", row)
    row.choice:SetAnchor(LEFT, row, LEFT, JOB_X + JOB_W + GAP, 0)
    row.more = T.Button(name .. "More", row, GetString(SI_LIBFURY_ROT_MORE) .. T.ARROW, function() W.More(row.more, row.skill) end,
        function() return MoreTip(row.skill) end)
    row.more:SetWidth(MORE_W)
    row.more:SetAnchor(RIGHT, row, RIGHT, 0, 0)
    rows[i] = row
    return row
end

-- The small line under a skill's name: where it is, your damage with it, and what you set besides its job.
local function SubText(skill, saved, damage)
    local parts = { W.PlaceName(skill) }
    local own = damage[skill.key]
    if own then parts[#parts + 1] = Say(SI_LIBFURY_ROT_PER_CAST, L.Num(own)) end
    if saved.fresh and saved.fresh[skill.key] then parts[#parts + 1] = GetString(SI_LIBFURY_ROT_NEW) end
    if saved.also[skill.key] then parts[#parts + 1] = GetString(SI_LIBFURY_ROT_ALSO_SHORT) end
    if skill.onCorpse then parts[#parts + 1] = GetString(SI_LIBFURY_ROT_CORPSE_SHORT) end
    if saved.free[skill.key] then parts[#parts + 1] = GetString(SI_LIBFURY_ROT_FREE_SHORT) end
    return table.concat(parts, " · ")
end

local function JobChoices(skill)
    local choices = {}
    for _, job in ipairs(Rot.JOBS) do
        if job == skill.job or not Rot.Refuses(skill, job) then
            choices[#choices + 1] = { id = job, label = W.JobName(job) }
        end
    end
    return choices
end

local function DrawSkill(row, skill, saved, damage)
    row.skill = skill
    row:SetHidden(false)
    row.icon:SetTexture(skill.icon)
    row.label:SetText(skill.name)
    row.sub:SetText(SubText(skill, saved, damage))
    local tip = GetString(SI_LIBFURY_ROT_JOB_TIP)
    W.T.SetDrop(row.job, { choices = JobChoices(skill), value = skill.job, min = JOB_W, tip = tip,
        onPick = function(job) W.SetJob(skill, job) end })
    row.job:SetWidth(JOB_W)
    local choice = W.Choice(skill)
    row.choice:SetHidden(choice == nil)
    if not choice then return end
    choice.min, choice.tip = CHOICE_W, GetString(W.CHOICE_TIP[skill.job])
    W.T.SetDrop(row.choice, choice)
    row.choice:SetWidth(CHOICE_W)
end

W.CHOICE_TIP = { dot = SI_LIBFURY_ROT_TIME_TIP, buff = SI_LIBFURY_ROT_TIME_TIP, execute = SI_LIBFURY_ROT_EXE_TIP,
    charge = SI_LIBFURY_ROT_CHARGES_TIP, ult = SI_LIBFURY_ROT_ULT_TIP, heal = SI_LIBFURY_ROT_HEAL_TIP,
    refill = SI_LIBFURY_ROT_REFILL_TIP }

W.pages[#W.pages + 1] = { key = "skills", name = SI_LIBFURY_ROT_WINDOW, Draw = function(child)
    local skills, saved, damage = W.Skills(), W.Saved(), W.Damage()
    for i, skill in ipairs(skills) do DrawSkill(SkillRow(child, i), skill, saved, damage) end
    for i = #skills + 1, #rows do rows[i]:SetHidden(true) end
    child:SetHeight(#skills * ROW_H)
end }

-- My opener

local steps, add, head = {}, nil, nil
local HEAD_H = 56

local function TakeOut(i)
    table.remove(W.Saved().opener, i)
    W.Changed()
end

local function StepRow(parent, i)
    if steps[i] then return steps[i] end
    local T, name = W.T, W.NAME .. "Step" .. i
    local row = Row(name, parent, T, i)
    row:ClearAnchors()
    row:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, HEAD_H + (i - 1) * ROW_H)
    row.out = T.Button(name .. "Out", row, GetString(SI_LIBFURY_ROT_STEP_REMOVE), function() TakeOut(i) end,
        GetString(SI_LIBFURY_ROT_STEP_OUT))
    row.out:SetAnchor(LEFT, row, LEFT, JOB_X, 0)
    T.FitButton(row.out, 100)
    steps[i] = row
    return row
end

local function BuildOpener(parent)
    local T = W.T
    head = RoleBox.Label(T, W.NAME .. "OpenerHead", parent, 16, T.SUB)
    head:SetWidth(W.WIDTH)
    head:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    head:SetText(Say(SI_LIBFURY_ROT_OPENER_TEXT, Rot.OPENER_MOST))
    add = T.DropDown(W.NAME .. "OpenerAdd", parent)
end

W.pages[#W.pages + 1] = { key = "opener", name = SI_LIBFURY_ROT_OPENER, Draw = function(child)
    if not head then BuildOpener(child) end
    local opener, byKey, n = W.Saved().opener, {}, 0
    local choices = { { id = 0, label = GetString(SI_LIBFURY_ROT_OPENER_PICK) } }
    for _, skill in ipairs(W.Skills()) do
        byKey[skill.key] = skill
        if skill.job ~= "never" and skill.job ~= "heal" then
            choices[#choices + 1] = { id = skill.key, label = skill.name }
        end
    end
    for i, key in ipairs(opener) do
        local row, skill = StepRow(child, i), byKey[key]
        row:SetHidden(false)
        row.icon:SetTexture(skill and skill.icon or GetAbilityIcon(key))
        row.label:SetText(string.format("%d. %s", i, skill and skill.name or zo_strformat(SI_ABILITY_NAME, GetAbilityName(key))))
        row.sub:SetText(skill and W.PlaceName(skill) or GetString(SI_LIBFURY_ROT_NOT_ON_BARS))
        n = i
    end
    for i = n + 1, #steps do steps[i]:SetHidden(true) end
    W.T.SetDrop(add, { choices = choices, value = 0, min = 240, onPick = function(key)
        if byKey[key] then W.AddToOpener(byKey[key]) end
    end })
    add:ClearAnchors()
    add:SetAnchor(TOPLEFT, child, TOPLEFT, 0, HEAD_H + n * ROW_H + GAP)
    child:SetHeight(HEAD_H + (n + 1) * ROW_H)
end }
