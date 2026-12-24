-- Fury's Healer Toolset - Set timers
-- One line for each set you wear whose bonus has a cooldown ("once every N seconds"): ready, or
-- the seconds until it can fire again, counted from the last time the game showed it fire (an
-- effect or a combat event of yours with the set's own name). No set list: what you wear and the
-- game's own set text decide what shows. The cooldown is read from English set text; on other
-- game clients a line shows how long ago the set last fired instead.
-- 2026.12.21.14: the box is drawn by LibFury.RoleBox, the piece Fury's role toolsets share, so
-- with more than one toolset installed the box shows once.

local HT = FurysHealerToolset

HT.OnRefresh(LibFury.RoleBox.Sets({
    name = "FurysHealerToolset_Sets", role = "healer", T = HT.Theme,
    on = function() return HT.SV().setsOn == true end,
    when = function() return HT.WhenOk("sets") end,
    moving = function() return HT.SV().moving == true end,
    makeBox = function(name) return HT.MakeBox(name, "setsX", "setsY", "setsScale") end,
    label = HT.Label,
    -- 2026.12.23.02 (full review C1): the shared copy, read again only when bars or gear changed.
    -- The full scan (7 ms) ran each time LibFury's box asked.
    sets = function() return HT.Skills.Cached().timedSets end,
}))
