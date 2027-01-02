HideMOTD = HideMOTD or {
    name = "HideMOTD",
    debug = false,
}
local HideMOTD = HideMOTD

local EVENT_MANAGER = EVENT_MANAGER
local ZO_PreHook = ZO_PreHook
local ZO_ChatSystem_GetEventHandlers = ZO_ChatSystem_GetEventHandlers
local EVENT_ADD_ON_LOADED = EVENT_ADD_ON_LOADED
local EVENT_PLAYER_ACTIVATED = EVENT_PLAYER_ACTIVATED
local EVENT_GUILD_DATA_LOADED = EVENT_GUILD_DATA_LOADED
local EVENT_GUILD_MOTD_CHANGED = EVENT_GUILD_MOTD_CHANGED
local EVENT_GUILD_SELF_JOINED_GUILD = EVENT_GUILD_SELF_JOINED_GUILD

local ALLOWED_NOTIFICATION_TYPES = {
    [NOTIFICATION_TYPE_RESURRECT] = true,
    [NOTIFICATION_TYPE_PLEDGE_OF_MARA] = true,
    [NOTIFICATION_TYPE_CUSTOMER_SERVICE] = true,
}

local SUPPRESSED_CHAT_EVENTS = {
    EVENT_GUILD_MOTD_CHANGED,
    EVENT_GUILD_DATA_LOADED,
    EVENT_GUILD_SELF_JOINED_GUILD,
}

local function SwallowEvent()
    return true
end

function HideMOTD.SuppressChatHandlers()
    local handlers = ZO_ChatSystem_GetEventHandlers()
    if not handlers then
        return
    end

    for _, eventId in ipairs(SUPPRESSED_CHAT_EVENTS) do
        if handlers[eventId] then
            handlers[eventId] = SwallowEvent
        end
    end
end

function HideMOTD.OnRefreshTrigger()
    HideMOTD.SuppressChatHandlers()
end

function HideMOTD.OnAddOnLoaded(_, addonName)
    if addonName ~= HideMOTD.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(HideMOTD.name, EVENT_ADD_ON_LOADED)

    HideMOTD.SuppressChatHandlers()

    ZO_PreHook(NOTIFICATIONS, "AddData", function(_, data)
        if not data then
            return
        end

        local nType = data.notificationType
        if nType and not ALLOWED_NOTIFICATION_TYPES[nType] then
            if HideMOTD.debug then
                d(string.format(
                    "[HideMOTD] Blocked AddData type=%s age=%s msg=%s",
                    tostring(nType),
                    tostring(data.secsSinceCreated),
                    tostring(data.message)
                ))
            end
            return true
        end
    end)

    if NOTIFICATIONS.RefreshData then
        ZO_PreHook(NOTIFICATIONS, "RefreshData", function()
            HideMOTD.SuppressChatHandlers()
        end)
    end

    SLASH_COMMANDS["/hidemotd"] = function(args)
        local cmd = (args or ""):lower():match("^%s*(.-)%s*$")
        if cmd == "debug" then
            HideMOTD.debug = not HideMOTD.debug
            d("[HideMOTD] Debug logging: " .. (HideMOTD.debug and "ON" or "OFF"))
        else
            d("[HideMOTD] Usage: /hidemotd debug (currently " .. (HideMOTD.debug and "ON" or "OFF") .. ")")
        end
    end

    EVENT_MANAGER:RegisterForEvent(
        HideMOTD.name .. "_Activated",
        EVENT_PLAYER_ACTIVATED,
        HideMOTD.OnRefreshTrigger
    )
    EVENT_MANAGER:RegisterForEvent(
        HideMOTD.name .. "_GuildDataLoaded",
        EVENT_GUILD_DATA_LOADED,
        HideMOTD.OnRefreshTrigger
    )
    EVENT_MANAGER:RegisterForEvent(
        HideMOTD.name .. "_GuildMotdChanged",
        EVENT_GUILD_MOTD_CHANGED,
        HideMOTD.OnRefreshTrigger
    )
end

EVENT_MANAGER:RegisterForEvent(HideMOTD.name, EVENT_ADD_ON_LOADED, HideMOTD.OnAddOnLoaded)