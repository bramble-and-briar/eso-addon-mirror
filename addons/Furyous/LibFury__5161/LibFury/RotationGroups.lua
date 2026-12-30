-- The rotation bar's window, the page "By group": a box for each job with its skills in it. Drag a skill to another
-- box, or in front of another skill; the drop-down in a box does the same with a click.

local L = LibFury
local RoleBox, Rot = L.RoleBox, L.Roles.Rotation
local W = Rot.Window

local COLUMNS, GAP = 2, 12
local BOX_W = math.floor((W.WIDTH - GAP) / COLUMNS)
local HEAD_H, CHIP_H, FOOT_H, PAD = 54, 36, 38, 10
local ICON = 30
local MOVED = 6                 -- a press that moves this far is a drag

local TEXT = { dot = SI_LIBFURY_ROT_JOB_DOT_TEXT, spam = SI_LIBFURY_ROT_JOB_SPAM_TEXT, execute = SI_LIBFURY_ROT_JOB_EXECUTE_TEXT,
    buff = SI_LIBFURY_ROT_JOB_BUFF_TEXT, build = SI_LIBFURY_ROT_JOB_BUILD_TEXT, charge = SI_LIBFURY_ROT_JOB_CHARGE_TEXT,
    ult = SI_LIBFURY_ROT_JOB_ULT_TEXT, toggle = SI_LIBFURY_ROT_JOB_TOGGLE_TEXT,
    heal = SI_LIBFURY_ROT_JOB_HEAL_TEXT, refill = SI_LIBFURY_ROT_JOB_REFILL_TEXT, never = SI_LIBFURY_ROT_JOB_NEVER_TEXT }

local boxes, chips = {}, {}
local ghost, drag

-- Dragging

local FOLLOW = W.NAME .. "Drag"

local function Under(list)
    for _, control in pairs(list) do
        if not control:IsHidden() and MouseIsOver(control) then return control end
    end
end

local function Follow()
    local x, y = GetUIMousePosition()
    if not drag.moved and math.abs(x - drag.x) + math.abs(y - drag.y) < MOVED then return end
    if not drag.moved then
        drag.moved = true
        ghost:SetTexture(drag.skill.icon)
        ghost:SetHidden(false)
    end
    ghost:ClearAnchors()
    ghost:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
end

local function StopDrag()
    if not drag then return nil end
    local was = drag
    drag = nil
    EVENT_MANAGER:UnregisterForUpdate(FOLLOW)
    ghost:SetHidden(true)
    return was
end

local function ChipDown(chip, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local x, y = GetUIMousePosition()
    drag = { skill = chip.skill, x = x, y = y }
    -- check-ok timer-every-frame: follows the mouse only while a skill is held down
    EVENT_MANAGER:RegisterForUpdate(FOLLOW, 0, Follow)
end

local function ChipUp(chip, button)
    if button == MOUSE_BUTTON_INDEX_RIGHT then return W.More(chip, chip.skill) end
    local was = StopDrag()
    if not was or not was.moved then return end
    local box = Under(boxes)
    if not box then return end
    local before = Under(chips)
    W.SetJob(was.skill, box.job, before and before ~= chip and before.skill.key or nil)
end

local function ChipEnter(chip)
    chip.back:SetHidden(false)
    W.T.ShowTip(chip, W.PlaceName(chip.skill) .. "\n" .. GetString(SI_LIBFURY_ROT_DRAG_TIP))
end
local function ChipExit(chip)
    chip.back:SetHidden(true)
    W.T.HideTip()
end
local CHIP_OWN = { OnMouseDown = ChipDown, OnMouseUp = ChipUp, OnMouseEnter = ChipEnter, OnMouseExit = ChipExit,
    OnEffectivelyHidden = StopDrag }

local function Chip(parent, i)
    if chips[i] then return chips[i] end
    local T, name = W.T, W.NAME .. "Chip" .. i
    local chip = L.Make(name, parent, "DragControl", CHIP_OWN)
    chip:SetDimensions(BOX_W - 2 * PAD, CHIP_H)
    chip:SetMouseEnabled(true)
    chip.back = T.Rect(name .. "Back", chip, T.SELECT, DL_BACKGROUND, 3)
    chip.back:SetAnchorFill(chip)
    chip.back:SetHidden(true)
    chip.icon = T.Rect(name .. "Icon", chip, T.TEXT, DL_CONTROLS, 2)
    chip.icon:SetDimensions(ICON, ICON)
    chip.icon:SetAnchor(LEFT, chip, LEFT, 2, 0)
    chip.label = RoleBox.Label(T, name .. "Name", chip, 17, T.TEXT)
    chip.label:SetAnchor(LEFT, chip.icon, RIGHT, 8, 0)
    chip.label:SetWidth(BOX_W - 2 * PAD - ICON - 14)
    chip.label:SetMaxLineCount(1)
    chip.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    chips[i] = chip
    return chip
end

-- The boxes

local function Box(parent, job)
    if boxes[job] then return boxes[job] end
    local T, name = W.T, W.NAME .. "Group" .. job
    local box = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    box.job = job
    box:SetWidth(BOX_W)
    T.Rect(name .. "Back", box, T.STRIPE, DL_BACKGROUND, 1):SetAnchorFill(box)
    local title = RoleBox.Label(T, name .. "Title", box, 19, T.BLUE)
    title:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, 6)
    title:SetText(W.JobName(job))
    local text = RoleBox.Label(T, name .. "Text", box, 15, T.SUB)
    text:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 0)
    text:SetWidth(BOX_W - 2 * PAD)
    text:SetMaxLineCount(1)
    text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    text:SetText(GetString(TEXT[job]))
    box.add = T.DropDown(name .. "Add", box)
    box.add:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, PAD, -6)
    boxes[job] = box
    return box
end

-- The skills that could go into a box, for its drop-down.
local function AddChoices(job, skills)
    local choices = { { id = 0, label = GetString(SI_LIBFURY_ROT_ADD) } }
    for _, skill in ipairs(skills) do
        if skill.job ~= job and not Rot.Refuses(skill, job) then
            choices[#choices + 1] = { id = skill.key, label = skill.name }
        end
    end
    return choices
end

local function DrawBox(box, skills, used, byKey)
    local n = 0
    for _, skill in ipairs(skills) do
        if skill.job == box.job then
            n = n + 1
            local chip = Chip(box:GetParent(), used + n)
            chip.skill = skill
            chip.icon:SetTexture(skill.icon)
            chip.label:SetText(skill.name)
            chip:ClearAnchors()
            chip:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, HEAD_H + (n - 1) * CHIP_H)
            chip:SetHidden(false)
        end
    end
    W.T.SetDrop(box.add, { choices = AddChoices(box.job, skills), value = 0, min = 160, onPick = function(key)
        if byKey[key] then W.SetJob(byKey[key], box.job) end
    end })
    local height = HEAD_H + math.max(n, 1) * CHIP_H + FOOT_H
    box:SetHeight(height)
    return n, height
end

local function BuildGhost()
    ghost = W.T.Rect(W.NAME .. "Ghost", GuiRoot, W.T.TEXT, DL_OVERLAY, 5)
    ghost:SetDrawTier(DT_HIGH)
    ghost:SetDimensions(ICON, ICON)
    ghost:SetHidden(true)
end

table.insert(W.pages, 2, { key = "groups", name = SI_LIBFURY_ROT_BY_GROUP, Draw = function(child)
    if not ghost then BuildGhost() end
    local skills, byKey, used = W.Skills(), {}, 0
    for _, skill in ipairs(skills) do byKey[skill.key] = skill end
    local y = { 0, 0 }
    for i, job in ipairs(Rot.JOBS) do
        local column = (i - 1) % COLUMNS + 1
        local box = Box(child, job)
        local count, height = DrawBox(box, skills, used, byKey)
        used = used + count
        box:ClearAnchors()
        box:SetAnchor(TOPLEFT, child, TOPLEFT, (column - 1) * (BOX_W + GAP), y[column])
        y[column] = y[column] + height + GAP
    end
    for i = used + 1, #chips do chips[i]:SetHidden(true) end
    child:SetHeight(math.max(y[1], y[2]))
end })
