-- shared
-- The skill lines on the board, grouped.
-- name: the line's name as the game shows it (English client). max: its top rank.
-- (Scribing is not here: it has no skill line. It is learned like recipes, so the board counts it.)
-- short: column title on the board. keepPeak: the game hides the line when you are cured,
-- so the board keeps the highest rank it has ever seen instead of dropping to nothing.
local CT = FurysCharacterTracker

CT.GROUPS = {
    { id = "weapons", title = GetString(SI_FURYSCHARACTERTRACKER_WEAPONS), lines = {
        { name = "Two Handed",          short = GetString(SI_FURYSCHARACTERTRACKER_N2H),      max = 50 },
        { name = "One Hand and Shield", short = GetString(SI_FURYSCHARACTERTRACKER_N1H_S),    max = 50 },
        { name = "Dual Wield",          short = GetString(SI_FURYSCHARACTERTRACKER_DW),      max = 50 },
        { name = "Bow",                 short = GetString(SI_FURYSCHARACTERTRACKER_BOW),     max = 50 },
        { name = "Destruction Staff",   short = GetString(SI_FURYSCHARACTERTRACKER_DESTRO),  max = 50 },
        { name = "Restoration Staff",   short = GetString(SI_FURYSCHARACTERTRACKER_RESTO),   max = 50 },
    } },
    { id = "armor", title = GetString(SI_LIBFURY_W_ARMOR), lines = {
        { name = "Light Armor",  short = GetString(SI_LIBFURY_W_LIGHT),  max = 50 },
        { name = "Medium Armor", short = GetString(SI_FURYSCHARACTERTRACKER_MEDIUM), max = 50 },
        { name = "Heavy Armor",  short = GetString(SI_LIBFURY_W_HEAVY),  max = 50 },
    } },
    { id = "guilds", title = GetString(SI_FURYSCHARACTERTRACKER_GUILDS_AVA), short = GetString(SI_FURYSCHARACTERTRACKER_GUILDS), lines = {
        { name = "Dark Brotherhood", short = GetString(SI_FURYSCHARACTERTRACKER_DARK_BRO),  max = 12 },
        { name = "Fighters Guild",   short = GetString(SI_FURYSCHARACTERTRACKER_FIGHTERS),  max = 10 },
        { name = "Mages Guild",      short = GetString(SI_FURYSCHARACTERTRACKER_MAGES),     max = 10 },
        { name = "Psijic Order",     short = GetString(SI_FURYSCHARACTERTRACKER_PSIJIC),    max = 10 },
        { name = "Thieves Guild",    short = GetString(SI_FURYSCHARACTERTRACKER_THIEVES),   max = 12 },
        { name = "Undaunted",        short = GetString(SI_FURYSCHARACTERTRACKER_UNDAUNTED), max = 10 },
        { name = "Assault",          short = GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_WAR), max = 10 },  -- Support ranks with it
    } },
    { id = "world", title = GetString(SI_FURYSCHARACTERTRACKER_WORLD), lines = {
        { name = "Excavation",  short = GetString(SI_FURYSCHARACTERTRACKER_ANTIQUITIES), max = 10 },  -- Scrying ranks with it
        { name = "Soul Magic",  short = GetString(SI_FURYSCHARACTERTRACKER_SOUL_MAGIC),  max = 6 },
        { name = "Legerdemain", short = GetString(SI_FURYSCHARACTERTRACKER_LEGERDEMAIN), max = 20 },
        { name = "Vampire",     short = GetString(SI_LIBFURY_W_VAMPIRE),     max = 10, keepPeak = true },
        { name = "Werewolf",    short = GetString(SI_FURYSCHARACTERTRACKER_WEREWOLF),    max = 10, keepPeak = true },
    } },
    { id = "crafting", title = GetString(SI_FURYSCHARACTERTRACKER_CRAFTING), lines = {
        { name = "Blacksmithing",    short = GetString(SI_FURYSCHARACTERTRACKER_SMITH),   max = 50 },
        { name = "Clothing",         short = GetString(SI_FURYSCHARACTERTRACKER_CLOTH),   max = 50 },
        { name = "Woodworking",      short = GetString(SI_FURYSCHARACTERTRACKER_WOOD),    max = 50 },
        { name = "Jewelry Crafting", short = GetString(SI_FURYSCHARACTERTRACKER_JEWELRY), max = 50 },
        { name = "Alchemy",          short = GetString(SI_FURYSCHARACTERTRACKER_ALCHEMY), max = 50 },
        { name = "Enchanting",       short = GetString(SI_FURYSCHARACTERTRACKER_ENCHANT), max = 50 },
        { name = "Provisioning",     short = GetString(SI_FURYSCHARACTERTRACKER_PROVIS),  max = 50 },
    } },
}

CT.RESEARCH_TOTAL = 324   -- 9 traits on each of 36 items (smithing, clothing, woodworking, jewelry)
CT.CP_MAX = 3600         -- Champion Point cap; change it here if ZOS raises it
CT.RIDING_MAX = 180       -- speed, stamina and capacity, 60 each
CT.SKILL_POINTS_MAX = 586 -- most a character can earn as of Update 50 (Nov 2026); change it if ZOS adds more
CT.COMPANION_TOTAL = 8    -- used until the game has told us how many companions exist
CT.COMPANION_LEVEL_MAX = 20  -- top level of a companion
CT.SCRIPTS_TOTAL = 79     -- scribing grimoires + scripts, until the game has told us how many exist
CT.CLASS_LINE_MAX = 50    -- top rank of a class skill line
CT.AVA_RANK_MAX = 50      -- Alliance War rank; each rank gives one skill point

-- Language-neutral IDs, so the addon works on every client language. Taken with /fct ids on an
-- English client: [skillLineId] = English line name, [questId] = companion short name.
-- Anything missing here falls back to matching the English name.
CT.SKILL_LINE_IDS = {
    [24] = "Light Armor", [25] = "Medium Armor", [26] = "Heavy Armor",
    [29] = "One Hand and Shield", [30] = "Two Handed", [31] = "Dual Wield", [32] = "Bow",
    [33] = "Destruction Staff", [34] = "Restoration Staff",
    [44] = "Mages Guild", [45] = "Fighters Guild", [48] = "Assault", [55] = "Undaunted",
    [117] = "Thieves Guild", [118] = "Dark Brotherhood", [130] = "Psijic Order",
    [50] = "Werewolf", [51] = "Vampire", [72] = "Soul Magic", [111] = "Legerdemain", [157] = "Excavation",
    [76] = "Provisioning", [77] = "Alchemy", [78] = "Enchanting", [79] = "Blacksmithing",
    [80] = "Woodworking", [81] = "Clothing", [141] = "Jewelry Crafting",
}
CT.INTRO_QUEST_IDS = {
    [6626] = "Bastian", [6648] = "Mirri", [6760] = "Isobel", [6771] = "Ember",
    [7017] = "Sharp", [7021] = "Azandar", [7186] = "Tanlorin", [7194] = "Zerith",
}

-- Lines by name, for the scanner and the board.
CT.LINE_BY_NAME = {}
for _, group in ipairs(CT.GROUPS) do
    for _, line in ipairs(group.lines) do
        line.group = group.id
        CT.LINE_BY_NAME[line.name] = line
    end
end
