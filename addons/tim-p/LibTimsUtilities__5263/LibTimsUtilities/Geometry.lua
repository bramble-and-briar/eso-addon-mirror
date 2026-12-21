local lib = LibTimsUtilities

local function ValidateRectangle(rect)
    assert(type(rect) == "table"
        and type(rect.x) == "number" and type(rect.y) == "number"
        and type(rect.width) == "number" and type(rect.height) == "number",
        "Expected a rectangle with numeric x, y, width and height")
end

function lib.Intersects(a, b, padding)
    ValidateRectangle(a)
    ValidateRectangle(b)
    assert(type(padding) == "number", "Expected numeric padding")
    return a.x < b.x + b.width + padding and a.x + a.width + padding > b.x
        and a.y < b.y + b.height + padding and a.y + a.height + padding > b.y
end

function lib.Clamp(value, size, maximum)
    assert(type(value) == "number" and type(size) == "number" and type(maximum) == "number",
        "Expected numeric value, size and maximum")
    return math.max(0, math.min(value, math.max(0, maximum - size)))
end
