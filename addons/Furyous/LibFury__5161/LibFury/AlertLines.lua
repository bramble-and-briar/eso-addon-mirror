-- Two more alerts for the list in Alerts.lua: a burst window on you, and a boss that lost Major Breach.

local L = LibFury
local Roles, Hud = L.Roles, L.Roles.Pieces
local FR = L.Fight

local SHOW_MS = 3000            -- a burst window is named this long
local AWAY_MS = 1000            -- gone this long before the same effect counts as new again
local GONE_MS = 1000            -- a renewal can leave a short gap: only a longer one is named
local BURST = { "Major Berserk", "Major Force", "Major Slayer" }
local BREACH = "Major Breach"

local function Seconds(ms) return string.format(GetString(SI_LIBFURY_SECONDS_SHORT), tostring(zo_round(ms / 100) / 10)) end

-- english name -> { from, seen }: since when it is on you, without a gap
local landed = {}
local function Burst(_, now, Add)
    if not IsUnitInCombat("player") then return end
    local has = FR.Names("player")
    for i, english in ipairs(BURST) do
        local name = Roles.EffectName(english)
        if has[name] then
            local one = landed[english]
            if not one or now - one.seen > AWAY_MS then
                one = { from = now }
                landed[english] = one
            end
            one.seen = now
            if now - one.from < SHOW_MS then
                Add(english, string.format(GetString(SI_LIBFURY_ALERT_BURST_NOW), name), "good", 4.6 + i / 100)
            end
        end
    end
end

-- boss unit -> when Major Breach was last seen on it in this fight
local seen, fight = {}, nil
local function BreachGone(_, now, Add)
    if not IsUnitInCombat("player") then return end
    if fight ~= FR.StartMs() then seen, fight = {}, FR.StartMs() end
    local breach = Roles.EffectName(BREACH)
    for i, tag in ipairs(FR.BOSSES) do
        if not DoesUnitExist(tag) or IsUnitDead(tag) then
            seen[tag] = nil
        elseif FR.Names(tag)[breach] then
            seen[tag] = now
        elseif seen[tag] and now - seen[tag] >= GONE_MS then
            local boss = zo_strformat(SI_UNIT_NAME, GetUnitName(tag))
            Add(tag, string.format(GetString(SI_LIBFURY_ALERT_BREACH_NOW), breach, boss) .. "  " .. Seconds(now - seen[tag]),
                "bad", 4.8 + i / 100)
        end
    end
end

Hud.ALERTS_MORE = {
    { key = "burst", role = "dps", name = SI_LIBFURY_ALERT_BURST, tip = SI_LIBFURY_ALERT_BURST_TIP, Find = Burst },
    { key = "breach", role = "tank", name = SI_LIBFURY_ALERT_BREACH, tip = SI_LIBFURY_ALERT_BREACH_TIP, Find = BreachGone },
}
