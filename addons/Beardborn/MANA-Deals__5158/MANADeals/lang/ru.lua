-- MANA Deals — Русский
local MANADeals = MANADeals

function MANADeals.LOTS(n)
    local m10, m100 = n % 10, n % 100
    local word
    if m10 == 1 and m100 ~= 11 then word = "выгодный лот"
    elseif m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14) then word = "выгодных лота"
    else word = "выгодных лотов" end
    return n .. " " .. word
end

MANADeals.STRINGS = {
    ["Item rules are kept."] = "Правила для товаров сохраняются.",
    ["Reset to defaults"] = "Сбросить настройки",
    ["Resets the general settings above to their default values. Item rules are kept."] =
        "Возвращает общие настройки выше к значениям по умолчанию. Правила для товаров сохраняются.",
    ["Settings reset to defaults. Item rules are kept."] = "Настройки сброшены к значениям по умолчанию. Правила для товаров сохранены.",
    ["Deal: <<1>>"] = "Выгода: <<1>>",
    ["Deal"] = "Выгода",
    ["Separate \"Deal\" column"] = "Отдельная колонка «Выгода»",
    ["Show the discount in an own column at the right edge of the results. Off: a small label under the price."] =
        "Показывать скидку в своей колонке у правого края результатов. Если выключено — маленькая метка под ценой.",
    ["no TTC"] = "нет TTC",
    ["<<1>> per unit, limit <<2>>: <<3>>% too expensive"] = "<<1>> за шт., порог <<2>>: дороже на <<3>>%",
    ["Deal at: <<1>> per unit or less"] = "Выгодно от: <<1>> за шт. и дешевле",
    ["Items with your rule get an eye before the name and the rule in the tooltip. At the guild trader they are always marked."] =
        "Товары с вашим правилом получают значок глаза перед названием и правило в подсказке. У гильдейского торговца они помечаются всегда.",
    ["MANA Deals: watched item"] = "MANA Deals: товар отслеживается",
    ["Mark watched items in inventory and bank"] = "Помечать отслеживаемые товары в инвентаре и банке",
    ["Rule: <<1>>"] = "Правило: <<1>>",
    ["This listing passes the rule (<<1>> per unit, limit <<2>>)"] = "Лот проходит правило (<<1>> за шт., порог <<2>>)",
    [" or "] = " или ",
    ["All rules"] = "Все правила",
    ["Best: <<1>> (<<2>>)"] = "Лучший: <<1>> (<<2>>)",
    ["Best: <<1>>"] = "Лучший: <<1>>",
    ["Chat summary after a search"] = "Сводка в чате после поиска",
    ["Cheaper by at least, %"] = "Дешевле минимум на, %",
    ["Compare with"] = "С чем сравнивать",
    ["Deals: edit rule"] = "Deals: изменить правило",
    ["Deals: remove rule"] = "Deals: удалить правило",
    ["Deals: rule for this item"] = "Deals: правило для этого товара",
    ["Delete rule"] = "Удалить правило",
    ["Do not mark"] = "Не помечать",
    ["General"] = "Общие",
    ["Gold threshold"] = "Порог в золоте",
    ["Gray \"no TTC data\" label"] = "Серая метка «нет данных TTC»",
    ["Guild trader listings cheaper than the Tamriel Trade Centre price are highlighted. A listing is a deal if it is cheaper by the percent OR saves the gold amount (for the whole listing). Items with your rule are marked with an eye."] =
        "У гильдейского торговца подсвечиваются лоты дешевле цены Tamriel Trade Centre. Лот выгодный, если он дешевле на заданный процент ИЛИ экономит заданную сумму золота (за весь лот). Товары с вашим правилом помечаются глазом.",
    ["Highlight color"] = "Цвет подсветки",
    ["Highlight deals"] = "Подсвечивать выгодные лоты",
    ["Highlight if the price per unit is not higher than this, whatever TTC says."] = "Подсвечивать, если цена за штуку не выше этой, независимо от TTC.",
    ["Highlighting off."] = "Подсветка выключена.",
    ["Highlighting on."] = "Подсветка включена.",
    ["Item rules"] = "Правила для товаров",
    ["Item"] = "Товар",
    ["Items without TTC data"] = "Товары без данных TTC",
    ["Minimum TTC entries"] = "Минимум записей в TTC",
    ["Never mark this item"] = "Никогда не помечать этот товар",
    ["No item rules yet. Right-click an item → Deals: rule for this item."] = "Правил пока нет. Правый клик по предмету → «Deals: правило для этого товара».",
    ["On this page: <<1>>."] = "На этой странице: <<1>>.",
    ["Percent threshold"] = "Порог в процентах",
    ["Prices based on fewer entries are not trusted (no highlight)."] = "Цене по меньшему числу записей не доверяем (без подсветки).",
    ["Rule created: <<1>>. Adjust it in the settings."] = "Правило создано: <<1>>. Настройте его в настройках.",
    ["Rule removed: <<1>>"] = "Правило удалено: <<1>>",
    ["Rules have priority over the general thresholds. Create one with right-click on an item (inventory, bank or guild trader) → Deals: rule for this item."] =
        "Правила важнее общих порогов. Создать: правый клик по предмету (в инвентаре, банке или у гильдейского торговца) → «Deals: правило для этого товара».",
    ["Saves at least, gold"] = "Экономия минимум, золото",
    ["Saving for the whole listing (price difference × stack size)."] = "Экономия за весь лот (разница в цене × размер стака).",
    ["Suggested: the lower bound of the TTC suggested price. Average: TTC average listing price. Sales: TTC average sale price."] =
        "Рекомендованная: нижняя граница рекомендованной цены TTC. Средняя: средняя цена выставленных лотов в TTC. Продаж: средняя цена реальных продаж в TTC.",
    ["TTC average price"] = "Средняя цена TTC",
    ["TTC average sale price"] = "Средняя цена продаж TTC",
    ["TTC suggested price"] = "Рекомендованная цена TTC",
    ["Target price per unit, gold"] = "Целевая цена за штуку, золото",
    ["Target price"] = "Целевая цена",
    ["never mark"] = "не помечать",
    ["no TTC data"] = "нет данных TTC",
    ["no conditions"] = "без условий",
    ["target <<1>>"] = "цель <<1>>",
    ["target"] = "цель",
}
