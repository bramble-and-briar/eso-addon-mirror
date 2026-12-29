-- Houser's Quartermaster: pieces you ask for while you build. You mark them in his list beside the housing editor;
-- he offers to bring them when you next stand in that storehouse or at your guild warehouse. What he brought is
-- yours to place: he never offers to put it away again, until it has left your pack or you say so.

local HQ = HousersQuartermaster
local F = {}
HQ.Fetch = F

F.GUILD = "guild"

-- sv.fetch[house id or "guild"][item id] = { name, n }      what you asked for, for all your characters
-- sv.held[character id][item id] = { name, n }              what he brought and this character still carries

local function Asked(place)
    HQ.sv.fetch = HQ.sv.fetch or {}
    HQ.sv.fetch[place] = HQ.sv.fetch[place] or {}
    return HQ.sv.fetch[place]
end

local function Held()
    HQ.sv.held = HQ.sv.held or {}
    local me = GetCurrentCharacterId()
    HQ.sv.held[me] = HQ.sv.held[me] or {}
    return HQ.sv.held[me]
end

function F.Wanted(place, id)
    local want = HQ.sv.fetch and HQ.sv.fetch[place] and HQ.sv.fetch[place][id]
    return want and want.n or 0
end

function F.Want(place, id, name, n)
    Asked(place)[id] = n > 0 and { name = name, n = n } or nil
end

function F.Forget(place) if HQ.sv.fetch then HQ.sv.fetch[place] = nil end end

-- he brought n of them
function F.Got(place, id, name, n)
    F.Want(place, id, name, F.Wanted(place, id) - n)
    local held = Held()
    held[id] = { name = name, n = (held[id] and held[id].n or 0) + n }
end

-- placed, sold or given away: whatever is no longer in the pack is no longer his concern
function F.Clean()
    local held = Held()
    if not next(held) then return end
    local count = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local stack = GetSlotStackSize(BAG_BACKPACK, slot)
        if stack > 0 and IsItemPlaceableFurniture(BAG_BACKPACK, slot) then
            local id = GetItemId(BAG_BACKPACK, slot)
            count[id] = (count[id] or 0) + stack
        end
    end
    for id, item in pairs(held) do
        if not count[id] then held[id] = nil elseif item.n > count[id] then item.n = count[id] end
    end
end

function F.Keeps(id) return Held()[id] ~= nil end
function F.Release(id) Held()[id] = nil end

-- how many he is leaving in your pack because you asked for them
function F.Kept()
    F.Clean()
    local n = 0
    for _, item in pairs(Held()) do n = n + item.n end
    return n
end

-- everything asked for or brought, for the list: { { name, id, place, want, held } }
function F.List()
    F.Clean()
    local list = {}
    for id, item in pairs(Held()) do list[#list + 1] = { name = item.name, id = id, held = item.n } end
    for place, wants in pairs(HQ.sv.fetch or {}) do
        for id, item in pairs(wants) do list[#list + 1] = { name = item.name, id = id, place = place, want = item.n } end
    end
    table.sort(list, function(a, b)
        if (a.held ~= nil) ~= (b.held ~= nil) then return a.held == nil end
        if a.name ~= b.name then return a.name < b.name end
        return tostring(a.place) < tostring(b.place)
    end)
    return list
end

-- "6 Rock, Volcanic Slab; 2 Tree, Mud Palm and 3 more kinds"
function F.Names(list)
    local parts = {}
    for i = 1, math.min(4, #list) do parts[i] = list[i].n .. " " .. list[i].name end
    return table.concat(parts, "; ") .. (#list > 4 and " and " .. HQ.Plural(#list - 4, "more kind", "more kinds") or "")
end

-- at the guild warehouse: the stacks you asked for. It only hands over whole stacks.
function F.FromGuild()
    local wants, moves, names, seen = Asked(F.GUILD), {}, {}, {}
    if not next(wants) then return moves, names end
    HQ.EachSlot(BAG_GUILDBANK, function(slot)
        local stack = GetSlotStackSize(BAG_GUILDBANK, slot)
        if stack == 0 or not IsItemPlaceableFurniture(BAG_GUILDBANK, slot) then return end
        local id = GetItemId(BAG_GUILDBANK, slot)
        local want = wants[id]
        if want and (seen[id] or 0) < want.n then
            seen[id] = (seen[id] or 0) + stack
            moves[#moves + 1] = { key = HQ.ItemKey(BAG_GUILDBANK, slot), name = want.name, count = stack, fetch = id,
                from = BAG_GUILDBANK, slot = slot, to = BAG_BACKPACK, state = "waiting" }
        end
    end)
    for id, want in pairs(wants) do
        if seen[id] then names[#names + 1] = { name = want.name, n = seen[id] } else wants[id] = nil end    -- someone took it out
    end
    table.sort(names, function(a, b) return a.name < b.name end)
    return moves, names
end

-- in a storehouse: which of the loose pieces you asked for. pieces = { { id, key, name } }
function F.FromHouse(house, pieces)
    local wants, take, names, seen = Asked(house), {}, {}, {}
    if not next(wants) then return take, names end
    for _, p in ipairs(pieces) do
        local id = tonumber(p.key:match("^%d+")) or p.key
        local want = wants[id]
        if want and (seen[id] or 0) < want.n then
            seen[id] = (seen[id] or 0) + 1
            p.fetch = id
            take[#take + 1] = p
        end
    end
    for id, want in pairs(wants) do
        if seen[id] then want.n = seen[id]; names[#names + 1] = { name = want.name, n = seen[id] } else wants[id] = nil end
    end
    table.sort(names, function(a, b) return a.name < b.name end)
    return take, names
end
