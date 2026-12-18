-- SmartTraderState.lua: Pure data initialization
-- Creates the initial state structure

local SmartTraderState = {}

function SmartTraderState.Create()
    ---@type SmartTraderState
    return {
        savedVars = {
            guildDataById = {},
            guildDataByTraderName = {},
            nextFlipTime = nil,
        },
        scanState = {
            active = false,
            searchQueue = {},
            currentSearchId = nil,
            currentSearchParams = nil,
            searchesCompleted = 0,
            totalSearches = 0,
            overflowWarnings = {}
        },
        stoppedSearchIds = {},
        reticleState = {
            lastCheckedGuildId = nil,
            lastCheckedTraderName = nil,
            lastFormattedText = nil
        }
    }
end

SmartTrader.State = SmartTraderState
