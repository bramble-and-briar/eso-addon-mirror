-- Fury's DPS Toolset - settings page (Settings > Addons > Fury's DPS Toolset). The boxes every role has come from
-- LibFury (Options.lua and Hud.lua there).

local DT = FurysDPSToolset

function DT.SettingsPage()
    local heavy = DT.Switch("heavyBuild", GetString(SI_FURYSDPSTOOLSET_HEAVY_BUILD), GetString(SI_FURYSDPSTOOLSET_HEAVY_BUILD_TIP))
    local bossDamage = DT.Switch("bossDmgOnly", GetString(SI_FURYSDPSTOOLSET_BOSS_DMG), GetString(SI_FURYSDPSTOOLSET_BOSS_DMG_TIP))
    return DT.PageOptions(SI_FURYSDPSTOOLSET_SETTINGS_INTRO, heavy, DT.FightsBox({ bossDamage }))
end
