-- Applies all morph-based custom skill icon redirects from one data source.
CSIT = CSIT or {}
CSIT.TextureRedirects = CSIT.TextureRedirects or {}

local function Debug(message)
    if CSIT.Logger and type(CSIT.Logger.Debug) == "function" then
        CSIT.Logger.Debug(message)
    end
end

local function ApplyRedirect(mapping)
    if type(mapping) ~= "table"
        or type(mapping.name) ~= "string"
        or type(mapping.original) ~= "string"
        or type(mapping.replacement) ~= "string"
        or mapping.original == ""
        or mapping.replacement == "" then
        Debug("Skipped an invalid skill icon mapping.")
        return false
    end

    local success, errorMessage = pcall(RedirectTexture, mapping.original, mapping.replacement)
    if not success then
        Debug("Texture redirect failed for " .. mapping.name .. ": " .. tostring(errorMessage))
        return false
    end

    Debug("Texture redirect submitted for " .. mapping.name .. ": "
        .. mapping.original .. " -> " .. mapping.replacement)
    return true
end

function CSIT.TextureRedirects.Initialize()
    if CSIT.TextureRedirects.initialized then return end
    if type(RedirectTexture) ~= "function" then
        Debug("RedirectTexture is unavailable; custom icon redirects were skipped.")
        return
    end

    CSIT.TextureRedirects.initialized = true
    local total, submitted = 0, 0

    for _, mapping in ipairs(CSIT.SkillIconMappings or {}) do
        total = total + 1
        if ApplyRedirect(mapping) then submitted = submitted + 1 end
    end

    Debug(string.format("Custom skill icon redirects submitted: %d of %d.", submitted, total))
end
