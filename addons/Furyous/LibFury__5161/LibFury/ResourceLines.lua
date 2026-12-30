-- More lines of the box Resources and horn, which Boxes.lua adds to its own: health, when your ultimate is ready at
-- the pace it fills, and your potion.

local L = LibFury
local Hud, S = L.Roles.Pieces, L.Roles.Skills

local PACE_MS, GAP_MS = 10000, 2000   -- the pace is of the last 10 seconds; after a gap this long it starts anew
local LOW_HEALTH = 0.35

local function Seconds(ms) return string.format(GetString(SI_LIBFURY_SECONDS_SHORT), math.ceil(ms / 1000)) end

-- The ultimate you gained in the last 10 seconds, noted each time the line is drawn. A cast takes some away and is
-- no gain.
local gains, sum = {}, 0
local last, lastAt, since = 0, nil, 0

local function StartPace(current, now)
    gains, sum = {}, 0
    last, since = current, now
end

local function Pace(now)
    local current = GetUnitPower("player", POWERTYPE_ULTIMATE)
    if not lastAt or now - lastAt > GAP_MS or now < lastAt then StartPace(current, now) end
    if current > last then
        gains[#gains + 1] = { at = now, value = current - last }
        sum = sum + current - last
    end
    last, lastAt = current, now
    while gains[1] and now - gains[1].at > PACE_MS do sum = sum - table.remove(gains, 1).value end
    return current, sum / math.max(math.min(now - since, PACE_MS), 1000)
end

local function UltimateIn()
    local cost = S.Cached().ultCost
    if cost <= 0 then return nil end
    local current, perMs = Pace(GetFrameTimeMilliseconds())
    if current >= cost then return GetString(SI_LIBFURY_BOX_SET_READY), "GOLD" end
    if perMs <= 0 then return "-", "MUTED" end
    return Seconds((cost - current) / perMs), "TEXT"
end

local function Potion()
    local now = GetFrameTimeMilliseconds()
    local potion = L.Roles.Rotation.Track.Potion(now)
    if not potion then return "-", "MUTED" end
    if potion.at <= now then return GetString(SI_LIBFURY_BOX_SET_READY), "GOLD" end
    return Seconds(potion.at - now), "TEXT"
end

Hud.RES_MORE = {
    { key = "health", name = SI_ATTRIBUTES1, tip = SI_LIBFURY_RES_HEALTH_TIP, value = function()
        local current, max = GetUnitPower("player", POWERTYPE_HEALTH)
        local share = max > 0 and current / max or 0
        return zo_round(share * 100) .. "%", share < LOW_HEALTH and "WARN" or "GOOD"
    end },
    { key = "ultIn", name = SI_LIBFURY_ULT_IN, tip = SI_LIBFURY_ULT_IN_TIP, value = UltimateIn },
    { key = "potion", name = SI_LIBFURY_RES_POTION, tip = SI_LIBFURY_RES_POTION_TIP, value = Potion },
}
