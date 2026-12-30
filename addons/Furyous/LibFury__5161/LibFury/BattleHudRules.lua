-- Battle HUD, the two things above the boxes: the starter kit of the role you look at, and "Rules for every box",
-- which takes the card's place. The rules are the ones of the "All role toolsets" settings box (AllRoles.lua).

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox
local B = Roles.BattleHud
local Rules, Kits = B.Rules, B.Kits

local NAME = "LibFury_BattleHudRules"
local ROW_H, GAP = 28, 6
local NO_KIT = ""
Kits.HEIGHT = 108

local T, scroll, child, width
local rows, drops = {}, {}
local follow, kit, rulesRow

local function Under(control, above, gap)
    control:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, gap or GAP)
    return control
end

local function TipEnter(label) T.ShowTip(label, Roles.Pieces.Text(label.furyTip)) end
local function TipExit() T.HideTip() end
local TIP_OWN = { OnMouseEnter = TipEnter, OnMouseExit = TipExit }

local function Name(name, parent, text, tip)
    local label = L.Make(name, parent, "Label", TIP_OWN)
    label:SetFont(T.Font(L.FONT_16))
    T.Paint(label, T.TEXT)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetText(text)
    label:SetMouseEnabled(tip ~= nil)
    label.furyTip = tip
    return label
end

-- A rule with the three role icons.
local function ChipRow(i, entry, above)
    local name = NAME .. "Row" .. i
    local row = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    row:SetDimensions(width, ROW_H)
    Under(row, above, i == 1 and 12 or 0)
    row.chips = B.Chips(name .. "Chips", row)
    row.chips:SetAnchor(RIGHT, row, RIGHT, 0, 0)
    local label = Name(name .. "Name", row, GetString(entry[1]), entry[2])
    label:SetAnchor(LEFT, row, LEFT, 0, 0)
    label:SetAnchor(RIGHT, row.chips, LEFT, -8, 0)
    row.rule, row.what = entry[3], GetString(entry[1])
    return row
end

-- A rule with one choice for every role: its name, and under it the settings page's own drop-down as a button.
local function DropRow(i, option, above)
    local name = NAME .. "Drop" .. i
    local row = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    row:SetDimensions(width, ROW_H * 2)
    Under(row, above, 10)
    local label = Name(name .. "Name", row, option.name, option.tooltip)
    label:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    label:SetWidth(width)
    row.button = T.DropDown(name .. "Button", row)
    row.button:SetAnchor(TOPLEFT, label, BOTTOMLEFT, 0, 2)
    row.option, row.choices = option, {}
    for n, text in ipairs(option.choices) do row.choices[n] = { id = option.choicesValues[n], label = text } end
    return row
end

local function DrawDrop(row)
    local option = row.option
    T.SetDrop(row.button, { choices = row.choices, value = option.getFunc(), tip = option.tooltip, min = 160,
        onPick = function(value)
            option.setFunc(value)
            B.Redraw()
        end })
end

local function BuildFollow(above)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Follow", child, "ZO_CheckButton")
    box:SetDimensions(20, 20)
    Under(box, above, 14)
    local words = Name(NAME .. "FollowWords", child, GetString(SI_LIBFURY_FOLLOW_ROLE), SI_LIBFURY_FOLLOW_ROLE_TIP)
    words:SetAnchor(LEFT, box, RIGHT, 8, 0)
    words:SetWidth(width - 28)
    ZO_CheckButton_SetToggleFunction(box, function(_, checked)
        Roles.SetFollow(checked == true)
        B.Redraw()
    end)
    return box
end

function Rules.Build(theme, win, cardWidth, top, pad)
    T, width = theme, cardWidth - pad
    scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME, win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPRIGHT, win, TOPRIGHT, -pad, top)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -pad, -pad)
    scroll:SetWidth(cardWidth)
    child = scroll:GetNamedChild("ScrollChild")
    local title = RoleBox.Label(T, NAME .. "Title", child, 22, T.BLUE)
    title:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    title:SetWidth(width)
    title:SetText(GetString(SI_LIBFURY_BH_RULES))
    local text = Under(RoleBox.Label(T, NAME .. "Text", child, 16, T.SUB), title)
    text:SetWidth(width)
    text:SetText(GetString(SI_LIBFURY_BH_RULES_TEXT))
    local above = text
    for i, entry in ipairs(Roles.SharedRules()) do
        rows[i] = ChipRow(i, entry, above)
        above = rows[i]
    end
    follow = BuildFollow(above)
    above = follow
    for i, option in ipairs({ Roles.SharedAfterFight(B.Viewed().about), Roles.SharedNames() }) do
        drops[i] = DropRow(i, option, above)
        above = drops[i]
    end
end

-- Shown in place of the card while "Rules for every box" is picked.
function Rules.Draw()
    local shown = B.sel == "rules"
    scroll:SetHidden(not shown)
    if not shown then return end
    for _, row in ipairs(rows) do row.chips.Set(row.rule, row.what) end
    ZO_CheckButton_SetCheckState(follow, Roles.Follow())
    for _, row in ipairs(drops) do DrawDrop(row) end
end

-- The starter kit: the toolset's own three steps. A kit turns on what its step and the steps before it suggest.
local function KitFields(A, index)
    local fields = {}
    for i = 1, index do
        for _, field in ipairs(A.STEPS[i].on) do
            if A.defaults[field] ~= nil then fields[#fields + 1] = field end
        end
    end
    return fields
end

local function FieldName(A, field)
    local piece = Roles.Pieces.byKey[string.sub(field, 1, -3)]
    if piece and string.sub(field, -2) == "On" then return B.Title(piece) end
    local option = A.WalkOption(field)
    return option and option.name or nil
end

local function KitNames(A, fields)
    local names = {}
    for _, field in ipairs(fields) do names[#names + 1] = FieldName(A, field) end
    return table.concat(names, ", ")
end

local function TurnOn(A, index)
    local sv = A.SV()
    for _, field in ipairs(KitFields(A, index)) do sv[field] = true end
    sv.step = A.STEPS[index].key
    Roles.Refresh()
    B.Redraw()
end

-- Names what kit `index` of toolset A turns on, and turns it on after a yes. Start here asks the same way.
function Kits.Ask(A, index)
    local yes = GetString(SI_LIBFURY_BH_KIT_YES)
    local text = string.format(GetString(SI_LIBFURY_BH_KIT_ASK), Roles.Name(A.about.key), KitNames(A, KitFields(A, index)))
    A.Theme.Confirm(A.STEPS[index].name, text, yes, function() TurnOn(A, index) end)
end

local function PickKit(key)
    local A = B.Viewed()
    if not A or key == NO_KIT then return end
    for index, step in ipairs(A.STEPS) do
        if step.key == key then
            return Kits.Ask(A, index)
        end
    end
end

local function RulesUp(row, button, upInside)
    if upInside and button == MOUSE_BUTTON_INDEX_LEFT then B.Select("rules") end
end
local function RulesEnter(row)
    row.back:SetHidden(false)
    T.ShowTip(row, GetString(SI_LIBFURY_BH_RULES_TIP))
end
local function RulesExit(row)
    row.back:SetHidden(B.sel ~= "rules")
    T.HideTip()
end
local RULES_OWN = { OnMouseUp = RulesUp, OnMouseEnter = RulesEnter, OnMouseExit = RulesExit }

-- The block on top of the shelf: "Starter kit" with its drop-down, a line of help, and the row that opens the rules.
function Kits.Build(theme, parent, rowWidth)
    T = theme
    local name = NAME .. "Kit"
    local block = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    block:SetDimensions(rowWidth, Kits.HEIGHT)
    local label = RoleBox.Label(T, name .. "Name", block, 20, T.BLUE)
    label:SetAnchor(TOPLEFT, block, TOPLEFT, 0, 4)
    label:SetText(GetString(SI_LIBFURY_BH_KIT))
    kit = T.DropDown(name .. "Pick", block)
    kit:SetAnchor(TOPRIGHT, block, TOPRIGHT, -4, 0)
    local note = RoleBox.Label(T, name .. "Note", block, 15, T.SUB)
    note:SetAnchor(TOPLEFT, block, TOPLEFT, 0, 32)
    note:SetWidth(rowWidth)
    note:SetMaxLineCount(2)
    note:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    note:SetText(GetString(SI_LIBFURY_BH_KIT_NOTE))
    rulesRow = L.Make(name .. "Rules", block, "Control", RULES_OWN)
    rulesRow:SetDimensions(rowWidth, 30)
    rulesRow:SetAnchor(BOTTOMLEFT, block, BOTTOMLEFT, 0, -4)
    rulesRow:SetMouseEnabled(true)
    rulesRow.back = T.Rect(name .. "RulesBack", rulesRow, T.SELECT, DL_BACKGROUND, 2)
    rulesRow.back:SetAnchorFill(rulesRow)
    local words = RoleBox.Label(T, name .. "RulesName", rulesRow, 18, T.TEXT)
    words:SetAnchor(LEFT, rulesRow, LEFT, 8, 0)
    words:SetText(GetString(SI_LIBFURY_BH_RULES))
    return block
end

function Kits.Draw()
    local A = B.Viewed()
    if not A then return end
    local choices = { { id = NO_KIT, label = GetString(SI_LIBFURY_BH_KIT_PICK) } }
    for _, step in ipairs(A.STEPS or {}) do choices[#choices + 1] = { id = step.key, label = step.name } end
    T.SetDrop(kit, { choices = choices, value = A.SV().step or NO_KIT, allId = NO_KIT, onPick = PickKit, min = 140,
        tip = GetString(SI_LIBFURY_BH_KIT_TIP) })
    rulesRow.back:SetHidden(B.sel ~= "rules")
end
