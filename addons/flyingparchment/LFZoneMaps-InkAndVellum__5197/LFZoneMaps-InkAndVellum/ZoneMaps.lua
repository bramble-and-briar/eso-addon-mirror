-- SPDX-License-Identifier: 0BSD
-- SPDX-FileCopyrightText: 2026 flyingparchment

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

local function apply(manager)
    local id = GetCurrentMapId()
    local map = maps[id]
    if not map then return end
    local columns, rows = GetMapNumTilesForMapId(id)
    if columns ~= map.grid or rows ~= map.grid then return end
    local count = columns * rows
    for i = 1, count do
        local path = GetMapTileTextureForMapId(id, i)
        if not path or path:lower():gsub("^/", "") ~= ("art/maps/%s_%d.dds"):format(map.stock, i-1) then
            return
        end
    end
    for i = 1, count do
        manager:GetActiveObject(i):SetTexture(("/%s/art/%s_%d.dds"):format(ADDON, map.name, i-1))
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    SecurePostHook(ZO_WorldMapTiles_Manager, "UpdateTextures", apply)
    if WORLD_MAP_TILES_MANAGER and maps[GetCurrentMapId()] then
        WORLD_MAP_TILES_MANAGER:UpdateTextures()
    end
end)
