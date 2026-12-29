-- What LibFury does once at add-on loaded and once when you arrive in the world.

local L = LibFury
local Inner = L.inner

-- Once you are in the world: /fury (only when free and there are two or more Fury addons), and
-- the alert stack's place in Move my windows when an addon has alerted before.
local function OneProductReady()
    EVENT_MANAGER:UnregisterForEvent("LibFury_OneProduct", EVENT_PLAYER_ACTIVATED)
    if SLASH_COMMANDS["/fury"] == nil and not L:Host() and #L.all >= 2 then
        SLASH_COMMANDS["/fury"] = Inner.FurySlash
    end
    if L.sv and L.sv.alertSeen then L:AddMover(Inner.ALERT_ID, Inner.AlertMove) end
end

-- Settings saved under an addon's old name move to its new name once. LibFury moves its own (theme and
-- one-window choices); Fury's Command Center calls LibFury:MoveRenamed for the addons it hides. Old
-- name = new name.
L.RENAMED = { ["Fury's Inventory Ledger"] = "Fury's Inventory Toolset", ["Fury's Character Tracker"] = "Fury's Character Toolset" }

function L:MoveRenamed(tbl)
    if type(tbl) ~= "table" then return end
    for old, new in pairs(L.RENAMED) do
        if tbl[old] ~= nil then
            if tbl[new] == nil then tbl[new] = tbl[old] end
            tbl[old] = nil
        end
    end
end

local function OnLoaded(_, name)
    if name ~= "LibFury" then return end
    EVENT_MANAGER:UnregisterForEvent("LibFury", EVENT_ADD_ON_LOADED)
    -- Slash commands are set here, at add-on loaded, not at file level.
    SLASH_COMMANDS["/furystealth"] = function() L:ToggleStealth() end
    -- F names for every slash command. The f name is only set when no other addon has it; the old name
    -- keeps working.
    if SLASH_COMMANDS["/fstealth"] == nil then
        SLASH_COMMANDS["/fstealth"] = SLASH_COMMANDS["/furystealth"]
    end
    SLASH_COMMANDS["/furycheck"] = Inner.CheckSlash   -- the self-test of the whole set
    if SLASH_COMMANDS["/fcheck"] == nil then SLASH_COMMANDS["/fcheck"] = Inner.CheckSlash end
    -- nil only on a first install (no saved file yet); read here, after the add-on loaded
    if LibFury_Saved == nil then LibFury_Saved = {} end
    L.sv = LibFury_Saved
    L.PrebuildTrim()
    L.PrebuildListen()
    EVENT_MANAGER:RegisterForEvent("LibFury_Click", EVENT_GLOBAL_MOUSE_DOWN, function() L.clickedAt = GetFrameTimeMilliseconds() end)
    if L.sv.look then L:MoveRenamed(L.sv.look.per) end
    if L.sv.windows then L:MoveRenamed(L.sv.windows.per) end
    Inner.StealthReady()
    EVENT_MANAGER:RegisterForEvent("LibFury_KeysPage", EVENT_PLAYER_ACTIVATED, Inner.AddKeysPage)
    EVENT_MANAGER:RegisterForEvent("LibFury_OneProduct", EVENT_PLAYER_ACTIVATED, OneProductReady)
end
EVENT_MANAGER:RegisterForEvent("LibFury", EVENT_ADD_ON_LOADED, OnLoaded)
