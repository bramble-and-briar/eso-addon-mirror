ZO_CreateStringId("SI_ACUR_TITLE", "Antiquity Curator")
ZO_CreateStringId("SI_BINDING_NAME_ACUR_TOGGLE", "Open the leads list")

-- Window
ZO_CreateStringId("SI_ACUR_SEARCH_DEFAULT", "Search name, zone or reward")
ZO_CreateStringId("SI_ACUR_HINT", "Click: track on map  -  Right-click: more")
ZO_CreateStringId("SI_ACUR_EMPTY", "No lead matches this filter.")
ZO_CreateStringId("SI_ACUR_SUMMARY", "<<1>> <<1[lead/leads]>>  ·  <<2>> within <<4>> <<4[day/days]>>  ·  <<3>> more within <<5>> <<5[day/days]>>")

-- Columns
ZO_CreateStringId("SI_ACUR_COL_NAME", "Antiquity")
ZO_CreateStringId("SI_ACUR_COL_ZONE", "Zone")
ZO_CreateStringId("SI_ACUR_COL_EXPIRES", "Expires")
ZO_CreateStringId("SI_ACUR_COL_REWARD", "Reward")
ZO_CreateStringId("SI_ACUR_COL_DONE", "Done")

-- Cells
ZO_CreateStringId("SI_ACUR_ANY_ZONE", "Any zone")
ZO_CreateStringId("SI_ACUR_EXPIRED", "Expired")
ZO_CreateStringId("SI_ACUR_NO_EXPIRY", "No expiry")
ZO_CreateStringId("SI_ACUR_CODEX_PROGRESS", "<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_GOLD", "<<1>> gold")
ZO_CreateStringId("SI_ACUR_FRAGMENT_OF", "<<3>> <<1>>/<<2>>")

-- Reward kinds
ZO_CreateStringId("SI_ACUR_REWARD_FURNISHING", "Furnishing")
ZO_CreateStringId("SI_ACUR_REWARD_TREASURE", "Treasure")
ZO_CreateStringId("SI_ACUR_REWARD_MYTHIC", "Mythic")
ZO_CreateStringId("SI_ACUR_REWARD_GEAR", "Gear")
ZO_CreateStringId("SI_ACUR_REWARD_MOTIF", "Motif")
ZO_CreateStringId("SI_ACUR_REWARD_RECIPE", "Recipe")
ZO_CreateStringId("SI_ACUR_REWARD_COLLECTIBLE", "Collectible")
ZO_CreateStringId("SI_ACUR_REWARD_CURRENCY", "Currency")
ZO_CreateStringId("SI_ACUR_REWARD_OTHER", "Other")
ZO_CreateStringId("SI_ACUR_REWARD_NONE", "None")
ZO_CreateStringId("SI_ACUR_REWARD_LIST", "One of several rewards")

-- Filters
ZO_CreateStringId("SI_ACUR_FILTER_ALL", "All leads")
ZO_CreateStringId("SI_ACUR_FILTER_ZONE", "Scryable in this zone")
ZO_CreateStringId("SI_ACUR_FILTER_EXPIRING", "Expiring soon")
ZO_CreateStringId("SI_ACUR_FILTER_FURNISHING", "Furnishings")
ZO_CreateStringId("SI_ACUR_FILTER_TREASURE", "Treasures")
ZO_CreateStringId("SI_ACUR_FILTER_MOTIFS", "Motifs")
ZO_CreateStringId("SI_ACUR_FILTER_FRAGMENTS", "Set fragments")
ZO_CreateStringId("SI_ACUR_FILTER_NEVER", "Never dug up")

-- Tooltip
ZO_CreateStringId("SI_ACUR_TT_SET", "Fragment of <<1>> (<<2>>/<<3>> found)")
ZO_CreateStringId("SI_ACUR_TT_REWARD", "Reward: <<1>>")
ZO_CreateStringId("SI_ACUR_TT_PROGRESS", "Scrying in progress: <<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_TT_SKILL_LOW", "(scrying skill too low)")
ZO_CreateStringId("SI_ACUR_TT_LORE", "Codex: <<1>>/<<2>> entries")
ZO_CreateStringId("SI_ACUR_TT_RECOVERED", "Recovered <<1>> <<1[time/times]>>")

-- Row menu
ZO_CreateStringId("SI_ACUR_MENU_TRACK", "Track and show on map")
ZO_CreateStringId("SI_ACUR_MENU_SCRY", "Scry now")

-- Chat
ZO_CreateStringId("SI_ACUR_CHAT_EXPIRING", "<<1>> (<<2>>): <<3>> left")
ZO_CreateStringId("SI_ACUR_CHAT_NO_JOURNAL", "Antiquity Curator: could not add the Journal tab, using the floating window (<<1>>)")
ZO_CreateStringId("SI_ACUR_CHAT_NONE_EXPIRING", "No lead expires within <<1>> <<1[day/days]>>.")

-- Reminders. The band words come in coloured as <<2>> (or <<3>>).
ZO_CreateStringId("SI_ACUR_BAND_VERY_SOON", "very soon")
ZO_CreateStringId("SI_ACUR_BAND_SOON", "soon")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN", "<<1>>: <<2>>. Type /curator to see your leads.")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN_CLAUSE", "<<1>> <<1[lead/leads]>> expiring <<2>>")
ZO_CreateStringId("SI_ACUR_REMIND_SHORT_CLAUSE", "<<1>> <<2>>")
-- <<1>> the counts, <<2>> how many leads they add up to, <<3>> the time left on the first to expire.
ZO_CreateStringId("SI_ACUR_REMIND_EARLIEST", "<<1>> (<<2[in/earliest in]>> <<3>>)")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE", "<<1>>: <<2>> <<2[lead/leads]>>")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE_CLAUSE", "<<1>> expiring <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ONE", "<<1>> expires <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_COUNT", "<<1>> <<1[lead/leads]>> <<1[expires/expire]>> <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_ONE", "<<1>>: <<2>> expires <<3>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_COUNT", "<<1>>: <<2>> <<2[lead/leads]>> <<2[expires/expire]>> <<3>>")

-- Settings
ZO_CreateStringId("SI_ACUR_SET_EXPIRY", "Expiry")
ZO_CreateStringId("SI_ACUR_SET_URGENT", "Very soon/urgent within (days)")
ZO_CreateStringId("SI_ACUR_SET_URGENT_TT", "Leads with less time left than this show in red, and reminders say they expire very soon.")
ZO_CreateStringId("SI_ACUR_SET_SOON", "Soon within (days)")
ZO_CreateStringId("SI_ACUR_SET_SOON_TT", "Leads with less time left than this show in yellow and appear under Expiring soon, and reminders say they expire soon.")
ZO_CreateStringId("SI_ACUR_SET_REMINDERS", "Reminders")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN", "Chat message at login")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN_TT", "At login, one chat line counting the leads that expire very soon or soon. A /reloadui does not repeat it.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE", "Chat message on arriving in a zone")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_TT", "The first time each session you arrive in a zone where you hold leads, one chat line counting them. Leads scryable in any zone are left out.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY", "Only zones with leads expiring soon")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY_TT", "Skip the zone message unless one of the zone's leads expires very soon or soon.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER", "Centre-screen warning for leads expiring very soon")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER_TT", "At login, and the first time each session you arrive in a zone, a warning in the middle of the screen when leads there expire very soon.")
ZO_CreateStringId("SI_ACUR_SET_WINDOW", "Window")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL", "Open in the Journal")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL_TT", "/curator and the keybind open the Antiquity Curator tab in the Journal. Off, or in gamepad mode, they open the floating window instead.")
ZO_CreateStringId("SI_ACUR_SET_LOCK", "Lock window position")
ZO_CreateStringId("SI_ACUR_SET_RESET_POS", "Reset position")
