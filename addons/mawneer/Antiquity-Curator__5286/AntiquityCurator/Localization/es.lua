-- Words follow the game's Spanish client: pista, videncia, desenterrar, caducar,
-- mensaje de chat, pestaña, and tú for the player.

ZO_CreateStringId("SI_ACUR_TITLE", "Antiquity Curator")
ZO_CreateStringId("SI_BINDING_NAME_ACUR_TOGGLE", "Abrir la lista de pistas")

-- Window
ZO_CreateStringId("SI_ACUR_SEARCH_DEFAULT", "Nombre, zona o recompensa")
ZO_CreateStringId("SI_ACUR_HINT", "Clic: rastrear en el mapa  -  Clic derecho: menú")
ZO_CreateStringId("SI_ACUR_EMPTY", "Ninguna pista coincide con este filtro.")
ZO_CreateStringId("SI_ACUR_SUMMARY", "<<1>> <<1[pista/pistas]>>  ·  <<2>> en menos de <<4>> <<4[día/días]>>  ·  <<3>> más en menos de <<5>> <<5[día/días]>>")
ZO_CreateStringId("SI_ACUR_SUMMARY_HIDDEN", "<<1>> <<1[oculta/ocultas]>>")

-- Columns. The other headers are the game's own strings (UI.xml).
ZO_CreateStringId("SI_ACUR_COL_EXPIRES", "Caduca")
ZO_CreateStringId("SI_ACUR_COL_DONE", "Veces")

-- Cells
ZO_CreateStringId("SI_ACUR_EXPIRED", "Caducada")
ZO_CreateStringId("SI_ACUR_NO_EXPIRY", "Sin límite")
ZO_CreateStringId("SI_ACUR_CODEX_PROGRESS", "<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_FRAGMENT_OF", "<<3>> <<1>>/<<2>>")

-- Reward
ZO_CreateStringId("SI_ACUR_REWARD_LIST", "Una entre varias")

-- Filters
ZO_CreateStringId("SI_ACUR_FILTER_ZONE", "Videncia en esta zona")
ZO_CreateStringId("SI_ACUR_FILTER_EXPIRING", "Caducan pronto")
ZO_CreateStringId("SI_ACUR_FILTER_NEVER", "Nunca desenterradas")
ZO_CreateStringId("SI_ACUR_HIDE_SKILL_LOW", "Ocultar si falta nivel de habilidad")

-- Tooltip
ZO_CreateStringId("SI_ACUR_TT_SET", "Fragmento de conjunto de antigüedad: <<1>> (<<2>>/<<3>> encontrados)")
ZO_CreateStringId("SI_ACUR_TT_REWARD", "Recompensa: <<1>>")
ZO_CreateStringId("SI_ACUR_TT_PROGRESS", "Progreso de videncia: <<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_TT_SKILL_LOW", "(nivel de habilidad demasiado bajo)")
ZO_CreateStringId("SI_ACUR_TT_RECOVERED", "Desenterrada <<1>> <<1[vez/veces]>>")

-- Row menu
ZO_CreateStringId("SI_ACUR_MENU_TRACK", "Rastrear y mostrar en el mapa")

-- Chat
ZO_CreateStringId("SI_ACUR_CHAT_EXPIRING", "<<1>> (<<2>>): caduca en <<3>>")
ZO_CreateStringId("SI_ACUR_CHAT_NO_JOURNAL", "No se ha podido añadir la pestaña al diario, se usará la ventana flotante (<<1>>)")
ZO_CreateStringId("SI_ACUR_CHAT_NONE_EXPIRING", "Ninguna pista caduca en menos de <<1>> <<1[día/días]>>.")

-- Help: what each /curator command does, shown after its name.
ZO_CreateStringId("SI_ACUR_HELP_OPEN", "abrir la lista de pistas (pestaña del diario o ventana)")
ZO_CreateStringId("SI_ACUR_HELP_WINDOW", "abrir o cerrar la ventana flotante")
ZO_CreateStringId("SI_ACUR_HELP_EXPIRING", "mostrar en el chat las pistas que caducan pronto")
ZO_CreateStringId("SI_ACUR_HELP_SETTINGS", "abrir los ajustes")

-- Reminders. The band words come in coloured as <<2>> (or <<3>>).
ZO_CreateStringId("SI_ACUR_BAND_VERY_SOON", "muy pronto")
ZO_CreateStringId("SI_ACUR_BAND_SOON", "pronto")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN", "<<1>>. Escribe /curator para ver tus pistas.")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN_CLAUSE", "<<1>> <<1[pista caduca/pistas caducan]>> <<2>>")
ZO_CreateStringId("SI_ACUR_REMIND_SHORT_CLAUSE", "<<1>> <<2>>")
-- <<1>> the counts, <<2>> how many leads they add up to, <<3>> the time left on the first to expire.
ZO_CreateStringId("SI_ACUR_REMIND_EARLIEST", "<<1>> (<<2[en/la primera en]>> <<3>>)")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE", "<<1>>: <<2>> <<2[pista/pistas]>>")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE_CLAUSE", "<<1>> <<1[caduca/caducan]>> <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ONE", "<<1>> caduca <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_COUNT", "<<1>> <<1[pista caduca/pistas caducan]>> <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_ONE", "<<1>>: <<2>> caduca <<3>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_COUNT", "<<1>>: <<2>> <<2[pista caduca/pistas caducan]>> <<3>>")

-- Settings
ZO_CreateStringId("SI_ACUR_SET_EXPIRY", "Caducidad")
ZO_CreateStringId("SI_ACUR_SET_URGENT", "Muy pronto/urgente: menos de (días)")
ZO_CreateStringId("SI_ACUR_SET_URGENT_TT", "Las pistas a las que les queda menos tiempo que este se muestran en rojo, y los recordatorios indican que caducan muy pronto.")
ZO_CreateStringId("SI_ACUR_SET_SOON", "Pronto: menos de (días)")
ZO_CreateStringId("SI_ACUR_SET_SOON_TT", "Las pistas a las que les queda menos tiempo que este se muestran en amarillo y aparecen en el filtro «Caducan pronto», y los recordatorios indican que caducan pronto.")
ZO_CreateStringId("SI_ACUR_SET_REMINDERS", "Recordatorios")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN", "Mensaje de chat al iniciar sesión")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN_TT", "Al iniciar sesión, un mensaje de chat indica cuántas pistas caducan muy pronto o pronto. No se repite tras un /reloadui.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE", "Mensaje de chat al llegar a una zona")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_TT", "La primera vez en cada sesión que llegas a una zona de la que tienes pistas, un mensaje de chat indica cuántas son. No se cuentan las pistas que se pueden buscar por videncia en cualquier zona.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY", "Solo si hay pistas que caducan pronto")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY_TT", "No se muestra el mensaje de zona a menos que alguna de las pistas de la zona caduque muy pronto o pronto.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER", "Aviso en el centro de la pantalla")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER_TT", "Al iniciar sesión, y la primera vez en cada sesión que llegas a una zona, aparece un aviso en el centro de la pantalla si hay pistas que caducan muy pronto.")
ZO_CreateStringId("SI_ACUR_SET_WINDOW", "Ventana")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL", "Abrir en el diario")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL_TT", "/curator y el atajo abren la pestaña Antiquity Curator del diario. Si la opción está desactivada, o en modo mando, abren la ventana flotante.")
ZO_CreateStringId("SI_ACUR_SET_LOCK", "Bloquear la posición de la ventana")
