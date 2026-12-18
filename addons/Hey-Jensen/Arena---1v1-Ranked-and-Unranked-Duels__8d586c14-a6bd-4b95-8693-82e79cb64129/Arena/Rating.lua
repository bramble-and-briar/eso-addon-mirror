--[[
    Arena - Rating

    Standard Elo. Everyone starts at 1500. New players move faster (K = 40 for their
    first 10 ranked matches, then K = 24). A win always gains at least 1 point and a
    loss always costs at least 1.
]]

local A = ArenaAddon
local R = {}
A.Rating = R

R.START = 1500
R.FLOOR = 100
R.PLACEMENT_MATCHES = 5

R.TIERS = {
    { min = 1900, name = "Grandmaster", color = "FF7A45" },
    { min = 1750, name = "Diamond", color = "9AD9FF" },
    { min = 1600, name = "Platinum", color = "6FE3C1" },
    { min = 1450, name = "Gold", color = "FFD24D" },
    { min = 1300, name = "Silver", color = "C9CED6" },
    { min = 0, name = "Bronze", color = "D08C55" },
}

function R.KFactor(matchesPlayed)
    if (matchesPlayed or 0) < 10 then
        return 40
    end
    return 24
end

-- Chance (0..1) that a player rated `rating` beats one rated `opponentRating`.
function R.Expected(rating, opponentRating)
    return 1 / (1 + 10 ^ ((opponentRating - rating) / 400))
end

-- Rating change for one match.
function R.Delta(rating, opponentRating, won, matchesPlayed)
    local k = R.KFactor(matchesPlayed)
    local score = won and 1 or 0
    local delta = k * (score - R.Expected(rating, opponentRating))
    delta = math.floor(delta + 0.5)
    if won and delta < 1 then
        delta = 1
    elseif not won and delta > -1 then
        delta = -1
    end
    return delta
end

-- Tier name and colour. Players still in placement show as "Placement".
function R.Tier(rating, matchesPlayed)
    if matchesPlayed and matchesPlayed < R.PLACEMENT_MATCHES then
        return "Placement", "B8B0A0"
    end
    for _, tier in ipairs(R.TIERS) do
        if rating >= tier.min then
            return tier.name, tier.color
        end
    end
    return "Bronze", "D08C55"
end
