-- Words follow the game's French client: piste, fouilles, fouillable, déterrer,
-- message de discussion. As there, a no-break space goes before ":" and inside « ».

ZO_CreateStringId("SI_ACUR_TITLE", "Antiquity Curator")
ZO_CreateStringId("SI_BINDING_NAME_ACUR_TOGGLE", "Ouvrir la liste des pistes")

-- Window
ZO_CreateStringId("SI_ACUR_SEARCH_DEFAULT", "Nom, zone ou récompense")
ZO_CreateStringId("SI_ACUR_HINT", "Clic : suivre sur la carte  -  Clic droit : menu")
ZO_CreateStringId("SI_ACUR_EMPTY", "Aucune piste ne correspond à ce filtre.")
ZO_CreateStringId("SI_ACUR_SUMMARY", "<<1>> <<1[piste/pistes]>>  ·  <<2>> sous <<4>> <<4[jour/jours]>>  ·  <<3>> de plus sous <<5>> <<5[jour/jours]>>")
ZO_CreateStringId("SI_ACUR_SUMMARY_HIDDEN", "<<1>> <<1[cachée/cachées]>>")

-- Columns. The other headers are the game's own strings (UI.xml).
ZO_CreateStringId("SI_ACUR_COL_EXPIRES", "Expire")
ZO_CreateStringId("SI_ACUR_COL_DONE", "Faites")

-- Cells
ZO_CreateStringId("SI_ACUR_EXPIRED", "Expirée")
ZO_CreateStringId("SI_ACUR_NO_EXPIRY", "Sans limite")
ZO_CreateStringId("SI_ACUR_CODEX_PROGRESS", "<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_FRAGMENT_OF", "<<3>> <<1>>/<<2>>")

-- Reward
ZO_CreateStringId("SI_ACUR_REWARD_LIST", "Plusieurs possibles")

-- Filters
ZO_CreateStringId("SI_ACUR_FILTER_ZONE", "Fouillables dans cette zone")
ZO_CreateStringId("SI_ACUR_FILTER_EXPIRING", "Expirent bientôt")
ZO_CreateStringId("SI_ACUR_FILTER_NEVER", "Jamais déterrées")
ZO_CreateStringId("SI_ACUR_HIDE_SKILL_LOW", "Cacher si compétence trop faible")

-- Tooltip
ZO_CreateStringId("SI_ACUR_TT_SET", "Fragment d'ensemble d'antiquité : <<1>> (<<2>>/<<3>> trouvés)")
ZO_CreateStringId("SI_ACUR_TT_REWARD", "Récompense : <<1>>")
ZO_CreateStringId("SI_ACUR_TT_PROGRESS", "Fouilles en cours : <<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_TT_SKILL_LOW", "(compétence de fouilles trop faible)")
ZO_CreateStringId("SI_ACUR_TT_RECOVERED", "Déterrée <<1>> fois")

-- Row menu
ZO_CreateStringId("SI_ACUR_MENU_TRACK", "Suivre et montrer sur la carte")

-- Chat
ZO_CreateStringId("SI_ACUR_CHAT_EXPIRING", "<<1>> (<<2>>) : encore <<3>>")
ZO_CreateStringId("SI_ACUR_CHAT_NO_JOURNAL", "Impossible d'ajouter l'onglet au Journal, la fenêtre flottante est utilisée (<<1>>)")
ZO_CreateStringId("SI_ACUR_CHAT_NONE_EXPIRING", "Aucune piste n'expire d'ici <<1>> <<1[jour/jours]>>.")

-- Help: what each /curator command does, shown after its name.
ZO_CreateStringId("SI_ACUR_HELP_OPEN", "ouvrir la liste des pistes (onglet du Journal, ou fenêtre)")
ZO_CreateStringId("SI_ACUR_HELP_WINDOW", "ouvrir ou fermer la fenêtre flottante")
ZO_CreateStringId("SI_ACUR_HELP_EXPIRING", "lister dans la discussion les pistes qui expirent bientôt")
ZO_CreateStringId("SI_ACUR_HELP_SETTINGS", "ouvrir les réglages")

-- Reminders. The band words come in coloured as <<2>> (or <<3>>).
ZO_CreateStringId("SI_ACUR_BAND_VERY_SOON", "très bientôt")
ZO_CreateStringId("SI_ACUR_BAND_SOON", "bientôt")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN", "<<1>>. Tapez /curator pour voir vos pistes.")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN_CLAUSE", "<<1>> <<1[piste/pistes]>> <<1[expire/expirent]>> <<2>>")
ZO_CreateStringId("SI_ACUR_REMIND_SHORT_CLAUSE", "<<1>> <<2>>")
-- <<1>> the counts, <<2>> how many leads they add up to, <<3>> the time left on the first to expire.
ZO_CreateStringId("SI_ACUR_REMIND_EARLIEST", "<<1>> (<<2[dans/la première dans]>> <<3>>)")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE", "<<1>> : <<2>> <<2[piste/pistes]>>")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE_CLAUSE", "<<1>> <<1[expire/expirent]>> <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ONE", "<<1>> expire <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_COUNT", "<<1>> <<1[piste/pistes]>> <<1[expire/expirent]>> <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_ONE", "<<1>> : <<2>> expire <<3>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_COUNT", "<<1>> : <<2>> <<2[piste/pistes]>> <<2[expire/expirent]>> <<3>>")

-- Settings
ZO_CreateStringId("SI_ACUR_SET_EXPIRY", "Expiration")
ZO_CreateStringId("SI_ACUR_SET_URGENT", "Très bientôt/urgent : moins de (jours)")
ZO_CreateStringId("SI_ACUR_SET_URGENT_TT", "Les pistes auxquelles il reste moins de temps que cela s'affichent en rouge, et les rappels disent qu'elles expirent très bientôt.")
ZO_CreateStringId("SI_ACUR_SET_SOON", "Bientôt : moins de (jours)")
ZO_CreateStringId("SI_ACUR_SET_SOON_TT", "Les pistes auxquelles il reste moins de temps que cela s'affichent en jaune et apparaissent dans le filtre « Expirent bientôt », et les rappels disent qu'elles expirent bientôt.")
ZO_CreateStringId("SI_ACUR_SET_REMINDERS", "Rappels")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN", "Message de discussion à la connexion")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN_TT", "À la connexion, un message de discussion compte les pistes qui expirent très bientôt ou bientôt. Un /reloadui ne le répète pas.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE", "Message de discussion à l'entrée d'une zone")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_TT", "À chaque session, la première fois que vous arrivez dans une zone où vous avez des pistes, un message de discussion les compte. Les pistes fouillables dans n'importe quelle zone ne sont pas comptées.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY", "Seulement si des pistes expirent bientôt")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY_TT", "Pas de message de zone, sauf si au moins une des pistes de la zone expire très bientôt ou bientôt.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER", "Avertissement au centre de l'écran")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER_TT", "À la connexion, et à chaque session la première fois que vous arrivez dans une zone, un avertissement au centre de l'écran quand des pistes y expirent très bientôt.")
ZO_CreateStringId("SI_ACUR_SET_WINDOW", "Fenêtre")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL", "Ouvrir dans le Journal")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL_TT", "/curator et le raccourci clavier ouvrent l'onglet Antiquity Curator du Journal. Si l'option est désactivée, ou en mode manette, ils ouvrent la fenêtre flottante.")
ZO_CreateStringId("SI_ACUR_SET_LOCK", "Verrouiller la position de la fenêtre")
