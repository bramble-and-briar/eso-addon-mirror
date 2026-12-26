-- Fury's Tank Toolset - settings page (Settings > Addons > Fury's Tank Toolset). The boxes every role has come
-- from LibFury (Options.lua and Hud.lua there).

local TT = FurysTankTools

function TT.SettingsPage()
    return TT.PageOptions(SI_FURYSTANKTOOLS_TOOLS_FOR_TANKS_FTANK_OPENS_THE, nil, TT.FightsBox({
        TT.Switch("fightOffPvP", GetString(SI_FURYSTANKTOOLS_NO_FIGHT_TRACKING_IN_PVP),
            GetString(SI_FURYSTANKTOOLS_TURNS_ALL_FIGHT_TRACKING_THE_TANK), TT.Off("fightsOn")) },
        nil, { heading = GetString(SI_LIBFURY_SHOW_PLAYERS_AS), TT.NamesOption() }))
end
