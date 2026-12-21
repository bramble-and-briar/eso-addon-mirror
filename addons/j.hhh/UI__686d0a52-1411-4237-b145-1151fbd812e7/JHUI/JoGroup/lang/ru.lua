if not GetCVar or GetCVar("language.2")~="ru" then return end
-- @Scope
SafeAddString(SI_JOGROUP_SLASH1, "Спасибо за то, что вы пользуетесь JoGroup!", 1)
SafeAddString(SI_JOGROUP_SLASH2, "-- Напишите |cFAF0E6/jogroup unlock|r для открепления и перемещения рамок", 1)
SafeAddString(SI_JOGROUP_SLASH3, "-- Напишите |cFAF0E6/jogroup lock|r для закрепления рамок", 1)
SafeAddString(SI_JOGROUP_UNLOCKED, "JoGroup откреплен", 1)
SafeAddString(SI_JOGROUP_LOCKED, "JoGroup закреплен", 1)

SafeAddString(SI_JOGROUP_GROUPFRAMES, "Рамки группы", 1)
SafeAddString(SI_JOGROUP_UNLOCK, "Открепить рамки (для перемещения)", 1)
SafeAddString(SI_JOGROUP_UNLOCKTIP, "Также можно написать /jogroup unlock и /jogroup lock", 1)
SafeAddString(SI_JOGROUP_SHOWDEFAULT, "Показывать оригинальные рамки группы/рейда", 1)
SafeAddString(SI_JOGROUP_NOTIFICATIONS, "Показывать уведомления", 1)
SafeAddString(SI_JOGROUP_OORALPHA, "Прозрачность вне диапазона", 1)
SafeAddString(SI_JOGROUP_UNITSPCOL, "Элементов в столбце", 1)
SafeAddString(SI_JOGROUP_UNITSX, "Горизонтальное направление увеличения", 1)
SafeAddString(SI_JOGROUP_UNITSY, "Вертикальное направление увеличения", 1)
SafeAddString(SI_JOGROUP_GLOSSALPHA, "Глянцевитость индикатора здоровья", 1)
SafeAddString(SI_JOGROUP_PADDING, "Расстояние между элементами", 1)
SafeAddString(SI_JOGROUP_SHOWHEALTHVALUES, "Показывать числовые значения здоровья", 1)
SafeAddString(SI_JOGROUP_SHOWFOOD, "Показывать эффекты пищи", 1)
SafeAddString(SI_JOGROUP_SHOWREGEN, "Показывать стрелки регенерации", 1)
SafeAddString(SI_JOGROUP_SHOWBOTH, "Всегда показывать индикаторы магии и запаса сил", 1)

SafeAddString(SI_JOGROUP_FONTFAM, "Семейство шрифтов", 1)
SafeAddString(SI_JOGROUP_FONTSIZE, "Размер шрифта", 1)
SafeAddString(SI_JOGROUP_UNITHEIGHT, "Высота полосы здоровья", 1)
SafeAddString(SI_JOGROUP_UNITWIDTH, "Ширина элемента", 1)

SafeAddString(SI_JOGROUP_TANKCOLOUR, "Цвет индикатора здоровья танка", 1)
SafeAddString(SI_JOGROUP_HEALERCOLOUR, "Цвет индикатора здоровья целителя", 1)
SafeAddString(SI_JOGROUP_DPSCOLOUR, "Цвет индикатора здоровья бойца", 1)

SafeAddString(SI_JOGROUP_REINCARNATING, "Возрождение", 1) -- Limited space!
SafeAddString(SI_JOGROUP_BEINGRESSED, "Возрождают", 1) -- Limited space!
SafeAddString(SI_JOGROUP_RESPENDING, "Ожидает", 1) -- Limited space!

SafeAddString(SI_JOGROUP_JOINED, "<<1>> присоединился к группе.", 1)

SafeAddString(SI_JOGROUP_MARK, "Пометить игрока", 1)
SafeAddString(SI_JOGROUP_UNMARK, "Убрать метку", 1)
