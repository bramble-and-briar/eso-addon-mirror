-- PlayerMascotHealth2 v2.0.11 - GUEST characters (one definition per guest, files in guests/<id>/)
-- The settings show guests in their own "Guest" dropdown. The guest's name is the `name` below (it cannot be changed in the game). Rules (see GUEST_ID_LEDGER.md, not shipped):
--   * id = guest_NNN (digits), lower case. It is the key of the guest's saved settings: NEVER change it and NEVER reuse it for another person.
--   * "guest = true" is what puts a character into the Guest dropdown; the id must start with guest_ or the definition is refused.
--   * sortKey "50-NNN"; the file names below are the same as in packs/ (sheet = 1024x512 DDS, 4x2 cells of 256x256, 8 FPS).
-- No events, no timers, no API calls: it only appends definitions to PMH2_PackQueue, which PlayerMascotHealth2.lua reads once after login.
-- This build contains three guests: guest_001, guest_002 and guest_003.

PMH2_PackQueue = PMH2_PackQueue or {}

-- guest_001: "カフカ" (name = the display name shown in the Guest dropdown; set it when the pack is made)
table.insert(PMH2_PackQueue, {
    format = 1,
    guest = true,
    id = "guest_001",
    name = "カフカ",
    sortKey = "50-001",
    dir = "PlayerMascotHealth2/guests/guest_001/",
    states = {
        NORMAL   = { sheet = "NORMAL_SHEET.dds",   still = "NORMAL.png",   contentBottom = 255 / 256 },
        CAUTION  = { sheet = "CAUTION_SHEET.dds",  still = "CAUTION.png",  contentBottom = 255 / 256 },
        DANGER   = { sheet = "DANGER_SHEET.dds",   still = "DANGER.png",   contentBottom = 255 / 256 },
        CRITICAL = { sheet = "CRITICAL_SHEET.dds", still = "CRITICAL.png", contentBottom = 255 / 256 },
        ZERO     = { sheet = "ZERO_SHEET.dds",     still = "ZERO.png",     contentBottom = 253 / 256 },
    },
})

-- guest_002: "しえるたんたん" (name = the display name shown in the Guest dropdown; set it when the pack is made)
table.insert(PMH2_PackQueue, {
    format = 1,
    guest = true,
    id = "guest_002",
    name = "しえるたんたん",
    sortKey = "50-002",
    dir = "PlayerMascotHealth2/guests/guest_002/",
    states = {
        NORMAL   = { sheet = "NORMAL_SHEET.dds",   still = "NORMAL.png",   contentBottom = 251 / 256 },
        CAUTION  = { sheet = "CAUTION_SHEET.dds",  still = "CAUTION.png",  contentBottom = 251 / 256 },
        DANGER   = { sheet = "DANGER_SHEET.dds",   still = "DANGER.png",   contentBottom = 251 / 256 },
        CRITICAL = { sheet = "CRITICAL_SHEET.dds", still = "CRITICAL.png", contentBottom = 254 / 256 },
        ZERO     = { sheet = "ZERO_SHEET.dds",     still = "ZERO.png",     contentBottom = 252 / 256 },
    },
})

-- guest_003: "しえるたんたん2" (name = the display name shown in the Guest dropdown; set it when the pack is made)
table.insert(PMH2_PackQueue, {
    format = 1,
    guest = true,
    id = "guest_003",
    name = "しえるたんたん2",
    sortKey = "50-003",
    dir = "PlayerMascotHealth2/guests/guest_003/",
    states = {
        NORMAL   = { sheet = "NORMAL_SHEET.dds",   still = "NORMAL.png",   contentBottom = 235 / 256 },
        CAUTION  = { sheet = "CAUTION_SHEET.dds",  still = "CAUTION.png",  contentBottom = 230 / 256 },
        DANGER   = { sheet = "DANGER_SHEET.dds",   still = "DANGER.png",   contentBottom = 235 / 256 },
        CRITICAL = { sheet = "CRITICAL_SHEET.dds", still = "CRITICAL.png", contentBottom = 228 / 256 },
        ZERO     = { sheet = "ZERO_SHEET.dds",     still = "ZERO.png",     contentBottom = 249 / 256 },
    },
})
