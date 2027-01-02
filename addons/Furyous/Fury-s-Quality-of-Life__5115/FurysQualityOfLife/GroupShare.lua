-- Fury's Quality of Life - sharing your damage and healing per second with your group. LibGroupCombatStats (optional)
-- does the sending; naming DPS and HPS starts it, and only a reload ends it. The Run scorecard of others shows them.

local QOL = FurysQualityOfLife

local sending = false   -- the library refuses a second registration under the same name

function QOL.CanShareNumbers() return LibGroupCombatStats ~= nil end

function QOL.RefreshGroupShare()
    if sending or not QOL.SV().shareNumbers or not QOL.CanShareNumbers() then return end
    sending = true
    LibGroupCombatStats.RegisterAddon(QOL.name .. "GroupShare", { "DPS", "HPS" })
end
