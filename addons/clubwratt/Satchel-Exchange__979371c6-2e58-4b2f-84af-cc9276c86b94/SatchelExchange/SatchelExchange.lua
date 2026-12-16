-- SatchelExchange.lua: Root namespace
SatchelExchange = {
    name = "SatchelExchange",
    version = "0.16.3",
    savedVarsName = "SatchelExchangeSavedVars",
    -- v8: defaults reset so auto-unbox is on out of the box for everyone
    savedVarsVersion = 8,
    ---@type SatchelExchangeState
    state = nil,
}

