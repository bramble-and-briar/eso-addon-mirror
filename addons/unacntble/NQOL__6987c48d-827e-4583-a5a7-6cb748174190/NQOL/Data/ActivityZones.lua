-- Zone IDs used by guild chat silencing and trial timing.
-- See the NProgress dungeon and trial catalogues when adding new activities.
NQOL = NQOL or {}
NQOL.Data = NQOL.Data or {}

NQOL.Data.ActivityZones = {
    dungeons = {
        [11] = true, [22] = true, [31] = true, [38] = true, [63] = true,
        [64] = true, [126] = true, [130] = true, [131] = true, [144] = true,
        [146] = true, [148] = true, [176] = true, [283] = true, [380] = true,
        [449] = true, [678] = true, [681] = true, [688] = true, [843] = true,
        [848] = true, [930] = true, [931] = true, [932] = true, [933] = true,
        [934] = true, [935] = true, [936] = true, [973] = true, [974] = true,
        [1009] = true, [1010] = true, [1052] = true, [1055] = true, [1080] = true,
        [1081] = true, [1122] = true, [1123] = true, [1152] = true, [1153] = true,
        [1197] = true, [1201] = true, [1228] = true, [1229] = true, [1267] = true,
        [1268] = true, [1301] = true, [1302] = true, [1360] = true, [1361] = true,
        [1389] = true, [1390] = true, [1470] = true, [1471] = true, [1496] = true,
        [1497] = true, [1551] = true, [1552] = true,
    },
    trials = {
        [636] = true, [638] = true, [639] = true, [725] = true, [975] = true,
        [1000] = true, [1051] = true, [1121] = true, [1196] = true, [1263] = true,
        [1344] = true, [1427] = true, [1478] = true, [1548] = true,
    },
}
