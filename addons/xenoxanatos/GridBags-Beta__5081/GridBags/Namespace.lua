GridBags = {}
local G = GridBags

-- ESO filters each registration before dispatching to Lua. Use one name per bag.
function G.RegisterBagEvent(namespace, event, callback, ...)
    for index = 1, select("#", ...) do
        local bag = select(index, ...)
        local name = namespace .. ":" .. bag
        EVENT_MANAGER:RegisterForEvent(name, event, callback)
        EVENT_MANAGER:AddFilterForEvent(name, event, REGISTER_FILTER_BAG_ID, bag)
    end
end
