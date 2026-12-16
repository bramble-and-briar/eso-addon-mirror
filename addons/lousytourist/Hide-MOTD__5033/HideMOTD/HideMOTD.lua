local HideMOTD = {
    name = "HideMOTD"
}

function HideMOTD.SuppressMOTD()
    local handlers = ZO_ChatSystem_GetEventHandlers()
    if not handlers then return end

    -- Suppress live Guild MOTD updates in chat
    if handlers[EVENT_GUILD_MOTD_CHANGED] then
        handlers[EVENT_GUILD_MOTD_CHANGED] = function() return true end
    end

    -- Suppress initial Guild MOTDs on login
    if handlers[EVENT_GUILD_DATA_LOADED] then
        handlers[EVENT_GUILD_DATA_LOADED] = function() return true end
    end

    -- Suppress ZeniMax System MOTDs
    if handlers[EVENT_SYSTEM_MOTD_CHANGED] then
        handlers[EVENT_SYSTEM_MOTD_CHANGED] = function() return true end
    end
end

local allowedTypes = {}
for _, name in ipairs({
    "NOTIFICATION_TYPE_GROUP_INVITE",
    "NOTIFICATION_TYPE_FRIEND_REQUEST",
    "NOTIFICATION_TYPE_TRADE_INVITE",
    "NOTIFICATION_TYPE_RESURRECT",
    "NOTIFICATION_TYPE_READY_CHECK",
    "NOTIFICATION_TYPE_GUILD_INVITE",
    "NOTIFICATION_TYPE_PLEDGE_OF_MARA",
    "NOTIFICATION_TYPE_DUEL_INVITE",
    "NOTIFICATION_TYPE_CUSTOMER_SERVICE",
}) do
    local val = _G[name]
    if val ~= nil then
        allowedTypes[val] = true
    end
end

ZO_PreHook(NOTIFICATIONS, "AddData", function(self, data)
    if not data or not data.notificationType then return end
    if not allowedTypes[data.notificationType] then
        return true
    end
end)

function HideMOTD.OnAddOnsLoaded()
    EVENT_MANAGER:UnregisterForEvent(HideMOTD.name, EVENT_ADDONS_LOADED)
    HideMOTD.SuppressMOTD()
end

EVENT_MANAGER:RegisterForEvent(HideMOTD.name, EVENT_ADDONS_LOADED, HideMOTD.OnAddOnsLoaded)
