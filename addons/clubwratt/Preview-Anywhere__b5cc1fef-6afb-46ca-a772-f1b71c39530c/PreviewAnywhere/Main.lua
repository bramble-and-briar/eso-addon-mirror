-- Main.lua: slash commands and load sequence.
local PA = PreviewAnywhere

local function Help()
    PA.Chat("/pva on | off (toggle the addon) | invframe (inventory hold-Square preview beside the tooltip, or game default) | vault on|off|sub|everywhere (Furnishing Vault category headers)")
end

-- Registered at file scope so "/pva" answers even if Initialize never runs.
local function HandleCommand(args)
    local command, rest = string.match(args or "", "^%s*(%S*)%s*(.-)%s*$")
    command = string.lower(command or "")

    if command == "" or command == "help" then
        Help()
    elseif command == "on" or command == "off" then
        PA.state.savedVars.enabled = command == "on"
        PA.Chat(PA.Fmt("preview actions %s", command == "on" and "enabled" or "disabled"))
        PA.SafeCall("InventoryFraming.Apply", PA.InventoryFraming.Apply)
    elseif command == "vault" then
        PA.VaultCategories.Command(rest)
    elseif command == "invframe" then
        PA.state.savedVars.inventoryFraming = PA.state.savedVars.inventoryFraming == false
        PA.Chat(PA.Fmt("inventory preview framing: %s", PA.state.savedVars.inventoryFraming and "vendor style (beside the tooltip)" or "game default"))
        PA.SafeCall("InventoryFraming.Apply", PA.InventoryFraming.Apply)
    else
        PA.Chat(PA.Fmt("unknown command '%s'", command))
        Help()
    end
end

SLASH_COMMANDS["/pva"] = HandleCommand
SLASH_COMMANDS["/previewanywhere"] = HandleCommand
-- Kept from the standalone Vault Categories addon: /vcat <args> = /pva vault <args>.
SLASH_COMMANDS["/vcat"] = function(args) PA.VaultCategories.Command(args) end

local function Initialize()
    local d = PA.diagnostics
    if d.initialized then
        return
    end
    d.initialized = true

    local okSV, savedVars = pcall(ZO_SavedVars.NewAccountWide, ZO_SavedVars, PA.savedVarsName, PA.savedVarsVersion, nil, PA.state.savedVars)
    if okSV then
        PA.state.savedVars = savedVars
    else
        table.insert(d.initErrors, "savedVars: " .. tostring(savedVars))
    end

    if not (rawget(_G, "ITEM_PREVIEW_GAMEPAD") and rawget(_G, "ITEM_PREVIEW_LIST_HELPER_GAMEPAD")) then
        table.insert(d.initErrors, "gamepad item preview system not available")
        return
    end

    local function Init(label, fn)
        local ok, err = pcall(fn)
        if not ok then
            table.insert(d.initErrors, label .. ": " .. tostring(err))
        end
        return ok
    end
    Init("LinkPreview", PA.LinkPreview.Initialize)
    Init("SlotPreview", PA.SlotPreview.Initialize)
    Init("Hover", PA.Hover.Initialize)
    Init("InventoryFraming", PA.InventoryFraming.Initialize)
    Init("VaultCategories", PA.VaultCategories.Initialize)

    -- A broken install should be visible.
    if #d.initErrors > 0 then
        PA.Chat(PA.Fmt("v%s loaded with %d init error(s)", PA.version, #d.initErrors))
    end
end

EVENT_MANAGER:RegisterForEvent(PA.name .. "_Loaded", EVENT_ADD_ON_LOADED, function(_event, addonName)
    if addonName == PA.name then
        EVENT_MANAGER:UnregisterForEvent(PA.name .. "_Loaded", EVENT_ADD_ON_LOADED)
        Initialize()
    end
end)

-- Fallback in case EVENT_ADD_ON_LOADED never carries our manifest name on this platform.
EVENT_MANAGER:RegisterForEvent(PA.name .. "_Activated", EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(PA.name .. "_Activated", EVENT_PLAYER_ACTIVATED)
    if not PA.diagnostics.initialized then
        Initialize()
    end
end)
