local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("SkillTimers")
-- Page in the addon settings menu (needs LibAddonMenu-2.0)
local ST = RaidTools.SkillTimers

local TITLES = {
    deepFissure = "Deep Fissure", proxDet = "Proximity Detonation", incinerate = "Incinerate",
    soulOfFlame = "Soul of Flame", contingency = "Ulfsild's Contingency",
}

local function changed()
    if ST.UI.unlocked then ST.UI.Restyle() else ST.Tracker.Rescan(); ST.UI.Restyle() end
end

local function slider(name, key)
    local limit = ST.limits[key]
    return { type = "slider", name = name, min = limit[1], max = limit[2], step = limit[3], decimals = 2,
        getFunc = function() return ST.sv[key] end,
        setFunc = function(v) ST.sv[key] = v; changed() end }
end

local function checkbox(name, key)
    return { type = "checkbox", name = name,
        getFunc = function() return ST.sv[key] end,
        setFunc = function(v) ST.sv[key] = v; changed() end }
end

local function dropdown(name, choices, values, key)
    return { type = "dropdown", name = name, choices = choices, choicesValues = values,
        getFunc = function() return ST.sv[key] end,
        setFunc = function(v) ST.sv[key] = v; changed() end }
end

function ST.InitSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local options = {
        { type = "checkbox", name = "Разблокировать и показать окно",
          getFunc = function() return ST.UI.unlocked == true end,
          setFunc = function(v) ST.UI.SetUnlocked(v) end },
        { type = "button", name = "Тест", func = function() ST.UI.Test() end },

        { type = "header", name = "Размеры и расположение" },
        slider("Масштаб", "scale"),
        slider("Ширина", "width"),
        slider("Высота строки", "rowHeight"),
        slider("Расстояние между скиллами", "gap"),
        checkbox("Отразить по горизонтали", "mirror"),
        checkbox("Новые строки растут вверх", "growUp"),
        { type = "dropdown", name = "Ulfsild's Contingency в списке", choices = { "снизу", "сверху" }, choicesValues = { false, true },
          getFunc = function() return ST.sv.contingencyOnTop end,
          setFunc = function(v) ST.sv.contingencyOnTop = v; changed() end },

        { type = "checkbox", name = "Ulfsild's Contingency: только иконка и ник",
          getFunc = function() return ST.sv.contingencyIconOnly end,
          setFunc = function(v) ST.sv.contingencyIconOnly = v; changed() end },

        { type = "header", name = "Внешний вид" },
        checkbox("Показывать подложку", "showBg"),
        slider("Непрозрачность подложки", "bgAlpha"),
        slider("Непрозрачность полоски", "barAlpha"),
        checkbox("Иконка скилла", "showIcon"),
        checkbox("Название скилла", "showName"),
        checkbox("Имя игрока", "showAccount"),
        checkbox("Цифры таймера", "showTime"),
        slider("Размер шрифта", "fontSize"),
        dropdown("Стиль текста", { "без эффекта", "тень", "мягкая тень", "мягкая тень, толстая", "контур", "толстый контур" },
            ST.choices.fontStyle, "fontStyle"),

        { type = "header", name = "Таймер" },
        slider("Секунд на всю длину полоски", "barScale"),
        slider("Мигать за N секунд", "warnAt"),
        { type = "header", name = "Тики" },
        dropdown("Deep Fissure: таймер до", { "первого тика (3 с)", "второго тика (9 с)", "обоих по очереди" },
            { 1, 2, 0 }, "deepFissureTick"),
        dropdown("Incinerate: таймер до", { "5 с", "10 с", "15 с", "каждой волны по очереди" },
            { 1, 2, 3, 0 }, "incinerateWave"),
        { type = "header", name = "Скиллы" },
    }

    for _, skill in ipairs(ST.skills) do
        local key = skill.key
        options[#options + 1] = { type = "checkbox", name = TITLES[key],
            getFunc = function() return ST.sv.enabled[key] end,
            setFunc = function(v) ST.sv.enabled[key] = v; changed() end }
        options[#options + 1] = { type = "colorpicker", name = TITLES[key] .. ": цвет",
            getFunc = function() return unpack(ST.sv.colors[key]) end,
            setFunc = function(r, g, b) ST.sv.colors[key] = { r, g, b }; changed() end }
        if skill.kind ~= "armed" then
            local limit = ST.limits.offset
            options[#options + 1] = { type = "slider", name = TITLES[key] .. ": поправка, мс",
                min = limit[1], max = limit[2], step = limit[3],
                getFunc = function() return ST.sv.offset[key] end,
                setFunc = function(v) ST.sv.offset[key] = v; changed() end }
        end
    end

    LAM:RegisterAddonPanel("SkillTimersPanel", { type = "panel", name = "Skill Timers", registerForRefresh = true })
    LAM:RegisterOptionControls("SkillTimersPanel", options)
end
