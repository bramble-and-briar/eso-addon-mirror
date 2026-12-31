-- LibConsoleLoggerState.lua: shared state + saved vars

LibConsoleLogger = LibConsoleLogger or {}
LibConsoleLogger.State = LibConsoleLogger.State or {}

local State = LibConsoleLogger.State

State.defaults = State.defaults or {
    enabled = false,
    chatEnabled = true,
    url = "",
    maxLines = 4000, -- buffer cap in lines; see LibConsoleLogger:SetMaxLines
    scope = "",      -- the scope viewed and exported; "" is all scopes; see LibConsoleLogger:SetScope
    includeErrors = true, -- the game's errors show alongside the selected scope; see LibConsoleLogger:SetIncludeErrors
    compress = true, -- an export packs its chunks (DEFLATE); see LibConsoleLogger:SetCompress
    screenLog = "",  -- where the newest lines are drawn on the screen; "" is off; see LibConsoleLogger.ScreenLog
    memorySteps = false, -- where the add-on memory pool moves, by step of play; see LibConsoleLogger.MemorySteps
}

State.runtimeEnabled = State.runtimeEnabled or false
State.savedVars = LibConsoleLogger.savedVars or State.savedVars or nil

-- Pending persisted settings (used before SavedVars are available)
LibConsoleLogger._pendingUrl = LibConsoleLogger._pendingUrl or nil
LibConsoleLogger._pendingEnabled = LibConsoleLogger._pendingEnabled or nil
LibConsoleLogger._pendingChatEnabled = LibConsoleLogger._pendingChatEnabled or nil
LibConsoleLogger._pendingMaxLines = LibConsoleLogger._pendingMaxLines or nil
LibConsoleLogger._pendingScope = LibConsoleLogger._pendingScope or nil
LibConsoleLogger._pendingIncludeErrors = LibConsoleLogger._pendingIncludeErrors or nil
LibConsoleLogger._pendingCompress = LibConsoleLogger._pendingCompress or nil

LibConsoleLogger.savedVars = State.savedVars

---@return boolean
function LibConsoleLogger:_EnsureSavedVars()
    if State.savedVars ~= nil then
        LibConsoleLogger.savedVars = State.savedVars
        return true
    end
    if not ZO_SavedVars or not ZO_SavedVars.NewAccountWide then
        return false
    end

    State.savedVars = ZO_SavedVars:NewAccountWide(
        LibConsoleLogger.savedVarsName,
        LibConsoleLogger.savedVarsVersion,
        nil,
        State.defaults
    )
    LibConsoleLogger.savedVars = State.savedVars

    if LibConsoleLogger._pendingUrl ~= nil then
        State.savedVars.url = LibConsoleLogger._pendingUrl
        LibConsoleLogger._pendingUrl = nil
    end
    if LibConsoleLogger._pendingEnabled ~= nil then
        State.savedVars.enabled = LibConsoleLogger._pendingEnabled
        LibConsoleLogger._pendingEnabled = nil
    end
    if LibConsoleLogger._pendingChatEnabled ~= nil then
        State.savedVars.chatEnabled = LibConsoleLogger._pendingChatEnabled
        LibConsoleLogger._pendingChatEnabled = nil
    end
    if LibConsoleLogger._pendingMaxLines ~= nil then
        State.savedVars.maxLines = LibConsoleLogger._pendingMaxLines
        LibConsoleLogger._pendingMaxLines = nil
    end
    if LibConsoleLogger._pendingScope ~= nil then
        State.savedVars.scope = LibConsoleLogger._pendingScope
        LibConsoleLogger._pendingScope = nil
    end
    if LibConsoleLogger._pendingIncludeErrors ~= nil then
        State.savedVars.includeErrors = LibConsoleLogger._pendingIncludeErrors
        LibConsoleLogger._pendingIncludeErrors = nil
    end
    if LibConsoleLogger._pendingCompress ~= nil then
        State.savedVars.compress = LibConsoleLogger._pendingCompress
        LibConsoleLogger._pendingCompress = nil
    end

    return true
end
