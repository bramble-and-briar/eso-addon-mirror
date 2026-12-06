-- ShoppingListMain.lua: loading. Last in the manifest, so every part is defined before it runs.
local SL = ShoppingList

local defaults = {
    worlds = {},          -- the lists, one book per megaserver (ShoppingListStore.lua)
    autoSearch = false,   -- start Search List by itself when a guild trader opens (off: the player asks)
    debugLog = false,     -- write lines to LibConsoleLogger's buffer (off: that buffer is shared by every add-on)
}

-- Each part is set up in its own protected call, so one that fails leaves the others working.
local PARTS = { "Search", "Trader", "Screen", "Settings" }

local function OnLoaded(_event, addonName)
    if addonName ~= SL.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(SL.name, EVENT_ADD_ON_LOADED)
    -- Account-wide: the lists belong to the player, not to one character. The megaserver split
    -- is inside (Store.Book), so one saved table serves NA and EU.
    SL.state.savedVars = ZO_SavedVars:NewAccountWide(SL.savedVarsName, SL.savedVarsVersion, nil, defaults)
    for _, name in ipairs(PARTS) do
        local part = SL[name]
        if part and part.Initialize then
            SL.SafeCall(name .. ".Initialize", part.Initialize)
        end
    end
    SL.Log("loaded %s: %d list(s) on %s", SL.version, #SL.Store.Book().lists, tostring(GetWorldName()))
end

EVENT_MANAGER:RegisterForEvent(SL.name, EVENT_ADD_ON_LOADED, OnLoaded)
