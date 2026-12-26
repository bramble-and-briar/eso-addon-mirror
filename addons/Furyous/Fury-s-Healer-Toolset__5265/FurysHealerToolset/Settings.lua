-- Fury's Healer Toolset - settings page (Settings > Addons > Fury's Healer Toolset). The boxes every role has come
-- from LibFury (Options.lua and Hud.lua there).

local HT = FurysHealerToolset

-- More facts (information only): one switch per line. Fight summary lines need the summary on;
-- the mundus line shows in Setup check.
local FACTS = {
    { "xBurst", "BURST" }, { "xFirst", "FIRST" }, { "xOffBalance", "OB" }, { "xEnchant", "ENCH" },
    { "xStacks", "STACKS" }, { "xArmor", "ARMOR" }, { "xReach", "REACH" }, { "xSpike", "SPIKE" },
    { "xUlt", "ULT" }, { "xBig", "BIG" }, { "xMundus", "MUNDUS" },
}
HT.FACTS = FACTS
local function FactSwitches()
    local list = {}
    for _, f in ipairs(FACTS) do
        list[#list + 1] = HT.Switch(f[1], GetString(_G["SI_FURYSHEALERTOOLSET_XS_" .. f[2]]),
            GetString(_G["SI_FURYSHEALERTOOLSET_XS_" .. f[2] .. "_TIP"]),
            f[1] ~= "xMundus" and HT.Off("fightsOn") or nil)
    end
    return list
end

function HT.SettingsPage()
    return HT.PageOptions(SI_FURYSHEALERTOOLSET_SETTINGS_INTRO, nil, HT.FightsBox(nil, nil,
        { heading = GetString(SI_FURYSHEALERTOOLSET_X_HEADING), unpack(FactSwitches()) },
        { heading = GetString(SI_FURYSHEALERTOOLSET_PLAYERS), HT.NamesOption() }))
end
