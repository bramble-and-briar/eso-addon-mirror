local this = InventoryCompanion
local rows, shown, hidden, selected = {}, nil, nil, {}
local visitProfile, popupTarget, heading, selectedAddGroup
local ROW_HEIGHT = 32
local popupEvent = this.Name .. "_CurrencyRowOptions"

local function Window(name)
    return GetControl(InventoryCompanion_CurrenciesWindow, name)
end

local function CloseOptions()
    popupTarget = nil
    InventoryCompanion_CurrencyRowOptions:SetHidden(true)
    EVENT_MANAGER:UnregisterForEvent(popupEvent, EVENT_GLOBAL_MOUSE_DOWN)
end

local function CurrentRows()
    local byKey = {}
    for _, row in ipairs(this.GetCurrencyEditorRows()) do byKey[row.key] = row end
    return byKey
end

local function FinishVisit()
    if this.SettingsVersion < 17 or not visitProfile then return end
    local order = visitProfile.PanelSettings.Currency.summaryOrder
    for index = #order, 1, -1 do
        local groupKey = order[index]:match("^group:(.+)$")
        if groupKey then
            local saved = visitProfile.trackedRules[groupKey]
            if not saved or not saved.summary then table.remove(order, index) end
        end
    end
end

local function StartVisit(ordered)
    FinishVisit()
    visitProfile = this.GetSettingsProfile()
    shown, hidden, selected = {}, {}, {}
    selectedAddGroup = nil
    for _, row in ipairs(ordered) do
        local group = row.show == "none" and hidden or shown
        group[#group + 1] = row.key
    end
end

local function Orderable(byKey)
    local sequence = {}
    for _, key in ipairs(shown) do
        local row = assert(byKey[key], "Currency editor row disappeared")
        if row.show ~= "none" then sequence[#sequence + 1] = key end
    end
    return sequence
end

local function MoveSelection(movement)
    local byKey = CurrentRows()
    local sequence = Orderable(byKey)
    local moved, changed = LibTimsUtilities.MoveSelected(sequence, selected, movement)
    if not changed then return end
    local index = 1
    for position, key in ipairs(shown) do
        if byKey[key].show ~= "none" then
            shown[position] = moved[index]
            index = index + 1
        end
    end
    local orderedRows = {}
    for _, key in ipairs(moved) do orderedRows[#orderedRows + 1] = byKey[key] end
    this.SaveCurrencyEditorOrder(orderedRows)
    this.RefreshCurrenciesEditor()
end

local function GetDestinations(row)
    if row.kind == "currency" then
        return this.GetCurrencyNotificationDestinations(row.currencyType)
    end
    return this.GetCapacityNotificationDestinations(row.resourceKey)
end

local function SetDestinations(row, chat, hud)
    if row.kind == "currency" then
        this.SetCurrencyNotificationDestinations(row.currencyType, chat, hud)
    else
        this.SetCapacityNotificationDestinations(row.resourceKey, chat, hud)
    end
    this.UpdateEventRegistry()
end

local OpenOptions
OpenOptions = function(control, row, kind, addingGroup)
    if popupTarget and popupTarget.key == row.key and popupTarget.kind == kind then
        CloseOptions()
        return
    end
    CloseOptions()
    local popup = InventoryCompanion_CurrencyRowOptions
    local target = { key = row.key, kind = kind, profile = this.GetSettingsProfile(),
        groupKey = row.groupKey, addingGroup = addingGroup }
    popupTarget = target
    local fields = {}
    if kind == "Show" then
        if row.kind == "group" then
            fields = { { "bag", "Bag" }, { "bank", "Bank" }, { "both", "Both" } }
            if not addingGroup then fields[#fields + 1] = { "none", "None" } end
        else
            if row.hasCharacter then fields[#fields + 1] = { "character", "Character" } end
            if row.hasBank then fields[#fields + 1] = { "bank", "Bank" } end
            if row.hasCharacter and row.hasBank then fields[#fields + 1] = { "both", "Both" } end
            fields[#fields + 1] = { "none", "None" }
        end
    else
        fields = { { "hud", "HUD" }, { "chat", "Chat" }, { "both", "Both" }, { "none", "None" } }
    end
    for index = 1, 4 do
        local option = GetControl(popup, "Option" .. index)
        local field = fields[index]
        option:SetHidden(field == nil)
        if field then
            option:SetText(field[2])
            option:SetHandler("OnClicked", function()
                assert(popupTarget == target and target.profile == this.GetSettingsProfile(),
                    "Currency options target a previous editor visit")
                local current = CurrentRows()[target.key]
                if target.addingGroup and not current then
                    local rule = this.GetRuntimeRules()[target.groupKey]
                    assert(rule and not rule.display.isHidden and not rule.isInactive and not rule.summary,
                        "Summary options target an unavailable group")
                    current = { key = target.key, kind = "group", groupKey = target.groupKey }
                end
                assert(current, "Currency options target a missing row")
                if kind == "Show" then
                    local wasShown = current.show ~= "none" and not target.addingGroup
                    this.SetCurrencyEditorShow(current, field[1])
                    if current.kind == "group" and (field[1] == "none" or not wasShown) then
                        for _, group in ipairs({ shown, hidden }) do
                            for position = #group, 1, -1 do
                                if group[position] == current.key then table.remove(group, position) end
                            end
                        end
                        local destination = field[1] == "none" and hidden or shown
                        destination[#destination + 1] = current.key
                        selected[current.key] = nil
                        selectedAddGroup = nil
                    end
                else
                    SetDestinations(current, field[1] == "chat" or field[1] == "both",
                        field[1] == "hud" or field[1] == "both")
                end
                CloseOptions()
                this.RefreshCurrenciesEditor()
            end)
        end
    end
    popup:SetDimensions(274, 16 + #fields * 30)
    popup:SetDrawTier(DT_HIGH)
    popup:ClearAnchors()
    popup:SetAnchor(TOPRIGHT, control, BOTTOMRIGHT, 0, 2)
    if popup:GetTop() + popup:GetHeight() > GuiRoot:GetHeight() then
        popup:ClearAnchors()
        popup:SetAnchor(BOTTOMRIGHT, control, TOPRIGHT, 0, -2)
    end
    popup:SetHidden(false)
    EVENT_MANAGER:RegisterForEvent(popupEvent, EVENT_GLOBAL_MOUSE_DOWN, function()
        local hovered = WINDOW_MANAGER:GetMouseOverControl()
        while hovered do
            if hovered == popup or hovered == control then return end
            hovered = hovered:GetParent()
        end
        CloseOptions()
    end)
end

local function MoveGroup(key, from, to)
    for index, value in ipairs(from) do
        if value == key then
            table.remove(from, index)
            to[#to + 1] = key
            selected[key] = nil
            this.RefreshCurrenciesEditor()
            return
        end
    end
    error("Currency editor group action targets a missing row")
end

local showLabels = {
    none = "None", yes = "Yes", account = "Yes",
    character = "Character", bag = "Bag", bank = "Bank", both = "Both",
}

local function PopulateRow(control, row, group, child, offset, sequence)
    control.currencyKey = row.key
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, child, TOPLEFT, 0, offset)
    control:SetHidden(false)
    local name = GetControl(control, "Name")
    name:SetText(row.name)
    name:SetAlpha(row.show == "none" and 0.5 or 1)
    local bg = GetControl(control, "BG")
    bg:SetColor(0.16, 0.42, 0.64, 1)
    bg:SetAlpha(selected[row.key] and 0.8 or 0)
    local show = GetControl(control, "Show")
    local showDetail = GetControl(show, "Detail")
    showDetail:SetText(assert(showLabels[row.show], "Unknown currency Show state"))
    showDetail:SetColor(1.0, 0.94, 0.76, row.show == "none" and 0.5 or 1)
    show:SetHandler("OnClicked", function()
        assert(control.currencyKey == row.key and visitProfile == this.GetSettingsProfile(),
            "Currency Show action targets a stale row")
        if row.kind == "capacity" then
            this.SetCurrencyEditorShow(row, row.show == "none" and "yes" or "none")
            this.RefreshCurrenciesEditor()
        elseif row.kind ~= "group" and row.entries[1].location == CURRENCY_LOCATION_ACCOUNT then
            this.SetCurrencyEditorShow(row, row.show == "none" and "account" or "none")
            this.RefreshCurrenciesEditor()
        else
            OpenOptions(show, row, "Show")
        end
    end)
    local notify = GetControl(control, "Notify")
    notify:SetHidden(row.kind == "group")
    if row.kind ~= "group" then
        local chat, hud = GetDestinations(row)
        local notifyDetail = GetControl(notify, "Detail")
        notifyDetail:SetText(chat and (hud and "Both" or "Chat") or (hud and "HUD" or "None"))
        notifyDetail:SetColor(1.0, 0.94, 0.76, (chat or hud) and 1 or 0.5)
        notify:SetHandler("OnClicked", function()
            assert(control.currencyKey == row.key and visitProfile == this.GetSettingsProfile(),
                "Currency Notify action targets a stale row")
            OpenOptions(notify, row, "Notify")
        end)
    end
    local canOrder = group == shown and row.show ~= "none"
    local up, down, groupButton = GetControl(control, "MoveUp"), GetControl(control, "MoveDown"), GetControl(control, "MoveGroup")
    this.ConfigureFlatEditorButton(up)
    this.ConfigureFlatEditorButton(down)
    up:SetHidden(not canOrder)
    down:SetHidden(not canOrder)
    if canOrder then
        local moving = selected[row.key] and selected or { [row.key] = true }
        local _, canMoveUp = LibTimsUtilities.MoveSelected(sequence, moving, -1)
        local _, canMoveDown = LibTimsUtilities.MoveSelected(sequence, moving, 1)
        up:SetEnabled(canMoveUp)
        down:SetEnabled(canMoveDown)
        for _, entry in ipairs({ { up, -1 }, { down, 1 } }) do
            entry[1]:SetHandler("OnClicked", function()
                if not selected[row.key] then selected = { [row.key] = true } end
                MoveSelection(entry[2])
            end)
        end
    end
    local outOfGroup = row.kind ~= "group"
        and (group == shown and row.show == "none" or group == hidden and row.show ~= "none")
    groupButton:SetHidden(not outOfGroup)
    if outOfGroup then
        groupButton:SetText(group == shown and "-" or "+")
        groupButton:SetHandler("OnClicked", function()
            MoveGroup(row.key, group, group == shown and hidden or shown)
        end)
        this.ConfigureFlatEditorButton(groupButton, function(button)
            InitializeTooltip(InformationTooltip, button, RIGHT, -4, 0)
            InformationTooltip:AddLine(group == shown and "Move to Not shown" or "Move to shown resources")
        end)
    end
    control:SetHandler("OnMouseUp", function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or not canOrder then return end
        if IsShiftKeyDown() then selected[row.key] = not selected[row.key] and true or nil
        else selected = { [row.key] = true } end
        this.RefreshCurrenciesEditor()
    end)
end

local function ConfigureAddGroup()
    local bar = Window("AddGroup")
    bar:SetHidden(this.SettingsVersion < 17)
    if this.SettingsVersion < 17 then return end
    local choices, rules = {}, this.GetRuntimeRules()
    for key, rule in pairs(rules) do
        if not rule.summary and not rule.display.isHidden and not rule.isInactive then
            choices[#choices + 1] = { key = key, name = rule.displayName or key }
        end
    end
    table.sort(choices, function(a, b)
        local left, right = string.lower(a.name), string.lower(b.name)
        if left ~= right then return left < right end
        return a.key < b.key
    end)
    local combo = ZO_ComboBox_ObjectFromContainer(GetControl(bar, "Choice"))
    combo:SetSortsItems(false)
    combo:ClearItems()
    local selectedName
    for _, choice in ipairs(choices) do
        local entry = combo:CreateItemEntry(choice.name, function(_, _, item, changed)
            if changed then
                selectedAddGroup = item.groupKey
                this.RefreshCurrenciesEditor()
            end
        end)
        entry.groupKey = choice.key
        combo:AddItem(entry)
        if choice.key == selectedAddGroup then selectedName = choice.name end
    end
    if not selectedName then selectedAddGroup = nil end
    combo:SetSelectedItem(selectedName or "Choose group")
    local show = GetControl(bar, "Show")
    show:SetEnabled(selectedAddGroup ~= nil)
    show:SetHandler("OnClicked", function()
        local key = assert(selectedAddGroup, "No Summary group selected")
        OpenOptions(show, { key = "group:" .. key, kind = "group", groupKey = key }, "Show", true)
    end)
end

local function ConfigureToolbar(byKey, sequence)
    local toolbar = Window("MovementBar")
    for _, action in ipairs({
        { "BtnUp1", -1 }, { "BtnDown1", 1 }, { "BtnUp5", -5 }, { "BtnDown5", 5 },
        { "BtnTop", "top" }, { "BtnBottom", "bottom" },
    }) do
        local movement = action[2]
        local _, changed = LibTimsUtilities.MoveSelected(sequence, selected, movement)
        local button = GetControl(toolbar, action[1])
        button:SetEnabled(changed)
        button:SetHandler("OnClicked", function() MoveSelection(movement) end)
    end
    local kind, mixed
    for key in pairs(selected) do
        local current = byKey[key].kind
        if kind and kind ~= current then mixed = true end
        kind = current
    end
    local block = GetControl(toolbar, "BtnSelectBlock")
    block:SetEnabled(kind ~= nil and not mixed)
    block:SetHandler("OnClicked", function()
        assert(kind and not mixed, "Cannot select a mixed resource block")
        local start = 1
        while start <= #sequence do
            local finish, seeded, groupKind = start, false, byKey[sequence[start]].kind
            while finish <= #sequence and byKey[sequence[finish]].kind == groupKind do
                seeded = seeded or selected[sequence[finish]] == true
                finish = finish + 1
            end
            if seeded then
                for index = start, finish - 1 do selected[sequence[index]] = true end
            end
            start = finish
        end
        this.RefreshCurrenciesEditor()
    end)
    local clear = GetControl(toolbar, "BtnClear")
    clear:SetEnabled(next(selected) ~= nil)
    clear:SetHandler("OnClicked", function()
        selected = {}
        this.RefreshCurrenciesEditor()
    end)
end

function this.RefreshCurrenciesEditor()
    if InventoryCompanion_CurrenciesWindow:IsHidden() then return end
    local ordered = this.GetCurrencyEditorRows()
    local byKey = {}
    for _, row in ipairs(ordered) do byKey[row.key] = row end
    if visitProfile ~= this.GetSettingsProfile() or shown == nil then
        if popupTarget then CloseOptions() end
        StartVisit(ordered)
    end
    local known = {}
    for _, group in ipairs({ shown, hidden }) do
        for index = #group, 1, -1 do
            if byKey[group[index]] then known[group[index]] = true else table.remove(group, index) end
        end
    end
    for _, row in ipairs(ordered) do
        if not known[row.key] then
            local group = row.show == "none" and hidden or shown
            group[#group + 1] = row.key
        end
    end
    local sequence = Orderable(byKey)
    local orderable = {}
    for _, key in ipairs(sequence) do orderable[key] = true end
    for key in pairs(selected) do if not orderable[key] then selected[key] = nil end end
    local child = GetControl(Window("List"), "ScrollChild")
    if not heading then
        heading = WINDOW_MANAGER:CreateControl(nil, child, CT_LABEL)
        heading:SetFont("ZoFontWinH4")
        heading:SetText("Not shown")
        heading:SetDimensions(800, 28)
    end
    local count, offset = 0, 0
    for groupIndex, group in ipairs({ shown, hidden }) do
        if groupIndex == 2 then
            heading:ClearAnchors()
            heading:SetAnchor(TOPLEFT, child, TOPLEFT, 0, offset)
            offset = offset + 28
        end
        for _, key in ipairs(group) do
            count = count + 1
            if not rows[count] then
                rows[count] = CreateControlFromVirtual("InventoryCompanion_CurrencyEditorRow_", child,
                    "InventoryCompanion_CurrencyEditorRow_Template", count)
            end
            PopulateRow(rows[count], byKey[key], group, child, offset, sequence)
            offset = offset + ROW_HEIGHT
        end
    end
    for index = count + 1, #rows do rows[index]:SetHidden(true) end
    child:SetHeight(offset)
    ConfigureToolbar(byKey, sequence)
    ConfigureAddGroup()
    this.RefreshEditorChrome(InventoryCompanion_CurrenciesWindow, "currencies")
end

local scene = ZO_Scene:New("InventoryCompanion_CurrenciesScene", SCENE_MANAGER)
scene:AddFragment(ZO_FadeSceneFragment:New(InventoryCompanion_CurrenciesWindow))
InventoryCompanion_CurrenciesWindow:SetHandler("OnEffectivelyShown", function()
    SetGameCameraUIMode(true)
    this.RefreshCurrenciesEditor()
    this.UpdateEditorLayout()
end)
InventoryCompanion_CurrenciesWindow:SetHandler("OnEffectivelyHidden", function()
    CloseOptions()
    FinishVisit()
    this.EndEditorVisit(InventoryCompanion_CurrenciesWindow)
    shown, hidden, visitProfile, selected, selectedAddGroup = nil, nil, nil, {}, nil
    SetGameCameraUIMode(false)
    this.UpdateEditorLayout()
end)
InventoryCompanion_CurrencyRowOptions:SetHandler("OnEffectivelyHidden", function()
    popupTarget = nil
    EVENT_MANAGER:UnregisterForEvent(popupEvent, EVENT_GLOBAL_MOUSE_DOWN)
end)
InventoryCompanion_CurrencyRowOptions:SetHandler("OnKeyDown", function(_, key)
    if key == KEY_ESCAPE then CloseOptions() end
end)
ZO_PreHookHandler(Window("List").scroll, "OnScrollOffsetChanged", CloseOptions)
