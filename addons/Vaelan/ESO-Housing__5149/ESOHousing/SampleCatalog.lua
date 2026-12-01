-- A small public sample from https://esohousing.com/gallery for the UI preview.
-- Artwork slots are optional local .dds paths, supplied by a separate bundle.
ESOHousing.SampleCatalog = {
    notice = "Sample catalog",
    builders = {
        { id = "dghor", name = "D’Ghor", handle = "@CH4M43L30" },
        { id = "ahzidalthrones", name = "AhzidalThrones" },
        { id = "fabres", name = "Fabres" },
        { id = "aaron-maximus", name = "Aaron-Maximus", handle = "@Aaron-Maximus" },
        { id = "bethruz", name = "Bethruz" },
        { id = "grimmige-grim", name = "grimmige_grim" },
    },
    houses = {
        {
            id = "bloodtide-manor", title = "Bloodtide Manor", builderId = "dghor",
            server = "PC-EU", style = "Alinor", size = "Medium",
            visitOwner = "@CH4M43L30", visitHouseId = 111,
            summary = "A house exhibit built around the story of Haladion Varis and Larethiel Aravel.",
            summaryRu = "Дом, посвящённый истории Халадиона Вариса и Ларетиэль Аравел.",
        },
        { id = "den-of-clavicus-vile", title = "Den of Clavicus Vile", builderId = "ahzidalthrones", server = "PC-EU" },
        { id = "hakkvild-barrow", title = "Hakkvild Barrow", builderId = "ahzidalthrones", server = "PC-EU", style = "Nord", size = "Manor",
          visitOwner = "@AhzidalThrones", visitHouseId = 48 },
        {
            id = "library-of-kolbjorn", title = "Library of Kolbjorn", builderId = "ahzidalthrones", server = "PC-EU",
            summary = "An enchanter’s library tucked among the roots.",
            summaryRu = "Библиотека зачарователя, укрывшаяся среди корней.",
        },
        { id = "mephalas-hideout", title = "Mephala's Hideout", builderId = "ahzidalthrones", server = "PC-EU", style = "Dunmer", size = "Large",
          visitOwner = "@AhzidalThrones", visitHouseId = 21 },
        { id = "nocturnal-refuge", title = "Nocturnal Refuge", builderId = "ahzidalthrones", server = "PC-EU",
          visitOwner = "@AhzidalThrones", visitHouseId = 128 },
        { id = "pyramid-of-the-hunt", title = "Pyramid of the Hunt", builderId = "dghor", server = "PC-EU", style = "Daedric", size = "Manor",
          visitOwner = "@CH4M43L30", visitHouseId = 90 },
        { id = "silencers-sanctuary", title = "Silencer's Sanctuary", builderId = "ahzidalthrones", server = "PC-EU", style = "Dark Brotherhood", size = "Notable",
          visitOwner = "@AhzidalThrones", visitHouseId = 56 },
        {
            id = "shrine-to-nocturnal", title = "Shrine to Nocturnal", builderId = "fabres",
            server = "PC-NA", style = "Haunted", size = "Notable",
            summary = "A Valenwood cave shrine lit by blue vines and guarded by the Raven Specter.",
            summaryRu = "Святилище в пещере Валенвуда. Его освещают синие лозы, а охраняет Вороний призрак.",
        },
        {
            id = "town-of-sutch", title = "Town of Sutch", builderId = "aaron-maximus",
            server = "PC-EU", style = "Imperial", size = "Notable",
            summary = "A Colovian port with a dockside market and an upper town rising along the cliff.",
            summaryRu = "Коловианский порт с рынком у причалов и верхним городом на склоне утёса.",
        },
        {
            id = "five-moons-arboretum", title = "Five Moons Arboretum", builderId = "bethruz",
            server = "PC-EU", style = "Elsweyr", size = "Notable",
            summary = "Tamriel’s trees surround a forest home and a Finnish sauna by the lake.",
            summaryRu = "Среди деревьев Тамриэля стоят лесной дом и финская сауна на берегу озера.",
        },
        { id = "forgemaster-s-island", title = "Forgemaster's Island", builderId = "ahzidalthrones", server = "PC-EU", style = "Orc", size = "Notable" },
        { id = "plot-of-dagon", title = "Plot of Dagon", builderId = "ahzidalthrones", server = "PC-EU", style = "Daedric", size = "Notable" },
        { id = "ayleid-ruin-of-azura", title = "Ayleid Ruin of Azura", builderId = "ahzidalthrones", server = "PC-EU", style = "Ayleid", size = "Notable" },
        {
            id = "the-great-unknown", title = "The Great Unknown", builderId = "grimmige-grim",
            server = "PC-EU", style = "Dunmer", size = "Large",
            summary = "A place beyond Mournhold where the living come to say goodbye to the dead.",
            summaryRu = "Место за Морнхолдом, куда живые приходят проститься с умершими.",
        },
        {
            id = "maximus-grand-manor", title = "Maximus Grand Manor", builderId = "aaron-maximus",
            server = "PC-EU", style = "Imperial", size = "Notable",
            summary = "A marble estate with gilded halls, symmetrical colonnades, and water gardens.",
            summaryRu = "Мраморное поместье с позолоченными залами, симметричными колоннадами и садами с водоёмами.",
        },
        { id = "shrine-of-reman-i", title = "Shrine of Reman I", builderId = "aaron-maximus", server = "PC-EU", style = "Imperial", size = "Notable" },
        { id = "grand-cascade-lodge", title = "Grand Cascade Lodge", builderId = "grimmige-grim", server = "PC-EU", style = "Barbaric", size = "Notable" },
        { id = "aquatic-library", title = "Aquatic Library", builderId = "grimmige-grim", server = "PC-EU", style = "Murkmire", size = "Manor" },
    },
}

local exhibitTitles = {
    ["bloodtide-manor"] = "Bloodtide Manor",
    ["den-of-clavicus-vile"] = "Логово Клавикуса Вайла",
    ["hakkvild-barrow"] = "Курган Хакквильда",
    ["library-of-kolbjorn"] = "Библиотека Кольбьорна",
    ["mephalas-hideout"] = "Укрытие Мефалы",
    ["nocturnal-refuge"] = "Приют Ноктюрнал",
    ["pyramid-of-the-hunt"] = "Пирамида Охоты",
    ["silencers-sanctuary"] = "Убежище Безмолвного",
}
-- Public carousel order and grid counters from the sampled gallery. Refreshes
-- use staged snapshots rather than treating these figures as live.
local featured = {
    "forgemaster-s-island", "plot-of-dagon", "ayleid-ruin-of-azura", "the-great-unknown",
    "maximus-grand-manor", "shrine-of-reman-i", "grand-cascade-lodge", "aquatic-library",
}
local featuredById = {}
for order, id in ipairs(featured) do
    featuredById[id] = order
end
local views = {
    ["bloodtide-manor"] = 114, ["den-of-clavicus-vile"] = 41, ["hakkvild-barrow"] = 49,
    ["library-of-kolbjorn"] = 50, ["mephalas-hideout"] = 38, ["nocturnal-refuge"] = 39,
    ["pyramid-of-the-hunt"] = 1, ["silencers-sanctuary"] = 46, ["shrine-to-nocturnal"] = 58,
    ["town-of-sutch"] = 105, ["five-moons-arboretum"] = 101, ["forgemaster-s-island"] = 182,
    ["plot-of-dagon"] = 157, ["ayleid-ruin-of-azura"] = 162, ["the-great-unknown"] = 1062,
    ["maximus-grand-manor"] = 531, ["shrine-of-reman-i"] = 1229, ["grand-cascade-lodge"] = 781,
    ["aquatic-library"] = 725,
}
local liked = { ["maximus-grand-manor"] = 1, ["grand-cascade-lodge"] = 1, ["aquatic-library"] = 1 }
for _, house in ipairs(ESOHousing.SampleCatalog.houses) do
    house.webSlug = house.id
    local exhibitTitle = exhibitTitles[house.id]
    house.titleRu = exhibitTitle ~= house.title and exhibitTitle or nil
    house.signatureTour = exhibitTitle ~= nil
    house.featuredOrder = featuredById[house.id]
    house.viewCount = views[house.id]
    house.likeCount = liked[house.id] or 0
end
