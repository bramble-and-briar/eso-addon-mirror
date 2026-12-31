-- Words follow the game's German client: Spur, spähen, erspähbar, ausgraben,
-- Chatnachricht, Reiter, and Ihr/Euch for the player.

ZO_CreateStringId("SI_ACUR_TITLE", "Antiquity Curator")
ZO_CreateStringId("SI_BINDING_NAME_ACUR_TOGGLE", "Spurenliste öffnen")

-- Window
ZO_CreateStringId("SI_ACUR_SEARCH_DEFAULT", "Name, Gebiet oder Belohnung")
ZO_CreateStringId("SI_ACUR_HINT", "Klick: auf Karte verfolgen  -  Rechtsklick: Menü")
ZO_CreateStringId("SI_ACUR_EMPTY", "Keine Spur passt zu diesem Filter.")
ZO_CreateStringId("SI_ACUR_SUMMARY", "<<1>> <<1[Spur/Spuren]>>  ·  <<2>> binnen <<4>> <<4[Tag/Tagen]>>  ·  <<3>> weitere binnen <<5>> <<5[Tag/Tagen]>>")
ZO_CreateStringId("SI_ACUR_SUMMARY_HIDDEN", "<<1>> verborgen")

-- Columns. The other headers are the game's own strings (UI.xml).
ZO_CreateStringId("SI_ACUR_COL_EXPIRES", "Läuft ab")
ZO_CreateStringId("SI_ACUR_COL_DONE", "Funde")

-- Cells
ZO_CreateStringId("SI_ACUR_EXPIRED", "Abgelaufen")
ZO_CreateStringId("SI_ACUR_NO_EXPIRY", "Unbegrenzt")
ZO_CreateStringId("SI_ACUR_CODEX_PROGRESS", "<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_FRAGMENT_OF", "<<3>> <<1>>/<<2>>")

-- Reward
ZO_CreateStringId("SI_ACUR_REWARD_LIST", "Eine von mehreren")

-- Filters
ZO_CreateStringId("SI_ACUR_FILTER_ZONE", "In diesem Gebiet erspähbar")
ZO_CreateStringId("SI_ACUR_FILTER_EXPIRING", "Laufen bald ab")
ZO_CreateStringId("SI_ACUR_FILTER_NEVER", "Nie ausgegraben")
ZO_CreateStringId("SI_ACUR_HIDE_SKILL_LOW", "Zu schwierige Spuren verbergen")

-- Tooltip
ZO_CreateStringId("SI_ACUR_TT_SET", "Antiquitätsset-Fragment: <<1>> (<<2>>/<<3>> gefunden)")
ZO_CreateStringId("SI_ACUR_TT_REWARD", "Belohnung: <<1>>")
ZO_CreateStringId("SI_ACUR_TT_PROGRESS", "Spähfortschritt: <<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_TT_SKILL_LOW", "(Fertigkeitsstufe zu niedrig)")
ZO_CreateStringId("SI_ACUR_TT_RECOVERED", "<<1>>-mal ausgegraben")

-- Row menu
ZO_CreateStringId("SI_ACUR_MENU_TRACK", "Verfolgen und auf der Karte zeigen")

-- Chat
ZO_CreateStringId("SI_ACUR_CHAT_EXPIRING", "<<1>> (<<2>>): noch <<3>>")
ZO_CreateStringId("SI_ACUR_CHAT_NO_JOURNAL", "Der Reiter konnte nicht zum Tagebuch hinzugefügt werden, stattdessen wird das schwebende Fenster verwendet (<<1>>)")
ZO_CreateStringId("SI_ACUR_CHAT_NONE_EXPIRING", "Keine Spur läuft binnen <<1>> <<1[Tag/Tagen]>> ab.")

-- Help: what each /curator command does, shown after its name.
ZO_CreateStringId("SI_ACUR_HELP_OPEN", "die Spurenliste öffnen (Reiter im Tagebuch oder Fenster)")
ZO_CreateStringId("SI_ACUR_HELP_WINDOW", "das schwebende Fenster öffnen oder schließen")
ZO_CreateStringId("SI_ACUR_HELP_EXPIRING", "bald ablaufende Spuren im Chat auflisten")
ZO_CreateStringId("SI_ACUR_HELP_SETTINGS", "die Einstellungen öffnen")

-- Reminders. The band words come in coloured as <<2>> (or <<3>>).
ZO_CreateStringId("SI_ACUR_BAND_VERY_SOON", "sehr bald")
ZO_CreateStringId("SI_ACUR_BAND_SOON", "bald")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN", "<<1>>. Gebt /curator ein, um Eure Spuren zu sehen.")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN_CLAUSE", "<<1>> <<1[Spur läuft/Spuren laufen]>> <<2>> ab")
ZO_CreateStringId("SI_ACUR_REMIND_SHORT_CLAUSE", "<<1>> <<2>>")
-- <<1>> the counts, <<2>> how many leads they add up to, <<3>> the time left on the first to expire.
ZO_CreateStringId("SI_ACUR_REMIND_EARLIEST", "<<1>> (<<2[noch/die erste noch]>> <<3>>)")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE", "<<1>>: <<2>> <<2[Spur/Spuren]>>")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE_CLAUSE", "<<1>> <<1[läuft/laufen]>> <<2>> ab")
ZO_CreateStringId("SI_ACUR_WARN_ONE", "<<1>> läuft <<2>> ab")
ZO_CreateStringId("SI_ACUR_WARN_COUNT", "<<1>> <<1[Spur läuft/Spuren laufen]>> <<2>> ab")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_ONE", "<<1>>: <<2>> läuft <<3>> ab")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_COUNT", "<<1>>: <<2>> <<2[Spur läuft/Spuren laufen]>> <<3>> ab")

-- Settings
ZO_CreateStringId("SI_ACUR_SET_EXPIRY", "Ablaufzeit")
ZO_CreateStringId("SI_ACUR_SET_URGENT", "Sehr bald/dringend: weniger als (Tage)")
ZO_CreateStringId("SI_ACUR_SET_URGENT_TT", "Spuren, denen weniger Zeit als hier eingestellt bleibt, werden rot angezeigt, und Erinnerungen melden, dass sie sehr bald ablaufen.")
ZO_CreateStringId("SI_ACUR_SET_SOON", "Bald: weniger als (Tage)")
ZO_CreateStringId("SI_ACUR_SET_SOON_TT", "Spuren, denen weniger Zeit als hier eingestellt bleibt, werden gelb angezeigt und erscheinen im Filter „Laufen bald ab“, und Erinnerungen melden, dass sie bald ablaufen.")
ZO_CreateStringId("SI_ACUR_SET_REMINDERS", "Erinnerungen")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN", "Chatnachricht beim Einloggen")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN_TT", "Beim Einloggen nennt eine Chatnachricht die Anzahl der Spuren, die sehr bald oder bald ablaufen. Nach /reloadui wird sie nicht wiederholt.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE", "Chatnachricht beim Betreten eines Gebiets")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_TT", "Wenn Ihr in einer Sitzung zum ersten Mal ein Gebiet betretet, für das Ihr Spuren besitzt, nennt eine Chatnachricht deren Anzahl. Spuren, die in jedem Gebiet erspähbar sind, werden nicht mitgezählt.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY", "Nur wenn dort Spuren bald ablaufen")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY_TT", "Keine Gebietsnachricht, es sei denn, mindestens eine Spur des Gebiets läuft sehr bald oder bald ab.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER", "Warnung in der Bildmitte")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER_TT", "Beim Einloggen und beim ersten Betreten eines Gebiets in jeder Sitzung erscheint eine Warnung in der Bildmitte, wenn dort Spuren sehr bald ablaufen.")
ZO_CreateStringId("SI_ACUR_SET_WINDOW", "Fenster")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL", "Im Tagebuch öffnen")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL_TT", "/curator und die zugewiesene Taste öffnen den Reiter „Antiquity Curator“ im Tagebuch. Ist die Option deaktiviert oder der Controller-Modus aktiv, öffnen sie stattdessen das schwebende Fenster.")
ZO_CreateStringId("SI_ACUR_SET_LOCK", "Fensterposition fixieren")
