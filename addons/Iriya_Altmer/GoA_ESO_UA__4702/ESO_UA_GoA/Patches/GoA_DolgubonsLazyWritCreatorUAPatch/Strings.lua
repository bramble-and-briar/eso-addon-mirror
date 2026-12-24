-----------------------------------------------------------------------------------
-- GoA UA Patch for Dolgubon's Lazy Writ Creator
-- Файл: Strings.lua - переклад інтерфейсу аддона українською.
--
-- ВАЖЛИВО: це лише ДОДАТКОВІ переклади «ключ -> текст». Файл нічого не підміняє
-- в коді основного аддона. Якщо в новій версії аддона з'явиться ключ, якого
-- тут немає, аддон просто покаже англійський текст - і нічого не зламається.
-- Тип значення (текст чи функція) має збігатися з оригіналом, інакше Patch.lua
-- такий рядок пропустить.
-----------------------------------------------------------------------------------

GoA_LWC_UA = GoA_LWC_UA or {}
local M = GoA_LWC_UA

-- ============================================================================
-- WritCreater.strings  (повідомлення, що показуються під час роботи)
-- ============================================================================
M.strings = {}
local S = M.strings

local function numberText(current)
	local ok, text = pcall(function()
		return zo_strformat(SI_NUMBER_FORMAT, ZO_AbbreviateNumber(current, NUMBER_ABBREVIATION_PRECISION_TENTHS, USE_LOWERCASE_NUMBER_SUFFIXES))
	end)
	if ok and text then return text end
	return tostring(current)
end

S["runeReq"] = function(essence, potency, taStack, essenceStack, potencyStack)
	return zo_strformat("|c2dff00Знадобиться 1/<<3>> |rTa|c2dff00, 1/<<4>> |cffcc66<<1>>|c2dff00 та 1/<<5>> |c0066ff<<2>>|r",
		essence, potency, taStack, essenceStack, potencyStack)
end

S["runeMissing"] = function(ta, essence, potency)
	local missing = {}
	if not ta["bag"] then
		missing[#missing + 1] = "|rTa|cf60000"
	end
	if not essence["bag"] then
		missing[#missing + 1] = "|cffcc66" .. essence["slot"] .. "|cf60000"
	end
	if not potency["bag"] then
		missing[#missing + 1] = "|c0066ff" .. potency["slot"] .. "|r"
	end
	local text = ""
	for i = 1, #missing do
		if i == 1 then
			text = "|cff3333Не вдалося створити гліф. У вас немає: " .. missing[i]
		else
			text = text .. " або " .. missing[i]
		end
	end
	return text
end

S["notEnoughSkill"]       = "У вас замало навичок ремесла, щоб створити потрібне спорядження"
S["smithingMissing"]      = "\n|cf60000Бракує матеріалів|r"
S["craftAnyway"]          = "Створити попри все"
S["smithingEnough"]       = "\n|c2dff00Матеріалів достатньо|r"
S["craft"]                = "|c00ff00Створити|r"
S["crafting"]             = "|c00ff00Створення...|r"
S["craftIncomplete"]      = "|cf60000Створення не завершено.\nПотрібно більше матеріалів.|r"
S["moreStyle"]            = "|cf60000У вас немає придатних матеріалів стилю.\nПеревірте інвентар, досягнення та налаштування|r"
S["moreStyleSettings"]    = "|cf60000У вас немає придатних матеріалів стилю.\nМожливо, треба дозволити більше стилів у налаштуваннях|r"
S["moreStyleKnowledge"]   = "|cf60000У вас немає придатних матеріалів стилю.\nМожливо, треба вивчити більше стилів|r"

S["dailyreset"] = function(till, stamp)
	local h, m = till["hour"], till["minute"]
	if h == 0 then
		if m == 0 then
			return "До щоденного скидання лишилося менше хвилини!"
		end
		return "До щоденного скидання: " .. m .. " хв!"
	end
	return "До щоденного скидання: " .. h .. " год " .. m .. " хв"
end

S["complete"]             = "|c00FF00Розпорядження виконано.|r"
S["craftingstopped"]      = "Створення зупинено. Перевірте, чи аддон створює правильний предмет."

S["smithingReqM"] = function(amount, type, more)
	return zo_strformat("Буде використано <<1>> <<2>> (|cf60000бракує: <<3>>|r)", amount, type, more)
end
S["smithingReq"] = function(amount, type, current)
	return zo_strformat("Буде використано <<1>> <<2>> (|c2dff00є: <<3>>|r)", amount, type, numberText(current))
end

S["lootReceived"]         = "<<3>> <<1>> отримано (у вас: <<2>>)"
S["lootReceivedM"]        = "<<1>> отримано "
S["countSurveys"]         = "Ремісничих оглядів: <<1>>"
S["countVouchers"]        = "Незароблених ваучерів розпоряджень: <<1>>"
S["includesStorage"] = function(type)
	local a = { "огляди", "майстерні розпорядження" }
	a = a[type]
	return zo_strformat("У кількість включено й такі предмети зі сховища в будинку: <<1>>", a)
end
S["surveys"]              = "Ремісничі огляди"
S["sealedWrits"]          = "Запечатані розпорядження"

S["newMasterWritSmithToCraft"] = function(link, trait, style, quality, writName, usedMimicStone)
	if usedMimicStone then
		return zo_strformat("<<t:5>>: створення CP150 <<t:1>> (особливість: <<t:2>>, стиль: <<t:3>>, якість: <<t:4>>) за допомогою каменя-міміка", link, trait, style, quality, writName)
	else
		return zo_strformat("<<t:5>>: створення CP150 <<t:1>> (особливість: <<t:2>>, стиль: <<t:3>>, якість: <<t:4>>)", link, trait, style, quality, writName)
	end
end

S["withdrawItem"] = function(amount, link, remaining)
	return "Dolgubon's Lazy Writ Crafter забрав: " .. amount .. " × " .. link .. " (у банку лишилося: " .. remaining .. ")"
end

S["fullBag"]              = "У торбі немає вільного місця. Звільніть місце."
S["masterWritSave"]       = "Dolgubon's Lazy Writ Crafter вберіг вас від випадкового прийняття майстерного розпорядження! Щоб вимкнути цю функцію, зайдіть у налаштування."
S["missingLibraries"]     = "Dolgubon's Lazy Writ Crafter потребує окремих бібліотек. Завантажте, установіть або ввімкніть такі бібліотеки: "
S["resetWarningMessageText"]  = "Щоденне скидання розпоряджень відбудеться через <<1>> год <<2>> хв\nЦе попередження можна налаштувати або вимкнути в налаштуваннях"
S["resetWarningExampleText"]  = "Так виглядатиме попередження"
S["lowInventory"]         = "\nУ вас лишилося вільних місць: <<1>>. Їх може не вистачити"
S["masterWritQueueCleared"]   = "Чергу створення майстерних розпоряджень очищено"
S["multiplierCraftPrediction"] = "Створення предметів: <<2>> (циклів розпоряджень: <<1>>)"

S["alchemyNoCombo"]       = "Не знайдено достатньо дешевої відомої комбінації реагентів. Спробуйте роздобути інші алхімічні предмети"
S["alchemyMissing"] = function(missingTable)
	local linkOf = getItemLinkFromItemId or function(id)
		return "|H0:item:" .. tostring(id) .. ":0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
	end
	local out = "Вам бракує: "
	for missingItemId, _ in pairs(missingTable or {}) do
		out = out .. linkOf(missingItemId) .. " "
	end
	return out .. " щоб створити найдешевшу комбінацію"
end
S["alchemyLowPassive"]    = "Ви вибрали створення повного стека, але пасивні вміння множення створення не активні"
S["alchemyCraftReqs"]     = "Буде використано: <<t:4>> × <<t:1>>, <<t:4>> × <<t:2>> та <<t:4>> × <<t:3>>"
S["alchemyMasterReqs"]    = "<<t:1>>: створення <<t:2>> із <<t:3>>, <<t:4>> та <<t:5>>"

S["depositGold"]          = "Writ Crafter: вкладаю золото (<<1>>)"
S["depositItemMissing"]   = "Writ Crafter: не вдалося знайти <<t:1>> для вкладання. Предмет могли знищити або перемістити"
S["depositItem"]          = "Writ Crafter: вкладаю <<t:1>>"
S["welcomeMessage"]       = "Дякуємо, що встановили Dolgubon's Lazy Writ Crafter! Зазирніть у налаштування, щоб підлаштувати аддон під себе"
S["keybindStripBlurb"]    = "Створити предмети для розпоряджень"
S["pressToCraft"]         = "\nНатисніть |t32:32:<<1>>|t, щоб створити"
S["goldenPursuitCraft"]   = "Створити комплектні предмети для незавершених золотих прагнень?\n(Може нічого не вийти. Лише сокира, лук, перстень або мантія; використовується залізо)"
S["fullInventory"]        = "Ваш інвентар заповнений"
S["provisioningUnknownRecipe"] = "Ви не знаєте рецепта: <<1>>"
S["provisioningCraft"]    = "Writ Crafter створить: <<1>>"
S["transmuteLooted"]      = "Каменів трансмутації отримано: <<1>> (у вас: <<2>>)"
S["transmuteLimitApproach"] = "Ви наближаєтеся до ліміту каменів трансмутації. Якщо скриня перевищить ліміт, Writ Crafter не забиратиме камені."
S["transmuteLimitHit"]    = "Забрати ці камені означало б перевищити ліміт, тому не забрано каменів трансмутації: <<1>>"
S["lootingMarkJunk"]      = "Writ Crafter: <<1>> позначено як мотлох"
S["lootingDestroyItem"]   = "Writ Crafter: <<1>> знищено, бо ви так налаштували"
S["lootingDeconItem"]     = "Writ Crafter: <<1>> поставлено в чергу на розбирання"
S["lootingDeposit"]       = "Writ Crafter: предметів у черзі на вкладання до банку: <<1>>"
S["mailComplete"]         = "Writ Crafter: збирання пошти завершено"
S["mailNumLoot"]          = "Writ Crafter: знайдено листів від найманців: <<1>>"
S["masterRecipeUnknown"]  = "<<t:1>>: не вдалося поставити в чергу, бо ви не знаєте рецепта: <<t:2>>"
S["masterEnchantCraft"]   = "<<t:1>>: створення <<t:2>>"
S["masterRecipeCraft"]    = "<<t:1>>: створення <<t:3>> × <<t:2>>"
S["masterRecipeError"]    = "<<1>>: не вдалося поставити розпорядження в чергу. Можливо, ви не знаєте потрібного рецепта"
S["masterQueueNotFound"]  = "Не вдалося визначити, скільки предметів створювати. Спробуйте прийняти розпорядження."
S["masterQueueBlurb"]     = "Створити розпорядження"
S["masterQueueSummary"]   = "Writ Crafter поставив у чергу запечатаних розпоряджень: <<1>>"
S["abandonQuestBanItem"]  = "Writ Crafter скасував завдання «<<1>>», бо воно потребує «<<2>>», а це заборонено в налаштуваннях"
S["writBufferNotification"] = "Буфер завдань для розпоряджень від Lazy Writ Crafter™ не дає прийняти це завдання"
S["masterStopAcceptNoCraftSkill"] = "Lazy Writ Crafter™ не дав прийняти це розпорядження, бо ви не можете його створити"
S["stealingProtection"]   = "Lazy Writ Crafter™ вберіг вас від крадіжки під час виконання розпоряджень!"
S["statsWitsDone"]        = "Виконано розпоряджень: <<1>> (за останні дні: <<2>>)"
S["deconstructSuccess"]   = "Writ Crafter: розібрано <<1>>"
S["potion"]               = "зілля"
S["poison"]               = "отрута"
S["junkSold"]             = "Writ Crafter: увесь мотлох продано"
S["boxLootRemaining"]     = "Скринь лишилося: <<1>>/<<2>>"
S["aethericCipherCongrats"] = "Ви щойно отримали |H0:item:115028:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h!! Вітаємо!"

-- ============================================================================
-- WritCreater.optionStrings  (меню налаштувань)
-- ============================================================================
M.optionStrings = {}
local O = M.optionStrings

O["nowEditing"]                  = "Ви змінюєте налаштування: %s"
O["accountWide"]                 = "для всього акаунта"
O["characterSpecific"]           = "для цього персонажа"
O["useCharacterSettings"]        = "Налаштування персонажа"
O["useCharacterSettingsTooltip"] = "Використовувати окремі налаштування лише для цього персонажа"
O["style tooltip"] = function(styleName, styleStone)
	return zo_strformat("Дозволити стиль <<1>> (потрібен матеріал стилю: " .. tostring(styleStone) .. ") для створення предметів", styleName)
end
O["show craft window"]           = "Показувати вікно створення"
O["show craft window tooltip"]   = "Показує вікно аддона, коли ви біля ремісничої станції"
O["autocraft"]                   = "Автостворення"
O["autocraft tooltip"]           = "Якщо ввімкнено, аддон почне створювати предмети одразу, щойно ви підійдете до станції. Якщо вікно приховане, автостворення завжди ввімкнене."
O["blackmithing"]                = "Ковальство"
O["blacksmithing tooltip"]       = "Увімкнути аддон для ковальства"
O["clothing"]                    = "Кравецтво"
O["clothing tooltip"]            = "Увімкнути аддон для кравецтва"
O["enchanting"]                  = "Зачарування"
O["enchanting tooltip"]          = "Увімкнути аддон для зачарування"
O["alchemy"]                     = "Алхімія"
O["alchemy tooltip"]             = "Увімкнути аддон для алхімії. Бажано заздалегідь створити стеки потрібних предметів, але створення теж підтримується"
O["alchemyChoices"]              = { "Вимкнено", "Усі можливості", "Без автостворення" }
O["provisioning"]                = "Провіант"
O["provisioning tooltip"]        = "Увімкнути аддон для кулінарії. Бажано заздалегідь створити стеки потрібних предметів, але створення теж підтримується"
O["woodworking"]                 = "Теслярство"
O["woodworking tooltip"]         = "Увімкнути аддон для теслярства"
O["jewelry crafting"]            = "Ювелірство"
O["jewelry crafting tooltip"]    = "Увімкнути аддон для ювелірства"
O["writ grabbing"]               = "Забирати предмети для розпоряджень"
O["writ grabbing tooltip"]       = "Забирати з банку предмети, потрібні для розпоряджень (корінь нірну, Ta тощо)"
O["style stone menu"]            = "Використовувані матеріали стилю"
O["style stone menu tooltip"]    = "Виберіть, які матеріали стилю може використовувати аддон"
O["exit when done"]              = "Закривати вікно створення"
O["exit when done tooltip"]      = "Закривати вікно створення, коли все створено"
O["automatic complete"]          = "Автоматичний діалог завдання"
O["automatic complete tooltip"]  = "Автоматично приймає й здає розпорядження біля дошок розпоряджень і замовників"
O["new container"]               = "Зберігати позначку «нове»"
O["new container tooltip"]       = "Зберігати позначку «нове» на скринях-нагородах за розпорядження"
O["master"]                      = "Майстерні розпорядження"
O["master tooltip"]              = "Якщо ввімкнено, аддон створюватиме предмети для ваших активних майстерних розпоряджень"
O["right click to craft"]        = "Створення правою кнопкою"
O["right click to craft tooltip"] = "Якщо ввімкнено, аддон створюватиме предмети для запечатаного розпорядження після кліку на ньому правою кнопкою. Для цього має бути ввімкнена LibCustomMenu"
O["crafting submenu"]            = "Щоденні розпорядження для створення"
O["crafting submenu tooltip"]    = "Вимкнути аддон для окремих ремесел"
O["timesavers submenu"]          = "Економія часу"
O["timesavers submenu tooltip"]  = "Різні дрібні зручності"
O["loot container"]              = "Відкривати скриню одразу"
O["loot container tooltip"]      = "Забирати вміст скринь-нагород за розпорядження, щойно ви їх отримали"
O["master writ saver"]           = "Берегти майстерні розпорядження"
O["master writ saver tooltip"]   = "Не дає випадково прийняти майстерні розпорядження"
O["loot output"]                 = "Сповіщення про цінну нагороду"
O["loot output tooltip"]         = "Показувати повідомлення, коли за розпорядження випало щось цінне"
O["autoloot behaviour"]          = "Поведінка автозбору"
O["autoloot behaviour tooltip"]  = "Виберіть, коли аддон має автоматично забирати вміст скринь-нагород за розпорядження"
O["autoloot behaviour choices"]  = { "Як у налаштуваннях ігрового процесу", "Автозбір", "Ніколи не збирати автоматично" }
O["hide when done"]              = "Ховати після завершення"
O["hide when done tooltip"]      = "Ховати вікно аддона, коли все створено"
O["reticleColour"]               = "Змінювати колір приціла"
O["reticleColourTooltip"]        = "Змінює колір приціла, якщо біля станції у вас є виконане або невиконане розпорядження"
O["autoCloseBank"]               = "Автоматичний діалог банку"
O["autoCloseBankTooltip"]        = "Автоматично відкривати й закривати діалог банку, якщо є що забрати"
O["despawnBanker"]               = "Відпускати банкіра (зняття)"
O["despawnBankerTooltip"]        = "Автоматично виходити з діалогу й відпускати банкіра після зняття предметів"
O["despawnBankerDeposit"]        = "Відпускати банкіра (вкладання)"
O["despawnBankerDepositTooltip"] = "Автоматично відпускати банкіра після вкладання предметів"
O["dailyResetWarnTime"]          = "Хвилин до скидання"
O["dailyResetWarnTimeTooltip"]   = "За скільки хвилин до щоденного скидання показувати попередження"
O["dailyResetWarnType"]          = "Попередження про скидання"
O["dailyResetWarnTypeTooltip"]   = "Як саме показувати попередження про наближення щоденного скидання"
O["dailyResetWarnTypeChoices"]   = { "Немає", "Оголошення", "Угорі праворуч", "Чат", "Спливне вікно", "Усе" }
O["stealingProtection"]          = "Захист від крадіжок"
O["stealingProtectionTooltip"]   = "Не дає красти, поки у вашому журналі є розпорядження"
O["noDELETEConfirmJewelry"]      = "Легке видалення ювелірних розпоряджень"
O["noDELETEConfirmJewelryTooltip"] = "Автоматично вписує слово DELETE у вікно підтвердження видалення ювелірного розпорядження"
O["suppressQuestAnnouncements"]  = "Ховати оголошення розпоряджень"
O["suppressQuestAnnouncementsTooltip"] = "Ховає текст у центрі екрана, коли ви починаєте розпорядження або створюєте для нього предмет"
O["questBuffer"]                 = "Буфер завдань для розпоряджень"
O["questBufferTooltip"]          = "Залишає запас місця в журналі завдань, щоб завжди можна було взяти розпорядження"
O["craftMultiplier"]             = "Множник створення (спорядження й гліфи)"
O["craftMultiplierTooltip"]      = "Створювати кілька копій кожного потрібного предмета, щоб не робити їх знову, коли це розпорядження трапиться наступного разу. Увага: на кожну одиницю понад 1 залишайте приблизно 37 вільних місць в інвентарі"
O["craftMultiplierConsumables"]  = "Множник створення (алхімія й кулінарія)"
O["craftMultiplierConsumablesTooltip"] = "«Одне створення» виконує одну дію створення, яку можуть примножити пасивні вміння. «Повний стек» створить 100 потрібних предметів, якщо у вас є пасивні вміння множення"
O["craftMultiplierConsumablesChoices"] = { "Одне створення", "Повний стек" }
O["hireling behaviour"]          = "Дії з листами від найманців"
O["hireling behaviour tooltip"]  = "Що робити з листами від найманців"
O["hireling behaviour choices"]  = { "Нічого", "Забрати й видалити", "Лише забрати" }

O["allReward"]                   = "Усі ремесла"
O["allRewardTooltip"]            = "Дія для всіх ремесел"
O["sameForALlCrafts"]            = "Те саме для всіх"
O["sameForALlCraftsTooltip"]     = "Використати один варіант для нагород цього типу в усіх ремеслах"
O["1Reward"]                     = "Ковальство"
O["2Reward"]                     = "Те саме для всіх"
O["3Reward"]                     = "Те саме для всіх"
O["4Reward"]                     = "Те саме для всіх"
O["5Reward"]                     = "Те саме для всіх"
O["6Reward"]                     = "Те саме для всіх"
O["7Reward"]                     = "Те саме для всіх"

O["matsRewardTooltip"]           = "Що робити з матеріалами-нагородами"
O["matsReward"]                  = "Матеріали-нагороди"
O["surveyReward"]                = "Огляди-нагороди"
O["surveyRewardTooltip"]         = "Що робити з оглядами-нагородами"
O["masterReward"]                = "Нагороди майстерних розпоряджень"
O["masterRewardTooltip"]         = "Що робити з нагородами майстерних розпоряджень"
O["repairReward"]                = "Комплекти для лагодження"
O["repairRewardTooltip"]         = "Що робити з комплектами для лагодження"
O["ornateReward"]                = "Оздоблене спорядження"
O["ornateRewardTooltip"]         = "Що робити з оздобленим спорядженням"
O["intricateReward"]             = "Витончене спорядження"
O["intricateRewardTooltip"]      = "Що робити з витонченим спорядженням"
O["soulGemReward"]               = "Порожні камені душ"
O["soulGemTooltip"]              = "Що робити з порожніми каменями душ"
O["glyphReward"]                 = "Гліфи"
O["glyphRewardTooltip"]          = "Що робити з гліфами"
O["recipeReward"]                = "Рецепти"
O["recipeRewardTooltip"]         = "Що робити з рецептами"
O["fragmentReward"]              = "Фрагменти Псіїків"
O["fragmentRewardTooltip"]       = "Що робити з фрагментами Псіїків"
O["currencyReward"]              = "Золото"
O["currencyRewardTooltip"]       = "Що робити із золотом-нагородою"
O["goldMatReward"]               = "Золоті матеріали (лише без ESO Plus)"
O["goldMatRewardTooltip"]        = "Що робити із золотими матеріалами з нагород. Для підписників ESO Plus ігнорується"

O["writRewards submenu"]         = "Обробка нагород за розпорядження"
O["writRewards submenu tooltip"] = "Що робити з усіма нагородами за розпорядження"

O["jubilee"]                     = "Відкривати ювілейні скрині й скрині Зеніфара"
O["jubilee tooltip"]             = "Автоматично забирає вміст ювілейних скринь і скринь Зеніфара"
O["skin"]                        = "Вигляд Writ Crafter"
O["skinTooltip"]                 = "Вигляд інтерфейсу Writ Crafter"
O["skinOptions"]                 = { "Типовий", "Сирний", "Козячий", "Казковий" }
O["goatSkin"]                    = "Козячий"
O["cheeseSkin"]                  = "Сирний"
O["fabulousSkin"]                = "Казковий"
O["defaultSkin"]                 = "Типовий"
O["rewardChoices"]               = { "Нічого", "У банк", "Мотлох", "Знищити", "Розібрати" }
O["scan for unopened"]           = "Відкривати скрині під час входу"
O["scan for unopened tooltip"]   = "Під час входу в гру шукати в торбі нерозкриті скрині з нагородами за розпорядження й намагатися їх відкрити"

O["smart style slot save"]       = "Спершу найменші стеки"
O["smart style slot save tooltip"] = "Без ESO Plus аддон намагатиметься економити місце, використовуючи спершу менші стеки матеріалів стилю"
O["abandon quest for item"]      = "Розпорядження зі «здайте <<1>>»"
O["abandon quest for item tooltip"] = "Якщо ВИМКНЕНО, розпорядження, у яких треба здати <<1>>, скасовуватимуться автоматично. Завдання, у яких треба створити предмет із <<1>>, ніколи не скасовуються"
O["status bar submenu"]          = "Панель стану"
O["status bar submenu tooltip"]  = "Налаштування панелі стану розпоряджень"
O["showStatusBar"]               = "Показувати панель стану"
O["showStatusBarTooltip"]        = "Показати або сховати панель стану завдань"
O["statusBarIcons"]              = "Значки"
O["statusBarIconsTooltip"]       = "Показувати значки ремесел замість літер для кожного типу розпоряджень"
O["transparentStatusBar"]        = "Прозора панель стану"
O["transparentStatusBarTooltip"] = "Зробити панель стану прозорою"
O["statusBarInventory"]          = "Лічильник інвентаря"
O["statusBarInventoryTooltip"]   = "Додати до панелі стану лічильник вільних місць в інвентарі"
O["incompleteColour"]            = "Колір невиконаного завдання"
O["completeColour"]              = "Колір виконаного завдання"
O["smartMultiplier"]             = "Розумний множник"
O["smartMultiplierTooltip"]      = "Якщо ввімкнено, Writ Crafter створюватиме предмети на весь 3-денний цикл розпоряджень, а також перевірить, які потрібні предмети у вас уже є, і врахує їх. Якщо вимкнено, він просто створюватиме кілька копій предметів для розпоряджень поточного дня"
O["craftHousePort"]              = "Телепорт до ремісничого будинку"
O["craftHousePortTooltip"]       = "Телепортує до загальнодоступного ремісничого будинку. Якщо ви користуєтеся цим часто, зробіть собі ярлик через LibRadialMenu"
O["craftHousePortButton"]        = "Телепорт"
O["reportBug"]                   = "Повідомити про помилку"
O["reportBugTooltip"]            = "Відкриває тему для повідомлень про помилки саме в консольній версії Writ Crafter. Спершу перевірте, чи про цю проблему вже не повідомляли."
O["openUrlButtonText"]           = "Відкрити посилання"
O["donate"]                      = "Підтримати автора"
O["donateTooltip"]               = "Підтримати Dolgubon через PayPal"
O["writStats"]                   = "Статистика розпоряджень"
O["writStatsTooltip"]            = "Переглянути історичну статистику нагород за розпорядження, виконані з установленим аддоном. Якщо ви користуєтеся цим часто, зробіть собі ярлик через LibRadialMenu"
O["writStatsButton"]             = "Відкрити вікно"
O["queueWrits"]                  = "Поставити в чергу всі запечатані розпорядження"
O["queueWritsTooltip"]           = "Поставити в чергу всі запечатані розпорядження з вашого інвентаря. Якщо ви користуєтеся цим часто, зробіть собі ярлик через LibRadialMenu"
O["queueWritsButton"]            = "У чергу"
O["mainSettings"]                = "Основні налаштування"
O["statusBarHorizontal"]         = "Положення по горизонталі"
O["statusBarHorizontalTooltip"]  = "Положення панелі стану по горизонталі"
O["statusBarVertical"]           = "Положення по вертикалі"
O["statusBarVerticalTooltip"]    = "Положення панелі стану по вертикалі"
O["keepItemWritFormat"]          = "Залишати: <<1>>"
O["npcStyleStoneReminder"]       = "Нагадування: базові матеріали рас можна купити в будь-якого торговця-ремісника за 15 золотих за штуку"
O["voucherCount"]                = "Порахувати незароблені ваучери розпоряджень"
O["voucherCountTooltip"]         = "Виводить загальну кількість ваучерів розпоряджень з усіх запечатаних майстерних розпоряджень в інвентарі та банку"
O["surveyCount"]                 = "Порахувати огляди"
O["surveyCountTooltip"]          = "Виводить розбивку за кількістю оглядів в інвентарі та банку"
O["mimicStoneUse"]               = "Камені-міміки для майстерних розпоряджень"
O["mimicStoneUseTooltip"]        = "Визначає, як використовувати камені-міміки для майстерних розпоряджень. Очищає поточну чергу майстерних розпоряджень\nКамені-міміки ніколи не використовуються для щоденних розпоряджень. (Купуйте в торговців за 15 золотих за штуку)"
O["mimicStoneUseChoices"]        = { "Не використовувати", "Завжди використовувати", "Якщо немає матеріалів стилю", "Якщо ціна > 1 тис.", "Якщо ціна > 3 тис." }
O["masterWritQueueCleared"]      = "Чергу створення майстерних розпоряджень очищено"
O["onomatopoeia"]                = "Звуконаслідування під час створення"
O["onomatopoeiaTooltip"]         = "Вмикає звуконаслідування під час створення з першоквітневого жарту LWC 2026"
O["showBoxCountdown"]            = "Показувати лічильник скринь"
O["showBoxCountdownTooltip"]     = "Показувати лічильник скринь, що лишилися"

-- Назви прив'язок клавіш (створюються основним аддоном через ZO_CreateStringId)
M.bindings = {
	["SI_BINDING_NAME_WRIT_CRAFTER_CRAFT_ITEMS"] = "Створити предмети",
	["SI_BINDING_NAME_WRIT_CRAFTER_OPEN"]         = "Показати вікно статистики Writ Crafter",
	["SI_CRAFT_SEALED_WRIT"]                      = "Створити розпорядження",
}
