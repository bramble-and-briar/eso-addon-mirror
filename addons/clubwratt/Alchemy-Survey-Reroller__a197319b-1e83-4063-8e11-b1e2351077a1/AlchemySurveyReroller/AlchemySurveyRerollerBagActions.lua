-- AlchemySurveyRerollerBagActions.lua: the survey reports in the bag
--
-- A survey's nodes exist only for a player who holds its report, so with none in the bag there is no site to find:
-- the search and the pin sampling rest (setting "Only with a survey report"). The bag is read again after it
-- changed, when the site search next asks (twice a second at most).
-- Which report is a site's? One of it is used up when the site is harvested: the report whose count drops by one
-- then (Bag.used) is that site's, and the header counts how many of it are left.
local Bag = {}

local LogUtils = AlchemySurveyReroller.LogUtils

---@type AlchemySurveyRerollerReport[]
Bag.reports = {}
Bag.count = 0              -- survey reports held, stacks added up
Bag.byId = {}              -- item id -> how many of that report are held
Bag.names = {}             -- item id -> its name, kept after the last one is used
Bag.used = nil             -- { id, name }: the report one of which was last used up (a new table each time)
local dirty = true
local scanned = false
local signature = ""

---Read the bag now.
function Bag.Scan()
    dirty = false
    local reports, byId, total = {}, {}, 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local _, specialized = GetItemType(BAG_BACKPACK, slot)
        if specialized == SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT then
            local count = GetSlotStackSize(BAG_BACKPACK, slot) or 1
            if count < 1 then count = 1 end
            local id = GetItemId(BAG_BACKPACK, slot)
            local name = zo_strformat("<<1>>", GetItemName(BAG_BACKPACK, slot))
            Bag.names[id] = name
            if byId[id] then
                byId[id] = byId[id] + count   -- one report in two stacks
            else
                byId[id] = count
                reports[#reports + 1] = { id = id, name = name, count = 0 }
            end
            total = total + count
        end
    end
    for _, r in ipairs(reports) do r.count = byId[r.id] end
    table.sort(reports, function(a, b) return a.name < b.name end)
    -- one report fewer of exactly one kind: it was used (its site's nodes were harvested)
    if scanned then
        local usedId, several = nil, false
        for id, before in pairs(Bag.byId) do
            if (byId[id] or 0) == before - 1 then
                if usedId then several = true end
                usedId = id
            end
        end
        if usedId and not several then
            Bag.used = { id = usedId, name = Bag.names[usedId] }
            LogUtils.Event("bag: one %s (%d) used, %d left", tostring(Bag.names[usedId]), usedId, byId[usedId] or 0)
        end
    end
    scanned = true
    Bag.reports, Bag.byId, Bag.count = reports, byId, total
    local now = Bag.Describe()
    if now ~= signature then
        signature = now
        LogUtils.Event("bag: %s", now)
    end
end

---Read the bag if it changed since the last read.
function Bag.Refresh()
    if dirty then Bag.Scan() end
end

---@return string "2 survey report(s): Alchemist Survey: High Isle x2 (188191)"
function Bag.Describe()
    if Bag.count == 0 then return "no survey report" end
    local parts = {}
    for i, r in ipairs(Bag.reports) do parts[i] = string.format("%s%s (%d)", r.name, r.count > 1 and (" x" .. r.count) or "", r.id) end
    return string.format("%d survey report(s): %s", Bag.count, table.concat(parts, ", "))
end

---Where Reset Markers (another add-on, read only if it is loaded) puts the sites of the reports held, in this zone.
---Its places are in the frame of GetUnitWorldPosition; they are returned in this add-on's frame (raw world metres).
---@return { id: integer, name: string, x: number, z: number }[]
function Bag.ResetMarkerSites()
    local out = {}
    local srm = _G["SurveyResetMarker"]
    if not (type(srm) == "table" and type(srm.MARKER_DATA) == "table") then return out end
    local zoneId, wx, _, wz = GetUnitWorldPosition("player")
    local _, rx, _, rz = GetUnitRawWorldPosition("player")
    local zone = srm.MARKER_DATA[zoneId]
    if type(zone) ~= "table" then return out end
    for _, report in ipairs(Bag.reports) do
        local markers = zone[report.id]
        if type(markers) == "table" then
            for _, marker in ipairs(markers) do
                -- "6,x,y,z": the survey's own location (1 and 2 are the turn-around point and its arrow)
                local kind, x, z = string.match(tostring(marker), "^(%d+),(%-?%d+),%-?%d+,(%-?%d+)")
                if kind == "6" then
                    out[#out + 1] = { id = report.id, name = report.name, x = (tonumber(x) - wx + rx) / 100, z = (tonumber(z) - wz + rz) / 100 }
                end
            end
        end
    end
    return out
end

function Bag.Initialize()
    local name = AlchemySurveyReroller.name .. "_Bag"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function() dirty = true end)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() dirty = true end)
end

AlchemySurveyReroller.Bag = Bag
