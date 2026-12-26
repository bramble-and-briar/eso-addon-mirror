-- Fury's DPS Toolset - Start here (/fdps start): opens over the DPS Toolset window the first time it opens.
-- The steps are the same in every role toolset (LibFury.Roles.Toolset, A.Walk.Guide); here is what is the damage dealer's own.

local DT = FurysDPSToolset

DT.WALK = DT.Walk.Guide({
    title = SI_FURYSDPSTOOLSET_SH1_TITLE,
    idea = SI_FURYSDPSTOOLSET_SH1_IDEA,
    will = { SI_FURYSDPSTOOLSET_SH1_2_1, SI_LIBFURY_ROLE_PICK_BOXES, SI_LIBFURY_ROLE_SAVE_FIGHTS, SI_FURYSDPSTOOLSET_SH1_2_4 },
    where = SI_FURYSDPSTOOLSET_SH2_TITLE,
    whereMore = { { "heavyBuild", SI_FURYSDPSTOOLSET_SH2_3 } },
    act = { title = SI_FURYSDPSTOOLSET_SH3_TITLE, boxes = { "rhythm", "keep", "alerts" } },
    glance = {
        idea = SI_LIBFURY_ROLE_SH4_IDEA,
        boxes = { "live", "deb", "sets", "trk" },
        others = SI_FURYSDPSTOOLSET_SH4_MORE,
    },
    fightsHint = SI_FURYSDPSTOOLSET_SH5_4,
    test = {
        title = SI_FURYSDPSTOOLSET_SH6_TITLE,
        idea = SI_FURYSDPSTOOLSET_SH6_IDEA,
        steps = { SI_FURYSDPSTOOLSET_SH6_1_1, SI_FURYSDPSTOOLSET_SH6_1_2, SI_FURYSDPSTOOLSET_SH6_1_3 },
        hint = SI_FURYSDPSTOOLSET_SH6_2,
    },
    done = {
        follow = SI_FURYSDPSTOOLSET_SH7_FOLLOW,
        open = SI_FURYSDPSTOOLSET_SH7_OPEN,
        again = SI_FURYSDPSTOOLSET_SH7_AGAIN,
        settings = SI_FURYSDPSTOOLSET_SH7_SETTINGS,
    },
})
