CombatCue = CombatCue or {}
local CombatCue = CombatCue
CombatCue.Performance = {}
local P = CombatCue.Performance
local metrics, lastRecommendation = {}, nil
local memoryBaseline
local budgetPolicy = { level = 0, slow = 0, healthy = 0, peakUpdate = 0 }
-- Search limits stay bounded at every level. Only measured update cost changes the level.
local searchLimits = {
    [0] = { budgetMs = 4, width = 5, depth = 7, maxNodes = 140, maxEvents = 12000 },
    [1] = { budgetMs = 3, width = 4, depth = 6, maxNodes = 100, maxEvents = 9000 },
    [2] = { budgetMs = 2, width = 3, depth = 5, maxNodes = 70, maxEvents = 6000 },
}
function P.SearchLimits()
    local limits, result = searchLimits[budgetPolicy.level], {}
    for key, value in pairs(limits) do result[key] = value end
    return result
end
function P.SearchSample(duration)
    budgetPolicy.searchMs = math.max(0, duration or 0)
    P.Record("search ms", budgetPolicy.searchMs)
end
function P.UpdateSample(duration)
    duration = math.max(0, duration or 0)
    P.Record("update ms", duration)
    local policy = budgetPolicy
    policy.peakUpdate = math.max(policy.peakUpdate, duration)
    if policy.searchMs == nil then return end
    local searchMs, peak = policy.searchMs, policy.peakUpdate
    policy.searchMs, policy.peakUpdate = nil, 0
    -- A search reaching its own budget is normal. Reduce limits for costly updates,
    -- and require several healthy searches before restoring them.
    if peak > 12 or searchMs > 8 then
        policy.slow, policy.healthy = policy.slow + 1, 0
        if policy.slow >= 3 then
            policy.level, policy.slow = math.min(2, policy.level + 1), 0
        end
    elseif peak <= 8 and searchMs <= 5 then
        policy.healthy, policy.slow = policy.healthy + 1, 0
        if policy.healthy >= 8 then
            policy.level, policy.healthy = math.max(0, policy.level - 1), 0
        end
    else policy.slow, policy.healthy = 0, 0 end
end
-- On-demand Lua heap observation. The shared VM can include other addons and GC.
function P.MemorySample()
    if type(collectgarbage) ~= "function" then return "Lua heap measurement is unavailable." end
    local ok, kib = pcall(collectgarbage, "count")
    if not ok or type(kib) ~= "number" then return "Lua heap measurement is unavailable." end
    if not memoryBaseline then
        memoryBaseline = kib
        return string.format("Lua heap baseline %.1f KiB. Run again to compare shared heap size.", kib)
    end
    return string.format("Lua heap %.1f KiB · change %+.1f KiB since baseline. Shared VM and garbage collection affect this value.",
        kib, kib - memoryBaseline)
end
function P.Now() return GetGameTimeMilliseconds() end
function P.Record(name, value)
    local m = metrics[name] or { n = 0, total = 0, worst = 0 }
    value = math.max(0, value or 0)
    m.n, m.total, m.worst = m.n + 1, m.total + value, math.max(m.worst, value)
    metrics[name] = m
end
function P.Recommend(key)
    if key ~= lastRecommendation then
        if lastRecommendation ~= nil then P.Record("recommendation changes", 1) end
        lastRecommendation = key
    end
end
function P.Reset()
    metrics, lastRecommendation = {}, nil
    memoryBaseline = nil
    budgetPolicy = { level = 0, slow = 0, healthy = 0, peakUpdate = 0 }
end
function P.Lines()
    local lines = { string.format("Adaptive search level %d/2 · budget %d ms", budgetPolicy.level,
        searchLimits[budgetPolicy.level].budgetMs) }
    local hits, misses = metrics["model cache hits"], metrics["model cache misses"]
    local h, m = hits and hits.n or 0, misses and misses.n or 0
    if h + m > 0 then lines[#lines + 1] = string.format("Model cache hit rate %.1f%%", 100 * h / (h + m)) end
    for name, m in pairs(metrics) do
        if name == "recommendation changes" then
            lines[#lines + 1] = string.format("Recommendation changes %d", m.n)
        elseif name == "search truncations" then
            lines[#lines + 1] = string.format("Searches limited %.1f%% of %d", 100 * m.total / m.n, m.n)
        else
            lines[#lines + 1] = string.format("%s · n=%d average %.2f worst %.2f", name, m.n, m.total / m.n, m.worst)
        end
    end
    table.sort(lines)
    if not next(metrics) then lines[#lines + 1] = "No performance samples yet." end
    return lines
end
