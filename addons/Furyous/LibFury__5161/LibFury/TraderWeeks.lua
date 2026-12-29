-- Guild trader weeks, for the addons that keep totals per week.

local L = LibFury

local Weeks = {}
L.TraderWeeks = Weeks

local WEEK = 7 * 86400

-- The week a time falls in, as the time it began. A trader week starts when the traders change hands. sv keeps
-- the last change the game told (sv.flipAnchor); knownFlip is used until the game told one.
function Weeks.Anchor(sv, knownFlip)
    local _, bidEnd = GetGuildKioskCycleTimes()   -- 0 while the guild system is down
    if bidEnd and bidEnd ~= 0 then sv.flipAnchor = bidEnd end
    return sv.flipAnchor or knownFlip
end

function Weeks.StartOf(anchor, ts)
    return anchor + math.floor((ts - anchor) / WEEK) * WEEK
end

-- Adds one line of a guild bank's gold history to a week's totals. Answers "in" or "out" for gold a member put in
-- or took out, so the caller can count it for that member too.
function Weeks.CountGold(w, info)
    local kind, amount = info.eventType, info.amount
    if kind == GUILD_HISTORY_BANKED_CURRENCY_EVENT_DEPOSITED then
        w.goldIn, w.goldInN = w.goldIn + amount, w.goldInN + 1
        return "in"
    elseif kind == GUILD_HISTORY_BANKED_CURRENCY_EVENT_WITHDRAWN then
        w.goldOut, w.goldOutN = w.goldOut + amount, w.goldOutN + 1
        return "out"
    elseif kind == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID then
        w.bids = w.bids + amount
        table.insert(w.bidList, { k = info.kioskName, a = amount, who = info.displayName, ts = info.timestampS })
    elseif kind == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_BID_REFUND then
        w.refunds = w.refunds + amount
        table.insert(w.refundList, { k = info.kioskName, a = amount, ts = info.timestampS })
    elseif kind == GUILD_HISTORY_BANKED_CURRENCY_EVENT_KIOSK_PURCHASED then
        w.hires = w.hires + amount
        table.insert(w.hireList, { k = info.kioskName, a = amount, who = info.displayName, ts = info.timestampS })
    elseif kind == GUILD_HISTORY_BANKED_CURRENCY_EVENT_HERALDRY_EDITED then
        w.heraldry = w.heraldry + amount
    end
end
