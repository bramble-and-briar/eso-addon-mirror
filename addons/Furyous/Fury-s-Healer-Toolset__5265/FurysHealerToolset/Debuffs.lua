-- Fury's Healer Toolset - Enemy debuffs
-- The debuffs on the boss and on your current target, each with the enemy's name and the seconds
-- left. What shows: every Major or Minor debuff the game names and every debuff you put on them
-- yourself, plus the debuffs your own bars give that are missing (a red x). No list to keep up:
-- the names come from the game. The game hides some effects other players apply, so a few rows
-- may show only your own.
--   green  from you          blue  from someone else          gold  under 3 seconds left
--   red x  a debuff of yours that is not on it
-- 2026.12.21.14: the box is drawn by LibFury.RoleBox, the piece Fury's role toolsets share, so
-- with more than one toolset installed the box shows once.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Debuffs"
local skills, skillsAt = nil, 0       -- your bars, read again when they change (nil = read now)
local listening = false

local function Skills()
    local _, current = HT.Fight.Current()
    if current then return current end
    -- read again every 10 s: swapping one skill sends no "all bars" event
    local now = GetFrameTimeMilliseconds()
    if not skills or now - skillsAt > 10000 then skills, skillsAt = HT.Skills.Cached(), now end
    return skills
end

local Box = LibFury.RoleBox.Debuffs({
    name = NAME, role = "healer", T = HT.Theme,
    on = function() return HT.SV().debOn == true end,
    when = function() return HT.WhenOk("deb") end,
    moving = function() return HT.SV().moving == true end,
    makeBox = function(name) return HT.MakeBox(name, "debX", "debY", "debScale") end,
    label = HT.Label,
    own = function()
        local own = {}
        for _, row in ipairs(Skills().rows) do
            if row.kind == "debuff" then own[row.name] = true end
        end
        return own
    end,
})

local function Refresh()
    local want = HT.SV().debOn == true
    if want and not listening then
        listening = true
        skills = nil
        LibFury.Fight.On(NAME, "bars", function() skills = nil end)
    elseif not want and listening then
        listening = false
        LibFury.Fight.Off(NAME, "bars")
    end
    Box()
end
HT.OnRefresh(Refresh)
