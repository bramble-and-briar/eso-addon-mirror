-- The character's crafting inspiration bonus, read from the game rather than guessed.
--
-- Sources (UESP, checked November 2026); they add up, they do not multiply:
--   ESO Plus                         +10%  (IsESOPlusSubscriber)
--   Orc racial passive Craftsman     +10%  (GetUnitRaceId: 3 = Orc; every Orc has it from rank 1)
--   Inspiration Boost champion star  +10% per stage of 15 points, 3 stages (champion skill 72)
-- Events such as Zeal of Zenithar add more and cannot be read; "info" shows when measurements
-- disagree with the expected bonus.

local NS = TrainerCore_Target
NS.Bonus = NS.Bonus or {}
local Bonus = NS.Bonus

Bonus.ORC_RACE_ID = 3
Bonus.INSPIRATION_BOOST_SKILL_ID = 72
Bonus.POINTS_PER_STAGE = 15
Bonus.MAX_STAGES = 3

local cache, cachedAt
local CACHE_SECONDS = 5

-- { multiplier = 1.x, parts = { { name, percent } } } for the current character.
function Bonus.Detect()
    local now = NS.Core.Now()
    if cache and cachedAt and now - cachedAt < CACHE_SECONDS then return cache end
    local parts = {}
    if IsESOPlusSubscriber and IsESOPlusSubscriber() then
        parts[#parts + 1] = { name = "ESO Plus", percent = 10 }
    end
    if GetUnitRaceId and GetUnitRaceId("player") == Bonus.ORC_RACE_ID then
        parts[#parts + 1] = { name = "Orc Craftsman", percent = 10 }
    end
    local points = GetNumPointsSpentOnChampionSkill and GetNumPointsSpentOnChampionSkill(Bonus.INSPIRATION_BOOST_SKILL_ID) or 0
    local stages = math.min(Bonus.MAX_STAGES, math.floor((points or 0) / Bonus.POINTS_PER_STAGE))
    if stages > 0 then
        parts[#parts + 1] = { name = string.format("Inspiration Boost (%d of %d stages)", stages, Bonus.MAX_STAGES), percent = 10 * stages }
    end
    local total = 0
    for _, p in ipairs(parts) do total = total + p.percent end
    cache, cachedAt = { multiplier = 1 + total / 100, parts = parts, percent = total }, now
    return cache
end

function Bonus.Multiplier() return Bonus.Detect().multiplier end

function Bonus.Reset() cache = nil end

-- "ESO Plus +10%, Inspiration Boost (3 of 3 stages) +30% = +40%" or "none".
function Bonus.Describe()
    local d = Bonus.Detect()
    if #d.parts == 0 then return "none (no ESO Plus, not an Orc, no Inspiration Boost points)" end
    local out = {}
    for _, p in ipairs(d.parts) do out[#out + 1] = string.format("%s +%d%%", p.name, p.percent) end
    return table.concat(out, ", ") .. string.format(" = +%d%%", d.percent)
end
