-- ShoppingListSettings.lua: the add-on's page in the Add-Ons menu, when LibHarvensAddonSettings is
-- installed (an optional dependency: without it /shoplist opens the lists).
local SL = ShoppingList
local Settings = {}

function Settings.Initialize()
    local LAS = rawget(_G, "LibHarvensAddonSettings")
    if type(LAS) ~= "table" or type(LAS.AddAddon) ~= "function" then
        return
    end
    local panel = LAS:AddAddon(SL.displayName, { allowDefaults = true })
    if not panel then
        return
    end
    panel:AddSetting({
        type = LAS.ST_BUTTON,
        label = "Open Shopping List",
        buttonText = "Open",
        tooltip = "The lists: pick the active one, make and delete lists, remove entries, put them on the Short List.",
        clickHandler = SL.Guard("SettingsOpen", function() SL.Screen.Open() end),
    })
end

SL.Settings = Settings
