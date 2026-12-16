SUI = SUI or {}

SUI.RedirectGroups = {
    {
        id = "classIcons",
        name = "Color Class Icons (Keyboard & Gamepad)",
        tooltip = "Replaces standard (32x32) and gamepad (64x64) class icons with custom colored versions.",
        redirects = {
            { "esoui/art/icons/class/class_dragonknight.dds", "ShogrinUI/esouiart/dragonknight32.dds" },
            { "esoui/art/icons/class/class_necromancer.dds", "ShogrinUI/esouiart/necro32.dds" },
            { "esoui/art/icons/class/class_nightblade.dds", "ShogrinUI/esouiart/nightblade32.dds" },
            { "esoui/art/icons/class/class_sorcerer.dds", "ShogrinUI/esouiart/sorc32.dds" },
            { "esoui/art/icons/class/class_templar.dds", "ShogrinUI/esouiart/templar32.dds" },
            { "esoui/art/icons/class/class_warden.dds", "ShogrinUI/esouiart/warden32.dds" },
            { "esoui/art/icons/class/class_arcanist.dds", "ShogrinUI/esouiart/arcanist32.dds" },
            { "esoui/art/icons/class/gamepad/gp_class_dragonknight.dds", "ShogrinUI/esouiart/gpdragonknight.dds" },
            { "esoui/art/icons/class/gamepad/gp_class_necromancer.dds", "ShogrinUI/esouiart/gpnecro.dds" },
            { "esoui/art/icons/class/gamepad/gp_class_nightblade.dds", "ShogrinUI/esouiart/gpnightblade.dds" },
            { "esoui/art/icons/class/gamepad/gp_class_sorcerer.dds", "ShogrinUI/esouiart/gpsorc.dds" },
            { "esoui/art/icons/class/gamepad/gp_class_templar.dds", "ShogrinUI/esouiart/gptemplar.dds" },
            { "esoui/art/icons/class/gamepad/gp_class_warden.dds", "ShogrinUI/esouiart/gpwarden.dds" },
            { "esoui/art/icons/class/gamepad/gp_class_arcanist.dds", "ShogrinUI/esouiart/arcanist64.dds" },
        },
    },
    {
        id = "allianceBadges",
        name = "Color Alliance Badges",
        tooltip = "Replaces social (32x32) and stats (64x64) icons.",
        redirects = {
            { "esoui/art/contacts/social_allianceicon_aldmeri.dds", "ShogrinUI/esouiart/aldmeri32.dds" },
            { "esoui/art/contacts/social_allianceicon_daggerfall.dds", "ShogrinUI/esouiart/daggerfall32.dds" },
            { "esoui/art/contacts/social_allianceicon_ebonheart.dds", "ShogrinUI/esouiart/ebonheart32.dds" },
            { "esoui/art/stats/alliancebadge_aldmeri.dds", "ShogrinUI/esouiart/aldmeri64.dds" },
            { "esoui/art/stats/alliancebadge_daggerfall.dds", "ShogrinUI/esouiart/daggerfall64.dds" },
            { "esoui/art/stats/alliancebadge_ebonheart.dds", "ShogrinUI/esouiart/ebonheart64.dds" },
        },
    },
    {
        id = "alliancecaptureBadges",
        name = "Alliance Capture Badges",
        tooltip = "Replaces AvA capture icon (128x128) alliance badges. (CyrHud users turn off for base game icons)",
        redirects = {
            { "esoui/art/ava/avacapturebar_alliancebadge_aldmeri.dds", "ShogrinUI/esouiart/aldmeri128.dds" },
            { "esoui/art/ava/avacapturebar_alliancebadge_daggerfall.dds", "ShogrinUI/esouiart/daggerfall128.dds" },
            { "esoui/art/ava/avacapturebar_alliancebadge_ebonheart.dds", "ShogrinUI/esouiart/ebonheart128.dds" },
        },
    },
    {
        id = "championIcons",
        name = "Color Champion Logos",
        tooltip = "Replaces standard and gamepad Champion Point icons.",
        redirects = {
            { "esoui/art/champion/champion_icon_32.dds", "ShogrinUI/esouiart/cpsmall.dds" },
            { "esoui/art/champion/gamepad/gp_champion_icon.dds", "esoui/art/mainmenu/menubar_champion_up.dds" },
            { "esoui/art/champion/champion_icon.dds", "esoui/art/mainmenu/menubar_champion_up.dds" },
        },
    },
    {
        id = "guildIcons",
        name = "Guild Trader & Keep Ownership Icons",
        tooltip = "Replaces standard and gamepad guild trader and keep ownership icons.",
        redirects = {
            { "esoui/art/guild/ownership_icon_guildtrader.dds", "ShogrinUI/esouiart/guildtrader128.dds" },
            { "esoui/art/guild/gamepad/gp_ownership_icon_guildtrader.dds", "ShogrinUI/esouiart/guildtrader64.dds" },
            { "esoui/art/guild/ownership_icon_keep.dds", "ShogrinUI/esouiart/alliancewarowned.dds" },
        },
    },
    {
        id = "notificationIcons",
        name = "Notification Icons",
        tooltip = "Replaces guild, collections, leaderboard, daily login, gift, friend, and Mara notification icons.",
        redirects = {
            { "esoui/art/notifications/notificationicon_guild.dds", "ShogrinUI/esouiart/trialliance.dds" },
            { "esoui/art/notifications/notificationicon_collections.dds", "ShogrinUI/esouiart/collections64.dds" },
            { "esoui/art/notifications/notificationicon_leaderboard.dds", "ShogrinUI/esouiart/leaderboard32.dds" },
            { "esoui/art/notifications/notificationicon_dailyloginrewards.dds", "ShogrinUI/esouiart/notificationdailyreward64.dds" },
            { "esoui/art/notifications/notificationicon_gift.dds", "ShogrinUI/esouiart/notificationgift32.dds" },
            { "esoui/art/notifications/notificationicon_friend.dds", "ShogrinUI/esouiart/notificationfriend32.dds" },
            { "esoui/art/notifications/notificationicon_mara.dds", "ShogrinUI/esouiart/notificationmara32.dds" },
        },
    },
    {
        id = "mailAndInventoryIcons",
        name = "Mail & New Item Icons",
        tooltip = "Replaces system mail and new inventory item icons.",
        redirects = {
            { "esoui/art/mail/mail_systemicon.dds", "ShogrinUI/esouiart/mail_system.dds" },
            { "esoui/art/inventory/newitem_icon.dds", "ShogrinUI/esouiart/newicon.dds" },
        },
    },
}
