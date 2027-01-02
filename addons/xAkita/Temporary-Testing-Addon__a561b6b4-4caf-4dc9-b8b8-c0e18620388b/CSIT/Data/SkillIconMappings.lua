-- Central registry for morph-based skill icon mappings.
-- Individual skill-line files register their entries after this file loads.

CSIT = CSIT or {}
CSIT.SkillIconMappings = CSIT.SkillIconMappings or {}

function CSIT.SkillIconMappings.Register(mappings)
    if type(mappings) ~= "table" then
        return false
    end

    for _, mapping in ipairs(mappings) do
        if type(mapping) == "table" then
            table.insert(CSIT.SkillIconMappings, mapping)
        end
    end

    return true
end
