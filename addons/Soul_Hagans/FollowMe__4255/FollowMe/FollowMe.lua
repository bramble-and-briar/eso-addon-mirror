FollowMe = {}
local FM = FollowMe
FM.name = "FollowMe"

local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER
local LAM = LibAddonMenu2
local GetString = GetString
local zo_strformat = zo_strformat

-- =====================
-- 1. ФУНКЦИИ ДЕЙСТВИЙ (БИНДЫ И ТЕЛЕПОРТ)
-- =====================

function FM.AcceptDialog()
    if not FM.Dialog:IsHidden() then
        if FM.Dialog.leader then
            JumpToGroupMember(FM.Dialog.leader)
            CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_TELEPORTING) .. FM.Dialog.leader)
        end
        FM.CloseDialog()
    end
end

function FM.CloseDialog()
    FM.Dialog:SetHidden(true)
end

-- =====================
-- 2. СОЗДАНИЕ UI ОКНА
-- =====================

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
    local frame = WM:CreateTopLevelWindow("FollowMe_FollowDialog")
    frame:SetDimensions(360, 215)
    frame:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, FM.savedVars.followDialogLeft, FM.savedVars.followDialogTop)
    frame:SetHidden(true)
    frame:SetMouseEnabled(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)

    frame:SetHandler("OnMoveStop", function(self)
        FM.savedVars.followDialogLeft = self:GetLeft()
        FM.savedVars.followDialogTop = self:GetTop()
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
    titleLabel:SetText(GetString(FOLLOWME_DIALOG_SUMMONED))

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
    questionLabel:SetText(zo_strtrim(zo_strformat(GetString(FOLLOWME_DIALOG_TEXT), "", "")))

    local _, yesBindLabel = CreateStyledButton(
        frame, "$(parent)BtnYes", GetString(FOLLOWME_DIALOG_YES),
        -72, -24,
        { 0.12, 0.25, 0.16, 0.95 }, { 0.18, 0.38, 0.24, 1 },
        { 0.35, 0.72, 0.42, 0.85 }, { 0.50, 0.92, 0.58, 1 },
        FM.AcceptDialog
    )

    local _, noBindLabel = CreateStyledButton(
        frame, "$(parent)BtnNo", GetString(FOLLOWME_DIALOG_NO),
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

-- =====================
-- 3. ЛОГИКА ДИАЛОГА И СИГНАЛОВ
-- =====================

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
    FM.YesBindLabel:SetText(GetBindingHint("FOLLOWME_YES"))
    FM.NoBindLabel:SetText(GetBindingHint("FOLLOWME_NO"))

    FM.Dialog.leader = leader
    FM.Dialog:SetHidden(false)
end

function FM.SendBeacon()
    if not IsUnitGrouped("player") then
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_NOT_IN_GROUP))
        return
    end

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

    if senderIsSelf and not FM.savedVars.showOwn then
        return
    end

    if FM.savedVars.autoAccept then
        JumpToGroupMember(leader)
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_AUTO_TELEPORT) .. leader)
    else
        FM.OpenDialog(leader, zone)
    end
end

local function SetupChatFilter()
    ZO_PreHook(CHAT_ROUTER, "FormatAndAddChatMessage", function(self, eventKey, channelType, fromName, messageText)
        if not FM.savedVars.hideChatMessages then return end
        if eventKey ~= EVENT_CHAT_MESSAGE_CHANNEL or channelType ~= CHAT_CHANNEL_PARTY then return end
        if type(messageText) == "string" and string.match(messageText, "^FM:([^:]+):(.+)$") then
            return true
        end
    end)
end

-- =====================
-- 4. КНОПКА В ЧАТЕ
-- =====================

local function CreateChatButton()
    local btn = WM:CreateControl("FollowMeChatBtn", ZO_ChatWindow, CT_BUTTON)
    btn:SetDimensions(28, 28)
    btn:SetAnchor(TOPLEFT, ZO_ChatWindow, TOPLEFT, FM.savedVars.buttonX, 10)
    btn:SetNormalTexture("/esoui/art/buttons/accept_up.dds")
    btn:SetMouseOverTexture("/esoui/art/buttons/accept_over.dds")
    btn:SetPressedTexture("/esoui/art/buttons/accept_down.dds")

    btn:SetHandler("OnClicked", FM.SendBeacon)

    btn:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control)
        SetTooltipText(InformationTooltip, GetString(FOLLOWME_TOOLTIP_TITLE) .. "\n" .. GetString(FOLLOWME_TOOLTIP_DESC))
    end)

    btn:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    FM.ChatButton = btn

    if not FM.savedVars.showButton then
        btn:SetHidden(true)
    end
end

local function UpdateButtonPosition()
    FM.ChatButton:ClearAnchors()
    FM.ChatButton:SetAnchor(TOPLEFT, ZO_ChatWindow, TOPLEFT, FM.savedVars.buttonX, 10)
end

local function ResetButtonPosition()
    FM.savedVars.buttonX = 177
    UpdateButtonPosition()
    CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_BUTTON_RESET))
end

-- =====================
-- 5. СЛЭШ-КОМАНДЫ
-- =====================

local function RegisterSlashCommands()
    SLASH_COMMANDS["/fm"] = FM.SendBeacon

    SLASH_COMMANDS["/fmauto"] = function()
        FM.savedVars.autoAccept = not FM.savedVars.autoAccept
        CHAT_SYSTEM:AddMessage("[FollowMe] " .. GetString(FOLLOWME_SETTINGS_AUTO_ACCEPT) .. ": " .. (FM.savedVars.autoAccept and GetString(FOLLOWME_STATUS_ON) or GetString(FOLLOWME_STATUS_OFF)))
    end

    SLASH_COMMANDS["/fmshow"] = function()
        FM.savedVars.showOwn = not FM.savedVars.showOwn
        CHAT_SYSTEM:AddMessage("[FollowMe] " .. GetString(FOLLOWME_SETTINGS_SHOW_OWN) .. ": " .. (FM.savedVars.showOwn and GetString(FOLLOWME_STATUS_ON) or GetString(FOLLOWME_STATUS_OFF)))
    end

    SLASH_COMMANDS["/fmpos"] = function(extra)
        if extra and extra ~= "" then
            local newPos = tonumber(extra)
            if newPos and newPos >= 0 and newPos <= 500 then
                FM.savedVars.buttonX = newPos
                UpdateButtonPosition()
                CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_BUTTON_POSITION_SET) .. newPos)
            else
                CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_BUTTON_POSITION_USAGE))
            end
        else
            CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_BUTTON_CURRENT_POSITION) .. FM.savedVars.buttonX)
        end
    end

    SLASH_COMMANDS["/fmhelp"] = function()
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_HELP_TITLE))
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_HELP_FM))
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_HELP_FMAUTO))
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_HELP_FMSHOW))
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_HELP_FMPOS))
        CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_HELP_FMSETTINGS))
    end

    SLASH_COMMANDS["/fmsettings"] = function()
        LAM:OpenToPanel(FM.settingsPanel)
    end

    SLASH_COMMANDS["/fmdemo"] = function()
        FM.OpenDialog(GetString(FOLLOWME_DEMO_PLAYER), GetString(FOLLOWME_DEMO_ZONE))
    end
end

-- =====================
-- 6. МЕНЮ НАСТРОЕК (LAM)
-- =====================

local function CreateSettingsMenu()
    local panelData = {
        type = "panel",
        name = "FollowMe_Settings",
        displayName = "|c00FF00Follow|rMe",
        author = "|cff6401Soul_Hagans|r",
        version = "2.0.1",
        registerForDefaults = true,
    }

    local optionsData = {
        {
            type = "checkbox",
            name = GetString(FOLLOWME_SETTINGS_AUTO_ACCEPT),
            tooltip = GetString(FOLLOWME_SETTINGS_AUTO_ACCEPT_TT),
            getFunc = function() return FM.savedVars.autoAccept end,
            setFunc = function(value) FM.savedVars.autoAccept = value end,
            default = false,
        },
        {
            type = "checkbox",
            name = GetString(FOLLOWME_SETTINGS_SHOW_OWN),
            tooltip = GetString(FOLLOWME_SETTINGS_SHOW_OWN_TT),
            getFunc = function() return FM.savedVars.showOwn end,
            setFunc = function(value) FM.savedVars.showOwn = value end,
            default = false,
        },
        {
            type = "checkbox",
            name = GetString(FOLLOWME_SETTINGS_HIDE_CHAT),
            tooltip = GetString(FOLLOWME_SETTINGS_HIDE_CHAT_TT),
            getFunc = function() return FM.savedVars.hideChatMessages end,
            setFunc = function(value) FM.savedVars.hideChatMessages = value end,
            default = true,
        },
        {
            type = "checkbox",
            name = GetString(FOLLOWME_SETTINGS_SHOW_BUTTON),
            tooltip = GetString(FOLLOWME_SETTINGS_SHOW_BUTTON_TT),
            getFunc = function() return FM.savedVars.showButton end,
            setFunc = function(value)
                FM.savedVars.showButton = value
                FM.ChatButton:SetHidden(not value)
            end,
            default = true,
        },
        {
            type = "slider",
            name = GetString(FOLLOWME_SETTINGS_BUTTON_X),
            tooltip = GetString(FOLLOWME_SETTINGS_BUTTON_X_TT),
            min = 0,
            max = 500,
            step = 1,
            getFunc = function() return FM.savedVars.buttonX end,
            setFunc = function(value)
                FM.savedVars.buttonX = value
                UpdateButtonPosition()
            end,
            default = 177,
        },
        {
            type = "button",
            name = GetString(FOLLOWME_SETTINGS_RESET_BUTTON),
            tooltip = GetString(FOLLOWME_SETTINGS_RESET_BUTTON_TT),
            func = ResetButtonPosition,
        },
        {
            type = "checkbox",
            name = GetString(FOLLOWME_SETTINGS_ACCOUNT_WIDE),
            tooltip = GetString(FOLLOWME_SETTINGS_ACCOUNT_WIDE_TT),
            getFunc = function() return FM.accountVars.accountWide end,
            setFunc = function(value)
                FM.accountVars.accountWide = value
                CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_SETTINGS_APPLIED) .. (value and GetString(FOLLOWME_ACCOUNT_WIDE) or GetString(FOLLOWME_CHARACTER_ONLY)))
                CHAT_SYSTEM:AddMessage(GetString(FOLLOWME_RELOAD_UI_REQUIRED))
            end,
            default = true,
            warning = GetString(FOLLOWME_RELOAD_UI_REQUIRED),
        },
    }

    FM.settingsPanel = LAM:RegisterAddonPanel("FollowMe_Settings", panelData)
    LAM:RegisterOptionControls("FollowMe_Settings", optionsData)
end

-- =====================
-- 7. ИНИЦИАЛИЗАЦИЯ
-- =====================

local function OnAddOnLoaded(eventCode, addonName)
    if addonName ~= FM.name then return end
    EM:UnregisterForEvent(FM.name, EVENT_ADD_ON_LOADED)

    local defaults = {
        autoAccept = false,
        showOwn = false,
        hideChatMessages = true,
        showButton = true,
        buttonX = 177,
        accountWide = true,
        followDialogLeft = 500,
        followDialogTop = 300,
    }

    FM.accountVars = ZO_SavedVars:NewAccountWide("FollowMe_SavedSettings", 1, nil, defaults, GetWorldName())
    if FM.accountVars.accountWide then
        FM.savedVars = FM.accountVars
    else
        FM.savedVars = ZO_SavedVars:NewCharacterIdSettings("FollowMe_SavedSettings", 1, nil, defaults, GetWorldName())
    end

    CreateDialog()
    CreateChatButton()
    CreateSettingsMenu()
    RegisterSlashCommands()
    SetupChatFilter()

    EM:RegisterForEvent(FM.name, EVENT_CHAT_MESSAGE_CHANNEL, OnChatMessage)
end

EM:RegisterForEvent(FM.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)