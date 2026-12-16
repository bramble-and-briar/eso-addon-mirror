--[[
  Tamriel Splits — entry in Settings > Addons (only if LibAddonMenu is installed).
  All real settings live in the custom settings window (SettingsWindow.lua).
]]

local TS = TamrielSplits

function TS.Settings_Create()
    local LAM = LibAddonMenu2
    if not LAM then return end
    LAM:RegisterAddonPanel("TamrielSplitsOptions", {
        type = "panel",
        name = "Tamriel Splits",
        displayName = "|c7FD4FFTamriel|r Splits",
        author = "Sazane",
        version = TS.version,
    })
    LAM:RegisterOptionControls("TamrielSplitsOptions", {
        { type = "description", text = "Tamriel Splits has its own settings window. You can also open it with the gear button on the timer." },
        { type = "button", name = "Open settings", func = function() TS.OpenSettings() end },
    })
end
