-- Fury's Quality of Life: gear sets at the bank (2026.12.22.09).
-- Albert ("I would like this in QoL ... I don't want people to have to get the whole armory addon
-- just for this feature"): the gear sets, carry kits and groups of LibFury (LibFury.Gear), with
-- the small side window at the bank (Wear, Take out, Store), the right-click Add to a gear set and
-- Gear keys 1 to 5. The same list Fury's Armory Toolset shows, when it is installed. The work and
-- the windows are LibFury's; this file only turns it on and off. Off means off: LibFury listens to
-- nothing while no addon has it on.
local QOL = FurysQualityOfLife
local Gear = LibFury.Gear

local function S() return QOL.SV() end

function QOL.GearSetsOn() return S().gearSets == true end

-- The settings switch.
function QOL.RefreshGearSets()
    Gear:HostChanged()
    if QOL.GearSetsOn() and Gear.Opts().side and #Gear.OpenBags() > 0 then Gear.ShowSide("bank") end
end

function QOL.InitGearSets()
    Gear:AddHost({
        name = "Quality of Life",
        T = QOL.Theme,
        active = function() return S().gearSets == true end,
        chat = function(text) QOL.Msg(text, "gearsets") end,
    })
end
