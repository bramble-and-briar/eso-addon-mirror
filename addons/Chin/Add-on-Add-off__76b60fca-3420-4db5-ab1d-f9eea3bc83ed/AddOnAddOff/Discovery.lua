local A = AddOnAddOff
local D = {}
A.Discovery = D
function D.Read(manager)
    if not manager then return nil, "Add-on manager unavailable" end
    local ok, inventory = pcall(function()
        local result = { byName = {}, order = {}, enabled = {} }
        local count = manager:GetNumAddOns()
        assert(type(count) == "number" and count >= 0, "Invalid add-on count")
        for index = 1, count do
            local name, title, author, description, enabled, state, outdated, library = manager:GetAddOnInfo(index)
            assert(type(name) == "string" and name ~= "", "Invalid add-on identity")
            assert(not result.byName[name], "Duplicate add-on identity")
            local node = { name = name, title = title or name, author = author, description = description,
                index = index, enabled = enabled == true, state = state, outdated = outdated,
                library = library == true, dependencies = {} }
            result.byName[name] = node
            result.order[#result.order + 1] = name
            result.enabled[name] = node.enabled
            for depIndex = 1, manager:GetAddOnNumDependencies(index) do
                local depName, exists, active, minimum, version = manager:GetAddOnDependencyInfo(index, depIndex)
                assert(type(depName) == "string" and depName ~= "", "Invalid dependency identity")
                node.dependencies[#node.dependencies + 1] = { name = depName, exists = exists == true,
                    active = active == true, minimum = minimum or 0, version = version or 0 }
            end
        end
        local signature = {}
        for _, name in ipairs(result.order) do
            local node = result.byName[name]
            signature[#signature + 1] = string.format("%d:%s:%s:%s:%s", #name, name, tostring(node.enabled), tostring(node.state), tostring(node.library))
            for _, dependency in ipairs(node.dependencies) do
                signature[#signature + 1] = string.format("%d:%s:%s:%d:%d", #dependency.name, dependency.name,
                    tostring(dependency.exists), dependency.minimum, dependency.version)
            end
        end
        result.signature = table.concat(signature, "|")
        return result
    end)
    if not ok then return nil, tostring(inventory) end
    return inventory
end
