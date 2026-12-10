NecroCat = NecroCat or {}
local NC = NecroCat
NC.Follow = NC.Follow or {}
local FM = NC.Follow

local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER
local GetString = GetString
local zo_strformat = zo_strformat
local zo_strtrim = zo_strtrim

---------------------------------------------------------
-- 1. ФУНКЦИИ (Будут вызваны через Bindings.xml)
---------------------------------------------------------

function FM.AcceptDialog()
    if not FM.Dialog:IsHidden() then
        if FM.Dialog.leader then
            JumpToGroupMember(FM.Dialog.leader)
            d(zo_strformat(GetString(SI_NC_FOLLOW_JUMPING), FM.Dialog.leader))
        end
        FM.CloseDialog()
    end
end

function FM.CloseDialog()
    FM.Dialog:SetHidden(true)
end

---------------------------------------------------------
-- 2. СОЗДАНИЕ UI
---------------------------------------------------------

local function CreateStyledButton(parent, name, text, offsetX, offsetY, normalBg, hoverBg, normalEdge, hoverEdge, onClick)
    local btn = WM:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(124, 30)
    btn:SetAnchor(BOTTOM, parent, BOTTOM, offsetX, offsetY)
    btn:SetFont("ZoFontWinH4")
    btn:SetText(text)
    btn:SetNormalFontColor(0.95, 0.95, 0.95, 1)
    btn:SetMouseOverFontColor(1, 1, 1, 1)

    local bg = WM:CreateControl("$(parent)BG", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)
    bg:SetDrawLevel(0)
    bg:SetCenterColor(unpack(normalBg))
    bg:SetEdgeColor(unpack(normalEdge))
    bg:SetEdgeTexture("", 8, 2, 1)

    btn:SetHandler("OnMouseEnter", function()
        bg:SetCenterColor(unpack(hoverBg))
        bg:SetEdgeColor(unpack(hoverEdge))
    end)

    btn:SetHandler("OnMouseExit", function()
        bg:SetCenterColor(unpack(normalBg))
        bg:SetEdgeColor(unpack(normalEdge))
    end)

    btn:SetHandler("OnClicked", onClick)

    local bindLabel = WM:CreateControl("$(parent)BindHint", btn, CT_LABEL)
    bindLabel:SetAnchor(TOP, btn, BOTTOM, 0, 3)
    bindLabel:SetFont("ZoFontGameSmall")
    bindLabel:SetColor(0.62, 0.62, 0.68, 1)
    bindLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    return btn, bindLabel
end

local function CreateDialog()
    local frame = WM:CreateTopLevelWindow("NecroCat_FollowDialog")
    frame:SetDimensions(360, 215)
    frame:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, NC.savedVars.followDialogLeft or 500, NC.savedVars.followDialogTop or 300)
    frame:SetHidden(true)
    frame:SetMouseEnabled(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)

    frame:SetHandler("OnMoveStop", function(self)
        NC.savedVars.followDialogLeft = self:GetLeft()
        NC.savedVars.followDialogTop = self:GetTop()
    end)

    local bg = WM:CreateControl("$(parent)BG", frame, CT_BACKDROP)
    bg:SetAnchorFill(frame)
    bg:SetCenterColor(0.05, 0.05, 0.07, 0.94)
    bg:SetEdgeColor(0.80, 0.62, 0.22, 0.90)
    bg:SetEdgeTexture("", 8, 2, 1)

    local headerBg = WM:CreateControl("$(parent)HeaderBG", frame, CT_BACKDROP)
    headerBg:SetAnchor(TOPLEFT, frame, TOPLEFT, 1, 1)
    headerBg:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -1, 1)
    headerBg:SetHeight(34)
    headerBg:SetCenterColor(0.10, 0.09, 0.08, 0.96)
    headerBg:SetEdgeColor(0, 0, 0, 0)

    local divider = WM:CreateControl("$(parent)Divider", frame, CT_BACKDROP)
    divider:SetAnchor(TOPLEFT, headerBg, BOTTOMLEFT, 0, 0)
    divider:SetAnchor(TOPRIGHT, headerBg, BOTTOMRIGHT, 0, 0)
    divider:SetHeight(1)
    divider:SetCenterColor(0.80, 0.62, 0.22, 0.55)
    divider:SetEdgeColor(0, 0, 0, 0)

    local titleLabel = WM:CreateControl("$(parent)Title", headerBg, CT_LABEL)
    titleLabel:SetAnchor(CENTER, headerBg, CENTER, 0, 0)
    titleLabel:SetFont("ZoFontWinH4")
    titleLabel:SetColor(0.95, 0.78, 0.30, 1)
    titleLabel:SetText(GetString(SI_NC_FOLLOW_DIALOG_HEADER))

    local closeBtn = WM:CreateControl("$(parent)CloseBtn", headerBg, CT_BUTTON)
    closeBtn:SetDimensions(26, 26)
    closeBtn:SetAnchor(RIGHT, headerBg, RIGHT, -4, 0)
    closeBtn:SetFont("ZoFontWinH3")
    closeBtn:SetText("×")
    closeBtn:SetNormalFontColor(0.65, 0.65, 0.68, 1)
    closeBtn:SetMouseOverFontColor(1, 0.38, 0.38, 1)
    closeBtn:SetHandler("OnClicked", FM.CloseDialog)

    local leaderLabel = WM:CreateControl("$(parent)Leader", frame, CT_LABEL)
    leaderLabel:SetAnchor(TOP, divider, BOTTOM, 0, 14)
    leaderLabel:SetDimensionConstraints(0, 0, 330, 0)
    leaderLabel:SetFont("ZoFontWinH2")
    leaderLabel:SetColor(1, 0.95, 0.82, 1)
    leaderLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    local zoneLabel = WM:CreateControl("$(parent)Zone", frame, CT_LABEL)
    zoneLabel:SetAnchor(TOP, leaderLabel, BOTTOM, 0, 4)
    zoneLabel:SetDimensionConstraints(0, 0, 330, 0)
    zoneLabel:SetFont("ZoFontWinH4")
    zoneLabel:SetColor(0.48, 0.82, 0.98, 1)
    zoneLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    local questionLabel = WM:CreateControl("$(parent)Question", frame, CT_LABEL)
    questionLabel:SetAnchor(TOP, zoneLabel, BOTTOM, 0, 12)
    questionLabel:SetDimensionConstraints(0, 0, 330, 0)
    questionLabel:SetFont("ZoFontWinH4")
    questionLabel:SetColor(0.82, 0.82, 0.85, 1)
    questionLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    questionLabel:SetText(GetString(SI_NC_FOLLOW_DIALOG_QUESTION))

    local _, yesBindLabel = CreateStyledButton(
        frame, "$(parent)BtnYes", GetString(SI_NC_FOLLOW_YES),
        -72, -24,
        { 0.12, 0.25, 0.16, 0.95 }, { 0.18, 0.38, 0.24, 1 },
        { 0.35, 0.72, 0.42, 0.85 }, { 0.50, 0.92, 0.58, 1 },
        FM.AcceptDialog
    )

    local _, noBindLabel = CreateStyledButton(
        frame, "$(parent)BtnNo", GetString(SI_NC_FOLLOW_NO),
        72, -24,
        { 0.15, 0.15, 0.18, 0.95 }, { 0.28, 0.14, 0.14, 1 },
        { 0.45, 0.45, 0.50, 0.80 }, { 0.85, 0.35, 0.35, 0.95 },
        FM.CloseDialog
    )

    FM.Dialog = frame
    FM.LeaderLabel = leaderLabel
    FM.ZoneLabel = zoneLabel
    FM.YesBindLabel = yesBindLabel
    FM.NoBindLabel = noBindLabel
end

---------------------------------------------------------
-- 3. ЛОГИКА
---------------------------------------------------------

local function GetBindingHint(actionName)
    local key = ZO_Keybindings_GetHighestPriorityBindingStringFromAction(actionName)
    if key and key ~= "" then
        return "[" .. zo_strtrim(key) .. "]"
    end
    return ""
end

function FM.OpenDialog(leader, zone)
    FM.LeaderLabel:SetText(leader)
    FM.ZoneLabel:SetText(zone)
    FM.YesBindLabel:SetText(GetBindingHint("NECROCAT_FOLLOW_YES"))
    FM.NoBindLabel:SetText(GetBindingHint("NECROCAT_FOLLOW_NO"))

    FM.Dialog.leader = leader
    FM.Dialog:SetHidden(false)
end

function FM.SendBeacon()
    if not IsUnitGrouped("player") then return end

    local name = zo_strformat("<<1>>", GetUnitName("player"))
    local zone = zo_strformat("<<1>>", GetUnitZone("player"))
    if zone == "" then
        zone = zo_strformat("<<1>>", GetPlayerLocationName())
    end
    if zone == "" then
        zone = "???"
    end

    local msg = string.format("FM:%s:%s", zo_strtrim(name), zo_strtrim(zone))
    StartChatInput("/p " .. msg, CHAT_CHANNEL_PARTY)
end

local function OnChatMessage(eventCode, channelType, fromName, messageText, isCustomerService, fromDisplayName)
    if channelType ~= CHAT_CHANNEL_PARTY then return end
    if type(messageText) ~= "string" then return end

    local leader, zone = string.match(messageText, "^FM:([^:]+):(.+)$")
    if not leader or not zone then return end

    local myChar = zo_strformat("<<1>>", GetUnitName("player"))
    local cleanFromName = zo_strformat("<<1>>", fromName)
    local senderIsSelf = (cleanFromName == myChar)

    if senderIsSelf and not NC.savedVars.followShowOwn then return end

    if NC.savedVars.followAutoAccept then
        JumpToGroupMember(leader)
    else
        FM.OpenDialog(leader, zone)
    end
end

local function SetupChatFilter()
    ZO_PreHook(CHAT_ROUTER, "FormatAndAddChatMessage", function(self, eventKey, channelType, fromName, messageText)
        if eventKey ~= EVENT_CHAT_MESSAGE_CHANNEL or channelType ~= CHAT_CHANNEL_PARTY then return end
        if type(messageText) == "string" and string.match(messageText, "^FM:([^:]+):(.+)$") then
            return true
        end
    end)
end

-- Переключение авторежима
function FM.ToggleAutoPrepare()
    NC.savedVars.followAutoPrepare = not NC.savedVars.followAutoPrepare
    FM.UpdateChatButtonColor()

    if NC.savedVars.followAutoPrepare then
        d(GetString(SI_NC_FOLLOW_AUTO_ON))
    else
        d(GetString(SI_NC_FOLLOW_AUTO_OFF))
    end
end

function FM.UpdateChatButtonColor()
    if NC.savedVars.followAutoPrepare then
        FM.ChatButton:SetAlpha(1.0)
    else
        FM.ChatButton:SetAlpha(0.35)
    end
end

local isFirstLoad = true

local function OnPlayerActivated()
    if isFirstLoad then
        isFirstLoad = false
        return
    end

    if not NC.savedVars.followAutoPrepare then return end
    if not IsUnitGrouped("player") then return end

    zo_callLater(FM.SendBeacon, 500)
end

-- Обновление позиции кнопки в чате
function FM.UpdateButtonPosition()
    local x = NC.savedVars.followButtonX or 177
    FM.ChatButton:ClearAnchors()
    FM.ChatButton:SetAnchor(TOPLEFT, ZO_ChatWindow, TOPLEFT, x, 10)
end

-- Сброс позиции кнопки на 177
function FM.ResetButtonPosition()
    NC.savedVars.followButtonX = 177
    FM.UpdateButtonPosition()
end

function FM.Init()
    CreateDialog()
    SetupChatFilter()

    EM:RegisterForEvent("NecroCat_Follow_Load", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent("NecroCat_Follow", EVENT_CHAT_MESSAGE_CHANNEL, OnChatMessage)

    SLASH_COMMANDS["/fm"] = FM.SendBeacon
    SLASH_COMMANDS["/fmdemo"] = function()
        FM.OpenDialog(GetString(SI_NC_FOLLOW_DEMO_PLAYER), GetString(SI_NC_FOLLOW_DEMO_ZONE))
    end

    local btn = WM:CreateControl("NecroCat_FollowChatBtn", ZO_ChatWindow, CT_BUTTON)
    btn:SetDimensions(28, 28)
    btn:SetAnchor(TOPLEFT, ZO_ChatWindow, TOPLEFT, NC.savedVars.followButtonX or 177, 10)
    btn:SetNormalTexture("/esoui/art/buttons/accept_up.dds")
    btn:SetMouseOverTexture("/esoui/art/buttons/accept_over.dds")
    btn:SetPressedTexture("/esoui/art/buttons/accept_down.dds")

    btn:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside then
            if button == MOUSE_BUTTON_INDEX_LEFT then
                FM.SendBeacon()
            elseif button == MOUSE_BUTTON_INDEX_RIGHT then
                FM.ToggleAutoPrepare()
            end
        end
    end)

    btn:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control)
        SetTooltipText(InformationTooltip, GetString(SI_NC_FOLLOW_TOOLTIP_TITLE) .. "\n" .. GetString(SI_NC_FOLLOW_TOOLTIP_DESC))
    end)

    btn:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    btn:SetHidden(not NC.savedVars.followShowButton)
    FM.ChatButton = btn

    FM.UpdateChatButtonColor()
end