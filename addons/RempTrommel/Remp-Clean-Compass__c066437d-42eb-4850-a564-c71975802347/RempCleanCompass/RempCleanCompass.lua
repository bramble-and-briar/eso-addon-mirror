-- Change only the two built-in compass distance format strings.
-- Do not alter distance calculations, controls, pins, or settings.
local function RemoveUnit(stringId, suffix)
    if type(stringId) ~= "number" then
        return
    end

    local original = GetString(stringId)
    -- Leave unknown formats alone rather than risk losing the value.
    if type(original) == "string" and original:find("<<1>>", 1, true) then
        SafeAddString(stringId, "<<1>>" .. suffix, 1000)
    end
end

if type(GetString) == "function" and type(SafeAddString) == "function" then
    RemoveUnit(SI_COMPASS_PIN_DISTANCE_FORMATTER, "")
    RemoveUnit(SI_COMPASS_PIN_LONG_DISTANCE_FORMATTER, "k")
end
