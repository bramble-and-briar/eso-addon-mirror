local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local SELECT_DIALOG = P.SELECT_DIALOG
local CHECKLIST_DIALOG = P.CHECKLIST_DIALOG
local TEXT_DIALOG = P.TEXT_DIALOG
local DEFAULTS_DIALOG = P.DEFAULTS_DIALOG
local CONFIRM_DIALOG = P.CONFIRM_DIALOG
local PANE_CATEGORIES = P.PANE_CATEGORIES
local PANE_SETTINGS = P.PANE_SETTINGS
local SLIDER_BIG_STEPS = P.SLIDER_BIG_STEPS
local HORIZONTAL = P.HORIZONTAL
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local IsDisabled = P.IsDisabled
local GetValue = P.GetValue
local IsCustomStyle = P.IsCustomStyle
local GetStyleColor = P.GetStyleColor
local IsChooseToggle = P.IsChooseToggle

--------------------------------------------------
-- Focus
--------------------------------------------------
function S.FocusSettings()
    if S.pane == PANE_SETTINGS then return end
    if not S.settingsList or S.settingsList:GetNumItems() == 0 then return end
    S.pane = PANE_SETTINGS
    S.categoryList:Deactivate()
    S.settingsList:Activate()
    S.waitRelease = true
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    S.RefreshPaneVisuals()
    S.RefreshAll()
end

function S.FocusCategories()
    if S.pane == PANE_CATEGORIES then return end
    local top = S.CurrentPage()
    if top then top.index = S.settingsList:GetSelectedIndex() end
    S.pane = PANE_CATEGORIES
    S.settingsList:Deactivate()
    S.categoryList:Activate()
    PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
    S.RefreshPaneVisuals()
    S.RefreshAll()
end

function S.OnCategorySelected(data)
    if not data then return end
    if S.pane ~= PANE_CATEGORIES then return end
    if data.libIndex ~= S.categoryIndex or #S.stack == 0 then
        S.ResetToCategory(data.libIndex)
    end
    S.RefreshDetails()
    S.RefreshKeybinds()
end

--------------------------------------------------
-- Primary
--------------------------------------------------
function S.PrimaryVisible()
    if S.pane == PANE_CATEGORIES then
        return S.settingsList ~= nil and S.settingsList:GetNumItems() > 0
    end
    local opt = S.SelectedOption()
    if not opt then return false end
    if opt.type == "header" then return false end
    if opt.type == "button" and type(opt.func) ~= "function" then return false end
    return opt.type == "toggle" or IsCustomStyle(opt) or not HORIZONTAL[opt.type]
end

function S.PrimaryName()
    if S.pane == PANE_CATEGORIES then return GetString(SI_GAMEPAD_SELECT_OPTION) end
    local opt = S.SelectedOption()
    if not opt then return "" end
    if opt.type == "toggle" then
        if IsChooseToggle(opt) then return GetString(SI_GAMEPAD_SELECT_OPTION) end
        return GetString(SI_GAMEPAD_TOGGLE_OPTION)
    end
    if opt.type == "button" then return ResolveText(opt.buttonText or opt.name) end
    if opt.type == "stylecolor" then return "Edit Color" end
    return GetString(SI_GAMEPAD_SELECT_OPTION)
end

function S.PrimaryEnabled()
    if S.pane == PANE_CATEGORIES then return true end
    local opt = S.SelectedOption()
    return opt ~= nil and not IsDisabled(opt)
end

function S.OnPrimary()
    if S.pane == PANE_CATEGORIES then
        S.FocusSettings()
        return
    end
    local opt = S.SelectedOption()
    if not opt or IsDisabled(opt) then return end
    local kind = opt.type

    if kind == "toggle" then
        if IsChooseToggle(opt) then
            ZO_Dialogs_ShowGamepadDialog(SELECT_DIALOG, { libOption = opt, title = ResolveText(opt.name) })
            return
        end
        PlaySound(SOUNDS.DEFAULT_CLICK)
        S.SetOption(opt, not (GetValue(opt) == true))
    elseif kind == "button" then
        if type(opt.func) ~= "function" then return end
        PlaySound(SOUNDS.DEFAULT_CLICK)
        if opt.confirm ~= nil then
            S.confirmOption = opt
            ZO_Dialogs_ShowGamepadDialog(CONFIRM_DIALOG)
            return
        end
        if type(opt.func) == "function" then opt.func() end
        S.RefreshAll()
    elseif kind == "submenu" then
        S.PushPage(opt)
    elseif kind == "dropdown" then
        ZO_Dialogs_ShowGamepadDialog(SELECT_DIALOG, { libOption = opt, title = ResolveText(opt.name) })
    elseif kind == "checklist" then
        ZO_Dialogs_ShowGamepadDialog(CHECKLIST_DIALOG, { libOption = opt, title = ResolveText(opt.name) })
    elseif kind == "editbox" then
        ZO_Dialogs_ShowGamepadDialog(TEXT_DIALOG, { libOption = opt, title = ResolveText(opt.name), text = ResolveText(GetValue(opt)) })
    elseif kind == "colorpicker" then
        local r, g, b = GetValue(opt)
        SYSTEMS:GetObject("colorPicker"):Show(function(nr, ng, nb, na)
            S.SetOptionThrottled(opt, nr, ng, nb, na or 1)
        end, r or 1, g or 1, b or 1)
    elseif kind == "stylecolor" and IsCustomStyle(opt) then
        local r, g, b = GetStyleColor(opt)
        SYSTEMS:GetObject("colorPicker"):Show(function(nr, ng, nb)
            S.SetColorThrottled(opt, nr, ng, nb)
        end, r, g, b)
    end
end

function S.OnBack()
    if S.pane == PANE_SETTINGS then
        if #S.stack > 1 then
            S.PopPage()
        else
            S.FocusCategories()
        end
        return
    end
    SCENE_MANAGER:HideCurrentScene()
end

--------------------------------------------------
-- Keybinds
--------------------------------------------------
function S.IsSliderSelected()
    if S.pane ~= PANE_SETTINGS then return false end
    local opt = S.SelectedOption()
    return opt ~= nil and opt.type == "slider" and not IsDisabled(opt)
end

local function ActiveList()
    if S.pane == PANE_SETTINGS then return S.settingsList end
    if S.pane == PANE_CATEGORIES then return S.categoryList end
    return nil
end

local function SectionStarts(list)
    local entries = list.entries
    local starts, tops = {}, {}
    local first = list:FindSelectable(1, 1)
    if first then
        starts[1] = first
        tops[1] = 1
    end
    for i = 1, #entries do
        local data = entries[i]
        if data and data.libOption and data.libOption.type == "header" then
            local row = list:FindSelectable(i + 1, 1)
            if row and row ~= starts[#starts] then
                local nextHeader = false
                for j = i + 1, row - 1 do
                    local between = entries[j]
                    if between and between.libOption and between.libOption.type == "header" then nextHeader = true break end
                end
                if not nextHeader then
                    starts[#starts + 1] = row
                    tops[#tops + 1] = i
                end
            elseif row and row == starts[#starts] then
                tops[#tops] = i
            end
        end
    end
    return starts, tops
end

local function NextSection(list)
    local starts, tops = SectionStarts(list)
    local current = list:GetSelectedIndex()
    for k = 1, #starts do
        if starts[k] > current then return starts[k], tops[k] end
    end
    return nil
end

local function PreviousSection(list)
    local starts, tops = SectionStarts(list)
    local current = list:GetSelectedIndex()
    for k = #starts, 1, -1 do
        if starts[k] < current then return starts[k], tops[k] end
    end
    return nil
end

function S.PageMode()
    local list = ActiveList()
    if not list then return nil end
    if S.pane == PANE_SETTINGS and #SectionStarts(list) >= 2 then return "sections" end
    local count = list:GetNumItems()
    if count < 2 then return nil end
    local first = list:FindSelectable(1, 1)
    local last = list:FindSelectable(count, -1)
    if not first or not last or first == last then return nil end
    if count <= list.visibleRows * 2 then return "ends" end
    return "page"
end

function S.CanPage()
    return S.PageMode() ~= nil
end

function S.PageMove(direction)
    local list = ActiveList()
    local mode = S.PageMode()
    if not (list and mode) then return end
    local before = list:GetSelectedIndex()
    local count = list:GetNumItems()
    local target
    if mode == "sections" then
        local top
        if direction > 0 then
            target, top = NextSection(list)
            if not target then target = list:FindSelectable(count, -1) end
        else
            target, top = PreviousSection(list)
        end
        if not target or target == before then return end
        list:SetSelectedIndexWithoutAnimation(target)
        if top then
            list.firstIndex = top
            list:KeepSelectionVisible()
            list:RefreshVisible()
        end
        PlaySound(direction > 0 and SOUNDS.GAMEPAD_MENU_DOWN or SOUNDS.GAMEPAD_MENU_UP)
        return
    elseif mode == "ends" then
        if direction > 0 then
            target = list:FindSelectable(count, -1)
        else
            target = list:FindSelectable(1, 1)
        end
    else
        local step = list.visibleRows - 1
        if step < 1 then step = 1 end
        target = before + direction * step
        if target < 1 then target = 1 end
        if target > count then target = count end
        target = list:FindSelectable(target, direction) or list:FindSelectable(target, -direction)
    end
    if not target or target == before then return end
    list:SetSelectedIndexWithoutAnimation(target)
    PlaySound(direction > 0 and SOUNDS.GAMEPAD_MENU_DOWN or SOUNDS.GAMEPAD_MENU_UP)
end

S.keybinds = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    {
        name = function() return S.PrimaryName() end,
        keybind = "UI_SHORTCUT_PRIMARY",
        visible = function() return S.PrimaryVisible() end,
        enabled = function() return S.PrimaryEnabled() end,
        callback = function() S.OnPrimary() end,
    },
    {
        name = GetString(SI_OPTIONS_DEFAULTS),
        keybind = "UI_SHORTCUT_TERTIARY",
        visible = function() return S.PageHasDefaults() end,
        callback = function() ZO_Dialogs_ShowGamepadDialog(DEFAULTS_DIALOG) end,
    },
    {
        name = "Categories",
        keybind = "UI_SHORTCUT_LEFT_SHOULDER",
        visible = function() return S.pane == PANE_SETTINGS end,
        callback = function() S.FocusCategories() end,
    },
    {
        name = "Settings",
        keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
        visible = function()
            return S.pane == PANE_CATEGORIES and S.settingsList ~= nil and S.settingsList:GetNumItems() > 0
        end,
        callback = function() S.FocusSettings() end,
    },
    {
        name = function()
            if S.IsSliderSelected() then return "Decrease" end
            local mode = S.PageMode()
            if mode == "sections" then return "Previous Section" end
            if mode == "page" then return "Page Up" end
            return "Top"
        end,
        keybind = "UI_SHORTCUT_LEFT_TRIGGER",
        visible = function() return S.IsSliderSelected() or S.CanPage() end,
        callback = function()
            if S.IsSliderSelected() then S.Adjust(-1, SLIDER_BIG_STEPS) else S.PageMove(-1) end
        end,
    },
    {
        name = function()
            if S.IsSliderSelected() then return "Increase" end
            local mode = S.PageMode()
            if mode == "sections" then
                if S.settingsList and NextSection(S.settingsList) then return "Next Section" end
                return "Bottom"
            end
            if mode == "page" then return "Page Down" end
            return "Bottom"
        end,
        keybind = "UI_SHORTCUT_RIGHT_TRIGGER",
        visible = function() return S.IsSliderSelected() or S.CanPage() end,
        callback = function()
            if S.IsSliderSelected() then S.Adjust(1, SLIDER_BIG_STEPS) else S.PageMove(1) end
        end,
    },
    {
        name = GetString(SI_GAMEPAD_BACK_OPTION),
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function() S.OnBack() end,
    },
}

local function ExtraOn(extra)
    if extra.visible == nil then return true end
    return Resolve(extra.visible) == true
end

local function MergeKeybind(base, extra)
    return {
        alignment = extra.alignment or base.alignment,
        keybind = base.keybind,
        name = function()
            if ExtraOn(extra) then return ResolveText(extra.name) end
            return ResolveText(base.name)
        end,
        visible = function()
            if ExtraOn(extra) then return true end
            if base.visible == nil then return true end
            return Resolve(base.visible) == true
        end,
        enabled = function()
            if ExtraOn(extra) then
                if extra.enabled == nil then return true end
                return Resolve(extra.enabled) == true
            end
            if base.enabled == nil then return true end
            return Resolve(base.enabled) == true
        end,
        callback = function()
            if ExtraOn(extra) then
                if type(extra.callback) == "function" then extra.callback() end
            elseif type(base.callback) == "function" then
                base.callback()
            end
        end,
    }
end

function S.PanelKeybinds(panel)
    if panel.keybindGroup then return panel.keybindGroup end
    local group = { alignment = S.keybinds.alignment }
    for i = 1, #S.keybinds do group[i] = S.keybinds[i] end
    local extras = Resolve(panel.menu.keybinds)
    if type(extras) == "table" then
        for i = 1, #extras do
            local extra = extras[i]
            if type(extra) == "table" and extra.keybind then
                local merged = false
                for j = 1, #group do
                    if group[j].keybind == extra.keybind then
                        group[j] = MergeKeybind(group[j], extra)
                        merged = true
                        break
                    end
                end
                if not merged then group[#group + 1] = extra end
                panel.hasExtraKeybinds = true
            end
        end
    end
    panel.keybindGroup = group
    return group
end

--------------------------------------------------
-- Directional Input
--------------------------------------------------
local function VerticalMove(delta)
    if ZO_Dialogs_IsShowingDialog() then return end
    local list = S.pane == PANE_CATEGORIES and S.categoryList or S.settingsList
    list:Move(delta)
end

local function IsFreshPress(controller)
    return controller ~= nil and type(controller.debt) == "number" and controller.debt > 0
end

local function HorizontalMove(delta)
    if S.waitRelease then
        if not IsFreshPress(S.horizontal) then return end
        S.waitRelease = false
    end

    if ZO_Dialogs_IsShowingDialog() then return end
    if S.pane ~= PANE_SETTINGS then return end

    local opt = S.SelectedOption()
    if not opt or not HORIZONTAL[opt.type] then return end

    S.Adjust(delta, 1)
end

local function RunMove(move, delta)
    if not S.inputActive then return end
    pcall(move, delta)
end

local function StockUpdate()
    return ZO_GamepadFocus and ZO_GamepadFocus.UpdateDirectionalInput
end

S.inputVertical = {
    UpdateDirectionalInput = StockUpdate(),
    MoveNext = function() RunMove(VerticalMove, 1) end,
    MovePrevious = function() RunMove(VerticalMove, -1) end,
}

S.inputHorizontal = {
    UpdateDirectionalInput = StockUpdate(),
    MoveNext = function() RunMove(HorizontalMove, 1) end,
    MovePrevious = function() RunMove(HorizontalMove, -1) end,
}

function S.ActivateInput()
    if S.inputActive or not S.inputVertical.UpdateDirectionalInput then return end
    S.inputVertical.movementController = S.vertical
    S.inputHorizontal.movementController = S.horizontal
    DIRECTIONAL_INPUT:Activate(S.inputVertical, LibUser562_WindowRoot)
    DIRECTIONAL_INPUT:Activate(S.inputHorizontal, LibUser562_WindowRoot)
    S.inputActive = true
end

function S.DeactivateInput()
    if not S.inputActive then return end
    DIRECTIONAL_INPUT:Deactivate(S.inputVertical)
    DIRECTIONAL_INPUT:Deactivate(S.inputHorizontal)
    S.inputActive = false
end
