BoundArmamentsTracker.Settings = {}

local Settings = BoundArmamentsTracker.Settings

function Settings:Initialize()
    self.savedVars = ZO_SavedVars:NewAccountWide(
        "BAT_SavedVariables",
        1,
        nil,
        {
            showInactive = true,
            shardScale = 1.0
        }
    )

    local panelData = {
        type = "panel",
        name = "Bound Armaments Tracker",
        displayName = "Bound Armaments Tracker",
        author = "owliqx",
        version = BoundArmamentsTracker.version,
        registerForRefresh = true,
        registerForDefaults = true
    }

    local panel = LibAddonMenu2:RegisterAddonPanel(
        "BAT_SettingsPanel",
        panelData
    )

    local options = {
        {
            type = "checkbox",
            name = "Inaktive Kristalle anzeigen",
            tooltip = "Zeigt auch Kristalle an, für die noch kein Bound Armaments Stack vorhanden ist.",
            getFunc = function()
                return self.savedVars.showInactive
            end,
            setFunc = function(value)
                self.savedVars.showInactive = value

                BoundArmamentsTracker:UpdateShards(
                    BoundArmamentsTracker.StackTracker.currentStacks
                )
            end,
            default = true
        },
        {
            type = "slider",
            name = "Kristallgröße",
            tooltip = "Legt die Größe der Kristalle und des Glow-Effekts fest.",
            min = 50,
            max = 200,
            step = 10,
            getFunc = function()
                return self.savedVars.shardScale * 100
            end,
            setFunc = function(value)
                self.savedVars.shardScale = value / 100

                BoundArmamentsTracker:UpdateShardSize()
            end,
            default = 100
        }
    }

    LibAddonMenu2:RegisterOptionControls(
        "BAT_SettingsPanel",
        options
    )
end
