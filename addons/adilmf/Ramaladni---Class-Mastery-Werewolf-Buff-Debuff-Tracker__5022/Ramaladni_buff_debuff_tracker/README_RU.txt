РАСКРЫТИЕ ИСПОЛЬЗОВАНИЯ ИИ
При разработке Ramaladni частично применялся ИИ: отдельные части Lua-кода, исследование API, рефакторинг и автоматизированные тесты. Автор также самостоятельно вносил изменения в код и тестировал аддон в игре. Автономные тесты с эмуляцией API не заменяют полную проверку в ESO.

RAMALADNI — CLASS MASTERY & BUFF/DEBUFF TRACKER
Версия: 1.0.5-Stable
Автор: Northknightwest (Ramaladni)
Внешние библиотеки не требуются. Платформа: ESO (ПК).

ВОЗМОЖНОСТИ
- Автоматическое определение изученных мастерств текущей допустимой сборки: 35 пассивок семи классов. При смене сборки набор иконок обновляется автоматически.
- Новые иконки мастерств появляются возле центра экрана; перемещённые позиции запоминаются отдельно для каждой пассивки. Мастерства не занимают 12 обычных слотов эффектов.
- Раздельный поиск: 41 бафф и 35 дебаффов, статусных и специальных эффектов (76 именованных эффектов). Поиск по RU/EN названию, части названия или известному ID. Нажатие на результат добавляет индикатор.
- Добавлены Зен (126597) и Алкош (75753): обычные таймеры дебаффов. Расчёт зарядов Зена не реализован.
- Связанные ID объединяются в один индикатор. Автоматические игровые иконки, перемещаемые HUD-индикаторы, таймеры и значения мастерств. Некоторые механики рассчитываются по наблюдаемым событиям.
- Индикаторы скрываются в основных игровых меню и возвращаются в игровом интерфейсе.
- Раздельные настройки EU, NA и PTS. Существующие серверные профили имеют приоритет, старые общие настройки импортируются один раз только при отсутствии настроек отдельного сервера.

ОБОРОТЕНЬ, ЕДА И ПИТЬЁ
- В форме оборотня видны индикаторы Кровавого голода, Безумного пира, Ярости Хирсина и Вспышки ярости. В группе также видна панель Безумного пира.
- Включите «Еда и питьё» в /ramaladni и употребите еду или напиток. Аддон запомнит распознанный эффект. Иконку еды и групповую панель можно перемещать ЛКМ.

ПОКАЗАНИЯ ИНДИКАТОРОВ
Знак ~ обозначает оценку. Бонусы к урону и защите рассчитываются по доступным событиям. Если игра не передаёт все состояния или несколько противников трудно различить, счётчик Хранителя может быть занижен. «Приспособляемость леса» учитывает выбранную цель, «Покров хранителя лесов» — последнего определённого нападавшего.

УСТАНОВКА
1. Закройте ESO. Сделайте резервную копию старой папки аддона и Documents/Elder Scrolls Online/live/SavedVariables/RamaladniTrackerSaved.lua.
2. Распакуйте папку Ramaladni_buff_debuff_tracker в Documents/Elder Scrolls Online/live/AddOns/. Оставьте только одну копию аддона.
3. Запустите игру и введите /ramaladni. Горячие клавиши: Settings > Controls > Keybindings > Ramaladni.
4. Перемещайте иконки ЛКМ. Удаляйте обычные индикаторы через X или «Удалить баффы/дебаффы». Мастерства следуют текущей сборке. «Чутьё на слабость»: внизу расчётная сила оружия и заклинаний, вверху расчётное снижение урона от выбранной живой атакуемой цели. Это не общее снижение входящего урона; линейная формула и эвристика PvP ещё требуют проверки в игре.

КОМАНДЫ
/ramaladni — настройки
/ramaladni debug — диагностика
/ramaladni inspect — эффекты цели
/ramaladni inspect self — эффекты персонажа
/ramaladni offbalance — диагностика Off Balance
/ramaladni test — демонстрация таймера
/ramaladni food — распознанные эффекты еды и питья
/ramaladni fury — ресурс оборотня
/ramaladni embers — Угли пожара
/rmwarden — расчёты Хранителя для цели и нападавшего
/rmsorc sphere — Сфера влияния
/rmsorc defense — Расчётливая оборона

ИСТОЧНИКИ И БЛАГОДАРНОСТИ
Developed by Northknightwest (Ramaladni).
- ESO ID Dictionary (Update 52) for effect IDs.
- ESO Logs (https://www.esologs.com/) and ESO-Hub (https://eso-hub.com/) for ability and Class Mastery references.
- MD Community (https://md-eso.ru/) for the community logo and effect classifications (https://md-eso.ru/topic/8229-active-buffs-and-debuffs/).
- Untaunted by Solinur (https://www.esoui.com/downloads/info1475-Untaunted.html).
- ZeniMax Online Studios and the ESOUI community for API documentation and UI source (https://github.com/esoui/esoui).
- Thanks to Baertram for technical review and to Marquis Shax von Der Gauss for suggesting Touch of Z'en and Alkosh.
The Elder Scrolls Online, its icons and associated marks belong to their respective owners. Ramaladni is independent of ZeniMax Online Studios.

СООБЩЕСТВО
https://md-eso.ru/
https://discord.gg/azr8QDYhyJ

Copyright (c) 2026 Northknightwest (Ramaladni).
