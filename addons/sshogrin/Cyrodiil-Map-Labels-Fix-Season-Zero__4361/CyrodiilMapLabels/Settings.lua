CyrodiilMapLabelsAddon = CyrodiilMapLabelsAddon or {}
local addon = CyrodiilMapLabelsAddon

local _G = _G
local GetString = GetString
local LibAddonMenu2 = LibAddonMenu2
local pairs = pairs
local table_insert = table.insert
local table_sort = table.sort

-- Dynamically generate the alphabetized choices array cleanly outside the table
local fontChoicesList = {}
if addon.Fonts then
    for displayName in pairs(addon.Fonts) do
        table_insert(fontChoicesList, displayName)
    end
    table_sort(fontChoicesList)
else
    fontChoicesList = {"Standard Bold"}
end

function addon.CreateSettingsMenu()
    local lam = LibAddonMenu2
    if not lam then return end
    local db = addon.db
    local defaults = addon.Defaults

    local prefix = "SI_CYRODIILMAPLABELS_"

    local panelData = {
        type = "panel",
        name = "CyrodiilMapLabels",
        displayName = GetString(_G[prefix .. "title"]),
        author = "Neurowise & |c2046e5sshogrin|r",
        version = addon.version,
        registerForRefresh = true,
    }

    local optionsData = {
        [1] = {
            type = "dropdown",
            name = GetString(_G[prefix .. "nameDropdown"]),
            tooltip = GetString(_G[prefix .. "descDropdown"]),
            choices = {GetString(_G[prefix .. "choiceLong"]), GetString(_G[prefix .. "choiceShort"])},
            getFunc = function() 
                if db.datasetChoice == "Short Names" then return GetString(_G[prefix .. "choiceShort"]) end
                return GetString(_G[prefix .. "choiceLong"])
            end,
            setFunc = function(value) 
                if value == GetString(_G[prefix .. "choiceShort"]) then db.datasetChoice = "Short Names" else db.datasetChoice = "Long Names" end
                addon.UpdateLabels() 
            end,
            default = function()
                if defaults.datasetChoice == "Short Names" then return GetString(_G[prefix .. "choiceShort"]) end
                return GetString(_G[prefix .. "choiceLong"])
            end,
        },
        [2] = {
            type = "checkbox",
            name = GetString(_G[prefix .. "nameCheckbox"]),
            tooltip = GetString(_G[prefix .. "descCheckbox"]),
            getFunc = function() if db.useAllianceColors == nil then return true end return db.useAllianceColors end,
            setFunc = function(value) db.useAllianceColors = value addon.UpdateLabels() end,
            default = defaults.useAllianceColors,
        },
                [3] = {
            type = "colorpicker",
            name = GetString(_G[prefix .. "nameColor"]),
            tooltip = GetString(_G[prefix .. "descColor"]),
            getFunc = function() return db.fallbackR, db.fallbackG, db.fallbackB end,
            setFunc = function(r, g, b) db.fallbackR, db.fallbackG, db.fallbackB = r, g, b addon.UpdateLabels() end,
            default = { r = defaults.fallbackR, g = defaults.fallbackG, b = defaults.fallbackB },
        },
        [4] = {
            type = "slider",
            name = GetString(_G[prefix .. "nameSlider"]),
            tooltip = GetString(_G[prefix .. "descSlider"]),
            min = 0.5, max = 2.0, step = 0.1, decimals = 1,
            getFunc = function() return db.fontScale or defaults.fontScale end,
            setFunc = function(value) db.fontScale = value addon.UpdateLabels() end,
            default = defaults.fontScale,
        },
        [5] = {
            type = "dropdown",
            name = "Font Style",
            tooltip = "Choose the text style used for map labels.",
            choices = fontChoicesList,
            getFunc = function() 
                if addon.Fonts then
                    for displayName, internalName in pairs(addon.Fonts) do
                        if internalName == (db.fontStyle or defaults.fontStyle) then
                            return displayName
                        end
                    end
                end
                return "Standard Sans-Serif (BOLD)"
            end,
            setFunc = function(value) 
                if addon.Fonts then
                    db.fontStyle = addon.Fonts[value] or "EsoUI/Common/Fonts/Univers67.slug|14|soft-shadow-thick"
                else
                    db.fontStyle = "EsoUI/Common/Fonts/Univers67.slug|14|soft-shadow-thick"
                end
                addon.UpdateLabels() 
            end,
            default = "Standard Sans-Serif (BOLD)",
        },
    }

    lam:RegisterAddonPanel("CyrodiilMapLabelsOptionsPanel", panelData)
    lam:RegisterOptionControls("CyrodiilMapLabelsOptionsPanel", optionsData)
end
