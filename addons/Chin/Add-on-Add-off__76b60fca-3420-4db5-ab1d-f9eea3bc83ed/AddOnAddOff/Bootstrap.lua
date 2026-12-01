local A = AddOnAddOff
local function Loaded(_, name)
    if name ~= A.name then return end
    EVENT_MANAGER:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
    local inventory = A.Discovery.Read(GetAddOnManager and GetAddOnManager())
    if not inventory then
        A.Diagnostics.Notify("Add-on, Add-off unavailable")
        return
    end
    A.inventory = inventory
    local ok, store = pcall(A.Persistence.Open, inventory)
    if not ok then
        A.Diagnostics.Notify("Add-on, Add-off: settings unavailable")
        return
    end
    A.store = store
    A.Profiles.Reconcile(store:Config(), inventory)
    A.Controller.Init()
    A.UI.Init()
    local shown, problem = pcall(A.Notice.Init)
    if not shown then A.Diagnostics.Notify("Add-on, Add-off: notice failed: " .. tostring(problem)) end
end
EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, Loaded)
