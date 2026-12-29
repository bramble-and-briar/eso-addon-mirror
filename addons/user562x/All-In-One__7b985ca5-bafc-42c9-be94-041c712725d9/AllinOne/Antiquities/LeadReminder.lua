local ME = AllinOne
local AR = ME.Antiquity
local Shared = AR.share

--------------------------------------------------
-- Leads
--------------------------------------------------
local function ScanLeads()
    local leads = {}
    local antiquityId = GetNextAntiquityId()
    while antiquityId do
        if DoesAntiquityHaveLead(antiquityId) then
            local remaining = GetAntiquityLeadTimeRemainingSeconds(antiquityId)
            if remaining and remaining > 0 then
                leads[#leads + 1] = { id = antiquityId, remaining = remaining }
            end
        end
        antiquityId = GetNextAntiquityId(antiquityId)
    end
    return leads
end

local function SortByRemaining(a, b)
    return a.remaining < b.remaining
end

local function BlockedList()
    local sv = ME.savedVariables
    if type(sv.antiquityBlocked) ~= "table" then sv.antiquityBlocked = {} end
    return sv.antiquityBlocked
end

function Shared.IsBlocked(antiquityId)
    return BlockedList()[antiquityId] == true
end

function Shared.ToggleBlocked(antiquityId)
    local list = BlockedList()
    if list[antiquityId] then
        list[antiquityId] = nil
    else
        list[antiquityId] = true
    end
end

function Shared.UnblockedLeads(list)
    local result = {}
    for i = 1, #list do
        if not Shared.IsBlocked(list[i].id) then result[#result + 1] = list[i] end
    end
    return result
end

function Shared.ExpiringLeads()
    local limit = Shared.LimitSeconds()
    local list = {}
    if limit <= 0 then return list end
    local leads = ScanLeads()
    for i = 1, #leads do
        if leads[i].remaining <= limit then
            list[#list + 1] = leads[i]
        end
    end
    table.sort(list, SortByRemaining)
    return list
end

--------------------------------------------------
-- Popup
--------------------------------------------------
function AR:CreatePopup()
    if self.popup then return end
    local wm = WINDOW_MANAGER

    local root = wm:CreateTopLevelWindow("AllinOne_AntiquityPopupRoot")
    root:SetDimensions(1, 1)
    root:SetDrawLayer(DL_OVERLAY)
    root:SetDrawTier(DT_HIGH)
    root:SetMouseEnabled(false)
    root:SetHidden(true)

    local popup = wm:CreateControl("AllinOne_AntiquityPopup", root, CT_CONTROL)
    popup:SetDimensions(Shared.POPUP_WIDTH, Shared.POPUP_HEIGHT)
    popup:SetAnchor(CENTER, root, CENTER, 0, 0)

    local bg = ME:CreateScreenBox("AllinOne_AntiquityPopupBg", popup)
    bg.control:SetAnchorFill(popup)
    self.popupBox = bg

    local icon = wm:CreateControl("AllinOne_AntiquityPopupIcon", popup, CT_TEXTURE)
    icon:SetDrawLevel(2)
    icon:SetDimensions(Shared.POPUP_ICON_SIZE, Shared.POPUP_ICON_SIZE)
    icon:SetTexture(Shared.POPUP_ICON)

    local title = wm:CreateControl("AllinOne_AntiquityPopupTitle", popup, CT_LABEL)
    title:SetDrawLevel(2)
    title:SetFont("$(GAMEPAD_MEDIUM_FONT)|34|soft-shadow-thick")
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetText("Lead Reminder")

    local body = wm:CreateControl("AllinOne_AntiquityPopupBody", popup, CT_LABEL)
    body:SetDrawLevel(2)
    body:SetFont("$(GAMEPAD_MEDIUM_FONT)|27|soft-shadow-thick")
    body:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    body:SetColor(0.82, 0.85, 0.9, 1)

    local hint = wm:CreateControl("AllinOne_AntiquityPopupHint", popup, CT_LABEL)
    hint:SetDrawLevel(2)
    hint:SetFont("$(GAMEPAD_MEDIUM_FONT)|27|soft-shadow-thick")
    hint:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    hint:SetColor(1, 1, 1, 1)

    local countdown = wm:CreateControl("AllinOne_AntiquityPopupCountdown", popup, CT_LABEL)
    countdown:SetDrawLevel(2)
    countdown:SetFont("$(GAMEPAD_MEDIUM_FONT)|22|soft-shadow-thick")
    countdown:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    countdown:SetColor(0.7, 0.72, 0.76, 1)
    countdown:SetAnchor(BOTTOMRIGHT, popup, BOTTOMRIGHT, -12, -8)

    self.popupRoot = root
    self.popup = popup
    self.popupIcon = icon
    self.popupTitle = title
    self.popupBody = body
    self.popupHint = hint
    self.popupCountdown = countdown
    self:ApplyPosition()
end

local function MeasureWidth(label, maxWidth)
    label:SetWidth(maxWidth)
    local width = math.ceil(label:GetTextWidth() or 0) + 2
    if width > maxWidth then width = maxWidth end
    return width
end

function AR:LayoutPopup()
    local maxLine = Shared.POPUP_WIDTH - Shared.POPUP_PAD * 2
    local title, body, hint = self.popupTitle, self.popupBody, self.popupHint

    local titleWidth = MeasureWidth(title, maxLine - Shared.POPUP_ICON_SIZE - Shared.POPUP_GAP)
    local bodyWidth = MeasureWidth(body, maxLine)
    local hintWidth = MeasureWidth(hint, maxLine)

    local rowWidth = Shared.POPUP_ICON_SIZE + Shared.POPUP_GAP + titleWidth
    local lineWidth = math.max(rowWidth, bodyWidth, hintWidth)

    title:SetWidth(titleWidth)
    body:SetWidth(lineWidth)
    hint:SetWidth(lineWidth)

    local titleHeight = math.max(title:GetTextHeight() or 0, Shared.POPUP_ICON_SIZE)
    local textHeight = titleHeight
        + (body:GetTextHeight() or 0)
        + (hint:GetTextHeight() or 0)
        + Shared.POPUP_LINE_GAP * 2

    local width = lineWidth + Shared.POPUP_PAD * 2
    local height = textHeight + Shared.POPUP_PAD_Y * 2
    self.popup:SetDimensions(width, height)

    local startX = math.floor((width - rowWidth) / 2 + 0.5)

    self.popupIcon:ClearAnchors()
    self.popupIcon:SetAnchor(LEFT, self.popup, TOPLEFT, startX, Shared.POPUP_PAD_Y + titleHeight / 2)

    title:ClearAnchors()
    title:SetAnchor(LEFT, self.popupIcon, RIGHT, Shared.POPUP_GAP, 0)

    body:ClearAnchors()
    body:SetAnchor(TOP, self.popup, TOP, 0, Shared.POPUP_PAD_Y + titleHeight + Shared.POPUP_LINE_GAP)
    hint:ClearAnchors()
    hint:SetAnchor(TOP, body, BOTTOM, 0, Shared.POPUP_LINE_GAP)
end

function AR:ApplyPosition()
    if not self.popupRoot then return end
    local sv = Shared.SV()
    self.popupRoot:ClearAnchors()
    self.popupRoot:SetAnchor(CENTER, GuiRoot, CENTER,
        tonumber(sv.antiquityPosX) or self.defaults.antiquityPosX,
        tonumber(sv.antiquityPosY) or self.defaults.antiquityPosY)
    ME:ApplyStretch(self.popupRoot, sv.antiquityStretch)
end

function AR:ApplyPopupSize()
    if not self.popup then return end
    local size = tonumber(Shared.SV().antiquityPopupSize) or self.defaults.antiquityPopupSize
    self.popup:SetScale(size / 100)
end

function AR:ApplyPopupBox()
    if not self.popupBox then return end
    local opacity = tonumber(Shared.SV().antiquityBackgroundOpacity) or self.defaults.antiquityBackgroundOpacity
    ME:StyleScreenBox(self.popupBox, opacity / 100, Shared.POPUP_CORNER)
end

local function PopupSeconds()
    return tonumber(Shared.SV().antiquityPopupSeconds) or AR.defaults.antiquityPopupSeconds
end

function AR:RefreshCountdown()
    local remaining = (self.popupEndsMs or 0) - GetFrameTimeMilliseconds()
    if remaining <= 0 then
        if self.popupShowing then
            self:HidePopup()
            return
        end
        self.popupEndsMs = GetFrameTimeMilliseconds() + PopupSeconds() * 1000
        remaining = PopupSeconds() * 1000
    end
    local seconds = math.ceil(remaining / 1000)
    if seconds ~= self.countdownShown then
        self.countdownShown = seconds
        self.popupCountdown:SetText(tostring(seconds))
    end
end

local function OnCountdownTick()
    AR:RefreshCountdown()
end

function AR:StartCountdown()
    self.popupEndsMs = GetFrameTimeMilliseconds() + PopupSeconds() * 1000
    self.countdownShown = nil
    self:RefreshCountdown()
    EVENT_MANAGER:UnregisterForUpdate(Shared.TICK_NAME)
    EVENT_MANAGER:RegisterForUpdate(Shared.TICK_NAME, Shared.TICK_MS, OnCountdownTick)
end

function AR:FillPopup(count)
    local r, g, b = Shared.AccentColor()
    self.popupTitle:SetColor(r, g, b, 1)

    local limitText = Shared.LimitText()
    local startKey = ZO_Keybindings_GenerateIconKeyMarkup(KEY_GAMEPAD_START, 100)
    if count == 1 then
        self.popupBody:SetText("1 lead expires within " .. limitText .. ".")
        self.popupHint:SetText("Press " .. startKey .. " to view it.")
    else
        self.popupBody:SetText(count .. " leads expire within " .. limitText .. ".")
        self.popupHint:SetText("Press " .. startKey .. " to view them.")
    end

    self:ApplyPopupSize()
    self:ApplyPopupBox()
    self:LayoutPopup()
end

function AR:ShowPreview()
    self:CreatePopup()
    self:FillPopup(2)
    self.popupRoot:SetHidden(false)
    self:StartCountdown()
end

function AR:SetPreview(value)
    self.preview = value == true
    if self.popupShowing then return end
    if self.preview then
        self:ShowPreview()
    else
        EVENT_MANAGER:UnregisterForUpdate(Shared.TICK_NAME)
        if self.popupRoot then self.popupRoot:SetHidden(true) end
    end
end

function AR:SyncPreview()
    local want = self.moving == true or (ME.placing == true and Shared.SV().antiquityEnabled == true)
    if want ~= self.preview then self:SetPreview(want) end
end

function AR:OnPlacing()
    self:SyncPreview()
end

function AR:RefreshPreview()
    if self.preview and not self.popupShowing and self.popup then
        self:ShowPreview()
    end
end

function AR:HidePopup()
    EVENT_MANAGER:UnregisterForUpdate(Shared.TICK_NAME)
    self.popupShowing = false
    if self.preview then
        self:ShowPreview()
        return
    end
    if self.popupRoot then self.popupRoot:SetHidden(true) end
end

function AR:ShowPopup(count)
    self:CreatePopup()
    self:FillPopup(count)
    self.popupRoot:SetHidden(false)
    self.popupShowing = true
    PlaySound(SOUNDS.NEW_NOTIFICATION)
    self:StartCountdown()
end

local function CanShowPopup()
    if not SCENE_MANAGER:IsShowing("hud") then return false end
    if IsUnitInCombat("player") or IsUnitDead("player") then return false end
    return true
end

function AR:TryShowPending()
    if not self.pending then
        EVENT_MANAGER:UnregisterForUpdate(Shared.WAIT_NAME)
        return
    end
    if not CanShowPopup() then return end
    EVENT_MANAGER:UnregisterForUpdate(Shared.WAIT_NAME)

    local pending = self.pending
    self.pending = nil
    if not Shared.SV().antiquityEnabled then return end
    self:ShowPopup(#pending)
end

function AR:QueuePopup(list)
    self.pending = list
    EVENT_MANAGER:UnregisterForUpdate(Shared.WAIT_NAME)
    if CanShowPopup() then
        self:TryShowPending()
    else
        EVENT_MANAGER:RegisterForUpdate(Shared.WAIT_NAME, Shared.WAIT_MS, function() AR:TryShowPending() end)
    end
end

--------------------------------------------------
-- Checks
--------------------------------------------------
function AR:RunCheck()
    if not Shared.SV().antiquityEnabled then return end
    local list = Shared.UnblockedLeads(Shared.ExpiringLeads())
    if #list == 0 then return end
    self:QueuePopup(list)
end

function AR:ScheduleCheck()
    zo_callLater(function() AR:RunCheck() end, Shared.CHECK_DELAY_MS)
end

function AR:ApplyTimer()
    EVENT_MANAGER:UnregisterForUpdate(Shared.TIMER_NAME)
    local sv = Shared.SV()
    if not (sv.antiquityEnabled and sv.antiquityCheckTimer) then return end
    local minutes = tonumber(sv.antiquityTimerMinutes) or self.defaults.antiquityTimerMinutes
    if minutes < 1 then minutes = 1 end
    EVENT_MANAGER:RegisterForUpdate(Shared.TIMER_NAME, minutes * 60000, function() AR:RunCheck() end)
end

--------------------------------------------------
-- Open List
--------------------------------------------------
function AR:FirstLeadRow()
    return #self:SettingOptions() + 2
end

function AR:OpenList()
    if not self.submenu then return end
    self.dirty = true
    ME:OpenPage(self.submenu, self:FirstLeadRow())
end

local function OnToggleUIMode()
    if not AR.popupShowing then return false end
    if not IsGameCameraActive() or SCENE_MANAGER:IsInUIMode() then return false end
    if not ME.settingsPanel then return false end
    AR:HidePopup()
    AR:OpenList()
    return true
end

function AR:InstallHooks()
    ZO_PreHook(SCENE_MANAGER, "OnToggleUIModeBinding", OnToggleUIMode)

    local hud = SCENE_MANAGER:GetScene("hud")
    if hud then
        hud:RegisterCallback("StateChange", function(oldState, newState)
            if newState == SCENE_HIDING and AR.popupShowing then
                AR:HidePopup()
            end
        end)
    end
end

--------------------------------------------------
-- Move
--------------------------------------------------
function AR:StartMove()
    if self.moving then return end
    self:CreatePopup()
    self.moving = true
    local started = LibUser562:StartMove({
        inputControl = self.popupRoot,
        moveSpeed    = Shared.MOVE_SPEED,
        scaleSpeed   = Shared.SCALE_SPEED,
        sizeMin      = Shared.SIZE_MIN,
        sizeMax      = Shared.SIZE_MAX,
        bounds       = function()
            local screenW, screenH = GuiRoot:GetDimensions()
            return -screenW / 2, screenW / 2, -screenH / 2, screenH / 2
        end,
        defaults     = {
            x    = self.defaults.antiquityPosX,
            y    = self.defaults.antiquityPosY,
            size = self.defaults.antiquityPopupSize,
        },
        getPosition = function() return Shared.SV().antiquityPosX, Shared.SV().antiquityPosY end,
        setPosition = function(x, y)
            local sv = Shared.SV()
            sv.antiquityPosX, sv.antiquityPosY = x, y
            AR:ApplyPosition()
        end,
        getSize    = function() return Shared.SV().antiquityPopupSize end,
        setSize    = function(size)
            Shared.SV().antiquityPopupSize = size
            AR:ApplyPopupSize()
        end,
        getStretch = function() return Shared.SV().antiquityStretch or 100 end,
        setStretch = function(percent)
            Shared.SV().antiquityStretch = percent
            ME:ApplyStretch(AR.popupRoot, percent)
        end,
        onShow = function()
            ME:SetPlacing(true)
            AR:SyncPreview()
        end,
        onHide = function()
            AR.moving = false
            ME:SetPlacing(false)
            AR:SyncPreview()
        end,
    })
    if not started then self.moving = false end
end
