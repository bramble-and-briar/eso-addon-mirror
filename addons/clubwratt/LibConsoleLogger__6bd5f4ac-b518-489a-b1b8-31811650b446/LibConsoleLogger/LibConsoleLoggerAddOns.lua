-- LibConsoleLoggerAddOns.lua: the add-ons and libraries installed, written to the log once a UI load
--
-- An export says which add-ons ran beside the ones that log, so a fault caused by another author's add-on can be
-- pinned on it from the log alone. Once every add-on has loaded (the first EVENT_PLAYER_ACTIVATED of a UI load)
-- the game's add-on manager is read for each add-on's name, AddOnVersion, library flag, enabled switch and load
-- state, and the list is buffered as a short block of this library's own lines, which every scope shows:
--
--   [LibConsoleLogger] --- add-ons: 3 installed, 1 library; states: enabled 2, dependencies_disabled 1 (each: name vAddOnVersion, lib, off when switched off, its state when not enabled) ---
--   [LibConsoleLogger] add-ons 1/1: Dustman v20240512, LibAddonMenu-2.0 v41 lib, Untaunted v0 off disabled
--
-- Several add-ons share a line, sorted by name: about 60 add-ons take 4-5 lines, not 60, so the list does not push
-- a session's own lines out of the buffer at every reload. Nothing is kept once the block is written.

LibConsoleLogger = LibConsoleLogger or {}
LibConsoleLogger.AddOns = LibConsoleLogger.AddOns or {}

local AddOns = LibConsoleLogger.AddOns

local EVENT_NAMESPACE = "LibConsoleLogger_AddOns"
-- Bytes of add-on entries on one line: a fifth of the 1900 a saved line may hold, so a line stays readable and
-- some 20 add-ons share it.
local LINE_BYTES = 400

-- The game's load states (ESOUIDocumentation.txt, "AddOnLoadState"), each written as its name without the prefix.
local STATE_CONSTANTS = {
    "ADDON_STATE_ENABLED",
    "ADDON_STATE_DISABLED",
    "ADDON_STATE_DEPENDENCIES_DISABLED",
    "ADDON_STATE_VERSION_MISMATCH",
    "ADDON_STATE_ERROR_STATE_UNABLE_TO_LOAD",
    "ADDON_STATE_TOC_LOADED",
    "ADDON_STATE_NO_STATE",
}
local LOADED_STATE = "enabled"

---@param state any the AddOnLoadState GetAddOnInfo returned
---@return string name "enabled", "dependencies_disabled"...; the number itself for a state the documentation lacks
local function StateName(state)
    for i = 1, #STATE_CONSTANTS do
        local constant = STATE_CONSTANTS[i]
        if _G[constant] ~= nil and _G[constant] == state then
            return string.lower(string.sub(constant, #"ADDON_STATE_" + 1))
        end
    end
    return tostring(state)
end

---Every installed add-on, read from the game's add-on manager.
---@return table[] entries { name, version, isLibrary, enabled, state }, sorted by name
local function Installed()
    local manager = GetAddOnManager()
    local entries = {}
    for i = 1, manager:GetNumAddOns() do
        local name, _, _, _, enabled, state, _, isLibrary = manager:GetAddOnInfo(i)
        entries[#entries + 1] = {
            name = name,
            version = manager:GetAddOnVersion(i),
            isLibrary = isLibrary,
            enabled = enabled,
            state = StateName(state),
        }
    end
    table.sort(entries, function(a, b)
        local la, lb = string.lower(a.name), string.lower(b.name)
        if la ~= lb then return la < lb end
        return a.name < b.name
    end)
    return entries
end

---@param entry table
---@return string
local function EntryText(entry)
    local text = string.format("%s v%s", entry.name, tostring(entry.version))
    if entry.isLibrary then text = text .. " lib" end
    if not entry.enabled then text = text .. " off" end
    if entry.state ~= LOADED_STATE then text = text .. " " .. entry.state end
    return text
end

---The block for these entries: one heading line, then the entries packed to lines of about LINE_BYTES.
---@param entries table[] sorted by name
---@return string[] lines
local function Lines(entries)
    local tag = "[" .. LibConsoleLogger.name .. "] "
    local libraries, stateCounts, stateOrder = 0, {}, {}
    for i = 1, #entries do
        local entry = entries[i]
        if entry.isLibrary then libraries = libraries + 1 end
        if not stateCounts[entry.state] then stateOrder[#stateOrder + 1] = entry.state end
        stateCounts[entry.state] = (stateCounts[entry.state] or 0) + 1
    end
    local states = {}
    for i = 1, #stateOrder do
        states[i] = stateOrder[i] .. " " .. stateCounts[stateOrder[i]]
    end

    local packed, current, bytes = {}, {}, 0
    for i = 1, #entries do
        local text = EntryText(entries[i])
        if #current > 0 and bytes + 2 + #text > LINE_BYTES then
            packed[#packed + 1] = table.concat(current, ", ")
            current, bytes = {}, 0
        end
        bytes = bytes + (#current > 0 and 2 or 0) + #text
        current[#current + 1] = text
    end
    if #current > 0 then packed[#packed + 1] = table.concat(current, ", ") end

    local lines = { string.format(
        "%s--- add-ons: %d installed, %d %s; states: %s (each: name vAddOnVersion, lib, off when switched off, its state when not enabled) ---",
        tag, #entries, libraries, libraries == 1 and "library" or "libraries",
        #states > 0 and table.concat(states, ", ") or "none") }
    for i = 1, #packed do
        lines[#lines + 1] = string.format("%sadd-ons %d/%d: %s", tag, i, #packed, packed[i])
    end
    return lines
end

---Buffer the list, where logging is on. Called once a UI load, after every add-on has loaded.
local function Write()
    if not LibConsoleLogger:IsEnabled() then
        return
    end
    local lines = Lines(Installed())
    for i = 1, #lines do
        LibConsoleLogger.WebExport.BufferD(lines[i])
    end
end

---Write the list at the first EVENT_PLAYER_ACTIVATED of this UI load, then stop listening: a zone change fires
---the event again and writes nothing. Called once the library has loaded.
function AddOns.Register()
    if not (EVENT_MANAGER and EVENT_PLAYER_ACTIVATED and GetAddOnManager) then
        return
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED)
        Write()
    end)
end
