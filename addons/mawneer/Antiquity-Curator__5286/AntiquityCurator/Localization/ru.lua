-- Words follow the game's Russian client: зацепка, лоцирование, выкопать,
-- область, сообщение в чате.
-- Plural choices go one/few/many (1 зацепка, 2 зацепки, 5 зацепок). With four
-- forms the first is for zero. "One" also covers 21, 31 and so on, so a choice
-- must never mean "exactly one".

ZO_CreateStringId("SI_ACUR_TITLE", "Antiquity Curator")
ZO_CreateStringId("SI_BINDING_NAME_ACUR_TOGGLE", "Открыть список зацепок")

-- Window
ZO_CreateStringId("SI_ACUR_SEARCH_DEFAULT", "Название, область или награда")
ZO_CreateStringId("SI_ACUR_HINT", "Щелчок: показать на карте  -  Правая кнопка: меню")
ZO_CreateStringId("SI_ACUR_EMPTY", "Нет зацепок, соответствующих фильтру.")
ZO_CreateStringId("SI_ACUR_SUMMARY", "<<1>> <<1[зацепок/зацепка/зацепки/зацепок]>>  ·  <<2>> в течение <<4>> <<4[дня/дней/дней]>>  ·  еще <<3>> в течение <<5>> <<5[дня/дней/дней]>>")
ZO_CreateStringId("SI_ACUR_SUMMARY_HIDDEN", "скрыто: <<1>>")

-- Columns. The other headers are the game's own strings (UI.xml).
ZO_CreateStringId("SI_ACUR_COL_EXPIRES", "Истекает")
ZO_CreateStringId("SI_ACUR_COL_DONE", "Раз")

-- Cells
ZO_CreateStringId("SI_ACUR_EXPIRED", "Истекла")
ZO_CreateStringId("SI_ACUR_NO_EXPIRY", "Бессрочно")
ZO_CreateStringId("SI_ACUR_CODEX_PROGRESS", "<<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_FRAGMENT_OF", "<<3>> <<1>>/<<2>>")

-- Reward
ZO_CreateStringId("SI_ACUR_REWARD_LIST", "Одна из нескольких")

-- Filters
ZO_CreateStringId("SI_ACUR_FILTER_ZONE", "Можно лоцировать здесь")
ZO_CreateStringId("SI_ACUR_FILTER_EXPIRING", "Скоро истекают")
ZO_CreateStringId("SI_ACUR_FILTER_NEVER", "Ни разу не выкопаны")
ZO_CreateStringId("SI_ACUR_HIDE_SKILL_LOW", "Скрыть недоступные по навыку")

-- Tooltip
ZO_CreateStringId("SI_ACUR_TT_SET", "Фрагмент набора реликвий: <<1>> (найдено <<2>>/<<3>>)")
ZO_CreateStringId("SI_ACUR_TT_REWARD", "Награда: <<1>>")
ZO_CreateStringId("SI_ACUR_TT_PROGRESS", "Прогресс лоцирования: <<1>>/<<2>>")
ZO_CreateStringId("SI_ACUR_TT_SKILL_LOW", "(недостаточный уровень способности)")
ZO_CreateStringId("SI_ACUR_TT_RECOVERED", "Выкопана <<1>> <<1[раз/раз/раза/раз]>>")

-- Row menu
ZO_CreateStringId("SI_ACUR_MENU_TRACK", "Отслеживать и показать на карте")

-- Chat
ZO_CreateStringId("SI_ACUR_CHAT_EXPIRING", "<<1>> (<<2>>): осталось <<3>>")
ZO_CreateStringId("SI_ACUR_CHAT_NO_JOURNAL", "Не удалось добавить вкладку в журнал, используется отдельное окно (<<1>>)")
ZO_CreateStringId("SI_ACUR_CHAT_NONE_EXPIRING", "Ни одна зацепка не истекает в течение <<1>> <<1[дня/дней/дней]>>.")

-- Help: what each /curator command does, shown after its name.
ZO_CreateStringId("SI_ACUR_HELP_OPEN", "открыть список зацепок (вкладка журнала или окно)")
ZO_CreateStringId("SI_ACUR_HELP_WINDOW", "открыть или закрыть отдельное окно")
ZO_CreateStringId("SI_ACUR_HELP_EXPIRING", "показать в чате зацепки, которые скоро истекают")
ZO_CreateStringId("SI_ACUR_HELP_SETTINGS", "открыть настройки")

-- Reminders. The band words come in coloured as <<2>> (or <<3>>).
ZO_CreateStringId("SI_ACUR_BAND_VERY_SOON", "очень скоро")
ZO_CreateStringId("SI_ACUR_BAND_SOON", "скоро")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN", "<<1>>. Введите /curator, чтобы увидеть свои зацепки.")
ZO_CreateStringId("SI_ACUR_REMIND_LOGIN_CLAUSE", "<<1>> <<1[зацепка истекает/зацепки истекают/зацепок истекают]>> <<2>>")
ZO_CreateStringId("SI_ACUR_REMIND_SHORT_CLAUSE", "<<1>> <<2>>")
-- <<1>> the counts, <<3>> the time left on the first to expire. Worded to fit
-- one lead or many, so <<2>>, how many there are, is not used.
ZO_CreateStringId("SI_ACUR_REMIND_EARLIEST", "<<1>> (ближайший срок: <<3>>)")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE", "<<1>>: <<2>> <<2[зацепка/зацепки/зацепок]>>")
ZO_CreateStringId("SI_ACUR_REMIND_ZONE_CLAUSE", "<<1>> <<1[истекает/истекают/истекают]>> <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ONE", "«<<1>>» истекает <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_COUNT", "<<1>> <<1[зацепка истекает/зацепки истекают/зацепок истекают]>> <<2>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_ONE", "<<1>>: «<<2>>» истекает <<3>>")
ZO_CreateStringId("SI_ACUR_WARN_ZONE_COUNT", "<<1>>: <<2>> <<2[зацепка истекает/зацепки истекают/зацепок истекают]>> <<3>>")

-- Settings
ZO_CreateStringId("SI_ACUR_SET_EXPIRY", "Срок действия")
ZO_CreateStringId("SI_ACUR_SET_URGENT", "Очень скоро/срочно: менее (дней)")
ZO_CreateStringId("SI_ACUR_SET_URGENT_TT", "Зацепки, у которых осталось меньше указанного времени, выделяются красным, а в напоминаниях говорится, что они истекают очень скоро.")
ZO_CreateStringId("SI_ACUR_SET_SOON", "Скоро: менее (дней)")
ZO_CreateStringId("SI_ACUR_SET_SOON_TT", "Зацепки, у которых осталось меньше указанного времени, выделяются желтым и попадают в фильтр «Скоро истекают», а в напоминаниях говорится, что они истекают скоро.")
ZO_CreateStringId("SI_ACUR_SET_REMINDERS", "Напоминания")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN", "Сообщение в чате при входе в игру")
ZO_CreateStringId("SI_ACUR_SET_REMIND_LOGIN_TT", "При входе в игру в чате появляется сообщение о том, сколько зацепок истекает очень скоро или скоро. После /reloadui оно не повторяется.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE", "Сообщение в чате при входе в область")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_TT", "Когда вы впервые за сеанс игры попадаете в область, для которой у вас есть зацепки, в чате появляется сообщение об их количестве. Зацепки, которые можно лоцировать в любой области, не учитываются.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY", "Только если зацепки скоро истекают")
ZO_CreateStringId("SI_ACUR_SET_REMIND_ZONE_ONLY_TT", "Не показывать сообщение об области, если ни одна из ее зацепок не истекает очень скоро или скоро.")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER", "Предупреждение в центре экрана")
ZO_CreateStringId("SI_ACUR_SET_REMIND_CENTER_TT", "При входе в игру, а также когда вы впервые за сеанс попадаете в область, в центре экрана появляется предупреждение, если есть зацепки, которые истекают очень скоро.")
ZO_CreateStringId("SI_ACUR_SET_WINDOW", "Окно")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL", "Открывать в журнале")
ZO_CreateStringId("SI_ACUR_SET_USE_JOURNAL_TT", "/curator и назначенная клавиша открывают вкладку Antiquity Curator в журнале. Если параметр отключен или включен режим геймпада, они открывают отдельное окно.")
ZO_CreateStringId("SI_ACUR_SET_LOCK", "Закрепить положение окна")
