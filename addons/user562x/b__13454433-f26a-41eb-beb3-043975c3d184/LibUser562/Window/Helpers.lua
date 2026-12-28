local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local TEXT_FOCUSED = P.TEXT_FOCUSED
local TEXT_NORMAL = P.TEXT_NORMAL

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Resolve(value, ...)
    if type(value) == "function" then return value(...) end
    return value
end

local function ResolveText(value)
    local v = Resolve(value)
    if v == nil then return "" end
    if type(v) == "number" then return GetString(v) end
    return tostring(v)
end

local function IsDisabled(opt)
    return opt ~= nil and Resolve(opt.disabled) == true
end

local function GetValue(opt)
    if opt and type(opt.getFunc) == "function" then return opt.getFunc() end
    return nil
end

local function GetChoices(opt)
    local choices = Resolve(opt and opt.choices)
    if type(choices) ~= "table" then return {} end
    return choices
end

local function ChoiceValue(choice)
    if type(choice) == "table" then
        if choice.value ~= nil then return choice.value end
        return choice.name
    end
    return choice
end

local function ChoiceName(choice)
    if type(choice) == "table" then
        if choice.name ~= nil then return ResolveText(choice.name) end
        return tostring(choice.value)
    end
    return tostring(choice)
end

local function FindChoiceIndex(opt, value)
    local choices = GetChoices(opt)
    for i = 1, #choices do
        if ChoiceValue(choices[i]) == value then return i end
    end
    for i = 1, #choices do
        if ChoiceName(choices[i]) == value then return i end
    end
    return nil
end

local function IsCustomStyle(opt)
    return opt ~= nil and opt.type == "stylecolor" and GetValue(opt) == opt.customValue
end

local function GetStyleColor(opt)
    if opt and type(opt.getColor) == "function" then
        local r, g, b = opt.getColor()
        return r or 1, g or 1, b or 1
    end
    return 1, 1, 1
end

local function SelectedSet(opt)
    local set = {}
    local values = GetValue(opt)
    if type(values) == "table" then
        for _, v in ipairs(values) do set[v] = true end
    end
    return set
end

local function ToggleText(opt, value)
    if opt.preset == "YES_NO" then
        return GetString(value and SI_YES or SI_NO)
    end
    if opt.preset == "SHOW_HIDE" then
        return value and "Show" or "Hide"
    end
    return GetString(value and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)
end

local function ToggleChoices(opt)
    return {
        { name = ToggleText(opt, true),  value = true  },
        { name = ToggleText(opt, false), value = false },
    }
end

local CHOOSE_TOGGLES = { ["Enabled"] = true, ["Character Settings"] = true }

local function IsChooseToggle(opt)
    if type(opt) ~= "table" or opt.type ~= "toggle" then return false end
    local names = S.panel and S.panel.menu and S.panel.menu.chooseToggles
    if names == nil then names = CHOOSE_TOGGLES end
    return type(names) == "table" and names[ResolveText(opt.name)] == true
end

local function ChecklistText(opt)
    local set = SelectedSet(opt)
    local names = {}
    local choices = GetChoices(opt)
    for i = 1, #choices do
        if set[ChoiceValue(choices[i])] then names[#names + 1] = ChoiceName(choices[i]) end
    end
    if #names == 0 then return ResolveText(opt.noSelectionText or "None") end
    return table.concat(names, ", ")
end

local function SliderNumberText(opt, value)
    local step = opt.step or 1
    if step >= 1 and math.floor(step) == step then
        return tostring(math.floor((tonumber(value) or 0) + 0.5))
    end
    return string.format("%.2f", tonumber(value) or 0)
end

local function SliderStep(opt, value, steps)
    local min, max, step = opt.min or 0, opt.max or 100, opt.step or 1
    local v = (tonumber(value) or min) + steps * step
    if v < min then v = min end
    if v > max then v = max end
    v = min + math.floor((v - min) / step + 0.5) * step
    if v > max then v = max end
    return v
end

local function SetLabelColor(label, focused)
    local c = focused and TEXT_FOCUSED or TEXT_NORMAL
    label:SetColor(c[1], c[2], c[3], c[4])
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.Resolve = Resolve
P.ResolveText = ResolveText
P.IsDisabled = IsDisabled
P.GetValue = GetValue
P.GetChoices = GetChoices
P.ChoiceValue = ChoiceValue
P.ChoiceName = ChoiceName
P.FindChoiceIndex = FindChoiceIndex
P.IsCustomStyle = IsCustomStyle
P.GetStyleColor = GetStyleColor
P.SelectedSet = SelectedSet
P.ToggleText = ToggleText
P.ToggleChoices = ToggleChoices
P.IsChooseToggle = IsChooseToggle
P.ChecklistText = ChecklistText
P.SliderNumberText = SliderNumberText
P.SliderStep = SliderStep
P.SetLabelColor = SetLabelColor
