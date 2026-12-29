CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Keep the ESO saved-variable version at 1 so existing characters retain settings.
CombatCue.SettingsMigration = {}
function CombatCue.SettingsMigration.Apply(saved)
    local version = tonumber(saved.schemaVersion) or 2
    if version < 3 then
        saved.models = saved.models or {}
        saved.stabilityPercent = saved.stabilityPercent or 1.5
        saved.procConfidence = saved.procConfidence or 0.8
        saved.schemaVersion = 3
    end
    if version < 4 then
        if (saved.weavePercent or 80) ~= 80 or (saved.inputDelay or 0.1) ~= 0.1 then
            saved.weaveProfile = "custom"
        else
            saved.weaveProfile = saved.weaveProfile or "auto"
        end
        saved.schemaVersion = 4
    end
    -- Older or manually edited SavedVariables can contain scalar values where
    -- the advisor expects maps. Keep every valid table and its contents.
    for _, key in ipairs({ "models", "overrides", "priorities", "durations", "refresh",
        "thresholds", "effectIds", "healthGates", "targetModes", "windows",
        "windowThresholds", "validationArchives", "customWeights", "encounterArmor" }) do
        if type(saved[key]) ~= "table" then saved[key] = {} end
    end
    for key, value in pairs(CombatCue.Rules.customDefaults) do
        if saved.customWeights[key] == nil then saved.customWeights[key] = value end
    end
    if version < 5 then saved.schemaVersion = 5 end
    if version < 6 then saved.schemaVersion = 6 end
    return saved
end
