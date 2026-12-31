-- AttunableStationChecklistListUtils.lua: the checklist itself, from plain values to plain values. Which zone
-- each open set is listed under, and in what order. Asks the game nothing.
local ASC = AttunableStationChecklist
local ListUtils = {}

---@class AscSet
---@field id integer item set id
---@field name string
---@field done boolean nothing left to attune

---@class AscSite
---@field zoneId integer
---@field nodeIndex integer 0 when no wayshrine leads there
---@field name string
---@field mapId integer the map its place is on
---@field x number from the map's left edge, 0 to 1
---@field y number from the map's top edge, 0 to 1

---@class AscRow
---@field set AscSet
---@field site AscSite|nil nil when the table does not know the set

---@class AscGroup
---@field kind string "zone", "unknown" or "done"
---@field zoneId integer|nil
---@field name string|nil the zone's name
---@field rows AscRow[]

---The table's rows by set id.
---@param rows table[] Data.SITES
---@return table<integer, AscSite[]>
function ListUtils.SitesBySet(rows)
    local bySet = {}
    for _, row in ipairs(rows) do
        local sites = bySet[row[1]]
        if not sites then
            sites = {}
            bySet[row[1]] = sites
        end
        sites[#sites + 1] = { zoneId = row[2], nodeIndex = row[3], name = row[4], mapId = row[5], x = row[6], y = row[7] }
    end
    return bySet
end

-- Per zone, over every site of every open set: how many open sets it could serve, and how many of their
-- wayshrines are discovered.
local function CountByZone(open, sitesBySet, isKnown)
    local sets, known = {}, {}
    for _, set in ipairs(open) do
        for _, site in ipairs(sitesBySet[set.id] or {}) do
            sets[site.zoneId] = (sets[site.zoneId] or 0) + 1
            known[site.zoneId] = (known[site.zoneId] or 0) + (isKnown(site.nodeIndex) and 1 or 0)
        end
    end
    return sets, known
end

---The site to list a set under, out of its one or three: the zone the player stands in, else the zone with the
---most open sets, else with the most discovered wayshrines, else the first in the table. The three sites of an
---alliance set lie in zones that hold the same sets, so a zone's sets stay together.
local function PickSite(sites, currentZoneId, sets, known)
    local best
    for _, site in ipairs(sites) do
        if site.zoneId == currentZoneId then
            return site
        end
        if not best or sets[site.zoneId] > sets[best.zoneId]
            or (sets[site.zoneId] == sets[best.zoneId] and known[site.zoneId] > known[best.zoneId]) then
            best = site
        end
    end
    return best
end

local function ByName(a, b)
    return a.set.name < b.set.name
end

---The checklist: the zone the player is in, then the zones by name, then those no wayshrine leads to, then sets
---with no known site, then the sets that are done.
---@param sets AscSet[]
---@param sitesBySet table<integer, AscSite[]>
---@param context { currentZoneId: integer, isKnown: (fun(nodeIndex: integer): boolean), zoneName: (fun(zoneId: integer): string), ways: table<integer, string> }
---@return AscGroup[] groups
---@return integer left how many sets are open
function ListUtils.Build(sets, sitesBySet, context)
    local open, done = {}, { kind = "done", rows = {} }
    for _, set in ipairs(sets) do
        if set.done then
            done.rows[#done.rows + 1] = { set = set }
        else
            open[#open + 1] = set
        end
    end

    local setCounts, knownCounts = CountByZone(open, sitesBySet, context.isKnown)
    local groups, byZone, unknown = {}, {}, { kind = "unknown", rows = {} }
    for _, set in ipairs(open) do
        local sites = sitesBySet[set.id]
        local group = unknown
        local site
        if sites then
            site = PickSite(sites, context.currentZoneId, setCounts, knownCounts)
            group = byZone[site.zoneId]
            if not group then
                group = { kind = "zone", zoneId = site.zoneId, name = context.zoneName(site.zoneId), rows = {} }
                byZone[site.zoneId] = group
                groups[#groups + 1] = group
            end
        end
        group.rows[#group.rows + 1] = { set = set, site = site }
    end

    local function Rank(group)
        if group.zoneId == context.currentZoneId then
            return 1
        end
        return context.ways[group.zoneId] and 3 or 2
    end
    table.sort(groups, function(a, b)
        local rankA, rankB = Rank(a), Rank(b)
        if rankA ~= rankB then
            return rankA < rankB
        end
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.zoneId < b.zoneId
    end)
    for _, group in ipairs({ unknown, done }) do
        if #group.rows > 0 then
            groups[#groups + 1] = group
        end
    end
    for _, group in ipairs(groups) do
        table.sort(group.rows, ByName)
    end
    return groups, #open
end

ASC.ListUtils = ListUtils
