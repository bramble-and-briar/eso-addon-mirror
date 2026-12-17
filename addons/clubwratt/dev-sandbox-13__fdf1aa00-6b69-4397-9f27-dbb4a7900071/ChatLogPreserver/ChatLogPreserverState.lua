-- ChatLogPreserverState.lua: Pure data initialization
-- Creates the initial state structure (defaults).

local ChatLogPreserverState = {}

function ChatLogPreserverState.Create()
    ---@type ChatLogPreserverSettingsData
    local settingsDefaults = {
        enabled = true,
        maxEntries = 200,
        logging = false,
    }

    ---@type ChatLogPreserverSavedVars
    local savedVars = {
        settings = {
            enabled = settingsDefaults.enabled,
            maxEntries = settingsDefaults.maxEntries,
            logging = settingsDefaults.logging,
        },
        history = {},
    }

    ---@type ChatLogPreserverStateData
    return {
        settingsDefaults = settingsDefaults,
        savedVars = savedVars,
        didRestore = false,
        restoreLines = nil,
        restoreNext = 1,
        printingAgainFrame = nil,
        isChatCallbackRegistered = false,
        replay = nil,
        capturesLogged = 0,
        lastWhisperTarget = nil,
        isChannelCallbackRegistered = false,
    }
end

ChatLogPreserver.State = ChatLogPreserverState
