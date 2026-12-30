-- Вкладки настроек подаддонов по образцу Crown Pillar:
-- золотые пронумерованные вкладки, внутри голубые по темам, внутри них обычные.
-- Меняется только расположение: сами элементы меню и сохранённые значения те же.
--
-- Запись вкладки: { "Название", "селектор", ..., { "Подвкладка", ... } }
-- Селектор: имя элемента, "Раздел/имя", "Раздел/*" или "@имя" (готовая вкладка целиком).
-- Раздел: заголовок или вкладка, в которых элемент был раньше.
-- Всё, что не названо, попадает в «Прочее», поэтому новые настройки не теряются.
local RT = RaidTools
local tab = function(...) return { ... } end
local layouts = {}

layouts.AltGroupFrames = function()
    local hot, potion, ult = "Счётчик HoT/", "Таймер банки/", "Ульты/"
    local colors, place = "Цвета/", "Расположение и размеры/"
    local view = ult .. "Отображение/"
    return {
        tab("Фреймы",
            tab("Что показывать", "Что показывать на фрейме/*"),
            tab("Расположение", place .. "Разблокировать (перетаскивание и размер)", place .. "Сбросить позицию",
                place .. "Всё в одну строку", place .. "Фреймов в колонке"),
            tab("Размеры", place .. "*"),
            tab("Порядок", "Порядок фреймов/*")),
        tab("Внешний вид",
            tab("Полоски здоровья", "Полоски здоровья/*", colors .. "Щит", colors .. "Травма"),
            tab("Цифры HP и щита", "Цифры HP и щита/*"),
            tab("Значок лидера", "Значок лидера/*"),
            tab("Цвета ролей", colors .. "Роли/*"),
            tab("Цвета классов", colors .. "Классы/*"),
            tab("Цвет спутников", colors .. "Спутники/*")),
        tab("Счётчик HoT",
            tab("Показ и положение", hot .. "Показывать", hot .. "Вместо значка слева", hot .. "Где", hot .. "Сдвиг по горизонтали",
                hot .. "Вид", hot .. "Скрывать ноль"),
            tab("Цвета", hot .. "*")),
        tab("Таймер банки",
            tab("Включение и время", potion .. "Включить модуль", potion .. "Внешний вид/Тестовый запуск", potion .. "Время/*"),
            tab("Передача группе", potion .. "Передача группе/*"),
            tab("Что показывать", potion .. "Что показывать/*"),
            tab("Внешний вид", potion .. "Внешний вид/*")),
        tab("Ульты",
            tab("Шаринг", ult .. "Шаринг/*"),
            tab("Что показывать", view .. "Показывать ульты", view .. "Иконка", view .. "Текст",
                view .. "Место текста", view .. "Поменять ульты местами", view .. "Затемнять неготовую",
                view .. "Крестик, если нет данных"),
            tab("Размеры и отступы", view .. "Отступ между ультами", view .. "Размер иконки, %",
                view .. "Размер текста", view .. "Отступ от фрейма"),
            tab("Цвета и рамка", view .. "*")),
        tab("Другие аддоны", "Другие аддоны/*"),
    }
end

layouts.APShop = function()
    local keep, repair = "Сколько держать в инвентаре/", "Починка надетой брони/"
    return {
        tab("Закупка", "Предлагать закупку у осадного торговца", keep .. "*"),
        tab("Починка и зарядка",
            tab("Починка брони", repair .. "*"),
            tab("Зарядка оружия", "Зарядка оружия/*")),
    }
end

layouts.AutoFeast = function()
    return {
        tab("Что есть", "Включить автоеду", "Обновить списки",
            tab("Еда и напитки", "Еда и напитки/*"),
            tab("Военные торты", "Военные торты альянса/*")),
        tab("Напоминания",
            tab("Еда кончилась в бою", "Если еда кончается в бою/*"),
            tab("Еда не съедена", "Предупреждение «еда не съедена»/*")),
        tab("Уведомления", "Уведомления/*"),
    }
end

layouts.BlockWatch = function()
    local ru = RT.lang == "ru"
    local function T(russian, english) return ru and russian or english end
    return {
        tab("Панель", T("Закрепить панель", "Lock panel"), T("Только в роли танка", "Tank role only"),
            T("Размер текста", "Text size"),
            T("Сколько блоков, ударов, уклонений осталось", "Actions left counters")),
        tab("Надписи и цвета", T("Свой текст при блоке", "Guard text"), T("Свой текст при срыве", "Alert text"),
            T("Цвет при блоке", "Guard color"), T("Цвет тревоги", "Alert color")),
        tab("Тревога",
            tab("Экран", T("Рамка по краям экрана", "Screen border"), T("Размытие экрана", "Screen blur")),
            tab("Звук", T("Звук", "Sound"), T("Повтор звука, мс", "Sound repeat, ms"))),
    }
end

layouts.CrownCompass = function()
    local function side(title, root)
        local main, place = root .. "/Основное/", root .. "/Положение/"
        local letters, colors = root .. "/Буквы/", root .. "/Цвет и прозрачность/"
        local ring, arrow = root .. "/Кольцо и деления/", root .. "/Стрелка на корону/"
        local function a(...)
            local result = {}
            for i, name in ipairs({ ... }) do result[i] = arrow .. name end
            return unpack(result)
        end
        return tab(title,
            tab("КОМПАС",
                tab("Основное", main .. "*"),
                tab("Положение", place .. "*"),
                tab("Буквы", letters .. "*"),
                tab("Цвет и прозрачность", colors .. "*"),
                tab("Кольцо и деления", ring .. "*")),
            tab("СТРЕЛКА НА КОРОНУ",
                tab("Форма и размер", a("Предпросмотр стрелки: вкл / выкл", "Показывать стрелку на корону", "Форма", "Размер стрелки",
                    "Ширина стрелки (доля)", "Расстояние от центра", "Высота стрелки над землёй, м",
                    "Менять размер по дальности лидера", "Размер вдалеке", "Размер растёт до дистанции, м")),
                tab("Цвет и эффекты", a("Цвет", "Менять цвет по дальности лидера", "Цвет вдалеке",
                    "Что считать «вдалеке», м", "Непрозрачность", "Пульсация (0 = нет)", "Тень под стрелкой",
                    "Подписывать расстояние до лидера", "Размер цифр")),
                tab("Цепочка", a("Стрелок в цепочке", "Шаг между стрелками",
                    "Бег стрелок по цепочке (0 = стоят)")),
                tab("Когда прятать", arrow .. "*")))
    end
    return {
        tab("Компас игры", "§", "Скрыть рамку и фон компаса игры", "Выключить компас игры полностью",
            "Убрать названия локаций на компасе игры"),
        side("У прицела", "КОМПАС И СТРЕЛКА У ПРИЦЕЛА"),
        side("На земле", "КОМПАС И СТРЕЛКА НА ЗЕМЛЕ"),
    }
end

layouts.DarkMark = function()
    local enemy = "Вражеский нигейт (надпись на экране)/"
    return {
        tab("Общее", "Общее/*", tab("Инструкция и команды", "Инструкция и команды/*")),
        tab("Слияние и стрик",
            tab("Слияние", "Слияние/*"),
            tab("Вид слияния", "Вид слияния/§", "Вид слияния/Готовый стиль", "Вид слияния/Показать пример",
                tab("Граница", "Граница/*"),
                tab("Заливка", "Заливка/*"),
                tab("Луч", "Луч/*"),
                tab("Эффекты", "Эффекты/*")),
            tab("Стрик", "Стрик/*")),
        tab("Предпросмотр РЛа", "Предпросмотр РЛа/*"),
        tab("Нигейт",
            tab("Мой нигейт", "Мой нигейт/*"),
            tab("Союзный нигейт", "Союзный нигейт/*"),
            tab("Вражеский нигейт", enemy .. "*")),
    }
end

layouts.DeathBeacon = function()
    return {
        tab("Включение и показ", "§", "Включить", "Только в бою", "Видно сквозь стены"),
        tab("Вид маяка", "Вариант маяка", "Вид/*"),
        tab("Состояния и цвета", "Состояния/*"),
    }
end

layouts.HardCC = function()
    local image = "Картинка/"
    return {
        tab("Включение и реакция", "Аддон включён", "На что реагировать/*"),
        tab("Картинка",
            tab("Что показывать", image .. "Показывать картинку", image .. "Название контроля", image .. "Таймер"),
            tab("Размер и положение", image .. "*")),
        tab("Экран", "Экран/*"),
    }
end

layouts.PVPBannerTracker = function()
    return {
        tab("Расположение", "Positioning/*"),
        tab("Работа", "Performance/*"),
    }
end

layouts.SkillTimers = function()
    local size, look, ticks = "Размеры и расположение/", "Внешний вид/", "Тики/"
    local skills = tab("Скиллы")
    for _, title in ipairs({ "Deep Fissure", "Proximity Detonation", "Incinerate", "Soul of Flame",
        "Ulfsild's Contingency" }) do
        local own = tab(title, "Скиллы/" .. title, title .. ": цвет", title .. ": поправка, мс")
        if title == "Deep Fissure" then own[#own + 1] = ticks .. "Deep Fissure: таймер до" end
        if title == "Incinerate" then own[#own + 1] = ticks .. "Incinerate: таймер до" end
        if title == "Ulfsild's Contingency" then
            own[#own + 1] = size .. "Ulfsild's Contingency в списке"
            own[#own + 1] = size .. "Ulfsild's Contingency: только иконка и ник"
        end
        skills[#skills + 1] = own
    end
    return {
        tab("Окно", "Разблокировать и показать окно", "Тест", size .. "Масштаб", size .. "Ширина",
            size .. "Высота строки", size .. "Расстояние между скиллами", size .. "Отразить по горизонтали",
            size .. "Новые строки растут вверх"),
        tab("Внешний вид",
            tab("Что показывать", look .. "Иконка скилла", look .. "Название скилла", look .. "Имя игрока",
                look .. "Цифры таймера"),
            tab("Подложка и текст", look .. "*"),
            tab("Таймер", "Таймер/*")),
        skills,
    }
end

layouts.AcuityTracker = function()
    return {
        tab("Окно", "Окно/*"),
        tab("Что показывать", "Что показывать/*"),
        tab("Внешний вид",
            tab("Размеры и текст", "Размеры и текст/*"),
            tab("Цвета", "Цвета/*")),
        tab("Набор", "Набор/*"),
    }
end

layouts.SynergyBlock = function()
    local result = { tab("Как работает", "§") }
    local classes = tab("Синергии")
    for _, group in ipairs({ "Классы", "Неустрашимые", "Триалы и арены", "Прочее" }) do
        classes[#classes + 1] = tab(group, group .. "/*")
    end
    result[#result + 1] = classes
    return result
end

layouts.RTCyrodiil = function()
    local window, font, row = "Окно/", "Шрифт и размеры/", "Что показывать в строке/"
    local filters, anim, colors = "Фильтры/", "Анимации/", "Цвета/"
    return {
        tab("Окно", "Предпросмотр (тестовые данные)",
            tab("Поведение", window .. "Закрепить окно", window .. "Расти вверх",
                window .. "Показывать на карте мира", window .. "Скрывать в бою", window .. "Сбросить позицию"),
            tab("Масштаб и фон", window .. "*")),
        tab("Текст и строки",
            tab("Названия", "Названия/*"),
            tab("Шрифт и размеры", font .. "*")),
        tab("Содержимое",
            tab("Что показывать в строке", row .. "Шапка", row .. "Заголовок", row .. "Счёт крепостей в шапке",
                row .. "Иконки", row .. "Цветная полоска", row .. "Флаги", row .. "Осадные орудия",
                row .. "Таймер атаки и захвата"),
            tab("Фильтры", filters .. "*"),
            tab("Типы объектов", row .. "*", filters .. "Крепости", filters .. "Форпосты", filters .. "Ресурсы",
                filters .. "Города", filters .. "Храмы свитков", filters .. "Мосты и заставы")),
        tab("Анимации и цвета",
            tab("Анимации", anim .. "*"),
            tab("Цвета", colors .. "*")),
    }
end

---------------------------------------------------------------- сборка
local function plain(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|u.-|u", ""):gsub("^%s+", ""))
end

-- разбирает старые вкладки и заголовки в список { key = "Раздел/имя", control = ... }
local function flatten(controls, path, whole, out)
    local header = ""
    for _, control in ipairs(controls) do
        local name = plain(control.name)
        if control.type == "header" then
            header = name .. "/"
        elseif control.type == "submenu" and not whole[name] then
            flatten(control.controls, path .. header .. name .. "/", whole, out)
        elseif control.type == "description" then
            if control.text ~= "" then out[#out + 1] = { key = path .. header .. "§", control = control } end
        else
            out[#out + 1] = { key = path .. header .. name, control = control }
        end
    end
    return out
end

local function matches(key, selector)
    if selector:sub(1, 1) == "@" then selector = selector:sub(2) end
    key = "/" .. key
    if selector:sub(-2) == "/*" then
        return key:find("/" .. selector:sub(1, -2), 1, true) ~= nil
    end
    return key:sub(-#selector - 1) == "/" .. selector
end

-- Сначала раздаются точные селекторы, затем "Раздел/*": так звёздочка берёт только остаток.
local function claim(node, items, wild)
    for i = 2, #node do
        local entry = node[i]
        if type(entry) == "table" then
            claim(entry, items, wild)
        elseif (entry:sub(-2) == "/*") == wild then
            local found = {}
            for _, item in ipairs(items) do
                if not item.taken and matches(item.key, entry) then
                    item.taken = true
                    found[#found + 1] = item.control
                end
            end
            node.found = node.found or {}
            node.found[i] = found
        end
    end
end

local function build(node, depth, number)
    local controls = {}
    for i = 2, #node do
        if type(node[i]) == "table" then
            controls[#controls + 1] = build(node[i], depth + 1)
        else
            for _, control in ipairs(node.found and node.found[i] or {}) do controls[#controls + 1] = control end
        end
    end
    if #controls == 0 then return nil end
    local name = node[1]
    if depth == 1 then
        name = "|cFFD060" .. number .. ". " .. name .. "|r"
    elseif depth == 2 then
        name = "|c66CCFF" .. name .. "|r"
    end
    return { type = "submenu", name = name, controls = controls }
end

function RT.HasLayout(id) return layouts[id] ~= nil end

-- own[1] (и own[2] у AGF) — галочки включения модуля, они остаются над вкладками
function RT.Arrange(id, own)
    local layout = layouts[id]
    if not layout then return end
    local fixed = id == "AltGroupFrames" and 2 or 1
    local body = {}
    for i = fixed + 1, #own do body[#body + 1] = own[i] end
    if #body == 0 then return end -- модуль выключен

    layout = layout()
    local whole = {}
    local function findWhole(node)
        for i = 2, #node do
            if type(node[i]) == "table" then findWhole(node[i])
            elseif node[i]:sub(1, 1) == "@" then whole[node[i]:sub(2)] = true end
        end
    end
    for _, node in ipairs(layout) do findWhole(node) end

    local items = flatten(body, "", whole, {})
    for _, wild in ipairs({ false, true }) do
        for _, node in ipairs(layout) do claim(node, items, wild) end
    end

    for i = #own, fixed + 1, -1 do own[i] = nil end
    local number = 0
    for _, node in ipairs(layout) do
        local submenu = build(node, 1, number + 1)
        if submenu then
            number = number + 1
            own[#own + 1] = submenu
        end
    end
    local rest = {}
    for _, item in ipairs(items) do
        if not item.taken then rest[#rest + 1] = item.control end
    end
    if #rest > 0 then
        own[#own + 1] = { type = "submenu", name = "|cFFD060" .. (number + 1) .. ". Прочее|r", controls = rest }
    end
end
