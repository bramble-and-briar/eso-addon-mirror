local theme = AccurateWorldMap
local tamriel = theme.maps[27]
tamriel.blobs = tamriel.blobs or { }
local blobs = tamriel.blobs

local function ZoneBlob( zoneId, xN, yN, widthN, scale )
   blobs[ #blobs + 1 ] = { zoneId = zoneId, name = GetMapNameById( zoneId ), xN = xN, yN = yN, widthN = widthN, scale = scale or 1.0, category = "zone" }
end

-- aldmeri --
ZoneBlob( 258, 0.533, 0.7595, 0.03, 1.0 )   -- Khenarthi's Roost
ZoneBlob( 143, 0.269, 0.6, 0.084, 3.0 )  -- Auridon
ZoneBlob( 9, 0.4546, 0.6658, 0.096, 3.0 )    -- Grahtwood
ZoneBlob( 300, 0.3684, 0.6541, 0.071, 3.0 )  -- Greenshade
ZoneBlob( 22, 0.4064, 0.5874, 0.085, 3.0 )   -- Malabal Tor
ZoneBlob( 256, 0.4808, 0.5736, 0.075, 3.0 )  -- Reaper's March
-- chapters --
ZoneBlob( 1060, 0.7543, 0.3186, 0.138, 3.0 )  -- Vvardenfell
ZoneBlob( 1349, 0.1981, 0.7016, 0.148, 3.0 ) -- Summerset
ZoneBlob( 1555, 0.5432, 0.6101, 0.102, 3.0 ) -- Northern Elsweyr
ZoneBlob( 1719, 0.446, 0.235, 0.096, 3.0 )   -- Western Skyrim
ZoneBlob( 1887, 0.6602, 0.6342, 0.103, 3.0 ) -- Blackwood
ZoneBlob( 2114, 0.0667, 0.5556, 0.03, 1.0 )  -- High Isle & Amenos
ZoneBlob( 2274, 0.8626, 0.399, 0.105, 2.0 )  -- Telvanni Peninsula
ZoneBlob( 2427, 0.431, 0.4838, 0.097, 3.0 )  -- West Weald
ZoneBlob( 2603, 0.714, 0.873, 0.068, 2.5 ) -- Solstice
-- cyrodiil --
ZoneBlob( 16, 0.5640, 0.42, 0.175, 4.0 )   -- Cyrodiil
-- daggerfall --
ZoneBlob( 201, 0.2161, 0.5, 0.06, 1.5 )   -- Stros M'Kai
ZoneBlob( 227, 0.128, 0.426, 0.03, 1.0 )    -- Betnikh
ZoneBlob( 1, 0.153, 0.3372, 0.081, 3.0 )     -- Glenumbra
ZoneBlob( 12, 0.2579, 0.3085, 0.088, 3.0 )   -- Stormhaven
ZoneBlob( 10, 0.2284, 0.2585, 0.08, 3.0 )    -- Rivenspire
ZoneBlob( 30, 0.2443, 0.3754, 0.109, 3.0 )   -- Alik'r Desert
ZoneBlob( 20, 0.3423, 0.3311, 0.062, 3.0 )   -- Bangkorai
-- dlc --
ZoneBlob( 667, 0.3273, 0.2553, 0.11, 3.0 )   -- Wrothgar
ZoneBlob( 994, 0.3, 0.4925, 0.051, 2.0 )  -- Hew's Bane
ZoneBlob( 1006, 0.3781, 0.5355, 0.07, 3.0 )  -- Gold Coast
ZoneBlob( 1126, 0.4228, 0.3415, 0.085, 3.0 ) -- Craglorn
ZoneBlob( 1484, 0.7442, 0.7277, 0.067, 3.0 ) -- Murkmire
ZoneBlob( 1654, 0.5652, 0.7161, 0.074, 3.0 ) -- Southern Elsweyr
ZoneBlob( 1814, 0.3991, 0.2735, 0.067, 3.0 ) -- The Reach
ZoneBlob( 2212, 0.0578, 0.5382, 0.03, 1.0 )  -- Galen and Y'ffelon
-- ebonheart --
ZoneBlob( 74, 0.6418, 0.202, 0.03, 1.0 )     -- Bleakrock Isle
ZoneBlob( 75, 0.817, 0.413, 0.03, 1.0 )      -- Bal Foyen
ZoneBlob( 7, 0.7436, 0.44, 0.099, 3.0 )      -- Stonefalls
ZoneBlob( 13, 0.7892, 0.4775, 0.113, 3.0 )   -- Deshaan
ZoneBlob( 26, 0.7596, 0.5801, 0.082, 3.0 )   -- Shadowfen
ZoneBlob( 61, 0.5986, 0.283, 0.074, 3.0 )    -- Eastmarch
ZoneBlob( 125, 0.6062, 0.3487, 0.085, 3.0 )  -- The Rift
-- islands --
ZoneBlob( 108, 0.1457, 0.5628, 0.03, 1.0 )   -- Eyevea
ZoneBlob( 415, 0.3208, 0.551, 0.03, 1.0 )   -- Stirk
ZoneBlob( 1684, 0.6265, 0.7385, 0.03, 1.0 )  -- Tideholm
ZoneBlob( 1864, 0.31, 0.1445, 0.03, 1.0 )    -- Grayhome
ZoneBlob( 2143, 0.09, 0.39, 0.02, 1.0 )   -- Sword's Rest Isle
ZoneBlob( 1552, 0.8075, 0.756, 0.03, 1.0 )   -- Norg-Tzel
ZoneBlob( 1737, 0.4303, 0.1475, 0.03, 1.0 )  -- Icereach
ZoneBlob( 1997, 0.2068, 0.3375, 0.03, 1.0 )  -- Balfiera Island
ZoneBlob( 1325, 0.2853, 0.6978, 0.02, 1.0 )  -- Dranil Kir
ZoneBlob( 2164, 0.0257, 0.553, 0.03, 1.0 )   -- Dreadsail Reef
-- misc --
ZoneBlob( 103, 0.3603, 0.2683, 0.03, 1.0 )   -- The Earth Forge
ZoneBlob( 1056, 0.6222, 0.376, 0.03, 1.0 )   -- Jerall Mountains
ZoneBlob( 1061, 0.733, 0.635, 0.031, 1.0 )   -- Blackwood Borderlands
ZoneBlob( 1588, 0.5268, 0.7166, 0.03, 1.0 )   -- Halls of Colossus