-- Ukrainian names of resource nodes, exactly as ESO_UA_GoA shows them (compass, reticle) -> their kind in NodeDetection.
-- The case does not matter. A name changes in src/lang and here in the same commit: `ua.py compat` compares both.

GoA_NodeDetectionUA = GoA_NodeDetectionUA or {}

GoA_NodeDetectionUA.names = {
	ENCHANTING = {
		"Рунний камінь", -- runestone
	},
	FLOWER = {
		"Благословенний будяк", -- blessed thistle
		"Полин",                -- wormwood
		"Лучна жеруха",         -- lady's smock
		"Синяк",                -- bugloss
		"Драконів терен",       -- dragonthorn
		"Гірська квітка",       -- mountain flower
		"Орлики",               -- columbine
		"Волошка",              -- corn flower
		"Беладонна",            -- nightshade
	},
	WATERPLANT = {
		"Корінь Нірну",    -- nirnroot
		"Водяний гіацинт", -- water hyacinth
	},
	MUSHROOM = {
		"Гриб-веселка",        -- stinkhorn
		"Ентолома блакитна",   -- blue entoloma
		"Блювотна сироїжка",   -- emetic russula
		"Фіолетовий гнойовик", -- violet coprinus
		"Гниль Наміри",        -- namira's rot
		"Білошапка",           -- white cap
		"Сяйна сироїжка",      -- luminous russula
		"Імповий гриб",        -- imp stool
	},
	WOODWORKING = {
		"Тис",            -- yew
		"Клен",           -- maple
		"Дуб",            -- oak
		"Бук",            -- beech
		"Гікорі",         -- hickory
		"Нічне дерево",   -- nightwood
		"Ясен",           -- ash
		"Береза",         -- birch
		"Махагоні",       -- mahogany
		"Рубіновий ясен", -- ruby ash wood
		"Обрізки дерева", -- scrap wood
	},
	CLOTHING = {
		"Ебенова нитка",   -- ebonthread
		"Джут",            -- jute
		"Льон",            -- flax
		"Павучий шовк",    -- spidersilk
		"Бавовна",         -- cotton
		"Цвіт порожнечі",  -- void bloom
		"Креш-трава",      -- kreshweed
		"Срібна трава",    -- silverweed
		"Залізна трава",   -- ironweed
		"Шовк пращурів",   -- ancestor silk
		"Порвана тканина", -- torn cloth
	},
	BLACKSMITH = {
		"Ебенова руда",              -- ebony ore
		"Залізна руда",              -- iron ore
		"Високоякісна залізна руда", -- high iron ore
		"Орихалкова руда",           -- orichalcum ore
		"Двемерська руда",           -- dwarven ore
		"Кальцинієва руда",          -- calcinium ore
		"Галатитова руда",           -- galatite ore
		"Ртутна руда",               -- quicksilver ore
		"Руда каменю порожнечі",     -- voidstone ore
		"Рубедитова руда",           -- rubedite ore
		"Олов'яна жила",             -- pewter seam
		"Платинова жила",            -- platinum seam
		"Мідна жила",                -- copper seam
		"Срібна жила",               -- silver seam
		"Електрумова жила",          -- electrum seam
	},
	WATER = {
		"Чиста вода",     -- pure water
		"Бурдюк з водою", -- water skin
		"Питні рідини",   -- potable liquids
	},
	HERBALIST = {
		"Сумка травника", -- herbalist's satchel
	},
	CRIMSON = {
		"Багряний корінь Нірну", -- crimson nirnroot
	},
}
