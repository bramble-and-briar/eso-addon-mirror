local HavocBigPack = HavocBigPack
-- Havoc BigPack: toggle native foreign leaderboard notifications without deleting records.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local caption,frame
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function showing() return GetSetting_Bool(SETTING_TYPE_UI,UI_SETTING_SHOW_LEADERBOARD_NOTIFICATIONS) end
local function refresh()
    if caption then
        local on=showing()
        caption:SetText(on and tr("Ranglisten: AN","Leaderboards: ON") or tr("Ranglisten: AUS","Leaderboards: OFF"))
        frame:SetCenterColor(on and .18 or .07,.025,.035,.94)
    end
end
local function set(show)
    SetSetting(SETTING_TYPE_UI,UI_SETTING_SHOW_LEADERBOARD_NOTIFICATIONS,tostring(show))
    CALLBACK_MANAGER:FireCallbacks(show and "LeaderboardNotifications_On" or "LeaderboardNotifications_Off")
    if NOTIFICATIONS and NOTIFICATIONS.RefreshNotificationList then NOTIFICATIONS:RefreshNotificationList() end
    refresh()
end
local function initialize()
    if frame or not ZO_Notifications then return end
    frame=WM:CreateControl(ADDON.."NoticeFilter",ZO_Notifications,CT_BACKDROP)
    frame:SetAnchor(TOPRIGHT,ZO_Notifications,TOPRIGHT,0,-36);frame:SetDimensions(184,28)
    frame:SetEdgeTexture("",1,1,1,0);frame:SetEdgeColor(.94,.76,.39,1)
    frame:SetDrawTier(DT_HIGH);frame:SetDrawLayer(DL_OVERLAY);frame:SetMouseEnabled(false)
    caption=WM:CreateControl(nil,frame,CT_LABEL);caption:SetAnchorFill(frame);caption:SetFont("ZoFontGameBold");caption:SetColor(.94,.76,.39,1);caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER);caption:SetVerticalAlignment(TEXT_ALIGN_CENTER);caption:SetMouseEnabled(false)
    local button=WM:CreateControl(nil,frame,CT_BUTTON);button:SetAnchorFill(frame);button:SetMouseEnabled(true)
    button:SetHandler("OnClicked",function()set(not showing())end)
    if NOTIFICATIONS_FRAGMENT then NOTIFICATIONS_FRAGMENT:RegisterCallback("StateChange",function(_,state)if state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN then refresh()end end) end
    refresh()
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."NoticeFilter",EVENT_ADD_ON_LOADED)
    SLASH_COMMANDS["/havocbigpackmeldungen"]=function(arg)if arg=="an" then set(true) elseif arg=="aus" then set(false) else set(not showing())end end
    EM:RegisterForEvent(ADDON.."NoticeFilter",EVENT_PLAYER_ACTIVATED,initialize)
end
EM:RegisterForEvent(ADDON.."NoticeFilter",EVENT_ADD_ON_LOADED,loaded)
