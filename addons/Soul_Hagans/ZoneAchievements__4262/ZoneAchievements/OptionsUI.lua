local ZA = ZoneAchievements
local L = ZA.L
local WM = WINDOW_MANAGER

local string_format = string.format
local math_floor = math.floor
local math_max = math.max
local math_min = math.min

local win
local toastCheck
local testBtn
local toastSecLabel
local recentMinLabel

local function CreateSimpleButton(name, parent, width, height, text, onClick)
    local btn = WM:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(width, height)
    btn:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)
    bg:SetCenterColor(0.08, 0.09, 0.12, 0.95)
    bg:SetEdgeColor(0.18, 0.35, 0.48, 0.9)
    bg:SetEdgeTexture("", 2, 2, 2, 0)

    local label = WM:CreateControl("$(parent)Label", btn, CT_LABEL)
    label:SetAnchorFill(btn)
    label:SetFont("ZoFontWinH4")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(0.9, 0.96, 1, 1)
    label:SetText(text)

    btn.bg = bg
    btn.label = label

    btn:SetHandler("OnMouseEnter", function(self)
        self.bg:SetCenterColor(0.14, 0.24, 0.34, 0.98)
        self.bg:SetEdgeColor(0.3, 0.85, 1, 0.95)
    end)

    btn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(0.08, 0.09, 0.12, 0.95)
        self.bg:SetEdgeColor(0.18, 0.35, 0.48, 0.9)
    end)

    btn:SetHandler("OnClicked", onClick)
    return btn
end

local function UpdateOptionsControls()
    if not win or win:IsHidden() then return end

    ZO_CheckButton_SetCheckState(toastCheck, ZA.SavedVars.showToast ~= false)
    testBtn.label:SetText(ZA:IsTestToastVisible() and L.optToastTestHide or L.optToastTestShow)

    local secs = math_floor((ZA.SavedVars.toastDuration or 5000) / 1000)
    toastSecLabel:SetText(string_format(L.optSecUnit, secs))

    local mins = math_floor((ZA.SavedVars.recentDuration or 300) / 60)
    recentMinLabel:SetText(string_format(L.optMinUnit, mins))
end

local function CreateOptionsWindow()
    win = WM:CreateTopLevelWindow("ZoneAchievements_OptionsWindow")
    win:SetDimensions(390, 290)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 220, 0)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)

    local bg = WM:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.03, 0.035, 0.05, 0.97)
    bg:SetEdgeColor(0.18, 0.6, 0.78, 0.9)
    bg:SetEdgeTexture("", 2, 2, 2, 0)

    local title = WM:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 12)
    title:SetFont("ZoFontWinH3")
    title:SetColor(0.4, 0.95, 1, 1)
    title:SetText(L.optTitle)

    local closeX = CreateSimpleButton("$(parent)CloseX", win, 26, 26, "X", function()
        win:SetHidden(true)
    end)
    closeX:SetAnchor(TOPRIGHT, win, TOPRIGHT, -10, 10)

    local line = WM:CreateControl("$(parent)Line", win, CT_TEXTURE)
    line:SetHeight(1)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 44)
    line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 44)
    line:SetColor(0.16, 0.55, 0.72, 0.45)

    -- Чекбокс уведомлений
    toastCheck = WM:CreateControlFromVirtual("$(parent)ToastCheck", win, "ZO_CheckButton")
    toastCheck:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 58)
    ZO_CheckButton_SetLabelText(toastCheck, L.optShowToast)
    ZO_CheckButton_SetToggleFunction(toastCheck, function(_, isChecked)
        ZA.SavedVars.showToast = isChecked
    end)

    -- Кнопки теста и сброса позиции
    testBtn = CreateSimpleButton("$(parent)TestBtn", win, 170, 28, L.optToastTestShow, function()
        ZA:ToggleTestToast(false)
    end)
    testBtn:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 94)

    local resetPosBtn = CreateSimpleButton("$(parent)ResetPosBtn", win, 170, 28, L.optToastResetPos, function()
        ZA:ResetToastPosition()
    end)
    resetPosBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 94)

    -- Длительность Toast (сек.)
    local toastDurTitle = WM:CreateControl("$(parent)ToastDurTitle", win, CT_LABEL)
    toastDurTitle:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 146)
    toastDurTitle:SetFont("ZoFontWinH4")
    toastDurTitle:SetColor(0.88, 0.92, 0.96, 1)
    toastDurTitle:SetText(L.optToastDuration)

    local toastPlus = CreateSimpleButton("$(parent)ToastPlus", win, 28, 26, "+", function()
        local cur = math_floor((ZA.SavedVars.toastDuration or 5000) / 1000)
        ZA.SavedVars.toastDuration = math_min(15, cur + 1) * 1000
        UpdateOptionsControls()
    end)
    toastPlus:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 142)

    toastSecLabel = WM:CreateControl("$(parent)ToastSecVal", win, CT_LABEL)
    toastSecLabel:SetDimensions(64, 26)
    toastSecLabel:SetAnchor(RIGHT, toastPlus, LEFT, -4, 0)
    toastSecLabel:SetFont("ZoFontWinH4")
    toastSecLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    toastSecLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    toastSecLabel:SetColor(0.4, 0.95, 1, 1)

    local toastMinus = CreateSimpleButton("$(parent)ToastMinus", win, 28, 26, "-", function()
        local cur = math_floor((ZA.SavedVars.toastDuration or 5000) / 1000)
        ZA.SavedVars.toastDuration = math_max(1, cur - 1) * 1000
        UpdateOptionsControls()
    end)
    toastMinus:SetAnchor(RIGHT, toastSecLabel, LEFT, -4, 0)

    -- Время метки [NEW] (мин.)
    local recentDurTitle = WM:CreateControl("$(parent)RecentDurTitle", win, CT_LABEL)
    recentDurTitle:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 190)
    recentDurTitle:SetFont("ZoFontWinH4")
    recentDurTitle:SetColor(0.88, 0.92, 0.96, 1)
    recentDurTitle:SetText(L.optRecentDuration)

    local recentPlus = CreateSimpleButton("$(parent)RecentPlus", win, 28, 26, "+", function()
        local cur = math_floor((ZA.SavedVars.recentDuration or 300) / 60)
        ZA.SavedVars.recentDuration = math_min(60, cur + 1) * 60
        UpdateOptionsControls()
        ZA:RefreshMainUI()
    end)
    recentPlus:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 186)

    recentMinLabel = WM:CreateControl("$(parent)RecentMinVal", win, CT_LABEL)
    recentMinLabel:SetDimensions(64, 26)
    recentMinLabel:SetAnchor(RIGHT, recentPlus, LEFT, -4, 0)
    recentMinLabel:SetFont("ZoFontWinH4")
    recentMinLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    recentMinLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    recentMinLabel:SetColor(0.4, 0.95, 1, 1)

    local recentMinus = CreateSimpleButton("$(parent)RecentMinus", win, 28, 26, "-", function()
        local cur = math_floor((ZA.SavedVars.recentDuration or 300) / 60)
        ZA.SavedVars.recentDuration = math_max(1, cur - 1) * 60
        UpdateOptionsControls()
        ZA:RefreshMainUI()
    end)
    recentMinus:SetAnchor(RIGHT, recentMinLabel, LEFT, -4, 0)

    -- Закрыть
    local closeBtn = CreateSimpleButton("$(parent)CloseBtn", win, 110, 28, L.optClose, function()
        win:SetHidden(true)
    end)
    closeBtn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)

    win:SetHandler("OnShow", function()
        SCENE_MANAGER:SetInUIMode(true)
    end)

    win:SetHandler("OnHide", function()
        if not ZA:IsMainWindowVisible() then
            SCENE_MANAGER:SetInUIMode(false)
        end
    end)
end

function ZA:InitOptionsUI()
    -- Ленивое создание при первом открытии
end

function ZA:IsOptionsWindowVisible()
    return win ~= nil and not win:IsHidden()
end

function ZA:RefreshOptionsUI()
    UpdateOptionsControls()
end

function ZA:ToggleOptionsUI()
    if not win then
        CreateOptionsWindow()
    end
    if win:IsHidden() then
        win:SetHidden(false)
        UpdateOptionsControls()
    else
        win:SetHidden(true)
    end
end