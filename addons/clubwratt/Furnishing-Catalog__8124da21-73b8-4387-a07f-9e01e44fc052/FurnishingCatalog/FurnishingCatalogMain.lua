-- FurnishingCatalogMain.lua: slash commands and load sequence.
local FC = FurnishingCatalog

local function Help()
    FC.Chat("/furn (open the catalog; also Furnishing Catalog in the main menu's Add-Ons list) | scan (walk every item id for furnishings and plans the built-in list lacks; uses memory the game holds on to, so it pauses itself before add-on memory runs short and takes several sessions) | reset (back to the built-in list)")
end

-- Registered at file scope so /furn answers even if Initialize never runs.
local function HandleCommand(args)
    local command = string.lower(string.match(args or "", "^%s*(%S*)") or "")
    if command == "" or command == "open" then
        if not FC.Browse then
            FC.Chat("catalog screen module missing (file load failed)")
            return
        end
        FC.SafeCall("Open", FC.Browse.Open)
    elseif command == "scan" then
        if FC.Browse then
            FC.SafeCall("FullScan", FC.Browse.FullScan)
        end
    elseif command == "reset" then
        if FC.Browse then
            FC.SafeCall("Reset", FC.Browse.Reset)
            FC.Chat("saved catalog dropped; the next open starts from the built-in list")
        end
    else
        Help()
    end
end

SLASH_COMMANDS["/furn"] = HandleCommand
SLASH_COMMANDS["/furnishings"] = HandleCommand
SLASH_COMMANDS["/furnishingcatalog"] = HandleCommand

local function Initialize()
    local d = FC.diagnostics
    if d.initialized then
        return
    end
    d.initialized = true

    local okSV, savedVars = pcall(ZO_SavedVars.NewAccountWide, ZO_SavedVars, FC.savedVarsName, FC.savedVarsVersion, nil, FC.state.savedVars)
    if okSV then
        FC.state.savedVars = savedVars
    else
        table.insert(d.initErrors, "savedVars: " .. tostring(savedVars))
    end
    for _, moduleName in ipairs({ "Seed", "ScanUtils", "Scan", "BrowseUtils", "ShoppingUtils", "PlanUtils", "EditorUtils", "Search", "Shopping", "Plans", "ItemActions", "Editor", "Browse", "Settings" }) do
        if not FC[moduleName] then
            table.insert(d.initErrors, "module missing: " .. moduleName)
        end
    end

    if FC.Shopping then
        FC.SafeCall("ShoppingInitialize", FC.Shopping.Initialize)
    end
    if FC.Editor then
        FC.SafeCall("EditorInitialize", FC.Editor.Initialize)
    end
    if FC.Settings then
        FC.SafeCall("SettingsInitialize", FC.Settings.Initialize)
    end
    -- A marker left by the previous UI session: it was torn down while a pass was running.
    local marker = FC.Scan and FC.Scan.TakeInterruptedMarker()
    if marker then
        d.interrupted = marker
        local doing = (marker.kind == "full" and "scanned") or (marker.kind == "tail" and "checked for new furnishings") or "prepared"
        FC.Chat(FC.Fmt("the UI reloaded while the catalog was being %s (at %s).", doing, tostring(marker.position)))
    end
    -- A broken install should be visible.
    if #d.initErrors > 0 then
        FC.Chat(FC.Fmt("v%s loaded with %d init error(s)", FC.version, #d.initErrors))
    end
end

EVENT_MANAGER:RegisterForEvent(FC.name .. "_Loaded", EVENT_ADD_ON_LOADED, function(_event, addonName)
    if addonName == FC.name then
        EVENT_MANAGER:UnregisterForEvent(FC.name .. "_Loaded", EVENT_ADD_ON_LOADED)
        Initialize()
    end
end)

-- Fallback in case EVENT_ADD_ON_LOADED never carries our manifest name on this platform.
EVENT_MANAGER:RegisterForEvent(FC.name .. "_Activated", EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(FC.name .. "_Activated", EVENT_PLAYER_ACTIVATED)
    if not FC.diagnostics.initialized then
        Initialize()
    end
end)

-- Every UI load (log-in or reload): with LibConsoleLogger installed, the tail check goes into its
-- log. Registered after the fallback above, so the saved variables are in place first.
EVENT_MANAGER:RegisterForEvent(FC.name .. "_Tail", EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(FC.name .. "_Tail", EVENT_PLAYER_ACTIVATED)
    if FC.Scan and FC.diagnostics.initialized then
        FC.SafeCall("TailOnLoad", FC.Scan.OnLoad)
    end
end)
