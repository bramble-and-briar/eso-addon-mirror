local RMS = RobusMatrixschrank

-- ========================================
-- BUFFFOOD DATENBANK
-- ========================================

RMS.FoodData = {}

-- ========================================
-- STANDARD BUFFFOOD
-- ========================================

local foodIds = {

    [17407] = "Maximales Leben",

    [61218] = "Tri-Stat Bufffood",

    [61255] = "Leben und Ausdauer",

    [61257] = "Leben und Magicka",

    [61259] = "Maximales Leben",

    [61260] = "Maximale Magicka",

    [61261] = "Maximale Ausdauer",

    [61294] = "Magicka und Ausdauer",

    [66128] = "Maximale Magicka",

    [66130] = "Maximale Ausdauer",

    [66551] = "Maximales Leben",

    [66568] = "Maximale Magicka",

    [66576] = "Maximale Ausdauer",

    [68411] = "Kronen-Mahlzeit",

    [72816] = "Leben und Magickaregeneration",

    [72819] = "Leben und Ausdauerregeneration",

    [72822] = "Leben und Lebensregeneration",

    [72824] = "Geräucherte Bärenlende",

    [72956] = "Leben und Ausdauer",

    [72959] = "Leben und Magicka",

    [72961] = "Ausdauer und Magicka",

    [84678] = "Maximale Magicka",

    [84681] = "Magicka und Ausdauer",

    [84709] = "Magicka und Ausdauerregeneration",

    [84725] = "Magicka und Lebensregeneration",

    [84736] = "Maximales Leben",

    [86787] = "Maximale Ausdauer",

    [86789] = "Maximales Leben",

    [92435] = "Leben und Magicka",

    [92437] = "Maximales Leben",

    [92474] = "Leben und Ausdauer",

    [92477] = "Maximales Leben",

    [100498] = "Uhrwerk-Zitronenfilet",

}

-- ========================================
-- GETRAENKE UND SPEZIALBUFFFOOD
-- ========================================

local drinkIds = {

    [68416] = "Kronen-Erfrischungsgetränk",

    [86673] = "Lavafußsuppe",

    [86677] = "Ausdauer und Lebensregeneration",

    [86746] = "Betnikh-Bier",

    [89957] = "Fragwürdiger Camoran-Thron",

    [100488] = "Spring-Loaded Infusion",

}

-- ========================================
-- DATENBANK AUFBAUEN
-- ========================================

for abilityId, name in pairs(foodIds) do

    RMS.FoodData[abilityId] = {

        name = name,

        category = "food",

        verified = false,

        source = "public_database",

    }

end

for abilityId, name in pairs(drinkIds) do

    RMS.FoodData[abilityId] = {

        name = name,

        category = "drink",

        verified = abilityId == 89957,

        source = "public_database",

    }

end

-- ========================================
-- BUFFFOOD ID PRUEFEN
-- ========================================

function RMS.IsKnownFood(abilityId)

    return RMS.FoodData[abilityId] ~= nil

end

-- ========================================
-- BUFFFOOD DATEN ABRUFEN
-- ========================================

function RMS.GetFoodData(abilityId)

    return RMS.FoodData[abilityId]

end

-- ========================================
-- ANZAHL BEKANNTER EFFEKTE
-- ========================================

function RMS.GetFoodDataCount()

    local count = 0

    for _ in pairs(RMS.FoodData) do

        count = count + 1

    end

    return count

end

-- ========================================
-- DATEIENDE
-- ========================================