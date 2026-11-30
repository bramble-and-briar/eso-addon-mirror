local A = AddOnAddOff
local M = {}
A.Metrics = M
function M.Running()
    local count, total = 0, 0
    for _, name in ipairs(A.inventory and A.inventory.order or {}) do
        local node = A.inventory.byName[name]
        if not node.library then
            total = total + 1
            local loaded = ADDON_STATE_ENABLED and node.state == ADDON_STATE_ENABLED or (not ADDON_STATE_ENABLED and node.enabled)
            if loaded then count = count + 1 end
        end
    end
    return count, total
end
function M.Line()
    return string.format("Add-ons on: %d of %d", M.Running())
end
