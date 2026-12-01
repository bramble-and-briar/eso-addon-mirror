local A = AddOnAddOff
local N = {}
A.Notice = N
N.NEWS = {
    ["0.1.37"] = "Automatic can be turned off. Load a profile any time from the settings.",
}
local ICON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_new_64.dds"
function N.Init()
    local news = N.NEWS[A.version]
    local lib = LibNotification
    if not news or not lib or not lib.CreateProvider or A.store.account.noticeSeen == A.version then return end
    local provider = lib:CreateProvider()
    local function dismiss()
        A.store.account.noticeSeen = A.version
        ZO_ClearNumericallyIndexedTable(provider.notifications)
        provider:UpdateNotifications()
    end
    provider.notifications[1] = {
        dataType = NOTIFICATIONS_ALERT_DATA,
        notificationType = NOTIFICATION_TYPE_OUT_OF_DATE_ADDONS,
        secsSinceRequest = ZO_NormalizeSecondsSince(0),
        heading = "Add-on, Add-off",
        texture = ICON,
        shortDisplayText = "Add-on, Add-off " .. A.version,
        message = news,
        controlsOwnSounds = true,
        keyboardAcceptCallback = dismiss, keyboardDeclineCallback = dismiss,
        gamepadAcceptCallback = dismiss, gamepadDeclineCallback = dismiss,
        data = {},
    }
    provider:UpdateNotifications()
end
