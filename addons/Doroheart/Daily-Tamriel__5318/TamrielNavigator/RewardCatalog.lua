-- Curated reward categories, keyed by stable quest IDs, not inferred from
-- player location. See CatalogSources.txt. These are estimates, not loot data.
local TN=TamrielNavigator
local groups={
    wrothgar={5504,5507,5514,5515,5509,5505,5519,5522,5523,5521,5518,5524},
    goldcoast={5603,5604,5605,5606},
    vivec={5918,5865,5906,5916,5866,5904,5962,5958,5934,5915,5961,5956},
    clockwork={6080,6089,6081,6088,6073,6079,6076,6077},
    summerset={6087,6085,6086,6082,6083,6084,6202,6166,6160,6158,6159,6152,6156,6157},
    murkmire={6267,6248,6264,6253,6247,6268,6235,6234,6237,6236,6233,6238},
    elsweyr={6361,6363,6356,6359,6362,6360,6379,6378,6382,6380,6381,6377},
    dragon={6384,6357},
    senchal={6421,6376,6423,6425,6422,6424,6419,6436,6438,6431,6437,6432},
    skyrim={6495,6520,6523,6524,6493,6494,6518,6519,6526,6527,6509,6517,6528,6512},
    markarth={6572,6573,6557,6567,6569,6571,6558,6559,6584,6585,6581,6582,6583,6556},
    leyawiin={6650,6652,6645,6649,6651,6653,6674,6665,6644,6675,6668,6673},
    fargrave={6719,6717,6720,6721,6716,6718,6713,6714,6715,6711,6710,6712},
    highisle={6821,6826,6805,6825,6818,6815,6812,6813,6809,6803,6807,6816,6822,6808},
    galen={6901,6899,6878,6881,6889,6890,6891,6892,6883,6884,6885,6886,6887,6888},
    necrom={7057,7056,7058,7037,7038,7036,7035,7034,7033,7043,7039,7044,7042,7041,7040},
    skingrad={7115,7114,7113,7112,7111,7108,7182,7110,7120,7119,7118,7117,7116,7109},
    solstice={7261,7263,7262,7267,7268,7269,7264,7266,7265,7270,7271,7272},
    trial={5087,5102,5171,5352,5894,6090,6192,6353,6503,6654,6783,7031,7212,7306},
}
local byQuest={}
for group,ids in pairs(groups) do
    for _,id in ipairs(ids) do byQuest[id]=group end
end
TN.RewardCatalog=byQuest
-- Localized descriptive labels rather than claiming exact in-game item names.
-- The live quest journal supersedes these labels when it supplies rewards.
local regions={
    en={wrothgar="Wrothgar",goldcoast="Gold Coast",vivec="Hall of Justice",clockwork="Clockwork City",summerset="Summerset",murkmire="Murkmire",elsweyr="Northern Elsweyr",dragon="Elsweyr dragon hunt",senchal="Senchal",skyrim="Western Skyrim",markarth="Markarth",leyawiin="Leyawiin",fargrave="Fargrave",highisle="High Isle",galen="Galen",necrom="Necrom",skingrad="Skingrad",solstice="Solstice"},
    ru={wrothgar="Ротгар",goldcoast="Золотой берег",vivec="Зал правосудия",clockwork="Заводной город",summerset="Саммерсет",murkmire="Мрачные топи",elsweyr="Северный Эльсвейр",dragon="Эльсвейр, охота на драконов",senchal="Сенчал",skyrim="Западный Скайрим",markarth="Маркарт",leyawiin="Лейавин",fargrave="Фаргрейв",highisle="Высокий остров",galen="Гален",necrom="Некром",skingrad="Скинград",solstice="Солстис"},
    de={wrothgar="Wrothgar",goldcoast="Goldküste",vivec="Halle der Gerechtigkeit",clockwork="Stadt der Uhrwerke",summerset="Sommersend",murkmire="Trübmoor",elsweyr="Nördliches Elsweyr",dragon="Elsweyr, Drachenjagd",senchal="Senchal",skyrim="Westliches Himmelsrand",markarth="Markarth",leyawiin="Leyawiin",fargrave="Ferngrab",highisle="Hochinsel",galen="Galen",necrom="Necrom",skingrad="Skingrad",solstice="Sonnenwende"},
    fr={wrothgar="Wrothgar",goldcoast="Côte d’or",vivec="Hall de la Justice",clockwork="Cité mécanique",summerset="Le Couchant",murkmire="Tourbevase",elsweyr="Elsweyr du Nord",dragon="Elsweyr, chasse aux dragons",senchal="Senchal",skyrim="Bordeciel occidental",markarth="Markarth",leyawiin="Leyawiin",fargrave="La Tombe du Fin Fond",highisle="Île-Haute",galen="Galen",necrom="Necrom",skingrad="Skingrad",solstice="Solstice"},
    es={wrothgar="Wrothgar",goldcoast="Costa de Oro",vivec="Salón de Justicia",clockwork="Ciudad Mecánica",summerset="Estivalia",murkmire="Ciénaga Negra",elsweyr="Elsweyr septentrional",dragon="Elsweyr, caza de dragones",senchal="Senchal",skyrim="Skyrim occidental",markarth="Markarth",leyawiin="Leyawiin",fargrave="Fargrave",highisle="Isla Alta",galen="Galen",necrom="Necrom",skingrad="Skingrad",solstice="Solsticio"},
    ja={wrothgar="ロスガー",goldcoast="ゴールドコースト",vivec="正義の館",clockwork="クロックワーク・シティ",summerset="サマーセット",murkmire="マークマイア",elsweyr="北エルスウェア",dragon="エルスウェア・ドラゴン討伐",senchal="センシャル",skyrim="西スカイリム",markarth="マルカルス",leyawiin="レヤウィン",fargrave="ファーグレイブ",highisle="ハイ・アイル",galen="ガレン",necrom="ネクロム",skingrad="スキングラード",solstice="ソルスティス"},
    zh={wrothgar="沃斯加",goldcoast="黄金海岸",vivec="正义大厅",clockwork="发条城",summerset="夏暮岛",murkmire="幽暗沼泽",elsweyr="北艾斯维尔",dragon="艾斯维尔猎龙",senchal="森查尔",skyrim="西天际",markarth="马卡斯",leyawiin="利雅文",fargrave="远墓",highisle="高岛",galen="盖伦",necrom="奈克罗姆",skingrad="斯金格拉德",solstice="至日岛"},
}
function TN.RewardRegionName(group)
    return (regions[TN.language] or regions.en)[group]
end
