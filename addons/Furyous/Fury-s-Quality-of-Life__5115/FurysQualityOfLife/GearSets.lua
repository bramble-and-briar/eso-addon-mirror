-- Fury's Quality of Life: gear sets at the bank, so nobody needs the whole Armory Toolset for this
-- one feature: the gear sets, carry kits and
-- groups of LibFury (LibFury.Gear), with the small side window at the bank (Wear, Take out, Store),
-- the right-click Add to a gear set and Gear keys 1 to 5. The same list Fury's Armory Toolset shows,
-- when it is installed.
local QOL = FurysQualityOfLife
local Gear = LibFury.Gear

local function S() return QOL.SV() end

function QOL.GearSetsOn() return S().gearSetsBank == true end

-- The settings switch.
function QOL.RefreshGearSets()
    Gear:HostChanged()
    if QOL.GearSetsOn() and Gear.Opts().side and #Gear.OpenBags() > 0 then Gear.ShowSide("bank") end
end

function QOL.InitGearSets()
    Gear:AddHost({
        name = "Quality of Life",
        T = QOL.Theme,
        active = QOL.GearSetsOn,
        chat = function(text) QOL.Msg(text, "gearsets") end,
    })
end
