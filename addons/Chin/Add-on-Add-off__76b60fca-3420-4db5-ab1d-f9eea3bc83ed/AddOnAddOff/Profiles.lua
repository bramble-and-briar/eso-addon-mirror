local A = AddOnAddOff
local P = {}
A.Profiles = P
function P.New(inventory)
    local config = { automatic = false, zoneOverrides = {}, profiles = {}, revision = 1 }
    for _, name in ipairs(A.profiles) do
        config.profiles[name] = { enabled = true, addons = {} }
        P.Import(config, name, inventory)
    end
    return config
end
function P.Import(config, profileName, inventory)
    local profile = assert(config.profiles[profileName], "Unknown profile")
    for _, name in ipairs(inventory.order) do
        local node = inventory.byName[name]
        if not node.library then profile.addons[name] = node.enabled end
    end
    config.revision = config.revision + 1
end
function P.Reconcile(config, inventory)
    local changed = false
    for _, profileName in ipairs(A.profiles) do
        local profile = config.profiles[profileName]
        for _, name in ipairs(inventory.order) do
            local node = inventory.byName[name]
            if not node.library and profile.addons[name] == nil then
                profile.addons[name] = node.enabled
                changed = true
            end
        end
    end
    if changed then config.revision = config.revision + 1 end
    return changed
end
function P.Duplicate(config, source, destination)
    assert(config.profiles[source] and config.profiles[destination], "Unknown profile")
    if source == destination then return end
    config.profiles[destination] = A.Copy(config.profiles[source])
    config.revision = config.revision + 1
end
function P.Set(config, profileName, addonName, enabled)
    assert(type(enabled) == "boolean", "Invalid value")
    config.profiles[profileName].addons[addonName] = enabled
    config.revision = config.revision + 1
end
function P.Reset(config, inventory)
    return P.New(inventory), A.Copy(config)
end
