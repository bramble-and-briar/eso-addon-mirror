-- Fury's Healer Toolset - Start here (/fheal start): opens over the Healer Toolset window the first time it opens.
-- The steps are the same in every role toolset (LibFury.Roles.Toolset, A.Walk.Guide); here is what is the healer's own.

local HT = FurysHealerToolset

HT.WALK = HT.Walk.Guide({
    title = SI_FURYSHEALERTOOLSET_SH1_TITLE,
    idea = SI_FURYSHEALERTOOLSET_SH1_IDEA,
    will = { SI_FURYSHEALERTOOLSET_SH1_2_1, SI_LIBFURY_ROLE_PICK_BOXES, SI_LIBFURY_ROLE_SAVE_FIGHTS,
        SI_FURYSHEALERTOOLSET_SH1_2_4 },
    where = SI_FURYSHEALERTOOLSET_SH2_TITLE,
    act = { title = SI_FURYSHEALERTOOLSET_SH3_TITLE, boxes = { "alerts", "grid", "res" } },
    glance = {
        idea = SI_LIBFURY_ROLE_SH4_IDEA,
        boxes = { "keep", "deb", "live", "rhythm", "sets", "trk" },
        others = SI_FURYSHEALERTOOLSET_SH4_MORE,
    },
    fightsHint = SI_FURYSHEALERTOOLSET_SH5_4,
    test = {
        title = SI_FURYSHEALERTOOLSET_SH6_TITLE,
        idea = SI_FURYSHEALERTOOLSET_SH6_IDEA,
        steps = { SI_FURYSHEALERTOOLSET_SH6_1_1, SI_LIBFURY_ROLE_SH6_START, SI_FURYSHEALERTOOLSET_SH6_1_3,
            SI_LIBFURY_ROLE_SH6_CARD },
        hint = SI_FURYSHEALERTOOLSET_SH6_2,
    },
    done = {
        follow = SI_FURYSHEALERTOOLSET_SH7_FOLLOW,
        open = SI_FURYSHEALERTOOLSET_SH7_OPEN,
        again = SI_FURYSHEALERTOOLSET_SH7_AGAIN,
        settings = SI_FURYSHEALERTOOLSET_SH7_SETTINGS,
    },
})
