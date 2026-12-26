-- Fury's Tank Toolset - Start here (/ftank start): opens over the Tank Toolset window the first time on a new install.
-- The steps are the same in every role toolset (LibFury.Roles.Toolset, A.Walk.Guide); here is what is the tank's own.

local TT = FurysTankTools

TT.WALK = TT.Walk.Guide({
    title = SI_FURYSTANKTOOLS_SH1_TITLE,
    idea = SI_FURYSTANKTOOLS_SH1_IDEA,
    will = { SI_FURYSTANKTOOLS_SH1_2_1, SI_LIBFURY_ROLE_PICK_BOXES, SI_LIBFURY_ROLE_SAVE_FIGHTS, SI_FURYSTANKTOOLS_SH1_2_4 },
    where = SI_FURYSTANKTOOLS_SH2_TITLE,
    act = {
        title = SI_FURYSTANKTOOLS_SH3_TITLE,
        boxes = { "cross", "list", "warn" },
        more = { { "tauntSoundOn", SI_FURYSTANKTOOLS_SH3_4 }, { "listPriority", SI_FURYSTANKTOOLS_SH3_5 } },
    },
    glance = {
        idea = SI_FURYSTANKTOOLS_SH4_IDEA,
        boxes = { "meter", "live", "deb", "sets", "keep", "trk" },
        others = SI_FURYSTANKTOOLS_SH4_MORE,
    },
    fightsHint = SI_FURYSTANKTOOLS_SH5_4,
    test = {
        title = SI_FURYSTANKTOOLS_SH6_TITLE,
        idea = SI_FURYSTANKTOOLS_SH6_IDEA,
        steps = { SI_FURYSTANKTOOLS_SH6_1_1, SI_LIBFURY_ROLE_SH6_START, SI_FURYSTANKTOOLS_SH6_1_3, SI_LIBFURY_ROLE_SH6_CARD },
        hint = SI_FURYSTANKTOOLS_SH6_2,
    },
    done = {
        follow = SI_FURYSTANKTOOLS_SH7_FOLLOW,
        open = SI_FURYSTANKTOOLS_SH7_OPEN,
        again = SI_FURYSTANKTOOLS_SH7_AGAIN,
        settings = SI_FURYSTANKTOOLS_SH7_SETTINGS,
    },
})
