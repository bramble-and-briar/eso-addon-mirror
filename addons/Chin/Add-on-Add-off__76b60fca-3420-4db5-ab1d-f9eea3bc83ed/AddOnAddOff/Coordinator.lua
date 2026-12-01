local A = AddOnAddOff
local K = {}
K.__index = K
A.Coordinator = K
function K.New(store, environment)
    return setmetatable({ store = store, env = environment, state = store.runtime,
        active = false, cache = {} }, K)
end
function K:Config() return self.store:Config() end
function K:Stop()
    self.state.phase = "halted"
    if self.env.uncover then self.env.uncover() end
end
function K:Inventory()
    local inventory = self.env.inventory()
    if not inventory then self:Stop(); return nil end
    return inventory
end
function K:Startup()
    local inventory = self:Inventory()
    if not inventory then return end
    self.loaded = A.Copy(inventory.enabled)
    local state = self.state
    local switched = state.phase == "reload_requested" and state.expected and A.SameSet(inventory.enabled, state.expected)
    local interrupted = state.phase == "applying"
    state.phase, state.expected = "idle", nil
    if interrupted then self:Stop() end
    if switched or not state.lastGood then state.lastGood = A.Copy(inventory.enabled) end
end
function K:Plan(profileName, inventory)
    local config = self:Config()
    local profile = config.profiles[profileName]
    if not profile then return nil end
    if self.cache.inventory ~= (inventory.signature or inventory) or self.cache.revision ~= config.revision then
        self.cache = { inventory = inventory.signature or inventory, revision = config.revision }
    end
    if not self.cache[profileName] then
        self.cache[profileName] = A.Resolver.Resolve(inventory, profile.addons)
    end
    return self.cache[profileName]
end
function K:Resume()
    self.state.phase, self.state.expected = "idle", nil
end
function K:CancelSwitch()
    if self.state.phase == "reload_requested" then self.state.phase, self.state.expected = "idle", nil end
end
function K:Deactivate()
    self.active = false
    if self.state.phase == "pending" or self.state.phase == "halted" then self.state.phase = "idle" end
end
function K:Switch(inventory, plan)
    local state = self.state
    state.previous = A.Copy(inventory.enabled)
    state.expected = A.Copy(plan.enabled)
    state.phase = "applying"
    if not self.env.apply(inventory, plan) then self:Stop(); return false end
    state.phase = "reload_requested"
    if not pcall(self.env.reload) then self:Stop(); return false end
    local expected = state.expected
    self.env.watchdog(function()
        if state.phase == "reload_requested" and state.expected == expected then self:Stop() end
    end)
    return true
end
function K:Evaluate(profileName)
    local state, config = self.state, self:Config()
    if state.phase == "halted" or state.phase == "reload_requested" or state.phase == "applying" then return false end
    if not config.automatic then
        if state.phase == "pending" then state.phase = "idle" end
        return false
    end
    local profile = config.profiles[profileName]
    if not profile or not profile.enabled then
        state.phase = "idle"
        return false
    end
    local inventory = self:Inventory()
    if not inventory then return false end
    local plan = self:Plan(profileName, inventory)
    if A.SameSet(plan.enabled, inventory.enabled) and A.SameSet(plan.enabled, self.loaded or {}) then
        state.phase = "idle"
        return false
    end
    if not self.active or not self.env.safe() then
        state.phase = "pending"
        return false
    end
    return self:Switch(inventory, plan)
end
function K:Load(profileName)
    local state = self.state
    if state.phase == "reload_requested" or state.phase == "applying" then return "busy" end
    local inventory = self:Inventory()
    if not inventory then return "busy" end
    local plan = self:Plan(profileName, inventory)
    if not plan then return "busy" end
    if A.SameSet(plan.enabled, inventory.enabled) and A.SameSet(plan.enabled, self.loaded or {}) then return "loaded" end
    if not self.active or not self.env.safe() then return "unsafe" end
    state.phase = "idle"
    return self:Switch(inventory, plan) and "switching" or "busy"
end
function K:Current()
    local inventory = self.env.inventory()
    if not inventory then return nil end
    for _, profileName in ipairs(A.profiles) do
        local plan = self:Plan(profileName, inventory)
        if plan and A.SameSet(plan.enabled, self.loaded or inventory.enabled) then return profileName end
    end
end
function K:Recover()
    local target = self.state.lastGood or self.state.previous
    if not target then self.env.notify("No recovery saved"); return false end
    self:Config().automatic = false
    self:Resume()
    local inventory = self:Inventory()
    if not inventory then return false end
    local profile = {}
    for _, name in ipairs(inventory.order) do
        profile[name] = target[name]
        if profile[name] == nil then profile[name] = inventory.enabled[name] end
    end
    local plan = A.Resolver.Resolve(inventory, profile)
    if A.SameSet(plan.enabled, inventory.enabled) and A.SameSet(plan.enabled, self.loaded or {}) then
        self.env.notify("Configuration restored"); return true
    end
    if not self.active or not self.env.safe() then self.env.notify("Try recovery when safe"); return false end
    return self:Switch(inventory, plan)
end
