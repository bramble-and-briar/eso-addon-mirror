local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("CrownPillar")
local EVENT_MANAGER = RaidTools.Events("CrownPillar", "CrownPillar")
local NAME = "CrownPillar"

local STYLES = { "soft", "laser", "helix", "arrows", "rings", "sparks", "neon", "twin", "braid", "dna",
    "diamonds", "hexes", "bolt", "waves", "runes", "fire" }
local STYLE_NAMES = { "Мягкое свечение", "Лазер", "Спираль", "Стрелки вверх", "Кольца", "Искры", "Неон", "Двойной луч",
    "Коса", "ДНК", "Цепь ромбов", "Соты", "Молния", "Шевроны вверх", "Руны", "Пламя" }
local ICONS = { "crown", "crown_royal", "crown_imperial", "crown_tiara", "crown_simple",
    "crown_spikes", "crown_outline", "crown_laurel", "crown_halo", "crown_gem", "wings", "circle", "diamond", "arrow",
    "chevrons", "target", "star", "sparkle", "hexagon", "shield", "flame", "eye", "crystal", "sun", "moon", "sword",
    "heart", "rune" }
local ICON_NAMES = { "Корона классическая", "Корона королевская", "Корона имперская", "Диадема",
    "Корона простая", "Корона шипастая", "Корона контурная", "Корона в лавровом венке", "Корона с нимбом",
    "Корона с самоцветом", "Крылья с короной", "Корона в круге", "Ромб", "Стрелка вниз", "Тройной шеврон", "Прицел",
    "Звезда", "Искра", "Шестиугольник", "Щит", "Пламя", "Око", "Кристалл", "Солнце", "Луна", "Меч", "Сердце", "Руна" }
local MOTIONS = { "none", "sway", "breathe", "twist", "comet", "shimmer", "flicker" }
local MOTION_NAMES = { "Нет", "Змейка", "Дыхание ширины", "Перекручивание", "Кометы вверх", "Мерцающие блики",
    "Неоновое подрагивание" }
local FLOWS = { "none", "wave", "breathe", "aurora" }
local FLOW_NAMES = { "Нет", "Волны двух цветов", "Плавная смена двух цветов", "Северное сияние" }
local ANIMS = { "none", "spin", "swing", "breathe", "heartbeat", "eight", "hop", "flicker" }
local ANIM_NAMES = { "Только покачивание", "Вращение монеты", "Маятник", "Дыхание", "Сердцебиение", "Парение восьмёркой",
    "Подпрыгивание", "Неоновое подрагивание" }
local AURAS = { "none", "glow", "ring", "rays", "orbit", "echo" }
local AURA_NAMES = { "Нет", "Мягкий ореол", "Вращающееся кольцо", "Лучи", "Искры по орбите", "Расходящееся эхо" }
local LAYOUTS = { "above", "through", "under", "crownOver", "pillarOver" }
local LAYOUT_NAMES = { "Столб растёт из короны", "Столб с разрывом под корону", "Столб только до короны",
    "Без зазора: корона поверх столба", "Без зазора: столб поверх короны" }

local defaults = {
    preset = "Золотой луч", enabled = true, pillar = true, style = "soft", layout = "above",
    height = 30, width = 1.6, start = 0, segment = 1.5, gap = 0, speed = 2,
    color = { 1, 0.8, 0.2 }, gradient = false, topColor = { 1, 0.3, 0.1 }, rainbow = false,
    opacity = 0.9, fadeBottom = 1, fadeTop = 10, pulse = 0,
    widen = true, hideNear = 0, crownHideNear = 0, throughWalls = true,
    crown = true, icon = "crown", crownSize = 1.4, crownHeight = 3.8, bob = 0.15,
    crownOwnColor = false, crownColor = { 1, 0.9, 0.4 }, crownOpacity = 1,
    ground = false, groundSize = 4, groundStyle = "ground", groundSpin = 0,
    motion = "none", motionPower = 0.5, motionSpeed = 1, flow = "none",
    anim = "none", animSpeed = 1, aura = "none", auraSize = 1.7, auraSpeed = 1,
    crownPreset = "Своя настройка", backups = {},
    groundOwnColor = false, groundColor = { 1, 0.8, 0.2 }, groundOpacity = 1,
    hideSelf = true, onlyCombat = false, onlyPvP = false,
}

-- настройки, которые принадлежат заготовке столба и заготовке короны
local KEYS = {
    pillar = { "style", "width", "height", "start", "segment", "gap", "speed", "color", "gradient", "topColor",
        "rainbow", "opacity", "fadeBottom", "fadeTop", "pulse", "motion", "motionPower", "motionSpeed", "flow",
        "ground", "groundSize", "groundStyle", "groundSpin", "groundOwnColor", "groundColor", "groundOpacity" },
    crown = { "icon", "layout", "crownSize", "crownHeight", "bob", "crownOwnColor", "crownColor", "crownOpacity",
        "anim", "animSpeed", "aura", "auraSize", "auraSpeed" },
}
local PRESET_KEY = { pillar = "preset", crown = "crownPreset" }

local PRESETS = { pillar = {}, crown = {} }
local PRESET_NAMES = { pillar = {}, crown = { "Своя настройка" } }
local function indexOf(list, value)
    for i, v in ipairs(list) do if v == value then return i end end
    return 1
end
local function add(kind, name, values)
    PRESETS[kind][name] = values
    table.insert(PRESET_NAMES[kind], name)
end
local function pillarPreset(name, style, color, top, extra)
    local v = { style = style, color = color, topColor = top or color, gradient = top ~= nil }
    for k, value in pairs(extra or {}) do v[k] = value end
    add("pillar", name, v)
end
pillarPreset("Золотой луч", "soft", { 1, 0.8, 0.2 })
pillarPreset("Красный лазер", "laser", { 1, 0.1, 0.1 }, nil, { width = 1, segment = 2, speed = 0, pulse = 0.2 })
pillarPreset("Пунктир", "soft", { 0.2, 0.9, 1 }, nil, { width = 1.2, segment = 1.2, gap = 0.8, speed = 2.5 })
pillarPreset("Указатель", "arrows", { 0.3, 1, 0.3 }, nil, { width = 1.8, segment = 1.6, gap = 0.2, speed = 4 })
pillarPreset("Магия", "helix", { 0.3, 0.6, 1 }, { 0.9, 0.2, 1 }, { width = 2, segment = 3 })
pillarPreset("Радуга", "rings", { 1, 1, 1 }, nil, { rainbow = true, width = 2, segment = 1.2, speed = 3 })
pillarPreset("Неон", "neon", { 1, 0.6, 0.15 }, nil, { width = 1.4, motion = "flicker", motionPower = 0.3 })
pillarPreset("Близнецы", "twin", { 0.2, 1, 0.9 }, { 1, 0.3, 0.8 }, { flow = "wave", segment = 3 })
pillarPreset("Живая коса", "braid", { 1, 0.75, 0.3 }, { 1, 0.3, 0.4 }, { segment = 4, motion = "sway", flow = "breathe" })
pillarPreset("Геном", "dna", { 0.4, 1, 0.6 }, { 0.2, 0.6, 1 }, { segment = 3, motion = "twist", speed = 1 })
pillarPreset("Цепь стража", "diamonds", { 0.6, 0.8, 1 }, nil, { segment = 2.4, width = 1.4, motion = "shimmer" })
pillarPreset("Соты", "hexes", { 1, 0.7, 0.1 }, nil, { segment = 3, width = 2, speed = 1, motion = "shimmer" })
pillarPreset("Гроза", "bolt", { 0.5, 0.7, 1 }, { 0.8, 0.6, 1 }, { segment = 4, speed = 7, motion = "flicker" })
pillarPreset("Восхождение", "waves", { 0.4, 1, 0.5 }, nil, { segment = 2.5, motion = "comet", ground = true })
pillarPreset("Древние руны", "runes", { 0.7, 0.4, 1 }, { 0.3, 0.9, 1 }, { segment = 4, speed = 0.75, flow = "breathe", ground = true, groundStyle = "rune", groundSpin = 0.4 })
pillarPreset("Пламя", "fire", { 1, 0.25, 0.05 }, { 1, 0.85, 0.2 }, { segment = 3, speed = 5, motion = "breathe" })
pillarPreset("Аврора", "soft", { 0.2, 1, 0.7 }, { 0.5, 0.3, 1 }, { width = 2.4, flow = "aurora", motion = "sway", motionPower = 0.7 })

local function crownPreset(name, icon, color, anim, aura, extra)
    local v = { icon = icon, crownOwnColor = color ~= nil, crownColor = color or { 1, 0.9, 0.4 }, anim = anim, aura = aura }
    for k, value in pairs(extra or {}) do v[k] = value end
    add("crown", name, v)
end
crownPreset("Неоновая", "crown_outline", { 1, 0.65, 0.15 }, "flicker", "glow")
crownPreset("Королевский ореол", "crown_gem", { 1, 0.85, 0.35 }, "breathe", "rays", { auraSpeed = 0.5 })
crownPreset("Печать мага", "crown_halo", { 0.7, 0.5, 1 }, "eight", "ring")
crownPreset("Живое пламя", "flame", { 1, 0.45, 0.1 }, "breathe", "orbit")
crownPreset("Путеводная звезда", "sparkle", { 0.8, 0.95, 1 }, "breathe", "echo")
crownPreset("Кристалл", "crystal", { 0.35, 0.9, 1 }, "spin", "orbit")
crownPreset("Страж", "shield", { 0.5, 0.75, 1 }, "swing", "ring")
crownPreset("Всевидящее око", "eye", { 0.9, 0.3, 1 }, "breathe", "ring", { auraSize = 2 })
crownPreset("Золотая монета", "crown_laurel", { 1, 0.8, 0.25 }, "spin", "glow")
crownPreset("Сердце отряда", "heart", { 1, 0.25, 0.4 }, "heartbeat", "echo")
crownPreset("Сюда!", "chevrons", nil, "hop", "none", { bob = 0 })
crownPreset("Крылатая", "wings", { 1, 0.95, 0.7 }, "none", "glow", { crownSize = 2.2 })

local function copy(value)
    if type(value) ~= "table" then return value end
    local t = {}
    for k, v in pairs(value) do t[k] = copy(v) end
    return t
end
local function snapshot(source, keys)
    local t = {}
    for _, key in ipairs(keys) do t[key] = copy(source[key]) end
    return t
end

local sv, window, crown, ground
local extras = {}        -- части ауры
local segments = {}
local used = 0
local preview            -- point for /pillar test
local probe              -- копия камеры для предпросмотра в меню
local shown              -- position being marked

local function standardOf(kind, name)
    local values = snapshot(defaults, KEYS[kind])
    for key, value in pairs(PRESETS[kind][name] or {}) do values[key] = copy(value) end
    return values
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    return true
end

local function refreshMenu()
    if RaidTools.panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", RaidTools.panel) end
end

-- пресет всегда ставится в стандартном виде; изменённая вручную настройка
-- перед этим запоминается, чтобы её можно было вернуть
local function applyPreset(kind, name)
    if not PRESETS[kind][name] then return refreshMenu() end
    local previous = sv[PRESET_KEY[kind]]
    local current = snapshot(sv, KEYS[kind])
    if not PRESETS[kind][previous] or not same(current, standardOf(kind, previous)) then
        sv.backups[kind] = { preset = previous, values = current }
    end
    sv[PRESET_KEY[kind]] = name
    for key, value in pairs(standardOf(kind, name)) do sv[key] = value end
    refreshMenu()
end

local function undo(kind)
    local b = sv.backups[kind]
    if not b then return end
    sv[PRESET_KEY[kind]] = b.preset
    for key, value in pairs(b.values) do sv[key] = copy(value) end
    refreshMenu()
end

local function texture()
    local control = WINDOW_MANAGER:CreateControl(nil, window, CT_TEXTURE)
    control:Create3DRenderSpace()
    control:SetHidden(true)
    return control
end

local function hideAll()
    for i = 1, used do segments[i]:SetHidden(true) end
    used = 0
    crown:SetHidden(true)
    ground:SetHidden(true)
    for _, e in ipairs(extras) do e:SetHidden(true) end
    shown = nil
end

-- position to mark, in centimetres, or nil
local function target()
    if not sv.enabled then return end
    if preview then return preview end
    -- настоящая метка в меню не видна, только предпросмотр
    if SCENE_MANAGER:IsShowing("gameMenuInGame") or not IsUnitGrouped("player") then return end
    if sv.onlyCombat and not IsUnitInCombat("player") then return end
    if sv.onlyPvP and not (IsPlayerInAvAWorld() or IsActiveWorldBattleground()) then return end
    local tag = GetGroupLeaderUnitTag()
    if not tag or tag == "" or not IsUnitOnline(tag) then return end
    if sv.hideSelf and AreUnitsEqual(tag, "player") then return end
    local zone, x, y, z = GetUnitRawWorldPosition(tag)
    local myZone = GetUnitRawWorldPosition("player")
    if zone ~= myZone or (x == 0 and y == 0 and z == 0) then return end
    return { x = x, y = y, z = z }
end

-- подсказки к пунктам меню
local TIPS = {
    enabled = "Главный выключатель метки. Выключено: не видно ни столба, ни значка, ни круга, ни предпросмотра. Настройки сохраняются.\nМетка на лидере появляется, только если вы в группе, лидер в сети и в той же зоне.\nЧат: /pillar",
    pillar = "Вертикальный луч над лидером, заметный издалека. Выключение не трогает значок и круг.\nЧат: /pillar column",
    crown = "Фигура над головой лидера (не обязательно корона) вместе с аурой. Выключено: аура тоже скрывается, а столб становится сплошным, без выреза.\nЧат: /pillar crown",
    ground = "Плоский рисунок на земле под лидером. Показывает точное место, где он стоит. Настраивается отдельно от столба и значка.",
    onlyCombat = "Включено: метка видна, только пока ВЫ в бою. Вне боя скрыта.\nПредпросмотр это условие не учитывает.",
    onlyPvP = "Включено: метка видна только в Сиродиле, Имперском городе и на полях сражений.\nПредпросмотр это условие не учитывает.",
    hideSelf = "Включено: когда вы сами лидер группы, метка на вас не рисуется и не закрывает обзор.\nПредпросмотр это условие не учитывает.",
    hideNear = "Когда вы подходите к лидеру ближе этого расстояния, столб и круг под ногами скрываются. На последних 3 м перед границей они плавно гаснут.\nПример: 10 значит, что с 13 м они тускнеют, а ближе 10 м не видны.\n0: не прятать. Предпросмотр расстояние не учитывает.",
    crownHideNear = "Когда вы подходите к лидеру ближе этого расстояния, значок и аура скрываются. На последних 3 м перед границей они плавно гаснут.\nРаботает независимо от расстояния для столба.\n0: не прятать. Предпросмотр расстояние не учитывает.",
    throughWalls = "Включено: метка рисуется поверх стен, гор и персонажей, лидера не потерять.\nВыключено: препятствия закрывают метку, как обычный предмет в мире.",
    widen = "Чтобы далёкая метка не превращалась в тонкую нитку: дальше 20 м столб становится шире, а значок крупнее. На 60 м вдвое, от 100 м втрое.\nНа высоту столба и круг не влияет.",
    style = "Рисунок, из которого состоит столб. Наведите на строку в списке, чтобы прочитать описание.",
    segment = "Высота одной копии узора. Столб собран из таких кусков, поставленных друг на друга.\nМеньше: узор мельче и повторяется чаще. Больше: узор крупнее и вытянут.",
    gap = "Пустое место между кусками узора, получается пунктир.\n0: столб сплошной. Чем больше число, тем реже штрихи.",
    motion = "Как оживает тело столба. Действует на столб, не на значок. Силу задаёт «Сила движения», темп задаёт «Скорость движения и перелива».",
    motionPower = "Насколько заметно выбранное «Движение»: 0.1 едва видно, 1 максимально. При движении «Нет» ничего не меняет.",
    flow = "Как меняются цвета столба со временем. Использует «Основной цвет» и «Второй цвет». Пока выбран перелив, «Переход во второй цвет кверху» не действует. «Радуга» сильнее любого перелива.",
    motionSpeed = "Темп «Движения» и «Перелива цветов»: 1 обычный, 0.5 вдвое медленнее, 2 вдвое быстрее.\nПрокрутка узора настраивается отдельно.",
    speed = "С какой скоростью узор бежит по столбу вверх. 0: стоит на месте.",
    pulse = "Яркость всего столба плавно убывает и возвращается. 0: ровное свечение. 0.8: почти гаснет на каждом такте.\nНа значок и круг не влияет.",
    color = "Главный цвет столба. Им же красятся значок и круг, если для них не включён «Свой цвет».",
    topColor = "Дополнительный цвет. Виден, только если включён «Переход во второй цвет кверху» или выбран «Перелив цветов».",
    gradient = "Столб плавно переходит из основного цвета внизу во второй цвет наверху. Не действует при переливе или радуге.",
    rainbow = "Все цвета радуги, бегущие по столбу. Заменяет оба цвета и перелив. Значок и круг без своего цвета тоже переливаются.",
    opacity = "Насколько плотный столб: 1 самый яркий, 0.1 почти прозрачный.\nТакже умножается на непрозрачность круга под ногами. На значок не влияет.",
    fadeBottom = "Высота участка внизу, где столб плавно проявляется из прозрачности. 0: резкий край.\nНе больше четверти видимой высоты столба.",
    fadeTop = "Длина участка наверху, где столб плавно растворяется. 0: резкий обрез.\nНе больше 40% видимой высоты столба.",
    height = "Длина столба. Не действует в режиме «Столб только до короны», пока значок включён.",
    width = "Толщина столба вблизи. Издалека может увеличиваться настройкой «Шире и крупнее издалека».",
    start = "На какой высоте от ног лидера начинается низ столба.\nНе действует в режиме «Столб растёт из короны», пока значок включён: тогда столб начинается от значка.",
    icon = "Фигура, которая висит над лидером.",
    layout = "Как значок и столб располагаются друг относительно друга. Наведите на строку, чтобы увидеть описание. Действует, пока значок включён.",
    anim = "Движение самого значка. «Покачивание» вверх-вниз добавляется к любой анимации.",
    animSpeed = "Темп выбранной анимации значка: 1 обычный, 2 вдвое быстрее. На покачивание и ауру не влияет.",
    bob = "Насколько высоко значок плавает вверх и вниз. 0: висит неподвижно.",
    aura = "Украшение вокруг значка того же цвета. Скрывается вместе со значком.",
    auraSpeed = "Темп ауры: вращения, мерцания, разлёта. 0: аура замирает.",
    crownOwnColor = "Включено: значок и аура берут «Цвет значка».\nВыключено: повторяют цвет столба внизу, включая перелив и радугу.",
    crownColor = "Цвет значка и ауры. Действует, только когда включён «Свой цвет».",
    crownOpacity = "Насколько плотные значок и аура: 1 самые яркие, 0.1 почти прозрачные.",
    crownSize = "Ширина и высота значка. Вместе с ним меняются аура и вырез в столбе.",
    auraSize = "Во сколько раз аура крупнее значка. 1: вплотную, 3: широкий ореол.",
    crownHeight = "Высота центра значка от ног лидера. Увеличьте, если значок закрывает имя или голову.",
    groundStyle = "Что нарисовано на земле. Наведите на строку, чтобы увидеть описание.",
    groundSpin = "Скорость поворота круга. 0: не крутится. Знак минус крутит в обратную сторону.",
    groundOwnColor = "Включено: круг берёт «Цвет круга».\nВыключено: повторяет цвет столба внизу, включая перелив и радугу.",
    groundColor = "Цвет круга. Действует, только когда включён «Свой цвет».",
    groundOpacity = "Яркость круга. Умножается на «Непрозрачность» столба.",
    groundSize = "Размер круга от края до края.",
}

-- описания строк выпадающих списков, в том же порядке, что и сами строки
local CHOICE_TIPS = {
    style = { "Ровный луч с мягкими краями", "Тонкая яркая нить в слабом свечении", "Две переплетённые волны",
        "Галочки со стрелкой вверх на тонкой оси", "Горизонтальные обручи на тонкой оси", "Россыпь светящихся точек",
        "Несколько тонких параллельных трубок", "Два отдельных луча рядом", "Три переплетённые пряди",
        "Двойная спираль с перекладинами", "Ромбы, соединённые в цепочку", "Шестиугольные ячейки",
        "Ломаные зигзаги молнии", "Открытые уголки, смотрящие вверх", "Колонка рунных знаков между двумя линиями",
        "Клубящиеся языки огня" },
    motion = { "Столб неподвижен, бежит только узор", "Столб извивается из стороны в сторону, у земли слабее",
        "По столбу вверх идут расширения и сужения", "Столб местами сужается, будто скручивается",
        "Яркие вспышки с хвостом поднимаются каждые 12 м", "По столбу пробегают белые блики",
        "Редкие короткие провалы яркости, как у вывески" },
    flow = { "Обычная окраска: один цвет или переход кверху", "Полосы двух цветов поднимаются по столбу",
        "Весь столб плавно меняется между двумя цветами", "Неровные цветовые пятна, как полярное сияние" },
    layout = { "Значок внизу, столб начинается над ним", "Столб идёт от земли до верха, вокруг значка вырез",
        "Столб идёт от земли и заканчивается под значком", "Столб сплошной, значок нарисован перед ним",
        "Столб сплошной и проходит перед значком" },
    anim = { "Без своей анимации, только «Покачивание»", "Значок поворачивается вокруг себя, как монета",
        "Раскачивается из стороны в сторону", "Плавно увеличивается и уменьшается", "Двойные удары, как пульс",
        "Описывает в воздухе восьмёрку", "Прыгает и сплющивается при приземлении",
        "Иногда коротко притухает, как вывеска" },
    aura = { "Только значок", "Мягкое пятно света позади значка", "Тонкое кольцо с точками, медленно крутится",
        "Два слоя лучей, крутятся навстречу друг другу", "Пять искр летают вокруг значка",
        "Копии значка расходятся и тают" },
    groundStyle = { "Диск с яркой кромкой и точкой в центре", "Тонкое кольцо с точками по кругу",
        "Круг с треугольниками внутри", "Кольцо с перекрестием", "Шестигранный контур с серединой",
        "Размытое свечение без границ" },
}

local function hsv(h)
    local function channel(offset)
        local k = (h * 6 + offset) % 6
        return 1 - math.max(0, math.min(1, k, 4 - k))
    end
    return channel(5), channel(3), channel(1)
end

local function mix(a, b, m)
    return a[1] + (b[1] - a[1]) * m, a[2] + (b[2] - a[2]) * m, a[3] + (b[3] - a[3]) * m
end

-- colour of the pillar at a share t of its height
local function colorAt(t, time)
    if sv.rainbow then return hsv((t - time * 0.25) % 1) end
    local speed = time * sv.motionSpeed
    if sv.flow == "wave" then
        return mix(sv.color, sv.topColor, 0.5 + 0.5 * math.sin((t * 3 - speed * 0.6) * 2 * math.pi))
    elseif sv.flow == "breathe" then
        return mix(sv.color, sv.topColor, 0.5 + 0.5 * math.sin(speed * 1.5))
    elseif sv.flow == "aurora" then
        local m = 0.5 + 0.3 * math.sin(t * 7 + speed * 0.9) + 0.2 * math.sin(t * 17 - speed * 1.7)
        return mix(sv.color, sv.topColor, m)
    end
    return mix(sv.color, sv.gradient and sv.topColor or sv.color, t)
end

local function flicker(time)
    -- редкие короткие провалы яркости, как у неоновой вывески
    local n = math.sin(time * 23) * math.sin(time * 7.3) * math.sin(time * 3.1)
    return n > 0.45 and 0.55 or 1
end

-- движение куска столба на высоте h: сдвиг вбок, ширина, яркость, белизна
local function motionAt(h, time)
    local m, p, t = sv.motion, sv.motionPower, time * sv.motionSpeed
    local side, width, alpha, white = 0, 1, 1, 0
    if m == "sway" then
        side = math.sin(h * 0.9 - t * 2.5) * 0.6 * p * math.min(1, h / 5)
    elseif m == "breathe" then
        width = 1 + 0.6 * p * math.sin(h * 0.7 - t * 3)
    elseif m == "twist" then
        width = 1 - p * (1 - math.abs(math.cos(h * 0.6 - t * 2)))
    elseif m == "comet" then
        local tail = (t * 6 - h) % 12 -- голова кометы каждые 12 м
        local glow = math.max(0, 1 - tail / 4)
        alpha, white, width = 1 - p * (1 - glow), glow * glow * 0.7, 1 + glow * glow * 0.4
    elseif m == "shimmer" then
        local glint = math.max(0, math.sin(h * 2.3 + t * 3) * math.sin(h * 0.8 - t * 2))
        white, alpha = glint * p, 1 - 0.4 * p * (1 - glint)
    elseif m == "flicker" then
        alpha = 1 - 2 * p * (1 - flicker(t + h * 0.02))
        side = (alpha < 1) and math.sin(t * 90) * 0.04 or 0
    end
    return side, width, alpha, white
end

local function place(control, x, y, z, heading)
    control:Set3DRenderSpaceOrigin(x, y, z)
    control:Set3DRenderSpaceOrientation(0, heading, 0)
    control:Set3DRenderSpaceUsesDepthBuffer(not sv.throughWalls)
    control:SetHidden(false)
end

-- Tiles of the pillar between base and top, scrolling upwards. A tile that reaches
-- into a limit or into the crown's space is cut there, never drawn over it.
local function drawPillar(x, y, z, heading, time, width, alphaFactor, hole1, hole2)
    local base, top = sv.start, sv.start + sv.height
    local ranges = { { base, top } }
    if hole1 then
        if sv.layout == "above" then
            ranges = { { hole2, hole2 + sv.height } }
            base, top = hole2, hole2 + sv.height
        elseif sv.layout == "under" then
            ranges = { { base, hole1 } }
            top = hole1
        else
            ranges = { { base, math.min(hole1, top) }, { math.max(hole2, base), top } }
        end
    end
    -- a damaged import may bring a zero here: the loop below would never end
    local length = math.max(0.2, sv.segment)
    local period = length + math.max(0, sv.gap)
    local phase = (time * sv.speed) % period
    -- a short pillar (under the crown) must not be all fade
    local fadeBottom = math.min(sv.fadeBottom, (top - base) * 0.25)
    local fadeTop = math.min(sv.fadeTop, (top - base) * 0.4)
    local count = 0
    local function draw(a, b, s1)
        count = count + 1
        local tile = segments[count]
        if not tile then
            tile = texture()
            segments[count] = tile
        end
        local middle = (a + b) / 2
        local alpha = alphaFactor
        if fadeBottom > 0 then alpha = alpha * math.min(1, (middle - base) / fadeBottom) end
        if fadeTop > 0 then alpha = alpha * math.min(1, (top - middle) / fadeTop) end
        local r, g, bl = colorAt((middle - base) / math.max(0.1, top - base), time)
        tile:SetTexture("dEboshRaidTools/Modules/CrownPillar/" .. sv.style .. ".dds")
        tile:SetTextureCoords(0, 1, math.max(0, (s1 - b) / length), math.min(1, (s1 - a) / length))
        local side, widen, glow, white = motionAt(middle - base, time)
        tile:Set3DLocalDimensions(width * widen, b - a)
        tile:SetColor(r + (1 - r) * white, g + (1 - g) * white, bl + (1 - bl) * white, 1)
        tile:SetAlpha(math.max(0, math.min(1, alpha * glow)))
        tile:SetDrawLevel(sv.layout == "pillarOver" and 2 or 0)
        place(tile, x + math.cos(heading) * side, y + middle, z - math.sin(heading) * side, heading)
    end
    for k = -1, math.ceil((top - base) / period) do
        local s0 = base + k * period + phase
        local s1 = s0 + length
        for _, range in ipairs(ranges) do
            local a, b = math.max(s0, range[1]), math.min(s1, range[2])
            if b - a > 0.02 then
                -- finer slices where the pillar fades, so the fade has no visible steps
                local fading = a < base + fadeBottom or b > top - fadeTop
                -- движению и переливам тоже нужны мелкие куски
                local moving = sv.motion ~= "none" or sv.flow ~= "none"
                local step = moving and math.max(0.5, (top - base) / 70) or 0.5
                local slices = (fading or moving) and math.ceil((b - a) / step) or 1
                for i = 1, slices do
                    draw(a + (b - a) * (i - 1) / slices, a + (b - a) * i / slices, s1)
                end
            end
        end
    end
    for i = count + 1, used do segments[i]:SetHidden(true) end
    used = count
end

-- анимация значка: сдвиг вбок и вверх, ширина, высота, наклон, яркость
local function animate(size, time)
    local a, t = sv.anim, time * sv.animSpeed
    local side, up, w, h, roll, alpha = 0, 0, 1, 1, 0, 1
    if a == "spin" then
        w = math.max(0.04, math.abs(math.cos(t * 1.8)))
    elseif a == "swing" then
        roll = math.sin(t * 2.2) * 0.3
        side = math.sin(t * 2.2) * size * 0.15
    elseif a == "breathe" then
        w = 1 + 0.12 * math.sin(t * 2.5)
        h = w
    elseif a == "heartbeat" then
        local p = (t * 0.9) % 1
        w = 1 + 0.25 * math.max(0, math.sin(p * math.pi * 6)) * (p < 0.34 and 1 or 0)
        h = w
    elseif a == "eight" then
        side, up = math.sin(t * 1.4) * 0.3, math.sin(t * 2.8) * 0.12
        roll = -math.cos(t * 1.4) * 0.08
    elseif a == "hop" then
        local jump = math.abs(math.sin(t * 3.5))
        up, h = jump * 0.45, 0.85 + 0.15 * math.min(1, jump * 3)
        w = 2 - h
    elseif a == "flicker" then
        alpha = flicker(t)
    end
    return side, up, w, h, roll, alpha
end

-- один слой ауры; depth > 0 дальше от камеры, чем значок
local function extra(i, name, x, y, z, heading, size, roll, color, alpha, level)
    local e = extras[i]
    if not e then
        e = texture()
        extras[i] = e
    end
    e:SetTexture("dEboshRaidTools/Modules/CrownPillar/" .. name .. ".dds")
    e:Set3DLocalDimensions(size, size)
    e:SetColor(color[1], color[2], color[3], 1)
    e:SetAlpha(math.max(0, math.min(1, alpha)))
    e:SetDrawLevel(level)
    place(e, x, y, z, heading)
    e:Set3DRenderSpaceOrientation(0, heading, roll)
end

local function drawAura(x, y, z, heading, time, size, color, alpha)
    local count, t = 0, time * sv.auraSpeed
    local level = sv.layout == "pillarOver" and 0 or 1
    local backX, backZ = x - math.sin(heading) * 0.03, z - math.cos(heading) * 0.03
    local function put(name, dx, dy, s, roll, a)
        count = count + 1
        extra(count, name, backX + math.cos(heading) * dx, y + dy, backZ - math.sin(heading) * dx,
            heading, s, roll, color, a * alpha, level)
    end
    local aura, big = sv.aura, size * sv.auraSize
    if aura == "glow" then
        put("aura_glow", 0, 0, big * (1 + 0.08 * math.sin(t * 2)), 0, 0.55 + 0.15 * math.sin(t * 2))
    elseif aura == "ring" then
        put("aura_ring", 0, 0, big, t * 0.7, 0.85)
    elseif aura == "rays" then
        put("aura_rays", 0, 0, big * 1.15, t * 0.4, 0.55)
        put("aura_rays", 0, 0, big * 0.9, -t * 0.6, 0.35)
    elseif aura == "orbit" then
        for i = 1, 5 do
            -- круг вокруг значка: передние искры крупнее и ярче
            local angle = t * 1.6 + i * 2 * math.pi / 5
            local depth = math.cos(angle)
            put("sparkle", math.sin(angle) * big * 0.5, depth * size * -0.18, size * (0.22 + 0.08 * depth), 0,
                0.65 + 0.35 * depth)
        end
    elseif aura == "echo" then
        for i = 0, 2 do
            local p = (t * 0.6 + i / 3) % 1
            put(sv.icon, 0, 0, size * (1 + p * (sv.auraSize - 0.5)), 0, (1 - p) * 0.45)
        end
    end
    for i = count + 1, #extras do extras[i]:SetHidden(true) end
end

-- в меню камера другая, поэтому предпросмотр ставится перед ней и правее окна настроек
local function menuSpot()
    if not probe.Set3DRenderSpaceToCurrentCamera then return end
    probe:Set3DRenderSpaceToCurrentCamera()
    local cx, _, cz = probe:Get3DRenderSpaceOrigin()
    local fx, _, fz = probe:Get3DRenderSpaceForward()
    local length = math.sqrt(fx * fx + fz * fz)
    if length < 0.01 then return end
    fx, fz = fx / length, fz / length
    local ahead, right = 14, 6 -- метры
    return cx + fx * ahead - fz * right, cz + fz * ahead + fx * right, math.atan2(-fx, -fz)
end

local function update()
    local goal = target()
    if not goal then
        if shown then hideAll() end
        return
    end
    local time = GetGameTimeSeconds()
    shown = goal -- no smoothing: the marker follows the leader at once

    local x, y, z = RaidTools.ToRender(shown.x, shown.y, shown.z)
    local heading = GetPlayerCameraHeading()
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    local distance = math.sqrt((shown.x - px) ^ 2 + (shown.z - pz) ^ 2) / 100
    local far = sv.widen and 1 + math.min(2, math.max(0, distance - 20) / 40) or 1
    if preview and SCENE_MANAGER:IsShowing("gameMenuInGame") then
        local mx, mz, mh = menuSpot()
        if mx then x, z, heading, far = mx, mz, mh, 1 end
    end
    -- fades out over the last 3 m before the limit
    local function nearFade(limit)
        if limit <= 0 or preview then return 1 end
        return math.max(0, math.min(1, (distance - limit) / 3))
    end
    local near, crownNear = nearFade(sv.hideNear), nearFade(sv.crownHideNear)

    local hole1, hole2
    -- без зазора: столб сплошной, а передний слой выдвинут на 5 см к камере
    local overlap = sv.layout == "crownOver" or sv.layout == "pillarOver"
    local dx, dz = math.sin(heading) * 0.05, math.cos(heading) * 0.05
    local pillarX, pillarZ, crownX, crownZ = x, z, x, z
    if sv.layout == "crownOver" then
        crownX, crownZ = x + dx, z + dz
    elseif sv.layout == "pillarOver" then
        pillarX, pillarZ = x + dx, z + dz
    end
    if sv.crown then
        local size = sv.crownSize * far
        -- the crown grows upwards when far, so it never sinks into the leader
        local centre = sv.crownHeight + (size - sv.crownSize) / 2 + math.sin(time * 2.5) * sv.bob
        if not overlap then hole1, hole2 = centre - size * 0.55, centre + size * 0.5 end
        crown:SetDrawLevel(sv.layout == "pillarOver" and 1 or 2)
        local color = sv.crownOwnColor and sv.crownColor
        local r, g, b
        if color then r, g, b = color[1], color[2], color[3] else r, g, b = colorAt(0, time) end
        crown:SetTexture("dEboshRaidTools/Modules/CrownPillar/" .. sv.icon .. ".dds")
        local side, up, w, h, roll, light = animate(size, time)
        crown:Set3DLocalDimensions(size * w, size * h)
        crown:SetColor(r, g, b, 1)
        local alpha = sv.crownOpacity * crownNear * light
        crown:SetAlpha(alpha)
        local cx, cz = crownX + math.cos(heading) * side, crownZ - math.sin(heading) * side
        place(crown, cx, y + centre + up, cz, heading)
        crown:Set3DRenderSpaceOrientation(0, heading, roll)
        drawAura(cx, y + centre + up, cz, heading, time, size, { r, g, b }, alpha)
    else
        crown:SetHidden(true)
        for _, e in ipairs(extras) do e:SetHidden(true) end
    end

    if sv.pillar and near > 0 then
        local pulse = 1 - sv.pulse * (0.5 + 0.5 * math.sin(time * 4))
        drawPillar(pillarX, y, pillarZ, heading, time, sv.width * far, sv.opacity * pulse * near, hole1, hole2)
    else
        for i = 1, used do segments[i]:SetHidden(true) end
        used = 0
    end

    if sv.ground then
        local r, g, b = colorAt(0, time)
        if sv.groundOwnColor then r, g, b = unpack(sv.groundColor) end
        ground:SetTexture("dEboshRaidTools/Modules/CrownPillar/" .. sv.groundStyle .. ".dds")
        ground:Set3DLocalDimensions(sv.groundSize, sv.groundSize)
        ground:SetColor(r, g, b, 1)
        ground:SetAlpha(sv.opacity * sv.groundOpacity * near)
        ground:Set3DRenderSpaceOrigin(x, y + 0.15, z)
        ground:Set3DRenderSpaceOrientation(math.pi / 2, time * sv.groundSpin, 0)
        ground:Set3DRenderSpaceUsesDepthBuffer(not sv.throughWalls)
        ground:SetHidden(false)
    else
        ground:SetHidden(true)
    end
end

local function togglePreview()
    if preview then preview = nil return false end
    local _, x, y, z = GetUnitRawWorldPosition("player")
    local heading = GetPlayerCameraHeading()
    preview = { x = x - math.sin(heading) * 1000, y = y, z = z - math.cos(heading) * 1000 }
    return true
end

local function initSettings()
    local LAM = LibAddonMenu2
    local function option(kind, name, key, extra)
        local o = { type = kind, name = name,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v end,
            tooltip = TIPS[key] }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local function slider(name, key, min, max, step)
        return option("slider", name, key, { min = min, max = max, step = step, decimals = 2 })
    end
    local function check(name, key) return option("checkbox", name, key) end
    local function list(name, key, values, names)
        return option("dropdown", name, key,
            { choices = names, choicesValues = values, choicesTooltips = CHOICE_TIPS[key] })
    end
    local function color(name, key)
        return { type = "colorpicker", name = name, tooltip = TIPS[key],
            getFunc = function() return unpack(sv[key]) end,
            setFunc = function(r, g, b) sv[key] = { r, g, b } end }
    end
    local function category(name, controls, tooltip)
        return { type = "submenu", name = name, controls = controls, tooltip = tooltip }
    end
    local function part(name, controls, tooltip) return category("|c66CCFF" .. name .. "|r", controls, tooltip) end
    local function presetList(label, kind)
        local notes = {}
        for i, name in ipairs(PRESET_NAMES[kind]) do
            local v = PRESETS[kind][name]
            if not v then
                notes[i] = "Ничего не меняет: остаются ваши текущие настройки"
            elseif kind == "pillar" then
                local text = L("Узор: ") .. L(STYLE_NAMES[indexOf(STYLES, v.style)])
                if v.rainbow then text = text .. L(", радуга") end
                if v.motion then text = text .. L(". Движение: ") .. L(MOTION_NAMES[indexOf(MOTIONS, v.motion)]) end
                if v.flow then text = text .. L(". Перелив: ") .. L(FLOW_NAMES[indexOf(FLOWS, v.flow)]) end
                notes[i] = text .. (v.ground and L(". С кругом под ногами") or L(". Без круга под ногами"))
            else
                notes[i] = L("Фигура: ") .. L(ICON_NAMES[indexOf(ICONS, v.icon)]) .. L(". Анимация: ")
                    .. L(ANIM_NAMES[indexOf(ANIMS, v.anim)]) .. L(". Аура: ") .. L(AURA_NAMES[indexOf(AURAS, v.aura)])
            end
        end
        local tip = kind == "pillar"
            and "Готовый вид столба и круга под ногами. Заменяет все их настройки, включая размеры и цвета."
            or "Готовый вид значка и ауры. Заменяет все их настройки, включая размер, высоту и расположение."
        return { type = "dropdown", name = label, choices = PRESET_NAMES[kind], choicesTooltips = notes, tooltip = tip,
            getFunc = function() return sv[PRESET_KEY[kind]] end,
            setFunc = function(name) applyPreset(kind, name) end }
    end
    local function undoButton(name, kind)
        return { type = "button", name = name, func = function() undo(kind) end,
            tooltip = "Возвращает вашу ручную настройку, сохранённую перед выбором пресета. Кнопка неактивна, пока возвращать нечего.",
            disabled = function() return not sv.backups[kind] end }
    end
    local function previewButton()
        return { type = "button", name = "Предпросмотр: вкл / выкл", func = togglePreview,
            disabled = function() return not sv.enabled end,
            tooltip = "Пробная метка, группа не нужна. Сразу отражает все настройки вида, включая выключенные столб, значок и круг.\n"
                .. "В меню она стоит правее окна настроек. После закрытия меню стоит в мире в 10 м от места, где вы нажали кнопку.\n"
                .. "Условия боя, PvP, лидера и расстояния не учитываются. Повторное нажатие убирает. Чат: /pillar test" }
    end
    local warning = "|cFF3030ПРЕСЕТЫ ОТМЕНЯЮТ ПОЛЬЗОВАТЕЛЬСКИЙ ВАРИАНТ|r"

    -- nested: RaidTools оставляет вложенные вкладки, а не разворачивает их в список
    LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Crown Pillar", registerForRefresh = true,
        nested = true })
    LAM:RegisterOptionControls(NAME .. "Panel", {
        category("|cFFD0601. Включение и показ|r", {
            previewButton(),
            { type = "header", name = "Что показывать" },
            check("Включить Crown Pillar", "enabled"),
            check("Столб", "pillar"),
            check("Значок", "crown"),
            check("Круг под ногами", "ground"),
            { type = "header", name = "Когда показывать" },
            check("Только в бою", "onlyCombat"),
            check("Только в PvP", "onlyPvP"),
            check("Не показывать, когда лидер я", "hideSelf"),
            slider("Прятать столб ближе, м (0 = не прятать)", "hideNear", 0, 30, 1),
            slider("Прятать значок ближе, м (0 = не прятать)", "crownHideNear", 0, 30, 1),
            { type = "header", name = "Видимость в мире" },
            check("Видно сквозь стены", "throughWalls"),
            check("Шире и крупнее издалека", "widen"),
        }, "Что показывать, в каких ситуациях и как метка выглядит в мире. Здесь же кнопка предпросмотра."),
        category("|cFFD0602. Пресеты|r", {
            { type = "description", text = warning },
            presetList("Пресет столба", "pillar"),
            undoButton("Отменить пресет столба", "pillar"),
            presetList("Пресет значка", "crown"),
            undoButton("Отменить пресет значка", "crown"),
            previewButton(),
        }, "Готовые оформления одним выбором.\n" .. warning),
        category("|cFFD0603. Кастомизация вручную|r", {
            part("СТОЛБ", {
                category("Форма", {
                    list("Узор", "style", STYLES, STYLE_NAMES),
                    slider("Длина отрезка узора, м", "segment", 1, 6, 0.1),
                    slider("Промежуток пунктира, м (0 = сплошной)", "gap", 0, 4, 0.1),
                }, "Узор столба, высота его кусков и пунктир."),
                category("Эффекты", {
                    list("Движение", "motion", MOTIONS, MOTION_NAMES),
                    slider("Сила движения", "motionPower", 0.1, 1, 0.05),
                    list("Перелив цветов", "flow", FLOWS, FLOW_NAMES),
                    slider("Скорость движения и перелива", "motionSpeed", 0.2, 3, 0.1),
                    slider("Скорость узора вверх, м/с", "speed", 0, 10, 0.25),
                    slider("Пульсация (0 = нет)", "pulse", 0, 0.8, 0.05),
                }, "Движение, переливы, бег узора и пульсация."),
                category("Цвет и прозрачность", {
                    color("Основной цвет", "color"),
                    color("Второй цвет (наверху и в переливах)", "topColor"),
                    check("Переход во второй цвет кверху", "gradient"),
                    check("Радуга", "rainbow"),
                    slider("Непрозрачность", "opacity", 0.1, 1, 0.05),
                    slider("Затухание снизу, м", "fadeBottom", 0, 10, 0.5),
                    slider("Затухание сверху, м", "fadeTop", 0, 50, 1),
                }, "Цвета, градиент, радуга, яркость и мягкие края."),
                category("Размеры и положение", {
                    slider("Высота, м", "height", 5, 100, 1),
                    slider("Ширина, м", "width", 0.3, 6, 0.1),
                    slider("Начало над землёй, м", "start", 0, 6, 0.1),
                }, "Высота, толщина и начало столба над землёй."),
            }, "Всё о вертикальном луче над лидером."),
            part("ЗНАЧОК", {
                category("Форма", {
                    list("Фигура", "icon", ICONS, ICON_NAMES),
                    list("Как сочетать со столбом", "layout", LAYOUTS, LAYOUT_NAMES),
                }, "Фигура значка и то, как он сочетается со столбом."),
                category("Эффекты", {
                    list("Анимация", "anim", ANIMS, ANIM_NAMES),
                    slider("Скорость анимации", "animSpeed", 0.2, 3, 0.1),
                    slider("Покачивание, м", "bob", 0, 0.5, 0.05),
                    list("Аура", "aura", AURAS, AURA_NAMES),
                    slider("Скорость ауры", "auraSpeed", 0, 3, 0.1),
                }, "Анимация, покачивание и аура."),
                category("Цвет и прозрачность", {
                    check("Свой цвет (иначе как у столба)", "crownOwnColor"),
                    color("Цвет значка", "crownColor"),
                    slider("Непрозрачность", "crownOpacity", 0.1, 1, 0.05),
                }, "Цвет и яркость значка и ауры."),
                category("Размеры и положение", {
                    slider("Размер значка, м", "crownSize", 0.5, 4, 0.1),
                    slider("Размер ауры (доля значка)", "auraSize", 1, 3, 0.1),
                    slider("Высота над землёй, м", "crownHeight", 2.5, 8, 0.1),
                }, "Размер значка и ауры, высота над землёй."),
            }, "Всё о фигуре над головой лидера и её ауре."),
            part("КРУГ ПОД НОГАМИ", {
                category("Форма", {
                    list("Рисунок", "groundStyle", { "ground", "aura_ring", "rune", "target", "hexagon", "aura_glow" },
                        { "Круг", "Кольцо с точками", "Руна", "Прицел", "Шестиугольник", "Мягкое пятно" }),
                }, "Рисунок круга."),
                category("Эффекты", { slider("Вращение", "groundSpin", -2, 2, 0.1) },
                    "Вращение круга."),
                category("Цвет и прозрачность", {
                    check("Свой цвет (иначе как у столба)", "groundOwnColor"),
                    color("Цвет круга", "groundColor"),
                    slider("Непрозрачность круга", "groundOpacity", 0.1, 1, 0.05),
                }, "Цвет и яркость круга."),
                category("Размеры и положение", { slider("Диаметр, м", "groundSize", 1, 20, 0.5) },
                    "Диаметр круга."),
            }, "Всё о рисунке на земле под лидером."),
        }, "Тонкая настройка столба, значка и круга под ногами по отдельности."),
    })
end

local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("CrownPillarSaved", 1, nil, defaults)

    window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    RaidTools.Window3D(window)
    local fragment = ZO_SimpleSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    local menu = SCENE_MANAGER:GetScene("gameMenuInGame")
    if menu then menu:AddFragment(fragment) end
    probe = texture()
    ground = texture()
    crown = texture()
    crown:SetDrawLevel(2)

    initSettings()
    EVENT_MANAGER:RegisterForUpdate(NAME, 0, update)
    SLASH_COMMANDS["/pillar"] = function(args)
        if args == "test" then
            local on = togglePreview()
            d(L("Crown Pillar: предпросмотр ") .. (on and L("включён") or L("выключен"))
                .. (on and not sv.enabled and L(", но модуль выключен: введите /pillar") or ""))
        elseif args == "crown" then
            sv.crown = not sv.crown
            d(L("Crown Pillar: корона ") .. (sv.crown and L("показана") or L("скрыта")))
        elseif args == "column" then
            sv.pillar = not sv.pillar
            d(L("Crown Pillar: столб ") .. (sv.pillar and L("показан") or L("скрыт")))
        else
            sv.enabled = not sv.enabled
            d("Crown Pillar: " .. (sv.enabled and L("включён") or L("выключен")))
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function() preview = nil end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
