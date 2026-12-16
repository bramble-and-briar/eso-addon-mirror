-- ZenModeMain.lua: Entry point; wires state, saved vars, the
-- visibility rule, the wheel entry and the settings page.

local ZenMode = ZenMode

---Start a part the hiding does without. They read the game's own tables, as its source has them: where a console
---has one otherwise, the part is left out, said on screen and logged, and the rest starts.
---@param what string
---@param initialize fun()
local function StartOptional(what, initialize)
    local ok, err = pcall(initialize)
    if not ok then
        ZenMode.Alert(what .. " left alone until the UI reloads. Error: " .. string.sub(tostring(err), 1, 300))
    end
end

local function Initialize()
    ZenMode.state = ZenMode.State.Create()
    ZenMode.state.savedVars = ZO_SavedVars:NewAccountWide(
        ZenMode.savedVarsName,
        ZenMode.savedVarsVersion,
        nil,
        ZenMode.state.savedVars
    )

    ZenMode.NameplateActions.Initialize()
    StartOptional("the chat bubble and the quest name are", ZenMode.AlphaActions.Initialize)
    StartOptional("the chat channels are", ZenMode.ChatChannelActions.Initialize)
    StartOptional("the chat lines are", ZenMode.ChatLineActions.Initialize)
    ZenMode.VisibilityActions.Initialize()
    ZenMode.RadialActions.Initialize()
    ZenMode.SettingsActions.Initialize()

    ZenMode.Log(string.format("Loaded v%s, enabled %s",
        ZenMode.version, tostring(ZenMode.state.savedVars.enabled)))
end

EVENT_MANAGER:RegisterForEvent(ZenMode.name .. "_Load", EVENT_ADD_ON_LOADED, function(_eventId, addonName)
    if addonName == ZenMode.name then
        EVENT_MANAGER:UnregisterForEvent(ZenMode.name .. "_Load", EVENT_ADD_ON_LOADED)
        Initialize()
    end
end)
