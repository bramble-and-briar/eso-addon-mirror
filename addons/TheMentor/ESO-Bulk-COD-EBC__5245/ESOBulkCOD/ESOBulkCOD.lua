local EBC = ESOBulkCOD

-- Shared, user-triggered window action for slash and native key binding.
ZO_CreateStringId("SI_BINDING_NAME_ESOBULKCOD_TOGGLE_WINDOW", "Open / Close Dashboard")
function EBC.ToggleWindow()
    local ok, err = EBC.UI.Toggle()
    if not ok then EBC.Print(err) end
    return ok, err
end

local function SlashCommand(raw)
    local cmd = string.lower(tostring(raw or "")):match("^%s*(.-)%s*$")
    if cmd == "" or cmd == "ui" then
        EBC.ToggleWindow()
    elseif cmd == "status" then
        EBC.Status()
    elseif cmd == "debug on" or cmd == "debug off" then
        if not EBC.initialized then
            EBC.Print("Storage unavailable; no settings changed.")
            return
        end
        local enabled = cmd == "debug on"
        if EBC.storage.settings.debug ~= enabled then
            EBC.storage.settings.debug = enabled
            EBC.Record(enabled and "DEBUG_ON" or "DEBUG_OFF")
        end
        EBC.Print("Debug " .. (enabled and "ON" or "OFF"))
    elseif cmd == "inventory scan" or cmd == "inventory list" then
        EBC.Inventory.Command(cmd)
    elseif cmd == "pricing status" or cmd == "pricing list" then
        EBC.Pricing.Command(cmd)
    elseif cmd == "history status" then
        EBC.Transactions.Command()
    elseif cmd == "packages list" then
        EBC.Packages.Command()
    elseif cmd:match("^shipment preview p%d+$") then
        EBC.Shipments.Command(string.upper(cmd:match("p%d+$")))
    else
        EBC.Print(EBC.Text.help)
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= EBC.name then return end
    EVENT_MANAGER:UnregisterForEvent(EBC.name, EVENT_ADD_ON_LOADED)
    if SLASH_COMMANDS["/ebc"] ~= nil then
        EBC.initError = "SLASH_CONFLICT"
        EBC.Print("/ebc already registered; initialization stopped.")
        return
    end
    SLASH_COMMANDS["/ebc"] = SlashCommand
    local root = ESOBulkCOD_Data
    -- Some loaders may expose nil on first installation.
    if root == nil then root = {} end
    local account, world = GetDisplayName(), GetWorldName()
    local scope, err = EBC.OpenStorage(root, account, world)
    if not scope then
        EBC.initError = err
        EBC.Print("Initialization stopped: " .. err)
        return
    end
    ESOBulkCOD_Data = root
    EBC.storage = scope
    EBC.storageAccount, EBC.storageWorld = account, world
    EBC.initialized = true
    EBC.mailEnabled = not EBC.controlledQA and EBC.publicMailEnabled == true
    EBC.Record("INITIALIZED")
    EBC.Print("v" .. EBC.version .. " ready. /ebc status")
end

EVENT_MANAGER:RegisterForEvent(EBC.name, EVENT_ADD_ON_LOADED, OnLoaded)
