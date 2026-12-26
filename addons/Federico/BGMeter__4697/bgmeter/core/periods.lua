BGMeter = BGMeter or {}
local BGMeter = BGMeter

local Periods = {}

Periods.KEEP = 120
Periods.GRAIN_S = 3600

function Periods.key(now, left)
    if not (now and left and left > 0) then return nil end
    local grain = Periods.GRAIN_S
    return math.floor((now + left) / grain + 0.5) * grain
end

function Periods.same(a, b)
    return a ~= nil and b ~= nil and math.abs(a - b) <= Periods.GRAIN_S
end

function Periods.reopens(now, left, next_start)
    if not (now and left and next_start and left > 0 and next_start > left) then return nil end
    local grain = Periods.GRAIN_S
    return math.floor((now + next_start) / grain + 0.5) * grain
end

function Periods.state(left, next_start)
    if left and left > 0 then return "open" end
    if next_start and next_start > 0 then return "closed" end
    return "unknown"
end

function Periods.note(list, ends, now, rank, score, reopens)
    if not ends or not rank or rank < 0 then return nil end
    local e = list[#list]
    if not e or not Periods.same(e.e, ends) then
        e = { e = ends, r = rank, s = score, t = now }
        list[#list + 1] = e
        while #list > Periods.KEEP do table.remove(list, 1) end
    elseif rank > 0 and (e.r == 0 or rank < e.r) then
        e.r, e.s, e.t = rank, score, now
    elseif e.r == 0 and (score or 0) > (e.s or 0) then
        e.s = score
    end
    if rank > 0 then e.l = rank end
    if reopens then e.n = reopens end
    return e
end

function Periods.best(list)
    local best
    for i = 1, #list do
        local r = list[i].r
        if r > 0 and (not best or r < best.r) then best = list[i] end
    end
    return best
end

BGMeter.Periods = Periods
