-- Keep the ESO saved-variable version at 1 so existing characters retain settings.
CombatCueSettingsMigration = {}
function CombatCueSettingsMigration.Apply(saved)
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
    if type(saved.customWeights) ~= "table" then saved.customWeights = {} end
    for key, value in pairs(CombatCueRules.customDefaults) do
        if saved.customWeights[key] == nil then saved.customWeights[key] = value end
    end
    if version < 5 then saved.schemaVersion = 5 end
    if type(saved.encounterArmor) ~= "table" then saved.encounterArmor = {} end
    if version < 6 then saved.schemaVersion = 6 end
    return saved
end
