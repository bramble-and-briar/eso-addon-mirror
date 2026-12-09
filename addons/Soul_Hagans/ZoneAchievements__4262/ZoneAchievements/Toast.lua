local ZA = ZoneAchievements
local L = ZA.L
local WM = WINDOW_MANAGER

local string_format = string.format

local TOAST_TIMER_NAME = "ZA_Toast_Hide_Timer"

local toast
local toastIcon
local toastTitle
local toastProgress
local isTestMode = false

local function ApplyToastPosition()
    toast:ClearAnchors()
    if ZA.SavedVars.toastLeft and ZA.SavedVars.toastTop then
        toast:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ZA.SavedVars.toastLeft, ZA.SavedVars.toastTop)
    else
        toast:SetAnchor(TOP, GuiRoot, TOP, 0, 150)
    end
end

function ZA:InitToast()
    toast = WM:CreateTopLevelWindow("ZoneAchievements_Toast")
    toast:SetDimensions(380, 62)
    toast:SetHidden(true)
    toast:SetClampedToScreen(true)
    toast:SetMovable(true)
    toast:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", toast, CT_BACKDROP)
    bg:SetAnchorFill(toast)
    bg:SetCenterColor(0.03, 0.04, 0.06, 0.94)
    bg:SetEdgeColor(0.2, 0.65, 0.85, 0.9)
    bg:SetEdgeTexture("", 2, 2, 2, 0)

    toastIcon = WM:CreateControl("$(parent)Icon", toast, CT_TEXTURE)
    toastIcon:SetDimensions(44, 44)
    toastIcon:SetAnchor(LEFT, toast, LEFT, 10, 0)
    toastIcon:SetTexture("/esoui/art/icons/icon_missing.dds")

    toastTitle = WM:CreateControl("$(parent)Title", toast, CT_LABEL)
    toastTitle:SetFont("ZoFontWinH4")
    toastTitle:SetAnchor(TOPLEFT, toastIcon, TOPRIGHT, 12, 4)
    toastTitle:SetAnchor(TOPRIGHT, toast, TOPRIGHT, -10, 4)
    toastTitle:SetMaxLineCount(1)
    toastTitle:SetColor(0.95, 0.98, 1, 1)

    toastProgress = WM:CreateControl("$(parent)Progress", toast, CT_LABEL)
    toastProgress:SetFont("ZoFontGameSmall")
    toastProgress:SetAnchor(BOTTOMLEFT, toastIcon, BOTTOMRIGHT, 12, -4)
    toastProgress:SetColor(0.7, 0.78, 0.85, 1)

    toast:SetHandler("OnMoveStop", function(self)
        ZA.SavedVars.toastLeft = self:GetLeft()
        ZA.SavedVars.toastTop = self:GetTop()
    end)

    ApplyToastPosition()
end

function ZA:IsTestToastVisible()
    return toast ~= nil and (not toast:IsHidden()) and isTestMode
end

function ZA:ToggleTestToast(printToChat)
    if self:IsTestToastVisible() then
        isTestMode = false
        toast:SetHidden(true)
        if printToChat then
            d("|c39DB92[ZA-Dev]|r Position saved, test window hidden.")
        end
    else
        EVENT_MANAGER:UnregisterForUpdate(TOAST_TIMER_NAME)
        isTestMode = true
        toastIcon:SetTexture("/esoui/art/icons/icon_missing.dds")
        toastTitle:SetText(L.testTitle)
        toastProgress:SetText(L.dragMe)
        toast:SetHidden(false)
        if printToChat then
            d("|c39DB92[ZA-Dev]|r Test window is shown. Left-click and drag it anywhere. Type |cFFFF00/za test|r again to hide and save position.")
        end
    end

    if self.RefreshOptionsUI then
        self:RefreshOptionsUI()
    end
end

function ZA:ResetToastPosition()
    self.SavedVars.toastLeft = nil
    self.SavedVars.toastTop = nil
    ApplyToastPosition()

    if not self:IsTestToastVisible() then
        self:ToggleTestToast(false)
    end
end

function ZA:ShowToastNotification(achievementId, isCompleted)
    if self.SavedVars.showToast == false then return end
    if not achievementId or achievementId <= 0 then return end

    local name, _, _, icon, completed = GetAchievementInfo(achievementId)
    if not name or name == "" then return end

    local done, total = self:GetAchievementProgress(achievementId)

    isTestMode = false
    toastIcon:SetTexture(icon)
    toastTitle:SetText(zo_strformat("<<1>>", name))

    if isCompleted or completed then
        toastProgress:SetText(L.completed)
    else
        toastProgress:SetText(string_format(L.progress, done, total))
    end

    toast:SetHidden(false)

    EVENT_MANAGER:UnregisterForUpdate(TOAST_TIMER_NAME)
    EVENT_MANAGER:RegisterForUpdate(TOAST_TIMER_NAME, self.SavedVars.toastDuration or 5000, function()
        EVENT_MANAGER:UnregisterForUpdate(TOAST_TIMER_NAME)
        toast:SetHidden(true)
    end)

    if self.RefreshOptionsUI then
        self:RefreshOptionsUI()
    end
end