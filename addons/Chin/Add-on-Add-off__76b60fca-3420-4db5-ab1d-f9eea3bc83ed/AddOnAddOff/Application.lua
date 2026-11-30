local A = AddOnAddOff
local W = {}
A.Application = W
function W.Apply(manager, inventory, plan)
    if not inventory.byName[A.name] or not plan.enabled[A.name] then return nil, "Manager protection failed" end
    if not manager or type(manager.SetAddOnEnabled) ~= "function" then return nil, "Enablement API unavailable" end
    if manager.AreAddOnsEnabled then
        local ok, global = pcall(manager.AreAddOnsEnabled, manager)
        if not ok or not global then return nil, "Global add-ons disabled" end
    end
    local before = A.Copy(inventory.enabled)
    local function set(name, enabled)
        if inventory.enabled[name] == enabled then return end
        manager:SetAddOnEnabled(inventory.byName[name].index, enabled)
    end
    local ok, failure = pcall(function()
        for _, name in ipairs(plan.enableOrder) do set(name, true) end
        for _, name in ipairs(inventory.order) do
            if not plan.enabled[name] then set(name, false) end
        end
        local actual, reason = A.Discovery.Read(manager)
        assert(actual, reason)
        assert(A.SameSet(actual.enabled, plan.enabled), "Enablement readback mismatch")
    end)
    if ok then return true end
    pcall(function()
        for _, name in ipairs(inventory.order) do
            if before[name] then manager:SetAddOnEnabled(inventory.byName[name].index, true) end
        end
        for _, name in ipairs(inventory.order) do
            if not before[name] then manager:SetAddOnEnabled(inventory.byName[name].index, false) end
        end
    end)
    return nil, tostring(failure)
end
