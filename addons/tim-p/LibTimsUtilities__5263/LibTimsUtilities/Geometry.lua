local lib = LibTimsUtilities
lib.Geometry = {}

local function ValidateRectangle(rect)
    assert(type(rect) == "table"
        and type(rect.x) == "number" and type(rect.y) == "number"
        and type(rect.width) == "number" and type(rect.height) == "number",
        "Expected a rectangle with numeric x, y, width and height")
end

function lib.Geometry.Intersects(a, b, padding)
    ValidateRectangle(a)
    ValidateRectangle(b)
    assert(type(padding) == "number", "Expected numeric padding")
    return a.x < b.x + b.width + padding and a.x + a.width + padding > b.x
        and a.y < b.y + b.height + padding and a.y + a.height + padding > b.y
end

function lib.Geometry.Clamp(value, size, maximum)
    assert(type(value) == "number" and type(size) == "number" and type(maximum) == "number",
        "Expected numeric value, size and maximum")
    return math.max(0, math.min(value, math.max(0, maximum - size)))
end

-- Works out where a dropped panel should land, and returns its x and y. If nothing fits, it stays where it was dropped.
-- A panel that covers others moves clear of them, however far that is. Otherwise it snaps next to another panel, or
-- in line with it, within the distance.
--   panels                     the rectangles of the other panels, without the dropped one
--   keepFree                   rectangles that the panel may not land on, also without the dropped one
--   screenWidth, screenHeight  the size of the screen
--   distance                   how far the panel may snap
--   gap                        the space to leave between two panels; keep it above 0, as rounding can make panels
--                              overlap without a gap, and then the panel doesn't snap
function lib.Geometry.SnapPanel(dropped, options)
    ValidateRectangle(dropped)
    assert(type(options) == "table" and type(options.panels) == "table" and type(options.keepFree) == "table",
        "Expected the other panels and the areas to keep free")
    local screenWidth, screenHeight = options.screenWidth, options.screenHeight
    local snapDistance, gap = options.distance, options.gap
    assert(type(screenWidth) == "number" and type(screenHeight) == "number", "Expected the size of the screen")
    assert(type(snapDistance) == "number" and type(gap) == "number", "Expected a numeric distance and gap")
    for _, area in ipairs(options.keepFree) do ValidateRectangle(area) end

    local covered = {}
    for _, panel in ipairs(options.panels) do
        if lib.Geometry.Intersects(dropped, panel, 0) then covered[#covered + 1] = panel end
    end
    local isCovering = #covered > 0

    local bestX, bestY, bestPriority, bestDistance = dropped.x, dropped.y, 0, math.huge
    -- A higher priority wins, and then the shorter way.
    local function Consider(dx, dy, priority)
        local distance = dx * dx + dy * dy
        if (distance == 0 and priority == 1)
            or (not isCovering and distance > snapDistance ^ 2) or priority < bestPriority
            or (priority == bestPriority and distance >= bestDistance) then return end
        local candidate = { x = dropped.x + dx, y = dropped.y + dy, width = dropped.width, height = dropped.height }
        if candidate.x < 0 or candidate.y < 0 or candidate.x + candidate.width > screenWidth
            or candidate.y + candidate.height > screenHeight then return end
        for _, rectangles in ipairs({ options.keepFree, options.panels }) do
            for _, rect in ipairs(rectangles) do
                if lib.Geometry.Intersects(candidate, rect, 0) then return end
            end
        end
        bestX, bestY, bestPriority, bestDistance = candidate.x, candidate.y, priority, distance
    end

    for _, panel in ipairs(isCovering and covered or options.panels) do
        local right, bottom = panel.x + panel.width, panel.y + panel.height
        local besideX = { panel.x - gap - dropped.width - dropped.x, right + gap - dropped.x }
        local besideY = { panel.y - gap - dropped.height - dropped.y, bottom + gap - dropped.y }
        if isCovering then
            -- The shortest way clear, without lining up the other direction.
            for _, dx in ipairs(besideX) do Consider(dx, 0, 1) end
            for _, dy in ipairs(besideY) do Consider(0, dy, 1) end
        else
            local alignX = { panel.x - dropped.x, right - dropped.x - dropped.width }
            local alignY = { panel.y - dropped.y, bottom - dropped.y - dropped.height }
            local gapX = math.max(panel.x - dropped.x - dropped.width, dropped.x - right, 0)
            local gapY = math.max(panel.y - dropped.y - dropped.height, dropped.y - bottom, 0)
            if gapY <= snapDistance then
                for _, dx in ipairs(alignX) do Consider(dx, 0, 1) end
            end
            if gapX <= snapDistance then
                for _, dy in ipairs(alignY) do Consider(0, dy, 1) end
            end
            for _, dx in ipairs(besideX) do
                if gapY == 0 then Consider(dx, 0, 2) end
                for _, dy in ipairs(alignY) do Consider(dx, dy, 3) end
            end
            for _, dy in ipairs(besideY) do
                if gapX == 0 then Consider(0, dy, 2) end
                for _, dx in ipairs(alignX) do Consider(dx, dy, 3) end
            end
        end
    end
    return bestX, bestY
end
