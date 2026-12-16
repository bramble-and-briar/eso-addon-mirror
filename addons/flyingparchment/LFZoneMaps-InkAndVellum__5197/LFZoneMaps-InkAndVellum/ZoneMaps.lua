-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local ADDON = "LFZoneMaps-InkAndVellum"
local maps = {
    [12] = {stock = "stormhaven/stormhaven_base", name = "stormhaven", grid = 7},
    [1] = {stock = "glenumbra/glenumbra_base", name = "glenumbra", grid = 2},
    [30] = {stock = "alikr/alikr_base", name = "alikr", grid = 2},
    [7] = {stock = "stonefalls/stonefalls_base", name = "stonefalls", grid = 2},
    [9] = {stock = "grahtwood/grahtwood_base", name = "grahtwood", grid = 2},
    [10] = {stock = "rivenspire/rivenspire_base", name = "rivenspire", grid = 2},
    [13] = {stock = "deshaan/deshaan_base", name = "deshaan", grid = 4},
    [16] = {stock = "cyrodiil/ava_whole", name = "ava_whole", grid = 5},
    [20] = {stock = "bangkorai/bangkorai_base", name = "bangkorai", grid = 2},
    [22] = {stock = "malabaltor/malabaltor_base", name = "malabaltor", grid = 3},
    [26] = {stock = "shadowfen/shadowfen_base", name = "shadowfen", grid = 3},
    [61] = {stock = "eastmarch/eastmarch_base", name = "eastmarch", grid = 2},
    [74] = {stock = "stonefalls/bleakrock_base", name = "bleakrock", grid = 3},
    [75] = {stock = "stonefalls/balfoyen_base", name = "balfoyen", grid = 5},
    [103] = {stock = "guildmaps/theearthforge_base", name = "theearthforge", grid = 3},
    [2645] = {stock = "guildmaps/theearthforge_base", name = "theearthforge", grid = 3},
    [108] = {stock = "guildmaps/eyevea_base", name = "eyevea", grid = 5},
    [125] = {stock = "therift/therift_base", name = "therift", grid = 2},
    [143] = {stock = "auridon/auridon_base", name = "auridon", grid = 2},
    [201] = {stock = "glenumbra/strosmkai_base", name = "strosmkai", grid = 3},
    [227] = {stock = "glenumbra/betnihk_base", name = "betnihk", grid = 2},
    [255] = {stock = "coldharbor/coldharbour_base", name = "coldharbour", grid = 2},
    [256] = {stock = "reapersmarch/reapersmarch_base", name = "reapersmarch", grid = 2},
    [258] = {stock = "auridon/khenarthisroost_base", name = "khenarthisroost", grid = 2},
    [300] = {stock = "greenshade/greenshade_base", name = "greenshade", grid = 2},
    [415] = {stock = "coldharbor/stirk_base", name = "stirk", grid = 5},
    [660] = {stock = "cyrodiil/imperialcity_base", name = "imperialcity", grid = 5},
    [667] = {stock = "wrothgar/wrothgar_base", name = "wrothgar", grid = 7},
    [896] = {stock = "glenumbra/glenumbracamlornkeep_base", name = "glenumbracamlornkeep", grid = 2},
    [994] = {stock = "thievesguild/hewsbane_base", name = "hewsbane", grid = 5},
    [1006] = {stock = "darkbrotherhood/goldcoast_base", name = "goldcoast", grid = 5},
    [1060] = {stock = "vvardenfell/vvardenfell_base", name = "vvardenfell", grid = 9},
    [1126] = {stock = "craglorn/craglorn_base", name = "craglorn", grid = 7},
    [1313] = {stock = "clockwork/clockwork_base", name = "clockwork", grid = 4},
    [1349] = {stock = "summerset/summerset_base", name = "summerset", grid = 4},
    [1429] = {stock = "summerset/artaeum_base", name = "artaeum", grid = 5},
    [1484] = {stock = "murkmire/murkmire_base", name = "murkmire", grid = 5},
    [1552] = {stock = "murkmire/swampisland_ext_base", name = "swampisland_ext", grid = 5},
    [1555] = {stock = "elsweyr/elsweyr_base", name = "elsweyr", grid = 4},
    [1654] = {stock = "southernelsweyr/southernelsweyr_base", name = "southernelsweyr", grid = 4},
    [1719] = {stock = "skyrim/westernskryim_base", name = "westernskryim", grid = 4},
    [1747] = {stock = "skyrim/blackreach_base", name = "blackreach", grid = 4},
    [1814] = {stock = "reach/reach_base", name = "reach", grid = 5},
    [1850] = {stock = "reach/u28_blackreach_base", name = "u28_blackreach", grid = 5},
    [1887] = {stock = "blackwood/blackwood_base", name = "blackwood", grid = 4},
    [2021] = {stock = "deadlands/u32deadlandszone_base", name = "u32deadlandszone", grid = 4},
    [2114] = {stock = "systres/u34_systreszone_base", name = "u34_systreszone", grid = 8},
    [2119] = {stock = "deadlands/u32_fargravezone_base", name = "u32_fargravezone", grid = 4},
    [2212] = {stock = "galen/u36_galenisland_base", name = "u36_galenisland", grid = 8},
    [2274] = {stock = "telvanni/u38_telvannipeninsula_base", name = "u38_telvannipeninsula", grid = 8},
    [2275] = {stock = "apocrypha/u38_apocrypha_base", name = "u38_apocrypha", grid = 8},
    [2427] = {stock = "westweald/westwealdoverland_base", name = "westwealdoverland", grid = 4},
    [2603] = {stock = "solstice/u48_overland_base", name = "u48_overland", grid = 8},
    [2695] = {stock = "coldharbor/stirk__u47_base", name = "stirk__u47", grid = 5},
}

local function tileCount(id, map, originals)
    local columns, rows = GetMapNumTilesForMapId(id)
    if columns ~= map.grid or rows ~= map.grid then return end
    local count = columns * rows
    for i = 1, count do
        local path = GetMapTileTextureForMapId(id, i)
        if not path or path:lower():gsub("^/", "") ~= ("art/maps/%s_%d.dds"):format(map.stock, i-1) then
            return
        end
        if originals then originals[i] = path end
    end
    return count
end

local function replacement(map, index)
    return ("/%s/art/%s_%d.dds"):format(ADDON, map.name, index-1)
end

local function apply(manager, id)
    local map = maps[id]
    if not map then return end
    local count = tileCount(id, map)
    if not count then return end
    -- Leave the whole stock sheet alone if the active pool is incomplete.
    local tiles = {}
    for i = 1, count do
        tiles[i] = manager:GetActiveObject(i)
        if not tiles[i] then return end
    end
    for i = 1, count do
        tiles[i]:SetTexture(replacement(map, i))
    end
    return map.name
end

local function redirectMinimapTiles()
    if not RedirectTexture then return end
    local redirected = {}
    local originals = {}
    for id, map in pairs(maps) do
        -- Aliases share texture paths. Let another ID try if this one fails.
        if not redirected[map.stock] then
            local count = tileCount(id, map, originals)
            if count then
                for i = 1, count do
                    RedirectTexture(originals[i], replacement(map, i))
                end
                redirected[map.stock] = true
            end
        end
    end
end

local initializeLabels -- Supplied by the zone overlay only.
EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    -- The native minimap can appear before the player opens the world map.
    redirectMinimapTiles()
    local activateLabels = initializeLabels and initializeLabels()
    SecurePostHook(ZO_WorldMapTiles_Manager, "UpdateTextures", function(manager)
        local id = GetCurrentMapId()
        local sheet = apply(manager, id)
        if activateLabels then activateLabels(id, sheet) end
    end)
    if WORLD_MAP_TILES_MANAGER and maps[GetCurrentMapId()] then
        WORLD_MAP_TILES_MANAGER:UpdateTextures()
    end
end)

-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

-- Draw the zone sheets' place names in the player's language.
do
    local EVENT_NAMESPACE = ADDON .. "ZoneLabels"
    local zonePlacements = {
        ["alikr"] = {
            {name = "Sentinel", x = 0.34667969, y = 0.48974609, zoneId = 104, poiIndex = 14, major = true},
            {name = "Kozanset", x = 0.77246094, y = 0.53369141, zoneId = 104, poiIndex = 13, major = true},
            {name = "Bergama", x = 0.53222656, y = 0.69384766, zoneId = 104, poiIndex = 9, major = true},
            {name = "Sentinel Docks", x = 0.18017578, y = 0.39990234, zoneId = 104, poiIndex = 1},
            {name = "Ancestor’s Landing", x = 0.14794922, y = 0.46386719, zoneId = 104, poiIndex = 2},
            {name = "Rain Catcher Fields", x = 0.19580078, y = 0.59277344, zoneId = 104, poiIndex = 3},
            {name = "Morwha’s Bounty", x = 0.33251953, y = 0.67822266, zoneId = 104, poiIndex = 4},
            {name = "Salas En", x = 0.27539062, y = 0.70214844, zoneId = 104, poiIndex = 15},
            {name = "Tu’whacca’s Throne", x = 0.38916016, y = 0.46533203, zoneId = 104, poiIndex = 5, wrap = 0.05566406},
            {name = "Kulati Mines", x = 0.49511719, y = 0.50292969, zoneId = 104, poiIndex = 6, wrap = 0.03076172},
            {name = "Tava’s Blessing", x = 0.62792969, y = 0.27783203, zoneId = 104, poiIndex = 10},
            {name = "Sep’s Spine", x = 0.49609375, y = 0.43261719, zoneId = 104, poiIndex = 8},
            {name = "Leki’s Blade", x = 0.62158203, y = 0.52880859, zoneId = 104, poiIndex = 7},
            {name = "Ogre’s Bluff", x = 0.61669922, y = 0.56982422, zoneId = 104, poiIndex = 33},
            {name = "Lost City of the Na-Totambu", x = 0.71875, y = 0.34863281, zoneId = 104, poiIndex = 28, wrap = 0.06738281},
            {name = "Saltwalker Militia Camp", x = 0.66259766, y = 0.48730469, zoneId = 104, poiIndex = 50, wrap = 0.0625},
            {name = "Motalion Necropolis", x = 0.77099609, y = 0.27880859, zoneId = 104, poiIndex = 16},
            {name = "Satakalaam", x = 0.89990234, y = 0.39306641, zoneId = 104, poiIndex = 12},
            {name = "HoonDing’s Watch", x = 0.75878906, y = 0.59716797, zoneId = 104, poiIndex = 11},
            {name = "Tears of the Dishonored", x = 0.86621094, y = 0.60986328, zoneId = 104, poiIndex = 52},
        },
        ["auridon"] = {
            {name = "Skywatch", x = 0.67138672, y = 0.44824219, zoneId = 381, poiIndex = 36, major = true},
            {name = "Firsthold", x = 0.27294922, y = 0.15283203, zoneId = 381, poiIndex = 13, major = true},
            {name = "Vulkhel Guard", x = 0.56396484, y = 0.95703125, zoneId = 381, poiIndex = 17, major = true},
            {name = "Castle Rilis", x = 0.36962891, y = 0.11474609, zoneId = 381, poiIndex = 35},
            {name = "North Beacon", x = 0.43945312, y = 0.10888672, zoneId = 381, poiIndex = 16},
            {name = "Torinaan", x = 0.41259766, y = 0.23388672, zoneId = 381, poiIndex = 18},
            {name = "Greenwater Cove", x = 0.27636719, y = 0.37841797, zoneId = 381, poiIndex = 21},
            {name = "College of Aldmeri Propriety", x = 0.58251953, y = 0.22705078, zoneId = 381, poiIndex = 32, wrap = 0.08203125},
            {name = "Quendeluun", x = 0.59960938, y = 0.36328125, zoneId = 381, poiIndex = 31},
            {name = "Dawnbreak", x = 0.52441406, y = 0.34082031, zoneId = 381, poiIndex = 34},
            {name = "Ezduiin", x = 0.57763672, y = 0.47021484, zoneId = 381, poiIndex = 1},
            {name = "Shattered Grove", x = 0.51708984, y = 0.48046875, zoneId = 381, poiIndex = 15},
            {name = "Mathiisen", x = 0.60742188, y = 0.58496094, zoneId = 381, poiIndex = 19},
            {name = "Glister Vale", x = 0.41357422, y = 0.59179688, zoneId = 381, poiIndex = 4},
            {name = "Toothmaul Gully", x = 0.36035156, y = 0.69824219, zoneId = 381, poiIndex = 40},
            {name = "Phaer", x = 0.64306641, y = 0.68457031, zoneId = 381, poiIndex = 14},
            {name = "Tanzelwil", x = 0.48193359, y = 0.77929688, zoneId = 381, poiIndex = 2},
            {name = "Silsailen", x = 0.66357422, y = 0.83935547, zoneId = 381, poiIndex = 9},
            {name = "South Beacon", x = 0.46630859, y = 0.859375, zoneId = 381, poiIndex = 3},
        },
        ["ava_whole"] = {
            {name = "Northern High Rock Gate", x = 0.15976562, y = 0.046875, mapId = 572, major = true},
            {name = "Southern High Rock Gate", x = 0.07070313, y = 0.21914063, mapId = 575, major = true, wrap = 0.121875},
            {name = "Northern Morrowind Gate", x = 0.83984375, y = 0.06582031, mapId = 573, major = true},
            {name = "Southern Morrowind Gate", x = 0.90058594, y = 0.22929688, mapId = 574, major = true, wrap = 0.12265625},
            {name = "Western Elsweyr Gate", x = 0.38710937, y = 0.93710938, mapId = 576, major = true},
            {name = "Eastern Elsweyr Gate", x = 0.60410156, y = 0.92832031, mapId = 577, major = true},
            {name = "Imperial City", x = 0.43046875, y = 0.46074219, mapId = 660, major = true},
        },
        ["balfoyen"] = {
            {name = "Dhalmora", x = 0.5890625, y = 0.62890625, zoneId = 281, poiIndex = 1, major = true},
        },
        ["bangkorai"] = {
            {name = "Evermore", x = 0.35839844, y = 0.33789062, zoneId = 92, poiIndex = 14, major = true},
            {name = "Hallin's Stand", x = 0.23193359, y = 0.71533203, zoneId = 92, poiIndex = 9, major = true},
            {name = "Jackdaw Cove", x = 0.62011719, y = 0.13818359, zoneId = 92, poiIndex = 1},
            {name = "Merchant’s Gate", x = 0.35351562, y = 0.10400391, zoneId = 92, poiIndex = 60},
            {name = "Halcyon Lake", x = 0.51416016, y = 0.20507812, zoneId = 92, poiIndex = 3},
            {name = "Murcien’s Hamlet", x = 0.40527344, y = 0.18652344, zoneId = 92, poiIndex = 29},
            {name = "Northglen", x = 0.49755859, y = 0.25878906, zoneId = 92, poiIndex = 2},
            {name = "Kerbol’s Hollow", x = 0.73046875, y = 0.26171875, zoneId = 92, poiIndex = 8},
            {name = "Viridian Woods", x = 0.609375, y = 0.34765625, zoneId = 92, poiIndex = 15},
            {name = "Pelin Graveyard", x = 0.44335938, y = 0.43359375, zoneId = 92, poiIndex = 4},
            {name = "Martyr’s Crossing", x = 0.5, y = 0.41357422, zoneId = 92, poiIndex = 13},
            {name = "Sunken Road", x = 0.29248047, y = 0.50195312, zoneId = 92, poiIndex = 50},
            {name = "Fallen Grotto", x = 0.36621094, y = 0.51074219, zoneId = 92, poiIndex = 5},
            {name = "Bangkorai Garrison", x = 0.44970703, y = 0.6015625, zoneId = 92, poiIndex = 12},
            {name = "Nilata Ruins", x = 0.2578125, y = 0.59765625, zoneId = 92, poiIndex = 6},
            {name = "Damar Farmstead", x = 0.52099609, y = 0.62695312, zoneId = 92, poiIndex = 48},
            {name = "Old Tower", x = 0.66894531, y = 0.63671875, zoneId = 92, poiIndex = 28},
            {name = "Qharroa Ruins", x = 0.41748047, y = 0.73046875, zoneId = 92, poiIndex = 11},
            {name = "Onsi’s Breath", x = 0.36572266, y = 0.92138672, zoneId = 92, poiIndex = 10},
            {name = "Razak’s Wheel", x = 0.22607422, y = 0.91796875, zoneId = 92, poiIndex = 16},
            {name = "Hall of Heroes", x = 0.47314453, y = 0.94042969, zoneId = 92, poiIndex = 7},
        },
        ["betnihk"] = {
            {name = "Stonetooth Fortress", x = 0.42041016, y = 0.50439453, mapId = 649, major = true},
        },
        ["blackwood"] = {
            {name = "Leyawiin", x = 0.23046875, y = 0.60107422, zoneId = 1261, poiIndex = 4, major = true},
            {name = "Gideon", x = 0.54150391, y = 0.56933594, zoneId = 1261, poiIndex = 31, major = true},
            {name = "Doomvault Vulpinaz", x = 0.35986328, y = 0.10693359, zoneId = 1261, poiIndex = 15},
            {name = "Fort Redmane", x = 0.24462891, y = 0.23486328, zoneId = 1261, poiIndex = 14},
            {name = "Borderwatch", x = 0.14746094, y = 0.35253906, zoneId = 1261, poiIndex = 1},
            {name = "Telepe", x = 0.14111328, y = 0.48095703},
            {name = "Welke", x = 0.54101562, y = 0.16455078, zoneId = 1261, poiIndex = 21},
            {name = "Zenithar’s Abbey", x = 0.44873047, y = 0.34814453, zoneId = 1261, poiIndex = 19},
            {name = "Farmer’s Nook", x = 0.68798828, y = 0.26220703, zoneId = 1261, poiIndex = 24},
            {name = "Veyond", x = 0.33740234, y = 0.49121094, zoneId = 1261, poiIndex = 12},
            {name = "Hutan-Tzel", x = 0.73828125, y = 0.40136719, zoneId = 1261, poiIndex = 28},
            {name = "Fort Blueblood", x = 0.36669922, y = 0.58349609, zoneId = 1261, poiIndex = 10},
            {name = "Tidewater Cave", x = 0.28710938, y = 0.71923828, zoneId = 1261, poiIndex = 7},
            {name = "Deepscorn Hollow", x = 0.40039062, y = 0.77636719, zoneId = 1261, poiIndex = 8},
            {name = "The Silent Halls", x = 0.56689453, y = 0.68115234, zoneId = 1261, poiIndex = 32},
            {name = "Glenbridge", x = 0.67529297, y = 0.60400391, zoneId = 1261, poiIndex = 33},
            {name = "Stonewastes", x = 0.64746094, y = 0.84326172, zoneId = 1261, poiIndex = 40},
            {name = "Rockgrove", x = 0.75097656, y = 0.93505859, destinationId = 1263},
        },
        ["bleakrock"] = {
            {name = "Bleakrock Village", x = 0.44205729, y = 0.61848958, zoneId = 280, poiIndex = 5, major = true},
        },
        ["clockwork"] = {
            {name = "Brass Fortress", x = 0.41455078, y = 0.29785156, zoneId = 980, poiIndex = 17, major = true},
        },
        ["coldharbour"] = {
            {name = "The Hollow City", x = 0.51611328, y = 0.79248047, zoneId = 347, poiIndex = 36, major = true},
        },
        ["craglorn"] = {
            {name = "Belkarth", x = 0.56808036, y = 0.73325893, zoneId = 888, poiIndex = 1, major = true},
            {name = "Dragonstar", x = 0.109375, y = 0.25669643, zoneId = 888, poiIndex = 10, major = true},
        },
        ["deshaan"] = {
            {name = "Narsis", x = 0.17041016, y = 0.61035156, zoneId = 57, poiIndex = 6, major = true},
            {name = "Mournhold", x = 0.41015625, y = 0.56005859, zoneId = 57, poiIndex = 12, major = true},
            {name = "Quarantine Serk", x = 0.07470703, y = 0.42333984, zoneId = 57, poiIndex = 5},
            {name = "Forgotten Crypts", x = 0.20703125, y = 0.41357422, zoneId = 57, poiIndex = 20},
            {name = "Malak’s Maw", x = 0.09765625, y = 0.62011719, zoneId = 57, poiIndex = 1},
            {name = "Obsidian Gorge", x = 0.31591797, y = 0.40673828, zoneId = 57, poiIndex = 10},
            {name = "Bthanual", x = 0.38183594, y = 0.52685547, zoneId = 57, poiIndex = 39},
            {name = "Muth Gnaar", x = 0.2734375, y = 0.64599609, zoneId = 57, poiIndex = 3},
            {name = "Mzithumz", x = 0.46679688, y = 0.35400391, zoneId = 57, poiIndex = 8},
            {name = "Deepcrag Den", x = 0.47363281, y = 0.68115234, zoneId = 57, poiIndex = 4},
            {name = "Tribunal Temple", x = 0.39648438, y = 0.43457031, zoneId = 57, poiIndex = 13, wrap = 0.04199219},
            {name = "Shad Astula", x = 0.59277344, y = 0.31494141, zoneId = 57, poiIndex = 18},
            {name = "Vale of the Ghost Snake", x = 0.56835938, y = 0.60498047, zoneId = 57, poiIndex = 9, wrap = 0.0546875},
            {name = "Selfora", x = 0.68798828, y = 0.43896484, zoneId = 57, poiIndex = 19},
            {name = "Tal’Deic Fortress", x = 0.73535156, y = 0.46679688, zoneId = 57, poiIndex = 7, wrap = 0.04052734},
            {name = "Shrine of Saint Veloth", x = 0.79833984, y = 0.36376953, zoneId = 57, poiIndex = 17, wrap = 0.0546875},
            {name = "Eidolon’s Hollow", x = 0.87792969, y = 0.33398438, zoneId = 57, poiIndex = 11},
            {name = "Silent Mire", x = 0.91259766, y = 0.51611328, zoneId = 57, poiIndex = 2},
        },
        ["eastmarch"] = {
            {name = "Windhelm", x = 0.48828125, y = 0.2265625, zoneId = 101, poiIndex = 7, major = true},
            {name = "Fort Amol", x = 0.19628906, y = 0.63427734, zoneId = 101, poiIndex = 13, major = true},
            {name = "Hall of the Dead", x = 0.47021484, y = 0.31982422, zoneId = 101, poiIndex = 37},
            {name = "Voljar’s Meadery", x = 0.36669922, y = 0.25585938, zoneId = 101, poiIndex = 32},
            {name = "Lower Yorgrim", x = 0.63037109, y = 0.29785156, zoneId = 101, poiIndex = 5},
            {name = "Fort Morvunskar", x = 0.26806641, y = 0.36132812, zoneId = 101, poiIndex = 8, wrap = 0.05615234},
            {name = "Kynesgrove", x = 0.51367188, y = 0.45410156, zoneId = 101, poiIndex = 6},
            {name = "Cradlecrush", x = 0.24609375, y = 0.46630859, zoneId = 101, poiIndex = 9},
            {name = "Bonestrewn Crest", x = 0.33447266, y = 0.54248047, zoneId = 101, poiIndex = 12},
            {name = "Cragwallow", x = 0.55078125, y = 0.52636719, zoneId = 101, poiIndex = 34},
            {name = "Wittestadr", x = 0.51660156, y = 0.56005859, zoneId = 101, poiIndex = 11},
            {name = "Thulvald’s Logging Camp", x = 0.66259766, y = 0.47021484, zoneId = 101, poiIndex = 1, wrap = 0.06347656},
            {name = "Mzulft", x = 0.69873047, y = 0.49511719, zoneId = 101, poiIndex = 10},
            {name = "Skuldafn", x = 0.85253906, y = 0.55322266, zoneId = 101, poiIndex = 36},
            {name = "Lost Knife Cave", x = 0.16601562, y = 0.65283203, zoneId = 101, poiIndex = 33},
            {name = "Darkwater Crossing", x = 0.31542969, y = 0.68603516, zoneId = 101, poiIndex = 48},
            {name = "Mistwatch", x = 0.47558594, y = 0.72607422, zoneId = 101, poiIndex = 25},
            {name = "Jorunn’s Stand", x = 0.71435547, y = 0.59375, zoneId = 101, poiIndex = 35},
        },
        ["elsweyr"] = {
            {name = "Rimmen", x = 0.85791016, y = 0.24414062, zoneId = 1086, poiIndex = 16, major = true},
            {name = "Orcrest", x = 0.47558594, y = 0.45507812, zoneId = 1086, poiIndex = 14, major = true},
            {name = "Riverhold", x = 0.49414062, y = 0.12402344, zoneId = 1086, poiIndex = 15, major = true},
            {name = "The Stitches", x = 0.38574219, y = 0.56396484, zoneId = 1086, poiIndex = 23, major = true},
            {name = "Star Haven Adeptorium", x = 0.32226562, y = 0.22558594, zoneId = 1086, poiIndex = 32},
            {name = "Sandswirl Manor", x = 0.65673828, y = 0.20117188, zoneId = 1086, poiIndex = 37},
            {name = "The Prowl", x = 0.36914062, y = 0.39013672, zoneId = 1086, poiIndex = 18},
            {name = "Ashen Scar", x = 0.55419922, y = 0.40136719, zoneId = 1086, poiIndex = 22},
            {name = "Rimmen Necropolis", x = 0.70019531, y = 0.41308594, zoneId = 1086, poiIndex = 13},
            {name = "Anequina Aqueduct", x = 0.79443359, y = 0.45214844, zoneId = 1086, poiIndex = 19},
            {name = "Hakoshae", x = 0.76904297, y = 0.51708984, zoneId = 1086, poiIndex = 17},
            {name = "Shadow Dance Ruins", x = 0.65576172, y = 0.51611328, zoneId = 1086, poiIndex = 33},
            {name = "Weeping Scar", x = 0.5859375, y = 0.44677734, zoneId = 1086, poiIndex = 20},
            {name = "Sleepy Senche Mine", x = 0.22558594, y = 0.47265625, zoneId = 1086, poiIndex = 35},
            {name = "Cicatrice", x = 0.22949219, y = 0.60449219, zoneId = 1086, poiIndex = 21},
            {name = "Merryvale Farms", x = 0.37402344, y = 0.63085938, zoneId = 1086, poiIndex = 25},
            {name = "Two Moons at Tenmar Temple", x = 0.58007812, y = 0.72216797, zoneId = 1086, poiIndex = 24, wrap = 0.07128906},
            {name = "Sunspire", x = 0.34960938, y = 0.77392578, destinationId = 1121},
            {name = "Moon Gate of Anequina", x = 0.25195312, y = 0.75439453, zoneId = 1086, poiIndex = 34},
            {name = "Valenwood Gate", x = 0.10058594, y = 0.71875, zoneId = 1086, poiIndex = 46},
        },
        ["glenumbra"] = {
            {name = "Daggerfall", x = 0.22021484, y = 0.78320312, zoneId = 3, poiIndex = 4, major = true, bottom = true},
            {name = "Aldcroft", x = 0.62792969, y = 0.56494141, zoneId = 3, poiIndex = 6, major = true, left = true},
            {name = "Camlorn", x = 0.50488281, y = 0.29882812, zoneId = 3, poiIndex = 13, major = true, bottom = true},
            {name = "Crosswych", x = 0.86376953, y = 0.10693359, zoneId = 3, poiIndex = 16, major = true, bottom = true},
            {name = "Deleyn’s Mill", x = 0.484375, y = 0.7890625, zoneId = 3, poiIndex = 5},
            {name = "Beldama Wyrd Tree", x = 0.32714844, y = 0.48583984, zoneId = 3, poiIndex = 14},
            {name = "Dresan Keep", x = 0.45849609, y = 0.59326172, zoneId = 3, poiIndex = 18},
            {name = "Westtry", x = 0.40722656, y = 0.45751953, zoneId = 3, poiIndex = 9},
            {name = "Eagle’s Brook", x = 0.40869141, y = 0.28857422, zoneId = 3, poiIndex = 12},
            {name = "Cath Bedraud", x = 0.66845703, y = 0.22119141, zoneId = 3, poiIndex = 17},
            {name = "Dwynnarth Ruins", x = 0.73046875, y = 0.26806641, zoneId = 3, poiIndex = 39},
            {name = "Hag Fen", x = 0.625, y = 0.42675781, zoneId = 3, poiIndex = 2},
            {name = "Balefire Island", x = 0.49072266, y = 0.22851562, zoneId = 3, poiIndex = 52},
            {name = "Mines of Khuras", x = 0.70214844, y = 0.49755859, zoneId = 3, poiIndex = 22},
            {name = "Shrieking Scar", x = 0.29492188, y = 0.56884766, zoneId = 3, poiIndex = 7},
            {name = "Cryptwatch Fort", x = 0.76416016, y = 0.08447266, zoneId = 3, poiIndex = 25},
        },
        ["glenumbracamlornkeep"] = {
            {name = "Daggerfall", x = 0.28417969, y = 0.80712891, zoneId = 3, poiIndex = 4, major = true},
            {name = "Crosswych", x = 0.81591797, y = 0.10400391, zoneId = 3, poiIndex = 16, major = true},
            {name = "Aldcroft", x = 0.58935547, y = 0.59130859, zoneId = 3, poiIndex = 6, major = true},
        },
        ["goldcoast"] = {
            {name = "Kvatch", x = 0.80703125, y = 0.35234375, zoneId = 823, poiIndex = 5, major = true},
            {name = "Anvil", x = 0.4125, y = 0.609375, zoneId = 823, poiIndex = 6, major = true},
            {name = "Knightsgrave", x = 0.2203125, y = 0.1734375, zoneId = 823, poiIndex = 9},
            {name = "Beldaburo", x = 0.2328125, y = 0.26484375, zoneId = 823, poiIndex = 12},
            {name = "Jarol Estate", x = 0.27109375, y = 0.33359375, zoneId = 823, poiIndex = 14},
            {name = "Garlas Malatar", x = 0.16015625, y = 0.484375, zoneId = 823, poiIndex = 17},
            {name = "Dark Brotherhood Sanctuary", x = 0.52109375, y = 0.353125, zoneId = 823, poiIndex = 22},
            {name = "Black Drake Villa", x = 0.609375, y = 0.25390625, destinationId = 1228},
            {name = "Hrota Cave", x = 0.4140625, y = 0.42109375, zoneId = 823, poiIndex = 7},
            {name = "Garlas Agea", x = 0.58359375, y = 0.48671875, zoneId = 823, poiIndex = 8},
            {name = "Kvatch Arena", x = 0.88984375, y = 0.3328125, zoneId = 823, poiIndex = 21},
            {name = "At-Himah Family Estate", x = 0.72265625, y = 0.425, zoneId = 823, poiIndex = 11},
            {name = "Tribune’s Folly", x = 0.6328125, y = 0.52109375, zoneId = 823, poiIndex = 10},
            {name = "Varen’s Wall Gatehouse", x = 0.9265625, y = 0.47734375, zoneId = 823, poiIndex = 16},
            {name = "Enclave of the Hourglass", x = 0.81640625, y = 0.653125, zoneId = 823, poiIndex = 13},
            {name = "Anvil Lighthouse", x = 0.33359375, y = 0.6546875, zoneId = 823, poiIndex = 15},
        },
        ["grahtwood"] = {
            {name = "Elden Root", x = 0.60107422, y = 0.43603516, zoneId = 383, poiIndex = 24, major = true},
            {name = "Haven", x = 0.74755859, y = 0.765625, zoneId = 383, poiIndex = 3, major = true},
            {name = "Redfur Trading Post", x = 0.35449219, y = 0.11425781, zoneId = 383, poiIndex = 32, major = true},
            {name = "Reman’s Bluff", x = 0.16845703, y = 0.22949219, zoneId = 383, poiIndex = 4},
            {name = "Reliquary of Stars", x = 0.47021484, y = 0.26904297, zoneId = 383, poiIndex = 1},
            {name = "Cormount", x = 0.59277344, y = 0.19970703, zoneId = 383, poiIndex = 31},
            {name = "Goldfolly", x = 0.39208984, y = 0.36621094, zoneId = 383, poiIndex = 33},
            {name = "Laeloria", x = 0.54394531, y = 0.30273438, zoneId = 383, poiIndex = 23},
            {name = "Karthdar", x = 0.65234375, y = 0.27392578, zoneId = 383, poiIndex = 30},
            {name = "Gil-Var-Delle", x = 0.31152344, y = 0.45166016, zoneId = 383, poiIndex = 6},
            {name = "Falinesti Winter Site", x = 0.39746094, y = 0.55322266, zoneId = 383, poiIndex = 29},
            {name = "Ossuary of Telacar", x = 0.73974609, y = 0.48730469, zoneId = 383, poiIndex = 11},
            {name = "Root Sunder Ruins", x = 0.64746094, y = 0.56103516, zoneId = 383, poiIndex = 2},
            {name = "Brackenleaf", x = 0.76318359, y = 0.58496094, zoneId = 383, poiIndex = 10},
            {name = "Bone Orchard", x = 0.50341797, y = 0.70800781, zoneId = 383, poiIndex = 5},
            {name = "Southpoint", x = 0.37011719, y = 0.80419922, zoneId = 383, poiIndex = 25},
            {name = "The Gray Mire", x = 0.52392578, y = 0.79931641, zoneId = 383, poiIndex = 9},
            {name = "Cave of Broken Sails", x = 0.62451172, y = 0.81201172, zoneId = 383, poiIndex = 7},
        },
        ["greenshade"] = {
            {name = "Marbruk", x = 0.76416016, y = 0.55078125, zoneId = 108, poiIndex = 32, major = true},
            {name = "Woodhearth", x = 0.17285156, y = 0.67675781, zoneId = 108, poiIndex = 3, major = true},
            {name = "Moonhenge", x = 0.24316406, y = 0.1796875, zoneId = 108, poiIndex = 7},
            {name = "Hectahame", x = 0.47851562, y = 0.16699219, zoneId = 108, poiIndex = 16},
            {name = "Seaside Sanctuary", x = 0.20068359, y = 0.32519531, zoneId = 108, poiIndex = 13},
            {name = "Dread Vullain", x = 0.40722656, y = 0.34326172, zoneId = 108, poiIndex = 15},
            {name = "Verrant Morass", x = 0.55517578, y = 0.296875, zoneId = 108, poiIndex = 5},
            {name = "Driladan Pass", x = 0.69726562, y = 0.42333984, zoneId = 108, poiIndex = 9},
            {name = "Rulanyil’s Fall", x = 0.39306641, y = 0.48828125, zoneId = 108, poiIndex = 1},
            {name = "Falinesti Spring Site", x = 0.50488281, y = 0.43261719, zoneId = 108, poiIndex = 46},
            {name = "Serpent’s Grotto", x = 0.26904297, y = 0.46972656, zoneId = 108, poiIndex = 11},
            {name = "Rootwater Grove", x = 0.31103516, y = 0.63232422, zoneId = 108, poiIndex = 4},
            {name = "Bramblebreach", x = 0.66455078, y = 0.64013672, zoneId = 108, poiIndex = 2},
            {name = "Shadows Crawl", x = 0.53320312, y = 0.61376953, zoneId = 108, poiIndex = 8},
            {name = "Shademist Moors", x = 0.31201172, y = 0.79443359, zoneId = 108, poiIndex = 6},
            {name = "Greenheart", x = 0.45361328, y = 0.85546875, zoneId = 108, poiIndex = 14},
            {name = "Labyrinth", x = 0.56933594, y = 0.76757812, zoneId = 108, poiIndex = 57},
            {name = "Spinner’s Cottage", x = 0.6328125, y = 0.69824219, zoneId = 108, poiIndex = 12},
            {name = "Shrouded Vale", x = 0.73144531, y = 0.80419922, zoneId = 108, poiIndex = 10},
        },
        ["hewsbane"] = {
            {name = "Abah's Landing", x = 0.728125, y = 0.49140625, zoneId = 816, poiIndex = 9, major = true},
        },
        ["khenarthisroost"] = {
            {name = "Mistral", x = 0.48876953, y = 0.484375, zoneId = 537, poiIndex = 4, major = true},
        },
        ["malabaltor"] = {
            {name = "Baandari Trading Post", x = 0.89388021, y = 0.37109375, zoneId = 58, poiIndex = 27, major = true},
            {name = "Velyn Harbor", x = 0.12434896, y = 0.46679688, zoneId = 58, poiIndex = 26, major = true},
            {name = "Vulkwasten", x = 0.44466146, y = 0.45768229, zoneId = 58, poiIndex = 17, major = true},
            {name = "Fuller’s Break", x = 0.26041667, y = 0.38867188, zoneId = 58, poiIndex = 18},
            {name = "Ilayas Ruins", x = 0.19335938, y = 0.51822917, zoneId = 58, poiIndex = 21},
            {name = "Crimson Cove", x = 0.37825521, y = 0.36914062, zoneId = 58, poiIndex = 37},
            {name = "Dra’bul", x = 0.38606771, y = 0.53125, zoneId = 58, poiIndex = 23},
            {name = "Jode’s Pocket", x = 0.61523438, y = 0.39127604, zoneId = 58, poiIndex = 19},
            {name = "Wilding Run", x = 0.7265625, y = 0.23372396, zoneId = 58, poiIndex = 16},
            {name = "Treehenge", x = 0.82747396, y = 0.15104167, zoneId = 58, poiIndex = 24},
            {name = "Silvenar", x = 0.70703125, y = 0.41731771, zoneId = 58, poiIndex = 20},
            {name = "Ouze", x = 0.82552083, y = 0.49348958, zoneId = 58, poiIndex = 1},
            {name = "Valeguard", x = 0.80403646, y = 0.51692708, zoneId = 58, poiIndex = 25},
            {name = "Bloodtoil Valley", x = 0.64583333, y = 0.56705729, zoneId = 58, poiIndex = 15},
            {name = "Belarata", x = 0.65820312, y = 0.65950521, zoneId = 58, poiIndex = 36},
            {name = "Jathsogur", x = 0.74674479, y = 0.78971354, zoneId = 58, poiIndex = 14},
            {name = "Abamath", x = 0.55078125, y = 0.8046875, zoneId = 58, poiIndex = 22},
            {name = "Tanglehaven", x = 0.56380208, y = 0.59375, zoneId = 58, poiIndex = 51},
            {name = "Deepwoods", x = 0.20768229, y = 0.57161458, zoneId = 58, poiIndex = 28},
            {name = "Falinesti Summer Site", x = 0.33007812, y = 0.51367188, zoneId = 58, poiIndex = 52},
        },
        ["murkmire"] = {
            {name = "Dead-Water Village", x = 0.20546875, y = 0.34921875, zoneId = 726, poiIndex = 3, major = true},
            {name = "Lilmoth", x = 0.86796875, y = 0.8265625, zoneId = 726, poiIndex = 1, major = true},
            {name = "Bright-Throat Village", x = 0.7546875, y = 0.5171875, zoneId = 726, poiIndex = 2, major = true},
        },
        ["reach"] = {
            {name = "Markarth", x = 0.25, y = 0.57890625, zoneId = 1207, poiIndex = 1, major = true},
            {name = "Deep Folk Crossing", x = 0.309375, y = 0.14375, zoneId = 1207, poiIndex = 10},
            {name = "Druadach Redoubt", x = 0.465625, y = 0.1953125, zoneId = 1207, poiIndex = 4},
            {name = "Bthardamz", x = 0.27734375, y = 0.3046875, zoneId = 1207, poiIndex = 16},
            {name = "Karthwasten", x = 0.56484375, y = 0.28203125, zoneId = 1207, poiIndex = 2},
            {name = "Four Skull Lookout", x = 0.65078125, y = 0.41015625, zoneId = 1207, poiIndex = 7},
            {name = "Wildspear Clan Camp", x = 0.43125, y = 0.39375, zoneId = 1207, poiIndex = 20},
            {name = "Red Eagle Redoubt", x = 0.66640625, y = 0.46796875, zoneId = 1207, poiIndex = 17},
            {name = "Rebel’s Retreat", x = 0.48515625, y = 0.4953125, zoneId = 1207, poiIndex = 11},
            {name = "Hroldan Ring", x = 0.640625, y = 0.6375, zoneId = 1207, poiIndex = 32},
            {name = "Briar Rock Ruins", x = 0.265625, y = 0.64296875, zoneId = 1207, poiIndex = 3},
            {name = "Reachwind Depths", x = 0.57109375, y = 0.6765625, zoneId = 1207, poiIndex = 18},
            {name = "Gloomreach", x = 0.78359375, y = 0.68515625, zoneId = 1207, poiIndex = 23},
            {name = "Lost Valley Redoubt", x = 0.87109375, y = 0.8, zoneId = 1207, poiIndex = 22},
            {name = "Valthume", x = 0.653125, y = 0.81953125, zoneId = 1207, poiIndex = 21},
            {name = "Vateshran Hollows", x = 0.4375, y = 0.78828125, zoneId = 1207, poiIndex = 19},
        },
        ["reapersmarch"] = {
            {name = "Rawl'kha", x = 0.49707031, y = 0.59521484, zoneId = 382, poiIndex = 33, major = true},
            {name = "Dune", x = 0.78564453, y = 0.41699219, zoneId = 382, poiIndex = 9, major = true},
            {name = "Arenthia", x = 0.55078125, y = 0.09765625, zoneId = 382, poiIndex = 13, major = true},
            {name = "The Vile Manse", x = 0.25830078, y = 0.12988281, zoneId = 382, poiIndex = 23},
            {name = "Fort Grimwatch", x = 0.24365234, y = 0.27929688, zoneId = 382, poiIndex = 2},
            {name = "Senalana", x = 0.44335938, y = 0.1328125, zoneId = 382, poiIndex = 5},
            {name = "Fort Sphinxmoth", x = 0.81640625, y = 0.13476562, zoneId = 382, poiIndex = 40},
            {name = "Greenhill", x = 0.38330078, y = 0.32421875, zoneId = 382, poiIndex = 11},
            {name = "Pa’alat", x = 0.64697266, y = 0.27978516, zoneId = 382, poiIndex = 12},
            {name = "Two Moons Path", x = 0.86669922, y = 0.38818359, zoneId = 382, poiIndex = 21},
            {name = "Thizzrini Arena", x = 0.5390625, y = 0.44433594, zoneId = 382, poiIndex = 14},
            {name = "Vinedusk Village", x = 0.21972656, y = 0.36474609, zoneId = 382, poiIndex = 4},
            {name = "Falinesti Autumn Site", x = 0.33691406, y = 0.50927734, zoneId = 382, poiIndex = 6},
            {name = "S’ren-ja", x = 0.62109375, y = 0.58886719, zoneId = 382, poiIndex = 7},
            {name = "Do’Krin Monastery", x = 0.19921875, y = 0.66259766, zoneId = 382, poiIndex = 8},
            {name = "Thormar", x = 0.38037109, y = 0.70996094, zoneId = 382, poiIndex = 1},
            {name = "Hadran’s Caravan", x = 0.56298828, y = 0.73925781, zoneId = 382, poiIndex = 10},
            {name = "Willowgrove", x = 0.43310547, y = 0.828125, zoneId = 382, poiIndex = 22},
            {name = "Moonmont", x = 0.26953125, y = 0.87402344, zoneId = 382, poiIndex = 3},
        },
        ["rivenspire"] = {
            {name = "Northpoint", x = 0.80419922, y = 0.17675781, zoneId = 20, poiIndex = 4, major = true},
            {name = "Shornhelm", x = 0.42578125, y = 0.49902344, zoneId = 20, poiIndex = 10, major = true},
            {name = "Hoarfrost Downs", x = 0.72705078, y = 0.56103516, zoneId = 20, poiIndex = 21, major = true},
            {name = "Northsalt Village", x = 0.76513672, y = 0.08544922, zoneId = 20, poiIndex = 51},
            {name = "Westwind Lighthouse", x = 0.60400391, y = 0.11962891, zoneId = 20, poiIndex = 53},
            {name = "Old Fell’s Fort", x = 0.66503906, y = 0.29492188, zoneId = 20, poiIndex = 49},
            {name = "Erokii Ruins", x = 0.41064453, y = 0.27783203, zoneId = 20, poiIndex = 35},
            {name = "Ravenwatch Castle", x = 0.28222656, y = 0.42871094, zoneId = 20, poiIndex = 13},
            {name = "Crestshade", x = 0.21972656, y = 0.49658203, zoneId = 20, poiIndex = 5},
            {name = "Camp Tamrith", x = 0.27880859, y = 0.59960938, zoneId = 20, poiIndex = 6},
            {name = "Silverhoof Vale", x = 0.39892578, y = 0.64990234, zoneId = 20, poiIndex = 3},
            {name = "Fell’s Run", x = 0.77636719, y = 0.40576172, zoneId = 20, poiIndex = 7},
            {name = "Edrald Estate", x = 0.7109375, y = 0.52001953, zoneId = 20, poiIndex = 11},
            {name = "Lorkrata Hills", x = 0.60546875, y = 0.40966797, zoneId = 20, poiIndex = 15},
            {name = "Moira’s Hope", x = 0.55126953, y = 0.71923828, zoneId = 20, poiIndex = 2},
            {name = "Sanguine Barrows", x = 0.72119141, y = 0.63427734, zoneId = 20, poiIndex = 9},
            {name = "Crypt of Hearts", x = 0.72314453, y = 0.76318359, destinationId = 130},
        },
        ["shadowfen"] = {
            {name = "Alten Corimont", x = 0.66992188, y = 0.54817708, zoneId = 117, poiIndex = 1, major = true},
            {name = "Stormhold", x = 0.45182292, y = 0.3203125, zoneId = 117, poiIndex = 2, major = true},
            {name = "Stillrise Village", x = 0.21614583, y = 0.37239583, zoneId = 117, poiIndex = 3},
            {name = "Mud Tree Village", x = 0.42838542, y = 0.44401042, zoneId = 117, poiIndex = 15},
            {name = "Sanguine’s Demesne", x = 0.6796875, y = 0.23502604, zoneId = 117, poiIndex = 40},
            {name = "Bogmother", x = 0.50716146, y = 0.35481771, zoneId = 117, poiIndex = 11},
            {name = "Ten-Maur-Wolk", x = 0.67643229, y = 0.48763021, zoneId = 117, poiIndex = 8},
            {name = "Forsaken Hamlet", x = 0.76757812, y = 0.47460938, zoneId = 117, poiIndex = 12},
            {name = "Zuuk", x = 0.35546875, y = 0.50390625, zoneId = 117, poiIndex = 4},
            {name = "Hatching Pools", x = 0.51757812, y = 0.52213542, zoneId = 117, poiIndex = 13},
            {name = "White Rose Prison", x = 0.27278646, y = 0.61653646, zoneId = 117, poiIndex = 25},
            {name = "Loriasel", x = 0.18945312, y = 0.71158854, zoneId = 117, poiIndex = 32},
            {name = "Hissmir", x = 0.36783854, y = 0.75520833, zoneId = 117, poiIndex = 5},
            {name = "Xal Ithix", x = 0.18294271, y = 0.79622396, zoneId = 117, poiIndex = 6},
            {name = "Deep Graves", x = 0.55598958, y = 0.72916667, zoneId = 117, poiIndex = 7},
            {name = "Murkwater", x = 0.44661458, y = 0.85807292, zoneId = 117, poiIndex = 9},
            {name = "Percolating Mire", x = 0.76367188, y = 0.75846354, zoneId = 117, poiIndex = 16},
            {name = "Sunscale Strand", x = 0.81445312, y = 0.83072917, zoneId = 117, poiIndex = 14},
        },
        ["southernelsweyr"] = {
            {name = "Senchal", x = 0.47167969, y = 0.48535156, zoneId = 1133, poiIndex = 6, major = true},
            {name = "Tideholm", x = 0.90869141, y = 0.80126953, mapId = 1684, major = true},
            {name = "Doomstone Keep", x = 0.57226562, y = 0.16259766, zoneId = 1133, poiIndex = 18},
            {name = "Pridehome", x = 0.37402344, y = 0.18359375, zoneId = 1133, poiIndex = 17},
            {name = "Forsaken Citadel", x = 0.53076172, y = 0.32226562, zoneId = 1133, poiIndex = 10},
            {name = "Black Heights", x = 0.16943359, y = 0.296875, zoneId = 1133, poiIndex = 8},
            {name = "Shrine of the Reforged", x = 0.20654297, y = 0.41796875, zoneId = 1133, poiIndex = 14},
            {name = "The Forgotten Mane", x = 0.19921875, y = 0.49902344, zoneId = 1133, poiIndex = 19},
            {name = "Khenarthi’s Arch", x = 0.31689453, y = 0.50146484, zoneId = 1133, poiIndex = 22},
            {name = "Purring Rock", x = 0.25878906, y = 0.55761719, zoneId = 1133, poiIndex = 21},
            {name = "Moonlit Cove", x = 0.14550781, y = 0.65429688, zoneId = 1133, poiIndex = 9},
            {name = "Ri’Atahrashi’s Training Ground", x = 0.44873047, y = 0.65820312, zoneId = 1133, poiIndex = 15, wrap = 0.07861328},
            {name = "Zazaradi’s Quarry and Mine", x = 0.51171875, y = 0.75634766, zoneId = 1133, poiIndex = 16, wrap = 0.08007812},
            {name = "South Guard Ruins", x = 0.70166016, y = 0.74511719, zoneId = 1133, poiIndex = 7},
        },
        ["stonefalls"] = {
            {name = "Davon's Watch", x = 0.83056641, y = 0.30078125, zoneId = 41, poiIndex = 4, major = true},
            {name = "Ebonheart", x = 0.54248047, y = 0.546875, zoneId = 41, poiIndex = 15, major = true},
            {name = "Kragenmoor", x = 0.15234375, y = 0.67871094, zoneId = 41, poiIndex = 10, major = true},
            {name = "Fort Virak", x = 0.1875, y = 0.20996094, zoneId = 41, poiIndex = 19},
            {name = "Lukiul Uxith", x = 0.23681641, y = 0.34570312, zoneId = 41, poiIndex = 11},
            {name = "Hrogar’s Hold", x = 0.33154297, y = 0.33691406, zoneId = 41, poiIndex = 5},
            {name = "Fungal Grotto", x = 0.06982422, y = 0.41308594, destinationId = 283},
            {name = "Iliath Temple", x = 0.12548828, y = 0.50732422, zoneId = 41, poiIndex = 14},
            {name = "Heimlyn Keep", x = 0.22900391, y = 0.47021484, zoneId = 41, poiIndex = 9},
            {name = "Sulfur Pools", x = 0.29833984, y = 0.51708984, zoneId = 41, poiIndex = 13},
            {name = "Sathram Plantation", x = 0.11914062, y = 0.54150391, zoneId = 41, poiIndex = 7},
            {name = "Vivec’s Antlers", x = 0.48828125, y = 0.47460938, zoneId = 41, poiIndex = 2},
            {name = "Tormented Spire", x = 0.40820312, y = 0.67822266, zoneId = 41, poiIndex = 16},
            {name = "Brothers of Strife", x = 0.54931641, y = 0.70117188, zoneId = 41, poiIndex = 8},
            {name = "Fort Arand", x = 0.640625, y = 0.69921875, zoneId = 41, poiIndex = 1},
            {name = "Ash Mountain", x = 0.73974609, y = 0.5078125, zoneId = 41, poiIndex = 17},
            {name = "Othrenis", x = 0.75195312, y = 0.62841797, zoneId = 41, poiIndex = 6},
            {name = "Senie", x = 0.78955078, y = 0.53125, zoneId = 41, poiIndex = 12},
            {name = "Starved Plain", x = 0.82128906, y = 0.45800781, zoneId = 41, poiIndex = 3},
            {name = "Crow’s Wood", x = 0.93603516, y = 0.32275391, zoneId = 41, poiIndex = 18},
        },
        ["stormhaven"] = {
            {name = "Koeglin Village", x = 0.10058594, y = 0.45166016, mapId = 532, major = true, bottom = true},
            {name = "Alcaire Castle", x = 0.12988281, y = 0.20556641, mapId = 34, major = true, bottom = true},
            {name = "Wayrest", x = 0.53955078, y = 0.68359375, mapId = 33, major = true, bottom = true},
            {name = "Wind Keep", x = 0.57226562, y = 0.48583984, zoneId = 19, poiIndex = 7},
            {name = "Dreughside", x = 0.47412109, y = 0.53369141, zoneId = 19, poiIndex = 8},
            {name = "Firebrand Keep", x = 0.39208984, y = 0.30322266, zoneId = 19, poiIndex = 13},
            {name = "Pariah Abbey", x = 0.50732422, y = 0.375, zoneId = 19, poiIndex = 6},
            {name = "Cumberland’s Watch", x = 0.49169922, y = 0.48681641, zoneId = 19, poiIndex = 9},
            {name = "Nurin Farm", x = 0.16162109, y = 0.29101562, zoneId = 19, poiIndex = 15},
            {name = "Vanne Farm", x = 0.25439453, y = 0.40429688, zoneId = 19, poiIndex = 16},
            {name = "Koeglin Lighthouse", x = 0.09765625, y = 0.48388672, zoneId = 19, poiIndex = 11},
            {name = "at-Tura Estate", x = 0.34716797, y = 0.55712891, zoneId = 19, poiIndex = 10},
            {name = "Farangel’s Landing", x = 0.45654297, y = 0.68896484, zoneId = 19, poiIndex = 5},
            {name = "Dro-Dara Plantation", x = 0.71875, y = 0.58935547, zoneId = 19, poiIndex = 3},
            {name = "Shinji’s Scarp", x = 0.74414062, y = 0.35839844, zoneId = 19, poiIndex = 2},
            {name = "Weeping Giant", x = 0.88183594, y = 0.49853516, zoneId = 19, poiIndex = 60},
        },
        ["strosmkai"] = {
            {name = "Port Hunding", x = 0.71549479, y = 0.38736979, zoneId = 534, poiIndex = 3, major = true},
        },
        ["summerset"] = {
            {name = "Lillandril", x = 0.10888672, y = 0.36376953, zoneId = 1011, poiIndex = 9, major = true},
            {name = "Shimmerene", x = 0.67871094, y = 0.41552734, zoneId = 1011, poiIndex = 8, major = true},
            {name = "Alinor", x = 0.35986328, y = 0.62744141, zoneId = 1011, poiIndex = 7, major = true},
            {name = "Sunhold", x = 0.38476562, y = 0.72167969, zoneId = 1011, poiIndex = 25, major = true},
            {name = "Karnwasten", x = 0.27246094, y = 0.16308594, zoneId = 1011, poiIndex = 26},
            {name = "Gryphon Aerie", x = 0.57763672, y = 0.21679688, zoneId = 1011, poiIndex = 38},
            {name = "Corgrad Wastes", x = 0.22021484, y = 0.23779297, zoneId = 1011, poiIndex = 18},
            {name = "Direnni Acropolis", x = 0.63867188, y = 0.28662109, zoneId = 1011, poiIndex = 10},
            {name = "Illumination Academy", x = 0.34814453, y = 0.29101562, zoneId = 1011, poiIndex = 17},
            {name = "Cloudrest", x = 0.43652344, y = 0.32958984, destinationId = 1051},
            {name = "Ebon Stadmont", x = 0.4375, y = 0.39355469, zoneId = 1011, poiIndex = 15},
            {name = "Eldbur Ruins", x = 0.55126953, y = 0.33203125, zoneId = 1011, poiIndex = 50, wrap = 0.03222656},
            {name = "Sea Keep", x = 0.21044922, y = 0.45214844, zoneId = 1011, poiIndex = 16},
            {name = "Russafeld", x = 0.50585938, y = 0.46142578, zoneId = 1011, poiIndex = 11},
            {name = "Rellenthil", x = 0.38623047, y = 0.50146484, zoneId = 1011, poiIndex = 13},
            {name = "Alinor Docks", x = 0.23095703, y = 0.49365234, zoneId = 1011, poiIndex = 36},
            {name = "Cey-Tarn Keep", x = 0.36474609, y = 0.58349609, zoneId = 1011, poiIndex = 14},
            {name = "Keep of the Eleven Forces", x = 0.61181641, y = 0.50634766, zoneId = 1011, poiIndex = 39, wrap = 0.06054688},
            {name = "Garden of the Sacred Numbers", x = 0.65087891, y = 0.54492188, zoneId = 1011, poiIndex = 40, wrap = 0.07275391},
            {name = "Sil-Var-Woad", x = 0.73046875, y = 0.64941406, zoneId = 1011, poiIndex = 12},
            {name = "Dusk Keep", x = 0.68945312, y = 0.82226562, zoneId = 1011, poiIndex = 53},
        },
        ["therift"] = {
            {name = "Riften", x = 0.63183594, y = 0.50683594, zoneId = 103, poiIndex = 21, major = true},
            {name = "Shor's Stone", x = 0.64746094, y = 0.25048828, zoneId = 103, poiIndex = 1, major = true},
            {name = "Nimalten", x = 0.22363281, y = 0.44287109, zoneId = 103, poiIndex = 5, major = true},
            {name = "Pinepeak Cavern", x = 0.11132812, y = 0.21875, zoneId = 103, poiIndex = 4},
            {name = "Ivarstead", x = 0.06005859, y = 0.32666016, zoneId = 103, poiIndex = 38},
            {name = "Geirmund’s Hall", x = 0.234375, y = 0.29150391, zoneId = 103, poiIndex = 19},
            {name = "The Lion’s Den", x = 0.05029297, y = 0.47460938, zoneId = 103, poiIndex = 31},
            {name = "Taarengrav", x = 0.1328125, y = 0.47998047, zoneId = 103, poiIndex = 9},
            {name = "Treva’s Farm", x = 0.34228516, y = 0.46533203, zoneId = 103, poiIndex = 11},
            {name = "Vernim Woods", x = 0.37207031, y = 0.27783203, zoneId = 103, poiIndex = 2},
            {name = "Northwind Mine", x = 0.48632812, y = 0.22119141, zoneId = 103, poiIndex = 7},
            {name = "Boulderfall Pass", x = 0.60351562, y = 0.38037109, zoneId = 103, poiIndex = 3},
            {name = "Fallowstone Hall", x = 0.61914062, y = 0.21777344, zoneId = 103, poiIndex = 6},
            {name = "Honrich Tower", x = 0.34667969, y = 0.48388672, zoneId = 103, poiIndex = 8},
            {name = "Skald’s Retreat", x = 0.57714844, y = 0.5703125, zoneId = 103, poiIndex = 10},
            {name = "Frostmoon Farmstead", x = 0.68652344, y = 0.64160156, zoneId = 103, poiIndex = 60},
            {name = "Lost Prospect", x = 0.82958984, y = 0.47802734, zoneId = 103, poiIndex = 18},
            {name = "Fullhelm Fort", x = 0.91259766, y = 0.55664062, zoneId = 103, poiIndex = 22},
            {name = "Forelhost", x = 0.82714844, y = 0.61962891, zoneId = 103, poiIndex = 13},
            {name = "Trolhetta", x = 0.81640625, y = 0.72509766, zoneId = 103, poiIndex = 12},
        },
        ["u32_fargravezone"] = {
            {name = "The Shambles", x = 0.63623047, y = 0.42333984, mapId = 2082, major = true},
        },
        ["u34_systreszone"] = {
            {name = "Gonfalon Bay", x = 0.58789062, y = 0.91259766, zoneId = 1318, poiIndex = 1, major = true},
            {name = "Stonelore Grove", x = 0.12841797, y = 0.67724609, zoneId = 1318, poiIndex = 4, major = true},
            {name = "Amenos Station", x = 0.58642578, y = 0.44824219, zoneId = 1318, poiIndex = 8, major = true},
        },
        ["u36_galenisland"] = {
            {name = "Vastyr", x = 0.22607422, y = 0.72753906, zoneId = 1383, poiIndex = 1, major = true},
        },
        ["u38_apocrypha"] = {
            {name = "Cipher's Midden", x = 0.59082031, y = 0.59326172, zoneId = 1413, poiIndex = 6, major = true},
        },
        ["u38_telvannipeninsula"] = {
            {name = "Ald Isra", x = 0.25195312, y = 0.42919922, zoneId = 1414, poiIndex = 3, major = true},
            {name = "Necrom", x = 0.89501953, y = 0.29589844, zoneId = 1414, poiIndex = 8, major = true},
        },
        ["u48_overland"] = {
            {name = "Shor's Stand", x = 0.28320312, y = 0.54931641, zoneId = 1502, poiIndex = 9, major = true},
            {name = "Sunport", x = 0.58740234, y = 0.46337891, zoneId = 1502, poiIndex = 1, major = true},
            {name = "Shell-Tide Village", x = 0.56591797, y = 0.80859375, zoneId = 1502, poiIndex = 12, major = true},
        },
        ["vvardenfell"] = {
            {name = "Vivec City", x = 0.48741319, y = 0.93706597, zoneId = 849, poiIndex = 75, major = true},
            {name = "Balmora", x = 0.44921875, y = 0.61328125, zoneId = 849, poiIndex = 15, major = true},
            {name = "Sadrith Mora", x = 0.85112847, y = 0.46701389, zoneId = 849, poiIndex = 11, major = true},
            {name = "Vos", x = 0.64019097, y = 0.27821181, zoneId = 849, poiIndex = 8, major = true},
            {name = "Gnisis", x = 0.21180556, y = 0.32682292, zoneId = 849, poiIndex = 1, major = true},
            {name = "Suran", x = 0.62717014, y = 0.76996528, zoneId = 849, poiIndex = 14, major = true},
            {name = "Molag Mar", x = 0.69791667, y = 0.81336806, zoneId = 849, poiIndex = 74, major = true},
        },
        ["westernskryim"] = {
            {name = "Solitude", x = 0.57470703, y = 0.34570312, zoneId = 1160, poiIndex = 1, major = true},
        },
        ["westwealdoverland"] = {
            {name = "Skingrad", x = 0.61914062, y = 0.60253906, zoneId = 1443, poiIndex = 1, major = true},
            {name = "Ontus", x = 0.57470703, y = 0.38085938, zoneId = 1443, poiIndex = 20, major = true},
            {name = "Vashabar", x = 0.3671875, y = 0.734375, zoneId = 1443, poiIndex = 12, major = true},
            {name = "Lucent Citadel", x = 0.75585938, y = 0.08300781, destinationId = 1478},
            {name = "Valente Vineyards", x = 0.61572266, y = 0.13623047, zoneId = 1443, poiIndex = 22, wrap = 0.04492188},
            {name = "Fort Colovia", x = 0.79980469, y = 0.17724609, zoneId = 1443, poiIndex = 11},
            {name = "Broken Promises Cave", x = 0.66259766, y = 0.34423828, zoneId = 1443, poiIndex = 42},
            {name = "Wendir", x = 0.76318359, y = 0.28613281, zoneId = 1443, poiIndex = 43},
            {name = "Weatherleah Estate", x = 0.64697266, y = 0.46972656, zoneId = 1443, poiIndex = 21},
            {name = "Elenglynn", x = 0.76171875, y = 0.4140625, zoneId = 1443, poiIndex = 34},
            {name = "Leftwheal Trading Post", x = 0.34277344, y = 0.45947266, zoneId = 1443, poiIndex = 14},
            {name = "Niryastare", x = 0.17285156, y = 0.52832031, zoneId = 1443, poiIndex = 33},
            {name = "Sutch", x = 0.16113281, y = 0.68017578, zoneId = 1443, poiIndex = 24},
            {name = "Hastrel Hollow", x = 0.31689453, y = 0.61865234, zoneId = 1443, poiIndex = 32},
            {name = "Feldagard Keep", x = 0.45458984, y = 0.64550781, zoneId = 1443, poiIndex = 19, wrap = 0.04541016},
            {name = "Hoperoot", x = 0.55761719, y = 0.52636719, zoneId = 1443, poiIndex = 31},
            {name = "The Outcast Inn", x = 0.69287109, y = 0.53564453, zoneId = 1443, poiIndex = 17},
            {name = "Rustwall Estate", x = 0.75683594, y = 0.68554688, zoneId = 1443, poiIndex = 15},
            {name = "Silorn", x = 0.91357422, y = 0.67675781, zoneId = 1443, poiIndex = 13},
            {name = "Ostumir", x = 0.49658203, y = 0.76171875, zoneId = 1443, poiIndex = 65},
        },
        ["wrothgar"] = {
            {name = "Orsinium", x = 0.68917411, y = 0.60993304, zoneId = 684, poiIndex = 33, major = true},
            {name = "Morkul Stronghold", x = 0.47991071, y = 0.49944196, zoneId = 684, poiIndex = 26, major = true},
            {name = "Jehanna Docks", x = 0.73828125, y = 0.18582589, zoneId = 684, poiIndex = 47},
            {name = "Fharun Stronghold", x = 0.66294643, y = 0.3046875, zoneId = 684, poiIndex = 9},
            {name = "Frozen Fleet", x = 0.58649554, y = 0.40457589, zoneId = 684, poiIndex = 30},
            {name = "Maelstrom Arena", x = 0.91573661, y = 0.32979911, zoneId = 684, poiIndex = 55},
            {name = "Rkindaleft", x = 0.94196429, y = 0.46651786, zoneId = 684, poiIndex = 29},
            {name = "Shatul Range", x = 0.76841518, y = 0.49051339, zoneId = 684, poiIndex = 27},
            {name = "Torug’s Arch", x = 0.59542411, y = 0.58649554, zoneId = 684, poiIndex = 48},
            {name = "Graystone Quarry", x = 0.50390625, y = 0.81752232, zoneId = 684, poiIndex = 13},
            {name = "Old Orsinium", x = 0.16629464, y = 0.63169643, zoneId = 684, poiIndex = 2},
            {name = "Honor’s Rest", x = 0.29296875, y = 0.89955357, zoneId = 684, poiIndex = 4},
            {name = "Frostbreak Fortress", x = 0.39508929, y = 0.80245536, zoneId = 684, poiIndex = 11},
            {name = "Shipwreck Cove", x = 0.265625, y = 0.65959821, zoneId = 684, poiIndex = 45},
            {name = "Paragon’s Remembrance", x = 0.07645089, y = 0.74274554, zoneId = 684, poiIndex = 1},
            {name = "Exile’s Barrow", x = 0.36104911, y = 0.55301339, zoneId = 684, poiIndex = 28},
            {name = "Merchant’s Gate", x = 0.60100446, y = 0.81194196, zoneId = 684, poiIndex = 50},
        },
    }
    local zoneLandmarks = {
        ["alikr"] = {
            {name = "Volenfell", destinationId = 22, x = 0.87632, y = 0.43155},
        },
        ["artaeum"] = {
            {name = "Ceporah Tower", zoneId = 1027, poiIndex = 2, major = true},
            {name = "Traitor’s Vault", zoneId = 1027, poiIndex = 4},
            {name = "Colosseum of the Old Ways", zoneId = 1027, poiIndex = 5},
            {name = "Artaeum Craftworks", zoneId = 1027, poiIndex = 1},
        },
        ["auridon"] = {
            {name = "The Banished Cells", destinationId = 380, x = 0.3297, y = 0.07343},
        },
        ["ava_whole"] = {
            {name = "Imperial City Prison", destinationId = 678, x = 0.5729, y = 0.39093},
            {name = "White-Gold Tower", destinationId = 688, x = 0.504, y = 0.492},
            {name = "Chorrol", zoneId = 181, poiIndex = 22, major = true},
            {name = "Cheydinhal", zoneId = 181, poiIndex = 45, major = true},
            {name = "Bruma", zoneId = 181, poiIndex = 106, major = true},
            {name = "Sardavar Leed", zoneId = 181, poiIndex = 1},
            {name = "Culotte", zoneId = 181, poiIndex = 4},
            {name = "Abbey of the Eight", zoneId = 181, poiIndex = 13},
            {name = "Hackdirt", zoneId = 181, poiIndex = 19},
            {name = "Ninendava", zoneId = 181, poiIndex = 25},
            {name = "Empire Tower", zoneId = 181, poiIndex = 33},
            {name = "Lake Mist Ruins", zoneId = 181, poiIndex = 34},
            {name = "Kingscrest Cavern", zoneId = 181, poiIndex = 38},
            {name = "Muck Valley Cavern", zoneId = 181, poiIndex = 39},
            {name = "Vahtacen", zoneId = 181, poiIndex = 41},
            {name = "Nornal", zoneId = 181, poiIndex = 44},
            {name = "Temple of the Ancestor Moths", zoneId = 181, poiIndex = 51},
            {name = "Cloud Ruler Temple", zoneId = 181, poiIndex = 79},
            {name = "Weynon Priory", zoneId = 181, poiIndex = 88},
            {name = "Weye", zoneId = 181, poiIndex = 93},
            {name = "White Fall Mountain", zoneId = 181, poiIndex = 100},
        },
        ["balfoyen"] = {
            {name = "Bal Foyen Dockyards", zoneId = 281, poiIndex = 5},
            {name = "Fort Zeren", zoneId = 281, poiIndex = 6},
            {name = "Hidden Dagger Landing Site", zoneId = 281, poiIndex = 7},
            {name = "Plantation Point Overlook", zoneId = 281, poiIndex = 8},
        },
        ["bangkorai"] = {
            {name = "Blackheart Haven", destinationId = 38, x = 0.34294, y = 0.23234},
            {name = "Fang Lair", destinationId = 1009, x = 0.71663, y = 0.14577},
            {name = "Unhallowed Grave", destinationId = 1153, x = 0.67178, y = 0.80268},
        },
        ["betnihk"] = {
            {name = "Grimfield", zoneId = 535, poiIndex = 1},
            {name = "Carved Hills", zoneId = 535, poiIndex = 2},
            {name = "Moriseli", zoneId = 535, poiIndex = 6},
            {name = "Carzog’s Demise", zoneId = 535, poiIndex = 7},
            {name = "Gilbard’s Nook", zoneId = 535, poiIndex = 8},
            {name = "Eyearata", zoneId = 535, poiIndex = 9},
        },
        ["blackreach"] = {
            {name = "Stone Garden", destinationId = 1197, x = 0.27911, y = 0.26311},
            {name = "Nchuthnkarst", zoneId = 1161, poiIndex = 17, x = 0.49411, y = 0.69511},
            {name = "Dusktown", zoneId = 1161, poiIndex = 1, major = true},
            {name = "Greymoor Keep", zoneId = 1161, poiIndex = 2, major = true},
            {name = "The Lightless Hollow", zoneId = 1161, poiIndex = 3},
            {name = "Dark Moon Grotto", zoneId = 1161, poiIndex = 8},
            {name = "Midnight Barrow", zoneId = 1161, poiIndex = 13},
            {name = "The Scraps", zoneId = 1161, poiIndex = 14},
            {name = "Darkrise Overlook", zoneId = 1161, poiIndex = 27},
            {name = "Gloomstalker Village", zoneId = 1161, poiIndex = 28},
        },
        ["blackwood"] = {
            {name = "The Dread Cellar", destinationId = 1268, x = 0.48449, y = 0.10985},
        },
        ["bleakrock"] = {
            {name = "Orkey’s Hollow", zoneId = 280, poiIndex = 1},
            {name = "Skyshroud Barrow", zoneId = 280, poiIndex = 2},
            {name = "Hozzin’s Folly", zoneId = 280, poiIndex = 4},
            {name = "Frostedge Camp", zoneId = 280, poiIndex = 6},
            {name = "Hunter’s Camp", zoneId = 280, poiIndex = 7},
            {name = "Halmaera’s House", zoneId = 280, poiIndex = 8},
            {name = "Companions Point", zoneId = 280, poiIndex = 9},
            {name = "Paddlefloe Fishing Camp", zoneId = 280, poiIndex = 10},
            {name = "Deathclaw’s Lair", zoneId = 280, poiIndex = 11},
        },
        ["clockwork"] = {
            {name = "Asylum Sanctorium", destinationId = 1000, x = 0.35794, y = 0.37734},
            {name = "Halls of Regulation", zoneId = 980, poiIndex = 1},
            {name = "The Shadow Cleft", zoneId = 980, poiIndex = 2},
            {name = "Everwound Wellspring", zoneId = 980, poiIndex = 6},
            {name = "Mnemonic Planisphere", zoneId = 980, poiIndex = 7},
            {name = "Elegiac Replication", zoneId = 980, poiIndex = 9},
            {name = "Insalubrious Effluvium", zoneId = 980, poiIndex = 10},
            {name = "Vale of Tiers", zoneId = 980, poiIndex = 11},
            {name = "Ventral Terminus", zoneId = 980, poiIndex = 12},
            {name = "Mire Mechanica", zoneId = 980, poiIndex = 16},
            {name = "Barilzar’s Eighth Laboratory", zoneId = 980, poiIndex = 21},
        },
        ["coldharbour"] = {
            {name = "Vaults of Madness", destinationId = 11, x = 0.58013, y = 0.4525},
            {name = "Village of the Lost", zoneId = 347, poiIndex = 40, x = 0.71049, y = 0.6041},
            {name = "The Everfull Flagon", zoneId = 347, poiIndex = 1},
            {name = "The Lost Fleet", zoneId = 347, poiIndex = 2},
            {name = "Cliffs of Failure", zoneId = 347, poiIndex = 3},
            {name = "The Moonless Walk", zoneId = 347, poiIndex = 4},
            {name = "Tower of Lies", zoneId = 347, poiIndex = 22},
            {name = "Haj Uxith", zoneId = 347, poiIndex = 23},
            {name = "Court of Contempt", zoneId = 347, poiIndex = 24},
            {name = "The Chasm", zoneId = 347, poiIndex = 25},
            {name = "The Orchard", zoneId = 347, poiIndex = 26},
            {name = "The Black Forge", zoneId = 347, poiIndex = 28},
            {name = "The Vile Laboratory", zoneId = 347, poiIndex = 30},
            {name = "Library of Dusk", zoneId = 347, poiIndex = 31},
            {name = "The Lightless Oubliette", zoneId = 347, poiIndex = 33},
            {name = "The Reaver Citadel", zoneId = 347, poiIndex = 35},
            {name = "The Great Shackle", zoneId = 347, poiIndex = 37},
            {name = "The Endless Stair", zoneId = 347, poiIndex = 38},
            {name = "Cadwell’s Hovel", zoneId = 347, poiIndex = 48},
        },
        ["craglorn"] = {
            {name = "Hel Ra Citadel", destinationId = 636, x = 0.2379, y = 0.65395},
            {name = "Aetherian Archive", destinationId = 638, x = 0.946, y = 0.59},
            {name = "Sanctum Ophidia", destinationId = 639, x = 0.38548, y = 0.22594},
            {name = "Bloodroot Forge", destinationId = 973, x = 0.65153, y = 0.73097},
            {name = "Falkreath Hold", destinationId = 974, x = 0.90065, y = 0.6874},
            {name = "Bangkorai Gate", zoneId = 888, poiIndex = 2},
            {name = "Crossroads Encampment", zoneId = 888, poiIndex = 4},
            {name = "Rahni’Za, School of Warriors", zoneId = 888, poiIndex = 5},
            {name = "The Seeker’s Archive", zoneId = 888, poiIndex = 6},
            {name = "Shada’s Tear", zoneId = 888, poiIndex = 7},
            {name = "Elinhir", zoneId = 888, poiIndex = 8},
            {name = "Spellscar", zoneId = 888, poiIndex = 9},
            {name = "Ruins of Kardala", zoneId = 888, poiIndex = 16},
            {name = "Exarch’s Stronghold", zoneId = 888, poiIndex = 27},
            {name = "Skyreach Pinnacle", zoneId = 888, poiIndex = 34},
            {name = "Skyreach Catacombs", zoneId = 888, poiIndex = 35},
            {name = "Skyreach Hold", zoneId = 888, poiIndex = 36},
            {name = "Thunder Falls Camp", zoneId = 888, poiIndex = 39},
            {name = "Lake of Teeth", zoneId = 888, poiIndex = 41},
            {name = "Ogondar’s Winery", zoneId = 888, poiIndex = 42},
            {name = "Skyreach Overlook", zoneId = 888, poiIndex = 45},
        },
        ["deshaan"] = {
            {name = "Darkshade Caverns", destinationId = 63, x = 0.79219, y = 0.62049},
            {name = "The Cauldron", destinationId = 1229, x = 0.08724, y = 0.5547},
        },
        ["eastmarch"] = {
            {name = "Direfrost Keep", destinationId = 449, x = 0.73659, y = 0.73428},
            {name = "Frostvault", destinationId = 1080, x = 0.21278, y = 0.39941},
        },
        ["elsweyr"] = {
            {name = "Moongrave Fane", destinationId = 1122, x = 0.17347, y = 0.78709},
        },
        ["eyevea"] = {
            {name = "Eyevea Mages Guild", x = 0.46, y = 0.56, major = true},
            {name = "Northeast Portal", x = 0.72, y = 0.21},
            {name = "Eyevea Wayshrine", zoneId = 267, poiIndex = 1},
        },
        ["glenumbra"] = {
            {name = "Bad Man’s Hallows", zoneId = 3, poiIndex = 41, x = 0.1318, y = 0.74051},
            {name = "Spindleclutch", destinationId = 144, x = 0.69669, y = 0.36963},
            {name = "Red Petal Bastion", destinationId = 1267, x = 0.8228, y = 0.20655},
            {name = "Nowhere Vault", zoneId = 3, poiIndex = 76, x = 0.40859, y = 0.69684},
        },
        ["glenumbracamlornkeep"] = {
            {name = "Camlorn", zoneId = 3, poiIndex = 13, x = 0.51, y = 0.31, major = true},
            {name = "Deleyn’s Mill", zoneId = 3, poiIndex = 5, x = 0.48438, y = 0.78906},
            {name = "Beldama Wyrd Tree", zoneId = 3, poiIndex = 14, x = 0.32715, y = 0.48584},
            {name = "Dresan Keep", zoneId = 3, poiIndex = 18, x = 0.4585, y = 0.59326},
            {name = "Westtry", zoneId = 3, poiIndex = 9, x = 0.40723, y = 0.45752},
            {name = "Eagle’s Brook", zoneId = 3, poiIndex = 12, x = 0.40869, y = 0.28857},
            {name = "Cath Bedraud", zoneId = 3, poiIndex = 17, x = 0.66846, y = 0.22119},
            {name = "Dwynnarth Ruins", zoneId = 3, poiIndex = 39, x = 0.73047, y = 0.26807},
            {name = "Hag Fen", zoneId = 3, poiIndex = 2, x = 0.625, y = 0.42676},
            {name = "Balefire Island", zoneId = 3, poiIndex = 52, x = 0.49072, y = 0.22852},
            {name = "Mines of Khuras", zoneId = 3, poiIndex = 22, x = 0.70215, y = 0.49756},
            {name = "Shrieking Scar", zoneId = 3, poiIndex = 7, x = 0.29492, y = 0.56885},
        },
        ["goldcoast"] = {
            {name = "Depths of Malatar", destinationId = 1081, x = 0.23483, y = 0.45072},
        },
        ["grahtwood"] = {
            {name = "Elden Hollow", destinationId = 126, x = 0.53084, y = 0.51481},
            {name = "Lair of Maarselok", destinationId = 1123, x = 0.75918, y = 0.39204},
        },
        ["greenshade"] = {
            {name = "City of Ash", destinationId = 176, x = 0.65923, y = 0.26878},
            {name = "March of Sacrifices", destinationId = 1055, x = 0.22333, y = 0.57538},
        },
        ["hewsbane"] = {
            {name = "Lep Seclusa", destinationId = 1497, x = 0.64132, y = 0.43406},
            {name = "Shark’s Teeth Grotto", zoneId = 816, poiIndex = 1},
            {name = "Bahraha’s Gloom", zoneId = 816, poiIndex = 2},
            {name = "Tava’s Beak", zoneId = 816, poiIndex = 6},
            {name = "Hubalajad’s Reflection", zoneId = 816, poiIndex = 7},
            {name = "Prince Hew’s Shuttered Tomb", zoneId = 816, poiIndex = 8},
            {name = "No Shira Citadel", zoneId = 816, poiIndex = 11},
            {name = "Placations of Zeht", zoneId = 816, poiIndex = 17},
        },
        ["imperialcity"] = {
            {name = "Arboretum", zoneId = 584, poiIndex = 25, x = 0.85, y = 0.77, major = true},
            {name = "Arena District", zoneId = 584, poiIndex = 26, x = 0.85, y = 0.27, major = true},
            {name = "Elven Gardens District", zoneId = 584, poiIndex = 27, x = 0.15, y = 0.27, major = true},
            {name = "Memorial District", zoneId = 584, poiIndex = 28, x = 0.5, y = 0.075, major = true},
            {name = "Nobles District", zoneId = 584, poiIndex = 29, x = 0.15, y = 0.77, major = true},
            {name = "Temple District", zoneId = 584, poiIndex = 30, x = 0.51, y = 0.925, major = true},
            {name = "White-Gold Tower", destinationId = 688, x = 0.5, y = 0.59},
            {name = "Imperial City Prison", destinationId = 678, x = 0.494, y = 0.10289},
            {name = "Arboretum Armory", zoneId = 584, poiIndex = 22},
            {name = "Nobles Armory", zoneId = 584, poiIndex = 23},
            {name = "Memorial Armory", zoneId = 584, poiIndex = 24},
        },
        ["khenarthisroost"] = {
            {name = "Eagle’s Strand", zoneId = 537, poiIndex = 1},
            {name = "Temple of the Mourning Springs", zoneId = 537, poiIndex = 2},
            {name = "Shattered Shoals", zoneId = 537, poiIndex = 3},
            {name = "Hazak’s Hollow", zoneId = 537, poiIndex = 7},
            {name = "Cat’s Eye Quay", zoneId = 537, poiIndex = 8},
            {name = "Windcatcher Plantation", zoneId = 537, poiIndex = 9},
            {name = "Speckled Shell Plantation", zoneId = 537, poiIndex = 10},
            {name = "Laughing Moons Plantation", zoneId = 537, poiIndex = 11},
            {name = "Bolga’s Hunting Camp", zoneId = 537, poiIndex = 12},
            {name = "Temple of the Crescent Moons", zoneId = 537, poiIndex = 13},
            {name = "Temple of Two-Moons Dance", zoneId = 537, poiIndex = 14},
            {name = "Temple of the Dark Moon", zoneId = 537, poiIndex = 15},
        },
        ["malabaltor"] = {
            {name = "Tempest Island", destinationId = 131, x = 0.46131, y = 0.29936},
        },
        ["murkmire"] = {
            {name = "Root-Whisper Village", zoneId = 726, poiIndex = 16, major = true},
            {name = "Alten Meerhleel", zoneId = 726, poiIndex = 4},
            {name = "Tsofeer Cavern", zoneId = 726, poiIndex = 11},
            {name = "Teeth of Sithis", zoneId = 726, poiIndex = 12},
            {name = "The Dominus Fatum", zoneId = 726, poiIndex = 13},
            {name = "Ruined Guardhouse", zoneId = 726, poiIndex = 14},
            {name = "Xinchei-Konu Monument", zoneId = 726, poiIndex = 20},
            {name = "Path of the Lily", zoneId = 726, poiIndex = 22},
        },
        ["reach"] = {
            {name = "Oathsworn Pit", destinationId = 1470, x = 0.43933, y = 0.16599},
        },
        ["reapersmarch"] = {
            {name = "Selene’s Web", destinationId = 31, x = 0.20634, y = 0.82617},
            {name = "Maw of Lorkhaj", destinationId = 725, x = 0.15815, y = 0.74326},
            {name = "Moon Hunter Keep", destinationId = 1052, x = 0.47314, y = 0.03544},
        },
        ["rivenspire"] = {
            {name = "Obsidian Scar", zoneId = 20, poiIndex = 16, x = 0.55733, y = 0.48714},
            {name = "Shipwright’s Regret", destinationId = 1302, x = 0.77759, y = 0.4699},
        },
        ["shadowfen"] = {
            {name = "Arx Corinium", destinationId = 148, x = 0.16541, y = 0.61508},
            {name = "Cradle of Shadows", destinationId = 848, x = 0.28078, y = 0.41457},
            {name = "Ruins of Mazzatun", destinationId = 843, x = 0.21777, y = 0.20124},
        },
        ["stirk"] = {
            {name = "Alliance Summit", x = 0.49, y = 0.51, major = true},
            {name = "Northern Pier", x = 0.61, y = 0.27},
        },
        ["stirk__u47"] = {
            {name = "Stirk Fellowship Camp", x = 0.49, y = 0.52, major = true},
            {name = "Northern Pier", x = 0.61, y = 0.27},
        },
        ["stonefalls"] = {
            {name = "Bal Sunnar", destinationId = 1389, x = 0.81493, y = 0.57418},
        },
        ["stormhaven"] = {
            {name = "Wayrest Sewers", destinationId = 146, x = 0.49688, y = 0.57004},
            {name = "Bonesnap Ruins", zoneId = 19, poiIndex = 21, x = 0.29414, y = 0.45169},
            {name = "Scalecaller Peak", destinationId = 1010, x = 0.67182, y = 0.32258},
        },
        ["strosmkai"] = {
            {name = "Saintsport", zoneId = 534, poiIndex = 1, major = true},
            {name = "Bthzark", zoneId = 534, poiIndex = 2},
            {name = "The Grave", zoneId = 534, poiIndex = 5},
            {name = "Rash Merchant’s Plummet", zoneId = 534, poiIndex = 8},
            {name = "Dogeater Goblin Camp", zoneId = 534, poiIndex = 9},
            {name = "Pillar of the Singing Sun", zoneId = 534, poiIndex = 10},
        },
        ["summerset"] = {
            {name = "Coral Aerie", destinationId = 1301, x = 0.44651, y = 0.08506},
        },
        ["swampisland_ext"] = {
            {name = "Island Ruins", x = 0.28, y = 0.3, major = true},
            {name = "Marsh Causeway", x = 0.57, y = 0.78},
        },
        ["theearthforge"] = {
            {name = "Fighters Guild Forge", x = 0.33, y = 0.34, major = true},
            {name = "Lower Cavern", x = 0.67, y = 0.69},
        },
        ["therift"] = {
            {name = "Blessed Crucible", destinationId = 64, x = 0.89167, y = 0.67661},
            {name = "Scrivener’s Hall", destinationId = 1390, x = 0.51039, y = 0.64728},
        },
        ["u28_blackreach"] = {
            {name = "Sentinel Point", zoneId = 1208, poiIndex = 4, major = true},
            {name = "Nighthollow Keep", zoneId = 1208, poiIndex = 5, major = true},
            {name = "Nchuand-Zel", zoneId = 1208, poiIndex = 1},
            {name = "Library of Arkthzand", zoneId = 1208, poiIndex = 2},
            {name = "Bthar-Zel", zoneId = 1208, poiIndex = 3},
            {name = "Gloomreach", zoneId = 1208, poiIndex = 6},
            {name = "Nalzthdbar Great Lift", zoneId = 1208, poiIndex = 7},
            {name = "Ghostlight Grotto", zoneId = 1208, poiIndex = 12},
            {name = "Mistgloom Thicket", zoneId = 1208, poiIndex = 13},
        },
        ["u32_fargravezone"] = {
            {name = "Fargrave", zoneId = 1283, poiIndex = 5, major = true},
            {name = "Skein Row", zoneId = 1283, poiIndex = 2},
            {name = "The Bathhouse", zoneId = 1283, poiIndex = 3},
            {name = "Forgotten Feretory", zoneId = 1283, poiIndex = 1},
        },
        ["u32deadlandszone"] = {
            {name = "Wretched Spire", zoneId = 1286, poiIndex = 16, major = true},
            {name = "Ardent Hope", zoneId = 1286, poiIndex = 9, major = true},
            {name = "The Blood Pit", zoneId = 1286, poiIndex = 7},
            {name = "Burning Gyre Keep", zoneId = 1286, poiIndex = 8},
            {name = "The Brandfire Reformatory", zoneId = 1286, poiIndex = 11},
            {name = "Destruction’s Solace", zoneId = 1286, poiIndex = 12},
            {name = "Annihilarch’s Summit", zoneId = 1286, poiIndex = 14},
            {name = "False Martyrs’ Folly", zoneId = 1286, poiIndex = 15},
            {name = "Stormwright’s Cleft", zoneId = 1286, poiIndex = 19},
            {name = "The Razorworks", zoneId = 1286, poiIndex = 20},
            {name = "The Tempest Engine", zoneId = 1286, poiIndex = 22},
            {name = "Traitor’s Ascent", zoneId = 1286, poiIndex = 23},
            {name = "Charnel Pulpit", zoneId = 1286, poiIndex = 24},
            {name = "Chantry of the Moon Reiver", zoneId = 1286, poiIndex = 25},
            {name = "Ravaged Crossing", zoneId = 1286, poiIndex = 26},
            {name = "Zynoahz’s Gaol", zoneId = 1286, poiIndex = 27},
            {name = "Jynd’s Foundry", zoneId = 1286, poiIndex = 28},
        },
        ["u34_systreszone"] = {
            {name = "Dreadsail Reef", destinationId = 1344, x = 0.19359, y = 0.40605},
            {name = "Earthen Root Enclave", destinationId = 1360, x = 0.18299, y = 0.84609},
            {name = "Graven Deep", destinationId = 1361, x = 0.67146, y = 0.53292},
            {name = "Spire of the Crimson Coin", zoneId = 1318, poiIndex = 11, x = 0.62638, y = 0.65754},
            {name = "Ghost Haven Bay", zoneId = 1318, poiIndex = 12, x = 0.90052, y = 0.43798},
            {name = "Castle Navire", zoneId = 1318, poiIndex = 2},
            {name = "Steadfast Manor", zoneId = 1318, poiIndex = 3},
            {name = "Garick’s Rest", zoneId = 1318, poiIndex = 5},
            {name = "All Flags Islet", zoneId = 1318, poiIndex = 6},
            {name = "Tor Draioch", zoneId = 1318, poiIndex = 7},
            {name = "Brokerock Mine", zoneId = 1318, poiIndex = 9},
            {name = "Skulltooth Coast", zoneId = 1318, poiIndex = 10},
            {name = "Port Navire", zoneId = 1318, poiIndex = 50},
            {name = "Druid’s Gate", zoneId = 1318, poiIndex = 52},
            {name = "Gonfalon Head Lighthouse", zoneId = 1318, poiIndex = 53},
            {name = "Augury Monoliths", zoneId = 1318, poiIndex = 61},
            {name = "Jheury’s Cove", zoneId = 1318, poiIndex = 63},
            {name = "Dufort Shipyards", zoneId = 1318, poiIndex = 66},
            {name = "Colossus View Lighthouse", zoneId = 1318, poiIndex = 81},
            {name = "Stonelore Falls", zoneId = 1318, poiIndex = 84},
        },
        ["u36_galenisland"] = {
            {name = "Tuinh", zoneId = 1383, poiIndex = 17, major = true},
            {name = "Y’ffre’s Path", zoneId = 1383, poiIndex = 2},
            {name = "Llanshara", zoneId = 1383, poiIndex = 3},
            {name = "Embervine", zoneId = 1383, poiIndex = 4},
            {name = "Fauns’ Thicket", zoneId = 1383, poiIndex = 5},
            {name = "Old Port Mornard", zoneId = 1383, poiIndex = 8},
            {name = "Fort Avrippe", zoneId = 1383, poiIndex = 9},
            {name = "Oaken Forge", zoneId = 1383, poiIndex = 10},
            {name = "Windwrack Fort", zoneId = 1383, poiIndex = 16},
            {name = "Suncleft Grotto", zoneId = 1383, poiIndex = 18},
            {name = "Castle Tonnere", zoneId = 1383, poiIndex = 19},
            {name = "Glimmertarn", zoneId = 1383, poiIndex = 20},
        },
        ["u38_apocrypha"] = {
            {name = "The Underweave", zoneId = 1413, poiIndex = 11, x = 0.40469, y = 0.53045},
            {name = "Rectory Corporea", zoneId = 1413, poiIndex = 3},
            {name = "The Feral Gallery", zoneId = 1413, poiIndex = 4},
            {name = "Cenotaph of the Remnants", zoneId = 1413, poiIndex = 5},
            {name = "The Sidereal Cloisters", zoneId = 1413, poiIndex = 7},
            {name = "The Ravening Morass", zoneId = 1413, poiIndex = 8},
            {name = "Quires Wind", zoneId = 1413, poiIndex = 9},
            {name = "Apogee of the Tormenting Eye", zoneId = 1413, poiIndex = 12},
            {name = "Fathoms Drift", zoneId = 1413, poiIndex = 13},
            {name = "Runemaster’s Acropolis", zoneId = 1413, poiIndex = 16},
            {name = "The Tranquil Catalog", zoneId = 1413, poiIndex = 20},
            {name = "Fractured Monolith", zoneId = 1413, poiIndex = 21},
            {name = "Chthonic Landing", zoneId = 1413, poiIndex = 22},
            {name = "Infinite Archive", zoneId = 1413, poiIndex = 36},
            {name = "Syzygial Rostrum", zoneId = 1413, poiIndex = 37},
            {name = "Altar of the One Who Knows", zoneId = 1413, poiIndex = 39},
        },
        ["u38_telvannipeninsula"] = {
            {name = "Sanity’s Edge", destinationId = 1427, x = 0.39103, y = 0.86368},
            {name = "Gorne", zoneId = 1414, poiIndex = 16, x = 0.74023, y = 0.34891},
            {name = "Alavelis", zoneId = 1414, poiIndex = 14, major = true},
            {name = "Anchre Egg Mine", zoneId = 1414, poiIndex = 1},
            {name = "Kemel-Ze", zoneId = 1414, poiIndex = 4},
            {name = "Sailenmora", zoneId = 1414, poiIndex = 5},
            {name = "Tel Dreloth", zoneId = 1414, poiIndex = 6},
            {name = "Tomb of the Nameless Master", zoneId = 1414, poiIndex = 9},
            {name = "Tel Baro", zoneId = 1414, poiIndex = 10},
            {name = "Tel Rendys", zoneId = 1414, poiIndex = 11},
            {name = "Tel Hlurag Ven", zoneId = 1414, poiIndex = 15},
            {name = "House Dres Encampment", zoneId = 1414, poiIndex = 31},
            {name = "Deshaan Gate", zoneId = 1414, poiIndex = 32},
            {name = "Bal Foyen Passage", zoneId = 1414, poiIndex = 33},
        },
        ["u48_overland"] = {
            {name = "Deetra Grotto", zoneId = 1502, poiIndex = 13, x = 0.50498, y = 0.36899},
            {name = "Ossein Cage", destinationId = 1548, x = 0.39014, y = 0.78422},
            {name = "Naj-Caldeesh", destinationId = 1551, x = 0.41679, y = 0.4828},
            {name = "Black Gem Foundry", destinationId = 1552, x = 0.42576, y = 0.67392},
            {name = "Calindvale Gardens", zoneId = 1502, poiIndex = 28, x = 0.65947, y = 0.59186},
            {name = "Writhing Fortress", zoneId = 1502, poiIndex = 83, x = 0.55655, y = 0.59154},
            {name = "Corelanya Manor", zoneId = 1502, poiIndex = 10},
            {name = "Everlasting Fair", zoneId = 1502, poiIndex = 11},
            {name = "Shrine of Vakkan", zoneId = 1502, poiIndex = 17},
            {name = "Caterwaul Cove", zoneId = 1502, poiIndex = 23},
            {name = "Ashbound Hall", zoneId = 1502, poiIndex = 24},
            {name = "Aldwilne Citadel", zoneId = 1502, poiIndex = 25},
            {name = "Xor-Hist", zoneId = 1502, poiIndex = 27},
            {name = "Sea and Sword Lodge", zoneId = 1502, poiIndex = 30},
            {name = "Gristmung Hold", zoneId = 1502, poiIndex = 33},
            {name = "Xul-Haj", zoneId = 1502, poiIndex = 38},
            {name = "The Gates of Mor Naril", zoneId = 1502, poiIndex = 39},
            {name = "Tide-Born Foundry", zoneId = 1502, poiIndex = 51},
            {name = "Swencoast Cottage", zoneId = 1502, poiIndex = 52},
            {name = "Xi-Tak Ruins", zoneId = 1502, poiIndex = 54},
            {name = "Stone Cove Wayshrine", zoneId = 1502, poiIndex = 71},
            {name = "Leviathan’s End", zoneId = 1502, poiIndex = 77},
            {name = "Xaht Jeel Pier", zoneId = 1502, poiIndex = 79},
        },
        ["vvardenfell"] = {
            {name = "Halls of Fabrication", destinationId = 975, x = 0.76141, y = 0.5501},
            {name = "Nchuleftingth", zoneId = 849, poiIndex = 34, x = 0.73033, y = 0.65722},
            {name = "Forgotten Wastes", zoneId = 849, poiIndex = 35, x = 0.49976, y = 0.28715},
            {name = "Seyda Neen", zoneId = 849, poiIndex = 33, major = true},
            {name = "Khartag Point", zoneId = 849, poiIndex = 2},
            {name = "Ashalmawia", zoneId = 849, poiIndex = 3},
            {name = "Matus-Akin Egg Mine", zoneId = 849, poiIndex = 5},
            {name = "Nchuleft", zoneId = 849, poiIndex = 7},
            {name = "Vassir-Didanat Mine", zoneId = 849, poiIndex = 47},
            {name = "Ald’ruhn", zoneId = 849, poiIndex = 48},
            {name = "Veloth Ancestral Tomb", zoneId = 849, poiIndex = 64},
            {name = "Urshilaku Camp", zoneId = 849, poiIndex = 65},
            {name = "Zainab Camp", zoneId = 849, poiIndex = 66},
            {name = "Erabenimsun Camp", zoneId = 849, poiIndex = 67},
            {name = "Shrine of Azura", zoneId = 849, poiIndex = 78},
            {name = "Holamayan Monastery", zoneId = 849, poiIndex = 79},
            {name = "Ald Sotha", zoneId = 849, poiIndex = 80},
            {name = "Ahemmusa Camp", zoneId = 849, poiIndex = 82},
            {name = "Falensarano Ruins", zoneId = 849, poiIndex = 84},
            {name = "Dreloth Ancestral Tomb", zoneId = 849, poiIndex = 90},
        },
        ["westernskryim"] = {
            {name = "Kyne’s Aegis", destinationId = 1196, x = 0.42467, y = 0.27554},
            {name = "Castle Thorn", destinationId = 1201, x = 0.10991, y = 0.59095},
            {name = "Labyrinthian", zoneId = 1160, poiIndex = 12, x = 0.73857, y = 0.69497},
            {name = "Morthal", zoneId = 1160, poiIndex = 2, major = true},
            {name = "Karthwatch", zoneId = 1160, poiIndex = 3, major = true},
            {name = "Dragon Bridge", zoneId = 1160, poiIndex = 4, major = true},
            {name = "Kilkreath Temple", zoneId = 1160, poiIndex = 5},
            {name = "Mor Khazgur", zoneId = 1160, poiIndex = 6},
            {name = "Frozen Coast", zoneId = 1160, poiIndex = 8},
            {name = "Shadowgreen", zoneId = 1160, poiIndex = 9},
            {name = "Chillwind Depths", zoneId = 1160, poiIndex = 10},
            {name = "Dragonhome", zoneId = 1160, poiIndex = 11},
            {name = "Karthald Great Lift", zoneId = 1160, poiIndex = 13},
            {name = "Hjaalmarch Great Lift", zoneId = 1160, poiIndex = 15},
            {name = "Eastern Great Lift", zoneId = 1160, poiIndex = 16},
            {name = "Coastal Giant Camp", zoneId = 1160, poiIndex = 35},
            {name = "Kilkreath Giant Camp", zoneId = 1160, poiIndex = 37},
            {name = "Lendoran Ruin", zoneId = 1160, poiIndex = 50},
            {name = "Storm-Hawk’s Altar", zoneId = 1160, poiIndex = 51},
            {name = "Sword’s Point Watchtower", zoneId = 1160, poiIndex = 52},
            {name = "Wolf’s Eye Lighthouse", zoneId = 1160, poiIndex = 53},
        },
        ["westwealdoverland"] = {
            {name = "Exiled Redoubt", destinationId = 1496, x = 0.82774, y = 0.46519},
        },
        ["wrothgar"] = {
            {name = "Icereach", destinationId = 1152, x = 0.81502, y = 0.17424},
            {name = "Bedlam Veil", destinationId = 1471, x = 0.11521, y = 0.68468},
        },
    }
    local ASSETS = ADDON .. "/art/labels/"
    local FONT_CHARACTERS = " ¡¢£¤¥¦§¨©ª«¬­®¯°±²³´µ¶·¸¹º»¼½¾¿ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿĀāĂăĄąĆćČčĎďĐđĒēĖėĘęĚěĞğĢģĪīĮįİıĶķĹĺĻļĽľŁłŃńŅņŇňŌōŐőŒœŔŕŖŗŘřŚśŞşŠšŢţŤťŪūŮůŰűŲųŴŵŶŷŸŹźŻżŽžſƒȘșȚțˆˇˉ˘˙˚˛˜˝̦;μẀẁẂẃẄẅỲỳ–—‘’‚“”„†‡•…‰‹›⁄€™⅓⅔⅛⅜⅝⅞∕∙☜☞ﬀﬁﬂﬃﬄﬅ"
    local FONT_REFERENCE_WIDTH = 2048
    local PIN_LAYOUT_WIDTH = 900
    local HIGHLIGHT_PAD = 8
    local labels, settings = {}, nil
    local activeId, activeSheet
    local placements = {}
    local pinPositions = {}
    local layoutReady = false
    local visible = false
    local lastWidth, lastHeight

    local function createControl(kind, level)
        local control = WINDOW_MANAGER:CreateControl(nil, ZO_WorldMapContainer, kind)
        control:SetPixelRoundingEnabled(false)
        control:SetMouseEnabled(false)
        control:SetDrawLayer(DL_BACKGROUND)
        control:SetDrawLevel(level)
        control:SetHidden(true)
        return control
    end

    local function fontFor(text, major)
        for character in text:gmatch("[\194-\244][\128-\191]*") do
            if not FONT_CHARACTERS:find(character, 1, true) then return "$(CHAT_FONT)" end
        end
        return ASSETS .. (major and "InkAndVellum-Regular.slug" or "InkAndVellum-Italic.slug")
    end

    local function readNames()
        local zoneIndices, poiCounts = {}, {}
        for i, placement in ipairs(placements) do
            local major = placement.major
            local name
            if placement.mapId then
                name = GetMapNameById(placement.mapId)
            elseif placement.destinationId then
                -- The entrance POI includes a localized "Trial:" or "Dungeon:".
                name = GetZoneNameById(placement.destinationId)
            elseif placement.poiIndex then
                local zoneId = placement.zoneId
                if not poiCounts[zoneId] then
                    local index = GetZoneIndex(zoneId)
                    zoneIndices[zoneId] = index
                    poiCounts[zoneId] = index and index > 0 and GetNumPOIs(index) or 0
                end
                if placement.poiIndex <= poiCounts[zoneId] then
                    name = GetPOIInfo(zoneIndices[zoneId], placement.poiIndex)
                end
            end
            local text = name and name ~= "" and zo_strformat(SI_WORLD_MAP_LOCATION_NAME, name) or placement.name
            if placement.destinationId then
                -- One entrance serves both I and II. Some clients use a
                -- non-breaking space or attach the digit directly to the name.
                text = text:gsub("\194\160[I1]$", ""):gsub(" [I1]$", ""):gsub("1$", "")
            end
            local entry = labels[i]
            if not entry then
                local ink = createControl(CT_LABEL, 4)
                ink:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
                ink:SetColor(60/255, 39/255, 27/255, 1)
                local patch = createControl(CT_TEXTURE, 3)
                patch:SetTexture(ASSETS .. "label-highlight.dds")
                patch:SetColor(241/255, 225/255, 193/255, 1)
                entry = {ink = ink, patch = patch}
                labels[i] = entry
            end
            local ink = entry.ink
            entry.size = major and 36 or 25
            entry.anchor = placement.bottom and BOTTOM or CENTER
            ink:SetVerticalAlignment(placement.bottom and TEXT_ALIGN_BOTTOM or TEXT_ALIGN_CENTER)
            ink:SetFont(("%s|%d|outline"):format(fontFor(text, major), entry.size))
            ink:SetStyleColor(60/255, 39/255, 27/255, 0.65)
            ink:SetScale(1)
            -- Measure in UI units. Only names with reviewed line breaks
            -- wrap; for those, fit the translation to the available width.
            local wrapWidth = placement.wrap and (FONT_REFERENCE_WIDTH * placement.wrap * 1.1 + 4)
            ink:SetWidth(wrapWidth or FONT_REFERENCE_WIDTH)
            ink:SetHeight(180)
            ink:SetText(text)
            entry.textWidth = ink:GetTextWidth()
            local height = major and 44 or 33
            entry.extraHeight = wrapWidth and math.max(0, ink:GetTextHeight() - entry.size) or 0
            entry.width = wrapWidth or (entry.textWidth + 4)
            ink:SetWidth(entry.width)
            ink:SetHeight(height + entry.extraHeight)
        end
    end

    local function hideLabels()
        if not visible then return end
        for _, entry in ipairs(labels) do
            entry.ink:SetHidden(true)
            entry.patch:SetHidden(true)
        end
        visible = false
    end

    local function resolvePlacements(sheet)
        pinPositions = {}
        if not sheet then return nil end
        local extra = zoneLandmarks[sheet]
        if not extra then return zonePlacements[sheet] end

        local resolved, zonePins = {}, {}
        for _, placement in ipairs(zonePlacements[sheet] or {}) do
            resolved[#resolved + 1] = placement
        end
        for _, landmark in ipairs(extra) do
            if landmark.x then
                resolved[#resolved + 1] = landmark
            else
                local zoneId = landmark.zoneId
                if not zonePins[zoneId] then
                    local pins = {}
                    zonePins[zoneId] = pins
                    local zoneIndex = GetZoneIndex(zoneId)
                    if zoneIndex and zoneIndex > 0 then
                        for index = 1, GetNumPOIs(zoneIndex) do
                            local x, y, _, _, shown = GetPOIMapInfo(zoneIndex, index)
                            if shown and x and y and x > 0 and x < 1 and y > 0 and y < 1 then
                                local pin = {x = x, y = y}
                                pins[index] = pin
                                pinPositions[#pinPositions + 1] = pin
                            end
                        end
                    end
                end
                local pin = zonePins[zoneId][landmark.poiIndex]
                if pin then
                    resolved[#resolved + 1] = {
                        name = landmark.name, zoneId = zoneId, poiIndex = landmark.poiIndex,
                        major = landmark.major, x = pin.x, y = pin.y, besidePin = true,
                    }
                end
            end
        end
        return resolved
    end

    local function clearAnchor(x, y, halfWidth, halfHeight, occupied)
        -- Keep the wash clear of stock pins, the map edge and earlier labels.
        -- Try below the site first, then above and to either side.
        local pinRadius = 16
        local dx, dy = halfWidth + pinRadius + 4, halfHeight + pinRadius + 4
        local candidates = {
            {0, dy}, {0, -dy}, {dx, 0}, {-dx, 0},
            {dx, dy}, {-dx, dy}, {dx, -dy}, {-dx, -dy},
            {0, dy + 20}, {0, -dy - 20},
        }
        for _, offset in ipairs(candidates) do
            local cx = zo_clamp(x + offset[1], halfWidth + 4, PIN_LAYOUT_WIDTH - halfWidth - 4)
            local cy = y + offset[2]
            local clear = cy - halfHeight >= 4 and cy + halfHeight <= PIN_LAYOUT_WIDTH - 4
            for _, pin in ipairs(pinPositions) do
                if clear and math.abs(cx - pin.x * PIN_LAYOUT_WIDTH) < halfWidth + pinRadius
                    and math.abs(cy - pin.y * PIN_LAYOUT_WIDTH) < halfHeight + pinRadius then
                    clear = false
                    break
                end
            end
            for _, label in ipairs(occupied) do
                if clear and math.abs(cx - label.x) < halfWidth + label.halfWidth + 4
                    and math.abs(cy - label.y) < halfHeight + label.halfHeight + 4 then
                    clear = false
                    break
                end
            end
            if clear then return cx, cy end
        end
    end

    local function layoutLabels()
        -- Lay out both tiers on one reference map so zoom and visibility
        -- settings do not move a label relative to the underlying artwork.
        readNames()
        local occupied = {}
        for i, placement in ipairs(placements) do
            local entry = labels[i]
            local major = placement.major
            local scale = math.min(PIN_LAYOUT_WIDTH / FONT_REFERENCE_WIDTH,
                                   PIN_LAYOUT_WIDTH * (major and 0.23 or 0.17) / entry.width)
            local patchWidth = (entry.textWidth + 2 * HIGHLIGHT_PAD) * scale
            local inset = patchWidth / 2 + 4
            local centerX = placement.x * PIN_LAYOUT_WIDTH + (placement.left and entry.textWidth * scale / 2 or 0)
            local x = zo_clamp(centerX, inset, PIN_LAYOUT_WIDTH - inset)
            local y = placement.y * PIN_LAYOUT_WIDTH
            -- Raise the top edge while keeping the same room for descenders.
            local fontHeight = entry.size * scale
            local extraHeight = entry.extraHeight * scale
            local patchHeight = (major and 1.36 or 1.24) * fontHeight + extraHeight
            local raise = placement.bottom and (0.56 * fontHeight + extraHeight / 2) or 0.05 * fontHeight
            local patchY = y - raise
            if placement.besidePin then
                x, patchY = clearAnchor(centerX, y, patchWidth / 2, patchHeight / 2, occupied)
                if x then y = patchY + raise end
            end
            entry.layout = nil
            if x then
                occupied[#occupied + 1] = {
                    x = x, y = patchY, halfWidth = patchWidth / 2, halfHeight = patchHeight / 2,
                }
                entry.layout = {x = x, y = y, patchY = patchY, width = patchWidth, height = patchHeight, scale = scale}
            end
        end
        layoutReady = true
    end

    local function update()
        if ZO_WorldMapContainer:IsHidden() then return end
        local width, height = ZO_WorldMap_GetMapDimensions()
        local show = #placements > 0 and (settings.showMajorLabels or settings.showMinorLabels)
            and GetCurrentMapId() == activeId and width > 0 and height > 0
        if not show then
            hideLabels()
            return
        end
        if visible and width == lastWidth and height == lastHeight then return end
        if not layoutReady then layoutLabels() end
        local scale = width / PIN_LAYOUT_WIDTH
        local verticalScale = height / PIN_LAYOUT_WIDTH
        for i, placement in ipairs(placements) do
            local entry = labels[i]
            local layout = entry.layout
            local key = placement.major and "showMajorLabels" or "showMinorLabels"
            local showLabel = layout and settings[key]
            local ink, patch = entry.ink, entry.patch
            if showLabel then
                local x = layout.x * scale
                ink:SetScale(layout.scale * scale)
                ink:ClearAnchors()
                ink:SetAnchor(entry.anchor, ZO_WorldMapContainer, TOPLEFT, x, layout.y * verticalScale)
                patch:SetDimensions(layout.width * scale, layout.height * scale)
                patch:ClearAnchors()
                patch:SetAnchor(CENTER, ZO_WorldMapContainer, TOPLEFT, x, layout.patchY * verticalScale)
            end
            ink:SetHidden(not showLabel)
            patch:SetHidden(not showLabel)
        end
        visible = true
        lastWidth, lastHeight = width, height
    end

    local function refreshLabels()
        lastWidth = nil
        update()
    end

    local function refreshNames()
        hideLabels()
        layoutReady = false
        if ZO_WorldMapContainer:IsHidden() then return end
        placements = resolvePlacements(activeSheet) or {}
        update()
    end

    local function activate(id, sheet)
        if sheet and not (zonePlacements[sheet] or zoneLandmarks[sheet]) then sheet = nil end
        if activeSheet ~= sheet or activeId ~= id then
            activeId, activeSheet = id, sheet
            refreshNames()
        else
            update()
        end
    end

    local function labelOption(name, key)
        return {
            type = "checkbox",
            name = name,
            default = true,
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                settings[key] = value
                refreshLabels()
            end,
        }
    end

    local function registerSettings()
        local panelName = "LFZoneMapsInkAndVellumSettings"
        LibAddonMenu2:RegisterAddonPanel(panelName, {
            type = "panel",
            name = "Ink and Vellum Zone Maps",
            author = "flyingparchment",
            registerForDefaults = true,
            registerForRefresh = true,
        })
        LibAddonMenu2:RegisterOptionControls(panelName, {
            labelOption("Show major labels", "showMajorLabels"),
            labelOption("Show minor labels", "showMinorLabels"),
        })
    end

    function initializeLabels()
        settings = ZO_SavedVars:NewAccountWide("LFZoneMapsInkAndVellumLabels", 1, nil, {})
        for _, key in ipairs({"showMajorLabels", "showMinorLabels"}) do
            if settings[key] == nil then
                -- Only a missing tier inherits the old combined switch.
                settings[key] = settings.showLabels ~= false
            elseif type(settings[key]) ~= "boolean" then
                settings[key] = true
            end
        end
        settings.showLabels = nil
        registerSettings()
        EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_POIS_INITIALIZED, refreshNames)
        ZO_PostHookHandler(ZO_WorldMapContainer, "OnEffectivelyShown", refreshNames)
        SecurePostHook(ZO_WorldMapTiles_Manager, "LayoutTiles", update)
        return activate
    end
end
