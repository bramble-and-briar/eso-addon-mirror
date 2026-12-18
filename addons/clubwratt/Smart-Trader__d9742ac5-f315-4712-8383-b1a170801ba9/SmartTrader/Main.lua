-- Main.lua: Imperative initialization and orchestration
-- This is the main entry point that wires everything together

local SmartTrader = SmartTrader

---Initialize the addon
local function Initialize()
    local State = SmartTrader.State
    local GuildActions = SmartTrader.GuildActions
    local ReticleActions = SmartTrader.ReticleActions
    local ScanActions = SmartTrader.ScanActions
    local MapActions = SmartTrader.MapActions
    local GuildUtils = SmartTrader.GuildUtils

    -- Initialize state (defaults) then load saved variables
    SmartTrader.state = State.Create()
    SmartTrader.state.savedVars = ZO_SavedVars:NewAccountWide(
        "SmartTraderSavedVars",
        6, -- Bumped version for removing flipState/lastGuildScanTime
        nil,
        SmartTrader.state.savedVars
    )

    local currentTime = GetTimeStamp()
    math.randomseed(GetTimeStamp() + GetFrameTimeMilliseconds())
    ReticleActions.Initialize()
    MapActions.Initialize()

    -- Register event listeners
    EVENT_MANAGER:RegisterForEvent(SmartTrader.name, EVENT_GUILD_FINDER_SEARCH_COMPLETE, function(eventId, searchId)
        ScanActions.OnSearchComplete(searchId)
    end)

    EVENT_MANAGER:RegisterForEvent(SmartTrader.name, EVENT_PLAYER_ACTIVATED, function(eventId, initial)
        local savedVars = SmartTrader.state.savedVars
        local now = GetTimeStamp()

        -- Single rescan check: is cache valid?
        local needsRescan = (not savedVars.nextFlipTime) or (now >= savedVars.nextFlipTime)

        if needsRescan then
            -- RESCAN FLOW: Clear → Derive → Scan
            -- Clear trader locations but preserve guild sizes
            GuildActions.ClearTraderLocationsPreserveGuilds()

            -- Derive new expiry timestamp (flip + grace)
            local baseFlip = GuildUtils.GetNextTraderFlipTime(GetWorldName(), now)
            local grace = 15 * 60 + math.random(0, 15 * 60)
            savedVars.nextFlipTime = baseFlip + grace

            -- Start scan
            ScanActions.StartFullScan()
        end
    end)

end

---Handle slash commands: each answers in the chat
---@param args string
local function HandleCommand(args)
    local GuildUtils = SmartTrader.GuildUtils
    local ScanActions = SmartTrader.ScanActions
    local Chat = SmartTrader.Chat

    args = args or ""

    if args == "scan" or args == "s" then
        if ScanActions then
            if SmartTrader.state.scanState.active then
                Chat("[SmartTrader] Scan already in progress! Use /st stop to cancel.")
            else
                Chat("[SmartTrader] Starting manual guild scan...")
            end
            ScanActions.StartFullScan()
        else
            Chat("[SmartTrader] Addon not fully initialized yet.")
        end
    elseif args == "stop" then
        if ScanActions then
            if SmartTrader.state.scanState.active then
                Chat("[SmartTrader] Cancelling scan...")
            else
                Chat("[SmartTrader] No scan is currently running.")
            end
            ScanActions.CancelScan()
        else
            Chat("[SmartTrader] Addon not fully initialized yet.")
        end
    elseif args == "clear" then
        local GuildActions = SmartTrader.GuildActions
        if SmartTrader.state.scanState.active then
            Chat("[SmartTrader] Cancelling scan...")
        end
        GuildActions.ClearAllCache()
        Chat("[SmartTrader] Cache cleared")
    elseif args == "flip" or args == "f" then
        local currentTime = GetTimeStamp()
        local megaserver = GetWorldName()
        local nextFlip = GuildUtils.GetNextTraderFlipTime(megaserver, currentTime)
        local hoursUntilFlip = (nextFlip - currentTime) / 3600
        local daysUntilFlip = hoursUntilFlip / 24

        if daysUntilFlip >= 1 then
            Chat(string.format("[SmartTrader] Next trader flip: %.1f days (%.1f hours)", daysUntilFlip, hoursUntilFlip))
        else
            Chat(string.format("[SmartTrader] Next trader flip: %.1f hours", hoursUntilFlip))
        end
    else
        Chat("[SmartTrader] /st scan | stop | clear | flip")
    end
end

-- Register slash commands
SLASH_COMMANDS["/smarttrader"] = HandleCommand
SLASH_COMMANDS["/st"] = HandleCommand

-- Initialize on addon loaded
EVENT_MANAGER:RegisterForEvent(SmartTrader.name, EVENT_ADD_ON_LOADED, function(event, addonName)
    if addonName == SmartTrader.name then
        Initialize()
        EVENT_MANAGER:UnregisterForEvent(SmartTrader.name, EVENT_ADD_ON_LOADED)
    end
end)
