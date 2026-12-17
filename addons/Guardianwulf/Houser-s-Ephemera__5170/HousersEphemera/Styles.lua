-- Houser's Ephemera: the choices a writer picks from in the page editor.
-- A saved paper only stores the KEYS of its choices (plus title and text), so it stays small
-- and can be shared as a short code. HE.Compose turns those keys into everything the reader needs.
local HE = HousersEphemera

-- Paper styles. Our own pages carry their text box (measured on each picture) and a matching ink.
HE.PAPERS = {
    { key = "book",       label = "Bound book",              medium = 1 },
    { key = "journal",    label = "Old journal",             medium = 2 },
    { key = "scrap",      label = "Scrap of paper",          medium = 4 },
    { key = "elven",      label = "Elven page",              medium = 6 },
    { key = "darkbook",   label = "Darkened book",           medium = 1, tint = { 0.15, 0.12, 0.12, 1 }, ink = { 0.8, 0.1, 0.1, 1 } },
    { key = "folded",     label = "Folded letter",           medium = 5, page = "page_folded.dds" },
    { key = "folded2",    label = "Pocket note",             medium = 5, page = "page_folded2.dds" },
    { key = "sealed",     label = "Letter, wax sealed",      medium = 5, page = "page_folded_sealed.dds", textTop = -195 },
    { key = "blacksealed",label = "Letter, black seal",      medium = 5, page = "page_folded_sealed_black.dds", textTop = -195 },
    { key = "handletter", label = "Letter, Black Hand",      medium = 5, page = "page_folded_blackhand.dds", textTop = -330 },
    { key = "rolled",     label = "Rolled parchment",        medium = 5, page = "page_rolled.dds" },
    { key = "rolled2",    label = "Rolled parchment, worn",  medium = 5, page = "page_rolled2.dds" },
    { key = "scroll",     label = "Scroll",                  medium = 5, page = "page_scroll.dds", textLeft = -235, textRight = 235, textTop = -360 },
    { key = "scroll2",    label = "Scroll, ribboned",        medium = 5, page = "page_scroll2.dds", textLeft = -235, textRight = 235, textTop = -360 },
    { key = "crumbling",  label = "Crumbling fragment",      medium = 5, page = "page_crumbling.dds" },
    { key = "hide",       label = "Stretched hide",          medium = 5, page = "page_hide.dds", softBurn = true, textLeft = -185, textRight = 185, textTop = -320, textBottom = 320, ink = { 0.22, 0.12, 0.06, 1 } },
    { key = "logbook",    label = "Ship's logbook, torn-out page", medium = 5, page = "page_logbook.dds", textLeft = -165, textRight = 225, textTop = -362 },   -- start under the printed column headings (Dec 8). The heading reads backwards ON PURPOSE: it's the back of a page ripped out of a book, the printing showing through (user, Dec 14 2026: keep it)
    { key = "ledger",     label = "Ledger (title = whose account)", fit = true, medium = 5, page = "page_ledger.dds", textLeft = -262, textRight = 112, textTop = -344, textBottom = 398, ink = { 0.18, 0.20, 0.16, 1 }, titleInk = { 0.20, 0.18, 0.30, 1 },
      titleBox = { left = -150, right = 270, top = -440, bottom = -398 } },   -- 1.3.0, user Dec 14 2026: "an actual ledger page for our banker friend"; the title is written on the Account of line
    { key = "captainslog",label = "Ship's log (captain's logbook)", fit = true, medium = 5, page = "page_captainslog.dds", textLeft = -185, textRight = 255, textTop = -326, textBottom = 420, ink = { 0.22, 0.15, 0.09, 1 } },   -- 1.3.0, user Dec 14 2026: "a proper ship's log"
    { key = "brass",      label = "Brass plate",             medium = 5, page = "page_brass.dds", textTop = -288,
      titleBox = { left = -158, right = 158, top = -436, bottom = -318 } },   -- title between the gears, above the rule (Dec 8)
    { key = "scouting",   label = "Scouting report",         medium = 5, page = "page_scouting.dds", textLeft = -220, textRight = 220, textTop = -335, textBottom = 290, ink = { 0.19, 0.14, 0.09, 1 } },
    { key = "communique", label = "Guild communiqu\195\169",       medium = 5, page = "page_communique.dds", textLeft = -205, textRight = 205, textTop = -305, textBottom = 330, ink = { 0.17, 0.13, 0.20, 1 } },
    { key = "bounty",     label = "Bounty notice",           medium = 5, page = "page_bounty.dds", textLeft = -235, textRight = 235, textTop = -255, textBottom = 370, ink = { 0.20, 0.12, 0.07, 1  },
      spots = { tr = { x = 125, y = -345 } } },
    { key = "wanted",     label = "Wanted, Black Hand (a few words)", medium = 5, page = "page_wanted.dds", noSpot = true, textLeft = -285, textRight = -40, textTop = 215, ink = { 0.42, 0.03, 0.03, 1 } },
    -- Apocrypha pages: the writing stops above the tentacle / dark ooze, and no stains on the art (Dec 8 2026)
    { key = "mora",       label = "Apocrypha page",          medium = 5, page = "page_mora.dds", noSpot = true, textTop = -370, textBottom = 0, ink = { 0.08, 0.16, 0.11, 1 } },
    { key = "mora2",      label = "Apocrypha page, inked",   medium = 5, page = "page_mora2.dds", noSpot = true, textTop = -370, textBottom = 60, ink = { 0.08, 0.16, 0.11, 1 } },
    { key = "doodle",     label = "Doodled notes",           medium = 5, page = "page_doodle.dds", textLeft = -165, textRight = 170, textTop = -310, ink = { 0.16, 0.13, 0.12, 1 } },
    { key = "likeme",     label = "School note",             medium = 5, page = "page_likeme.dds", textLeft = -160, textRight = 230, textTop = -230, ink = { 0.27, 0.27, 0.31, 1 } },
    { key = "likeme2",    label = "School note, reply",      medium = 5, page = "page_likeme2.dds", textLeft = -160, textRight = 230, textTop = -230, ink = { 0.27, 0.27, 0.31, 1 } },
    { key = "frost",      label = "Frosted page",            medium = 5, page = "page_frost.dds", textLeft = -175, textRight = 165, textTop = -330, ink = { 0.12, 0.18, 0.28, 1 } },
    -- festivals of light from many traditions (Dec 8 2026, user: "All inclusive!")
    { key = "hanukkah",   label = "Festival of Lights (Hanukkah)", medium = 5, page = "page_hanukkah.dds", textLeft = -195, textRight = 195, textTop = -245, textBottom = 350, ink = { 0.10, 0.18, 0.42, 1 } },
    { key = "diwali",     label = "Diwali card",             medium = 5, page = "page_diwali.dds", textLeft = -200, textRight = 200, textTop = -320, textBottom = 330, ink = { 0.42, 0.07, 0.16, 1 }, titleInk = { 0.80, 0.18, 0.42, 1 } },
    { key = "kwanzaa",    label = "Kwanzaa card",            medium = 5, page = "page_kwanzaa.dds", textLeft = -195, textRight = 195, textTop = -250, textBottom = 360, ink = { 0.20, 0.12, 0.07, 1 }, titleInk = { 0.62, 0.10, 0.10, 1 } },
    { key = "lunar",      label = "Lunar New Year card",     medium = 5, page = "page_lunar.dds", textLeft = -195, textRight = 195, textTop = -300, textBottom = 390, ink = { 0.42, 0.06, 0.06, 1 }, titleInk = { 0.72, 0.48, 0.08, 1 } },
    { key = "dragonguard", label = "Dragonguard banner",    medium = 5, page = "page_dragonguard.dds", textLeft = -200, textRight = 200, textTop = -165, textBottom = 315, ink = { 0.84, 0.68, 0.33, 1 } },   -- our own drawing (Dec 8 2026)
    { key = "summerset",  label = "Summerset gryphon paper", medium = 5, page = "page_summerset.dds", textLeft = -205, textRight = 205, textTop = -230, textBottom = 405, ink = { 0.30, 0.22, 0.10, 1 }, titleInk = { 0.62, 0.44, 0.12, 1 } },   -- our own drawing (Dec 8 2026)
    { key = "holly",      label = "Holly card",              medium = 5, page = "page_holly.dds", textLeft = -185, textRight = 185, textTop = -330, ink = { 0.22, 0.10, 0.08, 1 } },
    -- a blank wish list for your own list (user, Dec 8 2026): the same ruled paper and tree, no printed items
    { key = "wishlist2",  label = "Wish list, blank",        medium = 5, page = "page_wishlist_blank.dds", textLeft = -195, textRight = 215, textTop = -390, textBottom = 225, ink = { 0.27, 0.27, 0.31, 1 }, titleInk = { 0.78, 0.12, 0.14, 1 } },
    { key = "wishlist",   label = "Wish list",               medium = 5, page = "page_wishlist.dds", textLeft = -190, textRight = 220, textTop = 170, ink = { 0.27, 0.27, 0.31, 1 } },
    { key = "gifttag",    label = "Gift tag",                medium = 5, page = "page_gifttag.dds", textLeft = -185, textRight = 185, textTop = -70, ink = { 0.25, 0.15, 0.08, 1 } },
    { key = "recipe",     label = "Recipe card",             medium = 5, page = "page_recipe.dds", textTop = -350, ink = { 0.20, 0.14, 0.12, 1 } },
    { key = "candystripe",label = "Candy-stripe card",       medium = 5, page = "page_candystripe.dds", textLeft = -190, textRight = 190, textTop = -380, ink = { 0.35, 0.06, 0.08, 1 } },
    { key = "will",       label = "Last will",               medium = 5, page = "page_will.dds", textLeft = -200, textRight = 180, textTop = -225, ink = { 0.20, 0.12, 0.06, 1 } },
    { key = "warning",    label = "Warning notice",          medium = 5, page = "page_warning.dds", textLeft = -195, textRight = 195, textTop = -290, ink = { 0.16, 0.12, 0.09, 1 } },
    { key = "lost",       label = "Lost notice",             medium = 5, page = "page_lost.dds", textLeft = -210, textRight = 200, textTop = -85, textBottom = 315, ink = { 0.16, 0.13, 0.10, 1 } },
    { key = "found",      label = "Found notice",            medium = 5, page = "page_found.dds", textLeft = -210, textRight = 200, textTop = -85, textBottom = 315, ink = { 0.16, 0.13, 0.10, 1 } },
    { key = "helpwanted", label = "Help wanted",             medium = 5, page = "page_helpwanted.dds", textLeft = -210, textRight = 200, textTop = -85, textBottom = 315, ink = { 0.16, 0.13, 0.10, 1 } },
    { key = "forsale",    label = "For sale",                medium = 5, page = "page_forsale.dds", textLeft = -210, textRight = 200, textTop = -85, textBottom = 315, ink = { 0.16, 0.13, 0.10, 1 } },
    { key = "menu",       label = "Menu",                    medium = 5, page = "page_menu.dds", textLeft = -190, textRight = 190, textTop = -250, ink = { 0.24, 0.14, 0.08, 1 } },
    { key = "fancymenu",  label = "Menu, fine dining",       medium = 5, page = "page_menu_fancy.dds", textLeft = -190, textRight = 190, textTop = -280, ink = { 0.28, 0.22, 0.12, 1 } },
    { key = "shoddymenu", label = "Menu, tavern",            medium = 5, page = "page_menu_shoddy.dds", textLeft = -200, textRight = 190, textTop = -330, ink = { 0.16, 0.13, 0.12, 1 } },
    { key = "chalkboard", label = "Chalkboard",              medium = 5, page = "page_chalkboard.dds", textLeft = -185, textRight = 195, textTop = -300, ink = { 0.93, 0.93, 0.89, 1 } },
    { key = "pricelist",  label = "Price list",              medium = 5, page = "page_pricelist.dds", textLeft = -205, textRight = 210, textTop = -255, ink = { 0.12, 0.08, 0.06, 1 } },
    { key = "heists",     label = "Thieves' job board",      medium = 5, page = "page_heists.dds", textLeft = -205, textRight = 210, textTop = -255, ink = { 0.10, 0.11, 0.13, 1 } },
    { key = "thieves",    label = "Thieves' ledger",         medium = 5, page = "page_thieves_blank.dds", textLeft = -205, textRight = 210, textTop = -400, ink = { 0.10, 0.11, 0.13, 1 } },
    { key = "illumblue", label = "Illuminated page, blue", fit = true, medium = 5, page = "page_illuminated.dds", textLeft = -200, textRight = 200, textTop = -380, textBottom = 380, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.16, 0.24, 0.60 } },
    { key = "illumred", label = "Illuminated page, red", fit = true, medium = 5, page = "page_illuminated.dds", textLeft = -200, textRight = 200, textTop = -380, textBottom = 380, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.60, 0.10, 0.14 } },
    { key = "illumgreen", label = "Illuminated page, green", fit = true, medium = 5, page = "page_illuminated.dds", textLeft = -200, textRight = 200, textTop = -380, textBottom = 380, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.12, 0.40, 0.20 } },
    { key = "illumpurple", label = "Illuminated page, purple", fit = true, medium = 5, page = "page_illuminated.dds", textLeft = -200, textRight = 200, textTop = -380, textBottom = 380, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.36, 0.16, 0.52 } },
    { key = "illumblack", label = "Illuminated page, black", fit = true, medium = 5, page = "page_illuminated.dds", textLeft = -200, textRight = 200, textTop = -380, textBottom = 380, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.10, 0.09, 0.11 } },
    { key = "illumbandblue", label = "Illuminated page, banded, blue", fit = true, medium = 5, page = "page_illuminated_banded.dds", textLeft = -220, textRight = 220, textTop = -400, textBottom = 400, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.16, 0.24, 0.60 } },
    { key = "illumbandred", label = "Illuminated page, banded, red", fit = true, medium = 5, page = "page_illuminated_banded.dds", textLeft = -220, textRight = 220, textTop = -400, textBottom = 400, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.60, 0.10, 0.14 } },
    { key = "illumflowerblue", label = "Illuminated page, floral, blue", fit = true, medium = 5, page = "page_illuminated_floral.dds", textLeft = -215, textRight = 215, textTop = -410, textBottom = 410, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.16, 0.24, 0.60 } },
    { key = "illumflowerred", label = "Illuminated page, floral, red", fit = true, medium = 5, page = "page_illuminated_floral.dds", textLeft = -215, textRight = 215, textTop = -410, textBottom = 410, ink = { 0.16, 0.11, 0.08, 1 }, illum = { 0.60, 0.10, 0.14 } },
    { key = "dibella",    label = "Dibella's page",         fit = true, medium = 5, page = "page_dibella.dds", textLeft = -215, textRight = 215, textTop = -410, textBottom = 410, ink = { 0.45, 0.16, 0.26, 1 } },
    { key = "maravows",   label = "Vows of Mara",            fit = true, medium = 5, page = "page_mara_vows.dds", textLeft = -220, textRight = 220, textTop = -280, textBottom = 300, ink = { 0.22, 0.17, 0.16, 1 } },
    { key = "marabless",  label = "Mara's blessing",         fit = true, medium = 5, page = "page_mara_blessing.dds", textLeft = -220, textRight = 220, textTop = -200, textBottom = 400, ink = { 0.20, 0.22, 0.32, 1 } },
    { key = "hircine",    label = "Hircine's hunt",          fit = true, medium = 5, page = "page_hircine.dds", textLeft = -205, textRight = 205, textTop = -400, textBottom = 400, ink = { 0.14, 0.12, 0.14, 1 } },
    { key = "playbill",   label = "Playbill",                fit = true, medium = 5, page = "page_playbill.dds", textLeft = -230, textRight = 230, textTop = -222, textBottom = 300, ink = { 0.15, 0.10, 0.08, 1 } },
    { key = "playbillold",label = "Playbill, final performance", fit = true, medium = 5, page = "page_playbill_old.dds", textLeft = -230, textRight = 230, textTop = -222, textBottom = 300, ink = { 0.30, 0.22, 0.16, 1 } },
    -- 1.3.0 (user, Dec 14 2026: "goodies for our kit"); pictures from tools/make_papers13.py
    { key = "treasuremap",label = "Treasure map",            fit = true, medium = 5, page = "page_treasuremap.dds", textLeft = -170, textRight = 175, textTop = -380, textBottom = 300, ink = { 0.30, 0.18, 0.08, 1 } },
    { key = "witches",    label = "Witches Festival card",   fit = true, medium = 5, page = "page_witches.dds", textLeft = -195, textRight = 195, textTop = -350, textBottom = 400, ink = { 0.20, 0.08, 0.26, 1 }, titleInk = { 0.75, 0.35, 0.05, 1 } },
    { key = "jester",     label = "Jester's Festival card",  fit = true, medium = 5, page = "page_jester.dds", textLeft = -195, textRight = 195, textTop = -350, textBottom = 400, ink = { 0.25, 0.10, 0.30, 1 }, titleInk = { 0.62, 0.10, 0.14, 1 } },
    { key = "invitation", label = "Home tour invitation",    fit = true, medium = 5, page = "page_invitation.dds", textLeft = -195, textRight = 195, textTop = -297, textBottom = 380, ink = { 0.24, 0.18, 0.10, 1 }, titleInk = { 0.55, 0.42, 0.12, 1 } },
    { key = "composer",   label = "Composer's draft",        fit = true, medium = 5, page = "page_composer.dds", textLeft = -205, textRight = 205, textTop = -190, textBottom = 360, ink = { 0.16, 0.11, 0.07, 1 } },
    { key = "thankyou",   label = "Thank-you card",          fit = true, medium = 5, page = "page_thankyou.dds", textLeft = -195, textRight = 195, textTop = -297, textBottom = 360, ink = { 0.30, 0.24, 0.18, 1 } },
    { key = "thankyou2",  label = "Thank-you card, rugged",  fit = true, medium = 5, page = "page_thankyou2.dds", textLeft = -195, textRight = 195, textTop = -272, textBottom = 380, ink = { 0.22, 0.13, 0.06, 1 } },
    { key = "commendation", label = "Commendation",          fit = true, medium = 5, page = "page_commendation.dds", textLeft = -195, textRight = 195, textTop = -202, textBottom = 312, ink = { 0.12, 0.15, 0.28, 1 }, titleInk = { 0.55, 0.42, 0.12, 1 } },
    -- condolence letters signed by each alliance's Grand Warlord in Cyrodiil (user, Dec 14 2026, "for a story about war")
    { key = "condolence", label = "Our deepest condolences",   fit = true, medium = 5, page = "page_condolence.dds", textLeft = -195, textRight = 195, textTop = -132, textBottom = 400, ink = { 0.18, 0.18, 0.22, 1 } },
    { key = "regretad", label = "We regret to inform you, Aldmeri Dominion", fit = true, medium = 5, page = "page_regret_dominion.dds", textLeft = -200, textRight = 200, textTop = -257, textBottom = 302, ink = { 0.14, 0.12, 0.11, 1 } },
    { key = "regretdc", label = "We regret to inform you, Daggerfall Covenant", fit = true, medium = 5, page = "page_regret_covenant.dds", textLeft = -200, textRight = 200, textTop = -257, textBottom = 302, ink = { 0.14, 0.12, 0.11, 1 } },
    { key = "regretep", label = "We regret to inform you, Ebonheart Pact", fit = true, medium = 5, page = "page_regret_pact.dds", textLeft = -200, textRight = 200, textTop = -257, textBottom = 302, ink = { 0.14, 0.12, 0.11, 1 } },
    -- junk mail (user, Dec 14 2026: "joke time")
    { key = "junkwarranty", label = "Junk mail: extended warranty", fit = true, medium = 5, page = "page_junk_warranty.dds", textLeft = -200, textRight = 200, textTop = -122, textBottom = 362, ink = { 0.11, 0.16, 0.42, 1 } },
    { key = "junkprize", label = "Junk mail: you've won!", fit = true, medium = 5, page = "page_junk_prize.dds", textLeft = -200, textRight = 200, textTop = -122, textBottom = 362, ink = { 0.30, 0.10, 0.42, 1 } },
    { key = "junkloan", label = "Junk mail: pre-approved loan", fit = true, medium = 5, page = "page_junk_loan.dds", textLeft = -200, textRight = 200, textTop = -122, textBottom = 362, ink = { 0.10, 0.32, 0.16, 1 } },
    { key = "shopping",   label = "Shopping list",           fit = true, medium = 5, page = "page_shopping.dds", textLeft = -170, textRight = 220, textTop = -352, textBottom = 390, ink = { 0.20, 0.30, 0.52, 1 } },
    { key = "deskmemo",   label = "From the desk of (title = the name)", fit = true, medium = 5, page = "page_deskmemo.dds", textLeft = -205, textRight = 205, textTop = -417, textBottom = 440, ink = { 0.16, 0.22, 0.38, 1 } },
    { key = "librarycard", label = "Library card (title = the book)", fit = true, medium = 5, page = "page_librarycard.dds", textLeft = -210, textRight = 210, textTop = -362, textBottom = 28, ink = { 0.18, 0.14, 0.10, 1 } },
    { key = "librarycard2", label = "Library card, Eyevea (Ulfsild's)", fit = true, medium = 5, page = "page_librarycard_eyevea.dds", textLeft = -210, textRight = 210, textTop = -362, textBottom = 28, ink = { 0.18, 0.14, 0.10, 1 } },
    { key = "healer",     label = "Healer's case notes (title = the patient)", fit = true, medium = 5, page = "page_healer.dds", textLeft = -205, textRight = 205, textTop = -357, textBottom = 200, ink = { 0.16, 0.14, 0.12, 1 }, titleInk = { 0.12, 0.33, 0.36, 1 } },
    { key = "apothecary", label = "Apothecary prescription (title = the patient)", fit = true, medium = 5, page = "page_apothecary.dds", textLeft = -120, textRight = 215, textTop = -347, textBottom = 212, ink = { 0.16, 0.14, 0.12, 1 }, titleInk = { 0.16, 0.40, 0.30, 1 } },
    { key = "ayleid",     label = "Ayleid tablet",           fit = true, medium = 5, page = "page_ayleid_tablet.dds", textLeft = -205, textRight = 205, textTop = -392, textBottom = 395, ink = { 0.22, 0.26, 0.34, 1 }, titleInk = { 0.20, 0.42, 0.66, 1 } },
    { key = "altmer",     label = "Altmer marble",           fit = true, medium = 5, page = "page_altmer_marble.dds", textLeft = -205, textRight = 205, textTop = -385, textBottom = 385, ink = { 0.20, 0.18, 0.14, 1 }, titleInk = { 0.55, 0.40, 0.10, 1 } },
    { key = "debt",       label = "Notice of debt",          fit = true, medium = 5, page = "page_debt.dds", textLeft = -205, textRight = 205, textTop = -335, textBottom = 210, ink = { 0.18, 0.12, 0.08, 1 }, titleInk = { 0.49, 0.08, 0.08, 1 } },
    { key = "deed",       label = "Deed of ownership",       fit = true, medium = 5, page = "page_deed.dds", textLeft = -190, textRight = 190, textTop = -390, textBottom = 330, ink = { 0.20, 0.13, 0.07, 1 } },
}

-- Voices: a title font and a body font that suit each other. Sizes are in points.
HE.VOICES = {
    { key = "game",     label = "The game's own" },
    { key = "fell",     label = "Old print",         t = "IMFellEnglishSC", ts = 38, b = "IMFellEnglishSC", bs = 28 },
    { key = "uncial",   label = "Celtic scribe",     t = "UncialAntiqua", ts = 36, b = "UncialAntiqua", bs = 28 },
    { key = "church",   label = "Church",            t = "UncialAntiqua", ts = 40, b = "UncialAntiqua", bs = 28, paint = true },
    { key = "scrawl",   label = "Hasty scrawl",      t = "JustMeAgainDownHere", ts = 40, b = "JustMeAgainDownHere", bs = 34 },
    { key = "salt",     label = "Sea-worn hand",     t = "RockSalt", ts = 34, b = "RockSalt", bs = 24 },
    { key = "vibes",    label = "Elegant script",    t = "GreatVibes", ts = 50, b = "GreatVibes", bs = 34 },
    { key = "charm",    label = "Grandmother's hand",t = "Charm", ts = 36, b = "JustMeAgainDownHere", bs = 32 },
    { key = "cinzel",   label = "Carved stone",      t = "Cinzel", ts = 36, b = "Cinzel", bs = 26 },
    { key = "ornate",   label = "Ornate capitals",   t = "CinzelDecorative", ts = 34, b = "IMFellEnglishSC", bs = 28 },
    { key = "pirata",   label = "Blackletter",       t = "PirataOne", ts = 44, b = "IMFellEnglishSC", bs = 28 },
    { key = "gothic",   label = "Gothic",            t = "GrenzeGotisch", ts = 42, b = "GrenzeGotisch", bs = 28 },
    { key = "story",    label = "Storybook",         t = "BerkshireSwash", ts = 42, b = "IMFellEnglishSC", bs = 28 },
    { key = "macondo",  label = "Whimsical",         t = "Macondo", ts = 38, b = "Macondo", bs = 28 },
    { key = "horror",   label = "Dripping horror",   t = "Nosifer", ts = 40, b = "Cinzel", bs = 26 },
    { key = "scratch",  label = "Scratched",         t = "Akronim", ts = 44, b = "Akronim", bs = 30 },
    { key = "flourish", label = "Flourished",        t = "RugeBoogie", ts = 44, b = "RugeBoogie", bs = 32 },
    { key = "machine",  label = "Machine stamp",     t = "StalinistOne", ts = 30, b = "CinzelDecorative", bs = 24 },
    { key = "brush",    label = "Brush strokes",     t = "WaterBrush", ts = 44, b = "WaterBrush", bs = 32 },
    { key = "thin",     label = "Thin capitals",     t = "Aboreto", ts = 34, b = "Aboreto", bs = 24 },
    { key = "ayleid",   label = "Ayleid script title", t = "HE_Ayleid", ts = 40, b = "CinzelDecorative", bs = 26 },
    { key = "ayleidall",label = "Ayleid script, all of it", t = "HE_Ayleid", ts = 40, b = "HE_Ayleid", bs = 28 },
    { key = "runes",    label = "Nord runes title",  t = "NotoSansRunic", ts = 40, b = "UncialAntiqua", bs = 28, runes = true },
}

HE.SIZES = {
    { key = "xs", label = "Smallest", f = 0.75 }, { key = "s", label = "Small", f = 0.88 },
    { key = "m", label = "Normal", f = 1.0 }, { key = "l", label = "Large", f = 1.15 }, { key = "xl", label = "Largest", f = 1.32 },
}

HE.INKS = {
    { key = "page",   label = "Paper's own" },
    { key = "black",  label = "Black",          c = { 0.10, 0.09, 0.09, 1 } },
    { key = "sepia",  label = "Sepia",          c = { 0.30, 0.18, 0.08, 1 } },
    { key = "blood",  label = "Dried blood",    c = { 0.42, 0.03, 0.03, 1 } },
    { key = "crimson",label = "Crimson",        c = { 0.80, 0.10, 0.10, 1 } },
    { key = "moss",   label = "Apocrypha green",c = { 0.08, 0.16, 0.11, 1 } },
    { key = "ice",    label = "Ice blue",       c = { 0.12, 0.18, 0.28, 1 } },
    { key = "slate",  label = "Slate grey",     c = { 0.27, 0.27, 0.31, 1 } },
    { key = "chalk",  label = "Chalk white",    c = { 0.93, 0.93, 0.89, 1 } },
    { key = "ichor",  label = "Glowing ichor",  c = { 0.72, 0.95, 0.60, 1 } },
    { key = "gold",   label = "Gold leaf",      c = { 0.55, 0.42, 0.12, 1 } },
    { key = "royal",  label = "Royal purple",   c = { 0.30, 0.10, 0.40, 1 } },
    { key = "welkynd",label = "Welkynd light",  c = { 0.55, 0.82, 1.00, 1 } },     -- 1.3.0, Ayleid: best on dark papers
    { key = "meteoric",label = "Meteoric silver",c = { 0.50, 0.54, 0.60, 1 } },
}

HE.OVERLAYS = {
    { key = "none", label = "None" },
    { key = "clawsblood", label = "Claw marks, bloody", tex = "clawsblood.dds" },
    { key = "clawmarks", label = "Claw marks", tex = "clawmarks.dds" },
    { key = "bloodsplatter", label = "Blood splatter", tex = "bloodsplatter.dds", top = true },
    { key = "bloodsplat", label = "Blood splatter, no drips", tex = "bloodsplatter_nodrips.dds" },
    { key = "bloodpage", label = "Blood, drips from the top", tex = "blood_page.dds", full = true },
    { key = "blackhand", label = "Black handprint", tex = "blackhand.dds" },
    { key = "blackhandblood", label = "Bloody handprint", tex = "blackhand_blood.dds" },
    { key = "blackhandfaded", label = "Faded handprint", tex = "blackhand_blood_faded.dds" },
    { key = "thumbprints", label = "Thumbprints", tex = "thumbprints.dds" },
    { key = "inkspatter", label = "Ink spatter", tex = "inkspatter.dds" },
    { key = "inkspatter2", label = "Ink blots", tex = "inkspatter2_tall.dds", full = true },
    { key = "ichor", label = "Green ichor", tex = "ichor.dds" },
    { key = "waterstain", label = "Water stain", tex = "waterstain_tall.dds", full = true },
    { key = "grime", label = "Grime", tex = "grime_tall.dds", full = true },
    { key = "soot", label = "Soot", tex = "soot.dds", full = true },
    { key = "burned", label = "Burned edges", tex = "burned.dds", full = true, gameTex = "burned_soft.dds" },   -- soft: no dark box around the game's torn sheets (Dec 8 2026)
    { key = "crumpled", label = "Crumpled", tex = "crumpled.dds", full = true },
    { key = "crumpled2", label = "Crumpled, badly", tex = "crumpled2.dds", full = true },
    { key = "mold", label = "Mold", tex = "mold.dds", full = true },   -- creeping in from the edges, with a few colonies (Dec 8 2026)
    -- margin sketches fill the whole paper, so the sketches sit in its margins (a tall version of the art;
    -- as a 440 square in the middle they sat under the writing on Scrap: user, Dec 8 2026)
    { key = "sciencenotes", label = "Margin sketches", tex = "sciencenotes_tall.dds", full = true },
    { key = "sciencenotes2", label = "Margin diagrams", tex = "sciencenotes2_tall.dds", full = true },
    { key = "gradeaplus", label = "Grade: A+", tex = "grade_aplus_tall.dds", full = true },
    { key = "gradedminus", label = "Grade: D-", tex = "grade_dminus_tall.dds", full = true },
    { key = "gradef", label = "Grade: F", tex = "grade_f_tall.dds", full = true },
    { key = "rejection", label = "Editor's rejection", tex = "editor_rejection_tall.dds", full = true },
    { key = "danger", label = "Stamp: DANGER", tex = "stamp_danger.dds" },
    { key = "heresy", label = "Stamp: HERESY", tex = "stamp_heresy.dds" },
    { key = "pending", label = "Stamp: PENDING", tex = "stamp_pending.dds" },
    { key = "rejected", label = "Stamp: REJECTED", tex = "stamp_rejected.dds" },
    { key = "warrant", label = "Stamp: WARRANT", tex = "stamp_warrant.dds" },
    { key = "nocheese", label = "Stamp: NO CHEESE", tex = "stamp_nocheese.dds" },
    { key = "morecheese", label = "Stamp: MORE CHEESE", tex = "stamp_morecheese.dds" },
    -- 1.3.0 (user, Dec 14 2026: "goodies for our kit")
    { key = "returnsender", label = "Stamp: RETURN TO SENDER", tex = "stamp_returnsender.dds" },
    { key = "eyesonly", label = "Stamp: EYES ONLY", tex = "stamp_eyesonly.dds" },
    { key = "eyesonlyad", label = "Stamp: EYES ONLY, Aldmeri Dominion", tex = "stamp_eyesonly_dominion.dds" },
    { key = "eyesonlydc", label = "Stamp: EYES ONLY, Daggerfall Covenant", tex = "stamp_eyesonly_covenant.dds" },
    { key = "eyesonlyep", label = "Stamp: EYES ONLY, Ebonheart Pact", tex = "stamp_eyesonly_pact.dds" },
    { key = "overdue", label = "Stamp: OVERDUE", tex = "stamp_overdue.dds" },
    { key = "paid", label = "Stamp: PAID", tex = "stamp_paid.dds" },
    { key = "kiss", label = "Lipstick kiss", tex = "kiss.dds" },
    { key = "tearing", label = "Tea-cup ring", tex = "tearing.dds" },
    { key = "pawprints", label = "Muddy paw prints", tex = "pawprints.dds" },
    { key = "fromdesk", label = "Stamp: FROM THE DESK OF", tex = "stamp_fromdesk.dds" },
    { key = "urgent", label = "Stamp: URGENT", tex = "stamp_urgent.dds" },
    { key = "confidential", label = "Stamp: CONFIDENTIAL", tex = "stamp_confidential.dds" },
    { key = "received", label = "Stamp: RECEIVED", tex = "stamp_received.dds" },
    { key = "void", label = "Stamp: VOID", tex = "stamp_void.dds" },
    { key = "copy", label = "Stamp: COPY", tex = "stamp_copy.dds" },
    { key = "quarantine", label = "Stamp: QUARANTINE", tex = "stamp_quarantine.dds" },
    { key = "fit", label = "Stamp: FIT FOR DUTY", tex = "stamp_fit.dds" },
    { key = "unfit", label = "Stamp: UNFIT FOR DUTY", tex = "stamp_unfit.dds" },
    { key = "mageslibrary", label = "Stamp: PROPERTY OF THE MAGES GUILD LIBRARY", tex = "stamp_mageslibrary.dds" },
    { key = "kitchen", label = "Kitchen stains", tex = "kitchenstains_tall.dds", full = true },   -- user: for recipes
}

-- where on the page an overlay sits (offsets from the page centre)
HE.SPOTS = {
    { key = "c", label = "Centre", x = 0, y = 40 }, { key = "tl", label = "Top left", x = -170, y = -180 },
    { key = "tr", label = "Top right", x = 170, y = -180 }, { key = "bl", label = "Bottom left", x = -170, y = 200 },
    { key = "br", label = "Bottom right", x = 170, y = 200 },
}

HE.SEALS = {
    { key = "none", label = "None" },
    { key = "red", label = "Red wax, half", tex = "seal_half.dds" },
    { key = "redbroken", label = "Red wax, broken", tex = "seal_broken.dds" },
    { key = "black", label = "Black wax", tex = "seal_black.dds" },
    { key = "blackhalf", label = "Black wax, half", tex = "seal_black_half.dds" },
    { key = "blackbroken", label = "Black wax, broken", tex = "seal_black_broken.dds" },
    { key = "hand", label = "Black Hand", tex = "seal_blackhand.dds" },
    { key = "handhalf", label = "Black Hand, half", tex = "seal_blackhand_half.dds" },
    { key = "handbroken", label = "Black Hand, broken", tex = "seal_blackhand_broken.dds" },
    { key = "approved", label = "Approved", tex = "seal_approved.dds" },
    -- alliance and guild seals: our wax, with the game's own emblem pressed into it
    { key = "dominion",  label = "Aldmeri Dominion",    tex = "seal_dominion.dds",  emblem = "dominion",  wax = { 0.86, 0.63, 0.16 }, emblemInk = { 0.34, 0.20, 0.04 }, emblemEdge = { 1.0, 0.88, 0.55 } },
    { key = "covenant",  label = "Daggerfall Covenant", tex = "seal_covenant.dds",  emblem = "covenant",  wax = { 0.16, 0.30, 0.68 } },
    { key = "pact",      label = "Ebonheart Pact",      tex = "seal_pact.dds",      emblem = "pact",      wax = { 0.60, 0.10, 0.05 } },
    { key = "mages",     label = "Mages Guild",         tex = "seal_mages.dds",     emblem = "mages",     wax = { 0.36, 0.20, 0.60 }, emblemGlow = { 0.45, 0.80, 1.00 } },
    { key = "fighters",  label = "Fighters Guild",      tex = "seal_fighters.dds",  emblem = "fighters",  wax = { 0.58, 0.30, 0.12 } },
    { key = "dragonguard", label = "Dragonguard", tex = "seal_dragonguard.dds" },     -- our own drawing, gold on blue-black wax
    { key = "summerset", label = "Summerset gryphon", tex = "seal_summerset.dds" },     -- our own drawing, gold wax
    { key = "undaunted", label = "Undaunted",           tex = "seal_undaunted.dds", emblem = "undaunted", wax = { 0.17, 0.18, 0.20 }, emblemInk = { 0.78, 0.78, 0.80 } },
}

-- where each emblem comes from in the game's own art (looked up when the page opens)
local function allianceIcon(alliance)
    for _, fn in ipairs({ "GetLargeAllianceSymbolIcon", "GetAllianceSymbolIcon", "ZO_GetAllianceSymbolIcon" }) do
        local f = _G[fn]
        if f then local path = f(alliance); if path and path ~= "" then return path end end
    end
end
local PIN = "EsoUI/Art/Icons/ServiceMapPins/servicePin_"
HE.EMBLEMS = {
    dominion  = function() return allianceIcon(ALLIANCE_ALDMERI_DOMINION or 1) end,
    pact      = function() return allianceIcon(ALLIANCE_EBONHEART_PACT or 2) end,
    covenant  = function() return allianceIcon(ALLIANCE_DAGGERFALL_COVENANT or 3) end,
    mages     = function() return PIN .. "magesGuild.dds" end,
    fighters  = function() return PIN .. "fightersGuild.dds" end,
    undaunted = function() return PIN .. "undaunted.dds" end,
}
HE.CORNERS = {
    { key = "bottomright", label = "Bottom right" }, { key = "bottomleft", label = "Bottom left" },
    { key = "topright", label = "Top right" }, { key = "topleft", label = "Top left" },
}

-- Glows, flattened with their options so the editor can step through every look in one list.
HE.GLOW_CHOICES = {
    { key = "gold", label = "Gold" }, { key = "ghost", label = "Ghost" }, { key = "sinister", label = "Sinister" },
    { key = "ooze", label = "Ooze" }, { key = "mora", label = "Mora's tentacles" },
    { key = "frost", mode = "glisten", label = "Frost, glistening" }, { key = "frost", mode = "glow", label = "Frost, glowing" },
    { key = "frost", mode = "both", label = "Frost, glow + glisten" }, { key = "snowfall", label = "Snowfall" },
    { key = "arcane", label = "Arcane" }, { key = "fire", label = "Fire" },
    { key = "festive", mode = "confetti", label = "Festive, confetti" }, { key = "festive", mode = "sparkler", label = "Festive, sparkler" },
    { key = "festive", mode = "firework", label = "Festive, fireworks" },
    { key = "green", mode = "vines", label = "The Green, vines" }, { key = "green", mode = "knot", label = "The Green, heartwood knot" },
    { key = "water", label = "Water drop" }, { key = "sea", label = "Sea, galleon" },
    { key = "bloom", mode = "garden", label = "Bloom, garden" }, { key = "bloom", mode = "lilies", label = "Bloom, lily pond" },
    { key = "watcher", label = "Watcher's eyes" }, { key = "mimic", label = "Mimic" },
}

-- every list, by the field name a saved paper uses
-- "Church" voice (user, Dec 6 2026, after the Lindisfarne Gospels): each letter of the title painted in turn
-- green, violet, orange and red, the way the old insular scribes filled their display capitals with colour.
local PAINT = { "2F7A3E", "6E3A93", "C8741E", "A82A26" }
function HE.Paint(text)
    local out, k = {}, 0
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if ch:match("%s") then out[#out + 1] = ch
        else k = k + 1; out[#out + 1] = "|c" .. PAINT[(k - 1) % #PAINT + 1] .. ch .. "|r" end
    end
    return table.concat(out)
end

-- "Continue the story" (Dec 6 2026): AO3's own rating levels. The link opens only Archive of Our Own.
HE.STORY_RATINGS = {
    { key = "n", label = "Not rated" }, { key = "g", label = "General" }, { key = "t", label = "Teen" },
    { key = "m", label = "Mature" }, { key = "e", label = "Explicit" },
}
HE.CHOICE_LISTS = {
    paper = HE.PAPERS, voice = HE.VOICES, size = HE.SIZES, ink = HE.INKS,
    overlay = HE.OVERLAYS, overlay2 = HE.OVERLAYS, spot = HE.SPOTS, seal = HE.SEALS, corner = HE.CORNERS, storyRating = HE.STORY_RATINGS,
}
-- the AO3 work number from a pasted link (or a bare number); nil if it isn't an AO3 work
function HE.StoryId(text)
    text = text or ""
    local host, id = text:match("^%s*h?t?t?p?s?:?/?/?([%w%.]*)/works/(%d+)")
    if host and (host == "archiveofourown.org" or host == "www.archiveofourown.org" or host == "ao3.org" or host == "www.ao3.org") then return id end
    return text:match("^%s*(%d+)%s*$")
end

local function find(list, key)
    for i, item in ipairs(list) do if item.key == key then return item, i end end
    return list[1], 1
end
HE.FindChoice = find

function HE.FindGlowChoice(glow, mode)
    for i, g in ipairs(HE.GLOW_CHOICES) do
        if g.key == glow and (g.mode == nil or mode == nil or g.mode == mode) then return g, i end
    end
    return HE.GLOW_CHOICES[1], 1
end

-- Where the paper actually is on each page picture (fractions of the picture: left, top, right, bottom),
-- measured from the pictures' see-through edges. Whole-page overlays (burned, soot, crumpled, blood) are
-- fitted to this, not to the full picture frame (user, Dec 6: Burned edges hung past the Warning notice).
-- Pages missing here run edge to edge.
-- Pages with rolled ends: whole-page overlays (burns, mold...) stop at the roll lines, so they look tucked
-- under the rolls instead of drawn over them (user, Dec 8 2026). Measured from the pictures' roll lines.
HE.PAGE_BODY = {
    -- 1.3.0 festival cards: overlays stay on the cream panel inside the coloured border
    ["page_witches.dds"] = { 0.070, 0.137, 0.930, 0.922 },
    ["page_jester.dds"] = { 0.070, 0.137, 0.930, 0.922 },
    ["page_rolled.dds"] = { 0.086, 0.095, 0.914, 0.905 },
    ["page_rolled2.dds"] = { 0.086, 0.095, 0.914, 0.912 },
    ["page_scroll.dds"] = { 0.084, 0.146, 0.930, 0.860 },
    ["page_scroll2.dds"] = { 0.084, 0.146, 0.930, 0.860 },
    ["page_hide.dds"] = { 0.041, 0.067, 0.988, 0.949 },     -- the hide itself, without the pegs and cords
    -- notices with tear-off tabs (one already torn away): stop above the tabs so the gap stays clear (Dec 8 2026)
    ["page_forsale.dds"] = { 0.082, 0.033, 0.918, 0.833 },
    ["page_found.dds"] = { 0.082, 0.034, 0.918, 0.833 },
    ["page_helpwanted.dds"] = { 0.082, 0.033, 0.918, 0.833 },
    ["page_lost.dds"] = { 0.082, 0.034, 0.920, 0.833 },
    -- torn-off bottoms
    ["page_wanted.dds"] = { 0.118, 0.066, 0.940, 0.842 },
    ["page_bounty.dds"] = { 0.049, 0.024, 0.992, 0.912 },
}

HE.PAGE_BOUNDS = {
    ["page_treasuremap.dds"] = { 0.050, 0.025, 0.950, 0.975 },   -- 1.3.0: torn edges
    ["page_bounty.dds"] = { 0.049, 0.024, 0.992, 0.975 },
    ["page_brass.dds"] = { 0.080, 0.031, 0.920, 0.969 },
    ["page_candystripe.dds"] = { 0.080, 0.035, 0.918, 0.966 },
    ["page_chalkboard.dds"] = { 0.078, 0.031, 0.922, 0.969 },
    ["page_communique.dds"] = { 0.062, 0.027, 0.938, 0.973 },
    ["page_crumbling.dds"] = { 0.139, 0.037, 0.865, 0.969 },
    ["page_doodle.dds"] = { 0.082, 0.034, 0.918, 0.967 },
    ["page_folded.dds"] = { 0.084, 0.034, 0.916, 0.967 },
    ["page_folded2.dds"] = { 0.082, 0.037, 0.916, 0.966 },
    ["page_folded_blackhand.dds"] = { 0.084, 0.031, 0.916, 0.967 },
    ["page_folded_sealed.dds"] = { 0.084, 0.031, 0.916, 0.967 },
    ["page_folded_sealed_black.dds"] = { 0.084, 0.032, 0.916, 0.967 },
    ["page_forsale.dds"] = { 0.082, 0.033, 0.918, 0.966 },
    ["page_found.dds"] = { 0.082, 0.034, 0.918, 0.966 },
    ["page_frost.dds"] = { 0.082, 0.034, 0.932, 0.967 },
    ["page_gifttag.dds"] = { 0.160, 0.035, 0.844, 0.938 },
    ["page_heists.dds"] = { 0.082, 0.034, 0.918, 0.966 },
    ["page_helpwanted.dds"] = { 0.082, 0.033, 0.918, 0.967 },
    ["page_hide.dds"] = { 0.002, 0.037, 1.000, 0.982 },
    ["page_holly.dds"] = { 0.043, 0.015, 0.957, 0.991 },
    ["page_likeme.dds"] = { 0.092, 0.032, 0.920, 0.968 },
    ["page_likeme2.dds"] = { 0.092, 0.032, 0.920, 0.968 },
    ["page_logbook.dds"] = { 0.092, 0.032, 0.906, 0.965 },
    ["page_lost.dds"] = { 0.082, 0.034, 0.920, 0.966 },
    ["page_menu.dds"] = { 0.080, 0.034, 0.918, 0.966 },
    ["page_menu_fancy.dds"] = { 0.082, 0.033, 0.918, 0.967 },
    ["page_menu_shoddy.dds"] = { 0.080, 0.035, 0.916, 0.965 },
    ["page_mora.dds"] = { 0.159, 0.034, 0.792, 0.994, wide = true },
    ["page_mora2.dds"] = { 0.159, 0.034, 0.792, 0.994, wide = true },
    ["page_pricelist.dds"] = { 0.082, 0.034, 0.918, 0.965 },
    ["page_recipe.dds"] = { 0.082, 0.034, 0.926, 0.970 },
    ["page_rolled.dds"] = { 0.082, 0.035, 0.918, 0.967 },
    ["page_rolled2.dds"] = { 0.084, 0.034, 0.918, 0.967 },
    ["page_scouting.dds"] = { 0.049, 0.029, 0.951, 0.972 },
    ["page_scroll.dds"] = { 0.035, 0.062, 0.971, 0.941 },
    ["page_scroll2.dds"] = { 0.035, 0.062, 0.971, 0.941 },
    ["page_thieves_blank.dds"] = { 0.082, 0.034, 0.918, 0.966 },
    ["page_wanted.dds"] = { 0.118, 0.066, 0.940, 0.913, wide = true },
    ["page_warning.dds"] = { 0.080, 0.034, 0.918, 0.966 },
    ["page_will.dds"] = { 0.139, 0.037, 0.865, 0.969 },
    ["page_wishlist.dds"] = { 0.082, 0.034, 0.918, 0.967 },
    ["page_wishlist_blank.dds"] = { 0.082, 0.034, 0.918, 0.967 },
    ["page_hanukkah.dds"] = { 0.055, 0.027, 0.945, 0.973 },
    ["page_diwali.dds"] = { 0.055, 0.027, 0.949, 0.973 },
    ["page_kwanzaa.dds"] = { 0.055, 0.027, 0.945, 0.973 },
    ["page_lunar.dds"] = { 0.055, 0.027, 0.945, 0.973 },
    ["page_dragonguard.dds"] = { 0.094, 0.027, 0.906, 0.973 },
    ["page_summerset.dds"] = { 0.055, 0.027, 0.945, 0.973 },
}

-- a blank paper with sensible starting choices
function HE.NewSpec()
    return { title = "", body = "", paper = "folded", voice = "fell", size = "m", ink = "page",
             overlay = "none", overlay2 = "none", spot = "c", seal = "none", corner = "bottomright", glow = "gold" }
end

-- Turn a saved paper (keys) into what the reader and the glow need.
function HE.Compose(spec)
    if not spec then return nil end
    if not spec.paper then return spec end                  -- already a full page (the old samples)
    local P = find(HE.PAPERS, spec.paper)
    local V = find(HE.VOICES, spec.voice)
    local Z = find(HE.SIZES, spec.size)
    local I = find(HE.INKS, spec.ink)
    local O = find(HE.OVERLAYS, spec.overlay)
    local S = find(HE.SPOTS, spec.spot)
    local W = find(HE.SEALS, spec.seal)
    local d = {
        title = spec.title or "", body = spec.body or "",
        medium = P.medium, page = P.page, tint = P.tint, textLeft = P.textLeft, textRight = P.textRight, textTop = P.textTop, textBottom = P.textBottom, titleBox = P.titleBox,
        ink = (I.c or P.ink), titleInk = (not I.c) and P.titleInk or nil, glow = spec.glow, glowMode = spec.glowMode, illum = P.illum,
        guild = tonumber(spec.guild), guildName = spec.guildName,   -- "Apply to join" (Dec 6 2026)
        story = spec.story, storyRating = spec.storyRating or "n",
    }
    -- full-bleed pages (borders to the very edge) are shown a little smaller and lower, because the reader
    -- cuts off the top of a full 1024-tall page (user, Dec 6: the top border was clipped)
    if P.fit or P.page then          -- every page of our own now (the Warning notice clipped too, 16:01)
        local sc, oy = 0.86, 8          -- 0.9375/+32 still clipped top and bottom in game (14:45)
        d.pageScale, d.pageY = sc, oy
        d.textLeft, d.textRight = (d.textLeft or -215) * sc, (d.textRight or 215) * sc
        d.textTop, d.textBottom = (d.textTop or -400) * sc + oy, (d.textBottom or 400) * sc + oy
        if d.titleBox then   -- a printed title space (e.g. above the brass plate's rule): same scaling
            local T = d.titleBox
            d.titleBox = { left = T.left * sc, right = T.right * sc, top = T.top * sc + oy, bottom = T.bottom * sc + oy }
        end
    end
    if V.t then
        d.titleFont, d.titleSize = V.t, zo_round(V.ts * Z.f)
        d.bodyFont, d.bodySize = V.b, zo_round(V.bs * Z.f)
        if V.runes and d.title ~= "" then
            -- (user, Dec 8 17:29) the plain words under the runes, a softer colour, so visitors can read the title
            local plain = d.title
            d.title = HE.Runes(d.title)
            local ink = d.ink or { 0.2, 0.2, 0.2, 1 }
            local light = (ink[1] + ink[2] + ink[3]) / 3 > 0.5
            if d.illum then d.body = plain .. "\n\n" .. (d.body or "")   -- the big first letter can't be a colour code
            else d.body = "|c" .. (light and "B8A888" or "7A6A55") .. plain .. "|r\n\n" .. (d.body or "") end
        end
        if V.paint and d.title ~= "" then d.title = HE.Paint(d.title) end
    end
    -- the paper's own rectangle on screen (centre x/y, width, height), from the measured bounds
    local px, py, pw, ph, body
    if d.pageScale then
        local sc = d.pageScale
        local B = HE.PAGE_BOUNDS[P.page] or { 0, 0, 1, 1 }
        local fw, fh = (B.wide and 1024 or 640) * sc, 1024 * sc
        pw, ph = (B[3] - B[1]) * fw, (B[4] - B[2]) * fh
        px, py = ((B[1] + B[3]) / 2 - 0.5) * fw, ((B[2] + B[4]) / 2 - 0.5) * fh + (d.pageY or 0)
        local Y = HE.PAGE_BODY[P.page]
        if Y then
            body = { (Y[3] - Y[1]) * fw, (Y[4] - Y[2]) * fh, ((Y[1] + Y[3]) / 2 - 0.5) * fw, ((Y[2] + Y[4]) / 2 - 0.5) * fh + (d.pageY or 0) }
        end
    elseif not P.page and HE.GAME_PAPER_INSET and HE.GAME_PAPER_INSET[P.medium] then
        -- the game's own paper (Scrap...): its sheet inside the game's 1024 x 1024 picture (Reader.lua), so spot
        -- overlays like stamps and grades stay on the sheet too (Dec 8 2026)
        local M = HE.GAME_PAPER_INSET[P.medium]
        pw, ph = 1024 * (1 - M[1] - M[3]), 1024 * (1 - M[2] - M[4])
        px, py = 512 * (M[1] - M[3]), 512 * (M[2] - M[4])
    end
    -- place one overlay: whole-page ones fill the paper exactly; spot ones sit ON the paper, sized to it and
    -- pulled in from the edges (user, Dec 6: they spilled past the page); drips always hang from the top
    local function place(O, sx, sy, free)
        if not O.tex then return nil end
        if P.noSpot and not O.full then return nil end    -- posters with their own big picture: edge effects only
        local o = { tex = ((not P.page or P.softBurn) and O.gameTex) or O.tex }   -- odd-shaped papers: no dark box
        if O.full then
            o.full = true
            if body then o.w, o.h, o.x, o.y = body[1], body[2], body[3], body[4]
            elseif pw then o.w, o.h, o.x, o.y = pw, ph, px, py
            else o.w, o.h, o.x, o.y = 640, 1024, 0, 0 end
        else
            o.w, o.h, o.x, o.y = 440, 440, sx, sy
            if pw then
                local sc = d.pageScale or 1
                local size = math.min(400 * sc, pw * 0.8)
                local hw, hh = math.max(0, pw / 2 - size / 2), math.max(0, ph / 2 - size / 2)
                o.w, o.h = size, size
                o.x = px + math.max(-hw, math.min(hw, sx * sc))
                o.y = py + math.max(-hh, math.min(hh, sy * sc))
                if O.top then o.y = py - ph / 2 + size / 2 end      -- (Dec 8 2026)
                if free then o.x, o.y = sx * sc, sy * sc + (d.pageY or 0) end   -- the paper's own spot for this corner
            end
        end
        return o
    end
    -- a paper can move a spot to where its own picture has room (bounty: "Top right" stamps the WANTED header,
    -- not the writing; user, Dec 8 18:05)
    local own = P.spots and P.spots[S.key]
    local o1 = own and place(O, own.x, own.y, true) or place(O, S.x, S.y)
    if o1 then
        d.overlay, d.overlayW, d.overlayH, d.size, d.x, d.y = o1.tex, o1.w, o1.h, o1.w, o1.x, o1.y
        d.overlayFull = o1.full
    end
    -- a second overlay stacked on top (Dec 8 2026); a spot one goes to the opposite spot so the two don't pile up
    local O2 = spec.overlay2 and spec.overlay2 ~= "none" and find(HE.OVERLAYS, spec.overlay2)
    if O2 and O2.tex then d.overlay2 = place(O2, -S.x, -S.y) end
    if W.tex then d.seal, d.sealCorner, d.sealEmblem, d.sealWax, d.sealEmblemInk, d.sealEmblemGlow, d.sealEmblemEdge = W.tex, spec.corner or "bottomright", W.emblem, W.wax, W.emblemInk, W.emblemGlow, W.emblemEdge end
    return d
end
