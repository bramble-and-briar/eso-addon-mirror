-- ErrorCatcher.lua: Root namespace
ErrorCatcher = {
    name = "ErrorCatcher",
    displayName = "Error Catcher",
    version = "0.11.0",
    -- The parts that run inside other add-ons' code or run the collector: the watch on new globals, the
    -- event manager's registering functions replaced, the collections while a login lasts and at the game's
    -- warning. Off: on its first console run (0.10.0, 2026-12-05) the game went down at every login with this
    -- add-on enabled and came up with it disabled. With it off this add-on reads and writes, as 0.9.0 did.
    -- It is a constant of the file since the saved variables come only after every add-on's files have run.
    intrusive = false,
    savedVarsName = "ErrorCatcherSavedVars",
    savedVarsVersion = 1,
    ---@type ErrorCatcherState
    state = nil,
}
