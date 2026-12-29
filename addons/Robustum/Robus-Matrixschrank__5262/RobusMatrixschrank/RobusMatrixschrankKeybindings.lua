local RMS = RobusMatrixschrank
local function English()
    return type(GetCVar) == "function" and GetCVar("language.2") ~= "de"
end
for index = 1, 9 do
    ZO_CreateStringId("SI_BINDING_NAME_RMS_APPLY_SETUP_" .. index,
        English() and ("Apply setup " .. index) or ("Setup " .. index .. " anwenden"))
end
local function Notify(de, en)
    local message = English() and en or de
    if type(d) == "function" then d("|cFFD700[Robus´Matrixschrank]|r |cFF5555" .. message .. "|r") end
end
function RMS.ApplyBoundSetup(index)
    if not RMS.savedVariables or type(index) ~= "number" or index < 1 or index > 9 or index % 1 ~= 0 then return false end
    if not RMS.IsGeneralSelected() and RMS.IsAutomationEnabled() then
        Notify("Raid-Automatik aktiv: Setup-Taste gesperrt.", "Trial automation active: setup key disabled.")
        return false
    end
    if not RMS.CanApplySetup(index) then
        Notify("Setup fehlt oder ist leer.", "Setup missing or empty.")
        return false
    end
    return RMS.ApplyCompleteSetup(index)
end

-- Keep the engine category short; color only the Lua UI data.
local function ColorSetupCategory(manager)
    if not manager or type(manager.GetKeybindData) ~= "function" then return end
    local layers = manager:GetKeybindData()
    if type(layers) ~= "table" then return end
    for _, layer in ipairs(layers) do
        for _, category in ipairs(layer.categories or {}) do
            for _, action in ipairs(category.actions or {}) do
            if action.actionName == "RMS_TOGGLE_WINDOW" then
                category.categoryName = "|c66CCFFR|r|cFFFFFFo|r|c66CCFFb|r|cFFFFFFu|r´|c66CCFFs|r |cFFFFFFM|r|c66CCFFa|r|cFFFFFFt|r|c66CCFFr|r|cFFFFFFi|r|c66CCFFx|r|cFFFFFFs|r|c66CCFFc|r|cFFFFFFh|r|c66CCFFr|r|cFFFFFFa|r|c66CCFFn|r|cFFFFFFk|r"
                break
            end
            end
        end
    end
end
local manager = KEYBINDINGS_MANAGER
if manager and type(manager.GetKeybindData) == "function" and type(manager.InitializeKeybindData) == "function" and type(SecurePostHook) == "function" then
    SecurePostHook(manager, "InitializeKeybindData", ColorSetupCategory)
    ColorSetupCategory(manager)
end
