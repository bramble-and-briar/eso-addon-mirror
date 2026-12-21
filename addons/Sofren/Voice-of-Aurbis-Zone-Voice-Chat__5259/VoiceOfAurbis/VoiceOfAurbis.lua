local VoiceOfAurbis = {}
d("|c00FF00Voice of Aurbis|r: Lua file loaded")
local SV = nil

local function UpdateZoneInfo()
    local zoneIndex = GetUnitZoneIndex("player")
    local zoneId = GetZoneId(zoneIndex)

    -- Ignore subzone/POI changes within the same zone
    if SV.lastZoneId and SV.lastZoneId == zoneId then
        return
    end

    local zoneName = GetZoneNameById(zoneId)
    local worldName = GetWorldName()

    -- Ignore subzone/POI changes within the same zone
    if SV.lastZoneId and SV.lastZoneId == zoneId then
        return
    end

    -- Rate limit: only reload once every 3 seconds
    local now = GetTimeStamp()
    if SV.lastReloadTimestamp and (now - SV.lastReloadTimestamp) < 3 then
        return
    end

    SV.lastWorld = worldName
    SV.lastZone = zoneName
    SV.lastZoneId = zoneId
    SV.timestamp = now
    SV.lastReloadTimestamp = now

    -- Auto-reload UI so SavedVariables flushes to disk immediately
    if SV.autoReload then
        ReloadUI()
    end

    d(string.format("|c00FF00Voice of Aurbis|r: %s - %s (zoneId %d)", zoneName, worldName, zoneId))
end

function VoiceOfAurbis.Initialize()
    SV = ZO_SavedVars:NewAccountWide("VoiceOfAurbis_SV", 1, nil, {
        lastWorld = "",
        lastZone = "",
        lastZoneId = 0,
        timestamp = 0,
        autoReload = true,
        bridgeCode = "",
    })

    -- Fire on every zone change (loading screen, wayshrine, travel)
    EVENT_MANAGER:RegisterForEvent("VoiceOfAurbis", EVENT_ZONE_CHANGED, function()
        UpdateZoneInfo()
    end)

    -- Fire on login / reload / entering the world
    EVENT_MANAGER:RegisterForEvent("VoiceOfAurbis", EVENT_PLAYER_ACTIVATED, function()
        UpdateZoneInfo()
    end)
end

EVENT_MANAGER:RegisterForEvent("VoiceOfAurbis", EVENT_ADD_ON_LOADED, function(event, addonName)
    if addonName == "VoiceOfAurbis" then
        VoiceOfAurbis.Initialize()
        
        -- Create settings panel using LibAddonMenu-2.0
        local LAM2 = LibAddonMenu2
        if LAM2 then
            local panelData = {
                type = "panel",
                name = "Voice of Aurbis",
                displayName = "Voice of Aurbis",
                author = "@DSofren",
                version = "0.6.2",
                registerForRefresh = true,
                registerForDefaults = true,
            }
            LAM2:RegisterAddonPanel("VoiceOfAurbisPanel", panelData)

            local optionsData = {
                {
                    type = "checkbox",
                    name = "Enable Automatic ReloadUI",
                    tooltip = "When enabled, the UI will automatically reload on zone changes so your Discord voice channel updates immediately.",
                    getFunc = function() return SV.autoReload end,
                    setFunc = function(value) SV.autoReload = value end,
                    width = "full",
                    default = true,
                },
                {
                    type = "submenu",
                    name = "Bridge Code",
                    tooltip = "Bridge code and Discord settings for the Voice of Aurbis Python bridge.",
                    controls = {
                        {
                            type = "description",
                            text = '|cCCBBBBPaste your Voice of Aurbis bridge code here.\nThis code is obtained by joining the Discord server,\nthen typing "/voice-bridge code" in the #code-request channel.|r',
                            width = "full",
                        },
                        {
                            type = "editbox",
                            name = "Bridge Code:",
                            getFunc = function() return SV.bridgeCode end,
                            setFunc = function(value) SV.bridgeCode = value:sub(1, 32) end,
                            width = "full",
                            default = "",
                        },
                        {
                            type = "description",
                            text = "Discord Server Link: |cDDCCFFhttps://discord.gg/gWaDrMPhge|r",
                            width = "full",
                        },
                        {
                            type = "description",
                            text = "Bridge Status: " .. (SV.bridgeCode and #SV.bridgeCode == 32 and "|c00FF00Configured. You may now use aurbis_bridge|r" or "|cFF0000Not configured|r"),
                            tooltip = "Shows whether a valid 32-character bridge code is saved in Settings. aurbis_bridge reads this from SavedVariables.",
                            width = "full",
                        },
                    },
                },
                {
                    type = "button",
                    name = "Reload UI",
                    tooltip = "Reloads the UI so SavedVariables flush and the bridge picks up your code.",
                    func = function()
                        ReloadUI()
                    end,
                    width = "half",
                },
            }
            LAM2:RegisterOptionControls("VoiceOfAurbisPanel", optionsData)
        end
        
        EVENT_MANAGER:UnregisterForEvent("VoiceOfAurbis", EVENT_ADD_ON_LOADED)
    end
end)