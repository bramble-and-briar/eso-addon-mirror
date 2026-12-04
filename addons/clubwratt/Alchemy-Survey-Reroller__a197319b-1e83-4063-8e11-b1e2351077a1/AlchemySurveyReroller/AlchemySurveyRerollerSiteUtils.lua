-- AlchemySurveyRerollerSiteUtils.lua: geometry of a survey site, and gold in words (no side effects)
local SiteUtils = {}

---@return number metres
function SiteUtils.Dist(ax, az, bx, bz)
    local dx, dz = ax - bx, az - bz
    return math.sqrt(dx * dx + dz * dz)
end

---The node with the most nodes within `radius` of it (itself counted), and their centre.
---@param nodes table<any, { x: number, z: number }>
---@param radius number
---@param skip fun(node: table): boolean|nil a node it returns true for is no centre of a group
---@return integer n, number|nil cx, number|nil cz
function SiteUtils.DensestGroup(nodes, radius, skip)
    local r2 = radius * radius
    local best, bx, bz = 0, nil, nil
    for _, a in pairs(nodes) do
        if not (skip and skip(a)) then
            local n, sx, sz = 0, 0, 0
            for _, b in pairs(nodes) do
                local dx, dz = a.x - b.x, a.z - b.z
                if dx * dx + dz * dz <= r2 then n, sx, sz = n + 1, sx + b.x, sz + b.z end
            end
            if n > best then best, bx, bz = n, sx / n, sz / n end
        end
    end
    return best, bx, bz
end

---How far the farthest of the nodes `want` picks lies from (cx, cz), among those within `within` of it.
---@param nodes table<any, { x: number, z: number }>
---@param want fun(node: table): boolean
---@return number metres 0 when there is none
function SiteUtils.Spread(nodes, cx, cz, within, want)
    local far2, w2 = 0, within * within
    for _, node in pairs(nodes) do
        if want(node) then
            local dx, dz = node.x - cx, node.z - cz
            local d2 = dx * dx + dz * dz
            if d2 <= w2 and d2 > far2 then far2 = d2 end
        end
    end
    return math.sqrt(far2)
end

---Gold in few characters: 870, 9.4k, 31k, 1.25m.
---@param v number
---@return string
function SiteUtils.Gold(v)
    v = math.floor(v + 0.5)
    if v < 1000 then return tostring(v) end
    if v < 9950 then return string.format("%.1fk", v / 1000) end
    if v < 999500 then return string.format("%dk", math.floor(v / 1000 + 0.5)) end
    return string.format("%.2fm", v / 1000000)
end

AlchemySurveyReroller.SiteUtils = SiteUtils
