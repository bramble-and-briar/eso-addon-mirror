-- Forecasts describe observed collection pace, not the underlying ESO RNG.
local F = FarmForecast
local C = F.Core
F.Forecast = {}
local P = F.Forecast
function P.Rate(quantity, seconds)
    if not seconds or seconds <= 0 then return nil end
    return quantity * 3600 / seconds
end
function P.ForItem(s, id, goal)
    local count, events = C.Count(s, id)
    local seconds = C.Covered(s,id) and s and s.elapsed or 0
    local rate, frequency = P.Rate(count, seconds), P.Rate(events, seconds)
    local remaining = math.max(0, (goal or 0) - count)
    local eta
    if remaining == 0 then eta = 0 elseif rate and rate > 0 then eta = remaining / rate * 3600 end
    local sample
    if not C.Covered(s,id) then sample = "Not Tracked" elseif count == 0 then sample = "No Drops Observed" elseif seconds < 900 or events < 10 then sample = "Small Sample" else sample = "Observed Pace" end
    return { count = count, events = events, rate = rate, eventRate = frequency,
        remaining = remaining, eta = eta, sample = sample,
        averageDropSeconds = frequency and frequency > 0 and 3600 / frequency or nil,
        -- Poisson approximation for at least one drop event in another hour.
        chanceOneHour = frequency and frequency > 0 and (1 - math.exp(-frequency)) or nil }
end
function P.Expected(rate, hours)
    if rate == nil then return nil end
    return rate * math.max(0, hours)
end
function P.Duration(seconds)
    if seconds == nil then return "--" end
    if seconds > 3600000000 then return "> 1,000,000h" end
    local n = math.max(0, math.floor(seconds + 0.5))
    return string.format("%02d:%02d:%02d", math.floor(n / 3600), math.floor(n / 60) % 60, n % 60)
end
function P.ETA(seconds)
    if seconds == nil then return "Not Enough Data" end
    if seconds <= 0 then return "Goal Reached" end
    if seconds > 3600000000 then return "> 1,000,000h" end
    local m = math.max(1, math.ceil(seconds / 60))
    return string.format("%dh %02dm", math.floor(m / 60), m % 60)
end

-- Shared projection math used by the graph and forecast table.
function P.CombinedRate(s,a,b,rateA,rateB)
    if not a or not b or rateA==nil or rateB==nil or C.TargetKey(a)==C.TargetKey(b) then return nil end
    if (a.id and b.name) or (b.id and a.name) then
        local it=s and s.items[a.id or b.id]
        local named=a.name and a or b
        if not it or C.Matches(named,it.id,it.name) then return nil end
    end
    return rateA+rateB
end
function P.AxisCeiling(value)
    if not value or value<=0 then return 4 end
    local step=value/4
    if step<=1 then return 4 end
    local scale=10^math.floor(math.log(step)/math.log(10))
    local f=step/scale
    local nice=f<=1 and 1 or f<=2 and 2 or f<=5 and 5 or 10
    return 4*nice*scale
end
