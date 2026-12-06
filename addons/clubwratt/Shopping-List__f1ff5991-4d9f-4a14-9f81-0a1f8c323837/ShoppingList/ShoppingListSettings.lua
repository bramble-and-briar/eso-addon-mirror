-- ShoppingListSettings.lua: the add-on's page in the Add-Ons menu, when LibHarvensAddonSettings is
-- installed (an optional dependency: without it the lists screen holds the one setting that matters).
local SL = ShoppingList
local Settings = {}

function Settings.Initialize()
    local LAS = rawget(_G, "LibHarvensAddonSettings")
    if type(LAS) ~= "table" or type(LAS.AddAddon) ~= "function" then
        SL.Log("settings: LibHarvensAddonSettings not installed; /shoplist opens the lists")
        return
    end
    local panel = LAS:AddAddon(SL.displayName, { allowDefaults = true })
    if not panel then
        return
    end
    local savedVars = SL.state.savedVars
    panel:AddSetting({
        type = LAS.ST_BUTTON,
        label = "Open Shopping List",
        buttonText = "Open",
        tooltip = "The lists: pick the active one, make and delete lists, remove entries.",
        clickHandler = SL.Guard("SettingsOpen", function() SL.Screen.Open() end),
    })
    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Search on opening a trader",
        tooltip = "Search List starts by itself when you open a guild trader with items on the active list. Off: press Search List on the trader's Browse tab.",
        default = false,
        getFunction = function() return savedVars.autoSearch == true end,
        setFunction = function(value) savedVars.autoSearch = value == true end,
    })
    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Debug log",
        tooltip = "Write what each search did to LibConsoleLogger's buffer (/shoplist export sends it). Off unless you are asked for it.",
        default = false,
        getFunction = function() return savedVars.debugLog == true end,
        setFunction = function(value) savedVars.debugLog = value == true end,
    })
end

SL.Settings = Settings
