-- Input is validated offline. Slots are dense, one-based and explicitly tagged.
-- Only evaluation results use nil for unknown. Never coerce it to false.
IntelligentESORules = {}
local rules, data = IntelligentESORules, IntelligentESORuleData

local function evaluate(expr, slots, now)
    local op = expr[1]
    if op == "not" then
        local value = evaluate(expr[2], slots, now)
        if value == nil then return nil end
        return not value
    end
    if op == "all" or op == "any" then
        local decisive = op == "any"
        local result = not decisive
        for i = 2, #expr do
            local value = evaluate(expr[i], slots, now)
            if value == decisive then return decisive end
            if value == nil then result = nil end
        end
        return result
    end

    local id = expr[2]
    local slot, domain = slots[id], data.domains[id]
    if not slot or not domain then return nil end
    if slot[1] == "absent" then
        if op == "absent" then return true end
        return nil
    end
    if slot[1] ~= "known" or slot[2] == nil then return nil end
    local value = slot[2]
    if data.enums[domain] and value == 0 then return nil end
    if domain == "ageSeconds" then
        if type(now) ~= "number" or now ~= now or math.abs(now) > 9007199254740991
            or value > now then return nil end
        value = now - value
    end
    if op == "absent" then return false end
    if op == "eq" then return value == expr[3] end
    if op == "range" then return expr[3] <= value and value <= expr[4] end
    if op == "in" then
        for _, member in ipairs(expr[3]) do
            if value == member then return true end
        end
        return false
    end
    return nil
end

rules.evaluate = evaluate

local function passes(layer, slots, now)
    if layer.requires and evaluate(layer.requires, slots, now) ~= true then return false end
    if layer.excludes and evaluate(layer.excludes, slots, now) ~= false then return false end
    return true
end

function rules.eligible(slots, now, meaning, wording)
    return passes(meaning, slots, now) and (not wording or passes(wording, slots, now))
end
