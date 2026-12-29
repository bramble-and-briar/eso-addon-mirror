local TN = TamrielNavigator
local math, table, string = math, table, string
local Optimizer = {}
TN.Optimizer = Optimizer

-- Keep visited sets exact in Lua 5.1 doubles, and bound search work per plan.
local BEAM_THRESHOLD, WIDTH = 48, 12

local function finite(n)
    return type(n) == "number" and n > -math.huge and n < math.huge
end

local function positive(n)
    return finite(n) and n > 0
end

local function point(p)
    return type(p) == "table"
        and finite(p.x) and p.x >= 0 and p.x <= 1
        and finite(p.y) and p.y >= 0 and p.y <= 1
end

local function knownLeg(travel, a, b)
    local minutes, mode, confidence = travel(a, b)
    if finite(minutes) and minutes >= 0 then
        return { minutes = minutes,
            mode = type(mode) == "string" and mode or "unknown",
            confidence = type(confidence) == "string" and confidence or "unknown" }
    end
end

-- Cache directed paths, including missing edges, only for this snapshot.
local function edgeLookup(origin, list, travel)
    local cache = {}
    return function(from, to)
        local row = cache[from]
        if not row then row = {}; cache[from] = row end
        if row[to] == nil then
            local source = from == 0 and origin or list[from].goal
            row[to] = knownLeg(travel, source, list[to].goal) or false
        end
        return row[to]
    end
end

local function better(a, b)
    if a.ready ~= b.ready then return a.ready > b.ready end
    if a.value ~= b.value then return a.value > b.value end
    if a.time ~= b.time then return a.time < b.time end
    return a.order < b.order
end

local function efficient(a, b)
    if a.rate ~= b.rate then return a.rate > b.rate end
    return better(a, b)
end

-- Retain both high-value prefixes and prefixes that leave room for more tasks.
local function shortlist(pool)
    if #pool <= WIDTH then return pool end
    local nextBeam = {}
    table.sort(pool, better)
    for i = 1, WIDTH / 2 do
        nextBeam[i] = pool[i]
        pool[i].kept = true
    end
    table.sort(pool, efficient)
    for _, state in ipairs(pool) do
        if not state.kept then nextBeam[#nextBeam + 1] = state end
        if #nextBeam == WIDTH then break end
    end
    return nextBeam
end

local function search(list, edge, budget, limit)
    local best = { ready = 0, time = 0, value = 0, mask = 0, last = 0, order = 0 }
    local beam = { best }
    for depth = 1, math.min(limit, #list) do
        local pool, slots, serial = {}, {}, 0
        for _, parent in ipairs(beam) do
            for i, item in ipairs(list) do
                if math.floor(parent.mask / item.bit) % 2 == 0 then
                    local leg = edge(parent.last, i)
                    if leg then
                        local time = parent.time + leg.minutes + item.goal.minutes
                        local value = parent.value + item.value
                        if time <= budget and finite(value) then
                            serial = serial + 1
                            local mask = parent.mask + item.bit
                            local state = { ready = parent.ready + item.ready, time = time, value = value, rate = value / time,
                                mask = mask, last = i, order = serial, parent = parent, leg = leg }
                            -- Same visited goals and endpoint have identical future options.
                            slots[i] = slots[i] or {}
                            local slot = slots[i][mask] or (#pool + 1)
                            if not pool[slot] or time < pool[slot].time then
                                slots[i][mask], pool[slot] = slot, state
                                if better(state, best) then best = state end
                            end
                        end
                    end
                end
            end
        end
        if #pool == 0 then break end
        beam = shortlist(pool)
    end
    return best
end

-- Full-day mode. Each open gap is tried once. Inserting a goal splits
-- that gap in two. Try the tail first, then repair stranded goals.
local EXTRA_PROBES = 4096

local function exclusion(g, weight)
    if type(g) ~= "table" or type(g.id) ~= "string" or g.id == "" then return "invalidId" end
    if g.complete then return "complete" end
    if not positive(g.mapId) or not point(g) or g.confidence == "zoneOnly" or g.confidence == "unknown" then
        return "unknownPosition"
    end
    if not positive(g.minutes) then return "unknownDuration" end
    if not positive(weight) then return "disabled" end
    if not positive(g.value) or not positive(g.value * weight) then return "invalidValue" end
end

local function dayOrder(a, b)
    if a.ready ~= b.ready then return a.ready > b.ready end
    if a.localMap ~= b.localMap then return a.localMap end
    if a.map ~= b.map then return a.map < b.map end
    if a.zone ~= b.zone then return a.zone < b.zone end
    if a.strip ~= b.strip then return a.strip < b.strip end
    if a.y ~= b.y then return a.y < b.y end
    if a.value ~= b.value then return a.value > b.value end
    return a.goal.id < b.goal.id
end

local function buildDay(origin, list, travel, highest)
    table.sort(list, dayOrder)
    local start = { goal = origin }
    local gaps, probes = { start }, EXTRA_PROBES
    -- Separate links for pending candidates and the route. No quadratic edge cache.
    local pending = { pending = list[1] }
    for i, item in ipairs(list) do item.pending = list[i + 1] end
    while pending.pending and #gaps > 0 do
        local left = table.remove(gaps)
        local right = left.next
        local before, best, cost, incoming, outgoing
        local prev = pending
        while prev.pending do
            local item = prev.pending
            if best then
                if probes == 0 then break end
                probes = probes - 1
            end
            local first = knownLeg(travel, left.goal, item.goal)
            if first then
                item.reached = true
                local second = right and knownLeg(travel, item.goal, right.goal)
                if not right or second then
                    local score = first.minutes + (second and second.minutes or 0)
                    if not right then score = score / (1 + 0.25 * (item.value / highest)) end
                    if not best or item.ready > best.ready or (item.ready == best.ready
                        and (score < cost or (score == cost and item.value > best.value))) then
                        before, best, cost, incoming, outgoing = prev, item, score, first, second
                    end
                end
            end
            prev = item
        end
        if best then
            before.pending, best.pending = best.pending, nil
            left.next, best.next, best.leg = best, right, incoming
            if right then right.leg = outgoing end
            gaps[#gaps + 1] = left
            gaps[#gaps + 1] = best
        end
    end
    return start.next
end

-- One catalog row describes a visit, not one quest per possible roll.
-- Rebuild these groups on every snapshot so a journal entry supersedes
-- even a stale catalog row with a different representative questId.
local function addGivers(snapshot, goals, chosen, done, ledger)
    local groups, ordered = {}, {}
    for _, g in ipairs(snapshot.goals or {}) do
        if type(g) == "table" and g.kind == "daily" and g.dailySource == "giver"
            and g.dailyStatus == "pickup" and type(g.id) == "string"
            and string.match(g.id, "^giver:.+") then
            local group = groups[g.id]
            if not group then
                group = { ids = {}, rank = 0 }
                groups[g.id] = group
                ordered[#ordered + 1] = group
            end
            if g.complete then group.closed = true end
            if type(g.questIds) == "table" and #g.questIds > 0 then
                local valid = true
                for _, id in ipairs(g.questIds) do
                    if positive(id) and id == math.floor(id) then group.ids[id] = true
                    else valid = false end
                end
                if positive(g.questId) then group.ids[g.questId] = true end
                local rank = g.availability == "confirmed" and 3
                    or (g.availability == "possible" and 2 or 1)
                if valid and (rank > group.rank or (rank == group.rank
                    and not point(group.goal) and point(g))) then
                    group.goal, group.rank = g, rank
                end
            end
        end
    end
    for _, group in ipairs(ordered) do
        for id in pairs(group.ids) do
            if done[id] or ledger[id] or ledger[tostring(id)]
                or (chosen[id] and chosen[id].rank > 1) then
                group.closed = true
                break
            end
        end
        if group.goal and not group.closed then goals[#goals + 1] = group.goal end
    end
end

local function stageReason(g, options)
    if g.dailySource == "shared" then return "notAccepted" end
    if g.dailySource ~= "giver" then return end
    if TN.Access.Blocked(g) then return "accessBlocked" end
    if g.availability == "possible" then
        if options.includePossible ~= true then return "availabilityUnknown" end
    elseif g.availability ~= "confirmed" then
        return "unavailable"
    end
end

local function currentDailies(snapshot)
    local chosen, done, goals = {}, {}, {}
    local ledger = snapshot.completedRepeatable or snapshot.completedDaily or {}
    if type(ledger.ids) == "table" then ledger = ledger.ids end
    for i, g in ipairs(snapshot.goals or {}) do
        if type(g) == "table" and g.kind == "daily" and positive(g.questId)
            and (g.dailySource == "journal" or g.dailySource == "shared") then
            local id = g.questId
            local status = g.dailyStatus
            if g.complete or status == "completed" or ledger[id] or ledger[tostring(id)] then
                done[id] = true
            elseif g.dailySource == "shared" or status == "active" or status == "turnIn" then
                local rank = g.dailySource == "shared" and 1
                    or ((g.turnIn or status == "turnIn") and 3 or 2)
                if not chosen[id] or chosen[id].rank < rank then
                    chosen[id] = { index = i, rank = rank }
                end
            end
        end
    end
    local seen = {}
    for i, g in ipairs(snapshot.goals or {}) do
        local id = type(g) == "table" and g.questId
        if chosen[id] and chosen[id].index == i and not done[id] then
            if not seen[g.id] then
                goals[#goals + 1] = g
                if type(g.id) == "string" and g.id ~= "" then seen[g.id] = true end
            end
        end
    end
    addGivers(snapshot, goals, chosen, done, ledger)
    return goals
end

local function append(result, item, leg)
    local g = item.goal
    result.totalMinutes = result.totalMinutes + leg.minutes + g.minutes
    result.totalValue = result.totalValue + item.value
    result.steps[#result.steps + 1] = { goal = g, travelMinutes = leg.minutes,
        taskMinutes = g.minutes, cumulativeMinutes = result.totalMinutes,
        travelMode = leg.mode, confidence = leg.confidence }
end

function Optimizer.Plan(snapshot, options)
    options = options or {}
    local origin, goals = snapshot.origin, currentDailies(snapshot)
    local result = { steps = {}, omitted = {}, omittedReasons = {},
        totalMinutes = 0, totalValue = 0, estimated = true }
    local list, reasons, highest = {}, {}, 0
    local weight = (options.weights or {}).daily
    if weight == nil then weight = 1 end
    local blocked
    if not point(origin) or not positive(origin.mapId) then blocked = "unknownOrigin"
    elseif type(options.travel) ~= "function" then blocked = "unknownTravel" end
    for i, g in ipairs(goals) do
        local reason = stageReason(g, options) or exclusion(g, weight) or blocked
        reasons[i] = reason
        if not reason then
            local strip = math.floor(g.x * 16)
            local value = g.value * weight
            highest = math.max(highest, value)
            list[#list + 1] = { goal = g, input = i, value = value,
                ready = g.dailySource == "journal" and (g.turnIn or g.dailyStatus == "turnIn") and 1 or 0,
                localMap = g.mapId == origin.mapId, map = g.mapId,
                zone = finite(g.zoneId) and g.zoneId or 0, strip = strip,
                y = strip % 2 == 0 and g.y or -g.y }
        end
    end

    local unlimited = options.unlimited == true
        or (options.unlimited == nil and options.budgetMinutes == nil)
    local budget, limit = options.budgetMinutes, options.maxGoals
    if budget == nil then budget = 30 end
    if limit == nil then limit = #list end
    budget = unlimited and math.huge or (positive(budget) and budget or 0)
    limit = unlimited and #list or (positive(limit) and math.floor(limit) or 0)

    -- Build the uncapped route first. If a stop is skipped, always price
    -- the next leg from the actual last stop, never from the skipped one.
    local item = buildDay(origin, list, options.travel, highest)
    local from, skipped, constrained, ready = origin, false, false, 0
    while item do
        local leg = item.leg
        if skipped then leg = knownLeg(options.travel, from, item.goal) end
        if #result.steps < limit and leg and result.totalMinutes + leg.minutes + item.goal.minutes <= budget then
            append(result, item, leg)
            from, skipped = item.goal, false
            ready = ready + item.ready
        else
            skipped, constrained = true, true
        end
        item = item.next
    end

    -- Small budgeted sets can benefit from alternative visit orders. The
    -- mask limits only this optional comparison, never the number of stops.
    if constrained and #list <= BEAM_THRESHOLD and limit > 0 and budget > 0 then
        for i, entry in ipairs(list) do entry.bit = 2 ^ (i - 1) end
        local state = search(list, edgeLookup(origin, list, options.travel), budget, limit)
        if better(state, { ready = ready, value = result.totalValue, time = result.totalMinutes, order = 0 }) then
            local reverse = {}
            while state.parent do
                reverse[#reverse + 1] = state
                state = state.parent
            end
            result.steps, result.totalMinutes, result.totalValue = {}, 0, 0
            for i = #reverse, 1, -1 do
                local step = reverse[i]
                append(result, list[step.last], step.leg)
            end
        end
    end
    local used = {}
    for _, step in ipairs(result.steps) do used[step.goal.id] = true end
    for _, entry in ipairs(list) do
        if not used[entry.goal.id] then
            if not entry.reached then reasons[entry.input] = "unknownTravel"
            elseif not entry.leg then reasons[entry.input] = "noInsertion"
            elseif #result.steps >= limit then reasons[entry.input] = "maxGoals"
            else reasons[entry.input] = "budget" end
        end
    end
    for i, g in ipairs(goals) do
        if reasons[i] then
            result.omitted[#result.omitted + 1] = g
            result.omittedReasons[#result.omitted] = reasons[i]
        end
    end
    return result
end
