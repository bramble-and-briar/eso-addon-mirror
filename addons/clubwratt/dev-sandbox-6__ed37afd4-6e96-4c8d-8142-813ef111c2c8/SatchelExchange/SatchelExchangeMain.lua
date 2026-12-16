-- SatchelExchangeMain.lua: Entry point; wires state, saved vars, the store keybind,
-- the unboxer's triggers, the wheel entry, and the list's look at the backpack
-- on arrival in the world.

local SatchelExchange = SatchelExchange

local function Initialize()
    local State = SatchelExchange.State

    SatchelExchange.state = State.Create()
    SatchelExchange.state.savedVars = ZO_SavedVars:NewAccountWide(
        SatchelExchange.savedVarsName,
        SatchelExchange.savedVarsVersion,
        nil,
        SatchelExchange.state.savedVars
    )
    State.MigrateSavedVars(SatchelExchange.state.savedVars)

    SatchelExchange.KeybindActions.Initialize()
    SatchelExchange.StoreActions.InitializeSessionHandlers()
    SatchelExchange.UnboxActions.InitializePersistentHandlers()
    SatchelExchange.SettingsActions.Initialize()
    SatchelExchange.RadialActions.Initialize()

    -- What the backpack holds when the player arrives is offered on the
    -- settings page's list, without a word.
    EVENT_MANAGER:RegisterForEvent(SatchelExchange.name, EVENT_PLAYER_ACTIVATED, function()
        if SatchelExchange.state.savedVars.enabled then
            SatchelExchange.ListActions.MeetBackpack()
        end
    end)

    SatchelExchange.Log(string.format("Loaded v%s", SatchelExchange.version))
end

EVENT_MANAGER:RegisterForEvent(SatchelExchange.name, EVENT_ADD_ON_LOADED, function(_eventId, addonName)
    if addonName == SatchelExchange.name then
        Initialize()
        EVENT_MANAGER:UnregisterForEvent(SatchelExchange.name, EVENT_ADD_ON_LOADED)
    end
end)
