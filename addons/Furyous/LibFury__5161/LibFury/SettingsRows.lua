-- The settings window, part 2: one row of a page. W = the window (SettingsWindow.lua), P = the page being built:
-- P.page the control, P.width, and P.previous and P.height for what is on it so far.

local L = LibFury
local Inner = L.inner
local S = Inner.Settings
local Paint, NamePicks, ShowsSaved = Inner.Paint, Inner.NamePicks, Inner.ShowsSaved
local Value, Plain, Suggested, TipOf, Off = S.Value, S.Plain, S.Suggested, S.TipOf, S.Off

local ROW_H = 30
local WIDGET_W = 230   -- room on the right of a row for its check box, slider or list
local CHECK_W = 76     -- the same for a check box alone, in a row with a hint under its name
local STACK_H = 34     -- room under the name for the widget, on a narrow page

local function NewName(W)
    W.count = W.count + 1
    return W.name .. "C" .. W.count
end

local function Label(W, parent, font, color, w)
    local label = WINDOW_MANAGER:CreateControl(NewName(W), parent, CT_LABEL)
    label:SetFont(font)
    Paint(label, color)
    label:SetWidth(w)
    return label
end

-- The next thing on the page, `gap` under the one before.
local function Place(P, control, h, gap)
    if P.previous then
        control:SetAnchor(TOPLEFT, P.previous, BOTTOMLEFT, 0, gap)
        P.height = P.height + gap
    else
        control:SetAnchor(TOPLEFT, P.page, TOPLEFT, 0, 0)
    end
    P.previous = control
    P.height = P.height + h
end

-- A row: the name on the left (wraps when long) and the widget on the right.
local function Row(P, option, widgetHeight)
    local T, W, page, width = P.T, P.W, P.page, P.width
    local row = WINDOW_MANAGER:CreateControl(NewName(W), page, CT_CONTROL)
    row:SetMouseEnabled(true)
    local hint = W.walk and Value(option.hint)
    -- On a narrow page (a card, P.stack) the widget sits under the name, and a check box beside it.
    local isCheck = option.type == "checkbox"
    local stack = P.stack and not isCheck
    local textWidth = width - ((hint or P.stack) and isCheck and CHECK_W or WIDGET_W) - 16
    if stack then textWidth = width end
    local label = Label(W, row, T.FONT_BODY, T.TEXT, textWidth)
    -- "suggested" after the name, in a walkthrough only. A word, not a color alone. Set
    -- before the row is measured, so a name that wraps gets its full height.
    if W.walk and option.type == "checkbox" and (Suggested(option) or type(option.suggested) == "function") then
        label:SetText(Plain(Value(option.name)) .. GetString(SI_LIBFURY_SUGGESTED))
    else
        label:SetText(Plain(Value(option.name)))
    end
    local textHeight = label:GetTextHeight()
    if stack then
        label:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 4)
    elseif hint then
        label:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 4)
        local line = Label(W, row, T.Font(L.FONT_16), T.SUB, textWidth)
        line:SetText(hint)
        line:SetAnchor(TOPLEFT, label, BOTTOMLEFT, 0, 0)
        textHeight = textHeight + line:GetTextHeight()
    else
        label:SetAnchor(LEFT, row, LEFT, 0, 0)
    end
    local h = zo_max(ROW_H, textHeight + 8, widgetHeight or 0)
    if stack then h = textHeight + 8 + STACK_H end
    row.side, row.dy = stack and BOTTOMRIGHT or RIGHT, stack and -4 or 0   -- where its widget goes
    row:SetDimensions(width, h)
    local light = T.Rect(NewName(W), row, T.VIOLET, DL_BACKGROUND, 2)
    light:SetAnchor(TOPLEFT, row, TOPLEFT, -6, 0)
    light:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 6, 0)
    T.FadeRight(light, T.VIOLET, 0.16)
    light:SetHidden(true)
    row:SetHandler("OnMouseEnter", function(self)
        light:SetHidden(false)
        local tipText = TipOf(option, W.walk)
        if tipText then T.ShowTipAt(self, tipText, BOTTOMLEFT, label, TOPLEFT, 0, -4) end
    end)
    row:SetHandler("OnMouseExit", function() light:SetHidden(true) T.HideTip() end)
    row.label = label
    Place(P, row, h, 4)
    return row
end

local function AddCheckbox(P, option)
    local T, W, page = P.T, P.W, P.page
    local row = Row(P, option)
    -- The game's own check box.
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NewName(W), row, "ZO_CheckButton")
    box:SetDimensions(20, 20)
    box:SetAnchor(RIGHT, row, RIGHT, -4, 0)
    -- On or Off in words beside the box, so it never rests on color alone.
    local word = Label(W, row, T.FONT_BOLD, T.SUB, 40)
    word:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    word:SetAnchor(RIGHT, box, LEFT, -8, 0)
    local function Refresh()
        local on = option.getFunc() == true
        local off = Off(option)
        ZO_CheckButton_SetCheckState(box, on)
        ZO_CheckButton_SetEnableState(box, not off)
        word:SetText(on and (GetString(SI_CHECK_BUTTON_ON)) or GetString(SI_CHECK_BUTTON_OFF))
        Paint(word, off and T.MUTED or (on and T.GOOD or T.MUTED))
        Paint(row.label, off and T.MUTED or T.TEXT)
        if W.walk and type(option.suggested) == "function" then
            if option.suggested() then
                row.label:SetText(Plain(Value(option.name)) .. GetString(SI_LIBFURY_SUGGESTED))
            else
                row.label:SetText(Plain(Value(option.name)))
            end
        end
    end
    ZO_CheckButton_SetToggleFunction(box, function(_, checked)
        option.setFunc(checked == true)
        W.Changed()
    end)
    row:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or Off(option) then return end
        option.setFunc(option.getFunc() ~= true)
        PlaySound(SOUNDS.DEFAULT_CLICK)
        W.Changed()
    end)
    page.refresh[#page.refresh + 1] = Refresh
end

local function AddSlider(P, option)
    local T, W, page = P.T, P.W, P.page
    local row = Row(P, option)
    local value = Label(W, row, T.FONT_BOLD, T.TEXT, 48)
    value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    value:SetAnchor(row.side, row, row.side, -4, row.dy * 2)
    -- The game's own slider (ZO_Slider) in both themes; Fury's theme tints its track
    -- violet, the ESO theme leaves it as the game draws it.
    local slider = WINDOW_MANAGER:CreateControlFromVirtual(NewName(W), row, "ZO_Slider")
    slider:SetDimensions(WIDGET_W - 64, 16)
    slider:SetAnchor(RIGHT, value, LEFT, -10, 0)
    slider:SetMinMax(option.min, option.max)
    slider:SetValueStep(option.step or 1)
    local track = slider:GetNamedChild("Backdrop")
    if not T.ESO then track:SetCenterColor(T.VOID:UnpackRGBA()) end
    local function Refresh()
        local off = Off(option)
        local v = option.getFunc() or option.min
        slider:SetValue(v)
        slider:SetEnabled(not off)
        value:SetText(tostring(v))
        Paint(value, off and T.MUTED or T.TEXT)
        Paint(row.label, off and T.MUTED or T.TEXT)
        if not T.ESO then track:SetEdgeColor((off and T.EDGE or T.VIOLET):UnpackRGBA()) end
    end
    slider:SetHandler("OnValueChanged", function(_, v, reason)
        if reason == EVENT_REASON_SOFTWARE then return end
        local step = option.step or 1
        v = zo_round(v / step) * step
        value:SetText(tostring(v))
        option.setFunc(v)
    end)
    slider:SetHandler("OnSliderReleased", W.Changed)
    page.refresh[#page.refresh + 1] = Refresh
end

-- A dropdown that keeps several picks (only added; single pick is unchanged)
local function AddMultiDropdown(P, option, row, combo, drop)
    local T, W, page = P.T, P.W, P.page
    if option.multiSelectNames then
        NamePicks(option, combo:GetNamedChild("SelectedItemText"), drop)
    end
    drop:EnableMultiSelect(option.multiSelectTextFormatter or GetString(SI_COMBO_BOX_DEFAULT_MULTISELECTION_TEXT_FORMATTER),
        option.multiSelectNoSelectionText or GetString(SI_COMBO_BOX_DEFAULT_NO_SELECTION_TEXT))
    local function Save()
        if Off(option) then return end
        local picked = {}
        for _, item in ipairs(drop:GetSelectedItemData()) do picked[#picked + 1] = item.value end
        option.setFunc(picked)
        W.Changed()
    end
    local choices = Value(option.choices) or {}
    local values = Value(option.choicesValues) or choices
    local heads = option.choicesHeads or {}   -- [i] = true: a heading in the list, not to be ticked
    for i, choice in ipairs(choices) do
        local item = drop:CreateItemEntry(heads[i] and "|c" .. T.HEX.BLUE .. choice .. "|r" or choice, Save, not heads[i])
        item.value = values[i]
        drop:AddItem(item, ZO_COMBOBOX_SUPRESS_UPDATE)
    end
    drop:UpdateItems()
    local enabled   -- what SetEnabled was last given
    local function Refresh()
        -- Setting it again after each tick closed an open list.
        if not ShowsSaved(option, drop) then
            -- SetSelectedItemByEval picks only the first match, so one call per saved
            -- value (as LibAddonMenu does)
            drop:ClearAllSelections()
            for _, wanted in ipairs(option.getFunc() or {}) do
                drop:SetSelectedItemByEval(function(item) return item.value == wanted end, true)
            end
            drop:RefreshSelectedItemText()
        end
        local on = not Off(option)
        if on ~= enabled then
            enabled = on
            drop:SetEnabled(on)
        end
        Paint(row.label, on and T.TEXT or T.MUTED)
    end
    combo:SetHandler("OnMouseUp", function(_, button, upInside)
        if button ~= MOUSE_BUTTON_INDEX_RIGHT or not upInside or Off(option) then return end
        ClearMenu()
        AddMenuItem(GetString(SI_LIBFURY_TICK_ALL), function()
            drop:ClearAllSelections()
            for index = 1, #drop.m_sortedItems do drop:SetSelected(index, true) end
            drop:RefreshSelectedItemText()
            Save()
        end)
        AddMenuItem(GetString(SI_LIBFURY_CLEAR_ALL), function()
            drop:ClearAllSelections()
            Save()
        end)
        ShowMenu(combo)
    end, "FurySettings")
    T.Tip(combo, function() return TipOf(option) end)
    page.refresh[#page.refresh + 1] = Refresh
end

local function AddDropdown(P, option)
    local T, W, page = P.T, P.W, P.page
    local row = Row(P, option)
    -- The game's own dropdown, with the game's own list.
    local combo = WINDOW_MANAGER:CreateControlFromVirtual(NewName(W), row, "ZO_ComboBox")
    combo:SetDimensions(WIDGET_W, 28)
    combo:SetAnchor(row.side, row, row.side, 0, row.dy)
    local drop = ZO_ComboBox_ObjectFromContainer(combo)
    drop:SetSortsItems(false)
    drop:SetFont(T.FONT_BODY)
    -- MultiSelect = true, the game's own multi-pick list (like LibAddonMenu's):
    -- getFunc returns a list of choicesValues, setFunc gets one. Right-click: all or none.
    if Value(option.multiSelect) then
        AddMultiDropdown(P, option, row, combo, drop)
        return
    end
    local filled   -- the choices the list holds now, as one text
    local function Refresh()
        local choices = Value(option.choices) or {}
        local values = Value(option.choicesValues) or choices
        local key = table.concat(choices, "\n")
        if key ~= filled then
            filled = key
            drop:ClearItems()
            for i, choice in ipairs(choices) do
                local value = values[i]
                local item = drop:CreateItemEntry(choice, function()
                    option.setFunc(value)
                    W.Changed()
                end)
                drop:AddItem(item, ZO_COMBOBOX_SUPRESS_UPDATE)
            end
            drop:UpdateItems()
        end
        local current, text = option.getFunc(), ""
        for i, v in ipairs(values) do
            if v == current then text = choices[i] end
        end
        drop:SetSelectedItem(text)
        drop:SetEnabled(not Off(option))
        Paint(row.label, Off(option) and T.MUTED or T.TEXT)
    end
    T.Tip(combo, function() return TipOf(option) end)
    page.refresh[#page.refresh + 1] = Refresh
end

local function AddEditbox(P, option)
    local T, W, page = P.T, P.W, P.page
    local row = Row(P, option)
    local back = WINDOW_MANAGER:CreateControlFromVirtual(NewName(W), row, "ZO_EditBackdrop")
    back:SetDimensions(WIDGET_W, 28)
    back:SetAnchor(row.side, row, row.side, 0, row.dy)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(back:GetName() .. "Edit", back, "ZO_DefaultEditForBackdrop")
    edit:SetMaxInputChars(option.maxChars or 200)
    T.SkinEdit(back, edit)
    local function Save()
        if Off(option) then return end
        option.setFunc(edit:GetText())
        W.Changed()
    end
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnFocusLost", Save, "FurySettings")
    local function Refresh()
        if not edit:HasFocus() then edit:SetText(option.getFunc() or "") end
        edit:SetEditEnabled(not Off(option))
        Paint(row.label, Off(option) and T.MUTED or T.TEXT)
    end
    page.refresh[#page.refresh + 1] = Refresh
end

-- Two half-width buttons in a row share a line: P.half = the first one.
local function AddButton(P, option)
    local T, W, page, width = P.T, P.W, P.page, P.width
    local hint = W.walk and Value(option.hint)
    local isHalf = option.width == "half" and not hint
    local bw = isHalf and (width - 12) / 2 or zo_min(width, 260)
    local button = T.Button(NewName(W), page, Plain(Value(option.name)), function()
        option.func()
        W.Changed()
    end, function() return TipOf(option) end, option.isDangerous and "danger" or nil)
    button:SetDimensions(bw, 30)
    if isHalf and P.half then
        button:SetAnchor(LEFT, P.half, RIGHT, 12, 0)
        P.half = nil
    else
        Place(P, button, 30, 8)
        P.half = isHalf and button or nil
    end
    if hint then
        local line = Label(W, page, T.Font(L.FONT_16), T.SUB, width)
        line:SetText(hint)
        Place(P, line, line:GetTextHeight(), 2)
    end
    page.refresh[#page.refresh + 1] = function() button:SetEnabled(not Off(option)) end
end

S.NewName, S.Label, S.Place = NewName, Label, Place
S.AddCheckbox, S.AddSlider, S.AddDropdown, S.AddEditbox, S.AddButton = AddCheckbox, AddSlider, AddDropdown, AddEditbox, AddButton
