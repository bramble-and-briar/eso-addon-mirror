-- English names for clients in other languages.
RaidTools.Cyro = {}

-- keeps and outposts by keepId
RaidTools.Cyro.EN = {
    [3] = "Fort Warden", [4] = "Fort Rayles", [5] = "Fort Glademist", [6] = "Fort Ash",
    [7] = "Fort Aleswell", [8] = "Fort Dragonclaw", [9] = "Chalman Keep", [10] = "Arrius Keep",
    [11] = "Kingscrest Keep", [12] = "Farragut Keep", [13] = "Blue Road Keep", [14] = "Drakelowe Keep",
    [15] = "Castle Alessia", [16] = "Castle Faregyl", [17] = "Castle Roebeck", [18] = "Castle Brindle",
    [19] = "Castle Black Boot", [20] = "Castle Bloodmayne",
    [132] = "Nikel Outpost", [133] = "Sejanus Outpost", [134] = "Bleaker's Outpost",
}

-- resourceId -> keepId where the id is known; the others are found by the nearest keep on the map
RaidTools.Cyro.PARENT = {}
for first, keep in pairs({
    [22] = 20, [34] = 19, [37] = 12, [40] = 3, [43] = 16, [46] = 10, [49] = 5, [52] = 11,
    [55] = 4, [61] = 6, [64] = 7, [67] = 8, [70] = 9, [73] = 13, [76] = 14,
}) do
    for i = 0, 2 do RaidTools.Cyro.PARENT[first + i] = keep end
end

-- objects recognised by a part of their client name (first letters are left out to ignore case)
RaidTools.Cyro.MATCH = {
    outpost = {
        { "Carmala Outpost", "армал", "armal" }, { "Harlun's Outpost", "арлун", "arlun" },
    },
    town = {
        { "Vlastarus", "ластар", "lastar" }, { "Cropsford", "ропс", "рапс", "rops" },
        { "Bruma", "рума", "ruma" },
    },
    temple = {
        { "Temple of Alma Ruma", "лма", "lma " }, { "Temple of Altadoon", "тадун", "tadoon" },
        { "Temple of Mnem", "нем", "mnem" }, { "Temple of Ni-Mohk", "и-мо", "имох", "i-mohk" },
        { "Temple of Chim", "Чим", "Хим", "chim" }, { "Temple of Ghartok", "арток", "артак", "hartok" },
    },
}
