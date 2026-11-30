local A = AddOnAddOff
local R = {}
A.Resolver = R
function R.Resolve(inventory, profile)
    local nodes, wanted, reasons, errors = inventory.byName, {}, {}, {}
    local marks, order = {}, {}
    local function requireNode(name, consumer)
        if consumer then
            reasons[name] = reasons[name] or {}
            reasons[name][consumer] = true
        end
        wanted[name] = true
        if marks[name] == 2 then return end
        if marks[name] == 1 then
            errors[#errors + 1] = { kind = "cycle", name = name, consumer = consumer }
            return
        end
        marks[name] = 1
        for _, dep in ipairs(nodes[name].dependencies) do
            if dep.exists == false or not nodes[dep.name] then
                errors[#errors + 1] = { kind = "missing", name = dep.name, consumer = name }
            else
                if (dep.minimum or 0) > (dep.version or 0) then
                    errors[#errors + 1] = { kind = "version", name = dep.name, consumer = name }
                end
                requireNode(dep.name, name)
            end
        end
        marks[name] = 2
        order[#order + 1] = name
    end
    for _, name in ipairs(inventory.order) do
        local node = nodes[name]
        if name == A.name or (profile[name] == true and not node.library) then
            requireNode(name)
        elseif node.library and node.enabled then
            wanted[name] = true
        end
    end
    local enabled = {}
    for _, name in ipairs(inventory.order) do enabled[name] = wanted[name] == true end
    return { enabled = enabled, enableOrder = order, reasons = reasons, errors = errors }
end
