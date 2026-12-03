-- Home Tour Finder: housing contest awards.
-- One line per winning build. Matched on owner + house + server (house names are compared
-- loosely: case, "The", spaces and punctuation are ignored), so the award stays even if the
-- builder renames or re-lists the home.
--   o = owner @UserID, h = house, w = server, a = contest, cat = category,
--   r = placing OR m = special-mention name, t = build title, id = house number (optional, preferred for matching)
-- Ribbon colour: 1st gold, 2nd silver, 3rd bronze, 4th and below blue, special mention purple.
-- Sources: official results posted by the contest hosts.

-- One global table for the whole addon (ESOUI best practice): this file loads first, so it creates it.
HomeTourFinder = HomeTourFinder or {}
local HTF = HomeTourFinder

HTF.Awards = {
    -- Houseborn 2026 (DDA & The Real Endgame). From the official Discord results posts (Nov 2026).
    -- id = house number from each post's JumpToSpecificHouse line (matched before the house name).
    { o = "@Leanelle", h = "Merryvine Estate", id = 110, w = "NA Megaserver", a = "Houseborn 2026", cat = "Challenge", r = 1, t = "Autumn in London" },
    { o = "@wynsdaymourning", h = "Dancing Waters Wellspring", id = 129, w = "NA Megaserver", a = "Houseborn 2026", cat = "Challenge", r = 2, t = "The Cursed Obelisk" },
    { o = "@Wueben", h = "The Erstwhile Sanctuary", id = 56, w = "NA Megaserver", a = "Houseborn 2026", cat = "Challenge", r = 3, t = "Kaleidoscope Mind" },
    { o = "@MerandaEC", h = "Autumn's-Gate", id = 28, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 1, t = "Folkmore Sonata" },
    { o = "@Haikyuu_929", h = "Humblemud", id = 10, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 2, t = "A Visit to My Grandparents" },
    { o = "@Yoshinga", h = "Gardner House", id = 18, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 3, t = "Home for Stibbons" },
    { o = "@MoonShadow665", h = "Enchanted Snow Globe Home", id = 63, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 4, t = "Santa's North Pole" },
    { o = "@Thandryn", h = "Coldharbour Surreal Estate", id = 47, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 5, t = "Quagmire's Embrace" },
    { o = "@qMOKOp", h = "Grand Topal Hideaway", id = 40, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 6, t = "Seat of Power" },
    { o = "@onyxorb", h = "Ald Velothi Harbor House", id = 44, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 7, t = "Buccaneer Brigade" },
    { o = "@The_Smiley", h = "Haven of the Five Companions", id = 112, w = "NA Megaserver", a = "Houseborn 2026", cat = "Regular", r = 8, t = "The Overhang" },
    { o = "@myrtans", h = "Autumn's-Gate", id = 28, w = "EU Megaserver", a = "Houseborn 2026", cat = "Regular", r = 9, t = "Three Loaves" },
    { o = "@alain.56270", h = "Bismuth Steam Baths", id = 117, w = "EU Megaserver", a = "Houseborn 2026", cat = "Regular", r = 10, t = "Druidic Aetherius" },
    { o = "@MinuteHook", h = "Dancing Waters Wellspring", id = 129, w = "NA Megaserver", a = "Houseborn 2026", cat = "Newcomer", r = 1, t = "Ux-Ofanik-Leel" },
    { o = "@FoxyAnezka", h = "Cyrodilic Jungle House", id = 25, w = "EU Megaserver", a = "Houseborn 2026", cat = "Newcomer", r = 2, t = "Mushroom Apothecary" },
    { o = "@Belizarius_n7", h = "Grand Gallery of Tamriel", id = 114, w = "EU Megaserver", a = "Houseborn 2026", cat = "Newcomer", r = 3, t = "Escape- Follow M'aiq" },
    { o = "@CrimsonBlueSky", h = "The Ample Domicile", id = 11, w = "NA Megaserver", a = "Houseborn 2026", cat = "Newcomer", r = 4, t = "Steampunk Library" },
    { o = "@sindora79", h = "Bismuth Steam Baths", id = 117, w = "NA Megaserver", a = "Houseborn 2026", cat = "Newcomer", r = 5, t = "Floating Islands Manor" },
    { o = "@YUKKA52", h = "Coldharbour Surreal Estate", id = 47, w = "EU Megaserver", a = "Houseborn 2026", cat = "Newcomer", r = 6, t = "Feng Shui Ruins" },
    { o = "@Cold_Trickster", h = "Bismuth Steam Baths", id = 117, w = "NA Megaserver", a = "Houseborn 2026", cat = "Newcomer", r = 7, t = "Evening in Tuscany" },
    { o = "@Kibert", h = "Dancing Waters Wellspring", id = 129, w = "EU Megaserver", a = "Houseborn 2026", m = "Grandmaster's Mark", t = "Imaginarium" },
    { o = "@CheetyTarah", h = "Gorinir Estate", id = 15, w = "NA Megaserver", a = "Houseborn 2026", m = "Grandmaster's Mark", t = "Planted! Or was it enchanted? I don't know, it's something like that." },
    { o = "@dracenfer", h = "Grand Psijic Villa", id = 62, w = "NA Megaserver", a = "Houseborn 2026", m = "Rising Star", t = "Remnant of Aldmeris" },
    { o = "@Derrya", h = "Ald Velothi Harbor House", id = 44, w = "EU Megaserver", a = "Houseborn 2026", m = "Rising Star", t = "Druid Village" },
    { o = "@EvieMoon", h = "Seabloom Villa", id = 111, w = "EU Megaserver", a = "Houseborn 2026", m = "Rising Star", t = "Seabloom Hospital" },
    { o = "@Thr4shW1zard", h = "Antiquarian's Alpine Gallery", id = 81, w = "NA Megaserver", a = "Houseborn 2026", m = "Rising Star", t = "Hidden Township" },
    { o = "@KyRo_Dread", h = "Doomchar Plateau", id = 90, w = "EU Megaserver", a = "Houseborn 2026", m = "Rising Star", t = "EDM Festival" },
    { o = "@Pwooo", h = "Forgemaster Falls", id = 75, w = "EU Megaserver", a = "Houseborn 2026", m = "Rising Star", t = "Streets of Kyoto" },
    { o = "@Astrakein", h = "Seaveil Spire", id = 94, w = "EU Megaserver", a = "Houseborn 2026", m = "Rising Star", t = "Atlantidae, Sunken Kingdom" },
    { o = "@GusThermopyle", h = "Forgemaster Falls", id = 75, w = "EU Megaserver", a = "Houseborn 2026", m = "Creator's Crest", t = "Mountain Top Retreat" },
    { o = "@MozMozMoz2011", h = "Haven of the Five Companions", id = 112, w = "NA Megaserver", a = "Houseborn 2026", m = "Creator's Crest", t = "Frieren Homage" },
    { o = "@MDiS", h = "Stillwaters Retreat", id = 80, w = "EU Megaserver", a = "Houseborn 2026", m = "Creator's Crest", t = "Christmas market" },
    { o = "@Tauratary", h = "Gardner House", id = 18, w = "EU Megaserver", a = "Houseborn 2026", m = "Creator's Crest", t = "Witch goods shop" },
    { o = "@flyingpinkpig", h = "Kelesan'ruhn", id = 104, w = "NA Megaserver", a = "Houseborn 2026", m = "Creator's Crest", t = "The Hungry Dragon" },
    { o = "@Emirikol-Chaos", h = "Druidspring Conservatory", id = 123, w = "EU Megaserver", a = "Houseborn 2026", m = "Creator's Crest", t = "Orient Express" },
    { o = "@nooientjie", h = "Stillwaters Retreat", id = 80, w = "NA Megaserver", a = "Houseborn 2026", m = "Creator's Crest", t = "The lost city Atlantis" },

    -- Houseborn 2025 (DDA & The Real Endgame). Results sheet:
    -- https://docs.google.com/spreadsheets/d/1shKa3ArDxjhDAKl2Qn0ijirCimWAbCyq2GmsAZeHVS4
    { o = "@JenovaSeph", h = "Grand Gallery of Tamriel", w = "NA Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", r = 1, t = "Cityscape Apartment" },
    { o = "@Kibert", h = "Grand Gallery of Tamriel", w = "EU Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", r = 2, t = "Onegin" },
    { o = "@Feanora25", h = "Serenity Falls Estate", w = "EU Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", r = 3, t = "Japanese Temple" },
    { o = "@Thandryn", h = "Moon-Sugar Meadow", w = "NA Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", r = 4, t = "Skyroot Inn & Tiki Bar" },
    { o = "@Draconis_Prime", h = "Hall of the Lunar Champion", w = "NA Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", r = 5, t = "Talonhawke Tavern" },
    { o = "@inkedraven", h = "House of the Silent Magnifico", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", r = 1, t = "Moonshadow Hollow" },
    { o = "@jhinaria", h = "The Ample Domicile", w = "NA Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", r = 2, t = "The House of Peter Pumpkin" },
    { o = "@princesspurpleblob", h = "Hammerdeath Bungalow", w = "NA Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", r = 3, t = "Bear & Guar's Room" },
    { o = "@Dadpin", h = "Sleek Creek House", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", r = 4, t = "Black Cat Falls" },
    { o = "@Nijelle", h = "Frostvault Chasm", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", r = 5, t = "Somewhere on the edge of the Galaxy" },
    { o = "@Leanelle", h = "Enchanted Snow Globe Home", w = "NA Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", r = 1, t = "Cozy Autumn in Tokyo" },
    { o = "@bayushi2005", h = "Wraithhome", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", r = 2, t = "Warhammer 40k Mechanicus Tribute" },
    { o = "@GusThermopyle", h = "Mathiisen Manor", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", r = 3, t = "The Witchery" },
    { o = "@flyingpinkpig", h = "Strident Springs Demesne", w = "NA Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", r = 4, t = "Discordant Duplex" },
    { o = "@LexyShmexy", h = "Grand Gallery of Tamriel", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", r = 5, t = "Floating Castle" },
    { o = "@Totes1", h = "Thieves' Oasis", w = "NA Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", r = 1, t = "Amunet's Tomb" },
    { o = "@djfriede", h = "Haven of the Five Companions", w = "EU Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", r = 2, t = "Clockwork Chapel of Light" },
    { o = "@Lilithnya", h = "Shattered Mirror Isle", w = "EU Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", r = 3, t = "Snow Monkey Temple" },
    { o = "@Swankery", h = "Seaveil Spire", w = "NA Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", r = 4, t = "Liminal" },
    { o = "@wynsdaymourning", h = "Wraithhome", w = "NA Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", r = 5, t = "The Waiting Dark" },
    { o = "@claudifornia", h = "Merryvine Estate", w = "EU Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", m = "Rising Star", t = "Tuscan delicacies" },
    { o = "@djikinero", h = "Moon-Sugar Meadow", w = "EU Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", m = "Rising Star", t = "The adventurer's villa" },
    { o = "@EnskinMors", h = "Stillwaters Retreat", w = "EU Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", m = "Rising Star", t = "The Failed Expedition" },
    { o = "@fjalgedur77", h = "Tel Galen", w = "EU Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", m = "Rising Star", t = "The Flying Dutchman" },
    { o = "@gimmethelute", h = "The Gorinir Estate", w = "NA Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", m = "Rising Star", t = "Elden Root" },
    { o = "@laughyena", h = "Strident Springs Demesne", w = "NA Megaserver", a = "Houseborn 2025", cat = "Beginner Mode", m = "Rising Star", t = "Almost Grand Aquatic" },
    { o = "@Aquanna", h = "Seabloom Villa", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", m = "Creator's Crest", t = "The Duchess's Solace" },
    { o = "@DreamerEternal888", h = "Humblemud", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", m = "Creator's Crest", t = "Merciless Maw" },
    { o = "@Ellidy", h = "House of the Silent Magnifico", w = "NA Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", m = "Creator's Crest", t = "Foxhall Bookshop" },
    { o = "@Miteitel", h = "Seabloom Villa", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Smaller Houses", m = "Creator's Crest", t = "Ayleid Ruin" },
    { o = "@Cassiiopeia", h = "Coldharbour Surreal Estate", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", m = "Design Distinction", t = "Minas Morgul" },
    { o = "@Dath'leen", h = "Gardner House", w = "NA Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", m = "Design Distinction", t = "Eclectic Tea Room & Restaurant" },
    { o = "@lotlurien", h = "Bismuth Steam Baths", w = "EU Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", m = "Design Distinction", t = "Somnareth" },
    { o = "@Nyali72", h = "Ossa Accentium", w = "NA Megaserver", a = "Houseborn 2025", cat = "Regular Mode, Large Houses", m = "Design Distinction", t = "Billiards and Booze" },
    { o = "@Leumas.t", h = "Linchal Grand Manor", w = "NA Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", m = "Grandmaster's Mark", t = "Alien in Elsweyr" },
    { o = "@shterion", h = "The Orbservatory Prior", w = "EU Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", m = "Grandmaster's Mark", t = "Modern city at night" },
    { o = "@Thunderrthigh", h = "Moon-Sugar Meadow", w = "EU Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", m = "Grandmaster's Mark", t = "Greenwood" },
    { o = "@Wueben", h = "Tower of Unutterable Truths", w = "NA Megaserver", a = "Houseborn 2025", cat = "Challenge Mode", m = "Grandmaster's Mark", t = "The Circle of Life" },
}
